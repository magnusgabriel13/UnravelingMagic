// Perks de knowledge (passivos, liberados no nível 50/100 da tag).
// Etapa 1: FIRE. Etapa 2: FROST e LIGHTNING.
//
// FIRE 50  - as magias de fogo do jogador ignoram 25 pontos de resistência a fogo:
//            multiplicador de resistência + 0.25 (25% res -> 100%, 100% -> 25%, 0% -> 125%).
//            Gancho: MagicTarget::AddTarget marca "o conjurador é o jogador" e
//            MagicTarget::CheckResistance (chamado dentro dele) soma 0.25 para efeitos de fogo.
// FIRE 100 - cada dano de fogo do jogador dá 1 acúmulo de Combustion no alvo (no máximo 1 por segundo);
//            os acúmulos duram 5 s e qualquer novo acúmulo renova todos. Se a vida do alvo, depois do
//            dano, ficar abaixo de (Magicka máxima do jogador / 10) x acúmulos, o golpe vira letal.
//            Gancho: ValueModifierEffect::ModifyActorValue (todo dano de magia/encantamento por tick).
// FROST 50  - Numbing Cold: dano de gelo do jogador -> alvo com AttackDamageMult -0.3 por 5 s (renova, não acumula).
//             O modificador fica gravado no save, então a DLL guarda a lista no co-save e desfaz no load.
// FROST 100 - Freeze Necrosis: 10 s em que toda a animação do alvo (andar, golpe, conjurar) roda na
//             velocidade = Stamina atual / máxima, no mínimo 20%. Gancho: Character::UpdateAnimation.
// LIGHTNING 50  - Human Battery: dano de raio marca o alvo por 10 s (renova, não acumula). Se ele morrer
//                 marcado, explode: 200% da Magicka máxima dele em dano nos inimigos próximos.
// LIGHTNING 100 - Overcharge: 25% do dano de raio causado volta como Magicka; o que passaria do máximo
//                 vira dano em área (x2) nos inimigos em volta do jogador.
#include "PCH.h"
#include "Perks.h"

#include <chrono>
#include <mutex>
#include <thread>
#include <unordered_map>
#include <unordered_set>

namespace Perks
{
	namespace
	{
		std::mutex g_lock;
		std::unordered_map<std::string, std::int32_t> g_know;  // TAG -> nível

		struct Combustion
		{
			std::int32_t stacks{ 0 };
			double       last{ -10.0 };
			double       expire{ 0.0 };
		};
		std::unordered_map<RE::FormID, Combustion> g_combustion;
		std::unordered_map<RE::FormID, double>     g_burn;  // consumidos: fim da janela de morte (corpo carbonizado)

		thread_local bool tl_playerCaster = false;

		constexpr float kNumbAmount = 0.30f;   // AttackDamageMult
		constexpr float kBurstRadius = 450.0f;  // ~6,4 m

		struct Numb
		{
			double expire{ 0.0 };
			bool   applied{ false };
		};
		std::unordered_map<RE::FormID, Numb>   g_numb;     // FROST 50
		struct Necro
		{
			double end{ 0.0 };   // fim (renovado a cada golpe de gelo)
			float  speed{ 0.0f };  // deltas aplicados em SpeedMult / WeaponSpeedMult / LeftWeaponSpeedMult
			float  weap{ 0.0f };
			float  lweap{ 0.0f };
		};
		std::unordered_map<RE::FormID, Necro> g_necro;  // FROST 100
		std::unordered_map<RE::FormID, double> g_battery;  // LIGHTNING 50: fim
		double g_lastBurstLog = 0.0;

		// LIGHTNING 100: acumulado da janela atual do Overcharge
		constexpr float kOcMinDischarge = 5.0f;  // dano mínimo para descarregar (abaixo disso continua acumulando)
		float           g_ocRestored = 0.0f;
		float           g_ocOverflow = 0.0f;
		double          g_ocWindow = 0.0;

		// Diagnóstico do Melting Point: multiplicador de resistência por alvo (vanilla e com o perk)
		// e o dano de fogo somado; o Tick escreve o resumo quando o alvo para de tomar fogo.
		struct FireDbg
		{
			float  orig{ 1.0f };
			float  perk{ 1.0f };
			float  total{ 0.0f };
			double last{ 0.0 };
		};
		std::unordered_map<RE::MagicTarget*, float[2]> g_fireMult;  // [vanilla, com perk]
		std::unordered_map<RE::FormID, FireDbg>        g_fireDbg;

		double Now()
		{
			return std::chrono::duration<double>(std::chrono::steady_clock::now().time_since_epoch()).count();
		}

		std::int32_t Level(const std::string& a_tag)
		{
			std::scoped_lock l(g_lock);
			auto it = g_know.find(a_tag);
			return it != g_know.end() ? it->second : 0;
		}

		// Perks que o jogador desligou no menu (KNOWLEDGE > PERKS, botão ON/OFF): "TAG|50", "TAG|100".
		// Vai no co-save; sem registro = todos ligados.
		std::unordered_set<std::string> g_off;
		const std::unordered_set<std::string> kPerkTags{ "FIRE", "FROST", "LIGHTNING", "RITUAL", "FIRING", "CHANNELED",
			"AIMED", "SELF", "STATIONARY", "AOE", "CONCENTRATED", "CLOAK" };

		// tags com perk I/II (o II é o I mais forte): só um dos dois ligado por vez
		const std::unordered_set<std::string> kPairTags{ "RITUAL", "FIRING", "CHANNELED", "STATIONARY", "AOE", "CONCENTRATED" };

		std::string OffKey(const std::string& a_tag, std::int32_t a_tier)
		{
			return std::format("{}|{}", a_tag, a_tier);
		}

		// I/II com o nível em 100 (chamado com g_lock). a_reached = acabou de chegar a 100 agora: o II
		// sobrescreve o I (II liga, I desliga). Senão, se os dois estiverem ligados (save sem escolha), fica o II.
		// Devolve true se mudou algo.
		bool NormalizePairLocked(const std::string& a_tag, std::int32_t a_level, bool a_reached)
		{
			if (!kPairTags.contains(a_tag) || a_level < 100) {
				return false;
			}
			const auto k50 = OffKey(a_tag, 50);
			const auto k100 = OffKey(a_tag, 100);
			if (a_reached) {
				bool changed = g_off.erase(k100) > 0;
				changed = g_off.insert(k50).second || changed;
				return changed;
			}
			if (!g_off.contains(k50) && !g_off.contains(k100)) {
				g_off.insert(k50);
				return true;
			}
			return false;
		}

		// o jogo guarda strings sem diferenciar maiúsculas: "ready" pode chegar como "Ready", "UM_Action" como "um_action"
		bool IEq(const std::string& a_a, const char* a_b)
		{
			return _stricmp(a_a.c_str(), a_b) == 0;
		}

		// o perk desse tier está liberado (nível da tag) e ligado no menu
		bool HasTier(const std::string& a_tag, std::int32_t a_tier)
		{
			std::scoped_lock l(g_lock);
			auto it = g_know.find(a_tag);
			return it != g_know.end() && it->second >= a_tier && !g_off.contains(OffKey(a_tag, a_tier));
		}

		bool IsPlayer(const RE::TESObjectREFR* a_ref)
		{
			return a_ref && a_ref == RE::PlayerCharacter::GetSingleton();
		}

		float MaxAV(RE::Actor* a_actor, RE::ActorValue a_av)
		{
			return a_actor->AsActorValueOwner()->GetPermanentActorValue(a_av) +
			       a_actor->GetActorValueModifier(RE::ACTOR_VALUE_MODIFIER::kTemporary, a_av);
		}

		// Dano direto em inimigos do jogador (vivos, hostis, fora do time) perto de um ponto. Roda na thread principal.
		std::int32_t BurstEnemies(const RE::NiPoint3& a_center, float a_damage, RE::Actor* a_skip)
		{
			auto player = RE::PlayerCharacter::GetSingleton();
			auto lists = RE::ProcessLists::GetSingleton();
			if (!player || !lists || a_damage <= 0.0f) {
				return 0;
			}
			std::vector<RE::Actor*> targets;
			for (auto& h : lists->highActorHandles) {
				auto a = h.get();
				if (!a || a.get() == a_skip || a.get() == player || a->IsDead() || a->IsPlayerTeammate() || !a->IsHostileToActor(player)) {
					continue;
				}
				if (a->GetPosition().GetDistance(a_center) <= kBurstRadius) {
					targets.push_back(a.get());
				}
			}
			for (auto a : targets) {
				const float hp = a->AsActorValueOwner()->GetActorValue(RE::ActorValue::kHealth);
				if (hp - a_damage <= 0.0f) {
					a->KillImpl(player, a_damage, true, false);
				} else {
					a->AsActorValueOwner()->DamageActorValue(RE::ActorValue::kHealth, a_damage);
				}
			}
			return static_cast<std::int32_t>(targets.size());
		}

		// ---- FIRE 50: penetração de resistência
		struct AddTargetHook
		{
			static bool thunk(RE::MagicTarget* a_this, RE::MagicTarget::AddTargetData& a_data)
			{
				const bool prev = tl_playerCaster;
				tl_playerCaster = IsPlayer(a_data.caster);
				const bool r = func(a_this, a_data);
				tl_playerCaster = prev;
				return r;
			}
			static inline REL::Relocation<decltype(thunk)> func;
		};

		struct CheckResistanceHook
		{
			static float thunk(RE::MagicTarget* a_this, RE::MagicItem* a_item, RE::Effect* a_effect, RE::TESBoundObject* a_obj)
			{
				float m = func(a_this, a_item, a_effect, a_obj);
				if (tl_playerCaster && a_effect && a_effect->baseEffect &&
					a_effect->baseEffect->data.resistVariable == RE::ActorValue::kResistFire) {
					const float orig = m;
					if (HasTier("FIRE", 50) && m < 1.0f) {
						// m = 1 - resistência; ignora até 25 pontos, nunca passa de 1 (não vira bônus de dano)
						float nm = (std::min)(1.0f, m + 0.25f);
						SKSE::log::info("Melting Point: {} resist {:.0f}% -> {:.0f}%", a_effect->baseEffect->GetName(), (1.0f - m) * 100.0f, (1.0f - nm) * 100.0f);
						m = nm;
					}
					std::scoped_lock l(g_lock);
					auto& fm = g_fireMult[a_this];
					fm[0] = orig;
					fm[1] = m;
				}
				return m;
			}
			static inline REL::Relocation<decltype(thunk)> func;
		};

		// ---- FIRE 100: Combustion
		float ApplyCombustion(RE::Actor* a_target, float a_value)
		{
			auto player = RE::PlayerCharacter::GetSingleton();
			const double now = Now();
			// Essenciais caem em bleedout em vez de morrer: não reaplica enquanto estão caídos,
			// e cada alvo só pode ser consumido uma vez a cada 3 s (sem chamadas em sequência).
			if (a_target->AsActorState()->IsBleedingOut() || a_target->AsActorValueOwner()->GetActorValue(RE::ActorValue::kHealth) <= 0.0f) {
				return a_value;
			}
			std::int32_t stacks = 0;
			bool added = false;
			{
				std::scoped_lock l(g_lock);
				if (auto it = g_burn.find(a_target->GetFormID()); it != g_burn.end() && now < it->second - 7.0) {
					return a_value;
				}
				if (g_combustion.size() > 512) {
					std::erase_if(g_combustion, [now](const auto& kv) { return now > kv.second.expire; });
				}
				auto& c = g_combustion[a_target->GetFormID()];
				if (now > c.expire) {
					c.stacks = 0;
				}
				if (now - c.last >= 1.0) {
					c.stacks += 1;
					c.last = now;
					added = true;
				}
				c.expire = now + 5.0;
				stacks = c.stacks;
			}
			const float hp = a_target->AsActorValueOwner()->GetActorValue(RE::ActorValue::kHealth);
			const float threshold = player->AsActorValueOwner()->GetPermanentActorValue(RE::ActorValue::kMagicka) / 10.0f * stacks;
			if (added) {
				SKSE::log::info("Combustion: {} stacks {} | health {:.0f} | threshold {:.0f}", a_target->GetName(), stacks, hp, threshold);
			}
			if (hp + a_value < threshold) {
				SKSE::log::info("Combustion: {} consumed ({} stacks)", a_target->GetName(), stacks);
				{
					std::scoped_lock l(g_lock);
					g_combustion.erase(a_target->GetFormID());
					g_burn[a_target->GetFormID()] = now + 10.0;  // janela anti-repetição (3 s)
				}
				// No mesmo instante: explosão só visual (sem dano), fogo e brasas por 4 s. Quando as brasas
				// acabam, o Papyrus (UM_Magic.OnUMCombusted) troca o corpo pelo carbonizado / cinzas.
				// Essenciais não morrem (bleedout): só o efeito, sem troca.
				const bool essential = a_target->IsEssential();
				auto h = a_target->CreateRefHandle();
				SKSE::GetTaskInterface()->AddTask([h, essential]() {
					auto r = h.get();
					if (!r) {
						return;
					}
					if (auto boom = RE::TESForm::LookupByID<RE::BGSExplosion>(0x0EA517)) {  // FireballStormImpactExplosionNoDamage
						r->PlaceObjectAtMe(boom, false);
					}
					if (auto fire = RE::TESForm::LookupByID<RE::TESEffectShader>(0x01B212)) {  // FireFXShader
						r->ApplyEffectShader(fire, 4.0f);
					}
					// brasas do Atronach: o shader tem tempos próprios (~8 s visível, partículas/borda até ~15 s)
					// e ignora a duração pedida; a troca do corpo espera "combustionSwapDelay" (Config.json)
					if (auto embers = RE::TESForm::LookupByID<RE::TESEffectShader>(0x060DB7)) {  // AtronachFlameDeathFXS
						r->ApplyEffectShader(embers, 8.0f);
					}
					if (!essential) {
						SKSE::ModCallbackEvent ev{ "UM_Combusted", "", 0.0f, r.get() };
						SKSE::GetModCallbackEventSource()->SendEvent(&ev);
					}
				});
				return -(hp + 100.0f);  // o mesmo golpe do jogador vira letal (crédito do abate fica com ele)
			}
			return a_value;
		}

		void ApplyNumb(RE::Actor* a_target)
		{
			bool apply = false;
			{
				std::scoped_lock l(g_lock);
				auto& n = g_numb[a_target->GetFormID()];
				n.expire = Now() + 5.0;
				if (!n.applied) {
					n.applied = true;
					apply = true;
				}
			}
			if (apply) {
				auto h = a_target->GetHandle();
				SKSE::GetTaskInterface()->AddTask([h]() {
					if (auto a = h.get()) {
						auto av = a->AsActorValueOwner();
						const float before = av->GetActorValue(RE::ActorValue::kAttackDamageMult);
						av->ModActorValue(RE::ACTOR_VALUE_MODIFIER::kTemporary, RE::ActorValue::kAttackDamageMult, -kNumbAmount);
						SKSE::log::info("Numbing Cold: {} physical damage mult {:.2f} -> {:.2f}", a->GetName(), before, av->GetActorValue(RE::ActorValue::kAttackDamageMult));
					}
				});
			}
		}

		void ApplyNecrosis(RE::Actor* a_target)
		{
			{
				std::scoped_lock l(g_lock);
				g_necro[a_target->GetFormID()].end = Now() + 10.0;  // o timer (Tick) aplica a lentidão
			}
			// no máximo 1 linha por segundo: Stamina do alvo e a velocidade que ela dá
			static double s_lastLog = 0.0;
			const double now = Now();
			if (now - s_lastLog >= 1.0) {
				s_lastLog = now;
				const float st = a_target->AsActorValueOwner()->GetActorValue(RE::ActorValue::kStamina);
				const float mx = MaxAV(a_target, RE::ActorValue::kStamina);
				const float ratio = mx > 0.0f ? st / mx : 1.0f;
				SKSE::log::info("Freeze Necrosis: {} stamina {:.0f}/{:.0f} -> speed {:.0f}%", a_target->GetName(), st, mx, std::clamp(ratio, 0.2f, 1.0f) * 100.0f);
			}
		}

		void MarkBattery(RE::Actor* a_target)
		{
			std::scoped_lock l(g_lock);
			auto [it, fresh] = g_battery.insert_or_assign(a_target->GetFormID(), Now() + 10.0);
			if (fresh) {
				SKSE::log::info("Human Battery: {} marked", a_target->GetName());
			}
		}

		void Overcharge(float a_dealt)
		{
			const float gain = a_dealt * 0.25f;
			if (gain <= 0.0f) {
				return;
			}
			SKSE::GetTaskInterface()->AddTask([gain]() {
				auto player = RE::PlayerCharacter::GetSingleton();
				if (!player) {
					return;
				}
				auto av = player->AsActorValueOwner();
				const float cur = av->GetActorValue(RE::ActorValue::kMagicka);
				const float room = (std::max)(0.0f, MaxAV(player, RE::ActorValue::kMagicka) - cur);
				const float restore = (std::min)(gain, room);
				if (restore > 0.0f) {
					av->RestoreActorValue(RE::ActorValue::kMagicka, restore);
				}
				// o excedente acumula; o Tick descarrega tudo de uma vez a cada ~1 s (OverchargeTick)
				g_ocRestored += restore;
				g_ocOverflow += gain - restore;
				if (g_ocWindow <= 0.0) {
					g_ocWindow = Now();
				}
			});
		}

		// Roda no Tick (thread principal, 4x/s). Ganchos de dano também chegam por AddTask, então sem lock.
		void OverchargeTick(double a_now)
		{
			if (g_ocWindow <= 0.0 || a_now - g_ocWindow < 1.0) {
				return;
			}
			const float restored = g_ocRestored;
			const float dmg = g_ocOverflow * 2.0f;
			auto        player = RE::PlayerCharacter::GetSingleton();
			if (dmg >= kOcMinDischarge && player) {
				const auto hits = BurstEnemies(player->GetPosition(), dmg, nullptr);
				if (auto boom = RE::TESForm::LookupByID<RE::BGSExplosion>(0x03BF7A)) {  // ExplosionShockStorm01: azul (Lightning Storm), dano 0, sem efeito
					player->PlaceObjectAtMe(boom, false);
				}
				SKSE::log::info("Overcharge: +{:.1f} magicka | discharge {:.1f} damage, {} enemies", restored, dmg, hits);
				g_ocOverflow = 0.0f;
			} else if (restored > 0.0f) {
				SKSE::log::info("Overcharge: +{:.1f} magicka | overflow stored {:.1f} damage", restored, dmg);
			}
			g_ocRestored = 0.0f;
			// sem excedente guardado, fecha a janela; com excedente pequeno, espera juntar mais
			g_ocWindow = g_ocOverflow > 0.0f ? a_now : 0.0;
		}

		// Diagnóstico: loga o dano que o jogador recebe e se o atacante está com Numbing Cold.
		struct PlayerDamageHook
		{
			static void thunk(RE::PlayerCharacter* a_this, RE::Actor* a_attacker, float a_damage)
			{
				if (a_attacker && a_attacker != a_this) {
					bool numbed = false;
					{
						std::scoped_lock l(g_lock);
						auto it = g_numb.find(a_attacker->GetFormID());
						numbed = it != g_numb.end() && it->second.applied;
					}
					SKSE::log::info("Player hit: {} dano {:.1f} (atacante damage mult {:.2f}, numb {})",
						a_attacker->GetName(), std::abs(a_damage),
						a_attacker->AsActorValueOwner()->GetActorValue(RE::ActorValue::kAttackDamageMult),
						numbed ? "SIM" : "nao");
				}
				func(a_this, a_attacker, a_damage);
			}
			static inline REL::Relocation<decltype(thunk)> func;
		};

		// Kind 0 = ValueModifierEffect (fogo), 1 = DualValueModifierEffect (gelo: Health+Stamina,
		// raio: Health+Magicka) — cada classe tem a própria vfunc 0x20, então são dois ganchos.
		template <int Kind>
		struct ModifyActorValueHook
		{
			static void thunk(RE::ValueModifierEffect* a_this, RE::Actor* a_actor, float a_value, RE::ActorValue a_av)
			{
				auto mgef = a_this ? a_this->GetBaseObject() : nullptr;
				static int s_seen = 0;
				if (s_seen < 5 && mgef && a_actor) {
					++s_seen;
					SKSE::log::info("ModifyActorValue hook ok: {} on {} av {} (efeito {}) valor {:.2f} hostil {}", mgef->GetName(), a_actor->GetName(), static_cast<int>(a_av), static_cast<int>(a_this->actorValue), a_value, mgef->IsDetrimental());
				}
				// Dano: efeito hostil em Health. O sinal do valor depende do caminho da engine
				// (hostil pode chegar positivo e ser negado lá dentro), então usamos |valor|.
				const bool damage = mgef && a_value != 0.0f && (a_value < 0.0f || mgef->IsDetrimental());
				// a engine passa kNone (-1) aqui; o atributo real fica no próprio efeito
				const auto av = (a_av == RE::ActorValue::kNone && a_this) ? a_this->actorValue : a_av;
				if (a_actor && av == RE::ActorValue::kHealth && damage && !IsPlayer(a_actor) && !a_actor->IsDead()) {
					auto caster = a_this->caster.get();
					if (caster && IsPlayer(caster.get())) {
						const auto res = mgef->data.resistVariable;
						// CHANNELED: dano crescente enquanto o jogador canaliza a mesma magia
						if (const float cm = ChannelDamageMult(a_this->spell); cm > 1.0f) {
							const float raw = a_value;
							a_value *= cm;
							static double s_lastChanLog = 0.0;
							if (const double now = Now(); now - s_lastChanLog >= 1.0) {
								s_lastChanLog = now;
								SKSE::log::info("Intensifying Channeling: {} em {} | dano deste tick {:.2f} -> {:.2f} (x{:.2f})", a_this->spell->GetName(),
									a_actor->GetName(), std::abs(raw), std::abs(a_value), cm);
							}
						}
						const float sign = a_value < 0.0f ? -1.0f : 1.0f;
						const float dmg = a_value * sign;  // sempre positivo
						if (res == RE::ActorValue::kResistFire) {
							std::scoped_lock l(g_lock);
							auto& d = g_fireDbg[a_actor->GetFormID()];
							if (auto it = g_fireMult.find(a_actor->AsMagicTarget()); it != g_fireMult.end()) {
								d.orig = it->second[0];
								d.perk = it->second[1];
							}
							d.total += dmg;
							d.last = Now();
						}
						if (res == RE::ActorValue::kResistFire && HasTier("FIRE", 100)) {
							a_value = sign * -ApplyCombustion(a_actor, -dmg);
						} else if (res == RE::ActorValue::kResistFrost) {
							if (HasTier("FROST", 50)) {
								ApplyNumb(a_actor);
							}
							if (HasTier("FROST", 100)) {
								ApplyNecrosis(a_actor);
							}
						} else if (res == RE::ActorValue::kResistShock) {
							if (HasTier("LIGHTNING", 50)) {
								MarkBattery(a_actor);
							}
							if (HasTier("LIGHTNING", 100)) {
								const float hp = a_actor->AsActorValueOwner()->GetActorValue(RE::ActorValue::kHealth);
								Overcharge((std::min)(dmg, (std::max)(0.0f, hp)));
							}
						}
					}
				}
				func(a_this, a_actor, a_value, a_av);
			}
			static inline REL::Relocation<decltype(thunk)> func;
		};

		// ---- FROST: Freeze Necrosis (velocidade) e fim do Numbing Cold, num timer de 0,25 s.
		// (O gancho em Character::UpdateAnimation não era chamado para NPCs.) A lentidão usa valores
		// de ator que a engine sempre respeita: SpeedMult (deslocamento) e WeaponSpeedMult /
		// LeftWeaponSpeedMult (ataques). Os deltas aplicados ficam guardados para desfazer no fim.
		float NecroTarget(RE::Actor* a_actor, RE::ActorValue a_av, float a_applied, float a_factor)
		{
			const float base = a_actor->AsActorValueOwner()->GetActorValue(a_av) - a_applied;
			// WeaponSpeedMult 0 (ou menos) = "1x" para a engine: nesse caso o valor final vira o próprio fator.
			// (Antes somava só o fator: com a base negativa o resultado dava 0 = ataque em velocidade normal.)
			return base > 0.0f ? base * (a_factor - 1.0f) : a_factor - base;
		}

		// Load: desfaz um delta nosso que foi junto no save, MAS só se o modificador temporário do ator ainda
		// tem esse delta. Nem todo NPC traz os modificadores no save: desfazer sem ter vindo deixava o valor
		// errado (ex.: WeaponSpeedMult -0,2 -> o Freeze Necrosis seguinte dava 0 = ataque normal; SpeedMult +80).
		std::string UndoSaved(RE::Actor* a_actor, RE::ActorValue a_av, const char* a_name, float a_delta)
		{
			if (std::abs(a_delta) < 0.001f) {
				return {};
			}
			const float tmp = a_actor->GetActorValueModifier(RE::ACTOR_VALUE_MODIFIER::kTemporary, a_av);
			const bool  saved = a_delta > 0.0f ? tmp >= a_delta - 0.01f : tmp <= a_delta + 0.01f;
			if (saved) {
				a_actor->AsActorValueOwner()->ModActorValue(RE::ACTOR_VALUE_MODIFIER::kTemporary, a_av, -a_delta);
			}
			return std::format(" | {} {:+.2f}: {} (modificador temporário era {:+.2f})", a_name, a_delta,
				saved ? "veio no save, desfeito" : "NÃO veio no save, nada a desfazer", tmp);
		}

		bool SetDelta(RE::Actor* a_actor, RE::ActorValue a_av, float& a_applied, float a_target)
		{
			const float diff = a_target - a_applied;
			if (std::abs(diff) < 0.001f) {
				return false;
			}
			a_actor->AsActorValueOwner()->ModActorValue(RE::ACTOR_VALUE_MODIFIER::kTemporary, a_av, diff);
			a_applied = a_target;
			return true;
		}

		void Tick()
		{
			const double now = Now();
			OverchargeTick(now);
			CastTick();
			std::vector<RE::FormID>                 unnumb;
			std::vector<std::pair<RE::FormID, Necro>> necros;
			{
				std::scoped_lock l(g_lock);
				// resumo do fogo: alvo sem tomar fogo há 0,75 s
				for (auto it = g_fireDbg.begin(); it != g_fireDbg.end();) {
					if (now - it->second.last < 0.75) {
						++it;
						continue;
					}
					const auto& d = it->second;
					auto        a = RE::TESForm::LookupByID<RE::Actor>(it->first);
					const float without = d.perk > 0.0f ? d.total * d.orig / d.perk : d.total;
					SKSE::log::info("Fire debug: {} tomou {:.1f} de fogo | resist do alvo {:.0f}% -> {:.0f}% | sem Melting Point seria {:.1f} ({:+.0f}%)",
						a ? a->GetName() : "?", d.total, (1.0f - d.orig) * 100.0f, (1.0f - d.perk) * 100.0f, without,
						without > 0.0f ? (d.total / without - 1.0f) * 100.0f : 0.0f);
					it = g_fireDbg.erase(it);
				}
				if (g_fireMult.size() > 256) {
					g_fireMult.clear();
				}
				for (auto it = g_numb.begin(); it != g_numb.end();) {
					if (now > it->second.expire) {
						if (it->second.applied) {
							unnumb.push_back(it->first);
						}
						it = g_numb.erase(it);
					} else {
						++it;
					}
				}
				necros.assign(g_necro.begin(), g_necro.end());
			}
			for (auto id : unnumb) {
				if (auto a = RE::TESForm::LookupByID<RE::Actor>(id)) {
					a->AsActorValueOwner()->ModActorValue(RE::ACTOR_VALUE_MODIFIER::kTemporary, RE::ActorValue::kAttackDamageMult, kNumbAmount);
					SKSE::log::info("Numbing Cold: {} ended", a->GetName());
				}
			}
			for (auto& [id, n] : necros) {
				auto       a = RE::TESForm::LookupByID<RE::Actor>(id);
				const bool active = a && now <= n.end && !a->IsDead();
				Necro      upd = n;
				if (a) {
					float f = 1.0f;
					if (active) {
						const float mx = MaxAV(a, RE::ActorValue::kStamina);
						f = mx > 0.0f ? a->AsActorValueOwner()->GetActorValue(RE::ActorValue::kStamina) / mx : 1.0f;
						f = (std::clamp)(f, 0.2f, 1.0f);
					}
					const bool moved = SetDelta(a, RE::ActorValue::kSpeedMult, upd.speed, active ? NecroTarget(a, RE::ActorValue::kSpeedMult, upd.speed, f) : 0.0f);
					SetDelta(a, RE::ActorValue::kWeaponSpeedMult, upd.weap, active ? NecroTarget(a, RE::ActorValue::kWeaponSpeedMult, upd.weap, f) : 0.0f);
					SetDelta(a, RE::ActorValue::kLeftWeaponSpeedMultiply, upd.lweap, active ? NecroTarget(a, RE::ActorValue::kLeftWeaponSpeedMultiply, upd.lweap, f) : 0.0f);
					// o que o jogo está usando de fato (no máximo 1 linha a cada 2 s)
					static double s_lastVal = 0.0;
					if (active && now - s_lastVal >= 2.0) {
						s_lastVal = now;
						auto avo = a->AsActorValueOwner();
						SKSE::log::info("Freeze Necrosis: {} fator {:.2f} | SpeedMult {:.0f} (delta {:+.0f}) | WeaponSpeedMult {:.2f} (delta {:+.2f}) | LeftWeaponSpeed {:.2f} (delta {:+.2f})",
							a->GetName(), f, avo->GetActorValue(RE::ActorValue::kSpeedMult), upd.speed, avo->GetActorValue(RE::ActorValue::kWeaponSpeedMult), upd.weap,
							avo->GetActorValue(RE::ActorValue::kLeftWeaponSpeedMultiply), upd.lweap);
					}
					if (moved) {
						// SpeedMult só vale depois que a engine recalcula o movimento: um toque no CarryWeight força isso
						auto av = a->AsActorValueOwner();
						av->ModActorValue(RE::ACTOR_VALUE_MODIFIER::kTemporary, RE::ActorValue::kCarryWeight, 0.01f);
						av->ModActorValue(RE::ACTOR_VALUE_MODIFIER::kTemporary, RE::ActorValue::kCarryWeight, -0.01f);
					}
				}
				std::scoped_lock l(g_lock);
				auto it = g_necro.find(id);
				if (it == g_necro.end()) {
					continue;
				}
				if (!active) {
					g_necro.erase(it);
					if (a) {
						SKSE::log::info("Freeze Necrosis: {} ended", a->GetName());
					}
				} else {
					it->second.speed = upd.speed;  // o fim (end) pode ter sido renovado por outro golpe
					it->second.weap = upd.weap;
					it->second.lweap = upd.lweap;
				}
			}
		}

		void StartTicker()
		{
			static std::once_flag once;
			std::call_once(once, []() {
				std::thread([]() {
					for (;;) {
						std::this_thread::sleep_for(std::chrono::milliseconds(250));
						if (auto tasks = SKSE::GetTaskInterface()) {
							tasks->AddTask(Tick);
						}
					}
				}).detach();
			});
		}

		// ---- LIGHTNING 50: explosão na morte
		struct DeathSink : RE::BSTEventSink<RE::TESDeathEvent>
		{
			RE::BSEventNotifyControl ProcessEvent(const RE::TESDeathEvent* a_event, RE::BSTEventSource<RE::TESDeathEvent>*) override
			{
				if (!a_event || !a_event->dead || !a_event->actorDying) {
					return RE::BSEventNotifyControl::kContinue;
				}
				auto dying = a_event->actorDying->As<RE::Actor>();
				if (!dying) {
					return RE::BSEventNotifyControl::kContinue;
				}
				bool boom = false;
				{
					std::scoped_lock l(g_lock);
					if (auto it = g_battery.find(dying->GetFormID()); it != g_battery.end()) {
						boom = Now() <= it->second;
						g_battery.erase(it);
					}
				}
				if (boom) {
					const float dmg = MaxAV(dying, RE::ActorValue::kMagicka) * 2.0f;
					const auto hits = BurstEnemies(dying->GetPosition(), dmg, dying);
					SKSE::log::info("Human Battery: {} exploded for {:.0f} ({} enemies)", dying->GetName(), dmg, hits);
					// visual: explosão de raio sem dano (o dano real é o BurstEnemies) e o corpo eletrificado
					auto h = dying->CreateRefHandle();
					SKSE::GetTaskInterface()->AddTask([h]() {
						auto r = h.get();
						if (!r) {
							return;
						}
						if (auto boom = RE::TESForm::LookupByID<RE::BGSExplosion>(0x0D13E8)) {  // ExplosionShockMass01 (dano 0)
							r->PlaceObjectAtMe(boom, false);
						}
						if (auto shock = RE::TESForm::LookupByID<RE::TESEffectShader>(0x057C67)) {  // ShockFXShader
							r->ApplyEffectShader(shock, 15.0f);
						}
					});
				}
				return RE::BSEventNotifyControl::kContinue;
			}
		};
		DeathSink g_deathSink;

		// ---- co-save: quem estava com Numbing Cold quando o jogo foi salvo (o modificador foi junto no save)
		constexpr std::uint32_t kNumbRecord = 'NUMB';
		constexpr std::uint32_t kNecroRecord = 'NECR';
		constexpr std::uint32_t kOffRecord = 'POFF';  // perks desligados no menu

		// ---- menu KNOWLEDGE > PERKS: botão ON/OFF de cada perk liberado
		// O menu manda skse.SendModEvent("UM_Perk", "TAG|tier|1 ou 0") (o Papyrus não escuta esse evento)
		// e a DLL responde chamando _root.umPerkOff no menu com a lista dos desligados ("AIMED|100,FIRE|50").
		// Ao abrir, o menu pede a lista ("UM_Perk" "get"); no "ready" do menu (UM_Action) a DLL também manda.
		// Os nomes vêm sem garantia de maiúsculas (BSFixedString): comparar com IEq.
		// a_why != nullptr: registra no log (abertura do menu, nível 100); nos cliques o log já tem a linha do clique.
		void PushPerkState(const char* a_why = nullptr)
		{
			std::vector<std::string> keys;
			{
				std::scoped_lock l(g_lock);
				keys.assign(g_off.begin(), g_off.end());
			}
			std::sort(keys.begin(), keys.end());
			std::string s;
			for (auto& k : keys) {
				s += (s.empty() ? "" : ",") + k;
			}
			const std::string why = a_why ? a_why : "";
			SKSE::GetTaskInterface()->AddUITask([s, why]() {
				auto ui = RE::UI::GetSingleton();
				auto menu = ui ? ui->GetMenu("CustomMenu"sv) : RE::GPtr<RE::IMenu>();
				const bool open = menu && menu->uiMovie;
				if (open) {
					RE::GFxValue arg(s.c_str());
					menu->uiMovie->Invoke("_root.umPerkOff", nullptr, &arg, 1);
				}
				if (!why.empty()) {
					SKSE::log::info("Perks: lista de desligados {} ({}) | {}", open ? "enviada ao menu" : "não enviada, menu fechado", why, s.empty() ? "nenhum" : s);
				}
			});
		}

		struct PerkMenuSink : public RE::BSTEventSink<SKSE::ModCallbackEvent>
		{
			RE::BSEventNotifyControl ProcessEvent(const SKSE::ModCallbackEvent* a_event, RE::BSTEventSource<SKSE::ModCallbackEvent>*) override
			{
				if (!a_event) {
					return RE::BSEventNotifyControl::kContinue;
				}
				const std::string name = a_event->eventName.c_str();
				const std::string arg = a_event->strArg.c_str();
				if (IEq(name, "UM_Action") && IEq(arg, "ready")) {
					PushPerkState("menu abriu");
				} else if (IEq(name, "UM_Perk")) {
					if (IEq(arg, "get")) {
						PushPerkState("menu pediu");
						return RE::BSEventNotifyControl::kContinue;
					}
					{
						// "TAG|tier|1" liga, "TAG|tier|0" desliga
						std::vector<std::string> p;
						for (std::size_t a = 0;;) {
							const auto b = arg.find('|', a);
							p.push_back(arg.substr(a, b == std::string::npos ? std::string::npos : b - a));
							if (b == std::string::npos) {
								break;
							}
							a = b + 1;
						}
						std::string tag = p.empty() ? "" : p[0];
						for (auto& ch : tag) {
							ch = static_cast<char>(std::toupper(static_cast<unsigned char>(ch)));
						}
						const std::int32_t tier = p.size() >= 2 ? std::atoi(p[1].c_str()) : 0;
						const bool         on = p.size() >= 3 && p[2] == "1";
						if (p.size() < 3 || !kPerkTags.contains(tag) || (tier != 50 && tier != 100)) {
							SKSE::log::info("Perks: pedido do menu ignorado ('{}')", arg);
						} else {
							bool       changed = false;
							const bool pair = kPairTags.contains(tag);
							{
								std::scoped_lock l(g_lock);
								changed = on ? g_off.erase(OffKey(tag, tier)) > 0 : g_off.insert(OffKey(tag, tier)).second;
								if (on && pair) {  // I/II: ligar um desliga o outro
									g_off.insert(OffKey(tag, tier == 50 ? 100 : 50));
								}
							}
							SKSE::log::info("Perks: {} {} {} pelo menu{}{}", tag, tier, on ? "LIGADO" : "DESLIGADO", changed ? "" : " (já estava)",
								on && pair ? std::format(" | {} {} desligado (I/II: só um por vez)", tag, tier == 50 ? 100 : 50) : "");
						}
					}
					PushPerkState();
				}
				return RE::BSEventNotifyControl::kContinue;
			}
		};
		PerkMenuSink g_perkMenuSink;

		void OnSave(SKSE::SerializationInterface* a_intfc)
		{
			{
				std::vector<std::string> keys;
				{
					std::scoped_lock l(g_lock);
					keys.assign(g_off.begin(), g_off.end());
				}
				if (a_intfc->OpenRecord(kOffRecord, 1)) {
					a_intfc->WriteRecordData(static_cast<std::uint32_t>(keys.size()));
					for (auto& k : keys) {
						a_intfc->WriteRecordData(static_cast<std::uint32_t>(k.size()));
						a_intfc->WriteRecordData(k.data(), static_cast<std::uint32_t>(k.size()));
					}
				}
			}
			std::vector<RE::FormID> ids;
			{
				std::scoped_lock l(g_lock);
				for (auto& [id, n] : g_numb) {
					if (n.applied) {
						ids.push_back(id);
					}
				}
			}
			if (a_intfc->OpenRecord(kNumbRecord, 1)) {
				const auto n = static_cast<std::uint32_t>(ids.size());
				a_intfc->WriteRecordData(n);
				for (auto id : ids) {
					a_intfc->WriteRecordData(id);
				}
			}
			std::vector<std::pair<RE::FormID, Necro>> necros;
			{
				std::scoped_lock l(g_lock);
				necros.assign(g_necro.begin(), g_necro.end());
			}
			if (a_intfc->OpenRecord(kNecroRecord, 1)) {
				const auto n = static_cast<std::uint32_t>(necros.size());
				a_intfc->WriteRecordData(n);
				for (auto& [id, ne] : necros) {
					a_intfc->WriteRecordData(id);
					a_intfc->WriteRecordData(ne.speed);
					a_intfc->WriteRecordData(ne.weap);
					a_intfc->WriteRecordData(ne.lweap);
				}
			}
			CastSave(a_intfc);
		}

		void OnLoad(SKSE::SerializationInterface* a_intfc)
		{
			std::uint32_t type, version, length;
			struct OffSeen  // registra no fim do load se o save não tinha o perfil de perks
			{
				bool seen = false;
				~OffSeen()
				{
					if (!seen) {
						SKSE::log::info("Perks: este save não tem perfil de perks salvo: todos ligados (I/II: fica o II no nível 100)");
					}
				}
			} offSeen;
			while (a_intfc->GetNextRecordInfo(type, version, length)) {
				if (type == kOffRecord) {
					offSeen.seen = true;
					std::uint32_t n = 0;
					a_intfc->ReadRecordData(n);
					std::vector<std::string> keys;
					for (std::uint32_t i = 0; i < n && i < 64; ++i) {
						std::uint32_t len = 0;
						a_intfc->ReadRecordData(len);
						if (len > 64) {
							break;
						}
						std::string k(len, '\0');
						a_intfc->ReadRecordData(k.data(), len);
						keys.push_back(k);
					}
					{
						std::scoped_lock l(g_lock);
						g_off.clear();
						g_off.insert(keys.begin(), keys.end());
					}
					std::string s;
					for (auto& k : keys) {
						s += (s.empty() ? "" : ", ") + k;
					}
					SKSE::log::info("Perks: desligados neste save: {}", s.empty() ? "nenhum" : s);
					continue;
				}
				if (CastLoad(a_intfc, type)) {
					continue;
				}
				if (type == kNecroRecord) {
					// os modificadores de velocidade foram junto no save: desfaz
					std::uint32_t n = 0;
					a_intfc->ReadRecordData(n);
					for (std::uint32_t i = 0; i < n; ++i) {
						RE::FormID id = 0, fixed = 0;
						float      sp = 0.0f, w = 0.0f, lw = 0.0f;
						a_intfc->ReadRecordData(id);
						a_intfc->ReadRecordData(sp);
						a_intfc->ReadRecordData(w);
						a_intfc->ReadRecordData(lw);
						if (!a_intfc->ResolveFormID(id, fixed)) {
							continue;
						}
						if (auto a = RE::TESForm::LookupByID<RE::Actor>(fixed)) {
							std::string note = UndoSaved(a, RE::ActorValue::kSpeedMult, "SpeedMult", sp);
							note += UndoSaved(a, RE::ActorValue::kWeaponSpeedMult, "WeaponSpeedMult", w);
							note += UndoSaved(a, RE::ActorValue::kLeftWeaponSpeedMultiply, "LeftWeaponSpeed", lw);
							SKSE::log::info("Freeze Necrosis: {} restored after load{}", a->GetName(), note);
						}
					}
					continue;
				}
				if (type != kNumbRecord) {
					continue;
				}
				std::uint32_t n = 0;
				a_intfc->ReadRecordData(n);
				for (std::uint32_t i = 0; i < n; ++i) {
					RE::FormID id = 0, fixed = 0;
					a_intfc->ReadRecordData(id);
					if (!a_intfc->ResolveFormID(id, fixed)) {
						continue;
					}
					if (auto a = RE::TESForm::LookupByID<RE::Actor>(fixed)) {
						SKSE::log::info("Numbing Cold: {} restored after load{}", a->GetName(),
							UndoSaved(a, RE::ActorValue::kAttackDamageMult, "AttackDamageMult", -kNumbAmount));
					}
				}
			}
		}

		void OnRevert(SKSE::SerializationInterface*)
		{
			std::scoped_lock l(g_lock);
			g_off.clear();  // save sem o registro (ou jogo novo): todos ligados
			g_numb.clear();
			g_necro.clear();
			g_battery.clear();
			g_combustion.clear();
			g_burn.clear();
			CastRevert();
		}

		// ---- natives
		void SetKnowledge(RE::StaticFunctionTag*, RE::BSFixedString a_tag, std::int32_t a_level)
		{
			std::string tag = a_tag.c_str();
			for (auto& ch : tag) {
				ch = static_cast<char>(std::toupper(static_cast<unsigned char>(ch)));
			}
			std::int32_t old = -1;
			bool         pairChanged = false;  // I/II mudou por causa do nível 100
			{
				std::scoped_lock l(g_lock);
				if (auto it = g_know.find(tag); it != g_know.end()) {
					old = it->second;
				}
				g_know[tag] = a_level;
				// old -1 = primeiro valor depois do load (não é "chegar a 100"; só arruma se os dois estiverem ligados)
				pairChanged = NormalizePairLocked(tag, a_level, old >= 0 && old < 100 && a_level >= 100);
			}
			if (old != a_level && kPerkTags.contains(tag)) {
				SKSE::log::info("Knowledge: {} {} -> {}", tag, old, a_level);
			}
			if (pairChanged) {
				SKSE::log::info("Perks: {} {} -> II ligado, I desligado (I/II: o II sobrescreve o I no nível 100)", tag,
					old >= 0 && old < 100 ? "chegou a 100" : "em 100 sem escolha salva");
				PushPerkState("nível 100");
			}
		}

		std::int32_t GetKnowledge(RE::StaticFunctionTag*, RE::BSFixedString a_tag)
		{
			std::string tag = a_tag.c_str();
			for (auto& ch : tag) {
				ch = static_cast<char>(std::toupper(static_cast<unsigned char>(ch)));
			}
			return Level(tag);
		}
	}

	std::int32_t KnowledgeLevel(const std::string& a_tag)
	{
		return Level(a_tag);
	}

	bool Has(const std::string& a_tag, std::int32_t a_tier)
	{
		return HasTier(a_tag, a_tier);
	}

	std::int32_t Tier(const std::string& a_tag)
	{
		return HasTier(a_tag, 100) ? 100 : HasTier(a_tag, 50) ? 50 : 0;
	}

	void Install()
	{
		CastInstall();
		// Character: vtable[4] é a do MagicTarget (TESForm, BSHandleRefObject, 2 da animação, MagicTarget...)
		REL::Relocation<std::uintptr_t> mt{ RE::VTABLE_Character[4] };
		AddTargetHook::func = mt.write_vfunc(0x01, AddTargetHook::thunk);
		CheckResistanceHook::func = mt.write_vfunc(0x0A, CheckResistanceHook::thunk);
		REL::Relocation<std::uintptr_t> vm{ RE::VTABLE_ValueModifierEffect[0] };
		ModifyActorValueHook<0>::func = vm.write_vfunc(0x20, ModifyActorValueHook<0>::thunk);
		REL::Relocation<std::uintptr_t> dvm{ RE::VTABLE_DualValueModifierEffect[0] };
		ModifyActorValueHook<1>::func = dvm.write_vfunc(0x20, ModifyActorValueHook<1>::thunk);
		REL::Relocation<std::uintptr_t> pc{ RE::VTABLE_PlayerCharacter[0] };
		PlayerDamageHook::func = pc.write_vfunc(0x104, PlayerDamageHook::thunk);
		auto ser = SKSE::GetSerializationInterface();
		ser->SetUniqueID('UMAG');
		ser->SetSaveCallback(OnSave);
		ser->SetLoadCallback(OnLoad);
		ser->SetRevertCallback(OnRevert);
		SKSE::log::info("perks: ganchos instalados (AddTarget, CheckResistance, ModifyActorValue x2)");
	}

	void Register(RE::BSScript::IVirtualMachine* a_vm)
	{
		constexpr auto cls = "UM_Native"sv;
		a_vm->RegisterFunction("SetKnowledge"sv, cls, SetKnowledge, true);
		a_vm->RegisterFunction("GetKnowledge"sv, cls, GetKnowledge, true);
	}

	void OnGameLoad()
	{
		std::scoped_lock l(g_lock);
		g_know.clear();  // o Papyrus manda os níveis de novo no load (os estados por alvo saem no OnRevert)
	}

	void OnDataLoaded()
	{
		if (auto src = RE::ScriptEventSourceHolder::GetSingleton()) {
			src->AddEventSink<RE::TESDeathEvent>(&g_deathSink);
		}
		if (auto mod = SKSE::GetModCallbackEventSource()) {
			mod->AddEventSink(&g_perkMenuSink);  // botões ON/OFF do menu de perks
		}
		CastDataLoaded();
		StartTicker();
		// Corpos carbonizados (TreasBurntCorpse01-05, Skyrim.esm) guardam o inventário de quem foi
		// consumido pela Combustion: sem "Respawns", o reset da célula não troca esse loot pelo vanilla.
		for (RE::FormID id = 0x042745; id <= 0x042749; ++id) {
			if (auto c = RE::TESForm::LookupByID<RE::TESObjectCONT>(id)) {
				c->data.flags.reset(RE::CONT_DATA::Flag::kRespawn);
			}
		}
	}
}

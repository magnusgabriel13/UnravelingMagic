// Perks de knowledge das tags de forma (aba KNOWLEDGE > PERKS), parte 5:
// RITUAL      50/100 - Efficient Ritualist I/II: carga das magias 50% / 100% mais rápida.
// FIRING      50/100 - The Loose Mage Cannon I/II: 25% / 50% de chance de lançar junto outra magia FIRING
//                      conhecida da mesma dificuldade, na mesma direção.
// CHANNELED   50/100 - Intensifying Channeling I/II: dano cresce até +50% / +100% em 10 s de canalização.
// AIMED       50     - Compressed Arcana Launcher: projéteis de magia 11x mais rápidos (+1000%).
//             100    - Magical Ricochet: projétil que acerta um inimigo ricocheteia nos inimigos a até 12 m.
// SELF        50     - Magically Augmented Boots: +50% de velocidade enquanto sob uma magia SELF.
//             100    - Metamagical Selfishness: lançar uma SELF lança junto outra SELF conhecida que não esteja ativa.
// STATIONARY  50/100 - Proactive Preparations I/II: em combate, a última runa é posta sob o jogador a cada 30 s / 15 s.
// AOE         50/100 - AA OE / AAA OE: raio das explosões de magia +25% / +50%.
// CONCENTRATED 50/100 - Effects Roulette I/II: a cada 10 s / 5 s, acertar com uma magia CONCENTRATED aplica
//                      frenzy, paralysis, calm ou fear por 1 s.
// CLOAK       50     - Always Cloaked: o último cloak é ativado ao entrar em combate e mantido até o fim.
//             100    - Null Cloak: +25% de resistência a magia enquanto um cloak está ativo.
#include "PCH.h"
#include "Perks.h"

#include <fstream>
#include <mutex>
#include <random>
#include <sstream>
#include <unordered_map>
#include <unordered_set>

namespace Perks
{
	namespace
	{
		using CS = RE::MagicSystem::CastingSource;

		// ---- tags das magias (Spells.json): "Nome|ESCOLA|DIFICULDADE|CHAVE:VAL,VAL;CHAVE:VAL"
		struct SpellInfo
		{
			std::string                     diff;
			std::unordered_set<std::string> tags;
		};
		std::unordered_map<std::string, SpellInfo> g_spells;  // nome em minúsculas
		// 0.1.5: pelo FormID (colunas 5 e 6 do Spells.json), que não muda com a tradução do jogo
		std::unordered_map<RE::FormID, SpellInfo> g_spellsById;

		std::string Lower(std::string s)
		{
			for (auto& c : s) {
				c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
			}
			return s;
		}

		std::vector<std::string> Split(const std::string& s, char d)
		{
			std::vector<std::string> out;
			std::string              cur;
			std::istringstream       in(s);
			while (std::getline(in, cur, d)) {
				out.push_back(cur);
			}
			return out;
		}

		void LoadSpellTags()
		{
			std::ifstream f("Data/SKSE/Plugins/StorageUtilData/UnravelingMagic/Spells.json");
			if (!f) {
				SKSE::log::warn("perks: Spells.json não encontrado; tags vêm só dos dados da magia");
				return;
			}
			std::stringstream ss;
			ss << f.rdbuf();
			const std::string txt = ss.str();
			static const std::unordered_set<std::string> schools{ "ALTERATION", "CONJURATION", "DESTRUCTION", "ILLUSION", "RESTORATION" };
			std::size_t pos = 0;
			while ((pos = txt.find('"', pos)) != std::string::npos) {
				const auto end = txt.find('"', pos + 1);
				if (end == std::string::npos) {
					break;
				}
				const auto str = txt.substr(pos + 1, end - pos - 1);
				pos = end + 1;
				const auto p = Split(str, '|');
				if (p.size() < 4 || !schools.contains(p[1])) {
					continue;
				}
				SpellInfo info;
				info.diff = p[2];
				for (auto& kv : Split(p[3], ';')) {
					const auto c = kv.find(':');
					if (c == std::string::npos) {
						continue;
					}
					for (auto& v : Split(kv.substr(c + 1), ',')) {
						info.tags.insert(v);
					}
				}
				if (p.size() >= 6 && !p[4].empty() && !p[5].empty()) {
					auto dh = RE::TESDataHandler::GetSingleton();
					RE::FormID local = 0;
					try {
						local = static_cast<RE::FormID>(std::stoul(p[4]));
					} catch (...) {
						local = 0;
					}
					if (dh && local && dh->LookupModByName(p[5])) {
						if (auto sp = dh->LookupForm<RE::SpellItem>(local, p[5])) {
							g_spellsById[sp->GetFormID()] = info;
						}
					}
				}
				g_spells[Lower(p[0])] = std::move(info);
			}
			SKSE::log::info("perks: {} magias com tags (Spells.json), {} pelo FormID", g_spells.size(), g_spellsById.size());
		}

		// Tags da magia: pelo FormID; se não houver, pelo nome (magias de patches e jogos em inglês).
		const SpellInfo* FindSpell(const RE::MagicItem* a_spell)
		{
			if (!a_spell) {
				return nullptr;
			}
			if (auto it = g_spellsById.find(a_spell->GetFormID()); it != g_spellsById.end()) {
				return &it->second;
			}
			if (auto it = g_spells.find(Lower(a_spell->GetName())); it != g_spells.end()) {
				return &it->second;
			}
			return nullptr;
		}

		bool IsCloak(const RE::MagicItem* a_spell)
		{
			for (auto e : a_spell->effects) {
				if (e && e->baseEffect && e->baseEffect->GetArchetype() == RE::EffectSetting::Archetype::kCloak) {
					return true;
				}
			}
			return false;
		}

		// Tag da magia: Spells.json; magias fora da lista usam o que os dados da engine dizem.
		bool Has(const RE::MagicItem* a_spell, const char* a_tag)
		{
			if (!a_spell) {
				return false;
			}
			const std::string tag = a_tag;
			if (auto info = FindSpell(a_spell)) {
				return info->tags.contains(tag);
			}
			using CT = RE::MagicSystem::CastingType;
			using DL = RE::MagicSystem::Delivery;
			if (tag == "FIRING") return a_spell->GetCastingType() == CT::kFireAndForget;
			if (tag == "CHANNELED") return a_spell->GetCastingType() == CT::kConcentration;
			if (tag == "SELF") return a_spell->GetDelivery() == DL::kSelf;
			if (tag == "AIMED") return a_spell->GetDelivery() == DL::kAimed;
			if (tag == "STATIONARY") return a_spell->GetDelivery() == DL::kTargetLocation;
			if (tag == "CLOAK") return IsCloak(a_spell);
			return false;
		}

		std::string Diff(const RE::MagicItem* a_spell)
		{
			if (auto info = FindSpell(a_spell)) {
				return info->diff;
			}
			// fora da lista: nível mínimo do efeito mais caro
			auto e = const_cast<RE::MagicItem*>(a_spell)->GetCostliestEffectItem();
			const auto lvl = e && e->baseEffect ? e->baseEffect->data.minimumSkill : 0;
			return lvl >= 100 ? "MASTER" : lvl >= 75 ? "EXPERT" : lvl >= 50 ? "ADEPT" : lvl >= 25 ? "APPRENTICE" : "NOVICE";
		}

		// ---- textos para as linhas de debug do log
		// nome para o log; referências (atores) usam o nome de exibição; sem nome, o FormID
		std::string Name(const RE::TESForm* a_form)
		{
			if (!a_form) {
				return "?";
			}
			const char* n = nullptr;
			if (auto ref = a_form->AsReference()) {
				n = const_cast<RE::TESObjectREFR*>(ref)->GetDisplayFullName();
				if ((!n || !*n) && ref->GetBaseObject()) {
					n = ref->GetBaseObject()->GetName();
				}
			} else {
				n = a_form->GetName();
			}
			return n && *n ? std::string(n) : std::format("[{:08X}]", a_form->GetFormID());
		}

		std::string Pos(const RE::NiPoint3& a_p)
		{
			return std::format("({:.0f}, {:.0f}, {:.0f})", a_p.x, a_p.y, a_p.z);
		}

		std::string TagText(const RE::MagicItem* a_spell)
		{
			std::vector<std::string> v;
			const char*              src = "engine, fora do Spells.json";
			if (auto info = FindSpell(a_spell)) {
				v.assign(info->tags.begin(), info->tags.end());
				src = "Spells.json";
			} else {
				for (auto t : { "FIRING", "CHANNELED", "SELF", "AIMED", "STATIONARY", "CLOAK" }) {
					if (Has(a_spell, t)) {
						v.emplace_back(t);
					}
				}
			}
			std::sort(v.begin(), v.end());
			std::string s;
			for (auto& t : v) {
				s += (s.empty() ? "" : ",") + t;
			}
			return std::format("[{}] ({})", s, src);
		}

		const char* ProjTypeOf(const RE::BGSProjectile* a_proj)
		{
			if (!a_proj) {
				return "sem projétil";
			}
			using T = RE::BGSProjectileData::Type;
			const auto t = a_proj->data.types;
			if (t.any(T::kMissile)) return "missile";
			if (t.any(T::kGrenade)) return "lobber";
			if (t.any(T::kBeam)) return "beam";
			if (t.any(T::kFlamethrower)) return "flame";
			if (t.any(T::kCone)) return "cone";
			if (t.any(T::kBarrier)) return "barrier";
			if (t.any(T::kArrow)) return "arrow";
			return "?";
		}

		const char* ProjType(const RE::MagicItem* a_spell)
		{
			auto e = const_cast<RE::MagicItem*>(a_spell)->GetCostliestEffectItem();
			return ProjTypeOf(e && e->baseEffect ? e->baseEffect->data.projectileBase : nullptr);
		}

		const char* DeliveryText(const RE::MagicItem* a_spell)
		{
			using DL = RE::MagicSystem::Delivery;
			switch (a_spell->GetDelivery()) {
			case DL::kSelf: return "self";
			case DL::kTouch: return "touch";
			case DL::kAimed: return "aimed";
			case DL::kTargetActor: return "target actor";
			case DL::kTargetLocation: return "target location";
			default: return "?";
			}
		}

		const char* CastTypeText(const RE::MagicItem* a_spell)
		{
			using CT = RE::MagicSystem::CastingType;
			switch (a_spell->GetCastingType()) {
			case CT::kConstantEffect: return "constant";
			case CT::kFireAndForget: return "fire-and-forget";
			case CT::kConcentration: return "concentration";
			case CT::kScroll: return "scroll";
			default: return "?";
			}
		}

		std::string Levels(std::initializer_list<const char*> a_tags)
		{
			std::string s;
			for (auto t : a_tags) {
				s += std::format("{}{} {}", s.empty() ? "" : ", ", t, Perks::KnowledgeLevel(t));
			}
			return s;
		}

		bool IsPlayerSpell(const RE::MagicItem* a_item)
		{
			auto sp = a_item ? a_item->As<RE::SpellItem>() : nullptr;
			return sp && sp->GetSpellType() == RE::MagicSystem::SpellType::kSpell;
		}

		std::vector<RE::SpellItem*> KnownSpells()
		{
			std::vector<RE::SpellItem*> out;
			auto                        player = RE::PlayerCharacter::GetSingleton();
			if (!player) {
				return out;
			}
			for (auto sp : player->GetActorRuntimeData().addedSpells) {
				if (sp && IsPlayerSpell(sp)) {
					out.push_back(sp);
				}
			}
			if (auto base = player->GetActorBase(); base && base->actorEffects) {
				auto sl = base->actorEffects;
				for (std::uint32_t i = 0; i < sl->numSpells; ++i) {
					if (sl->spells[i] && IsPlayerSpell(sl->spells[i])) {
						out.push_back(sl->spells[i]);
					}
				}
			}
			return out;
		}

		std::mt19937& Rng()
		{
			static std::mt19937 rng{ std::random_device{}() };
			return rng;
		}

		bool Roll(float a_chance)
		{
			return std::uniform_real_distribution<float>(0.0f, 1.0f)(Rng()) < a_chance;
		}

		template <class T>
		T* Pick(std::vector<T*>& a_v)
		{
			if (a_v.empty()) {
				return nullptr;
			}
			return a_v[std::uniform_int_distribution<std::size_t>(0, a_v.size() - 1)(Rng())];
		}

		double Now()
		{
			return std::chrono::duration<double>(std::chrono::steady_clock::now().time_since_epoch()).count();
		}

		// no máximo uma linha de log por chave a cada a_sec segundos (só na thread principal)
		bool LogOk(std::uint64_t a_key, double a_sec)
		{
			static std::unordered_map<std::uint64_t, double> s_last;
			const double now = Now();
			auto&        t = s_last[a_key];
			if (now - t < a_sec) {
				return false;
			}
			t = now;
			return true;
		}

		bool IsActive(const RE::ActiveEffect* a_ae)
		{
			return a_ae && !a_ae->flags.any(RE::ActiveEffect::Flag::kInactive, RE::ActiveEffect::Flag::kDispelled);
		}

		// magias SELF do jogador ativas nele agora (ignora habilidades, poções, encantamentos)
		std::unordered_set<RE::MagicItem*> ActiveSelfSpells(bool a_cloakOnly)
		{
			std::unordered_set<RE::MagicItem*> out;
			auto                               player = RE::PlayerCharacter::GetSingleton();
			auto                               list = player ? player->AsMagicTarget()->GetActiveEffectList() : nullptr;
			if (!list) {
				return out;
			}
			for (auto ae : *list) {
				if (!IsActive(ae) || !IsPlayerSpell(ae->spell) || ae->caster.get().get() != player) {
					continue;
				}
				if (a_cloakOnly ? Has(ae->spell, "CLOAK") : Has(ae->spell, "SELF")) {
					out.insert(ae->spell);
				}
			}
			return out;
		}

		// ---- estado (thread principal: hooks de update, eventos e AddTask)
		double     g_skipUntil = 0.0;  // casts extras do próprio mod não disparam perks de cast de novo
		RE::FormID g_lastRune = 0;
		RE::FormID g_lastCloak = 0;
		double     g_nextRune = 0.0;
		bool       g_wasInCombat = false;
		bool       g_autoCloak = false;  // o cloak atual foi posto pelo Always Cloaked
		double     g_nextRoulette = 0.0;
		float      g_bootsDelta = 0.0f;   // SpeedMult aplicado no jogador (SELF 50)
		float      g_nullDelta = 0.0f;    // ResistMagic aplicado no jogador (CLOAK 100)
		double     g_chanStartD[2]{ 0.0, 0.0 };  // início da canalização por mão (Now(); 0 = parada)
		RE::MagicItem* g_chanSpell[2]{ nullptr, nullptr };
		float      g_prevTimer[3]{ 0.0f, 0.0f, 0.0f };
		RE::MagicItem* g_prevSpell[3]{ nullptr, nullptr, nullptr };
		std::unordered_map<RE::FormID, double> g_ricochetTargets;  // alvo -> até quando o acerto é do ricochete
		double     g_lastRicochet = 0.0;
		struct Roulette
		{
			RE::ActorHandle target;
			RE::SpellItem*  spell;
			double          end;
		};
		std::vector<Roulette> g_roulette;
		double     g_chargeStart[3]{ 0.0, 0.0, 0.0 };   // debug RITUAL: quando a carga começou
		float      g_chargeTimer0[3]{ 0.0f, 0.0f, 0.0f };
		double     g_nextCloakTry = 0.0;
		int        g_cloakTries = 0;
		RE::ProjectileHandle g_runeProj;   // debug STATIONARY: onde o projétil da runa está logo depois
		double     g_runeCheckAt = 0.0;
		constexpr const char* kHand[3]{ "esquerda", "direita", "voz/outro" };

		bool g_scaled[3]{ false, false, false };  // a carga atual já foi encurtada no início (SetCastingTimerForCharge)

		float RitualBonus()
		{
			const auto lv = Perks::Tier("RITUAL");  // tier ligado no menu
			return lv >= 100 ? 1.0f : lv >= 50 ? 0.5f : 0.0f;
		}

		int SrcIndex(CS a_src)
		{
			return a_src == CS::kLeftHand ? 0 : a_src == CS::kRightHand ? 1 : a_src == CS::kOther ? 2 : -1;
		}

		// ===== RITUAL: carga mais rápida.
		// Caminho principal: no início da carga a engine põe o tempo da carga no castingTimer
		// (SetCastingTimerForCharge); a gente divide por (1 + bônus). Se isso não pegar, o passo
		// por frame soma o avanço extra do timer. Os dois nunca valem na mesma carga (g_scaled).
		void RitualStep(RE::MagicCaster* c, int i)
		{
			const float bonus = RitualBonus();
			// no jogo a carga usa o estado 2 (kUnk02), visto no log: 0 -> 1 -> 2 (carregando) -> 3 (pronta)
			const auto st = c->state.get();
			const bool charging = (st == RE::MagicCaster::State::kUnk02 || st == RE::MagicCaster::State::kCharging) && c->currentSpell;
			if (!charging) {
				if (g_prevSpell[i]) {
					// fim da carga: compara o tempo real com o charge time da magia
					auto sp = g_prevSpell[i]->As<RE::SpellItem>();
					SKSE::log::info("Efficient Ritualist: {} (mão {}) carregou em {:.2f} s reais | charge time da magia {:.2f} s | bônus +{:.0f}% (RITUAL {}) via {} | timer {:.2f} -> {:.2f} | estado agora {}",
						Name(g_prevSpell[i]), kHand[i], Now() - g_chargeStart[i], sp ? sp->data.chargeTime : 0.0f, bonus * 100.0f, Perks::KnowledgeLevel("RITUAL"),
						g_scaled[i] ? "timer encurtado no início" : "avanço extra por frame", g_chargeTimer0[i], g_prevTimer[i], static_cast<int>(c->state.get()));
					g_scaled[i] = false;
				}
				g_prevSpell[i] = nullptr;
				return;
			}
			const float cur = c->castingTimer;
			if (g_prevSpell[i] != c->currentSpell) {
				g_chargeStart[i] = Now();
				g_chargeTimer0[i] = cur;
			} else if (bonus > 0.0f && !g_scaled[i]) {
				const float d = cur - g_prevTimer[i];  // avanço desde a última olhada (o sinal não importa)
				if (d != 0.0f && std::abs(d) < 0.5f) {
					c->castingTimer = cur + d * bonus;
				}
			}
			g_prevTimer[i] = c->castingTimer;
			g_prevSpell[i] = c->currentSpell;
		}

		void UpdateRitual(RE::PlayerCharacter* a_player)
		{
			for (auto s : { CS::kLeftHand, CS::kRightHand, CS::kOther }) {
				if (auto c = a_player->GetMagicCaster(s)) {
					RitualStep(c, SrcIndex(s));
				}
			}
		}

		float ChanMax()
		{
			const auto lv = Perks::Tier("CHANNELED");
			return lv >= 100 ? 1.0f : lv >= 50 ? 0.5f : 0.0f;
		}

		// ===== CHANNELED: quanto tempo cada mão está canalizando
		void ChannelStep(RE::MagicCaster* c, int i)
		{
			const bool on = c && c->currentSpell && c->state.get() == RE::MagicCaster::State::kCasting &&
			                c->currentSpell->GetCastingType() == RE::MagicSystem::CastingType::kConcentration;
			if (!on) {
				if (g_chanSpell[i]) {
					const double t = Now() - g_chanStartD[i];
					const bool   tagged = Has(g_chanSpell[i], "CHANNELED");
					const float  reached = tagged ? 1.0f + ChanMax() * static_cast<float>((std::min)(10.0, t) / 10.0) : 1.0f;
					SKSE::log::info("Intensifying Channeling: {} (mão {}) parou depois de {:.1f} s | bônus chegou a x{:.2f} | {} | tag CHANNELED: {}",
						Name(g_chanSpell[i]), kHand[i], t, reached, Levels({ "CHANNELED" }), tagged ? "sim" : "NÃO");
				}
				g_chanStartD[i] = 0.0;
				g_chanSpell[i] = nullptr;
			} else if (g_chanStartD[i] == 0.0 || g_chanSpell[i] != c->currentSpell) {
				g_chanStartD[i] = Now();
				g_chanSpell[i] = c->currentSpell;
				SKSE::log::info("Intensifying Channeling: {} (mão {}) começou a canalizar | {} | tag CHANNELED: {} | dano máximo x{:.2f} aos 10 s",
					Name(c->currentSpell), kHand[i], Levels({ "CHANNELED" }), Has(c->currentSpell, "CHANNELED") ? "sim" : "NÃO", 1.0f + ChanMax());
			}
		}

		void UpdateChannel(RE::PlayerCharacter* a_player)
		{
			ChannelStep(a_player->GetMagicCaster(CS::kLeftHand), 0);
			ChannelStep(a_player->GetMagicCaster(CS::kRightHand), 1);
		}

		bool IsPlayerCaster(const RE::ActorMagicCaster* a_caster)
		{
			return a_caster && a_caster->actor && a_caster->actor == RE::PlayerCharacter::GetSingleton();
		}

		// ActorMagicCaster::SetCastingTimerForCharge (vfunc 0x14): início da carga
		struct ChargeTimerHook
		{
			static void thunk(RE::ActorMagicCaster* a_this)
			{
				func(a_this);
				if (!IsPlayerCaster(a_this)) {
					return;
				}
				// só as mãos (e voz): o caster instantâneo é o das habilidades/encantamentos
				const int i = SrcIndex(a_this->castingSource);
				if (i < 0) {
					return;
				}
				const float bonus = RitualBonus();
				const float before = a_this->castingTimer;
				if (bonus > 0.0f && before > 0.0f) {
					a_this->castingTimer = before / (1.0f + bonus);
					g_scaled[i] = true;
				}
				SKSE::log::info("Efficient Ritualist: início da carga de {} (mão {}) | tempo de carga {:.2f} s -> {:.2f} s | RITUAL {}", Name(a_this->currentSpell),
					kHand[i], before, a_this->castingTimer, Perks::KnowledgeLevel("RITUAL"));
			}
			static inline REL::Relocation<decltype(thunk)> func;
		};

		void ChainTick();

		// PlayerCharacter::Update (0xAD): roda todo frame (confirmado no log)
		struct PlayerUpdateHook
		{
			static void thunk(RE::PlayerCharacter* a_this, float a_delta)
			{
				func(a_this, a_delta);
				UpdateRitual(a_this);
				UpdateChannel(a_this);
				ChainTick();
			}
			static inline REL::Relocation<decltype(thunk)> func;
		};

		// ActorMagicCaster::Update (vfunc 0x1D): todo frame, por mão
		struct CasterUpdateHook
		{
			static void thunk(RE::ActorMagicCaster* a_this, float a_delta)
			{
				func(a_this, a_delta);
				if (!IsPlayerCaster(a_this)) {
					return;
				}
				static bool s_first = true;
				if (s_first) {
					s_first = false;
					SKSE::log::info("perks: gancho MagicCaster Update rodando (RITUAL/CHANNELED)");
				}
				const int i = SrcIndex(a_this->castingSource);
				if (i >= 0) {
					RitualStep(a_this, i);
				}
				if (i == 0 || i == 1) {
					ChannelStep(a_this, i);
				}
			}
			static inline REL::Relocation<decltype(thunk)> func;
		};

		// Projéteis do ricochete: metade da velocidade normal, para o jogador ver o salto.
		// O speedMult marca o estado: kRicochetPending (posto no lançamento) -> o primeiro update
		// reduz a velocidade e troca para kRicochetSpeed, que o Compressed Arcana Launcher ignora.
		constexpr float kRicochetPending = 0.499f;
		constexpr float kRicochetSpeed = 0.5f;

		// ===== AIMED 50: projéteis de magia do jogador 11x mais rápidos (no primeiro update do projétil)
		struct MissileUpdateHook
		{
			static void thunk(RE::Projectile* a_this, float a_delta)
			{
				if (a_this) {
					static bool s_first = true;
					if (s_first) {
						s_first = false;
						SKSE::log::info("perks: gancho MissileUpdate rodando (AIMED 50)");
					}
					auto& rd = a_this->GetProjectileRuntimeData();
					if (rd.speedMult == kRicochetPending) {
						const float vel = rd.linearVelocity.Length();
						rd.speedMult = kRicochetSpeed;
						rd.linearVelocity *= kRicochetSpeed / 1.0f;
						SKSE::log::info("Magical Ricochet: projétil de {} na metade da velocidade | {:.0f} -> {:.0f}", Name(rd.spell), vel, rd.linearVelocity.Length());
					}
					// o próprio speedMult marca o projétil já acelerado (sem lista compartilhada entre threads)
					if (rd.spell && rd.speedMult < 2.0f && rd.speedMult != kRicochetSpeed && IsPlayer(rd.shooter.get().get()) && Perks::Has("AIMED", 50)) {
						const float before = rd.speedMult;
						const float vel = rd.linearVelocity.Length();
						rd.speedMult *= kAimedSpeed;
						rd.linearVelocity *= kAimedSpeed;
						SKSE::log::info("Compressed Arcana Launcher: {} | speedMult {:.2f} -> {:.2f} | velocidade {:.0f} -> {:.0f}",
							Name(rd.spell), before, rd.speedMult, vel, rd.linearVelocity.Length());
					}
				}
				func(a_this, a_delta);
			}
			static constexpr float kAimedSpeed = 11.0f;
			static bool IsPlayer(RE::TESObjectREFR* a_ref) { return a_ref && a_ref == RE::PlayerCharacter::GetSingleton(); }
			static inline REL::Relocation<decltype(thunk)> func;
		};

		// ===== AIMED 100 canalizada: feixes/chamas encadeados têm que sair do alvo original, não do jogador.
		// Cada projétil encadeado fica registrado com o ponto de saída (peito do alvo) e a direção (para o
		// inimigo do ricochete). O feixe (Sparks) já respeita o ponto de saída.
		// A chama (Flames, Frostbite): o FlameProjectile::UpdateImpl do jogo (lido no exe 1.6.1170), todo frame,
		// pega o "fire node" de quem lançou (o jogador) e põe a chama na mão + mira dele. Se não houver fire
		// node, ele pula só isso e segue igual: liga o efeito (addon nodes) com expirationTimer 0, apaga com
		// 0,3 s e mata com 1,0 s. Então, durante o update de uma chama encadeada, o GetFireNode dela devolve
		// nada: ela fica parada no peito do alvo, apontando para o inimigo, e o jogo cuida do resto como
		// faz com a chama da mão (o acerto, RunTargetPick, usa a posição/ângulo da própria chama).
		struct ChainProj
		{
			RE::Projectile* proj;  // só comparado, nunca acessado pelo registro
			RE::NiPoint3    origin;
			RE::NiPoint3    dir;
			double          born;
			double          until;
			bool            checked;
			float           fade0;  // valor inicial do "apagar" (chama: expirationTimer; feixe: transparency)
			bool            fadeSeen;
			bool            fadeLogged;
			bool            placed;  // chama: o 3D já foi posto no ponto de saída, virado para o inimigo
		};
		constexpr double       kChainTrack = 1.6;  // registro dura mais que a vida da chama (kFlameLife)
		std::mutex             g_chainProjLock;
		std::vector<ChainProj> g_chainProj;
		thread_local RE::Projectile* t_flameNoFireNode = nullptr;  // chama encadeada no meio do update (por thread)

		void TrackChainProj(RE::Projectile* a_proj, const RE::NiPoint3& a_origin, const RE::NiPoint3& a_dir)
		{
			std::scoped_lock l(g_chainProjLock);
			const double now = Now();
			std::erase_if(g_chainProj, [&](const ChainProj& c) { return now > c.until || c.proj == a_proj; });
			g_chainProj.push_back({ a_proj, a_origin, a_dir, now, now + kChainTrack, false, 0.0f, false, false, false });
		}

		// Só registro: como o "apagar" da chama/feixe solto muda com o tempo. NÃO mexer: o expirationTimer da
		// chama conta a partir de 0 e segurar ele em 0 deixou a chama invisível (o efeito dela anda com esse
		// tempo). Chamado antes do update, com g_chainProjLock.
		void KeepChainVisible(RE::Projectile* a_this, ChainProj& a_c, bool a_beam)
		{
			float& v = a_beam ? a_this->GetProjectileRuntimeData().transparency :
			                    static_cast<RE::FlameProjectile*>(a_this)->GetFlameRuntimeData().expirationTimer;
			if (!a_c.fadeSeen) {
				a_c.fadeSeen = true;
				a_c.fade0 = v;
				return;
			}
			const double age = Now() - a_c.born;
			if (!a_c.fadeLogged && age >= (a_beam ? 0.35 : 0.2)) {  // chama: antes dos 0,3 s em que o jogo apaga
				a_c.fadeLogged = true;
				static double s_lastLog = 0.0;
				if (Now() - s_lastLog >= 3.0) {
					s_lastLog = Now();
					auto        node = a_this->Get3D();
					std::string extra;
					if (!a_beam) {
						extra = std::format(" | 3D {} | {:.0f} do ponto de saída", !node ? "NÃO carregado" : node->GetFlags().any(RE::NiAVObject::Flag::kHidden) ? "carregado, ESCONDIDO" : "carregado, visível",
							a_this->GetPosition().GetDistance(a_c.origin));
					}
					SKSE::log::info("Magical Ricochet (canalizada): {} de {} | {} {:.3f} no início, {:.3f} aos {:.2f} s | livingTime {:.3f}{}", a_beam ? "feixe" : "chama",
						Name(a_this->GetProjectileRuntimeData().spell), a_beam ? "transparency" : "expirationTimer", a_c.fade0, v, age,
						a_this->GetProjectileRuntimeData().livingTime, extra);
				}
			}
		}

		// chama encadeada: posição no ponto de saída, ângulo/velocidade para o inimigo; o 3D vai junto uma vez
		// (o jogo mesmo monta a rotação assim: Z(ângulo z) * X(ângulo x), igual ao EulerAnglesToAxesZXY com y = 0)
		void PlaceChainFlame(RE::Projectile* a_this, ChainProj& a_c)
		{
			const float pitch = -std::asin(a_c.dir.z);
			const float yaw = std::atan2(a_c.dir.x, a_c.dir.y);
			a_this->data.location = a_c.origin;
			a_this->data.angle.x = pitch;
			a_this->data.angle.y = 0.0f;
			a_this->data.angle.z = yaw;
			auto&       rd = a_this->GetProjectileRuntimeData();
			const float speed = rd.linearVelocity.Length();
			if (speed > 0.0f) {
				rd.linearVelocity = a_c.dir * speed;
			}
			if (a_c.placed) {
				return;
			}
			if (auto node = a_this->Get3D()) {
				a_c.placed = true;
				node->local.translate = a_c.origin;
				node->local.rotate.EulerAnglesToAxesZXY(pitch, 0.0f, yaw);
				RE::NiUpdateData ud{};
				node->Update(ud);
			}
		}

		enum class Pin
		{
			kBeforeUpdate,
			kAfterUpdate,
			kBeforePick
		};

		// devolve true se a_this é um projétil encadeado vivo (chama: já posta no lugar)
		bool PinChainProj(RE::Projectile* a_this, bool a_beam, Pin a_when)
		{
			std::scoped_lock l(g_chainProjLock);
			auto it = std::find_if(g_chainProj.begin(), g_chainProj.end(), [&](const ChainProj& c) { return c.proj == a_this; });
			if (it == g_chainProj.end() || Now() > it->until) {
				return false;
			}
			// o projétil encadeado morreu sozinho e o endereço virou outro projétil (ex.: a chama da sua mão):
			// o novo começa com livingTime ~0, bem menor que a idade do registro -> esquece
			if (a_this->GetProjectileRuntimeData().livingTime + 0.3 < Now() - it->born) {
				g_chainProj.erase(it);
				return false;
			}
			auto        player = RE::PlayerCharacter::GetSingleton();
			const auto  pos = a_this->GetPosition();
			const float fromOrigin = pos.GetDistance(it->origin);
			const float fromPlayer = player ? pos.GetDistance(player->GetPosition()) : 99999.0f;
			const bool  stolen = fromOrigin > 60.0f && fromPlayer < fromOrigin;  // foi parar perto do jogador
			if (a_when == Pin::kBeforeUpdate) {
				KeepChainVisible(a_this, *it, a_beam);
			}
			if (a_when == Pin::kAfterUpdate && !it->checked) {
				it->checked = true;
				static double s_lastLog = 0.0;  // o update de projéteis pode rodar fora da thread principal: sem LogOk aqui
				if (Now() - s_lastLog >= 2.0) {
					s_lastLog = Now();
					SKSE::log::info("Magical Ricochet (canalizada): {} de {} depois do 1º update em {} | {:.0f} do alvo original, {:.0f} do jogador | {}",
						a_beam ? "feixe" : "chama", Name(a_this->GetProjectileRuntimeData().spell), Pos(pos), fromOrigin, fromPlayer,
						!stolen ? "saindo do alvo (ok)" :
						a_beam  ? "o jogo puxou para o jogador, devolvido ao alvo" :
						          "o jogo puxou para o jogador, devolvida ao alvo");
				}
			}
			if (a_beam) {  // o feixe (Sparks) já sai certo: só corrige se o jogo puxar para o jogador
				if (a_when == Pin::kAfterUpdate && stolen) {
					a_this->data.location = it->origin;
					if (auto n = a_this->Get3D()) {
						n->local.translate = it->origin;
						n->world.translate = it->origin;
					}
				}
				return true;
			}
			// chama: parada no peito do alvo original, virada para o inimigo do ricochete
			if (stolen) {
				it->placed = false;  // algo moveu: põe o 3D de volta também
			}
			PlaceChainFlame(a_this, *it);
			return true;
		}

		template <int N>
		struct ChainProjUpdateHook
		{
			static void thunk(RE::Projectile* a_this, float a_delta)
			{
				const bool chain = a_this && PinChainProj(a_this, N == 0, Pin::kBeforeUpdate);
				if (N == 1 && chain) {
					t_flameNoFireNode = a_this;  // o update da chama não acha o fire node do jogador: não vai para a mão
				}
				func(a_this, a_delta);
				if (N == 1 && chain) {
					t_flameNoFireNode = nullptr;
				}
				if (a_this) {
					PinChainProj(a_this, N == 0, Pin::kAfterUpdate);
				}
			}
			static inline REL::Relocation<decltype(thunk)> func;
		};

		// FlameProjectile::GetFireNode (0x8B): durante o update de uma chama encadeada, nenhum
		struct FlameFireNodeHook
		{
			static RE::NiNode* thunk(RE::Projectile* a_this)
			{
				if (a_this && a_this == t_flameNoFireNode) {
					static double s_lastLog = 0.0;
					if (Now() - s_lastLog >= 5.0) {
						s_lastLog = Now();
						SKSE::log::info("Magical Ricochet (canalizada): chama de {} sem fire node no update (fica no alvo original)", Name(a_this->GetProjectileRuntimeData().spell));
					}
					return nullptr;
				}
				return func(a_this);
			}
			static inline REL::Relocation<decltype(thunk)> func;
		};

		// FlameProjectile::RunTargetPick (0xB7): a chama procura o que acertar a partir da posição/ângulo dela
		struct FlamePickHook
		{
			static bool thunk(RE::Projectile* a_this)
			{
				if (a_this) {
					PinChainProj(a_this, false, Pin::kBeforePick);
				}
				return func(a_this);
			}
			static inline REL::Relocation<decltype(thunk)> func;
		};

		// ===== AOE: raio das explosões de magia do jogador
		struct ExplosionInitHook
		{
			static void thunk(RE::Explosion* a_this)
			{
				func(a_this);
				if (!a_this) {
					return;
				}
				static bool s_first = true;
				if (s_first) {
					s_first = false;
					SKSE::log::info("perks: gancho ExplosionInit rodando (AOE)");
				}
				auto& rd = a_this->GetExplosionRuntimeData();
				auto  player = RE::PlayerCharacter::GetSingleton();
				if (!player) {
					return;
				}
				auto                   owner = rd.actorOwner.get();
				RE::NiPointer<RE::Actor> cause;
				if (rd.actorCause) {
					cause = rd.actorCause->actor.get();
				}
				const bool mine = owner.get() == player || cause.get() == player;
				// debug: registra toda explosão perto do jogador, mesmo as que não ganham bônus (para ver o dono)
				const float dist = a_this->GetPosition().GetDistance(player->GetPosition());
				if (!mine && dist > 3000.0f) {
					return;
				}
				const auto  lv = Perks::Tier("AOE");
				const float mult = lv >= 100 ? 1.5f : lv >= 50 ? 1.25f : 1.0f;
				const char* why = !mine ? "não é do jogador" : rd.weaponSource ? "veio de arma" : mult <= 1.0f ? "AOE < 50 ou desligado" : nullptr;
				const float before = rd.radius;
				const float beforeImod = rd.imodRadius;
				if (!why) {
					rd.radius *= mult;
					rd.imodRadius *= mult;
				}
				SKSE::log::info("AOE: explosão {} a {:.0f} do jogador | dono {} | causa {} | raio {:.0f} -> {:.0f} | imodRadius {:.0f} -> {:.0f} | {}",
					Name(a_this->GetBaseObject()), dist, owner ? Name(owner.get()) : "nenhum", cause ? Name(cause.get()) : "nenhuma",
					before, rd.radius, beforeImod, rd.imodRadius, why ? std::format("sem bônus: {} (AOE {})", why, lv) : std::format("x{:.2f} (AOE {})", mult, lv));
			}
			static inline REL::Relocation<decltype(thunk)> func;
		};

		// ===== casts extras
		// Lança a magia extra. Retorna um texto curto do resultado (para o log).
		std::string CastExtra(RE::SpellItem* a_spell, RE::MagicItem* a_like, bool a_self)
		{
			auto player = RE::PlayerCharacter::GetSingleton();
			if (!player || !a_spell) {
				return "sem jogador/magia";
			}
			g_skipUntil = Now() + 0.3;
			if (a_self || a_spell->GetDelivery() == RE::MagicSystem::Delivery::kSelf) {
				if (auto c = player->GetMagicCaster(CS::kInstant)) {
					c->CastSpellImmediate(a_spell, false, player, 1.0f, false, 0.0f, player);
					return "lançada no jogador (CastSpellImmediate)";
				}
				return "FALHOU: sem caster instantâneo";
			}
			// mesma mão que lançou a original (sai do mesmo lugar e na mesma direção)
			CS  src = CS::kRightHand;
			int hand = 1;
			for (auto s : { CS::kLeftHand, CS::kRightHand }) {
				if (auto c = player->GetMagicCaster(s); c && c->currentSpell == a_like) {
					src = s;
					hand = s == CS::kLeftHand ? 0 : 1;
				}
			}
			RE::ProjectileHandle h;
			RE::Projectile::LaunchSpell(&h, player, a_spell, src);
			auto p = h.get();
			return p ? std::format("projétil criado pela mão {} em {}", kHand[hand], Pos(p->GetPosition())) :
			           std::format("LaunchSpell não criou projétil (mão {}; tipo {})", kHand[hand], ProjType(a_spell));
		}

		// Por que a magia atrapalha a gameplay se sair sozinha (nullptr = pode sair): conjurações,
		// bound weapons e (para SELF) invisibilidade, scripts como Transmute, efeitos ruins para o
		// próprio jogador como Equilibrium.
		const char* DisruptReason(const RE::MagicItem* a_spell, bool a_selfRules)
		{
			using A = RE::EffectSetting::Archetype;
			for (auto e : a_spell->effects) {
				if (!e || !e->baseEffect) {
					continue;
				}
				switch (e->baseEffect->GetArchetype()) {
				case A::kBoundWeapon: return "bound weapon";
				case A::kSummonCreature: return "conjuração";
				case A::kReanimate: return "reanimar";
				case A::kCommandSummoned: return "comandar invocado";
				case A::kInvisibility:
					if (a_selfRules) return "invisibilidade";
					break;
				case A::kScript:
					if (a_selfRules) return "efeito de script";
					break;
				case A::kSpawnHazard:
					if (a_selfRules) return "hazard";
					break;
				case A::kTelekinesis:
					if (a_selfRules) return "telecinese";
					break;
				default:
					break;
				}
				if (a_selfRules && e->baseEffect->IsDetrimental()) {
					return "efeito ruim para o jogador";
				}
			}
			if (a_selfRules) {
				const auto n = Lower(a_spell->GetName());
				if (n.find("equilibrium") != std::string::npos) return "Equilibrium";
				if (n.find("transmute") != std::string::npos) return "Transmute";
			}
			return nullptr;
		}

		std::string NameList(const std::vector<std::string>& a_v)
		{
			if (a_v.empty()) {
				return "nenhuma";
			}
			std::string s;
			for (auto& n : a_v) {
				s += (s.empty() ? "" : ", ") + n;
			}
			return s;
		}

		void OnFiring(RE::SpellItem* a_spell)
		{
			const auto  lv = Perks::Tier("FIRING");
			const float chance = lv >= 100 ? 0.5f : lv >= 50 ? 0.25f : 0.0f;
			if (chance <= 0.0f) {
				SKSE::log::info("Loose Mage Cannon: {} | FIRING {} (< 50 ou desligado no menu), perk inativo", Name(a_spell), Perks::KnowledgeLevel("FIRING"));
				return;
			}
			const float roll = std::uniform_real_distribution<float>(0.0f, 1.0f)(Rng());
			if (roll >= chance) {
				SKSE::log::info("Loose Mage Cannon: {} | rolou {:.2f}, precisava < {:.2f}: não saiu", Name(a_spell), roll, chance);
				return;
			}
			const auto                  diff = Diff(a_spell);
			std::vector<RE::SpellItem*> pool;
			std::vector<std::string>    ok, out;
			for (auto sp : KnownSpells()) {
				if (sp == a_spell || !Has(sp, "FIRING") || Diff(sp) != diff) {
					continue;
				}
				const char* why = sp->GetDelivery() == RE::MagicSystem::Delivery::kSelf ? "self" : DisruptReason(sp, false);
				if (why) {
					out.push_back(std::format("{} ({})", Name(sp), why));
				} else {
					pool.push_back(sp);
					ok.emplace_back(Name(sp));
				}
			}
			auto extra = Pick(pool);
			if (!extra) {
				SKSE::log::info("Loose Mage Cannon: {} | rolou {:.2f} < {:.2f}: saiu, mas nenhuma outra FIRING {} conhecida pode sair | excluídas: {}",
					Name(a_spell), roll, chance, diff, NameList(out));
				return;
			}
			const auto res = CastExtra(extra, a_spell, false);
			SKSE::log::info("Loose Mage Cannon: {} | rolou {:.2f} < {:.2f}: saiu | opções {}: {} | excluídas: {} | escolhida {} -> {}",
				Name(a_spell), roll, chance, diff, NameList(ok), NameList(out), Name(extra), res);
		}

		void OnSelf(RE::SpellItem* a_spell)
		{
			if (!Perks::Has("SELF", 100)) {
				SKSE::log::info("Metamagical Selfishness: {} | SELF {} (< 100 ou desligado no menu), perk inativo", Name(a_spell), Perks::KnowledgeLevel("SELF"));
				return;
			}
			auto                        active = ActiveSelfSpells(false);
			std::vector<RE::SpellItem*> pool;
			std::vector<std::string>    ok, out;
			for (auto sp : KnownSpells()) {
				if (sp == a_spell || !Has(sp, "SELF")) {
					continue;
				}
				const char* why = active.contains(sp)                  ? "já ativa" :
				                  Has(sp, "RITUAL")                    ? "ritual" :
				                  Has(sp, "CHANNELED")                 ? "canalizada" :
				                  sp->GetCastingType() != RE::MagicSystem::CastingType::kFireAndForget ? "não é fire-and-forget" :
				                                                         DisruptReason(sp, true);
				if (why) {
					out.push_back(std::format("{} ({})", Name(sp), why));
				} else {
					pool.push_back(sp);
					ok.emplace_back(Name(sp));
				}
			}
			auto extra = Pick(pool);
			if (!extra) {
				SKSE::log::info("Metamagical Selfishness: {} | nenhuma outra SELF pode sair | excluídas: {}", Name(a_spell), NameList(out));
				return;
			}
			const auto res = CastExtra(extra, a_spell, true);
			SKSE::log::info("Metamagical Selfishness: {} | opções: {} | excluídas: {} | escolhida {} -> {}",
				Name(a_spell), NameList(ok), NameList(out), Name(extra), res);
		}

		struct CastSink : RE::BSTEventSink<RE::TESSpellCastEvent>
		{
			RE::BSEventNotifyControl ProcessEvent(const RE::TESSpellCastEvent* a_event, RE::BSTEventSource<RE::TESSpellCastEvent>*) override
			{
				auto player = RE::PlayerCharacter::GetSingleton();
				if (!a_event || a_event->object.get() != player) {
					return RE::BSEventNotifyControl::kContinue;
				}
				auto spell = RE::TESForm::LookupByID<RE::SpellItem>(a_event->spell);
				if (!IsPlayerSpell(spell)) {
					return RE::BSEventNotifyControl::kContinue;
				}
				const bool extra = Now() < g_skipUntil;
				SKSE::log::info("Cast: {} | {} | tags {} | {} / {} / projétil {}{}", Name(spell), Diff(spell), TagText(spell),
					DeliveryText(spell), CastTypeText(spell), ProjType(spell), extra ? " | extra do próprio mod (não dispara perks de cast)" : "");
				// lembra a última runa e o último cloak (STATIONARY / CLOAK)
				if (Lower(spell->GetName()).find("rune") != std::string::npos) {
					g_lastRune = spell->GetFormID();
					SKSE::log::info("Proactive Preparations: {} guardada como última runa", Name(spell));
				}
				if (Has(spell, "CLOAK") && !extra) {
					g_lastCloak = spell->GetFormID();
					g_autoCloak = false;
					SKSE::log::info("Always Cloaked: {} guardado como último cloak", Name(spell));
				}
				if (extra) {
					return RE::BSEventNotifyControl::kContinue;
				}
				SKSE::GetTaskInterface()->AddTask([spell]() {
					if (Has(spell, "FIRING")) {
						OnFiring(spell);
					}
					if (Has(spell, "SELF")) {
						OnSelf(spell);
					}
				});
				return RE::BSEventNotifyControl::kContinue;
			}
		};
		CastSink g_castSink;

		// ===== hits: AIMED 100 (ricochete) e CONCENTRATED (roleta)
		constexpr float kRicochetRange = 840.0f;  // 12 m
		constexpr int   kRicochetMax = 2;

		// inimigos vivos a até a_range de a_from, do mais perto ao mais longe
		std::vector<std::pair<float, RE::Actor*>> NearestEnemies(RE::Actor* a_from, float a_range, int& a_hostiles)
		{
			std::vector<std::pair<float, RE::Actor*>> nearby;
			a_hostiles = 0;
			auto player = RE::PlayerCharacter::GetSingleton();
			auto lists = RE::ProcessLists::GetSingleton();
			if (!player || !lists) {
				return nearby;
			}
			for (auto& h : lists->highActorHandles) {
				auto a = h.get().get();
				if (!a || a == a_from || a == player || a->IsDead() || a->IsPlayerTeammate() || !a->IsHostileToActor(player)) {
					continue;
				}
				++a_hostiles;
				const float d = a->GetPosition().GetDistance(a_from->GetPosition());
				if (d <= a_range) {
					nearby.emplace_back(d, a);
				}
			}
			std::sort(nearby.begin(), nearby.end(), [](auto& x, auto& y) { return x.first < y.first; });
			return nearby;
		}

		// lança a magia do peito de a_from na direção do peito de a_to (saindo a_offset unidades para fora do corpo)
		// a_lock: o projétil mira travada em a_to (feixes/chamas encadeados)
		RE::ProjectileHandle LaunchBetween(RE::Actor* a_from, RE::Actor* a_to, RE::SpellItem* a_spell, float a_offset, RE::NiPoint3& a_origin, bool a_lock = false)
		{
			RE::ProjectileHandle h;
			RE::NiPoint3         from = a_from->GetPosition();
			from.z += a_from->GetHeight() * 0.6f;
			RE::NiPoint3 to = a_to->GetPosition();
			to.z += a_to->GetHeight() * 0.6f;
			RE::NiPoint3 dir = to - from;
			const float  len = dir.Length();
			if (len < 1.0f) {
				return h;
			}
			dir /= len;
			a_origin = from + dir * a_offset;
			RE::Projectile::ProjectileRot rot{};
			rot.x = -std::asin(dir.z);
			rot.z = std::atan2(dir.x, dir.y);
			// sai de a_origin (useOrigin), não da mão do jogador; o jogador é o dono (dano, XP, agressão)
			RE::Projectile::LaunchData ld(RE::PlayerCharacter::GetSingleton(), a_origin, rot, a_spell);
			if (a_lock) {
				ld.desiredTarget = a_to;
			}
			RE::Projectile::Launch(&h, ld);
			return h;
		}

		void Ricochet(RE::Actor* a_from, RE::SpellItem* a_spell)
		{
			const double now = Now();
			if (now - g_lastRicochet < 0.25) {  // explosões acertam vários alvos de uma vez: um ricochete por disparo
				SKSE::log::info("Magical Ricochet: {} em {} | ignorado: já ricocheteou há {:.2f} s (limite 0.25 s)", Name(a_spell), Name(a_from), now - g_lastRicochet);
				return;
			}
			int  hostiles = 0;
			auto nearby = NearestEnemies(a_from, kRicochetRange, hostiles);
			if (nearby.empty()) {
				SKSE::log::info("Magical Ricochet: {} em {} | nenhum inimigo a até 12 m ({} hostis vivos carregados, todos mais longe)", Name(a_spell), Name(a_from), hostiles);
				return;
			}
			g_lastRicochet = now;
			SKSE::log::info("Magical Ricochet: {} em {} | {} inimigos a até 12 m, vai para os {} mais próximos", Name(a_spell), Name(a_from), nearby.size(),
				(std::min)(static_cast<int>(nearby.size()), kRicochetMax));
			for (int n = 0; n < kRicochetMax && n < static_cast<int>(nearby.size()); ++n) {
				auto [d, a] = nearby[n];
				g_ricochetTargets[a->GetFormID()] = now + 3.0;
				RE::NiPoint3 origin;
				auto         h = LaunchBetween(a_from, a, a_spell, 70.0f, origin);  // sai já fora do corpo de quem foi atingido
				auto         p = h.get();
				if (p) {
					p->GetProjectileRuntimeData().speedMult = kRicochetPending;  // o primeiro update põe na metade da velocidade
				}
				SKSE::log::info("Magical Ricochet:   -> {} a {:.0f} unidades ({:.1f} m) | saiu de {} | {}", Name(a), d, d / 70.0f, Pos(origin),
					p ? "projétil criado" : "LaunchSpell NÃO criou projétil");
			}
		}

		// ===== AIMED 100 com magia canalizada mirada (Sparks, Flames, Frostbite, Vampiric Drain...):
		// enquanto o jogador canaliza e acerta um alvo, sai a mesma magia desse alvo para os 2 inimigos
		// mais próximos (a até 12 m). Duas coisas separadas:
		//  - alvos: os 2 inimigos mais próximos do alvo original são checados a cada kChainCheckEvery;
		//  - visual: chama/feixe solto (sem ninguém canalizando) só aparece ~0,2 s, então sai uma leva
		//    nova para os alvos atuais a cada kChainEmitEvery e cada projétil some com kChainLife.
		//    As levas se sobrepõem (efeito contínuo) e nenhuma fica presa num alvo antigo.
		// (Matar a leva anterior na hora não deixava aparecer; um projétil só sumia em 0,2 s;
		//  uma leva a cada 0,2 s vivendo 0,6 s ainda piscava.)
		// Chama: igual à da mão do jogador, uma nova a cada "relaunch interval" do projétil (Frostbite 0,15 s);
		// o jogo mostra cada uma por 0,3 s e mata com 1,0 s, então sempre há duas acesas (jato contínuo).
		constexpr double kChainCheckEvery = 0.2;
		constexpr double kChainEmitEvery = 0.1;  // feixe
		constexpr double kChainLife = 0.4;  // feixe (Sparks: perfeito assim)
		constexpr double kFlameLife = 1.1;  // chama: o jogo já mata com 1,0 s; some antes se o alvo dela sair da lista
		constexpr double kChainHitWindow = 1.6;  // sem acerto no alvo por esse tempo = o jogador mirou em outro lugar
		std::unordered_map<RE::FormID, double> g_beamTargets;  // alvo -> até quando o acerto é do feixe encadeado
		double g_lastChainCheck = 0.0;
		double g_lastChainEmit = 0.0;
		bool   g_chainFlame = false;      // a magia encadeada atual é chama
		double g_flameEmitEvery = 0.15;  // relaunch interval do projétil da chama
		struct ChainSource
		{
			RE::ActorHandle target;
			RE::SpellItem*  spell = nullptr;
			double          lastHit = 0.0;
		};
		ChainSource g_chain;
		struct ChainLink
		{
			RE::FormID           to;
			RE::ProjectileHandle proj;
			double               born;
			bool                 flame;
		};
		std::vector<ChainLink>       g_links;
		RE::SpellItem*               g_linksSpell = nullptr;
		std::vector<RE::FormID>      g_chainTo;       // alvos da última checagem
		std::vector<RE::ActorHandle> g_chainTargets;  // idem, para lançar a cada leva

		// tira do registro: o endereço pode ser reaproveitado por outro projétil (ex.: a sua própria chama)
		void UntrackChainProjs(const std::vector<RE::Projectile*>& a_killed)
		{
			if (a_killed.empty()) {
				return;
			}
			std::scoped_lock l(g_chainProjLock);
			std::erase_if(g_chainProj, [&](const ChainProj& c) { return std::find(a_killed.begin(), a_killed.end(), c.proj) != a_killed.end(); });
		}

		void KillChainProjs()
		{
			std::vector<RE::Projectile*> killed;
			for (auto& l : g_links) {
				if (auto p = l.proj.get()) {
					killed.push_back(p.get());
					p->Kill();
				}
			}
			g_links.clear();
			g_linksSpell = nullptr;
			UntrackChainProjs(killed);
		}

		// saída (peito de a_from, a_offset para fora do corpo) e direção (peito de a_to)
		bool ChainGeometry(RE::Actor* a_from, RE::Actor* a_to, float a_offset, RE::NiPoint3& a_origin, RE::NiPoint3& a_dir)
		{
			RE::NiPoint3 from = a_from->GetPosition();
			from.z += a_from->GetHeight() * 0.6f;
			RE::NiPoint3 to = a_to->GetPosition();
			to.z += a_to->GetHeight() * 0.6f;
			a_dir = to - from;
			const float len = a_dir.Length();
			if (len < 1.0f) {
				return false;
			}
			a_dir /= len;
			a_origin = from + a_dir * a_offset;
			return true;
		}

		bool IsBeamChainHit(RE::FormID a_target)
		{
			auto it = g_beamTargets.find(a_target);
			return it != g_beamTargets.end() && Now() <= it->second;
		}

		// o alvo original mudou: checa os alvos e lança já, sem esperar os intervalos
		void ChainRestart()
		{
			g_lastChainCheck = 0.0;
			g_lastChainEmit = 0.0;
		}

		// roda todo frame enquanto o encadeamento está ativo
		void BeamChain(RE::Actor* a_from, RE::SpellItem* a_spell)
		{
			const double now = Now();
			if (g_linksSpell != a_spell) {  // trocou de magia: os projéteis da magia anterior somem
				KillChainProjs();
				g_linksSpell = a_spell;
			}
			// 1) quem chegou a kChainLife some
			std::vector<RE::Projectile*> killed;
			std::erase_if(g_links, [&](ChainLink& l) {
				const bool gone = l.flame ? std::find(g_chainTo.begin(), g_chainTo.end(), l.to) == g_chainTo.end() : false;  // alvo saiu da lista
				if (now - l.born < (l.flame ? kFlameLife : kChainLife) && !gone) {
					return false;
				}
				if (auto p = l.proj.get()) {
					killed.push_back(p.get());
					p->Kill();
				}
				return true;
			});
			UntrackChainProjs(killed);

			// 2) alvos: os 2 inimigos mais próximos do alvo original
			if (now - g_lastChainCheck >= kChainCheckEvery) {
				g_lastChainCheck = now;
				int        hostiles = 0;
				auto       nearby = NearestEnemies(a_from, kRicochetRange, hostiles);
				const bool log = LogOk(0xBEA0'0001, 1.0);
				const int  count = (std::min)(kRicochetMax, static_cast<int>(nearby.size()));
				std::string             to;
				std::vector<RE::FormID> ids;
				g_chainTargets.clear();
				for (int n = 0; n < count; ++n) {
					auto [d, a] = nearby[n];
					ids.push_back(a->GetFormID());
					g_chainTargets.push_back(a->GetHandle());
					g_beamTargets[a->GetFormID()] = now + 0.6;
					to += std::format("{}{} ({:.1f} m)", to.empty() ? "" : ", ", Name(a), d / 70.0f);
				}
				if (ids != g_chainTo && !g_chainTo.empty() && LogOk(0xBEA0'0003, 0.5)) {
					SKSE::log::info("Magical Ricochet (canalizada): alvos do ricochete mudaram -> {}", ids.empty() ? "nenhum" : to);
				}
				g_chainTo = std::move(ids);
				if (log) {
					if (count == 0) {
						SKSE::log::info("Magical Ricochet (canalizada): {} em {} | nenhum inimigo a até 12 m ({} hostis carregados)", Name(a_spell), Name(a_from), hostiles);
					} else {
						const bool flame = g_chainFlame;
						SKSE::log::info("Magical Ricochet (canalizada): {} de {} para {} | alvos a cada {:.1f} s, visual a cada {:.2f} s ({} vive {:.1f} s) | {} projéteis vivos",
							Name(a_spell), Name(a_from), to, kChainCheckEvery, flame ? g_flameEmitEvery : kChainEmitEvery, flame ? "chama" : "feixe",
							flame ? kFlameLife : kChainLife, g_links.size());
					}
				}
			}

			// 3) visual: uma leva nova para os alvos atuais
			if (now - g_lastChainEmit < (g_chainFlame ? g_flameEmitEvery : kChainEmitEvery)) {
				return;
			}
			g_lastChainEmit = now;
			for (auto& th : g_chainTargets) {
				auto a = th.get();
				if (!a || a->IsDead()) {
					continue;
				}
				RE::NiPoint3 origin, dir, launched;
				if (!ChainGeometry(a_from, a.get(), 50.0f, origin, dir)) {
					continue;
				}
				auto h = LaunchBetween(a_from, a.get(), a_spell, 50.0f, launched, true);  // sai do peito do alvo original
				auto p = h.get();
				if (!p) {
					if (LogOk(0xBEA0'0005, 2.0)) {
						SKSE::log::info("Magical Ricochet (canalizada): {} de {} para {} | o jogo NÃO criou o projétil", Name(a_spell), Name(a_from), Name(a.get()));
					}
					continue;
				}
				const bool flame = p->IsFlameProjectile();
				if (flame != g_chainFlame) {  // descobre no 1º lançamento se é chama e o ritmo dela
					g_chainFlame = flame;
					auto base = p->GetProjectileBase();
					const float relaunch = base ? base->data.relaunchInterval : 0.0f;
					g_flameEmitEvery = relaunch >= 0.05f && relaunch <= 0.5f ? relaunch : 0.15;
					if (flame) {
						SKSE::log::info("Magical Ricochet (canalizada): {} é chama | uma nova a cada {:.2f} s (relaunch interval do projétil{})", Name(a_spell),
							g_flameEmitEvery, base ? "" : ", padrão");
					}
				}
				g_links.push_back({ a->GetFormID(), h, now, flame });
				TrackChainProj(p.get(), origin, dir);
			}
		}

		// todo frame (e no tick de 0,25 s): mantém o encadeamento enquanto o jogador canaliza a magia
		// e o alvo continua sendo acertado
		void ChainTick()
		{
			if (!g_chain.spell) {
				return;
			}
			const double now = Now();
			auto         t = g_chain.target.get();
			const char*  stop = !Perks::Has("AIMED", 100)                                           ? "AIMED < 100 ou desligado" :
			                    (g_chanSpell[0] != g_chain.spell && g_chanSpell[1] != g_chain.spell) ? "parou de canalizar" :
			                    !t || t->IsDead()                                                    ? "alvo morreu" :
			                    now - g_chain.lastHit > kChainHitWindow                              ? "alvo deixou de ser acertado" :
			                                                                                           nullptr;
			if (stop) {
				SKSE::log::info("Magical Ricochet (canalizada): {} parou ({})", Name(g_chain.spell), stop);
				g_chain = {};
				g_chainTo.clear();
				g_chainTargets.clear();
				KillChainProjs();
				return;
			}
			BeamChain(t.get(), g_chain.spell);
		}

		constexpr RE::FormID kRouletteIds[4]{ 0x04DEEB, 0x05AD5F, 0x04DEE9, 0x04DEEA };  // Fury, Paralyze, Calm, Fear
		double               g_lastRouletteAt = -100.0;

		RE::SpellItem* RouletteSpell(int a_i)
		{
			return RE::TESForm::LookupByID<RE::SpellItem>(kRouletteIds[a_i]);
		}

		bool IsRouletteSpell(const RE::MagicItem* a_spell)
		{
			for (auto id : kRouletteIds) {
				if (a_spell && a_spell->GetFormID() == id) {
					return true;
				}
			}
			return false;
		}

		// magia que o jogador conhece (não sub-magias como o "Frost" que o Frost Cloak aplica nos inimigos)
		bool IsKnownSpell(const RE::MagicItem* a_spell)
		{
			for (auto sp : KnownSpells()) {
				if (sp == a_spell) {
					return true;
				}
			}
			return false;
		}

		void ApplyRoulette(RE::Actor* a_target)
		{
			const auto  lv = Perks::Tier("CONCENTRATED");
			const double cd = lv >= 100 ? 5.0 : lv >= 50 ? 10.0 : 0.0;
			const double now = Now();
			if (cd <= 0.0) {
				if (LogOk(0xC0C0'0001, 2.0)) {
					SKSE::log::info("Effects Roulette: acerto em {} | CONCENTRATED {} (< 50), perk inativo", Name(a_target), lv);
				}
				return;
			}
			if (now < g_nextRoulette) {
				if (LogOk(0xC0C0'0002, 1.0)) {
					SKSE::log::info("Effects Roulette: acerto em {} | recarga, faltam {:.1f} s", Name(a_target), g_nextRoulette - now);
				}
				return;
			}
			const int pick = std::uniform_int_distribution<int>(0, 3)(Rng());
			auto      spell = RouletteSpell(pick);
			auto      player = RE::PlayerCharacter::GetSingleton();
			if (!spell || !player) {
				SKSE::log::info("Effects Roulette: magia vanilla #{} não encontrada", pick);
				return;
			}
			g_nextRoulette = now + cd;
			g_lastRouletteAt = now;
			// aplica cada efeito direto no alvo (sem projétil); o Tick tira tudo depois de 1 s
			for (auto e : spell->effects) {
				if (!e || !e->baseEffect) {
					continue;
				}
				SKSE::log::info("Effects Roulette:   efeito {} (arquétipo {}) em {}", Name(e->baseEffect), static_cast<int>(e->baseEffect->GetArchetype()), Name(a_target));
				RE::MagicTarget::AddTargetData d{};
				d.caster = player;
				d.magicItem = spell;
				d.effect = e;
				d.magnitude = 255.0f;  // nível máximo afetado (frenzy/calm/fear têm teto de nível)
				d.power = 1.0f;
				d.castingSource = CS::kInstant;
				a_target->AsMagicTarget()->AddTarget(d);
			}
			g_roulette.push_back({ a_target->GetHandle(), spell, now + 1.0 });
			// A engine ignora a magnitude pedida no AddTarget (fica a vanilla, 5-15). Em calm, fear e
			// frenzy a magnitude é o nível máximo afetado: sobe para 255 para valer em qualquer nível.
			using A = RE::EffectSetting::Archetype;
			int   active = 0;
			float magBefore = 0.0f, mag = 0.0f;
			if (auto list = a_target->AsMagicTarget()->GetActiveEffectList()) {
				for (auto ae : *list) {
					if (!ae || ae->spell != spell || !IsActive(ae)) {
						continue;
					}
					++active;
					magBefore = (std::max)(magBefore, ae->magnitude);
					const auto arch = ae->effect && ae->effect->baseEffect ? ae->effect->baseEffect->GetArchetype() : A::kNone;
					if (arch == A::kCalm || arch == A::kDemoralize || arch == A::kFrenzy) {
						ae->magnitude = (std::max)(ae->magnitude, 255.0f);
					}
					mag = (std::max)(mag, ae->magnitude);
				}
			}
			SKSE::log::info("Effects Roulette: {} aplicado em {} (nível {}) por 1 s | efeitos ativos no alvo: {} (magnitude {:.0f} -> {:.0f}) | próxima em {:.0f} s, recarga global (CONCENTRATED {})",
				Name(spell), Name(a_target), a_target->GetLevel(), active, magBefore, mag, cd, lv);
		}

		struct HitSink : RE::BSTEventSink<RE::TESHitEvent>
		{
			RE::BSEventNotifyControl ProcessEvent(const RE::TESHitEvent* a_event, RE::BSTEventSource<RE::TESHitEvent>*) override
			{
				auto player = RE::PlayerCharacter::GetSingleton();
				if (!a_event || !player || a_event->cause.get() != player || !a_event->target) {
					return RE::BSEventNotifyControl::kContinue;
				}
				auto target = a_event->target->As<RE::Actor>();
				auto spell = RE::TESForm::LookupByID<RE::SpellItem>(a_event->source);
				if (!target || target == player || !IsPlayerSpell(spell)) {
					return RE::BSEventNotifyControl::kContinue;
				}
				const auto id = target->GetFormID();
				const auto proj = a_event->projectile;
				auto       h = target->GetHandle();
				SKSE::GetTaskInterface()->AddTask([h, id, spell, proj]() {
					auto t = h.get();
					if (!t) {
						return;
					}
					auto bproj = RE::TESForm::LookupByID<RE::BGSProjectile>(proj);
					// o acerto que a própria roleta gera não pode virar ricochete nem nova roleta
					// (era isso que espalhava o efeito para outros inimigos, com o nível normal)
					if (IsRouletteSpell(spell) && Now() - g_lastRouletteAt < 2.0) {
						SKSE::log::info("Hit: {} em {} veio da Effects Roulette, ignorado", Name(spell), Name(t.get()));
						return;
					}
					// canalizadas acertam várias vezes por segundo: 1 linha por alvo+magia a cada 1 s
					const bool logHit = LogOk((static_cast<std::uint64_t>(id) << 32) | spell->GetFormID(), 1.0);
					if (logHit) {
						SKSE::log::info("Hit: {} em {} | projétil {} ({}) | tags {}", Name(spell), Name(t.get()), Name(bproj), ProjTypeOf(bproj), TagText(spell));
					}
					if (Has(spell, "CONCENTRATED") && !t->IsDead()) {
						ApplyRoulette(t.get());
					}
					const bool ricochetOn = Perks::Has("AIMED", 100);  // liberado e ligado no menu
					// ricochete: só o disparo original (não os acertos do próprio ricochete)
					const double now = Now();
					if (auto it = g_ricochetTargets.find(id); it != g_ricochetTargets.end()) {
						const bool fromBounce = now <= it->second;
						g_ricochetTargets.erase(it);
						if (fromBounce) {
							SKSE::log::info("Magical Ricochet: acerto em {} veio do próprio ricochete, não ricocheteia de novo", Name(t.get()));
							return;
						}
					}
					if (!ricochetOn) {
						return;
					}
					// canalizada mirada (feixe, chama, dreno...): marca este alvo como a origem do encadeamento;
					// o ChainTick relança a magia dele para os 2 inimigos mais próximos enquanto você canaliza
					if (spell->GetCastingType() == RE::MagicSystem::CastingType::kConcentration &&
						spell->GetDelivery() == RE::MagicSystem::Delivery::kAimed) {
						if (!IsKnownSpell(spell)) {
							return;  // sub-magia de cloak etc.
						}
						if (IsBeamChainHit(id)) {
							if (LogOk(0xBEA0'0000'0000'0000ull | id, 1.0)) {
								SKSE::log::info("Magical Ricochet (canalizada): {} encadeada acertou {}", Name(spell), Name(t.get()));
							}
							return;  // acerto da própria magia encadeada
						}
						if (t->IsDead()) {
							return;
						}
						const bool changed = g_chain.spell != spell || g_chain.target.get().get() != t.get();
						g_chain.target = t->GetHandle();
						g_chain.spell = spell;
						g_chain.lastHit = now;
						if (changed) {
							SKSE::log::info("Magical Ricochet (canalizada): {} ({}) acertando {}, encadeia para os 2 inimigos mais próximos", Name(spell), ProjTypeOf(bproj), Name(t.get()));
							ChainRestart();
							BeamChain(t.get(), spell);
						}
						return;
					}
					const char* why = !bproj || !bproj->data.types.any(RE::BGSProjectileData::Type::kMissile) ? "projétil não é missile" :
					                  spell->GetCastingType() != RE::MagicSystem::CastingType::kFireAndForget ? "não é fire-and-forget" :
					                  !IsKnownSpell(spell)                                                    ? "não é magia que você conhece (ex.: dano de cloak)" :
					                                                                                              nullptr;
					if (why) {
						if (logHit) {
							SKSE::log::info("Magical Ricochet: {} em {} não ricocheteia ({})", Name(spell), Name(t.get()), why);
						}
						return;
					}
					Ricochet(t.get(), spell);
				});
				return RE::BSEventNotifyControl::kContinue;
			}
		};
		HitSink g_hitSink;

		bool SetPlayerDelta(RE::ActorValue a_av, float& a_applied, float a_target)
		{
			const float diff = a_target - a_applied;
			if (std::abs(diff) < 0.01f) {
				return false;
			}
			RE::PlayerCharacter::GetSingleton()->AsActorValueOwner()->ModActorValue(RE::ACTOR_VALUE_MODIFIER::kTemporary, a_av, diff);
			a_applied = a_target;
			return true;
		}

		// ===== CLOAK 100: Vacuum Cloak
		constexpr float  kVacuumRange = 420.0f;  // 6 m
		constexpr double kVacuumEvery = 15.0;
		double           g_nextVacuum = 0.0;

		// Empurrão de explosão (o mesmo do PushActorAway) vindo de trás do inimigo: ele cai na direção
		// do jogador. A força cresce com a distância para todo mundo chegar perto.
		void VacuumPull(RE::PlayerCharacter* a_player)
		{
			auto lists = RE::ProcessLists::GetSingleton();
			if (!lists) {
				return;
			}
			const RE::NiPoint3 pp = a_player->GetPosition();
			int                n = 0, hostiles = 0;
			for (auto& h : lists->highActorHandles) {
				auto a = h.get().get();
				if (!a || a == a_player || a->IsDead() || a->IsPlayerTeammate() || !a->IsHostileToActor(a_player)) {
					continue;
				}
				++hostiles;
				const RE::NiPoint3 ap = a->GetPosition();
				const float        d = ap.GetDistance(pp);
				auto               proc = a->GetActorRuntimeData().currentProcess;
				if (d > kVacuumRange || !proc) {
					continue;
				}
				RE::NiPoint3 dir = ap - pp;
				dir.z = 0.0f;
				const float len = dir.Length();
				if (len < 1.0f) {
					continue;
				}
				dir /= len;
				RE::NiPoint3 from = ap + dir * 100.0f;  // atrás do inimigo, do lado oposto ao jogador
				from.z = ap.z - 30.0f;                    // um pouco abaixo: o empurrão sai com arco
				const float force = 2.0f + (d / 70.0f) * 1.0f;
				proc->KnockExplosion(a, from, force);
				++n;
				SKSE::log::info("Vacuum Cloak:   puxou {} a {:.1f} m (força {:.1f})", Name(a), d / 70.0f, force);
			}
			SKSE::log::info("Vacuum Cloak: puxada | {} inimigos a até 6 m ({} hostis carregados) | próxima em {:.0f} s", n, hostiles, kVacuumEvery);
		}

		void PlaceRune(RE::PlayerCharacter* a_player)
		{
			auto rune = RE::TESForm::LookupByID<RE::SpellItem>(g_lastRune);
			if (!rune) {
				SKSE::log::info("Proactive Preparations: runa guardada {:08X} não existe mais", g_lastRune);
				return;
			}
			// dispara de cima para baixo, colado no jogador: a runa cai sob os pés
			RE::NiPoint3 origin = a_player->GetPosition();
			origin.z += 40.0f;
			RE::Projectile::ProjectileRot rot{};
			rot.x = 1.5f;  // ~86° para baixo
			rot.z = a_player->GetAngleZ();
			RE::ProjectileHandle h;
			RE::Projectile::LaunchSpell(&h, a_player, rune, origin, rot);
			g_runeProj = h;
			g_runeCheckAt = Now() + 0.5;
			SKSE::log::info("Proactive Preparations: {} lançada de {} (jogador em {}), tipo {} | {}", Name(rune), Pos(origin), Pos(a_player->GetPosition()),
				ProjType(rune), h.get() ? "projétil criado" : "LaunchSpell NÃO criou projétil");
		}
	}

	// ---- chamadas de perks.cpp
	float ChannelDamageMult(RE::MagicItem* a_spell)
	{
		if (!a_spell || a_spell->GetCastingType() != RE::MagicSystem::CastingType::kConcentration || !Has(a_spell, "CHANNELED")) {
			return 1.0f;
		}
		const auto  lv = Tier("CHANNELED");
		const float max = lv >= 100 ? 1.0f : lv >= 50 ? 0.5f : 0.0f;
		if (max <= 0.0f) {
			return 1.0f;
		}
		double start = 0.0;
		for (int i = 0; i < 2; ++i) {
			if (g_chanSpell[i] == a_spell && g_chanStartD[i] > 0.0) {
				start = start == 0.0 ? g_chanStartD[i] : (std::min)(start, g_chanStartD[i]);
			}
		}
		if (start == 0.0) {
			return 1.0f;
		}
		const float t = static_cast<float>((std::min)(10.0, Now() - start) / 10.0);
		return 1.0f + max * t;
	}

	void CastTick()
	{
		auto player = RE::PlayerCharacter::GetSingleton();
		if (!player || !player->Is3DLoaded()) {
			return;
		}
		const double now = Now();
		const bool   combat = player->IsInCombat();
		// reserva a cada 0,25 s, caso o gancho de Update do caster não seja chamado
		UpdateRitual(player);
		UpdateChannel(player);
		ChainTick();

		// CONCENTRATED: tira os efeitos da roleta depois de 1 s
		for (auto it = g_roulette.begin(); it != g_roulette.end();) {
			if (now < it->end) {
				++it;
				continue;
			}
			if (auto t = it->target.get()) {
				auto ph = player->GetHandle();
				t->AsMagicTarget()->DispelEffect(it->spell, ph);
				SKSE::log::info("Effects Roulette: {} removido de {} (1 s)", Name(it->spell), Name(t.get()));
			}
			it = g_roulette.erase(it);
		}
		for (auto it = g_ricochetTargets.begin(); it != g_ricochetTargets.end();) {
			it = now > it->second ? g_ricochetTargets.erase(it) : std::next(it);
		}
		for (auto it = g_beamTargets.begin(); it != g_beamTargets.end();) {
			it = now > it->second ? g_beamTargets.erase(it) : std::next(it);
		}

		auto av = player->AsActorValueOwner();
		auto spellNames = [](const std::unordered_set<RE::MagicItem*>& a_set) {
			std::vector<std::string> v;
			for (auto s : a_set) {
				v.emplace_back(Name(s));
			}
			return NameList(v);
		};

		// entrada/saída de combate: o estado de tudo que depende de combate
		if (combat != g_wasInCombat) {
			auto rune = RE::TESForm::LookupByID<RE::SpellItem>(g_lastRune);
			auto cloak = RE::TESForm::LookupByID<RE::SpellItem>(g_lastCloak);
			SKSE::log::info("Combate: {} | {} | último cloak: {} | última runa: {}", combat ? "COMEÇOU" : "TERMINOU",
				Levels({ "CLOAK", "STATIONARY", "SELF", "CONCENTRATED" }), cloak ? Name(cloak) : "nenhum (lance um cloak antes)",
				rune ? Name(rune) : "nenhuma (lance uma runa antes)");
			g_cloakTries = 0;
			g_nextCloakTry = 0.0;
		}

		// SELF 50: +50% de velocidade enquanto houver uma magia SELF ativa
		const auto selfActive = ActiveSelfSpells(false);
		const bool selfOn = Has("SELF", 50) && !selfActive.empty();
		if (SetPlayerDelta(RE::ActorValue::kSpeedMult, g_bootsDelta, selfOn ? 50.0f : 0.0f)) {
			av->ModActorValue(RE::ACTOR_VALUE_MODIFIER::kTemporary, RE::ActorValue::kCarryWeight, 0.01f);
			av->ModActorValue(RE::ACTOR_VALUE_MODIFIER::kTemporary, RE::ActorValue::kCarryWeight, -0.01f);
			SKSE::log::info("Magically Augmented Boots: {} | SpeedMult agora {:.0f} (bônus do perk {:+.0f}) | magias SELF ativas: {} | {}",
				selfOn ? "LIGOU" : "DESLIGOU", av->GetActorValue(RE::ActorValue::kSpeedMult), g_bootsDelta, spellNames(selfActive), Levels({ "SELF" }));
		}

		// CLOAK
		const auto cloakActive = ActiveSelfSpells(true);
		const bool cloakOn = !cloakActive.empty();
		// Null Cloak saiu (virou Vacuum Cloak): só desfaz o bônus antigo se algum save ainda tiver
		if (SetPlayerDelta(RE::ActorValue::kResistMagic, g_nullDelta, 0.0f)) {
			SKSE::log::info("Null Cloak (removido): bônus antigo de ResistMagic desfeito, agora {:.0f}", av->GetActorValue(RE::ActorValue::kResistMagic));
		}
		// CLOAK 100 - Vacuum Cloak: em combate, a cada 15 s puxa os inimigos a até 6 m para o jogador
		// (a primeira puxada só depois de 15 s de combate)
		if (Has("CLOAK", 100) && combat) {
			if (!g_wasInCombat || g_nextVacuum <= 0.0) {
				g_nextVacuum = now + kVacuumEvery;
				SKSE::log::info("Vacuum Cloak: combate começou, primeira puxada em {:.0f} s", kVacuumEvery);
			} else if (now >= g_nextVacuum) {
				VacuumPull(player);
				g_nextVacuum = now + kVacuumEvery;
			}
		} else if (!combat) {
			g_nextVacuum = 0.0;
		}
		if (Has("CLOAK", 50) && g_lastCloak) {
			auto cloak = RE::TESForm::LookupByID<RE::SpellItem>(g_lastCloak);
			if (combat && !cloakOn && cloak && now >= g_nextCloakTry) {
				// tenta no máximo a cada 2 s (se o cloak não "pegar", não fica lançando todo tick)
				g_nextCloakTry = now + 2.0;
				++g_cloakTries;
				g_skipUntil = now + 0.3;
				const bool cast = player->GetMagicCaster(CS::kInstant) != nullptr;
				if (cast) {
					player->GetMagicCaster(CS::kInstant)->CastSpellImmediate(cloak, false, player, 1.0f, false, 0.0f, player);
				}
				g_autoCloak = true;
				SKSE::log::info("Always Cloaked: {} lançado (tentativa {} neste combate){}", Name(cloak), g_cloakTries,
					cast ? (g_cloakTries > 1 ? " | o anterior não ficou ativo ou acabou" : "") : " | FALHOU: sem caster instantâneo");
			} else if (!combat && g_wasInCombat && g_autoCloak && cloak) {
				auto ph = player->GetHandle();
				player->AsMagicTarget()->DispelEffect(cloak, ph);
				g_autoCloak = false;
				SKSE::log::info("Always Cloaked: {} desligado (combate terminou, foi posto pelo perk)", Name(cloak));
			} else if (!combat && g_wasInCombat && cloak) {
				SKSE::log::info("Always Cloaked: combate terminou, {} fica (foi lançado por você)", Name(cloak));
			}
		}

		// STATIONARY: runa sob o jogador em combate (a primeira logo ao entrar em combate)
		const auto lvS = Tier("STATIONARY");
		if (lvS >= 50 && g_lastRune && combat) {
			if (!g_wasInCombat) {
				g_nextRune = now;
			}
			if (now >= g_nextRune) {
				PlaceRune(player);
				g_nextRune = now + (lvS >= 100 ? 15.0 : 30.0);
				SKSE::log::info("Proactive Preparations: próxima em {:.0f} s (STATIONARY {})", g_nextRune - now, lvS);
			}
		}
		if (g_runeCheckAt > 0.0 && now >= g_runeCheckAt) {
			g_runeCheckAt = 0.0;
			if (auto p = g_runeProj.get()) {
				SKSE::log::info("Proactive Preparations: 0.5 s depois o projétil da runa está em {} | jogador em {} | distância {:.0f}", Pos(p->GetPosition()),
					Pos(player->GetPosition()), p->GetPosition().GetDistance(player->GetPosition()));
			} else {
				SKSE::log::info("Proactive Preparations: 0.5 s depois o projétil da runa já sumiu (bateu em algo e virou runa, ou falhou)");
			}
		}
		g_wasInCombat = combat;
	}

	void CastInstall()
	{
		REL::Relocation<std::uintptr_t> pc{ RE::VTABLE_PlayerCharacter[0] };
		PlayerUpdateHook::func = pc.write_vfunc(0xAD, PlayerUpdateHook::thunk);
		REL::Relocation<std::uintptr_t> amc{ RE::VTABLE_ActorMagicCaster[0] };
		ChargeTimerHook::func = amc.write_vfunc(0x14, ChargeTimerHook::thunk);
		CasterUpdateHook::func = amc.write_vfunc(0x1D, CasterUpdateHook::thunk);
		REL::Relocation<std::uintptr_t> mp{ RE::VTABLE_MissileProjectile[0] };
		MissileUpdateHook::func = mp.write_vfunc(0xAB, MissileUpdateHook::thunk);
		REL::Relocation<std::uintptr_t> ex{ RE::VTABLE_Explosion[0] };
		ExplosionInitHook::func = ex.write_vfunc(0xA2, ExplosionInitHook::thunk);
		REL::Relocation<std::uintptr_t> bp{ RE::VTABLE_BeamProjectile[0] };
		ChainProjUpdateHook<0>::func = bp.write_vfunc(0xAB, ChainProjUpdateHook<0>::thunk);
		REL::Relocation<std::uintptr_t> fp{ RE::VTABLE_FlameProjectile[0] };
		ChainProjUpdateHook<1>::func = fp.write_vfunc(0xAB, ChainProjUpdateHook<1>::thunk);
		FlamePickHook::func = fp.write_vfunc(0xB7, FlamePickHook::thunk);
		FlameFireNodeHook::func = fp.write_vfunc(0x8B, FlameFireNodeHook::thunk);
		SKSE::log::info("perks: ganchos de cast instalados (PlayerUpdate, MagicCaster ChargeTimer/Update, MissileUpdate, ExplosionInit, Beam/FlameUpdate, FlameFireNode)");
	}

	void CastDataLoaded()
	{
		LoadSpellTags();
		if (auto src = RE::ScriptEventSourceHolder::GetSingleton()) {
			src->AddEventSink<RE::TESSpellCastEvent>(&g_castSink);
			src->AddEventSink<RE::TESHitEvent>(&g_hitSink);
		}
	}

	// co-save: deltas do jogador vão junto no save; última runa e último cloak
	void CastSave(SKSE::SerializationInterface* a_intfc)
	{
		if (a_intfc->OpenRecord('CAST', 1)) {
			a_intfc->WriteRecordData(g_bootsDelta);
			a_intfc->WriteRecordData(g_nullDelta);
			a_intfc->WriteRecordData(g_lastRune);
			a_intfc->WriteRecordData(g_lastCloak);
		}
	}

	bool CastLoad(SKSE::SerializationInterface* a_intfc, std::uint32_t a_type)
	{
		if (a_type != 'CAST') {
			return false;
		}
		float      boots = 0.0f, nul = 0.0f;
		RE::FormID rune = 0, cloak = 0;
		a_intfc->ReadRecordData(boots);
		a_intfc->ReadRecordData(nul);
		a_intfc->ReadRecordData(rune);
		a_intfc->ReadRecordData(cloak);
		if (auto player = RE::PlayerCharacter::GetSingleton()) {
			auto av = player->AsActorValueOwner();
			av->ModActorValue(RE::ACTOR_VALUE_MODIFIER::kTemporary, RE::ActorValue::kSpeedMult, -boots);
			av->ModActorValue(RE::ACTOR_VALUE_MODIFIER::kTemporary, RE::ActorValue::kResistMagic, -nul);
		}
		RE::FormID fixed = 0;
		g_lastRune = (rune && a_intfc->ResolveFormID(rune, fixed)) ? fixed : 0;
		g_lastCloak = (cloak && a_intfc->ResolveFormID(cloak, fixed)) ? fixed : 0;
		SKSE::log::info("perks cast: load | revertido SpeedMult {:+.0f} e ResistMagic {:+.0f} do save | última runa: {} | último cloak: {}", -boots, -nul,
			g_lastRune ? Name(RE::TESForm::LookupByID(g_lastRune)) : "nenhuma", g_lastCloak ? Name(RE::TESForm::LookupByID(g_lastCloak)) : "nenhum");
		return true;
	}

	void CastRevert()
	{
		g_bootsDelta = 0.0f;
		g_nullDelta = 0.0f;
		g_lastRune = 0;
		g_lastCloak = 0;
		g_autoCloak = false;
		g_wasInCombat = false;
		g_roulette.clear();
		g_ricochetTargets.clear();
		g_beamTargets.clear();
		g_chain = {};
		g_links.clear();  // os projéteis do save anterior já não existem
		g_linksSpell = nullptr;
		g_chainTo.clear();
		g_chainTargets.clear();
		g_runeCheckAt = 0.0;
		g_cloakTries = 0;
		g_nextCloakTry = 0.0;
		g_nextVacuum = 0.0;
	}
}

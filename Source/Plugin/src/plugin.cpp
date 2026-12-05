// UnravelingMagic.dll - natives Papyrus do Unraveling Magic (script UM_Native).
// Le o que o Papyrus nao enxerga: almas dentro de soul gems cheias por Soul Trap (ExtraSoul),
// encantamentos de itens feitos pelo jogador (ExtraEnchantment) e o estado "conhecido" dos encantamentos.
#include "PCH.h"
#include "Perks.h"
#include "Distribution.h"

namespace
{
	constexpr RE::FormID kAzurasStar = 0x00063B27;
	constexpr RE::FormID kBlackStar = 0x00063B29;
	constexpr RE::FormID kMagicDisallowEnchanting = 0x000C27BD;

	std::string Hex(RE::FormID a_id) { return std::format("{:08X}", a_id); }

	std::string Clean(const char* a_s)
	{
		std::string s = a_s ? a_s : "";
		for (auto& c : s) {
			if (c == '|' || c == '\n' || c == '\r') {
				c = ' ';
			}
		}
		return s;
	}

	RE::SOUL_LEVEL SoulOf(RE::ExtraDataList* a_x, RE::SOUL_LEVEL a_base)
	{
		if (a_x) {
			if (auto xs = a_x->GetByType<RE::ExtraSoul>()) {
				return xs->GetContainedSoul();
			}
		}
		return a_base;
	}

	bool IsWorn(RE::ExtraDataList* a_x)
	{
		return a_x && (a_x->HasType(RE::ExtraDataType::kWorn) || a_x->HasType(RE::ExtraDataType::kWornLeft));
	}

	RE::EnchantmentItem* EnchOf(RE::ExtraDataList* a_x, RE::EnchantmentItem* a_base)
	{
		if (a_x) {
			if (auto xe = a_x->GetByType<RE::ExtraEnchantment>(); xe && xe->enchantment) {
				return xe->enchantment;
			}
		}
		return a_base;
	}

	RE::EnchantmentItem* BaseEnch(RE::EnchantmentItem* a_e)
	{
		if (a_e && a_e->data.baseEnchantment) {
			return a_e->data.baseEnchantment;
		}
		return a_e;
	}

	RE::EnchantmentItem* FormEnch(RE::TESBoundObject* a_obj)
	{
		auto ef = a_obj ? a_obj->As<RE::TESEnchantableForm>() : nullptr;
		return ef ? ef->formEnchanting : nullptr;
	}

	bool Disallowed(RE::TESBoundObject* a_obj)
	{
		auto kw = a_obj ? a_obj->As<RE::BGSKeywordForm>() : nullptr;
		return kw && kw->HasKeywordID(kMagicDisallowEnchanting);
	}

	// Para cada item do inventario: chama a_fn(extraList ou nullptr, quantidade).
	// A parte "solta" (sem extraList) vem com nullptr.
	template <class F>
	void ForEachStack(RE::InventoryEntryData* a_entry, std::int32_t a_total, F&& a_fn)
	{
		std::int32_t used = 0;
		if (a_entry && a_entry->extraLists) {
			for (auto x : *a_entry->extraLists) {
				if (!x) {
					continue;
				}
				std::int32_t n = x->GetCount();
				if (n <= 0) {
					continue;
				}
				used += n;
				a_fn(x, n);
			}
		}
		if (a_total > used) {
			a_fn(nullptr, a_total - used);
		}
	}

	// ---------------- Soul gems ----------------
	// "FORMID|capacidade|alma|black|quantidade|nome", agrupado por (gem, alma).
	std::vector<std::string> GetSoulGems(RE::StaticFunctionTag*, RE::Actor* a_actor)
	{
		std::vector<std::string> out;
		if (!a_actor) {
			return out;
		}
		auto inv = a_actor->GetInventory([](RE::TESBoundObject& o) { return o.Is(RE::FormType::SoulGem); });
		for (auto& [obj, data] : inv) {
			auto gem = obj ? obj->As<RE::TESSoulGem>() : nullptr;
			if (!gem || data.first <= 0 || gem->GetFormID() == kAzurasStar || gem->GetFormID() == kBlackStar) {
				continue;
			}
			std::map<int, std::int32_t> bySoul;
			ForEachStack(data.second.get(), data.first, [&](RE::ExtraDataList* x, std::int32_t n) {
				bySoul[static_cast<int>(SoulOf(x, gem->GetContainedSoul()))] += n;
			});
			for (auto& [soul, n] : bySoul) {
				out.push_back(std::format("{}|{}|{}|{}|{}|{}", Hex(gem->GetFormID()), static_cast<int>(gem->GetMaximumCapacity()),
					soul, gem->CanHoldNPCSoul() ? 1 : 0, n, Clean(gem->GetName())));
			}
		}
		return out;
	}

	// Remove 'count' unidades da gem com exatamente essa alma. Retorna quantas vao ser removidas
	// (a remocao em si roda no proximo frame, na thread principal).
	std::int32_t RemoveSoulGems(RE::StaticFunctionTag*, RE::Actor* a_actor, RE::TESForm* a_gem, std::int32_t a_soul, std::int32_t a_count)
	{
		auto gem = a_gem ? a_gem->As<RE::TESSoulGem>() : nullptr;
		if (!a_actor || !gem || a_count <= 0) {
			return 0;
		}
		auto inv = a_actor->GetInventory([gem](RE::TESBoundObject& o) { return &o == gem; });
		auto it = inv.find(gem);
		if (it == inv.end()) {
			return 0;
		}
		std::vector<std::pair<RE::ExtraDataList*, std::int32_t>> plan;
		std::int32_t left = a_count;
		ForEachStack(it->second.second.get(), it->second.first, [&](RE::ExtraDataList* x, std::int32_t n) {
			if (left > 0 && static_cast<int>(SoulOf(x, gem->GetContainedSoul())) == a_soul) {
				std::int32_t take = std::min(n, left);
				plan.emplace_back(x, take);
				left -= take;
			}
		});
		std::int32_t total = a_count - left;
		if (total > 0) {
			auto handle = a_actor->CreateRefHandle();
			SKSE::GetTaskInterface()->AddTask([handle, gem, plan]() {
				auto ref = handle.get();
				if (!ref) {
					return;
				}
				for (auto& [x, n] : plan) {
					ref->RemoveItem(gem, n, RE::ITEM_REMOVE_REASON::kRemove, x, nullptr);
				}
			});
		}
		return total;
	}

	// ---------------- Itens encantados ----------------
	// "ITEM|ENCH|BASEENCH|conhecido|feitoPeloJogador|quantidade|valor|tipo|nomeItem|nomeEncantamento"
	// tipo: 0 arma, 1 armadura/vestuario. valor = o que o jogo mostra no inventario (com o encantamento).
	std::vector<std::string> GetEnchantedItems(RE::StaticFunctionTag*, RE::Actor* a_actor, bool a_includeWorn)
	{
		std::vector<std::string> out;
		if (!a_actor) {
			return out;
		}
		auto inv = a_actor->GetInventory([](RE::TESBoundObject& o) { return o.Is(RE::FormType::Weapon) || o.Is(RE::FormType::Armor); });
		for (auto& [obj, data] : inv) {
			if (!obj || data.first <= 0 || Disallowed(obj) || (data.second && data.second->IsQuestObject())) {
				continue;
			}
			auto weap = obj->As<RE::TESObjectWEAP>();
			if (weap && weap->IsStaff()) {
				continue;
			}
			auto formEnch = FormEnch(obj);
			struct Group
			{
				std::int32_t count{ 0 };
				std::int32_t value{ 0 };
			};
			std::map<RE::EnchantmentItem*, Group> byEnch;
			ForEachStack(data.second.get(), data.first, [&](RE::ExtraDataList* x, std::int32_t n) {
				if (!a_includeWorn && IsWorn(x)) {
					return;
				}
				auto e = EnchOf(x, formEnch);
				if (!e) {
					return;
				}
				auto& g = byEnch[e];
				if (g.count == 0) {
					RE::InventoryEntryData tmp{ obj, 1 };
					if (x) {
						tmp.AddExtraList(x);  // a lista temporaria nao e dona do ExtraDataList
					}
					g.value = tmp.GetValue();
				}
				g.count += n;
			});
			for (auto& [e, g] : byEnch) {
				auto base = BaseEnch(e);
				bool custom = (e->GetFormID() >> 24) == 0xFF;
				bool known = custom || (base && base->GetKnown());
				out.push_back(std::format("{}|{}|{}|{}|{}|{}|{}|{}|{}|{}", Hex(obj->GetFormID()), Hex(e->GetFormID()), Hex(base ? base->GetFormID() : 0),
					known ? 1 : 0, custom ? 1 : 0, g.count, g.value, weap ? 0 : 1, Clean(obj->GetName()), Clean(e->GetName())));
			}
		}
		return out;
	}

	std::int32_t RemoveEnchantedItem(RE::StaticFunctionTag*, RE::Actor* a_actor, RE::TESForm* a_item, RE::TESForm* a_ench, std::int32_t a_count)
	{
		auto obj = a_item ? a_item->As<RE::TESBoundObject>() : nullptr;
		auto ench = a_ench ? a_ench->As<RE::EnchantmentItem>() : nullptr;
		if (!a_actor || !obj || !ench || a_count <= 0) {
			return 0;
		}
		auto inv = a_actor->GetInventory([obj](RE::TESBoundObject& o) { return &o == obj; });
		auto it = inv.find(obj);
		if (it == inv.end()) {
			return 0;
		}
		auto formEnch = FormEnch(obj);
		std::vector<std::pair<RE::ExtraDataList*, std::int32_t>> plan;
		std::int32_t left = a_count;
		ForEachStack(it->second.second.get(), it->second.first, [&](RE::ExtraDataList* x, std::int32_t n) {
			if (left > 0 && !IsWorn(x) && EnchOf(x, formEnch) == ench) {
				std::int32_t take = std::min(n, left);
				plan.emplace_back(x, take);
				left -= take;
			}
		});
		std::int32_t total = a_count - left;
		if (total > 0) {
			auto handle = a_actor->CreateRefHandle();
			SKSE::GetTaskInterface()->AddTask([handle, obj, plan]() {
				auto ref = handle.get();
				if (!ref) {
					return;
				}
				for (auto& [x, n] : plan) {
					ref->RemoveItem(obj, n, RE::ITEM_REMOVE_REASON::kRemove, x, nullptr);
				}
			});
		}
		return total;
	}

	// ---------------- Encantamentos conhecidos ----------------
	// Encantamentos-base que aparecem em armas/armaduras jogaveis e desencantaveis.
	// "ENCH|conhecido|nome|tipo" (tipo: 0 arma, 1 armadura)
	std::vector<std::string> GetLearnableEnchantments(RE::StaticFunctionTag*, bool a_unknownOnly)
	{
		std::vector<std::string> out;
		auto dh = RE::TESDataHandler::GetSingleton();
		if (!dh) {
			return out;
		}
		std::set<RE::EnchantmentItem*> seen;
		auto visit = [&](RE::TESBoundObject* o, int kind) {
			if (!o || !o->GetPlayable() || Disallowed(o)) {
				return;
			}
			const char* n = o->GetName();
			if (!n || !*n) {
				return;
			}
			auto base = BaseEnch(FormEnch(o));
			const char* en = base ? base->GetName() : nullptr;
			if (!base || !en || !*en || !seen.insert(base).second) {
				return;
			}
			bool known = base->GetKnown();
			if (a_unknownOnly && known) {
				return;
			}
			out.push_back(std::format("{}|{}|{}|{}", Hex(base->GetFormID()), known ? 1 : 0, Clean(base->GetName()), kind));
		};
		// So itens "genericos" encantados (feitos a partir de um modelo: CNAM/TNAM), como "Iron Sword of Flames".
		// Itens unicos e cajados nao tem modelo e nao podem ser desencantados.
		for (auto w : dh->GetFormArray<RE::TESObjectWEAP>()) {
			if (w && w->templateWeapon && !w->IsStaff()) {
				visit(w, 0);
			}
		}
		for (auto a : dh->GetFormArray<RE::TESObjectARMO>()) {
			if (a && a->templateArmor) {
				visit(a, 1);
			}
		}
		return out;
	}

	bool IsEnchantmentKnown(RE::StaticFunctionTag*, RE::TESForm* a_ench)
	{
		auto e = BaseEnch(a_ench ? a_ench->As<RE::EnchantmentItem>() : nullptr);
		return e && e->GetKnown();
	}

	// Marca o encantamento-base como conhecido (o mesmo flag que o desencantamento grava no save).
	bool TeachEnchantment(RE::StaticFunctionTag*, RE::TESForm* a_ench)
	{
		auto e = BaseEnch(a_ench ? a_ench->As<RE::EnchantmentItem>() : nullptr);
		if (!e) {
			return false;
		}
		SKSE::GetTaskInterface()->AddTask([e]() {
			e->formFlags |= RE::TESForm::RecordFlags::kKnown;
			e->AddChange(RE::TESForm::ChangeFlags::kFlags);
		});
		return true;
	}

	std::int32_t GetVersion(RE::StaticFunctionTag*) { return 3; }

	bool Register(RE::BSScript::IVirtualMachine* a_vm)
	{
		constexpr auto cls = "UM_Native"sv;
		a_vm->RegisterFunction("GetVersion"sv, cls, GetVersion, true);
		a_vm->RegisterFunction("GetSoulGems"sv, cls, GetSoulGems, true);
		a_vm->RegisterFunction("RemoveSoulGems"sv, cls, RemoveSoulGems, true);
		a_vm->RegisterFunction("GetEnchantedItems"sv, cls, GetEnchantedItems, true);
		a_vm->RegisterFunction("RemoveEnchantedItem"sv, cls, RemoveEnchantedItem, true);
		a_vm->RegisterFunction("GetLearnableEnchantments"sv, cls, GetLearnableEnchantments, true);
		a_vm->RegisterFunction("IsEnchantmentKnown"sv, cls, IsEnchantmentKnown, true);
		a_vm->RegisterFunction("TeachEnchantment"sv, cls, TeachEnchantment, true);
		Perks::Register(a_vm);
		return true;
	}

	void SetupLog()
	{
		auto dir = SKSE::log::log_directory();
		if (!dir) {
			return;
		}
		auto sink = std::make_shared<spdlog::sinks::basic_file_sink_mt>((*dir / "UnravelingMagic.log").string(), true);
		auto logger = std::make_shared<spdlog::logger>("log", std::move(sink));
		spdlog::set_default_logger(std::move(logger));
		spdlog::set_level(spdlog::level::info);
		spdlog::flush_on(spdlog::level::info);
	}
}

SKSEPluginLoad(const SKSE::LoadInterface* a_skse)
{
	SKSE::Init(a_skse);
	SetupLog();
	SKSE::log::info("Unraveling Magic native plugin v3 carregado");
	SKSE::GetPapyrusInterface()->Register(Register);
	Perks::Install();
	SKSE::GetMessagingInterface()->RegisterListener([](SKSE::MessagingInterface::Message* a_msg) {
		if (a_msg->type == SKSE::MessagingInterface::kPreLoadGame || a_msg->type == SKSE::MessagingInterface::kNewGame) {
			Perks::OnGameLoad();  // antes do load: o Papyrus manda os níveis do save carregado
		} else if (a_msg->type == SKSE::MessagingInterface::kDataLoaded) {
			Distribution::Apply();  // itens nos baus, sem sobrescrever o registro de outros mods
			Perks::OnDataLoaded();
		}
	});
	return true;
}

// Distribuição de itens em containers sem override no ESP.
//
// Quando todos os plugins terminam de carregar (kDataLoaded), lê os arquivos
//   Data/SKSE/Plugins/UnravelingMagic/Containers/*.ini
// e acrescenta cada item ao container na memória. O registro que o jogo usa é o do plugin que
// venceu na ordem de carregamento (USSEP, Spell Research, patches de merge...), então nada do que
// outros mods colocaram no baú se perde, e a ordem do Unraveling Magic não importa.
// Nada vai para o save: a lista é refeita a cada vez que o jogo abre.
//
// Formato (um bloco por item; quantos arquivos e blocos quiser):
//   [UM_LootBoss]                              ; nome livre, só aparece no log
//   requires = Dawnguard.esm                   ; opcional: pula o bloco se faltar algum (vírgulas)
//   item = UnravelingMagic.esp|0xE60           ; Plugin|FormID local, ou EditorID
//   count = 1                                  ; opcional, padrão 1
//   container = Skyrim.esm|0x0002064F          ; uma linha por container (ou vários separados por vírgula)
// Containers aceitos: qualquer form com inventário-base (CONT e também NPC_).
// Se o container já tem o item (outro patch já pôs), não acrescenta de novo.
#include "PCH.h"
#include "Distribution.h"

namespace Distribution
{
	namespace
	{
		struct Block
		{
			std::string name;
			std::string file;
			std::vector<std::string> needs;
			std::string item;
			std::int32_t count{ 1 };
			std::vector<std::string> containers;
		};

		std::string Trim(std::string_view s)
		{
			auto b = s.find_first_not_of(" \t\r\n");
			if (b == std::string_view::npos) {
				return {};
			}
			auto e = s.find_last_not_of(" \t\r\n");
			return std::string(s.substr(b, e - b + 1));
		}

		std::vector<std::string> SplitList(std::string_view s)
		{
			std::vector<std::string> out;
			std::size_t p = 0;
			while (p <= s.size()) {
				auto c = s.find(',', p);
				auto part = Trim(s.substr(p, c == std::string_view::npos ? std::string_view::npos : c - p));
				if (!part.empty()) {
					out.push_back(std::move(part));
				}
				if (c == std::string_view::npos) {
					break;
				}
				p = c + 1;
			}
			return out;
		}

		std::string Lower(std::string s)
		{
			std::ranges::transform(s, s.begin(), [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
			return s;
		}

		void Parse(const std::filesystem::path& a_path, std::vector<Block>& a_out)
		{
			std::ifstream in(a_path);
			if (!in) {
				SKSE::log::warn("containers: não abriu {}", a_path.filename().string());
				return;
			}
			const auto file = a_path.filename().string();
			Block* cur = nullptr;
			std::string line;
			int n = 0;
			while (std::getline(in, line)) {
				++n;
				if (auto c = line.find_first_of(";#"); c != std::string::npos) {
					line.erase(c);
				}
				line = Trim(line);
				if (line.empty()) {
					continue;
				}
				if (line.front() == '[' && line.back() == ']') {
					cur = &a_out.emplace_back();
					cur->name = Trim(std::string_view(line).substr(1, line.size() - 2));
					cur->file = file;
					continue;
				}
				auto eq = line.find('=');
				if (!cur || eq == std::string::npos) {
					SKSE::log::warn("containers: {} linha {} ignorada", file, n);
					continue;
				}
				auto key = Lower(Trim(std::string_view(line).substr(0, eq)));
				auto val = Trim(std::string_view(line).substr(eq + 1));
				if (key == "item") {
					cur->item = val;
				} else if (key == "count") {
					try {
						cur->count = std::stoi(val);
					} catch (...) {
						SKSE::log::warn("containers: {} linha {}: count inválido", file, n);
					}
				} else if (key == "container" || key == "containers") {
					for (auto& c : SplitList(val)) {
						cur->containers.push_back(std::move(c));
					}
				} else if (key == "requires") {
					cur->needs = SplitList(val);
				} else {
					SKSE::log::warn("containers: {} linha {}: chave desconhecida '{}'", file, n, key);
				}
			}
		}

		// "Plugin.esp|0x123" (FormID local do plugin, funciona com ESL) ou EditorID.
		RE::TESForm* Resolve(const std::string& a_id)
		{
			if (auto bar = a_id.find('|'); bar != std::string::npos) {
				auto plugin = Trim(std::string_view(a_id).substr(0, bar));
				auto num = Trim(std::string_view(a_id).substr(bar + 1));
				RE::FormID local = 0;
				try {
					local = static_cast<RE::FormID>(std::stoul(num, nullptr, 16));
				} catch (...) {
					return nullptr;
				}
				auto dh = RE::TESDataHandler::GetSingleton();
				return dh ? dh->LookupForm(local & 0x00FFFFFF, plugin) : nullptr;
			}
			// EditorID: só funciona para tipos que o jogo guarda (ou com po3's Tweaks instalado)
			return RE::TESForm::LookupByEditorID(a_id);
		}

		bool PluginLoaded(const std::string& a_name)
		{
			auto dh = RE::TESDataHandler::GetSingleton();
			return dh && dh->LookupModByName(a_name) != nullptr;
		}

		bool Has(RE::TESContainer* a_cont, RE::TESBoundObject* a_obj)
		{
			for (std::uint32_t i = 0; i < a_cont->numContainerObjects; ++i) {
				auto e = a_cont->containerObjects[i];
				if (e && e->obj == a_obj) {
					return true;
				}
			}
			return false;
		}
	}

	void Apply()
	{
		const std::filesystem::path dir{ "Data/SKSE/Plugins/UnravelingMagic/Containers" };
		std::error_code ec;
		if (!std::filesystem::is_directory(dir, ec)) {
			SKSE::log::warn("containers: pasta {} não existe; nada distribuído", dir.string());
			return;
		}
		std::vector<std::filesystem::path> files;
		for (auto& e : std::filesystem::directory_iterator(dir, ec)) {
			if (e.is_regular_file() && Lower(e.path().extension().string()) == ".ini") {
				files.push_back(e.path());
			}
		}
		std::ranges::sort(files);  // ordem fixa: o log sai igual a cada vez

		std::vector<Block> blocks;
		for (auto& f : files) {
			Parse(f, blocks);
		}

		int added = 0, already = 0, missing = 0, skipped = 0;
		for (auto& b : blocks) {
			if (auto miss = std::ranges::find_if(b.needs, [](auto& p) { return !PluginLoaded(p); }); miss != b.needs.end()) {
				SKSE::log::info("containers: [{}] ({}) pulado: {} não está ativo", b.name, b.file, *miss);
				++skipped;
				continue;
			}
			auto itemForm = b.item.empty() ? nullptr : Resolve(b.item);
			auto item = itemForm ? itemForm->As<RE::TESBoundObject>() : nullptr;
			if (!item || b.count <= 0) {
				SKSE::log::warn("containers: [{}] ({}) item '{}' não encontrado ou inválido", b.name, b.file, b.item);
				++missing;
				continue;
			}
			int bAdded = 0, bAlready = 0, bMissing = 0;
			for (auto& id : b.containers) {
				auto form = Resolve(id);
				auto cont = form ? form->As<RE::TESContainer>() : nullptr;
				if (!cont) {
					SKSE::log::warn("containers: [{}] container '{}' não encontrado", b.name, id);
					++bMissing;
					continue;
				}
				if (Has(cont, item)) {
					++bAlready;
					continue;
				}
				cont->AddObjectToContainer(item, b.count, nullptr);
				++bAdded;
			}
			SKSE::log::info("containers: [{}] {} x{} -> {} adicionados, {} já tinham, {} não encontrados", b.name, b.item, b.count, bAdded,
				bAlready, bMissing);
			added += bAdded;
			already += bAlready;
			missing += bMissing;
		}
		SKSE::log::info("containers: {} arquivo(s), {} bloco(s): {} adicionados, {} já tinham, {} faltando, {} blocos pulados", files.size(),
			blocks.size(), added, already, missing, skipped);
	}
}

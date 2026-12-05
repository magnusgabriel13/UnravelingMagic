#pragma once

// Perks de knowledge (aba KNOWLEDGE > PERKS). O Papyrus informa o nível de cada tag com
// UM_Native.SetKnowledge; os efeitos rodam em ganchos de magia da engine.
namespace Perks
{
	void Install();                                          // ganchos (no load do plugin)
	void Register(RE::BSScript::IVirtualMachine* a_vm);      // natives do UM_Native
	void OnGameLoad();                                       // antes do load: esquece os níveis
	void OnDataLoaded();                                     // eventos (morte)

	std::int32_t KnowledgeLevel(const std::string& a_tag);  // nível da tag (perks.cpp)
	bool         Has(const std::string& a_tag, std::int32_t a_tier);  // perk do tier (50/100) liberado E ligado no menu
	std::int32_t Tier(const std::string& a_tag);                      // maior tier ligado: 100, 50 ou 0 (perks I/II)

	// perks_cast.cpp: perks das tags de forma (RITUAL, FIRING, CHANNELED, AIMED, SELF, STATIONARY, AOE, CONCENTRATED, CLOAK)
	void  CastInstall();
	void  CastDataLoaded();
	void  CastTick();                                  // thread principal, 4x/s
	float ChannelDamageMult(RE::MagicItem* a_spell);   // CHANNELED: multiplicador do dano da canalização
	void  CastSave(SKSE::SerializationInterface* a_intfc);
	bool  CastLoad(SKSE::SerializationInterface* a_intfc, std::uint32_t a_type);
	void  CastRevert();
}

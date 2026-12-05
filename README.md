# Unraveling Magic: documentação técnica

Skyrim SE/AE. Este arquivo é para quem mexe no mod (regras, arquivos, como compilar). Requisitos, instalação e uso estão no guia do usuário, `Docs/README.md` (em inglês, vai no zip).

Abas: **MAGIC** (ARTIFACTS, SCROLLS, MAGIC EXPERIMENTS, UNRAVEL MAGIC), **ALCHEMY** (INGREDIENTS, ABSTRACTION, PRODUCTION), **ENCHANTING** (JUICING, CONSUMING, UNRAVEL ENCHANTMENTS) e **KNOWLEDGE** (KNOWLEDGES, PERKS).

## Requisitos

Para jogar:
- **SKSE64**
- **Address Library for SKSE Plugins** (a DLL usa os IDs dela)
- **PapyrusUtil SE** (JsonUtil, StorageUtil, MiscUtil, PapyrusUtil)

Para compilar:
- **Scripts:** as fontes `.psc` do SKSE e do PapyrusUtil junto das do mod. O menu é só o SWF próprio (o antigo menu de listas do UIExtensions foi removido).
- **Menu:** MTASC 1.15 (`Tools/swf/buildswf.ps1`).
- **DLL:** Visual Studio 2022, CMake, vcpkg e CommonLibSSE-NG (seção "Compilar a DLL").

## Estrutura

```
UnravelingMagic/                          (= pasta Data do mod)
├─ Source/Scripts/
│  ├─ UM_Main.psc          entrada: hotkey/power, research journal, menu principal com abas
│  ├─ UM_Registry.psc      lê os JSON, registro de essências/ingredientes, descobertas, Essence of Mystery
│  ├─ UM_Alchemy.psc       aba ALCHEMY: INGREDIENTS / ABSTRACTION / PRODUCTION (e o knowledge em memória)
│  ├─ UM_Magic.psc         aba MAGIC: artefatos, scrolls, estudo de magias, teses; recebe também as mensagens da ENCHANTING
│  ├─ UM_Enchant.psc       aba ENCHANTING (funções globais): soul gems, Soul Juice, itens encantados
│  ├─ UM_Native.psc        declarações das funções nativas da UnravelingMagic.dll
│  ├─ UM_BurnoutEffect.psc efeito da doença Arcane Burnout
│  ├─ UM_InvTracker.psc    acompanha o inventário (ingredientes, journal, alembics, papel, tinta, livros, scrolls)
│  ├─ UM_Knowledge.psc     API global de KNOWLEDGE por TAG (nível 10–100); repassa os níveis para a DLL
│  ├─ UM_Util.psc          utilidades (trim, hex, formatação)
│  └─ UM_OpenMenuEffect.psc  efeito da lesser power que abre o menu (opcional, ainda sem registro no ESP)
├─ Source/Plugin/          a DLL do SKSE (C++23, CommonLibSSE-NG)
│  ├─ src/plugin.cpp       carga, funções nativas (soul gems, encantamentos, knowledge), mensagens do SKSE
│  ├─ src/perks.cpp        níveis de knowledge, perks de elemento (FIRE/FROST/LIGHTNING), ON/OFF dos perks, co-save
│  ├─ src/perks_cast.cpp   perks de CAST/TARGET/AREA (hooks de conjuração, projéteis, explosões, runas, cloaks)
│  ├─ include/Perks.h, include/PCH.h
│  └─ CMakeLists.txt, vcpkg.json, build.ps1
├─ SKSE/Plugins/StorageUtilData/UnravelingMagic/
│  ├─ Config.json          números de balanceamento, hotkey, essências e as TAGS de cada uma
│  ├─ Ingredients.json     188 ingredientes -> 4 essências (base + DLCs + Creation Club)
│  ├─ IngredientForms.json (gerado pelo xEdit; veja abaixo)
│  ├─ Spells.json          as 83 magias registradas (escola, dificuldade, tags)
│  └─ Patches/<Nome>.json  magias de outros mods (um JSON por patch; veja "Patches de compatibilidade")
├─ SKSE/Plugins/UnravelingMagic.dll
├─ Source/Interface/       o menu (SWF), em ActionScript 2
│  ├─ UMMenu.as / UMMenuBase.as    moldura, abas, dados e telas da ALCHEMY e da KNOWLEDGE
│  ├─ UMMagic.as / UMMagicBase.as  telas da MAGIC
│  ├─ UMEnchant.as                 telas da ENCHANTING
│  ├─ UMPerks.as                   KNOWLEDGE > PERKS (cartas, botões ON/OFF)
│  └─ UMDraw.as                    desenho (barras, chips, ícones das tags)
├─ Interface/unravelingmagic.swf
├─ Patches/                fontes dos patches (Apocalypse, Mysticism): tabela de tags + JSON gerado
├─ Docs/README.md          guia do usuário, em inglês (vai no zip do release)
└─ Tools/
   ├─ xEdit/UM_BuildPlugin.pas            cria o UnravelingMagic.esp
   ├─ xEdit/UM_ExportIngredientForms.pas  gera o IngredientForms.json
   ├─ swf/buildswf.ps1                    compila o SWF (MTASC 1.15 em Desktop\mtasc)
   ├─ patch/build_patch.ps1, esp_spells.ps1  geram o JSON de um patch a partir da tabela de tags e do ESP do outro mod
   └─ release/make_release.ps1            monta o zip do release (com instalador FOMOD)
```

Cada classe AS2 precisa ficar abaixo de **32 KB de bytecode** (o MTASC avisa "32 KiB or more"). Por isso o menu e a aba MAGIC estão divididos em duas classes cada (`UMMenu extends UMMenuBase`, `UMMagic extends UMMagicBase`).
Para compilar: `Tools\swf\buildswf.ps1 -SrcDir <...>\Source\Interface -OutSwf <...>\unravelingmagic.swf`.

## Regras implementadas (do BETA V1)

| Regra | Onde |
|---|---|
| Sem research journal: "You need a research journal to unravel Magic." | `UM_Main.OpenMenu` |
| A aba ALCHEMY exige um alembic no inventário | `UM_Alchemy.OpenTab` (FormList `UM_AlembicList`) |
| Chance de extração = 40 + Alchemy/2, com mínimo de 40% e máximo de 90%, rolada separadamente para cada uma das 4 essências | `ExtractionChance` + `Abstract` |
| XP de Alchemy = metade do valor em gold do item, por unidade abstraída | `Abstract` (`xpGoldMult`) |
| Cada sucesso descobre aquela essência (UNKNOWN → nome) | UM_Registry.AbstractRoll |
| **Essências são uma moeda do mod** (não são itens): guardadas no co-save (UM.Ess.<Nome>), visíveis e usáveis só pelo menu | UM_Alchemy (EssenceHave / CacheAddEssence) |
| Cada essência extraída com sucesso dá KNOWLEDGE nas suas TAGS | `GrantEssenceRewards` + `Config.json` |
| Ingrediente não registrado: sem XP, rola até 4 Essence of Mystery (moeda, não é item) | `Abstract` |
| PRODUCTION: 4 essências diferentes, sempre 100%; receita errada perde todas | `Synthesize` |
| Fabricar um ingrediente revela as 4 essências dele | `Synthesize` → `Discover(idx, 15)` |
| 4 Essence of Mystery → 1 ingrediente registrado aleatório | `TransmuteMystery` |

**Decisões que tomei e que você pode mudar:**
- A chance usa o nível **base** de Alchemy, sem bônus de equipamento.
- Se a receita estiver certa, mas o ingrediente não existir no seu jogo (por exemplo, um item do CC que você não tem), as essências são devolvidas.
- O ingrediente recebido na troca de Essence of Mystery **não** revela as essências dele.
- O menu abre pela hotkey **K** (`"hotkey": 37`, um DirectX scan code; 0 desativa) e/ou pela lesser power opcional.

## Pendências do design (já preparadas no código)

- **XP das skills do Skyrim por essência:** o beta cita uma tabela que ainda não existe. Ela entra no 3º campo de cada essência no `Config.json`, por exemplo:
  `"Frost|FROST,DESTRUCTION|Destruction:5;Alteration:2"`
- **Quantidade de KNOWLEDGE por tag:** `knowledgePerTag = 15` de XP de knowledge por essência extraída.

## Gerar o UnravelingMagic.esp (script do xEdit)

O `Tools/xEdit/UM_BuildPlugin.pas` cria o plugin inteiro (com flag ESL, master só o Skyrim.esm e DLCs oficiais):

| FormID | Registro | |
|---|---|---|
| `0xE00` | MISC `UM_ResearchJournal` | "Research Journal" |
| `0xE01`–`0xE0A` | MISC `UM_EssenceFrost` … `UM_EssenceDimension` | não são mais usados no jogo (as essências viraram moeda); servem só para converter itens de saves antigos |
| `0xE10` | FLST `UM_AlembicList` | `UM_Alembic` + alembics dos masters oficiais (só o Tolfdir's, item de quest) |
| `0xE11` | MISC `UM_Alembic` | "Alembic", item próprio do mod (vanilla não tem um alembic comum) |
| `0xE20` | QUST `UM_MainQuest` | Start Game Enabled + scripts UM_Main, UM_Registry, UM_Alchemy, UM_Magic |
| `0xE30` | MGEF `UM_TrackerEffect` | efeito constante invisível com o script `UM_InvTracker` |
| `0xE31` | SPEL `UM_TrackerAbility` | habilidade dada ao jogador pelo `UM_Main`; acompanha o inventário pelos eventos `OnItemAdded`/`OnItemRemoved` |
| `0xE40` | FLST `UM_SpellList` | as 83 magias do `Spells.json`, na mesma ordem (o script procura cada uma pelo livro que a ensina) |
| `0xE41`–`0xE43` | FLST `UM_PaperList`, `UM_InkList`, `UM_BurnedBookList` | Roll of Paper, Inkwell e Burned Book dos masters oficiais |
| `0xE44` | MISC `UM_CrypticBook` | "Cryptic Book", artefato de 400 XP, vale 20 gold |
| `0xE45` | FLST `UM_VendorLists` | listas "Use All" do estoque dos vendedores de tomos (`LItemSpellTomes00AllSpells` dos magos da corte e `LItemSpellTomes00All<Escola>` da Faculdade e do Talvas): o Papyrus põe 5 Rolls of Paper e 1 Inkwell nelas |
| `0xE46` | FLST `UM_LootLists` | listas de tomos de loot (idem, 3 papéis e 1 tinta) |
| `0xE50` | MGEF `UM_BurnoutEffect` | efeito da doença (script `UM_BurnoutEffect`) |
| `0xE51` | SPEL `UM_BurnoutDisease` | doença "Arcane Burnout" |
| `0xE60`, `0xE61` | LVLI `UM_LootBoss`, `UM_LootChest` | listas "Use All" que entram nos baús de chefe / baús comuns |
| `0xE62`–`0xE66` | LVLI `UM_LootCrypticBoss`, `UM_LootBurnedBoss`, `UM_LootCrypticChest`, `UM_LootBurnedChest`, `UM_LootBurnedBarrel` | um livro cada, com chance própria (10%, 20%, 2%, 6%, 2%) |
| (nenhum override) | baús, barris e sacos | o ESP não altera nenhum registro vanilla. A DLL põe as listas nos containers ao carregar o jogo (veja *Livros no mundo*) |

Os scripts procuram esses FormIDs sozinhos, então **nenhuma propriedade precisa ser preenchida**. Se você mudar algo no CK depois, as propriedades preenchidas lá têm prioridade.

1. Copie `UM_BuildPlugin.pas` para a pasta `Edit Scripts` do SSEEdit.
2. Tire o `UnravelingMagic.esp` antigo da pasta do mod (ou desmarque-o na janela de plugins do SSEEdit): o script cria o arquivo do zero.
3. Abra o SSEEdit carregando só `Skyrim.esm`, `Update.esm`, `Dawnguard.esm`, `HearthFires.esm` e `Dragonborn.esm`.
4. Clique direito em Skyrim.esm → *Apply Script* → `UM_BuildPlugin`. Confira as mensagens: quantas das 83 magias foram achadas, se papel, tinta, Burned Book e as leveled lists foram encontrados (`UM_VendorLists: 6 of 6`).
5. Feche o SSEEdit e confirme o salvamento. No MO2 o arquivo vai para *overwrite*; mova para o mod.

Só quem desenvolve o mod precisa fazer isso; o usuário final recebe o ESP pronto.

Para uma essência nova, crie a próxima MISC no FormID seguinte (`0xE0B`, `0xE0C`…).
Os dados são recarregados sozinhos quando os JSON mudam de tamanho (conferido ao abrir o menu).

**Para testar:** `player.additem FE<xxx>E00 1` (o journal) e `FE<xxx>E11` (o alembic). Use `help "Research Journal" 4` no console para ver o FormID completo.

**Como o jogador consegue o journal e o alembic** (tudo por script, sem registros novos no ESP):
- **Vendedores:** `UM_Magic.DistributeItems` versão 3 põe 1 `UM_ResearchJournal` e 1 `UM_Alembic` em cada lista de `UM_VendorLists` (as mesmas do papel e da tinta: magos da corte, professores da Faculdade, Talvas).
- **Cama do jogador na Faculdade:** `UM_Magic.PlaceCollegeKit` cria os dois sobre a cama `Skyrim.esm 00083180` (NobleBedSingle01 com dono Player, célula `WinterholdCollegeHallofAttainment` `000CAB91`). A cama não é persistente, então o script só a encontra com a célula carregada. Quem chama:
  - `UM_InvTracker.OnLocationChange`, ao entrar em `WinterholdCollegeDormitory2Location` (`000D16E5`);
  - `UM_Magic.GameLoaded`, quando o save é carregado lá dentro.

  Os itens nascem desligados, vão para 70 unidades acima do centro da cama (22 para cada lado no eixo X local), aparecem e caem sobre o colchão. Roda uma vez por save (`UM.CollegeKit` = 1). Se a cama não carregar em 15 s, ou se outro mod a desligar, o script não marca a flag e tenta de novo na próxima entrada.

A lesser power (`UM_OpenMenuEffect`) é opcional e ainda precisa ser criada no CK.

## Aba MAGIC

| Sub-aba | Regra | Onde |
|---|---|---|
| ARTIFACTS | Burned Book = 200 XP numa escola aleatória; Cryptic Book = 400. Knowledge = 4× o XP na tag da escola e em 2–6 tags aleatórias (sem escolas nem dificuldades). O livro é consumido. | `UM_Magic.StudyArtifact` |
| SCROLLS | XP da escola = 4 × o gold do scroll; knowledge = 4 × esse XP em cada tag da magia. *Carried* mostra os scrolls no inventário; *Consumed* é o histórico. | `ConsumeScroll` |
| MAGIC EXPERIMENTS | Magias aprendidas e registradas; estudo de 3/6/12/24 h (o tempo passa). XP = 3·mod²·h^1,5; knowledge = 4×XP em todas as tags que não são dificuldade. Burnout = mod·h·100 / nível da escola. | `Study` |
| UNRAVEL MAGIC | WRITE THESIS: tag + dificuldade; gasta `mod` Rolls of Paper, burnout = mod×10, precisa de Inkwell (não gasta). APPLY THESIS: tese de escola + pelo menos 2 teses; a dificuldade é a da tese mais baixa; a magia precisa ter exatamente essas tags. Chance = (escola/(mod·20)) × Π(knowledge/(mod·20)), máximo 100%. As teses são gastas no sucesso e na falha (não são gastas se você já conhece a magia). | `WriteThesis`, `ApplyThesis` |

- **mod** da dificuldade: Novice 1, Apprentice 2, Adept 3, Expert 4, Master 5.
- **Burnout:** o limite é a magicka base do jogador; um estudo que passaria do limite é bloqueado. Com ≥ 50% do limite aparece a doença Arcane Burnout. Cure Disease (ou subir de nível) zera o burnout.
- **Teses** são uma moeda do menu (como as essências), guardadas em `UM.Th`.
- **Papel e tinta** entram nas listas "Use All" do estoque dos vendedores de tomos (o jogo sorteia a lista inteira a cada reposição, de 48 em 48 horas), então todo estoque novo vem com 5 Rolls of Paper e 1 Inkwell. Vale para os magos da corte, os professores da Faculdade e o Talvas. Roda uma vez por save (`UM.Distributed`: a versão 1 não tinha a Faculdade; a 3 acrescenta 1 Research Journal e 1 Alembic por estoque).
- **Livros no mundo:** a DLL põe uma lista do mod em cada baú de chefe (`UM_LootBoss`), baú comum de masmorra (`UM_LootChest`), barril e saco (`UM_LootBurnedBarrel`) dos masters oficiais: 27 + 36 + 30 containers, listados em `SKSE\Plugins\UnravelingMagic\Containers\UnravelingMagic.ini`. Chances padrão: Cryptic Book 10% em baú de chefe e 2% em baú comum; Burned Book 20% em baú de chefe, 6% em baú comum e 2% em barril ou saco. Mude no `Config.json` (`lootCrypticBoss`, `lootCrypticChest`, `lootBurnedBoss`, `lootBurnedChest`, `lootBurnedBarrel`, em %); o script aplica a cada save carregado. Containers que já foram gerados no save só recebem a chance quando o jogo os repõe.
- **Compatibilidade (containers):** nenhum override no ESP. No `kDataLoaded` a DLL (`src/distribution.cpp`) lê todos os `*.ini` de `Data\SKSE\Plugins\UnravelingMagic\Containers\` e chama `TESContainer::AddObjectToContainer` no registro que venceu a ordem de carregamento. O que USSEP, Spell Research, Snow Elven Arsenal ou um patch de merge puseram no baú continua lá, com o mod em qualquer posição. Nada vai para o save; a lista é refeita a cada vez que o jogo abre.
  - Formato: blocos `[Nome]` com `item = Plugin.esp|0xFormID` (ou EditorID), `count`, `container = ...` (uma por linha ou separadas por vírgula) e `requires = Plugin.esp` opcional (pula o bloco se o plugin não estiver ativo). Aceita CONT e NPC_.
  - Para distribuir um item novo: crie o LVLI/MISC no ESP e acrescente um bloco ao `.ini` (ou um `.ini` novo na mesma pasta, por exemplo num patch). Não precisa recompilar a DLL.
  - Container que já tem o item não ganha outra entrada (um patch de merge que já incluiu a lista não duplica).
  - O `UnravelingMagic.log` mostra uma linha `containers:` por bloco (adicionados / já tinham / não encontrados).
  - O `.ini` atual foi gerado a partir dos 93 overrides que o ESP 0.1.0 tinha. O ESP antigo, com os overrides, está em `Backup\UnravelingMagic.esp.v0.1.0-with-CONT`.
- XP de escola usa `Game.AdvanceSkill`, como a alquimia.

**Para testar:** `player.additem` com os FormIDs de Roll of Paper (`help "Roll of Paper" 4`), Inkwell e Burned Book, e `player.additem FE<xxx>E44 1` para o Cryptic Book.

## KNOWLEDGE (nível por tag)

Cada tag tem um nível de 10 a 100 na curva de XP das skills do Skyrim (XP para passar do nível L = L^1,95). O valor salvo é um número só, `nível.fração` (23.40 = nível 23 e 40% do caminho até o 24).
Nível inicial: 20 para elfos e Bretões, 10 para as outras raças do jogo base, 15 para raças de mods. Saves com o formato antigo (pontos) são convertidos uma vez (`UM.KnowVer = 2`): os pontos viram XP a partir do nível inicial.
O `UM_Knowledge` repassa cada nível para a DLL (`UM_Native.SetKnowledge`), e é a DLL que aplica os perks.

**Teste:** `"debugKnowledge": "FIRE:100,FROST:50"` no Config.json força esses níveis a cada load. Deixe vazio (`""`) no release.

## KNOWLEDGE > PERKS (DLL)

Perks passivos, liberados quando a tag chega a 50 e a 100. A lista e os textos ficam em `UMPerks.as`; os efeitos ficam em `perks.cpp` (FIRE, FROST, LIGHTNING) e em `perks_cast.cpp` (RITUAL, FIRING, CHANNELED, AIMED, SELF, STATIONARY, AOE, CONCENTRATED, CLOAK).

- **ON/OFF:** a DLL guarda o conjunto de perks desligados (`TAG|tier`, por exemplo `FIRE|100`). Todo efeito consulta `Perks::Has(tag, tier)` (liberado E ligado) ou `Perks::Tier(tag)` (maior tier ligado: 100, 50 ou 0).
- **Pares I/II** (`kPairTags`: RITUAL, FIRING, CHANNELED, STATIONARY, AOE, CONCENTRATED): só um tier fica ligado. Ligar um desliga o outro. Quando o nível passa de <100 para ≥100, a DLL liga o II e desliga o I (`NormalizePairLocked`) e avisa o menu.
- **Protocolo menu ↔ DLL** (o Papyrus não participa):
  - menu → DLL: `skse.SendModEvent("UM_Perk", "TAG|tier|1")` (liga), `"TAG|tier|0"` (desliga) ou `"get"` (pede o estado). O menu pede `get` ao abrir e repete a cada 120 quadros, até 4 vezes, até receber a resposta.
  - DLL → menu: `_root.umPerkOff("FIRE|100,RITUAL|50")`, a lista dos desligados, enviada por `AddUITask` depois de cada mudança e quando o menu manda `UM_Action` "ready".
  - Os nomes dos eventos são comparados sem diferenciar maiúsculas (o `BSFixedString` pode mudar a caixa).
- **Log:** `Documents\My Games\Skyrim Special Edition\SKSE\UnravelingMagic.log` (DLL). As linhas do menu vão para o `skse64.log` com o prefixo `[UnravelingMagic]`.

## Aba ENCHANTING

| Sub-aba | Regra | Onde |
|---|---|---|
| JUICING | Soul gems cheias → Soul Juice + XP de Enchanting. A recompensa segue a **alma**, não o tamanho da gem. Fragmentos também contam. | `UM_Enchant.SoulJuice`, `SoulXp` |
| CONSUMING | Itens encantados não equipados (sem únicos nem de quest) → Soul Juice (`itemJuiceMult` × valor) + XP. | `UM_Enchant.Handle` |
| UNRAVEL ENCHANTMENTS | `juiceCost` (100) de Soul Juice → aprende um encantamento desconhecido ao acaso (como desencantar). | `UM_Enchant.Drink` + `UM_Native.TeachEnchantment` |

- O Soul Juice é uma moeda do menu (`UM.Juice` no co-save).
- A leitura de gems e de itens encantados, as remoções e o "aprender" rodam na DLL (`plugin.cpp`). Sem a DLL a aba mostra *"The enchanting arts need UnravelingMagic.dll."*
- XP de Enchanting: `AdvanceSkill` multiplica pelo *Skill Use Mult* (900 no vanilla), então `AddEnchXp` divide por ele antes.

## IngredientForms.json (passo obrigatório para a PRODUCTION completa)

A ABSTRACTION reconhece ingredientes pelo nome e "aprende" o FormID de cada um enquanto você joga. Mas, para **fabricar** um ingrediente que você nunca teve, o mod precisa do FormID. O script do xEdit gera isso a partir da sua load order:

1. Copie `Tools/xEdit/UM_ExportIngredientForms.pas` para a pasta `Edit Scripts` do SSEEdit.
2. Abra o SSEEdit em **inglês**, clique direito em qualquer plugin → *Apply Script* → `UM_ExportIngredientForms`.
3. O arquivo é gravado em `SKSE/Plugins/StorageUtilData/UnravelingMagic/IngredientForms.json` (no MO2 ele vai para *overwrite*; mova para o mod).

## Como estender

- **Adicionar ou alterar um ingrediente:** edite `Ingredients.json` no formato `"Nome|Ess1,Ess2,Ess3,Ess4"`. Para ingredientes de outros mods, use `"Nome|Ess1,Ess2,Ess3,Ess4|Plugin.esp|0x000801"`. Recarregar o save já aplica.
- **Adicionar uma essência:** acrescente uma linha em `essences` no `Config.json` (e a cor dela em `UMMenu.as`). O limite é 31.
- **Dar conhecimento:** `UM_Knowledge.AddTags("CHANNELED,DESTRUCTION,FROST", 5.0)`.
- **Novo perk:** acrescente o tier em `UMPerks.as` (com `live: true` quando o efeito existir) e o efeito na DLL, testando `Perks::Has("TAG", 50/100)`. Se a tag tiver par I/II, ponha `pair: true` no `UMPerks.as` e a tag em `kPairTags` (`perks.cpp`).
- **Patch para outro mod de magias:** escreva a tabela de tags (veja `Patches/*/Source/*_tags.txt`) e gere o JSON com `Tools/patch/build_patch.ps1`. O JSON vai em `StorageUtilData/UnravelingMagic/Patches/` e é lido sozinho.
- **Escutar eventos:** `UM_KnowledgeGained`, `UM_EssenceExtracted`, `UM_IngredientAbstracted`, `UM_IngredientSynthesized`, `UM_SynthesisFailed`.

## Onde o progresso fica salvo

No co-save do PapyrusUtil, indexado pelo nome do ingrediente: `UM.Disc.<Nome>`, `UM.Mystery`, `UM.Know.<TAG>` e `UM.LearnedForm.<Nome>`. Da aba MAGIC: `UM.Burnout`, `UM.BurnLevel`, `UM.Th` (teses), `UM.ScUsed`/`UM.ScGold` (scrolls consumidos), `UM.Distributed` e `UM.CollegeKit` (journal e alembic já postos na cama da Faculdade). Da ENCHANTING: `UM.Juice`.

No co-save da DLL (ID `'UMAG'`):

| Registro | Conteúdo |
|---|---|
| `POFF` | perks desligados no menu (o "perfil" de perks de cada save) |
| `NUMB` | inimigos sob Numbing Cold (para desfazer o -AttackDamageMult ao carregar) |
| `NECR` | inimigos sob Freeze Necrosis e os deltas de SpeedMult / WeaponSpeedMult / LeftWeaponSpeed aplicados |
| `CAST` | delta de velocidade do Augmented Boots, última Rune e último Cloak usados |

Ao carregar, os deltas de NUMB/NECR só são desfeitos se o modificador temporário do ator ainda contiver aquele valor (`UndoSaved`).

## Desempenho (por que o código é organizado assim)

Com o menu aberto, cada chamada do Papyrus ao jogo (`GetItemCount`, `AddItem`, `AdvanceSkill`…) ou a outro script custa ~50 ms (medido). Por isso:

- **Inventário acompanhado, não contado:** a habilidade `UM_TrackerAbility` (script `UM_InvTracker`) atualiza a contagem de ingredientes, do journal e dos alembics a cada item que entra ou sai, durante o jogo. Ao abrir, o menu pega tudo numa chamada. A cada save carregado o inventário é recontado por trás. Sem a habilidade (ESP antigo), o menu conta item por item ao abrir.
- **Ações em memória:** o `UM_Alchemy` recebe os eventos do menu, usa os arrays do `UM_Registry` por referência e guarda essências, Mystery, knowledge e descobertas em memória. Responde ao menu na hora e só depois aplica itens/XP no jogo e grava no co-save (`FlushPending`).
- **Envios parciais:** depois de cada ação, só vão ao menu os ingredientes, itens e tags que mudaram (`BEGIN|DELTA`).
- **MAGIC:** o `UM_Magic` manda os dados para `_root.umMagic` em blocos de até 100 linhas e recebe as ações pelo mesmo evento `UM_Action` (mensagens `m|...`). O log de debug mostra o tempo de cada envio ("magic data") e de cada ação ("magic action").

## Compilar a DLL

`Source/Plugin/build.ps1` configura e compila com CMake + vcpkg (triplet `x64-windows-static-md`) e copia a DLL para `SKSE/Plugins`. Os caminhos padrão (CommonLibSSE-NG, pasta de build, vcpkg) ficam no topo do script e no `CMakeLists.txt` (`COMMONLIB_DIR`).

- A DLL é compilada para SE e AE (`ENABLE_SKYRIM_SE` / `ENABLE_SKYRIM_AE`); VR fica desligado.
- Os hooks são por vtable (`write_vfunc`) com os IDs da Address Library: sem ela a DLL não carrega.
- Testada só no 1.6.1170.

## Gerar o release

```
powershell -ExecutionPolicy Bypass -File Tools\release\make_release.ps1
```

O script monta `Release\UnravelingMagic-v<versão>.zip`, só para o usuário final (sem fontes, ferramentas nem este arquivo):

- **Raiz = pasta Data:** `UnravelingMagic.esp`, `Interface/`, `Scripts/` (um `.pex` por `.psc` de `Source/Scripts`) e `SKSE/` (DLL e JSON). Os arquivos do jogo vêm da pasta do mod no MO2 (`-ModDir`), que é a versão testada. O `Config.json` vem desta pasta, com `debugKnowledge` vazio.
- `Optional/Apocalypse Patch` e `Optional/Mysticism Patch`: o JSON de cada patch, já na estrutura da pasta Data.
- `fomod/`: instalador do MO2/Vortex (`Tools/release/fomod`). Instala a raiz e oferece os patches; cada um aparece como *Recommended* quando o ESP do mod correspondente está ativo.
- `README.md`: o guia do usuário, em inglês (`Docs/README.md`).

Como a raiz já é uma pasta Data válida, o zip também funciona se o gerenciador instalar sem o FOMOD; nesse caso os patches ficam inativos em `Optional/`.

O script confere se todo caminho citado no `ModuleConfig.xml` existe no zip e se os caminhos usam `/`. Ele avisa quando a DLL, o SWF ou os `.pex` da pasta do mod são diferentes dos daqui (sinal de que falta copiar um build), quando sobra na pasta do mod um `.pex` sem fonte, e quando algum arquivo contém o caminho do seu usuário do Windows.

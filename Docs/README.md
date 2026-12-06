# Unraveling Magic 0.1.5

A magical research mod for Skyrim Special Edition / Anniversary Edition. It adds its own menu with four tabs:

- **MAGIC**: study artifacts, scrolls and the spells you know, write theses and learn new spells;
- **ALCHEMY**: extract essences from ingredients and craft ingredients from them;
- **ENCHANTING**: turn soul gems and enchanted items into Soul Juice and learn enchantments;
- **KNOWLEDGE**: see your knowledge of each tag (FIRE, FROST, AIMED, RITUAL…) and the **passive perks** it unlocks.

> **Development build.** It works, but it is still being tested. Back up your saves before using it, and include the logs (section 7) when you report a problem.

---

## 1. Requirements

### Required (install these **before** Unraveling Magic)

| What | Tested version | Where | Notes |
|---|---|---|---|
| **Skyrim Special Edition / Anniversary Edition** | 1.6.1170 (Steam) | Steam | Needs Dawnguard, Hearthfire and Dragonborn, which every copy of SE/AE includes. |
| **SKSE64** (Skyrim Script Extender) | 2.2.6 | https://skse.silverlock.org | Get the build for **your** game version. |
| **Address Library for SKSE Plugins** | 11 | https://www.nexusmods.com/skyrimspecialedition/mods/32444 | File *All in one (all game versions)*. Without it the mod's DLL does not load. |
| **PapyrusUtil SE** – Modders Scripting Utility Functions | 4.6 | https://www.nexusmods.com/skyrimspecialedition/mods/13048 | Pick the file for your game version (AE or SE). |

### Optional

| What | Why |
|---|---|
| **Apocalypse – Magic of Skyrim** (10.2.3) – https://www.nexusmods.com/skyrimspecialedition/mods/1090 | With the included patch, 147 Apocalypse spells join the mod (plane tag APOCALYPTIC). |
| **Mysticism – A Magic Overhaul** (2.4.2) – https://www.nexusmods.com/skyrimspecialedition/mods/27839 | With the included patch, 129 new Mysticism spells join the mod (plane tag MYSTIC). |

SkyUI is **optional**: with it, the mod has a page in the Mod Configuration Menu (MCM) where you can change the hotkey. Without it, everything else works the same, and the hotkey comes from `Config.json`.

**Game versions:** tested on AE 1.6.1170. SE 1.5.97 should work (the DLL is built for both SE and AE), but it is **untested**. Skyrim VR is **not supported**.

---

## 2. Installation

### 2.1 Prepare the game (skip if you already use SKSE mods)

1. Install Skyrim SE/AE from Steam. Start it once from the launcher, wait for the main menu, then quit. This creates the settings files.
2. Check your game version: right-click `SkyrimSE.exe` → *Properties* → *Details* → *Product version*.
3. Install a mod manager. **Mod Organizer 2** is recommended (https://www.nexusmods.com/skyrimspecialedition/mods/6194). **Vortex** also works.
4. Install **SKSE64** for your game version:
   - copy `skse64_loader.exe` and `skse64_1_6_xxxx.dll` into the game folder, next to `SkyrimSE.exe`;
   - copy the `Data\Scripts` folder from the SKSE archive into the game's `Data` folder (or install that `Data` folder as a mod in MO2).
5. From now on, **always start the game through SKSE**. In MO2, pick *SKSE* in the executable list and click *Run*. In Vortex, use the SKSE tool on the Dashboard.
6. To check it, open the console in game (`~` key) and type `getskseversion`. It should print the SKSE version.

### 2.2 Install the requirements

Install them with your mod manager, in this order:

1. **Address Library for SKSE Plugins**
2. **PapyrusUtil SE**
3. (optional) Apocalypse and/or Mysticism, if you want the patches

Then **enable** each of them.

### 2.3 Install Unraveling Magic

The archive has a **FOMOD installer**, which Mod Organizer 2 and Vortex open on their own.

**Mod Organizer 2**
1. Click *Install a new mod from an archive* (the CD icon) and pick the `UnravelingMagic-v<version>.zip` archive.
2. The installer lists the patches. The ones that match mods active in your game are already ticked. Click *Install*.
3. Tick **Unraveling Magic** in the left pane.
4. In the *Plugins* tab on the right, make sure `UnravelingMagic.esp` is ticked.

**Vortex**
1. Drag the archive into the *Mods* page and click *Install*.
2. Pick the patches in the installer, then *Enable* the mod and *Deploy*.
3. In the *Plugins* page, make sure `UnravelingMagic.esp` is enabled.

**Manual (no mod manager)**
1. Extract the archive anywhere.
2. Copy `UnravelingMagic.esp` and the `Interface`, `Scripts` and `SKSE` folders into `...\steamapps\common\Skyrim Special Edition\Data`.
3. For a patch, also copy the **contents** of `Optional\Apocalypse Patch` and/or `Optional\Mysticism Patch` into the same `Data` folder.
4. Enable the plugin: open `%LOCALAPPDATA%\Skyrim Special Edition\Plugins.txt` in Notepad and add the line `*UnravelingMagic.esp`.

### 2.4 Load order

- `UnravelingMagic.esp` is **ESL-flagged**, so it does not use a plugin slot. The patches have no plugin: they are JSON files only.
- Load order does not matter. The plugin edits no vanilla record: the books are added to chests, barrels and sacks by the SKSE plugin when the game starts (section 5), on top of whatever other mods put there.

### 2.5 Check that it works

1. Start the game through SKSE and start a new game or load a save. Wait about 10 seconds.
2. Press **K**. The menu should open with *"You need a research journal to unravel Magic."* That already shows the mod is working: you only need the journal (section 3.1).
3. Also check `Documents\My Games\Skyrim Special Edition\SKSE\UnravelingMagic.log`. It should contain the line `Unraveling Magic native plugin v3 carregado`.

If the menu does not open, see section 8.

---

## 3. Getting started

### 3.1 Research Journal and Alembic

The whole menu needs a **Research Journal** in your inventory. The ALCHEMY tab also needs an **Alembic**. You can get both in two ways:

- **At the College of Winterhold:** a Research Journal and an Alembic are waiting **on your bed**, in your room in the *Hall of Attainment*. They appear the first time you enter that building, once per save. It is the room the College gives you when you join, but the items are there even before that.
- **From merchants:** the jarls' **court wizards**, the **College teachers** and **Talvas** (Dragonborn) sell 1 Research Journal and 1 Alembic in each new stock. A merchant's current stock only changes when it restocks, every 48 in-game hours.

**With the console** (to skip all that):
```
help "Research Journal" 4
```
It answers with something like `MISC: (FE0xxE00) 'Research Journal'`. Use the code it shows:
```
player.additem FE0xxE00 1
```
For the alembic, use `help "Alembic" 4` and pick the result whose code **ends in `E11`**. *Tolfdir's Alembic* is a quest item, don't use that one.
```
player.additem FE0xxE11 1
```

### 3.2 Menu controls

| Key | Action |
|---|---|
| **K** | opens and closes the menu. Change it in **MCM → Unraveling Magic → Open menu** (needs SkyUI) or in `Config.json` (section 6). |
| **Tab** | closes |
| Click a tab | switches tab (MAGIC, ALCHEMY, ENCHANTING, KNOWLEDGE) |
| ← / → | switches section inside a tab |
| ↑ / ↓ | selects an item in a list |
| **E** | main action of the screen (abstract, produce, study…) |

The bar at the bottom of the menu always shows the keys for the current screen.

### 3.3 What each tab does

**MAGIC** (needs the journal)
- **ARTIFACTS**: study *Burned Books* and *Cryptic Books*, found in dungeon chests, barrels and sacks. Each book gives XP in a magic school and knowledge in several tags. The book is used up.
- **SCROLLS**: consume scrolls from your inventory for school XP and knowledge in the spell's tags.
- **MAGIC EXPERIMENTS**: study a spell you already know for 3, 6, 12 or 24 hours (time passes). Longer studies give more XP and knowledge, and more **Arcane Burnout**.
- **UNRAVEL MAGIC**: write **theses** (tag + difficulty; they use *Roll of Paper* and need an *Inkwell*), then apply a set of theses to try to **learn a new spell** with exactly those tags. Court wizards, College teachers and Talvas sell paper and ink.
- **Arcane Burnout:** the limit is your base Magicka. Above 50% of it you catch the *Arcane Burnout* disease, and a study that would pass the limit is blocked. *Cure Disease* or leveling up clears it.

**ALCHEMY** (needs the journal and an alembic)
- **ABSTRACTION**: turns ingredients into **essences** (Frost, Fire, Lightning, Life, Death, Mind, Balance, Energy, Time, Dimension). Each of the ingredient's 4 essences is rolled separately, with a 40% + Alchemy/2 chance (minimum 40%, maximum 90%). It also gives Alchemy XP and knowledge.
- **INGREDIENTS**: shows what you have discovered about each ingredient.
- **PRODUCTION**: combine 4 different essences to **craft** an ingredient. The right recipe always works; a wrong one loses the essences.
- Ingredients the mod does not know become **Essence of Mystery**. 4 of them become 1 random ingredient.

**ENCHANTING** (needs the journal)
- **JUICING**: turns filled soul gems into **Soul Juice** and Enchanting XP. The reward follows the soul, not the gem size.
- **CONSUMING**: destroys enchanted items that are not equipped (unique and quest items are left out) for Soul Juice.
- **UNRAVEL ENCHANTMENTS**: spend Soul Juice to learn a random unknown enchantment.

**KNOWLEDGE**
- **KNOWLEDGES**: your level in each tag, from 10 to 100, on the same XP curve as Skyrim's skills. The starting level is 20 for elves and Bretons, 10 for the other base-game races and 15 for races from mods.
- **PERKS**: the passive perks that knowledge unlocks (next section).

Essences, theses, Soul Juice and knowledge are **mod currencies**: they live in your save (the SKSE co-save), not in your inventory.

---

## 4. Perks (KNOWLEDGE → PERKS)

Perks are **passive** and are not bought: each one unlocks by itself when its tag reaches **50** or **100**.

### ON/OFF button

- Every unlocked perk has an **ON/OFF** button. While off, its effect stops until you turn it back on.
- Your choice is saved **in each save**: every character keeps its own perk "profile", and it comes back the same when you load.
- **I/II perks** (RITUAL, FIRING, CHANNELED, STATIONARY, AOE, CONCENTRATED): only one of the two is on at a time; turning one on turns the other off. When the tag reaches 100, **II is turned on automatically** in place of I, and you can switch back to I if you prefer.

### List

| Tag | 50 | 100 |
|---|---|---|
| **FIRE** | *Melting Point*: your fire ignores 25% fire resistance. | *Combustion*: fire stacks Combustion. A foe below (your Magicka ÷ 10) × stacks of Health is consumed. |
| **FROST** | *Numbing Cold*: frost damage makes foes deal 30% less physical damage for 5 s. | *Freeze Necrosis*: for 10 s, frozen foes act slower the lower their Stamina (down to 20% speed). |
| **LIGHTNING** | *Human Battery*: a foe that dies within 10 s of a shock explodes, hitting other enemies for 200% of its max Magicka. | *Overcharge*: 25% of shock damage returns as Magicka. Overflow hits nearby enemies for 200%. |
| **RITUAL** | *Efficient Ritualist I*: spells charge 50% faster. | *Efficient Ritualist II*: spells charge 100% faster. |
| **FIRING** | *Loose Mage Cannon I*: 25% chance to also fire another known Firing spell of the same difficulty. | *Loose Mage Cannon II*: 50% chance. |
| **CHANNELED** | *Intensifying Channeling I*: channeled damage grows up to +50% over 10 s and resets when you stop. | *Intensifying Channeling II*: up to +100%. |
| **AIMED** | *Compressed Arcana Launcher*: your spell projectiles fly 1000% faster. | *Magical Ricochet*: the projectile bounces from the foe hit to the 2 nearest enemies (within 12 m). |
| **SELF** | *Augmented Boots*: +50% movement speed while under a Self spell. | *Metamagical Selfishness*: casting a Self spell also casts another known Self spell that is not active on you. |
| **STATIONARY** | *Proactive Preparations I*: in combat, your last Rune is placed beneath you every 30 s. | *Proactive Preparations II*: every 15 s. |
| **AOE** | *AA OE*: your areas of effect are 25% larger. | *AAA OE*: 50% larger. |
| **CONCENTRATED** | *Effects Roulette I*: every 10 s, a Concentrated spell hit causes frenzy, paralysis, calm or fear for 1 s. | *Effects Roulette II*: every 5 s. |
| **CLOAK** | *Always Cloaked*: your last cloak turns on when combat starts and lasts until it ends. | *Vacuum Cloak*: in combat, every 15 s, pulls enemies within 6 m toward you. |

Perk effects run in the mod's DLL (`UnravelingMagic.dll`). Without Address Library they do not work.

---

## 5. Compatibility

- **Spells:** the mod registers 83 spells from the base game and DLCs. Spells from other mods do not appear in the studies unless there is a patch (Apocalypse and Mysticism are included).
- **Ingredients:** base-game, DLC and Creation Club ingredients are recognized. Ingredients from other mods become Essence of Mystery.
- **Containers:** the books go into 27 boss chests, 36 regular chests and 30 barrels and sacks (base game and DLCs). The ESP does **not** override these containers. When the game starts, the SKSE plugin adds the mod's loot lists to them in memory, on top of the version that won your load order. Items added by other mods (USSEP, Spell Research, Snow Elven Arsenal, merged patches...) are kept, whatever the load order. Nothing is written to your save.
  - The list lives in `Data\SKSE\Plugins\UnravelingMagic\Containers\UnravelingMagic.ini`. Every `.ini` in that folder is read, so other mods or patches can add their own file. Each block names an item (`Plugin.esp|0xFormID`) and the containers it goes into; the format is described at the top of the file.
  - If a container already has the item (for example, a merged patch already added it), it is not added twice.
  - `UnravelingMagic.log` lists, per block, how many containers received the item.
- **Merchants:** paper, ink, the Research Journal and the Alembic are added to the merchant lists by script, during play. This does not conflict with other mods.
- **College room:** the journal and the alembic are placed by script on the player's bed in the Hall of Attainment (the vanilla bed, `Skyrim.esm` `00083180`). Mods that redecorate the room work, as long as that bed is still there.
- **Magic overhauls:** perks act on spell types (projectile, rune, cloak, channeled…), so they work with spells from any mod.

---

## 6. Configuration

File: `SKSE\Plugins\StorageUtilData\UnravelingMagic\Config.json`. In MO2, right-click the mod → *Open in Explorer*. Edit it with Notepad. Changes apply on the next load.

| Key | Default | What it does |
|---|---|---|
| `hotkey` | 37 (K) | Key that opens the menu, as a DirectX scan code (list: https://ck.uesp.net/wiki/Input_Script). 0 turns the key off. A key picked in the MCM takes priority (it is saved per save); *Default* in the MCM goes back to this value. |
| `debugLog` | 1 | Writes the scripts' diagnostic log. 0 turns it off. |
| `lootCrypticBoss` / `lootCrypticChest` | 10 / 2 | Chance (%) of a Cryptic Book in a boss chest / regular chest. |
| `lootBurnedBoss` / `lootBurnedChest` / `lootBurnedBarrel` | 20 / 6 / 2 | Chance (%) of a Burned Book in a boss chest / regular chest / barrel or sack. |
| `extractBase`, `extractSkillMult`, `extractMin`, `extractMax` | 40 / 0.5 / 40 / 90 | ABSTRACTION extraction chance. |
| `xpGoldMult` | 0.5 | Alchemy XP per ingredient = gold value × this number. |
| `knowledgePerTag` | 15 | Knowledge given per extracted essence. |
| `mysteryExchangeCost` | 4 | How many Essence of Mystery make 1 ingredient. |
| `debugKnowledge` | "" | **Testing only.** Forces knowledge levels on every load (e.g. `"FIRE:100,FROST:50"`). Leave it empty for normal play. |

---

## 7. Logs (attach them when you report a problem)

| File | Where |
|---|---|
| `UnravelingMagic.log` | `Documents\My Games\Skyrim Special Edition\SKSE\` (DLL and perks log) |
| `skse64.log` | same folder (menu lines start with `[UnravelingMagic]`) |
| `UnravelingMagic_debug.log` | `Data\SKSE\Plugins\` (in MO2, it lands in the *overwrite* folder). Only with `"debugLog": 1`. |

---

## 8. Troubleshooting

| Symptom | Likely cause |
|---|---|
| Nothing happens when you press K | The game was not started through SKSE, PapyrusUtil is missing, or `UnravelingMagic.esp` is not enabled. On an existing save, wait about 10 s after loading. |
| The menu opens, but perks do nothing and ENCHANTING says the DLL is missing | Address Library is not installed, or it is for another game version. Check `UnravelingMagic.log`. |
| *"You need a research journal to unravel Magic."* | Normal at the start: the journal is on your bed in the Hall of Attainment (College of Winterhold) and sold by court wizards and College teachers (section 3.1). |
| *"You need an alembic to practice the alchemical arts."* | Same places as the journal. With the console, it is the alembic whose code ends in `E11`. |
| The items did not show up on the bed | They appear only once per save, the first time you enter the Hall of Attainment after installing the mod. A mod that removes or replaces the player's bed in that room prevents it; use the merchants or the console. |
| A merchant has no journal or alembic | Its current stock is from before the mod: wait 48 in-game hours for a restock. |
| No books in chests | Check the `containers:` lines in `UnravelingMagic.log`. If the DLL did not load, see the row above. Containers your save has already generated only change when the game restocks them. |

---

## 9. Updating and uninstalling

- **Updating:** install the new version over the old one and keep your save. Your progress is in the SKSE co-save (the `.skse` file next to the save).
- **Uninstalling in the middle of a playthrough is not recommended**, because the scripts stay in the save. If you really need to remove it, back up your save first.

---

## 10. Changes

**0.1.5**
- Ingredients, spells, scrolls and your race are now recognized by their form, not by their English name. Translated games and renaming mods no longer turn known ingredients into "Essence of Mystery".
- Ingredients that exist in more than one plugin (Nightshade, Flame Stalk, Salt Pile) are recognized from every source.
- Existing saves reload the spell list once after the update.

**0.1.4**
- Abstraction list: when an ingredient runs out, the selection moves to the next one (or the previous one, if it was the last) instead of going back to the top.
- An ingredient card no longer shows "UNDEFINED" for an essence; the ingredient lines are rebuilt after each save is loaded.

**0.1.3**
- MCM page (needs SkyUI): change the key that opens the menu.
- The source code moved to GitHub: https://github.com/magnusgabriel13/UnravelingMagic

**0.1.2**
- Fixed the container list from 0.1.1: the books did not reach any chest.
- The mod is now under the GNU GPL 3.0 (`LICENSE.txt`).

**0.1.1**
- The plugin no longer overrides chests, barrels and sacks. The books are added by the SKSE plugin when the game starts, so loot from other mods (USSEP, Spell Research, Snow Elven Arsenal...) is kept and load order does not matter.

---

## 11. Known issues (0.1.5)

- Outside the College and the merchants, the Research Journal and the Alembic do not appear in loot.
- The menu only opens with the hotkey.
- *Magical Ricochet* with stream spells (Flames, Frostbite): the ricochet visual still has small glitches.
- Several perks have had little combat testing. Please report problems with the logs.
- SE 1.5.97 is untested. VR is not supported.
- Debug logs are on by default, on purpose, to help testing this version.

---

## What's in the archive

```
UnravelingMagic.esp, Interface/, Scripts/, SKSE/   the mod (goes into Data; SKSE/Plugins/UnravelingMagic/Containers/ holds the loot list)
Optional/Apocalypse Patch/                        optional patch (its contents go into Data)
Optional/Mysticism Patch/                         optional patch (its contents go into Data)
fomod/                                            installer for MO2 and Vortex
README.md                                         this guide
LICENSE.txt                                       GNU GPL 3.0
```

## License

Unraveling Magic is free software under the **GNU General Public License 3.0** (`LICENSE.txt`). The complete source code (Papyrus scripts, the ActionScript menu, the C++ SKSE plugin and the build tools) is on GitHub, under the same license: https://github.com/magnusgabriel13/UnravelingMagic

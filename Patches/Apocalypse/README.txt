Unraveling Magic - Apocalypse Patch
===================================

Requires: Unraveling Magic + Apocalypse - Magic of Skyrim (SE).
Load after Unraveling Magic. No plugin (.esp) needed.

Adds 147 Apocalypse spells to Unraveling Magic's spell registry, with their tags and the
PLANE tag APOCALYPTIC (plus the EFFECT tag AUTOCAST on Ocato's Recital, Medora's Memory,
Silmane's Spell Sentinel and Hethoth's Grimoire).

Files:
  SKSE/Plugins/StorageUtilData/UnravelingMagic/Patches/Apocalypse.json  - data read by the base mod
  Source/apocalypse_tags.txt                                           - editable tag table

Rebuild the JSON after editing the table (FormIDs are read from the Apocalypse ESP):
  Tools\patch\build_patch.ps1 (in the base mod) -Tags Source\apocalypse_tags.txt
    -Esp "<Apocalypse - Magic of Skyrim.esp>" -Plane APOCALYPTIC -Title "Apocalypse - Magic of Skyrim"
    -Out SKSE\Plugins\StorageUtilData\UnravelingMagic\Patches\Apocalypse.json

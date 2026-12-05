Unraveling Magic - Mysticism Patch
==================================

Requires: Unraveling Magic + Mysticism - A Magic Overhaul (MysticismMagic.esp).
Load after Unraveling Magic. No plugin (.esp) needed.

Adds 129 spells that are new in Mysticism to Unraveling Magic's spell registry, with their tags
and the PLANE tag MYSTIC. Vanilla spells rebalanced by Mysticism keep their vanilla tags.
Some of these spells are cut content restored by Mysticism and live in Skyrim.esm/Dragonborn.esm;
the JSON names that owner plugin in a 6th column.

Files:
  SKSE/Plugins/StorageUtilData/UnravelingMagic/Patches/Mysticism.json  - data read by the base mod
  Source/mysticism_tags.txt                                           - editable tag table

Rebuild the JSON after editing the table (FormIDs are read from the Mysticism ESP):
  Tools\patch\build_patch.ps1 (in the base mod) -Tags Source\mysticism_tags.txt
    -Esp "<MysticismMagic.esp>" -Plane MYSTIC -Title "Mysticism - A Magic Overhaul"
    -Out SKSE\Plugins\StorageUtilData\UnravelingMagic\Patches\Mysticism.json

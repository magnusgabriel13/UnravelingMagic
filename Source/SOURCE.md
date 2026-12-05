# Unraveling Magic - source code

Copyright (C) 2026 the Unraveling Magic authors

This program is free software: you can redistribute it and/or modify it under the terms of the
GNU General Public License as published by the Free Software Foundation, either version 3 of the
License, or (at your option) any later version.

This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without
even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU
General Public License for more details. The full text is in `LICENSE.txt` at the root of this repository and of the mod archive,
or at <https://www.gnu.org/licenses/gpl-3.0.html>.

This license covers the source code in this repository and the files built from it
(`Scripts/*.pex`, `Interface/unravelingmagic.swf`, `SKSE/Plugins/UnravelingMagic.dll`,
`UnravelingMagic.esp`), plus the JSON and INI data in `SKSE/Plugins`.

## What is where

| Folder | Builds | With |
|---|---|---|
| `Scripts/` | `Scripts/*.pex` (Papyrus) | Creation Kit Papyrus Compiler. Imports: vanilla script sources (`Data/Scripts.zip` from the Creation Kit), SKSE64 and PapyrusUtil SE script sources, and SkyUI SDK sources for `UM_MCM`. |
| `Interface/` | `Interface/unravelingmagic.swf` (ActionScript 2 menu) | MTASC, via `../Tools/swf/buildswf.ps1` |
| `Plugin/` | `SKSE/Plugins/UnravelingMagic.dll` (C++23 SKSE plugin) | Visual Studio 2022, CMake, vcpkg and CommonLibSSE-NG, via `Plugin/build.ps1` |
| `../Tools/xEdit/` | `UnravelingMagic.esp` | SSEEdit (`UM_BuildPlugin.pas`, run on the official masters) |
| `../Tools/patch/` | the Apocalypse and Mysticism patch JSON | PowerShell |
| `../Tools/release/` | the release archive and its FOMOD installer | PowerShell |

## Building the SKSE plugin

```powershell
powershell -ExecutionPolicy Bypass -File Plugin\build.ps1 -Vcpkg <vcpkg folder> -CommonLib <CommonLibSSE-NG folder>
```

CommonLibSSE-NG: <https://github.com/alandtse/CommonLibVR> (branch `ng`). The other libraries come from vcpkg
(`Plugin/vcpkg.json`).

## Third-party code

| Library | License | Used in |
|---|---|---|
| CommonLibSSE-NG | GPL-3.0 | the SKSE plugin (statically linked) |
| spdlog, fmt | MIT | the SKSE plugin (logging) |
| xbyak | BSD-3-Clause | the SKSE plugin (code hooks) |
| DirectXMath, DirectXTK | MIT | the SKSE plugin |
| rapidcsv | BSD-3-Clause | the SKSE plugin |

SKSE64, PapyrusUtil SE and Address Library are required at runtime but are not included; they keep their own licenses.
Skyrim, its plugins and its assets belong to Bethesda Softworks and are not covered by this license.

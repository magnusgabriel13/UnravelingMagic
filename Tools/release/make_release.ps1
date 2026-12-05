# Monta o zip do release do Unraveling Magic para o usuario final (MO2, Vortex ou instalacao manual).
# Uso: powershell -ExecutionPolicy Bypass -File Tools\release\make_release.ps1 [-Version 0.1.0] [-ModDir <pasta do mod no MO2>] [-OutDir <saida>] [-KeepStage]
#
# Estrutura do zip:
#   UnravelingMagic.esp, Interface\, Scripts\, SKSE\   o mod, ja no formato da pasta Data
#   Optional\Apocalypse Patch\, Optional\Mysticism Patch\   patches (o conteudo vai para Data)
#   fomod\                                            instalador do MO2/Vortex (mod + patches opcionais)
#   README.md                                         guia do usuario (Docs\README.md)
#   LICENSE.txt                                       GPL-3.0
#   (codigo-fonte: repositorio do GitHub)
# Sem o instalador, a raiz do zip continua sendo um mod valido para o MO2/Vortex.
#
# Os arquivos do jogo (ESP, SWF, DLL, .pex, JSON) vem da pasta do mod no MO2 (a versao testada);
# o Config.json vem desta pasta de trabalho (sem valores de teste).
param(
    [string]$Version = "",
    [string]$ModDir = "C:\Mundus\mods\Unraveling Magic",
    [string]$OutDir = "",
    [switch]$KeepStage
)
$ErrorActionPreference = 'Stop'
$ws = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
if (-not $OutDir) { $OutDir = Join-Path $ws "Release" }
if (-not $Version) {
    $Version = "0.1.0"
    $meta = Join-Path $ModDir "meta.ini"
    if (Test-Path $meta) {
        $m = Select-String -Path $meta -Pattern '^version=(.+)$' | Select-Object -First 1
        if ($m) { $Version = $m.Matches[0].Groups[1].Value.Trim() }
    }
}
$name = "UnravelingMagic-v$Version"
# montagem numa pasta curta: caminhos longos passam do limite de 260 caracteres do Windows
$stage = Join-Path (Join-Path $env:TEMP "um_release") $name
$zip = Join-Path $OutDir "$name.zip"
$dataRel = "SKSE\Plugins\StorageUtilData\UnravelingMagic"

function Copy-Into([string]$src, [string]$dstDir) {
    if (-not (Test-Path -LiteralPath $src)) { throw "arquivo nao encontrado: $src" }
    New-Item -ItemType Directory -Force $dstDir | Out-Null
    Copy-Item -LiteralPath $src -Destination $dstDir -Force
}
function Get-Md5([string]$p) { (Get-FileHash -LiteralPath $p -Algorithm MD5).Hash }

New-Item -ItemType Directory -Force $OutDir | Out-Null
if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
if (Test-Path $zip) { Remove-Item -Force $zip }
$warn = @()

# ---------------- o mod (raiz do zip = pasta Data)
Copy-Into (Join-Path $ModDir "UnravelingMagic.esp") $stage
Copy-Into (Join-Path $ModDir "Interface\unravelingmagic.swf") (Join-Path $stage "Interface")
Copy-Into (Join-Path $ModDir "SKSE\Plugins\UnravelingMagic.dll") (Join-Path $stage "SKSE\Plugins")
# lista de containers que a DLL le ao carregar o jogo (vem daqui: e a fonte)
$contRel = "SKSE\Plugins\UnravelingMagic\Containers"
foreach ($f in Get-ChildItem -LiteralPath (Join-Path $ws $contRel) -Filter *.ini) {
    Copy-Into $f.FullName (Join-Path $stage $contRel)
    # cada linha item/container precisa ser Plugin|0xFormID (ou um EditorID, sem espacos)
    $n = 0
    foreach ($line in [IO.File]::ReadAllLines($f.FullName)) {
        $n++
        $v = ($line -replace '[;#].*$', '').Trim()
        if ($v -match '^(item|container|containers)\s*=\s*(.*)$') {
            foreach ($id in ($Matches[2] -split ',')) {
                $id = $id.Trim()
                if ($id -notmatch '^[^|\s]+\.(esm|esp|esl)\|0x[0-9A-Fa-f]{1,8}$' -and $id -notmatch '^[A-Za-z0-9_]+$') {
                    throw "$($f.Name) linha ${n}: id invalido '$id'"
                }
            }
        }
    }
}
# um .pex por script das fontes (um .pex que sobrou na pasta do mod sem fonte fica de fora, com aviso)
$psc = Get-ChildItem -LiteralPath (Join-Path $ws "Source\Scripts") -Filter *.psc
foreach ($f in $psc) {
    Copy-Into (Join-Path $ModDir "Scripts\$($f.BaseName).pex") (Join-Path $stage "Scripts")
}
foreach ($f in Get-ChildItem -LiteralPath (Join-Path $ModDir "Scripts") -Filter *.pex) {
    if (-not ($psc | Where-Object { $_.BaseName -eq $f.BaseName })) { $warn += "pex sem fonte na pasta do mod (fora do zip): $($f.Name)" }
}
foreach ($f in Get-ChildItem -LiteralPath (Join-Path $ModDir $dataRel) -Filter *.json) {
    Copy-Into $f.FullName (Join-Path $stage $dataRel)
}
Copy-Into (Join-Path $ws "$dataRel\Config.json") (Join-Path $stage $dataRel)
$cfg = Get-Content -Raw -LiteralPath (Join-Path $stage "$dataRel\Config.json")
if ($cfg -notmatch '"debugKnowledge"\s*:\s*""') { throw "Config.json do release tem debugKnowledge preenchido" }

# o que esta na pasta do mod deve ser o ultimo build daqui
$check = @("SKSE\Plugins\UnravelingMagic.dll", "Interface\unravelingmagic.swf", "SKSE\Plugins\UnravelingMagic\Containers\UnravelingMagic.ini") + ($psc | ForEach-Object { "Scripts\$($_.BaseName).pex" })
foreach ($p in $check) {
    $a = Join-Path $ModDir $p; $b = Join-Path $ws $p
    if ((Test-Path $b) -and ((Get-Md5 $a) -ne (Get-Md5 $b))) { $warn += "difere da pasta de trabalho: $p" }
}

# o ESP nao pode voltar a ter overrides de containers (a DLL distribui o loot)
$espBytes = [IO.File]::ReadAllBytes((Join-Path $stage "UnravelingMagic.esp"))
$espTxt = [Text.Encoding]::ASCII.GetString($espBytes)
if ($espTxt.Contains("GRUP") -and [regex]::IsMatch($espTxt, "GRUP.{4}CONT", [Text.RegularExpressions.RegexOptions]::Singleline)) { throw "o ESP tem um grupo CONT (overrides de containers); remova antes do release" }

# ---------------- patches opcionais
foreach ($n in @("Apocalypse", "Mysticism")) {
    Copy-Into (Join-Path $ws "Patches\$n\$n.json") (Join-Path $stage "Optional\$n Patch\$dataRel\Patches")
}

# ---------------- instalador e guia
New-Item -ItemType Directory -Force (Join-Path $stage "fomod") | Out-Null
Copy-Item -Path (Join-Path $PSScriptRoot "fomod\*") -Destination (Join-Path $stage "fomod") -Force
$info = Join-Path $stage "fomod\info.xml"
$xml = [IO.File]::ReadAllText($info)
$xml = $xml -replace '<Version>[^<]*</Version>', "<Version>$Version</Version>"
[IO.File]::WriteAllText($info, $xml, (New-Object Text.UTF8Encoding $false))
Copy-Into (Join-Path $ws "Docs\README.md") $stage

# ---------------- licenca (GPL-3.0). O codigo-fonte fica no repositorio do GitHub, nao no zip.
Copy-Into (Join-Path $ws "LICENSE.txt") $stage

# o instalador so pode citar caminhos que existem no zip
[xml]$mc = [IO.File]::ReadAllText((Join-Path $stage "fomod\ModuleConfig.xml"))
foreach ($node in $mc.SelectNodes("//file[@source] | //folder[@source]")) {
    if (-not (Test-Path -LiteralPath (Join-Path $stage $node.source))) { throw "o ModuleConfig.xml cita um caminho que nao existe: $($node.source)" }
}
[xml]$null = [IO.File]::ReadAllText($info)

# caminhos com o nome do usuario do Windows (avisa; nao altera)
$user = $env:USERNAME
if ($user) {
    foreach ($f in Get-ChildItem -LiteralPath $stage -Recurse -File) {
        $txt = [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($f.FullName))
        if ($txt.IndexOf("\Users\$user", [StringComparison]::OrdinalIgnoreCase) -ge 0 -or $txt.IndexOf("/Users/$user", [StringComparison]::OrdinalIgnoreCase) -ge 0) {
            $warn += "contem o caminho do seu usuario: $($f.FullName.Substring($stage.Length + 1))"
        }
    }
}

# ---------------- zip, entrada por entrada: o ZipFile.CreateFromDirectory do PowerShell 5.1
# grava '\' nos caminhos, e o MO2/Vortex esperam '/'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$fs = [IO.File]::Open($zip, [IO.FileMode]::Create)
try {
    $arc = New-Object IO.Compression.ZipArchive($fs, [IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($f in Get-ChildItem -LiteralPath $stage -Recurse -File) {
            $rel = $f.FullName.Substring($stage.Length + 1).Replace('\', '/')
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($arc, $f.FullName, $rel, [IO.Compression.CompressionLevel]::Optimal)
        }
    } finally { $arc.Dispose() }
} finally { $fs.Dispose() }

$z = [IO.Compression.ZipFile]::OpenRead($zip)
try { $entries = @($z.Entries | ForEach-Object { $_.FullName }) } finally { $z.Dispose() }
if ($entries | Where-Object { $_ -match '\\' }) { throw "zip com '\' nos caminhos" }
foreach ($must in @("UnravelingMagic.esp", "Interface/unravelingmagic.swf", "SKSE/Plugins/UnravelingMagic.dll", "SKSE/Plugins/UnravelingMagic/Containers/UnravelingMagic.ini", "fomod/ModuleConfig.xml", "fomod/info.xml", "README.md", "LICENSE.txt")) {
    if ($entries -notcontains $must) { throw "faltou no zip: $must" }
}
if ($KeepStage) { "Montagem mantida em: $stage" } else { Remove-Item -Recurse -Force $stage }

""
"Conteudo do zip:"
$entries | ForEach-Object { "  $_" }
foreach ($w in $warn) { "AVISO: $w" }
"OK -> $zip ($([math]::Round((Get-Item $zip).Length / 1KB)) KB, $($entries.Count) arquivos)"

# Gera o JSON de um patch de compatibilidade (magias de outro mod) para o Unraveling Magic.
# Uso: build_patch.ps1 -Tags apocalypse_tags.txt -Esp "...\Apocalypse - Magic of Skyrim.esp" -Plane APOCALYPTIC -Title "Apocalypse - Magic of Skyrim" -Out Apocalypse.json -BaseSpells Spells.json
param(
  [Parameter(Mandatory)] [string]$Tags,
  [Parameter(Mandatory)] [string]$Esp,
  [Parameter(Mandatory)] [string]$Plane,
  [Parameter(Mandatory)] [string]$Title,
  [Parameter(Mandatory)] [string]$Out
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$tmp = [IO.Path]::GetTempFileName()
& "$here\esp_spells.ps1" -Path $Esp -Out $tmp | Out-Null
# nome -> FormID local + plugin dono (magias restauradas do Skyrim.esm/DLC têm FormID do master)
$byName = @{}; $masters = @()
foreach ($l in Get-Content $tmp -Encoding UTF8) {
  if ($l -like 'MASTERS: *') { $masters = $l.Substring(9) -split ', '; continue }
  $p = $l -split '\|'
  if ($p.Count -lt 8 -or $p[7] -eq 'tome=') { continue }
  $k = $p[1].ToLower()
  $own = $p[2] -eq 'own=True'
  if ($byName.ContainsKey($k) -and $byName[$k].own) { continue }
  $idx = [Convert]::ToInt32($p[0].Substring(0, 2), 16)
  $byName[$k] = @{ fid = $p[0].Substring(2); own = $own; plugin = $(if ($own) { '' } else { $masters[$idx] }) }
}
Remove-Item $tmp
$abbr = @{ 'A'='AIMED'; 'S'='SELF'; 'ST'='STATIONARY'; 'F'='FIRING'; 'CH'='CHANNELED'; 'R'='RITUAL'; 'C'='CONCENTRATED' }
function Expand($v) { if ($v -eq '-' -or $v -eq '') { return '' }; (($v -split ',') | ForEach-Object { $t = $_.Trim(); if ($abbr.ContainsKey($t)) { $abbr[$t] } else { $t } }) -join ',' }

$lines = @(); $seen = @{}; $err = @()
foreach ($l in Get-Content $Tags -Encoding UTF8) {
  if ($l -match '^\s*#' -or $l.Trim() -eq '') { continue }
  $p = $l -split '\|'
  if ($p.Count -ne 8) { $err += "colunas: $l"; continue }
  $name = $p[0].Trim()
  $hit = $byName[$name.ToLower()]
  if (-not $hit) { $err += "sem tomo no ESP: $name"; continue }
  $fid = $hit.fid
  $groups = @("PLANE:$Plane")
  $names = @('ELEMENT', 'TARGET', 'CAST', 'AREA', 'EFFECT')
  for ($i = 0; $i -lt 5; $i++) { $v = Expand $p[3 + $i]; if ($v) { $groups += "$($names[$i]):$v" } }
  $all = @($p[1].Trim(), $p[2].Trim()) + (($groups | ForEach-Object { ($_ -split ':')[1] -split ',' }) | Sort-Object)
  $key = $all -join ','
  if ($seen.ContainsKey($key)) { $err += "tags repetidas: $name = $($seen[$key])" } else { $seen[$key] = $name }
  $lines += "$name|$($p[1].Trim())|$($p[2].Trim())|$($groups -join ';')|$([Convert]::ToInt32($fid, 16))$(if ($hit.plugin) { '|' + $hit.plugin })"   # FormID local em decimal; 6a coluna = plugin, se não for o do patch
}
if ($err.Count) { $err | ForEach-Object { Write-Host "ERRO: $_" }; exit 1 }
$pluginName = Split-Path -Leaf $Esp
$obj = [ordered]@{
  string = [ordered]@{ plugin = $pluginName; title = $Title; plane = $Plane }
  stringList = [ordered]@{ spells = $lines }
}
$json = $obj | ConvertTo-Json -Depth 5
[IO.File]::WriteAllText($Out, $json, (New-Object Text.UTF8Encoding($false)))
"ok: $($lines.Count) magias -> $Out"

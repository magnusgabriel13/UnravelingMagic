# MTASC (compilador ActionScript 2) em -Mtasc (padrao: %USERPROFILE%\Desktop\mtasc)
param([string]$SrcDir, [string]$OutSwf, [string]$Mtasc = "$env:USERPROFILE\Desktop\mtasc")
$m = $Mtasc
$tmp = [IO.Path]::Combine([IO.Path]::GetDirectoryName($OutSwf), 'mtasc_raw.swf')
Remove-Item $tmp -ErrorAction SilentlyContinue
Push-Location $SrcDir
& "$m\mtasc.exe" -cp "$m\std" -cp "$m\std8" -cp $SrcDir -version 8 -swf $tmp -header 1280:720:30:000000 -main UMMenu.as
$code = $LASTEXITCODE
Pop-Location
"mtasc exit: $code"
if ($code -ne 0 -or -not (Test-Path $tmp)) { exit 1 }

# ---- pós-processamento: descomprime e insere ImportAssets2 (gfxfontlib.swf) com as fontes do jogo
$b = [IO.File]::ReadAllBytes($tmp)
$sig = [Text.Encoding]::ASCII.GetString($b, 0, 3)
$ver = $b[3]
if ($sig -eq 'CWS') {
    $ms = New-Object IO.MemoryStream -ArgumentList @(,$b)
    $ms.Position = 10   # 8 de cabeçalho + 2 do zlib
    $ds = New-Object IO.Compression.DeflateStream -ArgumentList $ms, ([IO.Compression.CompressionMode]::Decompress)
    $o = New-Object IO.MemoryStream
    $ds.CopyTo($o)
    $body = $o.ToArray()
} else {
    $body = New-Object byte[] ($b.Length - 8)
    [Array]::Copy($b, 8, $body, 0, $body.Length)
}
# body = RECT + framerate(2) + framecount(2) + tags
$nbits = $body[0] -shr 3
$rectBytes = [Math]::Ceiling((5 + 4 * $nbits) / 8)
$tagStart = $rectBytes + 4

function Read-TagHeader([byte[]]$d, [int]$p) {
    $h = [BitConverter]::ToUInt16($d, $p)
    $code = $h -shr 6; $len = $h -band 0x3F; $hl = 2
    if ($len -eq 0x3F) { $len = [BitConverter]::ToInt32($d, $p + 2); $hl = 6 }
    return @($code, $len, $hl)
}
# insere depois de FileAttributes(69)/SetBackgroundColor(9)/Metadata(77), antes do resto
$p = $tagStart
while ($true) {
    $t = Read-TagHeader $body $p
    if ($t[0] -in 69, 9, 77) { $p += $t[2] + $t[1] } else { break }
}
$fonts = @('$EverywhereMediumFont')
$payload = New-Object System.Collections.Generic.List[byte]
$payload.AddRange([Text.Encoding]::ASCII.GetBytes('../gfxfontlib.swf')); $payload.Add(0)
$payload.Add(1); $payload.Add(0)                      # reservado
$payload.AddRange([BitConverter]::GetBytes([uint16]$fonts.Count))
$id = 60001
foreach ($f in $fonts) {
    $payload.AddRange([BitConverter]::GetBytes([uint16]$id)); $id++
    $payload.AddRange([Text.Encoding]::ASCII.GetBytes($f)); $payload.Add(0)
}
function New-Tag([int]$code, [byte[]]$data) {
    $t = New-Object System.Collections.Generic.List[byte]
    $t.AddRange([BitConverter]::GetBytes([uint16](($code -shl 6) -bor 0x3F)))
    $t.AddRange([BitConverter]::GetBytes([int32]$data.Length))
    $t.AddRange($data)
    return ,$t.ToArray()
}
function New-Rect([int]$xmin, [int]$xmax, [int]$ymin, [int]$ymax) {
    $nb = 16
    $bits = New-Object System.Collections.Generic.List[int]
    for ($i = 4; $i -ge 0; $i--) { $bits.Add(($nb -shr $i) -band 1) }
    foreach ($v in $xmin, $xmax, $ymin, $ymax) { for ($i = $nb - 1; $i -ge 0; $i--) { $bits.Add(($v -shr $i) -band 1) } }
    while ($bits.Count % 8 -ne 0) { $bits.Add(0) }
    $out = New-Object byte[] ($bits.Count / 8)
    for ($i = 0; $i -lt $bits.Count; $i++) { if ($bits[$i]) { $out[[int][Math]::Floor($i / 8)] = $out[[int][Math]::Floor($i / 8)] -bor (1 -shl (7 - ($i % 8))) } }
    return ,$out
}
function Add-Str([System.Collections.Generic.List[byte]]$l, [string]$s) { $l.AddRange([Text.Encoding]::ASCII.GetBytes($s)); $l.Add(0) }

$tag = New-Object System.Collections.Generic.List[byte]
$tag.AddRange((New-Tag 71 $payload.ToArray()))

# ---- campos de texto "modelo" (um por fonte), como os menus feitos no Flash:
# DefineEditText ligado à fonte importada + DefineSprite com o campo "tf" + ExportAssets "UMText_<n>"
$exports = New-Object System.Collections.Generic.List[byte]
$exports.AddRange([BitConverter]::GetBytes([uint16]$fonts.Count))
for ($i = 0; $i -lt $fonts.Count; $i++) {
    $fontId = 60001 + $i; $textId = 60011 + $i; $spriteId = 60021 + $i
    $et = New-Object System.Collections.Generic.List[byte]
    $et.AddRange([BitConverter]::GetBytes([uint16]$textId))
    $et.AddRange((New-Rect 0 4000 0 600))
    $et.Add(0x8D)   # HasText | ReadOnly | HasTextColor | HasFont
    $et.Add(0x33)   # HasLayout | NoSelect | HTML | UseOutlines
    $et.AddRange([BitConverter]::GetBytes([uint16]$fontId))
    $et.AddRange([BitConverter]::GetBytes([uint16]320))       # 16px
    $et.Add(0xE9); $et.Add(0xE4); $et.Add(0xD6); $et.Add(0xFF)  # cor
    $et.Add(0)                                                  # align left
    $et.AddRange([BitConverter]::GetBytes([uint16]0)); $et.AddRange([BitConverter]::GetBytes([uint16]0))
    $et.AddRange([BitConverter]::GetBytes([uint16]0)); $et.AddRange([BitConverter]::GetBytes([int16]40))
    Add-Str $et ''      # variável
    Add-Str $et ''      # texto inicial
    $tag.AddRange((New-Tag 37 $et.ToArray()))

    $sp = New-Object System.Collections.Generic.List[byte]
    $sp.AddRange([BitConverter]::GetBytes([uint16]$spriteId))
    $sp.AddRange([BitConverter]::GetBytes([uint16]1))
    $po = New-Object System.Collections.Generic.List[byte]
    $po.Add(0x26)                                               # HasName | HasMatrix | HasCharacter
    $po.AddRange([BitConverter]::GetBytes([uint16]1))           # depth
    $po.AddRange([BitConverter]::GetBytes([uint16]$textId))
    $po.Add(0x00)                                               # matriz identidade
    Add-Str $po 'tf'
    $sp.AddRange((New-Tag 26 $po.ToArray()))
    $sp.Add(0x40); $sp.Add(0x00)                                # ShowFrame
    $sp.Add(0x00); $sp.Add(0x00)                                # End
    $tag.AddRange((New-Tag 39 $sp.ToArray()))

    $exports.AddRange([BitConverter]::GetBytes([uint16]$spriteId))
    Add-Str $exports ("UMText_" + $i)
}
$tag.AddRange((New-Tag 56 $exports.ToArray()))

$newBody = New-Object System.Collections.Generic.List[byte]
$newBody.AddRange([byte[]]$body[0..($p - 1)])
$newBody.AddRange($tag)
$newBody.AddRange([byte[]]$body[$p..($body.Length - 1)])

$out = New-Object System.Collections.Generic.List[byte]
$out.AddRange([Text.Encoding]::ASCII.GetBytes('FWS')); $out.Add($ver)
$out.AddRange([BitConverter]::GetBytes([uint32]($newBody.Count + 8)))
$out.AddRange($newBody)
[IO.File]::WriteAllBytes($OutSwf, $out.ToArray())
Remove-Item $tmp
"swf: $OutSwf ($($out.Count) bytes, v$ver, ImportAssets2 com $($fonts.Count) fontes)"

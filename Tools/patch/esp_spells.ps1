param([string]$Path, [string]$Out)
$ErrorActionPreference = 'Stop'
$b = [IO.File]::ReadAllBytes($Path)
$enc = [Text.Encoding]::UTF8
function U32($a, $o) { [BitConverter]::ToUInt32($a, $o) }
function U16($a, $o) { [BitConverter]::ToUInt16($a, $o) }
function Inflate([byte[]]$a, [int]$o, [int]$len) {
  $ms = New-Object IO.MemoryStream($a, ($o + 6), ($len - 6))
  $ds = New-Object IO.Compression.DeflateStream($ms, [IO.Compression.CompressionMode]::Decompress)
  $out = New-Object IO.MemoryStream
  $ds.CopyTo($out); $ds.Close()
  return ,$out.ToArray()
}
function Subs([byte[]]$d) {
  $r = @(); $p = 0; $big = 0
  while ($p + 6 -le $d.Length) {
    $t = $enc.GetString($d, $p, 4); $s = U16 $d ($p + 4)
    if ($t -eq 'XXXX') { $big = U32 $d ($p + 6); $p += 10; continue }
    if ($big) { $s = $big; $big = 0 }
    $r += ,@($t, ($p + 6), $s)
    $p += 6 + $s
  }
  return ,$r
}
function Str([byte[]]$d, $o, $s) { $n = $s; if ($n -gt 0 -and $d[$o + $n - 1] -eq 0) { $n-- }; $enc.GetString($d, $o, $n) }

$spells = @{}; $books = @(); $scrolls = @()
$masters = @()
$p = 0
while ($p -lt $b.Length) {
  $t = $enc.GetString($b, $p, 4); $sz = U32 $b ($p + 4)
  if ($t -eq 'GRUP') { $p += 24; continue }
  $flags = U32 $b ($p + 8); $fid = U32 $b ($p + 12)
  $o = $p + 24
  if ($t -eq 'TES4') {
    $d = New-Object byte[] $sz; [Array]::Copy($b, $o, $d, 0, $sz)
    foreach ($s in (Subs $d)) { if ($s[0] -eq 'MAST') { $masters += (Str $d $s[1] $s[2]) } }
  }
  if ($t -eq 'SPEL' -or $t -eq 'BOOK' -or $t -eq 'SCRL') {
    if ($flags -band 0x40000) { $d = Inflate $b $o $sz } else { $d = New-Object byte[] $sz; [Array]::Copy($b, $o, $d, 0, $sz) }
    $edid = ''; $full = ''; $data = $null; $spit = $null
    foreach ($s in (Subs $d)) {
      switch ($s[0]) {
        'EDID' { $edid = Str $d $s[1] $s[2] }
        'FULL' { $full = Str $d $s[1] $s[2] }
        'DATA' { $data = @($s[1], $s[2]) }
        'SPIT' { $spit = @($s[1], $s[2]) }
      }
    }
    $own = (($fid -shr 24) -eq $masters.Count)
    if ($t -eq 'SPEL' -and $spit) {
      $type = U32 $d ($spit[1] + 8); $castType = U32 $d ($spit[1] + 16); $delv = U32 $d ($spit[1] + 20)
      $spells['{0:X8}' -f $fid] = [pscustomobject]@{ fid = ('{0:X8}' -f $fid); own = $own; edid = $edid; name = $full; type = $type; cast = $castType; delivery = $delv; tome = '' }
    }
    if ($t -eq 'BOOK' -and $data) {
      $bf = $d[$data[0]]
      if ($bf -band 0x04) { $books += [pscustomobject]@{ book = $full; spell = ('{0:X8}' -f (U32 $d ($data[0] + 4))) } }
    }
    if ($t -eq 'SCRL') { $scrolls += [pscustomobject]@{ fid = ('{0:X8}' -f $fid); name = $full } }
  }
  $p += 24 + $sz
}
foreach ($bk in $books) { if ($spells.ContainsKey($bk.spell)) { $spells[$bk.spell].tome = $bk.book } }
$lines = @("MASTERS: " + ($masters -join ', '))
$lines += $spells.Values | Sort-Object name | ForEach-Object { "{0}|{1}|own={2}|type={3}|cast={4}|del={5}|{6}|tome={7}" -f $_.fid, $_.name, $_.own, $_.type, $_.cast, $_.delivery, $_.edid, $_.tome }
$lines += "--- SCROLLS"
$lines += $scrolls | Sort-Object name | ForEach-Object { "{0}|{1}" -f $_.fid, $_.name }
[IO.File]::WriteAllLines($Out, $lines)
"spells=$($spells.Count) tomes=$($books.Count) scrolls=$($scrolls.Count)"

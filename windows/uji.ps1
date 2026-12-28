# Bangun versi uji lalu jalanin semua tes lawan SIX dan Edunex tiruan di laptop ini. Pakai: windows\uji.ps1 [folder hasil]
# Tes "tampil" mindahin kursor dan nampilin desktop: jangan pegang mouse dulu.
param([string]$H = (Join-Path $env:TEMP 'uji-widget'), [string]$Skala)
$ErrorActionPreference = 'Stop'; Set-Location $PSScriptRoot
Remove-Item $H -Recurse -Force -ErrorAction SilentlyContinue; New-Item $H -ItemType Directory | Out-Null
dotnet build -c Release -p:Uji=1 -p:BaseIntermediateOutputPath=obj-uji\ -o "$H\app"; if ($LASTEXITCODE) { exit 1 }
$env:PYTHONUTF8 = 1; $env:PYTHONDONTWRITEBYTECODE = 1
$U = Resolve-Path ..\uji; $srv = @()
function Tiruan($nama, $a) {
  $script:srv += Start-Process python -ArgumentList $a -RedirectStandardOutput "$H\$nama.port" -RedirectStandardError "$H\$nama.err" -PassThru -NoNewWindow
  for ($i = 0; $i -lt 100 -and -not (Get-Content "$H\$nama.port" -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 100 }
  'http://localhost:' + (Get-Content "$H\$nama.port")
}
function Mulai($nama, $env2) {
  New-Item "$H\$nama", "$H\$nama-data" -ItemType Directory | Out-Null
  $env2 += @{ UJI = $nama; UJI_OUT = "$H\$nama"; UJI_FOLDER = "$H\$nama-data"; FX = "$U\rekaman"; UJI_JS = "$U" }
  $env2.GetEnumerator() | ForEach-Object { Set-Item "env:$($_.Key)" $_.Value }
  $p = Start-Process "$H\app\WidgetKuliah.exe" -PassThru; $null = $p.Handle
  $env2.Keys | ForEach-Object { Remove-Item "env:$_" }; $p
}
function Selesai($nama, $p) {
  if (-not $p.WaitForExit(150000)) {
    "GAGAL macet" | Add-Content "$H\$nama\log.txt"
    & "$PSScriptRoot\keadaan.ps1" "$H\$nama\macet.png" $p.Id | Out-String | Tee-Object "$H\$nama\macet.txt" | Write-Host
    $p.Kill()
  }
  if (Test-Path "$H\$nama\meledak.txt") { Write-Host "GAGAL meledak:"; Get-Content "$H\$nama\meledak.txt" | Write-Host }
  Write-Host "`n== $nama (keluar $($p.ExitCode))"; Get-Content "$H\$nama\log.txt" -Encoding UTF8 -ErrorAction SilentlyContinue | Write-Host
  $p.ExitCode -eq 0
}
& "$PSScriptRoot\keadaan.ps1" "$H\sebelum.png" 0 | Write-Host
try {
  $six = Tiruan six @("`"$U\sixpalsu.py`"", "`"$U\rekaman`""); $edu = Tiruan edu @("`"$U\edupalsu.py`""); $h1 = Tiruan hadir1 @("`"$U\sixpalsu.py`"", "`"$U\rekaman`""); $h2 = Tiruan hadir2 @("`"$U\sixpalsu.py`"", "`"$U\rekaman`""); $kum = Tiruan kumpul @("`"$U\edupalsu.py`"")
  $h3 = Tiruan hadir3 @("`"$U\sixpalsu.py`"", "`"$U\rekaman`""); $h4 = Tiruan hadir4 @("`"$U\sixpalsu.py`"", "`"$U\rekaman`""); $kum2 = Tiruan kumpul2 @("`"$U\edupalsu.py`""); $ks = Tiruan kacau-six @("`"$U\sixpalsu.py`"", "`"$U\rekaman`""); $vs = Tiruan versi @("`"$U\rilispalsu.py`""); $ke = Tiruan kacau-edu @("`"$U\edupalsu.py`"")
  $ok = Selesai tampil (Mulai tampil @{ UJI_DPI = $Skala })   # megang kursor, jadi sendirian
  if (-not $Skala) {
  $a = Mulai six @{ UJI_SIX = $six }; $b = Mulai edu @{ UJI_EDU = $edu }; $c = Mulai hadir1 @{ UJI_SIX = $h1 }; $d = Mulai hadir2 @{ UJI_SIX = $h2 }; $e = Mulai kumpul @{ UJI_EDU = $kum }
  $ok = (Selesai six $a) -and $ok; $ok = (Selesai edu $b) -and $ok; $ok = (Selesai hadir1 $c) -and $ok; $ok = (Selesai hadir2 $d) -and $ok; $ok = (Selesai kumpul $e) -and $ok
  $a = Mulai hadir3 @{ UJI_SIX = $h3 }; $b = Mulai hadir4 @{ UJI_SIX = $h4 }; $c = Mulai kumpul2 @{ UJI_EDU = $kum2 }; $d = Mulai kacau @{ UJI_SIX = $ks; UJI_EDU = $ke }; $e = Mulai versi @{ UJI_RILIS = "$vs/orang/widget/releases/latest" }
  $ok = (Selesai hadir3 $a) -and $ok; $ok = (Selesai hadir4 $b) -and $ok; $ok = (Selesai kumpul2 $c) -and $ok; $ok = (Selesai kacau $d) -and $ok; $ok = (Selesai versi $e) -and $ok
  }
} finally { $srv | Stop-Process -Force -ErrorAction SilentlyContinue }
if (-not $ok) { Write-Host 'ADA YANG GAGAL'; exit 1 }
Write-Host 'Semua lolos'

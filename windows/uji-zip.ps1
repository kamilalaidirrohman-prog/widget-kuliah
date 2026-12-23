# Zip-nya dibuka kayak pengguna baru: semua file ditandain "dari internet", terus dijalanin.
param([string]$H)
$ErrorActionPreference = 'Stop'; $t = Join-Path $env:TEMP 'zip-widget'; Remove-Item $t -Recurse -Force -ErrorAction SilentlyContinue
Expand-Archive (Get-Item "$PSScriptRoot\jadi\*.zip") $t
Get-ChildItem $t -Recurse -File | ForEach-Object { Set-Content $_.FullName -Stream Zone.Identifier -Value "[ZoneTransfer]`r`nZoneId=3" }
$exe = "$t\Widget Kuliah\WidgetKuliah.exe"
$p = Start-Process cmd -ArgumentList '/c', "`"set SEE_MASK_NOZONECHECKS=1&& start `"`" `"$exe`"`"" -PassThru -WindowStyle Hidden; Start-Sleep 12
$w = @(Get-Process WidgetKuliah -ErrorAction SilentlyContinue)
$k = & "$PSScriptRoot\keadaan.ps1" "$H\dari-zip.png" $w[0].Id | Out-String; $k
Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = '.NET Runtime', 'Application Error' } -MaxEvents 3 -ErrorAction SilentlyContinue | ForEach-Object { $_.Message }
"proses $($w.Count), memori $([int]($w[0].WorkingSet64/1MB)) MB, cpu $($w[0].CPU) detik"
& $exe; Start-Sleep 3; $n = @(Get-Process WidgetKuliah -ErrorAction SilentlyContinue).Count; "dibuka dua kali: $n proses"
Get-ChildItem "$env:LOCALAPPDATA\WidgetKuliah" -File | ForEach-Object Name
if ($w.Count -ne 1 -or $n -ne 1 -or $k -match 'Microsoft .NET Framework' -or $k -notmatch 'Chrome_WidgetWin') { exit 1 }
$w | Stop-Process

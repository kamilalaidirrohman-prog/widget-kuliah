# Bikin zip "Widget Kuliah" buat Windows. Butuh .NET SDK. Pakai: windows\rakit.ps1
$ErrorActionPreference = 'Stop'; Set-Location $PSScriptRoot
$versi = ([xml](Get-Content WidgetKuliah.csproj)).Project.PropertyGroup.Version
$k = Join-Path $PSScriptRoot 'jadi\Widget Kuliah'
Remove-Item jadi -Recurse -Force -ErrorAction SilentlyContinue
dotnet build -c Release -o $k; if ($LASTEXITCODE) { exit 1 }
Remove-Item "$k\*.xml", "$k\*.pdb", "$k\*Wpf.dll" -ErrorAction SilentlyContinue
Compress-Archive $k "jadi\Widget-Kuliah-$versi-Windows.zip"
Get-ChildItem $k -Recurse -File | ForEach-Object { '{0,9} {1}' -f $_.Length, $_.FullName.Substring($k.Length + 1) }

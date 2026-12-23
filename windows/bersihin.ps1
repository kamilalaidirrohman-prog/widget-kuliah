# Cuma buat mesin tes GitHub: nutup layar sambutan, kotak peringatan, dan jendela lain yang nutupin widgetnya.
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class Kotak {
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern IntPtr FindWindow(string k, string j);
  [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  public static bool Tutup(string judul) { var h = FindWindow("#32770", judul); if (h != IntPtr.Zero) PostMessage(h, 0x10, IntPtr.Zero, IntPtr.Zero); return h != IntPtr.Zero; }
}
'@
if (Get-Process WWAHost -ErrorAction SilentlyContinue) { Stop-Process -Name WWAHost -Force; Start-Sleep 6 }
Stop-Process -Name StartMenuExperienceHost, SystemSettings, wsl -Force -ErrorAction SilentlyContinue
Get-Process | Where-Object MainWindowTitle -like '*wsl.exe' | Stop-Process -Force
for ($i = 0; $i -lt 10 -and [Kotak]::Tutup('System Properties'); $i++) { Start-Sleep -Milliseconds 500 }
if ([Kotak]::Tutup('System Properties')) { 'kotak System Properties masih ada' }
(New-Object -ComObject Shell.Application).MinimizeAll(); Start-Sleep 2

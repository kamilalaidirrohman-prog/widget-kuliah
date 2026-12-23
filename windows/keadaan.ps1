# Catatan keadaan layar dan mesin, buat nyari sebab kalau tesnya macet.
param([string]$Foto, [int]$Id)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System; using System.Text; using System.Collections.Generic; using System.Runtime.InteropServices;
public static class Jendela {
  delegate bool F(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumWindows(F f, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr p, F f, IntPtr l);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  static string Baris(IntPtr h) { uint p; GetWindowThreadProcessId(h, out p); var a = new StringBuilder(200); var b = new StringBuilder(200); GetWindowText(h, a, 200); GetClassName(h, b, 200); return p + " " + b + " '" + a + "'"; }
  public static string[] Semua(int id) { var o = new List<string>(); EnumWindows((h, l) => { if (IsWindowVisible(h)) { var s = Baris(h); o.Add(s); if (id > 0 && s.StartsWith(id + " ")) EnumChildWindows(h, (c, m) => { o.Add("   " + Baris(c)); return true; }, IntPtr.Zero); } return true; }, IntPtr.Zero); return o.ToArray(); }
}
'@
$v = [Windows.Forms.Screen]::PrimaryScreen.Bounds; $b = New-Object Drawing.Bitmap $v.Width, $v.Height
try { [Drawing.Graphics]::FromImage($b).CopyFromScreen(0, 0, 0, 0, $b.Size); $b.Save($Foto) } catch { "foto gagal: $_" }
"jendela:"; [Jendela]::Semua($Id)
"webview2: " + ((Get-ItemProperty 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}' -ErrorAction SilentlyContinue).pv)
Get-Process msedgewebview2, WidgetKuliah, explorer, WWAHost, UserOOBEBroker -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Id) $($_.ProcessName) sesi $($_.SessionId) cpu $($_.CPU)" }

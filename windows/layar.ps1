# Cuma buat mesin tes: layar 1920x1080 dengan skala 150%, kayak kebanyakan laptop Windows.
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class Layar {
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] struct DEVMODE { [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string a; public short b, c; public short size; public short d; public int fields; public int x, y, o, f; public short g, h, i, j, k; [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string l; public short m; public int bpp, w, t, n, hz, p, q, r, s, u, v, z, aa; }
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern bool EnumDisplaySettings(string n, int i, ref DEVMODE d);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int ChangeDisplaySettings(ref DEVMODE d, int f);
  [DllImport("user32.dll")] static extern int GetDisplayConfigBufferSizes(uint f, out uint p, out uint m);
  [DllImport("user32.dll")] static extern int QueryDisplayConfig(uint f, ref uint p, byte[] paths, ref uint m, byte[] modes, IntPtr z);
  [DllImport("user32.dll")] static extern int DisplayConfigGetDeviceInfo(byte[] p);
  [DllImport("user32.dll")] static extern int DisplayConfigSetDeviceInfo(byte[] p);
  public static string Ubah() {
    var d = new DEVMODE(); d.size = (short)Marshal.SizeOf(typeof(DEVMODE)); EnumDisplaySettings(null, -1, ref d);
    d.w = 1920; d.t = 1080; d.fields = 0x180000; var r = "resolusi " + ChangeDisplaySettings(ref d, 0);
    System.Threading.Thread.Sleep(1500);
    uint p, m; GetDisplayConfigBufferSizes(2, out p, out m); var jalur = new byte[72 * p]; var mode = new byte[64 * m];
    r += ", tanya " + QueryDisplayConfig(2, ref p, jalur, ref m, mode, IntPtr.Zero);
    var g = new byte[32]; BitConverter.GetBytes(-3).CopyTo(g, 0); BitConverter.GetBytes(32).CopyTo(g, 4); Array.Copy(jalur, 0, g, 8, 12);
    r += ", baca " + DisplayConfigGetDeviceInfo(g) + " min " + BitConverter.ToInt32(g, 20) + " kini " + BitConverter.ToInt32(g, 24) + " maks " + BitConverter.ToInt32(g, 28);
    // urutannya 100, 125, 150: yang diisi jaraknya dari skala saran, dan min = jarak ke 100
    var s = new byte[24]; BitConverter.GetBytes(-4).CopyTo(s, 0); BitConverter.GetBytes(24).CopyTo(s, 4); Array.Copy(jalur, 0, s, 8, 12); BitConverter.GetBytes(BitConverter.ToInt32(g, 20) + 2).CopyTo(s, 20);
    return r + ", skala " + DisplayConfigSetDeviceInfo(s);
  }
}
'@
[Layar]::Ubah(); Start-Sleep 3

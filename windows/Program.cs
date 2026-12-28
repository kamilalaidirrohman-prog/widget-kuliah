using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Net.NetworkInformation;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;
using Microsoft.Win32;

namespace WidgetKuliah
{
    // Widget Kuliah buat Windows 11: jendela di belakang semua jendela lain, isinya web/index.html. Kembarannya main.swift.
    // Halaman itu sendiri nggak punya akses internet. Yang nyambung ke internet cuma Sambungan.cs (dipakai Six.cs, Edunex.cs, Kumpulin.cs, Versi.cs), Hadir.cs, dan Login.cs.
    static class Program
    {
        public static readonly Icon Ikon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        static Mutex satu;

        [STAThread]
        static void Main()
        {
#if !UJI
            satu = new Mutex(true, "WidgetKuliah", out var pertama);   // dibuka dua kali: yang kedua langsung nutup
            if (!pertama) return;
#endif
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.SetUnhandledExceptionMode(UnhandledExceptionMode.CatchException);
#if UJI
            Application.ThreadException += (_, e) => { System.IO.File.AppendAllText(System.IO.Path.Combine(Environment.GetEnvironmentVariable("UJI_OUT"), "meledak.txt"), e.Exception.ToString()); Environment.Exit(1); };
#else
            Application.ThreadException += (_, e) => Catat(e.Exception);   // satu yang gagal jangan bikin widgetnya mati atau munculin kotak galat
#endif
            Application.Run(new Widget());
            GC.KeepAlive(satu);
        }

        /// Galat yang nggak kepikiran: dicatat di folder data widget, cuma yang terakhir.
        public static void Catat(Exception e)
        {
#if UJI
            File.AppendAllText(Path.Combine(Environment.GetEnvironmentVariable("UJI_OUT"), "meledak.txt"), e.ToString());
#endif
            try { File.WriteAllText(Path.Combine(Simpanan.Folder, "galat.txt"), DateTime.Now + "\r\n" + e); } catch (Exception x) when (x is IOException || x is UnauthorizedAccessException) { }
        }
        public static void BukaUlang() { satu?.Dispose(); satu = null; Process.Start(Application.ExecutablePath); Application.Exit(); }
    }

    sealed class Setelan { public bool kecil = true; public int? kanan, atas; }

    sealed partial class Widget : Form
    {
        const string Halaman = "https://widgetkuliah.example/index.html";
        const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";
        internal readonly WebView2 web = new WebView2 { Dock = DockStyle.Fill, DefaultBackgroundColor = Color.Transparent };
        internal readonly Six six = new Six();
        internal readonly Edunex edunex = new Edunex();
        internal readonly Versi versi = new Versi();
        internal Action<string> bukaAlamat = BukaAlamat;
        internal readonly Login login, loginEdunex;
        internal readonly Setelan setelan = Simpanan.Baca<Setelan>("setelan") ?? new Setelan();
        readonly ContextMenuStrip menu = new ContextMenuStrip();
        readonly NotifyIcon baki;
        readonly System.Windows.Forms.Timer jam = new System.Windows.Forms.Timer { Interval = 60000 };
        readonly DateTime mulai = DateTime.UtcNow;
        CoreWebView2Environment mesin;
        bool? nyambung = NetworkInterface.GetIsNetworkAvailable();
        bool tutup;

        double Skala => setelan.kecil ? 0.8 : 1;   // sama kayak di Mac: 524 atau 655
        int Sisi => (int)Math.Round(655 * Skala * W32.GetDpiForWindow(Handle) / 96.0);

        public Widget()
        {
            Text = "Widget Kuliah"; Icon = Program.Ikon;
            FormBorderStyle = FormBorderStyle.None; ShowInTaskbar = false; AutoScaleMode = AutoScaleMode.None; StartPosition = FormStartPosition.Manual;
            BackColor = Color.Black;   // hitam GDI = tembus pandang, lihat OnHandleCreated
            Controls.Add(web);
            login = new Login(false, () => mesin) { Berhasil = six.Masuk };
            loginEdunex = new Login(true, () => mesin) { Berhasil = edunex.Masuk };
            six.Jendela = new JendelaSix(() => mesin);
            menu.Opening += (_, e) => { IsiMenu(); e.Cancel = false; };
            baki = new NotifyIcon { Icon = Icon, Text = "Widget Kuliah", ContextMenuStrip = menu, Visible = true };
            jam.Tick += (_, __) => Cek();
        }

        protected override CreateParams CreateParams { get { var p = base.CreateParams; p.ExStyle |= 0x80; return p; } }   // WS_EX_TOOLWINDOW: nggak nongol di Alt+Tab
        protected override bool ShowWithoutActivation => true;

        protected override void OnHandleCreated(EventArgs e)
        {
            base.OnHandleCreated(e);
            // Sudutnya yang melengkung harus tembus ke wallpaper: DWM disuruh pakai alpha jendela ini, tanpa efek kabur.
            var r = W32.CreateRectRgn(0, 0, -1, -1);
            var b = new W32.BlurBehind { flags = 1 | 2, nyala = true, wilayah = r };
            W32.DwmEnableBlurBehindWindow(Handle, ref b);
            W32.DeleteObject(r);
        }

        protected override async void OnLoad(EventArgs e)
        {
            base.OnLoad(e);
            Taruh();
            PasangKait();
            try { await SiapinHalaman(); }
            catch (WebView2RuntimeNotFoundException)
            {
                if (MessageBox.Show("Widget Kuliah memerlukan Microsoft Edge WebView2, yang biasanya sudah tersedia di Windows 11.\n\nBuka halaman unduhan resminya?", "Widget Kuliah", MessageBoxButtons.YesNo) == DialogResult.Yes)
                    BukaAlamat("https://developer.microsoft.com/microsoft-edge/webview2/consumer/");
                Selesai(); return;
            }
            six.Kabar = KirimJadwal; edunex.Kabar = KirimTugas; versi.Kabar = KirimVersi;
            NetworkChange.NetworkAddressChanged += JaringanBerubah;
            SystemEvents.DisplaySettingsChanged += LayarBerubah;
            jam.Start();
        }

        async Task SiapinHalaman()
        {
            mesin = await CoreWebView2Environment.CreateAsync(null, Path.Combine(Simpanan.Folder, "WebView2"));
            var o = mesin.CreateCoreWebView2ControllerOptions();
            o.ProfileName = "widget"; o.IsInPrivateModeEnabled = true;
            await web.EnsureCoreWebView2Async(mesin, o);
            web.ZoomFactor = Skala;
            var c = web.CoreWebView2; var s = c.Settings;
            s.IsZoomControlEnabled = s.AreDevToolsEnabled = s.IsStatusBarEnabled = s.AreBrowserAcceleratorKeysEnabled = s.IsSwipeNavigationEnabled = s.IsPinchZoomEnabled = false;
            s.IsPasswordAutosaveEnabled = s.IsGeneralAutofillEnabled = false;
            c.SetVirtualHostNameToFolderMapping("widgetkuliah.example", Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "web"), CoreWebView2HostResourceAccessKind.Deny);
            // Cuma halaman bawaan yang boleh kebuka di widget.
            c.NavigationStarting += (_, e) => { if (e.Uri != Halaman) e.Cancel = true; };
            c.NewWindowRequested += (_, e) => e.Handled = true;
            c.ContextMenuRequested += (_, e) => { e.Handled = true; BeginInvoke((Action)(() => { Activate(); menu.Show(Cursor.Position); })); };
            c.WebMessageReceived += (_, e) => { if (e.Source == Halaman) { var p = e.WebMessageAsJson; var f = e.AdditionalObjects?.OfType<CoreWebView2File>().FirstOrDefault()?.Path; BeginInvoke((Action)(() => Tangani(p, f))); } };
            c.ProcessFailed += (_, e) =>
            {
                if (e.ProcessFailedKind == CoreWebView2ProcessFailedKind.RenderProcessExited) BeginInvoke((Action)c.Reload);
                else if (e.ProcessFailedKind == CoreWebView2ProcessFailedKind.BrowserProcessExited && DateTime.UtcNow - mulai > TimeSpan.FromSeconds(20)) BeginInvoke((Action)(() => { baki.Visible = false; tutup = true; Program.BukaUlang(); }));
            };
            var pembaca = File.ReadAllText(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "web", "six.js"));
            six.Baca = async (apa, html, a) => Json.Baca<Bacaan>(await c.ExecuteScriptAsync("(function(apa,html,a){" + pembaca + "\n})(" + Json.Tulis(apa) + "," + Json.Tulis(html) + "," + Json.Tulis(a) + ")"));
#if UJI
            c.NavigationCompleted += (_, e) => Uji(e.IsSuccess);
#endif
            c.Navigate(Halaman);
        }

        sealed class Pesan { public string aksi; public object isi; }
        /// berkas: tempat file yang lu taruh atau pilih. Halaman cuma tahu nama dan isinya, tempatnya dari WebView2.
        void Tangani(string json, string berkas = null)
        {
            var p = Json.Baca<Pesan>(json);
            switch (p.aksi)
            {
                case "geser": Geser(); break;
                case "siap": KirimJadwal(); KirimTugas(); KirimVersi(); Cek(); break;
                case "unduh": Unduh(); break;
                case "nantiVersi": versi.Tunda(); break;
                case "login": login.Buka(); break;
                case "perbarui": Jalan(six.Perbarui()); break;
                case "loginEdunex": loginEdunex.Buka(); break;
                case "cekEdunex": Jalan(edunex.Perbarui()); break;
                case "buang": edunex.Dibuang = Json.Baca<int[]>(Json.Tulis(p.isi)); KirimTugas(); break;
                case "tandai": if (p.isi is string kelas) Jalan(six.Tandai(kelas)); break;
                case "bukaKelas": if (p.isi is string kelas2) Jalan(BukaKelas(kelas2)); break;
                case "kumpulin": if (p.isi is Dictionary<string, object> i) Jalan(Kumpulin(i, berkas)); break;
                case "six": BukaAlamat("https://six.itb.ac.id/home"); break;
                case "edunex": BukaAlamat("https://edunex.itb.ac.id"); break;
            }
        }

        /// Dari tombol "Ya, kumpulkan" di halaman.
        async Task Kumpulin(Dictionary<string, object> i, string berkas)
        {
            if (!(i.Ambil("id") is int id) || !(i.Ambil("tanda") is string tanda) || edunex.Lagi == id) return;
            void Lapor(object x) => Kirim("window.hasilKumpul&&hasilKumpul(" + Json.Tulis(x) + ")");
            if (edunex.Ngirim) { Lapor(new { id, hasil = "gagal", pesan = "Tugas lain sedang dikumpulkan. Tunggu hingga selesai, lalu coba lagi." }); return; }
            if (i.Ambil("nama") is string nama)   // file yang sama persis kayak yang kelihatan di layar
            {
                var f = string.IsNullOrEmpty(berkas) ? null : new FileInfo(berkas);
                if (f == null || !f.Exists || f.Name.Normalize() != nama.Normalize() || f.Length != Convert.ToInt64(i.Ambil("ukuran")) || Math.Abs(f.LastWriteTimeUtc.Ms() - Convert.ToDouble(i.Ambil("diubah"))) > 2000) { Lapor(new { id, hasil = "gagal", pesan = "File berubah atau tidak dapat dibaca. Klik kotaknya, lalu pilih lagi." }); return; }
            }
            else berkas = null;
            var h = await edunex.Kumpulin(new Kiriman { Id = id, Teks = i.Ambil("teks") as string, Berkas = berkas, Lepas = Json.Baca<int[]>(Json.Tulis(i.Ambil("lepas"))) ?? new int[0], Tanda = tanda }, n => Lapor(new { id, persen = n }));
            Lapor(new { id, h.hasil, h.pesan });
            await edunex.Perbarui();
        }

        async Task BukaKelas(string id) { if (!await six.BukaKelas(id)) BukaAlamat("https://six.itb.ac.id/home"); }
        static async void Jalan(Task t) => await t;
        static void BukaAlamat(string u) { try { Process.Start(new ProcessStartInfo(u) { UseShellExecute = true }); } catch (Win32Exception) { } }
        void Cek() { Jalan(CekSix()); Jalan(edunex.Cek()); Jalan(versi.Cek()); }
        /// Cuma ngebuka halaman rilisnya di browser. Yang ngunduh dan masang tetap lu.
        void Unduh() => bukaAlamat(Versi.Halaman);
        async Task CekSix() { await six.Cek(); await six.CekHadir(); }
        /// Mesin halamannya bisa mati kapan aja (di-update, atau ditutup Windows). Nggak apa-apa: ProcessFailed yang ngebuka lagi.
        async void Kirim(string js) { try { await web.CoreWebView2.ExecuteScriptAsync(js); } catch (Exception e) when (e is InvalidOperationException || e is COMException) { } }
        void KirimJadwal() => Kirim("window.terima&&terima(" + six.Isi + ")");
        void KirimTugas() => Kirim("window.terimaTugas&&terimaTugas(" + edunex.Isi + ")");
        void KirimVersi() => Kirim("window.terimaVersi&&terimaVersi(" + Json.Tulis(versi.Tampil != "") + ")");

        void JaringanBerubah(object s, EventArgs e) { try { BeginInvoke((Action)(() => Sambung(NetworkInterface.GetIsNetworkAvailable()))); } catch (InvalidOperationException) { } }
        /// Internet baru balik (laptop kebangun, Wi-Fi nyambung): yang tadi gagal dicoba lagi sekarang, nggak nunggu jadwalnya.
        internal void Sambung(bool ada)
        {
            var balik = ada && nyambung == false; nyambung = ada;
            if (!balik) return;
            if (six.Pesan == "offline") six.Berikutnya = DateTime.MinValue;
            if (edunex.Pesan == "offline") edunex.Berikutnya = DateTime.MinValue;
            if (versi.Gagal) versi.Berikutnya = DateTime.MinValue;
            Cek();
        }

        // Menu

        void IsiMenu()
        {
            menu.Items.Clear();
            void Baris(string judul, Action aksi, bool centang = false) => menu.Items.Add(new ToolStripMenuItem(judul, null, (_, __) => aksi()) { Checked = centang });
            void Garis() => menu.Items.Add(new ToolStripSeparator());
            Baris("Ukuran kecil", () => Ukuran(true), setelan.kecil);
            Baris("Ukuran normal", () => Ukuran(false), !setelan.kecil);
            Baris("Letakkan di pojok kanan atas", Pojok);
            Garis();
            if (six.Akun != null) { Baris("Perbarui jadwal sekarang", () => Jalan(six.Perbarui())); Baris("Keluar dari SIX", six.Keluar); }
            else Baris("Login ke SIX", login.Buka);
            Garis();
            if (edunex.Akun != null) { Baris("Perbarui tugas sekarang", () => Jalan(edunex.Perbarui())); Baris("Keluar dari Edunex", () => Jalan(edunex.Keluar())); }
            else if (edunex.Pesan == "mati" || edunex.Pesan == "offline") Baris("Periksa Edunex sekarang", () => Jalan(edunex.Perbarui()));
            else Baris("Login ke Edunex", loginEdunex.Buka);
            var umpet = edunex.Daftar.tugas.Count(t => edunex.Dibuang.Contains(t.id)); if (umpet > 0) Baris($"Kembalikan {umpet} tugas yang dihapus", () => { edunex.Dibuang = new int[0]; KirimTugas(); });
            Garis();
            Baris("Buka otomatis saat Windows dinyalakan", () => Otomatis = !Otomatis, Otomatis);
            if (versi.Baru is string baru) Baris("Unduh versi " + baru, Unduh);
            Baris("Keluar dari Widget Kuliah", Selesai);
        }

        /// Cuma nyala kalau lu yang nyentang. Dicatat di akun Windows ini aja.
        internal bool Otomatis
        {
            get { using (var k = Registry.CurrentUser.OpenSubKey(RunKey)) return k?.GetValue("WidgetKuliah") as string == "\"" + Application.ExecutablePath + "\""; }
            set { using (var k = Registry.CurrentUser.CreateSubKey(RunKey)) if (value) k.SetValue("WidgetKuliah", "\"" + Application.ExecutablePath + "\""); else k.DeleteValue("WidgetKuliah", false); }
        }

        void Selesai() { tutup = true; Close(); }
        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            if (e.CloseReason == CloseReason.UserClosing && !tutup) e.Cancel = true;   // Alt+F4 nggak sengaja
            base.OnFormClosing(e);
        }
        protected override void OnFormClosed(FormClosedEventArgs e)
        {
            baki.Visible = false; jam.Stop();
            NetworkChange.NetworkAddressChanged -= JaringanBerubah; SystemEvents.DisplaySettingsChanged -= LayarBerubah;
            W32.UnhookWinEvent(kait);
            base.OnFormClosed(e);
        }

        // Tempat dan ukuran. Yang disimpan sudut kanan atas, dalam piksel layar.

        void Taruh()
        {
            if (setelan.kanan is int x && setelan.atas is int y)
            {
                Location = new Point(x - 100, y);   // ke layarnya dulu, biar skala layarnya kebaca
                Bounds = new Rectangle(x - Sisi, y, Sisi, Sisi);
                if (Kelihatan()) return;
            }
            Pojok();
        }
        bool Kelihatan() { foreach (var s in Screen.AllScreens) { var i = Rectangle.Intersect(s.WorkingArea, Bounds); if (i.Width > 200 && i.Height > 200) return true; } return false; }
        internal void Pojok()
        {
            var v = Screen.PrimaryScreen.WorkingArea;
            Location = v.Location;
            var j = (int)(24 * W32.GetDpiForWindow(Handle) / 96.0);
            Bounds = new Rectangle(v.Right - Sisi - j, v.Top + j, Sisi, Sisi);
            SimpanTempat();
        }
        internal void Ukuran(bool kecil)
        {
            setelan.kecil = kecil;
            Pas();
            var v = Screen.FromControl(this).WorkingArea;   // jangan sampai kepotong layar
            Location = new Point(Math.Max(v.Left, Math.Min(Left, v.Right - Width)), Math.Max(v.Top, Math.Min(Top, v.Bottom - Height)));
            SimpanTempat();
        }
        void Pas() { web.ZoomFactor = Skala; Bounds = new Rectangle(Right - Sisi, Top, Sisi, Sisi); }
        void SimpanTempat() { setelan.kanan = Right; setelan.atas = Top; Simpanan.Tulis(setelan, "setelan"); }
        void LayarBerubah(object s, EventArgs e) => BeginInvoke((Action)(() => { Pas(); if (!Kelihatan()) Pojok(); }));

        /// Halaman bilang yang ditekan itu langitnya: sisanya diurus Windows, kayak narik judul jendela.
        void Geser()
        {
            if (W32.GetAsyncKeyState(SystemInformation.MouseButtonsSwapped ? 2 : 1) >= 0) return;   // keburu dilepas
            W32.ReleaseCapture();
            W32.SendMessage(Handle, 0xA1, (IntPtr)2, IntPtr.Zero);   // WM_NCLBUTTONDOWN, HTCAPTION
        }

        // Selalu di belakang jendela lain. Kecuali pas desktopnya ditampilin (Win+D): Windows naikin desktop ke atas segalanya, jadi widgetnya ikut naik.

        internal bool diAtas;
        IntPtr kait;
        W32.KaitKejadian penjaga;   // dipegang biar nggak dibuang GC

        void PasangKait()
        {
            W32.SetWindowPos(Handle, W32.Bawah, 0, 0, 0, 0, 0x1 | 0x2 | 0x10);
            penjaga = async (_, __, ___, ____, _____, ______, _______) =>
            {
                Urutan(); await Task.Delay(200); if (!IsDisposed) Urutan();   // desktopnya kadang naik sesaat setelah kabarnya
            };
            kait = W32.SetWinEventHook(3, 3, IntPtr.Zero, penjaga, 0, 0, 0);   // EVENT_SYSTEM_FOREGROUND
        }

        void Urutan()
        {
            var depan = W32.GetForegroundWindow();
            var mau = depan == Handle ? diAtas : W32.Desktop(depan) && DesktopNaik();
            if (mau == diAtas) return;
            diAtas = mau;
            W32.SetWindowPos(Handle, mau ? W32.PalingAtas : W32.Bawah, 0, 0, 0, 0, 0x1 | 0x2 | 0x10);
        }

        /// Desktop yang lagi ada di atas widget, bukan di dasar kayak biasanya.
        bool DesktopNaik()
        {
            if (diAtas) return true;
            for (var h = W32.GetWindow(Handle, 3); h != IntPtr.Zero; h = W32.GetWindow(h, 3))   // GW_HWNDPREV
                if (W32.IsWindowVisible(h) && W32.Desktop(h)) return true;
            return false;
        }

        protected override void WndProc(ref Message m)
        {
            switch (m.Msg)
            {
                case 0x46:   // WM_WINDOWPOSCHANGING: siapa pun yang mau naikin widget, ditaruh lagi di tempatnya
                    var p = (W32.PosisiJendela)Marshal.PtrToStructure(m.LParam, typeof(W32.PosisiJendela));
                    if ((p.flags & 0x4) == 0) { p.setelah = diAtas ? W32.PalingAtas : W32.Bawah; Marshal.StructureToPtr(p, m.LParam, false); }
                    break;
                case 0x232: SimpanTempat(); break;   // WM_EXITSIZEMOVE: selesai digeser
                case 0x2E0: BeginInvoke((Action)Pas); m.Result = IntPtr.Zero; return;   // WM_DPICHANGED: pindah ke layar yang skalanya beda
            }
            base.WndProc(ref m);
        }
    }

    static class W32
    {
        public static readonly IntPtr Bawah = (IntPtr)1, PalingAtas = (IntPtr)(-1);
        [StructLayout(LayoutKind.Sequential)] public struct PosisiJendela { public IntPtr jendela, setelah; public int x, y, lebar, tinggi; public uint flags; }
        [StructLayout(LayoutKind.Sequential)] public struct BlurBehind { public uint flags; [MarshalAs(UnmanagedType.Bool)] public bool nyala; public IntPtr wilayah; [MarshalAs(UnmanagedType.Bool)] public bool transisi; }
        public delegate void KaitKejadian(IntPtr kait, uint kejadian, IntPtr jendela, int objek, int anak, uint utas, uint waktu);
        [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr setelah, int x, int y, int l, int t, uint flags);
        [DllImport("user32.dll")] public static extern IntPtr SetWinEventHook(uint dari, uint sampai, IntPtr modul, KaitKejadian f, uint proses, uint utas, uint flags);
        [DllImport("user32.dll")] public static extern bool UnhookWinEvent(IntPtr k);
        [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] public static extern IntPtr GetWindow(IntPtr h, uint arah);
        [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
        [DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr h);
        [DllImport("user32.dll")] public static extern short GetAsyncKeyState(int k);
        [DllImport("user32.dll")] public static extern bool ReleaseCapture();
        [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
        [DllImport("dwmapi.dll")] public static extern int DwmEnableBlurBehindWindow(IntPtr h, ref BlurBehind b);
        [DllImport("gdi32.dll")] public static extern IntPtr CreateRectRgn(int a, int b, int c, int d);
        [DllImport("gdi32.dll")] public static extern bool DeleteObject(IntPtr h);
        public static string Kelas(IntPtr h) { var s = new StringBuilder(64); GetClassName(h, s, 64); return s.ToString(); }
        public static bool Desktop(IntPtr h) { var k = Kelas(h); return k == "WorkerW" || k == "Progman"; }
    }
}

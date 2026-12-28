#if UJI
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Linq;
using System.Net;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;

namespace WidgetKuliah
{
    // Cuma ikut kebangun di versi uji (-p:Uji=1). Yang gagal ditulis GAGAL, dan aplikasinya keluar dengan kode 1.
    sealed partial class Widget
    {
        static string Env(string k) => Environment.GetEnvironmentVariable(k);
        readonly string hasil = Env("UJI_OUT"), fx = Env("FX");
        StreamWriter log; bool beres = true, jalan;

        void Cetak(string s) => log.WriteLine(s);
        void Pastiin(string nama, bool ok, string lihat = "") { beres &= ok; Cetak((ok ? "ok    " : "GAGAL ") + nama + (lihat == "" ? "" : "  [" + lihat.Replace("\n", " / ") + "]")); }

        async void Uji(bool sukses)
        {
            if (jalan) return; jalan = true;
            log = new StreamWriter(Path.Combine(hasil, "log.txt"), false, new UTF8Encoding(false)) { AutoFlush = true };
            try
            {
                Pastiin("halaman kebuka", sukses);
                switch (Env("UJI")) { case "tampil": await UjiTampil(); break; case "six": await UjiSix(); break; case "edu": await UjiEdu(); break; case "hadir1": case "hadir2": case "hadir3": case "hadir4": await UjiHadir(Env("UJI")); break; case "kumpul": case "kumpul2": await UjiKumpul(Env("UJI") == "kumpul2"); break; case "kacau": await UjiKacau(); break; case "versi": await UjiVersi(); break; default: Pastiin("nama tes", false); break; }
            }
            catch (Exception e) { Pastiin("nggak ada yang meledak", false, e.ToString()); }
            Pastiin("nggak ada galat yang ketelan", !File.Exists(Path.Combine(hasil, "meledak.txt")));
            log.Dispose(); baki.Visible = false;
            Environment.Exit(beres ? 0 : 1);
        }

        async Task<string> Js(string s)
        {
            var j = Json.Bebas(await web.CoreWebView2.CallDevToolsProtocolMethodAsync("Runtime.evaluate", Json.Tulis(new { expression = "(async()=>{" + s + "\n})()", awaitPromise = true, returnByValue = true }))) as Dictionary<string, object>;
            if (j.ContainsKey("exceptionDetails")) return "ERROR " + Json.Tulis(j["exceptionDetails"]);
            var v = (j["result"] as Dictionary<string, object>).Ambil("value");
            return v is bool b ? (b ? "true" : "false") : v is string t ? t : Json.Tulis(v);
        }
        async Task<bool> Tunggu(double detik, Func<bool> f) { var a = Stopwatch.StartNew(); while (!f() && a.Elapsed.TotalSeconds < detik) await Task.Delay(30); return f(); }
        async Task Gambar(string n) { using (var f = File.Create(Path.Combine(hasil, n + ".png"))) await web.CoreWebView2.CapturePreviewAsync(CoreWebView2CapturePreviewImageFormat.Png, f); }
        void Layar(string n) { var v = Screen.PrimaryScreen.Bounds; using (var b = Potret(v)) b.Save(Path.Combine(hasil, n + ".png"), ImageFormat.Png); }
        static Bitmap Potret(Rectangle r) { var b = new Bitmap(r.Width, r.Height); using (var g = Graphics.FromImage(b)) g.CopyFromScreen(r.Location, Point.Empty, r.Size); return b; }
        /// Beda warna paling besar dari merah, hijau, biru. Wallpaper foto di mesin tes bisa geser 1 tingkat sendiri.
        static int Beda(Color a, Color b) => Math.Max(Math.Abs(a.R - b.R), Math.Max(Math.Abs(a.G - b.G), Math.Abs(a.B - b.B)));
        static async Task<string> Server(string u) { using (var w = new WebClient { Encoding = Encoding.UTF8 }) return await w.DownloadStringTaskAsync(u); }

        [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
        [DllImport("user32.dll")] static extern void mouse_event(uint f, int x, int y, uint d, UIntPtr e);
        [DllImport("user32.dll")] static extern IntPtr WindowFromPoint(Point p);
        [DllImport("user32.dll")] static extern IntPtr GetAncestor(IntPtr h, uint f);
        const uint TEKAN = 2, LEPAS = 4;
        /// Kursor beneran, digerakin dikit-dikit kayak tangan orang.
        static async Task Gerak(Point p) { mouse_event(1, 1, 0, 0, UIntPtr.Zero); for (var i = 6; i >= 0; i--) { SetCursorPos(p.X + i, p.Y); await Task.Delay(25); } }
        static async Task Klik(Point p) { await Gerak(p); mouse_event(TEKAN, 0, 0, 0, UIntPtr.Zero); await Task.Delay(60); mouse_event(LEPAS, 0, 0, 0, UIntPtr.Zero); await Task.Delay(120); }
        async Task<Point> Titik(string pilih)
        {
            var a = (await Js("const r=document.querySelector(`" + pilih + "`).getBoundingClientRect();return Math.round(r.left+r.width/2)+' '+Math.round(r.top+r.height/2)")).Split(' ').Select(double.Parse).ToArray();
            return PointToScreen(new Point((int)(a[0] * Width / 655), (int)(a[1] * Height / 655)));
        }
        bool Kena(Point p) => GetAncestor(WindowFromPoint(p), 2) == Handle;

        async Task UjiTampil()
        {
            six.Kabar = edunex.Kabar = () => { };   // jawaban server jangan nimpa data contoh
            Cetak("windows " + Environment.OSVersion.Version + ", webview2 " + mesin.BrowserVersionString + ", " + System.Runtime.InteropServices.RuntimeInformation.ProcessArchitecture + ", dpi " + W32.GetDpiForWindow(Handle) + ", layar " + Screen.PrimaryScreen.Bounds + ", ukuran " + Bounds);
            if (!string.IsNullOrEmpty(Env("UJI_DPI"))) Pastiin("skala layar", W32.GetDpiForWindow(Handle).ToString() == Env("UJI_DPI") && Width == 524 * int.Parse(Env("UJI_DPI")) / 96);
            await Tunggu(5, () => !edunex.Sibuk);
            await Task.Delay(800);

            // tampilan: langkah yang sama kayak tes Mac
            foreach (var berkas in new[] { "tampilan", "klik" })
            {
                var i = 0;
                foreach (var l in File.ReadAllText(Path.Combine(Env("UJI_JS"), berkas + ".js")).Replace("\r\n", "\n").Split(new[] { "\n//---\n" }, StringSplitOptions.None))
                {
                    var r = await Js(l); Cetak(berkas + " " + i + " " + r);
                    if (r.StartsWith("ERROR") && !(i == 0 && l.Trim() == "")) Pastiin(berkas + " " + i, false);
                    if (berkas == "tampilan" && r.StartsWith("{")) { var o = (Dictionary<string, object>)Json.Bebas(r); Pastiin("nggak ada yang luber " + i, ((object[])o["luber"]).Length == 0 && true.Equals(o["hari"]), Json.Tulis(o["luber"])); }
                    await Gambar(berkas + "-" + i); i++;
                }
                Pastiin("ukuran halaman", await Js("const w=document.querySelector('.w').getBoundingClientRect();return Math.abs(innerWidth-655)<=1&&Math.abs(innerHeight-655)<=1&&w.width===655&&w.height===655") == "true", await Js("return [innerWidth,innerHeight,devicePixelRatio].join(' ')"));
                if (berkas == "tampilan") { web.CoreWebView2.Reload(); await Task.Delay(1500); }
            }

            // jendela: di belakang jendela lain, nggak ngerebut fokus, sudutnya tembus
            var lain = new Form { Text = "Jendela lain", BackColor = Color.Fuchsia, StartPosition = FormStartPosition.Manual, Bounds = new Rectangle(Left - 40, Top + Height * 6 / 10, Width / 2, Height / 4), ShowInTaskbar = true };
            lain.Show(); lain.Activate(); await Task.Delay(400);
            var temu = new Point(Left + 60, Top + Height * 8 / 10);
            var jam2 = Stopwatch.StartNew(); var jejak = "";
            await Tunggu(5, () => { var a = GetAncestor(WindowFromPoint(temu), 2); var n = a == Handle ? "WIDGET" : a == lain.Handle ? "lain" : W32.Kelas(a); if (!jejak.EndsWith(" " + n)) jejak += " " + jam2.ElapsedMilliseconds + "ms " + n; return a == lain.Handle; });
            Layar("layar-belakang");
            Pastiin("di belakang jendela lain", jejak.EndsWith("lain") && !jejak.Contains("WIDGET"), jejak + ", depan " + W32.Kelas(W32.GetForegroundWindow()) + ", naik " + diAtas);
            Pastiin("widgetnya nggak aktif", W32.GetForegroundWindow() != Handle, W32.Kelas(W32.GetForegroundWindow()));
            Pastiin("nggak ada di Alt+Tab", (CreateParams.ExStyle & 0x80) != 0);

            // kursor pas widgetnya nggak aktif
            await Js("window.W8=async f=>{const t=Date.now();while(!f()&&Date.now()-t<3000)await new Promise(r=>setTimeout(r,20));return !!f()};if(open>=0)A.back();return 1");
            await Gerak(await Titik("[data-d=\"5\"]"));
            Pastiin("kursor nyorot walau nggak aktif", await Js("return W8(()=>document.querySelector('[data-d=\"5\"]').classList.contains('sorot'))") == "true");
            await Gerak(await Titik("#task .t"));
            Pastiin("kursor di tugas: jam jadi sisa waktu", await Js("const t=document.querySelector('#task .t');return W8(()=>getComputedStyle(t.querySelector('.z .wk')).transform.endsWith('-20)')&&getComputedStyle(t).backgroundColor!=='rgba(0, 0, 0, 0)')") == "true", await Js("return document.querySelector('#task .t').innerText"));
            Layar("layar-kursor");
            await Gerak(new Point(5, 5));
            Pastiin("kursor pergi", await Js("return W8(()=>!document.querySelector('.sorot'))") == "true");
            await Klik(await Titik("[data-t=\"0\"]"));
            Pastiin("tugas dibuka: melebar nutupin jadwal", await Js("return W8(()=>Math.round(document.querySelector('#kt').getBoundingClientRect().width)===639&&getComputedStyle(document.querySelector('#ks')).visibility==='hidden')") == "true");
            Layar("layar-melebar");
            Pastiin("Esc: ketutup, jadwal balik", await Js("dispatchEvent(new KeyboardEvent('keydown',{key:'Escape'}));return W8(()=>open<0&&Math.round(document.querySelector('#kt').getBoundingClientRect().width)===316&&getComputedStyle(document.querySelector('#ks')).visibility==='visible')") == "true");

            // klik beneran, terus tetap di belakang
            await Klik(await Titik("[data-d=\"3\"]"));
            Pastiin("klik hari", await Js("return W8(()=>day===3)") == "true");
            await Task.Delay(300);
            Pastiin("habis diklik tetap di belakang", GetAncestor(WindowFromPoint(temu), 2) == lain.Handle);
            lain.Close(); await Task.Delay(300);

            // geser beneran dari langit
            var dulu = Location; var langit = PointToScreen(new Point(Width * 3 / 4, 14));
            await Gerak(langit); mouse_event(TEKAN, 0, 0, 0, UIntPtr.Zero); await Task.Delay(400);
            var narik = Task.Run(async () => { for (var i = 1; i <= 20; i++) { SetCursorPos(langit.X - i * 5, langit.Y + i * 3); await Task.Delay(20); } await Task.Delay(150); mouse_event(LEPAS, 0, 0, 0, UIntPtr.Zero); });
            await narik; await Task.Delay(400);
            Pastiin("geser", Math.Abs(Left - dulu.X + 100) <= 8 && Math.Abs(Top - dulu.Y - 60) <= 8, (Left - dulu.X) + "," + (Top - dulu.Y));
            var s = Simpanan.Baca<Setelan>("setelan"); Pastiin("tempatnya kesimpen", s?.kanan == Right && s.atas == Top);
            Pastiin("klik nggak nyangkut habis geser", await Js("return day===3") == "true");

            // ukuran
            Ukuran(false); await Task.Delay(500);
            Pastiin("ukuran normal", Width == Sisi && Screen.PrimaryScreen.WorkingArea.Contains(Bounds) && await Js("return Math.abs(innerWidth-655)<=1") == "true", Bounds.ToString()); await Gambar("ukuran-normal");
            Ukuran(true); await Task.Delay(500); Pastiin("ukuran kecil", await Js("return Math.abs(innerWidth-655)<=1") == "true", Bounds.ToString());
            Pojok(); await Task.Delay(500);

            // sudut melengkung: yang kelihatan di sudut harus sama kayak layar tanpa widget
            Color sudut, sudutAsli, tengahSisi;
            using (var b = Potret(Bounds)) { sudut = b.GetPixel(1, 1); tengahSisi = b.GetPixel(b.Width / 2, 3); b.Save(Path.Combine(hasil, "sudut.png"), ImageFormat.Png); }
            Hide(); await Task.Delay(500);
            using (var b = Potret(Bounds)) sudutAsli = b.GetPixel(1, 1);
            Show(); await Task.Delay(700);
            Cetak("sudut layar sesudahnya " + Potret(Bounds).GetPixel(1, 1));
            Pastiin("sudutnya tembus ke wallpaper", Beda(sudut, sudutAsli) <= 3 && Beda(tengahSisi, sudutAsli) > 3, sudut + " " + sudutAsli + " " + tengahSisi);

            // Win+D
            var shell = Activator.CreateInstance(Type.GetTypeFromProgID("Shell.Application"));
            void TampilinDesktop() => shell.GetType().InvokeMember("ToggleDesktop", System.Reflection.BindingFlags.InvokeMethod, null, shell, null);
            var isi = new Point(Left + Width / 2, Top + Height / 2);
            var ada = Process.GetProcessesByName("explorer").Length > 0;
            Cetak("explorer " + ada + ", depan " + W32.Kelas(W32.GetForegroundWindow()));
            if (ada)
            {
                var kerja = new Form { Text = "Lagi kerja", Bounds = new Rectangle(0, 0, 500, 400) }; kerja.Show(); kerja.Activate(); await Task.Delay(500);
                TampilinDesktop(); await Task.Delay(1800);
                Layar("layar-win-d");
                Pastiin("Win+D: widget tetap kelihatan", Kena(isi) && !kerja.Bounds.IntersectsWith(new Rectangle(isi, Size.Empty)), "depan " + W32.Kelas(W32.GetForegroundWindow()) + ", naik " + diAtas + ", kena " + W32.Kelas(WindowFromPoint(isi)));
                TampilinDesktop(); await Task.Delay(1500);
                kerja.Bounds = new Rectangle(Left - 50, Top + 100, 400, 300); kerja.Activate(); await Task.Delay(700);
                Pastiin("habis Win+D balik ke belakang", GetAncestor(WindowFromPoint(new Point(Left + 100, Top + 200)), 2) == kerja.Handle && !diAtas, "naik " + diAtas);
                kerja.Close();
            }

            // mesin halamannya mati mendadak: widgetnya muat ulang sendiri
            await Js("window.tanda=1;return 1");
            foreach (var x in mesin.GetProcessInfos()) if (x.Kind == CoreWebView2ProcessKind.Renderer) Process.GetProcessById(x.ProcessId).Kill();
            KirimJadwal(); KirimTugas(); await Task.Delay(3000);
            Pastiin("halaman mati, muat ulang sendiri", await Js("return !window.tanda&&document.querySelectorAll('[data-d]').length>=7") == "true");

            // menu dan buka otomatis
            IsiMenu(); Cetak("menu " + string.Join(" | ", menu.Items.OfType<ToolStripMenuItem>().Select(m => (m.Checked ? "*" : "") + m.Text)));
            Pastiin("menu", menu.Items.OfType<ToolStripMenuItem>().Any(m => m.Text == "Login ke SIX") && menu.Items.OfType<ToolStripMenuItem>().Any(m => m.Text == "Keluar dari Widget Kuliah"));
            Pastiin("buka otomatis mati dari awal", !Otomatis); Otomatis = true; Pastiin("buka otomatis nyala", Otomatis); Otomatis = false; Pastiin("buka otomatis mati lagi", !Otomatis);
        }

        Task<string> KiriW() => Js("await TT();return document.querySelector('.hero').innerText.replace(/\\s+/g,' ')+' || '+document.querySelector('#cls').innerText.replace(/\\s+/g,' ')");
        Task<string> Kanan() => Js("return document.querySelector('#tsum').innerText+' || '+document.querySelector('#task').innerText.replace(/\\s+/g,' ')");
        async Task<bool> TekanM(Login l)
        {
            for (var i = 0; i < 200; i++)
            {
                try { if (l.Web?.CoreWebView2 != null && await l.Web.CoreWebView2.ExecuteScriptAsync("!!document.querySelector('#m')&&document.readyState==='complete'") == "true") { Cetak("halaman " + new Uri(l.Web.CoreWebView2.Source).AbsolutePath + ", judul " + l.Jendela.Text); await l.Web.CoreWebView2.ExecuteScriptAsync("document.querySelector('#m').click()"); return true; } }
                catch (Exception e) when (e is InvalidOperationException || e is COMException) { }
                await Task.Delay(40);
            }
            return false;
        }
        static bool Polos(string cari) => Directory.GetFiles(Simpanan.Folder).Any(f => Encoding.UTF8.GetString(File.ReadAllBytes(f)).Contains(cari));

        /// Pemberitahuan versi baru, lawan halaman rilis GitHub tiruan.
        async Task UjiVersi()
        {
            Task<string> Rilis(string p) => Server(new Uri(new Uri(Versi.Tanya), p).AbsoluteUri);
            async Task Ulang() { versi.Berikutnya = DateTime.MinValue; await versi.Cek(); await Task.Delay(150); }
            async Task<bool> Tampak() => await Js("return !document.querySelector('#vb').hidden") == "true";
            int Menit() => (int)Math.Round((versi.Berikutnya - DateTime.UtcNow).TotalMinutes);
            bool Menu(string awal, bool tekan = false) { IsiMenu(); var m = menu.Items.OfType<ToolStripMenuItem>().FirstOrDefault(x => x.Text.StartsWith(awal)); if (tekan) m?.PerformClick(); return m != null; }
            var buka = new List<string>(); bukaAlamat = buka.Add;
            foreach (var x in new[] { "0.10 0.9 1", "1.0 0.9.1 1", "0.9.1 0.9 1", "0.9 0.9.1 0", "1.0 1.0.0 0", "0.9 0.10 0", "0.9.1 0.9.1 0" }.Select(x => x.Split(' '))) Pastiin("urutan " + x[0] + " lawan " + x[1], Versi.LebihBaru(x[0], x[1]) == (x[2] == "1"));
            Pastiin("nomor versi ini", Regex.IsMatch(versi.Ini, @"^\d+\.\d+\.\d+$"), versi.Ini);

            Pastiin("pas dibuka langsung ngecek dan muncul", await Tunggu(10, () => versi.Baru == "99.0")); await Task.Delay(500);
            Pastiin("pemberitahuannya kelihatan", await Tampak(), await Js("return document.querySelector('#vb').innerText"));
            Pastiin("menu: kebuka halaman rilis", Menu("Unduh versi 99.0", true) && buka.SequenceEqual(new[] { Versi.Halaman })); buka.Clear();
            Pastiin("ngecek lagi besok", Menit() == 1440, Menit().ToString());
            var n = await Rilis("/_log"); await versi.Cek(); await versi.Cek(); Pastiin("belum waktunya: nggak nanya", await Rilis("/_log") == n);
            var lain = new Versi(); Pastiin("dibuka ulang: masih inget, nggak nanya lagi", lain.Baru == "99.0" && lain.Tampil == "99.0" && lain.Berikutnya > DateTime.UtcNow);
            foreach (var t in new[] { "light", "dark" }) { await Js("document.documentElement.dataset.theme='" + t + "';paint();return 1"); await Gambar("versi-" + t); }
            Pastiin("nggak nabrak tulisan lain", await Js("const b=e=>document.querySelector(e).getBoundingClientRect(),a=b('#vb'),s=b('.scene');return a.right<=s.right&&a.top>=s.top&&[...document.querySelectorAll('.hero h2,.hero .big *,.hero #sum')].every(e=>e.getBoundingClientRect().right<=a.left)&&[...document.querySelectorAll('#vb button')].every(e=>e.offsetHeight>=40&&e.offsetWidth>=40)") == "true", await Js("return JSON.stringify(document.querySelector('#vb').getBoundingClientRect())"));
            Pastiin("ngintip jam lain: gantian sama tombol kembali", await Js("v=v>12?7:18;drawDay();const a=document.querySelector('#vb').hidden&&!document.querySelector('#pk').hidden;document.querySelector('#pk').click();return a&&!document.querySelector('#vb').hidden&&document.querySelector('#pk').hidden") == "true");
            web.CoreWebView2.Reload(); await Task.Delay(2000); Pastiin("halaman dimuat ulang: muncul lagi", await Tampak());

            await Js("document.querySelector('#vb [data-k=unduh]').click();return 1"); await Tunggu(3, () => buka.Count > 0);
            Pastiin("Unduh: buka halaman rilis", buka.SequenceEqual(new[] { Versi.Halaman }) && await Tampak(), string.Join(" ", buka));
            await Js("document.querySelector('#vb [data-k=nantiVersi]').click();return 1"); await Tunggu(3, () => versi.Tampil == ""); await Task.Delay(200);
            Pastiin("Nanti: ilang", !await Tampak() && versi.Tampil == ""); Pastiin("Nanti: di menu tetap ada", Menu("Unduh versi 99.0"));
            Pastiin("Nanti: kesimpen", new Versi().Tampil == "" && new Versi().Baru == "99.0");
            versi.TundaSejak(DateTime.UtcNow.AddDays(-6.9)); await versi.Cek(); await Task.Delay(150); Pastiin("Nanti: belum seminggu", !await Tampak());
            versi.TundaSejak(DateTime.UtcNow.AddDays(-7.1)); await versi.Cek(); await Task.Delay(150); Pastiin("Nanti: seminggu kemudian muncul lagi", await Tampak());
            versi.Tunda(); await Rilis("/_versi/v99.1"); await Ulang(); Pastiin("Nanti: ada yang lebih baru lagi, langsung muncul", await Tampak() && versi.Baru == "99.1");

            await Rilis("/_versi/v0.1");
            foreach (var x in new[] { "mati 60", "404 60", "500 60", "wifi 60", "wifi2 60", "luar 60", "muter 60", "429 120" }.Select(x => x.Split(' '))) { await Rilis("/_mode/" + x[0]); await Ulang(); Pastiin(x[0] + ": yang udah ketahuan tetap, nyoba lagi " + x[1] + " menit", versi.Baru == "99.1" && Menit() == int.Parse(x[1]), versi.Baru + " " + Menit()); }
            await Rilis("/_mode/mati"); await Ulang(); await Rilis("/_mode/biasa"); await Rilis("/_versi/v99.2"); Sambung(false); Sambung(true);
            Pastiin("internet balik: dicoba lagi sendiri", await Tunggu(5, () => versi.Baru == "99.2"));
            await Rilis("/_mode/pindah"); await Rilis("/_versi/v99.3"); await Ulang(); Pastiin("repo ganti nama: tetap ngikut", versi.Baru == "99.3" && Menit() == 1440);
            await Rilis("/_mode/biasa");
            foreach (var t in new[] { "terbaru", "v1", "v99.0-beta", "v9999999999999999999.0", "v1.2%3Cimg%3E" }) { await Rilis("/_versi/" + t); await Ulang(); Pastiin("tag aneh " + t + " dicuekin", versi.Baru == "99.3" && Menit() == 60, versi.Baru); }
            foreach (var t in new[] { "v" + versi.Ini, versi.Ini, "v0.1" }) { await Rilis("/_versi/" + t); await Ulang(); Pastiin(t + ": nggak lebih baru, ilang", !await Tampak() && versi.Baru == null && !Menu("Unduh versi")); }
        }

        async Task UjiSix()
        {
            await Js("window.TT=async()=>{const t=Date.now();while(vis!==v&&Date.now()-t<5000)await new Promise(r=>setTimeout(r,20))};return 1");
            Task<Bacaan> Fx(string apa, string f, string a) => six.Baca(apa, File.ReadAllText(Path.Combine(fx, "fx-" + f + ".html")), a);
            // 1. pembaca lawan halaman SIX rekaman
            Pastiin("baca home", (await Fx("home", "home", "")).nim == "18299999"); Pastiin("baca home dosen", (await Fx("home", "report-lecturer-home-home", "")).galat == "bukanMahasiswa");
            var st = await Fx("status", "statusmhs", "18299999"); Pastiin("baca status", st.sid == "2021000001" && st.term == "2026-1"); Pastiin("status NIM lain ditolak", (await Fx("status", "statusmhs", "999")).galat == "berubah");
            var j1 = await Fx("jadwal", "kelas-jadwal-mahasiswa-2021000001", "202610"); Pastiin("baca jadwal Oktober", j1.kelas?.Count == 22 && j1.gagal.Count == 0 && j1.kelas.All(k => k.id != "") && j1.tab.Count == 6);
            var j2 = await Fx("jadwal", "report-unlinked-class-kelas-jadwal-mahasiswa-2021000001-bulan-202611", "202611"); Pastiin("baca jadwal November", j2.kelas?.Count == 51 && j2.kelas.Count(k => k.id == "") == 5);

            // 2. login
            var S = Six.Asal; Pastiin("belum ada akun", six.Akun == null, await KiriW()); await Gambar("six-belum");
            await Server(S + "/_mode/tolak");
            await Js("document.querySelector('[data-k=login]').click();return 1");
            Pastiin("jendela login", await Tunggu(10, () => login.Jendela?.Visible == true));
            Pastiin("halaman /login", await TekanM(login)); await Tunggu(5, () => login.Web?.CoreWebView2?.Source.EndsWith("/ms") == true); Pastiin("halaman Microsoft tiruan", await TekanM(login));
            await Server(S + "/_mode/biasa");
            Pastiin("login beres", await Tunggu(10, () => login.Jendela == null && six.Akun != null));
            Pastiin("jadwal datang", await Tunggu(20, () => !six.Sibuk && six.Jadwal.bulan.Count > 0) && six.Pesan == "", six.Pesan);
            // tes Edunex jalan bareng dan bisa ngerebut jendela aktif, jadi fokus halamannya dipastiin lewat DevTools
            await web.CoreWebView2.CallDevToolsProtocolMethodAsync("Emulation.setFocusEmulationEnabled", "{\"enabled\":true}");
            var garis = await Js("const g=()=>{const e=$('sc'),s=getComputedStyle(e);return e.matches(':focus-visible')+' '+s.outlineStyle+' '+(s.boxShadow!=='none')};$('sc').focus();const a=document.documentElement.classList.contains('tombol')+' '+g();dispatchEvent(new KeyboardEvent('keydown',{key:'Tab'}));const b=g();dispatchEvent(new Event('pointerdown'));return a+' | '+b+' | '+g()");
            await web.CoreWebView2.CallDevToolsProtocolMethodAsync("Emulation.setFocusEmulationEnabled", "{\"enabled\":false}");
            Pastiin("garis fokus cuma pas pakai keyboard", garis == "false true none false | true solid true | true none false", garis);
            var hari = await KiriW(); Pastiin("hari ini", hari.Contains("7602") && hari.Contains("Fisika Dasar IIA"), hari); await Gambar("six-hari-ini");
            var harap = new[] { "", "Tidak ada kelas", "Kimia Dasar IIA", "TVST C", "Ada 1 kelas yang tidak terbaca", "Komunikasi Pemasaran", "Tidak ada kelas" };
            for (var h = 1; h <= 6; h++) { await Js("document.querySelector('[data-d=\"" + h + "\"]').click();return 1"); var x = await KiriW(); Pastiin("hari " + h, x.Contains(harap[h]) || x.Contains("SIX belum menampilkan"), x); if (h == 2) await Gambar("six-hari-2"); }
            Pastiin("nggak bisa disusupi", await Js("return String(window.bobol)+document.querySelectorAll('img').length") == "undefined0");
            Pastiin("isi tanpa NIM dan kunci", !six.Isi.Contains("18299999") && !six.Isi.Contains("khongguan"));
            Pastiin("kunci di disk nggak polos", File.Exists(Path.Combine(Simpanan.Folder, "six.kunci")) && !Polos("abc123") && !Polos("18299999"));
            Pastiin("dibuka ulang tetap login", Kunci.Baca("six")?.nim == "18299999" && new Six().Akun != null && new Six().Jadwal.kelas.Count == six.Jadwal.kelas.Count);

            // 3. keadaan jelek: jadwal lama harus tetap ada
            var n0 = six.Jadwal.kelas.Count;
            foreach (var m in new[] { "500 offline", "wifi offline", "wifi2 offline", "potong offline", "datainduk dataInduk", "berubah berubah", "429 jeda", "habis habis" }.Select(x => x.Split(' ')))
            {
                await Server(S + "/_mode/" + m[0]); six.Berikutnya = DateTime.MinValue; await six.Perbarui();
                Pastiin("mode " + m[0], six.Pesan == m[1] && six.Jadwal.kelas.Count == n0 && (six.Akun != null) == (m[0] != "habis"), six.Pesan + " | " + await Js("return document.querySelector('#cls .ft').innerText"));
                if (m[0] != "429") continue;
                var n = (await Server(S + "/_log")).Length; await six.Perbarui(); Pastiin("429 ditahan", (await Server(S + "/_log")).Length == n && (six.Berikutnya - DateTime.UtcNow).TotalMinutes > 13);
                six.Berikutnya = DateTime.MinValue; await Server(S + "/_mode/biasa"); await six.Perbarui(); Pastiin("pulih", six.Pesan == "");
            }
            await Gambar("six-habis"); Pastiin("kunci dibuang pas sesi habis", Kunci.Baca("six") == null);
            await Server(S + "/_mode/dosen"); await six.Masuk("khongguan=abc123"); Pastiin("mode dosen", six.Pesan == "bukanMahasiswa");
            six.Keluar(); Pastiin("keluar bersih", six.Akun == null && !File.Exists(Path.Combine(Simpanan.Folder, "six.kunci")) && !File.Exists(Path.Combine(Simpanan.Folder, "jadwal.json")), await KiriW());

            // 4. yang dikirim ke server
            var log = ((object[])Json.Bebas(await Server(S + "/_log"))).Cast<object[]>().ToList();
            Pastiin("cuma GET", log.All(x => (string)x[0] == "GET"), log.Count + " permintaan");
            var semua = log.Where(x => ((string)x[4]).StartsWith("WidgetKuliah/")).ToList();
            var app = semua.Where(x => (string)x[1] != "/login").ToList();   // /login = Edunex ngecek internetnya nyala
            Pastiin("cek internet tanpa kuki", semua.Where(x => (string)x[1] == "/login").All(x => (string)x[3] == "")); var sela = app.Zip(app.Skip(1), (a, b) => Convert.ToDouble(b[2]) - Convert.ToDouble(a[2])).ToList();
            Pastiin("jarak minimal 2 detik", sela.Count > 10 && sela.Min() >= 1.98, sela.Min().ToString("0.00")); Pastiin("cuma kuki SIX yang dibawa", app.All(x => (string)x[3] == "khongguan=abc123"), string.Join(" ", app.Where(x => (string)x[3] != "khongguan=abc123").Select(x => x[1] + "=" + x[3])));
        }

        /// Tandai hadir lawan SIX tiruan yang tombolnya ngirim formulir beneran.
        async Task UjiHadir(string bagian)
        {
            const string id = "2194341"; var S = Six.Asal;
            Task<string> Hd() => Js("return (document.querySelector('.hd')?.innerText||'-').replace(/\\n+/g,' / ')");
            async Task Baca() { foreach (var h in six.Hadir.Values) h.dicek = 0; await six.CekHadir(); }
            async Task Tombol(string t) { await Server(S + "/_tombol/" + t); six.KosonginHadir(); await Baca(); }
            Task P(string p) => Js("document.querySelector('[data-p=" + p + "]').click();return 1");
            Task<string> Tekan() => Server(S + "/_tekan");
            string K() => six.Hadir.TryGetValue(id, out var h) ? h.keadaan : "-";
            async Task Ya() { await P("tanya"); await P("ya"); await Tunggu(3, () => six.NgurusHadir); await Tunggu(60, () => !six.NgurusHadir); }
            six.Sambungan.Jeda = 0.3;   // jarak 2 detiknya dites di UjiSix
            six.Jendela.Tanya = (t, _) => { Pastiin("nggak ada pertanyaan dadakan", false, t); return false; };
            await six.Masuk("khongguan=abc123"); await Tunggu(20, () => !six.Sibuk && !six.NgurusHadir);
            Pastiin("jadwal siap", six.LagiJalan.Select(k => k.id).SequenceEqual(new[] { id }), six.Pesan);
            async Task Pasang(string jam) { await Server(S + "/_jam/" + jam); await six.Perbarui(); }
            if (bagian == "hadir3")
            {
                await Tombol("buka"); await Ya(); Pastiin("tulisan yang sama di tempat lain nggak kepencet", K() == "beres" && await Tekan() == "1", await Hd());
                await Tombol("buka"); await Server(S + "/_lambat/1"); var ngecek = Baca(); await Tunggu(2, () => six.NgurusHadir); await P("tanya"); await P("ya"); await ngecek;
                Pastiin("dipencet pas lagi ngecek: tetap dijalanin", await Tunggu(25, () => K() == "beres") && await Tekan() == "1", await Hd()); await Server(S + "/_lambat/0");
                await Tombol("telat"); await Server(S + "/_hitung"); await Ya(); Pastiin("hitungan nambah sebelum dipencet: nggak dianggap berhasil", K() == "ragu", await Hd());
                await Pasang("lewat"); await P("six"); await Tunggu(15, () => six.Jendela.Jendela?.Visible == true); await Task.Delay(1500); await Server(S + "/_hitung"); six.Jendela.Tutup(); Pastiin("dicek lagi setelah jendela SIX ditutup, walau kelasnya udah lewat", await Tunggu(15, () => K() == "beres"), await Hd());
                await Pasang("jalan"); await Tombol("buka"); await Pasang("lewat"); await six.CekHadir(); Pastiin("kelas udah lewat: tombolnya ilang", await Hd() == "-", await Hd()); await Pasang("jalan");
                await Tombol("buka"); Pastiin("jendela SIX bisa dibuka", await six.BukaKelas(id)); await Task.Delay(1500); six.Jendela.Tutup(); await Tunggu(3, () => six.NgurusHadir); await Tunggu(20, () => !six.NgurusHadir); Pastiin("cuma dilihat: tombolnya masih ada", K() == "buka", K());
                six.Jendela.Tanya = (_, __) => { var a = Stopwatch.StartNew(); while (a.Elapsed.TotalSeconds < 17) { Application.DoEvents(); System.Threading.Thread.Sleep(20); } return true; };
                await Tombol("tanya"); await Ya(); Pastiin("SIX nanya, lu jawabnya lama: tetap jalan", K() == "beres" && await Tekan() == "1", await Hd()); six.Jendela.Tanya = (_, __) => true;
                await Tombol("buka"); await Server(S + "/_mode/429"); await Baca(); var n = (await Server(S + "/_log")).Length; await Ya(); Pastiin("SIX minta jeda: nggak ditembus tombolnya", (await Server(S + "/_log")).Length == n && (await Hd()).Contains("jeda"), await Hd()); await Server(S + "/_mode/biasa");
            }
            else if (bagian == "hadir4")
            {
                foreach (var t in new[] { 200, 800, 1600, 2600 })
                {
                    if (six.Akun == null) { await six.Masuk("khongguan=abc123"); await Tunggu(15, () => !six.Sibuk); }
                    await Tombol("buka"); await Server(S + "/_lambat/0.4"); await P("tanya"); await P("ya"); await Tunggu(3, () => six.NgurusHadir); await Task.Delay(t); six.Keluar(); await Tunggu(40, () => !six.NgurusHadir); await Server(S + "/_lambat/0");
                    Pastiin("keluar " + t + " ms setelah mencet: nggak mati, catatannya bersih", six.Hadir.Count == 0 && six.Akun == null && !File.Exists(Path.Combine(Simpanan.Folder, "hadir.json")));
                }
                await six.Masuk("khongguan=abc123"); await Tombol("tutup");
            }
            else if (bagian == "hadir1")
            {
                await Tombol("tutup"); Pastiin("tombol belum dibuka: nggak ada apa-apa", await Hd() == "-", K());
                await Tombol("mati"); Pastiin("tombol dimatiin SIX: nggak ditampilin", await Hd() == "-", K());
                await Tombol("buka"); Pastiin("tombol nyala: muncul", (await Hd()).Contains("Tandai hadir"), K()); await Gambar("hadir-buka");
                await Baca(); await Baca(); Pastiin("nggak pernah mencet sendiri", await Tekan() == "0");
                await P("tanya"); Pastiin("ditanya dulu", (await Hd()).Contains("memang hadir di kelas")); await Gambar("hadir-tanya");
                await P("batal"); Pastiin("batal: nggak ada yang dikirim", await Tekan() == "0" && K() == "buka");
                await P("tanya"); await P("ya"); Pastiin("lagi nandain", (await Hd()).Contains("Menandai kehadiran")); await Tunggu(3, () => six.NgurusHadir);
                await six.Tandai(id); await six.Tandai(id);   // dipencet lagi pas masih jalan
                await Tunggu(60, () => !six.NgurusHadir);
                Pastiin("kecatet", K() == "beres" && (await Hd()).Contains("Sudah tercatat di SIX"), await Hd()); Pastiin("kekirim sekali doang", await Tekan() == "1", await Tekan()); await Gambar("hadir-beres");
                await six.Tandai(id); Pastiin("yang udah hadir nggak bisa dipencet lagi", await Tekan() == "1");
                Pastiin("dibuka ulang tetap kecatet", new Six().Hadir[id].keadaan == "beres"); Pastiin("jendelanya ditutup", six.Jendela.Web == null);
                await Tombol("telat"); await Ya(); Pastiin("hitungan belum nambah: nggak ngaku berhasil", K() == "ragu" && (await Hd()).Contains("belum bertambah"), await Hd()); await Gambar("hadir-ragu");
                Pastiin("yang ragu nggak dipencet ulang", await Tekan() == "1"); await Server(S + "/_hitung"); await Baca(); Pastiin("hitungannya nambah belakangan", K() == "beres");
            }
            else
            {
                var pesan = ""; six.Jendela.Tanya = (t, _) => { pesan = t; return false; };
                await Tombol("tanya"); await Ya(); Pastiin("SIX nanya, dijawab batal", await Tekan() == "0" && K() == "buka" && pesan == "Yakin hadir?", pesan + " " + await Hd());
                six.Jendela.Tanya = (_, __) => true; await Ya(); Pastiin("SIX nanya, dijawab lanjut", K() == "beres" && await Tekan() == "1", K());
                await Tombol("tolak"); await Ya(); Pastiin("SIX nggak nyatet: dibilang belum berhasil", K() == "buka" && (await Hd()).Contains("Belum berhasil"), await Hd());
                await Server(S + "/_tombol/asing"); await Ya(); Pastiin("SIX minta yang lain: ragu", K() == "ragu", await Hd());
                await P("six"); Pastiin("jendela SIX kebuka", await Tunggu(10, () => six.Jendela.Jendela?.Visible == true && six.Jendela.Jendela.Left > -1000), six.Jendela.Jendela?.Text);
                for (var i = 0; i < 200; i++) { try { if (six.Jendela.Web?.CoreWebView2 != null && await six.Jendela.Web.CoreWebView2.ExecuteScriptAsync("!!document.querySelector('#kode')&&!document.querySelector('#kode').click()") == "true") break; } catch (Exception e) when (e is InvalidOperationException || e is COMException) { } await Task.Delay(50); }
                await Task.Delay(2000); six.Jendela.Tutup(); Pastiin("diberesin di jendela SIX: kecatet", await Tunggu(20, () => K() == "beres"), K());
                await Tombol("buka"); await Server(S + "/_mode/500"); await Ya(); Pastiin("SIX mati: belum ada yang dipencet", K() == "buka" && await Tekan() == "0", await Hd());
                await Server(S + "/_mode/habis"); await Ya(); Pastiin("sesi habis: diminta login lagi", six.Pesan == "habis" && six.Akun == null && await Tekan() == "0", six.Pesan);
                await Server(S + "/_mode/biasa"); await six.Masuk("khongguan=abc123"); await Tombol("buka"); await Server(S + "/_mode/429"); await Baca();
                var n = (await Server(S + "/_log")).Length; await Baca(); Pastiin("SIX minta jeda: berhenti nanya", six.Pesan == "jeda" && (await Server(S + "/_log")).Length == n, six.Pesan);
            }
            Pastiin("isi tanpa NIM dan kunci", !six.Isi.Contains("18299999") && !six.Isi.Contains("khongguan"));
            six.Keluar(); Pastiin("keluar: catatannya bersih", six.Hadir.Count == 0 && !File.Exists(Path.Combine(Simpanan.Folder, "hadir.json")));
        }

        /// Ngumpulin tugas dari formulirnya, lawan Edunex tiruan yang bisa gagal di tiap langkah. File-nya dipasang lewat DevTools, sama kayak hasil milih file.
        async Task UjiKacau()
        {
            var biji = (int)(DateTime.Now.Ticks % 100000); var r = new Random(biji); Cetak("biji " + biji); var S = Six.Asal; var E = Edunex.Api;
            foreach (var d in new[] { "", "{", "null", "[]", "{\"2194341\":null}", "{\"kelas\":null,\"tugas\":null}", "\0\u0001" })
            { foreach (var k in new[] { "hadir", "jadwal", "tugas", "dibuang", "setelan" }) File.WriteAllText(Path.Combine(Simpanan.Folder, k + ".json"), d); foreach (var k in new[] { "six", "edunex" }) File.WriteAllText(Path.Combine(Simpanan.Folder, k + ".kunci"), d); Simpanan.Baca<Setelan>("setelan"); var s = new Six(); var e = new Edunex(); var x = s.Isi + e.Isi + s.LagiJalan.Count; }
            foreach (var k in new[] { "six", "edunex" }) File.Delete(Path.Combine(Simpanan.Folder, k + ".kunci"));
            foreach (var k in new[] { "hadir", "jadwal", "tugas", "dibuang", "setelan" }) File.Delete(Path.Combine(Simpanan.Folder, k + ".json"));
            Pastiin("simpanan rusak: tetap kebuka", true);
            six.Sambungan.Jeda = edunex.Sambungan.Jeda = 0.02; six.Sambungan.Batas = edunex.Sambungan.Batas = 2; six.Jendela.Tanya = (_, __) => r.Next(2) == 0;
            var f = Path.Combine(hasil, "kacau.pdf"); File.WriteAllBytes(f, new byte[9000]);
            var tugas = new List<Task>(); var ky = 0; var langkah = 0; var jam3 = Stopwatch.StartNew(); const string id = "2194341";
            await Server(S + "/_tombol/buka"); await six.Masuk("khongguan=abc123"); await Server(E + "/_mode/biasa"); await edunex.Masuk("aaa.bbb.ccc");
            await Js("window.errs=[];addEventListener('error',e=>errs.push(e.message+' '+e.lineno));return 1");
            while (jam3.Elapsed.TotalSeconds < 40)
            {
                langkah++;
                switch (r.Next(19))
                {
                    case 0: six.Keluar(); break;
                    case 1: case 2: tugas.Add(six.Masuk("khongguan=abc123")); break;
                    case 3: tugas.Add(edunex.Keluar()); break;
                    case 4: case 5: tugas.Add(edunex.Masuk(r.Next(3) == 0 ? "xxx.yyy.zzz" : "aaa.bbb.ccc")); break;
                    case 6: await Server(S + "/_mode/" + new[] { "biasa", "500", "429", "habis", "wifi", "potong" }[r.Next(6)]); six.Berikutnya = DateTime.MinValue; break;
                    case 7: await Server(E + "/_mode/" + new[] { "biasa", "500", "429", "401", "wifi", "potong", "satu" }[r.Next(7)]); edunex.Berikutnya = DateTime.MinValue; break;
                    case 8: await Server(E + "/_gagal/" + new[] { "", "sas", "unggah", "draf", "drafputus", "kirim", "kirimputus", "bohong", "tolak", "tandatangan" }[r.Next(10)]); break;
                    case 9: await Server(S + "/_mode/biasa"); await Server(E + "/_mode/biasa"); await Server(E + "/_gagal/"); six.Berikutnya = edunex.Berikutnya = DateTime.MinValue; break;
                    case 10: foreach (var h in six.Hadir.Values) h.dicek = 0; Cek(); tugas.Add(six.CekHadir()); break;
                    case 11: await Server(S + "/_tombol/" + new[] { "buka", "tanya", "asing", "telat", "tolak" }[r.Next(5)]); break;
                    case 12: tugas.Add(six.BukaKelas(id)); break;
                    case 13: six.Jendela.Tutup(); break;
                    case 14: if (await Js("const b=document.querySelector('[data-p=tanya]');if(b){b.click();const y=document.querySelector('[data-p=ya]');if(y){y.click();return 1}}return 0") == "1") ky++; break;
                    case 15: Sambung(false); Sambung(true); break;
                    case 16: case 17:
                        await Js("if(F.step==='send')return 0;if(open>=0)A.back();const b=[...document.querySelectorAll('[data-t]')];if(!b.length)return 0;b[" + r.Next(50) + "%b.length].click();return 1");
                        if (r.Next(3) > 0) await Taruh(f);
                        await Js("if(!document.querySelector('[data-a=ask]'))return 0;if(!$('txt').readOnly){$('txt').value='isi " + langkah + "';$('txt').oninput({target:$('txt')})}document.querySelector('[data-a=ask]').click();const y=document.querySelector('[data-a=yes]');if(y&&" + r.Next(5) + ")y.click();return 1"); break;
                    default: await Js("if(F.step!=='send'&&open>=0)A.back();return 1"); break;
                }
                var err = await Js("return errs.splice(0).join('; ')"); if (err != "") Pastiin("galat di halaman", false, err);
                await Task.Delay(r.Next(140));
            }
            Pastiin(langkah + " langkah acak tanpa mati", true);
            await Server(S + "/_mode/biasa"); await Server(E + "/_mode/biasa"); await Server(E + "/_gagal/"); six.Jendela.Tanya = (_, __) => true;
            await Task.WhenAny(Task.WhenAll(tugas), Task.Delay(30000)); six.Jendela.Tutup();
            Pastiin("nggak ada yang nyangkut", await Tunggu(30, () => !six.NgurusHadir && six.Nandain == null && !six.Sibuk && !edunex.Ngirim && !edunex.Sibuk), six.NgurusHadir + " " + six.Nandain + " " + six.Sibuk + " " + edunex.Ngirim + " " + edunex.Sibuk);
            Pastiin("nggak ada kerjaan yang gagal diam-diam", tugas.All(t => t.IsCompleted && !t.IsFaulted), string.Join("; ", tugas.Where(t => t.IsFaulted).Select(t => t.Exception.InnerException.Message).Distinct()));
            six.Keluar(); await Server(S + "/_tombol/buka"); await six.Masuk("khongguan=abc123"); await Tunggu(10, () => !six.Sibuk); await six.CekHadir(); await six.Tandai(id); Pastiin("tandai hadir masih jalan", six.Hadir.TryGetValue(id, out var hd) && hd.keadaan == "beres", six.Pesan);
            await edunex.Keluar(); await Tunggu(5, () => !edunex.Sibuk); await edunex.Masuk("aaa.bbb.ccc"); Pastiin("daftar tugas masih jalan", edunex.Daftar.tugas.Count == 13, edunex.Pesan);
            var semua = ((object[])Json.Bebas(await Server(E + "/_semua"))).Cast<object[]>().ToDictionary(x => (string)x[0], x => ((object[])x[1]).Cast<Dictionary<string, object>>().ToList());
            Pastiin("nggak ada jawaban dobel", semua.Count == 13 && semua.Values.All(x => x.Count <= 1));
            Pastiin("nggak ada file dobel", semua.Values.SelectMany(x => x).All(j => { var n = ((object[])j["files"]).Cast<Dictionary<string, object>>().Select(x => (string)x["name"]).ToList(); return n.Distinct().Count() == n.Count; }));
            Pastiin("tugas kelompok, yang ditutup, dan yang belum dibuka nggak kesentuh", new[] { "3", "8", "11", "12" }.All(x => semua[x].Count == 0));
            var kena = ((object[])Json.Bebas(await Server(S + "/_log"))).Cast<object[]>().Count(x => (string)x[0] == "POST"); Pastiin("SIX nggak pernah kepencet lebih dari yang lu pencet", kena >= 1 && kena <= ky + 1, kena + " kepencet, " + (ky + 1) + " dipencet");
            Cetak("terkumpul " + semua.Values.SelectMany(x => x).Count(j => Convert.ToInt32(j["is_sent"]) == 1));
            six.Keluar(); await edunex.Keluar();
        }

        async Task Taruh(params string[] f)
        {
            var c = web.CoreWebView2; var d = (Dictionary<string, object>)Json.Bebas(await c.CallDevToolsProtocolMethodAsync("DOM.getDocument", "{}"));
            var q = (Dictionary<string, object>)Json.Bebas(await c.CallDevToolsProtocolMethodAsync("DOM.querySelector", Json.Tulis(new { nodeId = ((Dictionary<string, object>)d["root"])["nodeId"], selector = "#pick" })));
            await c.CallDevToolsProtocolMethodAsync("DOM.setFileInputFiles", Json.Tulis(new { nodeId = q["nodeId"], files = f })); await Task.Delay(150);
        }

        async Task UjiKumpul(bool kedua)
        {
            var S = Edunex.Api; var dir = Path.Combine(hasil, "berkas"); Directory.CreateDirectory(dir);
            string B(string nama, int n = 5000) { var f = Path.Combine(dir, nama); File.WriteAllBytes(f, Enumerable.Repeat((byte)65, n).ToArray()); return f; }
            Task<string> F() => Js("return (document.querySelector('.form')?.innerText||'-').replace(/\\n+/g,' / ')");
            Task Buka(int id) => Js("if(open>=0)A.back();document.querySelector(`[data-t=\"${T.findIndex(t=>t[9]===" + id + ")}\"]`).click();return 1");
            Task Teks(string s) => Js("$('txt').value=" + Json.Tulis(s) + ";$('txt').oninput({target:$('txt')});return 1");
            async Task Kirimin() { await Js("document.querySelector('[data-a=ask]').click();document.querySelector('[data-a=yes]')?.click();return 1"); await Tunggu(1.5, () => edunex.Ngirim); await Tunggu(30, () => !edunex.Ngirim); await Task.Delay(100); await Tunggu(10, () => !edunex.Sibuk && !edunex.Ngirim); await Task.Delay(150); }
            async Task<List<object[]>> Masuk() => ((object[])Json.Bebas(await Server(S + "/_kirim"))).Cast<object[]>().ToList();
            string Jejak(List<object[]> l) => string.Join(", ", l.Select(x => x[0] + " " + System.Text.RegularExpressions.Regex.Replace((string)x[1], @"\d{3,}|/simpan/.*", "#")));
            async Task<List<Dictionary<string, object>>> Jawab(int id) => ((object[])((Dictionary<string, object>)Json.Bebas(await Server(S + "/_tugas/" + id)))["answers"]).Cast<Dictionary<string, object>>().ToList();
            async Task<bool> Terkumpul(int id) => (await Jawab(id)).Any(j => Convert.ToInt32(j["is_sent"]) == 1);
            List<string> Nama(Dictionary<string, object> j) => ((object[])j["files"]).Cast<Dictionary<string, object>>().Select(x => (string)x["name"]).ToList();
            async Task Pas(string n) => Pastiin("tombolnya kelihatan tanpa digulir: " + n, await Js("const c=document.querySelector('.form').getBoundingClientRect(),e=[...document.querySelectorAll('.aksi *')].map(x=>x.getBoundingClientRect());return e.length>0&&e.every(r=>r.bottom<=c.bottom+1&&r.top>=c.top-1&&r.right<=c.right+1)") == "true");

            edunex.Sambungan.Jeda = 0.03; edunex.Sambungan.Batas = 4;
            await Server(S + "/_mode/biasa"); await Tunggu(40, () => !edunex.Sibuk); await edunex.Masuk("aaa.bbb.ccc"); Pastiin("daftar siap", edunex.Daftar.tugas.Count == 13, edunex.Pesan);
            if (kedua)
            {
                async Task Siap() { await Tunggu(10, () => !edunex.Sibuk && !edunex.Ngirim); edunex.Berikutnya = DateTime.MinValue; await edunex.Perbarui(); await Task.Delay(150); }
                Task Gagal(string g) => Server(S + "/_gagal/" + g);
                Task Pencet() => Js("document.querySelector('[data-a=ask]').click();document.querySelector('[data-a=yes]').click();return 1");
                bool Nulis(List<object[]> z) => z.Any(x => ((string)x[1]).Contains("answers"));
                await Js("window.errs=[];addEventListener('error',e=>errs.push(e.message));return 1");
                var k = new List<object[]>(); string g2;
                await Buka(1); await Taruh(B("Punya akun lama.pdf")); await Teks("Terlampir"); await Gagal("lambat"); await Pencet(); await Tunggu(3, () => edunex.Ngirim);
                for (var i = 0; i < 60; i++) { k.AddRange(await Masuk()); if (k.Any(x => (string)x[0] == "PUT")) break; await Task.Delay(50); }
                await Task.Delay(300); await edunex.Keluar(); await edunex.Masuk("xxx.yyy.zzz"); await Tunggu(20, () => !edunex.Ngirim);
                k = await Masuk(); Pastiin("ganti akun di tengah: file akun lama nggak kekirim ke akun baru", (await Jawab(1)).Count == 0 && !Nulis(k), Jejak(k));
                await Gagal(""); await Tunggu(10, () => !edunex.Sibuk); await edunex.Keluar(); await edunex.Masuk("aaa.bbb.ccc"); await Siap();
                await Buka(1); await Taruh(B("Laporan.pdf")); await Teks("Terlampir"); await Gagal("tandatangan"); await Kirimin(); g2 = await F(); Pastiin("tautan file berubah tiap dibaca: tetap dikenali", await Terkumpul(1) && g2.Contains("Terkumpul"), g2); await Gagal("");
                await Siap(); await Buka(2); await Taruh(B("Versi baru.pdf")); await Teks("Terlampir"); await Server(S + "/_serah/2"); await Masuk(); await Kirimin(); g2 = await F(); Pastiin("udah terkumpul pakai file lain: dibilang file ini nggak dikirim", g2.Contains("tidak ikut dikirim") && (await Masuk()).Count == 0, g2); await Gambar("kumpul-keduluan"); await Pas("keduluan");
                await Buka(5); await Taruh(B("Telat.zip")); await Teks("Maaf telat"); await Gagal("hilang2"); await Kirimin(); await Gagal(""); await Server(S + "/_mode/biasa"); await Siap(); await Kirimin(); var j5 = await Jawab(5); Pastiin("dicoba lagi setelah putus: file-nya nggak dobel", await Terkumpul(5) && Nama(j5[0]).Count == 1, string.Join(", ", Nama(j5[0])));
                await Server(S + "/_aneh/6"); await Buka(6); await Taruh(B("Bab.pdf")); await Teks("Isi"); await Masuk(); await Kirimin(); g2 = await F(); k = await Masuk(); Pastiin("daftar file di draf nggak kebaca: berhenti, nggak nimpa", !Nulis(k) && g2.Contains("Belum ada yang dikumpulkan"), Jejak(k) + " " + g2);
                await Server(S + "/_gambar/7"); await Siap(); await Buka(7); Pastiin("draf bergambar: teksnya nggak bisa keubah dari widget", await Js("return $('txt').readOnly&&document.querySelector('.form').innerText.includes('web Edunex')") == "true"); await Gambar("kumpul-bergambar");
                await Gagal("sesudah"); await Kirimin(); Pastiin("draf bergambar dikumpulin utuh", await Terkumpul(7) && ((string)(await Jawab(7))[0]["answer"]).Contains("<img"));
                await Js("A.back();return 1"); g2 = await Js("return T.find(t=>t[9]===7)?.[4]"); Pastiin("udah terkumpul tapi daftarnya gagal diperbarui: tetap ditandain terkumpul", g2 == "ok", g2); await Gagal(""); await Server(S + "/_mode/biasa"); await Siap();
                await Buka(9); await Taruh(B("Kuis.pdf")); await Teks("Terlampir"); await Gagal("kosongin"); await Kirimin(); g2 = await F(); Pastiin("terkumpul tapi file-nya nggak ada: dikasih tahu", g2.Contains("file tidak terlihat"), g2); await Gagal("");
                await Buka(4); await Js("const d=new DataTransfer();d.items.add(new File(['a'],'a.pdf'));d.items.add(new File(['b'],'b.pdf'));document.querySelector('.drop').dispatchEvent(new DragEvent('drop',{dataTransfer:d,bubbles:true,cancelable:true}));return 1"); g2 = await F(); Pastiin("dua file sekaligus: dikasih tahu", g2.Contains("satu file"), g2);
                var u = B("Diedit.pdf"); await Taruh(u); await Teks("x"); File.SetLastWriteTime(u, DateTime.Now.AddMinutes(1)); await Masuk(); await Kirimin(); g2 = await F(); k = await Masuk(); Pastiin("file-nya diedit setelah dipilih: diminta pilih lagi", g2.Contains("berubah") && k.Count == 0, Jejak(k) + " " + g2);
                await Taruh(B("Empat.pdf")); await Gagal("kirim"); await Kirimin(); await Taruh(B("Empat.pdf", 7000)); g2 = await F(); Pastiin("naruh file bernama sama: yang lama dilepas, dan kelihatan", g2.Contains("Tidak ikut dikumpulkan"), g2);
                await Gagal("lambat"); await Js("window.HK=[];const h=hasilKumpul;window.hasilKumpul=x=>{HK.push(x);h(x)};return 1"); await Pencet(); await Tunggu(3, () => edunex.Ngirim);
                await Kumpulin(new Dictionary<string, object> { ["id"] = 6, ["lepas"] = new object[0], ["tanda"] = "", ["teks"] = "x" }, null); await Task.Delay(100); g2 = await Js("return HK.filter(x=>x.id===6).map(x=>x.hasil).join()"); Pastiin("tugas lain pas masih ngirim: ditolak dengan kabar", g2 == "gagal", g2);
                await Tunggu(20, () => !edunex.Ngirim); await Siap(); Pastiin("yang lagi dikirim tetap beres, isinya cuma file yang baru", await Terkumpul(4) && Nama((await Jawab(4))[0]).Count == 1);
                await Js("if(open>=0)A.back();return 1"); await Buka(6); g2 = await Js("U={...U,tugas:[]};A.back();$('pick').onchange({target:{files:[new File([1],'a.pdf')]}});return F.file?'kebawa':'aman'"); Pastiin("milih file setelah formulirnya ketutup: diabaikan", g2 == "aman", g2); g2 = await Js("return errs.join('; ')"); Pastiin("nggak ada galat di halaman", g2 == "", g2);
                return;
            }
            foreach (var x in new[] { new[] { "3", "tugas kelompok" }, new[] { "8", "Belum dapat dikumpulkan" }, new[] { "11", "sudah ditutup" }, new[] { "10", "sudah terkumpul" } })
            { await Buka(int.Parse(x[0])); var g = await F(); Pastiin("tanpa formulir: " + x[1], g.Contains(x[1]) && await Js("return document.querySelectorAll('[data-a=ask],.drop').length") == "0", g); }

            await Buka(1); await Pas("kosong"); await Gambar("kumpul-kosong");
            await Taruh(B("Laporan módul 2.pdf", 3000000)); await Teks("Halo <b>Pak</b> & Bu\nbaris dua\n\nparagraf dua"); await Js("document.querySelector('[data-a=ask]').click();return 1"); await Pas("tanya"); await Gambar("kumpul-tanya");
            Pastiin("sebelum dipastiin nggak ada yang dikirim", (await Masuk()).Count == 0);
            await Js("window.PS=[];const h=hasilKumpul;window.hasilKumpul=x=>{if('persen' in x)PS.push(x.persen);h(x)};document.querySelector('[data-a=no]').click();return 1"); await Kirimin();
            var l = await Masuk(); Pastiin("urutan kirimannya", Jejak(l) == "POST /blob-storage/sas, PUT #, POST /course/task/answers, PATCH /course/task/answers/#, DELETE /blob-storage//task/1/export", Jejak(l));
            if (l.Count == 5)
            {
                Pastiin("kunci sesi nggak ikut ke gudang file", l[1][3] == null && (int)l[1][2] == 3000000 && (string)((Dictionary<string, object>)l[1][4])["x-ms-blob-type"] == "BlockBlob" && (string)((Dictionary<string, object>)l[1][4])["Content-Type"] == "application/pdf");
                var nm = (string)((Dictionary<string, object>)((object[])((Dictionary<string, object>)Json.Bebas((string)l[0][5]))["files"])[0])["fileName"]; Pastiin("alamat simpannya", System.Text.RegularExpressions.Regex.IsMatch(nm, @"^\d{4}/101-Fisika-Dasar-IIA/470899-Modul-2:-Optik-Gelombang/task/9/\d{13}_Laporan-módul-2$"), nm);
                Pastiin("isi kumpulinnya cuma satu tanda", (string)l[3][5] == "{\"data\":{\"attributes\":{\"is_sent\":1}}}", (string)l[3][5]);
            }
            var a = await Jawab(1); Pastiin("jawabannya satu, isinya benar", a.Count == 1 && (string)a[0]["answer"] == "<p>Halo &lt;b&gt;Pak&lt;/b&gt; &amp; Bu<br>baris dua</p><p>paragraf dua</p>" && Nama(a[0]).SequenceEqual(new[] { "Laporan módul 2.pdf" }), (string)a[0]["answer"]);
            var f = await F(); Pastiin("di layar: terkumpul", f.Contains("Terkumpul. Sudah diperiksa ulang"), f); await Gambar("kumpul-beres"); var ps = await Js("return PS.join(' ')"); Pastiin("kemajuannya kelihatan", ps.Contains("100") && ps.EndsWith("-1"), ps);

            await Buka(2); await Taruh(B("Tugas 3.pdf")); await Teks("Terlampir");
            foreach (var x in new[] { new[] { "sas", "tidak merespons" }, new[] { "asing", "Kumpulkan melalui webnya" }, new[] { "unggah", "gagal diunggah" }, new[] { "draf", "Edunex menolak" } })
            { await Server(S + "/_gagal/" + x[0]); await Kirimin(); f = await F(); l = await Masuk(); Pastiin("gagal " + x[0], f.Contains(x[1]) && f.Contains("Tugas 3.pdf") && f.ToLower().Contains("belum ada yang dikumpulkan") && (await Jawab(2)).Count == 0, f); }
            await Pas("gagal"); await Gambar("kumpul-gagal");
            await Server(S + "/_gagal/kirim"); await Kirimin(); f = await F(); Pastiin("gagal pas ngumpulin: dibilang masih draf", f.Contains("tersimpan sebagai draf") && f.Contains("Dari draf kamu di Edunex") && !await Terkumpul(2), f); await Pas("draf"); await Masuk();
            await Server(S + "/_gagal/kirimputus"); await Kirimin(); l = await Masuk(); a = await Jawab(2); f = await F(); Pastiin("jawaban server hilang, tapi masuk", await Terkumpul(2) && f.Contains("Terkumpul") && a.Count == 1 && Nama(a[0]).Count == 1, f); Pastiin("file nggak dikirim dua kali", Jejak(l) == "PATCH /course/task/answers/#, DELETE /blob-storage//task/2/export", Jejak(l));
            await Server(S + "/_gagal/drafputus"); await Buka(5); await Taruh(B("Telat.zip")); await Teks("Maaf telat"); await Kirimin(); a = await Jawab(5); Pastiin("jawaban draf hilang: nggak jadi dobel", a.Count == 1 && await Terkumpul(5), a.Count.ToString());
            await Server(S + "/_gagal/"); await Buka(7); f = await F(); Pastiin("draf dari website kebaca", f.Contains("lama.pdf") && await Js("return $('txt').value") == "Draf lama", f);
            await Server(S + "/_ubah/7"); await Kirimin(); f = await F(); Pastiin("draf berubah di tempat lain: berhenti", f.Contains("baru saja berubah") && !await Terkumpul(7), f); await Masuk();
            await Kirimin(); l = await Masuk(); a = await Jawab(7); Pastiin("draf utuh langsung dikumpulin", await Terkumpul(7) && (string)a[0]["answer"] == "<p>Diubah di web</p>" && Jejak(l).StartsWith("PATCH /course/task/answers/77, DELETE"), Jejak(l));
            await Buka(6); await Taruh(B("Revisi.docx")); await Teks("Udah direvisi"); await Server(S + "/_gagal/bohong"); await Kirimin(); f = await F(); Pastiin("server bilang oke padahal nggak", f.Contains("belum terkumpul") && !await Terkumpul(6), f);
            await Js("document.querySelector('[data-a=lepas]').click();return 1"); await Server(S + "/_gagal/tolak"); await Taruh(B("Revisi 2.docx")); await Kirimin(); f = await F(); a = await Jawab(6); Pastiin("ditolak: draf isinya file baru aja", f.Contains("kode 422") && Nama(a[0]).SequenceEqual(new[] { "Revisi 2.docx" }), f);
            await Server(S + "/_gagal/"); await Kirimin(); Pastiin("dicoba lagi: masuk", await Terkumpul(6));
            await Buka(9); await Teks("Jawaban di sini"); await Kirimin(); Pastiin("tugas tanpa wajib file", await Terkumpul(9));
            await Buka(4); await Teks("x"); await Taruh(B("jahat.exe")); Pastiin("jenis file ditolak", (await F()).Contains("tidak menerima jenis file"));
            var h2 = B("hilang.pdf"); await Taruh(h2); File.Delete(h2); await Masuk(); await Kirimin(); f = await F(); Pastiin("file keburu dihapus", f.Contains("tidak dapat dibaca") && (await Masuk()).Count == 0, f);
            await Taruh(B("ada.pdf")); await Server(S + "/_gagal/hilang"); await Kirimin(); f = await F(); Pastiin("server mati pas dicek ulang: bilang nggak tahu", f.Contains("Pastikan di Edunex"), f);
            await Server(S + "/_gagal/"); await Server(S + "/_mode/biasa"); edunex.Berikutnya = DateTime.MinValue; await edunex.Perbarui(); await Task.Delay(150); f = await F(); Pastiin("server hidup lagi: ketahuan udah masuk", f.Contains("sudah terkumpul"), f);
            Pastiin("nggak bisa disusupi", await Js("return String(window.bobol)+document.querySelectorAll('img').length") == "undefined0"); Pastiin("isi tanpa NIM dan kunci", !edunex.Isi.Contains("18299999") && !edunex.Isi.Contains("aaa.bbb"));
            await edunex.Keluar(); Pastiin("belum login: ditolak", (await edunex.Kumpulin(new Kiriman { Id = 3, Teks = "x" }, _ => { })).hasil == "gagal");
        }

        async Task UjiEdu()
        {
            var S = Edunex.Api;
            foreach (var k in new[] { "92948 2 2", "93409 1 0", "95001 2 1", "95059 0 0", "95326 5 2", "97602 0 0" }.Select(x => x.Split(' ')))
            { var t = Edunex.Baca(Json.Bebas(File.ReadAllText(Path.Combine(fx, "ex-course-tasks.course-id-" + k[0] + ".json"))), int.Parse(k[0]), "M"); Pastiin("rekaman " + k[0], t.Count == int.Parse(k[1]) && t.Count(x => x.terkumpul) == int.Parse(k[2]), t.Count + " " + t.Count(x => x.terkumpul)); }
            var bl = Edunex.Baca(Json.Bebas(File.ReadAllText(Path.Combine(fx, "ex-course-tasks.include-classes-answers.json"))), 1, "M"); Pastiin("rekaman dibalikin", bl.Count == 4 && bl.Where(x => x.balik).Select(x => x.id).SequenceEqual(new[] { 117003 }));
            Pastiin("jam dua bentuk", Edunex.Waktu("2026-09-17T12:00:00+07:00") == Edunex.Waktu("2026-09-17 12:00:00") && Edunex.Waktu("2026-09-17T12:00:00+07:00") == 1789621200000);
            var tolak = false; try { Edunex.Waktu("besok"); } catch (Galat) { tolak = true; } Pastiin("jam rusak ditolak", tolak);

            edunex.Sambungan.Jeda = 0.3; edunex.Sambungan.Batas = 1; edunex.Pembanding = S + "/six/login";
            await Tunggu(40, () => !edunex.Sibuk);
            edunex.Berikutnya = DateTime.MinValue; await edunex.Perbarui(); Pastiin("server mati", edunex.Pesan == "mati" && (await Kanan()).Contains("Edunex sedang tidak aktif")); await Gambar("edu-mati");
            await Server(S + "/_mode/offline"); await edunex.Perbarui(); Pastiin("nggak ada internet", edunex.Pesan == "offline" && (await Kanan()).Contains("Tidak ada internet"));
            await Server(S + "/_mode/biasa"); Sambung(false); Sambung(true); await Tunggu(1, () => edunex.Sibuk); await Tunggu(8, () => !edunex.Sibuk);
            Pastiin("internet balik, dicoba sendiri", edunex.Pesan == "" && (await Kanan()).Contains("Login ke Edunex"), await Kanan());
            await Js("document.querySelector('[data-k=loginEdunex]').click();return 1");
            Pastiin("jendela login", await Tunggu(10, () => loginEdunex.Jendela?.Visible == true)); Pastiin("halaman login", await TekanM(loginEdunex));
            Pastiin("login beres", await Tunggu(10, () => loginEdunex.Jendela == null && edunex.Akun != null));
            Pastiin("tugas datang", await Tunggu(20, () => !edunex.Sibuk && edunex.Daftar.waktu > 0) && edunex.Daftar.tugas.Count == 13, edunex.Pesan + " " + edunex.Daftar.tugas.Count);
            await Task.Delay(900); Pastiin("daftar", (await Kanan()).StartsWith("9 ||"), await Kanan()); await Gambar("edu-daftar");
            Pastiin("urutan", await Js("return T.map(t=>t[9]).join(' ')") == "5 1 2 3 4 6 7 8 9 11 10");
            edunex.Dibuang = new[] { 5 }; IsiMenu(); var balikin = menu.Items.OfType<ToolStripMenuItem>().FirstOrDefault(x => x.Text == "Kembalikan 1 tugas yang dihapus"); balikin?.PerformClick(); IsiMenu(); Pastiin("menu: kembalikan", balikin != null && edunex.Dibuang.Length == 0 && !menu.Items.OfType<ToolStripMenuItem>().Any(x => x.Text.StartsWith("Kembalikan")));
            await Js("document.querySelector(`[data-t=\"${T.findIndex(t=>t[9]===1)}\"]`).click();return 1"); Pastiin("rinci", (await Js("return document.querySelector('.form').innerText")).Contains("Kerjakan soal 1–5.")); await Gambar("edu-rinci");
            await edunex.Perbarui(); Pastiin("rinci tetap kebuka", await Js("return open>=0&&T[open][9]===1") == "true"); await Js("document.querySelector('[data-a=back]').click();return 1");
            Pastiin("nggak bisa disusupi", await Js("return String(window.bobol)+document.querySelectorAll('img').length") == "undefined0");
            Pastiin("isi tanpa NIM dan kunci", !edunex.Isi.Contains("18299999") && !edunex.Isi.Contains("aaa.bbb")); Pastiin("kunci di disk nggak polos", Kunci.Baca("edunex")?.cookie == "aaa.bbb.ccc" && !Polos("aaa.bbb"));
            await Js("kirim('buang',[5,6]);return 1"); Pastiin("hapus dari widget kesimpen", await Tunggu(3, () => new Edunex().Dibuang.SequenceEqual(new[] { 5, 6 }))); Pastiin("dibuka ulang", new Edunex().Daftar.tugas.Count == 13);

            foreach (var m in new[] { "mati mati", "offline offline", "500 mati", "wifi mati", "wifi2 mati", "potong mati", "satu ", "kurang ", "401tugas ", "dosen bukanMahasiswa", "429 jeda", "kosong ", "401 " }.Select(x => x.Split(' ')))
            {
                await Server(S + "/_mode/biasa"); if (m[0] == "429") { edunex.Berikutnya = DateTime.MinValue; await edunex.Perbarui(); }
                await Server(S + "/_mode/" + m[0]); await edunex.Perbarui();
                Pastiin("mode " + m[0], edunex.Pesan == m[1] && edunex.Daftar.tugas.Count == (m[0] == "kosong" || m[0] == "401" ? 0 : 13) && (edunex.Akun != null) == (m[0] != "401") && (m[0] != "satu" && m[0] != "kurang" || edunex.Daftar.gagal.SequenceEqual(new[] { "Matematika IIA" })), edunex.Pesan + " " + edunex.Daftar.tugas.Count + " | " + await Js("return document.querySelector('#task .ft').innerText"));
                if (m[0] == "429") { var n = (await Server(S + "/_log")).Length; await edunex.Perbarui(); Pastiin("429 ditahan", (await Server(S + "/_log")).Length == n); edunex.Berikutnya = DateTime.MinValue; }
            }
            await edunex.Keluar(); Pastiin("keluar bersih", edunex.Akun == null && !File.Exists(Path.Combine(Simpanan.Folder, "edunex.kunci")) && !File.Exists(Path.Combine(Simpanan.Folder, "tugas.json")) && new Edunex().Dibuang.Length == 0);
            var log = ((object[])Json.Bebas(await Server(S + "/_log"))).Cast<object[]>().ToList();
            Pastiin("cuma GET, tanpa kuki", log.All(x => (string)x[0] == "GET") && log.Where(x => ((string)x[4]).StartsWith("WidgetKuliah/")).All(x => x[5] == null), log.Count + " permintaan");
        }
    }
}
#endif

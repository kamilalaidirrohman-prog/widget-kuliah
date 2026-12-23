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
                switch (Env("UJI")) { case "tampil": await UjiTampil(); break; case "six": await UjiSix(); break; case "edu": await UjiEdu(); break; default: Pastiin("nama tes", false); break; }
            }
            catch (Exception e) { Pastiin("nggak ada yang meledak", false, e.ToString()); }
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
            Pastiin("kursor di tugas: deadline lengkap", await Js("const o=s=>+getComputedStyle(document.querySelector('#task .t '+s)).opacity;return W8(()=>o('.dl')===1&&o('.hm')===1&&o('.mk')===0)") == "true");
            Layar("layar-kursor");
            await Gerak(new Point(5, 5));
            Pastiin("kursor pergi", await Js("return W8(()=>!document.querySelector('.sorot'))") == "true");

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
            var harap = new[] { "", "Seharian kosong", "Kimia Dasar IIA", "TVST C", "Ada 1 kelas yang nggak kebaca", "Komunikasi Pemasaran", "Seharian kosong" };
            for (var h = 1; h <= 6; h++) { await Js("document.querySelector('[data-d=\"" + h + "\"]').click();return 1"); var x = await KiriW(); Pastiin("hari " + h, x.Contains(harap[h]) || x.Contains("SIX belum nampilin"), x); if (h == 2) await Gambar("six-hari-2"); }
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
            edunex.Berikutnya = DateTime.MinValue; await edunex.Perbarui(); Pastiin("server mati", edunex.Pesan == "mati" && (await Kanan()).Contains("Edunex lagi mati")); await Gambar("edu-mati");
            await Server(S + "/_mode/offline"); await edunex.Perbarui(); Pastiin("nggak ada internet", edunex.Pesan == "offline" && (await Kanan()).Contains("Nggak ada internet"));
            await Server(S + "/_mode/biasa"); Sambung(false); Sambung(true); await Tunggu(1, () => edunex.Sibuk); await Tunggu(8, () => !edunex.Sibuk);
            Pastiin("internet balik, dicoba sendiri", edunex.Pesan == "" && (await Kanan()).Contains("Login ke Edunex"), await Kanan());
            await Js("document.querySelector('[data-k=loginEdunex]').click();return 1");
            Pastiin("jendela login", await Tunggu(10, () => loginEdunex.Jendela?.Visible == true)); Pastiin("halaman login", await TekanM(loginEdunex));
            Pastiin("login beres", await Tunggu(10, () => loginEdunex.Jendela == null && edunex.Akun != null));
            Pastiin("tugas datang", await Tunggu(20, () => !edunex.Sibuk && edunex.Daftar.waktu > 0) && edunex.Daftar.tugas.Count == 13, edunex.Pesan + " " + edunex.Daftar.tugas.Count);
            await Task.Delay(900); Pastiin("daftar", (await Kanan()).StartsWith("9 belum dikumpulin"), await Kanan()); await Gambar("edu-daftar");
            Pastiin("urutan", await Js("return T.map(t=>t[9]).join(' ')") == "5 1 2 3 4 6 7 8 9 11 10");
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

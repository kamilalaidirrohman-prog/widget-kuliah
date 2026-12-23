using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading.Tasks;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

namespace WidgetKuliah
{
    // Tandai hadir. Yang dipencet tombol asli SIX, di halaman jadwal SIX yang asli, cuma setelah lu mencet tombolnya di widget.
    // Isi kirimannya nggak ditiru: belum pernah ada yang ngerekam, dan kalau SIX ngubahnya, ini tetap ikut. Kembarannya hadir.swift.

    /// Keadaan tombol hadir satu kelas. keadaan: buka, kirim, ragu (udah dipencet, belum kehitung), beres, tutup. dicek: milidetik.
    sealed class Hadir { public string keadaan = "", catatan = ""; public bool dipencet; public int? dasar; public double dicek; }
    /// Yang dibutuhin buat alamat halaman SIX, plus hitungan hadir per kode kuliah. Cuma di memori.
    sealed class Diri { public string nim, sid, term; public Dictionary<string, int> hitung; }

    sealed class JendelaSix
    {
        sealed class Sunyi : Form { public bool Diam; protected override bool ShowWithoutActivation => Diam; }

        public Form Jendela { get; private set; }
        public WebView2 Web { get; private set; }
        /// Jendela yang kelihatan baru aja ditutup.
        public Action Ditutup = () => { };
        /// SIX nanya atau ngabarin sesuatu: lu yang jawab.
        public Func<string, bool, bool> Tanya = (teks, pilih) =>
            MessageBox.Show(teks, "Pesan dari SIX", pilih ? MessageBoxButtons.OKCancel : MessageBoxButtons.OK) == DialogResult.OK;
        readonly Func<CoreWebView2Environment> mesin;
        int pindah; bool muat, ditanya; Stopwatch tenang = Stopwatch.StartNew();   // tenang: sejak dipencet, atau sejak pertanyaan SIX lu jawab
        // data-lama: tombol yang udah ada sebelum kelasnya diklik, berarti bukan punya kelas ini.
        const string Cari = "const b=[...document.querySelectorAll('button,a,input[type=submit],input[type=button]')].find(x=>/^(tandai hadir|mark (as )?(present|attendance))$/i.test(((x.tagName==='INPUT'?x.value:x.textContent)||'').replace(/\\s+/g,' ').trim())&&!x.matches('[disabled],.disabled,[aria-disabled=true],[data-lama]'));";

        public JendelaSix(Func<CoreWebView2Environment> mesin) { this.mesin = mesin; }

        /// Buka jadwal SIX terus klik kelasnya, sama kayak lu ngeklik sendiri. false: kelasnya nggak ketemu.
        public async Task<bool> Buka(string alamat, string cookie, string id, string judul, bool kelihatan)
        {
            Tutup();
            var e = mesin(); if (e == null) return false;
            var j = new Sunyi { Diam = !kelihatan, Text = "SIX, " + judul, AutoScaleMode = AutoScaleMode.None, Icon = Program.Ikon, ShowInTaskbar = kelihatan };
            var w = new WebView2 { Dock = DockStyle.Fill };
            j.Controls.Add(w);
            var k = j.DeviceDpi / 96.0; var v = Screen.PrimaryScreen.WorkingArea;
            j.ClientSize = new Size((int)Math.Min(900 * k, v.Width - 40), (int)Math.Min(700 * k, v.Height - 60 * k));
            if (kelihatan) j.StartPosition = FormStartPosition.CenterScreen; else { j.StartPosition = FormStartPosition.Manual; j.Location = new Point(-32000, -32000); }
            Jendela = j; Web = w; pindah = 0; muat = true;
            j.FormClosed += (_, __) =>
            {
                if (Web != w) return;
                Web = null; Jendela = null;
                try { w.CoreWebView2?.CookieManager.DeleteAllCookies(); } catch (Exception x) when (Hilang(x)) { }
                w.Dispose(); j.Dispose();
                if (kelihatan) Ditutup();
            };
            j.Show(); if (kelihatan) j.Activate();
            try
            {
                var o = e.CreateCoreWebView2ControllerOptions();
                o.ProfileName = "kelas"; o.IsInPrivateModeEnabled = true;
                await w.EnsureCoreWebView2Async(e, o);
                if (Web != w) return false;
                var c = w.CoreWebView2;
                c.Settings.AreDevToolsEnabled = c.Settings.IsStatusBarEnabled = c.Settings.AreDefaultScriptDialogsEnabled = c.Settings.IsPasswordAutosaveEnabled = c.Settings.IsGeneralAutofillEnabled = false;
                // Cuma SIX, dan login Microsoft kalau sesinya habis.
                c.NavigationStarting += (_, a) => { if (a.Uri.StartsWith(Six.Asal + "/") || a.Uri.StartsWith("https://login.microsoftonline.com/") || a.Uri == "about:blank") muat = true; else a.Cancel = true; };
                c.NavigationCompleted += (_, a) => { muat = false; if (a.IsSuccess) pindah++; };
                c.NewWindowRequested += (_, a) => a.Handled = true;
                c.DownloadStarting += (_, a) => a.Cancel = true;
                c.ScriptDialogOpening += (_, a) =>
                {
                    var tunda = a.GetDeferral();   // WebView2 nggak boleh ditahan di sini: nanyanya belakangan
                    j.BeginInvoke((Action)(() => { using (tunda) { ditanya = true; try { if (Tanya(a.Message, a.Kind != CoreWebView2ScriptDialogKind.Alert) && Web == w) a.Accept(); } catch (Exception z) when (Hilang(z)) { } finally { ditanya = false; tenang.Restart(); } } }));
                };
                var kuki = cookie.Split(new[] { '=' }, 2); if (kuki.Length != 2) return false;
                var x = c.CookieManager.CreateCookie(kuki[0], kuki[1], new Uri(alamat).Host, "/"); x.IsSecure = alamat.StartsWith("https:"); x.IsHttpOnly = true;
                c.CookieManager.AddOrUpdateCookie(x);
                c.Navigate(alamat);
                return await Sampai(20, () => Js("const l=document.querySelector('a.linkpertemuan[data-url*=\"/pertemuan/" + id + "/\"]');if(document.readyState!=='complete'||!l)return false;document.querySelectorAll('button,a,input').forEach(x=>x.dataset.lama=1);l.scrollIntoView({block:'center'});l.click();return true"));
            }
            catch (Exception x) when (Hilang(x)) { return false; }
        }

        /// true: tombol SIX-nya beneran kepencet, sekali. Kecatet atau nggaknya dibaca ulang dari SIX sama yang manggil.
        public async Task<bool> Pencet(string alamat, string cookie, string id, string judul)
        {
            try
            {
                if (!await Buka(alamat, cookie, id, judul, false) || !await Sampai(12, () => Js(Cari + "return !!b"))) return false;
                var awal = pindah;
                if (!await Js(Cari + "if(b)setTimeout(()=>b.click());return !!b")) return false;
                tenang.Restart();
                await Sampai(15, () => Task.FromResult(!ditanya && !muat && (pindah > awal || tenang.Elapsed.TotalSeconds > 4)));
                return true;
            }
            finally { Tutup(); }
        }

        public void Tutup() => Jendela?.Close();

        async Task<bool> Js(string s)
        {
            try { return Web?.CoreWebView2 != null && await Web.CoreWebView2.ExecuteScriptAsync("(()=>{" + s + "})()") == "true"; }
            catch (Exception e) when (Hilang(e)) { return false; }
        }
        async Task<bool> Sampai(double detik, Func<Task<bool>> f)
        {
            var w = Web; var jam = Stopwatch.StartNew();
            while (w != null && Web == w && jam.Elapsed.TotalSeconds < detik) { if (ditanya) jam.Restart(); /* SIX lagi nanya ke lu: nunggunya nggak dihitung */ if (await f()) return true; await Task.Delay(150); }
            return false;
        }
        static bool Hilang(Exception e) => e is ObjectDisposedException || e is InvalidOperationException || e is COMException || e is OperationCanceledException;
    }

    sealed partial class Six
    {
        public JendelaSix Jendela;
        public Dictionary<string, Hadir> Hadir { get; private set; } = Simpanan.Baca<Dictionary<string, Hadir>>("hadir") ?? new Dictionary<string, Hadir>();
        public bool NgurusHadir { get; private set; }
        public string Nandain { get; private set; }   // kelas yang tombolnya baru lu pencet
        Diri dikenal;
        static double Kini => DateTime.UtcNow.Ms();

        void SimpanHadir() => Simpanan.Tulis(Hadir, "hadir");
        internal void KosonginHadir() { Hadir.Clear(); Simpanan.Hapus("hadir"); }

        IEnumerable<Kelas> KelasHariIni { get { var h = DateTime.Now.ToString("yyyy-MM-dd", System.Globalization.CultureInfo.InvariantCulture); return Jadwal.kelas.Where(k => !string.IsNullOrEmpty(k.id) && k.tgl == h); } }
        /// Kelas yang tombolnya mungkin nyala: dari 5 menit sebelum mulai sampai 10 menit setelah selesai. Kelas tanpa id nggak punya tombol.
        public List<Kelas> LagiJalan { get { var m = DateTime.Now.Hour * 60 + DateTime.Now.Minute; return KelasHariIni.Where(k => m >= k.mulai - 5 && m <= k.selesai + 10).ToList(); } }

        /// Dipanggil tiap menit. Di luar jam kelas nggak minta apa-apa; pas kelas, satu halaman kecil tiap 2 menit.
        public async Task CekHadir()
        {
            var awal = Akun; if (awal == null || NgurusHadir) return;
            var ini = KelasHariIni.ToList(); var jalan = new HashSet<string>(LagiJalan.Select(k => k.id));
            foreach (var k in Hadir.Keys.Where(k => ini.All(x => x.id != k)).ToList()) Hadir.Remove(k);   // punya kemarin
            foreach (var h in Hadir.Where(h => h.Value.keadaan == "buka" && !jalan.Contains(h.Key)).ToList()) { h.Value.keadaan = "tutup"; SimpanHadir(); Kabar(); }   // kelasnya udah lewat
            if (Pesan == "jeda" && DateTime.UtcNow < Berikutnya) return;
            var perlu = ini.Where(k =>
            {
                Hadir.TryGetValue(k.id, out var h);
                if (h?.keadaan == "beres" || !jalan.Contains(k.id) && h?.keadaan != "ragu") return false;
                return h == null || h.dicek < Kini - (jalan.Contains(k.id) ? 110000 : 870000);   // yang belum kehitung tetap dicek setelah kelas, tiap 15 menit
            }).ToList();
            if (perlu.Count == 0) return;
            NgurusHadir = true;
            try
            {
                foreach (var k in perlu)
                {
                    if (Akun?.cookie != awal.cookie) break;
                    if (!Hadir.ContainsKey(k.id)) Hadir[k.id] = new Hadir();
                    Hadir[k.id].dicek = Kini;
                    await Lihat(k);
                }
            }
            catch (Exception e) when (e is Galat || e is InvalidOperationException || e is COMException) { Batal(e, awal); }
            finally { NgurusHadir = false; if (Akun != null) SimpanHadir(); Kabar(); }
        }

        /// Baca jendela kelasnya. Tombolnya ilang belum tentu kecatet: yang dipercaya cuma hitungan hadir yang nambah.
        async Task Lihat(Kelas k)
        {
            var d = await DiriSaya();
            var nyala = (await Bacain("hadir", $"/app/mahasiswa:{d.nim}+{d.term}/kelas/pertemuan/{k.id}/mhs/{d.sid}?returnTo=/app/mahasiswa:{d.nim}%2B{d.term}/kelas/jadwal/mahasiswa/{d.sid}", "", true)).hadir == "buka";
            if (!Hadir.TryGetValue(k.id, out var h)) return;   // keburu keluar
            async Task<int?> Hitung() => (await DiriSaya(true)).hitung is Dictionary<string, int> x && x.TryGetValue(k.kode, out var n) ? n : (int?)null;
            if (nyala)
            {
                if (h.dasar == null) h.dasar = await Hitung();
                // Tombolnya masih nyala, berarti belum kecatet. Kalau kelasnya udah lewat, yang ragu tetap ragu.
                if (h.keadaan != "ragu" || LagiJalan.Any(x => x.id == k.id)) { h.keadaan = "buka"; h.dipencet = false; }
            }
            else if (h.keadaan != "") h.keadaan = await Hitung() > h.dasar ? "beres" : h.dipencet ? "ragu" : "tutup";
        }

        /// Cuma dari tombol di widget. Sekali pencet, sekali kirim: nggak pernah diulang sendiri.
        public async Task Tandai(string id)
        {
            if (Nandain != null) return;
            Nandain = id; Kabar();
            try
            {
                while (NgurusHadir) await Task.Delay(50);   // lagi ngecek: tunggu, jangan dibuang pencetannya
                var awal = Akun; var k = LagiJalan.FirstOrDefault(x => x.id == id);
                if (awal == null || k == null || !Hadir.TryGetValue(id, out var h) || h.keadaan != "buka") return;
                if (Pesan == "jeda" && DateTime.UtcNow < Berikutnya) { h.catatan = "SIX sedang meminta jeda. Kehadiran belum ditandai, coba lagi nanti."; return; }
                NgurusHadir = true; h.keadaan = "kirim"; h.catatan = ""; SimpanHadir();
                try
                {
                    var d = await DiriSaya(true);   // hitungan persis sebelum dipencet: tambahan dari pertemuan lain jangan dikira punya yang ini
                    if (Akun?.cookie != awal.cookie) return;
                    h.dipencet = await Jendela.Pencet(AlamatJadwal(d, k), awal.cookie, id, k.nama);
                    h.dicek = Kini;
                    if (h.dipencet) h.dasar = d.hitung != null && d.hitung.TryGetValue(k.kode, out var n) ? n : (int?)null;
                    if (Akun?.cookie != awal.cookie) return;
                    await Lihat(k);
                    if (h.keadaan == "buka") h.catatan = "Belum berhasil. Tekan tombolnya langsung di jendela SIX.";
                }
                catch (Exception e) when (e is Galat || e is InvalidOperationException || e is COMException)
                {
                    if (h.keadaan == "kirim")
                    {
                        h.keadaan = h.dipencet ? "ragu" : "buka";
                        if (!h.dipencet) h.catatan = "Tidak dapat terhubung ke SIX. Kehadiran belum ditandai.";
                    }
                    Batal(e, awal);
                }
                finally { NgurusHadir = false; if (Akun?.cookie == awal.cookie) SimpanHadir(); }
            }
            finally { Nandain = null; Kabar(); }
        }

        /// Jendela SIX yang kelihatan, udah login dan udah di kelasnya. Yang mencet lu sendiri. false: SIX-nya nggak bisa dibuka dari sini.
        public async Task<bool> BukaKelas(string id)
        {
            var a = Akun; var k = Jadwal.kelas.FirstOrDefault(x => x.id == id);
            if (a == null || k == null) return false;
            Diri d; try { d = await DiriSaya(); } catch (Galat) { return false; }
            while (NgurusHadir || Nandain != null) await Task.Delay(50);   // jendelanya lagi dipakai buat nandain: jangan direbut
            if (Akun?.cookie != a.cookie) return false;
            Jendela.Ditutup = async () =>   // habis ditutup, langsung dicek. Lu mencet atau nggak di situ, widget nggak tahu
            {
                if (!Hadir.TryGetValue(id, out var h) || h.keadaan == "beres") return;
                h.dipencet = true; h.dicek = 0;
                await CekHadir();
            };
            await Jendela.Buka(AlamatJadwal(d, k), a.cookie, id, k.nama, true);
            return true;
        }

        static string AlamatJadwal(Diri d, Kelas k) => Asal + $"/app/mahasiswa:{d.nim}+{d.term}/kelas/jadwal/mahasiswa/{d.sid}?bulan={k.tgl.Substring(0, 7).Replace("-", "")}";

        /// Gagal pas ngurus hadir: cuma sesi habis dan minta jeda yang ngubah keadaan widget. Sisanya dicoba lagi 2 menit kemudian.
        void Batal(Exception e, Akun awal)
        {
            if (Akun?.cookie != awal.cookie) return;
            var p = Galat.Dari(e);
            if (p == "habis") { Pesan = p; Akun = null; Kunci.Hapus("six"); } else if (p == "jeda") Pesan = p;
        }

        async Task<Diri> DiriSaya(bool segar = false)
        {
            if (!segar && dikenal != null) return dikenal;
            var awal = Akun?.cookie;
            var nim = Akun?.nim ?? dikenal?.nim ?? (await Bacain("home", "/home", "")).nim ?? throw new Galat("berubah", "home");
            var s = await Bacain("status", $"/app/mahasiswa:{nim}/statusmhs", nim);
            if (s.sid == null || s.term == null) throw new Galat("berubah", "status");
            if (awal != Akun?.cookie) throw new Galat("habis");   // keburu keluar atau ganti akun
            return dikenal = new Diri { nim = nim, sid = s.sid, term = s.term, hitung = s.hitung };
        }
    }
}

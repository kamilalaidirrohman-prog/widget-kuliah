using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.RegularExpressions;
using System.Threading.Tasks;

namespace WidgetKuliah
{
    // Ngambil jadwal dari SIX pakai sesi lu sendiri. Cuma GET, satu halaman tiap 2 detik paling cepat. Kembarannya six.swift.
    // Halamannya dibaca web/six.js, yang juga dipakai versi Mac.

    sealed class Kelas { public string tgl, kode, nama, jenis, ruang, id; public int mulai, selesai; }
    sealed class Jadwal { public List<Kelas> kelas = new List<Kelas>(); public List<string> gagal = new List<string>(), bulan = new List<string>(); public double waktu; }
    /// Jawaban six.js.
    sealed class Bacaan { public string galat, detail, nim, sid, term, bulan; public List<string> tab, gagal; public List<Kelas> kelas; }

    sealed class Six
    {
#if UJI
        public static readonly string Asal = Environment.GetEnvironmentVariable("UJI_SIX") ?? "http://localhost:9";
#else
        public const string Asal = "https://six.itb.ac.id";
#endif
        static readonly TimeSpan Ulang = TimeSpan.FromHours(12), CobaLagi = TimeSpan.FromMinutes(15);

        public Func<string, string, string, Task<Bacaan>> Baca;   // six.js
        public Action Kabar = () => { };
        public Akun Akun { get; private set; } = Kunci.Baca("six");
        public Jadwal Jadwal { get; private set; } = Simpanan.Baca<Jadwal>("jadwal") ?? new Jadwal();
        public string Pesan { get; private set; } = "";
        public bool Sibuk { get; private set; }
        public DateTime Berikutnya = DateTime.MinValue;
        readonly Sambungan sambungan = new Sambungan(2, 15);

        public Six()
        {
            if (Akun == null) { if (Jadwal.bulan.Count > 0) Pesan = "habis"; }
            else if (Jadwal.waktu > 0) Berikutnya = Json.DariMs(Jadwal.waktu) + Ulang;
        }

        public async Task Masuk(string cookie)
        {
            Akun = new Akun { cookie = cookie };
            Kunci.Simpan(Akun, "six");
            Berikutnya = DateTime.MinValue;
            await Perbarui();
        }

        public void Keluar()
        {
            Akun = null; Jadwal = new Jadwal(); Pesan = "";
            Kunci.Hapus("six"); Simpanan.Hapus("jadwal");
            Kabar();
        }

        /// Dipanggil tiap menit; beneran jalan cuma kalau udah waktunya.
        public async Task Cek() { if (Akun != null && DateTime.UtcNow >= Berikutnya) await Perbarui(); }

        public async Task Perbarui()
        {
            var awal = Akun;
            if (Sibuk || awal == null) return;
            if (Pesan == "jeda" && DateTime.UtcNow < Berikutnya) { Kabar(); return; }   // SIX minta jeda: jangan ditembus
            Sibuk = true; Kabar();
            try
            {
                var nim = awal.nim ?? (await Bacain("home", "/home", "")).nim ?? throw new Galat("berubah", "home");
                var s = await Bacain("status", $"/app/mahasiswa:{nim}/statusmhs", nim);
                if (s.sid == null || s.term == null) throw new Galat("berubah", "status");
                var baru = new Jadwal();
                var minta = new[] { DateTime.Now, DateTime.Now.AddDays(6) }.Select(d => $"{d.Year:0000}{d.Month:00}").Distinct().ToArray();
                for (var i = 0; i < minta.Length; i++)
                {
                    var j = await Bacain("jadwal", $"/app/mahasiswa:{nim}+{s.term}/kelas/jadwal/mahasiswa/{s.sid}?bulan={minta[i]}", minta[i]);
                    if (j.bulan == null || j.kelas == null || j.gagal == null) throw new Galat("berubah", "jadwal");
                    // Kotak bulan juga nampilin ujung bulan sebelahnya: ambil punya bulannya sendiri aja.
                    bool Milik(string t) => t.Replace("-", "").StartsWith(j.bulan, StringComparison.Ordinal);
                    if (!baru.bulan.Contains(j.bulan))
                    {
                        baru.kelas.AddRange(j.kelas.Where(k => Milik(k.tgl))); baru.gagal.AddRange(j.gagal.Where(Milik)); baru.bulan.Add(j.bulan);
                    }
                    if (i == 0 && minta.Length > 1 && !(j.tab ?? new List<string>()).Contains(minta[1])) break;
                }
                if (Akun?.cookie != awal.cookie) return;   // keburu keluar atau ganti akun
                baru.waktu = DateTime.UtcNow.Ms();
                Jadwal = baru; Pesan = "";
                if (awal.nim != nim) { Akun = new Akun { cookie = awal.cookie, nim = nim }; Kunci.Simpan(Akun, "six"); }
                Simpanan.Tulis(baru, "jadwal");
                Berikutnya = DateTime.UtcNow + Ulang;
            }
            catch (Exception e)
            {
                if (Akun?.cookie != awal.cookie) return;
                var nanti = DateTime.UtcNow + CobaLagi; if (Berikutnya < nanti) Berikutnya = nanti;
                Pesan = Galat.Dari(e);
                if (Pesan == "habis") { Akun = null; Kunci.Hapus("six"); }
            }
            finally { Sibuk = false; Kabar(); }
        }

        async Task<Bacaan> Bacain(string apa, string jalur, string a)
        {
            var r = await Baca(apa, await Ambil(jalur), a);
            if (r?.galat == null) return r ?? throw new Galat("berubah", apa + ": pembacanya gagal");
            throw new Galat(r.galat == "bukanMahasiswa" ? "bukanMahasiswa" : "berubah", r.detail ?? apa);
        }

        static bool Ada(string t, string pola) => Regex.IsMatch(t, pola, RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);

        async Task<string> Ambil(string jalur, int lompat = 0)
        {
            var cookie = Akun?.cookie ?? throw new Galat("habis");
            var j = await sambungan.Ambil(Asal + jalur, "Cookie", cookie, "Accept", "text/html,application/xhtml+xml", "Accept-Language", "id-ID,id;q=0.9");
            if (j.Kode >= 300 && j.Kode < 400)
            {
                var t = j.Ke ?? throw new Galat("habis");
                if (t.Host != j.Dari.Host)   // Wi-Fi kampus minta login dulu: alamatnya bawa halaman yang diminta
                    throw new Galat(Uri.UnescapeDataString(t.AbsoluteUri).Contains(j.Dari.AbsolutePath) && !t.Host.Contains("microsoft") ? "offline" : "habis");
                if (t.AbsolutePath.StartsWith("/login", StringComparison.Ordinal)) throw new Galat("habis");
                if (Ada(t.AbsolutePath, "controlpanel|datainduk|ktm|pddikti")) throw new Galat("dataInduk");
                if (lompat >= 3) throw new Galat("berubah", "dialihkan terus");
                return await Ambil(t.PathAndQuery, lompat + 1);
            }
            if (j.Kode == 401) throw new Galat("habis");
            if (j.Kode == 429) { Berikutnya = Sambungan.BolehLagi(j, CobaLagi); throw new Galat("jeda"); }
            if (j.Kode >= 500) throw new Galat("offline");
            if (j.Kode >= 400) throw new Galat("berubah", "jawaban " + j.Kode);
            if (!Ada(j.Isi, "href=[\"']/logout\\b"))
            {
                if (Ada(j.Isi, "http-equiv=[\"']refresh")) throw new Galat("offline");   // halaman login Wi-Fi
                if (Ada(j.Isi, "href=[\"'](https://six\\.itb\\.ac\\.id)?/login\\b")) throw new Galat("habis");
            }
            if (!Ada(j.Isi, "</html\\s*>")) throw new Galat("offline");   // kepotong di jalan
            return j.Isi;
        }

        /// Yang dikirim ke halaman widget: jadwal dan keadaannya, tanpa NIM dan tanpa kunci sesi.
        public string Isi => Json.Tulis(new { masuk = Akun != null, sibuk = Sibuk, pesan = Pesan, Jadwal.waktu, Jadwal.kelas, Jadwal.gagal, Jadwal.bulan });
    }
}

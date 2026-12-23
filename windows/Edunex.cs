using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Text.RegularExpressions;
using System.Threading.Tasks;

namespace WidgetKuliah
{
    // Ngambil daftar tugas dari Edunex pakai sesi lu sendiri. Di sini cuma GET, satu-satu. Yang ngirim cuma Kumpulin.cs. Kembarannya edunex.swift.
    // Selama belum login, yang dicek cuma servernya hidup atau nggak.

    sealed class Tugas
    {
        public int id, kursus; public string matkul, nama, uraian;
        public double? mulai, tenggat, dikumpul;   // milidetik
        public bool terkumpul, balik, tutup, telat, kelompok;
        public string jawaban, tanda; public string[] berkas; public bool? wajib;   // draf atau jawaban lu, penanda versinya, nama filenya, dan wajib file atau nggak
    }
    sealed class DaftarTugas { public List<Tugas> tugas = new List<Tugas>(); public List<string> gagal = new List<string>(); public double waktu; }

    sealed partial class Edunex
    {
#if UJI
        static readonly string uji = Environment.GetEnvironmentVariable("UJI_EDU") ?? "http://localhost:9";
        public static readonly string Api = uji, Web = uji + "/web", Sso = uji + "/sso";
#else
        public const string Api = "https://api-edunex.cognisia.id", Web = "https://edunex.itb.ac.id", Sso = "https://sso-edunex.itb.ac.id/";
#endif
        static readonly TimeSpan Ulang = TimeSpan.FromMinutes(15), CobaLagi = TimeSpan.FromMinutes(30);

        public Action Kabar = () => { };
        public readonly Sambungan Sambungan = new Sambungan(1, 30);
        public string Pembanding = Six.Asal + "/login";
        public Akun Akun { get; private set; } = Kunci.Baca("edunex");
        public DaftarTugas Daftar { get; private set; } = Simpanan.Baca<DaftarTugas>("tugas") ?? new DaftarTugas();
        /// Tugas telat lama yang dihapus dari widget. Cuma catatan di laptop ini, di Edunex nggak ada yang berubah.
        public int[] Dibuang { get => dibuang; set { dibuang = value; Simpanan.Tulis(value, "dibuang"); } }
        int[] dibuang = Simpanan.Baca<int[]>("dibuang") ?? new int[0];
        public string Pesan { get; private set; } = "";
        public bool Sibuk { get; private set; }
        double dicek;
        public DateTime Berikutnya = DateTime.MinValue;

        public Edunex() { if (Daftar.tugas == null || Daftar.gagal == null) Daftar = new DaftarTugas(); if (Akun != null && Daftar.waktu > 0) Berikutnya = Json.DariMs(Daftar.waktu) + Ulang; }

        public async Task Masuk(string token)
        {
            Akun = new Akun { cookie = token };
            Kunci.Simpan(Akun, "edunex");
            Simpan(new DaftarTugas());   // bisa jadi akun lain: jangan nampilin tugas yang lama
            Pesan = ""; Berikutnya = DateTime.MinValue;
            await Perbarui();
        }

        public async Task Keluar()
        {
            Akun = null; Pesan = ""; Berikutnya = DateTime.MinValue;
            Kunci.Hapus("edunex"); Simpan(new DaftarTugas()); Dibuang = new int[0];
            Kabar();
            await Cek();
        }

        void Simpan(DaftarTugas d) { Daftar = d; if (d.waktu == 0) Simpanan.Hapus("tugas"); else Simpanan.Tulis(d, "tugas"); }

        /// Dipanggil tiap menit; beneran jalan cuma kalau udah waktunya.
        public async Task Cek() { if (DateTime.UtcNow >= Berikutnya) await Perbarui(); }

        public async Task Perbarui()
        {
            if (Sibuk || Ngirim) return;
            if (Pesan == "jeda" && DateTime.UtcNow < Berikutnya) { Kabar(); return; }
            Sibuk = true; Kabar();
            var awal = Akun?.cookie;
            try
            {
                if (awal == null)
                {
                    var hidup = await Jawab(Sso);
                    if (Akun != null) return;
                    dicek = DateTime.UtcNow.Ms(); Berikutnya = DateTime.UtcNow + CobaLagi;
                    if (!hidup) throw new Galat("offline");
                    Pesan = "";
                    return;
                }
                var aku = await Ambil("/login/me") as Dictionary<string, object> ?? throw new Galat("berubah", "/login/me");
                if (string.IsNullOrEmpty(aku.Ambil("code") as string)) throw new Galat(aku.Ambil("level") as string == "LECTURER" ? "bukanMahasiswa" : "berubah", "/login/me");
                var kelas = await Ambil("/course/presences/list") as object[] ?? throw new Galat("berubah", "/course/presences/list");
                var kursus = new List<KeyValuePair<int, string>>();
                foreach (var k in kelas)
                {
                    var o = k as Dictionary<string, object>;
                    if (!(Angka(o.Ambil("course_id")) is int id) || !(o.Ambil("courses_name") is string n)) throw new Galat("berubah", "/course/presences/list");
                    if (kursus.All(x => x.Key != id)) kursus.Add(new KeyValuePair<int, string>(id, n.Replace("[Parent Class]", "").Trim()));
                }
                var baru = new DaftarTugas();
                foreach (var k in kursus)
                {
                    try { baru.tugas.AddRange(Baca(await Ambil(AlamatTugas(k.Key)), k.Key, k.Value)); }
                    catch (Galat g) when (g.Pesan == "berubah")   // satu matkul gagal: pakai daftar lamanya, yang lain jalan terus
                    {
                        if (!baru.gagal.Contains(k.Value)) baru.gagal.Add(k.Value);
                        baru.tugas.AddRange(Daftar.tugas.Where(t => t.kursus == k.Key));
                    }
                }
                if (Akun?.cookie != awal) return;   // keburu keluar atau ganti akun
                baru.tugas = baru.tugas.GroupBy(t => t.id).Select(g => g.First()).ToList();
                baru.waktu = DateTime.UtcNow.Ms();
                Simpan(baru); Pesan = ""; Berikutnya = DateTime.UtcNow + Ulang;
            }
            catch (Exception e)
            {
                if (Akun?.cookie != awal) return;
                var p = Galat.Dari(e);
                if (p == "offline" && await Jawab(Pembanding)) p = "mati";   // internetnya ada, berarti servernya yang mati
                if (Akun?.cookie != awal) return;
                var nanti = DateTime.UtcNow + CobaLagi; if (Berikutnya < nanti) Berikutnya = nanti;
                if (p == "habis") { p = ""; Akun = null; Kunci.Hapus("edunex"); dicek = DateTime.UtcNow.Ms(); }
                Pesan = p;
            }
            finally { Sibuk = false; Kabar(); }
        }

        /// Alamat ini ngejawab beneran, bukan diam, rusak, atau dibelokin halaman login Wi-Fi.
        async Task<bool> Jawab(string alamat)
        {
            Jawaban j;
            try { j = await Sambungan.Ambil(alamat); } catch (Galat) { return false; }
            if (j.Kode >= 500) return false;
            if (j.Kode < 300 || j.Kode >= 400) return true;
            var t = j.Ke?.Host ?? "";
            return t == j.Dari.Host || t.EndsWith(".itb.ac.id") || t.EndsWith(".cognisia.id") || t == "login.microsoftonline.com";
        }

        static string AlamatTugas(int kursus) => "/course/tasks?" + Uri.EscapeDataString("filter[course_id][is]") + "=" + kursus + "&" + Uri.EscapeDataString("page[limit]") + "=0";

        async Task<object> Ambil(string jalur)
        {
            var token = Akun?.cookie ?? throw new Galat("habis");
            if (Ngirim && token != pengirim) throw new Galat("habis");   // ganti akun di tengah: berhenti
            var j = await Sambungan.Ambil(Api + jalur, "Authorization", "Bearer " + token, "Accept", "application/json");
            if (j.Kode == 401 && jalur != "/login/me") { await Ambil("/login/me"); throw new Galat("berubah", jalur + " ditolak"); }   // cuma /login/me yang mutusin sesinya habis
            Periksa(j, jalur);
            // Bukan data sama sekali: halaman login Wi-Fi, atau kepotong di jalan.
            try { return Json.Bebas(j.Isi); }
            catch (Exception e) when (e is ArgumentException || e is InvalidOperationException) { throw new Galat("offline"); }
        }

        void Periksa(Jawaban j, string jalur)
        {
            if (j.Kode == 401) throw new Galat("habis");
            if (j.Kode == 429) { Berikutnya = Sambungan.BolehLagi(j, CobaLagi); throw new Galat("jeda"); }
            if (j.Kode >= 400 && j.Kode < 500) throw new Galat("berubah", jalur + " jawaban " + j.Kode);
            if (j.Kode < 200 || j.Kode >= 300) throw new Galat("offline");
        }

        /// Jawaban /course/tasks jadi daftar tugas. Bentuk yang nggak dikenal = galat, bukan daftar kosong.
        public static List<Tugas> Baca(object x, int kursus, string matkul)
        {
            var o = x as Dictionary<string, object>;
            if (!(o.Ambil("data") is object[] data) || !(Angka((o.Ambil("meta") as Dictionary<string, object>).Ambil("total")) is int jumlah)) throw new Galat("berubah", "tugas " + kursus);
            if (data.Length < jumlah) throw new Galat("berubah", $"tugas {kursus} cuma {data.Length} dari {jumlah}");
            return data.Select(d =>
            {
                var t = d as Dictionary<string, object>; var a = t.Ambil("attributes") as Dictionary<string, object>;
                if (!(Angka(t.Ambil("id")) is int id) || !(a.Ambil("name") is string nama) || !(a.Ambil("open_status") is string buka) || !(a.Ambil("answers") is object[] jawaban))
                    throw new Galat("berubah", "isi tugas " + kursus);
                var j = jawaban.Select(b => b as Dictionary<string, object>).ToList();
                if (j.Any(b => Ya(b.Ambil("is_sent")) == null)) throw new Galat("berubah", "jawaban tugas " + id);
                var kirim = j.FirstOrDefault(b => Ya(b.Ambil("is_sent")) == true); var milik = JawabanSaya(j); var isi = milik.Ambil("answer") as string ?? "";
                var uraian = a.Ambil("description") as string ?? "";
                return new Tugas
                {
                    id = id, kursus = kursus, matkul = matkul, nama = nama.Trim(), uraian = uraian.Length > 6000 ? uraian.Substring(0, 6000) : uraian,
                    mulai = Waktu(a.Ambil("start_at")), tenggat = Waktu(a.Ambil("end_at")),
                    dikumpul = kirim == null ? null : Waktu(kirim.Ambil("sent_at")) ?? Waktu(kirim.Ambil("updated_at")),
                    terkumpul = kirim != null, balik = kirim == null && j.Any(b => !string.IsNullOrEmpty(b.Ambil("verified_at") as string)),
                    tutup = buka == "overdue", telat = Ya(a.Ambil("is_lateable")) ?? false,
                    kelompok = new[] { a.Ambil("type"), a.Ambil("tasks_type") }.OfType<string>().Any(s => s != "" && !s.Equals("PERSONAL", StringComparison.OrdinalIgnoreCase)),
                    jawaban = milik == null ? null : isi.Length > 20000 ? isi.Substring(0, 20000) : isi, tanda = Tanda(milik), wajib = Ya(a.Ambil("file_required")) ?? true,
                    berkas = NamaBerkas(milik)
                };
            }).ToList();
        }

        /// Edunex nulis jam dua cara: pakai +07:00, atau polos yang artinya WIB.
        public static double? Waktu(object x)
        {
            if (!(x is string s) || s == "") return null;
            if (!Regex.IsMatch(s, "(Z|[+-]\\d\\d:?\\d\\d)$")) s = s.Replace(' ', 'T') + "+07:00";
            return DateTimeOffset.TryParse(s, CultureInfo.InvariantCulture, DateTimeStyles.None, out var d) ? d.ToUnixTimeMilliseconds() : throw new Galat("berubah", "jam nggak kebaca");
        }

        static int? Angka(object x)
        {
            switch (x)
            {
                case int i: return i;
                case bool b: return b ? 1 : 0;
                case string s: return int.TryParse(s, NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture, out var n) ? n : (int?)null;
                default: return null;
            }
        }
        static bool? Ya(object x) { var a = Angka(x); return a == 0 ? false : a == 1 ? true : (bool?)null; }

        /// Yang dikirim ke halaman widget: tanpa NIM dan tanpa kunci sesi.
        public string Isi => Json.Tulis(new { masuk = Akun != null, sibuk = Sibuk, pesan = Pesan, Daftar.waktu, dicek, Daftar.gagal, buang = Dibuang, Daftar.tugas });
    }

    static class Kamus { public static object Ambil(this Dictionary<string, object> d, string k) => d != null && d.TryGetValue(k, out var x) ? x : null; }
}

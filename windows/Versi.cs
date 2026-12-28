using System;
using System.Linq;
using System.Text.RegularExpressions;
using System.Threading.Tasks;

namespace WidgetKuliah
{
    // Sehari sekali nanya ke halaman rilis GitHub: versi terbarunya berapa. Nggak ngirim data apa pun, dan nggak pernah ngunduh atau masang sendiri. Kembarannya versi.swift.
    // Yang dibaca cuma nomor di alamat pengalihannya (…/releases/tag/v1.0). API GitHub dibatasi 60 kali per jam per alamat internet: satu Wi-Fi kampus bisa langsung habis.
    sealed class Versi
    {
        sealed class Catatan { public double dicek, kapan; public string terbaru, nanti; }   // nanti, kapan: versi yang dipencet "Nanti"

        public const string Halaman = "https://github.com/kamilalaidirrohman-prog/widget-kuliah/releases/latest";
#if UJI
        public static readonly string Tanya = Environment.GetEnvironmentVariable("UJI_RILIS");   // tes lain nggak nanya ke mana-mana
#else
        public static readonly string Tanya = Halaman;
#endif
        static readonly TimeSpan Ulang = TimeSpan.FromDays(1), CobaLagi = TimeSpan.FromHours(1), Tundaan = TimeSpan.FromDays(7);

        public readonly string Ini = typeof(Versi).Assembly.GetName().Version.ToString(3);
        public Action Kabar = () => { };
        public DateTime Berikutnya = DateTime.MinValue;
        public bool Gagal { get; private set; }
        readonly Catatan c = Simpanan.Baca<Catatan>("versi") ?? new Catatan();
        readonly Sambungan sambungan = new Sambungan(1, 15);
        bool sibuk; string tadi = "";

        /// Nomor versi yang lebih baru dari yang kepasang. null = ini udah yang terbaru.
        public string Baru => c.terbaru != null && LebihBaru(c.terbaru, Ini) ? c.terbaru : null;
        /// Yang ditampilin di widget. Kosong = nggak ada, atau lagi ditunda.
        public string Tampil => Baru == null || c.nanti == Baru && Math.Abs(DateTime.UtcNow.Ms() - c.kapan) < Tundaan.TotalMilliseconds ? "" : Baru;

        public Versi() { if (Math.Abs(DateTime.UtcNow.Ms() - c.dicek) < Ulang.TotalMilliseconds) Berikutnya = Json.DariMs(c.dicek) + Ulang; }

        public void Tunda() => TundaSejak(DateTime.UtcNow);
        internal void TundaSejak(DateTime kapan) { if (Baru == null) return; c.nanti = Baru; c.kapan = kapan.Ms(); Simpanan.Tulis(c, "versi"); Segar(); }

        /// Dipanggil tiap menit; beneran nanya cuma kalau udah waktunya.
        public async Task Cek()
        {
            if (!string.IsNullOrEmpty(Tanya) && !sibuk && DateTime.UtcNow >= Berikutnya)
            {
                sibuk = true; string v = null;
                try { v = await Nomor(); } catch (Galat) { } finally { sibuk = false; }
                Gagal = v == null;
                if (v != null) { c.terbaru = v; c.dicek = DateTime.UtcNow.Ms(); Simpanan.Tulis(c, "versi"); Berikutnya = DateTime.UtcNow + Ulang; }
                else if (Berikutnya <= DateTime.UtcNow) Berikutnya = DateTime.UtcNow + CobaLagi;
            }
            Segar();
        }

        void Segar() { if (Tampil == tadi) return; tadi = Tampil; Kabar(); }

        async Task<string> Nomor()
        {
            var u = new Uri(Tanya);
            for (var i = 0; i < 3; i++)   // repo ganti nama: GitHub ngalihin ke halaman rilis yang baru dulu
            {
                var j = await sambungan.Ambil(u.AbsoluteUri);
                if (j.Kode == 429) { Berikutnya = Sambungan.BolehLagi(j, CobaLagi); return null; }
                if (j.Kode < 300 || j.Kode > 399 || j.Ke == null || j.Ke.GetLeftPart(UriPartial.Authority) != u.GetLeftPart(UriPartial.Authority)) return null;
                var r = Regex.Match(j.Ke.AbsolutePath, @"/releases/tag/v?([0-9]{1,4}(\.[0-9]{1,4}){1,3})\z");
                if (r.Success) return r.Groups[1].Value;
                if (!j.Ke.AbsolutePath.EndsWith("/releases/latest")) return null;
                u = j.Ke;
            }
            return null;
        }

        /// Dibandingin per angka: 0.10 lebih baru dari 0.9.
        public static bool LebihBaru(string a, string b)
        {
            int[] Angka(string s) => s.Split('.').Select(x => int.TryParse(x, out var n) ? n : 0).Concat(new int[4]).Take(4).ToArray();
            var beda = Angka(a).Zip(Angka(b), (p, q) => p.CompareTo(q)).FirstOrDefault(x => x != 0);
            return beda > 0;
        }
    }
}

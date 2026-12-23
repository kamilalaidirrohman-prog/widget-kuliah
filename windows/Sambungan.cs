using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Net.Http;
using System.Security.Cryptography;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;

namespace WidgetKuliah
{
    // Yang dipakai bareng SIX dan Edunex: sambungan internet, kunci sesi, dan simpanan terakhir. Kembarannya sambungan.swift.

    /// Pesan: nama keadaan yang dikenal halaman widget (habis, offline, jeda, dataInduk, bukanMahasiswa, berubah).
    sealed class Galat : Exception
    {
        public readonly string Pesan;
        public Galat(string pesan, string detail = null) : base(detail ?? pesan) { Pesan = pesan; }
        public static string Dari(Exception e) => (e as Galat)?.Pesan ?? "offline";
    }

    sealed class Jawaban { public int Kode; public string Isi; public Uri Dari, Ke; public double Tunggu; }

    /// Cuma GET, satu-satu, dikasih jeda, tanpa kuki dan cache. Pengalihan nggak diikutin: yang manggil yang mutusin.
    sealed class Sambungan
    {
        public double Jeda, Batas;
        DateTime terakhir = DateTime.MinValue;
        readonly HttpClient klien = new HttpClient(new HttpClientHandler { UseCookies = false, AllowAutoRedirect = false }) { Timeout = Timeout.InfiniteTimeSpan };
        static readonly string Nama = "WidgetKuliah/" + typeof(Sambungan).Assembly.GetName().Version.ToString(2) + " (widget mahasiswa, tidak resmi)";

        public Sambungan(double jeda, double batas) { Jeda = jeda; Batas = batas; }

        /// kepala: nama, nilai, nama, nilai, ...
        public async Task<Jawaban> Ambil(string alamat, params string[] kepala)
        {
            var tunggu = terakhir.AddSeconds(Jeda) - DateTime.UtcNow;
            if (tunggu > TimeSpan.Zero) await Task.Delay(tunggu);
            try
            {
                using (var q = new HttpRequestMessage(HttpMethod.Get, alamat))
                using (var batas = new CancellationTokenSource(TimeSpan.FromSeconds(Batas)))
                {
                    q.Headers.TryAddWithoutValidation("User-Agent", Nama);
                    q.Headers.TryAddWithoutValidation("Cache-Control", "no-cache");
                    for (var i = 0; i < kepala.Length; i += 2) q.Headers.TryAddWithoutValidation(kepala[i], kepala[i + 1]);
                    using (var r = await klien.SendAsync(q, batas.Token))
                    {
                        var ke = r.Headers.Location;
                        double.TryParse(r.Headers.TryGetValues("Retry-After", out var x) ? x.First() : "", out var detik);
                        return new Jawaban
                        {
                            Kode = (int)r.StatusCode, Isi = Encoding.UTF8.GetString(await r.Content.ReadAsByteArrayAsync()),
                            Dari = q.RequestUri, Ke = ke == null ? null : new Uri(q.RequestUri, ke), Tunggu = detik
                        };
                    }
                }
            }
            catch (Exception e) when (e is HttpRequestException || e is OperationCanceledException || e is IOException) { throw new Galat("offline"); }
            finally { terakhir = DateTime.UtcNow; }
        }

        /// Jawaban 429: kapan boleh nyoba lagi. Paling cepat minimal, paling lama 6 jam.
        public static DateTime BolehLagi(Jawaban j, TimeSpan minimal) =>
            DateTime.UtcNow.AddSeconds(Math.Min(Math.Max(j.Tunggu, minimal.TotalSeconds), 6 * 3600));
    }

    sealed class Akun { public string cookie, nim; }

    /// Kunci sesi SIX dan Edunex. Dikunci DPAPI: cuma akun Windows ini yang bisa buka. Nggak pernah ditulis polos.
    static class Kunci
    {
        static readonly byte[] Garam = Encoding.UTF8.GetBytes("WidgetKuliah.sesi.v1");
        static string Berkas(string n) => Path.Combine(Simpanan.Folder, n + ".kunci");
        public static Akun Baca(string n)
        {
            try { return Json.Baca<Akun>(Encoding.UTF8.GetString(ProtectedData.Unprotect(File.ReadAllBytes(Berkas(n)), Garam, DataProtectionScope.CurrentUser))); }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException || e is CryptographicException || e is ArgumentException || e is InvalidOperationException) { return null; }
        }
        public static void Simpan(Akun a, string n) => Simpanan.Berkas(Berkas(n), ProtectedData.Protect(Encoding.UTF8.GetBytes(Json.Tulis(a)), Garam, DataProtectionScope.CurrentUser));
        public static void Hapus(string n) => Simpanan.Buang(Berkas(n));
    }

    /// Jadwal, tugas, dan setelan terakhir, biar tetap tampil pas nggak ada internet.
    static class Simpanan
    {
#if UJI
        public static readonly string Folder = Environment.GetEnvironmentVariable("UJI_FOLDER");
#else
        public static readonly string Folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "WidgetKuliah");
#endif
        static string Nama(string k) => Path.Combine(Folder, k + ".json");
        public static T Baca<T>(string k) where T : class
        {
            try { return Json.Baca<T>(File.ReadAllText(Nama(k))); }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException || e is ArgumentException || e is InvalidOperationException) { return null; }
        }
        public static void Tulis(object x, string k) => Berkas(Nama(k), Encoding.UTF8.GetBytes(Json.Tulis(x)));
        public static void Hapus(string k) => Buang(Nama(k));

        /// Ditulis ke file sementara dulu: kalau mati listrik di tengah, yang lama tetap utuh.
        public static void Berkas(string p, byte[] isi)
        {
            try
            {
                Directory.CreateDirectory(Folder);
                File.WriteAllBytes(p + ".baru", isi);
                if (File.Exists(p)) File.Replace(p + ".baru", p, null); else File.Move(p + ".baru", p);
            }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { }
        }
        public static void Buang(string p) { try { File.Delete(p); } catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { } }
    }

    static class Json
    {
        static JavaScriptSerializer Alat() => new JavaScriptSerializer { MaxJsonLength = int.MaxValue };
        public static T Baca<T>(string s) => Alat().Deserialize<T>(s);
        /// Objek jadi Dictionary, daftar jadi object[].
        public static object Bebas(string s) => Alat().DeserializeObject(s);
        public static string Tulis(object x) => Alat().Serialize(x);
        /// Milidetik buat halaman widget. 0 = belum pernah.
        public static double Ms(this DateTime d) => d == DateTime.MinValue ? 0 : Math.Floor((d - Awal).TotalMilliseconds);
        public static DateTime DariMs(double ms) => ms <= 0 ? DateTime.MinValue : Awal.AddMilliseconds(ms);
        static readonly DateTime Awal = new DateTime(1970, 1, 1, 0, 0, 0, DateTimeKind.Utc);
    }
}

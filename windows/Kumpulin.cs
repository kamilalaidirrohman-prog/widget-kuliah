using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading.Tasks;

namespace WidgetKuliah
{
    // Ngumpulin tugas ke Edunex. Satu-satunya yang ngirim ke Edunex, dan cuma jalan setelah lu mencet "Ya, kumpulin". Kembarannya kumpulin.swift.
    // Urutannya niru website Edunex (dicatat proyek Edunex Plus, MIT): baca dulu, unggah file, simpan draf, kumpulin, terus baca ulang.
    // Jawaban server nggak dipercaya gitu aja: "terkumpul" cuma kalau pas dibaca ulang emang udah terkumpul.

    /// Teks null: teks draf di Edunex nggak lu ubah. Lepas: file draf lama (urutan ke-) yang nggak dibawa. Tanda: draf yang lu lihat pas ngisi.
    sealed class Kiriman { public int Id; public string Teks, Berkas, Tanda = ""; public int[] Lepas = new int[0]; }
    sealed class HasilKirim { public string hasil, pesan; }
    /// gagal (nggak ada yang kesimpen), draf (kesimpen, belum terkumpul), ragu (nggak ketahuan), atau cek (udah terkumpul, tapi ada yang perlu dilihat).
    sealed class Batal : Exception { public readonly string Hasil; public Batal(string pesan, string hasil = "gagal") : base(pesan) { Hasil = hasil; } }

    sealed partial class Edunex
    {
        static readonly Dictionary<string, string> Jenis = new Dictionary<string, string>
        {
            [".pdf"] = "application/pdf", [".doc"] = "application/msword", [".docx"] = "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
            [".xls"] = "application/vnd.ms-excel", [".xlsx"] = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", [".ppt"] = "application/vnd.ms-powerpoint",
            [".pptx"] = "application/vnd.openxmlformats-officedocument.presentationml.presentation", [".zip"] = "application/zip", [".rar"] = "application/vnd.rar", [".jpg"] = "image/jpeg", [".jpeg"] = "image/jpeg", [".png"] = "image/png"
        };
        public int? Lagi { get; private set; }   // tugas yang lagi dikumpulin
        public bool Ngirim => Lagi != null;      // daftarnya jangan diperbarui di tengah
        string pengirim;                         // akun yang ngumpulin
        [System.Runtime.InteropServices.DllImport("kernel32.dll")] static extern uint SetThreadExecutionState(uint f);

        /// hasil: beres, gagal, draf, ragu, cek. Dipanggil lagi setelah gagal aman: selalu mulai dari baca keadaan di Edunex.
        public async Task<HasilKirim> Kumpulin(Kiriman k, Action<int> maju)
        {
            var t = Daftar.tugas.FirstOrDefault(x => x.id == k.Id);
            if (Ngirim || Akun == null || t == null) return new HasilKirim { hasil = "gagal", pesan = "Belum ada yang dikirim. Login ke Edunex, lalu coba lagi." };
            Lagi = k.Id; pengirim = Akun.cookie; adaDraf = false;
            SetThreadExecutionState(0x80000001);   // laptop jangan tidur di tengah unggah
            try
            {
                while (Sibuk) await Task.Delay(100);
                await Jalanin(k, t, maju);
                return new HasilKirim { hasil = "beres", pesan = "" };
            }
            catch (Batal b) { return new HasilKirim { hasil = b.Hasil, pesan = b.Message }; }
            catch (Exception e) when (e is Galat || e is IOException || e is UnauthorizedAccessException)
            {
                var p = Galat.Dari(e);
                var sebab = p == "habis" ? "Sesi Edunex kamu berakhir. Silakan login lagi." : p == "jeda" ? "Edunex meminta jeda. Coba lagi nanti." : p == "berubah" ? "Edunex berubah sehingga widget tidak dapat melanjutkan. Kumpulkan melalui webnya." : "Edunex tidak merespons. Coba lagi.";
                return new HasilKirim { hasil = adaDraf ? "draf" : "gagal", pesan = (adaDraf ? "File tersimpan sebagai draf di Edunex, tetapi belum dikumpulkan. " : "Belum ada yang dikumpulkan. ") + sebab };
            }
            catch (Exception e)   // apa pun yang nggak kepikiran: tetap dikabarin, jangan bikin formulirnya nyangkut
            {
                Program.Catat(e);
                return new HasilKirim { hasil = "ragu", pesan = "Terjadi kesalahan pada widget, jadi hasilnya belum pasti. Periksa di Edunex sebelum mengumpulkan lagi." };
            }
            finally { Lagi = null; SetThreadExecutionState(0x80000000); }
        }
        bool adaDraf;

        async Task Jalanin(Kiriman k, Tugas t, Action<int> maju)
        {
            // 1. keadaan terbaru, bukan yang di layar
            var (a, j) = await Mentah(t);
            if (Ya(j.Ambil("is_sent")) == true)   // udah terkumpul: percobaan sebelumnya ternyata masuk, atau lu ngumpulin dari tempat lain
            {
                Beres(t.id, j);
                if (k.Berkas != null ? Berkas(j).Any(b => (b.Ambil("name") as string)?.Normalize() == Path.GetFileName(k.Berkas).Normalize()) : k.Teks == null || Html(k.Teks) == j.Ambil("answer") as string) return;
                throw new Batal("Tugas ini ternyata sudah terkumpul sebelumnya, jadi isian terbaru tidak ikut dikirim. Periksa yang terkumpul di Edunex.", "cek");
            }
            if (new[] { a.Ambil("type"), a.Ambil("tasks_type") }.OfType<string>().Any(s => s != "" && !s.Equals("PERSONAL", StringComparison.OrdinalIgnoreCase))) throw new Batal("Ini tugas kelompok. Kumpulkan melalui web Edunex.");
            var buka = a.Ambil("open_status") as string;
            if (buka == "overdue") throw new Batal("Tugas ini sudah ditutup, jadi tidak ada yang dikirim.");
            if (buka == "close" || buka == "closed") throw new Batal("Tugas ini belum dibuka oleh dosen, jadi tidak ada yang dikirim.");
            if (Tanda(j) != k.Tanda) throw new Batal("Draf tugas ini baru saja berubah di Edunex. Periksa kembali isinya, lalu kumpulkan ulang.");
            var bawa = Berkas(j).Where((_, i) => !k.Lepas.Contains(i)).ToList();
            var teks = k.Teks != null ? Html(k.Teks) : j.Ambil("answer") as string ?? "";
            if (teks == "") throw new Batal("Isi teks jawaban terlebih dahulu. Edunex mewajibkannya.");
            if (k.Berkas == null && bawa.Count == 0 && Ya(a.Ambil("file_required")) != false) throw new Batal("Pilih file tugas terlebih dahulu.");

            // 2. file
            if (k.Berkas != null) bawa.Add(new Dictionary<string, object> { ["file"] = await Unggah(k.Berkas, a, t, maju), ["name"] = Path.GetFileName(k.Berkas).Normalize() });

            // 3. draf, kalau yang di Edunex belum persis sama
            if (j == null || k.Teks != null || k.Berkas != null || k.Lepas.Length > 0)
            {
                var (_, lagi) = await Mentah(t);   // unggahnya bisa lama: pastiin nggak ada yang berubah selama itu
                if (Tanda(lagi) != k.Tanda || Ya(lagi.Ambil("is_sent")) == true) throw new Batal("Tugas ini baru saja berubah di Edunex. Periksa kembali, lalu kumpulkan ulang.");
                var kode = await Tulis(j == null ? "POST" : "PATCH", "/course/task/answers" + (j == null ? "" : "/" + Angka(j.Ambil("id"))), new { data = new { attributes = new { task_id = t.id, files = bawa, answer = teks, is_sent = 0 } } });
                if (kode >= 400 && kode < 500) throw new Batal($"Edunex menolak jawaban ini (kode {kode}). Belum ada yang dikumpulkan.");
                if (kode >= 200 && kode < 300) adaDraf = true;
                (a, j) = await Mentah(t);
                if (j == null || !Alamat(Berkas(j)).SequenceEqual(Alamat(bawa))) throw new Batal("Draf tidak tersimpan di Edunex. Belum ada yang dikumpulkan, coba lagi.");
            }
            adaDraf = true;

            // 4. kumpulin, sekali. Jawabannya nggak nyampe atau aneh: baca ulang yang mutusin
            var id = Angka(j.Ambil("id")) ?? throw new Galat("berubah", "id jawaban");
            maju(-1);
            var kode2 = await Tulis("PATCH", "/course/task/answers/" + id, new { data = new { attributes = new { is_sent = 1 } } });
            Dictionary<string, object> ulang;
            try { ulang = (await Mentah(t)).j; } catch (Exception e) when (e is Galat || e is Batal) { throw new Batal("Sudah dikirim, tetapi Edunex tidak merespons saat diperiksa ulang. Pastikan di Edunex sebelum mengumpulkan lagi.", "ragu"); }
            if (Ya(ulang.Ambil("is_sent")) != true) throw new Batal("File tersimpan sebagai draf di Edunex, tetapi belum terkumpul" + (kode2 < 400 ? "" : $" (kode {kode2})") + ". Coba lagi atau kumpulkan melalui webnya.", "draf");
            Beres(t.id, ulang);
            if (!Alamat(Berkas(ulang)).SequenceEqual(Alamat(bawa))) throw new Batal("Tugas sudah terkumpul, tetapi file tidak terlihat di Edunex. Periksa langsung di Edunex sekarang.", "cek");
            try { await Tulis("DELETE", $"/blob-storage//task/{t.id}/export", null); } catch (Galat) { }   // website Edunex juga gini: zip "download semua jawaban" punya dosen dibikin ulang
        }

        /// Udah pasti terkumpul: ditandain sekarang, nggak nunggu daftarnya berhasil diperbarui.
        void Beres(int id, Dictionary<string, object> j)
        {
            var t = Daftar.tugas.FirstOrDefault(x => x.id == id); if (t == null) return;
            t.terkumpul = true; t.balik = false; t.dikumpul = DateTime.UtcNow.Ms(); t.berkas = NamaBerkas(j);
            Simpan(Daftar); Kabar();
        }

        /// Satu tugas apa adanya dari Edunex, plus jawabannya: yang udah terkumpul, atau draf terakhir.
        async Task<(Dictionary<string, object> a, Dictionary<string, object> j)> Mentah(Tugas t)
        {
            if (!((await Ambil(AlamatTugas(t.kursus)) as Dictionary<string, object>).Ambil("data") is object[] d)) throw new Galat("berubah", "tugas " + t.kursus);
            var a = d.OfType<Dictionary<string, object>>().FirstOrDefault(x => Angka(x.Ambil("id")) == t.id).Ambil("attributes") as Dictionary<string, object>;
            if (!(a.Ambil("answers") is object[] j)) throw new Batal("Tugas ini sudah tidak ada di Edunex, jadi tidak ada yang dikirim.");
            return (a, JawabanSaya(j));
        }

        async Task<string> Unggah(string f, Dictionary<string, object> a, Tugas t, Action<int> maju)
        {
            if (!Jenis.TryGetValue(Path.GetExtension(f).ToLowerInvariant(), out var jenis)) throw new Batal("Edunex tidak menerima jenis file ini.");
            var info = new FileInfo(f);
            if (!info.Exists || info.Length == 0) throw new Batal("File tidak dapat dibaca. Mungkin sudah dipindahkan atau dihapus. Pilih lagi.");
            if (info.Length > 100000000) throw new Batal("Ukuran file lebih dari 100 MB.");
            try { using (Buka(f)) { } } catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { throw new Batal("File tidak dapat dibaca. Tutup aplikasi yang sedang menggunakan file itu, lalu coba lagi."); }
            var aku = Angka((await Ambil("/login/me") as Dictionary<string, object>).Ambil("id")) ?? throw new Galat("berubah", "/login/me");
            var tempat = new List<string> { DateTime.Now.Year.ToString(), t.kursus + "-" + (a.Ambil("course_name") as string ?? t.matkul) };
            if (a.Ambil("taskable_type") as string == "modules" && Angka(a.Ambil("taskable_id")) is int m)
            {
                var n = (((await Ambil($"/course/modules/{m}?include=") as Dictionary<string, object>).Ambil("data") as Dictionary<string, object>).Ambil("attributes") as Dictionary<string, object>).Ambil("name") as string ?? throw new Galat("berubah", "modul");
                tempat.Add(m + "-" + n);
            }
            tempat.AddRange(new[] { "task", aku.ToString(), (long)DateTime.UtcNow.Ms() + "_" + Path.GetFileNameWithoutExtension(f) });
            // "/" di nama matkul atau modul jangan jadi folder baru
            var nama = string.Join("/", tempat.Select(x => Regex.Replace(x.Normalize(), @"[\s/\\?#%]+", "-")));
            var s = await Sambungan.Kirim("POST", Api + "/blob-storage/sas", Json.Tulis(new { files = new[] { new { fileName = nama, contentType = jenis, sizeInBytes = info.Length } } }), null, null, Kepala(true));
            Periksa(s, "/blob-storage/sas");
            Dictionary<string, object> x2;
            try { x2 = ((Json.Bebas(s.Isi) as Dictionary<string, object>).Ambil("files") as Dictionary<string, object>).Ambil(nama) as Dictionary<string, object>; } catch (Exception e) when (e is ArgumentException || e is InvalidOperationException) { throw new Galat("offline"); }
            var ke = x2.Ambil("uploadUrl") as string; var dari = x2.Ambil("readUrl") as string;
            if (!Gudang(ke) || !Gudang(dari)) throw new Galat("berubah", "alamat unggah");
            maju(0);
            // Kunci sesi lu nggak ikut ke sini: alamat unggahnya udah bawa izinnya sendiri.
            var r = await Sambungan.Kirim("PUT", ke, null, f, maju, "x-ms-blob-type", "BlockBlob", "Content-Type", jenis, "Content-Disposition", "inline");
            if (r.Kode < 200 || r.Kode >= 300) throw new Batal($"File gagal diunggah (kode {r.Kode}). Belum ada yang dikumpulkan, coba lagi.");
            return dari;
        }
        internal static FileStream Buka(string f) => new FileStream(f, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);

        /// Kode jawabannya, 0 kalau nggak ada jawaban. Yang manggil selalu baca ulang.
        async Task<int> Tulis(string cara, string jalur, object isi)
        {
            Jawaban j; var kepala = Kepala(isi != null);
            try { j = await Sambungan.Kirim(cara, Api + jalur, isi == null ? null : Json.Tulis(isi), null, null, kepala); } catch (Galat) { return 0; }
            return j.Kode == 401 ? throw new Galat("habis") : j.Kode;
        }
        /// Ganti akun di tengah: berhenti.
        string[] Kepala(bool isi) => Akun?.cookie == null || Akun.cookie != pengirim ? throw new Galat("habis") : new[] { "Authorization", "Bearer " + pengirim, "Accept", "application/json" }.Concat(isi ? new[] { "Content-Type", "application/json" } : new string[0]).ToArray();

        static bool Gudang(string u)
        {
#if UJI
            if (u != null && u.StartsWith(uji + "/")) return true;
#endif
            return Uri.TryCreate(u, UriKind.Absolute, out var x) && x.Scheme == "https" && x.Host.EndsWith(".blob.core.windows.net");
        }
        static Dictionary<string, object> JawabanSaya(IEnumerable<object> j)
        {
            var x = j.OfType<Dictionary<string, object>>().ToList();
            return x.FirstOrDefault(b => Ya(b.Ambil("is_sent")) == true) ?? x.OrderByDescending(b => b.Ambil("updated_at") as string ?? "", StringComparer.Ordinal).FirstOrDefault();
        }
        /// Daftar file di satu jawaban. Bentuk yang nggak dikenal = berhenti, jangan dianggap kosong terus ketimpa.
        static List<Dictionary<string, object>> Berkas(Dictionary<string, object> j)
        {
            var f = j.Ambil("files"); if (f == null) return new List<Dictionary<string, object>>();
            var x = (f as object[])?.Select(b => b as Dictionary<string, object>).ToList();
            return x != null && x.All(b => b.Ambil("file") is string) ? x : throw new Galat("berubah", "file jawaban");
        }
        static string[] NamaBerkas(Dictionary<string, object> j) => (j.Ambil("files") as object[] ?? new object[0]).OfType<Dictionary<string, object>>().Select(b => b.Ambil("name") as string ?? b.Ambil("file_name") as string ?? "File").ToArray();
        /// Alamat file tanpa tanda tangannya: buntut setelah "?" bisa beda tiap dibaca, file-nya tetap sama.
        static IEnumerable<string> Alamat(List<Dictionary<string, object>> f) => f.Select(b => Uri.UnescapeDataString(((string)b["file"]).Split('?')[0])).OrderBy(x => x, StringComparer.Ordinal);
        static string Tanda(Dictionary<string, object> j) => j == null ? "" : (Angka(j.Ambil("id")) ?? 0) + " " + (j.Ambil("updated_at") as string ?? "");
        /// Teks biasa jadi HTML yang sama kayak ketikan di website: satu <p> tiap paragraf.
        public static string Html(string t)
        {
            var aman = t.Replace("&", "&amp;").Replace("<", "&lt;").Replace(">", "&gt;").Replace("\r\n", "\n");
            return string.Concat(aman.Split(new[] { "\n\n" }, StringSplitOptions.None).Select(p => p.Trim()).Where(p => p != "").Select(p => "<p>" + p.Replace("\n", "<br>") + "</p>"));
        }
    }
}

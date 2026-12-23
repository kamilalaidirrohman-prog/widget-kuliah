# Widget Kuliah

Widget buat Mac dan Windows 11 yang nempel di wallpaper. Isinya jadwal kuliah dari SIX dan daftar tugas dari Edunex, jadi lu nggak perlu buka dua website itu cuma buat ngecek kelas berikutnya di ruang mana.

<a href="gambar/video.mp4"><img src="gambar/video.gif" width="100%" alt="Cuplikan video: widget nempel di wallpaper laptop, kelihatan di samping laporan yang lagi diketik, dan ikut gelap pas malam"></a>

**[Tonton videonya](gambar/video.mp4)** (45 detik, ada suaranya)

<p>
  <img src="gambar/siang.png" width="49%" alt="Widget siang hari: kelas Fisika Dasar IIA lagi jalan di ruang 7602, dan tiga tugas belum dikumpulin">
  <img src="gambar/sore.png" width="49%" alt="Widget sore hari dengan tema gelap: semua kelas udah beres">
</p>

*Data di gambar dan video cuma contoh.*

> **Ini bukan aplikasi resmi ITB.** Yang bikin mahasiswa, dan nggak ada hubungannya sama ITB maupun pengelola SIX dan Edunex. Lu pakai dengan akun dan risiko lu sendiri. Buat hal penting kayak deadline dan absensi, tetap cek website aslinya.

## Yang bisa dilakuin

- Lihat kelas tujuh hari ke depan: jam, ruang, dan kelas mana yang lagi jalan.
- Lihat tugas yang belum dikumpulin. Arahin kursor ke tugasnya buat lihat deadline lengkap dan sisa waktunya.
- Baca petunjuk tugas, terus buka Edunex dari situ.
- Hapus tugas yang telat lebih dari seminggu dari widget. Di Edunex tugasnya tetap ada, dan bisa dibalikin kapan aja.

Widget ini cuma baca. Absen dan ngumpulin tugas tetap lewat SIX dan Edunex.

## Cara pasang

### Mac

Butuh macOS 14 (Sonoma) ke atas.

1. Buka halaman [Releases](../../releases/latest), terus download file `Widget-Kuliah-….zip` yang nggak ada tulisan Windows-nya.
2. Klik dua kali zip-nya, terus pindahin **Widget Kuliah** ke folder **Applications**.
3. Buka aplikasinya. Mac bakal nolak, karena aplikasi ini nggak didaftarin ke Apple (daftarnya berbayar). Tutup aja pesannya, jangan dipindahin ke Trash.
4. Buka **System Settings > Privacy & Security**, gulir ke bawah, terus klik **Open Anyway** (**Tetap Buka** kalau Mac lu bahasa Indonesia). Kalau ditanya sekali lagi, klik **Open**. Ini cukup sekali tiap versi. Penjelasan dari Apple ada [di sini](https://support.apple.com/id-id/102445).
5. Widgetnya muncul di wallpaper. Kalau nggak kelihatan, sembunyiin dulu jendela yang lagi kebuka.

### Windows

Butuh Windows 11.

1. Buka halaman [Releases](../../releases/latest), terus download file `Widget-Kuliah-…-Windows.zip`.
2. Klik kanan zip-nya, pilih **Extract All**. Taruh folder **Widget Kuliah** di tempat yang nggak bakal lu pindah-pindahin, misalnya di Documents.
3. Buka foldernya, klik dua kali **WidgetKuliah**. Windows bisa nampilin layar biru "Windows protected your PC", karena aplikasi ini nggak ditandatangani (sertifikatnya berbayar). Klik **More info**, terus **Run anyway**.
4. Widgetnya muncul di pojok kanan atas desktop. Kalau ketutupan jendela, tekan **Win + D**.

Kalau tombol **Run anyway** nggak ada, kemungkinan **Smart App Control** di laptop lu nyala. Fitur itu nolak aplikasi yang nggak ditandatangani. Jangan dimatiin cuma demi widget ini.

### Ragu?

Kalau lu ragu buka aplikasi yang nggak didaftarin, itu wajar. Kodenya kebuka semua di sini, dan lu bisa [rakit sendiri](#rakit-sendiri).

### Login

Klik **Login ke akun ITB** buat jadwal, dan **Login ke Edunex** buat tugas. Loginnya dua kali karena SIX dan Edunex memang terpisah. Yang kebuka halaman login ITB yang asli, dan alamatnya selalu kelihatan di judul jendela.

### Biar kebuka sendiri

Di Mac: buka **System Settings > General > Login Items & Extensions**, klik **+** di bagian *Open at Login*, terus pilih Widget Kuliah.

Di Windows: klik kanan di widget, terus centang **Buka otomatis pas Windows nyala**.

## Cara pakai

- **Geser widget:** tahan bagian langitnya, terus tarik.
- **Menu:** klik kanan di widget. Di situ ada ukuran, perbarui sekarang, keluar akun, dan tutup aplikasi. Di Windows menunya juga ada di ikon kecil dekat jam.
- **Intip jam lain:** geser orang yang lagi jalan di gambar.

## Data lu ke mana aja

- Password lu nggak pernah dibaca atau disimpan widget. Lu ngetiknya di halaman login ITB.
- Setelah login, yang disimpan cuma kunci sesi, sama NIM lu buat buka halaman jadwal. Di Mac tempatnya di Keychain, penyimpanan password bawaannya. Di Windows filenya dikunci pakai enkripsi bawaan Windows, jadi cuma akun Windows lu yang bisa buka.
- Jadwal dan tugas terakhir disimpan di laptop lu, biar tetap tampil pas nggak ada internet.
- Widget cuma nyambung ke server SIX dan Edunex, plus halaman login Microsoft punya ITB pas lu login. Nggak ada server lain dan nggak ada pelacak dari widget ini. Di Windows, komponen WebView2 punya Microsoft yang dipakai buat nampilin halaman bisa nyambung sendiri ke Microsoft, misalnya buat cek keamanan halaman login. Yang bikin widget ini nggak nerima data apa pun.
- Jadwal diambil tiap 12 jam dan tugas tiap 15 menit. Permintaannya satu-satu, biar nggak ngebebanin server kampus.

Siapa pun yang bisa pakai akun Mac atau Windows lu juga bisa lihat isi widgetnya. Jangan dipasang di laptop bareng.

## Kalau ada masalah

| Yang kejadian | Yang bisa dicoba |
|---|---|
| Diminta login lagi setelah ganti versi (Mac) | Normal. Mac nganggep versi baru sebagai aplikasi lain, jadi kunci sesi lama nggak bisa dibuka. |
| "Sesi habis" | Klik **Login lagi**. |
| "Edunex lagi mati" | Servernya nggak ngejawab. Widget nyoba lagi sendiri tiap 30 menit. |
| "SIX minta lu ngisi Pengkinian Data Induk dulu" | Isi dulu di website SIX, terus klik kanan dan pilih **Perbarui jadwal sekarang**. |
| "Halaman SIX berubah" atau "Data Edunex berubah" | Website-nya diubah dan widget belum ngikutin. Laporin lewat Issues. |
| Jadwal kosong padahal ada kelas | Cek dulu di SIX. Kalau di sana ada, laporin lewat Issues. |

Pas ngelapor, tulis versi macOS atau Windows dan jenis laptop lu. **Jangan kirim NIM, password, atau screenshot yang ada data pribadinya.** Halaman Issues bisa dilihat semua orang.

## Cara hapus

1. Klik kanan di widget, pilih **Keluar dari SIX** dan **Keluar dari Edunex**. Ini ngehapus kunci sesi, jadwal, dan daftar tugasnya.
2. Klik kanan lagi, pilih **Keluar dari Widget Kuliah**.
3. Di Mac: pindahin aplikasinya ke Trash. Kalau tadi didaftarin di Login Items, hapus juga dari situ.

   Di Windows: sebelum langkah 2, hapus centang **Buka otomatis pas Windows nyala**. Setelah aplikasinya ketutup, hapus folder **Widget Kuliah**, terus hapus juga folder `%LOCALAPPDATA%\WidgetKuliah`.

## Yang belum dites

Sejauh ini baru dipakai di satu Mac (chip Apple, macOS 27) dengan satu akun mahasiswa. Versi buat Mac Intel dan macOS 14 sampai 26 ada di zip yang sama, tapi belum pernah dicoba di Mac aslinya.

Versi Windows dites otomatis di Windows 11 (chip ARM) dan Windows Server 2025 (chip Intel/AMD, sekeluarga sama Windows 11 24H2), lawan SIX dan Edunex tiruan. Login ke akun ITB yang asli di Windows belum pernah dicoba. Kalau lu yang pertama, kabarin lewat Issues ya, berhasil atau nggak.

Jurusan lain juga bisa punya bentuk jadwal yang belum pernah ketemu.

## Rakit sendiri

### Mac

Butuh alat developer Apple. Kalau belum ada, jalanin `xcode-select --install`.

```bash
./build.sh           # jadi "Widget Kuliah.app" di folder ini
./build.sh pasang    # sekalian dipasang ke ~/Applications dan dibuka
./build.sh zip       # sekalian dibungkus jadi zip
uji/jalan.sh         # semua tes, lawan SIX dan Edunex tiruan di Mac lu
```

### Windows

Butuh [.NET SDK](https://dotnet.microsoft.com/download), plus Python buat tesnya.

```powershell
windows\rakit.ps1     # jadi folder dan zip di windows\jadi
windows\uji.ps1       # semua tes; jangan pegang mouse dulu
```

### Isi kodenya

| File | Isinya |
|---|---|
| `main.swift` | jendela widget, menu, posisi kursor |
| `login.swift` | jendela login |
| `sambungan.swift` | koneksi internet, Keychain, simpanan |
| `six.swift`, `web/six.js` | ngambil dan baca jadwal |
| `edunex.swift` | ngambil dan baca tugas |
| `web/index.html` | tampilan, dipakai Mac dan Windows |
| `uji.swift`, `uji/` | tes |
| `windows/` | versi Windows (C#), nama filenya ngikutin yang di atas; jendelanya di `Program.cs` |

## Lisensi

[MIT](LICENSE). Cara baca halaman SIX dan contoh data di `uji/rekaman` berasal dari proyek Edunex Plus, juga [MIT](uji/rekaman/LICENSE). Nama ITB, SIX, dan Edunex milik pemiliknya masing-masing.

# Widget Kuliah

Widget buat Mac dan Windows 11 yang nempel di wallpaper. Isinya jadwal kuliah dari SIX dan daftar tugas dari Edunex, jadi lu nggak perlu buka dua website itu cuma buat ngecek kelas berikutnya di ruang mana.

https://github.com/user-attachments/assets/482db2f9-cee1-4eca-89af-5ba9e753a8be

<p>
  <img src="gambar/siang.png" width="49%" alt="Widget siang hari: kelas Fisika Dasar IIA lagi jalan di ruang 7602 dengan tombol Tandai hadir, dan empat tugas belum dikumpulin">
  <img src="gambar/sore.png" width="49%" alt="Widget sore hari dengan tema gelap: semua kelas udah selesai dan kehadiran udah tercatat di SIX">
</p>

*Data di gambar dan video cuma contoh.*

> **Ini bukan aplikasi resmi ITB.** Yang bikin mahasiswa, dan nggak ada hubungannya sama ITB maupun pengelola SIX dan Edunex. Lu pakai dengan akun dan risiko lu sendiri. Buat hal penting kayak deadline dan absensi, tetap cek website aslinya.

## Yang bisa dilakuin

- Lihat kelas tujuh hari ke depan: jam, ruang, dan kelas mana yang lagi jalan.
- **Tandai hadir langsung dari widget.** Tombolnya muncul di kelas yang lagi jalan, pas tombol yang sama nyala di SIX.
- **Kumpulin tugas langsung dari widget.** Taruh file-nya di tugasnya, isi teks jawaban, terus klik **Kumpulkan**.
- Lihat tugas yang belum dikumpulin. Arahin kursor ke tugasnya buat lihat deadline lengkap dan sisa waktunya.
- Baca petunjuk tugas, terus buka Edunex dari situ.
- Hapus tugas yang telat lebih dari seminggu dari widget. Di Edunex tugasnya tetap ada, dan bisa dibalikin kapan aja lewat menu klik kanan.

### Soal tandai hadir

Widget nggak pernah mencet sendiri. Selama kelas jalan, dia ngecek tiap 2 menit apakah tombolnya udah nyala di SIX. Setelah lu klik **Tandai hadir** terus **Saya di kelas**, widget mencet tombol asli di halaman SIX, sekali. Tulisan "Sudah tercatat di SIX" baru muncul kalau hitungan hadir lu di SIX beneran nambah. Kalau belum, widget bilang apa adanya dan lu bisa buka SIX dari situ.

Pencet cuma kalau lu beneran ada di kelasnya.

### Soal ngumpulin tugas

Yang dikirim cuma file dan teks yang kelihatan di layar, setelah lu klik **Ya, kumpulkan**. Habis itu widget baca ulang tugasnya di Edunex, dan baru bilang terkumpul kalau di sana emang udah terkumpul. Kalau putus di tengah jalan, dikasih tahu sampai mana: belum ada yang dikirim, baru jadi draf, atau perlu lu cek sendiri.

- Jenis file: PDF, Word, Excel, PowerPoint, ZIP, RAR, JPG, PNG. Paling besar 100 MB.
- Satu file sekali kumpul. Kalau lebih, jadiin ZIP dulu.
- Naruh file yang namanya sama kayak di draf lu berarti gantiin yang lama.
- Teks jawaban wajib diisi, ngikutin aturan Edunex. Kalau draf lu di Edunex ada gambar, tabel, atau tautannya, teksnya dikirim utuh dan cuma bisa diubah di web Edunex.
- Setelah terkumpul, nggak bisa diganti dari widget.
- Tugas kelompok tetap lewat web Edunex.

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

Di Windows: klik kanan di widget, terus centang **Buka otomatis saat Windows dinyalakan**.

## Cara pakai

- **Geser widget:** tahan bagian langitnya, terus tarik.
- **Menu:** klik kanan di widget. Di situ ada ukuran, perbarui sekarang, keluar akun, dan tutup aplikasi. Di Windows menunya juga ada di ikon kecil dekat jam.
- **Intip jam lain:** geser orang yang lagi jalan di gambar.
- **Ganti versi:** kalau ada versi baru, di pojok kanan atas widget muncul "Ada versi baru". Klik **Unduh** buat buka halaman Releases, atau **Nanti** biar diingetin lagi seminggu kemudian. Widget nggak pernah ganti versinya sendiri. (Baru ada di versi 0.9.1 ke atas.)

  Cara gantinya: tutup dulu widgetnya lewat menu klik kanan, terus download dan pasang kayak di atas, timpa yang lama. Di Mac lu bakal diminta login lagi.

## Data lu ke mana aja

- Password lu nggak pernah dibaca atau disimpan widget. Lu ngetiknya di halaman login ITB.
- Setelah login, yang disimpan cuma kunci sesi, sama NIM lu buat buka halaman jadwal. Di Mac tempatnya di Keychain, penyimpanan password bawaannya. Di Windows filenya dikunci pakai enkripsi bawaan Windows, jadi cuma akun Windows lu yang bisa buka.
- Jadwal dan tugas terakhir disimpan di laptop lu, biar tetap tampil pas nggak ada internet.
- Widget cuma nyambung ke server SIX dan Edunex, plus halaman login Microsoft punya ITB pas lu login. Sehari sekali dia juga ngecek halaman Releases di GitHub ini, cuma buat baca nomor versi terbarunya. Data lu nggak ikut dikirim, tapi kayak buka website biasa, GitHub bisa lihat alamat internet dan versi widget lu. Nggak ada server lain dan nggak ada pelacak dari widget ini. Di Windows, komponen WebView2 punya Microsoft yang dipakai buat nampilin halaman bisa nyambung sendiri ke Microsoft, misalnya buat cek keamanan halaman login. Yang bikin widget ini nggak nerima data apa pun.
- File tugas dikirim ke tempat penyimpanan yang ditunjuk Edunex (Microsoft Azure), sama kayak kalau lu ngumpulin lewat webnya.
- Jadwal diambil tiap 12 jam dan tugas tiap 15 menit. Pas ada kelas, status tombol hadirnya dicek tiap 2 menit. Permintaannya satu-satu, biar nggak ngebebanin server kampus.

Siapa pun yang bisa pakai akun Mac atau Windows lu juga bisa lihat isi widgetnya. Jangan dipasang di laptop bareng.

## Kalau ada masalah

| Yang kejadian | Yang bisa dicoba |
|---|---|
| Diminta login lagi setelah ganti versi (Mac) | Normal. Mac nganggep versi baru sebagai aplikasi lain, jadi kunci sesi lama nggak bisa dibuka. |
| "Sesi berakhir" | Klik **Login lagi**. |
| "Edunex sedang tidak aktif" | Servernya nggak ngejawab. Widget nyoba lagi sendiri tiap 30 menit. |
| "Isi Pengkinian Data Induk" | Isi dulu di website SIX, terus klik kanan dan pilih **Perbarui jadwal sekarang**. |
| "Halaman SIX berubah" atau "Data Edunex berubah" | Website-nya diubah dan widget belum ngikutin. Laporin lewat Issues. |
| Tombol **Tandai hadir** nggak muncul | Berarti di SIX juga belum nyala, atau kelasnya nggak punya tombol. Tunggu paling lama 2 menit, terus cek di SIX. |
| "Jumlah kehadiran kamu di SIX belum bertambah" | SIX belum nyatet kehadiran lu. Klik **Periksa di SIX** dan pastiin sendiri. Widget ngecek lagi tiap 15 menit sampai harinya ganti. |
| Jadwal kosong padahal ada kelas | Cek dulu di SIX. Kalau di sana ada, laporin lewat Issues. |

Pas ngelapor, tulis versi macOS atau Windows dan jenis laptop lu. **Jangan kirim NIM, password, atau screenshot yang ada data pribadinya.** Halaman Issues bisa dilihat semua orang.

## Cara hapus

1. Klik kanan di widget, pilih **Keluar dari SIX** dan **Keluar dari Edunex**. Ini ngehapus kunci sesi, jadwal, dan daftar tugasnya.
2. Klik kanan lagi, pilih **Keluar dari Widget Kuliah**.
3. Di Mac: pindahin aplikasinya ke Trash. Kalau tadi didaftarin di Login Items, hapus juga dari situ.

   Di Windows: sebelum langkah 2, hapus centang **Buka otomatis saat Windows dinyalakan**. Setelah aplikasinya ketutup, hapus folder **Widget Kuliah**, terus hapus juga folder `%LOCALAPPDATA%\WidgetKuliah`.

## Yang belum dites

Sejauh ini baru dipakai di satu Mac (chip Apple, macOS 27) dengan satu akun mahasiswa. Versi buat Mac Intel dan macOS 14 sampai 26 ada di zip yang sama, tapi belum pernah dicoba di Mac aslinya.

Tandai hadir dan ngumpulin tugas **baru dites lawan SIX dan Edunex tiruan**. Bentuk tombol hadir SIX yang asli belum pernah bisa dicoba, karena cuma muncul pas ada kelas. Sampai ada yang mastiin, cek lagi di SIX atau Edunex setelah pakai dua fitur ini.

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
| `hadir.swift` | tandai hadir |
| `edunex.swift` | ngambil dan baca tugas |
| `kumpulin.swift` | ngumpulin tugas |
| `versi.swift` | ngecek versi baru |
| `web/index.html` | tampilan, dipakai Mac dan Windows |
| `uji.swift`, `uji/` | tes |
| `windows/` | versi Windows (C#), nama filenya ngikutin yang di atas; jendelanya di `Program.cs` |

## Lisensi

[MIT](LICENSE). Cara baca halaman SIX, urutan ngumpulin tugas, dan contoh data di `uji/rekaman` berasal dari proyek Edunex Plus, juga [MIT](uji/rekaman/LICENSE). Nama ITB, SIX, dan Edunex milik pemiliknya masing-masing.

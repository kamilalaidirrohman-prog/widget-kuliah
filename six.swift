import Foundation

// Ngambil jadwal dari SIX pakai sesi lu sendiri. Di sini cuma GET, satu halaman tiap 2 detik paling cepat. Tandai hadir ada di hadir.swift.
// SIX nggak punya API, jadi yang dibaca halaman yang sama kayak di browser (pembacanya web/six.js).

struct Kelas: Codable {
    var tgl: String, mulai: Int, selesai: Int, kode: String, nama: String, jenis: String, ruang: String, id: String
}
struct Jadwal: Codable { var kelas: [Kelas] = [], gagal: [String] = [], bulan: [String] = [], waktu = Date.distantPast }
/// Yang dibutuhin buat alamat halaman SIX, plus hitungan hadir per kode kuliah. Cuma di memori.
struct Diri { var nim: String, sid: String, term: String, hitung: [String: Int] }

@MainActor final class Six {
    #if TEST
    nonisolated static let asal = ProcessInfo.processInfo.environment["UJI_SIX"] ?? "https://six.itb.ac.id"
    #else
    nonisolated static let asal = "https://six.itb.ac.id"
    #endif
    static let ulang: TimeInterval = 12 * 3600, cobaLagi: TimeInterval = 15 * 60

    var baca: (String, String, String) async throws -> [String: Any] = { _, _, _ in [:] }   // six.js
    var kabar: () -> Void = {}
    private(set) var akun = Kunci.baca("six")
    let jendela = JendelaSix()
    var hadir: [String: Hadir] = Simpanan.baca("hadir") ?? [:] { didSet { Simpanan.tulis(hadir, "hadir") } }
    var ngurusHadir = false, nandain: String?   // nandain: kelas yang tombolnya baru lu pencet
    private var dikenal: Diri?
    private(set) var jadwal = Jadwal()
    private(set) var pesan = "", sibuk = false
    var berikutnya = Date.distantPast
    let sambungan = Sambungan(jeda: 2, batas: 15)

    init() {
        jadwal = Simpanan.baca("jadwal") ?? jadwal
        hadir = hadir.mapValues { var h = $0; if h.keadaan == "kirim" { h.keadaan = "ragu"; h.dipencet = true }; return h }   // aplikasinya ketutup pas lagi mencet
        if akun == nil, !jadwal.bulan.isEmpty { pesan = "habis" }
        if akun != nil { berikutnya = jadwal.waktu + Six.ulang }
    }

    func masuk(_ cookie: String) async {
        akun = Akun(cookie: cookie, nim: nil); dikenal = nil
        Kunci.simpan(akun!, "six")
        berikutnya = .distantPast
        await perbarui()
    }

    func keluar() {
        jendela.tutup()
        akun = nil; dikenal = nil; jadwal = Jadwal(); pesan = ""; hadir = [:]
        Kunci.hapus("six"); Simpanan.hapus("jadwal"); Simpanan.hapus("hadir")
        kabar()
    }

    /// Dipanggil tiap menit; beneran jalan cuma kalau udah waktunya.
    func cek() async { if akun != nil, Date() >= berikutnya { await perbarui() } }

    func perbarui() async {
        guard !sibuk, let awal = akun else { return }
        if pesan == "jeda", Date() < berikutnya { return kabar() }   // SIX minta jeda: jangan ditembus
        sibuk = true; kabar()
        defer { sibuk = false; kabar() }
        do {
            let d = try await diri(segar: true), nim = d.nim, sid = d.sid, term = d.term
            var baru = Jadwal()
            let cal = Calendar.current, kini = Date()
            var minta = [bulan(kini)]
            let akhir = bulan(cal.date(byAdding: .day, value: 6, to: kini)!)
            if akhir != minta[0] { minta.append(akhir) }
            for (i, b) in minta.enumerated() {
                let j = try await bacaan("jadwal", "/app/mahasiswa:\(nim)+\(term)/kelas/jadwal/mahasiswa/\(sid)?bulan=\(b)", b)
                let d = try JSONSerialization.data(withJSONObject: ["kelas": j["kelas"], "gagal": j["gagal"], "bulan": [j["bulan"]], "waktu": 0] as [String: Any?] as [String: Any])
                let isi = try JSONDecoder().decode(Jadwal.self, from: d)
                // Kotak bulan juga nampilin ujung bulan sebelahnya: ambil punya bulannya sendiri aja.
                let milik = { (t: String) in t.replacingOccurrences(of: "-", with: "").hasPrefix(isi.bulan[0]) }
                if !baru.bulan.contains(isi.bulan[0]) {
                    baru.kelas += isi.kelas.filter { milik($0.tgl) }; baru.gagal += isi.gagal.filter(milik); baru.bulan += isi.bulan
                }
                if i == 0, minta.count > 1, !((j["tab"] as? [String]) ?? []).contains(minta[1]) { break }
            }
            guard akun?.cookie == awal.cookie else { return }   // keburu keluar atau ganti akun
            baru.waktu = Date()
            jadwal = baru; pesan = ""
            if awal.nim != nim { akun = Akun(cookie: awal.cookie, nim: nim); Kunci.simpan(akun!, "six") }
            Simpanan.tulis(baru, "jadwal")
            berikutnya = Date() + Six.ulang
        } catch {
            guard akun?.cookie == awal.cookie else { return }
            berikutnya = max(berikutnya, Date() + Six.cobaLagi)
            pesan = (error as? Galat ?? .offline).pesan
            if pesan == "habis" { akun = nil; Kunci.hapus("six") }
        }
    }

    /// Gagal pas ngurus hadir: cuma sesi habis dan minta jeda yang ngubah keadaan widget. Sisanya dicoba lagi 2 menit kemudian.
    func batal(_ e: Error, _ awal: Akun) {
        guard akun?.cookie == awal.cookie else { return }
        switch e as? Galat { case .habis: pesan = "habis"; akun = nil; Kunci.hapus("six"); case .jeda: pesan = "jeda"; default: break }
    }

    func diri(segar: Bool = false) async throws -> Diri {
        if !segar, let d = dikenal { return d }
        let awal = akun?.cookie
        var n = akun?.nim ?? dikenal?.nim
        if n == nil { n = try await bacaan("home", "/home", "")["nim"] as? String }
        guard let nim = n else { throw Galat.berubah("home") }
        let s = try await bacaan("status", "/app/mahasiswa:\(nim)/statusmhs", nim)
        guard let sid = s["sid"] as? String, let term = s["term"] as? String else { throw Galat.berubah("status") }
        let d = Diri(nim: nim, sid: sid, term: term, hitung: s["hitung"] as? [String: Int] ?? [:])
        guard awal == akun?.cookie else { throw Galat.habis }   // keburu keluar atau ganti akun
        dikenal = d
        return d
    }

    private func bulan(_ d: Date) -> String {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: d)
        return String(format: "%04d%02d", c.year!, c.month!)
    }

    /// jendela: isi jendela kelas, yang diminta SIX sendiri lewat skripnya. Bentuknya potongan halaman, bukan halaman utuh.
    func bacaan(_ apa: String, _ jalur: String, _ a: String, jendela: Bool = false) async throws -> [String: Any] {
        let r = try await baca(apa, try await ambil(jalur, jendela: jendela), a)
        switch r["galat"] as? String {
        case nil: return r
        case "bukanMahasiswa": throw Galat.bukanMahasiswa
        default: throw Galat.berubah(r["detail"] as? String ?? apa)
        }
    }

    private func ambil(_ jalur: String, jendela: Bool = false, lompat: Int = 0) async throws -> String {
        guard let cookie = akun?.cookie, let u = URL(string: Six.asal + jalur) else { throw Galat.habis }
        let (d, h) = try await sambungan.ambil(u, ["Cookie": cookie, "Accept": "text/html,application/xhtml+xml", "Accept-Language": "id-ID,id;q=0.9"].merging(jendela ? ["X-Requested-With": "XMLHttpRequest"] : [:]) { a, _ in a })
        switch h.statusCode {
        case 300..<400:
            let tuju = URL(string: h.value(forHTTPHeaderField: "Location") ?? "", relativeTo: u)?.absoluteURL
            guard let t = tuju else { throw Galat.habis }
            if t.host != u.host {   // Wi-Fi kampus minta login dulu: alamatnya bawa halaman yang diminta
                throw (t.absoluteString.removingPercentEncoding ?? "").contains(u.path) && t.host?.contains("microsoft") != true ? Galat.offline : Galat.habis
            }
            if t.path.hasPrefix("/login") { throw Galat.habis }
            if t.path.range(of: "controlpanel|datainduk|ktm|pddikti", options: [.regularExpression, .caseInsensitive]) != nil { throw Galat.dataInduk }
            guard lompat < 3 else { throw Galat.berubah("dialihkan terus") }
            return try await ambil(t.path + (t.query.map { "?" + $0 } ?? ""), jendela: jendela, lompat: lompat + 1)
        case 401: throw Galat.habis
        case 429:
            berikutnya = Sambungan.bolehLagi(h, minimal: Six.cobaLagi)
            throw Galat.jeda
        case 500...: throw Galat.offline
        case 400...: throw Galat.berubah("jawaban \(h.statusCode)")
        default: break
        }
        let t = String(decoding: d, as: UTF8.self)
        let ada = { (p: String) in t.range(of: p, options: [.regularExpression, .caseInsensitive]) != nil }
        if !ada("href=[\"']/logout\\b") {
            if ada("http-equiv=[\"']refresh") { throw Galat.offline }   // halaman login Wi-Fi
            if ada("href=[\"'](https://six\\.itb\\.ac\\.id)?/login\\b") { throw Galat.habis }
        }
        if !jendela, !ada("</html\\s*>") { throw Galat.offline }   // kepotong di jalan
        return t
    }

    /// Yang dikirim ke halaman widget: jadwal dan keadaannya, tanpa NIM dan tanpa kunci sesi.
    var isi: String {
        struct Isi: Encodable { let masuk: Bool, sibuk: Bool, pesan: String, waktu: Double, kelas: [Kelas], gagal: [String], bulan: [String], hadir: [String: [String]] }
        return json(Isi(masuk: akun != nil, sibuk: sibuk, pesan: pesan, waktu: jadwal.waktu.ms, kelas: jadwal.kelas, gagal: jadwal.gagal, bulan: jadwal.bulan, hadir: Dictionary(uniqueKeysWithValues: hadir.map { ($0, [$0 == nandain && $1.keadaan == "buka" ? "kirim" : $1.keadaan, $1.catatan]) })))
    }
}

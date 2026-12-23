import Foundation

// Ngambil jadwal dari SIX pakai sesi lu sendiri. Cuma GET, satu halaman tiap 2 detik paling cepat.
// SIX nggak punya API, jadi yang dibaca halaman yang sama kayak di browser (pembacanya web/six.js).

struct Kelas: Codable {
    var tgl: String, mulai: Int, selesai: Int, kode: String, nama: String, jenis: String, ruang: String, id: String
}
struct Jadwal: Codable { var kelas: [Kelas] = [], gagal: [String] = [], bulan: [String] = [], waktu = Date.distantPast }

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
    private(set) var jadwal = Jadwal()
    private(set) var pesan = "", sibuk = false
    var berikutnya = Date.distantPast
    private let sambungan = Sambungan(jeda: 2, batas: 15)

    init() {
        jadwal = Simpanan.baca("jadwal") ?? jadwal
        if akun == nil, !jadwal.bulan.isEmpty { pesan = "habis" }
        if akun != nil { berikutnya = jadwal.waktu + Six.ulang }
    }

    func masuk(_ cookie: String) async {
        akun = Akun(cookie: cookie, nim: nil)
        Kunci.simpan(akun!, "six")
        berikutnya = .distantPast
        await perbarui()
    }

    func keluar() {
        akun = nil; jadwal = Jadwal(); pesan = ""
        Kunci.hapus("six"); Simpanan.hapus("jadwal")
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
            var a = awal
            let nimLama = a.nim
            if a.nim == nil { a.nim = try await bacaan("home", "/home", "")["nim"] as? String }
            guard let nim = a.nim else { throw Galat.berubah("home") }
            let s = try await bacaan("status", "/app/mahasiswa:\(nim)/statusmhs", nim)
            guard let sid = s["sid"] as? String, let term = s["term"] as? String else { throw Galat.berubah("status") }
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
            jadwal = baru; pesan = ""; akun = a
            if nimLama != nim { Kunci.simpan(a, "six") }
            Simpanan.tulis(baru, "jadwal")
            berikutnya = Date() + Six.ulang
        } catch {
            guard akun?.cookie == awal.cookie else { return }
            berikutnya = max(berikutnya, Date() + Six.cobaLagi)
            pesan = (error as? Galat ?? .offline).pesan
            if pesan == "habis" { akun = nil; Kunci.hapus("six") }
        }
    }

    private func bulan(_ d: Date) -> String {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: d)
        return String(format: "%04d%02d", c.year!, c.month!)
    }

    private func bacaan(_ apa: String, _ jalur: String, _ a: String) async throws -> [String: Any] {
        let r = try await baca(apa, try await ambil(jalur), a)
        switch r["galat"] as? String {
        case nil: return r
        case "bukanMahasiswa": throw Galat.bukanMahasiswa
        default: throw Galat.berubah(r["detail"] as? String ?? apa)
        }
    }

    private func ambil(_ jalur: String, lompat: Int = 0) async throws -> String {
        guard let cookie = akun?.cookie, let u = URL(string: Six.asal + jalur) else { throw Galat.habis }
        let (d, h) = try await sambungan.ambil(u, ["Cookie": cookie, "Accept": "text/html,application/xhtml+xml", "Accept-Language": "id-ID,id;q=0.9"])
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
            return try await ambil(t.path + (t.query.map { "?" + $0 } ?? ""), lompat: lompat + 1)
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
        if !ada("</html\\s*>") { throw Galat.offline }   // kepotong di jalan
        return t
    }

    /// Yang dikirim ke halaman widget: jadwal dan keadaannya, tanpa NIM dan tanpa kunci sesi.
    var isi: String {
        struct Isi: Encodable { let masuk: Bool, sibuk: Bool, pesan: String, waktu: Double, kelas: [Kelas], gagal: [String], bulan: [String] }
        return json(Isi(masuk: akun != nil, sibuk: sibuk, pesan: pesan, waktu: jadwal.waktu.ms, kelas: jadwal.kelas, gagal: jadwal.gagal, bulan: jadwal.bulan))
    }
}

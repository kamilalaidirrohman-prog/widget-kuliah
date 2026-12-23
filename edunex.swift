import Foundation

// Ngambil daftar tugas dari Edunex pakai sesi lu sendiri. Di sini cuma GET, satu-satu. Yang ngirim cuma kumpulin.swift.
// Selama belum login, yang dicek cuma servernya hidup atau nggak.

struct Tugas: Codable {
    var id: Int, kursus: Int, matkul: String, nama: String, uraian: String
    var mulai: Double?, tenggat: Double?, dikumpul: Double?   // milidetik
    var terkumpul: Bool, balik: Bool, tutup: Bool, telat: Bool, kelompok: Bool
    var jawaban: String?, berkas: [String]?, tanda: String?, wajib: Bool?   // draf atau jawaban lu, nama filenya, penanda versinya, dan wajib file atau nggak
}
struct DaftarTugas: Codable { var tugas: [Tugas] = [], gagal: [String] = [], waktu = Date.distantPast }

@MainActor final class Edunex {
    #if TEST
    nonisolated static let uji = ProcessInfo.processInfo.environment["UJI_EDU"]
    #else
    nonisolated static let uji: String? = nil
    #endif
    nonisolated static let api = uji ?? "https://api-edunex.cognisia.id"
    nonisolated static let web = uji.map { $0 + "/web" } ?? "https://edunex.itb.ac.id"
    nonisolated static let sso = uji.map { $0 + "/sso" } ?? "https://sso-edunex.itb.ac.id/"
    static let ulang: TimeInterval = 15 * 60, cobaLagi: TimeInterval = 30 * 60

    var kabar: () -> Void = {}
    let sambungan = Sambungan(jeda: 1, batas: 30)
    var pembanding = Six.asal + "/login"
    private(set) var akun = Kunci.baca("edunex")
    private(set) var daftar = DaftarTugas()
    /// Tugas telat lama yang dihapus dari widget. Cuma catatan di Mac ini, di Edunex nggak ada yang berubah.
    var dibuang: [Int] = Simpanan.baca("dibuang") ?? [] { didSet { Simpanan.tulis(dibuang, "dibuang") } }
    /// Yang dihapus dari widget dan masih ada di Edunex.
    var umpet: Int { let b = Set(dibuang); return daftar.tugas.filter { b.contains($0.id) }.count }
    private(set) var pesan = "", sibuk = false, dicek: Date?
    var lagi: (id: Int, token: String)?   // tugas yang lagi dikumpulin, dan akun yang ngumpulin
    var ngirim: Bool { lagi != nil }     // daftarnya jangan diperbarui di tengah
    var berikutnya = Date.distantPast

    init() {
        daftar = Simpanan.baca("tugas") ?? daftar
        if akun != nil { berikutnya = daftar.waktu + Edunex.ulang }
    }

    func masuk(_ token: String) async {
        akun = Akun(cookie: token, nim: nil)
        Kunci.simpan(akun!, "edunex")
        simpan(DaftarTugas())   // bisa jadi akun lain: jangan nampilin tugas yang lama
        pesan = ""; berikutnya = .distantPast
        await perbarui()
    }

    func keluar() {
        akun = nil; pesan = ""; berikutnya = .distantPast
        Kunci.hapus("edunex"); simpan(DaftarTugas()); dibuang = []
        kabar()
        Task { await cek() }
    }

    func simpan(_ d: DaftarTugas) {
        daftar = d
        if d.waktu == .distantPast { Simpanan.hapus("tugas") } else { Simpanan.tulis(d, "tugas") }
    }

    /// Dipanggil tiap menit; beneran jalan cuma kalau udah waktunya.
    func cek() async { if Date() >= berikutnya { await perbarui() } }

    func perbarui() async {
        guard !sibuk, !ngirim else { return }
        if pesan == "jeda", Date() < berikutnya { return kabar() }
        sibuk = true; kabar()
        defer { sibuk = false; kabar() }
        let awal = akun?.cookie
        do {
            if awal == nil {
                let hidup = await jawab(Edunex.sso)
                guard akun == nil else { return }
                dicek = Date(); berikutnya = Date() + Edunex.cobaLagi
                guard hidup else { throw Galat.offline }
                pesan = ""
                return
            }
            let aku = try await ambil("/login/me") as? [String: Any]
            guard let aku else { throw Galat.berubah("/login/me") }
            guard let nim = aku["code"] as? String, !nim.isEmpty else { throw aku["level"] as? String == "LECTURER" ? Galat.bukanMahasiswa : Galat.berubah("/login/me") }
            guard let kelas = try await ambil("/course/presences/list") as? [[String: Any]] else { throw Galat.berubah("/course/presences/list") }
            var kursus: [(Int, String)] = []
            for k in kelas {
                guard let id = angka(k["course_id"]), let n = k["courses_name"] as? String else { throw Galat.berubah("/course/presences/list") }
                if !kursus.contains(where: { $0.0 == id }) { kursus.append((id, rapi(n))) }
            }
            var baru = DaftarTugas()
            for (id, nama) in kursus {
                do {
                    baru.tugas += try Edunex.baca(try await ambil("/course/tasks", ["filter[course_id][is]": "\(id)", "page[limit]": "0"]), id, nama)
                } catch Galat.berubah(let x) {   // satu matkul gagal: pakai daftar lamanya, yang lain jalan terus
                    NSLog("Widget Kuliah: Edunex berubah, %@", x)
                    if !baru.gagal.contains(nama) { baru.gagal.append(nama) }; baru.tugas += daftar.tugas.filter { $0.kursus == id }
                }
            }
            guard akun?.cookie == awal else { return }   // keburu keluar atau ganti akun
            var ada = Set<Int>()
            baru.tugas = baru.tugas.filter { ada.insert($0.id).inserted }
            baru.waktu = Date()
            simpan(baru); pesan = ""; berikutnya = Date() + Edunex.ulang
        } catch {
            guard akun?.cookie == awal else { return }
            var p = (error as? Galat ?? .offline).pesan
            if p == "offline", await jawab(pembanding) { p = "mati" }   // internetnya ada, berarti servernya yang mati
            guard akun?.cookie == awal else { return }
            berikutnya = max(berikutnya, Date() + Edunex.cobaLagi)
            if p == "habis" { p = ""; akun = nil; Kunci.hapus("edunex"); dicek = Date() }
            pesan = p
        }
    }

    /// Alamat ini ngejawab beneran, bukan diam, rusak, atau dibelokin halaman login Wi-Fi.
    private func jawab(_ alamat: String) async -> Bool {
        guard let u = URL(string: alamat), let (_, h) = try? await sambungan.ambil(u), h.statusCode < 500 else { return false }
        guard (300..<400).contains(h.statusCode) else { return true }
        let t = URL(string: h.value(forHTTPHeaderField: "Location") ?? "", relativeTo: u)?.host ?? ""
        return t == u.host || t.hasSuffix(".itb.ac.id") || t.hasSuffix(".cognisia.id") || t == "login.microsoftonline.com"
    }

    func ambil(_ jalur: String, _ tanya: [String: String] = [:]) async throws -> Any {
        guard let token = akun?.cookie, lagi == nil || lagi?.token == token else { throw Galat.habis }   // ganti akun di tengah: berhenti
        let huruf = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._"))
        let t = tanya.sorted { $0.key < $1.key }.map { "\($0.key.addingPercentEncoding(withAllowedCharacters: huruf)!)=\($0.value)" }.joined(separator: "&")
        let (d, h) = try await sambungan.ambil(URL(string: Edunex.api + jalur + (t.isEmpty ? "" : "?" + t))!, ["Authorization": "Bearer " + token, "Accept": "application/json"])
        if h.statusCode == 401, jalur != "/login/me" { _ = try await ambil("/login/me"); throw Galat.berubah("\(jalur) ditolak") }   // cuma /login/me yang mutusin sesinya habis
        try periksa(h, jalur)
        // Bukan data sama sekali: halaman login Wi-Fi, atau kepotong di jalan.
        guard let x = try? JSONSerialization.jsonObject(with: d) else { throw Galat.offline }
        return x
    }

    func periksa(_ h: HTTPURLResponse, _ jalur: String) throws {
        switch h.statusCode {
        case 200..<300: break
        case 401: throw Galat.habis
        case 429:
            berikutnya = Sambungan.bolehLagi(h, minimal: Edunex.cobaLagi)
            throw Galat.jeda
        case 400..<500: throw Galat.berubah("\(jalur) jawaban \(h.statusCode)")
        default: throw Galat.offline
        }
    }

    /// Jawaban /course/tasks jadi daftar tugas. Bentuk yang nggak dikenal = galat, bukan daftar kosong.
    nonisolated static func baca(_ x: Any, _ kursus: Int, _ matkul: String) throws -> [Tugas] {
        guard let o = x as? [String: Any], let data = o["data"] as? [[String: Any]], let jumlah = angka((o["meta"] as? [String: Any])?["total"]) else { throw Galat.berubah("tugas \(kursus)") }
        guard data.count >= jumlah else { throw Galat.berubah("tugas \(kursus) cuma \(data.count) dari \(jumlah)") }
        return try data.map { t in
            guard let id = angka(t["id"]), let a = t["attributes"] as? [String: Any], let nama = a["name"] as? String,
                  let buka = a["open_status"] as? String, let jawaban = a["answers"] as? [[String: Any]] else { throw Galat.berubah("isi tugas \(kursus)") }
            let j = try jawaban.map { j -> (Bool, [String: Any]) in
                guard let s = ya(j["is_sent"]) else { throw Galat.berubah("jawaban tugas \(id)") }
                return (s, j)
            }
            let kirim = j.first { $0.0 }?.1, milik = Edunex.jawaban(jawaban)
            let jenis = [a["type"], a["tasks_type"]].compactMap { ($0 as? String)?.uppercased() }.filter { !$0.isEmpty }
            return Tugas(id: id, kursus: kursus, matkul: matkul, nama: nama.trimmingCharacters(in: .whitespacesAndNewlines), uraian: String((a["description"] as? String ?? "").prefix(6000)),
                         mulai: try waktu(a["start_at"]), tenggat: try waktu(a["end_at"]),
                         dikumpul: try kirim.flatMap { try waktu($0["sent_at"]) ?? waktu($0["updated_at"]) },
                         terkumpul: kirim != nil, balik: kirim == nil && j.contains { !(($0.1["verified_at"] as? String) ?? "").isEmpty },
                         tutup: buka == "overdue", telat: ya(a["is_lateable"]) ?? false, kelompok: jenis.contains { $0 != "PERSONAL" },
                         jawaban: milik.map { String(($0["answer"] as? String ?? "").prefix(20000)) }, berkas: (milik?["files"] as? [[String: Any]] ?? []).map { $0["name"] as? String ?? $0["file_name"] as? String ?? "File" },
                         tanda: Edunex.tanda(milik), wajib: ya(a["file_required"]) ?? true)
        }
    }

    /// Edunex nulis jam dua cara: pakai +07:00, atau polos yang artinya WIB.
    nonisolated static func waktu(_ x: Any?) throws -> Double? {
        guard let s = x as? String, !s.isEmpty else { return nil }
        let polos = s.range(of: "(Z|[+-]\\d\\d:?\\d\\d)$", options: .regularExpression) == nil
        let i = ISO8601DateFormatter(), t = polos ? s.replacingOccurrences(of: " ", with: "T") + "+07:00" : s
        for o: ISO8601DateFormatter.Options in [[.withInternetDateTime], [.withInternetDateTime, .withFractionalSeconds]] {
            i.formatOptions = o
            if let d = i.date(from: t) { return d.timeIntervalSince1970 * 1000 }
        }
        throw Galat.berubah("jam nggak kebaca")
    }

    /// Yang dikirim ke halaman widget: tanpa NIM dan tanpa kunci sesi.
    var isi: String {
        struct Isi: Encodable { let masuk: Bool, sibuk: Bool, pesan: String, waktu: Double, dicek: Double, gagal: [String], buang: [Int], tugas: [Tugas] }
        return json(Isi(masuk: akun != nil, sibuk: sibuk, pesan: pesan, waktu: daftar.waktu.ms, dicek: dicek?.ms ?? 0, gagal: daftar.gagal, buang: dibuang, tugas: daftar.tugas))
    }
}

func angka(_ x: Any?) -> Int? { (x as? NSNumber)?.intValue ?? (x as? String).flatMap(Int.init) }
func ya(_ x: Any?) -> Bool? { angka(x).flatMap { $0 == 0 ? false : $0 == 1 ? true : nil } }
private func rapi(_ n: String) -> String { n.replacingOccurrences(of: "[Parent Class]", with: "").trimmingCharacters(in: .whitespacesAndNewlines) }

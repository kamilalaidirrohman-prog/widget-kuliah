import Foundation

// Sehari sekali nanya ke halaman rilis GitHub: versi terbarunya berapa. Nggak ngirim data apa pun, dan nggak pernah ngunduh atau masang sendiri.
// Yang dibaca cuma nomor di alamat pengalihannya (…/releases/tag/v1.0). API GitHub dibatasi 60 kali per jam per alamat internet: satu Wi-Fi kampus bisa langsung habis.

@MainActor final class Versi {
    struct Nanti: Codable { var versi: String, kapan: Date }
    static let halaman = URL(string: "https://github.com/kamilalaidirrohman-prog/widget-kuliah/releases/latest")!
    #if TEST
    static let tanya = ProcessInfo.processInfo.environment["UJI_RILIS"].flatMap(URL.init(string:))   // tes lain nggak nanya ke mana-mana
    #else
    static let tanya: URL? = halaman
    #endif
    static let ulang: TimeInterval = 24 * 3600, cobaLagi: TimeInterval = 3600, tundaan: TimeInterval = 7 * 24 * 3600

    let ini = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    var kabar: () -> Void = {}
    var berikutnya = Date.distantPast
    /// Yang dipencet "Nanti".
    var nanti: Nanti? = Simpanan.baca("versiNanti") { didSet { Simpanan.tulis(nanti, "versiNanti") } }
    private(set) var gagal = false
    private var terbaru: String? = Simpanan.baca("versiTerbaru") { didSet { Simpanan.tulis(terbaru, "versiTerbaru") } }
    private let sambungan = Sambungan(jeda: 1, batas: 15)
    private var sibuk = false, tadi = ""

    /// Nomor versi yang lebih baru dari yang kepasang. nil = ini udah yang terbaru.
    var baru: String? { terbaru.flatMap { Versi.lebihBaru($0, ini) ? $0 : nil } }
    /// Yang ditampilin di widget. Kosong = nggak ada, atau lagi ditunda.
    var tampil: String {
        guard let b = baru else { return "" }
        if let n = nanti, n.versi == b, abs(n.kapan.timeIntervalSinceNow) < Versi.tundaan { return "" }
        return b
    }

    init() {
        if let d: Date = Simpanan.baca("versiDicek"), abs(d.timeIntervalSinceNow) < Versi.ulang { berikutnya = d + Versi.ulang }
    }

    func tunda() { if let b = baru { nanti = Nanti(versi: b, kapan: Date()); segar() } }

    /// Dipanggil tiap menit; beneran nanya cuma kalau udah waktunya.
    func cek() async {
        defer { segar() }
        guard let u = Versi.tanya, !sibuk, Date() >= berikutnya else { return }
        sibuk = true; defer { sibuk = false }
        do {
            guard let v = try await nomor(u) else { throw Galat.berubah("halaman rilis") }
            terbaru = v; gagal = false; berikutnya = Date() + Versi.ulang; Simpanan.tulis(Date(), "versiDicek")
        } catch { gagal = true; if berikutnya <= Date() { berikutnya = Date() + Versi.cobaLagi } }
    }

    private func segar() { if tampil != tadi { tadi = tampil; kabar() } }

    private func nomor(_ awal: URL) async throws -> String? {
        var u = awal
        for _ in 0..<3 {   // repo ganti nama: GitHub ngalihin ke halaman rilis yang baru dulu
            let (_, h) = try await sambungan.ambil(u)
            if h.statusCode == 429 { berikutnya = Sambungan.bolehLagi(h, minimal: Versi.cobaLagi); return nil }
            guard (300..<400).contains(h.statusCode), let ke = h.value(forHTTPHeaderField: "Location").flatMap({ URL(string: $0, relativeTo: u)?.absoluteURL }),
                  ke.scheme == awal.scheme, ke.host == awal.host, ke.port == awal.port else { return nil }
            if let r = ke.path.range(of: #"(?<=/releases/tag/)v?[0-9]{1,4}(\.[0-9]{1,4}){1,3}$"#, options: .regularExpression) { return ke.path[r].trimmingCharacters(in: ["v"]) }
            guard ke.path.hasSuffix("/releases/latest") else { return nil }
            u = ke
        }
        return nil
    }

    /// Dibandingin per angka: 0.10 lebih baru dari 0.9.
    static func lebihBaru(_ a: String, _ b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }, y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) { let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0; if p != q { return p > q } }
        return false
    }
}

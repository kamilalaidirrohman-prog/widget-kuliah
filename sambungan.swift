import Foundation
import Security

// Yang dipakai bareng SIX dan Edunex: sambungan internet, Keychain, dan simpanan terakhir.

enum Galat: Error {
    case habis, offline, jeda, dataInduk, bukanMahasiswa, berubah(String)
    /// Nama keadaan yang dikenal halaman widget.
    var pesan: String {
        if case .berubah(let x) = self { NSLog("Widget Kuliah: halaman atau data berubah, %@", x); return "berubah" }
        return "\(self)"
    }
}

/// Satu-satu, dikasih jeda, tanpa kuki dan cache. Pengalihan nggak diikutin: yang manggil yang mutusin.
@MainActor final class Sambungan: NSObject, URLSessionTaskDelegate {
    var jeda: TimeInterval, batas: TimeInterval
    private var terakhir = Date.distantPast
    private var ekor: Task<Void, Never>?   // antreannya: yang baru nunggu yang sebelumnya beres
    private lazy var sesi: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.httpShouldSetCookies = false; c.httpCookieAcceptPolicy = .never; c.urlCache = nil
        return URLSession(configuration: c, delegate: self, delegateQueue: nil)
    }()
    private static let nama = "WidgetKuliah/\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] ?? "0") (widget mahasiswa, tidak resmi)"

    init(jeda: TimeInterval, batas: TimeInterval) { self.jeda = jeda; self.batas = batas }

    func ambil(_ u: URL, _ kepala: [String: String] = [:]) async throws -> (Data, HTTPURLResponse) {
        try await antre { try await self.jalan("GET", u, kepala, nil, nil, nil) }
    }

    /// Cuma dipakai kumpulin.swift. berkas dikirim langsung dari disk, maju: persen yang udah kekirim.
    func kirim(_ cara: String, _ u: URL, _ kepala: [String: String], _ isi: Data?, berkas: URL? = nil, _ maju: (@MainActor (Int) -> Void)? = nil) async throws -> (Data, HTTPURLResponse) {
        try await antre { try await self.jalan(cara, u, kepala, isi, berkas, maju) }
    }

    private func antre(_ kerja: @escaping @MainActor () async throws -> (Data, HTTPURLResponse)) async throws -> (Data, HTTPURLResponse) {
        let dulu = ekor
        let ini = Task { await dulu?.value; return try await kerja() }
        ekor = Task { _ = await ini.result }
        return try await ini.value
    }

    private func jalan(_ cara: String, _ u: URL, _ kepala: [String: String], _ isi: Data?, _ berkas: URL?, _ maju: (@MainActor (Int) -> Void)?) async throws -> (Data, HTTPURLResponse) {
        let tunggu = jeda - Date().timeIntervalSince(terakhir)
        if tunggu > 0 { try? await Task.sleep(nanoseconds: UInt64(tunggu * 1e9)) }
        defer { terakhir = Date() }
        var q = URLRequest(url: u, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: berkas == nil ? batas : max(batas, 60))
        q.httpMethod = cara; q.httpBody = isi
        q.setValue(Sambungan.nama, forHTTPHeaderField: "User-Agent")
        for (k, v) in kepala { q.setValue(v, forHTTPHeaderField: k) }
        let jawab = berkas == nil ? try? await sesi.data(for: q) : try? await sesi.upload(for: q, fromFile: berkas!, delegate: Maju(maju))
        guard let (d, r) = jawab, let h = r as? HTTPURLResponse else { throw Galat.offline }
        return (d, h)
    }

    /// Jawaban 429: kapan boleh nyoba lagi. Paling cepat `minimal`, paling lama 6 jam.
    static func bolehLagi(_ h: HTTPURLResponse, minimal: TimeInterval) -> Date {
        Date() + min(max(Double(h.value(forHTTPHeaderField: "Retry-After") ?? "") ?? 0, minimal), 6 * 3600)
    }

    nonisolated func urlSession(_ s: URLSession, task: URLSessionTask, willPerformHTTPRedirection r: HTTPURLResponse, newRequest: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) { completionHandler(nil) }
}

/// Persen file yang udah kekirim.
private final class Maju: NSObject, URLSessionTaskDelegate {
    private let lapor: (@MainActor (Int) -> Void)?
    init(_ f: (@MainActor (Int) -> Void)?) { lapor = f }
    func urlSession(_ s: URLSession, task: URLSessionTask, didSendBodyData: Int64, totalBytesSent n: Int64, totalBytesExpectedToSend dari: Int64) {
        guard let lapor, dari > 0 else { return }
        let p = Int(n * 100 / dari)
        Task { @MainActor in lapor(p) }
    }
    func urlSession(_ s: URLSession, task: URLSessionTask, willPerformHTTPRedirection r: HTTPURLResponse, newRequest: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
}

struct Akun: Codable { var cookie: String, nim: String? }

/// Kunci sesi SIX dan Edunex, di Keychain Mac ini. Nggak pernah ditulis ke file biasa.
enum Kunci {
    static func dasar(_ n: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: (Bundle.main.bundleIdentifier ?? "local.widgetkuliah.app") + "." + n, kSecAttrAccount: "sesi"]
    }
    static func baca(_ n: String) -> Akun? {
        SecKeychainSetUserInteractionAllowed(false)   // app habis diperbarui: minta login lagi, jangan munculin dialog Keychain
        defer { SecKeychainSetUserInteractionAllowed(true) }
        var q = dasar(n); q[kSecReturnData] = true
        var o: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &o) == errSecSuccess, let d = o as? Data else { return nil }
        return try? JSONDecoder().decode(Akun.self, from: d)
    }
    @discardableResult static func simpan(_ a: Akun, _ n: String) -> Bool {
        hapus(n)
        var q = dasar(n); q[kSecValueData] = try? JSONEncoder().encode(a)
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }
    static func hapus(_ n: String) { SecItemDelete(dasar(n) as CFDictionary) }
}

/// Jadwal dan tugas terakhir, biar tetap tampil pas nggak ada internet.
enum Simpanan {
    static func baca<T: Decodable>(_ k: String) -> T? { UserDefaults.standard.data(forKey: k).flatMap { try? JSONDecoder().decode(T.self, from: $0) } }
    static func tulis<T: Encodable>(_ x: T, _ k: String) { UserDefaults.standard.set(try? JSONEncoder().encode(x), forKey: k) }
    static func hapus(_ k: String) { UserDefaults.standard.removeObject(forKey: k) }
}

func json<T: Encodable>(_ x: T) -> String { String(decoding: (try? JSONEncoder().encode(x)) ?? Data("{}".utf8), as: UTF8.self) }
extension Date {
    /// Milidetik buat halaman widget. 0 = belum pernah.
    var ms: Double { self == .distantPast ? 0 : timeIntervalSince1970 * 1000 }
}

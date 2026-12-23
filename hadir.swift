import Cocoa
import WebKit

// Tandai hadir. Yang dipencet tombol asli SIX, di halaman jadwal SIX yang asli, cuma setelah lu mencet tombolnya di widget.
// Isi kirimannya nggak ditiru: belum pernah ada yang ngerekam, dan kalau SIX ngubahnya, ini tetap ikut.

/// Keadaan tombol hadir satu kelas. keadaan: buka, kirim, ragu (udah dipencet, belum kehitung), beres, tutup.
struct Hadir: Codable { var keadaan = "", catatan = "", dipencet = false, dasar: Int?, dicek = Date.distantPast }

@MainActor final class JendelaSix: NSObject, NSWindowDelegate, WKNavigationDelegate, WKUIDelegate {
    private(set) var jendela: NSWindow?
    private(set) var web: WKWebView?
    private var pindah = 0
    /// true: ada halaman lain yang kebuka setelah kelasnya, berarti ada yang dikirim.
    var ditutup: (Bool) -> Void = { _ in }
    /// SIX nanya atau ngabarin sesuatu: lu yang jawab.
    var tanya: (String, Bool) -> Bool = { teks, pilih in
        let a = NSAlert(); a.messageText = "Pesan dari SIX"; a.informativeText = teks
        a.addButton(withTitle: pilih ? "Lanjut" : "Tutup"); if pilih { a.addButton(withTitle: "Batal") }
        NSApp.activate(ignoringOtherApps: true)
        return a.runModal() == .alertFirstButtonReturn
    }
    private static let cari = "const b=[...document.querySelectorAll('button,a,input[type=submit],input[type=button]')].find(x=>/^(tandai hadir|mark (as )?(present|attendance))$/i.test(((x.tagName==='INPUT'?x.value:x.textContent)||'').replace(/\\s+/g,' ').trim())&&!x.matches('[disabled],.disabled,[aria-disabled=true]'));"

    /// Buka jadwal SIX terus klik kelasnya, sama kayak lu ngeklik sendiri. false: kelasnya nggak ketemu.
    @discardableResult func buka(_ alamat: URL, _ cookie: String, _ id: String, _ judul: String, kelihatan: Bool) async -> Bool {
        tutup()
        let c = WKWebViewConfiguration()
        c.websiteDataStore = .nonPersistent()
        let w = WKWebView(frame: NSRect(x: 0, y: 0, width: 900, height: 700), configuration: c)
        w.navigationDelegate = self; w.uiDelegate = self
        let j = NSWindow(contentRect: w.frame, styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
        j.isReleasedWhenClosed = false; j.title = "SIX, " + judul; j.contentView = w; j.delegate = self; j.center()
        jendela = j; web = w; pindah = 0
        if kelihatan { NSApp.activate(ignoringOtherApps: true); j.makeKeyAndOrderFront(nil) }
        let k = cookie.split(separator: "=", maxSplits: 1).map(String.init)
        guard k.count == 2, let kuki = HTTPCookie(properties: [.name: k[0], .value: k[1], .domain: alamat.host!, .path: "/", .secure: alamat.scheme == "https" ? "TRUE" : ""].filter { "\($0.value)" != "" }) else { return false }
        await c.websiteDataStore.httpCookieStore.setCookie(kuki)
        w.load(URLRequest(url: alamat))
        return await sampai(20) { await self.js("const l=document.querySelector('a.linkpertemuan[data-url*=\"/pertemuan/'+id+'/\"]');if(document.readyState!=='complete'||!l)return false;l.scrollIntoView({block:'center'});l.click();return true", ["id": id]) }
    }

    /// true: tombol SIX-nya beneran kepencet, sekali. Kecatet atau nggaknya dibaca ulang dari SIX sama yang manggil.
    func pencet(_ alamat: URL, _ cookie: String, _ id: String, _ judul: String) async -> Bool {
        defer { tutup() }
        guard await buka(alamat, cookie, id, judul, kelihatan: false), await sampai(12, { await self.js(Self.cari + "return !!b") }) else { return false }
        let awal = pindah
        guard await js(Self.cari + "if(b)setTimeout(()=>b.click());return !!b") else { return false }
        let mulai = Date()
        _ = await sampai(15) { self.web?.isLoading == false && (self.pindah > awal || Date().timeIntervalSince(mulai) > 4) }
        return true
    }

    func tutup() { jendela?.close() }

    private func js(_ s: String, _ a: [String: Any] = [:]) async -> Bool {
        guard let w = web else { return false }
        return (try? await w.callAsyncJavaScript(s, arguments: a, in: nil, contentWorld: .defaultClient)) as? Bool ?? false
    }
    private func sampai(_ detik: Double, _ f: () async -> Bool) async -> Bool {
        let w = web, a = Date()
        while web != nil, web === w, Date().timeIntervalSince(a) < detik {
            if await f() { return true }
            try? await Task.sleep(nanoseconds: 150_000_000)
        }
        return false
    }

    func windowWillClose(_ n: Notification) {
        let kelihatan = jendela?.isVisible == true
        web?.stopLoading(); web?.navigationDelegate = nil; web?.uiDelegate = nil
        web = nil; jendela = nil
        if kelihatan { ditutup(pindah > 1) }
    }
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) { pindah += 1 }
    // Cuma SIX, dan login Microsoft kalau sesinya habis.
    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void) {
        let u = a.request.url
        decisionHandler(u?.absoluteString.hasPrefix(Six.asal + "/") == true || (u?.scheme == "https" && u?.host == "login.microsoftonline.com") || u?.absoluteString == "about:blank" ? .allow : .cancel)
    }
    func webView(_ w: WKWebView, runJavaScriptAlertPanelWithMessage m: String, initiatedByFrame: WKFrameInfo, completionHandler: @escaping @MainActor @Sendable () -> Void) { _ = tanya(m, false); completionHandler() }
    func webView(_ w: WKWebView, runJavaScriptConfirmPanelWithMessage m: String, initiatedByFrame: WKFrameInfo, completionHandler: @escaping @MainActor @Sendable (Bool) -> Void) { completionHandler(tanya(m, true)) }
}

extension Six {
    /// Kelas yang tombolnya mungkin nyala: dari 5 menit sebelum mulai sampai 10 menit setelah selesai. Kelas tanpa id nggak punya tombol.
    var lagiJalan: [Kelas] {
        let m = Calendar.current.component(.hour, from: Date()) * 60 + Calendar.current.component(.minute, from: Date())
        return kelasHariIni.filter { m >= $0.mulai - 5 && m <= $0.selesai + 10 }
    }
    private var kelasHariIni: [Kelas] {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        let hari = String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
        return jadwal.kelas.filter { !$0.id.isEmpty && $0.tgl == hari }
    }

    /// Dipanggil tiap menit. Di luar jam kelas nggak minta apa-apa; pas kelas, satu halaman kecil tiap 2 menit.
    func cekHadir() async {
        guard let awal = akun, !ngurusHadir, !(pesan == "jeda" && Date() < berikutnya) else { return }
        let ini = kelasHariIni.map(\.id)
        for k in hadir.keys where !ini.contains(k) { hadir[k] = nil }   // punya kemarin
        let perlu = lagiJalan.filter { hadir[$0.id]?.keadaan != "beres" && (hadir[$0.id]?.dicek ?? .distantPast) < Date() - 110 }
        guard !perlu.isEmpty else { return }
        ngurusHadir = true; defer { ngurusHadir = false; kabar() }
        do { for k in perlu { hadir[k.id, default: Hadir()].dicek = Date(); try await lihat(k) } } catch { batal(error, awal) }
    }

    /// Baca jendela kelasnya. Tombolnya ilang belum tentu kecatet: yang dipercaya cuma hitungan hadir yang nambah.
    private func lihat(_ k: Kelas) async throws {
        let d = try await diri()
        let alamat = "/app/mahasiswa:\(d.nim)+\(d.term)/kelas/pertemuan/\(k.id)/mhs/\(d.sid)?returnTo=/app/mahasiswa:\(d.nim)%2B\(d.term)/kelas/jadwal/mahasiswa/\(d.sid)"
        let nyala = try await bacaan("hadir", alamat, "", jendela: true)["hadir"] as? String == "buka"
        var h = hadir[k.id] ?? Hadir()
        if nyala {
            if h.dasar == nil { h.dasar = try await diri(segar: true).hitung[k.kode] }
            h.keadaan = "buka"
        } else if !h.keadaan.isEmpty {
            let n = try await diri(segar: true).hitung[k.kode]
            h.keadaan = n != nil && h.dasar != nil && n! > h.dasar! ? "beres" : h.dipencet ? "ragu" : "tutup"
        }
        hadir[k.id] = h
    }

    /// Cuma dari tombol di widget. Sekali pencet, sekali kirim: nggak pernah diulang sendiri.
    func tandai(_ id: String) async {
        guard let awal = akun, !ngurusHadir, hadir[id]?.keadaan == "buka", let k = lagiJalan.first(where: { $0.id == id }) else { return kabar() }
        ngurusHadir = true; hadir[id]!.keadaan = "kirim"; hadir[id]!.catatan = ""; kabar()
        defer { ngurusHadir = false; kabar() }
        do {
            let d = try await diri()
            hadir[id]!.dipencet = await jendela.pencet(alamatJadwal(d, k), awal.cookie, id, k.nama)
            hadir[id]!.dicek = Date()
            try await lihat(k)
            if hadir[id]?.keadaan == "buka" { hadir[id]!.dipencet = false; hadir[id]!.catatan = "Belum berhasil. Pencet langsung di jendela SIX." }
        } catch {
            if hadir[id]?.keadaan == "kirim" {
                hadir[id]!.keadaan = hadir[id]!.dipencet ? "ragu" : "buka"
                if !hadir[id]!.dipencet { hadir[id]!.catatan = "Nggak bisa nyambung ke SIX. Belum ada yang dipencet." }
            }
            batal(error, awal)
        }
    }

    /// Jendela SIX yang kelihatan, udah login dan udah di kelasnya. Yang mencet lu sendiri.
    func bukaKelas(_ id: String) async {
        guard let a = akun, !ngurusHadir, let k = jadwal.kelas.first(where: { $0.id == id }), let d = try? await diri() else { return }
        jendela.ditutup = { [weak self] ngirim in   // habis ditutup, langsung dicek
            guard let self, self.hadir[id]?.keadaan != "beres" else { return }
            if ngirim { self.hadir[id]?.dipencet = true }
            self.hadir[id]?.dicek = .distantPast
            Task { await self.cekHadir() }
        }
        await jendela.buka(alamatJadwal(d, k), a.cookie, id, k.nama, kelihatan: true)
    }

    private func alamatJadwal(_ d: Diri, _ k: Kelas) -> URL {
        URL(string: Six.asal + "/app/mahasiswa:\(d.nim)+\(d.term)/kelas/jadwal/mahasiswa/\(d.sid)?bulan=\(k.tgl.prefix(7).replacingOccurrences(of: "-", with: ""))")!
    }
}

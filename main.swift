import Cocoa
import Network
import WebKit

// Widget Kuliah: jendela yang nempel di wallpaper, isinya web/index.html.
// Halaman itu sendiri nggak punya akses internet. Yang nyambung ke internet cuma sambungan.swift (dipakai six.swift, edunex.swift, kumpulin.swift, versi.swift), hadir.swift, dan login.swift.

final class Panel: NSPanel {
    override var canBecomeKey: Bool { true }   // biar kolom teks bisa diketik
    override var canBecomeMain: Bool { false }
}

final class Web: WKWebView {
    // Geser widget: mulai kalau halaman bilang yang ditekan itu langitnya.
    var bolehGeser = false
    private var awal: NSPoint?
    /// File yang baru ditaruh atau dipilih. Halaman cuma tahu nama dan isinya, yang tahu tempatnya cuma aplikasinya.
    var berkas: [String: URL] = [:]
    static func kunci(_ n: String) -> String { n.precomposedStringWithCanonicalMapping }
    func catat(_ u: [URL]) { for x in u { berkas[Web.kunci(x.lastPathComponent)] = x } }
    override func performDragOperation(_ s: NSDraggingInfo) -> Bool {
        catat(s.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? [])
        return super.performDragOperation(s)
    }
    override func mouseDown(with e: NSEvent) { bolehGeser = false; awal = e.locationInWindow; super.mouseDown(with: e) }
    override func mouseUp(with e: NSEvent) { bolehGeser = false; awal = nil; super.mouseUp(with: e) }
    override func mouseDragged(with e: NSEvent) {
        guard bolehGeser, let a = awal, let w = window else { return super.mouseDragged(with: e) }
        let o = w.frame.origin, p = e.locationInWindow
        w.setFrameOrigin(NSPoint(x: o.x + p.x - a.x, y: o.y + p.y - a.y))
    }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func willOpenMenu(_ menu: NSMenu, with event: NSEvent) {
        menu.removeAllItems()
        let a = NSApp.delegate as! App
        func baris(_ judul: String, _ aksi: Selector) { menu.addItem(withTitle: judul, action: aksi, keyEquivalent: "").target = a }
        for (judul, kecil) in [("Ukuran kecil", true), ("Ukuran normal", false)] {
            baris(judul, #selector(App.gantiUkuran(_:)))
            menu.items.last!.tag = kecil ? 1 : 0; menu.items.last!.state = a.kecil == kecil ? .on : .off
        }
        menu.addItem(.separator())
        baris("Sejajarkan dengan widget Mac", #selector(App.pojok))
        menu.addItem(.separator())
        if a.six.akun != nil {
            baris("Perbarui jadwal sekarang", #selector(App.perbarui))
            baris("Keluar dari SIX", #selector(App.keluarAkun))
        } else {
            baris("Login ke SIX", #selector(App.masuk))
        }
        menu.addItem(.separator())
        if a.edunex.akun != nil {
            baris("Perbarui tugas sekarang", #selector(App.perbaruiTugas))
            baris("Keluar dari Edunex", #selector(App.keluarEdunex))
        } else if ["mati", "offline"].contains(a.edunex.pesan) {
            baris("Periksa Edunex sekarang", #selector(App.perbaruiTugas))
        } else {
            baris("Login ke Edunex", #selector(App.masukEdunex))
        }
        let n = a.edunex.umpet; if n > 0 { baris("Kembalikan \(n) tugas yang dihapus", #selector(App.kembalikan)) }
        menu.addItem(.separator())
        if let v = a.versi.baru { baris("Unduh versi \(v)", #selector(App.unduh)) }
        menu.addItem(withTitle: "Keluar dari Widget Kuliah", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "").target = NSApp
    }
}

/// Posisi kursor buat halaman. WebKit nggak nyorot apa-apa selama jendelanya nggak aktif, padahal widget hampir selalu nggak aktif.
/// Posisinya ditanya sendiri: di macOS 27 jendela setingkat ikon desktop nggak dikabarin kursornya gerak (NSTrackingArea diam aja).
@MainActor final class Kursor {
    private let web: WKWebView
    private var ada = false, sibuk = false, tunda: NSPoint?, lalu: NSPoint?
    var posisi: () -> NSPoint = { NSEvent.mouseLocation }
    /// Kursor beneran di atas widget, bukan di jendela lain yang nutupin.
    var kelihatan: (NSWindow, NSPoint) -> Bool = { w, p in NSWindow.windowNumber(at: p, belowWindowWithWindowNumber: 0) == w.windowNumber }
    /// Ada bagian widget yang nggak ketutup jendela lain.
    var tampak: (NSWindow) -> Bool = { $0.occlusionState.contains(.visible) }
    init(_ w: WKWebView) { web = w; detak() }
    /// Seringnya ngikutin perlu: 30 kali sedetik pas kursornya gerak di widget, sekali sedetik pas widgetnya ketutup semua.
    private func detak() {
        let j = cek(), t = Timer(timeInterval: j, repeats: false) { [weak self] _ in MainActor.assumeIsolated { self?.detak() } }
        t.tolerance = j / 5; RunLoop.main.add(t, forMode: .common)
    }
    private func cek() -> TimeInterval {
        guard let w = web.window, tampak(w) else { pergi(); return 1 }
        let p = posisi()
        guard w.frame.contains(p), kelihatan(w, p) else { pergi(); return 0.1 }
        if ada, p == lalu { return 0.1 }
        ada = true; lalu = p; tunda = w.convertPoint(fromScreen: p); kirim()
        return 1 / 30
    }
    private func pergi() { tunda = nil; if ada { ada = false; web.evaluateJavaScript("kursor(false)") } }
    /// Satu-satu: gerakan yang numpuk diwakilin posisi terakhirnya.
    private func kirim() {
        guard !sibuk, let p = tunda else { return }
        tunda = nil; sibuk = true
        web.evaluateJavaScript("kursor(true,\(p.x / web.pageZoom),\((web.bounds.height - p.y) / web.pageZoom))") { [weak self] _, _ in self?.sibuk = false; self?.kirim() }
    }
}

@MainActor final class App: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKUIDelegate, WKNavigationDelegate {
    var kecil = true
    var skala: CGFloat { kecil ? 0.8 : 1 }
    var sisi: CGFloat { 655 * skala }   // persegi. Kecil: 524, sama kayak tiga kolom widget Mac
    var panel: Panel!
    var web: Web!
    var sorot: Kursor!
    let simpan = UserDefaults.standard
    let six = Six(), login = Login(edunex: false)
    let edunex = Edunex(), loginEdunex = Login(edunex: true)
    let versi = Versi()
    var bukaAlamat: (URL) -> Void = { NSWorkspace.shared.open($0) }
    private var jam: Timer?
    private let jaringan = NWPathMonitor()
    private var nyambung: Bool?

    func applicationDidFinishLaunching(_ n: Notification) {
        kecil = simpan.object(forKey: "kecil") as? Bool ?? true
        let c = WKWebViewConfiguration()
        c.websiteDataStore = .nonPersistent()
        c.userContentController.add(self, name: "app")
        let kotak = NSRect(x: 0, y: 0, width: sisi, height: sisi)
        web = Web(frame: kotak, configuration: c)
        web.setValue(false, forKey: "drawsBackground")
        web.pageZoom = skala
        sorot = Kursor(web)
        web.uiDelegate = self
        web.navigationDelegate = self
        web.autoresizingMask = [.width, .height]

        panel = Panel(contentRect: kotak, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.isFloatingPanel = false
        // di atas ikon desktop, setingkat sama widget bawaan Mac, di bawah semua jendela biasa
        panel.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopIconWindow)) + 2)
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.title = "Widget Kuliah"
        panel.contentView = web
        if simpan.double(forKey: "lebar") == Double(sisi), let x = simpan.object(forKey: "x") as? Double, let y = simpan.object(forKey: "atas") as? Double {
            panel.setFrameTopLeftPoint(NSPoint(x: x, y: y)); jaga()
        } else { pojok() }

        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(pindah), name: NSWindow.didMoveNotification, object: panel)
        nc.addObserver(self, selector: #selector(jaga), name: NSApplication.didChangeScreenParametersNotification, object: nil)

        menuEdit()
        six.baca = { [weak self] apa, html, a in
            guard let self, let u = Bundle.main.url(forResource: "six", withExtension: "js"), let kode = try? String(contentsOf: u, encoding: .utf8) else { throw Galat.berubah("pembaca") }
            let r = try? await self.web.callAsyncJavaScript(kode, arguments: ["apa": apa, "html": html, "a": a], in: nil, contentWorld: .world(name: "six"))
            return r as? [String: Any] ?? ["galat": "berubah", "detail": apa + ": pembacanya gagal"]
        }
        six.kabar = { [weak self] in self?.kirimJadwal() }
        login.berhasil = { [weak self] k in Task { @MainActor in await self?.six.masuk(k) } }
        edunex.kabar = { [weak self] in self?.kirimTugas() }
        loginEdunex.berhasil = { [weak self] k in Task { @MainActor in await self?.edunex.masuk(k) } }
        versi.kabar = { [weak self] in self?.kirimVersi() }
        jam = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in Task { @MainActor in self?.cek() } }
        jam?.tolerance = 20
        jaringan.pathUpdateHandler = { [weak self] p in let ada = p.status == .satisfied; Task { @MainActor in self?.sambung(ada) } }
        jaringan.start(queue: .main)

        let f = Bundle.main.url(forResource: "index", withExtension: "html")!
        web.loadFileURL(f, allowingReadAccessTo: f)
        panel.orderFrontRegardless()
    }

    @objc func masuk() { login.buka() }
    @objc func perbarui() { Task { await six.perbarui() } }
    @objc func keluarAkun() { six.keluar() }
    @objc func masukEdunex() { loginEdunex.buka() }
    @objc func perbaruiTugas() { Task { await edunex.perbarui() } }
    @objc func keluarEdunex() { edunex.keluar() }
    @objc func kembalikan() { edunex.dibuang = []; kirimTugas() }
    /// Cuma ngebuka halaman rilisnya di browser. Yang ngunduh dan masang tetap lu.
    @objc func unduh() { bukaAlamat(Versi.halaman) }
    func cek() { Task { await six.cek(); await six.cekHadir() }; Task { await edunex.cek() }; Task { await versi.cek() } }
    func kirimJadwal() { web.evaluateJavaScript("window.terima&&terima(\(six.isi))") }
    func kirimTugas() { web.evaluateJavaScript("window.terimaTugas&&terimaTugas(\(edunex.isi))") }

    func kirimVersi() { web.evaluateJavaScript("window.terimaVersi&&terimaVersi(\(!versi.tampil.isEmpty))") }

    /// Dari tombol "Ya, kumpulkan" di halaman.
    func kumpulin(_ i: [String: Any]) async {
        guard let id = i["id"] as? Int, let lepas = i["lepas"] as? [Int], let tanda = i["tanda"] as? String, edunex.lagi?.id != id else { return }
        func lapor(_ x: [String: Any]) { web.evaluateJavaScript("window.hasilKumpul&&hasilKumpul(\(String(decoding: (try? JSONSerialization.data(withJSONObject: x.merging(["id": id]) { a, _ in a })) ?? Data("{}".utf8), as: UTF8.self)))") }
        guard !edunex.ngirim else { return lapor(["hasil": "gagal", "pesan": "Tugas lain sedang dikumpulkan. Tunggu hingga selesai, lalu coba lagi."]) }
        var berkas: URL?
        if let n = i["nama"] as? String {   // file yang sama persis kayak yang kelihatan di layar
            berkas = web.berkas[Web.kunci(n)]
            guard let u = berkas, let v = try? URL(fileURLWithPath: u.path).resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey]), let ukuran = i["ukuran"] as? Int, v.fileSize == ukuran,
                  let m = v.contentModificationDate, let diubah = i["diubah"] as? Double, abs(m.timeIntervalSince1970 * 1000 - diubah) < 2000 else { return lapor(["hasil": "gagal", "pesan": "File berubah atau tidak dapat dibaca. Klik kotaknya, lalu pilih lagi."]) }
        }
        let (hasil, pesan) = await edunex.kumpulin(Kiriman(id: id, teks: i["teks"] as? String, berkas: berkas, lepas: lepas, tanda: tanda)) { lapor(["persen": $0]) }
        lapor(["hasil": hasil, "pesan": pesan])
        await edunex.perbarui()
    }

    /// Internet baru balik (Mac kebangun, Wi-Fi nyambung): yang tadi gagal dicoba lagi sekarang, nggak nunggu jadwalnya.
    func sambung(_ ada: Bool) {
        defer { nyambung = ada }
        guard ada, nyambung == false else { return }
        if six.pesan == "offline" { six.berikutnya = .distantPast }
        if edunex.pesan == "offline" { edunex.berikutnya = .distantPast }
        if versi.gagal { versi.berikutnya = .distantPast }
        cek()
    }

    // Biar Cmd+V, Cmd+C, dan Cmd+W jalan di jendela login.
    func menuEdit() {
        let m = NSMenu(), i = NSMenuItem(), e = NSMenu(title: "Edit")
        e.addItem(withTitle: "Potong", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        e.addItem(withTitle: "Salin", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        e.addItem(withTitle: "Tempel", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        e.addItem(withTitle: "Pilih semua", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        e.addItem(withTitle: "Tutup jendela", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        i.submenu = e; m.addItem(i); NSApp.mainMenu = m
    }

    @objc func pojok() {
        guard let v = NSScreen.main?.visibleFrame else { return }
        var p = NSPoint(x: v.maxX - sisi - 24, y: v.minY + 24 + sisi)
        if let w = widgetMac() {   // rata kanan, tepat di bawahnya, jaraknya sama kayak antar widget Mac
            let q = NSPoint(x: w.maxX - sisi, y: w.minY - 16)
            if q.x >= v.minX, q.y - sisi >= v.minY { p = q }
        }
        panel.setFrameTopLeftPoint(p)
        pindah()
    }

    /// Kotak yang ngelilingin semua widget Mac di layar utama. Cuma posisi jendelanya, isinya nggak kebaca.
    func widgetMac() -> NSRect? {
        guard let s = NSScreen.screens.first?.frame, let d = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[CFString: Any]] else { return nil }
        let k = d.compactMap { w -> NSRect? in
            guard let l = w[kCGWindowLayer] as? Int, l < 0, let i = w[kCGWindowOwnerPID] as? pid_t,
                  NSRunningApplication(processIdentifier: i)?.bundleIdentifier == "com.apple.notificationcenterui",
                  let b = w[kCGWindowBounds] as? NSDictionary, let r = CGRect(dictionaryRepresentation: b), r.width < 800, r.height < 800 else { return nil }
            let x = r.insetBy(dx: 8, dy: 8)   // jendelanya lebih gede 8 di tiap sisi
            return s.intersects(x) ? NSRect(x: x.minX, y: s.maxY - x.maxY, width: x.width, height: x.height) : nil
        }
        return k.dropFirst().reduce(k.first) { $0?.union($1) }
    }

    @objc func gantiUkuran(_ m: NSMenuItem) { ukuran(m.tag == 1) }

    func ukuran(_ k: Bool) {
        kecil = k
        simpan.set(k, forKey: "kecil")
        web.pageZoom = skala
        let f = panel.frame
        var b = NSRect(x: f.maxX - sisi, y: f.minY, width: sisi, height: sisi)
        if let v = panel.screen?.visibleFrame {   // jangan sampai kepotong layar
            b.origin.x = max(v.minX, min(b.minX, v.maxX - b.width))
            b.origin.y = max(v.minY, min(b.minY, v.maxY - b.height))
        }
        panel.setFrame(b, display: true)
        panel.invalidateShadow()
        pindah()
    }

    @objc func pindah() {
        simpan.set(Double(panel.frame.minX), forKey: "x")
        simpan.set(Double(panel.frame.maxY), forKey: "atas")
        simpan.set(Double(sisi), forKey: "lebar")
    }

    // Monitor dicabut atau resolusi ganti: widget jangan sampai ilang di luar layar.
    @objc func jaga() {
        let f = panel.frame
        let cukup = NSScreen.screens.contains { let i = $0.visibleFrame.intersection(f); return i.width > 200 && i.height > 200 }
        if !cukup { pojok() }
    }

    func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage) {
        guard let b = m.body as? [String: Any], let aksi = b["aksi"] as? String else { return }
        switch aksi {
        case "geser":
            web.bolehGeser = true
        case "siap": kirimJadwal(); kirimTugas(); kirimVersi(); cek()
        case "unduh": unduh()
        case "nantiVersi": versi.tunda()
        case "login": masuk()
        case "perbarui": perbarui()
        case "loginEdunex": masukEdunex()
        case "cekEdunex": perbaruiTugas()
        case "buang": if let i = b["isi"] as? [Int] { edunex.dibuang = i; kirimTugas() }
        case "tandai": if let i = b["isi"] as? String { Task { await six.tandai(i) } }
        case "bukaKelas": if let i = b["isi"] as? String { Task { if await !six.bukaKelas(i) { NSWorkspace.shared.open(URL(string: "https://six.itb.ac.id/home")!) } } }
        case "kumpulin": if let i = b["isi"] as? [String: Any] { Task { await kumpulin(i) } }
        case "six": NSWorkspace.shared.open(URL(string: "https://six.itb.ac.id/home")!)
        case "edunex": NSWorkspace.shared.open(URL(string: "https://edunex.itb.ac.id")!)
        default: break
        }
    }

    // Cuma halaman bawaan yang boleh kebuka di widget.
    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void) {
        let ok = a.request.url?.standardizedFileURL == Bundle.main.url(forResource: "index", withExtension: "html")?.standardizedFileURL
        decisionHandler(ok ? .allow : .cancel)
    }

    func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
        panel.invalidateShadow()
        #if TEST
        uji()
        #endif
    }

    func webViewWebContentProcessDidTerminate(_ w: WKWebView) { w.reload() }

    func webView(_ w: WKWebView, runOpenPanelWith p: WKOpenPanelParameters, initiatedByFrame: WKFrameInfo, completionHandler: @escaping @MainActor @Sendable ([URL]?) -> Void) {
        let o = NSOpenPanel()
        o.allowsMultipleSelection = false
        o.message = "Pilih file tugas"
        NSApp.activate(ignoringOtherApps: true)
        o.begin { [weak self] r in if r == .OK { self?.web.catat(o.urls) }; completionHandler(r == .OK ? o.urls : nil) }
    }
}

#if TEST
setvbuf(stdout, nil, _IONBF, 0)
#endif
let app = NSApplication.shared
let d = MainActor.assumeIsolated { App() }
app.delegate = d
app.setActivationPolicy(.accessory)
app.run()

import Cocoa
import WebKit

// Tandai hadir. Yang dipencet tombol asli SIX, di halaman jadwal SIX yang asli, cuma setelah lu mencet tombolnya di widget.
// Isi kirimannya nggak ditiru: belum pernah ada yang ngerekam, dan kalau SIX ngubahnya, ini tetap ikut.

/// Keadaan tombol hadir satu kelas. keadaan: buka, kirim, ragu (udah dipencet, belum kehitung), beres, tutup.
struct Hadir: Codable {
    var keadaan = "", catatan = "", dipencet = false, dasar: Int?, dicek = Date.distantPast
    /// Tombolnya masih nyala di SIX, berarti belum kecatet. Kalau kelasnya udah lewat, yang ragu tetap ragu.
    mutating func nyala(_ jalan: Bool) { if jalan || keadaan != "ragu" { keadaan = "buka"; dipencet = false } }
}

@MainActor final class JendelaSix: NSObject, NSWindowDelegate, WKNavigationDelegate, WKUIDelegate {
    private(set) var jendela: NSWindow?
    private(set) var web: WKWebView?
    private var pindah = 0, ditanya = false, tenang = Date()   // tenang: sejak dipencet, atau sejak pertanyaan SIX lu jawab
    /// Jendela yang kelihatan baru aja ditutup.
    var ditutup: () -> Void = {}
    /// SIX nanya atau ngabarin sesuatu: lu yang jawab.
    var tanya: (String, Bool) -> Bool = { teks, pilih in
        let a = NSAlert(); a.messageText = "Pesan dari SIX"; a.informativeText = teks
        a.addButton(withTitle: pilih ? "Lanjutkan" : "Tutup"); if pilih { a.addButton(withTitle: "Batal") }
        NSApp.activate(ignoringOtherApps: true)
        return a.runModal() == .alertFirstButtonReturn
    }
    private static let cari = "const b=[...document.querySelectorAll('button,a,input[type=submit],input[type=button]')].find(x=>/^(tandai hadir|mark (as )?(present|attendance))$/i.test(((x.tagName==='INPUT'?x.value:x.textContent)||'').replace(/\\s+/g,' ').trim())&&!x.matches('[disabled],.disabled,[aria-disabled=true],[data-lama]'));"

    // data-lama: tombol yang udah ada sebelum kelasnya diklik, berarti bukan punya kelas ini.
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
        return await sampai(20) { await self.js("const l=document.querySelector('a.linkpertemuan[data-url*=\"/pertemuan/'+id+'/\"]');if(document.readyState!=='complete'||!l)return false;document.querySelectorAll('button,a,input').forEach(x=>x.dataset.lama=1);l.scrollIntoView({block:'center'});l.click();return true", ["id": id]) }
    }

    /// true: tombol SIX-nya beneran kepencet, sekali. Kecatet atau nggaknya dibaca ulang dari SIX sama yang manggil.
    func pencet(_ alamat: URL, _ cookie: String, _ id: String, _ judul: String) async -> Bool {
        defer { tutup() }
        guard await buka(alamat, cookie, id, judul, kelihatan: false), await sampai(12, { await self.js(Self.cari + "return !!b") }) else { return false }
        let awal = pindah
        guard await js(Self.cari + "if(b)setTimeout(()=>b.click());return !!b") else { return false }
        tenang = Date()
        _ = await sampai(15) { !self.ditanya && self.web?.isLoading == false && (self.pindah > awal || Date().timeIntervalSince(self.tenang) > 4) }
        return true
    }

    func tutup() { jendela?.close() }

    private func js(_ s: String, _ a: [String: Any] = [:]) async -> Bool {
        guard let w = web else { return false }
        return (try? await w.callAsyncJavaScript(s, arguments: a, in: nil, contentWorld: .defaultClient)) as? Bool ?? false
    }
    private func sampai(_ detik: Double, _ f: () async -> Bool) async -> Bool {
        let w = web; var a = Date()
        while web != nil, web === w, Date().timeIntervalSince(a) < detik {
            if ditanya { a = Date() }   // SIX lagi nanya ke lu: nunggunya nggak dihitung
            if await f() { return true }
            try? await Task.sleep(nanoseconds: 150_000_000)
        }
        return false
    }

    func windowWillClose(_ n: Notification) {
        let kelihatan = jendela?.isVisible == true
        web?.stopLoading(); web?.navigationDelegate = nil; web?.uiDelegate = nil
        web = nil; jendela = nil
        if kelihatan { ditutup() }
    }
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) { pindah += 1 }
    // Cuma SIX, dan login Microsoft kalau sesinya habis.
    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void) {
        let u = a.request.url
        decisionHandler(u?.absoluteString.hasPrefix(Six.asal + "/") == true || (u?.scheme == "https" && u?.host == "login.microsoftonline.com") || u?.absoluteString == "about:blank" ? .allow : .cancel)
    }
    func webView(_ w: WKWebView, runJavaScriptAlertPanelWithMessage m: String, initiatedByFrame: WKFrameInfo, completionHandler: @escaping @MainActor @Sendable () -> Void) { ditanya = true; _ = tanya(m, false); ditanya = false; tenang = Date(); completionHandler() }
    func webView(_ w: WKWebView, runJavaScriptConfirmPanelWithMessage m: String, initiatedByFrame: WKFrameInfo, completionHandler: @escaping @MainActor @Sendable (Bool) -> Void) { ditanya = true; let ya = tanya(m, true); ditanya = false; tenang = Date(); completionHandler(ya && w === web) }
}

extension Six {
    /// Kelas yang tombolnya mungkin nyala: dari 5 menit sebelum mulai sampai 10 menit setelah selesai. Kelas tanpa id nggak punya tombol.
    var lagiJalan: [Kelas] {
        let m = Calendar.current.component(.hour, from: Date()) * 60 + Calendar.current.component(.minute, from: Date())
        return kelasHariIni.filter { m >= $0.mulai - 5 && m <= $0.selesai + 10 }
    }
    private var kelasHariIni: [Kelas] {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: Date())
        let hari = String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
        return jadwal.kelas.filter { !$0.id.isEmpty && $0.tgl == hari }
    }

    /// Ngubah catatan satu kelas, kalau masih ada: selama nunggu SIX, lu bisa aja keluar akun dan catatannya udah kehapus.
    private func ubah(_ id: String, _ f: (inout Hadir) -> Void) { if var h = hadir[id] { f(&h); hadir[id] = h } }

    /// Dipanggil tiap menit. Di luar jam kelas nggak minta apa-apa; pas kelas, satu halaman kecil tiap 2 menit.
    func cekHadir() async {
        guard let awal = akun, !ngurusHadir else { return }
        let ini = kelasHariIni, jalan = Set(lagiJalan.map(\.id))
        for k in hadir.keys where !ini.contains(where: { $0.id == k }) { hadir[k] = nil }   // punya kemarin
        for (k, h) in hadir where h.keadaan == "buka" && !jalan.contains(k) { ubah(k) { $0.keadaan = "tutup" }; kabar() }   // kelasnya udah lewat
        if pesan == "jeda", Date() < berikutnya { return }
        let perlu = ini.filter { k in
            let h = hadir[k.id]
            guard h?.keadaan != "beres", jalan.contains(k.id) || h?.keadaan == "ragu" else { return false }
            return (h?.dicek ?? .distantPast) < Date() - (jalan.contains(k.id) ? 110 : 870)   // yang belum kehitung tetap dicek setelah kelas, tiap 15 menit
        }
        guard !perlu.isEmpty else { return }
        ngurusHadir = true; defer { ngurusHadir = false; kabar() }
        do { for k in perlu where akun?.cookie == awal.cookie { hadir[k.id, default: Hadir()].dicek = Date(); try await lihat(k) } } catch { batal(error, awal) }
    }

    /// Baca jendela kelasnya. Tombolnya ilang belum tentu kecatet: yang dipercaya cuma hitungan hadir yang nambah.
    private func lihat(_ k: Kelas) async throws {
        let d = try await diri()
        let alamat = "/app/mahasiswa:\(d.nim)+\(d.term)/kelas/pertemuan/\(k.id)/mhs/\(d.sid)?returnTo=/app/mahasiswa:\(d.nim)%2B\(d.term)/kelas/jadwal/mahasiswa/\(d.sid)"
        let nyala = try await bacaan("hadir", alamat, "", jendela: true)["hadir"] as? String == "buka"
        guard let h = hadir[k.id], nyala ? h.dasar == nil : !h.keadaan.isEmpty else { return ubah(k.id) { if nyala { $0.nyala(lagiJalan.contains { $0.id == k.id }) } } }
        let n = try await diri(segar: true).hitung[k.kode]
        ubah(k.id) {
            if nyala { $0.dasar = n; $0.nyala(true) }
            else if let n, let dasar = $0.dasar, n > dasar { $0.keadaan = "beres" }
            else { $0.keadaan = $0.dipencet ? "ragu" : "tutup" }
        }
    }

    /// Cuma dari tombol di widget. Sekali pencet, sekali kirim: nggak pernah diulang sendiri.
    func tandai(_ id: String) async {
        guard nandain == nil else { return }
        nandain = id; kabar()
        defer { nandain = nil; kabar() }
        while ngurusHadir { try? await Task.sleep(nanoseconds: 50_000_000) }   // lagi ngecek: tunggu, jangan dibuang pencetannya
        guard let awal = akun, let h = hadir[id], h.keadaan == "buka", let k = lagiJalan.first(where: { $0.id == id }) else { return }
        if pesan == "jeda", Date() < berikutnya { return ubah(id) { $0.catatan = "SIX sedang meminta jeda. Kehadiran belum ditandai, coba lagi nanti." } }
        ngurusHadir = true; ubah(id) { $0.keadaan = "kirim"; $0.catatan = "" }
        defer { ngurusHadir = false }
        do {
            let d = try await diri(segar: true), n = d.hitung[k.kode]   // hitungan persis sebelum dipencet: tambahan dari pertemuan lain jangan dikira punya yang ini
            guard akun?.cookie == awal.cookie else { return }
            let kena = await jendela.pencet(alamatJadwal(d, k), awal.cookie, id, k.nama)
            ubah(id) { $0.dipencet = kena; $0.dicek = Date(); if kena { $0.dasar = n } }
            guard akun?.cookie == awal.cookie else { return }
            try await lihat(k)
            ubah(id) { if $0.keadaan == "buka" { $0.catatan = "Belum berhasil. Tekan tombolnya langsung di jendela SIX." } }
        } catch {
            ubah(id) {
                guard $0.keadaan == "kirim" else { return }
                $0.keadaan = $0.dipencet ? "ragu" : "buka"
                if !$0.dipencet { $0.catatan = "Tidak dapat terhubung ke SIX. Kehadiran belum ditandai." }
            }
            batal(error, awal)
        }
    }

    /// Jendela SIX yang kelihatan, udah login dan udah di kelasnya. Yang mencet lu sendiri. false: SIX-nya nggak bisa dibuka dari sini.
    func bukaKelas(_ id: String) async -> Bool {
        guard let a = akun, let k = jadwal.kelas.first(where: { $0.id == id }), let d = try? await diri() else { return false }
        while ngurusHadir || nandain != nil { try? await Task.sleep(nanoseconds: 50_000_000) }   // jendelanya lagi dipakai buat nandain: jangan direbut
        guard akun?.cookie == a.cookie else { return false }
        jendela.ditutup = { [weak self] in   // habis ditutup, langsung dicek. Lu mencet atau nggak di situ, widget nggak tahu
            guard let self, self.hadir[id]?.keadaan != "beres" else { return }
            self.ubah(id) { $0.dipencet = true; $0.dicek = .distantPast }
            Task { await self.cekHadir() }
        }
        await jendela.buka(alamatJadwal(d, k), a.cookie, id, k.nama, kelihatan: true)
        return true
    }

    private func alamatJadwal(_ d: Diri, _ k: Kelas) -> URL {
        URL(string: Six.asal + "/app/mahasiswa:\(d.nim)+\(d.term)/kelas/jadwal/mahasiswa/\(d.sid)?bulan=\(k.tgl.prefix(7).replacingOccurrences(of: "-", with: ""))")!
    }
}

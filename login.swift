import Cocoa
import WebKit

// Jendela login: halaman SIX atau Edunex, lalu Microsoft, yang asli. Widget nggak lihat password,
// cuma ngambil kunci sesinya setelah lu berhasil masuk. Sisanya dibuang pas jendela ditutup.
@MainActor final class Login: NSObject, NSWindowDelegate, WKNavigationDelegate, WKUIDelegate {
    private(set) var jendela: NSWindow?
    private(set) var web: WKWebView?
    private var jam: Timer?
    private var ngecek = false
    private let edunex: Bool
    private var nama: String { edunex ? "Login Edunex" : "Login ITB" }
    init(edunex: Bool) { self.edunex = edunex }
    var berhasil: (String) -> Void = { _ in }

    func buka() {
        if let j = jendela { NSApp.activate(ignoringOtherApps: true); return j.makeKeyAndOrderFront(nil) }
        let c = WKWebViewConfiguration()
        c.websiteDataStore = .nonPersistent()   // cuma di memori
        c.applicationNameForUserAgent = "Version/18.0 Safari/605.1.15"
        let w = WKWebView(frame: NSRect(x: 0, y: 0, width: 500, height: 700), configuration: c)
        w.navigationDelegate = self; w.uiDelegate = self
        let j = NSWindow(contentRect: w.frame, styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
        j.isReleasedWhenClosed = false
        j.title = nama; j.contentView = w; j.delegate = self
        j.minSize = NSSize(width: 380, height: 520)
        j.center()
        jendela = j; web = w
        NSApp.activate(ignoringOtherApps: true)
        j.makeKeyAndOrderFront(nil)
        w.load(URLRequest(url: URL(string: edunex ? Edunex.sso : Six.asal + "/login/MS365")!))
        jam = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in Task { @MainActor in await self?.cek() } }
    }

    private func cek() async {
        guard !ngecek, let w = web, let u = w.url else { return }
        if edunex {   // website Edunex nyimpen sesinya sendiri setelah lu masuk: yang diambil cuma accessToken
            guard u.absoluteString.hasPrefix(Edunex.web + "/") else { return }
            ngecek = true; defer { ngecek = false }
            guard let s = (try? await w.evaluateJavaScript("localStorage.getItem('auth')")) as? String, web === w,
                  let t = ((try? JSONSerialization.jsonObject(with: Data(s.utf8))) as? [String: Any])?["accessToken"] as? String,
                  t.range(of: "^[\\w-]+\\.[\\w-]+\\.[\\w-]+$", options: .regularExpression) != nil else { return }
            jendela?.close()
            return berhasil(t)
        }
        guard u.absoluteString.hasPrefix(Six.asal + "/"), !["/login", "/logout", "/pub"].contains(where: { u.path.hasPrefix($0) }) else { return }
        ngecek = true; defer { ngecek = false }
        guard (try? await w.evaluateJavaScript("!!document.querySelector('a[href^=\"/logout\"]')")) as? Bool == true else { return }
        let host = URL(string: Six.asal)!.host!
        let semua = await w.configuration.websiteDataStore.httpCookieStore.allCookies()
        guard web === w, let k = semua.first(where: { $0.name == "khongguan" && host.hasSuffix($0.domain.trimmingCharacters(in: CharacterSet(charactersIn: "."))) }),
              k.value.range(of: "^[\\w%+/=.-]+$", options: .regularExpression) != nil else { return }
        jendela?.close()
        berhasil("khongguan=" + k.value)
    }

    // Alamat yang lagi kebuka selalu kelihatan di judul jendela.
    func webView(_ w: WKWebView, didCommit n: WKNavigation!) { jendela?.title = nama + ", " + (w.url?.host ?? "") }

    func windowWillClose(_ n: Notification) {
        jam?.invalidate(); jam = nil
        web?.stopLoading(); web?.navigationDelegate = nil; web?.uiDelegate = nil
        web = nil; jendela = nil
    }

    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void) {
        let u = a.request.url?.absoluteString ?? ""
        decisionHandler(u.hasPrefix("https://") || u.hasPrefix(edunex ? Edunex.api + "/" : Six.asal + "/") || u == "about:blank" ? .allow : .cancel)
    }
    // SIX nolak alamat langsungnya: pakai halaman login biasa, tombolnya ada di situ.
    func webView(_ w: WKWebView, decidePolicyFor r: WKNavigationResponse, decisionHandler: @escaping @MainActor @Sendable (WKNavigationResponsePolicy) -> Void) {
        if r.isForMainFrame, let h = r.response as? HTTPURLResponse, h.statusCode >= 400, h.url?.absoluteString.hasPrefix(Six.asal + "/login/MS365") == true {
            decisionHandler(.cancel)
            w.load(URLRequest(url: URL(string: Six.asal + "/login")!))
        } else { decisionHandler(.allow) }
    }
    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if a.request.url?.scheme == "https" { w.load(a.request) }
        return nil
    }
    func webView(_ w: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) {
        guard (e as NSError).code != NSURLErrorCancelled, (e as NSError).domain == NSURLErrorDomain else { return }
        w.loadHTMLString("<body style='font:15px -apple-system;padding:40px'><p>\(edunex ? "Edunex tidak merespons. Tutup jendela ini, lalu coba lagi nanti." : "Tidak dapat terhubung. Periksa sambungan internet kamu, tutup jendela ini, lalu coba lagi.")</p></body>", baseURL: nil)
    }
}

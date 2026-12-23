import Cocoa
import WebKit

// Cuma ikut kebangun di versi uji (FLAGS=-DTEST).
#if TEST
extension App {
    // Cuma ada di versi uji: jalanin langkah dari file, simpan hasil dan gambarnya.
    func uji() {
        let e = ProcessInfo.processInfo.environment
        if let t = e["UJI_TUA"] { Task { let k = await ujiTua(t, e["UJI_OUT"]!); fflush(stdout); exit(k ? 0 : 1) }; return }
        if let b = e["UJI_HADIR"] { Task { let k = await ujiHadir(b, e["UJI_OUT"]!); fflush(stdout); exit(k ? 0 : 1) }; return }
        if e["UJI_KUMPUL"] != nil { Task { let k = await ujiKumpul(e["UJI_OUT"]!); fflush(stdout); exit(k ? 0 : 1) }; return }
        if e["UJI_EDU"] != nil { Task { await ujiEdu(e["FX"]!, e["UJI_OUT"]!); fflush(stdout); NSApp.terminate(nil) }; return }
        if e["UJI_SIX"] != nil { Task { await ujiSix(e["FX"]!, e["UJI_OUT"]!); fflush(stdout); NSApp.terminate(nil) }; return }
        guard let p = e["UJI_JS"], let out = e["UJI_OUT"], let js = try? String(contentsOfFile: p, encoding: .utf8) else { return }
        six.kabar = {}; edunex.kabar = {}   // jawaban server jangan nimpa data contoh
        let langkah = js.components(separatedBy: "\n//---\n")
        Task { @MainActor in
            for (i, l) in langkah.enumerated() {
                do { let r = try await web.callAsyncJavaScript(l, arguments: [:], in: nil, contentWorld: .page); print(i, r ?? "nil") }
                catch { print(i, "ERROR", error) }
                await gambar("\(i)", out)
            }
            for k in [false, true] { ukuran(k); let f = panel.frame
                let r = try? await web.callAsyncJavaScript("await new Promise(r=>setTimeout(r,200));const w=q('.w').getBoundingClientRect();return [innerWidth,innerHeight,w.width,w.height].join(' ')", arguments: [:], in: nil, contentWorld: .page)
                print("ukuran", k ? "kecil" : "normal", f, r ?? "nil", "di layar", NSScreen.main!.visibleFrame.contains(f))
                await gambar("ukuran-\(k ? "kecil" : "normal")", out) }
            if await self.js("return window.MOUSE||0") == "1" { await ujiMouse() }   // cuma di data klik.js
            print("jendela", panel.frame, "level", panel.level.rawValue, "ikon", CGWindowLevelForKey(.desktopIconWindow), "terlihat", panel.isVisible)
            fflush(stdout); NSApp.terminate(nil)
        }
    }
    func gambar(_ n: String, _ out: String) async {
        if let i = try? await web.takeSnapshot(configuration: nil), let t = i.tiffRepresentation, let b = NSBitmapImageRep(data: t) { try? b.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(out)/\(n).png")) }
    }
    func tunggu(_ detik: Double, _ f: () -> Bool) async -> Bool {
        let a = Date(); while !f(), Date().timeIntervalSince(a) < detik { try? await Task.sleep(nanoseconds: 30_000_000) }; return f()
    }
    func server(_ p: String) async -> String { (try? await URLSession.shared.data(from: URL(string: Six.asal + p)!)).map { String(decoding: $0.0, as: UTF8.self) } ?? "" }
    func layar() async -> String { await js("return document.querySelector('.hero').innerText.replace(/\\s+/g,' ')+' || '+document.querySelector('#cls').innerText.replace(/\\s+/g,' ')") }
    func edu(_ p: String) async -> String { (try? await URLSession.shared.data(from: URL(string: Edunex.api + p)!)).map { String(decoding: $0.0, as: UTF8.self) } ?? "" }
    func kanan() async -> String { await js("return document.querySelector('#tsum').innerText+' || '+document.querySelector('#task').innerText.replace(/\\s+/g,' ')") }
    func ujiEdu(_ fx: String, _ out: String) async {
        for k in ["92948", "93409", "95001", "95059", "95326", "97602"] {
            let d = (try? Data(contentsOf: URL(fileURLWithPath: "\(fx)/ex-course-tasks.course-id-\(k).json"))) ?? Data()
            do { let t = try Edunex.baca(JSONSerialization.jsonObject(with: d), Int(k)!, "M"); print("rekaman", k, "tugas", t.count, "terkumpul", t.filter(\.terkumpul).count, "tutup", t.filter(\.tutup).count, "tenggat", t.filter { $0.tenggat != nil }.count) } catch { print("rekaman", k, "GALAT", error) }
        }
        if let d = try? Data(contentsOf: URL(fileURLWithPath: "\(fx)/ex-course-tasks.include-classes-answers.json")), let t = try? Edunex.baca(JSONSerialization.jsonObject(with: d), 1, "M") { print("rekaman balik", t.count, t.filter(\.balik).map(\.id)) }
        print("jam", (try? Edunex.waktu("2026-09-17T12:00:00+07:00")) == (try? Edunex.waktu("2026-09-17 12:00:00")), "jam rusak ditolak", (try? Edunex.waktu("besok")) == nil)
        edunex.sambungan.jeda = 0.3; edunex.sambungan.batas = 1; edunex.pembanding = Edunex.api + "/six/login"
        _ = await tunggu(40) { !self.edunex.sibuk }
        edunex.berikutnya = .distantPast; await edunex.perbarui()
        print("mati:", edunex.pesan, "menit:", Int(edunex.berikutnya.timeIntervalSinceNow / 60 + 0.5), "|", await kanan()); await gambar("edu-mati", out)
        _ = await edu("/_mode/offline"); await klik("[data-k=cekEdunex]"); _ = await tunggu(1) { self.edunex.sibuk }; _ = await tunggu(8) { !self.edunex.sibuk }
        print("offline:", edunex.pesan, "|", await kanan())
        _ = await edu("/_mode/biasa"); sambung(false); sambung(true)
        print("internet balik, dicoba lagi sendiri:", await tunggu(8) { !self.edunex.sibuk && self.edunex.pesan == "" })
        edunex.berikutnya = .distantPast; await edunex.cek()
        print("hidup lagi:", edunex.pesan == "", "|", await kanan()); await gambar("edu-login", out)
        await klik("[data-k=loginEdunex]")
        print("jendela", await tunggu(5) { self.loginEdunex.jendela?.isVisible == true })
        for _ in 0..<150 { if (try? await loginEdunex.web?.evaluateJavaScript("!!document.querySelector('#m')")) as? Bool == true { break }; try? await Task.sleep(nanoseconds: 30_000_000) }
        print("judul", loginEdunex.jendela?.title ?? "-"); _ = try? await loginEdunex.web?.evaluateJavaScript("document.querySelector('#m').click()")
        print("login beres", await tunggu(8) { self.loginEdunex.jendela == nil && self.edunex.akun != nil })
        print("tugas datang", await tunggu(15) { !self.edunex.sibuk && self.edunex.daftar.waktu > .distantPast }, edunex.pesan, edunex.daftar.tugas.count)
        _ = await js("await new Promise(r=>setTimeout(r,900));return 1")
        print("daftar:", await kanan()); await gambar("edu-daftar", out)
        print("urut:", await js("return T.map(t=>t[9]).join(' ')+' gulir '+[...document.querySelectorAll('#task ul')].map(u=>[u.scrollHeight,u.clientHeight,u.scrollWidth<=u.clientWidth])"))
        for (i, n) in [(1, "biasa"), (4, "xss"), (3, "kelompok"), (10, "terkumpul"), (11, "tutup"), (6, "balik")] {
            _ = await js("document.querySelector(`[data-t=\"${T.findIndex(t=>t[9]===\(i))}\"]`).click();return 1")
            print("rinci", n, await js("return document.querySelector('.form').innerText.replace(/\\n+/g,' / ')")); if i == 1 { await gambar("edu-rinci", out) }
            if i == 1 { await edunex.perbarui(); print("rinci tetap kebuka pas diperbarui:", await js("return open>=0&&T[open][9]===1")) }
            _ = await js("document.querySelector('[data-a=back]').click();return 1")
        }
        print("gulir kejaga:", await js("const u=document.querySelector('#task ul');u.scrollTop=90;susunTugas();drawTask();terimaTugas({...U,sibuk:true});return document.querySelector('#task ul').scrollTop"))
        print("disusupi:", await js("return String(window.bobol)+' '+document.querySelectorAll('img').length"), "isi bawa NIM/kunci:", edunex.isi.contains("18299999") || edunex.isi.contains("aaa.bbb"))
        print("keychain:", Kunci.baca("edunex")?.cookie == "aaa.bbb.ccc", "buka ulang:", Edunex().daftar.tugas.count, "SIX kesentuh:", Kunci.baca("six") != nil)
        for m in ["mati", "offline", "500", "wifi", "wifi2", "potong", "satu", "kurang", "401tugas", "dosen", "429", "kosong", "401"] {
            _ = await edu("/_mode/biasa"); if edunex.akun == nil { await edunex.masuk("aaa.bbb.ccc") }
            if m == "429" { edunex.berikutnya = .distantPast; await edunex.perbarui() }
            _ = await edu("/_mode/\(m)"); await edunex.perbarui()
            print("mode", m, "->", edunex.pesan, "tugas", edunex.daftar.tugas.count, "gagal", edunex.daftar.gagal, "akun", edunex.akun != nil, "tinggi", Int(await js("return document.querySelector('.w').offsetHeight")) ?? 0, "|", await js("return document.querySelector('#tsum').innerText+' / '+document.querySelector('#task .ft').innerText"))
            if m == "mati" { await gambar("edu-mati-daftar", out) }
            if m == "429" { let n = await edu("/_log").count; await edunex.perbarui(); print("429 ditahan:", await edu("/_log").count == n); edunex.berikutnya = .distantPast }
        }
        edunex.keluar(); _ = await tunggu(5) { !self.edunex.sibuk }
        print("keluar:", edunex.akun == nil, Kunci.baca("edunex") == nil, simpan.data(forKey: "tugas") == nil, await kanan())
        print("LOG", await edu("/_log"))
    }
    /// Hover, tugas telat lama, hapus, balikin. Aplikasinya dibuka tiga kali: isi, pakai, ingat.
    func ujiTua(_ tahap: String, _ out: String) async -> Bool {
        var beres = true
        func cek(_ nama: String, _ ok: Bool, _ lihat: String = "") { beres = beres && ok; print(ok ? "ok   " : "GAGAL", nama, lihat) }
        if tahap == "isi" {
            func t(_ id: Int, _ nama: String, _ hari: Double, balik: Bool = false, telat: Bool = true) -> Tugas {
                Tugas(id: id, kursus: 1, matkul: "Fisika Dasar IIA", nama: nama, uraian: "", mulai: 1, tenggat: Date().ms + hari * 864e5, dikumpul: nil, terkumpul: false, balik: balik, tutup: false, telat: telat, kelompok: false)
            }
            let a = [t(1, "Besok lusa", 2.2), t(2, "Telat kemarin", -1.5), t(3, "Lama satu", -9), t(4, "Lama dua", -20), t(5, "Lama dibalikin dosen", -30, balik: true), t(6, "Telat enam hari", -6.9), t(7, "Lama ditutup", -9, telat: false)]
            Simpanan.tulis(DaftarTugas(tugas: a, gagal: [], waktu: Date()), "tugas")
            for i in 1...4 { print("isi", i) }
            return true
        }
        _ = await js("window.q=s=>document.querySelector(s);window.W8=async f=>{const t=Date.now();while(!f()&&Date.now()-t<4000)await new Promise(r=>setTimeout(r,20));return !!f()};return await W8(()=>q('#task .t'))")
        func utama() async -> String { await js("return [...document.querySelectorAll('#task ul .t')].map(x=>T[x.dataset.t][9]).join(' ')") }
        func buang() -> [Int] { (Simpanan.baca("dibuang") ?? [Int]()).sorted() }
        if tahap == "ingat" {
            cek("setelah dibuka ulang tetap kehapus", await utama() == "5 6 2 1" && buang() == [3, 4], await kanan())
            await klik("[data-h=balik]")
            cek("balikin", await js("return await W8(()=>q('[data-h=buka]'))") == "1"); _ = await tunggu(2) { buang().isEmpty }
            cek("balikin kesimpen", buang().isEmpty)
            await klik("[data-h=buka]"); _ = await js("return await W8(()=>q('.lm'))"); await klik(".lm .lnk")
            cek("hapus satu", await tunggu(3) { buang().count == 1 }, "\(buang())")
            cek("sisanya masih ada", await js("return await W8(()=>document.querySelectorAll('.lm').length===1)") == "1")
            edunex.keluar(); cek("keluar akun: catatannya bersih", buang().isEmpty)
            return beres
        }
        cek("daftar utama tanpa yang lama", await utama() == "5 6 2 1", await kanan())
        panel.orderOut(nil); panel.orderFrontRegardless(); NSApp.deactivate(); _ = await tunggu(2) { !self.panel.isKeyWindow }
        cek("jendelanya nggak aktif", !panel.isKeyWindow); cek("animasi pas dihover kepasang", web.trackingAreas.contains { $0.owner is Kursor && $0.options.contains([.activeAlways, .mouseMoved]) })
        sorot.kelihatan = { _, _ in true }   // widget uji lain bisa numpuk di tempat yang sama
        func gerak(_ p: NSPoint) {   // sama kayak AppKit: cuma area yang nyala di jendela nggak aktif yang dikabarin
            let e = NSEvent.mouseEvent(with: .mouseMoved, location: p, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 0, pressure: 0)!
            for a in web.trackingAreas where a.options.contains(.activeAlways) { (a.owner as? Kursor)?.mouseMoved(with: e) }
        }
        _ = await tunggu(10) { !self.edunex.sibuk }   // habis ini daftarnya nggak digambar ulang lagi
        let hov = "const o=s=>{const x=q('#task .t '+s);return x?+getComputedStyle(x).opacity:-1}"
        for tema in ["light", "dark"] {
            panel.orderOut(nil); panel.orderFrontRegardless(); cek("nggak aktif \(tema)", !panel.isKeyWindow)
            _ = await js("document.documentElement.dataset.theme='\(tema)';paint();return 1")
            let p = await titik("#task .t"); for x in 0..<6 { gerak(NSPoint(x: p.x + CGFloat(x), y: p.y)); try? await Task.sleep(nanoseconds: 30_000_000) }
            cek("hover \(tema)", await js("\(hov);return await W8(()=>o('.dl')===1&&o('.hm')===1&&o('.mk')===0&&o('.tg')===0)") == "1", await js("return (q('#task .t .dl')?.innerText||'-')+' | '+(q('#task .t .hm')?.innerText||'-')"))
            await gambar("hover-\(tema)", out)
            cek("digambar ulang tetap kesorot", await js("const a=q('#task .t');terimaTugas({...U,waktu:U.waktu-864e5});return a!==q('#task .t')&&q('#task .t').classList.contains('sorot')") == "1")
            gerak(await titik("#sum"))
            cek("kursor pergi \(tema)", await js("\(hov);return await W8(()=>o('.dl')===0&&o('.mk')===1)") == "1")
            await klik("[data-h=buka]")
            cek("daftar lama \(tema)", await js("return await W8(()=>document.querySelectorAll('.lm').length===2)") == "1", await kanan())
            _ = await js("await new Promise(r=>setTimeout(r,400));return 1"); await gambar("lama-\(tema)", out)
            if tema == "light" { await klik("[data-h=tutup]"); _ = await js("return await W8(()=>q('[data-h=buka]'))") }
        }
        let k = await js("return [...document.querySelectorAll('#task :is(.n,.s,.lnk,.btn,.bk,.back)')].filter(e=>e.scrollWidth>e.clientWidth+1&&getComputedStyle(e).display!=='inline').map(e=>e.className+':'+e.innerText?.slice(0,40)+' '+e.scrollWidth+'>'+e.clientWidth).join('; ')")
        cek("teks nggak kepotong", k == "", k)
        await klik(".btn[data-h=semua]")
        cek("hapus semua kesimpen", await tunggu(4) { buang() == [3, 4] }, "\(buang())")
        cek("tombol balikin", await js("return await W8(()=>/Balikin 2/.test(q('#task .ft').innerText))") == "1", await kanan())
        await gambar("kehapus", out)
        return beres
    }
    /// Ngumpulin tugas dari formulirnya, lawan Edunex tiruan yang bisa gagal di tiap langkah.
    func ujiKumpul(_ out: String) async -> Bool {
        var beres = true
        func cek(_ nama: String, _ ok: Bool, _ lihat: String = "") { beres = beres && ok; print(ok ? "ok   " : "GAGAL", nama, lihat) }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("uji-kumpul-\(getpid())"); try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        func berkas(_ nama: String, _ n: Int = 5000) -> URL { let u = dir.appendingPathComponent(nama); try? Data(repeating: 65, count: n).write(to: u); return u }
        func formulir() async -> String { await js("return (document.querySelector('.form')?.innerText||'-').replace(/\\n+/g,' / ')") }
        func buka(_ id: Int) async { _ = await js("if(open>=0)A.back();document.querySelector(`[data-t=\"${T.findIndex(t=>t[9]===\(id))}\"]`).click();return 1") }
        func taruh(_ u: URL) async { web.catat([u]); let n = (try? Data(contentsOf: u).count) ?? 0
            _ = try? await web.callAsyncJavaScript("take(new File([new Uint8Array(n)],nama));return 1", arguments: ["n": n, "nama": u.lastPathComponent], in: nil, contentWorld: .page) }
        func tulis(_ s: String) async { _ = try? await web.callAsyncJavaScript("$('txt').value=s;$('txt').oninput({target:$('txt')});return 1", arguments: ["s": s], in: nil, contentWorld: .page) }
        func kirim() async { _ = await js("q=s=>document.querySelector(s);q('[data-a=ask]').click();q('[data-a=yes]')?.click();return 1"); _ = await tunggu(1) { self.edunex.ngirim }; _ = await tunggu(30) { !self.edunex.ngirim }; _ = await tunggu(10) { !self.edunex.sibuk && !self.edunex.ngirim }; try? await Task.sleep(nanoseconds: 120_000_000) }
        func pas(_ n: String) async { let r = await js("const c=document.querySelector('.form').getBoundingClientRect(),e=[...document.querySelectorAll('.aksi *')].map(x=>x.getBoundingClientRect());return e.length&&e.every(r=>r.bottom<=c.bottom+1&&r.top>=c.top-1&&r.right<=c.right+1)?1:0"); cek("tombolnya kelihatan tanpa digulir: " + n, r == "1") }
        func masuk() async -> [[Any]] { ((try? JSONSerialization.jsonObject(with: Data(await edu("/_kirim").utf8))) as? [[Any]]) ?? [] }
        func jejak(_ l: [[Any]]) -> String { l.map { ($0[0] as! String) + " " + ($0[1] as! String).replacingOccurrences(of: "\\d{3,}|/simpan/.*", with: "#", options: .regularExpression) }.joined(separator: ", ") }
        func jawab(_ id: Int) async -> [[String: Any]] { (((try? JSONSerialization.jsonObject(with: Data(await edu("/_tugas/\(id)").utf8))) as? [String: Any])?["answers"] as? [[String: Any]]) ?? [] }
        func terkumpul(_ id: Int) async -> Bool { await jawab(id).contains { ya($0["is_sent"]) == true } }
        edunex.sambungan.jeda = 0.03; edunex.sambungan.batas = 4
        _ = await edu("/_mode/biasa"); _ = await tunggu(10) { !self.edunex.sibuk }; await edunex.masuk("aaa.bbb.ccc")
        cek("daftar siap", edunex.daftar.tugas.count == 13, edunex.pesan)

        // yang nggak boleh ada tombolnya
        for (id, n, harap) in [(3, "kelompok", "tugas kelompok"), (8, "belum dibuka", "Belum bisa dikumpulin"), (11, "ditutup", "udah ditutup"), (10, "udah terkumpul", "udah terkumpul")] {
            await buka(id); let f = await formulir(); let t = await js("return document.querySelectorAll('[data-a=ask],.drop').length"); cek("tanpa formulir: " + n, f.contains(harap) && t == "0", f) }

        // jalan mulus
        await buka(1); await gambar("kumpul-kosong", out); await pas("kosong")
        _ = await js("document.querySelector('[data-a=ask]').click();return 1"); let k1 = await formulir(); cek("tanpa file ditolak", k1.contains("Pilih file tugasnya dulu"))
        let lap = berkas("Laporan módul 2.pdf", 3_000_000); await taruh(lap)
        _ = await js("document.querySelector('[data-a=ask]').click();return 1"); let k2 = await formulir(); cek("tanpa teks ditolak", k2.contains("Isi teks jawabannya dulu"))
        await tulis("Halo <b>Pak</b> & Bu\nbaris dua\n\nparagraf dua"); _ = await js("document.querySelector('[data-a=ask]').click();return 1"); await gambar("kumpul-tanya", out); await pas("tanya")
        var l = await masuk(); cek("sebelum dipastiin nggak ada yang dikirim", l.isEmpty, jejak(l))
        _ = await js("window.PS=[];const h=hasilKumpul;window.hasilKumpul=x=>{if('persen' in x)PS.push(x.persen);h(x)};document.querySelector('[data-a=yes]').click();return 1")
        _ = await tunggu(2) { self.edunex.ngirim }; await gambar("kumpul-kirim", out); await kumpulin(["id": 1, "lepas": [Int](), "tanda": "", "teks": "dobel"])
        _ = await tunggu(20) { !self.edunex.ngirim }; _ = await tunggu(5) { false || !self.edunex.sibuk }; try? await Task.sleep(nanoseconds: 300_000_000)
        l = await masuk(); cek("urutan kirimannya", jejak(l) == "POST /blob-storage/sas, PUT #, POST /course/task/answers, PATCH /course/task/answers/#, DELETE /blob-storage//task/1/export", jejak(l))
        if l.count == 5 {
            cek("kunci sesi nggak ikut ke gudang file", l[1][3] is NSNull && l[1][2] as? Int == 3_000_000 && (l[1][4] as? [String: String])?["x-ms-blob-type"] == "BlockBlob")
            let s = l[0][5] as? String ?? ""; cek("alamat simpannya", s.range(of: "\"\\d{4}\\\\/101-Fisika-Dasar-IIA\\\\/470899-Modul-2:-Optik-Gelombang\\\\/task\\\\/9\\\\/\\d{13}_Laporan-módul-2\"", options: .regularExpression) != nil, s)
            cek("isi kumpulinnya cuma satu tanda", l[3][5] as? String == "{\"data\":{\"attributes\":{\"is_sent\":1}}}")
        }
        var j = await jawab(1); cek("jawabannya satu, isinya benar", j.count == 1 && j[0]["answer"] as? String == "<p>Halo &lt;b&gt;Pak&lt;/b&gt; &amp; Bu<br>baris dua</p><p>paragraf dua</p>" && (j[0]["files"] as? [[String: Any]])?.first?["name"] as? String == "Laporan módul 2.pdf", "\(j.first?["answer"] ?? "-")")
        var f = await formulir(); cek("di layar: terkumpul", f.contains("Terkumpul. Barusan dicek ulang"), f); await gambar("kumpul-beres", out)
        let ps = await js("return PS.join(' ')"); cek("kemajuannya kelihatan", ps.contains("100") && ps.hasSuffix("-1"), String(ps.suffix(40)))

        // gagal di tiap langkah, tugas yang sama
        await buka(2); await taruh(berkas("Tugas 3.pdf")); await tulis("Terlampir")
        for (g, harap) in [("sas", "nggak ngerespons"), ("asing", "Kumpulin lewat webnya"), ("unggah", "gagal diunggah"), ("draf", "Edunex nolak")] {
            _ = await edu("/_gagal/" + g); await kirim(); f = await formulir(); l = await masuk(); let ada = await jawab(2)
            cek("gagal " + g, f.contains(harap) && f.contains("Tugas 3.pdf") && f.lowercased().contains("belum ada yang dikumpulin") && ada.isEmpty && !l.contains { ($0[1] as! String).contains("jahat") }, f) ; if g == "unggah" { await gambar("kumpul-gagal", out); await pas("gagal") } }
        _ = await edu("/_gagal/kirim"); await kirim(); f = await formulir(); var t = await terkumpul(2)
        cek("gagal pas ngumpulin: dibilang masih draf", f.contains("udah kesimpen jadi draf") && f.contains("Dari draf lu di Edunex") && !t, f); await gambar("kumpul-draf", out); await pas("draf"); _ = await masuk()
        _ = await edu("/_gagal/kirimputus"); await kirim(); l = await masuk(); t = await terkumpul(2); j = await jawab(2); f = await formulir()
        cek("jawaban server hilang, tapi pas dicek ulang masuk", t && f.contains("Terkumpul") && j.count == 1 && (j[0]["files"] as? [Any])?.count == 1, f); cek("file nggak dikirim dua kali", jejak(l) == "PATCH /course/task/answers/#, DELETE /blob-storage//task/2/export", jejak(l))
        _ = await edu("/_gagal/drafputus"); await buka(5); await taruh(berkas("Telat.zip")); await tulis("Maaf telat"); _ = await js("document.querySelector('[data-a=ask]').click();return 1"); f = await formulir(); cek("telat: dikasih tahu", f.contains("kecatet telat"))
        _ = await js("document.querySelector('[data-a=no]').click();return 1"); await kirim(); j = await jawab(5); cek("jawaban draf hilang: nggak jadi dobel", j.count == 1 && ya(j[0]["is_sent"]) == true, "\(j.count)")

        // draf dari website
        _ = await edu("/_gagal/"); await buka(7); f = await formulir(); let isi = await js("return $('txt').value"); cek("draf dari website kebaca", f.contains("lama.pdf") && isi == "Draf lama", f); await gambar("kumpul-draf-web", out)
        _ = await edu("/_ubah/7"); await kirim(); f = await formulir(); t = await terkumpul(7); cek("draf berubah di tempat lain: berhenti", f.contains("baru aja berubah") && !t, f)
        let isi2 = await js("return $('txt').value"); cek("isian ngikut draf yang baru", isi2 == "Diubah di web"); _ = await masuk()
        await kirim(); l = await masuk(); j = await jawab(7); cek("draf utuh langsung dikumpulin", ya(j[0]["is_sent"]) == true && j[0]["answer"] as? String == "<p>Diubah di web</p>" && jejak(l).hasPrefix("PATCH /course/task/answers/77, DELETE"), jejak(l))

        // dikembaliin dosen; server bohong; server nolak
        await buka(6); await taruh(berkas("Revisi.docx")); await tulis("Udah direvisi")
        _ = await edu("/_gagal/bohong"); await kirim(); f = await formulir(); t = await terkumpul(6); cek("server bilang oke padahal nggak: nggak ngaku terkumpul", f.contains("belum terkumpul") && !t, f)
        _ = await js("document.querySelector('[data-a=lepas]').click();return 1"); f = await formulir(); cek("file draf bisa dilepas", f.contains("Nggak ikut dikumpulin"))
        _ = await edu("/_gagal/tolak"); await taruh(berkas("Revisi 2.docx")); await kirim(); f = await formulir(); j = await jawab(6)
        cek("ditolak: draf isinya file baru aja", f.contains("kode 422") && (j[0]["files"] as? [[String: Any]])?.compactMap { $0["name"] as? String } == ["Revisi 2.docx"], f)
        _ = await edu("/_gagal/"); await kirim(); t = await terkumpul(6); cek("dicoba lagi: masuk", t)

        // tanpa file, dan file yang bermasalah
        await buka(9); await tulis("Jawaban di sini"); await kirim(); t = await terkumpul(9); cek("tugas tanpa wajib file", t)
        await buka(4); await tulis("x"); await taruh(berkas("jahat.exe")); f = await formulir(); cek("jenis file ditolak", f.contains("nggak nerima jenis file")); await taruh(berkas("kosong.pdf", 0)); f = await formulir(); cek("file kosong ditolak", f.contains("kosong"))
        let h = berkas("hilang.pdf"); await taruh(h); try? FileManager.default.removeItem(at: h); _ = await masuk(); await kirim(); f = await formulir(); l = await masuk(); cek("file keburu dihapus", f.contains("nggak bisa dibaca") && l.isEmpty, f)
        await taruh(berkas("ada.pdf")); _ = await edu("/_gagal/hilang"); await kirim(); f = await formulir(); cek("server mati pas dicek ulang: bilang nggak tahu", f.contains("Pastiin di Edunex dulu"), f); await gambar("kumpul-ragu", out); await pas("ragu")
        _ = await edu("/_gagal/"); _ = await edu("/_mode/biasa"); edunex.berikutnya = .distantPast; await edunex.perbarui(); try? await Task.sleep(nanoseconds: 100_000_000); f = await formulir(); cek("server hidup lagi: ketahuan udah masuk", f.contains("udah terkumpul"), f)
        cek("nggak bisa disusupi", await js("return String(window.bobol)+document.querySelectorAll('img').length") == "undefined0")
        cek("isi tanpa NIM dan kunci", !edunex.isi.contains("18299999") && !edunex.isi.contains("aaa.bbb"))
        await buka(12); _ = await js("return 1")
        await edunex.masuk("aaa.bbb.ccc"); edunex.keluar(); _ = await tunggu(5) { !self.edunex.sibuk }
        let (hs, ps2) = await edunex.kumpulin(Kiriman(id: 3, teks: "x", berkas: nil, lepas: [], tanda: "")) { _ in }; cek("belum login: ditolak", hs == "gagal", ps2)
        return beres
    }
    /// Tandai hadir lawan SIX tiruan yang tombolnya ngirim formulir beneran.
    func ujiHadir(_ bagian: String, _ out: String) async -> Bool {
        var beres = true
        func cek(_ nama: String, _ ok: Bool, _ lihat: String = "") { beres = beres && ok; print(ok ? "ok   " : "GAGAL", nama, lihat) }
        func s(_ x: Bool...) -> Bool { !x.contains(false) }
        let id = "2194341", hd = "return (document.querySelector('.hd')?.innerText||'-').replace(/\\n+/g,' / ')"
        func baca() async { for k in six.hadir.keys { six.hadir[k]!.dicek = .distantPast }; await six.cekHadir() }
        func tombol(_ t: String) async { _ = await server("/_tombol/" + t); six.hadir = [:]; await baca() }
        func pencet(_ p: String) async { _ = await js("document.querySelector('[data-p=\(p)]').click();return 1") }
        func tekan() async -> String { await server("/_tekan") }
        func keadaan() -> String { six.hadir[id]?.keadaan ?? "-" }
        func ya() async { await pencet("tanya"); await pencet("ya"); _ = await tunggu(2) { self.six.ngurusHadir }; _ = await tunggu(60) { !self.six.ngurusHadir } }
        six.sambungan.jeda = 0.3   // jarak 2 detiknya dites di ujiSix
        six.jendela.tanya = { _, _ in cek("nggak ada pertanyaan dadakan", false); return false }
        await six.masuk("khongguan=abc123"); _ = await tunggu(20) { !self.six.sibuk && !self.six.ngurusHadir }
        cek("jadwal siap", six.lagiJalan.map(\.id) == [id], six.pesan)
        if bagian == "1" {
        await tombol("tutup"); cek("tombol belum dibuka: nggak ada apa-apa", await js(hd) == "-", keadaan())
        await tombol("mati"); cek("tombol dimatiin SIX: nggak ditampilin", await js(hd) == "-", keadaan())
        await tombol("buka"); cek("tombol nyala: muncul", await js(hd).contains("Tandai hadir"), keadaan())
        for t in ["light", "dark"] { _ = await js("document.documentElement.dataset.theme='\(t)';paint();return 1"); await gambar("hadir-buka-\(t)", out) }
        await baca(); await baca(); cek("nggak pernah mencet sendiri", await tekan() == "0")
        await pencet("tanya"); cek("ditanya dulu", await js(hd).contains("beneran di kelasnya")); await gambar("hadir-tanya", out)
        await pencet("batal"); cek("batal: nggak ada yang dikirim", s(await tekan() == "0", keadaan() == "buka"))
        await pencet("tanya"); await pencet("ya"); cek("lagi nandain", await js(hd).contains("Lagi nandain"))
        await six.tandai(id); await six.tandai(id)   // dipencet lagi pas masih jalan
        _ = await tunggu(60) { !self.six.ngurusHadir }
        cek("kecatet", s(keadaan() == "beres", (await js(hd)).contains("Udah kecatet di SIX")), await js(hd)); cek("kekirim sekali doang", await tekan() == "1", await tekan()); await gambar("hadir-beres", out)
        cek("dibuka ulang tetap kecatet", Six().hadir[id]?.keadaan == "beres"); await six.tandai(id); cek("yang udah hadir nggak bisa dipencet lagi", await tekan() == "1")
        cek("jendelanya ditutup, kuncinya kebuang", six.jendela.web == nil)
        await tombol("telat"); await ya()
        cek("hitungan belum nambah: nggak ngaku berhasil", s(keadaan() == "ragu", (await js(hd)).contains("belum nambah")), await js(hd)); await gambar("hadir-ragu", out)
        cek("yang ragu nggak dipencet ulang", await tekan() == "1"); _ = await server("/_hitung"); await baca(); cek("hitungannya nambah belakangan: jadi kecatet", keadaan() == "beres")
        } else {
        var pesan = ""; six.jendela.tanya = { t, _ in pesan = t; return false }
        await tombol("tanya"); await ya(); cek("SIX nanya, dijawab batal", s(await tekan() == "0", keadaan() == "buka", pesan == "Yakin hadir?"), await js(hd))
        six.jendela.tanya = { _, _ in true }; await ya(); cek("SIX nanya, dijawab lanjut", s(keadaan() == "beres", (await tekan()) == "1"))
        await tombol("tolak"); await ya(); cek("SIX nggak nyatet: dibilang belum berhasil", s(keadaan() == "buka", (await js(hd)).contains("Belum berhasil")), await js(hd)); await gambar("hadir-gagal", out)
        _ = await server("/_tombol/asing"); await ya(); cek("SIX minta yang lain: ragu", keadaan() == "ragu", await js(hd))
        await pencet("six"); cek("jendela SIX kebuka", await tunggu(5) { self.six.jendela.jendela?.isVisible == true }, six.jendela.jendela?.title ?? "-")
        for _ in 0..<100 { if (try? await six.jendela.web?.evaluateJavaScript("!!document.querySelector('#kode')")) as? Bool == true { break }; try? await Task.sleep(nanoseconds: 50_000_000) }
        _ = try? await six.jendela.web?.evaluateJavaScript("document.querySelector('#kode').click()"); _ = await tunggu(2) { false }
        six.jendela.tutup(); cek("diberesin di jendela SIX: kecatet", await tunggu(20) { keadaan() == "beres" }, keadaan())
        await tombol("buka"); _ = await server("/_mode/500"); await ya(); cek("SIX mati: belum ada yang dipencet", s(keadaan() == "buka", (await tekan()) == "0"), await js(hd))
        _ = await server("/_mode/habis"); await ya(); cek("sesi habis: diminta login lagi", s(six.pesan == "habis", six.akun == nil, (await tekan()) == "0"), six.pesan)
        _ = await server("/_mode/biasa"); await six.masuk("khongguan=abc123"); await tombol("buka"); _ = await server("/_mode/429"); await baca()
        let n = await server("/_log").count; await baca(); cek("SIX minta jeda: berhenti nanya", s(six.pesan == "jeda", (await server("/_log")).count == n), six.pesan)
        }
        _ = await server("/_mode/biasa")
        let log = ((try? JSONSerialization.jsonObject(with: Data(await server("/_log").utf8))) as? [[Any]]) ?? []
        let app = log.filter { ($0.last as? String)?.hasPrefix("WidgetKuliah/") == true }.compactMap { $0[2] as? Double }
        cek("tetap satu-satu dan berjarak", zip(app, app.dropFirst()).allSatisfy { $1 - $0 >= 0.28 }, "\(app.count) permintaan")
        cek("isi tanpa NIM dan kunci", !six.isi.contains("18299999") && !six.isi.contains("khongguan"))
        six.keluar(); cek("keluar: catatannya bersih", six.hadir.isEmpty && simpan.data(forKey: "hadir") == nil)
        return beres
    }
    func ujiSix(_ fx: String, _ out: String) async {
        _ = await js("window.TT=async()=>{const t=Date.now();while(vis!==v&&Date.now()-t<5000)await new Promise(r=>setTimeout(r,20))};await TT();return 1")
        // 1. pembaca lawan halaman SIX rekaman
        func fxBaca(_ a: String, _ f: String, _ b: String) async -> [String: Any] { (try? await six.baca(a, (try? String(contentsOfFile: "\(fx)/fx-\(f).html", encoding: .utf8)) ?? "", b)) ?? [:] }
        print("home", await fxBaca("home", "home", ""), "dosen", await fxBaca("home", "report-lecturer-home-home", ""))
        print("status", await fxBaca("status", "statusmhs", "18299999"), "salah nim", await fxBaca("status", "statusmhs", "999"))
        for (f, b) in [("kelas-jadwal-mahasiswa-2021000001", "202610"), ("report-unlinked-class-kelas-jadwal-mahasiswa-2021000001-bulan-202611", "202611")] {
            let j = await fxBaca("jadwal", f, b), k = j["kelas"] as? [[String: Any]] ?? []
            print("jadwal", b, "kelas", k.count, "tanpa id", k.filter { $0["id"] as? String == "" }.count, "gagal", (j["gagal"] as? [Any])?.count ?? -1, j["galat"] ?? "", j["tab"] ?? "", "|", k.first ?? [:], "|", k.first { $0["id"] as? String == "" } ?? [:])
        }
        // 2. login
        print("akun awal", six.akun != nil, "|", await layar()); await gambar("six-belum", out)
        _ = await server("/_mode/tolak")
        await klik("[data-k=login]")
        print("jendela login", await tunggu(5) { self.login.jendela?.isVisible == true })
        for _ in 0..<2 {   // /login (alamat langsungnya ditolak), lalu halaman Microsoft tiruan
            for _ in 0..<150 { if (try? await login.web?.evaluateJavaScript("!!document.querySelector('#m')&&document.readyState==='complete'")) as? Bool == true { break }; try? await Task.sleep(nanoseconds: 30_000_000) }
            let p = login.web?.url?.path
            print("halaman", p ?? "-", "judul", login.jendela?.title ?? "-")
            _ = try? await login.web?.evaluateJavaScript("document.querySelector('#m').click()")
            _ = await tunggu(4) { self.login.web == nil || self.login.web?.url?.path != p }
        }
        _ = await server("/_mode/biasa")
        print("login beres", await tunggu(8) { self.login.jendela == nil && self.six.akun != nil }, "sibuk:", await layar())
        print("jadwal datang", await tunggu(15) { !self.six.sibuk && !self.six.jadwal.bulan.isEmpty }, six.pesan)
        _ = await js("await TT();return 1"); print("hari ini:", await layar()); await gambar("six-hari-ini", out)
        for h in 1...6 { _ = await js("document.querySelector('[data-d=\"\(h)\"]').click();await TT();return 1"); print("hari", h, await layar()); if h == 2 || h == 4 { await gambar("six-hari-\(h)", out) } }
        print("disusupi:", await js("return String(window.bobol)+' '+document.querySelectorAll('img').length"), "isi bawa NIM/kunci:", six.isi.contains("18299999") || six.isi.contains("khongguan"))
        print("keychain:", Kunci.baca("six")?.nim ?? "kosong", "buka ulang:", Six().jadwal.kelas.count, Six().akun != nil)
        _ = await js("document.querySelector('[data-d=\"0\"]').click();return 1")
        // 3. keadaan jelek: jadwal lama harus tetap ada
        for m in ["500", "wifi", "wifi2", "potong", "datainduk", "berubah", "429", "habis"] {
            if six.akun == nil { _ = await server("/_mode/biasa"); await six.masuk("khongguan=abc123") }
            _ = await server("/_mode/\(m)"); six.berikutnya = .distantPast
            await six.perbarui()
            print("mode", m, "->", six.pesan, "kelas", six.jadwal.kelas.count, "akun", six.akun != nil, "|", await js("return document.querySelector('#cls .ft').innerText"))
            if m == "429" { let n = await server("/_log").count; await six.perbarui(); print("429 ditahan:", await server("/_log").count == n, "menit:", Int(six.berikutnya.timeIntervalSinceNow / 60)); six.berikutnya = .distantPast; _ = await server("/_mode/biasa"); await six.perbarui(); print("pulih:", six.pesan == "") }
        }
        await gambar("six-habis", out)
        _ = await server("/_mode/dosen"); await six.masuk("khongguan=abc123"); print("mode dosen ->", six.pesan)
        six.keluar(); print("keluar:", six.akun == nil, Kunci.baca("six") == nil, simpan.data(forKey: "jadwal") == nil, await layar())
        print("LOG", await server("/_log"))
    }
    func js(_ s: String) async -> String { (try? await web.callAsyncJavaScript(s, arguments: [:], in: nil, contentWorld: .page)).map { "\($0 ?? "nil")" } ?? "GAGAL" }
    func titik(_ pilih: String) async -> NSPoint {
        let a = await js("const r=document.querySelector(`\(pilih)`).getBoundingClientRect();return (r.left+r.width/2)+' '+(r.top+r.height/2)").split(separator: " ").compactMap { Double($0) }
        return NSPoint(x: a[0] * skala, y: panel.frame.height - a[1] * skala)
    }
    func mouse(_ t: NSEvent.EventType, _ p: NSPoint) {
        panel.sendEvent(NSEvent.mouseEvent(with: t, location: p, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: t == .leftMouseUp ? 0 : 1)!)
    }
    func klik(_ s: String) async { let p = await titik(s); mouse(.leftMouseDown, p); mouse(.leftMouseUp, p) }
    func ujiMouse() async {
        _ = await js("if(open>=0)A.back();day=0;now=v=8;drawDay();return await W8(()=>vis===v)")
        await klik("#days button:nth-child(3)")
        print("klik hari:", await js("return await W8(()=>day===2)"))
        await klik("#pk"); print("klik balik:", await js("return await W8(()=>day===0)"))
        let f0 = panel.frame, p = NSPoint(x: 300 * skala, y: f0.height - 12)
        mouse(.leftMouseDown, p)
        for _ in 0..<200 where !web.bolehGeser { try? await Task.sleep(nanoseconds: 10_000_000) }
        mouse(.leftMouseDragged, NSPoint(x: p.x - 60, y: p.y + 40)); mouse(.leftMouseUp, p)
        print("geser:", panel.frame.minX - f0.minX, panel.frame.minY - f0.minY, "tersimpan", simpan.double(forKey: "x") == Double(panel.frame.minX))
        panel.setFrameOrigin(f0.origin)
        await klik("[data-t='1']"); print("buka tugas:", await js("return await W8(()=>open===1&&q('#txt'))?'ya':'tidak'"))
        await klik("#txt"); print("fokus:", await js("return await W8(()=>document.activeElement.id==='txt')"))
        for c in "halo" { for t in [NSEvent.EventType.keyDown, .keyUp] {
            panel.sendEvent(NSEvent.keyEvent(with: t, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber, context: nil, characters: String(c), charactersIgnoringModifiers: String(c), isARepeat: false, keyCode: ["h": 4, "a": 0, "l": 37, "o": 31][c]!)!) } }
        print("ketik:", await js("await W8(()=>F.text==='halo');return F.text"))
        let u = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("Laporan uji.pdf"); try? Data(repeating: 65, count: 5000).write(to: u)
        for sasaran in [".drop", "[data-t='2']"] {
            print("mulai", sasaran, await js("return 1")); if sasaran != ".drop" { print("kembali", await js("A.back();F={};return open")) }
            let s = Seret(panel, await titik(sasaran), u)
            _ = web.draggingEntered(s)
            var op: NSDragOperation = []
            for _ in 0..<100 where op.isEmpty { try? await Task.sleep(nanoseconds: 20_000_000); op = web.draggingUpdated(s) }
            print("op", op.rawValue)
            let siap = web.prepareForDragOperation(s)
            let ok = siap && web.performDragOperation(s)
            web.concludeDragOperation(s)
            let punya = web.responds(to: #selector(NSDraggingDestination.draggingEnded(_:))); print("punya draggingEnded:", punya)
            if punya { web.draggingEnded(s) }   // AppKit juga ngecek dulu
            print("dilepas", ok)
            print("jatuhin ke", sasaran, "op", op.rawValue, ok, await js("await W8(()=>F.file&&open>=0);return [open,F.file?.name,F.file?.size,F.file?(await F.file.text()).length:0,F.err||'-'].join(' | ')"))
        }
        try? FileManager.default.removeItem(at: u)
    }
}
final class Seret: NSObject, NSDraggingInfo {
    let w: NSWindow, p: NSPoint, pb = NSPasteboard.withUniqueName()
    init(_ w: NSWindow, _ p: NSPoint, _ u: URL) { self.w = w; self.p = p; super.init(); pb.clearContents(); pb.writeObjects([u as NSURL]) }
    var draggingDestinationWindow: NSWindow? { w }
    var draggingSourceOperationMask: NSDragOperation { [.copy, .generic, .link] }
    var draggingLocation: NSPoint { p }
    var draggedImageLocation: NSPoint { p }
    var draggedImage: NSImage? { nil }
    var draggingPasteboard: NSPasteboard { pb }
    var draggingSource: Any? { nil }
    static var no = 0
    let draggingSequenceNumber: Int = { no += 1; return no }()
    func slideDraggedImage(to: NSPoint) {}
    var draggingFormation: NSDraggingFormation = .default
    var animatesToDestination = false
    var numberOfValidItemsForDrop = 1
    func enumerateDraggingItems(options: NSDraggingItemEnumerationOptions, for: NSView?, classes: [AnyClass], searchOptions: [NSPasteboard.ReadingOptionKey: Any], using: (NSDraggingItem, Int, UnsafeMutablePointer<ObjCBool>) -> Void) {}
    var springLoadingHighlight: NSSpringLoadingHighlight { .none }
    func resetSpringLoading() {}
}
#endif

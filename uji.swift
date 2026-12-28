import Cocoa
import WebKit

// Cuma ikut kebangun di versi uji (FLAGS=-DTEST).
#if TEST
extension App {
    // Cuma ada di versi uji: jalanin langkah dari file, simpan hasil dan gambarnya.
    func uji() {
        guard !UserDefaults.standard.bool(forKey: "ujiJalan-\(getpid())") else { return }; UserDefaults.standard.set(true, forKey: "ujiJalan-\(getpid())")   // halaman dimuat ulang: tesnya jangan kemulai lagi
        let e = ProcessInfo.processInfo.environment
        if let t = e["UJI_TUA"] { Task { let k = await ujiTua(t, e["UJI_OUT"]!); fflush(stdout); exit(k ? 0 : 1) }; return }
        if e["UJI_RILIS"] != nil { Task { let k = await ujiVersi(e["UJI_OUT"]!); fflush(stdout); exit(k ? 0 : 1) }; return }
        if let b = e["UJI_KACAU"] { Task { let k = await ujiKacau(UInt64(b) ?? 1); fflush(stdout); exit(k ? 0 : 1) }; return }
        if e["UJI_PELAN"] != nil { Task { let k = await ujiPelan(); fflush(stdout); exit(k ? 0 : 1) }; return }
        if let b = e["UJI_HADIR"] { Task { let k = await ujiHadir(b, e["UJI_OUT"]!); fflush(stdout); exit(k ? 0 : 1) }; return }
        if let b = e["UJI_KUMPUL"] { Task { let k = await ujiKumpul(e["UJI_OUT"]!, b == "2"); fflush(stdout); exit(k ? 0 : 1) }; return }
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
    /// Pemberitahuan versi baru, lawan halaman rilis GitHub tiruan.
    func ujiVersi(_ out: String) async -> Bool {
        var beres = true
        func cek(_ nama: String, _ ok: Bool, _ lihat: String = "") { beres = beres && ok; print(ok ? "ok   " : "GAGAL", nama, lihat) }
        func rilis(_ p: String) async -> String { (try? await URLSession.shared.data(from: URL(string: p, relativeTo: Versi.tanya!)!)).map { String(decoding: $0.0, as: UTF8.self) } ?? "" }
        func ulang() async { versi.berikutnya = .distantPast; await versi.cek() }
        func tampak() async -> Bool { await js("return !document.querySelector('#vb').hidden") == "1" }
        func menit() -> Int { Int((versi.berikutnya.timeIntervalSinceNow / 60).rounded()) }
        for (a, b, k) in [("0.10", "0.9", true), ("1.0", "0.9.1", true), ("0.9.1", "0.9", true), ("0.9", "0.9.1", false), ("1.0", "1.0.0", false), ("0.9", "0.10", false), ("0.9.1", "0.9.1", false)] { cek("urutan \(a) lawan \(b)", Versi.lebihBaru(a, b) == k) }

        cek("pas dibuka langsung ngecek dan muncul", await tunggu(8) { self.versi.baru == "99.0" }); _ = await js("await new Promise(r=>setTimeout(r,400));return 1")
        cek("pemberitahuannya kelihatan", await tampak(), await js("return document.querySelector('#vb').innerText.replace(/\\s+/g,' ')"))
        var buka: [URL] = []; bukaAlamat = { buka.append($0) }
        cek("menu: unduh", menu("Unduh versi 99.0")); cek("menu: kebuka halaman rilis", await tunggu(3) { buka == [Versi.halaman] }); buka = []
        cek("ngecek lagi besok", menit() == 1440, "\(menit())")
        let n = await rilis("/_log"); await versi.cek(); await versi.cek(); cek("belum waktunya: nggak nanya", await rilis("/_log") == n)
        let lain = Versi(); cek("dibuka ulang: masih inget, nggak nanya lagi", lain.baru == "99.0" && lain.tampil == "99.0" && lain.berikutnya > Date())
        for t in ["light", "dark"] { _ = await js("document.documentElement.dataset.theme='\(t)';paint();return 1"); await gambar("versi-\(t)", out) }
        let r = await js("const b=e=>document.querySelector(e).getBoundingClientRect(),a=b('#vb'),s=b('.scene');return a.right<=s.right&&a.top>=s.top&&[...document.querySelectorAll('.hero h2,.hero .big *,.hero #sum')].every(e=>e.getBoundingClientRect().right<=a.left)&&[...document.querySelectorAll('#vb button')].every(e=>e.offsetHeight>=40&&e.offsetWidth>=40)")
        cek("nggak nabrak tulisan lain", r == "1", await js("return JSON.stringify(document.querySelector('#vb').getBoundingClientRect())"))
        cek("ngintip jam lain: gantian sama tombol kembali", await js("v=v>12?7:18;drawDay();const a=document.querySelector('#vb').hidden&&!document.querySelector('#pk').hidden;document.querySelector('#pk').click();return a&&!document.querySelector('#vb').hidden&&document.querySelector('#pk').hidden") == "1")
        cek("halaman dimuat ulang: muncul lagi", await { web.reload(); try? await Task.sleep(nanoseconds: 1_500_000_000); return await tampak() }())

        await klik("#vb [data-k=unduh]"); _ = await tunggu(3) { !buka.isEmpty }
        cek("Unduh: buka halaman rilis", buka == [Versi.halaman], "\(buka)"); let masih = await tampak(); cek("Unduh: pemberitahuannya masih ada", masih)
        await klik("#vb [data-k=nantiVersi]"); _ = await tunggu(3) { self.versi.tampil == "" }; try? await Task.sleep(nanoseconds: 200_000_000)
        cek("Nanti: ilang", await !tampak() && versi.tampil == ""); cek("Nanti: di menu tetap ada", menu("Unduh versi 99.0", tekan: false))
        cek("Nanti: kesimpen", Versi().tampil == "" && Versi().baru == "99.0")
        versi.nanti?.kapan = Date() - 6.9 * 86400; await versi.cek(); cek("Nanti: belum seminggu", await !tampak())
        versi.nanti?.kapan = Date() - 7.1 * 86400; await versi.cek(); try? await Task.sleep(nanoseconds: 200_000_000); cek("Nanti: seminggu kemudian muncul lagi", await tampak())
        versi.tunda(); _ = await rilis("/_versi/v99.1"); await ulang(); try? await Task.sleep(nanoseconds: 200_000_000); cek("Nanti: ada yang lebih baru lagi, langsung muncul", await tampak() && versi.baru == "99.1")

        for (m, j) in [("mati", 60), ("404", 60), ("500", 60), ("wifi", 60), ("wifi2", 60), ("luar", 60), ("muter", 60), ("429", 120)] {
            _ = await rilis("/_mode/\(m)"); _ = await rilis("/_versi/v0.1"); await ulang()
            cek("\(m): yang udah ketahuan tetap, nyoba lagi \(j) menit", versi.baru == "99.1" && menit() == j, "\(versi.baru ?? "-") \(menit())")
        }
        _ = await rilis("/_mode/mati"); await ulang(); _ = await rilis("/_mode/biasa"); _ = await rilis("/_versi/v99.2"); sambung(false); sambung(true)
        cek("internet balik: dicoba lagi sendiri", await tunggu(5) { self.versi.baru == "99.2" })
        _ = await rilis("/_mode/pindah"); _ = await rilis("/_versi/v99.3"); await ulang(); cek("repo ganti nama: tetap ngikut", versi.baru == "99.3" && menit() == 1440)
        _ = await rilis("/_mode/biasa")
        for t in ["terbaru", "v1", "v99.0-beta", "v9999999999999999999.0", "v1.2%3Cimg%3E"] { _ = await rilis("/_versi/\(t)"); await ulang(); cek("tag aneh \(t) dicuekin", versi.baru == "99.3" && menit() == 60, versi.baru ?? "-") }
        for t in ["v" + versi.ini, versi.ini, "v0.1"] { _ = await rilis("/_versi/\(t)"); await ulang(); try? await Task.sleep(nanoseconds: 200_000_000); cek("\(t): nggak lebih baru, ilang", await !tampak() && versi.baru == nil && !menu("Unduh versi", tekan: false)) }
        return beres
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
            cek("menu: kembalikan", menu("Kembalikan 2 tugas yang dihapus"))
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
        cek("jendelanya nggak aktif", !panel.isKeyWindow)
        sorot.kelihatan = { _, _ in true }   // widget uji lain bisa numpuk di tempat yang sama
        sorot.tampak = { _ in true }
        func gerak(_ p: NSPoint) { sorot.posisi = { [panel] in panel!.convertPoint(toScreen: p) } }   // kursor pura-pura, yang beneran punya lu nggak digerakin
        _ = await tunggu(10) { !self.edunex.sibuk }   // habis ini daftarnya nggak digambar ulang lagi
        let hov = "const g=s=>getComputedStyle(q('#task .t '+s)),kotak=()=>getComputedStyle(q('#task .t')).backgroundColor!=='rgba(0, 0, 0, 0)',nyala=()=>kotak()&&g('.z .wk').transform.endsWith('-20)'),mati=()=>!kotak()&&g('.z .wk').transform==='none'"
        for tema in ["light", "dark"] {
            panel.orderOut(nil); panel.orderFrontRegardless(); cek("nggak aktif \(tema)", !panel.isKeyWindow)
            _ = await js("document.documentElement.dataset.theme='\(tema)';paint();return 1")
            let p = await titik("#task .t"); for x in 0..<6 { gerak(NSPoint(x: p.x + CGFloat(x), y: p.y)); try? await Task.sleep(nanoseconds: 30_000_000) }
            cek("hover \(tema)", await js("\(hov);return await W8(nyala)") == "1", await js("return q('#task .t').innerText.replace(/\\n+/g,' / ')+' | '+q('#task .t').getAttribute('aria-label')"))
            await gambar("hover-\(tema)", out)
            cek("digambar ulang tetap kesorot", await js("const a=q('#task .t');terimaTugas({...U,waktu:U.waktu-864e5});return a!==q('#task .t')&&q('#task .t').classList.contains('sorot')") == "1")
            sorot.kelihatan = { _, _ in false }; cek("ketutup jendela lain \(tema)", await js("\(hov);return await W8(mati)") == "1"); sorot.kelihatan = { _, _ in true }
            cek("kebuka lagi, kursor diam \(tema)", await js("\(hov);return await W8(nyala)") == "1")
            gerak(await titik("#sum"))
            cek("pindah ke langit \(tema)", await js("\(hov);return await W8(mati)") == "1"); gerak(await titik("#task .t")); _ = await js("\(hov);return await W8(nyala)"); gerak(NSPoint(x: -50, y: -50))
            cek("kursor pergi \(tema)", await js("\(hov);return await W8(mati)") == "1")
            await klik("[data-h=buka]")
            cek("daftar lama \(tema)", await js("return await W8(()=>document.querySelectorAll('.lm').length===2)") == "1", await kanan())
            _ = await js("await new Promise(r=>setTimeout(r,400));return 1"); await gambar("lama-\(tema)", out)
            if tema == "light" { await klik("[data-h=tutup]"); _ = await js("return await W8(()=>q('[data-h=buka]'))") }
        }
        // tugas dibuka: panelnya melebar nutupin jadwal, Esc nutup lagi asal nggak ada isian
        let lebar = "const lb=()=>Math.round(q('#kt').getBoundingClientRect().width),tutup=()=>getComputedStyle(q('#ks')).visibility==='hidden',esc=()=>dispatchEvent(new KeyboardEvent('keydown',{key:'Escape'}))"
        _ = await js("if(q('[data-h=tutup]'))q('[data-h=tutup]').click();return 1")
        cek("urutan kelompok", await js("return [...document.querySelectorAll('.gp')].map(x=>x.innerText).join('|')") == "Terlambat|Berikutnya", await js("return [...document.querySelectorAll('.gp')].map(x=>x.innerText).join('|')"))
        await klik("[data-t=\"0\"]")
        cek("melebar nutupin jadwal", await js("\(lebar);return await W8(()=>lb()===639&&tutup())") == "1", await js("\(lebar);return lb()+' '+tutup()"))
        cek("absen kebuka: ada di atas formulir, isian aman", await js("F.text='jangan ilang';draw();const h=D[0][3];D[0][3]=[['Kelas uji',0,24,'9024','Kuliah','uji']];S.hadir={...S.hadir,uji:['buka','']};absen();const b=q('#absen [data-p=tanya]');b?.click();const r=!!b&&!!q('#absen [data-p=ya]')&&q('#txt').value==='jangan ilang';q('#absen [data-p=batal]')?.click();D[0][3]=h;S.hadir={};drawDay();return r&&!q('#absen').innerText") == "1")
        cek("Esc: isian nggak ilang", await js("dispatchEvent(new KeyboardEvent('keydown',{key:'Escape'}));return open>=0") == "1")
        cek("Esc: ketutup, jadwal balik", await js("\(lebar);F.text=F.asli;esc();return open<0&&await W8(()=>lb()===316&&!tutup())") == "1", await js("\(lebar);return open+' '+lb()+' '+tutup()"))
        await klik("[data-h=buka]"); _ = await js("return await W8(()=>q('.lm'))")
        let k = await js("return [...document.querySelectorAll('#task :is(.n,.s,.lnk,.btn,.bk,.back)')].filter(e=>e.scrollWidth>e.clientWidth+1&&getComputedStyle(e).display!=='inline').map(e=>e.className+':'+e.innerText?.slice(0,40)+' '+e.scrollWidth+'>'+e.clientWidth).join('; ')")
        cek("teks nggak kepotong", k == "", k)
        await klik(".btn[data-h=semua]")
        cek("hapus semua kesimpen", await tunggu(4) { buang() == [3, 4] }, "\(buang())")
        cek("panelnya tetap satu baris di bawah", await js("return await W8(()=>q('#task .ft').offsetHeight<48&&!q('[data-h=buka]'))") == "1", await kanan())
        await gambar("kehapus", out)
        return beres
    }
    /// Ngumpulin tugas dari formulirnya, lawan Edunex tiruan yang bisa gagal di tiap langkah.
    /// Pencetan, keluar, login, dan server rusak yang numpuk acak. Bijinya tetap, jadi bisa diulang persis.
    func ujiKacau(_ biji: UInt64) async -> Bool {
        var beres = true, acak = biji &* 0x9E3779B97F4A7C15 | 1
        func cek(_ nama: String, _ ok: Bool, _ lihat: String = "") { beres = beres && ok; print(ok ? "ok   " : "GAGAL", nama, lihat) }
        func n(_ b: Int) -> Int { acak ^= acak << 13; acak ^= acak >> 7; acak ^= acak << 17; return Int(acak % UInt64(b)) }
        // simpanan rusak: harus tetap kebuka
        for d in ["", "{", "null", "[]", "{\"2194341\":null}", "{\"2194341\":{\"keadaan\":7}}", "\u{0}\u{1}"] { for k in ["hadir", "jadwal", "tugas", "dibuang"] { simpan.set(Data(d.utf8), forKey: k) }; let s = Six(), e = Edunex(); if !s.hadir.isEmpty || !e.daftar.tugas.isEmpty { cek("simpanan rusak diabaikan", false, d) } }
        for k in ["hadir", "jadwal", "tugas", "dibuang"] { simpan.set("bukan data", forKey: k); _ = Six(); _ = Edunex(); simpan.removeObject(forKey: k) }
        cek("simpanan rusak: tetap kebuka", true)

        six.sambungan.jeda = 0.02; edunex.sambungan.jeda = 0.02; six.sambungan.batas = 2; edunex.sambungan.batas = 2
        six.jendela.tanya = { _, _ in n(2) == 0 }
        _ = await js("window.errs=[];addEventListener('error',e=>errs.push(e.message+' '+e.lineno));addEventListener('unhandledrejection',e=>errs.push('janji '+e.reason));return 1")
        let f = FileManager.default.temporaryDirectory.appendingPathComponent("kacau-\(getpid()).pdf"); try? Data(repeating: 65, count: 9000).write(to: f); defer { try? FileManager.default.removeItem(at: f) }
        let mulai = Date(); var langkah = 0, jejak: [String] = [], ky = 0, tugas: [Task<Void, Never>] = []
        _ = await server("/_tombol/buka"); await six.masuk("khongguan=abc123"); _ = await edu("/_mode/biasa"); await edunex.masuk("aaa.bbb.ccc")
        while Date().timeIntervalSince(mulai) < 40 {
            langkah += 1; let a = n(20); jejak.append("\(a)")
            switch a {
            case 0: six.keluar()
            case 1, 2: tugas.append(Task { await self.six.masuk("khongguan=abc123") })
            case 3: edunex.keluar()
            case 4, 5: tugas.append(Task { await self.edunex.masuk(n(3) == 0 ? "xxx.yyy.zzz" : "aaa.bbb.ccc") })
            case 6: _ = await server("/_mode/" + ["biasa", "500", "429", "habis", "wifi", "potong"][n(6)]); six.berikutnya = .distantPast
            case 7: _ = await edu("/_mode/" + ["biasa", "500", "429", "401", "wifi", "potong", "satu"][n(7)]); edunex.berikutnya = .distantPast
            case 8: _ = await edu("/_gagal/" + ["", "sas", "unggah", "draf", "drafputus", "kirim", "kirimputus", "bohong", "tolak", "tandatangan"][n(10)])
            case 9: _ = await server("/_mode/biasa"); _ = await edu("/_mode/biasa"); _ = await edu("/_gagal/"); six.berikutnya = .distantPast; edunex.berikutnya = .distantPast;
            case 10: for k in Array(six.hadir.keys) { six.hadir[k]?.dicek = .distantPast }; cekSemua(&tugas)
            case 11: _ = await server("/_tombol/" + ["buka", "tanya", "asing", "telat", "tolak"][n(5)])
            case 12: tugas.append(Task { _ = await self.six.bukaKelas("2194341") })
            case 13: six.jendela.tutup()
            case 14: await js("const b=document.querySelector('[data-p=tanya]');if(b){b.click();const y=document.querySelector('[data-p=ya]');if(y){y.click();return 1}}return 0") == "1" ? (ky += 1) : ()
            case 15: sambung(false); sambung(true)
            case 16, 17: web.catat([f]); let m = ((try? f.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)?.timeIntervalSince1970 ?? 0) * 1000
                _ = await js("if(F.step==='send')return 0;if(open>=0)A.back();const b=[...document.querySelectorAll('[data-t]')];if(!b.length)return 0;b[\(n(50))%b.length].click();if(!document.querySelector('[data-a=ask]'))return 0;if(\(n(3)))take(new File([new Uint8Array(9000)],'\(f.lastPathComponent)',{lastModified:\(m)}));if(!$('txt').readOnly){$('txt').value='isi \(langkah)';$('txt').oninput({target:$('txt')})}document.querySelector('[data-a=ask]').click();const y=document.querySelector('[data-a=yes]');if(y&&\(n(5))){y.click()}return 1")
            case 18: _ = await js("if(F.step!=='send'&&open>=0)A.back();return 1")
            default: web.reload(); _ = await tunggu(3) { !self.web.isLoading }; try? await Task.sleep(nanoseconds: 100_000_000); _ = await js("if(!window.errs){window.errs=[];addEventListener('error',e=>errs.push(e.message+' '+e.lineno));}return 1")
            }
            let err = await js("return (window.errs||[]).join('; ')"); if err != "", err != "GAGAL" { cek("galat di halaman setelah " + jejak.suffix(6).joined(separator: ","), false, err); _ = await js("errs.length=0;return 1") }
            try? await Task.sleep(nanoseconds: UInt64(n(140)) * 1_000_000)
        }
        cek("\(langkah) langkah acak tanpa mati", true)
        // habis dikacauin, semuanya harus balik normal
        six.jendela.tanya = { _, _ in true }; for t in tugas { await t.value }; six.jendela.tutup()   // yang masih jalan ditunggu dulu
        _ = await server("/_mode/biasa"); _ = await edu("/_mode/biasa"); _ = await edu("/_gagal/"); six.jendela.tanya = { _, _ in true }
        cek("nggak ada yang nyangkut", await tunggu(30) { !self.six.ngurusHadir && self.six.nandain == nil && !self.six.sibuk && !self.edunex.ngirim && !self.edunex.sibuk }, "\(six.ngurusHadir) \(six.nandain ?? "-") \(six.sibuk) \(edunex.ngirim) \(edunex.sibuk)")
        six.keluar(); _ = await server("/_tombol/buka"); await six.masuk("khongguan=abc123"); _ = await tunggu(10) { !self.six.sibuk }; await six.cekHadir(); await six.tandai("2194341"); cek("tandai hadir masih jalan", six.hadir["2194341"]?.keadaan == "beres", "\(six.hadir["2194341"].map { "\($0)" } ?? "-") pesan \(six.pesan) akun \(six.akun != nil) kelas \(six.lagiJalan.count) tekan \(await server("/_tekan"))")
        edunex.keluar(); _ = await tunggu(5) { !self.edunex.sibuk }; await edunex.masuk("aaa.bbb.ccc"); cek("daftar tugas masih jalan", edunex.daftar.tugas.count == 13, "\(edunex.daftar.tugas.count) \(edunex.pesan)")
        let s = ((try? JSONSerialization.jsonObject(with: Data(await edu("/_semua").utf8))) as? [[Any]]) ?? []
        cek("nggak ada jawaban dobel", s.count == 13 && s.allSatisfy { ($0[1] as? [Any])?.count ?? 9 <= 1 }); cek("nggak ada file dobel", s.allSatisfy { let n = (($0[1] as? [[String: Any]])?.first?["files"] as? [[String: Any]] ?? []).compactMap { $0["name"] as? String }; return Set(n).count == n.count })
        cek("tugas kelompok, yang ditutup, dan yang belum dibuka nggak kesentuh", s.filter { ["3", "8", "11", "12"].contains($0[0] as? String) }.allSatisfy { ($0[1] as? [Any])?.isEmpty == true })
        let lg = ((try? JSONSerialization.jsonObject(with: Data(await server("/_log").utf8))) as? [[Any]]) ?? [], kena = lg.filter { $0[0] as? String == "POST" }.count, kumpul = s.filter { ya((($0[1] as? [[String: Any]])?.first)?["is_sent"]) == true }.count
        cek("SIX nggak pernah kepencet lebih dari yang lu pencet", kena >= 1 && kena <= ky + 1, "\(kena) kepencet, \(ky + 1) dipencet"); print("terkumpul", kumpul)
        // jendela SIX: dibuka dan ditutup terus, nggak boleh numpuk di memori
        final class Lemah { weak var w: WKWebView?; init(_ w: WKWebView?) { self.w = w } }
        var sisa: [Lemah] = []
        for i in 0..<12 { let t = Task { await self.six.jendela.buka(URL(string: Six.asal + "/home")!, "khongguan=abc123", "1", "tes", kelihatan: false) }; try? await Task.sleep(nanoseconds: UInt64(i % 4) * 60_000_000 + 20_000_000); sisa.append(Lemah(six.jendela.web)); six.jendela.tutup(); _ = await t.value }
        cek("jendela SIX dibuang dari memori", await tunggu(8) { sisa.allSatisfy { $0.w == nil } }, "\(sisa.filter { $0.w != nil }.count) dari \(sisa.count) masih ada")
        six.keluar(); edunex.keluar()
        return beres
    }
    private func cekSemua(_ t: inout [Task<Void, Never>]) { cek(); t.append(Task { await self.six.cekHadir() }) }
    /// Unggah lebih lama dari batas waktu biasa: selama masih jalan, jangan diputus.
    func ujiPelan() async -> Bool {
        _ = await edu("/_mode/biasa"); _ = await tunggu(10) { !self.edunex.sibuk }; await edunex.masuk("aaa.bbb.ccc"); _ = await edu("/_gagal/pelan")
        let f = FileManager.default.temporaryDirectory.appendingPathComponent("pelan-\(getpid()).zip"); try? Data(repeating: 65, count: 30_000_000).write(to: f); defer { try? FileManager.default.removeItem(at: f) }
        let a = Date(); var p: [Int] = []; let (h, k) = await edunex.kumpulin(Kiriman(id: 2, teks: "x", berkas: f, lepas: [], tanda: "")) { p.append($0) }
        let d = Date().timeIntervalSince(a); print(h == "beres" && d > 65 ? "ok   " : "GAGAL", "unggah \(Int(d)) detik", h, k, Set(p).count, "kabar kemajuan"); print("selesai"); print("-"); print("-")
        return h == "beres" && d > 65
    }
    func ujiKumpul(_ out: String, _ kedua: Bool) async -> Bool {
        var beres = true
        func cek(_ nama: String, _ ok: Bool, _ lihat: String = "") { beres = beres && ok; print(ok ? "ok   " : "GAGAL", nama, lihat) }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("uji-kumpul-\(getpid())"); try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        func berkas(_ nama: String, _ n: Int = 5000) -> URL { let u = dir.appendingPathComponent(nama); try? Data(repeating: 65, count: n).write(to: u); return u }
        func formulir() async -> String { await js("return (document.querySelector('.form')?.innerText||'-').replace(/\\n+/g,' / ')") }
        func buka(_ id: Int) async { _ = await js("if(open>=0)A.back();document.querySelector(`[data-t=\"${T.findIndex(t=>t[9]===\(id))}\"]`).click();return 1") }
        func ubahan(_ u: URL) -> Double { ((try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)?.timeIntervalSince1970 ?? 0) * 1000 }
        func taruh(_ u: URL) async { web.catat([u]); let n = (try? Data(contentsOf: u).count) ?? 0
            _ = try? await web.callAsyncJavaScript("take(new File([new Uint8Array(n)],nama,{lastModified:m}));return 1", arguments: ["n": n, "nama": u.lastPathComponent, "m": ubahan(u)], in: nil, contentWorld: .page) }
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

        if kedua {
            _ = await js("window.errs=[];addEventListener('error',e=>errs.push(e.message));return 1")
            func siap() async { _ = await tunggu(10) { !self.edunex.sibuk && !self.edunex.ngirim }; edunex.berikutnya = .distantPast; await edunex.perbarui(); try? await Task.sleep(nanoseconds: 120_000_000) }
            var f = "", l = [[Any]](), j = [[String: Any]]()
            // ganti akun pas file-nya masih diunggah
            await buka(1); await taruh(berkas("Punya akun lama.pdf")); await tulis("Terlampir"); _ = await edu("/_gagal/lambat")
            _ = await js("document.querySelector('[data-a=ask]').click();document.querySelector('[data-a=yes]').click();return 1"); _ = await tunggu(3) { self.edunex.ngirim }
            for _ in 0..<60 { l += await masuk(); if l.contains(where: { $0[0] as? String == "PUT" }) { break }; try? await Task.sleep(nanoseconds: 50_000_000) }
            try? await Task.sleep(nanoseconds: 300_000_000); edunex.keluar(); await edunex.masuk("xxx.yyy.zzz"); _ = await tunggu(20) { !self.edunex.ngirim }
            l = await masuk(); j = await jawab(1); cek("ganti akun di tengah: file akun lama nggak kekirim ke akun baru", j.isEmpty && !l.contains { ($0[1] as! String).contains("answers") }, jejak(l))
            _ = await edu("/_gagal/"); edunex.keluar(); await edunex.masuk("aaa.bbb.ccc"); await siap()
            // tautan file yang ditandatangani ulang tiap dibaca
            await buka(1); await taruh(berkas("Laporan.pdf")); await tulis("Terlampir"); _ = await edu("/_gagal/tandatangan"); await kirim(); f = await formulir(); var t = await terkumpul(1); cek("tautan file berubah tiap dibaca: tetap dikenali", t && f.contains("Terkumpul"), f); _ = await edu("/_gagal/")
            // ternyata udah terkumpul dari tempat lain, pakai file lain
            await siap(); await buka(2); await taruh(berkas("Versi baru.pdf")); await tulis("Terlampir"); _ = await edu("/_serah/2"); _ = await masuk(); await kirim(); f = await formulir(); l = await masuk()
            cek("udah terkumpul pakai file lain: dibilang file ini nggak dikirim", f.contains("tidak ikut dikirim") && l.isEmpty, f); await gambar("kumpul-keduluan", out); await pas("keduluan")
            // server mati persis setelah drafnya kesimpen, terus dicoba lagi
            await buka(5); await taruh(berkas("Telat.zip")); await tulis("Maaf telat"); _ = await edu("/_gagal/hilang2"); await kirim(); _ = await edu("/_gagal/"); _ = await edu("/_mode/biasa"); await siap()
            await kirim(); f = await formulir(); j = await jawab(5); cek("dicoba lagi setelah putus: file-nya nggak dobel", ya(j.first?["is_sent"]) == true && (j.first?["files"] as? [Any])?.count == 1, "\((j.first?["files"] as? [Any])?.count ?? -1) file, \(f)")
            // bentuk data yang nggak dikenal: jangan ditimpa
            _ = await edu("/_aneh/6"); await buka(6); await taruh(berkas("Bab.pdf")); await tulis("Isi"); _ = await masuk(); await kirim(); f = await formulir(); l = await masuk(); cek("daftar file di draf nggak kebaca: berhenti, nggak nimpa", !l.contains { ($0[1] as! String).contains("answers") } && f.contains("Belum ada yang dikumpulkan"), jejak(l) + " " + f)
            // draf bergambar
            _ = await edu("/_gambar/7"); await siap(); await buka(7); let kunci = await js("return $('txt').readOnly+' '+document.querySelector('.form').innerText.includes('web Edunex')"); cek("draf bergambar: teksnya nggak bisa keubah dari widget", kunci == "true true", kunci); await gambar("kumpul-bergambar", out)
            _ = await edu("/_gagal/sesudah"); await kirim(); f = await formulir(); j = await jawab(7); cek("draf bergambar dikumpulin utuh", ya(j[0]["is_sent"]) == true && (j[0]["answer"] as? String ?? "").contains("<img"), "\(j[0]["answer"] ?? "-")")
            _ = await js("A.back();return 1"); let d7 = await js("return T.find(t=>t[9]===7)?.[4]"); cek("udah terkumpul tapi daftarnya gagal diperbarui: tetap ditandain terkumpul", d7 == "ok", d7); _ = await edu("/_gagal/"); _ = await edu("/_mode/biasa"); await siap()
            // file-nya ilang pas dikumpulin
            await buka(9); await taruh(berkas("Kuis.pdf")); await tulis("Terlampir"); _ = await edu("/_gagal/kosongin"); await kirim(); f = await formulir(); cek("terkumpul tapi file-nya nggak ada: dikasih tahu", f.contains("file tidak terlihat"), f); _ = await edu("/_gagal/")
            // file
            await buka(4); _ = await js("const d=new DataTransfer();d.items.add(new File(['a'],'a.pdf'));d.items.add(new File(['b'],'b.pdf'));document.querySelector('.drop').dispatchEvent(new DragEvent('drop',{dataTransfer:d,bubbles:true,cancelable:true}));return 1"); f = await formulir(); cek("dua file sekaligus: dikasih tahu", f.contains("satu file"), f)
            let u = berkas("Diedit.pdf"); await taruh(u); await tulis("x"); try? FileManager.default.setAttributes([.modificationDate: Date() + 60], ofItemAtPath: u.path); _ = await masuk(); await kirim(); f = await formulir(); l = await masuk(); cek("file-nya diedit setelah dipilih: diminta pilih lagi", f.contains("berubah") && l.isEmpty, jejak(l) + " " + f)
            // halaman keburu dimuat ulang pas tugas lain lagi dikirim
            await taruh(berkas("Empat.pdf")); _ = await edu("/_gagal/kirim"); await kirim(); await taruh(berkas("Empat.pdf", 7000)); f = await formulir(); cek("naruh file bernama sama: yang lama dilepas, dan kelihatan", f.contains("Tidak ikut dikumpulkan"), f); await gambar("kumpul-ganti", out)
            _ = await edu("/_gagal/lambat"); _ = await js("window.HK=[];const h=hasilKumpul;window.hasilKumpul=x=>{HK.push(x);h(x)};document.querySelector('[data-a=ask]').click();document.querySelector('[data-a=yes]').click();return 1"); _ = await tunggu(3) { self.edunex.ngirim }
            await kumpulin(["id": 6, "lepas": [Int](), "tanda": "", "teks": "x"]); let hk = await js("return HK.filter(x=>x.id===6).map(x=>x.hasil).join()"); cek("tugas lain pas masih ngirim: ditolak dengan kabar", hk == "gagal", hk); _ = await tunggu(20) { !self.edunex.ngirim }; await siap()
            t = await terkumpul(4); j = await jawab(4); cek("yang lagi dikirim tetap beres, isinya cuma file yang baru", t && (j[0]["files"] as? [Any])?.count == 1, "\((j[0]["files"] as? [Any])?.count ?? -1) file")
            _ = await js("if(open>=0)A.back();return 1"); await buka(6); let tt = await js("U={...U,tugas:[]};A.back();$('pick').onchange({target:{files:[new File([1],'a.pdf')]}});return F.file?'kebawa':'aman'"); cek("milih file setelah formulirnya ketutup: diabaikan", tt == "aman", tt); let er = await js("return errs.join('; ')"); cek("nggak ada galat di halaman", er == "", er)
            return beres
        }

        // yang nggak boleh ada tombolnya
        for (id, n, harap) in [(3, "kelompok", "tugas kelompok"), (8, "belum dibuka", "Belum dapat dikumpulkan"), (11, "ditutup", "sudah ditutup"), (10, "sudah terkumpul", "sudah terkumpul")] {
            await buka(id); let f = await formulir(); let t = await js("return document.querySelectorAll('[data-a=ask],.drop').length"); cek("tanpa formulir: " + n, f.contains(harap) && t == "0", f) }

        // jalan mulus
        await buka(1); await gambar("kumpul-kosong", out); await pas("kosong")
        _ = await js("document.querySelector('[data-a=ask]').click();return 1"); let k1 = await formulir(); cek("tanpa file ditolak", k1.contains("Pilih file tugas terlebih dahulu"))
        let lap = berkas("Laporan módul 2.pdf", 3_000_000); await taruh(lap)
        _ = await js("document.querySelector('[data-a=ask]').click();return 1"); let k2 = await formulir(); cek("tanpa teks ditolak", k2.contains("Isi teks jawaban terlebih dahulu"))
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
        var f = await formulir(); cek("di layar: terkumpul", f.contains("Terkumpul. Sudah diperiksa ulang"), f); await gambar("kumpul-beres", out)
        let ps = await js("return PS.join(' ')"); cek("kemajuannya kelihatan", ps.contains("100") && ps.hasSuffix("-1"), String(ps.suffix(40)))

        // gagal di tiap langkah, tugas yang sama
        await buka(2); await taruh(berkas("Tugas 3.pdf")); await tulis("Terlampir")
        for (g, harap) in [("sas", "tidak merespons"), ("asing", "Kumpulkan melalui webnya"), ("unggah", "gagal diunggah"), ("draf", "Edunex menolak")] {
            _ = await edu("/_gagal/" + g); await kirim(); f = await formulir(); l = await masuk(); let ada = await jawab(2)
            cek("gagal " + g, f.contains(harap) && f.contains("Tugas 3.pdf") && f.lowercased().contains("belum ada yang dikumpulkan") && ada.isEmpty && !l.contains { ($0[1] as! String).contains("jahat") }, f) ; if g == "unggah" { await gambar("kumpul-gagal", out); await pas("gagal") } }
        _ = await edu("/_gagal/kirim"); await kirim(); f = await formulir(); var t = await terkumpul(2)
        cek("gagal pas ngumpulin: dibilang masih draf", f.contains("tersimpan sebagai draf") && f.contains("Dari draf kamu di Edunex") && !t, f); await gambar("kumpul-draf", out); await pas("draf"); _ = await masuk()
        _ = await edu("/_gagal/kirimputus"); await kirim(); l = await masuk(); t = await terkumpul(2); j = await jawab(2); f = await formulir()
        cek("jawaban server hilang, tapi pas dicek ulang masuk", t && f.contains("Terkumpul") && j.count == 1 && (j[0]["files"] as? [Any])?.count == 1, f); cek("file nggak dikirim dua kali", jejak(l) == "PATCH /course/task/answers/#, DELETE /blob-storage//task/2/export", jejak(l))
        _ = await edu("/_gagal/drafputus"); await buka(5); await taruh(berkas("Telat.zip")); await tulis("Maaf telat"); _ = await js("document.querySelector('[data-a=ask]').click();return 1"); f = await formulir(); cek("telat: dikasih tahu", f.contains("tercatat terlambat"))
        _ = await js("document.querySelector('[data-a=no]').click();return 1"); await kirim(); j = await jawab(5); cek("jawaban draf hilang: nggak jadi dobel", j.count == 1 && ya(j[0]["is_sent"]) == true, "\(j.count)")

        // draf dari website
        _ = await edu("/_gagal/"); await buka(7); f = await formulir(); let isi = await js("return $('txt').value"); cek("draf dari website kebaca", f.contains("lama.pdf") && isi == "Draf lama", f); await gambar("kumpul-draf-web", out)
        _ = await edu("/_ubah/7"); await kirim(); f = await formulir(); t = await terkumpul(7); cek("draf berubah di tempat lain: berhenti", f.contains("baru saja berubah") && !t, f)
        let isi2 = await js("return $('txt').value"); cek("isian ngikut draf yang baru", isi2 == "Diubah di web"); _ = await masuk()
        await kirim(); l = await masuk(); j = await jawab(7); cek("draf utuh langsung dikumpulin", ya(j[0]["is_sent"]) == true && j[0]["answer"] as? String == "<p>Diubah di web</p>" && jejak(l).hasPrefix("PATCH /course/task/answers/77, DELETE"), jejak(l))

        // dikembaliin dosen; server bohong; server nolak
        await buka(6); await taruh(berkas("Revisi.docx")); await tulis("Udah direvisi")
        _ = await edu("/_gagal/bohong"); await kirim(); f = await formulir(); t = await terkumpul(6); cek("server bilang oke padahal nggak: nggak ngaku terkumpul", f.contains("belum terkumpul") && !t, f)
        _ = await js("document.querySelector('[data-a=lepas]').click();return 1"); f = await formulir(); cek("file draf bisa dilepas", f.contains("Tidak ikut dikumpulkan"))
        _ = await edu("/_gagal/tolak"); await taruh(berkas("Revisi 2.docx")); await kirim(); f = await formulir(); j = await jawab(6)
        cek("ditolak: draf isinya file baru aja", f.contains("kode 422") && (j[0]["files"] as? [[String: Any]])?.compactMap { $0["name"] as? String } == ["Revisi 2.docx"], f)
        _ = await edu("/_gagal/"); await kirim(); t = await terkumpul(6); cek("dicoba lagi: masuk", t)

        // tanpa file, dan file yang bermasalah
        await buka(9); await tulis("Jawaban di sini"); await kirim(); t = await terkumpul(9); cek("tugas tanpa wajib file", t)
        await buka(4); await tulis("x"); await taruh(berkas("jahat.exe")); f = await formulir(); cek("jenis file ditolak", f.contains("tidak menerima jenis file")); await taruh(berkas("kosong.pdf", 0)); f = await formulir(); cek("file kosong ditolak", f.contains("kosong"))
        let h = berkas("hilang.pdf"); await taruh(h); try? FileManager.default.removeItem(at: h); _ = await masuk(); await kirim(); f = await formulir(); l = await masuk(); cek("file keburu dihapus", f.contains("tidak dapat dibaca") && l.isEmpty, f)
        await taruh(berkas("ada.pdf")); _ = await edu("/_gagal/hilang"); await kirim(); f = await formulir(); cek("server mati pas dicek ulang: bilang nggak tahu", f.contains("Pastikan di Edunex"), f); await gambar("kumpul-ragu", out); await pas("ragu")
        _ = await edu("/_gagal/"); _ = await edu("/_mode/biasa"); edunex.berikutnya = .distantPast; await edunex.perbarui(); try? await Task.sleep(nanoseconds: 100_000_000); f = await formulir(); cek("server hidup lagi: ketahuan udah masuk", f.contains("sudah terkumpul"), f)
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
        if bagian == "3" {
        func pasang(_ jam: String) async { _ = await server("/_jam/" + jam); await six.perbarui() }
        await tombol("buka"); await ya(); cek("tulisan yang sama di tempat lain nggak kepencet", s(keadaan() == "beres", (await tekan()) == "1"), await js(hd))
        // dipencet pas widget lagi ngecek
        await tombol("buka"); _ = await server("/_lambat/1"); let ngecek = Task { await baca() }; _ = await tunggu(2) { self.six.ngurusHadir }; await pencet("tanya"); await pencet("ya"); await ngecek.value
        _ = await tunggu(25) { keadaan() == "beres" }; cek("dipencet pas lagi ngecek: tetap dijalanin", s(keadaan() == "beres", (await tekan()) == "1"), await js(hd)); _ = await server("/_lambat/0")
        // hitungan pertemuan lain nambah duluan
        await tombol("telat"); _ = await server("/_hitung"); await ya(); cek("hitungan nambah sebelum dipencet: nggak dianggap berhasil", keadaan() == "ragu", await js(hd))
        // kelasnya udah lewat
        await pasang("lewat"); await pencet("six"); _ = await tunggu(15) { self.six.jendela.jendela?.isVisible == true }; _ = await tunggu(1.5) { false }; _ = await server("/_hitung"); six.jendela.tutup(); cek("dicek lagi setelah jendela SIX ditutup, walau kelasnya udah lewat", await tunggu(15) { keadaan() == "beres" }, await js(hd))
        await pasang("jalan"); await tombol("buka"); await pasang("lewat"); await six.cekHadir(); cek("kelas udah lewat: tombolnya ilang", await js(hd) == "-", await js(hd)); await pasang("jalan")
        // cuma dibuka dan dilihat
        await tombol("buka"); cek("jendela SIX bisa dibuka", await six.bukaKelas(id)); _ = await tunggu(1.5) { false }; six.jendela.tutup(); _ = await tunggu(3) { self.six.ngurusHadir }; _ = await tunggu(20) { !self.six.ngurusHadir }; cek("cuma dilihat: tombolnya masih ada", keadaan() == "buka", keadaan())
        // SIX nanya, jawabannya lama
        six.jendela.tanya = { _, _ in   // dialog beneran, cuma jendelanya di luar layar
            let j = NSWindow(contentRect: NSRect(x: -9000, y: -9000, width: 50, height: 50), styleMask: [.titled], backing: .buffered, defer: false); j.isReleasedWhenClosed = false
            RunLoop.current.add(Timer(timeInterval: 17, repeats: false) { _ in MainActor.assumeIsolated { NSApp.stopModal() } }, forMode: .modalPanel); NSApp.runModal(for: j); j.close(); return true }; await tombol("tanya"); await ya(); cek("SIX nanya, lu jawabnya lama: tetap jalan", s(keadaan() == "beres", (await tekan()) == "1"), await js(hd)); six.jendela.tanya = { _, _ in true }
        // SIX minta jeda
        await tombol("buka"); _ = await server("/_mode/429"); await baca(); let n = await server("/_log").count; await ya(); cek("SIX minta jeda: nggak ditembus tombolnya", s((await server("/_log")).count == n, (await js(hd)).contains("jeda")), await js(hd)); _ = await server("/_mode/biasa"); six.berikutnya = .distantPast; await six.perbarui()
        } else if bagian == "4" {
        // keluar persis pas lagi nandain
        for t in [0.2, 0.8, 1.6, 2.6] { if six.akun == nil { await six.masuk("khongguan=abc123"); _ = await tunggu(15) { !self.six.sibuk } }
            await tombol("buka"); _ = await server("/_lambat/0.4"); await pencet("tanya"); await pencet("ya"); _ = await tunggu(3) { self.six.ngurusHadir }; try? await Task.sleep(nanoseconds: UInt64(t * 1e9)); six.keluar(); _ = await tunggu(40) { !self.six.ngurusHadir }; _ = await server("/_lambat/0")
            cek("keluar \(t) detik setelah mencet: nggak mati, catatannya bersih", six.hadir.isEmpty && six.akun == nil && simpan.data(forKey: "hadir").map { String(decoding: $0, as: UTF8.self) } ?? "{}" == "{}") }
        await six.masuk("khongguan=abc123"); await tombol("tutup")
        } else if bagian == "1" {
        await tombol("tutup"); cek("tombol belum dibuka: nggak ada apa-apa", await js(hd) == "-", keadaan())
        await tombol("mati"); cek("tombol dimatiin SIX: nggak ditampilin", await js(hd) == "-", keadaan())
        await tombol("buka"); cek("tombol nyala: muncul", await js(hd).contains("Tandai hadir"), keadaan())
        for t in ["light", "dark"] { _ = await js("document.documentElement.dataset.theme='\(t)';paint();return 1"); await gambar("hadir-buka-\(t)", out) }
        await baca(); await baca(); cek("nggak pernah mencet sendiri", await tekan() == "0")
        await pencet("tanya"); cek("ditanya dulu", await js(hd).contains("memang hadir di kelas")); await gambar("hadir-tanya", out)
        await pencet("batal"); cek("batal: nggak ada yang dikirim", s(await tekan() == "0", keadaan() == "buka"))
        await pencet("tanya"); await pencet("ya"); cek("lagi nandain", await js(hd).contains("Menandai kehadiran"))
        await six.tandai(id); await six.tandai(id)   // dipencet lagi pas masih jalan
        _ = await tunggu(60) { !self.six.ngurusHadir }
        cek("kecatet", s(keadaan() == "beres", (await js(hd)).contains("Sudah tercatat di SIX")), await js(hd)); cek("kekirim sekali doang", await tekan() == "1", await tekan()); await gambar("hadir-beres", out)
        cek("dibuka ulang tetap kecatet", Six().hadir[id]?.keadaan == "beres"); await six.tandai(id); cek("yang udah hadir nggak bisa dipencet lagi", await tekan() == "1")
        cek("jendelanya ditutup, kuncinya kebuang", six.jendela.web == nil)
        await tombol("telat"); await ya()
        cek("hitungan belum nambah: nggak ngaku berhasil", s(keadaan() == "ragu", (await js(hd)).contains("belum bertambah")), await js(hd)); await gambar("hadir-ragu", out)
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
    /// Buka menu klik kanan, terus pencet yang judulnya persis segini.
    func menu(_ judul: String, tekan: Bool = true) -> Bool {
        let m = NSMenu(); m.autoenablesItems = false
        web.willOpenMenu(m, with: NSEvent.mouseEvent(with: .rightMouseDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
        guard let i = m.items.firstIndex(where: { tekan ? $0.title == judul : $0.title.hasPrefix(judul) }) else { return false }
        if tekan { m.performActionForItem(at: i) }; return true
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

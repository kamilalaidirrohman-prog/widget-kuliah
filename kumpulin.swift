import Foundation

// Ngumpulin tugas ke Edunex. Satu-satunya yang ngirim ke Edunex, dan cuma jalan setelah lu mencet "Ya, kumpulin".
// Urutannya niru website Edunex (dicatat proyek Edunex Plus, MIT): baca dulu, unggah file, simpan draf, kumpulin, terus baca ulang.
// Jawaban server nggak dipercaya gitu aja: "terkumpul" cuma kalau pas dibaca ulang emang udah terkumpul.

struct Kiriman {
    var id: Int, teks: String?          // nil: teks draf di Edunex nggak lu ubah
    var berkas: URL?, lepas: [Int]      // lepas: file draf lama (urutan ke-) yang nggak dibawa
    var tanda: String                   // draf yang lu lihat pas ngisi; beda = udah diubah di tempat lain
}
/// hasil: gagal (nggak ada yang kesimpen), draf (kesimpen, belum terkumpul), ragu (nggak ketahuan), atau cek (udah terkumpul, tapi ada yang perlu dilihat).
struct Batal: Error { var hasil = "gagal"; var pesan: String }

extension Edunex {
    nonisolated static let jenis = ["pdf": "application/pdf", "doc": "application/msword", "docx": "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        "xls": "application/vnd.ms-excel", "xlsx": "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", "ppt": "application/vnd.ms-powerpoint",
        "pptx": "application/vnd.openxmlformats-officedocument.presentationml.presentation", "zip": "application/zip", "rar": "application/vnd.rar", "jpg": "image/jpeg", "jpeg": "image/jpeg", "png": "image/png"]

    /// (hasil, pesan). hasil: beres, gagal, draf, ragu, cek. Dipanggil lagi setelah gagal aman: selalu mulai dari baca keadaan di Edunex.
    func kumpulin(_ k: Kiriman, _ maju: @escaping @MainActor (Int) -> Void) async -> (String, String) {
        guard !ngirim, let token = akun?.cookie, let t = daftar.tugas.first(where: { $0.id == k.id }) else { return ("gagal", "Belum ada yang dikirim. Login ke Edunex, lalu coba lagi.") }
        lagi = (k.id, token); defer { lagi = nil }
        let bangun = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Ngumpulin tugas"); defer { ProcessInfo.processInfo.endActivity(bangun) }   // Mac jangan tidur di tengah unggah
        while sibuk { try? await Task.sleep(nanoseconds: 100_000_000) }
        var draf = false
        do { try await jalanin(k, t, maju, &draf); return ("beres", "") }
        catch let b as Batal { return (b.hasil, b.pesan) }
        catch {
            let sebab: String
            switch error as? Galat {
            case .habis: sebab = "Sesi Edunex kamu berakhir. Silakan login lagi."
            case .jeda: sebab = "Edunex meminta jeda. Coba lagi nanti."
            case .berubah(let x): NSLog("Widget Kuliah: Edunex berubah, %@", x); sebab = "Edunex berubah sehingga widget tidak dapat melanjutkan. Kumpulkan melalui webnya."
            default: sebab = "Edunex tidak merespons. Coba lagi."
            }
            return (draf ? "draf" : "gagal", (draf ? "File tersimpan sebagai draf di Edunex, tetapi belum dikumpulkan. " : "Belum ada yang dikumpulkan. ") + sebab)
        }
    }

    private func jalanin(_ k: Kiriman, _ t: Tugas, _ maju: @escaping @MainActor (Int) -> Void, _ draf: inout Bool) async throws {
        // 1. keadaan terbaru, bukan yang di layar
        var (a, j) = try await mentah(t)
        if let j, ya(j["is_sent"]) == true {   // udah terkumpul: percobaan sebelumnya ternyata masuk, atau lu ngumpulin dari tempat lain
            beres(t.id, j)
            let nama = try Edunex.berkas(j).compactMap { ($0["name"] as? String)?.precomposedStringWithCanonicalMapping }
            let sama = k.berkas.map { nama.contains($0.lastPathComponent.precomposedStringWithCanonicalMapping) } ?? (k.teks == nil || k.teks.map(Edunex.html) == j["answer"] as? String)
            if sama { return }
            throw Batal(hasil: "cek", pesan: "Tugas ini ternyata sudah terkumpul sebelumnya, jadi isian terbaru tidak ikut dikirim. Periksa yang terkumpul di Edunex.")
        }
        let buka = a["open_status"] as? String
        if [a["type"], a["tasks_type"]].contains(where: { !(($0 as? String) ?? "").isEmpty && ($0 as? String)?.uppercased() != "PERSONAL" }) { throw Batal(pesan: "Ini tugas kelompok. Kumpulkan melalui web Edunex.") }
        if buka == "overdue" { throw Batal(pesan: "Tugas ini sudah ditutup, jadi tidak ada yang dikirim.") }
        if ["close", "closed"].contains(buka) { throw Batal(pesan: "Tugas ini belum dibuka oleh dosen, jadi tidak ada yang dikirim.") }
        guard Edunex.tanda(j) == k.tanda else { throw Batal(pesan: "Draf tugas ini baru saja berubah di Edunex. Periksa kembali isinya, lalu kumpulkan ulang.") }
        let lama = try Edunex.berkas(j)
        var bawa = lama.enumerated().filter { !k.lepas.contains($0.offset) }.map(\.element)
        let teks = k.teks.map(Edunex.html) ?? j?["answer"] as? String ?? ""
        guard !teks.isEmpty else { throw Batal(pesan: "Isi teks jawaban terlebih dahulu. Edunex mewajibkannya.") }
        guard k.berkas != nil || !bawa.isEmpty || ya(a["file_required"]) == false else { throw Batal(pesan: "Pilih file tugas terlebih dahulu.") }

        // 2. file
        if let f = k.berkas { bawa.append(["file": try await unggah(f, a, t, maju), "name": f.lastPathComponent.precomposedStringWithCanonicalMapping]) }

        // 3. draf, kalau yang di Edunex belum persis sama
        if j == nil || k.teks != nil || k.berkas != nil || !k.lepas.isEmpty {
            let isi: [String: Any] = ["data": ["attributes": ["task_id": t.id, "files": bawa, "answer": teks, "is_sent": 0] as [String: Any]]]
            let (_, lagi) = try await mentah(t)   // unggahnya bisa lama: pastiin nggak ada yang berubah selama itu
            guard Edunex.tanda(lagi) == k.tanda, ya(lagi?["is_sent"]) != true else { throw Batal(pesan: "Tugas ini baru saja berubah di Edunex. Periksa kembali, lalu kumpulkan ulang.") }
            let kode = try await tulis(j == nil ? "POST" : "PATCH", "/course/task/answers" + (j == nil ? "" : "/\(angka(j!["id"]) ?? 0)"), isi)
            if (400..<500).contains(kode) { throw Batal(pesan: "Edunex menolak jawaban ini (kode \(kode)). Belum ada yang dikumpulkan.") }
            if (200..<300).contains(kode) { draf = true }
            (a, j) = try await mentah(t)
            guard j != nil, try Edunex.alamat(Edunex.berkas(j)) == Edunex.alamat(bawa) else { throw Batal(pesan: "Draf tidak tersimpan di Edunex. Belum ada yang dikumpulkan, coba lagi.") }
        }
        draf = true

        // 4. kumpulin, sekali. Jawabannya nggak nyampe atau aneh: baca ulang yang mutusin
        guard let id = angka(j?["id"]) else { throw Galat.berubah("id jawaban") }
        maju(-1)
        let kode = try await tulis("PATCH", "/course/task/answers/\(id)", ["data": ["attributes": ["is_sent": 1]]])
        let ulang: [String: Any]?
        do { ulang = try await mentah(t).1 } catch { throw Batal(hasil: "ragu", pesan: "Sudah dikirim, tetapi Edunex tidak merespons saat diperiksa ulang. Pastikan di Edunex sebelum mengumpulkan lagi.") }
        guard ya(ulang?["is_sent"]) == true else { throw Batal(hasil: "draf", pesan: "File tersimpan sebagai draf di Edunex, tetapi belum terkumpul\(kode < 400 ? "" : " (kode \(kode))"). Coba lagi atau kumpulkan melalui webnya.") }
        if let ulang { beres(t.id, ulang) }
        guard try Edunex.alamat(Edunex.berkas(ulang)) == Edunex.alamat(bawa) else { throw Batal(hasil: "cek", pesan: "Tugas sudah terkumpul, tetapi file tidak terlihat di Edunex. Periksa langsung di Edunex sekarang.") }
        _ = try? await tulis("DELETE", "/blob-storage//task/\(t.id)/export", nil)   // website Edunex juga gini: zip "download semua jawaban" punya dosen dibikin ulang
    }

    /// Udah pasti terkumpul: ditandain sekarang, nggak nunggu daftarnya berhasil diperbarui.
    private func beres(_ id: Int, _ j: [String: Any]) {
        var d = daftar
        guard let i = d.tugas.firstIndex(where: { $0.id == id }) else { return }
        d.tugas[i].terkumpul = true; d.tugas[i].balik = false; d.tugas[i].dikumpul = Date().ms
        d.tugas[i].berkas = (try? Edunex.berkas(j))?.map { $0["name"] as? String ?? $0["file_name"] as? String ?? "File" }
        simpan(d); kabar()
    }
    /// Daftar file di satu jawaban. Bentuk yang nggak dikenal = berhenti, jangan dianggap kosong terus ketimpa.
    nonisolated static func berkas(_ j: [String: Any]?) throws -> [[String: Any]] {
        guard let f = j?["files"], !(f is NSNull) else { return [] }
        guard let x = f as? [[String: Any]], x.allSatisfy({ $0["file"] is String }) else { throw Galat.berubah("file jawaban") }
        return x
    }
    /// Alamat file tanpa tanda tangannya: buntut setelah "?" bisa beda tiap dibaca, file-nya tetap sama.
    nonisolated static func alamat(_ f: [[String: Any]]) -> [String] { f.map { let u = ($0["file"] as? String ?? "").prefix { $0 != "?" }; return u.removingPercentEncoding ?? String(u) }.sorted() }

    /// Satu tugas apa adanya dari Edunex, plus jawabannya: yang udah terkumpul, atau draf terakhir.
    private func mentah(_ t: Tugas) async throws -> ([String: Any], [String: Any]?) {
        guard let o = try await ambil("/course/tasks", ["filter[course_id][is]": "\(t.kursus)", "page[limit]": "0"]) as? [String: Any], let d = o["data"] as? [[String: Any]] else { throw Galat.berubah("tugas \(t.kursus)") }
        guard let a = d.first(where: { angka($0["id"]) == t.id })?["attributes"] as? [String: Any], let j = a["answers"] as? [[String: Any]] else { throw Batal(pesan: "Tugas ini sudah tidak ada di Edunex, jadi tidak ada yang dikirim.") }
        return (a, Edunex.jawaban(j))
    }

    private func unggah(_ f: URL, _ a: [String: Any], _ t: Tugas, _ maju: @escaping @MainActor (Int) -> Void) async throws -> String {
        guard let jenis = Edunex.jenis[f.pathExtension.lowercased()] else { throw Batal(pesan: "Edunex tidak menerima jenis file ini.") }
        guard let v = try? f.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]), v.isRegularFile == true, let ukuran = v.fileSize, ukuran > 0, FileManager.default.isReadableFile(atPath: f.path) else { throw Batal(pesan: "File tidak dapat dibaca. Mungkin sudah dipindahkan atau dihapus. Pilih lagi.") }
        guard ukuran <= 100_000_000 else { throw Batal(pesan: "Ukuran file lebih dari 100 MB.") }
        guard let aku = angka((try await ambil("/login/me") as? [String: Any])?["id"]) else { throw Galat.berubah("/login/me") }
        var tempat = ["\(Calendar(identifier: .gregorian).component(.year, from: Date()))", "\(t.kursus)-\(a["course_name"] as? String ?? t.matkul)"]
        if a["taskable_type"] as? String == "modules", let m = angka(a["taskable_id"]) {
            let n = (((try await ambil("/course/modules/\(m)", ["include": ""]) as? [String: Any])?["data"] as? [String: Any])?["attributes"] as? [String: Any])?["name"] as? String
            guard let n else { throw Galat.berubah("modul") }
            tempat.append("\(m)-\(n)")
        }
        tempat += ["task", "\(aku)", "\(Int(Date().timeIntervalSince1970 * 1000))_\(f.deletingPathExtension().lastPathComponent)"]
        // "/" di nama matkul atau modul jangan jadi folder baru
        let nama = tempat.map { $0.precomposedStringWithCanonicalMapping.replacingOccurrences(of: "[\\s/\\\\?#%]+", with: "-", options: .regularExpression) }.joined(separator: "/")
        let minta = try JSONSerialization.data(withJSONObject: ["files": [["fileName": nama, "contentType": jenis, "sizeInBytes": ukuran] as [String: Any]]])
        let (d, h) = try await sambungan.kirim("POST", URL(string: Edunex.api + "/blob-storage/sas")!, try kepala(isi: true), minta)
        try periksa(h, "/blob-storage/sas")
        guard let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any], let x = (o["files"] as? [String: Any])?[nama] as? [String: Any],
              let ke = (x["uploadUrl"] as? String).flatMap(URL.init), let dari = x["readUrl"] as? String, let u = URL(string: dari), Edunex.gudang(ke), Edunex.gudang(u) else { throw Galat.berubah("alamat unggah") }
        maju(0)
        // Kunci sesi lu nggak ikut ke sini: alamat unggahnya udah bawa izinnya sendiri.
        let (_, r) = try await sambungan.kirim("PUT", ke, ["x-ms-blob-type": "BlockBlob", "Content-Type": jenis, "Content-Disposition": "inline"], nil, berkas: f, maju)
        guard (200..<300).contains(r.statusCode) else { throw Batal(pesan: "File gagal diunggah (kode \(r.statusCode)). Belum ada yang dikumpulkan, coba lagi.") }
        return dari
    }

    /// Kode jawabannya, 0 kalau nggak ada jawaban. Yang manggil selalu baca ulang.
    private func tulis(_ cara: String, _ jalur: String, _ isi: [String: Any]?) async throws -> Int {
        let b = try isi.map { try JSONSerialization.data(withJSONObject: $0) }, h1 = try kepala(isi: b != nil)
        guard let (_, h) = try? await sambungan.kirim(cara, URL(string: Edunex.api + jalur)!, h1, b) else { return 0 }
        if h.statusCode == 401 { throw Galat.habis }
        return h.statusCode
    }
    private func kepala(isi: Bool) throws -> [String: String] {
        guard let token = akun?.cookie, token == lagi?.token else { throw Galat.habis }   // ganti akun di tengah: berhenti
        return ["Authorization": "Bearer " + token, "Accept": "application/json"].merging(isi ? ["Content-Type": "application/json"] : [:]) { a, _ in a }
    }

    nonisolated static func gudang(_ u: URL) -> Bool {
        if let uji, u.absoluteString.hasPrefix(uji + "/") { return true }
        return u.scheme == "https" && u.host?.hasSuffix(".blob.core.windows.net") == true
    }
    nonisolated static func jawaban(_ j: [[String: Any]]) -> [String: Any]? {
        j.first { ya($0["is_sent"]) == true } ?? j.max { ($0["updated_at"] as? String ?? "") < ($1["updated_at"] as? String ?? "") }
    }
    nonisolated static func tanda(_ j: [String: Any]?) -> String { j.map { "\(angka($0["id"]) ?? 0) \($0["updated_at"] as? String ?? "")" } ?? "" }
    /// Teks biasa jadi HTML yang sama kayak ketikan di website: satu <p> tiap paragraf.
    nonisolated static func html(_ t: String) -> String {
        let aman = t.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\r\n", with: "\n")
        return aman.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.map { "<p>" + $0.replacingOccurrences(of: "\n", with: "<br>") + "</p>" }.joined()
    }
}

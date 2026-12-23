// Baca halaman SIX. Dijalanin terpisah dari halaman widget, lewat DOMParser: skrip dan gambar
// di halaman SIX nggak ikut jalan. Susunan halamannya dipelajari dari proyek Edunex Plus (MIT).
// Masukan: apa ('home' | 'status' | 'jadwal' | 'hadir'), html, a (NIM atau bulan "202612").
// Kalau ada yang nggak cocok: {galat, detail}. Nggak pernah nebak.
const bersih = s => (s || '').replace(/\s+/g, ' ').trim();
const berubah = detail => ({ galat: 'berubah', detail: apa + ': ' + detail });
const d = new DOMParser().parseFromString(html, 'text/html');
const tautan = [...d.querySelectorAll('a[href]')].map(x => bersih(x.getAttribute('href')));
const JAM = /(\d{1,2}):(\d{2})\s*-\s*(\d{1,2}):(\d{2})/;

if (apa === 'home') {
  const merek = /[?&]context=mahasiswa:(\d+)/.exec(d.querySelector('a.navbar-brand')?.getAttribute('href') || '')?.[1];
  const nim = merek || tautan.map(h => /(?:\/app\/|[?&]context=)mahasiswa:(\d+)/.exec(h)?.[1]).find(Boolean);
  if (nim) return { nim };
  return tautan.some(h => /(?:\/app\/|[?&]context=)dosen:/.test(h)) ? { galat: 'bukanMahasiswa' } : berubah('nggak ada tautan mahasiswa');
}

// Isi jendela satu kelas. Tombolnya dikenalin dari tulisannya, dan yang dimatiin SIX nggak dihitung.
if (apa === 'hadir') {
  const ada = [...d.querySelectorAll('button,a,input[type=submit],input[type=button]')].some(x =>
    /^(tandai hadir|mark (as )?(present|attendance))$/i.test(bersih(x.tagName === 'INPUT' ? x.getAttribute('value') : x.textContent)) && !x.matches('[disabled],.disabled,[aria-disabled=true]'));
  return { hadir: ada ? 'buka' : 'tutup' };
}

if (apa === 'status') {
  if (!tautan.some(h => h.startsWith('/app/mahasiswa:' + a))) return berubah('bukan halaman mahasiswa ini');
  const pola = [/\/kelas\/jadwal\/mahasiswa\/(\d+)/, /\/transkrip\/(?:historis|kurikulum)\/(\d+)/, /[?&]mahasiswa_id=(\d+)/];
  const id = [...new Set(tautan.flatMap(h => pola.map(p => p.exec(h)?.[1]).filter(Boolean)))];
  if (id.length !== 1) return berubah('id mahasiswa ada ' + id.length);
  // "Hadir 4 dari 6 pertemuan" per kode kuliah. Yang nggak kebaca dilewatin.
  const hitung = {};
  for (const r of d.querySelectorAll('tr')) {
    const kode = [...r.children].map(c => bersih(c.textContent)).find(t => /^[A-Z]{2}\d{4}$/.test(t));
    const n = [...r.querySelectorAll('[title]')].map(x => /\b(\d+)\D+(\d+)\b/.exec(x.getAttribute('title'))).find(Boolean);
    if (kode && n) hitung[kode] = +n[1];
  }
  for (const p of d.querySelectorAll('.panel-title')) {
    const t = /\b([123])\s*-\s*(\d{4})\s*\/\s*(\d{4})\b/.exec(bersih(p.textContent));
    if (t && +t[3] === +t[2] + 1) return { sid: id[0], term: t[2] + '-' + t[1], hitung };
  }
  return berubah('semester nggak ketemu');
}

// jadwal sebulan: kotak tanggal mulai hari Senin, tiap kelas satu <small> di dalam <div title="Nama (Kuliah)">
const bulanDari = x => /[?&]bulan=(\d{6})\b/.exec(x?.getAttribute('href') || '')?.[1];
const tab = [...d.querySelectorAll('ul.nav-tabs a[href]')].map(bulanDari).filter(Boolean);
const bulan = bulanDari(d.querySelector('ul.nav-tabs li.active a[href]')) || a;
const kotak = [...d.querySelectorAll('table')].find(t => t.querySelector('td') && t.querySelectorAll('thead th').length >= 5);
const baris = kotak ? [...kotak.querySelectorAll('tr')].filter(r => [...r.children].some(c => c.tagName === 'TD')) : [];
if (!baris.length) return berubah('kotak bulan nggak ada');

let th = +bulan.slice(0, 4), bl = +bulan.slice(4) - 1, lalu = 0, pas = false;
const kelas = [], gagal = [];
for (const r of baris) {
  const sel = [...r.children].filter(c => c.tagName === 'TD');
  for (let k = 0; k < sel.length; k++) {
    const td = sel[k], div = [...td.children].find(c => c.tagName === 'DIV');
    const tg = +(/^(\d{1,2})\b/.exec(bersih(div?.textContent))?.[1] || NaN);
    if (!(tg >= 1 && tg <= 31)) return berubah('ada hari tanpa tanggal');
    if (!lalu && tg > 7) bl--; else if (tg < lalu) bl++;
    lalu = tg;
    const t = new Date(Date.UTC(th, bl, tg));
    if (t.getUTCDate() !== tg || t.getUTCDay() !== (k + 1) % 7) return berubah('tanggal nggak cocok sama harinya');
    th = t.getUTCFullYear(); bl = t.getUTCMonth();
    const tgl = t.toISOString().slice(0, 10);
    if (tgl.slice(0, 7).replace('-', '') === bulan) pas = true;
    let kebaca = 0;
    for (const s of td.querySelectorAll('small')) {
      const teks = bersih(s.textContent), j = JAM.exec(teks);
      if (!j) continue;
      const judul = /^(.+?)\s*\(([^()]+)\)$/.exec(bersih(s.closest('div[title]')?.getAttribute('title')));
      const kode = bersih(s.querySelector('strong')?.textContent);
      if (!judul || !/^[A-Z]{2}\d{4}$/.test(kode)) continue;
      const jenis = judul[2].trim(), buka = teks.lastIndexOf('(' + jenis), ekor = teks.slice(buka + jenis.length + 1);
      if (buka < 0 || !/^(\s.*)?\)$/.test(ekor)) continue;
      const [a1, b1, a2, b2] = j.slice(1).map(Number);
      if (a1 > 23 || a2 > 24 || b1 > 59 || b2 > 59 || a2 * 60 + b2 <= a1 * 60 + b1) continue;
      // Kelas tanpa tautan tampil abu-abu: tetap kelas, cuma nggak ada id pertemuannya.
      const url = s.closest('span.text-muted') ? '' : s.closest('a[data-url]')?.getAttribute('data-url') || '';
      kelas.push({ tgl, mulai: a1 * 60 + b1, selesai: a2 * 60 + b2, kode, nama: judul[1], jenis, ruang: bersih(ekor.slice(0, -1)), id: /\/pertemuan\/(\d+)\//.exec(url)?.[1] || '' });
      kebaca++;
    }
    // Tiap jam yang tampil itu satu kelas. Yang nggak kebaca dicatat, biar harinya nggak dibilang kosong.
    const ada = (bersih(td.textContent).match(new RegExp(JAM.source, 'g')) || []).length;
    for (let i = kebaca; i < ada; i++) gagal.push(tgl);
  }
}
if (!pas) return berubah('kotaknya bukan bulan yang disebut');
if (gagal.length > kelas.length) return berubah('kebanyakan kelas nggak kebaca');
return { bulan, tab, kelas, gagal };

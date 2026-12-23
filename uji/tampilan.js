{const k=(n,m,s,nama,ruang)=>({tgl:kunci(tgl(n)),mulai:m*60,selesai:s*60,kode:'XX1234',nama,jenis:'Kuliah',ruang,id:''});window.isiUji={masuk:true,sibuk:false,pesan:'',waktu:Date.now(),gagal:[],bulan:[...Array(7)].map((_,i)=>kunci(tgl(i)).slice(0,7).replace('-','')),kelas:[k(2,7,9,'Kalkulus IIA','9024'),k(2,9,11,'Fisika Dasar IIA','7602'),k(2,13,15,'Kimia Dasar IIA','9311'),k(4,7,9,'Kalkulus IIA','9024'),k(4,9,11,'Fisika Dasar IIA','7602'),k(4,11,12,'Pengantar Rekayasa dan Desain Berkelanjutan Lanjutan','9132'),k(4,13,15,'Kimia Dasar IIA','R.SG PWK LT.6'),k(4,15,17,'Tata Tulis Karya Ilmiah','Lab Fisika Dasar')]};terima(isiUji);
const w=(n,h,m)=>new Date(tgl(n).setHours(h,m,0,0)).getTime(),u=(id,matkul,nama,tenggat,x={})=>({id,kursus:1,matkul,nama,uraian:'',mulai:1,tenggat,terkumpul:false,balik:false,tutup:false,telat:false,kelompok:false,...x});
terimaTugas({masuk:true,sibuk:false,pesan:'',waktu:Date.now(),dicek:0,gagal:[],tugas:[u(1,'Fisika Dasar IIA','Laporan modul 2',w(0,23,59),{uraian:'<p>'+'Tulis laporan lengkap sesuai format praktikum. '.repeat(25)+'</p>'}),u(2,'Kalkulus IIA','Tugas 3',w(1,23,59)),u(3,'Pengantar Rekayasa dan Desain','Presentasi kelompok tentang dampak inovasi di lingkungan Kampus Ganesha dan sekitarnya',w(3,11,0),{balik:true}),u(4,'TTKI','Draf',w(-1,23,59),{telat:true,balik:true}),u(5,'Kalkulus IIA','Tugas 2',w(1,9,0),{terkumpul:true,dikumpul:Date.now()}),u(6,'Kimia','Latihan',w(20,9,0),{mulai:w(4,8,0)})]});}
window.q=s=>document.querySelector(s);window.W8=async f=>{const t=Date.now();while(!f()&&Date.now()-t<6000)await new Promise(r=>setTimeout(r,20));return !!f()};
window.ukur=async()=>{await W8(()=>vis===v);await new Promise(r=>setTimeout(r,250));const b=e=>e.getBoundingClientRect(),W=b(q('.w')),luber=[...document.querySelectorAll('.w *')].filter(e=>!e.closest('svg,.pile,.scrub,#sum')&&e.offsetParent&&!e.closest('ul li,.ur')).filter(e=>{const c=e.closest('.card,.scene');return c&&c!==e&&(b(e).bottom>b(c).bottom+1||b(e).right>b(c).right+1)}).map(e=>e.className||e.tagName);const u=[...document.querySelectorAll('ul')].map(u=>[u.scrollHeight,u.clientHeight,u.scrollWidth<=u.clientWidth,u.scrollTop]);const kt=b(q('#sum')).bottom,at=Math.min(...[...document.querySelectorAll('.bld')].map(x=>b(x).top));return JSON.stringify({w:[W.width,W.height],luber,ul:u,sum:q('#sum').innerText.replace(/\n/g,''),atapBawahTeks:at===Infinity||at>kt,atap:[kt,at],hari:[...document.querySelectorAll('#days button')].every(x=>x.scrollWidth<=x.clientWidth)})};
return ukur();
//---
q('[data-d="4"]').click();return ukur();
//---
v=15.5;drawDay();return ukur();
//---
v=11.2;drawDay();const a=q('#cls ul').scrollTop;q('#cls ul').scrollTop=40;drawDay();return [a,q('#cls ul').scrollTop,await ukur()].join(' ');
//---
q('[data-t="1"]').click();return ukur();
//---
q('[data-a=back]').click();q('#task ul').scrollTop=999;document.documentElement.dataset.theme='light';paint();q('[data-d="2"]').click();v=8;drawDay();return ukur();
//---
document.documentElement.dataset.theme='dark';paint();q('#pk').click();terima({...isiUji,kelas:[],masuk:false,pesan:'habis'});const st=U;terimaTugas({...U,masuk:false,tugas:[],waktu:0,pesan:'mati',dicek:Date.now()});const r=await ukur();window.stU=st;return r;
//---
terima({...isiUji,kelas:[],masuk:false,bulan:[],waktu:0});terimaTugas({...U,pesan:''});const r=await ukur();return r;
//---
terima({...isiUji,pesan:'dataInduk',gagal:[kunci(tgl(0))]});terimaTugas({...stU,gagal:['Pengantar Rekayasa dan Desain','Fisika Dasar IIA']});return ukur();
//---
terimaTugas(stU);terima(isiUji);const r=x=>x.getBoundingClientRect().right;return [r(q('#days')),r(q('#task .d')),r(q('.pile')),await ukur()].join(' ');

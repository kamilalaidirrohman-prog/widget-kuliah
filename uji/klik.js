{const k=(n,m,s,nama,ruang)=>({tgl:kunci(tgl(n)),mulai:m*60,selesai:s*60,kode:'XX1234',nama,jenis:'Kuliah',ruang,id:''});terima({masuk:true,sibuk:false,pesan:'',waktu:Date.now(),gagal:[],bulan:[...Array(7)].map((_,i)=>kunci(tgl(i)).slice(0,7).replace('-','')),kelas:[k(2,7,9,'Kalkulus IIA','9024'),k(2,9,11,'Fisika Dasar IIA','7602'),k(2,13,15,'Kimia Dasar IIA','9311')]});
const w=(n,h,m)=>new Date(tgl(n).setHours(h,m,0,0)).getTime(),u=(id,matkul,nama,tenggat,x={})=>({id,kursus:1,matkul,nama,uraian:'',mulai:1,tenggat,terkumpul:false,balik:false,tutup:false,telat:false,kelompok:false,...x});
terimaTugas({masuk:true,sibuk:false,pesan:'',waktu:Date.now(),dicek:0,gagal:[],tugas:[u(1,'Fisika Dasar IIA','Laporan modul 2',w(0,23,59)),u(2,'Kalkulus IIA','Tugas 3',w(1,23,59)),u(3,'Kimia','Latihan',w(3,11,0)),u(4,'TTKI','Draf',w(6,23,59),{kelompok:true}),u(5,'Kalkulus IIA','Tugas 2',w(1,9,0),{terkumpul:true,dikumpul:Date.now()})]});}
window.q=s=>document.querySelector(s);window.W8=async f=>{const t=Date.now();while(!f()&&Date.now()-t<6000)await new Promise(r=>setTimeout(r,20));return !!f()};window.errs=[];window.MOUSE=1;addEventListener('error',e=>errs.push(e.message));
const ok=await W8(()=>vis===v);return JSON.stringify({ok,hidden:document.hidden,tema:document.documentElement.dataset.theme,hero:q('.hero').innerText,hari:q('#days').innerText,overflow:[document.documentElement.scrollWidth,innerWidth,document.documentElement.scrollHeight,innerHeight]});
//---
day=D.findIndex(d=>d[3].length>1);v=9.5;drawDay();const ok=await W8(()=>vis===v);return JSON.stringify([ok,q('.hero').innerText]);
//---
day=0;now=v=23;drawDay();await W8(()=>vis===v);return q('.hero').innerText;
//---
now=v=5;drawDay();await W8(()=>vis===v);return q('.hero').innerText;
//---
now=v=jamNow();drawDay();await W8(()=>vis===v);q('[data-t="0"]').click();take(new File(['x'],'Laporan.pdf'));q('#txt').value='Terlampir';q('#txt').oninput({target:q('#txt')});now=0;detak();const teks=q('#txt').value;q('[data-a=ask]').click();const tanya=q('.form').innerText.includes('Kumpulkan sekarang?');q('[data-a=no]').click();return JSON.stringify({teks,tanya,err:q('.err')?.textContent,sisa:T.filter(t=>t[4]!=='ok').length});
//---
q('[data-a=back]').click();q('[data-t="3"]').click();return q('.form').innerText;
//---
q('[data-a=back]').click();q('#sc').value=840;q('#sc').dispatchEvent(new Event('input'));await W8(()=>vis===v);const a=q('#pk').hidden;q('#pk').click();await W8(()=>vis===v);return JSON.stringify({tombolMuncul:!a,balik:v===now&&day===0,errs});

//---
const r=[];for(const h of [6.5,8,10,17.5]){now=v=h;drawDay();await W8(()=>vis===v);const k=q('.kite').getBoundingClientRect(),t=q('#sum').getBoundingClientRect(),c=q('#scene').getBoundingClientRect();r.push([h,k.top>t.bottom||k.left>t.right,k.left>=c.left&&k.right<=c.right])}now=v=8;drawDay();await W8(()=>vis===v);return JSON.stringify(r);
//---
q('[data-t="0"]').click();take(new File(['x'],'Laporan.pdf'));F.text='x';q('[data-a=ask]').click();const pas=await W8(()=>Math.abs(innerHeight-q('.w').getBoundingClientRect().height)<1.5);const b=[pas,innerHeight];q('[data-a=back]').click();return JSON.stringify([...b,await W8(()=>Math.abs(innerHeight-q('.w').getBoundingClientRect().height)<1.5),innerHeight,[...document.querySelectorAll('#days button')].map(x=>x.scrollWidth<=x.clientWidth)]);

//---
kursor(true);const a=document.body.classList.contains('gerak')&&getComputedStyle(q('.kite')).animationPlayState;kursor(false);const c=await W8(()=>!document.body.classList.contains('gerak'));return JSON.stringify([a,c,getComputedStyle(q('.kite')).animationPlayState,getComputedStyle(q('.cloud')).animationPlayState]);

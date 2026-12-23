import sys,json,time,datetime as dt,re,html
from http.server import ThreadingHTTPServer,BaseHTTPRequestHandler
FX=sys.argv[1]; mode='biasa'; log=[]
home=open(FX+'/fx-home.html').read(); status=open(FX+'/fx-statusmhs.html').read(); dosen=open(FX+'/fx-report-lecturer-home-home.html').read(); wifi=open(FX+'/fx-report-campus-wifi-sign-in-statusmhs.html').read()
NIM='18299999'; H=dt.date.today()
# Tandai hadir. tombol: tutup | buka | mati | tanya (SIX nanya dulu) | asing (habis dipencet minta yang lain) | telat (hitungannya nggak langsung nambah)
tombol='tutup'; hitung=4; tekan=0; lambat=0; lewat=False
STATUS=lambda:status.replace('<td>DK4073</td><td>Komunikasi Pemasaran</td>','<td>FI1201</td><td>Fisika Dasar IIA</td>',1).replace('Hadir 4 dari 6',f'Hadir {hitung} dari 6',1)
def pop():
    if tombol=='tutup': return '<div><p>Fisika Dasar IIA</p><p>Tandai Hadir dibuka dosen pas kelas.</p></div>'
    if tombol=='asing2': return '<div><p>Masukin kode dari dosen</p><form method=post action="/app/mahasiswa:%s+2026-1/kelas/pertemuan/2194341/mhs/2021000001/kode"><input name=kode><button id=kode>Kirim kode</button></form></div>'%NIM
    return '<div><p>Fisika Dasar IIA</p><form method="post" action="/app/mahasiswa:%s+2026-1/kelas/pertemuan/2194341/mhs/2021000001/hadir"%s><input type="hidden" name="_token" value="rahasiaform"><button type="submit" class="btn btn-primary"%s> Tandai\n Hadir </button></form></div>'%(NIM,' onsubmit="return confirm(\'Yakin hadir?\')"' if tombol=='tanya' else '',' disabled' if tombol=='mati' else '')
def kelas(jam,kode,nama,ruang,tanpa=False,rusak=False):
    n=html.escape(nama,quote=True); a='<span class="text-muted">' if tanpa else f'<a class="linkpertemuan" href="#" data-kuliah="{kode} {n}" data-url="/app/mahasiswa:{NIM}+2026-1/kelas/pertemuan/2194341/mhs/2021000001?returnTo=/x">'
    return f'<div title="{"" if rusak else n+" (Kuliah)"}">{a}<small>\n {jam}\n <strong>{kode}</strong>\n {html.escape(nama[:11])}...\n (Kuliah{" "+ruang if ruang else ""})\n </small></span></div>'
def isi(t):
    s=(t-H).days
    return {0:[kelas('00:01-00:02' if lewat else '00:01-23:58','FI1201','Fisika Dasar IIA','7602')],
     2:[kelas('07:00-08:40','MA1201','Matematika IIA','9024'),kelas('09:10-10:50','KI1201','Kimia Dasar IIA','R.SG PWK LT.6'),kelas('13:00-15:00','OS2002','Ekowisata Bahari','9822',tanpa=True)],
     3:[kelas('10:00-12:00','WI2002','<img src=x onerror="window.bobol=1">','TVST C')],
     4:[kelas('08:00-10:00','PL3002','Ekonomi','9231'),kelas('13:00-14:00','PL3003','Rusak','9232',rusak=True)],
     5:[kelas('09:00-11:00','DK4073','Komunikasi Pemasaran','')]}.get(s,[])
# SIX aslinya pakai jquery-confirm: isi jendelanya diambil pas kelasnya diklik
POPJS="""addEventListener('load',()=>document.querySelectorAll('a.linkpertemuan').forEach(a=>a.onclick=async e=>{e.preventDefault();const k=document.createElement('div');k.className='jconfirm';document.body.append(k);k.innerHTML=await(await fetch(a.dataset.url,{headers:{'X-Requested-With':'XMLHttpRequest'}})).text()}))"""
def jadwal(b):
    y,m=int(b[:4]),int(b[4:]); d=dt.date(y,m,1); d-=dt.timedelta(d.weekday()); nx=y*12+m
    t=lambda x:f'<li role="presentation" {"class=active" if x==b else ""}><a href="/app/mahasiswa:{NIM}+2026-1/kelas/jadwal/mahasiswa/2021000001?bulan={x}">x</a></li>'
    out='<html><body><a href="/logout">Logout</a><a href="/bantuan">Tandai Hadir</a><ul class="nav nav-tabs">'+t(b)+t(f'{nx//12}{nx%12+1:02d}')+'</ul><table><thead><tr>'+'<th>H</th>'*7+'</tr></thead>'
    while True:
        out+='<tr>'
        for _ in range(7):
            out+=f'<td ><div class="">\n {d.day}\n <span class="text-muted">x</span></div><div style="min-height: 5em;">'+''.join(isi(d))+'</div></td>'; d+=dt.timedelta(1)
        out+='</tr>'
        if (d.year,d.month)!=(y,m): break
    return out+'</table><script>'+POPJS+'</script></body></html>'
class Q(BaseHTTPRequestHandler):
    def log_message(s,*a): pass
    def k(s,c,b='',**h):
        s.send_response(c)
        for a,v in h.items(): s.send_header(a.replace('_','-'),v)
        b=b.encode(); s.send_header('Content-Type','text/html; charset=utf-8'); s.send_header('Content-Length',str(len(b))); s.end_headers(); s.wfile.write(b)
    def do_POST(s):
        global tombol,hitung,tekan
        b=s.rfile.read(int(s.headers.get('Content-Length') or 0)).decode(); log.append(['POST',s.path,round(time.time(),2),s.headers.get('Cookie') or '',b])
        if s.path.endswith('/kode'): hitung+=1; tombol='tutup'
        elif s.path.endswith('/hadir') and '_token=rahasiaform' in b and 'khongguan=abc123' in (s.headers.get('Cookie') or ''):
            tekan+=1
            if tombol=='asing': tombol='asing2'
            elif tombol=='tolak': pass
            else: hitung+=tombol!='telat'; tombol='tutup'
        else: return s.k(405)
        s.k(302,Location=f'/app/mahasiswa:{NIM}+2026-1/kelas/jadwal/mahasiswa/2021000001?bulan={H:%Y%m}')
    def do_GET(s):
        global mode,tombol,hitung,tekan,lambat,lewat
        p=s.path; c=s.headers.get('Cookie') or ''
        if p.startswith('/_mode/'): mode=p[7:]; return s.k(200,'ok')
        if p.startswith('/_tombol/'): tombol=p[9:]; hitung=4; tekan=0; return s.k(200,'ok')
        if p.startswith('/_lambat/'): lambat=float(p[9:]); return s.k(200,'ok')
        if p.startswith('/_jam/'): lewat=p[6:]=='lewat'; return s.k(200,'ok')
        if p=='/_hitung': hitung+=1; return s.k(200,'ok')
        if p=='/_tekan': return s.k(200,str(tekan))
        if p=='/_log': return s.k(200,json.dumps(log))
        if p=='/favicon.ico': return s.k(404)
        log.append(['GET',p,round(time.time(),2),c,s.headers.get('User-Agent')])
        if lambat and ('statusmhs' in p or '/pertemuan/' in p): time.sleep(lambat)
        if p=='/login/MS365': return s.k(404) if mode=='tolak' else s.k(302,Location='/ms')
        if p=='/login': return s.k(200,'<html><a id=m href="/ms">Login dengan ITB Account</a></html>')
        if p=='/ms': return s.k(200,'<html><a id=m href="/ms-ok">Masuk</a></html>',Set_Cookie='rahasiams=jangan; Path=/')
        if p=='/ms-ok': return s.k(302,Location='/home',Set_Cookie='khongguan=abc123; Path=/; HttpOnly')
        if 'khongguan=abc123' not in c or mode=='habis': return s.k(302,Location='/login')
        if mode=='429': return s.k(429,Retry_After='900')
        if mode=='500': return s.k(503,'x')
        if mode=='wifi': return s.k(200,wifi)
        if mode=='wifi2': return s.k(302,Location='https://gate.contoh.id/captive?destination_url=https://six.itb.ac.id'+p)
        if mode=='datainduk' and 'statusmhs' in p: return s.k(302,Location=p+'/datainduk/summary/1')
        if mode=='potong': return s.k(200,status[:9000])
        if p=='/home': return s.k(200,dosen if mode=='dosen' else home)
        if p.endswith('/statusmhs'): return s.k(200,STATUS())
        if '/kelas/pertemuan/' in p: return s.k(200,pop()) if s.headers.get('X-Requested-With') else s.k(400)
        if '/kelas/jadwal/' in p:
            if mode=='berubah': return s.k(200,'<html><a href="/logout">x</a>Tampilan baru</html>')
            return s.k(200,jadwal(re.search(r'bulan=(\d{6})',p)[1]))
        s.k(404)
v=ThreadingHTTPServer(('127.0.0.1',0),Q); print(v.server_port,flush=True); v.serve_forever()

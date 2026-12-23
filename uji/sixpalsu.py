import sys,json,time,datetime as dt,re,html
from http.server import ThreadingHTTPServer,BaseHTTPRequestHandler
FX=sys.argv[1]; mode='biasa'; log=[]
home=open(FX+'/fx-home.html').read(); status=open(FX+'/fx-statusmhs.html').read(); dosen=open(FX+'/fx-report-lecturer-home-home.html').read(); wifi=open(FX+'/fx-report-campus-wifi-sign-in-statusmhs.html').read()
NIM='18299999'; H=dt.date.today()
def kelas(jam,kode,nama,ruang,tanpa=False,rusak=False):
    n=html.escape(nama,quote=True); a='<span class="text-muted">' if tanpa else f'<a class="linkpertemuan" href="#" data-kuliah="{kode} {n}" data-url="/app/mahasiswa:{NIM}+2026-1/kelas/pertemuan/2194341/mhs/2021000001?returnTo=/x">'
    return f'<div title="{"" if rusak else n+" (Kuliah)"}">{a}<small>\n {jam}\n <strong>{kode}</strong>\n {html.escape(nama[:11])}...\n (Kuliah{" "+ruang if ruang else ""})\n </small></span></div>'
def isi(t):
    s=(t-H).days
    return {0:[kelas('00:01-23:58','FI1201','Fisika Dasar IIA','7602')],
     2:[kelas('07:00-08:40','MA1201','Matematika IIA','9024'),kelas('09:10-10:50','KI1201','Kimia Dasar IIA','R.SG PWK LT.6'),kelas('13:00-15:00','OS2002','Ekowisata Bahari','9822',tanpa=True)],
     3:[kelas('10:00-12:00','WI2002','<img src=x onerror="window.bobol=1">','TVST C')],
     4:[kelas('08:00-10:00','PL3002','Ekonomi','9231'),kelas('13:00-14:00','PL3003','Rusak','9232',rusak=True)],
     5:[kelas('09:00-11:00','DK4073','Komunikasi Pemasaran','')]}.get(s,[])
def jadwal(b):
    y,m=int(b[:4]),int(b[4:]); d=dt.date(y,m,1); d-=dt.timedelta(d.weekday()); nx=y*12+m
    t=lambda x:f'<li role="presentation" {"class=active" if x==b else ""}><a href="/app/mahasiswa:{NIM}+2026-1/kelas/jadwal/mahasiswa/2021000001?bulan={x}">x</a></li>'
    out='<html><body><a href="/logout">Logout</a><ul class="nav nav-tabs">'+t(b)+t(f'{nx//12}{nx%12+1:02d}')+'</ul><table><thead><tr>'+'<th>H</th>'*7+'</tr></thead>'
    while True:
        out+='<tr>'
        for _ in range(7):
            out+=f'<td ><div class="">\n {d.day}\n <span class="text-muted">x</span></div><div style="min-height: 5em;">'+''.join(isi(d))+'</div></td>'; d+=dt.timedelta(1)
        out+='</tr>'
        if (d.year,d.month)!=(y,m): break
    return out+'</table></body></html>'
class Q(BaseHTTPRequestHandler):
    def log_message(s,*a): pass
    def k(s,c,b='',**h):
        s.send_response(c)
        for a,v in h.items(): s.send_header(a.replace('_','-'),v)
        b=b.encode(); s.send_header('Content-Type','text/html; charset=utf-8'); s.send_header('Content-Length',str(len(b))); s.end_headers(); s.wfile.write(b)
    def do_POST(s): log.append(['POST',s.path]); s.k(405)
    def do_GET(s):
        global mode
        p=s.path; c=s.headers.get('Cookie') or ''
        if p.startswith('/_mode/'): mode=p[7:]; return s.k(200,'ok')
        if p=='/_log': return s.k(200,json.dumps(log))
        if p=='/favicon.ico': return s.k(404)
        log.append(['GET',p,round(time.time(),2),c,s.headers.get('User-Agent')])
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
        if p.endswith('/statusmhs'): return s.k(200,status)
        if '/kelas/jadwal/' in p:
            if mode=='berubah': return s.k(200,'<html><a href="/logout">x</a>Tampilan baru</html>')
            return s.k(200,jadwal(re.search(r'bulan=(\d{6})',p)[1]))
        s.k(404)
v=ThreadingHTTPServer(('127.0.0.1',0),Q); print(v.server_port,flush=True); v.serve_forever()

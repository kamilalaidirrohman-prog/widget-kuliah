import sys,json,time,datetime as dt
from http.server import ThreadingHTTPServer,BaseHTTPRequestHandler
from urllib.parse import urlsplit,parse_qs
mode='mati'; log=[]; TOK='aaa.bbb.ccc'; Z=dt.timezone(dt.timedelta(hours=7)); N=dt.datetime.now(Z).replace(microsecond=0)
hari=lambda n,h=23,m=59:(N+dt.timedelta(n)).replace(hour=h,minute=m,second=0)
iso=lambda d:d.isoformat() if d else None
pol=lambda d:d.strftime('%Y-%m-%d %H:%M:%S')
def jw(sent=1,at=None,ver=None): return [{'id':1,'answer':'x','files':[],'score':0,'is_sent':sent,'sent_at':pol(at or N),'created_at':pol(N),'updated_at':pol(N),'verified_at':ver,'comment':None}]
def t(i,n,e,ans=[],st='open',late=False,ty='PERSONAL',mulai=None,d='<p>Kerjakan soal 1&ndash;5.</p><ul><li>Format PDF</li><li>Tulis NIM</li></ul>'):
    return {'type':'tasks','id':str(i),'attributes':{'name':n,'description':d,'files':None,'type':ty,'tasks_type':None,'start_at':iso(mulai or hari(-9)),'end_at':iso(e),'open_status':st,'answers':ans,'file_required':True,'is_lateable':late,'domain':'task','taskable_type':None,'taskable_id':None}}
A=[t(1,'Laporan modul 2',hari(0)),t(2,'Tugas 3',hari(1)),t(3,'Presentasi kelompok tentang dampak inovasi di lingkungan Kampus Ganesha dan sekitarnya',hari(3,11,0),ty='GROUP'),t(4,'<img src=x onerror="window.bobol=1">',hari(5),d='<p>Halo</p><script>window.bobol=2</script><img src="http://localhost/x" onerror="window.bobol=3">'),t(5,'Tugas telat',hari(-2),late=True)]
B=[t(6,'Bab II',hari(6),jw(0,hari(-3),pol(hari(-1)))),t(7,'Draf tersimpan',hari(12),jw(0)),t(8,'Belum dibuka',hari(20),st='close',mulai=hari(4,8,0)),t(9,'Kuis bebas',None),t(10,'Tugas 2',hari(-3),jw(1,hari(-4,15,30)),'overdue'),t(11,'Lupa ngumpul',hari(-2),st='overdue'),t(12,'Lupa lama',hari(-40),st='overdue'),t(13,'Kumpul lama',hari(-30),jw(1,hari(-31)),'overdue')]
K=[{'course_id':c,'course_code':k,'courses_name':n,'class_id':1,'class_name':k+'-01','semester':'1','year':'2026','presences':None} for c,k,n in[(101,'FI1201','Fisika Dasar IIA'),(102,'MA1201','Matematika IIA'),(103,'MA1201','Matematika IIA [Parent Class]')]]
class Q(BaseHTTPRequestHandler):
    def log_message(s,*a): pass
    def k(s,c,b='',ct='application/json',**h):
        s.send_response(c); b=b.encode()
        for a,v in h.items(): s.send_header(a.replace('_','-'),v)
        s.send_header('Content-Type',ct); s.send_header('Content-Length',str(len(b))); s.end_headers()
        try: s.wfile.write(b)
        except OSError: pass
    def do_POST(s): log.append(['POST',s.path]); s.k(405)
    do_PATCH=do_PUT=do_DELETE=do_POST
    def do_GET(s):
        global mode
        u=urlsplit(s.path); p=u.path; q=parse_qs(u.query)
        if p.startswith('/_mode/'): mode=p[7:]; return s.k(200,'ok')
        if p=='/_log': return s.k(200,json.dumps(log))
        if p=='/six/login': return s.k(503) if mode=='offline' else s.k(200,'ok')
        if p=='/favicon.ico': return s.k(404)
        log.append(['GET',s.path,round(time.time(),2),s.headers.get('Authorization'),s.headers.get('User-Agent'),s.headers.get('Cookie')])
        if mode in('mati','offline'): time.sleep(2.5); return s.k(504)
        if mode=='500': return s.k(503,'<html>x</html>','text/html')
        if p=='/sso': return s.k(200,'<html><a id=m href="/ms-ok">Masuk</a></html>','text/html')
        if p=='/ms-ok': return s.k(302,Location='/web/')
        if p=='/web/': return s.k(200,'<html><script>setTimeout(()=>localStorage.setItem("auth",JSON.stringify({accessToken:"%s",refreshToken:"rahasia"})),300)</script>Beranda</html>'%TOK,'text/html')
        if s.headers.get('Authorization')!='Bearer '+TOK or mode=='401': return s.k(401,'{}')
        if mode=='429': return s.k(429,Retry_After='3600')
        if mode=='wifi': return s.k(200,'<html>Login Wi-Fi</html>','text/html')
        if mode=='wifi2': return s.k(302,Location='https://gate.contoh.id/captive')
        if p=='/login/me': return s.k(200,json.dumps({'id':9,'name':'Contoh','level':'LECTURER'} if mode=='dosen' else {'id':9,'name':'Contoh','code':'18299999','level':'STUDENT'}))
        if p=='/course/presences/list': return s.k(200,json.dumps([] if mode=='kosong' else K))
        if p=='/course/tasks':
            c=q.get('filter[course_id][is]',['?'])[0]; assert q.get('page[limit]')==['0']
            d={'101':A,'102':B,'103':A[:1]}[c]
            if mode=='401tugas': return s.k(401,'{}')
            if c=='102' and mode=='satu': return s.k(200,json.dumps({'meta':{'total':1},'data':[{'id':'6','attributes':{'judul':'x'}}]}))
            if c=='102' and mode=='kurang': return s.k(200,json.dumps({'meta':{'total':99},'data':d}))
            b=json.dumps({'meta':{'count':len(d),'total':len(d)},'data':d})
            return s.k(200,b[:300] if mode=='potong' else b)
        s.k(404)
v=ThreadingHTTPServer(('127.0.0.1',0),Q); print(v.server_port,flush=True); v.serve_forever()

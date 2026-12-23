import sys,json,time,datetime as dt
from http.server import ThreadingHTTPServer,BaseHTTPRequestHandler
from urllib.parse import urlsplit,parse_qs
mode='mati'; log=[]; TOK='aaa.bbb.ccc'; TOK2='xxx.yyy.zzz'; Z=dt.timezone(dt.timedelta(hours=7)); N=dt.datetime.now(Z).replace(microsecond=0)
hari=lambda n,h=23,m=59:(N+dt.timedelta(n)).replace(hour=h,minute=m,second=0)
iso=lambda d:d.isoformat() if d else None
pol=lambda d:d.strftime('%Y-%m-%d %H:%M:%S')
def jw(sent=1,at=None,ver=None): return [{'id':1,'answer':'x','files':[],'score':0,'is_sent':sent,'sent_at':pol(at or N),'created_at':pol(N),'updated_at':pol(N),'verified_at':ver,'comment':None}]
def t(i,n,e,ans=[],st='open',late=False,ty='PERSONAL',mulai=None,d='<p>Kerjakan soal 1&ndash;5.</p><ul><li>Format PDF</li><li>Tulis NIM</li></ul>'):
    return {'type':'tasks','id':str(i),'attributes':{'name':n,'description':d,'files':None,'type':ty,'tasks_type':None,'start_at':iso(mulai or hari(-9)),'end_at':iso(e),'open_status':st,'answers':list(ans),'course_id':101 if i<6 else 102,'course_name':'Fisika Dasar IIA' if i<6 else 'Matematika IIA','file_required':i!=9,'is_lateable':late,'domain':'task','taskable_type':'modules' if i==1 else None,'taskable_id':470899 if i==1 else None}}
A=[t(1,'Laporan modul 2',hari(0)),t(2,'Tugas 3',hari(1)),t(3,'Presentasi kelompok tentang dampak inovasi di lingkungan Kampus Ganesha dan sekitarnya',hari(3,11,0),ty='GROUP'),t(4,'<img src=x onerror="window.bobol=1">',hari(5),d='<p>Halo</p><script>window.bobol=2</script><img src="http://localhost/x" onerror="window.bobol=3">'),t(5,'Tugas telat',hari(-2),late=True)]
B=[t(6,'Bab II',hari(6),jw(0,hari(-3),pol(hari(-1)))),t(7,'Draf tersimpan',hari(12),jw(0)),t(8,'Belum dibuka',hari(20),st='close',mulai=hari(4,8,0)),t(9,'Kuis bebas',None),t(10,'Tugas 2',hari(-3),jw(1,hari(-4,15,30)),'overdue'),t(11,'Lupa ngumpul',hari(-2),st='overdue'),t(12,'Lupa lama',hari(-40),st='overdue'),t(13,'Kumpul lama',hari(-30),jw(1,hari(-31)),'overdue')]
B[1]['attributes']['answers'][0].update(id=77,answer='<p>Draf <strong>lama</strong></p>',files=[{'id':501,'name':'lama.pdf','file':'https://edunexfixture.blob.core.windows.net/edunex/lama','fileable_id':'77'}])
# Ngumpulin. gagal: '' | sas | unggah | draf | drafputus | kirim | kirimputus (kesimpen tapi jawabannya nggak nyampe) | bohong (bilang oke padahal nggak) | tolak | asing
# lambat (unggahnya lama) | tandatangan (tautan file berubah tiap dibaca) | hilang2 (mati habis draf) | kosongin (file-nya ilang pas dikumpulin) | sesudah (mati habis terkumpul)
gagal=''; kirim=[]; blob={}; nomor=900
cari=lambda i:next(x for x in A+B if x['id']==str(i))['attributes']
K=[{'course_id':c,'course_code':k,'courses_name':n,'class_id':1,'class_name':k+'-01','semester':'1','year':'2026','presences':None} for c,k,n in[(101,'FI1201','Fisika Dasar IIA'),(102,'MA1201','Matematika IIA'),(103,'MA1201','Matematika IIA [Parent Class]')]]
class Q(BaseHTTPRequestHandler):
    def log_message(s,*a): pass
    def k(s,c,b='',ct='application/json',**h):
        s.send_response(c); b=b.encode()
        for a,v in h.items(): s.send_header(a.replace('_','-'),v)
        s.send_header('Content-Type',ct); s.send_header('Content-Length',str(len(b))); s.end_headers()
        try: s.wfile.write(b)
        except OSError: pass
    def tulis(s):
        global nomor,mode
        n=int(s.headers.get('Content-Length') or 0); p=s.path; b=b''
        while gagal=='pelan' and p.startswith('/simpan/') and len(b)<n: b+=s.rfile.read(min(n//75+1,n-len(b))); time.sleep(1)   # Wi-Fi yang lemot banget
        b=b or s.rfile.read(n); m=s.command; auth=s.headers.get('Authorization')
        kirim.append([m,p,len(b),auth,dict(s.headers),b.decode() if len(b)<4000 and not p.startswith('/simpan/') else '']); time.sleep(.05)
        if p.startswith('/simpan/'):
            if gagal=='unggah': return s.k(403)
            if gagal=='lambat': time.sleep(2)
            blob[p]=b; return s.k(201)
        if auth not in('Bearer '+TOK,'Bearer '+TOK2) or mode=='401': return s.k(401,'{}')
        j=json.loads(b) if b else {}; at=j.get('data',{}).get('attributes',{})
        if p=='/blob-storage/sas':
            if gagal=='sas': return s.k(503)
            n=j['files'][0]['fileName']; u='http://%s/simpan/%d'%(s.headers['Host'],len(kirim)); u2='https://jahat.contoh.id/x' if gagal=='asing' else u
            return s.k(200,json.dumps({'files':{n:{'uploadUrl':u2+'?sig=rahasia','readUrl':u}}}))
        if p=='/course/task/answers' and m=='POST':
            if gagal=='draf': return s.k(422,'{}')
            nomor+=1; t=cari(at['task_id']); assert not t['answers']; t['answers'].append({**jw(at['is_sent'])[0],'id':nomor,'answer':at['answer'],'files':[{'id':600+i,**f} for i,f in enumerate(at['files'])],'sent_at':None})
            if gagal=='hilang2': mode='500'
            return s.k(504) if gagal=='drafputus' else s.k(200,'{}')
        if p.startswith('/course/task/answers/') and m=='PATCH':
            i=int(p.split('/')[-1]); a=next(a for x in A+B for a in x['attributes']['answers'] if a['id']==i)
            if at=={'is_sent':1}:
                if gagal=='kirim': return s.k(503)
                if gagal=='tolak': return s.k(422,'{}')
                if gagal=='hilang': mode='500'
                if gagal!='bohong': a.update(is_sent=1,sent_at=pol(N),verified_at=None)
                if gagal=='kosongin': a.update(files=[])
                return s.k(504) if gagal=='kirimputus' else s.k(200,'{}')
            assert at['is_sent']==0; a.update(answer=at['answer'],files=at['files'],updated_at=pol(dt.datetime.now(Z))); return s.k(200,'{}')
        if p.startswith('/blob-storage//task/') and m=='DELETE':
            if gagal=='sesudah': mode='500'
            return s.k(500)
        s.k(405)
    do_PATCH=do_PUT=do_DELETE=do_POST=tulis
    def do_GET(s):
        global mode,gagal
        u=urlsplit(s.path); p=u.path; q=parse_qs(u.query)
        if p.startswith('/_mode/'): mode=p[7:]; return s.k(200,'ok')
        if p.startswith('/_gagal/'): gagal=p[8:]; return s.k(200,'ok')
        if p=='/_semua': return s.k(200,json.dumps([[x['id'],[a for a in x['attributes']['answers']]] for x in A+B]))
        if p=='/_kirim': x=json.dumps(kirim); kirim.clear(); return s.k(200,x)
        if p.startswith('/_tugas/'): return s.k(200,json.dumps(cari(int(p[8:]))))
        if p.startswith('/_ubah/'): cari(int(p[7:]))['answers'][0].update(answer='<p>Diubah di web</p>',updated_at=pol(N+dt.timedelta(1))); return s.k(200,'ok')
        if p.startswith('/_serah/'): cari(int(p[8:]))['answers'][:]=[{**jw(1)[0],'id':555,'files':[{'id':1,'name':'Versi lama.pdf','file':'https://edunexfixture.blob.core.windows.net/edunex/versi'}]}]; return s.k(200,'ok')
        if p.startswith('/_aneh/'): cari(int(p[7:]))['answers'][0].update(files='rahasia.pdf'); return s.k(200,'ok')
        if p.startswith('/_gambar/'): cari(int(p[9:]))['answers'][0].update(answer='<p>Lihat <a href="https://contoh.id/a">tautan</a></p><img src="https://contoh.id/g.png">'); return s.k(200,'ok')
        if p=='/_log': return s.k(200,json.dumps(log))
        if p=='/six/login': return s.k(503) if mode=='offline' else s.k(200,'ok')
        if p=='/favicon.ico': return s.k(404)
        log.append(['GET',s.path,round(time.time(),2),s.headers.get('Authorization'),s.headers.get('User-Agent'),s.headers.get('Cookie')])
        if mode in('mati','offline'): time.sleep(2.5); return s.k(504)
        if mode=='500': return s.k(503,'<html>x</html>','text/html')
        if p=='/sso': return s.k(200,'<html><a id=m href="/ms-ok">Masuk</a></html>','text/html')
        if p=='/ms-ok': return s.k(302,Location='/web/')
        if p=='/web/': return s.k(200,'<html><script>setTimeout(()=>localStorage.setItem("auth",JSON.stringify({accessToken:"%s",refreshToken:"rahasia"})),300)</script>Beranda</html>'%TOK,'text/html')
        if s.headers.get('Authorization') not in('Bearer '+TOK,'Bearer '+TOK2) or mode=='401': return s.k(401,'{}')
        if mode=='429': return s.k(429,Retry_After='3600')
        if mode=='wifi': return s.k(200,'<html>Login Wi-Fi</html>','text/html')
        if mode=='wifi2': return s.k(302,Location='https://gate.contoh.id/captive')
        if p=='/login/me': return s.k(200,json.dumps({'id':9,'name':'Contoh','level':'LECTURER'} if mode=='dosen' else {'id':9,'name':'Contoh','code':'18299999','level':'STUDENT'}))
        if p=='/course/modules/470899': return s.k(200,json.dumps({'data':{'attributes':{'name':'Modul 2: Optik/Gelombang'}}}))
        if p=='/course/presences/list': return s.k(200,json.dumps([] if mode=='kosong' else K))
        if p=='/course/tasks':
            c=q.get('filter[course_id][is]',['?'])[0]; assert q.get('page[limit]')==['0']
            d={'101':A,'102':B,'103':A[:1]}[c]
            if mode=='401tugas': return s.k(401,'{}')
            if c=='102' and mode=='satu': return s.k(200,json.dumps({'meta':{'total':1},'data':[{'id':'6','attributes':{'judul':'x'}}]}))
            if c=='102' and mode=='kurang': return s.k(200,json.dumps({'meta':{'total':99},'data':d}))
            if gagal=='tandatangan':
                d=json.loads(json.dumps(d))
                for x in d:
                    for a in x['attributes']['answers']:
                        for f in a['files']: f['file']+='?sig=%d'%time.time_ns()
            b=json.dumps({'meta':{'count':len(d),'total':len(d)},'data':d})
            return s.k(200,b[:300] if mode=='potong' else b)
        s.k(404)
v=ThreadingHTTPServer(('127.0.0.1',0),Q); print(v.server_port,flush=True); v.serve_forever()

import sys
from http.server import ThreadingHTTPServer,BaseHTTPRequestHandler
# Halaman rilis GitHub tiruan. /_mode/<mode>, /_versi/<tag>, /_log
# biasa | pindah (repo ganti nama) | muter | wifi | wifi2 | luar (tag dari server lain) | 404 | 429 | 500 | mati
mode='biasa'; versi='v99.0'; log=[]
class Q(BaseHTTPRequestHandler):
    def log_message(s,*a): pass
    def k(s,c,b='',**h):
        s.send_response(c); b=b.encode()
        for a,v in h.items(): s.send_header(a.replace('_','-'),v)
        s.send_header('Content-Length',str(len(b))); s.end_headers(); s.wfile.write(b)
    def do_GET(s):
        global mode,versi
        p=s.path; aku='http://'+s.headers['Host']
        if p.startswith('/_mode/'): mode=p[7:]; return s.k(200)
        if p.startswith('/_versi/'): versi=p[8:]; return s.k(200)
        if p=='/_log': return s.k(200,str(len(log)))
        log.append(p)
        if mode=='mati': return s.close_connection
        if mode in('404','500'): return s.k(int(mode))
        if mode=='429': return s.k(429,Retry_After='7200')
        if mode=='wifi': return s.k(200,'<html>Login Wi-Fi</html>')
        if mode=='wifi2': return s.k(302,Location='https://gate.contoh.id/captive')
        if mode=='luar': return s.k(302,Location='https://jahat.contoh.id/orang/widget/releases/tag/v99.0')
        if mode=='muter': return s.k(301,Location=aku+'/orang/widget/releases/latest')
        if mode=='pindah' and p.startswith('/orang/'): return s.k(301,Location=aku+'/baru/nama/releases/latest')
        s.k(302,Location=aku+p.replace('latest','tag/'+versi))
v=ThreadingHTTPServer(('127.0.0.1',0),Q); print(v.server_port,flush=True); v.serve_forever()

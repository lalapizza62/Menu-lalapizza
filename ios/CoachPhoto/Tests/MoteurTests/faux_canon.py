"""Faux Canon : imite la CCAPI pour tester le moteur sans appareil."""
import io, json, sys, threading, time, hashlib, re
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
JPEG = open(sys.argv[2], 'rb').read()
etat = {'tv': '1/250', 'av': 'f4.0', 'iso': 'auto'}
choix = {'tv': ['30"', '0"5', '1/250', '1/500', '1/1000', '1/2000', '1/4000'], 'av': ['f2.8', 'f4.0', 'f5.6'], 'iso': ['auto', '100', '3200', '12800']}
n = {'poll': 0, 'occupe': 0}
AUTH = len(sys.argv) > 3
class H(BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'
    def log_message(self, *a): pass
    def rep(self, code, corps, t='application/json', **h):
        if not isinstance(corps, bytes): corps = json.dumps(corps).encode()
        self.send_response(code); self.send_header('Content-Type', t); self.send_header('Content-Length', str(len(corps)))
        for k, v in h.items(): self.send_header(k.replace('_', '-'), v)
        self.end_headers(); self.wfile.write(corps)
    def garde(self):
        if not AUTH: return True
        a = self.headers.get('Authorization', '')
        d = dict(re.findall(r'(\w+)="?([^",]+)"?', a))
        md = lambda s: hashlib.md5(s.encode()).hexdigest()
        if d.get('response') == md(':'.join([md('admin:CameraControlApi:secret'), d.get('nonce', ''), d.get('nc', ''), d.get('cnonce', ''), 'auth', md(self.command + ':' + self.path)])): return True
        self.rep(401, {'message': 'auth'}, WWW_Authenticate='Digest realm="CameraControlApi", nonce="abc", algorithm=MD5, qop="auth"'); return False
    def do_GET(self):
        if not self.garde(): return
        p, _, q = self.path.partition('?')
        if p == '/ccapi/ver100/topurlfordev': return self.rep(404, {'message': 'Not Found'})
        if p == '/ccapi':
            f = lambda v, l: [{'path': f'/ccapi/{v}/{x}', 'get': True} for x in l]
            return self.rep(200, {'ver100': f('ver100', ['deviceinformation', 'event/polling'] + ['shooting/settings/' + k for k in etat]), 'ver110': f('ver110', ['event/polling'])})
        if p == '/ccapi/ver100/deviceinformation': return self.rep(200, {'productname': 'Canon EOS R6 Mark II'})
        if p == '/ccapi/ver110/event/polling':
            assert q == 'timeout=long', q
            n['poll'] += 1
            if n['poll'] % 2: return self.rep(200, {})
            d = '/ccapi/ver130/contents/card1/100CANON/'
            return self.rep(200, {'addedcontents': [d + 'IMG_0001.JPG', d + 'IMG_0002.JPG', d + 'IMG_0002.CR3'], 'effective_value_tv': {'value': '1/250'}})
        if p.startswith('/ccapi/ver100/shooting/settings/'):
            k = p.split('/')[-1]; return self.rep(200, {'value': etat[k], 'ability': choix[k]})
        if '/contents/' in p:
            n['occupe'] += 1
            if n['occupe'] == 1: return self.rep(503, {'message': 'Device busy'})
            r = self.headers.get('Range')
            if r: a, b = map(int, r[6:].split('-')); return self.rep(206, JPEG[a:b + 1], 'image/jpeg')
            return self.rep(200, JPEG, 'image/jpeg')
        self.rep(404, {'message': 'Not Found'})
    def do_PUT(self):
        if not self.garde(): return
        v = json.loads(self.rfile.read(int(self.headers['Content-Length'])))['value']; k = self.path.split('/')[-1]
        if v not in choix[k]: return self.rep(400, {'message': 'Invalid parameter'})
        etat[k] = v; self.rep(200, {'value': v})
ThreadingHTTPServer(('127.0.0.1', int(sys.argv[1])), H).serve_forever()

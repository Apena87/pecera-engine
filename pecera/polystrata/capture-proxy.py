# Pass-through proxy: listens on 127.0.0.1:9310 (what Hermes calls) and forwards to PolyStrata on 9312,
# saving every POST body to C:\Llama\tbench\captured\NNN.json so a crashing request can be replayed.
import http.server, socketserver, urllib.request, os, itertools
OUT = r'C:\Llama\tbench\captured'; os.makedirs(OUT, exist_ok=True)
UP = 'http://127.0.0.1:9312'
n = itertools.count(1)

class H(http.server.BaseHTTPRequestHandler):
    def _fwd(self, body=None):
        req = urllib.request.Request(UP + self.path, data=body, method=self.command,
                                     headers={k: v for k, v in self.headers.items() if k.lower() not in ('host', 'content-length')})
        try:
            r = urllib.request.urlopen(req, timeout=3600)
        except urllib.error.HTTPError as e:
            r = e
        self.send_response(r.status if hasattr(r, 'status') else r.code)
        for k, v in r.headers.items():
            if k.lower() not in ('transfer-encoding', 'connection', 'content-length'):
                self.send_header(k, v)
        self.send_header('Connection', 'close'); self.end_headers()
        while True:
            chunk = r.read1(65536) if hasattr(r, 'read1') else r.read(65536)
            if not chunk:
                break
            self.wfile.write(chunk); self.wfile.flush()

    def do_GET(self):
        self._fwd()

    def do_POST(self):
        body = self.rfile.read(int(self.headers.get('Content-Length', 0)))
        open(os.path.join(OUT, '%03d.json' % next(n)), 'wb').write(body)
        self._fwd(body)

class S(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True

S(('127.0.0.1', 9310), H).serve_forever()

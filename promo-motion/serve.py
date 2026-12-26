"""
Local static development server with Cache-Control: no-store
Ensures immediate hot changes without browser caching.

Usage:
  python3 serve.py [port]
Default: http://127.0.0.1:5178
"""
import sys
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer

PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 5178

class NoCacheHandler(SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header('Cache-Control', 'no-store')
        super().end_headers()

    def log_message(self, *args):
        pass

if __name__ == '__main__':
    print(f'🚀 Serving Study Vault Motion Promo on http://127.0.0.1:{PORT}')
    print(f'   - Open http://127.0.0.1:{PORT}/index.html to view')
    print(f'   - Open http://127.0.0.1:{PORT}/index.html?debug=1 to scrub & inspect timeline')
    try:
        ThreadingHTTPServer(('127.0.0.1', PORT), NoCacheHandler).serve_forever()
    except KeyboardInterrupt:
        print('\nServer stopped.')

import http.server
import socketserver
import socket
import os
import sys
import qrcode

PORT = 8088
PROJECT_DIR = os.path.dirname(os.path.abspath(__file__))
APK_FILE = os.path.join(PROJECT_DIR, "build/app/outputs/flutter-apk/app-release.apk")
if not os.path.exists(APK_FILE):
    APK_FILE = os.path.join(PROJECT_DIR, "build/app/outputs/flutter-apk/app-debug.apk")

def get_ip():
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(('8.8.8.8', 1))
        IP = s.getsockname()[0]
    except Exception:
        IP = '127.0.0.1'
    finally:
        s.close()
    return IP

class APKHandler(http.server.BaseHTTPRequestHandler):
    def handle_apk(self, is_head=False):
        if not os.path.exists(APK_FILE):
            self.send_error(404, "APK file not found")
            return
        
        file_size = os.path.getsize(APK_FILE)
        self.send_response(200)
        self.send_header('Content-Type', 'application/vnd.android.package-archive')
        self.send_header('Content-Disposition', 'attachment; filename="StudyVault.apk"')
        self.send_header('Content-Length', str(file_size))
        self.send_header('Cache-Control', 'no-cache')
        self.end_headers()
        
        if not is_head:
            with open(APK_FILE, 'rb') as f:
                while chunk := f.read(64 * 1024):
                    self.wfile.write(chunk)

    def do_HEAD(self):
        if self.path in ('/download', '/study-vault.apk', '/app-release.apk'):
            self.handle_apk(is_head=True)
        else:
            self.send_response(200)
            self.send_header('Content-Type', 'text/html; charset=utf-8')
            self.end_headers()

    def do_GET(self):
        if self.path in ('/download', '/study-vault.apk', '/app-release.apk'):
            self.handle_apk(is_head=False)
            return
        
        apk_found = os.path.exists(APK_FILE)
        size_mb = f"{os.path.getsize(APK_FILE) / (1024*1024):.1f} MB" if apk_found else "N/A"
        
        html = f"""<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Download Study Vault APK</title>
  <style>
    body {{
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif;
      background: #0B0F17;
      color: #E2E8F0;
      margin: 0;
      padding: 24px;
      display: flex;
      flex-direction: column;
      align-items: center;
      min-height: 100vh;
      box-sizing: border-box;
      justify-content: center;
    }}
    .card {{
      background: #151D2A;
      border: 1px solid #1E293B;
      border-radius: 20px;
      padding: 32px;
      max-width: 440px;
      width: 100%;
      text-align: center;
      box-shadow: 0 10px 25px rgba(0,0,0,0.5);
    }}
    .icon {{
      width: 72px;
      height: 72px;
      background: linear-gradient(135deg, #3B82F6, #1D4ED8);
      border-radius: 18px;
      display: inline-flex;
      align-items: center;
      justify-content: center;
      margin-bottom: 20px;
      font-size: 32px;
    }}
    h1 {{
      margin: 0 0 8px 0;
      font-size: 24px;
      color: #F8FAFC;
    }}
    p.subtitle {{
      color: #94A3B8;
      font-size: 14px;
      margin: 0 0 24px 0;
    }}
    .badge {{
      display: inline-block;
      padding: 6px 14px;
      border-radius: 9999px;
      font-size: 13px;
      font-weight: 600;
      background: rgba(59, 130, 246, 0.2);
      color: #60A5FA;
      margin-bottom: 24px;
    }}
    .btn {{
      display: block;
      background: linear-gradient(135deg, #2563EB, #1D4ED8);
      color: white;
      text-decoration: none;
      padding: 16px 24px;
      border-radius: 12px;
      font-weight: 600;
      font-size: 17px;
      transition: transform 0.1s ease;
      box-shadow: 0 4px 12px rgba(37, 99, 235, 0.4);
    }}
    .btn:active {{
      transform: scale(0.98);
    }}
    .instructions {{
      margin-top: 24px;
      text-align: left;
      background: #0B0F17;
      border-radius: 12px;
      padding: 16px;
      font-size: 13px;
      color: #94A3B8;
      line-height: 1.6;
    }}
    .instructions ol {{
      margin: 0;
      padding-left: 20px;
    }}
    .instructions li {{
      margin-bottom: 6px;
    }}
  </style>
</head>
<body>
  <div class="card">
    <div class="icon">📚</div>
    <h1>Study Vault</h1>
    <p class="subtitle">Complete Academic Hub (Flutter + Supabase)</p>
    <div class="badge">Release Build • {size_mb}</div>
    <a class="btn" href="/download">⬇️ Download StudyVault.apk</a>
    <div class="instructions">
      <strong>Installation Steps:</strong>
      <ol>
        <li>Tap <b>Download StudyVault.apk</b> above.</li>
        <li>Once downloaded, open the APK file.</li>
        <li>Tap <b>Install</b> (if prompted, allow unknown app installs for your browser).</li>
        <li>Launch <b>Study Vault</b> and start studying!</li>
      </ol>
    </div>
  </div>
</body>
</html>
"""
        self.send_response(200)
        self.send_header('Content-Type', 'text/html; charset=utf-8')
        self.send_header('Content-Length', str(len(html.encode('utf-8'))))
        self.end_headers()
        self.wfile.write(html.encode('utf-8'))

def generate_qr_image(url):
    img = qrcode.make(url)
    img_path = os.path.join(PROJECT_DIR, "apk_qr.png")
    img.save(img_path)
    return img_path

class ReusableTCPServer(socketserver.TCPServer):
    allow_reuse_address = True

if __name__ == "__main__":
    ip = get_ip()
    url = f"http://{ip}:{PORT}"
    download_url = f"{url}/download"
    img_path = generate_qr_image(url)
    
    print("=" * 60)
    print("🚀 STUDY VAULT APK DISTRIBUTION SERVER RUNNING")
    print("=" * 60)
    print(f"📡 Web Download Page: {url}")
    print(f"📦 Direct APK Link:   {download_url}")
    print(f"🖼️ QR Image Saved:    {img_path}")
    print("=" * 60)
    print("Scan this QR code with your phone camera or QR scanner:")
    print("-" * 60)
    qr = qrcode.QRCode()
    qr.add_data(url)
    qr.print_ascii(invert=True)
    print("-" * 60)
    print("Make sure your mobile phone is connected to the same Wi-Fi.")
    print("=" * 60)
    sys.stdout.flush()

    with ReusableTCPServer(("", PORT), APKHandler) as httpd:
        httpd.serve_forever()

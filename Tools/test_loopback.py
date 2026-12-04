#!/usr/bin/env python3
"""Test-only loopback HTTP and TLS servers. No account or external network."""
import gzip
import http.server
import pathlib
import ssl
import struct
import subprocess
import sys
import tempfile
import threading
import time
import zlib
from collections import Counter
from contextlib import contextmanager

def chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag+data) & 0xffffffff)

PNG = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 1, 1, 8, 2, 0, 0, 0))
       + chunk(b"IDAT", zlib.compress(b"\x00\xff\x00\x00")) + chunk(b"IEND", b""))
seen = Counter()
violations = []
lock = threading.Lock()

class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, *_):
        pass
    def do_GET(self):
        with lock:
            seen[self.path] += 1
            if self.headers.get("Cookie") or self.headers.get("Authorization"):
                violations.append("unexpected credentials")
            if self.headers.get("Accept-Encoding", "").strip().lower() != "identity":
                violations.append("unexpected encoding")
        p = self.path
        try:
            if p == "/delay":
                time.sleep(4)
            if p == "/redirect":
                self.send_response(302)
                self.send_header("Location", "/must-not-follow")
                self.send_header("Content-Length", "0")
                self.end_headers()
                return
            status = 206 if p == "/partial" else 403 if p == "/denied" else 200
            body = b"not a PNG" if p == "/corrupt" else PNG
            if p == "/encoded":
                body = gzip.compress(PNG)
            if p == "/slow":
                body = b"x" * (512 * 1024)
            if p in ("/large", "/chunked-large"):
                body = b"x" * (1024*1024+65536)
            elif p == "/exact-limit":
                body = b"x" * (1024*1024)
            self.send_response(status)
            self.send_header("Content-Type", "image/png")
            if p in ("/chunked-large", "/chunked-ok"):
                self.send_header("Transfer-Encoding", "chunked")
            else:
                self.send_header("Content-Length", str(len(body) + (4096 if p == "/cut" else 0)))
            if p == "/partial":
                self.send_header("Content-Range", f"bytes 0-{len(body)-1}/{len(body)+1}")
            if p == "/encoded":
                self.send_header("Content-Encoding", "gzip")
            if p == "/ok":
                self.send_header("Set-Cookie", "fixture=never-send; Path=/")
            if p == "/cut":
                self.send_header("Connection", "close")
                self.close_connection = True
            self.end_headers()
            if p in ("/chunked-large", "/chunked-ok"):
                for offset in range(0, len(body), 8192):
                    block = body[offset:offset+8192]
                    self.wfile.write(f"{len(block):x}\r\n".encode() + block + b"\r\n")
                    self.wfile.flush()
                    time.sleep(0.002)
                self.wfile.write(b"0\r\n\r\n")
                self.wfile.flush()
            elif p == "/slow":
                for offset in range(0, len(body), 8192):
                    self.wfile.write(body[offset:offset+8192])
                    self.wfile.flush()
                    time.sleep(0.08)
            else:
                self.wfile.write(body)
                self.wfile.flush()
        except (BrokenPipeError, ConnectionResetError):
            pass

@contextmanager
def endpoint(tls=None):
    with http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
        if tls:
            server.socket = tls.wrap_socket(server.socket, server_side=True)
        server.daemon_threads = True
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            yield f"{'https' if tls else 'http'}://127.0.0.1:{server.server_port}"
        finally:
            server.shutdown()
            thread.join(timeout=5)

def untrusted_certificate(directory):
    key, cert, config = (directory / name for name in ("loopback.key", "loopback.pem", "openssl.cnf"))
    config.write_text("[req]\nprompt=no\ndistinguished_name=dn\nx509_extensions=ext\n"
                      "[dn]\nCN=127.0.0.1\n[ext]\nsubjectAltName=IP:127.0.0.1\n", encoding="ascii")
    subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-sha256", "-nodes", "-days", "1",
                    "-config", str(config), "-keyout", str(key), "-out", str(cert)],
                   check=True, timeout=15, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain(cert, key)
    return context

def main():
    if len(sys.argv) != 2:
        raise SystemExit("usage: test_loopback.py compiled-fixture")
    with tempfile.TemporaryDirectory(prefix="aresvk-loopback-") as temporary:
        tls = untrusted_certificate(pathlib.Path(temporary))
        with endpoint() as http, endpoint(tls) as https:
            subprocess.run([sys.argv[1], http, https], check=True, timeout=110)
    assert seen["/ok"] == 2, seen
    for p in ("/corrupt","/partial","/redirect","/denied","/encoded","/cut","/slow","/large","/chunked-large","/exact-limit","/chunked-ok"):
        assert seen[p] >= 1, (p, seen)
    assert seen["/must-not-follow"] == 0, seen
    assert seen["/delay"] >= 2 and seen["/concurrent-ok"] == 2, seen
    assert seen["/untrusted-tls"] == 0, seen
    assert not violations, violations
    print("PASS: loopback server observed identity requests, no credentials and no redirect follow")

if __name__ == "__main__":
    main()

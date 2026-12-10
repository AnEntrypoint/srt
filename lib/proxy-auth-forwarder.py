#!/usr/bin/env python3
import base64
import os
import socket
import socketserver
import sys
import threading
import urllib.parse

UPSTREAM = None
AUTH = b""


def parse_proxy(proxy):
    parts = urllib.parse.urlsplit(proxy)
    host = parts.hostname or "127.0.0.1"
    if host == "localhost" or host.endswith(".localhost"):
        host = "127.0.0.1"
    port = parts.port or 3128
    user = urllib.parse.unquote(parts.username or "")
    password = urllib.parse.unquote(parts.password or "")
    token = base64.b64encode(f"{user}:{password}".encode()).decode()
    return (host, port), f"Proxy-Authorization: Basic {token}\r\n".encode()


def pump(src, dst):
    try:
        while True:
            data = src.recv(65536)
            if not data:
                break
            dst.sendall(data)
    except OSError:
        pass
    finally:
        try:
            dst.shutdown(socket.SHUT_WR)
        except OSError:
            pass


def read_head(sock):
    buf = b""
    while b"\r\n\r\n" not in buf:
        chunk = sock.recv(65536)
        if not chunk:
            raise ConnectionError("upstream closed before the response head")
        buf += chunk
        if len(buf) > 1048576:
            raise ConnectionError("upstream response head too large")
    return buf


def open_upstream(payload, attempts=4):
    last = None
    for _ in range(attempts):
        upstream = None
        try:
            upstream = socket.create_connection(UPSTREAM, timeout=30)
            upstream.sendall(payload)
            head = read_head(upstream)
            parts = head.split(b" ", 2)
            if len(parts) >= 2 and parts[1] == b"502":
                raise ConnectionError("upstream answered 502")
            upstream.settimeout(120)
            return upstream, head
        except OSError as err:
            last = err
            if upstream is not None:
                upstream.close()
    raise last


def loopback_target(request_line):
    parts = request_line.split(b" ")
    if len(parts) < 2:
        return None
    method = parts[0].upper()
    target = parts[1].decode("latin-1")
    if method == b"CONNECT":
        authority = target
    else:
        authority = urllib.parse.urlsplit(target).netloc
    if not authority:
        return None
    host, sep, port = authority.rpartition(":")
    if not sep:
        host, port = authority, "80"
    host = host.strip("[]")
    if host in ("localhost", "127.0.0.1", "::1") or host.endswith(".localhost"):
        return host, int(port)
    return None


class Handler(socketserver.BaseRequestHandler):
    def serve_direct(self, target, request_line, buf, rest):
        upstream = socket.create_connection(target, timeout=30)
        upstream.settimeout(120)
        if request_line.split(b" ", 1)[0].upper() == b"CONNECT":
            self.request.sendall(b"HTTP/1.1 200 Connection Established\r\n\r\n")
            if rest:
                upstream.sendall(rest)
        else:
            upstream.sendall(buf)
        back = threading.Thread(target=pump, args=(upstream, self.request), daemon=True)
        back.start()
        pump(self.request, upstream)
        back.join(timeout=120)
        upstream.close()

    def handle(self):
        try:
            self.run_tunnel()
        except Exception:
            import traceback
            traceback.print_exc()

    def run_tunnel(self):
        self.request.settimeout(120)
        buf = b""
        while b"\r\n\r\n" not in buf:
            chunk = self.request.recv(65536)
            if not chunk:
                return
            buf += chunk
            if len(buf) > 1048576:
                return
        head, rest = buf.split(b"\r\n\r\n", 1)
        lines = head.split(b"\r\n")
        request_line = lines[0]
        loop = loopback_target(request_line)
        if loop is not None:
            self.serve_direct(loop, request_line, buf, rest)
            return
        method = request_line.split(b" ", 1)[0].upper()
        headers = [
            line
            for line in lines[1:]
            if line and not line.lower().startswith(b"proxy-authorization:")
        ]
        if method != b"CONNECT" and not any(
            line.lower().startswith(b"connection:") for line in headers
        ):
            headers.append(b"Connection: close")
        payload = b"\r\n".join([request_line] + headers) + b"\r\n" + AUTH + b"\r\n" + rest
        upstream, head = open_upstream(payload)
        self.request.sendall(head)
        back = threading.Thread(target=pump, args=(upstream, self.request), daemon=True)
        back.start()
        pump(self.request, upstream)
        back.join(timeout=120)


class Server(socketserver.ThreadingTCPServer):
    allow_reuse_address = True
    daemon_threads = True


def main():
    global UPSTREAM, AUTH
    proxy = sys.argv[1] if len(sys.argv) > 1 else ""
    port = int(sys.argv[2]) if len(sys.argv) > 2 else 3129
    if not proxy:
        proxy = os.environ.get("HTTP_PROXY") or os.environ.get("http_proxy") or ""
    if not proxy:
        print("proxy-auth-forwarder: no proxy url", file=sys.stderr)
        return 1
    UPSTREAM, AUTH = parse_proxy(proxy)
    with Server(("127.0.0.1", port), Handler) as server:
        server.serve_forever()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

#!/usr/bin/env python3
"""XY-WFUSB OTA gate: serve firmware; 304 if client already on latest.tag."""
from __future__ import annotations

import http.server
import os
import pathlib
import urllib.parse

ROOT = pathlib.Path(os.environ.get("WFUSB_OTA_ROOT", "/home/ubuntu/wfusb-ota"))
HOST = os.environ.get("WFUSB_OTA_HOST", "127.0.0.1")
PORT = int(os.environ.get("WFUSB_OTA_PORT", "8091"))


class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(ROOT), **kwargs)

    def log_message(self, fmt: str, *args) -> None:
        sys_stderr = __import__("sys").stderr
        print("[%s] %s" % (self.log_date_time_string(), fmt % args), file=sys_stderr, flush=True)

    def _client_ip(self) -> str:
        return (
            self.headers.get("X-Real-IP")
            or self.headers.get("X-Forwarded-For", "").split(",")[0].strip()
            or (self.client_address[0] if self.client_address else "?")
        )

    def do_GET(self) -> None:
        parsed = urllib.parse.urlparse(self.path)
        rel = urllib.parse.unquote(parsed.path).lstrip("/")
        if ".." in rel.split("/"):
            self.send_error(400, "bad path")
            return

        tag_path = ROOT / "latest.tag"
        latest = tag_path.read_text(encoding="utf-8").strip() if tag_path.is_file() else ""
        client_ver = self.headers.get("x-ESP8266-version", "") or ""

        # Version gate only for the main firmware artifact
        if rel.endswith(".bin.gz") and latest and latest in client_ver:
            self.send_response(304, "Not Modified")
            self.send_header("Connection", "close")
            self.end_headers()
            print(
                "304 %s ip=%s client=%r latest=%r" % (rel, self._client_ip(), client_ver, latest),
                flush=True,
            )
            return

        target = ROOT / rel
        if not target.is_file():
            self.send_error(404, "missing")
            return

        data = target.read_bytes()
        ctype = "application/octet-stream" if rel.endswith((".bin", ".bin.gz")) else "text/plain"
        self.send_response(200)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Connection", "close")
        self.end_headers()
        self.wfile.write(data)
        print(
            "200 %s bytes=%d ip=%s client=%r latest=%r" % (rel, len(data), self._client_ip(), client_ver, latest),
            flush=True,
        )


def main() -> None:
    http.server.ThreadingHTTPServer.allow_reuse_address = True
    srv = http.server.ThreadingHTTPServer((HOST, PORT), Handler)
    print("wfusb-ota gate on %s:%d root=%s" % (HOST, PORT, ROOT), flush=True)
    srv.serve_forever()


if __name__ == "__main__":
    main()

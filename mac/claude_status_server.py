#!/usr/bin/env python3
"""Serves Claude status to the Claude Summary iPhone app over your Wi-Fi.

GET /status  (header  Authorization: Bearer <token>)  -> status JSON
The token lives in ~/.claude-widget/token and is built into the iPhone app.
"""
import hmac
import json
import os
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

HOME = os.path.expanduser("~")
DIR = os.path.join(HOME, ".claude-widget")
STATUS = os.path.join(DIR, "status.json")
PORT = int(os.environ.get("CLAUDE_WIDGET_PORT", "47830"))
TOKEN = open(os.path.join(DIR, "token")).read().strip()
EMPTY = {"version": 2, "updated": 0, "sessions": [], "active_count": 0, "today": {}, "limits": {}, "history": [], "tasks": []}


class Handler(BaseHTTPRequestHandler):
    server_version = "ClaudeStatus/1"

    def _send(self, code, body):
        data = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        auth = self.headers.get("Authorization", "")
        if not hmac.compare_digest(auth, "Bearer " + TOKEN):
            return self._send(401, {"error": "unauthorized"})
        if self.path.split("?")[0] != "/status":
            return self._send(404, {"error": "not found"})
        try:
            with open(STATUS) as f:
                body = json.load(f)
        except Exception:
            body = dict(EMPTY)
        body["server_time"] = time.time()
        self._send(200, body)

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()

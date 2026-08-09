"""Local, in-memory API simulator for the sanitized broker-deposit project."""

from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import hashlib
import json


class Handler(BaseHTTPRequestHandler):
    seen: dict[str, dict] = {}

    def do_POST(self):  # noqa: N802
        if self.path != "/operations":
            self.send_error(404)
            return
        length = int(self.headers.get("Content-Length", "0"))
        body = json.loads(self.rfile.read(length) or b"{}")
        key = self.headers.get("Idempotency-Key", "missing")
        if key not in self.seen:
            digest = hashlib.sha256(key.encode()).hexdigest()[:12]
            self.seen[key] = {
                "status": "SUCCESS",
                "resourceId": f"demo-{digest}",
                "operationType": body.get("operationType"),
            }
        payload = json.dumps(self.seen[key]).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)

    def log_message(self, format, *args):
        return


if __name__ == "__main__":
    server = ThreadingHTTPServer(("127.0.0.1", 8765), Handler)
    print("Mock API listening on http://127.0.0.1:8765")
    server.serve_forever()

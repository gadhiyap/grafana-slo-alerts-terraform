import os
import random
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

SERVICE = os.environ.get("SERVICE_NAME", "demo-shop")

lock = threading.Lock()
# Both codes start at 0 so the error series exists before the first failure.
requests_total = {200: 0, 500: 0}
failure_rate = 0.0


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        path = urlparse(self.path).path
        if path == "/checkout":
            code = 500 if random.random() < failure_rate else 200
            with lock:
                requests_total[code] += 1
            self.reply(code, "ok\n" if code == 200 else "error\n")
        elif path == "/metrics":
            self.reply(200, render_metrics())
        elif path == "/healthz":
            self.reply(200, "ok\n")
        else:
            self.reply(404, "not found\n")

    def do_POST(self):
        global failure_rate
        url = urlparse(self.path)
        if url.path != "/fail":
            return self.reply(404, "not found\n")
        try:
            rate = float(parse_qs(url.query)["rate"][0])
        except (KeyError, ValueError):
            return self.reply(400, "usage: POST /fail?rate=0.5\n")
        if not 0 <= rate <= 1:
            return self.reply(400, "rate must be between 0 and 1\n")
        failure_rate = rate
        self.reply(200, f"failure rate is now {rate:.0%}\n")

    def reply(self, code, body):
        data = body.encode()
        self.send_response(code)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass


def render_metrics():
    with lock:
        counts = dict(requests_total)
    lines = [
        "# HELP http_requests_total Requests handled, by status code.",
        "# TYPE http_requests_total counter",
    ]
    for code, count in counts.items():
        lines.append(f'http_requests_total{{service="{SERVICE}",code="{code}"}} {count}')
    return "\n".join(lines) + "\n"


if __name__ == "__main__":
    ThreadingHTTPServer(("", 8080), Handler).serve_forever()

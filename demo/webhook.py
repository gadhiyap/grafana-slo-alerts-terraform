import json
from datetime import datetime
from http.server import BaseHTTPRequestHandler, HTTPServer


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        self.send_response(200)
        self.send_header("Content-Length", "0")
        self.end_headers()
        now = datetime.now().strftime("%H:%M:%S")
        for alert in json.loads(body).get("alerts", []):
            labels, notes = alert["labels"], alert["annotations"]
            print(
                f"{now} {alert['status'].upper()} [{labels.get('severity')}] {labels.get('alertname')}\n"
                f"  {notes.get('summary')}\n"
                f"  {notes.get('description')}\n"
                f"  runbook: {notes.get('runbook_url')}",
                flush=True,
            )

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    HTTPServer(("", 8081), Handler).serve_forever()

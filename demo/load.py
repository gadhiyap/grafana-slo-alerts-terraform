import os
import time
import urllib.error
import urllib.request

URL = os.environ.get("TARGET_URL", "http://demo:8080/checkout")
INTERVAL = 1 / float(os.environ.get("REQUESTS_PER_SECOND", "10"))

while True:
    try:
        urllib.request.urlopen(URL, timeout=2).close()
    except urllib.error.HTTPError:
        pass
    except OSError as err:
        print(f"cannot reach {URL}: {err}", flush=True)
        time.sleep(1)
    time.sleep(INTERVAL)

"""Upload a signed Android App Bundle using a short-lived Google Play OAuth token."""
import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path

PACKAGE = "com.thahabi.dawai"
BASE = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications/" + PACKAGE
UPLOAD = "https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/" + PACKAGE
TOKEN = os.environ["PLAY_TOKEN"]
TRACK = os.environ["PLAY_TRACK"]
if TRACK not in {"internal", "production"}:
    raise SystemExit("Invalid publishing track")

def request(method, url, data=None, content_type="application/json"):
    if isinstance(data, dict):
        data = json.dumps(data).encode()
    req = urllib.request.Request(url, data=data, method=method, headers={
        "Authorization": "Bearer " + TOKEN,
        "Content-Type": content_type,
    })
    try:
        with urllib.request.urlopen(req, timeout=180) as response:
            raw = response.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as exc:
        raise RuntimeError(f"Google Play HTTP {exc.code}: {exc.read().decode(errors='replace')}") from None

bundle = Path(sys.argv[1])
if not bundle.is_file():
    raise SystemExit("Signed AAB missing")
edit_id = request("POST", BASE + "/edits", {})["id"]
edit = BASE + "/edits/" + edit_id
try:
    result = request("POST", UPLOAD + "/edits/" + edit_id + "/bundles?uploadType=media",
                     bundle.read_bytes(), "application/octet-stream")
    version = str(result["versionCode"])
    request("PUT", edit + "/tracks/" + TRACK, {
        "track": TRACK,
        "releases": [{"versionCodes": [version], "status": "completed"}],
    })
    request("POST", edit + ":validate", {})
    request("POST", edit + ":commit", {})
    print(f"Submitted version {version} to {TRACK}; availability depends on Google Play.")
except Exception:
    try:
        request("DELETE", edit)
    except Exception:
        pass
    raise

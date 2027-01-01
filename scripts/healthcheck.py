#!/usr/bin/env python3
"""Only report healthy when Basalt reports a loaded model."""
import json
import os
import sys
import urllib.request

try:
    with open(os.environ.get("BASALT_CONFIG", "/etc/basalt/config.json"), encoding="utf-8") as f:
        port = json.load(f).get("server", {}).get("port", 8080)
    with open(os.environ.get("BASALT_KEY_FILE", "/run/secrets/basalt_api_key"), encoding="utf-8") as f:
        key = f.read().strip()
    request = urllib.request.Request(
        f"http://127.0.0.1:{port}/health", headers={"Authorization": f"Bearer {key}"}
    )
    with urllib.request.urlopen(request, timeout=5) as response:
        sys.exit(0 if json.load(response).get("loaded") is True else 1)
except (OSError, ValueError, KeyError):
    sys.exit(1)

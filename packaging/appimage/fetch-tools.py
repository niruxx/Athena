#!/usr/bin/env python3
"""Downloads the build tools in tools.json, checking each before it can run.

Pin numbered releases only: a "continuous" one is replaced upstream, and then
its checksum no longer matches.
"""
import hashlib
import json
import pathlib
import sys
import urllib.request

tools = json.loads((pathlib.Path(__file__).parent / "tools.json").read_text())
folder = pathlib.Path(sys.argv[1])
folder.mkdir(parents=True, exist_ok=True)
for name, tool in tools.items():
    with urllib.request.urlopen(tool["url"], timeout=120) as response:
        data = response.read()
    if hashlib.sha256(data).hexdigest() != tool["sha256"]:
        raise SystemExit(f"{name}: the checksum doesn't match tools.json")
    (folder / name).write_bytes(data)
    (folder / name).chmod(0o755)

"""Talking to a Tab5 over Wi-Fi: the device's dev server on port 7531.

Turn the dev server on from the Tab5's command palette ("Developer: toggle
Wi-Fi dev server") or its console (`devsrv on`); the status bar shows a
6-digit code for `tab5 pair`. Standard library only.
"""
import array
import json
import os
import re
import socket
import struct
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import zlib

PORT = 7531
CONF = os.path.expanduser("~/.config/tab5/device.json")
LEGACY_CONF = os.path.expanduser("~/.config/tbctl.json")     # tab5os tools/tbctl


def load_conf():
    for path in (CONF, LEGACY_CONF):
        try:
            with open(path) as f:
                return json.load(f)
        except (OSError, ValueError):
            continue
    return {}


def save_conf(c):
    os.makedirs(os.path.dirname(CONF), exist_ok=True)
    fd = os.open(CONF, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as f:
        json.dump(c, f)


def env_host():
    return os.environ.get("TAB5_HOST") or os.environ.get("TBCTL_HOST")


def resolve(host):
    """IPv4 only: macOS waits ~5 s for an AAAA answer a .local name never gets."""
    try:
        return socket.getaddrinfo(host, PORT, socket.AF_INET, socket.SOCK_STREAM)[0][4][0]
    except OSError:
        return host


class Device:
    def __init__(self, host=None, token=None):
        c = load_conf()
        self.name = host or env_host() or c.get("host")
        self.token = c.get("token", "") if token is None else token
        if not self.name:
            sys.exit("no device: run `tab5 pair <code> --host <name>.local` first")
        self.host = resolve(self.name)

    def req(self, method, path, data=None, params=None, timeout=15, raw=False):
        url = f"http://{self.host}:{PORT}{path}"
        if params:
            url += "?" + urllib.parse.urlencode(params)
        r = urllib.request.Request(url, data=data, method=method)
        if self.token:
            r.add_header("X-TB-Token", self.token)
        try:
            with urllib.request.urlopen(r, timeout=timeout) as resp:
                body = resp.read()
                return (body, resp.headers) if raw else body.decode(errors="replace")
        except urllib.error.HTTPError as e:
            msg = e.read().decode(errors="replace").strip()
            if e.code in (401, 403):
                msg += " (pair again: `tab5 pair <code>`)"
            raise SystemExit(f"{e.code}: {msg}")
        except urllib.error.URLError as e:
            raise SystemExit(f"can't reach {self.name} ({self.host}:{PORT}): {e.reason}. "
                             "Is the dev server on and the Tab5 on this network?")

    # ---- helpers ----------------------------------------------------------------------------

    def packages(self):
        """{id: (version, name, dir)} from /apps (lines `PKG id version 'name' dir`)."""
        out = {}
        for line in self.req("GET", "/apps").splitlines():
            m = re.match(r"PKG (\S+) (\S+) '(.*)' (\S+)$", line)
            if m:
                out.setdefault(m.group(1), (m.group(2), m.group(3), m.group(4)))
        return out

    def running(self):
        return [ln.split()[1] for ln in self.req("GET", "/apps").splitlines() if ln.startswith("APP ")]

    def ls(self, path):
        """[(is_dir, size, name)], or None if the folder doesn't exist."""
        try:
            text = self.req("GET", "/ls", params={"path": path})
        except SystemExit as e:
            if str(e).startswith("404"):
                return None
            raise
        out = []
        for line in text.splitlines():
            kind, size, name = line.split(" ", 2)
            out.append((kind == "d", int(size), name))
        return out

    def walk(self, path):
        """Every file under path, relative, '/'-separated."""
        out = []
        for is_dir, _, name in self.ls(path) or []:
            if is_dir:
                out += [f"{name}/{r}" for r in self.walk(f"{path}/{name}")]
            else:
                out.append(name)
        return out

    def logs_since(self, since):
        head, _, body = self.req("GET", "/logs", params={"since": since}).partition("\n")
        return int(head), body

    def log_cursor(self):
        return self.logs_since(1 << 31)[0]


def pair(host, code):
    dev = Device(host, token="")
    token = dev.req("POST", "/pair", code.encode()).strip()
    save_conf({"host": host, "token": token})


# ---- app dev loop -----------------------------------------------------------------------

def local_files(folder):
    from .package import package_files
    return {rel: os.stat(os.path.join(folder, rel)).st_mtime_ns for rel in package_files(folder)}


def install_dir(app_id):
    return f"/sd/apps/{app_id}"


def push(dev, folder, app_id, only=None, prune=False):
    """Copy the app's files to /sd/apps/<id>. prune: delete device files that
    no longer exist locally. Returns (local file times, names pushed, removed)."""
    dest = install_dir(app_id)
    files = local_files(folder)
    names = sorted(files if only is None else only)
    for rel in names:
        with open(os.path.join(folder, rel), "rb") as f:
            dev.req("PUT", "/fs", f.read(), {"path": f"{dest}/{rel}"})
    removed = []
    if prune:
        for rel in dev.walk(dest):
            if rel not in files:
                dev.req("DELETE", "/fs", params={"path": f"{dest}/{rel}"})
                removed.append(rel)
    return files, names, removed


def launch(dev, app_id):
    return dev.req("POST", "/app", b"", {"op": "run", "id": app_id}, timeout=20).strip()


def shadowed_by(dev, app_id):
    """The folder the device actually loads app_id from, if it isn't ours."""
    pkg = dev.packages().get(app_id)
    if pkg and pkg[2].rstrip("/") != install_dir(app_id):
        return pkg[2]
    return None


def selfcheck(dev, app_id, command="selfcheck", timeout=300, out=print):
    """Run the app's self-check command and follow the log to its DONE line.
    Returns (verdict, steps) with verdict "PASS", "FAIL" or None (timed out)."""
    since = dev.log_cursor()
    r = dev.req("POST", "/app", b"", {"op": "cmd", "id": app_id, "cmd": command}).strip()
    if not r.startswith("OK"):
        sys.exit(f"{app_id}: {r}")
    pat = re.compile(r"SELFCHECK (\S+) (\S+) (PASS|FAIL|SKIP)\b ?(.*)")
    deadline = time.time() + timeout
    steps, verdict, buf = [], None, ""
    while time.time() < deadline and verdict is None:
        since, body = dev.logs_since(since)
        buf += body
        lines = buf.split("\n")
        buf = lines.pop()
        for line in lines:
            m = pat.search(line)
            if not m or m.group(1) != app_id:
                continue
            if m.group(2) == "DONE":
                verdict = m.group(3)
            else:
                steps.append((m.group(2), m.group(3), m.group(4).strip()))
                out(f"{m.group(3):4}  {m.group(2):20} {m.group(4).strip()}")
        time.sleep(0.2)
    return verdict, steps


def png_rgb565(px, w, h, path):
    lut = [bytes((((v >> 11) & 31) * 255 // 31, ((v >> 5) & 63) * 255 // 63, (v & 31) * 255 // 31))
           for v in range(65536)]
    vals = array.array("H", px)
    if sys.byteorder != "little":
        vals.byteswap()
    rows = bytearray()
    for y in range(h):
        rows.append(0)
        rows += b"".join(map(lut.__getitem__, vals[y * w:(y + 1) * w]))

    def chunk(t, d):
        c = struct.pack(">I", len(d)) + t + d
        return c + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)

    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        f.write(chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)))
        f.write(chunk(b"IDAT", zlib.compress(bytes(rows), 6)))
        f.write(chunk(b"IEND", b""))


def screenshot(dev, out, step=1):
    body, hdr = dev.req("GET", "/shot", params={"step": step}, raw=True, timeout=30)
    w, h = int(hdr["X-Width"]), int(hdr["X-Height"])
    if len(body) != w * h * 2:
        sys.exit(f"short screenshot: {len(body)} of {w * h * 2} bytes")
    png_rgb565(body, w, h, out)
    return w, h

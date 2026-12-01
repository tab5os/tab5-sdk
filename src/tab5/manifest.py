"""manifest.toml: load it and check it the way the device will read it.

The limits mirror the firmware (tab5os tb_script/include/tb_script.h, tb_pkg.c):
fields longer than these are cut short on the device without a word, so here
they are errors.
"""
import os
import re
import shutil
import subprocess
import tomllib
from dataclasses import dataclass, field

MAX_ID, MAX_NAME, MAX_VERSION, MAX_ENTRY = 63, 39, 15, 31
MAX_CMDS, MAX_CMD_ID, MAX_CMD_TITLE, MAX_CMD_KEYS = 8, 23, 47, 23
MAX_PERMS, MAX_PERM_LEN, MAX_TRIGGERS, MAX_MEMORY_MB = 16, 31, 4, 12
MAX_ARRAY, MAX_ARRAY_STR = 24, 31          # any array: entries kept, bytes per entry
MAX_HANDLERS, MAX_HANDLER_EXT, MAX_HANDLER_CMD, MAX_HANDLER_TITLE = 3, 94, 15, 23
MAX_ICON, ICON_TEXT_CHARS = 11, 3

TOP_KEYS = {"id", "name", "version", "entry", "memory_mb", "permissions", "background",
            "summary", "api", "min_os", "orientation", "icon", "color"}
TABLES = {"commands", "service", "handlers"}
HANDLER_KEYS = {"ext", "command", "title"}

# Launcher icon names (tab5os tb_shell_home.c k_symbol_names); anything else is shown as text.
ICON_NAMES = {"audio", "video", "list", "power", "settings", "home", "download", "drive", "refresh", "image",
              "tint", "play", "eye", "warning", "shuffle", "folder", "upload", "call", "mail", "charge", "bell",
              "keyboard", "gps", "location", "file", "wifi", "battery", "usb", "bluetooth", "trash", "edit", "sd",
              "loop", "copy", "save", "bars"}
COLOR_RE = re.compile(r"^#[0-9A-Fa-f]{6}$")
EXT_RE = re.compile(r"^[a-z0-9_+-]+$")

# Permissions (API level 1).
SILENT = {"net", "notify", "power.lock"}
ASKED = {"background", "camera", "microphone", "usb.host", "usb.device", "location.wifi",
         "wifi.ap", "wifi.espnow", "wifi.csi", "ble", "ble.peripheral", "ble.hid", "rs485"}
DEV_EVERY_RUN = {"wifi.monitor", "wifi.tx", "ble.hci", "usb.raw"}   # developer mode, asked every run
DEV_MODE = {"native"}                                              # tb.ext, developer mode only
BUILT_IN_ONLY = {"system", "files", "wifi.manage"}
PATTERNS = [
    (re.compile(r"storage:[a-z][a-z0-9_]*$"), "asked"),
    (re.compile(r"gpio:(porta|bus|ext|stamp)$"), "asked"),
    (re.compile(r"i2c:(porta|sys|kbd)$"), "asked"),
    (re.compile(r"uart:(bus|debug|porta)$"), "asked"),
    (re.compile(r"spi:bus$"), "asked"),
    (re.compile(r"usb\.raw:[0-9a-f]{4}:[0-9a-f]{4}$"), "dev"),
]

# Modules only the built-in apps may load. (tb.apps is open to every app since API level 2 for
# opening files; its other functions still need `system`.)
BUILT_IN_MODULES = {"tb.settings", "tb.term", "tb.files", "tb.bridge"}

ID_RE = re.compile(r"^[A-Za-z0-9._-]+$")
TRIGGER_RE = re.compile(r"^(timer:\d+[smh]|gpio:(porta|bus|ext|stamp)\.G\d+(:(rising|falling|both))?)$")
REQUIRE_RE = re.compile(r"""require\s*\(?\s*["']([A-Za-z0-9_.]+)["']""")


@dataclass
class Report:
    errors: list = field(default_factory=list)
    warnings: list = field(default_factory=list)

    def err(self, msg):
        self.errors.append(msg)

    def warn(self, msg):
        self.warnings.append(msg)


def load(folder):
    """The parsed manifest, or raises SystemExit with a readable message."""
    path = os.path.join(folder, "manifest.toml")
    try:
        with open(path, "rb") as f:
            return tomllib.load(f)
    except FileNotFoundError:
        raise SystemExit(f"{folder}: no manifest.toml (is this an app folder?)")
    except tomllib.TOMLDecodeError as e:
        raise SystemExit(f"{path}: {e}")


def permission_kind(p):
    """'silent', 'asked', 'dev', 'built-in', or None for an unknown permission."""
    if p in SILENT:
        return "silent"
    if p in ASKED:
        return "asked"
    if p in DEV_EVERY_RUN or p in DEV_MODE:
        return "dev"
    if p in BUILT_IN_ONLY:
        return "built-in"
    for rx, kind in PATTERNS:
        if rx.match(p):
            return kind
    return None


def _str(rep, m, key, limit, required=True, where="manifest"):
    v = m.get(key)
    if v is None:
        if required:
            rep.err(f"{where}: `{key}` is missing")
        return None
    if not isinstance(v, str):
        rep.err(f"{where}: `{key}` must be a string")
        return None
    if len(v.encode()) > limit:
        rep.err(f"{where}: `{key}` is {len(v.encode())} bytes; the device keeps {limit}")
    return v


def _read(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        return f.read()


def lua_files(folder):
    for root, dirs, files in os.walk(folder):
        dirs[:] = [d for d in dirs if not d.startswith(".") and d not in ("dist", "node_modules")]
        for n in files:
            if n.endswith(".lua"):
                yield os.path.join(root, n)


def check(folder, known_modules=()):
    """Check an app folder. Returns (manifest, Report)."""
    rep = Report()
    m = load(folder)

    for k, v in m.items():
        if isinstance(v, (dict, list)) and k in TABLES:
            continue
        if k not in TOP_KEYS:
            rep.warn(f"manifest: unknown key `{k}` (the device ignores it)")

    app_id = _str(rep, m, "id", MAX_ID)
    if app_id and not ID_RE.match(app_id):
        rep.err("manifest: `id` may only hold letters, digits and . _ -")
    if app_id and app_id.startswith("com.tab5os."):
        rep.warn("manifest: `com.tab5os.*` ids are for first-party apps; a built-in app with the same id "
                 "shadows yours, and the app index will refuse it")
    _str(rep, m, "name", MAX_NAME)
    version = _str(rep, m, "version", MAX_VERSION)
    if version and not re.match(r"^\d+(\.\d+){0,2}([-+][0-9A-Za-z.-]+)?$", version):
        rep.warn(f"manifest: `version` {version!r} isn't MAJOR.MINOR.PATCH")
    entry = _str(rep, m, "entry", MAX_ENTRY, required=False) or "main.lua"
    if not entry.endswith(".lua"):
        rep.err(f"manifest: `entry` {entry!r} must be a .lua file (the device skips the package otherwise)")
    elif not os.path.isfile(os.path.join(folder, entry)):
        rep.err(f"manifest: `entry` {entry!r} doesn't exist")

    api = m.get("api", 1)
    if not isinstance(api, int) or api < 1:
        rep.err("manifest: `api` must be a whole number, 1 or more")
    else:
        from . import API_LEVEL
        if api > API_LEVEL:
            rep.warn(f"manifest: `api = {api}` is newer than this SDK knows ({API_LEVEL}); update tab5-sdk")

    mem = m.get("memory_mb", 2)
    if not isinstance(mem, (int, float)) or mem <= 0:
        rep.err("manifest: `memory_mb` must be a positive number")
    elif mem > MAX_MEMORY_MB:
        rep.err(f"manifest: `memory_mb` {mem} is over the cap of {MAX_MEMORY_MB} (the device lowers it)")

    if "background" in m and not isinstance(m["background"], bool):
        rep.err("manifest: `background` must be true or false")

    icon = _str(rep, m, "icon", MAX_ICON, required=False)
    if icon and icon not in ICON_NAMES and len(icon) > ICON_TEXT_CHARS:
        rep.warn(f"manifest: `icon` {icon!r} isn't an icon name, so it's shown as text and only "
                 f"{ICON_TEXT_CHARS} characters fit (names: {', '.join(sorted(ICON_NAMES))})")
    color = m.get("color")
    if color is not None and not (isinstance(color, str) and COLOR_RE.match(color)):
        rep.err(f"manifest: `color` {color!r} must be \"#rrggbb\" (the device ignores or misreads anything else)")

    perms = m.get("permissions", [])
    if not isinstance(perms, list) or not all(isinstance(p, str) for p in perms):
        rep.err("manifest: `permissions` must be a list of strings")
        perms = []
    if len(perms) > MAX_PERMS:
        rep.err(f"manifest: {len(perms)} permissions; the device keeps the first {MAX_PERMS} "
                f"and drops {', '.join(perms[MAX_PERMS:])}")
    for p in perms:
        if len(p) > MAX_PERM_LEN:
            rep.err(f"permission `{p}`: longer than {MAX_PERM_LEN} bytes (the device cuts it)")
        kind = permission_kind(p)
        if kind is None:
            rep.err(f"permission `{p}`: unknown")
        elif kind == "built-in":
            rep.err(f"permission `{p}`: only built-in apps may hold it; an installed app is refused")
        elif kind == "dev":
            rep.warn(f"permission `{p}`: needs developer mode on the device")

    cmds = m.get("commands", [])
    if not isinstance(cmds, list):
        rep.err("manifest: use [[commands]] (an array of tables)")
        cmds = []
    if len(cmds) > MAX_CMDS:
        rep.err(f"manifest: {len(cmds)} commands; the device keeps the first {MAX_CMDS}")
    seen = set()
    for i, c in enumerate(cmds, 1):
        where = f"commands[{i}]"
        cid = _str(rep, c, "id", MAX_CMD_ID, where=where)
        _str(rep, c, "title", MAX_CMD_TITLE, where=where)
        _str(rep, c, "keys", MAX_CMD_KEYS, required=False, where=where)
        if cid in seen:
            rep.err(f"{where}: duplicate id {cid!r}")
        seen.add(cid)

    _check_handlers(m, rep, folder)

    svc = m.get("service")
    if svc is not None:
        if not isinstance(svc, dict):
            rep.err("manifest: `service` must be a table ([service])")
        else:
            se = _str(rep, svc, "entry", MAX_ENTRY, where="service")
            if se and not os.path.isfile(os.path.join(folder, se)):
                rep.err(f"service: `entry` {se!r} doesn't exist")
            start = svc.get("start", "on_trigger")
            if start not in ("boot", "on_trigger"):
                rep.err("service: `start` must be \"boot\" or \"on_trigger\"")
            trig = svc.get("triggers", [])
            if len(trig) > MAX_TRIGGERS:
                rep.err(f"service: {len(trig)} triggers; the device keeps the first {MAX_TRIGGERS}")
            for t in trig:
                if not isinstance(t, str) or not TRIGGER_RE.match(t):
                    rep.err(f"service: trigger {t!r} isn't timer:<n>s|m|h or gpio:<port>.G<n>[:edge]")
                elif t.startswith("gpio:") and f"gpio:{t[5:].split('.')[0]}" not in perms:
                    rep.warn(f"service: trigger {t!r} without the matching gpio: permission")

    _check_lua(folder, rep, set(known_modules))
    return m, rep


def _check_handlers(m, rep, folder):
    hs = m.get("handlers", [])
    if not isinstance(hs, list) or not all(isinstance(h, dict) for h in hs):
        rep.err("manifest: use [[handlers]] (an array of tables)")
        return
    if len(hs) > MAX_HANDLERS:
        rep.err(f"manifest: {len(hs)} handlers; the device keeps the first {MAX_HANDLERS}")
    for i, h in enumerate(hs, 1):
        where = f"handlers[{i}]"
        for k in h:
            if k not in HANDLER_KEYS:
                rep.warn(f"{where}: unknown key `{k}` (the device ignores it)")
        _str(rep, h, "command", MAX_HANDLER_CMD, required=False, where=where)
        _str(rep, h, "title", MAX_HANDLER_TITLE, required=False, where=where)
        ext = h.get("ext")
        if ext is None:
            rep.err(f"{where}: `ext` is missing; the device refuses the whole manifest")
            continue
        if isinstance(ext, str):
            ext = [ext]
        if not isinstance(ext, list) or not all(isinstance(e, str) for e in ext):
            rep.err(f"{where}: `ext` must be a list of strings")
            continue
        if len(ext) > MAX_ARRAY:
            rep.err(f"{where}: {len(ext)} extensions; the device keeps the first {MAX_ARRAY}")
            ext = ext[:MAX_ARRAY]
        used, dropped, kept = 0, [], 0
        for e in ext:
            if len(e.encode()) > MAX_ARRAY_STR:
                rep.err(f"{where}: extension {e!r} is longer than {MAX_ARRAY_STR} bytes (the device cuts it)")
            n = e[1:] if e.startswith(".") else e
            n = n.lower()
            if not n:
                rep.warn(f"{where}: empty extension {e!r} (ignored)")
                continue
            if n != "*" and not EXT_RE.match(n):
                rep.warn(f"{where}: extension {e!r} has characters a file extension can't match")
            if used + len(n.encode()) + 1 > MAX_HANDLER_EXT:
                dropped.append(e)
                continue
            used += len(n.encode()) + 1
            kept += 1
        if dropped:
            rep.err(f"{where}: `ext` is over {MAX_HANDLER_EXT} bytes (one comma after each); "
                    f"the device drops {', '.join(dropped)}")
        if not kept:
            rep.err(f"{where}: `ext` has no extensions; the device refuses the whole manifest")
    if hs and not any("on_command" in _read(p) for p in lua_files(folder)):
        rep.warn("manifest: [[handlers]] without an `on_command` function: opened files arrive as on_command(command, path)")


def _check_lua(folder, rep, known):
    luac = shutil.which("luac5.4") or shutil.which("luac")
    files = sorted(lua_files(folder))
    for path in files:
        rel = os.path.relpath(path, folder)
        with open(path, encoding="utf-8", errors="replace") as f:
            src = f.read()
        for mod in REQUIRE_RE.findall(src):
            if mod in BUILT_IN_MODULES:
                rep.err(f"{rel}: require \"{mod}\" is for built-in apps only")
            elif mod.startswith("tb."):
                if known and mod not in known:
                    rep.warn(f"{rel}: require \"{mod}\": not a module this SDK knows")
            elif not os.path.isfile(os.path.join(folder, mod.replace(".", os.sep) + ".lua")):
                rep.err(f"{rel}: require \"{mod}\": no {mod.replace('.', '/')}.lua in the app")
        if luac:
            r = subprocess.run([luac, "-p", path], capture_output=True, text=True)
            if r.returncode:
                rep.err(r.stderr.strip().replace(path, rel))
    if not luac and files:
        rep.warn("no `luac` on PATH, so Lua syntax wasn't checked (install Lua 5.4 to get it)")

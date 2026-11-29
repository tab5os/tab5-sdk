"""App projects: `tab5 new`, and the editor types each project keeps in .tab5/."""
import json
import os
import re
import shutil
import sys

from . import API_LEVEL, __version__

DATA = os.path.join(os.path.dirname(__file__), "data")
TYPES_SRC = os.path.join(DATA, "types")
TEMPLATE = os.path.join(DATA, "template")
# Template files whose names can't be dotfiles in the package (hatch skips those).
RENAME = {"gitignore": ".gitignore", "tab5ignore": ".tab5ignore"}

LUARC = {
    "$schema": "https://raw.githubusercontent.com/LuaLS/vscode-lua/master/setting/schema.json",
    "runtime.version": "Lua 5.4",
    "runtime.builtin": {"io": "disable", "debug": "disable", "package": "disable"},
    "workspace.library": ["${workspaceFolder}/.tab5/types"],
    "workspace.checkThirdParty": False,
    "diagnostics.globals": ["on_command", "on_suspend", "on_resume", "on_trigger"],
}


def known_modules():
    """'tb.x' for every module the bundled types describe."""
    root = os.path.join(TYPES_SRC, "tb")
    if not os.path.isdir(root):
        return set()
    return {"tb." + n[:-4] for n in os.listdir(root) if n.endswith(".lua")}


def sync_types(folder, force=False):
    """Copy the SDK's types into <folder>/.tab5/types when they're missing or
    from another SDK version. Returns True if it copied."""
    dest = os.path.join(folder, ".tab5", "types")
    stamp = os.path.join(folder, ".tab5", "sdk-version")
    try:
        with open(stamp) as f:
            current = f.read().strip() == __version__
    except FileNotFoundError:
        current = False
    if current and os.path.isdir(dest) and not force:
        return False
    if not os.path.isdir(TYPES_SRC):
        sys.exit(f"this tab5-sdk install has no types ({TYPES_SRC}); reinstall it")
    shutil.rmtree(dest, ignore_errors=True)
    shutil.copytree(TYPES_SRC, dest)
    with open(stamp, "w") as f:
        f.write(__version__ + "\n")
    luarc = os.path.join(folder, ".luarc.json")
    if not os.path.exists(luarc):
        write_luarc(luarc)
    return True


def write_luarc(path):
    with open(path, "w") as f:
        json.dump(LUARC, f, indent=2)
        f.write("\n")


def default_name(word):
    last = word.rsplit(".", 1)[-1]
    return re.sub(r"[_-]+", " ", last).strip().title() or "My App"


def new(folder, app_id, name=None):
    if os.path.exists(folder) and os.listdir(folder):
        sys.exit(f"{folder} exists and isn't empty")
    if not re.match(r"^[A-Za-z0-9._-]+$", app_id) or len(app_id) > 63:
        sys.exit(f"bad id {app_id!r}: letters, digits and . _ - only, at most 63 (like com.yourname.app)")
    name = name or default_name(os.path.basename(os.path.abspath(folder)))
    if len(name.encode()) > 39:
        sys.exit("name: at most 39 bytes")
    os.makedirs(folder, exist_ok=True)
    subst = {"{{id}}": app_id, "{{name}}": name, "{{api}}": str(API_LEVEL)}
    for n in sorted(os.listdir(TEMPLATE)):
        with open(os.path.join(TEMPLATE, n)) as f:
            text = f.read()
        for k, v in subst.items():
            text = text.replace(k, v)
        with open(os.path.join(folder, RENAME.get(n, n)), "w") as f:
            f.write(text)
    write_luarc(os.path.join(folder, ".luarc.json"))
    sync_types(folder, force=True)
    return name

"""tab5: build, run, test, package and sign Tab5OS apps."""
import argparse
import os
import sys
import time

from . import API_LEVEL, __version__, device, manifest, package, project

EPILOG = """\
start a project:   tab5 new my-app --id com.yourname.myapp
pair a Tab5 once:  tab5 pair 123456 --host tab5-xxxx.local   (code from the Tab5 status bar)
develop:           tab5 run --watch     tab5 logs -f     tab5 repl
ship:              tab5 check && tab5 pack && tab5 sign
"""


# ---- project commands ----------------------------------------------------------------------

def app_dir(a):
    d = os.path.abspath(getattr(a, "dir", None) or ".")
    if not os.path.isfile(os.path.join(d, "manifest.toml")):
        sys.exit(f"{d}: no manifest.toml (run this in an app folder, or pass the folder)")
    return d


def cmd_new(a):
    app_id = a.id or "com.example." + "".join(c for c in os.path.basename(os.path.abspath(a.dir)).lower()
                                              if c.isalnum() or c in "_-")
    name = project.new(a.dir, app_id, a.name)
    print(f"created {a.dir}: {name} ({app_id})")
    print(f"next:  cd {a.dir} && tab5 check && tab5 run --watch")


def run_check(d, quiet=False):
    project.sync_types(d)
    m, rep = manifest.check(d, project.known_modules())
    for w in rep.warnings:
        print(f"warning: {w}")
    for e in rep.errors:
        print(f"error: {e}")
    if not quiet or rep.errors:
        n = len(rep.errors)
        print(f"{m.get('id', '?')} {m.get('version', '?')}: "
              f"{'OK' if not n else f'{n} error(s)'}, {len(rep.warnings)} warning(s)")
    return m, rep


def cmd_check(a):
    _, rep = run_check(app_dir(a))
    sys.exit(1 if rep.errors or (a.strict and rep.warnings) else 0)


def cmd_types(a):
    d = app_dir(a)
    project.sync_types(d, force=True)
    print(f"{d}/.tab5/types: tb.* types for API level {API_LEVEL} (tab5-sdk {__version__})")


def cmd_pack(a):
    d = app_dir(a)
    m, rep = run_check(d, quiet=True)
    if rep.errors and not a.force:
        sys.exit("not packing: fix the errors above (or --force)")
    out = a.output or os.path.join(d, "dist", f"{m['id']}-{m['version']}.tba")
    files = package.pack(d, out)
    print(f"{os.path.relpath(out)}: {len(files)} file(s), {os.path.getsize(out)} bytes")


def latest_tba(d):
    dist = os.path.join(d, "dist")
    tbas = [os.path.join(dist, n) for n in os.listdir(dist)] if os.path.isdir(dist) else []
    tbas = [p for p in tbas if p.endswith(".tba")]
    if not tbas:
        sys.exit("no dist/*.tba: run `tab5 pack` first, or pass the file")
    return max(tbas, key=os.path.getmtime)


def cmd_sign(a):
    tba = a.file or latest_tba(os.getcwd())
    sig, pub = package.sign(tba, a.key)
    print(f"{os.path.relpath(sig)}: signed with key '{a.key}' ({package.fingerprint(pub)})")


def cmd_verify(a):
    pub = bytes.fromhex(a.pub) if a.pub else None
    h = package.verify(a.file, a.sig, pub, a.key)
    print(f"OK {h['name']} {h['version']}, {h['payload_len']} bytes, signed "
          f"{time.strftime('%Y-%m-%d %H:%M', time.localtime(h['created']))}")


def cmd_keygen(a):
    path, pub = package.keygen(a.name)
    print(f"wrote {path} (keep it private and backed up; it proves your updates are yours)")
    print(f"public key  {pub.hex()}")
    print(f"fingerprint {package.fingerprint(pub)}")


def cmd_pubkey(a):
    pub = package.pub_bytes(package.load_key(a.key))
    print(f"public key  {pub.hex()}")
    print(f"fingerprint {package.fingerprint(pub)}")


# ---- device commands ----------------------------------------------------------------------

def cmd_pair(a):
    host = a.host or device.env_host() or device.load_conf().get("host")
    if not host:
        sys.exit("pair needs --host <name>.local (the Tab5 console's `devsrv` shows it)")
    device.pair(host, a.code)
    print(f"paired with {host}")


def warn_shadow(dev, app_id):
    other = device.shadowed_by(dev, app_id)
    if not other:
        return
    why = ("a built-in app with this id always wins over /sd/apps; use your own id"
           if other.startswith("/sys/") else f"remove the other copy: tab5 rm {other} -r")
    print(f"warning: the Tab5 runs {app_id} from {other}, not {device.install_dir(app_id)} ({why})")


def cmd_run(a):
    d = app_dir(a)
    m, rep = run_check(d, quiet=True)
    if rep.errors and not a.force:
        sys.exit("not running: fix the errors above (or --force)")
    dev = device.Device(a.host)
    app_id = m["id"]
    t0 = time.time()
    files, names, removed = device.push(dev, d, app_id, prune=True)
    r = device.launch(dev, app_id)
    extra = f", removed {len(removed)} stale" if removed else ""
    print(f"pushed {len(names)} file(s){extra} to {device.install_dir(app_id)}, {app_id}: {r}, "
          f"{1000 * (time.time() - t0):.0f} ms")
    warn_shadow(dev, app_id)
    if not a.watch:
        return
    print("watching for changes (Ctrl+C to stop)")
    try:
        while True:
            time.sleep(0.15)
            now = device.local_files(d)
            if now == files:
                continue
            time.sleep(0.05)                    # let the editor finish writing
            now = device.local_files(d)
            changed = [k for k, v in now.items() if files.get(k) != v]
            gone = [k for k in files if k not in now]
            t0 = time.time()
            device.push(dev, d, app_id, only=changed, prune=bool(gone))
            r = device.launch(dev, app_id)
            files = now
            print(f"{time.strftime('%H:%M:%S')} {', '.join(changed + [g + ' (deleted)' for g in gone])} "
                  f"-> reloaded in {1000 * (time.time() - t0):.0f} ms ({r})")
    except KeyboardInterrupt:
        pass


def target_id(a):
    if getattr(a, "id", None):
        return a.id
    return manifest.load(app_dir(a))["id"]


def cmd_test(a):
    dev = device.Device(a.host)
    if a.id:
        app_id = a.id
    else:
        d = app_dir(a)
        app_id = manifest.load(d)["id"]
        if not a.no_push:
            device.push(dev, d, app_id, prune=True)
            device.launch(dev, app_id)
            warn_shadow(dev, app_id)
    verdict, steps = device.selfcheck(dev, app_id, a.command, a.timeout)
    if verdict is None:
        sys.exit(f"{app_id}: no `SELFCHECK {app_id} DONE` line within {a.timeout} s "
                 "(does on_command handle it and call sc:done()?)")
    fails = sum(1 for s in steps if s[1] == "FAIL")
    skips = sum(1 for s in steps if s[1] == "SKIP")
    print(f"{app_id}: {verdict} ({len(steps)} steps, {fails} failed, {skips} skipped)")
    sys.exit(0 if verdict == "PASS" else 1)


def cmd_logs(a):
    dev = device.Device(a.host)
    since = dev.log_cursor() if a.follow else 0
    if not a.follow:
        sys.stdout.write(dev.logs_since(0)[1])
        return
    try:
        while True:
            since, body = dev.logs_since(since)
            sys.stdout.write(body)
            sys.stdout.flush()
            time.sleep(0.2)
    except KeyboardInterrupt:
        pass


def cmd_repl(a):
    dev = device.Device(a.host)
    app_id = target_id(a)
    print(f"Lua inside {app_id}; expressions print their value. Ctrl+D to quit.")
    while True:
        try:
            line = input(f"{app_id}> ")
        except (EOFError, KeyboardInterrupt):
            print()
            return
        if line.strip():
            print(dev.req("POST", "/eval", line.encode(), {"id": app_id}).rstrip("\n"))


def cmd_eval(a):
    dev = device.Device(a.host)
    print(dev.req("POST", "/eval", a.code.encode(), {"id": a.id}).rstrip("\n"))


def cmd_stop(a):
    dev = device.Device(a.host)
    print(dev.req("POST", "/app", b"", {"op": "stop", "id": target_id(a)}).strip())


def cmd_shot(a):
    dev = device.Device(a.host)
    out = a.out or time.strftime("tab5-%Y%m%d-%H%M%S.png")
    w, h = device.screenshot(dev, out, a.step)
    print(f"{out}: {w}x{h}")


def cmd_info(a):
    dev = device.Device(a.host)
    print(dev.req("GET", "/info").strip())


def cmd_apps(a):
    dev = device.Device(a.host)
    running = set(dev.running())
    for app_id, (ver, name, d) in sorted(dev.packages().items()):
        print(f"{'*' if app_id in running else ' '} {app_id:36} {ver:10} {d}")


def cmd_ls(a):
    dev = device.Device(a.host)
    ents = dev.ls(a.path)
    if ents is None:
        sys.exit(f"{a.path}: not found")
    for is_dir, size, name in ents:
        print(f"{'d' if is_dir else '-'} {size:>10} {name}")


def cmd_cat(a):
    dev = device.Device(a.host)
    body, _ = dev.req("GET", "/fs", params={"path": a.path}, raw=True, timeout=60)
    sys.stdout.buffer.write(body)


def cmd_get(a):
    dev = device.Device(a.host)
    body, _ = dev.req("GET", "/fs", params={"path": a.path}, raw=True, timeout=60)
    out = a.out or os.path.basename(a.path)
    with open(out, "wb") as f:
        f.write(body)
    print(f"{out}: {len(body)} bytes")


def cmd_put(a):
    dev = device.Device(a.host)
    with open(a.local, "rb") as f:
        print(dev.req("PUT", "/fs", f.read(), {"path": a.path}, timeout=60).strip())


def cmd_rm(a):
    dev = device.Device(a.host)
    paths = [f"{a.path}/{r}" for r in dev.walk(a.path)] if a.recursive else [a.path]
    for p in paths:
        dev.req("DELETE", "/fs", params={"path": p})
    print(f"removed {len(paths)} file(s)")


def cmd_install(a):
    """Copy a package to the SD card for App Manager's Install (Ctrl+I)."""
    dev = device.Device(a.host)
    tba = a.file or latest_tba(os.getcwd())
    names = [tba] + ([tba + ".sig"] if os.path.exists(tba + ".sig") else [])
    for p in names:
        with open(p, "rb") as f:
            dev.req("PUT", "/fs", f.read(), {"path": f"/sd/{os.path.basename(p)}"}, timeout=60)
    print(f"copied {', '.join(os.path.basename(p) for p in names)} to the SD card; "
          "install it on the Tab5 with App Manager > Install (Ctrl+I)")


# ---- argument parsing -----------------------------------------------------------------------

def main(argv=None):
    p = argparse.ArgumentParser(prog="tab5", description=__doc__, epilog=EPILOG,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--version", action="version", version=f"tab5-sdk {__version__} (API level {API_LEVEL})")
    p.add_argument("--host", help="Tab5 host name or IP (default: the paired one; or $TAB5_HOST)")
    sub = p.add_subparsers(dest="cmd", required=True, metavar="COMMAND")

    def add(name, fn, help, dir_arg=False):
        s = sub.add_parser(name, help=help, description=help)
        s.set_defaults(fn=fn)
        if dir_arg:
            s.add_argument("dir", nargs="?", help="app folder (default: here)")
        return s

    s = add("new", cmd_new, "create an app project")
    s.add_argument("dir")
    s.add_argument("--id", help="app id, like com.yourname.myapp (default: com.example.<folder>)")
    s.add_argument("--name", help="display name (default: from the id)")
    s = add("check", cmd_check, "check the manifest, permissions and Lua", dir_arg=True)
    s.add_argument("--strict", action="store_true", help="warnings fail too")
    add("types", cmd_types, "refresh the editor types in .tab5/types", dir_arg=True)
    s = add("pack", cmd_pack, "build dist/<id>-<version>.tba", dir_arg=True)
    s.add_argument("-o", "--output")
    s.add_argument("--force", action="store_true", help="pack even with check errors")
    s = add("sign", cmd_sign, "sign a package (default: the newest dist/*.tba)")
    s.add_argument("file", nargs="?")
    s.add_argument("--key", default="developer", help="key name in ~/.config/tab5/keys (default: developer)")
    s = add("verify", cmd_verify, "check a package's signature")
    s.add_argument("file")
    s.add_argument("sig", nargs="?")
    s.add_argument("--pub", help="public key in hex (default: your --key)")
    s.add_argument("--key", default="developer")
    s = add("keygen", cmd_keygen, "make a signing key")
    s.add_argument("--name", default="developer")
    s = add("pubkey", cmd_pubkey, "print a key's public half and fingerprint")
    s.add_argument("--key", default="developer")

    s = add("pair", cmd_pair, "pair with a Tab5 (code from its status bar)")
    s.add_argument("code")
    s = add("run", cmd_run, "push the app to the Tab5 and launch it", dir_arg=True)
    s.add_argument("--watch", "-w", action="store_true", help="push and relaunch on every save")
    s.add_argument("--force", action="store_true", help="run even with check errors")
    s = add("test", cmd_test, "push, launch and run the app's selfcheck command", dir_arg=True)
    s.add_argument("--id", help="test an app already on the Tab5 instead")
    s.add_argument("--command", default="selfcheck")
    s.add_argument("--timeout", type=int, default=300)
    s.add_argument("--no-push", action="store_true")
    s = add("logs", cmd_logs, "print the console log (app print() output too)")
    s.add_argument("-f", "--follow", action="store_true")
    s = add("repl", cmd_repl, "Lua prompt inside the running app", dir_arg=True)
    s.add_argument("--id")
    s = add("eval", cmd_eval, "run one Lua snippet inside a running app")
    s.add_argument("id")
    s.add_argument("code")
    s = add("stop", cmd_stop, "stop the app", dir_arg=True)
    s.add_argument("--id")
    s = add("shot", cmd_shot, "screenshot to PNG")
    s.add_argument("out", nargs="?")
    s.add_argument("--step", type=int, default=1, help="take every Nth pixel")
    add("info", cmd_info, "device info")
    add("apps", cmd_apps, "installed packages (* = running) and where they load from")
    s = add("install", cmd_install, "copy a .tba (and .sig) to the SD card for App Manager")
    s.add_argument("file", nargs="?")
    for name, fn, help in (("ls", cmd_ls, "list a folder on the Tab5 (/sd/... or /data/...)"),
                           ("cat", cmd_cat, "print a file from the Tab5")):
        s = add(name, fn, help)
        s.add_argument("path")
    s = add("get", cmd_get, "download a file from the Tab5")
    s.add_argument("path")
    s.add_argument("out", nargs="?")
    s = add("put", cmd_put, "upload a file to the Tab5")
    s.add_argument("local")
    s.add_argument("path")
    s = add("rm", cmd_rm, "delete a file on the Tab5")
    s.add_argument("path")
    s.add_argument("-r", "--recursive", action="store_true", help="every file under a folder")

    a = p.parse_args(argv)
    a.fn(a)


if __name__ == "__main__":
    main()

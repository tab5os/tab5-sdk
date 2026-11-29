"""Packages (.tba) and their detached signatures (.tba.sig).

The signature is the Tab5OS TBS1 header (tab5os tb_update/tb_update.h,
tools/tbsign.py), so the device reads what this writes:
  magic "TBS1", kind u8, key_id u8, hdr_len u16 = 256, payload_len u32,
  flags u32, sha256[32], name[64], version[32], created u64, reserved[40],
  sig[64] = Ed25519 over bytes [0, 192).
For a package, name is the app id and version the manifest's version.
"""
import fnmatch
import hashlib
import os
import struct
import sys
import time
import zipfile

KEY_DIR = os.path.expanduser(os.environ.get("TAB5_KEY_DIR", "~/.config/tab5/keys"))
KIND = {"firmware": 1, "package": 2, "index": 3, "c6": 4}
MAGIC, HDR_LEN, SIGNED_LEN = b"TBS1", 256, 192

# Never packed: version control, build output, editor and SDK droppings.
ALWAYS_SKIP = [".*", "*~", "*.tba", "*.sig", "dist", "__pycache__"]


def _crypto():
    try:
        from cryptography.hazmat.primitives.asymmetric import ed25519
        from cryptography.hazmat.primitives import serialization
    except ImportError:
        sys.exit("signing needs the `cryptography` package (pip install cryptography)")
    return ed25519, serialization


def key_path(name):
    return os.path.join(KEY_DIR, f"{name}.key")


def load_key(name):
    ed25519, _ = _crypto()
    path = name if os.sep in name else key_path(name)
    try:
        with open(path, "rb") as f:
            seed = f.read()
    except FileNotFoundError:
        sys.exit(f"no key {path}: make one with `tab5 keygen`")
    if len(seed) != 32:
        sys.exit(f"{path}: expected a 32-byte Ed25519 seed")
    return ed25519.Ed25519PrivateKey.from_private_bytes(seed)


def pub_bytes(key):
    _, ser = _crypto()
    return key.public_key().public_bytes(ser.Encoding.Raw, ser.PublicFormat.Raw)


def fingerprint(pub):
    return hashlib.sha256(pub).hexdigest()[:16]


def keygen(name):
    ed25519, ser = _crypto()
    path = key_path(name)
    if os.path.exists(path):
        sys.exit(f"{path} exists; not overwriting")
    os.makedirs(KEY_DIR, mode=0o700, exist_ok=True)
    k = ed25519.Ed25519PrivateKey.generate()
    seed = k.private_bytes(ser.Encoding.Raw, ser.PrivateFormat.Raw, ser.NoEncryption())
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(fd, "wb") as f:
        f.write(seed)
    return path, pub_bytes(k)


def _ignore_patterns(folder):
    pats = list(ALWAYS_SKIP)
    try:
        with open(os.path.join(folder, ".tab5ignore")) as f:
            pats += [ln.strip().rstrip("/") for ln in f if ln.strip() and not ln.startswith("#")]
    except FileNotFoundError:
        pass
    return pats


def package_files(folder):
    """Relative paths that go into the package, sorted."""
    pats = _ignore_patterns(folder)

    def skip(rel, name):
        return any(fnmatch.fnmatch(name, p) or fnmatch.fnmatch(rel, p) for p in pats)

    out = []
    for root, dirs, files in os.walk(folder):
        rroot = os.path.relpath(root, folder)
        dirs[:] = sorted(d for d in dirs if not skip(os.path.normpath(os.path.join(rroot, d)), d))
        for n in sorted(files):
            rel = os.path.normpath(os.path.join(rroot, n))
            if not skip(rel, n):
                out.append(rel.replace(os.sep, "/"))
    return sorted(out)


def pack(folder, out):
    files = package_files(folder)
    if "manifest.toml" not in files:
        sys.exit(f"{folder}: no manifest.toml")
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for rel in files:
            # A fixed timestamp keeps the package byte-for-byte reproducible.
            zi = zipfile.ZipInfo(rel, date_time=(2020, 1, 1, 0, 0, 0))
            zi.compress_type = zipfile.ZIP_DEFLATED
            zi.external_attr = 0o644 << 16
            with open(os.path.join(folder, rel), "rb") as f:
                z.writestr(zi, f.read())
    return files


def make_header(key, kind, payload, name, version):
    pub = pub_bytes(key)
    body = struct.pack("<4sBBHII", MAGIC, kind, hashlib.sha256(pub).digest()[0], HDR_LEN, len(payload), 0)
    body += hashlib.sha256(payload).digest()
    body += name.encode()[:63].ljust(64, b"\0") + version.encode()[:31].ljust(32, b"\0")
    body += struct.pack("<Q", int(time.time())) + b"\0" * 40
    assert len(body) == SIGNED_LEN
    return body + key.sign(body)


def parse_header(h):
    if len(h) < HDR_LEN or h[:4] != MAGIC:
        raise ValueError("not a TBS1 signature")
    _, kind, kid, _, plen, _ = struct.unpack_from("<4sBBHII", h, 0)
    return dict(kind=kind, key_id=kid, payload_len=plen, sha256=h[16:48],
                name=h[48:112].rstrip(b"\0").decode(errors="replace"),
                version=h[112:144].rstrip(b"\0").decode(errors="replace"),
                created=struct.unpack_from("<Q", h, 144)[0],
                signed=h[:SIGNED_LEN], sig=h[SIGNED_LEN:HDR_LEN])


def tba_manifest(path):
    import tomllib
    with zipfile.ZipFile(path) as z:
        return tomllib.loads(z.read("manifest.toml").decode())


def sign(tba, key_name):
    m = tba_manifest(tba)
    with open(tba, "rb") as f:
        data = f.read()
    key = load_key(key_name)
    hdr = make_header(key, KIND["package"], data, m.get("id", ""), m.get("version", ""))
    with open(tba + ".sig", "wb") as f:
        f.write(hdr)
    return tba + ".sig", pub_bytes(key)


def verify(path, sig_path=None, pub=None, key_name=None):
    """Returns the header dict; raises SystemExit on any mismatch."""
    ed25519, _ = _crypto()
    from cryptography.exceptions import InvalidSignature
    with open(path, "rb") as f:
        data = f.read()
    with open(sig_path or path + ".sig", "rb") as f:
        h = parse_header(f.read())
    if pub is None:
        pub = pub_bytes(load_key(key_name or "developer"))
    try:
        ed25519.Ed25519PublicKey.from_public_bytes(pub).verify(h["sig"], h["signed"])
    except InvalidSignature:
        sys.exit(f"{path}: the signature doesn't match key {fingerprint(pub)}")
    if len(data) != h["payload_len"] or hashlib.sha256(data).digest() != h["sha256"]:
        sys.exit(f"{path}: the file changed after it was signed")
    return h

#!/usr/bin/env python3
"""Regenerate docs/api-reference.md from Tab5OS's docs/lua-apps.md.

    scripts/sync_docs.py ../tab5os/docs/lua-apps.md

The Tab5OS doc is written for OS developers: it points at firmware paths,
milestones (M5, M8...) and internal notes. This keeps the API content and
rewrites those parts for app developers. Review the diff before committing.
"""
import re
import sys

HEADER = """# Tab5OS app API reference

Every `tb.*` module, the manifest, paths, the runtime model and permissions. Generated from the Tab5OS
developer docs by `scripts/sync_docs.py`; start with [getting-started.md](getting-started.md) if you're new.
Modules and permissions marked **built-in apps only** can't be used by installed apps.
"""

TAIL = """## Packaging, signing and the dev loop

Use the `tab5` command from this SDK: `tab5 pack`, `tab5 sign`, `tab5 install`, `tab5 run --watch`,
`tab5 logs -f`, `tab5 repl`. See the [README](../README.md).

Packages install to `sd:/apps/` and replace an older version of the same app.

The REPL runs code on the app's own task between events. Expressions print their value; code that waits
(`timer.sleep`, dialogs) isn't allowed there.

**Safe mode** (after two failed boots, or chosen in recovery): only built-in apps launch, services don't
start, the last session isn't reopened, developer mode is suspended. The status bar shows SAFE MODE.
"""

EXAMPLES = {"anim", "hello", "svcdemo", "bgwork"}


def app_ref(m):
    name = m.group(1)
    return f"`examples/{name}`" if name in EXAMPLES else f"the `{name}` app"


def convert(src):
    lines = src.split("\n")
    # Drop the title and the dated provenance line; cut at the packaging section.
    body = "\n".join(lines[3:])
    body = body.split("\n## Packaging and signing", 1)[0].rstrip() + "\n"
    body = body.replace(
        "Bundled apps live in `firmware/sys/apps/` (packed into the read-only `/sys` image at build time); "
        "installed apps go in `/sd/apps/<folder>/`.",
        "Built-in apps live in the read-only `/sys` image; installed apps go in `/sd/apps/<folder>/`.")
    body = re.sub(r"`?firmware/sys/apps/([a-z0-9_]+)`?(?: \(([^)]*)\))?",
                  lambda m: app_ref(m) + (f" ({m.group(2)})" if m.group(2) else ""), body)
    body = re.sub(r"`?sys/apps/([a-z0-9_]+)`?", app_ref, body)
    body = re.sub(r" ?\((?:see )?learnings §\d+[^)]*\)", "", body)
    body = re.sub(r"\bDetails: \[dev-notes\.md\]\([^)]*\)[^.]*\.", "", body)
    # Milestone tags: "(M6, `system`)" -> "(`system`)", "(M8)" -> "".
    body = re.sub(r" ?\(M\d+(?:\.\d+)?(?: [a-z]+ stream)?(?:, ([^)]*))?\)",
                  lambda m: f" ({m.group(1)})" if m.group(1) else "", body)
    body = re.sub(r"\(M\d+(?:\.\d+)? additions, ", "(additions, ", body)
    body = re.sub(r"\bM\d+(?:\.\d+)? additions\b", "additions", body)
    body = re.sub(r"\b(?:plan )?M\d+(?:\.\d+)?: ", "", body)
    body = re.sub(r"\((`system`|`files`)\)", r"(\1, **built-in apps only**)", body)
    for a, b in (("**M6 widgets:**", "**More widgets:**"),
                 ("prints the M6 `SELFCHECK", "prints the `SELFCHECK"),
                 (" additions (usba stream)", " additions"),
                 ("built with `tools/ext/build.sh`; see `tools/ext/hello/`",
                  "built with the Tab5OS native-extension toolchain, not part of this SDK yet"),
                 (" now work (they were ignored before M6)", " work"),
                 (' (dev-notes "M8 ble" has the numbers)', "")):
        body = body.replace(a, b)
    return HEADER + "\n" + body + "\n" + TAIL


def main():
    src = sys.argv[1] if len(sys.argv) > 1 else "../tab5os/docs/lua-apps.md"
    with open(src, encoding="utf-8") as f:
        out = convert(f.read())
    with open("docs/api-reference.md", "w", encoding="utf-8") as f:
        f.write(out)
    left = sorted(set(re.findall(r"\bM\d+(?:\.\d+)?\b|firmware/|tools/|learnings|dev-notes", out)))
    print(f"wrote docs/api-reference.md ({len(out)} bytes)")
    if left:
        print("check by hand, still mentioned:", ", ".join(left))


if __name__ == "__main__":
    main()

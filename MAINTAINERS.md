# Maintaining the SDK

## Where things come from

| Here | Source | How |
|---|---|---|
| `src/tab5/data/types/` | The Tab5OS C bindings (`firmware/components/*/…_lua.c`) and `firmware/sys/lib/tb/*.lua` | Written by hand, checked against the code (Nov 29, 2026). **The SDK copy is now the authoritative one.** `tab5os/sdk/tb/*.d.lua` is older and less complete; replace it or point it here |
| `docs/api-reference.md` | `tab5os/docs/lua-apps.md` | `scripts/sync_docs.py ../tab5os/docs/lua-apps.md`, then review the diff |
| Manifest limits, permission names | `tab5os` `tb_script/include/tb_script.h`, `tb_pkg.c` (`tb_perm_*`), `tb_port` | `src/tab5/manifest.py`, by hand |
| Signature format (TBS1) | `tab5os` `tb_update.h`, `tools/tbsign.py` | `src/tab5/package.py`; `tbsign.py check` verifies its output |
| Dev server protocol | `tab5os` `tb_net/tb_devsrv.c` | `src/tab5/device.py` |

When a firmware release changes the app API:
1. Update the types, the manifest checks and the docs.
2. Bump `API_LEVEL` and `__version__` in `src/tab5/__init__.py`.
3. Run `python -m unittest discover -s tests` (with `PYTHONPATH=src`).
4. Tag the release.

## API levels

| Level | SDK | What changed |
|---|---|---|
| 1 | 0.1.0 | First release |
| 2 | 0.2.0 (Nov 29, 2026) | Window `on_resize` / `size()` / `compact()`; `split.left` / `.right` collapsing; `ui.image`; `ui.text{ellipsis}`; `field:set_placeholder`; dialogs with up to 8 buttons or `"Name\thint"` labels as a choice list; `tb.apps.open` / `open_with` / `choose` / `handlers` / `default` / `defaults` / `set_default` / `types` for every app (so `tb.apps` is no longer a built-in-only module in `manifest.py`); `on_command(id, arg)`; manifest `[[handlers]]`, `icon`, `color`; arrays of up to 24 entries. New stub `types/tb/apps.lua` (the open functions only) |

The firmware doesn't read `api` yet and has no `tb.sys.api()`: an app with `api = 2` still launches on older firmware and fails when it calls something new.

`tab5os/sdk/tb/*.d.lua` doesn't have the level 2 additions; its README now points here.

## Doc vs code: found while adding API level 2 (Nov 29, 2026)

The docs follow the code; these are places where the code is surprising or disagrees with its own comments.

1. **`apps.open(file, "com.tab5os.files")` doesn't reveal a file.** `l_open` (`tb_open.c`) refuses an explicit `id` unless that app handles the extension, and Files declares only `ext = ["folder"]`, so it returns `nil, "com.tab5os.files doesn't open pcap"`. Files' `reveal()` would select the file if it got there. Bus Inspector, BLE Explorer and Net Tools fall back to opening the folder. Fix: let `l_open` pass any path to Files (or give Files a `"*"` handler).
2. **`types()` comment in `tb_open.c`** says it returns a sorted `{{ext, ids}}` list; it returns an unsorted `{ext = {id, ...}}` map (the `apps.lua` comment is right).
3. **`open_with` / `choose` with no handler at all** return `nil, "cancelled"` / `nil`, the same as Esc. `open` says "no app opens .x files".
4. **`"<id> doesn't open <ext>"`** (open with an id) has no dot, unlike `set_default`'s "doesn't open .<ext> files".
5. **`ui.image{ path = }`** loads once the box has a size and drops the result, so a bad picture fails silently. The picture isn't refitted when the box resizes.
6. **`color`**: the parser only checks `#` + 6 characters; `"#zzzzzz"` becomes black (`strtoul`). `tab5 check` rejects non-hex.
7. **`icon`**: "up to 3 characters of text" isn't enforced: up to 11 bytes are shown. `tab5 check` warns past 3.
8. **Handler `ext`**: an extension that doesn't fit the 96-byte buffer is skipped and later shorter ones are still added (`continue`, not `break`). A 4th `[[handlers]]` table is ignored without a word. The missing-`ext` error reports the line of the end of the file.
9. **Window `on_resize`** reports the size of the window's content root (`tb_lua_ui.c` `post_window_size`), whose comment says both "content area" and "outer px of the window". `win:compact()` is false before the first resize (it assumes 1280).
10. **`tb_ui_widgets.c` mentions `ui.choose`** (the dialog's choice-list comment), which doesn't exist; the chooser is `tb.apps.choose`.

## Doc vs code: found while writing the types (Nov 29, 2026)

`tab5os/docs/lua-apps.md` disagrees with the firmware in these places. The types follow the code. Fix the doc, or the code, upstream, then re-run `sync_docs.py`.

1. **Networking blocks the app task.** `tb.net` and the http/ws/mqtt modules built on it loop on `select()` (`tb_net_lua.c` `wait_fd`). They don't yield, so the app's other handlers stall. The doc says handlers wait while others run. `docs/getting-started.md` already says it blocks.
2. **Permission prompts block the app task.** `sys.permission()`, and the first use of an asked permission, hold it on a semaphore (`tb_app.c` ~1063).
3. **Not every `tb.net` function checks `net`.** `net.sha1`, `b64enc`, `b64dec` and `random` never do (`tb_net_lua.c` ~942–1040), but the doc says all four network modules need it.
4. **MQTT QoS 2** skips PUBREC/PUBREL (`mqtt.lua` ~194–213). Also, `on_message` only fires inside `poll()`.
5. **Undocumented public functions:**
   - `sys.notify` (needs `notify`), `ui.notify`
   - canvas `snapshot()`
   - `http.parse_url`
   - `audio.tags(path)`, stream `info()`
   - `usbdev.status()`
   - `camera.still(path, {res=…})` options, `camera.record{audio=true}`
6. **Defaults that differ from the doc:**
   - `camera.record` `gop` defaults to 0, not 30.
   - `wifi.csi` `max_rate` and `monitor` `snaplen` are passed as 0 by the binding (the C layer may apply the documented defaults).
7. **Permissions the doc doesn't mention:**
   - `camera.probe` needs `camera`.
   - `ble.status()` / `enable()` need a `ble*` permission.
   - `wifi.twt()` with no argument needs `wifi.manage`.
8. **Return shapes the doc gets wrong or leaves out:**
   - `ble.bonds()` returns address strings.
   - `hid:hosts()` `index` is 0-based.
   - `fs.stat` returns `{dir, size}`, or a single `nil`.
   - `power.state()` can also return `"sleep"` and `"soft_off"`.
   - `wifi.ap{}` waits and returns the `ap_status` table.
9. **`ui`:**
   - `ui.dialog` also takes a positional form. (It kept at most 3 buttons; since API level 2 it keeps 8 and shows more than 3 as a choice list, now documented.)
   - `ui.split` takes `sidebar`, and `ratio` defaults to 0.38.
   - Field/keys `on_key` gets `(w, key, name, mods)`.
   - Chart, keys, progress and toggle ignore some size props.
10. **Ports:**
    - `gpio` accepts `edge = "none"`, and the edge defaults to `"both"` when a callback is given.
    - `pin:info()` adds `out`, `callbacks` and `dropped`.
    - `toggle()` returns the new level.
    - `uart:read` raises while a data callback is set.
11. **Small things:**
    - `timer.every` has a 10 ms minimum.
    - `fs.read` caps at 4 MB.
    - `fs.mkdir` creates parent folders.
    - `lua-apps.md` line ~50 has a misplaced `tb.media.claim` sentence.

## Firmware bugs `tab5 check` found in first-party apps

Both are cut without warning by the firmware today, in the bundled copies too:

- **Bus Inspector** declares 13 permissions. The manifest parser keeps 12 (`TB_SCRIPT_MAX_PERMS`), so `usb.raw` is dropped and `tbctl capture usb` can't get it. Either raise the limit or merge permissions.
- **USB check**: the command title "USB: M8 check (descriptors, raw transfers, capture; developer mode)" is 67 bytes, and the device keeps 47.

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
   - `ui.dialog` keeps at most 3 buttons (it drops the rest without a word) and also takes a positional form.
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

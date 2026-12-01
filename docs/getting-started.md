# Getting started with Tab5OS apps

This guide covers what you need to build a real app. Details of every module are in [api-reference.md](api-reference.md).

## What an app is

A folder with `manifest.toml` and Lua 5.4 files. On the device, it lives at `/sd/apps/<folder>/`. Each app has:
- its own Lua VM and memory cap;
- its own task;
- a private data folder;
- the permissions the user granted it.

An app can't touch another app's memory or files.

```toml
id          = "com.yourname.weather"   # unique; reverse-DNS style. Data and permissions are keyed by it
name        = "Weather"                # at most 39 bytes
version     = "1.2.0"
api         = 2                        # lowest Tab5OS app API level you need
entry       = "main.lua"
summary     = "Forecast for where you are"
memory_mb   = 2                        # heap cap, at most 12
permissions = ["net"]

icon        = "wifi"                   # Home tile: an icon name or up to 3 characters
color       = "#0EA5E9"

[[commands]]                           # in the command palette; arrive in on_command(id)
id    = "refresh"
title = "Refresh forecast"
keys  = "Ctrl+R"
```

To open files other apps hand you (Files, `tb.apps.open`), add `[[handlers]]` with `ext = ["csv"]`; the file arrives as `on_command("open", path)`. See "Opening files and handling file types" in the [API reference](api-reference.md).

`tab5 check` validates all of this against the limits the device enforces.

## How code runs

- **The main chunk runs once at launch.** Build your window there and start timers.
- **Everything after that runs in handlers:** timer callbacks, widget events, `on_command`. Each handler runs in its own coroutine, so these waits don't block the rest of your app:
  - `timer.sleep(ms)`;
  - a `ui.dialog{...}`;
  - an I2C, SPI or UART transfer;
  - a camera or IMU read.
- **Networking is the exception.** `tb.net`, `tb.http`, `tb.ws` and `tb.mqtt` block your app's task until they return, as does a permission prompt. Your other handlers pause meanwhile, though the rest of the system keeps running. Set short `timeout_ms` values and don't put requests in fast timers.
- **A handler that runs 5 s without yielding** gets the "isn't responding" prompt. Break up long work with `timer.sleep(0)`.
- **An app exits by itself** once it has no window, no timers and nothing pending.
- **An uncaught error stops the app** and shows the stack. So does a second out-of-memory error within a second.

```lua
local ui, timer, http = require "tb.ui", require "tb.timer", require "tb.http"
local s = ui.state{ temp = "--" }

ui.window{ title = "Weather", ui.text{ s.bind.temp, style = "display" } }

local function refresh()
  -- Blocks this app until it returns (other apps are unaffected), so keep the timeout short.
  local r = http.get("https://api.example.com/now", { timeout_ms = 4000 })
  if r and r.status == 200 then s.temp = r.body end
end

timer.every(15 * 60 * 1000, refresh)
refresh()

function on_command(id) if id == "refresh" then refresh() end end
```

### Lifecycle callbacks

These are globals the runtime calls if you define them:

| | When |
|---|---|
| `on_command(id, arg)` | A manifest command ran: from the palette, from `tab5 test`, or from another app's launch. `arg` is the file's path when another app opened a file with yours (`[[handlers]]`), else nil |
| `on_suspend()` | Your window has been off screen for 10 s and the app is about to freeze. Save state here |
| `on_resume()` | It's back on screen |
| `on_trigger(name)` | A service only: a timer or GPIO trigger fired |

**Frozen apps get no CPU.** Their timers pause and don't catch up when the app resumes. To keep running off screen, set `background = true` in the manifest (the user is asked once). A background app gets 10% of a core. For periodic work, a **service** is usually better: see `examples/svcdemo`.

## UI

`tb.ui` builds native widgets from Lua tables:
- layout: `column`, `row`, `split`;
- content: `text`, `field`, `button`, `toggle`, `list`, `progress`, `chart`, `code`, `image` (JPEG/PNG/BMP);
- `canvas`, for custom drawing.

`ui.state` holds values that widgets bind to with `s.bind.key`. When you assign `s.key`, every bound widget updates.

The Tab5 is keyboard-first:
- give buttons a `key` (a shortcut, shown as a `hint`);
- add window commands with `win:command{...}` (they show in the palette and the Alt overlay);
- tap also works.

Screen: 1280×720. Your window may be full screen, half of a split or an overlay corner, so lay out from the sizes you're given, not from constants: `ui.window{ on_resize = fn(win, w, h) }` runs whenever the window's size changes, `win:compact()` says it's narrower than 720 px (hide a split's sidebar with `split.left:hide(true)`), and a canvas has `c:size()`.

**Canvas:**
- draw in `on_draw`, call `c:redraw()` when something changed, and use `c:animate(fn)` only while something moves;
- use theme colour names (`"accent"`, `"text"`, `"surface"`…) so your app follows the user's theme;
- `examples/anim` shows the fast paths.

## Storage

Paths are virtual:

| Path | What |
|---|---|
| `app:/` | Your package, read-only |
| `data:/` | Private and read/write. Survives updates; removed on uninstall. `tb.kv` is a key-value store on top of it |
| `home:/<kind>/` | The user's shared folders on the SD card (`home:/music`, `home:/pictures`…). Needs `storage:<kind>` |

## Permissions

List every permission you use in the manifest. Using one you didn't declare is an error.

- **Granted silently:** `net`, `notify`, `power.lock`.
- **Asked once:** camera, microphone, Bluetooth, Wi-Fi scanning, USB, the expansion ports (`i2c:porta`, `gpio:bus`, `uart:porta`…) and `storage:<kind>`.
- **Developer mode, asked every run:** raw radio and USB access (`wifi.monitor`, `ble.hci`, `usb.raw`).
- **Not available to installed apps:** `system`, `files` and `wifi.manage`. `tab5 check` flags them.

Ask at the moment the feature is needed, with `tb.sys.permission(p)`, rather than at startup. Handle "no" gracefully.

## Self-checks and tests

Give your app a `selfcheck` command. It's how `tab5 test` (and CI on a real board) knows your app works:

```lua
function on_command(id)
  if id == "selfcheck" then
    local sc = require("tb.selfcheck").new()
    sc:check("parse", parse("21.5") == 21.5)
    if not has_sensor() then sc:skip("sensor", "nothing on Port A") else sc:check("sensor", read() ~= nil) end
    sc:done()        -- prints SELFCHECK <id> DONE PASS|FAIL
  end
end
```

Use SKIP for steps that need hardware that isn't attached. A SKIP doesn't fail the run.

## Debugging

- `tab5 logs -f`: `print()` output, your errors, and system messages.
- `tab5 repl`: evaluate expressions inside your running app. Read and set globals; locals aren't reachable, so expose what you want to poke.
- `tab5 shot`: a screenshot as PNG.
- `tab5 apps`: shows which folder each app loads from (useful when an old copy is shadowing yours).

## Limits worth knowing

- At most 6 apps run at once, services included. A frozen app may be closed to make room, so save state in `on_suspend`.
- Memory: the default cap is 2 MB, up to 12. `tb.sys.mem()` returns used and cap.
- Lua standard library:
  - available: `string`, `table`, `math`, `utf8`, `coroutine`, `os.time/clock/date/difftime`;
  - not available: `io`, `debug`, `package`, `dofile`/`loadfile`;
  - `load` takes text only.

  `require "x.y"` loads `app:/x/y.lua`.

## Publishing

`tab5 pack`, then `tab5 sign`, then share the `.tba` and `.tba.sig`. Users install them from the SD card with App Manager (Ctrl+I). An app index for in-device browsing is planned; the README has the status of developer-key trust on devices.

# Tab5OS app API reference

Every `tb.*` module, the manifest, paths, the runtime model and permissions. Generated from the Tab5OS
developer docs by `scripts/sync_docs.py`; start with [getting-started.md](getting-started.md) if you're new.
Modules and permissions marked **built-in apps only** can't be used by installed apps.


## Packages

An app is a folder with a `manifest.toml` and Lua code. Built-in apps live in the read-only `/sys` image; installed apps go in `/sd/apps/<folder>/`. The package list is rescanned at boot and whenever the SD card comes or goes. Folders whose `entry` isn't a `.lua` file are skipped, such as the old OS's native apps.

```toml
id          = "com.example.hello"     # letters, digits, . _ -
name        = "Hello"
version     = "1.0.0"
entry       = "main.lua"              # default
memory_mb   = 2                       # heap cap; default 2, max 12
permissions = ["i2c:porta"]
background  = false                   # true: may run off screen (asked once at first launch)
icon        = "audio"                 # Home tile: an icon name (below) or up to 3 characters of text
color       = "#3B82F6"               # Home tile colour

[[commands]]                          # listed in the command palette
id    = "greet"
title = "Say hello"

[[handlers]]                          # files this app opens (see "Opening files" below); up to 3
ext     = ["txt", "md"]               # required
command = "open"                      # on_command("open", path); the default
title   = "Read"                      # optional, shown in "Open with"

[service]                             # optional: a headless part of the same package
entry    = "service.lua"
start    = "boot"                     # or "on_trigger"
triggers = ["timer:15m"]              # timer:<n>s|m|h, gpio:<pin>[:rising|falling|both]; ble:, net: later
```

Running a manifest command from the palette launches the app if it isn't running, then calls the global `on_command(id, arg)`. `arg` is nil from the palette; for a handler opened by another app it is the file's path (see [Opening files](#opening-files-and-handling-file-types)). A command that comes with an argument always goes to `on_command`, even when a window command (`win:command`) has the same id.

Arrays hold up to 24 strings of up to 31 bytes each; `permissions` keeps the first 12. Longer values are cut without a word (`tab5 check` in the SDK reports them).

**Home** is a grid of app tiles. A tile shows `icon` on a square of `color`, or the app name's initial on a colour derived from the id. `icon` is one of `audio video list power settings home download drive refresh image tint play eye warning shuffle folder upload call mail charge bell keyboard gps location file wifi battery usb bluetooth trash edit sd loop copy save bars` (the LVGL symbols), or else is shown as text (up to 3 characters fit; 11 bytes are kept). `color` must be `"#rrggbb"`; anything else is ignored. Test fixtures and SDK samples (`sandboxtest`, `bgwork`, `svcdemo`, `hello`) only show on Home in developer mode.

## Paths

Apps never see real paths. Every `tb.fs` call takes one of three roots:

| Root | Real place | Access |
|---|---|---|
| `app:/` | the package folder | read-only |
| `data:/` | `/data/appdata/<id>/` | read/write, private |
| `home:/<kind>/` | `/sd/home/<kind>/` | needs `storage:<kind>`, and an SD card |

`..`, `.`, `\` and `:` inside a path raise an error.

## Runtime

- Each app has its own VM and task. Code runs in handlers: the main chunk, timer callbacks, widget events, commands. Every handler runs in its own coroutine, so it can wait with `timer.sleep(ms)` or `ui.dialog{...}` while other handlers keep running.
- Library: `string` (no `dump`), `table`, `math`, `utf8`, `coroutine`, base (no `dofile` or `loadfile`; `load` takes text only) and `os.time/clock/date/difftime`. `os.date` takes the C99 conversions only (`%a %A %b %B %c %d %H %I %j %m %M %p %S %U %w %W %x %X %y %Y %Z %%`, an optional leading `!` for UTC); anything else raises an error. No `io`, `debug` or `package`.
- `require "name"` loads `app:/name.lua` (dots become folders) or a `tb.*` module.
- `print` goes to the USB console, prefixed with the app's name.
- **Limits.** Allocation past the memory cap raises a catchable "not enough memory" error. A second out-of-memory within a second stops the app. A handler that runs for 5 s triggers an "isn't responding" prompt. Stopping an app aborts its VM wherever it is, even inside a `pcall`. An uncaught error stops the app and shows its stack in a dialog.
- An app with no window, no timers and nothing pending exits on its own once its main chunk returns.
- At most 6 apps run at once (services count). When a 7th is launched, the runtime closes a frozen app (first one whose `on_suspend` already ran, longest off screen first) and launches the new one. `tb.media.claim` raises an error if the app already holds that device. Below 1 MB of free PSRAM it does the same, then closes background apps.

## Multitasking

The window manager puts each app full screen, in half of a split, or in an overlay corner, on one of four workspaces. What is on screen decides the app's **scheduling class**:

| Class | When | Priority | CPU | Timers |
|---|---|---|---|---|
| Focused | its window has the keyboard | 3 | unlimited | exact |
| Visible | the other split pane, an overlay, or just launched (5 s) | 2 | unlimited | exact |
| Background | off screen with `background = true` (granted), or in the 10 s before freezing | 1 | 10% of a core over 10 s | on a shared 1 s grid |
| Service | a headless service | 1 | 5% | on the 1 s grid |
| Frozen | off screen for 10 s without `background` | not scheduled | none | paused |

- **Freezing.** Before an app freezes, its global `on_suspend()` runs (save state with `tb.kv` or `tb.fs`). When it comes back on screen it thaws at once and `on_resume()` runs. Timers don't fire while frozen and don't catch up afterwards: their due times move by the time spent frozen. An app busy in a loop when it should freeze is parked by the runtime after 1 s, without `on_suspend`.
- **CPU budget.** An app past its budget sleeps until it has earned the time back; nothing else is affected. Services and background-permitted apps never get the "isn't responding" prompt: they hold up no one's input.
- Windowless apps (no `ui.window`) never freeze; they run as Background.
- `tb.sys.app()` also returns `service` (boolean) and `class` ("focused", "visible", "background", "service", "frozen").

## Services

A package's `[service]` runs `entry` with no window, as its own instance (the app and the service can run together; they share `data:/`, but `tb.kv` caches its table per instance, so exchange data through `tb.fs`). `start = "boot"` starts it once per boot; `timer:` triggers start it if it isn't running, or call its global `on_trigger(name)` if it is (the first call after a start gets the trigger that started it: `"boot"`, `"timer:15m"`, or `"manual"` from the console). The power service batches every service's timer wake-ups: when one is due, every request within a tenth of its period (1 s to 5 min) fires with it. A service exits when it has nothing left to wait for, like any app; `ui.window` raises an error in a service, `ui.toast` and `tb.sys.toast` work. The status bar shows `svc N` while services run.

## `tb.ui`

```lua
local ui = require "tb.ui"
local s  = ui.state{ temp = "--", log = {} }

local win = ui.window{ title = "Env sensor",
  ui.split{ ratio = 0.35,                       -- left pane is a sidebar
    ui.list{ items = s.bind.log, on_select = function(list, i, item) end },
    ui.column{
      ui.text{ s.bind.temp, style = "display" },
      ui.button{ "Refresh", key = "r", on_press = refresh },
    },
  },
}
s.temp = "21.5 °C"        -- every widget bound with s.bind.temp updates
```

- **State:** `s.key` reads and writes a value. `s.bind.key` binds a widget property to it: a text's text, or a list's items.
- **Constructors:** `ui.column`, `ui.row`, `ui.split`, `ui.text`, `ui.field`, `ui.button`, `ui.toggle`, `ui.list` (and `ui.code`, `ui.progress`, `ui.chart`, `ui.keys`, `ui.canvas`, `ui.image` below) return specs that a container builds. On an existing widget, the same names are methods that build at once (`win:text{...}`, `col:button{...}`; `win:label` is an alias for `text`). Calling a constructor method on a split adds to its right pane.
- **Common props:** `id` (found later with `win:find(id)`), `grow`, `width` and `height` (percent), `hidden`, `focus`.
- **Text:** `{ "text" | binding, style = "body"|"title"|"display"|"dim"|"small"|"mono", wrap = true, ellipsis = true }`. `ellipsis` keeps it on one line and ends it with "…" past the width it gets: the rest of the row with `grow`, else the full width (`wrap` wins if both are set).
- **Field:** `{ placeholder = "...", text = "...", on_submit = fn(w, text), on_change = fn(w, text) }`. `w:set_placeholder(text)` changes the hint shown while it's empty.
- **Button:** `{ "Label", key = "r", hint = "R", on_press = fn(w) }`. `key` binds a shortcut for the window. A plain letter still types into a text field that has focus.
- **Toggle:** `{ "Label", value = true, on_change = fn(w, value) }`.
- **List:** `{ items = {...} | binding, on_select = fn(w, i, item), on_activate = fn(w, i, item) }`. An item `"text\thint"` shows the hint right-aligned.
- **Widget methods:** `set_text`, `text`, `value`, `set_value`, `select`, `selected`, `set_items`, `items`, `hide`, `show`, `focus`, `delete`, `on(event, fn)`. Reads come from a shadow copy and never wait. A deleted widget raises an error when it is used.
- **Window:** `win:command{ id, title, keys = "Ctrl+K", fn }` adds a command to the palette and the hold-Alt overlay. `win:on_key("x", fn)` adds a hidden shortcut. `win:find(id)` looks up a widget by `id`.
- **Window size:** `ui.window{ on_resize = function(win, w, h) end, ... }` runs with the window's size in px once it is laid out after opening, and again whenever it changes (moved into a split, an overlay corner, back to full screen). `win:size()` → `w, h` (0, 0 until the first `on_resize`); `win:compact([px])` → true when the window is narrower than `px` (default 720), and false until the size is known. Use it to drop a sidebar or fold a row of buttons in a narrow pane.
- **Split panes:** a `ui.split` widget has `.left` and `.right` pane widgets. `split.left:hide(true)` collapses the sidebar and the right pane takes the whole width; `split.left:show()` brings it back. (Hiding only the list inside the left pane leaves an empty strip.) The usual narrow-pane pattern:

  ```lua
  local sp
  local win = ui.window{ title = "Notes",
    on_resize = function(win, w, h) if sp then sp.left:hide(win:compact()) end end,
    ui.split{ id = "sp", ui.list{ items = names }, ui.code{ grow = 1 } } }
  sp = win:find("sp")           -- set before the first on_resize runs (the main chunk hasn't waited)
  ```
- **More widgets:**
  - **Code editor** `ui.code{ lang = "lua"|"text", text = "...", readonly = false, numbers = true, max_lines = 0, on_change = fn(w, info) }`: multi-line, monospace, line numbers, Lua highlighting (keywords, strings, comments, numbers, long brackets across lines), selection, undo/redo (200 steps; typed runs merge). Only the lines in view are drawn and the text lives in PSRAM, so a 2,000-line file costs the same as a short one. Keys: arrows, Home (smart) / End, PgUp/PgDn, Ctrl+Left/Right by word, Ctrl+Home/End, Aa+movement selects, Ctrl+A/C/X/V, Ctrl+Z, Ctrl+Y or Ctrl+Aa+Z, Ctrl+Bksp deletes a word, Tab / Aa+Tab indent and outdent (two spaces; tabs in loaded text become two spaces), Enter keeps the indent, Esc gives the keyboard to the next widget. Window shortcuts with Ctrl win over the editor's. Methods: `set_text(s)` (clears undo), `get_text()` (**waits**), `append(s)` (follows the end; with `max_lines` the top is trimmed: a scrollback), `insert(s)`, `go_to(line [, col])`, `search(s [, backward])` → bool (**waits**; wraps; case-insensitive unless `s` has capitals), `undo()`, `redo()`, `scroll(lines)`, `mark_saved()`, `modified()`, `info()` → `{line, col, lines, modified, selection}` (kept current by events, ~60 ms behind), `set_readonly(b)`, `set_lang(l)`, `type_keys(s)` (tests). `on_change(w, info)` runs when the cursor, line count or `modified` changes.
  - **Progress** `ui.progress{ value = 30, max = 100 }`, `w:set_value(n)`, `w:set_max(n)`.
  - **Chart** `ui.chart{ min = 0, max = 100, points = 60, height = 40 }` (a line chart), `w:set_values{...}` (newest at the right edge), `w:set_range(lo, hi)`.
  - **Key capture** `ui.keys{ "hint", on_key = fn(w, key, text, mods) }`: while focused it takes every key the shell lets through (Alt shortcuts stay global); Esc twice gives the keyboard to the next widget. The Keyboard Bridge forwards these keys to a Bluetooth host.
  - **Field** `keys = true`: Up/Down/PgUp/PgDn reach `on_key(w, key)` (history in Terminal) instead of moving focus. `on_submit` / `on_change` / `on_key` in the spec work.
  - `win:text{...}` is the text *getter* on any widget; build text on a widget with `col:label{...}` (or pass `ui.text{...}` specs to a constructor).
- **Image** `ui.image{ path = "home:/pictures/a.jpg", grow = 1, on_press = fn(w, x, y), on_resize = fn(w, w, h) }`: a picture (JPEG, PNG or BMP) centred in a box that, like a canvas, fills the width and the remaining height (`height` without `grow` gives it a fixed share). `w:load(path)` **waits** while it decodes, then shows the picture fitted inside the box (scaled down, never enlarged) → `{width, height, shown_w, shown_h, ms, hw}` (the file's size, the size shown, decode time, whether the hardware decoder did it), or `nil, err` (`"file too large"`, `"not a picture tab5os can show (JPEG, PNG or BMP)"`, `"picture too large (WxH)"`, ...). A bad or unreadable path raises, like `tb.fs`. `w:unload()` empties it; `w:size()` → the box's `w, h` (0, 0 until laid out). `path` in the spec is loaded once the box has a size; its errors are dropped, so call `load` yourself to report them. The picture is fitted to the box at load time and isn't refitted when the box changes size: call `load` again from `on_resize` if it should follow. Decoding runs on the app's own task: baseline JPEGs use the hardware decoder on the device (~15 ms for a 1280×720 photo), progressive JPEGs, PNG and BMP (and everything in the simulator) use stb_image in software; the result is box-filtered to RGB565 at the shown size. Files up to 12 MB and 16 megapixels. Sample: the `photos` app.
- **Module functions:** `ui.toast(text [, ms])`; `ui.dialog{ title, body, buttons = {...} }` (or `ui.dialog(title, body, buttons)`), which waits and returns the 1-based button index, or nil on Esc; `ui.confirm(title, body)`, which returns a boolean; `ui.show()` brings the window forward; `ui.rotation()` → `0`, or `180` when the screen is turned upside down (Settings > Display).
- **Dialog buttons:** up to 3 plain buttons sit in a row at the bottom right. With more (8 at most; the rest are dropped), or any label of the form `"Name\thint"`, they show as a vertical choice list: one full-width row each, the hint right-aligned (`tb.apps.choose` uses this).

### Drawing: `ui.canvas`

```lua
local c = ui.canvas{ grow = 1,
  on_draw   = function(c, w, h)                  -- after c:begin(); c:commit() follows
    c:clear("bg")
    c:fill_circle(w / 2, h / 2, 100, "surface")
    c:line(w / 2, h / 2, w / 2 + 90, h / 2, "accent", 4)
    c:text(w / 2, 40, "12:30", "text", "huge", "ct")
  end,
  on_press  = function(c, x, y) end,             -- a touch, canvas coordinates
  on_resize = function(c, w, h) end }            -- then on_draw runs
timer.every(50, function() c:redraw() end)       -- sends only if something changed
-- or, for motion: once per display frame while on screen, then on_draw
c:animate(function(c, dt, t) angle = angle + 90 * dt end)
```

- **Coordinates** are px from the canvas's top-left; `c:size()` → `w, h` (0, 0 until laid out). The canvas fills the width and the remaining height (`grow`), so lay out from `w, h`: a pane, an overlay corner and full screen all differ. Angles are degrees, 0 = 3 o'clock, clockwise.
- **Colours:** a theme token (`"bg"`, `"surface"`, `"surface2"`, `"border"`, `"text"`, `"dim"`, `"accent"`, `"on_accent"`, `"sel"`, `"ok"`, `"warn"`, `"err"`), resolved when drawn so a theme switch follows; or `"#rrggbb"`, or `0xRRGGBB`. `c:alpha(a)` (0–1 or 0–255) applies to what follows.
- **Primitives:** `clear(col)`, `line(x1, y1, x2, y2, col, width [, square])`, `rect(x, y, w, h, col, width [, radius])` (outline), `fill_rect(x, y, w, h, col [, radius])`, `circle(x, y, r, col, width)`, `fill_circle(x, y, r, col)`, `arc(x, y, r, a0, a1, col, width [, round])`, `tri(x1, y1, x2, y2, x3, y3, col)`, `poly({x1, y1, x2, y2, ...}, col, width)`, `text(x, y, s, col, font, align)`. They return the canvas, so they chain.
- **Text:** fonts `"body"`, `"title"`, `"small"`, `"mono"`, and display digits `"big"` (64 px) and `"huge"` (144 px; `0-9 : . , + - / % °` and space, other characters fall back to `title`). `align` is a horizontal letter `l`/`c`/`r` then a vertical one `t`/`m`/`b` (`"cm"` centres on x, y); a leading `+` makes x, y offsets from the previous text's right edge and bottom (`c:text(6, -10, ":35", "dim", "big", "+lb")` puts seconds after big digits).
- **Frames:** draw between `c:begin()` and `c:commit()`, or set `on_draw` and call `c:redraw()`. A commit identical to the last one is dropped, and otherwise only the records that changed are repainted (old and new position). Cache what never changes: `local s = c:record(function(c) ... end)` returns it as a string, `c:replay(s)` draws it again. A frame may be up to 128 KB of records (a record is 8–20 bytes; text adds its length). The list is built in C, so a primitive costs ~3 µs of Lua.
- **Animation:** `c:animate(fn)` calls `fn(c, dt, t)` once per display frame (up to 60 Hz) while the canvas is on screen and the screen is lit, then runs `on_draw`; `dt` is seconds since the last frame (at most 0.1), `t` ms. The next frame is offered only after this one is drawn, so a frame that takes longer lowers the rate instead of queueing stale ones; nothing runs off screen or while frozen. Return `false` from `fn`, or call `c:animate(nil)`, to stop (`c:animating()` tells). Move things by `dt`, not per frame, so speed doesn't depend on the frame rate. Start it when something starts moving and stop it when it settles (Env sensor eases its dials for ~0.5 s per reading; Clock animates only for smooth seconds, a running stopwatch or timer). `c:fps()` and `c:draw_ms()` report the frame rate and the UI-side paint time; the console's `canvas` command lists every canvas with its fps, paint time, dirty area and record count (`canvas fast off` draws everything through LVGL, for comparison).
- **Sprites:** `c:origin(x, y)` moves what follows (absolute, not nested; `clear` ignores it); `c:sprite(s, x, y)` replays a recording at `x, y`. Moving a sprite costs one record in Lua and repaints only its old and new box (`examples/anim`, Sprites).
- **Input** (API level 4): `ui.canvas{ keys = true, on_key = fn(c, key, text, mods) }` makes the canvas focusable; while it has the keyboard, every key-down that isn't a window or global shortcut reaches `on_key` (`key`: the key code, `text`: the character typed or the key's name such as `"Up"`, `mods`: Aa 1, Sym 2, Ctrl 4, Alt 8). Tab still moves the focus. `drag = true` adds `on_drag(c, x, y)` while a touch moves (at most every 16 ms) and `on_release(c, x, y)` when it ends, in canvas coordinates (outside the canvas once the finger leaves it); the press is the usual `on_press`. With them an app scrolls its own content (decide a tap on release, when the touch didn't move). Sample: `music`.
- **Pictures** (API level 4): `ui.picture(path [, {width, height, crop, offset, length}])` decodes a JPEG, PNG or BMP to fit `width` × `height` (never enlarged; `crop = true` fills the box exactly by cutting the centre, for square thumbnails), from `offset`/`length` inside a larger file if given (album art embedded in an MP3 or FLAC; find it with a ranged `tb.fs.read`) → picture, or `nil, err` (the `ui.image` errors, and `"too many pictures (close some)"` past 320 per app). It **waits** while it decodes, like `ui.image`. `pic:size()` → the decoded `w, h`; `pic:info()` → `{width, height, shown_w, shown_h, ms, hw}`; `pic:close()` (also when collected). `c:image(pic, x, y [, radius [, w, h]])` draws it on a canvas, its top-left `w` × `h` (default: all of it) with rounded corners, copied straight into the frame (a 64 px thumbnail costs about what a filled rectangle does). Pictures are RGB565 in PSRAM, outside the app's Lua memory, and kept by id: a frame on screen that draws one keeps it alive until it is replaced, so close or drop old ones freely, and a canvas can only draw its own app's pictures. Sample: `music` (album covers and thumbnails).
- **Cost** on the device: the canvas writes clears, plain rectangles and borders, horizontal and vertical lines, and filled or outlined circles straight into the frame (a full 1248×660 clear ~5 ms, a 40 px rect ~18 µs, an r = 20 circle ~65 µs); rounded rectangles (~70 µs), diagonal lines (~230 µs), arcs, triangles and text (~170 µs for a short label) go through LVGL. Every separate dirty area costs ~0.3 ms to present, so nearby boxes are merged. What to expect: a few dozen moving shapes at 50–60 fps; ~130 sprites at ~28 fps. Samples: `examples/anim` (Animator: four scenes and an fps readout), `motion` (Level), `clock`, `battery`, `envsensor`, `music`, `recorder`.

## Opening files and handling file types

An app opens a file with whichever app handles it; no permission is needed beyond being able to read the file. An app says what it opens with `[[handlers]]` in its manifest:

```toml
[[handlers]]
ext     = ["mp3", "flac", "wav"]      # required; also a single string; case and a leading dot don't matter
command = "open"                      # the default: on_command("open", path)
title   = "Play"                      # optional, shown in "Open with"; default: the app's name
```

- Up to 3 `[[handlers]]` per package (more are ignored). The extensions of one handler must fit in 94 bytes, counting a comma after each (about 95 characters in all); ones that don't fit are dropped. A handler without `ext` makes the manifest invalid: the package is skipped, with "a [[handlers]] entry needs ext = [...]" in the log. `command` keeps 15 bytes. `title` keeps 23 bytes.
- `"folder"` matches a folder (Files declares it). `"*"` matches any file, but not a folder: such an app is only offered next to the exact matches and is never picked on its own; it can still be made the default by hand. An app's exact match wins over its own `"*"`.
- The handler is called as `on_command(command, path)`, launching the app first if it isn't running. `path` is the same file in the target's own namespace: `sd:/…`, `usb:/…`, `appdata:/…` or `sys:/…` for built-in apps holding `files`; `home:/<kind>/…` for an app holding `storage:<kind>` when the file is in that folder; `data:/…` for a file in the target's own data; otherwise `open:/<n>/<name>`, a read-only grant of that one file (8 grants are kept, the oldest reused first; after that, using the old path raises "… no longer available"). Read it with `tb.fs`, `ui.image`, `tb.audio`.

```lua
local apps = require "tb.apps"
local ok, err = apps.open("data:/notes.txt")      -- waits only if it has to ask
if not ok and err ~= "cancelled" then ui.toast(err) end

function on_command(id, path)                     -- in the app that handles .txt
  if id == "open" and path then editor:set_text(assert(fs.read(path))) end
end
```

| Call | Returns / does |
|---|---|
| `open(path [, id])` | Opens `path` with app `id`, else the default app for its extension, else the only app with an exact match, else asks the user (`choose`, waits). → `true, id`, or `nil, err`: `"cancelled"` when the user dismissed the chooser, `"<id> doesn't open <ext>"`, `"no app opens .<ext> files"`, `"no app opens folders"`, `"couldn't start the app"`. Picking an "Always use" row saves that default. Raises on a bad path, a missing file, or a bare extension |
| `open_with(path)` | Always asks (Files' Ctrl+Enter), then opens. → `true, id` \| `nil, err` (`"cancelled"`, also when no app opens it) |
| `choose(path [, opts])` | The chooser alone (waits): a dialog "Open <name> with" listing the handlers (default first, then exact matches, then `"*"` ones), plus "Always use <app>" rows for apps that aren't the default (not for `"*"` handlers). `opts.always = false` hides those. → `id, always` or nil (Esc, or nothing handles it) |
| `handlers(path_or_ext)` | `{{id, name, command, title, default, any}, ...}` in the chooser's order; `any` marks a `"*"` match. `"mp3"`, `".mp3"` and `"folder"` work as well as a path |
| `default(ext_or_path)` | The default app's id, or nil |
| `defaults()` | `{ext = id, ...}` |
| `set_default(ext, id_or_nil)` | → `true` \| `nil, err`. Any app may set a default for an extension that has none (or set the same one again); only built-in apps holding `system` or `files` (Settings, Files) may change or clear one. `id` must handle that extension. `ext` may also be a path |
| `types()` | `{ext = {id, ...}, ...}`: every extension some app opens exactly, `"folder"` included, `"*"` not |

Defaults are saved as `ext<TAB>id` lines in `/data/open.cfg`. Opening a folder path goes to the app that handles `"folder"` (Files, which shows it). Files only declares `"folder"`, so `apps.open(file, "com.tab5os.files")` returns `nil, "com.tab5os.files doesn't open <ext>"`; to show a file in Files, open its folder.

## Other modules

| Module | Functions |
|---|---|
| `tb.timer` | `after(ms, fn)`, `every(ms, fn)` → id; `cancel(id)`; `sleep(ms)` (waits); `now()` (ms) |
| `tb.fs` | `read(p [, offset [, length]])` (a byte range since API level 4: up to `length` bytes, default and max 4 MB, from `offset`; fewer at the end), `write(p, s)` (atomic), `append(p, s)`, `list(p)` → `{name, dir, size}`, `stat(p)`, `exists(p)`, `remove(p)`, `mkdir(p)`, `rename(a, b)`. I/O errors return `nil, message` |
| `tb.kv` | `get(key [, default])`, `set(key, value)`. Strings, numbers and booleans; `nil` deletes. Stored in `data:/kv.tsv`, written atomically, 256 KB cap |
| `tb.sys` | `log(...)`, `toast(text)`, `app()` → `{id, name, version, slot}`, `mem()` → used, cap; `permission(p)` → bool (asks if needed; `permission("background")` for a package that lists `"background"` in `permissions` without `background = true` asks when the app needs it, and a grant takes effect at once: the Clock asks when the first alarm is set); `exit()` |
| `tb.power` | `lock("screen"\|"cpu"\|"net")` → handle, `unlock(h)` → bool (only your own locks), `wake()` lights a dark or dimmed screen now (an alarm; needs `power.lock`), `state()` → `"active"`, `"dim"`, `"screen_off"`…, `battery()` → `{percent, volts, usb, charging_allowed, minutes_left}` (fields missing when unknown). Locks need `power.lock` (granted silently) and are dropped when the app exits. A `screen` lock keeps the screen from dimming and turning off; a `net` lock keeps Wi-Fi up while it's dark |
| `tb.media` | `claim("camera"\|"microphone")` → claim with `release()`, or `nil, "busy", holder_name` (the user is offered a switch to the holder); needs the `camera` / `microphone` permission. `audio(category [, fn])` → stream with `state()` → `"playing"\|"paused", ducked, gain_db`, `resume()`, `close()`; `fn(what)` gets `"paused"` (another media stream started), `"ducked"`, `"unducked"`. Categories: `media` (a new media stream pauses the others), `voice` and `alert` (duck media by 12 dB while open). `in_use(dev)` → bool. Policy only: the sound itself is `tb.audio`, whose streams are these streams. Claims and streams are freed when the app stops (or by `__gc`) |
| `tb.audio` | Sound out and in. `play(path, opts)` plays a WAV file (16-bit PCM, mono or stereo, 8–96 kHz, resampled to 48 kHz; anything else returns `nil, "unsupported WAV: 24-bit (16-bit PCM only)"` and similar). `play{ rate =, channels =, buffer_ms = }` opens a stream the app feeds itself; `tone(hz, ms [, opts])` plays a sine. They all return a stream; see "tb.audio" below. `record{...}` captures from the mics and needs `microphone`. `route()` → `"speaker"` or `"headphones"` (HP_DET); `volume([0-100])` gets or sets the master volume (saved); `info(path)` → `{rate, channels, ms}` or `nil, err`; `status()` → route, hp_det, tx, mic, speaker, underruns, streams, volume, iram_free/iram_min… |
| `tb.usb` | USB-A devices: `devices()`, `on(event, fn)`, `open(dev, opts)` → serial / HID / disk handle, `status()`, `cycle()`; `descriptors()`, `raw()`, `gamepad()`, `midi()`, `capture()`. Needs `usb.host` (raw access and capture: `usb.raw`). See below |
| `tb.wifi` | Wi-Fi: `status()`, `caps()`, `scan{...}`, `survey{...}`, `ftm()`, `ipinfo()`, `link([t])`, `join{...}`, `twt{...}`, `ap{...}` / `ap_stop()` / `ap_status()`, `monitor{...}`, `tx()`, `espnow{...}`, `csi{...}`, `traffic()`. See [tb.wifi](#tbwifi-m8) below |
| `tb.usbdev` | USB-C device mode: the Tab5 becomes a USB gadget of the classes you pick (keyboard, mouse, media keys, gamepad, the SD card, a serial console or data channel, a network link, MIDI, vendor, DFU). `device{...}` → gadget, `check{...}` → fits, IN endpoints, why. Needs `usb.device`. See below |
| `tb.camera` | `open{res = "720p", hflip, vflip}` → camera, or `nil, "busy"` (another app has it); waits ~0.1 s (the first open of a boot ~0.3 s). Needs `camera`; exclusive (the status bar shows `CAM`). Camera methods: `preview{x, y, w, h}` places the live video in your window (content coordinates, px; omitted = to the edge); the picture is 1280×720 scaled by k/16, the largest that fits, centred in the box; returns the actual `x, y, w, h`. `preview(false)` hides it. `still(path)` → bytes, or `nil, err`: a JPEG (quality 80, 4:2:0, ~60–140 KB) of the next frame, waits ~0.1 s on the SD card, ~0.4 s on `data:/`; `home:/pictures/…` needs `storage:pictures`. `frame()` → `{frames, fps, dropped, errors, width, height, shown, plane_fps, visible, buffers, held, stills}`. `record(path [, {bitrate = 6000000, fps = 30, gop = 30, max_secs = 0}])` → `true`, or `nil, err`: H.264 (Baseline, 1280×720, hardware encoder) to an `.mp4` (our muxer; plays in QuickTime/ffmpeg) or a raw `.h264` stream, video only; waits ~0.3 s while the camera restarts in YUV420; `home:/videos/…` needs `storage:videos`. While recording the preview runs at ~5 fps (every 6th frame: PSRAM bandwidth goes to the encoder), stills are refused (rev-1's JPEG engine can't read YUV420), and the bitrate drops by a quarter while the SD card falls behind (ring over 40% full, floor 1.5 Mbit/s). `stop_record()` → the status table once the file is closed (waits; ~0.1 s, longer if the card is behind), or `nil, err`. `record_status()` → `{state = "idle"|"recording"|"finishing", path, frames, offered, dropped, lost, ring_drops, errors, idr, bitrate, bitrate_min, target, bytes, written, ring_fill, ring_peak, secs, fps, enc_ms, enc_ms_max, write_kbps, write_ms_max, arena_used, band_lines, bands_lent, err}` (`dropped`: camera frames not encoded; `lost`: frames the camera itself missed). A recording stops by itself when the screen goes dark, on a write error, at `max_secs` or 3.9 GB; `close()` (and the app stopping) stops it too, and the file is still finished properly. `close()`. `camera.probe(path)` → `{ok, why, mp4, size, width, height, profile, level, sps, pps, frames, sync, secs, mdat_bytes, first_idr}` reads a recording back (self-checks). `info()` → `{open, mine, sensor, modes, internal_free, psram_free, buffer_bytes}`. While open the camera takes 7.2 MB of PSRAM (4 frame buffers; 8.1 MB in 6 YUV420 buffers plus a 4 MB write ring while recording), freed on close; the app's window should leave the preview area empty (UI drawn over it, like a toast or a dialog, stays on top). Freed when the app stops; a frozen app should close it in `on_suspend` (the Camera app does) |
| `tb.i2c`, `tb.gpio`, `tb.spi`, `tb.uart`, `tb.rs485`, `tb.adc`, `tb.pwm` | The expansion ports: see [Ports](#ports-m6) below |
| `tb.imu` | `read()` → `{x, y, z, g, temp, orientation}`; `accel()` → x, y, z (g); `temp()` → °C; `orientation()` → `"face_up"`, `"face_down"`, `"landscape"`, `"landscape_flipped"`, `"portrait_left"` (turned a quarter left: right edge up), `"portrait_right"`. Chip axes against the screen: **+x toward the top edge, +y toward the right edge, +z into the glass**; the reading points up (flat on its back z ≈ −1, standing normally x ≈ +1), checked on the glass with the Level. Errors: `nil, "no imu"`. Polled only, no permission: every app shares one sample per 20 ms. **No interrupts** (`imu.on` raises): the BMI270's INT reaches the power controller and an active-low edge cuts main power |
| `tb.rtc` | `now()` → seconds since 1970 (UTC, from the RX8130); `time()` → `{year, month, day, hour, min, sec, wday}` (UTC); `wake()` → `{rtc_ok, flag, alarm, timer, voltage_low, reset_reason, power_on, boot_count}` as found at boot. No permission. **No alarms** (`rtc.alarm` raises): the RX8130's /IRQ toggles main power on a running board. Use `tb.timer`, or a service with a `timer:` trigger |
| `tb.settings` (`system`, **built-in apps only**) | Settings for the Settings app: `wifi()`, `wifi_saved()`, `wifi_scan()` (waits) → `{ssid, rssi, channel, secure}`, `wifi_join(ssid, pass [, prio])`, `wifi_forget(ssid)`, `wifi_enable(on)`, `wifi_reconnect()`, `ble()`, `ble_enable(on)`, `devsrv()` (host, IP, pairing code), `devsrv_enable(on)`, `display()` / `set_theme(dark)` / `set_rot180(on)`, `power()` / `set_power{dim_s=, off_s=, softoff_min=, dim_level=, care=}`, `tz()` / `set_tz(posix)` (`""` = unset), `keyboard()` / `set_keyboard(brightness, "auto"\|"off"\|"rrggbb")` (saved in `/data/settings/kbd`), `about()`, `battery()` (the whole gauge), `battery_history([n])` → samples `{ago_s, pct, mv, ma, usb}` (one every 30 s since boot, 24 h kept), period; `locks()` → `{kind, name, owner, app}` |
| `tb.apps` (any app) | Opening files with other apps: `open(path [, id])`, `open_with(path)`, `choose(path [, opts])`, `handlers(path_or_ext)`, `default(ext_or_path)`, `defaults()`, `set_default(ext, id_or_nil)`, `types()`. See [Opening files](#opening-files-and-handling-file-types). Every other `tb.apps` function needs `system` |
| `tb.apps` (`system`, **built-in apps only**) | `list()` (packages with version, dir, bundled, running, permissions, commands, selfcheck), `find(id)`, `running()`, `granted(id)`, `grant(id, perm)` (declared ones only), `revoke(id, perm)` (from the next start), `launch(id [, cmd])`, `stop(id)`, `rescan()`, and waiting: `relaunch(id)` (stop, rescan, launch), `clear_data(id)`, `uninstall(id [, keep_data])` (only `/sd/apps` packages), `data_size(id)` |
| `tb.files` (`files`, **built-in apps only**) | Whole-tree jobs on app paths, all waiting: `copy(src, dst)`, `move(src, dst)` (rename, or copy + delete across filesystems), `delete(path)`, `size(path)` → `{bytes, files, dirs}`; `human(n)`. Roots themselves can't be deleted; a folder can't be copied into itself. Files copy in 64 KB chunks on the storage worker, so other apps' I/O keeps going |
| `tb.term` (`system`, **built-in apps only**) | `console(line)` → output, exit code (-1 unknown command): a console command with its output captured; `eval(id, code)` → output, ok: Lua inside a running app (like `tbctl repl`) |
| `tb.bridge` (`system`, **built-in apps only**) | The BLE keyboard: `start()` (turns Bluetooth on, advertises "Tab5 Keyboard"), `stop()`, `forget()` (drops the last host's bond), `status()`, `usage(char [, ctrl])` → HID usage, modifier bits. While on, keys typed into this app's `ui.keys{}` go to the host; stopped when the app exits |
| `tb.ext` (`native`) | Native extensions, **developer mode only** (Settings > Developer; `devmode on` on the console). `load(name)` loads `sd:/ext/<name>.elf` (a position-independent ELF built with the Tab5OS native-extension toolchain, not part of this SDK yet) into PSRAM and returns what its entry point pushed, normally a table of functions; a toast warns on every load. `loaded()` → names this app has loaded; `available()` → developer mode is on. The code is not sandboxed: it shares memory with the OS. A CPU fault in it (NULL store, bad load, illegal instruction, stack overflow) stops the app and shows "Native fault: …" instead of resetting the board, but a stray write can still corrupt anything. Unloaded when the app stops. `native` is granted without a prompt while developer mode is on, and refused while it is off |
| `tb.settings` (additions, `system`) | `updates()` → `{running, version, state, other, other_version, other_state, next_boot, trial, rolled_back, update, update_error, update_version, update_done, update_total, power_ok, power_why, boot_attempts, prior_unconfirmed, safe_mode, healthy, recovery_image}`; `update_file([path [, force]])` waits and installs a signed `.tbu` from the SD card (no path: `sd:/update.tbu`, else the last one in `sd:/update/`) for the next restart; `update_other()`; `restart([recovery])`; `devmode()` → on, safe_mode; `set_devmode(on)` |
| `tb.apps` (additions, `system`) | `store_url()` / `set_store_url(url)` (the app index, `/data/settings/index_url`); `store_index([url])` waits → `{version, apps = {{id, name, version, size, installed, summary}}}`; `store_install(id [, url])` waits: downloads, checks the package against the signed index, installs into `sd:/apps`; `install_file(path [, allow_unsigned])` waits: a `.tba` on the SD card, signed if `<path>.sig` verifies, unsigned only with `allow_unsigned` (ask the user first) |
| `tb.ble` | Bluetooth LE: scan, connect + GATT client, advertise (legacy, extended, periodic, coded PHY, beacons), GATT servers, the HID device (keyboard, mouse, media keys, gamepad, macros, several hosts), BLE-MIDI, Nordic UART, raw HCI and btsnoop capture. Needs `ble`, `ble.peripheral`, `ble.hid` or `ble.hci`. See [Bluetooth](#bluetooth-tbble-m8) below |
| `tb.selfcheck` | `new([id])` → checker with `pass/fail/skip(step, detail)`, `check(step, ok, detail)`, `try(step, fn)`, `done()`: prints the `SELFCHECK <id> <step> PASS\|FAIL\|SKIP` lines |

## Ports

Pins are named by port, never by raw number:

| Port | Pins | Notes |
|---|---|---|
| `porta` (Grove) | `porta.G53` (white, SDA/TX), `porta.G54` (yellow, SCL/RX) | 5 V from EXT5V |
| `bus` (M5-Bus) | `bus.G2` `G3` `G4` `G5` `G6` `G7` `G16` `G17` `G18` `G19` `G37` `G38` `G45` `G47` `G48` `G51` `G52` | ADC on G16, G17 (ADC1) and G51, G52 (ADC2). SPI is G18/G19/G5, the UART G37/G38, the debug UART G6/G7. **G37 and G38 are strapping pins:** opening them returns a warning as a second result and shows a toast (a module holding them at boot can change the boot mode). G35 (the power key) is never offered |
| `ext` (side header) | `ext.G49` (ADC2) | G0/G1/G50 are the keyboard's |
| `stamp` | `stamp.G33`, `stamp.G46` | |

Rules for every port module:

- **Permissions:** `gpio:<port>` (also covers `tb.adc` and `tb.pwm` on that port's pins), `i2c:porta` / `i2c:sys` / `i2c:kbd`, `spi:bus`, `uart:bus` / `uart:debug` / `uart:porta`, `rs485`. `tb.imu` and `tb.rtc` need none.
- **Claims:** a pin has one owner; opening a pin another app holds raises "in use", opening one you already hold raises "already open" (use the handle you have). Opening a Port A, M5-Bus or ext pin (or an I2C/SPI/UART device on them) holds an EXT5V reference: the 5 V rail comes on with the first and goes off 2 s after the last. Handles close with `close()`, when garbage-collected, and all of them when the app stops; pins go back to high-impedance inputs.
- **Waiting:** I2C transfers, scans, `imu.*`, `rtc.now/time`, timed UART reads and `rs:request` wait for the port worker (they yield), so call them from a handler (all app code runs in one) and define `on_command` before your main chunk first waits.

| Module | Functions |
|---|---|
| `tb.gpio` | `open(pin, {mode="in"\|"out"\|"od", pull="up"\|"down"\|"none", value=0, edge="rising"\|"falling"\|"both", debounce=5, rate=50}, fn)` → pin [, warning]. `fn(level)` runs on each debounced edge (`debounce` 0..250 ms; at most `rate` 1..200 callbacks a second, edges in between coalesced into the level as it is). Pin: `read()`, `write(v)`, `toggle()`, `on(edge, fn)` / `on(nil)`, `info()`, `close()`. `pins()` → every pin `{name, gpio, port, adc, strapping, state = "free"\|"mine"\|"other"\|"bus"}`; `info(name)` |
| `tb.i2c` | `open(bus, addr, {speed=100000})` → dev; buses `porta` (HP I2C1 on G53/G54, all addresses, 10 kHz-1 MHz), `sys` (the internal bus, also on the M5-Bus: free addresses only, 400 kHz max), `kbd` (the side header: free addresses only, the keyboard is 0x6D). Dev: `write(bytes)` → true, `read(n)` → `{bytes}`, `writeread(bytes, n)` → `{bytes}` (repeated start), each `nil, "nack"\|"timeout"\|...` on failure; `close()`. Bytes are a string or a table of integers, 256 max. `scan(bus)` → `{addresses}` (system addresses aren't probed). `buses()`. The simulator has a mock SHT3x at porta 0x44 |
| `tb.spi` | `open("bus", {cs="bus.G17", mode=0, hz=1e6})` → dev [, warning]. SPI2 on MOSI G18, MISO G19, SCK G5 (held while any device is open); CS is any free port pin. `transfer(bytes)` → `{bytes}` (full duplex), `write(bytes)`, `read(n [, fill=0xFF])`, `close()`. 4096 bytes max; the bus runs with DMA (transfers up to 64 bytes take the polling path) |
| `tb.uart` | `open("bus"\|"debug"\|"porta", {baud=115200, bits=8, parity="none"\|"even"\|"odd", stop=1})` → port [, warning]. UART1-4. `write(bytes)` → n, `read([max=256 [, timeout_ms]])` → string (no timeout: what is buffered now; with one: waits for max bytes or the timeout), `available()`, `on_data(fn(n, bytes))`, `on_line(fn(n, line))` (CR dropped, 255 max), `on_data(nil)`, `close()` |
| `tb.rs485` | `open({baud=9600, ...})` → port, half duplex with DIR (G34) driven as RTS. **Termination is the 120 Ω DIP switch by the connector, not software:** a `term` option raises. Same methods as a UART port, plus `request(frame [, timeout_ms=1000 [, max=256]])` → reply \| `nil, "timeout"` (drops stale input, sends, collects until 3.5 characters of silence). `crc16(bytes)` → the Modbus RTU CRC (append low byte first) |
| `tb.adc` | `read(pin [, samples=8])` → mV, raw (claims the pin for the read only, no EXT5V) \| `nil, err`; `open(pin)` → ch with `read([samples])`, `close()` (holds the pin and EXT5V). 12 dB attenuation (about 0-3.1 V), curve-fitting calibration. ADC pins only |
| `tb.pwm` | `open(pin, freq [, duty])` or `open(pin, {freq=1000, duty=0.5})` → ch [, warning]; `duty([d])`, `freq([hz])` (no argument: read back), `close()`. LEDC timers 1-3 and channels 1-7 (timer 0 / channel 0 drive the backlight): up to 7 outputs at up to 3 different frequencies |

**Service trigger** `gpio:<pin>[:rising|falling|both]` (default `falling`, with a pull-up: a button to GND; `rising` pulls down, `both` doesn't pull): a debounced (20 ms) edge starts the service, at most once a second, or calls its `on_trigger("gpio:bus.G48")`. The trigger watches the pin only while no app holds it; an app (the service too) that opens the pin takes it over until it closes it. It doesn't power EXT5V.

**Self-checks.** The port samples (`portdemo`: Port A I2C, M5-Bus GPIO/ADC/PWM, UART, SPI; `rs485mb`; `motion`: IMU and RTC; `businspect`, the Bus Inspector) answer the palette/console command `selfcheck` with `SELFCHECK <id> <step> PASS|FAIL|SKIP <detail>` lines and `SELFCHECK <id> DONE PASS|FAIL` (console: `app cmd <id> selfcheck`). Steps that need a module or a jumper SKIP. To run them unattended, grant the permissions first: `fs write /data/perms/<id> gpio:bus i2c:porta ...` (spaces separate permissions in that file).

## `tb.audio`

```lua
local audio = require "tb.audio"
local s = audio.play("home:/music/song.wav", { category = "media", volume = 80, loop = false,
                     on_event = function(what) end })
s:pause()  s:resume()  s:stop()  s:volume(60)  s:seek(90000)
s:position(), s:duration()      -- ms (duration nil when unknown)
s:state()                       -- "playing"|"paused"|"ended"|"stopped"|"error", ducked, gain_db
s:wait()                        -- waits for the end: "ended", "stopped" or "error"
s:close()                       -- stop and forget (also on __gc, and when the app stops)

audio.tone(880, 150, { category = "alert" }):wait()

local p = audio.play{ rate = 16000, channels = 1, buffer_ms = 500, category = "voice" }
p:write(pcm)                    -- int16 little-endian, interleaved; returns bytes taken (0: full)
p:space()                       -- bytes it would take now
p:finish()                      -- no more data: "ended" once the queue drains

local r, err = audio.record{ path = "home:/recordings/take.wav", seconds = 30,
  rate = 48000, channels = 1, gain = 30,              -- 48000/24000/16000/8000; 1 or 2; 0-37.5 dB
  on_level = function(rms_db, peak_db) end, level_ms = 100,
  on_data = function(pcm) end, data_ms = 100,          -- chunks at the recording's rate/channels
  on_event = function(what) end }                      -- "stopped" (or "error")
r:stop()  r:wait()  r:level()  r:info()                -- info: state, ms, bytes, rms_db, peak_db, overruns
```

- **Streams are `tb.media` streams.** Every `tb.audio` stream opens the same kind of stream as `tb.media.audio(category)` and takes part in the same policy: a new `media` stream pauses the other media streams (`on_event("paused")`; `s:resume()` takes the output back), `voice` and `alert` duck media by 12 dB while they play (`"ducked"` / `"unducked"`). `on_event` gets those plus `"ended"`, `"stopped"`, `"error"`. Pause, duck, volume and stop ramp over 5 ms, so they don't click. A stream that ends frees itself; `state()` keeps answering.
- **Recording** needs the `microphone` permission and claims the microphone like `tb.media.claim("microphone")` (an app that already holds that claim records under it). If another app has it: `nil, "busy"`. One recording at a time. Without `path` nothing is written: use `on_level` / `on_data`.
- A playing stream keeps the app running (it has a listener); once it ends the app may exit on its own as usual, so a script that only plays a sound should `wait()` for it.
- An app may have 6 streams at once; the system mixes 8. Output is 48 kHz stereo through a 20 ms buffer. On the speaker, left and right are mixed to mono (the amp has one input).
- Paths are the usual `app:/`, `data:/`, `home:/<kind>/` (with `storage:<kind>`).
- Samples: the `music` app (Music) and the `recorder` app (Recorder, with the `selfcheck` command).

## `tb.usb`

Devices on the USB-A port. Every call needs the `usb.host` permission (asked once: "<App> wants to use devices on the USB-A port."). Sample: the `usbcheck` app.

```lua
local usb = require "tb.usb"
for _, d in ipairs(usb.devices()) do print(d.id, d.vidpid, d.kind, d.name) end
usb.on("attach", function(d) ui.toast(d.name .. " plugged in") end)   -- also "detach", "change"

local disk = usb.open(dev)            -- a USB disk: files are at usb:/ through tb.fs
print(disk:path(), disk:space())      -- "usb:/", total, free (bytes; waits)
local port = usb.open(adapter, { baud = 115200 })   -- a serial (CDC-ACM) device; waits for the open
port:write("AT\r\n")
port:on_data(function(s) print(s) end)               -- or port:read([n]) for buffered input
```

| Call | Returns / does |
|---|---|
| `devices()` | `{id, vidpid, vid, pid, class, kind, name, maker, speed, hub_port, held, mounted, path, size}` per device. `kind`: `msc`, `serial`, `keyboard`, `mouse`, `hid`, `hub`, `other` |
| `device(id)` | one table or `nil` |
| `on(event, fn)` → id, `off(id)` | `fn(dev)` on `attach`, `detach`, `change` (a disk mounted or unmounted, a HID kind found) |
| `open(dev \| id [, opts])` → handle | One app per device; opening it twice raises an error. `opts.kind` picks an interface of a composite device. Serial opts: `baud` (115200), `data_bits`, `parity` (0 none, 1 odd, 2 even), `stop_bits`, `dtr`, `rts` (default on) |
| serial handle | `write(s)` → true or nil, err (≤ 100 ms), `read([n])` → buffered input (4 KB, never waits), `on_data(fn(s))`, `set{baud=, dtr=, rts=}` |
| HID handle | `on_report(fn(s))`: raw input reports. **Keyboards can't be opened**: they belong to the system and type like the Tab5 Keyboard (global shortcuts included) |
| disk handle | `path()` → `"usb:/"` or nil, `space()` → total, free, `mount()`, `unmount()`, `bench(bytes)` → `{write_kbs, read_kbs, verified, ...}` (waits) |
| any handle | `info()`, `close()`, `h.kind`, `h.id`. Closed by `__gc` and when the app stops |
| `status()` | `{vbus, port, mode, devices, sessions, mounted, settle_ms, int_free, int_low, ...}` |
| `cycle()` | Power-cycles the port (5 V off 300 ms, 5 V on, 200 ms, root port on) and waits for the devices to come back: `{off_ms, settle_ms, enum_ms, before, after, enum_fail}`. Refused while another app has a device open |

`usb:/` is a `tb.fs` root while a disk is mounted (FAT, read/write; also needs `usb.host`). Only the first disk is mounted. FAT's rename won't replace an existing file; `tb.fs.write` handles that. **Power:** the "USB-A power" setting is `auto` (default: on while the screen is on; in screen-off only while a USB keyboard is attached or an app has a device open, otherwise the disk is unmounted and 5 V cut), `on` or `off` (console `usb mode`).

### `tb.usb` additions

Devices now also carry `parent_addr` and `depth` (the hub tree), `funcs` (`"uvc,midi"`, `"-"`: what else the interfaces offer: `uvc`, `uac`, `midi`, `ecm`, `ncm`, `vendor`, `printer`) and, for serial devices, `chip` (`cdc-acm`, `cp210x`, `ch34x`, `ftdi`: all open like any serial device). New `kind` values: `gamepad`, `midi`, `video`, `audio`, `ethernet`. `status()` adds `enum_fail`, `oc` / `oc_events` (the controller's over-current flag; the board has no sense line, so expect 0), `brownouts` (a hint: several devices vanished together with 5 V on), `mouse_reports`, `pad_reports`, `raw`, `capturing`.

```lua
local d = usb.devices()[1]
local ds = usb.descriptors(d)                  -- parsed + raw (ds.device, ds.config)
for _, i in ipairs(ds.interfaces) do print(i.number, i.kind, #i.endpoints) end

local h = usb.raw(d)                           -- developer mode, asked in every run
local dev = h:control{ dir = "in", request = 6, value = 0x0100, length = 18 }   -- GET_DESCRIPTOR
assert(h:claim(0))                             -- a vendor interface no class driver holds
h:bulk(0x01, "hello")                          -- OUT: bytes sent
local back = h:bulk(0x81, 64, 500)             -- IN: up to 64 bytes, 500 ms
h:listen(0x83, function(s) print(#s) end)      -- keep an interrupt/bulk IN endpoint polled

local cap = usb.capture{ buffer_kb = 2048, snaplen = 256 }   -- every transfer, all devices
cap:on_transfer(function(t) print(t.kind, t.type, t.ep, t.len, t.data) end)  -- <= 20 a second
cap:stop(); print(cap:save("data:/usb.pcap"))  -- bytes, real path: open it in Wireshark
```

| Call | Returns / does |
|---|---|
| `descriptors(dev)` | `{vid, pid, usb, class, subclass, protocol, mps0, version, configs, maker, product, serial, power_ma, self_powered, remote_wakeup, device, config, interfaces = {{number, alt, class, subclass, protocol, kind, endpoints = {{address, dir, type, mps, interval}}}}}` from the cached descriptors (no bus traffic). `usb.host` |
| `raw(dev)` → raw handle | Needs `usb.raw:VVVV:PPPP` (that VID:PID, lower-case hex) or `usb.raw` (any device) in the manifest: **developer mode, and a prompt in every run** (never saved). Shows `USB-HOST` in the status bar while open |
| `h:control{dir, type, recipient, request, value, index, length \| data, timeout}` | `dir` `"in"` (default) / `"out"`, `type` `"standard"` / `"class"` / `"vendor"`, `recipient` `"device"` / `"interface"` / `"endpoint"` / `"other"`. IN → the data (≤ 248 bytes), OUT → bytes sent; or `nil, err` (`"stalled"`, `"timed out"`...). Works on any device: EP0 is shared with the class drivers. A control transfer can't be cancelled: on a timeout the call returns and the transfer is freed when it ends |
| `h:claim(iface [, alt])`, `h:release(iface)` | Bulk and interrupt endpoints need their interface claimed. Interfaces a class driver holds (a disk, a keyboard) are refused: `nil, "the interface is in use..."` |
| `h:bulk(ep, data \| length [, timeout])`, `h:interrupt(...)` | OUT (`ep < 0x80`) sends `data`, IN reads up to `length` (rounded up to whole packets on the bus). A timeout halts and flushes the endpoint, then clears it for the next transfer |
| `h:listen(ep, fn(s) [, length])` | Keeps one IN transfer queued on the endpoint; every packet calls `fn` |
| `h:descriptors()`, `h:close()`, `h.id` | |
| `gamepad(dev)` → handle | `state()` → `{buttons = {true, false, ...}, axes = {x, y, z, rx, ry, rz, slider, dial} (-1..1), hat = 0..7 (N, NE, E...) \| nil}`; `on_input(fn(state))`; `close()`. One app per gamepad. `usb.host` |
| `midi(dev)` → handle | USB-MIDI 1.0 streaming interface: `send(status, d1 [, d2])` or `send(bytes)` (channel messages), `on_message(fn(bytes))`, `close()`. `usb.host` |
| `capture{snaplen, buffer_kb, dev}` → handle | Logs every transfer the host library carries (class drivers and raw handles; descriptors of each device are added as GET_DESCRIPTOR records) into a PSRAM buffer (default 1 MB, up to 8 MB; it fills, then drops and counts). Needs `usb.raw` (it sees keystrokes too). `stats()` → `{running, records, bytes, dropped, buffer, secs}`, `stop()`, `save(path)` → bytes, real path (a pcap, `LINKTYPE_USB_LINUX_MMAPPED`: Wireshark opens it), `on_transfer(fn(t))` → `{t_ms, kind ("S"/"C"), type, ep, addr, status, len, setup (hex), data (first 16 bytes, hex)}`, at most 20 a second. One capture at a time. Status bar: `USB CAP` |

**Mice** move a pointer on the screen (a ringed dot that shows on the first movement and hides after 10 s; left button = press, a click wakes a dark screen). An app that opens a mouse with `on_report` gets its reports instead. **Keyboards** type like the Tab5 Keyboard; keypad digits, `.`, `/`, `-` and Enter map onto the main keys. **Serial chips** CP210x, CH34x and FTDI open like CDC-ACM devices (`set{baud=}` works on them). Disks may be FAT12/16/32 or **exFAT**. Not done (no device to test with): UVC webcams, UAC audio, CDC-ECM/NCM Ethernet (spike S15 in the plan).

## `tb.wifi`

```lua
local wifi = require "tb.wifi"
local aps = wifi.scan{ hidden = true }           -- waits ~3 s
for _, a in ipairs(aps) do print(a.ssid, a.bssid, a.channel, a.rssi, a.auth, a.phy) end
local h = wifi.monitor{ channel = 6, beacons = true, seconds = 10, file = "sd:/captures/b.pcap",
                        on_frame = function(f) print(f.rssi, f.subtype, #f.data) end }
```

Two kinds of call. **What esp_hosted forwards works with any C6 firmware**; **what needs our C6 firmware** (`monitor`, `survey`, `tx`, `espnow`, `csi`, `ftm`, Enterprise joins, the coexistence preference) returns `nil, "needs C6 firmware tab5os-c6-4"` on an older one. `wifi.caps()` says which is which: `{known, answered, proto, monitor, rawtx, espnow, csi, ftm, survey, enterprise, coex, need}`.

| Call | Permission | What it does |
|---|---|---|
| `status()` | — | `{state = "off"\|"idle"\|"scanning"\|"connecting"\|"connected"\|"online", ssid, bssid (with location.wifi), channel, rssi, ip, connect_ms, c6_up, c6_build, paused}` |
| `scan{passive, hidden, channel, dwell, dwell_min, ssid, bssid}` | `location.wifi` | Waits. `{ssid, bssid, channel, second ("above"\|"below"\|"none"), rssi, auth ("WPA2", "WPA2/WPA3", ...), cipher, group_cipher, phy ("bgn", "bgnax"), bandwidth (20\|40), country, wps, ftm, hidden, bss_color}`, strongest first. `dwell` is ms per channel |
| `survey{dwell = 120}` | `location.wifi` | C6 firmware. Airtime per channel 1–13: `{ch, frames, beacons, busy (%), rssi_max, noise}`. The station pauses for ~13 × dwell ms |
| `ftm(bssid, channel)` | `location.wifi` | C6 firmware. Range to an FTM responder: `{dist_cm, rtt_ns, status, entries}` |
| `ipinfo()` | — | `{ip, gw, mask, dns1, dns2, dhcp, ip6 = {...}}` (link-local first; SLAAC addresses when the router advertises) |
| `link([t])` | set: `wifi.manage` | Settings `{ps (0 none, 1 min modem, 2 max modem), tx_dbm (2–20, 0 default), protocols ("bgn", "bgnax"), bandwidth (20\|40), country, ipv6, coex (0 balance, 1 Wi-Fi, 2 BT), roam_11kv}`, saved and applied after every Wi-Fi start; second result: what the C6 runs now `{country, tx_dbm, max_tx_dbm, protocols, bandwidth, ps}` |
| `join{ssid, pass, priority, bssid, channel, hidden, wpa3, ip, gw, mask, dns, dns2, eap, identity, username, password, ca, cert, key}` | `wifi.manage` | Waits for the join to start. Saved with the network: a pinned BSSID/channel, WPA3-only, a static IPv4 address and DNS servers, Enterprise (`eap = "peap"\|"ttls"\|"tls"`, certificates as app paths: `sd:/certs/ca.pem`; needs C6 firmware). A missing `pass` keeps the saved one. Joining again without options drops them |
| `twt{wake_us, interval_us}` / `twt(false)` / `twt()` | `wifi.manage` | Wi-Fi 6 individual target wake time with an 11ax AP; returns `{active, status, wake_us, interval_us, setups, last}` |
| `ap{ssid, pass, channel, max, hidden, wpa3, sta = true, nat}` | `wifi.ap` | SoftAP (WPA2/WPA3 mixed; open without `pass`) with a DHCP server at 192.168.4.1. `sta = true` keeps the station (AP+STA; the AP follows its channel), `false` pauses it. `nat` routes clients through the station. Status bar: `AP <clients>`. Ends when the app stops |
| `ap_status()`, `ap_stop()` | `wifi.ap` | `{on, ssid, channel, ip, sta, nat, joins, clients = {{mac, rssi, ip}}}` |
| `monitor{channel \| hop = {1, 6, 11}, dwell, types = {"mgmt", "ctrl", "data", "misc"}, beacons, subtypes, mac, snaplen = 256, seconds, frames, file, on_frame}` | `wifi.monitor` (developer, asked every run) | C6 firmware. Promiscuous capture; **the station pauses** for the capture (and the dev server with it). `file` gets a pcap (radiotap: channel, signal, noise per frame) that Wireshark opens. `on_frame(f)` gets `{type, subtype, rssi, noise, channel, rate, len, data}`, at most 200 per second. Returns a handle: `h:status()` → `{on, frames, beacons, bytes, batches, lost_batches, c6_dropped, ring_dropped, pcap_frames, fps_peak, ms, lua_skipped, file}`, `h:stop()` (the station rejoins). Status bar: `MON` |
| `tx(frame [, {count, gap_ms, ap}])` | `wifi.tx` (developer, asked every run) | C6 firmware. Raw 802.11 frame through `esp_wifi_80211_tx` (beacons, probe requests/responses, action frames, non-QoS data). Deauthentication and disassociation frames are refused |
| `espnow{pmk, on_receive = fn(mac, data, info), on_sent = fn(mac, id, ok)}` | `wifi.espnow` | C6 firmware. Handle: `h:peer(mac [, {lmk, channel}])`, `h:unpeer(mac)`, `h:send(mac \| "broadcast", data)` → id (≤ 250 bytes), `h:status()`, `h:close()`. `info = {rssi, channel, broadcast}`. On the station's channel. Status bar: `ESPNOW` |
| `csi{mac, file, max_rate = 100, on_sample}` | `wifi.csi` | C6 firmware. Channel state information per received frame (from `mac` only, if given): `on_sample(s)` → `{mac, rssi, channel, rate, len, data}` (int8 imaginary/real pairs), at most 50 per second to Lua; `file` gets CSV lines. The first CSI session restarts Wi-Fi once (~1 s) to enable CSI in its init config. Status bar: `CSI` |
| `traffic()` | — | Bytes moved per owner by the modes above (ESP-NOW, raw TX). Sockets aren't attributed to apps |

One session of each kind (monitor, ESP-NOW, CSI, AP) at a time, system-wide; a second app gets `nil, "not available now"`. All of them end when their app stops (`res` shows `wifi … owner N` while held). Sample: the `nettools` app (Network Tools).

## `tb.usbdev`

USB-C device mode. The USB-C port is normally the USB console; a gadget takes it over (and the audio pins with it: no sound until it closes). One gadget at a time for the whole system: the status bar shows `USB-DEV`. Every call except `check` needs `usb.device` (asked once: "<App> wants to make the USB-C port act as a USB device (sound stops meanwhile).").

```lua
local ud = require "tb.usbdev"
print(ud.check{hid = {"keyboard"}, msc = true, cdc = true})   -- true 4 ""
local dev, err = ud.device{ hid = {"keyboard", "consumer"}, name = "My keys" }   -- waits ~0.1 s
if not dev then print(err) return end
dev:type("Hello{Enter}")               -- a macro, typed on the gadget's own task
dev:consumer(0xE9)                     -- volume up
dev:close()                            -- USB-C goes back to the console, audio comes back
```

- **Classes** in `device{...}`: `hid = {"keyboard", "mouse", "consumer", "gamepad"}` (or `true`: keyboard and mouse), `msc = true` (the SD card: `sd:/` is gone for every app until the computer ejects it, then it's back at once; the gadget stays up), `cdc = true` (the system console), `data = true` (a raw serial channel for the app), `ncm = true` (a network link: the Tab5 is 192.168.7.1 and gives the computer 192.168.7.2; `tbctl --host 192.168.7.1` works over it), `midi = true`, `vendor = true` (a raw bulk pair), `dfu = true` (signed firmware updates, as `tbctl ota`). Optional `name = "..."` (the product string) and `timeout = s` (go back to the console by itself after that many seconds; `dev:renew([s])` pushes it out).
- **What fits:** USB-C is full-speed with 4 IN endpoints for classes. HID (all four kinds together), MSC, MIDI and vendor take 1 each; CDC, data and NCM take 2; DFU none. `check{...}` says whether a set fits; `device{...}` returns `nil, "needs 6 IN endpoints..."` when it doesn't.
- **Methods:** `type(macro [, ms_per_key])` (text plus `{Enter}`, `{Tab}`, `{Esc}`, `{Bksp}`, arrows, `{Home}`, `{End}`, `{Del}`, `{F1}`–`{F12}`, `{Ctrl+c}`, `{Cmd+v}`, `{Alt+x}`, `{Shift+x}`, `{wait 250}`; US layout; returns at once, one macro at a time), `key(usage [, mods])`, `report(mods, {usages...})` (raw keyboard report; `{}` releases), `mouse{dx=, dy=, buttons=, wheel=, pan=}`, `consumer(usage)`, `gamepad{buttons=, x=, y=, z=, rz=, hat=}` (hat 0–7, 8 = centre), `leds()` (the computer's Num/Caps/Scroll Lock bits 1/2/4), `write("data"|"midi"|"vendor", s)` → bytes queued, `on_data(ch, fn(s))`, `status()` → `{mode, classes, mounted, msc, keys, ncm, deadline_ms, enter_ms, mount_ms, error...}`, `renew([s])`, `close()`. They raise "the USB gadget is closed" after `close()` or once it went back to the console.
- **Errors:** another app (or the console) holds USB-C: `nil, "USB-C device mode is held by owner N"`; this app already has one: `nil, "already open..."`. Methods return `nil, "not connected (or not in this gadget)"` while the computer hasn't configured the gadget yet.
- **macOS** asks once whether to allow a new accessory ("Allow accessories to connect"); until someone clicks Allow the gadget does nothing. The Tab5 keeps one identity for every class set, so once is enough.
- The gadget closes when the app stops. The Keyboard Bridge uses it for its USB target.

## Bluetooth: `tb.ble`

```lua
local ble = require "tb.ble"
for _, d in ipairs(ble.scan{ ms = 3000 }) do print(d.addr, d.rssi, d.name, d.legacy and "legacy" or d.phy) end
local c = ble.connect("c0:5e:a1:5e:00:01/r")            -- waits; nil, err on failure
c:discover()                                             -- services -> characteristics -> descriptors
local lvl = c:read(c:find("180f", "2a19"))
c:subscribe(c:find("180f", "2a19"), function(v) print("battery", v:byte()) end)
local srv = ble.gatt_server{ { uuid = "5ab50001-7ab5-4e0b-9c1e-1a2b3c4d5e6f", chars = {
    { uuid = "5ab50002-7ab5-4e0b-9c1e-1a2b3c4d5e6f", key = "msg", read = true, write = true, value = "hi" } } },
  on_write = function(key, data, conn) print(key, data) end }
local adv = ble.advertise{ legacy = true, connectable = true, name = "My Tab5", uuids = { "5ab50001-7ab5-4e0b-9c1e-1a2b3c4d5e6f" } }
```

The controller is the C6's (LE 5: 1M, 2M and coded PHY, extended and periodic advertising); the NimBLE host runs on the P4. Bluetooth is off until something turns it on (Settings, `ble.enable(true)`, or `ble.hid{}` and the Keyboard Bridge, which turn it on themselves). Addresses are `"aa:bb:cc:dd:ee:ff"` (public) or `"...ff/r"` (random). UUIDs are `"180f"`, `"0x180F"`, a number, or the 128-bit form. Data is a Lua string of bytes.

| Call | Returns / does |
|---|---|
| `status()` | `{mode = "off"\|"starting"\|"on"\|"hci", on, addr, adv_sets, adv_sets_used, adv_sets_host, max_adv_len, ext_adv, periodic, phy_2m, phy_coded, dle, privacy, max_conns, scanning, hci_open, io, le_features, needs_c6}`. `adv_sets` is what the controller reports (2 on `tab5os-c6-3`); `needs_c6` names the C6 image that adds more |
| `enable(on)` | Turns Bluetooth on or off (saved, as Settings does); waits up to ~3 s for it to start |
| `scan{ms = 3000, passive, phy = "1m"\|"coded"\|"both", duplicates = true, interval = 50, window = 30}` | Waits, then a list sorted by signal: `{addr, rssi, tx_power, name, connectable, scannable, directed, legacy, scan_response, truncated, phy, secondary_phy, sid, periodic_interval_ms, data, fields}` (`fields` = `parse(data)`; a scan response's fields are merged in). One scan at a time system-wide; up to 96 advertisers, 255 bytes of data each |
| `watch(opts, fn(adv))`, `unwatch()` | Reports as they arrive, at most one per advertiser per `opts.every` ms (500); `opts.ms` ends it (`fn(nil)` then) |
| `connect(addr, {timeout = 10000, phy = "1m"\|"2m"\|"coded", on_disconnect = fn(c, reason), on_encrypted = fn(c, ok, bonded), on_passkey = fn(kind, code)})` → conn | Waits. A running scan is stopped first (the controller can't do both). 3 connections at most (all roles together) |
| conn | `discover()` → services, each `{uuid, start, stop, chars = {{uuid, handle, props, props_text, descs}}}`; `find(svc, chr)`; `services([uuid])`, `characteristics(svc)`, `descriptors(chr)`; `read(chr \| handle)` (long values too, 512 B max); `write(chr, data [, {response = false}])` (long writes when it doesn't fit the MTU); `subscribe(chr, fn(data, indication) [, {indicate = true}])`, `unsubscribe(chr)`; `mtu()` (exchange); `phy("2m"\|"coded"\|"1m")`; `data_len([octets, time_us])`; `params{min_ms, max_ms, latency, timeout_ms}`; `secure()` (pair); `rssi()`; `info()` → `{peer, peer_id, central, encrypted, authenticated, bonded, key_size, mtu, interval_ms, latency, timeout_ms, tx_phy, rx_phy, rssi}`; `close()` |
| `bonds()`, `unbond(addr)` | Bonded peers (NimBLE keeps one bond per peer identity, 8 at most) |
| `set_io(caps)` | Pairing I/O: `"none"` (Just Works, the default), `"display"`, `"yesno"`, `"keyboard"`, `"kbd_display"`. With more than `"none"` the app's `on_passkey(kind, code)` answers: `"compare"` → return true to accept, `"display"` → show `code`, `"input"` → return the peer's code |
| `advertise{...}` → adv | Fields: `name`, `uuids`, `mfr = {company, data}`, `service_data = {uuid, data}`, `appearance`, `tx_power_field`, or `data` / `response` (raw). Options: `legacy` (31 bytes, every scanner sees it; the name moves to the scan response when it doesn't fit), `connectable`, `scannable`, `phy = "1m"\|"coded"`, `secondary_phy = "1m"\|"2m"\|"coded"`, `interval` (ms, 100), `tx_power` (dBm), `random_address`, `ms` (0: until stopped), `periodic = {interval = 200, data}` (extended, non-connectable only), `on_connect(conn)`, `on_disconnect(conn, reason)`. Extended sets carry up to the controller's `max_adv_len` (1650 B; 191 if connectable). `adv:update{...}`, `adv:stop()`. A connectable set advertises again after each connection ends. **Sets are limited by the controller:** past `status().adv_sets` it returns `nil, "no free advertising set: the controller has 2, all in use (more need C6 firmware tab5os-c6-4)"`; the Keyboard Bridge uses one while it is on |
| `build(fields)`, `parse(data)`, `ad(type, payload)`, `uuid_bytes(u)` | Advertising data (AD structures) both ways; `parse` also decodes iBeacon (`fields.ibeacon = {uuid, major, minor, power}`) and Eddystone (`fields.eddystone = {type = "uid"\|"url"\|"tlm", ...}`) |
| `beacon.ibeacon{uuid, major, minor, power}`, `beacon.eddystone_uid{namespace, instance, power}`, `beacon.eddystone_url{url, power}` | Advertising data; `beacon.start(kind, opts [, adv opts])` → adv (legacy, 200 ms) |
| `gatt_server{ {uuid, chars = { {uuid, key, read, write, write_nr, notify, indicate, security = "encrypted"\|"authenticated", value, max = 512, desc, on_read} }}, ..., on_write = fn(key, data, conn), on_subscribe = fn(key, conn, notify, indicate), on_read = fn(key, conn)}` → server | Up to 4 services and 16 characteristics per server, 4 servers; added at once (peers get Service Changed) and again after Bluetooth restarts. **Reads are answered from the value you set** (`server:set(key, v)`; a write from a peer updates it too), because the radio can't wait for Lua; `on_read = true` on a characteristic makes `on_read(key, conn)` run after each read. `server:get(key)`, `server:notify(key, v [, conn])` / `server:indicate(...)` → subscribers reached, `server:handle(key)`, `server:close()`. A UUID already in use (yours, another app's, or 1800/1801/180A/180F/1812) is refused. Advertise separately with `ble.advertise` |
| `hid{name = "Tab5 Keyboard", host = -1}` → hid | The Tab5 as one composite HID device (keyboard with LEDs, consumer keys, mouse with wheel and pan, 16-button gamepad), advertised until a host connects; LE Secure Connections, Just Works. Turns Bluetooth on. One owner at a time (the Keyboard Bridge, or one app). `hid:type(text)`, `hid:key("Enter" \| "a" \| usage [, "ctrl+shift"])`, `hid:press(mods, usages...)` / `hid:release()`, `hid:move(dx, dy [, buttons])`, `hid:click("left"\|"right"\|"middle")`, `hid:scroll(n [, pan])`, `hid:media("play"\|"next"\|"prev"\|"mute"\|"volup"\|"voldown"\|usage)`, `hid:gamepad{buttons, x, y, z, rz, hat}`, `hid:macro(steps [, gap_ms = 12])` (steps: `"text"`, `{key, mods, hold}`, `{delay = ms}`, `{move = {dx, dy}}`, `{click}`, `{scroll}`, `{media}`; played in the background, `hid:wait([ms])`, `hid:cancel()`), `hid:status()` → `{on, mine, bridge, advertising, connected, encrypted, subscribed, boot_protocol, leds, peer, host, hosts, reports, dropped, rejected, macro_left}`, `hid:hosts()` → `{index, addr, connected, selected}` (every host that bonded, 8 at most), `hid:select(n)` (only host `n` may connect; another one is disconnected after it identifies itself; -1 = any), `hid:forget(n)`, `hid:stop()`. `hid_device()` gives built-in apps a handle on the device the Keyboard Bridge started |
| `midi{name = "Tab5 MIDI", on_message = fn(bytes)}` → midi | BLE-MIDI 1.0 service plus its advertiser: `midi:send(bytes)`, `note_on(ch, note, vel)`, `note_off(ch, note)`, `cc(ch, n, v)`, `close()`; `midi_parse(packet)` |
| `uart{name = "Tab5 UART", on_data = fn(data, conn)}` → uart | Nordic UART service (6e400001-...): `uart:write(s [, chunk = 20])`, `close()` |
| `hci.open(fn(packet))` → hci | **Developer** (`ble.hci`). NimBLE stops (its connections, advertising and the Keyboard Bridge end), the controller stays up, and H4 packets go to `fn` (byte 1: 4 event, 2 ACL). `hci:send(packet)`, `hci:cmd(ogf, ocf [, params])` → status, return parameters (waits ≤ 1 s), `hci:close()` (NimBLE comes back in ~30 ms; no C6 restart). The status bar shows HCI. One session at a time system-wide |
| `capture.start([path = "data:/ble.btsnoop" [, max_bytes]])`, `capture.stop()`, `capture.status()` | **Developer** (`ble.hci`). Every HCI frame, in NimBLE and raw modes, to a btsnoop file (Wireshark opens it). The status bar shows SNOOP |

Everything an app opens (scans, connections, advertising sets, servers, the HID device, raw HCI) is closed when it stops. The status bar shows `BLE ADV` / `ADV n` while apps advertise, `HID` while a host is connected to the HID device. **Coexistence:** Bluetooth shares the C6's 2.4 GHz radio with Wi-Fi; scanning costs Wi-Fi throughput the most, so scan for short periods.

## Networking: `tb.net`, `tb.http`, `tb.ws`, `tb.mqtt`

All four modules require the `net` permission (silent, declared in `manifest.toml`). Every open socket belongs to the app and is closed automatically when the app exits. On the ESP32-P4, TLS (`https://`, `wss://`, `mqtts://`, `tls = true`) uses the system Mozilla CA bundle (`esp_crt_bundle_attach`).

- **`tb.net`** — `net.resolve(host)` → IP string; `net.tcp_connect(host, port [, {tls, sni, insecure, timeout_ms}])` → `sock` (`send`, `recv`, `recv_exact`, `recv_line`, `set_timeout`, `peer`, `is_open`, `close`); `net.tcp_listen(port [, {host, backlog}])` → `srv` (`accept`, `port`, `is_open`, `close`); `net.udp([port [, host]])` → `udp` (`send(data, host, port)`, `recv([max, timeout_ms])` → `data, ip, port`, `port`, `is_open`, `close`); plus `net.sha1(s)`, `net.b64enc(s)`, `net.b64dec(s)`, `net.random(n)`.
- **`tb.http`** — `http.request({method, url, headers, body, timeout_ms, max_bytes, insecure, follow_redirects, on_chunk} [, fn])` → `{status, status_text, headers, body} | nil, err`. Convenience wrappers: `http.get(url [, opts [, fn]])`, `http.post(url, body [, opts [, fn]])`, `http.put(...)`, `http.delete(...)`, `http.head(...)`, `http.urlencode(s)`, `http.build_query(t)`. Handles `Content-Length`, `Transfer-Encoding: chunked`, and 3xx redirects.
- **`tb.ws`** — `ws.connect(url [, {headers, protocols, timeout_ms, insecure}])` → `conn` (`send(data [, binary])`, `recv([timeout_ms])` → `data, "text"|"binary"`, `ping([s])`, `pong([s])`, `close([code, reason])`, `is_open()`). Handles RFC 6455 masking, `Sec-WebSocket-Accept` verification, fragmentation, and automatic Ping→Pong replies.
- **`tb.mqtt`** — `mqtt.connect(uri_or_opts [, opts])` → `cli` (MQTT 3.1.1 over `mqtt://` or `mqtts://`; supports `client_id`, `username`, `password`, `keepalive`, `clean_session`, `will`). Methods: `publish(topic, payload [, {qos, retain}])`, `subscribe(topic [, qos])`, `unsubscribe(topic)`, `on_message(fn(topic, payload, msg))`, `poll([timeout_ms])`, `ping()`, `close()`, `is_open()`.

## Permissions

**Built-in apps only: `system` and `files`.** They reach other apps' data, the whole SD card and the system settings, so only packages in the firmware image (`/sys/apps/...`) may hold them; they are granted without a prompt. The same id installed in `/sd/apps` gets "permission 'system' is only for built-in apps". `system` unlocks `tb.settings`, `tb.apps` (except opening files, which any app may do), `tb.term` and `tb.bridge`. `files` unlocks `tb.files` and four more `tb.fs` roots: `sd:/` (`/sd`), `usb:/` (`/usb`, when the USB stream mounts a drive), `appdata:/` (`/data/appdata`, every app's data) and `sys:/` (the read-only image bundle). `/data/perms`, `/data/net` and the rest of `/data` stay out of reach (App Manager edits permissions through `tb.apps`).

**Bluetooth:** `ble` (scan, connect, GATT client, bonds), `ble.peripheral` (advertise, GATT servers, MIDI, Nordic UART), `ble.hid` (the HID device; built-in apps holding `system` don't need it), `ble.hci` (raw HCI and capture: developer mode plus a prompt in every run, never saved).

Permissions must be declared in the manifest (12 at most). Using an undeclared one is an error. Port permissions are listed under [Ports](#ports-m6). Camera: `camera` (tb.camera, tb.media), `storage:pictures` (photos in `home:/pictures`), `storage:videos` (recordings in `home:/videos`). `net`, `notify` and `power.lock` are granted silently. Everything else asks the first time, with a dialog "Allow <App>?", "<App> wants to <what it does>." [Deny] [Allow] (for example "Recorder wants to use the microphones.", "Clock wants to keep running in the background."). An Allow is saved in `/data/perms/<id>`; a Deny lasts until the app restarts. To reset an app's answers, delete `/data/perms/<id>` (console: `fs rm /data/perms/<id>`). Audio: playing sound needs no permission; `tb.audio.record` (like `tb.media.claim("microphone")`) needs `microphone`.

**Wi-Fi:** `location.wifi` (scan, survey, FTM, a BSSID in `status()`), `wifi.ap`, `wifi.espnow`, `wifi.csi` ask once; `wifi.manage` (join, link settings, TWT) is for built-in apps only; `wifi.monitor` and `wifi.tx` need developer mode and ask in every run of the app (never saved).

## Packaging, signing and the dev loop

Use the `tab5` command from this SDK: `tab5 pack`, `tab5 sign`, `tab5 install`, `tab5 run --watch`,
`tab5 logs -f`, `tab5 repl`. See the [README](../README.md).

Packages install to `sd:/apps/` and replace an older version of the same app.

The REPL runs code on the app's own task between events. Expressions print their value; code that waits
(`timer.sleep`, dialogs) isn't allowed there.

**Safe mode** (after two failed boots, or chosen in recovery): only built-in apps launch, services don't
start, the last session isn't reopened, developer mode is suspended. The status bar shows SAFE MODE.

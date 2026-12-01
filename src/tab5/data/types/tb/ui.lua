---@meta

-- tb.ui: the app UI kit. Constructors called on `ui` return specs that a
-- container builds; the same names called as methods on a widget build at once.

---@class tb.ui
local ui = {}

---@alias tb.ui.ThemeColor "bg"|"surface"|"surface2"|"border"|"text"|"dim"|"text_dim"|"accent"|"on_accent"|"sel"|"ok"|"warn"|"err"
---A theme token (follows theme switches), `"#rrggbb"`, or `0xRRGGBB`.
---@alias tb.ui.Color tb.ui.ThemeColor|string|integer
---@alias tb.ui.Font "body"|"title"|"small"|"mono"|"big"|"huge"
---Horizontal `l`/`c`/`r` then vertical `t`/`m`/`b`; a leading `+` makes x, y relative to the previous text.
---@alias tb.ui.Align "lt"|"lm"|"lb"|"ct"|"cm"|"cb"|"rt"|"rm"|"rb"|"+lt"|"+lm"|"+lb"|"+ct"|"+cm"|"+cb"|"+rt"|"+rm"|"+rb"|string
---@alias tb.ui.TextStyle "body"|"title"|"display"|"dim"|"small"|"mono"
---@alias tb.ui.Kind "window"|"column"|"row"|"split"|"pane"|"text"|"field"|"button"|"toggle"|"list"|"code"|"progress"|"chart"|"keys"|"canvas"|"image"|"terminal"

-- ---- state / bind ----------------------------------------------------------------

---A binding marker from `s.bind.<key>`; pass it as a text's text or a list's items.
---@class tb.ui.Binding
---@field get fun(): any

---Reactive state: `s.key` reads/writes; `s.bind.key` is a binding to that key.
---@class tb.ui.State
---@field bind table<string, tb.ui.Binding>
---@field [string] any

-- ---- option tables ---------------------------------------------------------------

---Props every constructor accepts.
---@class tb.ui.CommonOpts
---@field id? string        # look it up later with win:find(id)
---@field grow? integer     # flex grow
---@field width? integer    # percent
---@field height? integer   # percent
---@field hidden? boolean
---@field focus? boolean

---A built-but-not-yet-placed spec (what `ui.text{...}` etc. return).
---@class tb.ui.Spec: tb.ui.CommonOpts
---@field kind tb.ui.Kind

---@class tb.ui.WindowOpts
---@field title? string     # default: the package name
---@field on_resize? fun(win: tb.ui.Window, w: integer, h: integer) # size in px once laid out, then on every change (split, overlay, full screen)
---@field [integer] tb.ui.Spec

---@class tb.ui.ContainerOpts: tb.ui.CommonOpts
---@field [integer] tb.ui.Spec

---@class tb.ui.SplitOpts: tb.ui.CommonOpts
---@field ratio? number     # left pane share, 0.1-0.9 (or 10-90); default 0.38
---@field sidebar? boolean|integer # left pane styled as a sidebar (default on)
---@field [integer] tb.ui.Spec # at most two children: left, right

---@class tb.ui.TextOpts: tb.ui.CommonOpts
---@field [1]? string|number|tb.ui.Binding # the text
---@field text? string|number|tb.ui.Binding
---@field style? tb.ui.TextStyle
---@field wrap? boolean
---@field ellipsis? boolean # one line, "…" past the width it gets (the row's rest with grow, else the full width); wrap wins

---@class tb.ui.FieldOpts: tb.ui.CommonOpts
---@field [1]? string       # placeholder
---@field placeholder? string
---@field text? string
---@field keys? boolean     # Up/Down/PgUp/PgDn go to on_key instead of moving focus
---@field password? boolean # show dots instead of the text (API level 3)
---@field on_submit? fun(w: tb.ui.Field, text: string)
---@field on_change? fun(w: tb.ui.Field, text: string)
---@field on_key? fun(w: tb.ui.Field, key: integer, name: string, mods: integer)

---@class tb.ui.ButtonOpts: tb.ui.CommonOpts
---@field [1]? string       # label
---@field text? string
---@field key? string       # window shortcut, e.g. "r"
---@field hint? string      # shown on the button; default key:upper()
---@field on_press? fun(w: tb.ui.Button)

---@class tb.ui.ToggleOpts: tb.ui.CommonOpts
---@field [1]? string       # label
---@field text? string
---@field value? boolean
---@field on_change? fun(w: tb.ui.Toggle, value: boolean)

---@class tb.ui.ListOpts: tb.ui.CommonOpts
---@field items? string[]|tb.ui.Binding # "text\thint" shows a right-aligned hint; 4096 max
---@field on_select? fun(w: tb.ui.List, i: integer, item: string?)
---@field on_activate? fun(w: tb.ui.List, i: integer, item: string?)
---@field style? "mono" # monospace rows (the hint keeps the small font; API level 2)

---@class tb.ui.CodeInfo
---@field line integer
---@field col integer
---@field lines integer
---@field modified boolean
---@field selection boolean

---@class tb.ui.CodeOpts: tb.ui.CommonOpts
---@field [1]? string       # initial text
---@field text? string
---@field lang? "lua"|"text"
---@field readonly? boolean
---@field numbers? boolean  # line numbers (default true)
---@field max_lines? integer # 0 = unlimited; else append() trims the top (scrollback)
---@field on_change? fun(w: tb.ui.CodeEditor, info: tb.ui.CodeInfo)

---@class tb.ui.TerminalTheme
---@field fg? integer       # 0xRRGGBB (default Ghostty's 0xc5c8c6)
---@field bg? integer       # default 0x1d1f21
---@field cursor? integer
---@field ansi? integer[]   # the 16 ANSI colors

---A terminal (API level 3): xterm-compatible emulator with truecolor, styled
---underlines, OSC 8 links, OSC 52 clipboard, synchronized output, mouse
---reporting, and the kitty keyboard and graphics protocols. Keys go to the
---host (or on_input), touch scrolls the history, long-press-drag copies,
---Ctrl+Shift+C/V copy and paste, Shift+PgUp/PgDn scroll.
---@class tb.ui.TerminalOpts: tb.ui.CommonOpts
---@field font? string             # app path of an LVGL binary font (monospace); default the system mono font
---@field font_bold? string
---@field font_italic? string
---@field font_bold_italic? string
---Fallback fonts for characters the faces lack (CJK, emoji), tried in order;
---up to 6 (LVGL fonts hold at most 1 MB of bitmaps, so big sets come in parts).
---Wide characters are centred in their two cells.
---@field font_fallback? string|string[]
---@field scrollback? integer      # lines, default 2000
---@field on_input? fun(t: tb.ui.Terminal, bytes: string)   # keys/replies when no stream is attached
---@field on_resize? fun(t: tb.ui.Terminal, cols: integer, rows: integer, px_w: integer, px_h: integer)
---@field on_title? fun(t: tb.ui.Terminal, title: string)
---@field on_bell? fun(t: tb.ui.Terminal)
---@field on_closed? fun(t: tb.ui.Terminal)                 # the attached stream ended
---@field on_notify? fun(t: tb.ui.Terminal, title: string, body: string)  # OSC 9 / 777
---@field on_link? fun(t: tb.ui.Terminal, uri: string)      # a tapped OSC 8 link

---@class tb.ui.ProgressOpts: tb.ui.CommonOpts
---@field value? integer    # default 0
---@field max? integer      # default 100

---@class tb.ui.ChartOpts: tb.ui.CommonOpts
---@field min? integer      # default 0
---@field max? integer      # default 100
---@field points? integer   # default 60

---@class tb.ui.KeysOpts: tb.ui.CommonOpts
---@field [1]? string       # hint text
---@field text? string
---@field on_key? fun(w: tb.ui.Keys, key: integer, text: string, mods: integer)

---@class tb.ui.CanvasOpts: tb.ui.CommonOpts
---@field on_draw? fun(c: tb.ui.Canvas, w: integer, h: integer)   # between begin() and commit()
---@field on_press? fun(c: tb.ui.Canvas, x: integer, y: integer)  # canvas coordinates
---@field on_resize? fun(c: tb.ui.Canvas, w: integer, h: integer) # then on_draw runs
---@field keys? boolean   # API 4: focusable; keys go to on_key
---@field on_key? fun(c: tb.ui.Canvas, key: integer, text: string, mods: integer) # mods: Aa 1, Sym 2, Ctrl 4, Alt 8
---@field drag? boolean   # API 4: on_drag / on_release while a touch moves and when it ends
---@field on_drag? fun(c: tb.ui.Canvas, x: integer, y: integer)
---@field on_release? fun(c: tb.ui.Canvas, x: integer, y: integer)

---@class tb.ui.ImageOpts: tb.ui.CommonOpts
---@field path? string      # loaded once the box has a size (errors are dropped; call load() to see them)
---@field on_press? fun(img: tb.ui.Image, x: integer, y: integer)  # box coordinates
---@field on_resize? fun(img: tb.ui.Image, w: integer, h: integer) # the picture isn't refitted: load() again here

---@class tb.ui.ImageInfo
---@field width integer     # the file's size
---@field height integer
---@field shown_w integer   # the size shown (fits the box, never enlarged)
---@field shown_h integer
---@field ms integer        # decode time
---@field hw boolean        # decoded by the hardware JPEG decoder

---@class tb.ui.PictureOpts
---@field width? integer    # fit inside width x height (never enlarged; 0/nil: 1280)
---@field height? integer
---@field crop? boolean     # fill width x height exactly, cutting the centre (square thumbnails)
---@field offset? integer   # the picture starts here in the file (art embedded in an MP3 / FLAC)
---@field length? integer   # and is this long (0/nil: to the end)

---A decoded picture for `c:image` (API level 4). Freed by `close()` or when collected; a frame on
---screen that draws it keeps it alive until it is replaced.
---@class tb.ui.Picture
local Picture = {}
---The decoded size (what `c:image` draws).
---@return integer w, integer h
function Picture:size() end
---@return tb.ui.ImageInfo
function Picture:info() end
function Picture:close() end

---@class tb.ui.CommandOpts
---@field id string         # < 24 chars; also passed to on_command
---@field title? string     # default: id
---@field keys? string      # e.g. "Ctrl+K"
---@field hidden? boolean   # keep out of the palette
---@field fn fun()

---@class tb.ui.DialogOpts
---@field title? string
---@field body? string
---@field buttons? string[] # default {"OK"}; up to 3 in a row; more (8 max, the rest dropped) or any "Name\thint" make a vertical choice list

---@class tb.ui.NotifyOpts
---@field title? string
---@field body? string
---@field actions? string[] # shown as dialog buttons
---@field on_action? fun(index: integer, action: string)
---@field led? string|integer
---@field timeout_ms? integer

-- ---- widgets ---------------------------------------------------------------------

---Any built widget. Builder methods add a child (on a split: to its right pane).
---@class tb.ui.Widget
---@field id integer
---@field kind tb.ui.Kind
local Widget = {}

---Add a column child.
---@param spec? tb.ui.ContainerOpts
---@return tb.ui.Widget
function Widget:column(spec) end
---Add a row child.
---@param spec? tb.ui.ContainerOpts
---@return tb.ui.Widget
function Widget:row(spec) end
---Add a split child (two panes).
---@param spec? tb.ui.SplitOpts
---@return tb.ui.Split
function Widget:split(spec) end
---Add a text child (alias of the builder form of `text`; use this, `text()` is the getter).
---@param spec tb.ui.TextOpts|string
---@return tb.ui.Text
function Widget:label(spec) end
---Add a field child.
---@param spec? tb.ui.FieldOpts|string
---@return tb.ui.Field
function Widget:field(spec) end
---Add a button child.
---@param spec tb.ui.ButtonOpts|string
---@return tb.ui.Button
function Widget:button(spec) end
---Add a toggle child.
---@param spec tb.ui.ToggleOpts|string
---@return tb.ui.Toggle
function Widget:toggle(spec) end
---Add a list child.
---@param spec? tb.ui.ListOpts
---@return tb.ui.List
function Widget:list(spec) end
---Add a code editor child.
---@param spec? tb.ui.CodeOpts
---@return tb.ui.CodeEditor
function Widget:code(spec) end
---Add a terminal child (API level 3).
---@param spec? tb.ui.TerminalOpts
---@return tb.ui.Terminal
function Widget:terminal(spec) end
---Add a progress bar child.
---@param spec? tb.ui.ProgressOpts
---@return tb.ui.Progress
function Widget:progress(spec) end
---Add a line chart child.
---@param spec? tb.ui.ChartOpts
---@return tb.ui.Chart
function Widget:chart(spec) end
---Add a key-capture child.
---@param spec? tb.ui.KeysOpts|string
---@return tb.ui.Keys
function Widget:keys(spec) end
---Add a canvas child.
---@param spec? tb.ui.CanvasOpts
---@return tb.ui.Canvas
function Widget:canvas(spec) end
---Add an image child.
---@param spec? tb.ui.ImageOpts
---@return tb.ui.Image
function Widget:image(spec) end

---Text getter (shadow copy, never waits). On a canvas `text(...)` draws instead.
---@return string?
function Widget:text() end
---Set the text (code editor: replaces it and clears undo).
---@param s any
function Widget:set_text(s) end
---Current value: toggle boolean, progress number, list selected index.
---@return any
function Widget:value() end
---Set the value (toggle boolean, progress number, list 1-based index).
---@param v any
function Widget:set_value(v) end
---Hide (default) or show with `hide(false)`.
---@param hidden? boolean
function Widget:hide(hidden) end
---Show the widget.
function Widget:show() end
---Give it keyboard focus.
function Widget:focus() end
---Delete it; later use raises an error.
function Widget:delete() end
---Set an event handler: `w:on("press", fn)` sets `on_press`.
---@param event "press"|"submit"|"change"|"select"|"activate"|"key"|"draw"|"resize"|string
---@param fn? function
---@return self
function Widget:on(event, fn) end
---Find a widget of the window by its spec `id`.
---@param id string
---@return tb.ui.Widget?
function Widget:find(id) end

---@class tb.ui.Window: tb.ui.Widget
local Window = {}
---Add a command to the palette and the hold-Alt overlay.
---@param t tb.ui.CommandOpts
function Window:command(t) end
---Add a hidden window shortcut.
---@param key string
---@param fn fun()
function Window:on_key(key, fn) end
---The window's size in px (0, 0 until the first on_resize).
---@return integer w, integer h
function Window:size() end
---True when the window is narrower than px (default 720): a split pane or an overlay. False until the size is known.
---@param px? integer
---@return boolean
function Window:compact(px) end

---Two panes. `split.left:hide(true)` collapses the sidebar (the right pane takes the width); hiding only what's inside leaves an empty strip.
---@class tb.ui.Split: tb.ui.Widget
---@field left tb.ui.Widget  # the left (sidebar) pane
---@field right tb.ui.Widget # the right pane; builder methods on the split add here
local Split = {}

---Changes the left pane's share of the width (API level 2).
---@param r number 0.1-0.9 (or 10-90 percent)
function Split:set_ratio(r) end

---@class tb.ui.Text: tb.ui.Widget

---@class tb.ui.Field: tb.ui.Widget
---@field on_submit? fun(w: tb.ui.Field, text: string)
---@field on_change? fun(w: tb.ui.Field, text: string)
---@field on_key? fun(w: tb.ui.Field, key: integer, name: string, mods: integer)
local Field = {}
---Change the hint shown while the field is empty.
---@param text? string
function Field:set_placeholder(text) end

---@class tb.ui.Button: tb.ui.Widget
---@field on_press? fun(w: tb.ui.Button)

---@class tb.ui.Toggle: tb.ui.Widget
---@field on_change? fun(w: tb.ui.Toggle, value: boolean)
local Toggle = {}
---@return boolean
function Toggle:value() end
---@param v boolean
function Toggle:set_value(v) end

---@class tb.ui.List: tb.ui.Widget
---@field on_select? fun(w: tb.ui.List, i: integer, item: string?)
---@field on_activate? fun(w: tb.ui.List, i: integer, item: string?)
local List = {}
---Selected 1-based index, or nil when empty.
---@return integer?
function List:value() end
---Select a 1-based index.
---@param i integer
function List:set_value(i) end
---Select a 1-based index (alias of set_value).
---@param i integer
function List:select(i) end
---Selected index and item.
---@return integer? index, string? item
function List:selected() end
---Replace the items.
---@param t string[]
function List:set_items(t) end
---Current items (shadow copy).
---@return string[]
function List:items() end

---@class tb.ui.Terminal: tb.ui.Widget
local Terminal = {}
---Feed bytes to the emulator (as if the host sent them).
---@param bytes string
function Terminal:write(bytes) end
---Connect a byte stream (an SSH channel's `ch:stream()`): output goes straight
---to the screen and keys/resizes to the stream, without passing through Lua. Waits.
---@param stream integer
---@return boolean ok
function Terminal:attach(stream) end
function Terminal:detach() end
---Send a key as if typed: "F1".."F12", "Esc", "Tab", "Enter", "Up", "PgUp", "Insert", ... or one character.
---@param name string
---@param mods? string|integer   # "ctrl", "alt", "shift", "ctrl+shift", or a TB_MOD mask
function Terminal:key(name, mods) end
---Paste text (bracketed when the host asked for it).
---@param text string
function Terminal:paste(text) end
---Scroll the history (+ = back).
---@param lines integer
function Terminal:scroll(lines) end
function Terminal:reset() end
---@return integer cols, integer rows
function Terminal:size() end
---The visible screen as text. Waits.
---@return string
function Terminal:text() end
---@param theme tb.ui.TerminalTheme
function Terminal:set_theme(theme) end

---@class tb.ui.CodeEditor: tb.ui.Widget
---@field on_change? fun(w: tb.ui.CodeEditor, info: tb.ui.CodeInfo)
local CodeEditor = {}
---Whole text. Waits.
---@return string
function CodeEditor:get_text() end
---Append at the end (follows it; trims the top with max_lines).
---@param s string
function CodeEditor:append(s) end
---Insert at the cursor.
---@param s string
function CodeEditor:insert(s) end
---Move the cursor.
---@param line integer
---@param col? integer
function CodeEditor:go_to(line, col) end
---Find and select the next match (wraps; case-insensitive unless s has capitals). Waits.
---@param s string
---@param backward? boolean
---@return boolean found
function CodeEditor:search(s, backward) end
---Undo.
function CodeEditor:undo() end
---Redo.
function CodeEditor:redo() end
---Scroll by lines.
---@param lines integer
function CodeEditor:scroll(lines) end
---Clear the modified flag.
function CodeEditor:mark_saved() end
---Modified since load / mark_saved (~60 ms behind).
---@return boolean
function CodeEditor:modified() end
---Cursor and size info (~60 ms behind).
---@return tb.ui.CodeInfo
function CodeEditor:info() end
---@param b boolean
function CodeEditor:set_readonly(b) end
---@param lang? "lua"|"text"
function CodeEditor:set_lang(lang) end
---Type keys as if from the keyboard (tests).
---@param s string
function CodeEditor:type_keys(s) end

---@class tb.ui.Progress: tb.ui.Widget
local Progress = {}
---@param n number
function Progress:set_value(n) end
---@param n integer
function Progress:set_max(n) end
---@return integer
function Progress:value() end

---@class tb.ui.Chart: tb.ui.Widget
local Chart = {}
---Replace the points (newest at the right edge; 1024 max).
---@param t number[]
function Chart:set_values(t) end
---Set the y range.
---@param lo number
---@param hi number
function Chart:set_range(lo, hi) end

---@class tb.ui.Keys: tb.ui.Widget
---@field on_key? fun(w: tb.ui.Keys, key: integer, text: string, mods: integer)

---A picture (JPEG, PNG, BMP) centred in a box that fills the width and the remaining height.
---@class tb.ui.Image: tb.ui.Widget
---@field on_press? fun(img: tb.ui.Image, x: integer, y: integer)
---@field on_resize? fun(img: tb.ui.Image, w: integer, h: integer)
local Image = {}
---Decode `path` and show it fitted inside the box (never enlarged). Waits (on the app's task; baseline JPEGs use
---the hardware decoder on the device, the rest stb_image). Files up to 12 MB / 16 MP. Raises on a bad path.
---@param path string
---@return tb.ui.ImageInfo? info
---@return string? err
function Image:load(path) end
---Remove the picture.
function Image:unload() end
---The box's size in px (0, 0 until laid out).
---@return integer w, integer h
function Image:size() end

---Drawing surface. Primitives return the canvas so they chain.
---@class tb.ui.Canvas: tb.ui.Widget
---@field on_draw? fun(c: tb.ui.Canvas, w: integer, h: integer)
---@field on_press? fun(c: tb.ui.Canvas, x: integer, y: integer)
---@field on_resize? fun(c: tb.ui.Canvas, w: integer, h: integer)
local Canvas = {}
---Size in px (0, 0 until laid out).
---@return integer w, integer h
function Canvas:size() end
---Start a frame (also resets alpha).
---@return self
function Canvas:begin() end
---Send the frame; false when nothing changed.
---@return boolean sent
function Canvas:commit() end
---Run on_draw between begin/commit; false if no on_draw, not laid out, or unchanged.
---@return boolean sent
function Canvas:redraw() end
---Opacity for what follows: 0-1 or 0-255 (reset by begin).
---@param a? number
---@return self
function Canvas:alpha(a) end
---Fill everything (default "bg"; ignores origin).
---@param col? tb.ui.Color
---@return self
function Canvas:clear(col) end
---Line (width default 2; round caps unless square).
---@param x1 number
---@param y1 number
---@param x2 number
---@param y2 number
---@param col? tb.ui.Color
---@param width? number
---@param square? boolean
---@return self
function Canvas:line(x1, y1, x2, y2, col, width, square) end
---Rectangle outline (width default 1).
---@param x number
---@param y number
---@param w number
---@param h number
---@param col? tb.ui.Color
---@param width? number
---@param radius? number
---@return self
function Canvas:rect(x, y, w, h, col, width, radius) end
---Filled rectangle.
---@param x number
---@param y number
---@param w number
---@param h number
---@param col? tb.ui.Color
---@param radius? number
---@return self
function Canvas:fill_rect(x, y, w, h, col, radius) end
---Circle outline (width default 1).
---@param x number
---@param y number
---@param r number
---@param col? tb.ui.Color
---@param width? number
---@return self
function Canvas:circle(x, y, r, col, width) end
---Filled circle.
---@param x number
---@param y number
---@param r number
---@param col? tb.ui.Color
---@return self
function Canvas:fill_circle(x, y, r, col) end
---Arc, degrees from 3 o'clock clockwise (width default 2).
---@param x number
---@param y number
---@param r number
---@param a0 number
---@param a1 number
---@param col? tb.ui.Color
---@param width? number
---@param round? boolean
---@return self
function Canvas:arc(x, y, r, a0, a1, col, width, round) end
---Filled triangle.
---@param x1 number
---@param y1 number
---@param x2 number
---@param y2 number
---@param x3 number
---@param y3 number
---@param col? tb.ui.Color
---@return self
function Canvas:tri(x1, y1, x2, y2, x3, y3, col) end
---Polyline through {x1, y1, x2, y2, ...} (width default 2).
---@param pts number[]
---@param col? tb.ui.Color
---@param width? number
---@param square? boolean
---@return self
function Canvas:poly(pts, col, width, square) end
---Draw text (font default "body", align default "lt").
---@param x number
---@param y number
---@param s any
---@param col? tb.ui.Color
---@param font? tb.ui.Font
---@param align? tb.ui.Align
---@return self
function Canvas:text(x, y, s, col, font, align) end
---Record what fn draws as a string, without touching the current frame.
---@param fn fun(c: tb.ui.Canvas)
---@return string
function Canvas:record(fn) end
---Draw a recording again.
---@param s string
---@return self
function Canvas:replay(s) end
---What was drawn since begin(), as a recording.
---@return string
function Canvas:snapshot() end
---Offset what follows (absolute, not nested).
---@param x number
---@param y number
---@return self
function Canvas:origin(x, y) end
---Replay a recording at x, y.
---@param s string
---@param x number
---@param y number
---@return self
function Canvas:sprite(s, x, y) end
---Draw a picture (`ui.picture`) with its top-left at x, y: its top-left w x h px (default: all of it),
---corners rounded by `radius`. API level 4.
---@param pic tb.ui.Picture
---@param x number
---@param y number
---@param radius? number
---@param w? number
---@param h? number
---@return self
function Canvas:image(pic, x, y, radius, w, h) end
---Call fn once per display frame (dt s, t ms), then on_draw; nil or fn returning false stops.
---@param fn? fun(c: tb.ui.Canvas, dt: number, t: integer): boolean?
---@return self
function Canvas:animate(fn) end
---@return boolean
function Canvas:animating() end
---Frames per second over the last second.
---@return number
function Canvas:fps() end
---UI-side paint time of the last frame, ms.
---@return number
function Canvas:draw_ms() end

-- ---- module functions --------------------------------------------------------------

---Create the app's window (one per app; raises in a service).
---@param spec? tb.ui.WindowOpts|string
---@return tb.ui.Window
function ui.window(spec) end

---Make a reactive state table.
---@param init? table<string, any>
---@return tb.ui.State
function ui.state(init) end

---Column spec.
---@param spec? tb.ui.ContainerOpts
---@return tb.ui.Spec
function ui.column(spec) end
---Row spec.
---@param spec? tb.ui.ContainerOpts
---@return tb.ui.Spec
function ui.row(spec) end
---Split spec (two children: left, right).
---@param spec? tb.ui.SplitOpts
---@return tb.ui.Spec
function ui.split(spec) end
---Text spec.
---@param spec tb.ui.TextOpts|string
---@return tb.ui.Spec
function ui.text(spec) end
---Text field spec.
---@param spec? tb.ui.FieldOpts|string
---@return tb.ui.Spec
function ui.field(spec) end
---Button spec.
---@param spec tb.ui.ButtonOpts|string
---@return tb.ui.Spec
function ui.button(spec) end
---Toggle spec.
---@param spec tb.ui.ToggleOpts|string
---@return tb.ui.Spec
function ui.toggle(spec) end
---List spec.
---@param spec? tb.ui.ListOpts
---@return tb.ui.Spec
function ui.list(spec) end
---Code editor spec.
---@param spec? tb.ui.CodeOpts
---@return tb.ui.Spec
function ui.code(spec) end
---Terminal spec (API level 3).
---@param spec? tb.ui.TerminalOpts
---@return tb.ui.Spec
function ui.terminal(spec) end
---Progress bar spec.
---@param spec? tb.ui.ProgressOpts
---@return tb.ui.Spec
function ui.progress(spec) end
---Line chart spec.
---@param spec? tb.ui.ChartOpts
---@return tb.ui.Spec
function ui.chart(spec) end
---Key-capture spec (takes every key while focused; Esc twice leaves).
---@param spec? tb.ui.KeysOpts|string
---@return tb.ui.Spec
function ui.keys(spec) end
---Canvas spec.
---@param spec? tb.ui.CanvasOpts
---@return tb.ui.Spec
function ui.canvas(spec) end
---Image spec.
---@param spec? tb.ui.ImageOpts
---@return tb.ui.Spec
function ui.image(spec) end
---Decode a JPEG, PNG or BMP (or one embedded at offset/length in a larger file) for `c:image`. Waits
---(baseline JPEGs use the hardware decoder on the device). API level 4.
---@param path string
---@param opts? tb.ui.PictureOpts
---@return tb.ui.Picture|nil pic, string? err
function ui.picture(path, opts) end

---Show a toast (default 2000 ms).
---@param text any
---@param ms? integer
function ui.toast(text, ms) end

---Width in px of one line of text, for laying out canvas text (API level 2).
---@param s string
---@param font? "body"|"title"|"small"|"mono"
---@return integer
function ui.text_width(s, font) end

---Modal dialog; 1-based button index, or nil on Esc. Waits. More than 3 buttons (8 max) or any
---"Name\thint" label show as a vertical choice list with the hint right-aligned.
---@param t tb.ui.DialogOpts|string  # table form, or the title
---@param body? string
---@param buttons? string[]
---@return integer?
---@overload fun(t: tb.ui.DialogOpts): integer?
function ui.dialog(t, body, buttons) end

---Cancel/OK dialog; true on OK. Waits.
---@param title string
---@param body? string
---@return boolean
function ui.confirm(title, body) end

---Bring the app's window forward.
function ui.show() end

---Screen rotation: 0, or 180 when turned upside down.
---@return 0|180
function ui.rotation() end

---Notification via tb.sys.notify; with actions, also a dialog (waits). Needs `notify`.
---@param opts tb.ui.NotifyOpts
---@return any ok
function ui.notify(opts) end

return ui

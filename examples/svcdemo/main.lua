-- The app side of the service demo: shows what the service wrote.
local ui    = require "tb.ui"
local fs    = require "tb.fs"
local timer = require "tb.timer"

local win = ui.window{
  title = "Service demo",
  ui.column{
    ui.text{ "Service demo", style = "title" },
    ui.text{ "", id = "n" },
    ui.text{ "The service runs headless (status bar: svc) and is woken every 20 s.", style = "dim", wrap = true },
  },
}
local label = win:find("n")
local function show() label:set_text(fs.read("data:/status.txt") or "The service hasn't run yet") end
show()
timer.every(1000, show)

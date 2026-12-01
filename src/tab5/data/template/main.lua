-- {{name}}: a window with a counter. Run it on a Tab5 with `tab5 run --watch`.
local ui    = require "tb.ui"
local kv    = require "tb.kv"
local timer = require "tb.timer"

local count = kv.get("count", 0)
local s = ui.state{ count = tostring(count), status = "Press N or tap +1" }

local function bump(n)
  count = count + n
  s.count = tostring(count)           -- every widget bound to s.bind.count updates
  kv.set("count", count)              -- data:/kv.tsv, survives restarts
  s.status = "Saved at " .. os.date("%H:%M:%S")
end

ui.window{ title = "{{name}}",
  ui.column{
    ui.text{ s.bind.count, style = "display" },
    ui.text{ s.bind.status, style = "dim" },
    ui.row{
      ui.button{ "+1", key = "n", hint = "N", on_press = function() bump(1) end },
      ui.button{ "Reset", key = "r", hint = "R", on_press = function() bump(-count) end },
    },
  },
}

-- Before the app is frozen off screen, and after it comes back.
function on_suspend() kv.set("count", count) end
function on_resume() s.status = "Welcome back" end

-- Manifest [[commands]] arrive here (command palette, `tab5 test`); a [[handlers]] entry
-- gets on_command("open", path) when another app opens a file with this one.
function on_command(id, arg)
  if id == "selfcheck" then
    local sc = require("tb.selfcheck").new()
    local before = count
    bump(1)
    sc:check("bump", count == before + 1 and s.count == tostring(count), "count " .. count)
    sc:check("saved", kv.get("count") == count)
    bump(-1)
    timer.sleep(10)                   -- handlers may wait; others keep running
    sc:pass("sleep")
    sc:done()
  end
end

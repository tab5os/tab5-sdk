-- Background worker: computes forever in one handler. On screen it takes what
-- the scheduler gives it; off screen the Background budget holds it to ~10% of
-- a core (Task Manager shows the time it was held back). Its label updates
-- each time the runtime sends its UI batch.
local ui    = require "tb.ui"
local timer = require "tb.timer"

local win = ui.window{
  title = "Background worker",
  ui.column{
    ui.text{ "Background worker", style = "title" },
    ui.text{ "0", id = "n", style = "mono" },
    ui.text{ "Computes without pause. Off screen it is held to its CPU budget.", style = "dim", wrap = true },
  },
}
local label = win:find("n")

timer.after(0, function()
  local n = 0
  while true do
    n = n + 1
    if n % 200000 == 0 then label:set_text(tostring(n)) end
  end
end)

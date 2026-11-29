---@meta

-- Optional global callbacks the Tab5OS runtime calls. Define them as globals
-- in your app (before the main chunk first waits). Each runs as its own handler.

---Called when a manifest `[[commands]]` entry is run from the palette (the app is launched first if needed).
---@param id string The command's `id`.
function on_command(id) end

---Called before the app freezes (off screen for 10 s without `background`); save state here.
function on_suspend() end

---Called when the app thaws, after `on_suspend` ran.
function on_resume() end

---Service only: called for each trigger while the service runs; the first call after a start gets the trigger that started it.
---@param name string "boot", "manual", "timer:15m", "gpio:bus.G48", ...
function on_trigger(name) end

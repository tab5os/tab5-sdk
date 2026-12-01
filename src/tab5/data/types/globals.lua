---@meta

-- Optional global callbacks the Tab5OS runtime calls. Define them as globals
-- in your app (before the main chunk first waits). Each runs as its own handler.

---Called when a manifest `[[commands]]` entry is run from the palette (the app is launched first if needed),
---or when another app opens a file this app handles (`[[handlers]]`, `tb.apps.open`). A command with an
---argument always comes here, even if a window command (`win:command`) has the same id.
---@param id string The command's `id`, or the handler's `command` ("open" by default).
---@param arg? string nil from the palette; for a handler, the file's path in this app's namespace.
function on_command(id, arg) end

---Called before the app freezes (off screen for 10 s without `background`); save state here.
function on_suspend() end

---Called when the app thaws, after `on_suspend` ran.
function on_resume() end

---Service only: called for each trigger while the service runs; the first call after a start gets the trigger that started it.
---@param name string "boot", "manual", "timer:15m", "gpio:bus.G48", ...
function on_trigger(name) end

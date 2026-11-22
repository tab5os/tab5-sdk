-- The headless side: no window. Counts its triggers in data:/status.txt and
-- keeps a 3 s timer (on the Service class's 1 s grid) so it stays alive.
local fs    = require "tb.fs"
local timer = require "tb.timer"
local sys   = require "tb.sys"

triggers, beats = 0, 0
print("SVC start class=" .. sys.app().class .. " service=" .. tostring(sys.app().service))

function on_trigger(why)
  triggers = triggers + 1
  fs.write("data:/status.txt", string.format("%d triggers, last: %s at %s", triggers, why, os.date("%H:%M:%S")))
  print("SVC trigger " .. why .. " " .. triggers)
end

timer.every(3000, function() beats = beats + 1 end)

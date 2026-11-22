-- Animator: redraws a frame counter and a spinner at 30 Hz, so a split pane
-- or an overlay keeps changing while another pane scrolls. It plays a "media"
-- audio stream (policy only until M6) and reports what the mixer tells it.
local ui    = require "tb.ui"
local timer = require "tb.timer"
local media = require "tb.media"

frames, suspends, resumes = 0, 0, 0          -- globals: read with `eval`
audio_events = {}
local spin = { "|", "/", "-", "\\" }

local win = ui.window{
  title = "Animator",
  ui.column{
    ui.text{ "Animator", style = "title" },
    ui.text{ "frame 0", id = "frame", style = "display" },
    ui.text{ "", id = "bar", style = "mono" },
    ui.text{ "audio: playing", id = "audio", style = "small" },
  },
}
local ftext, bar, atext = win:find("frame"), win:find("bar"), win:find("audio")

stream = media.audio("media", function(what)
  audio_events[#audio_events + 1] = what
  atext:set_text("audio: " .. what)
  print("ANIM audio " .. what)
end)

timer.every(33, function()
  frames = frames + 1
  ftext:set_text(string.format("frame %d %s", frames, spin[frames % 4 + 1]))
  local n = frames % 24
  bar:set_text(string.rep("=", n) .. ">" .. string.rep(" ", 24 - n))
end)

function on_suspend() suspends = suspends + 1; print("ANIM suspend " .. frames) end
function on_resume() resumes = resumes + 1; print("ANIM resume " .. frames) end

local cam
function on_command(id)
  if id == "camera" then
    local c, err, who = media.claim("camera")
    if c then cam = c end
    print("ANIM camera " .. (c and "ok" or (err .. " " .. tostring(who))))
  elseif id == "release" and cam then
    cam:release(); cam = nil
    print("ANIM camera released")
  end
end

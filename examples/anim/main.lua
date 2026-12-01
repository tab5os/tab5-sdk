-- Animator: four animated scenes on a ui.canvas, driven by c:animate (one
-- frame per display frame while on screen), with a readout of the frame
-- rate, the UI-side paint time and the Lua time per frame.
--   N / 1-4  scene: Orbits, Bounce, Wave, Sprites
--   + / -    more / fewer objects        P  pause       H  hide the readout
--   B        run the four-scene benchmark  (all in Ctrl+Space and hold-Alt)
-- Pausing stops the animation: a paused canvas costs nothing.
-- It also plays a "media" audio stream and can take the camera, to show the
-- sharing policy (inspect the globals below with `tab5 eval`).
local ui    = require "tb.ui"
local media = require "tb.media"

frames, suspends, resumes = 0, 0, 0          -- globals: read with `eval`
audio_events = {}
lua_ms = 0                                   -- Lua time of the last frame

local sin, cos, pi, floor, min, max, sqrt = math.sin, math.cos, math.pi, math.floor, math.min, math.max, math.sqrt
local clock = os.clock

local SCENES = { "Orbits", "Bounce", "Wave", "Sprites" }
local scene, paused, hud = 1, false, true
local counts = { 6, 14, 24, 40 }             -- objects per scene (+ / -)
local LIMITS = { { 1, 9 }, { 1, 60 }, { 8, 48 }, { 4, 400 } }
local t = 0                                  -- scene time, s
local audio_state = "playing"
local hud_text, hud_short, hud_t = "", "", 0
local W, H = 0, 0

local PAL = { "#f5a524", "#4cc2ff", "#ff6b8b", "#7ee081", "#b68cff", "#ffd166", "#5ce1e6", "#ff9f5a", "#9bb0ff" }

-- ---- scenes ------------------------------------------------------------------------------

-- Orbits: a sun, planets on tilted ellipses with fading trails, a moon.
local orbit = { trails = {} }
local function orbits_reset() orbit.trails = {} end
local function orbits_draw(c, cx, cy, R)
  c:alpha(0.18):fill_circle(cx, cy, R * 0.16, "#f5a524")
  c:alpha(1):fill_circle(cx, cy, R * 0.11, "#f5a524")
  local n = counts[1]
  for i = 1, n do
    local a = R * (0.2 + 0.8 * i / n)
    local b = a * 0.42
    local speed = 1.6 / (0.4 + i * 0.35)
    local ang = t * speed + i * 1.7
    local x, y = cx + a * cos(ang), cy + b * sin(ang)
    local tr = orbit.trails[i] or {}
    orbit.trails[i] = tr
    tr[#tr + 1] = { x, y }
    if #tr > 14 then table.remove(tr, 1) end
    c:alpha(0.35):circle(cx, cy, 0, "border", 1)        -- keeps record order stable
    for k = 2, #tr do
      c:alpha(k / #tr * 0.55):line(tr[k - 1][1], tr[k - 1][2], tr[k][1], tr[k][2], PAL[i], 3)
    end
    local pr = max(4, R * (0.025 + 0.012 * (i % 3)))
    c:alpha(1):fill_circle(x, y, pr, PAL[i])
    if i == 3 then
      local ma = t * 4.2
      c:fill_circle(x + pr * 2.4 * cos(ma), y + pr * 2.4 * sin(ma), max(2, pr * 0.35), "text")
    end
  end
end

-- Bounce: balls with gravity, walls, ball-to-ball collisions, floor shadows.
local balls = {}
local function bounce_reset()
  balls = {}
  local n = counts[2]
  local s = min(W, H)
  for i = 1, n do
    local r = s * (0.03 + 0.03 * ((i * 7) % 5) / 4)
    balls[i] = { x = W * (0.1 + 0.8 * ((i * 37) % 100) / 100), y = H * (0.1 + 0.4 * ((i * 53) % 100) / 100),
                 vx = s * (((i * 29) % 21) - 10) / 12, vy = 0, r = r, c = PAL[(i - 1) % #PAL + 1] }
  end
end
local function bounce_step(dt)
  local g, floor_y = min(W, H) * 2.4, H - 8
  for _, b in ipairs(balls) do
    b.vy = b.vy + g * dt
    b.x, b.y = b.x + b.vx * dt, b.y + b.vy * dt
    if b.y + b.r > floor_y then b.y = floor_y - b.r; b.vy = -b.vy * 0.86
      if math.abs(b.vy) < g * 0.12 then b.vy = -g * 0.75 end       -- keep them hopping
    end
    if b.x - b.r < 0 then b.x = b.r; b.vx = -b.vx end
    if b.x + b.r > W then b.x = W - b.r; b.vx = -b.vx end
  end
  for i = 1, #balls do
    local a = balls[i]
    for j = i + 1, #balls do
      local b = balls[j]
      local dx, dy = b.x - a.x, b.y - a.y
      local d2, rr = dx * dx + dy * dy, a.r + b.r
      if d2 < rr * rr and d2 > 0.01 then
        local d = sqrt(d2)
        local nx, ny = dx / d, dy / d
        local push = (rr - d) / 2
        a.x, a.y, b.x, b.y = a.x - nx * push, a.y - ny * push, b.x + nx * push, b.y + ny * push
        local rel = (a.vx - b.vx) * nx + (a.vy - b.vy) * ny
        if rel > 0 then
          a.vx, a.vy = a.vx - rel * nx, a.vy - rel * ny
          b.vx, b.vy = b.vx + rel * nx, b.vy + rel * ny
        end
      end
    end
  end
end
local function bounce_draw(c)
  local floor_y = H - 8
  c:fill_rect(0, floor_y, W, 2, "border")
  for _, b in ipairs(balls) do
    local h = max(0, floor_y - b.y - b.r)
    local k = 1 - min(1, h / H)
    c:alpha(0.10 + 0.25 * k):fill_rect(b.x - b.r * k, floor_y - 3, 2 * b.r * k, 4, "text", 2)
  end
  for _, b in ipairs(balls) do
    c:alpha(1):fill_circle(b.x, b.y, b.r, b.c)
    c:alpha(0.35):fill_circle(b.x - b.r * 0.35, b.y - b.r * 0.35, b.r * 0.3, "#ffffff")
  end
  c:alpha(1)
end

-- Wave: columns of bars rippling; the whole area changes every frame (the
-- worst case: a full repaint).
local function wave_draw(c)
  local n = counts[3]
  local gap = 4
  local bw = (W - 32 - gap * (n - 1)) / n
  local mid = H * 0.56
  for i = 1, n do
    local u = (i - 1) / max(1, n - 1)
    local v = sin(t * 2.3 + u * 7) * 0.55 + sin(t * 1.3 - u * 11) * 0.3 + sin(t * 4.1 + u * 3) * 0.15
    local h = H * 0.36 * math.abs(v) + 6
    local x = 16 + (i - 1) * (bw + gap)
    local colr = v > 0.45 and "err" or v > 0.1 and "warn" or v > -0.3 and "accent" or "ok"
    c:fill_rect(x, mid - h, bw, h, colr, 3)
    c:alpha(0.3):fill_rect(x, mid + 6, bw, h * 0.5, colr, 3):alpha(1)
  end
end

-- Sprites: one recording (a little ship) replayed at many places with
-- c:sprite: one record per sprite on the Lua side.
local sprite_recs, ships = nil, {}
local function sprite_rec(c, col)
  return c:record(function(c)
    c:alpha(0.22):fill_circle(0, 0, 15, col)
    c:alpha(1):fill_circle(0, 0, 8, col)
    c:alpha(0.8):fill_circle(-2, -2, 3, "#ffffff")
  end)
end
local function sprites_reset()
  ships = {}
  for i = 1, counts[4] do
    ships[i] = { a = i * 2.39996, r = 0.15 + 0.85 * ((i * 61) % 97) / 97, s = 0.4 + ((i * 13) % 7) / 7 }
  end
end
local function sprites_draw(c, cx, cy, R)
  sprite_recs = sprite_recs or { sprite_rec(c, "#4cc2ff"), sprite_rec(c, "#ff6b8b"), sprite_rec(c, "#ffd166") }
  local sx = W / (2 * R) * 0.95
  for i, s in ipairs(ships) do
    local a = s.a + t * s.s
    local r = R * s.r * (0.85 + 0.15 * sin(t * 1.7 + s.a))
    c:sprite(sprite_recs[i % 3 + 1], cx + r * cos(a) * sx, cy + r * sin(a))
  end
end

local function reset_scene()
  if scene == 1 then orbits_reset()
  elseif scene == 2 then bounce_reset()
  elseif scene == 4 then sprites_reset() end
end

-- ---- frame -------------------------------------------------------------------------------

local function draw(c, w, h)
  W, H = w, h
  local t0 = clock()
  c:clear("bg")
  local cx, cy, R = w / 2, h / 2 + 10, min(w / 2, h / 2) - 24
  if BENCH then BENCH(c, w, h)                -- a benchmark hook: `tab5 eval com.example.anim BENCH = fn`
  elseif scene == 1 then orbits_draw(c, cx, cy, R)
  elseif scene == 2 then bounce_draw(c)
  elseif scene == 3 then wave_draw(c)
  else sprites_draw(c, cx, cy, R) end
  if hud then
    local compact = w < 560
    c:text(16, 12, SCENES[scene], "text", compact and "body" or "title")
    if h >= 260 or paused then        -- an overlay corner: just the scene's name
      c:text(16, compact and 44 or 52, paused and "Paused · P resumes" or (compact and hud_short or hud_text), "dim", "small")
    end
    if not compact then c:text(w - 16, 12, "Audio " .. audio_state, "dim", "small", "rt") end
  end
  lua_ms = (clock() - t0) * 1000
end

local pick   -- forward
local win = ui.window{ title = "Animator", ui.canvas{ id = "cv", grow = 1, on_draw = draw,
  on_resize = function(c, w, h) W, H = w, h; reset_scene() end,
  on_press = function(c, x, y)
    if scene == 2 and #balls > 0 then
      -- Nudge nearby balls upward on touch in Bounce scene
      for _, b in ipairs(balls) do
        local dx, dy = b.x - x, b.y - y
        if dx * dx + dy * dy < 160 * 160 then b.vy = b.vy - 420; b.vx = b.vx + dx * 2 end
      end
    else
      pick(scene % #SCENES + 1)
    end
  end } }
local canvas = win:find("cv")

local function frame(c, dt, now)
  frames = frames + 1
  if not paused then
    t = t + dt
    if scene == 2 then bounce_step(dt) end
  end
  if now - hud_t >= 250 or now < hud_t then
    hud_t = now
    local fps = c:fps() >= 1 and string.format("%.0f", c:fps()) or "–"
    hud_text = string.format("%s fps · paint %.1f ms · Lua %.1f ms · %d %s", fps, c:draw_ms(), lua_ms,
                             counts[scene], scene == 3 and "bars" or scene == 1 and "planets" or "objects")
    hud_short = string.format("%s fps · %d %s", fps, counts[scene],
                              scene == 3 and "bars" or scene == 1 and "planets" or "objects")
  end
end
canvas:animate(frame)

local function set_paused(p)
  paused = p
  if paused then canvas:animate(nil) else canvas:animate(frame) end
  canvas:redraw()
end

pick = function(i) scene = i; reset_scene(); canvas:redraw() end
local function more(d)
  local lo, hi = LIMITS[scene][1], LIMITS[scene][2]
  local step = scene == 4 and max(4, counts[4] // 4) or (scene == 3 and 4 or 1)
  counts[scene] = max(lo, min(hi, counts[scene] + d * step))
  reset_scene()
  canvas:redraw()
end
local function run_benchmark()
  local saved, was_paused = scene, paused
  if paused then set_paused(false) end
  local results = {}
  local tmr = require "tb.timer"
  for i = 1, #SCENES do
    pick(i)
    tmr.sleep(1000)
    results[#results + 1] = string.format("%s: %.0f fps (paint %.1f ms)", SCENES[i], canvas:fps(), canvas:draw_ms())
  end
  pick(saved)
  if was_paused then set_paused(true) end
  ui.dialog("Benchmark", table.concat(results, "\n"), { "OK" })
end
win:command{ id = "next", title = "Next scene", keys = "n", fn = function() pick(scene % #SCENES + 1) end }
for i = 1, #SCENES do win:command{ id = "s" .. i, title = "Scene: " .. SCENES[i], keys = tostring(i), fn = function() pick(i) end } end
win:command{ id = "more", title = "More objects", keys = "+", fn = function() more(1) end }
win:on_key("=", function() more(1) end)
win:command{ id = "less", title = "Fewer objects", keys = "-", fn = function() more(-1) end }
win:command{ id = "pause", title = "Pause / resume", keys = "p", fn = function() set_paused(not paused) end }
win:command{ id = "hud", title = "Show / hide the readout", keys = "h", fn = function() hud = not hud; canvas:redraw() end }
win:command{ id = "bench", title = "Run the four-scene benchmark", keys = "b", fn = run_benchmark }

stream = media.audio("media", function(what)
  audio_events[#audio_events + 1] = what
  audio_state = what
  print("ANIM audio " .. what)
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
  elseif id == "selfcheck" then
    local sc = require("tb.selfcheck").new()
    local f0 = frames
    require("tb.timer").sleep(1000)
    local got = frames - f0
    sc:check("frames", got >= 20, string.format("%d frames in 1 s (%.0f fps, paint %.1f ms, Lua %.1f ms)", got,
                                                canvas:fps(), canvas:draw_ms(), lua_ms))
    sc:done()
  end
end

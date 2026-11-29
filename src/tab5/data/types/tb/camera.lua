---@meta

---The camera (SC202CS, 1280x720). Exclusive; needs `camera`.
---@class tb.camera
local camera = {}

---@class tb.camera.OpenOpts
---@field res? "720p"|"1280x720" Only 720p.
---@field hflip? boolean
---@field vflip? boolean

---@class tb.camera.PreviewRect
---@field x? integer Content coordinates, px (default 0).
---@field y? integer
---@field w? integer Omitted: to the edge.
---@field h? integer

---@class tb.camera.StillOpts
---@field res? "1600x900"|"1600x1200"
---@field width? integer
---@field height? integer

---@class tb.camera.RecordOpts
---@field bitrate? integer bit/s, default 6000000.
---@field fps? integer Default 30.
---@field gop? integer 0 = encoder default.
---@field max_secs? integer 0 = no limit.
---@field audio? boolean Also record audio.

---@class tb.camera.FrameStats
---@field frames integer
---@field fps number
---@field dropped integer
---@field errors integer
---@field width integer
---@field height integer
---@field shown integer
---@field plane_fps number
---@field visible boolean
---@field buffers integer
---@field held integer
---@field stills integer

---@class tb.camera.RecordStatus
---@field state "idle"|"recording"|"finishing"
---@field path string
---@field frames integer
---@field offered integer
---@field dropped integer Camera frames not encoded.
---@field ring_drops integer
---@field lost integer Frames the camera itself missed.
---@field band_lines integer
---@field errors integer
---@field idr integer
---@field bitrate integer
---@field bitrate_min integer
---@field target integer
---@field bytes integer
---@field written integer
---@field ring_fill integer Percent.
---@field ring_peak integer Percent.
---@field secs number
---@field fps number
---@field enc_ms number
---@field enc_ms_max number
---@field write_kbps integer
---@field write_ms_max integer
---@field arena_used integer
---@field err? string
---@field bands_lent boolean

---@class tb.camera.Probe
---@field ok boolean
---@field why? string Set when not ok.
---@field mp4 boolean
---@field size integer
---@field width integer
---@field height integer
---@field profile integer
---@field level integer
---@field sps integer
---@field pps integer
---@field frames integer
---@field sync integer
---@field secs number
---@field mdat_bytes integer
---@field first_idr boolean
---@field has_audio boolean
---@field audio_bytes integer

---@class tb.camera.Info
---@field open boolean
---@field mine boolean
---@field sensor string
---@field modes string[]
---@field internal_free integer
---@field psram_free integer
---@field buffer_bytes integer

---An open camera. Methods raise "camera is closed" once closed.
---@class tb.camera.Camera
local Camera = {}

---Place the live video in the window (scaled k/16, centred); returns the actual box. `false` hides it.
---@param rect? tb.camera.PreviewRect|false
---@return integer|nil x, integer|string y_or_err, integer? w, integer? h
function Camera:preview(rect) end

---Save a JPEG of the next frame; returns its size. Waits.
---@param path string
---@param opts? tb.camera.StillOpts
---@return integer|nil bytes, string? err
function Camera:still(path, opts) end

---Capture counters.
---@return tb.camera.FrameStats
function Camera:frame() end

---Start an H.264 recording to `.mp4` or `.h264`. Waits (~0.3 s).
---@param path string
---@param opts? tb.camera.RecordOpts
---@return true|nil ok, string? err
function Camera:record(path, opts) end

---Stop recording; returns the final status once the file is closed. Waits.
---@return tb.camera.RecordStatus|nil status, string? err
function Camera:stop_record() end

---Recording state and counters.
---@return tb.camera.RecordStatus
function Camera:record_status() end

---Close (finishes a recording first; also `__gc`, `__close`).
function Camera:close() end

---Open the camera. Waits (~0.1 s). Raises if this app already has it open.
---@param opts? tb.camera.OpenOpts
---@return tb.camera.Camera|nil cam, string? err `"busy"` when another app has it.
function camera.open(opts) end

---Read a recording back and check it. Needs `camera`.
---@param path string
---@return tb.camera.Probe
function camera.probe(path) end

---Camera state and memory.
---@return tb.camera.Info
function camera.info() end

return camera

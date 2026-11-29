---@meta

---Sharing policy for the camera, the microphone and audio output. The sound
---itself is `tb.audio`; the camera is `tb.camera`.
---@class tb.media
local media = {}

---@alias tb.media.Device "camera"|"microphone"
---@alias tb.media.Category
---| "media" # a new media stream pauses the other media streams
---| "voice" # ducks media by 12 dB while open
---| "alert" # ducks media by 12 dB while open
---@alias tb.media.Event "paused"|"ducked"|"unducked"

---An exclusive claim on a device. Freed on `release()`, `__gc` or app stop.
---@class tb.media.Claim
local Claim = {}

---Releases the claim (idempotent).
function Claim:release() end

---A policy stream. Freed on `close()`, `__gc` or app stop.
---@class tb.media.Stream
local Stream = {}

---Current state; returns nothing if the stream is gone. Raises once closed.
---@return "playing"|"paused" state, boolean ducked, integer gain_db
function Stream:state() end

---Takes the output back after being paused by another media stream.
function Stream:resume() end

---Closes the stream (idempotent).
function Stream:close() end

---Claims a device. Taken by another app: `nil, "busy", holder_name` (the user is offered a switch). Raises if this app already holds it. Needs `camera` / `microphone`.
---@param device tb.media.Device
---@return tb.media.Claim|nil claim, "busy"? err, string? holder
function media.claim(device) end

---Opens a policy stream; `fn(what)` hears about pauses and ducking.
---@param category? tb.media.Category Default "media".
---@param fn? fun(what: tb.media.Event)
---@return tb.media.Stream
function media.audio(category, fn) end

---Whether any app holds the device.
---@param device tb.media.Device
---@return boolean
function media.in_use(device) end

return media

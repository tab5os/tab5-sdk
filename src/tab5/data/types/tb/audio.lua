---@meta

---Sound out and in. Playing needs no permission; `record` needs `microphone`.
---@class tb.audio
local audio = {}

---@alias tb.audio.Category "media"|"voice"|"alert"
---@alias tb.audio.Event "paused"|"ducked"|"unducked"|"ended"|"stopped"|"error"
---@alias tb.audio.State "playing"|"paused"|"ended"|"stopped"|"error"

---@class tb.audio.PlayOpts
---@field category? tb.audio.Category Default `"media"`.
---@field volume? integer 0-100, default 100.
---@field loop? boolean
---@field on_event? fun(what: tb.audio.Event)

---Options for a PCM stream the app feeds (`audio.play{...}`).
---@class tb.audio.PcmOpts: tb.audio.PlayOpts
---@field rate? integer Hz, default 48000.
---@field channels? 1|2 Default 2.
---@field buffer_ms? integer Default 500.

---@class tb.audio.StreamInfo
---@field source "pcm"|"wav"|"tone"
---@field category tb.audio.Category
---@field rate integer
---@field channels integer
---@field position integer ms
---@field duration integer ms (0 when unknown)
---@field queued_ms integer
---@field volume integer
---@field starved integer
---@field ducked boolean

---A playing stream (WAV file, tone, or app-fed PCM); also a `tb.media` stream.
---@class tb.audio.Stream
local Stream = {}

---Pause.
function Stream:pause() end

---Resume (also takes the output back after a "paused" event).
function Stream:resume() end

---Stop; the stream ends with "stopped".
function Stream:stop() end

---Get or set this stream's volume (0-100).
---@param v? integer
---@return integer volume
function Stream:volume(v) end

---Seek (WAV); false if not possible.
---@param ms integer
---@return boolean ok
function Stream:seek(ms) end

---Position in ms.
---@return integer ms
function Stream:position() end

---Duration in ms, nil when unknown.
---@return integer|nil ms
function Stream:duration() end

---State, whether ducked, and the duck gain. Works after the end too.
---@return tb.audio.State state, boolean ducked, integer gain_db
function Stream:state() end

---Stream details, or nil once freed.
---@return tb.audio.StreamInfo|nil
function Stream:info() end

---Wait for the end. Waits.
---@return "ended"|"stopped"|"error" state
function Stream:wait() end

---Feed int16 little-endian interleaved PCM; returns bytes taken (0: full). PCM streams only.
---@param pcm string
---@return integer taken
function Stream:write(pcm) end

---Bytes `write` would take now.
---@return integer
function Stream:space() end

---No more data: the stream ends once the queue drains.
function Stream:finish() end

---Stop and forget (also on `__gc` and when the app stops).
function Stream:close() end

---@class tb.audio.RecordOpts
---@field path? string A `.wav` path; omitted: nothing is written.
---@field seconds? integer 0 = until stopped.
---@field rate? 48000|24000|16000|8000 Default 48000.
---@field channels? 1|2 Default 1.
---@field gain? number 0-37.5 dB.
---@field on_level? fun(rms_db: number, peak_db: number)
---@field level_ms? integer Default 100 (min 20).
---@field on_data? fun(pcm: string)
---@field data_ms? integer 20-1000, default 100.
---@field on_event? fun(what: "stopped"|"error")

---@class tb.audio.RecordInfo
---@field state "recording"|"stopped"
---@field ms? integer
---@field bytes? integer
---@field rate? integer
---@field channels? integer
---@field overruns? integer
---@field dropped? integer
---@field rms_db? number
---@field peak_db? number

---A recording.
---@class tb.audio.Recording
local Recording = {}

---Stop recording.
function Recording:stop() end

---Wait for the end. Waits.
---@return "stopped"|"error" state
function Recording:wait() end

---Current levels, or nothing once stopped.
---@return number? rms_db, number? peak_db
function Recording:level() end

---Recording state and counters.
---@return tb.audio.RecordInfo
function Recording:info() end

---Stop and forget (also on `__gc` and when the app stops).
function Recording:close() end

---@class tb.audio.WavInfo
---@field rate integer
---@field channels integer
---@field ms integer

---@class tb.audio.Tags
---@field title? string
---@field artist? string
---@field album? string
---@field year? string
---@field track? string
---@field genre? string

---@class tb.audio.Status
---@field route "speaker"|"headphones"
---@field hp_det integer
---@field hw boolean
---@field tx boolean
---@field mic boolean
---@field speaker boolean
---@field clock string
---@field underruns integer
---@field starved integer
---@field streams integer
---@field volume integer
---@field loop_max_us integer
---@field blocks integer
---@field codec_errors integer
---@field iram_free integer
---@field iram_min integer

---Play a WAV file (16-bit PCM, 8-96 kHz), or with a table open a PCM stream the app feeds.
---@overload fun(opts: tb.audio.PcmOpts, play_opts?: tb.audio.PlayOpts): tb.audio.Stream|nil, string?
---@param path string
---@param opts? tb.audio.PlayOpts
---@return tb.audio.Stream|nil stream, string? err
function audio.play(path, opts) end

---Play a sine (20-20000 Hz, 1-600000 ms).
---@param hz integer
---@param ms integer
---@param opts? tb.audio.PlayOpts
---@return tb.audio.Stream|nil stream, string? err
function audio.tone(hz, ms, opts) end

---Record from the mics; one at a time. Needs `microphone`.
---@param opts? tb.audio.RecordOpts
---@return tb.audio.Recording|nil rec, string? err `"busy"` when another app has the mic.
function audio.record(opts) end

---Current output.
---@return "speaker"|"headphones"
function audio.route() end

---Get or set the master volume (0-100, saved).
---@param v? integer
---@return integer volume
function audio.volume(v) end

---WAV format and length.
---@param path string
---@return tb.audio.WavInfo|nil info, string? err
function audio.info(path) end

---Metadata tags of a file (fields missing when absent).
---@param path string
---@return tb.audio.Tags|nil tags, string? err
function audio.tags(path) end

---Audio system state.
---@return tb.audio.Status
function audio.status() end

return audio

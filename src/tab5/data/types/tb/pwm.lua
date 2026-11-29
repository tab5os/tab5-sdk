---@meta

---PWM outputs (LEDC): up to 7 channels at up to 3 different frequencies. Needs `gpio:<port>`.
---@class tb.pwm
local pwm = {}

---@class tb.pwm.OpenOpts
---@field freq? number 1 Hz..20 MHz, default 1000.
---@field duty? number 0..1, default 0.5.

---An open PWM channel. Closes on `close()`, `__gc` and app stop.
---@class tb.pwm.Channel
local Channel = {}

---Sets the duty (0..1), or returns it when called without an argument.
---@param d? number
---@return number? duty
function Channel:duty(d) end

---Sets the frequency (1 Hz..20 MHz), or returns it when called without an argument.
---@param hz? number
---@return integer? hz
function Channel:freq(hz) end

---Closes the channel (idempotent).
function Channel:close() end

---Opens a PWM output. Second result: a strapping-pin warning. Needs `gpio:<port>`.
---@param pin tb.gpio.PinName|string
---@param freq_or_opts? number|tb.pwm.OpenOpts Default 1000 Hz.
---@param duty? number 0..1, default 0.5.
---@return tb.pwm.Channel ch, string? warning
function pwm.open(pin, freq_or_opts, duty) end

return pwm

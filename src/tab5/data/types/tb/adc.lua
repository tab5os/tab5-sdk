---@meta

---ADC on bus.G16, bus.G17, bus.G51, bus.G52 and ext.G49 (12 dB attenuation,
---about 0-3.1 V, calibrated). Needs `gpio:<port>`.
---@class tb.adc
local adc = {}

---@alias tb.adc.Pin "bus.G16"|"bus.G17"|"bus.G51"|"bus.G52"|"ext.G49"

---An open ADC channel (holds the pin and EXT5V). Closes on `close()`, `__gc` and app stop.
---@class tb.adc.Channel
local Channel = {}

---Averaged reading.
---@param samples? integer 1..64, default 8.
---@return integer|nil mv, integer|string|nil raw_or_err
function Channel:read(samples) end

---Closes the channel (idempotent).
function Channel:close() end

---One reading; claims the pin for the read only (no EXT5V). Raises if the pin is held. Needs `gpio:<port>`.
---@param pin tb.adc.Pin
---@param samples? integer 1..64, default 8.
---@return integer|nil mv, integer|string|nil raw_or_err
function adc.read(pin, samples) end

---Opens a channel for repeated reads. Needs `gpio:<port>`.
---@param pin tb.adc.Pin
---@return tb.adc.Channel
function adc.open(pin) end

return adc

---@meta

---SPI2 on the M5-Bus: MOSI G18, MISO G19, SCK G5; CS is any free port pin. Needs `spi:bus`.
---Bytes are a string or a table of integers, 4096 max.
---@class tb.spi
local spi = {}

---@class tb.spi.OpenOpts
---@field cs tb.gpio.PinName|string Chip-select pin (required).
---@field mode? integer 0..3, default 0.
---@field hz? number 100 kHz..40 MHz, default 1e6.

---An SPI device. Closes on `close()`, `__gc` and app stop.
---@class tb.spi.Device
local Device = {}

---Full-duplex transfer; returns the bytes clocked in.
---@param bytes string|integer[]
---@return integer[]|nil bytes, string? err
function Device:transfer(bytes) end

---Writes bytes, discarding input.
---@param bytes string|integer[]
---@return true|nil ok, string? err
function Device:write(bytes) end

---Reads `n` bytes (1..4096), clocking out `fill`.
---@param n integer
---@param fill? integer Default 0xFF.
---@return integer[]|nil bytes, string? err
function Device:read(n, fill) end

---Closes the device (idempotent).
function Device:close() end

---Opens a device. Second result: a strapping-pin warning when CS is one. Needs `spi:bus`.
---@param bus "bus"
---@param opts tb.spi.OpenOpts
---@return tb.spi.Device dev, string? warning
function spi.open(bus, opts) end

return spi

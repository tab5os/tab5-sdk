---@meta

---I2C devices. Needs `i2c:<bus>`. Transfers and scans wait for the port worker.
---Bytes are a string or a table of integers, 256 max. Errors: `nil, "nack"|"timeout"|"busy"|...`.
---@class tb.i2c
local i2c = {}

---@alias tb.i2c.Bus
---| "porta" # Grove (G53/G54), all addresses, 10 kHz-1 MHz
---| "sys"   # internal bus (also on the M5-Bus), free addresses only, 400 kHz max
---| "kbd"   # side header, free addresses only (keyboard is 0x6D), 400 kHz max

---@alias tb.i2c.Bytes string|integer[]

---@class tb.i2c.OpenOpts
---@field speed? integer Hz, default 100000.

---An I2C device (holds its address and EXT5V). Closes on `close()`, `__gc` and app stop.
---@class tb.i2c.Device
local Device = {}

---Writes bytes. Waits.
---@param bytes tb.i2c.Bytes
---@return true|nil ok, string? err
function Device:write(bytes) end

---Reads `n` bytes (1..256). Waits.
---@param n integer
---@return integer[]|nil bytes, string? err
function Device:read(n) end

---Writes then reads with a repeated start. Waits.
---@param bytes tb.i2c.Bytes
---@param n integer 1..256
---@return integer[]|nil bytes, string? err
function Device:writeread(bytes, n) end

---Closes the device (idempotent).
function Device:close() end

---Opens a device at `addr` (0x08..0x77). Raises if taken or reserved. Needs `i2c:<bus>`.
---@param bus tb.i2c.Bus
---@param addr integer
---@param opts? tb.i2c.OpenOpts
---@return tb.i2c.Device
function i2c.open(bus, addr, opts) end

---Probes every free address. `nil, "bus stuck (a line is held low)"` etc. on failure. Waits. Needs `i2c:<bus>`.
---@param bus tb.i2c.Bus
---@return integer[]|nil addresses, string? err
function i2c.scan(bus) end

---Bus names.
---@return tb.i2c.Bus[]
function i2c.buses() end

return i2c

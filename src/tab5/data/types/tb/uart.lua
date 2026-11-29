---@meta

---UARTs on the expansion ports. Needs `uart:<port>`.
---@class tb.uart
local uart = {}

---@alias tb.uart.PortName
---| "bus"   # M5-Bus G37 TX / G38 RX (strapping pins)
---| "debug" # M5-Bus G6 TX / G7 RX
---| "porta" # Grove G53 TX (white) / G54 RX (yellow)

---@class tb.uart.OpenOpts
---@field baud? integer 300..5000000, default 115200 (rs485: 9600).
---@field bits? integer 5..8, default 8.
---@field parity? "none"|"even"|"odd" Default "none".
---@field stop? 1|2 Default 1.

---An open UART. Closes on `close()`, `__gc` and app stop.
---@class tb.uart.Port
local Port = {}

---Writes bytes (4096 max).
---@param bytes string|integer[]
---@return integer n Bytes written.
function Port:write(bytes) end

---Without a timeout returns what is buffered now (maybe ""); with one waits for `max` bytes or the timeout. Raises while a data callback is set. Waits (with a timeout).
---@param max? integer 1..4096, default 256.
---@param timeout_ms? integer 0..60000, default 0.
---@return string data
function Port:read(max, timeout_ms) end

---Bytes buffered now.
---@return integer
function Port:available() end

---Calls `fn` with each chunk received; `nil` stops.
---@param fn fun(n: integer, data: string)|nil
function Port:on_data(fn) end

---Calls `fn` with each line received (CR dropped, 255 max); `nil` stops.
---@param fn fun(n: integer, line: string)|nil
function Port:on_line(fn) end

---Closes the port (idempotent).
function Port:close() end

---Opens a UART. Second result: a strapping-pin warning for "bus". Needs `uart:<port>`.
---@param port tb.uart.PortName
---@param opts? tb.uart.OpenOpts
---@return tb.uart.Port port, string? warning
function uart.open(port, opts) end

return uart

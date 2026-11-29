---@meta

---The RS-485 port (half duplex, DIR on G34 driven as RTS). Termination is the
---120 ohm DIP switch, not software (a `term` option raises). Needs `rs485`.
---@class tb.rs485
local rs485 = {}

---An open RS-485 port: the UART methods plus `request`.
---@class tb.rs485.Port: tb.uart.Port
local Port = {}

---Drops stale input, sends `frame`, then collects the reply until 3.5 characters of silence. Waits.
---@param frame string|integer[]
---@param timeout_ms? integer 1..60000, default 1000.
---@param max? integer 1..4096, default 256.
---@return string|nil reply, "timeout"? err
function Port:request(frame, timeout_ms, max) end

---Opens the port (one at a time system-wide). Needs `rs485`.
---@param opts? tb.uart.OpenOpts baud defaults to 9600.
---@return tb.rs485.Port
function rs485.open(opts) end

---Modbus RTU CRC-16 (append low byte first).
---@param bytes string|integer[]
---@return integer crc
function rs485.crc16(bytes) end

return rs485

---@meta

-- RFC 6455 WebSocket client over tb.net (ws:// and wss://). Calls block the
-- app's task (no yielding). Pings from the server are answered inside `recv`.

---@class tb.ws.Opts
---@field headers? table<string, string|number> Extra handshake headers.
---@field protocols? string[] Sec-WebSocket-Protocol offers.
---@field timeout_ms? integer Connect and default I/O timeout. Default 10000.
---@field insecure? boolean Skip TLS certificate verification.

---@class tb.ws.Conn
---@field protocol string? Subprotocol the server chose.
---@field headers table<string, string> Handshake response headers (lower-case names).
local Conn = {}

---Send a text frame, or a binary one when `binary` is true. Blocks.
---@param data any Converted with tostring.
---@param binary? boolean
---@return true|nil ok, string? err
function Conn:send(data, binary) end

---Receive one whole message (fragments joined, 2 MB max per frame). Blocks.
---@param timeout_ms? integer Default: the connect timeout.
---@return string|nil data, "text"|"binary"|string kind_or_err "timeout"|"closed"|"protocol error"|...
function Conn:recv(timeout_ms) end

---Send a ping. Blocks.
---@param payload? string
---@return true|nil ok, string? err
function Conn:ping(payload) end

---Send a pong. Blocks.
---@param payload? string
---@return true|nil ok, string? err
function Conn:pong(payload) end

---Send a close frame (with `code` and `reason` if given) and close the socket.
---@param code? integer
---@param reason? string
function Conn:close(code, reason) end

---@return boolean
function Conn:is_open() end

---@class tb.ws
local ws = {}

---Connect and complete the handshake. Blocks. Needs `net`.
---@param url string "ws://host[:port]/path" or "wss://..."
---@param opts? tb.ws.Opts
---@return tb.ws.Conn|nil conn, string? err
function ws.connect(url, opts) end

return ws

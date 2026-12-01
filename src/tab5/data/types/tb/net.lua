---@meta

-- Socket calls block the app's task until done or timed out (they do not yield
-- to other handlers). Errors return `nil, msg`; msg is "timeout", "closed",
-- "dns lookup failed", "too many open sockets", "bad port" or an errno text.

---@class tb.net.ConnectOpts
---@field tls? boolean Use TLS (system Mozilla CA bundle). Default false.
---@field sni? string Server name for TLS (and certificate check).
---@field insecure? boolean Skip TLS certificate verification.
---@field timeout_ms? integer Connect timeout and the socket's default I/O timeout. Default 10000, min 100.

---@class tb.net.ListenOpts
---@field host? string Local IPv4 address to bind. Default "0.0.0.0".
---@field backlog? integer Listen backlog. Default 4.
---@field reuse? boolean Set SO_REUSEADDR. Default true.

---A TCP (or TLS) stream socket.
---@class tb.net.Sock
local Sock = {}

---Send bytes. Blocks up to the timeout.
---@param data string
---@param timeout_ms? integer Default: the socket's timeout.
---@return integer|nil sent, string? err
function Sock:send(data, timeout_ms) end

---Receive up to `max` bytes (1..65536, default 4096). Blocks up to the timeout.
---@param max? integer
---@param timeout_ms? integer
---@return string|nil data, string? err "timeout"|"closed"|...
function Sock:recv(max, timeout_ms) end

---Receive exactly `n` bytes (2 MB max). Blocks up to the timeout.
---@param n integer
---@param timeout_ms? integer
---@return string|nil data, string? err
function Sock:recv_exact(n, timeout_ms) end

---Receive one line (LF, a trailing CR dropped); `max` 16..65536, default 8192. Blocks.
---@param max? integer
---@param timeout_ms? integer
---@return string|nil line, string? err "timeout"|"closed"|"line too long"|...
function Sock:recv_line(max, timeout_ms) end

---Set the default I/O timeout (min 10 ms).
---@param ms integer
function Sock:set_timeout(ms) end

---Peer address (for TLS sockets: the host name as given).
---@return string|nil ip, integer|string port_or_err
function Sock:peer() end

---@return boolean
function Sock:is_open() end

function Sock:close() end

---A listening TCP socket.
---@class tb.net.Server
local Server = {}

---Wait for a client. Blocks up to `timeout_ms` (default 10000).
---@param timeout_ms? integer
---@return tb.net.Sock|nil sock, string? err
function Server:accept(timeout_ms) end

---Bound local port (useful after listening on port 0).
---@return integer|nil port, string? err
function Server:port() end

---@return boolean
function Server:is_open() end

function Server:close() end

---A UDP socket (broadcast enabled).
---@class tb.net.Udp
local Udp = {}

---Send a datagram to host (IPv4 or name) and port.
---@param data string
---@param host string
---@param port integer
---@return integer|nil sent, string? err
function Udp:send(data, host, port) end

---Receive one datagram (`max` 1..65535, default 2048; timeout default 10000). Blocks.
---@param max? integer
---@param timeout_ms? integer
---@return string|nil data, string ip_or_err, integer? port
function Udp:recv(max, timeout_ms) end

---Bound local port.
---@return integer|nil port, string? err
function Udp:port() end

---@return boolean
function Udp:is_open() end

function Udp:close() end

---@class tb.net
local net = {}

---Resolve a host name to an IP string (IPv4 unless family says otherwise;
---tailnet names too while Tailscale runs). Blocks. Needs `net`.
---@param host string
---@param family? integer  # 4 (default), 6, or 0 for either
---@return string|nil ip, string? err
function net.resolve(host, family) end

---Open a TCP or TLS connection. Blocks up to the timeout. Needs `net`.
---@param host string
---@param port integer
---@param opts? tb.net.ConnectOpts
---@return tb.net.Sock|nil sock, string? err
function net.tcp_connect(host, port, opts) end

---Listen for TCP connections (port 0 picks one). Needs `net`.
---@param port integer
---@param opts? tb.net.ListenOpts
---@return tb.net.Server|nil srv, string? err
function net.tcp_listen(port, opts) end

---Open a UDP socket bound to port (default 0: any) and host (default "0.0.0.0"). Needs `net`.
---@param port? integer
---@param host? string
---@return tb.net.Udp|nil udp, string? err
function net.udp(port, host) end

---SHA-1 digest (20 raw bytes). No permission.
---@param data string
---@return string digest
function net.sha1(data) end

---Base64-encode. No permission.
---@param data string
---@return string
function net.b64enc(data) end

---Base64-decode (whitespace ignored). No permission.
---@param s string
---@return string|nil data, string? err "invalid base64"
function net.b64dec(s) end

---`n` random bytes (1024 max). No permission.
---@param n integer
---@return string
function net.random(n) end

return net

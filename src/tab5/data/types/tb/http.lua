---@meta

-- HTTP/1.1 client over tb.net. Calls block the app's task until the response
-- is read (no yielding). The optional `fn` argument is called synchronously
-- with `(resp, err)` before the function returns; it is not an async callback.

---@alias tb.http.Method "GET"|"POST"|"PUT"|"DELETE"|"HEAD"|"PATCH"|"OPTIONS"|string

---@class tb.http.Opts
---@field url? string Required for `request`; "http://" or "https://".
---@field method? tb.http.Method Default "GET" (upper-cased).
---@field headers? table<string, string|number>
---@field body? string
---@field timeout_ms? integer Connect and per-read timeout. Default 15000.
---@field max_bytes? integer Body limit (also with on_chunk). Default 524288.
---@field insecure? boolean Skip TLS certificate verification.
---@field follow_redirects? boolean Follow 301/302/303/307/308, up to 5. Default true.
---@field on_chunk? fun(chunk: string) Receive the body in pieces; `resp.body` is then "".

---@class tb.http.Response
---@field status integer
---@field status_text string
---@field headers table<string, string> Lower-case names; repeated headers joined with ", ".
---@field body string

---@class tb.http.Url
---@field scheme "http"|"https"
---@field tls boolean
---@field host string
---@field port integer
---@field path string
---@field authority string

---@alias tb.http.Callback fun(resp: tb.http.Response|nil, err: string?)

---@class tb.http
local http = {}

---Send a request and read the whole response. Blocks. Needs `net`.
---@param opts tb.http.Opts
---@param fn? tb.http.Callback
---@return tb.http.Response|nil resp, string? err
function http.request(opts, fn) end

---GET a URL. Blocks. Needs `net`.
---@param url string
---@param opts? tb.http.Opts|tb.http.Callback
---@param fn? tb.http.Callback
---@return tb.http.Response|nil resp, string? err
function http.get(url, opts, fn) end

---HEAD a URL. Blocks. Needs `net`.
---@param url string
---@param opts? tb.http.Opts|tb.http.Callback
---@param fn? tb.http.Callback
---@return tb.http.Response|nil resp, string? err
function http.head(url, opts, fn) end

---DELETE a URL (no body argument; pass `opts.body`). Blocks. Needs `net`.
---@param url string
---@param opts? tb.http.Opts|tb.http.Callback
---@param fn? tb.http.Callback
---@return tb.http.Response|nil resp, string? err
function http.delete(url, opts, fn) end

---POST a body. Blocks. Needs `net`.
---@param url string
---@param body? string
---@param opts? tb.http.Opts|tb.http.Callback
---@param fn? tb.http.Callback
---@return tb.http.Response|nil resp, string? err
function http.post(url, body, opts, fn) end

---PUT a body. Blocks. Needs `net`.
---@param url string
---@param body? string
---@param opts? tb.http.Opts|tb.http.Callback
---@param fn? tb.http.Callback
---@return tb.http.Response|nil resp, string? err
function http.put(url, body, opts, fn) end

---Percent-encode everything except letters, digits and `-._~`.
---@param s any
---@return string
function http.urlencode(s) end

---Build a sorted `k=v&...` query string.
---@param params table<string|number, any>
---@return string
function http.build_query(params) end

---Split an http(s) URL into parts.
---@param url string
---@return tb.http.Url|nil u, string? err
function http.parse_url(url) end

return http

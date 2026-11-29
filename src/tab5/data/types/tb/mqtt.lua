---@meta

-- MQTT 3.1.1 client over tb.net (mqtt:// and mqtts://). Calls block the app's
-- task (no yielding). Incoming messages are only read inside `poll` and while
-- waiting for acks; `on_message` runs from there, not in the background.

---@class tb.mqtt.Will
---@field topic string
---@field payload? string
---@field qos? 0|1|2
---@field retain? boolean

---@class tb.mqtt.Opts
---@field host? string Required when no URI is given.
---@field port? integer Default 1883, or 8883 with tls.
---@field tls? boolean
---@field insecure? boolean Skip TLS certificate verification.
---@field timeout_ms? integer Connect and ack timeout. Default 10000.
---@field client_id? string Default "tab5-xxxxxxxx" (random).
---@field username? string
---@field password? string
---@field keepalive? integer Seconds. Default 60; `poll` pings when due.
---@field clean_session? boolean Default true.
---@field will? tb.mqtt.Will

---@class tb.mqtt.PublishOpts
---@field qos? 0|1 QoS 1 waits for PUBACK (QoS 2 handshakes aren't implemented).
---@field retain? boolean

---@class tb.mqtt.Message
---@field topic string
---@field payload string
---@field qos integer
---@field retain boolean
---@field dup boolean
---@field mid integer? Packet id (QoS > 0).

---@class tb.mqtt.Client
---@field client_id string
local Client = {}

---Publish a message. Blocks (QoS 1: until PUBACK).
---@param topic string
---@param payload any Converted with tostring.
---@param opts? tb.mqtt.PublishOpts
---@return true|nil ok, string? err
function Client:publish(topic, payload, opts) end

---Subscribe and wait for SUBACK. Blocks.
---@param topic string
---@param qos? 0|1|2|{qos: integer}
---@return integer|nil granted_qos, string? err "subscribe refused"|...
function Client:subscribe(topic, qos) end

---Unsubscribe and wait for UNSUBACK. Blocks.
---@param topic string
---@return true|nil ok, string? err
function Client:unsubscribe(topic) end

---Set the handler called for each PUBLISH received (inside poll and ack waits).
---@param fn fun(topic: string, payload: string, msg: tb.mqtt.Message)|nil
function Client:on_message(fn) end

---Return the next queued or received message; `nil, "idle"` for other packets. Blocks up to `timeout_ms` (default 1000).
---@param timeout_ms? integer
---@return tb.mqtt.Message|nil msg, string? err "idle"|"timeout"|"closed"|...
function Client:poll(timeout_ms) end

---Send PINGREQ and wait for PINGRESP. Blocks.
---@return true|nil ok, string? err
function Client:ping() end

---Send DISCONNECT and close the socket.
function Client:close() end

---@return boolean
function Client:is_open() end

---@class tb.mqtt
local mqtt = {}

---Connect and wait for CONNACK. Blocks. Needs `net`.
---`uri_or_opts` is "mqtt[s]://[user[:pass]@]host[:port]" (then `opts` overrides) or an options table.
---@param uri_or_opts string|tb.mqtt.Opts
---@param opts? tb.mqtt.Opts
---@return tb.mqtt.Client|nil cli, string? err
function mqtt.connect(uri_or_opts, opts) end

return mqtt

---@meta
-- tb.ble (M8): Bluetooth LE. Addresses are "aa:bb:cc:dd:ee:ff" (public) or "...ff/r" (random).
-- UUIDs are "180f", "0x180F" or the 128-bit form; data is a Lua string of bytes.
-- Permissions: `ble` (scan, connect, GATT client, bonds), `ble.peripheral` (advertise, GATT servers,
-- MIDI, Nordic UART), `ble.hid` (HID device), `ble.hci` (raw HCI, capture; developer, asked every run).
-- status/enable/bonds accept any of ble, ble.peripheral or ble.hid.

---@class tb.ble
---@field EV table<string, integer> Internal event type numbers.
---@field MIDI_SERVICE string BLE-MIDI service UUID.
---@field MIDI_CHAR string BLE-MIDI characteristic UUID.
---@field NUS_SERVICE string Nordic UART service UUID.
---@field NUS_RX string Nordic UART RX characteristic (the peer writes).
---@field NUS_TX string Nordic UART TX characteristic (we notify).
local ble = {}

---@alias tb.ble.Phy "1m"|"2m"|"coded"
---@alias tb.ble.IoCaps "none"|"display"|"yesno"|"keyboard"|"kbd_display"

---@class tb.ble.Status
---@field mode "off"|"starting"|"on"|"hci"
---@field on boolean
---@field addr string
---@field adv_sets integer What the controller reports.
---@field adv_sets_used integer
---@field adv_sets_host integer
---@field max_adv_len integer
---@field ext_adv boolean
---@field periodic boolean
---@field phy_2m boolean
---@field phy_coded boolean
---@field dle boolean
---@field privacy boolean
---@field max_conns integer
---@field scanning boolean
---@field hci_open boolean
---@field io tb.ble.IoCaps
---@field le_features string 16 hex digits.
---@field hci_version integer
---@field manufacturer integer
---@field switches integer
---@field last_switch_ms integer
---@field needs_c6? string The C6 image that adds more advertising sets.

-- ---- advertising data ------------------------------------------------------------------------

---@class tb.ble.Mfr
---@field company integer
---@field data? string

---@class tb.ble.ServiceData
---@field uuid string
---@field data? string

---@class tb.ble.AdFields
---@field flags? integer|false Default 0x06; false omits the flags AD.
---@field name? string
---@field short_name? string
---@field uuids? string[]
---@field appearance? integer
---@field tx_power? integer
---@field mfr? tb.ble.Mfr|tb.ble.Mfr[]
---@field service_data? tb.ble.ServiceData|tb.ble.ServiceData[]
---@field raw? string Appended as is.

---@class tb.ble.IBeacon
---@field uuid string
---@field major integer
---@field minor integer
---@field power integer

---@class tb.ble.Eddystone
---@field type "uid"|"url"|"tlm"|"unknown"
---@field power? integer
---@field namespace? string Hex (uid).
---@field instance? string Hex (uid).
---@field url? string (url)

---@class tb.ble.ParsedAd
---@field flags? integer
---@field name? string
---@field short_name? string
---@field uuids string[]
---@field tx_power? integer
---@field appearance? integer
---@field mfr table<integer, string> Company id -> data.
---@field service_data table<string, string> UUID -> data.
---@field ibeacon? tb.ble.IBeacon
---@field eddystone? tb.ble.Eddystone

---Build advertising data (AD structures) from fields.
---@param fields tb.ble.AdFields
---@return string data
function ble.build(fields) end

---Parse advertising data into fields (decodes iBeacon and Eddystone too).
---@param data string
---@return tb.ble.ParsedAd
function ble.parse(data) end

---One AD structure: length, type, payload.
---@param type integer
---@param payload string
---@return string
function ble.ad(type, payload) end

---A UUID string as little-endian bytes.
---@param u string
---@return string
function ble.uuid_bytes(u) end

---Characteristic property bits as text ("notify read write").
---@param props integer
---@return string
function ble.props_text(props) end

---Decode an Eddystone service-data payload (after the 0xFEAA UUID).
---@param payload string
---@return tb.ble.Eddystone
function ble.parse_eddystone(payload) end

---Message text for a numeric BLE error code.
---@param code integer
---@return string
function ble.err(code) end

---HID usage and modifier bits for a character or key name ("Enter", "F5", "a"); nil if none.
---@param key string
---@return integer|nil usage, integer? mods
function ble.usage(key) end

-- ---- status ----------------------------------------------------------------------------------

---Controller and host state.
---@return tb.ble.Status
function ble.status() end

---Turn Bluetooth on (default) or off (saved). Waits up to ~3 s.
---@param on? boolean
---@return true|nil ok, string? err
function ble.enable(on) end

---Bonded peer addresses (8 at most).
---@return string[]
function ble.bonds() end

---Remove a bond. Needs `ble`.
---@param addr string
---@return true|nil ok, string? err
function ble.unbond(addr) end

---Pairing I/O capabilities ("none" = Just Works). Needs `ble`.
---@param caps tb.ble.IoCaps
---@return true|nil ok, string? err
function ble.set_io(caps) end

---This app's connections.
---@return tb.ble.ConnInfo[]
function ble.conns() end

---@class tb.ble.AdvSetInfo
---@field set integer
---@field mine boolean
---@field what string
---@field active boolean
---@field legacy boolean
---@field connectable boolean
---@field periodic boolean
---@field tx_power integer
---@field addr string

---Every advertising set in use (system-wide).
---@return tb.ble.AdvSetInfo[]
function ble.adv_sets() end

-- ---- scanning --------------------------------------------------------------------------------

---@class tb.ble.ScanOpts
---@field ms? integer Duration (3000; max 60000).
---@field passive? boolean
---@field phy? "1m"|"coded"|"both"
---@field duplicates? boolean (true)
---@field interval? integer ms (50)
---@field window? integer ms (30)

---@class tb.ble.WatchOpts : tb.ble.ScanOpts
---@field every? integer At most one report per advertiser per this many ms (500).

---@class tb.ble.Adv
---@field addr string
---@field rssi integer
---@field tx_power? integer
---@field name? string
---@field connectable boolean
---@field scannable boolean
---@field directed boolean
---@field legacy boolean
---@field scan_response boolean
---@field truncated boolean
---@field phy tb.ble.Phy
---@field secondary_phy? tb.ble.Phy
---@field sid? integer
---@field periodic_interval_ms? number
---@field data string
---@field fields tb.ble.ParsedAd

---Scan, then return advertisers sorted by signal. Waits. Needs `ble`.
---@param opts? tb.ble.ScanOpts
---@return tb.ble.Adv[]|nil advs, string? err
function ble.scan(opts) end

---Report advertisers as they arrive; fn(nil) when opts.ms ends it. Needs `ble`.
---@param opts tb.ble.WatchOpts|nil
---@param fn fun(adv: tb.ble.Adv|nil)
---@return true|nil ok, string? err
function ble.watch(opts, fn) end

---Stop watch(). Needs `ble`.
---@return true|nil ok, string? err
function ble.unwatch() end

-- ---- connections / GATT client ---------------------------------------------------------------

---@alias tb.ble.PasskeyFn fun(kind: "compare"|"display"|"input", code?: integer): (boolean|integer|string|nil)

---@class tb.ble.ConnectOpts
---@field timeout? integer ms (10000)
---@field phy? tb.ble.Phy
---@field on_disconnect? fun(c: tb.ble.Conn, reason: integer)
---@field on_encrypted? fun(c: tb.ble.Conn, ok: boolean, bonded: boolean)
---@field on_passkey? tb.ble.PasskeyFn "compare": return true to accept; "display": show code; "input": return the peer's code.

---@class tb.ble.ConnInfo
---@field conn integer
---@field peer string
---@field peer_id string
---@field central boolean
---@field encrypted boolean
---@field authenticated boolean
---@field bonded boolean
---@field key_size integer
---@field mtu integer
---@field interval_ms number
---@field latency integer
---@field timeout_ms integer
---@field tx_phy tb.ble.Phy|"?"
---@field rx_phy tb.ble.Phy|"?"
---@field rssi integer
---@field role string

---@class tb.ble.Service
---@field uuid string
---@field start integer
---@field stop integer
---@field chars? tb.ble.Characteristic[] Filled by discover().

---@class tb.ble.Characteristic
---@field uuid string
---@field handle integer Value handle.
---@field decl integer Declaration handle.
---@field props integer
---@field stop? integer
---@field props_text? string
---@field descs? tb.ble.Descriptor[]

---@class tb.ble.Descriptor
---@field uuid string
---@field handle integer

---@class tb.ble.WriteOpts
---@field response? boolean false: write without response.

---@class tb.ble.SubscribeOpts
---@field indicate? boolean

---@class tb.ble.ConnParams
---@field min_ms? number (15)
---@field max_ms? number (30)
---@field latency? integer (0)
---@field timeout_ms? integer (4000)

---@class tb.ble.Conn
---@field handle integer
---@field addr? string Set for outgoing connections.
---@field encrypted? boolean
---@field closed? boolean
local Conn = {}
---Discover services, characteristics and descriptors. Waits. Needs `ble`.
---@return tb.ble.Service[]|nil services, string? err
function Conn:discover() end
---Find a characteristic by service and characteristic UUID (exact string as discovered); discovers if needed.
---@param svc string
---@param chr string
---@return tb.ble.Characteristic|nil
function Conn:find(svc, chr) end
---Primary services, optionally by UUID. Waits. Needs `ble`.
---@param uuid? string
---@return tb.ble.Service[]|nil services, string? err
function Conn:services(uuid) end
---Characteristics of a service. Waits. Needs `ble`.
---@param svc tb.ble.Service
---@return tb.ble.Characteristic[]|nil chars, string? err
function Conn:characteristics(svc) end
---Descriptors of a characteristic. Waits. Needs `ble`.
---@param chr tb.ble.Characteristic
---@param stop? integer
---@return tb.ble.Descriptor[]|nil descs, string? err
function Conn:descriptors(chr, stop) end
---Read a value (long values too, 512 B max). Waits. Needs `ble`.
---@param chr tb.ble.Characteristic|integer
---@return string|nil value, string? err
function Conn:read(chr) end
---Write a value (long writes when needed). Waits unless response = false. Needs `ble`.
---@param chr tb.ble.Characteristic|integer
---@param data string
---@param opts? tb.ble.WriteOpts
---@return true|nil ok, string? err
function Conn:write(chr, data, opts) end
---Subscribe to notifications (or indications). Waits. Needs `ble`.
---@param chr tb.ble.Characteristic
---@param fn fun(data: string, indication: boolean)
---@param opts? tb.ble.SubscribeOpts
---@return true|nil ok, string? err
function Conn:subscribe(chr, fn, opts) end
---Unsubscribe. Waits. Needs `ble`.
---@param chr tb.ble.Characteristic
---@return true|nil ok, string? err
function Conn:unsubscribe(chr) end
---Exchange the MTU. Waits. Needs `ble`.
---@return integer|nil mtu, string? err
function Conn:mtu() end
---Request a PHY.
---@param phy tb.ble.Phy
---@return true|nil ok, string? err
function Conn:phy(phy) end
---Data length extension (251, 2120).
---@param octets? integer
---@param time_us? integer
---@return true|nil ok, string? err
function Conn:data_len(octets, time_us) end
---Request connection parameters.
---@param p tb.ble.ConnParams
---@return true|nil ok, string? err
function Conn:params(p) end
---Pair / encrypt the link.
---@return true|nil ok, string? err
function Conn:secure() end
---Current RSSI.
---@return integer|nil rssi, string? err
function Conn:rssi() end
---Connection details; nil once disconnected.
---@return tb.ble.ConnInfo|nil
function Conn:info() end
---Disconnect.
---@return true|nil ok, string? err
function Conn:close() end

---Connect to a peripheral (stops a running scan; 3 connections max). Waits. Needs `ble`.
---@param addr string
---@param opts? tb.ble.ConnectOpts
---@return tb.ble.Conn|nil conn, string? err
function ble.connect(addr, opts) end

-- ---- advertising -----------------------------------------------------------------------------

---@class tb.ble.Periodic
---@field interval? integer ms (200)
---@field data? string

---@class tb.ble.AdvertiseOpts : tb.ble.AdFields
---@field tx_power_field? integer TX power AD field (dBm).
---@field data? string Raw advertising data (overrides the fields).
---@field response? string Raw scan response.
---@field legacy? boolean 31 bytes; the name moves to the scan response if it doesn't fit.
---@field connectable? boolean
---@field scannable? boolean
---@field anonymous? boolean
---@field include_tx_power? boolean
---@field scan_req_notify? boolean
---@field restart? boolean Advertise again after a connection ends (default = connectable).
---@field phy? "1m"|"coded"
---@field secondary_phy? tb.ble.Phy
---@field interval? integer ms (100)
---@field tx_power? integer dBm (here the radio power, not the AD field).
---@field random_address? boolean
---@field sid? integer
---@field ms? integer 0: until stopped.
---@field periodic? tb.ble.Periodic Extended, non-connectable only.
---@field on_connect? fun(conn: tb.ble.Conn)
---@field on_disconnect? fun(conn: tb.ble.Conn, reason: integer)
---@field on_passkey? tb.ble.PasskeyFn
---@field on_done? fun(reason: integer) The set stopped (ms elapsed, ...).

---@class tb.ble.Advertiser
---@field set integer
---@field active boolean
---@field conns table<integer, tb.ble.Conn>
local Advertiser = {}
---Change fields or options. Needs `ble.peripheral`.
---@param opts tb.ble.AdvertiseOpts
---@return true|nil ok, string? err
function Advertiser:update(opts) end
---Stop advertising. Needs `ble.peripheral`.
---@return true|nil ok, string? err
function Advertiser:stop() end

---Start an advertising set; nil, "no free advertising set..." past status().adv_sets. Needs `ble.peripheral`.
---@param opts tb.ble.AdvertiseOpts
---@return tb.ble.Advertiser|nil adv, string? err
function ble.advertise(opts) end

-- ---- beacons ---------------------------------------------------------------------------------

---@class tb.ble.IBeaconOpts
---@field uuid string 128-bit.
---@field major? integer
---@field minor? integer
---@field power? integer (-59)

---@class tb.ble.EddystoneUidOpts
---@field namespace string 10 bytes as hex.
---@field instance string 6 bytes as hex.
---@field power? integer (-20)

---@class tb.ble.EddystoneUrlOpts
---@field url string http(s)://..., 17 encoded bytes max.
---@field power? integer (-20)

---@class tb.ble.beacon
ble.beacon = {}
---iBeacon advertising data.
---@param o tb.ble.IBeaconOpts
---@return string data
function ble.beacon.ibeacon(o) end
---Eddystone-UID advertising data.
---@param o tb.ble.EddystoneUidOpts
---@return string data
function ble.beacon.eddystone_uid(o) end
---Eddystone-URL advertising data.
---@param o tb.ble.EddystoneUrlOpts
---@return string data
function ble.beacon.eddystone_url(o) end
---Advertise a beacon (legacy, 200 ms by default). Needs `ble.peripheral`.
---@param kind "ibeacon"|"eddystone_uid"|"eddystone_url"
---@param o tb.ble.IBeaconOpts|tb.ble.EddystoneUidOpts|tb.ble.EddystoneUrlOpts
---@param adv? tb.ble.AdvertiseOpts
---@return tb.ble.Advertiser|nil adv, string? err
function ble.beacon.start(kind, o, adv) end

-- ---- GATT server -----------------------------------------------------------------------------

---@class tb.ble.CharSpec
---@field uuid string
---@field key? string Name used with server:set/get/notify (default: the UUID).
---@field read? boolean
---@field write? boolean
---@field write_nr? boolean
---@field notify? boolean
---@field indicate? boolean
---@field security? "encrypted"|"authenticated"
---@field value? string
---@field max? integer (512)
---@field desc? string User description.
---@field on_read? boolean Call the server's on_read after each read.

---@class tb.ble.ServiceSpec
---@field uuid string
---@field chars tb.ble.CharSpec[]

---@class tb.ble.GattServerSpec
---@field [integer] tb.ble.ServiceSpec Up to 4 services, 16 characteristics.
---@field on_write? fun(key: string, data: string, conn: integer)
---@field on_subscribe? fun(key: string, conn: integer, notify: boolean, indicate: boolean)
---@field on_read? fun(key: string, conn: integer)

---@class tb.ble.GattServer
---@field id integer
local GattServer = {}
---Set the value reads are answered from. Needs `ble.peripheral`.
---@param key string
---@param value string
---@return true|nil ok, string? err
function GattServer:set(key, value) end
---Current value. Needs `ble.peripheral`.
---@param key string
---@return string
function GattServer:get(key) end
---Notify subscribers (all, or one conn). Needs `ble.peripheral`.
---@param key string
---@param value? string Default: the stored value.
---@param conn? integer
---@return integer|nil reached, string? err
function GattServer:notify(key, value, conn) end
---Indicate to subscribers. Needs `ble.peripheral`.
---@param key string
---@param value? string
---@param conn? integer
---@return integer|nil reached, string? err
function GattServer:indicate(key, value, conn) end
---Attribute handle of a characteristic's value.
---@param key string
---@return integer
function GattServer:handle(key) end
---Remove the server.
---@return true|nil ok, string? err
function GattServer:close() end

---Add a GATT server (4 servers at most; peers get Service Changed). Needs `ble.peripheral`.
---@param spec tb.ble.GattServerSpec
---@return tb.ble.GattServer|nil server, string? err
function ble.gatt_server(spec) end

-- ---- HID device ------------------------------------------------------------------------------

---@class tb.ble.HidOpts
---@field name? string ("Tab5 Keyboard")
---@field host? integer Only this bonded host index (-1 any).

---@class tb.ble.HidStatus
---@field on boolean
---@field mine boolean
---@field bridge boolean
---@field advertising boolean
---@field connected boolean
---@field encrypted boolean
---@field subscribed boolean
---@field boot_protocol boolean
---@field leds integer
---@field peer string
---@field host integer
---@field hosts integer
---@field reports integer
---@field dropped integer
---@field rejected integer
---@field macro_steps integer
---@field macro_left integer
---@field last_err integer

---@class tb.ble.HidHost
---@field index integer 0-based.
---@field addr string
---@field connected boolean
---@field selected boolean

---@class tb.ble.GamepadState
---@field buttons? integer Bit mask (16 buttons).
---@field x? integer
---@field y? integer
---@field z? integer
---@field rz? integer
---@field hat? integer 0-7, nil = centred.

---@alias tb.ble.MacroStep string|{text?: string, key?: string|integer, mods?: string|integer, hold?: integer, delay?: integer, move?: integer[], buttons?: integer, click?: "left"|"right"|"middle", scroll?: integer, media?: string|integer}

---@class tb.ble.Hid
local Hid = {}
---Type text (US layout) as a background macro. Needs `ble.hid`.
---@param text string
---@param gap_ms? integer
---@return true|nil ok, string? err
function Hid:type(text, gap_ms) end
---Press and release one key ("Enter", "a", or a usage) with mods like "ctrl+shift". Needs `ble.hid`.
---@param key string|integer
---@param mods? string|integer
---@return true|nil ok, string? err
function Hid:key(key, mods) end
---Raw keyboard report: mods plus up to 6 usages held. Needs `ble.hid`.
---@param mods string|integer
---@param ... integer
---@return true|nil ok, string? err
function Hid:press(mods, ...) end
---Release all keys. Needs `ble.hid`.
---@return true|nil ok, string? err
function Hid:release() end
---Move the mouse. Needs `ble.hid`.
---@param dx integer
---@param dy integer
---@param buttons? integer
---@return true|nil ok, string? err
function Hid:move(dx, dy, buttons) end
---Set mouse buttons held (bits: 1 left, 2 right, 4 middle). Needs `ble.hid`.
---@param b? integer
---@return true|nil ok, string? err
function Hid:buttons(b) end
---Click a mouse button. Waits (~30 ms). Needs `ble.hid`.
---@param button? "left"|"right"|"middle"|integer
---@return true|nil ok, string? err
function Hid:click(button) end
---Scroll the wheel (and pan). Needs `ble.hid`.
---@param n integer
---@param pan? integer
---@return true|nil ok, string? err
function Hid:scroll(n, pan) end
---Send a media key. Needs `ble.hid`.
---@param key "play"|"pause"|"next"|"prev"|"stop"|"mute"|"volup"|"voldown"|"brightup"|"brightdown"|integer
---@return true|nil ok, string? err
function Hid:media(key) end
---Gamepad report. Needs `ble.hid`.
---@param g tb.ble.GamepadState
---@return true|nil ok, string? err
function Hid:gamepad(g) end
---Play steps in the background (one report per gap, 12 ms). Needs `ble.hid`.
---@param steps tb.ble.MacroStep[]|string
---@param gap_ms? integer
---@return true|nil ok, string? err
function Hid:macro(steps, gap_ms) end
---Wait for the macro to finish (or ms, 10000). Waits.
---@param ms? integer
---@return boolean done
function Hid:wait(ms) end
---Cancel the playing macro.
---@return true|nil ok, string? err
function Hid:cancel() end
---Device state. Needs `ble.hid`.
---@return tb.ble.HidStatus
function Hid:status() end
---Bonded hosts (8 at most). Needs `ble.hid`.
---@return tb.ble.HidHost[]
function Hid:hosts() end
---Only host n may connect (-1 any).
---@param n? integer
---@return true|nil ok, string? err
function Hid:select(n) end
---Forget host n (-1 all).
---@param n? integer
---@return true|nil ok, string? err
function Hid:forget(n) end
---Stop the HID device.
---@return true|nil ok, string? err
function Hid:stop() end

---Start the composite HID device (keyboard, mouse, media keys, gamepad); turns Bluetooth on. Needs `ble.hid`.
---@param opts? tb.ble.HidOpts
---@return tb.ble.Hid|nil hid, string? err
function ble.hid(opts) end

-- ---- MIDI, Nordic UART -----------------------------------------------------------------------

---@class tb.ble.MidiOpts
---@field name? string ("Tab5 MIDI")
---@field on_message? fun(bytes: string)
---@field on_connect? fun(conn: tb.ble.Conn)
---@field on_disconnect? fun(conn: tb.ble.Conn, reason: integer)

---@class tb.ble.Midi
local Midi = {}
---Send raw MIDI bytes (timestamped). Returns subscribers reached.
---@param bytes string
---@return integer|nil reached, string? err
function Midi:send(bytes) end
---Note on (channel 1-16).
---@param ch integer
---@param note integer
---@param vel? integer (100)
---@return integer|nil reached, string? err
function Midi:note_on(ch, note, vel) end
---Note off.
---@param ch integer
---@param note integer
---@return integer|nil reached, string? err
function Midi:note_off(ch, note) end
---Control change.
---@param ch integer
---@param n integer
---@param v integer
---@return integer|nil reached, string? err
function Midi:cc(ch, n, v) end
---Stop advertising and remove the service.
---@return true|nil ok, string? err
function Midi:close() end

---BLE-MIDI 1.0 service plus its advertiser. Needs `ble.peripheral`.
---@param opts? tb.ble.MidiOpts
---@return tb.ble.Midi|nil midi, string? err
function ble.midi(opts) end

---Split a BLE-MIDI packet into MIDI messages (no timestamps).
---@param packet string
---@return string[]
function ble.midi_parse(packet) end

---@class tb.ble.UartOpts
---@field name? string ("Tab5 UART")
---@field on_data? fun(data: string, conn: integer)
---@field on_connect? fun(conn: tb.ble.Conn)
---@field on_disconnect? fun(conn: tb.ble.Conn, reason: integer)

---@class tb.ble.Uart
local Uart = {}
---Notify s in chunks (20 bytes). Returns subscribers reached by the last chunk.
---@param s string
---@param chunk? integer
---@return integer
function Uart:write(s, chunk) end
---Stop advertising and remove the service.
---@return true|nil ok, string? err
function Uart:close() end

---Nordic UART service (6e400001-...) plus its advertiser. Needs `ble.peripheral`.
---@param opts? tb.ble.UartOpts
---@return tb.ble.Uart|nil uart, string? err
function ble.uart(opts) end

-- ---- raw HCI, capture (developer) ------------------------------------------------------------

---@class tb.ble.Hci
---@field events string[] Recent packets (32 kept).
local Hci = {}
---Send an H4 packet. Needs `ble.hci`.
---@param packet string
---@return true|nil ok, string? err
function Hci:send(packet) end
---Send an HCI command; status and return parameters. Waits (up to 1 s). Needs `ble.hci`.
---@param ogf integer
---@param ocf integer
---@param params? string
---@return integer|nil status, string? params_or_err
function Hci:cmd(ogf, ocf, params) end
---Close raw HCI (NimBLE comes back). Needs `ble.hci`.
---@return true|nil ok, string? err
function Hci:close() end

---@class tb.ble.hci
ble.hci = {}
---Open raw HCI: NimBLE stops, H4 packets go to fn (byte 1: 1 command, 2 ACL, 4 event). Needs `ble.hci`.
---@param fn? fun(packet: string)
---@return tb.ble.Hci|nil hci, string? err
function ble.hci.open(fn) end

---@class tb.ble.CaptureStatus
---@field on boolean
---@field streaming boolean
---@field path string
---@field frames integer
---@field bytes integer
---@field written integer
---@field dropped integer

---@class tb.ble.capture
ble.capture = {}
---Log every HCI frame to a btsnoop file (default "data:/ble.btsnoop", 16 MB). Needs `ble.hci`.
---@param path? string
---@param max_bytes? integer
---@return true|nil ok, string? err
function ble.capture.start(path, max_bytes) end
---Stop the capture. Needs `ble.hci`.
---@return true|nil ok, string? err
function ble.capture.stop() end
---Capture state. Needs `ble.hci`.
---@return tb.ble.CaptureStatus
function ble.capture.status() end

return ble

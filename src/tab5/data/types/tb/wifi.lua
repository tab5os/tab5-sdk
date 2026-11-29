---@meta
-- tb.wifi (M8): Wi-Fi station, scans, SoftAP, monitor mode, raw TX, ESP-NOW, CSI.
-- Calls marked "C6 firmware" return `nil, "needs C6 firmware tab5os-c6-4"` on an older C6 image.
-- Common error strings: "not available now" (session held elsewhere), "not allowed", "bad argument", "timed out".

---@class tb.wifi
local wifi = {}

---@alias tb.wifi.State "off"|"idle"|"scanning"|"connecting"|"connected"|"online"

---@class tb.wifi.Status
---@field state tb.wifi.State|"?"
---@field ssid string
---@field bssid? string Only with `location.wifi` granted.
---@field channel integer
---@field rssi integer
---@field ip string "" until online.
---@field connect_ms integer
---@field c6_up boolean
---@field c6_build string
---@field paused boolean Station paused by a monitor capture.

---@class tb.wifi.Caps
---@field known boolean
---@field answered boolean
---@field proto integer
---@field monitor boolean
---@field rawtx boolean
---@field espnow boolean
---@field csi boolean
---@field ftm boolean
---@field survey boolean
---@field enterprise boolean
---@field coex boolean
---@field need? string The C6 image the missing features need.

---@class tb.wifi.ScanOpts
---@field passive? boolean
---@field hidden? boolean
---@field channel? integer 0 = all.
---@field dwell? integer Max ms per channel.
---@field dwell_min? integer
---@field ssid? string
---@field bssid? string "aa:bb:cc:dd:ee:ff"

---@class tb.wifi.AP
---@field ssid string
---@field bssid string
---@field channel integer
---@field second "above"|"below"|"none"
---@field rssi integer
---@field auth string "WPA2", "WPA2/WPA3", ...
---@field cipher string
---@field group_cipher string
---@field phy string "bgn", "bgnax", ...
---@field bandwidth integer 20|40
---@field country string
---@field wps boolean
---@field ftm boolean FTM responder.
---@field hidden boolean
---@field bss_color? integer 11ax only.

---@class tb.wifi.SurveyOpts
---@field dwell? integer ms per channel (120).

---@class tb.wifi.SurveyChannel
---@field ch integer
---@field frames integer
---@field beacons integer
---@field busy integer Percent.
---@field rssi_max integer
---@field noise integer

---@class tb.wifi.FtmResult
---@field status integer
---@field dist_cm integer
---@field rtt_ns integer
---@field entries integer

---@class tb.wifi.IpInfo
---@field ip string
---@field gw string
---@field mask string
---@field dns1 string
---@field dns2 string
---@field dhcp boolean
---@field ip6 string[] Link-local first.

---@class tb.wifi.Link
---@field ps? integer 0 none, 1 min modem, 2 max modem.
---@field tx_dbm? integer 2-20, 0 default.
---@field protocols? string "bgn" | "bgnax"
---@field bandwidth? integer 20|40
---@field country? string
---@field ipv6? boolean
---@field coex? integer 0 balance, 1 Wi-Fi, 2 BT.
---@field roam_11kv? boolean

---@class tb.wifi.LinkState
---@field country string
---@field tx_dbm integer
---@field max_tx_dbm integer
---@field protocols string
---@field bandwidth integer
---@field ps integer

---@class tb.wifi.JoinOpts
---@field ssid string
---@field pass? string Missing: keep the saved one.
---@field priority? integer
---@field bssid? string Pin a BSSID.
---@field channel? integer
---@field hidden? boolean
---@field wpa3? boolean WPA3 only.
---@field ip? string Static IPv4.
---@field gw? string
---@field mask? string Default "255.255.255.0".
---@field dns? string
---@field dns2? string
---@field eap? "peap"|"ttls"|"tls" Enterprise (C6 firmware).
---@field identity? string
---@field username? string
---@field password? string EAP password.
---@field ca? string App path of a PEM file.
---@field cert? string App path.
---@field key? string App path.

---@class tb.wifi.TwtOpts
---@field wake_us integer
---@field interval_us integer

---@class tb.wifi.TwtStatus
---@field active boolean
---@field status integer
---@field wake_us integer
---@field interval_us integer
---@field setups integer
---@field last string

---@class tb.wifi.ApOpts
---@field ssid string
---@field pass? string Open without it.
---@field channel? integer
---@field max? integer Max clients (4).
---@field hidden? boolean
---@field wpa3? boolean
---@field sta? boolean Keep the station (true).
---@field nat? boolean Route clients through the station.

---@class tb.wifi.ApClient
---@field mac string
---@field rssi integer
---@field ip string "" before DHCP.

---@class tb.wifi.ApStatus
---@field on boolean
---@field ssid string
---@field channel integer
---@field ip string
---@field sta boolean
---@field nat boolean
---@field joins integer
---@field clients tb.wifi.ApClient[]

---@class tb.wifi.Frame
---@field type "mgmt"|"ctrl"|"data"|"misc"|integer
---@field subtype integer
---@field rssi integer
---@field noise integer
---@field channel integer
---@field rate integer
---@field len integer Length on the air.
---@field data string Captured bytes (up to 512).

---@class tb.wifi.MonitorOpts
---@field channel? integer
---@field hop? integer[] Channels to hop, e.g. {1, 6, 11}.
---@field dwell? integer ms per hop channel.
---@field types? ("mgmt"|"ctrl"|"data"|"misc")[]
---@field beacons? boolean Beacons only (mgmt subtype 8).
---@field subtypes? integer Mgmt subtype bit mask.
---@field mac? string
---@field snaplen? integer
---@field seconds? integer
---@field frames? integer Stop after this many frames.
---@field file? string App path for a pcap.
---@field on_frame? fun(f: tb.wifi.Frame) At most 200 a second.

---@class tb.wifi.MonitorStatus
---@field on boolean
---@field frames integer
---@field beacons integer
---@field bytes integer
---@field batches integer
---@field lost_batches integer
---@field c6_dropped integer
---@field ring_dropped integer
---@field pcap_frames integer
---@field fps_peak integer
---@field ms integer
---@field lua_skipped integer
---@field file string

---@class tb.wifi.Monitor
local Monitor = {}
---Capture counters.
---@return tb.wifi.MonitorStatus
function Monitor:status() end
---Stop the capture (the station rejoins); returns the final status.
---@return tb.wifi.MonitorStatus
function Monitor:stop() end
---Same as stop().
---@return tb.wifi.MonitorStatus
function Monitor:close() end

---@class tb.wifi.TxOpts
---@field count? integer (1)
---@field gap_ms? integer (10)
---@field ap? boolean Send on the AP interface.

---@class tb.wifi.EspnowInfo
---@field rssi integer
---@field channel integer
---@field broadcast boolean

---@class tb.wifi.EspnowOpts
---@field pmk? string 16 bytes.
---@field on_receive? fun(mac: string, data: string, info: tb.wifi.EspnowInfo)
---@field on_sent? fun(mac: string, id: integer, ok: boolean)

---@class tb.wifi.EspnowPeerOpts
---@field lmk? string 16 bytes.
---@field channel? integer

---@class tb.wifi.EspnowStatus
---@field on boolean
---@field rx integer
---@field tx integer
---@field tx_ok integer
---@field tx_fail integer
---@field peers integer

---@class tb.wifi.Espnow
local Espnow = {}
---Add a peer.
---@param mac string
---@param opts? tb.wifi.EspnowPeerOpts
---@return true|nil ok, string? err
function Espnow:peer(mac, opts) end
---Remove a peer.
---@param mac string
---@return true|nil ok, string? err
function Espnow:unpeer(mac) end
---Send 1-250 bytes; the id comes back in on_sent.
---@param mac string|"broadcast"
---@param data string
---@return integer|nil id, string? err
function Espnow:send(mac, data) end
---Counters.
---@return tb.wifi.EspnowStatus
function Espnow:status() end
---Close the session.
function Espnow:close() end
---Same as close().
function Espnow:stop() end

---@class tb.wifi.CsiSample
---@field mac string
---@field rssi integer
---@field channel integer
---@field rate integer
---@field len integer
---@field data string int8 imaginary/real pairs.

---@class tb.wifi.CsiOpts
---@field mac? string Only frames from this MAC.
---@field file? string App path for CSV lines.
---@field max_rate? integer
---@field on_sample? fun(s: tb.wifi.CsiSample) At most 50 a second.

---@class tb.wifi.CsiStatus
---@field on boolean
---@field samples integer
---@field lines integer
---@field rssi integer

---@class tb.wifi.Csi
local Csi = {}
---Counters.
---@return tb.wifi.CsiStatus
function Csi:status() end
---Stop the session.
function Csi:close() end
---Same as close().
function Csi:stop() end

---@class tb.wifi.Traffic
---@field owner integer
---@field rx integer
---@field tx integer

---Station state. BSSID only with `location.wifi`.
---@return tb.wifi.Status
function wifi.status() end

---Which features the C6 firmware offers.
---@return tb.wifi.Caps
function wifi.caps() end

---Scan for access points, strongest first. Waits (~3 s). Needs `location.wifi`.
---@param opts? tb.wifi.ScanOpts
---@return tb.wifi.AP[]|nil aps, string? err
function wifi.scan(opts) end

---Airtime survey of channels 1-13 (C6 firmware). Waits. Needs `location.wifi`.
---@param opts? tb.wifi.SurveyOpts
---@return tb.wifi.SurveyChannel[]|nil channels, string? err
function wifi.survey(opts) end

---Range to an FTM responder (C6 firmware). Waits. Needs `location.wifi`.
---@param bssid string
---@param channel integer
---@return tb.wifi.FtmResult|nil result, string? err
function wifi.ftm(bssid, channel) end

---IP configuration of the station.
---@return tb.wifi.IpInfo
function wifi.ipinfo() end

---Get or set link settings (saved); 2nd result is what the C6 runs now. Setting needs `wifi.manage`.
---@param t? tb.wifi.Link
---@return tb.wifi.Link|nil link, tb.wifi.LinkState|string|nil state_or_err
function wifi.link(t) end

---Join a network (saved with these options). Waits for the join to start. Needs `wifi.manage` (built-in apps).
---@param opts tb.wifi.JoinOpts
---@return true|nil ok, string? err
function wifi.join(opts) end

---Wi-Fi 6 target wake time: set up ({...}), tear down (false) or read (no argument). Setup waits. Needs `wifi.manage`.
---@param opts? tb.wifi.TwtOpts|false
---@return tb.wifi.TwtStatus|nil status, string? err
function wifi.twt(opts) end

---Start a SoftAP (DHCP at 192.168.4.1); ends when the app stops. Waits. Needs `wifi.ap`.
---@param opts tb.wifi.ApOpts
---@return tb.wifi.ApStatus|nil status, string? err
function wifi.ap(opts) end

---Stop this app's SoftAP. Needs `wifi.ap`.
---@return true|nil ok, string? err
function wifi.ap_stop() end

---SoftAP state and clients. Needs `wifi.ap`.
---@return tb.wifi.ApStatus
function wifi.ap_status() end

---Promiscuous capture (C6 firmware); the station pauses. Waits. Needs `wifi.monitor` (developer, asked every run).
---@param opts tb.wifi.MonitorOpts
---@return tb.wifi.Monitor|nil h, string? err
function wifi.monitor(opts) end

---Send a raw 802.11 frame (C6 firmware; no deauth/disassoc). Needs `wifi.tx` (developer, asked every run).
---@param frame string
---@param opts? tb.wifi.TxOpts
---@return true|nil ok, string? err
function wifi.tx(frame, opts) end

---Open an ESP-NOW session on the station's channel (C6 firmware). Needs `wifi.espnow`.
---@param opts? tb.wifi.EspnowOpts
---@return tb.wifi.Espnow|nil h, string? err
function wifi.espnow(opts) end

---Channel state information per received frame (C6 firmware). Needs `wifi.csi`.
---@param opts? tb.wifi.CsiOpts
---@return tb.wifi.Csi|nil h, string? err
function wifi.csi(opts) end

---Bytes moved per owner by ESP-NOW and raw TX.
---@return tb.wifi.Traffic[]
function wifi.traffic() end

return wifi

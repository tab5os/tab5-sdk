---@meta

---USB-A host: devices on the USB-A port. Every call needs `usb.host`.
---@class tb.usb
local usb = {}

---@alias tb.usb.Kind "msc"|"serial"|"keyboard"|"mouse"|"gamepad"|"hid"|"hub"|"midi"|"video"|"audio"|"ethernet"|"other"
---@alias tb.usb.Event "attach"|"detach"|"change"

---A device as listed by `devices()`.
---@class tb.usb.Device
---@field id integer Stable id while attached.
---@field addr integer USB address.
---@field vid integer
---@field pid integer
---@field vidpid string `"vvvv:pppp"`, lower-case hex.
---@field class "other"|"hid"|"msc"|"serial"|"hub"
---@field kind tb.usb.Kind What an app would open it as.
---@field name string
---@field maker string
---@field speed "low"|"full"|"high"
---@field hub_port integer Hub port it hangs off (0: root).
---@field held boolean Some app has it open.
---@field parent_addr integer M8: the parent hub's address.
---@field depth integer M8: depth in the hub tree.
---@field funcs string M8: other functions, e.g. `"uvc,midi"` or `"-"`.
---@field chip? "cdc-acm"|"cp210x"|"ch34x"|"ftdi" Serial devices only.
---@field mounted? boolean Disks only.
---@field path? "usb:/" Disks only, while mounted.
---@field size? integer Disks only: capacity in bytes.

---@class tb.usb.OpenOpts
---@field kind? "serial"|"hid"|"msc" Pick an interface of a composite device.
---@field baud? integer Serial: default 115200.
---@field data_bits? integer Serial: default 8.
---@field parity? 0|1|2 Serial: 0 none, 1 odd, 2 even.
---@field stop_bits? integer Serial: default 1.
---@field dtr? boolean Serial: default true.
---@field rts? boolean Serial: default true.

---@class tb.usb.Status
---@field installed boolean
---@field vbus boolean
---@field port boolean
---@field mode "auto"|"on"|"off"
---@field dark boolean
---@field devices integer
---@field sessions integer
---@field mounted boolean
---@field attaches integer
---@field detaches integer
---@field enum_starts integer
---@field cycles integer
---@field mount_errors integer
---@field kbd_reports integer
---@field hid_reports integer
---@field settle_ms integer
---@field enum_ms integer
---@field int_cost integer
---@field int_free integer
---@field int_low integer
---@field last_err string
---@field enum_fail integer M8
---@field oc_events integer M8
---@field oc boolean M8: over-current flag now.
---@field brownouts integer M8
---@field mouse_reports integer M8
---@field pad_reports integer M8
---@field raw integer M8: open raw handles.
---@field capturing boolean M8

---@class tb.usb.CycleResult
---@field off_ms integer
---@field settle_ms integer
---@field enum_ms integer
---@field before integer
---@field after integer
---@field enum_fail integer

---@class tb.usb.BenchResult
---@field bytes integer
---@field write_ms integer
---@field read_ms integer
---@field write_kbs integer
---@field read_kbs integer
---@field verified boolean
---@field removed boolean

---Common to serial, HID and disk handles.
---@class tb.usb.Handle
---@field kind "serial"|"hid"|"msc"
---@field id integer The device id.
local Handle = {}

---Device table for this handle, or nil if it went away.
---@return tb.usb.Device|nil
function Handle:info() end

---Close the handle (also on `__gc` and when the app stops).
function Handle:close() end

---A CDC-ACM / CP210x / CH34x / FTDI serial port.
---@class tb.usb.Serial: tb.usb.Handle
---@field kind "serial"
local Serial = {}

---Send bytes (waits up to 100 ms on the device).
---@param data string
---@return true|nil ok, string? err
function Serial:write(data) end

---Buffered input (4 KB ring); never waits. Empty string when nothing came.
---@param max? integer
---@return string
function Serial:read(max) end

---Deliver input to `fn` instead of the buffer; nil stops.
---@param fn fun(data: string)|nil
function Serial:on_data(fn) end

---Change line settings.
---@param opts {baud?: integer, dtr?: boolean, rts?: boolean}
---@return boolean ok
function Serial:set(opts) end

---A non-keyboard HID device (mouse, generic HID).
---@class tb.usb.Hid: tb.usb.Handle
---@field kind "hid"
local Hid = {}

---Raw input reports go to `fn`; nil stops. A mouse stops moving the pointer meanwhile.
---@param fn fun(report: string)|nil
function Hid:on_report(fn) end

---Alias of `on_report`.
---@param fn fun(report: string)|nil
function Hid:on_data(fn) end

---A USB disk; files are at `usb:/` through `tb.fs`.
---@class tb.usb.Disk: tb.usb.Handle
---@field kind "msc"
local Disk = {}

---`"usb:/"` while mounted, else nil.
---@return "usb:/"|nil
function Disk:path() end

---Total and free bytes. Waits.
---@return integer|nil total, integer|string free_or_err
function Disk:space() end

---Mount the disk. Waits.
---@return true|nil ok, string? err
function Disk:mount() end

---Unmount the disk. Waits.
---@return true|nil ok, string? err
function Disk:unmount() end

---Write/read benchmark (1 B to 16 MB, default 1 MB). Waits.
---@param bytes? integer
---@return tb.usb.BenchResult|nil result, string? err
function Disk:bench(bytes) end

---Every attached device.
---@return tb.usb.Device[]
function usb.devices() end

---One device by id (or device table), or nil.
---@param dev tb.usb.Device|integer
---@return tb.usb.Device|nil
function usb.device(dev) end

---Listen for attach/detach/change; returns a listener id.
---@param event tb.usb.Event
---@param fn fun(dev: tb.usb.Device|nil)
---@return integer id
function usb.on(event, fn) end

---Remove a listener added with `on`.
---@param id integer
---@return boolean removed
function usb.off(id) end

---Open a device as serial, HID or disk; one app per device. Serial opens wait. Raises on keyboards or a held device.
---@param dev tb.usb.Device|integer
---@param opts? tb.usb.OpenOpts
---@return tb.usb.Serial|tb.usb.Hid|tb.usb.Disk|nil handle, string? err
function usb.open(dev, opts) end

---Host and port state.
---@return tb.usb.Status
function usb.status() end

---Power-cycle the port and wait for devices to come back. Waits. Refused while another app has a device open.
---@return tb.usb.CycleResult|nil result, string? err
function usb.cycle() end

-- ---- M8 additions ---------------------------------------------------------------------------

---@class tb.usb.Endpoint
---@field address integer
---@field dir "in"|"out"
---@field type "control"|"isochronous"|"bulk"|"interrupt"
---@field mps integer
---@field interval integer

---@class tb.usb.Interface
---@field number integer
---@field alt integer
---@field class integer
---@field subclass integer
---@field protocol integer
---@field kind "audio"|"midi"|"cdc"|"cdc-acm"|"ecm"|"ncm"|"hid"|"printer"|"msc"|"hub"|"cdc-data"|"video"|"wireless"|"misc"|"app-specific"|"vendor"|"other"
---@field endpoints tb.usb.Endpoint[]

---@class tb.usb.Descriptors
---@field vid integer
---@field pid integer
---@field usb string bcdUSB, e.g. `"2.00"`.
---@field class integer
---@field subclass integer
---@field protocol integer
---@field mps0 integer
---@field version string bcdDevice.
---@field configs integer
---@field device string Raw 18-byte device descriptor.
---@field maker string
---@field product string
---@field serial string
---@field config? string Raw configuration descriptor.
---@field power_ma? integer
---@field self_powered? boolean
---@field remote_wakeup? boolean
---@field interfaces? tb.usb.Interface[]

---@class tb.usb.ControlOpts
---@field dir? "in"|"out" Default `"in"`.
---@field type? "standard"|"class"|"vendor" Default `"standard"`.
---@field recipient? "device"|"interface"|"endpoint"|"other" Default `"device"`.
---@field request integer 0-255.
---@field value? integer
---@field index? integer
---@field length? integer IN: bytes to read (default 64, max 248).
---@field data? string OUT: bytes to send (max 248).
---@field timeout? integer ms, default 1000.

---Common to M8 handles (raw, gamepad, midi, capture).
---@class tb.usb.M8Handle
---@field kind "raw"|"gamepad"|"midi"|"capture"
---@field id integer The device id (0 for an all-device capture).
local M8Handle = {}

---Close the handle (also on `__gc` and when the app stops).
function M8Handle:close() end

---Parsed descriptors of the handle's device.
---@return tb.usb.Descriptors|nil
function M8Handle:descriptors() end

---Raw access to a device: control, bulk and interrupt transfers.
---@class tb.usb.Raw: tb.usb.M8Handle
---@field kind "raw"
local Raw = {}

---Control transfer on EP0. Waits. IN returns data, OUT the bytes sent.
---@param opts tb.usb.ControlOpts
---@return string|integer|nil result, string? err
function Raw:control(opts) end

---Claim an interface for bulk/interrupt transfers.
---@param iface integer
---@param alt? integer
---@return true|nil ok, string? err
function Raw:claim(iface, alt) end

---Release a claimed interface.
---@param iface integer
---@return boolean ok
function Raw:release(iface) end

---Bulk transfer: OUT (`ep < 0x80`) sends `data`, IN reads up to `length` (1-65536). Waits.
---@param ep integer
---@param data_or_length string|integer
---@param timeout? integer ms, default 1000.
---@return string|integer|nil result, string? err
function Raw:bulk(ep, data_or_length, timeout) end

---Interrupt transfer; same arguments as `bulk`. Waits.
---@param ep integer
---@param data_or_length string|integer
---@param timeout? integer ms, default 1000.
---@return string|integer|nil result, string? err
function Raw:interrupt(ep, data_or_length, timeout) end

---Keep an IN endpoint polled; every packet calls `fn`.
---@param ep integer
---@param fn fun(data: string)
---@param length? integer
---@return true|nil ok, string? err
function Raw:listen(ep, fn, length) end

---@class tb.usb.GamepadState
---@field buttons boolean[]
---@field axes {x?: number, y?: number, z?: number, rx?: number, ry?: number, rz?: number, slider?: number, dial?: number} -1..1
---@field hat? integer 0..7 (N, NE, E, ...); nil when centred or absent.

---A HID gamepad.
---@class tb.usb.Gamepad: tb.usb.M8Handle
---@field kind "gamepad"
local Gamepad = {}

---Current state.
---@return tb.usb.GamepadState
function Gamepad:state() end

---Call `fn` on every input change; nil stops.
---@param fn fun(state: tb.usb.GamepadState)|nil
function Gamepad:on_input(fn) end

---A USB-MIDI 1.0 device.
---@class tb.usb.Midi: tb.usb.M8Handle
---@field kind "midi"
local Midi = {}

---Send one channel message: `send(status, d1 [, d2])` or `send(bytes)`.
---@param status_or_bytes integer|string
---@param d1? integer
---@param d2? integer
---@return boolean queued
function Midi:send(status_or_bytes, d1, d2) end

---Incoming MIDI messages; nil stops.
---@param fn fun(bytes: string)|nil
function Midi:on_message(fn) end

---@class tb.usb.CaptureOpts
---@field snaplen? integer Default 256.
---@field buffer_kb? integer Default 1024, up to 8192.
---@field dev? tb.usb.Device|integer Only this device.

---@class tb.usb.CaptureStats
---@field running boolean
---@field records integer
---@field bytes integer
---@field dropped integer
---@field buffer integer
---@field secs integer

---@class tb.usb.Transfer
---@field t_ms integer
---@field kind "S"|"C" Submit or complete.
---@field type "control"|"isochronous"|"bulk"|"interrupt"
---@field ep integer
---@field addr integer
---@field status integer
---@field len integer
---@field setup? string Hex, control transfers only.
---@field data string First 16 bytes, hex.

---A capture of every transfer on the host.
---@class tb.usb.Capture: tb.usb.M8Handle
---@field kind "capture"
local Capture = {}

---Counters.
---@return tb.usb.CaptureStats
function Capture:stats() end

---Stop capturing (the buffer is kept for `save`).
function Capture:stop() end

---Write a pcap (LINKTYPE_USB_LINUX_MMAPPED); returns bytes and the real path.
---@param path string
---@return integer|nil bytes, string real_path_or_err
function Capture:save(path) end

---Live transfers, at most 20 a second; nil stops.
---@param fn fun(t: tb.usb.Transfer)|nil
function Capture:on_transfer(fn) end

---Parsed descriptors (cached, no bus traffic); nil if unavailable.
---@param dev tb.usb.Device|integer
---@return tb.usb.Descriptors|nil
function usb.descriptors(dev) end

---Raw handle. Needs `usb.raw:VVVV:PPPP` or `usb.raw` (developer mode, asked every run).
---@param dev tb.usb.Device|integer
---@return tb.usb.Raw
function usb.raw(dev) end

---Open a gamepad; one app per gamepad.
---@param dev tb.usb.Device|integer
---@return tb.usb.Gamepad
function usb.gamepad(dev) end

---Open a USB-MIDI device.
---@param dev tb.usb.Device|integer
---@return tb.usb.Midi
function usb.midi(dev) end

---Start a capture of every transfer; one at a time. Needs `usb.raw`.
---@param opts? tb.usb.CaptureOpts
---@return tb.usb.Capture|nil cap, string? err
function usb.capture(opts) end

return usb

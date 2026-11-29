---@meta

---USB-C device mode: the Tab5 becomes a USB gadget. Everything but `check` needs `usb.device`.
---@class tb.usbdev
local usbdev = {}

---@alias tb.usbdev.HidKind "keyboard"|"mouse"|"consumer"|"gamepad"
---@alias tb.usbdev.Channel "data"|"midi"|"vendor"

---Classes for `check` / `device`.
---@class tb.usbdev.Classes
---@field hid? tb.usbdev.HidKind[]|boolean|string `true`: keyboard and mouse.
---@field msc? boolean The SD card (gone for every app until the computer ejects it).
---@field cdc? boolean The system console.
---@field data? boolean A raw serial channel for the app.
---@field ncm? boolean Network link (Tab5 is 192.168.7.1).
---@field midi? boolean
---@field vendor? boolean A raw bulk pair.
---@field dfu? boolean Signed firmware updates.

---@class tb.usbdev.DeviceOpts: tb.usbdev.Classes
---@field name? string Product string.
---@field timeout? integer Seconds until it goes back to the console by itself.

---@class tb.usbdev.Status
---@field mode "usj"|"switching"|"device"
---@field classes string
---@field mounted boolean The computer configured the gadget.
---@field suspended boolean
---@field msc "none"|"no_card"|"host"|"back"
---@field deadline_ms integer Time left before the timeout.
---@field switches integer
---@field enter_ms integer
---@field mount_ms integer
---@field leave_ms integer
---@field in_eps integer
---@field hid_reports integer
---@field keys integer Macro key counter.
---@field ncm boolean NCM link up.
---@field ncm_rx integer
---@field ncm_tx integer
---@field owner integer
---@field error string Last error.

---A gadget. Methods raise "the USB gadget is closed" after `close()`; most return `true` or `nil, err` while the host hasn't configured it.
---@class tb.usbdev.Device
local Device = {}

---Type a macro (text plus `{Enter}`, `{Ctrl+c}`, `{wait 250}`...); returns at once.
---@param macro string
---@param ms_per_key? integer
---@return true|nil ok, string? err
function Device:type(macro, ms_per_key) end

---Press and release one keyboard usage.
---@param usage integer
---@param mods? integer Modifier bits.
---@return true|nil ok, string? err
function Device:key(usage, mods) end

---Raw keyboard report (up to 6 usages; `{}` or none releases).
---@param mods integer
---@param usages? integer[]
---@return true|nil ok, string? err
function Device:report(mods, usages) end

---Mouse report.
---@param r {dx?: integer, dy?: integer, buttons?: integer, wheel?: integer, pan?: integer}
---@return true|nil ok, string? err
function Device:mouse(r) end

---Consumer (media) key, e.g. 0xE9 volume up.
---@param usage integer
---@return true|nil ok, string? err
function Device:consumer(usage) end

---Gamepad report (`hat` 0-7, 8 = centre).
---@param r {buttons?: integer, x?: integer, y?: integer, z?: integer, rz?: integer, hat?: integer}
---@return true|nil ok, string? err
function Device:gamepad(r) end

---Host keyboard LEDs: Num 1, Caps 2, Scroll 4.
---@return integer
function Device:leds() end

---Queue bytes on a channel (waits at most 20 ms).
---@param ch tb.usbdev.Channel
---@param data string
---@return integer|nil bytes, string? err
function Device:write(ch, data) end

---Data from the host on a channel; nil stops.
---@param ch tb.usbdev.Channel
---@param fn? fun(data: string)
function Device:on_data(ch, fn) end

---Gadget status (works after close too).
---@return tb.usbdev.Status
function Device:status() end

---Push the timeout out (seconds; omitted: the original).
---@param s? integer
function Device:renew(s) end

---Close; USB-C goes back to the console and audio comes back (also `__gc`, `__close`).
function Device:close() end

---Does this class set fit the 4 IN endpoints? No permission.
---@param classes tb.usbdev.Classes|string
---@return boolean fits, integer in_eps, string why
function usbdev.check(classes) end

---Switch USB-C to device mode with these classes. Waits (~0.1 s). Needs `usb.device`.
---@param opts tb.usbdev.DeviceOpts
---@return tb.usbdev.Device|nil dev, string? err
function usbdev.device(opts) end

---Gadget status. Needs `usb.device`.
---@return tb.usbdev.Status
function usbdev.status() end

return usbdev

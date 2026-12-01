---@meta

---App and system basics.
---@class tb.sys
local sys = {}

---@alias tb.sys.Class "focused"|"visible"|"background"|"service"|"frozen"

---@class tb.sys.App
---@field id string Package id.
---@field name string
---@field version string
---@field slot integer Runtime slot.
---@field service boolean True in the package's headless service instance.
---@field class tb.sys.Class Current scheduling class.

---@class tb.sys.NotifyOpts
---@field title? string
---@field body? string Shown as "title: body" (192 chars max).
---@field led? integer|string Keyboard LED: 0xRRGGBB, "rrggbb", "#rrggbb", "auto" or "off".

---Prints to the USB console, prefixed with the app's name (same as `print`).
---@param ... any
function sys.log(...) end

---Shows a short notice on screen.
---@param text any Converted with tostring.
function sys.toast(text) end

---Shows a notification and optionally sets the keyboard LED. Needs `notify` (silent).
---@param msg string|tb.sys.NotifyOpts
---@return true
function sys.notify(msg) end

---Information about the running app.
---@return tb.sys.App
function sys.app() end

---Lua heap used by this app and its cap, in bytes.
---@return integer used, integer cap
function sys.mem() end

---Checks a declared permission, asking the user if needed (blocks the app until answered). `"background"` takes effect at once when granted.
---@param perm string
---@return boolean granted
function sys.permission(perm) end

---Stops the app. Does not return.
function sys.exit() end

---The firmware's app API level (2 or later; level 1 firmware lacks this function).
---@return integer
function sys.api() end

return sys

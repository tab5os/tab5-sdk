---@meta

---Wake locks, power state and the battery.
---@class tb.power
local power = {}

---@alias tb.power.LockKind
---| "screen" # keeps the screen from dimming and turning off
---| "cpu"    # keeps the system from sleeping
---| "net"    # keeps Wi-Fi up while the screen is dark

---@alias tb.power.State "active"|"dim"|"screen_off"|"sleep"|"soft_off"

---Fields are missing when unknown.
---@class tb.power.Battery
---@field percent? integer State of charge (missing without a valid gauge reading).
---@field volts? number Battery voltage.
---@field usb boolean USB power present.
---@field charging_allowed boolean Charging enabled (not paused for temperature or battery care).
---@field minutes_left? integer Estimate, when known.

---Takes a wake lock; dropped when the app exits. Raises "too many wake locks". Needs `power.lock` (silent).
---@param kind tb.power.LockKind
---@return integer handle
function power.lock(kind) end

---Releases one of this app's wake locks.
---@param handle integer
---@return boolean released false if not yours or unknown.
function power.unlock(handle) end

---Lights a dark or dimmed screen now (for an alarm). Needs `power.lock`.
function power.wake() end

---Current power state.
---@return tb.power.State
function power.state() end

---Battery status.
---@return tb.power.Battery
function power.battery() end

return power

---@meta

---The RX8130 real-time clock (UTC). No permission.
---@class tb.rtc
local rtc = {}

---@class tb.rtc.Time
---@field year integer
---@field month integer 1-12
---@field day integer 1-31
---@field hour integer 0-23
---@field min integer 0-59
---@field sec integer 0-59
---@field wday integer 1-7, Sunday = 1.

---What the RTC and reset logic reported at boot.
---@class tb.rtc.Wake
---@field rtc_ok boolean
---@field flag integer Raw RTC flag register.
---@field alarm boolean Alarm flag was set.
---@field timer boolean Countdown timer flag was set.
---@field voltage_low boolean Time was lost (backup power).
---@field reset_reason integer
---@field power_on boolean
---@field boot_count integer

---Seconds since 1970 (UTC). `nil, "time not set (the RTC lost power)"` when unset. Waits.
---@return integer|nil seconds, string? err
function rtc.now() end

---Broken-down UTC time. Waits.
---@return tb.rtc.Time|nil time, string? err
function rtc.time() end

---Boot-time RTC/reset status.
---@return tb.rtc.Wake
function rtc.wake() end

---Always raises: RTC alarms aren't offered. Use `tb.timer` or a service `timer:` trigger.
---@deprecated
function rtc.alarm(...) end

return rtc

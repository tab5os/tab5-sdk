---@meta

---The BMI270 accelerometer, polled (one shared sample per 20 ms). No permission.
---Axes: +x toward the top edge, +y toward the right edge, +z into the glass; the
---reading points up (flat on its back z = -1). Errors: `nil, "no imu"` or similar.
---@class tb.imu
local imu = {}

---@alias tb.imu.Orientation
---| "face_up"
---| "face_down"
---| "landscape"
---| "landscape_flipped"
---| "portrait_left"  # turned a quarter left: right edge up
---| "portrait_right"

---@class tb.imu.Reading
---@field x number g
---@field y number g
---@field z number g
---@field g number Magnitude, g.
---@field temp? number Die temperature, °C (missing when unreadable).
---@field orientation tb.imu.Orientation

---Full reading. Waits.
---@return tb.imu.Reading|nil reading, string? err
function imu.read() end

---Acceleration in g. Waits.
---@return number|nil x, number|string|nil y_or_err, number? z
function imu.accel() end

---Die temperature in °C (runs warm). Waits.
---@return number|nil celsius, string? err
function imu.temp() end

---Which way the device faces. Waits.
---@return tb.imu.Orientation|nil orientation, string? err
function imu.orientation() end

---Always raises: IMU interrupts aren't offered (they would cut main power). Poll instead.
---@deprecated
function imu.on(...) end

return imu

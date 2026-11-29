---@meta

---GPIO on the expansion ports. Pins are named by port. Needs `gpio:<port>`.
---A pin has one owner: opening one another app holds raises "in use", one you
---hold raises "already open". Port A, M5-Bus and ext pins hold EXT5V while open.
---@class tb.gpio
local gpio = {}

---@alias tb.gpio.PinName
---| "porta.G53" # Grove white (SDA/TX)
---| "porta.G54" # Grove yellow (SCL/RX)
---| "bus.G2" | "bus.G3" | "bus.G4"
---| "bus.G5"  # SPI SCK
---| "bus.G6"  # debug UART TX
---| "bus.G7"  # debug UART RX
---| "bus.G16" # ADC1
---| "bus.G17" # ADC1
---| "bus.G18" # SPI MOSI
---| "bus.G19" # SPI MISO
---| "bus.G37" # UART TX, strapping pin
---| "bus.G38" # UART RX, strapping pin
---| "bus.G45" | "bus.G47" | "bus.G48"
---| "bus.G51" # ADC2
---| "bus.G52" # ADC2
---| "ext.G49" # ADC2
---| "stamp.G33" | "stamp.G46"

---@alias tb.gpio.Port "porta"|"bus"|"ext"|"stamp"
---@alias tb.gpio.Edge "rising"|"falling"|"both"|"none"

---@class tb.gpio.OpenOpts
---@field mode? "in"|"out"|"od" Default "in" ("od": open drain).
---@field pull? "up"|"down"|"none" Default "none".
---@field value? integer|boolean Initial output level, default 0.
---@field edge? tb.gpio.Edge Needs a callback; default "both" when a callback is given.
---@field debounce? integer 0..250 ms, default 5.
---@field rate? integer 1..200 callbacks a second at most, default 50.

---@class tb.gpio.PinInfo
---@field name tb.gpio.PinName
---@field gpio integer
---@field port tb.gpio.Port
---@field adc boolean
---@field strapping boolean
---@field state "free"|"mine"|"other"|"bus"

---@class tb.gpio.HandleInfo: tb.gpio.PinInfo
---@field out boolean Opened as an output.
---@field callbacks integer Edge callbacks posted.
---@field dropped integer Edges coalesced or dropped.

---An open pin. Closes on `close()`, `__gc` and app stop (back to a high-Z input).
---@class tb.gpio.Pin
local Pin = {}

---Current level.
---@return integer level 0 or 1
function Pin:read() end

---Sets the output level. Raises on an input.
---@param v integer|boolean
function Pin:write(v) end

---Inverts the output. Raises on an input.
---@return integer level The new level.
function Pin:toggle() end

---Sets the edge callback; `pin:on(nil)` or `pin:on("none")` stops it.
---@param edge tb.gpio.Edge|nil
---@param fn? fun(level: integer)
function Pin:on(edge, fn) end

---Pin and handle info.
---@return tb.gpio.HandleInfo
function Pin:info() end

---Closes the pin (idempotent).
function Pin:close() end

---Opens a pin. Second result: a warning for strapping pins (also shown as a toast). Needs `gpio:<port>`.
---@param pin tb.gpio.PinName|string
---@param opts? tb.gpio.OpenOpts
---@param fn? fun(level: integer) Debounced edge callback.
---@return tb.gpio.Pin pin, string? warning
function gpio.open(pin, opts, fn) end

---Every port pin and who holds it.
---@return tb.gpio.PinInfo[]
function gpio.pins() end

---One pin's info, or nil for an unknown name.
---@param name tb.gpio.PinName|string
---@return tb.gpio.PinInfo|nil
function gpio.info(name) end

return gpio

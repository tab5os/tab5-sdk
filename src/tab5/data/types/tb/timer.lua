---@meta

---Timers. Callbacks run as new handlers (their own coroutine).
---@class tb.timer
local timer = {}

---Calls `fn` once after `ms` milliseconds. Raises "too many timers".
---@param ms integer Delay; negative is treated as 0.
---@param fn fun()
---@return integer id
function timer.after(ms, fn) end

---Calls `fn` every `ms` milliseconds (at least 10 ms). Raises "too many timers".
---@param ms integer Period; values below 10 become 10.
---@param fn fun()
---@return integer id
function timer.every(ms, fn) end

---Cancels a timer from `after` or `every`.
---@param id integer
---@return boolean cancelled false if the id was unknown or already done.
function timer.cancel(id) end

---Suspends the current handler for `ms` milliseconds; other handlers keep running. Waits.
---@param ms integer
function timer.sleep(ms) end

---Monotonic milliseconds since boot.
---@return integer ms
function timer.now() end

return timer

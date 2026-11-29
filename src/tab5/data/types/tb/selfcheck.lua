---@meta

---Self-check output: prints `SELFCHECK <id> <step> PASS|FAIL|SKIP <detail>` lines
---and `SELFCHECK <id> DONE PASS|FAIL`.
---@class tb.selfcheck
local selfcheck = {}

---@class tb.selfcheck.Checker
---@field id string
---@field failed integer Number of FAIL steps so far.
---@field n integer Number of steps printed.
local Checker = {}

---Prints a PASS line.
---@param step string
---@param detail? any
function Checker:pass(step, detail) end

---Prints a FAIL line and counts it.
---@param step string
---@param detail? any
function Checker:fail(step, detail) end

---Prints a SKIP line.
---@param step string
---@param detail? any
function Checker:skip(step, detail) end

---PASS if `ok` is truthy, else FAIL; returns `ok`.
---@generic T
---@param step string
---@param ok T
---@param detail? any
---@return T ok
function Checker:check(step, ok, detail) end

---Runs `fn` in pcall; an error becomes a FAIL (nothing is printed on success).
---@param step string
---@param fn fun()
---@return boolean ok
function Checker:try(step, fn) end

---Prints the DONE line.
---@return boolean passed true if nothing failed.
function Checker:done() end

---Creates a checker.
---@param id? string Default: this app's id.
---@return tb.selfcheck.Checker
function selfcheck.new(id) end

return selfcheck

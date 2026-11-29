---@meta

---Native extensions (developer mode only). Unsandboxed code; unloaded when the app stops.
---@class tb.ext
local ext = {}

---Loads `/sd/ext/<name>.elf` and returns what its entry point pushed (normally a table of functions). Raises outside developer mode or on a load error. Needs `native`.
---@param name string a-z 0-9 _ - only, under 32 characters.
---@return any ...
function ext.load(name) end

---Names of the extensions this app has loaded.
---@return string[]
function ext.loaded() end

---Whether developer mode is on (so `load` can work).
---@return boolean
function ext.available() end

return ext

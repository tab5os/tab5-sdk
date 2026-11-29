---@meta

---A small persistent key/value store in `data:/kv.tsv` (256 KB cap), cached per
---instance (an app and its service each have their own cache).
---@class tb.kv
local kv = {}

---@alias tb.kv.Value string|number|boolean

---Returns the stored value, or `default` (nil if omitted) when the key is absent.
---@generic T
---@param key string
---@param default? T
---@return tb.kv.Value|T
function kv.get(key, default) end

---Stores a value (`nil` deletes) and rewrites the file atomically. Raises on other types, when full, or on a write error.
---@param key string
---@param value tb.kv.Value|nil
function kv.set(key, value) end

return kv

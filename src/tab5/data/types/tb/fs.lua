---@meta

---Files on app paths: `app:/` (read-only package folder), `data:/` (private),
---`home:/<kind>/` (needs `storage:<kind>` and an SD card), `usb:/` (a mounted
---USB disk; needs `usb.host`). `..`, `.`, `\` and `:` inside a path raise.
---I/O errors return `nil, message`; bad paths and missing permissions raise.
---@class tb.fs
local fs = {}

---@alias tb.fs.Path string An app path such as "data:/notes.txt".

---@class tb.fs.Entry
---@field name string
---@field dir boolean
---@field size integer Bytes (0 for folders).

---@class tb.fs.Stat
---@field dir boolean
---@field size integer

---Reads a whole file (4 MB max), or with `offset` up to `length` bytes from there
---(API level 4; default and max 4 MB; fewer at the end of the file, "" past it).
---@param path tb.fs.Path
---@param offset? integer
---@param length? integer
---@return string|nil data, string? err
function fs.read(path, offset, length) end

---Writes a whole file, atomically (replaces it).
---@param path tb.fs.Path
---@param data string
---@return true|nil ok, string? err
function fs.write(path, data) end

---Appends to a file, creating it if needed.
---@param path tb.fs.Path
---@param data string
---@return true|nil ok, string? err
function fs.append(path, data) end

---Lists a folder.
---@param path tb.fs.Path
---@return tb.fs.Entry[]|nil entries, string? err
function fs.list(path) end

---Stats a path: a table, or a single `nil` when it doesn't exist, or `nil, err` on an I/O error.
---@param path tb.fs.Path
---@return tb.fs.Stat|nil info, string? err
function fs.stat(path) end

---Whether a file or folder exists.
---@param path tb.fs.Path
---@return boolean
function fs.exists(path) end

---Removes a file or an empty folder.
---@param path tb.fs.Path
---@return true|nil ok, string? err
function fs.remove(path) end

---Creates a folder and any missing parents.
---@param path tb.fs.Path
---@return true|nil ok, string? err
function fs.mkdir(path) end

---Renames or moves a file within the same root.
---@param from tb.fs.Path
---@param to tb.fs.Path
---@return true|nil ok, string? err
function fs.rename(from, to) end

return fs

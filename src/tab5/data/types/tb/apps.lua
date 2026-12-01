---@meta

---Opening files with other apps (API level 2). These functions work in any app; the rest of
---`tb.apps` (list, launch, stop, install, ...) needs `system` and is for built-in apps only, so it
---isn't described here.
---
---An app says what it opens with `[[handlers]]` in manifest.toml and receives the file as
---`on_command(command, path)`, with `path` in its own namespace (`home:/<kind>/...` with
---`storage:<kind>`, `data:/...`, or a read-only one-file grant `open:/<n>/<name>`).
---@class tb.apps
local apps = {}

---@class tb.apps.Handler
---@field id string        # package id
---@field name string      # app name
---@field command string   # what on_command gets ("open" by default)
---@field title string     # the handler's title, or the app name
---@field default boolean  # the user's default for this type
---@field any boolean      # matched through ext = ["*"]

---@class tb.apps.ChooseOpts
---@field always? boolean  # false hides the "Always use <app>" rows

---Open `path` with app `id`, else the default app for its type, else the only app that handles it exactly,
---else ask the user (waits). A folder goes to the app handling "folder" (Files).
---Raises on a bad path, a missing file, or a bare extension.
---@param path string a path this app can read
---@param id? string
---@return true|nil ok
---@return string id_or_err  # the app's id, or "cancelled" (the user dismissed the chooser), "no app opens .x files", ...
function apps.open(path, id) end

---Always ask which app opens `path`, then open it (waits).
---@param path string
---@return true|nil ok
---@return string id_or_err  # "cancelled" also when no app opens it
function apps.open_with(path) end

---Show the "Open <name> with" chooser alone (waits).
---@param path string
---@param opts? tb.apps.ChooseOpts
---@return string? id      # nil on Esc, or when nothing handles it
---@return boolean? always # the user picked an "Always use" row
function apps.choose(path, opts) end

---Apps that open `path` or an extension ("mp3", ".mp3", "folder"): the default first, then exact matches, then "*" ones.
---@param path_or_ext string
---@return tb.apps.Handler[]
function apps.handlers(path_or_ext) end

---The default app's id for an extension (or a path's extension), or nil.
---@param ext_or_path string
---@return string?
function apps.default(ext_or_path) end

---Every saved default: {ext = id}.
---@return table<string, string>
function apps.defaults() end

---Set the default app for `ext` (or a path's extension). Any app may set one where none exists;
---only built-in apps holding `system` or `files` may change or clear one. `id` must handle that type.
---@param ext string
---@param id? string nil clears (Settings / Files only)
---@return true|nil ok
---@return string? err
function apps.set_default(ext, id) end

---Every extension some installed app opens exactly ("folder" included, "*" not): {ext = {id, ...}}.
---@return table<string, string[]>
function apps.types() end

return apps

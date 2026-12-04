---@meta
---@class tb.worker
local worker = {}
function worker.spawn(path_or_opts, opts) end
function worker.post(msg, buf) end
function worker.sleep(ms) end
function worker.now() end
return worker

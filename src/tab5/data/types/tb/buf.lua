---@meta
---API level 5 compute & data modules: tb.buf, tb.dsp, tb.json, tb.zlib, tb.crypto, tb.worker.
---See tab5os/sdk/tb/compute.d.lua for full signatures.
---@class tb.buf
local buf = {}
function buf.new(dtype, count) end
function buf.u8(count) end
function buf.i16(count) end
function buf.i32(count) end
function buf.f32(count) end
function buf.f64(count) end
function buf.from_string(str, dtype) end
function buf.from_table(tbl, dtype) end
function buf.blit(dst, dw, dh, src, sw, sh, dx, dy, alpha) end
function buf.scale(dst, dw, dh, src, sw, sh) end
function buf.rotate(dst, dw, dh, src, sw, sh, angle_deg) end
return buf

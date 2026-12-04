---@meta
---@class tb.dsp
local dsp = {}
function dsp.fft(re, im) end
function dsp.ifft(re, im) end
function dsp.rfft_mag(samples, opts) end
function dsp.window(buf, kind) end
function dsp.fir(samples, coeffs, out) end
function dsp.biquad(kind, fs, fc, q, gain_db) end
function dsp.resample(samples, src_rate, dst_rate) end
function dsp.rms(buf) end
function dsp.peak(buf) end
function dsp.db(val) end
function dsp.dc_remove(buf) end
function dsp.zcr(buf) end
return dsp

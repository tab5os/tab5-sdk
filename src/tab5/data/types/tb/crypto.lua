---@meta
---@class tb.crypto
local crypto = {}
function crypto.random(n) end
function crypto.sha256(data) end
function crypto.sha384(data) end
function crypto.sha512(data) end
function crypto.blake2s(data, outlen, key) end
function crypto.hmac_sha256(key, data) end
function crypto.hmac_blake2s(key, data) end
function crypto.aes_gcm_seal(key, iv, pt, ad) end
function crypto.aes_gcm_open(key, iv, ct, tag, ad) end
function crypto.aes_ctr(key, iv, data) end
function crypto.chacha_seal(key, nonce, pt, ad) end
function crypto.chacha_open(key, nonce, ct, ad) end
function crypto.x25519_keypair() end
function crypto.x25519_public(sk) end
function crypto.x25519(sk, pk) end
function crypto.ed25519_keypair(seed) end
function crypto.ed25519_sign(sk, msg) end
function crypto.ed25519_verify(sig, pk, msg) end
function crypto.hex(data) end
function crypto.unhex(hex) end
function crypto.b64enc(data) end
function crypto.b64dec(b64) end
function crypto.eq(a, b) end
return crypto

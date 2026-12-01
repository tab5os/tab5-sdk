---@meta

-- SSH client (API level 3; permission "net"). Host keys: Ed25519, ECDSA
-- (nistp256/384/521) and RSA (rsa-sha2-512/256); user keys: Ed25519, ECDSA and
-- RSA (signing rsa-sha2-512/256), OpenSSH files plain or passphrase-protected,
-- or unencrypted PEM (PKCS#1, SEC1, PKCS#8); curve25519-sha256 with strict KEX, chacha20-poly1305@openssh.com. Calls that
-- talk to the server wait (they yield the app's coroutine, not the UI).
-- Tailnet names and 100.x addresses work when Tailscale is on.

---@class tb.ssh.Session
---@field host string
---@field port integer
---@field key_type string         # "ssh-ed25519", "ecdsa-sha2-nistp256", "ssh-rsa", ...
---@field fingerprint string      # "SHA256:..." as ssh-keygen -l shows it
---@field host_key_line string    # "ssh-ed25519 AAAA..." (known_hosts form)
---@field server_version string
local Session = {}
---@return boolean
function Session:is_open() end
function Session:close() end
---Each returns true, or false + the methods the server still accepts
---("publickey,password"), or nil + an error if the connection failed (or, for
---auth_key, a key problem: then a third value says which).
---@param user string
---@return boolean|nil ok, string? methods_or_err
function Session:auth_none(user) end
---@param user string
---@param password string
---@return boolean|nil ok, string? methods_or_err
function Session:auth_password(user, password) end
---@param user string
---@param private_pem string   # an Ed25519, ECDSA or RSA private key (OpenSSH format, or unencrypted PEM/PKCS#8)
---@param passphrase? string    # for an encrypted key (decrypting takes about a second)
---@return boolean|nil ok, string? methods_or_err, "need_passphrase"|"bad_passphrase"|"bad_key"|nil code
function Session:auth_key(user, private_pem, passphrase) end
---@param user string
---@param prompt fun(name: string, instruction: string, prompts: {text: string, echo: boolean}[]): string[]|nil
---@return boolean|nil ok, string? methods_or_err
function Session:auth_kbdint(user, prompt) end
---A shell (or `cmd`) on a new channel. term nil = "xterm-256color"; pty = false: none.
---@param opts? {term?: string, pty?: boolean, cols?: integer, rows?: integer, px_w?: integer, px_h?: integer, env?: table<string, string>, cmd?: string}
---@return tb.ssh.Channel|nil ch, string? err
function Session:shell(opts) end
---Run a command without a terminal; waits for it to exit.
---@param cmd string
---@return string|nil stdout, integer|string status_or_err, string? stderr
function Session:exec(cmd) end

---@class tb.ssh.Channel
local Channel = {}
---A stream handle for ui terminal:attach().
---@return integer
function Channel:stream() end
---@param data string
---@return boolean
function Channel:write(data) end
---@param cols integer
---@param rows integer
---@param px_w? integer
---@param px_h? integer
function Channel:resize(cols, rows, px_w, px_h) end
---@param name string   # "INT", "TERM", ...
function Channel:signal(name) end
function Channel:eof() end
function Channel:close() end
---Output when no terminal is attached.
---@param fn fun(data: string, is_stderr: boolean)|nil
function Channel:on_data(fn) end
---@param fn fun(exit_status: integer, signal: string|nil)|nil
function Channel:on_close(fn) end

---@class tb.ssh
local ssh = {}
---TCP connect, version exchange and key exchange. Waits.
---@param host string
---@param port? integer
---host_key_algorithms: what to accept, in order (default Ed25519, ECDSA, RSA);
---known_hosts: a path whose key types for this host are asked for first.
---@param opts? {timeout_ms?: integer, host_key_algorithms?: string|string[], known_hosts?: string}
---@return tb.ssh.Session|nil s, string? err
function ssh.connect(host, port, opts) end
---A new Ed25519 key, or with a table `{type = "ecdsa", bits = 256|384|521, comment?, passphrase?}`
---an ECDSA key (RSA keys aren't generated on the device: import one). With a
---passphrase, encrypted as ssh-keygen does (aes256-ctr, bcrypt).
---@param comment? string|{type?: "ed25519"|"ecdsa", bits?: integer, comment?: string, passphrase?: string}
---@param passphrase? string
---@return string private_pem, string public_line
function ssh.keygen(comment, passphrase) end
---The public line, whether the key is encrypted, and its type ("ssh-ed25519",
---"ssh-rsa", "ecdsa-sha2-nistp256"...). No passphrase needed; an encrypted
---key's line has no comment.
---@param private_pem string
---@return string|nil public_line, boolean|string encrypted_or_err, string? type
function ssh.public_key(private_pem) end
---Re-encrypt a key: old passphrase (nil: a plain key) -> new (nil or "": none).
---Always returns OpenSSH's format (a PEM key comes back converted).
---@param private_pem string
---@param old string|nil
---@param new string|nil
---@return string|nil pem, string? err, "need_passphrase"|"bad_passphrase"|"bad_key"|nil code
function ssh.set_passphrase(private_pem, old, new) end
---"SHA256:..." for a public key / known_hosts line.
---@param line string
---@return string|nil
function ssh.fingerprint(line) end
---Check a session's host key against an OpenSSH known_hosts file.
---@param s tb.ssh.Session
---@param path string
---@return "known"|"new"|"changed" state, string? stored_line
function ssh.check_host(s, path) end
---Remember (or replace) the session's host key in a known_hosts file.
---@param s tb.ssh.Session
---@param path string
function ssh.trust_host(s, path) end

return ssh

---@meta

-- Tailscale (API level 3). Status for any app with "net"; up/down/logout are
-- for built-in apps ("system": Settings). While it runs, sockets reach tailnet
-- devices by 100.x / fd7a: address or name (getaddrinfo asks MagicDNS first).
-- Traffic goes directly over UDP when disco finds a path, else through DERP.

---@class tb.tailscale.Status
---@field state "stopped"|"starting"|"needs_login"|"running"|"error"
---@field message string
---@field login_url? string     # in needs_login: open it on another device
---@field enabled boolean
---@field name string           # this device's MagicDNS name
---@field domain string         # the tailnet's domain
---@field ip string             # "100.x.y.z" ("" until assigned)
---@field ip6 string            # "fd7a:115c:a1e0::..." ("" until assigned)
---@field derp integer          # home DERP region
---@field endpoints string[]    # our direct-path endpoints ("1.2.3.4:41641")
---@field control_url string
---@field hostname string
---@field has_auth_key boolean
---@field accept_routes boolean # use peers' subnet routes
---@field accept_dns boolean    # MagicDNS / the tailnet's DNS settings
---@field exit_node string      # "" = none
---@field shields_up boolean    # incoming connections refused
---@field portmap string        # the router's port mapping: "PCP", "NAT-PMP", "UPnP" or ""
---@field acl_rules integer     # the tailnet's packet filter rules in force
---@field acl_dropped integer   # packets from peers it dropped

---@class tb.tailscale.Peer
---@field name string
---@field fqdn string
---@field ip string
---@field ip6 string
---@field os string
---@field online boolean
---@field active boolean        # a WireGuard session is up
---@field derp integer
---@field rx integer
---@field tx integer
---@field handshake_ago? integer # seconds
---@field path string           # "direct 1.2.3.4:41641", "relay", or "" before any traffic
---@field latency_ms? integer   # direct path round trip
---@field exit_node boolean     # offers to be an exit node
---@field is_exit boolean       # this device's exit node
---@field routes string         # subnet routes it offers, "10.0.0.0/24, ..."


---@class tb.tailscale
local tailscale = {}
---@return tb.tailscale.Status
function tailscale.status() end
---@return tb.tailscale.Peer[]
function tailscale.peers() end
---MagicDNS: an IPv4 address by name ("host", "host.tailnet.ts.net", split DNS names).
---@param name string
---@return string|nil
function tailscale.resolve(name) end
---The tailnet device behind an address ("100.x.y.z" / "fd7a:..."), e.g. a
---server's sock:peer(); nil for addresses that aren't a peer's.
---@param ip string
---@return tb.tailscale.Peer|nil
function tailscale.whois(ip) end
---Whether tailnet traffic flows (registered, with an address).
---@return boolean
function tailscale.running() end
---(system) Save and (re)start. Returns at once; watch status().
---@param opts? {control_url?: string, auth_key?: string, hostname?: string, accept_routes?: boolean, accept_dns?: boolean, exit_node?: string, shields_up?: boolean}
function tailscale.up(opts) end
---(system) Save settings; restarts only if Tailscale is on.
---@param opts {control_url?: string, auth_key?: string, hostname?: string, accept_routes?: boolean, accept_dns?: boolean, exit_node?: string, shields_up?: boolean}
function tailscale.set(opts) end
---(system) Stop, and stay off across restarts.
function tailscale.down() end
---(system) Forget this device's node key; the next up() logs in again.
function tailscale.logout() end

return tailscale

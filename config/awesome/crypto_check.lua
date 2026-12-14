-- Self-check for crypto.lua's pure functions, no awesome needed:
--   cd ~/.config/awesome && lua5.3 crypto_check.lua
package.path = "./?.lua;" .. package.path
package.loaded.awful, package.loaded.gears, package.loaded.wibox = {}, {}, {}
local M = require("crypto")

local body = [[{"timestamp":"1797283213","open":"724.11","high":"730.06","low":"644.77","last":"658.15","volume":"3761.63285","vwap":"689.93","bid":"658.38","ask":"658.60","side":"0","open_24":"729.30","percent_change_24":"-9.76","market_type":"SPOT"}]]
local d = assert(M.parse(body))
assert(d.last == 658.15 and d.open_24 == 729.30 and d.timestamp == 1797283213)
assert(M.parse('{"code":"404","errors":[]}') == nil)
assert(M.parse("") == nil)

assert(M.price(46399.98) == "46400" and M.price(658.15) == "658.15")

local now = d.timestamp + 12
local c = { pair = "zecusd", label = "zec" }
assert(M.markup(c, now):find("#586e75") and M.markup(c, now):find("zec"))       -- not loaded: grey label
c.data, c.ok_at = d, now
assert(M.markup(c, now):find("#dc322f") and M.markup(c, now):find("658.15"))   -- below open_24: red
c.data = assert(M.parse(body:gsub('"last":"658.15"', '"last":"800"')))
assert(M.markup(c, now):find("#859900"))                                       -- above open_24: green
assert(M.markup(c, now + 301):find("#586e75"))                                 -- stale: grey

c.data = d
local t = M.tooltip(c, now)
assert(t:find("ZECUSD") and t:find("%-9%.76%% 24h") and t:find("644.77 – 730.06") and t:find("12s ago"))
c.err = "curl exit 28: <timeout> & more"
t = M.tooltip(c, now + 360)
assert(t:find("&lt;timeout&gt; &amp; more") and t:find("6m ago") and not t:find("<timeout>"))

print("crypto_check: ok")

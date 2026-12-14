-- Crypto price widgets: Bitstamp tickers, polled from inside awesome.
-- To change coins, edit COINS: pair = Bitstamp pair, screen = which screen's wibar shows it.
local awful = require("awful")
local gears = require("gears")
local wibox = require("wibox")

local COINS = {
  { pair = "btcusd",  label = "btc",  screen = 3 },
  { pair = "paxgusd", label = "paxg", screen = 3 },
  { pair = "ethusd",  label = "eth",  screen = 3 },
  { pair = "solusd",  label = "sol",  screen = 2 },
  { pair = "zecusd",  label = "zec",  screen = 2 },
}

local URL = "https://www.bitstamp.net/api/v2/ticker/"
local INTERVAL = 90      -- seconds between polls
local STALE_AFTER = 300  -- seconds without a good update before a price greys out
local GREEN, RED, GREY = "#859900", "#dc322f", "#586e75"

local M = { coins = COINS }

-- ponytail: pattern match, not a JSON parser; the ticker is a flat object of string values.
-- Switch to require("dkjson") (installed) if Bitstamp ever nests it.
function M.parse(body)
  local t = {}
  for k, v in body:gmatch('"([%w_]+)"%s*:%s*"([^"]*)"') do t[k] = tonumber(v) or v end
  for _, k in ipairs { "last", "open_24", "low", "high", "bid", "ask", "vwap", "volume", "timestamp" } do
    if type(t[k]) ~= "number" then return nil, "unexpected response: " .. body:sub(1, 80) end
  end
  return t
end

function M.price(v) return (v >= 1000 and "%.0f" or "%.2f"):format(v) end

local function span(color, text) return ('<span color="%s"> %s </span>'):format(color, text) end

-- Wibar text: green/red against the price 24h ago, grey when stale or not loaded yet.
function M.markup(c, now)
  local d = c.data
  if not d then return span(GREY, c.label) end
  if now - c.ok_at > STALE_AFTER then return span(GREY, M.price(d.last)) end
  return span(d.last >= d.open_24 and GREEN or RED, M.price(d.last))
end

function M.tooltip(c, now)
  local d, l = c.data, { c.pair:upper() .. " · bitstamp" }
  if not d then
    l[#l + 1] = "waiting for first update"
  else
    local chg = d.last - d.open_24
    l[#l + 1] = ("last     %.2f  %+.2f%% 24h (%+.2f)"):format(d.last, chg / d.open_24 * 100, chg)
    l[#l + 1] = ("range    %.2f – %.2f"):format(d.low, d.high)
    l[#l + 1] = ("open24   %.2f"):format(d.open_24)
    l[#l + 1] = ("bid/ask  %.2f / %.2f"):format(d.bid, d.ask)
    l[#l + 1] = ("vwap     %.2f"):format(d.vwap)
    l[#l + 1] = ("volume   %.1f %s (~$%.1fM)"):format(d.volume, c.label:upper(), d.volume * d.vwap / 1e6)
    l[#l + 1] = ("quote    %s (%ds ago)"):format(os.date("%H:%M:%S", d.timestamp), now - d.timestamp)
  end
  if c.err then
    l[#l + 1] = "⚠ " .. c.err
    if d then l[#l + 1] = ("  last good update %dm ago"):format((now - c.ok_at) // 60) end
  end
  local text = table.concat(l, "\n"):gsub("[<>&]", { ["<"] = "&lt;", [">"] = "&gt;", ["&"] = "&amp;" })
  return "<tt>" .. text .. "</tt>"
end

local function fetch(c)
  awful.spawn.easy_async({ "curl", "-sSf", "--max-time", "10", URL .. c.pair .. "/" },
    function(out, err, _, code)
      local d, why
      if code == 0 then d, why = M.parse(out)
      else why = ("curl exit %d: %s"):format(code, err:match("[^\n]*")) end
      if d then
        c.data, c.ok_at, c.err = d, os.time(), nil
      else
        if not c.err then io.stderr:write(("crypto %s: %s\n"):format(c.pair, why)) end -- log once per outage
        c.err = why
      end
      c.box.markup = M.markup(c, os.time())
    end)
end

local function start()
  for _, c in ipairs(COINS) do
    c.box = wibox.widget.textbox(M.markup(c, os.time()))
    awful.tooltip { objects = { c.box }, timer_function = function() return M.tooltip(c, os.time()) end }
  end
  M.timer = gears.timer { timeout = INTERVAL, autostart = true, call_now = true,
    callback = function() for _, c in ipairs(COINS) do fetch(c) end end }
end

-- This screen's coins, followed by spacer; empty if the screen has none.
-- A textbox is created once per coin and reused if its screen is re-added.
function M.widget(s, spacer)
  if not M.timer then start() end
  local w, n = wibox.layout.fixed.horizontal(), 0
  for _, c in ipairs(COINS) do
    if c.screen == s.index then w:add(c.box); n = n + 1 end
  end
  if n > 0 and spacer then w:add(spacer) end
  return w
end

return M

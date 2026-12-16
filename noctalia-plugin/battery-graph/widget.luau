--!nonstrict
-- Bar icon: battery glyph and percentage. Right click opens the history
-- popup above it. Left click is bound in plugin.toml.

local C = require("./common.luau")

-- Clicking the icon while the popup is open also counts as an outside click,
-- which may close it just before onRightClick runs. Don't reopen it then.
local REOPEN_GUARD_MS = 250
-- UPower stores a history point about once a minute at most.
local POLL_MS = 60000
local DEBOUNCE_MS = 500

local refreshAt = nil
local lastPoll = 0

local function render()
  local battery = noctalia.state.get("battery")
  barWidget.setGlyph(C.glyph(battery))
  barWidget.setText(battery and battery.present and (tostring(battery.percentage) .. "%") or "")
  barWidget.setTooltip(C.status(battery))
  if C.isLow(battery) then
    barWidget.setGlyphColor("error")
  elseif battery and battery.state == "charging" then
    barWidget.setGlyphColor("primary")
  else
    barWidget.setGlyphColor("on_surface")
  end
end

local function wake(at)
  noctalia.setUpdateInterval(math.max(16, at - noctalia.nowMs()))
end

noctalia.state.watch("battery", render)

-- Live updates: refresh shortly after UPower reports a change (plugging in
-- the charger, a new percentage...). Several lines arrive together, so
-- they're batched.
noctalia.runStream("upower --monitor", function(line)
  if string.find(line, "battery_BAT", 1, true) or string.find(line, "line_power", 1, true)
      or string.find(line, "DisplayDevice", 1, true) then
    refreshAt = refreshAt or (noctalia.nowMs() + DEBOUNCE_MS)
    wake(refreshAt)
  end
end)

function update()
  local now = noctalia.nowMs()
  if refreshAt and now >= refreshAt then
    refreshAt = nil
    lastPoll = now
    C.refresh()
  elseif now - lastPoll >= POLL_MS then
    lastPoll = now
    C.refresh()
  end
  wake(refreshAt or (lastPoll + POLL_MS))
  render()
end

function onRightClick()
  local closedAt = noctalia.state.get("popupClosedAt") or 0
  if noctalia.state.get("popupOpen") == true or noctalia.nowMs() - closedAt >= REOPEN_GUARD_MS then
    noctalia.togglePanel(C.POPUP)
  end
end

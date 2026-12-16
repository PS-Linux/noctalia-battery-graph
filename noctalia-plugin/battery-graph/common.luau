--!nonstrict
-- Shared helpers: talks to the battery-history script and keeps the result
-- in plugin state ("battery") so the widget and the popup stay in sync.

local M = {}

M.SCRIPT = noctalia.expandPath("~/.local/bin/battery-history")
M.POPUP = "ps/battery-graph:popup"
-- Ranges offered under the graph, in hours, and how many points to draw for
-- each (about one per pixel at most; the graph is 288 px wide).
M.RANGES = { 24, 12, 6, 1 }
M.POINTS = { [24] = 288, [12] = 240, [6] = 180, [1] = 60 }
M.DEFAULT_HOURS = 6

function M.hours()
  return noctalia.state.get("hours") or M.DEFAULT_HOURS
end

function M.refresh()
  local hours = M.hours()
  noctalia.runAsync({ M.SCRIPT, "status", tostring(hours), tostring(M.POINTS[hours] or 180) }, function(result)
    if result.exitCode ~= 0 then
      if result.stderr ~= "" then
        noctalia.log("battery-graph: " .. result.stderr)
      end
      return
    end
    local battery = noctalia.json.decode(result.stdout or "")
    -- Drop a late answer for a range that's no longer selected.
    if type(battery) == "table" and (battery.hours == nil or battery.hours == M.hours()) then
      noctalia.state.set("battery", battery)
    end
  end, 10000)
end

function M.glyph(battery)
  if battery == nil or not battery.present then
    return "battery-off"
  elseif battery.state == "charging" then
    return "battery-charging"
  end
  local p = battery.percentage
  if p >= 85 then
    return "battery-4"
  elseif p >= 60 then
    return "battery-3"
  elseif p >= 35 then
    return "battery-2"
  elseif p >= 10 then
    return "battery-1"
  end
  return "battery"
end

function M.isLow(battery)
  return battery ~= nil and battery.present and battery.state ~= "charging" and battery.percentage <= 15
end

function M.setHours(hours)
  if hours ~= M.hours() then
    noctalia.state.set("hours", hours)
    M.refresh()
  end
end

-- 5400 -> "1h 30m", 1380 -> "23 min"
function M.duration(seconds)
  local mins = math.floor(seconds / 60 + 0.5)
  if mins < 60 then
    return tostring(mins) .. " min"
  end
  local h = math.floor(mins / 60)
  local m = mins % 60
  if m == 0 then
    return tostring(h) .. "h"
  end
  return string.format("%dh %02dm", h, m)
end

-- "Charging · full in 23 min", "Discharging · 2h 10m left"
function M.status(battery)
  if battery == nil then
    return ""
  elseif not battery.present then
    return "No battery"
  end
  local s = battery.state:sub(1, 1):upper() .. battery.state:sub(2)
  if battery.state == "charging" and battery.timeToFull > 0 then
    s = s .. " · full in " .. M.duration(battery.timeToFull)
  elseif battery.state == "discharging" and battery.timeToEmpty > 0 then
    s = s .. " · " .. M.duration(battery.timeToEmpty) .. " left"
  end
  return s
end

return M

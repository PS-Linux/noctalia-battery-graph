--!nonstrict
-- Popup above the bar icon: current level, then a graph of the charge
-- (0-100%, vertical) over the last few hours (horizontal, oldest on the left).

local C = require("./common.luau")

local GRAPH_W = 288
-- Room on the right for the two buffer values the graph draws past its edge.
local GRAPH_TAIL = 12
local GRAPH_H = 130

local hovered = nil -- index into battery.values under the pointer

-- Minutes before now for value i of n spread over `hours`.
local function minutesAgo(i, n, hours)
  return math.floor((n - i) / (n - 1) * hours * 60 + 0.5)
end

local function agoText(mins)
  if mins <= 0 then
    return "now"
  end
  return C.duration(mins * 60) .. " ago"
end

local function axisLabel(text, align)
  return ui.label({ text = text, fontSize = 10, color = "on_surface_variant", textAlign = align })
end

local function render()
  local battery = noctalia.state.get("battery")
  local rows = {}

  table.insert(rows, ui.row({ gap = 8, align = "center", paddingH = 4 }, {
    ui.glyph({ name = C.glyph(battery), size = 16, color = C.isLow(battery) and "error" or "primary" }),
    ui.label({ text = "Battery", fontWeight = "semibold", flexGrow = 1 }),
    ui.label({
      text = battery and battery.present and (tostring(battery.percentage) .. "%") or "",
      fontWeight = "semibold",
    }),
  }))

  if battery == nil then
    table.insert(rows, ui.label({ text = "Loading…", color = "on_surface_variant" }))
    panel.render(ui.column({ gap = 8, padding = 10 }, rows))
    return
  elseif not battery.present then
    table.insert(rows, ui.label({ text = "No battery found.", color = "on_surface_variant" }))
    panel.render(ui.column({ gap = 8, padding = 10 }, rows))
    return
  end

  local status = C.status(battery)
  if battery.rate and battery.rate > 0 then
    status = status .. string.format(" · %.1f W", battery.rate)
  end
  table.insert(rows, ui.label({ text = status, fontSize = 12, color = "on_surface_variant" }))

  -- Graph, values are 0-1 for the fixed 0-100% scale.
  local n = #battery.values
  local values = {}
  for i, v in ipairs(battery.values) do
    values[i] = math.max(0, math.min(1, v / 100))
  end
  -- ui.graph keeps its last two values just past the right edge (a buffer for
  -- scrolling live data). Repeat the newest value twice so the real data
  -- fills the box exactly, with "now" at the right edge.
  table.insert(values, values[n])
  table.insert(values, values[n])

  local readout
  if hovered and hovered >= 1 and hovered <= n then
    local mins = minutesAgo(hovered, n, battery.hours)
    if hovered - 1 < battery.dataFrom then
      readout = agoText(mins) .. " · no data"
    else
      readout = string.format("%s · %d%%", agoText(mins), math.floor(battery.values[hovered] + 0.5))
    end
  elseif battery.min and battery.max then
    readout = string.format("Last %dh · %d%% – %d%%", battery.hours, battery.min, battery.max)
  else
    readout = string.format("Last %dh", battery.hours)
  end

  table.insert(rows, ui.column({ gap = 4, padding = 8, radius = 8, fill = "surface_container" }, {
    ui.row({ gap = 6 }, {
      ui.column({ width = 30, height = GRAPH_H, justify = "space_between", align = "end", paddingV = 4 }, {
        axisLabel("100%", "end"),
        axisLabel("50%", "end"),
        axisLabel("0%", "end"),
      }),
      ui.graph({
        values = values,
        color = C.isLow(battery) and "error" or "primary",
        lineWidth = 2,
        fillOpacity = 0.3,
        width = GRAPH_W,
        height = GRAPH_H,
        onPointerMove = "onGraphMove",
        onPointerLeave = "onGraphLeave",
      }),
      ui.spacer({ width = GRAPH_TAIL }),
    }),
    ui.row({ gap = 6 }, {
      ui.spacer({ width = 30 }),
      ui.row({ width = GRAPH_W, justify = "space_between" }, {
        axisLabel(tostring(battery.hours) .. "h ago", "start"),
        axisLabel(C.duration(battery.hours * 1800) .. " ago", "center"),
        axisLabel("now", "end"),
      }),
    }),
  }))

  local rangeButtons = {}
  local selectedHours = C.hours()
  for _, h in ipairs(C.RANGES) do
    table.insert(rangeButtons, ui.button({
      key = "range" .. h,
      text = tostring(h) .. "h",
      variant = "ghost",
      controlSize = "sm",
      selected = h == selectedHours,
      flexGrow = 1,
      onClick = function()
        hovered = nil
        C.setHours(h)
        render()
      end,
    }))
  end
  table.insert(rows, ui.row({ gap = 6 }, rangeButtons))

  table.insert(rows, ui.label({
    text = readout,
    fontSize = 11,
    color = hovered and "primary" or "on_surface_variant",
    textAlign = "center",
  }))

  panel.render(ui.column({ gap = 8, padding = 10 }, rows))
end

function onGraphMove(normX, _normY)
  local battery = noctalia.state.get("battery")
  if battery == nil or battery.values == nil then
    return
  end
  local n = #battery.values
  local i = math.floor(tonumber(normX) * (n - 1) + 0.5) + 1
  i = math.max(1, math.min(n, i))
  if i ~= hovered then
    hovered = i
    render()
  end
end

function onGraphLeave()
  hovered = nil
  render()
end

noctalia.state.watch("battery", render)
noctalia.state.watch("hours", render)

function onOpen()
  noctalia.state.set("popupOpen", true)
  hovered = nil
  render()
  C.refresh()
end

function onClose()
  noctalia.state.set("popupOpen", false)
  noctalia.state.set("popupClosedAt", noctalia.nowMs())
end

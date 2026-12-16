# Battery graph bar button

A battery button for the [Noctalia](https://noctalia.dev) bar that shows the
level like the built-in battery widget, plus a popup with a graph of the
charge over time.

![The battery popup above the bar's battery icon, graphing the charge over the last hour rising from 61% to 94% while charging, with 24h, 12h, 6h and 1h range buttons](docs/popup.png)

- The icon shows the battery level and percentage. It is the accent colour
  while charging and red at 15% or less on battery. Hover for the status
  ("Charging · full in 23 min", "Discharging · 2h 10m left").
- **Left click** the icon for Noctalia's power panel, like the built-in
  battery widget.
- **Right click** the icon to open a popup above it with:
  - the level, charging state, time to full/empty and power draw;
  - a graph of the charge (0–100%, vertical) over time (horizontal, oldest on
    the left, "now" on the right);
  - **24h · 12h · 6h · 1h** buttons to pick the time range (6h on open);
  - the lowest and highest level in that range. Point at the graph to see the
    level at that time instead.

## Install

```bash
./install.sh
```

It puts the button in place of the built-in battery widget (or before the
control center if that isn't in the bar). Re-running it is safe and also
updates an existing install. `./uninstall.sh` removes it and puts the built-in
battery widget back.

Requirements: Noctalia with plugin API 43+, UPower (`upower`, `busctl`),
`jq` and `python3`.

## What gets installed where

| File | Purpose |
| --- | --- |
| `~/.local/bin/battery-history` | Does the work: `status [hours] [points]` prints the current state and the charge history as JSON. |
| `~/.local/share/noctalia-local-plugins/battery-graph/` | The Noctalia plugin (`ps/battery-graph`), registered as plugin source `local`. |

The installer also adds a `[widget.battery-graph]` entry to Noctalia's settings
(`~/.local/state/noctalia/settings.toml`) and puts it in the bar's widget list.

## How it works

- Nothing runs in the background to record the history: UPower already keeps
  one for each battery (`/var/lib/upower/history-charge-*.dat`). The script
  reads it over D-Bus (`GetHistory`) and resamples it to evenly spaced points
  for the graph: 288 for 24h (one per 5 min), 240 for 12h, 180 for 6h, 60
  for 1h.
- UPower only stores a point when the level changes, so the script asks for a
  day more than the range: a level that sat still for hours still has a
  starting value.
- Between two stored points the line is straight. Where the laptop was off or
  asleep, it joins the last level before to the first one after.
- The history is from the first real battery (`battery_BAT*`), not from a
  wireless mouse or keyboard. The current level and times come from UPower's
  combined display device.
- The icon updates live from `upower --monitor` (plugging the charger in,
  a new percentage), with a 60 s poll as backup.

## Notes

- `ui.graph` keeps its last two values just past its right edge, as a buffer
  for scrolling live data. The popup repeats the newest value twice so the
  data fills the box, and leaves a little room on the right for that tail.
- The selected range resets to 6h when Noctalia restarts. Change
  `DEFAULT_HOURS`, `RANGES` or `POINTS` at the top of `common.luau`.
- Attached panels can only align to an end of the bar, not to a widget, so the
  popup is `position = "bottom_right"` and 380px wide to sit over the icon.
  Change `width` or `position` in `plugin.toml` if it doesn't on your screen.
- Noctalia hot-reloads the `.luau` files; after changing `plugin.toml`, run
  `./install.sh` again. Check a change with
  `noctalia plugins lint noctalia-plugin/battery-graph`.

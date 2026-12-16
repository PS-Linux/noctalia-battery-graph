#!/usr/bin/env bash
# Removes the battery-graph bar button.

set -uo pipefail

PLUGIN_ROOT="$HOME/.local/share/noctalia-local-plugins"
PLUGIN_ID="ps/battery-graph"
WIDGET_NAME="battery-graph"

say() { printf '\033[1;32m==>\033[0m %s\n' "$*"; }

say "Removing the button from the bar (the built-in battery widget goes back in its place)"
read -r BAR_PATH NEW_LIST < <(noctalia config export full | python3 -c '
import sys, tomllib, json
cfg = tomllib.loads(sys.stdin.read())
widget = sys.argv[1]
for name, bar in cfg.get("bar", {}).items():
    if not isinstance(bar, dict):
        continue
    for section in ("start", "center", "end"):
        items = list(bar.get(section, []))
        if widget in items:
            i = items.index(widget)
            if "battery" in items:
                items.pop(i)
            else:
                items[i] = "battery"
            print(f"bar.{name}.{section}", json.dumps(items))
            sys.exit()
' "$WIDGET_NAME")
[ -n "${BAR_PATH-}" ] && noctalia msg config-set "$BAR_PATH" "$NEW_LIST" >/dev/null

say "Disabling plugin"
noctalia msg plugins disable "$PLUGIN_ID" >/dev/null 2>&1

say "Removing files"
rm -f "$HOME/.local/bin/battery-history"
rm -f "$PLUGIN_ROOT"/battery-graph/*.luau "$PLUGIN_ROOT"/battery-graph/plugin.toml
rmdir "$PLUGIN_ROOT/battery-graph" 2>/dev/null

say "Done. The '[widget.$WIDGET_NAME]' entry and the 'local' plugin source stay in"
say "Noctalia's settings; they're harmless, or remove them in Settings."

#!/bin/zsh
# Removes the Pulse Mac helper. Your other Claude Code hooks are left alone.
set -e
DEST="$HOME/.claude-widget"
SETTINGS="$HOME/.claude/settings.json"
AGENT="$HOME/Library/LaunchAgents/com.claudesummary.server.plist"

launchctl bootout "gui/$(id -u)/com.claudesummary.server" 2>/dev/null || true
rm -f "$AGENT"

if [ -f "$SETTINGS" ]; then
  cp "$SETTINGS" "$SETTINGS.before-pulse-uninstall"
  tmp=$(mktemp)
  jq '
    (.hooks // {}) |= with_entries(
      .value |= map(select((.hooks // []) | map(.command) | any(test("claude-widget")) | not))
      | select(.value | length > 0))
    | if (.statusLine.command // "" | test("claude-widget")) then del(.statusLine) else . end
  ' "$SETTINGS" > "$tmp" && mv "$tmp" "$SETTINGS"
fi

rm -rf "$DEST"
echo "✓ Pulse helper removed. Unpair in the iPhone app's Settings, or delete the app."

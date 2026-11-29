#!/bin/zsh
# Sets up this Mac for the Pulse iPhone app (and the older Scriptable widget).
# Safe to run more than once. Keeps your existing hooks (e.g. Island) untouched.
set -e
HERE="${0:A:h}"
PAIR_ONLY=0; [ "$1" = "--pair" ] && PAIR_ONLY=1
DEST="$HOME/.claude-widget"
SETTINGS="$HOME/.claude/settings.json"
HOOK="python3 \"\$HOME/.claude-widget/claude_widget_hook.py\""
ICLOUD="$HOME/Library/Mobile Documents"
PORT=47830
AGENT="$HOME/Library/LaunchAgents/com.claudesummary.server.plist"

mkdir -p "$DEST" "$ICLOUD/com~apple~CloudDocs/ClaudeWidget"
cp "$HERE/mac/claude_widget_hook.py" "$HERE/mac/claude_status_server.py" "$DEST/"
chmod +x "$DEST"/*.py

if [ $PAIR_ONLY = 0 ]; then
# 1. Secret token shared with the iPhone app
[ -s "$DEST/token" ] || { openssl rand -hex 24 > "$DEST/token"; chmod 600 "$DEST/token"; }

# 2. Claude Code hooks (backup first)
[ -f "$SETTINGS" ] || echo '{}' > "$SETTINGS"
cp "$SETTINGS" "$DEST/settings.backup.$(date +%Y%m%d-%H%M%S).json"
tmp=$(mktemp)
jq --arg cmd "$HOOK" '
  def addhook(ev; withMatcher):
    .hooks[ev] = ((.hooks[ev] // []) as $list
      | if ($list | map(.hooks[]?.command) | index($cmd)) then $list
        else $list + [ (if withMatcher then {matcher:"*"} else {} end)
                       + {hooks:[{type:"command", command:$cmd, async:true, timeout:10}]} ]
        end);
  .hooks = (.hooks // {})
  | addhook("SessionStart"; false) | addhook("UserPromptSubmit"; false)
  | addhook("PreToolUse"; true)    | addhook("PostToolUse"; true)
  | addhook("PermissionRequest"; true) | addhook("Notification"; true)
  | addhook("Stop"; false)         | addhook("SessionEnd"; false)
  | if .statusLine == null then .statusLine = {type:"command", command:($cmd + " --statusline")} else . end
' "$SETTINGS" > "$tmp" && mv "$tmp" "$SETTINGS"
echo "✓ Claude Code hooks installed"

# 3. Status server, kept running by launchd
cat > "$AGENT" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>com.claudesummary.server</string>
  <key>ProgramArguments</key><array><string>/usr/bin/python3</string><string>$DEST/claude_status_server.py</string></array>
  <key>EnvironmentVariables</key><dict><key>CLAUDE_WIDGET_PORT</key><string>$PORT</string></dict>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>StandardErrorPath</key><string>$DEST/server.log</string>
</dict></plist>
PLIST
launchctl bootout "gui/$(id -u)/com.claudesummary.server" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$AGENT"
echo "✓ Status server running on port $PORT"
fi

# 4. Pair the iPhone app
HOST="$(scutil --get LocalHostName).local"
IP="$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null || true)"
LINK="pulsemonitor://pair?host=$HOST&ip=$IP&port=$PORT&key=$(cat "$DEST/token")"
cp "$HERE/mac/pair_qr.swift" "$DEST/"
echo "$LINK" | pbcopy
echo ""
echo "Scan this with your iPhone's Camera (or tap Scan QR code in Pulse):"
if ! swift "$DEST/pair_qr.swift" "$LINK" "$DEST/pair.png" 2>/dev/null; then
  echo "(Couldn't draw the QR code here.)"
fi

# Also show the code in a window, so it's easy to scan even when Claude Code ran this
if [ -f "$DEST/pair.png" ]; then
  B64=$(base64 -i "$DEST/pair.png")
  cat > "$DEST/pair.html" <<HTML
<!doctype html><html><head><meta charset="utf-8"><title>Pair Pulse</title>
<style>
  :root { color-scheme: light dark; }
  body { margin:0; min-height:100vh; display:grid; place-items:center; background:#F4EFE6; color:#1C1917;
         font: 17px -apple-system, system-ui, sans-serif; }
  @media (prefers-color-scheme: dark) { body { background:#161311; color:#F5F5F4; } }
  main { text-align:center; padding:32px; }
  h1 { font: 600 40px "New York", ui-serif, Georgia, serif; margin:0 0 8px; }
  p { opacity:.7; margin:0 0 28px; }
  img { width:340px; height:340px; image-rendering:pixelated; background:#fff; padding:20px; border-radius:28px; }
  small { display:block; margin-top:24px; opacity:.55; }
</style></head><body><main>
  <h1>Scan to connect Pulse</h1>
  <p>Open Pulse and tap <b>Scan QR code</b>, or point your iPhone's Camera here.</p>
  <img src="data:image/png;base64,$B64" alt="Pulse pairing code">
  <small>Only scan this with your own phone: it lets Pulse read Claude Code's status from this Mac.</small>
</main></body></html>
HTML
  open "$DEST/pair.html"
fi
echo "A window with the QR code just opened. The pairing link is also on your clipboard."
echo "To show the code again later, run:  zsh \"$HERE/install.sh\" --pair"
echo ""

# 5. Scriptable widget (optional, older option)
cp "$HERE/iphone/Claude Status.js" "$ICLOUD/com~apple~CloudDocs/ClaudeWidget/" 2>/dev/null || true
SCRIPTABLE="$ICLOUD/iCloud~dk~simonbs~Scriptable/Documents"
[ -d "$SCRIPTABLE" ] && cp "$HERE/iphone/Claude Status.js" "$SCRIPTABLE/" || true

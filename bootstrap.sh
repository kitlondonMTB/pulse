#!/bin/zsh
# One-line Pulse setup. Downloads the Mac helper and runs install.sh.
#   curl -fsSL https://raw.githubusercontent.com/kitlondonMTB/pulse/main/bootstrap.sh | zsh
set -e
REPO="${PULSE_REPO:-kitlondonMTB/pulse}"
BRANCH="${PULSE_BRANCH:-main}"
SRC="$HOME/.claude-widget/src"

echo "Downloading Pulse's Mac helper from github.com/$REPO…"
rm -rf "$SRC"; mkdir -p "$SRC"
curl -fsSL "https://codeload.github.com/$REPO/tar.gz/refs/heads/$BRANCH" | tar -xz -C "$SRC" --strip-components 1
zsh "$SRC/install.sh"

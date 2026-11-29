# Pulse: Mac helper

Pulse is an iPhone app and set of widgets that show what **Claude Code** is doing on your Mac: whether it's working or waiting for your permission, the current step, how long it's been going, how much of your limits is left, and a plain-English summary of your day.

This repository has the small helper that runs on your Mac and sends that status to your iPhone over your Wi-Fi.

> Pulse is an independent app. It isn't made by or affiliated with Anthropic.

## What you need

- A Mac with Claude Code installed
- macOS 15 or later (it uses the built-in `python3`, `jq` and `swift`; if macOS asks to install the Command Line Tools, click **Install**)
- The Pulse app on your iPhone, on the same Wi-Fi as your Mac

## Install

**Easiest:** open Pulse on your iPhone, tap **Copy prompt**, and paste it into Claude Code on your Mac. Claude runs the installer and a QR code window opens. Tap **Scan QR code** in Pulse and you're connected.

**Or by hand:** in Terminal, run

```
curl -fsSL https://raw.githubusercontent.com/kitlondonMTB/pulse/main/bootstrap.sh | zsh
```

then scan the QR code that opens. If macOS asks whether **python3** may accept incoming network connections, click **Allow**.

To show the QR code again, run `install.sh --pair`.

## What it changes

- Adds hooks to `~/.claude/settings.json` that record Claude Code's status. A backup of your settings is saved first, and hooks you already have are kept.
- Adds a status line to Claude Code, but only if you don't already have one. It's how Pulse learns your 5-hour and weekly limits.
- Saves its files in `~/.claude-widget`.
- Runs a small status server on port 47830 that starts with your Mac. It only answers requests that carry the secret key from your QR code.

Nothing is sent to the internet. Your iPhone reads the status directly from your Mac.

## Uninstall

Run `uninstall.sh` the same way. It removes the hooks, the status server and `~/.claude-widget`.

## Files

| File | What it does |
|---|---|
| `install.sh` | Sets everything up and shows the pairing QR code |
| `uninstall.sh` | Removes everything |
| `mac/claude_widget_hook.py` | Runs on each Claude Code event and records the status |
| `mac/claude_status_server.py` | Serves the status to your iPhone |
| `mac/pair_qr.swift` | Draws the pairing QR code |
| `ios/` | The iPhone app and widgets (Xcode project) |
| `docs/privacy.md` | Privacy policy |

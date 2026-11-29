# Pulse: App Store submission kit

Copy and paste these into App Store Connect. Fill in everything in [brackets] first.

## App information

- **Name:** Pulse
- **Subtitle (30 max):** Live status for AI coding
- **Category:** Developer Tools (secondary: Productivity)
- **Bundle ID:** com.kitlondon.pulse (widget: com.kitlondon.pulse.widget)
- **App Group:** group.com.kitlondon.pulse (enable it for both IDs in Certificates, Identifiers & Profiles)
- **Privacy policy URL:** https://github.com/kitlondonMTB/pulse/blob/main/docs/privacy.md
- **Support URL:** https://github.com/kitlondonMTB/pulse
- **Age rating:** 4+ (answer "None" to everything)
- **App Privacy:** Data Not Collected

## In-app purchase

| Field | Value |
|---|---|
| Type | Non-Consumable |
| Reference name | Pulse Pro |
| Product ID | `pulse.pro.unlock` |
| Price | £4.99 (UK base price; Apple sets the other countries) |
| Display name | Pulse Pro |
| Description | Every widget size, insights, alerts and themes. |
| Review screenshot | The Pulse Pro screen (Settings › Pulse Pro) |

Attach the in-app purchase to version 1.0 before you submit, or Apple will reject the build.

## Description

> Requires a Mac running Claude Code, with Pulse's free Mac helper installed.

Pulse keeps you in the loop while Claude Code works on your Mac. Glance at your Home Screen and see:

• What it's doing right now, and for how long
• When it needs your permission
• How much of your 5-hour and weekly limits is left
• A plain-English summary of your day: tasks finished, files edited, tokens used

Pulse Pro (one-time purchase):
• Every widget size: medium, large, a tall stack and the Lock Screen
• Seven days of usage history
• The full activity log
• Insights: your streak, busiest day and top project
• Alerts when Claude needs you or your limit runs low
• Themes

Private by design: your iPhone talks directly to your own Mac over Wi-Fi. No accounts, no analytics, no servers.

Pulse is an independent app and isn't affiliated with Anthropic. Claude and Claude Code are trademarks of Anthropic.

**Keywords (100 max):** claude code,ai coding,agent,developer,widget,tokens,usage,limits,terminal,status

## App Review notes

> Pulse shows the status of Claude Code (Anthropic's command-line coding tool) running on the user's own Mac. A free helper on the Mac sends the status to the app over the local network. The helper is open source: https://github.com/kitlondonMTB/pulse.
>
> **Please test with Demo mode:** on first launch, tap "Look around with demo data". It's also in Settings › Connection › Demo mode. Demo mode fills every screen and widget with realistic sample data, so you can review the app without a Mac.
>
> **Pulse Pro** is a one-time non-consumable (pulse.pro.unlock). Open it from Settings › Pulse Pro, or tap any "Unlock with Pro" button. Restore Purchases is on the same screen.
>
> **Local Network** permission is used only to reach the user's own Mac at the address from the pairing QR code.

## Screenshots (6.9" iPhone, 1320 × 2868)

Take these in Demo mode:
1. Now screen showing "Needs you", with the permission card
2. Home Screen with the small, medium and large widgets
3. Usage screen with the limit rings and 7-day chart
4. Insights screen
5. Pulse Pro screen

Add a caption to the first one: "Requires a Mac running Claude Code".

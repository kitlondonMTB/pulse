# Put Pulse on your iPhone

About 10 minutes. You've done most of this before for Island.

## 1. Install the app

1. Double-click **ios/ClaudeSummary.xcodeproj** to open it in Xcode.
2. Click the blue **ClaudeSummary** project in the sidebar. For **both** targets (**ClaudeSummary** and **ClaudeWidget**), open **Signing & Capabilities** and set **Team** to your **paid** developer team.
   - The app now uses an **App Group** so the widgets can share its data. Free Personal Teams can't use App Groups. Until your paid membership is active, remove **App Groups** from both targets to run it. The app still works, but widgets fetch from the Mac on their own and keep the Clay theme.
3. Plug in your iPhone, pick it in the device menu at the top, and press **▶**.

## 2. Connect your Mac

1. In Terminal, run:
   ```
   zsh install.sh   # run this inside the Pulse folder
   ```
   It installs the hooks and the status server, then shows a **QR code**. If macOS asks whether **python3** may accept incoming connections, click **Allow**.
2. Point your iPhone's **Camera** at the QR code and tap the **Pulse** link. Or tap **Paste pairing link** in Pulse, since the link is also on your clipboard.
3. Tap **Allow** for Local Network.

To show the code again: `install.sh --pair`. To remove everything: `uninstall.sh`.

## 3. Add the widgets

Press and hold the Home Screen › **Edit** › **Add Widget** › search **Pulse**. The small **Status** widget is free; everything else needs Pulse Pro.

| You want | Add |
|---|---|
| 2×2 | Small |
| 2×4 | Medium |
| 4×4 | Large |
| Tall 4×2 | Two Small widgets stacked. Press and hold each › **Edit Widget** › set one to **Status** and the other to **Usage** or **Summary** |
| Lock Screen | Rectangular, circular (limit gauge), or inline |

## Good to know

- Your phone and Mac need to be on the same Wi-Fi. Away from home, the app shows the last update.
- iOS refreshes widgets every few minutes. The timer ticks live, and the ↻ button on a widget refreshes it straight away. The app itself updates every 3 seconds.
- Your 5-hour and weekly plan limits only appear when you use Claude Code in Terminal.

## Pulse Pro (one-time £4.99)

**Testing from Xcode:** press ▶ in Xcode. The project uses `ios/Pulse.storekit`, so the buy button works with fake test purchases. To reset them, use **Debug › StoreKit › Manage Transactions**.

**Before the App Store:**
1. Join the Apple Developer Program (paid).
2. The bundle IDs are already `com.kitlondon.pulse` and `com.kitlondon.pulse.widget`, with the App Group `group.com.kitlondon.pulse`. Register all three in your developer account. Xcode does this automatically when you pick your paid team.
3. In App Store Connect, create a **Non-Consumable** in-app purchase with the product ID `pulse.pro.unlock`, priced at £4.99.
4. Add a privacy policy URL. The text in the app's Privacy screen is a starting point.
5. Keep the name **Pulse**. Don't use the Claude name or logo in the app name, icon or screenshots.

The full listing, reviewer notes and screenshot list are in **APP_STORE.md**.

# Manual test checklist

Setup: "Press 🌐 key to" = **Do Nothing**; at least 3 input sources enabled (e.g. ABC, Ukrainian,
Russian); FnSwitch running with Input Monitoring allowed; menu shows no warnings.
Optional log window: `/usr/bin/log stream --level info --predicate 'subsystem == "com.local.fnswitch"'`.

| # | Test | Expected | ✓ |
|---|---|---|---|
| 0 | `defaults read com.apple.HIToolbox AppleFnUsageType` after choosing "Do Nothing" | `0` (confirms the warning's assumption); switch to another option and the menu shows a warning | |
| 1 | Tap Fn once (built-in keyboard) | Switches to the previous source **instantly**, on release | |
| 2 | Tap Fn again (after > 0.5 s) | Back to the original source | |
| 3 | Same with an external Apple keyboard with 🌐 key (if you have one) | Same as 1–2 (confirms key code 63) | |
| 4 | Hold Fn ~1 s, release | No switch | |
| 5 | Fn+F1 / Fn+F2 (or F1/F2 depending on "Use F1, F2… as standard function keys") | Brightness / F1 behave exactly as before; no switch | |
| 6 | Fn+← / Fn+→ in a text editor | Home / End as before; no switch | |
| 7 | Fn+Delete, Fn+E (emoji picker), Fn+click, Fn+scroll, Fn+media key, Fn+Shift | Each behaves as before; no switch | |
| 8 | Double tap, then triple tap (fast) | Double → 3rd most recent source; triple → 4th (or wraps with fewer sources). A single tap afterwards returns to the source used just before | |
| 9 | In a password field (e.g. Safari login, System Settings password prompt): single tap; then a quick Fn+Delete | Record what happens: does the tap switch? Does Fn+Delete wrongly switch? (secure input may hide keyDown from taps) | |
| 10 | Works in Terminal, a browser, an Electron app (VS Code / Slack) | Tap switches in each | |
| 11 | Change source via the menu bar input menu, then tap Fn | Goes back to the source used before the menu change (MRU followed external change) | |
| 12 | Add / remove an input source in Keyboard settings while running | New source joins the cycle at the end; removed source never selected | |
| 13 | Sleep and wake the Mac, then tap | Still works | |
| 14 | Enable Launch at Login, log out and back in, then tap | App running, works; menu shows Launch at Login on | |
| 15 | Hide Menu Bar Icon, then open FnSwitch from Spotlight | Icon reappears | |
| 16 | Hide icon, log out/in (Launch at Login on) | Icon stays hidden after login launch (if it reappears, login-item detection failed and it falls back to visible; report it) | |
| 17 | Menu → Enabled off; tap Fn | No switch; the log stream shows "Event tap removed" | |
| 18 | Settings: tap duration 150 ms, multi-tap 800 ms | Slower taps no longer switch; triple taps easier | |
| 19 | Remove FnSwitch from Input Monitoring while running | Menu shows "not allowed" and the "Open Input Monitoring Settings…" item | |
| 20 | Dictation shortcut "Press 🌐 twice" on, double tap | Expected conflict (dictation starts too), as documented | |

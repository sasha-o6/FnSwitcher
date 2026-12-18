# FnSwitch

A tiny macOS menu bar utility that switches the keyboard input source **instantly** when you tap the
Fn / 🌐 key. It replaces only the system's "Press 🌐 key to → Change Input Source" behavior; every
other Fn combination (Fn+F1…F12, Fn+arrows, Fn+Delete, Fn+E, Fn+click, media keys) keeps working as
before, because FnSwitch only *listens* to events and never changes them.

- **Tap** Fn → previous input source, immediately (switch happens on release).
- **Double / triple tap** (each within 350 ms of the previous release) → 3rd / 4th most recently used
  source, like Cmd+Tab. The order is committed when the window expires.
- **Hold** Fn, or use Fn with any key / click / scroll / media key / other modifier → nothing happens.

macOS 14+, Apple Silicon. No network access, no third-party code. See [SECURITY.md](SECURITY.md).

## Install

```bash
./build-app.sh
ditto build/FnSwitch.app ~/Applications/FnSwitch.app
open ~/Applications/FnSwitch.app
```

Then:

1. **System Settings → Keyboard → "Press 🌐 key to" → "Do Nothing".** Otherwise macOS switches too and
   the two cancel out. FnSwitch never changes this setting; its menu shows a warning while it is not
   "Do Nothing" (read from `com.apple.HIToolbox` → `AppleFnUsageType`, where `0` should mean
   "Do Nothing"; if the key cannot be read, no warning is shown).
2. **Grant Input Monitoring** when prompted, or via the menu item "Open Input Monitoring Settings…"
   (System Settings → Privacy & Security → Input Monitoring → enable FnSwitch). FnSwitch picks the
   permission up within ~3 seconds; if it does not, quit and reopen it. Accessibility is *not* needed.
3. Optional: menu → **Launch at Login**. If macOS asks for approval, allow it in
   System Settings → General → Login Items.

### Keeping the permission across rebuilds

macOS ties Input Monitoring to the app's code signature. With the default ad-hoc signature every rebuild
is a "new" app, so you must re-enable it in Input Monitoring after each rebuild (remove the old entry
with "−" first). To avoid that, create a stable local identity once:

Keychain Access → Certificate Assistant → Create a Certificate… → Name `FnSwitch Local`,
Identity Type *Self Signed Root*, Certificate Type *Code Signing*. Then:

```bash
SIGN_IDENTITY="FnSwitch Local" ./build-app.sh
```

## Menu

| Item | What it does |
|---|---|
| *Current source name* | The active input source (informational). |
| Input Monitoring status | "allowed" / "not allowed". |
| ⚠︎ warnings | Globe key not set to "Do Nothing". |
| Enabled | Off removes the event tap completely: FnSwitch observes nothing until re-enabled. |
| Launch at Login | Registers the app with `SMAppService.mainApp`; shows the real status and any error. |
| Hide Menu Bar Icon | Hides the icon (the app keeps working). |
| Settings… | Max tap duration (150–600 ms, default 300) and multi-tap window (150–800 ms, default 350). |
| Open Input Monitoring Settings… | Shown only while permission is missing. |
| Quit FnSwitch | |

### Getting a hidden icon back

Open FnSwitch again while it is running (Finder, Spotlight, Launchpad, or `open -a FnSwitch`): the icon
reappears. A launch you start yourself always shows the icon; only a launch at login keeps it hidden.

## Known conflicts and limits

- **Dictation shortcut "Press 🌐 twice"** (System Settings → Keyboard → Dictation → Shortcut) also
  reacts to a double tap, so a double tap would both switch sources and start dictation. Pick another
  dictation shortcut or turn dictation off. FnSwitch does not detect this setting (where macOS stores
  it has not been verified).
- **Secure input** (password fields, Terminal's "Secure Keyboard Entry"): macOS may hide some keyboard
  events from event taps while secure input is on. Taps still switch, but an Fn+key combination might
  not be seen as a combination and could switch as well. See [TESTING.md](TESTING.md) item 9.
- **Keyboards:** the Fn/🌐 key must reach macOS as key code 63 (`kVK_Function`), which built-in and Apple
  external keyboards do. On most third-party keyboards Fn is handled inside the keyboard and is invisible
  to macOS, so FnSwitch cannot see it.
- **Non-goal:** CJKV input methods (Japanese/Chinese/Korean IMEs). Selecting them programmatically from a
  background app is unreliable on recent macOS; FnSwitch is meant for Latin/Cyrillic layouts and does
  not try to work around that.
- Only enabled, selectable keyboard input sources take part (not Emoji & Symbols or dictation).

## Development

```bash
./scripts/test.sh      # unit tests (Swift Testing) + no-network source check
swift build            # debug build
./build-app.sh         # release .app in build/
/usr/bin/log stream --level info --predicate 'subsystem == "com.local.fnswitch"'   # app log (no key data is ever logged)
```

With Command Line Tools only (no Xcode), plain `swift test` cannot find the Swift Testing macro plugin;
`scripts/test.sh` passes its path. XCTest is not available without Xcode.

Layout: `Sources/FnSwitchCore` is pure logic (tap detector, MRU sequencer, timing) with no
AppKit/CoreGraphics/Carbon imports; `Sources/FnSwitch` is the event tap, Text Input Sources adapter and
menu bar UI.

## Uninstall

1. Menu → turn off **Launch at Login**, then **Quit FnSwitch**.
2. Remove the app and its data, and reset the permission:

```bash
rm -rf ~/Applications/FnSwitch.app
```

```bash
defaults delete com.local.fnswitch
```

```bash
tccutil reset ListenEvent com.local.fnswitch
```

If you deleted the app before turning off Launch at Login, remove FnSwitch under System Settings →
General → Login Items. Finally set "Press 🌐 key to" back to "Change Input Source" if you want the
system behavior again.

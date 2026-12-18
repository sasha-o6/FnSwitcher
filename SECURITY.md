# Security and privacy

## What FnSwitch can observe

FnSwitch installs one **listen-only** `CGEventTap` at the session level (Input Monitoring permission).
While **Enabled** is on, it receives these event types system-wide:

| Event | What the code reads from it |
|---|---|
| `flagsChanged` | Whether the key code equals 63 (Fn/🌐) and whether the Fn flag is set → "Fn down" / "Fn up". Any other modifier → "other". |
| `keyDown` | Only the event type → "other". The key code and characters are never read. |
| left / right / other mouse down, scroll wheel | Only the event type → "other". |
| `NX_SYSDEFINED` (raw type 14: media, brightness, volume keys) | Only the event type → "other". |

Each event becomes one of three values (`fnDown`, `fnUp`, `other`) plus a monotonic timestamp, and is
fed to a small state machine that keeps only the time of the last Fn press. Nothing else is kept:
no key codes, characters, text, window or app information. Nothing about events is logged, stored or
sent anywhere.

When **Enabled** is off, the tap is removed entirely, so FnSwitch observes nothing.

## What it does with it

When a clean Fn tap is recognized, it calls `TISSelectInputSource` to select another enabled keyboard
input source. That is the only action it takes.

## What it stores

`UserDefaults` domain `com.local.fnswitch`: `enabled`, `hideIcon`, `tapMaxDuration`, `multiTapWindow`
and `mru` (input source IDs such as `com.apple.keylayout.US`, in most-recently-used order).

It *reads* `com.apple.HIToolbox` → `AppleFnUsageType` to warn when the Globe key is not set to
"Do Nothing". It never writes system or global preferences and never kills or launches processes.

## Why a listen-only tap

- A listen-only tap **cannot modify, delay, drop or inject events**. Other Fn behavior keeps working
  because FnSwitch is not in the event delivery path.
- If FnSwitch hangs or crashes, your keyboard keeps working (an active tap that stalls can delay input).
- It needs only **Input Monitoring**, not Accessibility (which would also allow controlling other apps).

## Hardening

- No network code: no `URLSession`, sockets, update checks or telemetry. Enforced by
  `scripts/check-no-network.sh` (source grep, run by `build-app.sh` and `scripts/test.sh`) and by a
  check that the linked binary imports no network or subprocess symbols.
- No `Process`, shell or other subprocess.
- Hardened runtime, **no entitlements**, no third-party dependencies, no plug-ins or dynamic loading.
- Logging via `os.Logger` (subsystem `com.local.fnswitch`) only for tap install/remove, tap re-enable
  after a system timeout, and API error codes (`OSStatus`). String values are `.private` by default.
- With the default ad-hoc signature, the Input Monitoring grant is tied to that exact binary: a
  modified or replaced binary does not inherit it.
- The app is not sandboxed: the sandbox would block the read-only check of `com.apple.HIToolbox`.
  It requests no sandbox exceptions.

# BrightGuard 1.5.0 — automatic ESO console gamma memory and restore

**Author:** Animosity  
**Target:** ESO console clients (PlayStation and Xbox)  
**Game API:** 101051

## What changed in 1.5.0

BrightGuard now remembers brightness calibrations automatically. You no longer need to type `/brightguard remember` after calibrating.

The add-on uses two automatic learning paths:

1. It attaches post-hooks to ESO's existing gamepad and keyboard gamma-slider `OnValueChanged` handlers, and watches the `gammaAdjust` scene. It records the preview value, then waits until the scene closes and verifies that `GAMMA_ADJUSTMENT` was committed to that same value. A declined preview that was not committed does not get saved.
2. It samples the live gamma CVar and graphics profile in the background. A valid non-default value must remain stable across several samples before it is saved as the remembered calibration. This also picks up a non-default value that was already present when BrightGuard loaded.

The remembered value is stored in account-wide SavedVariables. BrightGuard continues to check and restore the value during the first 30 seconds after login, protecting against a late startup reset.

## What it does

- Automatically remembers a confirmed in-game gamma calibration.
- Automatically learns a stable non-default gamma value already present in the game profile or live CVar.
- Keeps the remembered calibration in account-wide SavedVariables.
- Checks the live CVar and graphics profile at login, then performs follow-up checks at 2, 5, 10, 20, and 30 seconds.
- Re-applies the remembered gamma through `SetCVar("GAMMA_ADJUSTMENT", ...)` and requests the game's console-profile save when available.
- Provides status, manual restore, and optional manual remember commands.

## Commands

| Command | Action |
|---|---|
| `/brightguard` or `/brightguard status` | Shows live, profile, remembered values, automatic memory status, and recent log entries. |
| `/brightguard resync` | Attempts to restore the remembered or best available calibration immediately. |
| `/brightguard remember` | Optional manual override: remembers the current live gamma. Not required during normal use. |
| `/brightguard forget` | Clears BrightGuard's remembered value. |
| `/brightguard on` | Enables automatic login restoration. |
| `/brightguard off` | Disables automatic login restoration; manual resync remains available. |

## First-install limitation

No add-on can reconstruct a previous brightness number if the game already erased it before BrightGuard was installed and both the live CVar and game profile now contain only the default value of 100. In that situation, set your preferred brightness once in the game's calibration screen and confirm it. BrightGuard will detect that confirmation and remember it automatically; no `/remember` command is needed. On subsequent logins, it can restore that saved value if ESO resets it.

If a non-default brightness value is still present when BrightGuard is first installed, the background sampler should learn it automatically after it remains stable for a few samples.

## Install

Upload/install the `BrightGuard` folder. It contains one manifest named `BrightGuard.addon` and `Main.lua`.

## Safety and limitations

- BrightGuard only writes the `GAMMA_ADJUSTMENT` CVar.
- It does not overwrite a remembered non-default calibration with the login default of 100.
- It does not hook or replace ESO's global `SetCVar` or slider callback function. It uses ESO's `ZO_PostHookHandler` on the existing slider controls, then verifies the actual CVar result after the scene closes.
- Protected functions are called through `CallSecureProtected` when the client marks them protected. A private or unavailable function is reported rather than bypassed.
- The add-on was statically inspected and packaged here; a live ESO console-client test is still required to confirm behavior on the user's exact client build.

## Files

```text
BrightGuard/
├── BrightGuard.addon
├── Main.lua
└── README.md
```

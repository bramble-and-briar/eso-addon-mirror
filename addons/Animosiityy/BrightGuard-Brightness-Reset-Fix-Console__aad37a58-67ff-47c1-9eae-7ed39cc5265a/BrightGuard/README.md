# BrightGuard 1.3.0 — PS5 / Xbox (Console only)

**Author:** Animosity  
**For:** Elder Scrolls Online on PlayStation 5 and Xbox Series X/S

---

## What it does

Your game keeps resetting brightness to the default at login, so it loads in too dark to see. BrightGuard fixes this: as soon as you log in, **after a short wait for the startup cycle**, it checks whether your screen is still using the brightness you saved in **Calibrate Brightness** — and if the console reset it, it puts your saved value back automatically.

Because of a limitation on console, an add-on cannot *set* any brightness directly (the game ignores those writes). But `ApplySettings()` — the same call as the "Apply" button in video options — makes the game use whatever brightness you saved yourself. BrightGuard uses that one working path every login.

**Startup behavior:** Immediately restores your saved brightness after player activated event, then polls at 5s and 10s intervals for up to 30s total if needed.

---

## Install

1. Copy the whole **`BrightGuard`** folder into your ESO addons directory:
   - **PS5 / Xbox:** upload via the addon manager or your transfer tool, then enable it in-game.
2. Log out and back in so the addon loads on the next login.

---

## First-time setup (one step only)

1. Open **Settings → Video → Calibrate Brightness** once and set the brightness you like.
2. Log out and back in — this ensures your profile has saved it properly.

---

## How to use it

| Command | What it does |
|---|---|
| `/brightguard` (or open the panel) | Shows both brightness values + a "Restore" button |
| `/brightguard resync` | Restores your saved brightness right now |
| `/brightguard on` / `off` | Turn the automatic login restore on or off |

**The in-game panel:** Type `/brightguard` (or press Esc → Add-ons → BrightGuard) to open a small window that displays:
- **Saved brightness** — what you set in Calibrate Brightness
- **Live brightness** — what your screen is using right now  
- A button to restore the saved value manually

---

## Troubleshooting

### Still dark after login?

1. Type `/brightguard` (or open the panel) and check both numbers. If "Saved brightness" reads `100`, set it brighter in Calibrate Brightness again, then log out/in once more so the profile picks up your change.
2. Wait for auto-restore to complete (~30s max), or type `/brightguard resync` if you want it now.

### It said the saved brightness was overwritten?
Set your brightness again in Calibrate Brightness, then run `/brightguard resync`. The addon will stop retrying once that happens to protect your setting.

---

## Files

```
BrightGuard/
├── BrightGuard.addon   (manifest — author Animosity)
├── Main.lua            (all logic, self-contained)
└── README.md
```

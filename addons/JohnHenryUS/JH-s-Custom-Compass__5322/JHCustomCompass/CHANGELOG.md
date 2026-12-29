# JH's Custom Compass — Changelog

## 1.0.0 — Initial release

- Drag-move the stock compass and lock it in place (`/jhc` toggles the lock).
- Set compass width and height in pixels, plus an overall compass scale.
- Center pin label: vertical offset, scale, or hide it entirely.
- Pin scale for the pins riding the compass (stock pins and
  CustomCompassPins pins alike; other addons' pin sizes are left alone).
- Compass bar opacity — the boss bar that shares the frame is not faded.
- Toggle for the cardinal letters (N/E/S/W).
- Settings panel (LibAddonMenu-2.0) under Settings → Addons →
  JH's Custom Compass (`/jhcsettings`); settings are account-wide.
- Settings survive the stock UI's own layout resets (zone changes,
  screen resizes, gamepad-mode and boss-bar style changes) via
  SecurePostHook-based re-application — no insecure hooks, nothing
  taints the call stack.
- Replaces CompassMaintenance.

# Live Crit

A small on-screen window that shows how much of your damage in the current fight came from
crits, updated live. It's the same number as "Damage > Critical %" in Combat Metrics.

```
Crit                  80.1%   [X]
```

The label is white; the number is orange during a fight and grey for the last fight. The window has no border and a 47% background (change with `/livecrit bg`).
The X turns the addon off and hides it; `/livecrit show` brings it back.

Damage is counted the way LibCombat (which Combat Metrics uses) counts it: your damage and
your pets' damage, damage absorbed by shields added to the hit, DoT ticks after the fight
ignored.

## Install

Copy the `LiveCrit` folder into `Documents\Elder Scrolls Online\live\AddOns\` and restart
the game. LibAddonMenu-2.0 is optional: with it you get a settings page under
Settings > Add-Ons > Live Crit.

## Use

The window starts unlocked. Press `.` for the cursor, drag it where you want,
then `/livecrit lock`.

A fight starts with your first hit and ends 3 seconds after you leave combat. The window keeps
the last fight's number until your next hit starts a new one.

| Command (`/livecrit` or `/crit`) | What it does |
| --- | --- |
| `show`, `hide` | Turn the addon on or off |
| `reset` | Start a new fight now |
| `lock`, `unlock` | Fix or move the window |

Everything else (size, background, combat-only, pets, auto reset) is on the settings page,
which needs LibAddonMenu-2.0.

Keybinds for show/hide and reset are under Controls > Keybindings > Live Crit.

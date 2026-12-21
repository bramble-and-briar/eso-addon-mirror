# KoS Support Console (`KoS_SupportTracker`) v3.8.1

Standalone Elder Scrolls Online tank & healer combat console designed to surpass Combat Metrics (CMX) for endgame support roles — with zero required dependencies.

## Highlights
- **Optional Side-by-Side Peer Sync (`LibGroupCombatStats`):** When installed (or used by raid teammates running Hodor Reflexes / `LibGroupCombatStats`), KoS automatically shows synced Tanks & Healers by **`@AccountName`** with live HPS, Overheal %, and War Horn readiness in the **Group** tab and **Discord Copy** summary.
- **Smart Horn & Taunt Alerts:** Live `MAJOR FORCE ACTIVE — HOLD HORN` callouts, boss taunt countdown timers, `REFRESH TAUNT` warnings at `<=2.5s`, and early taunt overwrite tracking.
- **Native Keybindings (`Bindings.xml`):** Configure hotkeys in **Controls → Keybindings → KoS Support Console**.
- **Boss-Only Fight Filter (`/kos bossonly`):** Hide trash pulls inside the 50-fight browser.
- **Widescreen Incoming & Timeline Tabs (`/kos inc`, `/kos tl`):** Enemy ability breakdown, damage type mix, Personal Death Recap, and 3-track HPS/Damage/Coverage timeline graphs with Horn & Death markers.
- **Instant Solo & Group Role Sync:** Switching Tank/Healer in ESO's Group menu immediately updates the ticker bar.
- **Wrap-Around Console Scaling:** Left-click cycles `70%–140%`, right-click shrinks, middle-click resets to `100%`.

## Commands
- `/kos` — Toggle console window
- `/kos sync` — Toggle peer sync on/off (shows active backend)
- `/kos bossonly` — Toggle Boss-Only filter in Fight Browser
- `/kos horn` — Toggle Smart Horn / Major Force hold alert
- `/kos inc` — Open Incoming Enemy Breakdown & Death Recap tab
- `/kos tl` — Open Timeline Graphs tab
- `/kos fights` — Open 50-fight browser
- `/kos boss` — Cycle per-boss debuff filter
- `/kosdiscord` — Open 1-click Discord summary export
- `/koslock` — Lock/unlock HUD bar position
- `/kosscale <0.7–1.4>` — Scale HUD bar

## Credits & Disclosure
Built for Kill On Sight Gaming (MIT License). Portions of development and QA auditing were assisted with AI tooling.


## v3.8.1 Controls
- `/kos alerts [off|minimal|full]` — Live mid-fight alerts (`off` by default so gap tracking stays quiet inside the console; `minimal` for taunt drop alerts only; `full` for all live alerts).
- `/kos sumhide [0-120]` — Post-fight Summary Card timer (`0` by default so it stays visible until the next fight starts or you dismiss it with `X` or `Esc`).

## Contact & Support
Questions, bug reports, or feedback: `killonsightgaming@gmail.com`

Built with AI-assisted development tools and verified live in Elder Scrolls Online.

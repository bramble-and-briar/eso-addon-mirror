# KoS Support Console (`KoS_SupportTracker`) v4.2.1

Standalone Elder Scrolls Online tank & healer combat console designed to surpass Combat Metrics (CMX) for endgame support roles — with zero required dependencies.

## Highlights
- **Optional Side-by-Side Peer Sync (`LibGroupCombatStats`):** When installed (or used by raid teammates running Hodor Reflexes / `LibGroupCombatStats`), KoS automatically shows synced Tanks & Healers by **`@AccountName`** with live HPS, Overheal %, and War Horn readiness in the **Group** tab and **Discord Copy** summary.
- **Smart Boss/Trash History (60 pulls) & Pinning:** Protects Boss fights and Pinned **`[P]`** pulls from trash eviction, skips `<5s` non-boss blips, and includes **Clear Trash** and **Night Bosses** Discord summary export.
- **Smart Horn & Taunt Alerts:** Live `MAJOR FORCE ACTIVE — HOLD HORN` callouts, boss taunt countdown timers, `REFRESH TAUNT` warnings at `<=2.5s`, and early taunt overwrite tracking.
- **Native Keybindings (`Bindings.xml`):** Configure hotkeys in **Controls → Keybindings → KoS Support Console**.
- **Boss-Only Fight Filter (`/kost bossonly`):** Hide trash pulls inside the 60-fight browser.
- **Widescreen Incoming & Timeline Tabs (`/kost inc`, `/kost tl`):** Enemy ability breakdown, damage type mix, Personal Death Recap, and 3-track HPS/Damage/Coverage timeline graphs with Horn, **`YOU DIED`** (white), and Ally Death (red) markers.
- **Instant Solo & Group Role Sync:** Switching Tank/Healer in ESO's Group menu immediately updates the ticker bar.
- **Wrap-Around Console Scaling:** Left-click cycles `70%–140%`, right-click shrinks, middle-click resets to `100%`.

## Commands
> **Changed in v3.9.2:** `/kos` was removed so `KoS Support Console` (`/kost`) coexists cleanly alongside **KoS Gaming Hub** (`/kos`).

- `/kost` — Toggle console window
- `/kost sync` — Toggle peer sync on/off (shows active backend)
- `/kost bossonly` — Toggle Boss-Only filter in Fight Browser
- `/kost cleartrash` — Delete unpinned trash pulls (keeps all Boss & Pinned fights)
- `/kost exportnight` — Open Discord summary of all saved Boss & Pinned pulls
- `/kost horn` — Toggle Smart Horn / Major Force hold alert
- `/kost inc` — Open Incoming Enemy Breakdown & Death Recap tab
- `/kost tl` — Open Timeline Graphs tab
- `/kost skills` — Open Skills & Gaps tab
- `/kost fights` — Open 60-fight browser (`f [n|live]`, `cmp [n]`, `clear`)
- `/kost boss` — Cycle per-boss debuff filter
- `/kost stats` — Print peak resists, crit resist, and HP
- `/kost tank` / `/kost healer` / `/kost role [auto|manual]` — Switch or sync role
- `/kost autophase` / `/kost splitset 75,50,25` / `/kost phase [label]` — Phase split controls
- `/kost roster [4|12|auto]` — Override or auto-detect roster cap
- `/kost export` / `/kost exportfull` — Export single/multi-encounter reports
- `/kost alerts [off|minimal|full]` — Live mid-fight alerts (`off` by default so gap tracking stays quiet inside the console; `minimal` for taunt drop alerts only; `full` for all live alerts).
- `/kost sumhide [0-120]` — Post-fight Summary Card timer (`0` by default so it stays visible until the next fight starts or you dismiss it with `X` or `Esc`).
- `/kost reset` — Reset HUD position, unlock movement, and restore Auto mode/roster
- `/kosmode [auto|solo|dungeon|trial|pvp]` — Cycle or set content mode
- `/kosdiscord [night]` — Open 1-click Discord summary export (or all saved Boss pulls with `night`)
- `/koslock` — Lock/unlock HUD bar position
- `/kosscale <0.7–1.4>` — Scale HUD bar
- `/koshud [auto|on|off]` (or `/kost hud [auto|on|off]`) — Cycle or set Live HUD & post-fight advice card visibility (`auto` shows on Tank/Healer, hides on DPS; background group tracking stays active)

## Credits & Disclosure
Built for Kill On Sight Gaming (MIT License). Portions of development and QA auditing were assisted with AI tooling.

## Contact & Support
Questions, bug reports, or feedback: `killonsightgaming@gmail.com`

Built with AI-assisted development tools and verified live in Elder Scrolls Online.

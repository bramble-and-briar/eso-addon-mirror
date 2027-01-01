# KoS Gaming Hub (v1.2.13) — Kill On Sight Gaming

Release build of the guild hub add-on for **Kill On Sight Gaming** (`KoS`) in *The Elder Scrolls Online*.

## Installation
1. Extract the `KoSGamingHub` folder from the archive into your ESO `AddOns` folder:
   `Documents\Elder Scrolls Online\live\AddOns`
2. Confirm the folder structure is:
   - `AddOns\KoSGamingHub\KoSGamingHub.txt`
   - `AddOns\KoSGamingHub\KoSGamingHub.lua`
   - `AddOns\KoSGamingHub\Bindings.xml`
   - `AddOns\KoSGamingHub\Textures\kos_logo.dds`
   - `AddOns\KoSGamingHub\README.md`
   - `AddOns\KoSGamingHub\CHANGELOG.md`
   - `AddOns\KoSGamingHub\LICENSE`
3. In-game, run `/reloadui` and press Enter.

## Keybind
Bind a custom toggle key under **Controls > KoS Gaming Hub** (**Toggle KoS Gaming Hub**).

## Slash Commands
- `/kos` or `/kosgaming` — Toggle **KoS Gaming Hub** open or closed.
- `/kos debug` — Print live Activity Finder & dungeon SP queue diagnostics.
- `/kosmap [bar|right|full|off]` — Cycle or set map mode (**Compact Bar** default, **Right Sidebar**, **Auto-Open Full**, or **Off**).
- `/kosresetpos` — Reset the hub window and compact map bar positions to defaults.
- `/kosresetbtn` — Reset the **`KoS`** chat launcher button position above chat.
- `/kossize [100|115|130]` — Cycle or set larger hub size (`100%` baseline is fixed as the minimum).
- `/koshelp` — Display the command summary in chat.

> **Using KoS Support Console too?** Both add-ons coexist cleanly: use **`/kos`** for **KoS Gaming Hub** and **`/kost`** for **KoS Support Console**.

## Tabs & Features
- **Guild Halls:** Clean hover-highlighted house list with tooltips and one-click travel to **Poet's House** (`@sinisterpoet`), **Ssyzyil's Crafting Hall** (`@Ssyzyil`), **Lady Souris' Crafting Hall** (`@LadySouris`), **Parse at Ssyzyil's House** (`@Ssyzyil`), and **SneakySnacks' Mundus House** (`@SneakySnacks`).
- **Zone Ports:** Browse and port to online players/zones with a green-free antique color scheme, 15 rows per page, hover highlights, a compact footer with pagination/count/update time, and a simplified **Re-Port Last** button with a full-zone tooltip. Grouped instance targets port with your group, friends use `JumpToFriend`, and ungrouped instance targets recall to the closest matching zone/region wayshrine.
- **Vendors:** 12 specialty ESO vendors with full-row hover highlight and tooltips, themed status colors, a Ready count summary, and the live **Home Campaign** state shown on the Cyrodiil vendor row, plus cached wayshrine lookup, direct closest-wayshrine recall, Cyrodiil/Imperial City campaign auto-queue, and brief click/action feedback.
- **Group Tools:** Ready check, port to crown, gold-accented group role quick-selection, paginated roster controls in the roster header (supports full 24-player raids), a single clear ungrouped message, and dimmed unavailable controls.
- **Pledges:** Live-updating Undaunted pledge tracker with a 3-giver daily tracker (**Maj al-Ragath**, **Glirion the Redbeard**, **Urgarlag Chief-bane** showing **Turn In Ready**, **Active**, **Claimed**, or **Grab Pledge**), a live reset countdown to the **10:00 UTC (NA) / 03:00 UTC (EU)** daily reset, a compact collapsible **PVP Battlegrounds** strip (**Show/Hide**) with selected battleground and daily status summary, a **Normal / Veteran / Both (N+V)** queue toggle, one-click **Queue Pledges** (with eligible count and disabled state when nothing is queueable), **Random Daily**, **Quests / SP** (all 58/58 dungeon Skill Point quests with the 1-line queued-dungeon printout), **Public SP** read-only, auto-tracked per-character tracker (remembered per character alongside **Pledges**) using native ESO checkmark icons, character-persistent Group Event achievement scanning, **`X/36 done · Y left`** progress bar, account-wide alt summary tooltip on hover, one-click **Port Next**, remaining-first sorting, hover tooltips, and 1-click **Port** across all 36 public dungeons, and **Port to Enclave**.

## Disclosure
Developed with AI-assisted coding and code-review tools; reviewed, tested, and maintained by `@sinisterpoet` & Kill On Sight Gaming.

## Support & Feedback
Contact: `killonsightgaming@gmail.com`

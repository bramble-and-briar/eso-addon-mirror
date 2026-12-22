# KoS Gaming Hub (v1.2.7) — Kill On Sight Gaming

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
- **Guild Halls:** One-click travel to **Poet's House** (`@sinisterpoet`), **Ssyzyil's Crafting Hall** (`@Ssyzyil`), **Lady Souris' Crafting Hall** (`@LadySouris`), **Parse at Ssyzyil's House** (`@Ssyzyil`), and **SneakySnacks' Mundus House** (`@SneakySnacks`).
- **Zone Ports:** Browse and port to online players/zones; grouped instance targets port with your group, friends use `JumpToFriend`, and ungrouped instance targets recall to the closest matching zone/region wayshrine.
- **Vendors:** 12 specialty ESO vendors with hover-highlighted wayshrine/action icon buttons, cached wayshrine lookup, direct closest-wayshrine recall, Cyrodiil/Imperial City campaign auto-queue, and brief click/action feedback.
- **Group Tools:** Ready check, port to crown, group role quick-selection, and paginated roster controls (supports full 24-player raids) when grouped.
- **Pledges:** Live-updating Undaunted pledge tracker, smart **Activity Finder** shortcut (jumps to Battlegrounds or Dungeon Finder Specific when queued), one-click **Queue Pledges**, **Random Daily**, **Quests / SP** (queues every unlocked dungeon with an undone Skill Point quest), **Battlegrounds PvP** mode cycle + **Queue BG** (all live Solo/Group modes with daily bonus marker), **Public SP** per-character checklist with auto-tracking and 1-click **Port** across all 36 public dungeons, and **Port to Enclave**.

## Disclosure
Developed with AI-assisted coding and code-review tools; reviewed, tested, and maintained by `@sinisterpoet` & Kill On Sight Gaming.

## Support & Feedback
Contact: `killonsightgaming@gmail.com`

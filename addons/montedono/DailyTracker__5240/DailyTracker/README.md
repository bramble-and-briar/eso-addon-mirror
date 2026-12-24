# DailyTracker

By: `@Montedono` | Version: `1.1.3` | ESO API: `101051 101052` (PC Keyboard, PC Gamepad & Console PS5 / Xbox)

## License

Licensed under the [MIT License](LICENSE) — Copyright © 2026 `@Montedono`.  
Not created by, affiliated with, or sponsored by ZeniMax Media Inc. ([ESO Add-on Terms](https://account.elderscrollsonline.com/add-on-terms))

---

## Description

A low-overhead, spreadsheet-style multi-account and multi-server (NA / EU / PTS) daily activity, crafting & trait research, transmute, event, zone daily, skill-line, set station, stickerbook, and mail-expiration tracker for *The Elder Scrolls Online* — shipped with a unified `DailyTracker.addon` manifest supporting PC Keyboard, PC Gamepad, and Console (PS5 / Xbox).

## Features

- **Low-Overhead, Event-Driven**: Zero `OnUpdate` polling loops; snapshots run only on login, guarded deactivation, UI open, reset, and minimal quest/NPC/mailbox/currency events (zone-scoped for Dragonguard Sanctum & Primary Home).
- **Multi-Account & NA/EU/PTS Tiers**: Shared `DailyTrackerData` across all accounts on the same machine with per-server UTC daily resets (10:00 UTC NA/PTS, 03:00 UTC EU), dedicated Primary & Alternate tabs (with one-time login auto-assign), and combined Vanity tabs with grouped reordering.
- **Native Gamepad & Console UI**: Dedicated `dailyTrackerGamepad` scene registered under *Journal → DailyTracker* in `MAIN_MENU_GAMEPAD`, with 2D D-Pad & Left Stick navigation, active-character auto-focus, sticky row/column anchoring, live `GAMEPAD_RIGHT_TOOLTIP` details, contextual Actions dialog, and native `KEYBIND_STRIP` shortcuts.
- **Auto-Hiding `TO DO` Section**: Surfaces any row with an active **`DO THIS`** flag or **`TURN IN`** quest at the top of character pages (even when home sections are collapsed), with off-screen `<N` / `>M` indicators and `Hide from TO DO`.
- **Crafting & Riding**: 7-segment `BCWJAEP` Daily Crafting Writs (rotation-cycle-aware banked writs) & `Leveled` mastery, 4-segment `BCWJ` `Trait Research` (`[ENOUGH]` slate-blue `#5C94A8` when all required traits are researched and only optional traits remain; configurable per character, defaulting to all traits on col 1 of Primary/Alt tabs and Nirnhoned + Triune/Swift/Protective optional on other characters), 20h `Research Scroll` tracker (`+20h` override), and `Riding` (`AVAIL` / `MM/DD` with `NN/NN/NN` speed/stam/carry or `MAX`).
- **Daily, Event & Zone Dailies**: Shadowy Supplier, Dragonguard, Dragonguard Supply Chest (per-character 30-quest eligibility, account-wide daily completion, auto-hides once looted), Tales of Tribute, Undaunted Pledges, Infinite Archive, LFG transmutables, dynamic Holiday/Cyrodiil/IC events, and 17 DLC/Chapter zones split by Delve / World Boss / World Event.
- **Skills & Mastery**: `Character Level`, `Companions` (all 8), Class/Subclass Mastery, Antiquities, Legerdemain, Guilds & Undaunted Delve—auto-hiding maxed rows unless pinned.
- **Account Rows**: `Daily Login`, `Clear Email` (live scan + daily-reset hireling expiry inference), `Comp Buffs` (8 keepsakes), and `Set Stations` summary, plus a top all-accounts alert strip.
- **Set Stations & Stickerbook Tabs**: Primary Home Grand Master `B/C/W/J` station tracking, plus cross-account `Stickerbook` (`Transmute Crystals` top row, slash-aligned `N/M XX%`, `Undaunted Keys` & 3 collapsible curated Coffer NPCs).
- **Standalone & `LibExtendedJournal`**: Movable, resizable PC window with optional Extended Journal tab integration.

## Dependencies

All dependencies are **optional** (`DailyTracker.addon` runs standalone with built-in UTC reset fallback):

- **Settings (Recommended)**: `LibAddonMenu-2.0` (`>= 41`, PC Keyboard settings) and/or `LibHarvensAddonSettings` (PC Gamepad & Console settings)
- **Optional Enhancements**: `LibServerResetTime` (`>= 200000`, server reset sync; built-in UTC fallback if absent), `LibMultiAccountSets` (PC cross-account Stickerbook), `LibExtendedJournal` (Extended Journal tab), `LibQuestData` (`>= 279`, non-EN title enrichment & `/dt verifyids`)
- *Note (API `101051`/`101052`)*: Enable **Allow Out-of-Date Add-ons** in ESO's Add-Ons menu if any optional library is flagged out-of-date.

## Slash Commands

All subcommands work with both `/dt` (if unclaimed) and `/dailytracker`:

| Command | Action |
| :--- | :--- |
| `/dt` | Toggle the DailyTracker grid (Keyboard window or Gamepad scene) |
| `/dt settings` | Open Settings (LAM2 in Keyboard mode, `LibHarvensAddonSettings` in Gamepad mode; aliases `/dt config`, `/dt options`) |
| `/dt refresh` | Snapshot current character & account (`/dt scan`) |
| `/dt alerts` | Print cross-account mail & login alerts to chat |
| `/dt verifyids` | Verify catalog quest/achievement/skill IDs |
| `/dt forget <NA\|EU\|PTS> <@account>` | Remove stored data & orphaned UI state for an account |
| `/dt help` | Print slash command help |

## Controls & Installation

- **Install**: Extract into `Documents\Elder Scrolls Online\live\AddOns\DailyTracker` (Windows) or `~/Documents/Elder Scrolls Online/live/AddOns/DailyTracker` (macOS), or install on Console via ESO's Add-Ons browser.
- **Keybind / Menu**: *Controls → Keybindings → General → DailyTracker → Toggle DailyTracker* (PC), or *Main Menu → Journal → DailyTracker* (Gamepad / Console).
- **PC Mouse**: Right-click cells (`Do This`, `N/A`, `Done Today`, `Research Optional Traits`, `Research Scroll +20h`), row labels (`Flag Entire Row 'Do This'`, `Clear 'Do This' on Entire Row`, `Pin Row`, `Hide Row` / `Hide from TO DO`), section headers (collapse/reorder), tabs & columns (reorder/hide/filter); drag tabs or columns to reorder; restore via **`Hidden (N)`**.
- **Gamepad / Console**: Navigate cells with **D-Pad** or **Left Stick**, switch tabs with **LB / RB**, toggle `Do This` or cycle meta-tab filters with **X / Square**, expand/collapse sections or open **Actions** (overrides, `Research Optional Traits`, reorder, hide/restore, settings, refresh) with **A / Cross** or **Y / Triangle**, and close with **B / Circle**.

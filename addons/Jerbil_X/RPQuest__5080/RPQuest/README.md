# RPQuest

[![Build](https://github.com/JerbilX/RPQuests/actions/workflows/ci.yml/badge.svg)](https://github.com/JerbilX/RPQuests/actions/workflows/ci.yml)
![Version](https://img.shields.io/badge/version-1.14.0-blue)
![ESO API](https://img.shields.io/badge/ESO%20API-101051-orange)
![Dependencies](https://img.shields.io/badge/dependencies-none-brightgreen)
![Languages](https://img.shields.io/badge/i18n-EN%20%7C%20DE%20%7C%20ES%20%7C%20FR%20%7C%20JP%20%7C%20RU%20%7C%20ZH-informational)
[![License: GPL v3](https://img.shields.io/badge/license-GPLv3-blue)](LICENSE)
[![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/Q7W02BAKN7)

**English** | [Español](README.es.md)

A native, **zero-dependency** add-on for **The Elder Scrolls Online** (`APIVersion: 101051`) that lets you create, play, complete, and share **custom Roleplay quests** directly inside ESO's native UI.

---

## Quick Start

1. **Create a Quest:** Open the Quest Journal (`J`), switch to the **RPQuests** tab, and click **+ New**. Add a title and story, aim at NPCs with your capture keybind (or add hidden discovery spots and NPC dialogues), and save or test it locally with **Test Quest**.
2. **Send to a Player:** Enter the recipient's `@AccountName` in the editor and click **Send Quest** to mail it directly in-game (same megaserver and client language required).
3. **Play & Auto-Report:** The recipient accepts or rejects the quest from **Pending**. Tracking, alerts, and optional map markers run automatically, and results mail back to the Quest Master on completion or failure.

---

## Key Features

- **Native Quest Journal Integration (`J`):** Adds a dedicated **RPQuests** tab with organized sections for **Quests**, **Pending**, **Preparing**, **Sent**, and **Completed**.
- **NPC, Duel & Discovery Objectives:** Capture NPCs or duel targets under your reticle, or mark hidden exploration points with optional sequential order and custom messages.
- **Native NPC Dialogue Injection:** Bind custom dialogue lines, unlockable parchment notes, and player responses to up to 4 ESO NPCs without altering their original options.
- **Parchment Reader & Custom Icons:** Present quests as optional parchment notes (11 native styles) in ESO's Lore Reader, require stealth (**Undetected**), and tag quests with **Black Hand**, **Search**, or **Steal** themes.
- **Spoiler-Free Map Areas & Compass Glow:** Toggle per-quest search, location, and discovery areas on the World Map, plus an amber compass glow when inside an active target area.
- **Automatic 1-to-1 In-Game Mail & Co-op Sharing:** Send quests and receive live accept, complete, fail, and reject reports via in-game mail, with optional 2–4 player co-op group sharing.
- **Built-in Tutorial Pack & Zero Dependencies:** Includes a 3-part Daggerfall tutorial, local **Test Quest** mode, account-wide persistence, and 7 supported ESO client languages with no external libraries.

---

## Installation

1. Download the latest release archive (or clone this repository).
2. Extract the `RPQuest` folder into your ESO AddOns directory:
   - **Windows:** `Documents\Elder Scrolls Online\live\AddOns\RPQuest\`
   - **macOS:** `~/Documents/Elder Scrolls Online/live/AddOns/RPQuest/`
   - **Linux (Steam/Proton):** `<SteamLibrary>/steamapps/compatdata/306130/pfx/drive_c/users/steamuser/Documents/Elder Scrolls Online/live/AddOns/RPQuest/`
3. Verify that `RPQuest.txt` is located directly inside `AddOns/RPQuest/RPQuest.txt`.
4. Launch ESO and enable **RPQuest** in the **Add-Ons** menu. No external libraries are required.

---

## How to Use / Guide

### 1. Roles: Quest Master vs. Player
- **Quest Master (Creator):** Authors custom quests in **Preparing**, captures NPC targets or discovery spots in the world, tests locally with **Test Quest**, configures optional rules or dialogues, and dispatches contracts via in-game mail. Once sent, the Quest Master tracks live status and final outcomes in **Sent**.
- **Player (Recipient):** Receives quest offers in **Pending**, reviews the briefing, and chooses **Accept** or **Reject**. Active quests are tracked automatically in-world, and results are mailed back to the Quest Master with zero manual copy/paste.

### 2. Journal Sections (Exclusive Accordion)
The **RPQuests** tab inside the Quest Journal (`J`) uses an exclusive accordion—expanding one section collapses the others (one active section stays expanded whenever quests exist, and your last open section and selected quest are restored across sessions):
- **Quests:** Always visible at the top of the list (displaying a clear message when no quests have been received yet). Shows your currently accepted and active quests (including `Failed` quests that can be restarted with **Reset**). Select a quest to view **MISSION DETAILS** and **TASKS**, toggle applicable **MAP MARKERS** (**Search Areas** / **Location** / **Discovery**), toggle tracking, jump to the map (**Show on Map**), **Abandon**, or manually complete it via **Complete** (for pure *free-form* quests with no targets/discoveries/dialogues, or once all mandatory targets are done; missing any **Required** discovery or dialogue at resolution fails the quest).
- **Pending:** Incoming quest offers waiting for you to **Accept** or **Reject** (hidden when empty).
- **Preparing:** Unsent quest drafts you are creating or editing as a Quest Master (hidden when empty). You can also copy any **Preparing** or **Sent** quest into **Preparing** to create a fresh editable draft, test it locally (**Test Quest**), or update older schemas (**Migrate**).
- **Sent:** Contracts you have already mailed to players (hidden when empty), showing `From:` / `To:` names, lifecycle and live resolution (`Sent`, `Accepted`, `Rejected`, `Completed`, `Failed`), and automatic completion/failure results (such as `Undetected` vs `Detected` and optional objectives).
- **Completed:** Archive of finished quests you have played (hidden when empty), including final stealth and optional objective outcomes.

### 3. Quest Building Blocks
- **Targets (NPC Elimination & Player Duels):** Aim at any living NPC or another player and press your **Capture Target Under Reticle (NPC)** keybind. Player targets are registered as duel objectives (`EVENT_DUEL_FINISHED`, counting local victories and opponent forfeits while ignoring defeats). Capturing the same target name multiple times stacks into a count (e.g. `Imp x3`); different targets become separate objectives managed from the target dropdown (with delete selected and delete all buttons). For each target, you can set **Map Search Area Size** (`Tiny` / `Small` / `Medium` / `Large` / `Huge`), toggle **Optional target** (allowing the player to finish the quest once all mandatory objectives are complete), configure **Location** (**Capture Loc**, `Tiny` / `Small` / `Medium` / `Large` / `Huge` (`8m` / `23m` / `39m` / `54m` / `70m`) radius, and the **Required** checkbox—unchecked means optional/anywhere, checked fails the quest if eliminated outside the radius), and enter optional **On elimination** and **On elimination (location met)** messages.
- **Hidden Discovery Points:** Stand at an exploration spot and click the **+** icon button (**Add point**) in the **Discoveries** tab of the quest editor. You can configure the trigger radius (`Tiny` / `Small` / `Medium` / `Large` / `Huge` — `8m`, `23m`, `39m`, `54m`, or `70m`), mark points as **Required** (`[Req]`), reorder them with the up/down arrow buttons, toggle **Sequential order (unlock points one by one)** so locked points stay hidden and inactive until the previous point is discovered, and must write a **Discovery Point Message** before saving, testing, or sending. Discovery points remain hidden on the map and compass by default for players to avoid spoilers (creators see purple discovery areas automatically, and players can toggle **Discovery** in **MAP MARKERS**).
- **Stealth (`Undetected`) & Completion Message:** Use the **Undetected Stealth Condition** dropdown in the quest editor (`Disabled`, `Optional`, or `Required`) to track stealth as a bonus condition or fail the quest immediately upon detection. You can also set a **Completion Message (Optional)** displayed when the quest finishes.
- **World Map Search, Location & Discovery Areas (`M`):** Displays per-target approximate search circles using a fixed random offset (with automatic radius scaling on city/subzone maps) and optional soft-orange captured target location circles; circles clear per target as each objective is completed (as well as when the quest is completed or deactivated). All three map layers (Search Areas, Location, and Discovery) are off by default for players and can be toggled independently per quest in **MAP MARKERS** (while any **Show map markers: not recommended** note from **Recommend no map markers to player** appears in **MISSION DETAILS**); **Show on Map** (**M**) remains available whenever a map/area is defined.
- **NPC Dialogues & Unlockable Parchments:** Open dialogue (`E`) with up to 4 native ESO NPCs and click **+ Last NPC** to capture them into the quest's **Dialogues** tab, optionally mark each as **Required** (`[Req]`), write a custom player response option and NPC reply, optionally attach an unlockable parchment note (title + body delivered upon speaking), and customize the per-NPC **Announcement Message** (defaults to `Dialogue (<NPC>)`, or clear the field to suppress the banner text while keeping the sound). When the player speaks to those NPCs, your custom line is injected seamlessly into the native dialogue window without modifying original game options (with a Stage 4 Vampire refusal warning if an NPC refuses to speak); execution state persists across reloads, spoken NPCs and their dialogue responses appear in a collapsible **SPOKEN DIALOGUES** section without revealing total or remaining counts, and dialogue-only quests auto-complete when all dialogues are executed.
- **Parchment Reader (`LORE_READER`):** Enable parchment mode in the **Presentation** tab and pick from 11 native ESO parchment styles (`Scroll`, `Letter`, `Note`, `Yellowed Paper`, `Bloody Paper`, `Stone Tablet`, `Elven Scroll`, `Animal Skin`, `Metal Tablet`, `Rubbing Paper`, `Metal Plate`). Players can open the quest briefing or any unlocked dialogue parchment via **Read Parchment** or the **Open / Cycle Quest Parchments** keybind.
- **Co-op Group Sharing:** Enable **Allow co-op group sharing** in the **Rules & Gameplay** tab so a player can click **Share with Group** to share an active quest with 2–4 party members. Group members stay linked within a 60m proximity tether (with a 15-second grace warning if separated); leaving or disconnecting transitions the quest cleanly to individual continuation.

### 4. In-Game Mail Flow (Automatic)
- **Sending:** Enter the recipient's `@AccountName` (and optional `To (Character)` name) in the quest editor, save, and click **Send Quest** in the quest detail pane. When `@AccountName` is already set in the editor, clicking **Send Quest** sends directly; if no recipient is set, the Mail Send pane opens with an **Optional Roleplay Message** field and a live part counter (1–6 parts via `RPQP`). Both players must be on the same megaserver (e.g. PC-NA or PC-EU) and use the same client language, and ESO blocks sending mail to your own account.
- **Arrival Announcement & Auto-Open:** When a quest mail arrives, RPQuest ingests it automatically and displays an on-screen announcement alerting the player that a new quest is waiting in **Pending** (or rejects and alerts if the quest language does not match the client). By default, **Auto-open RPQuests journal when receiving a new quest** is enabled to automatically open the **RPQuests** tab and select the newly received quest (skipped if you are in combat), and can be toggled off at the bottom of the quest list panel.
- **Accepting & Rejecting:** Clicking **Accept** activates the quest and NPC dialogues (map markers remain off by default until toggled in the quest details), and notifies the Quest Master. Clicking **Reject** declines the offer and notifies the Quest Master.
- **Completion & Failure Reporting:** When the player finishes all objectives (or manually completes a *free-form* quest or one with only optional targets remaining), or fails a required condition (such as stealth, target location, or a **Required** discovery/dialogue missed at resolution), RPQuest automatically mails the `RPQC1` report back to the Quest Master and updates the contract's resolution in **Sent**.
- **World Profile Sync & Compatibility Checks:** Click **Share World Profile** at the top of the quest list to send your `@Account` DLC access and `Character` discovered POI snapshot (`RPQW1`) to a `@Master`; acceptance and completion reports also piggyback your updated profile silently when fitting within ESO's 700-character mail limit. The Quest Master's editor shows a live non-blocking indicator (green: compatible, yellow: missing profile or different map phasing, red: missing DLC access) and non-blocking capture alerts, while the player's Journal runs a local pre-flight check on Pending/Active quests to warn about missing DLCs or map phasing mismatches (suggesting switching characters).

---

## Controls (`Settings -> Controls -> RPQuest - Custom Quests`)

| Action | Description |
| :--- | :--- |
| **Capture Target Under Reticle (NPC)** | Captures the living NPC currently under your reticle into the quest draft. |
| **Open / Close Custom Quests Tab** | Opens or closes the Quest Journal directly on the **RPQuests** tab. |
| **Open / Cycle Quest Parchments** | Opens or cycles through unlocked quest parchments in ESO's Lore Reader. |

---

## Requirements & Compatibility

- **Game Version:** The Elder Scrolls Online (`APIVersion: 101051`)
- **External Libraries:** None (`Zero-Dependency`)
- **SavedVariables:** `RPQuest_SavedVariables` (account-wide)
- **Supported Languages:** English (`en`), German (`de`), Spanish (`es`), French (`fr`), Japanese (`jp`), Russian (`ru`), Simplified Chinese (`zh`)

---

## Project Structure & Development

```text
RPQuest/
├── RPQuest.txt                  # Official ESO add-on manifest
├── RPQuest.lua                  # Entry point & EVENT_ADD_ON_LOADED lifecycle
├── Bindings.xml                 # Native keybind definitions
├── readme.txt                   # Plaintext package readme for ESOUI
├── LICENSE                      # GNU General Public License v3.0
├── lang/
│   ├── en.lua                   # English strings (Base / Fallback)
│   ├── de.lua                   # German strings
│   ├── es.lua                   # Spanish strings
│   ├── fr.lua                   # French strings
│   ├── jp.lua                   # Japanese strings
│   ├── ru.lua                   # Russian strings
│   └── zh.lua                   # Simplified Chinese strings
├── src/
│   ├── Constants.lua            # Constants, radii, and metadata
│   ├── Locale.lua               # Client language selector & i18n
│   ├── BinaryCodec.lua          # Base85, Base64Url, LZSS, and Varint binary primitives
│   ├── ShareCodec.lua           # RPQ3, RPQC1 & RPQW1 quest/result/world-profile serialization
│   ├── WorldProfile.lua         # Account DLC & character POI bitmask scanner/codec
│   ├── MailInbox.lua            # Inbox scanning, RPQP multipart reassembly & ingestion
│   ├── MailTransport.lua        # In-game quest & completion mail transport
│   ├── QuestDraftStore.lua      # Draft authoring state & objective normalization
│   ├── QuestMigration.lua       # Non-destructive SavedVars & quest schema migration
│   ├── QuestRecord.lua          # Identity normalization, formatting & quest record cloning
│   ├── QuestLifecycle.lua       # Lifecycle, resolution & objective completion rules
│   ├── QuestExchange.lua        # ShareCodec import/export, mail deliveries & world profiles
│   ├── QuestRuntime.lua         # Live combat/discovery/dialogue progress & spatial queries
│   ├── QuestRepository.lua      # Account-wide SavedVars, CRUD, settings & repository facade
│   ├── TutorialQuest.lua        # Built-in 3-pill progressive Daggerfall tutorial pack
│   ├── Announcements.lua        # CENTER_SCREEN_ANNOUNCE & sound alerts
│   ├── TargetCapture.lua        # Reticle NPC & discovery point capture
│   ├── CoopTracker.lua          # Co-op group proximity tether (60m + 15s grace) & group positions
│   ├── CombatTracker.lua        # Kill & stealth tracking (EVENT_COMBAT_EVENT)
│   ├── DiscoveryTracker.lua     # Hidden discovery proximity polling
│   ├── DialogueInjector.lua     # Native NPC dialogue injection
│   ├── WorldMapArea.lua         # Emerald search & zoom-out areas, soft-orange location & purple discovery circles on ZO_WorldMap
│   ├── CompassAreaGlow.lua      # Gold/amber compass border glow inside active target areas
│   ├── JournalWidgets.lua       # Reusable UI widget & formatting helpers for JournalTab
│   ├── JournalModeBar.lua       # Native Quest Journal mode bar & scene integration
│   ├── JournalAccordion.lua     # Left-column exclusive accordion controls, rows & animations
│   ├── JournalQuestList.lua     # Left-column quest list bucketing, native scroll & UI state
│   ├── JournalActions.lua       # Quest lifecycle actions, listener & editor/draft sync
│   ├── JournalDetailPane.lua    # Quest detail pane & action button builders/refresh
│   ├── JournalEditorSections.lua# Tabbed section & field builders for quest editor
│   ├── JournalEditorPane.lua    # 6-tab quest editor pane layout/refresh
│   ├── JournalMailSendPane.lua  # In-game mail send pane & transport event UI
│   └── JournalTab.lua           # Native Quest Journal tab facade & refresh coordinator
├── scripts/
│   ├── bump-version.sh          # Synchronized SemVer version bumper
│   ├── check.sh                 # Full verification entrypoint (tests, luacheck, ESOUI)
│   ├── check-esoui.sh           # ESOUI compliance & retired-term checker
│   ├── install-hooks.sh         # Local git post-merge hook installer
│   ├── hooks/                   # Git hook scripts (auto-bump & dev packaging)
│   └── package.sh               # Clean ZIP packager
├── docs/
│   ├── esoui-description.bbcode # ESOUI addon page BBCode description
│   ├── release-checklist.md     # Pre-release & promotion checklist
│   ├── roadmap-references.md    # Feature & UX reference notes
│   └── adr/                     # Architecture Decision Records (MADR)
└── tests/
    ├── run.lua                  # Hermetic unit test suite runner (LuaJIT)
    ├── mocks/                   # EsoUI mocks
    └── suites/                  # Modular unit test suites
```

### Running Tests
```bash
luajit tests/run.lua
./scripts/check-esoui.sh
```

---

## AI Disclosure & Credits

- **Author:** [JerbilX](https://github.com/JerbilX)
- **AI Assistance Disclosure:** AI coding assistants were used during development to assist with Lua code drafting, refactoring, localization, documentation, and unit test scaffolding. All feature design, architecture decisions, in-game testing, and final code reviews were directed and verified by the author.
- **Support:** [![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/Q7W02BAKN7)

---

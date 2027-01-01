## v1.2.13
- **UI Readability, Role Safety, Reset Timer, Dual Queue & Density Polish**:
  - Standardized clickable controls into 3 visual tiers (primary gold, secondary bronze, and quiet utility text links for Open Activity Finder, Refresh, and Cancel).
  - Renamed `Quests / SP` to `Dungeon SP` with an explanatory hover tooltip and styled the `Pledges | Public SP` toggle with clean underline indicators matching the top tab bar.
  - Added 5–6px of vertical breathing room between the giver tracker, action row, utility row, live queue bar, and active header (window height updated to `654px`).
  - Replaced the 9 stacked text `Port` buttons on Public SP rows with compact `30×23px` wayshrine icons matching the Vendors tab, widening dungeon name labels by `54px`.
  - Added pre/post `GetSelectedLFGRole()` verification and Group-tab role sync (`GetGroupMemberRoles("player")`) inside `QueueSpecificLocations` and `QueueRandomDailyDungeon`, showing the active role on the Pledges tab, in queue chat confirmations, and inside `/kos debug` so ESO role desyncs (e.g., Healer queuing as Tank) are caught immediately.
  - Fixed daily pledge reset countdown & `[Completed Today]` rollover to match post-Update 37 megaserver schedules via `GetWorldName()` (**PC NA: 10:00 UTC / 05:00 EST / 06:00 EDT**, **PC EU: 03:00 UTC / 04:00 CET / 05:00 CEST** instead of the retired 06:00 UTC offset), updated all reset labels/tooltips, and switched the reset label `OnUpdate` handler to `GetFrameTimeSeconds()` delta throttling (every 15s).
  - Added a **Both (N+V)** difficulty mode cycling `Normal → Veteran → Both (N+V)` that queues Normal (`LFG_ACTIVITY_DUNGEON`) and Veteran (`LFG_ACTIVITY_MASTER_DUNGEON`) specific entries simultaneously for **Queue Pledges** and **Dungeon SP** (whichever pops first fills the group). **Random Daily** continues to use Normal while on `Both`.
- **Version Metadata**: Updated manifest to `1.2.13` / `AddOnVersion 10213`.

# Changelog

## v1.2.12
- **Matched KoS Support Console Gold (`#E9B824`)**:
  - Updated `KOS_COLORS.gold` (`{ 0.914, 0.722, 0.141, 1.00 }`), the manifest title, and all inline gold hex tags from pale lemon `#F5DC6B` to warm amber gold `#E9B824` so borders, headers, active tabs, and highlights match **KoS Support Console** side-by-side in ESO (keeping KoS red `#A80303`, which already renders identically on both windows).
- **Version Metadata**: Updated manifest to `1.2.12` / `AddOnVersion 10212`.

## v1.2.11
- **Official Brand Palette Update (`#A80303` Red & `#F5DC6B` Gold)**:
  - Standardized `KOS_COLORS.crimson` (`#A80303`), `KOS_COLORS.gold` (`#F5DC6B`), the manifest title, the compact map bar shield icon, chat prefix, and all inline red/gold hex color tags across `KoSGamingHub.lua` and `KoSGamingHub.txt`.
- **Auto-Only Public SP Tracker & Native ESO Checkmark Icon**:
  - Removed clickable `[ ]` / `[x]` checkboxes and dead `TogglePublicDungeonDone` code so Public SP completion is strictly driven by ESO's character-specific Group Event achievements and live skill point gains inside the dungeon (zero accidental misclicks).
  - Replaced ASCII `[x]` / `[ ]` boxes with ESO's native Cadwell checkmark texture (`/esoui/art/cadwell/check.dds`, tinted muted sage `#5BB988`) for completed dungeons and a subtle hollow bronze marker for remaining dungeons; dimmed the **Port** button on completed rows.
  - Added a one-time `migratedV1211` migration to clear any old manual checkmarks so every character immediately reflects its real in-game state.
- **Full Audit & Version Metadata**: Verified all `|c` color strings are valid 6-digit hex codes, zero flagged Baertram API/global checks remain, and updated manifest to `1.2.11` / `AddOnVersion 10211`.

## v1.2.10
- **Public SP Quality-of-Life Trio (Zero Clutter)**:
  - **Remember Last Sub-View Per Character:** Saves whether each character last viewed **Pledges** or **Public SP** (`pledgesSubViewByChar`), reopening directly where you left off while defaulting new characters to **Pledges**.
  - **Account-Wide Alt SP Summary Tooltip:** Hovering the **`X/36 done · Y left`** counter shows a compact list of your characters sorted by most Skill Points remaining (completed characters turn sage green).
  - **One-Click `Port Next` Button:** Added a compact **Port Next** button to the **Public SP** header row that previews the next remaining dungeon on hover and ports to the first remaining dungeon with an unlocked wayshrine (or an online guildmate/friend fallback if none are unlocked).
  - Compacted header labels (`X/36 done · Y left`, `Show: Left`) so every control sits cleanly inside the `540px` card width.
- **Version Metadata**: Updated manifest to `1.2.10` / `AddOnVersion 10210`.

## v1.2.9
- **Public SP Auto-Tracking & Done vs. Remaining View**:
  - Added automatic per-character Public Dungeon Group Event scanning using ESO's achievement API filtered strictly to `ACHIEVEMENT_PERSISTENCE_CHARACTER` (so account-wide Update 33+ achievements never falsely mark alts done), zero guessed numeric IDs, and live refresh on `EVENT_ACHIEVEMENT_UPDATED` and manual **Refresh**.
  - Updated the **Public SP** header to display **`X / 36 done · Y remaining`** alongside a slim antique-gold progress bar (turns sage green at `36 / 36`).
  - Renamed the filter toggle from `Show: Undone` to `Show: Remaining` and sorted **remaining dungeons first** with completed entries dimmed at the bottom.
  - Added row hover tooltips showing whether each completion was auto-detected from a character achievement or checked off manually, and appended `pd=X/36(auto=N)` to `/kos debug`.
- **ESOUI / Baertram Static Review Cleanups**:
  - Removed all 6 flagged unnecessary `or` fallbacks on documented API calls (`GetTimeStamp`, `GetJournalQuestNumSteps`, `GetJournalQuestNumConditions`, `GetUnitName("player")`).
  - Removed all 3 flagged unnecessary existence checks on documented ESO globals (`DUNGEON_FINDER_KEYBOARD`, `ZO_WorldMap`) plus matching redundant guards on `GROUP_MENU_KEYBOARD`, `BATTLEGROUND_FINDER_KEYBOARD`, `ZO_WorldMapInfo`, `GetCurrentCharacterId`, `GetJournalQuestStepInfo`, `GetGroupUnitTagByIndex`, `FastTravelToNode`, and `RequestJumpToHouse` / `JumpToHouse` / `HOUSING_EDITOR_STATE`.
  - Kept `type(GetGuestCampaignId) == "function"` pending in-game confirmation on API `101051`/`101052` and kept `rawget(_G, "BMU")` for the optional BeamMeUp add-on.
- **Hex Color Tag Fix**:
  - Fixed the 5-digit hex color code `|cD98B8` on **The Impresario**, **Nenulaure**, and **Philius Dormier** vendor badges to valid 6-digit `|cDD98B8`.
- **Version Metadata**: Updated manifest to `1.2.9` / `AddOnVersion 10209`.

## v1.2.8
- **All-Tab Polish Pass (Pledges, Group Tools, Guild Halls, Zone Ports, Vendors)**:
  - Unified the visual language around matte charcoal, antique gold `#D8BC73`, warm parchment `#EAE4D8`, muted sage `#5BB988`, and crimson `#C94E42`; section headings now use antique gold, secondary actions use a quieter muted style, and unavailable buttons dim instead of looking clickable.
- **Pledges Tab**:
  - Added a 3-giver **Daily Undaunted Tracker** for Maj al-Ragath, Glirion the Redbeard, and Urgarlag Chief-bane with **Turn In Ready**, **Active**, **Claimed**, and **Grab Pledge** states plus detailed hover tooltips.
  - Added a live countdown to the **06:00 UTC** daily pledge reset (and an **All Claimed** stamp when all three givers are turned in).
  - Moved the **PVP Battlegrounds** controls into a compact collapsible strip (**Show/Hide**) showing the selected battleground and daily reward state; expanding reveals the selector and **Queue BG** row.
  - Reorganized the action buttons into two tidy rows, added an eligible count to **Queue Pledges** (disabled when nothing is queueable), highlighted **Port to Enclave** when no pledges are active, fixed daily reward tag colors, and refreshed the empty-state copy.
  - Kept the 58/58 verified dungeon Skill Point quest titles, the 1-line **Quests / SP** queued-dungeon printout, `[Turn In Ready]` / `[Completed Today]` tracking, and the 06:00 UTC reset logic unchanged.
- **Zone Ports Tab**:
  - Fixed the green clash: zone names now render in antique gold, player names in parchment, and row tags use distinct coral (`[Inst]`), amber (`[Lead]`), soft blue (`[Quest]`), gold favorites, and muted source labels on a warm hover highlight.
  - Expanded the list to 15 rows per page, moved pagination and the match/guild/updated summary into a compact footer, simplified **Re-Port Last** with a truncated label and full-zone tooltip, and quieted the Refresh button.
- **Guild Halls Tab**:
  - Rebuilt the five house entries as custom rows with themed badges, house name, owner/description line, **Port >** hover cue, row highlight, and full hover tooltip.
- **Group Tools Tab**:
  - Tightened the command and roster cards, synced role pills and role badges to the theme palette, moved roster pagination into the roster header, consolidated the ungrouped message, dimmed unavailable actions and page controls, and stopped dimming your own roster row.
- **Vendors Tab**:
  - Added whole-row hover highlight and tooltip, themed all vendor badges/statuses/summary, removed duplicate parenthetical naming on the Golden vendor title, made the Cyrodiil **Home Campaign** state explicit and dynamic, and quieted the Refresh button.
- **Version Metadata**: Updated manifest to `1.2.8` / `AddOnVersion 10208`.

## v1.2.7
- Updated **Feast of Shadows** skill-point quest titles in `DUNGEON_SP_QUEST_BY_TITLE` to exact live-confirmed in-game titles:
  - **Black Gem Foundry:** `"Deadly Armaments"` (replacing `"Shut Down the Foundry"`).
  - **Naj-Caldeesh:** `"Unearthed and Unexplored"` (replacing `"Stop the Corruption of the Keystone"`).
- **Quests / SP** now has all **58 / 58** verified ESO 4-player group dungeon skill-point quest titles, while keeping the `v1.2.6` 1-line queued dungeon chat printout.

## v1.2.6
- Added a 1-line chat printout when **Quests / SP** queues dungeons listing the exact queued dungeon name(s) (up to 8 shown, with a `(+N more)` suffix if more), so any slipped dungeon is immediately visible without guessing.
- Audited the 4 newest DLC dungeon quest titles in `DUNGEON_SP_QUEST_BY_TITLE` (**Exiled Redoubt** and **Lep Seclusa** verified; **Black Gem Foundry** and **Naj-Caldeesh** flagged as pending in-game confirmation because Fextralife titles appear paraphrased and no alternative official titles are published yet).

## v1.2.5
- Added the 58th and final verified ESO 4-player group dungeon skill-point quest title: `"The Stonelore Defense"` for **Earthen Root Enclave** (Lost Depths DLC).
- **Quests / SP** lookup table (`DUNGEON_SP_QUEST_BY_TITLE`) now covers **58 / 58** dungeons (24 base-game + 34 DLC through Feast of Shadows).

## v1.2.4
- Expanded **Quests / SP** completed-dungeon detection (`DUNGEON_SP_QUEST_BY_TITLE`) from 36 to **57 verified ESO 4-player group dungeon skill-point quest titles** (all 24 base-game dungeons plus 33 DLC dungeons through Feast of Shadows).
- Newly added DLC dungeon coverage: Scalebreaker, Harrowstorm, Stonethorn, Flames of Ambition, Waking Flame, Ascending Tide, Graven Deep (Lost Depths), Scribes of Fate, Scions of Ithelia, Fallen Banners, and Feast of Shadows.
- Normalized internal whitespace during completed quest title matching while preserving case-insensitive trimming and overland zone fallbacks.
- `Earthen Root Enclave` (Lost Depths) and numeric `zoneId -> questId` mappings were left blank rather than guessed so zero unverified IDs ship.

## v1.2.3
- **Fixed Quests / SP Re-Queueing Completed Dungeon Quests**:
  - Updated `BuildCompletedDungeonSet` to check direct `DUNGEON_SP_QUEST_BY_ZONE_ID` lookup via `GetCompletedQuestInfo(questId)` first, plus exact quest-title matching (`DUNGEON_SP_QUEST_BY_TITLE`, covering all 24 base game dungeons and verified DLC dungeons) directly against `GetCompletedQuestInfo(questId)`.
  - Bypasses ESO's overland entrance zone mismatch (where `GetCompletedQuestLocationInfo` often returns overland zones like Glenumbra instead of the instanced dungeon zone ID from `GetActivityZoneId`).
  - Kept safe `GetZoneId(qZoneIndex)`, `qZoneName`, and `qObjectiveName` fallbacks intact so remaining DLC dungeon quests continue to match cleanly.
  - Preserved all `v1.2.1` / `v1.2.2` pledge turn-in detection, `Completed Today` tracking, and no-requeue protections.

## v1.2.2
- **Fixed False `[Turn In Ready]` Detection on Active Pledges & Dungeon Quests**:
  - Removed bare quest-giver/location words (`maj al-ragath`, `glirion`, `urgarlag`, `enclave`) that matched fresh pledge narrative text, and scoped non-pledge dungeon quests to explicit turn-in phrases (`return to`, `report to`, `turn in`) so mid-dungeon NPC objectives are never skipped by **Quests / SP**.
  - Inspected only the active (latest revealed) quest step instead of earlier completed steps.
- **Fixed Map Bar `KoS` Brand Button Standalone Mode**:
  - Clicking the `KoS` shield/brand on the compact World Map bar now expands/collapses using map mode (matching the tab and chevron buttons), keeping map positioning and `Esc`-to-collapse working consistently.
- **Bug Fixes & Reliability**:
  - `ToggleFavoriteTarget` now removes unpinned players immediately from the **Favorites** view and refreshes the match count label.
  - Added nil-guard around `GetGuestCampaignId()` in `QueueCyrodiilCampaign()` for ESO API `101051`/`101052`.
  - Refreshed wayshrine cache once on miss in `PortToPlayer()` and `PortToUndauntedEnclave()`.
  - Keyed `KickMember()` two-click confirmation by player name instead of mutable `unitTag`.
  - Preserved existing Activity Finder UI checkbox selections when `StartActivityFinderSearch()` fails.
  - Eliminated redundant `UpdateLocationData()` calls when the Battlegrounds dropdown is already closed or toggling.
  - Fixed `PositionMapBar()` fallback when `ZO_WorldMap` fills the screen so it no longer computes a negative off-screen offset.
  - Stopped closing an already-open standalone hub window when opening and closing the World Map in `compact_bar` mode.
- **UI & Command Polish**:
  - Compact 4–6 pledge rows now render cleanly on one inline row inside the `154px` list container (no overlap or overflow), with full wrapped details in hover tooltips.
  - Delayed `"Porting: ..."` / `"Queued: ..."` click feedback until a port/queue actually triggers.
  - `/kosresetpos` now also resets `mapBarWidth` to `400`; `/kossize` prints a usage hint for invalid arguments; `/koshelp` and `README.md` now document `/kos debug` and coexistence with `KoS Support Console` (`/kost`).

## v1.2.1
- **Fixed Pledge Turn-In Detection & Re-Queue Prevention**:
  - Updated the Pledges tab to display `[Turn In Ready]` whenever a pledge's final dungeon boss is done and the quest step or condition indicates returning to the Undaunted Enclave (even when ESO's raw `completed` flag is still `false`).
  - Expanded turn-in detection to check `GetJournalQuestStepInfo` text/override text, `GetJournalQuestConditionInfo`'s `isComplete` return value (fixing the previous 6th-return-value unpack bug), and turn-in phrases (`return to`, `speak to`, `speak with`, `talk to`, `talk with`, `enclave`, `maj al-ragath`, `glirion`, `urgarlag`), plus all visible non-fail conditions being complete.
  - **Queue Pledges** now strictly excludes any pledge that is turn-in-ready or already turned in today so you are never queued back into a finished pledge dungeon.
- **Per-Character Daily Completed Pledge Tracking**:
  - Added per-character, per-day turned-in pledge stamps (`completedPledgesByChar`) recorded on `EVENT_QUEST_REMOVED` even when the hub window is closed.
  - Turned-in pledges now show `[Completed Today]` on the Pledges tab instead of vanishing, and clear automatically at the daily Undaunted pledge reset (`06:00 UTC` / `01:00 EST` / `02:00 EDT`) without relying on Lua's sandboxed `os` library.

## v1.2.0
- **Closed-by-Default Compact Map Bar (`KoSGamingHubMapBar`)**:
  - Opening the World Map (`M`) now shows a slim matte-charcoal bar (`38px` tall) with a crisp `2px` antique-gold border and `2px` crimson top accent line (matching **KoS Support Console**), cleanly spaced `24px` below BeamMeUp so it clears BeamMeUp's dark background: crimson shield icon + bold warm-white **KoS**, evenly spaced **Halls · Ports · Vendors · Group · Pledges** tabs, and a right-side expand/collapse chevron arrow.
  - The bar is also draggable directly on screen (saves its own position; `/kosresetpos` resets both the bar and main hub window to defaults).
  - Clicking any tab expands the full hub; re-clicking the active tab, clicking the chevron/`X`, or pressing `Esc` collapses it cleanly back to the slim bar (clearing any active highlight and flipping the chevron down) without closing the map.
  - Automatically falls back beside the left edge of `ZO_WorldMap` when BeamMeUp is hidden or not installed, with `rawget`/type-guarded checks against BeamMeUp's runtime window (`BMU.win.Main_Control`).
- **4-Mode `/kosmap` Setting**:
  - `/kosmap` now cycles through **Compact Bar** (default), **Right Sidebar**, **Auto-Open Full**, and **Off**.
  - Direct shortcuts supported: `/kosmap bar`, `/kosmap right`, `/kosmap full`, and `/kosmap off`.
- **Refined ESO Color Palette & Flattened Tabs**:
  - Replaced clashing bright neon accents with deep charcoal `#111113`, muted bronze borders `#6F6347`, antique gold `#D8BC73`, warm parchment `#EAE4D8`, muted sage `#5BB988` strictly for semantic status labels (`Unclaimed` / `[Turn In Ready]`), and warm bronze `#3B3221` dropdown selection.
  - Removed raised box borders from inactive tabs so only the active tab carries the antique-gold underline and subtle warm wash.
- **Battlegrounds Dropdown Fixes**:
  - Matched the dropdown directly to ESO's live Battlegrounds tab by filtering out inactive locked `PVP Spotlight` rotating queues, sorting into ESO's exact order (`4 vs 4 Competitive - Solo`, `4 vs 4 Competitive - Group`, `Big Team Battles - Solo`, `Big Team Battles - Group`), using ESO's exact full queue names, and raising the option pool to 10 so live events never hide standard queues.
  - Widened the floating dropdown menu to match the full `343px` selector button width with a solid 100% opaque backdrop so text never bleeds through.
  - Genuinely disabled any remaining `(Locked)` entries so they cannot be hovered or clicked, and ensured the menu auto-closes on tab switch, panel hide, or map hide.
- **Active Pledge Quests Text Wrapping Fix**:
  - Active pledge descriptions now adaptively wrap across 2 clean lines (`48px` rows when showing up to 3 pledges; compact `25px` rows when showing more) with ellipsis clipping and full hover tooltips.
- **Window Position & Drag Fix (Standalone + Map Mode)**:
  - The hub window now always anchors directly to `GuiRoot` instead of `ZO_WorldMap` or `ZO_WorldMapInfo`, fixing the snap-to-another-spot bug when dragging on the World Map or after closing it.
  - Standalone mode (opening from the **KoS** chat button, `/kos`, or keybind) and map mode (pressing `M` or clicking the compact bar) now save their own separate dragged positions reliably.
- **One-Time v1.2.0 Upgrade Migration (`migratedV120`)**:
  - Switches existing players smoothly to `compact_bar` (preserving `off` if `autoOpenWithMap` was disabled) and resets default hub scale to `100%` once while preserving all pins, favorites, public dungeon progress, button offsets, and selected BG mode.

## v1.1.9
- **Restored Missing Header Logo (`Textures/kos_logo.dds`)**: Packaged our verified `256×256` **DXT5** `KoSGamingHub/Textures/kos_logo.dds` back into the release ZIP (7 files total) so fresh Minion installs render the KoS header logo cleanly.
- **Pledges Tab Visual & Alignment Polish** (zero behavioral changes):
  - **Enclave Bottom Box Cleanup**: Removed the repeated location line from each of the 3 quest givers and placed `Mournhold / Wayrest / Elden Root` once cleanly in the section subtitle so each giver is a crisp single line at `100%`, `115%`, and `130%` scale.
  - **Evened-Out 3-Row Control Block**: Aligned all 3 button rows (`Open Activity Finder | Refresh | Port to Enclave`, `Normal | Queue Pledges | Random | Quests / SP`, and `PvP: <dropdown> | Queue BG`) to exact `540px` left/right edges.
  - **Clean Dropdown Arrow & Daily Bonus Styling**: Replaced plain ASCII `[v]`/`[^]` text with built-in ESO texture arrows (`scrollbox_downarrow_up.dds` / `scrollbox_uparrow_up.dds`) and replaced raw `*` prefixes on `Random` and `Queue BG` with clean emerald-green (unclaimed) vs. muted (claimed) text styling.
  - **Centered Empty Pledges State**: Centered the 0-active-pledges message vertically with a concise tip pointing players to the **Public SP** tracker above.

## v1.1.8
- **Fixed Battlegrounds Dropdown Not Opening / Rendering Behind Window**:
  - Replaced ESO's `ZO_ComboBox` popup (which can render beneath `DL_OVERLAY` / `DT_HIGH` windows or break with Update 40+ scrollable combo box changes) with a dedicated KoS crimson/gold dropdown menu parented directly to the hub window.
  - Draws cleanly on top of every card and button at any hub scale (`100%`, `115%`, `130%`), shows all 4 live Battleground queues with active `>` and `(Locked)` tags, and auto-closes when picking a mode, clicking outside, queuing, switching tabs, or hiding the window.

## v1.1.7
- **Upgraded Battlegrounds Selector to Native ESO Dropdown (`ZO_ComboBox`)**:
  - Replaced the `PvP:` cycle button with a native `ZO_ComboBox` dropdown so all 4 live Battleground queues (**4v4 Comp - Solo**, **4v4 Comp - Group**, **Big Team - Solo**, **Big Team - Group**) are visible and selectable in one click.
  - Clearly tags any locked mode as `(Locked)`, remembers your chosen mode in SavedVariables, and immediately updates the **Queue BG** daily bonus `*` marker.

## v1.1.6
- **Fixed `Queue BG` Selecting Internal Battleground Maps (e.g., `DM Istirus 50`)**:
  - `GetBattlegroundLocations()` now filters strictly to `ZO_ACTIVITY_FINDER_LOCATION_ENTRY_TYPE.SET` (matching ESO's Battleground Finder `SetVisibleEntryTypes`), so only the 4 real queue sets appear (`4 vs 4 Competitive - Solo`, `4 vs 4 Competitive - Group`, `Big Team Battles - Solo`, `Big Team Battles - Group`).
  - Individual non-queueable map entries (`SPECIFIC`) can no longer appear or cause *"You must select at least one activity to queue for."*
- **Fixed Enclave Quest Giver Line Overlap at `Size: 130%`**:
  - Split each Undaunted Enclave quest giver row into two separate single-line labels (name/focus + location) so lines never collapse or clip at larger hub scales.

## v1.1.5
- **Fixed `Queue BG` ("You must select at least one activity to queue for.")**:
  - Updated `QueueSelectedBattleground()` to submit Battleground entries explicitly via `AddActivityFinderSetSearchEntry(id)` (for `SET` entries) or `AddActivityFinderSpecificSearchEntry(id)` (for `SPECIFIC` entries) instead of relying on `bgLoc:AddActivitySearchEntry()`.
  - Scoped `GetBattlegroundLocations()` deduplication by `entryType:id` so set and specific entries can never collide.
  - Added `bg=[...]` details to `/kos debug` and included `id`, `type`, `act`, and `sel` in Battleground failure chat output.

## v1.1.4
- **Added Compact Battlegrounds PvP Queue Row** (same clean 5-tab window):
  - Pulls all live Battleground queues dynamically from ESO's Activity Finder (`4 vs 4 Competitive - Solo`, `4 vs 4 Competitive - Group`, `Big Team Battles - Solo`, `Big Team Battles - Group`) based on your level bracket.
  - Cycle button remembers your chosen mode in SavedVariables; **Queue BG** shows `*` when the daily bonus is unclaimed and reports exact lock reasons if solo/group or level doesn't match.
- **Smarter `Queue Status` & `Open Activity Finder`**:
  - `Queue Status` now shows *what* you're queued for (e.g., `Queue: Searching... — Quests / SP (18 Normal)`, `Random Normal`, or `4v4 Comp - Group`), including fallback detection if you reload while queued.
  - `Open Activity Finder` now opens **Battlegrounds Finder** when queued for Battlegrounds, or **Dungeon Finder** (selecting **Specific** via `filterComboBox:SetSelectedItemByEval`) when queued for specific dungeons.
- **Added Clean `Public SP` Tracker (Inside the Pledges Tab — Zero Extra Tabs)**:
  - Compact `Pledges | Public SP` toggle switches cleanly between Active Pledges and all **36 verified Public Dungeons** (16 Base Game + 20 Chapter/DLC), expanding smoothly inside the same `564×505` window with `Show: All / Undone` filter and 9-row pagination.
  - Tracks Group Event Skill Points **per character** (`GetCurrentCharacterId()`): click `[ ]` / `[x]` to check off previously finished dungeons, and automatically marks future ones done on `EVENT_SKILL_POINTS_CHANGED` (ignoring skyshard wraps).
  - One-click **Port** button on every row recalls to the closest unlocked wayshrine in that dungeon's zone or falls back to an online guildmate/friend in that zone.

## v1.1.3
- **Upgraded `Quests / SP` to Queue All Undone Dungeon Skill Point Quests**:
  - Scans **all unlocked `SPECIFIC` dungeons** in ESO's Dungeon Finder instead of only quests already in your journal.
  - Uses per-character completed quest APIs (`GetNextCompletedQuestId`, `GetCompletedQuestInfo`, `GetCompletedQuestLocationInfo`, `GetZoneId` / `GetActivityZoneId`) so account-wide achievements (Update 33+) never falsely hide an unfinished character's Skill Point quest.
  - Matches strictly by dungeon `zoneId`, exact normalized `zoneName`, and exact normalized `objectiveName` (so overland quests and Undaunted pledges never mark a dungeon's Skill Point quest done).
  - Automatically skips dungeons whose quest is already completed on this character or sitting at a `"Return to..."` turn-in step in the journal, clears any stale Random Daily selection, checks every remaining unlocked dungeon, and queues them automatically.
  - Compacts chat output when more than 6 dungeons are queued (`"%d dungeon(s): ... (+%d more)"`) and reports locked undone dungeons clearly if none are unlocked.
  - Expanded `/kos debug` with `selected` entry count and `sp=` scan summary (`scanned`, `done`, `turnIn`, `todo`, `lockedTodo`, `sample`).

## v1.1.2
- **Fixed `Quests / SP` & `Queue Pledges` Selecting/Queuing Random Daily**:
  - `QueueSpecificLocations` now calls `ZO_ACTIVITY_FINDER_ROOT_MANAGER:ClearSelections()`, marks each matched unlocked `SPECIFIC` dungeon via `SetLocationSelected(location, true)`, clears the search buffer (`ClearActivityFinderSearch()`), and submits only specific dungeon IDs directly via `AddActivityFinderSpecificSearchEntry(location:GetId())`. This clears any stale Random Normal/Veteran selection in ESO's Dungeon Finder UI and prevents a `SET` / Random entry from ever being queued.
  - `QueueRandomDailyDungeon` now syncs `ClearSelections()` + `SetLocationSelected(randomLoc, true)` before queuing so switching between Random Daily and Specific queues stays consistent.
  - Rewrote dungeon matching to check exact `GetZoneNameById(GetActivityZoneId(id))` and `location:GetRawName()` first, anchored Roman numeral suffix matching (`%s+i$` / `%s+ii$`) so words like `"Imperial"` or `"Icereach"` never trigger false suffix mismatches, stopped overland zone names like `"Imperial City"` from matching `"Imperial City Prison"`, and deduplicated `Quests / SP` matches in a single pass.
  - Hardened hitboxes/draw order (`DL_CONTROLS`, draw level `5`, zero hit insets) on all four queue bar buttons (`Normal/Vet`, `Queue Pledges`, `Random`, `Quests / SP`).
  - Expanded `/kos debug` to also show currently `selected` Dungeon Finder entries and matched journal quests (`zone -> dungeon`, turn-in, and lock status).

## v1.1.1
- **Fixed `Random Daily` & `Quests / SP` Queueing**:
  - Replaced deprecated compatibility alias `AddActivityFinderRandomSearchEntry(activityType)` with ZOS's live `ZO_ACTIVITY_FINDER_ROOT_MANAGER` `SET` location lookup + `location:AddActivitySearchEntry()` (same path ESO's built-in Dungeon Finder uses).
  - Updated `QueueSpecificLocations` (`Queue Pledges` and `Quests / SP`) to call `location:AddActivitySearchEntry()` directly, matching both `questZone` and `questName` across all non-pledge journal quests (no longer filtering out dungeon quests with alternate `instanceType`/`questType` flags).
  - Added clear plain-English lock/error reasons (`location:GetLockReasonText()` and `SI_ACTIVITYQUEUERESULT`) so none of the three queue buttons can ever fail silently, plus `/kos debug` for quick live queue diagnostics.

## v1.1.0
- **Auto-Close on Successful Teleport**: Hub now closes silently once a player, friend, guild, house, vendor, wayshrine, or group teleport actually initiates; stays open on failed lookups, locked shrines with no fallback, or Cyrodiil/Imperial City campaign queues.
- **Zero-Bloat Pledges Tab Queue Bar** (no new tabs, same window dimensions):
  - **Normal / Vet Toggle + 1-Click `Queue Pledges`**: Matches active Undaunted pledges to unlocked specific dungeon LFG activity IDs (`ClearActivityFinderSearch`, `AddActivityFinderSpecificSearchEntry`, `StartActivityFinderSearch`), automatically skipping completed / `"Return to..."` turn-in pledges.
  - **1-Click `Random Daily`**: Queues Random Normal or Veteran dungeon and displays whether today's bonus XP / Transmute reward is still unclaimed (`IsActivityEligibleForDailyReward`).
  - **1-Click `Quests / SP` (Manual Only)**: Scans active incomplete dungeon quests (skipping turn-in steps) and queues matching dungeons for the selected difficulty.
  - **Conditional Live Queue Status + `Cancel`**: Hidden when idle; appears instantly via `EVENT_ACTIVITY_FINDER_STATUS_UPDATE` while queued with live status text and a 1-click `CancelGroupSearches()` button.

## v1.0.11
- **Clean `Esc`-to-Close Support**:
  - Added a `ZO_PreHook` on `ZO_SceneManager_ToggleGameMenuBinding` so pressing `Esc` closes KoS Gaming Hub cleanly when opened standalone (keybind or slash command) without opening ESO's main menu behind it.
  - When opened with or docked to the World Map / BeamMeUp (`openedWithMap`, `isDockedUnderBMU`, or `worldMap`/`gamepad_worldMap` active), `Esc` passes through untouched so the map and hub close together normally.
  - Preserved all confirmed-working `v1.0.10` features: instant zero-rescan per-player Pin/Unpin with clean hitboxes, two-way LFG role sync, Fargrave/vendor fixes, Disband/Kick 2-click confirm, map auto-open, and BeamMeUp docking.

## v1.0.10
- **Zero-Delay Zone Ports Pin / Unpin**:
  - `ToggleFavoriteTarget` now completely bypasses `RefreshZonePorts` and `GetOnlineTeleportTargets`—eliminating any intermittent delay when the 2.5-second cache expired or filter/mode state drifted.
  - Added a pure `KoS:RenderZonePortRows(targets)` helper that updates the 15 pooled row controls in place with dirty-checking (skipping redundant `SetText`/`SetHidden` calls) and makes zero ESO scan/API calls (`GetGuildMemberInfo`, `GetFriendInfo`, `GetFastTravelNodeInfo`, `GetCurrentZoneInfo`, `GetNumGuilds`, or `CreateControl`).
  - Hardened `Pin`/`Unpin` button hitbox & Z-order (`SetDrawLayer(DL_CONTROLS)`, `SetDrawLevel(5)`, `SetMouseEnabled(true)`, `SetHitInsets(0, 0, 0, 0)`), trimmed the row teleport button width (`470px`) and `nameLabel` (`234px`) so nothing overlaps `favBtn`, synced `favBtn.targetData` on every render for click-time lookup, and normalized player keys with/without leading `@`.
  - Kept all `v1.0.9` strict per-player pinning, `v1.0.8` two-way LFG role sync, and `v1.0.7` Fargrave/vendor fixes intact.

## v1.0.9
- **Fixed Zone Ports Pin / Unpin Bug**:
  - Pinning a player now strictly tracks **only that individual player** (normalized lowercase `@displayName` key) instead of marking everyone sharing that zone as pinned.
  - Eliminated Pin/Unpin lag by updating the cached row's `isFavorite` state in-place, re-sorting `self.cache.targets`, refreshing `targetsTime`, and calling `RefreshZonePorts(false)`—no full rescan of guilds, friends, or fast-travel nodes on every click.
  - Added a one-time SavedVariables migration (`favoritesMigratedV109`) that clears legacy `v1.0.5` zone-wide pins (`favoriteZones`) and normalizes existing `favoritePlayers` keys to lowercase so old rows never stay stuck pinned.
- **Confirmed Working & Retained from v1.0.8**: Two-way LFG role sync, Fargrave & vendor wayshrine fixes, DXT5 `Textures/kos_logo.dds`, `Bindings.xml`, per-server `GetWorldName()` SavedVariables, MIT `LICENSE`, and AI disclosure in `README.md`.

## v1.0.8
- **Fixed Two-Way LFG Role Switching & Solo Sync** (verified via UESP API v101050 `ingame/lfg/preferredroles.lua`):
  - `KoS:SetMyRole()` now checks `CanUpdateSelectedLFGRole()`, calls `UpdateSelectedLFGRole(role)`, immediately refreshes ESO's Group window via `PREFERRED_ROLES:RefreshRoles()` and `ZO_ACTIVITY_FINDER_ROOT_MANAGER:UpdateLocationData()`, and re-reads `GetSelectedLFGRole()` to confirm the role actually changed.
  - Added native `ZO_PostHook` callbacks on `UpdateSelectedLFGRole` and `PREFERRED_ROLES:RefreshRoles` so changing roles in ESO's Group (`P`) window while **solo** immediately updates KoS Gaming Hub's active role button highlight (fixes the stale `DPS` highlight shown in the live screenshot).
  - Set explicit draw level (`SetDrawLevel(0)`) on role button backdrops for consistent highlight rendering.

## v1.0.7
- **Fixed Fargrave (Aderene) & Locked Vendor Wayshrine Recall**:
  - Fixed `ResolveVendorWayshrine()` returning **undiscovered** (`known == false`) standard wayshrine nodes in Pass 2, which caused `FastTravelToNode()` to fail silently instead of falling back to an online player in the zone. Pass 2 is now restricted strictly to vendors marked `allowUnknownNode = true` (Infinite Archive).
  - Added the missing **`Fargrave Outskirts Wayshrine`** to Aderene's hint list alongside `Fargrave Wayshrine`, `Fargrave City Wayshrine`, `The Shambles Wayshrine`, `Wretched Spire Wayshrine`, and `Deadlands Wayshrine`.
  - Updated Aderene's primary zone to **`Fargrave`** with `fallbackZoneNames = { "Fargrave", "The Shambles", "The Deadlands", "Deadlands" }` so locked-wayshrine fallbacks match online guildmates/friends standing anywhere in Fargrave, The Shambles, or The Deadlands.
  - Added `fallbackZoneNames` for Zanil Theran (`Coldharbour`, `Hollow City`, `Craglorn`) and refreshed the fast-travel node cache once on a Pass 1 miss when clicking a vendor port button (so newly discovered wayshrines work immediately without `/reloadui`).

## v1.0.6
- **LFG Role Enum Fixes (verified via UESP API v101050)**:
  - Fixed `GetSelectedLFGRole()` unpacking to compare the returned single role enum (`LFG_ROLE_TANK`, `LFG_ROLE_HEAL`, `LFG_ROLE_DPS`, `LFG_ROLE_INVALID`) instead of three booleans.
  - Updated role setter from `UpdatePlayerRole` to `UpdateSelectedLFGRole`.
- **Quest Zone Lookup Fix**: Replaced the invalid 12th return value from `GetJournalQuestInfo(q)` with `GetJournalQuestLocationInfo(q)` so direct quest-zone matching works properly.
- **No Random Wayshrine Fallback**: `FindClosestWayshrineForZoneOrInstance` now returns `nil` when no matching instance/zone wayshrine is unlocked instead of porting to a random unlocked wayshrine.
- **Activity Finder Scene Fix**: Updated `OpenActivityFinderPledges()` to call `SCENE_MANAGER:Show("groupMenuKeyboard")` (verified keyboard scene). Confirmed `IsImperialCityCampaign(campaignId)` is a real documented global in API v101050.
- **Safety & UX Improvements**:
  - Added a 5-second two-click confirmation gate before `GroupDisband()` and `GroupKick()` (zero `_G` leaks).
  - Decoupled `favoritePlayers` from `favoriteZones` so pinning a player no longer pins their entire zone.
  - Eliminated double refresh on world-map open (fires on `SCENE_FRAGMENT_SHOWING` only).
  - Preserved standalone window position when docked under BeamMeUp (`isDockedUnderBMU` guard in `OnMoveStop`) and applied `win:GetScale()` to BeamMeUp screen clamping.
  - Removed synchronous `QueryCampaignSelectionData()` calls immediately before `QueueForCampaign()` (now refreshed asynchronously on load and manual vendor refresh).
  - Removed dead `SyncMapAutoOpenButton()` helper, fixed double chat message on locked-vendor player fallback, removed redundant `RefreshZonePorts(true)` after `searchBox:SetText(...)`, tightened `IsPledgeQuestName` matching, and removed remaining redundant existence checks on documented ESO globals.

## v1.0.5
- **Merged v1.0.3 Vendor Port Fixes**:
  - **Zanil Theran (Luxury Furnisher)**: Added `Belkarth Wayshrine` fallback when `The Hollow City Wayshrine` is not unlocked, and updated short label/sub-location.
  - **Aderene (Fargrave Dregs Dealer)**: Added exact in-game wayshrine names (`Fargrave City Wayshrine`, `The Shambles Wayshrine`, `Wretched Spire Wayshrine`, `Deadlands Wayshrine`) alongside `Fargrave Wayshrine`, and updated sub-location to `Fargrave City — Plaza of Portals (Dregs & Curios)`.
  - **Vendor Port Feedback**: Added a clear chat message when no unlocked wayshrine is found before falling back to an online player port.
- **Fixed Keybind Mismatch from v1.0.3**: Kept `KoSGamingHub.ToggleHubFromKeybind()` consistent across both `KoSGamingHub.lua` and `Bindings.xml`.
- **Retained All v1.0.4 / ESOUI Fixes**: DXT5 compressed `Textures/kos_logo.dds`, per-server `GetWorldName()` SavedVariables, real antiquity lead & campaign ruleset APIs, and zero unnecessary `pcall` / existence-check / fallback boilerplate.

## v1.0.4
- **Fixed 4 Unverified ESO API Globals** (ESOUI / Baertram review):
  - Replaced non-existent `GetNumAntiquityLeads` / `GetAntiquityLeadInfo` with real documented ESO APIs: `GetNextAntiquityId`, `DoesAntiquityHaveLead`, `GetAntiquityName`, `GetAntiquityZoneId`, and `GetZoneNameById`.
  - Removed non-existent `CAMPAIGN_RULESET_TYPE_CP` / `CAMPAIGN_RULESET_TYPE_NO_CP` constants in Imperial City and Cyrodiil campaign queuing; now checks actual `GetCampaignRulesetName(GetCampaignRulesetId(campaignId))` and campaign name strings instead.
- **Version Bump**: Bumped to `1.0.4` (`AddOnVersion: 10004`) to cleanly supersede `v1.0.3` on ESOUI/Minion, retaining all v1.0.2 compliance fixes below.

## v1.0.2
- **Single Global Namespace (`_G` cleanup)**: Moved `KoS_ToggleHubFromKeybind` onto the single addon global table as `KoSGamingHub.ToggleHubFromKeybind` and updated `Bindings.xml` to match. No other globals leak into `_G`.
- **Per-Server SavedVariables**: Updated `ZO_SavedVars:NewAccountWide` to pass `GetWorldName()` as the profile parameter so NA and EU megaserver settings no longer overwrite each other.
- **DXT5 (BC3) Texture Compression**: Compressed `Textures/kos_logo.dds` (`256×256` RGBA) to standard `DXT5` FourCC (`0x35545844`) with preserved 8-bit alpha channel, reducing texture size from 262 KB to 64 KB.
- **API Cleanup**: Removed unnecessary `pcall` wrappers, redundant API existence checks (`ZO_CreateStringId`, `SCENE_MANAGER`, `SYSTEMS`, `ZO_ActivityFinderTemplate_Keyboard`), and superfluous `or 0` / `or ""` / `or nil` fallbacks on documented ESO API calls.
- **Documentation**: Updated `README.md` with a concise AI-assisted development disclosure note.

## v1.0.1
- **Manifest & Packaging**: Added `AddOnVersion: 10001`, `OptionalDependsOn: BeamMeUp`, and `Bindings.xml` to `KoSGamingHub.txt`. Fixed standard ESO install path in `README.md` and removed the stray root PNG from the release archive.
- **Keybind**: Added `Bindings.xml` and registered `SI_BINDING_NAME_KOS_TOGGLE_HUB` via `ZO_CreateStringId` so **Toggle KoS Gaming Hub** now appears under **Controls > KoS Gaming Hub**.
- **Logo Texture**: Removed the white background and outer red border from the guild crest, converted it to a transparent centered 256×256 RGBA `.dds` texture at `KoSGamingHub/Textures/kos_logo.dds`, and removed dead `.png` texture paths from Lua.
- **Chat Button Persistence**: Stopped `EVENT_PLAYER_ACTIVATED` from resetting `chatBtnOffsetX`/`chatBtnOffsetY` on login, reload, or zone changes (reset remains in `/kosresetbtn`).
- **Map Auto-Open Gating**: Added `SetConditional` on the world-map `ZO_SimpleSceneFragment` so disabling `autoOpenWithMap` genuinely prevents opening with the map, and added `/kosmap` to toggle it.
- **Teleport Routing Fixes**:
  - Friends in **Zone Ports** now use `JumpToFriend` instead of `JumpToGuildMember`.
  - Standardized `JumpToGroupMember` calls in `RegroupAtLeader` and `PortToGroupMember` to pass resolved `@displayName` (falling back to character name) instead of raw unit tags (`group1`, etc.).
- **Vendor Performance**: Cached fast-travel node lookups per session and reused a single `GetOnlineTeleportTargets` scan across the 12-vendor refresh loop instead of rescanning per vendor.
- **Pledges Live Updates**: Added `EVENT_QUEST_REMOVED`, `EVENT_QUEST_COMPLETE`, and `EVENT_QUEST_CONDITION_COUNTER_CHANGED` handlers, and broke out of the outer skill-type loop once the Undaunted skill line is found.
- **Group Roster Pagination**: Added `< Prev` / `Page X/Y` / `Next >` pagination to the Group Tools roster so 13–24 player raids are no longer truncated.
- **Search Debounce**: Skipped redundant `RefreshZonePorts` rebuilds when the search filter string hasn't changed.

## v1.0.0
- Initial release of KoS Gaming Hub with Guild Halls, Zone Ports, Specialty Vendors, Group Tools, and Undaunted Pledges tabs.

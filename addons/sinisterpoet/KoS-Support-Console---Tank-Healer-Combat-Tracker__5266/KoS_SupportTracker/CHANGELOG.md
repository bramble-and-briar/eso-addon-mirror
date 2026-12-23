# KoS Support Console — Changelog

## v4.0.4 (AddOnVersion 40004)
- **API 101051/101052 Power Constants:** Replaced all legacy `POWERTYPE_HEALTH`, `POWERTYPE_MAGICKA`, `POWERTYPE_STAMINA`, and `POWERTYPE_ULTIMATE` references with `COMBAT_MECHANIC_FLAGS_*` equivalents across all Lua modules.
- **Clean Optional Comms Hook:** Removed non-existent `LibAddonMessage` calls while keeping the optional `K.commsBridge` hook (zero errors when absent) and preserving `LibGroupCombatStats` live sync untouched.
- **Synced Peer Reports Integration:** Wired `DetectDuplicateSupportSets()` and `FormatSyncedPeersLines()` to read `enc.syncedPeerReports` alongside `LibGroupCombatStats` peer data.

## v4.0.3 (AddOnVersion 40003)
- **Micro-Polish Finalization:** Widened `Lowest:` ally name cap to `22` chars and Death Recaps to `24` chars; kept 12-Man `TRACKED BUFFS` at clean `16`-char wrapped names; moved `Taunt Refresh Gap` strictly inside the non-healer guard; prevented Live out-of-combat Compare self-match by skipping `state._lastSavedEncRef`; added `Healing Orb` matching, suppressed `0c` in Compare cast/hit text, and rendered `Cast (active)` under `BEST FOR THIS BOSS` for older snapshots missing cast counts.

## v4.0.2 (AddOnVersion 40002)
- **Group Tab Polish:** Shortened headers (`HEALING RECEIVED (1-4)` / `(1-6)` / `(7-12)` and `TRACKED BUFFS (...)`), enabled `WRAP` on `Row2`/`Row4`, and switched 4-Man `TRACKED BUFFS` to 2-line rows so long names, `@handles`, and `(Missing: ...)` tags do not clip.
- **Compare Tab Fixes:** Fixed `GetCompareBaseEncounter()` so `Prev Pull` / `Best Pull` never compares a fight against itself; matched `Combat Prayer` / Orbs / HoTs to `Xc / Yh` instead of a misleading `100%`; widened `Next Pull:` line limits and shortened `check cone/stack.` to `check cone.`.
- **Grade Breakdown & Healer Tab Fixes:** Synced `ComputeGradeBreakdown()` and `BuildNextPullFixes()` to group-averaged buff uptimes so Overview, Healer, Compare, and the Grade pop-up all match; fixed truncated `Survival (0 Deaths)` label to `Survival`; pointed death fix #2 to `Group tab (Death Recaps)`; filtered Healer tab gap callouts to exclude Tank debuff gaps (`Stagger`); softened player name truncation in death recaps.

## v4.0.1 (AddOnVersion 40001)
- **12-Man Death/Wipe Stability:** Filtered `EVENT_UNIT_DEATH_STATE_CHANGED` to `player` and `group%d+` tags, removed synchronous `AccumulateTimeSlice` and `UpdateLiveHUD` calls from the death handler (UI updates smoothly on the 350ms tick), added 2.5s dedup for player deaths, throttled wipe chat recaps (250ms), and stopped checking Horn overlap across all 12 allies while dead.
- **Combat Prayer, Orbs & Cast Persistence:** Saved `sk.casts` in `CloneEncounterForPersistence`, added Healing Orb / Radiating & Rapid Regeneration / Illustrious Healing / Healing Springs / Echoing & Resolving Vigor, tightened Horn cast matching, fixed `"Aggressive Warhorn"` -> `"Aggressive Horn"` in `HEALER_12MAN_CHECKLIST`, and added detailed `Casts / Hits / Heal / OH% / Crits` hover tooltips.
- **Compare Tab, Pre-Pull Buffs & Data Fixes:** Fixed `CURRENT CHECKLIST` vs. `Prev Pull` button overlap (`Col3Hdr` `194px` with ellipsis), enabled `WRAP` on `Row5`/`Row6`, shortened peer Compare headers and added `You (@name)` labels, showed muted `[-]` on idle Standby instead of `[F 13%]`, fixed `effPct` default `100%` -> `0%` on zero healing, fixed `SeedInitialGroupBuffs` to use `K.SUPPORT_BUFF_NAMES`, aligned `GetTrackedCoverage` to group-averaged uptime when grouped, fixed `enc.incomingTotal` / `enc.shieldedTotal` packet fields and pre-trimmed `KOS4|` fields before packing, fixed the Healer tab `table.concat` nil hole, and shifted default mini-bar position to `offsetY = 20`.
- **Richer Grade Breakdown & Fixes:** Added target goals, points-lost callouts, grade scale legend, expanded opaque pop-up height with explicit top draw-layer enforcement, and role-aware coaching tips sorted by impact.
- **ESOUI Readiness:** Synced `Version: 4.0.1`, `AddOnVersion: 40001`, `README.md`, and `CHANGELOG.md` header order.

## v4.0.0 (AddOnVersion 40000)
- **End-of-Fight KoS-to-KoS Sync (`Healer-vs-Healer` & `Tank-vs-Tank`):** Added compact, bounded `KOS4|...` packet encoder/decoder/ingest/broadcast (`K.EncodePostFightPacket`, `K.DecodePostFightPacket`, `K.IngestPeerPostFightPacket`, `K.BroadcastPostFightPacket`), strictly end-of-fight only with zero per-frame/per-hit overhead.
- **Upgraded Compare Target Cycle:** `CmpTargetBtn` now cycles `Prev Pull` -> `Best Pull` -> `Co-Healer` -> `Co-Tank` with honest fallback messages when no synced peer report exists.
- **Real Cast Tracking (`sk.casts`):** Added debounced `COMBAT_UNIT_TYPE_PLAYER` cast counting for Combat Prayer, Energy Orb / Necrotic Orb, and Warhorn so hit ratios and `Cast: Nx` bars reflect true casts.
- **Preserved 100% of v3.9.3:** Keeps 12-man FPS event filtering, 350ms UI tick, O(1) death-recap debounce, 12-Man healer checklist, synced Overview/Compare uptime formula, clickable Grade Breakdown popup, `[DD]` exclusion from Live Sync, hover tooltips, `@Xs` Horn overlap timestamps, and duplicate set warnings.

## v3.9.3
- **12-Man Trial FPS Optimization:** Scoped `EVENT_COMBAT_EVENT` strictly to player-source, pet-source, and player-target namespaces via `AddFilterForEvent`, scoped `EVENT_EFFECT_CHANGED` strictly to `player`, `reticleover`, `group` prefix (`group1`-`group12`), and `boss` tags, and throttled live tick updates from `200ms` to `350ms`.
- **Batch 1 — Bugs & UI Clarity:** Fixed same-boss default Compare baseline (no longer falls back to random trash), strictly filtered `[DD]` out of `LIVE SUPPORT SYNC`, renamed `ALY` -> `ALLY`, `Ticks: Nx` -> `Hits: Nx`, `GROUP SUPPORT` -> `GROUP HEALING RECEIVED`, widened `@Name` in `TRACKED BUFFS` (`16` -> `22` chars), formatted shield-only tank skills as `Absorbed: Xk`, expanded `PLAYER SUPPORT` rows on Skills tab with clean spacing above `Lowest:`, added `Ally HPS`, `Mag Net/s`, and `Stm Net/s` to Compare tab, and hid role-irrelevant delta rows.
- **Batch 2 — Healer Coaching & Co-Healer Sync:** Added Combat Prayer group-hit efficiency inline, dimmed unslotted checklist skills (`[NS]`), duplicate 12-man support set warning, `Horn: X/250 (%)` / `HORN READY` live ultimate formatting with equipped set tags, active support set label helper, and Compare Target cycling helper (`prev` / `best` / `cohealer`).

## v3.9.2
- **Fixed `/kos` Slash Command Collision with `KoS Gaming Hub`**:
  - Removed the duplicate `/kos` alias from `KoS_SupportTracker` (keeping **`/kost`**) so both KoS add-ons coexist cleanly (`/kos` → Gaming Hub, `/kost` → Support Console). Updated in-game help/footer messages and `README.md` (including previously undocumented subcommands).
- **Fixed `deathCount` Hardcoded to `0` on Save & Death Counting**:
  - `CloneEncounterForPersistence()` now preserves `enc.deathCount` instead of resetting it to `0`, fixing the Saved Fights `DTH` column and survival grading.
  - Moved same-unit 2.5s death deduplication above `deathCount` and timeline death pulses, and counted solo player deaths (with dedup).
- **Fixed Grade Consistency & Popup Lifecycle**:
  - `GetTrackedCoverageSummary()` and `UpdateBossBestRecord()` now use `ComputeGradeBreakdown(enc, true)` consistently for both Tank and Healer pulls so header badges, Saved Fights, Boss Best, and the clickable Grade Breakdown pop-up always match.
  - Scoped the group healer grading rubric (`Combat Prayer`, `Major Courage`, `Major Force`) to `4-Man` / `12-Man` pulls (falling back to the active Solo/PvP checklist otherwise).
  - Fixed `vs. Last Pull` delta to search prior pulls before the currently viewed fight instead of the latest fight in history.
  - Hid `KoS_SupportTracker_GradePopup` inside `DetailWindow`'s `OnHide` handler so it never stays orphaned on `Esc`, toggle, or scene changes; synced its scale on live resize; added a hover tooltip on `[GRD %]`.
- **Combat Tracking & Wipe Detection Fixes**:
  - Removed the `reticleover` wildcard branch in debuff fade matching so fading a debuff on an add no longer wipes active debuffs tracked on bosses.
  - Added `IsUnitOnline` checks via shared `K.IsAnyGroupMemberAlive()` helper so offline teammates no longer block full-wipe detection or pull splitting.
  - Fixed `ClearAllFights()` to clear `state._lastFinalizedEnc` / `_lastSavedEncRef` (and reset `selectedBossFilter` to `""`) so deleted boss fights cannot resurrect within 15s.
  - Tracked explicit `enc.hasBossUnit` from `boss%d+` units so trash pulls hovered via `reticleover` no longer slip through **Boss Only: ON**.
  - Updated `ResolveEffectEndTimeMs()` to accept positive remaining durations `<500ms` instead of jumping to the `+30s` fallback.
  - Passed `isSelfTarget = true` for incoming player `ACTION_RESULT_DAMAGE_SHIELDED` events, and aligned `OnCombatEvent` taunt matching with `OnEffectChanged`.
  - Updated `K.SaveEncounterToHistory()` and `TryResumeSameBossPull()` to update `savedVars.savedFights` incrementally instead of re-cloning all 50 encounters on every combat transition.
- **UI, Exports & Polish**:
  - Used `enc.role or state.role` in Overview checklist, `BuildChecklistExportSummary()`, and `BuildEncounterReportLines()`, and kept frozen/last-fight LiveHUD metrics showing the fight's actual mode/role instead of live mode/role.
  - Updated multi-boss taunt drop/refresh alerts to evaluate each tracked target in `enc.tauntTargets`.
  - Put `Miss:` summary inline on Group tab `TRACKED BUFFS` to prevent vertical clipping in 12-man trials.
  - Clamped combined `S:` + `E:` debuff uptime to `100%`, showed honest `Ticks: Nx` when `sk.casts` is unset, switched tooltip exits to `ClearTooltip(InformationTooltip)`, unnested `GradeBtn` / `GradePopup_CloseBtn` handlers, and declared migration flags in `K.DEFAULTS`.

## v3.9.1
- **Role-fair grading & coaching:** Healers are no longer penalized or coached for Tank/DPS debuffs (`Minor Brittle`, `Major Breach`, `Crusher`, `Major Vulnerability`). Calibrated grade thresholds (`A >= 82%`, `B >= 68%`, `C >= 52%`, `D >= 36%`) so solid dungeon clears earn B/A instead of walls of Fs.
- **Clickable `[GRD %]` Grade Breakdown pop-up:** Clicking the top-right grade badge opens a sleek gold/crimson pop-up showing role & final grade, itemized points breakdown, top fixes, and `vs. Last Pull` delta on the same boss. Closes via `X`, `Esc`, or clicking the badge again.
- **True full-group `[Wipe]` & pull-split rule:** A single-player death + rez while the group stays alive now logs the death without marking `[Wipe]` or splitting the fight. Only full-group wipes, boss resets (~100% HP), >15s gaps, or different bosses start new pulls.
- **Added `DTH` column in Saved Fights:** Clean 8-column layout (`# | MODE | ENCOUNTER | ROLE | TIME | KEY METRIC | DTH | GRD`) aligned crisply across all 10 rows.

## v3.9.0
- **Automatic wipe-safe same-boss pull merging:** When combat drops and restarts against the same boss within 15 seconds (no player death/wipe, boss not dead, boss HP not reset back to ~100%), KoS Support Console seamlessly resumes the active encounter instead of splitting it into duplicate `P2`/`P3`/`P4` entries. Out-of-combat time is excluded from `activeTimeMs`.
- **No clipped grade badges on long boss names:** The top-bar subtitle now truncates the boss name *before* the fixed status, timer, and grade suffix so `STANDBY 30.9s [F 25%]` and `LIVE` badges never clip on long boss names like `Lord Warden Dusk` at 130%-140% scale.

## v3.8.9
- **Dynamic Group tab headers & empty column cleanup:** Shows `GROUP SUPPORT - MEMBERS 1-4` and `TRACKED BUFFS - MEMBERS 1-4` in 4-man (hiding empty column 2), symmetrical `MEMBERS 1-6` / `MEMBERS 7-12` in 12-man, and a crisp single-player view in Solo.
- **KoS gold player names & role badges:** Group member names render in KoS gold (`#D8BC73`) with compact assigned role tags (`[T]`, `[H]`, `[D]`) persisted per encounter.
- **Plain-English Group tab & death recaps:** Replaced `H/S ago` with `Heal: ... | OH: ... | Shd: ... | Last Heal: ...` and replaced cryptic `no CP, shd 0, H:unk/S:unk` death recap codes with readable prose (`No HoTs, no Combat Prayer, no shield`).
- **Missing buff names in `TRACKED BUFFS`:** Appends concise short names (`Missing: Force, Courage`) directly below member coverage lines.
- **Clean `LIVE SUPPORT SYNC (@NAMES)`:** Removed stray `unknown (no debuffs observed)` and disclaimer lines so peer sync shows only live teammate stats (plus the quiet optional `LibGroupCombatStats` note).
- **Honest `Cast: Nx` bars for Combat Prayer & Energy Orb:** Replaced the full-width green `ON 1t` bar in `CHECKLIST & GAPS` with a muted neutral bar labeled `Cast: 1x` / `Cast: 11x`.
- **Meta buff/debuff audit:** Confirmed `Major Slayer`, `Alkosh / Line-Breaker`, `Martial Knowledge`, `Lucent Echoes`, and `Tremorscale` are already tracked in `Data.lua`.

## v3.8.8
- **Top bar `@handle` fit at 130%-140% scale:** Widened `DetailWindow_Title` (`420px` -> `500px`, `wrapMode="ELLIPSIS"`) and balanced `DetailWindow_Subtitle` (`386px` -> `300px`) so handles like `@sinisterpoet` render cleanly without clipping.
- **Clean skill labels (no single-word dot stubs):** Added `ShortenSkillLabel` and widened skill labels in **Top Tank / Support Skills** (`15` -> `18` chars) and **Top 6 Healing & Shield Skills** (`20` -> `24` chars) so `Reviving Barrier`, `Conc. Barrier`, and `Shielded Assault` read cleanly in full.
- **No dangling trailing period in `SmartTruncate`:** Removed the lone trailing `.` appended to truncated boss, ability, and player names (e.g., `Aradros` instead of `Aradros.`).
- **Docs synced for ESOUI/Minion publish:** Synced `KoS_SupportTracker.txt` (`3.8.8` / `30808`), `README.md`, and `CHANGELOG.md` on top of the CMX-verified `v3.8.7` baseline (shields in Top 6, `Hit Mix`, Horn/Saxhleel debounce & duration cap, `Combat Prayer` & `Energy Orb` accuracy, debuff-free Tank Skills, `0%` ally tracking, auto role sync, live group mode detection, per-buff target reach, and optional `LibGroupCombatStats`).

## v3.8.7
- **Defaulted `autoPhaseSplit` to `OFF` (+ one-time `migratedAutoSplitOffV387` migration):** Every boss pull now saves as **1 single fight** matching CMX 1-to-1 instead of splitting into `P1`–`P4` slices. Phase splitting can still be toggled ON anytime with `/kos autophase`.
- **Automatic `[Kill]` / `[Wipe]` tags on boss fights:** Tracks boss HP throughout combat and labels finished boss pulls green `[Kill]` or red `[Wipe]` in **Saved Fights** (without letting wipes overwrite personal best boss records).
- **Fixed Healer grade capped at `F` (`<=50%`) & `Combat Prayer: 0%` on Compare:** `GetTrackedCoverage` (used by the header badge, Saved Fights, **Compare** tab, and Boss Best) now credits `Combat Prayer` and `Energy Orb` via actual skill heal/tick presence (`100%` when cast, matching the checklist UI) instead of scoring them as guaranteed `0%` buffs.
- **Fixed `- P2.` truncation in Saved Fights & `[4-Man.` clipping on Compare:** Shortened phase suffixes like `(<75% HP)` to `(<75%)`, widened encounter titles when phase splitting is enabled, and stripped redundant `[4-Man]`/`[12-Man]` tags from Compare `Viewed:` / `Base:` labels.

## v3.8.6
- **Fixed `[Group]` tab `TRACKED BUFFS - MEMBERS 1–6` squishing rows onto one line:** `ApplyDetailTabLayout()` gave `Row2`/`Row4` only `48px` height while reserving `248px` for `Row1`/`Row3` (leaving `36px` unused). Rebalanced to `204px / 124px` so all 6 players render cleanly one-per-line in both `GROUP SUPPORT` and `TRACKED BUFFS`.
- **Fixed `PER-PLAYER BUFF GAPS` casing:** Switched `FormatGroupBuffAttributionLines` from `zo_strformat("<<C:1>>", buffLower)` to `K.TitleCaseBuffName` so buffs show as `Major Brutality`, `Minor Savagery`, `Major Resolve`, `Minor Force`.
- **Hardened `Taunt` tracking sync:** Matched taunt variant names containing `"taunt"` and guaranteed any player-sourced taunt credited in `DEBUFF SOURCES` also updates `enc.tauntHits` and `sk.tauntHits` (without double-counting) so `Taunts:` and `TOP TANK / SUPPORT SKILLS` stay in sync.

## v3.8.5
- **Fixed `META SETS & PROCS` blank on saved fights & boss phase splits:** `K.CloneEncounterForPersistence` was resetting `metaSetProcs` to `{}` instead of copying tracked set procs (`SPC / Olorime`, `Powerful Assault`, `Saxhleel / Horn`), and `K.CarryForwardLiveStateToNextPhase` now carries active meta set timers across phase splits (`P2`/`P3`/`P4`).
- **Flush pending cast reach window on save:** Saved fights now include any un-flushed single-cast `buffReachStats` window.
- **Fixed clipped `1d` drop badge on `SUPPORT BUFF UPTIMES`:** Widened bar value labels (`112px` on wide columns, `92px` on narrower columns) so labels like `50% 1.7/3 hit 1d` and `70% 2.5/3 hit 1d` display completely.
- **Fixed header grade clipping at `Size: 140%`:** Rebalanced `Title` (`420px`) and `Subtitle` (`386px`) widths so long zone names plus `[F 40%]` fit cleanly.
- **Fixed `Serinya .` spacing, `Minor berserk` casing, and `Missionary.` truncation:** Trimmed trailing spaces before `.` in `K.CleanPlayerOrGroupName`, added `K.TitleCaseBuffName` for `Lowest:` and reach coaching callouts, and widened `TOP 6 HEALING & SHIELD SKILLS` labels to `20` chars (`Missionary of Light`).

## v3.8.4
- **Fixed LiveHUD bar staying stuck on `[SOLO] LAST TANK` after switching roles or joining a group:** Out of combat, `UpdateLiveHUD()` was displaying the previous saved fight's frozen `mode` and `role`. `UpdateLiveHUD()` now falls back to the live `Standby` state if the last completed fight's role no longer matches your current role, and `ComputeMetricsForEncounter` always uses live `K.DetectModeProfile()` and `state.role` for the LiveHUD bar.

## v3.8.3
- **Fixed auto role sync (`Tank` / `Healer`):** Checked `GetGroupMemberSelectedRole("player")` first when grouped (before falling back to `PREFERRED_ROLES:IsRoleSelected`), stopped `roleMode = "manual"` from permanently stalling `_lastEsoSelectedRole`, refreshed `DetailWindow` immediately on role change, and added a one-time `migratedRoleAutoV383` reset so accounts stuck in manual mode sync automatically again.
- **Fixed `[Solo]` staying stuck while grouped:** Updated both `ComputeMetricsForEncounter` and `UpdateDetailWindow` to always use live `K.DetectModeProfile()` when viewing the live session (even out of combat), added `K.RefreshLiveContext()`, hooked `EVENT_GROUP_UPDATE` / `EVENT_GROUP_MEMBER_JOINED` / `EVENT_GROUP_MEMBER_LEFT`, and checked live mode changes every 200ms tick.
- **Fixed `Clear Fights` reset to `0/50`:** Cleared `state.lastCompletedEncounter`, `state.fightBrowserPage`, and `state.selectedBossFilter` in `K.ClearAllFights()` and immediately refreshed `UpdateLiveHUD()`, `UpdateDetailWindow()`, and `UpdateFightBrowser()` so stats, `Fights (0/50)`, and the Saved Fights browser all reset cleanly.

## v3.8.2
- **Fixed Lua runtime crash in `K.BuildNextPullFixes`:** Added missing `elapsedSec` calculation so **Discord Copy** and `/kosdiscord` never error on `math.min(nil, ...)`.
- **Fixed live Taunt countdown & `REFRESH TAUNT` alert:** Removed Lua multi-return truncation (`... or nil, 0`) on both the Tank tab and `EvaluateCombatDropAlerts` so `[%.1fs]` countdowns and `<=2.5s` refresh alerts fire properly.
- **Added shields to `TOP 6 HEALING & SHIELD SKILLS`:** Recorded `ACTION_RESULT_DAMAGE_SHIELDED` into `enc.skillStats` (both self-absorbed and player-cast ally absorbs, without skewing Tank personal `Incoming`/`Shd:` %) so skills like `Hold the Line`, `Reviving Barrier`, and `Warding Contingency` appear with gold `Shd` bars.
- **Fixed `Horn Ovlp` and `Saxhleel / Horn` wave inflation:** Restricted `RecordHornForceOverlap` to one wave check per cast (ignoring duplicate `Major Force` ticks from the same Horn wave) and debounced `RecordMetaSetEffect` procs (`2000ms`) so a single 4-man/12-man cast counts as 1 proc instead of dozens.
- **Fixed `Combat Prayer` false positive & checklist typo:** Removed the `Minor Berserk` / `Minor Resolve` fallback that falsely credited `Combat Prayer 100%` when never cast, and fixed `sk.effectiveHealing`/`sk.rawHealing` → `sk.effHeal`/`sk.rawHeal`.
- **Fixed `TOP TANK / SUPPORT SKILLS` debuff pollution:** Excluded pure `TARGET_DEBUFF_NAMES` effect entries from the tank skills list so debuffs stay in Boss Debuff Audit while real skills (`Taunt`, `Pierce Armor`, shields) remain.
- **Fixed `Lowest:` ally missing `0%` members:** `GetLowestCoveredAlly` now evaluates all observed group members (defaulting absent entries to `0%`) so an uncovered ally is accurately flagged.
- **Fixed saved-fight role consistency, `Hit Mix`, `Horn Ovlp` clamp & header truncation:** Used `enc.role or state.role` across reports/deltas/diagnosis/coaching, added `Shd`/`Ddg` hit-count % to `Hit Mix`, clamped `hornOverlapSec` in `BuildNextPullCoachingLine`, fixed `BuildHeadlineSnapshot` to read `blockedDmgTaken` (with legacy `mitigatedOrBlocked` fallback), aligned `minimal` alerts to `"taunt_early:"`, widened subtitle truncation to `22` chars (`Aradros the Awakened`), fixed `RecordGroupBuffCoverage(..., false)` overlap fade order, and removed unused `state.detailDirty`.

## v3.8.1
- **Fixed `Combat Prayer` & `Energy Orb` showing `0% 0/4` in Checklist:** Combat Prayer now resolves via its applied `Minor Berserk` / `Minor Resolve` buff (or active heal ticks), and Energy Orb resolves via its `Energy Orb` / `Necrotic Orb` skill healing ticks (`ON <N>t`) instead of falsely displaying `0% 0/4`.
- **Clamped `Horn Ovlp` to fight duration:** `Horn Ovlp` seconds are now strictly clamped to `[0, activeTimeMs]` on both recording and display (including Discord Copy and Next Pull), preventing multi-Horn pulls from exceeding total fight duration.
- **Fixed `[Healer]` tab checklist on Tank pulls:** Switching to the `[Healer]` tab now always displays the **Healer checklist** in `CHECKLIST & GAPS` rather than Tank debuffs.

## v3.8.0
- **Per-buff target reach tracking (standalone):** For key directional/ground/group buffs (Combat Prayer, Minor Berserk/Resolve, War Horn/Major Force, Powerful Assault, Major Courage), the console now tracks average living allies hit per 1.5s cast window and displays inline reach next to uptime (e.g., `2.5/3 hit` in 4-man, `6.0/11 hit` in 12-man). Automatically hidden in `[Solo]` runs (never shows `1/1`).
- **`Next Pull` reach coaching callout:** When average cast reach for a tracked group buff drops below 70% across 2+ casts, **Next Pull** flags it with a concise tip (e.g., `Combat Prayer hitting 6.0/11 allies — check cone/stack.`).
- **Clearer multi-phase header labels:** Multi-phase pulls in the recent-fights strip now render concisely (e.g., `Orryn P7 (68s) / *Orryn P8 (53s)`) while keeping full names in Saved Fights, tooltips, and Discord Copy.
- **Optional `LibGroupCombatStats` note:** Shows a quiet 1-line plain-English note on the Group tab when `LibGroupCombatStats` isn't installed.

## v3.7.7
- **Automatic mode detection migration:** Added a one-time migration (`migratedModeAutoV377`) that resets any legacy stuck `modeOverride` (`"solo"`/`"4man"`/`"12man"`) back to `"auto"` once so existing users immediately get live `[Solo]` / `[4-Man]` / `[12-Man]` detection without typing `/kosmode auto`. Manual `/kosmode` overrides continue to work afterward.
- **Removed duplicate `STANDBY` text in header:** The top bar no longer prints `Standby STANDBY` when idle; it now shows `Standby` cleanly once when idle, and the encounter label + timer + grade badge when inspecting a fight.

## v3.7.6
- **Fixed startup Lua error in `K.GetEncounterMode` (`Core.lua:224`):** Replaced an uninitialized forward reference to `local state` (declared later at line 746) with nil-safe `K.state and K.state.current`.
- Added an automated lexical forward-reference audit across all 5 Lua files to guarantee no `local` variable is ever referenced before its declaration.

## v3.7.5
- **Fixed Saved Fights footer overlap:** Reduced `FIGHTS_PER_PAGE` from `12` to `10` rows (`27px` tall with `2px` gaps, ending cleanly at `Y=370px` with **`20px` clearance** above the `< Newer`, `Older >`, and `Boss Only` buttons at `Y=390px`).
- **Fixed Saved Fights column alignment:** Replaced single space-padded text rows with 7 fixed-width anchored labels (`#`, `MODE`, `ENCOUNTER`, `ROLE`, `TIME`, `KEY METRIC`, `GRD`) in both the header and every row so short and long boss names align cleanly under each column.
- **Tightened `Boss Only` filter:** Excluded generic zone-name / empty-boss trash pulls while recognizing real `boss%d+` debuff targets, phase-split pulls, and named boss encounters. Clicking **Boss Only** resets to Page 1 and immediately updates the filtered list, count, and page total.

## v3.7.4
- **Fixed `[Solo]` label appearing in 4-man/12-man groups:** `K.DetectModeProfile` now checks both `IsUnitGrouped("player")` and group size (`2–4` → **`[4-Man]`**, `5–12` or active raid → **`[12-Man]`**). `K.GetEncounterMode` now also upgrades saved/active `[Solo]` encounters to `[4-Man]` / `[12-Man]` whenever roster cap, observed group members, or synced peers show a group (unless explicitly forced via `/kosmode solo`).
- **Unified labels across all surfaces:** Added `K.NormalizeEncounterLabelMode` so the console header, Encounter subtitle, Summary Card title, and Discord Copy output always match identically (`[4-Man]` / `[12-Man]`). Added a one-line startup hint if a player reloads while grouped with `/kosmode solo` accidentally left active.

## v3.7.3
- **Effect `endTime` expiry & safety caps:** Added `K.ResolveEffectEndTimeMs` and `K.PruneExpiredActiveEffects` so every tracked buff and debuff stores an expiry timestamp (with conservative fallback caps such as 7s for **Off Balance** when ESO omits `endTime`). Stale entries are swept on every tick, at combat end, and before phase-split carryover — preventing missed fade events from pinning effects at 100%.
- **Reliable cross-tag fade matching:** When `EFFECT_RESULT_FADED` arrives on a different `unitTag` (e.g., gained on `reticleover`, faded on `boss1`) or with a differing `unitId`/`sourceType`, fallback matching now closes the matching active instance instead of leaving an orphan open.
- **Honest Timeline Chart 3 labels:** Relabeled Chart 3's header from `Buff:` / `Debuff:` to `Any Buff:` / `Any Debuff:` so it clearly reflects any-tracked-effect union coverage instead of appearing to contradict individual buff bars.
- **Summary Card `<` / `>` switcher & `Fight X/Y` labels:** Added compact `<` and `>` navigation buttons beside `X` on the `512×196` Summary Card (zero size bloat) with automatic boundary disabling, and updated fight browser numbering to clear `Fight X of Y` / `Fight X/Y` labels.

## v3.7.2
- **Live on-screen gap alerts default OFF:** Added `/kos alerts [off|minimal|full]` (saved in `alertsMode`, defaulting to `"off"` for both fresh and existing installs via one-time migration). All debuff, buff, and taunt gap tracking remains 100% active inside the Support Console and **Next Pull** coaching line, while mid-fight center-screen/chat alert spam is eliminated by default. Use `minimal` for boss taunt drop alerts only, or `full` for all live alerts.
- **Persistent post-fight Summary Card:** Changed `autoHideSummarySec` default from `14`s to `0` so the post-fight Summary Card stays visible until the next fight starts or you manually dismiss it (`X` button or `Esc`). Use `/kos sumhide [0-120]` to restore an optional timed auto-hide.

## v3.7.1
- Fixed a live Lua UI error in the **Next Pull** coaching line (`KoS_SupportTracker_Core.lua:1977`, `number < string`) where the first return value of `K.LookupEffectTiming` (effect name string) was assigned to `upMs` instead of checking the numeric uptime percentage (`pct`).
- Verified all `K.*` multi-return call sites across the add-on via automated static signature checking and re-ran all 13 simulation scenarios against the exact parsed return signatures.

## v3.7.0
- **1-Line "Next Pull" Coaching Callout:** Added an automatic plain-English diagnosis line on **Overview** and **Compare** prioritizing taunt refresh gaps (`>15.5s`), dropped key boss debuffs (`Crusher`, `Major Breach`, `Minor Brittle`, `Major Vulnerability` with downtime seconds), low buff coverage, horn overlap, excess overheal, or positive confirmation on clean pulls (`Core.lua`, `UI.lua`).
- **Sharp Timeline Hover Mini-Card:** Upgraded Timeline bar tooltips with bold gold header formatting (`m:ss - m:ss`), Eff HPS / OH, Incoming Damage, Buff/Debuff %, Ult/Horn & Death markers, and reliable `ClearTooltip` cleanup on mouse exit and tab switches (`UI.lua`).
- **12-Man Trial & Long-Fight Polish:** Verified symmetric one-player-per-line `TRACKED BUFFS` layout across Members 1–6 and 7–12 at `100%` and `140%` scale, plus clean 60-slot Timeline binning for long 8-minute (480s) fights.
- **Per-Boss Multi-Target Switching:** Verified `All Bosses` → individual boss cycling with clamped `0–100%` debuff uptimes.
- **Clean Standalone Release:** Keeps all `v3.6.0` + `v3.6.1` features and fixes intact (`LibGroupCombatStats` optional peer sync, Smart Horn hold alert, Taunt countdown, `Bindings.xml`, `/kos bossonly`, `Esc`-to-close, Enter/chat safety, shield-absorb exclusion, Timeline Chart 3 `-38` offset, `0` `pcall(` calls).

## v3.6.1
- **Incoming Enemy Ability Breakdown:** Excluded player damage shield absorbs (`ACTION_RESULT_DAMAGE_SHIELDED`) from enemy attack logging while keeping `Shd:` absorbed totals and hit counts accurate (`Engine.lua`).
- **Timeline Chart 3 Overflow Fix:** Changed Chart 3 gold Buff bar anchor from positive `+44` to negative `-38` and locked every Timeline bar width to the computed slot width (`slotBarW`) so no bar can overflow off-screen right or overlap the bottom legend (`UI.lua`).
- **Debuff Attribution Clamp:** Clamped combined external (`E:`) and self (`S:`) debuff uptime totals strictly to `100%` (`UI.lua`).
- **Stale Taunt Gap Fix:** Cleared carried `lastTauntMs` across phase/pull transitions and clamped taunt gap calculations to current fight duration (`Core.lua`).
- **Compare Tab `Heal Eff` Fix:** Defaulted `bEff` to `0%` instead of `100%` when baseline `rawHealing == 0` (`UI.lua`).
- **Group Tab & Header Clipping Fixes:** Shortened Group death recap header to `GROUP DEATH RECAPS`, tightened `TRACKED BUFFS` spacing (one player per line), and shortened header boss label truncation so the grade badge (`[C 74%]`) never clips at `Size: 140%` (`UI.lua`).
- **Compare Tab Artifact Fix:** Explicitly hid all pooled Timeline bar/marker backdrops when switching away from `Timeline` (`UI.lua`).
- **Esc-to-Close Support:** Added `ZO_PreHook` on `ZO_SceneManager_ToggleGameMenuBinding` so pressing `Esc` closes `DiscordModal`, `FightBrowser`, or `DetailWindow` cleanly without opening the game menu, while keeping Enter/chat safe (`KoS_SupportTracker.lua`).
- **ESOUI Hygiene & Compression:** Removed all 14 unnecessary `pcall(` calls (`0` remaining) and repackaged with DEFLATE compression.

## v3.6.0
- **Optional Side-by-Side Peer Sync (`LibGroupCombatStats`):** Displays synced Tanks and Healers by **`@AccountName`** with role tags (`[TANK]` / `[HEAL]`), live HPS, Overheal %, and War Horn / Ultimate readiness directly in the **Group** tab and **Discord Copy** summary. Remains **100% standalone** with zero errors if `LibGroupCombatStats` is not installed.
- **Smart Horn / Major Force Callout:** Live alert when Major Force still has `>=3.5s` left and you are holding `>=250` Ultimate (`MAJOR FORCE ACTIVE — HOLD HORN`). Toggle anytime with `/kos horn`.
- **Boss Taunt Countdown & Early Overwrite Alerts:** Live taunt timer on the Tank tab, `REFRESH TAUNT` alert at `<=2.5s` remaining, and early taunt overwrite counter/notice when refreshing with `>4s` left.
- **Native ESO Keybindings (`Bindings.xml`):** Bind Console Toggle, Tank/Healer Role Swap, Boss Debuff Filter, Boss-Only Filter, and Discord Summary directly in **Controls → Keybindings → KoS Support Console**.
- **Boss-Only Fight Filter:** New **`Boss Only: ON/OFF`** button in the Fight Browser (and `/kos bossonly`) hides non-boss trash pulls so history stays focused on boss encounters.
- **Visual Polish:** Fixed the blank **Crusher** icon via live ability lookup (`17906`) with a safe built-in fallback, and widened checklist bar labels so **`Major Vulnerability`** displays cleanly without clipping.

## v3.5.1
- **FIX — Wrap-Around Console Scaling:** Left-clicking `Size` wraps `140% → 70%`, right-clicking steps down by `10%`, and middle-clicking resets straight to `100%`.
- **FIX — Instant ESO Role Sync (Solo & Grouped):** Uses ESO's `PREFERRED_ROLES:IsRoleSelected(...)`, `LFGRoleChanged` callback, and `SetRoleToggled` post-hook so changing Tank/Healer in ESO's Group menu immediately flips the ticker bar even while solo or unqueued.

## v3.5.0
- Added widescreen **Incoming** (`/kos inc`) enemy ability breakdown & Personal Death Recap tab, widescreen **Timeline** (`/kos tl`) 3-track graphs with Horn/Death markers, and CMX-grade skill hover tooltips.

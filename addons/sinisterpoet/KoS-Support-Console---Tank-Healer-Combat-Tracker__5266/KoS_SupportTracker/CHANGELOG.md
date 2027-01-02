# KoS Support Console — Changelog

## v4.2.1 (AddOnVersion 40201) — Final Polish
- **Plain-English Timeline Tab:** Rewrote chart headers, inline color keys, stat readouts, hover tooltips, and the bottom line key in everyday wording (**HEALING YOU DID**, **DAMAGE YOU TOOK**, **BUFFS & BOSS DEBUFFS**, **Gold = You Used Ult / White = You Died / Red = Teammate Died**) so graphs read cleanly at a glance.
- **Recent Fights Strip Mode Fix:** Normalized saved fight labels through `K.NormalizeEncounterLabelMode` inside `FormatRecentFightsStrip()` so older 5+ player fights show **`[12-Man]`** instead of stale **`[4-Man]`** text under the tab bar.

## v4.2.0 (AddOnVersion 40200) — Capstone Release
- **Smart Boss vs. Trash Fight History (`60` max):** Raised saved fight limit from `50` to `60`, caps unpinned trash pulls at `15`, skips tiny `<5s` non-boss blips, and evicts oldest unpinned trash before any boss fight so a full raid night never pushes boss pulls off your history.
- **Pin Favorite Pulls (`[P]`):** Middle-click or Shift+Right-click any row in the Fight Browser to pin/unpin a PB or prog kill so it never rotates out and survives **Clear Trash**.
- **One-Click `Clear Trash`:** Added a **Clear Trash** button inside the Fight Browser (and `/kost cleartrash`) plus compact `X/60 (YB/ZT)` Boss/Trash counts.
- **Full-Night Boss Summary Export:** Added a **Night Bosses** button inside the Discord Summary modal (plus `/kosdiscord night` / `/kost exportnight`) that formats all saved Boss and Pinned pulls into one copy-ready Discord block.
- **`YOU DIED` Timeline Marker:** Recorded `selfDeath` pulses separately from ally deaths and rendered your own death tick in bright warm white (`#FFF0B8`) vs. red for ally deaths, with `Event: YOU DIED here` in the hover tooltip and updated chart legend.

## v4.1.9 (AddOnVersion 40109)
- **DPS → Healer Mini-Bar Fix:** Moved `K.ApplyVisibility()` outside `if changed then` in `K.SyncRoleFromESO` so switching from **Healer → DPS → Healer** (or **Tank → DPS → Tank**) immediately restores the LiveHUD mini-bar without needing to bounce through the opposite support role.
- **Grade Breakdown Click Fix:** Raised `DetailWindow_GradeBtn` to `level="6"` above `DetailWindow_Subtitle` and wired left-click on `Subtitle` to also toggle the Grade Breakdown card — fixing the `v4.1.8` tooltip overlap that blocked clicking `[D 42%]`. Added In-Combat vs. Active Time (CMX parity) directly into the grade hover tooltip.
- **Auto Mode Switching (`Solo` / `4-Man` / `12-Man`):**
  - Added one-time migration `migratedModeAutoV419` to clear stale manual `modeOverride` locks back to `auto`.
  - Registered `EVENT_PLAYER_ACTIVATED` to refresh mode immediately when porting into trials, dungeons, or solo overland.
  - Upgraded `K.GetEncounterMode` and `K.NormalizeEncounterLabelMode` so encounters with 5+ observed group members display `[12-Man]` instead of staying mis-tagged as `[4-Man]`.
  - Marked any manual mode lock clearly with an amber **`*`** on the LiveHUD badge (`[4M*]`, `[12M*]`, `[SL*]`, `[PvP*]`), header (`[4-Man*]`), and footer (`LOCKED: ...`) so locked overrides are unmistakable (right-click HUD badge or `/kosmode auto` resets to Auto).
- **12-Man Test Polish:** Fixed `Flag:` advice wording (`SPC/Olorime` for Major Courage, `Combat Prayer` for Minor Berserk, `Horn/Saxhleel` for Major Force), widened `TOP TANK / SUPPORT SKILLS` labels so `Warding Contingency` isn't truncated, tightened `PER-PLAYER BUFF GAPS` / `TRACKED BUFFS` / `HEALING RECEIVED` line widths to stop wrapping and mid-word clipping in 12-man trials, and shortened Group Death Recap count footer (`(5 of 23 deaths shown)`).

## v4.1.8 (AddOnVersion 40108)
- **Full Hover Tooltip Pass:** Added `K.AttachControlTooltip` and wired consistent hover tooltips across the console header (`Title`, dynamic `Subtitle` with In-Combat vs. Active Time & HPS), `[NS]` unslotted checklist rows (explicitly explaining *Not Slotted* and *no grade penalty*), `Meta Sets & Procs` bars, all action/history/filter buttons (`Size`, `Clear`, `Export`, `Discord`, `Prev`/`Next`/`Live`/`Fights`, `Boss Filter`, `Compare Target`), `LiveHUD` mini-bar controls, Summary Card `Prev`/`Next`, and panel abbreviation headers (`gXs`, `OH`, `Shd`, `P/S/BF`, `[Grp]`).
- **`Compare` Tab `[NS]` Cleanup:** Unslotted checklist skills with `0%` uptime now display `[NS]` instead of a misleading bare `0%`.
- **Active vs. In-Combat Time (CMX Parity):** Tracked `firstActionMs` / `lastActionMs` (`K.GetEncounterActionDurationSec`) so hovering the header subtitle compares **In-Combat** and **Active** duration and HPS side by side with CMX.
- **Group-Sourced Proc Tags (`Meta Sets & Procs`):** Tracked `selfProcs` vs. `grpProcs` on `metaSetProcs` so group-sourced procs (like a tank's `Turning Tide` or `Saxhleel`) are clearly marked **`[Grp]`** / **`[G]`** (or **`[S+G]`** when mixed).
- **`Base Regeneration` Tracking:** Captured self `Base Regeneration` ticks cleanly so total healing and hit counts match CMX down to the single tick without double-counting self-events.

## v4.1.7 (AddOnVersion 40107)
- **Incoming Tab Column Alignment:** Replaced the single space-padded header string with 7 individually anchored column header labels (`ABILITY`, `TYPE`, `SHARE`, `TOTAL`, `HITS`, `BLK/DDG`, `MAX`) matching row offsets pixel-for-pixel at all UI scales (`70%–140%`).
- **Timeline Axis & Healing Peak Clarity:** Replaced the space-padded timeline axis with 5 anchored tick labels (`0%`, `25%`, `50%`, `75%`, `100%`) under both charts so `1:13` aligns with the right edge, and split Chart 1 stats into `Pk Eff`, `Pk Raw`, `Avg Eff`, and `OH` instead of showing the combined raw+overheal spike as `Peak`.
- **Group Tab `TRACKED BUFFS` Accuracy:** Replaced `"combat prayer"` with `"minor resolve"` inside `K.CORE_GROUP_BUFFS` (removing bogus `(-CP)` flags since Combat Prayer applies `Minor Berserk` and `Minor Resolve`), and widened 4-Man `TRACKED BUFFS` names from `24` to `31` chars so handles like `(@Thatwhatshesaid)` no longer truncate.
- **Peer Sync Clarity:** Renamed `HEALER OUTPUT (PEER SYNC)` to `SUPPORT OUTPUT (PEER SYNC)` (reflecting both synced Tanks and Healers) and trimmed trailing whitespace after truncating peer ultimate names (fixing `Vengeance :`).
- **Summary Card & Checklist Alignment:** Updated `BuildBuildDiagnosis` to check 4-Man/12-Man key buff targets (`Major Courage`, `Minor Berserk`, `Major Force`) so the Summary Card no longer reports `"look steady."` while a key buff is below target, and colored checklist bars relative to the active rubric target.
- **Compare Tab & Cast Debounce:** Saved `checklistSkillCounts` into `bestBossFights` so `BEST FOR THIS BOSS` shows `Xc / Yh` instead of `Cast (active)` on new pulls, and tightened the heal cast debounce from `400ms` to `900ms` (matching ESO's 1.0s GCD) to prevent duplicate cast counts.

## v4.1.6 (AddOnVersion 40106)
- Fixed right-side header subtitle truncation (`Squall FIGHT 17/19 179.0s [B ...`) at 140% UI scale by rebalancing `DetailWindow_Title` (`490px`) and `DetailWindow_Subtitle` (`250px`), shortening `FIGHT %d/%d` to `#%d/%d`, and omitting the boss prefix when space is tight so `@account` and the full grade badge (`[B 72%]`) both stay completely visible.
- Updated `README.md` to document `/koshud [auto|on|off]` and `/kost hud [auto|on|off]`.
- Preserved all v4.1.5 fixes intact (solo `GetSelectedLFGRole()`, grouped role priority, manual role persistence across `/reloadui`, non-closing `/kost summary`, self-event double-count fix, and `hudHidden` migration to `Off`).

## v4.1.5 (AddOnVersion 40105)
- Fixed solo Tank/Healer role detection (now uses `GetSelectedLFGRole()`); assigned group role takes priority.
- Fixed `/kost summary` closing again on DPS or `Off`.
- Fixed self-heals and other self-events being counted twice.
- A previously hidden HUD now migrates to `Off` (only for users who had not loaded 4.1.4).
- Manual Tank/Healer choice now survives `/reloadui`.

## v4.1.4 (AddOnVersion 40104)
- Added 3-state LiveHUD mini-bar & post-fight summary/advice card visibility (`hudMode`: `Auto` / `On` / `Off`, default `Auto`): automatically shown on Tank/Healer and hidden (including suppressing the post-fight advice card) on DPS or when set to `Off`, while background group sync and combat tracking always stay active. (`/kost summary` still opens it manually anytime.)
- Added a clickable `HUD: Auto` / `HUD: On` / `HUD: Off` button in the main console footer (left-click cycles, right-click resets to `Auto`), added `/koshud [auto|on|off]` and `/kost hud [auto|on|off]`, and added the native `KOS_SUPPORT_TRACKER_TOGGLE_HUD` keybind action.
- Fixed main console header truncation (`@siniste...` → full `@account`) by widening `DetailWindow_Title` from `446px` to `520px` and tuning `DetailWindow_Subtitle` to `220px` (`maxBossChars` 30) so both fit cleanly inside the 748px header space.
- Fixed 4-Man Checklist truncation of `Radiating Regeneration [N...` by displaying `Radiating Regen` and reserving width for the `[NS]` unslotted suffix.
- Restored the pixel-sampled KoS Gaming Hub crimson/red palette (`#A90102` / `#C90D0E`, Lua `0.66, 0.00, 0.01`) across manifest, XML, Lua, and UI backdrops, and cleaned up minor ESOUI audit items (`GetAbilityName`, `offsetY` fallback `20`, redundant `ZO_PreHook`/`PREFERRED_ROLES` guards).

## v4.1.3 (AddOnVersion 40103)
- Fixed instant LiveHUD mini-bar role sync when switching roles in ESO's Group UI while out of combat: the mini-bar now always reflects your active role (`state.role`) when idle instead of staying locked to a previously viewed saved fight's opposite role.
- Added the active role badge (`[Tank]` / `[Healer]`) right next to the mode tag in the main console header title (`KoS Support Console v4.1.3 [4-Man] [Healer] @account`), using existing KoS role colors.
- Balanced `DetailWindow_Title` (`446`px) and `DetailWindow_Subtitle` (`294`px) inside the 748px header space (8px gap) so both fit cleanly on one line at 140% UI scale without overlapping.

## v4.1.2 (AddOnVersion 40102)
- Populated the empty middle column on the 4-Man [Group] tab with `HEALER OUTPUT (PEER SYNC)`, showing each synced support peer's role, `HPS`, `OH%`, and dynamic Ultimate charge/cost (with a clear 1-line note when no peer healer is synced explaining that ESO hides other players' outgoing HPS without peer sync).
- Fixed the confusing unlabeled `5/s` readout on `LIVE SUPPORT SYNC (@NAMES)` to explicitly show `HPS: <val>/s` so peer healing per second is never confused with Ult/s.
- Replaced hardcoded `Horn:` peer labels with dynamic ultimate name detection from `LibGroupCombatStats` (`ult1ID`/`ult2ID`), showing `Horn:` only when the peer actually has a Horn slotted and otherwise their resolved ultimate name (or `Ult:`).
- Fixed 4-Man [Group] tab `TRACKED BUFFS (1-4)` row 4 clipping at 140% scale by rebalancing `Row1`/`Row2` heights (`166`/`166` instead of `204`/`124`) and tightening the missing-buff suffix on line 2 so all 4 rows render cleanly on two lines.

## v4.1.1 (AddOnVersion 40101)
- Fixed GradePopup Tank snapshot shield percentage to read the exact same `mr.shieldPct` field as the left Tank panel instead of returning `0%`.
- Fixed GradePopup Tank snapshot resistances to read `peakPhysResist`/`physResist` and `peakSpellResist`/`spellResist` with `K.PVE_RESIST_CAP` (33,100) so capped pulls show `Res: CAP` accurately instead of `0/33.1k`.
- Adjusted header layout widths in `KoS_SupportTracker.xml`: trimmed `DetailWindow_Title` from `460`px to `410`px and widened `DetailWindow_Subtitle` from `300`px to `350`px so longer boss names fit more comfortably at 140% UI scale without overlapping.
- Preserved user-positioned floating KoS button and `LiveHUD` layout untouched.

## v4.1.0 (AddOnVersion 40100)
- **Round Before Letter Grade:** `K.GetTrackedCoverageGrade` and `K.ComputeGradeBreakdown` now round the final percentage before applying A/B/C/D/F cutoffs, so displayed percentage and letter grade always match (for example `67.9` rounds to `68%` and always assigns `B` instead of `C`).
- **Role-Clean Coaching Tips:** Moved the low-ally buff/cone-aim tip (`Minor Berserk` / `Combat Prayer`) strictly inside the Healer coaching branch so Tank Grade cards never display Healer cone tips.
- **Role-Specific Snapshot in GradePopup:** Added a concise 1-line snapshot right above `vs. Last Pull` (Tank: `Block %`, `Shd %`, `Resist cap`, `Ult/s`; Healer: `Eff HPS`, `OH %`, `Horn casts`, `Ult/s`) and expanded popup height (`428x446`, body `404x400`) for clean 140% scale spacing.
- **Rich Gold-Bordered Grade Tooltip:** Added `K.BuildGradeTooltipLines` and `K.ShowGradeTooltip` on both the top-right Grade badge and GradePopup title explaining the 100-point scale, Core vs. Bonus split for the active role, and pull-to-pull metric shifts when a previous pull exists.

## v4.0.9 (AddOnVersion 40009)
- **Self Deaths vs. Group Deaths in All Grades:** Added `enc.selfDeaths` (incremented only when `unitTag == "player"`) alongside existing `enc.deathCount` (total group deaths for Group Death Recaps). Added `K.GetSelfDeathCount(enc)` with safe legacy fallback (scans `deathRecaps` for `unitKey == "player"`, or returns `0` rather than penalizing teammate deaths on older saved fights).
- **Fair Survival Scoring & Coaching:** Updated Tank, Healer, Solo, and PvP rubrics so only your own deaths deduct Survival points. Teammate deaths display purely as informational context (for example `0 self (5 grp)`). Updated `BuildNextPullFixes` so survival penalty tips fire only on `selfDeaths > 0` with concise phrasing (`check Group tab.`).
- **GradePopup Body Resize (140% Scale):** Updated `KoS_SupportTracker_GradePopup_Body` dimensions from `352x294` to `404x374` to match the enlarged `428x420` popup frame, eliminating the Tip #3 bottom-right clipping.

## v4.0.8 (AddOnVersion 40008)
- **Tank Grade Popup Polish (140% Scale):** Enlarged `KoS_SupportTracker_GradePopup` to `428x420` (title `364`), widened metric label formatting from `18` to `20` chars so `"Major Vulnerability"` fits in full, and fixed the hardcoded `-10 survival pts` coaching string in `BuildNextPullFixes` to dynamically reflect the active rubric (`-15` max / `-7.5` per death on Tank, `-10` max / `-5` per death on Healer).
- **Group Tab Tracked Buffs Formatting:** Tightened the missing-buff tag to `(-...)` and trimmed the 4-Man name cap from `26` to `24` so all 4 two-line entries fit cleanly without overflow or right-edge clipping at 140% scale.
- **Death Recap Transparency:** Confirmed `OnUnitDeathStateChanged` filters strictly to player/group unit tags with 2.5s per-unit debouncing (no pets, NPCs, or companions counted). Added `(showing latest X of N deaths)` to `FormatDeathRecapLines` whenever death count exceeds the displayed recap cap.
- **Support Buff Uptimes Bar Spacing:** Widened right-side value labels (`112 -> 128` on wide pools, `92 -> 100` on narrow pools), shortened reach tags from `1.5/3 hit` to `1.5/3`, and trimmed bar labels to `17` chars to eliminate overlap at 140% scale.
- **Header Boss Label Room:** Increased header boss name budget from `33` to `40` minus suffix length so `"Executioner"` displays cleanly without trimming the final letter.
- **Checklist vs Boss Debuff Sync & Crusher Aliases:** Synced `BuildChecklistBarItems` debuff lookups with `state.selectedBossFilter` so Checklist and Boss Debuff Audit agree when boss-scoped, and added canonical `"Crusher"` matching for `abilityId == 17906`, `"crushing"`, and `"glyph of crushing"`.

## v4.0.7 (AddOnVersion 40007)
- **Balanced 100-Point Tank Grade Math:** Fixed `weightSum` overflowing to `135` in `K.ComputeGradeBreakdown`. Tank grading now totals exactly `100` points: `85` core points (`Major Breach` 20 @ 85%+, `Minor Breach` 15 @ 80%+, `Crusher` 20 @ 70%+ in 4-Man / 80%+ in 12-Man, `Taunt Control` 15 @ 0 drops, `Survival` 15 @ 0 deaths) and `15` bonus points for optional/group-dependent debuffs (`Major Vulnerability` 5 @ 20%+, `Minor Brittle` 5 @ 40%+, `Off Balance` 5 @ 20%+).
- **Combat Prayer Cast Credit:** Added `Num(sk.casts, 0) > 0` to `K.ComputeGradeBreakdown`'s Healer Combat Prayer check so logged casts always get credit even on 0-tick overheals.
- **Tighter Group Healer Detection:** Tightened `K.HasGroupHealerActivity(enc)` so DPS Vigor/Altar or Tank self-skills no longer trigger false positives. It now checks assigned healer role (`rTag == "H"` / `LFG_ROLE_HEAL`) or multi-member (`>= 2`) coverage of `Combat Prayer`, `Major Courage`, or `Radiating Regeneration`.
- **Role Fallback & Coaching Alignment:** Updated `K.InferEffectiveRole(enc)` to fall back to `state.role` on short pulls (`< 3` taunts) when role is unlocked, passed the resolved fallback cleanly in `UpdateDetailWindow`, and aligned `BuildNextPullFixes` Tank coaching priorities with the new 100-point rubric.

## v4.0.6 (AddOnVersion 40006)
- **Tab-Aware Grading Badge & Popup:** Bound the header grade badge and breakdown popup to the active tab (`[Tank]` grades as Tank Grade, `[Healer]` grades as Healer Grade) and added the active mode tag (`[4-Man]` / `[12-Man]`) to the popup title.
- **No Healer / 3-DPS Fallback:** Added `K.HasGroupHealerActivity(enc)` so 4-Man runs with no `LFG_ROLE_HEAL` member, Restoration Staff skill, or Combat Prayer activity show `N/A` instead of a failing `F` grade.
- **Scaled 4-Man vs 12-Man Healer Rubric:** Lowered 4-Man Healer targets to Major Courage 65%+, Minor Berserk 60%+, and Major Force 20%+ (keeping 12-Man Trial targets at 80% / 80% / 40%), mirrored in Next Pull coaching tips.
- **Group Tab Tracked Buffs Fix:** Persisted `groupBuffUnitEverSeen` and `groupBuffUnitMaxGapMs` in `CloneEncounterForPersistence` and added a `groupBuffUnitTimeMs > 0` fallback so saved fights show real per-player buff coverage instead of `"No tracked buffs observed yet"`.
- **140% UI Scale Polish:** Wrapped long `DEBUFF SOURCES & STAMINA` rows (`Minor Vulnerability`) onto a clean second indented line, increased Group/Col1 `Row2` height to prevent row-4 line folding, shortened empty tracked-buffs text, and displayed `"Radiating Regen"` in `SUPPORT BUFF UPTIMES` so nothing clips at 140% scale.
- **Radial vs Cone Coaching Wording:** Only directional cone buffs (`Combat Prayer`, `Minor Berserk`, `Minor Resolve`) suggest aiming/checking a cone; radial buffs such as `Major Force` and `Major Courage` now suggest tightening group stack/range.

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

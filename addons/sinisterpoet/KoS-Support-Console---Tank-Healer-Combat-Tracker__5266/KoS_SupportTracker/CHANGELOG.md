# KoS Support Console — Changelog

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

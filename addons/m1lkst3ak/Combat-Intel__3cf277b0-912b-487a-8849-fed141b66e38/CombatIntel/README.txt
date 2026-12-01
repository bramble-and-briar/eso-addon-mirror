COMBAT INTEL 0.2.0 | TRASH MAN ENTERPRISES
Experimental standalone PS5 DPS meter (English ability seed catalog).

Install/enable the CombatIntel folder in the usual ESO console add-on distribution workflow.
No mandatory dependencies. Optional LibAddonMenu-2.0, LibRadialMenu,
LibGroupCombatStats and LibSetDetection.
Do not replace or remove Dungeon Buddy: this has a different addon and saved-variable namespace.

USAGE
Play normally in a group. Meter begins on combat entry and freezes on exit.
A new encounter resets the meter. No combat history is saved; only HUD preferences.
You: personally observed damage-event DPS, including player pets when reported as such.
Other players: plain numeric DPS, derived from shared statistics or estimated from observable enemy HP loss; these are not necessarily actual combat logs.
--: no allocation evidence; not a claim of zero DPS.
Inferred estimates include ambiguous or fallback allocation. No separate residual row is displayed.
Observed enemy HP loss is tracked internally only.

/ci or /combatintel: settings. L1/R1 select; L2/R2 adjust; X apply; Circle close.
/ci show, /ci hide, /ci reset, /ci status, /ci x 200, /ci y 220, /ci scale 100.
Scale 50-200%. Independent settings menu, optional library panel and radial entry.

ESTIMATION METHOD
Read health from boss1-boss6 and reticleover; use AreUnitsEqual to avoid boss/reticle duplication.
Poll at 100 ms plus power updates; close windows after 350 ms of reconciliation latency.
Subtract matched personal hits once, using target identity where observed and unambiguous name matching otherwise.
Class fingerprints include all seven classes and a seed set of weapon/set aliases. Match observed group ability events to the unique base class when possible; explicit group source names and observed proc/channel clues can narrow candidates. Generic buff recipients are not presumed to be casters. Learned named ability ownership can help classify later signals in that fight; conflicting owners invalidate that fingerprint.
Persistent effect timestamps replace estimated durations when available; refreshes preserve prior intervals and fades truncate them. All remaining observed HP loss is allocated to eligible teammates using ability evidence first. When no reliable timing clue exists, use independent encounter evidence, compatible fresh shared rates when target coverage permits, and weak role priors (DPS 1, healer 0.4, tank 0.25). No fallback allocation is learned as direct ability evidence. With no eligible teammate, residual remains internal to avoid inflating personal damage. These are heuristics, NOT verified damage percentages.
Group ultimate resource drops are counted for diagnostics if the game exposes events; they are not used as automatic proof of damaging casts. Set/pet identification is limited to known observable signals; full independent pet ownership and all ability variants are not implemented.

LIMITATIONS
Enemy HP loss is not equivalent to damage when healing, shields, resets, overkill or unobserved targets are involved. Increases and max-health changes establish new baselines rather than negative damage. Boss/reticle aliases and same-name mobs are handled conservatively, but identity and timing can remain ambiguous. No unsupported groupXtarget tags or external libraries are needed. Untargeted trash not represented by a boss tag cannot be measured reliably. Subclassing, duplicate classes, unseen procs and missing event data can reduce accuracy; estimates are not authoritative. This build is for local research with consenting teammates; no export or named public rankings.

VALIDATION
Lua syntax checks and 12 engine scenarios (conservation, overlapping damage, personal subtraction, target isolation, refresh/fade, ambiguity, pulse reuse, duplicate class, capped subtraction and combat timing) passed. Mock ESO initialization, controller menu calls, position command, combat dispatch, boss/reticle deduplication and frozen combat time passed. These are simulations, not real console validation. The game may expose less information than the mock. Actual PS5 accuracy remains unknown.

0.1.1 - Optional shared combat data
Install/enable LibGroupCombatStats (which requires LibCombat and LibGroupBroadcast)
for incoming DPS/HPS/ultimate/skill-line data. Hodor Reflexes, Artaeum Group Tool
and other senders implementing its protocol are supported through that one API.
Optional LibSetDetection provides visible equipped-set fingerprints. No hidden-set
recovery. No third-party code bundled; no mandatory dependency. Combat Intel
registers an empty requested-stat list to listen without enabling outgoing sharing.
Other installed add-ons may independently enable sending through these libraries.

S = sender-reported DPS (rounded, sender's combat clock); ~ = local estimate.
Shared values replace estimated values, never add to them. HUD rows are mixed scope;
Observed HP/s is measured internally, not the sum of all rows. For total-damage
packets the first packet is a baseline, subsequent nondecreasing totals provide
conservative lower bounds (10,000 damage quantization). When a single target
has remained observable and personal hit matching is adequate, constrain the
remainder budget without altering raw health records. If the target scope changes,
heals, counters reset, packets go stale, or budgets conflict, fall back to estimates.
This is an experimental aggregate constraint, not proof that remote damage hit
that enemy. Boss-mode packets contain rates rather than total damage and are not
subtracted from HP. Fresh shared rates can gently adjust overlapping ability
weights in a continuously observed single-target fight; they are not exact hits. HPS is retained for session diagnostics only; meter remains DPS.
Skill line and set data are clues rather than guaranteed caster identity.
/ci shared reports connection status. /ci opens settings, Shared library stats toggle.

References: https://github.com/m00nyONE/LibGroupCombatStats (public API and source),
https://www.esoui.com/downloads/info3338-LibSetDetection.html (public set API).

0.1.3 - About & Responsible Use
Open the dedicated settings entry or type /ci about (alias /ci disclaimer).
X opens the notice; X or Circle returns to settings. Circle again closes settings.
The notice explains reconstruction uncertainty, intent, and responsible use.
No changes to the combat engine, HUD, library integration or saved variables.


v0.1.3: TV-readable HUD and settings typography, wider columns, taller rows. Combat engine unchanged.

0.1.4 - Duplicate class attribution: retain multiple eligible teammates instead of dropping the signal. Ambiguous evidence uses a conservative split, marked ≈; specific timing evidence takes precedence for the same ability family. Split estimates are not used for isolated damage learning. Shared readings still override local estimates. No console validation yet.

0.1.5 - Full residual allocation in group combat; weighted fallback, no residual HUD row, status reports fallback estimate instead. Estimates may include environmental damage and personal hits whose target was not resolved. Shared DPS remains sender-reported and is not overwritten.

0.1.6 - Clean HUD: DPS and encounter time, names, numeric DPS and bars only. Removed the footer and source prefixes. About and README retain accuracy limitations. Allocation and shared-data logic unchanged.


0.1.7: Floating borderless bars; Bronze, Slate and Ivory palettes. Auto/DPS/HPS modes in settings. Auto compares observed personal healing and damage with 15% hysteresis, preserving last-fight mode. HPS uses available healing events (hit minus reported overflow) and compatible fresh shared HPS; missing group healing is shown as --, not fabricated. PS5 event availability and layout require in-game testing.


0.1.8 - Replaced theme palettes with vibrant ESO class colors per row. Each player bar now uses their class color, You uses a bold orange highlight, and rows with missing evidence remain muted. Meter mode selection and transparent floating layout remain unchanged.

0.1.9 - White text, slim saturated class-colored progress bars beneath each row, transparent HUD, same class palette for self and teammates, labeled sample preview when no encounter exists. Removed redundant row-color menu entry; AUTO and shared stats defaults and combat logic unchanged.


0.2.0 - Persistent Enemy Intelligence (integrated into CombatIntel.lua and Engine.lua)
No new add-on, source module, mandatory dependency or HUD change. AUTO, DPS/HPS, shared
statistics, settings, and saved HUD position/scale are preserved.
Enemy registry: 128 slots per encounter, bounded 256 evicted-ID tombstones and 32 active
effect IDs per enemy. Discovered from outgoing NPC damage/casts, incoming hostile NPC casts
and attacks, and observable enemy debuffs (including non-damaging taunts/CC). No arbitrary
unit-ID health queries, chained group target tags or additional broadcasts.
Explicit effect-event ID/tag association is preferred. A delayed 100ms correlation window
may associate a unique name with a recent target event; identical-name candidates are not
merged. Recovered gaps require an explicit identity association at either endpoint.
Observed HP is checkpointed when a tag is lost. Reacquisition and confirmed target death
can add a closed off-target HP-depletion interval, minus per-ID personal damage. These
intervals are allocated using named group damage evidence where visible, then existing
weighted fallback. No training of ability damage estimates from gap recovery. Death events
are delayed up to 350ms for ordering and deduplicated. The cache stores observed HP ranges
by zone, dungeon difficulty, NPC name, rank, level and reaction, capped at 512 entries.
No cached maximum is treated as evidence that a never-observed enemy began at full HP.
Off-target gaps expire after 45s; changes in maximum HP/context, corroborated immunity
and effect fade signals, and major HP increases guard against resets. Marked enemies
receive retention priority where target markers are available; no new tracker UI.
/ci intel reports discovered enemies, occupied slots, explicit/correlated associations,
closed gaps, recovered net HP, deaths, reset indicators, marked enemies, cache hits and evictions.
LIMITATIONS: cached HP and net health loss are not exact damage; unseen mobs with no
reliable HP checkpoint cannot contribute a reconstructed HP budget. Event availability,
identity, timing, shields, healing, resets, and environmental damage affect estimates.
No new LibCombat aggregate integration or native broadcast protocol in this release.
VALIDATION 0.2.0: Lua 5.4 syntax checks; mocked combat scenarios covering live personal
subtraction, reacquisition and death conservation, duplicate deaths, duplicate names,
explicit bindings, incoming casts, non-damaging debuffs, bounded registry, weighted
allocation conservation and contextual HP cache. Actual PS5 behavior not tested.


0.2.1 - Persistent encounter evidence: stable enemy keys, bounded 4096-entry historical signal archive, named damage event matching, unknown named abilities, periodic tick evidence without DoT refresh, off-target debuff evidence, historical recovery using overlapping ability windows. /ci attrib shows named, live ability, historical and fallback allocation shares, per-player amounts and shared display status. These are internal HP-budget allocation estimates, not verified per-player damage; shared statistics and HUD unchanged.

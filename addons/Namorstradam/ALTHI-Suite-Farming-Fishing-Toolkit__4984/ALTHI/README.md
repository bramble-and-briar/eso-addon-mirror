# ALTHI Suite 2.2.1

AI disclosure: developed with OpenAI ChatGPT/Codex assistance for programming, documentation, translation drafts and custom wood/stone arrow artwork. Roman directs development, defines features and tests the addon in ESO. This is not a claim of an independent human code audit.

A personal farming toolkit for gathering, fishing, survey reports, refining, exploration and gold tracking. Authors: Althi & Roman (@namorstradam & @bakaroobanzai). Manifest API: 101051.

Quick start: see QUICKSTART_EN.txt or QUICKSTART_DE.txt in this folder.

## Installation and updating

Extract the single ALTHI folder into live/AddOns, so the manifest is live/AddOns/ALTHI/ALTHI.txt. Install one ALTHI edition at a time. Keep your existing SavedVariables: no reset is needed. For a backup, close ESO and copy your SavedVariables/ALTHI.lua; do not move or delete it. ALTHI and ALTHISavedVariables keep their existing internal names and storage version.

No mandatory libraries. Optional libraries are **LibAddonMenu-2.0** for ESO's addon settings panel (standalone settings also work) and **LibMapPins-1.0** for ALTHI resource/survey pins and map filters. Compatible minimaps can inherit map pins. Neither library is bundled. Use current compatible library releases; LibMapPins 10047 was the reference version.

Optional price/trade integrations: Awesome Guild Store, Tamriel Trade Centre, Arkadius' Trade Tools, Master Merchant and LibHistoire (v2 API, reference version 1105). These are independent optional features, not a required collection of addons. LibHistoire supplies available guild-sale history; it does not reconstruct unknown purchases. The manifest lists optional names only; integrations check the APIs they use at runtime.

## Gathering, fishing and refining

Track selected new resource finds, quantities and estimated material value. Existing stock is shown separately. Searchable material filters and profession switches also control ALTHI resource/survey pin visibility; the two map filters remain independent master choices. Repeated nearby observations are combined for compact display. Source hints describe possible origins, not proof of a personal find.

Session total time includes travel while running; active collection and fishing have separate clocks. Pause/Resume and Resume on find control session behavior. Session yield combines remaining collected material and observed refining output without counting consumed inputs twice. Refining statistics include current and lifetime results.

Fishing has catches, bait and filleting statistics including Perfect Roe. An optional visual/sound bite notice draws attention to a bite. Casting and reeling remain manual. Optional bait selection and player-started sequential filleting use supported native interactions and respect restrictions.

## Field diary and recording

Open the parchment field diary with the book icon, `/althi diary`, or settings. Seven side bookmarks cover six professions and special materials. Raw resource tiers are grouped as wood, ore, jewelry raw material, fibres and leather. Measured housing, alchemy, runes, style/trait and supported rare materials remain individually selectable. Search, paging and up to three personally measured areas keep the list compact.

Enable **Recording** in the main header for ordinary farming. Its clock sits on the right of the session-time row, including minimized view. The existing sample history is retained across days and reloads. The displayed recording round starts at zero after off/on or reload.

The first minute without a confirmed farming find is counted; then recording automatically pauses. A new validated node, animal, insect or world-material find resumes it only while recording is enabled. Explicit Off stays off. Ordinary collection continues independently. This heuristic also excludes long searches without a find; it is not automatic proof of being away.

Surveys are excluded from ordinary area yields and recognized survey harvests stop diary recording. Switch recording off before survey trips for clean data. Menus, loading, fishing, processing and existing pause exclusions do not contribute diary time. Old quantities without matching times are not retroactively converted into rates.

Orange means provisional; green means at least 30 measured minutes and 10 gathering interactions in that area. These are observation thresholds, not statistical confidence guarantees. Rare drops can remain highly variable. Tooltips show a single best recorded area; the diary shows up to three. A short chat notice marks a newly reached area threshold.

## Survey overview and individual survey value

The independent survey overview groups carried opened maps by area, tracks bank snapshots and unidentified envelopes, and offers manually requested native map/travel actions. Paid recall can ask for confirmation and checks carried gold. Opening envelopes requires player action. No automatic invitation or movement is performed.

Assign **Start / finish survey** in ESO Controls, or use `/althi surveyvalue`. Start before harvesting; the movable control begins at 0/6 and detects the profession from confirmed survey-node evidence. Harvest the six survey nodes, then press the same key to confirm. Several material messages from one node count as one interaction. Ordinary nodes and different survey professions do not enter that result. Discard abandons only the pending sample; reload discards an unconfirmed sample. Completed results persist per megaserver/profession.

Each result stores material quantities, completion-time gross unit prices, source labels and total material value. `/althi surveystats` prints category counts, fully valued counts, total and average. Missing-price partial results are explicitly marked and excluded from mean/min/max. NPC fallback values follow ALTHI's existing pricing rules.

Unidentified envelopes and opened maps share the same personal profession mean/minimum/maximum in keyboard item tooltips. Concrete trading-house purchase offers additionally show actual offer price per report and **estimated profit before fees = personal historical mean minus offer stack price / stack count**. Green/red distinguishes positive/negative estimates. No automatic purchase, guaranteed profit, purchase matching or historical repricing. Inventory links without an offer price show only the survey statistics.

## Personal way arrows

Place and orient your own flat wood/stone arrow markers using optional keybindings or `/althi way`. Choose Stone, Wood or Random for new markers; random styles stay assigned after reload. Adjust opacity separately from window opacity. Native world UI renders personal markers outside dungeons; there are no added 3D models, terrain edits, movement controls or automatic route recording.

Markers persist per megaserver/area with height; nearby points are updated instead of blindly duplicated. Up to 200 stored markers per area, with at most 24 nearby markers displayed within 100 m. The bounded display ticker stops when disabled/loading. Slopes can clip a flat arrow; native rendering limits apply. The system is intended as occasional farm-route guidance.

## Gold and Live balance

The Gold overview includes account/character balances, bank and mail snapshots, guild sales/purchases and selectable periods including current/previous trading week. Other characters' balances are last seen values. Mail notification alone does not prove gold is attached. Available guild history may be delayed or incomplete.

The **Live balance** is included in this release. It is a separate, explicitly started farming-cost experiment: select/import recorded expenses, track gathered material value and running time, and compare estimated yield with those expenses. It is independent of the collection-session reset and actual currency bookkeeping. Estimated break-even means material value has covered costs; it does not mean those materials have actually sold. Costs incurred while running and current filter/price choices affect the result. Reset controls use their respective confirmations.

## Pricing, language and controls

Optional gross-price priority: custom ALTHI price → AGS last own listing price → TTC recommendation/average → ATT sales → MM sales → NPC value. Estimates are not guaranteed proceeds. The optional trader deduction applies to normal material estimates; single-survey statistics deliberately use gross value before fees. Actual gold bookkeeping records real currency movements separately.

German, English, French, Spanish, Russian, Simplified Chinese and Japanese are bundled; no language packs needed. Beyond German/English, translations are drafts and corrections are welcome. UI language can be selected independently; native item and zone names follow the ESO client.

`/althi` opens the suite; `/althi settings` opens settings, `/althi catalog` the material filter, `/althi home` restores window position and `/althi version` reports version/API/languages. `/althi farm on` or `off` controls diary recording. `/althi diary`, `/althi surveyvalue`, `/althi surveystats` and `/althi way` access the new features. All optional keybindings start unassigned; existing bindings and selections are preserved.

Windows offer resize, opacity and compact views. An optional character-specific fold state lets alternate characters stay minimized while the main character stays open; measurements and material history remain shared. Close the diary with Close or X; Escape remains unreliable in some client situations.

For issues include `/althi version`, client/UI language, steps and any Lua error. See KNOWN_ISSUES.md, AUTHORS.md, MATERIALQUELLEN.md and KATALOG_QUELLEN.md for limits and acknowledgements. Original ALTHI content follows LICENSE.txt; third-party rights remain with their owners.

Optional library pages:
LibAddonMenu: https://www.esoui.com/downloads/info7-LibAddonMenu.html
LibMapPins: https://www.esoui.com/downloads/info563-LibMapPins.html

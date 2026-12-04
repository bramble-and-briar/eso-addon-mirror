# ALTHI Suite 2.2.2 — Clarity & Comfort

AI disclosure: OpenAI ChatGPT/Codex assisted programming, documentation, translation drafts and custom artwork. Roman directs development, defines features and tests ALTHI in ESO. This does not claim an independent human code audit.

**Required library: LibCustomMenu (7.3.0 / AddOnVersion 730 or later). Install it separately, for example through Minion.** It separates addon menu controls from native controls used by protected inventory actions. The library is not bundled.

ALTHI combines gathering, fishing, surveys, refining, personal observations and gold tracking. Authors: Althi & Roman (@namorstradam & @bakaroobanzai). Manifest API 101051. Quick start: QUICKSTART_EN.txt / QUICKSTART_DE.txt.

## Installation and updates

Extract the ALTHI folder to live/AddOns so the manifest is live/AddOns/ALTHI/ALTHI.txt. Replace the previous ALTHI edition, enable LibCustomMenu, then reload the UI or restart ESO. No SavedVariables reset is needed. Keep existing filters, bindings and statistics. SavedVariables version remains 1. To back up data, close ESO and copy the existing file; do not move or delete it.

Optional integrations remain separate: LibAddonMenu-2.0 for the ESO addon-settings panel, LibMapPins-1.0 for observation pins and map filters, LibHistoire v2 for available guild-sale history, and Awesome Guild Store / Tamriel Trade Centre / Arkadius' Trade Tools / Master Merchant for supported pricing and trading data. These are not a required bundle. Standalone ALTHI settings work without LibAddonMenu. No third-party library is bundled.

## Inventory prices and sources

Keyboard backpack and craft bag show two stack totals: the NPC value in white and one trade value with a short source. Trade prices use the same selected source as ALTHI's overview and material tooltip. Manual prices and own AGS listing data are distinct from externally estimated prices and confirmed own sales. An AGS listing is not proof of a completed sale.

Newly observed own guild sales can confirm the corresponding item/unit price. A changed offer stays unconfirmed until that price is actually observed sold. Historical Gold imports do not retrospectively confirm prices. Item tooltips can show the last observed confirmed sale and its age. Missing history is not proof that no sale occurred.

Guild trader On displays trade estimates after the configured 7% deduction; Off displays them before fees. This applies consistently to inventory trade values, survey values and profit estimates. The NPC comparison, actual cash movements and survey purchase price are not reduced by this switch. Stored gross survey samples remain unchanged.

Choose Sort by: ALTHI price / NPC price above the keyboard list headers. The active value choice is green. Click the native Value header to reverse direction. Sorts use stack totals, not unit prices or historical minimum/maximum. Missing trade values come last; native Name sorting and filters remain available.

Right-click a supported item and choose ALTHI price to chat. A short localized draft starting with “Althi says:” includes unit price, source/confirmation and fee basis. It is not sent automatically; press Enter yourself. Plain item names use the sender's client language and are not automatically translated for recipients.

## Clearer settings

Seven collapsible groups organize General settings, Price sources, Fishing, Lifetime statistics, Gold overview, Cartography and personal markers, and Field diary. General includes shortcuts to the diary and original ESO keybindings. ESO's original binding/conflict behavior remains. The overview hides in ESO menus. Fishing groups bait selection and bite notifications; its lifetime display omits the bait-consumption total while session counts and stored statistics are retained.

True first installations can optionally import available own guild sales for the last 30 days after choosing a language. Import now or later; the manual button remains under Gold overview. LibHistoire must be available and ready. Import supplements trading statistics, not wallet balances or historical price confirmation. Existing installations are not prompted again.

## Gathering, fishing and refining

Track selected new finds, quantities and estimated material values separately from existing stock. Total session time includes travel while running; active gathering and fishing have separate clocks. Pause/Resume and Resume on find control progress. Refining has current/lifetime results; session yield avoids counting consumed inputs twice alongside observed outputs.

Fishing includes catches, bait, filleting and Perfect Roe. Optional visual/audio bite alerts and bait selection assist the player; casting and reeling remain manual. Sequential filleting is explicitly player-started and respects native restrictions. Source hints describe possible origins, not proof of a personal find.

## Field diary and map

Open the parchment diary through its book icon, settings or /althi diary. Six profession bookmarks and special materials support search, grouped raw tiers and up to three personally measured areas. Recording must be enabled; its clock pauses after a minute without a validated find and resumes on suitable new finds. Explicit Off stays off. Surveys, fishing and processing are separate from ordinary area yields. Observed rates are personal samples, not guaranteed spawns or future yields.

Optional LibMapPins displays resource and survey observations. Resource/survey master filters are joined by six profession filters: Alchemy, Clothing, Woodworking, Enchanting, Blacksmithing and Jewelry crafting. Survey locations use native profession icons on dark gold-edged plaques. Existing visit/material tooltips remain. Compatible minimaps may inherit these pins; Roman verified visibility on his setup, not every minimap. Only personally recorded locations are supplied; there is no complete external node database.

## Survey overview and capture

The independent survey overview groups known maps by area and shows bank snapshots and unopened envelopes. Open all processes unidentified reports for selected professions in the backpack, sequentially and subject to native safeguards. Map/travel requests remain player-triggered and are revalidated; paid recall can require confirmation.

Automatic value capture is enabled by default and can be turned off in General or the capture panel. It recognizes confirmed survey-node receipts, counts six interactions and saves the completed material-value sample before becoming ready for the next report. Ordinary resources do not enter that survey sample. The capture panel is part of the survey overview and can be collapsed independently. Its compact display keeps profession/status and material value visible. Discard abandons the current draft; completed history remains.

Manual capture remains available with Automatic off through Start/finish survey or /althi surveyvalue. Category averages, measured minimum/maximum and sample counts are personal observations. Completed samples retain gross material quantities/prices from capture time; later market changes do not reprice old samples. Incomplete valuations are excluded from the fully valued mean. Merchant report tooltips show the same profession statistics for unopened and revealed reports and compare actual offer price per report with the estimated yield. Profit is an estimate, not a sale guarantee.

## Personal markers and Gold

Open the horizontal marker build menu from the overview. Choose wood/stone arrows, wooden signs, cairns, and fishing/treasure/thieves signs. These are personal markings, not automatic detection of fish, treasure or theft opportunities. Upright signs use ten close texture layers for apparent depth; ground arrows remain flat. Opacity, build-menu background transparency and optional contact shadow are configurable. The shadow is decorative, not a dynamic game-light shadow. Placement orientation and height can be adjusted; existing marks persist. World markers are hidden in dungeons. Markers are not shared with group members.

Gold tracks account/character snapshots, income, expenses, available sales history and optional mail notifications. Other characters show their last recorded balances. Bank transfers are not income. Live balance is an explicitly started material-value/expense comparison; estimated break-even is not proof that materials sold. Trading periods and historical imports do not alter real wallet balances.

## Languages, credits and help

German, English, French, Spanish, Russian, Simplified Chinese and Japanese are bundled. German/English are maintained; other translations are drafts and may fall back to English. Native item/area names follow the ESO client language. See AUTHORS.md, LICENSE.txt and KNOWN_ISSUES.md for credits, rights and limitations.

For reports provide /althi version, exact steps, client language and error text. Roman reported extensive playtesting of the source version, including inventory pricing, confirmations, chat drafts, bank deposits, the corrected Destroy workflow and map/minimap visibility. Local tests supplement those reports; they do not prove every addon combination or controller layout.

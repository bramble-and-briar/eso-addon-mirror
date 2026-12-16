AI disclosure: OpenAI ChatGPT/Codex assisted programming, documentation, translation drafts and original artwork. Roman directs development and performs ESO playtests. No independent human code audit is claimed.

Required: LibCustomMenu 7.3.0 / AddOnVersion 730 or later. Install it separately, for example through Minion. No third-party libraries are bundled.

# ALTHI Suite – Gather, Craft & Trade 2.3.0

Gather materials, compare crafting costs and keep track of trade values in one suite. Includes gathering and fishing statistics, surveys, refining, personal markers, a field diary, gold tracking, and a furniture/food recipe catalogue.

## New in 2.3.0
- Furniture and recipe catalogue: categories, search, quality colors, recorded character knowledge, copyable item names, scrollable lists and adjustable column widths.
- Food and drink filters: combine maximum attributes, recovery and special effects. All selected effects must be present. Strongest-effect sorting compares selected maximum attributes first, recovery at ties; unlike bonuses are not added into a made-up overall score.
- Material tables in the catalogue and supported crafting, backpack and guild-store tooltips: required/owned quantities, missing-material purchase costs, estimated item prices and balance. Current character crafting output is included for food/drinks.
- Own-price/market-price views, recorded own item sales over seven days and available provider sale/listing counts. Own collection starts when this feature records evidence; provider periods can be unknown. A listing is not a completed sale.
- Survey pins are restricted to matching identified reports in the backpack. Optional LibTreasure supplies known positions before a personal visit. Static profession badges use a red circular border; no animation.
- Removed the development-only stock simulation switch; calculations always use actual recorded stock.
- Compact inventory ALTHI/NPC price selectors, improved catalogue input handling and faster recipe-result lookup. Automatic catalogue cursor switching has been removed; use ESO's normal cursor key.
- Optional support link beside the author credit. Clicking opens ESO's normal external-link confirmation for https://ko-fi.com/namorstradam . All features remain available without a donation.

## Getting started
Replace the existing ALTHI addon folder; keep SavedVariables. Do not install private and public ALTHI editions together. Enable LibCustomMenu and restart ESO or reload the UI. Folder, commands and SavedVariables identity remain ALTHI / ALTHarvestItems / ALTHISavedVariables; schema remains 1.

Use /althi settings for settings and original ESO keybindings. Open the catalogue via its furniture icon or /althi recipes. Use your normal ESO cursor-mode key to operate it. The catalogue can be moved, resized, minimized and made more/less opaque. Its effect picker is a separate movable window with Reset.

## Optional integrations
- LibCharacterKnowledge: required for the catalogue's plan/recipe list and recorded character knowledge, not for the rest of the suite. Log into characters to update their records; unknown on recorded characters is not proof that every account character was checked.
- LibFurnitureCatalogue: supported documented plan origins and available vendor/container currency costs. No complete source coverage is promised; missing data remains unknown.
- LibMapPins-1.0: map pins and filters. LibTreasure: known survey positions. Both are needed for library-supplied survey pins. No MapPins database is copied. Treasure-map pins are not included.
- LibAddonMenu-2.0: ESO addon-settings integration; standalone settings remain available without it.
- Tamriel Trade Centre, Arkadius' Trade Tools, Master Merchant, Awesome Guild Store and LibHistoire: supported price, own-offer and history data when available and enabled. TTC price data must be kept up to date using its own installation/update procedure.

## Reading the numbers
Need shows required/owned quantities, with sufficient stock green and shortages red. Purchase and Total costs show only missing materials, so a fully owned ingredient can cost zero here. Available stock covers the current character's backpack, bank and craft bag on the current server; it does not aggregate other-character bags or house storage.

Item price identifies its source and whether it is a sale average or listing estimate. A plan's own market price is separate from the crafted result. In market mode, available TTC sales averages are preferred for result values; listing estimates and supported providers can be fallbacks. Material purchases use external acquisition estimates rather than your own discounted selling prices.

Balance = estimated value of the complete crafting output, less missing-material purchases and, when enabled, the configured 7% guild-trader deduction. BEFORE fees still includes the fee amount; AFTER fees subtracts it. Existing materials are consumed too: balance is a cash comparison, not full economic profit. Material/item goods values and the value comparison help compare what is being consumed with what is being made. No price or sale is guaranteed.

## Other suite features
The inventory displays NPC and trade stack totals; active ALTHI/NPC sorting is selected beside native headers or at the footer when space is tight. Native Value changes direction. Price-to-chat creates a draft; you send it yourself. Manual prices, own AGS offers, confirmed sales and external estimates are distinct.

Gathering records validated finds rather than transfers. The diary separates ordinary area yields from survey samples. Survey capture uses recognized interactions and loot; six recognized nodes can complete a sample. Fishing casts/reels remain manual; filleting is explicitly started by button/keybinding. Ordinary provisioning no longer produces the passive filleting timeout warning. Gold includes account/character snapshots and supported trading history; transfers do not become income. Personal world markers are UI projections, hidden in dungeons.

## Languages and support
German, English, French, Spanish, Russian, Simplified Chinese and Japanese UI texts are bundled. Other than German/English, translations are drafts. Numeric food-effect extraction currently supports German and English native descriptions; do not assume complete effect classification in other client languages. Native item names follow the ESO client; the suite's chosen language can differ.

For reports include /althi version, exact steps, client and addon language, error text and relevant addon combinations. See KNOWN_ISSUES.md, AUTHORS.md and LICENSE.txt. Authors: Althi & Roman (@namorstradam & @bakaroobanzai).

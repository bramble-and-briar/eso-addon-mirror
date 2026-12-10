# APH-Broker (Guild Trader Auto List)

*Lists Items from your backpack at a guild trader for you, priced from your price add-on/library. You see every stack, price and fee first, and nothing is listed until you say yes.*

## Dependencies

Requires **[LibAPH](https://www.esoui.com/downloads/info4917-LibAPH.html)** (shared helper library, hard dependency) and **[LibPrice](https://www.esoui.com/downloads/info2204-LibPrice.html)** (fallback prices for Auto List, hard dependency).

Optionals for additional features:
- **[LibAddonMenu-2.0](https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html):** required for the PC Settings Menu.
- **[LibHarvensAddonSettings](https://www.esoui.com/downloads/info584-LibHarvensAddonSettings.html):** required for the Console Settings Menu.
- **[Tamriel Trade Centre](https://www.esoui.com/downloads/info1245-TamrielTradeCentre.html):** prices for Auto List at guild traders (PC).
- **[LibEsoHubPrices](https://www.esoui.com/downloads/info4095.html):** prices for Auto List at guild traders (PC).
- **TSC Price Fetcher 2:** prices for Auto List at guild traders (console).
- **[LibHistoire](https://www.esoui.com/downloads/info2817-LibHistoire-GuildHistory.html):** your guilds' sales as fallback prices for Auto List.

Without the settings libraries, Auto List still works with the settings you have.

## What it does

On a guild trader's sell screen, **Auto List** lists your backpack at the average price from your price add-on: Tamriel Trade Centre or LibEsoHubPrices on PC, TSC Price Fetcher 2 on console. On PC, **Prices from** picks the source and **Price data** picks sale or listing averages. You see every stack, its price and the fees before anything is listed.

When your price add-on has no price for an item, Auto List tries LibPrice, then your guilds' sales from the last 30 days in LibHistoire, then the merchant price plus **Merchant price markup (%)** (100% by default). A yellow line in the confirmation says how many stacks used a fallback and where their prices came from.

- The most valuable stacks go first, as far as your free slots and gold for fees allow. Fees you can't pay turn red.
- **Lowest listing price (gold)** skips stacks worth less than that (1,000 by default; 0 lists everything).
- Locked items, items that can't be sold and items with no price stay in your bag.
- To skip an item, right-click it on the Sell tab and pick **Skip in Auto List** (PC), or click the right stick on it with a controller. Do it again to include it. **Clear skipped items** empties the list.
- It stops when the slots run out, a fee can't be paid, the store closes or you switch guilds, then tells you what it listed.
- Untick **Offer Auto List at guild traders** to hide the key.

## Slash Commands

- `/aphbroker`: opens the settings (PC, with LibAddonMenu-2.0).

> [!WARNING]
> **Console Testing Notes:** This addon was developed and tested on **PC / Steam Deck** *(using Force Console Flow for console testing)*.

## License

Copyright © 2026 @APHONlC. All rights reserved. See LICENSE.md

> This add-on is not created by, affiliated with, or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

For permissions or inquiries, contact @APHONlC on ESOUI.

## Credits

I would like to thank the following, for providing resources and their awesome projects:

- [ESOUI Wiki](https://wiki.esoui.com/Main_Page)
- [@sirinsidiator](https://github.com/esoui/esoui)
- [@Flat-Badger-1971](https://www.esoui.com/downloads/info4074-ESOluaAPIintellisenseforVisualStudioCode.html)
- [@Baertram](https://www.esoui.com/downloads/info2601.html) <sub>*(Mer Torchbug - Fixed and Improved "Variable inspector/Scripts/Events/and more")*</sub>
- [@sirinsidiator & @Seerah](https://www.esoui.com/downloads/info7.html) <sub>*(LibAddonMenu-2.0)*</sub>
- [@Harven & @votan](https://www.esoui.com/downloads/info584.html) <sub>*(LibHarvensAddonSettings)*</sub>
- [@cyxui](https://www.esoui.com/downloads/info1245.html) <sub>*(Tamriel Trade Centre)*</sub>
- [@Solinur](https://www.esoui.com/downloads/info4095.html) <sub>*(LibEsoHubPrices)*</sub>
- BesideMyself & SavageTSC <sub>*(TSC Price Fetcher 2)*</sub>
- [@ziggr & @Sharlikran](https://www.esoui.com/downloads/info2204.html) <sub>*(LibPrice)*</sub>
- [@sirinsidiator](https://www.esoui.com/downloads/info2817.html) <sub>*(LibHistoire)*</sub>

Requested By:
- @AHB182
- @HeyIt'sAmber

**Testers & Suggestions:**

<!-- TESTERS:START -->
- @Drakius192
- @AHB182
- @HeyIt'sAmber
<!-- TESTERS:END -->

**Check out my other addons/projects:**

- [Auto Lua Memory Cleaner](https://www.esoui.com/downloads/fileinfo.php?id=4388#info)
- [Permanent Memento](https://www.esoui.com/downloads/fileinfo.php?id=4116#info)
- [Tamriel Trade Center, HarvestMap, ESO-Hub, ESOUI Auto-Updater](https://www.esoui.com/downloads/fileinfo.php?id=3249#info) <sub>*(Linux, macOS, SteamDeck, & Windows)*</sub>
- [APH Search](https://www.esoui.com/downloads/fileinfo.php?id=4965#info)
- [APH-On Manager](https://www.esoui.com/downloads/fileinfo.php?id=4964#info)
- [APH Profiler](https://www.esoui.com/downloads/fileinfo.php?id=4963#info)
- [APH FPS Graph](https://www.esoui.com/downloads/fileinfo.php?id=4962#info)
- [APH CodeRunner](https://www.esoui.com/downloads/fileinfo.php?id=4961#info)
- [Character Bound Item Hider](https://www.esoui.com/downloads/fileinfo.php?id=4922#info)
- [One APH a Time](https://www.esoui.com/downloads/fileinfo.php?id=4923#info)
- [ALC Benchmark](https://www.esoui.com/downloads/fileinfo.php?id=4960#info)
- [LibAPH](https://www.esoui.com/downloads/fileinfo.php?id=4917#info)

If you like the addon and are considering donating, here's a link. Thank you!

[![Buy Me A Coffee](https://img.shields.io/badge/Support-Buy%20Me%20A%20Coffee-FFDD00?style=flat&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/aph0nlc)

### Bug Reports

If you encounter any issues, please submit a report [here](https://www.esoui.com/portal.php?id=360&a=listbugs)

For feature requests, please submit them [here](https://www.esoui.com/portal.php?id=360&a=listfeatures)

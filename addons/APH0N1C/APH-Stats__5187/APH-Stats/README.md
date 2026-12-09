<div align="center">

# APH-Stats

*Stats, activities and alts for all your characters, right on the Character screen.*

![Version](https://img.shields.io/badge/version-2026.12.09.01.04-9CD04C?style=flat-square)
![ESO API](https://img.shields.io/badge/ESO%20API-101051%20%7C%20101052-00FFFF?style=flat-square)
![License](https://img.shields.io/badge/license-All%20Rights%20Reserved-fa9c1b?style=flat-square)
![Platform](https://img.shields.io/badge/platform-PC%20%7C%20Xbox%20%7C%20PlayStation-FF69B4?style=flat-square)

</div>

> [!WARNING]
> **Console Testing Notes:** This addon was developed and tested on **PC / Steam Deck** *(using Force Console Flow for console testing)*.

## Dependencies

Requires **[LibAPH](https://www.esoui.com/downloads/info4917-LibAPH.html)** (shared helper library, hard dependency).

Optionals for additional features:
- **[LibAddonMenu-2.0](https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html):** required for the PC Settings Menu.
- **[LibHarvensAddonSettings](https://www.esoui.com/downloads/info584-LibHarvensAddonSettings.html):** required for the Console Settings Menu.
- **[LibQuestData](https://www.esoui.com/downloads/info2625-LibQuestData.html):** marks other zones' quest givers before your first accept.

Without them, the Character screen section, the window, the gamepad panel and `/aphstats` still work.

## Features

- **16 views** switched by a row of icon buttons: Character, Champion Points, Currencies, Cosmetics, Collection, Crafting, Storage, Achievements and Lore, Activities, Antiquities, Tribute/Scribing/Armory, Companion, Housing, Justice, Social and Alts
- **Three places to see them:** a section under Riding Skill on the Character screen, side panels beside it, and a window you can drag and resize (`/aphstats`, a keybind, or the button under Advanced Stats)
- **Gamepad and console:** a panel beside the main menu, with bumpers to change category, the RIGHT ANALOG STICK to scroll, and each menu entry opening its own category
- **Activities:** Golden Pursuits, events, Endeavors, daily bonuses, daily quests, weekly trials, zone dailies, repeatable quests and Tamriel Tomes, with daily caps and reset timers
- **Auto claim** Tome points and Golden Pursuit rewards (on by default)
- **Click a row to go there:** leads, quest givers, crafting stations, refuges, stables, skyshards, trials and houses get a map mark and the closest wayshrine; dungeon, battleground and Tribute bonuses queue you
- **Stat sources:** hover a stat on the Character screen or in Advanced Stats to see its base and every source, with trigger bonuses in blue
- **Research and hirelings:** research bars, research and hireling passives, and waiting hireling mail
- **Alts:** research, hirelings, mount training and skyshards left across all your characters, plus a character picker on every tab
- **Lists:** foldable, sortable sections; finished entries hide; counts turn orange near a limit and red when full
- **Challenge Difficulty** stays one click away at the top of Activities

On console, `/aphstats` and the window are left out, and the panel beside the main menu takes their place.

## License

Copyright © 2026 @APHONlC. All rights reserved. See LICENSE.md

> [!NOTE]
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

Sources for the Activities tab:
- [Arzyel ESO Daily Routine](https://arzyelbuilds.com/eso-daily-routine-guide/)
- [UESP Online:Trials](https://en.m.uesp.net/wiki/Online:Trials)
- [UESP Online:Daily Quests](https://en.uesp.net/wiki/Online:Daily_Quests)
- [UESP Online:Crafting Writs](https://en.uesp.net/wiki/Online:Crafting_Writs)
- [UESP Online:Undaunted Pledges](https://en.uesp.net/wiki/Online:Undaunted_Pledges)
- [UESP Online:Battlemaster Rivyn](https://en.uesp.net/wiki/Online:Battlemaster_Rivyn)
- [UESP Dragonguard Supply Chest](https://en.m.uesp.net/wiki/Online:Dragonguard_Supply_Chest)
- [Dragonguard Supply Cache](https://elderscrollsonline.wiki.fextralife.com/Dragonguard+Supply+Cache)
- [ESO-Hub Southern Elsweyr dailies](https://eso-hub.com/en/guides/zone-dailies/southern-elsweyr-dailies)
- [Fextralife All Daily Quests Guide](https://elderscrollsonline.wiki.fextralife.com/All+Daily+Quests+Guide)
- [Northern Elsweyr Defense Force Cache](https://elderscrollsonline.wiki.fextralife.com/Northern+Elsweyr+Defense+Force+Cache)
- [Senchal Reward Chest](https://elderscrollsonline.wiki.fextralife.com/Senchal+Reward+Chest)
- [Elsweyr Daily Merit Coffer](https://elderscrollsonline.wiki.fextralife.com/Elsweyr+Daily+Merit+Coffer)
- [Elsweyr Dragon Hunter's Coffer](https://elderscrollsonline.wiki.fextralife.com/Elsweyr+Dragon+Hunter's+Coffer)
- [UESP Online:Tales of Tribute](https://en.uesp.net/wiki/Online:Tales_of_Tribute)
- [UESP Online:Patrons](https://en.uesp.net/wiki/Online:Patrons)
- [UESP Online:Shadowy Supplier](https://en.uesp.net/wiki/Online:Shadowy_Supplier)
- [UESP Online:Clemency](https://en.uesp.net/wiki/Online:Clemency)
- [UESP Online:Golden Pursuits](https://content1.uesp.net/wiki/Online:Golden_Pursuits)
- [ESO-Hub Endeavors guide](https://eso-hub.com/en/guides/endeavors-earn-free-rewards)
- ESO forums, daily chests: [a daily chest opens once a day per account](https://forums.elderscrollsonline.com/en/discussion/comment/3977647), [reply on the Dragonguard Supply Chest](https://forums.elderscrollsonline.com/en/discussion/comment/6486758/)

Sources for hirelings and research passives:
- [UESP Online:Hirelings](https://en.uesp.net/wiki/Online:Hirelings)
- [UESP Online:Mail](https://en.uesp.net/wiki/Online:Mail)
- [UESP Online:Metallurgy](https://en.uesp.net/wiki/Online:Metallurgy)
- [UESP Online:Stitching](https://en.uesp.net/wiki/Online:Stitching)
- [UESP Online:Carpentry](https://en.uesp.net/wiki/Online:Carpentry)
- [UESP Online:Lapidary Research](https://en.uesp.net/wiki/Online:Lapidary_Research)
- [UESP Online:Miner Hireling](https://en.uesp.net/wiki/Online:Miner_Hireling)
- [UESP Online:Outfitter Hireling](https://en.uesp.net/wiki/Online:Outfitter_Hireling)
- [UESP Online:Lumberjack Hireling](https://en.uesp.net/wiki/Online:Lumberjack_Hireling)
- [UESP Online:Hireling (Enchanting)](https://en.uesp.net/wiki/Online:Hireling_(Enchanting))
- [UESP Online:Hireling (Provisioning)](https://en.uesp.net/wiki/Online:Hireling_(Provisioning))
- ESO forums, hireling mail: [Hireling Email Question Possible Bug](https://forums.elderscrollsonline.com/en/discussion/comment/1287797), [Receive by ingame mail hireling items with one character](https://forums.elderscrollsonline.com/en/discussion/588287/receive-by-ingame-mail-hireling-items-with-one-character), [crafting mats sent to bank alts](https://forums.elderscrollsonline.com/en/discussion/600964/crafting-mats-sent-to-bank-alts)

Sources for the Housing and Social limits:
- [UESP Online:Furnishings](https://en.uesp.net/wiki/Online:Furnishings)
- [ESO-Hub: housing slots in Update 49](https://eso-hub.com/en/news/eso-housing-slots-increase-up-to-900-in-update-49) <sub>*(search summary only, the page itself returned 403)*</sub>
- ESO forums, friends list limit: [first thread](https://forums.elderscrollsonline.com/en/discussion/408354), [reply in a second thread](https://forums.elderscrollsonline.com/en/discussion/comment/5074039/), [reply in a third thread](https://forums.elderscrollsonline.com/en/discussion/comment/7055843), [fourth thread](https://forums.elderscrollsonline.com/en/discussion/492282)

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

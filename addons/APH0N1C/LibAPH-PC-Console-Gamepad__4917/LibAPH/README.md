<div align="center">

# LibAPH

*Helper library for my addons.*

![Version](https://img.shields.io/badge/version-2026.12.09.01.04-9CD04C?style=flat-square)
![ESO API](https://img.shields.io/badge/ESO%20API-101051%20%7C%20101052-00FFFF?style=flat-square)
![License](https://img.shields.io/badge/license-All%20Rights%20Reserved-fa9c1b?style=flat-square)
![Platform](https://img.shields.io/badge/platform-PC%20%7C%20Xbox%20%7C%20PlayStation-FF69B4?style=flat-square)

</div>

Everyday helper code my add-ons share, kept in one place so none of them has to carry its own copy. Any functions are subject to change.

## Dependencies

Optionals for additional features:
- **[LibAddonMenu-2.0](https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html):** its panels show in the Add-On Settings entry on PC in gamepad mode, and its add-on list gets Search all settings and Recently changed at the top. LibAPH's own settings panel uses it on PC.
- **[LibHarvensAddonSettings](https://www.esoui.com/downloads/info584-LibHarvensAddonSettings.html):** so do its panels; on console its add-on list gets Search all settings and Recently changed at the top. LibAPH's own settings panel uses it on console.

## Features

- **Window & Theme** - resizable status/scroll-list windows with a shared flat theme
- **Console Support** - right-stick window drag/resize, console text-entry and picker dialogs
- **Context Menu & Search Bar** - multi-level context menu, movable expanding search bar, key-hint icons
- **Module Manager** - soft-disables individual add-on files and rebuilds the Client Info file list
- **Wizard Helper** - schedules a first-run setup wizard, auto-unloads once completed
- **Messaging & Dialogs** - chained/window-hiding dialogs, safe CSAs, a chat logger
- **Player State** - crafting/interacting/menu busy checks, movement and teleport trackers
- **SavedVariables** - disk-usage reporting, throttled priority saves, unused-SV cleanup
- **Library & Version Checks** - checks an optional library's version and builds a shared warning message
- **Bug Reporting** - a shared `/xxxbugreport` popup format used by every add-on
- **QR Codes** - shows any text as a QR code in its own window, in parts when it's long; bug report boxes get a QR Code button
- **Activity Triggers** - a shared table of "is the player doing X" checks
- **Scheduler** - spreads work across frames within a time budget, loops and sorting across frames, staged add-on init
- **Memory Cleanup** - the Auto Lua Memory Cleaner cleanup methods for any add-on, shown in Auto Lua Memory Cleaner when it is installed, plus a console hook for the game's Low Add-On memory warning so any add-on can free memory before the game disables add-ons
- **Saved Records** - packs long number lists for SavedVariables, rounds results and seals them so edits show
- **Build Hashes** - `/libaphhash` shows the release build hash of every add-on that reports one, and the SHA-256 of each of its files
- **Bug Report** - `/libaphbugreport` opens LibAPH's own bug report popup
- **Kept Key Bindings** - keeps changed key bindings as defaults in an add-on's own save, so they stop counting toward the game's limit
- **Status Line** - a one-line text overlay at the top right of the screen, and label text that is only set when it changes
- **Text Fitting** - wraps text into lines that fit, shrinks one-line text until it fits, and keeps text above graph lines
- **Crash Copy** - keeps unfinished work through a crash, disconnect or the game disabling add-ons, and says on the next load what cut it off
- **Memory Display** - Lua and add-on pool memory at the top right, on PC and console
- **Game Settings** - FPS cap, and Limit Background FPS / Idle Power Reduction held off while measuring
- **House Travel** - house destinations, random picks, and jumps that report when they fail
- **Map Marks** - a pulsing circle or shape on the map, with ready-made color and shape settings
- **Fast Travel** - nearest wayshrine, ways into a zone, the game's own travel dialogs and map pins by icon
- **Flash** - highlights a control or list row and blinks it, following the row while a list scrolls
- **Skill Jump** - opens the Skills screen on a skill and blinks it, on keyboard and controller
- **Quest Givers** - reads quest giver spots from LibQuestData at runtime when it's installed
- **Graphs** - pooled drawing for graphs that redraw often, with axis-step and time-tick helpers

## Installation

Extract `LibAPH` into your `AddOns` directory, then declare it as a dependency in your add-on manifest:

```
## DependsOn: LibAPH>=<version>
```

It loads as a global table; no `require` or manual initialization needed:

```lua
LibAPH.GetPlatformString()
```

## Usage

LibAPH's functions hang off the single global `LibAPH` table, organized internally by folder (`UI/`, `UTILS/`, `MODULES/`, `MENU/`, `HELPERS/`, `DATA/`). Call whatever you need directly:

```lua
local status = LibAPH.CreateStatusWindow({ name = "MyAddonUI", title = "My Addon" })
LibAPH.RegisterAddonDependencies("MyAddon", { "LibAPH" }, { "LibAddonMenu-2.0" })
LibAPH.Schedule("MyAddon_Cleanup", function() --[[ heavy work, one chunk per frame ]] end)
```

> [!WARNING]
> **Console Testing Notes:** This addon was developed and tested on **PC / Steam Deck** *(using Force Console Flow for console testing)*.

## License

Copyright © 2026 @APHONlC. All rights reserved. See LICENSE.md

> [!NOTE]
> This add-on is not created by, affiliated with, or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

For permissions or inquiries, contact @APHONlC on ESOUI.

## Credits

I would like to thank the following, for providing resources and their awesome projects:

- [ESOUI Wiki](https://wiki.esoui.com/Main_Page)
- [ESO Forums](https://forums.elderscrollsonline.com/en/discussion/689370/libharvensaddonsettings-to-libvotan-change-guide)
- [@sirinsidiator](https://github.com/esoui/esoui)
- [@Flat-Badger-1971](https://www.esoui.com/downloads/info4074-ESOluaAPIintellisenseforVisualStudioCode.html)
- [@sirinsidiator & @Seerah](https://www.esoui.com/downloads/info7.html) <sub>*(LibAddonMenu-2.0)*</sub>
- [@Harven & @votan](https://www.esoui.com/downloads/info584.html) <sub>*(LibHarvensAddonSettings)*</sub>
- [@SinusPi, @merlight, @Rhyono, @Dolgubon](https://www.esoui.com/downloads/info1624.html) <sub>*(Zgoo High Isle)*</sub>
- [@Baertram](https://www.esoui.com/downloads/info2601.html) <sub>*(Mer Torchbug - Fixed and Improved "Variable inspector/Scripts/Events/and more")*</sub>
- [@Baertram, @IceHeart, @Masteroshi430](https://www.esoui.com/downloads/info970-CirconiansTextureIt.html) <sub>*(Circonians TextureIt)*</sub>
- [@Sharlikran](https://www.esoui.com/downloads/info2625-LibQuestData.html) <sub>*(LibQuestData)*</sub> <sub>*(for its quest data)*</sub>

**Testers & Suggestions:**

<!-- TESTERS:START -->
- @phlupp89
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

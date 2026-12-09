<div align="center">

# APH Search

*Search settings, keybinds, add-ons, items, skills, champion stars, the map, quests, achievements, menus and slash commands, and jump straight to what you picked. When it's a place, it offers the closest way to travel there.*

![Version](https://img.shields.io/badge/version-2026.12.09.01.04-9CD04C?style=flat-square)
![ESO API](https://img.shields.io/badge/ESO%20API-101051%20%7C%20101052-00FFFF?style=flat-square)
![License](https://img.shields.io/badge/license-All%20Rights%20Reserved-fa9c1b?style=flat-square)
![Platform](https://img.shields.io/badge/platform-PC%20%7C%20Xbox%20%7C%20PlayStation-FF69B4?style=flat-square)

</div>

## Dependencies

Requires **[LibAPH](https://www.esoui.com/downloads/info4917-LibAPH.html)** (shared helper library, hard dependency).

Optionals for additional features:
- **[LibAddonMenu-2.0](https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html):** required for the PC Settings Menu.
- **[LibHarvensAddonSettings](https://www.esoui.com/downloads/info584-LibHarvensAddonSettings.html):** required for the Console Settings Menu.
- **[Inventory Insight (IIfA)](https://www.esoui.com/downloads/info731-InventoryInsight.html):** adds Account Items scope that searches your whole account and opens Inventory Insight's window on the result.

Without the optional dependencies, the addon still runs entirely independently and can be controlled via built-in slash commands as a standalone utility. Without Inventory Insight the Account Items scope simply does not appear.

## Demos

<details>
<summary><b>PC</b></summary>

**Settings**

![Settings](.github/assets/APH-SEARCH-SETTINGS.gif)

**Search bar position**

![Search bar position](.github/assets/APH-SEARCHBAR-POSITION.gif)

**Deleting search history**

![Deleting search history](.github/assets/APH-SEARCH-DELETE-HISTORY.gif)

**Search Add-ons & Game Settings**

![Search Add-ons & Game Settings](.github/assets/APH-SEARCH-ADDON-SETTINGS-SEARCH.gif)

**Achievement search**

![Achievement search](.github/assets/APH-SEARCH-ACHIEVEMENT-SEARCH.gif)

**Collectible search and use**

![Collectible search and use](.github/assets/APH-SEARCH-COLLECTIBLE-SEARCH-USE.gif)

**Champion Point search**

![Champion Point search](.github/assets/APH-SEARCH-CP-SEARCH.gif)

**Crown Store search**

![Crown Store search](.github/assets/APH-SEARCH-CROWNSTORE-SEARCH.gif)

**Feedback and report search**

![Feedback and report search](.github/assets/APH-SEARCH-FEEDBACK-REPORT-SEARCH.gif)

**Item set search**

![Item set search](.github/assets/APH-SEARCH-ITEM-SET-SEARCH.gif)

**Map search**

![Map search](.github/assets/APH-SEARCH-MAPSEARCH.gif)

**Outfit style search**

![Outfit style search](.github/assets/APH-SEARCH-OUTFIT-STYLE-SEARCH.gif)

**Quest search with location suggestion**

![Quest search with location suggestion](.github/assets/APH-SEARCH-QUESTSEARCH-LOCATIONSUGGESTION.gif)

**Skill search**

![Skill search](.github/assets/APH-SEARCH-SKILL-SEARCH.gif)

**And many more...**

![And many more...](.github/assets/APH-SEARCH-TOME-WEEKLY-SEARCH.gif)

</details>

<details>
<summary><b>Console</b></summary>

**Dungeon and quest search**

![Dungeon and quest search](.github/assets/APH-SEARCH-CONSOLE-DUNGEON-SEARCH-QUEST-SEARCH.gif)

**Feedback and report search**

![Feedback and report search](.github/assets/APH-SEARCH-CONSOLE-DUNGEON-SEARCH-QUEST-SEARCH-X2.gif)

**Map search**

![Map search](.github/assets/APH-SEARCH-CONSOLE-MAP-SEARCH.gif)

</details>

## Controls

Open the search bar with `/fs` or its keybind (Alt+S by default), then start typing. With a controller, on console or PC, hold the left trigger for a second instead (L2 on PlayStation, LT on Xbox), out of combat with no menu open. The add-on's settings can turn this off. Results appear as you type, ranked with the closest match on top.

- **Enter:** open or jump to the highlighted result.
- **Up / Down:** move through the results. On an empty box, Down opens your recent searches and Up steps back through them.
- **Shift+Tab:** cycle the scope, the area you are searching.
- **Tab:** accept the greyed-out completion shown at the end of the box.
- **Escape:** close the bar.

When a search finds nothing, a short hint under the box points at the next thing to try.

With a controller, **Y** in the search box opens **Options**, with recent searches (while the box is empty) and the choices the keyboard bar's scope menu has: Fuzzy matching, Active scope and a tick for every scope. A tick flips in place, Map and the other groups open their own list, and B goes back to what you typed. The triggers jump 10 rows at a time, and holding the D-pad keeps moving either way.

## Search operators

Advanced search understands a few operators you can mix:

- `in:scope` limits the search to one area, like `in:quests` or `in:items`.
- `in:scope:filter` narrows further, and `in:scope:name`, `:desc` or `:category` looks at only that part, like `in:achievements:craglorn` or `in:items:desc`.
- `in:@Name` opens a player's primary residence.
- `"a phrase"` keeps words together, `-word` leaves a word out, and `a OR b` matches either.
- `~word` matches close spellings for that one search, like `~frend`. `?word` matches by sound, like `?stiven` for Stephen.

A persistent fuzzy mode (loose matching) can be turned on in the settings or the bar's menu; the operators above always override it.

## What it finds

- Settings, keybinds, add-ons and their setting panels, menus and slash commands.
- Type a slash and an add-on's name, short name or global to list that add-on's commands, such as `/aph`, `/clean`, `/alc` or `/autolua`. Other authors' add-ons work by their folder name, title or initials, even when a command's own name shares nothing with its add-on, and each result names the add-on it belongs to. A command from an add-on that loads before APH-Search is matched by its name instead.
- Items in your bags, bank and craft bag, and item sets.
- Account-wide items through Inventory Insight (see Dependencies); the search hands your query to its window.
- Skills, the Champion tree, collectibles, outfit styles, allies, titles and emotes.
- Quests, achievements, the Lore Library, Tamriel Tomes and Tales of Tribute.
- The map, wayshrines, zones, dungeons, arenas, trials, houses and guilds.
- The Crown Store, in-game help, and the feedback and report screens.

## How it works

Thirty seconds after you log in, the add-on starts building a small in-memory index of each area you have on, a little per frame so the game does not stutter. It pauses during combat, and opening search first starts it right then. On console it is skipped when add-on memory runs high, and cleared once you finish searching. Nothing is written to disk; the index is rebuilt when needed.

On console, picking a Champion star picks Champion in the main menu, an alert names the button, and the add-on goes to the star once you open it. After Champion has opened once this session, picking a star opens it for you while add-on memory has room.

The Champion screen can push add-on memory past the console limit, so on console the direct open waits for room and the Champion Point scope starts off; turn it on in the settings. With a controller, the camera centers on the picked star once the constellation finishes zooming in.

Settings that change what a result does:

- **Jumps to players and friends' houses** turns off travel to players and residence visits.
- **Blink what you picked** turns off the blink on what a result opens.
- **Jump to menu entries** and **Jump to map spots** (both on by default) move you to the skill, Champion star, achievement or setting, or to the wayshrine, quest or other spot on the map. With them off, the menu opens at the top, the map opens where it was, and APH-Search says where the result is.
- Travel to players and friends works either way.

Matching runs in passes and keeps the closest result on top: exact and start-of-word matches first, then typo-tolerant matches, then three-letter chunk (trigram) matches, then sound-alike and loose matches. In a multi-word search, rarer words count for more. Your recent searches are kept with how often you use each one, newest first, and are stored so they survive a change of game language. When the list is full, the least-used and oldest search goes first, and the five newest always stay.

Picking a place on the map draws a mark around it. **Map mark** picks a circle, a rounded shape or just the waypoint, **Map mark color** picks one of 9 colors, Random, or Rainbow, which keeps moving through the colors, and **Animate the map mark** makes it pulse. These sit in the PC settings. Console uses the default, a pulsing circle in a random color. Each mark also sets a waypoint that shows on the compass.

## Slash Commands

- `/fs`: opens the search bar.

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
- [@sirinsidiator](https://github.com/esoui/esoui)
- [@Flat-Badger-1971](https://github.com/Flat-Badger-1971/eso-api)
- [@sirinsidiator & @Seerah](https://www.esoui.com/downloads/info7.html) <sub>*(LibAddonMenu-2.0)*</sub>
- [@Harven & @votan](https://www.esoui.com/downloads/info584.html) <sub>*(LibHarvensAddonSettings)*</sub>
- [@SinusPi, @merlight, @Rhyono, @Dolgubon](https://www.esoui.com/downloads/info1624.html) <sub>*(Zgoo High Isle)*</sub>
- [@Baertram](https://www.esoui.com/downloads/info2601.html) <sub>*(Mer Torchbug - Fixed and Improved "Variable inspector/Scripts/Events/and more")*</sub>

**Testers & Suggestions:**

<!-- TESTERS:START -->
- @Drakius192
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

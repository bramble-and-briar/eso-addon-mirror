<div align="center">

# APH-On Manager

*Categories, search, status icons, dependency and management tools for the Add-Ons menu.*

![Version](https://img.shields.io/badge/version-2026.12.09.01.04-9CD04C?style=flat-square)
![ESO API](https://img.shields.io/badge/ESO%20API-101051%20%7C%20101052-00FFFF?style=flat-square)
![License](https://img.shields.io/badge/license-All%20Rights%20Reserved-fa9c1b?style=flat-square)
![Platform](https://img.shields.io/badge/platform-PC%20%7C%20Xbox%20%7C%20PlayStation-FF69B4?style=flat-square)

</div>

## Dependencies

Requires **[LibAPH](https://www.esoui.com/downloads/info4917-LibAPH.html)**.

Compatible with:
- **AddonSelector** (Profile & Keybind Management)
- **PerfectPixel** (Bigger UI)

It works alongside both when they are installed; neither is needed.

## Demos

<details>
<summary><b>PC</b></summary>

**Categories**

![Categories](.github/assets/AoM-CATEGORY.gif)

**Creating and deleting a category, moving add-ons into it**

![Creating and deleting a category, moving add-ons into it](.github/assets/AoM-CREATE-DELETE-MOVETO-CATEGORY.gif)

**Filters**

![Filters](.github/assets/AoM-FILTERS.gif)

**Author filters**

![Author filters](.github/assets/AoM-AUTHOR-FILTERS.gif)

**Version filters**

![Version filters](.github/assets/AoM-VERSION-FILTERS.gif)

**Save size**

![Save size](.github/assets/AoM-SAVE-SIZE.gif)

**ESOUI links**

![ESOUI links](.github/assets/AoM-ESOUI-LINKS.gif)

**Error capture and bug report**

![Error capture and bug report](.github/assets/AoM-ERROR-CAPTURE-AND-BUG-REPORT.gif)

</details>

<details>
<summary><b>Console</b></summary>

On PC in gamepad mode the Add-Ons menu has everything console has: the Options entries, category headers, status icons with the D-pad hint, the right-hand tooltip and the save size, library and add-on counts above the title.

**Search and jump between matches**

![Search and jump between matches](.github/assets/AOM-CONSOLE-SEARCH-JUMP.gif)

**Filters**

![Filters](.github/assets/AOM-CONSOLE-FILTERS.gif)

**Status icons**

![Status icons](.github/assets/AOM-CONSOLE-ICONS.gif)

**Disable unused add-ons**

![Disable unused add-ons](.github/assets/AOM-DISABLE-UNUSED-CONSOLE.gif)

**Error capture**

![Error capture](.github/assets/AOM-CONSOLE-ERRORS-SLOW.gif)

</details>

## What is this?

Extends the Add-Ons menu:

- Categories you can create, rename and delete for add-ons and libraries. Right-click any row to move it to another category.
- A search box that jumps between matching rows.
- Colored warning icons on every row, and a row tooltip that lists required and optional libraries with their versions.
- An ON/OFF toggle on each category header for that category's add-ons (libraries). Turning a category off also switches off libraries nothing else still needs.
- On PC, the dropdown beside the title opens Filter (the status filters, plus By Author, where you can type a name to narrow the list), Default Categories and, once you've made one, User Categories, with a check beside the one in use. In gamepad mode the Options list has the same Filter, with By Author as a picker of its own.

What the icons mean:

- ✓ Red: the add-on failed to load, or threw a Lua error this session
- ✓ Yellow: the add-on's declared APIVersion is older than the live one (a declared version equal to or newer than the live API counts as current), or its version differs from the one on ESOUI when this add-on's data was last refreshed (older or newer, the tooltip shows "Version Mismatch" with the live version beside it), and on PC clicking it opens the add-on's ESOUI page
- ✓ Orange: a required dependency is missing, disabled or too old, and clicking it switches on the disabled ones. Such a row shows in red and keeps its checkbox or toggle, so you can still switch it on or off, also when its dependency lost a dependency of its own
- ✓ Blue: an optional dependency is installed but switched off, and clicking it switches those on, or off again once they are all on
- ✓ Purple: other add-ons depend on this one, and clicking it switches those on, or off again once they are all on
- ✓ Green: a patch add-on, depending on another add-on that is not a library, and clicking it switches on the patched add-ons that are off

Hover an icon for more details, including which add-on or library it refers to and the versions involved. With a controller, move to an icon and press the right stick to do what a click does.

## Slash Commands

<details>
<summary>Show all commands</summary>

- `/libcategories`: opens the category manager window.
- `/libcheck`: scans every enabled add-on's declared library dependencies, offers to enable optional libraries an add-on can use but currently has switched off, or to disable any enabled library nothing currently references, then reloads and reports the result in chat.
- `/libraryversioncheck`: lists every installed library's version next to the version recorded in this addon's own table: green for a match, cyan for newer, red for older.
- `/aombugreport`: opens the bug report popup. On PC it also opens by itself when APH-On Manager raises a Lua error, and lists the error, the live API and every enabled add-on and library with its Version, AddOnVersion and API.
- `/aomsavealerts`: toggles the Saved Variable Alerts on PC and reports the new state in chat (console uses the Saved Variable Alerts entry in the settings menu).
- `/aombench`: opens the add-on benchmark, which turns your add-ons off one at a time and measures the frame rate each one costs. `/aombench stop` ends a run early. Only there while APH-Profiler is running.

</details>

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
- [MMOUI (Minion)](https://minion.mmoui.com/) <sub>*(versions and IDs for the PC tables)*</sub>
- [Bethesda.net](https://mods.bethesda.net/) <sub>*(versions and IDs for the console tables)*</sub>
- [@sirinsidiator](https://github.com/esoui/esoui)
- [@Flat-Badger-1971](https://www.esoui.com/downloads/info4074-ESOluaAPIintellisenseforVisualStudioCode.html)
- [@sirinsidiator & @Seerah](https://www.esoui.com/downloads/info7.html) <sub>*(LibAddonMenu-2.0)*</sub>
- [@Harven & @votan](https://www.esoui.com/downloads/info584.html) <sub>*(LibHarvensAddonSettings)*</sub>
- [@votan](https://www.esoui.com/downloads/info2094.html) <sub>*(Votan's Addon List)*</sub> <sub>*(learned how each row's name label and row itself hooks.)*</sub> 
- [@SinusPi, @merlight, @Rhyono, @Dolgubon](https://www.esoui.com/downloads/info1624.html) <sub>*(Zgoo High Isle)*</sub>
- [@Baertram](https://www.esoui.com/downloads/info2601.html) <sub>*(Mer Torchbug - Fixed and Improved "Variable inspector/Scripts/Events/and more")*</sub>

**Inspired the idea of APH-On Manager:**

- [Addon Selector (Save & Load AddOn profiles/packs)](https://www.esoui.com/downloads/info1161.html) <sub>*(@Circonian, @Baertram)*</sub>
- [AddonCategory](https://www.esoui.com/downloads/info3427-AddonCategory.html) <sub>*(@Floliroy)*</sub>

**Testers & Suggestions:**

<!-- TESTERS:START -->
- @Drakius192
- @phlupp89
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

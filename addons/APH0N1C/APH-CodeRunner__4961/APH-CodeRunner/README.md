<div align="center">

# APH-CodeRunner

*An in-game Lua code editor and runner.*

![Version](https://img.shields.io/badge/version-2026.12.09.01.04-9CD04C?style=flat-square)
![ESO API](https://img.shields.io/badge/ESO%20API-101051%20%7C%20101052-00FFFF?style=flat-square)
![License](https://img.shields.io/badge/license-All%20Rights%20Reserved-fa9c1b?style=flat-square)
![Platform](https://img.shields.io/badge/platform-PC-FF69B4?style=flat-square)

</div>

## Dependencies

Requires **[LibAPH](https://www.esoui.com/downloads/info4917-LibAPH.html)** (shared helper library, hard dependency).

**LibCompression** is optional. With it installed, tick **Compression** in the editor to pack your saved code, and pick **LZSS** or **LZW** in the box next to it.

## Features

- **Long slash commands:** paste `/script` or `/run` lines as they are, past the chat box limit. The slash part is dropped and the rest runs as Lua.
- **Saved snippets:** every box is saved per account and server, so a command you use each session is there after login. Tick the boxes you want and press **Run All**.
- **Profiles:** separate sets of boxes, with New, Copy, rename and Delete.
- **Whole add-ons:** one box per .lua file in manifest order, each with its own add-on name and SavedVariables names. **Run All** loads them in order, then sends EVENT_ADD_ON_LOADED and EVENT_PLAYER_ACTIVATED; files with different add-on names get a run each. A box of plain `/script` lines doesn't need names, so both name boxes grey out until its code uses EVENT_ADD_ON_LOADED.
- **Sandbox:** globals, events, update loops, delayed calls, callbacks, slash commands and windows a run creates are tracked, and its hooks go quiet once it stops. **Stop** ends the last run, **Terminate All** ends every run, and both reload the UI.
- **Throwaway SavedVariables:** ZO_SavedVars calls and the SavedVariables names you type get tables of their own, and the **SavedVars** window shows them as they change, with search.
- **Errors:** the **Errors** window collects them with a count on its button, and a failed run jumps to the failing line. Untick **Chat Logs** to keep them out of chat. **Errors**, **Problems** and **Debug** open under the **SavedVars** window, or beside the editor and follow it when it moves; when more than one is open they share one spot, and the button in the title bar swaps them.
- **Live checks:** tick **Live checks** in the **Problems** window and your boxes are checked as you type, with my custom rule ids and advice from esoui best practices: syntax, globals, pcall, existence checks, aliases, unfiltered events, calls to names that exist nowhere and debug output. Line numbers turn red, amber or blue; hover one to read it, or click a row in **Problems** to go to its line. Off by default.
- **Debug:** three tabs. **Output** lists what `d()` and `df()` print from your runs, up to 500 lines, with each run's start; untick **Also in chat** to keep chat quiet. **Watch** reads names or expressions you add, such as `MyAddon.settings` or `#MyAddon.list`, every second from the newest run, and they stay for next time. **Stack** shows the call stack of each error, the failing line first; click a line from your boxes to go to it, and **Older** and **Newer** step through the errors.
- **Editor:** line numbers, Undo and Redo per box, search with Enter and Shift+Enter, font size, and suggestions from the game's names and the open file as you type. Tab or a click takes one.
- **Show in menus:** keeps the editor open while menus are up.

## Why use it?

A text editor and /reloadui still work, and for a finished add-on that's the way to go. CodeRunner covers the steps in between:

- Run a long /script you use every session without typing it again.
- Try an API call or a fix and see the result without modifying your local copy.
- Load an add-on's files from a forum post or a bug report and see where it errors, without installing it.
- Test against throwaway SavedVariables so your own saved data stays as it was.

## Demos

<details>
<summary><b>PC</b></summary>

**Demo window**

![Demo window](.github/assets/APH-CODERUNNER-DEMOWINDOW.gif)

**ALC inside CodeRunner**

![ALC inside CodeRunner](.github/assets/APH-CODERUNNER-ALC-INSIDE-CODERUNNER.gif)

**ALC SavedVariables inside CodeRunner**

![ALC SavedVariables inside CodeRunner](.github/assets/APH-CODERUNNER-ALC-SAVEDVARIABLES-INSIDE-CODERUNNER.gif)

**ALC error inside CodeRunner**

![ALC error inside CodeRunner](.github/assets/APH-CODERUNNER-ALC-ERROR-INSIDE-CODERUNNER.gif)

</details>

## Slash Commands

- `/coderunner`: opens or closes the editor.

## Limits

It runs Lua only, and each edit box can hold up to 29,903 characters. (you can create another edit box with the same .lua name to combine them)

- The sandbox covers the code a run starts, not the rest of the UI.
- There's no pausing or stepping, since the game gives add-ons no debugger. **Stack** shows the stack at the moment of an error, and a function that ends in `return Other()` leaves no line of its own in it. A watch that calls a function calls it every second while the Watch tab is open.
- Live checks ask the running game whether a name exists, so a name another installed add-on defines counts as existing. An existence check is only flagged when the name looks like the game's (a function, a value, `ZO_` or all capitals).
- A library or add-on that already holds its own SavedVariables keeps them. Calling into it from a run can change its saved data.
- Saved data that skips ZO_SavedVars is a plain global table the sandbox can't see, and the game can't list an add-on's SavedVariables names in game. Code that sets a field on an existing table changes that table.
- The game writes saved data to disk on /reloadui and logout, including any change a run made to another add-on's table. Throwaway tables never reach disk, and /reloadui stops every run before it reloads.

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

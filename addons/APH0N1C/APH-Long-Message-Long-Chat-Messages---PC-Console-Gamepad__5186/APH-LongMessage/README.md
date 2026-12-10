# APH Long Message (Long Chat Messages)

*Type chat messages longer than the game allows. Each send takes the part that fits and keeps the rest in the box for the next one, and it can ask first before you send so many that the game warns you.*

## Dependencies

Requires **[LibAPH](https://www.esoui.com/downloads/info4917-LibAPH.html)** (shared helper library, hard dependency).

Optionals for additional features:
- **[LibAddonMenu-2.0](https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html):** required for the PC Settings Menu.
- **[LibHarvensAddonSettings](https://www.esoui.com/downloads/info584-LibHarvensAddonSettings.html):** required for the Console Settings Menu.

Without the settings libraries, long messages still work with the settings you have.

## What it does

### Long messages

Type as much as you like, up to 4,000 characters unless you change it. Once you pass the game's limit, a small note above the box counts the sends. Press Enter and the part that fits goes out, and the rest appears in the box on the same channel for your next Enter. On console, send it as usual and the rest comes back in the box the same way. Every message that leaves is your own press.

- Cuts fall on spaces, and never inside an item link, a color code or a letter. A single word or link too long for one send is the one thing that gets cut where it has to.
- Every part except the last ends with a mark, `--` unless you change it. Leave the mark empty to add nothing.
- Slash commands go through whole, however long, up to the limit you set. If the text after a cut starts with a slash, it gets a space in front, so it goes out as chat instead of running as a command.
- Letters outside plain English take more than one byte each, so those parts hold fewer letters.
- It adds to the game's own chat functions and replaces none of them.

### Message guard

The game shows its Excessive Message Warning when you send a lot of messages quickly, and the server can drop you from the game. It doesn't say how many is too many, so the defaults (15 messages in 2 minutes) are a safety margin from a test I did.

> [!WARNING]
> **Excessive Message Warning:** in that test the warning came at about 21 sends. Keep the guard on, and lower its count if the game still warns you.

Every chat message counts, long or short, and slash commands don't. At the count, the note above the box shows how long to wait and your next send asks first. **Send Anyway** stops the asking until the count drops or the game warns you. If the game does warn you, it asks again before your next send.

## Slash Commands

- `/aphlongmessage`: opens the settings (PC, with LibAddonMenu-2.0).
- `/aphlongmsg`: turns long messages on or off (PC).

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

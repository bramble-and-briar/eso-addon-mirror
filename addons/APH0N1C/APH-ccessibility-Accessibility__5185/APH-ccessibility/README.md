# APH-ccessibility (Accessibility)

*Accessibility helpers: chat shown as subtitles, a no-chat mode, hidden players, a focus panel for quests and your own list, a frame rate cap and a key binding keeper.*

## Dependencies

Requires **[LibAPH](https://www.esoui.com/downloads/info4917-LibAPH.html)** (shared helper library, hard dependency).

Optionals for additional features:
- **[LibAddonMenu-2.0](https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html):** required for the PC Settings Menu.
- **[LibHarvensAddonSettings](https://www.esoui.com/downloads/info584-LibHarvensAddonSettings.html):** required for the Console Settings Menu.
- **[LibQuestData](https://www.esoui.com/downloads/info2625-LibQuestData.html):** the next quest in a chain.
- **LibAPH-ccessibilityFonts:** subtitle typefaces (PC only).

Without the settings libraries, your keys still work.

## Features

- **Subtitles:** chat shown as subtitles, with high-contrast and colour-blind presets. On PC you can pick a typeface from LibAPH-ccessibilityFonts.
- **Which chat:** pick the channels that get subtitles.
- **Chat window:** keep new chat on screen from 1 second to 5 minutes, or for good.
- **No-chat mode:** one key hides chat, bubbles and NPC subtitles and mutes voices.
- **Other players:** hide their names, the bar under the compass, interact prompts, followers, or the players themselves.
- **Focus panel** and **Objective on screen:** your tracked quest, what's next and your list, kept in view.
- **My list:** notes to yourself, as many as you like.
- **Frame rate (PC):** a cap you type, no cap, or one that adapts and lowers graphics to hold it.
- **Key bindings (PC):** your changed keys are kept by the add-on, so they don't count toward the game's limit.

Subtitles start on; everything else starts off.

## Slash Commands

- `/aphccessibility`: opens the settings (PC, with LibAddonMenu-2.0).
- `/accdm`: the same thing, shorter.
- `/accquiet`: turns quiet on or off (PC). With the chat box hidden you can't type it to turn quiet off again, so set a key or use the settings.
- `/acctodo` and some text: adds it to your list (PC).

## Keybinds

Set these under Controls, Keybindings, APH-ccessibility:

- Turn subtitles on or off.
- Turn quiet (no-chat mode) on or off.
- Show or hide the focus panel.
- Open APH-ccessibility settings (PC).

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
- [@Sharlikran](https://www.esoui.com/downloads/info2625.html) <sub>*(LibQuestData)*</sub>

Checked how hiding other players works:
- [HideGroupNecro](https://www.esoui.com/downloads/info3472-HideGroupNecro.html) <sub>*(@B7TxSpeed)*</sub>
- [HideGroup](https://www.esoui.com/downloads/info2273-HideGroup.html) <sub>*(Wheels)*</sub>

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

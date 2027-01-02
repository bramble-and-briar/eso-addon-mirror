# CZ Auto Food 1.0.2
Author: @CZminus
AI disclosure: AI assisted research, coding and simulated regression checks. This is an independently developed, free, non-commercial ESO fan add-on; it uses the public ESO UI API and external libraries, not copied add-on source code or an external executable.

## Required dependencies / 必需依赖
Install and enable these separately via Minion or ESOUI:
- LibCustomMenu — https://www.esoui.com/downloads/info1146-LibCustomMenu.html
- LibFoodDrinkBuff v19 or newer — https://www.esoui.com/downloads/info1902-LibFoodDrinkBuff.html
- LibAddonMenu-2.0 r43 or newer — https://www.esoui.com/downloads/info7-LibAddonMenu.html

## How to use / 使用方式
1. Extract the CZAutoFood folder to Documents/Elder Scrolls Online/live/AddOns.
2. Right-click a regular stat-buff food or drink in your backpack and select Consume Automatically (自动食用).
3. When the currently active food/drink buff reaches the configured renewal timing (5 minutes by default, 10 minutes, or complete expiry), or is absent, the add-on requests consumption of one matching item from your backpack. It preserves any manually consumed food/drink until its buff approaches expiry. A selected item is identified by item ID, required level/CP and quality, not by a mutable bag slot or localized name.
4. Right-click the selected item to pause/resume. Resuming immediately scans the current food buff; if absent, it requests one matching food on the first safe HUD update, subject to the same protected API and anti-waste checks. Choosing another target replaces the previous target; only one is active per character and server.
5. Settings > Add-Ons > CZ Auto Food: toggle chat messages, change language, and choose switch behavior (within five minutes, when the previous buff expires, or immediately when safe). Normal renewal timing is independent: select five minutes (default), ten minutes, or complete expiry. Manual food use takes priority over an explicit pending switch.
6. /czfood status, /czfood pause, /czfood resume also work when the selected item is out of stock.
7. No target is selected or consumed by default. Restocking resumes the active selection without changing it. No recurring monitor while paused.
8. For safety, item use is deferred while in combat, dead, moving, mounted, stealthed, swimming, airborne, blocking, targeting, interacting with non-HUD menus or Tribute. Close inventory and return to the regular HUD to consume. Uses only the game's public protected UseItem call, subject to client restrictions; does not force use, press simulated keys, or bypass combat/API protections. Combat suspends the confirmation timer. A combat-interrupted request with unchanged item count and unchanged original slot is retried after combat and the usual safety checks. If food was consumed but the new buff is not confirmed, the anti-waste pause remains active. Unknown food/drink effects may require a manual check or a newer buff library. Designed for the keyboard/mouse inventory menu. Avoid running another auto-food add-on simultaneously.
9. Chat success text requires both an inventory count decrease and a refreshed recognized food/drink buff; only successful confirmations are sent by that toggle. Operational warnings are separate.

## Credits and references
- LibCustomMenu: sirinsidiator, Baertram, merlight and other library contributors; see library's own credits.
- LibFoodDrinkBuff: Baertram, Scootworks and contributors. Provides food/drink effect recognition, independent of locale.
- LibAddonMenu-2.0: its authors and maintainers.
- ESO UI API documentation / ZeniMax: https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt
- Existing community add-ons Grubmaster Food & Drink Auto Consume (aethronx) and Well Eater demonstrate the established food-renewal use case; no source code from either is included. The implementation here is independently written.
- ESOUI release guidelines: https://www.esoui.com/forums/showthread.php?t=10790

## Disclaimer
This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.
ESO Add-on Terms: https://account.elderscrollsonline.com/add-on-terms
All third-party libraries remain the property of their respective authors and are not bundled. No external files, network requests, executable programs, or copyrighted game textures are bundled. Use is subject to the ESO Add-on Terms and applicable game restrictions.

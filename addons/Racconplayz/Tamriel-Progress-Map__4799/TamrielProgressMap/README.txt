Tamriel Progress Map 3.0.0
Developed with AI assistance. The author is responsible for design, maintenance and final in-game validation.
Required dependency: LibAddonMenu-2.0 r43 or newer (install separately).
https://www.esoui.com/downloads/info7-LibAddonMenu.html

Author: Raccoonplayz
PC addon for The Elder Scrolls Online; manifest API versions: 101051 (Update 51) and 101052 (Update 52).
Supported translations: English, German, French, Spanish and Russian.
The language follows the ESO client automatically. English is the fallback.

INSTALLATION / UPDATE
1. Exit ESO or log out before replacing addon files.
2. Extract the TamrielProgressMap folder directly into your ESO live/AddOns folder.
   On Windows this is normally Documents/Elder Scrolls Online/live/AddOns.
   The manifest must be at AddOns/TamrielProgressMap/TamrielProgressMap.txt.
3. Install or update LibAddonMenu-2.0 separately, for example with Minion.
4. Enable Tamriel Progress Map in ESO's Add-Ons menu.
5. NumPad 5 opens/closes statistics. You can remap it in Controls > Keybindings.
   /tpm stats also opens statistics; /tpm shows available commands.

Keep the existing SavedVariables file when updating. Back it up before testing.
Account data is separated by ESO server and combat/economy ledgers by character.
The SavedVariables wrapper version remains 1 to preserve existing data.
A genuine pre-server legacy migration can cause one automatic ReloadUI.
Opening a different server with modern settings does not import another server's data.

WHAT IT TRACKS
- Zone Guide completion and additional informational progress categories.
- Base-game/free and Chapter/DLC side quests as separate informational rows.
- Fragments and their combinations on the Economy page. Fragments are not a
  currency and no longer appear in the normal Collections overview.
- Alliance progress views and an optional goal HUD.
- Currency balances, recorded income/spending and separate personal bank transfers.
- Recorded PvE/PvP counters, activity logs and character playtime history.
ESO cannot reconstruct unrecorded historical transactions or combat events.
Kills without a usable name/ID may be displayed as Unknown Enemy.

LANGUAGE
The addon always follows the language of your ESO client; there is no language option.
Translations: English, German, French, Spanish and Russian. Other clients use English.

SLASH COMMANDS
/tpm shows all commands. /tpm stats opens the statistics journal.
/tpm questdebug shows suspicious quest records, optionally filtered and paged.
/tpm questdebug id <ID> explains one quest ID.

CREDITS
- Addon and maintenance: Raccoonplayz.
- LibAddonMenu-2.0: sirinsidiator, Seerah and contributors (separate download, not bundled).

DISCLAIMER
This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its
affiliates. The Elder Scrolls(R) and related logos are registered trademarks or trademarks
of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.
Full terms: https://account.elderscrollsonline.com/add-on-terms

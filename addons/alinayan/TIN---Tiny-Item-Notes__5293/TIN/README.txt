TIN - Tiny Item Notes 1.0.0
Author: alinayan
Desktop keyboard and mouse for ESO.

Add a personal note of up to 120 characters to an individual item or stack in
the standard backpack or personal bank list. Right-click and choose Add note
or Edit note. To remove an existing note, open it and choose Delete, then
confirm. Cancelling leaves the saved text unchanged. Click the text to place
the caret, or left-click the padding inside the shaded field to resume editing
at the previous position. Look for the white pinned page between the item icon
and name. The marker is hidden if there is too little space. Hover over the row
to read the note.

Individual items and stacks
Each item or stack can have its own note, including stolen goods and companion
gear. Removing a note affects only the selected item or stack. A new pickup
does not inherit a note just because it matches the item type. TIN copies the
current note on a verified split through the standard keyboard dialog. If a
split cannot be identified, the new stack stays unmarked.

If matching partial stacks in the backpack or personal bank have different
notes, including an empty note, each press of keyboard Stack All combines one
compatible pair if available. Press again for another pair. Without note
conflicts ESO stacks normally. Manual drag and drop, gamepad, third-party actions
and server-side merges are outside this stack separation support.

Personal bank
For supported keyboard Deposit or Withdraw actions involving tracked stack
types, TIN looks for a compatible stack with the same note and room for the
whole amount, or an empty accessible destination slot. If there are no empty
slots, ESO handles the transfer normally without an extra prompt. This can
merge different notes. A merged stack can display only one note. No background
transfers. Standard game restrictions still apply, including those for stolen
items and ESO Plus bank slots.

Requirements
LibCustomMenu 7.3.0 (AddOnVersion 730) or newer. Install separately.
Locked Gear and TCL are not required.

Languages
English, Russian, German, French, Spanish, Japanese and Simplified Chinese.
Other UI languages use English. Item names follow the ESO client language.
The expanded translations have not been verified visually in every client
language.

Installation
Use Minion to install LibCustomMenu and TIN, then enable both add-ons and reload
the UI. For manual installation, close ESO and extract the contents of the
public ESOUI ZIP directly into Documents/Elder Scrolls Online/live/AddOns/
(the path depends on your operating system and server). The manifest should
be AddOns/TIN/TIN.txt. Keep only one installation. The Internal archive is for
development only.

One-time upgrade from private builds 0.1.0 or 0.1.1
With ESO closed, move the old add-on folder outside AddOns as a backup before
extracting the new one. In the separate live/SavedVariables directory, copy
TinyItemNotes.lua to TIN.lua before first launch. Leave the old file intact.
If TIN.lua already exists, back up both files and do not overwrite either.
Never copy add-on code into SavedVariables. This step is unnecessary for a new
installation or a later update from 0.1.2.

Upgrading from later private builds through 0.4.1
Replace the TIN add-on folder with ESO closed. Back up SavedVariables/TIN.lua
and keep the original in place. On loading the current account and server,
TIN retires old type-wide defaults to a separate, inactive archive and drops
empty deletion markers. Individual notes remain active. A note that existed
only as a shared default must be entered again on the intended stack.

Limitations
Notes are saved locally for your account, separately by server. Individual
notes follow the unique item ID. If laundering or another action changes that
ID and TIN cannot track the change, the note may no longer be displayed.
Notes for lost items are not automatically deleted.

Worn slots, gamepad, craft bag, guild bank, house storage, fence windows and
other specialized windows are not supported. Notes do not lock items or protect
them against sale or destruction. TIN does not automate gameplay or perform
background transfers. Test stack handling with inexpensive items.

Plain text only. Vertical bars are stored as full-width bars. More than two
explicit line breaks are collapsed in the tooltip. Use short notes on tall
tooltips.

AI assistance
OpenAI ChatGPT assisted with research, Lua, the original marker, translations,
documentation and simulated tests.

Credits
ZeniMax Online Studios - ESO UI API, standard UI controls, keyboard inventory,
bank, stack split and editor behavior.
https://github.com/esoui/esoui
https://github.com/esoui/esoui/tree/live/esoui/ingame/inventory
https://github.com/esoui/esoui/blob/live/esoui/libraries/zo_templates/editboxtemplates_keyboard.xml

LibCustomMenu by votan and contributors, including merlight, sirinsidiator,
Baertram and circonian - context menu support. Distributed separately.
https://www.esoui.com/downloads/info1146-LibCustomMenu.html

AwesomeGuildStore by sirinsidiator and Caro's Skill Point Saver by Irniben -
inventory move API references.
https://www.esoui.com/downloads/info695-110535.html
https://esoui.com/downloads/info2901

Tamriel Trade Centre by cyxui (TamrielTradeCentre.com) and WritWorthy by ziggr, Sharlikran, DakJaniels
and contributors - research on the packed alchemy effect field.
https://www.esoui.com/downloads/info1245-TamrielTradeCenter.html
https://esoui.com/downloads/info1605-WritWorthy.html

Baertram on ESOUI - guidance on add-on renaming, saved-variable filenames and
best practices for add-on development.
https://esoui.com/forums/showthread.php?p=54275
https://esoui.com/forums/showthread.php?page=2&t=8411
https://www.esoui.com/forums/showthread.php?t=10790

Add-on directory lookup research - LibCombatAlerts by code65536, LibDAU bundled
with HarvestMap by Shinni, and LibDebugLogger by sirinsidiator.
https://www.esoui.com/downloads/info4225-libcombatalerts.html
https://www.esoui.com/downloads/info57-HarvestMap.html
https://www.esoui.com/downloads/info2275-LibDebugLogger.html

Arry's Build Set Tracker by Arandul - research reference for slot notes in
tooltips.
https://www.esoui.com/downloads/info4682-ArrysBuildSetTracker.html

Craziux - DDS format discussion on the HarvestPins comments page.
https://www.esoui.com/downloads/fileinfo.php?id=2435&page=3&so=DESC

Official localized ESO terminology references from ZOS, Bethesda and DMM:
German: https://forums.elderscrollsonline.com/de/discussion/62757/inventar-und-gegenstaende
French: https://forums.elderscrollsonline.com/fr/discussion/60848/inventaire-et-objets
Spanish: https://forums.elderscrollsonline.com/es/discussion/622520/notas-del-parche-lost-depths-y-actualizacion-35
Spanish stack terminology: https://forums.elderscrollsonline.com/es/discussion/comment/7957012
Japanese: https://eso.dmm.com/news/detail/2115
Simplified Chinese: https://bethesda.net/zh-CN/news/eso-seasons-of-the-worm-cult-part-1-and-update-46-now-live

No third-party code or textures are bundled with TIN. The original add-on
materials are by alinayan, with AI assistance as disclosed above. No separate
open-source license is declared. Distributed free under the applicable ESO
Add-on Terms and ESOUI rules.

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

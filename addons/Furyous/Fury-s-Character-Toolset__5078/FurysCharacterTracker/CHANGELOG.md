# Changelog

## 2027.01.01.01
- **Pick the accounts in the alerts.** With more than one account on this PC, Settings > Alerts while you play has a tick box per account. An account you untick is left out of the research and riding lines and the summary at login, whichever account you are on. The board still shows it. All accounts are ticked until you change one. A reload of the UI is enough.

## 2026.12.29.04
- **Column headers and the bottom row are no longer cut off.** On the Class tab "Maxed" and its total ended in "...", and on a full account so did headers on the Progress tab and more tabs in other languages. Headers, numbers and totals now get their room first, also with the sort arrow; long names give way a little. The Russian headers of the class lines are shorter. New file: restart the game once.

## 2026.12.29.03
- **New players notice Start here.** On a new install the Start here button is bright until the guide is finished, says "Continue: step 2 of 7" when you stopped on the way, and the settings window asks "New here?" on top. Skip closes the guide. Nothing changes if you already had the addon.
- Needs LibFury 2026.12.29.08. A reload of the UI is enough.

## 2026.12.29.02
- **The offline viewer and the Excel export are now in Fury's Tools**, one free Windows program for all of Fury's addons. The settings, the Start here page, the export messages and the README say how it works there. Get it with the button in the settings or `/fct tools`. The older separate tools still work, but they get no more updates. A reload of the UI is enough.

## 2026.12.29.01
- **New settings window.** Settings > Addons > Fury's Character Toolset now starts with a big button, "Open the settings window". The window holds the same settings as short rows: the small buttons at the end of a row turn it on or off, a click on a row shows the rest of its settings on the right, and there is a search box and "Only what is on". Alerts, Tabs to track and Characters to track are pages of their own there, one row per tick box. The gear on the addon's window opens it, and the gear on the settings window opens the page under Settings > Addons. No setting changed. Needs LibFury 2026.12.29.02. A reload of the UI is enough.

## 2026.12.27.01
- **Column headers fit.** A column now grows to fit its header and the sort arrow when the window has room, in every language. The Class and Role columns grow to the longest name they show, and the first column fits the bottom row's label.

## 2026.12.26.02
- **Weekly tab: Done stays.** A character that finished the weekly trial, the weekly arena or an Infinite Archive run went back to "-" after leaving it. Done and Started now stay until the week ends. The character that holds your account's place on the leaderboard is marked Done too, also for a run from before this update.

## 2026.12.26.01
- **Watch the intro video** is on the first and the last step of Start here. It opens the video in your browser, and the game asks first.

## 2026.12.25.02
- Short numbers in the millions use your language's decimal mark (1,2M in German).

## 2026.12.25.01
- New **Start here** guide: 6 steps in plain words instead of 10, about 2 minutes. Each step has one idea, the real switches with a short line under each, and a button to try things. Dots show where you are, and Skip goes to the last step. The last step shows what is on and what is off. Nothing was removed: what left the guide is still in the settings.

## 2026.12.24.05
- Windows tools: Turn On Auto Export now starts the helper from a scheduled task you can see in Task Scheduler ("Fury's Character Toolset Auto Export") instead of a hidden file in the Windows Startup folder. Turning it on or off also removes that old Startup file. If you use Auto Export, double-click Turn On Auto Export.cmd once to switch over. Nothing changes in game.

## 2026.12.24.04
- Tidier code, nothing you see changes: every finding of the addon checker is fixed (long lines, crammed lines, small helpers the game already has).
- Windows with many rows, headers or tabs get their mouse handlers from a template, so opening them makes fewer slow game calls.
- Needs LibFury 2026.12.24.13.

## 2026.12.24.03
- Code tidy only: functions nothing used any more are gone. Nothing changes in game.

## 2026.12.24.02
- The window can be resized by dragging an edge; the size is remembered.

## 2026.12.24.01
- Board cells come from one shared template that already has the hover and click handlers, so making the rows ahead of time after a load no longer sets three handlers per cell (840 calls on a full board). Nothing looks or works differently.

## 2026.12.23.04
- README: the ZeniMax disclaimer the Add-On Terms ask for. Nothing changes in game.

## 2026.12.23.03
- Code tidy only: long lines wrapped and crammed lines opened up. Line breaks only; the compiled code is the same. Nothing changes in game.

## 2026.12.23.02
- Nothing changes in game. Nineteen functions that nested four to six levels deep were untangled, and the check of what each tab reads now looks it up directly.

## 2026.12.23.01
- Nothing changes in game. The comments in the code were shortened and tidied; the longer explanations moved to docs/CODE-NOTES.md on GitHub.

## 2026.12.22.01
- Your characters now come from the one list every Fury addon shares (LibFury). Nothing looks different and your saved data is untouched.

## 2026.12.21.15
- Stealth mode: the characters of a hidden account read "Hidden" in every Fury addon, from the names this addon keeps. Needs LibFury 2026.12.21.32.
- `/fct` help list: "/fct alerts on | off" shows the | mark again. The game hid it as a formatting character.

## 2026.12.21.14
- Text ids now start with SI_ like the game's own (thanks to Baertram). Nothing you see changes. Needs LibFury 2026.12.21.30.

## 2026.12.21.13
- New name: **Fury's Character Toolset** (was Fury's Character Tracker). Only the name changes: the folder in AddOns is still FurysCharacterTracker, your saved data, /fct and your key bindings stay as they are, and your theme and window choices for it carry over.
- Windows tools: the offline viewer reads this addon's theme under either name. Its file is still called Fury's Character Tracker.html.

## 2026.12.21.12
- Big numbers use the grouping mark of your game language (12,345 in English, 12.345 in German).

## 2026.12.21.10
- Class tab with Fury's Armory Toolset installed: Race, Alliance and Build are narrower, so Armory build and Other class lines show more of their text.

## 2026.12.21.09
- The Class tab's last columns (Maxed, Other class lines) no longer run past the window's edge with the Armory build column showing. A tab with more columns than fit now shares the room out, and a wider window gives every column more.

## 2026.12.21.08
- With Fury's Armory Toolset installed, the Class tab has an Armory build column: the build that addon last loaded on each character.
- Armory Toolset can ask which of your characters have a build's class skill lines.

## 2026.12.21.07
- The board's tabs are now the shared Fury tabs, the same as in every other Fury window (bolder words when the tabs you track fit; the smaller words as before when they don't).
- The same words work after every Fury command now: `/fct move` unlocks every Fury window on the game screen so you can drag it, and `options` or `config` open the settings like `settings` does. The help list ends with the same two lines in every Fury addon.

## 2026.12.21.06
- **Start here guide rebuilt.** Ten short steps in plain words, one subject each: open the board, fill it, the Daily tab (with a button that opens it), the colors, the Search box and sorting, your own notes and picks (with a button to Roles & gear), the alerts and the login options in one step, and the extras. "What each tab shows", "Pick what to track" and "Windows tools" are now one pointer line each. The last step lists what is on and what is off.
- Fixed texts: the account picker is the drop-down at the bottom left of the board (the guide and "How the board works" said top right); keys are under Controls > Fury's Addons (/fct help and "How the board works" still named the old place); "How the board works" no longer says every alert starts off.
- All seven languages. Texts the guide no longer uses were removed.

## 2026.12.21.05
- A change the tracker was still waiting to read (a few seconds after it happens, or after a fight) is now saved when you log out or /reloadui; before, it could be lost.
- The daily writ reset time on the board follows the 12 or 24 hour clock picked in Fury's Command Center.
- Windows tools: Turn On Auto Export now works when your Windows user name has accents or other letters, and Auto Export only marks an export as done when it really wrote the file (a failed one is tried again).

## 2026.12.21.04
- The first click on another tab is quicker: the rows made ready after login now have cells for the widest tab you track, not only the tab the board opens on.

## 2026.12.21.03
- Smaller and faster to load: English texts load once (an English game read them twice before), the translator notes moved out of the addon to docs/lang-notes.txt on GitHub, and the language files use one table each. The language files are about a fifth smaller. Common words (Start here, Open settings, Clear, Select all and others) now come from LibFury, so they read the same in every Fury addon. English is unchanged; a few translated words changed to match the other addons.
- Code tidy (from Baertram's suggestions): fonts and the game language come from LibFury constants, action bar and trait numbers use the game's own constants, and the ESO theme for XML windows is one LibFury helper. Needs LibFury 2026.12.21.04. Needs a full game restart (new file lang/strings.lua).

## 2026.12.21.02
- Research and riding alerts: when several finish in the same minute, one chat line (and one Command Center inbox line) names them all instead of one line each.
- Command Center: Writs open today counts characters, not writs. Daily endeavors left is no longer on at install (the Command Center keeps it on where it was).

## 2026.12.21.01
- Full code review, fixes: the settings' account list reads this account's live data (it could show an older copy); the Progress view fills from every part it needs; un-hiding a character with no id no longer errors; column widths follow your UI scale; the weekly question is asked once at a time.

## 2026.12.20.01
- **Dates in your language.** Day and month names in dates on screen now come in the game's language instead of always English. English is unchanged. Needs LibFury 2026.12.20.02.
- **Smoother translations.** Sentences in German, French, Spanish, Russian, Japanese and Chinese that were joined from older pieces were reread and reworded so they read as one natural sentence (word order, agreement, counts, punctuation). English is unchanged.

## 2026.12.19.06
- **Texts cleaned up for translators.** Sentences that were built from several pieces are now one whole text each (with whole singular and plural versions), and names the game already has (gear slots, settings pages, qualities, weekdays and more) now come from the game itself, so every language shows the game's own word. Fewer texts to load. English reads exactly as before.

## 2026.12.19.05
- **Translations use the game's own words.** German, French, Spanish, Russian, Japanese and Chinese texts now use the exact terms the game's client shows for its menus, windows, items, stats and qualities (for example German "Fundbericht", Spanish "gremio"). English is unchanged.

## 2026.12.19.04
- ESO theme: maxed tiles are light grey and progress bars faint (they were solid white), and the legend and the Start here guide name those colors.

## 2026.12.19.03
- **German texts reviewed.** German wording corrected after a review, so terms match the game's own German. Every English text now carries a short note for translators. English is unchanged.

## 2026.12.19.02
- **New: Theme box.** Pick "Fury's theme" or the "ESO theme" (the game's own look) for all Fury addons at once, or for Character Tracker alone. Its board, timers, details, brag card and chat lines follow it after a reload of the UI. Needs LibFury 2026.12.19.05.

## 2026.12.19.01
- **Ready for other languages: German, French, Spanish, Russian, Japanese and Chinese.** The addon shows its texts in the language your game client uses. Every text moved into lang/en.lua, with one file per language next to it. English is unchanged.
- Saved data and the Excel export keep their English words (roles, gear picks, skill line names, column headers): they are keys. The board, the details window, the brag card and Copy for Discord show them in your language.
- Needs a full game restart (not just /reloadui) the first time, because new files were added. Needs LibFury 2026.12.19.04 or newer.

## 2026.12.18.01
- **Start here guide rewritten.** Plain words, one idea per step, 10 steps: how to open and read the board, each tab, alerts, login notice, research timers and brag card, what to track, and the Windows tools. Try-it buttons open the board, timers and brag card.
- **Keys:** texts now point to Controls > Fury's Addons.
- README rewritten as a full plain-language guide.

## 2026.12.17.02
- **Review fixes (ESOUI addon check):** the Brag card totals no longer use a fallback after game calls, and Character Tracker now asks for LibFury 2026.12.17.06 or newer (the one on ESOUI now). Nothing changes in what the addon does.

## 2026.12.15.01
- **Review fixes (ESOUI addon check):** small code tidy-ups the ESOUI checker asks for (no needless fallbacks after game calls, no checks for game parts that always exist, slash commands and long table fields set up the standard way). Nothing changes in what the addon does.

## 2026.12.13.02
- **Now requires LibAsync:** a small library by votan, Sharlikran and Dack that many addons already use, so you may have it. In Minion, search for LibAsync (Minion 3 does not install libraries for you). Without it, this addon will not load.
- **The read after login is spread out:** the addon used to read everything it tracks about your character in one frame, a few seconds after login. It now reads one tracked thing per step through LibAsync, which runs as many steps each frame as your computer has time for. The same goes for the read after you make progress. The board is redrawn once, when the read is done. A fight in the middle makes it wait. /fct scan, logging out and loading screens still finish the read in one go, so nothing is lost.
- **Getting the board ready after login** (its rows are made in the background 30 seconds in) runs through LibAsync as well: as many rows each frame as your computer has time for, instead of one row per frame. Opening the board stops it at once.
- If one of these background steps ever fails, it stops and the game shows the error once.

## 2026.12.13.01
- **Review fixes (ESOUI addon check):** the addon icon is now a compressed texture (4 KB instead of 16 KB; it looks the same). The login read now starts from the addon's own load step instead of from the moment its file is read. Nothing changes in what the addon does.
- **Needs LibFury 2026.12.12.08** (the current one). In Minion, update LibFury too.

## 2026.12.11.08
- Faster first open of the board: 30 seconds after you log in, with the board closed and out of combat, its rows are made a few at a time in the background, so the first open only fills them in. Only once you have opened the board before.

## 2026.12.11.07
- **Chat messages** (new box in Character Tracker settings): pick which chat lines Fury's addons print. **All my addons** sets All, Important only or None for every Fury addon at once; the line below it sets this addon on its own (Same as all addons, or its own pick). **Important notices as pop-ups** (starts off) also shows each important line as a small pop-up, even with chat set to None. Answers to a command you type or a button you click always show. Nothing changes until you pick: everything starts on All.
- **Chat lines** drop-down in the Alerts while you play boxes: Same as the addon, All, Important only or None, for that feature alone. The research and riding lines are important ones.
- **Needs LibFury 2026.12.11.04.**

## 2026.12.11.06
- **The Show removed button under the board is gone too.** Character Tracker settings > Characters to track puts characters back, one by one or with Turn all on.

## 2026.12.11.05
- **Settings: the Show removed characters button is gone from the Board box.** Characters to track does the same with Turn all on, and turns characters on one by one too.

## 2026.12.11.04
- **Characters to track lists every account on this PC,** each under its own name, not only the one you are on. Another account's list is the one it saved at its last logout; what you pick for it counts when that account logs in. Turn all on and Turn all off cover every account.

## 2026.12.11.03
- **Tabs to track (new box in Character Tracker settings):** pick the tabs you use. A tab you turn off leaves the board at once, and after a reload the addon stops reading what only that tab needs: no game events, no timers. Keep only Daily, for example, and the skill lines, collections and wallet are not read any more. What was read before is kept, so a tab you turn back on picks up where it left off. Every tab starts on, on new and existing installs. Turn all on and Turn all off buttons.
- **Characters to track (new box in Character Tracker settings):** a checkbox for every character on the account, with Turn all on and Turn all off. A character you turn off leaves the board and is not read when you log in on it.
- **Changed: right-click > Remove from board now turns the character off,** the same as unticking it. Before, logging in on a removed character put it back on the board; now it stays off until you turn it back on (Characters to track).
- When you close the settings page after one of these changes, a pop-up asks to reload now or leave it for your next login.

## 2026.12.11.02
- **Fixed: the buttons under the board were too narrow.** "Copy for Discord" read "Copy for Dis", the Account drop-down lost its megaserver and arrow, and the buttons sat edge to edge. Every button is as wide as its text again, with room each side. Needs LibFury 2026.12.11.02.

## 2026.12.11.01
- **Same list controls as every Fury addon:** the account picker is now an **Account** drop-down at the bottom left, with a ticked box in front of the account on the board. The small menus in the cells (your own picks) mark the pick with a ticked box too, not by color alone.
- **Search box:** beside the Account drop-down: type part of a name, or anything a column on the tab says, to show only those characters. The totals row counts what is shown.
- **Buttons:** the actions sit on the right, with Copy for Discord and Export to Excel last.
- **Research timers:** every heading sorts (click again to turn it around, a third click goes back to what needs you first; remembered), and the window has a search box.
- **Needs LibFury 2026.12.11.01.**

## 2026.12.08.03
- **Tidy, nothing changes in the game:** removed two leftover names a code checker (luacheck) pointed out that nothing used (Companions, Weekly).

## 2026.12.08.02
- **Guided setup on the addon page:** the ESOUI page and the README now have a "Guided setup: Start here" part near the top: what the Start here guide walks you through, and how to open it again. Nothing changes in the game.

## 2026.12.08.01
- **One window texture for all Fury addons:** the worn window texture now comes from LibFury, so this addon no longer carries its own 1 MB copy. Needs LibFury 2026.12.08.01; in Minion, update LibFury too.
- **Slash commands:** /furyct is this addon's own command and always works. /fct still works as before, unless another addon already uses it; then that addon keeps it.
- **Tidy:** the retired Fury's Addons Menu is no longer looked for.
- **Version numbers are now the date:** this build is 2026.12.08.01 (year, month, day, build of that day). Nothing else changes about updates.

## 1.9.28
- **Opens in front:** a window you open, the Start here guide included, now comes up in front of every other Fury window that is already open, whichever addon it belongs to. Clicking a window brings it to the front too. Before, it could open behind another one.
- **Fixed in the Start here guides:** a long switch name with a (suggested) tag ran into the row under it. The row now grows to fit.
- **Needs LibFury 1.0.5 or newer.** In Minion, search for LibFury and update it.

## 1.9.27
- **Start here guide, friendlier:** a new "How to read the board" step (the colors, hovering, sorting, the dim rows), and the last step names the switches you have on. The guide now says plainly that the board needs nothing turned on.
- **Every choice is yours:** Research finished, Riding lesson ready and Summary at login carry a (suggested) tag in the guide; each still starts off until you click it.
- **Settings:** the Alerts while you play box says on or off after its name, the Windows tools box is spelled the same as in the other Fury addons, and with Fury's Command Center installed a Command Center tiles box says where this addon's tiles are set.
- **Needs LibFury 1.0.4 or newer.** In Minion, search for LibFury and update it.
- **Nobody's saved settings change.** Only where things sit and what they are called.

## 1.9.26
- **Start here is now a first-time guide:** the Start here button on the board opens a short walkthrough, one step at a time, with the real switches in it: the research and riding alerts, the summary at login, opening the board at login, and the Windows Tools. It opens by itself with the board the first time on a new install. Back, Next and Skip at the bottom; every choice is also in Character Tracker settings.
- **The one-page guide is still there:** it is now called "How the board works" (button on the last step of Start here, or `/fct guide`).
- **Needs LibFury 1.0.3 or newer.** In Minion, search for LibFury and update it.
- **Nothing new to turn on.** No setting changed.

## 1.9.25
- **Stealth mode:** the Total row under Gold on the Wallet tab now reads ••• too.
- **Nothing new to turn on.** No setting changed.

## 1.9.24
- **Stealth mode:** while LibFury's Stealth mode is on, hidden accounts are left out of the account picker (the board goes back to yours), and gold on the Wallet tab reads •••.
- **Nothing new to turn on.** No setting changed.

## 1.9.23
- **Shared helpers moved into a library:** the Fury Night look, tips, pop-ups and the other helpers every Fury addon shares used to be copied into each addon. They now come from one library, LibFury, so a fix there reaches every Fury addon at once. Nothing looks or works differently.
- **New required library:** LibFury. In Minion, search for LibFury and install it (Minion 3 does not install libraries for you). Without it, the game won't load this addon.
- **Nothing new to turn on.** No setting changed.

## 1.9.22
- **Board opens faster, part 2:** every cell also made its own violet tile and progress bar the first time the board opened, though most cells never show one. They are now made only when a cell needs one. The hover handlers are shared by every cell instead of made per cell.
- **Nothing new to turn on.** No setting changed.

## 1.9.21
- **Board opens faster:** each row made 16 cells, three controls each, the first time the board opened, even on tabs with fewer columns. Rows now make only the cells the tab uses. The click and hover text of each cell are also set once instead of at every redraw.
- **Nothing new to turn on.** No setting changed.

## 1.9.20
- **Brag card, full notes:** the small line under each tile (like "7 crafts at 50 + every trait") now has the whole tile width, so it no longer ends in "...". The percent moved onto the bar line, and the tiles are a little taller.
- **Brag card, solid background:** the card now draws above the board and its middle is solid, so the board no longer shows through it in screenshots.
- **Nothing new to turn on.** No setting changed.

## 1.9.19
- **Crisper text on light buttons:** the light violet buttons (Yes, Start, Send and the like) drew their dark text with a shadow under it, which made it look blurry. Their text now has no shadow, so it reads sharp. Dark buttons are unchanged.
- **Nothing new to turn on.** No setting changed.

## 1.9.18
- **Fixed:** an error when you hovered over a text box that has a hover tip.
- **Nothing new to turn on.** No setting changed.

## 1.9.17
- **Sharper numbers on the violet tiles:** the dark numbers on a maxed (violet) cell no longer have a shadow behind them, so they read crisp instead of blurry.
- **Nothing new to turn on.** No setting changed.

## 1.9.16
- **Fury's Command Center, Bridge tab:** the "Coming up" list now shows the next research to finish and the next riding lesson for every character on the account, not only the one you are on. Needs Command Center 1.0.20 or newer; without the Command Center nothing changes.
- **Nothing new to turn on.** No setting changed.

## 1.9.15
- **Resize the board:** drag any edge or corner to make the board wider or taller. It can't get smaller than before or bigger than your screen, and it remembers the size. Columns share out the extra width; a taller board shows more characters.
- **Nothing new to turn on.** No setting changed. Until you drag a window, it opens at its old size.

## 1.9.14
- **Room for numbers:** the board's number columns take room from columns that have some to spare, so wider digits are no longer cut short. Timers: Time left is wider. Details: values are wider (the window is 24 pixels wider). Brag: the percent has more room.
- **Search boxes:** the text you type and the grey hint in every text box use the header font too.
- **Nothing new to turn on.** No setting changed.

## 1.9.13
- **Prose Antique everywhere:** lists, tables, numbers and every other text the addon draws now use the header font too, at the same sizes as before.
- **Nothing new to turn on.** No setting changed.

## 1.9.12
- **A worn, in-game look, same colors:** the windows now use a worn backdrop that fades out at the window's edges in place of a frame line, in the Fury Night colors, the same look as Fury's Quality of Life 1.0.23. Settings windows built by the shared look use the game's own check box, slider and dropdown list.
- **One font:** window titles, headings, tabs, buttons and hover tips use the header font (Prose Antique).
- **Softer buttons:** buttons have a faint outline that brightens under the mouse.
- **Nothing new to turn on.** No setting changed.

## 1.9.11
Fix for the new look.
- **Text boxes:** the game's soft frame ran into the text inside the box. Every box is now a flat dark field with a thin edge and room around the text.

## 1.9.10
A new look, same colors. Nothing new to turn on.
- **Its own icon:** two characters, in the title bar and on the settings page.
- **Times** follow the clock picked in Fury's Command Center settings > Dates and times (12 or 24 hour). Without the Command Center: 12-hour.
- **Buttons** are flat Fury Night buttons that light up under the mouse, and every text box looks the same: dark, with an edge that turns violet while you type.
- **Hover tips** are drawn in the addon's own colors, in place of the game's tooltip.
- **Confirm pop-ups** are drawn in Fury Night colors: Enter confirms, Esc cancels.
- **Windows fade in** when they open (0.12 seconds).
- **Settings:** the boxes are sorted A to Z, and the page title matches the windows.

## 1.9.9
- **Less work at login.** The companion tracker and the writ tracker each read your whole list of finished quests at login. They now share one read.
- **Less work in combat.** The gear and wallet trackers were woken by every small item change, such as armor wearing down with each hit or a charge used on a weapon, and read things again each time. They now only wake when an item is really gained, lost, moved or changed. What the board shows is the same.

## 1.9.8
- **Fury's Command Center inbox:** with the Command Center's inbox turned on (Command Center 1.0.8, starts turned off), the alerts while you play ("Research done", "Riding lesson ready") also leave a line there. Click the line to open the board.

## 1.9.7
- **New Fury's Command Center tile, Ready for you** (starts turned off; turn it on in the Command Center's settings): one number for the things waiting on this account, with the list when you hover it: characters with a free research slot, riding lessons ready, daily random rewards still waiting on the character you are on (dungeon, battleground, Tales of Tribute), characters with skill points to spend, and weeklies left (weekly endeavors, and the weekly trial and arena with no score yet). Click opens the Research tab, Shift+click the other tabs.

## 1.9.6
- **Settings page in boxes:** each feature now sits in its own box that opens and closes (Alerts while you play, Board, Windows Tools), the same look as every Fury addon. Start here and Open the board stay at the top, More from Fury stays open at the bottom. The export and the offline viewer are inside the Windows Tools box. Nothing else changes: every setting keeps its value.

## 1.9.5
- **Research tab:** the bottom row under Slots no longer says "0/20" when every character has finished all research. It now counts only the characters that still have traits to learn, and shows a dash when none do.
- **Wallet & CP tab:** the Total row no longer shows "0/20" under the Champion Point trees. Champion Points are shared by the account, so those cells are left blank.
- **Roles & gear tab:** the bottom row no longer says "Maxed on" with nothing after it. The Wearing column is wider (the Note column is narrower; hover a note to read all of it), and "Perfected" is shortened to "Perf." so two sets fit. Hover a cell for the full names.
- **More from Fury** now lists Fury's Tank Tools.

## 1.9.3
- **Fury's Command Center isn't installed?** A small panel beside this addon's window says what it is and how to get it: in Minion, search for Fury's Command Center, or open its ESOUI page or copy the link. It shows only while the window is open and never pops up by itself. "Don't show again" hides it in every Fury addon.
- **More from Fury** now lists Fury's Command Center.

## 1.9.2
- **Fury's Command Center** (coming soon, optional): with it installed, this addon shows its writs still open today and the daily endeavors left, on the Command Center's strip and on its card. Without it nothing changes.

## 1.9.1
- **Fury's Addons Menu is now optional.** This addon no longer needs it to load. With it installed you still get the Fury sidebar, `/fury` and the title-bar icons; without it everything else works the same. Fury's Addons Menu is being replaced by Fury's Command Center soon.

## 1.9.0
- Shared code update: Fury's addons now load their saved settings the standard way. Nothing changes for you.

## 1.8.9
- **Fury's Addons Menu is now a required library**, like LibAddonMenu-2.0, so it shows in the game's Required Add-Ons list. Install it from ESOUI or Minion (Minion 3 does not install libraries for you). It gives all of Fury's addons the Fury sidebar and `/fury`.

## 1.8.8
- The manifest lists Fury's Addons Menu as an optional library without a version check, as ESOUI asks (the game does not check versions there).

## 1.8.7
- **The Fury sidebar now lives in Fury's Addons Menu.** The sidebar, the `/fury` list and the other Fury addons' icons in the title bar used to be copied into every Fury addon; that code now lives only in the optional library Fury's Addons Menu (1.3.0 or newer), as the ESOUI team suggested. With the library installed nothing changes for you and your sidebar settings carry over. Without it, this addon works the same, just without the sidebar, `/fury` and those title-bar icons.

## 1.8.6
- **Fury's Addons Menu is now a separate library.** The Fury sidebar's key and saved settings used to ship as a small folder inside every Fury addon. At the request of the ESOUI team it is now its own download, Fury's Addons Menu. It is optional: install it to keep the sidebar's key and to have the sidebar remember its settings. Without it, `/fury` and the sidebar still work. Your sidebar settings and your key carry over once it is installed.

## 1.8.5
- **Finished writs stay finished.** A writ you hand in now always shows as Done, even when the game doesn't tell the addon about the hand-in. When a writ taken today leaves your journal, the addon counts it as handed in. It also reads your writs again whenever you finish a quest and when you log out or switch characters.
- **Alchemy writs are read right.** An alchemy writ could be taken for another craft's writ, so its column stayed "-". On an English client the writ's name now decides which craft it is.
- If the game crashes, anything since your last logout, character switch or reload is still lost. The game saves addon data only at those moments.
- Windows Tools 1.8.5: no change, same version number as the addon.

## 1.8.4
- **Smaller version number.** The version in the title bar is now in small print, the same in every Fury window, so the name and your other Fury addons' icons stand out.
- Windows Tools 1.8.4: no change, same version number as the addon.

## 1.8.3
- **Title-bar icons moved to the left.** The row of your other Fury addons' icons now sits on the left of the title bar, between the addon's name and its version, the same in every Fury window. On the right it could cover other controls, such as Invite by code on the Guild Toolset's Events tab.
- Windows Tools 1.8.3: no change, same version number as the addon.

## 1.8.2
- **The sidebar shows only with your cursor out.** The Fury sidebar can only be clicked in cursor mode, so it now hides while you play without the cursor and comes back when the cursor does. A new box in the list (`/fury menu`), "Show the sidebar without the cursor too", keeps it on screen all the time.
- Windows Tools 1.8.2: no change, same version number as the addon.

## 1.8.1
- **Your other Fury addons in the title bar.** Every Fury addon's window now has a row of small icons in its title bar, one per other Fury addon you have installed. Left-click an icon to open that addon, right-click for its settings. Icons that don't fit in a narrow window are left out.
- **Slimmer sidebar.** The Fury sidebar is now about half as wide, with small icons. A new box in the list (`/fury menu`), "Bigger sidebar icons", brings the big ones back.
- Windows Tools 1.8.1: no change, same version number as the addon.

## 1.8.0
- **The Fury sidebar.** A slim bar of icons, one per Fury addon you have installed, that can stay on screen: left-click an icon to open that addon, right-click for its settings. Type `/fury` or press the key (Controls > Keybindings > Fury's Addons, now named "Show or hide the Fury sidebar") to show or hide it, and drag its violet line to move it. The gear on it, or `/fury menu`, opens the list of your Fury addons with the sidebar's options: a row or a column, lock in place, hide in combat. The sidebar starts turned off.
- Windows Tools 1.8.0: no change, same version number as the addon.

## 1.7.6
- **One key for the Fury addons menu.** "Open the Fury addons menu" now shows once in Controls > Keybindings, under Fury's Addons, instead of once under every Fury addon. If you had set a key for it, set it again there.
- Fury's Guild Management Toolset is now called **Fury's Guild Toolset**; More from Fury and the Fury addons menu show the new name.
- Windows Tools 1.7.6: no change, same version number as the addon.

## 1.7.5
- **More from Fury** now lists Fury's Quality of Life, a new addon of small comforts: Select all on the deconstruct screens, a fishing bite alert with the right bait, a queue alert and a lock for everything you wear.
- Windows Tools 1.7.5: no change, same version number as the addon.

## 1.7.4
- **The Fury addons menu.** Type `/fury`, or set the key "Open the Fury addons menu" (under this addon in Controls > Keybindings), for a small window that lists every Fury addon you have installed, each with an Open and a Settings button.
- Windows Tools 1.7.4: no change, same version number as the addon.

## 1.7.3
- **New Weekly tab.** The weekly leaderboards. The first two columns are this week's trial (some weeks a group arena) and this week's arena challenge, titled with the names the game gives them, then Infinite Archive (solo and duo) and battlegrounds. Each row shows which characters ran what this week, and the reward tier earned in the Cyrodiil home campaign. The bottom row is the account's best score and place on each leaderboard, because a leaderboard keeps one entry per account. Amber means the score is outside the top 500, where the leaderboard rewards go, or has no place, so you can see which run to redo. The line above the columns counts down to the reset and lists what needs a better run. Log in on a character to read its account's scores.
- The Weekly tab asks the game for this week's leaderboards by itself, a few seconds after you log in, so the names, scores and places fill in without opening the game's leaderboard window (about 15 seconds).
- **Daily tab tidied.** Class and Trials moved out to make room. New **Free slots** column (free research slots, amber when one is waiting) and the daily Tales of Tribute reward next to the dungeon and battleground ones.
- **The Todo List is gone.** The Daily tab shows the same things in a better layout. Its button and key went with it. `/fct todo` now opens the Daily tab.
- Daily tab: the hover texts now say that the first random dungeon and battleground of the day carry a large XP bonus.
- Amber is now a color on the board: something is waiting on you.
- The tab row makes room by itself when a tab is added.
- Windows Tools 1.7.3: the offline viewer has the Weekly tab and the tidied Daily tab.

## 1.5.8
- **One shared library file.** Chat lines, the welcome line and confirm pop-ups now come from the same file every Fury addon carries, next to the look, Start here and More from Fury, so all of them stay identical. Nothing changes in how the addon works, and it still needs no other addon.

## 1.5.7
- **More from Fury.** The Start here page and the settings page now end with a short list of my other addons; click one on the Start here page, or its button in the settings, to open its ESOUI page (the game asks first). No chat lines, no pop-ups.

## 1.5.6
- **One look across all of Fury's addons.** Every window now has the same header as the Guild Toolset: the name with its version, a **Start here** button right after it, the settings gear and the close button at the right, and a hover tip on each.
- The version moved into the board's title, and the Start here button moved next to it.
- Close buttons on every window have a hover tip.
- Chat lines start with [Character Tracker]. `/fct help` starts with "commands:".
- Keybinds are named "Open/close ..." like the other Fury addons. The settings page links to the addon's ESOUI page.

## 1.5.5
- **Who needs me is now the Todo List.** Open it with the button under the board, a key, or /fct todo.
- The Todo List shows writs for every character that is certified for them, not only the ones that did writs lately.
- The chat list of characters that still need a login moved from /fct todo to /fct unread.

## 1.5.4
- **Class** tab: class mastery is no longer listed as a line to track. It is not earned, it comes with a pure class build, so a new **Build** column says Pure or Subclass instead, and a character's details say which it is.

## 1.5.3
- The export texts now say where Auto Export is turned on: it is the file Turn On Auto Export.cmd in the Windows Tools folder, not a setting in game.

## 1.5.2
- **Class mastery** is shown the way the game counts it. It is not a skill line with a rank, so it no longer shows as 1 / 50: the Class tab lists it as "(mastery)", and the hover and the character details show its Class Mastery Points and whether it is off because the character is subclassing. Only the character's own class mastery is listed, once it is open.
- **Public dungeons** on the Skill points tab now counts group events, the thing that gives the skill point. It used to count dungeons finished in the zone guide, which goes by their quests, so a character could show 31 of 36 with every group event done. Hover a cell for the group events still to do.
- **Who needs me** counts a writ for every craft the character is certified for, so a writ you skipped yesterday is still on the list today. A character is listed for writs if it did any writ in the last 14 days. Until you log in on a character once to read its certifications, all seven count.
- Nothing reloads the UI without asking: /fct export and the export button in the settings now show the same warning as the button on the board, with Cancel.
- **Skill points** tab: the Guilds and World columns are gone from it. They count maxed skill lines, not skill points, and they are still on the Overview tab.
- Log in once on a character with class mastery to read its points; until then it shows as open.

## 1.5.0
A big update: easier for a new player, lighter on the game, and a lot more on the board. Your characters, picks and settings carry over. **Log in on each character once** to fill the new columns; until then they show a dash, and the line above the board says how many are left.

New player friendly
- **Start here** page: getting your characters on the board, what the colors mean, what each tab is for, and the alert switches, on one page. It opens once on a new install; after that use the Start here button on the board or /fct start.
- Every character on the account is on the board from the first login. The ones not read yet are dim rows that say what to do: log in on each once.
- **Everything starts turned off** on a new install: the research and riding alerts, the login summary and opening the board at login. Turn each on with one click on the Start here page or in the settings. If you already use the addon, your settings stay exactly as they are.
- Plainer words everywhere, and a hover text on every tab, column title, cell and button.

New on the board
- **Class** tab: level, race, alliance and the three class skill lines each character is using, with subclassing (hover a line for the class it comes from). Other class lines the character has trained are listed beside them.
- **Skill points** tab: where the points still to earn are. Skyshards (hover for the zones that still have some), public dungeon group events and Alliance War rank.
- **Progress** tab: what each character gained in the last 7 and 30 days: gold, hours played, skill points, achievement points and traits. It starts counting with this version.
- **Daily** tab: crafting writs are now found on every game language. New columns for the daily dungeon and battleground rewards and for trial quests handed in this week. The line above shows your daily and weekly Challenges.
- **Roles & gear** tab: a Wearing column shows the sets each character had on when it was last read (hover for every slot), and a Note column holds anything you want to remember about a character.
- **Wallet & CP** tab: the line above now also shows what the whole account shares, such as Undaunted Keys, Seals of Endeavor, Archival Fortunes, Crown Gems and Crowns.
- **Companions**: hover the Companions cell for each companion's level, and open a character's details for rapport. Both show for a companion once you have had it out.
- **Who needs me** (button under the board, /fct needs, or a key): one list of what your characters are waiting on you for. Writs to do or hand in, riding lessons, free research slots and full bags.
- **Your own row order**: right-click a row, Move up or Move down. A third click on a column title goes back to your order.
- **Copy for Discord**: the tab you are looking at, or one character from its right-click menu, as text ready to paste into Discord.
- Character details now have a daily checklist, class lines, skill points still to earn, worn gear and progress over time.
- A renamed character keeps its row.

Looks
- Flat tabs across the top, a bar behind each number that shows how far along it is, and class and alliance icons.
- The board, details, Who needs me, research timers and brag card windows share one look and remember where you put them. Reset window positions in the settings puts them back.

Lighter on the game
- After the first read, the addon reads only what changed. A skill rank-up re-reads the skill lines and nothing else, about one twentieth of the work of a full read.
- Nothing is read while you are in combat; it waits until the fight is over.
- A burst of changes (learning twenty recipes in a row) is one read, not twenty.
- The rows for the Excel file are built once, when you log out, instead of after every read.

Windows Tools 1.5.0 (separate download, /fct tools)
- **Get the new tools with this version.** The 1.4.1 tools cannot read what 1.5.0 saves.
- The offline viewer now runs the addon's own board files, so it shows exactly what the game shows: every tab, Start here, Who needs me, research timers, the brag card, details and Copy for Discord.
- New **Save for Excel** button in the viewer: a CSV of the account on screen, with no export or reload in game.
- The viewer and the Excel export read both megaserver folders (live for NA, liveeu for EU).
- The Excel file has an Account and a Server column in front, and one row per character for every account.
- The viewer includes Fengari, an open-source Lua engine (MIT license), to run the addon's files in your browser.

## 1.4.1
- Windows Tools 1.4.1, offline viewer fixes:
  - Fixed: on the Daily tab, a character who had turned in all seven writs showed Jewelry as not done (6/7), and when the first few writs were done the others could land in the wrong columns. The viewer now reads every writ under its own craft, the same as in game.
  - The viewer window now opens in the middle of your browser, up and down as well as side to side, and stays centered when you resize the browser. Drag it if you want it elsewhere; it opens centered again next time.
- Nothing changes in game.

## 1.4.0
- New button in Settings > Addons > Fury's Character Tracker: "Get the Windows Tools" opens the download page for the offline viewer and Excel export in your browser (the game asks first). /fct tools does the same, so there's no more hunting for the link on the addon page.

## 1.3.2
- Fixed: the violet "maxed" tile was hidden on every other row and on the row under the mouse, leaving dark text on a dark row. The tile now shows on every row, on every tab of the board.

## 1.3.1
- Code cleanup for the ESOUI addon check: the addon's one global table is now named FurysCharacterTracker (was FuryCT), and its window and control names start with FurysCharacterTracker_, so they can't clash with other addons.
- Your roster, picks and settings carry over unchanged (saved variables keep their name), and so do your keybinds.

## 1.3.0
- New look, "Fury Night", shared by all of Fury's addons: deep blue-black windows with an indigo frame, a soft glow behind the title, a violet line under it and a character icon beside it. Titles use the game's book font (Prose Antique).
- Blue column headers, striped rows, and the row under the mouse lights up.
- The "ready" color is now violet instead of gold; research timers that need you are amber.
- The Brag window uses the same look, with a larger Prose Antique title.
- Chat messages and the settings title use the new violet color.
- Nothing about what the addon does or your settings has changed.

## 1.2.2
- The offline viewer and Excel export helper (Windows scripts) are now a separate download, Fury's Character Tracker Windows Tools, linked on the addon page. ESOUI asks that addon downloads hold only addon files. Nothing changes in game; the Export to Excel button works as before.
- Shorter description line in the addon manifest, so the game reads all of it.

## 1.2.1
- Shows as up to date in the game's Add-Ons list again (API version 101051, today's live game, plus 101052).
- Now asks for LibAddonMenu-2.0 version 43 or newer, the current release.
- Chat lines go straight to the game's chat router (code cleanup for the ESOUI addon check).

## 1.2.0
- Settings page (gear on the board, Settings > Addons, or /fct settings): alerts, login summary, open the board at login, reset window positions, export. Now requires LibAddonMenu-2.0.
- Daily tab: crafting writs per character (started, ready to deliver, done since today's reset at 10:00 UTC on NA and 03:00 UTC on EU), and when each character can take its next riding lesson.
- Wallet & CP tab: gold, Tel Var, Alliance Points, writ vouchers and bag space per character with totals; bank, transmute crystals and bank space on the line above; Champion Points spent per tree.
- Alerts while you play: a chat line when research or a riding lesson becomes ready on any character, any account. /fct alerts on | off.
- Character details also show the Daily and Wallet & CP sections.
- Click a character on the board for a details window: picks, progress, every skill line, research with timers and missing traits.
- Windows you open (brag card, research timers, details) come to the front, and a window you click comes to the front.
- Research timers window (button on the board, /fct timers, or a key): every research in progress with character, craft, item, trait, time left and when it finishes, soonest first; finished and idle slots listed at the top.
- Account and megaserver picker on the board: see any account that plays on this PC, on NA or EU. The brag card follows it.
- Offline viewer (Windows): "Open Offline Viewer.cmd" shows every saved account, character and research timer in your browser, no game needed.
- The research-finished line at login covers every account and megaserver.

## 1.1.0
- New Research tab: traits known per craft, research slots busy, and time until the next research finishes. Hover a craft for running research and every missing trait per item.
- Research timers count down live for every character, not just the one you are on.
- /fct research lists slots and timers in chat; at login, a line names characters whose research has finished.

## 1.0.1
- Version number shown in the game's Add-Ons list and on the brag card

## 1.0.0
First public release.
- Board with Overview, Weapons, Armor, Guilds & AvA, World, Crafting, Collections, and Roles & gear views
- Reads every character from the game at login and after progress; Vampire/Werewolf keep their best rank
- Skill points counted the way the game counts them (subclass skills cost double)
- Scribing (grimoires + scripts), motifs, recipes, furnishing plans, companions (per character), riding, achievement points
- Role and gear picks from dropdowns; never reads what a character is wearing
- Brag card with % complete, sized for screenshots
- /fct todo lists characters that still need a login
- Export to Excel, with an optional Windows helper that writes the CSV by itself

# Changelog

## 2027.01.01.02
- Start here, last step: "One more thing to explore" now tells you about settings profiles and where to find them. It named the three switches that step 2 already shows.
- A reload of the UI is enough.

## 2027.01.01.01
- **New switch: copy Guild Toolset's "Guilds to get alerts from", or keep it per account.** It is under 3. What to copy and starts turned off: each account keeps its own ticks, the same for all its characters, as it has been since 2026.12.27.03. Turned on, your other accounts get your main's list. Undo puts an account's own list back.
- If an older version replaced the list on one of your accounts, tick the guilds there once more; they stay now.
- A reload of the UI is enough.

## 2026.12.30.01
- **Window spots in a profile now include the chat windows and Loot History of Fury's Quality of Life.** They move at once, without a reload. That addon keeps one spot for the whole PC, so they move for every account until you go back to normal. Needs Fury's Quality of Life 2026.12.30.02.
- A reload of the UI is enough.

## 2026.12.29.07
- While a character is on a profile, your other characters say so in chat at login, if they would have saved or copied something. So a forgotten profile no longer pauses syncing without a word.
- How it works and the README now say to play in one game window while a profile is on. A second window that was open before the switch can overwrite your saved normal setup.
- A reload of the UI is enough.

## 2026.12.29.06
- **Saving a profile now switches you to it.** Type a name and press "Save and switch to it". How things were at that moment stays your normal setup. Then change what you like and press Update.
- Update names the profile in its question, so it is clear what you save over. Saving under a name that exists already asks the same.
- The compare list says "Normal spot" and "Moved" for a window that sits elsewhere.
- A reload of the UI is enough.

## 2026.12.29.05
- Fixed: with a chat addon that remembers the chat window's place, the chat window went back to its old spot after a profile switch or a copy of the window spots. A reload of the UI is enough.

## 2026.12.29.04
- **New: settings profiles.** The /fas window has a second tab, Profiles. Save the game's own settings under a name, such as Recording, and switch the character you are on between them. You tick what a profile holds: game settings, keybinds, chat look, window spots and sound. "Back to normal" puts back exactly what the character had before the first switch.
- While a profile is on, no snapshot is taken and nothing is copied on any account on this PC, so a profile never ends up on your other characters.
- The tab lists what is different between two profiles, and marks the settings the game keeps once for the whole PC.
- New commands: /fas profile NAME and /fas normal.
- Not in it yet: the Video page.
- New files, so the game has to be restarted once. A reload of the UI is not enough.
- Size: the Profiles tab and its texts are new.

## 2026.12.29.03
- **Start here now covers one account with several characters.** Step 2 has the three switches that give every character on the main account the same game settings, keybinds, and chat and meter spots. They were only in settings, so new players missed them and had to log in again. Step 1 says the addon works for one account as well as several. Thanks to the guild member who reported it. A reload of the UI is enough.

## 2026.12.29.02
- **New players notice Start here.** On a new install the Start here button is bright until the guide is finished, says "Continue: step 2 of 7" when you stopped on the way, and the settings window asks "New here?" on top. Skip closes the guide. Nothing changes if you already had the addon.
- Needs LibFury 2026.12.29.08. A reload of the UI is enough.

## 2026.12.29.01
- **New settings window.** Settings > Addons > Fury's Account Sync now starts with a big button, "Open the settings window". The window holds the same settings as short rows: the small buttons at the end of a row turn it on or off, a click on a row shows the rest of its settings on the right, and there is a search box and "Only what is on". "What to copy" and "Which addons" are pages of their own there, one row per tick box, so the long addon list can be searched and cut down to what is ticked. The gear on the addon's window opens it, and the gear on the settings window opens the page under Settings > Addons. No setting changed. Needs LibFury 2026.12.29.02. A reload of the UI is enough.

## 2026.12.28.01
- The first login of an account with this addon no longer writes a line into chat. It shows the small welcome pop-up with a button that opens the window. With an older LibFury it is still a chat line.

## 2026.12.27.04
- Guild Toolset: the Guild rules (bank alert limits, bank space, inactivity, milestones) of a guild your main account isn't in now stay as you set them on each account. Before, every copy put them back to the main account's general ones.

## 2026.12.27.03
- Guild Toolset: each account now keeps its own list of guilds to get alerts from, and its own choice of whether a report opens at login. Before, they were copied from the main account, and guilds you had turned off on another account came back on.

## 2026.12.27.02
- Tidied up the code: long files and functions are split by job. Nothing you see or do changes.

## 2026.12.27.01
- Builds page: in French, Spanish and Russian the words beside a tick box ran over the next tick box. A box now starts after the words of the one before it.

## 2026.12.26.01
- **Watch the intro video** is on the first and the last step of Start here. It opens the video in your browser, and the game asks first.

## 2026.12.25.02
- The tips of the window's buttons and the hints in its two text boxes are now in your game's language. They were always in English.

## 2026.12.25.01
- New **Start here** guide: 7 steps in plain words instead of 10, about 2 minutes. Each step has one idea, the real switches with a short line under each, and a button to try things. Dots show where you are, and Skip goes to the last step. The last step tells you what to do next on this account and what is ticked to copy. Nothing was removed: what left the guide is still in the settings.

## 2026.12.24.02
- Tidier code, nothing you see changes: every finding of the addon checker is fixed (long lines, crammed lines, small helpers the game already has).
- The part boxes on the main tab get their mouse handlers from a template, so the window opens with fewer slow game calls.

## 2026.12.24.01
- The window can be resized by dragging an edge; the size is remembered.

## 2026.12.23.06
- The copy report kept across the reload is saved as lines, so a long report can no longer pass the game's limit for one saved string. README: the ZeniMax disclaimer the Add-On Terms ask for. Nothing changes in game.

## 2026.12.23.05
- Code tidy only: long lines wrapped and crammed lines opened up. Line breaks only; the compiled code is the same. Nothing changes in game.

## 2026.12.23.04
- Nothing changes in game. Fifteen functions that nested four to seven levels deep were untangled so the code is easier to read; loading a build and planning a key copy are now made of small named steps.

## 2026.12.23.03
- Nothing changes in game. The comments in the code were shortened and tidied; the longer explanations moved to docs/CODE-NOTES.md on GitHub.

## 2026.12.23.02
- Windows tool 0.2.15: a "Server: NA / EU" box at the top when this PC has saved files for both megaservers. Picking the other server opens the tool again on that server's folder. The addon itself is unchanged.

## 2026.12.23.01
- Copying Guild Toolset settings no longer overwrites another account's rank snapshot and its records of who left a guild. Each account keeps its own.
- The look for addons that are not on the settings list no longer runs after every login. It runs ahead only on accounts that copy addon settings, last in line, and otherwise when you open the settings page or the report.
- Windows tool 0.2.14: finds the EU megaserver's folder (liveeu), with its own backups; the backup made before a restore no longer removes an older backup (it could delete the one you picked); the texts no longer say the main account is never changed (the "Chat, meters, quest tracker, HUD" box also sets the main's other characters).

## 2026.12.22.05
- The same error came back for another game function ("PerformInterrupt"). The look now pauses only on saved settings tables, which can never be one of the game's private functions.

## 2026.12.22.04
- Fixed an error a few seconds after login or /reloadui ("Attempt to access a private function ... Rules.lua:234"), from the look for addons that are not on the settings list. It now never stops on one of the game's own private functions.

## 2026.12.22.03
- Smaller saved file, faster login. pChat keeps each character's chat window spot, and copying pChat's settings used to take the main's whole list to every account. Each account now keeps its own, and at login the characters that aren't on that account are dropped from its list (only when pChat is ticked for copying). On a 10-account PC this was about 5 MB loaded at every login.
- Undo addon copies now keeps what it needs for a week instead of a month (it was 3.8 MB of saved data on a 10-account PC).
## 2026.12.22.02
- Smoother first seconds after a login or /reloadui: the look for addons that are not on the settings list is now done in small pieces instead of one 0.3 second pause. Needs LibFury 2026.12.22.02.

## 2026.12.22.01
- The three warnings about another addon that keeps putting its own saved settings back no longer name that addon. They now say "another addon that syncs account settings", in all seven languages.

## 2026.12.21.08
- Text ids now start with SI_ like the game's own (thanks to Baertram). Nothing you see changes. Needs LibFury 2026.12.21.30.

## 2026.12.21.07
- With Fury's Command Center installed and its inbox on: a copy that runs by itself at login leaves a line in the inbox (copied, or what didn't take), so you see it even when chat scrolled past.

## 2026.12.21.06
- The same words work after every Fury command now: `/fas move` unlocks every Fury window on the game screen so you can drag it, and `options` or `config` open the settings like `settings` does. The help list ends with the same two lines in every Fury addon.

## 2026.12.21.05
- **Start here guide rebuilt.** 10 short steps in the order you do them: pick the main, take a snapshot, what to copy (the safe ones, then the careful ones), your other accounts, look then copy, same setup on all your characters, if something goes wrong, done. New in it: a real **Take snapshot** button, the third switch **Same game settings on all this account's characters**, and **Undo addon copies** and **Make a report line** as buttons. The long list of addons stays in settings > 4. Which addons; the guide shows how many are ticked.
- The guide no longer numbers its own steps a second time ("Step 1, 2, 3"), and its last step also says what is not ticked.
- The button reads **Make this account the main** in settings too, as it does in the window.
- New pages on ESOUI and GitHub, in all seven languages.

## 2026.12.21.04
- Copying a lot of game settings at once no longer makes the game stutter: they are now set a few at a time over several frames.
- Windows tool 0.2.13: its short-lived working copy of a file gets a unique name and is always removed, so no leftover .fas-new file stays in the SavedVariables folder.

## 2026.12.21.03
- The settings page opens quicker the first time: the look through your other addons' saved data is done ahead of time, while you stand idle after login. Needs LibFury 2026.12.21.05.

## 2026.12.21.02
- Smaller and faster to load: English texts load once (an English game read them twice before), the translator notes moved out of the addon to docs/lang-notes.txt on GitHub, and the language files use one table each. The language files are about a fifth smaller. Common words (Start here, Open settings, Clear, Select all and others) now come from LibFury, so they read the same in every Fury addon. English is unchanged; a few translated words changed to match the other addons.
- Code tidy (from Baertram's suggestions): fonts and the game language come from LibFury constants, action bar and trait numbers use the game's own constants, and the ESO theme for XML windows is one LibFury helper. Needs LibFury 2026.12.21.04. Needs a full game restart (new file lang/strings.lua).

## 2026.12.21.01
- Full code review, fixes: chat colors are only written where they differ (far fewer game calls on a sync); chat font size is applied to the open chat too; "Undo" of copied addon settings keeps the undo data of any addon it could not put back; the version shown in the addon matched an older build.

## 2026.12.20.01
- **Smoother translations.** Sentences in German, French, Spanish, Russian, Japanese and Chinese that were joined from older pieces were reread and reworded so they read as one natural sentence (word order, agreement, counts, punctuation). English is unchanged.

## 2026.12.19.07
- **Texts cleaned up for translators.** Sentences that were built from several pieces are now one whole text each (with whole singular and plural versions), and names the game already has (gear slots, settings pages, qualities, weekdays and more) now come from the game itself, so every language shows the game's own word. Fewer texts to load. English reads exactly as before.

## 2026.12.19.06
- **Translations use the game's own words.** German, French, Spanish, Russian, Japanese and Chinese texts now use the exact terms the game's client shows for its menus, windows, items, stats and qualities (for example German "Fundbericht", Spanish "gremio"). English is unchanged.

## 2026.12.19.05
- **German texts reviewed.** German wording corrected after a review, so terms match the game's own German. Every English text now carries a short note for translators. English is unchanged.

## 2026.12.19.04
- **New: Fury's Guild Toolset settings are copied.** Guild Toolset keeps its settings per account, so your other accounts stayed on its defaults. It is now on the list (FuryGMT_SV) and ticked to begin with. Its settings are copied: switches, ads, messages, limits and window spots. Each account keeps its own guild records (history, raffles, applications, bank alerts) and its own choice for what acts by itself: auto-demote, raffle confirmation mails sent automatically and welcome mails sent without a click. Fury's other addons already keep one set of settings for every account on the PC.
- The Windows tool is unchanged and still leaves Fury's addons alone.

## 2026.12.19.03
- **New: Theme box.** Pick "Fury's theme" or the "ESO theme" (the game's own look) for all Fury addons at once, or for Account Sync alone. Its window, reports and chat lines follow it after a reload of the UI. Needs LibFury 2026.12.19.05.

## 2026.12.19.02
- **New: German, French, Spanish, Russian, Japanese and Chinese.** The addon now shows its texts in the language your game client uses. Every text moved into lang/en.lua, with one file per language next to it. These are first translations, using the game's own terms where possible; better wording is welcome. English is unchanged.
- The report line for bug reports stays in English.
- Needs a full game restart (not just /reloadui) the first time, because new files were added. Needs LibFury 2026.12.19.04 or newer.

## 2026.12.19.01
- **Guide:** the README and addon page now describe the Same game settings switch (Copy settings here, /fas game). Nothing changes in the addon.

## 2026.12.18.03
- **New names:** Texts now say Fury's Armory Toolset (Fury's Armory's new name).

## 2026.12.18.02
- **Same game settings on all this account's characters** (new switch in Account Sync settings > 1. Main account, starts turned off). The game keeps its settings per character, so a setting changed on your main character (Loot History, for one) stayed as it was on your other characters. With this on, every other character on the main account takes the main character's game settings and chat colors, text size and fade at login. It follows the pages ticked under 3. What to copy. No reload needed. Also a "Copy settings here" button and /fas game.

## 2026.12.18.01
- **Start here guide rewritten.** Plain words, 10 steps: make this your main, keys and chat layout from the main, your other accounts, what to copy, which addons, copy it, if something goes wrong, the Windows tool. Try-it button opens the window.
- README rewritten as a full plain-language guide.

## 2026.12.17.04
- **Review fixes (ESOUI addon check):** Account Sync now asks for LibFury 2026.12.17.06 or newer (the one on ESOUI now). Nothing changes in what the addon does.

## 2026.12.17.02
- **Builds: a moving notice.** The builds section in /fas and its settings box say that character builds are moving to Fury's Armory, which has better build features (full skills, attributes and champion points, gear from the bank, more builds than armory slots). Shown to everyone, with or without Fury's Armory.

## 2026.12.17.01
- **Character builds move to Fury's Armory.** With Fury's Armory installed and turned on, it brings your Account Sync builds over by itself (as shared builds every character can load), and the builds section here steps aside. Your saved builds are never changed or deleted, so turning Fury's Armory off brings the section back. Without Fury's Armory nothing changes.

## 2026.12.13.01
- **Review fixes (ESOUI addon check):** the window icon is now a compressed texture (DXT5, 4 KB instead of 16 KB; looks the same). The champion star answer is only listened for while a build load waits for it, instead of from the moment the addon loads. One needless fallback in reading champion stars is gone, and a variable in the keybind copy has a clearer name. Nothing changes in what the addon does.
- **Needs LibFury 2026.12.12.08** (the current one). In Minion, update LibFury too.

## 2026.12.12.03
- **Minimap on the list:** Votan's Minimap settings (place, size and look) can now be copied. Tick it in Account Sync settings > Which addons. Its per-character part (map shown or hidden) stays as each character has it.
- **Windows tool 0.2.11** knows it too.

## 2026.12.12.02
- **Settings fit again:** the buttons in Account Sync settings have shorter names so they no longer get cut off, and the new switch has a shorter name too.
- **Same chat window and meters on all your characters** (new, starts turned off): the game keeps the chat window's place and size, the frame rate and ping meter and the quest tracker per character, so on your main account each character could have them somewhere else. Tick "Same chat and meter spots on all characters" in Account Sync settings > Main account, and every other character there takes the main character's when you log in on it. A pop-up then asks to reload the UI so they show. `/fas windows` or the "Copy window spots here" button copies them right away. Your other accounts already got these with Apply.
- **Windows tool 0.2.10:** the "Chat, meters, quest tracker, HUD" box now also covers the main account's other characters, not just the other accounts.

## 2026.12.11.01
- **Chat messages** (new box in Account Sync settings): pick which chat lines Fury's addons print. **All my addons** sets All, Important only or None for every Fury addon at once; the line below it sets this addon on its own (Same as all addons, or its own pick). **Important notices as pop-ups** (starts off) also shows each important line as a small pop-up, even with chat set to None. Answers to a command you type or a button you click always show. Nothing changes until you pick: everything starts on All.
- **Important:** a copy at login that did not fully take, or another sync addon at work. **Minor:** the first-login hints and the "Copied from" line after an automatic copy. After Apply or /fas keys every line still shows.
- **Needs LibFury 2026.12.11.04.**

## 2026.12.08.03
- **Credits live on the addon page only:** thanks to the addons that gave this one its ideas are no longer shown in the game: the Thanks part of How it works and the Thanks line at the end of Start here are gone. Nothing else changes.

## 2026.12.08.02
- **Guided setup on the addon page:** the ESOUI page and the README now have a "Guided setup: Start here" part near the top: what the Start here guide walks you through, and how to open it again. Nothing changes in the game.

## 2026.12.08.01
- **One window texture for all Fury addons:** the worn window texture now comes from LibFury, so this addon no longer carries its own 1 MB copy. Needs LibFury 2026.12.08.01; in Minion, update LibFury too.
- **Slash commands:** /furysync is this addon's own command and always works. /fas still works as before, unless another addon already uses it; then that addon keeps it.
- **Tidy:** the retired Fury's Addons Menu is no longer looked for.
- **Version numbers are now the date:** this build is 2026.12.08.01 (year, month, day, build of that day). Nothing else changes about updates.

## 1.0.17
- **Opens in front:** a window you open, the Start here guide included, now comes up in front of every other Fury window that is already open, whichever addon it belongs to. Clicking a window brings it to the front too. Before, it could open behind another one.
- **Fixed in the Start here guides:** a long switch name with a (suggested) tag ran into the row under it. The row now grows to fit.
- **The Windows tool is unchanged** (0.2.9).
- **Needs LibFury 1.0.5 or newer.** In Minion, search for LibFury and update it.

## 1.0.16
- **Start here guide, friendlier:** a new "How to use it" step (what to press on the main account, what to press on the others, and how to undo), and the last step lists what is ticked to copy. Take a snapshot automatically carries a (suggested) tag; it still starts off until you click it.
- **Settings in two groups:** In this order (1. Main account, 2. This account, 3. What to copy, 4. Which addons) and Extras, A to Z (Addons that aren't on the list, Character builds, If something goes wrong, Undo addon copies, Windows tools). One short intro in place of a long one, and Character builds says on or off after its name.
- **The Windows tool itself is unchanged** (0.2.9). Only its box and button in the settings are now called Windows tools, as in the other Fury addons.
- **Needs LibFury 1.0.4 or newer.** In Minion, search for LibFury and update it.
- **Nobody's saved settings change.** Only where things sit and what they are called.

## 1.0.15
- **Start here is now a first-time guide:** the Start here button on the /fas window opens a short walkthrough, one step at a time, with the real settings in it: the main account and automatic snapshots, how this account copies, what to copy, which addons, and the Windows tool. It opens by itself with the window the first time on a new install. Back, Next and Skip at the bottom; every choice is also in Account Sync settings.
- **The one-page guide is still there:** it is now called "How it works" (button on the last step of Start here, or `/fas guide`).
- **Needs LibFury 1.0.3 or newer.** In Minion, search for LibFury and update it.
- **Nothing new to turn on.** No setting changed.

## 1.0.14
- **Stealth mode:** while LibFury's Stealth mode is on, hidden accounts are left out of the window's account list and the Command Center tile, and read "Hidden" elsewhere.
- **Nothing new to turn on.** No setting changed.

## 1.0.13
- **Shared helpers moved into a library:** the Fury Night look, tips, pop-ups and the other helpers every Fury addon shares used to be copied into each addon. They now come from one library, LibFury, so a fix there reaches every Fury addon at once. Nothing looks or works differently.
- **New required library:** LibFury. In Minion, search for LibFury and install it (Minion 3 does not install libraries for you). Without it, the game won't load this addon.
- **Nothing new to turn on.** No setting changed.

## 1.0.12
- **Crisper text on light buttons:** the light violet buttons (Yes, Start, Send and the like) drew their dark text with a shadow under it, which made it look blurry. Their text now has no shadow, so it reads sharp. Dark buttons are unchanged.
- **Nothing new to turn on.** No setting changed.

## 1.0.11
- **Fixed:** an error when you hovered over a text box that has a hover tip.
- **Nothing new to turn on.** No setting changed.

## 1.0.10
- **Behind the scenes:** the shared window code can now make windows resizable, as in the Guild Toolset. Nothing changes in this addon's windows.
- **Nothing new to turn on.** No setting changed.

## 1.0.9
- **Search boxes:** the text you type and the grey hint in every text box use the header font too.
- **Nothing new to turn on.** No setting changed.

## 1.0.8
- **Prose Antique everywhere:** lists, tables, numbers and every other text the addon draws now use the header font too, at the same sizes as before.
- **Nothing new to turn on.** No setting changed.

## 1.0.7
- **A worn, in-game look, same colors:** the windows now use a worn backdrop that fades out at the window's edges in place of a frame line, in the Fury Night colors, the same look as Fury's Quality of Life 1.0.23. Settings windows built by the shared look use the game's own check box, slider and dropdown list.
- **One font:** window titles, headings, tabs, buttons and hover tips use the header font (Prose Antique).
- **Softer buttons:** buttons have a faint outline that brightens under the mouse.
- **Nothing new to turn on.** No setting changed.

## 1.0.6
Fix for the new look.
- **Text boxes:** the game's soft frame ran into the text inside the box. Every box is now a flat dark field with a thin edge and room around the text.

## 1.0.5
A new look, same colors. Nothing new to turn on.
- **Its own icon:** two arrows in a circle, in the title bar and on the settings page.
- **Dates and times** read "Dec 2 3:05 PM", with the clock picked in Fury's Command Center settings > Dates and times (12 or 24 hour).
- **The Windows tool** (now 0.2.4) has the same new look: buttons that light up, Fury Night hover tips, a fade-in and the addon's icon. What it copies has not changed.
- **Buttons** are flat Fury Night buttons that light up under the mouse, and every text box looks the same: dark, with an edge that turns violet while you type.
- **Hover tips** are drawn in the addon's own colors, in place of the game's tooltip.
- **Confirm pop-ups** are drawn in Fury Night colors: Enter confirms, Esc cancels.
- **Windows fade in** when they open (0.12 seconds).
- **Settings:** the page title matches the windows. The boxes keep their order, because they are the steps you set up in order.

## 1.0.4
- **Fury's own addons are never copied, whatever they are called.** These addons keep their data and their settings in one place, so they were always left alone, but only the ones on a built-in list. Now any saved-data name that starts with "Fury" is left alone, so a new Fury addon is covered the day it comes out. The list no longer names them one by one. The Windows tool (now 0.2.3) does the same.
- **The automatic snapshot keeps its time when nothing changed.** On the main account, the automatic snapshot got a new time at every loading screen, even when no setting, keybind or chat option had changed. Every other character then looked "behind" on the list and on the Command Center tile, and compared everything again at its next login, only to find nothing to do. Now an automatic snapshot that holds exactly what the last one held keeps the old time. A snapshot you take yourself always gets a new time. Addon settings are still checked again after each session on the main, as before.

## 1.0.3
- **Says plainly when it changes other addons:** the Start here page, the settings page, this README and the ESOUI page now say that it only changes other addons' settings when you tell it to (when you press Apply, or at login if you set At login to Automatic yourself) and never their code. Nothing about how the addon works changed. The Windows tool is unchanged.

## 1.0.2
- **Settings page in boxes:** each part now sits in its own box that opens and closes (Main account, This account, What to copy, Which addons, Undo addon copies, Addons that aren't on the list, Character builds, If something goes wrong, Windows tool), the same look as every Fury addon. A new Start here button and Open the window stay at the top, More from Fury stays open at the bottom. Undo addon copies now has a box of its own. Chat lines and pop-ups that point to a setting name its box. Nothing else changes: every setting keeps its value.

## 1.0.1
- **No more endless "1 part differs".** Some addons change their own settings a little every time they load: HarvestMap turns its pin colors into color objects and works out pin sizes, AutoCategory updates its own details, and the game fits the chat window to your screen. Right after a copy, those showed up as different again, so Apply copied the same thing again and asked for another UI reload. Each extra reload with a lot of addon data can take long enough that the server drops you. Now the addon remembers what it copied and lists an addon or window part again only when the main's own settings changed since. Accounts that already copied are remembered the first time they log in with this version.

## 1.0.0
- **Version 1.0.0.** The version number now starts at 1. Nothing about how the addon works changed.
- **More from Fury** now lists Fury's Tank Tools.

## 0.7.2
- **Thanks:** the Start here page, this README and the ESOUI page now credit the addons this one's ideas came from: Synced Account Settings by Jodynn (kept alive by Masteroshi430) and Wizard's Wardrobe by STUDLETON, ownedbynico and JN_Slevin. Nothing else changed.

## 0.7.1
- **Fury's Command Center tiles** (optional): with the Command Center installed, this addon can show your accounts that haven't copied the main's latest snapshot (on from the start), and when the last snapshot and copy were (starts turned off).
- **Fury's Command Center isn't installed?** A small panel beside this addon's window says what it is and how to get it: in Minion, search for Fury's Command Center, or open its ESOUI page or copy the link. It shows only while the window is open and never pops up by itself. "Don't show again" hides it in every Fury addon.
- **More from Fury** now lists Fury's Command Center.

## 0.7.0
- **Fury's Addons Menu is now optional.** This addon no longer needs it to load. With it installed you still get the Fury sidebar, `/fury` and the title-bar icons; without it everything else works the same. Fury's Addons Menu is being replaced by Fury's Command Center soon.

## 0.6.9
- **Saved settings now load the standard way** (ZO_SavedVars), as ESOUI's reviewers asked. Your settings are moved over by themselves the first time you log in, so nothing changes for you. The Windows tool (0.2.2) reads them in the new place.
- **Game settings now stick after you log out.** The game holds many settings, Auto Loot among them, until its own Settings menu closes and only then saves them to its server. Settings this addon copied looked right but could be gone at the next login unless you had opened and closed the Settings menu. They are now saved right away. If an account copied before, press Apply there once more.
- **HUD positions are copied too.** Where you moved the HUD windows with the game's own HUD editor (the action bar, health bars, buffs, group frames and the like) now copies with "Chat window, meters, quest tracker and HUD". The game keeps these once per account. The Windows tool (0.2.2) copies them as well.

## 0.6.8
- **Fury's Addons Menu is now a required library**, like LibAddonMenu-2.0, so it shows in the game's Required Add-Ons list. Install it from ESOUI or Minion (Minion 3 does not install libraries for you). It gives all of Fury's addons the Fury sidebar and `/fury`.

## 0.6.7
- The manifest lists Fury's Addons Menu as an optional library without a version check, as ESOUI asks (the game does not check versions there).

## 0.6.6
- **The Fury sidebar now lives in Fury's Addons Menu.** The sidebar, the `/fury` list and the other Fury addons' icons in the title bar used to be copied into every Fury addon; that code now lives only in the optional library Fury's Addons Menu (1.3.0 or newer), as the ESOUI team suggested. With the library installed nothing changes for you and your sidebar settings carry over. Without it, this addon works the same, just without the sidebar, `/fury` and those title-bar icons.

## 0.6.5
- **Fury's Addons Menu is now a separate library.** The Fury sidebar's key and saved settings used to ship as a small folder inside every Fury addon. At the request of the ESOUI team it is now its own download, Fury's Addons Menu. It is optional: install it to keep the sidebar's key and to have the sidebar remember its settings. Without it, `/fury` and the sidebar still work. Your sidebar settings and your key carry over once it is installed.

## 0.6.4
- **Smaller version number.** The version in the title bar is now in small print, the same in every Fury window, so the name and your other Fury addons' icons stand out.

## 0.6.3
- **Title-bar icons moved to the left.** The row of your other Fury addons' icons now sits on the left of the title bar, between the addon's name and its version, the same in every Fury window. On the right it could cover other controls, such as Invite by code on the Guild Toolset's Events tab.

## 0.6.2
- **The sidebar shows only with your cursor out.** The Fury sidebar can only be clicked in cursor mode, so it now hides while you play without the cursor and comes back when the cursor does. A new box in the list (`/fury menu`), "Show the sidebar without the cursor too", keeps it on screen all the time.

## 0.6.1
- **Your other Fury addons in the title bar.** Every Fury addon's window now has a row of small icons in its title bar, one per other Fury addon you have installed. Left-click an icon to open that addon, right-click for its settings. Icons that don't fit in a narrow window are left out.
- **Slimmer sidebar.** The Fury sidebar is now about half as wide, with small icons. A new box in the list (`/fury menu`), "Bigger sidebar icons", brings the big ones back.

## 0.6.0
- **The Fury sidebar.** A slim bar of icons, one per Fury addon you have installed, that can stay on screen: left-click an icon to open that addon, right-click for its settings. Type `/fury` or press the key (Controls > Keybindings > Fury's Addons, now named "Show or hide the Fury sidebar") to show or hide it, and drag its violet line to move it. The gear on it, or `/fury menu`, opens the list of your Fury addons with the sidebar's options: a row or a column, lock in place, hide in combat. The sidebar starts turned off.

## 0.5.9
- **One key for the Fury addons menu.** "Open the Fury addons menu" now shows once in Controls > Keybindings, under Fury's Addons, instead of once under every Fury addon. If you had set a key for it, set it again there.
- Fury's Guild Management Toolset is now called **Fury's Guild Toolset**; More from Fury and the Fury addons menu show the new name.

## 0.5.8
- **More from Fury** now lists Fury's Quality of Life, a new addon of small comforts: Select all on the deconstruct screens, a fishing bite alert with the right bait, a queue alert and a lock for everything you wear.

## 0.5.7
- **Same keybinds on all your characters.** The game keeps keybinds per character, so a key you set on one character is missing on your other characters, even on the same account. New tickbox on the main account: "Same keybinds on all this account's characters". With it on, every other character on the main account takes the main character's keybinds when you log in on it, game and addon keys alike. Only keybinds change. Starts turned off. `/fas keys` or the "Copy keybinds to this character" button does it right away.
- **The main character.** The character you press Take snapshot on is the main character, shown in the settings. Automatic snapshots now only come from it. Before, every character on the main account took one at logout, so logging out on a character without your addon keys could take them out of the snapshot your other accounts copy.

## 0.5.6
- **The Fury addons menu.** Type `/fury`, or set the key "Open the Fury addons menu" (under this addon in Controls > Keybindings), for a small window that lists every Fury addon you have installed, each with an Open and a Settings button.

## 0.5.5
- **Make this account the main** always asks first now, also the first time you pick a main.

## 0.5.4
- **One shared library file.** Chat lines, the welcome line and confirm pop-ups now come from the same file every Fury addon carries, next to the look, Start here and More from Fury, so all of them stay identical. Nothing changes in how the addon works, and it still needs no other addon.

## 0.5.3
- **More from Fury.** The Start here page and the settings page now end with a short list of my other addons, with a button in the settings that opens each one's ESOUI page (the game asks first). No chat lines, no pop-ups.

## 0.5.2
- **One look across all of Fury's addons.** Every window now has the same header as the Guild Toolset: the name with its version, a **Start here** button right after it, the settings gear and the close button at the right, and a hover tip on each.
- **New: Start here page** (the button in the window, or `/fas start`): how it works in one page, from picking the main account to undo.
- The version moved from the line under the title into the title itself.
- `/fas help` lists the commands one per line, like the other Fury addons.
- The keybind is named "Open/close the window". The settings page links to the addon's ESOUI page.

## 0.5.1
- HarvestMap's settings are now copied: which pins show on the map, compass and in the world, the filters, pin sizes and colors. It is on the "Which addons" list as Harvest_SavedVars. HarvestMap keeps them in its own layout, so before this they were never copied. It needs "account-wide settings" turned on in HarvestMap on the main, and the copy turns it on for the other accounts. The gathered pin locations are not touched; every account on the PC already shares those.

## 0.5.0
Copying addon settings is now done with care, a few addons at a time.
- "Which addons" in the settings has a tickbox for every addon on the list. On a new install only a small set of well-known addons is ticked. Tick more one at a time: copy, check that addon in game, then tick the next. An install that already copied addon settings keeps every addon ticked.
- The list of changes says how many listed addons are running but not ticked.
- "Undo one addon" in the settings (or `/fas undo NAME`) puts back just that addon's own settings and unticks it. Every other addon stays copied. A pop-up asks before the reload.
- "Make a report line" in the settings (or `/fas report`) gives one line to copy into a comment when something goes wrong: the version, what is ticked, which addons were copied and how the last copy went. It holds no account or character names.

## 0.4.2
- A clear warning wherever addon settings are copied: it can break an addon, so copy with care, check your addons afterwards and use "Undo addon copies" if one misbehaves. It shows in the settings, in the list of changes and in the reload pop-up.

## 0.4.1
- Urich's Skill Point Finder is never copied. Copying its settings stopped it from working. If it broke on an account, "Undo addon copies" in the settings puts its own settings back.

## 0.4.0
- Builds keep gear. Save build stores the armor, jewelry and weapons the character wears, and a **Gear** tickbox next to Load build puts them on from the bag. A piece of the same item, trait and quality counts. What isn't in the bag is listed. Starts turned off. Builds saved before this version hold no gear until you save them again.
- Share a build as text. **Show as text** puts the chosen build into a box as one line to copy with Ctrl+C. **Add from text** adds a build you pasted there. It never replaces a build.
- On the main, the window lists your other accounts: how many characters have the current snapshot, which accounts are behind, and what each does at login.
- With "Addon settings" ticked, the list of changes now names the running addons that aren't on the built-in list, so it is plain what was left out.
- New settings section "Addons that aren't on the list": add an addon by its saved-data name and it is copied with the others. Everything that addon keeps for the whole account is copied, so only add addons that hold settings. Starts empty.

## 0.3.0
Easier first setup. Nothing changes for accounts that are already set up.
- The window shows the setup as three numbered steps, each marked Done, Next or Later, until the account is set up.
- The first button does what the account needs: **Make this account the main** while there is no main, **Take snapshot** on the main, and **At login: Off / Ask me / Automatic** on every other account. Before, both of those were only in the settings.
- A greyed-out button says why when you hover it.
- On the main, the window says how many things changed since the snapshot and lists them, so you know when to take a new one.
- Changing the main account asks first. The old main's snapshot is removed, because it describes the old main.
- The list of changes reads "Off > On" for tickbox settings and uses the game's own words for choices, where the game has them.
- Save build asks before it replaces a build with the same name.
- The first time an account logs in with the addon, one chat line says how to open it.
- `/fas help` lists the commands, and a mistyped command shows that list.
- The window opens where you last left it.
- Settings page: "Open the window" is at the top, and greyed-out options say why.

## 0.2.4
- Nothing reloads the UI without asking. After Apply copies addon settings or window layout (also with "Automatically when I log in"), a pop-up asks to reload, with Reload now and Cancel. With Cancel, the copied settings load at your next /reloadui or login.
- Undo addon copies (and `/fas undo`) asks first too, and changes nothing if you cancel.

## 0.2.3
- The game language is never copied between accounts. This also clears a note from the ESOUI addon check.

## 0.2.2
- Clearer wording: the settings and tooltips now say "starts turned off".
- The addon list shows the right version next to the name again.

## 0.2.1
- Front bar and Back bar are one tickbox again: "Skill bars".
- "Get the Windows tool" opens the project page on GitHub.

## 0.2.0
- Addon settings are copied in game. Tick "Addon settings" under What to copy: Apply then also copies the main's settings for every addon on the list that is turned on for the account, and reloads the UI so they load. Stats, logs and collected data stay as each account has them, and data addons are never touched. Starts turned off.
- The base game's chat window, meters and quest tracker positions can be copied too ("Chat window, meters and quest tracker"). Starts turned off.
- "Undo addon copies" in the settings (or `/fas undo`) puts back the addon settings the account had before it first copied, for a month.
- With "Automatically when I log in", addon settings are copied once per account for each snapshot.
- After the reload the window shows the report of what was copied.

## 0.1.4
- Tickboxes next to Load build choose what gets loaded: front bar, back bar, champion stars, quickslots. Before, that choice was only in the settings and both skill bars were one choice.

## 0.1.3
- Saving a build no longer stops with an error. The quickslot wheel was looked up with a game value that no longer exists.
- Loading a build lists the quickslots it can't carry over (emotes, quick chat and quest items).
- The line under the window title shows its separators again.

## 0.1.2
- A key that is in the way on the character is cleared first, even when it is held by an addon the main doesn't run. The preview shows it.
- After copying, anything that didn't land is tried once more before it is reported.
- The main account now warns while Synced Account Settings is syncing there. That addon puts its saved keybinds back after every login, which can erase a change before the snapshot is taken.
- The snapshot stores only the keys that are bound, which makes the saved file about ten times smaller.
- The window shows the version.

## 0.1.1
- Each character now copies the snapshot once. The game keeps settings, keybinds and chat colors per character, and 0.1.0 treated the whole account as done after one character.
- Nothing is copied while Synced Account Settings is active on the account, and the window says why. That addon puts its own saved settings and keybinds back after every login, which undid the copy.
- Keybinds are sent a few at a time, not all at once.
- After copying, the window lists what was copied and anything the game didn't accept.
- Windows tool: each account is listed once, spelled the way the game spells it. Its window now reports its own errors.

## 0.1.0
- First version.
- Snapshot on the main account, apply on other accounts (ask or automatic): game settings by page, keybinds, chat colors, size and fade.
- Preview of every change before applying.
- Character builds: save and load skill bars, champion stars and quickslots across characters and accounts, skipping what doesn't fit.
- Windows tool (separate download) for addon settings, chat tabs and window positions.

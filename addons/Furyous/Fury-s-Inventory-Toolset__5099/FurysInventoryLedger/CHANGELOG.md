# Changelog

## 2027.01.01.02
- Summary: the note about the market value gets a second line when it is too long, and is no longer cut short. A reload of the UI is enough.

## 2027.01.01.01
- Tidied up the code: long files and functions are split by job. Nothing you see or do changes.
- A reload of the UI is enough.

## 2026.12.29.04
- **Start here shows three more switches** on its Inventory window step: Show beside the guild bank, Show beside house storage, and Read guild banks. They were only in settings, so new players missed them. No setting changed. A reload of the UI is enough.

## 2026.12.29.03
- **New players notice Start here.** On a new install the Start here button is bright until the guide is finished, says "Continue: step 2 of 7" when you stopped on the way, and the settings window asks "New here?" on top. Skip closes the guide. Nothing changes if you already had the addon.
- Needs LibFury 2026.12.29.08. A reload of the UI is enough.

## 2026.12.29.02
- **The Excel export is now in Fury's Tools**, one free Windows program for all of Fury's addons. The settings, the export messages and the README say how it works there. Get it with the button in the settings or `/fledger tools`. The older separate tools still work, but they get no more updates. A reload of the UI is enough.

## 2026.12.29.01
- **New settings window.** Settings > Addons > Fury's Inventory Toolset now starts with a big button, "Open the settings window". The window holds the same settings as short rows: the small buttons at the end of a row turn it on or off, a click on a row shows the rest of its settings on the right, and there is a search box and "Only what is on". The Inventory window row has a small button for each place it can show beside: Bag, Bank, Guild banks, House storage. The gear on the addon's window opens it, and the gear on the settings window opens the page under Settings > Addons. No setting changed. Needs LibFury 2026.12.29.02. A reload of the UI is enough.

## 2026.12.27.04
- Summary: the change since yesterday under each total shows in full, on two lines when it needs them.
- Export / Copy: the top line shows its whole sentence again. The part about the | marks was missing.

## 2026.12.27.03
- **Restart the game once after this update** (a reload of the UI is not enough): the addon has new files, and the game only finds new files at a start.
- Tidied up the code: long files and functions are split by job. Nothing you see or do changes.

## 2026.12.27.02
- Code shared with other Fury addons (the drop-down buttons) comes from LibFury now. Nothing looks or works differently.
- Needs LibFury 2026.12.27.07.

## 2026.12.27.01
- Summary: the note under the Characters table takes a second line in languages where it is long.
- Export window: the line above the text shows in full when you point at it, if it is cut off.
- Russian: the hint beside the item type buttons stays inside the window.

## 2026.12.26.04
- **Watch the intro video** is on the first and the last step of Start here. It opens the video in your browser, and the game asks first.

## 2026.12.26.03
- Fix: with **Show beside house storage** on, the inventory window now opens beside the Furniture Vault too. It only opened beside the storage coffers.

## 2026.12.26.02
- The summary can show all your accounts together. A new **Account** drop-down at the top left offers All accounts, then each account by name, and your pick is remembered. Items, currencies, values, saved days, space left, sets and characters all follow it.
- It opens on the account you are logged in to, as before. An account you are not logged in to shows what it had the last time you played it.
- With Stealth mode on, the accounts you hide are left out of the list and of every total.
- With only one account read, there is no drop-down and nothing changes.

## 2026.12.26.01
- Less work after login: the item list that is made ahead for the inventory window asks the game for less about each item and puts the names in order in far fewer steps. Nothing looks or works differently.

## 2026.12.25.03
- The tips of the buttons, search boxes and sort headers in all three windows are now in your game's language. They were always in English.
- The percentages on the summary use your language's decimal mark (12,5% in German).

## 2026.12.25.02
- New **Start here** guide: 6 steps in plain words instead of 10, about 2 minutes. Each step has one idea, the real switches with a short line under each, and a button to try things. Dots show where you are, and Skip goes to the last step. The last step shows what is on and what is off. Nothing was removed: what left the guide is still in the settings.

## 2026.12.25.01
- Less work after login: only the first part of the Summary is made ahead of time. The rest comes in small steps while the Summary opens.

## 2026.12.24.03
- Tidier code, nothing you see changes: every finding of the addon checker is fixed (long lines, crammed lines, small helpers the game already has).
- Windows with many rows, headers or tabs get their mouse handlers from a template, so opening them makes fewer slow game calls.
- Needs LibFury 2026.12.24.13.

## 2026.12.24.02
- The coin in the inventory window now follows the Account filter: tick accounts there and its pop-up adds up the currencies of those accounts only, and names them. With none ticked it still counts every account.
- Every currency has the game's icon in front of its name, in the coin's pop-up and in the Summary's Currencies table.

## 2026.12.23.07
- Code tidy: three checks for functions that are always there removed. README: the ZeniMax disclaimer the Add-On Terms ask for. Nothing changes in game.

## 2026.12.23.06
- Code tidy only: long lines wrapped and crammed lines opened up. Line breaks only; the compiled code is the same. Nothing changes in game.

## 2026.12.23.05
- Fix: an error in the item browser ("number expected for loop variables") after the 2026.12.23.04 code tidy. Two helpers shared one name.

## 2026.12.23.04
- Nothing changes in game. Thirteen functions that nested four to six levels deep were untangled so the code is easier to read.

## 2026.12.23.03
- Nothing changes in game. The comments in the code were shortened and tidied; the longer explanations moved to docs/CODE-NOTES.md on GitHub.

## 2026.12.23.02
- The save on the way out of the game can no longer stop Log Out or Quit from working if it ever hits an error: it now runs after the game's own function instead of in front of it.

## 2026.12.23.01
- Summary: column widths are measured right at any UI scale and on 1440p and 4K screens.

## 2026.12.22.02
- Removed the old five-minute background read, which had been switched off since 2026.12.13. Nothing you see changes.

## 2026.12.21.12
- Export: the "copied with tabs (the | marks are only on screen)" line and the Columns setting tip show the | mark again. The game hid it as a formatting character.

## 2026.12.21.11
- Text ids now start with SI_ like the game's own (thanks to Baertram). Nothing you see changes. Needs LibFury 2026.12.21.30.

## 2026.12.21.10
- **New name: Fury's Inventory Toolset** (was Fury's Inventory Ledger), to match the other Fury toolsets. Only the name you see changed: the folder (FurysInventoryLedger), your saved data, settings and key bindings stay as they were, and Minion keeps updating it as before.
- `/finv` opens the summary too (only when no other addon uses it). `/fledger` and every other command work as before.
- All seven languages. Needs LibFury 2026.12.21.27.

## 2026.12.21.09
- Big numbers use the grouping mark of your game language (12,345 in English, 12.345 in German).

## 2026.12.21.08
- With Fury's Command Center installed: Coming up lists, per guild, your next guild store listing that runs out within a week (as of your last look at your listings there).

## 2026.12.21.07
- With Fury's Armory Toolset installed: a build's missing piece now shows where the Ledger last saw a copy (another character, a storage chest, a house). Nothing to turn on.

## 2026.12.21.06
- The same words work after every Fury command now: `/fledger move` unlocks every Fury window on the game screen so you can drag it, and `options` or `config` open the settings like `settings` does. The help list ends with the same two lines in every Fury addon.

## 2026.12.21.05
- **Guild banks of guilds you left** are kept for a number of days, then removed so old banks never slow the addon down. New slider in Inventory Ledger settings > Inventory window: "Days to keep banks of guilds you left" (1 to 90, 30 recommended). The days count from the first login after you left; join again and the bank stays.
- The copy window's List picker now has each saved guild bank, so you can copy one before it is removed.

## 2026.12.21.04
- **Start here guide rebuilt.** Ten short steps in plain words, one subject each: open the summary first, then fill the list from its Still to read list, Find, the "You own" line on tooltips, reading the summary (and what starts tomorrow), the inventory window, market value and the copy window (with its own button). Guild banks, the Worth column and the full Excel file are now one pointer line each. The last step lists what is on and what is off, by the names on the switches.
- The market value step no longer names another author's addon; with no price addon turned on it says so and shows no controls. The Command Center slider left the "Fill the list" step.
- Fixed: the button on the summary read " - Export / Copy". It reads "Export / Copy" again, in every language.
- "How the ledger works" now says that Gold over time and the change numbers start on your second day, and that guild banks and market value are extras.
- All seven languages. Texts the guide no longer uses were removed.

## 2026.12.21.03
- The summary draws quicker: the Most owned list picks its top items without sorting everything you own.

## 2026.12.21.02
- Smaller and faster to load: English texts load once (an English game read them twice before), the translator notes moved out of the addon to docs/lang-notes.txt on GitHub, and the language files use one table each. The language files are about a fifth smaller. Common words (Start here, Open settings, Clear, Select all and others) now come from LibFury, so they read the same in every Fury addon. English is unchanged; a few translated words changed to match the other addons.
- Code tidy (from Baertram's suggestions): fonts and the game language come from LibFury constants, action bar and trait numbers use the game's own constants, and the ESO theme for XML windows is one LibFury helper. Needs LibFury 2026.12.21.04. Needs a full game restart (new file lang/strings.lua).

## 2026.12.21.01
- Full code review, fixes: opening the window during a loading screen, at a crafting station or in combat no longer forces a full read at that moment; a house read waits until the house has finished loading.

## 2026.12.20.02
- Summary page: the Characters heading and the Refresh button had no words. The game strings they used exist only on the login screens, not in the game.

## 2026.12.20.01
- **Smoother translations.** Sentences in German, French, Spanish, Russian, Japanese and Chinese that were joined from older pieces were reread and reworded so they read as one natural sentence (word order, agreement, counts, punctuation). English is unchanged.

## 2026.12.19.06
- **Texts cleaned up for translators.** Sentences that were built from several pieces are now one whole text each (with whole singular and plural versions), and names the game already has (gear slots, settings pages, qualities, weekdays and more) now come from the game itself, so every language shows the game's own word. Fewer texts to load. English reads exactly as before.

## 2026.12.19.05
- **Translations use the game's own words.** German, French, Spanish, Russian, Japanese and Chinese texts now use the exact terms the game's client shows for its menus, windows, items, stats and qualities (for example German "Fundbericht", Spanish "gremio"). English is unchanged.

## 2026.12.19.04
- ESO theme: the Gold over time bars are the game's grey-tan instead of solid white (today stays gold).

## 2026.12.19.03
- **German texts reviewed.** German wording corrected after a review, so terms match the game's own German. Every English text now carries a short note for translators. English is unchanged.

## 2026.12.19.02
- **New: Theme box.** Pick "Fury's theme" or the "ESO theme" (the game's own look) for all Fury addons at once, or for Inventory Ledger alone. Its windows, rows and chat lines follow it after a reload of the UI. Needs LibFury 2026.12.19.05.

## 2026.12.19.01
- **New: German, French, Spanish, Russian, Japanese and Chinese.** The addon now shows its texts in the language your game client uses. Every text moved into lang/en.lua, with one file per language next to it. These are first translations, using the game's own terms where possible; better wording is welcome. English is unchanged.
- Saved data and exports keep their English place names and column headers (they are keys); the windows show them in your language.
- Needs a full game restart (not just /reloadui) the first time, because new files were added. Needs LibFury 2026.12.19.04 or newer.

## 2026.12.18.01
- **Start here guide rewritten.** Plain words, 10 steps: filling the ledger, the summary, finding items and tooltips, the inventory window and its docks, guild banks, market value, Excel export. Try-it buttons open the summary and inventory window.
- **Keys:** texts now point to Controls > Fury's Addons.
- README rewritten as a full plain-language guide.

## 2026.12.17.02
- **Review fixes (ESOUI addon check):** Inventory Ledger now asks for LibFury 2026.12.17.06 or newer (the one on ESOUI now). Nothing changes in what the addon does.

## 2026.12.16.03
- **New: Market value (starts turned off):** what your items would sell for to other players. Turn it on in Inventory Ledger settings > Market value. It needs a price addon you may already have: Tamriel Trade Centre on its own, or LibPrice with Tamriel Trade Centre, Master Merchant or Arkadius' Trade Tools (pick one under Prices from).
- **Summary:** a Market value tile next to Vendor value, with the change since the last day you opened the summary, and a Market value column in Where it is, By item type and By quality. Your craft bag row answers "what are my crafting materials worth".
- **Inventory window:** a Worth column you can sort by, and under the list what everything the filters show is worth. A second switch hides the column.
- **Which price:** Tamriel Trade Centre's sale average, or its suggested price for items with no recent sales. Master Merchant and Arkadius' Trade Tools give their average sale price. Only items that are not bound or stolen count, and guild bank items never do.
- **You are told when a price is missing or old:** items with no price show "no price" and are left out of the totals, and the summary and the window say how many. When Tamriel Trade Centre prices are more than 2 days old, both say so and remind you to run the TTC Client.
- **Light on the game:** prices are looked up only when the summary or the inventory window shows, a few at a time through LibAsync, never in a fight, at a crafting station or right after items move, and kept until you log out.

## 2026.12.15.01
- **Review fixes (ESOUI addon check):** small code tidy-ups the ESOUI checker asks for (no needless fallbacks after game calls, no checks for game parts that always exist, slash commands and long table fields set up the standard way). Nothing changes in what the addon does.

## 2026.12.13.13
- **Slash commands have f names:** /fledger opens the summary and /fledgersettings the settings. Each one is only set when no other addon already uses it. The old /ledger and /ledgersettings still work. Chat lines, tips and the Start here guide now name the f commands.

## 2026.12.13.12
- **Now requires LibAsync:** a small library by votan, Sharlikran and Dack that many addons already use, so you may have it. In Minion, search for LibAsync (Minion 3 does not install libraries for you). Without it, this addon will not load.
- **Background work sizes itself to your computer:** everything the addon does that nobody is waiting on (reading your bags, bank, craft bag and house storage after login and after changes, reading a guild bank, counting placed furniture, building the inventory window's list, making the Summary's rows ahead, the tooltip lists) now runs through LibAsync. The work is cut into very small steps (one bag slot, one item, one row), and LibAsync runs as many steps each frame as your computer's frame time has room for. Before, each of these had its own timer and did a fixed amount per turn (a whole bag, 250 items, 100 furniture pieces, 20 rows), sized for a slow computer.
- **What you may notice:** nothing in normal play. The reading after login and the inventory window's list are ready sooner on a fast computer. LibAsync has one setting of its own, the frame rate it will not go below while work runs: /async stall followed by a number (its default is 15).
- **A reading that is interrupted starts over:** an item or currency change, a fight or a crafting station opening in the middle of a reading drops what was read so far, and that part is read again from its start once it is calm. Nothing half-read is saved.
- **Guild bank:** with Read guild banks on, the bank is read a slot at a time over a few frames (it was all 500 slots in one frame).
- **Inventory window:** putting its list in name order is done in steps as well (it was one sort of the whole list in one frame).
- **Sturdier:** if one of these background steps ever fails, it stops and the game shows the error once. The tooltip warm-up used to keep its timer running after a failure. Thanks to impda for the review.
- **No more weak tables:** the addon kept some of its remembered work in "weak tables", a Lua feature where the game's memory cleaner removes entries by itself some time after a bag, bank or coffer was read again. Nothing in the game's own interface code uses that feature. The addon now clears those entries itself, at the moment a reading replaces an older one. Nothing you see changes. This is a possible cause of the game crashes some players reported, not a proven one.

## 2026.12.13.11
- **The inventory window's list is rebuilt:** it no longer uses the game's scrolling list. With thousands of items that list became one very tall scrolling area (about 250,000 pixels for 5,500 items). The window now has only as many rows as fit on screen; they stay in place and scrolling changes which items they show. Same rows, same hover tooltip, double-click and right-click. The scroll bar is a plain slider without the small arrow buttons, and the mouse wheel moves three rows at a time. This is aimed at the game crashes some players with large collections reported. Thanks to Dack for the pointer.
- **Tidy (thanks to Dack):** two code clean-ups that change nothing in what the addon does.

## 2026.12.13.10
- **No more reading five minutes after a change:** the addon used to read your bags again five minutes after the first item or currency change, even while you stood still. That timed read is gone. What changed is read when an item tooltip or one of the addon's windows asks for it, and when you log out, switch character or reload.
- **What you may notice:** nothing in normal play. If the game closes without a logout (Alt+F4, a lost connection), that character's last changes show up at its next login.

## 2026.12.13.09
- **Reads only when it is calm:** the addon no longer reads your bags, bank, craft bag or wallet while a crafting station is open, or within two seconds of an item or currency change or of a bank or storage chest opening. Those are the moments the game itself is busiest with your items, and a reading could start right in the middle of them (the tooltip line asked for one a tenth of a second after a hover, the list beside the bank in the frame the bank opened). The reading now waits and runs in small steps once things are quiet. This is aimed at the game crashes some players reported at banks and crafting stations.
- **What you may notice:** the "You own" tooltip line can be behind while you craft and catches up two seconds after you leave the station. The list beside the bag, bank, guild bank or house storage catches up two seconds after the last item moved. Logging out, switching character and reloading still read everything at once, so nothing is lost.
- **House storage:** a chest is read two seconds after it opens (or when it closes), not in the frame it opens, and no longer a second time at closing when nothing changed.

## 2026.12.13.08
- **Review fixes (ESOUI addon check):** the addon icon is now a compressed texture (4 KB instead of 16 KB; it looks the same). The guild store listings reader is now switched on from the addon's own load step instead of from the moment its file is read. Nothing changes in what the addon does.
- **Needs LibFury 2026.12.12.08** (the current one). In Minion, update LibFury too.

## 2026.12.13.07
- **Companion gear counted once:** a companion's equipped gear is the same on every character, but it was saved once for each character that had that companion out, so one ring could count three times in the inventory window, the tooltip line and the summary. It is now kept once per account, and the extra copies are removed at your next login.

## 2026.12.13.06
- **Fixed:** in the inventory window, Worn (gray) in the quality drop-down could not be unticked and showed as picked next to Any quality. Gray can now be picked and unpicked like the others.

## 2026.12.13.05
- **Fixed:** the inventory window stayed empty (no items, blank Account and Trait drop-downs) in 2026.12.13.04 until something you own changed. That build was never released.

## 2026.12.13.04
- **Guild banks wait for the game:** with Read guild banks on, a guild bank is read once the game says that bank has loaded. It used to be read one second after the bank opened, loaded or not.
- **Guild bank data fixed:** every guild bank item was saved in a bulky form and marked bound by mistake. New reads are saved right, and guild banks read by earlier builds are put right at your next login, which makes the saved file smaller.
- **A read that finds nothing new changes nothing:** when your bags, a bank, your wallet or a guild bank are read again and hold the same things, the inventory window no longer builds its whole list again, the tooltip lists stay, and the daily totals are not counted again. A change in gold or another currency no longer makes the item lists build again either.
- **Placed furniture in small steps:** the furniture in a house of your own is read 100 pieces at a time. It used to be read in one go (a large house can hold up to 700 pieces) a few seconds after you arrived.
- **No furniture reading while you leave a house:** if you leave within a few seconds of arriving or of moving a piece, nothing is read during the loading screen any more. That house is read on your next visit.
- **Lighter logout:** logging out, switching characters and reloading no longer add up the vendor value of everything you own. The item count and every currency total are still saved then, as before. The vendor value is saved each time you open the summary, and its change line now counts from the last day you opened the summary and names that day.
- **Inventory window:** its list is built in smaller steps (250 items a step, it was 1,000).
- **Fixed:** a possible error when you hover or click the coin in the inventory window.

## 2026.12.13.03
- **The Excel file is made only when you ask for it:** the **Keep the Excel file ready** switch is gone. It rebuilt the whole list and saved it every time you logged out, switched characters or reloaded, and it about doubled the addon's saved file. Click **Prepare the Excel file** (on the summary, in Inventory Ledger settings > Windows tools, or `/ledger export`) each time you want a fresh file, then run ExportToExcel.cmd as before.
- **If you had the switch on:** the list it kept is removed from the saved file at your next login, so the file is about half the size from then on. Nothing else changes.

## 2026.12.13.02
- **Summary opens without the freeze:** on a character where the Summary's rows were not made ahead, opening it used to freeze the game for a second or more while about a thousand rows were made. Now the window opens at once and the rows fill in from the top over about a second. On a character that uses the Summary often it opens complete, as before.

## 2026.12.13.01
- **Lighter item tooltips:** with the tooltip line on, the first tooltip after any change to your bags, your gold or a guild bank used to read your bags again and rebuild one list of every item on every account, all inside that tooltip. Now each bag, bank and character keeps its own small list, a tooltip only looks up the one item it shows, and what changed is read a moment later in small steps. The line shows the same as before. Right after you move an item, the count can be one hover behind.
- **Summary rows are no longer made on every character:** the rows the Summary needs were made ahead after every login. Now that only happens on characters that opened the Summary in the last seven days. On any other character the rows are made when you open it.
- **Keep the Excel file ready, switched off:** the saved list is removed at once (it used to stay for a day), so the saved file is small again from your next logout. Prepare the Excel file makes it when you want it.
- **The reading five minutes after a change** is done in small steps, never in a fight. It was done in one go.

## 2026.12.12.02
- **Renamed:** the Item tooltips box in the settings is now **Inventory tooltips**. Same switches, same settings.

## 2026.12.12.01
- **Lighter opening beside the bag and banks:** with the inventory window set to show beside your bag, bank, guild bank or house storage, it used to re-read what changed, rebuild its whole list and sort it in the very frame that screen opened. Now it waits a moment and works in small steps, and when nothing changed since last time it does nothing at all. Items you move while it shows are picked up the same way. Clicking a filter, a sort heading or Find still answers at once.
- **Guild bank:** the bank is read one second after your last deposit or withdrawal (was half a second), so a run of them is read once.
- **Made ahead after login in steps:** the list that is prepared 25 seconds after login is now built in small steps as well, and never during a fight.

## 2026.12.11.02
- **Chat messages** (new box in Inventory Ledger settings): pick which chat lines Fury's addons print. **All my addons** sets All, Important only or None for every Fury addon at once; the line below it sets this addon on its own (Same as all addons, or its own pick). **Important notices as pop-ups** (starts off) also shows each important line as a small pop-up, even with chat set to None. Answers to a command you type or a button you click always show. Nothing changes until you pick: everything starts on All. This addon only prints answers to your own commands, so they all keep showing; the box is here so every Fury addon has the same one.
- **Needs LibFury 2026.12.11.04.**

## 2026.12.11.01
- **Same drop-downs as every Fury addon:** in the inventory window, Account, Place, Slot, Weight, Quality and Trait are now Fury drop-downs: tick as many as you like, the menu stays open while you tick, and the first line (All accounts, Any slot...) clears the others. Places and slots are listed A to Z; weight and quality keep their natural order.
- **Remembered:** the six drop-downs stay as you left them, also after a reload. The Showing line still says what is on, and Clear takes everything off.
- **Sort arrows:** the Name and Count headings show the same sort arrow as every Fury list.
- **Export / Copy window:** List and Type are Fury drop-downs too (**List: Bank**, **Type: All item types**).
- **Needs LibFury 2026.12.11.01.**

## 2026.12.08.22
- **No hitch on the first item tooltip:** with the item tooltip line on, the list behind "You own" is now made ahead about 30 seconds after login, a little each frame and never in combat. Before, the first item tooltip after a login or reload froze the game for about 0.15 s while it was made.

## 2026.12.08.21
- **Inventory window opens faster:** the "where" text on each row is now made when the row first comes on screen, not for every item at once. With about 5,500 items the first open drops from about 270 ms to about 210 ms.

## 2026.12.08.20
- **Survey maps moved to Fury's Quality of Life** (Quality of Life settings > Survey maps). The Ledger no longer has it.

## 2026.12.08.19
- Credits to other addons now live only on the ESOUI page and README, not in the game.

## 2026.12.08.18
- **Survey maps:** the list is now only as wide as its longest line. A big red X in place of the craft icon on survey nodes (setting renamed "Red X on survey nodes").

## 2026.12.08.17
- **New: Survey maps** (starts turned off: Inventory Ledger settings > Survey maps). A small list on screen of every zone you hold survey reports or treasure maps for: kinds of survey, survey reports and treasure maps, in your own line format. Your bag to begin with; the bank and your other characters are switches of their own, and each zone then says where they are. The zone you are in first, two sorts, filters for surveys and maps, shown with the world map too, move and lock, `/ledger surveys` and a key. At a survey spot: a craft icon on the nodes, a node counter, how many reports for the spot are left, and an alert on your last one (on screen and/or a sound, on the first or the last node). Needs the game in English. Idea from Survey Zone List by bulton-fr.

## 2026.12.08.16
- **Trait list stays open:** like the other lists in the inventory window, it now stays open after a pick, so you can pick several in a row. It closed because it was filled again after every pick.

## 2026.12.08.15
- **Guild banks on item tooltips:** with Read guild banks on (and the tooltip line on), each guild bank that holds the item gets its own entry, such as "nUber (guild bank) 12". They are not added to "You own"; an item only in a guild bank says "In guild banks". With Read guild banks off, tooltips are as before.

## 2026.12.08.14
- **Guild banks in the inventory window** (starts turned off): Inventory Ledger settings > Inventory window > Read guild banks. Each guild bank is read when you open it, and again as items go in or out while it is open. The Place list then has Guild banks, and rows show "Guild name (guild bank)". A guild bank is the same on every account, so the newest read is kept once, without an @name, and it shows whichever accounts you pick.
- **Kept apart from what you own:** the summary, Find and the Excel file leave guild banks out.

## 2026.12.08.13
- **Trait list without doubles:** companion gear has its own traits with the same names as yours, so the inventory window's Trait list showed most traits twice. Each trait name is listed once now, and picking it finds both.

## 2026.12.08.12
- **Account list A to Z, for real:** @Name now comes before @Name02. The game compares text without spaces, so the server name in brackets pushed it down; the list now sorts by the @name alone.

## 2026.12.08.11
- **Account list A to Z:** the inventory window's Account list is sorted by name, capitals or not, with numbers in number order (@Name2 before @Name10).

## 2026.12.08.10
- **The inventory window moves and resizes:** drag it by the title to move it, and by its edges or corners to resize it. Beside the bag and on its own, each keeps its own place and size. Inventory Ledger settings > Inventory window > Reset place and size puts it back.

## 2026.12.08.09
- **The coin shows every currency:** hover or click the coin at the top left of the inventory window for every currency on all accounts together (gold first), then gold per account. Stealth mode still hides gold.

## 2026.12.08.08
- **Shorter house names:** furniture placed in a house now shows the game's name for the house, such as "Grand Gallery of Tamriel (placed)", without the nickname you gave it. This is in the inventory window, the tooltip and Find; the Excel file is unchanged.

## 2026.12.08.07
- **Fixed: rows in the inventory window overlapped.** The item name and the line under it (where it is) were drawn on top of each other. The name now sits on top and the where line under it.
- **Settings show the right state when opened:** a switch changed in Start here or by a command now shows correctly (and is no longer grayed out by mistake) the moment the settings page opens.

## 2026.12.08.06
- **Fixed: the inventory window opened empty** (no items, and the Account list had nothing in it). It checked whether it was visible a moment before the game showed it, so it never filled itself.

## 2026.12.08.05
- **Fixed in Inventory Ledger settings:** "One line per place" stayed grayed out after you turned on "Show what I own on item tooltips", and the Item tooltips box still said off. The page now updates the moment you change a switch.
- **Button name:** "Open the inventory window" was cut off in the settings; it is now "Open the window".

## 2026.12.08.04
- **New: inventory window,** a list of everything you own on every account, beside the bag, bank, guild bank or house storage (each starts turned off: Inventory Ledger settings > Inventory window), or on its own with `/ledger window` or a key you bind.
- **Filters with several picks:** Account, Place, type buttons (Ctrl+click adds one), Slot, Weight, Quality and Trait. Picks in one filter mean "any of these", filters together mean "all of these". A "Showing:" line and a Clear button. Find by name or by set name only.
- **Rows:** hover for the item and where it is, double-click to link it in chat, right-click to link it, show only that item or that set. Gold and bag buttons show gold and space on every account.
- **Item tooltips, one line per place** (starts off): each place on its own line with a symbol, up to 10 places.
- **Credit:** Inventory Ledger's inventory window and tooltip are modeled on Inventory Insight by manavortex, AssemblerManiac and Sharlikran. Inventory Insight is a perfect addon, only lacking the multi-account support I needed, and one of my top three favorite addons. I recreated these parts only for that support. All code is my own.

## 2026.12.08.03
- **Tidy, nothing changes in the game:** the Summary code used the same name for two different lists in one function, which a code checker (luacheck) pointed out. The second list has its own name now.

## 2026.12.08.02
- **Guided setup on the addon page:** the ESOUI page and the README now have a "Guided setup: Start here" part near the top: what the Start here guide walks you through, and how to open it again. Nothing changes in the game.

## 2026.12.08.01
- **Changes are read five minutes after the first one:** what you gained or lost was only read on the way out of the game. Leaving by Alt+F4 or losing the connection skipped that, and that session's changes were missing until the character logged in again. Now they are also read five minutes after the first change, out of combat.
- **One window texture for all Fury addons:** the worn window texture now comes from LibFury, so this addon no longer carries its own 1 MB copy. Needs LibFury 2026.12.08.01; in Minion, update LibFury too.
- **Slash commands:** /furyledger is this addon's own command and always works. /ledger still works as before, unless another addon already uses it; then that addon keeps it.
- **Tidy:** the retired Fury's Addons Menu is no longer looked for.
- **Version numbers are now the date:** this build is 2026.12.08.01 (year, month, day, build of that day). Nothing else changes about updates.

## 1.8.24
- **Opens in front:** a window you open, the Start here guide included, now comes up in front of every other Fury window that is already open, whichever addon it belongs to. Clicking a window brings it to the front too. Before, it could open behind another one.
- **Fixed in the Start here guides:** a long switch name with a (suggested) tag ran into the row under it. The row now grows to fit.
- **Needs LibFury 1.0.5 or newer.** In Minion, search for LibFury and update it.

## 1.8.23
- **Start here guide, friendlier:** a new "How to use the summary" step (opening it, the totals, the Find box, currencies, Export / Copy). The tooltip switch carries a (suggested) tag; it still starts off until you click it.
- **Settings:** a one-line intro, the Item tooltips box says on or off after its name, Export to Excel (Windows) is now called Windows tools and Fury's Command Center is now Command Center tiles (the same names as in the other Fury addons), and those two sit at the end.
- **Needs LibFury 1.0.4 or newer.** In Minion, search for LibFury and update it.
- **Nobody's saved settings change.** Only where things sit and what they are called.

## 1.8.22
- **Start here is now a first-time guide:** the Start here button on the summary opens a short walkthrough, one step at a time, with the real settings in it: item tooltips, filling the list (and the bag space limit of the Command Center tile, with the Command Center installed), and the copy separator, keeping the Excel file ready and the Windows tools. It opens by itself with the summary the first time on a new install. Back, Next and Skip at the bottom; every choice is also in Inventory Ledger settings.
- **The one-page guide is still there:** it is now called "How the ledger works" (button on the last step of Start here, or `/ledger guide`).
- **Needs LibFury 1.0.3 or newer.** In Minion, search for LibFury and update it.
- **Nothing new to turn on.** No setting changed.

## 1.8.21
- **Stealth mode:** in the summary's Currencies table the whole Gold row now reads ••• (on characters, bank, total and both change columns), and Find leaves gold out.
- **Nothing new to turn on.** No setting changed.

## 1.8.20
- **Stealth mode:** while LibFury's Stealth mode is on, hidden accounts are left out of the list, Find and the gold tile, and gold reads ••• in the summary and the list. The Excel file keeps everything.
- **Nothing new to turn on.** No setting changed.

## 1.8.19
- **Shared helpers moved into a library:** the Fury Night look, tips, pop-ups and the other helpers every Fury addon shares used to be copied into each addon. They now come from one library, LibFury, so a fix there reaches every Fury addon at once. Nothing looks or works differently.
- **New required library:** LibFury. In Minion, search for LibFury and install it (Minion 3 does not install libraries for you). Without it, the game won't load this addon.
- **Nothing new to turn on.** No setting changed.

## 1.8.18
- **Summary opens without the long pause:** the first time you opened the Summary after logging in, the game froze for a moment while it made the roughly 900 labels the page uses. If you have opened the Summary before, it now makes them ahead, a few each frame, starting 20 seconds after you log in and never in combat. The page then opens without that pause. If you never open the Summary, it makes nothing.
- **Nothing new to turn on.** No setting changed.

## 1.8.17
- **Crisper text on light buttons:** the light violet buttons (Yes, Start, Send and the like) drew their dark text with a shadow under it, which made it look blurry. Their text now has no shadow, so it reads sharp. Dark buttons are unchanged.
- **Nothing new to turn on.** No setting changed.

## 1.8.16
- **Fixed:** an error when you hovered over a text box that has a hover tip.
- **Nothing new to turn on.** No setting changed.

## 1.8.15
- **Off means off:** the tooltip line is now hooked into the game's tooltips the first time you turn it on, not at every login. With it off, the ledger adds nothing to tooltips. Thanks to M0R for pointing it out.
- **Nothing new to turn on.** No setting changed.

## 1.8.14
- **Resize the windows:** drag any edge or corner of the Summary or the Export / Copy window to make it wider or taller. Neither can get smaller than before or bigger than your screen, and each remembers its size. Summary tables and the chart use the extra width.
- **Nothing new to turn on.** No setting changed. Until you drag a window, it opens at its old size.

## 1.8.13
- **Room for numbers:** number columns in the Summary tables take room from columns that have some to spare, and a big number too wide for its tile steps down a size.
- **Search boxes:** the text you type and the grey hint in every text box use the header font too.
- **Nothing new to turn on.** No setting changed.

## 1.8.12
- **Prose Antique everywhere:** lists, tables, numbers and every other text the addon draws now use the header font too, at the same sizes as before.
- **Nothing new to turn on.** No setting changed.

## 1.8.11
- **A worn, in-game look, same colors:** the windows now use a worn backdrop that fades out at the window's edges in place of a frame line, in the Fury Night colors, the same look as Fury's Quality of Life 1.0.23. Settings windows built by the shared look use the game's own check box, slider and dropdown list.
- **One font:** window titles, headings, tabs, buttons and hover tips use the header font (Prose Antique).
- **Softer buttons:** buttons have a faint outline that brightens under the mouse.
- **Nothing new to turn on.** No setting changed.

## 1.8.10
- **Summary rows** are a little taller (28 in place of 24), the same height as the lists in the other Fury addons, so the text no longer sits tight against the stripes.

## 1.8.9
- **Copy window:** with the Tab separator the columns ran together on screen, because the game's text box cannot draw a tab. They are now shown with " | " between them. What you copy has not changed: Select All, then Ctrl+C still copies it with tabs, without the | marks, so it pastes straight into Excel columns. The text turns violet while it is selected.

## 1.8.8
Fixes for the new look.
- **Text boxes:** the game's soft frame ran into the text inside the box. Every box is now a flat dark field with a thin edge and room around the text.
- **Prepare the Excel file** button is wider, so its words have room.

## 1.8.7
A new look, same colors. Nothing new to turn on.
- **Its own icon:** a treasure chest, in the title bar and on the settings page.
- **Dates and times** on screen read "Dec 2 3:05 PM", with the clock picked in Fury's Command Center settings > Dates and times (12 or 24 hour). The copy window and the Excel file keep the 2026-12-02 15:05 form, so they still sort.
- **Buttons** are flat Fury Night buttons that light up under the mouse, and every text box looks the same: dark, with an edge that turns violet while you type.
- **Hover tips** are drawn in the addon's own colors, in place of the game's tooltip.
- **Confirm pop-ups** are drawn in Fury Night colors: Enter confirms, Esc cancels.
- **Windows fade in** when they open (0.12 seconds).
- **Settings:** the boxes are sorted A to Z, and the page title matches the windows.

## 1.8.6
- **The "You own" tooltip line is up to date right away.** After you looted, sold, banked or withdrew something, the line kept showing the old count until you opened the summary or logged out. Now it reads what changed the moment you point at an item. Nothing is read when nothing changed.

## 1.8.5
- **Settings page in boxes:** each feature now sits in its own box that opens and closes (Copy window, Item tooltips, Scanning, Export to Excel, and Fury's Command Center when it is installed), the same look as every Fury addon. A new Start here button and Open the summary stay at the top, More from Fury stays open at the bottom. Nothing else changes: every setting keeps its value.

## 1.8.4
- **More from Fury** now lists Fury's Tank Tools.

## 1.8.3
- **Fury's Command Center tiles** (optional): with the Command Center installed, this addon can show bag or bank space running low (on from the start), materials running low from a watch list you type in this addon's settings, gold on all your characters, and guild store listings with less than a day left (read when you look at your listings at a guild trader). The last three start turned off; turn them on in the Command Center's settings. The free-slot limit and the watch list are in this addon's settings, under Fury's Command Center.
- **Fury's Command Center isn't installed?** A small panel beside this addon's window says what it is and how to get it: in Minion, search for Fury's Command Center, or open its ESOUI page or copy the link. It shows only while the window is open and never pops up by itself. "Don't show again" hides it in every Fury addon.
- **More from Fury** now lists Fury's Command Center.

## 1.8.2
- **Fury's Addons Menu is now optional.** This addon no longer needs it to load. With it installed you still get the Fury sidebar, `/fury` and the title-bar icons; without it everything else works the same. Fury's Addons Menu is being replaced by Fury's Command Center soon.

## 1.8.1
- **Fixes game crashes during writ runs.** Every item change (each writ you hand in, each loot) made the addon read your whole backpack, craft bag and wallet again a moment later, and again at every loading screen. On a writ run that meant heavy work every few seconds, and the game could crash. Now a change only notes what changed. Everything is read in one go when you open the summary, the copy window, Find or the tooltip line, and when you log out, switch characters, quit or reload. What the addon shows and saves is the same as before. The full read when you log in is split into parts too: the bank, then your bags and wallet, then the craft bag, then storage, one part every half second instead of all at once.

## 1.8.0
- **Prepare the Excel file is on the summary window now**, next to the copy button, so you don't have to open the settings for it. It still asks before it reloads the interface. The copy button is now called **Export / Copy**, like the Guild Toolset buttons.
- **Lighter logout with "Keep the Excel file ready" on.** The list is only rebuilt when something you own actually changed, and then only the bags, banks and houses that changed are redone. Logging out after a session where nothing changed does no Excel work at all.
- **Saved settings now load the standard way** (ZO_SavedVars), as ESOUI's reviewers asked. Your settings are moved over by themselves the first time you log in, so nothing changes for you.

## 1.7.9
- **Fury's Addons Menu is now a required library**, like LibAddonMenu-2.0, so it shows in the game's Required Add-Ons list. Install it from ESOUI or Minion (Minion 3 does not install libraries for you). It gives all of Fury's addons the Fury sidebar and `/fury`.

## 1.7.8
- The manifest lists Fury's Addons Menu as an optional library without a version check, as ESOUI asks (the game does not check versions there).

## 1.7.7
- **The Fury sidebar now lives in Fury's Addons Menu.** The sidebar, the `/fury` list and the other Fury addons' icons in the title bar used to be copied into every Fury addon; that code now lives only in the optional library Fury's Addons Menu (1.3.0 or newer), as the ESOUI team suggested. With the library installed nothing changes for you and your sidebar settings carry over. Without it, this addon works the same, just without the sidebar, `/fury` and those title-bar icons.

## 1.7.6
- **Fury's Addons Menu is now a separate library.** The Fury sidebar's key and saved settings used to ship as a small folder inside every Fury addon. At the request of the ESOUI team it is now its own download, Fury's Addons Menu. It is optional: install it to keep the sidebar's key and to have the sidebar remember its settings. Without it, `/fury` and the sidebar still work. Your sidebar settings and your key carry over once it is installed.

## 1.7.5
- **Lighter loading screens.** With "Keep the Excel file ready" on, the addon rebuilt the whole Excel list (thousands of rows, every character and account) at every loading screen after anything in your bags changed. On a recruit tour or a writ run that meant heavy work at each port, the moment the game is busiest. The list and the daily totals are now built only when you log out, switch characters, quit or reload, which is when the game writes them to your PC anyway. The Excel file is the same as before.

## 1.7.4
- **Smaller version number.** The version in the title bar is now in small print, the same in every Fury window, so the name and your other Fury addons' icons stand out.

## 1.7.3
- **Title-bar icons moved to the left.** The row of your other Fury addons' icons now sits on the left of the title bar, between the addon's name and its version, the same in every Fury window. On the right it could cover other controls, such as Invite by code on the Guild Toolset's Events tab.

## 1.7.2
- **The sidebar shows only with your cursor out.** The Fury sidebar can only be clicked in cursor mode, so it now hides while you play without the cursor and comes back when the cursor does. A new box in the list (`/fury menu`), "Show the sidebar without the cursor too", keeps it on screen all the time.

## 1.7.1
- **Your other Fury addons in the title bar.** Every Fury addon's window now has a row of small icons in its title bar, one per other Fury addon you have installed. Left-click an icon to open that addon, right-click for its settings. Icons that don't fit in a narrow window are left out.
- **Slimmer sidebar.** The Fury sidebar is now about half as wide, with small icons. A new box in the list (`/fury menu`), "Bigger sidebar icons", brings the big ones back.

## 1.7.0
- **The Fury sidebar.** A slim bar of icons, one per Fury addon you have installed, that can stay on screen: left-click an icon to open that addon, right-click for its settings. Type `/fury` or press the key (Controls > Keybindings > Fury's Addons, now named "Show or hide the Fury sidebar") to show or hide it, and drag its violet line to move it. The gear on it, or `/fury menu`, opens the list of your Fury addons with the sidebar's options: a row or a column, lock in place, hide in combat. The sidebar starts turned off.

## 1.6.8
- **One key for the Fury addons menu.** "Open the Fury addons menu" now shows once in Controls > Keybindings, under Fury's Addons, instead of once under every Fury addon. If you had set a key for it, set it again there.
- Fury's Guild Management Toolset is now called **Fury's Guild Toolset**; More from Fury and the Fury addons menu show the new name.

## 1.6.7
- **More from Fury** now lists Fury's Quality of Life, a new addon of small comforts: Select all on the deconstruct screens, a fishing bite alert with the right bait, a queue alert and a lock for everything you wear.

## 1.6.6
- **The Fury addons menu.** Type `/fury`, or set the key "Open the Fury addons menu" (under this addon in Controls > Keybindings), for a small window that lists every Fury addon you have installed, each with an Open and a Settings button.

## 1.6.5
- The addon page now says what the addon really does in chat: one welcome line on a new install, pointing to `/ledger`, and nothing else unless you ask. No change in the game.

## 1.6.4
- **One shared library file.** Chat lines, the welcome line and confirm pop-ups now come from the same file every Fury addon carries, next to the look, Start here and More from Fury, so all of them stay identical. Nothing changes in how the addon works, and it still needs no other addon.

## 1.6.3
- **More from Fury.** The Start here page and the settings page now end with a short list of my other addons, with a button in the settings that opens each one's ESOUI page (the game asks first). No chat lines, no pop-ups.

## 1.6.2
- **One look across all of Fury's addons.** Every window now has the same header as the Guild Toolset: the name with its version, a **Start here** button right after it, the settings gear and the close button at the right, and a hover tip on each.
- **New: Start here page** (the button on the summary, or `/ledger start`): what it lists, when it reads, the summary and Excel in one page.
- A one-line welcome in chat on a new install.
- Chat lines start with [Inventory Ledger] and are proper chat lines; `/ledger help` lists the commands one per line.
- The summary's title is just the addon's name and version; the copy window is called "Copy for Excel". Close buttons have a hover tip.
- The export pop-up's second button is Cancel, like every other pop-up. The settings page links to the addon's ESOUI page.

## 1.6.1
- Find results now show the total item count beside the number of matches, on the summary and in chat.
- Summary page: a cell that is cut short shows its full text when you hover it.

## 1.6.0
- Find an item: a Find box on the summary page, and /ledger find <words> in chat. Type part of an item or set name to see how many you own and where, on every character and account the addon has read.
- Copy window: two new pickers. List chooses everything, this account, one character, the bank, craft bag, house storage, Furniture Vault or placed furniture. Type narrows it to one item type. A short list is a page or two instead of dozens.
- Space left: the Characters table shows each bag's free slots, and a new Space left section does the same for the bank, each coffer and the Furniture Vault. Nearly full shows in amber, full in rose. It fills in the next time each place is read.
- Split stacks: a new section lists stackable items kept in more than one place, with the count in each, so you can tidy up.
- Gear by set: a new section lists your sets by number of pieces and who holds them. Type a set name in Find to see each piece.
- Gold over time: a small bar chart of your gold for every saved day, up to 120.
- New setting "Show what I own on item tooltips". It adds one line to item tooltips, for example "You own 412: Bank 200, Craft Bag 212". It starts turned off.

## 1.5.2
- The version number now shows beside the title of the summary and copy windows.

## 1.5.1
- Smaller saved file: each item is now saved as one line of text instead of a small table, which cuts the item part of the file by more than half. Your existing data is converted the first time you log in, and every line is checked as it is converted. Nothing you see in game or in Excel changes.
- If you go back to an older version after this one, characters and storage you have not visited since show as empty until you log in on them or open them again.

## 1.5.0
A polish pass for new players, plus less work and a smaller saved file.
- Summary page: new "Still to read" section lists what the addon has not seen yet and how to add it: characters to log in on, storage coffers and the Furniture Vault to open, houses to visit. It disappears when nothing is left.
- Summary page: a character that is no longer on your account is marked "Deleted?" with the command that removes it, and no longer counts toward "characters read".
- Every button now has a hover tip, in both windows and on the settings page.
- New "Prepare the Excel file" button in the settings (also /ledger export): builds the full list for the Windows tools, then asks before it reloads the interface.
- New setting "Keep the Excel file ready". On: the full list is saved every time you log out, reload or change zone, as before. Off: it is only saved when you click Prepare the Excel file, which cuts the addon's saved file about in half. It starts turned off on new installs; if you already used the addon it stays on, so nothing changes for you unless you switch it off.
- Faster zone changes: the bank and craft bag are read once at login instead of on every loading screen, and the saved list and daily totals are only rebuilt when something you own changed.
- The copy window says how many pages there are and what to do with them.
- Windows tools 1.5.0: the Excel export tells you what to click in game when there is no list yet, shows when the list was prepared, and reads the saved file whichever way the game laid it out.

## 1.4.0
- New button in Settings > Addons > Fury's Inventory Ledger: "Get the Windows tools" opens the download page for the Excel export in your browser (the game asks first). /ledger tools does the same.

## 1.3.0
- New look, "Fury Night", shared by all of Fury's addons: deep blue-black windows with an indigo frame, a soft glow behind the title, a violet line under it and a bag icon beside it. Titles use the game's book font (Prose Antique).
- Summary page: blue column headers with a divider, striped rows, violet lines under each section, and gold amounts in gold with the game's coin icon.
- Changes since yesterday and over 7 days are green when they went up and rose when they went down.
- Chat messages and the settings title use the new violet color.
- Nothing about what the addon does or your settings has changed.

## 1.2.3
- New keybinds: Controls > Addon Keybinds > Fury's Inventory Ledger now has "Open/close the summary" and "Open/close the copy window". Both start unbound; pick your own keys.

## 1.2.2
- Esc now closes the summary and copy windows. They also bring up the mouse cursor when they open, and close when you open another game menu.

## 1.2.1
- Summary page: the account and "characters scanned" line sits under the title again instead of over the Currencies table.
- Summary and copy windows now have a solid background, so other windows and addons behind them no longer show through.
- Currencies table: account-wide currencies are listed under Bank, so the separate Account column is gone.
- Mythic items now show as "Mythic" under By quality on the summary page and in the Quality column of the copy window and export (they were left blank).

## 1.2.0
- New summary page, opened by /ledger: totals by location, item type and quality, your 25 most-owned items, and a line per character (carried, equipped, gold, last scanned).
- Currency running totals: on characters, in the bank and account-wide, with the change since yesterday and over the last 7 days.
- Currencies now update the moment they change, not only when an item does.
- The copy window moved to /ledger copy (or Copy for Excel on the summary). Both windows have a settings gear.
- The Excel export scripts (ExportToExcel.cmd and .ps1) are now a separate Windows tools download, since ESOUI addon zips may only hold addon files. They work from any folder.

## 1.1.1
- Reads your bags only when an item really changes. Durability and charge updates (constant in combat) no longer wake the addon.
- Now asks for LibAddonMenu-2.0 version 43 or newer, the current release.

## 1.1.0
- First public release.
- Lists every character's backpack, equipped gear, summoned companion's gear and wallet.
- Account-wide: bank (including ESO Plus space), craft bag, banked and account currencies.
- House storage coffers (by name or nickname) and the Furniture Vault, read when opened.
- Furniture placed in houses you own, counted per house.
- 24 columns: quality, type, slot, armor/weapon type, trait, set, style, level, CP, bound, stolen, crafted, vendor value, item ID, scan time and item link.
- In-game copy window with pages, tab or comma separated, ready to paste into Excel.
- ExportToExcel.cmd (Windows) writes the full list to a CSV on your Desktop and opens it.
- Settings page: gear on the copy window, Settings > Addons, or /ledger settings. Requires LibAddonMenu-2.0.
- /ledger chars lists characters still to be scanned; /ledger forget removes a deleted one.

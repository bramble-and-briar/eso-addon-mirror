# Fury's Inventory Toolset

**Website:** guides, videos and what's new. [toolset.furyous.me](https://toolset.furyous.me/addons/inventory.html)

Formerly Fury's Inventory Ledger. Its folder in AddOns is still `FurysInventoryLedger`.

**AI disclosure:** This addon's code was written with the assistance of AI, working from my designs and direction. I test every release in game on my own characters before it goes up, and I maintain it.

<!-- md-only -->
**Every item you own, in one list.**
<!-- /md-only -->

Ever wonder where that one item went, or how many of something you really have? The addon keeps a list of every item you own: on every character, in the bank, the craft bag, your house storage, the Furniture Vault, and the furniture placed in your houses. It also keeps your gold and every other kind of money. Look it all up on one summary page, find any item in seconds, or take the list to Excel.

**Video tutorial:** see how everything works in my video. [Watch it on YouTube](https://youtube.com/live/t_zxZSmJ8zw).

## What you need

You need three small libraries. They are free, and the addon won't load without them. In Minion, search for each one and install it.

- [LibAddonMenu-2.0](https://www.esoui.com/downloads/info7-LibAddonMenu.html) (version 43 or newer). It makes the settings page.
- [LibFury](https://www.esoui.com/downloads/info5161-LibFury.html) (2026.12.21.04 or newer). It holds the look, pop-ups and settings windows that all Fury addons share.
- [LibAsync](https://www.esoui.com/downloads/info2125-LibAsync.html) (3.1.6 or newer), by votan, Sharlikran and Dack. It spreads the addon's work out so your game stays smooth.

**Only for Market value (optional):** a price addon. Tamriel Trade Centre works on its own. Or use LibPrice with Tamriel Trade Centre, Master Merchant or Arkadius' Trade Tools.

The addon is made for keyboard and mouse. It is not built or tested for gamepad mode.

## Your first five minutes

1. Install the addon and the three libraries, then start the game.
2. Log in on one of your characters.
3. Type `/fledger` in chat and press Enter. The summary opens.
4. The first time, the **Start here** guide opens too. Follow it. It takes about two minutes.
5. Log in on each of your other characters once. Open each storage coffer and the Furniture Vault once. Walk into each house you own once.

That's all. From now on the list keeps itself up to date while you play.

## The Start here guide

Start here is a short guide with the addon's real switches in it. What you set in the guide is really set. It has 6 steps and takes about 2 minutes.

- It opens by itself the first time you open the summary.
- **Back**, **Next** and **Skip** are at the bottom. **Skip** goes to the last step. Click a dot to jump to any step.
- Nothing turns on by itself. The item tooltip line is tagged **(suggested)** as a good first try, but it stays off until you click it.
- The last step shows what is on and what is off.
- The first and the last step have a button for the intro video.
- Want it again? Click **Start here** in the summary's title bar, or type `/fledger start`.

The 6 steps:

1. **Welcome to Fury's Inventory Toolset**: One list of everything you own: every character, the bank, the craft bag and your houses.
2. **Open it and fill it**: The summary is the main window. A list called Still to read tells you what is missing.
3. **Find anything you own**: Looking for an item? The addon knows where it is.
4. **The inventory window**: A second window lists every item on every account. It can sit beside your bag or the bank.
5. **Extras: worth and copy**: See what it is all worth. Copy your list into a spreadsheet.
6. **You're set**: Good work. Here is what you turned on.

## How to open things

- **Summary:** type `/fledger` and press Enter.
- **Inventory window:** type `/fledger window`, or turn it on beside the bag or bank (see below).
- **Keys:** press Esc, click **Controls**, then click **Fury's Addons**. Under **Fury's Inventory Toolset** you can set a key to open or close the summary, the copy window and the inventory window. They all start with no key.

## What it lists

- **Each character:** its bags, the gear it wears, its companion's gear, and its money (gold, Alliance Points, Tel Var, writ vouchers).
- **Your whole account:** the bank, the craft bag, money in the bank, and money shared by the account, like Transmute Crystals and Undaunted Keys.
- **House storage:** each coffer, by its name or nickname, and the **Furniture Vault**.
- **Placed furniture:** counted per house, for houses you own.

The same item in the same place is added together. Stolen copies get their own row.

## When it reads

- When you log in, and a moment after anything in your bags, bank or craft bag changes.
- House storage and the Furniture Vault: when you open and close them.
- Placed furniture: when you walk into a house you own, and after you place or pick up furniture there.
- Your other characters only update when you log in on them.
- Missed something? The summary's **Still to read** list tells you what is missing and how to add it. It goes away when nothing is left.

## The summary

Type `/fledger`. It's one long page. Scroll down to see it all.

- **Account (top left):** shows when more than one account was read on this PC. Pick **All accounts** to add them all up, or one account by name. The page remembers your pick. It starts on the account you are logged in to. Another account shows what it had the last time you played it. In Stealth mode, the accounts you hide are left out of the list and the totals.
- **Find (top right):** type part of an item or set name. The page shows every match, how many you own, and where, on every character and account. Clear the box to go back. In chat, `/fledger find dreugh wax` does the same.
- **Tiles:** total items, different items, stacks, gold, what it sells for at a store (vendor value) and characters read. Small numbers show the change since yesterday.
- **Currencies:** every kind of money on your characters and in the bank, with the total and how much it changed today and over the last 7 days. Money shared by the whole account counts as bank.
- **Gold over time:** one bar for each saved day, up to 120 days.
- **Where it is:** items, stacks and value for each place: characters, companions, bank, craft bag, house storage, Furniture Vault and placed furniture.
- **Space left:** used and free slots in the bank, each coffer and the Furniture Vault. Almost full shows in amber, full in rose. Each character's free bag slots are in the Characters list.
- **By item type** and **By quality:** how many of each you own.
- **Most owned:** your top 25 items, and where you keep them.
- **Split stacks:** the same item kept in more than one place, and how many in each. Handy for tidying up.
- **Gear by set:** your sets by number of pieces, and who has them.
- **Characters:** what each one carries and wears, its gold, and when it was last read. Characters not read yet are listed too.

Green numbers went up. Rose numbers went down. Gold shows in gold with the coin icon.

**About the change columns:** the addon saves your totals once a day (when you log out, reload, change zones or open the summary). So the change numbers start on your second day. If there is no total saved from exactly yesterday or 7 days ago, the heading shows the date it compares to. Saved totals are kept for 120 days.

## Item tooltips

Turn on **Show what I own on item tooltips** (Inventory Toolset settings > Inventory tooltips, or in the Start here guide). Then rest your mouse on any item. You'll see a line like "You own 412: Bank 200, Craft Bag 212". It counts every character and account the addon has read.

Turn on **One line per place** too, and each place gets its own line with a small icon (bag, worn, bank, craft bag, house) and its account. Up to 10 places.

## The inventory window

A list of every item you own on every account, with filters. It can sit beside the bag, the bank, the guild bank and house storage. Each starts off: turn them on in Inventory Toolset settings > Inventory window. Or open it on its own with `/fledger window` or a key.

How to use it:

1. Pick an **Account** and a **Place** at the top (bag, worn, companion, bank, craft bag, storage, vault, placed).
2. Click a **type button**, like the game's bag tabs. A click picks one type. Ctrl+click adds or removes one.
3. Narrow it down with **Slot**, **Weight**, **Quality** and **Trait**. Each list takes several picks. Picks in one list mean "any of these". Lists together mean "all of these". So Head + Shoulders, Heavy, Legendary shows only gold heavy helms and shoulders.
4. Type in **Find** to search by name, or by set name only.
5. The **Showing:** line says what is filtered. **Clear** puts everything back.

More:

- Rest your mouse on a row to see the item. Double-click it to link it in chat. Right-click to link it, show only that item, or show its whole set.
- Rest your mouse on the coin, or click it, to see every kind of money on all accounts and gold per account. Tick accounts in the Account filter to count only those. Rest it on the bag for bag and bank space.
- Drag the title to move the window. Drag an edge or a corner to resize it. Beside the bag and on its own each remember their own spot. **Reset place and size** in the settings puts it back.

**Guild banks (optional):** turn on Inventory Toolset settings > Inventory window > **Read guild banks**. Then open each guild's bank once. Guild banks show up in the Place list. They are kept apart from what you own: item tooltips list each guild bank on its own line, and the summary, Find and the Excel file leave them out.

## Market value (optional)

What your items would sell for to other players. Turn it on in Inventory Toolset settings > Market value, and pick where the prices come from under **Prices from**. Only the price addons you have turned on are listed.

- **Summary:** a Market value tile next to Vendor value, and a Market value column in Where it is, By item type and By quality. The craft bag row tells you what your crafting materials are worth.
- **Inventory window:** a Worth column you can sort by, and the total worth of what the filters show. A second switch in the same box hides the column.
- **Which price:** Tamriel Trade Centre's sale average, or its suggested price for items with no recent sales. Master Merchant and Arkadius' Trade Tools give their average sale price.
- **What counts:** only items that are not bound and not stolen. Guild bank items never count.
- **No price:** items with no price say "no price" and are left out of the totals. The summary and the window say how many.
- **Old prices:** when Tamriel Trade Centre prices are more than 2 days old, the summary and the window tell you. Run the TTC Client to update them.
- **Easy on your game:** prices are looked up only while the summary or the window is open, a few at a time, never in a fight, at a crafting station or right after items move.

## Getting it into Excel

**The quick way (in game):**

1. Click **Export / Copy** on the summary, or type `/fledger copy`. The copy window opens.
2. Use **List** to narrow it to this account, one character or one kind of place, and **Type** to one item type, if you want.
3. Click **Select All**, press Ctrl+C, then paste into Excel.

Big lists are split into pages. Paste each page under the last one. The copy window leaves out the Item Link column to keep pages small. Columns are split by tabs (shown on screen as | marks). You can pick commas instead in the settings.

**The full file (Windows):**

1. In game, click **Prepare the Excel file** on the summary or in the settings, or type `/fledger export`. It builds the list and asks before it reloads the UI, because the game only saves when it reloads or you log out.
2. Get the free **Windows tools** once: click **Get the Windows tools** in the settings, or type `/fledger tools`. The game asks before it opens your browser. The link is also on the ESOUI page. Unzip it anywhere, for example Documents\Elder Scrolls Online. It's a separate download because ESOUI addon zips may only hold addon files.
3. Double-click `ExportToExcel.cmd`. It writes `ESO Inventory <date time>.csv` to your Desktop and opens it.

Do step 1 each time you want a fresh file. The list only stays in the saved file for a day, so the file stays small.

The .cmd and .ps1 files are plain text. You can open them in Notepad to see what they do. They only read the addon's own saved file and write one CSV file to your Desktop. They never go online, never touch the game's files, and only run when you start them.

**Columns:** Account, Character, Location, Container, Item, Qty, Quality, Item Type, Sub Type, Equip Slot, Armor/Weapon, Trait, Set, Style, Level, CP, Bound, Stolen, Crafted, Vendor Value (each), Vendor Value (total), Item ID, Scanned, Item Link.

## Settings

Open them with the gear on the summary or the copy window, or Settings > Addons > Fury's Inventory Toolset, or `/fledger settings`. Each feature has its own box. Click a box to open it.

- **Copy window:** tab or comma between columns, and a button to open it.
- **Inventory tooltips:** the "You own" line, and one line per place.
- **Inventory window:** beside the bag, bank, guild bank and house storage, read guild banks, open it, and reset its place and size.
- **Market value:** turn it on, pick where prices come from, and the Worth column.
- **Scanning:** read this character and your storage again right now.
- **Windows tools:** prepare the Excel file and get the tools.
- **Chat messages:** how many chat lines Fury addons print: All, Important only, or None.
- **Theme:** Fury's theme (navy and violet) or the ESO theme (the game's own look). It is for every Fury addon at once and shows after a reload.
- **Command Center tiles:** only with Fury's Command Center installed. How few free slots counts as low, and which materials to keep stocked.

## Commands

The old names (`/ledger`, `/ledgersettings`) still work.

- `/fledger`, `/finv` open the summary
- `/fledger start` the Start here guide
- `/fledger guide` how the addon works, on one page
- `/fledger window` the inventory window (also `/fledger inv`)
- `/fledger find <words>` where an item or set is, on every character and account
- `/fledger copy` the copy window
- `/fledger export` prepare the full Excel file (asks before it reloads)
- `/fledger scan` read everything that can be read right now
- `/fledger chars` characters read so far, and the ones still missing
- `/fledger forget <name>` remove a deleted character
- `/fledger sep tab` or `comma` what goes between columns in the copy window
- `/fledger settings` the settings page
- `/fledger tools` the Windows tools download page

## Questions

**An item is missing.** Check **Still to read** on the summary. The addon can only list places it has seen. Log in on that character, or open that coffer once.

**I deleted a character, but it's still listed.** Type `/fledger forget` and its name.

**Do my other accounts show up?** Yes. Every account that plays on this PC saves into the same file. Each one shows up after it logs in once with the addon on. NA and EU are kept apart.

**Playing two game windows at once?** Each window writes its own copy of the saved file when it logs out or reloads, so the one that saves last wins. Let one window log out before the other logs in.

**Does it work in my language?** Yes. Item names, qualities and types come from the game in your language. Column headings are in English.

## Optional: Fury's Command Center

With [Fury's Command Center](https://www.esoui.com/downloads/info5131.html) installed, this addon adds tiles to the Command Center strip and a card to its window: bag or bank space low, materials running low, gold on all characters, and guild store listings ending soon. Set them in Inventory Toolset settings > Command Center tiles: how few free slots counts as low, and which materials to keep stocked.

## Saved data

`SavedVariables\FurysInventoryLedger.lua`. One file for your whole PC, kept apart per account and megaserver. Nothing leaves your PC.

## More from Fury

- [Fury's Account Sync](https://www.esoui.com/downloads/info5106.html): make your other accounts on this PC match your main one: settings, keybinds, addon settings and builds.
- [Fury's Armory Toolset](https://www.esoui.com/downloads/info5236-FurysArmory.html): more builds than the armory has slots: unlimited variations of skills, bars, attributes, gear and champion points, loaded with a step-by-step checklist.
- [Fury's Character Toolset](https://www.esoui.com/downloads/info5078.html): every character on one board: skill lines, crafting, research, daily writs, wallet and gear.
- [Fury's Command Center](https://www.esoui.com/downloads/info5131.html): a small strip of live counts from all your Fury addons (applications, bank alerts, writs, bag space and more), and one window with a card for each.
- [Fury's Guild Toolset](https://www.esoui.com/downloads/info5063.html): an officer's toolkit: bank alerts, member and inactivity reports, trader week totals, raffles, event sign-ups and recruiting.
- [Fury's Quality of Life](https://www.esoui.com/downloads/info5115.html): small comforts for everyday play: Select all when you deconstruct, a fishing bite alert with the right bait, a queue alert and a lock for everything you wear.
- [Fury's Tank Toolset](https://www.esoui.com/downloads/info5134-FurysTankTools.html): for tanks: a warning when your target isn't taunted, a taunt list with timers, a meter, a page with your mitigation against the caps, and a full breakdown of every fight you can save.

All free on ESOUI and in Minion.

## Disclaimer

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

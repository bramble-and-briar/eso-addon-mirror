# Fury's Inventory Ledger

**AI disclosure:** This addon's code was written with the assistance of an AI coding assistant (Claude by Anthropic), working from my designs and instructions. I test every release in game on my own characters before it goes up, and I maintain it. Please report any problem in the comments.

> **New:** [Fury's Command Center](https://www.esoui.com/downloads/info5131.html) is out (optional): a small strip of live counts from all your Fury addons (applications, bank alerts, writs, bag space and more), and one window with a card for each. In Minion, search for Fury's Command Center. Fury's Addons Menu is retired: you can uninstall it.

Every item you own in one list: every character's bags and gear, the bank, the craft bag, house storage,
the Furniture Vault, furniture placed in your houses, and your currencies. See it all on a summary page
with running currency totals, copy it in game, or export it to Excel.

**Guided setup: Start here.** You don't need to read this whole page to get going. On a new install, the Start here guide opens with the first summary you open and takes you through setup in 5 short steps, one at a time. You can go Back, Next or Skip at any point.

- The switches in the guide are the real ones. What you set there is set.
- The ledger needs nothing turned on. One extra is tagged (suggested): a line on item tooltips that shows how many you own and where. It is your own click.
- The steps: item tooltips, what to visit once so the list is complete (house coffers, the Furniture Vault, your houses), how to use the summary, and getting it into Excel.
- The last step shows what is on, and has **How the ledger works**, one page on the whole addon.
- Already using it? Click **Start here** on the summary, or type `/fledger start`.

**Keyboard and mouse:** made for the keyboard and mouse interface. It is not built or tested for gamepad mode.

**Requires:** LibAddonMenu-2.0 (version 43 or newer). It is a separate download: search for it in Minion (Minion 3 does not install libraries for you) or get it from ESOUI. Without it, this addon will not load.

**Also requires:** [LibFury](https://www.esoui.com/downloads/info5161-LibFury.html) (2026.12.12.08 or newer), the shared library of all Fury addons: their look, pop-ups and settings pages. In Minion, search for LibFury (Minion 3 does not install libraries for you). Without it, this addon will not load.

**Also requires:** [LibAsync](https://www.esoui.com/downloads/info2125-LibAsync.html) (3.1.6 or newer), a library by votan, Sharlikran and Dack. It spreads the addon's background work over frames, as much each frame as your computer has room for. In Minion, search for LibAsync (Minion 3 does not install libraries for you). Without it, this addon will not load.

**Optional:** [Fury's Command Center](https://www.esoui.com/downloads/info5131.html) shows this addon's counts on its strip and a card in its window.

**Optional, for Market value:** a price addon: Tamriel Trade Centre on its own, or LibPrice with Tamriel Trade Centre, Master Merchant or Arkadius' Trade Tools. In Minion, search for its name.


## What it lists

- **Each character:** backpack, equipped gear, the summoned companion's gear, and the character's wallet
  (gold, Alliance Points, Tel Var, writ vouchers).
- **Account-wide:** bank (including the ESO Plus half), craft bag, banked currencies, and account currencies
  such as transmute crystals and Undaunted keys.
- **House storage** (each coffer by its name or nickname) and the **Furniture Vault**.
- **Placed furniture**, counted per house, for houses you own.

Identical stacks in the same place are added together. Stolen copies get their own row.

## When it reads

- At login, and a moment after anything in your bags, bank or craft bag changes.
- House storage and the Furniture Vault: when you open and close them. Open each one once after installing.
- Placed furniture: when you enter a house you own, and after you place or remove furniture there.
- Other characters only update when you log in on them.
- The summary page has a **Still to read** section that lists what is missing (characters, coffers, the
  Furniture Vault, houses) and how to add it. It disappears when nothing is left.

## Summary page (`/fledger`)

- **Find:** type part of an item or set name in the Find box (top right) to see how many you own and where,
  on every character and account read so far. Clear the box to go back. `/fledger find <words>` does the same in chat.

- **Tiles:** total items, different items, stacks, gold, vendor value and characters scanned, with the
  change since yesterday. Vendor value counts its change from the last day you opened the summary.
- **Currencies:** every currency on characters and in the bank (account-wide ones count as bank), with the total and how much it
  changed since yesterday and over the last 7 days. Currencies update the moment they change.
- **Where it is:** items, stacks, vendor value and share for each place (characters, companions, bank,
  craft bag, house storage, Furniture Vault, placed furniture).
- **Gold over time:** a bar for each saved day, up to 120.
- **Space left:** used and free slots in the bank, each coffer and the Furniture Vault. Each character's free
  bag slots are in the Characters table. Nearly full shows in amber, full in rose.
- **By item type** and **by quality:** how many of each you own.
- **Split stacks:** stackable items kept in more than one place, with the count in each.
- **Gear by set:** your sets by number of pieces, and who holds them.
- **Most owned:** your top 25 items by count, and where you keep them.
- **Characters:** items carried and equipped, gold, and when each was last read. Characters not read
  yet are listed too, and a deleted character is marked with the command that removes it.

The change columns compare against a total the addon saves once a day (at logout, reload, zoning and when
you open the summary). They fill in from your second day with the addon. If there is no saved total from
exactly yesterday or 7 days ago, the column heading shows the date it compares to instead. Saved totals are
kept for 120 days.

Changes are shown in green when they went up and in rose when they went down. Gold amounts show in gold with the game's coin icon.

## Getting it into Excel

**Full file (Windows):**
1. In game, click **Prepare the Excel file** on the summary (`/fledger`) or under `/fledger settings` (or type `/fledger export`). It builds
   the full list and asks before it reloads the interface, because the game only writes saved data when it
   reloads or you log out.
2. Download the separate **Windows tools** zip (in game: **Get the Windows tools** under `/fledger settings`, or `/fledger tools`; the game asks before it opens your browser. The link is also on the addon's ESOUI page) and unzip it anywhere,
   for example `Documents\Elder Scrolls Online`. It is not part of the addon download, because ESOUI addon
   zips may only hold addon files.
3. Double-click `ExportToExcel.cmd`. It writes `ESO Inventory <date time>.csv` to your Desktop and opens it.

Do step 1 each time you want a fresh file. The list is only kept in the addon's saved file for a day, so that file stays small.
(Until 2026.12.13.02 a **Keep the Excel file ready** switch saved the list at every logout. It is gone: the button is the only way now.)

**In game:** `/fledger copy` (or **Export / Copy** on the summary) opens the copy window. Click **Select All**, press Ctrl+C, paste into Excel.
The **List** picker narrows it to this account, one character or one kind of place, and **Type** to one item type.
Large lists are split into pages; paste each page under the last. The copy window leaves out the Item Link
column to keep pages small.

The .cmd and .ps1 files are plain-text scripts you can open in Notepad. They only read the addon's own saved
data file (`Documents\Elder Scrolls Online\live\SavedVariables\FurysInventoryLedger.lua`) and write one CSV
file to your Desktop. They never connect to the internet, never touch the game's files, and only run when you
start them. The game itself never runs them.

## Columns

Account, Character, Location, Container, Item, Qty, Quality, Item Type, Sub Type, Equip Slot, Armor/Weapon,
Trait, Set, Style, Level, CP, Bound, Stolen, Crafted, Vendor Value (each), Vendor Value (total), Item ID,
Scanned, Item Link.

## Inventory window (`/fledger window`)

A list of every item you own on every account, in the style of Inventory Insight. It can sit beside the bag,
the bank, the guild bank and house storage (each starts turned off: Inventory Ledger settings > Inventory window),
or open on its own with `/fledger window` or a key you bind.

- **Account** and **Place** pickers (bag, worn, companion, bank, craft bag, storage, vault, placed).
- **Guild banks** (starts off: Inventory Ledger settings > Inventory window > Read guild banks): each guild bank is read when you open it and added to the Place list. Item tooltips then list each guild bank on its own (not counted in "You own"); the summary, Find and the Excel file leave guild banks out.
- **Type buttons** like the game's bag tabs: click picks one, Ctrl+click adds or removes one.
- **Slot, Weight, Quality and Trait** pickers take several picks each. Picks in one filter mean "any of these",
  filters together mean "all of these": Head + Shoulders, Heavy, Legendary shows only gold heavy helms and shoulders.
  A "Showing:" line says what is filtered, and Clear resets everything.
- **Find** by name, or by set name only.
- **Move and resize:** drag the title to move it, an edge or corner to resize it. Beside the bag and on its own each keep their own place and size; Reset place and size in the settings puts it back.
- Rows show icon, name in its quality color, count, and where it is. Hover for the item tooltip, double-click to
  link it in chat, right-click to link it, show only that item or show that set.
- Hover or click the coin for every currency on all accounts (and gold per account); hover the bag for bag and bank space.
- **One line per place** (Inventory tooltips box, starts off): the tooltip lists each place on its own line with a symbol.

## Market value (starts turned off)

What your items would sell for to other players. Turn it on in Inventory Ledger settings > Market value, and pick where prices come from under **Prices from** (only the price addons you have are listed).

- **Summary:** a Market value tile next to Vendor value, with the change since the last day you opened the summary, and a Market value column in Where it is, By item type and By quality. The craft bag row tells you what your crafting materials are worth.
- **Inventory window:** a Worth column you can sort by, and under the list what everything the filters show is worth. A second switch in the same box hides the column.
- **Which price:** Tamriel Trade Centre's sale average, or its suggested price for items with no recent sales. Master Merchant and Arkadius' Trade Tools give their average sale price.
- **What counts:** only items that are not bound and not stolen. Guild bank items never count.
- **Missing prices:** items with no price show "no price" and are left out of the totals; the summary and the window say how many.
- **Old prices:** when Tamriel Trade Centre prices were downloaded more than 2 days ago, the summary and the window say so. Run the TTC Client to update them.
- **Light on the game:** prices are looked up only while the summary or the inventory window shows, a few at a time, never in a fight, at a crafting station or right after items move, and kept until you log out.

## Settings

The gear on the summary or the copy window, Settings > Addons > Fury's Inventory Ledger, `/fledger settings`
or `/fledgersettings`: open the summary, copy window separator (tab or comma), open the copy window, rescan now,
Prepare the Excel file, Get the Windows tools, and **Show what I own on item tooltips**
(starts turned off): one line on item tooltips such as "You own 412: Bank 200, Craft Bag 212".
Each feature sits in its own box: click a box to open it.

## Commands

The old names (`/ledger`, `/ledgersettings`) still work.

- `/fledger` open the summary
- `/fledger start` the Start here guide: the first setup, one step at a time
- `/fledger guide` how the ledger works, in one page
- `/fledger window` the inventory window (also `/fledger inv`)
- `/fledger find <words>` where an item or set is, across every character and account
- `/fledger copy` open the copy window
- `/fledger export` prepare the full Excel file for the Windows tools (asks before it reloads)
- `/fledger scan` read everything that can be read right now
- `/fledger chars` characters scanned so far, and the ones still missing
- `/fledger forget <name>` remove a deleted character
- `/fledger sep tab` | `comma` separator for the copy window
- `/fledger settings` the settings page
- `/fledger tools` opens the Windows tools download page (Excel export) in your browser

**Keybinds:** Controls > Addon Keybinds > Fury's Inventory Ledger has "Open/close the summary" and
"Open/close the copy window" and "Open/close the inventory window". All start unbound; pick your own keys.

## Notes

- Saved data is account-wide, separate per account and megaserver. Every account that plays on this PC
  saves into the same file.
- Two game clients at once: each client writes its own copy of the saved data at logout or /reloadui, so the
  one that saves last wins. Let one client log out before the other logs in.
- Item names, qualities and types come from the game in your client's language. Column headings are in English.

## More from Fury

- [Fury's Command Center](https://www.esoui.com/downloads/info5131.html): a small strip of live counts from all your Fury addons (applications, bank alerts, writs, bag space and more), and one window with a card for each.
- [Fury's Guild Toolset](https://www.esoui.com/downloads/info5063.html): an officer's toolkit: bank alerts, member and inactivity reports, trader week totals, raffles, event sign-ups and recruiting.
- [Fury's Character Tracker](https://www.esoui.com/downloads/info5078.html): every character on one board: skill lines, crafting, research, daily writs, wallet and gear.
- [Fury's Account Sync](https://www.esoui.com/downloads/info5106.html): make your other accounts on this PC match your main one: settings, keybinds, addon settings and builds.
- [Fury's Quality of Life](https://www.esoui.com/downloads/info5115.html): small comforts for everyday play: Select all when you deconstruct, a fishing bite alert with the right bait, a queue alert and a lock for everything you wear.

All free on ESOUI and in Minion.

## License

PolyForm Noncommercial 1.0.0. Free to use and share; selling it needs a separate license from the author.

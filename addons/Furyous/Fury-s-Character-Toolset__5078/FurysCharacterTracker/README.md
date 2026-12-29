# Fury's Character Toolset

**Website:** guides, videos and what's new. [toolset.furyous.me](https://toolset.furyous.me/addons/character.html)

Formerly Fury's Character Tracker. Its folder in AddOns is still `FurysCharacterTracker`.

**AI disclosure:** This addon's code was written with the assistance of AI, working from my designs and direction. I test every release in game on my own characters before it goes up, and I maintain it.

<!-- md-only -->
**Every character on all your accounts, in one place.**
<!-- /md-only -->

This addon puts all your characters on one big board. You can see who still has writs to do today, whose research is finished, how much gold everyone has, which skill lines are maxed, and much more. You don't have to log in on each character to check. It reads everything straight from the game, by itself.

**Video tutorial:** see how everything works in my video. [Watch it on YouTube](https://youtube.com/live/-1_m0ytWAD0).

## What you need

You need three small libraries. They are free, and the addon won't load without them. In Minion, search for each one and install it.

- [LibAddonMenu-2.0](https://www.esoui.com/downloads/info7-LibAddonMenu.html) (version 43 or newer). It makes the settings page.
- [LibFury](https://www.esoui.com/downloads/info5161-LibFury.html) (2026.12.21.07 or newer). It holds the look, pop-ups and settings windows that all Fury addons share.
- [LibAsync](https://www.esoui.com/downloads/info2125-LibAsync.html) (3.1.6 or newer), by votan, Sharlikran and Dack. It spreads the addon's work out so your game stays smooth.

The addon is made for keyboard and mouse. It is not built or tested for gamepad mode.

## Your first five minutes

1. Install the addon and the three libraries, then start the game.
2. Log in on one of your characters.
3. Type `/fct` in chat and press Enter. The board opens.
4. The first time, the **Start here** guide opens too. Follow it. It takes about two minutes.
5. Now log in on each of your other characters once. A few seconds on each is enough. They show up on the board.

That's all. From now on the board updates itself while you play.

## The Start here guide

Start here is a short guide with the addon's real switches in it. What you set in the guide is really set. It has 6 steps and takes about 2 minutes.

- It opens by itself the first time you open the board.
- **Back**, **Next** and **Skip** are at the bottom. **Skip** goes to the last step. Click a dot to jump to any step.
- Nothing turns on by itself. Some switches are tagged **(suggested)** as a good first try, but each one stays off until you click it.
- The last step shows what is on and what is off.
- The first and the last step have a button for the intro video.
- Want it again? Click **Start here** in the board's title bar, or type `/fct start`.

The 6 steps:

1. **Welcome to Fury's Character Toolset**: All your characters on one board. See who has writs to do and whose research is done.
2. **Open it and fill it**: The board is the window with all your characters on it.
3. **What is left to do today?**: The Daily tab answers that. Each row is one character.
4. **Read it, sort it, make it yours**: Colors tell you what is done. A click or two finds what you need.
5. **Let it tell you**: The addon can write a chat line when something is ready.
6. **You're set**: Good work. Here is what you turned on.

## How to open the board

- Type `/fct` and press Enter.
- Or set a key: press Esc, click **Controls**, then click **Fury's Addons**. Under **Fury's Character Toolset**, click the empty box next to the board and press a key. You can also set keys for the brag card and the research timers there.
- Type `/fct` followed by a tab name to open that tab straight away, for example `/fct daily` or `/fct wallet`.

## How to read the board

Each row is one character. Each tab at the top is a different subject.

- **Violet tile**: maxed. Nothing more to do there.
- **Bar behind a number**: how far along it is. A long bar means almost done.
- **Dim dash**: not started yet.
- **Blue**: something you picked yourself, like a role.
- **Amber**: something is waiting on you, like finished research.

More things you can do:

- Rest your mouse on any cell, column title, tab or button. A little box pops up and explains it.
- Click a column title to sort by it. Click it again to flip the order. A third click puts back your own order.
- Click a character's name to see everything saved about it.
- Right-click a row for its menu: details, move up or down, add a note, copy for Discord, or remove it.
- The bottom row counts how many characters have each column maxed. On Wallet & CP and Progress it adds them up.
- Dim rows at the bottom are characters not read yet. Log in on them once.
- Type in the **Search** box under the board to show only the rows that match: a name, or anything a column on that tab says.
- Drag the edge of the board to make it bigger or smaller.

## What each tab shows

- **Overview**: the quick look. How many skill lines of each kind are maxed, plus skill points, research, companions, riding, achievement points and hours played.
- **Class**: level, race, alliance and the three class skill lines each character uses. If you use subclassing, it shows that too. Rest your mouse on a line to see which class it comes from. **Build** says Pure or Subclass. A pure class build gets class mastery. Subclassing gives it up.
- **Weapons, Armor, Guilds & AvA, World, Crafting**: the rank of every skill line.
- **Research**: crafting traits known for Smith, Cloth, Wood and Jewelry, research slots in use, and the time until the next research finishes. Rest your mouse on a craft to see what is researching and every trait still missing. The timers count down for every character, not only the one you're on.
- **Daily**: what each character can still do today. Crafting writs (started, ready to hand in, or done), the next riding lesson, free research slots, and the first random dungeon, battleground and Tales of Tribute match of the day (those give a big bonus). The line above the board shows your daily and weekly Endeavors. Writs are found in every game language.
- **Weekly**: the weekly leaderboards. First this week's trial (some weeks a group arena) and this week's arena, named the way the game names them. Then Infinite Archive (solo and duo), battlegrounds, and the reward tier in your Cyrodiil home campaign. Each row shows who ran what this week. The bottom row is your account's best score and place. A leaderboard keeps one score per account, and rewards go to the top 500. **Amber** means a score outside the top 500, so you know which run to do again. The line above counts down to the weekly reset. Everything clears by itself when a new week starts.
- **Collections**: recipes, furnishing plans, motifs, scribing, riding, companions and time played.
- **Skill points**: where your missing skill points are. Skyshards (rest your mouse on it to see which zones still have some), public dungeon group events, and Alliance War rank.
- **Wallet & CP**: gold, Tel Var, Alliance Points, writ vouchers and bag space per character, with totals. Also champion points spent in each tree. The line above shows your bank and what the whole account shares, like Transmute Crystals, Undaunted Keys, Seals of Endeavor and Crown Gems.
- **Progress**: what each character gained in the last 7 and 30 days: gold, hours played, skill points, achievement points and traits. The addon saves one line for each day you play a character, so numbers show up from your second day on.
- **Roles & gear**: click a blue cell to pick a role (Tank, Healer, DPS, any two, or all three), the kind of gear for DPS and for tank or healer (Trial set, Crafted set, Overland set, Mixed, None) and a planned race. **Wearing** shows the sets the character had on when it was last read (rest your mouse on it to see every slot). **Note** is for anything you want to remember.

## The buttons under the board

- **Research timers** (`/fct timers`, or a key): every research in progress, one line each, soonest first. Finished research and free slots are at the top in amber.
- **Brag card** (`/fct brag`, or a key): your best numbers on one screen, made for a screenshot. Hours played, champion points, skill points, skill lines maxed, traits researched, Grandmaster crafters, scribing, companions, riding, set items, outfit styles, and the roles you play on every class.
- **Copy for Discord**: the tab you are looking at, as text. It opens already selected. Press Ctrl+C, then paste it anywhere. For just one character, right-click its row.
- **Export to Excel** (`/fct export`): see Windows tools below.
- **Read this character** (`/fct scan`): reads the character you are on again right now.

## Your other accounts

The drop-down at the bottom left of the board, under the rows, picks which account and server you are looking at. Every account that plays on this PC saves into the same file, so each one shows up after it logs in once with the addon on. Another account shows what it saved the last time it logged out.

**Playing two game windows at once?** The game keeps one saved file per addon for the whole PC. Each game window reads it when it logs in and writes it when it logs out, so the one that saves last wins. The other window's progress since its login is lost. This is true for every addon that saves across accounts. Let one window log out before the other logs in.

## Alerts

The addon can tell you in chat when research finishes or a riding lesson is ready, on any character on any account on this PC. It can also give you one line at login with everything that finished while you were away. These start turned off. Turn them on in the Start here guide or in the settings. `/fct alerts on` and `/fct alerts off` switch the two alerts together.

## Settings

Open them with the gear at the top of the board, or Settings > Addons > Fury's Character Toolset, or `/fct settings`. Each feature has its own box. Click a box to open it.

- **Alerts while you play**: the research and riding alerts, the summary at login, and how chatty they are.
- **Board**: open the board every time you log in, and put every window back in the middle of the screen.
- **Tabs to track**: untick a tab you never use. It leaves the board, and after a reload the addon stops reading what only that tab needs. Every tab starts on.
- **Characters to track**: untick a character you don't want on the board. It is not read when you log in on it. Every character starts on.
- **Windows tools**: get the tools, export to Excel, and how the offline viewer works.
- **Chat messages**: how many chat lines Fury addons print: All, Important only, or None.
- **Theme**: Fury's theme (navy and violet) or the ESO theme (the game's own look). It is for every Fury addon at once and shows after a reload.
- **Command Center tiles**: only with Fury's Command Center installed. It says where this addon's tiles are switched.

## Windows tools (optional, separate download)

The offline viewer and the Excel export run outside the game, so they are a separate free download called **Fury's Character Toolset Windows Tools**. You don't need them to use the board.

1. In game, click **Get the Windows tools** in the settings, or type `/fct tools`. The game asks before it opens your browser. You can also use the link on the ESOUI page.
2. Unzip the download into any folder, for example Documents\Elder Scrolls Online.
3. The game only saves when you log out or type /reloadui. Do one of those first.

**Offline viewer.** Double-click **Open Offline Viewer.cmd**. The same board opens in your web browser with the game closed, for every account and server on this PC. It has every tab, Start here, research timers, the brag card, details and Copy for Discord.

**Export to Excel.** The easy way: open the offline viewer and click **Save for Excel**. The other way: double-click **Turn On Auto Export.cmd** once. After that, click **Export to Excel** on the board. The UI reloads, and a few seconds later `ESO Characters.csv` is in Documents\Elder Scrolls Online, one row per character for every account.

On a Mac, or without the tools: the export rows are in the saved data file, as lines starting with `FCT|`, separated by tabs.

## Commands

- `/fct` open or close the board
- `/fct start` the Start here guide
- `/fct guide` how the board works, on one page
- `/fct daily`, `/fct wallet` and so on: open that tab (`traits` for Research, `points` for Skill points, `sets` for Roles & gear)
- `/fct brag` the brag card
- `/fct timers` the research timers window
- `/fct research` research slots and timers, in chat
- `/fct unread` characters never read, read by an older version, or not read in 7 days (`/fct unread 30` for 30 days)
- `/fct alerts on` or `off` the research and riding alerts
- `/fct scan` read this character again now
- `/fct export` export to Excel
- `/fct settings` the settings page
- `/fct tools` get the Windows tools
- `/fct ids` the game's own ID numbers for the tracked skill lines and companion quests (for translators)

## Questions

**A character is missing.** Log in on it once with the addon on. If you removed it before, turn it back on in Character Toolset settings > Characters to track.

**The numbers are old.** A character only updates when you log in on it. Research and riding timers keep counting for all of them.

**How are skill points counted?** Points spent, the way the game counts them (subclass skills cost double), plus points not spent yet. The most you can have is 586.

**My Vampire or Werewolf line is gone in game but still on the board.** The game hides those lines when you are cured, so the board keeps the best rank it has ever seen.

**Why does Alliance War show only one line?** It shows Assault. Support ranks along with it. In the same way, Antiquities shows Excavation, and Scrying ranks along with it.

**When does a companion count?** The companion is shared by your whole account, but each character has to finish the companion's first quest to use it. It counts once that quest is done there, or once you have called that companion on that character. Level and rapport are saved while the companion is out.

**What does Wearing show?** What the character had on when it was last read. The addon never changes your gear.

**What does Trials count?** Trial quests handed in during the last 7 days.

**Scribing and motifs?** Scribing counts grimoires and scripts known. Motifs counts styles known in full, using the game's own count. It can be one or two off from crafting addons that count chapters by hand.

**Does it work in my language?** Yes. Skill lines, writs and companion quests are matched by the game's own ID numbers, so it works in any game language. Names on the board are in English.

**I renamed a character.** It keeps its row. To remove a deleted character, right-click it and pick Remove.

**Does it slow my game down?** It reads everything once after login, then only what changed. It never reads during combat, and a burst of changes counts as one.

## Optional: Fury's Command Center

With [Fury's Command Center](https://www.esoui.com/downloads/info5131.html) installed, this addon shows numbers on the Command Center strip and a card in its window. Writs open today and daily endeavors left are on from the start. **Ready for you** (turn it on in Command Center settings) counts characters with a free research slot, riding lessons ready, daily rewards waiting, characters with skill points to spend, and weeklies left. Rest your mouse on it for the list. With the Command Center's inbox on, the research and riding alerts also leave a line there.

## Saved data

`SavedVariables\FurysCharacterTracker.lua`. One file for your whole PC, kept apart for NA and EU. Nothing leaves your PC.

## More from Fury

- [Fury's Account Sync](https://www.esoui.com/downloads/info5106.html): make your other accounts on this PC match your main one: settings, keybinds, addon settings and builds.
- [Fury's Armory Toolset](https://www.esoui.com/downloads/info5236-FurysArmory.html): more builds than the armory has slots: unlimited variations of skills, bars, attributes, gear and champion points, loaded with a step-by-step checklist.
- [Fury's Command Center](https://www.esoui.com/downloads/info5131.html): a small strip of live counts from all your Fury addons (applications, bank alerts, writs, bag space and more), and one window with a card for each.
- [Fury's Guild Toolset](https://www.esoui.com/downloads/info5063.html): an officer's toolkit: bank alerts, member and inactivity reports, trader week totals, raffles, event sign-ups and recruiting.
- [Fury's Inventory Toolset](https://www.esoui.com/downloads/info5099.html): every item you own in one list, across all your characters, the bank and your houses, with export to Excel.
- [Fury's Quality of Life](https://www.esoui.com/downloads/info5115.html): small comforts for everyday play: Select all when you deconstruct, a fishing bite alert with the right bait, a queue alert and a lock for everything you wear.
- [Fury's Tank Toolset](https://www.esoui.com/downloads/info5134-FurysTankTools.html): for tanks: a warning when your target isn't taunted, a taunt list with timers, a meter, a page with your mitigation against the caps, and a full breakdown of every fight you can save.

All free on ESOUI and in Minion.

## Disclaimer

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

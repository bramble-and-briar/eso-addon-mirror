# Fury's Quality of Life

**AI disclosure:** This addon's code was written with the assistance of an AI coding assistant (Claude by Anthropic), working from my designs and instructions. I test every release in game on my own characters before it goes up, and I maintain it. Please report any problem in the comments.

> **New:** [Fury's Command Center](https://www.esoui.com/downloads/info5131.html) is out (optional): a small strip of live counts from all your Fury addons (applications, bank alerts, writs, bag space and more), and one window with a card for each. In Minion, search for Fury's Command Center. Fury's Addons Menu is retired: you can uninstall it.

Small comforts for everyday play in The Elder Scrolls Online. Each one is a switch on the settings page.

**Everything starts turned off.** The addon does nothing until you turn a feature on.

**Requires:** [LibAddonMenu-2.0](https://www.esoui.com/downloads/info7-LibAddonMenu.html) (version 43 or newer). It is a separate download: search for it in Minion (Minion 3 does not install libraries for you) or get it from ESOUI. Without it, this addon will not load.

**Optional:** [Fury's Command Center](https://www.esoui.com/downloads/info5131.html) shows this addon's counts on its strip and a card in its window.

## Select all on the deconstruct screens

Adds a **Select all** button next to the big item slot on every deconstruct screen:

- blacksmithing, clothing, woodworking and jewelry stations
- enchanting tables, when you extract glyphs
- the deconstruct-anything screen of Giladil the Ragpicker

One switch turns it on everywhere. One click puts every item of the list you are looking at into the slot. It only selects: nothing is deconstructed until you press the game's own Deconstruct key, and the game still asks you to confirm. The game takes up to 100 items at a time, so with more than that you deconstruct and click Select all again. **Select none**, right under it, empties the slot again.

### What Select all leaves alone

Always:

- items you locked in the game
- items FCO ItemSaver or Item Saver protect from deconstruction, if you use one of them (neither is needed)

Until you allow it in the settings:

- gear that belongs to an item set
- set pieces that are not in your Set Collection yet
- gear with a trait this character can still research
- gear made by a player
- gear saved in an Armory build
- anything better than the quality you choose (it starts at Superior, blue)

After each click a chat line says how many items were selected and why the others were left out. You can still add any of them by hand.

**Keep the slot filled** (its own switch): after Select all, each deconstruct is followed by the next batch, so a full bag is only a few presses of the Deconstruct key. It stops when the list is empty, when you click Select none or when you leave the station.

## Fishing

Four switches, all start turned off.

**Bite alert.** Plays a sound and flashes "Fish on the line!" across the screen the moment a fish bites, so you can look away while you wait. You still reel in yourself. The settings let you pick the sound, or no sound, and have a button to try it.

**Choose the right bait.** When you look at a fishing hole, the bait that fits its water is chosen for you:

| Water | Baits |
| --- | --- |
| Foul | Crawlers, Fish Roe |
| River | Insect Parts, Shad |
| Lake | Guts, Minnow |
| Saltwater | Worms, Chub |

If you carry both baits for that water, the one you have the most of is used. With neither in the bag, Simple Bait is used if you have any. A chat line says what was chosen. The bait is chosen once each time you look at a hole, so a bait you pick by hand afterwards stays until you look away. The water is read from the English name of the fishing hole, so this part needs the game in English.

**Bag nearly full warning.** When a fish bites and your bag has 5 free slots or fewer, a chat line and a short sound say so.

**Rare fish callout.** When a rare fish (the kind the fishing achievements count) lands in your bag, its name flashes across the screen and a chat line links it.

## Queue alert

When the dungeon finder, a battleground queue or another group finder queue asks if you are ready, a sound and "Your queue is ready!" across the screen tell you. You still accept it yourself, unless Accept the ready check is on. It has its own sound choice and a button to try it. Starts turned off.

**Accept the ready check** (its own switch): when the queue pops, it is accepted for you after a short wait, 3 seconds unless you change it (0 to 10). Decline it in that time to stay out. It waits while you are in combat, and a chat line says when it accepted. Works with or without the alert. Starts turned off. If you use Bandits User Interface, untick its "Auto confirm" box (on the queue timer while you are queued) so only one of them accepts.

## Lock what I'm wearing

One click puts the game's own lock on every piece of gear the character has on, both weapon bars included. A locked item can't be deconstructed, sold, traded or destroyed, and Select all never picks it up. **Unlock what I'm wearing** takes the locks off again. Both are buttons in the settings, `/qol lock` and `/qol unlock`, and keys you can bind. With **Buttons on the inventory screen** turned on, both also sit under your weapons on the left of the inventory screen. It locks what is worn at that moment, so click it again after you change gear.

## Dungeon Finder A to Z

**Dungeons in A to Z order** puts the normal and veteran dungeon lists of the Dungeon Finder in A to Z order, by the game's own names, so it works in every language. Random dungeon stays at the top. **DLC dungeons in gold** makes dungeons that come with a DLC or chapter stand out. Both start turned off.

## Combat log on autopilot

The game's own combat log (`/encounterlog`) writes every hit, heal and buff of a fight to `Documents\Elder Scrolls Online\live\Logs\Encounter.log`, for combat log websites. Pick the places (group dungeons, trials, arenas, the Endless Archive, houses, battlegrounds, Cyrodiil, Imperial City): the log turns on when you arrive and off again when you leave. Only a log this addon started is turned off; one you started yourself is left alone. Group dungeons, trials and arenas each have a **normal or veteran** choice: both, veteran only, or normal only. **When you arrive** picks Automatically or **Ask each time** (a small pop-up). A movable **LOG marker** shows while it records. `/qol log` and a key turn it on or off by hand. The file grows fast, hundreds of MB over an evening of trials, so delete old logs now and then. Every switch starts turned off.

## @names in the group window

Shows @names instead of character names in the group window, the leaderboards and the Emperor list, one switch each. Hover a name to see the character name. All start turned off.

## Chest and heavy sack callout

Addons can't send chat by themselves, so these only fill the group chat box: press Enter to send, or Escape to drop it. Only while you are in a group, and never while you are already typing.

- **Chests:** when you finish picking a chest's lock in a group dungeon or trial, the box opens with "Chest found (Advanced)". Its own switch adds chests in delves and out in the world.
- **Heavy sacks:** when your crosshair lands on a Heavy Sack, the box opens with "Heavy sack here". Needs the game in English.
- Both texts can be changed in the settings. Both start turned off.

## Who pulled

In group dungeons, trials and arenas, one line in your own chat window says which group member went into combat first. Nobody else sees it. It can also flash on screen, or go in the group chat box for you to send. The game doesn't tell addons what other players hit, so it is a good guess, not a referee. Starts turned off.

## Both bars

Our own action bar in two rows: your front bar on top, your back bar under it, and a green arrow at the bar you are on. Your quickslot sits on the left, and on the right both ultimates, front on top and back under it. Every slot shows how long its effect has left. Each ultimate can show your ultimate points: green when you have enough for it, yellow at 90%, red below. The bar you are not on is dimmed, ultimate included. Key labels, the quickslot and points with cost each have their own switch; move it and size it in the settings. It only shows: your keys still fire the game's own buttons, so a back-bar skill or the back-bar ultimate needs a bar swap first. "Hide the game's action bar" leaves only ours on screen. Starts turned off.

## Crux on skills

For Arcanists: the number of crux you have (1 to 3), bottom right on every slotted skill that uses crux, such as Fatecarver and Remedy Cascade, on the game's action bar and on our Both bars. Green at 3. Starts turned off.

## Stack tracker

A small row for each class stack you turn on: Arcanist crux, Sorcerer Bound Armaments, Dragonknight Molten Whip (Seething Fury), Nightblade Grim Focus and its morphs, Necromancer Flame Skull and its morphs, and Warden Fetcher Infection. Each row has a box per stack that lights up with the skill's icon, filling in from the bottom as the stack comes in, framed gold when they are all full. A row shows while its skill is slotted on either bar, or while you have stacks. Its own switches add the time left as a number, a timer bar, a warning when the stacks are about to run out (red, pulsing, and a sound if you like), a pulse or a sound when they are full, and only in combat. Move it and size it in the settings. Starts turned off.

## Armory style

The game's Armory saves your gear, skills and champion points, but not your look. With this on, saving an armory build also saves what you have out: costume, hat, hair, skin, polymorph, markings, adornments, personality, mount and pet, and with their own switches your title and group finder role. Loading the build puts them back one at a time, waiting until the game confirms each one, and never in combat. A pet or mount you can't use where you are (a house, Cyrodiil) goes back when you next arrive where you can. The title is saved by its name, so unlocking a new title can't change it. A chat line says what was saved or put back, and `/qol styles` lists what each build keeps. "Show the saved look on the armory screen" puts small icons of what the open build keeps at the right of its header (hover one for its name and the saved title). "Lock button for armory builds" adds a lock next to the build's arrow: a locked build can't be saved over by accident, but still loads. "Sort the armory builds" adds "Sort:" at the top right of the armory screen to list builds in the game's order, by name, first saved, last saved, last loaded or group role (the game keeps no dates for builds, so times count from the first save or load with it on). "Suggest build names" adds "Suggest a name" to the armory's build settings window: a short name from the build's role (Tank, Heal, DPS), the classes its skills come from (Arc, DK, NB, Sorc, Plar, Den, Necro) and up to three gear sets by their common nicknames, for example "Tank Arc/DK/NB Null/Spat/Slime", cut down to fit the game's name limit. All four keyboard mode only, each with its own switch. Its own switch shows "Current build:" with the build's icon and name at the top of the armory screen (keyboard mode): the build whose skills on both bars and gear match what you have on now, or UNK when none does. Starts turned off.

## Bind for the Set Collection

Gear that binds when equipped only goes into your Set Collection once it is bound. One click (a button in the settings, a key, or `/qol bind`) binds every such piece in your bag you haven't collected yet, after a pop-up that says how many. Locked and stolen items are left alone, and so are items looted in a group that can still be traded. Of the same piece only one is bound, the lowest quality, and nothing better than the quality you pick (Epic at first). Bound items can't be traded or sold to other players any more. "Bind when looted" (its own switch) does it as new pieces land in your bag, without asking. Starts turned off.

## Hidden game settings

A few of the game's own settings that its menus don't show: the frame rate limit (takes full effect after logging out to character select), skipping the logos at start-up, detail texture maps and the game language (asks first, then reloads the UI). They are saved by the game for every character and stay as you set them even without this addon. The settings page shows what the game has now; nothing changes until you change it.

## Commands and keys

| Command | What it does |
| --- | --- |
| `/qol` | Open or close the Start here page |
| `/qol settings` | Open the settings |
| `/qol select` | Select all on the deconstruct screen you have open |
| `/qol lock` | Lock everything you are wearing |
| `/qol unlock` | Unlock everything you are wearing |
| `/qol log` | Turn the combat log on or off |
| `/qol bind` | Bind your uncollected set pieces (asks first) |
| `/qol styles` | List the look saved with each armory build |
| `/qol help` | List the commands |

`/furyqol` does the same, in case another addon uses `/qol`.

Under Controls > Keybindings > Fury's Quality of Life you can give Select all, Lock, Unlock, the combat log and Bind for the Set Collection their own keys.

The Select all buttons are part of the keyboard and mouse interface. In gamepad mode they are not added.

## More from Fury

- [Fury's Command Center](https://www.esoui.com/downloads/info5131.html): a small strip of live counts from all your Fury addons (applications, bank alerts, writs, bag space and more), and one window with a card for each.
- [Fury's Guild Toolset](https://www.esoui.com/downloads/info5063.html): an officer's toolkit: bank alerts, member and inactivity reports, trader week totals, raffles, event sign-ups and recruiting.
- [Fury's Character Tracker](https://www.esoui.com/downloads/info5078.html): every character on one board: skill lines, crafting, research, daily writs, wallet and gear.
- [Fury's Inventory Ledger](https://www.esoui.com/downloads/info5099.html): every item you own in one list, across all your characters, the bank and your houses, with export to Excel.
- [Fury's Account Sync](https://www.esoui.com/downloads/info5106.html): make your other accounts on this PC match your main one: settings, keybinds, addon settings and builds.
- [Fury's Tank Tools](https://www.esoui.com/downloads/info5134-FurysTankTools.html): for tanks: a warning when your target isn't taunted, a taunt list with timers, a meter and a page with your mitigation against the caps.

All free on ESOUI and in Minion.

## Credits

- Written by Furyous.
- Settings page uses LibAddonMenu-2.0 by Seerah and sirinsidiator.
- Works alongside FCO ItemSaver by Baertram and Item Saver by Randactyl: what they protect is left alone.
- Ideas from these addons, with thanks to their authors (our code is written from scratch):
  - [DungeonOrder](https://www.esoui.com/downloads/info3701-DungeonOrder-AlphabeticalorderforDungeons.html) by KrykiZZ (Dungeon Finder A to Z)
  - [Easy Stalking](https://www.esoui.com/downloads/info2332-EasyStalking-Encounterlog.html) by muh (combat log on autopilot)
  - [Group User ID](https://www.esoui.com/downloads/info2589-GroupUserID.html) by @Jarva and @Masteroshi430 (@names in groups)
  - [Lockpick Notifier](https://www.esoui.com/downloads/info3085-LockpickNotifier.html) by Rednas (chest callout)
  - Who Pulled by @Duesentrieb (who pulled)
  - [Fancy Action Bar+](https://www.esoui.com/downloads/info3938-FancyActionBar.html) by Incanus, dack_janiels, nogetrandom and andy.s (both bars and crux on skills)
  - [Combat Metronome](https://www.esoui.com/downloads/info3987-CombatMetronomeGCDTrackerbeta.html) by Darianopolis and barny (stack tracker)
  - [Armory Style Manager](https://www.esoui.com/downloads/info3949-ArmoryStyleManagerforUpdate44.html) by @CyberOnEso, @Dekakaruk and loosej (armory style, saved-look icons and build lock)
  - [AutoBind](https://www.esoui.com/downloads/info3217-AutoBind.html) by ShinyBones (bind for the Set Collection)
  - [Advanced Game Settings](https://www.esoui.com/downloads/info3173-AdvancedGameSettings.html) by @code65536 (hidden game settings)
  - [Bandits User Interface](https://www.esoui.com/downloads/info1643-BanditsUserInterface.html) by secretrob and Hoft (accept the ready check)
- Game API details from the ESOUI wiki and ZeniMax's ESO UI source code.
- License: PolyForm Noncommercial 1.0.0. Free to use and share; selling it needs a separate license from the author.

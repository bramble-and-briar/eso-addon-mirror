# Fury's Quality of Life

**AI disclosure:** This addon's code was written with the assistance of an AI coding assistant (Claude by Anthropic), working from my designs and instructions. I test every release in game on my own characters before it goes up, and I maintain it. Please report any problem in the comments.

> **New:** [Fury's Command Center](https://www.esoui.com/downloads/info5131.html) is out (optional): a small strip of live counts from all your Fury addons (applications, bank alerts, writs, bag space and more), and one window with a card for each. In Minion, search for Fury's Command Center. Fury's Addons Menu is retired: you can uninstall it.

Small comforts for everyday play in The Elder Scrolls Online. Type `/qol` for its main window: the features on the left in five groups (Combat, Gear and bags, Groups and dungeons, Upkeep, World and game), each marked On or Off; pick one and what it does comes first on the right, with its settings right under it. The same settings are also in Settings > Addons > Fury's Quality of Life (the gear at the top right of the window, or `/qol settings`). New here? **Start here** in the window's title bar (or `/qol start`) is a short guide through the features, with each one's main switch; on a new install it opens the first time you type `/qol`.

**Everything starts turned off.** The addon does nothing until you turn a feature on.

**Guided setup: Start here.** You don't need to read this whole page to get going. On a new install, the Start here guide opens the first time you type /qol and takes you through setup in 8 short steps, one at a time. You can go Back, Next or Skip at any point.

- The switches in the guide are the real ones. What you set there is set.
- Nothing turns on by itself. A few switches are tagged (suggested) as a good first setup, but each one is your own click.
- The steps: the features in five small groups (Gear and bags, Groups and dungeons, Combat, Upkeep, World and game), then four things worth knowing.
- The last step lists which features you turned on.
- Already using it? Click **Start here** in the main window's title bar, or type `/qol start`.

**Keyboard and mouse:** made for the keyboard and mouse interface. It is not built or tested for gamepad mode.

**Requires:** [LibAddonMenu-2.0](https://www.esoui.com/downloads/info7-LibAddonMenu.html) (version 43 or newer). It is a separate download: search for it in Minion (Minion 3 does not install libraries for you) or get it from ESOUI. Without it, this addon will not load.

**Also requires:** [LibFury](https://www.esoui.com/downloads/info5161-LibFury.html) (2026.12.08.01 or newer), the shared library of all Fury addons: their look, pop-ups and settings pages; and [LibFoodDrinkBuff](https://www.esoui.com/downloads/info1902-LibFoodDrinkBuff.html) by Scootworks and Baertram (version 19 or newer), so the food features know every food and drink. In Minion, search for LibFury and LibFoodDrinkBuff (Minion 3 does not install libraries for you). Without them, this addon will not load.

**Optional:** [Fury's Command Center](https://www.esoui.com/downloads/info5131.html) shows this addon's counts on its strip and a card in its window.

## Deconstruct select all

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

**Accept the ready check** (its own switch): when the queue pops, it is accepted for you after a short wait, 3 seconds unless you change it (0 to 10). Decline it in that time to stay out. It waits while you are in combat, and a chat line says when it accepted. Works with or without the alert. Starts turned off. If any other addons have an auto accept turned on, turn it off there so only one of them accepts.

## Lock what I'm wearing

One click puts the game's own lock on every piece of gear the character has on, both weapon bars included. A locked item can't be deconstructed, sold, traded or destroyed, and Select all never picks it up. **Unlock what I'm wearing** takes the locks off again. Both are buttons in the settings, `/qol lock` and `/qol unlock`, and keys you can bind. With **Buttons on the inventory screen** turned on, both also sit under your weapons on the left of the inventory screen. It locks what is worn at that moment, so click it again after you change gear.

## Dungeon Finder A to Z

**Dungeons in A to Z order** puts the normal and veteran dungeon lists of the Dungeon Finder in A to Z order, by the game's own names, so it works in every language. Random dungeon stays at the top. **DLC dungeons in gold** makes dungeons that come with a DLC or chapter stand out. **Mark today's pledges** adds "(daily)" after today's three Undaunted pledges, so you can see them before you pick them up (`/qol pledges` says today's and tomorrow's in chat). The pledges follow a fixed order; the order comes from the [Undaunted Pledges page on UESP](https://en.uesp.net/wiki/Online:Undaunted_Pledges) (CC BY-SA 2.5). English dungeon names. All three start turned off.

## Stickerbook queue

A **Stickerbook queue** drop-down beside the filter of the Dungeon Finder's dungeon list (Specific Dungeon). Pick one or more lists and the dungeons they cover get ticked: missing set pieces (normal), missing monster helms (veteran), dungeon quests not done (normal or veteran), or today's pledges (normal or veteran). You press Join yourself. It reads the game's own Set Collection, your finished quests, so new dungeons count without an update. Today's pledges come from the pledge calendar (Mark today's pledges). `/qol stickerdebug` shows what it finds for each dungeon. Only the group leader, or you alone, can pick dungeons. Starts turned off.

## Cloudrest bar swap

In Cloudrest, Voltaic Overload hurts you each time you swap bars while it lasts. When it lands, swap once to your less important bar. After that one swap, the bar swap is locked until Voltaic Overload ends, so a second swap by habit can't happen. The game's swap button shows it locked. It only listens inside Cloudrest. Starts turned off.

## Combat log

The game's own combat log (`/encounterlog`) writes every hit, heal and buff of a fight to `Documents\Elder Scrolls Online\live\Logs\Encounter.log`, for combat log websites. Pick the places (group dungeons, trials, arenas, the Endless Archive, houses, battlegrounds, Cyrodiil, Imperial City): the log turns on when you arrive and off again when you leave. Only a log this addon started is turned off; one you started yourself is left alone. Group dungeons, trials and arenas each have a **normal or veteran** choice: both, veteran only, or normal only. **When you arrive** picks Automatically or **Ask each time** (a small pop-up). A movable **LOG marker** shows while it records. `/qol log` and a key turn it on or off by hand. The file grows fast, hundreds of MB over an evening of trials, so delete old logs now and then. Every switch starts turned off.

## Group @names

Shows @names instead of character names in the group window, the leaderboards and the Emperor list, one switch each. Hover a name to see the character name. All start turned off.

## Chest and heavy sack callout

Addons can't send chat by themselves, so these only fill the group chat box: press Enter to send, or Escape to drop it. Only while you are in a group, never while you are already typing, and never in the middle of a fight.

- **Chests:** when you finish picking a chest's lock in a group dungeon or trial, the box opens with "Chest found (Advanced)". Its own switch adds chests in delves and out in the world.
- **Heavy sacks:** when you loot a Heavy Sack, the box opens with "Heavy sack here". Needs the game in English.
- Both texts can be changed in the settings. Both start turned off.

## Who pulled

In group dungeons, trials and arenas, one line in your own chat window names who pulled. Your own first hit, miss or debuff on an enemy names you. When someone else pulls, the first damage report a group member shares through LibGroupCombatStats names them (optional library; most trial groups run an addon that uses it, and turning this on shares your own damage numbers through it too). When nothing comes in, it says it couldn't tell. Nobody else sees it. It can also flash on screen, or go in the group chat box once the fight is over, for you to send. Addons don't see every action of every player, so it is a good guess, not a referee. Starts turned off.

## Both bars

Our own action bar in two rows: your front bar on top, your back bar under it, and a green arrow at the bar you are on. Your quickslot sits on the left, and on the right both ultimates, front on top and back under it. Every slot shows how long its effect has left. Your ultimate points can show once, to the right of the two ultimates, and each ultimate its cost: green when you have enough for it, yellow at 90%, red below. Each ultimate is shaded from the top and brightens from the bottom up as your points near its cost, like the game's own bar, with a thin bright line at the edge of the fill. A ready ultimate is fully bright and gets a thicker frame, so it shows without the colors. The quickslot fills the same way while its cooldown runs, and its count matches the ultimate cost. Each of them flashes for a second when it is ready. The bar you are not on is dimmed, ultimate included. Key labels, the quickslot and points with cost each have their own switch; move it and size it in the settings. It only shows: your keys still fire the game's own buttons, so a back-bar skill or the back-bar ultimate needs a bar swap first. "Hide the game's action bar" leaves only ours on screen. Starts turned off.

## Crux on skills

For Arcanists: the number of crux you have (1 to 3), bottom right on every slotted skill that uses crux, such as Fatecarver and Remedy Cascade, on the game's action bar and on our Both bars. Green at 3. Starts turned off.

## Stack tracker

A small row for each class stack you turn on: Arcanist crux, Sorcerer Bound Armaments, Dragonknight Molten Whip (Seething Fury), Nightblade Grim Focus and its morphs, Necromancer Flame Skull and its morphs, and Warden Fetcher Infection. Each row has a box per stack that lights up with the skill's icon, filling in from the bottom as the stack comes in, framed gold when they are all full. A row shows while its skill is slotted on either bar, or while you have stacks. Its own switches add the time left as a number, a timer bar, a warning when the stacks are about to run out (red, pulsing, and a sound if you like), a pulse or a sound when they are full, and only in combat. Move it and size it in the settings. Starts turned off.

## Armory style

The game's Armory saves your gear, skills and champion points, but not your look. With this on, saving an armory build also saves what you have out: costume, hat, hair, skin, polymorph, markings, adornments, personality, mount and pet, and with their own switches your title, group finder role and the skill styles on the skills slotted on both bars. Loading the build puts them back one at a time, waiting until the game confirms each one, and never in combat. A pet or mount you can't use where you are (a house, Cyrodiil) goes back when you next arrive where you can. The title is saved by its name, so unlocking a new title can't change it. A chat line says what was saved or put back, and `/qol styles` lists what each build keeps. "Show the saved look on the armory screen" puts small icons of what the open build keeps at the right of its header (hover one for its name and the saved title). "Lock button for armory builds" adds a lock next to the build's arrow: a locked build can't be saved over by accident, but still loads. "Sort the armory builds" adds "Sort:" at the top right of the armory screen to list builds in the game's order, by name, first saved, last saved, last loaded or group role (the game keeps no dates for builds, so times count from the first save or load with it on). "Suggest build names" adds "Suggest a name" to the armory's build settings window: a short name from the build's role (Tank, Heal, DPS), the classes its skills come from (Arc, DK, NB, Sorc, Plar, Den, Necro) and up to three gear sets by their common nicknames, for example "Tank Arc/DK/NB Null/Spat/Slime", cut down to fit the game's name limit. All four keyboard mode only, each with its own switch. Its own switch shows "Current build:" with the build's icon and name at the top of the armory screen (keyboard mode): the build whose skills on both bars and gear match what you have on now, or UNK when none does (`/qol armorycheck` says what differs for each build). Starts turned off.

## Bind for the Set Collection

Gear that binds when equipped only goes into your Set Collection once it is bound. One click (a button in the settings, a key, or `/qol bind`) binds every such piece in your bag you haven't collected yet, after a pop-up that says how many. Locked and stolen items are left alone, and so are items looted in a group that can still be traded, unless you turn on "Also bind group loot you could still trade" (starts turned off). Of the same piece only one is bound, the lowest quality, and nothing better than the quality you pick (Epic at first). Bound items can't be traded or sold to other players any more. "Bind when looted" (its own switch) does it as new pieces land in your bag, without asking, and looks through the bag once more after Open all. "Bind when a vendor opens" (its own switch) looks through the bag each time you open a merchant, so pieces that were already in your bag get bound too. Both start turned off.

## Food

**Auto eat:** when your food or drink buff has 5 minutes or less left (you pick 1 to 30), the same food is eaten again from your bag. With no buff at all, it eats the food this character ate last. It finds the food in your bag that gives the buff you have, like Wizard's Wardrobe does, so there is nothing to set up (`/qol fooddebug` lists your food buff and what each food in your bag gives). Addons can only use items outside combat, so it never eats in a fight or while dead: it eats as soon as the fight is over. A chat line says what it ate, or that the food ran out. Experience drinks such as Psijic Ambrosia are never counted as food: Auto eat leaves them alone. "Where to eat" picks instances only (group dungeons, trials, arenas, the Endless Archive and battlegrounds) or everywhere.

**No food warning:** when you arrive in one of those places without a food or drink buff, "No food buff!" flashes for a second with a sound, and a chat line says so. It comes back every 3 minutes (you pick 1 to 15, or 0 for only once) until you eat or leave, but never in a fight: then it waits until the fight is over.

It knows nearly every food and drink from the first bite, through LibFoodDrinkBuff. Each starts turned off. If another addon of yours eats food for you, turn that off so they don't conflict.

## Auto repair

When a piece of gear you have on drops to 25% durability (you pick 1 to 99), it is repaired with a repair kit from your bag: of the ordinary kits, the cheapest one that brings it back to 100%. A Crown Repair Kit (from the Crown Store) repairs everything you have on at once: "Crown Repair Kits first" uses them before the ordinary kits, otherwise only when the ordinary kits are gone. Group repair kits are never used. It waits while you are in combat or dead. "Gear in your bag too" also repairs damaged gear in your backpack with ordinary kits. "Repair at merchants" (works on its own) repairs everything, worn and in your bag, for gold when you talk to a merchant who repairs, with a chat line of the cost. "Where to repair" picks instances only or everywhere. "Out of kits warning" flashes "Out of repair kits!" for a second with a sound, plus a chat line, when gear needs a repair and you have no kits, or when you arrive in an instance with none. Each starts turned off. If another addon of yours repairs with kits, turn that off so they don't conflict.

## Auto charge weapons

When an enchanted weapon you have on, front bar or back bar, drops to 20% charge (you pick 1 to 99), it is charged with a filled soul gem from your bag: of the ordinary filled soul gems, the smallest one that fills it. "Crown soul gems first" uses Crown soul gems (from the Crown Store, crown crates and rewards) before the ordinary ones, otherwise only when the ordinary ones are gone. It waits while you are in combat or dead, and charges as soon as the fight is over. A chat line says what was charged and how many soul gems are left. "Where to charge" picks instances only (to begin with) or everywhere. `/qol chargedebug` lists your weapons' charge and your soul gems, and says why it did or didn't charge. "Out of soul gems warning" flashes "Out of soul gems!" for a second with a sound, plus a chat line, when a weapon needs a charge and you have no filled soul gems, or when you arrive in an instance with enchanted weapons and none. Each starts turned off. If another addon of yours charges weapons, turn that off so they don't conflict.

## Research reminder

A few seconds after you log in, it tells you when this character has an empty research slot and still has traits to learn in that craft (blacksmithing, clothing, woodworking, jewelry). A craft with every trait learned is never named. When a research finishes while you play, it says which one and what is empty now. Each shows as a small pop-up with an OK button ("Show it on screen as a pop-up", on to begin with), or as a chat line when unticked. Never during a fight: it waits until the fight is over. At login both share one pop-up. Try it shows it now. Starts turned off. Fury's Character Tracker has its own research and riding alerts for all your characters. If both are on, you get two reminders.

## Riding reminder

A few seconds after you log in, and again the moment the wait runs out while you play, it tells you when this character can take a riding lesson. Once speed, stamina and carry are all maxed, it stays quiet for good. Pop-up or chat line, the same as the research reminder. Starts turned off.

## Pets and companions away

In trials (and, if you tick them, group dungeons, arenas and the Endless Archive), your vanity pet and your companion are put away when you arrive. One you summon after that stays out. Pet and companion each have their own switch. In a full group the game only hides your companion, and it pops back out when someone drops (for example goes link dead), then taunts or hits the wrong thing. This really dismisses it, hidden or not, so it can't pop back out. If you arrive during a fight, it waits until the fight is over. It can only put away your own companion, not other players'. When you leave for anywhere else, the pet and companion you had out when you arrived come back out (as soon as you are somewhere they are allowed, and not in combat). One you dismissed yourself stays away. Pets wait until a fight is over. A chat line says what was put away or brought back. Each starts turned off.

## Delete mail notification

Deleting a mail with nothing attached happens at once, with no "Delete this mail?" box. Mail that still holds items or gold keeps the game's own warning. If any other addons have this turned on, turn it off there so only one of them does it. Starts turned off.

## Leave group notification

Leave group, from the group window or a menu, leaves at once without the "Leave group?" box. Leaving inside a dungeon, trial or battleground throws you out of it, so there it still asks while "Still ask inside dungeons, trials and battlegrounds" is on (it is to begin with). A Leave group key under Controls > Keybindings > Fury's Quality of Life, unbound until you set it. If any other addons have this turned on, turn it off there so only one of them does it. Starts turned off.

## Large group notification

Inviting a fifth player sends the invite at once, without the "Large Group Conversion" box. Its own switch hides the chat lines "Your group is now a large group." and "...a small group." If any other addons have this turned on, turn it off there so only one of them does it. Starts turned off.

## Travel to group leader

When you join a group whose leader is somewhere else, the "Travel to group leader?" prompt is hidden. Group finder groups use the game's own jump and are not touched. You can still travel from the group window. If any other addons have this turned on, turn it off there so only one of them does it. Starts turned off.

## Friends notification

Hides the chat lines that say a friend has logged on or off. Your friends list still shows who is online. If any other addons have this turned on, turn it off there so only one of them does it. Starts turned off.

## Wayshrine confirmation

At a wayshrine, picking a place on the map takes you there at once, without the "Travel to ...?" box. Travel from the map away from a wayshrine costs gold, so it still asks unless you turn on "Also from the map anywhere". With a travel cooldown, or not enough gold, the game's own box shows as always. If any other addons have this turned on, turn it off there so only one of them does it. Starts turned off.

## Locked item confirmation

When you improve, retrait or enchant a locked item, the game makes you type CONFIRM. This types it in for you. You still press Accept yourself. Keyboard interface only. If any other addons have this turned on, turn it off there so only one of them does it. Starts turned off.

## Looting while sneaking

While you are hidden (crouched with the eye closed, or invisible), the game's own "Auto Loot Stolen" setting is turned on, so stolen items are looted the way the game auto loots. The moment you are seen or stand up, it is turned off again. It is also turned off at logout and when you turn this off, so it can never stay stuck on. The game's "Auto Loot" must be on for it to work. Taking stolen items can earn a bounty if someone sees you. If any other addons have this turned on, turn it off there so only one of them does it. Starts turned off.

## Close books

Books, notes and letters you open in the world close at once. You still learn them: lore books and skill-line books count the moment they open. Open the same book again within 10 seconds and it stays open. Books read from the Lore Library or your bag are left alone. If any other addons have this turned on, turn it off there so only one of them does it. Starts turned off.

## Open all and Fillet all

Two buttons on the inventory screen, under your weapons: Open all opens every container in your bag, one after another, and takes what is inside. Fillet all fillets every fish. The number on each says how many are in your bag. Press again to stop. They stop by themselves in combat, when your bag has 5 free slots or fewer (you pick the number), or when an item doesn't open. Locked items are skipped. One chat line at the end says what was done. Also /qol openall, /qol fillet and keys you can bind. Auto fillet (its own switch) fillets each fish as it lands in your bag, no button needed, once you stop fishing and are out of combat. If any other addons have this turned on, turn it off there so only one of them does it. Starts turned off.

## Leads

A window with every antiquity lead: zone, codex entries still missing, times dug, type, and when the leads you hold run out (Quality of Life settings > Leads, starts turned off). Show what you can still find, the leads you hold, never dug, missing lore or all; one zone, the zone you are in, or all; tick the types you want to see (none ticked shows all), or a whole group at the top: Antique maps, Furniture, Lighting, Looks, Motifs, Mounts, Mythics, Pets, Treasure. **Hide treasure** hides every Treasure lead (furnishings and motif chapters stay), **Hide finished lore** hides leads whose codex is complete, and **Hide one-time leads already dug** hides what can't drop again. The window remembers your picks. A **Where to find the lead** column says where each lead drops (from the UESP wiki, English). Click a heading to sort; hover a row for its details. A lead that gives an item, such as a mythic, shows the game's own tooltip for it (what the mythic does). `/qol leads` or a key opens it. Everything comes from the game, so it works in any language.

## Survey maps

A small list on screen of every zone you hold survey reports or treasure maps for: kinds of survey - survey reports / treasure maps, in your own line format. Your bag to begin with; **Count the bank too** and **Count my other characters too** are switches of their own, and each zone then says where they are (other characters show up after you play them once with that switch on). The zone you are in first, two sorts, filters for surveys and maps, shown with the world map too, move and lock, `/qol surveys` and a key. At a survey spot: a node counter (of 6), how many reports for that spot are left, and an alert on your last one (on screen and/or a sound, on the first or the last node). Needs the game in English. Starts turned off.

## Hidden game settings

A few of the game's own settings that its menus don't show: the frame rate limit (takes full effect after logging out to character select), skipping the logos at start-up, detail texture maps and the game language (asks first, then reloads the UI). They are saved by the game for every character and stay as you set them even without this addon. The settings page shows what the game has now; nothing changes until you change it.

## Commands and keys

| Command | What it does |
| --- | --- |
| `/qol` | Open or close the main window: what each feature does, with its settings |
| `/qol start` | The Start here guide: every feature with its main switch, one step at a time |
| `/qol settings` | Open the settings in the game's Settings > Addons |
| `/qol select` | Select all on the deconstruct screen you have open |
| `/qol lock` | Lock everything you are wearing |
| `/qol unlock` | Unlock everything you are wearing |
| `/qol log` | Turn the combat log on or off |
| `/qol bind` | Bind your uncollected set pieces (asks first) |
| `/qol openall` | Open every container in your bag |
| `/qol fillet` | Fillet every fish in your bag |
| `/qol styles` | List the look saved with each armory build |
| `/qol fooddebug` | List your food buff and what each food in your bag gives |
| `/qol chargedebug` | List your weapons' charge and your soul gems, and say why Auto charge did or didn't charge |
| `/qol surveys` | Show or hide the Survey maps list |
| `/qol leads` | Open or close the Leads window |
| `/qol pledges` | Today's and tomorrow's Undaunted pledges in chat |
| `/qol stickerdebug` | List what the Stickerbook queue finds for each dungeon |
| `/qol armorycheck` | Say why each armory build does or doesn't match what you have on |
| `/qol help` | List the commands |

`/furyqol` does the same, in case another addon uses `/qol`.

Under Controls > Keybindings > Fury's Quality of Life you can give the main window, Select all, Lock, Unlock, the combat log, Bind for the Set Collection, Open all, Fillet all, Leave group and the Survey maps list their own keys.

The Select all buttons are part of the keyboard and mouse interface. In gamepad mode they are not added.

## More from Fury

- [Fury's Command Center](https://www.esoui.com/downloads/info5131.html): a small strip of live counts from all your Fury addons (applications, bank alerts, writs, bag space and more), and one window with a card for each.
- [Fury's Guild Toolset](https://www.esoui.com/downloads/info5063.html): an officer's toolkit: bank alerts, member and inactivity reports, trader week totals, raffles, event sign-ups and recruiting.
- [Fury's Character Tracker](https://www.esoui.com/downloads/info5078.html): every character on one board: skill lines, crafting, research, daily writs, wallet and gear.
- [Fury's Inventory Ledger](https://www.esoui.com/downloads/info5099.html): every item you own in one list, across all your characters, the bank and your houses, with export to Excel.
- [Fury's Account Sync](https://www.esoui.com/downloads/info5106.html): make your other accounts on this PC match your main one: settings, keybinds, addon settings and builds.
- [Fury's Tank Tools](https://www.esoui.com/downloads/info5134-FurysTankTools.html): for tanks: a warning when your target isn't taunted, a taunt list with timers, a meter and a page with your mitigation against the caps.

All free on ESOUI and in Minion.

## License

PolyForm Noncommercial 1.0.0. Free to use and share; selling it needs a separate license from the author.

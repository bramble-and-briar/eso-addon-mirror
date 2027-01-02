# Fury's Quality of Life

*This is the full guide. The [ESOUI page](https://www.esoui.com/downloads/info5115.html) has the short version. Download it there or in Minion.*

**Credits**

- Settings page uses **LibAddonMenu-2.0** by Seerah and sirinsidiator.
- Works alongside **FCO ItemSaver** by Baertram and **Item Saver** by Randactyl: what they protect is left alone. Neither is needed.
- The addons below are great, and Quality of Life owes them its ideas. I ran many of them side by side, and with settings spread over that many places, keeping them all set up and updated got out of hand. Load screens were getting long with that many addons, too. So I made Quality of Life: one addon to load, manage and update in place of several, with settings shared by every account on the PC, plus a few tweaks I wanted. Thanks to their authors. The code here is written from scratch. Some of them do much more than the piece taken here, so keep them if you use the rest.
- The addons: [DungeonOrder](https://www.esoui.com/downloads/info3701-DungeonOrder-AlphabeticalorderforDungeons.html) by KrykiZZ (Dungeon A to Z), [Easy Stalking](https://www.esoui.com/downloads/info2332-EasyStalking-Encounterlog.html) by muh (combat log), [Group User ID](https://www.esoui.com/downloads/info2589-GroupUserID.html) by @Jarva and @Masteroshi430 (@names in groups), [Lockpick Notifier](https://www.esoui.com/downloads/info3085-LockpickNotifier.html) by Rednas (chest callout), **Who Pulled** by @Duesentrieb (who pulled), [Fancy Action Bar+](https://www.esoui.com/downloads/info3938-FancyActionBar.html) by Incanus, dack_janiels, nogetrandom and andy.s (both bars, crux on skills, and skill styles and toggles on the bar), [Combat Metronome](https://www.esoui.com/downloads/info3987-CombatMetronomeGCDTrackerbeta.html) by Darianopolis and barny (stack tracker), [Armory Style Manager](https://www.esoui.com/downloads/info3949-ArmoryStyleManagerforUpdate44.html) by @CyberOnEso, @Dekakaruk and loosej (armory style, saved-look icons and build lock), [AutoBind](https://www.esoui.com/downloads/info3217-AutoBind.html) by ShinyBones (Stickerbook bind), [Advanced Game Settings](https://www.esoui.com/downloads/info3173-AdvancedGameSettings.html) by @code65536 (hidden game settings), [Auto-Claim or Hide Tome Challenges](https://www.esoui.com/downloads/info4484.html) by @code65536 (Tome challenges), [Mass Deconstructor](https://www.esoui.com/downloads/info1118-MassDeconstructor.html) by ahmetertem and sinnereso (Refine all, auto deconstruct, a tick per screen, more kinds to leave out and best quality per kind in Select all), [PersonalAssistant](https://www.esoui.com/downloads/info3512-PersonalAssistantBankingConsumeJunkLootRepairWorkerMasteroshi430sbranch.html) by Klingo and Masteroshi430 (the checks auto refine and auto deconstruct make before they start), [Bandits User Interface](https://www.esoui.com/downloads/info1643-BanditsUserInterface.html) by secretrob and Hoft (group frames and their horn icon, group companions, the look of the quickslot picker, moving the game's prompts, resource bars, side panel, accept the ready check; delete mail, leave group, large group, travel to leader, friends, wayshrine and locked item notifications, looting while sneaking, close books, open all and fillet all, and the "(daily)" tag on today's pledges), [Wizard's Wardrobe](https://www.esoui.com/downloads/info3170-WizardsWardrobe.html) by STUDLETON, ownedbynico and JN_Slevin (auto eat, auto repair with kits and at merchants), [Auto Recharge (and repair)](https://www.esoui.com/downloads/info1091-AutoRecharge.html) by XanDDemoX and Baertram (auto charge weapons), [Dungeon Queue 4 Stickerbook](https://www.esoui.com/downloads/info3254-DungeonQueue4Stickerbook.html) by tim99, votan and Antisenil (Stickerbook queue), [Lock Weapon Swap](https://www.esoui.com/downloads/info2865-LockWeaponSwap.html) by andy.s and Immortalized007 (Cloudrest bar swap), [Survey Zone List](https://www.esoui.com/downloads/info2797-SurveyZoneList.html) by bulton-fr (survey maps), [Kyzderp's Derps](https://www.esoui.com/downloads/info2427-KyzderpsDerps.html) by Kyzeragon (bonus containers, gear check, quest tracker in trials, quickslot picker, companion rapport), [pChat](https://www.esoui.com/downloads/info93-pChat.html) by Puddy, Ayantir, DesertDwellers and Baertram (chat times and copy), [Lykeion's Aware Wolf](https://www.esoui.com/downloads/info4628-LykeionsAwareWolf.html) by Lykeion (werewolf), [PerfectPixel](https://www.esoui.com/downloads/info2103-PerfectPixel.html) by KL1SK, Baertram and DakJaniels (UI tweaks: taller lists, slimmer rows, quick menus), **LeadList** by Irhak (leads), **WritWorthy** by ziggr (the event writ list in Destroy event writs), and **GroupFinder+** by @Atharti (the group finder window).
- The food features use **LibFoodDrinkBuff** by Scootworks and Baertram (required since 1.0.40).
- Game API details from the ESOUI wiki and ZeniMax's ESO UI source code.
- License: PolyForm Noncommercial 1.0.0. Free to use and share; selling it needs a separate license from the author.

*Small comforts for everyday play. Turn on only what you want.*  
FURY'S ADDONS   [Account Sync](https://www.esoui.com/downloads/info5106.html)   |   [Armory Toolset](https://www.esoui.com/downloads/info5236-FurysArmory.html)   |   [Character Toolset](https://www.esoui.com/downloads/info5078.html)   |   [Command Center](https://www.esoui.com/downloads/info5131.html)   |   [Guild Toolset](https://www.esoui.com/downloads/info5063.html)   |   [Inventory Toolset](https://www.esoui.com/downloads/info5099.html)   |   **Quality of Life**   |   [Tank Toolset](https://www.esoui.com/downloads/info5134-FurysTankTools.html)  

**Tired of clicking forty items into the deconstruct slot one by one, or of staring at a bobber?** This addon collects small comforts like that. Each one is a switch on the settings page, and you turn on only the ones you want.  

### Your first five minutes

1. Install the addon and its four libraries (see **Requires** below), then start the game.
2. Type `/fqol` in chat and press Enter. The first time, the **Start here** guide opens.
3. Follow the guide, one step at a time. Each step has the real switches in it. Turn on a few things you like.
4. In the guide, click **Move my windows** and drag anything you turned on (skill bars, group frames and so on) where you like it. Click **Done** or press Esc.
5. Later, type `/fqol` again. The main window opens with every feature and all its choices.

### Guided setup: Start here

Start here is a short guide with the addon's real switches in it. What you set in the guide is really set. It has 8 steps and takes about 2 minutes.

- It opens by itself the first time you type `/fqol`.
- **Back**, **Next** and **Skip** are at the bottom. **Skip** closes the guide for good, the X closes it for now. Click a dot to jump to any step.
- Nothing turns on by itself. A few switches are tagged **(suggested)** as a good first try; each one stays off until you click it.
- The first and the last step have a button for the intro video.
- The last step shows what is on and what is off.
- Want it again? Click **Start here** in the main window's title bar, or type `/fqol start`.

The 8 steps:

1. **Welcome to Fury's Quality of Life**: Quality of Life is a box of small helpers. Each one saves you a click or a worry.
2. **Tidy bags, quick crafting**: Less clicking when you take gear apart or open loot.
3. **Ready for groups**: Helpers for dungeons, trials and the group finder.
4. **Share with your group**: When everyone shares, you see how the whole group did, not only you.
5. **Stay fed and repaired**: Never start a fight hungry or with broken gear.
6. **Fewer pop-ups**: The game asks a lot of questions. These switches answer some for you.
7. **Your own screen**: Add bars and windows of your own, then put them where you like.
8. **You're set**: Good work. Here is what you turned on.

The guide shows the switches most people want first, not every one. Everything else is in the main window (`/fqol`).

### Headline comfort: Select all when you deconstruct
A **Select all** button next to the big item slot puts every item of the list you are looking at into the slot with one click. It leaves your locked, set and researchable items alone, and it only selects: you still press Deconstruct yourself.  

- **Everything starts turned off.**  The addon does nothing until you turn a feature on.
- **It only selects.**  Nothing is deconstructed until you press the game's own Deconstruct key, and the game still asks you to confirm.
- **Careful to begin with.**  Set items, gear you can still research, crafted gear, Armory gear and anything better than Superior (blue) are left out until you allow them.
- **Locks are respected.**  Items you locked in the game are never selected. Neither are items FCO ItemSaver or Item Saver protect, if you use one of them.

### Placing windows: Move my windows

At the top of the settings (or `/fqol move`): every Quality of Life window you have turned on shows at once, unlocked, so you can place them against each other. The group frames show 12 sample players and the companions 3 samples, like a full trial. The game's prompts (ready checks, votes, group invites, revive), its revive bar, its death panel and its loot window, which pop up at the bottom in trials, show as boxes you can drag too. Windows of your other Fury addons (Tank Toolset, Command Center's strip) unlock with them. So do all the game's own windows its Edit HUD (Esc menu) moves: compass, quest tracker, buffs, synergy, alerts, announcements and more. A drop saves through the game's own Edit HUD, so both always agree; right-click a game box to put it back. **Game windows** on the banner shows or hides the game's boxes. Done or Esc locks them and opens the settings again. **Reset places** puts them back where they first were.  

**Keyboard and mouse:** made for the keyboard and mouse interface. It is not built or tested for gamepad mode.  

**Requires:** [LibAddonMenu-2.0](https://www.esoui.com/downloads/info7-LibAddonMenu.html) (version 43 or newer). Install it separately, from the link or by searching for LibAddonMenu in Minion. Without it, this addon will not load.  
**Also requires:** [LibFury](https://www.esoui.com/downloads/info5161-LibFury.html) (2026.12.21.07 or newer), the shared library of all Fury addons: their look, pop-ups and settings pages; and [LibFoodDrinkBuff](https://www.esoui.com/downloads/info1902-LibFoodDrinkBuff.html) by Scootworks and Baertram (version 19 or newer), so the food features know every food and drink. In Minion, search for LibFury and LibFoodDrinkBuff. Without them, this addon will not load.  
**Also requires:** [LibAsync](https://www.esoui.com/downloads/info2125-LibAsync.html) (3.1.6 or newer), a library by votan, Sharlikran and Dack. LibFury needs it, so every Fury addon does too. In Minion, search for LibAsync. Without it, this addon will not load.  

## First steps

1. Type `/fqol` in chat. The first time on a new install, a short **Start here** guide opens: one step for each thing you may want, with the real switches in it. After that the main window opens: the features on the left in six groups (Combat, Gear and bags, Groups and dungeons, Pop-ups and prompts, Upkeep, World and game), each marked On or Off, with an Overview first. Pick one and what it does comes first on the right, with its settings right under it.
2. Too many features to scroll? **Jump to**, under the search box, moves the list to a group. **Back to top**, on each group heading, moves it back up.
3. Pick **Deconstruct** on the left and turn on **Select all and Select none buttons**.
4. Open a crafting station's Deconstruct tab and click **Select all**.

## Deconstruct

*One switch turns it on everywhere. It starts turned off. Untick any screen in the settings to hide it there.*  

- **Crafting stations:**  The Deconstruct tab of blacksmithing, clothing, woodworking and jewelry stations.
- **Enchanting tables:**  The Extraction tab, for glyphs.
- **Deconstruction assistant:**  The deconstruct-anything screen of Giladil the Ragpicker.

- One click selects every item of the list on screen. The tab you are on and "Include banked items" both count, so you choose the list and the button fills the slot.
- The game takes up to 100 items at a time. With more than that, deconstruct and click Select all again.
- After each click a chat line says how many items were selected and why the others were left out, for example: Selected 31 items. Left out 6: 4 set items, 2 with a trait to research.
- **Select none**, right under it, empties the slot again. You can still add or remove any item by hand.
- **List what was selected in chat** (its own switch, starts turned off): chat lines with a link of each item that went in.
- **Keep the slot filled** (its own switch, starts turned off): after Select all, each deconstruct is followed by the next batch, so a full bag is only a few presses of the Deconstruct key. It stops when the list is empty, when you click Select none or when you leave the station.

## What Select all leaves alone

**Always**

- Items you locked in the game.
- Items FCO ItemSaver or Item Saver protect from deconstruction.

**Until you allow it in the settings**

- **Set items:** gear that belongs to an item set.
- **Set pieces you have not collected yet:** kept out even when set items are allowed, so you can bind them first.
- **Gear with a trait you can still research** on this character.
- **Crafted gear:** gear made by a player. Glyphs are not affected.
- **Gear in an Armory build.**
- **Best quality to pick up:** items better than this are left out. It starts at Superior (blue). Armor and weapons, jewelry and glyphs each have their own; jewelry and glyphs follow armor and weapons until you set them.

**If you turn them on (each starts turned off)**

- Gear you can still trade with your group.
- Bound gear.
- Retraited gear.
- Reconstructed gear.
- Gear with a trait you tick in **Traits to keep** (pick as many as you like: Ornate, Nirnhoned, Intricate or any other; nothing is ticked to begin with).

**Auto deconstruct (its own switch, starts turned off)**

- When you open a deconstruct screen that is ticked, everything Select all would pick from your bag is deconstructed for you, a batch at a time, and a chat line says what went.
- A pop-up asks first, listing each item by name with its type, trait and set. Hover one for its tooltip, untick any you want to keep (you can turn the pop-up off). It has its own best quality, Fine (green) to begin with, and never goes above Select all's.
- Crafted gear is always left out (its own check), so items made for a writ survive. **Also deconstruct from my bank** (off) adds your bank.
- It waits unless Meticulous Disassembly is maxed, the craft's extraction passive is maxed, and your bag has room. Each check can be turned off. A writ for that craft always goes first: while it still has items to make, it waits at the station until they are made. When a check stops it, a red "didn't run" chat line says which. Every visit ends with a line saying whether it ran.

## Refine all

*Two switches. Both start turned off.*  

- A **Refine all** button on the Refine tab of blacksmithing, clothing, woodworking and jewelry stations. One click puts every raw material you have 10 or more of into the slot, so one press of Refine does them all.
- It only selects: nothing is refined until you press Refine yourself. Items you locked are left out. **Select none**, right under it, empties the slot again.
- **Auto refine** (its own switch, starts turned off): when you open one of those stations yourself, the raw materials of that craft are refined for you, a batch at a time, and a chat line says what was refined.
- Auto refine waits unless Meticulous Disassembly is maxed, the craft's extraction passive is maxed, and your bag has room. Each check can be turned off. A writ for that craft always goes first: while it still has items to make, it waits at the station until they are made. When a check stops it, a red "didn't run" chat line says which. Every visit ends with a line saying whether it ran.
- **Leave out jewelry grains** (starts turned off): Terne, Iridium, Zircon and Chromium grains stay for you to refine by hand.
- If you have an addon that does this, turn it off so they don't conflict.

## Fishing

*Six switches. All start turned off.*  

- **Bite alert:**  A sound and a flash across the screen the moment a fish bites, so you can look away while you wait. You still reel in yourself. Pick the sound, or none, and try it with a button in the settings.
- **Choose the right bait:**  Looking at a fishing hole chooses the bait that fits its water. If you carry both baits for that water, the one you have the most of is used.
- **Bag nearly full warning:**  When a fish bites and your bag has 5 free slots or fewer, a chat line and a short sound say so.
- **Rare fish callout:**  When a rare fish (the kind the fishing achievements count) lands in your bag, its name flashes across the screen and a chat line links it.
- **Fillet all button:**  A button on the inventory screen, under your weapons, that fillets every fish in your bag. Press it again to stop. Also `/fqol fillet` and a key you can bind.
- **Auto fillet:**  Each fish is filleted as it lands in your bag, no button needed, once you stop fishing and are out of combat. Both stop at the free bag slots set in Containers.

- **Foul water:** Crawlers or Fish Roe. **Rivers:** Insect Parts or Shad. **Lakes:** Guts or Minnow. **Salt water:** Worms or Chub.
- With neither bait in the bag, Simple Bait is used if you have any. A chat line says what was chosen.
- The bait is chosen once each time you look at a hole. A bait you pick by hand afterwards stays until you look away.
- The water is read from the English name of the fishing hole, so choosing bait needs the game in English.

## Queue alert

*One switch. Starts turned off.*  
When the dungeon finder, a battleground queue or another group finder queue asks if you are ready, a sound and **Your queue is ready!** across the screen tell you, so you don't miss it while you look away. You still accept it yourself, unless Accept the ready check is on. It has its own sound choice and a button to try it.  

**Accept the ready check** (its own switch): when the queue pops, it is accepted for you after a short wait, 3 seconds unless you change it (0 to 10). Decline it in that time to stay out. It waits while you are in combat, and a chat line says when it accepted. Works with or without the alert. Starts turned off. If any other addons have an auto accept turned on, turn it off there so only one of them accepts.  

## Armor lock

- **Lock what I'm wearing** puts the game's own lock on every piece of gear the character has on, both weapon bars included. A locked item can't be deconstructed, sold, traded or destroyed, and Select all never picks it up.
- **Unlock what I'm wearing** takes the locks off again.
- Both are buttons in the settings, `/fqol lock` and `/fqol unlock`, and keys you can bind.
- Turn on **Buttons on the inventory screen** and both also sit under your weapons on the left of the inventory screen. Starts turned off.
- It locks what is worn at that moment. After you change gear, click it again.

## Dungeon finder list

*Two switches. Both start turned off.*  

- **Dungeons in A to Z order:** the normal and veteran dungeon lists of the Dungeon Finder in A to Z order, by the game's own names, so it works in every language. Random dungeon stays at the top.
- **DLC dungeons in gold:** dungeons that come with a DLC or chapter stand out in gold.
- **Mark today's pledges:** "(daily)" after today's three Undaunted pledges, so you see them before you pick them up. `/fqol pledges` says today's and tomorrow's in chat. The order comes from the [Undaunted Pledges page on UESP](https://en.uesp.net/wiki/Online:Undaunted_Pledges) (CC BY-SA 2.5). English dungeon names.

## Stickerbook queue

*One switch. Starts turned off.*  

- A drop-down beside the filter of the Dungeon Finder's dungeon list (Specific Dungeon). Pick one or more lists and the dungeons they cover get ticked. You press Join yourself.
- The lists: missing set pieces (normal), missing monster helms (veteran), dungeon quests not done (normal or veteran), and today's pledges (normal or veteran).
- It reads the game's own Set Collection, your finished quests, so new dungeons count without an update. Today's pledges come from the pledge calendar (Mark today's pledges). `/fqol stickerdebug` shows what it finds for each dungeon.

## Cloudrest bar swap

*One switch. Starts turned off.*  

- In Cloudrest, Voltaic Overload hurts you each time you swap bars while it lasts. When it lands, swap once to your less important bar. After that one swap, the bar swap is locked until Voltaic Overload ends, so a second swap by habit can't happen.
- It only listens inside Cloudrest. Everywhere else it does nothing.

## Combat log

*One switch per place. All start turned off.*  
The game's own combat log (`/encounterlog`) writes every hit, heal and buff of a fight to Documents\Elder Scrolls Online\live\Logs\Encounter.log, for combat log websites. Pick the places: group dungeons, trials, arenas, the Endless Archive, houses, battlegrounds, Cyrodiil, Imperial City. The log turns on when you arrive and off again when you leave.  

- Only a log this addon started is turned off. A log you started yourself is left alone.
- **Normal or veteran:** group dungeons, trials and arenas each have their own choice: both, veteran only, or normal only.
- **When you arrive:** Automatically, or Ask each time (a small pop-up asks "Start the combat log here?").
- **LOG marker:** a small movable marker on screen while the log records.
- `/fqol log` and a key turn it on or off by hand. The game's own "Appear anonymous" setting is there too.
- The file grows fast, hundreds of MB over an evening of trials. Delete old logs now and then.

## @names

*Three switches. All start turned off.*  
Shows @names instead of character names in the **group window**, the **leaderboards** and the **Emperor list**. Hover a name to see the character name.  

## Chest and heavy sack callouts

*Two switches. Both start turned off.*  
Addons can't send chat by themselves, so these only fill the group chat box: press Enter to send it, or Escape to drop it. Only while you are in a group, never while you are already typing, and never in the middle of a fight.  

- **Chests:** when you finish picking a chest's lock in a group dungeon or trial, the box opens with "Chest found (Advanced)". It waits for the lockpicking screen to close. Its own switch adds chests in delves and out in the world.
- **Heavy sacks:** when you loot a Heavy Sack, the box opens with "Heavy sack here", once for each sack. Needs the game in English.
- Change both texts in the settings. In the chest text, %s is the lock: Simple, Intermediate, Advanced or Master.

## Who pulled

*Starts turned off.*  
In group dungeons, trials and arenas, when you go into combat, one line in your own chat window names who pulled, with their role and the boss if there is one. It goes by the first damage report a group member shares through LibGroupCombatStats (optional library; most trial players run an addon that uses it, and turning this on shares your own damage numbers through it too). When no report comes in time, it says it couldn't tell. Nobody else sees it. Switches: skip it when a tank pulled, only boss fights, hide "couldn't tell". It can also flash on screen, or go in the group chat box once the fight is over, for you to send. Reports come about every two seconds, so it is close, not a referee.  

## Gear sets at the bank

*Starts turned off.*  

- Gear sets, carry kits and groups you take out of the bank and put back in one click. A small window opens next to your bank or a storage chest (its own switch): pick a row, then **Wear**, **Take out** (into your bag, nothing worn) or **Store** (back into the open bank or chest; pieces you wear are named first and come off only if you say so). The same window can open next to your inventory (its own switch).
- **Carry kit**: any pieces, any number, in any slots, for your bag. Made for a training kit: take it out, swap pieces in on the fly when a skill line maxes, and store it again without going through the bank piece by piece.
- **Gear set**: one piece per slot, worn together. **Group**: several gear sets worn together, or **Carry only** to take them out and store them together.
- **New** in the side window makes a carry kit, a gear set from what you wear, or a group. Right-click a row to **Edit** (name, type, tags, key, pieces) or **Delete** it.
- **Right-click a piece** in your bag, bank, chest or character window (its own switch, needs [LibCustomMenu](https://www.esoui.com/downloads/info1146-LibCustomMenu.html)): **Add to** the set you used last, **Add to a gear set...** (pick one, or name a new one and tick Carry kit), or **Remove from** a set it is in.
- **Gear keys 1 to 5** in Controls > Fury's Addons: give each a set, kit or group in its editor. A set or group is worn; a kit at the bank is taken out, or stored when it is already in your bag.
- With [Fury's Armory Toolset](https://www.esoui.com/downloads/info5236-FurysArmory.html) installed, both addons show the same list and the same window, which then also lists your variations.

## Group finder window

*Starts turned off.*  
A small window on your screen that lists group finder groups as they post, so you can join without opening the group finder. Double-click a group to apply, right-click it for more.

- The top row: the category (click for the list), Normal or Veteran (click to flip), your role (click to change it), and how many groups were found. The tank, healer and damage icons head the count columns; a full role is greyed.
- Green is your own group, yellow is a group you applied to. Right-click a group to whisper the leader, watch that place (a sound and a note when a new group posts), hide it, or blacklist the leader.
- **Listing tools**: A small strip left of the group finder's Create panel: your last listing and saved listings, Fill in, Repost, and title and description colors. Fills the game's form with the picked listing. Change what you like, then post it.
- In the game's Controls: show or hide the window, next category, Normal or Veteran, and repost your last listing. /fgroupfinder shows or hides the window too.

## Run Scorecard

*Starts turned off.*  
At the end of a dungeon, trial, arena or other instance, a scorecard for the run: completion time, fight time, kills, deaths for each person and where they died, damage and healing for each person with their share of the group, a section for every boss fight, and your own numbers (biggest hit, crits, damage taken and blocked).  

- **Boss fights:** each boss gets its own section. A fight only ends in a wipe when the whole group is dead at once; a few deaths, combat dropping for a moment, or a boss vanishing for a phase stay one attempt. Each wipe is its own attempt.
- **Groupmates' numbers:** their damage and healing show only when they run an addon that shares them through LibGroupCombatStats (optional library; most trial players have one). Your own numbers always show.
- **Show it:** pop up when the run ends, or only when you open it. `/fqol lastrun` or its key opens the window on your last run any time. The **Run** drop-down picks an older one; **Runs to keep** sets how many are kept.
- **Copy** shows the whole scorecard as text with tabs, already selected: press Ctrl+C and paste it where you like.
- The window can be resized from any edge or corner, and it remembers its size and place.
- Nothing runs outside instances.

## Skill bars

*Starts turned off.*  

- Our own action bar in two rows: your front bar on top, your back bar under it, and a green arrow at the bar you are on.
- Your quickslot on the left, and both ultimates on the right, front on top and back under it.
- Every slot shows how long its effect has left. Your ultimate points can show once, to the right of the two ultimates, and each ultimate its cost: green when you have enough for it, yellow at 90%, red below. A ready ultimate gets a thicker frame.
- With their own switches, skills show the icon of the skill style you equipped, and a toggle that is on (like a banner or an aura) gets a thick gold frame with a glow and the game's animated gold swirl. A ready ultimate can also play the game's own green ready-ultimate animation. Timer look picks how the time left shows: Current, Bright, Big or Small corner.
- In werewolf form (or with Volendrung, Lucent Citadel's wisp form or any other bar the game swaps in) that bar shows in the top row while it is up.
- The bar you are not on is dimmed, ultimate included. Key labels, the quickslot and points with cost each have their own switch. Size it in the settings, move it with **Move my windows**, and hide the game's own action bar if you like.
- With the mouse cursor out, drag a skill off a slot or onto another, or right-click it to remove it. This works on both bars. **Lock skills on the bars** in the settings turns it off.
- Your keys still fire the game's own buttons, so a back-bar skill or the back-bar ultimate needs a bar swap first.

## Group frames

*Starts turned off.*  
Our own group frames: one row per member, tanks first, then healers, then damage. Each row has the role icon in the role's color (so it never depends on color alone), the @name, CP (or level), max health (like 46.8k) and the percent, and the bar fills in the role's color. Up to 4 members stand in one column; in a trial (5 to 12) two columns of 6. With their own switches, a member out of support range fades, a death plays a sound, and the frames stay on screen when you are not in a group (your own row). A dead member's bar turns black, with a skull and "Dead". The group leader's row has a star, and a member who has a horn buff right now (War Horn, Sturdy Horn or Aggressive Horn) shows the horn icon, so you also see who was out of range. Hover a row for their character name, class, role, exact health and zone. Right-click a row for the game's own group member menu (whisper, travel to player, add friend, kick, promote to leader and the rest, the same as the Group window). "Hide the game's group frames" leaves only ours on screen while you are in a group. Movable.  

## Group frames: Group companions

*Starts turned off.*  
Every companion in your group, yours too, each with its owner's @name beside its name, its level and its health. Solo, your own companion. A downed companion's bar turns black, with a skull and "Down". "Hide the game's companion frame" leaves only ours on screen. Movable.  

## Resource bars

*Starts turned off.*  
Your own frame: class icon, name and champion points in gold on top, then health, magicka and stamina (always in that order), each with current and max on the left and the percent on the right. Under them a thin bar shows how close your next champion point is (below level 50, your next level); hover it for the numbers. "Hide the game's resource bars" leaves only ours on screen. Movable.  

## Side panel

*Starts turned off.*  
A small upright bar of seven buttons on the game screen, A to Z (more in a house you can edit, and one more while the addon checker is on). Assistant: click it for a menu of the kinds you own (banker, merchant, ragpicker for deconstruction, armorer, smuggler) and pick one to summon it; which banker, merchant and so on is picked in the settings, else the first one you own. Companion: click it for a menu of the companions you own. Each shows the one you have out, and picking that one again sends it away. Difficulty: shows normal or veteran; click to switch, when the game lets you (solo or as group leader, not inside a dungeon). Emotes: click it for your favorite emotes, A to Z, and All emotes, which opens the game's Emotes window; right-click an emote there and pick Add to side panel favorites, and right-click a favorite in the menu to take it off. Fury's QoL Addon Toolset: only while that addon is on, opens or closes its window. House lights: only in a house where you can change the lights, a light switch that turns them all on or all off (see House lights). QoL Features: click it for a menu of this addon's windows, A to Z: Auto invite, Crafting order, Group finder, Leads, Run scorecard and Survey maps (each while its feature is on), Move my windows and the main window; it also turns the combat log on or off and says which it is now. Hover over it for today's and tomorrow's pledges. Role: shows your group finder role; click it to pick another. Tools: click it for a menu of the tools you own from Collections > Tools (like the Antiquarian's Eye), A to Z; pick one to use it. The buttons need the mouse cursor. Every button has a hover tip. Movable.  

## Stack tracker: Crux number on skills (Arcanist)

*Starts turned off.*  
For Arcanists: the number of crux you have (1 to 3), bottom right on every slotted skill that uses crux, such as Fatecarver and Remedy Cascade, on the game's action bar and on Skill bars. Green at 3.  

## Stack tracker

*Starts turned off.*  

- A small row for each class stack you turn on: Arcanist crux, Sorcerer Bound Armaments, Dragonknight Molten Whip (Seething Fury), Nightblade Grim Focus and its morphs, Necromancer Flame Skull and its morphs, and Warden Fetcher Infection.
- Each row has a box per stack that lights up with the skill's icon, filling in from the bottom as the stack comes in, framed gold when they are all full. A row shows while its skill is slotted on either bar, or while you have stacks.
- Its own switches add the time left as a number, a timer bar, a warning when the stacks are about to run out (red, pulsing, and a sound if you like), a pulse or a sound when they are full, and only in combat. Size it in the settings and move it with **Move my windows**.

## Armory style

*Starts turned off.*  

- Armory style lives here, in Quality of Life. [Fury's Armory Toolset](https://www.esoui.com/downloads/info5236-FurysArmory.html) had its own copy for a few days in December 2026 and no longer does: if you used it there, your settings and saved looks come back by themselves the first time both addons are on. While Fury's Armory Toolset saves a look with each of its variations, "Save my look" and its switches here are greyed out; the armory screen extras keep working.
- The game's Armory saves your gear, skills and champion points, but not your look. With this on, saving a build also saves what you have out: costume, hat, hair, skin, polymorph, markings, adornments, personality, mount and pet. Your title, group finder role and the skill styles on your slotted skills have their own switches.
- Loading the build puts them back one at a time, waiting until the game confirms each one, and never in combat. A pet or mount you can't use where you are (a house, Cyrodiil) goes back when you next arrive where you can. A build saved where the game hides your pet still keeps that pet.
- The title is saved by its name, so unlocking a new title can't change it. A chat line says what was saved or put back, and `/fqol styles` lists what each build keeps.
- With its own switch, small icons at the right of the open build's header on the armory screen show what that build keeps (hover one for its name and the saved title).
- With its own switch, a lock next to the open build's arrow keeps that build from being saved over by accident (Save is greyed out); loading still works.
- With its own switch, "Sort:" at the top right of the armory screen lists your builds in the game's order, by name, first saved, last saved, last loaded or group role. Only the list order changes; the game keeps no dates for builds, so the times count from the first save or load with it on.
- With its own switch, "Suggest a name" in the armory's build settings window fills in a short name from the build's role (Tank, Heal, DPS), the classes its skills come from (Arc, DK, NB, Sorc, Plar, Den, Necro) and up to three gear sets by their common nicknames, for example "Tank Arc/DK/NB Null/Spat/Slime", cut down to fit the game's name limit.
- Its own switch shows "Current build:" with the build's icon and name at the top of the armory screen (keyboard mode): the build whose skills on both bars and gear match what you have on now, or UNK when none does.

## Stickerbook bind

*Starts turned off.*  

- Gear that binds when equipped only goes into your Set Collection once it is bound. One click (settings button, key or `/fqol bind`) binds every such piece in your bag you haven't collected yet, after a pop-up that says how many.
- Locked and stolen items are left alone, and so are items looted in a group that can still be traded, unless you turn on "Also bind group loot you could still trade" (starts turned off). Only the lowest quality of each piece is bound, and nothing better than Epic unless you change it.
- Bound items can't be traded or sold to other players any more. "Bind when looted" does it as new pieces land in your bag, without asking, and looks through the bag once more after Open all. "Bind when a vendor opens" looks through the bag each time you open a merchant, so pieces already in your bag get bound too. Both start turned off.

## Food

*Starts turned off.*  

- **Auto eat:** when your food or drink buff has 5 minutes or less left (you pick 1 to 30), or has run out, the food that gives that buff is eaten again from your bag. Eat a different food and it follows the new one. With no food buff, or none of that food left, it eats the default food you picked for your role. Without a default food, a chat line reminds you to eat, 3 times at most after each load screen. Going in or out of a dungeon or trial, it forgets what you ate before, so each run starts fresh. `/fqol fooddebug` lists your food buff, the one Auto eat keeps up, and what each food in your bag gives.
- Addons can only use items outside combat, so it never eats in a fight or while dead: it eats as soon as the fight is over. A chat line says what it ate, or that the food ran out. Experience drinks such as Psijic Ambrosia are never counted as food: Auto eat leaves them alone.
- **Default food for each role:** pick one for tank, healer and damage from a list of the food and drinks in your bag. Your role in Group Finder decides which one it eats.
- "Where to eat": a check box for each kind of place (group dungeons, trials, arenas, the Endless Archive, battlegrounds, everywhere else). "When a fight starts without food" works in every place: your role's default food is your quickslot for 5 seconds and a pop-up names the key that eats it. Then, or once you have eaten, your own quickslot is back. If you don't press it, it eats as soon as that fight is over. For this the default food of your role goes on a free slot of your quickslot wheel by itself, outside combat; nothing of yours on the wheel is changed, and the settings tell you when the wheel is full.
- **No food warning** (its own switch): when you arrive in one of those places without a food or drink buff, **No food buff!** flashes for a second with a sound, and a chat line says so. It comes back every 3 minutes (you pick 1 to 15, or 0 for only once), 3 times at most after each load screen, until you eat, but never in a fight.
- It knows nearly every food and drink from the first bite, through [LibFoodDrinkBuff](https://www.esoui.com/downloads/info1902-LibFoodDrinkBuff.html).
- If another addon of yours eats food for you, turn that off so they don't conflict.

## Auto repair

*Starts turned off.*  

- When a piece of gear you have on drops to 25% durability (you pick 1 to 99), it is repaired with a repair kit from your bag: of the ordinary kits, the cheapest one that brings it back to 100%. A chat line says what was repaired and how many kits are left.
- A Crown Repair Kit (from the Crown Store) repairs everything you have on at once. "Crown Repair Kits first" uses them before the ordinary kits; otherwise they are used only when the ordinary kits are gone. Group repair kits are never used.
- It waits while you are in combat or dead. "Where to repair": instances only or everywhere.
- **Gear in your bag too** (its own switch): damaged gear in your backpack, such as gear you took off, is repaired with ordinary kits as well. A Crown Repair Kit only repairs what you have on.
- **Repair at merchants** (its own switch, works on its own): when you talk to a merchant who repairs, everything you have on and in your bag is repaired for gold, and a chat line says what it cost.
- **Out of kits warning** (its own switch): when gear needs a repair and you have no kits, or you arrive in an instance with none, **Out of repair kits!** flashes for a second with a sound, and a chat line says so.
- If another addon of yours repairs with kits, turn that off so they don't conflict.

## Auto charge weapons

*Starts turned off.*  

- When an enchanted weapon you have on, front bar or back bar, drops to 20% charge (you pick 1 to 99), it is charged with a filled soul gem from your bag: of the ordinary filled soul gems, the smallest one that fills it. A chat line says what was charged and how many soul gems are left.
- **Crown soul gems first** (its own switch): Crown soul gems (from the Crown Store, crown crates and rewards) go before the ordinary ones. Off, they are used only when the ordinary ones are gone.
- It waits while you are in combat or dead, and charges as soon as the fight is over. "Where to charge": instances only (to begin with) or everywhere.
- `/fqol chargedebug` lists your weapons' charge and your soul gems, and says why it did or didn't charge.
- `/fqol writcheck` lists each step of your crafting writs and which one auto refine and auto deconstruct wait for.
- **Out of soul gems warning** (its own switch): when a weapon needs a charge and you have no filled soul gems, or you arrive in an instance with enchanted weapons and none, **Out of soul gems!** flashes for a second with a sound, and a chat line says so.
- If another addon of yours charges weapons, turn that off so they don't conflict.

## Reminders: Research reminder

*Starts turned off.*  

- A few seconds after you log in, it tells you when this character has an empty research slot and still has traits to learn in that craft (blacksmithing, clothing, woodworking, jewelry). A craft with every trait learned is never named. When a research finishes while you play, it says which one and what is empty now.
- Each shows as a small pop-up with an OK button ("Show it on screen as a pop-up", on to begin with), or as a chat line when unticked. Never during a fight: it waits until the fight is over. At login both share one pop-up. Try it shows it now.
- Fury's Character Toolset has its own research and riding alerts for all your characters. If both are on, you get two reminders.

## Reminders: Riding reminder

*Starts turned off.*  

- A few seconds after you log in, and again the moment the wait runs out while you play, it tells you when this character can take a riding lesson. Once speed, stamina and carry are all maxed, it stays quiet for good.
- Pop-up or chat line, the same as the research reminder.

## Dismiss pets and companions

*Starts turned off.*  

- In trials (and, if you tick them, group dungeons, arenas and the Endless Archive), your vanity pet and your companion are put away when you arrive. One you summon after that stays out. Pet and companion each have their own switch.
- In a full group the game only hides your companion, and it pops back out when someone drops (for example goes link dead), then taunts or hits the wrong thing. This really dismisses it, hidden or not, so it can't pop back out. If you arrive during a fight, it waits until the fight is over. It can only put away your own companion, not other players'.
- When you leave for anywhere else, the pet and companion you had out when you arrived come back out (as soon as you are somewhere they are allowed, and not in combat). One you dismissed yourself stays away. Pets wait until a fight is over. A chat line says what was put away or brought back.

## Delete mail without asking

*Starts turned off.*  

- Deleting a mail with nothing attached happens at once, with no "Delete this mail?" box. Mail that still holds items or gold keeps the game's own warning.
- If any other addons have this turned on, turn it off there so only one of them does it.

## Leave and large group pop-ups

*Starts turned off.*  

- **Leave group:** Leave group, from the group window or a menu, leaves at once without the "Leave group?" box.
- Leaving inside a dungeon, trial or battleground throws you out of it, so there it still asks while "Still ask inside dungeons, trials and battlegrounds" is on (it is to begin with).
- A Leave group key under Controls > Fury's Addons > Fury's Quality of Life, unbound until you set it.
- **Large group:** inviting a fifth player sends the invite at once, without the "Large Group Conversion" box.
- Its own switch hides the chat lines "Your group is now a large group." and "...a small group."
- If any other addons have this turned on, turn it off there so only one of them does it.

## Travel to group leader

*Starts turned off.*  

- When you join a group whose leader is somewhere else, the "Travel to group leader?" prompt is hidden. Group finder groups use the game's own jump and are not touched. You can still travel from the group window.
- If any other addons have this turned on, turn it off there so only one of them does it.

## Friend online lines

*Starts turned off.*  

- Hides the chat lines that say a friend has logged on or off. Your friends list still shows who is online.
- If any other addons have this turned on, turn it off there so only one of them does it.

## Wayshrine travel without asking

*Starts turned off.*  

- At a wayshrine, picking a place on the map takes you there at once, without the "Travel to ...?" box.
- Travel from the map away from a wayshrine costs gold, so it still asks unless you turn on "Also from the map anywhere". With a travel cooldown, or not enough gold, the game's own box shows as always.
- If any other addons have this turned on, turn it off there so only one of them does it.

## Type CONFIRM for me

*Starts turned off.*  

- When you improve, retrait or enchant a locked item, the game makes you type CONFIRM. This types it in for you. You still press Accept yourself. Keyboard interface only.
- **Type DESTROY for me:** Fills in the word when the game asks you to type it before a valuable item is destroyed. You still press the button. Destroyed items are gone for good.
- If any other addons have this turned on, turn it off there so only one of them does it.

## Sneak auto loot

*Starts turned off.*  

- While you are hidden (crouched with the eye closed, or invisible), the game's own "Auto Loot Stolen" setting is turned on, so stolen items are looted the way the game auto loots. The moment you are seen or stand up, it is turned off again. It is also turned off at logout and when you turn this off, so it can never stay stuck on. The game's "Auto Loot" must be on for it to work. Taking stolen items can earn a bounty if someone sees you.
- If any other addons have this turned on, turn it off there so only one of them does it.

## Chat times and copy

*Starts turned off.*  

- Puts the time in front of every line of your chat and keeps the lines for 14 days, each account by itself. The last 24 hours are back in your chat after a login or a reload. Right-click the time or the words of a line to copy the message, the whole line or everything in the tab you are looking at.
- Your chat gets times, a history and a right-click menu for copying. Turned on in the middle of play, the history comes back from the next login or reload on.
- **Bring over from your chat addon:** Shows only while a chat addon is on whose settings this addon can read. Copies its settings and saved chat. Press it before you turn that addon off. Nothing in it changes.
- **Copy chat:** Opens all your saved chat as text. Pick the account, channels, zone languages and guilds, search it, then select and press Ctrl+C. Right-click the time or words of a line > Copy this chat tab opens it with that tab's channels.
- **The chat never hides by itself:** The game tucks the chat away in the Esc menu, in Settings and on other big screens. On: it stays open there, and so do your chat windows. It can cover part of a big screen.
- **Same chat on all characters:** The game keeps the chat's spot, size, tabs, channels and colors for each character. On: they are the same on all characters of this account. The character you are on now sets them. What you change later on any character, the others get at their next login.
- **Travel in the menu of a name:** Right-click a name in the chat: "Travel to Player" is there when the player is online and in your group, on your friends list or in one of your guilds.
- **Show when new lines come below:** While you are scrolled up, a small sign at the bottom of the main chat tells you that new lines came. Click it to go down to them.
- **Web addresses can be clicked:** A web address in chat lights up in light blue. Click it and the game asks before it opens your browser. Right-click still copies the line.
- **Hide repeated zone messages:** The same message of the same player shows only once every 3 minutes in zone chat. The repeats aren't saved either.
- **Each tab remembers its channel:** Click a tab and you talk in the channel you used there last, each account by itself. Pick the channel once in each tab.
- **Words that light up:** Your name, for example. Put a comma between words. They light up in what other players write, big or small letters alike, and only as whole words.
- **A mark in front of your words:** A yellow circle with an exclamation mark stands in front of each of your words that lights up, so you can pick it out quickly.
- **Color of your words:** Opens the game's color picker. New lines get the new color.
- **Sound for your words:** Plays when one of your words lights up.
- **Sound for a tell:** Plays when somebody sends you a tell.
- **Player names:** What to call players in say, yell, zone, group and tells. Guild chat shows account names, except for guilds that had another choice in the settings you brought over. New lines only.
- **Brackets around names:** [@Name] or @Name. New lines only.
- **Guild numbers:** Puts a guild's number in front of its name, such as [1-My guild]. New lines only.
- **Short lines:** Leaves out the words around a name in say, yell, zone, group and tells, such as "says" and [Zone]. New lines only.
- **Coming from another chat addon:** When you bring your settings over, the game's own channel colors are changed to that addon's, once for each character; after that you change them in the game's settings or here.
- **Background darkness:** Makes the background of the main chat darker, in percent. 0 = as it is without this, 100 = solid black. Above 0 it stays this dark all the time, also while you don't use the chat. 0 to begin with.
- **Old lines fade away:** Lines go after a while, as in the game's chat, and come back when the mouse is on the chat. Off: every line stays. Chat windows that fade when idle follow this too.
- **Seconds a line stays:** How long a line stays before it starts to fade. The game's own is 25.
- **Seconds a line takes to fade:** How long it takes until the line is gone. 0: at once. The game's own is 2.
- **The background fades:** The chat's background goes back to its resting darkness after the mouse has left it, as in the game. Off: it stays dark. With Background darkness above 0 only the tabs and buttons fade.
- **Seconds the background stays dark:** How long the chat's background stays dark after the mouse has left it. The game's own is 3.
- **The game's own chat settings:** These are the game's own settings, the same ones as in Settings > Social. A change here shows there too.
- **Channel to color:** Pick a channel, then press the button to give it another color. The list shows each channel in its color. Lines already in your chat keep the old one until the next login or reload.
- While this feature is on, you can drag the chat as big as your screen.

## Chat log

*Starts turned off.*  

- The game can write all your chat to a file, live\Logs\ChatLog.log. That file leaves out which account and guild a line belongs to, the names of linked items, and every system message. This keeps those for 14 days, together with the events you tick below.
- **Turn on the game's chat log:** Turns the game's own chat log on when you log in, if it is off. Type /chatlog to turn it on or off by hand.
- **Leave this account out:** Saves nothing while you play this account, only that some chat was left out, without the account's name. The game's own file still gets its chat while the game's chat log is on.
- **Achievements, collectibles, leads and motifs:** Each achievement, collectible, antiquity lead and motif page you get.
- **Deaths:** Each time you die, and what killed you.
- **Dungeon and trial runs:** When you go in and out of a dungeon, trial or arena, on normal or veteran, and a trial's score and time.
- **Group members:** Who joins and leaves your groups, and who was there before you.
- **Guild events:** Who joins and leaves your guilds, and rank changes, while you are online.
- **Levels, champion points and research:** Each new level and champion point, and each trait your crafters finish.
- **Loot and gold:** What you loot, and gold and other currencies you get or spend. Bank deposits and withdrawals are left out.
- **Mail:** Sender, subject, gold and attachments of each mail you open, and who you send mail to. Guild store sales come by mail, so they are here too. The text of a mail is not saved.
- **Places:** Each zone you go to.
- **Quests:** Each quest you start and finish, pledges too.
- **System messages:** The lines in your chat from the game itself and from your addons.
- The game writes all this to your disk when you log out, quit or reload the UI. The newest 25,000 lines are kept, all accounts together.

## Chat windows

*Starts turned off.*  

- Extra windows, each showing one of your chat tabs, that you can move and resize. Keep, for example, Guild and Tells on screen next to your main chat.
- **Drag a tab off:** Drag a tab off your main chat and it becomes a window: it leaves the main chat and keeps its channels. The first tab stays: drag it to move the whole chat. To put it back, drag the window's tab onto the main chat until that lights up, or right-click it > Put back in the main chat. A window you pick below is a copy instead: its tab stays in the main chat too.
- Pick the tab for each window. The window shows the channels you picked for that tab in the game's own chat options.
- **First make the tabs:** a window can only copy a chat tab you already have. Right-click a tab of your chat > Create New Tab, name it, then right-click it > Options and tick the channels it shows.
- Each window is a copy: the tab stays in your main chat too and nothing in the main chat changes, so chat addons keep working, and their look (colors, timestamps) comes along.
- Item, achievement and name links work. You type in the main chat as usual.
- The windows look torn off your main chat: the same tab, background color, opacity and font size. Right-click a window's tab for the game's own tab menu (Options picks its channels).
- Drag the tab to move a window and an edge to resize it, or lock them. Each window has the main chat's scroll bar with a jump to bottom arrow. Like the main chat, they stay up behind other windows (inventory, map, settings). Like the game's chat, the background and lines fade when idle (a switch).
- **Match the main chat:** the background looks like your main chat window's, also when an addon changes that one, and follows it (off to begin with).
- **Background darkness:** a slider from the game's see-through look (0, how it starts) to solid black (100). The darkness stays when the window fades.
- **History:** lines from the last 3 hours (you pick, 0 to 48) come back after a reload or login, 1,000 lines at most per tab, kept for each account apart.
- If you have an addon that does this, turn it off so they don't conflict.

## Close books

*Starts turned off.*  

- Books, notes and letters you open in the world close at once. You still learn them: lore books and skill-line books count the moment they open.
- Open the same book again within 10 seconds and it stays open. Books read from the Lore Library or your bag are left alone.
- If any other addons have this turned on, turn it off there so only one of them does it.

## Close books: Close motif books

*Starts turned off.*  

- When you learn a crafting motif from your bag, its book page closes at once and you are back in your bag. You still learn the motif.
- Every other book you read from your bag still opens, so you can read lore books when you want to.
- If you have an addon that does this, turn it off so they don't conflict.

## Containers

*Starts turned off.*  

- A button on the inventory screen, under your weapons: Open all opens every container in your bag, one after another, and takes what is inside. The number on it says how many are in your bag.
- Press again to stop. It stops by itself in combat, or when your bag has 5 free slots or fewer (you pick the number). Locked items are skipped. An item that won't open is skipped after a few seconds, and the last chat line names it. Runeboxes for collectibles you already own are left alone and not counted. One chat line at the end says what was done.
- Also `/fqol openall` and a key you can bind. Fillet all and Auto fillet are in Fishing.
- **Open bonus containers as they land** (its own switch): Crow-Touched Clockwork Coffers, Mirri's Hidden Treasure Bags, Pelinal's Boon Boxes, Toxin Satchels, Wet Gunny Sacks, Zenithar's Bounty and Zenithar's Delightful Parcels open about a second after they land in your bag, out of combat, each with its own tick. Needs the game in English.
- If any other addons have this turned on, turn it off there so only one of them does it.

## Crafting order

Reads a crafting order posted by the Fury's Crafting bot on Discord and has its pieces made at the crafting stations. Copy the whole order in Discord, press New order, paste it with Ctrl+V, then press Add. A small panel names the next station until every piece is made. The window lists your pending orders, with the completed ones under them: click one and its buttons mail the finished pieces (they are attached for you, 6 a mail; you press Send), stop it, mark it done or remove it. Each piece shows as an item link with its trait, glyph and style, or says what is wrong with it, and the materials are listed below with how many you have. Pieces in the crafter's choice style use a basic style you have the most material for. **Ask before crafting at a station**: When you open a crafting station and an order has pieces to make there, a pop-up lists them and nothing is made until you press Start crafting. Off: crafting starts as soon as you open the station. Needs LibLazyCrafting.  
Open it with `/fcraftorder`, the button in its settings box, or a key you can bind.

## Destroy event writs

*Starts turned off.*  

- Turn on **Quality of Life settings > Destroy event writs**. A third button shows on the inventory screen, under Open all and Fillet all, with how many event writs are in your bag.
- One press destroys every event writ in your bag: the charity writs from Deep Winter, the Imperial event, New Life and the Witches Festival. There is no pop-up, so look before you press.
- Locked items are left alone, and so is your bank. One chat line at the end says how many went.
- Also **Destroy event writs now** in the settings and `/fqol destroywrits`.

## Gear check

*Starts turned off.*  

- When you arrive in a group dungeon, trial or arena, one small pop-up lists anything about your gear that looks wrong: an empty slot, a set short of its bonus (2 to 4 of 5, or 1 of 2 unless you tick One monster piece is fine; with a mythic on, one set one piece short is normal) or over (6 of 5), no mundus stone. When nothing is wrong, you see nothing.
- **Armor weight for my role** (its own switch): as Tank it warns when fewer than 4 of your 7 armor pieces are heavy; as Damage or Healer when 4 or more are heavy, and otherwise it wants most pieces medium when Stamina is your highest, light when Magicka is.
- Also when the queue pops, in chat with a short flash. It waits for the end of a fight. `/fqol gearcheck` checks wherever you are. The mundus check needs the game in English.

## Quest tracker in trials

*Starts turned off.*  

- Hides the quest tracker while you are in a trial, and with its own switch in group dungeons and arenas too. It comes back the moment you leave.

## Quickslot picker

*Starts turned off.*  

- Small boxes on the game screen, one for each slot of your quickslot wheel, with the item's icon and count. Click a box to make it your quickslot. It only picks it: you still use it with your own key.
- Two per line: up and down (2 wide) or side by side (2 tall). Size, empty slots hidden, only in group dungeons, trials and arenas. Movable.

## Companion rapport

*Starts turned off.*  

- One chat line each time your companion likes or dislikes something you did: "Mirri liked that: rapport up 45 (1,250, Friendly)."

## Tome challenges

*Starts turned off.*  

- When a Tamriel Tomes challenge (weekly or seasonal) is done, its Tome Points are claimed at once, so the "claim your reward" prompt doesn't stay on screen. Anything left to claim when you log in is claimed too. One chat line says what was claimed, for example "Claimed 2 Tome challenges: 300 Tome Points."

## Werewolf

*Four switches, all turned off at first. They only work while you are a werewolf.*  

- **Werewolf: Hold the key for Pounce:** Pounce and its morphs go off only after you hold the key for half a second. While the skill is Carnage, a normal press works. Keyboard and mouse only.
- **Werewolf: Hold the key to turn back:** the same for the ultimate that turns you back into a human. While it is Rampage, a normal press works.
- **Werewolf: Hide Insatiable Hunger in a fight:** the feeding prompt stays away while you hit enemies. It comes back 2 seconds after your last direct hit, or after as many seconds as you set (1 to 10).
- **Werewolf: Feeding Frenzy first:** when several synergies are on offer, this one comes first. Another synergy may have to wait for it.

## Skip the first dialog

*Each switch starts turned off.*  

- Talking to a banker, merchant, stable master and so on opens what they offer at once, without their greeting. One switch per service: Armory, Bank, Deconstruct, Fence, Launder, Merchant, Stables. Assistants count too.
- Hold Shift as you start talking to see the full dialog. Someone with a quest for you always shows the dialog.
- When a person offers more than one service you switched on, Bank comes first, then Merchant, Fence, Launder, Armory, Deconstruct and Stables.
- If you have an addon that does this, turn it off so they don't conflict.

## UI tweaks

*Starts turned off.*  

- **Taller lists:** the game's windows with a list use the whole height of the screen: bag, bank, store, crafting, skills, journal, character, collections, guild, mail and more. They start under the top menu, or near the top of the screen where there is no top menu, and end at the key bar. The game's window art is stretched to fit.
- **Slimmer rows:** item rows in those lists get lower, with a smaller icon and name. A slider sets the height (the game's own is 52).
- **Shorter top in the bag:** the row with ITEMS and the bag's tabs moves to just above the window, so the list starts higher.
- **Item icons keep their size:** an item's icon no longer grows while your mouse is on its row.
- **Quick menus:** menus open and close almost at once in place of the game's fade. A slider sets the time.
- **Lists fully open:** every heading in the quest journal's lists and in the skills window is open at once, for your companion's skills too.
- **Smaller key bar:** The key bar at the bottom of the screen is about half as high and its text is smaller. Taller lists uses the room this frees.
- **Compass turns red in combat:** The frame of the compass is red while you are in combat.
- **Dark backs:** Tooltips, pop-up boxes, the frame rate and latency meter and the list windows get a dark back.
- **Short numbers under the bag:** Bag and bank space as an icon with numbers, the fence's haggling bonus as a percent.
- **Loot window fits the loot:** The loot window is as high as its loot, and each row shows its sell value. It opens at once, and Move my windows has a box for it, so you can put it where you want.
- **No camera turn in menus:** The camera stays where it is when you open the bag, the skills or the journal.
- **Menus don't stop what you are doing:** Opening a menu no longer stops fishing, gathering or a siege weapon.
- **Taller Add-Ons list:** The Add-Ons list in the Esc menu uses the whole height of the screen and shows more addons.
- Each has its own switch, and turning it off puts the game's own sizes and timing back. If another addon changes the same windows, turn this off there or here so they don't conflict.

## Auto invite

Turn on its switch first (main window > Auto invite). Until then, `/fautoinvite` only says the feature is turned off.  

Invite by code, in a small window. Anyone who types your code in a chat you listen in (your guilds, and public chat if you tick it), or whispers it to you, gets a group invite while you lead the group or are solo. Fill to says how far it goes: Dynamic group keeps the group full, or IA, Group or Trial fill to 2, 4 or 12 and turn it off. Kick offline members opens the spot of anyone offline too long. It starts turned off at every login and turns off when you leave the group. If you also use Fury's Guild Toolset, its Auto invite tab is the same thing: one setting for both. `/fautoinvite` or a key opens it.  

## Leads

Turn on its switch first (main window > Leads). Until then, `/fqol leads` only says the feature is turned off.  

*Starts turned off.*  

- A window with every antiquity lead: zone, codex entries still missing, times dug, type, and when the leads you hold run out.
- Show what you can still find, the leads you hold, never dug, missing lore or all; one zone, the zone you are in, or all; tick the types you want to see (none ticked shows all), or a whole group at the top: Antique maps, Furniture, Lighting, Looks, Motifs, Mounts, Mythics, Pets, Treasure.
- **Hide treasure** hides every Treasure lead (furnishings and motif chapters stay), **Hide finished lore** hides leads whose codex is complete, and **Hide one-time leads already dug** hides what can't drop again.
- **Where to find the lead:** where each lead drops, from the [Antiquities by Zone pages on UESP](https://en.uesp.net/wiki/Online:Antiquities_by_Zone) (CC BY-SA 2.5; the list in LeadSources.lua is shared under the same license). English text.
- The window remembers your picks. Click a heading to sort; hover a row for its details. A lead that gives an item, such as a mythic, shows the game's own tooltip for it. `/fqol leads` or a key opens it.
- Everything comes from the game, so it works in any language.

## Loot history

*Starts turned off.*  

- **Fury's Loot History:** a small window that lists what you get, like a chat tab. Newest at the bottom, the mouse wheel scrolls back, and item names are links (hover for the tooltip).
- **What it shows:** items you get (bag, craft bag and quest items) and gold and other currencies, both on to begin with. **What group members loot** adds what the people in your group loot, with their @name (off to begin with).
- **When it shows:** always (behind menus, like the chat), or only out in the world.
- **Hide the game's own loot list:** turns off the game's loot list on the right of the screen. This is the game's own setting (Settings > Gameplay > Items > Loot History), so it stays off even with this addon off. Untick to bring it back.
- **Look:** lines to keep (200 to begin with), text size, the time on each line, background darkness, lock the window, and Reset window spot.
- **Match the main chat:** the background looks like your main chat window's, also when an addon changes that one, and follows it (off to begin with).
- If you have an addon that does this, turn it off so they don't conflict.

## Survey maps

*Starts turned off.*  

- A small list on screen of every zone you hold survey reports or treasure maps for: kinds of survey - survey reports / treasure maps, in your own line format.
- Your bag to begin with. The bank and your other characters are switches of their own, and each zone then says where they are (other characters show up after you play them once with that switch on).
- The zone you are in first, two sorts, filters for surveys and maps, shown with the world map too, move and lock, `/fqol surveys` and a key.
- At a survey spot: a node counter (of 6), how many reports for that spot are left, and an alert on your last one (on screen and/or a sound, on the first or the last node).
- Needs the game in English.

## Housefly

*A key, a button and a command. Nothing runs until you press one. Safe fall has its own switch, off until you turn it on.*  
Walk on air in a house. One press puts a furnishing under your feet and keeps it there as you move. Press again and it goes back where it came from. Works in your own houses and where you are a decorator.  

- **What you ride:** the Revolving Celestiodrome when you own it. It comes straight from your Collections, so nothing has to be in your bags. Without it: a High Elf Carpet (Rustic, Fresh Rain or Pine Scented), Rough Planks, Wide or a Rough Crate Lid (100 gold), the nearest one in the house, else one from your bags or bank. Where you are a decorator, one of them has to stand in the house already.
- **Flying:** jump to take off, the ride comes up under you. Hold the climb key and walk forward to go up. Hold the sink key to go down.
- **Stopping:** a ride that stood in the house goes back to its spot, one that was placed for the flight is picked up again. If you leave the house while flying, it is put back the next time you are in that house.
- The start waits for the game to say the ride is placed before it flies.
- The ride moves when the server answers. On a slow connection you can drop through it.
- **Safe fall:** in any house, a long fall (about 20 meters) moves you to the house's safe spot before you land. Works with or without flying.
- **Fly button on the side panel:** with the Side panel turned on, it shows in houses where you can move furnishings. Click it for a small menu: start or stop, climb and sink. Climb and sink are toggles: click on, click off.
- `/fqol fly` starts and stops too.

## House editor

*Starts turned off.*  
Moves placed furniture exactly: one item by numbers or small nudges, a group of items together, a group (or furnishings straight from your bags) laid out in a pattern (floor, wall, room, row, stairs, circle and more), your assistants and storage set up in front of you, backups that put the house back, and copies of a group or a whole house to place in another house. Works in your own houses and where you are a decorator.  

- How do I: the first tab lists the common jobs, each with the few steps it takes and a button that goes there.
- Keys in the game's housing editor (Controls > Keybindings > Housing Editor > Fury's Quality of Life): Pick what I look at, Snap, Undo, open/close the window, and nudge keys.
- Marks in the house: every picked item gets a ring on the floor and a number in the order picked. Preview on the Layout tab shows a dashed ring for every spot before anything moves.
- Item: pick the item you look at (or the last one placed), type where it stands (X, Y, Z in cm) and how it is turned (pitch, yaw, roll in degrees), or nudge and turn it in steps relative to your view. Stand it straight, copy and paste a spot, or Snap it against the nearest item.
- Group: add what you look at, all of one kind, all of one category, all within a distance of you, or all by name (such as mundus). Move, turn, level and face the whole group together; Line up, Space evenly, Flip, Bring to me, Center on what I look at.
- Layout: Floor, Wall, Room, Row, Stairs, Circle, Spiral, Stack, Scatter, Arc, Bridge, Cube, Pyramid, Cone, Dome, Sphere. Use the items you picked, or place a kind of furnishing straight from your bags, bank, storage chests or Furniture Vault. Which item goes where: in the order you picked them, A to Z by name (good for mundus stones), or at random.
- Helpers: One press sets up your assistants (banker, merchant, fence, armory and the rest), storage chests and coffers and the Furniture Vault in a horseshoe around you, facing you. They stay there. Stand where you want them and look toward the middle first.
- Backups: A backup is where every item in this house stands. One is saved by itself before each group move, layout, setup or restore (at most one every 5 minutes; the last 3 are kept). Save your own with a name to keep it for good. Restore shows what will happen first, moves items back (also ones picked up and placed again since), and can take picked-up items out of your bags; items it cannot find are skipped and listed.
- Other house: save the group, or everything in the house, as a copy with a name. In another house, pick the copy, look at the Preview and press Place it. It goes in front of you, around you the way it stood when you saved it, or on the very same spots when it is the same kind of house. The furnishings come out of your bags, bank, storage chests, Furniture Vault or Collections; a list shows what you have and what is missing. What was placed becomes the group, and Undo puts it all back. Placing works in houses you own.
- Small window: only the nudges, Snap and Undo, so the house stays in view.
- Opens beside the game's housing editor (a switch in the box), from `/fhouseeditor` or `/fqol houseeditor`, a key in Controls, and a side panel button in houses you own. Undo, Redo and Stop on every tab; Undo also takes back items you moved by hand. Every move is paced one item at a time.

## House lights

*Two buttons and two keys. Nothing runs until you press one.*  
One press turns on every light and other on/off furnishing in the house you are in: lamps, candles, braziers, lanterns and the like. The other turns them all off. Works in your own houses and where you are a decorator.  

- Lights with several stages (like the Null Arca) go to their first lit stage, and back to off. A Dueling Mat goes to Inactive when turned off, and when turned on to the range you pick in the settings (All, Close, Mid or Far; All Ranges until you change it). A mat at any other range counts as off on the light switch.
- Music boxes switch too. Furnishings with other kinds of states, like colored banners, weather (Kynareth's Icon of Storm Control) or time of day (Sacred Hourglass of Alkosh), go to their first state.
- They change one at a time, so a big house takes a few seconds. A chat line says how many changed, and why any could not. When 10 or fewer change, it names them.
- **Light switch on the side panel:** with the Side panel turned on, a light switch button shows on it in houses where you can change the lights. Lever up and bright when every light is on, down and dim when some are off. Click it to turn them all on, or all off when they already are. Hover over it for how many are on.
- `/fqol lights` and `/fqol lightsoff` do the same. `/fqol lightsdebug` lists each furnishing here that has states, with its state names (add part of a name to list only those, like `/fqol lightsdebug altar`).

## Hidden game settings

A few of the game's own settings that its menus don't show: the frame rate limit (takes full effect after logging out to character select), skipping the logos at start-up, detail texture maps and the game language (asks first, then reloads the UI). They are saved by the game for every character and stay as you set them even without this addon. Nothing changes until you change it.  

## Settings, commands and keys

**Main window:** `/fqol` or its key. It lists everything Quality of Life can do for you, also what has no settings, in seven groups on the left: Do it for me, Tell me, Don't ask me, Show me, Chat, Tidy the game's own screens, House and game. Each feature is one row; its small buttons turn it on or off, and a click on the row shows what it does, its slash commands and keys, how it works, and its settings. The search box finds a feature by any word in its text, commands, settings or tips. **Overview** lists every command and key in one place. **Settings page:** the gear at the top right of the window, or `/fqol settings`, opens the same settings in Settings > Addons > Fury's Quality of Life. A change in one shows in the other. At the top of that page, **Jump to** links take you straight to a group, and each group heading has a **Back to top** link.  
**Key:** Press Esc, click **Controls**, then click **Fury's Addons**. Under **Fury's Quality of Life** there are keys for the main window, Housefly (start or stop, climb, sink), Select all, Lock what I'm wearing, Unlock what I'm wearing, Combat log on/off, Bind set pieces, Link my gear in chat, Open all containers, Fillet all fish, Leave group, Turn on all house lights, Turn off all house lights, Open/close Run Scorecard, and the group finder keys (show or hide the window, next category, Normal or Veteran, repost your last listing). They start unbound.  

- `/fqol` open or close the main window
- `/fqol start` the Start here guide (also the Start here button in the main window's title bar)
- `/fqol settings` the settings in the game's Settings > Addons
- `/fqol move` Move my windows: place every window you turned on
- `/fqol select` Select all on the deconstruct screen you have open
- `/fqol lock` and `/fqol unlock` lock or unlock everything you are wearing
- `/fqol gearcheck` check your gear now, wherever you are
- `/flinkgear` put a link to one worn piece of every set (both weapon bars, monster set and mythic too) in the chat box, on the channel you are on; press Enter to send. About four links fit in one message; with more sets, the rest is in the chat box after each Enter: keep pressing Enter until all are posted. Also **Link my gear** on the side panel's QoL Features button, and a key in Controls
- `/fqol log` turn the combat log on or off
- `/fqol bind` bind your uncollected set pieces (asks first)
- `/fqol openall` and `/fqol fillet` open every container or fillet every fish in your bag
- `/fqol destroywrits` destroy every event writ in your bag (no pop-up)
- `/fqol lights` and `/fqol lightsoff` turn every light in the house you are in on or off
- `/fqol lastrun` open or close the Run Scorecard window on your last run
- `/fgroupfinder` show or hide the group finder window
- `/fqol styles` list the look saved with each armory build
- `/fqol surveys` show or hide the Survey maps list
- `/fqol leads` open or close the Leads window
- `/fautoinvite` open or close the Auto invite window (`/fautoinvite on`, `/fautoinvite off`)
- `/fcraftorder` open or close the Crafting order window
- `/fqol pledges` today's and tomorrow's Undaunted pledges
- `/fqol help` list the commands
- `/furyqol` does the same, in case another addon uses /fqol

**Troubleshooting commands** (each is also in its feature's section in the main window):
- `/fqol writcheck` each step of your crafting writs, and whether it makes auto refine and auto deconstruct wait
- `/fqol binddebug` why each set piece in your bag would or wouldn't be bound
- `/fqol chargedebug` your weapons' charge, your soul gems, and why it did or didn't charge
- `/fqol fooddebug` your food buff, the one Auto eat keeps up, and what each food in your bag gives
- `/fqol fishdebug` print every change in your bag and bait count in chat; type it again to stop
- `/fqol sackdebug` print each step of the heavy sack callout in chat; type it again to stop
- `/fqol rundebug` what the scorecard has so far for the run you are in
- `/fqol lightsdebug` each furnishing here that has states, with their names
- `/fqol stickerdebug` what the Stickerbook queue finds for each dungeon
- `/fqol armorycheck` why each armory build does or doesn't match what you have on

## Questions

**Can it deconstruct something by itself?**  
Select all can't. It only fills the slot: you press Deconstruct, and the game asks you to confirm when more than one item is in the slot. Auto deconstruct can, but only if you turn it on (it starts turned off), and a pop-up lists every item first unless you turn that off too.  

**Why was an item left out?**  
The chat line after each click says why. The hover tip on the button lists what is left out with your current settings.  

**Does the bite alert reel in for me?**  
No. It tells you a fish is on the line; you press your interact key.  

**Do I need FCO ItemSaver?**  
No. If you use it, what it protects from deconstruction is left alone. Without it, the game's own item lock does the job.  

**Does it send chat for me?**  
No. Addons can't. The chest, heavy sack and who-pulled callouts only fill the group chat box; you press Enter.  

**I use DungeonOrder, Armory Style Manager, AutoBind or one of the others. Do I need both?**  
No. Turn the matching switch on here and the other addon off, so the two don't get in each other's way.  

**What comes next?**  
More small comforts, each with its own switch that starts turned off. Ideas are welcome in the comments.  

## More from Fury

- [**Fury's Account Sync**](https://www.esoui.com/downloads/info5106.html): make your other accounts on this PC match your main one: settings, keybinds, addon settings and builds.
- [**Fury's Armory Toolset**](https://www.esoui.com/downloads/info5236-FurysArmory.html): more builds than the armory has slots: unlimited variations of skills, bars, attributes, gear and champion points, loaded with a step-by-step checklist.
- [**Fury's Character Toolset**](https://www.esoui.com/downloads/info5078.html): every character on one board: skill lines, crafting, research, daily writs, wallet and gear.
- [**Fury's Command Center**](https://www.esoui.com/downloads/info5131.html): a small strip of live counts from all your Fury addons (applications, bank alerts, writs, bag space and more), and one window with a card for each.
- [**Fury's Guild Toolset**](https://www.esoui.com/downloads/info5063.html): an officer's toolkit: bank alerts, member and inactivity reports, trader week totals, raffles, event sign-ups and recruiting.
- [**Fury's Inventory Toolset**](https://www.esoui.com/downloads/info5099.html): every item you own in one list, across all your characters, the bank and your houses, with export to Excel.
- [**Fury's Tank Toolset**](https://www.esoui.com/downloads/info5134-FurysTankTools.html): for tanks: a warning when your target isn't taunted, a taunt list with timers, a meter, a page with your mitigation against the caps, and a full breakdown of every fight you can save.

All free here on ESOUI and in Minion.  

## Bugs, ideas and source

Bug reports and ideas are welcome in the comments.  
Source code: [GitHub](https://github.com/AlbertHoffpauir/Fury-s-Quality-of-Life)  

FURY'S ADDONS   [Account Sync](https://www.esoui.com/downloads/info5106.html)   |   [Armory Toolset](https://www.esoui.com/downloads/info5236-FurysArmory.html)   |   [Character Toolset](https://www.esoui.com/downloads/info5078.html)   |   [Command Center](https://www.esoui.com/downloads/info5131.html)   |   [Guild Toolset](https://www.esoui.com/downloads/info5063.html)   |   [Inventory Toolset](https://www.esoui.com/downloads/info5099.html)   |   **Quality of Life**   |   [Tank Toolset](https://www.esoui.com/downloads/info5134-FurysTankTools.html)

## License

PolyForm Noncommercial 1.0.0. Free to use and share; selling it needs a separate license from the author.

## Disclaimer

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

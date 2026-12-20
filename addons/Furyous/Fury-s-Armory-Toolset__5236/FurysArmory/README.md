# Fury's Armory Toolset

**AI disclosure:** This addon's code was written with the assistance of an AI coding assistant (Claude by Anthropic), working from my designs and instructions. I test every release in game on my own characters before it goes up, and I maintain it. Please report any problem in the comments.

<!-- md-only -->
**More builds than the armory has slots.**

**Download:** [Fury's Armory Toolset on ESOUI](https://www.esoui.com/downloads/info5236.html), or in Minion search for Fury's Armory Toolset.
<!-- /md-only -->

The game's armory has only a few slots. Fury's Armory Toolset lets you keep as many builds as you like.

Your armory keeps only what nothing else can change: your curse and your mundus. That is your **base**. Fury's Armory Toolset keeps everything else as **variations**: skills and morphs, all your bars (werewolf bar too), attributes, gear, champion points and the champion bar. Pick one, and a checklist loads it for you, using the game's own free respec.

And no champion point respec fees\*: save your bases with no champion points spent, and every variation gets its own stars for free.

**Video tutorial:** new to Fury's Armory Toolset? See how it works in my video. [Watch it on YouTube](https://youtube.com/live/IZMRIGZ4n1k).


## What you need

You need three small libraries. They are free, and the addon won't load without them. Minion 3 does not add libraries for you, so search for each one in Minion and install it.

- [LibAddonMenu-2.0](https://www.esoui.com/downloads/info7-LibAddonMenu.html) (version 43 or newer). It makes the settings page.
- [LibFury](https://www.esoui.com/downloads/info5161-LibFury.html) (2026.12.17.08 or newer). It holds the look, pop-ups and settings windows that all Fury addons share.
- [LibAsync](https://www.esoui.com/downloads/info2125-LibAsync.html) (3.1.6 or newer), by votan, Sharlikran and Dack. LibFury needs it.

The addon is made for keyboard and mouse. It is not built or tested for gamepad mode.

## Your first five minutes

1. Install the addon and the three libraries, then start the game.
2. Type `/farmory` in chat and press Enter. Fury's Armory Toolset starts turned off, so the **Start here** guide opens.
3. In the first step, tick **Turn on Fury's Armory Toolset**.
4. Already have armory builds? Click **Set up my bases** and let the guide do the work (see below).
5. Set up your character the way you like, type `/farmory`, and click **Save new**.

## The Start here guide

Start here is a short tour, one step at a time. Each step explains one part in a few lines, with its real switches and buttons right there. What you set in the guide is really set.

- It opens when you type `/farmory` while Fury's Armory Toolset is off.
- You can go **Back**, **Next** or **Skip** at any time.
- Nothing turns on by itself. Each switch stays off until you click it.
- Buttons in the guide let you try things as you read: **Back up armory**, **From armory**, **Open Fury's Armory Toolset**, and **Travel to nUber Guild Hall** if you need an armory station.
- The last step lists what is on.
- Want it again? Fury's Armory Toolset settings > **Start here**, or type `/farmory start`.

The steps: turning it on, base and variation, how many armory slots you need, if you already use the armory, saving your first variation, loading one, keeping gear in the bank, gear sets and groups, your look, quickslots and saved gear, trips to the armory, shared builds and ESO-Hub, and a last check of what is on.

## Base and variation

- **Base**: your curse (Clean, Vampire or Werewolf) and your mundus. Only the game's armory can change those, so each base lives in an armory slot. Save each base with only the curse and mundus: no champion, attribute or skill points spent. Changing points you already spent takes a respec, and a respec takes time and sometimes gold. With nothing spent, no respec is needed: Fury's Armory Toolset just spends your points on what each variation uses.
- **Variation**: everything else. As many as you like. Each one remembers the base it was made on.

Changing to another variation on the same base is free and done for you. Changing the base takes a trip to an armory: your armory assistant, or an armory station in a guild hall or a house.

## How many armory slots you need

Take the simple path. Everything except your curse can be changed in a well equipped guild hall: the armory station and every mundus stone. Your guild doesn't have one? There are plenty of free ones you can visit, like the nUber Guild Hall.

So one **Vampire** base and one **Werewolf** base cover every variation you may ever want. **Clean** needs no slot: the cure is free in the Crown Store. Change your mundus at the guild hall's stones.

More slots let you skip the trip to a mundus stone for the builds you play most:

- **2 slots: 1 role (DPS, Tank or Heal):** Vampire and Werewolf, each with the mundus for your role.
- **4 slots: 2 roles:** the 2 bases above, plus Vampire and Werewolf with the mundus for your second role.
- **6 slots: all 3 roles:** the 4 bases above, plus Vampire and Werewolf with the mundus for your third role.
- **10 slots: specialty builds:** all 6, plus one-off mundus bases. Handy where you can't reach a mundus stone, like in a trial: call your armory assistant before the scoring starts.

The first two slots are free. More are bought in the Crown Store. The guide marks the plan that fits your slots.

No guild hall handy? Get the Armory Station free in the Crown Store and place it in any of your homes. No home? The quest Room to Spare gives you a free inn room: talk to Felande Demarie in your alliance's capital.

**The Bases list** (in the window, or `/farmory bases`) shows which bases your variations use, which armory build holds each one, which slots you could free up, and whether a base still has champion points spent in it. Spare slots hold Clean bases too, so you only need the Crown Store cure and a mundus stone when you run out of slots.

## Set up my bases (the guide does it for you)

Open it from Start here, with `/farmory setup`, or say yes when it is offered the first time you open the window. The addon does every step the game lets an addon do. You only do what it isn't allowed to: use a mundus stone, get a curse if you have none, and answer yes when something costs gold or overwrites an armory slot.

1. **Back up**: a written copy of your armory, a variation from each armory build, and a variation called "Before base setup" of what you have on now.
2. **Keep your curse**: only if you are a Vampire or Werewolf and no armory build holds that curse. That base is made first, because loading your other builds would take the curse away.
3. **Save each build's passives**: open an armory station (or summon your armory assistant) and the addon loads each armory build once and copies every passive.
4. **Choose your bases**: the bases your variations use, one armory slot each. With two or more slots a Vampire base and a Werewolf base come first, so any variation can go either way. Picks in Auridon, Glenumbra and Stonefalls) and waits as long as the quest takes.
5. **Make each base**, one at a time: the addon loads the armory build that holds the curse. If no build holds it, the guide says where to get it (the Update 49 shrines in Auridon, Glenumbra and Stonefalls) and waits as long as the quest takes. You can only carry one curse, so before the second one it loads a build with no curse to take the first off. Then it sends you to a mundus stone (most guild halls have all of them; the nUber guild hall button is there if yours doesn't), clears your skill, attribute and champion points with the game's respec where you stand, and saves the base to its armory slot.

Close it any time; it opens again at the same step.

## Already using the armory? You lose nothing.

1. Click **Back up armory**. It writes down every armory build you have. Your first copy is kept for good.
2. Click **From armory**. It makes one variation from each armory build. Empty slots make one variation called Blank.
3. Load each armory build at the armory once. The game doesn't tell addons which passives a build bought, so Fury's Armory Toolset copies them a few seconds after you load it.

Putting a build back into the armory: load its variation, then click Save at the armory (or let **Set up my bases** save your bases for you). **Careful:** loading a blank armory build resets everything on that character.

## Save a variation

1. Set up your character: skills, bars, attributes, gear and champion points.
2. Type `/farmory` to open the window.
3. Click **Save new** and give it a name.

A good start: one DPS variation and one Crafting variation (crafting passives on, a gear set for writs).

## Load a variation

1. Pick a variation in the list. The side panel shows its skill bars, champion bar and gear as icons; hover one for the game's tooltip. The View drop-down above it switches to a text list.
2. Click **Load**, or double-click it.
3. A checklist opens: Armory, Curse, Mundus, Champion points, Skills and bars, Gear, Attributes.
4. Steps that are already right tick themselves. The next step is lit up with what to do.
5. The rest runs on its own. Where the game makes you wait between changes, you see a countdown.

Good to know:

- **Same base**: the load starts at once. **Other base**: load its armory build (or follow the curse and mundus steps), and the rest starts by itself as soon as the base is right.
- **Instant swaps**: if a variation only uses skills you already bought, only your bars change. No respec. Handy between trial pulls.
- **Exact skills**: when a respec is needed, you get exactly the variation's skills. The checklist says when you don't have enough skill points.
- **Attributes**: when a variation only adds your unspent points, they are spent with no respec and no wait.
- **Skip**: each step except Skills has a Skip button, to load the rest as it is.
- **Base check**: the checklist tells you when an armory base holds more than a curse and mundus, and what to take off.
- **Scribed skills**: when a variation's scribed skills on the bars need other scripts than yours, open a scribing altar. A pop-up names them and the ink it uses, and scribes them when you click Scribe. Nothing is scribed without that click. (Idea from Caro's Skill Point Saver by Irniben.)
- **Cure**: when a variation needs Clean and no armory build has it, the checklist opens the Crown Store at the free cure. You buy it yourself. Addons never buy anything.

## No champion point respec fees, ever\*

Bases hold no champion points. Save each base at the armory with none spent. A new character starts that way. Otherwise, do one Redistribute before you save it.

- Loading a base gives you every point back unspent, for free.
- Each variation keeps its champion points star by star, and the champion bar.
- Loading spends your unspent points on exactly the stars that variation uses. Points are never taken off, since that costs gold.
- Same stars, other bar? Bar swaps of stars you own are free and instant.
- It works with any number of champion points, even on day one.

*\* Once your bases are set up. If you already have champion points spent, that takes one Redistribute (3,000 gold) before you save each base with none spent. A new character pays nothing.*

## Update, Undo, favorites and backups

- **Update**: load a variation, change it, and click Update. It shows what changed, and can add new skills to your other variations too.
- **Undo** (or `/farmory undo`) puts back what you had before the last load.
- **Favorites**: click the star at the front of a row. Favorites show in gold, at the top.
- **Backups**: `/farmory backup` makes a written copy of every armory build. `/farmory copy` (latest) and `/farmory copyfirst` (first) give you the copy as text to paste into a spreadsheet.

## Keep your gear in the bank

Optional, off until you turn it on: Fury's Armory Toolset settings > Gear storage > **Use the bank and storage chests**.

- **At the bank** (or a storage chest in your house): load a variation, and its gear comes out and goes on. The gear of the variation you left goes back in.
- **Away from the bank**: gear in your bag goes on, and the checklist says what is waiting. The next time you open the bank, a pop-up asks if you want to finish. Nothing moves until you say so.
- **Keep in**: under the list, set a variation to **Bag** to keep its gear in your bag for fast swaps, or **Bank** to put it back. New variations start at Bag.
- **Side window at the bank**: a small Fury's Armory Toolset window opens next to your bank. Pick a gear set, group or variation there and it goes on without leaving the bank. **Store** puts a set's pieces into the bank.
- **Side window at the inventory** (its own switch, off): the same small window next to your inventory.
- **Full window** in the side window opens the whole Fury's Armory Toolset window right there.
- **Duplicate sets**: keep as many copies of a set in the bank as you like, so several characters can use the same build. Two identical rings take two copies.
- **Near match**: no exact copy? A piece with the same item and trait but another enchant or quality is used, and named.
- Only the gear of the variation you left is ever put back. What doesn't fit stays where it is, and is named.

## Gear sets and groups

Gear sets are **one list for all your characters**. Make a set once and any character can use it: each character wears its own copies of the pieces (same item, trait, quality and enchant). Want to swap one set, not a whole build? Use the **Gear sets** tab.

1. **New set**, step 1: pick **Armor** (chest, hands, waist, legs, feet), **Jewelry** (neck, both rings, front bar and back bar weapons), **Monster** (head, shoulders) or **Custom** (tick any 1 to 14 slots; some sets go past 5 pieces). Untick any slot you don't want, the back bar too.
2. Step 2: pick one piece, and the other ticked slots fill in with pieces of the same set you own. Change any slot you like.
3. Click **Wear**. Only that set goes on. The rest of your gear stays.

More about sets:

- **Variations use sets**: pick a variation and press **Gear sets** under the side panel. Stack Set 1, Set 2 and so on from an A to Z list with a search box. Their pieces go on over the gear the variation saved.
- **No overlaps**: a set that uses a slot an earlier set already uses can't be added, and says which set holds it. **New set** from there greys out the slots already taken.
- **From what I wear**: on the Gear sets tab, makes a set for every set you have on, named by set, weight and trait like "Slimecraw Med Div" (skipping ones already saved), and puts them all in one group. A variation with no sets yet shows the same button under the side panel, and it gives the sets to that variation. New sets and groups it makes get the DPS, Heal or Tank tag of the role you have picked.
- **Mythic**: make it a Custom set with its one slot. Only one mythic per variation or group.
- **Set check**: before anything moves, the outfit you would end up in is counted. A set that is short or over is named, and you choose to go on or cancel.
- **Groups** (the Groups tab): several sets under one name, like your off tank outfit. **Wear** puts them all on at once.
- **DPS, Heal and Tank** tags keep the list in order.
- Sets made before this version were moved into the shared list once per character: a set with the same slots as Armor, Jewelry or Monster became that type, the rest became Custom.

## Your look, quickslots and saved gear

All optional, all off until you turn them on in Fury's Armory Toolset settings.

- **Look**: each variation keeps your skill styles, outfit, title, costume, mount, pet and the rest of your look, and puts them back when it loads.
- **Quickslots**: each variation keeps its own quickslot wheel.
- **Lock saved gear**: every piece saved in a gear set or variation gets the game's own lock, so it can't be sold or taken apart by mistake. Fury's Armory Toolset never unlocks anything.
- **Mark saved gear**: a small violet armory icon on saved pieces in your bag and bank.

## Trips to the armory

Both optional, off until you turn them on.

- **Auto load the base at the armory**: open an armory station or your armory assistant, and the base the checklist needs loads by itself.
- **Summon my armory assistant**: when a load waits on the armory, your assistant is called, so you only have to talk to it. The checklist also has a button for this.
- **Summon my banker assistant**: when the checklist's Gear step waits on your bank, your banker assistant is called, so you only have to talk to it. The Gear step also has a button for this.

## Shared builds

One build for all your characters, on every account on this PC.

1. Pick a variation and click **Share**. It moves to **Shared with all characters** at the top of the list.
2. Log in on another character and load it.

- A shared build loads on the base it was made on. One saved with no curse goes on any base.
- Its gear is found by description, so each character uses its own copies.
- Made on another class? A pop-up says which class skills are left off and which gear was found.
- Change it on another character and click **Save new**: it becomes that character's own variation of it.
- **Update** on a shared build asks first, because every character gets the change.
- **Unshare** moves it back to the character that shared it.
- A **Class** column shows what each build was made on.

## ESO-Hub builds

Click **ESO-Hub** at the top of the window.

1. On ESO-Hub, click **Copy to Clipboard** under Addon Export.
2. Paste it into Fury's Armory Toolset. You see what the build holds, checked against your character.
3. Click **Save as variation**. Nothing changes on your character until you load it.

- Skills you can't use yet are listed and left out, never guessed.
- Short on champion points? The slotted stars go in first, then the rest until your points run out.
- Gear is found by description. Close matches are used and named.
- **Open on ESO-Hub** sends a variation the other way: ESO-Hub's build editor opens with it filled in (the game asks first). **Copy as ESO-Hub text** gives you the build string.

The ESO-Hub string format: thanks to Caro's Skill Point Saver (Irniben) and Combat Metrics (Solinur), where I learned it. Fury's Armory Toolset's code is its own.

## Armory style

Optional, off until you turn it on. Extras for the game's own armory screen, each with its own switch:

- **Current build**: shows which armory build you have on now (or UNK).
- **Lock**: a build can't be saved over by accident.
- **Sort order** for the list.
- **Suggest a name** when you save.

`/farmory armorycheck` says why a build does or doesn't count as the one you have on. `/farmory styles` lists the looks.

This used to be in Fury's Quality of Life. The first time Fury's Armory Toolset is on, those settings come over by themselves.

Idea from [Armory Style Manager](https://www.esoui.com/downloads/info3949-ArmoryStyleManagerforUpdate44.html) by @CyberOnEso, @Dekakaruk and loosej. Fury's Armory Toolset's code is its own.

## Coming from Fury's Account Sync?

Its saved builds come over by themselves the first time, as shared builds (bars, champion bar, quickslots, gear by description; attributes aren't in them). Fury's Armory Toolset settings > Account Sync builds > **Import from Account Sync** runs it again.

## Commands and keys

- `/farmory` opens the window. While Fury's Armory Toolset is off, it opens Start here.
- `/farmory start` opens the Start here guide.
- `/farmory setup` opens Set up my bases.
- `/farmory bases` shows the Bases list.
- `/farmory undo` undoes the last load.
- `/farmory backup` backs up your armory. `/farmory copy` and `/farmory copyfirst` show the backups as text.
- `/farmory fromarmory` makes variations from your armory builds.
- `/farmory armorycheck` and `/farmory styles` are for Armory style.
- `/furyarmory` does the same, in case another addon uses `/farmory`.

**Key:** press Esc, click **Controls**, then click **Fury's Addons**. Under **Fury's Armory Toolset** you can set a key to open and close the window.

## Other build addons

Fury's Armory Toolset is not based on Wizard's Wardrobe or LarvalTear. I used Wizard's Wardrobe for a while, found it more than I needed, and went back to the game's Armory until I ran out of slots. I only read LarvalTear's description page, after someone suggested it on the ESO Addons channel, and it didn't cover what I had in mind.

Once ZOS made most build changes free, I had the idea: keep a few base builds in the game's Armory and save unlimited variations on top. Maybe someone thought of it first, but I didn't get it from anywhere else.

Both are great addons. If you need more than Fury's Armory Toolset offers, start there. If you want a simple, step-by-step way to save unlimited builds, this is it.

## Saved data

`SavedVariables\FurysArmory_SV.lua`. Nothing leaves your PC.

## More from Fury

- [Fury's Account Sync](https://www.esoui.com/downloads/info5106.html): make your other accounts on this PC match your main one: settings, keybinds, addon settings and builds.
- [Fury's Character Tracker](https://www.esoui.com/downloads/info5078.html): every character on one board: skill lines, crafting, research, daily writs, wallet and gear.
- [Fury's Command Center](https://www.esoui.com/downloads/info5131.html): a small strip of live counts from all your Fury addons (applications, bank alerts, writs, bag space and more), and one window with a card for each.
- [Fury's Guild Toolset](https://www.esoui.com/downloads/info5063.html): an officer's toolkit: bank alerts, member and inactivity reports, trader week totals, raffles, event sign-ups and recruiting.
- [Fury's Inventory Ledger](https://www.esoui.com/downloads/info5099.html): every item you own in one list, across all your characters, the bank and your houses, with export to Excel.
- [Fury's Quality of Life](https://www.esoui.com/downloads/info5115.html): small comforts for everyday play: Select all when you deconstruct, a fishing bite alert with the right bait, a queue alert and a lock for everything you wear.
- [Fury's Tank Toolset](https://www.esoui.com/downloads/info5134-FurysTankTools.html): for tanks: a warning when your target isn't taunted, a taunt list with timers, a meter, a page with your mitigation against the caps, and a full breakdown of every fight you can save.

All free on ESOUI and in Minion.

<!-- md-only -->
## License

PolyForm Noncommercial 1.0.0. Source: https://github.com/AlbertHoffpauir/FurysArmoryToolset
<!-- /md-only -->

![Fury's Tank Toolset](../docs/images/banner.png)

# Fury's Tank Toolset

**AI disclosure:** This addon's code was written with the assistance of AI, working from my designs and direction. I test every release in game in my own guilds before it goes up, and I maintain it.

<!-- md-only -->
**Hold your taunts, watch your resists, see every fight. Turn on only what you want.**
<!-- /md-only -->

Lost a taunt and didn't notice until the healer died? This addon puts the things a tank watches on your screen in small pieces you can move. It also gives you a tank page with your mitigation, the caps, and a full breakdown of every fight.

Everything starts turned off. Nothing shows until you turn it on.

**Video tutorial:** see how everything works in my video. [Watch it on YouTube](https://youtube.com/live/JoKIYP2f_t8).

## What you need

You need four small libraries. They are free, and the addon won't load without them. In Minion, search for each one and install it.

- [LibAddonMenu-2.0](https://www.esoui.com/downloads/info7-LibAddonMenu.html) (version 43 or newer). It makes the settings page.
- [LibFury](https://www.esoui.com/downloads/info5161-LibFury.html) (2026.12.21.22 or newer). It holds the look, pop-ups and settings windows that all Fury addons share.
- [LibAsync](https://www.esoui.com/downloads/info2125-LibAsync.html) (3.1.6 or newer), by votan, Sharlikran and Dack. LibFury needs it.
- [LibFoodDrinkBuff](https://www.esoui.com/downloads/info1902-LibFoodDrinkBuff.html), by Scootworks and Baertram. It names your food on page 2 of the Qualification Card.

The addon is made for keyboard and mouse. It is not built or tested for gamepad mode. A few things read English names, so they need the English game client: the Major and Minor buff lines in the fight details, and the set cooldowns in the Timers box and the Qualification test.

## Your first five minutes

1. Install the addon and the four libraries, then start the game.
2. Type `/ftank` in chat and press Enter. The tank page opens.
3. The first time, the **Start here** guide opens too. Follow it. Each step has the real switches in it.
4. On **Where are you as a tank?**, pick **Starting out**, **Dungeons** or **Trials**. Nothing turns on. In the steps after it, the switches for your step say **(suggested)**, and you click the ones you want.
5. In the guide, click **Move my windows** and drag each piece where you like it. Click **Done** or press Esc.
6. Go pull something. Watch your screen.

## The Start here guide

Start here is a short tour, one step at a time. Each step explains one part of the addon in a few lines, with its real switches and buttons right there. What you set in the guide is really set.

- It opens by itself the first time you open the tank page.
- You can go **Back**, **Next** or **Skip** at any time.
- Nothing turns on by itself. Some switches are tagged **(suggested)** as a good first setup, but each one stays off until you click it.
- Step 2, **Where are you as a tank?**, decides which switches say (suggested): pick **Starting out**, **Dungeons** or **Trials**. A later step has everything in the steps before it. Until you pick, the Starting out switches are suggested.
- Some steps have buttons to try things: **Play sound** for the taunt sound, **Test** for the combat warning, **Move my windows** to place everything, and **Open the test** for the Qualification test.
- The last step tells you which of the eight main features are on.
- Want it again? Click **Start here** on the tank page, or type `/ftank start`.

The 13 steps:

1. **Welcome**: what the addon does, and the tank page that works with nothing turned on.
2. **Where are you as a tank?**: Starting out, Dungeons or Trials.
3. **Crosshair warning**: an icon by your crosshair for an enemy nobody has taunted.
4. **Taunt list**: the enemies you taunted, with the time left.
5. **Taunt sound**: a sound when a taunt has 5 seconds left.
6. **Tank meter**: your resistances, block, mitigation and regen.
7. **Timers box**: your debuffs on the boss and your sets' cooldowns.
8. **Combat warning**: a big Block, Dodge or Interrupt.
9. **Place things on screen**: **Move my windows**.
10. **Numbers about the fight**: fight tracking for the tank page, and the Battle Box.
11. **Qualification test**: what it is, with buttons for the test and **My cards**.
12. **What your screen is telling you**: the list below.
13. **You're set**: what is on, with buttons for the tank page, the settings and the video.

What each of the three picks suggests:

- **Starting out**: The crosshair warning, the taunt list with its sound, the Tank meter with your resistances, and fight tracking for the tank page.
- **Dungeons**: Everything in Starting out, plus the Timers box, block on the Tank meter, the count of enemies ready for an area taunt, and the Battle Box.
- **Trials**: Everything in Dungeons, plus the big combat warning, only bosses and big adds on the taunt list, and fights kept for you to look at later.

## What your screen is telling you

Once things are on, this is what to do when you see them:

1. **An icon by your crosshair**: the enemy you look at is in the fight, but nobody has taunted it. Taunt it.
2. **A taunt list bar turns orange**, or the taunt sound plays: 5 seconds left. Taunt again.
3. **A taunt list row flashes red and says Lost**: your taunt ran out. **Blue and Taken**: someone else took it.
4. **A red "off" in the Timers box**: a debuff you put on the boss dropped. Put it back up.
5. **A big word in the middle of the screen**: do it now (Block, Dodge or Interrupt).
6. **A meter number in yellow or red**: you are over the cap. Those points are wasted.
7. **After the fight**, type `/ftank fights` to see how it went.

## Where the settings are

Press Esc, click **Settings**, click **Addons**, then click **Fury's Tank Toolset**. Or type `/ftank settings`.

Each feature has its own box. Click the box name to open it. The boxes are in two groups:

- **On screen while you play**: Crosshair warning, Place on screen, Tank meter, Taunt list, Timers, Combat warning.
- **Numbers about the fight**: After a fight, Battle Box, Qualification test, Missed blocks, Tank page and fights.

At the very top, **Characters** lets one character have its own settings. At the bottom are **Chat messages** and **Theme** (Fury's look or the game's own look).

## The tank page

Type `/ftank`. This works right away, with nothing turned on. The page has five tabs: **Overview**, **Setup check**, **Fights**, **Test** and **Learn**.

**Overview**

- Your mitigation with the gear you wear right now, against the caps: 33,100 resistance and 90% block. Anything past a cap is marked wasted.
- How much physical and spell damage you stop, not blocking and blocking, and what a 100,000 hit becomes.
- Your effective health and block sustain.
- Your defensive buffs (Resolve, Protection, Evasion) and the debuffs on your target, with their uptime in the last fight.

**Setup check**

- Your defensive champion stars (Hardy, Elemental Aegis, Ironclad, Duelist's Rebuff and more), counted in the numbers.
- **Your gear**, in general terms only: how many pieces can still be upgraded to gold, are under your level, or have no trait or enchant. It never names a set.
- **Compare gear**: click **Save for compare**, change gear, and the page shows what got better (green) or worse (red).

**Fights** has your last fight and your saved fights (next section). **Test** has the Tank test and your cards. **Learn** has what tanking guides agree on.

**Start here**, the settings gear and **Pin** are at the top of the page. **Pin** keeps the page on screen while you play.

**With more than one role toolset.** If you use two or more of Fury's Tank, Healer and DPS Toolsets, a row of role tabs (Tank, Healer, DPS) sits above the window and switches between them. Next to it, **Follow my group role** makes every "only when I am a ..." switch follow the role you picked for your group.

**Working with the other role toolsets.** The Timers box parts are headed **Enemy debuffs** and **Set timers** (the settings switches too), the same boxes as in the other Fury role toolsets. With several installed, each box shows once, from the toolset of your group role first. Cards earned in more than one role share one check code, which any role toolset's verify command reads.

## The Learn tab

Outcomes, not recipes. How you get there is your choice. Nothing on it names a skill, a set or a champion star.

**What tanking guides agree on** (8 outcomes, each with where the addon shows it):

1. The boss stays on you. Your taunt never runs out.
2. You block the big hits.
3. Your resistances sit near the cap, not far under it and not far over it.
4. You never run dry. There is always stamina left to block and magicka left for the next skill.
5. The buffs you bring for the group and the debuffs you put on the boss stay up.
6. The boss stands still and faces away from the group.
7. Stray enemies get picked up fast, and the group gets synergies from you.
8. You stay alive. A dead tank holds nothing.

**Why** (5 short notes): Why the cap matters. Why you block. Why the taunt clock matters. Why your debuffs matter more than your damage. Why tanks run dry.

## Your last fight and saved fights

Turn on **Track fights for the page** (Tank Toolset settings > Tank page and fights). Then the **Fights** tab shows your last fight under **Your last fight**. `/ftank fights` opens it.

What you see:

- **Fight graph**: your health, stamina and magicka, the boss's health, and the damage you took. A strip under it is green while your taunt was up and red while it was down.
- **Taunt uptime**, drops and immunity for each mob. Time when the boss is gone for a phase, another tank holds it, it can't be taunted, or you are dead does not count against you.
- **Taunt drops**: every time your taunt fell off a mob before you taunted it again, with the fight time, the mob, and how long it stayed down.
- **Hits on you**: normal, critical, blocked, over time and shielded. Damage by attack and by enemy. Big hits, and the big hits you did not block.
- **Deaths**, the last hit before each one, and who healed you.
- **Resources**: stamina and magicka spent and got back, averages, and time under 25%.
- **Casts**: taunts a minute, the skills you cast, light and heavy attacks, bashes and roll dodges.
- **Stuns and synergies**: how often you were stunned, how often you broke free, and the synergies you took.
- Kill or wipe, your sets' own effects, and Major and Minor buffs on your group.

What you can do with a fight:

- **Save** it for good. You can keep up to 50, until you delete them.
- **Name** it, or **Post** a short summary to your chat box (you press Enter to send it).
- Pick a fight from the **Fight** drop-down. **Delete** removes one (it asks first).

Optional switches: **Hold my last boss fight** (keeps it until the next boss), **Keep my last fights** (boss fights only or all), **No fight tracking in PvP**, and **Only track fights when my role is Tank**.

**Shared between toolsets.** With two or more of Fury's role toolsets, each Fights tab also shows what the others saved about the same fight, under **The same fight: <role>**. Fights and cards also remember the build you had loaded in Fury's Armory Toolset, shown as **Armory Toolset build: <name>**.

## Crosshair warning

Look at an enemy. If it is in the fight (fighting anyone, even a healer) but nobody has taunted it, an icon shows next to your crosshair. Taunt it and the icon goes away.

- An enemy another tank has taunted counts as taunted.
- An enemy that can't be taunted shows nothing.
- Pick the shape, size and color. Show it only while your group role is Tank.

## Taunt list

One row for each enemy you taunted.

- A bar shows the time left on your taunt. It turns orange in the last 5 seconds.
- The taunt counter (x3) and **Immune** with the time left, so you stop wasting taunts.
- When your taunt drops, the row flashes red and says **Lost**. With **Flash blue when my taunt is taken** on, a taunt someone else took flashes blue and says **Taken**.
- **No taunt**: your taunt skill hit an enemy but no taunt followed. The row flashes orange and says so.
- An enemy that dies just leaves the list.
- **Count mobs ready for an area taunt**: area taunts like Unstoppable take up to 6 enemies. The list's title says how many of your enemies one would take right now.
- **Show taunts held by other tanks**: an enemy another tank has taunted gets its own blue row with the time left on that taunt. It works with two tanks, three or more. The game doesn't say which tank it was.
- **Sound when 3 or more are ready for an area taunt**: plays your taunt sound once, and again after the count has dropped under 3.
- **Only bosses and big adds** leaves trash off the list.
- **Most rows**: how many rows it shows, most urgent first.

## Taunt sound

A sound plays once when one of your taunts has 5 seconds left. It works even with the taunt list hidden. Pick any of the game's sounds, and click **Play sound** to hear it. The volume is the game's Interface volume (Settings > Audio).

## Tank meter

A small box with your own numbers. Turn on **Show the Tank meter**, then pick its parts:

- **Resistances**: physical and spell, against the 33,100 cap. White is under, green is at the cap, yellow and red mean wasted points.
- **Health and crit resistance**.
- **Block**: how much of a hit your block stops (green at the 90% cap, red past it), and block cost.
- **Mitigation**: damage stopped and the 100,000 hit, not blocking and blocking.
- **Regen**: stamina and magicka regen. A line turns red and says **Stopped** when that regen is 0.

You can turn single lines off. You can also show it in the inventory (watch the numbers change as you swap gear), only in combat, or only while your group role is Tank.

## Timers box

- **On the boss**: one bar for each debuff you put on the boss (Major and Minor debuffs, Crusher, and your sets' debuffs) with the time left. It turns orange in the last 3 seconds. A red **off** means it dropped, so put it back up.
- **Off Balance** and its immunity share one bar: violet while it is up, grey while the boss is immune.
- **Your sets**: one row for each proc set you wear. Green **ready**, or the seconds until it can go off again.
- **Area taunt**: one row with how many of your enemies an area taunt would take right now, or the seconds until the next one is ready.
- **Synergies**: one row per synergy you took in this fight. Green **ready**, or the seconds until you can take it again (the same synergy once every 20 seconds).

It shows only in combat to begin with. You can also show it only while your group role is Tank, and pick its size.

## Combat warning

When the game gives a combat tip, you get a big word in the middle of the screen (Block, Dodge, Interrupt) instead of the game's small one.

- Pick its size, its place, its sound, and how many times the sound plays. **Test** shows it.
- It needs the game's own tips on: press Esc, click **Settings**, click **Combat**, and set **Active Combat Tips** to **Always**. The game sends no tips with it off.

## Battle Box

A small box with live numbers during the fight: fight time, taunt uptime, block uptime, average health, stamina and magicka (and time under 25%), damage taken and healing in (total and per second), shielded, hits blocked, and biggest hit.

- **If base only**: what the damage would have been with only your resistances, and how much your active mitigation saved.
- **Debuff uptime**: Major and Minor Breach, Minor Vulnerability and Off Balance on your target.
- **Missed blocks**: the big hits you took without blocking (see below).
- Turn each line on or off. Show it only in combat, only in boss fights, or only while your group role is Tank. Pick its size.

## Missed blocks

A Battle Box line that counts the big hits you took without blocking. It shows the damage of the last one, and turns red for 2 seconds after each miss. Rest your mouse on it to see the last 5. The **Fights** tab lists them too, under Your last fight.

You pick what counts as big, as a % of your max health. There is no list of boss attacks to keep up to date. A hit that lands for full damage while you hold block, on an attack you have blocked before, counts as a late block.

## After a fight

When the meter or the Battle Box shows only in combat, they can stay up after the fight so you can read the numbers. Pick **Hide right away**, **For a few minutes** (1 to 10), or **Until I close them**. Close them with the small X above each box, `/ftank close`, or a key. A new fight always brings them back.

## Place on screen

Click **Move my windows** (in the guide, or Tank Toolset settings > Place on screen), or type `/ftank move`.

1. Everything you turned on shows up, unlocked. Windows of your other Fury addons unlock too, so you can line them up.
2. Drag each piece with the mouse.
3. Click **Done** or press Esc. Everything locks in place.

**Reset places** puts all the pieces back where they started.

## Qualification test

Show a group you can tank.

1. Go to veteran Asylum Sanctorium, alone (no group, no companion out). The encounter log must be on.
2. Open the **Test** tab of the tank page and click **Tank test**, or type `/ftank test`. The test opens in its own small window that stays up while you fight.
3. Click **Start qualification test**. Nothing runs before that.
4. Hold the boss for 10 minutes. Keep your taunt up the whole time, and don't die.
5. Pass and you get a **Qualification Card**. Take a screenshot and post it in Discord.

The card levels:

- **Basic**: you passed.
- **Advanced**: 3 of your buffs and debuffs were up 50% or more of the time they could be up.
- **Expert**: 5 of them were up 80% or more.

Only effects you put up count: debuffs on the boss, and buffs your skills or sets give the group.

**Page 2: Tank stats.** Everything another tank needs to judge your setup or copy it: damage taken, hits blocked, healing in, shields, taunts, biggest hit and stuns; your defense stats; your taunt uptime for each taunt skill and every buff and debuff of yours; skills on both bars; gear with sets, traits and enchants; champion stars, class, race, attributes, mundus, food and potion. **Copy for Discord** makes one post that sums it all up.

**Keep your best cards.** Your 10 newest cards are kept by themselves. Click **Keep this card** to keep up to 5 more for good: new passes never push them out. **My cards** (or `/ftank cards`) lists them. Click one to open it.

**Check a card.** Anyone with Tank Toolset can type `/ftank verify CODE @account`. The code catches an edited card. The encounter log of that fight is the real proof.

**Your cards in every role.** With another of Fury's role toolsets installed, the Test tab lists the newest card of each role with its level, date and check command.

## All characters or one

All your characters share the same settings. Want one character to have its own? Open Tank Toolset settings and pick **This character only** under **Characters**. Its own settings start as a copy of the shared ones. **Copy to all characters** hands them back to the shared settings. Switching asks first, then reloads the UI.

## Commands and keys

- `/ftank` opens or closes the tank page.
- `/ftank start` opens the Start here guide.
- `/ftank guide` opens the page on what each feature does.
- `/ftank fights` opens the Fights tab. `/ftank overview`, `/ftank setup` and `/ftank learn` open the other tabs.
- `/ftank settings` opens the settings. `/ftank options` does the same.
- `/ftank move` lets you place the pieces on screen.
- `/ftank close` puts the meter and the Battle Box away after a fight.
- `/ftank test` opens the Qualification test. `/ftank card` shows your last card. `/ftank cards` lists your cards.
- `/ftank verify CODE @account` checks someone's card.
- `/ftank help` lists every command.
- `/furytank` does the same, in case another addon uses `/ftank`.

**Keys:** press Esc, click **Controls**, then click **Fury's Addons**. Under **Fury's Tank Toolset** you can set keys for the tank page, the page on what each feature does, Move, opening the Tank test, and putting the boxes away after a fight. They start with no key.

## Questions

**Where do the taunt numbers come from?** The game. How long a taunt lasts, the taunt counter and immunity are read live, so a game change does not break them.

**Are the fight numbers right?** They were compared, fight by fight, with ESO Logs and the game's own encounter log until they matched.

**Do I need a website for my fights?** No. Saved fights stay in the game, on your PC.

**Why doesn't the combat warning show?** The game's own Active Combat Tips setting is off. Turn it on (Settings > Combat, Always is best).

**Why doesn't the area taunt count include every enemy?** The game doesn't tell addons about enemies nobody has taunted yet, so only the enemies on your list count.

## Optional: Fury's Command Center

With [Fury's Command Center](https://www.esoui.com/downloads/info5131.html) installed, Tank Toolset adds two tiles to its strip: **Resist over cap**, and **Before the pull** (food or drink, mundus, and empty skill and champion slots, only while you queue or are grouped in a dungeon or trial). While your group role is Tank, it also says when no taunt skill is on your bars (once the taunt list has seen your taunt land) or no weapon has the Crusher enchantment.

## Saved data

`SavedVariables\FurysTankTools_SV.lua`. Nothing leaves your PC.

## More from Fury

- [Fury's Account Sync](https://www.esoui.com/downloads/info5106.html): make your other accounts on this PC match your main one: settings, keybinds, addon settings and builds.
- [Fury's Armory Toolset](https://www.esoui.com/downloads/info5236-FurysArmory.html): more builds than the armory has slots: unlimited variations of skills, bars, attributes, gear and champion points, loaded with a step-by-step checklist.
- [Fury's Character Toolset](https://www.esoui.com/downloads/info5078.html): every character on one board: skill lines, crafting, research, daily writs, wallet and gear.
- [Fury's Command Center](https://www.esoui.com/downloads/info5131.html): a small strip of live counts from all your Fury addons (applications, bank alerts, writs, bag space and more), and one window with a card for each.
- [Fury's Guild Toolset](https://www.esoui.com/downloads/info5063.html): an officer's toolkit: bank alerts, member and inactivity reports, trader week totals, raffles, event sign-ups and recruiting.
- [Fury's Inventory Toolset](https://www.esoui.com/downloads/info5099.html): every item you own in one list, across all your characters, the bank and your houses, with export to Excel.
- [Fury's Quality of Life](https://www.esoui.com/downloads/info5115.html): small comforts for everyday play: Select all when you deconstruct, a fishing bite alert with the right bait, a queue alert and a lock for everything you wear.

All free on ESOUI and in Minion.

<!-- md-only -->
## License

PolyForm Noncommercial 1.0.0.
<!-- /md-only -->

## Disclaimer

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

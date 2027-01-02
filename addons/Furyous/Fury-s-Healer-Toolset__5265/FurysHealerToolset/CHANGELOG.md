# Fury's Healer Toolset changelog

## 2027.01.01.02
- "What each part does" and the Learn tab now send you to Battle HUD (/fheal hud) for the boxes, their lines and the Group buffs columns, and say that a step offers to turn its boxes on. They still described the old settings page.
- The settings page's first line says that Battle HUD has every box.
- Removed texts of two guide steps that are no longer shown. A reload of the UI is enough.

## 2027.01.01.01
- **Restart the game once after this update** (a reload of the UI is not enough): the addon has new files, and the game only finds new files at a start.
- Tidied up the code: long files and functions are split by job. Nothing you see or do changes.

## 2026.12.30.07
- **Start here: opening a fight by itself is no longer suggested**, and the Starting out kit no longer turns it on. The switch "Open the fight when it ends" is still there, and if you have it on it stays on.
- **Start here: new step "Share with your group"**, with the reasons why sharing your fight numbers is good. The switch is suggested and stays off until you click it.
- Needs LibFury 2026.12.30.10.

## 2026.12.30.06
- **A drawn Qualification Card**, the same one the Tank Toolset has: the crest with your level, three big numbers (casts per minute, your heal over time, lowest resource), what you kept up with a bar for each, the ladder of levels and the verify code. It is made for a screenshot. Cards you already have show this way too.
- **Page 2** holds what the old card listed (every line with its check mark, healing, early recasts, what to work on) and then the test fight in full. "Page 1" brings the card back.
- No number and no pass mark changed.
- Needs LibFury 2026.12.30.08.

## 2026.12.30.05
- **One color rule for how long something was up**, the same on every page of the Tank, Healer and DPS Toolset: green from 90% of the time, yellow from 70%, red under that.
- Fights tab: green used to start at 80% and nothing was red. "What to fix" lists the same things as before. The Healer test keeps its own pass marks.
- **More facts** on the Fights tab are rows now: a name and a number, and the full sentence when you point at the row. No number changed.
- Needs LibFury 2026.12.30.06.

## 2026.12.30.04
- **Healer test: results so far.** Stop the test, or fail it, and the Test tab shows your casts per minute, lowest resource, heal over time and each effect with its percent, and the level those numbers would give. A test that ends early still gives no card.
- Needs LibFury 2026.12.30.05.

## 2026.12.30.03
- **Same look as the Tank and DPS Toolset.** The Fights tab and the Setup check tab show rows with columns instead of sentences. Point at a row for the full sentence. No number changed.
- A fight now comes in the same order in all three toolsets: What to fix, Your numbers, What you kept up, the graph, Deaths, Resources, Your skills, then the healer's own parts. "Your casting" is "Your numbers" and "Healing by skill" is "Your skills". The parts you ticked stay ticked.
- Setup check uses the same check mark as the rest of the window.
- Learn: where each goal is shown is a small line under it. "What each part does": headings without numbers, and a Video tutorial button at the top.
- Settings: the heading over the player names is "Show players as", as in Tank Toolset.
- Size: 27 new short texts in each language file for the rows and headings. Nothing new is read from the game.
- Needs LibFury 2026.12.30.04.

## 2026.12.30.02
- **Healer test**: Lucent Echoes (Perfected too) now counts, for the time you are above 50% health. It helps your group but never you, so there is no buff on you and the test had it at 0%. At 50% health or less it only protects you, so that time does not count.
- When you wear it on one bar only, it counts while you hold that bar. "What you keep up" and your kept fights show it the same way.
- The Test tab says so when you wear it. English game text only.
- Needs LibFury 2026.12.30.02.

## 2026.12.30.01
- **Healer test**: a buff that only you get no longer counts. A skill could get credit for one when it also helps the group in another way, such as Minor Mending from Healthy Offering, or when another skill on your bars or a set you wear gives the same buff to the group, such as Major Protection from Revealing Flare.
- When you use both, one for the group and one for you alone, the buff counts from each cast of the group skill, for as long as that skill lasts.
- What you keep up and your kept fights show the same as before. Cards you already earned stay as they are.
- Needs LibFury 2026.12.30.01.

## 2026.12.28.01
- Fixed: "What you kept up" in a kept fight read a little low, because the few seconds after combat ended were counted as part of the fight.
- Fixed: with fights kept and no box shown, a kept fight had no charges part. It has it now.

## 2026.12.27.02
- Healer Toolset is now in beta. It is still being worked on, and feedback from healers is still welcome in the comments.

## 2026.12.27.01
- **What to fix** now covers Crux: how often a skill that spends Crux (Remedy Cascade, Tidal Chakram and the like) went off below 3, with how many each time, and how much Crux you held on average. An early cast in an emergency can be the right one, so read it as information. Only shows when a Crux skill is on your bars.
- **What you keep up** has a new line, **Charges** ("Crux 2 / 3"). It starts unticked.
- Needs LibFury 2026.12.27.01.

## 2026.12.26.02
- **Watch the intro video** is on the first and the last step of Start here. It opens the video in your browser, and the game asks first.

## 2026.12.26.01
- **The numbers stop when the boss dies.** Adds that keep you in combat after that are no longer part of the boss's fight: not its length, not your healing, casts or uptimes. When the boss comes back or another boss joins, the same fight goes on. Needs LibFury 2026.12.26.06 or newer; with an older one everything counts as before.
- Fights saved before this version keep their old numbers.

## 2026.12.25.02
- **Casts per minute counts real casts.** A cast counts when the skill goes off, not with every press. Pressing a skill again while it waited for the one before it added casts, so the number was too high. Early recasts, skills with a light attack before them, casts of each skill and the test count the same way.
- Fights and cards saved before this version keep their old numbers.
- Size: one more game event tells when a skill goes off, and three count your shields since 2026.12.24.05.

## 2026.12.25.01
- **New Start here guide.** Seven short steps in plain words, about 2 minutes: where you play, the boxes that tell you when to act, the boxes for a quick look, your fights, the test, and a list of what you turned on. It was 15 steps long.
- Every switch and button has a small line under it that says what it does. **See them and place them** shows your boxes right from the step where you turned them on, and brings you back to that step. So does the Fights tab, the test and My cards.
- Tank, Healer and DPS Toolset now have the same seven steps.

## 2026.12.24.06
- **Your shields**, a new part of the Fights tab: how often you cast each shield, how many players it reached, what it absorbed, and the three players it missed most, with how often they were out of your heal range. Turn it off under Parts of a fight.

## 2026.12.24.05
- **Your shields count.** The damage your shields absorb, on you and your group, was not counted anywhere. The report of a fight now shows it, and healing and shields together. **Healing done** itself is still only the healing that landed.
- The Battle Box has the same two numbers as lines: **Shields you gave** and **Healing and shields** (Battle Box in the settings, Lines for Healer).

## 2026.12.24.04
- **Every box works in every role.** Healer Toolset now has all 13 boxes of the role toolsets: the ones you know, plus Meter, Rhythm, Taunt list, Target warning and Combat warning. Each box has its own list of lines (**Lines for Healer**), and it can show lines of the other roles, such as your DPS or how long your taunt lasts. New boxes are off until you turn them on. The boxes you use stay on with the lines you had, in the same place and size.
- Two lines moved to where the other roles have them: **An effect is off** and **Potion ready** are Alerts now, and **Time casting** is a line of the Rhythm box. If you had them on, they are on there.
- **An effect is off** stays up for 30 seconds, or until you cast it again.
- **Fights tab**: Name, Post, Keep and Delete for each fight, as in the other roles. Turn parts of the report off, or add the parts of the other roles, such as the DPS sheets. The last fight shows even when your settings don't keep it.
- The overheal part of a fight lists only the sets that gave something.
- The Healer test: Start turns the encounter log on for you. The list of your cards works as in the other roles (`/fheal cards`).
- An outline in your role's color around the boxes (All role toolsets or Places in the settings). Off until you turn it on.
- Keys for the guide and for putting boxes away, as in Tank Toolset.
- `/fheal debug` is gone. It was for testing.
- Needs one full game restart.

## 2026.12.24.03
- **Live numbers** is now called **Battle Box**, the same name in every role. Your settings for it are kept.
- **Same words in every role.** The box, tab, settings and test names now match Tank and DPS Toolset: Fights (was Fight summary), Alerts, Where are you as a healer?, Healer test. Nothing you set is lost.
- **All role toolsets**: with two or more role toolsets installed, a first settings box sets things for all of them at once. Shared boxes have a list with Tank, Healer and DPS to tick.
- **Same places in these roles**: the boxes that every role has can share their place and size.
- With Tank or DPS Toolset installed too, the boxes now show only while you play the healer, unless you turn off **Follow my group role**. If you turned that off yourself, it stays off.
- Your trackers run on the code all three roles share now. Your list is kept, and **Copy from** takes over the list of another role.
- `/fheal` a second time closes the window. `/fheal overview`, `setup`, `trackers` and `learn` open that tab. `/frole` opens the toolset of the role you have selected.

## 2026.12.24.02
- The Qualification test and its cards now run on the code Tank, Healer and DPS Toolset share in LibFury. Your cards and codes stay valid. The buttons under a card are in the same order in all three.
- With no boss, the toolset reads any enemy you aim at that you can attack, as DPS Toolset does. Before, the enemy had to be hostile already.
- The food line on the Setup tab no longer takes an experience scroll or drink for food. A new enchant on a weapon is noticed right away.
- **After a fight** is now a choice in every box that shows only in combat: hide right away, stay up 1 to 10 minutes, or stay until you close it. A box that stays up has a small X above it; `/fheal close` works too. A box with "Stay up after a fight" on is set to "Until I close it", so nothing changes until you change it.
- A box that stays up no longer blinks away for 3 seconds after your first fight. Boxes appear and hide right as a fight starts and ends.
- The window, Start here and the settings page now run on the frame Tank, Healer and DPS Toolset share in LibFury. `/fheal guide` a second time closes the page again.
- Every repeating check of the addon now runs on one game timer that Tank, Healer and DPS Toolset share, spread over frames, so several boxes no longer update in the same frame.

## 2026.12.24.01
- The test card window can be made taller and the copy text window resized by dragging an edge; the size is remembered.

## 2026.12.23.15
- **Live numbers**: a new small box with your healing as the fight goes: fight time, healing per second, the same with overheal, and the overheal share. Each line has its own switch, as a column or a strip (Healer Toolset settings > Live numbers).
- Your trackers: a trigger can also be an effect of yours from your last fight, on the enemy or on you, so a tracker can follow what sets off a passive.
- Your trackers: with no enemy to read, a tracker on the enemy now shows "-". It read your own effects instead, showed a red x and counted that time as down.

## 2026.12.23.14
- Settings: Reset places now also sits next to Move my boxes at the top of the page.

## 2026.12.23.13
- Reset places now also sits next to Move my boxes (Overview and Trackers tabs), and asks before it puts the boxes back.

## 2026.12.23.12
- The first places of the boxes on the right leave room for long lists, so a full What you keep up box no longer covers Your trackers. Boxes you already have stay where they are; Reset places uses the new spots.
- Your trackers: the "No trackers yet" line is shown in full.

## 2026.12.23.11
- README: the ZeniMax disclaimer the Add-On Terms ask for. Nothing changes in game.

## 2026.12.23.10
- Your trackers: each tracker can have a trigger, the skill you use to bring the effect up. Its icon and seconds left show next to the effect. Pick it on the Trackers tab.
- Your trackers: a new Narrow column layout with only icons and numbers (Healer Toolset settings > Your trackers > Look).
- Move my boxes: drag a box's corner to size it. The Size sliders still work.
- The boxes start at the sides instead of around the middle of the screen. Boxes you already have stay where they are; Reset places uses the new spots.
- Thanks to the healer whose feedback this came from.

## 2026.12.23.09
- Code tidy only: code this addon shared word for word with another Fury addon now lives once in LibFury. Needs LibFury 2026.12.23.11. Nothing changes in game.

## 2026.12.23.08
- Code tidy only: long lines wrapped and crammed lines opened up. Line breaks only; the compiled code is the same. Nothing changes in game.

## 2026.12.23.07
- Code cleanup, no change in behaviour: 20 deeply nested functions and 3 search loops were flattened into small named helpers (alerts, buff grid, keep-up box, trackers, fight facts, setup check, skill and set reading).

## 2026.12.23.06
- Nothing changes in game. The comments in the code were shortened and tidied; the longer explanations moved to docs/CODE-NOTES.md on GitHub.

## 2026.12.23.05
- The qualification test's verify-code maths, card trimming and clock text now come from LibFury, shared with the other role toolsets. Codes of old cards read as before (checked on 20,000 made-up cards). Needs LibFury 2026.12.23.07.

## 2026.12.23.04
- A death during a fight no longer reads as running dry: lowest magicka and stamina, time dry and the "Magicka at 0%" alert leave out the time you were dead.

## 2026.12.23.03
- Setup check, mundus line: the Divines bonus is read right on German, French, Spanish and Russian clients (a "9,1 %" was read as 91).

## 2026.12.23.02
- Set timers: your gear and skills are no longer read in full (about 7 ms) each time the box asks; the kept copy is used until bars or gear change.
- Group buffs, What to keep up, Trackers and Resources do no reading or drawing while they cannot show (Only in combat, other role, not grouped).
- The fight report no longer opens by itself while you are in the next fight or dead. It is saved as before.

## 2026.12.23.01
- Faster first minute after a login or /reloadui: the window is made ahead of time only when this character opened it in the last 7 days (needs LibFury 2026.12.23.03).

## 2026.12.22.04
- Shorter freeze when the world shows after a login: the boxes you have turned on are made one at a time right after the load instead of during it.

## 2026.12.22.03
- **Your trackers**: a new Trackers tab lists the effects the game showed in your last fight, on you, on the group or on the enemy. Tick one to track it (up to 12). Each tracker can show only when missing, count only yours, play a sound when it drops, or show only in combat. A new **Your trackers** box shows them in the fight (seconds left, a red x when missing, how many group members have a group effect), and the Fights tab lists each one's time up. `/fheal trackers` opens the tab.
- **Healing graph** at the top of the Fights tab: one bar per 5 seconds of raw healing, dips in gold, deaths as red lines. Point at a bar for its time and the skill that healed most. Fights saved before this build have no graph.
- A new file: restart the game once (a /reloadui is not enough).

## 2026.12.22.02
- **Synergies you take** (What you keep up, new switch): each synergy you take, with its 20 second wait before you can take the same one again and how many times you took it. The fight summary lists them too.
- **Look it up** (Setup check, English game): click a slotted skill or a worn set to open its page on ESO-Skillbook or ESO-Sets. The game asks before it opens your browser.

## 2026.12.22.01
- The Healer Toolset window can be made taller: drag its top or bottom edge, like the Tank Toolset window. It remembers the height.

## 2026.12.21.16
- Text ids now start with SI_ like the game's own (thanks to Baertram). Nothing you see changes. Needs LibFury 2026.12.21.30.

## 2026.12.21.15
- The jump icons to your other Fury addons now show in the title bar of the Healer Toolset window.

## 2026.12.21.14
- Start here: the Healer Toolset window no longer shows through behind the options.
- Enemy debuffs and Set timers are now the same boxes in every Fury role toolset; with more than one installed, each shows once (the toolset of your group role first).
- The warning for a heavy hit on you stays quiet while Tank Toolset's combat warning is on, so you get one warning. Heavy hits on group members still show.
- Setup check: Compare gear. Save your numbers, change gear, and see what went up or down.
- One check code: with cards in more than one role, "Your cards in every role" on the Test tab gives one code for all of them. The verify command of any Fury role toolset checks it and shows each role's part.
- Needs LibFury 2026.12.21.22.

## 2026.12.21.13
- Healer Qualification Card: a **Page 2** button shows everything the test fight recorded (casting, deaths, what you kept up, each skill, each group member, resources), and a **Keep** button holds a card: your 10 newest cards stay as before, plus up to 5 you mark with Keep. Cards earned before this build have no page 2. The card also shows the Armory Toolset build it was earned with.
- Test tab: with another Fury role toolset installed, "Your cards in every role" lists your newest card of each role with its level, date and check command. Needs LibFury 2026.12.21.17.

## 2026.12.21.12
- One fight, every side: with Tank Toolset or DPS Toolset installed, the Fights tab also shows what they saved about the same fight, and they show your healing and every death with its review.
- Characters: a new settings box. All characters share the settings (as before) or this character gets its own. Cards stay shared.
- A fight and a card remember which Armory Toolset build was loaded, when Armory Toolset is installed.
- Texts fixed: the guide and Learn no longer say a step "turns on" boxes, and they say "Fights tab" and /fheal fights where they said "fight summary" and /fheal fight.
- Needs LibFury 2026.12.21.16.

## 2026.12.21.11
- **With another Fury role toolset installed** (Tank, Healer, DPS): a row of role tabs sits on top of the window and switches between the toolsets' windows, and one switch on that row, "Follow my group role", makes every toolset show its boxes only while your group role is its role. With only this toolset installed nothing changes. Needs LibFury 2026.12.21.13.

## 2026.12.21.10
- **"Where are you as a healer?" no longer turns anything on.** Picking a step now only marks that step's switches with (suggested) in Start here, and every switch is your own click. Switches you already turned on stay as they are.
- Start here's first page no longer says "Nothing is turned on yet" when things are on.
- `/fheal options` and `/fheal config` open the settings, as in every Fury addon. Needs LibFury 2026.12.21.11.
- Fix: the window's title bar showed version 2026.12.21.08 in build .09.

## 2026.12.21.09
- One shape for all Fury role toolsets. The Healer Toolset window now has five tabs: Overview, Setup check, Fights, Test, Learn. The fight summary is the Fights tab (same content, Older and Newer at the bottom) and the Healer test is the Test tab. They no longer open as windows of their own.
- "Fight summary" is now called "Fights" everywhere. /fheal fights opens it (/fheal fight still works).
- Every box has the same When it shows switches: Only in combat, Only when my group role is Healer, and Stay up after a fight. Alerts, Group buffs and Enemy debuffs got Only in combat; all six boxes got Stay up after a fight.
- Setup check: new "Your gear" lines. Generic only: how many pieces can still be upgraded to gold, are under your level, or have no enchant or no trait.
- Keys under Controls > Keybindings > Fury's Healer Toolset: open or close the window, move my boxes, open the Healer test.

## 2026.12.21.08
- Encounter log switch: the log is turned on once when you enter a group dungeon or trial. If you turn it off yourself inside, it stays off until you leave. Before, it was turned on again every time a setting changed and after every loading screen.
- Heavy attack alerts: when the game gives no name for the group member being attacked, the alert says "coming at a group member" instead of leaving the name blank, and the same attack on two players gives two alerts.

## 2026.12.21.07
- The main window opens without a stutter the first time: it is made ahead of time while you stand idle after login. Needs LibFury 2026.12.21.05.

## 2026.12.21.06
- Lighter when not in a fight: Group alerts, Resources, Enemy debuffs and the window's "What you give" list now share one reading of your bars, gear and passives, and read them again only when one of those changed. Before, Group alerts and Resources each read everything every 10 seconds (about 7 ms each time, measured with ESO Profiler).

## 2026.12.21.05
- Smaller and faster to load: English texts load once (an English game read them twice before), the translator notes moved out of the addon to docs/lang-notes.txt on GitHub, and the language files use one table each. The language files are about a fifth smaller. Common words (Start here, Open settings, Clear, Select all and others) now come from LibFury, so they read the same in every Fury addon. English is unchanged; a few translated words changed to match the other addons.
- Code tidy (from Baertram's suggestions): fonts and the game language come from LibFury constants, action bar and trait numbers use the game's own constants, and the ESO theme for XML windows is one LibFury helper. Needs LibFury 2026.12.21.04. Needs a full game restart (new file lang/strings.lua).

## 2026.12.21.04
- **Before the pull** tile in Fury's Command Center (shared with Tank Toolset through LibFury): food or drink, mundus, empty skill and champion slots, only while you queue or are grouped in a dungeon or trial. Needs LibFury 2026.12.21.03.

## 2026.12.21.03
- Full code review, fixes: Healer test can't start in the middle of a fight or adopt a fight from before you pressed Start; Set timers no longer leak a global name; Enemy debuffs rereads your bars every 10 seconds at most; the Setup check page reads your skills once per 10 seconds instead of on every redraw; More facts are only gathered while the Fight summary is on; the alpha and walkthrough pop-ups stay answered across characters.

## 2026.12.21.02
- **More facts: one switch per line**, each in Healer Toolset settings > Fight summary > More facts and in its own Start here step.
- **New facts**: stacks of your stacking debuffs (time at each count), enemy armor taken off by the group's debuffs and enchants (against an instanced enemy's 18,200), and in Setup check your mundus stone's number with your Divines pieces.

## 2026.12.21.01
- **Learn: what healing guides agree on.** The outcomes guides share (heal ahead of the damage, renew on time, keep your effects up, reach everyone, never run dry, keep people alive first, and more), each with where the addon shows it. Where guides disagree (skills, gear, champion stars) the addon takes no side.
- **More facts (information only)**, a new switch in the Fight summary box: burst heal share, first up after the pull, Off Balance and your weapon enchants on the enemy, players reached per cast, your magicka when group health dropped fast, ultimate, and the healing-done effects on you at your biggest heals. Never judged, never part of the Healer test.
- **Shared fight reader.** Fight events and buff reads now come through LibFury, so when another Fury toolset reads the same facts the game sends them once. Needs LibFury 2026.12.21.01 and a full game restart.

## 2026.12.20.13
- **One place for healing (single pane of glass).** The Healer Toolset window has tabs: Overview, **Setup check** and **Learn**. Outcomes, not recipes: nothing names a skill, set or champion star you should use.
- **Setup check**: kinds of healing on your bars, what your setup gives the group, the buffs in your Group buffs box that nothing of yours gives, your numbers, what your slotted champion stars do for the heals on your bars, ready to go (food, mundus, gear, weapon charge, empty slots, unspent points), and what only works from one bar. Check again and Copy as text.
- **Learn**: the growth path (Starting out, Dungeons, Trials) with the outcome each aims for, and six Why cards.
- **Group buffs**: seconds left in each cell, a red x for missing, a grey - out of range, and **Only who is missing something**.
- **Enemy debuffs** (new box): the boss and your target, with their names and the seconds left on each debuff; a red x for a debuff of yours that is missing.
- **Set timers** (new box): ready or the seconds left for each set you wear with a cooldown.
- **What you keep up**: optional lapse warning, casting rhythm (skills per minute, light attacks between) and potion-ready lines.
- **Fight summary**: raw healing per second, active time, dips, light attacks between skills, back bar time, healing by skill with the longest gap, your group buffs on each player during the boss, and time with your main resource full.
- **Encounter log in dungeons and trials** switch (Fight summary settings).
- The three steps turn on the new parts too: lapse warning (Starting out), enemy debuffs and casting (Dungeons), set timers and potion (Trials).

## 2026.12.20.12
- **Class passives count**: What you keep up and the window now also read the class passives you bought (your class, subclass and class mastery lines) for buffs they give your group and debuffs they put on enemies, like the Arcanist's Minor Evasion and Major Force. Every class, every game language.
- Channeled heals (like Remedy Cascade) no longer show as a heal over time to keep up: they heal only while you hold them.

## 2026.12.20.11
- **Every game language**: What you keep up, the group buff grid, the Horn box's Major Force line and the Spell Power Cure and Maligalig's Maelstrom trackers now read your game client's own names, so they work in German, French, Spanish, Russian, Japanese and Chinese, not only English.
- The Alpha test note's button opens the comments on the ESOUI page.

## 2026.12.20.10
- **Alpha test note**: the first time the Healer Toolset window opens, a short note says the addon is still under development and asks healers for feedback, with a button to the comments. Start here follows.

## 2026.12.20.09
- Healer Toolset window: wider, so Start here and Healer test no longer overlap in the title bar.
- Healing Done in Your stats now shows the character sheet's percent (it read 0).

## 2026.12.20.08
- **Heavy-hit sound picker**: choose which game sound plays with heavy-hit warnings, with a Test button to hear it (Alerts box and Start here).

## 2026.12.20.07
- **The Healer Toolset window** (/fheal, the Command Center icon), like Tank Toolset's tank page: your group role and step, your stats (max magicka and stamina, recovery, spell damage, healing done), what your bars and gear give right now, which parts are on, your last fight and your last Healer card. Start here, the settings gear and the Healer test are in the title bar; Fight summary, My cards and Move my boxes at the bottom. Start here opens over it the first time.
- /fheal start opens Start here.

## 2026.12.20.06
- **Only when my group role is Healer** for the Alerts, What you keep up, Group buffs and Horn boxes, and for keeping fights in the fight summary. In Start here too (marked suggested).

## 2026.12.20.05
- **Start here is now a walkthrough in its own window**: one part per step (where you are as a healer, alerts, heavy hits, what you keep up, overheal, group buffs, horn, fight summary, placing your boxes, the Healer test), with the real switches in it. Nothing sends you to the settings. The old one-page explanation is "What each part does" (last step, or /fheal guide).

## 2026.12.20.04
- The Resources box is now the Horn box: magicka, stamina and ultimate bars removed (the game already shows them). It shows your War Horn and someone else's Major Force, and hides when neither applies.

## 2026.12.20.03
- **First build.** Three steps (Starting out, Dungeons, Trials) that turn on the right boxes. Alerts (heavy hits on you or group members, low health, cleanse, dead, running dry, buff about to drop, out of heal range). What you keep up (heals over time, group buffs, boss debuffs, synergies, set effects) with overheal trackers for Ink-Scribe's Verve, Spell Power Cure, Maligalig's Maelstrom and Enlivening Overflow. Group buff grid. Horn box (War Horn and Major Force). Fight summary with death review. 10 minute Healer test with a Healer Qualification Card, verify code and Copy for Discord. English plus German, French, Spanish, Russian, Japanese and Chinese.

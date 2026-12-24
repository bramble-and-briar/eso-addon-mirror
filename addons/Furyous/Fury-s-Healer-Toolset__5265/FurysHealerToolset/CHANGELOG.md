# Fury's Healer Toolset changelog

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

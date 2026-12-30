# Fury's DPS Toolset changelog

## 2026.12.28.04
- A kept fight now also holds every cast one by one: when, how much time was lost before it, the light attack before it and what the rotation bar asked for. It is for finding out where the time goes; the windows don't show it yet.
- Size: about 40 letters more for each cast of a kept fight, 600 casts at most. Nothing new is read from the game.
- Needs LibFury 2026.12.28.23 or newer.

## 2026.12.28.03
- Fixed: critical damage read 50% too low in Setup check, the fight sheet and What to fix, because the game's own number leaves out the 50% every character has. So the warning for going over the 125% cap came far too late. Fights you kept before show the right number too.
- New lines to pick in Battle HUD: penetration, crit damage and more in the Meter, and new ones in most other boxes.
- Needs LibFury 2026.12.28.21 or newer. **Restart the game once after this update.**

## 2026.12.28.02
- **Restart the game once after this update** (a reload of the UI is not enough): there is a new file.
- New: the **Rotation bar**, your own skills in the order they are due, with the key on each. Turn it on in the settings or in Battle HUD, and open My skills with /fdps rotation.
- **What to fix** has a new part, "What your skills did": damage per cast, casts and share for each of your skills, and the light attacks that hit nothing and why. My skills shows the same damage per cast.
- Size: the rotation bar's settings are saved with yours, and a kept fight also keeps the damage per skill. While fights are kept, five more of the fight's events are read.
- Needs LibFury 2026.12.28.04 or newer.

## 2026.12.28.01
- Fixed: with "Keep fights" on and no box shown, a kept fight had no charges part (Crux, Molten Whip and the like). It has it now.

## 2026.12.27.07
- DPS Toolset is now in beta. It is still being worked on, and feedback from damage dealers is still welcome in the comments.

## 2026.12.27.06
- Tidied up the code: long files and functions are split by job. Nothing you see or do changes.

## 2026.12.27.05
- The skill that starts a fight now counts. A skill pressed just before combat began (your opener) was left out of the skill counts, the charges lines and the fight sheet. It is not held against you as a missed weave. Needs LibFury 2026.12.27.06 or newer.
- Fixed: **What to fix** listed "casting 90%, aim 90%" as a fault. A share that rounds to the aim now meets it.
- Fixed: with two weapon enchants on one bar (dual wield), **What to fix** named both lines only by the bar. Each line now names its enchant.
- Fight sheet: a column is now as wide as its heading in every language, and a name that is cut off with "..." shows whole when you hover over it.

## 2026.12.27.04
- A cast the game stopped before it went off (a stagger, a stun, an interrupt) is no longer counted as a skill. The fight sheet shows these on their own line, "Skills interrupted", and its hover text names the skills. Needs LibFury 2026.12.27.05 or newer.

## 2026.12.27.03
- Fixed: the "Explain" button on the fight sheet gave an error instead of opening its window.

## 2026.12.27.02
- The two fight sheets (Skill timings, Damage and stats) now have every second row shaded, so a skill's name is easy to follow across to its numbers.

## 2026.12.27.01
- **What to fix** now covers charges: how often Fatecarver, Tentacular Dread or Molten Whip went off below full Crux or Seething Fury, with how many each time and about how much damage that cost. Also Bound Armaments and Grim Focus: charges that ran out, and time spent full. Only shows when one of these skills is on your bars.
- **What you keep up** has a new line, **Charges** ("Crux 2 / 3"). It starts unticked.
- Needs LibFury 2026.12.27.01.

## 2026.12.26.02
- **Watch the intro video** is on the first and the last step of Start here. It opens the video in your browser, and the game asks first.

## 2026.12.26.01
- **The numbers stop when the boss dies.** Adds that keep you in combat after that are no longer part of the boss's fight: not its length, not your damage, casts or uptimes. When the boss comes back or another boss joins, the same fight goes on. Needs LibFury 2026.12.26.06 or newer; with an older one everything counts as before.
- Fights saved before this version keep their old numbers.

## 2026.12.25.04
- **Skills count when they go off,** not with every press. Pressing a skill again while it waited for the one before it added casts. Skills a minute, missed light attacks, time between skills, early recasts and what you keep up now go by real casts.
- Fights and cards saved before this version keep their old numbers.

## 2026.12.25.03
- The title bar, new test cards and saved fights show the right version again. They said 2026.12.24.05.

## 2026.12.25.02
- **New Start here guide.** Seven short steps in plain words, about 2 minutes: where you play, the boxes that tell you when to act, the boxes for a quick look, your fights, the test, and a list of what you turned on. It was 14 steps long.
- Every switch and button has a small line under it that says what it does. **See them and place them** shows your boxes right from the step where you turned them on, and brings you back to that step. So does the Fights tab, the test and My cards.
- Tank, Healer and DPS Toolset now have the same seven steps.
- **Heavy attack build** is on the second step.

## 2026.12.25.01
- **Fired by themselves** (Sheet 2 and Copy as text) now lists your sets and status effects too, not only weapon enchants. A set with a cooldown in its text also shows how often it could have fired.
- The Poisoned status effect is no longer counted or marked as a weapon enchant.
- **Finisher**: found in every game language, and a heal or shield for someone under half health is no longer taken for one. That line, the alert and the test go by the right skill now.
- **Compare gear**: penetration past the enemy's armor no longer turns green.
- Sheet 2 grows when its lists are long, so the last rows no longer slide under the buttons.
- Size: the set and status effect counts are new.

## 2026.12.24.05
- Tidier code, nothing you see changes: long lines are wrapped.

## 2026.12.24.04
- **Every box works in every role.** DPS Toolset now has all 13 boxes of the role toolsets: the ones you know, plus Group buffs, Resources and horn, Meter, Taunt list, Target warning and Combat warning. Each box has its own list of lines (**Lines for Damage**), and it can show lines of the other roles, such as your healing or your block. New boxes are off until you turn them on. The boxes you use stay on with the lines you had, in the same place and size.
- The bars in What you keep up and Rhythm are gone: the number itself is green at its aim and orange under it, as in the other roles.
- **Fights tab**: turn parts of the report off, or add the parts of the other roles. Up to 50 fights stay for good with **Keep** (was 20). The last fight shows even when your settings don't keep it.
- Running dry looks only at the bigger of your two pools.
- The list of your cards works as in the other roles (`/fdps cards`).
- An outline in your role's color around the boxes (All role toolsets or Places in the settings). Off until you turn it on.
- Keys for the guide and for putting boxes away, as in Tank Toolset.
- Needs one full game restart.

## 2026.12.24.03
- **Battle Box**, as in Tank and Healer Toolset: the fight you are in, with fight time, DPS and boss DPS. Each line has its own switch, as a column or a strip. Off until you turn it on.
- **Your trackers**, as in Healer Toolset: pick effects from your last fight on the new **Trackers** tab (on you, on the group, on the enemy), and each gets a row in its own box with the seconds left. Up to 12. Their uptime shows on the Fights tab. Off until you turn it on.
- **Same words in every role.** The box, tab, settings and test names now match Tank and Healer Toolset: Fights, Places, Set timers, Uptime, Where are you as a DPS? Nothing you set is lost.
- **All role toolsets**: with two or more role toolsets installed, a first settings box sets things for all of them at once. Shared boxes have a list with Tank, Healer and DPS to tick.
- **Same places in these roles**: the boxes that every role has can share their place and size.
- **Reset places** now puts the boxes in the spot the same boxes have in Tank and Healer Toolset. Boxes you placed stay where they are.
- With Tank or Healer Toolset installed too, the boxes now show only while you play damage, unless you turn off **Follow my group role**. If you turned that off yourself, it stays off.
- `/fdps` a second time closes the window. `/fdps overview`, `setup`, `trackers` and `learn` open that tab. `/frole` opens the toolset of the role you have selected.
- Size: the Battle Box and Your trackers are two new boxes, the trackers with their own tab.

## 2026.12.24.02
- The Qualification test and its cards now run on the code Tank, Healer and DPS Toolset share in LibFury. Your cards and codes stay valid. The buttons under a card are in the same order in all three.
- A new enchant on a weapon is noticed right away. The finisher alert goes away when you no longer aim at an enemy.
- **After a fight** is now a choice in every box that shows only in combat: hide right away, stay up 1 to 10 minutes, or stay until you close it. A box that stays up has a small X above it; `/fdps close` works too. A box with "Stay up after a fight" on is set to "Until I close it", so nothing changes until you change it.
- The window, Start here and the settings page now run on the frame Tank, Healer and DPS Toolset share in LibFury. `/fdps guide` a second time closes the page again.
- Every repeating check of the addon now runs on one game timer that Tank, Healer and DPS Toolset share, spread over frames, so several boxes no longer update in the same frame.

## 2026.12.24.01
- The test card and explain windows can be made taller and the copy text window resized by dragging an edge; the size is remembered.

## 2026.12.23.12
- Settings: Reset places now also sits next to Move my boxes at the top of the page.

## 2026.12.23.11
- Reset places now also sits next to Move my boxes (Overview tab), and asks before it puts the boxes back.

## 2026.12.23.10
- README: the ZeniMax disclaimer the Add-On Terms ask for. Nothing changes in game.

## 2026.12.23.09
- Code tidy only: code this addon shared word for word with another Fury addon now lives once in LibFury. Needs LibFury 2026.12.23.11. Nothing changes in game.

## 2026.12.23.08
- Code tidy only: long lines wrapped and crammed lines opened up. Line breaks only; the compiled code is the same. Nothing changes in game.

## 2026.12.23.07
- Code tidy only: one helper renamed so no two helpers in a file share a name. Nothing changes in game.

## 2026.12.23.06
- Nothing changes in game. Seven functions that nested four to six levels deep were untangled, and the two checks that looked through each step's switch list now look the switch up directly.

## 2026.12.23.05
- Nothing changes in game. The comments in the code were shortened and tidied; the longer explanations moved to docs/CODE-NOTES.md on GitHub.

## 2026.12.23.04
- The qualification test's verify-code maths, card trimming and clock text now come from LibFury, shared with the other role toolsets. Codes of old cards read as before (checked on 20,000 made-up cards). Needs LibFury 2026.12.23.07.

## 2026.12.23.03
- A death during a fight no longer reads as running dry: the lowest resource value is not taken while you are dead and the running dry alert stays away.

## 2026.12.23.02
- The pull: your bars and enchants are no longer read again in the frame combat starts; the kept copy is used until bars or gear change.
- Setup check and saved fights: an experience scroll or drink no longer shows as your food (needs LibFury 2026.12.23.04).

## 2026.12.23.01
- Faster first minute after a login or /reloadui: the window and the report sheets are made ahead of time only when this character opened them in the last 7 days (needs LibFury 2026.12.23.03).

## 2026.12.22.02
- Shorter freeze when the world shows after a login: the boxes you have turned on are made one at a time right after the load instead of during it.

## 2026.12.22.01
- The DPS Toolset window can be made taller: drag its top or bottom edge, like the Tank Toolset window. It remembers the height.

## 2026.12.21.14
- Text ids now start with SI_ like the game's own (thanks to Baertram). Nothing you see changes. Needs LibFury 2026.12.21.30.

## 2026.12.21.13
- Text ids now start with SI_, like the game's own (thanks to Baertram). Nothing you see changes.

## 2026.12.21.12
- Texts were tried in a LibFury table; replaced by 2026.12.21.13.

## 2026.12.21.11
- Alpha test: a one-time note the first time the window opens. The addon is still under development and needs feedback from damage dealers; a button opens the comments.

## 2026.12.21.10
- DPS test: when you leave combat and no fight was recorded (only light attacks), the test stops itself after 5 seconds.
- Decimals use the decimal mark of your game language (12.5 in English, 12,5 in German).

## 2026.12.21.09
- The jump icons to your other Fury addons now show in the title bar of the DPS Toolset window.
- Enemy debuffs and Set timers with "Only in combat" on now show in a fight even when no other part of DPS Toolset is on.

## 2026.12.21.08
- Test tab: says plainly that only the trial practice dummy counts (Target Iron Atronach, Trial, 21 million health).

## 2026.12.21.07
- New switch "Count only damage on bosses" (DPS Toolset settings > Fights, and Start here): in a fight with a boss, every number counts only your damage on bosses.
- Start here: the DPS Toolset window no longer shows through behind the options.
- New boxes: Enemy debuffs (the boss and your target, with the seconds left) and Set timers (your sets that have a cooldown). The same boxes as in Fury's other role toolsets; with more than one installed, each shows once.
- Setup check: Compare gear. Save your numbers, change gear, and see what went up or down.
- One check code: with cards in more than one role, "Your cards in every role" on the Test tab gives one code for all of them. The verify command of any Fury role toolset checks it and shows each role's part.
- Needs LibFury 2026.12.21.22.

## 2026.12.21.06
- Cards: a Keep button on the card. Your 10 newest cards stay as before, plus up to 5 you mark with Keep. The card also shows the Armory Toolset build it was earned with.
- Test tab: with another Fury role toolset installed, "Your cards in every role" lists your newest card of each role with its level, date and check command. Needs LibFury 2026.12.21.17.

## 2026.12.21.05
- One fight, every side: with Tank Toolset or Healer Toolset installed, the Fights tab also shows what they saved about the same fight (a damage dealer who dies sees the healer's death review), and they show your six lines.
- Characters: a new settings box. All characters share the settings (as before) or this character gets its own. Cards stay shared.
- A fight and a card remember which Armory Toolset build was loaded, when Armory Toolset is installed.
- Needs LibFury 2026.12.21.16.

## 2026.12.21.04
- **With another Fury role toolset installed** (Tank, Healer, DPS): a row of role tabs sits on top of the window and switches between the toolsets' windows, and one switch on that row, "Follow my group role", makes every toolset show its boxes only while your group role is its role. With only this toolset installed nothing changes. Needs LibFury 2026.12.21.13.

## 2026.12.21.03
- **"Where are you?" no longer turns anything on.** Picking a step now only marks that step's switches with (suggested) in Start here, and every switch is your own click.
- `/fdps options` and `/fdps config` open the settings, as in every Fury addon. Needs LibFury 2026.12.21.11.

## 2026.12.21.02
- **Fights: a graph of your damage over the fight.** Bars are your damage per second in each stretch of the fight, the line is your DPS up to that moment. Fights from before this build have no graph.
- **Fights: Keep, Name, Post, Delete.** Keep holds a fight until you delete it (up to 20), on top of the newest 10. Name gives it a name of your own. Post puts a one-line summary in your chat box (group chat in a group); nothing is sent until you press Enter. Delete asks first.

## 2026.12.21.01
- First build. Boxes: Rhythm, What you keep up, Alerts. Saved fights with six play lines and What to fix. Two sheets (Skill timings, Damage and stats) with a note behind every heading and Explain this sheet. DPS test on the trial dummy with levels Basic, Advanced and Expert and a DPS Qualification Card with a check code. Setup check, Learn, Start here, keybinds. Seven languages. Needs LibFury 2026.12.21.08.

# Fury's DPS Toolset changelog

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

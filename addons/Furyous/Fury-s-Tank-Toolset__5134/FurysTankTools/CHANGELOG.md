# Fury's Tank Toolset changelog

## 2027.01.01.03
- Two texts said the boxes and the taunt sound are set in the settings. They are in Battle HUD: the line on top of the settings page and the taunt sound line in "What each part does" say so now.
- Size: no code.

## 2027.01.01.02
- The manifest asks for the same LibFury as before (2026.12.30.10). The last version asked for a newer one by mistake. Nothing you see changes. A reload of the UI is enough.

## 2027.01.01.01
- "What each part does": the first lines now send you to Start here and to Battle HUD (/ftank hud) for the boxes. They still said every feature has its own box on the settings page.
- Removed texts of two guide steps that are no longer shown. A reload of the UI is enough.

## 2026.12.30.10
- **Start here: opening a fight by itself is no longer suggested**, and the Starting out kit no longer turns it on. The switch "Open the fight when it ends" is still there, and if you have it on it stays on.
- **Start here: new step "Share with your group"**, with the reasons why sharing your fight numbers is good. The switch is suggested and stays off until you click it.
- Needs LibFury 2026.12.30.10.

## 2026.12.30.09
- **The Qualification Card is the same card in all three role toolsets now.** Tank's card looks as it did; its window moved into LibFury so the Healer and DPS Toolset can show it too. The two page buttons read "Page 1" and "Page 2" (they were "1 Card" and "2 Stats"). Nothing on the card or on the stats page changed.
- Needs LibFury 2026.12.30.08.

## 2026.12.30.07
- **One color rule for how long something was up**, the same on every page of the Tank, Healer and DPS Toolset: green from 90% of the time, yellow from 70%, red under that.
- Setup check: an effect that was up under 70% of your last fight is red now (yellow used to go down to 50%). The Tank test keeps its own pass marks.
- Needs LibFury 2026.12.30.06.

## 2026.12.30.06
- **Tank test: results so far.** Stop the test, or fail it, and the Test tab shows your taunt uptime, each buff, debuff and synergy with its percent, and the level those numbers would give. A test that ends early still gives no card.
- Needs LibFury 2026.12.30.05.

## 2026.12.30.05
- **Same look as the Healer and DPS Toolset.** A fight on the Fights tab now comes in the same order in all three: What to fix, Your numbers, what you kept up, the graph, Deaths, Resources, Your skills, then the tank's own parts.
- "Your deaths" is "Deaths" and "Taunts and skills" is "Your skills", the same names as in the other two. The parts you ticked stay ticked.
- "What each part does": the headings no longer carry leftover numbers.
- Needs LibFury 2026.12.30.04.

## 2026.12.30.04
- Tidied up the code: the rule for Lucent Echoes is now in LibFury, shared with the Healer test. The Tank test counts as in 2026.12.30.03.
- Needs LibFury 2026.12.30.02.

## 2026.12.30.03
- **Tank test**: Lucent Echoes (Perfected too) now counts, for the time you are above 50% health. It raises your group's Critical Damage and Critical Healing but never your own, so there is no buff on you and the test never saw it. At 50% health or less it only protects you, so that time does not count.
- When you wear it on one bar only, it counts while you hold that bar.
- The Test tab says so when you wear it. English game text only, like the other group buffs in the test.

## 2026.12.30.02
- Tidied up the code: the check for buffs that only you get is now in LibFury, shared with the Healer test. The Tank test counts as in 2026.12.30.01.
- Needs LibFury 2026.12.30.01.

## 2026.12.30.01
- **Tank test**: a buff that only you get no longer counts, as the card always said. Revealing Flare and its morphs gave credit for Major Protection when another skill on your bars, or a set you wear, gives that buff to the group.
- The same goes for every Major or Minor buff that a skill or set gives only to you, also when the same skill helps your group in another way: Major Protection from Hearth and Home, Minor Protection from Runic Defense, Major Mending from Igneous Shield.
- When you use both, one for the group and one for you alone, the buff counts from each cast of the group skill, for as long as that skill lasts.
- Cards you already earned stay as they are.
- Needs LibFury 2026.12.28.04.

## 2026.12.28.01
- Texts only: the addon page and the READMEs now say that the Setup check counts Protection, Aegis and the 10% every character has. The notes of 2026.12.27.04 now say that it needs one full game restart.

## 2026.12.27.06
- **Damage you take** and the meter now match how the game works out a hit. Every reduction multiplies; before, Major/Minor Protection and your champion stars were added together, which showed a little too much mitigation.
- Now counted too: Major/Minor Aegis, and the 10% less damage that every character takes. The line under the numbers names each part. Aegis works against the monsters of dungeons, trials and arenas only.
- Your numbers will change. Example, at the resistance cap with both Protections, both Aegis, Preparation and Hardy: a 100,000 hit you don't block showed 36,500 and now shows 29,000.
- "If base only" in the fight numbers uses the same math, for new fights.
- Needs LibFury 2026.12.27.13.

## 2026.12.27.05
- Fixed: on the Qualification Card, the "2 Stats" button sat too low and the gold line on the left was higher than the one on the right (since 2026.12.27.04).

## 2026.12.27.04
- **Restart the game once after this update** (a reload of the UI is not enough): there is a new file, and the game only finds new files when it starts.
- Tidied up the code: long files and functions are split by job. Nothing you see or do changes.

## 2026.12.27.03
- Fights tab, "Damage by attack": a hit that your damage shield soaked whole is now counted as a hit (blocked or not) with 0 damage. Before, such hits were left out, so the list showed fewer hits than the "hits blocked" line above it.

## 2026.12.27.02
- **Damage you take** on the Setup page now counts skills that cut damage taken for each Crux you hold, such as Runic Jolt and its morphs (2% per Crux while slotted, up to 6%). Each is its own multiplier on top of Protection and champion stars. A new line under the numbers names them with their value right now. "If base only" in the fight numbers counts it too. English game only for now.
- Needs LibFury 2026.12.27.03.

## 2026.12.27.01
- **What to fix** now covers Crux: how often a skill that spends Crux (Runespite Ward, Unbreakable Fate and the like) went off below 3, with how many each time, and how much Crux you held on average. Molten Whip, Bound Armaments and Grim Focus are read the same way. Only shows when one of these skills is on your bars.
- **What you keep up** has a new line, **Charges** ("Crux 2 / 3"). It starts unticked.
- Needs LibFury 2026.12.27.01.

## 2026.12.26.01
- **Enemy debuffs for each boss.** In a fight with two or more bosses, the Fights tab lists the debuffs under each boss. A boss counts from the moment it first loses health, while it is alive and there. **What to fix** names the boss too. Before, only the first living boss was read. Bosses with the same name get a number.
- Fights with one boss, and fights you kept before, look the same as they did.
- **Hits blocked** counts the right hits, with LibFury 2026.12.26.07: also a blocked hit that your shields soaked up whole, and no attacks you have never blocked.

## 2026.12.25.03
- A trash fight next to a boss that only stands there no longer says "Wipe or reset". With LibFury 2026.12.25.09 a boss that joins your trash gets a fight of its own.

## 2026.12.25.02
- **Casts count when the skill goes off,** not with every press. Pressing a skill again while it waited for the one before it could add a cast. This goes for the casts of a fight, the synergies you gave and page 2 of the test card.
- Fights and cards saved before this version keep their old numbers.

## 2026.12.25.01
- **New Start here guide.** Seven short steps in plain words, about 2 minutes: where you play, the boxes that tell you when to act, the boxes for a quick look, your fights, the test, and a list of what you turned on. It was 17 steps long.
- Every switch and button has a small line under it that says what it does. **See them and place them** shows your boxes right from the step where you turned them on, and brings you back to that step. So does the Fights tab, the test and My cards.
- Tank, Healer and DPS Toolset now have the same seven steps.
- **Watch the intro video** is on the first and the last step.
- Size: the texts of the new guide in 7 languages.

## 2026.12.24.06
- **What to fix** on the Fights tab also names the debuffs you put up yourself when they were up for less than 70% of the fight, as Healer and DPS Toolset do. Off Balance is left out, because the game does not let it stay up longer. Fights saved before this version don't know whose debuff it was.
- Taunts: **Dropped** counts the same drops as the list under it. A short drop could be in the list while the count said 0.

## 2026.12.24.05
- **Every box works in every role.** Tank Toolset now has all 13 boxes of the role toolsets: the ones you know, plus Alerts, What you keep up, Group buffs, Resources and horn, and Rhythm. Each box has its own list of lines (**Lines for Tank**), and it can show lines of the other roles, such as your healing or your DPS. New boxes are off until you turn them on. The boxes you use stay on with the lines you had, in the same place and size.
- **Same names in every role**: the crosshair warning is now **Target warning** and the Tank meter is **Meter**.
- **The Timers box became two boxes**: Enemy debuffs and Set timers. The area taunt line moved to the Taunt list, the synergy line to What you keep up. If you had them on, they are on there.
- **One window**: `/ftank` opens the same window as `/fheal` and `/fdps`: Overview, Setup check, Fights, Test, Trackers and Learn. Your numbers, the caps, effective health, block sustain, champion stars and Compare gear are on the Setup check.
- **Fights tab**: What to fix comes first, then your numbers, enemy debuffs, taunts, the graph, hits on you, deaths, healers, resources, skills, stuns, your sets and group buffs. Turn parts off, or add the parts of the other roles. The fights you saved, your last boss fight and your last few fights are all still there. Up to 50 stay for good with **Keep**.
- New switches as in the other roles: open the fight when it ends, and the encounter log in dungeons and trials.
- The Tank test is a tab in the window. Start turns the encounter log on for you and asks you to leave combat first. Your cards and codes stay valid.
- Compare gear is saved for each character. A resistance past the cap no longer counts as better.
- Major and Minor Protection now count in every game language, and so do the Major and Minor buffs on your group. Before, that worked only in the English game.
- An outline in your role's color around the boxes (All role toolsets or Places in the settings). Off until you turn it on.
- Keys for the window, the guide, Move my boxes, the test, and putting boxes away are the same five in all three toolsets.
- `/ftank debug`, `/ftank missdebug` and `/ftank pageinfo` are gone. They were for testing.
- Needs one full game restart.

## 2026.12.24.04
- **Your trackers**, as in Healer Toolset: pick effects from your last fight on the new **Trackers** tab (on you, on the group, on the enemy), and each gets a row in its own box with the seconds left. Up to 12, each with its own options and a trigger skill if you want one. Their uptime shows on the Fights tab. Off until you turn it on.
- **Same words in every role.** The box, tab, settings and test names now match Healer and DPS Toolset: Tank test (was Qualification test), Fights (was Tank page and fights), Places (was Place on screen), Enemy debuffs, What you kept up, Your numbers, Start the test. Nothing you set is lost.
- **All role toolsets**: with two or more role toolsets installed, a first settings box sets things for all of them at once. Shared boxes have a list with Tank, Healer and DPS to tick.
- **Same places in these roles**: the Battle Box, the Timers box and Your trackers can share their place and size with the other roles.
- **Reset places** now puts the Battle Box, the Timers box and Your trackers in the spot the same boxes have in Healer and DPS Toolset, and the taunt list on the right. Boxes you placed stay where they are.
- With Healer or DPS Toolset installed too, the boxes now show only while you play the tank, unless you turn off **Follow my group role**. If you turned that off yourself, it stays off.
- `/frole` opens the toolset of the role you have selected. `/ftank` is always this one.
- Settings: a **Where are you as a tank?** box. Learn: a growth path in three steps.
- Size: Your trackers is a new box with its own tab.

## 2026.12.24.03
- The Qualification cards and their codes now run on the code Tank, Healer and DPS Toolset share in LibFury. Your cards and codes stay valid. The small box of a running test hides over the map, inventory and settings.
- Your gear, bars and champion stars are read by LibFury, once for all three role toolsets. The fight details count a set the way the other lists do: body and jewelry plus the better bar.
- LibFoodDrinkBuff is no longer needed. If no other addon of yours uses it, you can remove it.
- Effects on you, the boss and your group are read by LibFury, one read for every part of the addon (less work in a fight).
- Every part of the addon now uses the same fight: it starts when your combat starts (before, some parts started up to half a second later) and ends 3 seconds after you leave combat. A short break no longer splits a fight or cuts it short. Fights you kept before still open.
- **After a fight** is now a choice in each box instead of one setting for the meter and the Battle Box together, and the Timers box has it too: hide right away, stay up 1 to 10 minutes, or stay until you close it. What you had picked is kept.
- "Move my windows" is now called **Move my boxes**, as in Healer and DPS Toolset. **Reset places** sits next to it and asks before it puts the boxes back.
- The window, Start here and the settings page now run on the frame Tank, Healer and DPS Toolset share in LibFury.
- "This character only": a card you delete stays deleted. Before, it could come back from that character's older copy of the list.
- Every repeating check of the addon now runs on one game timer that Tank, Healer and DPS Toolset share, spread over frames, so several boxes no longer update in the same frame.

## 2026.12.24.02
- Fixed: a Qualification test card opens again and its Keep button works (a lost function stopped the card window from opening since 2026.12.23.05). One unused function removed.

## 2026.12.24.01
- The copy text window can be resized by dragging an edge; the size is remembered.

## 2026.12.23.11
- README: the ZeniMax disclaimer the Add-On Terms ask for. Nothing changes in game.

## 2026.12.23.10
- Move my windows: drag the corner of the crosshair icon, the meter, the Battle Box, the Timers box or the combat warning to size it. The Size sliders still work.

## 2026.12.23.09
- Code tidy only: long lines wrapped and crammed lines opened up. Line breaks only; the compiled code is the same. Nothing changes in game.

## 2026.12.23.08
- Nothing changes in game. Fourteen functions that nested four to six levels deep were untangled (the taunt list, fight details, the champion star reader, the qualification card), and the two checks that looked through each step's switch list now look the switch up directly.

## 2026.12.23.07
- Nothing changes in game. The comments in the code were shortened and tidied; the longer explanations moved to docs/CODE-NOTES.md on GitHub.

## 2026.12.23.06
- Crosshair warning: its 200 ms check now runs only while you look at a living enemy. Before it ran the whole time the warning was switched on.

## 2026.12.23.05
- The qualification test's verify-code maths, card trimming and clock text now come from LibFury, shared with the other role toolsets. Codes of old cards read as before (checked on 20,000 made-up cards). Needs LibFury 2026.12.23.07.

## 2026.12.23.04
- Qualification cards are shared by all your characters, also for a character set to This character only. Cards such a character earned are added to the shared list at its next login, and going back to All characters no longer deletes them.

## 2026.12.23.03
- Champion stars are found by their id, so the defensive stars count on German, French, Spanish, Russian, Japanese and Chinese clients too. They were looked up by English name, so in other languages Damage you take, effective health, Mitigation and the card left them out.
- Star percentages written with a decimal comma are read right.

## 2026.12.23.02
- Timers box: a row is only placed, written and painted again when what it shows changed (it was all redone ten times a second), and it no longer makes new tables on every tick.
- A failed test no longer opens its window (and takes the mouse) while you are still in the fight. The alert and chat line say why; the window opens when the fight is over.
- Page: the check whether a number fits its column is right at any UI scale and on 1440p and 4K screens.

## 2026.12.23.01
- Faster first minute after a login or /reloadui: the page and its labels are made ahead of time only when this character opened the page in the last 7 days (needs LibFury 2026.12.23.03). Before, they were made after every login on every character, also with every feature off.

## 2026.12.22.03
- Shorter freeze when the world shows after a login: the crosshair icon, meter, taunt list and Battle Box are made one at a time right after the load instead of during it.

## 2026.12.22.02
- Smoother first seconds after a login or /reloadui: the page's labels made ahead of time are made 10 at a time instead of 30.

## 2026.12.22.01
- **Before the pull, tank lines:** while your group role is Tank, the Before the pull tile in Fury's Command Center also says "No taunt skill on your bars" and "No Crusher enchantment on your weapons". The taunt line uses the taunt skills the taunt list has seen land for you (saved by skill, so it works in every language), so it says nothing until you have taunted with the taunt list on.

## 2026.12.21.15
- Text ids now start with SI_ like the game's own (thanks to Baertram). Nothing you see changes. Needs LibFury 2026.12.21.30.

## 2026.12.21.14
- Big numbers use the grouping mark of your game language (12,345 in English, 12.345 in German).

## 2026.12.21.13
- Decimals use the decimal mark of your game language (12.5 in English, 12,5 in German).

## 2026.12.21.12
- Timers box: the parts are now headed Enemy debuffs and Set timers, the names every Fury role toolset uses. While this box shows them, the other role toolsets' boxes of the same name stay away.
- While the combat warning is on, Healer Toolset's warning for a heavy hit on you stays quiet, so you get one warning.
- One check code: with cards in more than one role, "Your cards in every role" on the Test tab gives one code for all of them. The verify command of any Fury role toolset checks it and shows each role's part.
- Needs LibFury 2026.12.21.22.

## 2026.12.21.11
- Test tab: with Healer Toolset or DPS Toolset installed, "Your cards in every role" lists your newest card of each role with its level, date and check command. Needs LibFury 2026.12.21.17.

## 2026.12.21.10
- One fight, every side: with Healer Toolset or DPS Toolset installed, a kept fight on the Fights tab also shows what they saved about the same fight (your damage lines, the healer's death reviews), and they show your tank lines.
- A kept fight remembers which Armory Toolset build was loaded, when Armory Toolset is installed.
- Needs LibFury 2026.12.21.16.

## 2026.12.21.09
- **With another Fury role toolset installed** (Tank, Healer, DPS): a row of role tabs sits on top of the window and switches between the toolsets' windows, and one switch on that row, "Follow my group role", makes every toolset show its boxes only while your group role is its role. With only this toolset installed nothing changes. Needs LibFury 2026.12.21.13.

## 2026.12.21.08
- **Start here: "Where are you as a tank?"** The same three steps as Fury's Healer Toolset and Fury's DPS Toolset: Starting out, Dungeons, Trials. Picking one turns nothing on. It decides which switches say (suggested) in the steps after it. Until you pick, the same switches as before are suggested.
- Start here texts fixed: the first page no longer says "Nothing is turned on yet" when things are on, and the test step now says what is really kept (your 10 newest cards, plus up to 5 you mark with Keep).
- `/ftank options` and `/ftank config` open the settings, as in every Fury addon. Needs LibFury 2026.12.21.11.

## 2026.12.21.07
- **The tank page has five tabs**, the same as Fury's Healer Toolset and Fury's DPS Toolset: Overview (your numbers and the caps, health, sustain, buffs, last target), Setup check (champion points, your gear, Compare gear), Fights (your last fight and saved fights), Test (the Tank test and your cards) and Learn. Nothing was removed; the long page is split up. /ftank fights, overview, setup and learn open a tab.
- **Setup check: Your gear.** In general terms only: how many pieces can still be upgraded to gold, are under your level, or have no trait or enchant. Never a named set.
- **Learn tab.** What tanking guides agree on, as outcomes in our own words, with where the addon shows each one, and five short "why" notes.
- The Tank test button moved from the title bar to the Test tab. New key: Open the Tank test (Controls > Fury's Tank Toolset).

## 2026.12.21.06
- Fixes: hits and heals that come after a fight has ended are no longer added to that fight on the Battle Box and the tank page (the killing blow still counts); missed blocks only start over when a new fight starts, so a short break in combat no longer clears them; the mundus on the Qualification Card is found in every language, not only English.

## 2026.12.21.05
- **Show taunts held by other tanks** (Tank Toolset settings > Taunt list). An enemy another tank has taunted gets its own blue row with the time left on that taunt. It works with two tanks, three or more. The game doesn't say which tank it was.
- **Sound when 3 or more are ready for an area taunt** (Tank Toolset settings > Taunt list > Sound). It plays the taunt sound you picked, once, and can play again after the count has dropped under 3.
- **Timers box: Area taunt.** One row: how many of your enemies an area taunt would take right now, or the seconds until the next one is ready.
- **Timers box: Synergies.** One row per synergy you took in this fight: ready, or the seconds until you can take it again (the same synergy once every 20 seconds).
- The fight is now read through LibFury's shared fight reader, the same one Healer Toolset uses. With both toolsets on, the game is asked once for what they both need. Nothing you see changed. Needs LibFury 2026.12.21.06.

## 2026.12.21.04
- The tank page opens without a stutter the first time: it is made ahead of time, a little at a time, while you stand idle after login. Needs LibFury 2026.12.21.05.

## 2026.12.21.03
- Smaller and faster to load: English texts load once (an English game read them twice before), the translator notes moved out of the addon to docs/lang-notes.txt on GitHub, and the language files use one table each. The language files are about a fifth smaller. Common words (Start here, Open settings, Clear, Select all and others) now come from LibFury, so they read the same in every Fury addon. English is unchanged; a few translated words changed to match the other addons.
- Code tidy (from Baertram's suggestions): fonts and the game language come from LibFury constants, action bar and trait numbers use the game's own constants, and the ESO theme for XML windows is one LibFury helper. Needs LibFury 2026.12.21.04. Needs a full game restart (new file lang/strings.lua).

## 2026.12.21.02
- **Before the pull** tile in Fury's Command Center (shared with Healer Toolset through LibFury): food or drink, mundus, empty skill and champion slots, only while you queue or are grouped in a dungeon or trial. Needs LibFury 2026.12.21.03.

## 2026.12.21.01
- Full code review, fixes: "Copy to all characters" and the shared settings really copy every setting now (they copied nothing); "Which fights" keeps your pick in every language; perfected sets count with their plain version on the fight details; a fight ends 3 seconds after combat on every page (two pages disagreed); the missed blocks line refreshes with the small window; the resist cap is one number everywhere.

## 2026.12.20.02
- **Synergies you give count on the Qualification Card.** A skill that offers a synergy counts like a buff or debuff: it is up for 20 seconds after each cast (each player can take a synergy once every 20 seconds), so a fresh one every 20 seconds is 100%. Cards you already have are unchanged.
- **Synergies you gave in the fight details.** The Stuns and synergies section now also counts your casts of skills that offer a synergy.

## 2026.12.20.01
- **Smoother translations.** Sentences in German, French, Spanish, Russian, Japanese and Chinese that were joined from older pieces were reread and reworded so they read as one natural sentence (word order, agreement, counts, punctuation). English is unchanged.

## 2026.12.19.06
- **Texts cleaned up for translators.** Sentences that were built from several pieces are now one whole text each (with whole singular and plural versions), and names the game already has (gear slots, settings pages, qualities, weekdays and more) now come from the game itself, so every language shows the game's own word. Fewer texts to load. English reads exactly as before.

## 2026.12.19.05
- **Translations use the game's own words.** German, French, Spanish, Russian, Japanese and Chinese texts now use the exact terms the game's client shows for its menus, windows, items, stats and qualities (for example German "Fundbericht", Spanish "gremio"). English is unchanged.

## 2026.12.19.04
- ESO theme: the Qualification Card's stat bars are the game's tan instead of solid white.

## 2026.12.19.03
- **German texts reviewed.** German wording corrected after a review, so terms match the game's own German. Every English text now carries a short note for translators. English is unchanged.

## 2026.12.19.02
- **New: Theme box.** Pick "Fury's theme" or the "ESO theme" (the game's own look) for all Fury addons at once, or for Tank Toolset alone. Its tank page, mini meter, timers, alerts and cards follow it after a reload of the UI. Needs LibFury 2026.12.19.05.

## 2026.12.19.01
- **New: German, French, Spanish, Russian, Japanese and Chinese.** Tank Toolset is ready for other languages: it now shows its texts in the language your game client uses. Every text moved into lang/en.lua, with one file per language next to it. These are first translations, using the game's own terms where possible; better wording is welcome. English is unchanged.
- Buff, debuff and champion star names on the tank page stay in English for now (they are matched against the game's own names), and fights and cards you saved keep the words they were saved with.
- Needs a full game restart (not just /reloadui) the first time, because new files were added. Needs LibFury 2026.12.19.04 or newer.

## 2026.12.18.02
- **New name: Fury's Tank Toolset** (was Fury's Tank Tools), to match Guild Toolset and Armory Toolset. Only the name changes: your settings, saved fights, cards, keys and /ftank stay as they are.

## 2026.12.18.01
- **Start here guide rewritten.** Plain words, one part per step, and now every feature: taunt sound (with Play sound), area taunt count, Timers box, combat warning (with Test, and a note when the game's combat tips are off), Move my windows, the Qualification test (Open the test, My cards) and what each thing on your screen means. 12 steps. Nothing turns on by itself.
- **Keys:** texts now point to Controls > Fury's Addons.
- README rewritten as a full plain-language guide.

## 2026.12.17.03
- **Review fixes (ESOUI addon check):** the game now sorts the hits for Tank Tools before they reach it (one listener per kind of hit: damage, blocked, shield, heal...), so less work runs in big fights. A few needless fallbacks after game calls are gone, and Tank Tools now asks for LibFury 2026.12.17.06 or newer (the one on ESOUI now). Nothing changes in what the addon does.

## 2026.12.17.02
- **Ready for Update 52 area taunts:** the taunt list, the fight numbers and the tank page count area taunts (Unstoppable and its morphs, Tormentor) like any taunt. If an area taunt puts a taunt of its own kind on the mobs, Tank Tools learns it the first time you use it and counts it from then on.
- **New: Count mobs ready for an area taunt** (Tank Tools settings > Taunt list, starts off): the list's title says how many of your mobs an area taunt would take right now, for example "Taunts   4 ready for area taunt": mobs with no taunt or 5 seconds or less left, not taunt immune.

## 2026.12.17.01
- **New: Timers box** (Tank Tools settings > Timers, starts off). **On the boss:** one bar per debuff you put on the boss (Major and Minor debuffs, Crusher, and the debuffs of the sets you wear) with the time left, orange in the last 3 seconds; a debuff you put up earlier in the fight that has dropped shows a red "off". Off Balance and its immunity share one bar: violet while it is up, grey while the boss is immune. **Your sets:** one row per proc set you wear, "ready" in green or the seconds until it can proc again (from the set's own "once every N seconds" text, or learned from two procs). Only in combat (ticked to begin with), only as Tank, size, and Move my windows.
- **New: Combat warning** (Tank Tools settings > Combat warning, starts off): a big Block, Dodge or Interrupt word in the middle of the screen whenever the game gives that combat tip, in place of the game's own small tip. Pick its size, place, sound and how many times the sound plays (addons can't set the volume); Test shows it. Needs the game's Active Combat Tips setting on (Settings > Combat).

## 2026.12.15.01
- **Review fixes (ESOUI addon check):** small code tidy-ups the ESOUI checker asks for (no needless fallbacks after game calls, no checks for game parts that always exist, slash commands and long table fields set up the standard way). Nothing changes in what the addon does.

## 2026.12.13.01
- **Review fixes (ESOUI addon check):** the addon icon is now a compressed texture (4 KB instead of 16 KB; it looks the same), and so are the Qualification Card pictures (about a quarter of the size; they look the same). Nothing changes in what the addon does.
- **Needs LibFury 2026.12.12.08** (the current one). In Minion, update LibFury too.

## 2026.12.12.02
- **Fixed: Done on Move my windows did nothing** (you stayed on the move screen). Done, or /ftank move a second time, now ends it at once. **Needs LibFury 2026.12.12.06.**

## 2026.12.12.01
- **Move my windows, together with your other Fury addons:** the Move them switch became a **Move my windows** button (Tank Tools settings > Place on screen, the Start here guide, /ftank move or its key). It puts the settings away, unlocks the crosshair icon, the meter, the Battle Box and the taunt list, and unlocks the windows of your other Fury addons with them, so you can place everything against each other. Click Done or press Esc: everything locks where it is and the settings open again. Before, you had to close the settings yourself to see what you were moving.
- **Needs LibFury 2026.12.12.03.**

## 2026.12.11.03
- **Qualification test pop-ups keep their look in combat:** the clock is running, passed and failed still show mid-fight with the screen tint, as before. **Needs LibFury 2026.12.11.05.**

## 2026.12.11.02
- **Chat messages** (new box in Tank Tools settings): pick which chat lines Fury's addons print. **All my addons** sets All, Important only or None for every Fury addon at once; the line below it sets this addon on its own (Same as all addons, or its own pick). **Important notices as pop-ups** (starts off) also shows each important line as a small pop-up, even with chat set to None. Answers to a command you type or a button you click always show. Nothing changes until you pick: everything starts on All. Tank Tools only prints answers to what you did (the Qualification test result, moving the icons, the debug lines you turn on), so they keep showing.
- **Needs LibFury 2026.12.11.04.**

## 2026.12.11.01
- **Fight drop-down:** on the tank page, a **Fight** drop-down takes the place of the Older and Newer buttons: pick your last fight (live), your held boss fight, a saved fight or a recent fight straight from the list, with the time of each. The fight shown has a ticked box.
- **Needs LibFury 2026.12.11.01.**

## 2026.12.10.08
- **Keep your best Qualification Cards:** a card has a Keep this card button (up to 5 kept). New passes never push a kept card out, and your 10 newest cards stay too. My cards (on the card, in the test window, in the settings, or /ftank cards) lists your kept cards, then your newest; click one to open it with both pages and Copy for Discord. /ftank card still opens your newest card.

## 2026.12.10.07
- **Missed blocks left the Tank meter:** the Tank meter now shows only live numbers about you (resists, health, block, mitigation, regen). Missed blocks is a fight number, so it lives in the Battle Box ("Missed blocks in the Battle Box") and on the tank page. If you had it on the meter, the Battle Box line is turned on for you once.

## 2026.12.10.06
- **Qualification Card opens at the pass:** the card window opens the moment the 10:00 test passes, not when the fight ends, so you know the test is done and can stop fighting. The mouse cursor comes up with it, like any window.

## 2026.12.10.05
- **Page 2 of the Qualification Card, nothing cut off:** a long slot list in the gear table (Chest, Hands, Waist, Legs, Feet) takes two lines instead of ending in "...", and the defense line "Hit stopped, not blocking" is now "Hit stopped" (the note under it says it is a physical hit, not blocking).

## 2026.12.10.04
- **Copy for Discord, one post:** both pages of the card have one button, Copy for Discord. It opens one post, selected, that sums up the card and its stats page in Discord's own formatting (headings, bold numbers, a gear list): the card line, taunt uptime with each taunt skill's share and casts, held the boss, defense, what you kept up, your gear, both bars, your combat champion stars, mundus, food and attributes, and the verify command. Press Ctrl+C, paste it in Discord, and add a screenshot of the card to the same post. It always fits one Discord message (2,000 characters): on a long build the lowest uptimes are left out first. The old code-block text is gone.
- **Gear shows armor weight:** page 2's gear table and the Discord post show Light, Medium or Heavy for each piece. Pieces share a row only when set, weight, trait and enchant all match; each weapon has its own row.

## 2026.12.10.03
- **Page 2 of the Qualification Card:** all the taunt lines sit together in "Held the boss": Taunt up, then the uptime of each taunt skill under it, then Taunts cast. "Kept up by you" lists only your buffs and debuffs again. Copy text follows the same order.

## 2026.12.10.02
- **Page 2 of the Qualification Card:** "Held the boss" now starts with your taunt uptime (the same number as on the card), and so does Copy text.

## 2026.12.10.01
- **Qualification Card page 2: Tank stats.** The card window has two tabs now, "1 Card" and "2 Stats". Page 2 holds what another tank needs to judge your setup or copy it, all taken from the test itself:
  - Held the boss: damage taken, hits blocked, healing in, shields, taunts cast, your biggest hit, stuns and deaths, as totals and per second. Stamina, magicka and ultimate gained and spent per second.
  - Defense: max health, stamina and magicka, physical and spell resist (marked "cap" at the 50% cap), critical resist, block mitigation and cost, health recovery, and the share of a hit stopped when not blocking. Your average while the clock ran, and the most it reached.
  - Kept up by you: your taunt uptime per taunt skill ("Taunt: Pierce Armor"), then every buff and debuff of yours the card judged, also the ones under 50%.
  - Skills on both bars with casts and the time spent on each bar, your gear (set, trait and enchant; matching pieces share a row), your 12 slotted champion stars, class, race, attributes, mundus, food and the potion slotted.
  - Copy text for Discord, with tabs between the columns.
- **Cards from before this version** have no page 2 (its tab is grayed out). Pass a new test to get one.
- **Needs LibFoodDrinkBuff** (to name your food). In Minion, search for LibFoodDrinkBuff.
- **Nothing runs outside a test,** as before: page 2's numbers are collected only while the test clock runs. No setting changed.

## 2026.12.08.04
- **Credits live on the addon page only:** thanks to the addons that gave this one its ideas are no longer shown in the game: the Thanks page in the feature guide (/ftank start) and the Thanks line at the end of Start here are gone. Nothing else changes.

## 2026.12.08.03
- **Tidy, nothing changes in the game:** removed one leftover name on the Tank page that a code checker (luacheck) pointed out nothing used.

## 2026.12.08.02
- **Guided setup on the addon page:** the ESOUI page and the README now have a "Guided setup: Start here" part near the top: what the Start here guide walks you through, and how to open it again. Nothing changes in the game.

## 2026.12.08.01
- **Light attacks, heavy attacks and bashes count on every game language:** fight details knew them by their English names. They are now also known by the kind of attack the game reports and by the game's own name for a bash. Not yet tested on a non-English client.
- **Still English only:** the Major and Minor buff lines and the set cooldowns of the Qualification test read English names. The page now says so.
- **One window texture for all Fury addons:** the worn window texture now comes from LibFury, so this addon no longer carries its own 1 MB copy. Needs LibFury 2026.12.08.01; in Minion, update LibFury too.
- **Slash commands:** /furytank is this addon's own command and always works. /ftank still works as before, unless another addon already uses it; then that addon keeps it.
- **Tidy:** the retired Fury's Addons Menu is no longer looked for.
- **Version numbers are now the date:** this build is 2026.12.08.01 (year, month, day, build of that day). Nothing else changes about updates.

## 1.0.51
- **Stuns and synergies in fight details:** a new part under Taunts and skills counts how often you were stunned or knocked down, how often you broke free (and how many you didn't break), and the synergies you took, by name. A stun that lands several times in the same second counts once. Saved fights keep these numbers; fights saved before 1.0.51 don't show the part.
- **/ftank ccdebug** prints a chat line for each stun, break free and synergy, to check the counts.
- **Nothing new is turned on.** It needs "Track fights for the page", like the rest of fight details. No setting changed.

## 1.0.50
- **Test window says what the card shows:** a new "What it shows" part says the test is for veteran trials only (hard modes and trifectas need far more than one test can show) and what Basic, Advanced and Expert say about you.
- **Fixed on the test window:** the Turn it on button sat over the Encounter log line and ran out of the window; it now sits at the right end of that line. Long lines (Not alone: ...) wrap instead of being cut.
- **Nothing new is turned on.** No setting changed.

## 1.0.49
- **Fixed: a set finished on the back bar was missed.** The card checked which set bonuses were on using only the bar you were on when the clock started, so Powerful Assault on necklace, rings and a back bar staff looked like 3 pieces and its group buff didn't count. Pieces are now counted over both bars (a two-handed weapon counts as 2), and perfected and normal pieces of a set count together.
- **Nothing new is turned on.** No setting changed.

## 1.0.48
- **Group buffs count on the card:** a Major or Minor buff on you counts when the skill or set that gives it reaches your group, like Major Resolve from Expansive Frost Cloak ("you and your grouped allies"). The test is solo, so the addon decides from the text of your slotted skills (both bars) and worn sets: text that says group or allies counts. Buffs that are for you alone don't count, and set buffs that only go on you no longer count either. Debuffs on the boss count as before.
- **Nothing new is turned on.** No setting changed.

## 1.0.47
- **Sets that limit an effect are judged fairly:** when a worn set says its effect can happen only once every so many seconds, the card judges that effect against the most it can be up. Stonehulk Domination's Major Vulnerability lasts 12 seconds, once every 15, so it can be up 80% of the time; being up 64% of the fight now counts as 80%. The addon reads this from the set's own bonus text in the game, so no list of sets is kept.
- **Tighter for everything else:** effects you can put up any time are judged on the whole fight. Earlier builds could treat a debuff you let drop and re-cast on a rhythm as if it had a cooldown.
- **Nothing new is turned on.** No setting changed. Cards you already have keep their numbers.

## 1.0.46
- **Why not the next tier:** the card now says what was missing, for example "Not Expert: it needs 5 buffs and debuffs at 80% or more, you had 3. Closest: Minor Breach 74%, ...". Copy text has the same line. Cards you already have show it too.
- **Fixed on the card:** the tier name was cut short (ADVANCED showed as ADVANCE), a solid gold block covered the top instead of a soft glow, and the verify code ran under the Close button. The buttons now sit one above the other on the right.
- **Nothing new is turned on.** No setting changed.

## 1.0.45
- **Out of the way while you test:** pressing Start qualification test shrinks the test window to a small box with the clock and a Stop the test button. Drag the box anywhere; the place is remembered. When the test fails or you stop it, the test window comes back with what happened.
- **Nothing new is turned on.** No setting changed.

## 1.0.44
- **Tank test button on the tank page:** a Tank test button in the tank page's title bar opens the Qualification test (same as /ftank test).
- **Nothing new is turned on.** No setting changed.

## 1.0.43
- **New: Qualification test** (/ftank test, or Tank Tools settings > Qualification test). Hold the boss in veteran Asylum Sanctorium for 10 minutes, alone (no group, no companion out), with your taunt up the whole time and without dying. Nothing runs until you press Start qualification test, and the encounter log must be on (the window has a button for it). Your first taunt on the boss starts the clock.
- **The test fails** when you die, your taunt on the boss is down for more than half a second, someone joins you, the encounter log goes off, or the fight ends before 10:00.
- **Pass and you get a Qualification Card:** Basic; Advanced with 3 of your buffs and debuffs up 50% or more of the time they could be up; Expert with 5 of them up 80% or more. Only effects you put up count: Major and Minor debuffs, Crusher and Off Balance on the boss, and your sets' own effects. A set that procs only every so often is judged on the time it could be up (time on cooldown doesn't count against you).
- **The card** is a window made for a screenshot, with Copy text for Discord. /ftank card opens your last one.
- **Check a card:** /ftank verify CODE @account shows what a card's code says. It catches an edited card. The encounter log of the fight is the real proof.
- **Nothing new is turned on.** No setting changed.

## 1.0.42
- **Opens in front:** a window you open, the Start here guide included, now comes up in front of every other Fury window that is already open, whichever addon it belongs to. Clicking a window brings it to the front too. Before, it could open behind another one.
- **Fixed in the Start here guides:** a long switch name with a (suggested) tag ran into the row under it. The row now grows to fit.
- **Needs LibFury 1.0.5 or newer.** In Minion, search for LibFury and update it.

## 1.0.41
- **Start here guide, friendlier:** a new "How to use it" step says what the icon, the taunt list and the meter colors are telling you, and the last step names what you have on (or says that nothing is on yet).
- **Every choice is yours:** no button turns on several things at once. The main switches, and every "Only when my group role is Tank" switch, carry a (suggested) tag; each still starts off until you click it. The Battle Box is not suggested: it is a lot on screen, so the guide says to try it later.
- **Battle Box on a new install** starts set to Only in combat, Only in boss fights and Only when my group role is Tank. It is still off until you turn it on. If you already have Tank Tools, your Battle Box settings stay exactly as they are.
- **Fixed: "Move them" stayed on after the guide,** so the pieces stayed unlocked and always showing. The guide now locks them again when it closes.
- **Settings page in two groups:** On screen while you play (Crosshair warning, Place on screen, Tank meter, Taunt list) and Numbers about the fight (After a fight, Battle Box, Missed blocks, Tank page and fights). Start here and Open the tank page sit side by side at the top, and each box with a main switch says on or off after its name.
- **Needs LibFury 1.0.4 or newer.** In Minion, search for LibFury and update it.
- **Nobody's saved settings change.**

## 1.0.40
- **Start here is now a first-time guide:** the Start here button on the tank page opens a short walkthrough, one step at a time, with the real switches in it: the crosshair warning, the taunt list and its sound, the Tank meter and its parts, the Battle Box, moving them, and fight tracking. It opens by itself with the tank page the first time on a new install. Back, Next and Skip at the bottom; every choice is also in Tank Tools settings.
- **The old Start here page is still there:** it is now "What each feature does" (button on the last step of Start here, or /ftank guide).
- **Needs LibFury 1.0.3 or newer.** In Minion, search for LibFury and update it.
- **Nothing new to turn on.** No setting changed.

## 1.0.39
- **Fixed: the skill that opens a fight was missing from the casts list.** A skill pressed in the 2 seconds before the fight starts (your opening taunt) is now counted.
- **Nothing new to turn on.** No setting changed.

## 1.0.38
- **Fixed: one taunt immunity could be counted as two.** The fight's Immune count now goes up once each time a mob becomes immune.
- **Nothing new to turn on.** No setting changed.

## 1.0.37
- **Swaps are seen the moment they happen:** when another tank taunts a mob you taunted in this fight, Tank Tools now hears their taunt itself, so the mob's clock pauses with no gap and runs again the moment their taunt ends, on adds too. Before, a swap could leave a half-second taunt drop that never happened, and a swap was missed when the other tank had started the taunt counter. The boss bar read and the counter rule stay as a backup.
- **Taunt-immune time comes off:** while a mob you taunted is taunt immune, nobody can hold it, so that time no longer counts as taunt down and is not a drop or a "Dropped". When the immunity ends it counts as down until it is taunted.
- **Fixed: "Immune" was not counted or shown when your row had left the list.** A mob you taunted in this fight that goes immune while another tank holds it now gets its row back with "Immune" and the time left, and the fight's Immune count goes up.
- **"No taunt":** when your taunt skill hits a mob you taunted in this fight and no taunt follows (it is immune, or the game refused the taunt), its row in the taunt list flashes orange and says "No taunt" for 3 seconds, and the fight's taunt line adds how many did not land. The game does not tell addons that a taunt failed, so Tank Tools learns which of your skills taunt: a skill you pressed that hit in the same moment your taunt landed, two times. Until then (the first two taunts after logging in or reloading) nothing is flagged.
- **Nothing new to turn on.** No setting changed.

## 1.0.36
- **Another tank holding the mob doesn't count against you:** when another tank's taunt takes a mob from you (the taunt list's "Taken"), its clock pauses and it is not a taunt drop. The gap between your taunt ending and theirs landing still counts. On a boss, the pause lasts while their taunt is on it: when theirs ends and yours isn't back, it counts as down again. A taken add stays paused until you taunt it again or it dies.
- **Time you are dead comes off:** from when your taunt ends after you die until you are back up, nothing counts as taunt down and no drop is listed. When you are back, what you had taunted counts as down until you taunt it.
- **Fixed:** a mob that vanished with no death, a while after its taunt counter ran out, showed a long taunt drop to the end of the fight. A taunt on an ordinary mob that ends early and wasn't taken now means the mob is gone.
- **Nothing new to turn on.** No setting changed.

## 1.0.35
- **Stricter rule for a boss that is away:** a boss now counts as away only when its health has not moved for 15 seconds (was 5) and it has not hit you in that time. Then the whole stretch your taunt was down comes off taunt up and isn't a drop. A shorter stop is a lull in the fight and counts as usual, and a boss that is still hitting you is never away.
- **Nothing new to turn on.** No setting changed.

## 1.0.34
- **Time a boss is away, done right:** 1.0.32 paused the taunt clock while a boss was off the boss bar, but some bosses stay on the bar while they are gone (Ansuul in Sanity's Edge). Now the sign is the boss's health: when it has not moved for 5 seconds and your taunt is down, the boss is away. That time is left out of taunt up and isn't a taunt drop. When its health moves again, its taunt counts as down until you taunt it.
- **Fixed (from 1.0.32):** a mob that vanishes with no death (the pieces a boss splits into) is marked died again, so the rest of the fight doesn't count against your taunt on it. Bosses are still marked died only when the game says so.
- **Nothing new to turn on.** No setting changed.

## 1.0.33
- **"Heavy attacks (landed)":** the casts list counts every heavy attack that hit, also one you let go early, so the line now says so. ESO Logs leaves some of those out, so its number can be lower.
- **Nothing new to turn on.** No setting changed.

## 1.0.32
- **Fixed: taunt up stuck at 100%.** When a mob's taunt and taunt counter ended together, Tank Tools took that as a death. A boss that leaves for a phase (Ansuul in Sanity's Edge) looks just like that, so from then on its time stopped counting while your later taunts kept adding up, and taunt up read 100%. A mob you taunt again is now alive again.
- **Fixed: "(died)" on a boss that didn't die.** A saved fight now marks a mob as died only when the game says so (its death, or the boss bar or crosshair showing it dead), not from that guess. On a wipe, the boss no longer shows "(died)".
- **Time a boss is away doesn't count:** while a boss you taunted is off the boss bar (gone for a phase), that time is left out of taunt up and isn't a taunt drop. When it is back, its taunt counts as down until you taunt it.
- **Crusher:** the Crusher enchantment on your target is now read and shown in the tank page's debuff list with its uptime.
- **Saved fights keep every debuff:** a saved fight now keeps the uptime of every debuff on your target from the tank page's list (Major and Minor Vulnerability, Maim, Brittle, Crusher and the rest), not only the four Battle Box lines.
- **"Bash (landed)":** the casts list counts bashes that hit, so the line now says so. ESO Logs counts every press, so its number can be higher.
- **Nothing new to turn on.** No setting changed.

## 1.0.31
- **Shared helpers moved into a library:** the Fury Night look, tips, pop-ups and the other helpers every Fury addon shares used to be copied into each addon. They now come from one library, LibFury, so a fix there reaches every Fury addon at once. Nothing looks or works differently.
- **New required library:** LibFury. In Minion, search for LibFury and install it (Minion 3 does not install libraries for you). Without it, the game won't load this addon.
- **Nothing new to turn on.** No setting changed.

## 1.0.30
- **Crisper text on light buttons:** the light violet buttons (Yes, Start, Send and the like) drew their dark text with a shadow under it, which made it look blurry. Their text now has no shadow, so it reads sharp. Dark buttons are unchanged.
- **Nothing new to turn on.** No setting changed.

## 1.0.29
- **One switch for the Tank meter:** Tank Tools settings > Tank meter > Show the Tank meter turns the whole meter on or off. Its parts keep their choices while it is off. If you already had a part of the meter on, the new switch starts on, so your meter stays as it was.
- **Fixed:** an error when you hovered over a text box that has a hover tip.

## 1.0.28
- **Reads only in a fight:** the Battle Box, the tank page and the fight details used to check every half second (once a second for the fight details) whether you were in combat, all the time, in town too. Now a small combat listener starts those reads when a fight begins and stops them when it ends. The buff and debuff reader stops listening when the fight ends too. Thanks to Baertram for pointing to the ESOUI best practices.
- **Nothing new to turn on.** No setting changed.

## 1.0.27
- **Off means off:** the crosshair warning, the meter, the taunt list and the Battle Box are now made the first time you turn them on (or unlock the boxes to move them), not at every login. With everything off, Tank Tools makes no boxes and no longer listens for fights starting and ending. Thanks to M0R for pointing it out.
- **Nothing new to turn on.** No setting changed.

## 1.0.26
- **Taller page:** drag the top or bottom edge of the Tank Tools page to make it taller, so more shows without scrolling. It remembers the height.
- **Nothing new to turn on.** No setting changed. Until you drag a window, it opens at its old size.

## 1.0.25
- **Room for numbers:** the Tank meter and the Taunt tracker are 290 pixels wide (were 260), the Mini meter 236 (was 210), for the wider digits of the header font. On the Tank Tools page, a number too wide for its column steps down a size.
- **Search boxes:** the text you type and the grey hint in every text box use the header font too.
- **Nothing new to turn on.** No setting changed.

## 1.0.24
- **Prose Antique everywhere:** lists, tables, numbers and every other text the addon draws now use the header font too, at the same sizes as before.
- **Nothing new to turn on.** No setting changed.

## 1.0.23
- **A worn, in-game look, same colors:** the windows now use a worn backdrop that fades out at the window's edges in place of a frame line, in the Fury Night colors, the same look as Fury's Quality of Life 1.0.23. Settings windows built by the shared look use the game's own check box, slider and dropdown list.
- **One font:** window titles, headings, tabs, buttons and hover tips use the header font (Prose Antique).
- **Softer buttons:** buttons have a faint outline that brightens under the mouse.
- **Nothing new to turn on.** No setting changed.

## 1.0.22
- **Account names in older fights too:** with Show players as set to Account, fights saved before 1.0.21 now look each name up in your group, your guilds and your friends list, so they show @account names as well. Pets, companions and anyone not found keep their own name.
- **Account is the default:** Show players as now starts on Account.

## 1.0.21
- **Account names on the tank page:** new setting Tank Tools settings > Tank page and fights > Show players as: Character or Account. On Account, Who healed you and the Who column of Major and Minor on your group show each group member's @account name. Pets, companions and people outside your group keep their own name. Starts on Character, so nothing changes until you pick Account.

## 1.0.20
- **One look for the floating boxes:** the meter, the mini meter and the taunt list now share one frame with every other Fury addon: a violet line on top and a thin edge, over the same dark background.
- **Unlocked boxes say so:** while the boxes are unlocked, each one gets a violet frame and "Unlocked: drag to move" above it.

## 1.0.19
Fix for the new look.
- **Video tutorial** button (Start here page) is wider, so its words have room.

## 1.0.18
A new look, same colors. Nothing new to turn on.
- **Its own icon:** a tower shield, in the title bar and on the settings page.
- **Buttons** are flat Fury Night buttons that light up under the mouse, and every text box looks the same: dark, with an edge that turns violet while you type.
- **Hover tips** are drawn in the addon's own colors, in place of the game's tooltip.
- **Confirm pop-ups** are drawn in Fury Night colors: Enter confirms, Esc cancels.
- **Windows fade in** when they open (0.12 seconds).
- **Settings:** the boxes are sorted A to Z, with Characters first, and the page title matches the windows.

## 1.0.17
Same numbers, less work for your game during a fight. Nothing new to turn on.
- **One reader for buffs and debuffs.** The meter, the Battle Box, the Tank page, the fight details and the crosshair warning each used to read every buff on you, the boss and your group by themselves, several times a second. Now one reader does it for all of them: your own buffs are read when the game says one changed, a boss or a group member at most five times a second, and a name is cleaned up once and remembered.
- **Champion points.** Your damage reduction from champion points is no longer worked out again several times a second. It is read when you change champion points, load an Armory build or arrive somewhere, and never in the middle of a fight.
- **Less to tidy up per hit.** Every hit used to leave small throwaway lists behind for the game to clean up, which in a long trial fight adds up to stutter. The per-hit bookkeeping, the rolling 5 second numbers and the taunt list now reuse what they have.
- **Only what changed is redrawn.** The Tank page, the Battle Box and the meter only touch a line when its text or color changes, and the fight graph is kept while you look at the same fight.
- **Timers stop when idle.** The taunt list's timer now runs only while there is a taunt to show, and the stamina and magicka tracking only listens to stamina and magicka.

## 1.0.16
- Tank page: fixed the Older button. It stopped at your hand-saved fights, so a held boss fight or your recent fights could not be opened when you had few saved fights. It now steps through all of them.

## 1.0.15
- Taunt list: a new switch, "Flash blue when my taunt is taken" (Tank Tools settings > Taunt list). When another tank taunts a mob off you, its row flashes blue and says Taken instead of flashing red and saying Lost. A taunt that runs out or that a mechanic removes still flashes red. Starts turned off.

## 1.0.14
- The mini box is now called the Battle Box, everywhere: settings, Start here, tooltips, chat lines and the key name. Only the name changed: your settings, places and saved fights stay as they are.

## 1.0.13
- Settings page tidied up: every feature now has its own box that opens and closes (click its name), the same as Fury's Quality of Life. Inside each box, what it shows comes first, then when it shows, then how it looks.
- Tank meter and Battle Box: the line switches now sit right under the part they belong to (for example Physical resist line and Spell resist line under Resistances) instead of in a separate "Meter lines" or "Battle Box lines" list.
- Only the layout changed: every setting keeps its value, nothing works differently.

## 1.0.12
- Video tutorial: the Start here page (/ftank start) has a new Video tutorial button at the top that opens the intro video on YouTube (the game asks first). The README and the ESOUI page link it too.

## 1.0.11
- Battle Box: under "Battle Box only in combat", a new switch "... only in boss fights" makes the Battle Box pop up only in a boss fight (while the game shows a boss health bar). Trash fights leave it hidden. Starts turned off.

## 1.0.10
- Tank meter: a new switch, "Only when my group role is Tank", shows the meter only while your group finder role is Tank. Starts turned off.

## 1.0.9
- Battle Box: a new switch, "Battle Box only when my group role is Tank", shows the Battle Box only while your group finder role is Tank. Starts turned off.

## 1.0.8
- Settings for: a new choice at the top of the settings. "All characters" (how it has always worked) or "This character only", which gives this character its own settings, starting as a copy of the shared ones (places, switches and saved fights). Each character picks for itself, and switching asks first, then reloads the UI. "Copy to all characters" hands one character's own settings to the characters on the shared settings. Your settings don't change until you pick.

## 1.0.7 (released 2026-11-30)
- After a fight: when the meter or the Battle Box shows only in combat, a new setting can keep them up after the fight, for 1 to 10 minutes or until you close them. Close them with the small X above each box, /ftank close, or a new key under Controls > Keybindings. A new fight always brings them back. It starts as "Hide right away", so nothing changes until you pick another choice.

## 1.0.6 (released 2026-11-30)
- Everything from the 0.4.11 to 1.0.5 test builds below is in this release.
- Missed blocks: the hit that kills you now always counts. It often lands just after the game marks you dead, when block could still read as held.
- Resources: dying no longer counts as resource spent (your bars empty when you die, which made spent look about one full bar higher than gained). Time spent dead is left out of the stamina and magicka averages, and the graph keeps your last stamina and magicka at the death point instead of dropping to 0.

## 1.0.5 (test build, not released)
- Missed blocks: a big hit that lands for full damage while you hold block now counts as a missed block when you have blocked that same attack before (your block came too late). It shows as "(late block)". Attacks you have never blocked are still taken as unblockable.

## 1.0.4 (test build, not released)
- Taunt count: counted twice again in 1.0.3 (the 0.4.22 fix had been lost). Fixed.
- Taunt uptime ends when combat ends, not two seconds later, so a clean fight reads 100%.

## 1.0.3 (test build, not released)
- Taunt drops: Your last fight lists every time your taunt fell off a mob before you taunted it again, with the fight time it dropped, the mob, and how long it stayed down (red at 2 seconds or more). Saved fights keep the list.
- The fight graph has a taunt strip under it: green while your taunt was up, red while it was down, with a red line up the graph where each drop started.

## 1.0.2 (test build, not released)
- Roll dodges are counted from your stamina: a drop of exactly your roll dodge cost is a roll dodge (the game gives addons no roll dodge event). 1.0.1 still counted none.

## 1.0.1 (test build, not released)
Fixes from a second comparison with ESO Logs (damage, blocks, healing, taunts, debuffs and skills all matched):
- Roll dodges are counted now (1.0.0 counted none).
- The fight graph keeps the lowest health, stamina and magicka of each point on long fights, so dips and a death show (they were averaged away).
- The Health, Stamina and Magicka lines no longer show "low 0:00" for less than a second under 25%.

## 1.0.0
- **Version 1.0.0.** The version number now starts at 1. Everything from the 0.4.11 to 0.4.22 test builds below is in this release.

## 0.4.22 (test build, not released)
Fixes found by comparing a fight with ESO Logs:
- Taunt count: each taunt was counted twice. It is counted once now.
- A finished or saved fight shows damage taken and healing per second as the average for the whole fight (it showed 0/s).
- Casts: light attacks, heavy attacks and bashes are counted from the hits that landed, and roll dodges are counted too. Before, light and heavy attacks were lumped together under one wrong number.
- Boss health at a wipe is rounded down (99.6% reads 99%, not 100%).
- The fight graph takes one more reading when you die, so the death shows on it.

## 0.4.21 (test build, not released)
- New fight details on the tank page (ideas from Combat Metrics by Solinur), under Your last fight and in every saved fight: a fight graph (your health, stamina, magicka, the boss's health, damage taken); hits on you split into normal, critical, blocked, over time and shielded; damage by attack (with how many you blocked) and by enemy; big hits (10% of your max health or more); your deaths and the last hit before each; who healed you; stamina and magicka spent and got back; taunts a minute and the skills you cast; kill or wipe at x%; your sets' own effects, read from the gear you wear (on the boss, on you, on your group); Major and Minor buffs on your group (average and who had them least).
- Name a saved fight; Post puts a short summary of a fight in your chat box (you press Enter to send).
- New "No fight tracking in PvP" switch. Starts turned off.

## 0.4.20 (test build, not released)
- New saving fights (idea from Combat Metrics by Solinur): under Your last fight on the tank page, Save keeps the fight for good (up to 50, until you delete them); Older and Newer step through your fights, each with the boss, zone, date, length and every number; Delete removes one (asks first). Options, all starting turned off: "Hold my last boss fight" (the next boss fight takes its place) and "Keep my last fights" (how many, boss fights only or all, shortest fight). "Delete all fights" in the settings.

## 0.4.19 (test build, not released)
- Battle Box: the last line was cut off. The box now sizes itself to the real height of its lines, at every size, and sizes itself again if the lines showing change.

## 0.4.18 (test build, not released)
- Tank page: "Your last fight" now shows every fight number (fight time, taunt and block uptime, average health/stamina/magicka, damage taken, if base only, healing, shielded, hits blocked, biggest hit, debuff uptimes, missed blocks with the last ones), also the ones turned off or hidden in the Battle Box and the meter. With "Track fights for the page" on, these are kept even with the Battle Box off.

## 0.4.17 (test build, not released)
- Battle Box: new "If base only" line: what the damage you took this fight would have been with only your resistances (no block, Major/Minor Protection, defensive champion stars or damage shields), and how much your active mitigation saved.
- Settings: "Meter lines" and "Battle Box lines" let you turn each line of the two boxes on or off. Every line stays as it was until you turn it off.

## 0.4.16 (test build, not released)
- Battle Box: new Health, Stamina and Magicka lines: your average level this fight (% of max; green 60% or more, yellow 35% or more, red under) and how long it was under 25%.

## 0.4.15 (test build, not released)
- Battle Box now shows live fight numbers instead of the mitigation numbers (those stay on the meter and the tank page): fight time, taunt uptime (all the mobs you taunted together), block uptime, damage taken and healing in (this fight, and per second over the last 5 seconds), shielded, hits blocked of all enemy hits, and biggest hit. New optional line: debuff uptime on your target (Major Breach, Minor Breach, Minor Vulnerability, Off Balance). Starts over each fight.
- Tank page: a taunted mob's taunt uptime now stops counting when it dies (it went on until the fight ended).

## 0.4.14 (test build, not released)
- Tank page: new "Only track fights when my role is Tank" under Track fights for the page: fights are tracked only while your group finder role is Tank. Starts turned off.

## 0.4.13 (test build, not released)
- New missed blocks: a line on the meter and/or the Battle Box that counts the big hits you took without blocking in this fight, with the damage of the last one, red for 2 seconds after each miss. Hover it for the last 5. You pick what counts as big as a % of your max health (30% at first), worked out when each fight starts and fixed for the fight; no list of boss attacks to keep up. Hits while holding block (unblockable) and damage over time don't count. Also in "Your last fight" on the tank page. /ftank missdebug prints each big hit. Starts turned off.

## 0.4.12 (test build, not released)
- New Battle Box: a small box of its own with only the mitigation numbers (physical and spell damage stopped, and the 100k hit, not blocking / blocking). Its own switch, "only in combat" and size; moves with Move them. Starts turned off.
- "More from Fury" now lists Fury's Tank Tools in the other Fury addons (shared look, LIB 20).

## 0.4.11 (test build, not released)
- Taunt list: new "Sound when a taunt has 5 seconds left": one sound when one of your taunts on a living mob gets to 5 seconds (re-armed when you taunt it again). Pick the sound from a list of the game's sounds; picking one plays it, and "Play sound" plays it again. Works with the list hidden. Starts turned off.

## 0.4.10 (released 2026-11-29)
- Tank page: champion star values are read for your points (0.4.6 to 0.4.9 asked the game for the value at 0 points, so every star said 0%).

## 0.4.9 (test build, not released)
- Tank page: champion star values are read three ways, in order: the game's bonus text for your points; the value per stage in the star's description times the stages your points reached; a small built-in table (Hardy, Elemental Aegis, Duelist's Rebuff, Ironclad). A value from the table shows in yellow.
- /ftank cpinfo prints, per star, where its value came from, its stages and the game's raw texts.

## 0.4.8 (test build, not released)
- Taunt list: a taunt that ends after the fight (for example a trial dummy resetting) no longer flashes Lost or counts as dropped.
- Tank page: champion star values are read through the game's color codes (Duelist's Rebuff showed 0%). A star whose value can't be read says "value not read" and is not counted.
- Tank page: "1 taunt cast on 1 mob" (no more "1 taunts").

## 0.4.7 (test build, not released)
- Taunt list: dead mobs no longer flash Lost. A mob counts as dead when its taunt counter ends together with your taunt (all effects end at death), which works for any mob, not only the boss or the one under your crosshair. The wait before calling a taunt lost is now 1 second.
- /ftank tauntdebug prints a line each time one of your taunts ends, with what the list decided.

## 0.4.6 (test build, not released)
- Tank page and meter: the damage numbers now count your defensive champion stars (Hardy, Elemental Aegis, Ironclad, Duelist's Rebuff, Preparation). Values come from the game's own star text; a slottable star counts only while slotted; a star that works against players only is not counted.
- Tank page: new "Champion points (defense)" section: points, slotted or not, and whether each star is in the numbers (Unassailable and Enduring Resolve are listed but don't change the 100,000 hit; Bulwark and Resilience are already in your stats).
- /ftank cpinfo prints what the page reads for each star, with the game's text.

## 0.4.5 (test build, not released)
- Tank page: Pin rebuilt. Unpinned, the page is its own menu screen (cursor on, Esc goes back to the game). Pinned, it is part of the game screen and "." only switches the cursor; nothing else closes or re-opens it. The button always matches the real form.
- /ftank pageinfo prints what the page is doing, for bug reports.

## 0.4.4 (test build, not released)
- Tank page: Pin works every time. Pinned, the page now shows and hides itself (game screen: shown, menus: hidden) instead of borrowing the game's fade effect, whose fade-out could hide the page again after it was reopened.

## 0.4.3 (test build, not released)
- Tank page: buffs and target debuffs show their uptime in the current (or last) fight as a percent instead of just "Up", with "Track fights for the page" on. Debuffs are read from the boss, or from the enemy under your crosshair when there is no boss.

## 0.4.2 (test build, not released)
- Tank page: Pin button. Pinned, the page stays on screen while you play (move, look around; the mouse-cursor key lets you click it). Unpinned, it opens like a menu as before.
- Meter: new "Mitigation" part: physical and spell damage stopped and the 100k hit, not blocking / blocking.
- Meter: block mitigation is colored against the 90% cap (green at it, red past it). The meter is a little wider.

## 0.4.1 (test build, not released)
- Tank page: shorter row names ("Physical damage stopped", "Spell damage stopped"; the damage types are in the hover tip), and no text wraps onto the next row any more (too long ends in "..."). The page is wider and its columns are laid out again, so "4,128 under" and "3.0% over (wasted)" fit and nothing runs past the right edge.

## 0.4.0 (test build, not released)
- New tank page (/ftank, or the Fury sidebar): your resistances, block mitigation, crit resistance and max health against the caps (33,100 resist, 90% block), with anything past a cap marked wasted.
- Damage you take, not blocking and blocking, for physical and spell hits, and what a 100,000 hit becomes. Effective health. Block sustain (blocked hits from a full stamina or magicka bar).
- Your defensive buffs (Resolve, Protection, Evasion).
- New switch "Track fights for the page": the debuffs on your last target and a summary of your last fight (taunt uptime, drops and immunity per mob).
- Compare gear: save your numbers, change gear, see what changed.
- Crosshair warning: now shows on any mob in the fight, also one hitting a healer, and you no longer have to be in combat yourself. A mob counts as in the fight when the game says it is in combat or when it has lost health.
- /ftank start opens the Start here page; /ftank opens the tank page.

## 0.3.1 (test build, not released)
- Taunt list: a mob that dies just leaves the list; it no longer flashes Lost. A taunt that ends now waits 0.7 s for the death before it counts as lost, and killing blows count as deaths too.

## 0.3.0 (test build, not released)
- Meter: new "Health and crit resistance" part (max health, critical resistance).
- Meter: "Show it in the inventory too", so the numbers change as you swap gear.
- Fury's Command Center tile "Resist over cap" (optional): lights up out of combat when a resistance is more than 1,000 past the 33,100 cap.

## 0.2.0 (test build, not released)
- Taunt list: one row per mob you taunted, a bar with the time left (orange in the last 5 seconds), a red "Lost" flash when your taunt drops, dead mobs leave at once, the list empties after the fight.
- Taunt counter (x3) and "Immune" with the time left on each row, read from the game.
- "Only bosses and big adds" filter and "Most rows" slider. The list moves with Move them.
- Thanks section (Start here and README) crediting the addons the ideas came from.

## 0.1.4 (test build, not released)
- "Only when my group role is Tank" now reads the role picked in the group finder, so it also works solo (it hid the warning before).

## 0.1.3 (test build, not released)
- /ftank target watch also says whether you are in combat, the warning switch, the role check and whether the icon is actually drawn.

## 0.1.2 (test build, not released)
- /ftank target is now a watch: turn it on, close chat, look at mobs; chat reports what the game says about each one (typing in chat hid the target before).
- The meter can no longer sit partly off the screen.

## 0.1.1 (test build, not released)
- Crosshair warning: shows only on mobs that are in the fight (aggroed) and not taunted.
- Taunt check now also counts any "set target" effect (what every taunt skill applies), so the icon goes away when you taunt.
- /ftank target prints what the game reports about the mob under the crosshair, for testing.

## 0.1.0 (test build, not released)
- First build. Everything starts turned off.
- Crosshair warning: an icon near the crosshair, in combat, when the enemy you look at is not taunted (by anyone). Taunt-immune mobs, players and friendly characters show nothing. Shape, size, color, "only when my role is Tank".
- Tank meter: physical and spell resistance colored against the 33,100 cap, block mitigation and block cost, stamina and magicka regen (red "Stopped" at 0, optional "also watch the bar").
- Move them / Reset places, Start here page, /ftank commands, /ftank debug for regen testing.

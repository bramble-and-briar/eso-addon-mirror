# LibFury changelog

## 2026.12.28.02
- The welcome of a newly installed Fury addon is now a small pop-up at the top right with a button that opens the addon, in place of a line in chat. It shows once, waits until you are out of combat and out of menus, and closes by itself after 30 seconds. Several new addons share one pop-up.
- Size: the pop-up's 13 window parts are made only on the one login where a new addon says hello, never after.

## 2026.12.28.01
- Fixed: the line about charges that ran out unused could read "1 times (2 charges)". It now reads "1x (charges lost: 2)".
- Three timers that run on every frame for a short while now say why in the code. Nothing works differently.

## 2026.12.27.13
- Tank Toolset's numbers for the damage you take now multiply every reduction, as the game does. Before, Major/Minor Protection and the champion stars were added together, which made a tank look a little tougher than they are.
- They also count Major/Minor Aegis and the 10% less damage that every character takes. Aegis works against the monsters of dungeons, trials and arenas only, so a fight elsewhere leaves it out of "If base only".
- Fixed: Minor Slayer was looked up under Minor Aegis's number, so in the other languages the role toolsets read one as the other.

## 2026.12.27.12
- Fury's addons have a website: toolset.furyous.me, with guides, videos and what's new. A button for it is under **More from Fury** at the end of every Fury addon's settings and on the last step of every Start here guide. It opens the page of the addon you are in; the game asks first.

## 2026.12.27.11
- The bright button that does the main job of a window now looks grey like the others while it can't be pressed. Before, its grey word could not be read.
- Settings windows: a group heading on the left that needs two lines no longer runs into the row above it.

## 2026.12.27.10
- Fixed: a charge skill such as Stampede was counted as an interrupted cast by the role toolsets, so its casts, the casting time and the missed weaves were wrong. Only an answer of the game that was seen to stop a cast counts as one now (a stagger).

## 2026.12.27.09
- The one-time note of an addon that is still being tested is now called "Beta test". Healer Toolset and DPS Toolset use it.

## 2026.12.27.08
- **Restart the game once after this update** (a reload of the UI is not enough): LibFury has new files, and the game only finds new files at a start.
- Tidied up the code: long files and functions are split by job. Nothing you see or do changes.

## 2026.12.27.07
- **Restart the game once after this update** (a reload of the UI is not enough): LibFury has new files, and the game only finds new files when it starts.
- Code that several Fury addons each had a copy of is now here once: putting a saved look back on, free trips to a trader, guild trader weeks, the lists and the export text of the big windows, pop-up frames, the slow glow around a button. Nothing looks or works differently, and a fix now reaches every addon at once.

## 2026.12.27.06
- **Restart the game once after this update** (a reload of the UI is not enough): LibFury has new files, and the game only finds new files when it starts.
- The skill that starts a fight now counts as a cast. The game only says you are in combat after that skill's first hit, so it was missed before. It is counted with the Crux or charges you held when you pressed it, and never as a missed light attack.
- Size: 2 more listeners outside a fight (your presses and your hits), only while a role toolset reads fights.
- Code tidy: LibFury's biggest file, 5,800 lines, is now 39 small ones, one per job. Nothing looks or works differently. Which file holds what is in docs/CODE-NOTES.md on GitHub.

## 2026.12.27.05
- A cast the game stopped before it went off (a stagger, a stun, an interrupt) no longer counts as a cast in the charge lines of **What to fix**. A Fatecarver beam that an enemy staggered used to count as one more cast at full Crux. If the charges did go with it, it still counts.

## 2026.12.27.04
- Rows of numbers in the role toolset windows (Your numbers, Enemy debuffs, Damage you take and the like) now have every second row shaded, so a name is easy to follow across to its number.

## 2026.12.27.03
- **Damage you take** now counts skills that cut damage taken for each Crux you hold, such as Runic Jolt and its morphs (2% per Crux while slotted). Each one is its own multiplier on top of Protection and champion stars, and it follows the Crux you hold at that moment. This changes the damage stopped and effective health numbers and "If base only" in the tank fight numbers. English game only for now.

## 2026.12.27.02
- **What to fix** now says what the Crux you held was worth, for tanks and healers. Each skill on your bars and each passive you bought that counts the Crux you hold gets its own line, for example "Runic Sunder: 3.6% of a possible 6% (Crux held: 1.8 of 3 on average)", with the game's own sentence about it underneath. Runic Jolt, Runemend, Runeblades and their morphs and the Healing Tides passive are found this way. English game only for now: in other languages the line still says how much Crux you held.

## 2026.12.27.01
- **Charges.** Tank, Healer and DPS Toolset now read the charges you build up and then spend on a skill: Crux, Molten Whip (Seething Fury), Bound Armaments and Grim Focus with its morphs. Nothing is read unless one of these skills is on your bars.
- **What you keep up** has a new line, **Charges**: one row for each of these skills on your bars with how many you have ("Crux 2 / 3"), green when there are enough for a full cast. It starts unticked.
- **What to fix** after a fight says how often a skill went off below full charges, with how many charges each time. For Fatecarver, Tentacular Dread and Molten Whip it also says about how much damage the missing charges would have added, worked out from the hits of those casts. It counts only the weaker casts, not the time it takes to make the last charge.
- **What to fix** also says when charges ran out unused, when Bound Armaments or Grim Focus sat full for more than a fifth of the fight, and, for tanks and healers, how much Crux you held on average.
- **Your trackers**: an effect that stacks shows its count after its name ("x3").
- Size: one more file, and a fight with one of these skills on your bars looks at your charges twice a second.

## 2026.12.26.07
- **Hits blocked** counts the right hits. A blocked hit that your shields soaked up whole now counts, and attacks you have never blocked since you logged in are left out, because most of them can't be blocked. A tank who blocked nearly everything could read 40%.
- A big hit of an attack that you had only blocked behind a full shield can now show as a late block in Missed blocks.

## 2026.12.26.06
- **A boss fight's numbers stop when the boss dies.** Adds that keep you in combat after that no longer count: not in the time, the damage, the healing, the taunts or the share of time an effect was up, in Tank, Healer and DPS Toolset. Before, they made a boss fight look longer and every per-second number lower. With several bosses the last one counts. A boss that only leaves for a phase is not dead. When a boss comes back or another one joins, the same fight goes on.
- **What you keep up** no longer lists a set as "off 0%" when what the set gives has a name of its own. Spell Power Cure shows as Major Courage. "What to fix" does not name such a set any more either.
- **What you keep up** and the "drops in" alert use the game's own end of an effect when that is later than the time in the skill's text. Minor Vulnerability and Minor Brittle could say 3 seconds with 20 left.
- **Group buffs**: long names fit, and the short names above the columns no longer touch.
- Size: a boss fight now looks at its bosses 5 times a second until it ends.

## 2026.12.26.05
- The encounter log switch is now two: **Encounter log in dungeons** (group dungeons and arenas) and **Encounter log in trials**. If you had the old switch on, both are on. Each is the same for all your role toolsets.
- A trial counts as a trial with a small group too.

## 2026.12.26.04
- The **All role toolsets** box has three more settings under Fights. **Shortest fight to keep** and **How many fights** each set Tank, Healer and DPS Toolset at once; the sliders in a toolset's own Fights box still change only that toolset.
- **Encounter log in dungeons and trials** is now one switch for all your role toolsets, shown in the same box and in each toolset's Fights box. The game has only one log, so one toolset with it on already logged every role. If it was on in any of them, it stays on.

## 2026.12.26.03
- **Open the fight when it ends** is now in the **All role toolsets** box too, under Fights: tick Tank, Healer or DPS to pick the roles in which the Fights tab opens after a fight. The switch in each toolset's own Fights box is the same list. What you had on stays on.

## 2026.12.26.02
- **No hitch at the start of a fight.** The rows of the role boxes (Battle Box, Group buffs, Enemy debuffs and the others) were made the first time a fight needed them. LibFury now remembers how many each box used and makes them ahead, a few at a time, while you are out of combat. The first fight after this update still makes them once.
- Rows without a tip no longer get mouse handlers.

## 2026.12.26.01
- **Less work while you play.** The boxes of Tank, Healer and DPS Toolset that are not on the screen, outside a fight or because they belong to a role you are not in, did small checks many times a second. Most of those are gone. What a box shows, and how often it updates, stays the same.
- The first time you switch to another role after login, its boxes can come up to a second later than before.

## 2026.12.25.09
- **Boss fights start fresh.** When a boss joins while you still fight trash, the trash ends there as its own fight and the boss gets a new one, in Tank, Healer and DPS Toolset. Before, the time and the percentages of the trash counted in the boss's fight. A boss that leaves for a phase and comes back, a second boss and adds stay in the same fight. A Qualification test is never cut.
- A boss that only stands nearby no longer makes a trash fight a boss fight ("Boss fights only", "Only in boss fights").
- What you keep up and the taunts that still run carry over into the boss's fight. With **Share my fight numbers** on, each player's totals start at the boss too.
- **Boxes make room for each other.** When a box grows over the one below it, like a long Enemy debuffs list over Set timers, the lower one slides down and goes back up when there is room. Your saved places stay as they are, and nothing slides while you move your boxes.
- Size: the watch for a boss and the sliding are new.

## 2026.12.25.08
- Tank Toolset keeps its fights again. With .07 a fight ended in a Lua error and did not get onto the Fights tab, because the fight record could not read the three new Battle Box lines.
- **Other tanks**, **Other healers** and **Other damage dealers** now stand under their own heading, **Your group**, at the end of the list of lines and of the box.

## 2026.12.25.07
- **Share your fight numbers with your group**, the same way in Tank, Healer and DPS Toolset. Turn on **Share my fight numbers** in the settings of your toolset (Share with your group). Group members who share too show up in your Battle Box during the fight, and the Fights tab gets a **Your group** part. A tank sends damage taken and how long the taunts held, a healer sends healing, shields and overheal, a damage dealer sends damage and boss damage. Nobody is ranked.
- It needs LibGroupBroadcast. With LibGroupCombatStats you also see the healing and damage that players share from other addons, with no switch to turn on, and with the switch on they see yours. Both are optional: without them everything else works as before.
- Restart the game once after this update: there is a new file.
- Size: the message, its reader, the lines and the texts in 7 languages.

## 2026.12.25.06
- A cast counts once, when the skill goes off. Until now every press the game reported counted, so pressing a skill again while it waited for the one before it added casts. Skills a minute, light attacks between skills and time casting in the Rhythm box, and what you keep up, now go by real casts.
- For addon authors, the fight reader has a new feed `cast` (slot, bar, ability id, slot name).

## 2026.12.25.05
- For addon authors, `LibFury.Cut(text, size, tail)` shortens a text between two letters, never inside one (a Russian letter is 2 bytes, a Japanese one 3).

## 2026.12.25.04
- Start here guides: when you leave a window that a guide opened by going to your inventory, the map or another game screen, the guide stays closed. It used to pop up by itself the next time you closed that window.

## 2026.12.25.03
- **New Start here guides** for every Fury addon use these new parts: a row of dots that shows where you are (click one to go there), one big line that says what a step is for, and a small plain line under every switch and button.
- A button that opens another window puts the guide away and brings it back on the same step when you are done.
- The last step lists what is on and what is off. Skip now goes there.
- Restart the game once after this update: there is a new picture file.
- For addon authors: `dots`, `idea`, `hint` and `recap` for a walkthrough, `T.WalkAway`, `T.Guide` and `Walk.Guide` (docs/CODE-NOTES.md).
- Size: the parts and texts of the guides, in 7 languages.

## 2026.12.25.02
- **Less work after login**: with more than one role toolset, only the boxes of the role you are in are made. The others are made when you switch to that role. Resize edges of a window, and the frame and corner of a box you move, are made the first time you need them. Nothing looks different.

## 2026.12.25.01
- **Finishers** are found in every game language. On a Russian and a French game some were missed (Killer's Blade, Reverse Slash). In every language, a heal or shield for someone under half health is no longer taken for a finisher.
- **Compare gear**: penetration past an enemy's armor (18,200) no longer turns green. Only the part that does something counts for the color.
- Set timers read a set's cooldown on a German, French, Spanish and Russian game too.
- Japanese and Chinese: class passives are read sentence by sentence, as in the other languages.
- For addon authors: new feed `statusGiven` (a status effect you put on an enemy), `Roles.Skills.SetFor(sk, name)` and `Roles.ENEMY_ARMOR`.
- Size: two word lists and the set lookup are new.

## 2026.12.24.15
- Three colors in chat and the hidden-gold mark are now defined once instead of written by hand. Nothing looks different.

## 2026.12.24.14
- The search box on the settings pages works. Typing in it gave a Lua error (Options.lua:35) and nothing was filtered.

## 2026.12.24.13
- Tidier code, nothing you see changes: every finding of the addon checker is fixed (long lines, a few crammed lines, a home-made copy helper, three functions written inside tables).
- The title bar icons and the role tabs get their click from a template, so opening a window makes fewer slow game calls. The hover tip checks whether its control went away ten times a second instead of every frame.
- For addon authors: `LibFury.Make(name, parent, kind, own)` makes a control from a template whose mouse handlers call the functions in `control.furyOn` (no SetHandler call per control). `T.Tab` takes the same `own` table as a third argument. `LibFury.Text.Trimmed(value)` trims any value to a string.

## 2026.12.24.12
- The boxes of the role toolsets do about half the work in a fight. With all 13 boxes on in a group of 12, the work fell by 46% for a tank, 52% for a healer and 60% for a damage dealer (measured outside the game). Your bars and gear are read once a second in combat instead of with every redraw, and the game is only told what changed in a box. The boxes look and act the same.
- Battle Box: Stamina and Magicka show how long they were low again. They showed "<<1>>, low <<2>>".
- Opening a fight's report from another addon works again. It gave a Lua error.

## 2026.12.24.11
- **Search box on every Fury addon's settings page.** It sits under the title and looks through that page: names, tips and the choices in lists. Boxes that hold a match open and show only what fits. Emptying the box (or Esc) brings the whole page back, and boxes you had open stay open. The search box on the left is still the one for the list of addons.

## 2026.12.24.10
- Minor Magickasteal is counted and named right again. It showed as Minor Fortitude.

## 2026.12.24.09
- **Battle Box**: two new healer lines. **Shields you gave** is the damage per second your shields absorbed, on you and your group. **Healing and shields** adds that to the healing that landed. Turn them on in Lines for Healer.
- For addon authors: new feeds `shieldGiven` (amount, skill id, player), `ownEffect` and `absorbed`.

## 2026.12.24.08
- On the game's settings page, a list with ticks stays open while you tick (roles, lines, parts of a fight). It closed after every pick, so you had to open it again for the next one.

## 2026.12.24.07
- **Each role keeps its own box settings.** In Tank, Healer and DPS Toolset, a change to a box in one toolset's settings also changed the same box in the other two: when it shows, its limits, sounds, layout and background. Now it stays in the role whose settings you are in.
- On/off settings of a box (Only in combat, Only in boss fights and so on) have the same list of roles as **Show it in**, so you can still set them for every role from one page. With one role toolset installed they stay plain switches.
- The outline and the dark background can be on in the roles you pick.
- A closed list of roles names the roles, on the game's settings page too, instead of "3 Entries Selected".
- **Defaults** on a settings page leaves the other roles alone. It reset some of their settings too.

## 2026.12.24.06
- **One HUD for Tank, Healer and DPS Toolset**: every box works in every role now. There are 13: Battle Box, Alerts, Target warning, Combat warning, What you keep up, Enemy debuffs, Set timers, Group buffs, Meter, Resources and horn, Rhythm, Taunt list and Your trackers. All of them live here once instead of in each toolset.
- In the settings of a box, **Show it in** picks the roles it is on in, and **Lines for Tank / Healer / DPS** picks what it shows in each of them. A tank can have the healing lines, a healer the damage lines, a damage dealer the taunt list. Lines made for the role come first in its list.
- With one role toolset installed, all 13 boxes and all their lines still work.
- **Outline in the role's color**: a soft glow around your boxes, blue for Tank, green for Healer, red for DPS. Each color can be changed. Off until you turn it on.
- **Fights tab**: each role can show the parts of the other roles too, such as the DPS sheets on a healer (Parts of a fight).
- The Test tab, the card list and the card work the same way in all three toolsets.
- What each part does (`/ftank guide`, `/fheal guide`, `/fdps guide`) lists every box with what it does.
- Compare gear works for tanks here too: a resistance past the cap no longer counts as better.
- Major and Minor buffs and debuffs are found in every game language. Protection was counted only in the English game.
- Needs one full game restart (new files).
- Size: the 13 boxes, the fight counter, the taunt tracker and the Fights tab moved here from the three role toolsets, which got smaller by more.

## 2026.12.24.05
- **/frole**: opens the toolset of the role you have selected (Tank, Healer or DPS). Every word of `/ftank`, `/fheal` and `/fdps` works after it: `/frole fights`, `/frole setup` and so on. `/ftank`, `/fheal` and `/fdps` always stay with their own toolset.
- **Follow my group role** is now on by default: with two or more role toolsets installed, each one shows its boxes only while you play its role. Turn it off above a toolset's window or in its settings. If you turned it off yourself, it stays off.
- **All role toolsets**: a new first box on the settings page of every role toolset. Each shared box and switch has a list there with Tank, Healer and DPS: tick the roles you want it in. The same lists replace the switches in the boxes further down. With one role toolset nothing changes.
- **Same places in these roles**: boxes that show the same kind of thing (Battle Box, alerts, what you keep up, enemy debuffs, set timers, trackers) share one place and size in the roles you tick. Off by default.
- **Reset places** (and a new install) puts the boxes that every role has in the same spot in all three toolsets, because only the boxes of your role show. Boxes you placed stay where they are.
- New shared pieces for the role toolsets: trackers, the Battle Box, the window with its tabs, the Overview, the Setup check, Learn, and the settings boxes every role has. Each of them had its own copy. Shared names now live here once, so they read the same in all three.
- More from Fury now lists Fury's DPS Toolset.
- Settings window: a list with ticks can show the names you ticked instead of how many (`multiSelectNames`).
- Needs one full game restart (new files).
- Size: the trackers, the window, the Setup check and the settings boxes moved here from the three role toolsets, which got smaller by more.

## 2026.12.24.04
- New shared pieces for the role toolsets: LibFury.RoleTest (the Qualification test, its cards and their codes) and RoleBox.Bar / Lines / Show / TextWindow, which Tank, Healer and DPS Toolset each had a copy of. Nothing changes in game. Needs one full game restart (new file).
- New shared pieces: LibFury.Text (names and texts without colors, icons or links) and LibFury.Fight.Target / BossNamed / BOSSES (the enemy to read: the first living boss, or else what you aim at).
- New shared piece: LibFury.Loadout reads your bars, worn sets, enchants, champion stars and mundus once, and reads again only when they changed. The set timers box uses it.
- New shared pieces in LibFury.Fight: the fightBreak feed, Record / Keep / Trim (what a kept fight starts with, and how many are kept) and Every (repeating checks of all toolsets on one game timer).
- New shared piece: LibFury.Roles.Toolset, the frame of Tank, Healer and DPS Toolset (saved settings, role, when a box shows, moving the boxes, Start here, the settings page and the slash command), which each of them had its own version of.

## 2026.12.24.03
- Fury-skinned buttons come from a template that carries their handlers, edge and fill: about 3 fewer SetHandler and 2 fewer CreateControl calls per button when a window is built. Buttons look and act the same.

## 2026.12.24.02
- Added T.KeepSize: a window can be resized and its size is remembered without a setting of its own. The gear set editor can be made taller.

## 2026.12.24.01
- Resize grips of every resizable window come from one shared template that already has their four mouse handlers (32 fewer handler calls per window when it is built). Nothing looks or works differently.

## 2026.12.23.14
- Move my windows: an open Tank, Healer or DPS Toolset window closes while you move things and comes back after Done or Esc.

## 2026.12.23.13
- Code tidy: two checks for functions that are always there removed (gear windows). README: the ZeniMax disclaimer the Add-On Terms ask for. Nothing changes in game.

## 2026.12.23.12
- New for addons: LibFury.RoleBox.SizeGrip, a corner you drag to size a box while it is being moved. The boxes of Healer Toolset and DPS Toolset have it through RoleBox.Frame.

## 2026.12.23.11
- Long lines wrapped (line breaks only). New shared pieces for the addons: LibFury.RoleBox.Label / Frame / Window (the box and window makers Healer and DPS Toolset each had a copy of), LibFury.TravelCost and LibFury.OnlinePeople (moved out of Guild Toolset). Nothing changes in game.

## 2026.12.23.10
- Code tidy only: LibFury.lua is split into one file per feature (Invite, Ready, Roles, Characters, RoleBox, Compare). Same code, same names. Needs one full game restart (new files).

## 2026.12.23.09
- Nothing changes in game. Twenty-one functions that nested four to six levels deep were untangled into smaller ones, and loops that searched for one entry became direct lookups, so the code is easier to read and check.

## 2026.12.23.08
- Nothing changes in game. The comments in the code were shortened and tidied; the longer explanations moved to docs/CODE-NOTES.md on GitHub.

## 2026.12.23.07
- New for the role toolsets: LibFury.Roles.Code (the verify-code maths), LibFury.Roles.TrimCards and LibFury.Clock. The Tank, Healer and DPS Toolsets each carried their own copy.

## 2026.12.23.06
- The "Fury's Command Center isn't installed" panel beside a window is now a window of its own, so its buttons and "Don't show again" can be pressed.
- Move my windows: the Esc and cursor-key hooks are only in place while the move screen is up, and are taken out again when it closes.

## 2026.12.23.05
- Set timers box: a used weapon charge or armour wear no longer makes it read all your gear again.
- Enemy debuffs and Set timers boxes do no reading or drawing while they cannot show.

## 2026.12.23.04
- Fights: the shared fight reader no longer makes a new table on every combat event when several boxes read the same events.
- Before the pull: an experience scroll, an Ambrosia or an event's experience buff no longer counts as food.
- Buttons and drop-downs fitted to their text have the right width on 1440p and 4K screens and at any UI scale.
- Lists sorted by LibFury can sort a date or an "ago" column by its real time (the addon hands the time over).
- New for addon code: T.TextWidth(label, text), LibFury.Ready.Food(), a second answer from T.SortRows' getValue. Only added.

## 2026.12.23.03
- Pop-ups: a question that comes up by itself no longer takes the keyboard, so the Enter you press to send a chat line can no longer answer Yes. Answer it with the mouse, or click the pop-up once and use Enter and Esc as before. A pop-up you asked for with a click or a typed command works as before.
- Faster first minute after a login or /reloadui: a window is made ahead of time only when this character opened it in the last 7 days. The settings window of an addon follows this rule now; other windows follow as their addons are updated.
- Made-ahead steps that cost almost nothing no longer hold up the others.
- New for addon code: L.Prebuild(steps, key), L.AfterLogin(fn, order), L.AskedFor(). Only added.
## 2026.12.23.02
- New: `/fcheck` (or `/furycheck`) tests the whole set. It lists LibFury and every Fury addon you have with its version, and says which are turned off, which did not load, and what each of those is missing: a library that is not installed, turned off, or too old.
- Only added.

## 2026.12.23.01
- Settings pages: the drop-down that switches between Fury addons no longer covers the end of a long page title. It sits on the Author and Version line now.

## 2026.12.22.04
- The short notes Fury's addons used to put in the game's corner alerts ("Your assistant isn't ready yet" and the like) now show in the shared alert stack, with the addon's icon and name, in smaller text that wraps. New for addon code: T.Note(text, level, ms).
- Only added.

## 2026.12.22.03
- Gear sets, carry kits and groups now live in LibFury, so Fury's Quality of Life can show them without Fury's Armory Toolset. Both addons use the same list. Sets made in the Armory Toolset are copied over once; the Armory Toolset keeps its old copy as a backup.
- Carry kits: a set that holds any number of pieces in any slots, for your bag (a training kit, say). Take it out of the bank and put it back in one click. It is never worn as a whole.
- Groups can be "Carry only": their sets may share slots, and the group is taken out and stored, never worn.
- Take out: moves a set's pieces from the open bank or storage chest into your bag without putting them on. When your bag is full it stops and names what stayed in the bank.
- Right-click a piece in your bag, bank or chest: "Add to <the set you used last>", "Add to a gear set..." (pick a set or name a new one) and "Remove from <set>". Needs LibCustomMenu.
- Gear keys 1 to 5 (Controls > Fury's Addons): give each a set, kit or group in its editor. A set or group is worn; a kit at the bank is taken out, or stored when it is in your bag.
- Only added.

## 2026.12.22.02
- Smoother first seconds after a login or /reloadui: windows made ahead of time are now made in smaller pieces, so the frame rate no longer drops while they are made.
- Prebuild steps may answer true to run again (a long job in small pieces). Only added.

## 2026.12.21.32
- Stealth mode: an account on your hidden list now hides its characters' names too, without typing them in. LibFury learns them when you log in on that account, and Fury's Character Toolset tells it the names it already knows.
- New LibFury:AddCharacterSource(fn). Only added.

## 2026.12.21.31
- Settings pages: no more "[LAM2] Setting a handler on a panel is not recommended" chat lines. The addon switch at the top of each Fury settings page now refreshes through LibAddonMenu's own "page opened" callback.

## 2026.12.21.30
- Text ids now start with SI_ like the game's own: SI_LIBFURY_... (thanks to Baertram). Nothing you see changes. Addons that use LibFury need their matching update.

## 2026.12.21.29
- New LibFury:AddTexts and LibFury:Texts: an addon can keep its texts in one table inside LibFury instead of one global string id per text. LibFury:Texts("LibFury") reads LibFury's own texts the same way. All old ids stay.
- Only added.

## 2026.12.21.28
- Fury's Character Tracker is now called Fury's Character Toolset in More from Fury and Better together. Its theme and one-window choices move to the new name by themselves.

## 2026.12.21.27
- Fury's Inventory Ledger is now called Fury's Inventory Toolset in More from Fury and Better together.
- New LibFury:MoveRenamed(table): settings saved under an addon's old name move to its new name once. The theme and one-window choices of the renamed addon move by themselves.

## 2026.12.21.26
- Numbers in the game's language: T.Num and the new LibFury.Num group thousands with the game's mark, LibFury.Decimal and T.Fmt set the decimal mark, LibFury.English turns a shown number back for sorting (list sorting uses it).
- Only added.

## 2026.12.21.24
- One window at a time: only an addon's main window counts. Start here, guides, settings windows and side windows no longer close other windows and are no longer closed (T.NotMain for addons).
- Decimals use the decimal mark of the game's language (T.Fmt; Compare gear and chart labels use it).
- More from Fury and Better together list Fury's Healer Toolset with its ESOUI page.
- Only added.

## 2026.12.21.23
- Before the pull: a line another Fury addon adds is asked for plainly (no protected call).
- Chart kit: a grid with an empty range or a step of 0 can no longer stall the game.
- Only added.

## 2026.12.21.22
- Role boxes (LibFury.RoleBox): the Enemy debuffs box and the Set timers box of Fury's role toolsets are drawn by one shared piece, and with more than one toolset installed each kind shows once (the toolset of your group role first). The same rule gives one warning for a heavy hit on you.
- Compare gear (LibFury.Compare): one shared part for the Setup check tab of the role toolsets.
- One check code for all roles (LibFury.Roles.AllCode, CheckAll): the newest card of each role in one code that any role toolset's verify command reads.
- Only added.

## 2026.12.21.21
- One window at a time: a new "One window at a time" box in every Fury addon's settings, next to Theme. One drop-down for all Fury addons and one for this addon only. Set to "Close the others", opening an addon's main window (the one with the title bar icons) closes the main windows of the other Fury addons. Pop-ups, copy windows and panels over the game stay open. Keep the others open is the default, as before; nothing is hooked until one is set to close. Only added.

## 2026.12.21.17
- Role toolsets: LibFury.Roles.CardLines(T) lists the newest Qualification Card of every installed role toolset, for the Test tab of each. Only added.

## 2026.12.21.16
- Role toolsets: one fight, every side. Each toolset can hand the others its lines about a saved fight (LibFury.Roles.Sides, LibFury.Roles.Pick), so the Fights tab of one toolset also shows what the other installed toolsets saved about the same fight. Only added.
- Characters (LibFury.Characters): one shared piece for the "All characters / This character only" choice in an addon's settings, with "Copy to all characters". Only added.
- LibFury.Roles.OpenFight(stamp, seconds) opens a saved fight in the role toolset that has it; LibFury.Roles.Build() gives the name of the loaded Armory Toolset build. Only added.

## 2026.12.21.15
- Better together lists two more links: Armory Toolset with Inventory Ledger, and DPS Toolset with Tank and Healer Toolset.
- The library's in-world start-up is registered once the add-on has loaded, not at file level.

## 2026.12.21.14
- Better together: every Fury addon's settings get a box, above More from Fury, that lists what this addon and each other Fury addon add to each other, with a ticked box when both are installed. Only links that work today are listed (T.TogetherLines; T.MoreOptions adds the box).

## 2026.12.21.13
- Role toolsets (LibFury.Roles): with two or three of Fury's Tank, Healer and DPS Toolset installed, each one's window gets a row of role tabs on top that switches between them, and one "Follow my group role" switch makes every toolset show its boxes only while your group role is its role. With one toolset installed nothing changes. Only added.

## 2026.12.21.12
- Jump icons without Fury's Command Center: with two or more Fury addons, every Fury window shows the others as small icons in its title bar (left-click opens, right-click for settings). With the Command Center installed nothing changes.
- `/fury` without Fury's Command Center: lists your Fury addons, and `/fury` with part of a name opens that one (`/fury stealth` and `/fury move` work too).
- One alert stack: the on-screen alerts of every Fury addon share one place, newest on top, three lines at most, each with its addon's icon and name. Before, each addon drew its own alert at the same spot, so two could overlap. Move my windows moves the stack.
- One welcome line: several Fury addons installed at once greet you with one chat line that names them, in place of one line each.
- Addon switcher: every Fury settings page has a drop-down with your other Fury addons' settings.
- For addon authors: LibFury:Installed, LibFury:JumpIcons, LibFury:PushAlert, LibFury:QueueWelcome, T.AddonSwitch, LibFury.all. Nothing removed; T.Alert, T.Welcome and T.TitleIcons take the same arguments.

## 2026.12.21.11
- Start here guides: the (suggested) tag on a switch can now follow a choice the player made earlier in the guide (an option's `suggested` may be a function). Nothing changed or removed; only added.

## 2026.12.21.10
- The same words after every Fury command: `move` (Move my windows) and `options` now work after any Fury addon's command, and the help lists word them the same way (T.SlashWord, T.SlashHelp). Nothing changed or removed; only added.

## 2026.12.21.09
- Chart kit: a text given a width is cut with "..." on one line instead of wrapping onto the line below.

## 2026.12.21.08
- Chart kit (LibFury.Chart): one way for Fury addons to draw bars, lines, marks and labels in their own theme colors. Marks differ in shape as well as color. Nothing runs until an addon makes a chart, and nothing changes for players.

## 2026.12.21.07
- Shared fight reader: an addon that starts listening while a fight is already running now gets the fight's start right away, with its real start time. Before, it missed that whole fight. Nothing changed or removed; only added.

## 2026.12.21.06
- Shared fight reader (LibFury.Fight), added feeds: your stamina and magicka, stunned, target changed, what lands on you (damage and heals), the damage you deal, and your pets' damage. Fury's Tank Toolset now reads its fights through it, like Healer Toolset, so two role toolsets ask the game once. Nothing changed or removed; only added.

## 2026.12.21.05
- **Windows made ahead of time.** New LibFury.Prebuild: a Fury addon can have a window built in small steps while you stand idle after a loading screen (one step every tenth of a second, paused in combat), so its first open no longer stutters. Opening it earlier finishes the steps at once. Settings windows can use it too (sw:Prebuild).
- Hover tips: a control that gets a new tip (a list drawn again) keeps its handlers and only changes the words. Nothing else changed; only added.

## 2026.12.21.04
- Smaller and faster to load: English texts load once (an English game read them twice before), translator notes moved to docs/lang-notes.txt on GitHub, one table per language file.
- Added (nothing changed or removed): 106 shared texts (LIBFURY_W_...) that every Fury addon uses for common words; LibFury.LANG (the game language, read once); LibFury.FONT_* font constants; LibFury.SvGet/SvSet for settings; LibFury.FIRST_SKILL_SLOT and ULT_SLOT; Theme.ThemeXml (the ESO theme for XML-made controls). Needs a full game restart (new file lang/strings.lua).

## 2026.12.21.03
- **Before the pull** (for Fury's Command Center): one tile shared by Healer Toolset and Tank Toolset. Out of combat, while you queue or are in a group inside a dungeon or trial, it names what is missing: food or drink (or less than 10 minutes left), a mundus stone, empty skill slots on a bar you use, empty champion slots (from 160 champion points). Dark everywhere else.

## 2026.12.21.02
- Full code review. Shared fight reader: a reader that stops listening from inside its own callback no longer makes the next reader miss that event; the ultimate feed only reports ultimate changes; the buff cache never keeps the unit under your crosshair (it changes without notice).
- Small safety fixes: a drop-down with no choices, the title icons before they are built, and the walkthrough's delayed Back.

## 2026.12.21.01
- **Shared fight reader.** Fury's toolsets used to ask the game for the same fight facts each on their own. LibFury now asks once and hands the answer to every Fury addon that wants it: fight start and end, your casts, deaths, bar and gear changes, your heals and hits, cast starts, effects on you and your group, and your ultimate. A unit's buffs and debuffs are read once for all Fury addons together. It listens only while a turned-on feature needs it. Healer Toolset uses it from this version on; Tank Toolset moves over later. Needs a full game restart (new file).

## 2026.12.20.04
- Start here walkthroughs: the Back and Skip buttons had no words. The game strings they used exist only on the login screens, not in the game.

## 2026.12.20.03
- ESO theme: item icons and other pictures in Fury windows are bright again. The game's window backdrop drew its dark middle over them; only its frame is kept now (the dark fill under it stays).

## 2026.12.20.02
- **Dates in every language.** New T.OsDate: os.date with the game's own day and month names (short names in the language files). Fury addons use it for dates on screen. English output is unchanged.
- **Smoother translations.** Sentences in German, French, Spanish, Russian, Japanese and Chinese that were joined from older pieces were reread and reworded so they read as one natural sentence (word order, agreement, counts, punctuation). English is unchanged.

## 2026.12.20.01
- **Windows open a little faster.** A Fury button with a hover tip now shows its tip from the hover handlers it already has, instead of adding two more of its own. Fewer handlers make the first open of windows with many buttons quicker (Armory Toolset's set edit window has 42 buttons). Buttons look and act the same.

## 2026.12.19.11
- **Texts cleaned up for translators.** Sentences that were built from several pieces are now one whole text each (with whole singular and plural versions), and names the game already has (gear slots, settings pages, qualities, weekdays and more) now come from the game itself, so every language shows the game's own word. Fewer texts to load. English reads exactly as before.

## 2026.12.19.10
- **Translations use the game's own words.** German, French, Spanish, Russian, Japanese and Chinese texts now use the exact terms the game's client shows for its menus, windows, items, stats and qualities (for example German "Fundbericht", Spanish "gremio"). English is unchanged.

## 2026.12.19.09
- ESO theme: the chosen settings menu entry is a plain light grey (the game textures in .08 showed teal).

## 2026.12.19.08
- ESO theme: the chosen and hovered entries in a settings menu use the game's own list highlights (the chosen entry still showed as a solid white bar in .07).
- ESO theme: striped rows are easier to see, and the window fill under the game's backdrop is as solid as Fury's theme.

## 2026.12.19.07
- ESO theme: windows get a dark fill under the game's backdrop, so windows behind them no longer show through.
- ESO theme: the chosen entry in a settings menu no longer shows as a solid white bar until the mouse passes over it.

## 2026.12.19.06
- **German texts reviewed.** German wording corrected after a review, so terms match the game's own German. Every English text now carries a short note for translators. English is unchanged.

## 2026.12.19.05
- **New: pick your theme.** Every Fury addon now has a Theme box in its settings: "Fury's theme" (navy and violet, as before) or the "ESO theme" (the game's own look: its window backdrop, tan text, the game's fonts and the game's stone buttons and text boxes). One drop-down sets it for all Fury addons at once, a second one for just that addon ("Same as all addons" by default). A new theme shows after a reload of the UI, and you are asked first. Nothing changes until you pick: everyone starts on Fury's theme.
- The sliders on the settings pages are now the game's own slider in both themes.
- For addon authors (only added, nothing changed): T.THEME / T.ESO, T.HEX (each color as RRGGBB), T.Font(font), T.Restyle(parent, styles), T.ThemeOptions(), and LibFury:GetAllTheme / SetAllTheme / GetOwnTheme / SetOwnTheme / ThemeFor.

## 2026.12.19.04
- **Button words always fit.** When a button's words are wider than the button (longer words in other languages), they now get a smaller size of the same font instead of being cut off. Words that fit look exactly as before, so English is unchanged. For addon authors: new T.FitFont(control, font, room) does the same for any label; nothing that was here changed (only added).

## 2026.12.19.03
- **Now in German, French, Spanish, Russian, Japanese and Chinese.** On a game client in one of those languages, every text the library shows (pop-ups, settings, Start here, Auto invite, More from Fury, Stealth mode) is in that language. The translations are new and machine-made: better wording is welcome. English is unchanged. For addon authors: nothing that was here changed (only added).

## 2026.12.19.02
- **Ready for other languages (nothing changes in English).** Every text the library shows (pop-ups, settings, Start here, Auto invite, More from Fury, Stealth mode) now lives in one file, lang/en.lua, instead of being spread through the code. A translation can later be added as lang/de.lua, lang/fr.lua and so on, without touching the code. All the English texts are exactly the same as before. For addon authors: nothing that was here changed (only added).

## 2026.12.19.01
- **Auto invite: only "The event's group" uses the event.** With an event pasted in Guild Toolset, Dynamic group, IA, Group and Trial used to borrow its group size and CP limit (people under the event's CP were not invited, even for a Group of 4). Now those picks ignore the event completely: Dynamic group fills to a full group, the others to 2, 4 or 12, and nobody is turned away for CP. The event's group still fills the event's size and checks its CP. With nothing picked yet, Fill to starts on Dynamic group.

## 2026.12.18.03
- **New names:** Fury's Armory and Fury's Tank Tools are now called Fury's Armory Toolset and Fury's Tank Toolset in the More from Fury lists and Command Center cards.

## 2026.12.18.02
- **More than one code ad in Auto invite.** Code ad is now a drop-down of your saved ads (up to 10). Under it: Add and Edit (both open a pop-up to type the ad in, with Default, Cancel and Save), Copy (puts the picked ad in the chat box; was Copy code ad at the bottom of the window) and Delete (asks first; hidden when only one is left). Your old code ad is Ad 1. Shows in Quality of Life's Auto invite window and Guild Toolset's Auto invite tab (one shared list). For addon authors: the Copy code ad button at the bottom of the panel (opts.buttons) is gone; Ad, AdText and SetAd still work on the picked ad.

## 2026.12.18.01
- **Jump to links in Fury main windows.** A main window whose list on the left has three or more groups gets a "Jump to" row under the search box: one link per group moves the list to it, and each group heading has a Back to top link. Quality of Life uses it. Nothing that was here changed (only added).

## 2026.12.17.10
- **Auto invite on the Group page looks like one piece.** The Auto invite button and its gear now sit together in one small box, so the gear clearly belongs to Auto invite.

## 2026.12.17.09
- **A "Fury's Addons" page in Controls.** Game menu > Controls now has a Fury's Addons entry under Keybindings. Click it to see the keys of every Fury addon you have, each under its own heading, and set them there. The headings and the keys under each go A to Z. Those keys leave the main Keybindings list. With libAddonKeybinds installed, its Addon Keybinds page shows your other addons' keys, and the Fury keys stay on this page. Keys you already set stay set. (Only added; nothing that was here changed.)
- **Review fix (ESOUI addon check):** the saved settings line is written the way the checker expects. Nothing changes in what the library does.

## 2026.12.17.06
- **Info pop-ups with one button.** A Fury pop-up that only tells you something now shows just its button (like "Got it"), with no Cancel next to it. Esc still closes it. Fury's Armory uses it. For addon authors: kind = "info" on T.Confirm (only added; nothing that was here changed).

## 2026.12.17.05
- **"More from Fury" in A-Z order.** The buttons and lines at the end of every Fury addon's settings and Start here pages now go A to Z.

## 2026.12.17.04
- **Fury's Armory in "More from Fury".** The list at the end of every Fury addon's settings page and Start here page, and the Command Center's "not installed yet" cards, now name Fury's Armory too.

## 2026.12.17.03
- **A list that keeps several picks stays open while you tick.** Each tick used to close it, so you had to open it again for every pick.

## 2026.12.17.02
- **Fix: several picks stay picked.** In a list that keeps several picks, ticking a second one unticked the first. Every pick now stays until you untick it.

## 2026.12.17.01
- **Pick several in one list.** Settings pages can now show the game's own drop-down that keeps several picks (each one ticked). Right-click it to tick all or clear all. Fury's Quality of Life uses it for Traits to keep. For addon authors: multiSelect = true on a dropdown, as in LibAddonMenu (only added; nothing that was here changed).

## 2026.12.16.01
- **Game pop-ups show in front.** Fury windows now sit on the same layer as the game's own windows (inventory, guild roster, mail), so the game's pop-ups (like Edit note, or the "open this website?" question), the chat box, menus and tooltips show over them and can be clicked. Clicking a Fury window still brings it in front of the other Fury windows.
- **Fury yes/no pop-ups** sit on the same layer as the game's pop-ups.
- **License file** on GitHub names LibFury on its first line.

## 2026.12.15.02
- **Slash commands set at load.** /fstealth and /furystealth are now set when LibFury loads, not when the file is read (ESOUI review). They work the same.
- **One less check.** The Auto invite button no longer checks that the game's group window exists; it always does.
- **License file** now names LibFury on its first line.

## 2026.12.15.01
- **Notes in boxes.** Guide and settings windows can put a note in a box of its own: a thin frame and a faint fill in blue, yellow, green or violet, with its own title. Each thought stands apart.

## 2026.12.14.03
- **Move my windows opens with the cursor.** Opened from the settings, the game counted leaving the menu as going back to the game and turned the cursor off, so the screen came up without the banner, the game's boxes or a pointer. The cursor now stays on until you press Done, Esc or the cursor key.

## 2026.12.14.02
- **Move my windows: one Esc ends it.** While the move screen is up, Esc and the cursor keys are handled by LibFury first: one press locks every window of every Fury addon and the game's boxes, and goes back to where you came from, the same as Done. Esc still closes an open pop-up first.

## 2026.12.13.07
- **New short name:** /fstealth turns Stealth mode on or off. It is only set when no other addon already uses it. /furystealth still works.

## 2026.12.13.06
- **New: Auto invite (invite by code)**, moved here from Fury's Guild Toolset so Fury's Quality of Life can show it too. Both addons show the same panel and share one setting and one listener, so nobody gets two invites. Your Guild Toolset settings (code, Fill to, kick offline) carry over.
- **Listen in:** pick the chats where typing the code gets an invite: All, Public chat (say, yell and every zone channel), and each of your guilds (their officer chat too). Whispers always count. The first time you tick Public chat with a short code, a one-time note explains what that means.
- **Code ad:** type your own line for Copy code ad. {code} becomes your code, so changing the code never breaks it. Default puts the first line back. A count shows its length (chat lines stop at 350).
- **Group page button:** Auto invite on the game's Group page: a button at the top right says Auto invite: ON, OFF or FULL. Click it to turn Auto invite on or off; the gear next to it opens Auto invite. It shows only while Auto invite is turned on in Quality of Life or Guild Toolset.
- For addon authors: LibFury.Invite (only added; nothing that was here changed).

## 2026.12.13.03
- **Now requires LibAsync:** a small library by votan, Sharlikran and Dack that many addons already use, so you may have it. In Minion, search for LibAsync (Minion 3 does not install libraries for you). Without it, LibFury and every Fury addon will not load.
- **Settings windows:** the menu rows below the first screen are now made through LibAsync, one row per step, as many steps each frame as your computer has time for (it was 8 rows per frame on every computer). Nothing looks or works differently.

## 2026.12.13.02
- **Smaller download:** the worn window texture is now a compressed texture (256 KB instead of 1 MB; it looks the same). Nothing else changes.

## 2026.12.13.01
- **Settings windows open faster, and stay fast as features are added.** The menu rows you see first are made in the click that opens the window; the rest are made a few at a time over the next frames, out of sight below. Before, every row was made at once (about 260 controls for Quality of Life). Nothing looks or works differently.

## 2026.12.12.08
- **Fixed: Move my windows could open without the mouse cursor**, so nothing showed until you pressed the cursor key. It now always opens with the cursor on.
- **Fixed: a Fury pop-up that opened by itself (like at login) had no mouse pointer**, and the pointer key did nothing. The pointer now stays on while a pop-up waits for your answer. For addon authors: T.ConfirmOpen() (only added).

## 2026.12.12.07
- **Move my windows ends as soon as you press Esc** (it waited for the screen to finish closing), so every window locks at once.

## 2026.12.12.06
- **Fixed: Done on Move my windows did nothing**, so you stayed on the move screen. The game windows' boxes covered the banner; the banner now sits above everything, and Done ends the screen itself (locks everything and takes you back) instead of waiting on the game.
- For addon authors: T.StopMoving() (and LibFury:StopMoving). Only added.

## 2026.12.12.05
- **Fixed: Fury's Command Center gave a UI error at login** ("Strip.lua:957: function expected instead of nil"). The new move and back-to-the-game helpers were not handed to the Command Center. They are now (this also fixes the Command Center's strip menus not going back to the game).

## 2026.12.12.04
- **Move my windows:** an addon can put its own button on the move banner (Quality of Life uses it for its Game windows switch). The Game windows button that opened the game's Edit HUD is gone: Quality of Life now shows the game's windows on the same screen.
- For addon authors: T.AddMoveButton(text, onClick, tip, width) (and LibFury:AddMoveButton). Only added: nothing an addon used before changed.

## 2026.12.12.03
- **Move my windows, for every Fury addon at once:** one screen that unlocks every Fury window on the game screen, from any addon, so you can place them all against each other. Done or Esc locks them and takes you back to the settings you came from. A Game windows button on its banner opens the game's own Edit HUD for the game's windows.
- For addon authors: T.AddMover(set), T.StartMoving(back), T.IsMoving() (and LibFury:AddMover, :StartMoving, :IsMoving). Only added: nothing an addon used before changed.

## 2026.12.12.02
- **Back to the game after a Fury pop-up:** Yes/No pop-ups (like Quality of Life's "Start the combat log?") turned the cursor on and left it up. After you answer, the cursor goes away and you play on, unless a window is open.

## 2026.12.12.01
- **Back to the game after a pick:** a pick in a menu on the screen, or a line an addon puts in your chat box, no longer leaves the mouse cursor up once you are done. After the pick, or once you press Enter or Esc in the chat box, the cursor goes away and you play on. A pick made in a window keeps the cursor, as before.
- For addon authors: T.BackToGame() and T.ChatThenGame(text, channel, target). Only added: nothing an addon used before changed.

## 2026.12.11.05
- **Important notices as pop-ups wait out a fight:** in combat the pop-up is held and shows when the fight ends. Several in one fight show as the newest, with "and N more" under it. The chat line still goes out at once.
- **No screen tint in combat:** any Fury pop-up that shows mid-fight leaves the violet screen tint off, so the fight stays clear. Out of combat it looks as before. (T.Alert has a new 5th argument, tint, to keep it.)

## 2026.12.11.04
- **Chat messages levels for every Fury addon:** each line an addon prints can now say what it is: important (a warning, something that needs you) or minor (a receipt of something done on its own). The player picks All, Important only or None for all Fury addons, for one addon, or for one feature, each "Same as" the level above it. Lines without a kind (answers to a command or a click) always show. Saved once per PC.
- **Important notices as pop-ups** (starts off): an important line also shows as the small Fury pop-up, even when chat is set to None.
- For addon authors: T.Chat(text, feature, kind), T.ChatAs(name, text, feature, kind), T.ChatShows, T.ChatLevel, T.ChatOptions() (the settings box) and T.ChatLines(feature, tip) (one feature's drop-down). Only added: nothing an addon used before changed.

## 2026.12.11.03
- **Drop-downs that take several ticks stay open.** Each line is now one of the game's own menu check boxes: tick as many as you like, then click anywhere else to close the menu. Before, the menu closed after every tick.
- **Fixed: Fury's Command Center gave a UI error on its Inbox tab** ("View.lua:382: function expected instead of nil"). The new list helpers were not handed to the Command Center. They are now.

## 2026.12.11.02
- **Fixed: buttons sized to their text could come out too narrow**, with the text cut off ("Copy for Dis"). The text is now measured on its own, not as it is drawn at that moment.

## 2026.12.11.01
- **New: one way to build lists:** drop-downs with a ticked pick (one tick or several), filters on the left and actions on the right, a search box, column sorting with arrows, rows picked with Ctrl-click and Shift-click, and actions on several rows run one at a time. Fury's addons use these from their 2026.12.11 builds on. Added only: nothing an addon already used was changed or removed.
- **Tidy:** the library's own version number matches the addon version again (it had stayed at 2026.12.08.04).

## 2026.12.09.01
- **Fixed: Fury's Command Center's Addons tab gave a UI error, and listed installed Fury addons under "More from Fury".** The 2026.12.08 builds dropped a field from the More from Fury list that the Command Center reads to tell which Fury addons you have. It is back.

## 2026.12.08.04
- **Tidy, nothing changes in the game:** removed leftover code a code checker (luacheck) pointed out in the settings window: a pop-up closing helper that no longer had anything to close, two names that were never set, and one double negative written the plain way. Nothing an addon uses was changed or removed.

## 2026.12.08.03
- **Version in the addon list:** the game's addon list now shows LibFury's version beside its name, like the other Fury addons.

## 2026.12.08.02
- **One version number:** the library's separate inner count (LIB 40) is retired. LibFury.LIB is now the same number as the library's version (2026120802 in that build). Nothing changes on screen.

## 2026.12.08.01
- **One window texture for all Fury addons:** the worn texture of every Fury window now lives here, once, and each addon stops carrying its own 1 MB copy. Addons from before today keep working.
- **Questions wait for the end of a fight:** a confirm pop-up that comes up by itself while you are fighting now waits until the fight is over, so it never takes your mouse and keyboard mid-fight. One you asked for with a click shows at once, as before.
- **Short slash commands are never taken from another addon:** each Fury addon has its own long command that always works, and takes its short one only when it is free.
- **The library no longer looks for other addons by name:** Fury's Command Center now hands itself to the library when it loads, instead of the library searching for it. Nothing changes on screen. One line stays for a while so a Command Center from before today still works.
- **Tidy:** the retired Fury's Addons Menu is no longer looked for.
- **Version numbers are now the date:** this build is 2026.12.08.01 (year, month, day, build of that day). Nothing else changes about updates.

## 1.0.7
- **Fixed: the resize grab areas were inside the window you see.** A Fury window's soft, faded border is drawn outside the window's real bounds, and only the real corner and edge took the mouse. The grab areas now sit in the faded border, on the edge you see, and nothing inside the window resizes it. The title bar moves the window.

## 1.0.6
- **Fixed: dragging a window by its title bar started a resize.** The resize grab areas reached 6 pixels inside the window, across the top of the title bar. They now sit on the edge itself: a thin band just outside it, with the corners as before. The title bar moves the window again.

## 1.0.5
- **One order for every Fury window:** the window you just opened, or clicked, is in front of the other Fury windows, whichever addon it belongs to. Their draw levels stay below the game's own tooltips and dropdown lists, so those still show on top.
- **Fixed in the Start here guides:** a long switch name with a (suggested) tag ran into the row under it. The row is now measured with the tag.
- The addons updated today use this; they need LibFury 1.0.5.

## 1.0.4
- **Suggested tags in the Start here guides:** an addon can mark a switch in its guide as (suggested). It is a word next to the switch, not a color, and the switch still starts off: nothing turns on unless you click it. Its hover tip says so.
- **Group headings:** a settings page, and the menu of the library's settings window, can now be split into named groups, with the boxes in each group sorted A to Z. Fury's Quality of Life 1.0.49 uses both.
- **A guide now also counts Esc as closing,** so an addon can tidy up after its guide however you close it (Fury's Tank Tools locks its on-screen pieces again).
- **Nothing changes by itself.** The addons updated today use these; they need LibFury 1.0.4.

## 1.0.3
- **First-time walkthrough:** a Start here guide that takes you through an addon's first settings one step at a time, with Back, Next and Skip, and real switches, sliders and lists that change the same settings as the addon's settings page. Fury's Guild Toolset 1.34.82 is the first to use it.
- **Nothing changes for the other addons.**

## 1.0.2
- **Start here in the settings window:** an addon that uses the library's settings window can show a Start here button in its title bar that opens the window's Overview page. Fury's Quality of Life 1.0.47 is the first to use it.
- **Nothing changes for the other addons.**

## 1.0.1
- **Stealth mode:** one switch for classes, streams and screen sharing. While it is on, every Fury addon writes the accounts and characters you list as "Hidden" (or leaves them out of lists), writes gold as •••, and the addons that mark themselves private stay quiet and closed. A "Stealth on" badge shows under the compass; drag it to move it. Switch: a key in Controls > Keybindings > Fury's Addons, /furystealth, /fury stealth, or Fury's Command Center settings > Stealth mode.
- **Saved settings:** the library now keeps its own (LibFury_Saved): Stealth on or off, your hidden list and the badge's place. They stay on your PC.
- **Off means off:** starts turned off; nothing is built until you first turn it on.

## 1.0.0
- **First release:** the shared code every Fury addon carried as its own copy (Theme.lua, version 32) is now one library. Nothing looks or works differently in the addons.

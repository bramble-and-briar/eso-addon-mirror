# Fury's Tank Tools changelog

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

# Fury's Tank Tools changelog

## 0.4.10 (test build, not released)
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

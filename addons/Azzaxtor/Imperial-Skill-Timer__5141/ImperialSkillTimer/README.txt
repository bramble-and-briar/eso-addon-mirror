IMPERIAL SKILL TIMER – README
=============================

INSTALLATION
------------
1. Copy the whole "ImperialSkillTimer" folder to:
   Documents\Elder Scrolls Online\live\AddOns\
2. On the character select screen open Add-Ons, tick "Imperial Skill Timer"
   and "Allow out of date add-ons".
3. Log in and type /ist test to see how it looks.


WHAT IT DOES
------------
* When you cast a skill, a bold gold number appears in the middle of its icon on the
  action bar, counting down how long the skill still lasts (the icon dims slightly so
  the number is easy to read). Nothing sticks out above the buttons, so the numbers
  don't overlap your bars. Prefer the old style (number above the slot)? /ist pos above
* Below 10 seconds it also shows tenths (e.g. 7.4).
* In the last 3 seconds the number and bar turn a muted orange and pulse softly
  (no harsh blinking).
* A draining gold bar runs along the bottom of the slot, and the slot dims slightly
  while the skill is active.
* When you swap bars, a small number above the slot shows how long the skills from
  the other bar still last.
* Every skill shows only ITS OWN duration: the one the game reports, or if the game
  doesn't report one, the longest time in the skill's description. Each recast starts over.
* Only for skills that have neither, the timer follows the effect the skill leaves on the enemy.
* For skills the game reports no duration for (e.g. Cephaliarch's Flail), the add-on reads
  the description and takes the longest time listed ("... Abyssal Ink for 20 seconds" = 20s).
  The timer appears as soon as you cast and starts over every time you recast.
* Buffs on you from sets and passives don't interfere with skill timers.
* Works for ultimates too.


DPS METER
---------
* A small Imperial window (left side of the screen) measures your damage in combat:
    big gold number = DPS
    below it: total damage | fight duration | critical hit percent
  Top right says "in combat" (green) or "last fight".
* Counts damage done by you and your pets. Healing and self-damage are not counted.
* A fight starts with your first hit and ends when you leave combat; the result stays
  in the window until the next fight.
* Nothing is written to chat; the result is shown only in the DPS window.


HOW TO USE THE DPS METER
------------------------
The DPS meter is on by default.
1. Copy the "ImperialSkillTimer" folder to AddOns and type /reloadui in game.
2. Look at the left side of the screen (a bit below the middle): a small window with a
   gold frame and the title "DPS". Until you hit something it says "Waiting for combat".
3. Hit anything (e.g. a training dummy): the window starts counting and shows "in combat".

If you don't see the window:
* Type /ist dps: chat shows the version and whether the window is on and visible.
* If it says "off":                  /ist dps on
* If it's on but you can't see it:   /ist dps center   (it appears in the middle of the screen)

Moving the window:
1. /ist dps unlock
2. Press . (period) to get the cursor and drag the window.
3. /ist dps lock

Window size (0.5 to 3, saved):
/ist dps 1.3     bigger
/ist dps 0.8     smaller
/ist dps 1       normal size


COMMANDS
--------
/ist test             test timers on all slots (to see the look and position)
/ist pos inside        number on the skill icon, back bar number small above the slot
/ist pos above         old style: numbers above the slot
/ist size 20          number size
/ist offset 10        moves the numbers up (positive) or down (negative)
/ist back on | off    small number for back bar skills
/ist dim on | off     dim the slot while the skill is active
/ist bar on | off     draining gold bar
/ist soon 3           seconds left when the number turns orange and pulses
/ist dps on | off     DPS meter on / off
/ist dps unlock       unlocks the DPS window; press . (period) for the cursor and drag it
/ist dps lock         locks the DPS window
/ist dps 1.2          DPS window size (1 = normal)
/ist dps reset        clears the current result
/ist dps center       moves the DPS window to the screen center (if you can't see it)
/ist dps              shows DPS meter status (version, whether the window is visible...)
/ist reset            resets all settings
/ist help             lists all commands in chat

All of these can also be changed in Settings > Add-ons > Imperial Addons
(requires Imperial Settings and LibAddonMenu-2.0).


KNOWN LIMITS
------------
* The DPS meter measures only your damage, not the whole group.
* With training dummies the fight lasts while you hit them; when you stop and leave
  combat, the result is locked.
* Skills with no duration and no effect (a pure instant hit) have no timer.
* If the game or another add-on already shows a number inside the slot, you'll see both.
  The game's built-in timers can be turned off in Settings > Combat (Action Bar Timers).
* If you use an add-on that changes or moves the action bar, the timers may not sit
  above the slots.

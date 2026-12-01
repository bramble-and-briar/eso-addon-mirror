IMPERIAL BOSS TIMER – README
============================

INSTALLATION
------------
1. Copy the whole "ImperialBossTimer" folder to:
   Documents\Elder Scrolls Online\live\AddOns\
2. On the character select screen open Add-Ons, tick "Imperial Boss Timer"
   and "Allow out of date add-ons".
3. Log in. The window appears in the top right.


WHAT IT DOES
------------
* Finds the bosses from the map markers of the zone you're in, so it works in every zone.
* Starts a 5 minute timer when a world boss's health bar disappears near you.
  For bosses that come in a group, the timer starts only when all of them are down.
* Alerts you 30 seconds before the respawn and when the boss is back.
* Puts circles around the bosses on the world map in the colour of their state
  (see COLOURS); hover a circle to see the state and the time left.
* Keeps the timers after /reloadui and after logging in again.


COLOURS
-------
YELLOW  the boss is alive and nobody is fighting it
GREEN   someone is fighting the boss (the window shows "Fight 63%" = health left)
RED     the boss is dead and the respawn countdown is running (blinks in the last 30 seconds)

The circles on the world map use the same colours. Hover a circle to see the state.
A fight is detected only when you're near the boss, i.e. when the game shows its health bar.


COMMANDS
--------
/wbt                    shows or hides the window
/wbt unlock             unlocks the window. Then press . (period) to get the cursor,
                        and move it or drag its edge to resize it
/wbt lock               locks the window
/wbt kill               manually starts the timer for the nearest boss, if the add-on missed it
/wbt clear              clears all timers in the current zone
/wbt time 306           default respawn time in seconds (306 = 5:06)
/wbt zonetime 420       custom time for the current zone only, e.g. for Southern Elsweyr
/wbt zonetime 0         clears the custom time for the current zone
/wbt alerts on | off    respawn alerts on / off
/wbt pins on | off      gold circles on the map on / off
/wbt bg 90              window background opacity (0-100)
/wbt reset              resets the window position and size
/wbt help               lists all commands in chat
                        (/wbt with anything unknown does the same)

All of these can also be changed in Settings > Add-ons > Imperial Addons
(requires Imperial Settings and LibAddonMenu-2.0).


KNOWN LIMITS
------------
* It only tracks bosses it sees near you. If a boss was killed while you weren't there,
  the add-on can't know when it died.
* It sees fights only near you. For a boss on the other side of the zone it can't know
  whether someone is fighting it.

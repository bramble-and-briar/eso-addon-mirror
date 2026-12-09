IMPERIAL UI SUITE – README
====================

All Imperial add-ons in one add-on: bars, minimap, world boss timer,
skill timer & DPS meter, chat, prices (TTC), group frames and a settings menu.


INSTALLATION
------------
1. Copy the whole "ImperialUISuite" folder to:
   Documents\Elder Scrolls Online\live\AddOns\
2. For the settings menu also install LibAddonMenu-2.0 (in Minion).
   Prices (TTC) need Tamriel Trade Centre.
3. On the character select screen open Add-Ons, tick "Imperial UI Suite"
   and "Allow out of date add-ons".
4. IF YOU USED THE SEPARATE IMPERIAL ADD-ONS BEFORE: disable them or delete their
   folders. Your settings are kept (Imperial UI Suite uses the same settings).
   If they stay enabled, Imperial UI Suite skips those parts and says so in chat.


TURNING PARTS ON AND OFF
------------------------
* /imperial > "Imperial UI Suite parts": untick the parts you don't use and click
  "Apply (/reloadui)". A disabled part isn't loaded at all.
* All commands work as before: /ibars, /imap, /wbt, /ist, /ichat, /ipc,
  /igroup, /imperial.

Below are the instructions for each part.


######################################################################

IMPERIAL BARS – README
======================

WHAT IT DOES
------------
* Same layout as the game: health (red) on top in the middle, magicka (blue) on the
  left and stamina (green) on the right below it.
* Imperial style: worn, scratched gold frames with arrows at the ends, and between
  magicka and stamina a medallion with a faceted diamond and a laurel wreath.
* Health shrinks toward the center; magicka and stamina drain toward the outer edges
  (they stay attached to the medallion).
* Every bar shows the exact value, e.g. 18,250 / 24,000.
* Bars fill and drain smoothly.
* Shown only while you play, not in menus.
* Damage shield: when you have a shield, a bright gold-white shield bar appears over
  the health bar, left to right. Its length shows how much shield you have compared
  to your health, and it shrinks as you take hits (no numbers, graphic only).
  When the shield is used up, the bar disappears.


TARGET BAR
----------
* When you target something, an Imperial target bar appears at the top center:
  name, level (plus CP and @name for players) and exact health (e.g. 30,000 / 42,000).
  The kind of target is shown only by the bar colour (no labels).
* Bar colour depends on the target:
    YELLOW  neutral NPC (e.g. a fisherman, animals that don't attack you)
    GREEN   friendly: quest givers, merchants, and players of your alliance
    RED     hostile: enemy NPCs and players of enemy alliances
* The bar shrinks toward the center as the target loses health. A dead target says "dead".
* The default target frame is hidden (a command brings it back).


YOUR DoTs ON THE TARGET
-----------------------
* Under the target bar is a row of icons with the effects YOU put on the target
  (DoTs, Abyssal Ink and similar), each in a gold frame.
* Under each icon is the bold time left (tenths of a second below 10s); in the last
  3 seconds it turns a muted orange and pulses softly.
* If an effect has stacks, the stack count is in the lower right corner of the icon.
* The effect that ends first is on the left.
* Effects from other players and effects without a duration are not shown.
* Note: ESO doesn't let add-ons draw above the enemy in the world, so the effects
  are next to the target bar.


COMPANION
---------
* When your companion is summoned, a small Imperial bar shows its name and exact
  health (e.g. 18,400 / 21,000).
* When the companion goes down, "down" appears in red next to the name.
* Without a companion the bar is hidden (except while unlocked, so you can place it).
* Moving it: /ibars companion unlock, press . (period), drag the bar,
  then /ibars companion lock.


RED CROSSHAIR IN COMBAT
-----------------------
* When you enter combat, the crosshair in the middle of the screen turns red
  (smooth colour change).
* When combat ends, it goes back to its normal white.


MERCHANTS
---------
* When you target an NPC who buys or sells (merchant, blacksmith, clothier, alchemist,
  chef, fence, stablemaster, innkeeper...), "Merchant" appears in gold next to the name.
* Guild traders are tagged "Guild Trader".
* Detected from the title the game shows under the NPC's name. Works on English,
  German and French clients.
* Players are never tagged.


TAUNT ON YOU
------------
* When your target is taunted ON YOU, a taunt icon in a gold frame and a countdown
  appear next to its name: "Taunt 11.4".
* In the last 3 seconds the text turns a muted orange and pulses softly: time to taunt again.
* While the taunt is on you, the target bar has a softly pulsing gold edge, so you can
  see the target is on you without reading the number.
* If the enemy is taunt immune (after several taunts in a row), it shows a grey
  "Immune 8.0" instead: how long until you can taunt it again.
* Taunts from other players are not shown (they're not on you).
* The taunt is not repeated in the DoT row.


COMMANDS
--------
/ibars unlock            unlocks the frame. Then press . (period) to get the cursor
                         and drag the frame where you want it
/ibars lock              locks the frame
/ibars size 350          width of one bar in pixels (everything else adjusts)
/ibars format cur        shows the value only: 18,250
/ibars format curmax     shows value and maximum: 18,250 / 24,000
/ibars format full       adds the percent: 18,250 / 24,000 (76%)
/ibars text on | off     numbers on the bars on / off
/ibars smooth on | off   smooth bar filling
/ibars default on        brings back the default game bars (then type /reloadui)
/ibars default off       hides them again (then type /reloadui)
/ibars reset             resets the bars to their default position (bottom center) and size
/ibars target on | off   target bar on / off
/ibars target unlock     unlocks the target bar: target something, press . (period)
                         and drag it where you want it
/ibars target lock       locks the target bar
/ibars target 380        target bar width
/ibars target name 26    target name size (default 20)
/ibars target info 18    size of the line under the name: level, CP, @name (default 14)
/ibars target default    shows / hides the default target frame (then /reloadui)
/ibars target reset      resets the target bar position, size and font sizes
/ibars dots on | off     your DoTs on the target on / off
/ibars dots below        icons below the target bar (default)
/ibars dots above        icons above the target name
/ibars dots size 30      icon size (16-64)
/ibars dots max 8        max icons in a row (1-16)
/ibars shield on | off   damage shield over the health bar
/ibars companion on | off   companion bar (name and health)
/ibars companion unlock      unlock the companion bar (visible even without a companion)
/ibars companion lock        lock the companion bar
/ibars companion 240         companion bar width (120-600)
/ibars companion reset       reset the companion bar position
/ibars reticle on | off  crosshair turns red in combat
/ibars merchant on | off "Merchant" tag next to vendor names
/ibars taunt on | off    taunt on you: icon with countdown next to the target name
                         and gold edge around the target bar
/ibars help              lists all commands in chat

All of these can also be changed in Settings > Add-ons > Imperial Addons
(requires Imperial Settings and LibAddonMenu-2.0).


KNOWN LIMITS
------------
* If you use another bar add-on together with this one, disable one of them so
  they don't overlap.


######################################################################

IMPERIAL BOSS TIMER – README
============================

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


######################################################################

IMPERIAL MINIMAP – README
=========================

WHAT IT DOES
------------
* Round minimap in an Imperial frame of worn gold: red rings, compass ticks,
  laurel leaves, gold corner ornaments and a gold direction marker on top.
* Uses the real map images from the game (the same as the world map), in zones,
  cities, delves and dungeons.
* Rotation: the map turns when you turn the camera with the mouse (and when your
  character turns). The top of the minimap is always where the camera looks, and the
  gold arrow in the middle shows where your character faces. N, E, S, W turn with the map.
  If you want the map to follow only your character, not the mouse: /imap follow player
* Pins: the minimap shows the same pins as the world map (M): quests, wayshrines,
  delves, dungeons, bosses, your waypoint, pins from other add-ons...
* Antiquities: after scrying, the dig site is marked on the minimap with a gold ring
  and a blue dot. When the dig site is far away, the marker sits on the edge of the
  minimap in its direction, so you know where to go.
* Your tracked quest and your waypoint stay on the edge of the minimap when they're
  far away, so you always see their direction.
* With Imperial Boss Timer installed, world bosses on the minimap get a coloured circle:
  yellow alive, green in combat, red dead.
* Group members are dots: blue for members, gold for the leader. When they're far
  away, the dot sits on the edge of the map in their direction.
* The name of the current map is shown under the frame.
* Mouse wheel zoom: press . (period) to get the cursor, then scroll over the map.
* Zoom is saved separately for each kind of place and doesn't reset:
    overland, city, delve, public dungeon, group dungeon.
  When you set the zoom in a delve, every delve after that uses the same zoom, while
  overland keeps its own. It's kept after /reloadui and after logging in again.


WORLD MAP FRAME (M)
-------------------
* When you open the world map with M, it has a gold Imperial frame:
  gold edges with a red band, rivets and diamonds with red stones, and in the corners
  gold plates with a red field and a gold diamond with a red stone.
* Turn it on / off with /imap worldframe on | off.


COMMANDS
--------
/imap unlock            unlocks the map. Press . (period) for the cursor and drag it
/imap lock              locks the map
/imap size 260          minimap size in pixels
/imap zoom 1.5          zoom for the kind of place you're in (higher = closer); the mouse wheel does the same
/imap zoom              shows saved zooms for overland, city, delve, dungeons
/imap worldframe on|off gold frame around the world map (M)
/imap rotate on | off   on = the map rotates; off = north is always up and the arrow turns
/imap pois on | off     world map pins on the minimap
/imap pinsize 1.2       pin size on the minimap (1 = normal)
/imap dig on | off      antiquity dig sites (gold ring with a blue dot)
/imap digsize 0.7       dig site marker size (1 = normal, smaller number = smaller)
/imap pins              lists all pins currently on the world map (for checking)
/imap follow camera     the map turns with the mouse / camera (default)
/imap follow player     the map turns only when your character turns
/imap group on | off    group members
/imap zone on | off     map name under the frame
/imap fix               if map tiles drift apart or rotate the wrong way while you turn,
                        this flips the rotation direction (type it again to undo)
/imap reset             resets the minimap position, size and all zooms to 1
/imap help              lists all commands in chat

All of these can also be changed in Settings > Add-ons > Imperial Addons
(requires Imperial Settings and LibAddonMenu-2.0).


KNOWN LIMITS
------------
* Because ESO doesn't tell add-ons in advance how map tiles rotate, the map tiles may
  drift apart while you turn the first time. If so, type /imap fix.
* Large quest areas (coloured circles on the world map) are not shown on the minimap,
  only pins and the antiquity dig site marker.
* If another add-on changes the look of the world map, the frame may not sit exactly
  on its edge; turn it off with /imap worldframe off.
* The game writes settings (and zoom) to disk on /reloadui or when you log out.
  If the game crashes or you close it with Alt+F4, the latest changes may be lost.


######################################################################

IMPERIAL SKILL TIMER – README
=============================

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


######################################################################

IMPERIAL CHAT – README
======================

WHAT IT DOES
------------
* Gold frame around the whole chat window (the same gold edge with a red band, rivets
  and diamonds as around the world map), with gold plates in the corners.
* Dark crimson background at 85% instead of the default black.
* Gold line under the tabs and the icon row.
* Gold frame and dark background around the text entry box.
* Everything is drawn UNDER the text, so nothing covers messages, tabs or buttons.
* The frame fades together with the chat when you're not using it, and comes back when
  you hover it or start typing.
* The frame follows the chat's size and position, so you can move and resize it as usual.


COMMANDS
--------
/ichat on | off         Imperial look on / off (off restores the default chat)
/ichat bg 85            background opacity (0 = transparent, 100 = solid)
/ichat frame 12         gold frame thickness (6-24)
/ichat fade on | off    the frame fades with the chat when idle
/ichat tabs on | off    gold line under the tabs
/ichat tabline 64       height of the gold line from the top of the window (adjust it
                        if it doesn't sit right under the icons, e.g. 40 or 70)
/ichat entry on | off   gold frame around the text entry
/ichat reset            resets all settings
/ichat help             lists all commands in chat

All of these can also be changed in Settings > Add-ons > Imperial Addons
(requires Imperial Settings and LibAddonMenu-2.0).


KNOWN LIMITS
------------
* It only changes the look for you; other players see your messages as usual.
* If you change the font size or UI scale in the game settings, you may need to move
  the gold line under the tabs with /ichat tabline.
* The game loads new textures (.dds) only after a full restart, not after /reloadui.


######################################################################

IMPERIAL PRICE – README
=======================

WHAT IT DOES
------------
* When you list an item at a guild trader, the add-on fills in the price for you:
  the "golden middle" of the TTC data: not too high, not too low.
* How the golden middle is calculated (per item):
    1. if TTC has both a suggested price and an average of real sales -> the middle of the two
    2. otherwise the middle of the TTC suggestion and the listing average
    3. otherwise just the TTC suggestion, the sales average or the listing average
  The price is never below the lowest or above the highest market price, and it's
  rounded to a "nice" number (e.g. 12,350 instead of 12,347).
* For stacks (e.g. 7x Dreugh Wax) the price is multiplied by the stack size.
* One line appears in chat: "Dreugh Wax x7: 66,150 gold (9,450 each)".
* If TTC has no data for an item, the price is left unchanged (chat tells you).
* Every item tooltip in your inventory gets an "Imperial price: ..." line, so you see
  the price before you even go to a trader.
* You can always change the price by hand before you confirm the listing.


COMMANDS
--------
/ipc on | off           automatic pricing on / off
/ipc adjust -5          sell 5% below the golden middle (sells faster)
/ipc adjust 10          10% above the golden middle
/ipc adjust 0           exactly the golden middle
/ipc chat on | off      chat line with the price
/ipc tooltip on | off   "Imperial price" line in item tooltips
/ipc check              TTC data for the last item you hovered
                        (everything TTC knows + the calculated golden middle)
/ipc help               lists all commands in chat

All of these can also be changed in Settings > Add-ons > Imperial Addons
(requires Imperial Settings and LibAddonMenu-2.0).


KNOWN LIMITS
------------
* Prices are only as good as your TTC data: update it regularly.
* Works with the default guild trader window. If you use AwesomeGuildStore or
  Master Merchant, they may also fill in prices: turn off their automatic price,
  or turn this add-on off with /ipc off.


######################################################################

IMPERIAL GROUP FRAMES – README
==============================

WHAT IT DOES
------------
* An Imperial window (gold frame, dark crimson background at 90%) with your group members.
* For each member:
    - role mark in a gold frame: shield = tank, cross = healer, sword = DPS
    - name, with a gold crown for the group leader
    - health bar in a gold frame with exact numbers (e.g. 31,200 / 42,000)
    - the bar is red, dark orange below 50% and orange below 25%
    - state to the right of the name: "in combat", "dead" (red), "far away", "offline"
* Dead member: grey bar, grey role mark.
* Far away (out of heal/support range): the whole row is faded.
* Offline: the row is even more faded, without numbers.
* Order: tanks, then healers, then DPS, by name.
* Top right: how many members are online (e.g. 5 / 6).
* Works for larger groups too (up to 12 members).


COMMANDS
--------
/igroup test            test group (see the look while solo);
                        type it again to turn it off
/igroup unlock          unlocks the window: press . (period) and drag it
                        (when solo, turn on /igroup test first)
/igroup lock            locks the window
/igroup scale 1.2       size of the whole window (0.5-3)
/igroup width 260       window width (180-600)
/igroup self on | off   include yourself in the list
/igroup bg 90           background opacity (0-100)
/igroup default on      brings back the default group frames (then /reloadui)
/igroup default off     hides them again (then /reloadui)
/igroup on | off        turns the window on / off
/igroup reset           resets the window position and size
/igroup help            lists all commands in chat

All of these can also be changed in Settings > Add-ons > Imperial Addons
(requires Imperial Settings and LibAddonMenu-2.0).


KNOWN LIMITS
------------
* The role is shown as the player chose it (Group Finder). If they didn't choose one,
  the mark is empty.
* "Far away" means out of the game's support range (about 28 m), not in another zone.


######################################################################

IMPERIAL SETTINGS – README
==========================

One settings menu for all Imperial add-ons.


HOW TO OPEN IT
--------------
* Settings (Esc) > Add-ons > "Imperial Addons"
* or type in chat: /imperial


WHAT'S IN THE MENU
------------------
Each Imperial add-on you have enabled gets its own section (add-ons that aren't
enabled are not shown):

* Bars           width, number format, smooth filling, shield, red crosshair in combat,
                 lock, target bar (width, name and info line size), DoT icons
                 (position, size, count), taunt, merchant tag, reset
* Minimap        size, zoom for your current place, rotation, follow camera or character,
                 pins and their size, dig sites and marker size, group members,
                 map name, world map frame, fix rotation, reset
* World Boss     show window, respawn time, alerts, map circles,
  Timer          opacity, lock, clear timers, reset
* Skill Timer    number size and height, back bar number, slot dimming,
  & DPS Meter    gold bar, when it turns orange, test timers,
                 DPS meter (show, size, lock, center, clear)
* Chat           Imperial look, opacity, frame thickness, fading,
                 tab line and its height, text entry frame
* Prices (TTC)   automatic pricing, price adjustment in %, chat line,
                 "Imperial price" in item tooltips
* Group          show, size, width, show yourself, opacity,
                 lock, default group frames, test group, reset

* Changes apply instantly (except those marked as needing /reloadui).
* All commands (/ibars, /imap, /wbt, /ist, /ichat, /ipc, /igroup) still work:
  the menu and the commands change the same settings.


MOVING WINDOWS
--------------
In the menu turn off "Locked" for that window, close the menu, press . (period)
to get the cursor and drag the window. Then turn "Locked" back on in the menu.


KNOWN LIMITS
------------
* Without LibAddonMenu-2.0 the menu doesn't appear (chat says the library is missing).

IMPERIAL GROUP FRAMES – README
==============================

INSTALLATION
------------
1. Copy the whole "ImperialGroupFrames" folder to:
   Documents\Elder Scrolls Online\live\AddOns\
2. On the character select screen open Add-Ons, tick "Imperial Group Frames"
   and "Allow out of date add-ons".
3. Log in. When you're in a group, the "Group" window appears on the left of the screen
   (in place of the default group frames, which are hidden).
4. When you're solo, type /igroup test to see how it looks (test group).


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

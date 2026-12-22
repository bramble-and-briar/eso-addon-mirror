GO BAG  v0.4.0  -  move a whole gear kit between characters in one go
=======================================================================

A "kit" is a named list of gear (armour, jewellery, weapons). Deposit the
kit from one character, withdraw it on another, and it equips itself.
Works for any role: tank, healer, DD, PvP. Kits are shared across your
whole account
(separately on each megaserver: NA, EU and PTS have their own kits).

INSTALL (PC/Mac)
----------------
1. Unzip. You should have a folder called GoBag containing GoBag.txt
   and GoBag.lua.
2. Put the GoBag folder in:
      Documents\Elder Scrolls Online\live\AddOns\
   (Mac: ~/Documents/Elder Scrolls Online/live/AddOns/)
   Also install the library LibCustomMenu (by votan) from ESOUI.
   Minion installs it for you automatically.
   If your Documents folder is synced by OneDrive, it may be under
   OneDrive\Documents instead.
3. In game: enable "Go Bag" in the Add-Ons menu, or type /reloadui.
Requires: LibCustomMenu 7.3.0 or newer.

SET UP A KIT (once per kit)
---------------------------
Wear the full build, then type in chat:
      /gobag addworn healer1
This records each piece AND the slot it goes in.

SWAP A KIT TO ANOTHER CHARACTER
-------------------------------
On the character wearing it:
   1. Type  /gobag deposit healer1   (away from the bank is fine)
   2. Open any bank or house storage chest. It takes the gear off and
      banks it, piece by piece.
Log onto the other character:
   3. Type  /gobag withdraw healer1
   4. Open a bank or chest. It pulls the kit out and equips it.

You type the command first because chat can't be used while the bank
screen is open in gamepad mode. The command waits up to 5 minutes for
you to open a bank. If you're already at the bank in keyboard mode, it
runs straight away.

NAMING KITS
-----------
- One word, no spaces. "/gobag addworn tank 1" makes a kit called
  "tank" (the "1" is ignored). Use tank1, tank-1 or tank_1 instead.
- Capitals don't matter: Tank1 and tank1 are the same kit.
- Names are shared by every character on your account, so give each
  build its own name. Suggested pattern: role + set or number, e.g.
     tank1   tank2   heal-zen   dd-nb   pvp-tank
- Reusing a name ADDS to that kit. Running addworn with an existing name
  while wearing a different build mixes the two. To rebuild a kit from
  scratch:  /gobag clear tank1   (then follow the prompt to confirm),
  then wear the new build and  /gobag addworn tank1
- Running addworn again on the SAME build is safe: it just refreshes the
  recorded slots.
- /gobag list shows every kit name and how many pieces it has.

ALL COMMANDS
------------
/gobag                    help
/gobag addworn <kit>      add everything you're wearing to a kit
/gobag list               list your kits
/gobag list <kit>         list the items in a kit
/gobag deposit [kit]      bank the kit (takes off worn pieces first)
/gobag withdraw [kit]     take the kit out of the bank and equip it
/gobag equip [kit]        equip kit pieces already in your bags
/gobag stop               cancel a move, or cancel a waiting command
/gobag clear <kit>        delete a kit list (your items are not touched)
If you only have one kit you can leave the name off.

Keyboard UI extras: right-click gear > Go Bag > add to / remove from a kit,
kit items get a gold tick, and kit items sort to the top of the bank.

GOOD TO KNOW
------------
- Withdraw checks you have enough free bag slots for the whole kit and
  won't start if you don't. Deposit needs only 1 free bag slot.
- Nothing is ever bound without your say: pieces that would become bound
  by equipping are left in your bags.
- If a move stops part-way (lag), run the same command again; it only
  moves what's still in the wrong place.
- Kits added before v0.3.0 have no slot info: equip by hand once, then
  /gobag addworn <kit> again.
- Kit lists save when you log out or /reloadui, so log out before
  switching character (normal character switching does this).
- Console: addons can only be installed from the in-game add-on menu,
  so this zip won't work there.

CREDITS & DISCLOSURE
--------------------
- Author: IF_Myante (design, in-game testing).
- The Lua code was written with an AI assistant (Anthropic's Claude),
  checked against the live ESO UI source (API 101051) and tested
  in-game by the author.
- Uses LibCustomMenu by votan for the right-click menu.

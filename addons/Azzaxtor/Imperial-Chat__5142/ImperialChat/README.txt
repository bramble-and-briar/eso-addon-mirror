IMPERIAL CHAT – README
======================

INSTALLATION
------------
1. Copy the whole "ImperialChat" folder to:
   Documents\Elder Scrolls Online\live\AddOns\
2. On the character select screen open Add-Ons, tick "Imperial Chat"
   and "Allow out of date add-ons".
3. Log in: the chat window gets the Imperial look.
   (If you use another add-on that changes the chat look, e.g. pChat or rChat,
   turn off its background change so they don't overlap.)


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

IMPERIAL MINIMAP – README
=========================

INSTALLATION
------------
1. Copy the whole "ImperialMinimap" folder to:
   Documents\Elder Scrolls Online\live\AddOns\
2. On the character select screen open Add-Ons, tick "Imperial Minimap"
   and "Allow out of date add-ons".
3. IMPORTANT: disable any other minimap add-on you use, so they don't overlap.
4. Log in. The minimap appears in the top right.
   After every update that adds new textures (e.g. dig.dds), fully restart the game.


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

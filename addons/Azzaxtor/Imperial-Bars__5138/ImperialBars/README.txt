IMPERIAL BARS – README
======================

INSTALLATION
------------
1. Copy the whole "ImperialBars" folder to:
   Documents\Elder Scrolls Online\live\AddOns\
2. On the character select screen open Add-Ons, tick "Imperial Bars"
   and "Allow out of date add-ons".
3. Log in. The bars appear at the bottom center, above the action bar, in place of
   the default game bars, which are hidden.

After an update that adds new textures (.dds), fully restart the game, not just /reloadui.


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

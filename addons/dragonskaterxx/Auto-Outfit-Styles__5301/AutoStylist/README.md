# Auto Stylist 1.0.0

## Quick start

Extract the AutoStylist folder into Documents/Elder Scrolls Online/live/AddOns. For PTS use pts/AddOns instead. Keep AutoStylist.txt directly inside the AutoStylist folder. No external libraries are required. Restart ESO after a fresh install.

Use the keyboard Outfit Station with a numbered player outfit. **Random** is the startup theme. Click **Cycle looks**, then **Preview look**. Use **Next look** to shuffle again. Choosing a theme keeps it active until you change it or reload the UI.

Review all slots and the total cost before applying in ESO. Auto Stylist previews changes only. Discard any unexpected edits.

## Panel and theme library

Drag the gold dots at the bottom right of the main panel or Theme Library to resize it proportionally. Each size is saved separately. Right-click the dots to reset that window. Drag sideways to continue enlarging the window near the bottom of the screen.

Click **Themes** to open the library. **Presets** holds all 90 original looks. **Races** and **Classes** add 10 and 7 broad choices respectively. Click **Favorite** beside any theme to keep it in **Favorites** across sessions. Use **Remove** to unstar it.

Search within the selected category, scroll one row at a time with the mouse wheel or use Previous and More to move eight rows. Click a name or press Enter for the first visible result to use it alone. Escape in the search field or X cancels an unfinished selection.

Hover over a preset for its design cue, an armor row for its family and source, or a color for its swatch. English names give the best matches. Each preset rotates three base palettes. Cycling favors fresh armor combinations and nearby dye shades, taking the last ten looks into account. The generator uses unlocked, eligible armor and ordinary unlocked dyes. It skips material-rank dyes, hide options, costumes and weapon styles. Small collections can repeat pieces and colors.

## Random

Click **Random** below Classes to shuffle armor from your entire unlocked collection. Every new look draws a coordinated palette from all 270 preset palettes. Hidden pieces, armor and dye locks, and weight choices stay in effect. Pick a named theme or blend to leave Random.

## Blending themes

Use the checkboxes on the right of the library to pick up to three themes across any categories. Click a numbered pick to remove it or Clear to start over. Click **Use blend**. Reopening the library keeps the active choice checked, even for a single theme. Check a second theme to build a blend, or click Clear to start over.

For example, check **Pirate** under Presets, **Dark Elf** under Races, then **Nightblade** under Classes. Pirate leads the chest, legs and primary dye. Dark Elf guides shoulders, belt and secondary dye. Nightblade guides the head, hands, feet and accent. With two choices, the first leads chest, legs and feet while the second leads the other slots. Dyes draw from both palettes. The station's eligible styles, unlocked dyes and your individual locks determine the actual result.

## Manual styles and hidden armor

While cycling with the wide preview button, click the eye to the left of any of the seven armor rows to preview hiding and locking that slot. The eye column uses a second native station dye control for the click. Outside cycling or in gold-square mode, the eye stages the change for the next preview. A slash marks a hidden slot. Click the eye again to restore the previous piece and lock state, or uncheck the lock to shuffle the slot again. A new weight choice applies to unlocked pieces. ESO must make the hide option available to your character.

Choose an unlocked armor style in the station browser or use the station Hide option on a slot. Auto Stylist checks the corresponding lock automatically. If the browser closed Dyes, press **Resume cycling**, then **Next look**. If Dyes stayed open, go straight to **Next look**. Uncheck a row to randomize it again. Opening the station with pending armor selections and pressing **Cycle looks** also imports compatible selections. The separate Hide Helm collectible outside the Outfit Station is independent.

Manual armor locks preserve the style and its material rank. Colors still follow the palette unless locked. Unrelated weapon changes, custom dye edits, cleared slots and unavailable styles can still pause cycling. Review these in ESO before continuing.

## Choose armor weight

Click **L** (light), **M** (medium) or **H** (heavy) between the slot name and armor icon. The white letter limits that slot to the chosen style weight for new looks. Select another letter to switch, or click the selected letter again for normal theme matching. A missing weight leaves the previous selection intact.

These choices last for the current outfit session. Locked pieces and hidden slots stay fixed until unlocked. Back can show earlier looks. Weight controls affect appearance only.

## Keep your favorite pieces

Check the boxes beside Chest and Shoulders to keep those styles while the other pieces change. Each of the seven armor rows locks its style independently. To keep dye colors, check Primary, Secondary or Accent. Check all three to cycle only styles.

Locks follow the displayed suggestion through Next look, Back and theme changes for this outfit session. Some materials display the same dye differently. Channels the piece cannot use stay unchanged. Uncheck a box to let that row change again.

After Back or a theme change, click Preview look to see the suggestion. Click a row name to search for it, and click it again to clear that search. Stop cycling restores the normal station layout and leaves the preview for manual editing.

The preview button and eye column temporarily use two station dye controls. Auto Stylist uses Dye All during that click and attempts to restore weapon colors and the previous tool afterward. Review your look, weapons and total cost before confirming in ESO. Discard unexpected edits. The add-on never submits a purchase.

## Commands

* /stylist toggles the panel inside the station and shows help outside.
* /stylist box switches to the original gold square. /stylist button restores the wide button.
* /stylist random, /stylist pirate or /stylist 1 through 90 selects a theme in the station. Outside the station the command queues it for the next visit within three minutes.
* /stylist cancel clears the queue. /stylist status reports the latest preview or error.

* /stylist audit scans the selected outfit at the station. It reports coverage in chat and writes a local inventory of usable armor and dyes, including unmatched collectibles, to SavedVariables/AutoStylist.lua on logout or UI reload. It sends nothing.

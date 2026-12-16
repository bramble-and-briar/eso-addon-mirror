Fleshspawn Focus Beta 2.3.1

This personal build checks the signed in ESO account before it starts.
Other accounts may see the addon listing and key binding, but the addon
stays inactive. This check cannot keep distributed source code private.

In the Hall of Fleshcraft in Ossein Cage, a skull and sound announce new
Fleshspawn. Look above your crosshair for the count. One add turns the
skull amber. Two or more turn it red because they can merge. You can keep
your aim on the boss. Everything runs inside ESO.

What the arrows show

Gold arrows pulse over six possible spawn areas when an add appears.
Their positions are estimates based on Shaper locations in encounter
reports and the arena layout. All six can appear for a single add.

A larger orange arrow briefly suggests a likely area if a Shaper was
linked to an early hit on a previous spawn in this pull. Random spawns,
overlapping casts and missing events can leave all the arrows gold.

A cyan arrow marks where a Fleshspawn recently hit you or a group member.
Hits close together are averaged for each add. The arrow moves on new hits
and expires after 1.35 seconds. Several can appear at once. A Fleshspawn
can be several meters from the impact. Adds that never land a detectable
hit have no cyan arrow. The arrows are drawn on your HUD as you turn
the camera.

Checking for direct positions

The addon automatically checks English Fleshspawn and Shaper unit tags
in Ossein Cage. The documented combat event has no coordinates. Whether
the game provides a separate usable tag here still needs a live test.

An experimental green arrow requires a matching combat ID and a moving
world position in the room. If the tag disappears, tracking stops.
A stationary Shaper near a known spawn area can also inform the orange
arrow if the Shaper ID matches a single recent spawn cast.

After a pull, type /flesh check. The first line shows detected spawns
and whether ESO supplied your own coordinates in the room. Tags and IDs
show how often an enemy tag appeared and could be linked to a combat ID.
Raw and World show results inside the room. Map shows visible map
positions and is diagnostic only. Separate from player excludes positions
identical to yours. Matched counts moving tags linked to a live Fleshspawn.
Multiple checks can refer to the same enemy.
Only cumulative counts are saved for this check. No names, combat IDs or
sampled locations are saved. Preview mode does not affect these counts.

Bright names and health bars turn on for all hostile NPCs while adds are
tracked. Your previous settings return when the count reaches zero, the
fight ends, or you leave Ossein Cage. Your group markers stay untouched.

The alert starts automatically in Ossein Cage. Type /flesh test outside combat to preview it. Use /flesh check after the fight to review tracking results.

Encounter reference credit goes to Asquart's Ossein Cage Helper. Camera projection reference credit goes to OdySupportIcons by Lamierina7.

Official disclosure

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

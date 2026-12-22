SPELLRADIUS 1.7.0
=================

When the tracked ability is used, SpellRadius captures the center in global map
coordinates through LibGPS2 when a valid Lib3D zone measurement is available.
The Lib3D origin is calibrated against ESO's actual player render position at
the instant of creation, preventing a bad zone origin from placing the wall
offscreen. If Lib3D or LibGPS is unavailable, raw world coordinates are used
automatically so /srtest still displays the wall.
The wall starts from the exact raw cast position. After 250, 750, or 1500 ms,
the addon reads the delayed map position and subtracts the exact raw-world
movement made since the cast. This reconstructs the original global cast point
even if the player kept moving. A successful calibration is a one-way promotion.
Death and resurrection clear every existing marker and reset the two-stage
sequence. Lib3D calibration is suspended for five seconds after death,
resurrection, or a portal so the old map position cannot pull a new wall back
to the player's pre-death location.
After loading screens and same-zone portals, the addon's 3D root origin is
refreshed with the same Lib3D calls as RdKGroupTool's Moving3DObjects.UpdateAll.
The refresh runs continuously and is retried during player activation.
Position diagnostics are available in chat with /srpos. No status square or
readiness label is displayed on the interface.
The wall remains visible for 22 seconds.
The wall uses one 3D TopLevelControl anchored once at the raw cast position.
Every post and ring is placed with a local meter offset around that parent.
ESO automatically compensates the top-level world anchor when its floating GUI
origin changes. Child positions are never recalculated from the player or the
camera; only vertical texture orientation is updated to keep lines visible.
The delayed activation callbacks that reset the world parent to (0,0,0) after
100, 500, 1500, and 2500 ms have been removed. They previously overwrote a
correct /srtest or spell anchor used during that startup interval. The refresh
function can no longer alter an active cast anchor.
The remaining camera-heading update has also been removed. Each vertical post
is assigned one fixed tangent orientation when created. No position or
orientation belonging to the wall is updated afterward.
The immutable raw cast center is now converted back to render space every
frame. This lets the visual anchor react immediately when ESO updates its
floating render origin after movement. The player's live position is never
read again, so this refresh cannot move the world-space center of the wall.
While no wall is active, the 3D parent and a raw/render position pair are now
prepared every frame. Casting consumes that sample only when it is at most
100 ms old, normally less than one frame. This avoids initializing the world
transform only after the spell event and does not use delayed map coordinates.
The addon also captures the raw/render position on the action-slot event itself.
If effect ID 88696 arrives later through EVENT_EFFECT_CHANGED, it reuses that
earlier action-frame position (up to five seconds) instead of sampling the
player at the delayed effect time.
The visual is now a 28-meter-radius sphere instead of a cylinder. Horizontal
cross-sections are placed every 3 meters and each ring radius is calculated as
sqrt(28^2 - height^2). The rings therefore shrink toward both poles, keeping
the lower and upper boundaries aligned when the cast point is above or below
the player. Small cap rings near -28 m and +28 m make both poles visible.
Depth-buffer occlusion is explicitly enabled on the 3D parent and every ring,
so solid keep walls and other world geometry can hide the parts behind them.
Every ring is also explicitly assigned to ESO's low/background render pass,
including pooled rings reused by a later cast. This prevents a child texture
from being composited as an interface overlay instead of being tested against
the scene depth buffer.
ESO only provides usable world depth to addon 3D controls when SubSampling
Quality is set to High. If rings still appear through walls, open Video settings
and set SubSampling Quality to High, then reload the UI.
Using the tracked ability a second time while the posts are active removes all
16 immediately. The next use creates a new set.

The sequence always resets to its initial state after 22 seconds. The next
recognized action will therefore create a new wall even if the second-stage
event was missed or the two learned IDs were reported in an unexpected order.

INSTALLATION
------------

1. Extract the archive.
2. Copy the “SpellRadius” folder to:
   Documents\Elder Scrolls Online\live\AddOns\
3. Lib3D and LibGPS are optional but improve conversion between zones.
4. Restart ESO or enter /reloadui.
5. Enable SpellRadius in the Add-Ons menu.

TEST COMMAND
------------

Enter /srtest in chat to create the line wall at your current position without
casting the ability. This verifies the native ESO 3D controls and continuous
world-to-render conversion.

ABILITY LEARNING
----------------

Enter /srlearn, then use the first-stage action followed by the second-stage
action. SpellRadius learns and saves both internal IDs automatically. The first
stage creates the wall and the second stage removes it.

/srlearn1 and /srlearn2 are also available to relearn one stage separately.

DEPENDENCY
----------

SpellRadius 1.7.0 can run without an external library. When Lib3D and LibGPS
are enabled, it uses their zone measurements with automatic origin calibration.

# Taunt Bars

Version 0.7.4 shows a countdown ring over up to eight marked enemies. The addon places a marker when you
cast a recognized taunt and starts the ring when the taunt lands. Renewing the taunt refills the ring.
It can also show other players' taunts when your game reports them.

## First start

1. Extract the TauntBars folder into Documents/Elder Scrolls Online/live/AddOns. Check that the manifest is
   at AddOns/TauntBars/TauntBars.txt. Install LibAddonMenu-2.0 if you want the settings menu.
   Restart ESO after a first install so it loads the textures.
2. Check that *Taunt Bars* is ticked in Add-Ons.
3. Aim at an enemy and taunt it. It gets a target marker, and the ring appears over its head. Right after a loading
   screen the rings take three seconds to start.

If another addon also changes floating target markers, test them together on a dummy first.
Use `/tauntbars off` to stop tracking and restore the default marker symbol if Taunt Bars hid it.

## What you see

| | |
|---|---|
| green ring | you have the taunt |
| ring in another color | another player or companion has the taunt |
| optional yellow and red | the taunt is running out (off by default) |
| red "!" | the taunt ran out |
| grey "X" | taunted too often, can't be taunted for a moment |

If you aim at an enemy that another tank has, a bar above the crosshair shows the name. A "?" after a name means it is
inferred from group roles. An enemy without a ring shows its timer there too, and in the small
list on the left. Enable the optional bar and list in settings.

## Change how the ring looks

`/tauntbars`, section **Ring**. The sample at the top counts down and shows every change at once, about as see-through
as the game will draw it.

- The dark-disc ring is included at full texture opacity. The game still draws it partly transparent.
- **Colors**: eight to choose from, for yourself, each other tank, and unknown players.
- **Size**, when it turns yellow and red, how long the "!" stays, and how often the ring changes.

The game uses pre-rendered textures for each second and color. The compact texture set is about 3 MB.
Older style and opacity selections migrate to the included style on login.

## Target markers

The game doesn't tell addons where enemies are, but it draws things over enemies that carry a **target marker** (star,
skull, ...).

- The addon puts a marker on the enemy you aim at **when you cast a taunt**. Taunts fly for 0.3 to 0.95 seconds, so the
  marker is there before the taunt lands, and you can turn to the next enemy right away. Enemies you taunted without
  aiming at them (with an area taunt) can get theirs when your crosshair touches them. **Your whole group sees these
  markers**. Only members with this addon see rings. You can choose
  which ones the addon may use, or switch marking off.
- New or scribed taunt skills are recognized by their description, or after you have used them once.
- **Which enemies get a marker** (settings, Target markers): all, *elites and bosses*, or *strong elites and bosses*.
  Small adds then don't use up markers. Bosses and side bosses always count. Everyone in the group who has the addon
  should choose the same, or their addon marks the small ones when they look at them.
- The game has **eight markers**, so at most eight enemies have a ring.
- *Hide the game's marker symbol* in the settings leaves only the ring over the head. It switches off the game's own
  setting for that. Type `/tauntbars off` before you delete the addon, so that your own setting comes back.
- The addon turns on the game setting that shows target markers on the compass. It sees there which markers are in use.

## In a group

This local-only build does not register, send or receive through LibGroupBroadcast.
Rings use events your own game sees. A question mark means the tank's identity was inferred.
ESO still shows normal target markers to the group.

## Commands

- `/tauntbars` opens settings with LibAddonMenu-2.0 installed.
- `/tauntbars test` checks tracking during the next 60 seconds.
- `/tauntbars status` shows recent taunts, marker timing and ring delays.
- `/tauntbars on` and `/tauntbars off` enable and disable tracking.

## Thanks

The idea of noticing compass pins is from HarvestMap (Shinni). Also learned from Untaunted, DebuffTracker and
CrutchAlerts. No code of theirs is included.

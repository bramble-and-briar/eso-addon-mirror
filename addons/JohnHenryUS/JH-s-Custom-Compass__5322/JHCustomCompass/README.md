# JH's Custom Compass

A compass-only customizer for the stock Elder Scrolls Online compass
by John Henry (@lowgenius NA).

## What it does

- Drag-move the compass, set width and height, lock/unlock toggle
  (`/jhc`, or the settings panel) — everything CompassMaintenance did,
  plus its overall compass scale and center-pin text scale.
- Center pin label: vertical offset, scale, hide entirely.
- Pin scale for the pins riding the compass.
- Bar opacity (compass only; the boss bar that shares the frame is not faded).
- Toggle for the cardinal letters (N/E/S/W).
- Settings panel under Settings → Addons → JH's Custom Compass
  (`/jhcsettings`). Settings are account-wide.

## Why the settings stick

The stock `CompassFrame:UpdateWidth()` resets the compass width on every
zone change and screen resize, and the stock style code re-applies the
compass templates (resetting the label) on platform/boss-bar changes.
JH's Custom Compass counters with a SecurePostHook on `UpdateWidth`,
event handlers that run after the stock ones, and a throttled guard on
`Compass:OnUpdate` that repairs any drift a few times a second. All
hooks are `SecurePostHook` — nothing taints the call stack.

## Compatibility

JH's Custom Compass should cooperate automagically with other mods —
it only customizes the stock compass, and it leaves other addons' pins
and pin sizes alone except to scale them on top, as described below.

**The one exception:** anything else that resizes or relocates the
compass is liable to clash. If another addon is also moving or sizing
the compass, the two will fight over the same frame — don't run two
compass movers/resizers at once, and turn off the compass move/resize
feature in the other addon (or in this one) if you keep both installed.

- Never sets pin dimensions or anchors; pin scale is applied with
  `SetScale()` on the pin controls, which composes with
  CustomCompassPins' own sizing instead of fighting it. After a resize
  it calls `COMPASS_PINS:RefreshPins()` so library pins re-lay out
  against the new width immediately.
- Native compass pins are positioned by the container from its width
  and follow resizes on their own.
- HarvestMap's compass pins ride the same container and are untouched.

## Tips

- **Put the compass text at the bottom instead of the top:** the
  center pin label normally sits at the top of the compass. To move
  it to the bottom instead, set **Label vertical offset** to **+80**
  (Settings → Addons → JH's Custom Compass, under "Center pin label").

## Say thanks

If you want to say thanks you can shoot me a tip via
https://paypal.me/JohnHenryUS

I'm also happy to accept random in-game gifts as tips — send them to
@lowgenius on the NA server. Thank you! All tips and gifts are
entirely voluntary and unlock nothing — every feature is free for
everyone.

If you want to help support the development of this and other ESO
mods, please see the mod's web page at ESOUI.

## Comments and suggestions

Comments are welcome, and so are suggestions for next-version
features — please leave them in the comments on the mod's ESOUI
page. No promises on any given suggestion, but that's where the
list for the next version comes from.

## Files

- `JHCustomCompass.txt` — manifest (APIVersion 101051, depends on LibAddonMenu-2.0)
- `JHCustomCompass.lua` — everything else
- `CHANGELOG.md` — release notes

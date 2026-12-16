# Ground Heal Markers (ESO addon)

Draws a glowing outline on the floor where ground heals and other helpful area abilities are placed: yours, and those of group members who also have the addon. The outline sits on the exact edge of the area, so you can see whether you're standing inside it. Since 1.5 the outlines lie on the ground and tilt with slopes.

## Install
1. Delete any older `GroundHealMarkers` folder, then copy this one to `Documents\Elder Scrolls Online\live\AddOns\`.
2. Install **LibAddonMenu-2.0**. Get it from ESOUI or Minion.
3. For group sharing: install **LibGroupBroadcast** (and the libraries it needs: LibAddonMenu-2.0, LibDebugLogger). Without it the addon works the same, minus sharing.
4. In game: Add-Ons → enable *Ground Heal Markers*. If it says "out of date", tick *Allow out of date add-ons*.

## Group members' areas (1.6, OFF for now)
**Switched off in 1.6.4.** All of this is built and tested but does nothing until it gets a LibGroupBroadcast id: put a free id (0-511) in `Share.PROTOCOL_ID` at the top of `Share.lua`, nothing else. While it's off, nothing is registered with LibGroupBroadcast, nothing is sent or received, ally guesses are off, and the settings section shows as a grey *Group members' abilities (OFF)* header with its settings hidden. Before publishing with it on, reserve the id on the wiki (see below).
Only the caster's own game knows exactly where an area was placed. So since 1.6 **your game tells the group**:

- When you place an area, its spot, size, facing, time left and look (color, fill, outline, glow) go to your group through **LibGroupBroadcast**. It uses ESO's own group data channel: no internet, nothing outside the game. One cast is 20 bytes.
- Group members who also have Ground Heal Markers (and LibGroupBroadcast) draw it **exactly where you put it**, about a second after you cast. Theirs come to you the same way.
- **How they look** (1.6.1): *Shared areas look* → *As their caster set them up* (default) draws them with the caster's own color, fill, outline and glow, exactly as on their screen. *My ally settings* draws them all with your *Ally fill opacity*, *Ally outline opacity* (up to 200%), *Ally marker opacity* and ally color instead. Your own fill and outline settings only apply to your own areas.
- Everyone in the group needs 1.6.1 or later: 1.6.1 ignores markers from 1.6.0, but a 1.6.0 marker can cause a Lua error on 1.6.1.
- Every shape works: placed circles, areas at the caster's feet, Combat Prayer's rectangle (sent when it fires, with its facing), Vigor bursts, and orbs (they keep flying from where they were cast). Rune/Channeled/Restoring Focus are only for the caster and aren't sent.
- A recast replaces that player's previous area, like in the game. Areas from a player in another zone are ignored.
- Settings → *Group members' abilities*: *Share my areas with my group* and *Show areas group members share* (both on). LibGroupBroadcast has its own settings page, where sending can also be turned off.
- `/ghm share` shows whether sharing is ready, and how many markers were sent and received.

Players without the addon aren't shown (*Guess areas of allies without the addon* is off by default).

**Before publishing on ESOUI:** LibGroupBroadcast message ids are shared between all addons and must be reserved on https://wiki.esoui.com/LibGroupBroadcast_IDs. No id is set or reserved yet. When you turn it on: pick a free block of 10 on that list (470-479 was free on 8 Dec 2026), add a row for the protocol `GroundHealMarkers` and one for the handler `GroundHealMarkers`, and put the first id in `Share.PROTOCOL_ID`. Everyone in a group needs the same id.

### 1.7.4: much lighter in big groups, and Lite mode
In a 12-player trial most of the addon's time went into one thing: every step a group member took near a marker made the learned ground there "new", so every marker redraw (orbs: every frame) worked the ground out again. Now:
- **Learned heights are kept** and worked out again at most every 1.5 s (the ground doesn't move; it only gets known a little better). Markers look the same as in 1.7.3.
- **Orbs** are fitted to the ground 20 times a second and slide along that fit in between, still moving smoothly every frame.
- **Only changes are sent to the game**: a quad whose position, size, tilt or texture piece didn't change isn't touched.
- **No fill quads at 0% fill** (the default), like the glow already had.
- **Fewer combat events**: the game now only sends the addon your casts beginning and your heals landing, instead of all your combat events. Heals and buffs on you are only listened to while the debug panel or `/ghm debug` is on.
- **Ability lookups** are remembered per ability id, instead of formatting names again on every event.

In a simulated 12-player trial (6 healer casts down, 11 group members walking), the addon's time per second went down about 7x, the updates sent to its quads about 3.5x, and its slow frames from about 1 in 5 to 1 in 36. (Simulated outside the game, so only the ratios mean something.)

**General > Lite mode** (or `/ghm lite`, off by default) goes further, for trials and slower PCs: still markers are fitted again every 2 s instead of 0.7 s, orbs 7 times a second instead of 20, learned heights at most every 5 s, group members' steps are read 2.5 times a second instead of 10, and *Bend over bumps* is off. Same markers and features; on ground nobody has walked yet they can take a moment longer to settle. In the same simulation it's about 17x lighter than 1.7.3.

### 1.7.3: morphs only
The base (unmorphed) skills were removed from the list: Grand Healing, Blessing of Protection, Healing Seed, Secluded Grove, Cleansing Ritual, Rune Focus, Hearthfire, Vitalizing Glyphic, Necrotic Orb, Vigor, Consuming Darkness and Siege Shield. Their morphs are still tracked. 1.7.1-1.7.2: sharper, smaller orb arrows.

### 1.7.0: orb direction arrows
*Instant and moving abilities > Direction arrows on orbs* (on by default) draws six arrows inside Energy, Necrotic and Mystic Orb circles, pointing the way the orb moves, in the marker's colour with a black outline. 1.6.9 added the Dragonknight Hearthfire, Fire Keeper and Hearth and Home.

### 1.6.7: Memory section
A new **Memory (learned ground)** section starts with a short summary and a *More info* dropdown (1.6.8) that explains what learned ground is, what it is used for, what is saved, what it costs and the limits. *Remember learned ground*, *Learn from group members* and the *Forget* buttons moved there from *Floor & slopes*. New: **Only learn in group instances** (always on while *General > Only in group instances* is on), a **Saved ground limit** slider (1-25 MB, default 5 MB; it was a fixed ~2.7 MB) and a **Saved right now** list of how much is saved for overland, delves, group dungeons, trials and arenas. Zones saved before 1.6.7 are sorted the next time you visit them. 1.6.5-1.6.6 added *Toggle all skills* and *General > Only in group instances*.

### 1.6.2: custom appearance per skill
In *Skills*, every skill now has **Custom appearance** under its checkbox and color. Its settings only show while it is on (1.6.3). Turn it on and that skill gets its own fill, outline (up to 200%), glow, bright glow, size, fade-out time and height, starting from the current main look. The main *Appearance* settings stay the look for every other skill. Turning it off goes back to the main look and keeps the custom values for next time. Group members who see your areas "as their caster set them up" see the custom look too. (*Hide behind terrain and objects* stays a single main setting.)

### 1.5.7: your setup as the defaults
New installs start with fill 0% (20% since 1.7.4, Echoing Vigor outline only), outline 200%, ally guesses off and Combat Prayer windup 0.35 s. *Bend over bumps* is marked work in progress.

## Floor & slopes (1.5)
ESO doesn't let addons ask where the ground is (there is no terrain-height or raycast function outside housing). So the addon **learns the ground**:

- Every 0.1 s it records where you stand, and where your group members stand. Only player characters are recorded, no companions, pets or targets. A spot is only recorded while that character is standing on it: never while jumping, falling or swimming, and for you never while mounted.
- Each recorded spot is one ground point. Around any spot, the addon fits the ground from the points near it, from close to far: within 2.5 m, then 5 m, then 16 m.
- Learned ground is saved per zone (not in houses). Places you play often are already mapped next time.

With that:
- **Jumping**: a cast mid-jump uses the floor under you, not your height in the air.
- **Aiming**: the camera's aim line is traced against the learned ground, so a placed circle lands where you aim, also uphill or downhill. Before, it landed too close, or too far, because the floor was assumed flat at your height.
- **Slopes** (*Tilt markers on slopes*, on): each marker is one texture tilted to fit the slope under it. With *Bend over bumps (tiles)* on (off by default since 1.5.6), markers on bumps, crests and ditches are cut into ~2 m tiles that each follow the ground under them.
- **Bridges, balconies, several floors**: points more than ~1.2 m apart in height are kept as separate floors. A circle stays on the floor it was cast on. Where the ground suddenly drops or rises by several metres (the edge of a bridge, the top of a wall), the circle continues flat instead of draping down.

The more you and your group have walked over an area, the better circles follow it. Where nothing is known yet, the ground is treated as flat at your feet, like before. `/ghm dots` shows the learned points around you.

### Slopes in 1.5.1: no more gaps
In 1.5.0, some clients (yours, if `/ghm probe` said *flat orientation not as expected*) drew markers on slopes as flat steps. Looking uphill, the steps showed up as level bands with gaps between them. 1.5.1 fixes this in three ways:
- **The check reads the engine correctly now.** ESO only updates a quad's axes once it has drawn it. The old check read them right away, got stale values and gave up. The new check runs over a few frames on an invisible quad at your feet. It runs once per session, or when you type `/ghm probe`.
- **A tilt that works on every client.** If the axes can't be set directly, tiles are tilted with the same function that turns the Combat Prayer rectangle. They follow the slope up and down exactly, and across the slope they use narrow columns, so any step is at most ~15 cm. Circles turn so they tilt straight up the slope, which keeps them a single smooth plane.
- **Outline tiles overlap slightly** (4 cm), so the outline has no breaks.

### 1.5.2: full tilt, no grid, hidden behind walls and players
- **Full tilt on clients like the live one.** The 1.5.1 probe showed that on the live client, the angle set with `Set3DRenderSpaceOrientation` is kept apart from the quad's axes. The axes stay as they are, and the angle is applied on top. So the addon now resets the angle to 0 and sets the axes itself. Each tile can then tilt along and across the slope at once. An even slope is one smooth quad, and on bumps the tiles meet with almost no steps (the dark wedges in 1.5.1 came from the one-way tilt). `/ghm probe` then says *slopes: exact (angles kept apart from axes)*.
- **No grid.** The fill tiles no longer overlap. Their 1 cm overlap, being see-through, was drawn twice and showed as a brighter grid.
- *(1.5.2 also turned on "Hide behind terrain and objects". 1.5.3 turns it back off, see below.)*

### 1.5.6: lighter by default
- **The jump and aiming fixes are always on.** They no longer depend on a setting; learning the ground runs all the time (it's a handful of table updates ten times a second).
- **Bend over bumps (tiles) is off by default** and was switched off once for existing settings. Markers are one tilted texture, fitted with about 25 ground lookups instead of up to ~170. The tiles were most of the cost you could notice.
- **Only player characters are learned from:** you and your group. Companion, pet and target learning is gone.
- *Follow the ground* is now called *Tilt markers on slopes*. Off draws markers flat at the ground height under them.

### 1.5.3: overlapping markers look clean again
- **Fixed draw order.** Each marker now has its own draw order, newer markers on top, with fill, then glow, then outline inside each marker. Before, tiles were reused from a shared pool and drew in whatever order those controls had been created. Where two tiled markers overlapped, each tile picked its own order, and the overlap looked blocky.
- **Depth test off again.** As far as I could find, ESO draws addon markers after the world, so walls and characters can't cover them with or without this setting. It only made markers test against each other, so two markers at the same height fought over the same pixels. It's switched back off once, and *Height above floor* goes back to 5 cm if 1.5.2 had raised it to 10.

In a simulated test (synthetic slopes and hills, walked paths, a bridge over a road), circles lay within about 1–2 cm of an even 23° slope and within roughly 10–25 cm of rolling hills. This was not checked in the game itself.

### If something looks off
- **Tiled circles look jagged or the outline breaks into pieces**: the texture pieces are mirrored on your client. Type `/ghm flipu`. If it is still wrong, type `/ghm flipu` again (back) and `/ghm flipv`.
- **Circles float or sink somewhere**: type `/ghm dots`. Walk around the spot a bit, or `/ghm forget` the zone if the saved ground there is wrong (e.g. after an area changed).
- **`/ghm probe`** tells how your client tilts the 3D quads, and prints the raw axes it read (grey line):
  - *slopes: exact*: the best case.
  - *slopes: tilted*: rectangles on slopes may be a few cm off.
  - *slopes: pitch tilt*: the fix above; smooth along the slope, tiny steps across it.
  - *slopes: stepped tiles*: only if you forced it (`/ghm mesh` or the *Slope drawing* setting).
- **Markers on a slope tilt the wrong way** (one side in the air, the other under the floor): this can only happen if `/ghm probe` adds *(flat quad axes can't be read)*. Type `/ghm tilt` with a marker on a slope. It cycles 4 guesses; keep the one where the marker lies flat on the ground. It's saved.
- **Still gaps or odd tilts**: type `/ghm mesh` to cycle the drawing method (auto → axes → pitch → stepped → auto), or pick it under *Slope drawing* in the settings.
- *Bend over bumps (tiles)* is off by default. Turn it on if you want markers to follow uneven ground closely; it costs some performance, most with many markers down.

## Commands
| Command | What it does |
|---|---|
| `/ghmsettings` | open the settings |
| `/ghm ui` | show/hide the debug panel |
| `/ghm test` | circle where you aim |
| `/ghm prayer` | Combat Prayer rectangle in front of you |
| `/ghm orb` | Energy Orb moving forward |
| `/ghm pulse` | Echoing Vigor burst around you |
| `/ghm debug` | print the ID and name of abilities you cast or receive |
| `/ghm lite` | turn Lite mode on/off (same as *General > Lite mode*) |
| `/ghm clear` | remove all circles |
| `/ghm toggle` | turn the addon on/off |
| `/ghm terrain` | how much ground is learned here and in total |
| `/ghm dots` | show/hide the learned ground points around you (white = solid, green = few samples, yellow = several floors) |
| `/ghm forget` | forget the learned ground of this zone |
| `/ghm probe` | re-check how your client tilts 3D quads (prints what it read) |
| `/ghm mesh` | cycle the slope drawing method: auto, axes, pitch, stepped |
| `/ghm tilt` | cycle 4 tilt-direction guesses (only needed if the probe can't read your client) |
| `/ghm flipu`, `/ghm flipv` | mirror the texture pieces of tiled circles (only if they look broken) |

## Debug panel
A small movable window (drag it while the cursor is shown) with:
- **Receiving**: every tracked heal ticking on you, who it's from, tick count, and **ON** while it's actively healing you.
- **BUFF**: tracked buffs/HoTs on you and the time left.
- **Circles**: every circle being drawn, **INSIDE/outside** for you, and your distance compared to its radius. It also shows how the circle lies on the ground: *slope N°* (one tilted plane) or *N tiles* (bent over bumps).
- **Ground**: learned points within 10 m, points learned per second, and whether you are *on ground* or *in the air*.
- Bottom line: zone, and how your client tilts 3D quads (see `/ghm probe`).

When you're inside a circle, its heal should show ON. If a circle says INSIDE but the heal says off, the circle is in the wrong place.

## Skills (max rank, from UESP)
| Skill | Radius | Duration | Shape |
|---|---|---|---|
| Grand Healing / Healing Springs | 8m | 10s | placed (28m) |
| Illustrious Healing | 8m | 15s | placed (28m) |
| Blessing of Protection / Combat Prayer | 8m wide x 20m long | 10s buff | rectangle in front |
| Blessing of Restoration | 8m x 20m (morph is larger; length read from the game) | 20s buff | rectangle in front |
| Healing Seed / Budding Seeds / Corrupting Pollen | 8m | 6s | placed (28m) |
| Secluded Grove / Enchanted Forest / Healing Thicket | 8m | 6s | placed (28m) |
| Cleansing Ritual / Ritual of Retribution | 12m | 20s | at your feet |
| Extended Ritual | 12m | 30s | at your feet |
| Rune Focus / Restoring Focus | 3m | 20s | at your feet |
| Channeled Focus | 3m | 25s | at your feet |
| Vitalizing Glyphic / Glyphic of the Tides / Resonating Glyphic | 15m | 15s | placed (28m) |
| Energy Orb | 8m | 10s | orb, 1.5 m/s forward (measured in game) |
| Necrotic / Mystic Orb | 8m | 10s | orb, 1.2 m/s forward (patch notes) |
| Vigor | 8m | 10s HoT | burst around you |
| Echoing Vigor | 15m | 16s HoT | burst around you |
| Consuming / Bolstering Darkness | 5m | 13s | at your feet |
| Siege Shield and morphs | 10m | 20s | at your feet |

For your own casts, the real radius and duration at your rank are read from the game when it reports them.

Recasting a skill replaces your previous marker for it, like the game removes the old area.

## Known limits
- Markers always draw on top of the world: walls and characters can't hide them (as far as I could find, ESO gives addons no way to do that).
- The ground is learned, not read from the game. In an area nobody has walked over yet, circles are flat at your feet until it gets mapped. Places only reached by jumping or flying aren't learned, and neither are steep cliffs nobody stands on.
- Very sharp ground changes smaller than ~2 m (a single step, a narrow ditch) are smoothed.
- Saved ground is capped at 40,000 points per zone and 120,000 overall; the zones you haven't visited longest are dropped first.
- Group members' areas only show if they have this addon and LibGroupBroadcast. They arrive about a second after the cast (the game sends group data about once a second, shared with other addons that use it), so they appear slightly after the area itself.
- Combat Prayer fires when the staff slams down, about 0.65s after the key press (measured in game). Until then the rectangle is faint and follows your character's facing. It locks when the heal lands, or after the *Combat Prayer windup* time. If it points the wrong way, use *Combat Prayer direction fix*.
- Placement with Quickcast off is untested.
- Skills are matched by English name and by ID. Some IDs are missing, so non-English clients may need entries under *Custom abilities*.

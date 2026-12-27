# Ground Heal Markers (ESO addon)

Draws a sharp outline on the floor where ground heals and other helpful area abilities are placed. The outline sits on the exact edge of the area, so you can see whether you're standing inside it. Outlines and fill lie on the ground: they follow slopes, stairs and bumps.

## Install
1. Delete any older `GroundHealMarkers` folder, then copy this one to `Documents\Elder Scrolls Online\live\AddOns\`.
2. Install **LibAddonMenu-2.0**. Get it from ESOUI or Minion.
3. In game: Add-Ons → enable *Ground Heal Markers*. If it says "out of date", tick *Allow out of date add-ons*.

### 1.10.3: Protect the Brood stays put
Its circle no longer follows you. It shows once, where you cast it, and fades.

### 1.10.2: casting while running and jumping
- **Areas dropped at your feet** (Standard of Might, the Templar rituals and focuses, Bolstering Darkness, the siege shields) land slightly behind you when you cast on the run, because the server knows your position a moment late. The marker now allows for that (0.07 s, measured with the standard in two clips: it was up to 1.1 m off at full sprint).

### 1.10.1: Standard of Might position
The game plants the standard about 1.5 m in front of you, not at your feet. The marker is now centred there. `/ghm debug` also prints the radius the game reports for a cast.

### 1.10.0: Standard of Might, Protect the Brood
Two Dragonknight skills are new, under *Skills > Dragonknight*, each with its own checkbox, color and appearance:
- **Standard of Might** (ultimate): 8 m around the spot where you plant it, for 16 s. The base skill and Shifting Standard are not tracked.
- **Protect the Brood**: shows its 12 m reach around you for a moment when you cast it, like Echoing Vigor.

### 1.9.2: orbs cast while jumping
The marker of an orb cast in the air could fly off another way than the orb. Usually the cast turns your character to the camera first, and the orb flies where the camera looks. Sometimes the character doesn't turn, and the orb flies the way it faces, up to backwards. The addon can only see which one it was just after the key press, so it now checks for a quarter of a second and points the marker the right way before the orb itself becomes visible. On the ground nothing changes.

### 1.9.1: clean fill, orbs cast in the air
- **No more shapes in the fill.** On uneven ground the fill could show a faint sunburst: rays, a brighter ring and a soft edge outside the outline. The game drew its triangles from a much too small copy of their texture, so their edges blurred over each other. The fill textures now only hold the full-size picture (as the orb arrows already did), so the edges stay sharp.
- **Orbs cast while jumping**: first try, see 1.9.2.

### 1.9.0: markers that really follow the ground
Until 1.8.1 a marker was one flat piece, tilted to fit the slope under it (unless you had turned on tiles). Real ground is hardly ever that even: on ramps, crests, ditches and stairs the outline floated over one side and cut into the other. And because ESO draws addon markers on top of the world, a line at the wrong height also looks shifted sideways.
- **The outline follows the ground.** Every piece of it sits at the learned height of its own spot, and tilts with the ground there.
- **The fill bends with it.** On uneven ground the fill is made of triangles that share their corners with the outline and with each other, so there are no gaps and no brighter seams. On even ground it is still one piece. (*Floor & slopes > Bend the fill over bumps*, on by default; it replaces *Bend over bumps (tiles)*. Off in Lite mode: there the fill is one flat piece, fitted better than before, and the outline still follows the ground.)
- **Better guesses where nobody has walked.** The marker carries on along the slope it has there, instead of going flat.
- **Bridges and ledges.** Heights are followed from the centre outwards, so a circle on a bridge or under it stays on its own floor.
- **Orb arrows tilt** with the ground under them.
- **Aiming** follows the ground along your line of sight, so fewer casts up a slope are drawn too near or too far.
- **Learned ground** is worked out a little more exactly, with less work.

Measured outside the game, with 2,160 markers on ground that was really walked in ESO (heights compared with the walked points):

| Off the real ground | 1.8.1 | 1.9.0 |
|---|---|---|
| Outline, typical | 17 cm | 1.3 cm |
| Outline, more than 25 cm off | 41% | 2.4% |
| Outline, typical, with 70% of the ground hidden from the addon | 16 cm | 2.9 cm |
| Fill, typical | 13 cm | 3.2 cm |
| Fill, more than 25 cm off | 33% | 8% |

What is left is mostly ledges and stacked floors several metres apart, where it isn't clear which floor a marker belongs to.

Cost: in the same simulated 12-player trial the addon takes about a quarter less time than 1.8.1, also in Lite mode, and placing a marker takes a fifth to a half less time, depending on the skill. It sends more small updates to the game (9,600 instead of 7,100 a second), because a bent fill has more pieces.

Removed: `/ghm flipu` (nothing needs it any more).

### 1.8.1: fixes itself after boss mechanics, lighter, smaller
- **Markers no longer vanish until you port out.** In a trial, some boss mechanics (a teleport to another platform, being thrown into the air or pulled, screen effects) could leave the game's 3D drawing for addons in a broken state with no loading screen in between. Only a loading screen rebuilt it, so markers stayed invisible until you ported out. Now the addon rebuilds its 3D drawing by itself when:
  - you jump more than 40 m at once (a teleport), or the zone changes without a loading screen,
  - the HUD comes back after a screen effect, a menu or a cutscene,
  - you are revived,
  - the 3D origin moves, the camera reads back far away, or the addon's window was left hidden,
  - you place your first marker after 15 s without any.
  
  It does this at most once every 2 s, and it takes a few milliseconds. If markers ever still go missing, type **`/ghm fix`** to rebuild by hand. The debug panel's bottom line shows how often it rebuilt and why.
- **Soft texture style removed.** The 1.7 ring textures are gone, along with the *Outline style* setting; outlines are always the sharp lines. The fill textures are half the size, with the same look. The addon folder went from 22 MB to 2.5 MB.
- **New defaults** (fresh installs only; your own settings are kept): fill 20%, outline 200% (stays solid through the first half of the fade), lines 15 cm, and Energy Orb, Necrotic/Mystic Orb and Echoing Vigor drawn as an outline without fill. Settings that 1.8.0 no longer used are removed from the saved file.
- **Lighter.** In the same 12-player simulation as 1.7.4, the addon's time went from 353 to 250 ms per simulated second (1.7.5, with one ring texture per marker: about 285), and the calls to the game from about 16,000 to 8,200 a second:
  - every quad of a marker is placed from one conversion of its centre, instead of one per quad;
  - an orb's outline uses fewer pieces (as in Lite mode), is fitted to the ground 10 times a second instead of 20, and skips a refit when it would move nothing by more than 1 cm;
  - a still marker's outline is only redrawn if its ground changed by more than 5 mm, and is fitted every 1 s instead of 0.7 s;
  - colours are only sent for the layers that changed, and fading goes in 2% steps;
  - outlines and glow at 0% get no quads at all;
  - learned heights are worked out again every 2.5 s instead of 1.5 s.
  
  In Lite mode orbs are fitted 4 times a second (was 7) and move 30 times a second instead of every frame; still markers stay at every 2 s.

### 1.8.0: crisp lines
The outline used to be one big ring texture (18 m across for an 8 m circle). When you look across the floor at a low angle, the GPU draws such a texture from a smaller copy of itself (mipmapping), and a thin ring in it smears. That's why outlines looked a little blurry, most on the far side of a circle.

Now the outline is drawn like **Breadcrumbs** draws its lines: a chain of thin, solid ribbons, each one flat quad lying on the ground.
- **Sharp at any angle and distance.** A ribbon's edges are the quad's own edges. Its tiny 64×64 texture only holds the line's cross-section, with a 2-texel soft edge so it doesn't look jagged, so there's nothing in it to smear. Far away a line gets thinner, not blurrier.
- **Same place as before.** The line lies just inside the area, with its outer side on the exact edge, so standing on the line means you're inside. Circles are made of 24-96 straight pieces (72 for an 8 m circle), never more than about 1 cm off the true circle. Rectangles are 4 straight sides with square corners.
- **Still lies on the ground.** The ribbons follow the same learned-ground fit as before: the tilted plane, or the bumps with *Bend over bumps* on.
- **Glow** (if you turn it on) is a soft band along the line, centred on the edge.

New under **Appearance**:
- **Line thickness (cm)**: 3-50, default 15. Also per skill under *Custom appearance*.
- **Dark edge on lines**: a thin black border along both sides, for bright or busy floors. Off by default.

Outline opacity: crisp lines are fully solid at 100%. Above 100% they don't get a second copy; they just stay solid longer while fading out.

Cost: a circle is now ~72 small quads instead of 1-2 big ones. The engine is only told about the ones that change, so a still marker costs about the same once it has settled. Orbs move every quad each frame. Lite mode uses fewer pieces (up to 64, within ~2 cm of the circle). (1.8.1 made all of this lighter; see above.)

### 1.7.5: cleanup
- Needs LibAddonMenu-2.0 version 43 or newer. LibGroupBroadcast is no longer listed as an optional library (group sharing stays off).
- Small code cleanups; nothing changes in game. Settings are kept.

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
New installs start with fill 0%, outline 200%, ally guesses off and Combat Prayer windup 0.35 s. *Bend over bumps* is marked work in progress.

## Floor & slopes (1.5)
ESO doesn't let addons ask where the ground is (there is no terrain-height or raycast function outside housing). So the addon **learns the ground**:

- Every 0.1 s it records where you stand, and where your group members stand. Only player characters are recorded, no companions, pets or targets. A spot is only recorded while that character is standing on it: never while jumping, falling or swimming, and for you never while mounted.
- Each recorded spot is one ground point. Around any spot, the addon fits the ground from the points near it, from close to far: within 2.5 m, then 5 m, then 16 m.
- Learned ground is saved per zone (not in houses). Places you play often are already mapped next time.

With that:
- **Jumping**: a cast mid-jump uses the floor under you, not your height in the air.
- **Aiming**: the camera's aim line is traced against the learned ground, so a placed circle lands where you aim, also uphill or downhill. Before, it landed too close, or too far, because the floor was assumed flat at your height.
- **Slopes** (*Follow the ground*, on): every piece of the outline lies on the ground under it, and with *Bend the fill over bumps* (on) the fill does too.
- **Bridges, balconies, several floors**: points more than ~1.2 m apart in height are kept as separate floors. A circle stays on the floor it was cast on. Where that floor ends (the edge of a bridge, the top of a wall), the circle carries on along the slope it has there instead of dropping to the floor below.

The more you and your group have walked over an area, the better circles follow it. Where nothing is known yet, the ground is treated as flat at your feet. `/ghm dots` shows the learned points around you.

*The notes on 1.5.1 to 1.5.6 below are history; tiles are gone since 1.9.0.*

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
- **Markers went invisible** (after a boss mechanic, a teleport, a cutscene): type `/ghm fix`. Since 1.8.1 this should happen by itself.
- **The fill on bumpy ground shows sawteeth, or orb arrows point backwards**: textures are upside down on your client. Type `/ghm flipv` (again to undo).
- **Circles float or sink somewhere**: type `/ghm dots`. Walk around the spot a bit, or `/ghm forget` the zone if the saved ground there is wrong (e.g. after an area changed).
- **`/ghm probe`** tells how your client tilts the 3D quads, and prints the raw axes it read (grey line):
  - *slopes: exact*: the best case.
  - *slopes: tilted*: rectangles on slopes may be a few cm off.
  - *slopes: pitch tilt*: the 1.5.1 fix; each outline piece tilts along its length, and the fill stays one flat, tilted piece.
  - *slopes: stepped pieces*: only if you forced it (`/ghm mesh` or the *Slope drawing* setting).
- **Markers on a slope tilt the wrong way** (one side in the air, the other under the floor): this can only happen if `/ghm probe` adds *(flat quad axes can't be read)*. Type `/ghm tilt` with a marker on a slope. It cycles 4 guesses; keep the one where the marker lies flat on the ground. It's saved.
- **Still gaps or odd tilts**: type `/ghm mesh` to cycle the drawing method (auto → axes → pitch → stepped → auto), or pick it under *Slope drawing* in the settings.
- **The fill looks too busy on rough ground**: turn off *Bend the fill over bumps*. The fill is then one flat, tilted piece; the outline still follows the ground.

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
| `/ghm fix` | rebuild the 3D drawing, if markers went invisible |
| `/ghm toggle` | turn the addon on/off |
| `/ghm terrain` | how much ground is learned here and in total |
| `/ghm dots` | show/hide the learned ground points around you (white = solid, green = few samples, yellow = several floors) |
| `/ghm forget` | forget the learned ground of this zone |
| `/ghm probe` | re-check how your client tilts 3D quads (prints what it read) |
| `/ghm mesh` | cycle the slope drawing method: auto, axes, pitch, stepped |
| `/ghm tilt` | cycle 4 tilt-direction guesses (only needed if the probe can't read your client) |
| `/ghm flipv` | turn the textures of orb arrows and bent fills upside down (only if they look wrong) |

## Debug panel
A small movable window (drag it while the cursor is shown) with:
- **Receiving**: every tracked heal ticking on you, who it's from, tick count, and **ON** while it's actively healing you.
- **BUFF**: tracked buffs/HoTs on you and the time left.
- **Circles**: every circle being drawn, **INSIDE/outside** for you, and your distance compared to its radius. It also shows how the circle lies on the ground: *slope N°*, and *±N cm* where the ground is uneven and the fill bends with it.
- **Ground**: learned points within 10 m, points learned per second, and whether you are *on ground* or *in the air*.
- Bottom line: zone, how often the 3D drawing was rebuilt and why (see `/ghm fix`), and how your client tilts 3D quads (see `/ghm probe`).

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
| Standard of Might | 8m | 16s | 1.5m in front of you |
| Protect the Brood | 12m | 6s buff | burst around you |
| Consuming / Bolstering Darkness | 5m | 13s | at your feet |
| Siege Shield and morphs | 10m | 20s | at your feet |

For your own casts, the real radius and duration at your rank are read from the game when it reports them.

Recasting a skill replaces your previous marker for it, like the game removes the old area.

## Known limits
- Markers always draw on top of the world: walls and characters can't hide them (as far as I could find, ESO gives addons no way to do that).
- The ground is learned, not read from the game. In an area nobody has walked over yet, circles are flat at your feet until it gets mapped. Places only reached by jumping or flying aren't learned, and neither are steep cliffs nobody stands on.
- Very sharp ground changes smaller than ~2 m (a single step, a narrow ditch) are smoothed.
- Next to a ledge or on stacked floors several metres apart, part of an outline can pick the other floor.
- Saved ground is limited in size (*Memory > Saved ground limit*); the zones you haven't visited longest are dropped first.
- Combat Prayer fires when the staff slams down, about 0.65s after the key press (measured in game). Until then the rectangle is faint and follows your character's facing. It locks when the heal lands, or after the *Combat Prayer windup* time. If it points the wrong way, use *Combat Prayer direction fix*.
- Placement with Quickcast off is untested.
- Skills are matched by English name and by ID. Some IDs are missing, so non-English clients may need entries under *Custom abilities*.

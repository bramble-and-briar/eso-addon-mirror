AI disclosure: Developed by @mettaleggroll with assistance from
ChatGPT (Codex), including AI-generated code and translations.
The counter artwork was created using AI image generation.

Corpse Tracker 0.5.5 | PC/Mac beta
Requires LibAddonMenu-2.0, AddOnVersion 43 or newer, installed separately.

Corpse Tracker estimates how many Necromancer corpse resources you have
and how long until the next one expires. The interface follows the ESO
client language and falls back to English.

Install or update

1. Install and enable LibAddonMenu-2.0 (AddOnVersion 43 or newer).
2. Replace the old CorpseTracker folder in Documents/Elder Scrolls Online/live/AddOns/.
   Keep your SavedVariables. Check that the manifest is at
   AddOns/CorpseTracker/CorpseTracker.txt with no extra folder level.
3. Restart ESO. Open /crpst settings or right-click the counter.
   Drag the counter while unlocked. Lock its position in settings.

Reading the counter

- The number covers your selected sources. The compact display stops at
  6 and keeps tracking the remaining resources.
- ~4.2 means about 4.2 seconds until the next estimated expiry.
- ? flags uncertainty. A positive count cannot guarantee a valid target.
  Zero only covers the sources you selected.

On a fresh install, Light mode shows Blastbones and Flame Skull. You can
also select Skeletal Mage, Spirit Mender, Bone Armor, Malevolent Promise,
Banner with Necromancer Class Flourish, Ghostly Embrace and slain enemies.
Each switch covers recognized morphs. Changes apply immediately.

Range and consumption

Light uses the radius of Bitter Harvest, Deaden Pain or Necrotic Potency
on the active bar for your own corpses with known positions. Otherwise it
uses Siphon range. If ESO gives no usable Harvest radius, Light falls back
to the Siphon filter. Unknown positions keep their time-based estimate.

With both skills on the active bar, Harvest takes priority. Hover over the
counter to see the radius and any additional selected corpses of your own
within Siphon range. A target check for Siphon alone cannot add an enemy
to the Harvest count. Switching bars or moving out of range keeps unspent
corpses until expiry. Extended retains your selected filter.

These are distance estimates. Facing, terrain and stale positions can
affect which targets you can use. The add-on requests world positions only
for your character and your own pets. 

The tracker recognizes Siphon, confirmed Graveyard consumption, Blood
Sacrifice, Enduring and Renewing Undeath, base Restoring Tether, Bitter
Harvest, Deaden Pain and Necrotic Potency. A single Harvest cast can
consume multiple resources. The display limit is independent of spending.

Slain enemies are experimental and off by default. Enable this source in
settings. With Siphon alone on the active bar, the tracker can show one
possible enemy corpse. With Bitter Harvest or a morph on the active bar,
it estimates nearby corpses from recent deaths and your movement. The
death event gives no enemy coordinates. Group kills may be missed.
Base Spirit Mender, some Bone Armor morphs and early summon replacements
have limited coverage. Extended mode is experimental.

Reporting a problem

Leave a comment on the ESOUI page with the version, selected sources,
skills, what the counter showed and what happened. Include the timing
if possible. Recording is optional.
https://www.esoui.com/downloads/info4941-CorpseTracker.html

/crpst test starts a new recording and clears the previous one.
/crpst mark LABEL adds a note. Use /crpst test again to stop, then
/reloadui to save. Recordings stop at 15 minutes or 30,000 extended
events. The regular log retains the latest 6,000 entries.

Review SavedVariables/CorpseTracker.lua before sharing any excerpt.
It can contain account and character names, game IDs and positions.
Nothing is uploaded automatically.

Credits

LibAddonMenu-2.0 by sirinsidiator and Seerah provides the settings panel.
https://www.esoui.com/downloads/info7-LibAddonMenu-2.0.html
The Unofficial Elder Scrolls Pages (UESP) provided reference ability IDs
for skill lookup. The add-on also uses ESO client data and in-game tests.
https://eso.uesp.net/

ZeniMax notice

This Add-on is not created by, affiliated with or sponsored by
ZeniMax Media Inc. or its affiliates.
The Elder Scrolls® and related logos are registered trademarks or trademarks
of ZeniMax Media Inc. in the United States and/or other countries.
All rights reserved.

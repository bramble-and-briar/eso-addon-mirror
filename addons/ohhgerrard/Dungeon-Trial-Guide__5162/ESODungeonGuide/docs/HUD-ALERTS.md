# HUD cast alerts — 2026-12-02

Enabled by default, independent of theme and encounter cards. Settings provides
an on/off switch, alternating four-second Block/Interrupt tests, and a 30-second
Move HUD alert preview. Drag the preview once; its position saves account-wide
in ESODungeonGuideSaved.hudAlerts. Escape ends a preview. Settings also saves its
own position. Normal combat banners are 460 × 76, click-through, with no focus
grab or chat post. Both themes use the same detection and saved position.

## Evidence and coverage

These are researched mappings, not a claim of universal coverage or live combat
validation. Sources were read on 2026-12-02. A source's commit date does not prove
every mapping still matches the current client. Factual IDs are used in an
original implementation; no third-party alert code is distributed.

Block mappings and fallback durations: [LuiExtended AlertTable](https://github.com/ArtOfShred/LuiExtended/blob/fbc13c32781244758b953e818430cb7ad3a18c93/LuiData/AlertTable/AlertTable.lua), commit dated 2026-11-18.

Interrupt mappings and event handling: [CrutchAlerts AbilityData](https://github.com/Kyzderp/CrutchAlerts/blob/9c84add2bd36c7c7cceb9e9234721f7cdf9583ab/alerts/AbilityData.lua), [ProminentV2](https://github.com/Kyzderp/CrutchAlerts/blob/9c84add2bd36c7c7cceb9e9234721f7cdf9583ab/prominent/ProminentV2.lua), [Events](https://github.com/Kyzderp/CrutchAlerts/blob/9c84add2bd36c7c7cceb9e9234721f7cdf9583ab/alerts/Events.lua), and [Cloudrest](https://github.com/Kyzderp/CrutchAlerts/blob/9c84add2bd36c7c7cceb9e9234721f7cdf9583ab/zones/trials/cloudrest/Cloudrest.lua), commit dated 2026-11-26.

Public API: [ESO UI documentation](https://github.com/esoui/esoui/blob/live/ESOUIDocumentation.txt) and [native combat tips](https://github.com/esoui/esoui/blob/live/esoui/ingame/activecombattips/activecombattips.lua), reviewed against API 101051.

| Instance | Caster | Attack | Ability ID | Action |
|---|---|---|---|---|
| Banished Cells I | Shadowrend | Tail Smite | 47587 | Block |
| Banished Cells I | High Kinlord Rilis | Crushing Blow | 33189 | Block |
| Banished Cells I | High Kinlord Rilis | Soul Blast | 18840 | Block |
| Banished Cells II | Keeper Voranil | Crushing Blow | 27826 | Block |
| Banished Cells II | Keeper Voranil | Essence Siphon | 28750 | Block |
| Elden Hollow I | Akash gra-Mal | Executioner's Strike | 16834 | Block |
| Elden Hollow I | Akash gra-Mal | Leaping Strike | 15999 | Block |
| City of Ash I | Golor the Banekin Handler | Crushing Blow | 25034 | Block |
| City of Ash I | Warden of the Shrine | Measured Uppercut | 34607 | Block |
| Halls of Fabrication | Pinnacle Factotum | Direct Current | 90876 | Interrupt |
| Cloudrest | Relequen | Direct Current | 105380 | Interrupt |
| Cloudrest | Galenwe | Glacial Spikes | 106405 | Interrupt |
| The Cauldron | Taskmaster Viccia | Execute | 146314 | Interrupt |
| The Dread Cellar | Scorion Broodlord | Deluge of Pain | 156509 | Interrupt |
| Red Petal Bastion | Watcher | Dire Gaze | 157573 | Interrupt |

## Lifetime and limitations

Listeners are filtered to mapped abilities in the detected instance. Enemy
ACTION_RESULT_BEGIN starts a cast; hitValue supplies its duration. Only the nine
documented block mappings have fallback durations. Unknown interrupt durations
and durations above 60 seconds are rejected. Duplicate target events do not
extend an active cast. Up to eight casts are retained; one banner prioritizes
interrupts and displays a count if other casts are pending.

Expiry is checked every 50 ms. Matching effect-faded, successful interrupt or
caster death events clear a cast early. Combat end, player death, zone change
and disabling alerts clear all casts. There is no universal enemy cast-cancel
event: an unreported cancellation can remain until its known duration ends.
A later cast triggers again. Cloudrest portal effects suppress surface alerts;
Relequen's mapping checks its documented minimum duration.

Native English Block/Interrupt combat tips provide a fallback without an invented
boss or spell name. Removal clears them, with an eight-second safety expiry if
the client omits removal. Tips depend on client settings/context. Other languages
are not covered by this fallback. No range, stamina or interrupt readiness is implied.

Block text distinguishes the player from another targeted group member. Interrupt
advice addresses any available interrupter, not only the tank. No action is executed
for the player. There are no gameplay downloads or alert chat messages.

## Remaining dungeon validation

For each mapped attack, check cast start, action, duration, successful bash,
caster death, repeated cast, wipe and zone exit in the live client. Check a
multi-target attack and Cloudrest portal suppression. Automated mock checks and
idle-client previews do not replace these combat checks.

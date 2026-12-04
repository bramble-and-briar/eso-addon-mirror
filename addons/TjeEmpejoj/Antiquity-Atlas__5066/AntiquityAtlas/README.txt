Antiquity Atlas 0.15.1 - full bundled-data edition
Author: TjeEmpejoj

AI disclosure: Developed with code-generation assistance from ChatGPT/Codex.
Automated syntax and mocked-API checks are documented; these do not establish live
in-game compatibility, performance or correctness of every source.

REQUIRED: LibZone >= 9.01 (AddOnVersion >= 901).
https://www.esoui.com/downloads/info2171
Optional: Map Pins and HarvestMap for additional current-account recorded locations.
Optional: RuESO for localized/bilingual zone names using its public zone-name API.
Lead List, Display Leads and LibSets do not need to be installed or enabled.

FULL DATA
All 774 source records, 153 source-region exceptions and 35 set reward item mappings
from the existing personal catalog are bundled. No runtime access to ILeadList or
Lead List is used. English source/search fallback is retained independently of any
provider localization. Atlas UI/source-label translation is English/Russian.
Data updates now require an Atlas update; updating Lead List alone cannot update this
independent snapshot. Existing coverage is retained, not enlarged or fully fact-verified.

NEW IN 0.15.0
Current-area filters beside search: All regions, Excavation here, Sources here.
Right click a lead for native Scry or Excavation map actions. Native requirements apply.
Shift + left click opens the parent region map and marks the entrance when known.
Removed reported preview guards and protected metadata calls; reviewed code comments.

PREVIOUS UPDATE (0.14.0)
Native keyboard antiquity journal launch button; deferred journal initialization fix.
Improved English/Russian text fitting and native styling; optional RuESO zone names.
Bold tooltip regions, compact source hints and scale-aware bottom scrolling.

FEATURES
Reward cards, component leads, search, filters, mythic item tooltips and reward previews.
Assembly progress sorts by current readiness percentage: held OR excavated parts, counted
once per required slot. Multi-part rewards precede single-part rewards; each section
keeps descending readiness. Previous completed assemblies do not fill the next assembly.
Left click opens known matching boss positions first, falling back to an instance entrance
or source map when no matching positions are available. Right click offers Scry and an
excavation map. Shift + left click opens the entrance on the parent region map, including
resource sources. If no entrance coordinates are known, only the region is shown.
Multiple locations offer a choice. Current-area filters use the player location, not
the map being viewed; known source routes override the fallback acquisition region.
Resource sources draw matching recorded spawn sites. Locations do not guarantee a live
object or lead drop. High Isle lead 522 needs trove/safebox records; ordinary chests are
not substituted. Optional providers' settings and recordings are not changed.

INSTALLATION
Exit ESO, back up and replace the AntiquityAtlas folder completely in
Documents/Elder Scrolls Online/live/AddOns. Keep SavedVariables.
This is an alternative edition with the same addon ID, not a second simultaneous install.
Enable LibZone and Atlas; use the Antiquity Atlas button below journal search,
or /atlas or /antiquityatlas. /atlascheck checks numeric routes.

NEW ROUTING LIMITATION
High Isle world-boss POIs for leads 472/475/520 are numeric candidates inherited from the
latest personal fix. Their POI identities have not been verified inside ESO; validate
Mornard Falls, Serpent Bog and Faun Falls in game. Lead 473 concerns ordinary coastal
sea adders; it offers High Isle/Summerset regions without invented fixed spawn points.

PROVENANCE / PUBLIC SUBMISSION
The bundled acquisition database is adapted from Lead List / Display Leads and their
contributors, not claimed as independently authored by TjeEmpejoj. Full credits and the
unresolved redistribution status are in THIRD_PARTY_NOTICES.md. The upstream author's
statement acknowledging others' rights is not represented as permission to redistribute.
Map Pins coordinates retain their included MIT permission. LibZone implementation and
geographic tables are not bundled; its public API supplies geographic data. LibSets is
not needed. No TTC or other addon is bundled.

LIMITATIONS / VALIDATION
PC keyboard/mouse only; gamepad and console support are not claimed. Detailed source
correctness/current availability is not independently certified. Tests use mocked ESO UI
and actual local library getters; real ESO validation of this exact release remains pending. Existing user screenshots
illustrate the UI but do not establish every map route or this release load order.
No account data or private provider recordings are included. Atlas saves its window scale.
No license for the full original Atlas project is assigned by this packaging change.

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

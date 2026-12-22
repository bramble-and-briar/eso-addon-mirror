AI DISCLOSURE
AI assistance was used for Lua development, API research, refactoring and automated testing. The author contributed code and tested the addon in ESO. Automated tests use a simulated ESO API.

RAMALADNI 1.0.6-Stable

The interface uses Russian on ru clients and English elsewhere. Search accepts Russian, English and IDs. Game-supplied names and descriptions may retain the client language.

Open /ramaladni → Self Buff / Debuff. Hover over a row for sources and conditions. Refresh after changing your build. This snapshot uses RU/EN descriptions to identify potential effects. It does not show live timers and may miss or misinterpret unusual wording.

Ramaladni tracks Class Mastery passives, buffs, debuffs and status effects in ESO for PC. No external libraries are required.

- Automatic detection of learned Class Mastery passives across all seven classes. The HUD follows your build.
- Search by English or Russian name, partial text or supported ability ID. Track up to 12 regular effects alongside your mastery indicators.
- Move icons with the left mouse button in cursor mode. Settings are stored separately for each world.
- Werewolf indicators include Blood Hunger, Feeding Frenzy, Hircine's Rage, Rampage and Fury. Group Feeding Frenzy coverage appears while grouped and transformed.
- Optional Food & Drink tracking learns effects when you consume an item. Enable it in settings.

Open settings with /ramaladni or assign a key under Controls > Keybindings > Ramaladni. Select an effect to add it. Click X to remove a regular indicator.

A tilde (~) marks an estimate. Conditional bonuses are calculated from available events. They do not measure your final damage or mitigation. Missing target information can lower the displayed Warden status count. A question mark indicates missing data.

INSTALLATION
Close ESO. Back up your old addon folder and SavedVariables/RamaladniTrackerSaved.lua. Extract the single Ramaladni_buff_debuff_tracker folder into Documents/Elder Scrolls Online/live/AddOns/. Keep only one copy. Leave SavedVariables in place.

DIAGNOSTICS
/ramaladni inspect — target effects
/ramaladni inspect self — player effects
/ramaladni offbalance — Off Balance timer source
/ramaladni embers — Wildfire Embers
/ramaladni food — recognized food and drink IDs
/ramaladni fury — werewolf resources
/rmwarden — Warden target and attacker values
/rmsorc sphere — Sphere of Influence
/rmsorc defense — Calculated Defense

CREDITS
Developed by Northknightwest (Ramaladni).
- ESO ID Dictionary (Update 52) for effect IDs.
- ESO Logs (https://www.esologs.com/) and ESO-Hub (https://eso-hub.com/) for ability and Class Mastery references.
- MD Community (https://md-eso.ru/) for the community logo and effect classifications (https://md-eso.ru/topic/8229-active-buffs-and-debuffs/).
- Untaunted by Solinur (https://www.esoui.com/downloads/info1475-Untaunted.html).
- ZeniMax Online Studios and the ESOUI community for API documentation and UI source (https://github.com/esoui/esoui).
- Thanks to Baertram for technical review and to Marquis Shax von Der Gauss for suggesting Touch of Z'en and Alkosh.
The Elder Scrolls Online, its icons and associated marks belong to their respective owners. Ramaladni is independent of ZeniMax Online Studios.

COMMUNITY
https://md-eso.ru/
https://discord.gg/azr8QDYhyJ

Copyright (c) 2026 Northknightwest (Ramaladni).

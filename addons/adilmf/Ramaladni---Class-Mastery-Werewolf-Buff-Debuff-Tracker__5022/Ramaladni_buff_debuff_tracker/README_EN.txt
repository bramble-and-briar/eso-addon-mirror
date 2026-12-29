AI DISCLOSURE
AI assistance was used for Lua development, API research, refactoring and automated testing. The author contributed code and tested the addon in ESO. Automated tests use a simulated ESO API.

RAMALADNI 1.0.9-Stable

Loading this release clears obsolete learned effect lists. Character settings, HUD layouts and the food cache are retained.

Huntsman's Warmask
Equipping the helm adds an independent HUD icon. The center shows seconds left on the player effect. The upper right shows +15% against the marked enemy and the lower left shows -50% against other enemies. Both values appear together. Minor Berserk and the reapplication cooldown are omitted.
A green border indicates your mark on the current enemy. Red indicates another enemy. Gold means there is no living enemy under the reticle. The icon dims when inactive and disappears when unequipped.
Drag with the left mouse button in cursor mode. Ctrl + mouse wheel adjusts scale from 50% to 150%. Each character profile stores its own position and scale.

Timers are keyed by account name and synergy group. Events without a resolved group member are discarded immediately. Later identification does not reconstruct skipped activations.

Group synergy tracking for healers and raid leaders
Enable Healer Synergies or All Synergies in /ramaladni. Both panels can run together. Group members stay listed. Only detected activations appear next to each player, restricted to support synergies for healers and including all supported synergies for raid leaders. Orb and Shards share a cooldown.
Icons follow activation order and wrap within each row. Green means over 3 seconds, red means 1–3 seconds, and ~ means estimated. Icons disappear at expiry. Empty rows indicate no known active cooldowns.
Use /ramaladni syn-test to toggle three simulated [TEST] panels even solo. Activations are automatic. Leave chat and enter cursor mode. Drag the header, use Ctrl + wheel to zoom (50–150%) and click [Open] or [Locked] to toggle the lock. Layouts are saved independently per character and server.
Use Reset panels or /ramaladni syn-reset for all layouts. Append healer, raid or wolf to reset one layout.
The panel needs no other installs. Range, missing unit information or missed events may leave rows unknown or absent. It does not reconstruct earlier activations, including after loading a zone. Only Energy Orb and Overflowing Altar duration markers have been checked in live combat logs. Use /ramaladni syn while grouped to log matching events for 90 seconds.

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
- ESO ID Dictionary by sheumais (Update 52) for effect IDs.
- ESO Logs (https://www.esologs.com/) and ESO-Hub (https://eso-hub.com/) for ability and Class Mastery references.
- MD Community (https://md-eso.ru/) for the community logo and effect classifications (https://md-eso.ru/topic/8229-active-buffs-and-debuffs/).
- Untaunted by Solinur (https://www.esoui.com/downloads/info1475-Untaunted.html).
- ZeniMax Online Studios and the ESOUI community for API documentation and UI source (https://github.com/esoui/esoui).
- Warmask set ID 845 references: LibSets by Baertram (https://github.com/Baertram/LibSets) and ESO Toolkit (https://github.com/ESO-Toolkit/eso-toolkit).
- Synergy references: Synergy Cooldown by Kyzeragon and Group Synergy Tracker by init3.
- ESO Skillbook for Blood Scion and morph icon references.
- Thanks to Kibert and ienKazami for help testing synergies.
- Special thanks to dante_sumrak for helping implement the Huntsman's Warmask tracker.
- Thanks to Baertram for technical review and to Marquis Shax von Der Gauss for suggesting Touch of Z'en and Alkosh.
The Elder Scrolls Online, its icons and associated marks belong to their respective owners. Ramaladni is independent of ZeniMax Online Studios.

COMMUNITY
https://md-eso.ru/
https://discord.gg/azr8QDYhyJ

Copyright (c) 2026 Northknightwest (Ramaladni).

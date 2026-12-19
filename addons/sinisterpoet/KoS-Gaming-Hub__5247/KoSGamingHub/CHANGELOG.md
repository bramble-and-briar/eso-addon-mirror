# Changelog

## v1.0.5
- **Merged v1.0.3 Vendor Port Fixes**:
  - **Zanil Theran (Luxury Furnisher)**: Added `Belkarth Wayshrine` fallback when `The Hollow City Wayshrine` is not unlocked, and updated short label/sub-location.
  - **Aderene (Fargrave Dregs Dealer)**: Added exact in-game wayshrine names (`Fargrave City Wayshrine`, `The Shambles Wayshrine`, `Wretched Spire Wayshrine`, `Deadlands Wayshrine`) alongside `Fargrave Wayshrine`, and updated sub-location to `Fargrave City — Plaza of Portals (Dregs & Curios)`.
  - **Vendor Port Feedback**: Added a clear chat message when no unlocked wayshrine is found before falling back to an online player port.
- **Fixed Keybind Mismatch from v1.0.3**: Kept `KoSGamingHub.ToggleHubFromKeybind()` consistent across both `KoSGamingHub.lua` and `Bindings.xml`.
- **Retained All v1.0.4 / ESOUI Fixes**: DXT5 compressed `Textures/kos_logo.dds`, per-server `GetWorldName()` SavedVariables, real antiquity lead & campaign ruleset APIs, and zero unnecessary `pcall` / existence-check / fallback boilerplate.

## v1.0.4
- **Fixed 4 Unverified ESO API Globals** (ESOUI / Baertram review):
  - Replaced non-existent `GetNumAntiquityLeads` / `GetAntiquityLeadInfo` with real documented ESO APIs: `GetNextAntiquityId`, `DoesAntiquityHaveLead`, `GetAntiquityName`, `GetAntiquityZoneId`, and `GetZoneNameById`.
  - Removed non-existent `CAMPAIGN_RULESET_TYPE_CP` / `CAMPAIGN_RULESET_TYPE_NO_CP` constants in Imperial City and Cyrodiil campaign queuing; now checks actual `GetCampaignRulesetName(GetCampaignRulesetId(campaignId))` and campaign name strings instead.
- **Version Bump**: Bumped to `1.0.4` (`AddOnVersion: 10004`) to cleanly supersede `v1.0.3` on ESOUI/Minion, retaining all v1.0.2 compliance fixes below.

## v1.0.2
- **Single Global Namespace (`_G` cleanup)**: Moved `KoS_ToggleHubFromKeybind` onto the single addon global table as `KoSGamingHub.ToggleHubFromKeybind` and updated `Bindings.xml` to match. No other globals leak into `_G`.
- **Per-Server SavedVariables**: Updated `ZO_SavedVars:NewAccountWide` to pass `GetWorldName()` as the profile parameter so NA and EU megaserver settings no longer overwrite each other.
- **DXT5 (BC3) Texture Compression**: Compressed `Textures/kos_logo.dds` (`256×256` RGBA) to standard `DXT5` FourCC (`0x35545844`) with preserved 8-bit alpha channel, reducing texture size from 262 KB to 64 KB.
- **API Cleanup**: Removed unnecessary `pcall` wrappers, redundant API existence checks (`ZO_CreateStringId`, `SCENE_MANAGER`, `SYSTEMS`, `ZO_ActivityFinderTemplate_Keyboard`), and superfluous `or 0` / `or ""` / `or nil` fallbacks on documented ESO API calls.
- **Documentation**: Updated `README.md` with a concise AI-assisted development disclosure note.

## v1.0.1
- **Manifest & Packaging**: Added `AddOnVersion: 10001`, `OptionalDependsOn: BeamMeUp`, and `Bindings.xml` to `KoSGamingHub.txt`. Fixed standard ESO install path in `README.md` and removed the stray root PNG from the release archive.
- **Keybind**: Added `Bindings.xml` and registered `SI_BINDING_NAME_KOS_TOGGLE_HUB` via `ZO_CreateStringId` so **Toggle KoS Gaming Hub** now appears under **Controls > KoS Gaming Hub**.
- **Logo Texture**: Removed the white background and outer red border from the guild crest, converted it to a transparent centered 256×256 RGBA `.dds` texture at `KoSGamingHub/Textures/kos_logo.dds`, and removed dead `.png` texture paths from Lua.
- **Chat Button Persistence**: Stopped `EVENT_PLAYER_ACTIVATED` from resetting `chatBtnOffsetX`/`chatBtnOffsetY` on login, reload, or zone changes (reset remains in `/kosresetbtn`).
- **Map Auto-Open Gating**: Added `SetConditional` on the world-map `ZO_SimpleSceneFragment` so disabling `autoOpenWithMap` genuinely prevents opening with the map, and added `/kosmap` to toggle it.
- **Teleport Routing Fixes**:
  - Friends in **Zone Ports** now use `JumpToFriend` instead of `JumpToGuildMember`.
  - Standardized `JumpToGroupMember` calls in `RegroupAtLeader` and `PortToGroupMember` to pass resolved `@displayName` (falling back to character name) instead of raw unit tags (`group1`, etc.).
- **Vendor Performance**: Cached fast-travel node lookups per session and reused a single `GetOnlineTeleportTargets` scan across the 12-vendor refresh loop instead of rescanning per vendor.
- **Pledges Live Updates**: Added `EVENT_QUEST_REMOVED`, `EVENT_QUEST_COMPLETE`, and `EVENT_QUEST_CONDITION_COUNTER_CHANGED` handlers, and broke out of the outer skill-type loop once the Undaunted skill line is found.
- **Group Roster Pagination**: Added `< Prev` / `Page X/Y` / `Next >` pagination to the Group Tools roster so 13–24 player raids are no longer truncated.
- **Search Debounce**: Skipped redundant `RefreshZonePorts` rebuilds when the search filter string hasn't changed.

## v1.0.0
- Initial release of KoS Gaming Hub with Guild Halls, Zone Ports, Specialty Vendors, Group Tools, and Undaunted Pledges tabs.

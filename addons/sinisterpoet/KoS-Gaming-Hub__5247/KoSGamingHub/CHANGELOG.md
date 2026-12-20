# Changelog

## v1.0.11
- **Clean `Esc`-to-Close Support**:
  - Added a `ZO_PreHook` on `ZO_SceneManager_ToggleGameMenuBinding` so pressing `Esc` closes KoS Gaming Hub cleanly when opened standalone (keybind or slash command) without opening ESO's main menu behind it.
  - When opened with or docked to the World Map / BeamMeUp (`openedWithMap`, `isDockedUnderBMU`, or `worldMap`/`gamepad_worldMap` active), `Esc` passes through untouched so the map and hub close together normally.
  - Preserved all confirmed-working `v1.0.10` features: instant zero-rescan per-player Pin/Unpin with clean hitboxes, two-way LFG role sync, Fargrave/vendor fixes, Disband/Kick 2-click confirm, map auto-open, and BeamMeUp docking.

## v1.0.10
- **Zero-Delay Zone Ports Pin / Unpin**:
  - `ToggleFavoriteTarget` now completely bypasses `RefreshZonePorts` and `GetOnlineTeleportTargets`—eliminating any intermittent delay when the 2.5-second cache expired or filter/mode state drifted.
  - Added a pure `KoS:RenderZonePortRows(targets)` helper that updates the 15 pooled row controls in place with dirty-checking (skipping redundant `SetText`/`SetHidden` calls) and makes zero ESO scan/API calls (`GetGuildMemberInfo`, `GetFriendInfo`, `GetFastTravelNodeInfo`, `GetCurrentZoneInfo`, `GetNumGuilds`, or `CreateControl`).
  - Hardened `Pin`/`Unpin` button hitbox & Z-order (`SetDrawLayer(DL_CONTROLS)`, `SetDrawLevel(5)`, `SetMouseEnabled(true)`, `SetHitInsets(0, 0, 0, 0)`), trimmed the row teleport button width (`470px`) and `nameLabel` (`234px`) so nothing overlaps `favBtn`, synced `favBtn.targetData` on every render for click-time lookup, and normalized player keys with/without leading `@`.
  - Kept all `v1.0.9` strict per-player pinning, `v1.0.8` two-way LFG role sync, and `v1.0.7` Fargrave/vendor fixes intact.

## v1.0.9
- **Fixed Zone Ports Pin / Unpin Bug**:
  - Pinning a player now strictly tracks **only that individual player** (normalized lowercase `@displayName` key) instead of marking everyone sharing that zone as pinned.
  - Eliminated Pin/Unpin lag by updating the cached row's `isFavorite` state in-place, re-sorting `self.cache.targets`, refreshing `targetsTime`, and calling `RefreshZonePorts(false)`—no full rescan of guilds, friends, or fast-travel nodes on every click.
  - Added a one-time SavedVariables migration (`favoritesMigratedV109`) that clears legacy `v1.0.5` zone-wide pins (`favoriteZones`) and normalizes existing `favoritePlayers` keys to lowercase so old rows never stay stuck pinned.
- **Confirmed Working & Retained from v1.0.8**: Two-way LFG role sync, Fargrave & vendor wayshrine fixes, DXT5 `Textures/kos_logo.dds`, `Bindings.xml`, per-server `GetWorldName()` SavedVariables, MIT `LICENSE`, and AI disclosure in `README.md`.

## v1.0.8
- **Fixed Two-Way LFG Role Switching & Solo Sync** (verified via UESP API v101050 `ingame/lfg/preferredroles.lua`):
  - `KoS:SetMyRole()` now checks `CanUpdateSelectedLFGRole()`, calls `UpdateSelectedLFGRole(role)`, immediately refreshes ESO's Group window via `PREFERRED_ROLES:RefreshRoles()` and `ZO_ACTIVITY_FINDER_ROOT_MANAGER:UpdateLocationData()`, and re-reads `GetSelectedLFGRole()` to confirm the role actually changed.
  - Added native `ZO_PostHook` callbacks on `UpdateSelectedLFGRole` and `PREFERRED_ROLES:RefreshRoles` so changing roles in ESO's Group (`P`) window while **solo** immediately updates KoS Gaming Hub's active role button highlight (fixes the stale `DPS` highlight shown in the live screenshot).
  - Set explicit draw level (`SetDrawLevel(0)`) on role button backdrops for consistent highlight rendering.

## v1.0.7
- **Fixed Fargrave (Aderene) & Locked Vendor Wayshrine Recall**:
  - Fixed `ResolveVendorWayshrine()` returning **undiscovered** (`known == false`) standard wayshrine nodes in Pass 2, which caused `FastTravelToNode()` to fail silently instead of falling back to an online player in the zone. Pass 2 is now restricted strictly to vendors marked `allowUnknownNode = true` (Infinite Archive).
  - Added the missing **`Fargrave Outskirts Wayshrine`** to Aderene's hint list alongside `Fargrave Wayshrine`, `Fargrave City Wayshrine`, `The Shambles Wayshrine`, `Wretched Spire Wayshrine`, and `Deadlands Wayshrine`.
  - Updated Aderene's primary zone to **`Fargrave`** with `fallbackZoneNames = { "Fargrave", "The Shambles", "The Deadlands", "Deadlands" }` so locked-wayshrine fallbacks match online guildmates/friends standing anywhere in Fargrave, The Shambles, or The Deadlands.
  - Added `fallbackZoneNames` for Zanil Theran (`Coldharbour`, `Hollow City`, `Craglorn`) and refreshed the fast-travel node cache once on a Pass 1 miss when clicking a vendor port button (so newly discovered wayshrines work immediately without `/reloadui`).

## v1.0.6
- **LFG Role Enum Fixes (verified via UESP API v101050)**:
  - Fixed `GetSelectedLFGRole()` unpacking to compare the returned single role enum (`LFG_ROLE_TANK`, `LFG_ROLE_HEAL`, `LFG_ROLE_DPS`, `LFG_ROLE_INVALID`) instead of three booleans.
  - Updated role setter from `UpdatePlayerRole` to `UpdateSelectedLFGRole`.
- **Quest Zone Lookup Fix**: Replaced the invalid 12th return value from `GetJournalQuestInfo(q)` with `GetJournalQuestLocationInfo(q)` so direct quest-zone matching works properly.
- **No Random Wayshrine Fallback**: `FindClosestWayshrineForZoneOrInstance` now returns `nil` when no matching instance/zone wayshrine is unlocked instead of porting to a random unlocked wayshrine.
- **Activity Finder Scene Fix**: Updated `OpenActivityFinderPledges()` to call `SCENE_MANAGER:Show("groupMenuKeyboard")` (verified keyboard scene). Confirmed `IsImperialCityCampaign(campaignId)` is a real documented global in API v101050.
- **Safety & UX Improvements**:
  - Added a 5-second two-click confirmation gate before `GroupDisband()` and `GroupKick()` (zero `_G` leaks).
  - Decoupled `favoritePlayers` from `favoriteZones` so pinning a player no longer pins their entire zone.
  - Eliminated double refresh on world-map open (fires on `SCENE_FRAGMENT_SHOWING` only).
  - Preserved standalone window position when docked under BeamMeUp (`isDockedUnderBMU` guard in `OnMoveStop`) and applied `win:GetScale()` to BeamMeUp screen clamping.
  - Removed synchronous `QueryCampaignSelectionData()` calls immediately before `QueueForCampaign()` (now refreshed asynchronously on load and manual vendor refresh).
  - Removed dead `SyncMapAutoOpenButton()` helper, fixed double chat message on locked-vendor player fallback, removed redundant `RefreshZonePorts(true)` after `searchBox:SetText(...)`, tightened `IsPledgeQuestName` matching, and removed remaining redundant existence checks on documented ESO globals.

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

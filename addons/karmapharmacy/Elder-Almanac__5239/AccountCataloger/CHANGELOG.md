# Changelog

All notable changes to **Elder Almanac (`AccountCataloger`)** are documented in this file.

## [2.2.2] - 2026-12-18

### Fixed
- **Live ESO API Compatibility (`AccountCataloger.lua`):**
  - Removed non-existent `GetNumCadwellZonePOIs` call in `ScanCadwellAlmanac()` and restored the bounded 30-POI loop breaking on empty entries.
  - Replaced missing `GetMaxTradingHouseListings()` calls in `CatalogGuildKiosks()` and `ScanActiveTradingHouseListings()` with a safe function guard defaulting to `30`.
  - Updated `CatalogLiveActivities()` to resolve `GetTimedActivityTypeLimitInfo` from the global API before checking `TIMED_ACTIVITIES_MANAGER`, guarded `GetNumTimedActivities` & per-activity getters, guarded retired Daily Login functions (`GetNumRewardsInCurrentDailyLoginMonth`, `GetDailyLoginRewardInfoForCurrentMonth`, etc.), and switched Infinite Archive tracking to global `IsInstanceEndlessDungeon()` and `GetEndlessDungeonScore()`.
  - Guarded optional Scribing (`ZO_CraftedAbilityData.GetSkillLineData` with `GetSkillType` fallback, `GetAcquireHint`, `GetGeneralDescription`), Tamriel Tome reward resolvers, and Housing (`HOUSING_EDITOR_STATE.GetHouseCollectibleId`, `GetPlacedHousingFurnitureDisplayQuality`) lookups via `type(...) == "function"`.
- **Verification:** Added static regression guards in `AddonLuaAndReleaseAuditTests` preventing reintroduction of `GetNumCadwellZonePOIs` and unguarded `GetMaxTradingHouseListings()`.

---

## [2.2.1] - 2026-12-16

### Added
- **Accomplishments & World Progression Views:**
  - **Zone Completion & Cadwell's Almanac:** High-water Zone Completion across characters (Story, Wayshrines, Delves, Public Dungeons, World Events, Bosses, Skyshards per zone, Mages Guild books) plus Cadwell's Silver & Gold tracking.
  - **Surveys & Maps Atlas:** Zone-grouped view of all Survey Reports and Treasure Maps across characters, banks, and storage chests.
  - **Companions, Armory & Skill Lines:** Full Companions roster (level/XP/rapport history), saved Armory loadouts, Skill Lines breakdown, plus **Scribing Grimoires & Scripts** tracking.
  - **Activities & Login Hub:** Daily & Weekly Endeavors, Golden Pursuits, Daily Login Calendar, Infinite Archive (`Archival Fortunes`), Cyrodiil Campaign Reward Tiers & Enlightenment, and per-character Inbox Mail (attached gold, COD, and expiration warnings).
- **Placed Housing Furnishings & Slot Limits:** Scans placed furniture items and per-house slot budgets (`Traditional`, `Special`, `Collectible`) when visiting owned houses, with Storage / Placed / All views and house budget breakdown popups.
- **Season Tomes & Gold Coast Bazaar Tracking:** Tracks active Tamriel Tomes (`Free` vs `Premium` tracks, base & bonus tiers, featured rewards, costs) alongside `Gold Coast Bazaar Trade Bars`, `Tome Points`, `Tome Tokens`, and `Challenge Rerolls`.
- **Guild Store Management:** Tracks joined guild kiosks, listing slot usage, active Trading House listings, estimated 93% net payouts, `<48h` expiration warnings, TTC market pricing deltas, and an Unbound Sell Queue.
- **Multi-Account Merge Safety & Filtering Enhancements:** Timestamped per-`(Server, Account)` snapshot caching under `%LocalAppData%\AccountCataloger\account_snapshots\` to prevent stale cross-account overwrites, finer Collectibles sorting, and Gear Set Bonuses display in the Lightbox popup.

### Fixed
- **Zone Completion & Antiquities Codex Scanning:**
  - Fixed `ScanZoneCompletion()` reading `ZONE_STORIES_MANAGER:ZoneListIterator()` ordinal table indices as zone IDs (which only matched a handful of zones); now extracts zone IDs from `zoneData.id` and scans all game zones via `GetNumZones()` / `GetZoneId()`, sorted by progressed zones first.
  - Filtered `CatalogAntiquitiesCodex()` and default Codex UI view (`Discovered | Mastered | All`) so undiscovered antiquities do not flood the list while keeping accurate `totalEntries` summary counts, and added difficulty label fallbacks (`Simple`–`Ultimate`).
- **UESP Image Fetching Reliability (`UespImageService`):**
  - Routes `images.uesp.net` requests through `https://i0.wp.com/...` first (avoiding direct Cloudflare `HTTP 403` rejections) with direct fallback, TLS 1.2 + higher connection limit, PNG/JPEG/GIF validation (rejecting unsupported WebP payloads), in-flight request coalescing, batched index saves, and exponential backoff retries with a 600s TTL negative cache.
  - Upgraded MediaWiki asset resolution with `pageimages|images` fallback, scored item-asset selection, and equipment-slot style fallback.
- **ESOUI Package & Lua Quality Compliance:**
  - Trimmed `APIVersion` in `AccountCataloger.txt` to two API versions (`101050 101051`).
  - Removed loose `uesp_mount_tiers.json` (already embedded directly in `ElderAlmanac.exe`) and unnecessary `ElderAlmanac.exe.config` sidecar from the release archive.
  - Localized `AccountCataloger` namespace (`local AccountCataloger = {`), moved `/catalog` slash registration into `EVENT_ADD_ON_LOADED`, added `AddFilterForEvent` (`REGISTER_FILTER_INVENTORY_UPDATE_REASON`, `INVENTORY_UPDATE_REASON_DEFAULT`) on `EVENT_INVENTORY_SINGLE_SLOT_UPDATE`, and removed redundant `or` fallbacks, existence checks, and `pcall()` wrappers around standard documented ESO APIs.

---

## [2.2.0] - 2026-11-18

### Added
- Native dark Obsidian & Brass `.NET Framework 4.8` WPF desktop client (`ElderAlmanac.exe`) replacing the retired HTML report workflow.
- Dedicated Styles & Motifs gallery (with 14-chapter checklist matrix and Outfit Styles sub-mode), Recipes & Plans gallery (Furnishing & Provisioning filters), high-resolution Lightbox modal with keyboard cycling and `Open UESP` links, and UTF-8 BOM CSV / full raw JSON export.

---

## [2.1.0] - 2026-11-18

### Added
- Set Collections (Stickerbook), Lorebooks & Eidetic Memory, Antiquities Codex, Achievements & Titles progress tracking, and single-file self-contained WPF build packaging (`build_release.ps1`).

# NewMapPins vs MapPins — remaining feature / behaviour / visual differences

Reference: `..\MapPins\MapPins.lua` (v1.100.22, 5706 lines, ZOS pin manager).
Compared against: `main.lua` (this addon, LibSurfaceTools pin surfaces) + the `*.lua` data files.
Layout/perf differences of the pin backend (ZOS pin manager vs LibSurfaceTools) are intentionally **not** listed.

---

## 1. Bugs that break behaviour

1. **`/pinsize` throws a Lua error.** `addon:SetPinSize` is `error('Unimplemented')`. Original scaled every pin by `SavedGlobal.pinsize * k` (`MapPins.lua:5297`, handler `MapPins.lua:5342`).
2. **Unknown-POI pins with an icon missing from `UNKNOWN_POI_ATLAS` show the wrong icon.** `atlasIndex = UNKNOWN_POI_ATLAS[icon]` has no matching entry for unmapped POI icons, so `AddPins` falls back to `pin.atlasIndex or 1` (atlas cell 1); original drew the actual `GetPOIMapInfo` icon directly.
3. **Runtime `error()` calls abort the whole pin refresh.** `InitializeCanvas` throws when a type lacks `texture`/`atlas`/`atlasW`/`atlasH`, and `TREASURE_MAPS.getPins` throws `error('No texture selected')`. `UpdateAllPins` has no `pcall`, so one bad type/data row stops every later type from drawing (original only `d()`-logged and skipped).

---

## 2. Missing features (present in original)

1. **Minimap support.** LibSurfaceTools pins are parented to `ZO_WorldMapContainer` only; the original pins appeared on minimap addons (plus explicit BUI `ResizePins` for Unknown POI / Fishing nodes).
2. **Lightbringer per-zone completion does not work.** The code now checks the zone criteria of 873 + 871 + 869 via `_allCompletedWithCriterion` using `MP.LightbringerZoneToCriterion` (renamed from `ZoneAchievement`), but the lookup uses `_getFileName()` (`deshaan_base`, …) while the table is keyed by short zone name (`deshaan`, …), so it returns `nil` and `completed` stays `nil` → every Lightbringer pin is shown regardless of completion (see TODO near `MP.LightbringerZoneToCriterion`; left as is). `MP.ZoneAchievementAll` is unused — it is unused in the original too (only defined there, never referenced).
3. **Veteran-dungeon guard for lore books.** Original skips lore books in veteran dungeons (`i==5 and MAP_CONTENT_DUNGEON and IsUnitUsingVeteranDifficulty`).
4. **Map-type guard.** Original returns early when `GetMapType() > MAPTYPE_ZONE`; new has no equivalent check.
5. **1 s deferred refresh after achievement update.** Original delayed the pin refresh via `EVENT_MANAGER:RegisterForUpdate`; new refreshes immediately.

---

## 3. Pin visuals: size / level / tint / texture

Original size = `SavedGlobal.pinsize * k`, `pinsize = 20` default (`MapPins.lua:3547`).
New size = `desc.getSize(pin) or pin.size or desc.size or DEFAULT_PIN_SIZE` (24).

| # | Filter | Original size | New size | Original level | New level | Notes |
|---|--------|---------------|----------|----------------|-----------|-------|
| 1 | Delve bosses | 25 | 30 | 30 | 30 | too big |
| 2 | Delve bosses (done) | 25 | 30 | 30 | 30 | too big |
| 3 | Skyshards | 28 | 32 | 100 | 100 | too big |
| 4 | Skyshards (done) | 28 | 28 | 100 | 100 | **wrong texture**: `achievement_categoryicon_skyshards.dds` vs `skyshard_complete.dds` |
| 5 | Lore books | 20 | 24 | 100 | 100 | tint OK |
| 6 | Treasure maps | 28 | 34 | 101 | 101 | |
| 7 | Treasure chests | 22 | 26 | 100 | 100 | tint OK; user chests green (atlas 2) |
| 8 | Unknown POI | 40 | 44 | 10 | 10 | tint OK |
| 9 | Undaunted | 20 | 24 | 101 | 101 | |
| 10 | World achievements | 20; Lightbringer 25 | 24; Lightbringer 30 | 101 | 101 | |
| 11 | Orsinium | 20 | 24 | 101 | 101 | |
| 12 | Thieves guild | 20 | 24 | 101 | 101 | |
| 13 | Morrowind | 20 | 24 | per pin: 1824=100, 1712=30, 1827=101 | 101 | per-pin `level` lost |
| 14 | Summerset | 20; 2171=25 | 24; 2171=30 | 2099=101, 2211=100, 2171=101 | 101 | per-pin `level` lost |
| 15 | Time Rifts | 36 | 36 | 101 | 101 | OK |
| 16 | Shrines | 25 | 30 | 101 | 101 | |
| 17 | Fishing nodes | 25 (10 on minimap) | 30 | 101 | 101 | |
| 18 | Clockwork City | 20 | 24 | 101 | 101 | |
| 19 | Murkmire | 20 | 24 | 2330=111, rest 101 | 101 | level 111 lost |
| 20 | Elsweyr | 20 | 24 | 101 | 101 | |
| 21 | Volendrung | 25 | 25 | 30 | 30 | OK |
| 22 | Markarth | 20 | 24 | 101 | 101 | |
| 23 | Greymoor | 20 | 24 | 101 | 101 | |
| 24 | Antiquities | 28 | 32 | 101 | 101 | |
| 25 | Blackwood | 20 | 24 | 101 | 101 | |
| 26 | Imperial City | bosses 25, respawns/scamps 20 | bosses 36, rest 24 | 101 | 101 | boss size now live via `pin.size` |
| 27 | Portals | 25.2 | 28 | 30 | 30 | |
| 28 | High Isle | 20 | 24 | 101 | 101 | |
| 29 | Firesong | 20 | 24 | 101 | 101 | |
| 30 | Necrom | 20 | 24 | 101 | 101 | |
| 31 | Gold Road | 20 | 24 | 101 | 101 | |
| 32 | Seasons of the Worm Cult | 20 | 24 | 101 | 101 | |
| 33 | Dynamic Encounters | 24 | 28 | 100 | 100 | |

Other visual points:

- **No user-resizable pins**: everything is hard-coded; `k` (per-type multiplier) was dropped. To match the original *and* support `/pinsize`, sizes should be `gsv.pinsize * k` with the `k` values from `MapPins.lua:3975-4094`.
- **Hover animation is extra** (`1 → 1.3 → 1` over 150 ms); original has none.
- **`maxDistance = 0.05` is not carried over** to LibSurfaceTools pins.
- **Tooltips**: skyshard body text uses `GetSkyshardHint` instead of `GetAchievementCriterion` (wording can differ); Blackwood random-encounter tooltip uses the Blackwood tree icon instead of `help_icon.dds`; Delve-boss tooltip shows criterion body + `[n]` prefix together (minor).

---

## 4. Filter list / UI — intended changes (no parity fix needed)

### New features
- **Per-map filter visibility and dynamic anchor order.** `UpdateAllFiltersActivity` hides a checkbox when the current map's `getPins()` returns nothing, and `ReanchorActiveFilters` re-anchors the visible checkboxes on every map change (`ZO_WorldMapFilterPanel_Shared:AnchorControl` post-hook). Original always showed all filters for the panel in a fixed order.

### Minor (mention only, does not need fixing)
- Thieves Guild filter tooltip lists 1349 before 1383 (order swap vs original).

### Temporary / test-only (remove later)
- `GetPinTypeLabel` returns `'(n) ' .. icon .. GetString(desc.name)` — the literal `(n) ` prefix is a testing aid and must be removed before release.

---

## 5. Events / refresh triggers

| Trigger | Original | New |
|---|---|---|
| Player moved (chests) | enabled only when `SavedVars[7]`; 5 s updater gated on minimap addons; refresh on map show | 5 s updater registered whenever a minimap addon is detected (not gated on the chest filter); map-show refresh always registered |
| Inventory slot add/remove | only if `SavedVars[6]`, delayed 2500 ms, debounced | always, immediate, no debounce |
| Loot received | only if one of `11,13,14,18,19,20,22` | always |
| Interact | only if `SavedVars[7]` or `[15]` | always |
| Skyshards / lore book | only if `SavedVars[3]` / `[5]` | always |
| Achievement update | 1 s deferred | immediate |
| Psijic skill line | resolved once at load | per `getPins()` call (`_getPsijicXP()`) |
| Filter toggle | re-runs `RegisterEvents()` | nothing re-registered |

Original also forces `SavedVars[4] = false` on load (`MapPins.lua:5292`) — i.e. the "Skyshards (done)" filter can never stay enabled; new respects the saved value and lets the user toggle it.

---

## 6. Slash commands

| Command | Original | New |
|---|---|---|
| `/pinsize 16-40` | rescales pins + refreshes | **Lua error** (`SetPinSize` unimplemented); also prints an out-of-range message where the original silently ignores bad input |

`/loc`, `/loc1`, `/loc2`, `/mpshow` and `/mpallfish` now match the original (`/loc`/`/loc1`/`/loc2` use `StartChatInput`, `/mpallfish` toggles `allFish` + refreshes fishing pins). Only detail: the original initialises `LastAchivement = 0`, new starts `lastAchievement` as `nil`, so `/loc`/`/loc1` print `nil` for the id until an achievement update fires.

---

## 7. Saved variables / stored data

- Saved variable names/versions match (`MP_SavedVars` v2, `MP_SavedGlobal` v1, `MP_ChestData` v2, `MP_ThievesTrove` v2).
- **Renamed saved keys**: `closedTimeBreaches` (original `TimeBreachClosed`), `show` (original `Show`), `allFish` (original `AllFish`). Existing data saved by the original addon for those keys is not read (and vice-versa).
- **User chests/troves are stored in `gsv.userPins.chests` / `.thievesTroves`** instead of `MP_ChestData` / `MP_ThievesTrove` (which are loaded but never read). Data collected with the original addon is invisible and vice-versa.
- `DEFAULTS` matches the original numeric defaults 1:1, except for the renamed keys above. `MP_SavedGlobal` adds `asyncUpdates` and `userPins` on top of `pinsize`.

---

## 8. Data parity

- Everything verified 1:1 previously and unchanged: `MP.Bosses`, `MP.SkyShards`, `MP.Lorebooks`, `MP.TreasureMaps`, `MP.FishingNodes`, `MP.Chests`, `MP.UnknownPOI`, `MP.TimeBreaches`, `MP.Shrines`, `MP.Achievements`, `MP.Antiquities`, `MP.DynamicEncounters`, `MP.Volendrung`, `MP.ImperialCity`, `MP.BossesAchievements`, `MP.SkyshardZoneAchievements`, `MP.dumbSkyshardFix`, `MP.FishingZones`, `MP.FishingAchievements` (map, as in the original), `MP.LightbringerZoneToCriterion`, `MP.ZoneAchievementAll`.
- `trophies.lua` provides `MP.TrophyTables` and is loaded by the manifest.
- `timebreachesV2.lua` exists but is **not loaded** (not in `NewMapPins.addon`) and uses a 5-field row format (`{x, y, rank, step, condition}`) incompatible with `TIME_RIFTS.getPins`; if added to the manifest it would clobber `timebreaches.lua`.
- `MP.Portals` is a real port of `Achievements[*][27]` (22 maps) + `clockwork_base`.
- Localization strings match the original.

---

## 9. Code hygiene / performance

1. **`RegisterEvents()` registers everything unconditionally** (see §5), and `ScanInventory` runs at init regardless of enabled filters.
2. **`_getPsijicXP()` is called on every `TIME_RIFTS.getPins`** instead of cached once.
3. **`timebreachesV2.lua` is an untracked dead file** (see §8).

Remp Furniture Stock 0.3.1 / PS5 gamepad test build
Author: RempTrommel / API 101051 / Internal ID: RempFurnitureStock
No external libraries, no inventory moves, purchases or automation.

0.3.1:
- Record a distinct empty=true marker for validated backpacks with no
  furnishings, so missing/empty count tables cannot turn confirmed
  zero into unknown after serialization. Preserve 0.3.0 snapshots.
- Use native GetItemType and GetItemId for the current backpack where
  available. Non-furnishing entries do not require valid links or stack
  counts. Continue validating used slot counts before saving.
- Process up to 20 backpack slots/tick even when home caches are scanning;
  do not wait for the large home inventory scan to finish.
- /rfs reports actual snapshot coverage even outside supported screens.
  /rfs chars shows individual character names, saved/missing/zero and
  latest scan outcome. /rfs scan requests a scan for the active character.
- 102 mock tests passed, including 0.3.0 regression cases. Exact cause
  of missing PS5 snapshots still unconfirmed; PS5 testing required.

0.3.0:
- Add per-character backpack snapshots of furnishings, stored under the
  existing account/world-specific RempFurnitureStockSaved table.
- The current character's bag is still shown live as before. The new
  two-person icon next to the backpack shows the sum of other characters'
  saved backpack quantities in yellow; the current character is excluded.
- Use stable string IDs (GetCurrentCharacterId), verified account roster
  (GetNumCharacters / GetCharacterInfo). The in-game ID is normally return
  value 7; value 8 is supported for compatible signatures. Exclude any ID
  missing from a valid roster. Invalid/incomplete roster = unknown.
- If not all other character bags were scanned, show the known positive
  subtotal with a trailing +, or "未取得" if no positive stock is known.
  When all other characters' bags are known, zero stays hidden.
- Background initial scans only of currently active BAG_BACKPACK, limit
  20 physical slots per 200ms tick (0.3.1 no longer pauses for home scans).
  Check size, used slots, current ID before saving. Confirm empty bags
  twice. After initial scan, update affected slots on inventory events
  and use a periodic scan as a safety net (60s).
- Existing chest/vault snapshots and their colors, original 4 icons and
  stock logic, UI selection resolvers and right anchor are unchanged.
- No scans of offline characters, items in equipment, or placed furniture.
- /rfs output reports other character count coverage and current scan status.

Validation: Lua compilation and 94 mock tests passed, including first
login, character switch, stable 64-bit string IDs, no duplicate counts,
known/unknown/partial totals, slot updates, empty bag, persistence,
invalid/removed roster entries, account/world isolation, five-group layout
and prior 0.2.3 cases. PS5 runtime not verified. Character roster availability,
slot API semantics and console save timing need testing. Allow at least
10 seconds after login or bag changes before switching; if a scan fails, /rfs chars reports the last failure.
Saved counts may be stale if changes happen immediately before logout.

Sources:
https://esodata.uesp.net/current/data/r/e/g/RegisterForEvent.html
https://www.esoui.com/forums/archive/index.php/t-10773.html
https://github.com/esoui/esoui
https://github.com/esoui/esoui/blob/live/esoui/ingame/addoncompatibilityaliases/addoncompatibilityaliases_shared.lua

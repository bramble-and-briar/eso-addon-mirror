Remp Furniture Stock 0.5.9 / PS5 gamepad test build
- Swap the two vertical paragraph gaps in the settings help: larger gap
  between the colour legend and main prose; smaller gap before the
  preview explanation. Shift the heading, legend and preview explanation
  upwards so that the three main prose lines keep their vertical position.
- Keep all PS5-confirmed text, fonts, horizontal position, setting values,
  stock icons, scrolling/fading behaviour and inventory/cache logic.
- 365 mocked assertions passed; Lua syntax and ZIP integrity checked.
  Actual PS5 spacing still requires visual verification.

Historical changes:
Remp Furniture Stock 0.5.8 / PS5 gamepad test build
- Use the approved Japanese tips wording with fixed three-line explanation
  and a blank prose line before the preview sample explanation.
- Retain font 34 for heading and colour legend. Body uses native font 27
  (close to the requested 26 equivalent); measure all four prose lines
  and use the same font 25 or 22 if the available width requires it.
  No shortening of the approved prose or unintended wrapping.
- Preserve 0.5.6/0.5.7 layout anchoring and position-driven fade,
  overlay icons, settings movement, stock and cache logic.
- 362 mocked assertions passed, Lua syntax and ZIP integrity checked.
  Actual PS5 font proportions and fit require hardware verification.

Historical changes:
Remp Furniture Stock 0.5.7 / PS5 gamepad test build
- Clarify the tips: outside home, chest/furniture vault amounts represent
  the last known stock count, not a separate saved quantity.
- Describe the 00 dummy counts as preview samples. On narrower panels
  use equivalent shorter text to avoid unintended line breaks.
- No changes to layout logic, fade, icons, movement, stock or caches.
- 360 mocked assertions passed; Lua syntax and ZIP integrity checked.
  PS5 text fit has not been verified on hardware.

Historical changes:
Remp Furniture Stock 0.5.6 / PS5 gamepad test build
- Keep the confirmed 0.5.5 tips layout, text size, colour and wrapping.
- Replace abrupt whole-block hide with per-line, geometry-driven edge
  fading. The block remains anchored above the first native row; as
  that row scrolls, each line fades using a smooth curve across 100 UI
  units. Scrolling back reveals the lines in reverse order.
- Entire block hidden only after all lines have faded, or if the panel
  is closed, the owned row is unavailable, or geometry is invalid.
  No global modification of the native scroll list.
- Settings-only refresh at 16 ms; no redundant alpha writes on static
  geometry, no additional normal-play polling or stock queries.
- 359 mocked assertions passed, plus monotonic alpha sweep checks.
  Lua syntax and ZIP integrity checked. PS5 fade timing/rendering not
  verified on hardware. Other settings, icons and stock/cache logic unchanged.

Historical changes:
Remp Furniture Stock 0.5.5 / PS5 gamepad test build
- Fix PS5 regression in 0.5.4: the custom tips row overlapped native
  settings because the parametric list did not reserve its measured height.
  Tips are now an independent read-only block above the first actual
  setting. The native list has only the five normal settings.
- Fit each 34-font line at the available width of the expanded title;
  reduce indentation only when needed and use concise equivalent text
  only if necessary. No unintended line wraps.
- Follow the first row geometry; hide the tips when scrolled too close
  to the header, when a row is recycled, or on leaving this panel.
  A lightweight 50 ms refresh runs only in this settings scene, with no
  stock queries and no additional normal-play polling.
- Retain the PS5-confirmed 0.5.4 header treatment, text colour, overlay
  icons, movement behaviour, saved settings, and inventory/cache logic.
- 346 mocked assertions passed, Lua syntax and ZIP integrity checked.
  Actual console rendering and UI geometry still require PS5 verification.

Historical changes:
Remp Furniture Stock 0.5.4 / PS5 gamepad test build
- Tips above the display settings, non-selectable; display size remains
  the first selectable setting. Font 34, native normal text colour,
  centered heading, left-aligned body shifted right, extra bottom gap.
  Explicit white/yellow/unknown legend colours retained.
- The shared LHAS header title alone is widened by 30 UI units on each
  side while this panel is open. Where supported, request the native
  font used for the Emote Wheel 1.0.1 reference title and apply it only
  if measured full text fits. Safe native fallback on unexpected controls.
  Restore the original title geometry and font on leaving this panel.
  Actual font matching and line fit require PS5 verification.
- Stock lookup and caches, overlay icons and count geometry, default
  settings, and D-pad / stick movement unchanged from 0.5.3.
- 338 mocked assertions passed; Lua syntax, XML parse and zip integrity
  checked. No new mandatory dependencies; LHAS remains optional.

Historical changes:
Remp Furniture Stock 0.5.3 / PS5 gamepad test build
- Count font unchanged. Icon size: backpack 28, other locations 30
  (previously 31); backpack vertical correction -2 retained.
- Native position step remains 1. Supplemental 5/20 acceleration
  only when GetGamepadLeftStickX indicates matching analog direction.
  No input-cadence-based D-pad acceleration. No axis API or neutral
  stick means 1-step movement. PS5 stick identification still needs
  real hardware verification; simultaneous D-pad/stick input untested.
- Tips font 27, heading centered, body as a centered left-aligned block
  with seven individual labels and explicit vertical spacing. This
  avoids the multiline label clipping observed on PS5 in 0.5.2.
- Position tooltips describe the two input modes.
- Existing settings and cache retained; no mandatory dependency added.
- 332 mocked assertions passed. Lua and XML syntax and zip checked.
  Actual font rendering, line widths, icon balance and stick response
  require PS5 verification.

Historical changes:
Remp Furniture Stock 0.5.2 / PS5 gamepad experimental build
Author: RempTrommel / API 101051 / Internal ID: RempFurnitureStock

0.5.2:
- Keep native position sliders at step 1; add same-direction supplemental
  displacement only in response to native one-unit value changes.
  Target increments 1 / 5 / 20, acceleration at 700 / 1500 ms with
  minimum repeat counts. No autonomous movement. Analog release is
  checked via the public stick-axis API when detected; D-pad cadence
  remains an inference (550 ms inactivity timeout). Rapid separate
  D-pad taps may be interpreted as a continuous sequence.
- Disable LHAS cross-row refresh broadcasts; explicit refresh only on
  our panel after size/reset. No shared library code modifications.
- Dedicated private tips row with 22-font heading/body, centered block,
  centered heading, left-aligned body, shorter lines and deliberate gaps.
  Fallback is the library's ordinary text row if template unavailable.
- Icon size 33 -> 31; backpack alone lifted 2 UI units, count font unchanged.
  Existing group spacing and default x=100, y=4 are unchanged.
- Existing 0.5.1 layout and all stock caches remain intact. No new
  mandatory dependencies.
- Lua syntax, XML parse, zip integrity and 237 mock assertions passed.
  PS5 device testing required for real native repeat cadence, release,
  slider callbacks, font/row layout, and icon visual alignment.
- Source reference: supplied LibHarvensAddonSettings 2.2.3 Console/Settings.lua
  and Main.lua; API docs https://kawamonkey-eso.github.io/ESOUIDocumentation/
  (101046 reference; actual console runtime availability is guarded).

Historical changes:
0.5.1 experimental PS5 build
- New defaults: size 100, right, x=100, y=4. Existing layout reset once; stock caches retained.
- Position repeat acceleration uses rapid same-direction value changes, not direct button state. Timeout 220ms; steps 1/10/50.
- Preview 00, higher draw level, dynamic position limits, larger font and reduced group spacing.
- Tips layout adjusted on owned label rows. PS5 runtime verification required.

Remp Furniture Stock 0.5.0 / PS5 gamepad lightweight test build
Author: RempTrommel / API 101051 / Internal ID: RempFurnitureStock
Read-only. No required external dependencies, inventory moves, purchases or automation.

Based on the console-tested 0.2.3 release. Keep four locations: current
backpack, bank, house storage chests (aggregate), and furnishing vault.
Right-aligned layout, yellow cached counts, white live
counts, unknown marker and zero suppression remain unchanged.

0.5.0 (display settings test):
- Display size (50%-200%, 5% steps), right/left alignment, horizontal
  and vertical positions (2 UI unit steps), and reset. Account-wide save.
- Default is the verified 0.4.6 layout: 100%, right, x=102, y=6.
  The selected screen edge remains fixed as the stock row grows.
- Optional settings menu integration via LibHarvensAddonSettings
  (published as LibVotans on consoles). No required dependency; if absent,
  existing stock display still runs, and layout can be edited by commands:
  /rfs layout, /rfs size 100, /rfs position right (or left),
  /rfs x 102, /rfs y 6, /rfs reset.
- Sample stock (1, 5, 105, 7) is visible only while this add-on's settings
  panel is selected; preview does not perform stock queries or start a timer.
- White = live, yellow = last saved, unknown = not obtained, zero = hidden.
  Stock caches and update logic retained; settings reset does not clear them.
- 119 mock checks and Lua syntax validation passed, including all 99 prior
  checks and both alignment modes, preview lifecycle, optional library
  absence, persistence, reset and screen clamping. PS5 settings menu,
  live sample visibility, sizing and alignment remain to be tested.
- Settings adapter follows the console-tested Remp Emote Wheel 1.0.1
  settings and selection callback pattern. Slider/dropdown documentation:
  https://www.esoui.com/downloads/info4106-192057.html
  https://github.com/sirinsidiator/ESO-LibAddonMenu/blob/master/LibAddonMenu-2.0/LibAddonMenu-2.0.lua

0.4.6 (compact pair test):
- Reduce icon-to-count gap from 5 to 4 UI units (approximately one half-width space including label padding).
- Size count labels to measured text width plus 2 units, avoiding excess
  blank space before narrow digits; retain a fallback if measurement fails.
- Preserve 34-unit spacing between storage groups, overlay position and size.
- Exact visual proximity remains to be confirmed on PS5.

0.4.5 (alignment test):
- Move the right edge 26 UI units left (offset -76 to -102).
- Increase spacing between storage groups from 18 to 34 UI units.
- Retain the 6-unit top offset, icon/number spacing and font size.
- Counts already use measured dynamic widths; the right edge stays fixed.
- Exact alignment with notifications must be confirmed on PS5.

0.4.4 (position test):
- Move the overlay upward by 36 UI units (top offset 42 to 6).
  Intended to avoid overlapping the game notification icons.
- The horizontal offset, size, icons and stock processing are unchanged.
- PS5 visual confirmation of notification clearance remains pending.

0.4.3 (native icon test):
- All four storage icons now reference native game textures directly.
  Backpack/bank rendering confirmed on PS5 in 0.4.1. The 0.4.2 PS5
  diagnostic identified the exact chest and furnishing vault texture paths.
  Rendering of those two new references in the overlay remains to be tested.
- Remove the /rfs icons diagnostic and all bundled custom textures.
- Inventory, cache, layout, scheduler and other commands are unchanged.

0.4.0:
- Retire other-character inventory scans and delete only this add-on's
  characters/characterAttempts fields from its active account/world cache.
  Existing chest/vault snapshots are reused.
- Wake the 200ms selection timer on UI scene changes, home entry, housing
  editor state and relevant events. Stop it during normal gameplay when
  no scan or supported selection is active. If scene callback registration
  is unavailable, use a 1s idle fallback.
- Unchanged item stock queries at most once per second, rather than each
  200ms tick; selection, inventory changes and completed cache scans are
  handled on the next active tick.
- No recurring successful whole-storage scans. Refresh on entering own
  home, opening the relevant storage, inventory changes in storage,
  placement/retrieval and relevant inventory events. At most two retries
  following a failed read; hold the last valid snapshot, never save partial
  totals. Explicit zero marker survives empty table serialization.
- No recurring scans of other characters. No Crown Store or placed
  furniture totals. Housing screens still show storage quantities.
- /rfs scan requests a fresh home scan; /rfs displays poll rate and cache
  status. General status/debug commands retained.

Validation: Lua syntax and 91 mock cases passed. This includes the 72
0.2.3 behaviors and new tests for zero idle timer, waking via scenes and
events, stock query throttling, storage moves, bounded retries, migration,
manual refresh, and Crown Store exclusion. This new release's PS5 runtime is not yet verified.
Actual callback/event delivery and cache freshness need console testing.
If a storage-changing event is missed, opening the relevant store or
/rfs scan refreshes. Allow time to finish before leaving the house;
an empty vault needs two confirmed observations while open.

Research (API 101051, static documentation only):
https://raw.githubusercontent.com/esoui/esoui/live/ESOUIDocumentation.txt
GetMarketProductItemInfo, GetMarketProductItemLink,
GetMarketProductFurnitureDataId, and bundle-child functions are private;
normal item-link resolvers do not identify Crown Store products reliably.
GetNextPlacedHousingFurnitureId, GetPlacedFurnitureLink and
GetNumHouseFurnishingsPlaced are public for current housing context.
Placed item and collectible links are distinct. A future all-house total
would need per-house snapshots/visits and verification. Not implemented.

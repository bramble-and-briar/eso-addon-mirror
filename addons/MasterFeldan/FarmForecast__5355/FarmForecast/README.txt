FarmForecast 0.9.21-alpha — By: MasterFeldan
============================================
The Elder Scrolls Online PC/Mac addon for farming and fishing analytics.

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

INSTALL / UPDATE
1. Exit ESO or log out. Back up your existing FarmForecast addon and
   SavedVariables/FarmForecastSaved.lua if you want to preserve history.
2. Replace ONLY the old FarmForecast directory under Documents/Elder Scrolls
   Online/live/AddOns (or the appropriate active ESO AddOns directory).
   Extract this ZIP so FarmForecast/FarmForecast.txt is directly inside AddOns.
   Do not delete the SavedVariables file. Old aggregate histories are preserved.
3. Enable FarmForecast on the Add-Ons list. In Settings > Controls > Keybindings,
   under FarmForecast, assign Open / Close Farming Dashboard. Existing bindings
   should remain. /ff and /farmforecast are alternate ways to open it.
4. Log into a character and start harvesting/fishing. Tracking starts automatically.
   TamrielTradeCentre is an optional installed addon (not bundled here).
   Keep TTC's price data updated. Group tracking uses native ESO loot events.
5. With LibAddonMenu-2.0 installed and enabled, open Settings > Addons >
   FarmForecast for keybind instructions and a read-only overview of its features.
   The menu library is optional and not bundled; the dashboard and keybind
   work without it.

DASHBOARD
- Solo Farm: all personal item loot, with a crafting-materials-only filter.
- Group Farming: all non-fishing personal loot (including combat, bugs, bait,
  containers, and harvests), even while solo. The ranking button cycles through
  By Gold Value (Resources), By Gold Value (Everything), By Total Harvested
  (Resources), and By Total Harvested (Everything). Resource modes show crafting
  materials; Everything modes include all non-fishing loot. This selection
  applies to rankings, totals, TTC detail, Latest Collections and the Group
  Farming calendar; it is independent of the Solo Farm filter. Existing
  rank and item-filter settings migrate to their matching combined mode.
- Group Fishing: fishing catches from your own interactions, source-tagged
  group reports, and recognizable native group fish/catch items; toggle between
  three ranking modes between Tracked Time and Calendar: By Gold Value
  (Fish Only), By Gold Value (Everything), and By Fish Caught. Fish-only
  ranks include ordinary and rare trophy fish (not sacks, bait, roe,
  furnishings or other loot). Only items identified as actual fish by their
  native category are counted. Gold Value (Fish Only) uses TTC sale estimates
  only for those fish; Everything includes every fishing catch. The top
  gold total, TTC price panel, Latest Collections log and calendar always
  include all identified fishing loot, regardless of ranking mode. Both
  tabs remember their own ranking mode and apply the
  chosen time frame. Count rankings use unit quantities, not loot-event counts;
  ties share a rank and zero qualifying units are unranked.
- Post Leaderboard: in either group tab, directly below the ranking button, click to open native
  party (/p) chat with the selected ranking, time frame and farming item
  filter. It includes all displayed participants, not only visible scroll
  rows, and preserves ties, unranked entries and missing TTC prices.
  Group rankings, player details, collection logs, calendars and chat use ESO
  account display names (@Name), including your own. Older records without
  a recorded account identity use the original character name instead. If the
  prior build retained only a normalized character key, recover that name as
  recorded (possibly lowercase). Only records with neither name available show
  Unknown Account. No account names are guessed from character names.
  Press Enter to send; ESO does not permit add-ons to send automatically.
  The dashboard stays open while the native party chat draft is prepared.
  For long leaderboards, send the first numbered part, then click Post Next
  without closing FarmForecast. The addon verifies each draft before advancing
  and never overwrites its own unsent previous draft. If chat entry does not
  open, type /ffpost to retry the current group leaderboard. Changing tabs, selected
  session, ranking or applicable time/item filter starts a new snapshot.
  Party chat is unavailable when solo. No tracking data or settings are changed.
- Retrieve Mats: independent Craft Bag and Bank request lists. Type a material
  name in the visible Material field and click a suggestion or press Enter
  to accept the closest match. Click directly inside either edit field to type;
  Enter or Escape leaves the quantity field. A small typo can still return a suggestion. Enter any whole
  quantity up to 2,147,483,647; source stock and backpack space determine what
  can actually move. Select Recent Session Items prefills crafting materials
  and collected quantities from the current or most recent saved session;
  Deselect Recent Session Items removes only those prefills. Calendar (in
  the upper-right header) displays a month of local dates. Select any date
  to see all personal loot recorded that day, including separate sessions
  and activities. Add to Craft Bag Retrieval / Add to Bank Retrieval copies eligible crafting
  materials into the corresponding request list without withdrawing them.
  Existing manual requests and other dates stay intact, and an already
  imported date/item pair is not duplicated. Review and Confirm to withdraw.
  Older sessions lacking per-item timestamps appear on their starting date
  with a legacy warning; they may include collections from other dates.
  Add Resource inserts another field and scrolls to it. Both request lists
  are continuous native scroll containers, with up to ten visible rows;
  drag the scrollbar or scroll inside the list to reach more requests.
  Confirm and Reset sit side by side just below the list's visible area.
  Confirm authorizes the entire selected list once. Craft Bag requests start
  immediately; confirmed Bank requests wait until you manually open your
  personal bank. Each stack is transferred via ESO's public movement API or
  its documented secure protected API outside combat. Inventory update events
  check actual quantities of the material ID in storage and the entire
  backpack before the next move; link differences or native slot placement
  do not block a verified withdrawal. Periodic verification is a fallback.
  Progress counts verified units against
  the confirmed total. Stop Batch prevents further moves after the pending
  stack. Full backpack, insufficient stock, combat, bank closure, reload,
  or rejected/unverified movement stops the batch and keeps remaining requests.
  If a move is uncertain, enter the actual received quantity before resuming.
  If no items were received, use No Items Received (records zero) instead of
  typing. To abandon the stalled request altogether, click Discard Batch in
  place of Reset; this clears the request list and unlocks the controls without
  repeating any move or changing items already moved. Resetting an independent
  storage list does not discard the other storage's pending move. An in-flight
  request cannot be discarded until verified or timed out.
  No automatic retries. Resume Batch is only needed after an interruption.
  After an interrupted v0.9.18-alpha withdrawal, record the actual quantity
  already received once (only if verified in your backpack), then Resume Batch
  to retrieve only the remaining quantities. Do not reconfirm the original list.
  A new batch waits up to 12 seconds for matching inventory changes.
  If ESO makes the movement API private or unavailable, use the native
  inventory UI; no restrictions are bypassed. Request fields reset only when
  the entire batch finishes. Reset clears requests when no move is unresolved.
  Requests are character-specific and persist across reloads. No session cap,
  pause requirement, guild-bank access, or access to other players' inventory.
  The ESO material catalog is built progressively from native read APIs while
  Retrieve Mats is open, with current stock and previously observed materials
  immediately searchable. The search covers item IDs through 300,000 and is
  not a guarantee of exhaustive future-game items. There is no external data
  service; the catalog is cached per game API version and language.
- Native group tracking is automatic. History
  is accessible via Tracked time > History. No dashboard Settings tab.
- Hover item rows/icons for standard item tooltips; left-click linked rows
  or icons for a popup and right-click Link to Chat. Resource selector names
  retain their dropdown behavior. Native item links are used when available;
  incompatible/missing links cannot be guaranteed to display native tooltips.

The Tracked time card opens a time-frame menu: Current session, Last 30 min,
Last 60 min, and each hour from 2 through 24. The card always shows the total
tracked time of the displayed session; the menu filters counts, values, rates,
projections and goals. The rate denominator is active tracked time overlapping
that rolling wall-clock window; paused/loading/offline time is excluded. Saved
sessions use their recorded ending time. When a manual Finish is pressed it
archives the session and stops tracking; Resume starts a new session. A fresh
login automatically starts a new session regardless of manual stop. Zone changes
and reloadui retain the current session, including pause state. Because ESO's
player-deactivated event also fires during loading screens, the old login is
archived on the next fresh login using its last known exit/tracking timestamp.

Item filter: Everything (default) shows all item loot delivered by ESO's
personal loot event, including materials, motifs, plans, fish, bait, fishing
bags, combat or container loot and other item drops. Source-unknown personal item receipts
are recorded and also counted as non-fishing in Group Farming. Resources shows crafting materials
based on ESO item type, including all craft skills, fishing bait and unfilleted ordinary
fish. Unknown item types are shown under Everything. Neither mode changes
the underlying quantities. The Solo Farm filter applies to its TTC estimates,
projections and goals. Group Farming uses its own combined rank and item scope. Group Fishing always includes every
item type from confirmed fishing interactions and recognizable native group catches,
independently of the filter. Ordinary unmatched remote receipts go to Group Farming. Inventory transfers
and currency are not item loot. Items not emitted by EVENT_LOOT_RECEIVED
cannot be guaranteed to be tracked. Earlier omitted loot is not reconstructed.

Resource statistics: select an item from the clickable resource dropdowns;
None is always an option. Up to four distinct selected resources, two cards by
default. Add Resource expands the section. The additional-collection table and
chart show the chosen resources and combined estimated pace. Each resource has
its own color. Remove Resource removes the last card in red, green, blue order; the first yellow card cannot be removed. The goal tracker independently supports the same four slots and visibly editable target quantities. Item names display in Title Case.
Resource menus show items collected so far in the displayed session (respecting
the item filter). Forecasts use the rolling time selection. Selection and goal
settings persist. Statistics and the graph are compact on the left; the forecast is alongside
 them on the right. The resource list adapts to the number of collected item
 rows. Extra resource cards expand vertically and the main panel scrolls as
 needed. The Resources Collected list has a gold border; Resource Statistics and Resource Goal Tracker
 have purple outer borders and individual color-coded resource cards. The
 purple items-count metric and logo remain unchanged. Each statistics and goal
card retains a matching yellow, blue, green or red crystal even after a
resource is chosen. Item names use native item-quality colors when their
link provides a reliable quality; unknown or mixed variants remain neutral.
The item list scrolls inside its own card; group ranking,
price, and latest collection panels also scroll independently. All add-on
interface wording uses Title Case (except the bottom gold-value disclaimer);
player names, user-entered search text, and native ESO tooltip content are
unchanged. Both group tabs have larger Latest Collections column headings and
collection row text (including player, item, timestamp, and gold value).
The card title retains its prior size, and the row height has been increased
to accommodate the larger font.

GROUP TRACKING
Your own fishing and non-fishing receipts are counted in their respective group
pages regardless of group membership. Remote group collections use only the
native ESO loot-receipt event and current group roster. No other players need
FarmForecast or any communication library. No addon-to-addon broadcasts are
sent or received. Latest Collections is a continuous, scrollable log of
recorded loot in the selected activity/time window. Newest receipts appear
first, with player, item, local collection time and estimated gold value
for the entire receipt. Missing exact variants or TTC prices show as Unpriced.
Group Farming and Group Fishing each open the Calendar, with Personal and
Entire Group views. The entire-group view groups collections by player, with
estimated gold and totals for each. Only Group Farming uses the group item
filter. Retrieval calendar keeps personal, all-item dates available for import;
other players' items are never added to your withdrawal lists.

ESO does not expose other players' actual interaction source in its native loot
event. Recognizable ordinary fish, rare trophy fish (including New Life Festival
fish), fishing-only bait, Wet Gunny Sacks, regional fishing reward containers,
and known aquatic furnishing drops are inferred as fishing. Other unmatched
native items appear in Group Farming. Item-ID category probes may identify
name-only catches without fabricating TTC variants. Native item types and
stable IDs work across languages; exact-name fallbacks use English. Unfamiliar
remote catches may be classified as non-fishing. Group coverage is limited to
native loot events actually delivered to your client.

Local fishing context survives delayed auto-loot and matching native fishing-node
metadata can confirm fishing even after interaction ends. Unrelated combat,
harvesting and opening items are not classified as fishing merely because a
player is nearby or fishing. Earlier alpha saved reports and histories remain
available, including reconciliation of previously recorded peer observations.
No new peer observations are collected.

FISHING CLASSIFICATION REFERENCES
ESO UI API: https://kawamonkey-eso.github.io/ESOUIDocumentation/
ESO-Hub fishing guide: https://eso-hub.com/en/guides/fishing-guide/new-fishing-items-recipes
Fishing bait and decorations: https://benevolentbowd.ca/games/esotu/guide-eso-fishing/
Furnishing names: https://eso.mmo-fashion.com/category/database/acquired/loot/resource-nodes/fishing/
Region container IDs: ESO-Hub market records 139011, 140443, 197853, 217654;
bait IDs: ESO-Hub market records 42873-42876 and 42878. Wet Gunny Sack ID 43757:
https://www.esoui.com/downloads/fileinfo.php?id=2427&page=2&so=DESC

PRICE AND FORECAST LIMITS
TTC completed-sale averages (SaleAvg) only; never listing average, suggested
listing prices, vendor values, or made-up replacement prices. If an exact item
variant or a valid positive sale average is unavailable, the item is unpriced.
Rankings are provisional if not all items have prices. Gold is estimated value,
not actual sale proceeds. Forecasts use observed pace, not confirmed ESO drop
probabilities; rare-drop forecasts can vary dramatically with small samples.
The game does not provide every loot source directly, so a short-lived local
harvest/fishing interaction context is used for attribution (including auto-loot
and loot windows). Ambiguous source events may be missed or misclassified; live
verification across harvesting, fishing, auto-loot, and container opening is
still required. Older pre-v0.5 saved sessions have no timestamp or activity
journal; they remain viewable as aggregate history, but cannot
be accurately filtered by time or source.

TESTING
See TEST-RESULTS.txt. Lua syntax and offline tests do not replace a live ESO
client test. Verify dashboard rendering/scrollbar, each time window, loot source
attribution, actual TTC data, native group loot with another player, and
material catalog lookup, native item interactions, and withdrawal behavior (or the safe disabled state for private transfers) in game before relying on the alpha release.

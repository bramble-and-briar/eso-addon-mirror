KoS Clever Alchemy v2.4.8-beta (Kill On Sight Gaming)
=================================================
ZERO DEPENDENCIES — No Lib* libraries required. Works standalone or alongside
Dolgubon's Lazy Writ Crafter, WritWorthy, TTC, MasterMerchant, ATT & LibPrice.

INSTALL DIRECTIONS:
1. Completely exit ESO (or log out if updating an existing install).
2. Delete any old KoSCleverAlchemy folder in:
   Documents\Elder Scrolls Online\live\AddOns\
3. Unzip KoSCleverAlchemy_v2.4.8-beta.zip into that AddOns folder so you have:
   AddOns\KoSCleverAlchemy\KoSCleverAlchemy.txt
   AddOns\KoSCleverAlchemy\KoSCleverAlchemy.xml
   AddOns\KoSCleverAlchemy\KoSCleverAlchemy.lua
   AddOns\KoSCleverAlchemy\Bindings.xml
   AddOns\KoSCleverAlchemy\KoS_Logo.dds
   AddOns\KoSCleverAlchemy\README.txt
4. Start ESO completely so the logo texture and keybinds register cleanly.
   (Your saved recipes, herb rules, and settings automatically carry over.)

QUICK START:
1. Open any Alchemy Table (auto-opens KoS Clever Alchemy) or type /kosalch.
2. Pick a recipe (green Ready status), choose 1 / 10 / 25, and click Craft.
3. Hover any button — or any sealed Alchemy Master Writ in your bag/bank —
   for instant details (Can Craft, best combo, est. cost, g/v, [>Cap]).

PRICING (AUTOMATIC):
Live reagent prices are pulled automatically in priority order:
  TTC -> MasterMerchant (MM) -> Arkadius' Trade Tools (ATT) -> LibPrice
If none are installed or have data for an herb, built-in Economy Tier
estimates ("Tier Est.") are used automatically.

KEYBINDS (Controls -> AddOns -> KoS Clever Alchemy):
- Toggle Window
- Turn In Next Alchemy Master Writ
- Open Next Unknown Alchemy Writ

USEFUL SLASH COMMANDS (/kosalch help for full list):
- /kosalch              Toggle window
- /kosalch skills       Jump to Alchemy -> Solvent Proficiency
- /kosalch port <elden|mournhold|wayrest>  Fast-travel to Rolis / Faustina
- /kosalch all888       Toggle Curated (94) vs All Combos (888)
- /kosalch ban/pin      Block rare herbs or force surplus herbs in solvers
- /kosalch maxgpv <num|off>  Max gold-per-voucher cap for Master Writs
- /kosalch bankpull on|off   Auto-pull daily writ potions/poisons from bank
- /kosalch yield on|off      Yield daily writs to Lazy Writ Crafter / WritWorthy
- /kosalch resetui      Reset window & Turn-In HUD to default size/position

What's new in v2.4.8-beta (FIRST BETA RELEASE)
----------------------------------------------
- Promoted from Alpha to Beta (v2.4.8-beta / AddOnVersion: 248).
- Sealed Alchemy Master Writ Bag/Bank Tooltips (WritWorthy-style):
  Hovering any sealed Alchemy Master Writ in inventory or chat links appends
  a KoS Clever Alchemy section showing Can Craft / Missing, best herb combo,
  est. total cost, gold-per-voucher (with live price source), and [>Cap].
  Strictly scoped to Alchemy Master Writs only — never alters other crafts.
- Plain-English Labels & Tooltips:
  - Renamed "All U51 (888)" -> "All Combos (888)" (widened button cleanly).
  - Added hover tooltip on Settings "Prices:" showing exact auto-pricing order.
  - Tightened tooltips on Max g/v, Cap Only, and Save Rare.
- Expensive-Herb Burn Guard:
  Pre-Craft All Writs and Auto-Level 1-50 now warn upfront when pricey/rare
  reagents (>=250g or high scarcity weight) are included in the run.
- 1-50 Solvent Prep Check:
  Clicking Level 1-50 warns upfront if you're short on usable solvents for
  your current tier and previews the next Solvent Proficiency milestone tier.
- Shopping List "Copy Herb" Button:
  Cycles through missing herbs/solvents and pre-fills chat input with the
  clean item name for fast Ctrl+C Guild Trader searching.

What's new in v2.4.7-alpha
--------------------------
- Fixed UI Error A2C82833 when clicking "Spend SP -> Open": moved
  CleanupWindowDrawers above OpenAlchemySkillTree so it is no longer nil
  (also verified 0 other forward-referenced locals across the entire file).
- Bumped version to v2.4.7-alpha / AddOnVersion: 247 (still Alpha).

What's new in v2.4.6-alpha
--------------------------
- Fastest possible Alchemy 1-50 milestone loop (minimum clicks allowed by ESO):
  1. Click "Spend SP -> Open": auto-closes our window and the Alchemy Table
     (EndInteraction(INTERACTION_CRAFT)), waits 180ms, and opens Skills ->
     Crafting -> Alchemy -> Solvent Proficiency automatically.
  2. Click + once on Solvent Proficiency: ESO blocks addons from spending SP,
     so that single click is mandatory — right after, Skills closes itself
     automatically and alerts you to press E on the Alchemy Table.
  3. Press E on the Alchemy Table: auto-leveling resumes right where it left
     off (fixed OnStationEnd wiping pausedForSP before auto-resume).
- Bumped version to v2.4.6-alpha / AddOnVersion: 246 (still Alpha).

What's new in v2.4.5-alpha
--------------------------
- Removed the redundant header "Size: %" dropdown (and its stray Bank Pull
  line) so resizing stays clean inside Settings (UI %, HUD %, Reset) plus
  corner drag-resizing on the window.
- Replaced the duplicate "Combo Mode" button in Settings (already on the
  Recipes filter bar) with "Lock HUD: ON/OFF", gave Reset slightly more
  room (UI 96 / HUD 96 / Reset 72), and updated the bottom hint line to
  "Drag window corner to resize".
- Added clickable Alchemy skill-tree shortcut for auto-level milestones:
  when auto-level pauses for a skill point, clicking "Spend SP -> Open"
  (or typing /kosalch skills) opens Skills -> Crafting -> Alchemy straight
  to Solvent Proficiency via real ESO APIs.
- Bumped version to v2.4.5-alpha / AddOnVersion: 245 (still Alpha).

What's new in v2.4.4-alpha
--------------------------
- Added a pinned Quick-Travel strip at the bottom of the Writs tab (always
  visible even when your list is full of writs) with all 3 Rolis Hlaalu &
  Faustina Curio Master Writ turn-in shrines:
    * Elden Root Wayshrine (Grahtwood - AD; excludes Elden Root Temple)
    * Mournhold Wayshrine (Deshaan - EP)
    * Wayrest Wayshrine (Stormhaven - DC; excludes Wayrest Sewers)
  Uses dynamic GetNumFastTravelNodes / GetFastTravelNodeInfo /
  GetRecallCost / FastTravelToNode lookup with out-of-combat check,
  undiscovered-shrine dimming, and live gold-cost tooltips.
- Added slash command: /kosalch port <elden|mournhold|wayrest>.
- Replaced the empty black area in the Writs tab (when 0 writs are active)
  with a clean centered helper card showing Bank Pull, Yield Writs, Max g/v,
  and Unknown container counts plus Shopping List & Refresh Writs buttons.
- Kept the top Writs toolbar to 1 crisp row (Prepare -> List -> Travel).
- Bumped version to v2.4.4-alpha / AddOnVersion: 244 (still Alpha).

What's new in v2.4.3-alpha
--------------------------
- Redesigned the Settings drawer from a tall overlapping column into a clean,
  compact 2-column panel (612x336) split into "Crafting & Display" and
  "Writs, Stock & Tools", with a top-right X close button and a dedicated
  "Bank Pull: ON/OFF" toggle. Never overlaps the bottom Craft dock.
- Clarified the Traits tab workflow: tells you upfront to stand at an Alchemy
  Table, shows per-row readiness ("Ready Pair", "At Table", or "Need 2nd
  Herb"), renames Discover to "Learn (1x)" / "Need Herb" with exact pair
  tooltips, and disables "Learn All Traits" when no pairs are ready.
- Fixed window resize floor mismatch (minY 480 -> 500 to match XML constraints)
  and re-shows the Info Card smoothly after dragging the resize corner.
- Bumped version to v2.4.3-alpha / AddOnVersion: 243 (still Alpha).

What's new in v2.4.2-alpha
--------------------------
- Added opt-in Bank Auto-Pull for pre-crafted daily writ potions/poisons
  (EVENT_OPEN_BANK, /kosalch bankpull on|off, and Size menu toggle).
- Added optional ArkadiusTradeTools (ATT) and LibPrice live pricing fallbacks
  alongside TTC, MasterMerchant, and built-in Economy Tier estimates (still zero
  required libraries).
- Added Writs tab profit summary (total vouchers, est. gold, avg g/v) plus a
  one-click "Cap Only" toggle button to hide overpriced Master Writs.
- Added 1-line "Next:" action hint to the bottom Info Card (Ready - Click
  Craft, Need <herb>, Need usable solvent, or Unlock Laboratory Use).
- Added TOTAL EST. HERBS footer line inside the Shopping List box for easy copy.
- Bumped version to v2.4.2-alpha / AddOnVersion: 242 (still Alpha).

What's new in v2.4.1-alpha
--------------------------
- Tagged as Alpha release (v2.4.1-alpha / AddOnVersion: 241) with (Alpha) in the
  in-game Add-Ons list title (standardized KoS casing), ready to flip to Beta
  once live testing completes.
- Added one-click "Size: 100%" button in the main header with a popup menu to
  resize the main window (70%-150%), resize the floating Turn-In HUD bar
  (75%-150%), lock/unlock Turn-In HUD dragging, or reset layout to default.
- Added HUD scale button beside UI scale in Settings, plus /kosalch scale
  <70-150|reset>, /kosalch barscale <75-150|reset>, /kosalch lockbar <on|off>,
  and /kosalch resetui.
- Includes official KoS_Logo.dds (256x128 transparent 32-bit BGRA DDS), all
  v2.4.0 Phase 2 features, and v2.3.0 Update 51 upgrades.

What's new in v2.4.0
--------------------
- Added Max Gold-per-Voucher cap (Settings -> Max g/v, or /kosalch maxgpv <num|off>):
  flags overpriced Master Writs with [>Cap] and skips them in Pre-Craft All Writs.
- Added Must-Use ("Pin") Herbs in solvers & Trait Mixer (right-click row -> Pin Herb,
  or /kosalch pin/unpin/pins). Pinning automatically unbans and vice versa.
- Added Herb Rules... popup button in Settings to inspect, unpin, unban, or clear
  all pinned/banned herbs without typing slash commands.
- Added Cross-Character Alchemy Overview (account-wide): tracks each alt's Alchemy
  rank, unknown traits, sealed/ready writs, and potion/poison stock (/kosalch alts
  and "Alts: N" readout in the Info Card).
- Added Custom Tags on Saved Recipes (Raid, PvP, Tank, Healer, Solo, Writs, or custom
  via /kosalch tag Recipe = Tag). Filter by tag right in the Saved tab!
- Converted filter buttons (All Types, Role/Tag, Combo Mode, Info Card Dock, Solvent
  Tier) into one-click popup dropdown menus instead of cycling through states.
- Added Coexistence with Lazy Writ Crafter / WritWorthy (Settings -> Yield Writs: ON,
  or /kosalch yield on|off): yields station auto-load and NPC turn-in chatter unless
  you explicitly click our Turn-In Bar.
- Added opt-in Auto-Craft Daily Writ toggle (Settings -> Auto Daily: OFF, or
  /kosalch autodaily on|off) to craft incomplete daily Alchemy writs automatically.

What's new in v2.3.0
--------------------
- Bundled KoS_Logo.dds so the KoS crest renders cleanly in the header.
- Added complete Update 51 recipe coverage via the "All U51 (888)" toggle in the
  Recipes toolbar (and /kosalch all888): dynamically generates all 444 achievable
  potions + 444 achievable poisons from the 38 reagents with exact trait math.
- Added pure (no-extra-trait) combos to Defile Poison IX and Cowardice Poison IX,
  and updated the solver to prefer pure single-trait combos first.
- Trait Mixer upgrades: Right-click any trait chip to Exclude (must NOT appear),
  and unknown-trait synergy combos now display a [+Trait] badge.
- Added Reagent Banning right from the row right-click menu or via
  /kosalch ban <herb>, /kosalch unban <herb|all>, and /kosalch bans.
- Added Gold-per-Voucher (~Xg/v) display on Master Writ rows and upfront batch
  reservation / shortage preview before starting Pre-Craft All Writs.
- Info Card now displays cost per finished potion/poison (~Xg/ea) plus craft cost.
- Added mousewheel scrolling over the recipe / writ / mixer list panel.
- Added self-healing learner for unconfirmed Update 51 writ trait IDs.
- Fixed Shopping List math for Daily Writs (uses remaining/maxCount/curCount +
  Chemistry yield) and Sealed Master Writs (skips already-ready writs, uses
  actual craft count, and adds CP 150 solvents).
- Fixed WritTraitMatchesText false positive where "spell resistance" could match
  "cowardice" (via "ward") or "Physical Resistance" (via "resistance").
- Fixed off-by-one loops in ScanBag and ScanMasterWrits (0..size-1).
- Cursor mode guards now allow-list "hud"/"hudui" instead of a partial scene
  deny-list, and Rolis/Faustina auto-chatter/complete only trigger for Alchemy
  Master Writs (won't interfere with non-alchemy turn-ins).
- Filtered EVENT_INVENTORY_SINGLE_SLOT_UPDATE, skipped full Craft Bag/bank scans
  while the window is hidden, deduplicated GetReadySealedWrits() in Writs tab
  rendering, removed the duplicate OnHide handler, cleaned up Turn-In right-click,
  and used sawDeliver cleanly in HasActiveAlchemyMasterWritQuest.

What's new in v2.2.2
--------------------
- Fixed stuck mouse cursor after writ turn-ins and Alchemy station exits:
  - Added "Auto Cursor After Turn-In: OFF" toggle in Settings (and /kosalch autocursor on|off). OFF is now the default because ESO's SetGameCameraUIMode(true) cannot be cancelled by right-clicking empty screen space.
  - Enabled right-click on the floating Turn-In Bar button itself (OnMouseDown + OnMouseUp + EnableMouseButton) so right-clicking anywhere on the bar releases cursor mode immediately and cancels any pending cursor-restore timer.
  - Updated Alchemy station auto-open/close (OnStationInteract / OnStationEnd) to use SCENE_MANAGER:ShowTopLevel / HideTopLevel consistently so Esc and cursor state never desync.
  - Tightened post-turn-in quest removal window from 10s to 3s, cleared it after use, and added inventory/bank/store/mail/interact/station guards before any optional cursor restore.
  - Added /kosalch cursor emergency unstuck command and a safe HUD SceneStateChanged cleanup when the addon opened cursor mode.
  - Note: In ESO, right-clicking empty screen space never exits UI cursor mode; press the game's cursor toggle key (default '.' or ','), right-click the Turn-In Bar, or type /kosalch cursor.

What's new in v2.2.1
--------------------
- Tightened the direct backpack Ready-to-Turn-In matcher to require CP 150, exact quantity reservation, exact category (potion vs. poison), and strict verification of all 3 required traits from the item's on-use effect text. When uncertain, writs stay Craftable instead of showing falsely Ready.
- Floating Turn-In Bar now inspects the active Alchemy Master Writ quest condition and shows "Need to craft! Use Alchemy table" if the potion or poison is not crafted yet, switching to "Step 2: Press E on Rolis / Faustina" only when ready to deliver.

What's new in v2.2.0
--------------------
- Pre-Craft All Writs now re-solves each Master Alchemy Writ against your live remaining herbs right before crafting, so if an earlier writ uses up one herb, later writs automatically switch to another valid owned herb combination instead of being skipped.
- Added a slightly safer 250ms settle delay between multi-writ crafts and included the skipped count in the completion summary when any writ cannot be crafted.
- Right-clicking the floating Turn-In Bar now immediately releases the mouse cursor back to camera/movement controls (without affecting right-click menus anywhere else in ESO).

What's new in v2.1.9
--------------------
- Automatically exits UI cursor mode (SetGameCameraUIMode(false)) ~150ms after accepting a Master Alchemy Writ quest from the Turn-In Bar or keybind (when the main window, Game Menu, inventory, and crafting stations are closed), so pressing E on Rolis Hlaalu or Faustina Curio works immediately.
- Clicking the floating Turn-In Bar while already in Step 2 (Quest Active) also hides the cursor immediately so E works right away.
- Full hands-free loop: Click Turn In Next Writ -> cursor hides -> press E on Rolis -> quest auto-completes -> cursor returns for the next writ until 0 left.

What's new in v2.1.8
--------------------
- Registered the main window with ESO's SCENE_MANAGER top-level registry so pressing Esc closes KoS Clever Alchemy cleanly (along with its drawers and info card) without opening the System Menu prematurely, while keeping the floating Turn-In Bar visible.
- Hardened post-turn-in cursor restoration so it never forces cursor mode if the Game Menu is open.
- Ensured StopAllAutomation and crafting station interactions cleanly cancel any pending Auto-Open Unknown timer.

What's new in v2.1.7
--------------------
- Fixed Rolis Hlaalu / Faustina Curio chatter selection so pressing E turns in your active Alchemy Master Writ instead of opening the Store.
- Strictly skips Store/Shop/Wares/Goodbye/Writ Voucher lines, prioritizes CHATTER_START_COMPLETE_QUEST and CHATTER_COMPLETE_QUEST, and removes the blind option-1 fallback.
- Ensures the quest completion dialog finishes immediately when an Alchemy Master Writ quest is active.

What's new in v2.1.6
--------------------
- Upgraded Open Unknown to a guarded batch opener with a Stop Opening button, 750ms spacing between boxes, crafting station / combat / full-bag checks, real bag-count tracking, and a 2-attempt stall stop guard.
- Polished the floating Turn-In Bar button to remove the two faint horizontal divider lines from the default ESO button template.

What's new in v2.1.5
--------------------
- Automatically restores the mouse cursor shortly after completing a Master Alchemy Writ at Rolis Hlaalu or Faustina Curio whenever more ready writs remain and the Turn-In Bar is ON, so you can click Turn In Next Writ right away without pressing Enter.
- Skips cursor restoration when 0 ready writs remain (smoothly returning you to normal camera mode) or while in combat.

What's new in v2.1.4
--------------------
- Added direct backpack potion/poison matching fallback for sealed Master Alchemy Writs so writs crafted elsewhere (or when herbs are banked or key cache is empty) are detected as Ready and show the floating Turn-In Bar automatically.
- Added /kosalch writdebug and a compact login summary line when sealed Master Alchemy Writs are in your backpack.
- Updated floating Turn-In Bar position bounds to keep it always visible on-screen.

What's new in v2.1.3
--------------------
- Added live 2-step guided prompt on the floating Turn-In Bar (Step 1: Click button to start writ / Step 2: Press E on Rolis / Faustina).
- Keeps the floating Turn-In Bar visible while an Alchemy Master Writ quest is active, even when the last ready writ book was just consumed, then auto-hides at 0.
- Updated floating Turn-In Bar colors to Bright Imperial Gold (#E8C635) and Deep KoS Crimson (#A80303) on matte charcoal.
- Added clear 2-step hover tooltip with optional Controls -> Keybindings tip.

What's new in v2.1.2
--------------------
- Fixed Open Unknown Alchemy Writ scanner (matches by name, link name, or item ID 217922 without strict container subtype gating).
- Auto-queues newly landed Master Alchemy Writ books on backpack updates and announces queued writs at Alchemy stations.
- Added active Alchemy Master Writ quest check before Turn In Next Writ.
- Updated main window title bar text to v2.1.2.

What's new in v2.1.1
--------------------
- Added "Open Unknown (N)" button in the Writs tab (plus /kosalch openwrit
  and "Open Next Unknown Alchemy Writ" keybind in ESO Controls) to 1-tap
  open stacked Unknown Alchemy Writ containers from your backpack.
  (ESO requires a click or keypress per UseItem() call, so tap once per
  container and newly unboxed Sealed Master Writs appear automatically.)
- Updated the Writs summary bar to show Unknown container count alongside
  Sealed, Ready, and Craftable counts.

What's new in v2.1.0
--------------------
- Reorganized the main window to match the clean KoS Gaming Hub layout:
  6 spacious full-width navigation tabs (Recipes, Saved, Recent, Traits,
  Writs, Mixer) with a gold active underline and live Traits/Writs counts.
- Separated filters into a clean contextual sub-toolbar (wide Search box,
  Ready Only, All Types, Role, Save Rare) with zero clipped button labels
  even at minimum window width (800px).
- Moved "Learn All Traits" into its own clean Traits toolbar and placed
  pagination (Prev / Page / Next) cleanly on the right of the status bar
  for every tab.
- Calmed row styling so ready rows stay clean obsidian with crisp green
  status text, selected rows glow gold, and ready-to-turn-in writs pop.

What's new in v2.0.0
--------------------
- Added Batch Pre-Craft All Sealed Alchemy Writs (Writs tab ->
  "Pre-Craft All Writs", or /kosalch precraftwrits): queues and crafts
  the exact CP 150 solvent + reagents for every ready sealed Master Writ
  in your backpack in one batch (skips writs already crafted).
- Added 1-Tap Chain Turn-In floating overlay ("Turn In Next Writ (X Left)")
  that appears automatically when sealed Alchemy Master Writs have their
  required potion or poison already in your backpack, and hides when 0
  remain. Drag the crimson crest bar on the left to reposition it.
- Auto-accepts offered writ quests triggered by the turn-in button or
  Open & Craft, auto-selects Rolis Hlaalu / Faustina Curio turn-in
  chatter, auto-completes the quest dialog, and updates remaining count
  when each quest completes.
- Added Turn In Next Writ keybind in ESO Controls (Bindings.xml) and
  /kosalch turnin slash command.

What's new in v1.9.1
--------------------
- Added 32 verified recipes to the catalog (62 -> 94 total): all 34/34
  single-trait Potions, all 34/34 single-trait Poisons, plus 8 more
  Update 51 3-reagent Major Mending combinations (Mending + Heroism,
  Shield, Protection, Vitality, Power, and Speed).
- Added Major Mending search aliases so searching "major mending" or
  "mending" finds every Mending recipe.
- Fixed Laboratory Use (3rd reagent slot) detection by checking
  NonCombatBonus, the live Alchemy skill line ability, and the live
  station's 3rd slot, plus live refresh on passive change.

What's new in v1.9.0
--------------------
- Fixed Major Mending potion duration to match live ESO (12.1s base,
  15.7s with Medicinal Use 3/3).
- Added Trait Mixer (Mix tab / /kosalch mix): pick Potion or Poison and
  up to 3 traits to solve matching 2- or 3-herb combos, Load directly,
  or Save as a permanent custom recipe under Saved.
- Added Recent Crafted tab (Recent / /kosalch recent) tracking your last
  8 crafted recipes for fast re-crafting.
- Added Solvent Tier toggle (Settings -> Solvent Tier: Highest/Lowest
  or /kosalch solvent max|min). Writs always use the exact writ solvent.
- Added Shopping List overlay (Settings -> Shopping List... or /kosalch
  shop) totaling missing herbs & solvents for Saved recipes and active
  Writs, with estimated cost and Post to Chat.
- Added native Right-Click row menu (Save/Remove, +Queue, Craft 1x Now,
  Link Combo to Chat, Delete Custom Recipe).
- Improved Queue -> Start confirmation buttons for Learn Traits,
  Level 1-50, and Restock: first click previews count/cost and switches
  the button to Start (N) / Start?, second click begins.

What's new in v1.8.0
--------------------
- Added Info Card dock toggle (Bottom / Left / Hidden) in Settings and
  via /kosalch card bottom|left|off.
- Added in-window Custom Combos panel (Settings -> Custom Combos...)
  to add, export, import, and clear validated 2 or 3 herb combos.
- Added Pricing Source indicator in Settings (TTC / MasterMerchant /
  Tier Est.).
- Added Alerts ON/OFF (sound chimes) and Chat Full/Minimal toggles in
  Settings.
- Added Master Writ voucher counts per row and total voucher summary
  in the Writs status bar.
- Removed the vendor Value line from the info card.
- Included Bindings.xml in the manifest so the toggle keybind loads.

What's new in v1.7.4
--------------------
- Added Essence of Mending + Health + Magicka (3 reagents).

What's new in v1.7.3
--------------------
- New KoS_Logo.dds from the KoS Gaming logo file.
- KoS spelling, crimson and gold now match the KoS branding.

What's new in v1.7.2
--------------------
Fixed:
- The Clear button works again.
- Regular Nirnroot is never used in place of Crimson Nirnroot.
- Update 51 traits for Namira's Rot and Dragon Rheum. The addon now also
  updates its trait list from the game once you know all four traits.
- Restock makes what you asked for and no more. Restock Min now works: saved
  recipes are refilled once they fall below it.
- Writs use the game's own data, so the right solvent, effects and amount are
  used. Finished writs are no longer loaded or crafted again.
- Sealed Master Writs show up, and Open & Craft opens them.
- Craft yields come from your own passives, and recipes with 3 herbs show when
  you still need Laboratory Use.
- Searches like "spell power" and "major brutality" find recipes.
- /kosalch solve and importcombos no longer drop the first letter.
- Chat messages print once.
- A failed craft or a full bag stops the run and says why.

New:
- The KoS Gaming crest is included and shows in the window header.
- Learn Traits and Level 1-50 ask before they start (click twice). Each herb
  pair is tried once, and leveling pauses after 200 crafts.
- Leveling skips pairs worth more than 250 gold. Change it with
  /kosalch maxcost 500
- Herbs and solvents in your bank count.
- Reagents, crafting and writs work in every game language. The addon's own
  text and herb names are still English.
- Drain Health Poison IX recipe. Damage Health and Damage Stamina poisons now
  use the game's names.
- /kosalch addcombo checks that your combo really makes the recipe.

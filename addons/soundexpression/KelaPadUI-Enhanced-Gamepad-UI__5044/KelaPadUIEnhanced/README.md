# KelaPadUI Enhanced

> **AI disclosure:** The code in this add-on is written and refactored with the
> help of AI (Claude, by Anthropic), under strict project guidance and with human
> edits. I test it in game.

**Requires:** `LibSets`. Everything else is optional (see
[Requirements](#requirements)).

## At a glance

New in 3.2.2: Group Finder notifications. Choose the groups you are looking
for, and a chat message, an on-screen notification, or both tell you when one is posted
and which roles it still needs. The link in the chat message opens the group in the
Group Finder, ready to join. The Sets browser is rebuilt: it lists 25 sets that were
missing, leaves out six that left the game, and works like the other tables, which now
have one button to clear all filters. And your previous listings are easier to read.

New in 3.2.1: seasonal events such as the New Life Festival on the dashboard, with the
time left when the dates are known; completed Tamriel Tomes challenges claimed for you;
a table of what changes your companions' rapport; Undaunted pledges recognized in every
game language; and a separate setting for recording Infinite Archive fights.

New in 3.2.0: a dungeon finder that shows each dungeon's style pages, monster set,
armor sets, and achievements, and colors the dungeons you have a pledge for; a
setting for crafting favorites and Products; trade history, companion progress, and
the daily reset time kept separately for each server; and trading tooltips that add
to the game's own tooltip instead of replacing it.

## About

KelaPadUI Enhanced is a maintained successor to the original KelaPadUI add-on.
It adds item and trading information, daily-progress tracking, and quick access
to the screens you use most to the Elder Scrolls Online gamepad interface, and it
keeps the core controller layout intact.

U51 Note: This addon fixes some base-game bugs in battlegrounds that should be resolved
in U52. I'll remove the fixes when ZOS implements the fix natively.

## Requirements

- The Elder Scrolls Online gamepad UI (controller mode).
- `LibSets` (required).
- API version `101051`.

Optional integrations are detected at runtime. Missing libraries only disable
the features that use them:

| Add-on | Used for |
| --- | --- |
| `Tamriel Trade Centre` (TTC) | TTC price data in tooltips and trading screens. |
| `Arkadius Trade Tools` (ATT) | ATT sales data, guild statistics, and guild colors. |
| `Master Merchant` (MM) | MM sales averages in tooltips, the guild store price table, and deal ratings. |
| `LibCustomMenu` | Player context-menu actions in chat and social lists. |
| `LibItemLink` | Other-quality price comparison rows in trading tooltips. |
| `USPF` | The Skill Points row on the dashboard. |
| `LibDebugLogger` | Optional diagnostic logging. |
| `PersonalAssistant` | Permanent-junk and banking-rule actions in the gamepad inventory. |
| `Loot Log` | The Loot Log screen in the KelaPadUI² menu. |
| `Collectibles Tracker` | The Collectibles Tracker screen in the KelaPadUI² menu. |
| `Raidificator` | The Raidificator screen in the KelaPadUI² menu. |
| `LibCombat` (installed with Combat Metrics) | The Fight Stats screen in the KelaPadUI² menu. |
| `LibFoodDrinkBuff` | Food and drink on the Fight Stats Loadout and Overview pages. |
| `LibGroupCombatStats` | The Fight Stats Group page: members' DPS, HPS, and class skill lines, when they run an add-on that shares them. |
| `LibCharacterKnowledge` | The Character Knowledge browser and other characters in Trait Research. |

The trading features need at least one of TTC, ATT, or MM. Any provider works
alone, and they are used together when installed.

## Installation

1. Close The Elder Scrolls Online.
2. Delete the old `KelaPadUI`, `KelaPadUIBuyingData`, and `KelaPadUIListingData`
   folders from `Documents/Elder Scrolls Online/live/AddOns/` if they exist.
   KelaPadUI Enhanced refuses to start while the original is installed, because
   the two cannot run together.
3. Copy the `KelaPadUIEnhanced` folder into:
   `Documents/Elder Scrolls Online/live/AddOns/`
4. Install `LibSets` and any optional add-ons you want to use.
5. Start the game and enable the add-on from the Add-Ons menu.
6. Use `/reloadui` after changing reload-gated settings.

Minion and ESOUI installations use the same folder layout.

### Upgrading from the original KelaPadUI

Settings and trading history from the original are not imported: this add-on
starts with its own settings. The same goes for an update from a version of
KelaPadUI Enhanced before 3.0.2; install 3.2.1 first to keep them.

## Features

### Gamepad item and trading tooltips

- Adds TTC price data, ATT sales data, and Master Merchant sales averages to
  gamepad tooltips.
- Works in the guild store, bank, vendors, and crafting stations.
- Shows deal ratings, price comparisons, quality rows, production rows, and
  crafting-component rows.
- Keeps TTC, ATT, and MM independent: each provider fills only the rows it
  supports, and unavailable data is shown as `N/A`.
- Adds a known-item filter and price-effect filter to guild-store searches while
  keeping the normal paginated results.
- Tracks buying, listing, and removal history per server, with retention cleanup on load.
- Adds ATT guild statistics and guild colors to trading tooltips.
- Marks guilds that have a hired trader with the guild trader icon in the guild
  list, and shows where the trader is in the guild store tooltip.

### Sets browser

- Adds a dedicated gamepad sets browser to the main menu, with every set `LibSets`
  knows that is still in the game.
- Filters on the left: a search (names, bonuses, locations, drop mechanics), source,
  obtainable items, possible bonuses, binding, location, and DLC. The filters in use
  show above the table, and one button clears them all.
- The table lists each set's name, what it is made of, its type, where it drops, and
  its DLC. Every column sorts from its header, or with L1 and R1.
- The tooltip shows the set's bonuses and how to get it. Compare puts another set's
  bonuses beside it.
- Select opens the set's window: open one of its places on the map or, for sets that
  do not bind when picked up, choose a quality, preview the pieces beside what you
  wear, and put links to them in your chat box.
- Can be hidden from the main menu with its own setting.

### Item set search

- Search set names in gamepad Item Set Collections and the transmute station's
  reconstruction screen. Search filters the existing categories and respects
  the game's item filters.
- Use the Search Sets keybind to enter or clear a search and change the game's
  locked-item and equipment filters. Changes apply immediately. The search is
  cleared when leaving the screen. The Additional gamepad filters setting
  enables these and future additional menu filters; changing it requires a reload.

### Recipe filters

- Use the Recipe Filters keybind at gamepad crafting stations to search recipe
  names and select color-coded qualities. Provisioning also supports CP 150-160,
  Unique Dishes (Delicacies), and other levels; furnishing plans have separate
  filters.
- Multiple selections within a group match any selected option; leaving a group
  unchecked shows all. Ingredient, skill, and quest choices are also available
  in this menu; filters set in the game's separate Options menu still apply.

### Crafting favorites and Products

- Provisioning: L3 stars the highlighted recipe, and the Recipe Filters menu has
  a Favorites only option.
- Alchemy and enchanting: fill the slots (a solvent and two or three reagents, or
  the three runes) and press L3 to save the mix. The filter button opens
  Favorites; choose a row to fill the slots from your bags in one press (nothing
  is filled when an ingredient is missing), and press X to remove it. Each
  favorite is named for the product it makes. L3 gives way to writ cycling while
  two or more writs are active. Favorites are shared by all characters.
- Products is an entry below Create on the alchemy and enchanting root lists. It
  lists every product the items in your bags (backpack, bank, and craft bag) can
  make, with a search box in the header, the item tooltip beside the list, and
  how many you can make on each row. A (Select) fills the slots and opens Create,
  X favorites the product, Y refreshes the list, L2 and R2 page through it, and
  the filter button opens Product Filters: only what you can make now, level
  (champion points count), type, aspect rune (glyphs), and effects (positive and
  negative effects for potions and poisons). Several effects must all be on the
  product. Filters last until you reload the UI.
- The product list is saved for each character and opens at once; it is built
  again only when you press Refresh list, because it depends on the traits and
  runes that character has learned.
- Favorites and Products are turned off with the Crafting favorites and Products
  setting. Provisioning favorites also need Additional gamepad filters.

### Achievement filters

- Search achievement names and descriptions from the gamepad achievement
  category list or an individual category. Filter by earned/unearned, progress,
  or tracked achievement.
- Achievement selections last for the current UI session, including zone changes,
  but are not saved across logout or `/reloadui`. These filters use the same
  Additional gamepad filters setting and shortcut as the set and recipe filters.

### Antiquities

- Adds search, difficulty, rarity, type, lead status, recovery status, and codex
  filters to the gamepad antiquity journal under the Additional gamepad filters
  setting.
- Shows missing lead details, including where each lead can be found.
- Keeps the journal readable with the existing gamepad navigation.

### Companion information

- Shows companion level, rapport, and active-companion details when talking to a
  companion.
- Adds rapport stages and a table of rapport sources (amount, action and cooldown)
  to the companion tooltip, in every supported language.
- Adds the passive perk and its description, level and XP, rapport progress and
  tier, and equipped gear with weight and trait to the gamepad
  Collections > Allies > Companions tooltip, so off-duty companions can be
  inspected.
- Slotted skills and the ultimate are recorded with the build but are not
  displayed for now.
- Rapport changes can show as a line in your chat window that only you see;
  turn it off with Rapport changes in chat.
- Companion builds are recorded while the companion is summoned and shared by
  all characters on the same server; rapport is recorded per character. Missing data is never
  invented, and cached rows are labeled as recorded while summoned.

### Dungeon finder and pledges

- Colors the dungeon with your active pledge in the dungeon finder: blue while the
  pledge is active, green once it is ready to turn in.
- Shows each dungeon's monster mask and shoulder style pages, its monster set
  pieces (greyed out until collected), how many pieces of each armor set you have,
  and your achievements for it, without scrolling.
- Tracks Undaunted pledges for the current character and reset day. Pledges are
  recognised by quest and dungeon, so they work in every game language.
- `/pledges` (or `/pledge`) prints the current pledge status in chat.

### Group Finder notifications

- Notifications in the Group Finder menu watches for the groups you are looking for.
  Turn on each category you want (dungeons, arenas, trials, and so on) and set its
  filters, as you would for Find Group.
- When a matching group is posted, you get a chat message that only you see, an
  on-screen notification, or both. They show the roles the group still needs, and
  the link in the chat message opens the group in the Group Finder so you can join.
- Choose how often to search, from every 10 seconds to every 5 minutes, and whether
  to be told while you are in a group.
- Turn it off with Group Finder notifications.

### Tamriel Tomes challenges

- Claims a Tomes challenge as soon as it can be claimed, so the claim prompt does
  not stay on screen, and again for each further level of the same challenge.
  Challenges that were ready when you logged in are claimed once the character
  has loaded.
- Collects the daily login challenge too, after every daily reset.
- Each claim prints a colored `[KPUI]` line in your chat window that only you see:
  the challenge, what it gave, how many levels you have claimed, and a line when
  the Tome reaches a new page. Turn it off with Auto-claim Tome challenges.

### Chat tools

- Adds Send Mail and Jump to Player actions to the player context menu when
  `LibCustomMenu` is installed.
- `/keyboardmap` opens the world map.
- `/achievementsearch <text>` opens Achievements with the search box filled.
- `/linkachievement <trial>` links your highest completed achievement for a trial.
  `/linkachiev` and `/link` are aliases.

### Map rally point

- Adds a gamepad keybind to the world map for setting or removing the group rally
  point at the map cursor.
- The keybind stays available while the map options are open.

### Main-menu quick access

- Adds a Quick Access submenu to the gamepad main menu, opened with the Options
  (tertiary) button. It uses the menu's built-in Select and Back keybinds and
  adds no main-menu row.
- Shortcuts to the group finder, Rumours, Mail, antiquities, the Sticker Book,
  the Companions collection page, and your primary house.
- The Events section provides Tome Challenges, PVP Veterancy, and Golden Pursuit;
  unavailable seasonal activities are disabled.

### KELAPAD dashboard

A passive dashboard shown beside the gamepad main menu. It is filled when the
menu opens, so nothing is polled while it is hidden, and it scrolls with the
right stick when the rows are taller than the panel. Countdowns keep ticking
about once a minute while the panel stays open.

- **Daily** - daily reset countdown, crafting writs, Random Dungeon and
  Battleground rewards, Infinite Archive progress, and Undaunted pledges with
  per-pledge status.
- **Events** - Golden Pursuit, Tamriel Tomes, and PVP Veterancy progress, each
  with the time left in its event or season, plus active seasonal events such as
  the New Life Festival or the Night Market and any additional promotional
  campaigns. A seasonal event shows its time left when its dates are known. The
  dates come with each add-on update; to get newly announced ones sooner, save
  [DownloadEventDates.bat](https://github.com/delli007/KelaPadUIEnhanced/blob/master/DownloadEventDates.bat) (Windows) or
  [DownloadEventDates.sh](https://github.com/delli007/KelaPadUIEnhanced/blob/master/DownloadEventDates.sh) (Mac and Linux)
  from GitHub into the add-on folder, run it, then type `/reloadui`.
- **Character** - ESO Plus status, level, Champion Points, PvP rank, research
  progress with the time to the next research completion, skill points, and
  skyshards.
- **Capacity** - backpack, bank, and transmute-crystal usage with warning colors.

Daily progress is tracked per character and survives `/reloadui`. The writ,
archive, and pledge rows share one journal scan and clear after the daily reset.
The research row counts the same traits as the Trait Research browser, so both
show the same researched / total figure.

### Trait Research browser

Shows every crafting research trait against every research line, on one page,
for any character on the server you are playing.

- Summary (top of the left pane): one table for every character, with a column
  per crafting station and a total. Each cell shows researched / total, a
  progress bar, and what the station is doing: traits in progress with the next
  finish, Complete, or Idle when traits remain but nothing is running. Below it,
  the research queue lists every running research across all characters,
  soonest first.
- Left pane: the characters on the server you are playing, logged-in character
  first, with the research summary on two lines under each name. Any other
  character's knowledge comes from LibCharacterKnowledge when it is installed;
  without it only the current character is listed.
- Right pane: the whole matrix at once, split into a weapon, armor, and jewelry
  section because the game uses a separate trait set for each. The weapon and
  jewelry sections share the first row (jewelry against the right edge) and armor
  takes the second. Each section is named, and every group has a single-line
  heading with its researched / total count, such as "Heavy Armor  24/63".
- All sections share one column width, so the weapon and armor columns line up
  vertically, and neighbouring groups are separated by a small gap.
- Cell states: a green check for researched, a yellow timer for research in
  progress, an orange plus when an unlocked item for that trait exists, and a red
  cross when there is none.
- Item availability covers the backpack and bank for the current character, and
  the bank for the other characters on the server.
- Active research appears below the matrix in four station columns, with each
  research line, trait, and countdown. Use the right stick to scroll the right
  pane when its contents do not fit on screen.

### Loot Log, Collectibles Tracker, and Raidificator

- Three gamepad screens, one for each add-on, in the KelaPadUI² menu. Each
  appears only while its add-on is installed. L1 and R1 switch between an
  add-on's pages. The filters (search first) are on the left, with one button to
  clear them all, and the table fills the right.
- Right on the D-pad moves into the table. Up from the first row selects the
  column headers; A sorts by the selected column, and again reverses it. LT
  and RT jump to the first and last row. B returns to the filters.
- A runs the entry's action (or lists them when there are several), and R3
  shows or hides the entry's tooltip.
- Loot Log has Loot History and Materials pages. Filter the history by who
  looted it (you, others, or one player), category, quality, time range, set
  items, notable loot, and uncollected items. Materials shows what you looted
  and how many you own, filtered by type, quality, and stock.
- Collectibles Tracker has Collectibles and Event Collectibles pages. Filter
  by source, status (collected, not collected, in progress), category, and
  whether to show Premium Tome items and manually hidden ones (both off by
  default); hide or unhide an entry with A, which also hides it in the
  keyboard window.
- Raidificator has Achievements and Score History pages. Filter the history by
  content, account, character, server, and time range, or show only each
  character's best clear. Filter achievements by category, progress, and the
  type you are still missing (clear, hard mode, speed run, no death,
  trifecta); X links a zone's cleared achievements in chat and Y the uncleared ones. Multi-account
  data is not shown.
- These read each add-on's own saved data, since none offers an API, and only
  read it. Opening the add-ons from their keybinds still shows the keyboard
  window.

### Fight Stats

> **Beta: feedback wanted.** Fight totals (damage, DPS, healing, damage taken)
> and the group's total damage come straight from LibCombat. Everything else
> is calculated by KelaPadUI from LibCombat's combat events, the way Combat
> Metrics calculates it. The game does not say who dealt another player's
> hits, so other members' own DPS and HPS are what their add-ons share through
> LibGroupCombatStats. Some figures are new and have no Combat Metrics
> equivalent to check them against: damage type shares, the gear sets a group
> member is probably wearing (inferred from their buffs), and a battleground
> match recorded as one entry. If a number looks wrong, please report it (see
> [Reporting bugs and requesting features](#reporting-bugs-and-requesting-features)).

- A gamepad screen with your recent fights, from LibCombat (installed with
  Combat Metrics). Your fights are listed on the left, each with its content
  type (Battleground, Trial, Dungeon, Arena, Overland, and so on) and zone.
  L1/R1 switch the pages on the right, and the right stick scrolls:
  - Summary: one screen with no scrolling. Your damage, DPS, boss or top
    target damage, healing, damage taken, duration and deaths, how your damage
    split (direct or over time, single target or area, crit rate) and your top
    three skills; penetration and critical damage against their caps, active
    time, weave time and errors, your best ten seconds, ultimates cast, main
    damage type, and magicka or stamina that ran low; then the group's damage,
    your share and the top DPS (in a group) or your top targets (solo), how
    many essential buffs and debuffs were up with the ones missing most named,
    your mundus stone, food and potions (red when missing), and your gear in
    brief: armor weights, the weapons on each bar, and your sets.
  - Stats: your own fight, for every target or one (X). Your share of the
    group's damage on it, front and back bar time, damage, casts and weave;
    offense, rotation, resources, healing and mitigation, ordered by your role;
    the essential buffs and debuffs with their uptimes (red when missing); how
    your damage splits by type, direct or over time, single target or area;
    damage, healing (with who received it) and damage taken by skill; the
    healing you received, by healer and by skill; the synergies you used; and a
    death recap for each of your deaths.
  - Group, when LibGroupCombatStats is installed: Y picks the whole group or one
    member, and X a target for the whole group. The whole group shows the
    group's damage and your share, each member's DPS, boss DPS or damage, and
    HPS as their own add-ons share them, how well the group kept each essential
    buff up, deaths and revives with a death recap of the hits and heals before
    each death, the fight over time, what hurt the group, and each member's
    damage taken. A target shows the group's damage to it, your part, and its
    debuffs. A member shows what they share, their damage taken, deaths and
    death recaps, the buffs that were on them, their class skill lines and the
    gear sets their buffs point to (marked as inferred).
  - Loadout: your character sheet, with race, class, role, attributes, skill
    lines, skill bars with scribed scripts, mundus, food and potions, every
    piece of gear with its trait and enchant, and the champion stars you had
    slotted. Y picks a group member instead, for the
    skill lines they share and the sets their buffs point to.
  Fights are remembered between reloads and logins. The right stick deletes
  the selected fight or all of them, after asking.
- Weapon and spell versions of a buff count as one, at the higher of the two,
  as the game counts weapon and spell damage and critical: Major Brutality and
  Major Sorcery, Major Savagery and Major Prophecy. Debuffs your group puts on
  an enemy count toward your penetration and critical damage like your own.
- Buffs and debuffs are recognised in every game language.
- PvE fights are recorded one by one: group dungeons, trials, arenas,
  and houses with Record PvE fights, the Infinite Archive with Record Infinite
  Archive fights, and the open world, delves, and public dungeons with Record
  overland fights (off by default). A
  battleground is recorded as one entry when the match ends. Cyrodiil, Imperial
  City, Vengeance, and Jerall Pass are never recorded, so the game stays smooth
  there.
- Record full fight log (off by default) saves every combat event of your three
  newest fights with them, for anyone helping to check Fight Stats' numbers.
- Fights kept sets how many Fight Stats remembers (10 by default). Combat Metrics
  keeps its own history with its own setting. Its help text estimates the memory
  used. When the list is full, trash pulls make room before boss fights and battleground
  matches do, so a run of trash never pushes your boss fights out.
- In the fight list, boss fights are amber, battleground matches blue, and
  other fights grey.

### Character Knowledge

- A gamepad browser for LibCharacterKnowledge, the library that Character
  Knowledge and other add-ons use to record what each character knows. Open it
  from the KelaPadUI² menu; it appears when the library is installed.
- Filters on the left: a search, Server, Character, Type (Recipe, Furnishing
  Plan, Motif, Scribing), Quality, and Known. The filters in use show above the
  table.
- The table lists each item with its icon, type, quality, level, how many
  characters know it, and whether the selected character does. Every column
  sorts from its header, or with L1 and R1, and the item's tooltip shows on the
  right.

### PersonalAssistant integration

- Adds Mark as Permanent Junk and Unmark as Permanent Junk to the gamepad
  inventory actions prompt when PersonalAssistant is installed.
- Adds Add Banking Rule or Edit Banking Rule beside them. It opens a gamepad
  dialog for PersonalAssistant's custom banking rule on that item: the bag
  (backpack, bank, or an unlocked house bank), whether it keeps exactly, at
  most, or at least the quantity, and the quantity. Editing a rule also offers
  Delete, after a confirmation. PersonalAssistant's own rule window needs a
  mouse, so this saves the rule in the same form that window does, and it
  shows up there too.
- Each action appears only when that kind of rule is turned on in
  PersonalAssistant. Enabled by default when PersonalAssistant is present.

### PS5 button map

- Replaces Xbox controller button icons with PlayStation 5 icons.
- Off by default; the setting applies without a reload.

### Fixes and patches

- **Group menu fix** - Stops the gamepad group menu from reacting to group
  events while it is closed. This is a long-standing gamepad bug: a background
  rebuild attaches the menu's empty member list and background panel to whichever
  scene is current, and clears that scene's help or item panel. Summoning or
  dismissing a pet is enough to trigger it. Add-ons that rebuild the closed menu
  are covered as well. On by default and reload-gated.
- **U51 BG Fixes** - Restores L2/R2 battle-round paging on the Battleground
  scoreboard, corrects the 6v6v6 and 9v9 scoreboard row heights, and unlocks the
  Activity Finder Battleground entry as soon as its data loads. These mirror the
  ZOS fixes expected in U52.

### Account-wide settings

- **Share settings with all characters** - Keeps the game's Camera,
  Interface, Nameplates, Social, or Combat options the same on every character,
  with one toggle per panel. Turning a toggle on copies the current character's
  options; after that, a change on any character reaches the others at their
  next login. Off by default; applies without a reload.
- Options the game already keeps for the whole PC (camera inversion and
  sensitivity, for example) and the text language are left alone.

### Ability bar

- **Stack counts on both rows** - Shows stack counts on the active bar and on
  the back row, including stacks the game only shows as a glow (Seething Fury
  on Molten Whip, Crux on Arcanist skills). When those stacks expire, the time
  left shows as a timer on the skill.
- **Expiry warning** - The back row's timer turns red a few seconds before an
  effect ends.
- **Taller back row** - Raises the back row so more of each skill icon shows.
  The timer's progress bar and a seconds countdown can each be turned on or
  off.
- **Global cooldown bar** - An optional bar that shows the global cooldown in
  combat, or the whole cast or channel time of a longer skill, and turns green
  for a light attack window you set. Place it with the
  game's Edit HUD, which also sets across or upright and its length.
- **Always show back row** - Keeps every skill on your other bar visible, not
  only the ones with a running effect. Your ultimate is left out.
- **Attribute bar shift** - Moves the Magicka and Stamina bars toward the
  health bar.
- **Health bar height** - Raises or lowers the health bar. Both bar settings
  work with the game's Edit HUD: a bar you moved there keeps its position.
- Off by default (the shift is 0). The enhancements stay off while Fancy
  Action Bar+ or Action Duration Reminder is loaded.

## Settings

All settings live in the KelaPadUI section of the gamepad settings menu. They are
stored account-wide in `KelaPadUIEnhanced_SV`.

- Feature toggles for companion info, dungeon finder, Group Finder notifications,
  chat tools, map rally,
  additional gamepad filters, crafting favorites and Products, Tome challenge
  auto-claim, antiquity lead
  details, main-menu quick access, the dashboard, PersonalAssistant junk and
  banking rules, and the PS5 button map.
- Fixes and Patches toggles for the group menu fix and the U51 battleground
  fixes.
- Account-wide sharing of the game's Camera, Interface, Nameplates, Social, and
  Combat options.
- Ability bar enhancements (stack counts, expiry warning, back row height and
  timer style) and the attribute bar shift.
- Journals and Browsers toggles for the sets browser, the trait research
  matrix, Character Knowledge, Loot Log, Collectibles Tracker, and Raidificator.
- Fight Stats: the screen itself, PvE, Infinite Archive, overland and battleground recording, the
  number of fights kept, and the full fight log.
- Settings that work with other add-ons list them in their help text, each
  marked found or not found (or, for add-ons that turn a feature off, loaded or
  not loaded).
- Trading master toggle, ATT analysis period, and per-surface tooltip toggles for
  the guild store, bank, vendors, and crafting stations.
- Guild statistics, ATT price information, listing rows, quality rows,
  production rows, and crafting-component rows.

Some settings require a reload to take effect; the settings screen shows a
prompt when that is the case. See `docs/SETTINGS.md` for the full setting list
and IDs.

## Commands

| Command | Action |
| --- | --- |
| `/pledges`, `/pledge` | Show current Undaunted pledge status. |
| `/keyboardmap` | Open the world map. |
| `/achievementsearch <text>` | Open Achievements with a search. |
| `/linkachievement <trial>` | Link the highest completed trial achievement. |
| `/linkachiev`, `/link` | Aliases for `/linkachievement`. |

## Compatibility

- Languages: English, German, French, Russian, Japanese, Spanish, and Simplified
  Chinese, picked automatically from the game client's language. Other clients
  fall back to English.
- No automation, botting, or gameplay automation is included. All features are
  read-only information or UI shortcuts.

## Reporting bugs and requesting features

The preferred place for bug reports and feature requests is the GitHub issue
tracker:

- [Open a bug report or feature request](https://github.com/delli007/KelaPadUIEnhanced/issues/new/choose)
- [Browse open and closed issues](https://github.com/delli007/KelaPadUIEnhanced/issues)

<!-- bbcode-skip -->
If you do not have a GitHub account, you can also comment on the add-on page:
[KelaPadUI Enhanced on ESOUI](https://www.esoui.com/downloads/info5044-KelaPadUIEnhanced.html).
Tag the comment with `#bug`, `#enhancement`, `#request`, or `#issue` so it is
mirrored into this tracker automatically.
<!-- /bbcode-skip -->
<!-- bbcode: If you do not have a GitHub account, you can also comment on this add-on. Start the comment with `#bug`, `#enhancement`, `#request`, or `#issue` and it is mirrored into the GitHub tracker automatically. -->

Include the add-on version from the listing or `changelog.txt`, your platform
(PC, PS5, or Xbox), whether ESO Plus is active, the steps that reproduce it, and the expected and actual result.
`LibDebugLogger` (https://www.esoui.com/downloads/info2275-LibDebugLogger.html) output helps when the game logs an error.

<!-- bbcode-skip -->
## Documentation

- `docs/SETTINGS.md` - settings model, IDs, and how to add or retire a setting.
- `docs/TRADING_HOUSE.md` - trading modules, history storage, and test checklist.
- `AGENTS.md` - rules, layout and commands for working on the add-on.
- `docs/DEVELOPMENT_NOTES.md` - common pitfalls, how the features work, and in-game checks.
- `docs/RELEASING.md` - packaging, GitHub Actions, and ESOUI upload.
- `TODO.md` - open work.
- `changelog.txt` - release history.
- `.claude/factory/README.md` - the agent factory used to develop and check this add-on.
<!-- /bbcode-skip -->

## Credits

- Original add-on: KelaPadUI by @rkirgizov, which this add-on continues.
- Current maintenance: Only me for now.
- `LibSets` (Baertram) and the optional libraries and add-ons listed above are
  maintained by their respective authors.
- Fight Stats reads its fight data from LibCombat and calculates figures the way
  Combat Metrics does (both by Solinur). Buff and debuff ability ids were taken
  from Combat Metrics and HodorReflexes (@andy.s, @m00nyONE).
- Synergy cooldown ids come from BSC's Advanced Synergy (BloodStainChild666).
- Trial and arena achievement ids, used by the chat tools' achievement links,
  come from Pithka's Achievement Tracker (@pithka).
- The group dungeon test (`GetCurrentZoneDungeonDifficulty`) follows Code's
  Combat Alerts (@code65536) and CrutchAlerts (Kyzeragon); the arena zone ids
  match CrutchAlerts and Raidificator.
- The positive and negative alchemy effects in the Products filters follow the
  grouping of traits in PotionMaker (Facit, Khrill, and votan).
- Antiquity lead locations are derived from the UESP Wiki
  ([Antiquities by Zone](https://en.uesp.net/wiki/Online:Antiquities_by_Zone)),
  used under [CC BY-SA 2.5](https://en.uesp.net/wiki/UESPWiki:Copyright).
- Where AI-assisted research drew on another add-on's code or data, that source
  is credited here and in a comment next to the code that uses it.
- The Elder Scrolls Online is a trademark of ZeniMax Media Inc. This add-on is
  not created by, affiliated with, or sponsored by ZeniMax Media Inc.

# New Life Festival Plus (Season 2 Compatible)

A separately installable update of the New Life Festival helper originally created by tim99. The original author credit is retained; PhoenixWeb maintains this fork.

## What changed

- Removed obsolete Event Ticket tracking, reward interception, and the optional ticket-saver dependency.
- Added the eight newer daily quests to the quest display: Cold War, Food for New Life, The Dragon's Hoard, The Hunt for Dakoi, The Mudman, Betnihk's Boon, The Judgment of Garth, and The Desert and the Sea.
- Grouped same-area newer quests as indented, individually clickable rows beneath their original New Life quests: Cold War under Snow Bear Plunge, Food for New Life under Mud Ball Merriment, The Dragon's Hoard under The Trial of Five-Clawed Guile, The Hunt for Dakoi under Fish Boon Feast, The Mudman under War Orphan's Sojourn, Betnihk's Boon under Stonetooth Bash, and The Desert and the Sea under Signal Fire Sprint.
- Old Life Observance dynamically appears as a same-level sibling immediately after Food for New Life, The Dragon's Hoard, or The Judgment of Garth when its selected shrine is in Auridon, Reaper's March, or the Rift; it remains standalone for other destinations. Lava Foot Stomp and Castle Charm Challenge remain standalone.
- Updated quest travel: Cold War uses the Snow Globe home, The Judgment of Garth uses Skald's Retreat, and The Desert and the Sea uses Sentinel.
- Wayshrine fast-travel for Food for New Life, The Hunt for Dakoi, and The Mudman now uses the nearest discovered wayshrine to the active quest objective. Food for New Life falls back to Vulkhel Guard when the objective location is unavailable.
- Added automatic dialogue progression and closing after acceptance for the new quest givers, with a dialogue-loop guard for those givers.
- Renamed addon globals, controls, bindings, localization IDs, and saved variables so this fork can coexist with the original addon.

Food for New Life's delivery destination varies by recipe; the active quest marker determines the nearest discovered wayshrine.

## Credits

Original addon and code: tim99. Fork updates and maintenance: PhoenixWeb.

## Installation

Install the `NewLifeFestivalPlus` folder under `Documents\Elder Scrolls Online\live\AddOns`. The addon requires LibAddonMenu-2.0.

Use `/nlfplus` to open the helper window.

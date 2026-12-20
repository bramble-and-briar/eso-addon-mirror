-- Fury's Character Tracker: every text players see, in English.
-- Translations go in lang/<language>.lua (de, fr, ...) as
--   SafeAddString(ID, "translated text", 1)
-- The manifest loads this file first, then lang/$(language).lua.

-- Key names in Controls
ZO_CreateStringId("SI_BINDING_NAME_FURYCT_WINDOW", "Open/close the board") -- Controls > Keybindings > key name | ~40 chars | open addon windows
ZO_CreateStringId("SI_BINDING_NAME_FURYCT_BRAG", "Open/close the brag card") -- Controls > Keybindings > key name | ~40 chars | open addon windows
ZO_CreateStringId("SI_BINDING_NAME_FURYCT_TIMERS", "Open/close research timers") -- Controls > Keybindings > key name | ~40 chars | open addon windows

ZO_CreateStringId("FURYSCHARACTERTRACKER_LEVEL", "Level %s %s %s  ·  %s") -- hover tip of an unread board row, %s = level, race, class, alliance | long, wraps | character info
ZO_CreateStringId("FURYSCHARACTERTRACKER_ON_THIS_ACCOUNT", "On this account") -- hover tip of an unread board row, shown instead of level line | long, wraps | character roster
ZO_CreateStringId("FURYSCHARACTERTRACKER_MAXED_ON", "Maxed on") -- first cell of the board footer row, counts per column follow | tight, ~12 chars | maxed skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_CHARACTER", "character") -- singular noun in a count (1 character) | short | chat output
ZO_CreateStringId("FURYSCHARACTERTRACKER_AS_SAVED", "%s as saved %s") -- status line under the board: %s = account label, %s = date or next text | one line, ~100 chars | saved data
ZO_CreateStringId("FURYSCHARACTERTRACKER_AT_ITS_LAST_LOGOUT", "at its last logout") -- fragment: fills the second %s of the as-saved status line | one line | saved data
ZO_CreateStringId("FURYSCHARACTERTRACKER_LOG_IN_ON_THAT_ACCOUNT_TO", "log in on that account to update it") -- status line part under the board, joined with  ·  | one line, ~100 chars | offline account data
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOTHING_READ_YET_THIS_CHARACTER_IS", "Nothing read yet. This character is read a few seconds after you log in.") -- status line under the board on a fresh character | one line, wraps | character reading
ZO_CreateStringId("FURYSCHARACTERTRACKER_LAST_READ_BY_AN_OLDER_VERSION", "%d last read by an older version: log in on each once to fill the new columns") -- status line part under the board, %d = count | one line, wraps | addon update, new columns
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOT_READ_YET_THE_DIM_ROWS", "%d not read yet (the dim rows)%s") -- status line part under the board, %d = count, %s = next text or empty | one line | unread characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_LOG_IN_ON_EACH_ONCE", ": log in on each once") -- fragment: appended to the not-read-yet status part | short | unread characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERY_CHARACTER_ON_THIS_ACCOUNT_IS", "every character on this account is here") -- status line part under the board | one line | character roster
ZO_CreateStringId("FURYSCHARACTERTRACKER_FCT_UNREAD_LISTS_THE_OUT_OF", "/fct unread lists the out-of-date ones") -- status line part under the board, slash command stays | one line | unread characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_WRITS_RESET_AT", "  ·  writs reset at ") -- fragment: count .. this .. time .. your time, status line on the Daily tab | one line | daily crafting writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_YOUR_TIME", " your time") -- fragment: follows the writ reset time on the Daily tab status line | short | daily writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOTHING_TO_COMPARE_YET_ONE_LINE", "  ·  nothing to compare yet: one line is saved for each day you play a character, and what it gained shows here from the next day on") -- fragment: appended to the count in the status line of the progress tab | wraps | daily progress history
ZO_CreateStringId("FURYSCHARACTERTRACKER_LEVEL_READ_FROM_THE_GAME", "%s  ·  Level %s %s %s  ·  %s  ·  read from the game %s (%s)") -- subtitle of the character details page | one line, ~110 chars | character info
ZO_CreateStringId("FURYSCHARACTERTRACKER_PROGRESS", "Progress") -- block title on the character details page and tab title | ~20 chars | character progress
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLICK_TO_TURN_IT", "[ %s ]  %s: %s  Click to turn it %s.") -- line in the Alerts section of the guide page: [state] label: about  Click to turn it on/off | wraps | alert switches
ZO_CreateStringId("FURYSCHARACTERTRACKER_ON", "ON") -- state shown in brackets before an alert switch | very tight, ~4 chars | alert switches
ZO_CreateStringId("FURYSCHARACTERTRACKER_OFF", "off") -- word for off, inserted into chat line and switch lines | very short | alert switches
ZO_CreateStringId("FURYSCHARACTERTRACKER_ON_2", "on") -- word for on, inserted into chat line and switch lines | very short | alert switches
ZO_CreateStringId("FURYSCHARACTERTRACKER_N4_ALERTS", "4. Alerts") -- section title on the How the board works page | one line, ~40 chars | chat alerts
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLICK_FOR_ITS_ESOUI_PAGE_THE", "  Click for its ESOUI page (the game asks first).") -- fragment: appended to an addon name and description in the More section | wraps | other Fury addons
ZO_CreateStringId("FURYSCHARACTERTRACKER_HOW_THE_BOARD_WORKS", "How the board works") -- LAM button half width in guide, also page title | ~14 chars, cut off | board help page
ZO_CreateStringId("FURYSCHARACTERTRACKER_START_HERE", "Start here") -- LAM button half width, also page title | ~14 chars, cut off | first setup guide
ZO_CreateStringId("FURYSCHARACTERTRACKER_OPEN_THIS_PAGE_AGAIN_FROM_THE", "open this page again from the last step of Start here, or /fct guide") -- subtitle hint on the How the board works page | one line, wraps | help pages
ZO_CreateStringId("FURYSCHARACTERTRACKER_OPEN_THIS_PAGE_AGAIN_WITH_THE", "open this page again with the Start here button on the board") -- subtitle hint on the start page (offline viewer) | one line, wraps | help pages
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOTHING_TO_SHOW_EVERY_CHARACTER_HERE", "Nothing to show: every character here knows every trait, or none has been read yet (log in on each once).") -- summary line of the Research timers window when empty | wraps | trait research
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCHING_FREE", "%d researching  ·  %s free") -- summary line of the Research timers window, %d = running, %s = free slots | one line | trait research
ZO_CreateStringId("FURYSCHARACTERTRACKER_SLOT", "slot") -- singular noun in a count (1 slot) | short | crafting research slots
ZO_CreateStringId("FURYSCHARACTERTRACKER_AS_SAVED_AT_THAT_ACCOUNT_S", "  ·  as saved at that account's last logout") -- fragment: appended to the research timers summary for another account | one line | saved data
ZO_CreateStringId("FURYSCHARACTERTRACKER_DONE", "Done") -- cell value in Weekly and writ columns | tight, 64 to 190 px | weekly runs and daily writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_SLOT_FREE_START_MORE", "slot free: start more") -- cell in the Ends column of the Research timers window | tight, ~22 chars | trait research slots
ZO_CreateStringId("FURYSCHARACTERTRACKER_FREE", " free") -- fragment: count of slots .. free, cell in the Research timers list | tight | trait research slots
ZO_CreateStringId("FURYSCHARACTERTRACKER_IDLE", "Idle") -- cell in the Time left column of the Research timers list | very tight, ~10 chars | idle research slot
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOTHING_RESEARCHING", "nothing researching") -- cell in the Ends column of the Research timers list | tight, ~22 chars | trait research
ZO_CreateStringId("FURYSCHARACTERTRACKER_YEARS_NONSTOP", "%.1f years, nonstop") -- note under the Hours played tile on the brag card | ~25 chars | playtime
ZO_CreateStringId("FURYSCHARACTERTRACKER_DAYS_NONSTOP", "%s days, nonstop") -- note under the Hours played tile on the brag card | ~25 chars | playtime
ZO_CreateStringId("FURYSCHARACTERTRACKER_HOURS_PLAYED", "Hours played") -- line label in character details | ~40 chars | played time
ZO_CreateStringId("FURYSCHARACTERTRACKER_CHAMPION_POINTS", "Champion Points") -- tile label on the brag card | ~25 chars | champion points
ZO_CreateStringId("FURYSCHARACTERTRACKER_OF", "of ") -- fragment: of .. number .. rest, note under a brag card tile | ~25 chars total | brag card stats
ZO_CreateStringId("FURYSCHARACTERTRACKER_ACCOUNT_WIDE", ", account-wide") -- fragment: follows the CP max in the brag card tile note | short | champion points
ZO_CreateStringId("FURYSCHARACTERTRACKER_LOG_IN_TO_READ", "log in to read") -- note under a brag card tile when data is missing | ~25 chars | brag card stats
ZO_CreateStringId("FURYSCHARACTERTRACKER_MOST_ACHIEVEMENT_POINTS", "Most achievement points") -- tile label on the brag card | ~25 chars | achievements
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_POINTS_EARNED", "Skill points earned") -- label for a progress value (also summary stat label) | ~25 chars | skill points earned
ZO_CreateStringId("FURYSCHARACTERTRACKER_ACROSS", "across ") -- fragment: across .. N characters, note under the skill points tile | ~25 chars total | skill points
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_LINES_MAXED", "Skill lines maxed") -- tile label on the brag card | ~25 chars | skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_TRACKED", " tracked") -- fragment: of .. N .. tracked, note under the skill lines tile | ~25 chars total | skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_TRAITS_RESEARCHED", "Traits researched") -- summary progress bar label + progress tooltip label | ~25 chars | crafting trait research
ZO_CreateStringId("FURYSCHARACTERTRACKER_KNOW_EVERY_TRAIT", "%d know every trait") -- note under the traits researched tile on the brag card, %d = characters | ~25 chars | crafting research
ZO_CreateStringId("FURYSCHARACTERTRACKER_GRANDMASTER_CRAFTERS", "Grandmaster crafters") -- tile label on the brag card | ~25 chars | crafting
ZO_CreateStringId("FURYSCHARACTERTRACKER_N7_CRAFTS_AT_50_EVERY_TRAIT", "7 crafts at 50 + every trait") -- note under the Grandmaster crafters tile | ~25 chars | crafting skill lines and traits
ZO_CreateStringId("FURYSCHARACTERTRACKER_VAMPIRE_WEREWOLF", "Vampire + Werewolf") -- tile label on the brag card | ~25 chars | vampire and werewolf skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_BOTH_LINES_MAXED", "both lines maxed") -- note under the Vampire + Werewolf tile | ~25 chars | skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_SCRIBING_COMPLETE", "Scribing complete") -- tile label on the brag card | ~25 chars | scribing
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERY_GRIMOIRE_AND_SCRIPT", "every grimoire and script") -- note under the Scribing complete tile | ~25 chars | scribing grimoires and scripts
ZO_CreateStringId("FURYSCHARACTERTRACKER_ALL_COMPANIONS", "All companions") -- tile label on the brag card | ~25 chars | companions
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERY_ONE_UNLOCKED", "every one unlocked") -- note under the All companions tile | ~25 chars | companions
ZO_CreateStringId("FURYSCHARACTERTRACKER_RIDING_MAXED", "Riding maxed") -- tile label on the brag card | ~25 chars | riding skills
ZO_CreateStringId("FURYSCHARACTERTRACKER_SPEED_STAMINA_CARRY", "speed, stamina, carry") -- note under the Riding maxed tile | ~25 chars | riding speed, stamina, capacity
ZO_CreateStringId("FURYSCHARACTERTRACKER_MOST_RECIPES_KNOWN", "Most recipes known") -- tile label on the brag card | ~25 chars | provisioning recipes
ZO_CreateStringId("FURYSCHARACTERTRACKER_MOST_FURNISHING_PLANS", "Most furnishing plans") -- tile label on the brag card | ~25 chars | furnishing plans (housing)
ZO_CreateStringId("FURYSCHARACTERTRACKER_MOST_MOTIF_STYLES", "Most motif styles") -- tile label on the brag card | ~25 chars | crafting motifs / styles
ZO_CreateStringId("FURYSCHARACTERTRACKER_SET_ITEMS_COLLECTED", "Set items collected") -- tile label on the brag card | ~25 chars | set item collections
ZO_CreateStringId("FURYSCHARACTERTRACKER_STICKER_BOOK", " (sticker book)") -- fragment: of .. N .. (sticker book), note under the set items tile | short | set collections
ZO_CreateStringId("FURYSCHARACTERTRACKER_OUTFIT_STYLES", "Outfit styles") -- tile label on the brag card | ~25 chars | outfit styles (appearance)
ZO_CreateStringId("FURYSCHARACTERTRACKER_OF_CHARACTERS_READ", "%d of %d characters read%s") -- fragment: brag card subtitle, %d of %d characters read + optional (/fct unread) | one line | character roster
ZO_CreateStringId("FURYSCHARACTERTRACKER_FCT_UNREAD", " (/fct unread)") -- fragment: appended to the characters-read count, slash command stays | short | unread characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_OF_CLASSES", "%s  ·  %d of %d classes  ·  %s") -- subtitle of the brag card: count  ·  classes  ·  megaserver | one line, ~80 chars | character roster
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERY_CLASS_EVERY_ROLE", "Every class. Every role.") -- heading on the brag card, shown when all classes and roles are covered | one line, ~30 chars | classes
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLASSES_ROLES", "Classes & roles") -- section title on the brag card | ~25 chars | classes and roles
ZO_CreateStringId("FURYSCHARACTERTRACKER_CHARACTERS_PRESS_CTRL_C_TO_COPY", "%s characters. Press Ctrl+C to copy, then paste into Discord.") -- note in the Copy for Discord window, %s = text length in characters (letters) | wraps | Discord export
ZO_CreateStringId("FURYSCHARACTERTRACKER_CHARACTERS_MORE_THAN_THE_ONE_DISCORD", "%s characters: more than the %s one Discord message takes without Nitro. Paste it in two parts, or copy a narrower tab.") -- note in the Copy for Discord window, %s = text length, %s = Discord limit | wraps | Discord export
ZO_CreateStringId("FURYSCHARACTERTRACKER_LEVEL_2", "**%s**  ·  Level %s %s %s  ·  %s") -- first line of a character copied for Discord, ** is Discord bold | no limit | character info
ZO_CreateStringId("FURYSCHARACTERTRACKER_ROLE", "Role: ") -- fragment: Role: .. role pick, line of Discord text | no limit | roles
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_POINTS", "%s / %s skill points") -- part of a Discord text line, %s / %s skill points | no limit | skill points
ZO_CreateStringId("FURYSCHARACTERTRACKER_ACHIEVEMENT_POINTS", " achievement points") -- fragment: number .. achievement points, Discord text | no limit | achievements
ZO_CreateStringId("FURYSCHARACTERTRACKER_HOURS", " hours") -- fragment: number .. hours, Discord text | no limit | playtime
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINES_MAXED", "Lines maxed: ") -- fragment: label before the maxed skill line groups, Discord text | no limit | skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCH_RIDING_COMPANIONS", "Research %s / %s  ·  Riding %s / %s  ·  Companions %s") -- line of Discord text | no limit | research, riding, companions
ZO_CreateStringId("FURYSCHARACTERTRACKER_WEARING", "Wearing: ") -- fragment: label before the worn gear sets, Discord text | no limit | gear sets
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOTE", "Note: ") -- fragment: joined as X .. note text, on character page and card | no limit | your note on a character
ZO_CreateStringId("FURYSCHARACTERTRACKER_PRESS_CTRL_C_TO_COPY_THEN", "Press Ctrl+C to copy, then paste into Discord.") -- note in the Copy for Discord window for one character | wraps | Discord export
ZO_CreateStringId("FURYSCHARACTERTRACKER_ROLE_2", "Role") -- column header + label on character page | tight, 88 px (~11 chars) | player role (DPS, tank, healer)
ZO_CreateStringId("FURYSCHARACTERTRACKER_DPS_GEAR", "DPS gear") -- label on character page + roster pick field title | ~20 chars | gear farmed for DPS role
ZO_CreateStringId("FURYSCHARACTERTRACKER_TANK_HEALER_GEAR", "Tank/healer gear") -- label on character page + roster pick field title | ~20 chars | gear farmed for tank or healer role
ZO_CreateStringId("FURYSCHARACTERTRACKER_PLANNED_RACE", "Planned race") -- label on character page + roster pick field title | ~20 chars | planned race change
ZO_CreateStringId("FURYSCHARACTERTRACKER_LAST_READ_BY_AN_OLDER_VERSION_2", "%d last read by an older version, so the new columns show a dash (log in on each once): %s") -- chat line from /fct unread, %d = count, %s = names | no limit | addon update, unread characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_ALL_ON_THIS_ACCOUNT_WERE_READ", "All %s on this account were read in the last %d days. Nothing to do.") -- chat line from /fct unread, %s = N characters, %d = days | no limit | unread characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_NEVER_READ_LOG_IN_ON_EACH", "%d never read (log in on each for a few seconds): %s") -- chat line from /fct unread, %d = count, %s = names | no limit | unread characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOT_READ_IN_DAYS_OLDEST_FIRST", "%d not read in %d days, oldest first: %s") -- chat line from /fct unread, %d = count, %d = days, %s = names | no limit | unread characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_D_H", "%dd %dh") -- time left cell in research timers / board, short units | very tight, ~8 chars | durations
ZO_CreateStringId("FURYSCHARACTERTRACKER_H_M", "%dh %dm") -- time left cell in research timers / board, short units | very tight, ~8 chars | durations
ZO_CreateStringId("FURYSCHARACTERTRACKER_M", "%dm") -- time left cell in research timers / board, short units | very tight, ~8 chars | durations
ZO_CreateStringId("FURYSCHARACTERTRACKER_NEVER", "never") -- last-read date cell on the board and chat lines | tight, ~12 chars | last login
ZO_CreateStringId("FURYSCHARACTERTRACKER_TODAY", "today") -- last-read date cell on the board and chat lines | tight, ~12 chars | last login
ZO_CreateStringId("FURYSCHARACTERTRACKER_YESTERDAY", "yesterday") -- last-read date cell on the board and chat lines | tight, ~12 chars | last login
ZO_CreateStringId("FURYSCHARACTERTRACKER_DAYS_AGO", " days ago") -- fragment: number .. days ago, last-read cell | tight, ~12 chars | last login
ZO_CreateStringId("FURYSCHARACTERTRACKER_WEAPONS", "Weapons") -- board tab title and skill group title | tab, tight, ~12 chars | weapon skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_N2H", "2H") -- column header on the Weapons tab (short skill line name) | very tight, ~8 chars | weapon skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_N1H_S", "1H+S") -- column header on the Weapons tab (short skill line name) | very tight, ~8 chars | weapon skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_DW", "DW") -- column header on the Weapons tab (short skill line name) | very tight, ~8 chars | weapon skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_BOW", "Bow") -- column header on the Weapons tab (short skill line name) | very tight, ~8 chars | weapon skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_DESTRO", "Destro") -- column header on the Weapons tab (short skill line name) | very tight, ~8 chars | weapon skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESTO", "Resto") -- column header on the Weapons tab (short skill line name) | very tight, ~8 chars | weapon skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_ARMOR", "Armor") -- board tab title and skill group title | tab, tight, ~12 chars | armor skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_LIGHT", "Light") -- column header on the Armor tab | very tight, ~8 chars | armor skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_MEDIUM", "Medium") -- column header on the Armor tab | very tight, ~8 chars | armor skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_HEAVY", "Heavy") -- column header on the Armor tab | very tight, ~8 chars | armor skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_GUILDS_AVA", "Guilds & AvA") -- board tab title and skill group title | tab, tight, ~14 chars | guild and AvA skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_GUILDS", "Guilds") -- short group name in overview column / Discord text | very tight, ~8 chars | guild skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_DARK_BRO", "Dark Bro") -- column header on the Guilds & AvA tab (short skill line name) | very tight, ~10 chars | guild skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_FIGHTERS", "Fighters") -- column header on the Guilds & AvA tab (short skill line name) | very tight, ~10 chars | guild skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_MAGES", "Mages") -- column header on the Guilds & AvA tab (short skill line name) | very tight, ~10 chars | guild skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_PSIJIC", "Psijic") -- column header on the Guilds & AvA tab (short skill line name) | very tight, ~10 chars | guild skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_THIEVES", "Thieves") -- column header on the Guilds & AvA tab (short skill line name) | very tight, ~10 chars | guild skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_UNDAUNTED", "Undaunted") -- column header on the Guilds & AvA tab (short skill line name) | very tight, ~10 chars | guild skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_ALLIANCE_WAR", "Alliance War") -- column header on the Guilds & AvA tab (short skill line name) | very tight, ~10 chars | guild skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_WORLD", "World") -- board tab title and skill group title | tab, tight, ~10 chars | world skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_ANTIQUITIES", "Antiquities") -- column header on the World tab (short skill line name) | very tight, ~10 chars | world skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_SOUL_MAGIC", "Soul Magic") -- column header on the World tab (short skill line name) | very tight, ~10 chars | world skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_LEGERDEMAIN", "Legerdemain") -- column header on the World tab (short skill line name) | very tight, ~10 chars | world skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_VAMPIRE", "Vampire") -- column header on the World tab (short skill line name) | very tight, ~10 chars | world skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_WEREWOLF", "Werewolf") -- column header on the World tab (short skill line name) | very tight, ~10 chars | world skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_CRAFTING", "Crafting") -- board tab title and skill group title | tab, tight, ~12 chars | crafting skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_SMITH", "Smith") -- column header on the Crafting and Research tabs (short craft name) | very tight, ~8 chars | crafting skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLOTH", "Cloth") -- column header on the Crafting and Research tabs (short craft name) | very tight, ~8 chars | crafting skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_WOOD", "Wood") -- column header on the Crafting and Research tabs (short craft name) | very tight, ~8 chars | crafting skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_JEWELRY", "Jewelry") -- column header on the Crafting and Research tabs (short craft name) | very tight, ~8 chars | crafting skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_ALCHEMY", "Alchemy") -- column header on the Crafting and Research tabs (short craft name) | very tight, ~8 chars | crafting skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_ENCHANT", "Enchant") -- column header on the Crafting and Research tabs (short craft name) | very tight, ~8 chars | crafting skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_PROVIS", "Provis") -- column header on the Crafting and Research tabs (short craft name) | very tight, ~8 chars | crafting skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_BLACKSMITHING", "Blacksmithing") -- craft name in the offline viewer (game names used in game) | ~20 chars | crafting professions
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLOTHING", "Clothing") -- craft name in the offline viewer (game names used in game) | ~20 chars | crafting professions
ZO_CreateStringId("FURYSCHARACTERTRACKER_ENCHANTING", "Enchanting") -- craft name in the offline viewer (game names used in game) | ~20 chars | crafting professions
ZO_CreateStringId("FURYSCHARACTERTRACKER_PROVISIONING", "Provisioning") -- craft name in the offline viewer (game names used in game) | ~20 chars | crafting professions
ZO_CreateStringId("FURYSCHARACTERTRACKER_WOODWORKING", "Woodworking") -- craft name in the offline viewer (game names used in game) | ~20 chars | crafting professions
ZO_CreateStringId("FURYSCHARACTERTRACKER_JEWELRY_CRAFTING", "Jewelry Crafting") -- craft name in the offline viewer (game names used in game) | ~20 chars | crafting professions
ZO_CreateStringId("FURYSCHARACTERTRACKER_VIOLET_MAXED_BAR_HOW_FAR_ALONG", "|cA08CFFViolet|r maxed  ·  bar = how far along  ·  |c8A86B0-|r none  ·  |c5CC2FFblue|r your pick  ·  |cFFC857amber|r waiting on you  ·  click a name for details  ·  right-click for the menu") -- legend line under the board, color codes stay | one line, ~200 chars, wraps | board colors
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOT_READ_YET_LOG_IN_ON", "Not read yet. Log in on this character once and its row fills in.") -- cell or hover text of an unread row on the board | wraps | unread characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOT_READ_YET_LOG_IN_ON_2", "Not read yet. Log in on this character once, a few seconds is enough, and the addon reads everything about it.\nRight-click to take it off the board.") -- hover tip of an unread row | long, wraps | unread characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLICK_TO_SORT_BY_THIS_COLUMN", "Click to sort by this column. Click again to reverse, a third time for your own order.") -- hover tip of a column title | long, wraps | sorting
ZO_CreateStringId("FURYSCHARACTERTRACKER_SEARCH", "Search") -- search box placeholder (Research timers window, board) | tight, ~220 px | search filter
ZO_CreateStringId("FURYSCHARACTERTRACKER_TYPE_PART_OF_A_NAME_OR", "Type part of a name, or anything a column on this tab says, to show only those characters.") -- hover tip of the search box on the board | long, wraps | search filter
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_ACCOUNT_AND_MEGASERVER_ON_THE", "The account and megaserver on the board. Every account that plays on this PC shows up here after it logs in once with the addon on.\nOther accounts show what they saved at their last logout.") -- hover tip of the account drop-down on the board | long, wraps | accounts, megaserver
ZO_CreateStringId("FURYSCHARACTERTRACKER_SETTINGS_ALSO_SETTINGS_ADDONS_FURY_S", "Settings\n(also Settings > Addons > Fury's Character Tracker, or /fct settings)") -- hover tip of the gear (settings) button on the board | long, wraps | settings
ZO_CreateStringId("FURYSCHARACTERTRACKER_NEW_HERE_A_SHORT_GUIDE_THROUGH", "New here? A short guide through the first setup: getting your characters on the board, the alerts and what happens at login.\n(also /fct start)") -- hover tip of the Start here button on the board | long, wraps | first setup guide
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCH_TIMERS", "Research timers") -- window title (font size 24) and board button label | ~25 chars | crafting research timers
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERY_RESEARCH_SLOT_ON_THIS_ACCOUNT", "Every research slot on this account: what is researching, time left, and slots that are free.\n(also /fct timers)") -- hover tip of the Research timers button under the board | long, wraps | trait research
ZO_CreateStringId("FURYSCHARACTERTRACKER_BRAG_CARD", "Brag card") -- button under the board and window title | button, ~14 chars (font shrinks) | brag card
ZO_CreateStringId("FURYSCHARACTERTRACKER_YOUR_ROSTER_S_BEST_NUMBERS_ON", "Your roster's best numbers on one card, sized for a screenshot to share on Discord.\n(also /fct brag)") -- hover tip of the Brag card button | long, wraps | brag card
ZO_CreateStringId("FURYSCHARACTERTRACKER_COPY_FOR_DISCORD", "Copy for Discord") -- text window title and board button label | window title ~30 chars, button tight | copy board text for Discord
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_TAB_YOU_ARE_LOOKING_AT", "The tab you are looking at as text, ready to paste into Discord.\nIt opens selected: press Ctrl+C, then paste.") -- hover tip of the Copy for Discord button | long, wraps | Discord export
ZO_CreateStringId("FURYSCHARACTERTRACKER_EXPORT_TO_EXCEL", "Export to Excel") -- button under the board and title of the export dialog | button, ~16 chars (font shrinks) | Excel export
ZO_CreateStringId("FURYSCHARACTERTRACKER_SAVES_THE_BOARD_FOR_THE_FREE", "Saves the board for the free Windows tools, which write the Excel file. It reloads the UI, and asks you first.\nNo reload needed: the offline viewer in the Windows tools has its own Save for Excel button.") -- hover tip of the Export to Excel button | long, wraps | Excel export via Windows tools
ZO_CreateStringId("FURYSCHARACTERTRACKER_READ_THIS_CHARACTER", "Read this character") -- button under the board | button, ~20 chars (font shrinks) | character reading
ZO_CreateStringId("FURYSCHARACTERTRACKER_READS_THE_CHARACTER_YOU_ARE_ON", "Reads the character you are on right now. It also happens by itself at login and after progress.") -- hover tip of the Read this character button | long, wraps | character reading
ZO_CreateStringId("FURYSCHARACTERTRACKER_THIS_SAVES_THE_BOARD_AND_RELOADS", "This saves the board and reloads the UI (a few seconds, like /reloadui).\n\n") -- fragment: one of 5 parts joined into the export dialog body, keep the sentence flowing | dialog, wraps | Excel export
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_FILE_ITSELF_IS_WRITTEN_BY", "The file itself is written by the free Windows tools. Get them with /fct tools, then either ") -- fragment: one of 5 parts joined into the export dialog body, keep the sentence flowing | dialog, wraps | Excel export
ZO_CreateStringId("FURYSCHARACTERTRACKER_OPEN_THE_OFFLINE_VIEWER_AND_CLICK", "open the offline viewer and click Save for Excel (no reload needed at all), or double-click ") -- fragment: one of 5 parts joined into the export dialog body, keep the sentence flowing | dialog, wraps | Excel export
ZO_CreateStringId("FURYSCHARACTERTRACKER_TURN_ON_AUTO_EXPORT_CMD_IN", "Turn On Auto Export.cmd in the Windows tools folder once (it is a file there, not a setting in game) ") -- fragment: one of 5 parts joined into the export dialog body, keep the sentence flowing | dialog, wraps | Excel export
ZO_CreateStringId("FURYSCHARACTERTRACKER_AND_ESO_CHARACTERS_CSV_APPEARS_IN", "and ESO Characters.csv appears in Documents\\Elder Scrolls Online after the reload.\n\nReload now?") -- fragment: one of 5 parts joined into the export dialog body, keep the sentence flowing | dialog, wraps | Excel export
ZO_CreateStringId("FURYSCHARACTERTRACKER_SAVED_FOR_EXPORT_IF_YOU_HAVE", "Saved %s for export. If you have run Turn On Auto Export.cmd from the Windows tools folder, ESO Characters.csv is in Documents\\Elder Scrolls Online in a few seconds. If not, open the offline viewer and click Save for Excel.") -- chat line after export, %s = characters saved | no limit | Excel export
ZO_CreateStringId("FURYSCHARACTERTRACKER_FCT_OPEN_THE_BOARD_ALSO_ON", "/fct  open the board (also on a key: Controls > Keybindings > Fury's Character Tracker)") -- chat line of /fct help: command, two spaces, what it does | no limit | slash commands
ZO_CreateStringId("FURYSCHARACTERTRACKER_FCT_START_THE_START_HERE_GUIDE", "/fct start  the Start here guide: the first setup, one step at a time") -- chat line of /fct help: command, two spaces, what it does | no limit | slash commands
ZO_CreateStringId("FURYSCHARACTERTRACKER_FCT_GUIDE_HOW_THE_BOARD_WORKS", "/fct guide  how the board works, in one page") -- chat line of /fct help: command, two spaces, what it does | no limit | slash commands
ZO_CreateStringId("FURYSCHARACTERTRACKER_FCT_OVERVIEW_CLASS_WEAPONS_ARMOR_GUILDS", "/fct overview, class, weapons, armor, guilds, world, crafting, traits, daily, weekly, collections, points, wallet, progress, sets  open a tab") -- chat line of /fct help: command, two spaces, what it does | no limit | slash commands
ZO_CreateStringId("FURYSCHARACTERTRACKER_FCT_BRAG_THE_BRAG_CARD_YOUR", "/fct brag  the brag card: your best numbers on one screen, for a screenshot") -- chat line of /fct help: command, two spaces, what it does | no limit | slash commands
ZO_CreateStringId("FURYSCHARACTERTRACKER_FCT_TIMERS_RESEARCH_TIMERS_WINDOW_WHAT", "/fct timers  research timers window: what each character is researching and time left") -- chat line of /fct help: command, two spaces, what it does | no limit | slash commands
ZO_CreateStringId("FURYSCHARACTERTRACKER_FCT_RESEARCH_RESEARCH_SLOTS_AND_TIMERS", "/fct research  research slots and timers in chat") -- chat line of /fct help: command, two spaces, what it does | no limit | slash commands
ZO_CreateStringId("FURYSCHARACTERTRACKER_FCT_SETTINGS_OPEN_THE_SETTINGS_PAGE", "/fct settings  open the settings page (or the gear on the board)") -- chat line of /fct help: command, two spaces, what it does | no limit | slash commands
ZO_CreateStringId("FURYSCHARACTERTRACKER_FCT_ALERTS_ON_OFF_CHAT_LINE", "/fct alerts on | off  chat line when research or a riding lesson is ready on any character") -- chat line of /fct help: command, two spaces, what it does | no limit | slash commands
ZO_CreateStringId("FURYSCHARACTERTRACKER_FCT_UNREAD_CHARACTERS_NEVER_READ_OR", "/fct unread  characters never read, or not read in 7 days (/fct unread 30 for 30 days)") -- chat line of /fct help: command, two spaces, what it does | no limit | slash commands
ZO_CreateStringId("FURYSCHARACTERTRACKER_FCT_SCAN_READ_THIS_CHARACTER_AGAIN", "/fct scan  read this character again now") -- chat line of /fct help: command, two spaces, what it does | no limit | slash commands
ZO_CreateStringId("FURYSCHARACTERTRACKER_FCT_EXPORT_EXPORT_TO_EXCEL_ASKS", "/fct export  export to Excel (asks first, then reloads the UI; the Windows tools write the file)") -- chat line of /fct help: command, two spaces, what it does | no limit | slash commands
ZO_CreateStringId("FURYSCHARACTERTRACKER_FCT_TOOLS_GET_THE_WINDOWS_TOOLS", "/fct tools  get the Windows tools (offline viewer, Excel export) from GitHub") -- chat line of /fct help: command, two spaces, what it does | no limit | slash commands
ZO_CreateStringId("FURYSCHARACTERTRACKER_N1_GET_YOUR_CHARACTERS_ON_THE", "1. Get your characters on the board") -- step title in the Start here guide | one line, ~40 chars | first setup
ZO_CreateStringId("FURYSCHARACTERTRACKER_LOG_IN_ON_EACH_CHARACTER_ONCE", "Log in on each character once. A few seconds is enough: the addon reads it right after login.") -- guide text line in the Start here guide (189 is the offline viewer text) | wraps | first setup
ZO_CreateStringId("FURYSCHARACTERTRACKER_CHARACTERS_NOT_READ_YET_ARE_THE", "Characters not read yet are the dim rows at the bottom of the board. /fct unread lists them in chat.") -- guide text line in the Start here guide (189 is the offline viewer text) | wraps | first setup
ZO_CreateStringId("FURYSCHARACTERTRACKER_CHARACTERS_NOT_READ_YET_ARE_THE_2", "Characters not read yet are the dim rows at the bottom of the board.") -- guide text line in the Start here guide (189 is the offline viewer text) | wraps | first setup
ZO_CreateStringId("FURYSCHARACTERTRACKER_AFTER_THAT_A_CHARACTER_UPDATES_BY", "After that a character updates by itself whenever you play it. Nothing to click.") -- guide text line in the Start here guide (189 is the offline viewer text) | wraps | first setup
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_GAME_SAVES_WHEN_YOU_LOG", "The game saves when you log out or reload the UI. Open the offline viewer again after that to see what is new.") -- guide text line in the Start here guide (189 is the offline viewer text) | wraps | first setup
ZO_CreateStringId("FURYSCHARACTERTRACKER_N2_READ_THE_BOARD", "2. Read the board") -- step title in the Start here guide | one line, ~40 chars | reading the board
ZO_CreateStringId("FURYSCHARACTERTRACKER_VIOLET_TILE_MAXED_A_BAR_BEHIND", "Violet tile = maxed.   A bar behind a number = how far along.   Dim dash = not started.   Blue = your own pick.   Amber = waiting on you.") -- guide text line in the Start here guide (194 is the offline viewer text) | wraps | reading the board
ZO_CreateStringId("FURYSCHARACTERTRACKER_HOVER_ANY_CELL_OR_ANY_COLUMN", "Hover any cell, or any column title, for what it means. Click a column title to sort by it.") -- guide text line in the Start here guide (194 is the offline viewer text) | wraps | reading the board
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLICK_A_CHARACTER_FOR_EVERYTHING_SAVED", "Click a character for everything saved about it. Right-click a row for its menu: details, move up or down, note, copy, remove.") -- guide text line in the Start here guide (194 is the offline viewer text) | wraps | reading the board
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLICK_A_CHARACTER_FOR_EVERYTHING_SAVED_2", "Click a character for everything saved about it. Right-click a row to copy it for Discord. Picks, notes and your row order are changed in game.") -- guide text line in the Start here guide (194 is the offline viewer text) | wraps | reading the board
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_BOTTOM_ROW_COUNTS_HOW_MANY", "The bottom row counts how many characters have each column maxed.") -- guide text line in the Start here guide (194 is the offline viewer text) | wraps | reading the board
ZO_CreateStringId("FURYSCHARACTERTRACKER_N3_THE_TABS", "3. The tabs") -- step title in the Start here guide | one line, ~40 chars | board tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_OVERVIEW_HOW_MANY_SKILL_LINES_OF", "Overview: how many skill lines of each kind are maxed, with skill points, research and riding.") -- guide text line in the Start here guide | wraps | board tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLASS_LEVEL_RACE_ALLIANCE_THE_THREE", "Class: level, race, alliance, the three class skill lines each character uses, and other class lines it has trained.") -- guide text line in the Start here guide | wraps | board tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_WEAPONS_ARMOR_GUILDS_AVA_WORLD_CRAFTING", "Weapons, Armor, Guilds & AvA, World, Crafting: the rank of every skill line.") -- guide text line in the Start here guide | wraps | board tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCH_TRAITS_KNOWN_IN_EACH_CRAFT", "Research: traits known in each craft, research slots in use, time until the next one finishes.") -- Start here guide page, section 3 tab list line | long, wraps | crafting research
ZO_CreateStringId("FURYSCHARACTERTRACKER_DAILY_WHAT_EACH_CHARACTER_CAN_STILL", "Daily: what each character can still do today. Crafting writs, the riding lesson, free research slots, and the first random dungeon, battleground and Tribute match of the day (reward and large XP bonus).") -- Start here guide page, section 3 tab list line | long, wraps | daily activities and writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_WEEKLY_THE_WEEKLY_LEADERBOARDS_THE_WEEKLY", "Weekly: the weekly leaderboards (the weekly trial and weekly arena, named in the column titles, Infinite Archive, battlegrounds). Each row shows who ran what; the bottom row is the account's best score and place. Amber = outside the top 500, where the rewards go.") -- Start here guide page, section 3 tab list line | long, wraps | weekly leaderboards
ZO_CreateStringId("FURYSCHARACTERTRACKER_COLLECTIONS_RECIPES_FURNISHING_PLANS_MOTIFS_SCRI", "Collections: recipes, furnishing plans, motifs, scribing, companions and hours played.") -- Start here guide page, section 3 tab list line | long, wraps | collections
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_POINTS_WHERE_THE_POINTS_STILL", "Skill points: where the points still to earn are: skyshards, public dungeon group events, Alliance War rank.") -- Start here guide page, section 3 tab list line | long, wraps | skill points
ZO_CreateStringId("FURYSCHARACTERTRACKER_WALLET_CP_GOLD_AND_OTHER_CURRENCIES", "Wallet & CP: gold and other currencies, bag space, Champion Points. The bank is on the line above.") -- Start here guide page, section 3 tab list line | long, wraps | currencies and Champion Points
ZO_CreateStringId("FURYSCHARACTERTRACKER_PROGRESS_WHAT_EACH_CHARACTER_GAINED_IN", "Progress: what each character gained in the last 7 and 30 days.") -- guide text line and board help line | no limit | Progress tab
ZO_CreateStringId("FURYSCHARACTERTRACKER_ROLES_GEAR_YOUR_OWN_ROLE_GEAR", "Roles & gear: your own role, gear and race picks, a note, and the sets each character is wearing.") -- Start here guide page, section 3 tab list line | long, wraps | roles and gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_N4_ALERTS_EVERYTHING_STARTS_TURNED_OFF", "4. Alerts: everything starts turned off. Click a line to switch it.") -- Start here guide page, section title | one line, ~60 chars | alert switches
ZO_CreateStringId("FURYSCHARACTERTRACKER_N5_MORE", "5. More") -- Start here guide page, section title | short, one line | more features
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCH_TIMERS_BRAG_CARD_COPY_FOR", "Research timers, Brag card, Copy for Discord: buttons under the board. The gear at the top is Settings.") -- Start here guide page line (in game) | long, wraps | board buttons
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCH_TIMERS_BRAG_CARD_COPY_FOR_2", "Research timers, Brag card, Copy for Discord and Save for Excel: buttons under the board.") -- same line in the offline Windows viewer | long, wraps | board buttons
ZO_CreateStringId("FURYSCHARACTERTRACKER_KEYS_FOR_THE_BOARD_AND_ITS", "Keys for the board and its windows: Controls > Keybindings > Fury's Character Tracker.") -- Start here guide page line | long, wraps | keybinds
ZO_CreateStringId("FURYSCHARACTERTRACKER_OTHER_ACCOUNTS_ON_THIS_PC_THE", "Other accounts on this PC: the button at the top right of the board switches between them.") -- Start here guide page line | long, wraps | account switching
ZO_CreateStringId("FURYSCHARACTERTRACKER_OFFLINE_VIEWER_AND_EXCEL_EXPORT_THE", "Offline viewer and Excel export: the free Windows tools. Click here to get them (the game asks first).") -- Start here guide page line, clickable link | long, wraps | offline viewer download
ZO_CreateStringId("FURYSCHARACTERTRACKER_ALERTS_ARE_SWITCHED_IN_GAME_THE", "Alerts are switched in game: the Start here page there, or Settings > Addons > Fury's Character Tracker.") -- offline Windows viewer, alerts section text | long, wraps | alert switches
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCH_FINISHED", "Research finished") -- switch label on Start here page and settings | ~40 chars | research alert
ZO_CreateStringId("FURYSCHARACTERTRACKER_A_CHAT_LINE_WHEN_RESEARCH_FINISHES", "a chat line when research finishes on any character.") -- switch description, joined after the label | long, wraps | research alert
ZO_CreateStringId("FURYSCHARACTERTRACKER_RIDING_LESSON_READY", "Riding lesson ready") -- switch label on Start here page and settings | ~40 chars | riding lesson alert
ZO_CreateStringId("FURYSCHARACTERTRACKER_A_CHAT_LINE_WHEN_A_CHARACTER", "a chat line when a character can take its next lesson.") -- switch description, joined after the label | long, wraps | riding lesson alert
ZO_CreateStringId("FURYSCHARACTERTRACKER_SUMMARY_AT_LOGIN", "Summary at login") -- switch label on Start here page and settings | ~40 chars | login summary
ZO_CreateStringId("FURYSCHARACTERTRACKER_ONE_CHAT_LINE_NAMING_WHAT_FINISHED", "one chat line naming what finished while you were away.") -- switch description, joined after the label | long, wraps | login summary
ZO_CreateStringId("FURYSCHARACTERTRACKER_OPEN_THE_BOARD_AT_LOGIN", "Open the board at login") -- switch label on Start here page and settings | ~40 chars | board window
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_BOARD_IS_ON_SCREEN_EVERY", "the board is on screen every time you log in.") -- switch description, joined after the label | long, wraps | board window
ZO_CreateStringId("FURYSCHARACTERTRACKER_OVERVIEW", "Overview") -- tab name on the board | tight, ~30% longer max | overview
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERYTHING_AT_A_GLANCE_HOW_MANY", "Everything at a glance: how many lines of each group are maxed.") -- tab tooltip on the board (hover a tab) | long, wraps | overview of skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLASS", "Class") -- column header on the board | very tight, width 120 px | character class
ZO_CreateStringId("FURYSCHARACTERTRACKER_WHO_EACH_CHARACTER_IS_LEVEL_RACE", "Who each character is: level, race and alliance, the three class skill lines it is using, whether that is a pure class build or subclassing, and the other class lines it has trained.") -- tab tooltip on the board (hover a tab) | long, wraps | class skill lines and subclassing
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_RANK_OF_EVERY_WEAPON_SKILL", "The rank of every weapon skill line. Top rank is 50.") -- tab tooltip on the board (hover a tab) | long, wraps | weapon skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_RANK_OF_THE_THREE_ARMOR", "The rank of the three armor skill lines. Top rank is 50.") -- tab tooltip on the board (hover a tab) | long, wraps | armor skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_GUILD_AND_ALLIANCE_WAR_SKILL_LINES", "Guild and Alliance War skill lines. Each has its own top rank: hover a column title.") -- tab tooltip on the board (hover a tab) | long, wraps | guild and Alliance War skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_WORLD_SKILL_LINES_SUCH_AS_LEGERDEMAIN", "World skill lines such as Legerdemain, Soul Magic and Vampire, and Scribing.") -- tab tooltip on the board (hover a tab) | long, wraps | world skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_RANK_OF_THE_SEVEN_CRAFTING", "The rank of the seven crafting skill lines, and traits researched.") -- tab tooltip on the board (hover a tab) | long, wraps | crafting skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCH", "Research") -- column header + section title on character page | tight, 84 px (~11 chars) | crafting trait research
ZO_CreateStringId("FURYSCHARACTERTRACKER_TRAITS_KNOWN_AND_MISSING_PER_CRAFT", "Traits known and missing per craft, research slots and timers. Hover a craft for details.\nResearch timers (button below, or /fct timers) lists every research with its time left.") -- tab tooltip on the board (hover a tab) | long, wraps | crafting research
ZO_CreateStringId("FURYSCHARACTERTRACKER_DAILY", "Daily") -- section title on character page (also activities) | one line, ~30 chars | daily tasks
ZO_CreateStringId("FURYSCHARACTERTRACKER_WHAT_EACH_CHARACTER_CAN_STILL_DO", "What each character can still do today: crafting writs since today's reset, the riding lesson, free research slots, and the first random dungeon, battleground and Tales of Tribute match of the day (reward and large XP bonus).") -- tab tooltip on the board (hover a tab) | long, wraps | daily activities and writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_WEEKLY", "Weekly") -- tab name on the board | tight, ~30% longer max | weekly leaderboards
ZO_CreateStringId("FURYSCHARACTERTRACKER_THIS_ACCOUNT", "This account") -- label of the totals row at the bottom of the Weekly tab | ~ name column, 184 px | weekly leaderboards
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_WEEKLY_LEADERBOARDS_WHICH_CHARACTERS_RAN", "The weekly leaderboards: which characters ran the weekly trial, the weekly arena and Infinite Archive, and on the bottom row this account's best score and place on each, with battlegrounds. Plus the Cyrodiil reward tier per character.\nAmber = a score outside the top 500, where the rewards go: it needs a better run.") -- tab tooltip on the board (hover a tab) | long, wraps | weekly leaderboards
ZO_CreateStringId("FURYSCHARACTERTRACKER_COLLECTIONS", "Collections") -- tab name on the board | tight, ~30% longer max | collections
ZO_CreateStringId("FURYSCHARACTERTRACKER_RECIPES_FURNISHING_PLANS_MOTIFS_SCRIBING_RIDING", "Recipes, furnishing plans, motifs, scribing, riding, companions and time played.") -- tab tooltip on the board (hover a tab) | long, wraps | collections
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_POINTS_2", "Skill points") -- summary progress bar label | ~25 chars | skill points
ZO_CreateStringId("FURYSCHARACTERTRACKER_WHERE_THE_SKILL_POINTS_STILL_TO", "Where the skill points still to earn are: skyshards, public dungeon group events and Alliance War rank.") -- tab tooltip on the board (hover a tab) | long, wraps | skill points
ZO_CreateStringId("FURYSCHARACTERTRACKER_WALLET_CP", "Wallet & CP") -- section title on character page | one line, ~30 chars | currencies and champion points
ZO_CreateStringId("FURYSCHARACTERTRACKER_TOTAL", "Total") -- label of the totals row (Wallet, Progress tabs) | ~ name column, 184 px | currencies
ZO_CreateStringId("FURYSCHARACTERTRACKER_GOLD_TEL_VAR_ALLIANCE_POINTS_WRIT", "Gold, Tel Var, Alliance Points, writ vouchers and bag space per character, and Champion Points spent per tree.\nThe line above the columns shows the bank and what the whole account shares.") -- tab tooltip on the board (hover a tab) | long, wraps | currencies and Champion Points
ZO_CreateStringId("FURYSCHARACTERTRACKER_WHAT_EACH_CHARACTER_GAINED_IN_THE", "What each character gained in the last 7 and 30 days: gold, hours played, skill points, achievement points and traits.") -- tab tooltip on the board (hover a tab) | long, wraps | progress over 7 and 30 days
ZO_CreateStringId("FURYSCHARACTERTRACKER_ROLES_GEAR", "Roles & gear") -- tab name on the board | tight, ~30% longer max | roles and gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_YOUR_OWN_PICKS_AND_NOTE_PER", "Your own picks and note per character, and the sets each one is wearing. Click a blue cell to change it.") -- tab tooltip on the board (hover a tab) | long, wraps | roles and gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCH_DONE", "Research done: %s%s, %s %s (%s)") -- chat alert: character+suffix, item, trait, craft | no limit | crafting research
ZO_CreateStringId("FURYSCHARACTERTRACKER_RIDING_LESSON_READY_2", "Riding lesson ready: %s%s") -- chat alert: character+suffix | no limit | riding lesson
ZO_CreateStringId("FURYSCHARACTERTRACKER_ALERTS_A_CHAT_LINE_WHEN_RESEARCH", "Alerts %s: a chat line when research or a riding lesson is ready on any character.") -- chat line after /fct alerts, %s = on/off | no limit | alert switches
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCH_FINISHED_ON_FCT_RESEARCH_FOR", "Research finished on %s. /fct research for details.") -- chat line at login, %s = list of characters | no limit | crafting research
ZO_CreateStringId("FURYSCHARACTERTRACKER_RIDING_LESSON_READY_ON", "Riding lesson ready on %s.") -- chat line at login, %s = list of characters | no limit | riding lesson
ZO_CreateStringId("FURYSCHARACTERTRACKER_EXPORT_AND_RELOAD", "Export and reload") -- confirm pop-up button (LibFury) | ~20 chars, font shrinks | data export
ZO_CreateStringId("FURYSCHARACTERTRACKER_UPDATED", "Updated %s.") -- chat line, %s = character name | no limit | character scan
ZO_CreateStringId("FURYSCHARACTERTRACKER_IS_TURNED_OFF_IN_CHARACTER_TRACKER", "%s is turned off in Character Tracker settings > Characters to track.") -- chat line, %s = character name | no limit | character tracking settings
ZO_CreateStringId("FURYSCHARACTERTRACKER_V_COMMANDS", "%s v%s commands:") -- chat line: addon name, version, then command list | no limit | slash commands
ZO_CreateStringId("FURYSCHARACTERTRACKER_WRITS_OPEN_TODAY", "Writs open today") -- Command Center tile name | ~25 chars, one line | crafting writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_ALL_WRITS_DONE_TODAY", "All writs done today") -- Command Center tile status line | one line, ~40 chars | crafting writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_OPEN_ON", "%d %s open on %d %s") -- Command Center tile status: writs count, then characters count | one line, ~40 chars | crafting writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_WRIT", "writ") -- singular noun in a count (1 writ) | short | crafting writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_WRITS", "writs") -- plural noun in a count (3 writs) | short | crafting writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_CHARACTERS", "characters") -- plural noun in a count (3 characters) | short | chat output
ZO_CreateStringId("FURYSCHARACTERTRACKER_DAILY_CRAFTING_WRITS_NOT_DONE_YET", "Daily crafting writs not done yet today, for the crafts each character did in the last two weeks. None right now.") -- Command Center tile tooltip | long, wraps | crafting writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_WRITS_NOT_DONE_YET_TODAY", "Writs not done yet today:") -- Command Center tile tooltip, list heading | wraps | crafting writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLICK_TO_OPEN_THE_DAILY_TAB", "Click to open the Daily tab.") -- Command Center tile tooltip line | wraps | crafting writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_DAILY_ENDEAVORS_LEFT", "Daily endeavors left") -- Command Center tile name | ~25 chars, one line | daily endeavors
ZO_CreateStringId("FURYSCHARACTERTRACKER_DAILY_ENDEAVORS_NOT_READ_YET_TODAY", "Daily endeavors not read yet today") -- Command Center tile status line | one line, ~40 chars | daily endeavors
ZO_CreateStringId("FURYSCHARACTERTRACKER_ALL_DAILY_ENDEAVORS_DONE", "All %d daily endeavors done") -- Command Center tile status line | one line, ~40 chars | daily endeavors
ZO_CreateStringId("FURYSCHARACTERTRACKER_OF_DAILY_ENDEAVORS_LEFT", "%d of %d daily endeavors left") -- Command Center tile status line | one line, ~40 chars | daily endeavors
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_ACCOUNT_S_DAILY_ENDEAVORS_CHALLENGES", "The account's daily endeavors (Challenges) not finished yet today. Click to open the Daily tab.") -- Command Center tile tooltip | long, wraps | daily endeavors
ZO_CreateStringId("FURYSCHARACTERTRACKER_RANDOM_DUNGEON", "random dungeon") -- activity name inserted into tooltip sentences | short | group finder daily reward
ZO_CreateStringId("FURYSCHARACTERTRACKER_BATTLEGROUND", "battleground") -- activity name inserted into tooltip sentences | short | group finder daily reward
ZO_CreateStringId("FURYSCHARACTERTRACKER_TALES_OF_TRIBUTE", "Tales of Tribute") -- activity name in tooltip lines | short | Tales of Tribute
ZO_CreateStringId("FURYSCHARACTERTRACKER_WEEKLY_TRIAL", "Weekly trial") -- column title on the board Weekly tab | ~190 px, short | weekly trial leaderboard
ZO_CreateStringId("FURYSCHARACTERTRACKER_WEEKLY_ARENA", "Weekly arena") -- column title on the board Weekly tab | ~190 px, short | weekly arena leaderboard
ZO_CreateStringId("FURYSCHARACTERTRACKER_SLOTS", "slots") -- plural noun in a count (3 slots) | short | crafting research slots
ZO_CreateStringId("FURYSCHARACTERTRACKER_CHARACTERS_WITH_FREE_RESEARCH_SLOTS", "Characters with free research slots") -- Command Center tooltip group heading | wraps | crafting research
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCH_2", "research") -- unit word for the research group count in Command Center | short | crafting research
ZO_CreateStringId("FURYSCHARACTERTRACKER_RIDING_LESSONS_READY", "Riding lessons ready") -- Command Center tooltip group heading | wraps | riding lessons
ZO_CreateStringId("FURYSCHARACTERTRACKER_RIDING", "riding") -- unit word for the riding group count in Command Center | short | riding lessons
ZO_CreateStringId("FURYSCHARACTERTRACKER_DAILY_REWARDS_WAITING_HERE", "Daily rewards waiting here") -- Command Center tooltip group heading | wraps | daily group finder rewards
ZO_CreateStringId("FURYSCHARACTERTRACKER_DAILY_REWARDS", "daily rewards") -- unit word for the reward group count in Command Center | short | daily group finder rewards
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_POINTS_TO_SPEND", "Skill points to spend") -- Command Center tooltip group heading | wraps | skill points
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_POINTS_3", "skill points") -- count word, plural: shown as N skill points | short | skill points
ZO_CreateStringId("FURYSCHARACTERTRACKER_WEEKLY_LEFT", "%d weekly %s left") -- Command Center tooltip line: count, endeavor word | wraps | weekly endeavors
ZO_CreateStringId("FURYSCHARACTERTRACKER_ENDEAVOR", "endeavor") -- singular noun in a count (1 endeavor) | short | endeavors
ZO_CreateStringId("FURYSCHARACTERTRACKER_ENDEAVORS", "endeavors") -- plural noun in a count (3 endeavors) | short | endeavors
ZO_CreateStringId("FURYSCHARACTERTRACKER_NO_SCORE_YET", "%s: %s, no score yet") -- Command Center tooltip line: activity, character name | wraps | weekly leaderboards
ZO_CreateStringId("FURYSCHARACTERTRACKER_NO_SCORE_YET_2", ": no score yet") -- fragment: joined after an activity name | wraps | weekly leaderboards
ZO_CreateStringId("FURYSCHARACTERTRACKER_WEEKLIES_LEFT", "Weeklies left") -- Command Center tooltip group heading | wraps | weekly activities
ZO_CreateStringId("FURYSCHARACTERTRACKER_WEEKLIES", "weeklies") -- unit word for the weekly group count in Command Center | short | weekly activities
ZO_CreateStringId("FURYSCHARACTERTRACKER_READY_FOR_YOU", "Ready for you") -- Command Center tile name | ~25 chars, one line | things ready on the account
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOTHING_READY_FOR_YOU", "Nothing ready for you") -- Command Center tile status line | one line, ~40 chars | things ready
ZO_CreateStringId("FURYSCHARACTERTRACKER_READY", "Ready: ") -- Command Center tile status prefix, joined with a list | one line | things ready
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCH_SLOTS_RIDING_LESSONS_DAILY_REWARDS", "Research slots, riding lessons, daily rewards, skill points and weeklies. Nothing waiting on this account right now.") -- Command Center tile tooltip | long, wraps | things ready
ZO_CreateStringId("FURYSCHARACTERTRACKER_AND_MORE", "   ...and %d more") -- Command Center tooltip line under a group | wraps | list overflow
ZO_CreateStringId("FURYSCHARACTERTRACKER_ON_THIS_ACCOUNT_CHARACTERS_COUNT_FROM", "On this account. Characters count from their last login. Click to open the Research tab, Shift+click for the others.") -- Command Center tile tooltip footer | long, wraps | things ready
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCH_TAB", "Research tab") -- Command Center tile right-click menu entry | ~30 chars | board tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_DAILY_TAB", "Daily tab") -- Command Center tile right-click menu entry | ~30 chars | board tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_WEEKLY_TAB", "Weekly tab") -- Command Center tile right-click menu entry | ~30 chars | board tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_COLLECTIONS_TAB_RIDING", "Collections tab (riding)") -- Command Center tile right-click menu entry | ~30 chars | board tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_POINTS_TAB", "Skill points tab") -- Command Center tile right-click menu entry | ~30 chars | board tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_AND_MORE_THIS_WEEK", " (and %d more this week)") -- fragment: joined after a research item name | wraps | crafting research
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCH_DONE_2", "Research done: ") -- Command Center timer list prefix, joined with character name | one line | crafting research
ZO_CreateStringId("FURYSCHARACTERTRACKER_RIDING_LESSON_READY_3", "Riding lesson ready: ") -- Command Center timer list prefix, joined with character name | one line | riding lesson
ZO_CreateStringId("FURYSCHARACTERTRACKER_DUNGEON", "Dungeon") -- column header on the Daily tab | very tight | group finder daily reward
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_FIRST_RANDOM_DUNGEON_OF_THE", "The first random dungeon of the day, normal or veteran, pays a large XP bonus on top of the reward.") -- column tooltip text | wraps | random dungeon XP bonus
ZO_CreateStringId("FURYSCHARACTERTRACKER_BATTLEGROUND_2", "Battleground") -- column header on the Daily tab | very tight | group finder daily reward
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_FIRST_BATTLEGROUND_OF_THE_DAY", "The first battleground of the day pays a large XP bonus on top of the reward.") -- column tooltip text | wraps | battleground XP bonus
ZO_CreateStringId("FURYSCHARACTERTRACKER_TRIBUTE", "Tribute") -- column header on the Daily tab | very tight | Tales of Tribute daily reward
ZO_CreateStringId("FURYSCHARACTERTRACKER_TALES_OF_TRIBUTE_MATCH", "Tales of Tribute match") -- activity name inserted into tooltip sentences | short | Tales of Tribute daily reward
ZO_CreateStringId("FURYSCHARACTERTRACKER_CHALLENGES_HAVE_RESET_SINCE_THE_LAST", " challenges have reset since the last read") -- fragment: joined after daily or weekly | wraps | endeavors
ZO_CreateStringId("FURYSCHARACTERTRACKER_CHALLENGES_OF_DONE", "%s challenges %d of %d done") -- line in character details: kind, done, total | wraps | endeavors
ZO_CreateStringId("FURYSCHARACTERTRACKER_TODAY_S_REWARD_FOR_A_FROM", "Today's reward for a %s from the group finder.%s\nDone = earned, with the time until it can be earned again. Ready = waiting to be earned.") -- column header tooltip: activity name, bonus line | long, wraps | group finder daily reward
ZO_CreateStringId("FURYSCHARACTERTRACKER_READY_2", "Ready") -- cell value + character page value | very tight, ~9 chars | riding lesson ready
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOT_READ_YET_LOG_IN_ON_3", "Not read yet: log in on this character once.") -- cell tooltip and details line | wraps | character gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_DAILY_REWARD_IS_WAITING", "The daily %s reward is waiting%s.") -- cell tooltip: activity name, bonus fragment | wraps | group finder daily reward
ZO_CreateStringId("FURYSCHARACTERTRACKER_WITH_ITS_LARGE_XP_BONUS", ", with its large XP bonus") -- fragment: inserted into the reward waiting sentence | wraps | XP bonus
ZO_CreateStringId("FURYSCHARACTERTRACKER_DAILY_REWARD_EARNED_THE_NEXT_ONE", "Daily %s reward earned. The next one is ready in %s.") -- cell tooltip: activity name, time left | wraps | group finder daily reward
ZO_CreateStringId("FURYSCHARACTERTRACKER_TRIALS", "Trials") -- column header on the Daily tab | very tight, width 96 px | trial quests
ZO_CreateStringId("FURYSCHARACTERTRACKER_TRIALS_TRIAL_QUESTS_THIS_CHARACTER_HANDED", "Trials: trial quests this character handed in during the last 7 days.\nCounted from the day you started using this version.") -- column header tooltip on the board | long, wraps | trial quests
ZO_CreateStringId("FURYSCHARACTERTRACKER_NO_TRIAL_QUEST_HANDED_IN_DURING", "No trial quest handed in during the last 7 days.") -- cell tooltip | wraps | trial quests
ZO_CreateStringId("FURYSCHARACTERTRACKER_TRIAL_QUESTS_HANDED_IN_LAST_7", "Trial quests handed in, last 7 days") -- cell tooltip heading | wraps | trial quests
ZO_CreateStringId("FURYSCHARACTERTRACKER_DAILY_2", "Daily ") -- fragment: Daily .. activity name .. reward, in character details | wraps | group finder daily reward
ZO_CreateStringId("FURYSCHARACTERTRACKER_REWARD_AND_XP_BONUS", " reward and XP bonus") -- fragment: Daily .. activity name .. this | wraps | group finder daily reward
ZO_CreateStringId("FURYSCHARACTERTRACKER_REWARD", " reward") -- fragment: Daily .. activity name .. this | wraps | group finder daily reward
ZO_CreateStringId("FURYSCHARACTERTRACKER_TRIAL_QUESTS_LAST_7_DAYS", "Trial quests, last 7 days") -- line label in character details | ~40 chars | trial quests
ZO_CreateStringId("FURYSCHARACTERTRACKER_CHARACTER_2", "Character") -- column header on the board (name column) | very tight, width 184 px | characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_YOUR_CHARACTERS_CLICK_ONE_FOR_EVERYTHING", "Your characters. Click one for everything saved about it. Right-click for the menu.") -- column header tooltip on the board | long, wraps | characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_LEVEL_READ_FROM_THE_GAME_2", "%s\nLevel %s %s %s\nRead from the game %s (%s)") -- cell tooltip: name, level, race, class, date read | wraps | character info
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOTE_2", "\n\nNote: ") -- fragment: appended to the name cell tooltip, then the note | wraps | character note
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLICK_FOR_DETAILS_RIGHT_CLICK_FOR", "\n\nClick for details. Right-click for the menu.") -- fragment: appended to the name cell tooltip | wraps | character info
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_CHARACTER_S_CLASS", "The character's class.") -- column header tooltip on the board | long, wraps | character class
ZO_CreateStringId("FURYSCHARACTERTRACKER_RACE", "Race") -- column header on the board | very tight, width 96 px | character race
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_CHARACTER_S_RACE", "The character's race.") -- column header tooltip on the board | long, wraps | character race
ZO_CreateStringId("FURYSCHARACTERTRACKER_ALLIANCE", "Alliance") -- column header on the board | very tight, width 120 px | character alliance
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_CHARACTER_S_ALLIANCE", "The character's alliance.") -- column header tooltip on the board | long, wraps | character alliance
ZO_CreateStringId("FURYSCHARACTERTRACKER_LEVEL_3", "Level") -- column header on the board | very tight, width 60 px | character level
ZO_CreateStringId("FURYSCHARACTERTRACKER_CHARACTER_LEVEL_50_IS_THE_TOP", "Character level. 50 is the top; after that it is Champion Points, which the whole account shares.") -- column header tooltip on the board | long, wraps | character level
ZO_CreateStringId("FURYSCHARACTERTRACKER_ACH_POINTS", "Ach. points") -- column header on the board | very tight, width 84 px | achievement points
ZO_CreateStringId("FURYSCHARACTERTRACKER_ACHIEVEMENT_POINTS_EARNED_ON_THIS_CHARACTER", "Achievement points earned on this character.") -- column header tooltip on the board | long, wraps | achievement points
ZO_CreateStringId("FURYSCHARACTERTRACKER_ACHIEVEMENT_POINTS_2", "Achievement points: ") -- cell tooltip prefix, joined with a number | wraps | achievement points
ZO_CreateStringId("FURYSCHARACTERTRACKER_HOURS_2", "Hours") -- column header on the board | very tight, width 76 px | played time
ZO_CreateStringId("FURYSCHARACTERTRACKER_HOURS_PLAYED_PLAYED", "Hours played (/played)") -- cell tooltip | wraps | played time
ZO_CreateStringId("FURYSCHARACTERTRACKER_HOURS_PLAYED_ON_THIS_CHARACTER", "Hours played on this character.") -- column header tooltip on the board | long, wraps | played time
ZO_CreateStringId("FURYSCHARACTERTRACKER_UPDATED_2", "Updated") -- column header on the board | very tight, width 96 px | last scan date
ZO_CreateStringId("FURYSCHARACTERTRACKER_UPDATED_THE_LAST_DAY_THIS_CHARACTER", "Updated: the last day this character was read from the game.") -- column header tooltip on the board | long, wraps | last scan date
ZO_CreateStringId("FURYSCHARACTERTRACKER_READ_FROM_THE_GAME", "Read from the game ") -- fragment: joined as this .. time ago .. next fragment | wraps | last scan date
ZO_CreateStringId("FURYSCHARACTERTRACKER_FCT_UNREAD_LISTS_THE_CHARACTERS_THAT", ".\n/fct unread lists the characters that are out of date.") -- fragment: follows the time ago in the Updated cell tooltip | wraps | last scan date
ZO_CreateStringId("FURYSCHARACTERTRACKER_ACHIEVEMENT_POINTS_3", "Achievement points") -- line label in character details | ~40 chars | achievement points
ZO_CreateStringId("FURYSCHARACTERTRACKER_PURE", "Pure ") -- fragment: Pure .. class name .. all three lines text | wraps | class build
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLASS_2", "class") -- fallback for the class name in the Pure line | short | class build
ZO_CreateStringId("FURYSCHARACTERTRACKER_ALL_THREE_LINES_ARE_ITS_OWN", ": all three lines are its own, so it has class mastery.") -- fragment: follows Pure .. class name | wraps | class build
ZO_CreateStringId("FURYSCHARACTERTRACKER_SUBCLASSING_FROM_ANOTHER_CLASS_SO_NO", "Subclassing: %s from another class, so no class mastery.") -- line in character details, %s = 2 lines etc | wraps | class build subclassing
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE", "line") -- singular noun in a count (1 line) | short | class skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_IN_TRAINING", "in training") -- state word in brackets after a skill line name | short | class skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLASS_LINE", "Class line ") -- column header, joined with the number 1 to 3 | tight, width 156 px | class skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_A_CLASS_SKILL_LINE_THIS_CHARACTER", "A class skill line this character is using, and its rank (the top rank is ") -- fragment: this .. 50 .. next fragment, column tooltip | wraps | class skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_WITH_SUBCLASSING_UP_TO_TWO_OF", ").\nWith subclassing, up to two of the three can come from another class.") -- fragment: follows the top rank number, column tooltip | wraps | class skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_NO_CLASS_LINE_HERE", "No class line here.") -- cell tooltip | wraps | class skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_BUILD", "Build") -- column header on the board | very tight, width 82 px | class build
ZO_CreateStringId("FURYSCHARACTERTRACKER_BUILD_PURE_WHEN_ALL_THREE_CLASS", "Build: Pure when all three class lines in use are the character's own, Subclass when one or two come from another class.\nA pure class build has class mastery; subclassing gives it up.") -- column header tooltip on the board | long, wraps | class build
ZO_CreateStringId("FURYSCHARACTERTRACKER_PURE_2", "Pure") -- cell value in the Build column | very tight, width 82 px | class build
ZO_CreateStringId("FURYSCHARACTERTRACKER_SUBCLASS", "Subclass") -- cell value in the Build column | very tight, width 82 px | class build
ZO_CreateStringId("FURYSCHARACTERTRACKER_MAXED", "Maxed") -- cell value + column header | very tight, 62 to 72 px (~8 chars) | riding or skill line maxed
ZO_CreateStringId("FURYSCHARACTERTRACKER_MAXED_HOW_MANY_OF_THE_THREE", "Maxed: how many of the three class lines in use are at rank ") -- fragment: column tooltip, joined with top rank number and a dot | wraps | class skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_OTHER_CLASS_LINES", "Other class lines") -- column header on the board | very tight, width 110 px | class skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_OTHER_CLASS_LINES_THIS_CHARACTER_HAS", "Other class lines this character has: lines in training, and lines trained earlier that are not in use now.\nHover a cell for the whole list.") -- column header tooltip on the board | long, wraps | class skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_NO_OTHER_CLASS_LINES_TRAINED", "No other class lines trained.") -- cell tooltip | wraps | class skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOT_IN_USE", "not in use") -- state word in brackets after a skill line name | short | class skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLASS_LINES", "Class lines") -- section title in character details | one line, ~40 chars | class skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_LEVEL_4", "%s (level %d)") -- companion name with level, in a tooltip | wraps | companions
ZO_CreateStringId("FURYSCHARACTERTRACKER_COMPANIONS", "Companions") -- column header on the board | very tight, width 100 px | companions
ZO_CreateStringId("FURYSCHARACTERTRACKER_COMPANIONS_THIS_CHARACTER_CAN_SUMMON_EACH", "Companions this character can summon.\nEach character has to finish a companion's first quest before it can use them.\nHover a cell for their names and levels.") -- column header tooltip on the board | long, wraps | companions
ZO_CreateStringId("FURYSCHARACTERTRACKER_NO_COMPANIONS_UNLOCKED", "No companions unlocked") -- cell tooltip | wraps | companions
ZO_CreateStringId("FURYSCHARACTERTRACKER_UNLOCKED", "Unlocked: ") -- cell tooltip prefix, joined with a name list | wraps | companions
ZO_CreateStringId("FURYSCHARACTERTRACKER_LEVEL_5", "Level ") -- prefix joined with a level number, in character details | short | companions
ZO_CreateStringId("FURYSCHARACTERTRACKER_OF_2", "%s %s of %s") -- line: companion name, rapport, max rapport | wraps | companions
ZO_CreateStringId("FURYSCHARACTERTRACKER_UNLOCKED_2", "unlocked") -- state word next to a companion name in character details | short | companions
ZO_CreateStringId("FURYSCHARACTERTRACKER_RAPPORT", "Rapport: ") -- line prefix in character details, joined with a list | wraps | companion rapport
ZO_CreateStringId("FURYSCHARACTERTRACKER_A_COMPANION_S_LEVEL_SHOWS_HERE", "A companion's level shows here after you have had them out once with this version.") -- line in character details | wraps | companions
ZO_CreateStringId("FURYSCHARACTERTRACKER_HEAD", "Head") -- gear slot name in the Wearing cell tooltip | ~20 chars | character gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_SHOULDERS", "Shoulders") -- gear slot name in the Wearing cell tooltip | ~20 chars | character gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_CHEST", "Chest") -- gear slot name in the Wearing cell tooltip | ~20 chars | character gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_HANDS", "Hands") -- gear slot name in the Wearing cell tooltip | ~20 chars | character gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_WAIST", "Waist") -- gear slot name in the Wearing cell tooltip | ~20 chars | character gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_LEGS", "Legs") -- gear slot name in the Wearing cell tooltip | ~20 chars | character gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_FEET", "Feet") -- gear slot name in the Wearing cell tooltip | ~20 chars | character gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_NECKLACE", "Necklace") -- gear slot name in the Wearing cell tooltip | ~20 chars | character gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_RING", "Ring") -- gear slot name in the Wearing cell tooltip | ~20 chars | character gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_MAIN_HAND", "Main hand") -- gear slot name in the Wearing cell tooltip | ~20 chars | character gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_OFF_HAND", "Off hand") -- gear slot name in the Wearing cell tooltip | ~20 chars | character gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_BACK_BAR", "Back bar") -- gear slot name in the Wearing cell tooltip | ~20 chars | character gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_BACK_BAR_OFF_HAND", "Back bar off hand") -- gear slot name in the Wearing cell tooltip | ~20 chars | character gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_WEARING_2", "Wearing") -- column header on the board | tight, width 370 px | character gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_WEARING_THE_SETS_THIS_CHARACTER_HAD", "Wearing: the sets this character had on when it was last read, with how many pieces of each.\nHover a cell for every slot.") -- column header tooltip on the board | long, wraps | character gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_NO_SETS", "no sets") -- cell value in the Wearing column | short | character gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOTHING_EQUIPPED", "Nothing equipped.") -- cell tooltip | wraps | character gear
ZO_CreateStringId("FURYSCHARACTERTRACKER_OF_3", " of ") -- fragment: value .. this .. total, in details lines | short | collections
ZO_CreateStringId("FURYSCHARACTERTRACKER_RECIPES", "Recipes") -- column header in character list + summary progress label | tight, 84 px (~11 chars) | provisioning recipes
ZO_CreateStringId("FURYSCHARACTERTRACKER_RECIPES_PROVISIONING_RECIPES_FOOD_AND_DRINK", "Recipes: provisioning recipes (food and drink) this character knows.") -- column header hover tip | long, wraps | provisioning recipes known
ZO_CreateStringId("FURYSCHARACTERTRACKER_PROVISIONING_RECIPES_KNOWN", "Provisioning recipes known") -- cell hover tooltip | long, wraps | provisioning recipes known, followed by count
ZO_CreateStringId("FURYSCHARACTERTRACKER_FURNISHING", "Furnishing") -- column header in character list | tight, 92 px (~12 chars) | furnishing plans
ZO_CreateStringId("FURYSCHARACTERTRACKER_FURNISHING_FURNISHING_PLANS_THIS_CHARACTER_KNOWS", "Furnishing: furnishing plans this character knows (blueprints, patterns, designs and the rest).") -- column header hover tip | long, wraps | furnishing plans known
ZO_CreateStringId("FURYSCHARACTERTRACKER_FURNISHING_PLANS_KNOWN", "Furnishing plans known") -- cell hover tooltip | long, wraps | furnishing plans known, followed by count
ZO_CreateStringId("FURYSCHARACTERTRACKER_FURNISHING_PLANS", "Furnishing plans") -- summary progress bar label on character page | ~25 chars | furnishing plans
ZO_CreateStringId("FURYSCHARACTERTRACKER_MOTIFS", "Motifs") -- column header in character list | very tight, 72 px (~9 chars) | crafting motifs
ZO_CreateStringId("FURYSCHARACTERTRACKER_MOTIFS_CRAFTING_STYLES_THIS_CHARACTER_KNOWS", "Motifs: crafting styles this character knows in full.") -- column header hover tip | long, wraps | crafting motifs known in full
ZO_CreateStringId("FURYSCHARACTERTRACKER_MOTIF_STYLES_KNOWN_IN_FULL", "Motif styles known in full") -- cell hover tooltip | long, wraps | crafting motifs known in full, followed by count
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_GAME_S_OWN_COUNT_IT", "\nThe game's own count; it can be off by one or two from crafting addons.") -- fragment: appended to the motif cell tooltip, starts with newline | no limit | crafting motifs
ZO_CreateStringId("FURYSCHARACTERTRACKER_MOTIF_STYLES", "Motif styles") -- summary progress bar label on character page | ~25 chars | crafting motifs
ZO_CreateStringId("FURYSCHARACTERTRACKER_SCRIBING", "Scribing") -- column header + summary progress label | tight, 80 px (~10 chars) | scribing (grimoires and scripts)
ZO_CreateStringId("FURYSCHARACTERTRACKER_SCRIBING_GRIMOIRES_AND_SCRIPTS_THIS_CHARACTER", "Scribing: grimoires and scripts this character has learned.") -- column header hover tip | long, wraps | scribing
ZO_CreateStringId("FURYSCHARACTERTRACKER_SCRIBING_LEARNED_OF_GRIMOIRES_SCRIPTS", "Scribing learned: %d of %d (grimoires + scripts)") -- cell hover tooltip | long, wraps | scribing, %d of %d counts
ZO_CreateStringId("FURYSCHARACTERTRACKER_GRIMOIRES_SCRIPTS", "\nGrimoires %d / %d\nScripts %d / %d") -- tooltip lines appended, start with newline | no limit | scribing grimoires and scripts counts
ZO_CreateStringId("FURYSCHARACTERTRACKER_GRIMOIRES", "Grimoires") -- summary progress bar label on character page | ~25 chars | scribing grimoires
ZO_CreateStringId("FURYSCHARACTERTRACKER_SCRIPTS", "Scripts") -- summary progress bar label on character page | ~25 chars | scribing scripts
ZO_CreateStringId("FURYSCHARACTERTRACKER_YOUR_OWN_PICK_CLICK_A_CELL", ": your own pick. Click a cell to choose.\n") -- fragment: joined as column title .. X .. field tip, header hover tip | long, wraps | your own picks per character
ZO_CreateStringId("FURYSCHARACTERTRACKER_ROLE_YOUR_OWN_PICK_CHANGE_IT", "Role: your own pick. Change it on the Roles & gear tab.") -- column header hover tip | long, wraps | player role, set on Roles & gear tab
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_ROLE_S_YOU_PLAY_THIS", "The role(s) you play this character in.") -- fragment: field tip after the pick header hover text | long, wraps | player role
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_DPS_GEAR_YOU_HAVE_FARMED", "The DPS gear you have farmed for this character.") -- fragment: field tip after the pick header hover text | long, wraps | DPS gear farmed
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_TANK_OR_HEALER_GEAR_YOU", "The tank or healer gear you have farmed for this character.\nFor a DPS/Healer: DPS gear = DPS role, this = healer role.") -- fragment: field tip after the pick header hover text | long, wraps | tank or healer gear farmed
ZO_CreateStringId("FURYSCHARACTERTRACKER_A_RACE_CHANGE_YOU_PLAN_BLANK", "A race change you plan (blank = none).") -- fragment: field tip after the pick header hover text | long, wraps | planned race change
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOTE_3", "Note") -- column header in character list | tight, 96 px (~12 chars) | your note on a character
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOTE_ANYTHING_YOU_WANT_TO_REMEMBER", "Note: anything you want to remember about this character. Click a cell to write one.") -- column header hover tip | long, wraps | your note on a character
ZO_CreateStringId("FURYSCHARACTERTRACKER_NO_NOTE_YET", "No note yet.") -- cell hover tooltip when empty | long, wraps | your note on a character
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLICK_TO_EDIT", "\n\nClick to edit.") -- fragment: appended to the note tooltip, starts with blank line | no limit | your note on a character
ZO_CreateStringId("FURYSCHARACTERTRACKER_YOUR_PICKS", "Your picks") -- section title on character page | one line, ~30 chars | your own picks (role, gear, race)
ZO_CreateStringId("FURYSCHARACTERTRACKER_GOLD", "Gold") -- column header + label on character page | tight, 112 px (~15 chars) | gold currency
ZO_CreateStringId("FURYSCHARACTERTRACKER_GOLD_CARRIED", "Gold carried") -- value name in tooltips and header tip | ~25 chars | gold currency
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_PTS", "Skill pts") -- column header (also joined as X 7d) | very tight, 76 to 88 px (~10 chars) | skill points
ZO_CreateStringId("FURYSCHARACTERTRACKER_ACH_PTS", "Ach. pts") -- column header (also joined as X 7d) | very tight, ~10 chars | achievement points
ZO_CreateStringId("FURYSCHARACTERTRACKER_TRAITS", "Traits") -- column header (also joined as X 7d) | very tight, 76 px (~9 chars) | crafting trait research
ZO_CreateStringId("FURYSCHARACTERTRACKER_D", "%s %dd") -- column header: %s = short column name, %d = days (7 or 30) | very tight, ~12 chars | progress over time
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_CHANGE_OVER_THE_LAST_DAYS", "%s: the change over the last %d days.\nA character tracked for less time than that shows the change since its first day.") -- column header hover tip | long, wraps | change of a value over the last 7 or 30 days
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOTHING_TO_COMPARE_WITH_YET_A", "Nothing to compare with yet.\nA line is saved for every day you play this character, starting with this version.") -- cell hover tooltip | long, wraps | progress history not saved yet
ZO_CreateStringId("FURYSCHARACTERTRACKER_SINCE_NOW", "%s: %s since %s\nNow: %s") -- cell hover tooltip | long, wraps | %s = value name, change, since day, current value
ZO_CreateStringId("FURYSCHARACTERTRACKER_TRACKED_SINCE", "Tracked since") -- column header in character list | 112 px (~15 chars) | progress history start day
ZO_CreateStringId("FURYSCHARACTERTRACKER_TRACKED_SINCE_THE_FIRST_DAY_THIS", "Tracked since: the first day this character's progress was saved.") -- column header hover tip | long, wraps | progress history start day
ZO_CreateStringId("FURYSCHARACTERTRACKER_TRACKING_STARTS_THE_NEXT_TIME_YOU", "Tracking starts the next time you log in on this character.") -- cell hover tooltip | long, wraps | progress history not started yet
ZO_CreateStringId("FURYSCHARACTERTRACKER_DAY", "day") -- count word, singular: shown as 1 day | short | progress history
ZO_CreateStringId("FURYSCHARACTERTRACKER_SAVED_ONE_FOR_EVERY_DAY_YOU", " saved, one for every day you played this character.") -- fragment: after N days count in tooltip | no limit | progress history
ZO_CreateStringId("FURYSCHARACTERTRACKER_DAYS", "%s, %d days") -- label on character page: %s = value name, %d = days | ~30 chars | progress over time
ZO_CreateStringId("FURYSCHARACTERTRACKER_PROGRESS_OVER_TIME", "Progress over time") -- section title on character page | one line, ~30 chars | progress over time
ZO_CreateStringId("FURYSCHARACTERTRACKER_TRAIT", "trait ") -- fragment: fallback name trait .. number, when trait name unknown | short | crafting trait research
ZO_CreateStringId("FURYSCHARACTERTRACKER_ITEM", "item ") -- fragment: fallback name item .. number, when item name unknown | short | crafting trait research
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOT_READ_YET_LOG_IN_ON_4", "\nNot read yet: log in on this character.") -- fragment: craft name .. X, cell hover tooltip | no limit | crafting trait research
ZO_CreateStringId("FURYSCHARACTERTRACKER_OF_TRAITS", "%s: %d of %d traits") -- cell hover tooltip | long, wraps | %s = craft name, traits known of total
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERY_TRAIT_RESEARCHED", "Every trait researched.") -- cell hover tooltip | long, wraps | crafting trait research complete for a craft
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCHING_OF_SLOTS", "\nResearching %d of %d slots") -- tooltip line, starts with newline | no limit | crafting research slots in use
ZO_CreateStringId("FURYSCHARACTERTRACKER_LEFT", " left") -- fragment: time .. X, e.g. 2h left | short | crafting research timer
ZO_CreateStringId("FURYSCHARACTERTRACKER_DONE_LOG_IN_TO_UPDATE", "done (log in to update)") -- tooltip text in place of time left | ~30 chars | crafting research timer
ZO_CreateStringId("FURYSCHARACTERTRACKER_MISSING", "\nMissing") -- tooltip heading line, starts with newline | short | crafting traits still missing
ZO_CreateStringId("FURYSCHARACTERTRACKER_OF_TRAITS_2", "%d of %d traits") -- tooltip line: traits missing count for one item | short | crafting trait research
ZO_CreateStringId("FURYSCHARACTERTRACKER_SLOTS_BUSY", "%s: %d/%d slots busy%s%s") -- chat line: craft name, busy/total slots, then 2 optional fragments | no limit | crafting research slots
ZO_CreateStringId("FURYSCHARACTERTRACKER_NEXT_DONE_IN", ", next done in ") -- fragment: inside chat line after slots busy, before a duration | no limit | crafting research timer
ZO_CreateStringId("FURYSCHARACTERTRACKER_IDLE_2", ". Idle: ") -- fragment: inside chat line, followed by idle crafts list | no limit | free research slots
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERY_CHARACTER_HAS_EVERY_TRAIT_RESEARCHED", "Every character has every trait researched.") -- chat line | no limit | crafting trait research complete on all characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_TRAITS_RESEARCHED_SMITHING_CLOTHING_WOODWORKING", "Traits researched (smithing, clothing, woodworking, jewelry)") -- cell hover tooltip | long, wraps | crafting trait research, 4 crafts
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCH_TRAITS_RESEARCHED_OUT_OF", "Research: traits researched, out of ") -- fragment: X .. total count .. next string, header hover tip | long, wraps | crafting trait research
ZO_CreateStringId("FURYSCHARACTERTRACKER_N9_TRAITS_ON_EACH_OF_36", ".\n9 traits on each of 36 items, in smithing, clothing, woodworking and jewelry.") -- fragment: after total count in header hover tip, starts with period | long, wraps | crafting trait research
ZO_CreateStringId("FURYSCHARACTERTRACKER_TRAITS_RESEARCHED_IN_THIS_CRAFT_HOVER", ": traits researched in this craft.\nHover a cell for what is researching now and every trait still missing.") -- fragment: craft name .. X, header hover tip | long, wraps | crafting trait research
ZO_CreateStringId("FURYSCHARACTERTRACKER_ALL", "all") -- cell value in a craft column | very tight, ~8 chars | crafting trait research complete
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERY_TRAIT_RESEARCHED_2", "\nEvery trait researched.") -- fragment: craft name .. X, cell hover tooltip | no limit | crafting trait research
ZO_CreateStringId("FURYSCHARACTERTRACKER_SLOTS_2", "Slots") -- column header in character list | tight, 84 px (~11 chars) | crafting research slots
ZO_CreateStringId("FURYSCHARACTERTRACKER_SLOTS_RESEARCH_SLOTS_IN_USE_OUT", "Slots: research slots in use, out of the slots this character has.") -- column header hover tip | long, wraps | crafting research slots
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCH_SLOTS_BUSY_RIGHT_NOW_ACROSS", "Research slots busy right now, across the crafts that still have traits to learn.\nViolet = every slot working. Counts down live, even for characters you are not on.") -- cell hover tooltip | long, wraps | crafting research slots busy
ZO_CreateStringId("FURYSCHARACTERTRACKER_FREE_SLOTS", "Free slots") -- column header in character list | tight, 84 px (~11 chars) | free crafting research slots
ZO_CreateStringId("FURYSCHARACTERTRACKER_FREE_SLOTS_RESEARCH_SLOTS_WITH_NOTHING", "Free slots: research slots with nothing in them, or with research that has finished.\nAmber = a slot is waiting for you. A dash = every slot is working, or nothing is left to research.") -- column header hover tip | long, wraps | free crafting research slots
ZO_CreateStringId("FURYSCHARACTERTRACKER_NO_FREE_RESEARCH_SLOT", "No free research slot.") -- cell hover tooltip | long, wraps | free crafting research slots
ZO_CreateStringId("FURYSCHARACTERTRACKER_FREE_RESEARCH_SLOTS", "Free research slots") -- tooltip heading line | short | free crafting research slots
ZO_CreateStringId("FURYSCHARACTERTRACKER_NEXT_DONE", "Next done") -- column header in character list | tight, 104 px (~14 chars) | crafting research timer
ZO_CreateStringId("FURYSCHARACTERTRACKER_NEXT_DONE_TIME_UNTIL_THIS_CHARACTER", "Next done: time until this character's next research finishes.") -- column header hover tip | long, wraps | crafting research timer
ZO_CreateStringId("FURYSCHARACTERTRACKER_NEXT_RESEARCH_FINISHES_IN", "Next research finishes in ") -- fragment: X .. duration, cell hover tooltip | no limit | crafting research timer
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOTHING_RESEARCHING_2", "Nothing researching") -- cell hover tooltip | long, wraps | crafting research timer, nothing running
ZO_CreateStringId("FURYSCHARACTERTRACKER_FINISHED_SINCE_THIS_CHARACTER_WAS_LAST", "\n%d finished since this character was last read") -- tooltip line, starts with newline | no limit | crafting research finished
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCH_DETAILS_NOT_READ_YET_LOG", "Research details not read yet: log in on this character once.") -- line on character page research section | no limit | crafting trait research
ZO_CreateStringId("FURYSCHARACTERTRACKER_OF_TRAITS_3", "%s: %d of %d traits%s") -- line on character page: craft, known, total, then a fragment | no limit | crafting trait research
ZO_CreateStringId("FURYSCHARACTERTRACKER_COMPLETE", "  ·  complete") -- fragment: appended to research line on character page | short | crafting trait research complete
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCH_SLOTS", "  ·  %d research slots") -- fragment: appended to research line on character page | short | crafting research slots
ZO_CreateStringId("FURYSCHARACTERTRACKER_DONE_2", "done") -- line on character page in place of time left | short | crafting research timer
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCHING", "    Researching %s: %s  ·  %s") -- indented line on character page: item, trait, time left | no limit | crafting research in progress
ZO_CreateStringId("FURYSCHARACTERTRACKER_RIDING_2", "Riding") -- column header in character list | very tight, 72 px (~9 chars) | riding skill
ZO_CreateStringId("FURYSCHARACTERTRACKER_SPEED_STAMINA_CARRY_CAPACITY", "Speed + stamina + carry capacity") -- cell hover tooltip | long, wraps | riding skill: speed, stamina, carry capacity
ZO_CreateStringId("FURYSCHARACTERTRACKER_RIDING_SPEED_STAMINA_CARRY_CAPACITY_OUT", "Riding: speed + stamina + carry capacity, out of ") -- fragment: X .. max total .. next string, header hover tip | long, wraps | riding skill
ZO_CreateStringId("FURYSCHARACTERTRACKER_N60_EACH", " (60 each).") -- fragment: after max total in header hover tip | long, wraps | riding skill
ZO_CreateStringId("FURYSCHARACTERTRACKER_RIDING_LESSON", "Riding lesson") -- column header + label on character page | 110 px (~14 chars) | riding lesson
ZO_CreateStringId("FURYSCHARACTERTRACKER_RIDING_LESSON_TIME_UNTIL_THIS_CHARACTER", "Riding lesson: time until this character can buy its next lesson at a stable.\nReady = it can buy one now. Maxed = nothing left to learn.") -- column header hover tip | long, wraps | riding lesson timer
ZO_CreateStringId("FURYSCHARACTERTRACKER_RIDING_MAXED_2", "Riding maxed (") -- fragment: X .. riding n / max .. ), cell hover tooltip | no limit | riding skill
ZO_CreateStringId("FURYSCHARACTERTRACKER_A_RIDING_LESSON_IS_READY_VISIT", "A riding lesson is ready: visit a stablemaster.") -- cell hover tooltip | long, wraps | riding lesson ready at stable
ZO_CreateStringId("FURYSCHARACTERTRACKER_NEXT_RIDING_LESSON_AT", "Next riding lesson at ") -- fragment: X .. day and time, cell hover tooltip | no limit | riding lesson timer
ZO_CreateStringId("FURYSCHARACTERTRACKER_AT", "at ") -- fragment: X .. day and time, value on character page (guess) | short | riding lesson timer
ZO_CreateStringId("FURYSCHARACTERTRACKER_AND_MORE_2", "  and %d more") -- tooltip line in a list of zones | no limit | skyshards and public dungeons
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKYSHARDS", "Skyshards") -- column header + summary progress label | tight, 100 px (~13 chars) | skyshards
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKYSHARDS_COLLECTED_OUT_OF_EVERY_SKYSHARD", "Skyshards collected, out of every skyshard in the game. Three skyshards make one skill point.\nHover a cell for the zones that still have some.") -- column header hover tip | long, wraps | skyshards
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERY_SKYSHARD_COLLECTED", "Every skyshard collected.") -- cell hover tooltip | long, wraps | skyshards all collected
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKYSHARDS_OF_LEFT_WORTH", "Skyshards: %d of %d\n%d left, worth %s.") -- cell hover tooltip | long, wraps | skyshards collected, left, skill points worth
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_POINT", "skill point") -- count word, singular: shown as 1 skill point | short | skill points
ZO_CreateStringId("FURYSCHARACTERTRACKER_ZONES_WITH_SKYSHARDS_LEFT", "\nZones with skyshards left") -- tooltip heading line, starts with newline | no limit | zones with skyshards left
ZO_CreateStringId("FURYSCHARACTERTRACKER_SHARD_PTS_LEFT", "Shard pts left") -- column header in character list | tight, 108 px (~14 chars) | skill points left from skyshards
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_POINTS_THIS_CHARACTER_CAN_STILL", "Skill points this character can still earn from skyshards.") -- column header hover tip | long, wraps | skill points left from skyshards
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_POINTS_STILL_TO_EARN_FROM", "Skill points still to earn from skyshards. The Skyshards column lists the zones.") -- cell hover tooltip | long, wraps | skill points left from skyshards
ZO_CreateStringId("FURYSCHARACTERTRACKER_PUBLIC_DUNGEONS", "Public dungeons") -- column header + summary progress label | tight, 124 px (~16 chars) | public dungeons
ZO_CreateStringId("FURYSCHARACTERTRACKER_PUBLIC_DUNGEONS_WHERE_THIS_CHARACTER_HAS", "Public dungeons where this character has done the group event. Each group event gives one skill point.\nHover a cell for the ones still to do.") -- column header hover tip | long, wraps | public dungeon group events
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERY_PUBLIC_DUNGEON_GROUP_EVENT_DONE", "Every public dungeon group event done.") -- cell hover tooltip | long, wraps | public dungeon group events all done
ZO_CreateStringId("FURYSCHARACTERTRACKER_PUBLIC_DUNGEON_GROUP_EVENTS_DONE_OF", "Public dungeon group events done: %d of %d\n%s still to earn here.") -- cell hover tooltip | long, wraps | public dungeon group events, skill points left
ZO_CreateStringId("FURYSCHARACTERTRACKER_STILL_TO_DO", "\nStill to do") -- tooltip heading line, starts with newline | no limit | public dungeons still to do
ZO_CreateStringId("FURYSCHARACTERTRACKER_AVA_RANK", "AvA rank") -- column header in character list | very tight, 88 px (~11 chars) | Alliance War (PvP) rank
ZO_CreateStringId("FURYSCHARACTERTRACKER_ALLIANCE_WAR_RANK_OUT_OF", "Alliance War rank, out of ") -- fragment: X .. max rank .. next string, header hover tip | long, wraps | Alliance War rank
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERY_RANK_GIVES_ONE_SKILL_POINT", ". Every rank gives one skill point.") -- fragment: after max rank in header hover tip | long, wraps | Alliance War rank
ZO_CreateStringId("FURYSCHARACTERTRACKER_ALLIANCE_WAR_RANK_OF_STILL_TO", "Alliance War rank %d of %d\n%s still to earn here.") -- cell hover tooltip | long, wraps | Alliance War rank, skill points left
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_POINTS_STILL_TO_EARN", "Skill points still to earn") -- section title on character page | one line, ~30 chars | skill points still to earn
ZO_CreateStringId("FURYSCHARACTERTRACKER_ALLIANCE_WAR_RANK", "Alliance War rank") -- summary progress bar label | ~25 chars | Alliance War rank
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKYSHARDS_LEFT_IN", "Skyshards left in: ") -- fragment: X .. zone list, character page line | no limit | skyshards left
ZO_CreateStringId("FURYSCHARACTERTRACKER_GROUP_EVENTS_LEFT", "Group events left: ") -- fragment: X .. dungeon list, character page line | no limit | public dungeon group events left
ZO_CreateStringId("FURYSCHARACTERTRACKER_ALLIANCE_WAR_ASSAULT_SUPPORT_RANKS_WITH", "Alliance War: Assault (Support ranks with it)") -- column header hover tip for a skill line | long, wraps | Alliance War skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_ANTIQUITIES_EXCAVATION_SCRYING_RANKS_WITH_IT", "Antiquities: Excavation (Scrying ranks with it)") -- column header hover tip for a skill line | long, wraps | Antiquities skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_GAME_HIDES_THIS_LINE_WHEN", "\nThe game hides this line when you are cured; this shows the best rank ever seen.") -- fragment: skill line name .. X, hover tip | long, wraps | vampire and werewolf skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_LINE_RANK_THE_TOP_RANK", "%s\nSkill line rank. The top rank is %d.") -- column header hover tip | long, wraps | %s = skill line, %d = top rank
ZO_CreateStringId("FURYSCHARACTERTRACKER_HOW_MANY_OF_THE_SKILL_LINES", "%s: how many of the %d %s skill lines are at their top rank.\nHover a cell for each line, or open the %s tab.") -- column header hover tip | long, wraps | %s skill group, %d lines; last %s = tab name
ZO_CreateStringId("FURYSCHARACTERTRACKER_GRANDMASTER_CRAFTER_ALL_7_LINES_MAXED", "Grandmaster Crafter: all 7 lines maxed and every trait researched") -- tooltip line | no limit | Grandmaster Crafter achievement
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_POINTS_EARNED_THE_ONES_SPENT", "Skill points earned: the ones spent plus the ones not assigned yet.\nThe most a character can earn is ") -- fragment: X .. max points .. period, header hover tip | long, wraps | skill points
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_POINTS_EARNED_OF_NOT_ASSIGNED", "Skill points earned: %d of %d\nNot assigned yet: %s") -- cell hover tooltip | long, wraps | skill points earned and unassigned
ZO_CreateStringId("FURYSCHARACTERTRACKER_UNASSIGNED", "Unassigned") -- column header in character list | tight, 92 px (~12 chars) | unassigned skill points
ZO_CreateStringId("FURYSCHARACTERTRACKER_UNASSIGNED_SKILL_POINTS_THIS_CHARACTER_HAS", "Unassigned: skill points this character has earned and not spent yet.") -- column header hover tip | long, wraps | unassigned skill points
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERY_SKILL_POINT_IS_SPENT", "Every skill point is spent.") -- cell hover tooltip | long, wraps | all skill points spent
ZO_CreateStringId("FURYSCHARACTERTRACKER_WAITING_TO_BE_SPENT", " waiting to be spent.") -- fragment: after N skill points, cell hover tooltip | no limit | unassigned skill points
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOT_ASSIGNED", "Not assigned") -- label on character page | ~20 chars | unassigned skill points
ZO_CreateStringId("FURYSCHARACTERTRACKER_CRAFTING_LINES_AT_50", "Crafting lines at 50") -- summary progress bar label | ~25 chars | crafting skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_OF_MAXED", "%s (%d of %d maxed)") -- section title on character page: %s = group name | one line, ~40 chars | skill lines maxed
ZO_CreateStringId("FURYSCHARACTERTRACKER_BANK_NOT_READ_YET_LOG_IN", "Bank: not read yet. Log in on any character of this account.") -- cell hover tooltip | long, wraps | account bank not read yet
ZO_CreateStringId("FURYSCHARACTERTRACKER_BANK_GOLD_TEL_VAR_AP_VOUCHERS", "Bank: %s gold  ·  %s Tel Var  ·  %s AP  ·  %s vouchers  ·  space %d/%d") -- bank summary line, %s amounts, %d/%d space | no limit | account bank currencies
ZO_CreateStringId("FURYSCHARACTERTRACKER_IN_THE_BANK", "In the bank") -- tooltip heading line | short | account bank currencies
ZO_CreateStringId("FURYSCHARACTERTRACKER_GOLD_2", "  Gold  ") -- fragment: indented label .. amount, tooltip | short | bank gold
ZO_CreateStringId("FURYSCHARACTERTRACKER_TEL_VAR", "  Tel Var  ") -- fragment: indented label .. amount, tooltip | short | bank Tel Var stones
ZO_CreateStringId("FURYSCHARACTERTRACKER_ALLIANCE_POINTS", "  Alliance Points  ") -- fragment: indented label .. amount, tooltip | short | bank Alliance Points
ZO_CreateStringId("FURYSCHARACTERTRACKER_WRIT_VOUCHERS", "  Writ vouchers  ") -- fragment: indented label .. amount, tooltip | short | bank writ vouchers
ZO_CreateStringId("FURYSCHARACTERTRACKER_BANK_SPACE", "  Bank space  %d / %d") -- tooltip line: used / total | short | bank space
ZO_CreateStringId("FURYSCHARACTERTRACKER_SHARED_BY_THE_WHOLE_ACCOUNT", "\nShared by the whole account") -- tooltip heading line, starts with newline | short | account-wide currencies
ZO_CreateStringId("FURYSCHARACTERTRACKER_ACCOUNT", "  ·  Account: ") -- fragment: summary line .. X .. account currencies list | no limit | account-wide currencies
ZO_CreateStringId("FURYSCHARACTERTRACKER_BY_THIS_CHARACTER_THE_BOTTOM_ROW", " by this character. The bottom row is the total.") -- fragment: value name .. X, header hover tip | long, wraps | currency column totals
ZO_CreateStringId("FURYSCHARACTERTRACKER_CP", "CP ") -- fragment: X .. tree number, column header | very tight, ~6 chars | champion point trees
ZO_CreateStringId("FURYSCHARACTERTRACKER_CHAMPION_POINTS_SPENT_IN_THIS_TREE", "Champion Points spent in this tree, out of the points this character has for it.") -- column header hover tip | long, wraps | champion point trees
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOT_READ_YET", "Not read yet") -- cell hover tooltip | long, wraps | data not read yet
ZO_CreateStringId("FURYSCHARACTERTRACKER_SPENT_NOT_SPENT_VIOLET_EVERY_POINT", "%s: %d spent, %d not spent\nViolet = every point in this tree spent") -- cell hover tooltip | long, wraps | %s = CP tree name, spent and unspent
ZO_CreateStringId("FURYSCHARACTERTRACKER_TEL_VAR_2", "Tel Var") -- column header + label on character page | very tight, 88 px (~11 chars) | Tel Var stones
ZO_CreateStringId("FURYSCHARACTERTRACKER_TEL_VAR_STONES_CARRIED", "Tel Var stones carried") -- value name in tooltips and header tip | ~30 chars | Tel Var stones
ZO_CreateStringId("FURYSCHARACTERTRACKER_AP", "AP") -- column header | very tight, 100 px | Alliance Points
ZO_CreateStringId("FURYSCHARACTERTRACKER_ALLIANCE_POINTS_HELD", "Alliance Points held") -- value name in tooltips and header tip | ~30 chars | Alliance Points
ZO_CreateStringId("FURYSCHARACTERTRACKER_VOUCHERS", "Vouchers") -- column header | very tight, 96 px (~12 chars) | writ vouchers
ZO_CreateStringId("FURYSCHARACTERTRACKER_WRIT_VOUCHERS_HELD", "Writ vouchers held") -- value name in tooltips and header tip | ~30 chars | writ vouchers
ZO_CreateStringId("FURYSCHARACTERTRACKER_BAG", "Bag") -- column header in character list | tight, 84 px (~11 chars) | backpack space
ZO_CreateStringId("FURYSCHARACTERTRACKER_BAG_BACKPACK_SLOTS_USED_OUT_OF", "Bag: backpack slots used, out of the slots this character has.") -- column header hover tip | long, wraps | backpack space
ZO_CreateStringId("FURYSCHARACTERTRACKER_BACKPACK_USED_FREE", "Backpack: %d used, %d free") -- cell hover tooltip | long, wraps | backpack space
ZO_CreateStringId("FURYSCHARACTERTRACKER_ALLIANCE_POINTS_2", "Alliance Points") -- label on character page | ~25 chars | Alliance Points
ZO_CreateStringId("FURYSCHARACTERTRACKER_WRIT_VOUCHERS_2", "Writ vouchers") -- label on character page | ~25 chars | writ vouchers
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_WEEKLY_TRIAL_A_TRIAL_OR", "the weekly trial (a trial, or some weeks a group arena)") -- fragment: lowercase subject in column tooltip and tile | long, wraps | weekly trial leaderboard
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_WEEKLY_ARENA_CHALLENGE", "the weekly arena challenge") -- fragment: lowercase subject in column tooltip and tile | long, wraps | weekly arena leaderboard
ZO_CreateStringId("FURYSCHARACTERTRACKER_ARCHIVE_SOLO", "Archive solo") -- column title on the board Weekly tab | tight, ~150 px | Infinite Archive solo leaderboard
ZO_CreateStringId("FURYSCHARACTERTRACKER_INFINITE_ARCHIVE_SOLO", "Infinite Archive, solo") -- fragment: subject inside column header tooltip | long, wraps | Infinite Archive solo leaderboard
ZO_CreateStringId("FURYSCHARACTERTRACKER_ARCHIVE_DUO", "Archive duo") -- column title on the board Weekly tab | tight, ~150 px | Infinite Archive duo leaderboard
ZO_CreateStringId("FURYSCHARACTERTRACKER_INFINITE_ARCHIVE_DUO", "Infinite Archive, duo") -- fragment: subject inside column header tooltip | long, wraps | Infinite Archive duo leaderboard
ZO_CreateStringId("FURYSCHARACTERTRACKER_BATTLEGROUNDS", "Battlegrounds") -- column title on the board Weekly tab | tight, ~150 px | battleground leaderboard
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_BATTLEGROUND_LEADERBOARD", "the battleground leaderboard") -- fragment: lowercase subject inside column header tooltip | long, wraps | battleground leaderboard
ZO_CreateStringId("FURYSCHARACTERTRACKER_NO_PLACE", "  no place") -- fragment: cell joined as score .. this (instead of #42) | tight, 150 to 190 px | leaderboard place
ZO_CreateStringId("FURYSCHARACTERTRACKER_STARTED", "Started") -- cell value in Weekly and Daily writ columns | tight, ~74 px | weekly runs and daily writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_THIS_CHARACTER_NOT_READ_YET_LOG", "This character: not read yet. Log in on it once.") -- cell tooltip line | no limit | weekly leaderboards, character not scanned yet
ZO_CreateStringId("FURYSCHARACTERTRACKER_THIS_CHARACTER_NOT_READ_SINCE_THE", "This character: not read since the new week started.") -- cell tooltip line | no limit | weekly leaderboards, data from last week
ZO_CreateStringId("FURYSCHARACTERTRACKER_THIS_CHARACTER", "This character: ") -- fragment: tooltip line joined as this .. state text (next 3 ids) | no limit | weekly leaderboards
ZO_CreateStringId("FURYSCHARACTERTRACKER_COMPLETED_IT_THIS_WEEK", "completed it this week.") -- fragment: tooltip line, follows This character:  | no limit | weekly leaderboards
ZO_CreateStringId("FURYSCHARACTERTRACKER_STARTED_IT_THIS_WEEK_NOT_COMPLETED", "started it this week, not completed.") -- fragment: tooltip line, follows This character:  | no limit | weekly leaderboards
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOT_RUN_THIS_WEEK", "not run this week.") -- fragment: tooltip line after This character: (run = played it) | no limit | weekly leaderboards
ZO_CreateStringId("FURYSCHARACTERTRACKER_THIS_ACCOUNT_NO_SCORE_THIS_WEEK", "This account: no score this week.") -- cell tooltip line | no limit | weekly leaderboards, account score
ZO_CreateStringId("FURYSCHARACTERTRACKER_THIS_ACCOUNT_BEST_SCORE", "This account: best score %s, %s.") -- cell tooltip line, %s = score, %s = place text | no limit | weekly leaderboards
ZO_CreateStringId("FURYSCHARACTERTRACKER_PLACE", "place ") -- fragment: joined as this .. place number, fills 2nd %s of best score line | no limit | leaderboard rank
ZO_CreateStringId("FURYSCHARACTERTRACKER_NO_PLACE_ON_THE_LEADERBOARD", "no place on the leaderboard") -- fragment: fills 2nd %s of best score line | no limit | leaderboard rank
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_LEADERBOARD_REWARDS_GO_TO_THE", "The leaderboard rewards go to the top %d accounts, so this needs a better run.") -- cell tooltip line, %d = number of rewarded places | no limit | weekly leaderboard rewards
ZO_CreateStringId("FURYSCHARACTERTRACKER_INSIDE_THE_TOP_WHERE_THE_LEADERBOARD", "Inside the top %d, where the leaderboard rewards go. The place can move while others play.") -- cell tooltip line, %d = number of rewarded places | no limit | weekly leaderboard rewards
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_WEEK_ENDS_IN", "The week ends in ") -- fragment: tooltip line joined as this .. duration .. . | no limit | weekly reset
ZO_CreateStringId("FURYSCHARACTERTRACKER_A_LEADERBOARD_KEEPS_ONE_ENTRY_PER", "A leaderboard keeps one entry per account: its best score. It is on the bottom row.") -- cell tooltip line | no limit | weekly leaderboards
ZO_CreateStringId("FURYSCHARACTERTRACKER_THIS_WEEK_EACH_ROW_WHETHER_THAT", "%s, this week.\nEach row: whether that character has run it (Done or Started).\nBottom row: this account's best score and place. A leaderboard keeps one entry per account, and its rewards go to the top %d.\nAmber = a score outside the top %d, or with no place: it needs a better run.") -- column header tooltip, %s = board subject, %d twice = rewarded places | long, wraps | weekly leaderboards
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOTHING_READ_FOR_THIS_WEEK_YET", "Nothing read for this week yet: log in on a character of this account") -- Command Center tile tooltip line (guess) | no limit | weekly leaderboards, no data yet
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_WEEK_ENDS_IN_2", "the week ends in ") -- fragment: tile text joined as this .. duration | no limit | weekly reset
ZO_CreateStringId("FURYSCHARACTERTRACKER_BOTTOM_ROW_THIS_ACCOUNT_S_BEST", "bottom row = this account's best score and place") -- tile tooltip part | no limit | weekly leaderboards
ZO_CreateStringId("FURYSCHARACTERTRACKER_NEEDS_A_BETTER_RUN_FOR_THE", "needs a better run for the rewards: ") -- fragment: tile text joined as this .. list of board names | no limit | weekly leaderboard rewards
ZO_CreateStringId("FURYSCHARACTERTRACKER_CYRODIIL", "Cyrodiil") -- column title on the board Weekly tab | tight, ~96 px | Cyrodiil PvP campaign
ZO_CreateStringId("FURYSCHARACTERTRACKER_CYRODIIL_THE_REWARD_TIER_THIS_CHARACTER", "Cyrodiil: the reward tier this character has earned in its home campaign.\nThe rewards are mailed when the campaign ends. A campaign lasts 7 or 30 days: hover a cell for which one and when it ends.") -- column header tooltip | long, wraps | Cyrodiil campaign reward tier (PvP)
ZO_CreateStringId("FURYSCHARACTERTRACKER_TIER", "Tier ") -- fragment: joined as this .. tier number, cell | tight, ~96 px | Cyrodiil campaign reward tier
ZO_CreateStringId("FURYSCHARACTERTRACKER_NO_HOME_CAMPAIGN_OR_NOT_READ", "No home campaign, or not read yet: log in on this character once.") -- cell tooltip | no limit | Cyrodiil home campaign
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_CAMPAIGN_HAS_ENDED_SINCE_THIS", "The campaign has ended since this character was last read.") -- cell tooltip | no limit | Cyrodiil home campaign
ZO_CreateStringId("FURYSCHARACTERTRACKER_HOME_CAMPAIGN", "Home campaign: ") -- fragment: tooltip line joined as this .. campaign name | no limit | Cyrodiil home campaign
ZO_CreateStringId("FURYSCHARACTERTRACKER_REWARD_TIER_EARNED", "Reward tier earned: ") -- fragment: tooltip line joined as this .. tier number | no limit | Cyrodiil campaign reward tier
ZO_CreateStringId("FURYSCHARACTERTRACKER_NO_REWARD_TIER_EARNED_YET", "No reward tier earned yet.") -- cell tooltip line | no limit | Cyrodiil campaign reward tier
ZO_CreateStringId("FURYSCHARACTERTRACKER_NEXT_TIER_OF_ALLIANCE_POINTS", "Next tier: %s of %s Alliance Points") -- cell tooltip line, %s = current AP, %s = AP needed | no limit | Cyrodiil reward tier, Alliance Points
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_CAMPAIGN_ENDS_IN", "The campaign ends in ") -- fragment: tooltip line joined as this .. duration | no limit | Cyrodiil campaign end
ZO_CreateStringId("FURYSCHARACTERTRACKER_CYRODIIL_2", "Cyrodiil: ") -- fragment: detail list label joined as this .. campaign name | ~half row | Cyrodiil campaign
ZO_CreateStringId("FURYSCHARACTERTRACKER_THIS_WEEK", "This week") -- section title in character detail list | ~25 chars | weekly activities
ZO_CreateStringId("FURYSCHARACTERTRACKER_DELIVER", "Deliver") -- cell value in writ columns (state label) | tight, ~74 px | daily crafting writs, ready to hand in
ZO_CreateStringId("FURYSCHARACTERTRACKER_WRIT_TODAY_NOT_TAKEN_STARTED_DELIVER", " writ today: - not taken, Started, Deliver (ready to hand in) or Done.") -- fragment: column header tooltip joined as craft name .. this | long, wraps | daily crafting writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_WRIT_NOT_TAKEN_TODAY", " writ: not taken today") -- fragment: cell tooltip joined as craft name .. this | no limit | daily crafting writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_WRIT_2", "%s writ: %s (%s)") -- cell tooltip, %s = craft name, %s = state, %s = time | no limit | daily crafting writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_STARTED_2", "started") -- fills 2nd %s of the writ tooltip (state) | no limit | daily crafting writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_READY_TO_DELIVER", "ready to deliver") -- fills 2nd %s of the writ tooltip (state) | no limit | daily crafting writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_DONE_TODAY", "done today") -- fills 2nd %s of the writ tooltip (state) | no limit | daily crafting writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_WRITS_RESET_DAILY_AT", "\nWrits reset daily at ") -- fragment: tooltip joined as this .. clock time .. your time. | no limit | daily writ reset
ZO_CreateStringId("FURYSCHARACTERTRACKER_YOUR_TIME_2", " your time.") -- fragment: tooltip end, follows clock time (local time of the player) | no limit | daily writ reset
ZO_CreateStringId("FURYSCHARACTERTRACKER_DONE_CRAFTING_WRITS_TURNED_IN_SINCE", "Done: crafting writs turned in since today's reset, out of 7.") -- column header tooltip | long, wraps | daily crafting writs count
ZO_CreateStringId("FURYSCHARACTERTRACKER_CRAFTING_WRITS_TURNED_IN_SINCE_TODAY", "Crafting writs turned in since today's reset") -- cell tooltip | no limit | daily crafting writs count
ZO_CreateStringId("FURYSCHARACTERTRACKER_WRIT_3", " writ") -- fragment: detail list label joined as craft name .. this | ~half row | daily crafting writs
ZO_CreateStringId("FURYSCHARACTERTRACKER_WINDOWS_MOVED_BACK_TO_THE_MIDDLE", "Windows moved back to the middle of the screen.") -- chat line | no limit | window positions
ZO_CreateStringId("FURYSCHARACTERTRACKER_TURNED_ON", "Turned on: ") -- fragment: checkbox tooltip joined as this .. what the switch does | long, wraps | feature switches
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOTHING_OF_ITS_OWN_A_COLUMN", "Nothing of its own: a column shows while the tab it comes from is on.") -- settings tooltip text for the Overview tab switch | long, wraps | tracked tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLASS_SKILL_LINES_IN_USE_SUBCLASSING", "Class skill lines in use, subclassing.") -- settings tooltip text for the Class tab switch | long, wraps | tracked tabs, class skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_LINES_ONE_READER_SERVES_WEAPONS", "Skill lines. One reader serves Weapons, Armor, Guilds & AvA, World, Crafting and Skill points: it runs while any of them is on.") -- settings tooltip text for the Weapons tab switch | long, wraps | tracked tabs, skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_LINES_SHARED_WITH_WEAPONS_GUILDS", "Skill lines (shared with Weapons, Guilds & AvA, World, Crafting and Skill points).") -- settings tooltip text for the Armor tab switch | long, wraps | tracked tabs, skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_LINES_SHARED_WITH_WEAPONS_ARMOR", "Skill lines (shared with Weapons, Armor, World, Crafting and Skill points).") -- settings tooltip text for the Guilds & AvA tab switch | long, wraps | tracked tabs, skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_LINES_SHARED_AND_SCRIBING", "Skill lines (shared) and scribing.") -- settings tooltip text for the World tab switch | long, wraps | tracked tabs, skill lines and scribing
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_LINES_SHARED_THE_RESEARCH_COLUMN", "Skill lines (shared). The Research column needs the Research tab on.") -- settings tooltip text for the Crafting tab switch | long, wraps | tracked tabs, crafting skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_TRAITS_RESEARCH_SLOTS_AND_TIMERS_THE", "Traits, research slots and timers. The research alerts need it too.") -- settings tooltip text for the Research tab switch | long, wraps | tracked tabs, crafting research
ZO_CreateStringId("FURYSCHARACTERTRACKER_DAILY_WRITS_THE_RIDING_LESSON_AND", "Daily writs, the riding lesson, and the first random dungeon, battleground and Tales of Tribute match of the day. Free research slots need the Research tab on.") -- settings tooltip text for the Daily tab switch | long, wraps | tracked tabs, daily activities
ZO_CreateStringId("FURYSCHARACTERTRACKER_WEEKLY_LEADERBOARDS_AND_THE_CYRODIIL_REWARD", "Weekly leaderboards and the Cyrodiil reward tier.") -- settings tooltip text for the Weekly tab switch | long, wraps | tracked tabs, weekly leaderboards
ZO_CreateStringId("FURYSCHARACTERTRACKER_RECIPES_FURNISHING_PLANS_MOTIFS_SCRIBING_RIDING_2", "Recipes, furnishing plans, motifs, scribing, riding, companions, set items and outfit styles.") -- settings tooltip text for the Collections tab switch | long, wraps | tracked tabs, collections
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKYSHARDS_PUBLIC_DUNGEONS_ALLIANCE_WAR_RANK", "Skyshards, public dungeons, Alliance War rank and skill points (skill lines, shared).") -- settings tooltip text for the Skill points tab switch | long, wraps | tracked tabs, skill points
ZO_CreateStringId("FURYSCHARACTERTRACKER_GOLD_CURRENCIES_WRIT_VOUCHERS_BAG_SPACE", "Gold, currencies, writ vouchers, bag space and Champion Points.") -- settings tooltip text for the Wallet & CP tab switch | long, wraps | tracked tabs, currencies
ZO_CreateStringId("FURYSCHARACTERTRACKER_GAINS_OVER_7_AND_30_DAYS", "Gains over 7 and 30 days, for the parts still read.") -- settings tooltip text for the Progress tab switch | long, wraps | tracked tabs, progress history
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_SETS_EACH_CHARACTER_IS_WEARING", "The sets each character is wearing. Your picks and notes always stay.") -- settings tooltip text for the Sets tab switch | long, wraps | tracked tabs, gear sets
ZO_CreateStringId("FURYSCHARACTERTRACKER_TABS_TO_TRACK", "Tabs to track") -- LAM header (submenu box title) | one line, ~40 chars | tracked tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_THE_TABS_YOU_USE_A", "Pick the tabs you use. A tab turned off leaves the board, and what only it reads is not read.") -- LAM header tooltip | long, wraps | tracked tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_EACH_TAB_READS_ITS_OWN_PART", "Each tab reads its own part of your characters. A tab you turn off leaves the board at once. After a reload the addon stops reading that part: ") -- fragment: LAM description joined as this .. next id | long, wraps | tracked tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_NO_GAME_EVENTS_NO_TIMERS_WHAT", "no game events, no timers. What it read before is kept, so a tab you turn back on picks up where it left off. Every tab starts on.") -- fragment: LAM description, follows previous id after a colon | long, wraps | tracked tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_TURN_ALL_ON", "Turn all on") -- LAM button half width (tabs and characters) | ~14 chars, cut off | tracked tabs and characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERY_TAB_ON_THE_BOARD_AND", "Every tab on the board, and everything read.") -- LAM button tooltip | long, wraps | tracked tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_TURN_ALL_OFF", "Turn all off") -- LAM button half width (tabs and characters) | ~14 chars, cut off | tracked tabs and characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERY_TAB_OFF_SO_YOU_CAN", "Every tab off, so you can turn on only the few you want.\nWith every tab off the board keeps Overview.") -- LAM button tooltip | long, wraps | tracked tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_READS", "Reads: ") -- fragment: checkbox tooltip joined as this .. what the tab reads .. next id | long, wraps | tracked tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_TURNED_OFF_THE_TAB_LEAVES_THE", "\nTurned off: the tab leaves the board, and after a reload what only it reads is not read.") -- fragment: checkbox tooltip end, starts with a new line | long, wraps | tracked tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_CHARACTERS_TO_TRACK", "Characters to track") -- LAM header (submenu box title) | one line, ~40 chars | tracked characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_THE_CHARACTERS_ON_THE_BOARD", "Pick the characters on the board, on every account on this PC. One turned off is not read when you log in on it.") -- LAM header tooltip | long, wraps | tracked characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERY_CHARACTER_ON_EVERY_ACCOUNT_THAT", "Every character on every account that plays on this PC, under its account. One you turn off leaves the board, and the addon reads nothing when you log in on it ") -- fragment: LAM description joined as this .. next 2 ids | long, wraps | tracked characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_FROM_THE_NEXT_RELOAD_IF_YOU", "(from the next reload if you are on it now). What it read before is kept. Right-click > Remove on the board turns a character off too. Every character starts on.\n") -- fragment: LAM description middle part, follows log in on it  | long, wraps | tracked characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_ANOTHER_ACCOUNT_S_LIST_IS_THE", "Another account's list is the one it saved at its last logout; your choice for it is saved when you log out or reload here, and counts when that account logs in.") -- fragment: LAM description last part | long, wraps | tracked characters on other accounts
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERY_CHARACTER_ON_EVERY_ACCOUNT_ON", "Every character on every account on the board and read at login.") -- LAM button tooltip | long, wraps | tracked characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERY_CHARACTER_ON_EVERY_ACCOUNT_OFF", "Every character on every account off, so you can turn on only the few you want.") -- LAM button tooltip | long, wraps | tracked characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_THIS_ACCOUNT_2", "  (this account)") -- fragment: LAM sub header joined as account name .. this | one line, ~40 chars | tracked characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_YOU_ARE_ON_THIS_CHARACTER_NOW", "\nYou are on this character now.") -- fragment: checkbox tooltip line | long, wraps | tracked characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_LEVEL_6", "Level %d %s.") -- checkbox tooltip line, %d = level, %s = class name | long, wraps | tracked characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_TURNED_OFF_NOT_ON_THE_BOARD", "\nTurned off: not on the board, and not read when you log in on it.") -- fragment: checkbox tooltip end, starts with a new line | long, wraps | tracked characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_RELOAD_NOW", "Reload now?") -- confirm dialog title | one line, ~30 chars | UI reload
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_BOARD_ALREADY_SHOWS_ONLY_THE", "The board already shows only the tabs and characters you picked.\n\nA reload stops reading what you turned off and starts reading what you turned on. You can also leave it for your next login.") -- confirm dialog text | long, wraps | UI reload after settings change
ZO_CreateStringId("FURYSCHARACTERTRACKER_RELOAD_NOW_2", "Reload now") -- confirm dialog button | ~20 chars | UI reload
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERY_CHARACTER_ON_ONE_BOARD_FCT", "Every character on one board. /fct opens it. New here? Start here walks you through the first setup, one step at a time. ") -- fragment: LAM description at top of settings, joined as this .. next id | long, wraps | addon intro
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERYTHING_BELOW_STARTS_TURNED_OFF_ON", "Everything below starts turned off on a new install. Each feature sits in its own box: click a box to open it.") -- fragment: LAM description at top of settings | long, wraps | addon intro
ZO_CreateStringId("FURYSCHARACTERTRACKER_A_SHORT_GUIDE_THROUGH_THE_FIRST", "A short guide through the first setup: the alerts, what happens at login and the Windows tools.\n(also /fct start)") -- LAM button tooltip | long, wraps | first setup guide
ZO_CreateStringId("FURYSCHARACTERTRACKER_OPEN_THE_BOARD", "Open the board") -- LAM button in guide and settings (full and half width) | half ~14 chars, cut off | open character board
ZO_CreateStringId("FURYSCHARACTERTRACKER_OPENS_THE_CHARACTER_BOARD_ALSO_FCT", "Opens the character board.\n(also /fct, or a key you bind)") -- LAM button tooltip | long, wraps | open character board
ZO_CreateStringId("FURYSCHARACTERTRACKER_ALERTS_WHILE_YOU_PLAY", "Alerts while you play") -- guide page title and LAM header | one line, ~40 chars | chat alerts
ZO_CreateStringId("FURYSCHARACTERTRACKER_CHAT_LINES_WHEN_RESEARCH_FINISHES_OR", "Chat lines when research finishes or a riding lesson is ready, and the summary at login.") -- LAM header tooltip | long, wraps | chat alerts for research and riding
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_RESEARCH_AND_RIDING_LINES_WHILE", "The research and riding lines, while you play and at login.") -- chat lines dropdown tooltip (guess) | long, wraps | chat alerts for research and riding
ZO_CreateStringId("FURYSCHARACTERTRACKER_BOARD", "Board") -- LAM header (submenu box title) | one line, ~40 chars | character board window
ZO_CreateStringId("FURYSCHARACTERTRACKER_OPENING_THE_BOARD_AT_LOGIN_AND", "Opening the board at login and window positions.") -- LAM header tooltip | long, wraps | character board window
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESET_WINDOW_POSITIONS", "Reset window positions") -- LAM button half width | ~14 chars, cut off | window positions
ZO_CreateStringId("FURYSCHARACTERTRACKER_MOVES_EVERY_WINDOW_OF_THE_ADDON", "Moves every window of the addon back to the middle of the screen.") -- LAM button tooltip | long, wraps | window positions
ZO_CreateStringId("FURYSCHARACTERTRACKER_KEY_BINDINGS_FOR_THE_BOARD_THE", "Key bindings for the board, the brag card and research timers: Controls > Fury's Addons > Fury's Character Tracker.") -- LAM description | long, wraps | key bindings
ZO_CreateStringId("FURYSCHARACTERTRACKER_WINDOWS_TOOLS", "Windows tools") -- LAM header (submenu box title) | one line, ~40 chars | Windows tools (offline viewer, Excel export)
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_OFFLINE_VIEWER_AND_THE_EXPORT", "The offline viewer and the export to Excel, a separate free download.") -- LAM header tooltip | long, wraps | Windows tools (offline viewer, Excel export)
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_OFFLINE_VIEWER_AND_THE_EXCEL", "The offline viewer and the Excel export run outside the game, so ESOUI's rules keep them out of the addon download. ") -- fragment: LAM description joined as this .. next id | long, wraps | Windows tools download
ZO_CreateStringId("FURYSCHARACTERTRACKER_THEY_RE_A_SEPARATE_FREE_ZIP", "They're a separate free zip: unzip it into any folder, for example Documents\\Elder Scrolls Online.") -- fragment: LAM description, follows previous id | long, wraps | Windows tools download
ZO_CreateStringId("FURYSCHARACTERTRACKER_GET_THE_WINDOWS_TOOLS", "Get the Windows tools") -- LAM button in guide and settings | ~30 chars, cut off | Windows tools download
ZO_CreateStringId("FURYSCHARACTERTRACKER_OPENS_THE_DOWNLOAD_PAGE_ON_GITHUB", "Opens the download page on GitHub in your browser. The game asks before it opens.") -- LAM button tooltip | long, wraps | Windows tools download
ZO_CreateStringId("FURYSCHARACTERTRACKER_EXPORT_TO_EXCEL_WINDOWS", "Export to Excel (Windows)") -- LAM sub header | one line, ~40 chars | Excel export
ZO_CreateStringId("FURYSCHARACTERTRACKER_NEEDS_THE_WINDOWS_TOOLS_BUTTON_ABOVE", "Needs the Windows tools (button above). The easy way: open the offline viewer and click Save for Excel there. Nothing to set up, no reload. ") -- fragment: LAM description joined as this .. next 2 ids (Save for Excel stays English) | long | Excel export
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_OTHER_WAY_DOUBLE_CLICK_TURN", "The other way: double-click Turn On Auto Export.cmd in the Windows tools folder once (a file there, not a setting here). It starts a small helper, and after that Export to Excel here or on the board saves ") -- fragment: LAM description middle, ends mid sentence before the file name | long, wraps | Excel export
ZO_CreateStringId("FURYSCHARACTERTRACKER_ESO_CHARACTERS_CSV_IN_DOCUMENTS_ELDER", "ESO Characters.csv in Documents\\Elder Scrolls Online a few seconds after the UI reloads.") -- fragment: LAM description end, completes the previous sentence | long, wraps | Excel export
ZO_CreateStringId("FURYSCHARACTERTRACKER_EXPORT_TO_EXCEL_NOW", "Export to Excel now") -- LAM button full width | ~30 chars, cut off | Excel export
ZO_CreateStringId("FURYSCHARACTERTRACKER_SAVES_THE_BOARD_FOR_THE_WINDOWS", "Saves the board for the Windows tools and reloads the UI. It asks first, and you can cancel.") -- LAM button tooltip | long, wraps | Excel export
ZO_CreateStringId("FURYSCHARACTERTRACKER_OFFLINE_VIEWER_WINDOWS", "Offline viewer (Windows)") -- LAM sub header | one line, ~40 chars | offline viewer
ZO_CreateStringId("FURYSCHARACTERTRACKER_OPEN_OFFLINE_VIEWER_CMD_IN_THE", "Open Offline Viewer.cmd in the Windows tools shows everything saved, for every account and megaserver on this PC, in your browser with no game running. ") -- fragment: LAM description joined as this .. next id | long, wraps | offline viewer
ZO_CreateStringId("FURYSCHARACTERTRACKER_IT_HAS_ITS_OWN_START_HERE", "It has its own Start here page and a Save for Excel button. The game saves when you log out or /reloadui; run it again to see new data.") -- fragment: LAM description after previous id (viewer names stay English) | long, wraps | offline viewer
ZO_CreateStringId("FURYSCHARACTERTRACKER_COMMAND_CENTER_TILES", "Command Center tiles") -- LAM header (submenu box title) | one line, ~40 chars | Command Center tiles
ZO_CreateStringId("FURYSCHARACTERTRACKER_THIS_ADDON_S_TILES_ON_THE", "This addon's tiles on the Command Center.") -- LAM header tooltip | long, wraps | Command Center tiles
ZO_CreateStringId("FURYSCHARACTERTRACKER_THIS_ADDON_S_TILES_ON_THE_2", "This addon's tiles on the Command Center strip show what is waiting on your characters. Turn each one on or off in Command Center settings (/fury settings), in the Fury's Character Tracker box under Tiles.") -- LAM description | long, wraps | Command Center tiles
ZO_CreateStringId("FURYSCHARACTERTRACKER_SELECT_ALL", "Select all") -- button in text window (LibFury, width 150 px) | ~150 px, font shrinks to 13 | copy text
ZO_CreateStringId("FURYSCHARACTERTRACKER_SELECTS_ALL_THE_TEXT_THEN_PRESS", "Selects all the text. Then press Ctrl+C to copy it.") -- button tooltip | no limit | copy text
ZO_CreateStringId("FURYSCHARACTERTRACKER_SAVE_NOTE", "Save note") -- button in text window (LibFury, width 150 px) | ~150 px, font shrinks to 13 | character note
ZO_CreateStringId("FURYSCHARACTERTRACKER_SAVES_THE_NOTE_AND_CLOSES_THIS", "Saves the note and closes this window.") -- button tooltip | no limit | character note
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLEAR_NOTE", "Clear note") -- button in text window (LibFury, width 150 px) | ~150 px, font shrinks to 13 | character note
ZO_CreateStringId("FURYSCHARACTERTRACKER_REMOVES_THIS_CHARACTER_S_NOTE", "Removes this character's note.") -- button tooltip | no limit | character note
ZO_CreateStringId("FURYSCHARACTERTRACKER_PRESS_CTRL_C_TO_COPY_THEN_2", "Press Ctrl+C to copy, then paste.") -- text window hint line | ~one line, wraps | copy text for Discord
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOTE_FOR", "Note for ") -- fragment: text window title joined as this .. character name | ~30 chars | character note
ZO_CreateStringId("FURYSCHARACTERTRACKER_ANYTHING_YOU_WANT_TO_REMEMBER_ABOUT", "Anything you want to remember about this character, up to %d letters. It shows on the Roles & gear tab and when you hover the name.") -- text window hint, %d = max letters | ~2 lines, wraps | character note
ZO_CreateStringId("FURYSCHARACTERTRACKER_CRAFT", "Craft") -- column header in Research timers list | tight, ~8 chars | crafting research
ZO_CreateStringId("FURYSCHARACTERTRACKER_ITEM_2", "Item") -- column header in Research timers list | tight, ~10 chars | crafting research, researched item
ZO_CreateStringId("FURYSCHARACTERTRACKER_TRAIT_2", "Trait") -- column header in Research timers list | tight, ~10 chars | crafting research, item trait
ZO_CreateStringId("FURYSCHARACTERTRACKER_TIME_LEFT", "Time left") -- column header in Research timers list | tight, ~10 chars | crafting research time
ZO_CreateStringId("FURYSCHARACTERTRACKER_FINISHES", "Finishes") -- column header in Research timers list (finish clock time) | tight, ~10 chars | crafting research time
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLICK_TO_SORT_BY_THIS_COLUMN_2", "Click to sort by this column. Click again to turn the order around; a third click goes back to what needs you first.") -- column header tooltip | no limit | list sorting
ZO_CreateStringId("FURYSCHARACTERTRACKER_TYPE_PART_OF_A_CHARACTER_CRAFT", "Type part of a character, craft, item or trait to show only those lines.") -- search box tooltip | no limit | Research timers filter
ZO_CreateStringId("FURYSCHARACTERTRACKER_AMBER_NEEDS_YOU_DONE_OR_IDLE", "|cFFC857Amber|r needs you (done or idle)  ·  white researching  ·  updates every 30 seconds  ·  /fct timers") -- legend line under the Research timers list | one line, ~90 chars | crafting research timers
ZO_CreateStringId("FURYSCHARACTERTRACKER_NOTHING_FITS_THE_SEARCH", "Nothing fits the search.") -- summary line under the Research timers list | one line | search filter
ZO_CreateStringId("FURYSCHARACTERTRACKER_THIS_GUIDE_TAKES_ABOUT_TWO_MINUTES", "This guide takes about two minutes. You can go Back, Next or Skip at any time. Every switch here is the real one, and every one is also in Character Tracker settings.") -- guide note text (first page) | long, wraps | setup guide
ZO_CreateStringId("FURYSCHARACTERTRACKER_HALFWAY_THERE_EVERYTHING_FROM_HERE_ON", "Halfway there. Everything from here on is extra: the board already works.") -- guide note text (middle page) | long, wraps | setup guide
ZO_CreateStringId("FURYSCHARACTERTRACKER_THAT_S_THE_WHOLE_TOUR_EVERYTHING", "That's the whole tour. Everything you saw is also in Character Tracker settings, each feature in its own box.") -- guide note text (last page) | long, wraps | setup guide
ZO_CreateStringId("FURYSCHARACTERTRACKER_WELCOME_TO_FURY_S_CHARACTER_TRACKER", "Welcome to Fury's Character Tracker") -- guide page title | one line, ~40 chars | setup guide welcome
ZO_CreateStringId("FURYSCHARACTERTRACKER_THIS_ADDON_PUTS_EVERY_CHARACTER_YOU", "This addon puts every character you own on one big board. You can see who still has writs to do, whose research is done, who is rich, and much more, without logging in on each one.") -- guide intro text | long, wraps | setup guide
ZO_CreateStringId("FURYSCHARACTERTRACKER_HERE_IS_THE_WHOLE_IDEA_IN", "Here is the whole idea in three steps:") -- guide text line | no limit | setup guide
ZO_CreateStringId("FURYSCHARACTERTRACKER_N1_LOG_IN_ON_EACH_OF", "1. Log in on each of your characters once. A few seconds is enough. The addon reads it by itself.") -- guide step line | no limit | setup guide
ZO_CreateStringId("FURYSCHARACTERTRACKER_N2_TYPE_FCT_IN_CHAT_AND", "2. Type /fct in chat and press Enter. The board opens.") -- guide step line | no limit | setup guide, slash command
ZO_CreateStringId("FURYSCHARACTERTRACKER_N3_LOOK_AT_THE_BOARD_ANY", "3. Look at the board any time you want to know what your characters are up to.") -- guide step line | no limit | setup guide
ZO_CreateStringId("FURYSCHARACTERTRACKER_THAT_S_IT_YOU_NEVER_HAVE", "That's it. You never have to type anything in. The addon keeps the board up to date while you play.") -- guide text line | no limit | setup guide
ZO_CreateStringId("FURYSCHARACTERTRACKER_HOW_TO_OPEN_THE_BOARD", "How to open the board") -- guide page title | one line, ~40 chars | open the board
ZO_CreateStringId("FURYSCHARACTERTRACKER_THERE_ARE_THREE_WAYS_TO_OPEN", "There are three ways to open the board. Pick the one you like.") -- guide intro text | long, wraps | open the board
ZO_CreateStringId("FURYSCHARACTERTRACKER_N1_TYPE_FCT_IN_CHAT_AND", "1. Type /fct in chat and press Enter.") -- guide step line | no limit | open the board, slash command
ZO_CreateStringId("FURYSCHARACTERTRACKER_N2_SET_A_KEY_PRESS_ESC", "2. Set a key: press Esc, click Controls, then click Fury's Addons. Under Fury's Character Tracker, click the empty box next to the board and press the key you want.") -- guide step line | no limit | key bindings (Controls menu)
ZO_CreateStringId("FURYSCHARACTERTRACKER_N3_CLICK_THE_BUTTON_BELOW_TRY", "3. Click the button below. Try it now. The board opens next to this guide. Close it with the X in its corner to come back here.") -- guide step line | no limit | open the board
ZO_CreateStringId("FURYSCHARACTERTRACKER_OPENS_THE_CHARACTER_BOARD_NEXT_TO", "Opens the character board next to this guide.\n(also /fct)") -- LAM button tooltip | long, wraps | open the board
ZO_CreateStringId("FURYSCHARACTERTRACKER_HOW_TO_READ_THE_BOARD", "How to read the board") -- guide page title | one line, ~40 chars | reading the board
ZO_CreateStringId("FURYSCHARACTERTRACKER_EACH_ROW_IS_ONE_CHARACTER_EACH", "Each row is one character. Each tab at the top is a different subject, like Crafting or Wallet. Here is what the colors mean.") -- guide intro text | long, wraps | reading the board, tab names
ZO_CreateStringId("FURYSCHARACTERTRACKER_N1_A_VIOLET_TILE_MEANS_IT", "1. A violet tile means it's maxed. Nothing more to do there.") -- guide step line | no limit | board colors
ZO_CreateStringId("FURYSCHARACTERTRACKER_N2_A_BAR_BEHIND_A_NUMBER", "2. A bar behind a number shows how far along it is. A long bar means almost done.") -- guide step line | no limit | board progress bars
ZO_CreateStringId("FURYSCHARACTERTRACKER_N3_A_DIM_DASH_MEANS_NOT", "3. A dim dash means not started yet.") -- guide step line | no limit | board colors
ZO_CreateStringId("FURYSCHARACTERTRACKER_N4_BLUE_MEANS_SOMETHING_YOU_PICKED", "4. Blue means something you picked yourself, like a role.") -- guide step line | no limit | board colors
ZO_CreateStringId("FURYSCHARACTERTRACKER_N5_AMBER_MEANS_SOMETHING_IS_WAITING", "5. Amber means something is waiting on you, like research that has finished.") -- guide step line | no limit | board colors
ZO_CreateStringId("FURYSCHARACTERTRACKER_STUCK_ON_WHAT_SOMETHING_MEANS_REST", "Stuck on what something means? Rest your mouse on it. A little box pops up and explains it.") -- guide text line | no limit | tooltips
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLICK_A_COLUMN_TITLE_TO_SORT", "Click a column title to sort by it. Click a character's name to see everything saved about it. Right-click a row for more options.") -- guide text line | no limit | sorting and context menu
ZO_CreateStringId("FURYSCHARACTERTRACKER_DIM_ROWS_AT_THE_BOTTOM_ARE", "Dim rows at the bottom are characters the addon has not read yet. Log in on them once and they light up.") -- guide text line | no limit | characters not scanned yet
ZO_CreateStringId("FURYSCHARACTERTRACKER_WHAT_EACH_TAB_SHOWS", "What each tab shows") -- guide page title | one line, ~40 chars | board tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_YOU_DON_T_NEED_TO_LEARN", "You don't need to learn them all today. Here is one line on each, so you know where to look.") -- guide intro text | long, wraps | board tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_OVERVIEW_THE_QUICK_LOOK_HOW_MANY", "Overview: the quick look. How many skill lines each character has maxed.") -- guide text line, starts with tab name | no limit | Overview tab
ZO_CreateStringId("FURYSCHARACTERTRACKER_CLASS_LEVEL_RACE_AND_THE_CLASS", "Class: level, race, and the class skill lines each character uses.") -- guide text line, starts with tab name | no limit | Class tab
ZO_CreateStringId("FURYSCHARACTERTRACKER_WEAPONS_ARMOR_GUILDS_AVA_WORLD_CRAFTING_2", "Weapons, Armor, Guilds & AvA, World, Crafting: how far each skill line is.") -- guide text line, starts with tab names | no limit | skill line tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCH_CRAFTING_TRAITS_KNOWN_AND_HOW", "Research: crafting traits known, and how long until research finishes.") -- guide text line, starts with tab name | no limit | Research tab, crafting traits
ZO_CreateStringId("FURYSCHARACTERTRACKER_DAILY_WHAT_EACH_CHARACTER_CAN_STILL_2", "Daily: what each character can still do today, like writs and the riding lesson.") -- guide text line, starts with tab name | no limit | Daily tab
ZO_CreateStringId("FURYSCHARACTERTRACKER_WEEKLY_WHO_RAN_THIS_WEEK_S", "Weekly: who ran this week's trial and arena, and your scores.") -- guide text line, starts with tab name | no limit | Weekly tab, trial and arena
ZO_CreateStringId("FURYSCHARACTERTRACKER_COLLECTIONS_RECIPES_MOTIFS_COMPANIONS_AND_TIME", "Collections: recipes, motifs, companions, and time played.") -- guide text line, starts with tab name | no limit | Collections tab
ZO_CreateStringId("FURYSCHARACTERTRACKER_SKILL_POINTS_WHERE_THE_SKILL_POINTS", "Skill points: where the skill points you haven't earned yet are hiding.") -- guide text line, starts with tab name | no limit | Skill points tab
ZO_CreateStringId("FURYSCHARACTERTRACKER_WALLET_CP_GOLD_OTHER_MONEY_BAG", "Wallet & CP: gold, other money, bag space and champion points.") -- guide text line, starts with tab name | no limit | Wallet & CP tab
ZO_CreateStringId("FURYSCHARACTERTRACKER_ROLES_GEAR_YOUR_OWN_NOTES_ON", "Roles & gear: your own notes on each character, and the sets it wears.") -- guide text line, starts with tab name | no limit | Roles & gear tab
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_ADDON_CAN_TELL_YOU_IN", "The addon can tell you in chat when something is ready on any of your characters, even ones on your other accounts on this PC. Click a switch to turn it on. Click it again to turn it off.") -- guide intro text | long, wraps | chat alerts
ZO_CreateStringId("FURYSCHARACTERTRACKER_CHAT_LINES_PICK_NONE_IF_YOU", "Chat lines: pick None if you only want to see things on the board and nothing in chat.") -- guide description | long, wraps | chat alerts
ZO_CreateStringId("FURYSCHARACTERTRACKER_WHEN_YOU_LOG_IN", "When you log in") -- guide page title | one line, ~40 chars | login options
ZO_CreateStringId("FURYSCHARACTERTRACKER_TWO_THINGS_THE_ADDON_CAN_DO", "Two things the addon can do each time you log in. Both are your choice.") -- guide intro text | long, wraps | login options
ZO_CreateStringId("FURYSCHARACTERTRACKER_ONE_CHAT_LINE_WITH_EVERYTHING_THAT", "One chat line with everything that finished while you were away. Handy when you play a lot of characters.") -- guide description | long, wraps | login summary chat line
ZO_CreateStringId("FURYSCHARACTERTRACKER_THE_BOARD_POPS_UP_BY_ITSELF", "The board pops up by itself every time you log in. Some people love it, some find it in the way.") -- guide description | long, wraps | open board at login
ZO_CreateStringId("FURYSCHARACTERTRACKER_FUN_EXTRAS_TO_TRY", "Fun extras to try") -- guide page title | one line, ~40 chars | board extras
ZO_CreateStringId("FURYSCHARACTERTRACKER_UNDER_THE_BOARD_ARE_A_FEW", "Under the board are a few buttons. Here are the best ones. Click a button to try it now.") -- guide intro text | long, wraps | board extras buttons
ZO_CreateStringId("FURYSCHARACTERTRACKER_RESEARCH_TIMERS_EVERY_RESEARCH_IN_PROGRESS", "Research timers: every research in progress on every character, soonest first.") -- guide description | long, wraps | Research timers window
ZO_CreateStringId("FURYSCHARACTERTRACKER_SHOW_RESEARCH_TIMERS", "Show research timers") -- LAM button in guide | ~30 chars, cut off | Research timers window
ZO_CreateStringId("FURYSCHARACTERTRACKER_OPENS_THE_RESEARCH_TIMERS_WINDOW_ALSO", "Opens the research timers window.\n(also /fct timers, or a key you bind)") -- tooltip: Show research timers button, setup guide | long, wraps | research timers, slash command
ZO_CreateStringId("FURYSCHARACTERTRACKER_BRAG_CARD_YOUR_BEST_NUMBERS_ON", "Brag card: your best numbers on one screen, made for a screenshot. Show your friends.") -- text in setup guide (board tools step) | long, wraps | brag card summary screen
ZO_CreateStringId("FURYSCHARACTERTRACKER_SHOW_THE_BRAG_CARD", "Show the brag card") -- button in the setup guide, full width | ~30 chars, cut off if longer | brag card summary screen
ZO_CreateStringId("FURYSCHARACTERTRACKER_OPENS_THE_BRAG_CARD_ALSO_FCT", "Opens the brag card.\n(also /fct brag, or a key you bind)") -- tooltip: Show the brag card button, setup guide | long, wraps | brag card, slash command
ZO_CreateStringId("FURYSCHARACTERTRACKER_COPY_FOR_DISCORD_UNDER_THE_BOARD", "Copy for Discord (under the board): the tab you are looking at as text. It opens already selected. Press Ctrl+C, then paste it anywhere.") -- text in setup guide (board tools step) | long, wraps | copy board tab as text for Discord
ZO_CreateStringId("FURYSCHARACTERTRACKER_OTHER_ACCOUNTS_THE_BUTTON_AT_THE", "Other accounts: the button at the top right of the board picks which account and server you are looking at.") -- text in setup guide (board tools step) | long, wraps | account and server picker on the board
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_WHAT_TO_TRACK_OPTIONAL", "Pick what to track (optional)") -- step title in the setup guide window | one line, ~40 chars | choose tracked tabs and characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_DON_T_WANT_EVERY_TAB_OR", "Don't want every tab, or every character? You can turn some off. A tab or character that is off is not read at all, so the addon does even less work.") -- step intro text in the setup guide | long, wraps | turn off tabs or characters to track
ZO_CreateStringId("FURYSCHARACTERTRACKER_N1_OPEN_CHARACTER_TRACKER_SETTINGS_BUTTON", "1. Open Character Tracker settings (button on the last step, or /fct settings).") -- step line in setup guide | long, wraps | open addon settings
ZO_CreateStringId("FURYSCHARACTERTRACKER_N2_CLICK_THE_TABS_TO_TRACK", "2. Click the Tabs to track box. Untick the tabs you don't use.") -- step line in setup guide; Tabs to track = settings name | long, wraps | tracked tabs
ZO_CreateStringId("FURYSCHARACTERTRACKER_N3_CLICK_THE_CHARACTERS_TO_TRACK", "3. Click the Characters to track box. Untick the characters you don't want on the board.") -- step line in setup guide; Characters to track = settings name | long, wraps | tracked characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_EVERYTHING_STARTS_ON_SO_YOU_ONLY", "Everything starts on, so you only need this if you want less.") -- line in setup guide, after the numbered steps | long, wraps | tracked tabs and characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_WINDOWS_TOOLS_OPTIONAL", "Windows tools (optional)") -- step title in the setup guide window | one line, ~40 chars | separate Windows PC tools download
ZO_CreateStringId("FURYSCHARACTERTRACKER_WANT_TO_SEE_YOUR_BOARD_WITH", "Want to see your board with the game closed, or put it in Excel? That's what the Windows tools are for. They run outside the game, so they are a separate free download. You don't need them to use the board.") -- step intro text in the setup guide | long, wraps | offline viewer and Excel export tools
ZO_CreateStringId("FURYSCHARACTERTRACKER_N1_DOWNLOAD_THE_ZIP_AND_UNZIP", "1. Download the zip and unzip it into any folder, for example Documents\\Elder Scrolls Online.") -- step line in setup guide; folder path stays English | long, wraps | installing the Windows tools
ZO_CreateStringId("FURYSCHARACTERTRACKER_N2_DOUBLE_CLICK_OPEN_OFFLINE_VIEWER", "2. Double-click Open Offline Viewer.cmd. Your board opens in your web browser.") -- step line in setup guide; file name stays English | long, wraps | offline board viewer in a web browser
ZO_CreateStringId("FURYSCHARACTERTRACKER_N3_IN_THE_VIEWER_CLICK_SAVE", "3. In the viewer, click Save for Excel to make a file Excel can open.") -- step line in setup guide; Save for Excel is an English button, viewer | long, wraps | Excel export
ZO_CreateStringId("FURYSCHARACTERTRACKER_YOU_TURNED_NO_EXTRAS_ON_AND", "You turned no extras on, and that's fine: the board works without them. Click Back if you want an alert after all.") -- last-step summary in setup guide, no alerts picked | long, wraps | optional alerts
ZO_CreateStringId("FURYSCHARACTERTRACKER_YOU_TURNED_ON_OF_NOTHING_HERE", "You turned on %d of %d: %s. Nothing here needs a reload.") -- last-step summary in setup guide; %d of %d, then list of extras | long, wraps | optional alerts
ZO_CreateStringId("FURYSCHARACTERTRACKER_YOU_RE_ALL_SET", "You're all set") -- title of the last step in the setup guide window | one line, ~40 chars | setup finished
ZO_CreateStringId("FURYSCHARACTERTRACKER_NEXT_LOG_IN_ON_EACH_OF", "Next: log in on each of your characters once, then type /fct to see them all.") -- last-step text in setup guide | long, wraps | first data read per character
ZO_CreateStringId("FURYSCHARACTERTRACKER_OPEN_SETTINGS", "Open settings") -- last-step button in setup guide, half width | tight, ~14 chars, cut off if longer | open addon settings
ZO_CreateStringId("FURYSCHARACTERTRACKER_OPENS_CHARACTER_TRACKER_SETTINGS_WHERE_EVERY", "Opens Character Tracker settings, where every feature has its own box with all its details.\n(also /fct settings)") -- tooltip: Open settings button, setup guide | long, wraps | addon settings, slash command
ZO_CreateStringId("FURYSCHARACTERTRACKER_ONE_PAGE_ON_READING_THE_BOARD", "One page on reading the board: the colors, what each tab is for, and more.\n(also /fct guide)") -- tooltip: How the board works button, setup guide | long, wraps | board help page, slash command
ZO_CreateStringId("FURYSCHARACTERTRACKER_WANT_THIS_GUIDE_AGAIN_LATER_CLICK", "Want this guide again later? Click Start here in the board's title bar, or type /fct start.") -- last-step text in setup guide; Start here = title bar button | long, wraps | reopen the guide
ZO_CreateStringId("FURYSCHARACTERTRACKER_FURY_S_CHARACTER_TRACKER_START_HERE", "Fury's Character Tracker: Start here") -- title bar of the setup guide window | one line, ~45 chars | setup walkthrough
ZO_CreateStringId("FURYSCHARACTERTRACKER_YOU", "  (you)") -- fragment: added after your own account name in the account drop-down | short | account picker
ZO_CreateStringId("FURYSCHARACTERTRACKER_NONE", "(none)") -- right-click menu item, empty choice for a manual field | short, ~20 chars | character roster fields
ZO_CreateStringId("FURYSCHARACTERTRACKER_DETAILS_FOR", "Details for ") -- fragment: right-click menu on a character row, joined as X .. name | ~30 chars plus name | character roster
ZO_CreateStringId("FURYSCHARACTERTRACKER_EDIT_THE_NOTE", "Edit the note") -- right-click menu item on a character row | ~25 chars | character notes
ZO_CreateStringId("FURYSCHARACTERTRACKER_WRITE_A_NOTE", "Write a note") -- right-click menu item on a character row | ~25 chars | character notes
ZO_CreateStringId("FURYSCHARACTERTRACKER_COPY", "Copy ") -- fragment: right-click menu, joined as X .. name .. Y (Y = for Discord) | ~30 chars total | Discord copy text
ZO_CreateStringId("FURYSCHARACTERTRACKER_FOR_DISCORD", " for Discord") -- fragment: right-click menu, joined as X .. name .. Y (X = Copy) | ~30 chars total | Discord copy text
ZO_CreateStringId("FURYSCHARACTERTRACKER_MOVE_UP", "Move up") -- right-click menu item on a character row, moves it one row up | ~25 chars | board row order
ZO_CreateStringId("FURYSCHARACTERTRACKER_MOVE_DOWN", "Move down") -- right-click menu item on a character row, moves it one row down | ~25 chars | board row order
ZO_CreateStringId("FURYSCHARACTERTRACKER_MOVE_TO_THE_TOP", "Move to the top") -- right-click menu item on a character row | ~25 chars | board row order
ZO_CreateStringId("FURYSCHARACTERTRACKER_MOVE_TO_THE_BOTTOM", "Move to the bottom") -- right-click menu item on a character row | ~25 chars | board row order
ZO_CreateStringId("FURYSCHARACTERTRACKER_REMOVE", "Remove ") -- fragment: right-click menu, joined as X .. name .. Y (Y = from the board) | ~35 chars total | hide from board
ZO_CreateStringId("FURYSCHARACTERTRACKER_FROM_THE_BOARD", " from the board") -- fragment: right-click menu, joined as X .. name .. Y (X = Remove) | ~35 chars total | hide from board
ZO_CreateStringId("FURYSCHARACTERTRACKER_TURNED_OFF_IT_LEFT_THE_BOARD", "Turned %s off: it left the board and is not read when you log in on it. Character Tracker settings > Characters to track turns it back on.") -- chat line after removing a character, %s = character name | no limit | tracked characters
ZO_CreateStringId("FURYSCHARACTERTRACKER_ACCOUNT_2", "Account: ") -- prefix on the account drop-down button, board top right | tight, ~10 chars | account and server picker

-- Plural words (the code used to add an "s")
ZO_CreateStringId("FURYSCHARACTERTRACKER_PLURAL_LINES", "lines") -- plural noun in a count (2 lines) | short | class skill lines
ZO_CreateStringId("FURYSCHARACTERTRACKER_PLURAL_DAYS", "days") -- count word, plural: shown as N days | short | progress history

-- Your picks on screen: role, gear, planned race (the saved data and the Excel export keep the English words)
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_TANK", "Tank") -- pick value in the Role column and its right-click menu | tight, ~14 chars | group roles
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_HEALER", "Healer") -- pick value in the Role column and its right-click menu | tight, ~14 chars | group roles
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_DPS", "DPS") -- pick value in the Role column and its right-click menu | tight, ~14 chars | group roles
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_TANK_DPS", "Tank/DPS") -- pick value in the Role column and its right-click menu | tight, ~14 chars | group roles
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_TANK_HEALER", "Tank/Healer") -- pick value in the Role column and its right-click menu | tight, ~14 chars | group roles
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_DPS_HEALER", "DPS/Healer") -- pick value in the Role column and its right-click menu | tight, ~14 chars | group roles
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_TANK_HEALER_DPS", "Tank/Healer/DPS") -- pick value in the Role column and its right-click menu | tight, ~14 chars | group roles
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_TRIAL_SET", "Trial set") -- pick value in the Gear column and its right-click menu | tight, ~14 chars | gear sets
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_CRAFTED_SET", "Crafted set") -- pick value in the Gear column and its right-click menu | tight, ~14 chars | gear sets
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_OVERLAND_SET", "Overland set") -- pick value in the Gear column and its right-click menu | tight, ~14 chars | gear sets
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_MIXED", "Mixed") -- pick value in the Gear column and its right-click menu | tight, ~14 chars | gear sets
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_NONE", "None") -- pick value in the Gear column and its right-click menu | tight, ~14 chars | gear sets
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_ALTMER", "Altmer") -- pick value in the Race column and its menu | tight, ~12 chars | character races
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_ARGONIAN", "Argonian") -- pick value in the Race column and its menu | tight, ~12 chars | character races
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_BOSMER", "Bosmer") -- pick value in the Race column and its menu | tight, ~12 chars | character races
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_BRETON", "Breton") -- pick value in the Race column and its menu | tight, ~12 chars | character races
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_DARK_ELF", "Dark Elf") -- pick value in the Race column and its menu | tight, ~12 chars | character races
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_IMPERIAL", "Imperial") -- pick value in the Race column and its menu | tight, ~12 chars | character races
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_KHAJIIT", "Khajiit") -- pick value in the Race column and its menu | tight, ~12 chars | character races
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_NORD", "Nord") -- pick value in the Race column and its menu | tight, ~12 chars | character races
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_ORC", "Orc") -- pick value in the Race column and its menu | tight, ~12 chars | character races
ZO_CreateStringId("FURYSCHARACTERTRACKER_PICK_REDGUARD", "Redguard") -- pick value in the Race column and its menu | tight, ~12 chars | character races

-- Skill line names on screen (the saved data and the Excel export keep the English names)
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_TWO_HANDED", "Two Handed") -- skill line name, column header and tooltips | tight, ~12 chars | weapon skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_ONE_HAND_AND_SHIELD", "One Hand and Shield") -- skill line name, column header and tooltips | tight, ~12 chars | weapon skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_DUAL_WIELD", "Dual Wield") -- skill line name, column header and tooltips | tight, ~12 chars | weapon skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_BOW", "Bow") -- skill line name, column header and tooltips | tight, ~12 chars | weapon skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_DESTRUCTION_STAFF", "Destruction Staff") -- skill line name, column header and tooltips | tight, ~12 chars | weapon skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_RESTORATION_STAFF", "Restoration Staff") -- skill line name, column header and tooltips | tight, ~12 chars | weapon skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_LIGHT_ARMOR", "Light Armor") -- skill line name, column header and tooltips | tight, ~12 chars | armor skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_MEDIUM_ARMOR", "Medium Armor") -- skill line name, column header and tooltips | tight, ~12 chars | armor skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_HEAVY_ARMOR", "Heavy Armor") -- skill line name, column header and tooltips | tight, ~12 chars | armor skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_DARK_BROTHERHOOD", "Dark Brotherhood") -- skill line name, column header and tooltips | tight, ~12 chars | guild skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_FIGHTERS_GUILD", "Fighters Guild") -- skill line name, column header and tooltips | tight, ~12 chars | guild skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_MAGES_GUILD", "Mages Guild") -- skill line name, column header and tooltips | tight, ~12 chars | guild skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_PSIJIC_ORDER", "Psijic Order") -- skill line name, column header and tooltips | tight, ~12 chars | guild skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_THIEVES_GUILD", "Thieves Guild") -- skill line name, column header and tooltips | tight, ~12 chars | guild skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_UNDAUNTED", "Undaunted") -- skill line name, column header and tooltips | tight, ~12 chars | guild skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_ASSAULT", "Assault") -- skill line name, column header and tooltips | tight, ~12 chars | Alliance War skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_EXCAVATION", "Excavation") -- skill line name, column header and tooltips | tight, ~12 chars | Antiquities skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_SOUL_MAGIC", "Soul Magic") -- skill line name, column header and tooltips | tight, ~12 chars | world skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_LEGERDEMAIN", "Legerdemain") -- skill line name, column header and tooltips | tight, ~12 chars | world skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_VAMPIRE", "Vampire") -- skill line name, column header and tooltips | tight, ~12 chars | world skill line (vampire)
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_WEREWOLF", "Werewolf") -- skill line name, column header and tooltips | tight, ~12 chars | world skill line (werewolf)
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_BLACKSMITHING", "Blacksmithing") -- skill line name, column header and tooltips | tight, ~12 chars | crafting skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_CLOTHING", "Clothing") -- skill line name, column header and tooltips | tight, ~12 chars | crafting skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_WOODWORKING", "Woodworking") -- skill line name, column header and tooltips | tight, ~12 chars | crafting skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_JEWELRY_CRAFTING", "Jewelry Crafting") -- skill line name, column header and tooltips | tight, ~12 chars | crafting skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_ALCHEMY", "Alchemy") -- skill line name, column header and tooltips | tight, ~12 chars | crafting skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_ENCHANTING", "Enchanting") -- skill line name, column header and tooltips | tight, ~12 chars | crafting skill line
ZO_CreateStringId("FURYSCHARACTERTRACKER_LINE_PROVISIONING", "Provisioning") -- skill line name, column header and tooltips | tight, ~12 chars | crafting skill line

-- The words put into "%s challenges ..." on the Daily tab
ZO_CreateStringId("FURYSCHARACTERTRACKER_KIND_DAILY", "daily") -- kind word inserted into endeavor lines | short | daily endeavors
ZO_CreateStringId("FURYSCHARACTERTRACKER_KIND_WEEKLY", "weekly") -- kind word inserted into endeavor lines | short | weekly endeavors

-- 2026.12.19.04: ESO theme wording (the maxed tile is light grey, your pick is white)
ZO_CreateStringId("FURYSCHARACTERTRACKER_LEGEND_ESO", "|c%sLight|r tile maxed  ·  bar = how far along  ·  |c%s-|r none  ·  |c%swhite|r your pick  ·  |c%samber|r waiting on you  ·  click a name for details  ·  right-click for the menu") -- legend line under the board in the ESO theme, %s = color codes, keep all four in order | one line, ~200 chars, wraps | board colors (ESO theme)
ZO_CreateStringId("FURYSCHARACTERTRACKER_TILE_LINE_ESO", "Light tile = maxed.   A bar behind a number = how far along.   Dim dash = not started.   White = your own pick.   Amber = waiting on you.") -- guide text line in the Start here guide, ESO theme | wraps | reading the board (ESO theme)
ZO_CreateStringId("FURYSCHARACTERTRACKER_N1_LIGHT_TILE_ESO", "1. A light tile means it's maxed. Nothing more to do there.") -- guide step line, ESO theme | no limit | board colors (ESO theme)
ZO_CreateStringId("FURYSCHARACTERTRACKER_N4_WHITE_ESO", "4. White means something you picked yourself, like a role.") -- guide step line, ESO theme | no limit | board colors (ESO theme)

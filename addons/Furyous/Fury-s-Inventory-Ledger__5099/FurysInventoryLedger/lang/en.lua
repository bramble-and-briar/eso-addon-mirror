-- Fury's Inventory Ledger: every text players see, in English.
-- Translations go in lang/<language>.lua (de, fr, ...) as
--   SafeAddString(ID, "translated text", 1)
-- The manifest loads this file first, then lang/$(language).lua.

-- Key names in Controls
ZO_CreateStringId("SI_BINDING_NAME_FURYSINVENTORYLEDGER_SUMMARY", "Open/close the summary") -- Controls > key name | ~40 chars | keybind for the summary window
ZO_CreateStringId("SI_BINDING_NAME_FURYSINVENTORYLEDGER_COPY", "Open/close the copy window") -- Controls > key name | ~40 chars | keybind for the copy-to-Excel window
ZO_CreateStringId("SI_BINDING_NAME_FURYSINVENTORYLEDGER_BROWSER", "Open/close the inventory window") -- Controls > key name | ~40 chars | keybind for the inventory window

ZO_CreateStringId("FURYSINVENTORYLEDGER_ALL_ACCOUNTS", "All accounts") -- filter drop-down, the all choice (width 210 px) | tight, ~25 chars | inventory window, accounts
ZO_CreateStringId("FURYSINVENTORYLEDGER_ACCOUNTS_NONE_TICKED_SHOWS_EVERY_ACCOUNT", "Accounts. None ticked shows every account read so far.") -- tooltip on the account filter | long, wraps | inventory window, accounts
ZO_CreateStringId("FURYSINVENTORYLEDGER_ALL_PLACES", "All places") -- filter drop-down, the all choice | tight, ~15 chars | inventory window, storage places
ZO_CreateStringId("FURYSINVENTORYLEDGER_PLACES_NONE_TICKED_SHOWS_EVERYWHERE", "Places. None ticked shows everywhere.") -- tooltip on the place filter | long, wraps | inventory window, storage places
ZO_CreateStringId("FURYSINVENTORYLEDGER_ANY_SLOT", "Any slot") -- filter drop-down, the all choice (width 127 px) | very tight, ~14 chars | gear slot (head, chest...)
ZO_CreateStringId("FURYSINVENTORYLEDGER_WHERE_THE_GEAR_IS_WORN", "Where the gear is worn.") -- tooltip on the slot filter | long, wraps | gear equip slot
ZO_CreateStringId("FURYSINVENTORYLEDGER_ANY_WEIGHT", "Any weight") -- filter drop-down, the all choice (width 127 px) | very tight, ~14 chars | armor weight light/medium/heavy
ZO_CreateStringId("FURYSINVENTORYLEDGER_ARMOR_WEIGHT", "Armor weight.") -- tooltip on the armor weight filter | long, wraps | armor weight
ZO_CreateStringId("FURYSINVENTORYLEDGER_ANY_QUALITY", "Any quality") -- filter drop-down, the all choice (width 127 px guess) | very tight, ~14 chars | item quality
ZO_CreateStringId("FURYSINVENTORYLEDGER_QUALITY", "Quality.") -- tooltip on the quality filter | long, wraps | item quality
ZO_CreateStringId("FURYSINVENTORYLEDGER_ANY_TRAIT", "Any trait") -- filter drop-down, the all choice | very tight, ~16 chars | gear traits
ZO_CreateStringId("FURYSINVENTORYLEDGER_TRAIT_ONLY_TRAITS_YOU_OWN_ARE", "Trait. Only traits you own are listed.") -- tooltip on the trait filter | long, wraps | gear traits
ZO_CreateStringId("FURYSINVENTORYLEDGER_PICKED", "%d picked") -- filter drop-down text when several are ticked, %d = count | very tight, ~12 chars | filter picks
ZO_CreateStringId("FURYSINVENTORYLEDGER_BAGS", "Bags") -- place filter choice | tight, ~18 chars | character inventory (backpack)
ZO_CreateStringId("FURYSINVENTORYLEDGER_WORN", "Worn") -- place filter choice | tight, ~18 chars | equipped gear
ZO_CreateStringId("FURYSINVENTORYLEDGER_COMPANIONS", "Companions") -- place filter choice | tight, ~18 chars | companion gear
ZO_CreateStringId("FURYSINVENTORYLEDGER_BANK", "Bank") -- place filter choice and currency table column header (160 px) | tight, ~12 chars | account bank
ZO_CreateStringId("FURYSINVENTORYLEDGER_CRAFT_BAG", "Craft bag") -- place filter choice | tight, ~18 chars | craft bag (ESO Plus)
ZO_CreateStringId("FURYSINVENTORYLEDGER_HOUSE_STORAGE", "House storage") -- place filter choice | tight, ~18 chars | house storage coffers
ZO_CreateStringId("FURYSINVENTORYLEDGER_FURNITURE_VAULT", "Furniture Vault") -- place filter choice and a row label in the summary Still to read list | ~20 chars | furniture vault
ZO_CreateStringId("FURYSINVENTORYLEDGER_PLACED_IN_HOUSES", "Placed in houses") -- place filter choice | tight, ~20 chars | furniture placed in houses
ZO_CreateStringId("FURYSINVENTORYLEDGER_GUILD_BANKS", "Guild banks") -- place filter choice | tight, ~18 chars | guild banks
ZO_CreateStringId("FURYSINVENTORYLEDGER_ALL_TYPES", "All types") -- tooltip on the All item type button | short | item type filter
ZO_CreateStringId("FURYSINVENTORYLEDGER_CLICK_SHOW_ONLY", "Click: show only ") -- tooltip fragment: X .. item type name .. CTRL_CLICK piece | long, wraps | item type filter buttons
ZO_CreateStringId("FURYSINVENTORYLEDGER_CTRL_CLICK_ADD_IT_TO_THE", ".\nCtrl+click: add it to the types already picked, or take it away.") -- tooltip fragment after X .. item type name, starts with a period and newline | long, wraps | item type filter
ZO_CreateStringId("FURYSINVENTORYLEDGER_CLICK_ONE_TYPE_CTRL_CLICK_ADD", "Click: one type\nCtrl+click: add more") -- hint label right of the item type buttons, two lines, font 14 | tight, ~20 chars per line | item type filter
ZO_CreateStringId("FURYSINVENTORYLEDGER_MORE", "+<<1>> more") -- fragment at the end of a list of places, <<1>> = count | short | item locations
ZO_CreateStringId("FURYSINVENTORYLEDGER_NO_PRICE", "no price") -- cell in the Worth column of a list row | very tight, ~10 chars | trader prices
ZO_CreateStringId("FURYSINVENTORYLEDGER_MARKET_VALUE", "Market value") -- tooltip title, summary tile caption, settings header | ~20 chars | market value from price addons
ZO_CreateStringId("FURYSINVENTORYLEDGER_ONLY_ITEMS_THAT_ARE_NOT_BOUND", ".\nOnly items that are not bound or stolen count, and guild bank items never do. ") -- tooltip fragment joined after the price source text, starts with period and newline | long, wraps | market value
ZO_CreateStringId("FURYSINVENTORYLEDGER_PRICES_ARE_LOOKED_UP_A_FEW", "Prices are looked up a few at a time when the window shows. Change it in Inventory Ledger settings > Market value.") -- tooltip fragment, last part of the market value tooltip | long, wraps | market value settings
ZO_CreateStringId("FURYSINVENTORYLEDGER_SET", "set ") -- fragment: X .. quoted search text, shown in the filter summary line | short | item sets
ZO_CreateStringId("FURYSINVENTORYLEDGER_SHOWING_EVERYTHING_YOU_OWN", "Showing everything you own") -- filter summary line above the list when no filter is on | ~50 chars | inventory window
ZO_CreateStringId("FURYSINVENTORYLEDGER_SHOWING", "Showing: ") -- fragment: X .. list of active filters, filter summary line | ~50 chars, one line | inventory window
ZO_CreateStringId("FURYSINVENTORYLEDGER_NAME", "Name") -- sortable column header | tight, ~10 chars | item name
ZO_CreateStringId("FURYSINVENTORYLEDGER_COUNT", "Count") -- sortable column header (also summary table column, 80 px) | very tight, ~8 chars | item count
ZO_CreateStringId("FURYSINVENTORYLEDGER_WORTH", "Worth") -- sortable column header | very tight, ~8 chars | item market value
ZO_CreateStringId("FURYSINVENTORYLEDGER_WORTH_READING_PRICES", "Worth: reading prices...") -- total line under the list while prices load | ~40 chars | market value
ZO_CreateStringId("FURYSINVENTORYLEDGER_WORTH_ABOUT", "Worth about ") -- fragment: X .. gold amount .. GOLD | ~40 chars | market value total
ZO_CreateStringId("FURYSINVENTORYLEDGER_GOLD", " gold") -- fragment: number .. X (leading space) | short | currency gold
ZO_CreateStringId("FURYSINVENTORYLEDGER_ITEMS_HAVE_NO_PRICE_AND_ARE", "<<1>> items have no price and are not in the total.") -- warning line under the list, <<1>> = count | ~60 chars, wraps | items without trader price
ZO_CreateStringId("FURYSINVENTORYLEDGER_ITEMS_PIECES_DOUBLE_CLICK_LINK_IN", "<<1>> items, <<2>> pieces.  Double-click: link in chat.  Right-click: more.") -- footer status line of the window | ~80 chars, one line | inventory window controls
ZO_CreateStringId("FURYSINVENTORYLEDGER_LINK_IN_CHAT", "Link in chat") -- right-click menu item | ~25 chars | link item in chat
ZO_CreateStringId("FURYSINVENTORYLEDGER_SHOW_ONLY_THIS_ITEM", "Show only this item") -- right-click menu item | ~25 chars | filter by this item
ZO_CreateStringId("FURYSINVENTORYLEDGER_SHOW_THIS_SET", "Show this set") -- right-click menu item | ~25 chars | filter by this item set
ZO_CreateStringId("FURYSINVENTORYLEDGER_PER_ACCOUNT", " per account:") -- tooltip fragment: currency name .. X, a heading before per-account lines | short | currencies
ZO_CreateStringId("FURYSINVENTORYLEDGER_CURRENCIES_ALL_ACCOUNTS", "Currencies, all accounts") -- tooltip title | ~30 chars | currencies across accounts
ZO_CreateStringId("FURYSINVENTORYLEDGER_NO_CURRENCIES_READ_YET", "No currencies read yet.") -- tooltip text when empty | long, wraps | currencies
ZO_CreateStringId("FURYSINVENTORYLEDGER_CHARACTERS_BANK_AND_ACCOUNT_WIDE_TOGETHER", "\nCharacters, bank and account-wide together.") -- tooltip last line, starts with newline | long, wraps | currencies
ZO_CreateStringId("FURYSINVENTORYLEDGER_BANK_2", " bank") -- fragment: account name .. X (leading space), then free of line | short | account bank space
ZO_CreateStringId("FURYSINVENTORYLEDGER_AND_MORE_CHARACTERS", "and <<1>> more characters") -- tooltip line, <<1>> = count of characters not shown | long | bag space
ZO_CreateStringId("FURYSINVENTORYLEDGER_FREE_OF", "<<1>>: <<2>> free of <<3>>") -- tooltip line: <<1>> = character or bank, <<2>> free slots, <<3>> total | long | bag space
ZO_CreateStringId("FURYSINVENTORYLEDGER_BAG_SPACE_FULLEST_FIRST", "Bag space, fullest first") -- tooltip title | ~30 chars | bag and bank space
ZO_CreateStringId("FURYSINVENTORYLEDGER_NOTHING_READ_YET", "Nothing read yet.") -- tooltip text when empty | long | inventory scan
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_FIND_BOX_LOOKS_AT_SET", "The Find box looks at set names only.") -- tooltip on the Set names only checkbox | long, wraps | item search
ZO_CreateStringId("FURYSINVENTORYLEDGER_FIND_AN_ITEM_OR_SET", "Find an item or set") -- grey placeholder in the Find edit box (inventory window and summary) | ~30 chars | item search
ZO_CreateStringId("FURYSINVENTORYLEDGER_BAG", "Bag") -- fragment: X: number, row in the space tile tooltip | short | character inventory
ZO_CreateStringId("FURYSINVENTORYLEDGER_BAG_OR_BANK_SPACE_LOW", "Bag or bank space low") -- Command Center tile name | ~30 chars | bag and bank space
ZO_CreateStringId("FURYSINVENTORYLEDGER_SPACE_IS_FINE_BAG_FREE_BANK", "Space is fine: bag %d free, bank %d free") -- Command Center tile status line, %d = free slots | ~50 chars | bag and bank space
ZO_CreateStringId("FURYSINVENTORYLEDGER_SPACE_LOW_BAG_FREE_BANK_FREE", "Space low: bag %d free, bank %d free") -- Command Center tile status line, %d = free slots | ~50 chars | bag and bank space
ZO_CreateStringId("FURYSINVENTORYLEDGER_THIS_CHARACTER_S_BAG_AND_YOUR", "This character's bag and your bank, when either has %d free slots or fewer (change the number in Inventory Ledger settings > Fury's Command Center). Click to open the summary.") -- Command Center tile tooltip, %d = slot limit | long, wraps | bag and bank space
ZO_CreateStringId("FURYSINVENTORYLEDGER_MATERIALS_RUNNING_LOW", "Materials running low") -- Command Center tile name | ~30 chars | crafting materials stock
ZO_CreateStringId("FURYSINVENTORYLEDGER_NO_MATERIALS_ON_YOUR_WATCH_LIST", "No materials on your watch list yet") -- Command Center tile status line | ~50 chars | crafting materials watch list
ZO_CreateStringId("FURYSINVENTORYLEDGER_ALL_WATCHED_STOCKED", "All %d watched %s stocked") -- Command Center tile status line, %d = count, %s = MATERIAL or MATERIALS | ~50 chars | crafting materials
ZO_CreateStringId("FURYSINVENTORYLEDGER_MATERIAL", "material") -- word put into a %s, singular after a number | short | crafting materials
ZO_CreateStringId("FURYSINVENTORYLEDGER_MATERIALS", "materials") -- word put into a %s, plural after a number | short | crafting materials
ZO_CreateStringId("FURYSINVENTORYLEDGER_OF_WATCHED_RUNNING_LOW", "%d of %d watched %s running low") -- Command Center tile status line, %d low, %d watched, %s = material(s) | ~50 chars | crafting materials
ZO_CreateStringId("FURYSINVENTORYLEDGER_CRAFT_BAG_MATERIALS_YOU_WANT_TO", "Craft bag materials you want to keep stocked. Add them in Inventory Ledger settings > Fury's Command Center, one per line, like: Dreugh Wax = 20") -- Command Center tile tooltip | long, wraps | crafting materials watch list setup
ZO_CreateStringId("FURYSINVENTORYLEDGER_EVERY_MATERIAL_ON_YOUR_WATCH_LIST", "Every material on your watch list is at or above its amount.") -- Command Center tile tooltip | long, wraps | crafting materials
ZO_CreateStringId("FURYSINVENTORYLEDGER_BELOW_THE_AMOUNT_ON_YOUR_WATCH", "Below the amount on your watch list (bag, bank and craft bag together):") -- Command Center tile tooltip heading line | long, wraps | crafting materials
ZO_CreateStringId("FURYSINVENTORYLEDGER_AND_MORE", "...and %d more") -- tooltip last line, %d = rows not shown | long | lists
ZO_CreateStringId("FURYSINVENTORYLEDGER_GOLD_ON_ALL_CHARACTERS", "Gold on all characters") -- Command Center tile name | ~30 chars | gold across characters
ZO_CreateStringId("FURYSINVENTORYLEDGER_GOLD_ON_ALL_CHARACTERS_AND_IN", "Gold on all characters and in the bank: ") -- Command Center tile status line: X .. gold amount | ~50 chars | gold
ZO_CreateStringId("FURYSINVENTORYLEDGER_GOLD_ON_EVERY_CHARACTER_OF_EACH", "Gold on every character of each account this addon has read, plus the bank:") -- Command Center tile tooltip heading | long, wraps | gold across accounts
ZO_CreateStringId("FURYSINVENTORYLEDGER_A_CHARACTER_S_GOLD_UPDATES_WHEN", "A character's gold updates when you log in on it. Click to open the summary.") -- Command Center tile tooltip last line | long, wraps | gold
ZO_CreateStringId("FURYSINVENTORYLEDGER_LISTINGS_ENDING_SOON", "Listings ending soon") -- Command Center tile name | ~30 chars | guild store listings expiring
ZO_CreateStringId("FURYSINVENTORYLEDGER_LISTINGS_NOT_READ_YET_LOOK_AT", "Listings not read yet: look at them at a guild trader") -- Command Center tile status line | ~50 chars | guild trader listings
ZO_CreateStringId("FURYSINVENTORYLEDGER_NO_LISTINGS_ENDING_TODAY", "No listings ending today") -- Command Center tile status line | ~50 chars | guild trader listings
ZO_CreateStringId("FURYSINVENTORYLEDGER_ENDING_TODAY_RAN_OUT", "%d %s ending today, %d ran out") -- Command Center tile status line, %d %s = count and LISTING(S), %d expired | ~50 chars | guild store listings
ZO_CreateStringId("FURYSINVENTORYLEDGER_LISTING", "listing") -- word put into a %s, singular after a number | short | guild store listings
ZO_CreateStringId("FURYSINVENTORYLEDGER_LISTINGS", "listings") -- word put into a %s, plural after a number | short | guild store listings
ZO_CreateStringId("FURYSINVENTORYLEDGER_YOUR_GUILD_STORE_LISTINGS_WITH_LESS", "Your guild store listings with less than a day left, and ones that ran out. The game only shows your listings at a guild trader, so open the Listings tab there once.") -- Command Center tile tooltip | long, wraps | guild store listings
ZO_CreateStringId("FURYSINVENTORYLEDGER_X_LEFT", "%s x%d (%s): %s left") -- tooltip line: item, xcount, guild, time left | long | guild store listings
ZO_CreateStringId("FURYSINVENTORYLEDGER_X_RAN_OUT_UNLESS_IT_SOLD", "%s x%d (%s): ran out, unless it sold. Unsold items come back by mail.") -- tooltip line: item, xcount, guild | long | expired guild store listings
ZO_CreateStringId("FURYSINVENTORYLEDGER_AS_OF_YOUR_LAST_LOOK_AT", "As of your last look at each guild's listings:") -- tooltip heading line | long | guild store listings
ZO_CreateStringId("FURYSINVENTORYLEDGER_NOTHING_ENDING_WITHIN_A_DAY", "Nothing ending within a day.") -- tooltip line when nothing is listed | long | guild store listings
ZO_CreateStringId("FURYSINVENTORYLEDGER_COMMAND_CENTER_TILES", "Command Center tiles") -- settings header (Command Center section) | one line, ~40 chars | Command Center tiles
ZO_CreateStringId("FURYSINVENTORYLEDGER_THIS_ADDON_S_TILES_ON_THE", "This addon's tiles on the Command Center.") -- tooltip on that header | long, wraps | Command Center tiles
ZO_CreateStringId("FURYSINVENTORYLEDGER_THIS_ADDON_S_TILES_ON_THE_2", "This addon's tiles on the Command Center: bag or bank space low, materials running low, gold on all characters, and listings ending soon. Turn each one on or off in the Command Center's settings (/fury settings).") -- settings description text | long, wraps | Command Center tiles
ZO_CreateStringId("FURYSINVENTORYLEDGER_SPACE_IS_LOW_AT_THIS_MANY", "Space is low at this many free slots") -- settings slider label | ~40 chars, wraps | bag and bank space threshold
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_BAG_OR_BANK_SPACE_TILE", "The bag or bank space tile lights up when this character's bag or your bank has this many free slots or fewer.") -- settings slider tooltip | long, wraps | bag and bank space
ZO_CreateStringId("FURYSINVENTORYLEDGER_MATERIALS_TO_KEEP_STOCKED", "Materials to keep stocked") -- settings editbox label | ~40 chars, wraps | crafting materials watch list
ZO_CreateStringId("FURYSINVENTORYLEDGER_ONE_MATERIAL_PER_LINE_ITS_NAME", "One material per line, its name as the game writes it, then = and the amount to keep, like:\nDreugh Wax = 20\nRosin = 10\nThe materials tile lights up for each one you have less of (bag, bank and craft bag together).") -- settings editbox tooltip; material names must match the game client | long, wraps | crafting materials
ZO_CreateStringId("FURYSINVENTORYLEDGER_GUILD_BANK", " (guild bank)") -- fragment: guild name .. X (leading space) | short | guild bank location
ZO_CreateStringId("FURYSINVENTORYLEDGER_PLACED", " (placed)") -- fragment: house name .. X (leading space) | short | furniture placed in a house
ZO_CreateStringId("FURYSINVENTORYLEDGER_WORN_2", " (worn)") -- fragment: character name .. X (leading space) | short | equipped gear
ZO_CreateStringId("FURYSINVENTORYLEDGER_USAGE_FLEDGER_FIND_PART_OF_AN", "Usage: /fledger find <part of an item or set name>") -- chat line | no limit | slash command usage
ZO_CreateStringId("FURYSINVENTORYLEDGER_NOTHING_YOU_OWN_MATCHES_PLACES_NOT", "Nothing you own matches <<1>>. Places not read yet are listed under Still to read on the summary.") -- chat line, <<1>> = search text | no limit | item search
ZO_CreateStringId("FURYSINVENTORYLEDGER_MATCHES_ITEMS_FOR", "<<1>> matches, <<2>> items for <<3>>:") -- chat line, <<1>> matches, <<2>> total count, <<3>> search text | no limit | item search
ZO_CreateStringId("FURYSINVENTORYLEDGER_AND_MORE_THE_FIND_BOX_ON", "  and <<1>> more. The Find box on the summary (/fledger) shows them all.") -- chat line, <<1>> = rows not shown | no limit | item search
ZO_CreateStringId("FURYSINVENTORYLEDGER_X", "  <<1>> x<<2>>: <<3>>") -- chat line: <<1>> item name, <<2>> count, <<3>> places | no limit | item search results
ZO_CreateStringId("FURYSINVENTORYLEDGER_YOU_OWN", "You own <<1>>: <<2>>") -- item tooltip line: <<1>> = count, <<2>> = places | one tooltip line, wraps | owned item count
ZO_CreateStringId("FURYSINVENTORYLEDGER_IN_GUILD_BANKS", "In guild banks: ") -- item tooltip line prefix: X .. places | wraps | guild bank items
ZO_CreateStringId("FURYSINVENTORYLEDGER_YOU_OWN_ON_ACCOUNTS", "You own <<1>> on <<2>> accounts") -- item tooltip heading: <<1>> = count, <<2>> = accounts | ~40 chars | owned item count
ZO_CreateStringId("FURYSINVENTORYLEDGER_YOU_OWN_2", "You own <<1>>") -- item tooltip heading: <<1>> = count | ~30 chars | owned item count
ZO_CreateStringId("FURYSINVENTORYLEDGER_IN_GUILD_BANKS_2", "In guild banks") -- item tooltip heading | ~30 chars | guild bank items
ZO_CreateStringId("FURYSINVENTORYLEDGER_AND_MORE_PLACES", "and <<1>> more places") -- item tooltip line, <<1>> = count | short | item locations
ZO_CreateStringId("FURYSINVENTORYLEDGER_WELCOME_TYPE_FLEDGER_FOR_THE_SUMMARY", "Welcome! Type /fledger for the summary of everything you own. A short Start here guide opens with it the first time. Everything starts turned off.") -- chat line, first login welcome | no limit | addon intro
ZO_CreateStringId("FURYSINVENTORYLEDGER_ROWS_ARE_READY_FOR_EXCEL_THE", "<<1>> rows are ready for Excel. The game only writes them to your PC when the interface reloads or you log out.\n\nReload the interface now? You get a short loading screen. After it, run ExportToExcel.cmd from the Windows tools.") -- confirm dialog text, <<1>> = rows | long, wraps | Excel export and UI reload
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_EXCEL_LIST_WILL_BE_WRITTEN", "The Excel list will be written the next time you log out or reload.") -- chat line | no limit | Excel export
ZO_CreateStringId("FURYSINVENTORYLEDGER_RELOAD_NOW", "Reload now") -- confirm dialog button | ~15 chars, button | UI reload
ZO_CreateStringId("FURYSINVENTORYLEDGER_EVERYTHING_ON_THIS_PC", "Everything on this PC") -- copy window drop-down choice | ~25 chars | Excel export source
ZO_CreateStringId("FURYSINVENTORYLEDGER_ALL_ITEM_TYPES", "All item types") -- copy window drop-down choice | ~25 chars | item types
ZO_CreateStringId("FURYSINVENTORYLEDGER_PAGE_OF", "Page <<1>> of <<2>>") -- page label in copy window, <<1>> of <<2>> | short | Excel export pages
ZO_CreateStringId("FURYSINVENTORYLEDGER_THIS_ACCOUNT", "This account") -- copy window drop-down choice | ~25 chars | Excel export source
ZO_CreateStringId("FURYSINVENTORYLEDGER_COPIED_WITH_TABS_THE_MARKS_ARE", "copied with tabs (the | marks are only on screen)") -- fragment put into <<2>> of the ROWS lines | short | Excel export separator
ZO_CreateStringId("FURYSINVENTORYLEDGER_ROWS_ON_PAGES_ON_EACH_PAGE", "<<1>> rows on <<3>> pages, <<2>>. On each page: Select All, Ctrl+C, paste into Excel under the last page.") -- copy window status line, <<1>> rows, <<2>> separator, <<3>> pages | long, wraps | Excel export
ZO_CreateStringId("FURYSINVENTORYLEDGER_ROWS_CLICK_SELECT_ALL_PRESS_CTRL", "<<1>> rows, <<2>>. Click Select All, press Ctrl+C, then paste into Excel.") -- copy window status line, <<1>> rows, <<2>> separator | long, wraps | Excel export
ZO_CreateStringId("FURYSINVENTORYLEDGER_TYPE", "Type: ") -- drop-down prefix: X .. choice (min 200 px) | tight, ~8 chars | item types
ZO_CreateStringId("FURYSINVENTORYLEDGER_WHICH_ITEM_TYPES_TO_LIST_ONLY", "Which item types to list. Only types the chosen list holds are offered.") -- tooltip on that drop-down | long, wraps | item types
ZO_CreateStringId("FURYSINVENTORYLEDGER_LIST", "List: ") -- drop-down prefix: X .. choice (min 200 px) | tight, ~8 chars | Excel export source
ZO_CreateStringId("FURYSINVENTORYLEDGER_WHOSE_ITEMS_TO_LIST_EVERYTHING_THIS", "Whose items to list: everything, this account, one character or one place.") -- tooltip on that drop-down | long, wraps | Excel export source
ZO_CreateStringId("FURYSINVENTORYLEDGER_NONE_INSTALLED", "None installed") -- drop-down choice when no price addon exists | ~25 chars | price addons
ZO_CreateStringId("FURYSINVENTORYLEDGER_EVERY_ITEM_YOU_OWN_IN_ONE", "Every item you own in one list. /fledger opens the summary. New here? Start here walks you through the first setup. ") -- settings description, first part | long, wraps | addon intro
ZO_CreateStringId("FURYSINVENTORYLEDGER_EVERYTHING_STARTS_TURNED_OFF_EACH_FEATURE", "Everything starts turned off. Each feature below sits in its own box: click a box to open it.") -- settings description, second part | long, wraps | addon intro
ZO_CreateStringId("FURYSINVENTORYLEDGER_START_HERE", "Start here") -- window title label (font 26) and LAM button width half | ~14 chars | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_A_SHORT_GUIDE_THROUGH_THE_FIRST", "A short guide through the first setup: item tooltips, filling the list and getting it into Excel.\n(also /fledger start)") -- settings button tooltip | long, wraps | first-setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_OPEN_THE_SUMMARY", "Open the summary") -- settings button (half width), also full button and guide step title | very tight, ~14 chars | summary window
ZO_CreateStringId("FURYSINVENTORYLEDGER_OPENS_THE_SUMMARY_WINDOW_FLEDGER_DOES", "Opens the summary window. /fledger does the same, and you can bind a key under Controls > Fury's Addons.") -- settings button tooltip | long, wraps | summary window
ZO_CreateStringId("FURYSINVENTORYLEDGER_COPY_WINDOW", "Copy window") -- settings header | one line, ~40 chars | copy-to-Excel window
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_WHOLE_LIST_AS_TEXT_TO", "The whole list as text to paste into Excel.") -- tooltip on that header | long, wraps | copy-to-Excel window
ZO_CreateStringId("FURYSINVENTORYLEDGER_SEPARATOR", "Separator") -- settings dropdown label | ~40 chars | Excel export separator
ZO_CreateStringId("FURYSINVENTORYLEDGER_HOW_COLUMNS_ARE_SEPARATED_IN_THE", "How columns are separated in the text you copy from the in-game copy window. Tab pastes straight into Excel columns (on screen the tabs are shown as | marks, which are not copied); comma makes CSV.") -- settings dropdown tooltip | long, wraps | Excel export separator
ZO_CreateStringId("FURYSINVENTORYLEDGER_TAB", "Tab") -- dropdown choice | short | tab separator
ZO_CreateStringId("FURYSINVENTORYLEDGER_COMMA", "Comma") -- dropdown choice | short | comma separator
ZO_CreateStringId("FURYSINVENTORYLEDGER_OPEN_THE_COPY_WINDOW", "Open the copy window") -- settings button (full width) | ~30 chars | copy-to-Excel window
ZO_CreateStringId("FURYSINVENTORYLEDGER_OPENS_THE_WHOLE_LIST_AS_TEXT", "Opens the whole list as text you can copy and paste into Excel. /fledger copy does the same.") -- settings button tooltip | long, wraps | copy-to-Excel window
ZO_CreateStringId("FURYSINVENTORYLEDGER_INVENTORY_TOOLTIPS", "Inventory tooltips") -- settings header | one line, ~40 chars | item tooltips
ZO_CreateStringId("FURYSINVENTORYLEDGER_HOW_MANY_OF_AN_ITEM_YOU", "How many of an item you own, on its tooltip.") -- tooltip on that header | long, wraps | item tooltips
ZO_CreateStringId("FURYSINVENTORYLEDGER_SHOW_WHAT_I_OWN_ON_ITEM", "Show what I own on item tooltips") -- settings checkbox label | ~45 chars, wraps | item tooltips
ZO_CreateStringId("FURYSINVENTORYLEDGER_ADDS_ONE_LINE_TO_ITEM_TOOLTIPS", "Adds one line to item tooltips, for example: You own 412: Bank 200, Craft Bag 212. It counts every character and account the addon has read. Starts turned off.") -- settings checkbox tooltip | long, wraps | item tooltips
ZO_CreateStringId("FURYSINVENTORYLEDGER_ONE_LINE_PER_PLACE", "One line per place") -- settings checkbox label | ~45 chars, wraps | item tooltips
ZO_CreateStringId("FURYSINVENTORYLEDGER_INSTEAD_OF_ONE_LINE_THE_TOOLTIP", "Instead of one line, the tooltip lists each place on its own line, with a small icon for the kind of place (bag, worn, bank, craft bag, house) and its account. Up to 10 places. Starts turned off.") -- settings checkbox tooltip | long, wraps | item tooltips
ZO_CreateStringId("FURYSINVENTORYLEDGER_INVENTORY_WINDOW", "Inventory window") -- settings header | one line, ~40 chars | inventory window
ZO_CreateStringId("FURYSINVENTORYLEDGER_EVERY_ITEM_ON_EVERY_ACCOUNT_BESIDE", "Every item on every account, beside the bag, with filters.") -- tooltip on that header | long, wraps | inventory window
ZO_CreateStringId("FURYSINVENTORYLEDGER_A_WINDOW_WITH_EVERY_ITEM_YOU", "A window with every item you own on every account read so far. Filter by account, place, item type, slot, weight, quality and trait. ") -- settings description, first part | long, wraps | inventory window filters
ZO_CreateStringId("FURYSINVENTORYLEDGER_EACH_FILTER_TAKES_SEVERAL_PICKS_AT", "Each filter takes several picks at once: Head and Shoulders, Heavy, Legendary shows heavy helms and shoulders of gold quality. ") -- settings description, middle part | long, wraps | inventory window filters
ZO_CreateStringId("FURYSINVENTORYLEDGER_HOVER_A_ROW_FOR_THE_ITEM", "Hover a row for the item, double-click to link it in chat, right-click for more. /fledger window opens it on its own, or bind a key under Controls > Fury's Addons.") -- settings description, last part | long, wraps | inventory window controls
ZO_CreateStringId("FURYSINVENTORYLEDGER_SHOW_BESIDE_THE_BAG", "Show beside the bag") -- settings checkbox label | ~45 chars, wraps | inventory window docking
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT", "The window opens on the left of your inventory. Starts turned off.") -- settings checkbox tooltip | long, wraps | inventory window docking
ZO_CreateStringId("FURYSINVENTORYLEDGER_SHOW_BESIDE_THE_BANK", "Show beside the bank") -- settings checkbox label | ~45 chars, wraps | inventory window docking
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT_2", "The window opens on the left of the bank. Starts turned off.") -- settings checkbox tooltip | long, wraps | inventory window docking
ZO_CreateStringId("FURYSINVENTORYLEDGER_SHOW_BESIDE_THE_GUILD_BANK", "Show beside the guild bank") -- settings checkbox label | ~45 chars, wraps | inventory window docking
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT_3", "The window opens on the left of the guild bank. Starts turned off.") -- settings checkbox tooltip | long, wraps | inventory window docking
ZO_CreateStringId("FURYSINVENTORYLEDGER_SHOW_BESIDE_HOUSE_STORAGE", "Show beside house storage") -- settings checkbox label | ~45 chars, wraps | inventory window docking
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT_4", "The window opens on the left of a storage coffer in your house. Starts turned off.") -- settings checkbox tooltip | long, wraps | house storage coffers
ZO_CreateStringId("FURYSINVENTORYLEDGER_READ_GUILD_BANKS", "Read guild banks") -- settings checkbox label | ~45 chars, wraps | guild banks
ZO_CreateStringId("FURYSINVENTORYLEDGER_ADDS_GUILD_BANKS_TO_THE_WINDOW", "Adds Guild banks to the window's Place list. A guild bank is read each time you open it (and again as items go in or out while it is open), so open each guild's bank once. Guild bank items stay apart from what you own: they get their own lines on item tooltips (when those are on), and the summary, Find and the Excel file leave them out. Starts turned off.") -- settings checkbox tooltip | long, wraps | guild banks
ZO_CreateStringId("FURYSINVENTORYLEDGER_OPEN_THE_WINDOW", "Open the window") -- settings button (full width) | ~30 chars | inventory window
ZO_CreateStringId("FURYSINVENTORYLEDGER_OPENS_THE_WINDOW_ON_ITS_OWN", "Opens the window on its own. /fledger window does the same.") -- settings button tooltip | long, wraps | inventory window
ZO_CreateStringId("FURYSINVENTORYLEDGER_RESET_PLACE_AND_SIZE", "Reset place and size") -- settings button (full width) | ~30 chars, text gets cut | window position
ZO_CreateStringId("FURYSINVENTORYLEDGER_DRAG_THE_WINDOW_BY_ITS_TITLE", "Drag the window by its title to move it, and by its edges or corners to resize it, beside the bag and on its own alike. This puts it back beside the bag panel, and in the middle of the screen when open on its own, at the first size.") -- settings button tooltip | long, wraps | window position
ZO_CreateStringId("FURYSINVENTORYLEDGER_WHAT_YOUR_ITEMS_WOULD_SELL_FOR", "What your items would sell for to other players.") -- tooltip on the Market value settings header | long, wraps | market value
ZO_CreateStringId("FURYSINVENTORYLEDGER_ADDS_WHAT_YOUR_ITEMS_WOULD_SELL", "Adds what your items would sell for to other players: a Market value tile and column on the summary, and a Worth column and total in the inventory window. ") -- settings description, first part | long, wraps | market value
ZO_CreateStringId("FURYSINVENTORYLEDGER_ONLY_ITEMS_THAT_ARE_NOT_BOUND_2", "Only items that are not bound or stolen count. When Tamriel Trade Centre prices are more than 2 days old, the summary and the inventory window say so. ") -- settings description, middle part | long, wraps | market value
ZO_CreateStringId("FURYSINVENTORYLEDGER_ITEMS_WITH_NO_PRICE_SHOW_NO", "Items with no price show \"no price\" and are left out of the totals.") -- settings description, last part | long, wraps | market value
ZO_CreateStringId("FURYSINVENTORYLEDGER_SHOW_MARKET_VALUE", "Show market value") -- settings checkbox label | ~45 chars, wraps | market value
ZO_CreateStringId("FURYSINVENTORYLEDGER_TURNS_ON_THE_MARKET_VALUE_TILE", "Turns on the Market value tile and column on the summary and the Worth column in the inventory window. Needs Tamriel Trade Centre, or LibPrice with Master Merchant or Arkadius' Trade Tools. Starts turned off.") -- settings checkbox tooltip | long, wraps | market value price addons
ZO_CreateStringId("FURYSINVENTORYLEDGER_PRICES_FROM", "Prices from") -- settings dropdown label | ~40 chars | price addon source
ZO_CreateStringId("FURYSINVENTORYLEDGER_WHICH_PRICE_ADD_ON_THE_PRICES", "Which price add-on the prices come from. Only the ones you have turned on are listed. With LibPrice you can pick Tamriel Trade Centre, Master Merchant or Arkadius' Trade Tools; without it, Tamriel Trade Centre works on its own. ") -- settings dropdown tooltip, first part | long, wraps | price addon source
ZO_CreateStringId("FURYSINVENTORYLEDGER_TAMRIEL_TRADE_CENTRE_GIVES_ITS_SALE", "Tamriel Trade Centre gives its sale average, or its suggested price for items with no recent sales. The other two give their average sale price.") -- settings dropdown tooltip, second part | long, wraps | price addon source
ZO_CreateStringId("FURYSINVENTORYLEDGER_WORTH_COLUMN_IN_THE_INVENTORY_WINDOW", "Worth column in the inventory window") -- settings checkbox label | ~45 chars, wraps | market value column
ZO_CreateStringId("FURYSINVENTORYLEDGER_SHOWS_WHAT_EACH_ROW_IS_WORTH", "Shows what each row is worth, a Worth heading to sort by, and the total of what the window shows.") -- settings checkbox tooltip | long, wraps | market value column
ZO_CreateStringId("FURYSINVENTORYLEDGER_SCANNING", "Scanning") -- settings header | one line, ~40 chars | inventory scan
ZO_CreateStringId("FURYSINVENTORYLEDGER_READING_THIS_CHARACTER_AND_YOUR_STORAGE", "Reading this character and your storage again.") -- tooltip on that header | long, wraps | inventory scan
ZO_CreateStringId("FURYSINVENTORYLEDGER_RESCAN_NOW", "Rescan now") -- settings button (full width) | ~30 chars | inventory scan
ZO_CreateStringId("FURYSINVENTORYLEDGER_READS_THIS_CHARACTER_THE_BANK_THE", "Reads this character, the bank, the craft bag and any house storage that can be read right now.") -- settings button tooltip | long, wraps | inventory scan
ZO_CreateStringId("FURYSINVENTORYLEDGER_RESCANNED_THIS_CHARACTER_BANK_CRAFT_BAG", "Rescanned this character, bank, craft bag and readable storage.") -- chat line | no limit | inventory scan
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_ADDON_READS_THE_CHARACTER_YOU", "The addon reads the character you are on. Log in once on each character to add it. Open each storage coffer and the Furniture Vault once, and visit each house you own. ") -- settings description, first part | long, wraps | inventory scan
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_SUMMARY_LISTS_WHAT_IS_STILL", "The summary lists what is still to read. /fledger forget <name> drops a deleted character.") -- settings description, last part | long, wraps | inventory scan
ZO_CreateStringId("FURYSINVENTORYLEDGER_WINDOWS_TOOLS", "Windows tools") -- settings header | one line, ~40 chars | Excel export tools
ZO_CreateStringId("FURYSINVENTORYLEDGER_ONE_SPREADSHEET_FILE_WITH_EVERY_ITEM", "One spreadsheet file with every item, made with the separate Windows tools.") -- tooltip on that header | long, wraps | Excel export tools
ZO_CreateStringId("FURYSINVENTORYLEDGER_FOR_ONE_SPREADSHEET_FILE_WITH_EVERY", "For one spreadsheet file with every item: click Prepare the Excel file each time you want a fresh file, then run ExportToExcel.cmd from the Windows tools. ") -- settings description, first part | long, wraps | Excel export tools
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_TOOLS_RUN_OUTSIDE_THE_GAME", "The tools run outside the game, so ESOUI's rules keep them out of the addon download: they're a separate free zip. Unzip it into any folder.") -- settings description, last part | long, wraps | Excel export tools
ZO_CreateStringId("FURYSINVENTORYLEDGER_PREPARE_THE_EXCEL_FILE", "Prepare the Excel file") -- button in Export window (250 px, no shrink) and LAM full-width button | ~30 chars | spreadsheet export
ZO_CreateStringId("FURYSINVENTORYLEDGER_BUILDS_THE_FULL_LIST_FOR_THE", "Builds the full list for the Windows tools, then asks before it reloads the interface so the game writes it to your PC. Click it each time you want a fresh file. The list leaves the saved file again a day later.") -- settings button tooltip | long, wraps | Excel export
ZO_CreateStringId("FURYSINVENTORYLEDGER_GET_THE_WINDOWS_TOOLS", "Get the Windows tools") -- settings button (full, and half width in the guide) | ~20 chars | Excel export tools download
ZO_CreateStringId("FURYSINVENTORYLEDGER_OPENS_THE_DOWNLOAD_PAGE_ON_GITHUB", "Opens the download page on GitHub in your browser. The game asks before it opens.") -- settings button tooltip | long, wraps | Excel export tools download
ZO_CreateStringId("FURYSINVENTORYLEDGER_SCANNED_CHARACTERS_FOR", "Scanned characters for <<1>>:") -- chat line, <<1>> = @account | no limit | inventory scan
ZO_CreateStringId("FURYSINVENTORYLEDGER_NOT_SCANNED_YET_LOG_IN_ONCE", "Not scanned yet (log in once on each): <<1>>") -- chat line, <<1>> = character names | no limit | inventory scan
ZO_CreateStringId("FURYSINVENTORYLEDGER_EVERY_CHARACTER_ON_THIS_ACCOUNT_HAS", "Every character on this account has been scanned.") -- chat line | no limit | /fledger chars result, all characters scanned
ZO_CreateStringId("FURYSINVENTORYLEDGER_USAGE_FLEDGER_FORGET_CHARACTER_NAME", "Usage: /fledger forget <character name>") -- chat line | no limit | slash command usage, forget a character
ZO_CreateStringId("FURYSINVENTORYLEDGER_CAN_T_FORGET_THE_CHARACTER_YOU", "Can't forget the character you're logged in on.") -- chat line | no limit | error, forget a character
ZO_CreateStringId("FURYSINVENTORYLEDGER_FORGOT", "Forgot <<1>>.") -- chat line | no limit | <<1>> = character name, forget a character
ZO_CreateStringId("FURYSINVENTORYLEDGER_NO_SCANNED_CHARACTER_NAMED_FLEDGER_CHARS", "No scanned character named <<1>>. /fledger chars lists them.") -- chat line | no limit | <<1>> = typed character name, forget a character
ZO_CreateStringId("FURYSINVENTORYLEDGER_N1_GET_YOUR_THINGS_ON_THE", "1. Get your things on the list") -- How the ledger works page: numbered section title | one line, ~40 chars | inventory ledger overview
ZO_CreateStringId("FURYSINVENTORYLEDGER_LOG_IN_ON_EACH_CHARACTER_ONCE", "Log in on each character once. The ledger reads its bags, gear and wallet, the bank and the craft bag by itself, and again a moment after anything changes.") -- How the ledger works page: bullet line | wraps, no limit | inventory ledger overview
ZO_CreateStringId("FURYSINVENTORYLEDGER_OPEN_AND_CLOSE_EACH_HOUSE_STORAGE", "Open and close each house storage coffer and the Furniture Vault once. Enter each house you own once to count the furniture placed there.") -- How the ledger works page: bullet line | wraps, no limit | inventory ledger overview
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_SUMMARY_S_STILL_TO_READ", "The summary's Still to read section lists what is missing and how to add it. It disappears when nothing is left.") -- How the ledger works page: bullet line | wraps, no limit | inventory ledger overview
ZO_CreateStringId("FURYSINVENTORYLEDGER_N2_THE_SUMMARY", "2. The summary") -- How the ledger works page: numbered section title | one line, ~40 chars | inventory ledger overview
ZO_CreateStringId("FURYSINVENTORYLEDGER_TOTALS_WITH_THE_CHANGE_SINCE_YESTERDAY", "Totals with the change since yesterday, every currency, where your things are, gold over time, space left, sets, split stacks and your most owned items.") -- How the ledger works page: bullet line | wraps, no limit | inventory ledger overview
ZO_CreateStringId("FURYSINVENTORYLEDGER_TYPE_PART_OF_AN_ITEM_OR", "Type part of an item or set name in the Find box (top right) to see how many you own and where, on every character and account.") -- How the ledger works page: bullet line | wraps, no limit | inventory ledger overview
ZO_CreateStringId("FURYSINVENTORYLEDGER_N3_THE_INVENTORY_WINDOW", "3. The inventory window") -- How the ledger works page: numbered section title | one line, ~40 chars | inventory ledger overview
ZO_CreateStringId("FURYSINVENTORYLEDGER_A_LIST_OF_EVERYTHING_YOU_OWN", "A list of everything you own on every account, beside the bag or bank (turn it on in Inventory Ledger settings > Inventory window), or on its own with /fledger window or a key you bind.") -- How the ledger works page: bullet line | wraps, no limit | inventory ledger overview
ZO_CreateStringId("FURYSINVENTORYLEDGER_FILTERS_TAKE_SEVERAL_PICKS_AT_ONCE", "Filters take several picks at once: Ctrl+click type buttons, and tick more than one slot, weight, quality or trait. Hover a row for the item and where it is; double-click links it in chat; right-click for more.") -- How the ledger works page: bullet line | wraps, no limit | inventory ledger overview
ZO_CreateStringId("FURYSINVENTORYLEDGER_N4_GET_IT_OUT_OF_THE", "4. Get it out of the game") -- How the ledger works page: numbered section title | one line, ~40 chars | inventory ledger overview
ZO_CreateStringId("FURYSINVENTORYLEDGER_EXPORT_COPY_OPENS_THE_WHOLE_LIST", "Export / Copy opens the whole list as text: Select All, Ctrl+C, paste into Excel, Google Sheets or anywhere else.") -- How the ledger works page: bullet line | wraps, no limit | inventory ledger overview
ZO_CreateStringId("FURYSINVENTORYLEDGER_FOR_THE_FULL_FILE_USE_PREPARE", "For the full file, use Prepare the Excel file on the summary or in the settings (or /fledger export) and the free Windows tools (/fledger tools).") -- How the ledger works page: bullet line | wraps, no limit | inventory ledger overview
ZO_CreateStringId("FURYSINVENTORYLEDGER_N5_SETTINGS", "5. Settings") -- How the ledger works page: numbered section title | one line, ~40 chars | inventory ledger overview
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_GEAR_AT_THE_TOP_RIGHT", "The gear at the top right opens the settings. Everything that can be turned off starts turned off, such as the line on item tooltips and the window beside the bag.") -- How the ledger works page: bullet line | wraps, no limit | inventory ledger overview
ZO_CreateStringId("FURYSINVENTORYLEDGER_TYPE_FLEDGER_HELP_ANY_TIME_FOR", "Type /fledger help any time for every command.") -- How the ledger works page: bullet line | wraps, no limit | inventory ledger overview
ZO_CreateStringId("FURYSINVENTORYLEDGER_EVERY_ITEM_YOU_OWN_IN_ONE_2", ": every item you own in one list, on every character and account.") -- fragment: joined as addon title .. v .. version .. X, page subtitle | one line, wraps | inventory ledger overview
ZO_CreateStringId("FURYSINVENTORYLEDGER_HOW_THE_LEDGER_WORKS", "How the ledger works") -- title of How the ledger works page AND LAM half-width button | button ~14 chars, cut off | inventory ledger help
ZO_CreateStringId("FURYSINVENTORYLEDGER_THIS_GUIDE_TAKES_ABOUT_TWO_MINUTES", "This guide takes about two minutes. You can go Back, Next or Skip at any time. Every switch here is the real one, and every one is also in Inventory Ledger settings.") -- Start here guide: note line on the first step | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_HALFWAY_THERE_EVERYTHING_FROM_HERE_ON", "Halfway there. Everything from here on is extra: the ledger already works.") -- Start here guide: note line on the middle step | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_THAT_S_THE_WHOLE_TOUR_EVERYTHING", "That's the whole tour. Everything you saw is also in Inventory Ledger settings, each feature in its own box.") -- Start here guide: note line on the last step | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_WELCOME_TO_FURY_S_INVENTORY_LEDGER", "Welcome to Fury's Inventory Ledger") -- Start here guide: step title | one line, ~40 chars | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_EVER_WONDER_WHERE_THAT_ONE_ITEM", "Ever wonder where that one item went, or how many of something you really have? The ledger keeps a list of every item you own: on every character, in the bank, the craft bag, your houses and the Furniture Vault. It also keeps your gold and other money.") -- Start here guide: step intro text | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_HERE_IS_THE_WHOLE_IDEA_IN", "Here is the whole idea in three steps:") -- Start here guide: lead-in line before 3 numbered lines | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_N1_PLAY_LIKE_YOU_ALWAYS_DO", "1. Play like you always do. The ledger reads your bags and bank by itself.") -- Start here guide: numbered line in a step | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_N2_TYPE_FLEDGER_IN_CHAT_AND", "2. Type /fledger in chat and press Enter. The summary opens.") -- Start here guide: numbered line in a step | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_N3_LOOK_UP_ANYTHING_YOU_OWN", "3. Look up anything you own, from any character, without logging in on it.") -- Start here guide: numbered line in a step | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_YOU_NEVER_HAVE_TO_TYPE_ITEMS", "You never have to type items in. Nothing is sent anywhere: it all stays on your PC.") -- Start here guide: closing line in a step | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_N1_LOG_IN_ON_EACH_CHARACTER", "1. Log in on each character once. The ledger reads its bags, gear and gold by itself. The bank and craft bag are read too.") -- Start here guide: numbered line in a step | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_N2_OPEN_EACH_STORAGE_COFFER_IN", "2. Open each storage coffer in your houses once, and the Furniture Vault once. Then close them.") -- Start here guide: numbered line in a step | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_N3_WALK_INTO_EACH_HOUSE_YOU", "3. Walk into each house you own once. The ledger counts the furniture placed there.") -- Start here guide: numbered line in a step | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_DON_T_WORRY_ABOUT_FORGETTING_THE", "Don't worry about forgetting: the summary has a Still to read list that tells you what is missing. It goes away when you're done.") -- Start here guide: closing line in a step | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_BAG_AND_BANK_SPACE_COMMAND_CENTER", "Bag and bank space (Command Center tile)") -- LAM header above a slider in the guide | one line, ~40 chars | Command Center bag and bank space tile
ZO_CreateStringId("FURYSINVENTORYLEDGER_FILL_THE_LIST", "Fill the list") -- Start here guide: step title | one line, ~40 chars | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_LEDGER_READS_AS_YOU_PLAY", "The ledger reads as you play. A few places it can only read when you visit them.") -- Start here guide: step intro text | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_N1_TYPE_FLEDGER_IN_CHAT_AND", "1. Type /fledger in chat and press Enter.") -- Start here guide: numbered line in a step | wraps, no limit | first setup guide, opening the summary
ZO_CreateStringId("FURYSINVENTORYLEDGER_N2_OR_SET_A_KEY_PRESS", "2. Or set a key: press Esc, click Controls, then click Fury's Addons. Under Fury's Inventory Ledger, click the empty box next to the summary and press a key.") -- Start here guide: numbered line in a step | wraps, no limit | first setup guide, opening the summary
ZO_CreateStringId("FURYSINVENTORYLEDGER_N3_OR_CLICK_THE_BUTTON_BELOW", "3. Or click the button below. Try it now. The summary opens next to this guide. Close it with the X to come back here.") -- Start here guide: numbered line in a step | wraps, no limit | first setup guide, opening the summary
ZO_CreateStringId("FURYSINVENTORYLEDGER_OPENS_THE_SUMMARY_OF_EVERYTHING_YOU", "Opens the summary of everything you own.\n(also /fledger)") -- LAM button tooltip, Open the summary | wraps, no limit | inventory summary
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_SUMMARY_IS_THE_LEDGER_S", "The summary is the ledger's main window. There are three ways to open it.") -- Start here guide: step intro text | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_WHAT_THE_SUMMARY_SHOWS", "What the summary shows") -- Start here guide: step title | one line, ~40 chars | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_IT_S_ONE_LONG_PAGE_SCROLL", "It's one long page. Scroll down to see it all. Here is what you'll find, from top to bottom.") -- Start here guide: step intro text | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_TILES_AT_THE_TOP_HOW_MANY", "Tiles at the top: how many items you have, your gold, and what it all sells for at a store. Small numbers show the change since yesterday.") -- Start here guide: line describing one summary section | wraps, no limit | inventory summary
ZO_CreateStringId("FURYSINVENTORYLEDGER_CURRENCIES_EVERY_KIND_OF_MONEY_YOU", "Currencies: every kind of money you have, and how much it went up or down today and this week.") -- Start here guide: line describing one summary section | wraps, no limit | inventory summary
ZO_CreateStringId("FURYSINVENTORYLEDGER_WHERE_IT_IS_HOW_MUCH_IS", "Where it is: how much is on each character, in the bank, the craft bag and your houses.") -- Start here guide: line describing one summary section | wraps, no limit | inventory summary
ZO_CreateStringId("FURYSINVENTORYLEDGER_SPACE_LEFT_FREE_SLOTS_IN_THE", "Space left: free slots in the bank, each storage coffer and the Furniture Vault.") -- Start here guide: line describing one summary section | wraps, no limit | inventory summary
ZO_CreateStringId("FURYSINVENTORYLEDGER_BY_ITEM_TYPE_AND_BY_QUALITY", "By item type and By quality: how many of each kind you own.") -- Start here guide: line describing one summary section | wraps, no limit | inventory summary
ZO_CreateStringId("FURYSINVENTORYLEDGER_SPLIT_STACKS_THE_SAME_ITEM_KEPT", "Split stacks: the same item kept in more than one place. Good for tidying up.") -- Start here guide: line describing one summary section | wraps, no limit | inventory summary
ZO_CreateStringId("FURYSINVENTORYLEDGER_GEAR_BY_SET_YOUR_SETS_HOW", "Gear by set: your sets, how many pieces, and who has them.") -- Start here guide: line describing one summary section | wraps, no limit | inventory summary
ZO_CreateStringId("FURYSINVENTORYLEDGER_CHARACTERS_EVERY_CHARACTER_HOW_MUCH_IT", "Characters: every character, how much it carries, and when it was last read.") -- Start here guide: line describing one summary section | wraps, no limit | inventory summary
ZO_CreateStringId("FURYSINVENTORYLEDGER_GREEN_NUMBERS_WENT_UP_ROSE_NUMBERS", "Green numbers went up. Rose numbers went down.") -- Start here guide: line describing one summary section | wraps, no limit | inventory summary
ZO_CreateStringId("FURYSINVENTORYLEDGER_FIND_ANYTHING_YOU_OWN", "Find anything you own") -- Start here guide: step title | one line, ~40 chars | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_THIS_IS_THE_BEST_PART_LOOKING", "This is the best part. Looking for something? Type part of its name in the Find box at the top right of the summary. The page shows every match, how many you have, and which character or bank has it. Clear the box to go back.") -- Start here guide: step intro text | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_YOU_CAN_ALSO_TYPE_FLEDGER_FIND", "You can also type /fledger find and a name in chat, for example /fledger find dreugh wax.") -- Start here guide: description text | wraps, no limit | item search by name
ZO_CreateStringId("FURYSINVENTORYLEDGER_ON_ITEM_TOOLTIPS", "On item tooltips") -- LAM header in the guide | one line, ~40 chars | item tooltip owned count
ZO_CreateStringId("FURYSINVENTORYLEDGER_WANT_TO_SEE_HOW_MANY_YOU", "Want to see how many you own every time you look at an item? Turn this on. Then rest your mouse on any item.") -- LAM description in the guide | wraps, no limit | item tooltip owned count
ZO_CreateStringId("FURYSINVENTORYLEDGER_ADDS_ONE_LINE_TO_ITEM_TOOLTIPS_2", "Adds one line to item tooltips, for example: You own 412: Bank 200, Craft Bag 212. It counts every character and account the addon has read.") -- LAM checkbox tooltip | wraps, no limit | item tooltip owned count
ZO_CreateStringId("FURYSINVENTORYLEDGER_INSTEAD_OF_ONE_LINE_THE_TOOLTIP_2", "Instead of one line, the tooltip lists each place on its own line, with a small icon for the kind of place (bag, worn, bank, craft bag, house) and its account. Up to 10 places.") -- LAM checkbox tooltip | wraps, no limit | item tooltip owned count, detailed list
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_INVENTORY_WINDOW", "The inventory window") -- Start here guide: step title | one line, ~40 chars | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_INVENTORY_WINDOW_IS_A_LIST", "The inventory window is a list of every item on every account, with filters. It can sit beside your bag or the bank, so it's always there when you need it. Pick where it shows up:") -- Start here guide: step intro text | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT_5", "The window opens on the left of your inventory.") -- LAM checkbox tooltip (dock option) | wraps, no limit | inventory window placement
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT_6", "The window opens on the left of the bank.") -- LAM checkbox tooltip (dock option) | wraps, no limit | inventory window placement
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT_7", "The window opens on the left of the guild bank.") -- LAM checkbox tooltip (dock option) | wraps, no limit | inventory window placement
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT_8", "The window opens on the left of a storage coffer in your house.") -- LAM checkbox tooltip (dock option) | wraps, no limit | inventory window placement
ZO_CreateStringId("FURYSINVENTORYLEDGER_HOW_TO_USE_IT_PICK_AN", "How to use it: pick an account and a place at the top. Click a type button like Weapons. Ctrl+click adds more types. The Slot, Weight, Quality and Trait lists take several picks. Clear puts everything back.") -- LAM description in the guide | wraps, no limit | inventory window filters
ZO_CreateStringId("FURYSINVENTORYLEDGER_REST_YOUR_MOUSE_ON_A_ROW", "Rest your mouse on a row to see the item. Double-click it to link it in chat. Right-click for more.") -- LAM description in the guide | wraps, no limit | inventory window rows
ZO_CreateStringId("FURYSINVENTORYLEDGER_OPENS_THE_INVENTORY_WINDOW_ON_ITS", "Opens the inventory window on its own.\n(also /fledger window)") -- LAM button tooltip, Open the window | wraps, no limit | inventory window
ZO_CreateStringId("FURYSINVENTORYLEDGER_GUILD_BANKS_OPTIONAL", "Guild banks (optional)") -- Start here guide: step title | one line, ~40 chars | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_LEDGER_CAN_ALSO_REMEMBER_WHAT", "The ledger can also remember what is in your guild banks. Guild bank items are kept apart from what you own: they don't count in your totals or the Excel file.") -- Start here guide: step intro text | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_ADDS_GUILD_BANKS_TO_THE_INVENTORY", "Adds Guild banks to the inventory window's Place list. A guild bank is read each time you open it, so open each guild's bank once.") -- LAM checkbox tooltip | wraps, no limit | guild bank contents
ZO_CreateStringId("FURYSINVENTORYLEDGER_AFTER_YOU_TURN_IT_ON_OPEN", "After you turn it on, open each guild's bank once. Then pick Guild banks in the window's Place list.") -- LAM description in the guide | wraps, no limit | guild bank contents
ZO_CreateStringId("FURYSINVENTORYLEDGER_WHAT_IS_IT_ALL_WORTH_OPTIONAL", "What is it all worth? (optional)") -- Start here guide: step title | one line, ~40 chars | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_LEDGER_CAN_SHOW_WHAT_YOUR", "The ledger can show what your items would sell for to other players. For that it needs a price addon you already use, like Tamriel Trade Centre. ") -- fragment: step intro, joined as X .. Y (next sentence follows) | wraps | market value, price addons
ZO_CreateStringId("FURYSINVENTORYLEDGER_YOU_DON_T_HAVE_ONE_TURNED", "You don't have one turned on right now, so this switch can wait.") -- fragment: second sentence after the price addon intro | wraps | market value, price addons
ZO_CreateStringId("FURYSINVENTORYLEDGER_YOU_HAVE_ONE_SO_YOU_CAN", "You have one, so you can try it now.") -- fragment: second sentence after the price addon intro | wraps | market value, price addons
ZO_CreateStringId("FURYSINVENTORYLEDGER_A_MARKET_VALUE_TILE_AND_COLUMN", "A Market value tile and column on the summary, and a Worth column in the inventory window. Only items that are not bound or stolen count.") -- LAM checkbox tooltip | wraps, no limit | market value of items
ZO_CreateStringId("FURYSINVENTORYLEDGER_WHICH_PRICE_ADDON_THE_PRICES_COME", "Which price addon the prices come from. Only the ones you have turned on are listed.") -- LAM dropdown tooltip | wraps, no limit | price source addon
ZO_CreateStringId("FURYSINVENTORYLEDGER_ITEMS_WITH_NO_PRICE_SAY_NO", "Items with no price say \"no price\" and are left out of the total.") -- LAM description in the guide | wraps, no limit | market value, missing prices
ZO_CreateStringId("FURYSINVENTORYLEDGER_GET_IT_INTO_EXCEL_OPTIONAL", "Get it into Excel (optional)") -- Start here guide: step title | one line, ~40 chars | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_WANT_YOUR_LIST_IN_A_SPREADSHEET", "Want your list in a spreadsheet? There are two ways.") -- Start here guide: step intro text | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_QUICK_WAY_CLICK_EXPORT_COPY_ON", "Quick way: click Export / Copy on the summary. Click Select All, press Ctrl+C, then paste into Excel.") -- LAM description in the guide | wraps, no limit | Excel export, copy window
ZO_CreateStringId("FURYSINVENTORYLEDGER_HOW_COLUMNS_ARE_SEPARATED_IN_THE_2", "How columns are separated in the text you copy. Tab pastes straight into Excel columns; comma makes CSV.") -- LAM dropdown tooltip | wraps, no limit | copy separator tab or comma
ZO_CreateStringId("FURYSINVENTORYLEDGER_FULL_FILE_WINDOWS_GET_THE_FREE", "Full file (Windows): get the free Windows tools once. Then click Prepare the Excel file, and run ExportToExcel.cmd from the tools folder. The file lands on your Desktop.") -- LAM description in the guide | wraps, no limit | Excel export, Windows tools
ZO_CreateStringId("FURYSINVENTORYLEDGER_BUILDS_THE_FULL_LIST_FOR_THE_2", "Builds the full list for the Windows tools, then asks before it reloads the interface so the game writes it to your PC. Click it each time you want a fresh file.") -- LAM button tooltip | wraps, no limit | Excel export, reloads the UI
ZO_CreateStringId("FURYSINVENTORYLEDGER_YOU_RE_ALL_SET", "You're all set") -- Start here guide: step title | one line, ~40 chars | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_ITEM_TOOLTIPS", "item tooltips") -- list item: joined with commas after You turned on | short, inline | features turned on in the guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_WINDOW_BESIDE_THE_BAG", "window beside the bag") -- list item: joined with commas after You turned on | short, inline | features turned on in the guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_WINDOW_BESIDE_THE_BANK", "window beside the bank") -- list item: joined with commas after You turned on | short, inline | features turned on in the guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_WINDOW_BESIDE_THE_GUILD_BANK", "window beside the guild bank") -- list item: joined with commas after You turned on | short, inline | features turned on in the guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_WINDOW_BESIDE_HOUSE_STORAGE", "window beside house storage") -- list item: joined with commas after You turned on | short, inline | features turned on in the guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_GUILD_BANKS_2", "guild banks") -- list item: joined with commas after You turned on | short, inline | features turned on in the guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_MARKET_VALUE_2", "market value") -- list item: joined with commas after You turned on | short, inline | features turned on in the guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_YOU_TURNED_NO_EXTRAS_ON_AND", "You turned no extras on, and that's fine: the summary works without them. Click Back to try one.") -- Start here guide: last step text | wraps, no limit | features turned on
ZO_CreateStringId("FURYSINVENTORYLEDGER_YOU_TURNED_ON", "You turned on: ") -- fragment: joined as X .. list of features .. Y | wraps | features turned on
ZO_CreateStringId("FURYSINVENTORYLEDGER_NOTHING_HERE_NEEDS_A_RELOAD", ". Nothing here needs a reload.") -- fragment: joined as X .. list of features .. Y (starts with a period) | wraps | features turned on
ZO_CreateStringId("FURYSINVENTORYLEDGER_NEXT_LOG_IN_ON_EACH_CHARACTER", "Next: log in on each character once, and open your house storage once. Then type /fledger.") -- LAM description in the last guide step | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_OPENS_THE_SUMMARY_OF_EVERYTHING_YOU_2", "Opens the summary of everything you own.\n(also /fledger, or a key you bind)") -- LAM button tooltip, Open the summary | wraps, no limit | inventory summary
ZO_CreateStringId("FURYSINVENTORYLEDGER_OPEN_SETTINGS", "Open settings") -- LAM button, width half | ~14 chars, cut off | open addon settings
ZO_CreateStringId("FURYSINVENTORYLEDGER_OPENS_INVENTORY_LEDGER_SETTINGS_WHERE_EVERY", "Opens Inventory Ledger settings, where every feature has its own box with all its details.\n(also /fledger settings)") -- LAM button tooltip, Open settings | wraps, no limit | addon settings
ZO_CreateStringId("FURYSINVENTORYLEDGER_ONE_PAGE_ON_HOW_THE_LEDGER", "One page on how the ledger works: what it lists, the summary and getting it out of the game.\n(also /fledger guide)") -- LAM button tooltip, How the ledger works | wraps, no limit | inventory ledger help
ZO_CreateStringId("FURYSINVENTORYLEDGER_WANT_THIS_GUIDE_AGAIN_LATER_CLICK", "Want this guide again later? Click Start here in the summary's title bar, or type /fledger start.") -- LAM description in the last guide step | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_FURY_S_INVENTORY_LEDGER_START_HERE", "Fury's Inventory Ledger: Start here") -- Start here guide window title | one line, ~45 chars | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_COUNTED_PLACED_FURNITURE_IN", "Counted <<1>> placed furniture in <<2>>.") -- chat line | no limit | <<1>> = count, <<2>> = house name, placed furniture
ZO_CreateStringId("FURYSINVENTORYLEDGER_IN_GAME_COPY_WILL_USE_SEPARATORS", "In-game copy will use <<1>> separators.") -- chat line | no limit | <<1>> = tab or comma, copy separator
ZO_CreateStringId("FURYSINVENTORYLEDGER_USAGE_FLEDGER_SEP_TAB_OR_FLEDGER", "Usage: /fledger sep tab   or   /fledger sep comma") -- chat line | no limit | slash command usage, copy separator
ZO_CreateStringId("FURYSINVENTORYLEDGER_COMMANDS", " commands:") -- fragment: joined as addon title .. v .. version .. X | chat help header | slash commands
ZO_CreateStringId("FURYSINVENTORYLEDGER_FLEDGER_OPEN_THE_SUMMARY", "/fledger  open the summary") -- chat help line: command, two spaces, description | no limit | slash commands
ZO_CreateStringId("FURYSINVENTORYLEDGER_FLEDGER_START_THE_START_HERE_GUIDE", "/fledger start  the Start here guide: the first setup, one step at a time") -- chat help line: command, two spaces, description | no limit | slash commands
ZO_CreateStringId("FURYSINVENTORYLEDGER_FLEDGER_GUIDE_HOW_THE_LEDGER_WORKS", "/fledger guide  how the ledger works, in one page") -- chat help line: command, two spaces, description | no limit | slash commands
ZO_CreateStringId("FURYSINVENTORYLEDGER_FLEDGER_FIND_WORDS_WHERE_AN_ITEM", "/fledger find WORDS  where an item or set is, across every character and account") -- chat help line: command, two spaces, description | no limit | slash commands
ZO_CreateStringId("FURYSINVENTORYLEDGER_FLEDGER_WINDOW_THE_INVENTORY_WINDOW_EVERY", "/fledger window  the inventory window: every item on every account, with filters") -- chat help line: command, two spaces, description | no limit | slash commands
ZO_CreateStringId("FURYSINVENTORYLEDGER_FLEDGER_COPY_OPEN_THE_COPY_WINDOW", "/fledger copy  open the copy window (Excel-ready)") -- chat help line: command, two spaces, description | no limit | slash commands
ZO_CreateStringId("FURYSINVENTORYLEDGER_FLEDGER_EXPORT_PREPARE_THE_FULL_EXCEL", "/fledger export  prepare the full Excel file for the Windows tools (asks before it reloads)") -- chat help line: command, two spaces, description | no limit | slash commands
ZO_CreateStringId("FURYSINVENTORYLEDGER_FLEDGER_SCAN_RESCAN_EVERYTHING_READABLE_RIGHT", "/fledger scan  rescan everything readable right now") -- chat help line: command, two spaces, description | no limit | slash commands
ZO_CreateStringId("FURYSINVENTORYLEDGER_FLEDGER_CHARS_LIST_SCANNED_CHARACTERS_AND", "/fledger chars  list scanned characters and who's still missing") -- chat help line: command, two spaces, description | no limit | slash commands
ZO_CreateStringId("FURYSINVENTORYLEDGER_FLEDGER_FORGET_NAME_DROP_A_DELETED", "/fledger forget NAME  drop a deleted character") -- chat help line: command, two spaces, description | no limit | slash commands
ZO_CreateStringId("FURYSINVENTORYLEDGER_FLEDGER_SEP_TAB_FLEDGER_SEP_COMMA", "/fledger sep tab, /fledger sep comma  separator for the copy window") -- chat help line: command, two spaces, description | no limit | slash commands
ZO_CreateStringId("FURYSINVENTORYLEDGER_FLEDGER_SETTINGS_OPEN_THE_SETTINGS_OR", "/fledger settings  open the settings (or the gear on either window)") -- chat help line: command, two spaces, description | no limit | slash commands
ZO_CreateStringId("FURYSINVENTORYLEDGER_FLEDGER_TOOLS_GET_THE_WINDOWS_TOOLS", "/fledger tools  get the Windows tools (Excel export) from GitHub") -- chat help line: command, two spaces, description | no limit | slash commands
ZO_CreateStringId("FURYSINVENTORYLEDGER_EXPORT_COPY", " - Export / Copy") -- fragment: window title suffix after addon name, also Copy button 170 px no shrink | ~20 chars | export window
ZO_CreateStringId("FURYSINVENTORYLEDGER_NEW_HERE_A_SHORT_GUIDE_THROUGH", "New here? A short guide through the first setup: item tooltips, filling the list and getting it into Excel.\n(also /fledger start)") -- LAM button tooltip, Start here | wraps, no limit | first setup guide
ZO_CreateStringId("FURYSINVENTORYLEDGER_TAMRIEL_TRADE_CENTRE_SALE_AVERAGE_OR", "Tamriel Trade Centre sale average, or its suggested price for items with no recent sales") -- summary note after Market value: | wraps, one line ideal | price source Tamriel Trade Centre
ZO_CreateStringId("FURYSINVENTORYLEDGER_AVERAGE_SALE_PRICE", " average sale price") -- fragment: joined as price addon name .. X | short, inline | price source
ZO_CreateStringId("FURYSINVENTORYLEDGER_MARKET_VALUE_NEEDS_TAMRIEL_TRADE_CENTRE", "Market value needs Tamriel Trade Centre, or LibPrice with Master Merchant or Arkadius' Trade Tools.") -- note text when no price addon is on | wraps, no limit | market value, price addons
ZO_CreateStringId("FURYSINVENTORYLEDGER_PRICES_ARE_OUT_OF_DATE_TAMRIEL", "Prices are out of date: Tamriel Trade Centre prices were downloaded <<1>> days ago. Run the TTC Client to update them.") -- warning line on the summary | wraps, one line ideal | outdated TTC prices
ZO_CreateStringId("FURYSINVENTORYLEDGER_OTHER", "Other") -- item type name in summary tables | short, ~15 chars | items with no type
ZO_CreateStringId("FURYSINVENTORYLEDGER_LOG_IN_TO_FILL", "log in to fill") -- table cell in Space left | ~20 chars | storage space not read yet
ZO_CreateStringId("FURYSINVENTORYLEDGER_FREE_OF_2", "<<1>> free of <<2>>") -- table cell in Space left | ~20 chars | free slots
ZO_CreateStringId("FURYSINVENTORYLEDGER_SHOWING_THE_FIRST_ADD_A_WORD", "Showing the first <<1>>. Add a word to narrow it.") -- summary section note next to a heading | one line | item search results
ZO_CreateStringId("FURYSINVENTORYLEDGER_CLEAR_THE_BOX_TO_GO_BACK", "Clear the box to go back to the summary") -- summary section note next to a heading | one line | item search results
ZO_CreateStringId("FURYSINVENTORYLEDGER_MATCHES_ITEMS_FOR_2", "<<1>> matches, <<2>> items for \"<<3>>\"") -- summary section heading | one line | item search results, <<3>> = search text
ZO_CreateStringId("FURYSINVENTORYLEDGER_NOTHING_YOU_OWN_MATCHES_IT_SEARCHES", "Nothing you own matches. It searches item names and set names on every character and account read so far.") -- summary label under search | one line, 24 px high | item search no results
ZO_CreateStringId("FURYSINVENTORYLEDGER_CLEAR_THE_BOX_TO_SEE_WHAT", "Clear the box to see what is still to read.") -- summary label under search | one line | item search no results
ZO_CreateStringId("FURYSINVENTORYLEDGER_ITEM", "Item") -- column header, 280-300 px | ~25 chars | item list
ZO_CreateStringId("FURYSINVENTORYLEDGER_TYPE_OR_SET", "Type or set") -- column header, 190 px | ~16 chars | item type or set
ZO_CreateStringId("FURYSINVENTORYLEDGER_WHERE", "Where") -- column header, 470 px | roomy | item location
ZO_CreateStringId("FURYSINVENTORYLEDGER_GOLD_OVER_TIME", "Gold over time") -- summary section heading | one line | gold history chart
ZO_CreateStringId("FURYSINVENTORYLEDGER_SAVED_DAYS_TO", "<<1>> saved days, <<2>> to <<3>>") -- summary section note next to a heading | one line | gold history, <<2>>/<<3>> = dates
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_CHART_STARTS_ON_YOUR_SECOND", "The chart starts on your second day with the addon. One total is saved per day you play.") -- summary label | one line | gold history chart
ZO_CreateStringId("FURYSINVENTORYLEDGER_EACH_BAR_IS_ONE_SAVED_DAY", "Each bar is one saved day, oldest on the left; today is gold. Bars run from your lowest to your highest total.") -- chart caption, font 16, 18 px high | one line, plot width | gold history chart
ZO_CreateStringId("FURYSINVENTORYLEDGER_OF_CHARACTERS_READ", "<<1>>  -  <<2>> of <<3>> characters read") -- summary window subtitle | one line | <<1>> = account, characters read
ZO_CreateStringId("FURYSINVENTORYLEDGER_SINCE", " since ") -- fragment: joined as +N .. X .. yesterday or date | tile subtext, short | change since yesterday
ZO_CreateStringId("FURYSINVENTORYLEDGER_YESTERDAY", "yesterday") -- word: after since / vs in tiles and column headers | very short | change since yesterday
ZO_CreateStringId("FURYSINVENTORYLEDGER_ITEMS", "Items") -- summary tile label and column header 120 px | ~14 chars | item totals
ZO_CreateStringId("FURYSINVENTORYLEDGER_DIFFERENT_ITEMS", "Different items") -- summary tile label | tight, ~18 chars | unique items count
ZO_CreateStringId("FURYSINVENTORYLEDGER_STACKS", "Stacks") -- summary tile label and column header 110 px | ~12 chars | item stacks
ZO_CreateStringId("FURYSINVENTORYLEDGER_VENDOR_VALUE", "Vendor value") -- summary tile label and column header 150 px | ~18 chars | vendor sell value
ZO_CreateStringId("FURYSINVENTORYLEDGER_READING_PRICES", "reading prices") -- summary tile subtext | short, ~20 chars | market value loading
ZO_CreateStringId("FURYSINVENTORYLEDGER_DAYS_OLD", "<<1>> days old") -- summary tile subtext | short, ~20 chars | outdated market prices
ZO_CreateStringId("FURYSINVENTORYLEDGER_CHARACTERS_READ", "Characters read") -- summary tile label | tight, ~18 chars | characters scanned
ZO_CreateStringId("FURYSINVENTORYLEDGER_LOG_IN_ON_THE_REST", "log in on the rest") -- summary tile subtext | short, ~20 chars | characters not scanned
ZO_CreateStringId("FURYSINVENTORYLEDGER_ALL_READ", "all read") -- summary tile subtext | short, ~20 chars | characters scanned
ZO_CreateStringId("FURYSINVENTORYLEDGER_MARKET_VALUE_3", "Market value: ") -- fragment: joined as X .. price source text .. Y | one line, small font | market value
ZO_CreateStringId("FURYSINVENTORYLEDGER_ONLY_UNBOUND_ITEMS_THAT_ARE_NOT", ". Only unbound items that are not stolen count.") -- fragment: joined as X .. price source text .. Y (starts with a period) | one line | market value
ZO_CreateStringId("FURYSINVENTORYLEDGER_KINDS_OF_ITEM_HAVE_NO_PRICE", "<<1>> kinds of item have no price and are left out of the total. The inventory window shows them as \"no price\".") -- summary warning label, small font | one line, wraps | market value, missing prices
ZO_CreateStringId("FURYSINVENTORYLEDGER_CHARACTERS", "<<1>> characters") -- table cell, What column 220 px | ~25 chars | Still to read list
ZO_CreateStringId("FURYSINVENTORYLEDGER_LOG_IN_ONCE_ON_EACH", "Log in once on each: ") -- fragment: joined as X .. character names | 700 px cell | Still to read list
ZO_CreateStringId("FURYSINVENTORYLEDGER_STORAGE_COFFERS", "<<1>> storage coffers") -- table cell, What column 220 px | ~25 chars | Still to read list, house storage
ZO_CreateStringId("FURYSINVENTORYLEDGER_OPEN_EACH_ONE_ONCE_IN_YOUR", "Open each one once in your house: ") -- fragment: joined as X .. coffer names | 700 px cell | Still to read list, house storage
ZO_CreateStringId("FURYSINVENTORYLEDGER_OPEN_IT_ONCE_IN_ANY_HOUSE", "Open it once in any house you own.") -- table cell, How to add it column 700 px | roomy | Still to read list, Furniture Vault
ZO_CreateStringId("FURYSINVENTORYLEDGER_PLACED_FURNITURE", "Placed furniture") -- table cell, What column 220 px | ~25 chars | Still to read list, house furniture
ZO_CreateStringId("FURYSINVENTORYLEDGER_OF_YOUR_HOUSES_READ_VISIT_THE", "<<1>> of your <<2>> houses read. Visit the others once to count their furniture.") -- table cell, How to add it column 700 px | roomy | Still to read list, house furniture
ZO_CreateStringId("FURYSINVENTORYLEDGER_STILL_TO_READ", "Still to read") -- summary section heading | one line | Still to read list
ZO_CreateStringId("FURYSINVENTORYLEDGER_THIS_LIST_GETS_SHORTER_AS_YOU", "This list gets shorter as you go") -- summary section note next to a heading | one line | Still to read list
ZO_CreateStringId("FURYSINVENTORYLEDGER_WHAT", "What") -- column header, 220 px | ~25 chars | Still to read list
ZO_CreateStringId("FURYSINVENTORYLEDGER_HOW_TO_ADD_IT", "How to add it") -- column header, 700 px | roomy | Still to read list
ZO_CreateStringId("FURYSINVENTORYLEDGER_CHANGE_NOW_MINUS_YOUR_SAVED_TOTAL", "Change = now minus your saved total from that day") -- summary section note next to a heading | one line | currency change
ZO_CreateStringId("FURYSINVENTORYLEDGER_CHANGE_COLUMNS_FILL_IN_FROM_TOMORROW", "Change columns fill in from tomorrow") -- summary section note next to a heading | one line | currency change
ZO_CreateStringId("FURYSINVENTORYLEDGER_CURRENCIES", "Currencies") -- summary section heading | one line | currencies
ZO_CreateStringId("FURYSINVENTORYLEDGER_CURRENCY", "Currency") -- column header, 260 px | ~30 chars | currencies
ZO_CreateStringId("FURYSINVENTORYLEDGER_ON_CHARACTERS", "On characters") -- column header, 140 px | ~16 chars | currencies
ZO_CreateStringId("FURYSINVENTORYLEDGER_TOTAL", "Total") -- column header, 90-140 px | ~11 chars | totals
ZO_CreateStringId("FURYSINVENTORYLEDGER_VS", "vs ") -- fragment: column header joined as X .. yesterday / 7 days / date, 110 px | very tight | currency change
ZO_CreateStringId("FURYSINVENTORYLEDGER_N7_DAYS", "7 days") -- word: after vs in a column header, 110 px | very tight | currency change
ZO_CreateStringId("FURYSINVENTORYLEDGER_SHARE_OF_ITEMS", "Share of items") -- column header, 130-150 px | tight, ~15 chars | share of all items
ZO_CreateStringId("FURYSINVENTORYLEDGER_WHERE_IT_IS", "Where it is") -- summary section heading | one line | item location
ZO_CreateStringId("FURYSINVENTORYLEDGER_LOCATION", "Location") -- first column header, 250 px | ~28 chars | item location
ZO_CreateStringId("FURYSINVENTORYLEDGER_SPACE_LEFT", "Space left") -- summary section heading | one line | bank and storage space
ZO_CreateStringId("FURYSINVENTORYLEDGER_COFFERS_AND_THE_FURNITURE_VAULT_UPDATE", "Coffers and the Furniture Vault update when opened") -- summary section note next to a heading | one line | bank and storage space
ZO_CreateStringId("FURYSINVENTORYLEDGER_FILLS_IN_THE_NEXT_TIME_EACH", "Fills in the next time each place is read: log in, and open each coffer once.") -- summary label | one line | bank and storage space
ZO_CreateStringId("FURYSINVENTORYLEDGER_PLACE", "Place") -- column header, 400 px | roomy | bank and storage space
ZO_CreateStringId("FURYSINVENTORYLEDGER_USED", "Used") -- column header, 170 px | ~20 chars | bank and storage space
ZO_CreateStringId("FURYSINVENTORYLEDGER_SLOTS", "Slots") -- column header, 170 px | ~20 chars | bank and storage space
ZO_CreateStringId("FURYSINVENTORYLEDGER_FREE", "Free") -- column header, 180 px | ~20 chars | bank and storage space
ZO_CreateStringId("FURYSINVENTORYLEDGER_BY_ITEM_TYPE", "By item type") -- summary section heading | one line | items by type
ZO_CreateStringId("FURYSINVENTORYLEDGER_TYPES", "<<1>> types") -- summary section note next to a heading | short | items by type
ZO_CreateStringId("FURYSINVENTORYLEDGER_ITEM_TYPE", "Item type") -- first column header, 250 px | ~28 chars | items by type
ZO_CreateStringId("FURYSINVENTORYLEDGER_BY_QUALITY", "By quality") -- summary section heading | one line | items by quality
ZO_CreateStringId("FURYSINVENTORYLEDGER_QUALITY_2", "Quality") -- first column header, 250 px | ~28 chars | items by quality
ZO_CreateStringId("FURYSINVENTORYLEDGER_MOST_OWNED_TOP", "Most owned (top <<1>>)") -- summary section heading | one line | most owned items
ZO_CreateStringId("FURYSINVENTORYLEDGER_TYPE_2", "Type") -- column header in Most owned items table | 190 px, ~20 chars | inventory item types
ZO_CreateStringId("FURYSINVENTORYLEDGER_KEPT_IN", "Kept in") -- column header in Most owned items table (list of places) | 320 px | inventory storage places
ZO_CreateStringId("FURYSINVENTORYLEDGER_SPLIT_STACKS", "Split stacks") -- section title in Summary window | one line, wide | same item stacked in several places
ZO_CreateStringId("FURYSINVENTORYLEDGER_OF_MOST_PLACES_FIRST", "<<1>> of <<2>>, most places first") -- section subtitle, <<1>> shown of <<2>> items | one line (guess) | split stacks list
ZO_CreateStringId("FURYSINVENTORYLEDGER_THE_SAME_STACKABLE_ITEM_KEPT_IN", "The same stackable item kept in more than one place") -- section subtitle under Split stacks | one line (guess) | inventory storage places
ZO_CreateStringId("FURYSINVENTORYLEDGER_NOTHING_IS_SPLIT_ACROSS_PLACES_EVERY", "Nothing is split across places. Every stackable item sits in one spot.") -- empty-list text in Summary window | full window width | split stacks
ZO_CreateStringId("FURYSINVENTORYLEDGER_PLACES", "Places") -- column header, number of places | 80 px right aligned, ~10 chars | split stacks
ZO_CreateStringId("FURYSINVENTORYLEDGER_GEAR_BY_SET", "Gear by set") -- section title in Summary window | one line, wide | gear sets
ZO_CreateStringId("FURYSINVENTORYLEDGER_OF_SETS_TYPE_A_SET_NAME", "<<1>> of <<2>> sets. Type a set name in Find for the rest.") -- section subtitle, <<1>> shown of <<2>> sets; Find is the search box | one line (guess) | gear sets
ZO_CreateStringId("FURYSINVENTORYLEDGER_TYPE_A_SET_NAME_IN_FIND", "Type a set name in Find to see each piece") -- section subtitle under Gear by set; Find is the search box | one line (guess) | gear sets
ZO_CreateStringId("FURYSINVENTORYLEDGER_NO_SET_PIECES_READ_YET", "No set pieces read yet.") -- empty-list text in Summary window | full window width | gear sets
ZO_CreateStringId("FURYSINVENTORYLEDGER_SET_2", "Set") -- column header, set name | 300 px | gear sets
ZO_CreateStringId("FURYSINVENTORYLEDGER_PIECES", "Pieces") -- column header, piece count | 90 px right aligned, ~11 chars | gear sets
ZO_CreateStringId("FURYSINVENTORYLEDGER_WHO_HOLDS_THEM", "Who holds them") -- column header, characters or storage holding the pieces | 530 px | gear sets
ZO_CreateStringId("FURYSINVENTORYLEDGER_DELETED_FLEDGER_FORGET", "Deleted? /fledger forget ") -- fragment: table cell, joined as X .. character name (keep trailing space) | 220 px column | deleted characters
ZO_CreateStringId("FURYSINVENTORYLEDGER_NOT_READ_YET_LOG_IN_ONCE", "Not read yet - log in once") -- table cell in the Last read column | 220 px, ~27 chars | characters not scanned yet
ZO_CreateStringId("FURYSINVENTORYLEDGER_CHARACTERS_2", "Characters") -- section title in Summary window | one line, wide | account characters
ZO_CreateStringId("FURYSINVENTORYLEDGER_CHARACTER", "Character") -- column header, character name | 230 px | account characters
ZO_CreateStringId("FURYSINVENTORYLEDGER_CARRIED", "Carried") -- column header, items in the bag | 90 px right aligned, ~11 chars | inventory counts
ZO_CreateStringId("FURYSINVENTORYLEDGER_BAG_SPACE", "Bag space") -- column header, used/max bag slots | 150 px right aligned | inventory counts
ZO_CreateStringId("FURYSINVENTORYLEDGER_EQUIPPED", "Equipped") -- column header, items worn | narrow column, ~11 chars (guess) | inventory counts
ZO_CreateStringId("FURYSINVENTORYLEDGER_LAST_READ", "Last read") -- column header, time the character was last scanned | 220 px right aligned | account characters
ZO_CreateStringId("FURYSINVENTORYLEDGER_OTHER_CHARACTERS_SHOW_WHAT_THEY_HELD", "Other characters show what they held at their last logout. Coffers and the Furniture Vault update when opened, placed furniture when you visit the house.") -- muted note under the Characters table | one line, wide window, may run long | data freshness, housing storage

-- Texts on buttons and titles set in the XML files
ZO_CreateStringId("FURYSINVENTORYLEDGER_PREV", "< Prev") -- button in the copy window, 120 px | tight, ~14 chars | page navigation
ZO_CreateStringId("FURYSINVENTORYLEDGER_NEXT", "Next >") -- button in the copy window, 120 px | tight, ~14 chars | page navigation
ZO_CreateStringId("FURYSINVENTORYLEDGER_SELECT_ALL", "Select All") -- button in the copy window, 160 px | tight, ~18 chars | copy text to Excel
ZO_CreateStringId("FURYSINVENTORYLEDGER_SUMMARY", "Summary") -- button in the copy window, 140 px, also Controls > key name | tight, ~16 chars | inventory summary
ZO_CreateStringId("FURYSINVENTORYLEDGER_REFRESH", "Refresh") -- button in Summary window | 140 px, no shrink, ~17 chars | refresh data
ZO_CreateStringId("FURYSINVENTORYLEDGER_CLEAR", "Clear") -- button, 80 px wide | very tight, ~9 chars | clears all filters
ZO_CreateStringId("FURYSINVENTORYLEDGER_SET_NAMES_ONLY", "Set names only") -- checkbox label right of the Find box, font 16 | ~18 chars | item search, sets only

-- Place names on screen (the saved data and the exports keep the English names)
ZO_CreateStringId("FURYSINVENTORYLEDGER_LOC_CHARACTER", "Character") -- place name in item tooltips and lists | short | storage place type
ZO_CreateStringId("FURYSINVENTORYLEDGER_LOC_COMPANION", "Companion") -- place name in item tooltips and lists | short | storage place type
ZO_CreateStringId("FURYSINVENTORYLEDGER_LOC_BANK", "Bank") -- place name in item tooltips and lists | short | storage place type
ZO_CreateStringId("FURYSINVENTORYLEDGER_LOC_CRAFT_BAG", "Craft Bag") -- place name in item tooltips and lists | short | storage place type
ZO_CreateStringId("FURYSINVENTORYLEDGER_LOC_HOUSE_STORAGE", "House Storage") -- place name in item tooltips and lists | short | storage place type
ZO_CreateStringId("FURYSINVENTORYLEDGER_LOC_FURNITURE_VAULT", "Furniture Vault") -- place name in item tooltips and lists | short | storage place type
ZO_CreateStringId("FURYSINVENTORYLEDGER_LOC_PLACED_IN_HOUSE", "Placed in House") -- place name in item tooltips and lists | short | storage place type
ZO_CreateStringId("FURYSINVENTORYLEDGER_COMMA_SEPARATED", "comma-separated") -- short name of the copy separator, used in a copy window note | short, inline | Excel export

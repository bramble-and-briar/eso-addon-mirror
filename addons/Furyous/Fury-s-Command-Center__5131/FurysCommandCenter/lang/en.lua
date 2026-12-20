-- Fury's Command Center: every text players see, in English.
-- Translations go in lang/<language>.lua (de, fr, ...) as
--   SafeAddString(ID, "translated text", 1)
-- The manifest loads this file first, then lang/$(language).lua.

-- Key names in Controls
ZO_CreateStringId("SI_BINDING_NAME_FURYSCOMMANDCENTER_VIEW", "Open or close Fury's Command Center") -- Controls > key name | ~40 chars | open or close the Command Center window
ZO_CreateStringId("SI_BINDING_NAME_FURYSCOMMANDCENTER_STRIP", "Show or hide the Command Center strip") -- Controls > key name | ~40 chars | show or hide the strip (icon bar)

ZO_CreateStringId("FURYSCOMMANDCENTER_LEFT_CLICK_OPENS_RIGHT_CLICK_FOR", "\nLeft-click opens, right-click for settings.") -- tooltip line after an addon name on a strip button | long, wraps | mouse clicks on the strip
ZO_CreateStringId("FURYSCOMMANDCENTER_FURY_OPENS_THE_COMMAND_CENTER_ON", "/fury opens the Command Center on the tab you last used (/fury bridge, /fury addons), /fury strip shows or hides the strip, /fury inbox opens the inbox, /fury stealth turns Stealth mode on or off, /fury start opens the Start here guide, /fury settings opens its page in Settings > Addons. The first two and Stealth mode have a key in Controls > Fury's Addons.") -- chat help text for /fury | no limit | slash commands and keybinds
ZO_CreateStringId("FURYSCOMMANDCENTER_WELCOME_TO_FURY_S_COMMAND_CENTER", "Welcome to Fury's Command Center. The strip shows your Fury addons and what needs you; left-click an icon to open, right-click for that addon's settings, Shift+click for more. ") -- chat welcome line, help text follows | no limit | first start
ZO_CreateStringId("FURYSCOMMANDCENTER_NOW", "now") -- time in an Inbox row | tight, ~8 chars | message age
ZO_CreateStringId("FURYSCOMMANDCENTER_M_AGO", "m ago") -- fragment: number .. X (minutes ago, Inbox row) | tight, ~10 chars | message age
ZO_CreateStringId("FURYSCOMMANDCENTER_H_AGO", "h ago") -- fragment: number .. X (hours ago, Inbox row) | tight, ~10 chars | message age
ZO_CreateStringId("FURYSCOMMANDCENTER_BAG_ALMOST_FULL", "Bag almost full") -- built in tile name (Bridge row, strip tooltip, Tile: checkbox) | ~30 chars | inventory space
ZO_CreateStringId("FURYSCOMMANDCENTER_OF_BAG_SLOTS_FREE", "%d of %d bag slots free") -- tile status line, two numbers | ~45 chars | inventory space
ZO_CreateStringId("FURYSCOMMANDCENTER_LIGHTS_UP_AT_FREE_BAG_SLOTS", "Lights up at %d free bag slots or fewer. Now: %d free. Click to open your inventory.") -- tile tooltip | long, wraps | inventory space
ZO_CreateStringId("FURYSCOMMANDCENTER_GEAR_NEEDS_REPAIR", "Gear needs repair") -- built in tile name (Bridge row, strip tooltip, Tile: checkbox) | ~30 chars | gear durability, repair
ZO_CreateStringId("FURYSCOMMANDCENTER_GEAR_IN_GOOD_REPAIR", "Gear in good repair") -- tile status line | ~45 chars | gear durability
ZO_CreateStringId("FURYSCOMMANDCENTER_AT_OR_LESS", "%d %s at %d%% or less") -- tile status line: count, piece/pieces, percent | ~45 chars | gear durability
ZO_CreateStringId("FURYSCOMMANDCENTER_PIECE", "piece") -- word inserted into the status line, one item | short | gear durability
ZO_CreateStringId("FURYSCOMMANDCENTER_PIECES", "pieces") -- word inserted into the status line, several items | short | gear durability
ZO_CreateStringId("FURYSCOMMANDCENTER_WORN_ARMOR_AT_CONDITION_OR_LESS", "Worn armor at %d%% condition or less. None right now.") -- tile tooltip | long, wraps | armor durability
ZO_CreateStringId("FURYSCOMMANDCENTER_NEEDS_REPAIR", "Needs repair:") -- first line of a tile tooltip, item list follows | ~40 chars | gear repair
ZO_CreateStringId("FURYSCOMMANDCENTER_WEAPON_CHARGE_LOW", "Weapon charge low") -- built in tile name (Bridge row, strip tooltip, Tile: checkbox) | ~30 chars | weapon enchantment charge
ZO_CreateStringId("FURYSCOMMANDCENTER_WEAPONS_CHARGED", "Weapons charged") -- tile status line | ~45 chars | weapon enchantment charge
ZO_CreateStringId("FURYSCOMMANDCENTER_AT_CHARGE_OR_LESS", "%d %s at %d%% charge or less") -- tile status line: count, weapon/weapons, percent | ~45 chars | weapon enchantment charge
ZO_CreateStringId("FURYSCOMMANDCENTER_WEAPON", "weapon") -- word inserted into the status line, one item | short | weapon charge
ZO_CreateStringId("FURYSCOMMANDCENTER_WEAPONS", "weapons") -- word inserted into the status line, several items | short | weapon charge
ZO_CreateStringId("FURYSCOMMANDCENTER_WEAPON_ENCHANTMENTS_AT_CHARGE_OR_LESS", "Weapon enchantments at %d%% charge or less, on both bars. None right now.") -- tile tooltip | long, wraps | weapon enchantment charge, front and back bar
ZO_CreateStringId("FURYSCOMMANDCENTER_CHARGE_LOW", "Charge low:") -- first line of a tile tooltip, item list follows | ~40 chars | weapon charge
ZO_CreateStringId("FURYSCOMMANDCENTER_RECHARGE_WITH_A_SOUL_GEM_FROM", "Recharge with a soul gem from your inventory.") -- last line of a tile tooltip | long, wraps | soul gems, recharging weapons
ZO_CreateStringId("FURYSCOMMANDCENTER_UNREAD_MAIL", "Unread mail") -- built in tile name (Bridge row, strip tooltip, Tile: checkbox) | ~30 chars | in game mail
ZO_CreateStringId("FURYSCOMMANDCENTER_NO_UNREAD_MAIL", "No unread mail") -- tile status line | ~45 chars | in game mail
ZO_CreateStringId("FURYSCOMMANDCENTER_UNREAD", "%d unread %s") -- tile status line: count, mail/mails | ~45 chars | in game mail
ZO_CreateStringId("FURYSCOMMANDCENTER_MAIL", "mail") -- word inserted into the status line, one item | short | in game mail
ZO_CreateStringId("FURYSCOMMANDCENTER_MAILS", "mails") -- word inserted into the status line, several items | short | in game mail
ZO_CreateStringId("FURYSCOMMANDCENTER_MAIL_YOU_HAVEN_T_OPENED_YET", "Mail you haven't opened yet. Click to open your mail.") -- tile tooltip | long, wraps | in game mail
ZO_CreateStringId("FURYSCOMMANDCENTER_RIDING_LESSON_READY", "Riding lesson ready") -- tile name and Bridge timeline row | ~30 chars, also after Tile: in a checkbox | riding skill training
ZO_CreateStringId("FURYSCOMMANDCENTER_NO_RIDING_LESSON_YET", "No riding lesson yet") -- tile status line | ~45 chars | riding skill training
ZO_CreateStringId("FURYSCOMMANDCENTER_THIS_CHARACTER_CAN_TAKE_ITS_NEXT", "This character can take its next riding lesson at a stablemaster.") -- tile tooltip | long, wraps | riding skill training at a stablemaster
ZO_CreateStringId("FURYSCOMMANDCENTER_SKILL_POINTS_TO_SPEND", "Skill points to spend") -- built in tile name (Bridge row, strip tooltip, Tile: checkbox) | ~30 chars | unspent skill points
ZO_CreateStringId("FURYSCOMMANDCENTER_EVERY_SKILL_POINT_SPENT", "Every skill point spent") -- tile status line | ~45 chars | skill points
ZO_CreateStringId("FURYSCOMMANDCENTER_SKILL_TO_SPEND", "%d skill %s to spend") -- tile status line: count, point/points | ~45 chars | skill points
ZO_CreateStringId("FURYSCOMMANDCENTER_POINT", "point") -- word inserted into the status line, one item | short | skill points
ZO_CreateStringId("FURYSCOMMANDCENTER_POINTS", "points") -- word inserted into the status line, several items | short | skill points
ZO_CreateStringId("FURYSCOMMANDCENTER_SKILL_POINTS_THIS_CHARACTER_HASN_T", "Skill points this character hasn't spent yet. Click to open Skills.") -- tile tooltip | long, wraps | skill points
ZO_CreateStringId("FURYSCOMMANDCENTER_BUILT_IN_TILES_THAT_NEED_NO", "Built-in tiles that need no other addon. Pick them in Settings > Addons > Fury's Command Center.") -- about text on the Command Center card (Addons tab) | long, wraps | built in tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_URGENT", "Urgent") -- level badge word in Bridge rows | tight, ~10 chars | priority of an item that needs you
ZO_CreateStringId("FURYSCOMMANDCENTER_URGENT_SOMETHING_IS_WRONG_OR_SOMEONE", "Urgent: something is wrong, or someone is waiting on you.") -- tooltip on the Urgent badge | long, wraps | priority levels
ZO_CreateStringId("FURYSCOMMANDCENTER_TO_DO", "To do") -- level badge word in Bridge rows | tight, ~10 chars | priority of an item that needs you
ZO_CreateStringId("FURYSCOMMANDCENTER_TO_DO_YOURS_TO_DO_WHEN", "To do: yours to do when you get to it.") -- tooltip on the To do badge | long, wraps | priority levels
ZO_CreateStringId("FURYSCOMMANDCENTER_GOOD_TO_KNOW_NOTHING_IS_WRONG", "Good to know: nothing is wrong and nothing is waiting.") -- tooltip on the info icon of low priority rows | long, wraps | priority levels
ZO_CreateStringId("FURYSCOMMANDCENTER_UNDER_1M", "under 1m") -- time span value in Bridge | tight, ~10 chars | countdown shorter than a minute
ZO_CreateStringId("FURYSCOMMANDCENTER_IN", "in ") -- fragment: in .. 3h 12m (countdown) | tight, keep short | Bridge timeline times
ZO_CreateStringId("FURYSCOMMANDCENTER_GOLD", "Gold") -- stat label in the Bridge top row | tight, ~10 chars | gold carried plus banked
ZO_CreateStringId("FURYSCOMMANDCENTER_GOLD_ON_THIS_CHARACTER", "Gold on this character (") -- fragment: X .. carried gold .. Y .. banked gold .. ). (tooltip) | long, wraps | gold
ZO_CreateStringId("FURYSCOMMANDCENTER_AND_IN_YOUR_BANK", ") and in your bank (") -- fragment: middle piece of the gold tooltip, between carried and banked gold | long, wraps | gold
ZO_CreateStringId("FURYSCOMMANDCENTER_BAG", "Bag") -- stat label in the Bridge top row | tight, ~10 chars | inventory slots
ZO_CreateStringId("FURYSCOMMANDCENTER_OF", " of ") -- fragment: used .. of .. size (e.g. 120 of 180) | tight, keep short | bag and bank slots
ZO_CreateStringId("FURYSCOMMANDCENTER_BAG_SLOTS_USED_ON_THIS_CHARACTER", "Bag slots used on this character.") -- tooltip on the Bag stat | long, wraps | inventory slots
ZO_CreateStringId("FURYSCOMMANDCENTER_BANK", "Bank") -- stat label in the Bridge top row | tight, ~10 chars | bank slots
ZO_CreateStringId("FURYSCOMMANDCENTER_BANK_SLOTS_USED_ON_THIS_ACCOUNT", "Bank slots used on this account.") -- tooltip on the Bank stat | long, wraps | bank slots (account wide)
ZO_CreateStringId("FURYSCOMMANDCENTER_DAILY_RESET_IN", "Daily reset in") -- stat label in the Bridge top row, a time follows | ~20 chars | daily server reset
ZO_CreateStringId("FURYSCOMMANDCENTER_TIME_UNTIL_WRITS_DAILY_QUESTS_AND", "Time until writs, daily quests and daily endeavors start over.") -- tooltip on the daily reset stat | long, wraps | crafting writs, daily quests, endeavors
ZO_CreateStringId("FURYSCOMMANDCENTER_WEEKLY_RESET_IN", "Weekly reset in") -- stat label in the Bridge top row, a time follows | ~20 chars | weekly reset
ZO_CreateStringId("FURYSCOMMANDCENTER_TIME_UNTIL_THE_WEEKLY_ENDEAVORS_START", "Time until the weekly endeavors start over.") -- tooltip on the weekly reset stat | long, wraps | weekly endeavors
ZO_CreateStringId("FURYSCOMMANDCENTER_TRADER_CHANGE_IN", "Trader change in") -- stat label in the Bridge top row, a time follows | ~20 chars | guild trader (kiosk) bids week
ZO_CreateStringId("FURYSCOMMANDCENTER_TIME_UNTIL_THE_GUILD_TRADERS_CHANGE", "Time until the guild traders change hands.") -- tooltip on the trader change stat | long, wraps | guild traders (kiosks) change owners
ZO_CreateStringId("FURYSCOMMANDCENTER_OPEN", "Open") -- text link on an addon card (48 px) and default tile action button | tight, ~6 chars | opening an addon
ZO_CreateStringId("FURYSCOMMANDCENTER_RESEARCH_DONE", "Research done: ") -- fragment: X .. trait name (Coming up timeline row) | ~40 chars | crafting trait research
ZO_CreateStringId("FURYSCOMMANDCENTER_DAILY_RESET", "Daily reset") -- Coming up timeline row title | ~30 chars | daily server reset
ZO_CreateStringId("FURYSCOMMANDCENTER_WRITS_DAILY_QUESTS_DAILY_ENDEAVORS", "Writs, daily quests, daily endeavors") -- Coming up timeline row subtitle | ~45 chars, small font | crafting writs, dailies, endeavors
ZO_CreateStringId("FURYSCOMMANDCENTER_WEEKLY_RESET", "Weekly reset") -- Coming up timeline row title | ~30 chars | weekly reset
ZO_CreateStringId("FURYSCOMMANDCENTER_WEEKLY_ENDEAVORS", "Weekly endeavors") -- Coming up timeline row subtitle | ~45 chars, small font | weekly endeavors
ZO_CreateStringId("FURYSCOMMANDCENTER_GUILD_TRADERS_CHANGE", "Guild traders change") -- Coming up timeline row title | ~30 chars | guild trader (kiosk) change
ZO_CreateStringId("FURYSCOMMANDCENTER_FURY_OPENS_THIS_WINDOW_THE_ADDONS", "/fury opens this window. The Addons tab has a card for each of your Fury addons.") -- one line text at the top of the Bridge tab | long, wraps | first use hint
ZO_CreateStringId("FURYSCOMMANDCENTER_SINCE_YOU_LAST_LOOKED", "Since you last looked (") -- fragment: X .. 3h ago .. ):  then the rest of the sentence | long, wraps | inbox summary
ZO_CreateStringId("FURYSCOMMANDCENTER_TURN_ON_THE_INBOX_IN_SETTINGS", "turn on the inbox in Settings > Addons > Fury's Command Center > Inbox to see here what happened while you were away.") -- fragment: after Since you last looked (..): | long, wraps | inbox summary, settings path
ZO_CreateStringId("FURYSCOMMANDCENTER_NOTHING_NEW", "nothing new.") -- fragment: after Since you last looked (..): | long, wraps | inbox summary
ZO_CreateStringId("FURYSCOMMANDCENTER_NEW_MESSAGE", " new message") -- fragment: number .. X (one message) | long, wraps | inbox summary
ZO_CreateStringId("FURYSCOMMANDCENTER_NEW_MESSAGES", " new messages") -- fragment: number .. X (several messages) | long, wraps | inbox summary
ZO_CreateStringId("FURYSCOMMANDCENTER_URGENT_2", " urgent") -- fragment: , number .. X (how many of them are urgent) | long, wraps | inbox summary
ZO_CreateStringId("FURYSCOMMANDCENTER_THEY_ARE_ON_THE_INBOX_TAB", ". They are on the Inbox tab.") -- fragment: ends the inbox summary sentence | long, wraps | inbox summary
ZO_CreateStringId("FURYSCOMMANDCENTER_CLICK_TO_OPEN", "\nClick to open.") -- tooltip last line, starts with a line break | wraps | Bridge rows and inbox lines
ZO_CreateStringId("FURYSCOMMANDCENTER_OPENS", "Opens ") -- fragment: joined as X .. addon or tile name .. . or .. in .. addon | tooltip, wraps | opening an addon
ZO_CreateStringId("FURYSCOMMANDCENTER_IN_2", " in ") -- fragment: Opens .. tile name .. X .. addon name . (tooltip on a row button) | long, wraps | Bridge rows
ZO_CreateStringId("FURYSCOMMANDCENTER_NEEDS_YOU", "Needs you") -- section header in the Bridge tab | ~25 chars, header font | items that need you
ZO_CreateStringId("FURYSCOMMANDCENTER_ALL_CLEAR_NOTHING_NEEDS_YOU_RIGHT", "All clear. Nothing needs you right now.") -- one line in the Bridge tab when the list is empty | ~50 chars | items that need you
ZO_CreateStringId("FURYSCOMMANDCENTER_GOOD_TO_KNOW", "Good to know") -- section header in the Bridge tab | ~25 chars, header font | low priority notes
ZO_CreateStringId("FURYSCOMMANDCENTER_COMING_UP", "Coming up") -- section header in the Bridge tab | ~25 chars, header font | upcoming timers and resets
ZO_CreateStringId("FURYSCOMMANDCENTER_NEXT_7_DAYS", "next 7 days") -- small note beside the Coming up header | ~15 chars, small font | upcoming timers
ZO_CreateStringId("FURYSCOMMANDCENTER_NOTHING_ON_THE_CLOCK_IN_THE", "Nothing on the clock in the next 7 days.") -- one line in the Bridge tab when the timeline is empty | ~50 chars | upcoming timers
ZO_CreateStringId("FURYSCOMMANDCENTER_N1_THING", "1 thing") -- count beside the Needs you header | ~30 chars, small font | items that need you
ZO_CreateStringId("FURYSCOMMANDCENTER_THINGS_MOST_URGENT_FIRST", " things, most urgent first") -- fragment: number .. X, beside the Needs you header | ~30 chars, small font | items that need you
ZO_CreateStringId("FURYSCOMMANDCENTER_AND", "and ") -- fragment: X .. number .. more on the Addons tab | ~40 chars, small font | overflow line in Bridge lists
ZO_CreateStringId("FURYSCOMMANDCENTER_MORE_ON_THE_ADDONS_TAB", " more on the Addons tab") -- fragment: and .. number .. X | ~40 chars, small font | overflow line in Bridge lists
ZO_CreateStringId("FURYSCOMMANDCENTER_STRIP_AND_TILE_SETTINGS", "Strip and tile settings") -- right-click menu entry on the strip | ~40 chars, menu widens | strip settings
ZO_CreateStringId("FURYSCOMMANDCENTER_UNLOCK_THE_STRIP", "Unlock the strip") -- right-click menu entry on the strip | ~40 chars, menu widens | moving the strip
ZO_CreateStringId("FURYSCOMMANDCENTER_LOCK_THE_STRIP_IN_PLACE", "Lock the strip in place") -- LAM checkbox label, also in the guide | ~45 chars, wraps | strip position
ZO_CreateStringId("FURYSCOMMANDCENTER_ONE_ICON_PER_TILE", "One icon per tile") -- right-click menu entry on the strip (toggle) | ~40 chars, menu widens | strip layout
ZO_CreateStringId("FURYSCOMMANDCENTER_ONE_ICON_PER_ADDON", "One icon per addon") -- LAM checkbox label, also in the guide | ~45 chars, wraps | strip layout
ZO_CreateStringId("FURYSCOMMANDCENTER_MAKE_IT_A_COLUMN", "Make it a column") -- right-click menu entry on the strip (toggle, vertical layout) | ~40 chars | strip layout
ZO_CreateStringId("FURYSCOMMANDCENTER_MAKE_IT_A_ROW", "Make it a row") -- right-click menu entry on the strip (toggle, horizontal layout) | ~40 chars | strip layout
ZO_CreateStringId("FURYSCOMMANDCENTER_HIDE_THE_STRIP_FURY_STRIP_BRINGS", "Hide the strip (/fury strip brings it back)") -- right-click menu entry on the strip | ~45 chars, menu widens | hiding the strip, slash command
ZO_CreateStringId("FURYSCOMMANDCENTER_OPEN_2", "Open ") -- fragment: joined as X .. addon name, right-click menu entry | ~40 chars | opening an addon
ZO_CreateStringId("FURYSCOMMANDCENTER_SETTINGS", " settings") -- fragment: joined as addon name .. X, right-click menu entry | ~40 chars | addon settings
ZO_CreateStringId("FURYSCOMMANDCENTER_TAKE_THIS_BUTTON_OFF_THE_STRIP", "Take this button off the strip") -- right-click menu entry on a strip button | ~40 chars, menu widens | strip buttons
ZO_CreateStringId("FURYSCOMMANDCENTER_OPEN_3", "Open: ") -- fragment: joined as X .. tile name, right-click menu entry | ~40 chars | opening a tile
ZO_CreateStringId("FURYSCOMMANDCENTER_TAKE_THIS_TILE_OFF_THE_STRIP", "Take this tile off the strip") -- right-click menu entry on a strip tile | ~40 chars, menu widens | strip tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_FURY_S_COMMAND_CENTER", "Fury's Command Center|r") -- tooltip title on the strip icon, ends a color code | one line | addon name, do not translate
ZO_CreateStringId("FURYSCOMMANDCENTER_LEFT_CLICK_OPENS_IT_RIGHT_CLICK", "Left-click opens it, right-click for the strip's options.") -- tooltip line on the Command Center strip icon | wraps | strip mouse actions
ZO_CreateStringId("FURYSCOMMANDCENTER_DRAG_THE_VIOLET_LINE_TO_MOVE", "Drag the violet line to move the strip.") -- tooltip line on the Command Center strip icon | wraps | moving the strip
ZO_CreateStringId("FURYSCOMMANDCENTER_UNREAD_IN_THE_INBOX_CLICK_TO", "%d unread %s in the inbox (click to read):") -- tooltip line, %d count and %s = message or messages | wraps | unread inbox messages
ZO_CreateStringId("FURYSCOMMANDCENTER_MESSAGE", "message") -- fragment: singular word filled into %d unread %s | short | inbox messages
ZO_CreateStringId("FURYSCOMMANDCENTER_MESSAGES", "messages") -- fragment: plural word filled into %d unread %s | short | inbox messages
ZO_CreateStringId("FURYSCOMMANDCENTER_LEFT_CLICK_OPENS_RIGHT_CLICK_FOR_2", "Left-click opens, right-click for more.") -- hint line at the foot of a strip pop-out and tooltip | ~45 chars, wraps | strip mouse actions
ZO_CreateStringId("FURYSCOMMANDCENTER_LEFT_CLICK_OPENS_RIGHT_CLICK_FOR_3", "Left-click opens, right-click for settings, Shift+click for more.") -- hint line at the foot of a strip pop-out and tooltip | wraps | strip mouse actions
ZO_CreateStringId("FURYSCOMMANDCENTER_ON", "on") -- value inserted into a status sentence (on/off) | short | settings state
ZO_CreateStringId("FURYSCOMMANDCENTER_STEALTH_MODE_IS_ON", "Stealth mode is on") -- tooltip title on the Stealth button of the strip | one line | Stealth mode
ZO_CreateStringId("FURYSCOMMANDCENTER_STEALTH_MODE", "Stealth mode") -- LAM submenu and checkbox label | ~40 chars | Stealth mode (hide private info)
ZO_CreateStringId("FURYSCOMMANDCENTER_HIDDEN_ACCOUNTS_GOLD_AMOUNTS_AND_YOUR", "Hidden accounts, gold amounts and your private addons are hidden. Left-click to turn it off.") -- tooltip text on the Stealth button, mode on | wraps | Stealth mode
ZO_CreateStringId("FURYSCOMMANDCENTER_LEFT_CLICK_TO_HIDE_HIDDEN_ACCOUNTS", "Left-click to hide hidden accounts, gold amounts and your private addons in every Fury addon, for classes and screen sharing.") -- tooltip text on the Stealth button, mode off | wraps | Stealth mode for classes and screen sharing
ZO_CreateStringId("FURYSCOMMANDCENTER_RIGHT_CLICK_FOR_THE_STRIP_S", "\nRight-click for the strip's options. Its key: Controls > Fury's Addons. /fury stealth does the same.") -- tooltip text on the Stealth button, starts with a line break | wraps | Stealth mode keybind, slash command
ZO_CreateStringId("FURYSCOMMANDCENTER_N1_NEEDS_YOU", "1 needs you") -- state label top right of addon card and pop-out | ~15 chars | count of things that need attention
ZO_CreateStringId("FURYSCOMMANDCENTER_NEED_YOU", " need you") -- fragment: joined as number .. X, state label on card | ~15 chars | count of things that need attention
ZO_CreateStringId("FURYSCOMMANDCENTER_ALL_CLEAR", "All clear") -- state label top right of addon card and pop-out, nothing needs you | ~15 chars | tile status
ZO_CreateStringId("FURYSCOMMANDCENTER_AND_2", "And ") -- fragment: X .. number .. more in the Command Center window .. hint | footer, wraps | strip pop-out
ZO_CreateStringId("FURYSCOMMANDCENTER_MORE_IN_THE_COMMAND_CENTER_WINDOW", " more in the Command Center window. ") -- fragment: And .. number .. X .. click hint | footer, wraps | strip pop-out
ZO_CreateStringId("FURYSCOMMANDCENTER_STRIP_ON_FURY_STRIP_HIDES_IT", "Strip on. /fury strip hides it again.") -- chat line | no limit | showing the strip, slash command
ZO_CreateStringId("FURYSCOMMANDCENTER_STRIP_OFF_FURY_STRIP_OR_THE", "Strip off. /fury strip, or the Command Center's settings, bring it back.") -- chat line | no limit | hiding the strip, slash command
ZO_CreateStringId("FURYSCOMMANDCENTER_TEST_TILES", "Test tiles") -- addon name of the demo tiles, card title and tooltip | ~25 chars | demo tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_THE_TEST_TILES_ARE_ALREADY_ON", "The test tiles are already on the strip. They are gone after a reload.") -- chat line | no limit | demo tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_MADE_UP_TILES_TO_TRY_THE", "Made-up tiles to try the strip with. Click one to add 1 to its number. Gone after a reload.") -- addon card description for the demo tiles | wraps | demo tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_SOMETHING_URGENT", "Something urgent") -- demo tile name, shown in strip pop-out row and tooltip | ~25 chars | demo tiles, red level
ZO_CreateStringId("FURYSCOMMANDCENTER_SOMETHING_TO_LOOK_AT", "Something to look at") -- demo tile name, shown in strip pop-out row and tooltip | ~25 chars | demo tiles, yellow level
ZO_CreateStringId("FURYSCOMMANDCENTER_NOTHING_TO_DO_DIM", "Nothing to do (dim)") -- demo tile name, shown in strip pop-out row and tooltip | ~25 chars | demo tiles, dimmed tile
ZO_CreateStringId("FURYSCOMMANDCENTER_GOOD_NEWS", "Good news") -- demo tile name, shown in strip pop-out row and tooltip | ~25 chars | demo tiles, green level
ZO_CreateStringId("FURYSCOMMANDCENTER_A_TEST_TILE_LEFT_CLICK_ADDS", "A test tile. Left-click adds 1.") -- tooltip on a demo tile | wraps | demo tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_FOUR_TEST_TILES_ARE_ON_THE", "Four test tiles are on the strip. They are gone after a reload.") -- chat line | no limit | demo tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_NOTHING_TO_REPORT_FROM_THIS_ADDON", "Nothing to report from this addon yet: it will show its alerts here once it is updated.") -- text on an addon card | wraps, card width | addon cards
ZO_CreateStringId("FURYSCOMMANDCENTER_SETTINGS_2", "Settings") -- text link on an addon card (72 px) | tight, ~9 chars | addon settings
ZO_CreateStringId("FURYSCOMMANDCENTER_OPENS_THE_SETTINGS_OF", "Opens the settings of ") -- fragment: tooltip joined as X .. addon name .. . | wraps | addon settings
ZO_CreateStringId("FURYSCOMMANDCENTER_GET_IT", "Get it") -- small button on a card for a Fury addon you do not have | tight, ~8 chars | downloading addons
ZO_CreateStringId("FURYSCOMMANDCENTER_OPENS_THE_ESOUI_PAGE_OF", "Opens the ESOUI page of ") -- fragment: tooltip joined as X .. addon name .. in your web browser... | wraps | downloading addons
ZO_CreateStringId("FURYSCOMMANDCENTER_IN_YOUR_WEB_BROWSER_THE_GAME", " in your web browser (the game asks first). In Minion, search for ") -- fragment: tooltip joined as Opens the ESOUI page of .. name .. X .. name | wraps | downloading addons, Minion
ZO_CreateStringId("FURYSCOMMANDCENTER_NO_FURY_ADDON_HAS_PUT_ITSELF", "No Fury addon has put itself here yet. They will once they are updated.") -- text in the Addons tab when the list is empty | wraps | addon cards
ZO_CreateStringId("FURYSCOMMANDCENTER_FURY_OPENS_THIS_WINDOW_FURY_STRIP", "/fury opens this window, /fury strip shows or hides the strip, /fury demo puts test tiles on it. Keys for both: Controls > Fury's Addons.") -- help text at the bottom of the Addons tab | wraps | slash commands, keybinds
ZO_CreateStringId("FURYSCOMMANDCENTER_MARK_ALL_READ", "Mark all read") -- small button in the Inbox tab | tight, ~14 chars (font shrinks) | inbox of addon messages
ZO_CreateStringId("FURYSCOMMANDCENTER_TAKES_THE_UNREAD_NUMBER_OFF_THE", "Takes the unread number off the strip without clearing the messages.") -- tooltip of the Mark all read button | wraps | inbox of addon messages
ZO_CreateStringId("FURYSCOMMANDCENTER_CLEAR_ALL", "Clear all") -- small button in the Inbox tab | tight, ~12 chars (font shrinks) | inbox of addon messages
ZO_CreateStringId("FURYSCOMMANDCENTER_REMOVES_EVERY_MESSAGE_FROM_THE_INBOX", "Removes every message from the inbox.") -- tooltip of the Clear all button | wraps | inbox of addon messages
ZO_CreateStringId("FURYSCOMMANDCENTER_CLEAR_THE_INBOX", "Clear the inbox") -- confirm dialog title | one line, ~30 chars | inbox of addon messages
ZO_CreateStringId("FURYSCOMMANDCENTER_REMOVE_EVERY_MESSAGE_FROM_THE_INBOX", "Remove every message from the inbox?") -- confirm dialog question | wraps | inbox of addon messages
ZO_CreateStringId("FURYSCOMMANDCENTER_CLEAR", "Clear") -- confirm dialog button | tight, ~10 chars | inbox of addon messages
ZO_CreateStringId("FURYSCOMMANDCENTER_ALL_ADDONS", "All addons") -- drop-down choice in the Inbox tab filter | ~20 chars | inbox filter by addon
ZO_CreateStringId("FURYSCOMMANDCENTER_ADDON", "Addon: ") -- fragment: drop-down label prefix, joined as X .. chosen addon | tight | inbox filter by addon
ZO_CreateStringId("FURYSCOMMANDCENTER_WHICH_ADDONS_MESSAGES_TO_SHOW", "Which addons' messages to show.") -- drop-down tooltip | wraps | inbox filter by addon
ZO_CreateStringId("FURYSCOMMANDCENTER_SEARCH", "Search") -- search box placeholder (220 px) | ~20 chars | inbox search
ZO_CreateStringId("FURYSCOMMANDCENTER_TYPE_PART_OF_A_MESSAGE_OR", "Type part of a message or an addon's name to show only those messages.") -- search box tooltip | wraps | inbox search
ZO_CreateStringId("FURYSCOMMANDCENTER_THE_INBOX_IS_TURNED_OFF_TURN", "The inbox is turned off. Turn on \"Keep messages from your Fury addons\" in Settings > Addons > Fury's Command Center > Inbox: your Fury addons then leave a line here when something happens, like an automatic demotion, a watched player joining or research done, so you can catch up on what happened while you weren't looking.") -- intro text in the Inbox tab | long, wraps | inbox off, settings path
ZO_CreateStringId("FURYSCOMMANDCENTER_NO_MESSAGES_YET_YOUR_FURY_ADDONS", "No messages yet. Your Fury addons leave a line here when something happens.") -- intro text in the Inbox tab | wraps | empty inbox
ZO_CreateStringId("FURYSCOMMANDCENTER_NO_MESSAGE_FITS_THE_ADDON_PICK", "No message fits the Addon pick and the search box.") -- intro text in the Inbox tab | wraps | inbox filter and search
ZO_CreateStringId("FURYSCOMMANDCENTER_WHAT_HAPPENED_NEWEST_FIRST_CLICK_A", "What happened, newest first. Click a line to open it. Kept for 14 days, at most 100.") -- intro text in the Inbox tab | wraps | inbox of addon messages
ZO_CreateStringId("FURYSCOMMANDCENTER_ON_2", "\nOn ") -- fragment: tooltip joined as line break On .. @account or character | wraps | which account a message came from
ZO_CreateStringId("FURYSCOMMANDCENTER_INBOX", "Inbox (%d)") -- window tab label with unread count (110 px) | tight, ~14 chars (font may shrink) | inbox tab
ZO_CreateStringId("FURYSCOMMANDCENTER_INBOX_2", "Inbox") -- window tab label (110 px), also used elsewhere | tight, ~12 chars | inbox tab
ZO_CreateStringId("FURYSCOMMANDCENTER_OPENS_SETTINGS_ADDONS_FURY_S_COMMAND", "Opens Settings > Addons > Fury's Command Center: the strip, the inbox, and which buttons and tiles are on the strip.") -- tooltip of the gear button in the window title bar | wraps | Command Center settings
ZO_CreateStringId("FURYSCOMMANDCENTER_NEW_HERE_A_SHORT_GUIDE_THROUGH", "New here? A short guide through the first setup: the strip, its tiles and Stealth mode.\n(also /fury start)") -- tooltip of the Start here button in the window title bar | wraps | first setup guide
ZO_CreateStringId("FURYSCOMMANDCENTER_BRIDGE", "Bridge") -- window tab label (110 px), as in a ship command bridge | tight, ~12 chars | overview of what needs you
ZO_CreateStringId("FURYSCOMMANDCENTER_WHAT_NEEDS_YOU_ACROSS_ALL_YOUR", "What needs you across all your Fury addons, most urgent first, and what is coming up in the next 7 days.") -- tooltip of the Bridge tab | wraps | overview of what needs you
ZO_CreateStringId("FURYSCOMMANDCENTER_ADDONS", "Addons") -- window tab label (110 px) | tight, ~12 chars | addon cards
ZO_CreateStringId("FURYSCOMMANDCENTER_YOUR_FURY_ADDONS_WHAT_EACH_ONE", "Your Fury addons: what each one has for you, Open and Settings. Then the Fury addons you don't have yet.") -- tooltip of the Addons tab | wraps | addon cards
ZO_CreateStringId("FURYSCOMMANDCENTER_MESSAGES_FROM_YOUR_FURY_ADDONS_WHAT", "Messages from your Fury addons: what happened while you weren't looking. Turned on in Settings > Addons > Fury's Command Center > Inbox.") -- tooltip of the Inbox tab | wraps | inbox of addon messages, settings path
ZO_CreateStringId("FURYSCOMMANDCENTER_TILE", "Tile: ") -- fragment: X .. tile name (LAM checkbox label) | ~45 chars total | tiles on the strip
ZO_CreateStringId("FURYSCOMMANDCENTER_ON_FROM_THE_START", "On from the start.") -- last line of a tile checkbox tooltip | long, wraps | default state
ZO_CreateStringId("FURYSCOMMANDCENTER_STARTS_TURNED_OFF", "Starts turned off.") -- last line of a tile checkbox tooltip | long, wraps | default state
ZO_CreateStringId("FURYSCOMMANDCENTER_ONE_PLACE_FOR_ALL_OF_FURY", "One place for all of Fury's addons. /fury opens the window. A small strip where each addon's tiles count what needs you, and a window ") -- LAM description, part 1 of 3 joined | long, wraps | addon overview
ZO_CreateStringId("FURYSCOMMANDCENTER_WITH_A_CARD_PER_ADDON_THE", "with a card per addon. The strip and its most useful tiles are on from the start; every other tile and ") -- LAM description, part 2 of 3 joined | long, wraps | addon overview
ZO_CreateStringId("FURYSCOMMANDCENTER_THE_INBOX_START_TURNED_OFF_NEW", "the inbox start turned off. New here? Start here walks you through the first setup.") -- LAM description, part 3 of 3 joined | long, wraps | addon overview
ZO_CreateStringId("FURYSCOMMANDCENTER_START_HERE", "Start here") -- LAM button, half width | ~14 chars, cut off | opens the setup guide
ZO_CreateStringId("FURYSCOMMANDCENTER_A_SHORT_GUIDE_THROUGH_THE_FIRST", "A short guide through the first setup: the strip, its tiles, Stealth mode and how to use it.\n(also /fury start)") -- LAM button tooltip | long, wraps | setup guide
ZO_CreateStringId("FURYSCOMMANDCENTER_OPEN_THE_COMMAND_CENTER", "Open the Command Center") -- LAM button, half width (English is already 23 chars) | ~14-23 chars, cut off | opens the window
ZO_CreateStringId("FURYSCOMMANDCENTER_OPENS_THE_COMMAND_CENTER_WINDOW_FURY", "Opens the Command Center window (/fury): a card for each of your Fury addons, what needs you, and the inbox.") -- LAM button tooltip | long, wraps | Command Center window
ZO_CreateStringId("FURYSCOMMANDCENTER_THE_STRIP", "The strip") -- LAM submenu name, also guide step title | ~40 chars | the strip (small icon bar on screen)
ZO_CreateStringId("FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_THE", "Click to show or hide the settings of the strip.") -- LAM submenu tooltip | long, wraps | strip settings
ZO_CreateStringId("FURYSCOMMANDCENTER_WHAT_IT_SHOWS", "What it shows") -- LAM header | ~40 chars | strip contents
ZO_CreateStringId("FURYSCOMMANDCENTER_THE_STRIP_ITSELF_AND_WHAT_SITS", "The strip itself and what sits on it.") -- LAM header tooltip | long, wraps | strip contents
ZO_CreateStringId("FURYSCOMMANDCENTER_SHOW_THE_STRIP", "Show the strip") -- LAM checkbox label, also in the guide | ~45 chars, wraps | strip visibility
ZO_CreateStringId("FURYSCOMMANDCENTER_THE_SMALL_BAR_WITH_YOUR_FURY", "The small bar with your Fury addons and their tiles. /fury strip and its key do the same as this box.") -- LAM checkbox tooltip | long, wraps | strip visibility, slash command
ZO_CreateStringId("FURYSCOMMANDCENTER_A_BUTTON_FOR_ADDONS_WITH_NO", "A button for addons with no tile showing") -- LAM checkbox label, also quoted in another tooltip | ~45 chars, wraps | launcher buttons on the strip
ZO_CreateStringId("FURYSCOMMANDCENTER_A_FURY_ADDON_WITH_A_TILE", "A Fury addon with a tile on the strip is opened from its tiles (left-click opens it at what the tile counts, right-click opens its settings). With this on, an addon with no tile on the strip gets a plain button instead, which works the same. Turn single ones off in each addon's box below.") -- LAM checkbox tooltip | long, wraps | launcher buttons on the strip
ZO_CreateStringId("FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_SHOWS", "With this on, the strip shows one icon for each Fury addon, with the number of its lines that need you, in place of one icon per tile. An addon with something urgent gets a ring and a \"!\". Hover an icon for its lines, each with its button. It counts the same lines as the Bridge tab, whether or not their tile is turned on below. Starts turned off.") -- LAM checkbox tooltip | long, wraps | grouped icons on the strip
ZO_CreateStringId("FURYSCOMMANDCENTER_NAME_THE_TOP_ITEM_IN_WORDS", "Name the top item in words") -- LAM checkbox label, also in the guide | ~45 chars, wraps | strip text
ZO_CreateStringId("FURYSCOMMANDCENTER_WITH_ONE_ICON_PER_ADDON_ON", "With \"One icon per addon\" on and the strip as a row, the most urgent line is written out at the end of the strip. Starts turned off.") -- LAM checkbox tooltip | long, wraps | strip text
ZO_CreateStringId("FURYSCOMMANDCENTER_HIDE_TILES_WITH_NOTHING_TO_SHOW", "Hide tiles with nothing to show") -- LAM checkbox label, also in the guide | ~45 chars, wraps | empty tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_WITH_THIS_ON_A_TILE_WHOSE", "With this on, a tile whose number is 0 leaves the strip until it has something. Off: it stays, dimmed.") -- LAM checkbox tooltip | long, wraps | empty tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_WHEN_IT_SHOWS", "When it shows") -- LAM header | ~40 chars | strip visibility
ZO_CreateStringId("FURYSCOMMANDCENTER_WHEN_THE_STRIP_IS_ON_SCREEN", "When the strip is on screen.") -- LAM header tooltip | long, wraps | strip visibility
ZO_CreateStringId("FURYSCOMMANDCENTER_SHOW_THE_STRIP_WITHOUT_THE_CURSOR", "Show the strip without the cursor too") -- LAM checkbox label, also in the guide | ~45 chars, wraps | strip visibility, mouse cursor
ZO_CreateStringId("FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_STAYS", "With this on, the strip stays on screen while you play. Off: it shows only while your cursor is out, which is when you can click it.") -- LAM checkbox tooltip | long, wraps | strip visibility, mouse cursor
ZO_CreateStringId("FURYSCOMMANDCENTER_HIDE_THE_STRIP_IN_COMBAT", "Hide the strip in combat") -- LAM checkbox label, also in the guide | ~45 chars, wraps | strip visibility in combat
ZO_CreateStringId("FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_IS", "With this on, the strip is hidden while you are in combat and comes back afterwards.") -- LAM checkbox tooltip | long, wraps | strip visibility in combat
ZO_CreateStringId("FURYSCOMMANDCENTER_LOOK", "Look") -- LAM header | ~40 chars | strip appearance
ZO_CreateStringId("FURYSCOMMANDCENTER_HOW_THE_STRIP_LOOKS_AND_WHERE", "How the strip looks and where it sits.") -- LAM header tooltip | long, wraps | strip appearance
ZO_CreateStringId("FURYSCOMMANDCENTER_A_ROW_OF_ICONS_OFF_A", "A row of icons (off: a column)") -- LAM checkbox label, also in the guide | ~45 chars, wraps | strip layout
ZO_CreateStringId("FURYSCOMMANDCENTER_WITH_THIS_ON_THE_ICONS_SIT", "With this on, the icons sit side by side. Off: they are stacked.") -- LAM checkbox tooltip | long, wraps | strip layout
ZO_CreateStringId("FURYSCOMMANDCENTER_BIGGER_ICONS", "Bigger icons") -- LAM checkbox label, also in the guide | ~45 chars, wraps | strip icon size
ZO_CreateStringId("FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_S", "With this on, the strip's icons are bigger.") -- LAM checkbox tooltip | long, wraps | strip icon size
ZO_CreateStringId("FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_CAN", "With this on, the strip can't be dragged. Off: drag its violet line to move it.") -- LAM checkbox tooltip | long, wraps | strip position
ZO_CreateStringId("FURYSCOMMANDCENTER_RESET_PLACE", "Reset place") -- LAM button, half width | ~14-20 chars, cut off | reset the strip position
ZO_CreateStringId("FURYSCOMMANDCENTER_PUTS_THE_STRIP_BACK_AT_THE", "Puts the strip back at the top of the screen, in the middle.") -- LAM button tooltip | long, wraps | strip position
ZO_CreateStringId("FURYSCOMMANDCENTER_DATES_AND_TIMES", "Dates and times") -- LAM submenu name | ~40 chars | clock format
ZO_CreateStringId("FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_HOW", "Click to show or hide how every Fury addon writes a time.") -- LAM submenu tooltip | long, wraps | clock format
ZO_CreateStringId("FURYSCOMMANDCENTER_ONE_SETTING_FOR_ALL_OF_FURY", "One setting for all of Fury's addons: how they write a time of day in their windows, lists and chat lines.") -- LAM description | long, wraps | clock format
ZO_CreateStringId("FURYSCOMMANDCENTER_N24_HOUR_CLOCK", "24-hour clock") -- LAM checkbox label | ~45 chars, wraps | clock format
ZO_CreateStringId("FURYSCOMMANDCENTER_WITH_THIS_ON_EVERY_FURY_ADDON", "With this on, every Fury addon writes times as 15:05. Off: 3:05 PM. Open windows show it the next time they redraw. Exports keep their own form. Starts turned off.") -- LAM checkbox tooltip | long, wraps | clock format
ZO_CreateStringId("FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_THE_2", "Click to show or hide the settings of the inbox.") -- LAM submenu tooltip | long, wraps | inbox settings
ZO_CreateStringId("FURYSCOMMANDCENTER_TILES_COUNT_WHAT_NEEDS_YOU_NOW", "Tiles count what needs you now; the inbox keeps what happened while you weren't looking: an automatic demotion, ") -- LAM description, part 1 of 3 joined | long, wraps | inbox (addon message log)
ZO_CreateStringId("FURYSCOMMANDCENTER_A_WATCHED_PLAYER_JOINING_RESEARCH_DONE", "a watched player joining, research done. The Command Center's icon on the strip shows how many are unread. ") -- LAM description, part 2 of 3 joined | long, wraps | inbox (addon message log)
ZO_CreateStringId("FURYSCOMMANDCENTER_KEPT_FOR_14_DAYS_AT_MOST", "Kept for 14 days, at most 100.") -- LAM description, part 3 of 3 joined | long, wraps | inbox (addon message log)
ZO_CreateStringId("FURYSCOMMANDCENTER_KEEP_MESSAGES_FROM_YOUR_FURY_ADDONS", "Keep messages from your Fury addons") -- LAM checkbox label, also in the guide | ~45 chars, wraps | inbox
ZO_CreateStringId("FURYSCOMMANDCENTER_WITH_THIS_ON_YOUR_FURY_ADDONS", "With this on, your Fury addons leave a line in the Inbox tab when something happens. Off: nothing is kept. Starts turned off.") -- LAM checkbox tooltip | long, wraps | inbox
ZO_CreateStringId("FURYSCOMMANDCENTER_OPEN_THE_INBOX", "Open the inbox") -- LAM button, half width | ~14-20 chars, cut off | opens the inbox
ZO_CreateStringId("FURYSCOMMANDCENTER_OPENS_THE_INBOX_TAB_OF_THE", "Opens the Inbox tab of the Command Center window (/fury inbox).") -- LAM button tooltip | long, wraps | inbox
ZO_CreateStringId("FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_THE_3", "Click to show or hide the settings of Stealth mode: one switch that hides private things in every Fury addon while you teach a class, stream or share your screen.") -- LAM submenu tooltip | long, wraps | Stealth mode for streaming
ZO_CreateStringId("FURYSCOMMANDCENTER_FOR_CLASSES_STREAMS_AND_SCREEN_SHARING", "For classes, streams and screen sharing. One switch hides your private things in every Fury addon at once, and a small \"Stealth on\" badge shows on screen while it is on. Starts turned off.") -- LAM description | long, wraps | Stealth mode for streaming
ZO_CreateStringId("FURYSCOMMANDCENTER_WHAT_IT_HIDES", "What it hides") -- LAM header | ~40 chars | Stealth mode
ZO_CreateStringId("FURYSCOMMANDCENTER_WHAT_READS_DIFFERENTLY_WHILE_STEALTH_MODE", "What reads differently while Stealth mode is on.") -- LAM header tooltip | long, wraps | Stealth mode
ZO_CreateStringId("FURYSCOMMANDCENTER_HIDE_EVERYTHING_BELOW_RIGHT_NOW_ITS", "Hide everything below right now. Its key (Controls > Fury's Addons), /fury stealth and /fstealth do the same.") -- LAM checkbox tooltip | long, wraps | Stealth mode, keybind and slash commands
ZO_CreateStringId("FURYSCOMMANDCENTER_HIDDEN_ACCOUNTS_AND_CHARACTERS", "Hidden accounts and characters") -- LAM editbox label (multiline) | ~45 chars, wraps | Stealth mode, hidden names
ZO_CreateStringId("FURYSCOMMANDCENTER_ONE_PER_LINE_AN_ACCOUNT_OR", "One per line: an @account, or a character's name. While Stealth mode is on, Fury's addons write them as \"Hidden\" or leave them out of their lists. Kept only on this PC, in your saved settings. Press Enter for a new line; the list is saved when you click outside the box.") -- LAM editbox tooltip | long, wraps | Stealth mode, hidden names
ZO_CreateStringId("FURYSCOMMANDCENTER_HIDE_GOLD_AMOUNTS", "Hide gold amounts") -- LAM checkbox label, also in the guide | ~45 chars, wraps | Stealth mode, gold
ZO_CreateStringId("FURYSCOMMANDCENTER_WITH_THIS_ON_FURY_S_ADDONS", "With this on, Fury's addons write gold as \"•••\" while Stealth mode is on: the Bridge, trader bids and costs, bank gold, sales. Off: gold shows as usual. Starts turned on.") -- LAM checkbox tooltip | long, wraps | Stealth mode, gold, trader bids
ZO_CreateStringId("FURYSCOMMANDCENTER_HOW_YOU_SWITCH_IT", "How you switch it") -- LAM header | ~40 chars | Stealth mode switch
ZO_CreateStringId("FURYSCOMMANDCENTER_WHERE_THE_SWITCH_IS_BESIDES_ITS", "Where the switch is, besides its key and /fury stealth.") -- LAM header tooltip | long, wraps | Stealth mode switch
ZO_CreateStringId("FURYSCOMMANDCENTER_STEALTH_BUTTON_ON_THE_STRIP", "Stealth button on the strip") -- LAM checkbox label, also in the guide | ~45 chars, wraps | Stealth mode button on the strip
ZO_CreateStringId("FURYSCOMMANDCENTER_A_BUTTON_RIGHT_AFTER_THE_COMMAND", "A button right after the Command Center's icon on the strip: left-click turns Stealth mode on or off. While it is on, the button has a violet ring and the word \"on\". Starts turned off.") -- LAM checkbox tooltip | long, wraps | Stealth mode button on the strip
ZO_CreateStringId("FURYSCOMMANDCENTER_WHAT_IT_CAN_T_HIDE", "What it can't hide") -- LAM header | ~40 chars | Stealth mode limits
ZO_CreateStringId("FURYSCOMMANDCENTER_CHECK_THESE_YOURSELF_BEFORE_YOU_SHARE", "Check these yourself before you share your screen.") -- LAM header tooltip | long, wraps | Stealth mode limits
ZO_CreateStringId("FURYSCOMMANDCENTER_THE_GAME_S_OWN_SCREENS_GUILD", "The game's own screens (guild roster, friends list, mail, character select, Settings > Addons and the keybindings list), other authors' addons, your chat, and programs outside the game.") -- LAM description | long, wraps | Stealth mode limits, game screens
ZO_CreateStringId("FURYSCOMMANDCENTER_TILES", "Tiles") -- LAM header | ~40 chars | tiles on the strip
ZO_CreateStringId("FURYSCOMMANDCENTER_USEFUL_WITH_NO_OTHER_ADDON_EACH", "Useful with no other addon. Each one you turn on shows on the strip and on the Command Center's own card. ") -- LAM description, part 1 of 2 joined | long, wraps | built in tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_BAG_SPACE_IS_LEFT_OUT_WHILE", "Bag space is left out while Fury's Inventory Ledger is installed, riding and skill points while Fury's Character Tracker is, so nothing shows twice.") -- LAM description, part 2 of 2 joined | long, wraps | built in tiles, other Fury addons
ZO_CreateStringId("FURYSCOMMANDCENTER_ITS_BUTTON_WHEN_NO_TILE_SHOWS", "Its button when no tile shows") -- LAM checkbox label inside each addon submenu | ~45 chars, wraps | launcher buttons on the strip
ZO_CreateStringId("FURYSCOMMANDCENTER_SHOWS_A_PLAIN_BUTTON_FOR", "Shows a plain button for ") -- fragment: X .. addon name .. Y (checkbox tooltip) | long, wraps | launcher buttons
ZO_CreateStringId("FURYSCOMMANDCENTER_ON_THE_STRIP_WHILE_NONE_OF", " on the strip while none of its tiles is on it (when \"A button for addons with no tile showing\" is on in The strip). Its tiles open it too.") -- fragment: after the addon name (checkbox tooltip) | long, wraps | launcher buttons
ZO_CreateStringId("FURYSCOMMANDCENTER_BUILT_IN_TILES_NO_OTHER_ADDON", "Built-in tiles (no other addon needed)") -- LAM submenu name | ~40 chars | built in tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_THE_4", "Click to show or hide the buttons and tiles of ") -- fragment: X .. addon name (or the next text) .. . (submenu tooltip) | long, wraps | tiles per addon
ZO_CreateStringId("FURYSCOMMANDCENTER_THE_COMMAND_CENTER_ITSELF", "the Command Center itself") -- fragment: follows Click to show or hide the buttons and tiles of | long, wraps | tiles per addon
ZO_CreateStringId("FURYSCOMMANDCENTER_THIS_GUIDE_TAKES_ABOUT_TWO_MINUTES", "This guide takes about two minutes. You can go Back, Next or Skip at any time. Every switch here is the real one, and every one is also in Command Center settings.") -- note line on the first step of the Start here guide | long, wraps | setup guide
ZO_CreateStringId("FURYSCOMMANDCENTER_HALFWAY_THERE_THE_STRIP_ALREADY_WORKS", "Halfway there. The strip already works. Everything from here on is extra.") -- note line on the middle step of the Start here guide | long, wraps | setup guide
ZO_CreateStringId("FURYSCOMMANDCENTER_THAT_S_THE_WHOLE_TOUR_EVERYTHING", "That's the whole tour. Everything you saw is also in Command Center settings, each part in its own box.") -- note line on the last step of the Start here guide | long, wraps | setup guide
ZO_CreateStringId("FURYSCOMMANDCENTER_WELCOME_TO_FURY_S_COMMAND_CENTER_2", "Welcome to Fury's Command Center") -- title of a Start here guide step | ~40 chars, title font | setup guide
ZO_CreateStringId("FURYSCOMMANDCENTER_THE_COMMAND_CENTER_IS_THE_HOME", "The Command Center is the home base for all of Fury's addons. It has two parts: a small strip of icons on your screen, and a big window.") -- intro text of a guide step | long, wraps | setup guide, strip and window
ZO_CreateStringId("FURYSCOMMANDCENTER_HERE_IS_THE_WHOLE_IDEA", "Here is the whole idea:") -- guide step text line, numbered list follows | long, wraps | setup guide
ZO_CreateStringId("FURYSCOMMANDCENTER_N1_THE_STRIP_SHOWS_A_SMALL", "1. The strip shows a small icon for each thing that needs you, with a number. Like 2 guild applications, or a bag that is almost full.") -- numbered guide step line | long, wraps | setup guide, tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_N2_CLICK_AN_ICON_AND_THE", "2. Click an icon and the right addon opens, right at that thing.") -- numbered guide step line | long, wraps | setup guide, tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_N3_TYPE_FURY_TO_OPEN_THE", "3. Type /fury to open the big window. It shows everything that needs you, from every Fury addon, in one list.") -- numbered guide step line | long, wraps | setup guide, slash command
ZO_CreateStringId("FURYSCOMMANDCENTER_THE_STRIP_AND_ITS_MOST_USEFUL", "The strip and its most useful icons are already on. You don't have to turn anything on.") -- guide step text line | long, wraps | setup guide
ZO_CreateStringId("FURYSCOMMANDCENTER_THE_STRIP_IS_THE_SMALL_BAR", "The strip is the small bar of icons. You may already see it at the top of your screen. These switches decide when it shows.") -- intro text of a guide step | long, wraps | setup guide, strip
ZO_CreateStringId("FURYSCOMMANDCENTER_TIP_WHILE_YOU_RUN_AROUND_YOUR", "Tip: while you run around, your mouse cursor is hidden, and so is the strip (unless the second switch is on). It shows as soon as your cursor is out, for example when you open a menu or this guide.") -- guide step description | long, wraps | strip visibility, mouse cursor
ZO_CreateStringId("FURYSCOMMANDCENTER_HOW_TO_USE_THE_STRIP", "How to use the strip") -- title of a Start here guide step | ~40 chars, title font | setup guide, tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_EACH_ICON_ON_THE_STRIP_IS", "Each icon on the strip is called a tile. A tile counts one thing that needs you.") -- intro text of a guide step | long, wraps | setup guide, tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_N1_REST_YOUR_MOUSE_ON_A", "1. Rest your mouse on a tile. A box pops up and says what it counts.") -- numbered guide step line | long, wraps | mouse hover tooltip
ZO_CreateStringId("FURYSCOMMANDCENTER_N2_LEFT_CLICK_A_TILE_ITS", "2. Left-click a tile. Its addon opens, right at that thing.") -- numbered guide step line | long, wraps | mouse clicks on tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_N3_RIGHT_CLICK_A_TILE_THAT", "3. Right-click a tile. That addon's settings open.") -- numbered guide step line | long, wraps | mouse clicks on tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_N4_SHIFT_CLICK_A_TILE_FOR", "4. Shift+click a tile for a small menu: take it off the strip, and more.") -- numbered guide step line | long, wraps | mouse clicks on tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_A_TILE_WITH_NOTHING_TO_DO", "A tile with nothing to do is dimmed. A tile with a number wants you.") -- guide step text line | long, wraps | tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_SHOWS_2", "With this on, the strip shows one icon for each Fury addon, with the number of its lines that need you, in place of one icon per tile. An addon with something urgent gets a ring and a \"!\".") -- checkbox tooltip in the guide | long, wraps | grouped icons on the strip
ZO_CreateStringId("FURYSCOMMANDCENTER_WITH_ONE_ICON_PER_ADDON_ON_2", "With \"One icon per addon\" on and the strip as a row, the most urgent line is written out at the end of the strip.") -- checkbox tooltip in the guide | long, wraps | strip text
ZO_CreateStringId("FURYSCOMMANDCENTER_WITH_THIS_ON_A_FURY_ADDON", "With this on, a Fury addon with no tile on the strip gets a plain button instead, so you can still open it from the strip.") -- checkbox tooltip in the guide | long, wraps | launcher buttons on the strip
ZO_CreateStringId("FURYSCOMMANDCENTER_MAKE_IT_LOOK_RIGHT", "Make it look right") -- title of a Start here guide step | ~40 chars, title font | strip appearance and position
ZO_CreateStringId("FURYSCOMMANDCENTER_PUT_THE_STRIP_WHERE_YOU_LIKE", "Put the strip where you like it. Drag it by its violet line. When it sits right, lock it so it can't move by accident.") -- intro text of a guide step | long, wraps | strip position
ZO_CreateStringId("FURYSCOMMANDCENTER_EVERY_FURY_ADDON_YOU_HAVE_ADDS", "Every Fury addon you have adds its own tiles too. Turn them on or off in Command Center settings, in the box with that addon's name.") -- guide step description | long, wraps | tiles of other Fury addons
ZO_CreateStringId("FURYSCOMMANDCENTER_TILES_THAT_NEED_NO_OTHER_ADDON", "Tiles that need no other addon") -- title of a Start here guide step | ~40 chars, title font | built in tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_THE_COMMAND_CENTER_HAS_A_FEW", "The Command Center has a few tiles of its own. They work even if you have no other Fury addon. They start off. Turn on the ones you want.") -- intro text of a guide step | long, wraps | built in tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_THE_BIG_WINDOW", "The big window") -- title of a Start here guide step | ~40 chars, title font | Command Center window
ZO_CreateStringId("FURYSCOMMANDCENTER_TYPE_FURY_TO_OPEN_IT_OR", "Type /fury to open it, or click the Command Center's own icon on the strip. It has three tabs.") -- intro text of a guide step | long, wraps | Command Center window
ZO_CreateStringId("FURYSCOMMANDCENTER_BRIDGE_EVERYTHING_THAT_NEEDS_YOU_FROM", "Bridge: everything that needs you, from every Fury addon, most urgent first. Each line has a button that takes you there. Beside it: what's coming up in the next 7 days, like resets and research. On top: your gold, bag, bank and reset timers.") -- numbered guide step line about the Bridge tab | long, wraps | Command Center window
ZO_CreateStringId("FURYSCOMMANDCENTER_ADDONS_A_CARD_FOR_EACH_FURY", "Addons: a card for each Fury addon you have, with what it watches. Under them, the Fury addons you don't have yet.") -- numbered guide step line about the Addons tab | long, wraps | Command Center window
ZO_CreateStringId("FURYSCOMMANDCENTER_INBOX_THINGS_THAT_HAPPENED_WHILE_YOU", "Inbox: things that happened while you weren't looking (next step).") -- numbered guide step line about the Inbox tab | long, wraps | Command Center window
ZO_CreateStringId("FURYSCOMMANDCENTER_TRY_IT_CLICK_THE_BUTTON_THE", "Try it: click the button. The window opens next to this guide. Close it with the X to come back.") -- first-time guide (walkthrough) step text, description | long, wraps | Command Center window
ZO_CreateStringId("FURYSCOMMANDCENTER_OPEN_THE_WINDOW", "Open the window") -- first-time guide (walkthrough) LAM button, full width | ~30 chars, cut off | Command Center window
ZO_CreateStringId("FURYSCOMMANDCENTER_OPENS_THE_COMMAND_CENTER_WINDOW_ALSO", "Opens the Command Center window.\n(also /fury)") -- LAM button tooltip | long, wraps | Command Center window, slash command
ZO_CreateStringId("FURYSCOMMANDCENTER_THE_INBOX_OPTIONAL", "The inbox (optional)") -- first-time guide (walkthrough) step title | one line, ~40 chars | inbox of addon messages
ZO_CreateStringId("FURYSCOMMANDCENTER_TILES_COUNT_WHAT_NEEDS_YOU_RIGHT", "Tiles count what needs you right now. The inbox keeps a list of what happened while you weren't looking. Like research that finished, or a watched player joining your guild. The Command Center's icon on the strip shows how many are unread.") -- first-time guide (walkthrough) step intro | long, wraps | strip tiles and inbox of addon messages
ZO_CreateStringId("FURYSCOMMANDCENTER_WITH_THIS_ON_YOUR_FURY_ADDONS_2", "With this on, your Fury addons leave a line in the Inbox tab when something happens. Off: nothing is kept. Lines are kept for 14 days, at most 100.") -- LAM checkbox tooltip | long, wraps | inbox of addon messages
ZO_CreateStringId("FURYSCOMMANDCENTER_OPENS_THE_INBOX_TAB_OF_THE_2", "Opens the Inbox tab of the Command Center window.\n(also /fury inbox)") -- LAM button tooltip | long, wraps | inbox tab, slash command
ZO_CreateStringId("FURYSCOMMANDCENTER_STEALTH_MODE_OPTIONAL", "Stealth mode (optional)") -- first-time guide (walkthrough) step title | one line, ~40 chars | Stealth mode (hide names and gold)
ZO_CreateStringId("FURYSCOMMANDCENTER_SHARING_YOUR_SCREEN_TEACHING_A_CLASS", "Sharing your screen, teaching a class or streaming? Stealth mode hides your private things in every Fury addon at once. Names you list show as Hidden, and gold can show as dots. A small Stealth on badge reminds you it's on.") -- first-time guide (walkthrough) step intro | long, wraps | Stealth mode for streaming and screen sharing
ZO_CreateStringId("FURYSCOMMANDCENTER_HIDE_YOUR_PRIVATE_THINGS_RIGHT_NOW", "Hide your private things right now. Its key (Controls > Fury's Addons), /fury stealth and /fstealth do the same.") -- LAM checkbox tooltip (checkbox Stealth mode) | long, wraps | Stealth mode, keybind, slash commands
ZO_CreateStringId("FURYSCOMMANDCENTER_WITH_THIS_ON_FURY_S_ADDONS_2", "With this on, Fury's addons write gold as dots while Stealth mode is on. Off: gold shows as usual.") -- LAM checkbox tooltip | long, wraps | Stealth mode, hiding gold amounts
ZO_CreateStringId("FURYSCOMMANDCENTER_A_BUTTON_RIGHT_AFTER_THE_COMMAND_2", "A button right after the Command Center's icon on the strip: left-click turns Stealth mode on or off.") -- LAM checkbox tooltip | long, wraps | Stealth button on the strip
ZO_CreateStringId("FURYSCOMMANDCENTER_TYPE_THE_NAMES_TO_HIDE_IN", "Type the names to hide in Command Center settings > Stealth mode, one per line. It can't hide the game's own screens, other authors' addons or your chat, so check those yourself.") -- first-time guide (walkthrough) LAM description | long, wraps | Stealth mode, list of names to hide
ZO_CreateStringId("FURYSCOMMANDCENTER_ONE_MORE_THE_CLOCK", "One more: the clock") -- first-time guide (walkthrough) step title | one line, ~40 chars | 24-hour clock setting
ZO_CreateStringId("FURYSCOMMANDCENTER_HOW_SHOULD_FURY_S_ADDONS_WRITE", "How should Fury's addons write times? This one switch is for all of them.") -- first-time guide (walkthrough) step intro | long, wraps | time format for all Fury addons
ZO_CreateStringId("FURYSCOMMANDCENTER_WITH_THIS_ON_EVERY_FURY_ADDON_2", "With this on, every Fury addon writes times as 15:05. Off: 3:05 PM.") -- LAM checkbox tooltip | long, wraps | 24-hour clock
ZO_CreateStringId("FURYSCOMMANDCENTER_YOU_RE_ALL_SET", "You're all set") -- first-time guide (walkthrough) last step title | one line, ~40 chars | setup finished
ZO_CreateStringId("FURYSCOMMANDCENTER_THE_STRIP_IS_THE_INBOX_IS", "The strip is %s. The inbox is %s. Stealth mode is %s. Nothing here needs a reload.") -- first-time guide (walkthrough) LAM description, each %s is on or off | long, wraps | setup summary
ZO_CreateStringId("FURYSCOMMANDCENTER_OFF", "off") -- fragment: fills %s in The strip is %s (state word) | short | on/off state
ZO_CreateStringId("FURYSCOMMANDCENTER_NEXT_PLAY_AS_USUAL_WHEN_A", "Next: play as usual. When a tile shows a number, click it.") -- first-time guide (walkthrough) LAM description | long, wraps | strip tiles
ZO_CreateStringId("FURYSCOMMANDCENTER_OPENS_THE_COMMAND_CENTER_WINDOW_WHAT", "Opens the Command Center window: what needs you, a card for each of your Fury addons, and the inbox.\n(also /fury)") -- LAM button tooltip | long, wraps | Command Center window, slash command
ZO_CreateStringId("FURYSCOMMANDCENTER_OPEN_SETTINGS", "Open settings") -- LAM button, half width | ~14 chars, cut off | Command Center settings
ZO_CreateStringId("FURYSCOMMANDCENTER_OPENS_COMMAND_CENTER_SETTINGS_WHERE_THE", "Opens Command Center settings, where the strip, the inbox, Stealth mode and every addon's tiles have their own box.\n(also /fury settings)") -- LAM button tooltip | long, wraps | Command Center settings, slash command
ZO_CreateStringId("FURYSCOMMANDCENTER_WANT_THIS_GUIDE_AGAIN_LATER_CLICK", "Want this guide again later? Click Start here in the window's title bar, or type /fury start.") -- first-time guide (walkthrough) LAM description | long, wraps | Start here button, slash command
ZO_CreateStringId("FURYSCOMMANDCENTER_FURY_S_COMMAND_CENTER_START_HERE", "Fury's Command Center: Start here") -- first-time guide (walkthrough) window title | one line, ~45 chars | first setup

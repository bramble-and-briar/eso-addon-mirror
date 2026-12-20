-- LibFury: every text players see, in English.
-- Translations go in lang/<language>.lua (de, fr, ...) as
--   SafeAddString(ID, "translated text", 1)
-- The manifest loads this file first, then lang/$(language).lua.

-- Key name in Controls
ZO_CreateStringId("SI_BINDING_NAME_LIBFURY_STEALTH", "Turn Stealth mode on or off") -- Controls > key name | ~40 chars | stealth mode (hides accounts and gold on screen)

ZO_CreateStringId("LIBFURY_AND", ", and ") -- fragment: name .. X .. count .. LIBFURY_MORE, alert subline | no limit | held warnings
ZO_CreateStringId("LIBFURY_MORE", " more") -- fragment: name .. LIBFURY_AND .. count .. X, alert subline | no limit | held warnings
ZO_CreateStringId("LIBFURY_ALL", "All") -- LAM settings dropdown choice for chat level | ~25 chars | chat output settings; also Listen in choice
ZO_CreateStringId("LIBFURY_IMPORTANT_ONLY", "Important only") -- LAM settings dropdown choice for chat level | ~25 chars | chat output settings
ZO_CreateStringId("LIBFURY_NONE", "None") -- LAM settings dropdown choice for chat level | ~25 chars | chat output settings
ZO_CreateStringId("LIBFURY_CHAT_MESSAGES", "Chat messages") -- LAM header, turned into a box title | one line ~40 chars | chat output settings
ZO_CreateStringId("LIBFURY_WHICH_CHAT_LINES_FURY_S_ADDONS", "Which chat lines Fury's addons print.") -- LAM header hover tip | long, wraps | chat output settings
ZO_CreateStringId("LIBFURY_ALL_MY_ADDONS", "All my addons") -- LAM dropdown label | ~40 chars | chat output and theme settings, all Fury addons
ZO_CreateStringId("LIBFURY_FOR_EVERY_FURY_ADDON_AT_ONCE", "For every Fury addon at once. All: every line. Important only: warnings and things that need you. None: no lines on their own.\n\nAnswers to a command you type or a button you click always show.") -- LAM dropdown tooltip | long, wraps | chat output settings
ZO_CreateStringId("LIBFURY_SAME_AS_ALL_ADDONS", "Same as all addons") -- LAM dropdown choice | ~25 chars | per addon chat and theme settings
ZO_CreateStringId("LIBFURY_ONLY", "Only ") -- fragment: X .. addon name .. LIBFURY_SAME_AS_ALL_ADDONS_FOLLOWS_THE, LAM tooltip | long | per addon settings
ZO_CreateStringId("LIBFURY_SAME_AS_ALL_ADDONS_FOLLOWS_THE", ". Same as all addons follows the setting above.") -- fragment: LIBFURY_ONLY .. addon name .. X, LAM tooltip; quotes the option Same as all addons | long | settings
ZO_CreateStringId("LIBFURY_IMPORTANT_NOTICES_AS_POP_UPS", "Important notices as pop-ups") -- LAM checkbox label | ~40 chars | chat notices as pop-ups
ZO_CreateStringId("LIBFURY_FOR_EVERY_FURY_ADDON_AT_ONCE_2", "For every Fury addon at once. Important notices also show as a small pop-up, even when chat is set to None.") -- LAM checkbox tooltip | long, wraps | chat notices as pop-ups
ZO_CreateStringId("LIBFURY_ANSWERS_TO_A_COMMAND_YOU_TYPE", "Answers to a command you type or a button you click always show.") -- LAM description text | long, wraps | chat output settings
ZO_CreateStringId("LIBFURY_CHAT_LINES", "Chat lines") -- LAM dropdown label in a feature box | ~40 chars | chat output per feature
ZO_CreateStringId("LIBFURY_SAME_AS", "Same as ") -- fragment: X .. addon name, dropdown choice and tooltip start | ~25 chars | chat output per feature
ZO_CreateStringId("LIBFURY_FOLLOWS_THE_CHAT_MESSAGES_BOX", " follows the Chat messages box.") -- fragment: LIBFURY_SAME_AS .. addon name .. X, LAM tooltip end | long | chat output per feature
ZO_CreateStringId("LIBFURY_DO_IT_ENTER", "Do it (Enter)") -- tooltip of the confirm button in a confirm pop-up | long | confirm dialog
ZO_CreateStringId("LIBFURY_CANCEL_AND_CHANGE_NOTHING_ESC", "Cancel and change nothing (Esc)") -- tooltip of the Cancel button in a confirm pop-up | long | confirm dialog
ZO_CreateStringId("LIBFURY_UNLOCKED_DRAG_TO_MOVE", "Unlocked: drag to move") -- small tag on an unlocked HUD window, font 14 | ~25 chars | moving HUD windows
ZO_CreateStringId("LIBFURY_CLOSE_ESC", "Close (Esc)") -- tooltip of every window close button | long | windows
ZO_CreateStringId("LIBFURY_START_HERE", "Start here") -- button in window title bar, 110 px, no shrink | ~12 chars | first time guide
ZO_CreateStringId("LIBFURY_AM", " AM") -- suffix after a 12 hour clock time | 3 chars | time display
ZO_CreateStringId("LIBFURY_PM", " PM") -- suffix after a 12 hour clock time | 3 chars | time display
ZO_CreateStringId("LIBFURY_JUST_NOW", "just now") -- time ago text in lists | ~12 chars | timestamps
ZO_CreateStringId("LIBFURY_MIN_AGO", " min ago") -- fragment: number .. X, time ago in lists | ~10 chars | timestamps
ZO_CreateStringId("LIBFURY_H_AGO", " h ago") -- fragment: number .. X, time ago in lists | ~10 chars | timestamps
ZO_CreateStringId("LIBFURY_N1_DAY_AGO", "1 day ago") -- time ago text in lists | ~12 chars | timestamps
ZO_CreateStringId("LIBFURY_DAYS_AGO", " days ago") -- fragment: number .. X, time ago in lists | ~10 chars | timestamps
ZO_CreateStringId("LIBFURY_CLICK_TO_OPEN_OR_CLOSE_THIS", "Click to open or close this box.") -- tooltip of a settings box (LAM submenu) | long | settings layout
ZO_CreateStringId("LIBFURY_ON", "  |c5EE6A0on|r") -- fragment: box name .. X, colored state after a settings box title | ~5 chars | settings layout
ZO_CreateStringId("LIBFURY_OFF", "  |c8A86B0off|r") -- fragment: box name .. X, colored state after a settings box title | ~5 chars | settings layout
ZO_CreateStringId("LIBFURY_CLICK_TO_SHOW_OR_HIDE_THE", "Click to show or hide the ") -- fragment: X .. box name .. LIBFURY_SETTINGS, settings box tooltip | long | settings layout
ZO_CreateStringId("LIBFURY_SETTINGS", " settings.") -- fragment: LIBFURY_CLICK_TO_SHOW_OR_HIDE_THE .. box name .. X, tooltip end | long | settings layout
ZO_CreateStringId("LIBFURY_MORE_FROM_FURY", "More from Fury") -- section title at end of Start here and settings page | one line ~30 chars | other Fury addons
ZO_CreateStringId("LIBFURY_ALL_FREE_ON_ESOUI_AND_IN", "All free on ESOUI and in Minion: search for \"Fury's\".") -- footer text under the More from Fury list | wraps | other Fury addons
ZO_CreateStringId("LIBFURY_MAKE_YOUR_OTHER_ACCOUNTS_ON_THIS", "make your other accounts on this PC match your main one: settings, keybinds, addon settings and builds.") -- addon blurb after its name, More from Fury list | wraps | Account Sync addon
ZO_CreateStringId("LIBFURY_MORE_BUILDS_THAN_THE_ARMORY_HAS", "more builds than the armory has slots: unlimited variations of skills, bars, attributes, gear and champion points, loaded with a step-by-step checklist.") -- addon blurb after its name, More from Fury list | wraps | Armory Toolset addon, armory builds
ZO_CreateStringId("LIBFURY_EVERY_CHARACTER_ON_ONE_BOARD_SKILL", "every character on one board: skill lines, crafting, research, daily writs, wallet and gear.") -- addon blurb after its name, More from Fury list | wraps | Character Tracker addon, crafting
ZO_CreateStringId("LIBFURY_ONE_SMALL_STRIP_AND_ONE_PAGE", "one small strip and one page for all your Fury addons: what needs you right now, in each of them.") -- addon blurb after its name, More from Fury list | wraps | Command Center addon
ZO_CreateStringId("LIBFURY_AN_OFFICER_S_TOOLKIT_BANK_ALERTS", "an officer's toolkit: bank alerts, member and inactivity reports, trader week totals, raffles, event sign-ups and recruiting.") -- addon blurb after its name, More from Fury list | wraps | Guild Toolset addon, guild officers
ZO_CreateStringId("LIBFURY_EVERY_ITEM_YOU_OWN_IN_ONE", "every item you own in one list, across all your characters, the bank and your houses, with export to Excel.") -- addon blurb after its name, More from Fury list | wraps | Inventory addon, items
ZO_CreateStringId("LIBFURY_SMALL_COMFORTS_FOR_EVERYDAY_PLAY_SELECT", "small comforts for everyday play: Select all when you deconstruct, a fishing bite alert with the right bait, a queue alert and a lock for everything you wear.") -- addon blurb after its name, More from Fury list | wraps | QoL addon, crafting, fishing, queue
ZO_CreateStringId("LIBFURY_FOR_TANKS_A_WARNING_WHEN_YOUR", "for tanks: a warning when your target isn't taunted, a taunt list with timers, a meter and a page with your mitigation against the caps.") -- addon blurb after its name, More from Fury list | wraps | Tank addon, combat taunts
ZO_CreateStringId("LIBFURY_OPENS_THE_ESOUI_PAGE_OF", "Opens the ESOUI page of ") -- fragment: X .. addon name .. LIBFURY_IN_YOUR_WEB_BROWSER_THE_GAME, tooltip | long | addon web page
ZO_CreateStringId("LIBFURY_IN_YOUR_WEB_BROWSER_THE_GAME", " in your web browser. The game asks first.") -- fragment: LIBFURY_OPENS_THE_ESOUI_PAGE_OF .. addon name .. X, tooltip end | long | addon web page
ZO_CreateStringId("LIBFURY_OVERVIEW", "Overview") -- first entry in the settings window side menu | ~20 chars | settings window
ZO_CreateStringId("LIBFURY_SUGGESTED_FOR_A_FIRST_SETUP_IT", "Suggested for a first setup. It stays off until you turn it on yourself.") -- extra line in a setting tooltip during the guide | long, wraps | first time guide
ZO_CreateStringId("LIBFURY_NOTE", "Note: ") -- fragment: X .. warning text, setting tooltip line | long | settings
ZO_CreateStringId("LIBFURY_NEEDS_A_UI_RELOAD_TO_TAKE", "Needs a UI reload to take effect.") -- line in a setting tooltip | long, wraps | settings needing UI reload
ZO_CreateStringId("LIBFURY_SUGGESTED", "   |cA08CFF(suggested)|r") -- colored tag after a checkbox name in the guide | ~14 chars | first time guide
ZO_CreateStringId("LIBFURY_ON_2", "On") -- state word next to a checkbox in settings window | tight, ~5 chars | settings
ZO_CreateStringId("LIBFURY_OFF_2", "Off") -- state word next to a checkbox in settings window | tight, ~5 chars | settings
ZO_CreateStringId("LIBFURY_TICK_ALL", "Tick all") -- right click menu item on a multi pick dropdown | ~20 chars | dropdown with check boxes
ZO_CreateStringId("LIBFURY_CLEAR_ALL", "Clear all") -- right click menu item on a multi pick dropdown, unticks all | ~20 chars | dropdown with check boxes
ZO_CreateStringId("LIBFURY_SETTINGS_2", "Settings") -- section heading on a settings page; also gear button tooltip | one line ~30 chars | settings
ZO_CreateStringId("LIBFURY_BACK_TO_TOP", "Back to top") -- small link at right of a group heading in side menu, ~84 px | tight, ~12 chars | settings window
ZO_CreateStringId("LIBFURY_SCROLLS_THIS_LIST_BACK_TO_THE", "Scrolls this list back to the top.") -- tooltip of Back to top link | long | settings window
ZO_CreateStringId("LIBFURY_STEP_OF", "Step %d of %d") -- step counter label at bottom of guide window | ~20 chars | first time guide
ZO_CreateStringId("LIBFURY_CLOSE", "Close") -- Next button text on last step, Fury button 120 px | ~14 chars | first time guide
ZO_CreateStringId("LIBFURY_NEXT", "Next") -- Fury button 120 px, guide window | ~14 chars | first time guide
ZO_CreateStringId("LIBFURY_THE_NEXT_STEP_ON_THE_LAST", "The next step. On the last step, closes this guide.") -- tooltip of Next button | long | first time guide
ZO_CreateStringId("LIBFURY_BACK", "Back") -- Fury button 110 px, guide window | ~12 chars | first time guide
ZO_CreateStringId("LIBFURY_THE_STEP_BEFORE", "The step before.") -- tooltip of Back button | long | first time guide
ZO_CreateStringId("LIBFURY_SKIP", "Skip") -- Fury button 110 px, guide window | ~12 chars | first time guide
ZO_CreateStringId("LIBFURY_CLOSES_THIS_GUIDE_WHAT_YOU_PICKED", "Closes this guide. What you picked so far is saved. Start here, in the title bar, brings it back.") -- tooltip of Skip button | long | first time guide
ZO_CreateStringId("LIBFURY_WHAT_EACH_FEATURE_DOES_IN_PLAIN", "What each feature does, in plain words.") -- tooltip of Start here button | long | first time guide
ZO_CreateStringId("LIBFURY_SEARCH_SETTINGS", "Search settings") -- grey hint text in empty search box, side menu width | ~25 chars | settings search
ZO_CreateStringId("LIBFURY_TYPE_A_WORD_TO_KEEP_ONLY", "Type a word to keep only the parts whose settings or tips hold it. Esc clears it.") -- tooltip of the settings search box | long | settings search
ZO_CreateStringId("LIBFURY_JUMP_TO", "Jump to:") -- label before a row of group links | ~12 chars | settings window
ZO_CreateStringId("LIBFURY_SCROLLS_THE_LIST_TO_THE", "Scrolls the list to the ") -- fragment: X .. group title .. LIBFURY_GROUP, link tooltip | long | settings window
ZO_CreateStringId("LIBFURY_GROUP", " group.") -- fragment: LIBFURY_SCROLLS_THE_LIST_TO_THE .. group title .. X, tooltip end | long | settings window
ZO_CreateStringId("LIBFURY_NOTHING_FOUND_ESC_CLEARS_THE_SEARCH", "Nothing found. Esc clears the search.") -- text shown when search finds nothing | wraps | settings search
ZO_CreateStringId("LIBFURY_TICK_AS_MANY_AS_YOU_LIKE", "Tick as many as you like. The first line clears the others.") -- hint text in multi pick dropdowns | wraps | dropdown with check boxes
ZO_CreateStringId("LIBFURY_PICKED", "%d picked") -- dropdown label when 3 or more items are ticked | ~15 chars | dropdown with check boxes
ZO_CreateStringId("LIBFURY_SEARCH", "Search") -- grey hint text in empty search box | ~15 chars | list search
ZO_CreateStringId("LIBFURY_CLEAR_THE_SEARCH", "Clear the search") -- tooltip of the clear search button | long | list search
ZO_CreateStringId("LIBFURY_CTRL_CLICK_PICKS_SEVERAL_ROWS_SHIFT", "Ctrl-click picks several rows, Shift-click a whole range.") -- hint text in lists with row selection | wraps | list selection
ZO_CreateStringId("LIBFURY_ONE_SMALL_STRIP_AND_ONE_PAGE_2", "One small strip and one page for all your Fury addons: what needs you right now, in each of them. It isn't installed.") -- panel text, font 16, wraps | wraps | Command Center not installed
ZO_CreateStringId("LIBFURY_TO_GET_IT_IN_MINION_SEARCH", "To get it, in Minion, search for") -- panel text, followed by the addon name on its own line | wraps | Command Center not installed
ZO_CreateStringId("LIBFURY_OPEN_ITS_ESOUI_PAGE", "Open its ESOUI page") -- button in a panel | ~25 chars (guess) | Command Center addon web page
ZO_CreateStringId("LIBFURY_OR_COPY_THE_LINK_CLICK_THE", "Or copy the link: click the box, then Ctrl+C.") -- panel text under the link box | wraps | copying a web link
ZO_CreateStringId("LIBFURY_THE_LINK_TO", "The link to ") -- fragment: X .. addon name .. LIBFURY_ON_ESOUI_CLICK_IT_TO_SELECT, tooltip | long | copying a web link
ZO_CreateStringId("LIBFURY_ON_ESOUI_CLICK_IT_TO_SELECT", " on ESOUI. Click it to select it, then press Ctrl+C to copy it.") -- fragment: LIBFURY_THE_LINK_TO .. addon name .. X, tooltip end | long | copying a web link
ZO_CreateStringId("LIBFURY_DON_T_SHOW_AGAIN", "Don't show again") -- button in a panel | ~20 chars (guess) | Command Center hint panel
ZO_CreateStringId("LIBFURY_HIDES_THIS_PANEL_FOR_GOOD_IN", "Hides this panel for good, in every Fury addon. Installing ") -- fragment: X .. addon name .. LIBFURY_LATER_WORKS_THE_SAME_EITHER_WAY, button tooltip | long | hint panel
ZO_CreateStringId("LIBFURY_LATER_WORKS_THE_SAME_EITHER_WAY", " later works the same either way.") -- fragment: LIBFURY_HIDES_THIS_PANEL_FOR_GOOD_IN .. addon name .. X, tooltip end | long | hint panel
ZO_CreateStringId("LIBFURY_MOVING_WINDOWS_DRAG_ANY_OF_THEM", "Moving windows: drag any of them. Esc when done.") -- banner text at top of screen while moving windows | ~50 chars, one line | moving HUD windows
ZO_CreateStringId("LIBFURY_DONE", "Done") -- Fury button in the move banner | ~10 chars | moving HUD windows
ZO_CreateStringId("LIBFURY_LOCKS_EVERY_WINDOW_WHERE_IT_IS", "Locks every window where it is and takes you back to where you were.") -- tooltip of Done button | long | moving HUD windows
ZO_CreateStringId("LIBFURY_HIDDEN", "Hidden") -- placeholder shown instead of a hidden name or value | ~10 chars | stealth mode
ZO_CreateStringId("LIBFURY_STEALTH_ON", "Stealth on") -- on screen badge, width fits the text, font 20 | ~15 chars | stealth mode
ZO_CreateStringId("LIBFURY_FURY_S_ADDONS", "|cA08CFF[Fury's addons]|r ") -- chat prefix, never translated | -- | chat output
ZO_CreateStringId("LIBFURY_STEALTH_MODE_IS_ON_HIDDEN_ACCOUNTS", "Stealth mode is on: hidden accounts, gold amounts and your private addons are hidden. The same key, or /fstealth, turns it off.") -- chat line | no limit | stealth mode
ZO_CreateStringId("LIBFURY_STEALTH_MODE_IS_OFF_EVERYTHING_SHOWS", "Stealth mode is off. Everything shows again.") -- chat line | no limit | stealth mode
ZO_CreateStringId("LIBFURY_WANT_IN_TYPE_CODE_IN_CHAT", "Want in? Type {code} in chat or whisper it to me for a group invite.") -- default chat ad that other players read, max ad length applies | ~90 chars | group auto invite
ZO_CreateStringId("LIBFURY_AUTO_INVITE_IS_OFF_TURNED_OFF", "Auto invite is off (turned off in settings).") -- chat line | no limit | group auto invite
ZO_CreateStringId("LIBFURY_AD", "Ad %d: %s") -- label of a saved ad in a dropdown | ~40 chars | group auto invite ads
ZO_CreateStringId("LIBFURY_FULL_PAUSED", "FULL (paused)") -- status text | ~20 chars | group auto invite
ZO_CreateStringId("LIBFURY_THE_INVITE_CODE_IS_NOW", "The invite code is now %s.") -- chat line | no limit | group auto invite code
ZO_CreateStringId("LIBFURY_KICK_OFFLINE_MEMBERS_IS_ON_WHILE", "Kick offline members is on: while Auto invite is on and you lead the group, anyone offline for %d minutes is removed from the group.") -- chat line | no limit | group auto invite, kick offline members
ZO_CreateStringId("LIBFURY_KICK_OFFLINE_MEMBERS_IS_OFF", "Kick offline members is off.") -- chat line | no limit | group auto invite, kick offline members
ZO_CreateStringId("LIBFURY_KICK_OFFLINE_MEMBERS_AFTER_MINUTES_OFFLINE", "Kick offline members: after %d minutes offline.") -- chat line | no limit | group auto invite, kick offline members
ZO_CreateStringId("LIBFURY_AUTO_INVITE_PUBLIC_CHAT", "Auto invite: public chat") -- title of a confirm pop-up | one line ~40 chars | group auto invite
ZO_CreateStringId("LIBFURY_YOUR_CODE_IS_IN_ZONE_SAY", "Your code is %s. In zone, say and yell, anyone who types %s gets an invite while Auto invite is on, also when they meant someone else's call. With Dynamic group that's often what you want. Cancel unticks Public chat again.\n\nYou'll only see this note once.") -- text of a confirm pop-up | wraps | group auto invite in public chat
ZO_CreateStringId("LIBFURY_KEEP_IT", "Keep it") -- confirm pop-up button | ~14 chars | group auto invite
ZO_CreateStringId("LIBFURY_IT_INVITES_ANYONE_WHO_TYPES_IT", "It invites anyone who types it until your group has %d, then turns off.") -- status line in panel and chat | wraps | group auto invite fill size
ZO_CreateStringId("LIBFURY_IT_INVITES_FOR_UP_TO_THE", "It invites for %s: up to the event's group size (%d)%s, then turns off.") -- status line; %s event title, %d size, %s optional CP part | wraps | group auto invite for an event
ZO_CreateStringId("LIBFURY_THE_EVENT", "the event") -- stand-in for a missing event title in a status line | ~15 chars | group auto invite for an event
ZO_CreateStringId("LIBFURY_AND_CP", " and CP %d") -- fragment: joined after the event size in a status line | ~12 chars | group auto invite min CP
ZO_CreateStringId("LIBFURY_DYNAMIC_GROUP_IT_INVITES_ANYONE_WHO", "Dynamic group: it invites anyone who types it up to a full group, pauses while the group is full and invites again when a spot opens.") -- status line | wraps | group auto invite, dynamic group
ZO_CreateStringId("LIBFURY_YOUR_GROUP_ALREADY_HAS_SO_THERE", "Your group already has %d, so there's nobody to invite for a group of %d.") -- chat line | no limit | group auto invite
ZO_CreateStringId("LIBFURY_AUTO_INVITE_IS_ON_CODE", "Auto invite is on. Code: %s. %s") -- chat line, second %s is the status line | no limit | group auto invite
ZO_CreateStringId("LIBFURY_AUTO_INVITE_IS_OFF", "Auto invite is off.") -- chat line | no limit | group auto invite
ZO_CreateStringId("LIBFURY_YOUR_GROUP_HAS_NOW_THE_SIZE", "Your group has %d now, the size you picked. Auto invite is off.") -- chat line | no limit | group auto invite
ZO_CreateStringId("LIBFURY_YOUR_GROUP_HAS_NOW_THE_EVENT", "Your group has %d now, the event's full group. Auto invite is off.") -- chat line | no limit | group auto invite for an event
ZO_CreateStringId("LIBFURY_YOUR_GROUP_HAS_NOW_SO_IT", "Your group has %d now, so it's full. Auto invite is paused and picks up again when someone leaves.") -- chat line | no limit | group auto invite, dynamic group
ZO_CreateStringId("LIBFURY_A_SPOT_OPENED_OF_AUTO_INVITE", "A spot opened (%d of %d). Auto invite is inviting again. Code: %s.") -- chat line | no limit | group auto invite, dynamic group
ZO_CreateStringId("LIBFURY_TYPED_THE_INVITE_CODE_BUT_ONLY", "%s typed the invite code, but only the group leader can invite.") -- chat line, %s is a player link | no limit | group auto invite, group leader
ZO_CreateStringId("LIBFURY_TYPED_THE_INVITE_CODE_BUT_THE", "%s typed the invite code, but the group is full%s. Not invited.") -- chat line, second %s is an optional note | no limit | group auto invite
ZO_CreateStringId("LIBFURY_COUNTING_INVITES_NOT_ANSWERED_YET", " (counting invites not answered yet)") -- fragment: optional note inside LIBFURY_TYPED_THE_INVITE_CODE_BUT_THE | -- | group auto invite
ZO_CreateStringId("LIBFURY_TYPED_THE_INVITE_CODE_BUT_HAS", "%s typed the invite code, but has CP %d (the event needs %d). Not invited.") -- chat line | no limit | group auto invite, event min CP
ZO_CreateStringId("LIBFURY_INVITED_TYPED_THE_INVITE_CODE", "Invited %s (typed the invite code%s).") -- chat line, second %s is LIBFURY_CP or empty | no limit | group auto invite
ZO_CreateStringId("LIBFURY_CP", ", CP %d") -- fragment: optional CP part inside LIBFURY_INVITED_TYPED_THE_INVITE_CODE | -- | group auto invite
ZO_CreateStringId("LIBFURY_YOU_LEFT_THE_GROUP_OR_IT", "You left the group, or it broke up. Auto invite is off.") -- chat line | no limit | group auto invite
ZO_CreateStringId("LIBFURY_REMOVED_FROM_THE_GROUP_OFFLINE_FOR", "Removed %s from the group: offline for %d minutes (Kick offline members).") -- chat line | no limit | group auto invite, kick offline members
ZO_CreateStringId("LIBFURY_YOU_RE_TYPING_IN_CHAT_SEND", "You're typing in chat. Send or close that first, then try again.") -- chat line | no limit | chat box in use
ZO_CreateStringId("LIBFURY_PUBLIC_CHAT", "Public chat") -- part of a list of chats joined by commas | ~20 chars | group auto invite Listen in
ZO_CreateStringId("LIBFURY_WHISPERS_ONLY", "whispers only") -- stand-in when no chat is picked | ~20 chars | group auto invite Listen in
ZO_CreateStringId("LIBFURY_AUTO_INVITE_CODE_LISTEN_IN_WHISPERS", "Auto invite\nCode: %s\nListen in: %s (whispers always)\n\n%s\n\n%s") -- hover tip of the group button | long, wraps | group auto invite
ZO_CreateStringId("LIBFURY_CLICK_TO_TURN_IT_OFF_THE", "Click to turn it off. The gear opens Auto invite.") -- last line of the group button tip | long | group auto invite
ZO_CreateStringId("LIBFURY_CLICK_TO_TURN_IT_ON_THE", "Click to turn it on. The gear opens Auto invite.") -- last line of the group button tip | long | group auto invite
ZO_CreateStringId("LIBFURY_OPEN_AUTO_INVITE_CODE_FILL_TO", "Open Auto invite: code, Fill to, Listen in, code ad.") -- tooltip of the gear next to the group button | long | group auto invite settings
ZO_CreateStringId("LIBFURY_ON_3", "|c5EE6A0ON|r") -- colored state word after Auto invite: on a bar button | tight, ~5 chars | group auto invite
ZO_CreateStringId("LIBFURY_OFF_3", "|cFFA45COFF|r") -- colored state word after Auto invite: on a bar button | tight, ~5 chars | group auto invite
ZO_CreateStringId("LIBFURY_FULL", "|cFFC857FULL|r") -- colored state word after Auto invite: on a bar button | tight, ~5 chars | group auto invite
ZO_CreateStringId("LIBFURY_AUTO_INVITE", "Auto invite: ") -- fragment: X .. ON/OFF/FULL word, bar button, font shrinks | ~16 chars | group auto invite
ZO_CreateStringId("LIBFURY_AUTO_INVITE_2", "Auto invite") -- feature name in Command Center list | ~25 chars | group auto invite
ZO_CreateStringId("LIBFURY_AUTO_INVITE_IS_OFF_2", "Auto invite is off") -- status line in Command Center | ~40 chars | group auto invite
ZO_CreateStringId("LIBFURY_AUTO_INVITE_OF_CODE", "Auto invite %s (%d of %d), code %s") -- status line in Command Center; %s FULL/ON, %d of %d, %s code | ~40 chars | group auto invite
ZO_CreateStringId("LIBFURY_FULL_2", "FULL") -- state word inside a status line | ~5 chars | group auto invite
ZO_CreateStringId("LIBFURY_ON_4", "ON") -- state word inside a status line | ~5 chars | group auto invite
ZO_CreateStringId("LIBFURY_LIGHTS_WHILE_AUTO_INVITE_IS_ON", "Lights while Auto invite is on: anyone who types your code where you listen gets a group invite. Click to open Auto invite.") -- tooltip in Command Center | long | group auto invite
ZO_CreateStringId("LIBFURY_THE_LINE_COPY_PUTS_IN_THE", "The line Copy puts in the chat box. {code} becomes your code, so changing the code never breaks it. Enter saves, Esc cancels.") -- tooltip of the ad text box | long | group auto invite ads
ZO_CreateStringId("LIBFURY_DEFAULT", "Default") -- Fury button in ad editor pop-up | ~12 chars | group auto invite ads
ZO_CreateStringId("LIBFURY_PUTS_THE_FIRST_LINE_IN_THE", "Puts the first line in the box: ") -- fragment: X .. default ad text, button tooltip | long | group auto invite ads
ZO_CreateStringId("LIBFURY_SAVE", "Save") -- Fury button 150 px in ad editor pop-up | ~14 chars | group auto invite ads
ZO_CreateStringId("LIBFURY_SAVES_THIS_CODE_AD_ENTER", "Saves this code ad (Enter).") -- tooltip of Save button | long | group auto invite ads
ZO_CreateStringId("LIBFURY_CLOSES_THIS_AND_CHANGES_NOTHING_ESC", "Closes this and changes nothing (Esc).") -- tooltip of Cancel button | long | group auto invite ads
ZO_CreateStringId("LIBFURY_CODE_IS_YOUR_CODE_OF_LETTERS", "{code} is your code. %d of %d letters") -- counter under the ad text box, small font | ~45 chars | group auto invite ads
ZO_CreateStringId("LIBFURY_NEW_CODE_AD", "New code ad") -- pop-up title | one line ~30 chars | group auto invite ads
ZO_CreateStringId("LIBFURY_EDIT_CODE_AD", "Edit code ad %d") -- pop-up title | one line ~30 chars | group auto invite ads
ZO_CreateStringId("LIBFURY_INVITE_BY_CODE", "Invite by code") -- panel heading, header font | one line ~30 chars | group auto invite
ZO_CreateStringId("LIBFURY_TURN_ON", "Turn on") -- Fury button, turns the feature on | ~12 chars | group auto invite
ZO_CreateStringId("LIBFURY_TURNS_AUTO_INVITE_ON_AS_FILL", "Turns Auto invite on (as Fill to says) or off. While it's on, anyone who types %s (upper or lower case) in a chat you listen in, or whispers it to you, gets a group invite while you lead the group or are solo. Starts turned off at every login, and turns itself off when you leave the group or it breaks up.") -- tooltip of Turn on / Turn off button | long | group auto invite
ZO_CreateStringId("LIBFURY_THE_INVITE_CODE_THE_WHOLE_CHAT", "The invite code: the whole chat message has to be this (upper or lower case). Type a new one and press Enter.") -- tooltip of the code text box | long | group auto invite code
ZO_CreateStringId("LIBFURY_FILL_TO", "Fill to") -- row label left of a dropdown | tight, ~14 chars | group auto invite fill size
ZO_CreateStringId("LIBFURY_LISTEN_IN", "Listen in") -- row label left of a dropdown | tight, ~14 chars | group auto invite chats
ZO_CreateStringId("LIBFURY_OFFLINE_MEMBERS", "Offline members") -- row label left of an on/off button | tight, ~18 chars | group auto invite, kick offline
ZO_CreateStringId("LIBFURY_KICK_OFFLINE_MEMBERS_WHILE_AUTO_INVITE", "Kick offline members: while Auto invite is on (or paused because the group is full) and you lead the group, anyone in the group offline for the minutes set here is removed from the group, so their spot opens for someone who types the code. A chat line says who and why. Starts turned off.") -- tooltip of the Kick offline button | long | group auto invite, kick offline
ZO_CreateStringId("LIBFURY_AFTER", "after") -- small label between the 170 px button and the minutes box | ~6 chars | kick offline
ZO_CreateStringId("LIBFURY_MINUTES_SOMEONE_HAS_TO_BE_OFFLINE", "Minutes someone has to be offline before they're removed (1 to 60). Counted from when it first sees them offline. Press Enter to save.") -- tooltip of the minutes box | long | kick offline
ZO_CreateStringId("LIBFURY_MINUTES", "minutes") -- label after the minutes box | ~10 chars | kick offline
ZO_CreateStringId("LIBFURY_CODE_AD", "Code ad") -- row label left of a dropdown | tight, ~14 chars | group auto invite ads
ZO_CreateStringId("LIBFURY_ADD", "Add") -- Fury button 90 px | ~10 chars | group auto invite ads
ZO_CreateStringId("LIBFURY_ADDS_A_NEW_CODE_AD_UP", "Adds a new code ad (up to %d): a pop-up to type it in.") -- tooltip of Add button | long | group auto invite ads
ZO_CreateStringId("LIBFURY_EDIT", "Edit") -- Fury button 90 px | ~10 chars | group auto invite ads
ZO_CreateStringId("LIBFURY_CHANGES_THE_PICKED_CODE_AD_IN", "Changes the picked code ad in a pop-up.") -- tooltip of Edit button | long | group auto invite ads
ZO_CreateStringId("LIBFURY_COPY", "Copy") -- Fury button 90 px | ~10 chars | group auto invite ads
ZO_CreateStringId("LIBFURY_PUTS_THE_PICKED_CODE_AD_IN", "Puts the picked code ad in the chat box, with your code filled in. You can change it there, then press Enter.") -- tooltip of Copy button | long | group auto invite ads
ZO_CreateStringId("LIBFURY_DELETE", "Delete") -- Fury button 90 px; also confirm button | ~10 chars | group auto invite ads
ZO_CreateStringId("LIBFURY_DELETE_THIS_CODE_AD", "Delete this code ad?") -- confirm pop-up title | one line ~30 chars | group auto invite ads
ZO_CreateStringId("LIBFURY_DELETES_THE_PICKED_CODE_AD_ASKS", "Deletes the picked code ad (asks first). The last one left can't be deleted.") -- tooltip of Delete button | long | group auto invite ads
ZO_CreateStringId("LIBFURY_COPY_PUTS_THE_PICKED_AD_IN", "Copy puts the picked ad in the chat box.") -- small muted note under the ad buttons | ~45 chars | group auto invite ads
ZO_CreateStringId("LIBFURY_TURNS_AUTO_INVITE_ON_AS_FILL_2", "Turns Auto invite on (as Fill to says) or off.") -- tooltip of Turn on button at panel bottom | long | group auto invite
ZO_CreateStringId("LIBFURY_OFF_TURN_ON", "Off. Turn on: ") -- fragment: X .. status line, panel status | wraps | group auto invite
ZO_CreateStringId("LIBFURY_TURN_OFF", "Turn off") -- Fury button, turns the feature off | ~12 chars | group auto invite
ZO_CreateStringId("LIBFURY_THE_EVENT_S_GROUP_THEN_OFF", "The event's group (%d), then off") -- dropdown choice, min 280 px | ~35 chars | group auto invite fill size
ZO_CreateStringId("LIBFURY_FILLS", "Fills ") -- fragment: X .. event title .. LIBFURY_S_GROUP_THEN_TURNS_OFF, choice tooltip | long | event group
ZO_CreateStringId("LIBFURY_S_GROUP_THEN_TURNS_OFF", "'s group, then turns off.") -- fragment: LIBFURY_FILLS .. event title .. X, choice tooltip end | long | event group
ZO_CreateStringId("LIBFURY_DYNAMIC_GROUP_KEEP_IT_FULL", "Dynamic group: keep it full") -- dropdown choice, min 280 px | ~35 chars | group auto invite fill size
ZO_CreateStringId("LIBFURY_IA_2_THEN_OFF", "IA (2), then off") -- dropdown choice; IA is Infinite Archive | ~35 chars | group auto invite fill size
ZO_CreateStringId("LIBFURY_GROUP_4_THEN_OFF", "Group (4), then off") -- dropdown choice | ~35 chars | group auto invite fill size
ZO_CreateStringId("LIBFURY_TRIAL_12_THEN_OFF", "Trial (12), then off") -- dropdown choice | ~35 chars | group auto invite fill size, trials
ZO_CreateStringId("LIBFURY_HOW_FAR_AUTO_INVITE_GOES_WHEN", "How far Auto invite goes when you turn it on. Picked while it's on, it switches right away.") -- tooltip of the Fill to dropdown | long | group auto invite fill size
ZO_CreateStringId("LIBFURY_PUBLIC_CHAT_SAY_YELL_ZONE", "Public chat (say, yell, zone)") -- choice in a multi pick dropdown, min 240 px | ~30 chars | group auto invite chats
ZO_CreateStringId("LIBFURY_THE_CHATS_WHERE_TYPING_THE_CODE", "The chats where typing the code gets an invite: your guilds (their officer chat too) and public chat (say, yell and every zone channel). Whispers always count.") -- tooltip of the Listen in dropdown | long | group auto invite chats
ZO_CreateStringId("LIBFURY_KICK_OFFLINE_ON", "Kick offline: |c5EE6A0ON|r") -- text on a 170 px Fury button, font shrinks | ~22 chars | kick offline
ZO_CreateStringId("LIBFURY_KICK_OFFLINE_OFF", "Kick offline: |cFFA45COFF|r") -- text on a 170 px Fury button, font shrinks | ~22 chars | kick offline
ZO_CreateStringId("LIBFURY_YOUR_SAVED_CODE_ADS_UP_TO", "Your saved code ads (up to %d), in the order you made them. Copy uses the picked one.") -- tooltip of the saved ads dropdown | long | group auto invite ads
ZO_CreateStringId("LIBFURY_HOW_IT_WORKS", "|cECEAF8How it works|r\n") -- heading line of the How it works text block | wraps | group auto invite help
ZO_CreateStringId("LIBFURY_ANYONE_WHO_TYPES_THE_CODE_IN", "Anyone who types the code in a chat you listen in, or whispers it to you, gets a group invite while you lead the group or are solo. One answer per person a minute.\n\n") -- help text block in the panel | wraps | group auto invite help
ZO_CreateStringId("LIBFURY_DYNAMIC_GROUP_INVITES_UNTIL_THE_GROUP", "|cECEAF8Dynamic group|r: invites until the group is full, pauses (FULL) and starts again by itself when a spot opens, until you turn it off.\n") -- help text block in the panel | wraps | group auto invite, dynamic group
ZO_CreateStringId("LIBFURY_THE_EVENT_S_GROUP_FILLS_THE", "|cECEAF8The event's group|r: fills the pasted event's group (its size and CP), then turns off.\n") -- help text block in the panel | wraps | group auto invite for an event
ZO_CreateStringId("LIBFURY_IA_GROUP_TRIAL_FILLS_THE_GROUP", "|cECEAF8IA / Group / Trial|r: fills the group to 2 / 4 / 12, then turns off.\n\n") -- help text block in the panel | wraps | group auto invite fill size
ZO_CreateStringId("LIBFURY_IT_ALWAYS_TURNS_OFF_WHEN_YOU", "It always turns off when you leave the group or it breaks up, and at every login. Kick offline only works while it's on or paused.") -- help text block in the panel | wraps | group auto invite
ZO_CreateStringId("LIBFURY_THEME", "Theme") -- LAM header, turned into a box title | one line ~40 chars | addon look and colors
ZO_CreateStringId("LIBFURY_THEME_TIP", "How Fury's addons look: Fury's theme (navy and violet) or the ESO theme (the game's own look).") -- LAM header hover tip | long, wraps | addon look and colors
ZO_CreateStringId("LIBFURY_THEME_ALL_TIP", "For every Fury addon at once.") -- LAM settings tooltip for the all-addons theme drop-down | long, wraps | UI theme for all Fury addons
ZO_CreateStringId("LIBFURY_THEME_FURY", "Fury's theme") -- LAM drop-down choice (theme name) | ~25 chars in drop-down | UI theme (navy and violet look)
ZO_CreateStringId("LIBFURY_THEME_ESO", "ESO theme") -- LAM drop-down choice (theme name) | ~25 chars in drop-down | UI theme (game-style windows)
ZO_CreateStringId("LIBFURY_THEME_NOTE", "Fury's theme is navy and violet. The ESO theme looks like the game's own windows: black, see-through, tan text and the game's fonts. A new theme shows after a reload of the UI.") -- LAM settings description text | long, wraps | UI theme colors, fonts, needs UI reload
ZO_CreateStringId("LIBFURY_THEME_RELOAD_TITLE", "Reload the UI now?") -- confirm dialog title (T.Confirm) | one line, ~35 chars | reload UI after theme change
ZO_CreateStringId("LIBFURY_THEME_RELOAD_TEXT", "The new theme shows after a reload of the UI. Cancel keeps it for your next reload or login.") -- confirm dialog body text, Cancel = the dialog button | long, wraps | reload UI after theme change
ZO_CreateStringId("LIBFURY_THEME_RELOAD_NOW", "Reload now") -- confirm dialog button (Fury button) | ~14 chars, font shrinks to 13 | reload UI after theme change

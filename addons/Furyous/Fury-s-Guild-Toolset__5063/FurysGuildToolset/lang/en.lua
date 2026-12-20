-- Fury's Guild Toolset: every text players see, in English.
-- Translations go in lang/<language>.lua (de, fr, ...) as
--   SafeAddString(ID, "translated text", 1)
-- The manifest loads this file first, then lang/$(language).lua.

-- Key names in Controls
ZO_CreateStringId("SI_BINDING_NAME_FURYGMT_CRIER_MENU", "Guild Crier: open/close message menu") -- Controls > key name | ~40 chars | guild crier (guild chat ads)
ZO_CreateStringId("SI_BINDING_NAME_FURYGMT_CRIER_POST", "Guild Crier: post next rotation message") -- Controls > key name | ~40 chars | guild crier (guild chat ads)
ZO_CreateStringId("SI_BINDING_NAME_FURYGMT_REPORT", "Open/close the report window") -- Controls > key name | ~40 chars | guild toolset report window
ZO_CreateStringId("SI_BINDING_NAME_FURYGMT_BANKJUNK", "Guild bank: clear out marked junk") -- Controls > key name | ~40 chars | guild bank junk cleanup
ZO_CreateStringId("SI_BINDING_NAME_FURYGMT_DECONJUNK", "Crafting station: deconstruct guild bank junk") -- Controls > key name | ~40 chars | crafting deconstruction of guild bank junk
ZO_CreateStringId("SI_BINDING_NAME_FURYGMT_CONGRATS", "Anniversaries: put the next congratulation in chat") -- Controls > key name | ~40 chars | guild member anniversaries
ZO_CreateStringId("SI_BINDING_NAME_FURYGMT_RECRUIT_AD", "Recruit: put the zone ad in chat") -- Controls > key name | ~40 chars | guild recruiting in zone chat
ZO_CreateStringId("SI_BINDING_NAME_FURYGMT_RECRUIT_TOUR", "Recruit: start/stop the zone tour") -- Controls > key name | ~40 chars | guild recruiting zone tour (travel)
ZO_CreateStringId("SI_BINDING_NAME_FURYGMT_RECRUIT_NEXT", "Recruit: travel to the next ready zone") -- Controls > key name | ~40 chars | guild recruiting zone tour (travel)
ZO_CreateStringId("SI_BINDING_NAME_FURYGMT_RECRUIT_NEXTAD", "Recruit: switch to the next saved ad") -- Controls > key name | ~40 chars | guild recruiting zone chat ads
ZO_CreateStringId("SI_BINDING_NAME_FURYGMT_RESTACK", "Guild bank: restack part stacks") -- Controls > key name | ~40 chars | guild bank stacking
ZO_CreateStringId("SI_BINDING_NAME_FURYGMT_TRADER_NEXT", "Trader: travel to the next trader on your list") -- Controls > key name | ~40 chars | guild traders (travel list)

ZO_CreateStringId("FURYSGUILDTOOLSET_TYPE_A_NUMBER", "Type a number") -- default text in a number edit box of a dialog | ~20 chars | input
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T", "Your rank in %s can't %s.") -- chat line | no limit | guild rank permissions (fragment 2 is an action like promote members)
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_NO_LONGER_IN", "%s is no longer in %s.") -- chat line, %s = @name, %s = guild | no limit | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_THEY_HAVE_A_MEMBER_NOTE_READ", "\n\n|cFFC040They have a member note. Read it before you kick:|r\n") -- confirm dialog text, joined before the note | no limit | guild kick, member note
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_TO_IS_READY_REVIEW_IT", "Mail to %s is ready. Review it and press Send.") -- chat line | no limit | mail to a guild member
ZO_CreateStringId("FURYSGUILDTOOLSET_WHISPER_TO_IS_READY_IN_THE", "Whisper to %s is ready in the chat box. Press Enter to send.") -- chat line | no limit | whisper to a guild member
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTE_MEMBERS", "demote members") -- fragment for chat line Your rank in X cannot ... | no limit | guild rank permission
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_ALREADY_AT_OR_BELOW", "%s is already at or below %s.") -- chat line | no limit | guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_ONE_RANK_LOWER", "one rank lower") -- fragment: inserted as <<3>> in the demote question | short | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTE_MEMBER", "Demote member") -- confirm dialog title | ~30 chars | guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTE_IN_TO", "Demote <<1>> in <<2>> to <<3>>?") -- confirm dialog text | no limit | guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTED_IN", "Demoted %s in %s.") -- chat line | no limit | guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_TO_DIDN_T_GO_THROUGH", "Mail to %s didn't go through (%s). Trying again in %d seconds (try %d of %d).") -- chat line | no limit | mail retries
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_NOT_IN", " is not in ") -- fragment: name .. X .. guild name .. Y, disabled menu entry | ~40 chars | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_ANY_MORE", " any more") -- fragment: end of name .. X .. guild name .. Y, disabled menu entry | n/a | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_AT_OR_ABOVE_YOUR_RANK", " is at or above your rank") -- fragment: name .. X, disabled menu entry | ~40 chars | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_CURRENT", " (current)") -- fragment: rank name .. X in rank pick menu | short | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_BANK", " - no bank") -- fragment: rank name .. X in rank pick menu | short | guild bank withdraw permission
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_RANK_MAY_NOT_PROMOTE_OR", "Your rank may not promote or demote here") -- disabled entry in rank pick menu | ~40 chars | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_PROMOTE_MEMBERS", "promote members") -- fragment for chat line Your rank in X cannot ... | no limit | guild rank permission
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_GUILD_RANK", "Set guild rank") -- confirm dialog title | one line, ~30 chars | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_S_RANK_IN_FROM_TO", "Set <<1>>'s rank in <<2>> from <<3>> to <<4>>?") -- confirm dialog text | no limit | guild rank change
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_TO_IN", "Set %s to %s in %s.") -- chat line | no limit | guild rank change
ZO_CreateStringId("FURYSGUILDTOOLSET_MANAGE_THE_BLACKLIST", "manage the blacklist") -- fragment for chat line Your rank in X cannot ... | no limit | guild blacklist permission
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLISTED_IN", "Blacklisted %s in %s.") -- chat line | no limit | guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_ALREADY_ON_THE_BLACKLIST", "%s is already on the %s blacklist.") -- chat line | no limit | guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_COULDN_T_BLACKLIST_IN", "Couldn't blacklist %s in %s: %s") -- chat line | no limit | guild blacklist (last %s is the game error text)
ZO_CreateStringId("FURYSGUILDTOOLSET_EDIT_MEMBER_NOTES", "edit member notes") -- fragment for chat line Your rank in X cannot ... | no limit | guild member notes permission
ZO_CreateStringId("FURYSGUILDTOOLSET_S_NOTE_IN_ALREADY_HAS_THIS", "%s's note in %s already has this line.") -- chat line | no limit | guild member notes
ZO_CreateStringId("FURYSGUILDTOOLSET_S_NOTE_IN_HAS_CHARACTERS_AND", "%s's note in %s has %d characters and this line needs %d more; the game allows %d. Shorten their note first.") -- chat line | no limit | guild member notes (game note limit)
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_TO_GUILD_NOTE", "Add to guild note") -- right-click menu entry and confirm dialog title | ~30 chars | guild member note
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_THIS_LINE_TO_S_NOTE", "Add this line to <<1>>'s note in <<2>>?") -- confirm dialog text | no limit | guild member notes
ZO_CreateStringId("FURYSGUILDTOOLSET_THEIR_CURRENT_NOTE_IS_KEPT", "\n\nTheir current note is kept.") -- confirm dialog text, after the note line | no limit | guild member notes
ZO_CreateStringId("FURYSGUILDTOOLSET_S_NOTE_CHANGED_AND_THE_LINE", "%s's note changed and the line no longer fits. Nothing was written.") -- chat line | no limit | guild member notes
ZO_CreateStringId("FURYSGUILDTOOLSET_ADDED_TO_S_NOTE_IN", "Added to %s's note in %s: %s") -- chat line | no limit | guild member notes
ZO_CreateStringId("FURYSGUILDTOOLSET_THIS_MAIL_IS_SENT_AFTER_YOU", "This mail is sent after you click Confirm. Click to skip it for this one.") -- tooltip on the Send mail button in the remove dialog | long, wraps | guild kick mail
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_MAIL_WILL_BE_SENT_CLICK", "No mail will be sent. Click to send this mail after you click Confirm.") -- tooltip on the Send mail button in the remove dialog | long, wraps | guild kick mail
ZO_CreateStringId("FURYSGUILDTOOLSET_CHANGE_THE_TEXT_IN_SETTINGS_RULES", "Change the text in settings: Rules for (guild), Mail when you kick or blacklist.") -- tooltip line on the Send mail button | long, wraps | guild kick mail settings
ZO_CreateStringId("FURYSGUILDTOOLSET_TO", "To: ") -- tooltip label before a @name | short | mail preview
ZO_CreateStringId("FURYSGUILDTOOLSET_SUBJECT", "Subject: ") -- tooltip label before the mail subject | short | mail preview
ZO_CreateStringId("FURYSGUILDTOOLSET_SEND_MAIL_YES", "Send mail: Yes") -- toggle button text in the remove dialog | ~20 chars (guess) | guild kick mail
ZO_CreateStringId("FURYSGUILDTOOLSET_SEND_MAIL_NO", "Send mail: No") -- toggle button text in the remove dialog | ~20 chars (guess) | guild kick mail
ZO_CreateStringId("FURYSGUILDTOOLSET_CANCEL_ESC_NOTHING_IS_CHANGED", "Cancel (Esc). Nothing is changed.") -- tooltip on the X close button of the remove dialog | long, wraps | guild kick
ZO_CreateStringId("FURYSGUILDTOOLSET_CLOSES_THIS_WINDOW_NOTHING_IS_CHANGED", "Closes this window. Nothing is changed and no mail is sent.") -- tooltip on the Cancel button of the remove dialog | long, wraps | guild kick
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVES_THEM_FROM_THE_GUILD", "removes them from the guild") -- fragment: list item after Does it now, joined with , then | tooltip, wraps | guild kick
ZO_CreateStringId("FURYSGUILDTOOLSET_ADDS_THEM_TO_THE_GUILD_BLACKLIST", "adds them to the guild blacklist with the reason above") -- fragment: list item after Does it now, joined with , then | tooltip, wraps | guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_SENDS_THEM_THE_MAIL_HOVER_SEND", "sends them the mail (hover Send mail to read it)") -- fragment: list item after Does it now, joined with , then | tooltip, wraps | guild kick mail
ZO_CreateStringId("FURYSGUILDTOOLSET_DOES_IT_NOW", "Does it now: ") -- fragment: tooltip on Confirm, start, followed by items joined with , then | tooltip | guild kick
ZO_CreateStringId("FURYSGUILDTOOLSET_THEN", ", then ") -- fragment: joiner between items of the Confirm tooltip | n/a | guild kick
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_THEY_DID_IT_BECOMES_THEIR", "What they did. It becomes their blacklist note (up to 150 characters) and the reason in the mail.") -- tooltip on the reason edit box | long, wraps | guild blacklist reason and kick mail
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVE_MEMBERS", "remove members") -- fragment for chat line Your rank in X cannot ... | no limit | guild kick permission
ZO_CreateStringId("FURYSGUILDTOOLSET_KICK_AND_BLACKLIST", "Kick and blacklist") -- right-click menu item, joined as X .. from guild .. (asks first); also dialog title | ~35 chars | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVE_FROM_AND_ADD_THEM_TO", "Remove <<1>> from <<2>> and add them to the guild blacklist?") -- remove dialog text | no limit | guild kick and blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_KICK_FOR_INACTIVITY", "Kick for inactivity") -- remove dialog title | ~30 chars | guild kick for inactivity
ZO_CreateStringId("FURYSGUILDTOOLSET_KICK_MEMBER", "Kick member") -- remove dialog title | ~30 chars | guild kick
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVE_FROM", "Remove <<1>> from <<2>>?") -- remove dialog text | no limit | guild kick
ZO_CreateStringId("FURYSGUILDTOOLSET_THEY_HAVE_BEEN_OFFLINE_DAYS_AND", " They have been offline <<1>> days and the limit for their rank is <<2>> days.") -- remove dialog text, appended after Remove X from Y? | no limit | guild inactivity limits per rank
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLIST", "Blacklist") -- Type drop-down choice (History tab) and dialog title | ~20 chars | guild roster blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_TO_THE_BLACKLIST", "Add <<1>> to the <<2>> blacklist?") -- remove dialog text | no limit | guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_MAIL_TELLS_THEM_THE_REASON", "The mail tells them the reason. Hover Send mail to read it.") -- remove dialog text | no limit | guild blacklist mail
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_MAIL_TELLS_THEM_WHY_AND", "The mail tells them why and that they're welcome back. Hover Send mail to read it.") -- remove dialog text | no limit | guild kick mail
ZO_CreateStringId("FURYSGUILDTOOLSET_MAILING", "Mailing %s: %s") -- chat line | no limit | guild kick mail (name, subject)
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_SENT_TO", "Mail sent to %s.") -- chat line | no limit | guild kick mail
ZO_CreateStringId("FURYSGUILDTOOLSET_COULDN_T_MAIL_MAIL_THEM_YOURSELF", "Couldn't mail %s (%s). Mail them yourself if you still want to.") -- chat line | no limit | guild kick mail failure
ZO_CreateStringId("FURYSGUILDTOOLSET_TYPE_THE_REASON_FIRST_IT_GOES", "Type the reason first. It goes in the blacklist note and the mail.") -- chat line | no limit | guild blacklist reason
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVED_FROM", "Removed %s from %s.") -- chat line | no limit | guild kick
ZO_CreateStringId("FURYSGUILDTOOLSET_JANUARY", "January") -- date picker month name, header and tooltips | ~12 chars | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_FEBRUARY", "February") -- date picker month name, header and tooltips | ~12 chars | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_MARCH", "March") -- date picker month name, header and tooltips | ~12 chars | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_APRIL", "April") -- date picker month name, header and tooltips | ~12 chars | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_MAY", "May") -- month name, used as full and short form (mail dates, date picker) | short | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_JUNE", "June") -- date picker month name, header and tooltips | ~12 chars | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_JULY", "July") -- date picker month name, header and tooltips | ~12 chars | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_AUGUST", "August") -- date picker month name, header and tooltips | ~12 chars | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_SEPTEMBER", "September") -- date picker month name, header and tooltips | ~12 chars | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_OCTOBER", "October") -- date picker month name, header and tooltips | ~12 chars | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_NOVEMBER", "November") -- date picker month name, header and tooltips | ~12 chars | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_DECEMBER", "December") -- date picker month name, header and tooltips | ~12 chars | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_SU", "Su") -- date picker weekday column header | very tight, 2 chars | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_MO", "Mo") -- date picker weekday column header | very tight, 2 chars | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_TU", "Tu") -- date picker weekday column header | very tight, 2 chars | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_WE", "We") -- date picker weekday column header | very tight, 2 chars | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_TH", "Th") -- date picker weekday column header | very tight, 2 chars | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_FR", "Fr") -- date picker weekday column header | very tight, 2 chars | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_SA", "Sa") -- date picker weekday column header | very tight, 2 chars | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_SUNDAY", "Sunday") -- weekday name in guild mail day headers and date picker | short, ~10 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_MONDAY", "Monday") -- weekday name in guild mail day headers and date picker | short, ~10 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_TUESDAY", "Tuesday") -- weekday name in guild mail day headers and date picker | short, ~10 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_WEDNESDAY", "Wednesday") -- weekday name in guild mail day headers and date picker | short, ~10 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_THURSDAY", "Thursday") -- weekday name in guild mail day headers and date picker | short, ~10 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_FRIDAY", "Friday") -- weekday name in guild mail day headers and date picker | short, ~10 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_SATURDAY", "Saturday") -- weekday name in guild mail day headers and date picker | short, ~10 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_DAY", "day") -- unit word for 1, joined as 1 .. word (date picker; plural is SPAN_DAYS) | short | time spans
ZO_CreateStringId("FURYSGUILDTOOLSET_HOUR", "hour") -- unit word for 1, joined as 1 .. word (date picker; plural is SPAN_HOURS) | short | time spans
ZO_CreateStringId("FURYSGUILDTOOLSET_MINUTE", "minute") -- unit word for 1, joined as 1 .. word (date picker; plural is SPAN_MINUTES); also raffle wait dialog | short | time spans
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_MONTH_BEFORE", "The month before.") -- date picker tooltip on the < button | wraps | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_MONTH_AFTER", "The month after.") -- date picker tooltip on the > button | wraps | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK", "Pick ") -- fragment: X .. weekday, month day .. dot, day cell tooltip | wraps | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_CAN_T_BE_PICKED_IT_S", " can't be picked: it's too early.") -- fragment: weekday, month day .. X, day cell tooltip | wraps | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_TIME", "Time") -- column header in a list (width 190 px), also a date picker label | ~20 chars | guild bank report, event times
ZO_CreateStringId("FURYSGUILDTOOLSET_ONE_HOUR_EARLIER", "One hour earlier.") -- date picker tooltip on the - hour button | wraps | time
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_HOUR_SCROLL_THE_MOUSE_WHEEL", "The hour. Scroll the mouse wheel over it, or use - and +.") -- date picker tooltip on the hour value | wraps | time
ZO_CreateStringId("FURYSGUILDTOOLSET_ONE_HOUR_LATER", "One hour later.") -- date picker tooltip on the + hour button | wraps | time
ZO_CreateStringId("FURYSGUILDTOOLSET_MINUTES_EARLIER", "%d minutes earlier.") -- date picker tooltip on the - minute button | wraps | time
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_MINUTES_IN_STEPS_OF_SCROLL", "The minutes, in steps of %d. Scroll the mouse wheel over it, or use - and +.") -- date picker tooltip on the minute value | wraps | time
ZO_CreateStringId("FURYSGUILDTOOLSET_MINUTES_LATER", "%d minutes later.") -- date picker tooltip on the + minute button | wraps | time
ZO_CreateStringId("FURYSGUILDTOOLSET_SWITCHES_BETWEEN_AM_AND_PM", "Switches between AM and PM.") -- date picker tooltip on the AM/PM button | wraps | time
ZO_CreateStringId("FURYSGUILDTOOLSET_SET", "Set") -- date picker OK button, width 170 px | ~20 chars | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_USES_THE_DATE_AND_TIME_YOU", "Uses the date and time you picked.") -- date picker tooltip on the OK button | wraps | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_CANCEL", "Cancel") -- button in the event mail template window and input window | tight, 120-140 px | generic cancel
ZO_CreateStringId("FURYSGUILDTOOLSET_CLOSES_THE_CALENDAR_NOTHING_CHANGES", "Closes the calendar. Nothing changes.") -- date picker tooltip on the Cancel button | wraps | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_PICKED", "Picked") -- date picker summary line, as Picked: date | short | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_IN", "in ") -- fragment: X .. time span (in 3 hours) in the picker summary | short | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_AGO", " ago") -- fragment suffix after a duration (2h 5m .. this) | short | event start time, date picker
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_LOCAL_TIME", "%s\n|c8A86B0%s, your local time|r") -- date picker summary, 2 lines: date then relative time | wraps | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_A_DATE_AND_TIME", "Pick a date and time") -- date picker window title | ~35 chars | calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_HISTORY_CHECK_DONE_THE_ADDON_HAD", "History check done: %d %s the addon had missed %s now in the History log.") -- chat line | no limit | guild history import (%s pieces: event(s), is/are)
ZO_CreateStringId("FURYSGUILDTOOLSET_EVENT", "event") -- word joined in a chat line and a count (%d %s), singular | short | History log events
ZO_CreateStringId("FURYSGUILDTOOLSET_EVENTS", "events") -- word joined in a chat line and a count (%d %s), plural | short | History log events
ZO_CreateStringId("FURYSGUILDTOOLSET_IS", "is") -- fragment: verb for 1 event in the history check chat line | n/a | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_ARE", "are") -- fragment: verb for several events in the history check chat line | n/a | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_HISTORY_IS_DISABLED_BY_THE", "Guild history is disabled by the game right now, so history checks are paused.") -- chat line | no limit | guild history (game side)
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_ITEMS", "bank items") -- history category name inside chat lines | short | guild bank history
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_GOLD", "bank gold") -- history category name inside chat lines | short | guild bank history
ZO_CreateStringId("FURYSGUILDTOOLSET_ROSTER", "roster") -- history category name inside chat lines | short | guild roster history
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_SALES", "trader sales") -- history category name inside chat lines | short | guild trader history
ZO_CreateStringId("FURYSGUILDTOOLSET_LIBHISTOIRE_RESET_ITS_SAVED_HISTORY_FOR", "LibHistoire reset its saved %s history for %s. The Toolset restarted its reader and picks up where it stopped (/fgt status).") -- chat line | no limit | guild history via LibHistoire
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_HISTORY_READERS_ARE_RUNNING_YET", "No history readers are running yet. LibHistoire may still be starting; try again in a minute.") -- chat line | no limit | guild history status (/fgt status)
ZO_CreateStringId("FURYSGUILDTOOLSET_HISTORY_THIS_SESSION_SERVER_REQUESTS_ARE", "History this session (server requests are handled by LibHistoire; see its status window for download progress):") -- chat line | no limit | guild history status (/fgt status)
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_2", " (%s to %s)") -- fragment: date range in the status line | short | guild history status
ZO_CreateStringId("FURYSGUILDTOOLSET_STILL_LOADING", " |cFFC857still loading|r") -- fragment: status line suffix | short | guild history status
ZO_CreateStringId("FURYSGUILDTOOLSET_RESTARTED_TIMES_AFTER_A_LIBHISTOIRE_RESET", " |cFFC857(restarted %d times after a LibHistoire reset)|r") -- fragment: status line suffix | short | guild history status
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_TICKED", " |cFF6B86(not ticked)|r") -- fragment: after guild name in status line | short | guild alert settings
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_READER_LIBHISTOIRE_HAS_NO_CACHE", "|cFF6B86no reader (LibHistoire has no cache for this guild)|r") -- status line text | no limit | guild history status
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_HISTORY_READ_TICK_IT_IN", "|cB4B0D8no history read. Tick it in Guild Toolset settings > 1. Guilds to get alerts from.|r") -- status line text | no limit | guild alert settings
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_NEW_MEMBER_HAS_JOINED_THIS", "No new member has joined this guild since you logged in. Fill in {new} by hand.") -- chat line | no limit | guild crier placeholder {new} (newest member)
ZO_CreateStringId("FURYSGUILDTOOLSET_TYPE_THE_PLAYER_S_NAME_IN", "Type the player's @name in the \"Whisper to\" box first.") -- chat line | no limit | guild crier whisper messages
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_RE_NOT_IN_GUILD", "You're not in guild #") -- fragment: X .. number .. Y in a chat line | n/a | guild crier guild slot
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_ANOTHER_GUILD_IN_THE_MENU", ". Pick another guild in the menu or use /fcrier guild <1-5>.") -- fragment: end of chat line after the guild number | n/a | guild crier guild slot
ZO_CreateStringId("FURYSGUILDTOOLSET_WARNING_THIS_MESSAGE_IS", "Warning: this message is ") -- fragment: X .. length .. Y .. max .. dot in a chat line | n/a | chat message length
ZO_CreateStringId("FURYSGUILDTOOLSET_CHARACTERS_ESO_WILL_CUT_IT_AT", " characters; ESO will cut it at ") -- fragment: middle of X .. length .. Y .. max | n/a | chat message length
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_MESSAGES_HAVE_A_WEIGHT_SO", "No messages have a weight, so the rotation key has nothing to post. Use the menu instead.") -- chat line | no limit | guild crier rotation weights
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_A_GUILD", "Pick a guild") -- drop-down default text in crier window | ~25 chars | guild picker
ZO_CreateStringId("FURYSGUILDTOOLSET_CLOSE_ESC", "Close (Esc)") -- tooltip on the X close button | wraps | crier window
ZO_CreateStringId("FURYSGUILDTOOLSET_POST_GUILD_MESSAGES_TO", "Post guild messages to:") -- label above guild drop-down in crier window | ~30 chars | guild chat
ZO_CreateStringId("FURYSGUILDTOOLSET_CLICK_A_SECTION_TO_OPEN_OR", "Click a section to open or close it. Click a message to load it into chat, then press Enter.") -- hint text in crier window | wraps | crier menu
ZO_CreateStringId("FURYSGUILDTOOLSET_WHISPER_TO", "Whisper to:") -- label left of an edit box in crier window | ~12 chars | whisper
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEARS_THE_WHISPER_NAME", "Clears the whisper name.") -- tooltip on the clear link | wraps | whisper
ZO_CreateStringId("FURYSGUILDTOOLSET_CLICK_TO_OPEN_OR_CLOSE_THIS", "Click to open or close this section.") -- tooltip on a section header row | wraps | crier menu
ZO_CreateStringId("FURYSGUILDTOOLSET_LOADS_THIS_MESSAGE_INTO_CHAT_PRESS", "Loads this message into chat. Press Enter to send it.") -- tooltip on a message row | wraps | crier menu
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE", "|c5CC2FF[Zone]|r ") -- tag before a message row text | short | zone chat
ZO_CreateStringId("FURYSGUILDTOOLSET_MESSAGES_POSTING_TO", " messages. Posting to ") -- fragment: count .. X .. guild name in /fcrier list chat line | n/a | guild crier
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD", "guild #") -- fragment: X .. number, guild slot fallback | short | guild crier
ZO_CreateStringId("FURYSGUILDTOOLSET_ROTATION", "rotation %d%%") -- fragment in /fcrier list chat line | short | guild crier rotation share
ZO_CreateStringId("FURYSGUILDTOOLSET_MENU_ONLY", "menu only") -- fragment in /fcrier list chat line | short | guild crier
ZO_CreateStringId("FURYSGUILDTOOLSET_CHARS_TOO_LONG", " chars - TOO LONG]|r") -- fragment: [ .. length .. X, red flag in chat line | short | chat message length
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_CRIER_COMMANDS_PART_OF_FURY", "Guild Crier commands (part of Fury's Guild Toolset v") -- fragment: X .. version .. ): help header in chat | n/a | guild crier commands
ZO_CreateStringId("FURYSGUILDTOOLSET_FCRIER_OPEN_OR_CLOSE_THE_MESSAGE", "/fcrier  open or close the message menu") -- chat help line, slash command stays | no limit | guild crier commands
ZO_CreateStringId("FURYSGUILDTOOLSET_FCRIER_NEXT_LOAD_THE_NEXT_ROTATION", "/fcrier next  load the next rotation message") -- chat help line, slash command stays | no limit | guild crier commands
ZO_CreateStringId("FURYSGUILDTOOLSET_FCRIER_GUILD_1_5_WHICH_GUILD", "/fcrier guild 1-5  which guild to post to") -- chat help line, slash command stays | no limit | guild crier commands
ZO_CreateStringId("FURYSGUILDTOOLSET_FCRIER_LIST_SHOW_ALL_MESSAGES_CATEGORIES", "/fcrier list  show all messages, categories and rotation share") -- chat help line, slash command stays | no limit | guild crier commands
ZO_CreateStringId("FURYSGUILDTOOLSET_FCRIER_RESET_RESTART_THE_ROTATION", "/fcrier reset  restart the rotation") -- chat help line, slash command stays | no limit | guild crier commands
ZO_CreateStringId("FURYSGUILDTOOLSET_FCRIER_SETTINGS_OPEN_THE_SETTINGS", "/fcrier settings  open the settings") -- chat help line, slash command stays | no limit | guild crier commands
ZO_CreateStringId("FURYSGUILDTOOLSET_KEYS_CONTROLS_FURY_S_ADDONS_FURY", "Keys: Controls > Fury's Addons > Fury's Guild Toolset") -- chat line | no limit | keybind location
ZO_CreateStringId("FURYSGUILDTOOLSET_NOW_POSTING_TO", "Now posting to ") -- fragment: X .. guild name or Guild # .. n | n/a | guild crier guild slot
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_RE_NOT_IN_ONE_THERE", " (you're not in one there)") -- fragment: after Guild # n when no guild sits in that slot | n/a | guild crier guild slot
ZO_CreateStringId("FURYSGUILDTOOLSET_CURRENTLY_GUILD", "Currently guild #") -- fragment: X .. number .. Y in a chat line | n/a | guild crier guild slot
ZO_CreateStringId("FURYSGUILDTOOLSET_USE_FCRIER_GUILD_1_5", ". Use /fcrier guild <1-5>.") -- fragment: end of chat line after the guild number | n/a | guild crier guild slot
ZO_CreateStringId("FURYSGUILDTOOLSET_ROTATION_RESET", "Rotation reset.") -- chat line | no limit | crier rotation
ZO_CreateStringId("FURYSGUILDTOOLSET_PAUSED_THE_OLD_STANDALONE_FURY_S", "Paused: the old standalone \"Fury's Guild Crier\" addon is still turned on. To switch over: Esc > Add-Ons, untick \"Fury's Guild Crier\", then /reloadui. Your messages and settings were already copied here.") -- settings description and Communications tab text | long, wraps | old standalone addon
ZO_CreateStringId("FURYSGUILDTOOLSET_FURY_S_GUILD_CRIER_IS_PART", "Fury's Guild Crier is part of this toolset now, but it's paused (see above).") -- row text in the Communications tab | wraps | old standalone addon
ZO_CreateStringId("FURYSGUILDTOOLSET_ROTATION_X", ", rotation x") -- fragment: [channel .. X .. weight] tag in a row | short | guild crier rotation
ZO_CreateStringId("FURYSGUILDTOOLSET_POST", "Post") -- action button on a message row in the report window | tight, ~10 chars | guild chat
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_MESSAGES_YET_ADD_SOME_IN", "No messages yet. Add some in Crier settings.") -- row text in the Communications tab | wraps | guild crier
ZO_CreateStringId("FURYSGUILDTOOLSET_REMINDER_EVERY", "reminder every ") -- fragment: X .. minutes .. Y in the crier summary | n/a | crier reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_MIN", " min") -- fragment: after minutes number | very short | crier reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_REMINDER_OFF", "reminder off") -- fragment in the crier summary | short | crier reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_SAME_AS_THE_CRIER_MENU", "Same as the Crier menu (") -- fragment: X .. reminder part .. ). summary line | n/a | crier reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVED_MESSAGES", "Saved messages") -- section button under the tabs, width 170 px | tight, ~20 chars | guild crier
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_GUILD_ZONE_AND_WHISPER_MESSAGES", "Your guild, zone and whisper messages. Click one to load it into chat.") -- tooltip on the section button | wraps | guild crier
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_MAIL", "Guild mail") -- section button under the tabs, width 150 px | tight, ~18 chars | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_MAIL_EVERY_MAIL_STILL_OUT", "Guild mail: every mail still out in the guild, a new message of your own, and the week's events from the sesh calendar as one mail.") -- tooltip on the section button | wraps | guild mail and sesh calendar events
ZO_CreateStringId("FURYSGUILDTOOLSET_COMMUNICATIONS", "Communications") -- tab title in the report window | tight, ~14 chars | guild communication
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVED_MESSAGES_YOUR_GUILD_ZONE_AND", "Saved messages: your guild, zone and whisper messages; click one to load it into chat. Guild mail: every guild mail still out, a new message of your own, and the week's events as one guild mail.") -- tooltip on the Communications tab | wraps | guild crier and guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_GUILD_MAIL_OUT_IN_THIS", "No guild mail out in this guild right now.") -- empty list text | wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_POP_OUT_MENU", "Pop out menu") -- toolbar button in the Communications tab | ~20 chars, font shrinks | crier menu
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_CRIER_MENU_IN_ITS", "Opens the Crier menu in its own small window.") -- tooltip on the toolbar button | wraps | crier menu
ZO_CreateStringId("FURYSGUILDTOOLSET_POST_NEXT_ROTATION", "Post next (rotation)") -- toolbar button in the Communications tab | ~25 chars, font shrinks | crier rotation
ZO_CreateStringId("FURYSGUILDTOOLSET_LOADS_THE_NEXT_MESSAGE_IN_THE", "Loads the next message in the rotation into chat.") -- tooltip on the toolbar button | wraps | crier rotation
ZO_CreateStringId("FURYSGUILDTOOLSET_CRIER_SETTINGS", "Crier settings") -- toolbar button in the Communications tab | ~20 chars, font shrinks | crier settings
ZO_CreateStringId("FURYSGUILDTOOLSET_EDIT_THE_MESSAGES_ROTATION_AND_REMINDER", "Edit the messages, rotation and reminder.") -- tooltip on the toolbar button | wraps | crier settings
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_CRIER_S_MESSAGES_ROTATION_AND", "The crier's messages, rotation and reminder have their own settings page: \"Fury's Guild Toolset - Crier\" in the Add-Ons list. Open the message menu with /fcrier, /fgt crier, the Communications tab in /fgt, or a keybind (Controls > Fury's Addons > Fury's Guild Toolset).") -- settings description | long, wraps | crier settings page
ZO_CreateStringId("FURYSGUILDTOOLSET_OPEN_CRIER_SETTINGS", "Open Crier settings") -- settings button, half width | ~14 chars, gets cut off | crier settings
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_CRIER_S_OWN_SETTINGS", "Opens the Crier's own settings page for messages, rotation and reminder.") -- settings tooltip | long, wraps | crier settings
ZO_CreateStringId("FURYSGUILDTOOLSET_COPIED_YOUR_MESSAGES_AND_SETTINGS_FROM", "Copied your messages and settings from the standalone Fury's Guild Crier.") -- chat line | no limit | old standalone addon import
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_STANDALONE_FURY_S_GUILD_CRIER", "The standalone Fury's Guild Crier is still enabled, so the toolset's crier is paused. Disable \"Fury's Guild Crier\" in the Add-Ons menu and /reloadui to switch over.") -- chat line | no limit | old standalone addon
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_2", "Guild") -- settings dropdown label and list column header (130 px) | tight, ~15 chars | guild picker
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_2", "Zone") -- first cell (Kind/Type column) of a list row | tight, ~130 px column | guild recruiting zones
ZO_CreateStringId("FURYSGUILDTOOLSET_WHISPER", "Whisper") -- dropdown choice (Crier chat channel) and settings label | short, ~14 chars | whisper chat channel
ZO_CreateStringId("FURYSGUILDTOOLSET_CHARACTERS_TOO_LONG", "|cFF6B86%d/%d characters, too long!|r") -- settings label suffix, red | ~25 chars | chat message length
ZO_CreateStringId("FURYSGUILDTOOLSET_CHARACTERS", "%d/%d characters") -- settings label suffix | ~20 chars | chat message length
ZO_CreateStringId("FURYSGUILDTOOLSET_REMINDER_NEXT_ROTATION_MESSAGE_LOADED_INTO", "Reminder: next rotation message loaded into chat. Press Enter to send.") -- chat line | no limit | crier reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_CRIER_TIME_FOR_A_GUILD", "Guild Crier: time for a guild message!") -- center screen alert | one line, ~60 chars | crier reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_TIME_FOR_A_GUILD_MESSAGE_USE", "Time for a guild message! Use your rotation key or /fcrier next.") -- chat line | no limit | crier reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_DOES_NOT_RELOAD_THE_UI_THE", "Does not reload the UI. The new message goes into the /fcrier menu and the rotation right away, but this settings page only lists it after you type /reloadui. Add as many as you like first.") -- settings warning | long, wraps | crier settings add message
ZO_CreateStringId("FURYSGUILDTOOLSET_ADDED_TO_IT_S_IN_THE", "Added to %s. It's in the /fcrier menu and the rotation now. Type /reloadui to see it on this settings page (%d added since your last reload).") -- chat line | no limit | crier settings add message
ZO_CreateStringId("FURYSGUILDTOOLSET_CHARACTERS_2", "%s (%d/%d characters)") -- settings label for a message edit box (prefix is its name) | ~45 chars | chat message length
ZO_CreateStringId("FURYSGUILDTOOLSET_TOO_LONG", " |cFF6B86too long!|r") -- fragment: after the counter label, red | short | chat message length
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_MESSAGES_ARE_IN_THE_FCRIER", "|cFFC857New messages are in the /fcrier menu and the rotation as soon as you click Add, but they only show on this settings page after you type /reloadui. Pick the channel and weight here first, because they can only be changed on this page after the reload.|r") -- settings description | long, wraps | crier settings add message
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_1", "Guild 1") -- settings drop-down entry when no guilds | short | guild picker
ZO_CreateStringId("FURYSGUILDTOOLSET_EDIT_THE_MESSAGE_THEN_CLICK_OUTSIDE", "Edit the message, then click outside the box to save. Placeholders: {new} = newest member's @name, {guild} = guild name.") -- settings tooltip | long, wraps | Guild Crier chat ads, message editor ({new} {guild} placeholders)
ZO_CreateStringId("FURYSGUILDTOOLSET_CHANNEL", "Channel") -- settings dropdown label (half width) | ~20 chars | Guild Crier chat ads, chat channel
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_POSTS_TO_THE_GUILD_PICKED", "Guild posts to the guild picked in the menu. Zone posts to zone chat. Whisper goes to the name in the menu's \"Whisper to\" box.") -- settings tooltip | long, wraps | Guild Crier chat ads, chat channel choice
ZO_CreateStringId("FURYSGUILDTOOLSET_ROTATION_WEIGHT", "Rotation weight") -- settings slider label (half width) | ~20 chars, wraps | Guild Crier chat ads, how often a message comes up
ZO_CreateStringId("FURYSGUILDTOOLSET_N0_MENU_ONLY_HIGHER_NUMBERS_COME", "0 = menu only. Higher numbers come up more often in the rotation (3 comes up 3x as often as 1), spread evenly, never in a row.") -- settings tooltip | long, wraps | Guild Crier chat ads, rotation weight
ZO_CreateStringId("FURYSGUILDTOOLSET_DELETE_MESSAGE", "Delete message") -- settings button (half width) and confirm title | ~14 chars, cut off | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_DELETE", "Delete: ") -- fragment: tooltip prefix joined as X .. message preview | short | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_ASKS_FIRST_THEN_DELETES_THIS_MESSAGE", "Asks first, then deletes this message for good and reloads the UI.") -- settings button warning | long, wraps | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_DELETE_THIS_MESSAGE_FOR_GOOD", "Delete this message for good?\n\n\"") -- fragment: confirm text, joined as X .. message .. Y (quote opens here) | no limit | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_THIS_RELOADS_THE_UI_A_FEW", "\"\n\nThis reloads the UI (a few seconds) so the settings page no longer shows it.") -- fragment: confirm text, joined as X .. message .. Y (quote closes here) | no limit | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_RENAME_THIS_SECTION", "Rename this section") -- settings editbox label (half width) | ~20 chars, wraps | Guild Crier chat ads, message sections
ZO_CreateStringId("FURYSGUILDTOOLSET_APPLY_RENAME", "Apply rename") -- settings button (half width) | ~14 chars, cut off | Guild Crier chat ads, message sections
ZO_CreateStringId("FURYSGUILDTOOLSET_RENAMES_THIS_SECTION_TO_THE_NAME", "Renames this section to the name typed above.") -- settings tooltip | long, wraps | Guild Crier chat ads, message sections
ZO_CreateStringId("FURYSGUILDTOOLSET_ASKS_FIRST_THEN_RELOADS_THE_UI", "Asks first, then reloads the UI.") -- settings button warning | long, wraps | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_RENAME_SECTION", "Rename section") -- confirm dialog title | ~30 chars | Guild Crier chat ads, message sections
ZO_CreateStringId("FURYSGUILDTOOLSET_RENAME_THE_SECTION_TO_THIS_RELOADS", "Rename the section \"%s\" to \"%s\"?\n\nThis reloads the UI (a few seconds) so the settings page shows the new name.") -- confirm dialog text | no limit | Guild Crier chat ads, message sections
ZO_CreateStringId("FURYSGUILDTOOLSET_PREFIX_FOR_EVERY_MESSAGE", "Prefix for every message") -- settings editbox label (half width) | ~20 chars, wraps | Guild Crier chat ads, text put before each message
ZO_CreateStringId("FURYSGUILDTOOLSET_TEXT_TO_PUT_IN_FRONT_OF", "Text to put in front of every message in this section, for example \"PSA -\". A space is added after it. Messages that already start with it are left as they are.") -- settings tooltip | long, wraps | Guild Crier chat ads, message prefix
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_PREFIX", "Add prefix") -- settings button (half width) and confirm title | ~14 chars, cut off | Guild Crier chat ads, message prefix
ZO_CreateStringId("FURYSGUILDTOOLSET_PUTS_THE_TEXT_TYPED_ON_THE", "Puts the text typed on the left in front of every message in this section. Asks first. No reload.") -- settings tooltip | long, wraps | Guild Crier chat ads, message prefix
ZO_CreateStringId("FURYSGUILDTOOLSET_TYPE_THE_PREFIX_FIRST_THEN_CLICK", "Type the prefix first, then click out of the box.") -- chat line | no limit | Guild Crier chat ads, message prefix
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERY_MESSAGE_IN_ALREADY_STARTS_WITH", "Every message in %s already starts with \"%s\".") -- chat line (%s section, %s prefix) | no limit | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_PUT_IN_FRONT_OF_MESSAGE_S", "Put \"%s\" in front of %d message(s) in the section \"%s\"?") -- confirm dialog text (%s prefix, %d count, %s section) | no limit | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_OF_THEM_WILL_BE_LONGER_THAN", "\n\n%d of them will be longer than the %d characters chat takes. They are marked \"too long\" on this page so you can shorten them.") -- fragment: appended to the confirm text above | no limit | Guild Crier chat ads, chat length limit
ZO_CreateStringId("FURYSGUILDTOOLSET_ADDED_TO_MESSAGE_S_IN", "Added \"%s\" to %d message(s) in %s.") -- chat line (%s prefix, %d count, %s section) | no limit | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_A_MESSAGE_TO", "|cA08CFF+ Add a message to %s|r") -- settings editbox label, char count added after (%s = section) | ~40 chars, wraps | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_TYPE_THE_NEW_MESSAGE_PICK_ITS", "Type the new message, pick its channel and rotation weight below, then click Add. Placeholders: {new} = newest member's @name, {guild} = guild name.") -- settings tooltip | long, wraps | Guild Crier chat ads, new message
ZO_CreateStringId("FURYSGUILDTOOLSET_CHANNEL_FOR_THE_NEW_MESSAGE", "Channel for the new message") -- settings dropdown label (half width) | ~20 chars, wraps | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_POSTS_TO_THE_GUILD_PICKED_2", "Guild posts to the guild picked in the menu. Zone posts to zone chat. Whisper goes to the name in the menu's \"Whisper to\" box. Starts as this section's first message's channel.") -- settings tooltip | long, wraps | Guild Crier chat ads, chat channel choice
ZO_CreateStringId("FURYSGUILDTOOLSET_ROTATION_WEIGHT_FOR_THE_NEW_MESSAGE", "Rotation weight for the new message") -- settings slider label (half width) | ~20 chars, wraps | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_N0_MENU_ONLY_HIGHER_NUMBERS_COME_2", "0 = menu only. Higher numbers come up more often in the rotation (3 comes up 3x as often as 1), spread evenly, never in a row. Starts as this section's first message's weight.") -- settings tooltip | long, wraps | Guild Crier chat ads, rotation weight
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD", "Add") -- confirm dialog button (add a rank; also watchlist add) | ~14 chars | guild ranks (guess)
ZO_CreateStringId("FURYSGUILDTOOLSET_ADDS_THE_MESSAGE_TYPED_ABOVE_TO", "Adds the message typed above to this section, with the channel and weight picked above, and empties the box for the next one. No reload: it is in the /fcrier menu and rotation right away and shows on this page after /reloadui.") -- settings tooltip | long, wraps | Guild Crier chat ads, Add button
ZO_CreateStringId("FURYSGUILDTOOLSET_TYPE_THE_MESSAGE_FIRST_THEN_CLICK", "Type the message first, then click out of the box.") -- chat line | no limit | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_THAT_MESSAGE_IS_CHARACTERS_CHAT_TAKES", "That message is %d characters; chat takes %d. Make it shorter first.") -- chat line (%d length, %d chat limit) | no limit | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_A_NEW_SECTION", "|cA08CFF+ Add a new section|r") -- settings submenu name | one line, ~40 chars | Guild Crier chat ads, message sections
ZO_CreateStringId("FURYSGUILDTOOLSET_SECTION_NAME", "Section name") -- settings editbox label | ~40 chars | Guild Crier chat ads, message sections
ZO_CreateStringId("FURYSGUILDTOOLSET_N0_MENU_ONLY", "0 = menu only.") -- settings tooltip | long, wraps | Guild Crier chat ads, rotation weight
ZO_CreateStringId("FURYSGUILDTOOLSET_FIRST_MESSAGE", "First message") -- settings editbox label, char count added after | ~40 chars | Guild Crier chat ads, new section
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_SECTION", "Add section") -- settings button (full width) | ~30 chars, cut off | Guild Crier chat ads, message sections
ZO_CreateStringId("FURYSGUILDTOOLSET_CREATES_A_NEW_SECTION_WITH_THE", "Creates a new section with the name and first message typed above, and empties the boxes. No reload: the section shows on this page after /reloadui.") -- settings tooltip | long, wraps | Guild Crier chat ads, message sections
ZO_CreateStringId("FURYSGUILDTOOLSET_GIVE_THE_NEW_SECTION_A_NAME", "Give the new section a name first.") -- chat line | no limit | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_A_SECTION_NEEDS_AT_LEAST_ONE", "A section needs at least one message. Type it first, then click out of the box.") -- chat line | no limit | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_NEW_SECTION", "the new section ") -- fragment: X .. section name, fills %s in Zu %s hinzugefügt (dative) | no limit | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_OPEN_THE_MENU_WITH_CRIER_OR", "Open the menu with |cA08CFF/crier|r or your keybind, click a message, then press Enter to send. Edits to a message save when you click out of the box and show in the menu right away. New messages go into the menu right away too, and show on this page after you type /reloadui. Deleting, renaming and importing ask first, then reload the UI.") -- settings description text | long, wraps | Guild Crier chat ads, how to use
ZO_CreateStringId("FURYSGUILDTOOLSET_GENERAL", "General") -- settings header | one line, ~40 chars | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_WHICH_GUILD_THE_MESSAGES_GO_TO", "Which guild the messages go to, and the menu window.") -- settings header tooltip | long, wraps | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_POST_GUILD_MESSAGES_TO_2", "Post guild messages to") -- settings dropdown label | ~40 chars | Guild Crier chat ads, target guild
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_WHOSE_CHAT_GETS_THE", "The guild whose chat gets the guild messages when you click one in the menu.") -- settings tooltip | long, wraps | Guild Crier chat ads, target guild
ZO_CreateStringId("FURYSGUILDTOOLSET_CLOSE_THE_MENU_AFTER_CLICKING_A", "Close the menu after clicking a message") -- settings checkbox label | ~45 chars, wraps | Guild Crier chat ads, message menu
ZO_CreateStringId("FURYSGUILDTOOLSET_ON_THE_MENU_CLOSES_WHEN_YOU", "On: the menu closes when you click a message. Off: it stays open, so you can pick another.") -- settings tooltip | long, wraps | Guild Crier chat ads, message menu
ZO_CreateStringId("FURYSGUILDTOOLSET_RESET_MENU_POSITION", "Reset menu position") -- settings button (half width) | ~14 chars, cut off | Guild Crier chat ads, menu window position
ZO_CreateStringId("FURYSGUILDTOOLSET_MOVES_THE_CRIER_POP_OUT_WINDOW", "Moves the Crier pop-out window back to the middle of the screen.") -- settings tooltip | long, wraps | Guild Crier chat ads, menu window position
ZO_CreateStringId("FURYSGUILDTOOLSET_ROTATION_REMINDER", "Rotation reminder") -- settings header | one line, ~40 chars | Guild Crier chat ads, timed reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_A_REMINDER_NOW_AND_THEN_TO", "A reminder now and then to post the next message of your rotation.") -- settings header tooltip | long, wraps | Guild Crier chat ads, timed reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_REMIND_ME_EVERY_MINUTES", "Remind me every (minutes)") -- settings slider label | ~40 chars | Guild Crier chat ads, timed reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_N0_OFF_COUNTS_FROM_THE_LAST", "0 = off. Counts from the last reminder, including time logged out, so logging on and off or reloading doesn't restart it. Waits until you're out of combat and not typing.") -- settings tooltip | long, wraps | Guild Crier chat ads, timed reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_LOAD_THE_NEXT_MESSAGE_INTO_CHAT", "Load the next message into chat automatically") -- settings checkbox label | ~45 chars, wraps | Guild Crier chat ads, timed reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_ON_THE_REMINDER_PUTS_THE_NEXT", "On: the reminder puts the next rotation message in your chat box, ready for Enter. One you don't send comes back at the next reminder. Off: you just get an alert.") -- settings tooltip | long, wraps | Guild Crier chat ads, timed reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_RESTART_ROTATION", "Restart rotation") -- settings button (half width) under Rotation reminder | ~14 chars, cut off | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_START_THE_ROTATION_OVER_FROM_THE", "Start the rotation over from the top of your list, as a new round.") -- settings tooltip | long, wraps | Guild Crier chat ads, rotation
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_REMINDER_S_CHAT_LINE", "The reminder's chat line.") -- settings label for chat line style options (guess) | ~40 chars | Guild Crier chat ads, reminder chat line
ZO_CreateStringId("FURYSGUILDTOOLSET_MESSAGES", "Messages") -- settings header | one line, ~40 chars | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_DEFAULTS_MESSAGES_LUA", "Defaults (Messages.lua)") -- settings submenu name | one line, ~40 chars | Guild Crier chat ads, default message list file
ZO_CreateStringId("FURYSGUILDTOOLSET_MESSAGES_LUA_HOLDS_THE_STARTING_LIST", "Messages.lua holds the starting list. Your edits here are saved separately, so changes to Messages.lua only show up if you import them.") -- settings description text | long, wraps | Guild Crier chat ads, default message list
ZO_CreateStringId("FURYSGUILDTOOLSET_IMPORT_NEW_MESSAGES", "Import new messages") -- settings button (half width) and confirm title | ~14 chars, cut off | Guild Crier chat ads, default message list
ZO_CreateStringId("FURYSGUILDTOOLSET_ADDS_ANY_MESSAGE_FROM_MESSAGES_LUA", "Adds any message from Messages.lua that isn't already in your list. Nothing is removed.") -- settings tooltip | long, wraps | Guild Crier chat ads, default message list
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_EVERY_MESSAGE_FROM_MESSAGES_LUA", "Add every message from Messages.lua that isn't in your list yet? Nothing is removed.\n\nThis reloads the UI (a few seconds) so the settings page shows them.") -- confirm dialog text | no limit | Guild Crier chat ads, default message list
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_MESSAGE_S_IMPORTED", " new message(s) imported.") -- fragment: chat line, joined as count .. X | no limit | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_IMPORT_NEW_TIPS", "Import new tips") -- settings button (half width) and confirm title | ~14 chars, cut off | Guild Crier chat ads, Tips section
ZO_CreateStringId("FURYSGUILDTOOLSET_ADDS_ONLY_THE_TIPS_FROM_MESSAGES", "Adds only the Tips from Messages.lua that aren't already in your list, at the end of your Tips section. Nothing else is added or removed.") -- settings tooltip | long, wraps | Guild Crier chat ads, Tips section
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_THE_TIPS_FROM_MESSAGES_LUA", "Add the Tips from Messages.lua that aren't in your list yet, at the end of your Tips section? Nothing else changes.\n\nThis reloads the UI (a few seconds) so the settings page shows them.") -- confirm dialog text | no limit | Guild Crier chat ads, Tips section
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_TIP_S_IMPORTED", " new tip(s) imported.") -- fragment: chat line, joined as count .. X | no limit | Guild Crier chat ads, Tips section
ZO_CreateStringId("FURYSGUILDTOOLSET_RESET_TO_MESSAGES_LUA", "Reset to Messages.lua") -- settings button (half width, in Defaults submenu) and confirm title | ~14 chars, cut off | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_REPLACES_ALL_YOUR_MESSAGES_WITH_THE", "Replaces all your messages with the generic samples that come with the addon.") -- settings tooltip | long, wraps | Guild Crier chat ads, reset messages
ZO_CreateStringId("FURYSGUILDTOOLSET_ASKS_FIRST_REPLACES_ALL_YOUR_MESSAGES", "Asks first. Replaces ALL your messages with the generic sample list in Messages.lua. Your own messages will be lost. Reloads the UI.") -- settings button warning | long, wraps | Guild Crier chat ads, reset messages
ZO_CreateStringId("FURYSGUILDTOOLSET_REPLACE_ALL_YOUR_MESSAGES_WITH_THE", "Replace ALL your messages with the generic sample list in Messages.lua? Your own messages will be lost.\n\nThis reloads the UI (a few seconds).") -- confirm dialog text | no limit | Guild Crier chat ads, reset messages
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_GUILD_IS_TICKED_TO_GET", "No guild is ticked to get alerts from. Click Set up below, or tick one in /fgtsettings.") -- status text in a report tab (guess) | long, wraps | guild alerts setup
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_TURNED_OFF_CLICK_SET_UP", " is turned off. Click Set up below, or turn it on in /fgtsettings.") -- fragment: feature name .. X, status text in a tab | long, wraps | feature setup
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYTHING_STARTS_TURNED_OFF_TYPE_FGT", "Everything starts turned off. Type /fgt to get started: a short Start here guide helps you pick your guilds and turn on the features you want.") -- welcome message on first login | no limit | addon setup
ZO_CreateStringId("FURYSGUILDTOOLSET_RESCANNED_LOGGED_EVENTS_NEW_BANK_ACTIONS", "Rescanned %d logged events: %d new bank %s (actions you already took are kept), %d %s.") -- chat line (%d events, %d + alert word, %d + hopper word) | no limit | guild bank history
ZO_CreateStringId("FURYSGUILDTOOLSET_ALERT", "alert") -- word filled into a chat line (singular, after a count) | short | guild bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_ALERTS", "alerts") -- word filled into a chat line (plural, after a count) | short | guild bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_HOPPER", "hopper") -- word filled into a chat line (singular) | short | guild hoppers (players who join and leave)
ZO_CreateStringId("FURYSGUILDTOOLSET_HOPPERS", "hoppers") -- word filled into a chat line (plural) | short | guild hoppers (players who join and leave)
ZO_CreateStringId("FURYSGUILDTOOLSET_FULL_RESET", "Full reset") -- confirm dialog title | ~30 chars | guild history log
ZO_CreateStringId("FURYSGUILDTOOLSET_FORGET_THE_HISTORY_LOG_BANK_ALERTS", "Forget the History log, bank alerts, hoppers and trader weeks, and read the look-back period again from LibHistoire?\n\nThis reloads the UI (a few seconds). Your settings are kept.") -- confirm dialog text | no limit | guild history log, LibHistoire
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_CRIER_IS_PAUSED_WHILE", "The Guild Crier is paused while the standalone Fury's Guild Crier addon is enabled.") -- chat line | no limit | Guild Crier chat ads
ZO_CreateStringId("FURYSGUILDTOOLSET_ALERTS_2", "%s: alerts %s") -- chat line (%s guild, %s on/off) | no limit | guild alerts per guild
ZO_CreateStringId("FURYSGUILDTOOLSET_ON", "|c5EE6A0on|r") -- colored word in chat line | short | on/off state
ZO_CreateStringId("FURYSGUILDTOOLSET_OFF", "|cFF6B86off|r") -- colored word in chat line | short | on/off state
ZO_CreateStringId("FURYSGUILDTOOLSET_CHANGE_THIS_IN_GUILD_TOOLSET_SETTINGS", "Change this in Guild Toolset settings > 1. Guilds to get alerts from (/fgtsettings).") -- chat line, path to a settings header | no limit | guild alerts per guild
ZO_CreateStringId("FURYSGUILDTOOLSET_FURY_S_GUILD_TOOLSET_V_COMMANDS", "Fury's Guild Toolset v%s commands:") -- chat line, help header (%s version) | no limit | slash commands
ZO_CreateStringId("FURYSGUILDTOOLSET_FGT_OPEN_THE_REPORT_WINDOW", "/fgt  open the report window") -- chat line, /fgt help (command stays English) | no limit | slash commands
ZO_CreateStringId("FURYSGUILDTOOLSET_FGT_START_OPEN_THE_START_HERE", "/fgt start  open the Start here guide: your guilds, your features and the first settings") -- chat line, /fgt help (command stays English) | no limit | slash commands
ZO_CreateStringId("FURYSGUILDTOOLSET_FGT_GUILD_FGT_BANK_FGT_BADGUYS", "/fgt guild, /fgt bank, /fgt badguys, /fgt history, /fgt space, /fgt members, /fgt inactive, /fgt trader, /fgt sales, /fgt auto, /fgt recruit, /fgt events  open a specific tab") -- chat line, /fgt help (command stays English) | no limit | slash commands
ZO_CreateStringId("FURYSGUILDTOOLSET_FGT_REPORT_NAME_THE_BANK_REPORT", "/fgt report @name  the Bank report: everything they took from and put in a guild bank, ready to copy for a ZOS ticket or Discord") -- chat line, /fgt help (command stays English) | no limit | slash commands
ZO_CreateStringId("FURYSGUILDTOOLSET_FGT_TOUR_START_OR_STOP_THE", "/fgt tour  start or stop the recruiting zone tour") -- chat line, /fgt help (command stays English) | no limit | slash commands
ZO_CreateStringId("FURYSGUILDTOOLSET_FGT_CONGRATS_PUT_THE_NEXT_MEMBER", "/fgt congrats  put the next member anniversary congratulation in chat") -- chat line, /fgt help (command stays English) | no limit | slash commands
ZO_CreateStringId("FURYSGUILDTOOLSET_FGT_RAFFLE_OPEN_THE_RAFFLE_TAB", "/fgt raffle  open the Raffle tab;  /fgt raffle add @name 3 (reason), /fgt raffle remove @name 3 (reason)  change someone's tickets by hand;  /fgt raffle rehearse  try the draw show with pretend winners") -- chat line, /fgt help (command stays English) | no limit | slash commands
ZO_CreateStringId("FURYSGUILDTOOLSET_FGT_CRIER_OR_FCRIER_OPEN_THE", "/fgt crier (or /fcrier)  open the Guild Crier message menu") -- chat line, /fgt help (command stays English) | no limit | slash commands
ZO_CreateStringId("FURYSGUILDTOOLSET_FGT_GUILDS_SHOW_WHICH_GUILDS_SEND", "/fgt guilds  show which guilds send alerts") -- chat line, /fgt help (command stays English) | no limit | slash commands
ZO_CreateStringId("FURYSGUILDTOOLSET_FGT_RESET_REBUILD_BANK_ALERTS_AND", "/fgt reset  rebuild bank alerts and hoppers from the History log with your current settings") -- chat line, /fgt help (command stays English) | no limit | slash commands
ZO_CreateStringId("FURYSGUILDTOOLSET_FGT_RESET_FULL_ALSO_WIPE_THE", "/fgt reset full  also wipe the History log, reload and download it again") -- chat line, /fgt help (command stays English) | no limit | slash commands
ZO_CreateStringId("FURYSGUILDTOOLSET_FGT_STATUS_SHOW_WHAT_HISTORY_HAS", "/fgt status  show what history has loaded and the biggest withdrawers") -- chat line, /fgt help (command stays English) | no limit | slash commands
ZO_CreateStringId("FURYSGUILDTOOLSET_FGT_SETTINGS_OPEN_THE_SETTINGS_PANEL", "/fgt settings  open the settings panel") -- chat line, /fgt help (command stays English) | no limit | slash commands
ZO_CreateStringId("FURYSGUILDTOOLSET_PENDING", "Pending") -- status word in Applications list and tooltips | Status column 150 px, ~18 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_ACCEPTED", "Accepted") -- status word in Applications list and tooltips | Status column 150 px, ~18 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_DECLINED", "Declined") -- status word in Applications list and tooltips | Status column 150 px, ~18 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLISTED", "Blacklisted") -- History log type label and application status word | tight, ~20 chars | guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_WITHDRAWN", "Withdrawn") -- status word in Applications list and tooltips | Status column 150 px, ~18 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_EXPIRED", "Expired") -- status word in Applications list and tooltips | Status column 150 px, ~18 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_JOINED_INVITE", "Joined (invite)") -- status word in Applications list and tooltips | Status column 150 px, ~18 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITED", "Invited") -- History log type label and application status word | tight, ~20 chars | guild invite
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_ANSWER", "No answer") -- status word in Applications list and tooltips | Status column 150 px, ~18 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITE_CANCELED", "Invite canceled") -- status word in Applications list and tooltips | Status column 150 px, ~18 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_PENDING_FIRST", "Pending first") -- choice in the Show drop-down button | ~20 chars, font shrinks | guild applications, sort order
ZO_CreateStringId("FURYSGUILDTOOLSET_ALL_NEWEST_FIRST", "All, newest first") -- choice in the Show drop-down button | ~20 chars, font shrinks | guild applications, sort order
ZO_CreateStringId("FURYSGUILDTOOLSET_CP", "CP ") -- prefix joined as X .. number in Level column | very tight, 80 px | champion points
ZO_CreateStringId("FURYSGUILDTOOLSET_LV", "Lv ") -- prefix joined as X .. level in Level column | very tight, 80 px | character level
ZO_CreateStringId("FURYSGUILDTOOLSET_LEFT", " left") -- fragment: status .. , .. duration .. X in Status column | tight | guild applications, time left
ZO_CreateStringId("FURYSGUILDTOOLSET_AND_MORE", "and %d more") -- fragment in a list of names, chat or dialog | short | raffle buyers, guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_TO", "New %s to %s: %s. %s") -- chat alert (%s application word, %s guild, %s names, %s link) | no limit | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_APPLICATION", "application") -- word filled into %s after a count (singular) | short | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_APPLICATIONS", "applications") -- word filled into %s after a count (plural) | short | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_SEE_APPLICATIONS", "See applications") -- clickable link text in chat | short | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_ALREADY_IN_5_GUILDS_SO", "%s is already in 5 guilds, so the game won't let you accept them. The Guild Crier's whisper for that is in the chat box: press Enter to send it.") -- chat line (%s @name) | no limit | guild applications, guild limit
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_ALREADY_IN_5_GUILDS_SO_2", "%s is already in 5 guilds, so the game won't let you accept them yet.") -- chat line (%s @name) | no limit | guild applications, guild limit
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_ACCEPT", "Your rank in %s can't accept applications.") -- chat line (%s guild) | no limit | guild applications, rank permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_FULL", "%s is full.") -- chat line (%s guild) | no limit | guild member limit
ZO_CreateStringId("FURYSGUILDTOOLSET_S_APPLICATION_TO_IS_NO_LONGER", "%s's application to %s is no longer there.") -- chat line (%s @name, %s guild) | no limit | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_COULDN_T_ACCEPT", "Couldn't accept %s: %s") -- chat line (%s @name, %s game reason) | no limit | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_ACCEPTING_INTO", "Accepting %s into %s.") -- chat line (%s @name, %s guild) | no limit | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_DECLINE", "Your rank in %s can't decline applications.") -- chat line (%s guild) | no limit | guild applications, rank permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_ONE_GUILD_FIRST_THE_GUILD", "Pick one guild first (the Guild button), then Accept all pending.") -- chat line, names the Guild and Accept all pending buttons | no limit | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_APPLICATIONS_ARE_WAITING_IN", "No applications are waiting in %s.") -- chat line (%s guild) | no limit | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_ACCEPT_ALL_PENDING", "Accept all pending") -- toolbar button in Applications tab (Fury, shrinks) and confirm title | ~18 chars +25% | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_ACCEPT_INTO", "Accept %d %s into %s?\n\n%s") -- confirm dialog text (%d count, %s application word, %s guild, %s names) | no limit | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_ACCEPT_ALL_OF_ACCEPTED_INTO", "Accept all: %d of %d accepted into %s.") -- chat line (%d done, %d total, %s guild) | no limit | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_ALL_YOUR_GUILDS", "all your guilds") -- filler for guild name in summary line | short | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_APPLICATIONS_PENDING_IN_THE_LOG_LAST", "Applications, %s: |cFFC857%d pending|r. %d in the log (last %d days)%s.") -- summary line above the Applications list | one line, wraps | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_ACCOUNT", "Account") -- column header in Applications list | 170 px, ~20 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_ACCOUNT_THAT_APPLIED", "The @account that applied.") -- column header tooltip | long, wraps | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_CHARACTER", "Character") -- column header in Applications list | 160 px, ~18 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_CHARACTER_THEY_APPLIED_WITH", "The character they applied with.") -- column header tooltip | long, wraps | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_LEVEL", "Level") -- column header: character level or CP (Applications, Members) | very tight, 54-80 px, ~8 chars | roster
ZO_CreateStringId("FURYSGUILDTOOLSET_CHAMPION_POINTS_OR_LEVEL_BELOW_50", "Champion points, or level below 50.") -- column header tooltip | long, wraps | guild applications, level
ZO_CreateStringId("FURYSGUILDTOOLSET_APPLIED", "Applied") -- column header in Applications list | 150 px, ~18 chars | guild applications, date applied
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN_THEY_APPLIED_THE_GAME_GIVES", "When they applied: the game gives each application a fixed number of days, so this is its end time minus those days (never later than when this addon first saw it). For an invite: when you invited them.") -- column header tooltip | long, wraps | guild applications, date applied
ZO_CreateStringId("FURYSGUILDTOOLSET_STATUS", "Status") -- column header (Applications 150 px; Members tab icon column) | ~18 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_PENDING_WITH_TIME_LEFT_ACCEPTED_DECLINED", "Pending (with time left), Accepted, Declined, Blacklisted, Withdrawn (gone early with nobody acting), Expired (ran out of time), Joined (invite) (came in by invite), Invited (you invited them; waiting for their answer), No answer (that invite is gone and they didn't join) or Invite canceled (you took it back).") -- column header tooltip, lists the status words | long, wraps | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_BY", "By") -- column header in Applications list | 130 px, ~15 chars | guild applications, officer who acted
ZO_CreateStringId("FURYSGUILDTOOLSET_WHO_ACCEPTED_DECLINED_OR_BLACKLISTED_THEM", "Who accepted, declined or blacklisted them: you at once, other officers from guild history (for guilds ticked under Guilds to get alerts from). For an invite: you.") -- column header tooltip | long, wraps | guild applications, guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_APPLICATION_2", "Application") -- column header in Applications list, the applicant text | ~20 chars (guess) | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_THEY_WROTE_FOR_A_WHISPER", "What they wrote (for a whisper invite, what they whispered). Hover a row to read all of it.") -- column header tooltip | long, wraps | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_WHISPERED_A_KEYWORD_YOU_INVITED_THEM", "Whispered a keyword; you invited them ") -- fragment: row tooltip line, X .. time (e.g. 2 days ago) | wraps | whisper invites
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_INVITED_THEM", "You invited them ") -- fragment: row tooltip line, X .. time | wraps | guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_ACHIEVEMENT_POINTS", "%s achievement points") -- row tooltip line (%s number) | wraps | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_APPLIED_2", "Applied ") -- fragment: row tooltip line, X .. time | wraps | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_APPLIED_TIMES", " (applied %d times)") -- fragment: appended after the Applied line | wraps | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_EXPIRES_IN", "Expires in ") -- fragment: row tooltip line, X .. duration | wraps | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_BY_2", " by ") -- fragment: status .. X .. @name in row tooltip | wraps | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_MESSAGE", "(No message.)") -- row tooltip line | wraps | guild applications, applicant text
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_INVITED_THEM_2", "|c8A86B0(you invited them)|r") -- grey placeholder in Application column | ~20 chars | guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITED_2", "|c8A86B0(invited)|r") -- grey placeholder in Application column | ~20 chars | guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_MESSAGE_2", "|c8A86B0(no message)|r") -- grey placeholder in Application column | ~20 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_SAY_WELCOME_TO_IN_GUILD_CHAT", "Say welcome to %d in guild chat") -- right-click menu item (%d count) | ~35 chars | new member welcome
ZO_CreateStringId("FURYSGUILDTOOLSET_PUTS_ONE_WELCOME_NAMING_THEM_ALL", "Puts one welcome naming them all in the ") -- fragment: menu tooltip, X .. guild name .. chat box text | wraps | new member welcome
ZO_CreateStringId("FURYSGUILDTOOLSET_CHAT_BOX_PRESS_ENTER_TO_POST", " chat box. Press Enter to post it.") -- fragment: end of menu tooltip after guild name | wraps | new member welcome
ZO_CreateStringId("FURYSGUILDTOOLSET_ACCEPT_PENDING_ASKS_FIRST", "Accept %d pending (asks first)") -- right-click menu item (%d count) | ~35 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_ACCEPT_APPLICATIONS", "Accept applications") -- confirm dialog title and bulk action name | ~30 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_ACCEPT_THEY_ARE_ACCEPTED_ONE_AT", "Accept %d %s?\n\n%s\n\nThey are accepted one at a time.") -- confirm dialog text (%d count, %s application word, %s names) | no limit | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_ACCEPT", "Accept ") -- fragment: right-click menu item, X .. @name | ~35 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_ACCEPTS_THE_APPLICATION_RIGHT_AWAY_ONE", "Accepts the application right away, one click.") -- menu item tooltip | wraps | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_DECLINE_ASKS_FIRST", "Decline... (asks first)") -- right-click menu item | ~35 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_GAME_S_DECLINE_WINDOW", "Opens the game's decline window: your decline message (change it there if you like) and a box to blacklist them too. Nothing happens until you click Confirm.") -- menu item tooltip | wraps | guild applications, decline and blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_ACCEPT_OR_DECLINE_YOUR_RANK_CAN", "Accept or decline: your rank can't") -- right-click menu item (disabled info) | ~35 chars | guild applications, rank permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_RANK_IN_THIS_GUILD_DOESN", "Your rank in this guild doesn't have the Manage applications permission.") -- menu item tooltip, names the game permission | wraps | guild applications, rank permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_MANAGE", "Your rank in %s can't manage applications.") -- chat line (%s guild) | no limit | guild applications, rank permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_CANCEL_INVITE_ASKS_FIRST", "Cancel invite (asks first)") -- right-click menu item (Applications and Members tab) | ~35 chars | guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_TAKES_BACK_THE_INVITE_TO", "Takes back the invite to ") -- fragment: menu tooltip, X .. guild name .. Y | wraps | guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_LIKE_THE_GAME_ROSTER_S_UNINVITE", ", like the game roster's Uninvite from Guild.") -- fragment: end of menu tooltip after guild name | wraps | guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOW_WHAT_THEY_WHISPERED", "Show what they whispered") -- right-click menu item | ~35 chars | whisper invites
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOW_THE_WHOLE_APPLICATION", "Show the whole application") -- right-click menu item | ~35 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOWS_WHAT_THEY_WROTE_IN_A", "Shows what they wrote in a small window, selected, so you can read it or press Ctrl+C to copy it.") -- menu item tooltip | wraps | guild applications, copy text
ZO_CreateStringId("FURYSGUILDTOOLSET_SAY_WELCOME_IN_GUILD_CHAT", "Say welcome in guild chat") -- right-click menu item (Applications and Members tab) | ~35 chars | new member welcome
ZO_CreateStringId("FURYSGUILDTOOLSET_PUTS_THIS_GUILD_S_WELCOME_FOR", "Puts this guild's welcome for ") -- fragment: menu tooltip, X .. @name .. Y .. guild name .. Z | wraps | new member welcome
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_THE", " in the ") -- fragment: middle of welcome tooltip, @name .. X .. guild name | wraps | new member welcome
ZO_CreateStringId("FURYSGUILDTOOLSET_CHAT_BOX_PRESS_ENTER_TO_POST_2", " chat box. Press Enter to post it. With several rows picked, one welcome names them all.") -- fragment: end of welcome tooltip after guild name | wraps | new member welcome
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVE_FROM_THE_LOG", "Remove from the log") -- right-click menu item | ~35 chars | guild applications, addon log
ZO_CreateStringId("FURYSGUILDTOOLSET_FORGETS_THIS_APPLICATION_NOTHING_CHANGES_IN", "Forgets this application. Nothing changes in the game.") -- menu item tooltip | wraps | guild applications, addon log
ZO_CreateStringId("FURYSGUILDTOOLSET_HAS_NO_OPEN_INVITE_TO_THEY", "%s has no open invite to %s (they joined, said no, or it ran out).") -- chat line (%s @name, %s guild) | no limit | guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_CANCEL_INVITE", "Cancel invite?") -- confirm dialog title | ~30 chars | guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_TAKE_BACK_THE_INVITE_TO_FOR", "Take back the invite to %s for %s?") -- confirm dialog text (%s guild, %s @name) | no limit | guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_TAKE_BACK", "Take back") -- confirm dialog button | ~14 chars | guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_HAS_NO_OPEN_INVITE_TO_ANYMORE", "%s has no open invite to %s anymore.") -- chat line (%s @name, %s guild) | no limit | guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITE_TO_FOR_TAKEN_BACK", "Invite to %s for %s taken back.") -- chat line (%s guild, %s @name) | no limit | guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOW", "Show: ") -- drop-down prefix in a window footer: Show: choice | tight, ~8 chars | list filter
ZO_CreateStringId("FURYSGUILDTOOLSET_PENDING_FIRST_ALL_NEWEST_FIRST_OR", "Pending first, all newest first, or only one status.") -- toolbar button tooltip (Show) | wraps | guild applications, sort order
ZO_CreateStringId("FURYSGUILDTOOLSET_ALL_GUILDS", "All guilds") -- choice in Guild drop-down button, also summary filler | ~20 chars, font shrinks | guild filter
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_3", "Guild: ") -- drop-down prefix in a window footer: Guild: choice | tight, ~8 chars | guild picker
ZO_CreateStringId("FURYSGUILDTOOLSET_WHICH_GUILDS_APPLICATIONS_TO_SHOW_GUILDS", "Which guilds' applications to show (guilds with none are left out).") -- toolbar button tooltip (Guild) | wraps | guild applications, guild filter
ZO_CreateStringId("FURYSGUILDTOOLSET_ACCEPTS_EVERY_PENDING_APPLICATION_IN_THE", "Accepts every pending application in the guild shown (pick one with the Guild button if more than one has some). Asks once first, then accepts them one by one.") -- toolbar button tooltip | wraps | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_OPEN_GAME_PAGE", "Open game page") -- toolbar button in Applications tab (Fury, shrinks) | ~14 chars +25% | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_GAME_S_OWN_GUILD", "Opens the game's own Guild > Recruitment > Applications page.") -- toolbar button tooltip, game menu path | wraps | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_PENDING_GUILD_APPLICATIONS_CLICK_TO_OPEN", "Pending guild applications. Click to open the applications log.") -- tooltip on a status bar counter | wraps | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_PENDING_GUILD_APPLICATIONS_CLICK_TO_OPEN_2", "Pending guild applications. Click to open the game's Applications page (turn on the applications log in Guild Toolset settings > Recruiting to see them here).") -- status bar Applications tooltip, applications log off | long, wraps | guild recruiting applications
ZO_CreateStringId("FURYSGUILDTOOLSET_APPLICATIONS_LOG", "Applications log") -- settings header on the Recruiting page | one line, ~40 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_KEEP_A_LOG_OF_GUILD_APPLICATIONS", "Keep a log of guild applications") -- settings checkbox label | ~45 chars, wraps | guild applications log
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVES_EVERY_APPLICATION_TO_YOUR_GUILDS", "Saves every application to your guilds that the game shows you: @account, character, level, what they wrote, when they applied and what was done with it (accepted, declined, blacklisted, withdrawn, expired, joined by invite), and by whom. Invites you send are listed too, as Invited (with what they whispered, if they whispered one of your recruiting keywords). See it with View: Applications on the Recruit tab, or click Applications on the status bar. Right-click a row to accept (one click), decline (asks first), whisper, mail or blacklist. Who acted comes from guild history for guilds ticked under Guilds to get alerts from.") -- settings tooltip | long, wraps | guild applications log, blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_KEEP_CLOSED_APPLICATIONS_FOR_DAYS", "Keep closed applications for (days)") -- settings slider label | ~45 chars, wraps | guild applications log
ZO_CreateStringId("FURYSGUILDTOOLSET_ACCEPTED_DECLINED_WITHDRAWN_AND_EXPIRED_APPLICAT", "Accepted, declined, withdrawn and expired applications are forgotten after this many days. Pending ones always stay.") -- settings tooltip | long, wraps | guild applications log
ZO_CreateStringId("FURYSGUILDTOOLSET_CHAT_LINE_FOR_NEW_APPLICATIONS", "Chat line for new applications") -- settings checkbox label | ~45 chars, wraps | guild applications chat notice
ZO_CreateStringId("FURYSGUILDTOOLSET_A_CHAT_LINE_WITH_A_SEE", "A chat line with a [See applications] link when a new application comes in while you're online. Applications already waiting when you log in don't get one.") -- settings tooltip | long, wraps | guild applications chat notice
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTOMATIC_YOU_HAVEN_T_REVIEWED_TYPE", "%d automatic %s you haven't reviewed. Type /fgt auto.") -- chat line at login, %s is the word action/actions | no limit | automatic guild actions log
ZO_CreateStringId("FURYSGUILDTOOLSET_ACTION", "action") -- fragment: singular noun put into a chat line after %d automatic | short | automatic guild actions log
ZO_CreateStringId("FURYSGUILDTOOLSET_ACTIONS", "actions") -- fragment: plural noun put into a chat line after %d automatic | short | automatic guild actions log
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTO_DEMOTED", "Auto-demoted <<1>>") -- title of the auto-demote alert window, <<1>> is @name | one line, ~40 chars | guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_AUTO_DEMOTED", "%d members auto-demoted") -- title of the auto-demote alert window, %d count | one line, ~40 chars | guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_IN_TOOK", "|cB4B0D8<<1>>|r  |cFFC857<<2>>|r: <<3>> to <<4>> in <<5>>. Took <<6>> (<<7>>).") -- alert window line: time, @name, rank to rank, guild, amount, rule | wraps | guild rank demotion, guild bank
ZO_CreateStringId("FURYSGUILDTOOLSET_AND_MORE_OPEN_LOG_SHOWS_THEM", "|cB4B0D8...and %d more. Open log shows them all.|r") -- last line in the alert window | wraps | guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_IN_TOOK_FGT_AUTO", "<<1>> to <<2>> in <<3>>. Took <<4>>. /fgt auto") -- on-screen notice text under the title | wraps, short | guild rank demotion, guild bank
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTO_DEMOTED_IN_TO", "|cFFA45CAUTO-DEMOTED|r %s in %s: %s to %s.") -- chat line | no limit | guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTO_DEMOTED_IN_TO_TOOK", "Auto-demoted <<1>> in <<2>>: <<3>> to <<4>>, took <<5>>.") -- addon inbox line | no limit | guild rank demotion, guild bank
ZO_CreateStringId("FURYSGUILDTOOLSET_WHY_TOOK_FROM_THE_GUILD_BANK", "  Why: took %s from the guild bank between %s and %s (rule: %s).") -- chat line | no limit (indented detail line) | guild bank withdrawals, demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_AND_MORE_FULL_LIST_FGT_AUTO", "    ...and %d more. Full list: /fgt auto, hover the row.") -- chat line | no limit (indented) | automatic guild actions log
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_THE_DEMOTION_MAIL_WILL_BE", "  Mail: the demotion mail will be sent automatically. You'll get a notice when the server confirms it.") -- chat line | no limit (indented) | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_AUTOMATIC_MAIL_IS_OFF_RIGHT", "  Mail: automatic mail is off. Right-click it on /fgt auto or /fgt bank and pick Send the demotion mail.") -- chat line | no limit (indented) | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_RANK_CHANGE_CONFIRMED_IS_NOW_IN", "Rank change confirmed: %s is now %s in %s.") -- chat line | no limit | guild rank change
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_IN_THE_GUILD", "not in the guild") -- fragment: shown as the current rank when the member left | short | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTION_OF_NOT_CONFIRMED", "Demotion of <<1>> not confirmed") -- on-screen notice title, <<1>> is @name | one line | guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_ROSTER_SHOWS_EXPECTED_CHECK_THE", "The roster shows <<1>> (expected <<2>>). Check the guild roster.") -- on-screen notice text | wraps | guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTION_NOT_CONFIRMED_IN_SHOWS_AS", "|cFF6B86Demotion not confirmed|r: %s in %s shows as %s, expected %s.") -- chat line | no limit | guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTION_OF_IN_NOT_CONFIRMED_THE", "Demotion of %s in %s not confirmed: the roster shows %s.") -- addon inbox line | no limit | guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTION_MAIL_SENT_TO", "Demotion mail sent to <<1>>") -- on-screen notice title, <<1>> is @name | one line | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_CONFIRMED_BY_THE_SERVER", "Confirmed by the server.") -- on-screen notice text | wraps | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_SENT_THE_DEMOTION_MAIL_TO", "|c5EE6A0Mail sent|r: the demotion mail to %s was delivered to the server at %s.") -- chat line | no limit | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTION_MAIL_SENT_TO_2", "Demotion mail sent to %s.") -- addon inbox line | no limit | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTION_MAIL_TO_FAILED", "Demotion mail to <<1>> FAILED") -- on-screen notice title, <<1>> is @name | one line | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_RIGHT_CLICK_IT_ON_FGT_AUTO", "<<1>>. Right-click it on /fgt auto and pick Send the demotion mail.") -- on-screen notice text, <<1>> is the failure reason | wraps | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_FAILED_THE_DEMOTION_MAIL_TO", "|cFF6B86Mail failed|r: the demotion mail to %s was not sent (%s). Right-click it on /fgt auto or /fgt bank and pick Send the demotion mail.") -- chat line | no limit | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTION_MAIL_TO_FAILED_SEND_IT", "Demotion mail to %s failed (%s). Send it again from History > Auto.") -- addon inbox line | no limit | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_DIDN_T_AUTO_DEMOTE_IN_THEY", "Didn't auto-demote <<1>> in <<2>>: <<3>>. They took <<4>> (rule: <<5>>).") -- addon inbox / alert line | no limit | guild rank demotion, guild bank
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTO_DEMOTE_LIMIT_REACHED", "Auto-demote limit reached") -- on-screen notice title, also a log entry word | one line | guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_THIS_SESSION_THE_REST_WAIT_IN", "%d this session. The rest wait in /fgt bank.") -- on-screen notice text, %d count | wraps | guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTO_DEMOTE_LIMIT_REACHED_THIS_SESSION", "Auto-demote limit reached (%d this session). The rest wait on the Bank tab.") -- addon inbox line | no limit | guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTO_DEMOTED_2", "Auto-demoted") -- filter drop-down choice, also joined as X .. @name .. in guild in the History line | ~20 chars | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_DEMOTED", "Not demoted") -- filter drop-down choice, also joined as X .. @name in the History line | ~20 chars | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_WATCHLISTED", "Watchlisted") -- filter drop-down choice, also X .. @name in the History line | ~20 chars | auto log, hopper watchlist
ZO_CreateStringId("FURYSGUILDTOOLSET_ACTION_2", "Action") -- fragment: fallback word joined as X .. @name in the History line | short | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_2", " in ") -- fragment: joined as X .. name .. Y .. guild in a window title and dialog | -- | guild bank report, guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTO_DEMOTED_3", "|cFFA45CAuto-demoted|r") -- cell in the What column of a list (width 120 px) | tight, ~16 chars | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_DEMOTED_2", "|cFFC857Not demoted|r") -- cell in the What column of a list (width 120 px) | tight, ~16 chars | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_LIMIT_REACHED", "|cFFC857Limit reached|r") -- cell in the What column of a list (width 120 px) | tight, ~16 chars | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_WATCHLISTED_2", "|cA08CFFWatchlisted|r") -- cell in the What column of a list (width 120 px) | tight, ~16 chars | auto log tab, guild hopper watchlist
ZO_CreateStringId("FURYSGUILDTOOLSET_RANK_CONFIRMED", "|c5EE6A0rank confirmed|r") -- cell in the Rank column of a list (width 130 px) | tight, ~17 chars | auto log tab, guild rank
ZO_CreateStringId("FURYSGUILDTOOLSET_RANK_NOT_CONFIRMED", "|cFF6B86rank NOT confirmed|r") -- cell in the Rank column of a list (width 130 px) | tight, ~17 chars | auto log tab, guild rank
ZO_CreateStringId("FURYSGUILDTOOLSET_WAITING_SERVER", "|cB4B0D8waiting server|r") -- cell in the Rank column of a list (width 130 px), status | tight, ~17 chars | auto log tab, guild rank
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_SENT", "|c5EE6A0mail sent ") -- fragment: joined as X .. time in the Mail column | ~15 chars before the time | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_FAILED", "|cFF6B86mail failed: ") -- fragment: joined as X .. reason in the Mail column | short | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_SENDING", "|cB4B0D8mail sending...|r") -- cell in the Mail column of a list | ~20 chars | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_OPENED_BY_YOU", "|cB4B0D8mail opened by you ") -- fragment: joined as X .. time in the Mail column | ~15 chars before the time | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTO_MAIL_OFF", "|cFFC857auto mail off|r") -- cell in the Mail column of a list | ~20 chars | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_TO", "<<1>> in <<2>>: <<3>> to <<4>>") -- row tooltip / export line: @name in guild: rank to rank | wraps | guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_RULE", "Rule: ") -- fragment: label joined as X .. rule text in a row tooltip | short | auto-demote rules
ZO_CreateStringId("FURYSGUILDTOOLSET_TOOK_BETWEEN_AND", "Took %s between %s and %s:") -- row tooltip / export line: amount between date and date | wraps | guild bank withdrawals
ZO_CreateStringId("FURYSGUILDTOOLSET_AND_MORE_EXPORT_COPY_SHOWS_ALL", "  ...and %d more (Export / copy shows all)") -- row tooltip / export line | wraps | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_RANK_CHANGE", "Rank change: ") -- fragment: label joined as X .. rank status in a row tooltip | short | guild rank
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTION_MAIL", "Demotion mail: ") -- fragment: label joined as X .. mail status in a row tooltip | short | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_NOTE_ADDED", "Guild note: added \"") -- fragment: joined as X .. note text .. closing quote in a row tooltip | short | guild member note
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_NOTE_NOT_ADDED", "Guild note: not added (") -- fragment: joined as X .. reason .. ) in a row tooltip | short | guild member note
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_3", "<<1>> in <<2>>") -- tip line / log line: @name in guild name | no limit | guild bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_WHY", "Why: ") -- fragment: label joined as X .. reason in a row tooltip | short | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_TOOK_RULE", "Took %s (rule: %s)") -- row tooltip line | wraps | guild bank withdrawals
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_TOOK", "<<1>> to <<2>>, took <<3>>") -- cell in the Details column of a list (width 200 px) | ~26 chars | guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW", "|c5CC2FFNEW|r") -- cell in New column, colored tag | very tight, 44 px | alert seen state
ZO_CreateStringId("FURYSGUILDTOOLSET_SEND_THE_DEMOTION_MAIL", "Send the demotion mail") -- right-click menu entry | ~30 chars | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_DEMOTION_MAIL_FOR_YOU", "Opens the demotion mail for you to review and send.") -- right-click menu tooltip | long, wraps | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_MARK_REVIEWED", "Mark reviewed") -- right-click menu item on a log row | ~30 chars | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_MARKS_THIS_AS_REVIEWED_SO_IT", "Marks this as reviewed so it no longer counts as new.") -- right-click menu tooltip | long, wraps | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVE_FROM_LOG", "Remove from log") -- right-click menu item on a log row | ~30 chars | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_DELETES_THIS_ENTRY_FROM_THE_LOG", "Deletes this entry from the log.") -- right-click menu tooltip | long, wraps | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYTHING", "Everything") -- filter drop-down choice (shown) | ~20 chars | auto log and History tab filters
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_2", "New") -- column header (44 px) and Show drop-down entry | very tight, ~4 chars | alert seen state
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_NOT_REVIEWED_YET_RIGHT_CLICK", "NEW = not reviewed yet. Right-click a row and pick Mark reviewed.") -- column header tooltip for the NEW column | long, wraps | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN", "When") -- column header in a list | tight, ~140-150 px | raffle payments, auto log
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT", "What") -- column header in a list (width 120 to 190 px) | tight, ~12 chars | guild bank report, auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTO_DEMOTED_NOT_DEMOTED_AND_WHY", "Auto-demoted, Not demoted (and why), Limit reached, or Watchlisted.") -- column header tooltip for the What column | long, wraps | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBER", "Member") -- column header and fact label | 150-160 px | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_DETAILS", "Details") -- column header in a list (width 200 / 380 px) | ~12 chars | auto log tab, History tab
ZO_CreateStringId("FURYSGUILDTOOLSET_FROM_WHICH_RANK_TO_WHICH_AND", "From which rank to which, and how much they took. Or why. Hover a row for everything.") -- column header tooltip for the Details column | long, wraps | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_RANK", "Rank") -- column header in a list (width 130 px), also a group-by drop-down choice | tight, ~8 chars | guild rank
ZO_CreateStringId("FURYSGUILDTOOLSET_WHETHER_THE_SERVER_CONFIRMED_THE_NEW", "Whether the server confirmed the new rank.") -- column header tooltip for the Rank column | long, wraps | guild rank
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL", "Mail") -- icon choice label in the mail look picker and column header in a list | tight, ~10 chars | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_WHETHER_THE_DEMOTION_MAIL_WENT_OUT", "Whether the demotion mail went out.") -- column header tooltip for the Mail column | long, wraps | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_AND_MORE_2", "...and %d more") -- tip line after a cut list | no limit | guild bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTOMATIC_ACTIONS_NEWEST_FIRST_KEPT_DAYS", "Automatic actions, newest first, kept %d days. Hover a row for the full reason.") -- info line above the list | one line, wraps | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOW_EVERYTHING_OR_ONLY_NEW_NOT", "Show everything, or only new (not reviewed), auto-demotes, demotions that didn't happen (and why), or hoppers added to the watchlist.") -- filter drop-down tooltip | long, wraps | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOW_EVERY_GUILD_OR_ONLY_SOME", "Show every guild, or only some.") -- guild filter button tooltip | long, wraps | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_MARK_ALL_REVIEWED", "Mark all reviewed") -- button in the Auto log toolbar (Fury, font shrinks to 13) | ~20 chars | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_MARKS_EVERY_ENTRY_AS_REVIEWED_SO", "Marks every entry as reviewed so none count as new.") -- toolbar button tooltip | long, wraps | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEAR_LOG", "Clear log") -- button in the Auto log toolbar, also the confirm dialog title | ~16 chars | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_DELETES_EVERY_ENTRY_IN_THIS_LOG", "Deletes every entry in this log. Asks first.") -- toolbar button tooltip | long, wraps | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_DELETE_EVERY_ENTRY_IN_THE_AUTOMATIC", "Delete every entry in the automatic actions log?") -- confirm dialog text | wraps | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_RECRUIT", "Recruit") -- example rank in the test alert, and the Recruit tab label | tight, ~12 chars | guild recruiting, guild rank
ZO_CreateStringId("FURYSGUILDTOOLSET_TEST_NOTHING_CHANGED", "Test (nothing changed)") -- example guild name in the test alert window | ~30 chars | auto-demote alert test
ZO_CreateStringId("FURYSGUILDTOOLSET_N16_STACKS", "16 stacks") -- example amount in the test alert window | short | guild bank withdrawals
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTE_AT_15_STACKS_PER_DAY", "demote at 15 stacks per day") -- example rule in the test alert window | ~40 chars | auto-demote rules
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTOMATIC_ACTIONS", "Automatic actions") -- name of a settings box on the main page | one line, ~40 chars | auto-demote and automatic actions
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERY_AUTOMATIC_ACTION_AUTO_DEMOTE_THE", "Every automatic action (auto-demote, the automatic demotion mail, hoppers added to the watchlist) is announced in chat with the reason and kept in History > Auto (/fgt auto). Whether each guild auto-demotes and sends the demotion mail is set in each guild's box on the Guild rules page.") -- settings description | long, wraps | automatic guild actions
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_PAGE_WHERE", "Opens the Guild rules page, where auto-demote and the automatic demotion mail are turned on or off for each guild.") -- settings button tooltip (opens Guild rules) | long, wraps | auto-demote, demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_ALERT_WINDOW_FOR_AUTO_DEMOTES", "Alert window for auto-demotes") -- settings checkbox label | ~45 chars, wraps | auto-demote alert window
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_A_BIG_ALERT_WINDOW_WHEN", "Opens a big alert window when someone is auto-demoted. It stays on screen until you close it with its Close button, the X or Esc. Several demotions in a row are listed in the same window. Off: a short notice that fades by itself instead.") -- settings tooltip | long, wraps | auto-demote alert window
ZO_CreateStringId("FURYSGUILDTOOLSET_TEST_THE_ALERT_WINDOW", "Test the alert window") -- settings button, full width | ~30 chars, gets cut off | auto-demote alert window
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOWS_THE_ALERT_WINDOW_WITH_A", "Shows the alert window with a made-up demotion so you can see it. Nothing is changed in any guild and nothing is logged.") -- settings tooltip | long, wraps | auto-demote alert window
ZO_CreateStringId("FURYSGUILDTOOLSET_LARGE_ON_SCREEN_NOTICE", "Large on-screen notice") -- settings checkbox label | ~45 chars, wraps | on-screen notices
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOWS_A_LARGE_NOTICE_IN_THE", "Shows a large notice in the middle of the screen when the demotion mail is sent or fails, and when a demotion can't be confirmed (and for auto-demotes when the alert window is off).") -- settings tooltip | long, wraps | on-screen notices, demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_KEEP_THE_LOG_FOR_DAYS", "Keep the log for (days)") -- settings slider label | ~45 chars, wraps | auto log tab
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_BANK_IS_FULL_SLOTS", "<<1>> guild bank is <<2>>% full (<<3>>/<<4>> slots).") -- alert / chat line | no limit | guild bank capacity
ZO_CreateStringId("FURYSGUILDTOOLSET_UNKNOWN_OPEN_THIS_GUILD_BANK_ONCE", "unknown, open this guild bank once so it can be counted") -- status text after a guild name | ~60 chars | guild bank capacity
ZO_CreateStringId("FURYSGUILDTOOLSET_C_SLOTS_COUNTED", "|c%s%d%%|r  (%d/%d slots)  counted %s") -- status text after a guild name | ~60 chars | guild bank capacity
ZO_CreateStringId("FURYSGUILDTOOLSET_SPACE_NOT_COUNTED_YET_OPEN_ITS", "space not counted yet: open its guild bank once") -- status text in the Bank tab | ~50 chars | guild bank capacity
ZO_CreateStringId("FURYSGUILDTOOLSET_OF_COUNTED", "%s (%d of %d, counted %s)") -- status text in the Bank tab | ~50 chars | guild bank capacity
ZO_CreateStringId("FURYSGUILDTOOLSET_FULL_NEARLY_FULL", "|cFF6666%d%% full, nearly full|r") -- status text in the Bank tab, %d percent | short | guild bank capacity
ZO_CreateStringId("FURYSGUILDTOOLSET_FULL", "% full") -- fragment: joined as number .. X | short | guild bank capacity
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_BANK_SPACE", "Guild bank space:") -- chat line | no limit | guild bank capacity
ZO_CreateStringId("FURYSGUILDTOOLSET_ALERT_AT", "  %s (alert at %d%%): %s") -- chat line | no limit (indented) | guild bank capacity
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_SPACE", "Bank space") -- name of a settings box and walkthrough step | one line, ~40 chars | guild bank capacity
ZO_CreateStringId("FURYSGUILDTOOLSET_ALERT_WHEN_A_GUILD_BANK_IS", "Alert when a guild bank is nearly full") -- settings checkbox label | ~45 chars, wraps | guild bank capacity
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GAME_ONLY_SHOWS_GUILD_BANK", "The game only shows guild bank slots while the bank is open, so the count is taken each time you open a guild bank. Between visits the Bank tab shows the last count and how long ago it was taken. How full counts as nearly full is set for each guild in its own box on the Guild rules page.") -- settings description | long, wraps | guild bank capacity
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_PAGE_WHERE_2", "Opens the Guild rules page, where each guild's \"nearly full\" level is set.") -- settings button tooltip (opens Guild rules) | long, wraps | guild bank capacity
ZO_CreateStringId("FURYSGUILDTOOLSET_ALERT_WHEN_THE_BANK_IS_THIS", "Alert when the bank is this full (%)") -- settings slider label | ~45 chars, wraps | guild bank capacity
ZO_CreateStringId("FURYSGUILDTOOLSET_UNMARK_GUILD_BANK_JUNK", "Unmark guild bank junk") -- right-click menu item on a guild bank item | ~35 chars | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_MARK_AS_GUILD_BANK_JUNK", "Mark as guild bank junk") -- right-click menu item on a guild bank item | ~35 chars | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_MARKED_AS_GUILD_BANK_JUNK_EVERY", "%s marked as guild bank junk. Every item with this name goes with the Clear guild bank junk button.") -- chat line | no limit | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_NO_LONGER_GUILD_BANK_JUNK", "%s is no longer guild bank junk.") -- chat line | no limit | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_BANK_CLOSED", "the guild bank closed") -- fragment: stop reason in Restack stopped (X) | chat and window title | guild bank restack and junk
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_SWITCHED_TO_ANOTHER_GUILD_S", "you switched to another guild's bank") -- fragment: stop reason in Restack stopped (X) | chat and window title | guild bank restack and junk
ZO_CreateStringId("FURYSGUILDTOOLSET_STOPPING", "Stopping") -- key strip button at the bottom of the guild bank | ~30 chars | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_STOP_CLEARING_JUNK_OF", "Stop clearing junk (%d of %d)") -- key strip button at the bottom of the guild bank, %d of %d | ~30 chars | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEAR_GUILD_BANK_JUNK", "Clear guild bank junk (%s)") -- key strip button at the bottom of the guild bank, %s is N stacks | ~35 chars | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_STACK", "stack") -- fragment: singular word after a count, %d %s | one word | guild bank item stacks
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS", "stacks") -- fragment: plural word after a count, %d %s | one word | guild bank item stacks
ZO_CreateStringId("FURYSGUILDTOOLSET_A_RESTACK_IS_RUNNING", "A restack is running") -- alert title | one line | guild bank junk clearing, restacking
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEAR_THE_JUNK_ONCE_THE_RESTACK", "Clear the junk once the restack is done.") -- alert text | wraps | guild bank junk clearing, restacking
ZO_CreateStringId("FURYSGUILDTOOLSET_MAKE_ROOM_IN_YOUR_BAG", "Make room in your bag") -- alert title (center screen) | one line, ~30 chars | guild bank restack and junk, bag space
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEARING_JUNK_NEEDS_FREE_BAG_SLOTS", "Clearing junk needs %d free bag slots.") -- alert text | wraps | guild bank junk clearing, inventory space
ZO_CreateStringId("FURYSGUILDTOOLSET_AND_MORE_3", "and more") -- fragment: last entry in a list of item names | short | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_DECONSTRUCT_THEY_WAIT_IN_YOUR", "%s to deconstruct: they wait in your bag for your next crafting station.") -- line in the confirm dialog, %s is N stacks | wraps | guild bank junk clearing, deconstruction (crafting)
ZO_CreateStringId("FURYSGUILDTOOLSET_MARKED_AS_JUNK_IN_YOUR_BAG", "%s marked as junk in your bag, to sell at any merchant.") -- line in the confirm dialog, %s is N stacks | wraps | guild bank junk clearing, merchants
ZO_CreateStringId("FURYSGUILDTOOLSET_DESTROYED_FOR_GOOD", "|cFFC857%s destroyed for good: %s.|r") -- line in the confirm dialog, %s is N stacks, then item names | wraps | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_OF_MARKED_JUNK_COME_OUT_OF", "%s of marked junk come out of the bank:\n\n%s\n\nEach stack shows in guild history as a withdrawal by you. Items you carry are never touched.") -- confirm dialog text, %s is N stacks, then a list | wraps | guild bank junk clearing, guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEAR_JUNK_OUT_OF_THE_GUILD", "Clear junk out of the %s guild bank?") -- confirm dialog title, %s is the guild name | one line | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEAR_JUNK", "Clear junk") -- confirm dialog OK button | ~16 chars | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_BAG_NEEDS_FREE_SLOTS", "your bag needs %d free slots") -- fragment: stop reason in Restack stopped (X) | no hard limit | guild bank restack and junk, bag space
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GAME_DIDN_T_ANSWER", "the game didn't answer") -- fragment: stop reason inside a chat line | short | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_X_LEFT_THE_BANK_BUT_DIDN", "%d x %s left the bank but didn't show up in your bag or craft bag (someone else may have taken it)") -- fragment: stop reason in chat, %d x item name | no limit | guild bank restack and junk
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_STOPPED_IT", "you stopped it") -- fragment: stop reason in Restack stopped (X) | short | guild bank restack and junk
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_DECONSTRUCT_AT_YOUR_NEXT_CRAFTING", "%s to deconstruct at your next crafting station") -- fragment: summary part, %s is N stacks, comma list | short | guild bank junk clearing, deconstruction (crafting)
ZO_CreateStringId("FURYSGUILDTOOLSET_MARKED_AS_JUNK_TO_SELL", "%s marked as junk to sell") -- fragment: summary part, %s is N stacks, joined with commas | short | guild bank junk clearing, merchants
ZO_CreateStringId("FURYSGUILDTOOLSET_DESTROYED", "%s destroyed") -- fragment: summary part, %s is N stacks, joined with commas | short | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTHING_WAS_TAKEN_OUT", "Nothing was taken out.") -- summary text | short | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_LEFT_IN_YOUR_BAG_IT_JOINED", "|cFFC857Left in your bag (it joined a stack of yours and couldn't be split off): %s. Deal with it by hand.|r") -- chat line | no limit | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEARING_GUILD_BANK_JUNK_IN_STOPPED", "Clearing guild bank junk in %s stopped (%s). %s") -- chat line | no limit | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_BANK_JUNK_CLEARED_OUT_OF", "Guild bank junk cleared out of %s. %s") -- chat line | no limit | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEARING_JUNK_STOPPED", "Clearing junk stopped") -- alert title | one line | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_BANK_JUNK_CLEARED", "Guild bank junk cleared") -- alert title | one line | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEARING_GUILD_BANK_JUNK_STOPPED", "Clearing guild bank junk stopped: %s. %s") -- chat line | no limit | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_STILL_IN_YOUR_BAG_FROM_THE", "|cFFC857Still in your bag from the %s guild bank: %d x %s.|r") -- chat line | no limit | guild bank junk, inventory
ZO_CreateStringId("FURYSGUILDTOOLSET_DECONSTRUCT_GUILD_BANK_JUNK", "Deconstruct guild bank junk (%d)") -- key strip button at a crafting station, %d count | ~30 chars | guild bank junk clearing, deconstruction (crafting)
ZO_CreateStringId("FURYSGUILDTOOLSET_DECONSTRUCT_GUILD_BANK_JUNK_2", "Deconstruct guild bank junk?") -- confirm dialog title | one line | guild bank junk clearing, deconstruction (crafting)
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_TOOK_OUT_OF_A_GUILD", "%s you took out of a guild bank as junk will be deconstructed here.") -- confirm dialog text, %s is N items | wraps | guild bank junk clearing, deconstruction (crafting)
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEM", "item") -- fragment: singular word after a count, %d %s | one word | guild bank items
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS", "items") -- fragment: plural word after a count, %d %s | one word | guild bank items
ZO_CreateStringId("FURYSGUILDTOOLSET_DECONSTRUCT", "Deconstruct") -- confirm dialog OK button | ~16 chars | guild bank junk clearing, deconstruction (crafting)
ZO_CreateStringId("FURYSGUILDTOOLSET_RIGHT_CLICK_AN_ITEM_IN_A", "Right-click an item in a guild bank and pick Mark as guild bank junk. A Clear guild bank junk button then shows on the key strip at the bottom of that guild bank. It takes every marked stack out and: items that can be deconstructed wait in your bag, and a Deconstruct guild bank junk button shows at your next crafting station; items a merchant buys are marked as junk in your bag; anything else is destroyed. A mark is for the item's name: every item called the same counts (any trait, weight or quality), also ones put in later. Each stack taken out shows in guild history as a withdrawal by you. Needs permission to withdraw from that guild bank and 2 free bag slots.") -- settings description | long, wraps | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_IT_DOES", "What it does") -- settings header | one line, ~40 chars | guild bank restack and junk
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_BANK_JUNK", "Guild bank junk") -- name of a settings box and walkthrough feature | one line, ~40 chars | guild bank junk items
ZO_CreateStringId("FURYSGUILDTOOLSET_ADDS_MARK_AS_GUILD_BANK_JUNK", "Adds Mark as guild bank junk to the right-click menu of guild bank items, and the Clear guild bank junk button at the guild bank. You can also give both buttons a key in Controls > Fury's Addons > Fury's Guild Toolset.") -- settings tooltip | long, wraps | guild bank junk clearing, keybinds
ZO_CreateStringId("FURYSGUILDTOOLSET_ASK_BEFORE_STARTING", "Ask before starting") -- settings checkbox label | ~45 chars | guild bank restack and junk
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOWS_HOW_MANY_STACKS_WILL_BE", "Shows how many stacks will be deconstructed, marked as junk or destroyed, and asks first. Also asks before deconstructing at a crafting station.") -- settings tooltip | long, wraps | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_UNMARK_ALL", "Unmark all") -- settings button, full width | ~30 chars, gets cut off | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_FORGETS_EVERY_ITEM_MARKED_AS_GUILD", "Forgets every item marked as guild bank junk (%s marked now). Nothing in any bank or bag changes.") -- settings button tooltip, %s is N items | long, wraps | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_UNMARK_ALL_GUILD_BANK_JUNK", "Unmark all guild bank junk?") -- confirm dialog title | one line | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_MARKED_AS_GUILD_BANK_JUNK_WILL", "%s marked as guild bank junk will be forgotten. Nothing in any bank or bag changes.") -- confirm dialog text, %s is N items | wraps | guild bank junk clearing
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEM_TAKEN", "Item taken") -- cell in the What column of the bank report (width 190 px) | ~24 chars | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEM_DEPOSITED", "Item deposited") -- cell in the What column of the bank report (width 190 px) | ~24 chars | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_TAKEN", "Gold taken") -- cell in the What column of the bank report (width 190 px) | ~24 chars | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_DEPOSITED", "Gold deposited") -- cell in the What column of the bank report (width 190 px) | ~24 chars | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_JOINED", "Joined") -- History log event type label (list cell and filter) | tight, ~20 chars | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_APPLICATION_ACCEPTED", "Application accepted") -- cell in the What column of the bank report (width 190 px) | ~24 chars | guild bank report, guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_LEFT_2", "Left") -- History log event type label (list cell and filter) | tight, ~20 chars | guild roster, member left the guild
ZO_CreateStringId("FURYSGUILDTOOLSET_KICKED", "Kicked") -- History log event type label (list cell and filter) | tight, ~20 chars | guild roster, member removed
ZO_CreateStringId("FURYSGUILDTOOLSET_PROMOTED", "Promoted") -- History log event type label (list cell and filter) | tight, ~20 chars | guild roster, rank change
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTED", "Demoted") -- History log event type label (list cell and filter) | tight, ~20 chars | guild roster, rank change
ZO_CreateStringId("FURYSGUILDTOOLSET_OFF_THE_BLACKLIST", "Off the blacklist") -- cell in the What column of the bank report (width 190 px) | ~24 chars | guild bank report, guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_SINCE_THEY_JOINED", "Since they joined") -- time range drop-down choice | ~20 chars | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_LAST_7_DAYS", "Last 7 days") -- time range drop-down choice | ~20 chars | guild bank report, History tab
ZO_CreateStringId("FURYSGUILDTOOLSET_LAST_30_DAYS", "Last 30 days") -- time range drop-down choice | ~20 chars | guild bank report, History tab
ZO_CreateStringId("FURYSGUILDTOOLSET_LAST_90_DAYS", "Last 90 days") -- time range drop-down choice | ~20 chars | guild bank report, History tab
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYTHING_THERE_IS", "Everything there is") -- time range drop-down choice | ~20 chars | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_DATES", "Pick dates...") -- time range drop-down choice, opens a date picker | ~20 chars | guild bank report, History tab
ZO_CreateStringId("FURYSGUILDTOOLSET_LIBHISTOIRE_IS_STILL_STARTING_TRY_AGAIN", "LibHistoire is still starting: try again in a moment.") -- status note in the report window | wraps | guild bank report, LibHistoire
ZO_CreateStringId("FURYSGUILDTOOLSET_LIBHISTOIRE_HAS_NOTHING_SAVED_FOR_THIS", "LibHistoire has nothing saved for this guild yet.") -- status note in the report window | wraps | guild bank report, LibHistoire
ZO_CreateStringId("FURYSGUILDTOOLSET_LIBHISTOIRE_IS_BUSY_CLOSE_AND_OPEN", "LibHistoire is busy: close and open the report again.") -- status note in the report window | wraps | guild bank report, LibHistoire
ZO_CreateStringId("FURYSGUILDTOOLSET_SINCE_THEY_JOINED_TO", "since they joined (%s to %s)") -- report header text: covers ... | one line, wraps | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYTHING_THERE_IS_FROM", "everything there is (from %s)") -- report header text: covers ... | one line, wraps | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYTHING_THERE_IS_2", "everything there is") -- report header text: covers ... | one line, wraps | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_3", "%s to %s") -- report header text: date to date | one line | guild bank report, History tab
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_PUT_BACK", "not put back") -- cell in the Put back column (width 130 px) | ~17 chars | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_PUT_BACK_WHOLE", "put back whole") -- cell in the Put back column (width 130 px) | ~17 chars | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_PUT_BACK_OF", "put back %d of %d") -- cell in the Put back column (width 130 px) | ~17 chars | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD", "Gold") -- column header in a list | tight, ~100-120 px | raffle gold amounts
ZO_CreateStringId("FURYSGUILDTOOLSET_BY_3", "by ") -- fragment: joined as X .. @name in a detail cell | short | guild bank report, guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_BY", "to %s by %s") -- detail cell: to rank by @name | ~40 chars | guild bank report, guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_IN_THE_HISTORY_THERE_IS", "not in the history there is (it goes back to ") -- fragment: joined as X .. date .. ) in the report header | -- | guild bank report, guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_IN_THE_HISTORY_THERE_IS_2", "not in the history there is") -- report header text | short | guild bank report, guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_APPLICATION_ACCEPTED_BY", ", application accepted by ") -- fragment: joined as date .. X .. @name in the report header | -- | guild bank report, guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITED_BY", ", invited by ") -- fragment: joined as date .. X .. @name in the report header | -- | guild bank report, guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_STILL_A_MEMBER", "still a member") -- report header text | short | guild bank report, guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_KICKED_BY", ", kicked by ") -- fragment: joined as date .. X .. @name in the report header | -- | guild bank report, guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_LEFT_ON_THEIR_OWN", ", left on their own") -- fragment: joined as date .. X in the report header | -- | guild bank report, guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_BANK_REPORT", "**Guild bank report: %s**") -- Discord export headline, %s is the guild | no limit | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBER_2", "Member: ") -- fragment: Discord export, joined as X .. @name | -- | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_JOINED_2", "joined ") -- fragment: Discord export X .. date; also X .. guild name in Recruit list | -- | guild bank report, guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_KICKED_2", "kicked ") -- fragment: Discord export, joined as X .. date | -- | guild bank report, guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_LEFT_3", "left ") -- fragment: Discord export, joined as X .. date | -- | guild bank report, guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS_ITEMS", "%d stacks (%s items)") -- fragment: Discord export, item amounts | -- | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_2", " gold") -- fragment: Discord export, joined as number .. X | -- | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_BETWEEN_AND_ON", " between %s and %s on %s") -- fragment: Discord export, appended after what was taken | -- | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_BETWEEN_AND", " between %s and %s") -- fragment: Discord export, appended after what was taken | -- | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTHING", "nothing") -- fragment: Discord export, after put back | -- | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_OF_ITEMS", "%s of %s items") -- fragment: Discord export, after put back | -- | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_TOOK", "Took ") -- fragment: Discord export, joined as X .. list .. and .. time .. put back .. | -- | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_AND", " and ") -- separator joining names in a sentence | n/a | raffles, bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_PUT_BACK", ". Put back: ") -- fragment: Took .. items .. when .. X .. amount, one report line | no limit | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_TOOK_NOTHING_FROM_THE_BANK_IN", "Took nothing from the bank in this period.") -- report text line, no subject (member named above) | no limit | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_DEPOSITED_STACKS_ITEMS_GOLD", "Deposited: %d stacks (%s items), %s gold.") -- report text line | no limit | guild bank deposits
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_3", "Gold\t") -- fragment: X .. gold amount, tab separated row in Discord text | no limit | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_PUT_BACK_2", " put back)") -- fragment: (N .. X after item count, Discord row | no limit | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEM_COUNT", "Item\tCount") -- tab separated header row in Discord code block | no limit | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEM_OR_DETAIL", "Item or detail") -- column header in bank report list | flexible width | guild bank events
ZO_CreateStringId("FURYSGUILDTOOLSET_COUNT", "Count") -- column header in bank report list | ~130 px | guild bank events
ZO_CreateStringId("FURYSGUILDTOOLSET_PUT_BACK_3", "Put back") -- column header and summary box title | 90-200 px, tight in History tab (90 px) | guild bank returns
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEM_2", "Item") -- column header in bank report and History lists | wide, 290 px | guild bank items
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS_2", "Stacks") -- column header | tight, 64-110 px | guild bank stacks
ZO_CreateStringId("FURYSGUILDTOOLSET_TAKEN", "Taken") -- column header in bank report and History lists | 90-130 px | guild bank withdrawals
ZO_CreateStringId("FURYSGUILDTOOLSET_KEPT", "Kept") -- column header (taken minus put back) | 90-130 px | guild bank withdrawals
ZO_CreateStringId("FURYSGUILDTOOLSET_CLOSES_THE_REPORT", "Closes the report.") -- hover tip on X and Close buttons | no limit | bank report window
ZO_CreateStringId("FURYSGUILDTOOLSET_COVERS", "Covers") -- button label in bank report footer, opens period menu | 210 px, Fury button | report time period
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_PERIOD_THE_REPORT_COVERS_IT", "What period the report covers. It starts with \"since they joined\".") -- hover tip on Covers button | no limit | report time period
ZO_CreateStringId("FURYSGUILDTOOLSET_VIEW", "View") -- button label in bank report footer, opens view menu | 170 px, Fury button | report layout
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERY_EVENT_ONE_BY_ONE_OR", "Every event one by one, or the items they took added up by item.") -- hover tip on View button | no limit | report layout
ZO_CreateStringId("FURYSGUILDTOOLSET_THEY_HAVE_HISTORY_IN_MORE_THAN", "They have history in more than one of your guilds: pick which one this report is about.") -- hover tip on Guild button in bank report | no limit | guild choice
ZO_CreateStringId("FURYSGUILDTOOLSET_CLOSE", "Close") -- button in restack summary and raffle draw window (LibFury) | tight, ~10 chars, font shrinks | generic close
ZO_CreateStringId("FURYSGUILDTOOLSET_KICK_OR_BLACKLIST", "Kick or blacklist...") -- button label in bank report footer, opens menu | 190 px, Fury button | kick or guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_KICK_THEM_OR_ADD_THEM_TO", "Kick them, or add them to this guild's blacklist. A window asks first; nothing happens from this button alone.") -- hover tip on Kick or blacklist button | no limit | kick or guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_COPY_FOR_DISCORD", "Copy for Discord") -- button label (180 px) and right-click menu entry | ~20 chars | Discord export
ZO_CreateStringId("FURYSGUILDTOOLSET_A_SHORT_POST_FOR_DISCORD_THE", "A short post for Discord: the items added up, and times as Discord time codes, so every reader sees their own time. Under Discord's 2,000 characters; a longer one comes in parts.") -- hover tip on Copy for Discord button | no limit | Discord export
ZO_CreateStringId("FURYSGUILDTOOLSET_COPY_REPORT", "Copy report") -- button label in bank report footer | ~150 px, Fury button | text export
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_WHOLE_REPORT_AS_TEXT_FOR", "The whole report as text for a ZOS ticket, another guild leader or a spreadsheet: every event with your time and UTC, columns split by tabs.") -- hover tip on Copy report button | no limit | text export
ZO_CreateStringId("FURYSGUILDTOOLSET_TIME_2", "Time (") -- fragment: column header X .. time zone .. ) | 190 px | guild bank events
ZO_CreateStringId("FURYSGUILDTOOLSET_TAKEN_IN_STACKS_PUT_BACK_KEPT", "%s\nTaken: %s in %d stacks\nPut back: %s\nKept: %s") -- hover tip on an item row, 4 lines | no limit | guild bank items
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_TIME_UTC", "%s: %s\n%s\nYour time %s, UTC %s") -- hover tip on an event row, 3 lines | no limit | guild bank events
ZO_CreateStringId("FURYSGUILDTOOLSET_COUNT_2", "Count: ") -- fragment: X .. number inside an event row tip | no limit | guild bank events
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTHING_IN_THIS_PERIOD", "Nothing in this period.") -- status line under the list | one line, ~90 chars | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_ROWS_TO_OF_SCROLL_THE_LIST", "Rows %d to %d of %d. Scroll the list with the mouse wheel; hover a row for more.") -- status line under the list | one line, ~110 chars | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_FROM_THE_HISTORY_LOG", "From the History log.") -- status line suffix, data source | short | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_FROM_LIBHISTOIRE_THE_HISTORY_LOG_IS", "From LibHistoire (the History log is off).") -- status line suffix, data source | short | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_READING_LIBHISTOIRE", "Reading LibHistoire...") -- status line while loading | short | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_REPORT", "Bank report: ") -- fragment: window title X .. @name .. in .. guild | one line | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_THE_GUILD", " (%s in the guild)") -- fragment: appended after the left date, %s = time span | short | guild membership
ZO_CreateStringId("FURYSGUILDTOOLSET_RANK_2", "  (rank: ") -- fragment: @name .. X .. rank name .. ) | short | guild rank
ZO_CreateStringId("FURYSGUILDTOOLSET_TIMES", "Times") -- fact label before a colon in report header | short | time zones
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_TIME", "your time (") -- fragment: Times: X .. zone .. ); Copy report adds UTC | one line | time zones
ZO_CreateStringId("FURYSGUILDTOOLSET_COPY_REPORT_ADDS_UTC", "); Copy report adds UTC") -- fragment: closes your time ( zone, then names the Copy report button | one line | time zones
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS_TAKEN", "Items taken") -- column header (110 px, History and Trader tabs) and summary box title | ~12 chars | guild bank withdrawals
ZO_CreateStringId("FURYSGUILDTOOLSET_STACK_2", " stack") -- fragment: number .. X (singular) | short | guild bank stacks
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS_3", " stacks") -- fragment: number .. X (plural) | short | guild bank stacks
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS_2", " items") -- fragment: number .. X | short | guild bank items
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTHING_2", "Nothing") -- summary box value when nothing was put back | short | guild bank returns
ZO_CreateStringId("FURYSGUILDTOOLSET_WHOLE_PARTLY", "%d %s (%d whole, %d partly)") -- summary box line: count, stack word, whole, partly | ~35 chars | guild bank returns
ZO_CreateStringId("FURYSGUILDTOOLSET_WITHDRAWAL", " withdrawal") -- fragment: number .. X (singular) | short | gold withdrawals
ZO_CreateStringId("FURYSGUILDTOOLSET_WITHDRAWALS", " withdrawals") -- fragment: number .. X (plural) | short | gold withdrawals
ZO_CreateStringId("FURYSGUILDTOOLSET_DEPOSITED", "Deposited") -- summary box title | short, ~12 chars | guild bank deposits
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS_3", " items, ") -- fragment: number .. X .. next amount | short | guild bank deposits
ZO_CreateStringId("FURYSGUILDTOOLSET_ALL_TAKEN_BETWEEN_AND", "All taken between %s and %s (%s).") -- report span line: first date, last date, duration | wraps | guild bank withdrawals
ZO_CreateStringId("FURYSGUILDTOOLSET_LATER", " %s %s later.") -- fragment: appended to span line: Kicked or Left the guild .. duration .. X | wraps | guild membership
ZO_CreateStringId("FURYSGUILDTOOLSET_LEFT_THE_GUILD", "Left the guild") -- fragment: first %s of the later line, event name | short | guild membership
ZO_CreateStringId("FURYSGUILDTOOLSET_THEY_TOOK_NOTHING_FROM_THE_BANK", "They took nothing from the bank in this period.") -- report span line | wraps | guild bank withdrawals
ZO_CreateStringId("FURYSGUILDTOOLSET_COVERS_SINCE_THEY_JOINED", "Covers: since they joined") -- button label (Covers button) | 210 px, Fury button | report time period
ZO_CreateStringId("FURYSGUILDTOOLSET_COVERS_2", "Covers: ") -- fragment: button label X .. period name in lower case | 210 px | report time period
ZO_CreateStringId("FURYSGUILDTOOLSET_COVERS_YOUR_DATES", "Covers: your dates") -- button label (Covers button, custom dates) | 210 px, Fury button | report time period
ZO_CreateStringId("FURYSGUILDTOOLSET_VIEW_BY_ITEM", "View: by item") -- button label (View button) | 170 px, Fury button | report layout
ZO_CreateStringId("FURYSGUILDTOOLSET_VIEW_EVERY_EVENT", "View: every event") -- button label (View button) | 170 px, Fury button | report layout
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLIST_2", "Blacklist...") -- button label for a member who left | 190 px, Fury button | guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_REPORT_FROM", "Bank report: from") -- date picker window title | one line | report time period
ZO_CreateStringId("FURYSGUILDTOOLSET_FROM", "From") -- date picker field label | short, ~10 chars | report time period
ZO_CreateStringId("FURYSGUILDTOOLSET_THAT_S_IN_THE_FUTURE_PICK", "That's in the future. Pick an earlier start.") -- date picker error line | wraps | report time period
ZO_CreateStringId("FURYSGUILDTOOLSET_NEXT", "Next") -- date picker OK button | short, ~12 chars | report time period
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_REPORT_STARTS_HERE_NEXT_YOU", "The report starts here. Next you pick where it ends.") -- hover tip on Next button | no limit | report time period
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_REPORT_UNTIL", "Bank report: until") -- date picker window title | one line | report time period
ZO_CreateStringId("FURYSGUILDTOOLSET_UNTIL", "Until") -- date picker field label | short, ~10 chars | report time period
ZO_CreateStringId("FURYSGUILDTOOLSET_THAT_S_BEFORE_THE_START_YOU", "That's before the start you picked. Pick a later time.") -- date picker error line | wraps | report time period
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOW_2", "Show") -- date picker OK button | short, ~12 chars | report time period
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOWS_WHAT_THEY_DID_BETWEEN_THE", "Shows what they did between the two times you picked (your local time).") -- hover tip on Show button | no limit | report time period
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERY_EVENT", "Every event") -- drop-down menu entry (View) | ~30 chars | report layout
ZO_CreateStringId("FURYSGUILDTOOLSET_BY_ITEM_WHAT_THEY_TOOK_ADDED", "By item (what they took, added up)") -- drop-down menu entry (View) | ~40 chars | report layout
ZO_CreateStringId("FURYSGUILDTOOLSET_STEALTH_MODE_HIDES_GOLD_AMOUNTS_SO", "Stealth mode hides gold amounts, so the report can't be copied. Turn Stealth mode off first.") -- chat line | no limit | Stealth mode
ZO_CreateStringId("FURYSGUILDTOOLSET_COPY_REPORT_2", "Copy report: ") -- fragment: copy window title X .. @name | one line | text export
ZO_CreateStringId("FURYSGUILDTOOLSET_FOR_A_ZOS_TICKET_ANOTHER_GUILD", "For a ZOS ticket, another guild leader or a spreadsheet. The | marks are only on screen: press Select all, then Ctrl+C, and it is copied with tabs, so the columns stay apart.") -- hint text in copy window | wraps | text export
ZO_CreateStringId("FURYSGUILDTOOLSET_COPY_FOR_DISCORD_2", "Copy for Discord: ") -- fragment: copy window title X .. @name | one line | Discord export
ZO_CreateStringId("FURYSGUILDTOOLSET_ONE_PART_IS_ONE_DISCORD_MESSAGE", "One part is one Discord message (under 2,000 characters). The <t:...> codes show as dates and times in each reader's own time zone. The | marks are only on screen: Select all, then Ctrl+C copies tabs.") -- hint text in copy window | wraps | Discord export
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_REPORT_TYPE_AN_NAME_FOR", "Bank report: type an @name, for example /fgt report @Someone") -- chat line | no limit | slash command help
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_REPORT_NO_GUILD_IS_TICKED", "Bank report: no guild is ticked under Guild Toolset settings > 1. Guilds to get alerts from, so there is no history to read.") -- chat line | no limit | settings, alert guilds
ZO_CreateStringId("FURYSGUILDTOOLSET_THIS_GUILD_ISN_T_TICKED_UNDER", "This guild isn't ticked under Guild Toolset settings > 1. Guilds to get alerts from, so its history isn't read.") -- note line in bank report window | wraps | settings, alert guilds
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_REPORT_FOR", "Bank report for ") -- fragment: right-click menu entry X .. @name | ~35 chars | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYTHING_THEY_TOOK_FROM_AND_PUT", "Everything they took from and put in the guild bank, with when they joined and left, in one window you can copy for a ZOS ticket, another guild leader or Discord.") -- hover tip on that menu entry | no limit | guild bank report
ZO_CreateStringId("FURYSGUILDTOOLSET_OK", "|c5EE6A0OK|r") -- cell in Level column, colored | very tight, 70 px, cut with ... | bank alert level
ZO_CreateStringId("FURYSGUILDTOOLSET_WARN", "|cFFC857WARN|r") -- cell in Level column (70 px, cut with ...) and chat line | ~7 caps | bank alert level
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTE", "|cFFA45CDEMOTE|r") -- cell in Level column (70 px, cut with ...) and chat line | ~7-9 caps | bank alert level
ZO_CreateStringId("FURYSGUILDTOOLSET_KICK", "|cFF6B86KICK|r") -- cell in Level column (70 px, cut with ...) and chat line | ~7-8 caps | bank alert level
ZO_CreateStringId("FURYSGUILDTOOLSET_OPEN", "|cECEAF8open|r") -- cell in State column, colored | ~120+ px | bank alert state
ZO_CreateStringId("FURYSGUILDTOOLSET_WARNED", "|c5EE6A0warned|r") -- cell in State column, colored | ~120+ px | bank alert state
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTED_2", "|c5EE6A0demoted|r") -- cell in State column, colored | ~120+ px | bank alert state
ZO_CreateStringId("FURYSGUILDTOOLSET_KICKED_3", "|c5EE6A0kicked|r") -- cell in State column, colored | ~120+ px | bank alert state
ZO_CreateStringId("FURYSGUILDTOOLSET_RANK_SET", "|c5EE6A0rank set|r") -- cell in State column, colored | ~120+ px | bank alert state
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLISTED_2", "|c5EE6A0blacklisted|r") -- cell in State column, colored | ~120+ px | bank alert state
ZO_CreateStringId("FURYSGUILDTOOLSET_DISMISSED", "|c8A86B0dismissed|r") -- cell in State column, colored | ~120+ px | bank alert state
ZO_CreateStringId("FURYSGUILDTOOLSET_UNDER_LIMITS_AFTER_RETURNS", "|c5EE6A0under limits after returns|r") -- cell in State column, colored | ~120+ px, may be cut | bank alert state
ZO_CreateStringId("FURYSGUILDTOOLSET_HI_ON_YOU_WITHDREW_FROM_THE", "Hi <<1>>, on <<5>> you withdrew <<2>> from the <<3>> guild bank.\n\n<<6>>") -- default warning whisper or mail text, editable in settings | 700 chars mail max | bank warning
ZO_CreateStringId("FURYSGUILDTOOLSET_HI_ON_YOU_WITHDREW_FROM_THE_2", "Hi <<1>>, on <<5>> you withdrew <<2>> from the <<3>> guild bank.\n\n<<6>>\n\nYou have been demoted until you contact the Guild Leader or one of the officers to discuss this.") -- default demotion mail text, editable in settings | 700 chars mail max | bank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_WITHDREW_FROM_FGT_BANK_TO_REVIEW", "<<1>> <<2>> withdrew <<3>> from <<4>> <<5>>. /fgt bank to review.") -- alert line: <<1>> prefix, <<2>> @name, <<3>> amount (N_STACKS/N_ITEMS), <<4>> guild, <<5>> period (ON_DATE or IN_HOURS) | no limit | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_ESCALATED", "Escalated:") -- fragment: prefix of the alert line | short | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_ALERT", "Bank alert:") -- fragment: prefix of the alert line | short | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_X_PUT_BACK_WHOLE_AFTER", "|c5EE6A0%dx %s put back whole after %s|r") -- tip line: count, item, time span | no limit | guild bank returns
ZO_CreateStringId("FURYSGUILDTOOLSET_OF_X_PUT_BACK_USED_OR", "|cFFC857%d of %dx %s put back, %d used or kept|r") -- tip line: returned, taken, item, used | no limit | guild bank returns
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_NOTE_ADDED_2", "  Guild note: added \"%s\"") -- chat line, indented | no limit | guild member note
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_NOTE_NOT_ADDED_THE_NOTE", "  Guild note: not added (%s). The Note button on /fgt bank tries again.") -- chat line, indented | no limit | guild member note
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_BANK_NEW_SINCE_YOUR_LAST", "Guild bank: <<1>> new <<1[alert/alerts]>> since your last login.") -- center screen alert at login | one line | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_TOOK_FROM", "%s %s took %s from %s") -- chat line: level, @name, amount, guild | no limit | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_AND_MORE_TYPE_FGT_BANK_TO", "...and %d more. Type /fgt bank to see them all.") -- chat line | no limit | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_BANK_YOU_HAVEN_T_LOOKED", "Guild bank: %d %s you haven't looked at yet. Type /fgt bank.") -- chat line: count, Alarm or Alarme | no limit | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_ALERTS_EACH_GUILD_HAS_ITS", "Bank alerts (each guild has its own limits):") -- chat line, heading of a status print | no limit | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_IGNORED", " (ignored)") -- fragment: @name count X in a chat list | short | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_IGNORING_TOP_RANKS", "  %s: %s, ignoring top %d ranks%s.") -- chat line: guild, limits text, rank count, optional suffix | no limit | bank limits
ZO_CreateStringId("FURYSGUILDTOOLSET_PLUS_YOUR_NAME_RANK_LISTS", " plus your name/rank lists") -- fragment: last %s of the line above | short | bank limits
ZO_CreateStringId("FURYSGUILDTOOLSET_ALERTS_OFF", "  %s: alerts off.") -- chat line: guild name | no limit | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_WITHDRAWALS_LOGGED_MOST", "    %d withdrawals logged. Most %s: %s") -- chat line: count, period label (PER_DAY or IN_HOURS), top names or NONE | no limit | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTE_THIS_MESSAGE_IS_CHARACTERS_ESO", "Note: this message is %d characters; ESO mail holds %d, so shorten the text in settings.") -- chat line | no limit | warning mail length
ZO_CreateStringId("FURYSGUILDTOOLSET_A_MAIL_EXPLAINING_WHY_WILL_OPEN", "A mail explaining why will open for you to review and send.") -- note in demote confirm dialog | wraps | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_TO", "|c5EE6A0set to ") -- fragment: State cell X .. rank name .. |r | ~120+ px | bank alert state
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTO_DEMOTED_TO", "|c5EE6A0auto-demoted to ") -- fragment: State cell X .. rank name .. |r | ~120+ px | bank alert state
ZO_CreateStringId("FURYSGUILDTOOLSET_SENDING_MAIL", " |cB4B0D8(sending mail...)|r") -- fragment: appended to State cell | short | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_NOT_SENT", " |cFFC857(mail not sent)|r") -- fragment: appended to State cell | short | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_SENT_2", " |cB4B0D8(mail sent)|r") -- fragment: appended to State cell | short | demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_LEFT_4", " |cFF6B86(left)|r") -- fragment: appended to State cell, member left guild | short | bank alert state
ZO_CreateStringId("FURYSGUILDTOOLSET_RANK_WHEN_FLAGGED", "Rank when flagged: ") -- fragment: row tip line X .. rank name | no limit | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_UNKNOWN", "unknown") -- fallback value in chat lines and tooltips | short | general (unknown reason/name)
ZO_CreateStringId("FURYSGUILDTOOLSET_FROM_TO", "From %s to %s") -- row tip line, two dates | no limit | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_AND_MORE_KINDS", "...and %d more kinds") -- row tip line after a cut item list | no limit | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_COUNTED_TOWARD_YOUR_LIMITS", "Counted toward your limits: %s") -- row tip line, amount | no limit | bank limits
ZO_CreateStringId("FURYSGUILDTOOLSET_PUT_BACK_WHOLE_NOT_COUNTED_PARTLY", "Put back: %d whole (not counted), %d partly used (still counted)") -- row tip line | no limit | guild bank returns
ZO_CreateStringId("FURYSGUILDTOOLSET_WARN_BY", "Warn by ") -- fragment: right-click menu entry Warn by .. BY_MAIL or BY_WHISPER | ~25 chars | bank warning
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTE_ASKS_FIRST", "Demote (asks first)") -- right-click menu entry | ~30 chars | guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_RANK", "Set rank") -- right-click menu entry with submenu | ~20 chars | guild rank
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_TO_GUILD_NOTE_AGAIN", "Add to guild note again") -- fragment: menu entry X .. (asks first) | ~40 chars | guild member note
ZO_CreateStringId("FURYSGUILDTOOLSET_ASKS_FIRST", " (asks first)") -- fragment: appended to menu entries and tips | short | confirm dialogs
ZO_CreateStringId("FURYSGUILDTOOLSET_KICK_ASKS_FIRST", "Kick (asks first)") -- right-click menu entry | ~30 chars | guild kick
ZO_CreateStringId("FURYSGUILDTOOLSET_KICK_AND_BLACKLIST_ASKS_FIRST", "Kick and blacklist (asks first)") -- right-click menu entry | ~35 chars | guild kick and blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_THEY_ARE_NOT_IN_THE_GUILD", "They are not in the guild any more, so this only adds them to the blacklist. A window asks first.") -- hover tip on that menu entry | no limit | guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_MARK_SEEN", "Mark seen") -- right-click menu entry | ~25 chars | alert seen state
ZO_CreateStringId("FURYSGUILDTOOLSET_DISMISS_ALERT", "Dismiss alert") -- right-click menu entry | ~25 chars | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVE_FROM_LIST", "Remove from list") -- right-click menu entry | ~25 chars | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_OFF_2", "off") -- value word for a limit set to 0, also in permission tips | short | bank limits
ZO_CreateStringId("FURYSGUILDTOOLSET_WARN_DEMOTE_KICK", "%s %s: warn %s, demote %s, kick %s") -- fragment in chat line: unit, period, three limits | no limit | bank limits
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_YOU_HAVEN_T_SEEN_THIS", "NEW = you haven't seen this alert yet. Leaving the tab marks it seen.") -- hover tip on New column header | no limit | alert seen state
ZO_CreateStringId("FURYSGUILDTOOLSET_WHICH_OF_YOUR_LIMITS_THEY_WENT", "Which of your limits they went over: WARN, DEMOTE or KICK.") -- hover tip on Level column header, names the level words | no limit | bank alert level
ZO_CreateStringId("FURYSGUILDTOOLSET_TOOK_2", "Took") -- column header | 100 px | guild bank withdrawals
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_TAKEN_OR_HOW_MANY_ITEMS", "Gold taken, or how many items were taken.") -- hover tip on Took column header | no limit | guild bank withdrawals
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_MANY_STACKS_WERE_TAKEN", "How many stacks were taken.") -- hover tip on Stacks column header | no limit | guild bank stacks
ZO_CreateStringId("FURYSGUILDTOOLSET_BACK", "Back") -- column header, stacks put back whole | very tight, 56 px | guild bank returns
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS_PUT_BACK_WHOLE_THEY_DON", "Stacks put back whole. They don't count toward your limits.") -- hover tip on Back column header | no limit | guild bank returns
ZO_CreateStringId("FURYSGUILDTOOLSET_PARTLY", "Partly") -- column header, stacks put back partly used | very tight, ~56 px | guild bank returns
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS_PUT_BACK_PARTLY_USED_THEY", "Stacks put back partly used. They still count.") -- hover tip on Partly column header | no limit | guild bank returns
ZO_CreateStringId("FURYSGUILDTOOLSET_LAST", "Last") -- column header, time since last withdrawal | ~60-112 px | guild bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_LONG_AGO_THEY_LAST_TOOK", "How long ago they last took something.") -- hover tip on Last column header | no limit | guild bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_STATE", "State") -- column header (bank alerts, recruit) | 120+ px | bank alert state
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_HAS_BEEN_DONE_ABOUT_IT", "What has been done about it: open, warned, demoted, kicked, dismissed. (left) = no longer in the guild.") -- hover tip on State column header, names the state words | no limit | bank alert state
ZO_CreateStringId("FURYSGUILDTOOLSET_TODAY_TAKEN_PUT_BACK", "Today %d %s taken, %d put back") -- bank tab top line part: count, stack word, count | one line, shared | guild bank withdrawals
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS_PUT_BACK_WHOLE_DON_T", ".  Stacks put back whole don't count. |c5CC2FFNEW|r = not seen yet. Hover a row for details.") -- fragment: closes the bank tab top line | wraps | guild bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_ALERTS", "Bank alerts") -- name of a settings box, referenced in other texts | one line, ~40 chars | guild bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_EACH_GUILD_BANK_HOW_FULL_IT", "Each guild bank: how full it is, today's withdrawals, the last restack, and people who took more than your limits allow.") -- hover tip on the Bank tab | no limit | guild bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_NEW", "Bank (%d new)") -- tab title in the report window | tight, ~12 chars | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_LISTS_MEMBERS_WHO_TOOK_MORE_FROM", "Lists members who took more from a guild bank in one day than your limits allow.") -- About text of the Bank tab | wraps | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_RIGHT_CLICK_AN_ALERT_TO_WARN", "Right-click an alert to warn, demote or kick the member, or to dismiss it. Each one asks first; nothing is automatic unless you turn on auto-demote.") -- About text of the Bank tab | wraps | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS_A_MEMBER_PUTS_BACK_WHOLE", "Stacks a member puts back whole don't count. Limits and who to ignore are set for each guild on the Guild rules settings page.") -- About text of the Bank tab | wraps | bank limits
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_TOP_LINES_SHOW_EACH_GUILD", "The top lines show each guild bank: how full it was when you last opened it (Bank space), stacks taken today and how many came back whole (members you ignore are not counted), and the last restack.") -- About text of the Bank tab | wraps | guild bank space
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_ONE_IS_OVER_YOUR_LIMITS", "No one is over your limits.") -- empty list text in the Bank tab | one line | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_RESCAN_WITH_SETTINGS", "Rescan with settings") -- footer button in the Bank tab, sizes to text | ~25 chars | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_CHECKS_THE_BANK_HISTORY_AGAIN_WITH", "Checks the bank history again with your current limits.") -- hover tip on Rescan button | no limit | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_MARK_ALL_SEEN", "Mark all seen") -- footer button in the Bank tab, sizes to text | ~25 chars | alert seen state
ZO_CreateStringId("FURYSGUILDTOOLSET_TAKES_THE_NEW_TAG_OFF_EVERY", "Takes the NEW tag off every alert without dismissing it. Leaving this tab or closing the window does the same.") -- hover tip on Mark all seen button | no limit | alert seen state
ZO_CreateStringId("FURYSGUILDTOOLSET_DISMISS_ALL_OPEN", "Dismiss all open") -- footer button in the Bank tab, sizes to text | ~25 chars | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_HIDES_EVERY_ALERT_YOU_HAVEN_T", "Hides every alert you haven't dealt with yet (warned, demoted, kicked or dismissed). Asks first.") -- hover tip on Dismiss all open button | no limit | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_DISMISS_ALERTS", "Dismiss alerts") -- confirm dialog title | one line | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_DISMISS_EVERY_BANK_ALERT_YOU_HAVEN", "Dismiss every bank alert you haven't dealt with yet?") -- confirm dialog text | wraps | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEAR_HANDLED", "Clear handled") -- footer button in the Bank tab, sizes to text | ~25 chars | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_DELETES_ALERTS_THAT_ARE_NO_LONGER", "Deletes alerts that are no longer new: warned, demoted, kicked or dismissed.") -- hover tip on Clear handled button | no limit | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_ENABLE_BANK_ALERTS", "Enable bank alerts") -- LAM checkbox label | ~45 chars | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_LIMITS_WHO_TO_IGNORE_MAIL_TEXTS", "Limits, who to ignore, mail texts and auto-demote are set for each guild in its own box on the Guild rules page.") -- LAM description text | wraps | bank limits settings
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_PAGE_WHERE_3", "Opens the Guild rules page, where each guild's bank limits, ignored ranks and names, warning and demotion mails, and auto-demote are set.") -- tooltip on the Guild rules button in LAM | no limit | bank limits settings
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTO_DEMOTE_AT_MOST_PER_SESSION", "Auto-demote at most per session (all guilds)") -- LAM slider label | ~45 chars, wraps | auto-demote safety cap
ZO_CreateStringId("FURYSGUILDTOOLSET_A_SAFETY_CAP_FOR_AUTO_DEMOTE", "A safety cap for auto-demote, counted over all your guilds together.") -- LAM tooltip | no limit | auto-demote safety cap
ZO_CreateStringId("FURYSGUILDTOOLSET_OPEN_THE_REPORT_AT_LOGIN_WHEN", "Open the report at login when there are new alerts") -- LAM checkbox label | ~45 chars, wraps | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_ONE_RANK_DOWN", "One rank down") -- LAM drop-down choice, demote target rank | ~25 chars | guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_COUNT_BY", "Count by") -- LAM drop-down label (Guild rules page) | ~45 chars | bank limits
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS_TAKING_A_STACK_OF_200", "Stacks: taking a stack of 200 recipes counts as 1. Item quantity: it counts as 200. Either way, a stack the member puts back whole doesn't count; a partly used one does.") -- LAM tooltip on Count by | no limit | bank limits
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEM_QUANTITY", "Item quantity") -- LAM drop-down choice | ~30 chars | bank limits
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS_EACH_WITHDRAWAL_1", "Stacks (each withdrawal = 1)") -- LAM drop-down choice | ~30 chars | bank limits
ZO_CreateStringId("FURYSGUILDTOOLSET_COUNT_PER", "Count per") -- LAM drop-down label | ~45 chars | bank limits time window
ZO_CreateStringId("FURYSGUILDTOOLSET_CALENDAR_DAY_EVERYTHING_TAKEN_FROM_MIDNIGHT", "Calendar day: everything taken from midnight to midnight (your PC's clock) counts together, so 5 stacks Saturday night and 5 Sunday morning are 5 each day. Rolling window: everything within the hours below counts together. Click Rescan alerts after changing it.") -- LAM tooltip on Count per | no limit | bank limits time window
ZO_CreateStringId("FURYSGUILDTOOLSET_CALENDAR_DAY", "Calendar day") -- LAM drop-down choice | ~30 chars | bank limits time window
ZO_CreateStringId("FURYSGUILDTOOLSET_ROLLING_WINDOW_HOURS", "Rolling window (hours)") -- LAM drop-down choice and slider label | ~30-45 chars | bank limits time window
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS_WARN_AT_0_NEVER", "Items: warn at (0 = never)") -- LAM slider label | ~45 chars | bank limits
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS_OR_ITEMS_SEE_COUNT_BY", "Stacks (or items, see Count by) a member takes from the guild bank, per day or rolling window, at which you get a warning alert. 0 = never.") -- LAM tooltip | no limit | bank limits
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS_DEMOTE_AT_0_NEVER", "Items: demote at (0 = never)") -- LAM slider label | ~45 chars | bank limits
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS_OR_ITEMS_SEE_COUNT_BY_2", "Stacks (or items, see Count by) a member takes from the guild bank, per day or rolling window, at which the member is flagged for a demotion. 0 = never.") -- LAM tooltip | no limit | bank limits
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS_KICK_AT_0_NEVER", "Items: kick at (0 = never)") -- LAM slider label | ~45 chars | bank limits
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS_OR_ITEMS_SEE_COUNT_BY_3", "Stacks (or items, see Count by) a member takes from the guild bank, per day or rolling window, at which the member is flagged for a kick. 0 = never.") -- LAM tooltip | no limit | bank limits
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_WARN_AT_0_NEVER", "Gold: warn at (0 = never)") -- LAM slider label | ~45 chars | bank limits, gold
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_A_MEMBER_TAKES_FROM_THE", "Gold a member takes from the guild bank, counted per day or rolling window like the items. 0 = never. You can also type a number in the box. All three gold limits at 0 = gold is not watched.") -- settings tooltip | long, wraps | guild bank gold withdrawal limits
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_DEMOTE_AT_0_NEVER", "Gold: demote at (0 = never)") -- settings slider label | ~45 chars, wraps | guild bank gold limits
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_TAKEN_FROM_THE_GUILD_BANK", "Gold taken from the guild bank at which the member is flagged for a demotion. 0 = never. You can also type a number in the box.") -- settings tooltip | long, wraps | guild bank gold limits
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_KICK_AT_0_NEVER", "Gold: kick at (0 = never)") -- settings slider label | ~45 chars, wraps | guild bank gold limits
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_TAKEN_FROM_THE_GUILD_BANK_2", "Gold taken from the guild bank at which the member is flagged for a kick. 0 = never. You can also type a number in the box.") -- settings tooltip | long, wraps | guild bank gold limits
ZO_CreateStringId("FURYSGUILDTOOLSET_IGNORE_THE_TOP_N_RANKS", "Ignore the top N ranks") -- settings slider label | ~45 chars, wraps | guild bank alerts, ranks not watched
ZO_CreateStringId("FURYSGUILDTOOLSET_RANK_1_IS_THE_GUILD_MASTER", "Rank 1 is the Guild Master. 2 ignores the Guild Master and the rank below. See the rank list below.") -- settings tooltip | long, wraps | guild ranks not watched
ZO_CreateStringId("FURYSGUILDTOOLSET_IGNORE_THESE_RANK_NAMES", "Ignore these rank names") -- settings editbox label | ~45 chars, wraps | guild ranks not watched
ZO_CreateStringId("FURYSGUILDTOOLSET_COMMA_SEPARATED_FOR_EXAMPLE_OFFICER_BANKER", "Comma separated, for example: Officer, Banker") -- settings tooltip | long, wraps | guild rank names
ZO_CreateStringId("FURYSGUILDTOOLSET_IGNORE_THESE_NAMES", "Ignore these @names") -- settings editbox label | ~45 chars, wraps | members not watched by bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_COMMA_OR_LINE_SEPARATED_FOR_EXAMPLE", "Comma or line separated, for example: @Banker1, @Crafter2") -- settings tooltip | long, wraps | member @names
ZO_CreateStringId("FURYSGUILDTOOLSET_WARN_BY_2", "Warn by") -- settings dropdown label | ~45 chars, wraps | warning a member about bank withdrawals
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_RIGHT_CLICK_MENU_ON_A", "The right-click menu on a bank alert offers both ways to warn. This one is listed first.") -- settings tooltip | long, wraps | bank alert right-click menu
ZO_CreateStringId("FURYSGUILDTOOLSET_WHISPER_YOU_PRESS_ENTER", "Whisper (you press Enter)") -- dropdown choice | ~30 chars | warning by whisper (chat)
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_YOU_PRESS_SEND", "Mail (you press Send)") -- dropdown choice | ~30 chars | warning by in-game mail
ZO_CreateStringId("FURYSGUILDTOOLSET_WARNING_TEXT", "Warning text") -- settings multiline editbox label | ~45 chars | warning message to a member
ZO_CreateStringId("FURYSGUILDTOOLSET_NAME_AMOUNT_GUILD_HOURS_OF_THE", "<<1>> name, <<2>> amount, <<3>> guild, <<4>> hours of the rolling window, <<5>> date of the withdrawals, <<6>> bank rules") -- settings tooltip | long, wraps | placeholders for the warning text, keep <<n>>
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTION_MAIL_2", "Demotion mail") -- settings multiline editbox label | ~45 chars | mail sent on guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_AFTER_YOU_CONFIRM_DEMOTE_OR", "Opens after you confirm Demote, or Set rank to a lower rank. Same placeholders as the warning.") -- settings tooltip | long, wraps | demotion mail, guild rank change
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_RULES_FOR", "Bank rules (for <<6>>)") -- settings multiline editbox label | ~45 chars | guild bank rules text (placeholder <<6>>)
ZO_CreateStringId("FURYSGUILDTOOLSET_LEAVE_EMPTY_TO_USE_YOUR_CRIER", "Leave empty to use your Crier's \"Guild Bank 101\" message, so the warning always matches what the Crier posts.") -- settings tooltip | long, wraps | bank rules text taken from the Crier (Guild Bank 101 is a message name)
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTE_TO", "Demote to") -- settings dropdown label | ~45 chars, wraps | target guild rank for demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_RANK_DEMOTE_AND_AUTO_DEMOTE", "The rank Demote (and auto-demote) sets. One rank down moves them one step below their current rank.") -- settings tooltip | long, wraps | target guild rank for demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTO_DEMOTE_AT_THE_DEMOTE_THRESHOLD", "Auto-demote at the demote threshold") -- settings checkbox label | ~45 chars, wraps | automatic guild rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTES_AUTOMATICALLY_NO_DIALOG_WHEN_SOMEONE", "Demotes automatically (no dialog) when someone in this guild reaches the demote threshold. Only withdrawals made after you turn this on count, never anyone at or above your rank, and never ignored names or ranks. Off by default. The demotion mail is only sent automatically if you also turn on 'Send the demotion mail automatically'; otherwise the alert gets a Send mail button. Kick and blacklist always need your click.") -- settings tooltip | long, wraps | automatic demotion, kick and blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_SEND_THE_DEMOTION_MAIL_AUTOMATICALLY", "Send the demotion mail automatically") -- settings checkbox label | ~45 chars, wraps | automatic demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_AFTER_AN_AUTO_DEMOTE_THE_DEMOTION", "After an auto-demote, the demotion mail is sent without opening the mail window (waits until you're out of combat). If it fails, the alert gets a Send mail button.") -- settings tooltip | long, wraps | automatic demotion mail
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTE_THE_REASON_IN_THEIR_GUILD", "Note the reason in their guild note") -- settings checkbox label | ~45 chars, wraps | guild member note
ZO_CreateStringId("FURYSGUILDTOOLSET_AFTER_AN_AUTO_DEMOTE_ADDS_ONE", "After an auto-demote, adds one line to the end of their guild note, for example \"Bank Nov 18: took 41 stacks (157 items), put back 0 whole/0 partly. Auto-demoted (limit 15 per day).\" Their note is kept. Skipped if the line is already there or the note would go over the game's 254 characters. Needs the note-editing permission for your rank.") -- settings tooltip | long, wraps | guild member note, 254 char limit
ZO_CreateStringId("FURYSGUILDTOOLSET_WITHDREW_ITEM", "Withdrew item") -- History log event type label (list cell and filter) | tight, ~20 chars | guild bank items
ZO_CreateStringId("FURYSGUILDTOOLSET_DEPOSITED_ITEM", "Deposited item") -- History log event type label (list cell and filter) | tight, ~20 chars | guild bank items
ZO_CreateStringId("FURYSGUILDTOOLSET_WITHDREW_GOLD", "Withdrew gold") -- History log event type label (list cell and filter) | tight, ~20 chars | guild bank gold
ZO_CreateStringId("FURYSGUILDTOOLSET_DEPOSITED_GOLD", "Deposited gold") -- History log event type label (list cell and filter) | tight, ~20 chars | guild bank gold
ZO_CreateStringId("FURYSGUILDTOOLSET_ACCEPTED_APPLICATION", "Accepted application") -- History log event type label (list cell and filter) | tight, ~20 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_DECLINED_APPLICATION", "Declined application") -- History log event type label (list cell and filter) | tight, ~20 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVED_FROM_BLACKLIST", "Removed from blacklist") -- History log event type label (list cell and filter) | tight, ~20 chars | guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_BID_ON_A_TRADER", "Bid on a trader") -- History log event type label (list cell and filter) | tight, ~20 chars | guild trader bidding
ZO_CreateStringId("FURYSGUILDTOOLSET_HIRED_A_TRADER", "Hired a trader") -- History log event type label (list cell and filter) | tight, ~20 chars | guild trader hiring
ZO_CreateStringId("FURYSGUILDTOOLSET_BID_REFUNDED", "Bid refunded") -- History log event type label (list cell and filter) | tight, ~20 chars | guild trader bid refund
ZO_CreateStringId("FURYSGUILDTOOLSET_PAID_FOR_HERALDRY", "Paid for heraldry") -- History log event type label (list cell and filter) | tight, ~20 chars | guild heraldry (guild tabard and banner)
ZO_CreateStringId("FURYSGUILDTOOLSET_SOLD", "Sold") -- History log event type label (list cell and filter) | tight, ~20 chars | guild trader sale
ZO_CreateStringId("FURYSGUILDTOOLSET_UNLOCK", "Unlock") -- History log event type label (list cell and filter) | tight, ~20 chars | guild milestone unlock (guild perks)
ZO_CreateStringId("FURYSGUILDTOOLSET_CUSTOMIZATION", "Customization") -- History log type label and History tab category | tight, ~15 chars | guild customization changes
ZO_CreateStringId("FURYSGUILDTOOLSET_ALLIANCE_WAR", "Alliance War") -- History log type label and History tab category | tight, ~15 chars | Alliance War (PvP, keeps)
ZO_CreateStringId("FURYSGUILDTOOLSET_HISTORY_LOG_OF_OLD_EVENTS_COULD", "History log: %d of %d old events could not be moved to the smaller format. They are still safe in the old log, which stays in your saved file. Please report this in the addon's comments.") -- chat line | no limit | History log saved data migration
ZO_CreateStringId("FURYSGUILDTOOLSET_HISTORY_LOG_NOW_SAVED_IN_THE", "History log: %s %s now saved in the new smaller format, each one checked. The old copy stays in your saved file as a backup for %d days.") -- chat line (%s %s = count + event is/events are) | no limit | History log data migration
ZO_CreateStringId("FURYSGUILDTOOLSET_EVENT_IS", "event is") -- fragment: count .. this .. rest of sentence, singular | short | History log data migration
ZO_CreateStringId("FURYSGUILDTOOLSET_EVENTS_ARE", "events are") -- fragment: count .. this .. rest of sentence, plural | short | History log data migration
ZO_CreateStringId("FURYSGUILDTOOLSET_RETURNED_AFTER", "|c5EE6A0returned after %s|r") -- status text in bank list row (color coded) | tight, ~25 chars | items put back into the guild bank
ZO_CreateStringId("FURYSGUILDTOOLSET_RETURNED_OF", "|cFFC857returned %d of %d|r") -- status text in bank list row (color coded) | tight, ~25 chars | items put back into the guild bank
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_RETURNED", "|cFF6B86not returned|r") -- status text in bank list row (color coded) | tight, ~25 chars | items put back into the guild bank
ZO_CreateStringId("FURYSGUILDTOOLSET_HISTORY_GAP_CHECK_LIBHISTOIRE_SKIPPED_ADDED", "History gap check: %d %s LibHistoire skipped %s added from the game's own guild history.") -- chat line (%d count, %s event/events, %s was/were) | no limit | History log gap repair from LibHistoire
ZO_CreateStringId("FURYSGUILDTOOLSET_WAS", "was") -- fragment: verb after count and noun in a chat line, singular | short | history events, raffle deposits
ZO_CreateStringId("FURYSGUILDTOOLSET_WERE", "were") -- fragment: verb after count and noun in a chat line, plural | short | history events, raffle deposits
ZO_CreateStringId("FURYSGUILDTOOLSET_HISTORY_LOG_AND_EXPORT", "History log and export") -- name of a settings box, referenced in other texts | one line, ~40 chars | guild history log
ZO_CreateStringId("FURYSGUILDTOOLSET_KEEP_A_HISTORY_LOG", "Keep a history log") -- settings checkbox label | ~45 chars, wraps | guild History log
ZO_CreateStringId("FURYSGUILDTOOLSET_KEEP_EVENTS_FOR_DAYS", "Keep events for (days)") -- settings slider label | ~45 chars, wraps | guild History log retention
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_LOG_IS_ALSO_SAVED_IN", "The log is also saved in SavedVariables/FurysGuildToolset.lua after you log out or /reloadui, if you want the raw data. Each event is one line: guild id; event id; time; type; member; target; quantity; item link; gold; rank.") -- settings description | long, wraps | History log saved data format
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVE_OLD_LOG_BACKUP", "Remove old log backup") -- settings button (full width) | ~30 chars, cut off if longer | History log backup
ZO_CreateStringId("FURYSGUILDTOOLSET_VERSION_1_28_0_SAVES_THE", "Version 1.28.0 saves the History log in a smaller format and keeps the old copy in your saved file as a backup for ") -- fragment: tooltip part 1 .. number of days .. part 2 | long, wraps | History log backup
ZO_CreateStringId("FURYSGUILDTOOLSET_DAYS_CLICK_TO_REMOVE_THAT_BACKUP", " days. Click to remove that backup now, so your saved file shrinks at your next logout or /reloadui. The History log itself is not touched. Asks first. Greyed out when there is no backup.") -- fragment: tooltip part 2, starts after the number of days | long, wraps | History log backup
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVE_THE_OLD_LOG_BACKUP", "Remove the old log backup") -- confirm dialog title | one line, ~40 chars | History log backup
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVE_THE_OLD_COPY_OF_THE", "Remove the old copy of the History log for good?\n\nThe log in the new format stays. This can't be undone.") -- confirm dialog text | long, wraps | History log backup
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVES_THE_OLD_COPY_OF_THE", "Removes the old copy of the History log for good. The log in the new format stays.") -- settings button warning | long, wraps | History log backup
ZO_CreateStringId("FURYSGUILDTOOLSET_COUNT_A_DEPOSIT_AS_PUT_BACK", "Count a deposit as put back within (hours)") -- settings slider label | ~45 chars, wraps | guild bank items put back after withdrawal
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN_A_MEMBER_DEPOSITS_THE_SAME", "When a member deposits the same item they withdrew within this time, the withdrawal is marked as put back, whole or partly used. Stacks put back whole don't count toward bank alert limits. After changing this, click Rescan alerts.") -- settings tooltip | long, wraps | guild bank items put back, bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_TANK", "Tank") -- group role name (ROLE_NAME table, list cell) | short | group roles
ZO_CreateStringId("FURYSGUILDTOOLSET_HEALER", "Healer") -- group role name (ROLE_NAME table, list cell) | short | group roles
ZO_CreateStringId("FURYSGUILDTOOLSET_TANK_2", "tank") -- word after a count in ad text (1 tank) | short | open group slots
ZO_CreateStringId("FURYSGUILDTOOLSET_TANKS", "tanks") -- word after a count in ad text (2 tanks) | short | open group slots
ZO_CreateStringId("FURYSGUILDTOOLSET_HEALER_2", "healer") -- word after a count in ad text (1 healer) | short | open group slots
ZO_CreateStringId("FURYSGUILDTOOLSET_HEALERS", "healers") -- word after a count in ad text (2 healers) | short | open group slots
ZO_CreateStringId("FURYSGUILDTOOLSET_HI_NAME_EVENT_IS_FORMING_UP", "Hi {name}, {event} is forming up now. Are you still coming? I can send you an invite.") -- default whisper text, editable in settings ({name} {event} kept) | chat, ~300 chars | event form-up
ZO_CreateStringId("FURYSGUILDTOOLSET_EVENT_IS_STARTING", "{event} is starting") -- default mail subject ({event} kept) | mail subject, ~50 chars | event form-up
ZO_CreateStringId("FURYSGUILDTOOLSET_HI_NAME_YOU_SIGNED_UP_FOR", "Hi {name},\n\nYou signed up for {event} ({time}) and we're forming up now. If you can still make it, log in and whisper {me} for an invite.\n\nThanks!") -- default mail body ({name} {event} {time} {me} kept) | no limit | event form-up
ZO_CreateStringId("FURYSGUILDTOOLSET_SIGN_UP_FOR_EVENT_TIME_CP", "Sign up for {event}, {time}{cp}! Still open: {need}. Type {code} into guild chat or whisper {me}.") -- default guild chat ad ({event} {time} {cp} {need} {code} {me} kept) | chat, 350 max | event sign-up
ZO_CreateStringId("FURYSGUILDTOOLSET_SIGN_UP_FOR_EVENT_TIME_CP_2", "Sign up for {event}, {time}{cp}! Still open: {need}. Sign up in our Discord") -- default guild chat ad ({event} {time} {cp} {need} kept) | chat, 350 max | event sign-up via Discord
ZO_CreateStringId("FURYSGUILDTOOLSET_SIGNED_UP_AS", "Signed up as") -- column header in Events list (guess) | tight, ~190 px | event sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_ROLE_ON_THE_SIGN_UP", "The role on the sign-up sheet (Tank, Healer, DPS, MT, Plar, Standby, Attendees...).") -- column header tooltip | long, wraps | sign-up sheet roles (kept in English, names from the sheet)
ZO_CreateStringId("FURYSGUILDTOOLSET_NAME_ON_SHEET", "Name on sheet") -- column header in Events list | width 190 px, ~22 chars | event sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_NAME_ON_THE_SIGN_UP", "The name on the sign-up sheet: a Discord name, or an @name.") -- column header tooltip | long, wraps | event sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_THEIR_ESO_ACCOUNT_MATCHED_TO_A", "Their ESO @account. Matched to a member of your guilds or friends by name (also when the name is only close and one account fits), written on the sheet as \"Name (@Account)\", or the one you picked with right-click > Set account.") -- column header tooltip | long, wraps | matching sign-ups to ESO accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_THEIR_RANK_IN_YOUR_GUILD_IN", "Their rank in your guild. In several of your guilds: the rank in a guild ticked under Guilds to advertise in (Events settings), else the first one; hover the row for the others. Empty for friends who aren't in your guilds.") -- column header tooltip | long, wraps | guild rank of a sign-up
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_GROUP_ONLINE_IN_ONE_OF", "In group, online (in one of your guilds or on your friends list), or offline and for how long.") -- column header tooltip | long, wraps | online status of a sign-up
ZO_CreateStringId("FURYSGUILDTOOLSET_GROUP_ROLE", "Group role") -- column header in Events list | very tight, 90 px, ~11 chars | group role (tank, healer, DPS)
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_ROLE_THEY_PICKED_IN_THE", "The role they picked in the group (from the group window).") -- column header tooltip | long, wraps | group role
ZO_CreateStringId("FURYSGUILDTOOLSET_THEIR_CHAMPION_POINTS_WHILE_THEY_ARE", "Their champion points, while they are in your group. Red when under the post's CP requirement.") -- column header tooltip | long, wraps | champion points requirement
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_TEXT_IS_EMPTY", "The text is empty.") -- error shown in chat after pasting | no limit | pasted sign-up sheet
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_SIGN_UPS_FOUND_COPY_THE", "No sign-ups found. Copy the whole sheet, down to the last name under the last role. Roles look like \"Tank (1 / 2)\" with names under them, or \"MT: @name\" one per line.") -- error shown in chat after pasting | no limit | pasted sign-up sheet
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_ON_A_CALENDAR", "Pick on a calendar") -- button in the paste box | 210 px, ~26 chars, font shrinks | event date and time picker
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_A_CALENDAR_TO_CLICK_THE", "Opens a calendar to click the day and set the time, in your own time. The date and time you pick are written into the box, where you can still change them.") -- button tooltip | long, wraps | event date and time picker
ZO_CreateStringId("FURYSGUILDTOOLSET_FORGOT_THE_ACCOUNT_FOR", "Forgot the account for %s.") -- chat line | no limit | matching sign-ups to ESO accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_NOW_MATCHED_TO", "%s is now matched to %s%s.") -- chat line (%s name, %s @account, %s note) | no limit | matching sign-ups to ESO accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_GROUP", "|c5EE6A0In group|r") -- status cell in Events list (color coded) | 230 px, ~28 chars | group status of a sign-up
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_GROUP_AS", "|cFFA45CIn group as %s|r") -- status cell in Events list (color coded, %s = group role) | 230 px, ~28 chars | group status
ZO_CreateStringId("FURYSGUILDTOOLSET_DISCONNECTED", " |cB4B0D8(disconnected)|r") -- fragment appended to the status cell | short | group status, player disconnected
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_ACCOUNT_MATCHED_RIGHT_CLICK_TO", "|cB4B0D8No account matched. Right-click to set it.|r") -- status cell in Events list (color coded) | 230 px, wraps in tooltip | matching sign-ups to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_IN_YOUR_GUILDS_OR_FRIENDS", "|cB4B0D8Not in your guilds or friends|r") -- status cell in Events list (color coded) | 230 px, ~28 chars | online status of a sign-up
ZO_CreateStringId("FURYSGUILDTOOLSET_OFFLINE", "|cB4B0D8Offline ") -- fragment: this .. duration .. color end, in the status cell | 230 px | offline status of a sign-up
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLINE_AWAY_NOT_IN_GROUP", "|cFFC857Online (away), not in group|r") -- status cell in Events list (color coded) | 230 px, ~28 chars | online status of a sign-up
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLINE_BUSY_NOT_IN_GROUP", "|cFFC857Online (busy), not in group|r") -- status cell in Events list (color coded) | 230 px, ~28 chars | online status of a sign-up
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLINE_NOT_IN_GROUP", "|cFFC857Online, not in group|r") -- status cell in Events list (color coded) | 230 px, ~28 chars | online status of a sign-up
ZO_CreateStringId("FURYSGUILDTOOLSET_MORE", "%d more") -- part of the {need} list in ads (%d more) | short | open group slots
ZO_CreateStringId("FURYSGUILDTOOLSET_STARTING_NOW", "starting now") -- time to event start, shown in Events header | short | event start time
ZO_CreateStringId("FURYSGUILDTOOLSET_FROM_NOW", " from now") -- fragment suffix after a duration (2h 5m .. this) | short | time until event start
ZO_CreateStringId("FURYSGUILDTOOLSET_STARTED", "started ") -- fragment prefix before a duration (this .. 2h 5m .. ago) | short | time since event start
ZO_CreateStringId("FURYSGUILDTOOLSET_MORE_PEOPLE", "more people") -- fallback for {need} in ads | short | open group slots
ZO_CreateStringId("FURYSGUILDTOOLSET_CP_2", " (CP %d+)") -- fragment appended to {time} in ads ( (CP 600+) ) | short | champion points requirement
ZO_CreateStringId("FURYSGUILDTOOLSET_SIGN_UPS_FROM_A_SIGN_UP", "Sign-ups from a sign-up sheet in Discord (sesh or any guild's own), checked against who is in your group: who is missing, open slots, invites, guild ads, a Group Finder listing.") -- tab tooltip | long, wraps | Events tab, Discord sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_EVENTS_2", "Events") -- name of a settings box, walkthrough feature and tab | one line, ~40 chars | guild events and sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_FILLS_YOUR_GUILD_EVENTS_FROM_DISCORD", "Fills your guild events from Discord sign-ups: paste a sign-up sheet and see who is in your group, who is missing and which slots are open.") -- about text on the Events tab | long, wraps | Events tab, Discord sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_FROM_HERE_YOU_CAN_INVITE_EVERYONE", "From here you can invite everyone who is online, advertise the open slots in guild chat and list the group in Group Finder.") -- about text on the Events tab | long, wraps | Events tab, inviting and ads
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTO_INVITE", "Auto invite (") -- fragment: this .. ON/FULL .. ) as tab title | tab, tight, ~20 chars | Auto invite tab
ZO_CreateStringId("FURYSGUILDTOOLSET_FULL_2", "FULL") -- fragment inside the Auto invite tab title, caps | very tight, ~5 chars | Auto invite tab, group full
ZO_CreateStringId("FURYSGUILDTOOLSET_ON_2", "ON") -- fragment inside the Auto invite tab title, caps | very tight, ~5 chars | Auto invite tab, on
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTO_INVITE_2", "Auto invite") -- tab title and settings description title | tab, tight, ~15 chars | Auto invite
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITE_BY_CODE_ANYONE_WHO_TYPES", "Invite by code: anyone who types your code in a chat you listen in or whispers it to you gets a group invite, as far as Fill to says.") -- tab tooltip | long, wraps | Auto invite by code
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITE_BY_CODE", "Invite by code: ") -- fragment: this .. state text .. . as tab summary line | long, wraps | Auto invite by code
ZO_CreateStringId("FURYSGUILDTOOLSET_EVENTS_3", "Events (%d)") -- tab title (%d = missing people) | tab, tight, ~15 chars | Events tab
ZO_CreateStringId("FURYSGUILDTOOLSET_COPY_A_SIGN_UP_SHEET_IN", "Copy a sign-up sheet in Discord (a sesh post or your guild's own, from the title down to the last name), click Paste sign-ups and press Ctrl+V. No sheet yet? Paste sign-ups > Copy template gives you a blank one.") -- top line of the Events tab when empty | long, wraps | pasting a Discord sign-up sheet
ZO_CreateStringId("FURYSGUILDTOOLSET_TANKS_2", "Tanks") -- role group name in the Events summary line | short | group roles
ZO_CreateStringId("FURYSGUILDTOOLSET_HEALERS_2", "Healers") -- role group name in the Events summary line | short | group roles
ZO_CreateStringId("FURYSGUILDTOOLSET_OTHER_ROLES", "Other roles") -- role group name in the Events summary line | short | group roles
ZO_CreateStringId("FURYSGUILDTOOLSET_STANDBY", "Standby") -- role group name in the Events summary line | short | group roles
ZO_CreateStringId("FURYSGUILDTOOLSET_WAITLIST", " waitlist") -- fragment suffix after a role name (Tanks .. this), also Discord text | short | event waitlist
ZO_CreateStringId("FURYSGUILDTOOLSET_HERE", ", %d here") -- fragment in the Events summary line (, 3 here) | short | sign-ups already in the group
ZO_CreateStringId("FURYSGUILDTOOLSET_ANY_ROLE", " (any role)") -- fragment suffix after a role name | short | standby sign-ups who can play any role
ZO_CreateStringId("FURYSGUILDTOOLSET_CP_3", "  CP %d+.") -- fragment in the Events summary line | short | champion points requirement
ZO_CreateStringId("FURYSGUILDTOOLSET_NEED_NOW", "  |cECEAF8Need now:|r ") -- fragment label in the Events summary line (color coded) | short | open group slots
ZO_CreateStringId("FURYSGUILDTOOLSET_NOBODY", "nobody") -- fallback word in the Events summary line | short | open group slots
ZO_CreateStringId("FURYSGUILDTOOLSET_SIGN_UP_SLOTS_NOBODY_TOOK", "  Sign-up slots nobody took: ") -- fragment label in the Events summary line | short | open sign-up slots
ZO_CreateStringId("FURYSGUILDTOOLSET_OPEN_SIGN_UP_SLOTS", "  |cECEAF8Open sign-up slots:|r ") -- fragment label in the Events summary line (color coded) | short | open sign-up slots
ZO_CreateStringId("FURYSGUILDTOOLSET_NONE", "none") -- fallback value in tooltips and dialogs | short | general (no names, no bid)
ZO_CreateStringId("FURYSGUILDTOOLSET_ADS_ASK_FOR_REPLACEMENTS_FROM", "  Ads ask for replacements from %s.") -- fragment in the Events summary line (%s = clock time) | short | ads for replacements
ZO_CreateStringId("FURYSGUILDTOOLSET_RANKS", "Ranks: ") -- fragment: joined as X .. list of ranks | n/a | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_WAS_MATCHED_TO_BY_NAME_RIGHT", "%s was matched to %s by name. Right-click > Set account if that's the wrong person.") -- row tooltip in Events list (%s name, %s @account) | long, wraps | matching sign-ups to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_WAS_MATCHED_TO_THE_ONLY_ACCOUNT", "%s was matched to %s, the only account with a name like it. Right-click > Set account if that's the wrong person.") -- row tooltip in Events list (%s name, %s @account) | long, wraps | matching sign-ups to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_MATCHED_TO", "You matched %s to %s.") -- row tooltip in Events list (%s name, %s @account) | long, wraps | matching sign-ups to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_UNDER_THE_CP_REQUIREMENT", "Under the CP requirement (%d).") -- row tooltip line (%d = CP) | long, wraps | champion points requirement
ZO_CreateStringId("FURYSGUILDTOOLSET_ON_THE_WAITLIST_NEXT_IN_LINE", "On the %s waitlist: next in line if a %s slot opens. Not counted as missing and not sent an invite by Invite online.") -- row tooltip (%s role twice) | long, wraps | event waitlist
ZO_CreateStringId("FURYSGUILDTOOLSET_STANDBY_CAN_PLAY_ANY_ROLE_AND", "Standby: can play any role and fills in where needed. Not counted as missing and not sent an invite by Invite online.") -- row tooltip | long, wraps | standby sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_SIGNED_UP", "|cB4B0D8Not signed up|r") -- cell in Events list (color coded) | 190 px | people in group who did not sign up
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_YOUR_GROUP_BUT_NOT_ON", "In your group but not on the sign-up sheet, or not matched to a sign-up yet.") -- row tooltip | long, wraps | people in group who did not sign up
ZO_CreateStringId("FURYSGUILDTOOLSET_WHISPER_2", "Whisper ") -- right-click menu item prefix: this .. @name | menu, ~30 chars | whisper a player
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITE", "Invite ") -- right-click menu item: this .. @name .. to the group | menu, ~35 chars | group invite
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_THE_GROUP", " to the group") -- fragment: right-click menu, Invite .. @name .. this | menu | group invite
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_2", "Mail ") -- fragment: right-click menu item, joined as X .. @name | ~35 chars | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_ACCOUNT", "Set account: ") -- right-click menu item prefix: this .. @name | menu, ~30 chars | matching sign-ups to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_ACCOUNT_TYPE_IT", "Set account (type it)...") -- right-click menu item | menu, ~30 chars | matching sign-ups to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_TYPE_THEIR_ACCOUNT_IT_S_CHECKED", "Type their @account. It's checked against your guilds, friends and group before it's saved.") -- input dialog hint | long, wraps | matching sign-ups to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_FORGET_THE_ACCOUNT_FOR", "Forget the account for ") -- right-click menu item prefix: this .. name | menu, ~30 chars | matching sign-ups to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_PASTE_SIGN_UPS", "Paste sign-ups") -- button in the Events toolbar and paste box title | tight, ~18 chars, font shrinks | Discord sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_A_BOX_TO_PASTE_A", "Opens a box to paste a sign-up sheet into (Ctrl+V): a sesh post or any guild's own sheet. Replaces the event shown now. The box also has Copy template (a blank sheet for Discord) and Discord time (turns a date and time into a time code that shows in everyone's own time zone).") -- button tooltip | long, wraps | pasting a Discord sign-up sheet
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITE_ONLINE", "Invite online") -- button in the Events toolbar | 140 px, ~17 chars, font shrinks | group invites
ZO_CreateStringId("FURYSGUILDTOOLSET_SENDS_A_GROUP_INVITE_TO_EVERY", "Sends a group invite to every sign-up who is online and not in your group (not Standby), one invite each. Asks first, naming them.") -- button tooltip | long, wraps | group invites
ZO_CreateStringId("FURYSGUILDTOOLSET_FIND_PEOPLE", "Find people") -- menu button in the Events toolbar | 150 px, ~18 chars, font shrinks | finding players for an event
ZO_CreateStringId("FURYSGUILDTOOLSET_ADVERTISE_IN_GUILDS_PUTS_AN_AD", "Advertise in guilds: puts an ad in the chat box of each guild ticked in the Events settings, one after another (you press Enter for each). Copy for Discord: a message to copy into Discord, with names as @mentions. Group Finder: a listing for the open slots to check before it's created.") -- button tooltip | long, wraps | guild ads, Discord, Group Finder
ZO_CreateStringId("FURYSGUILDTOOLSET_COPY_FOR_ESO_LOGS", "Copy for ESO Logs") -- button in the Events toolbar and export window title | 170 px, ~21 chars, font shrinks | ESO Logs report
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_LINE_FOR_THE_ESO_LOGS", "The line for the ESO Logs report description, the way you'd type it: \"vLC Friday Fun Run with nUber\". The trial is the one you're in now (else the one the sign-up sheet names), then the event title, then the first guild ticked for Advertise in the Events settings. Paste it into the Archon app when you upload the log.") -- button tooltip | long, wraps | ESO Logs report text (example kept in English)
ZO_CreateStringId("FURYSGUILDTOOLSET_TURN_OFF_AUTO_INVITE", "Turn off auto invite") -- button in the Events toolbar | 190 px, ~24 chars, font shrinks | Auto invite
ZO_CreateStringId("FURYSGUILDTOOLSET_TURN_ON_AUTO_INVITE", "Turn on auto invite") -- button in the Events toolbar | 190 px, ~24 chars, font shrinks | Auto invite
ZO_CreateStringId("FURYSGUILDTOOLSET_TURNS_AUTO_INVITE_ON_AS_FILL", "Turns Auto invite on for the event's group (Fill to switches to The event's group), or off. With no event pasted it goes as Fill to says. Code and the rest are set on the Auto invite tab.") -- button tooltip | long, wraps | Auto invite, Fill to setting
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEAR", "Clear") -- footer button, width 90 px | tight, ~10 chars (font shrinks to 13) | empties paste and mail boxes
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEARS_THE_EVENT_SHOWN_NOW_FOR", "Clears the event shown now, for when it's over. The accounts you matched to Discord names are kept for the next event.") -- button tooltip (Clear button) | long, wraps | Events tab
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_DISCORD_SELECT_THE_SIGN_UP", "In Discord, select the sign-up sheet (a sesh post or your guild's own) from its title down to the last name under the last role, press Ctrl+C, then click in the box below and press Ctrl+V.") -- paste dialog hint | long, wraps | pasting a Discord sign-up sheet
ZO_CreateStringId("FURYSGUILDTOOLSET_READ_SIGN_UPS", "Read sign-ups") -- OK button in the paste dialog | tight, ~16 chars, font shrinks | Discord sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_READS_THE_SHEET_AND_SHOWS_EACH", "Reads the sheet and shows each sign-up in the Events tab. Replaces the event shown now.") -- OK button tooltip | long, wraps | Discord sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_COULDN_T_READ_THAT_POST", "Couldn't read that post: %s") -- chat line (%s = reason) | no limit | pasted sign-up sheet
ZO_CreateStringId("FURYSGUILDTOOLSET_READ_IN", "Read %s: %d %s in %d %s%s.") -- chat line (%s title, %d sign-ups, %d roles, %s CP) | no limit | pasted sign-up sheet
ZO_CreateStringId("FURYSGUILDTOOLSET_SIGN_UP", "sign-up") -- word after a count in chat and dialog, singular | short | event sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_SIGN_UPS", "sign-ups") -- word after a count in chat and dialog, plural | short | event sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_ROLE", "role") -- word after a count in a chat line, singular | short | sign-up sheet roles
ZO_CreateStringId("FURYSGUILDTOOLSET_ROLES", "roles") -- word after a count in a chat line, plural | short | sign-up sheet roles
ZO_CreateStringId("FURYSGUILDTOOLSET_CP_4", ", CP %d+") -- fragment appended to the Read chat line | short | champion points requirement
ZO_CreateStringId("FURYSGUILDTOOLSET_STARTS_YOUR_TIME", "Starts %s (your time).") -- chat line (%s = date, English format) | no limit | event start time
ZO_CreateStringId("FURYSGUILDTOOLSET_COULDN_T_READ_THE_TIME_WRITE", "Couldn't read the time \"%s\". Write it like Time: Sat Nov 28 8:00 PM CT.") -- chat line (%s = time text; example stays in English, the parser reads it) | no limit | event time
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_TIME_ON_THE_SHEET_SO", "No time on the sheet, so ads keep asking for sign-ups. Add a line like Time: Sat Nov 28 8:00 PM CT.") -- chat line (example stays in English, the parser reads it) | no limit | event time
ZO_CreateStringId("FURYSGUILDTOOLSET_OF_SIGN_UPS_MATCHED_TO_AN", "%d of %d sign-ups matched to an account in your guilds or friends. Right-click a row to set the others.") -- chat line | no limit | matching sign-ups to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_TRIAL_WITH_YOUR_OWN_ROLES", "Trial with your own roles") -- template name in a list or dropdown (guess) | ~30 chars | Discord sign-up sheet templates
ZO_CreateStringId("FURYSGUILDTOOLSET_TRIAL", "Trial") -- template name in a list or dropdown (guess) | ~30 chars | Discord sign-up sheet templates, trials
ZO_CreateStringId("FURYSGUILDTOOLSET_DUNGEON_OR_GROUP_OF_4", "Dungeon or group of 4") -- template name in a list or dropdown (guess) | ~30 chars | sign-up sheet templates, dungeons
ZO_CreateStringId("FURYSGUILDTOOLSET_CLASS_OR_EVENT_WITH_NO_ROLES", "Class or event with no roles") -- template name in a list or dropdown (guess) | ~30 chars | sign-up templates, guild classes (lessons)
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_A_SIGN_UP_SHEET_IS", "HOW A SIGN-UP SHEET IS READ") -- help page heading, caps | one line, ~40 chars | how sign-up sheets are read
ZO_CreateStringId("FURYSGUILDTOOLSET_CLICK_NEXT_PART_FOR_THE_EXAMPLES", "Click Next part for the examples. Pick one, click Select all, press Ctrl+C and paste it into Discord.") -- help page text | long, wraps | how sign-up sheets are read
ZO_CreateStringId("FURYSGUILDTOOLSET_LINE_1_IS_ALWAYS_THE_TITLE", "LINE 1 is always the title of the event.") -- help page text, first word caps | long, wraps | how sign-up sheets are read
ZO_CreateStringId("FURYSGUILDTOOLSET_LINES_UNDER_THE_TITLE_BEFORE_THE", "LINES UNDER THE TITLE (before the first role) are the description. The Group Finder listing uses it. \"600 CP\" in it counts too, and \"learn\" asks for voice chat.") -- help page text, first word caps | long, wraps | sign-up sheet description, Group Finder
ZO_CreateStringId("FURYSGUILDTOOLSET_TAGS_HAVE_A_COLON_AND_CAN", "TAGS have a colon and can go anywhere:") -- help page text, followed by English tag examples | long, wraps | sign-up sheet tags
ZO_CreateStringId("FURYSGUILDTOOLSET_ROLES_ARE_A_NAME_WITH_HAVE", "ROLES are a name with (have / need), and the names go under them, one per line:") -- help page text, followed by an English example | long, wraps | sign-up sheet roles
ZO_CreateStringId("FURYSGUILDTOOLSET_ANY_NAME_WORKS_AS_A_ROLE", "  Any name works as a role. Tank, Heal or DPS in the name, and MT, OT, GH, KH and DD, are those group roles. Other names (Portal, Plar, Kite) are your own roles and count toward the group size.") -- help page text, indented | long, wraps | sign-up sheet roles (role names stay English)
ZO_CreateStringId("FURYSGUILDTOOLSET_NAMES_NAME_OR_NAME_ACCOUNT_WHEN", "  Names: @name, or Name (@Account) when the Discord name isn't the account. They're matched to your guilds and friends.") -- help page text, indented | long, wraps | sign-up sheet names and accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_ATTENDING_0_20_IS_FOR_CLASSES", "ATTENDING (0 / 20) is for classes and events with no roles: everyone goes under it.") -- help page text (ATTENDING is a sheet keyword, keep) | long, wraps | sign-ups for guild classes (lessons)
ZO_CreateStringId("FURYSGUILDTOOLSET_STANDBY_TENTATIVE_AND_ABSENT_ARE_NEVER", "STANDBY, TENTATIVE and ABSENT are never roles: people under them aren't counted as missing.") -- help page text (keywords stay English) | long, wraps | sign-up sheet standby
ZO_CreateStringId("FURYSGUILDTOOLSET_WAITLISTED_3_RIGHT_UNDER_A_ROLE", "WAITLISTED (3) right under a role's names is that role's waitlist (sesh does this when a role is full). Like Standby, it isn't counted as missing.") -- help page text (WAITLISTED keyword stays English) | long, wraps | sign-up sheet waitlist
ZO_CreateStringId("FURYSGUILDTOOLSET_MIX_AND_MATCH_THE_EXAMPLES_ARE", "MIX AND MATCH: the examples are only starting points. Tags and roles from any example work in any sheet, so add, rename or remove them.") -- help page text | long, wraps | sign-up sheet templates
ZO_CreateStringId("FURYSGUILDTOOLSET_LINES_THE_ADDON_DOESN_T_KNOW", "Lines the addon doesn't know are skipped. sesh posts and other guilds' sheets are read too.") -- help page text | long, wraps | how sign-up sheets are read
ZO_CreateStringId("FURYSGUILDTOOLSET_SIGN_UP_SHEETS_HOW_THEY_RE", "Sign-up sheets: how they're read (examples on the next pages)") -- copy window page title for part 1 | one line, ~60 chars | event sign-up sheet templates for Discord
ZO_CreateStringId("FURYSGUILDTOOLSET_EXAMPLE_OF", "Example %d of %d: %s") -- copy window page title: Example i of n: name | one line, ~60 chars | event sign-up sheet templates
ZO_CreateStringId("FURYSGUILDTOOLSET_SIGN_UP_SHEET_EXAMPLES", "Sign-up sheet examples") -- copy window title | one line, ~40 chars | event sign-up sheet templates
ZO_CreateStringId("FURYSGUILDTOOLSET_PAGE_1_EXPLAINS_THE_LAYOUT_NEXT", "Page 1 explains the layout. Next part shows the examples: pick one, Select all, Ctrl+C, paste into Discord and fill it in. Parts from different examples mix freely.") -- copy window hint under the text box | wraps, ~2 lines | event sign-up templates, Next part and Select all buttons
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_SIGN_UP_SHEETS_WORK_IS", "How sign-up sheets work is in the copy window, with %d examples on the next pages (%s). Pick one with Next part, click Select all, press Ctrl+C and paste it into Discord.") -- chat line | no limit | event sign-up templates, copy window buttons Next part and Select all
ZO_CreateStringId("FURYSGUILDTOOLSET_DISCORD_TIME", "Discord time") -- input window title and date picker title | one line, ~30 chars | Discord time codes for events
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_THE_DAY_AND_TIME_ON", "Pick the day and time on a calendar (the button below), or type a date and time with its time zone, like Sat Nov 28 8:00 PM CT, 2026-11-28 20:00 CET, 2026.11.28 20:00, 28.11.2026 20:00 or Saturday 8pm ET. With no time zone it's your own.") -- input window hint text | wraps, long | Discord time codes, typed date formats stay English
ZO_CreateStringId("FURYSGUILDTOOLSET_MAKE_TIME_CODE", "Make time code") -- OK button of the input window | tight, ~140 px | Discord time codes
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOWS_DISCORD_TIME_CODES_TO_COPY", "Shows Discord time codes to copy. In Discord they show in each reader's own time zone, and a countdown.") -- hover tip of the Make time code button | wraps | Discord time codes
ZO_CreateStringId("FURYSGUILDTOOLSET_USE_THIS_TIME", "Use this time") -- OK button of the date picker | tight, ~140 px | Discord time codes
ZO_CreateStringId("FURYSGUILDTOOLSET_WRITES_THIS_DATE_AND_TIME_YOUR", "Writes this date and time, your local time, into the Discord time box. Make time code then turns it into the codes.") -- hover tip of the date picker OK button | wraps | Discord time codes
ZO_CreateStringId("FURYSGUILDTOOLSET_COULDN_T_READ_AS_A_DATE", "Couldn't read \"%s\" as a date and time. Try Sat Nov 28 8:00 PM CT.") -- chat line, %s is what the user typed | no limit | Discord time codes, example stays English
ZO_CreateStringId("FURYSGUILDTOOLSET_DATE_AND_TIME_T_F", "Date and time: <t:%d:F>") -- Discord export line, <t:%d:F> is a Discord code | no limit | Discord time codes
ZO_CreateStringId("FURYSGUILDTOOLSET_SHORT_T_F", "Short: <t:%d:f>") -- Discord export line, <t:%d:f> is a Discord code | no limit | Discord time codes
ZO_CreateStringId("FURYSGUILDTOOLSET_COUNTDOWN_T_R", "Countdown: <t:%d:R>") -- Discord export line, <t:%d:R> is a Discord code | no limit | Discord time codes
ZO_CreateStringId("FURYSGUILDTOOLSET_TIME_ONLY_T_T", "Time only: <t:%d:t>") -- Discord export line, <t:%d:t> is a Discord code | no limit | Discord time codes
ZO_CreateStringId("FURYSGUILDTOOLSET_READ_AS_COPY_THE_LINE_YOU", "Read as %s (%s). Copy the line you want (Ctrl+C) into Discord; the first one fits a sign-up sheet's Time: line.") -- copy window hint: Read as DATE (zone). Time: is the English sheet keyword | wraps | Discord time codes
ZO_CreateStringId("FURYSGUILDTOOLSET_WRITTEN_IN", "written in ") -- fragment: written in .. zone name, fills the (%s) in Read as %s (%s) | short | Discord time codes
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_TIME_2", "your time") -- fragment: fills the (%s) in Read as %s (%s) | short | Discord time codes
ZO_CreateStringId("FURYSGUILDTOOLSET_DISCORD_TIME_FOR_YOUR_TIME_IS", "Discord time for %s (your time) is in the copy window.") -- chat line | no limit | Discord time codes
ZO_CreateStringId("FURYSGUILDTOOLSET_THERE_S_NO_EVENT_TO_CLEAR", "There's no event to clear.") -- chat line | no limit | pasted event sign-up sheet
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEARED_YOUR_MATCHED_ACCOUNTS_ARE_KEPT", "Cleared %s. Your matched accounts are kept. Paste sign-ups to read the next event.") -- chat line, %s is the event title | no limit | pasted event sign-up sheet, Discord name to account matches
ZO_CreateStringId("FURYSGUILDTOOLSET_RECENT_CONTACT", "recent contact") -- muted note after a name in the account suggestion drop-down | short, ~20 chars | matching Discord names to ESO accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLINE", "  |c5EE6A0online|r") -- suffix after a name in the account suggestion drop-down, keep color code | short | matching Discord names to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_ACCOUNT_FOR", "Account for ") -- fragment: input window title, joined as Account for .. Discord name | one line, ~30 chars | matching Discord names to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_TYPE_THE_ESO_ACCOUNT_OF_NAMES", "Type the ESO @account of %s. Names from your guilds, friends, group and recent contacts drop down as you type: click one or pick it with the arrow keys and Tab. It's checked when you save and remembered for every event. Leave it empty to forget it.") -- input window hint, %s is the Discord name | wraps, long | matching Discord names to ESO @accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVE_ACCOUNT", "Save account") -- OK button of the input window | tight, ~140 px | matching Discord names to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_CHECKS_THE_ACCOUNT_AND_REMEMBERS_IT", "Checks the account and remembers it for this Discord name.") -- hover tip of Save account | wraps | matching Discord names to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_CHECKED_A_RECENT_CONTACT", " (checked: a recent contact)") -- suffix after the account in a chat confirmation | short | matching Discord names to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_CHECKED_IN", " (checked: in %s, %s)") -- suffix after the account: (checked: in GUILDS, online/offline) | short | matching Discord names to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLINE_2", "online") -- word filling the second %s in (checked: in %s, %s) | very short | player online status
ZO_CreateStringId("FURYSGUILDTOOLSET_OFFLINE_2", "offline") -- word filling the second %s in (checked: in %s, %s) | very short | player online status
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_CHECKED_NOT_IN_YOUR_GUILDS", " (not checked: not in your guilds, friends, group or recent contacts)") -- suffix after the account in a chat confirmation | short | matching Discord names to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_ISN_T_IN_ANY_OF_YOUR", "|cFFA45C%s isn't in any of your guilds, your friend list, your group or your recent contacts,|r so the addon can't check it (the game has no lookup for other accounts).") -- input window hint, keep color codes, %s is the typed account | wraps | matching Discord names to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_DID_YOU_MEAN", " Did you mean ") -- fragment: joined as Did you mean .. names .. ? in the input window hint | short | matching Discord names to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_FIX_THE_NAME_OR_PRESS_SAVE", " Fix the name, or press Save anyway to keep it as typed.") -- fragment: last sentence of the input window hint, names the Save anyway button | wraps | matching Discord names to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVE_ANYWAY", "Save anyway") -- OK button of the input window (replaces Save account) | tight, ~140 px, no shrink | matching Discord names to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_KEEPS_THIS_ACCOUNT_AS_TYPED_WITHOUT", "Keeps this account as typed, without a check.") -- hover tip of Save anyway | wraps | matching Discord names to accounts
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLY_THE_GROUP_LEADER_CAN_INVITE", "Only the group leader can invite.") -- chat line | no limit | group invites for an event
ZO_CreateStringId("FURYSGUILDTOOLSET_GROUP_INVITE_SENT_TO", "Group invite sent to %s.") -- chat line, %s is an @account | no limit | group invites for an event
ZO_CreateStringId("FURYSGUILDTOOLSET_PASTE_A_SIGN_UP_SHEET_FIRST", "Paste a sign-up sheet first.") -- chat line | no limit | Events tab, needs a pasted sign-up sheet
ZO_CreateStringId("FURYSGUILDTOOLSET_NOBODY_WHO_SIGNED_UP_IS_ONLINE", "Nobody who signed up is online and out of the group.") -- chat line | no limit | group invites for event sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_SEND_GROUP_INVITES", "Send group invites?") -- confirm dialog title | one line, ~35 chars | group invites for event sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_SEND_A_GROUP_INVITE_TO_FROM", "Send a group invite to %d %s from %s?\n\n%s") -- confirm dialog text: count, sign-up(s), event title, names | wraps | group invites for event sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_PASTED_SHEET", "the pasted sheet") -- fragment: fills from %s in the confirm text when the event has no title | short | group invites for event sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITE_2", "Invite") -- confirm dialog button and Recruit tab button | tight, ~12 chars | group invite and guild invite
ZO_CreateStringId("FURYSGUILDTOOLSET_GROUP_INVITES_SENT_TO", "Group invites sent to %s.") -- chat line, %s is a list of @accounts | no limit | group invites for event sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_TURN_OFF", "Turn off") -- confirm button; also starts the line X <permission> for <rank> in <guild> | ~14 chars | guild rank permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_TURN_ON", "Turn on") -- confirm button; also starts the line X <permission> for <rank> in <guild> | ~14 chars | guild rank permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_TURNS_AUTO_INVITE_ON_AS_FILL_2", "Turns Auto invite on (as Fill to says) or off.") -- hover tip of the Turn on/off button in the Events tab | wraps | auto invite to group
ZO_CreateStringId("FURYSGUILDTOOLSET_ASK_FOR_SIGN_UPS", "Ask for sign-ups") -- right-click submenu entry | one line, ~40 chars | guild ads and Discord posts for an event
ZO_CreateStringId("FURYSGUILDTOOLSET_ASK_PEOPLE_TO_JOIN_NOW", "Ask people to join now") -- right-click submenu entry | one line, ~40 chars | guild ads and Discord posts for an event
ZO_CreateStringId("FURYSGUILDTOOLSET_ASK_FOR_SIGN_UPS_2", "Ask for sign-ups (%s)") -- right-click submenu entry, %s is open slots like 1 tank, 2 DPS | one line, ~45 chars | event guild ads
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_OPEN_SIGN_UP_SLOTS", "no open sign-up slots") -- fragment: fills the %s in Ask for sign-ups (%s) | short | event guild ads
ZO_CreateStringId("FURYSGUILDTOOLSET_ASK_FOR_REPLACEMENTS_JOIN_NOW", "Ask for replacements, join now (%s)") -- right-click submenu entry, %s is open slots | one line, ~45 chars | event guild ads, group forming now
ZO_CreateStringId("FURYSGUILDTOOLSET_GROUP_IS_FULL", "group is full") -- fragment: fills the %s in Ask for replacements, join now (%s) | short | event guild ads
ZO_CreateStringId("FURYSGUILDTOOLSET_PING_MISSING_SIGN_UPS", "Ping missing sign-ups (%d)") -- right-click submenu entry, %d is a count | one line, ~40 chars | Discord ping for people missing from the group
ZO_CreateStringId("FURYSGUILDTOOLSET_PING_MISSING_SIGN_UPS_NOBODY_MISSING", "Ping missing sign-ups (nobody missing)") -- right-click submenu entry | one line, ~40 chars | Discord ping for people missing from the group
ZO_CreateStringId("FURYSGUILDTOOLSET_ADVERTISE_IN_GUILDS", "Advertise in guilds") -- right-click menu entry that opens a submenu | one line, ~30 chars | event guild ads in guild chat
ZO_CreateStringId("FURYSGUILDTOOLSET_GROUP_FINDER_LISTING", "Group Finder listing") -- right-click menu entry and input window title | one line, ~30 chars | game Group Finder listing for an event
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_RE_TYPING_IN_CHAT_SEND", "You're typing in chat. Send or close that first, then try again.") -- chat line | no limit | posting ads into the chat box
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_GROUP_HAS_EVERY_SLOT_FILLED", "Your group has every slot filled. Nothing to advertise.") -- chat line | no limit | event guild ads, group forming now
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERY_SIGN_UP_SLOT_IS_TAKEN", "Every sign-up slot is taken. Nothing to advertise.") -- chat line | no limit | event guild ads for sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_TICK_THE_GUILDS_TO_ADVERTISE_IN", "Tick the guilds to advertise in under Events settings (Guilds to advertise in).") -- chat line, names the setting Guilds to advertise in | no limit | event guild ads
ZO_CreateStringId("FURYSGUILDTOOLSET_AD_FOR_IS_IN_THE_CHAT", "Ad for %s is in the chat box (%d of %d). Press Enter to post it%s.") -- chat line: guild name, i of n, then an optional suffix | no limit | event guild ads
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_NEXT_GUILD_S_FOLLOWS", "; the next guild's follows") -- fragment: suffix filling the last %s of Ad for %s is in the chat box ... Press Enter to post it%s | short | event guild ads
ZO_CreateStringId("FURYSGUILDTOOLSET_SPOTS", "Spots") -- Discord post: label for open slots of any role | short | event slots in a Discord post
ZO_CreateStringId("FURYSGUILDTOOLSET_HERE_2", "here") -- fragment: in (3/4 here) after the slot count | very short | event slots in a Discord post
ZO_CreateStringId("FURYSGUILDTOOLSET_TAKEN_2", "taken") -- fragment: in (3/4 taken) after the slot count | very short | event slots in a Discord post
ZO_CreateStringId("FURYSGUILDTOOLSET_OPEN_2", "> %s @%s: **%d open** %s") -- Discord post line: emoji @Role: N open (count), markdown | no limit | event slots in a Discord post
ZO_CreateStringId("FURYSGUILDTOOLSET_OPEN_3", "> %s **%s:** %d open %s") -- Discord post line: emoji Role: N open (count), markdown | no limit | event slots in a Discord post
ZO_CreateStringId("FURYSGUILDTOOLSET_FULL_WHITE_CHECK_MARK", "> %s **%s:** full :white_check_mark: %s") -- Discord post line: emoji Role: full (count), markdown | no limit | event slots in a Discord post
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_SIGNED_UP_FOR_WE_RE", "You signed up for **%s**%s. We're forming up now. Log in and we'll send an invite.") -- Discord ping text, %s event title, %s time | no limit | event reminder for missing sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_PERSON", " person") -- fragment: count .. person in a Discord post | short | event slots in a Discord post
ZO_CreateStringId("FURYSGUILDTOOLSET_PEOPLE", " people") -- fragment: count .. people in a Discord post | short | event slots in a Discord post
ZO_CreateStringId("FURYSGUILDTOOLSET_WAITLIST_2", "Waitlist") -- Discord post label for the waitlist of any role | short | event waitlist in a Discord post
ZO_CreateStringId("FURYSGUILDTOOLSET_HOURGLASS_STANDBY_ANY_ROLE", "> :hourglass: **Standby (any role):** %s") -- Discord post line, markdown, %s are names | no limit | event standby list in a Discord post
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_RE_NEXT_IN_LINE_LOG", "You're next in line. Log in and we'll send an invite!") -- Discord post line | no limit | event waitlist in a Discord post
ZO_CreateStringId("FURYSGUILDTOOLSET_STAR_CP", ":star: **CP %d+**") -- Discord post line, markdown | short | minimum champion points for an event
ZO_CreateStringId("FURYSGUILDTOOLSET_SPARKLES_ROOM_FOR_MORE_SIGNED_UP", "### :sparkles: Room for more! %d signed up so far.") -- Discord post heading, markdown | no limit | event sign-ups in a Discord post
ZO_CreateStringId("FURYSGUILDTOOLSET_WHITE_CHECK_MARK_EVERY_SLOT_IS", "### :white_check_mark: Every slot is taken!") -- Discord post heading, markdown | no limit | event sign-ups in a Discord post
ZO_CreateStringId("FURYSGUILDTOOLSET_SIGN_UP_AS_STANDBY_IF_YOU", "Sign up as **Standby** if you'd like to come.") -- Discord post line, Standby is the sheet role name | no limit | event sign-ups in a Discord post
ZO_CreateStringId("FURYSGUILDTOOLSET_MEGA_STILL_OPEN", "### :mega: Still open") -- Discord post heading, markdown | no limit | event open slots in a Discord post
ZO_CreateStringId("FURYSGUILDTOOLSET_CLIPBOARD_SIGNED_UP", "**:clipboard: Signed up**") -- Discord post heading, markdown | no limit | event sign-ups in a Discord post
ZO_CreateStringId("FURYSGUILDTOOLSET_POINT_RIGHT_SIGN_UP_ON_THE", ":point_right: **Sign up on the event post!**") -- Discord post line, markdown | no limit | event sign-ups in a Discord post
ZO_CreateStringId("FURYSGUILDTOOLSET_ROTATING_LIGHT_IS_FORMING_UP_NOW", "## :rotating_light: %s is forming up now!") -- Discord post heading, %s is the event title | no limit | event group forming now
ZO_CreateStringId("FURYSGUILDTOOLSET_MAG_STILL_MISSING", "### :mag: Still missing") -- Discord post heading, markdown | no limit | people missing from the event group
ZO_CreateStringId("FURYSGUILDTOOLSET_ARE_YOU_COMING_LOG_IN_AND", "Are you coming? Log in and we'll send an invite!") -- Discord post line | no limit | people missing from the event group
ZO_CreateStringId("FURYSGUILDTOOLSET_WHITE_CHECK_MARK_EVERYONE_WHO_SIGNED", ":white_check_mark: **Everyone who signed up is here.**") -- Discord post line, markdown | no limit | people missing from the event group
ZO_CreateStringId("FURYSGUILDTOOLSET_SOS_ROOM_FOR_MORE", "### :sos: Room for more!") -- Discord post heading, markdown | no limit | event group forming now
ZO_CreateStringId("FURYSGUILDTOOLSET_SOS_NEED_NOW", "### :sos: Need now") -- Discord post heading, markdown | no limit | event group forming now
ZO_CreateStringId("FURYSGUILDTOOLSET_WHITE_CHECK_MARK_THE_GROUP_IS", ":white_check_mark: **The group is full.**") -- Discord post line, markdown | no limit | event group forming now
ZO_CreateStringId("FURYSGUILDTOOLSET_POINT_RIGHT_WHISPER_IN_GAME_FOR", ":point_right: Whisper **%s** in game for an invite.") -- Discord post line, %s is your @account | no limit | event group invites
ZO_CreateStringId("FURYSGUILDTOOLSET_UPDATED_T_R", "-# Updated <t:%d:R>") -- Discord post footer, -# is Discord small text, <t:%d:R> a time code | no limit | Discord post
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYONE_WHO_SIGNED_UP_IS_IN", "Everyone who signed up is in your group. Nobody to ping.") -- chat line | no limit | Discord ping for people missing from the group
ZO_CreateStringId("FURYSGUILDTOOLSET_SELECT_ALL_CTRL_C_PASTE_INTO", "Select all, Ctrl+C, paste into Discord. The :emoji: and <t:...> times turn fancy when you send.") -- copy window hint | wraps, ~2 lines | copying an event post to Discord
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_DISCORD_MESSAGE_IS_IN_THE", "The Discord message is in the copy window. Click Select all, press Ctrl+C, and paste it into Discord.") -- chat line | no limit | copying an event post to Discord
ZO_CreateStringId("FURYSGUILDTOOLSET_SELECT_ALL_CTRL_C_PASTE_INTO_2", "Select all, Ctrl+C, paste into the Archon app's report description box. The trial comes from where you are now, or else from the sign-up sheet.") -- copy window hint | wraps, ~2 lines | ESO Logs report description for a trial
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_ESO_LOGS_DESCRIPTION_IS_IN", "The ESO Logs description is in the copy window. Click Select all, press Ctrl+C, and paste it into the Archon app when you upload.") -- chat line | no limit | ESO Logs report description
ZO_CreateStringId("FURYSGUILDTOOLSET_VETERAN", "Veteran") -- difficulty name in Group Finder text and chat | short | dungeon and trial difficulty
ZO_CreateStringId("FURYSGUILDTOOLSET_NORMAL", "Normal") -- difficulty name in Group Finder text and chat | short | dungeon and trial difficulty
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_ALREADY_HAVE_A_GROUP_FINDER", "You already have a Group Finder listing. Change or remove it in the game's Group Finder window.") -- chat line | no limit | game Group Finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLY_THE_GROUP_LEADER_CAN_CREATE", "Only the group leader can create a Group Finder listing.") -- chat line | no limit | game Group Finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_FIRST_LINE_THE_LISTING_S_TITLE", "First line: the listing's title (letters and spaces, at most 5 words and %d characters; numbers and symbols are taken out). The rest: its description (up to %d characters). %s%s%s Edit it, then press Create listing.") -- input window hint with 3 more %s fragments before Edit it | wraps, long | game Group Finder listing title and text
ZO_CreateStringId("FURYSGUILDTOOLSET_ACTIVITY", "Activity: ") -- fragment: joined as Activity: .. trial name .. . | short | game Group Finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_ACTIVITY_CUSTOM_NO_TRIAL_NAMED_IN", "Activity: Custom (no trial named in the post). ") -- fragment: hint part when no trial is named | short | game Group Finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_REQUIRES_CP", "Requires CP %d. ") -- fragment: hint part | short | Group Finder listing, champion points
ZO_CreateStringId("FURYSGUILDTOOLSET_GROUP", "Group: ") -- fragment: Events Group finder roles line, Group: .. roles | ~10 chars | guild events
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GROUP_FINDER_SHOWS_WHO_S", " (the Group Finder shows who's there and who's still needed).") -- fragment: joined after Group: .. roles | short | game Group Finder listing roles
ZO_CreateStringId("FURYSGUILDTOOLSET_CREATE_LISTING", "Create listing") -- OK button of the input window | tight, ~140 px | game Group Finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_CREATES_THE_GROUP_FINDER_LISTING_ACCEPT", "Creates the Group Finder listing. Accept applicants in the game's Group Finder window.") -- hover tip of Create listing | wraps | game Group Finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_SWITCHING_YOUR_DIFFICULTY_TO_FOR_THE", "Switching your difficulty to %s for the listing, like the game's Group Finder does...") -- chat line, %s is Normal or Veteran | no limit | Group Finder listing, difficulty
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GROUP_FINDER_WON_T_TAKE", "The Group Finder won't take \"%s\" as a title: %s") -- chat line, %s typed title, %s game reason | no limit | Group Finder listing title
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GROUP_FINDER_TAKES_LETTERS_AND", "the Group Finder takes letters and spaces only, at most %d words and %d characters") -- fragment: reason filling the %s of Title changed to %s (%s) | short | Group Finder listing title
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GAME_REFUSED", "the game refused \"%s\": %s") -- fragment: reason filling the %s of Title changed to %s (%s) | short | Group Finder listing title
ZO_CreateStringId("FURYSGUILDTOOLSET_TITLE_CHANGED_TO", "Title changed to \"%s\" (%s).") -- chat line, %s new title, %s reason | no limit | Group Finder listing title
ZO_CreateStringId("FURYSGUILDTOOLSET_DIDN_T_FIT_IN_THE_TITLE", "%s didn't fit in the title (the game refused \"%s\": %s). It's at the start of the description, and Voice Chat Required is ticked.") -- chat line, first %s is the voice chat tag, then refused title and reason | no limit | Group Finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_TOO_LONG_2", "too long") -- fragment: reason why the game refused the title | very short | Group Finder listing title
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GAME_DIDN_T_TAKE_THE", "The game didn't take the CP requirement (asked for CP %d, it has %s). Check Champion Points Required in the Group Finder window.") -- chat line, names the game checkbox Champion Points Required | no limit | Group Finder listing, CP
ZO_CreateStringId("FURYSGUILDTOOLSET_CP_5", "CP %d+") -- fragment: listing detail in a chat line | very short | Group Finder listing, CP
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_CP_REQUIREMENT_IN_THE_POST", "no CP requirement in the post") -- fragment: listing detail in a chat line | short | Group Finder listing, CP
ZO_CreateStringId("FURYSGUILDTOOLSET_POST_LISTING_YOUR_DIFFICULTY", "post: %s; listing: %s %s; your difficulty: %s") -- fragment: listing detail: trial in post, listing options, your difficulty | short | Group Finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_TRIAL_FOUND_IN_THE_POST", "no trial found in the post, so a Custom listing") -- fragment: listing detail in a chat line | short | Group Finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_ASKING_THE_GAME_TO_CREATE_THE", "Asking the game to create the Group Finder listing \"%s\" (%s)...") -- chat line, %s title, %s details | no limit | Group Finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_GROUP_FINDER_LISTING_IS_UP", "Your Group Finder listing is up. Accept applicants in the game's Group Finder window.") -- chat line | no limit | Group Finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GAME_DROPPED_THE_CP_REQUIREMENT", "The game dropped the CP requirement (CP %d) from the listing. Tick Champion Points Required in the Group Finder window and save.") -- chat line, names the game checkbox Champion Points Required | no limit | Group Finder listing, CP
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GAME_LISTED_IT_AS_NOT", "The game listed it as %s %s, not %s. Your difficulty is %s.") -- chat line: listed as %s %s, not as %s (difficulty name or the next text) | no limit | Group Finder difficulty
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_POST_S", "the post's") -- fragment: fills not as %s when no difficulty name is known | short | Group Finder difficulty
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GROUP_FINDER_LISTING_WASN_T", "The Group Finder listing wasn't created: %s") -- chat line, %s is the game error | no limit | Group Finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_SIGN_UPS_FROM_SESH_POSTS_OR", "Sign-ups from sesh posts or any guild's sign-up sheet, missing people, guild ads and Group Finder listings are on their own page: \"Fury's Guild Toolset - Events\" in the Add-Ons list.") -- settings pointer text on the main settings page | wraps | Events settings page name in the Add-Ons list
ZO_CreateStringId("FURYSGUILDTOOLSET_COPY_A_SIGN_UP_SHEET_IN_2", "Copy a sign-up sheet in Discord (a sesh post, or any guild's own sheet) and paste it into the Events tab (/fgt events > Paste sign-ups). Copy template there gives you a blank sheet to post, and Discord time turns a date and time into a time code that shows in each reader's own time zone. The tab shows each sign-up next to who is in your group, and lets you whisper, invite or mail the missing people, advertise the open slots in your guilds, and create a Group Finder listing. Nothing is sent without a click or Enter from you.") -- settings description at the top of the Events page | wraps, long | event sign-ups from Discord
ZO_CreateStringId("FURYSGUILDTOOLSET_TURN_ON_EVENTS", "Turn on Events") -- settings checkbox label | ~45 chars | Events tab on or off
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOWS_THE_EVENTS_TAB_AND_KEEPS", "Shows the Events tab and keeps it up to date while people join your group or log in.") -- settings tooltip | wraps | Events tab
ZO_CreateStringId("FURYSGUILDTOOLSET_WHISPER_AND_MAIL_TEXTS", "Whisper and mail texts") -- settings header | one line, ~40 chars | whisper and mail texts for event sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_RIGHT_CLICK_WHISPER_AND_MAIL", "What right-click > Whisper and Mail put in for you.") -- settings header hover tip | wraps | whisper and mail texts for event sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_TEXTS", "Texts") -- settings description title | one line, ~40 chars | whisper and mail text placeholders
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_CAN_USE_NAME_THEIR_DISCORD", "You can use {name} (their Discord name), {event} (the event title), {time} (how long until it starts, like \"3d 4h 30m from now\", so it's right in every time zone), {date} (the time as the post shows it), {need} (open slots, like \"1 tank, 2 DPS\": sign-up slots nobody took before the group forms, what the group is missing after), {cp} (\" (CP 160+)\" when the post has a CP requirement), {code} (your invite code) and {me} (your @account).") -- settings description, {tokens} stay as they are | wraps, long | whisper and mail text placeholders
ZO_CreateStringId("FURYSGUILDTOOLSET_GOES_IN_THE_CHAT_BOX_WHEN", "Goes in the chat box when you right-click a sign-up > Whisper. You press Enter.") -- settings tooltip of the whisper text box | wraps | whisper to event sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_SUBJECT", "Mail subject") -- column header (170 px) and settings editbox label | ~20 chars | raffle and event mails
ZO_CreateStringId("FURYSGUILDTOOLSET_FOR_RIGHT_CLICK_MAIL_THE_MAIL", "For right-click > Mail. The mail opens filled in; you press Send.") -- settings tooltip of the mail subject box | wraps | mail to event sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_TEXT", "Mail text") -- settings editbox label | ~45 chars | mail to event sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_FOR_RIGHT_CLICK_MAIL", "For right-click > Mail.") -- settings tooltip of the mail text box | wraps | mail to event sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_ADS_AND_INVITE_BY_CODE", "Guild ads and invite by code") -- settings header | one line, ~40 chars | event guild ads and invite by code
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN_THE_GROUP_FORMS_THE_TWO", "When the group forms, the two guild ads, and where invite by code went.") -- settings header hover tip | wraps | event guild ads and invite by code
ZO_CreateStringId("FURYSGUILDTOOLSET_GROUP_FORMS_MINUTES_BEFORE_START", "Group forms (minutes before start)") -- settings slider label | ~45 chars, wraps | when the event group forms
ZO_CreateStringId("FURYSGUILDTOOLSET_BEFORE_THIS_ADS_ASK_PEOPLE_TO", "Before this, ads ask people to sign up for the slots nobody has taken. From this time on, ads ask for replacements to join now, and no-shows count as open slots. Read from the time on the sign-up sheet.") -- settings tooltip | wraps | when the event group forms, guild ads
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_AD_FOR_SIGN_UPS", "Guild ad for sign-ups") -- settings editbox label | ~45 chars | event guild ad for sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_BEFORE_THE_GROUP_FORMS_ADVERTISE_IN", "Before the group forms: Advertise in guilds puts this in each ticked guild's chat box. {need} is the sign-up slots nobody has taken. Up to 350 characters.") -- settings tooltip | wraps | event guild ad for sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITE_BY_CODE_IS_ON_THE", "Invite by code is on the Auto invite tab now (/fgt, Auto invite): turn it on, the code, Fill to, Listen in and kick offline members, all on one page. It's the same Auto invite as in Fury's Quality of Life, if you have it: one setting for both. Put {code} in the replacement ad so people know it.") -- settings description, names Auto invite tab settings (glossary terms) | wraps, long | auto invite by code
ZO_CreateStringId("FURYSGUILDTOOLSET_OPEN_AUTO_INVITE", "Open Auto invite") -- settings button, width half | tight, ~14 chars, no shrink | auto invite
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_AUTO_INVITE_TAB", "Opens the Auto invite tab.") -- settings button tooltip | wraps | auto invite
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_AD_FOR_REPLACEMENTS", "Guild ad for replacements") -- settings editbox label | ~45 chars | event guild ad for replacements
ZO_CreateStringId("FURYSGUILDTOOLSET_ONCE_THE_GROUP_FORMS_ADVERTISE_IN", "Once the group forms: Advertise in guilds puts this in each ticked guild's chat box. {need} is what your group is missing now, no-shows included. While Invite by code is off, the part with {code} is left out (\"Type {code} into guild chat or whisper {me}.\" becomes \"Whisper {me}.\"). Up to 350 characters.") -- settings tooltip, {tokens} stay | wraps | event guild ad for replacements
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILDS_TO_ADVERTISE_IN", "Guilds to advertise in") -- settings header | one line, ~40 chars | guilds that get the event ads
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILDS_ADVERTISE_IN_GUILDS_PUTS", "The guilds Advertise in guilds puts the ad in.") -- settings header hover tip | wraps | guilds that get the event ads
ZO_CreateStringId("FURYSGUILDTOOLSET_ADVERTISE_IN_GUILDS_PUTS_THE_AD", "Advertise in guilds puts the ad in this guild's chat box.") -- settings tooltip of a per guild checkbox | wraps | guilds that get the event ads
ZO_CreateStringId("FURYSGUILDTOOLSET_DISCORD_NAMES", "Discord names") -- settings header | one line, ~40 chars | Discord name to ESO account matches
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_DISCORD_NAMES_YOU_MATCHED_TO", "The Discord names you matched to accounts.") -- settings header hover tip | wraps | Discord name to ESO account matches
ZO_CreateStringId("FURYSGUILDTOOLSET_FORGET_ALL_MATCHED_ACCOUNTS", "Forget all matched accounts") -- settings button, width half, dangerous; also confirm dialog title | tight, ~14 chars, no shrink | Discord name to account matches
ZO_CreateStringId("FURYSGUILDTOOLSET_FORGETS_EVERY_ACCOUNT_YOU_PICKED_FOR", "Forgets every account you picked for a Discord name with right-click > Set account. Matches by name still work. Asks first.") -- settings button tooltip | wraps | Discord name to account matches
ZO_CreateStringId("FURYSGUILDTOOLSET_FORGETS_EVERY_DISCORD_NAME_TO_ACCOUNT", "Forgets every Discord name to account match you set.") -- settings button warning | wraps | Discord name to account matches
ZO_CreateStringId("FURYSGUILDTOOLSET_FORGET_EVERY_ACCOUNT_YOU_PICKED_FOR", "Forget every account you picked for a Discord name?\n\nMatches by name still work. This can't be undone.") -- confirm dialog text | wraps | Discord name to account matches
ZO_CreateStringId("FURYSGUILDTOOLSET_FORGOT_EVERY_MATCHED_ACCOUNT", "Forgot every matched account.") -- chat line | no limit | Discord name to account matches
ZO_CreateStringId("FURYSGUILDTOOLSET_SUN", "Sun") -- short weekday in guild mail lines like Wed, Dec 16 | very short, ~4 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_MON", "Mon") -- short weekday in guild mail lines like Wed, Dec 16 | very short, ~4 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_TUE", "Tue") -- short weekday in guild mail lines like Wed, Dec 16 | very short, ~4 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_WED", "Wed") -- short weekday in guild mail lines like Wed, Dec 16 | very short, ~4 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_THU", "Thu") -- short weekday in guild mail lines like Wed, Dec 16 | very short, ~4 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_FRI", "Fri") -- short weekday in guild mail lines like Wed, Dec 16 | very short, ~4 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_SAT", "Sat") -- short weekday in guild mail lines like Wed, Dec 16 | very short, ~4 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_JAN", "Jan") -- short month in guild mail lines like Wed, Dec 16 | very short, ~5 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_FEB", "Feb") -- short month in guild mail lines like Wed, Dec 16 | very short, ~5 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_MAR", "Mar") -- short month in guild mail lines like Wed, Dec 16 | very short, ~5 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_APR", "Apr") -- short month in guild mail lines like Wed, Dec 16 | very short, ~5 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_JUN", "Jun") -- short month in guild mail lines like Wed, Dec 16 | very short, ~5 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_JUL", "Jul") -- short month in guild mail lines like Wed, Dec 16 | very short, ~5 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_AUG", "Aug") -- short month in guild mail lines like Wed, Dec 16 | very short, ~5 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_SEP", "Sep") -- short month in guild mail lines like Wed, Dec 16 | very short, ~5 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_OCT", "Oct") -- short month in guild mail lines like Wed, Dec 16 | very short, ~5 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_NOV", "Nov") -- short month in guild mail lines like Wed, Dec 16 | very short, ~5 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_DEC", "Dec") -- short month in guild mail lines like Wed, Dec 16 | very short, ~5 chars | event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_EVENTS_THIS_WEEK_DATES", "Events this week ({dates})") -- default guild mail subject, {dates} stays | one line, mail subject | weekly event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_SIGN_UP_IN_OUR_DISCORD_NOT", "Sign up in our Discord.\nNot in it yet? Join: {invite}") -- default guild mail footer, {invite} stays | no limit | weekly event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_THIS_WEEK_S_EVENTS", "[ {guild}: This week's events ]") -- default guild mail first line, {guild} stays | one line | weekly event schedule mail
ZO_CreateStringId("FURYSGUILDTOOLSET_FURY_VIOLET", "Fury violet") -- color choice in the mail look picker drop-down | short, ~15 chars | guild mail colors
ZO_CreateStringId("FURYSGUILDTOOLSET_SKY_BLUE", "Sky blue") -- color choice in the mail look picker drop-down | short, ~15 chars | guild mail colors
ZO_CreateStringId("FURYSGUILDTOOLSET_GREEN", "Green") -- color choice in the mail look picker drop-down | short, ~15 chars | guild mail colors
ZO_CreateStringId("FURYSGUILDTOOLSET_TEAL", "Teal") -- color choice in the mail look picker drop-down | short, ~15 chars | guild mail colors
ZO_CreateStringId("FURYSGUILDTOOLSET_RED", "Red") -- color choice in the mail look picker drop-down | short, ~15 chars | guild mail colors
ZO_CreateStringId("FURYSGUILDTOOLSET_ORANGE", "Orange") -- color choice in the mail look picker drop-down | short, ~15 chars | guild mail colors
ZO_CreateStringId("FURYSGUILDTOOLSET_PINK", "Pink") -- color choice in the mail look picker drop-down | short, ~15 chars | guild mail colors
ZO_CreateStringId("FURYSGUILDTOOLSET_WHITE", "White") -- drop-down choice (color list) in mail template window | tight, ~15 chars | guild events mail colors
ZO_CreateStringId("FURYSGUILDTOOLSET_SILVER", "Silver") -- drop-down choice (color list) in mail template window | tight, ~15 chars | guild events mail colors
ZO_CreateStringId("FURYSGUILDTOOLSET_NONE_NO_COLOR", "None (no color)") -- drop-down choice (color list) in mail template window | tight, ~15 chars | guild events mail colors
ZO_CreateStringId("FURYSGUILDTOOLSET_CALENDAR", "Calendar") -- drop-down choice (icon list) in mail template window | tight, ~18 chars | guild events mail icon
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILDS", "Guilds") -- drop-down choice (icon list) in mail template window | tight, ~18 chars | guild events mail icon
ZO_CreateStringId("FURYSGUILDTOOLSET_HERALDRY", "Heraldry") -- drop-down choice: mail icon list and History tab filter (heraldry buys) | tight, ~15 chars | guild heraldry
ZO_CreateStringId("FURYSGUILDTOOLSET_ACHIEVEMENT", "Achievement") -- drop-down choice (icon list) in mail template window | tight, ~18 chars | guild events mail icon
ZO_CreateStringId("FURYSGUILDTOOLSET_CHAMPION_STAR", "Champion star") -- drop-down choice (icon list) in mail template window | tight, ~18 chars | guild events mail icon
ZO_CreateStringId("FURYSGUILDTOOLSET_HOUSING", "Housing") -- drop-down choice (icon list) in mail template window | tight, ~18 chars | guild events mail icon
ZO_CreateStringId("FURYSGUILDTOOLSET_TANK_SHIELD", "Tank shield") -- drop-down choice (icon list) in mail template window | tight, ~18 chars | guild events mail icon
ZO_CreateStringId("FURYSGUILDTOOLSET_ALDMERI_BANNER", "Aldmeri banner") -- drop-down choice (icon list) in mail template window | tight, ~18 chars | guild events mail icon
ZO_CreateStringId("FURYSGUILDTOOLSET_DAGGERFALL_BANNER", "Daggerfall banner") -- drop-down choice (icon list) in mail template window | tight, ~18 chars | guild events mail icon
ZO_CreateStringId("FURYSGUILDTOOLSET_EBONHEART_BANNER", "Ebonheart banner") -- drop-down choice (icon list) in mail template window | tight, ~18 chars | guild events mail icon
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_ICON", "No icon") -- drop-down choice (icon list) in mail template window | tight, ~18 chars | guild events mail icon
ZO_CreateStringId("FURYSGUILDTOOLSET_SMALL", "Small") -- drop-down choice after prefix Size:, min 140 px | tight, ~10 chars | mail icon size
ZO_CreateStringId("FURYSGUILDTOOLSET_MEDIUM", "Medium") -- drop-down choice after prefix Size:, min 140 px | tight, ~10 chars | mail icon size
ZO_CreateStringId("FURYSGUILDTOOLSET_LARGE", "Large") -- drop-down choice after prefix Size:, min 140 px | tight, ~10 chars | mail icon size
ZO_CreateStringId("FURYSGUILDTOOLSET_BY_DAY_BRACKETS", "By day [brackets]") -- drop-down choice (Look) in mail template window, min 210 px | ~28 chars | guild events mail layout
ZO_CreateStringId("FURYSGUILDTOOLSET_BANNER_DAYS", "Banner days") -- drop-down choice (Look) in mail template window, min 210 px | ~28 chars | guild events mail layout
ZO_CreateStringId("FURYSGUILDTOOLSET_AGENDA", "Agenda") -- drop-down choice (Look) in mail template window, min 210 px | ~28 chars | guild events mail layout
ZO_CreateStringId("FURYSGUILDTOOLSET_TIME_FIRST", "Time first") -- drop-down choice (Look) in mail template window, min 210 px | ~28 chars | guild events mail layout
ZO_CreateStringId("FURYSGUILDTOOLSET_COMPACT_A_LINE_PER_DAY", "Compact (a line per day)") -- drop-down choice (Look) in mail template window, min 210 px | ~28 chars | guild events mail layout
ZO_CreateStringId("FURYSGUILDTOOLSET_ONE_LINE_PER_EVENT", "One line per event") -- drop-down choice (Look) in mail template window, min 210 px | ~28 chars | guild events mail layout
ZO_CreateStringId("FURYSGUILDTOOLSET_EMPTY_DAYS_SKIP", "Empty days: Skip") -- drop-down choice in mail template window, min 205 px | ~26 chars | guild events mail empty days
ZO_CreateStringId("FURYSGUILDTOOLSET_EMPTY_DAYS_NO_EVENTS", "Empty days: No events") -- drop-down choice in mail template window, min 205 px | ~26 chars | guild events mail empty days
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_EVENTS", "No events") -- text in the guild mail under an empty day | short, counts toward 700 chars | guild events mail
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_LEAVE_OUT", "Trader: Leave out") -- drop-down choice in mail template window, min 230 px | ~30 chars | guild trader line in events mail
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_UNDER_THE_HEADING", "Trader: Under the heading") -- drop-down choice in mail template window, min 230 px | ~30 chars | guild trader line in events mail
ZO_CreateStringId("FURYSGUILDTOOLSET_NONE_NO_TIME_ZONE_IN_THE", "None (no time zone in the mail)") -- drop-down choice (time zone list), min 180 px | ~30 chars | guild events mail time zone
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER", "Trader:") -- mail line label, joined as X .. space .. trader and place | short, counts toward 700 chars | guild trader
ZO_CreateStringId("FURYSGUILDTOOLSET_TIMES_ARE", "Times are ") -- mail fragment: X .. zone (Central, UTC) .. period | short, counts toward 700 chars | events mail time zone
ZO_CreateStringId("FURYSGUILDTOOLSET_ALL_RANKS", "All ranks") -- drop-down choice (rank picker) and To ranks cell in guild mail list | tight, ~15 chars | guild mail recipients
ZO_CreateStringId("FURYSGUILDTOOLSET_ALL_RANKS_2", "all ranks") -- fragment inside To: %s, %s and Guild mail sent to %s (%s), lower case | short | guild mail recipients
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GAME_SAID_NO", "the game said no (") -- fragment: X .. result code .. ) in a chat/status line | no limit | guild mail error
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_RE_NOT_IN_A_GUILD", "You're not in a guild.") -- chat line and status line in the panel | no limit | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_DON_T_HAVE_THE_GUILD", "You don't have the guild mail permission in %s (the guild's ranks settings: send and delete guild mail).") -- chat line, %s = guild name | no limit | guild mail rank permission
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_MAIL_IS_EMPTY_PASTE_THE", "The mail is empty. Paste the calendar first.") -- chat line | no limit | guild events mail
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_SUBJECT_IS_TOO_LONG_OF", "The subject is too long (%d of %d characters).") -- chat line, %d = length, %d = max | no limit | guild mail subject
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_MAIL_IS_TOO_LONG_OF", "The mail is too long (%d of %d characters). Shorten it, or pick Show: Next 7 days.") -- chat line, %d = length, %d = max; Show: Next 7 days names a drop-down | no limit | guild events mail
ZO_CreateStringId("FURYSGUILDTOOLSET_STILL_WAITING_FOR_THE_GAME_S", "Still waiting for the game's answer to the last send.") -- chat line | no limit | guild events mail
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_SUBJECT", "To: %s, %s\nSubject: %s|r\n\n%s|r") -- confirm dialog body: guild, ranks, subject, mail text | no limit | guild mail send
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_LAST_WEEKLY_MAIL_SENT_IS", "\n\nThe last weekly mail (sent %s) is deleted first.") -- appended to the confirm dialog body, %s = date like Dec 14 | no limit | guild events mail
ZO_CreateStringId("FURYSGUILDTOOLSET_ALREADY_HAS_GUILD_MAILS_THE_MOST", "%s already has %d guild mails, the most it can have. Delete one in the game's Guild > Guild Mail first.") -- chat line, %s = guild, %d = max mails; Guild > Guild Mail is the game menu | no limit | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_SEND_GUILD_MAIL", "Send guild mail?") -- confirm dialog title | one line, ~30 chars | guild mail send
ZO_CreateStringId("FURYSGUILDTOOLSET_SEND", "Send") -- confirm dialog button | ~12 chars, tight | sending mails
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_ANSWER_FROM_THE_GAME_ABOUT", "No answer from the game about the guild mail. Check Guild > Guild Mail, then try again.") -- chat/status line | no limit | guild mail send
ZO_CreateStringId("FURYSGUILDTOOLSET_COULDN_T_DELETE_LAST_WEEK_S", "Couldn't delete last week's mail: %s Sending the new one anyway.") -- chat line, %s = game error text ending in a period | no limit | guild events mail
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_MAIL_SENT_TO", "Guild mail sent to %s (%s)%s.") -- chat/status line, %s guild, (%s) ranks, last %s = optional deleted-mail fragment | no limit | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_LAST_WEEK_S_MAIL_DELETED", ", last week's mail deleted") -- fragment appended inside Guild mail sent to %s (%s)%s. | short | guild events mail
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_MAIL_WASN_T_SENT", "The guild mail wasn't sent: ") -- chat/status line, joined as X .. game error text | no limit | guild mail send
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_GUILD_MAIL_PERMISSION", " (no guild mail permission)|r") -- fragment after a guild name in a guild drop-down, dimmed | ~30 chars | guild mail permission
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_THAT_GETS_THE_MAIL", "The guild that gets the mail. Guilds where your rank can't send guild mail are dimmed. Each guild has its own template, ranks and reminder.") -- hover tip | long, wraps | guild events mail
ZO_CreateStringId("FURYSGUILDTOOLSET_WHO_GETS_THE_MAIL_ALL_RANKS", "Who gets the mail: All ranks, or only the ranks you tick. Remembered for each guild.") -- hover tip | long, wraps | guild events mail
ZO_CreateStringId("FURYSGUILDTOOLSET_EMPTIES_THE_PASTE_AND_THE_MAIL", "Empties the paste and the mail. The template and the reminder stay.") -- hover tip of the Clear button | long, wraps | guild events mail
ZO_CreateStringId("FURYSGUILDTOOLSET_SEND_GUILD_MAIL_2", "Send guild mail") -- footer button, width 170 px (font shrinks to 13) | ~20 chars | guild mail send
ZO_CreateStringId("FURYSGUILDTOOLSET_ASKS_FIRST_THEN_SENDS_THE_MAIL", "Asks first, then sends the mail to the guild and ranks picked, with the game's guild mail. The last weekly mail the Toolset sent in that guild is deleted first. Mails you wrote yourself are never touched. A guild can have 5 guild mails at a time; each lasts 14 days.") -- hover tip of the Send guild mail button | long, wraps | guild events mail
ZO_CreateStringId("FURYSGUILDTOOLSET_OK_YOU_CAN_SEND_GUILD_MAIL", "|c5EE6A0OK:|r you can send guild mail in ") -- status line in the panel footer, joined as X .. guild name .. period | no hard limit | guild mail permission
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_PERMISSION_YOUR_RANK_CAN_T", "|cFFA45CNo permission:|r your rank can't send guild mail in ") -- status line in the panel footer, joined as X .. guild name .. period | no hard limit | guild mail permission
ZO_CreateStringId("FURYSGUILDTOOLSET_LAST_WEEK_S_MAIL_SENT_IS", "Last week's mail (sent %s) is deleted when you send.") -- status line in the panel footer, %s = date like Dec 14 | no hard limit | guild events mail
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_MAILS_OF", "Guild mails: %d of %d.") -- status line in the panel footer, %d of %d | short | guild mail count
ZO_CreateStringId("FURYSGUILDTOOLSET_SENDING", "|cFFC857Sending...|r") -- status line in the panel footer | short | guild mail send
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_EVENTS_FOUND_IN_THE_PASTE", "No events found in the paste. On the sesh calendar page, copy from the first day number down to the last event, then Ctrl+V here.") -- chat line; sesh is a Discord calendar bot | no limit | guild events calendar paste
ZO_CreateStringId("FURYSGUILDTOOLSET_NONE_OF_THE_EVENTS_READ_ARE", "None of the %d events read are in the next 7 days. Pick Show: Everything pasted to use them all.") -- chat line, %d = events; Show: Everything pasted names a drop-down | no limit | guild events mail
ZO_CreateStringId("FURYSGUILDTOOLSET_N1_PASTE_THE_SESH_CALENDAR", "1. Paste the sesh calendar") -- section header in Weekly mail view, left column 430 px | one line, ~40 chars | guild events calendar
ZO_CreateStringId("FURYSGUILDTOOLSET_ON_THE_SESH_CALENDAR_PAGE_SELECT", "On the sesh calendar page, select from the first day number down to the last event, copy (Ctrl+C) and paste it here (Ctrl+V). Each day number, event name and time is read, and the mail on the right is written right away.") -- placeholder/hover tip of the paste box | long, wraps | guild events calendar paste
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTES_AT_THE_TOP", "Notes at the top") -- small header above the notes box, shares 430 px line with a hint | ~20 chars | guild events mail notes
ZO_CreateStringId("FURYSGUILDTOOLSET_THIS_WEEK_ONLY_ONE_PER_LINE", "this week only, one per line") -- small dim hint, right-aligned on the same line as Notes at the top | ~32 chars | guild events mail notes
ZO_CreateStringId("FURYSGUILDTOOLSET_LINES_FOR_THE_TOP_OF_THIS", "Lines for the top of this week's mail, like \"Special: Holiday screenshot hunt (see Discord)\". The word before the colon is colored. Not saved in the template, so old notes don't hang around: Clear empties them. The mail is written again as you type.") -- placeholder/hover tip of the notes box | long, wraps | guild events mail notes
ZO_CreateStringId("FURYSGUILDTOOLSET_N3_REMINDER", "3. Reminder") -- section header in Weekly mail view, left column 430 px | one line, ~20 chars | mail reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_A_POP_UP_ONLY_NEVER_SENDS", "a pop-up only, never sends") -- small dim hint, right-aligned on the header line 3. Reminder | ~30 chars | mail reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_N2_THE_GUILD_MAIL", "2. The guild mail") -- section header over the mail column, shares the line with a char counter | ~25 chars | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_MAIL_S_SUBJECT_FILLED_FROM", "The mail's subject, filled from the template when you paste; you can change it.") -- placeholder/hover tip of the subject box | long, wraps | guild mail subject
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_MAIL_AS_IT_WILL_GO", "The mail as it will go out, written when you paste; you can change it (a new paste or note writes it again). A guild mail holds ") -- placeholder/hover tip of the mail box, joined as X .. 700 .. characters. | long, wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_CHARACTERS_3", " characters.") -- fragment ending a hover tip: ... holds N .. X (mail box tip and chat line tip) | short | character limit
ZO_CreateStringId("FURYSGUILDTOOLSET_EDIT_TEMPLATE", "Edit template") -- button, 150 x 28 px (font shrinks to 13) | ~20 chars | guild events mail template
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_MAIL_TEMPLATE_FOR_THIS_GUILD", "The mail template for this guild: the subject, the time zone written after each time, the last lines and your Discord invite.") -- hover tip of the Edit template button | long, wraps | guild events mail template
ZO_CreateStringId("FURYSGUILDTOOLSET_PREVIEW", "Preview") -- button 120 x 28 px (font shrinks to 13), also preview dialog title | ~14 chars | guild events mail
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOWS_THE_MAIL_WITH_ITS_COLORS", "Shows the mail with its colors and icon, the way the game will show it.") -- hover tip of the Preview button | long, wraps | guild events mail
ZO_CreateStringId("FURYSGUILDTOOLSET_X_TOO_LONG", "|cFF6B86X too long: %d / %d|r") -- counter label top right of mail box, %d / %d characters | short, ~20 chars | guild mail length
ZO_CreateStringId("FURYSGUILDTOOLSET_OK_2", "|c5EE6A0OK|r %d / %d") -- counter label top right of mail box, %d / %d characters | short, ~16 chars | guild mail length
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTHING_TO_PREVIEW_YET_PASTE_THE", "Nothing to preview yet: paste the calendar first.") -- chat line | no limit | guild events mail
ZO_CreateStringId("FURYSGUILDTOOLSET_SEND_2", "Send...") -- button in the preview dialog (opens send confirm) | ~14 chars | guild events mail
ZO_CreateStringId("FURYSGUILDTOOLSET_NEXT_7_DAYS", "Next 7 days") -- drop-down choice after prefix Show: | ~20 chars | guild events mail range
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYTHING_PASTED", "Everything pasted") -- drop-down choice after prefix Show: | ~20 chars | guild events mail range
ZO_CreateStringId("FURYSGUILDTOOLSET_NEXT_7_DAYS_ONLY_EVENTS_FROM", "Next 7 days: only events from today to the same day next week go in the mail, so pasting a whole month still makes one week. Everything pasted: all of them.") -- hover tip of the Show drop-down | long, wraps | guild events mail range
ZO_CreateStringId("FURYSGUILDTOOLSET_REPEAT", "Repeat: ") -- drop-down prefix, joined as X .. Off/Every week/Every month, min 200 px | ~12 chars | mail reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_OFF_3", "Off") -- drop-down choice: reminder repeat and LAM status bar dropdown | tight, ~10 chars | reminder, status bar
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERY_WEEK", "Every week") -- drop-down choice after prefix Repeat: | ~15 chars | mail reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERY_MONTH", "Every month") -- drop-down choice after prefix Repeat: | ~15 chars | mail reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_A_POP_UP_THAT_REMINDS_YOU", "A pop-up that reminds you to send the mail: every week on a day, or every month on a date. It never sends anything by itself. Set for each guild.") -- hover tip of the Repeat drop-down | long, wraps | mail reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_LAST_DAY", "Last day") -- drop-down choice after the numbers 1st..28th (day of month) | ~14 chars | mail reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_ON_3", "On: ") -- drop-down prefix, joined as X .. weekday or day of month, min 200 px | ~6 chars | mail reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_DATE_EACH_MONTH_THE_28TH", "The date each month. The 28th is the last number offered so no month is skipped; Last day is the month's last day.") -- hover tip of the On drop-down (monthly) | long, wraps | mail reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_DAY_EACH_WEEK", "The day each week.") -- hover tip of the On drop-down (weekly) | long, wraps | mail reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_AT", "At: ") -- drop-down prefix, joined as X .. hour, min 120 px | ~6 chars | mail reminder time
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_TIME_YOUR_OWN_CLOCK_IF", "The time, your own clock. If you aren't logged in then, it shows at your next login.") -- hover tip of the At drop-down | long, wraps | mail reminder time
ZO_CreateStringId("FURYSGUILDTOOLSET_BUILT_FROM_THE_MAIL_TEMPLATE_FOR", "Built from the mail template for ") -- small dim note at bottom left, joined as X .. guild name | ~40 chars before buttons | guild events mail template
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_GUILD", "your guild") -- fallback for a guild name after Built from the mail template for / Mail template: | short | guild
ZO_CreateStringId("FURYSGUILDTOOLSET_SUBJECT_2", "Subject") -- row label in template window; also column header (320 px) in guild mail list | ~12 chars | guild mail subject
ZO_CreateStringId("FURYSGUILDTOOLSET_DATES_BECOMES_THE_WEEK_S_DATES", "{dates} becomes the week's dates, like Dec 14-19.") -- placeholder/hover tip of the subject box; {dates} is code | long, wraps | guild events mail template
ZO_CreateStringId("FURYSGUILDTOOLSET_TIME_ZONE", "Time zone") -- row label left of a drop-down in template window | tight, ~14 chars | guild events mail time zone
ZO_CreateStringId("FURYSGUILDTOOLSET_LAST_LINES", "Last lines") -- row label left of a text box in template window | tight, ~14 chars | guild events mail footer
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_LINES_AT_THE_END_OF", "The lines at the end of the mail. {invite} becomes your Discord invite; a line with {invite} is left out while the invite is empty.") -- placeholder/hover tip of the last lines box; {invite} is code | long, wraps | guild events mail footer
ZO_CreateStringId("FURYSGUILDTOOLSET_DISCORD_INVITE", "Discord invite") -- row label left of a text box in template window | tight, ~16 chars | Discord invite link
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_DISCORD_INVITE_LIKE_DISCORD_GG", "Your Discord invite, like discord.gg/abc123 (shorter is easier to type: mail text can't be clicked). Set the invite to never expire in Discord. Leave it empty and its line is left out.") -- placeholder/hover tip of the Discord invite box | long, wraps | Discord invite link
ZO_CreateStringId("FURYSGUILDTOOLSET_HEADING_LINE", "Heading line") -- row label left of a text box in template window | tight, ~16 chars | guild events mail heading
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_FIRST_LINE_OF_THE_MAIL", "The first line of the mail, in the heading color. {guild} becomes the guild's name. Leave it empty for no heading.") -- placeholder/hover tip of the heading box; {guild} is code | long, wraps | guild events mail heading
ZO_CreateStringId("FURYSGUILDTOOLSET_LOOK", "Look") -- row label left of drop-downs in template window | tight, ~14 chars | guild events mail layout
ZO_CreateStringId("FURYSGUILDTOOLSET_COLORS", "Colors") -- row label left of drop-downs in template window | tight, ~14 chars | guild events mail colors
ZO_CreateStringId("FURYSGUILDTOOLSET_ICON", "Icon") -- row label left of drop-downs in template window | tight, ~14 chars | guild events mail icon
ZO_CreateStringId("FURYSGUILDTOOLSET_DATES_THE_WEEK_S_DATES_GUILD", "{dates} = the week's dates.  {guild} = the guild's name.  {invite} = the Discord invite.  A line whose field is empty is left out.  Colors and the icon count toward the 700 characters.  Saved for this guild.") -- small dim hint under template fields; {dates} {guild} {invite} are code | full width, wraps | mail template
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVE", "Save") -- button 130 x 28 px (font shrinks to 13); also confirm dialog button | ~14 chars | save template / guild texts
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVES_THE_TEMPLATE_FOR_THIS_GUILD", "Saves the template for this guild and writes the mail again from the paste.") -- hover tip of the Save button | long, wraps | guild events mail template
ZO_CreateStringId("FURYSGUILDTOOLSET_CLOSE_WITHOUT_SAVING", "Close without saving.") -- hover tip of the Cancel button | long, wraps | guild events mail template
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_TEMPLATE", "Mail template: ") -- window title, joined as X .. guild name | one line, ~40 chars | guild events mail template
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_THE_EVENTS_ARE_LAID_OUT", "How the events are laid out. By day: a [Wednesday, Dec 16] header with the day's events under it. Banner days: == WEDNESDAY, DEC 16 == headers. Agenda: the day's name, its events indented under it. Time first: 8 PM  -  Wed Dec 16  -  Event. Compact: one line per day, its events joined with /. One line per event: Wed Dec 16, 8 PM Central - Event. All but the last say the time zone once, at the end.") -- hover tip of the Look drop-down; examples show the mail output | long, wraps | guild events mail layout
ZO_CreateStringId("FURYSGUILDTOOLSET_DAYS_WITH_NO_EVENTS_EVERY_DAY", "Days with no events (every day the paste covers): leave them out, or show them with \"No events\" so the mail covers the whole week. Each shown empty day costs about 25 of the 700 characters.") -- hover tip of the empty days drop-down | long, wraps | guild events mail empty days
ZO_CreateStringId("FURYSGUILDTOOLSET_A_TRADER_LINE_UNDER_THE_HEADING", "A Trader: line under the heading with this week's guild trader and where it is, as the guild's Home page shows it (Zulgozu in Daggerfall). No trader this week: no line.") -- hover tip of the trader drop-down | long, wraps | guild trader line in events mail
ZO_CreateStringId("FURYSGUILDTOOLSET_HEADING", "Heading: ") -- drop-down prefix, joined as X .. color name, min 205 px | ~14 chars | mail heading color
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_COLOR_OF_THE_HEADING_LINE", "The color of the heading line, the day headers and the subject. The last lines are always dimmed gray. Every color costs the same characters.") -- hover tip of the heading color drop-down | long, wraps | guild events mail colors
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTES", "Notes: ") -- drop-down prefix, joined as X .. color name, min 205 px | ~12 chars | mail note color
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_COLOR_OF_A_NOTE_S", "The color of a note's label at the top of the mail, the word before the colon (Special:).") -- hover tip of the note color drop-down | long, wraps | guild events mail colors
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_PICTURE_IN_FRONT_OF_THE", "The picture in front of the heading line. An icon costs about 50 of the 700 characters.") -- hover tip of the icon drop-down | long, wraps | guild events mail icon
ZO_CreateStringId("FURYSGUILDTOOLSET_SIZE", "Size: ") -- drop-down prefix, joined as X .. Small/Medium/Large, min 140 px | ~8 chars | mail icon size
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_BIG_THE_ICON_IS_DRAWN", "How big the icon is drawn in the mail: Small, Medium or Large.") -- hover tip of the icon size drop-down | long, wraps | guild events mail icon
ZO_CreateStringId("FURYSGUILDTOOLSET_WRITTEN_AFTER_EACH_TIME_IN_THE", "Written after each time in the mail (8 PM Central). Use the zone the sesh page showed the times in.") -- hover tip of the time zone drop-down | long, wraps | guild events mail time zone
ZO_CreateStringId("FURYSGUILDTOOLSET_OPEN_4", "Open") -- button 100 x 28 px in reminder pop-up (font shrinks to 13); also Command Center action | ~12 chars | open a view
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_WEEKLY_MAIL_VIEW_FOR", "Opens the Weekly mail view for this guild.") -- hover tip of the Open button in the reminder pop-up | long, wraps | mail reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_SKIP_THIS_TIME", "Skip this time") -- button 150 x 28 px in reminder pop-up (font shrinks to 13) | ~20 chars | mail reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_MAIL_THIS_TIME_THE_REMINDER", "No mail this time. The reminder comes back next time.") -- hover tip of the Skip this time button | long, wraps | mail reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_LATER_TODAY", "Later today") -- button 130 x 28 px in reminder pop-up (font shrinks to 13) | ~17 chars | mail reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_ASKS_AGAIN_IN_2_HOURS", "Asks again in 2 hours.") -- hover tip of the Later today button | long, wraps | mail reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_EVENTS_MAIL_IS_DUE", "the events mail is due") -- fragment: fills the first %s of Weekly events mail: %s. (monthly reminder) | short | mail reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_IT_S", "it's ") -- fragment: X .. weekday name, fills the first %s of Weekly events mail: %s. | short | mail reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_WEEKLY_EVENTS_MAIL_TIME_TO_SEND", "Weekly events mail: %s. Time to send the events mail to %s.") -- reminder pop-up text, 408 px wide, wraps; %s = when, %s = guild | long, wraps | mail reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_ABOUT_US_AND_MOTD", "About us and MOTD") -- view picker label in Guild info tab | tight, ~25 chars | guild home texts
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_MESSAGE_OF_THE_DAY_AND", "The message of the day and About us (the game's Guild home), read and edit, with the guild's members, trader, keep and applications.") -- hover tip of the view picker entry | long, wraps | guild home texts
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_FINDER_LISTING", "Guild finder listing") -- view picker label in Guild info tab | tight, ~25 chars | guild finder
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYTHING_IN_THE_GAME_S_GUILD", "Everything in the game's Guild listing screen: listed or not, focus, activities, roles, personality, language, CP, play hours, headline and message.") -- hover tip of the view picker entry | long, wraps | guild finder
ZO_CreateStringId("FURYSGUILDTOOLSET_RANKS_AND_PERMISSIONS", "Ranks and permissions") -- view picker label in Guild info tab | tight, ~25 chars | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_A_RANK_THEN_SEE_EVERY", "Pick a rank, then see every permission it has, each with a check box. Click one to turn it on or off; Edit rank for its name, icon, place, a new rank below it, or deleting it.") -- hover tip of the view picker entry; Edit rank is a button name | long, wraps | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_THERE_S_NOTHING_TO_POST", "There's nothing to post.") -- chat line | no limit | guild chat post
ZO_CreateStringId("FURYSGUILDTOOLSET_TOO_LONG_FOR_ONE_CHAT_LINE", "Too long for one chat line: cut to %d characters.") -- chat line, %d = max chars | no limit | guild chat post
ZO_CreateStringId("FURYSGUILDTOOLSET_RANKS_SAVED_IN", "Ranks saved in %s: %s") -- chat line, %s = guild, %s = what changed | no limit | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_RANKS_IN_WEREN_T_SAVED", "The ranks in %s weren't saved: %s") -- chat line, %s = guild, %s = game error | no limit | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_MESSAGE_OF_THE_DAY", "Message of the day") -- box header in Guild info; also %s in confirm text and lowercased in Save X? title | ~25 chars | guild MOTD
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_MEMBERS_SEE_AT_THE_TOP", "What members see at the top of the guild window. Saving needs the Edit Message of the Day rank permission.") -- placeholder/hover tip of the MOTD box | long, wraps | guild MOTD
ZO_CreateStringId("FURYSGUILDTOOLSET_ABOUT_US", "About us") -- box header in Guild info; also %s in confirm text and lowercased in Save X? title | ~20 chars | guild About us
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_S_ABOUT_US_THE", "The guild's About us (the game's Guild home calls it Background Information). Saving needs the Edit About Us rank permission.") -- placeholder/hover tip of the About us box | long, wraps | guild About us
ZO_CreateStringId("FURYSGUILDTOOLSET_NONE_CLAIMED", "none claimed") -- value after Keep in the info line (keep = AvA castle) | short | guild keep
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_ONLINE", "|c5CC2FFMembers|r %d / %d (%d online%s)") -- info line part, members %d / max %d (%d online, optional invited part) | ~40 chars | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITED_3", " invited") -- fragment: , .. number .. X inside the members info | short | guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_2", "|c5CC2FFTrader|r ") -- info line label, joined as X .. trader name | short | guild trader
ZO_CreateStringId("FURYSGUILDTOOLSET_NONE_THIS_WEEK", "none this week") -- value after Trader label (info line, Trader week text) | short | guild trader
ZO_CreateStringId("FURYSGUILDTOOLSET_KEEP", "|c5CC2FFKeep|r ") -- info line label, joined as X .. keep name (AvA castle) | short | guild keep
ZO_CreateStringId("FURYSGUILDTOOLSET_PENDING_APPLICATIONS", "|c5CC2FFPending applications|r ") -- info line label, joined as X .. number | ~25 chars | guild finder applications
ZO_CreateStringId("FURYSGUILDTOOLSET_MESSAGE_OF_THE_DAY_IS_READ", "Message of the day is read-only: your rank needs Edit Message of the Day.") -- note line under the boxes; names the game rank permission | wraps | guild MOTD permission
ZO_CreateStringId("FURYSGUILDTOOLSET_ABOUT_US_IS_READ_ONLY_YOUR", "About us is read-only: your rank needs Edit About Us.") -- note line under the boxes; names the game rank permission | wraps | guild About us permission
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_CHANGE", "Your rank in %s can't change this (it needs %s).") -- chat line, %s = guild, %s = permission name | no limit | guild rank permission
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTHING_CHANGED", "Nothing changed.") -- chat line | no limit | guild texts / listing
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVE_2", "Save ") -- confirm title fragment: X .. lowercased MOTD/About us name (German keeps capitals) .. ? | one line, ~30 chars | guild home texts
ZO_CreateStringId("FURYSGUILDTOOLSET_FOR_AS_EVERYONE_WILL_SEE_IT", "%s for %s, as everyone will see it:\n\n%s|r") -- confirm dialog body, %s = MOTD/About us, %s = guild, then the text | no limit | guild home texts
ZO_CreateStringId("FURYSGUILDTOOLSET_EMPTY", "(empty)") -- placeholder for an empty text in confirm dialogs | short | guild texts
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVED_FOR", "%s saved for %s.") -- chat line, %s = MOTD/About us, %s = guild | no limit | guild home texts
ZO_CreateStringId("FURYSGUILDTOOLSET_POST_MOTD_IN_GUILD_CHAT", "Post MOTD in guild chat") -- footer button, auto width (font shrinks to 13) | ~25 chars | guild MOTD chat
ZO_CreateStringId("FURYSGUILDTOOLSET_PUTS_THE_MESSAGE_OF_THE_DAY", "Puts the message of the day in this guild's chat box, so you can press Enter. Nothing is sent by itself. One chat line holds ") -- hover tip, joined as X .. number .. characters. | long, wraps | guild MOTD chat
ZO_CreateStringId("FURYSGUILDTOOLSET_RELEASE_KEEP_OWNERSHIP", "Release keep ownership") -- footer button, auto width (font shrinks to 13) | ~25 chars | guild keep (AvA)
ZO_CreateStringId("FURYSGUILDTOOLSET_GIVES_UP_THE_KEEP_YOUR_GUILD", "Gives up the keep your guild claimed, like the game's Release Ownership button. The game asks first.") -- hover tip of the release keep button | long, wraps | guild keep (AvA)
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVE_ABOUT_US", "Save About us") -- footer button, auto width (font shrinks to 13) | ~18 chars | guild About us
ZO_CreateStringId("FURYSGUILDTOOLSET_ASKS_FIRST_THEN_SAVES_ABOUT_US", "Asks first, then saves About us for the guild.") -- hover tip of the Save About us button | long, wraps | guild About us
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVE_MOTD", "Save MOTD") -- footer button, auto width (font shrinks to 13) | ~14 chars | guild MOTD
ZO_CreateStringId("FURYSGUILDTOOLSET_ASKS_FIRST_THEN_SAVES_THE_MESSAGE", "Asks first, then saves the message of the day for the guild.") -- hover tip of the Save MOTD button | long, wraps | guild MOTD
ZO_CreateStringId("FURYSGUILDTOOLSET_UNDO_CHANGES", "Undo changes") -- footer button, auto width (font shrinks to 13) | ~18 chars | guild texts / listing
ZO_CreateStringId("FURYSGUILDTOOLSET_PUTS_BACK_THE_TEXT_THE_GAME", "Puts back the text the game has now, in both boxes.") -- hover tip of the Undo changes button | long, wraps | guild home texts
ZO_CreateStringId("FURYSGUILDTOOLSET_LISTING", "Listing") -- section header in Guild finder listing view, left column 440 px | ~30 chars | guild finder
ZO_CreateStringId("FURYSGUILDTOOLSET_MINIMUM_CP", "Minimum CP") -- label left of a small number box | ~14 chars | guild finder champion points
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_LOWEST_CHAMPION_POINTS_AN_APPLICANT", "The lowest champion points an applicant needs. 0 = anyone.") -- placeholder/hover tip of the Minimum CP box | long, wraps | guild finder champion points
ZO_CreateStringId("FURYSGUILDTOOLSET_HEADLINE", "Headline") -- section header over the headline box, shares line with a counter | ~20 chars | guild finder
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_SHORT_LINE_UNDER_THE_GUILD", "The short line under the guild's name in the guild finder.") -- placeholder/hover tip of the headline box | long, wraps | guild finder
ZO_CreateStringId("FURYSGUILDTOOLSET_RECRUITMENT_MESSAGE", "Recruitment message") -- section header over the message box, shares line with a counter | ~25 chars | guild finder
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_S_DESCRIPTION_IN_THE", "The guild's description in the guild finder.") -- placeholder/hover tip of the message box | long, wraps | guild finder
ZO_CreateStringId("FURYSGUILDTOOLSET_LISTED", "Listed: ") -- drop-down prefix, joined as X .. Listed/Not listed (game text), min 300 px | ~12 chars | guild finder status
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GAME_S_RECRUITMENT_STATUS_LISTED", "The game's Recruitment status: Listed shows the guild in the guild finder, Not listed hides it.") -- hover tip of the Listed drop-down | long, wraps | guild finder status
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIN_FOCUS", "Main focus: ") -- drop-down prefix, joined as X .. game focus name, min 300 px | ~18 chars | guild finder focus
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_THE_GUILD_IS_MAINLY_ABOUT", "What the guild is mainly about. Some focuses tick their activity too (Trading, Roleplaying, PvP, Questing, Crafting), as in the game.") -- hover tip of the Main focus drop-down; names game focus values | long, wraps | guild finder focus
ZO_CreateStringId("FURYSGUILDTOOLSET_SECOND_FOCUS", "Second focus: ") -- drop-down prefix, joined as X .. game focus name, min 300 px | ~20 chars | guild finder focus
ZO_CreateStringId("FURYSGUILDTOOLSET_A_SECOND_FOCUS_OR_NONE", "A second focus, or None.") -- hover tip of the Second focus drop-down | long, wraps | guild finder focus
ZO_CreateStringId("FURYSGUILDTOOLSET_NONE_2", "None") -- drop-down choice in Activities and Roles wanted multi-select lists | tight, ~10 chars | guild finder
ZO_CreateStringId("FURYSGUILDTOOLSET_ACTIVITIES", "Activities: ") -- drop-down prefix, joined as X .. picked activities, min 300 px | ~14 chars | guild finder activities
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_THE_GUILD_DOES_THE_ACTIVITY", "What the guild does. The activity of a main or second focus is ticked when you save, as in the game.") -- hover tip of the Activities drop-down | long, wraps | guild finder activities
ZO_CreateStringId("FURYSGUILDTOOLSET_ROLES_WANTED", "Roles wanted: ") -- drop-down prefix, joined as X .. Tank/Healer/DD, min 300 px | ~16 chars | guild finder roles
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_ROLES_THE_GUILD_IS_LOOKING", "The roles the guild is looking for.") -- hover tip of the Roles wanted drop-down | long, wraps | guild finder roles
ZO_CreateStringId("FURYSGUILDTOOLSET_PERSONALITY", "Personality: ") -- drop-down prefix, joined as X .. game value, min 300 px | ~16 chars | guild finder personality
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_THE_GUILD_PLAYS", "How the guild plays.") -- hover tip of the Personality drop-down | long, wraps | guild finder personality
ZO_CreateStringId("FURYSGUILDTOOLSET_LANGUAGE", "Language: ") -- drop-down prefix, joined as X .. language, min 300 px | ~12 chars | guild finder language
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_S_LANGUAGE", "The guild's language.") -- hover tip of the Language drop-down | long, wraps | guild finder language
ZO_CreateStringId("FURYSGUILDTOOLSET_PLAY_HOURS_FROM", "Play hours from: ") -- drop-down prefix, joined as X .. hour, min 216 px | ~18 chars | guild finder play hours
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN_THE_GUILD_MOSTLY_PLAYS_ON", "When the guild mostly plays, on your PC's clock (the game shows each player their own time).") -- hover tip of the play hours drop-down | long, wraps | guild finder play hours
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_4", "to: ") -- prefix of the play hours end drop-down (Guild tab, finder form) | tight, ~5 chars | guild finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN_THE_GUILD_S_PLAY_HOURS", "When the guild's play hours end, on your PC's clock.") -- hover tip of the play hours end drop-down | long, wraps | guild finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_READ_ONLY_YOUR_RANK_IN", "Read-only: your rank in ") -- fragment: WARN .. X .. guild name .. Y, note under the finder form | wraps | guild finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_NEEDS_EDIT_RECRUITMENT_TO_CHANGE_THE", " needs Edit Recruitment to change the listing.|r") -- fragment: joined after X .. guild name, note under the finder form | wraps | guild finder listing (permission name)
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_HAVE_CHANGES_THAT_AREN_T", "|cFFC857You have changes that aren't saved.|r") -- note under the finder form, unsaved changes | wraps | guild finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_CHANGE_2", "Your rank in %s can't change the listing (it needs Edit Recruitment).") -- chat line, %s = guild name | no limit | guild finder listing (permission name)
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVE_GUILD_FINDER_LISTING", "Save guild finder listing?") -- confirm dialog title | one line, ~35 chars | guild finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVE_THE_GUILD_FINDER_LISTING_OF", "Save the guild finder listing of %s?\n\nListed: %s\nHeadline: %s|r") -- confirm dialog text, %s = guild, listed yes/no, headline | wraps | guild finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_HEADLINE_IS_TOO_LONG", "the headline is too long") -- chat line part, joined into a list of problems | no limit | guild finder listing text length
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_MESSAGE_IS_TOO_LONG", "the message is too long") -- chat line part, joined into a list of problems | no limit | guild finder listing text length
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_FINDER_LISTING_OF", "Guild finder listing of %s: %s.") -- chat line, %s = guild, %s = result/problems | no limit | guild finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVED_BUT_CAN_T_BE_LISTED", "Saved, but %s can't be listed until it has: %s.") -- chat line, %s = guild, %s = missing fields list | no limit | guild finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_FINDER_LISTING_SAVED_FOR", "Guild finder listing saved for %s.") -- chat line, %s = guild name | no limit | guild finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_LISTING_OF_IS_COPIED_INTO", "The listing of %s is copied into the form for %s. Nothing is saved until you click Save listing.") -- chat line, %s = source guild, %s = target guild | no limit | guild finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_COPY_LISTING_FROM", "Copy listing from") -- footer button that opens a guild menu (Guild tab) | Fury button, shrinks ~20-30% | guild finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_FILLS_THE_FORM_FROM_ANOTHER_OF", "Fills the form from another of your guilds' listings (all but Listed). Nothing is saved until you click Save listing.") -- hover tip of Copy listing from button | long, wraps | guild finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_PUT_GUILD_LINK_IN_CHAT", "Put guild link in chat") -- footer button (Guild tab, finder view) | Fury button, shrinks ~20-30% | guild finder listing chat link
ZO_CreateStringId("FURYSGUILDTOOLSET_PUTS_THE_GAME_S_CLICKABLE_GUILD", "Puts the game's clickable guild finder link for this guild in the chat box, the same link the game's Link in Chat makes. Only while the guild is listed and has room.") -- hover tip of Put guild link in chat button | long, wraps | guild finder listing chat link
ZO_CreateStringId("FURYSGUILDTOOLSET_ISN_T_LISTED_IN_THE_GUILD", "%s isn't listed in the guild finder, so there's no link to share.") -- chat line, %s = guild name | no limit | guild finder listing chat link
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_FULL_SO_THE_GAME_MAKES", "%s is full, so the game makes no link for it.") -- chat line, %s = guild name | no limit | guild finder listing chat link
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVE_LISTING", "Save listing") -- footer button, main action of finder view | Fury button, shrinks ~20-30% | guild finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_ASKS_FIRST_THEN_SAVES_EVERY_FIELD", "Asks first, then saves every field of the listing at once.") -- hover tip of Save listing button | long, wraps | guild finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_PUTS_BACK_THE_LISTING_THE_GAME", "Puts back the listing the game has now.") -- hover tip of the revert/reload listing button | long, wraps | guild finder listing
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_EDIT", "Your rank in %s can't edit ranks.") -- chat line, %s = guild name | no limit | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_STILL_WAITING_FOR_THE_GAME_S_2", "Still waiting for the game's answer about the last rank change.") -- chat line | no limit | guild ranks and permissions (save pending)
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_ANSWER_FROM_THE_GAME_ABOUT_2", "No answer from the game about the ranks in %s. Check Guild > Ranks.") -- chat line, %s = guild; Guild > Ranks is the game menu path | no limit | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GAME_DIDN_T_TAKE_THE_2", "The game didn't take the rank change in %s.") -- chat line, %s = guild name | no limit | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_THAT_RANK_IS_GONE", "That rank is gone.") -- chat line | no limit | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_FOR_IN", "%s %s for %s in %s?") -- confirm dialog text, %s = Turn on/off, permission, rank, guild | wraps | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_IT_NEEDS_THESE_SO_THEY_ARE", "\n\nIt needs these, so they are turned on too: ") -- fragment: added to confirm text, then a comma list of permissions | wraps | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_BANK_HISTORY_PERMISSIONS_GO_WITH", "\n\nThe bank history permissions go with it, as in the game.") -- fragment: added to confirm text | wraps | guild ranks and permissions (bank gold view)
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYONE_AT_THIS_RANK_GETS_THE", "\n\nEveryone at this rank gets the change at once.") -- fragment: added to confirm text | wraps | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_TURN_PERMISSION_ON", "Turn permission on?") -- confirm dialog title | one line, ~35 chars | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_TURN_PERMISSION_OFF", "Turn permission off?") -- confirm dialog title | one line, ~35 chars | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_FOR", "%s %s for %s.") -- chat line, %s = permission, on/off word, rank | no limit | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_ON_4", "on") -- single word: on/off state, inserted into chat line and row tooltip | tiny, one word | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_RANK_NAME", "Rank name") -- default text in the rank name edit box of a dialog | ~30 chars | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_RENAME", "Rename...") -- right-click menu entry on a rank | menu, ~30 chars | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_RENAME_RANK", "Rename rank") -- dialog title for renaming a rank | one line, ~35 chars | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_A_NEW_NAME_FOR", "A new name for ") -- fragment: dialog text X .. rank name | wraps | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_RENAME_RANK_2", "Rename rank?") -- confirm dialog title | one line, ~35 chars | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_RENAME_TO_IN", "Rename %s to %s in %s?") -- confirm dialog text, %s = old name, new name, guild | wraps | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_RENAME_2", "Rename") -- confirm dialog button | dialog button, ~15 chars | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_NOW", " is now ") -- fragment: chat line old name .. X .. new name | no limit | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_CHANGE_ICON", "Change icon") -- right-click menu entry, opens icon submenu | menu, ~30 chars | guild ranks and permissions icon
ZO_CreateStringId("FURYSGUILDTOOLSET_MOVE_UP_ASKS_FIRST", "Move up (asks first)") -- right-click menu entry on a rank | menu, ~30 chars | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_MOVE_DOWN_ASKS_FIRST", "Move down (asks first)") -- right-click menu entry on a rank | menu, ~30 chars | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_A_RANK_BELOW", "Add a rank below...") -- right-click menu entry on a rank, opens name dialog | menu, ~30 chars | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_DELETE_RANK_ASKS_FIRST", "Delete rank (asks first)") -- right-click menu entry on a rank | menu, ~30 chars | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_THIS_RANK_S_ICON", "this rank's icon") -- icon submenu entry, marks the current icon | menu, ~30 chars | guild ranks and permissions icon
ZO_CreateStringId("FURYSGUILDTOOLSET_ICON_2", "Icon ") -- fragment: icon submenu entry X .. icon number | menu, ~30 chars | guild ranks and permissions icon
ZO_CreateStringId("FURYSGUILDTOOLSET_CHANGE_RANK_ICON", "Change rank icon?") -- confirm dialog title | one line, ~35 chars | guild ranks and permissions icon
ZO_CreateStringId("FURYSGUILDTOOLSET_GIVE_IN_THIS_ICON", "Give %s in %s this icon?\n\n|t48:48:%s|t") -- confirm dialog text, %s = rank, guild, icon texture | wraps | guild ranks and permissions icon
ZO_CreateStringId("FURYSGUILDTOOLSET_CHANGE", "Change") -- Trader tab column header: difference from the week before | 140 px, ~15 chars | guild trader
ZO_CreateStringId("FURYSGUILDTOOLSET_HAS_A_NEW_ICON", " has a new icon.") -- fragment: chat line rank name .. X | no limit | guild ranks and permissions icon
ZO_CreateStringId("FURYSGUILDTOOLSET_MOVE_RANK", "Move rank?") -- confirm dialog title | one line, ~35 chars | guild ranks and permissions order
ZO_CreateStringId("FURYSGUILDTOOLSET_MOVE_IN_MEMBERS_KEEP_THEIR_RANK", "Move %s %s %s in %s?\n\nMembers keep their rank; only the order changes. A higher place can promote and demote the ranks below it.") -- confirm dialog text, %s = rank, above/below, other rank, guild | wraps | guild ranks and permissions order
ZO_CreateStringId("FURYSGUILDTOOLSET_ABOVE", "above") -- single word inserted into Move confirm text (rank above other rank) | one word | guild ranks and permissions order
ZO_CreateStringId("FURYSGUILDTOOLSET_BELOW", "below") -- single word inserted into Move confirm text (rank below other rank) | one word | guild ranks and permissions order
ZO_CreateStringId("FURYSGUILDTOOLSET_MOVE", "Move") -- confirm dialog button | dialog button, ~15 chars | guild ranks and permissions order
ZO_CreateStringId("FURYSGUILDTOOLSET_MOVED", "%s moved %s.") -- chat line, %s = rank name, up/down word | no limit | guild ranks and permissions order
ZO_CreateStringId("FURYSGUILDTOOLSET_UP", "up") -- single word inserted into chat line (rank moved up) | one word | guild ranks and permissions order
ZO_CreateStringId("FURYSGUILDTOOLSET_DOWN", "down") -- single word inserted into chat line (rank moved down) | one word | guild ranks and permissions order
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_RANK", "Add rank") -- dialog title for new rank name | one line, ~35 chars | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_NEW_RANK_GOES_BELOW_IN", "The new rank goes below %s in %s, with the same permissions (change them after).") -- dialog text, %s = rank above, guild | wraps | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_RANK_2", "Add rank?") -- confirm dialog title | one line, ~35 chars | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_THE_RANK_BELOW_IN", "Add the rank %s below %s in %s?%s") -- confirm dialog text, %s = new rank, rank above, guild, then a note | wraps | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_IT_STARTS_WITH_NO_PERMISSIONS", "\n\nIt starts with no permissions.") -- fragment: added to confirm text | wraps | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_IT_STARTS_WITH_THE_PERMISSIONS_OF", "\n\nIt starts with the permissions of ") -- fragment: added to confirm text X .. rank name .. period | wraps | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_ADDED", " added.") -- fragment: chat line rank name .. X | no limit | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_STILL_HAS_PROMOTE_OR_DEMOTE_THEM", "%s still has %d %s. Promote or demote them to another rank first (the game won't delete a rank that someone holds).") -- chat line, %s = rank, %d = count, %s = member/members | no limit | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBER_3", "member") -- single word, singular after a count, in chat line and rank summary | one word | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS", "members") -- single word, plural after a count, in chat line and rank summary | one word | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_DELETE_RANK", "Delete rank?") -- confirm dialog title | one line, ~35 chars | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_DELETE_THE_RANK_IN_NOBODY_HOLDS", "Delete the rank %s in %s? Nobody holds it.") -- confirm dialog text, %s = rank, guild | wraps | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_DELETE_2", "Delete") -- confirm dialog button (rank delete and guild mail delete) | dialog button, ~15 chars | ranks and guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_DELETED", " deleted.") -- fragment: chat line rank name .. X | no limit | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_ON_5", "On") -- column header over checkboxes, width 60 px | very tight, ~6 chars | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKED_THIS_RANK_HAS_THE_PERMISSION", "Ticked: this rank has the permission. Click a row to change it (asks first).") -- hover tip of the On column header | long, wraps | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_PERMISSION", "Permission") -- column header, width 340 px | ~35 chars | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_AREA", "Area") -- column header, width 200 px | ~20 chars | guild ranks and permissions (permission groups)
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GAME_S_GROUP_FOR_THE", "The game's group for the permission.") -- hover tip of the Area column header | long, wraps | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTE", "Note") -- SHARED column header: permission note column and member note column in Members tab | ~10 chars | ranks / guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_WHY_A_BOX_CAN_T_BE", "Why a box can't be changed, or what else changes with it.") -- hover tip of the Note column header | long, wraps | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_RANK_CAN_T_EDIT_RANKS", "Your rank can't edit ranks.") -- text in the Note column of a permission row | ~50 chars, cut | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_MASTER_ALWAYS_HAS_EVERY", "The guild master always has every permission.") -- text in the Note column of a permission row | ~50 chars, cut | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GAME_DOESN_T_LET_THIS", "The game doesn't let this one change for this rank.") -- text in the Note column of a permission row | ~50 chars, cut | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_NEEDED_BY", "Needed by ") -- fragment: Note column X .. permission name .. Y | ~50 chars, cut | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_TURN_THAT_OFF_FIRST", ": turn that off first.") -- fragment: Note column X .. permission name .. Y | ~50 chars, cut | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_TURNS_ON", "Turns on ") -- fragment: Note column X .. comma list of permissions .. Y | ~50 chars, cut | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_TOO", " too.") -- fragment: Note column X .. comma list of permissions .. Y | ~50 chars, cut | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_CLICK_TO_TURN_IT", "\n|cB4B0D8Click to turn it ") -- fragment: row tooltip X .. off/on word .. for .. rank .. (asks first) | wraps | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_FOR_2", " for ") -- fragment: row tooltip, between on/off word and rank name | wraps | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_ASKS_FIRST_2", " (asks first).|r") -- fragment: tooltip end after rank name, closes color | wraps | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_TURN_OFF_FOR", "Turn off for ") -- fragment: right-click menu X .. rank name .. (asks first) | menu, ~35 chars | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_TURN_ON_FOR", "Turn on for ") -- fragment: right-click menu X .. rank name .. (asks first) | menu, ~35 chars | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_RANK_3", "Rank: ") -- prefix of the Rank drop-down button in footer (Guild and Members tabs) | Fury button, shrinks | ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_RANK_WHOSE_PERMISSIONS_YOU_SEE", "The rank whose permissions you see, in the game's order (members at that rank in brackets).") -- hover tip of the Rank drop-down | long, wraps | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_ALL", "All") -- drop-down choice: all areas (Guild tab) and all history categories | ~12 chars | ranks / guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_ALL_PERMISSIONS_OR_ONE_AREA_OF", "All permissions, or one area of them (the game's own groups).") -- hover tip of the Show drop-down | long, wraps | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_EDIT_RANK", "Edit rank") -- footer button, opens rank menu | Fury button, shrinks ~20-30% | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_FOR_THE_RANK_PICKED_RENAME_IT", "For the rank picked: rename it, change its icon, move it up or down, add a rank below it, or delete it if nobody holds it. Each change asks first.") -- hover tip of Edit rank button | long, wraps | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_RANK_OF", "|t24:24:%s|t |c5CC2FF%s|r: %d %s, rank %d of %d.") -- footer summary line, %s = icon, rank, %d members, word, %d place of %d | one line, ~100 chars | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_CLICK_A_PERMISSION_TO_TURN_IT", "Click a permission to turn it on or off (asks first). Edit rank for its name, icon and place.") -- footer summary line part | one line, ~100 chars | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_READ_ONLY_YOUR_RANK_IN_2", "Read-only:|r your rank in ") -- fragment: footer summary WARN .. X .. guild name .. Y | one line | guild ranks and permissions (permission name)
ZO_CreateStringId("FURYSGUILDTOOLSET_NEEDS_EDIT_GUILD_PERMISSIONS_TO_CHANGE", " needs Edit Guild Permissions to change ranks.") -- fragment: footer summary, after guild name | one line | guild ranks and permissions (permission name)
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVING", "|cFFC857Saving...|r") -- footer summary status | short | guild ranks and permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_CHANGES_NOT_SAVED_YET", "  |cFFC857Changes not saved yet.|r") -- appended to footer summary line | short | guild finder and About us
ZO_CreateStringId("FURYSGUILDTOOLSET_VIEW_2", "View: ") -- prefix of the View drop-down button in footer (Guild and Guild mail tabs) | Fury button, shrinks | tab views
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_WHAT_TO_SHOW_ABOUT_US", "Pick what to show: About us and MOTD, the guild finder listing, or ranks and permissions.") -- hover tip of the View drop-down | long, wraps | guild info views
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_TO_SHOW_ONE_GUILD", "The guild to show. One guild at a time, like the game's guild screens.") -- hover tip of the Guild drop-down | long, wraps | guild info
ZO_CreateStringId("FURYSGUILDTOOLSET_CHANGES_YOU_DIDN_T_SAVE_FOR", "Changes you didn't save for %s were left behind.") -- chat line, %s = guild name | no limit | guild info unsaved edits
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_AS_A_WHOLE_LIKE", "The guild as a whole, like the game's Guild home, Guild listing and Ranks screens: the message of the day and About us, the guild finder listing, and every rank's permissions, with editing where your rank allows it.") -- hover tip of the Guild tab | long, wraps | guild info
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_PERMISSION_MATCHES_THE_SEARCH_BOX", "No permission matches the search box.") -- empty list text in a list window | wraps | guild ranks and permissions search
ZO_CreateStringId("FURYSGUILDTOOLSET_ACTIVE_MAILS", "Active mails") -- View drop-down choice (Guild mail) | ~25 chars | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERY_GUILD_MAIL_STILL_OUT_IN", "Every guild mail still out in the guild, by anyone: who sent it, to which ranks and when it runs out. Right-click one to read, copy or delete it.") -- hover tip of View choice | long, wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_CREATE_A_NEW_MESSAGE", "Create a new message") -- View drop-down choice and footer button (Guild mail) | ~25 chars, Fury button shrinks | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_WRITE_ANY_GUILD_MAIL_A_SUBJECT", "Write any guild mail: a subject, the text and the ranks that get it. Send asks first.") -- hover tip of View choice | long, wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_WEEKLY_EVENTS", "Weekly events") -- View drop-down choice (Guild mail) | ~25 chars | guild mail and sesh calendar events
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_WEEK_S_EVENTS_FROM_THE", "The week's events from the sesh calendar as one guild mail, with a template per guild and a reminder.") -- hover tip of View choice | long, wraps | guild mail and sesh calendar events
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_WHAT_TO_SHOW_ACTIVE_MAILS", "Pick what to show: Active mails (every guild mail still out), Create a new message (write your own guild mail) or Weekly events (the sesh calendar mail).") -- hover tip of the View drop-down | long, wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_WHOSE_GUILD_MAIL_YOU", "The guild whose guild mail you see or send. Guilds where your rank can't send or delete guild mail are dimmed.") -- hover tip of the Guild drop-down | long, wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_HOVER_A_ROW_TO_READ_THE", "Hover a row to read the mail.") -- hover tip of the Subject column header | long, wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_RANKS", "To ranks") -- column header, width 220 px | ~22 chars | guild mail recipients
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_RANKS_THAT_GOT_IT_ALL", "The ranks that got it. All ranks when no rank was picked.") -- hover tip of the To ranks column | long, wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_SENT_BY", "Sent by") -- column header, width 180 px | ~18 chars | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_SENT", "Sent") -- column header (send date), width 130 px | ~13 chars | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_RUNS_OUT", "Runs out") -- column header (expiry date), width 120 px | ~12 chars | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_MAIL_LASTS_14_DAYS_THEN", "Guild mail lasts 14 days, then the game takes it away.") -- hover tip of the Runs out column | long, wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_SUBJECT", "|c8A86B0(no subject)|r") -- placeholder in list cell and dialog for a mail without subject | ~20 chars | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_READ_THE_WHOLE_MAIL", "Read the whole mail") -- right-click menu entry on a mail row | menu, ~30 chars | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOWS_THE_MAIL_IN_A_SMALL", "Shows the mail in a small window, selected, so you can read it or press Ctrl+C to copy it.") -- hover tip of a menu entry | long, wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_COPY_INTO_A_NEW_MESSAGE", "Copy into a new message") -- right-click menu entry on a mail row | menu, ~30 chars | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_PUTS_THIS_SUBJECT_AND_TEXT_IN", "Puts this subject and text in View: Create a new message, to change and send again.") -- hover tip of a menu entry; View: Create a new message names a view | long, wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_DELETE_MAIL_ASKS_FIRST", "Delete mail (asks first)") -- right-click menu entry on a mail row | menu, ~30 chars | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_DELETES_THIS_GUILD_MAIL_FOR_EVERYONE", "Deletes this guild mail for everyone in ") -- fragment: tooltip X .. guild name .. Y | wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_LIKE_THE_GAME_S_GUILD_MAIL", ", like the game's Guild Mail screen.") -- fragment: tooltip end after guild name | wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_OF_GUILD_MAILS_IN_USE", "%s: %d of %d guild mails in use.") -- footer summary line, %s = guild, %d used, %d max | one line | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_RANK_CAN_T_SEND_OR", " |cFFA45CYour rank can't send or delete guild mail here.|r") -- appended to footer summary line | one line | guild mail permission
ZO_CreateStringId("FURYSGUILDTOOLSET_WAITING_FOR_THE_GAME", " |cFFC857Waiting for the game...|r") -- appended to footer summary line | short | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_ANSWER_FROM_THE_GAME_ABOUT_3", "No answer from the game about the guild mail. Check Guild > Guild Mail.") -- chat line; Guild > Guild Mail is the game menu path | no limit | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_STILL_WAITING_FOR_THE_GAME_S_3", "Still waiting for the game's answer about the last guild mail.") -- chat line and send problem text | no limit | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_DELETE_GUILD_MAIL", "Delete guild mail?") -- confirm dialog title | one line, ~35 chars | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_DELETE_THIS_GUILD_MAIL_IN_FOR", "Delete this guild mail in %s for everyone?\n\nSubject: %s\nSent by: %s") -- confirm dialog text, %s = guild, subject, sender | wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_THAT_GUILD_MAIL_IS_ALREADY_GONE", "That guild mail is already gone.") -- chat line | no limit | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_MAIL_DELETED_IN", "Guild mail deleted in ") -- fragment: chat line X .. guild name .. period | no limit | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_MAIL_WASN_T_DELETED", "The guild mail wasn't deleted: ") -- fragment: chat line X .. game error text | no limit | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_VIEW_CREATE_A_NEW_MESSAGE", "Opens View: Create a new message, to write a guild mail of your own.") -- hover tip of Create a new message button | long, wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_SEND", "Your rank in %s can't send guild mail (the Manage Guild Mail permission).") -- problem text shown in panel and chat, %s = guild | wraps | guild mail permission
ZO_CreateStringId("FURYSGUILDTOOLSET_WRITE_A_SUBJECT_FIRST", "Write a subject first.") -- problem text shown in panel and chat | wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_WRITE_THE_MAIL_FIRST", "Write the mail first.") -- problem text shown in panel and chat | wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_MAIL_IS_TOO_LONG_OF_2", "The mail is too long (%d of %d characters).") -- problem text, %d = length, %d = max | wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_ALREADY_HAS_GUILD_MAILS_THE_MOST_2", "%s already has %d guild mails, the most it can have. Delete one in View: Active mails first.") -- problem text, %s = guild, %d = max mails | wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_MAIL_SENT_TO_2", "Guild mail sent to %s (%s).") -- chat line, %s = guild, %s = rank names | no limit | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_WHO_GETS_THE_MAIL_ALL_RANKS_2", "Who gets the mail: All ranks, or only the ranks you tick (like the game's Guild Mail screen). Remembered for each guild.") -- hover tip of the Ranks drop-down | long, wraps | guild mail recipients
ZO_CreateStringId("FURYSGUILDTOOLSET_EMPTIES_THE_SUBJECT_AND_THE_TEXT", "Empties the subject and the text.") -- hover tip of Clear button | long, wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_ASKS_FIRST_THEN_SENDS_THE_MAIL_2", "Asks first, then sends the mail to the guild and ranks picked, with the game's guild mail. A guild can have 5 guild mails at a time; each lasts 14 days.") -- hover tip of Send guild mail button | long, wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_MAIL_S_SUBJECT", "The mail's subject.") -- default text in the subject edit box | ~40 chars | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_MESSAGE", "Message") -- settings editbox label, also header above the mail body in Guild mail | ~30 chars | guild chat/mail message
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_TEXT_OF_THE_GUILD_MAIL", "The text of the guild mail. A guild mail holds ") -- fragment: edit box default text X .. number .. characters | wraps | guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYTHING_THE_TOOLSET_WATCHES_IN_ONE", "Everything the Toolset watches in one list, newest first: roster, bank items and bank gold (with hired trader bids and heraldry).\nUnlocks, Customization, Alliance War and Trader have their own categories, so LibHistoire only downloads those when you ask for them.") -- hover tip of category All | long, wraps | guild history log
ZO_CreateStringId("FURYSGUILDTOOLSET_KEEPS_THE_GUILD_CLAIMED_AND_RELEASED", "Keeps the guild claimed and released in Cyrodiil (the game's Alliance War list).\nRead from LibHistoire's saved history when you open it.") -- hover tip of category Alliance War | long, wraps | guild history log, Cyrodiil keeps
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTO", "Auto") -- category drop-down choice (History tab) | ~15 chars | guild history log automatic actions
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYTHING_THE_TOOLSET_DID_BY_ITSELF", "Everything the Toolset did by itself, with the reason: auto-demotes with the withdrawals behind them, whether the demotion mail was sent, and hoppers added to the watchlist.\nNEW = not reviewed yet.") -- hover tip of category Auto | long, wraps | guild history log auto demotions
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_GOLD_2", "Bank gold") -- category drop-down choice (History tab) | ~15 chars | guild history log guild bank gold
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_DEPOSITED_AND_WITHDRAWN_PLUS_HIRED", "Gold deposited and withdrawn, plus hired trader bids, hires and refunds and heraldry.\nDeposits and withdrawals come from the Toolset's History log; hired trader and heraldry are read from LibHistoire.") -- hover tip of category Bank gold | long, wraps | guild history log guild bank gold and traders
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_ITEMS_2", "Bank items") -- category drop-down choice (History tab) | ~15 chars | guild history log guild bank items
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS_DEPOSITED_IN_AND_WITHDRAWN_FROM", "Items deposited in and withdrawn from the guild bank.\nEvery withdrawal is matched with what the same member put back, so you see what was really kept.\nFrom the Toolset's History log.") -- hover tip of category Bank items | long, wraps | guild history log guild bank items
ZO_CreateStringId("FURYSGUILDTOOLSET_CHANGES_TO_THE_GUILD_ITSELF_LIKE", "Changes to the guild itself, like heraldry, ranks and the guild's texts (the game's Customization list).\nRead from LibHistoire's saved history when you open it.") -- hover tip of category Customization | long, wraps | guild history log
ZO_CreateStringId("FURYSGUILDTOOLSET_ROSTER_2", "Roster") -- category drop-down choice (History tab) | ~15 chars | guild history log guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_JOINS_LEAVES_KICKS_INVITES_APPLICATIONS_PROMOTIO", "Joins, leaves, kicks, invites, applications, promotions, demotions and the blacklist.\nFrom the Toolset's History log, kept for as many days as you set.") -- hover tip of category Roster | long, wraps | guild history log guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_3", "Trader") -- category choice (History tab) and column header width 150 px (Trader tab) | ~15 chars | guild trader
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERY_SALE_AT_THE_GUILD_S", "Every sale at the guild's trader: seller, buyer, item, price and tax.\nRead from LibHistoire's saved history when you open it. Weekly totals are on the Trader tab.") -- hover tip of category Trader | long, wraps | guild history log guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_UNLOCKS", "Unlocks") -- category choice (History tab), also category name in rows | ~15 chars | guild history log guild unlocks
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_THE_GUILD_HAS_UNLOCKED_AS", "What the guild has unlocked as it grew (the game's Unlocks list).\nRead from LibHistoire's saved history when you open it.") -- hover tip of category Unlocks | long, wraps | guild history log guild unlocks
ZO_CreateStringId("FURYSGUILDTOOLSET_ALL_ROSTER_EVENTS", "All roster events") -- Type drop-down choice | ~25 chars | guild history log guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_APPLICATIONS_2", "Applications") -- Type drop-down choice (History) and View choice (Recruit) | ~20 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_PROMOTIONS_AND_DEMOTIONS", "Promotions and demotions") -- Type drop-down choice | ~25 chars | guild history log guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_KICKS_AND_BLACKLIST", "Kicks and blacklist") -- Type drop-down choice | ~25 chars | guild history log guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_DEPOSITS_AND_WITHDRAWALS", "Deposits and withdrawals") -- Type drop-down choice | ~25 chars | guild history log guild bank items
ZO_CreateStringId("FURYSGUILDTOOLSET_DEPOSITS", "Deposits") -- Type drop-down choice, items and gold | ~20 chars | guild history log guild bank
ZO_CreateStringId("FURYSGUILDTOOLSET_WITHDRAWALS_2", "Withdrawals") -- Type drop-down choice, items and gold | ~20 chars | guild history log guild bank
ZO_CreateStringId("FURYSGUILDTOOLSET_WITHDRAWALS_NOT_PUT_BACK", "Withdrawals not put back") -- Type drop-down choice | ~25 chars | guild history log guild bank items
ZO_CreateStringId("FURYSGUILDTOOLSET_WITHDRAWALS_PUT_BACK", "Withdrawals put back") -- Type drop-down choice | ~25 chars | guild history log guild bank items
ZO_CreateStringId("FURYSGUILDTOOLSET_HIRED_TRADER_BIDS_HIRES_REFUNDS", "Hired trader: bids, hires, refunds") -- Type drop-down choice | ~30 chars | guild history log guild trader hire
ZO_CreateStringId("FURYSGUILDTOOLSET_ALL_SALES", "All sales") -- Type drop-down choice | ~25 chars | guild history log guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_TODAY", "Today") -- When drop-down choice | ~20 chars | guild history log time filter
ZO_CreateStringId("FURYSGUILDTOOLSET_LAST_24_HOURS", "Last 24 hours") -- When drop-down choice | ~20 chars | guild history log time filter
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYTHING_KEPT", "Everything kept") -- When drop-down choice | ~20 chars | guild history log time filter
ZO_CreateStringId("FURYSGUILDTOOLSET_ONE_ROW_PER_EVENT_NEWEST_FIRST", "One row per event, newest first.") -- hover tip of View choice Events | long, wraps | guild history log
ZO_CreateStringId("FURYSGUILDTOOLSET_TAKEN_PUT_BACK", "Taken / put back") -- View drop-down choice | ~20 chars | guild history log guild bank items
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_ITEMS_SUMMED_UP_PER_MEMBER", "Bank items summed up per member and item: how many they took, how many they put back, and how many they kept. The quickest way to see who really took what.") -- hover tip of View choice | long, wraps | guild history log guild bank items
ZO_CreateStringId("FURYSGUILDTOOLSET_BY_MEMBER", "By member") -- View drop-down choice | ~20 chars | guild history log
ZO_CreateStringId("FURYSGUILDTOOLSET_TOTALS_PER_MEMBER_FOR_EVERYTHING_THE", "Totals per member for everything the filters show.") -- hover tip of View choice | long, wraps | guild history log
ZO_CreateStringId("FURYSGUILDTOOLSET_BY_DAY", "By day") -- View drop-down choice | ~20 chars | guild history log
ZO_CreateStringId("FURYSGUILDTOOLSET_ONE_ROW_PER_DAY_EVENTS_ITEMS", "One row per day: events, items taken and given, gold in and out, joins and leaves.") -- hover tip of View choice | long, wraps | guild history log
ZO_CreateStringId("FURYSGUILDTOOLSET_BY_SELLER", "By seller") -- View drop-down choice | ~20 chars | guild history log guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_SALES_PER_SELLER_HOW_MANY", "Trader sales per seller: how many sales, items, gold and tax.") -- hover tip of View choice | long, wraps | guild history log guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_HISTORY_LOG", "The history log") -- name of the feature, inserted in a feature is off text | short | guild history log
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_HISTORY_OF_YOUR_TICKED", "The guild history of your ticked guilds in one place: roster, activity, milestones, bank items, bank gold, trader sales and Alliance War, like the game's guild history, with search, dates and the put back matching.") -- hover tip of the History tab | long, wraps | guild history log
ZO_CreateStringId("FURYSGUILDTOOLSET_HISTORY_NEW", "History (%d new)") -- tab title of the History tab, %d = new auto actions | tight, ~18 chars | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_HISTORY", "History") -- tab title in the guild tool window | tight, ~12 chars | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_HISTORY_OF_THE_GUILDS", "The guild history of the guilds you ticked under Guilds to get alerts from, like the game's: pick a category with the Category drop-down at the bottom.") -- About text of the History tab (help panel) | long, wraps | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_DROP_DOWNS_NEXT_TO_IT", "The drop-downs next to it pick the type of event, when, which guild, and how to show it. Quick views has ready-made setups.") -- About text of the History tab | long, wraps | guild history filters
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_ITEMS_MATCH_EVERY_WITHDRAWAL_WITH", "Bank items match every withdrawal with what the same member put back. View: Taken / put back sums it up per member and item.") -- About text of the History tab | long, wraps | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_EXPORT_COPY_GIVES_YOU_THE_SAME", "Export / copy gives you the same rows as text for Excel, Google Sheets or Discord.") -- About text of the History tab | long, wraps | export to Excel/Discord
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTHING_HERE_MATCHES_SHOW_GUILD_AND", "Nothing here matches Show, Guild and the search box.") -- empty list message in the History tab (Auto category) | long, wraps | guild history filters
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTHING_HAS_BEEN_DONE_AUTOMATICALLY_AUTO", "Nothing has been done automatically. Auto-demote and the automatic watchlist are turned on for each guild on the Guild rules settings page.") -- empty list message in the History tab (Auto category) | long, wraps | auto demote and watchlist
ZO_CreateStringId("FURYSGUILDTOOLSET_CLICK_TO_SHOW_THE_AUTOMATIC_ACTIONS", "Click to show the automatic actions you haven't reviewed yet (Category: Auto, Show: New).") -- tooltip on the tab summary line | long, wraps | automatic guild actions
ZO_CreateStringId("FURYSGUILDTOOLSET_N1_AUTOMATIC_ACTION_TO_REVIEW", "1 automatic action to review: %s.") -- summary line at top of tab, %s = newest action text | one line, wraps | automatic guild actions
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTOMATIC_ACTIONS_TO_REVIEW_NEWEST", "%d automatic actions to review, newest: %s.") -- summary line at top of tab, %d count, %s newest action | one line, wraps | automatic guild actions
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_3", "|c5CC2FFNEW|r  ") -- fragment: prefix NEW + summary text + Click here | short label | automatic guild actions
ZO_CreateStringId("FURYSGUILDTOOLSET_CLICK_HERE_TO_SHOW_IT", "  |c9FDCFFClick here to show it.|r") -- fragment: appended after the summary text (it = the action list) | one line | automatic guild actions
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYTHING_KEPT_2", "everything kept") -- time range name shown after When: in a drop-down label | tight, ~18 chars | guild history time filter
ZO_CreateStringId("FURYSGUILDTOOLSET_HISTORY_SHOW_EVENTS_FROM", "History: show events from") -- date picker window title | one line, ~35 chars | guild history time filter
ZO_CreateStringId("FURYSGUILDTOOLSET_EVENTS_FROM_THIS_DATE_AND_TIME", "Events from this date and time on. Next you pick where the list ends.") -- tooltip on the Next button of the date picker | long, wraps | guild history time filter
ZO_CreateStringId("FURYSGUILDTOOLSET_HISTORY_SHOW_EVENTS_UNTIL", "History: show events until") -- date picker window title | one line, ~35 chars | guild history time filter
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOWS_THE_EVENTS_BETWEEN_THE_TWO", "Shows the events between the two times you picked (your local time).") -- tooltip on the Show button of the date picker | long, wraps | guild history time filter
ZO_CreateStringId("FURYSGUILDTOOLSET_HIRED_TRADER_AND_HERALDRY", "hired trader and heraldry") -- guild history category name (game category for trader hire and heraldry costs) | ~30 chars | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_SALES_2", "Trader sales") -- guild history category name | ~20 chars | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_HISTORY_2", "history") -- fallback name for an unknown history category | short | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_LIBHISTOIRE_IS_STILL_STARTING", "LibHistoire is still starting") -- status note joined as category in guild: note | one line, wraps | LibHistoire loading
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GAME_HAS_GUILD_HISTORY_TURNED", "the game has guild history turned off right now") -- status note joined as category in guild: note | one line, wraps | LibHistoire loading
ZO_CreateStringId("FURYSGUILDTOOLSET_LIBHISTOIRE_HAS_NOTHING_SAVED_YET", "LibHistoire has nothing saved yet") -- status note joined as category in guild: note | one line, wraps | LibHistoire loading
ZO_CreateStringId("FURYSGUILDTOOLSET_LIBHISTOIRE_LOST_ITS_SAVED_RANGE_QUICK", "LibHistoire lost its saved range; Quick views > Reload") -- status note; Quick views > Reload is a menu path in the tab | one line, wraps | LibHistoire loading
ZO_CreateStringId("FURYSGUILDTOOLSET_LIBHISTOIRE_IS_BUSY_CLICK_RELOAD", "LibHistoire is busy; click Reload") -- status note joined as category in guild: note | one line, wraps | LibHistoire loading
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_4", "%s in %s: %s") -- status line: category in guild: note | one line, wraps | LibHistoire loading
ZO_CreateStringId("FURYSGUILDTOOLSET_READING", "|cFFC857Reading ") -- fragment: joined as X .. category names .. from LibHistoire... | status line | LibHistoire loading
ZO_CreateStringId("FURYSGUILDTOOLSET_FROM_LIBHISTOIRE", " from LibHistoire...|r") -- fragment: joined as Reading .. category names .. X | status line | LibHistoire loading
ZO_CreateStringId("FURYSGUILDTOOLSET_AND_MORE_HOVER_FOR_ALL", " (and %d more, hover for all)") -- fragment appended to a status note, %d = more notes | status line | LibHistoire loading
ZO_CreateStringId("FURYSGUILDTOOLSET_X_TO_FOR", "%dx %s to %s for %s") -- Details cell of a sale: qty x item to buyer for gold | list cell ~380 px | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_5", "%s to %s|r") -- Details cell of a promotion/demotion: member to rank | list cell ~380 px | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD", "The guild") -- subject used when no member did the event (the guild itself) | short | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_SOLD_2", "%s sold %s") -- hover sentence: seller sold details | tooltip, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_PUT_BACK_4", "%sput back %d|r") -- notes cell of a bank deposit, %s colour, %d qty put back | list cell ~170 px | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_TAX", "tax ") -- fragment: tax + gold amount in a notes cell | list cell | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_PUT_BACK_WHOLE_BY", "%sPut back whole (%d) by %s|r") -- row tooltip line: put back whole (count) by date | tooltip, wraps | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_PUT_BACK_OF_BY_USED_OR", "%sPut back %d of %d by %s, %d used or kept|r") -- row tooltip line: put back x of y by date, z used or kept | tooltip, wraps | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_PUT_BACK_WITHIN_H", "Not put back within %dh") -- row tooltip line, %d = hours | tooltip, wraps | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_PUT_BACK_OF_AN_EARLIER_WITHDRAWAL", "Put back %d of an earlier withdrawal") -- row tooltip line of a bank deposit | tooltip, wraps | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_SELLER_BUYER_TAX", "Seller %s, buyer %s, tax %s") -- row tooltip line of a sale | tooltip, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_READ_FROM_LIBHISTOIRE_S_SAVED_HISTORY", "Read from LibHistoire's saved history.|r") -- row tooltip line, grey | tooltip, wraps | LibHistoire
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOW_ALL_HISTORY_OF", "Show all history of ") -- fragment: right-click menu item X .. @name | menu, ~40 chars | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_SETS_THIS_TAB_TO_ALL_LAST", "Sets this tab to All, last 90 days (or longer if you picked longer), searching for ") -- fragment: menu item tooltip X .. @name | tooltip, wraps | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_2", "Add ") -- fragment: right-click menu item X .. @name .. to the watchlist | menu, ~40 chars | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_THE_WATCHLIST", " to the watchlist") -- fragment: right-click menu item Add .. @name .. X | menu, ~40 chars | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_PUTS_THEM_ON_YOUR_WATCHLIST_SHOWN", "Puts them on your watchlist (shown on the Bad Guys tab), with this event as the note.") -- menu item tooltip | tooltip, wraps | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_ON_THE_WATCHLIST_NOW", "%s is on the watchlist now.") -- chat line, %s = @name | no limit | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_OPEN_BANK_TAB", "Open Bank tab") -- right-click menu item | menu, ~30 chars | guild bank
ZO_CreateStringId("FURYSGUILDTOOLSET_SWITCHES_TO_THE_BANK_TAB", "Switches to the Bank tab.") -- menu item tooltip | tooltip, wraps | guild bank
ZO_CreateStringId("FURYSGUILDTOOLSET_DATE", "Date") -- column header in a list | 112 px, ~14 chars | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_LOCAL_TIME_HOVER_A_ROW", "Your local time. Hover a row for the full date.") -- column header tooltip | tooltip, wraps | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_WHO_DID_IT_THE_SELLER_FOR", "Who did it (the seller, for trader sales).") -- column header tooltip (Member column) | tooltip, wraps | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_ITEM_THE_GOLD_THE_MEMBER", "The item, the gold, the member it was done to, or the game's own text.") -- column header tooltip (Details column) | tooltip, wraps | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_PUT_BACK_NOTES", "Put back / notes") -- column header in a list | 170 px, ~22 chars | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_ITEMS_WHETHER_A_WITHDRAWAL_WAS", "Bank items: whether a withdrawal was put back, whole or partly, within the guild's put back time.") -- column header tooltip | tooltip, wraps | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS_WITHDRAWN_STACKS_IN_BRACKETS", "Items withdrawn (stacks in brackets).") -- column header tooltip (Taken column) | tooltip, wraps | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_OF_THOSE_HOW_MANY_THE_SAME", "Of those, how many the same member deposited again within the guild's put back time.") -- column header tooltip (Put back column) | tooltip, wraps | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_TAKEN_MINUS_PUT_BACK_WHAT_THEY", "Taken minus put back: what they really took out of the bank.") -- column header tooltip (Kept column) | tooltip, wraps | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_GAVE", "Gave") -- column header next to Taken / Put back / Kept | very tight, 90 px, ~11 chars | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_OTHER_DEPOSITS_OF_THIS_ITEM_BY", "Other deposits of this item by them (not counted as putting something back).") -- column header tooltip (Gave column) | tooltip, wraps | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS_TAKEN", "Stacks taken") -- column header in a list | tight, 100 px, ~13 chars | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_WITHDRAWALS_PUT_BACK_WHOLE_AND_PARTLY", "Withdrawals put back whole, and partly.") -- column header tooltip (Put back column) | tooltip, wraps | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS_TAKEN_GIVEN", "Items taken / given") -- column header in a list | tight, 150 px, ~20 chars | guild bank per member
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_OUT", "Gold out") -- column header in a list (gold withdrawn) | tight, 120 px, ~15 chars | guild bank gold
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_IN", "Gold in") -- column header in a list (gold deposited) | tight, 120 px, ~15 chars | guild bank gold
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYTHING_THEY_DID_THAT_THE_FILTERS", "Everything they did that the filters show. Hover a row for the last time.") -- column header tooltip (Events column) | tooltip, wraps | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_DAY_2", "Day") -- column header in a list | 112 to 200 px | guild history per day
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS_TAKEN_THAT_DAY_AND_NOT", "Items taken that day and not put back.") -- column header tooltip (Kept column, per day) | tooltip, wraps | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS_GIVEN", "Items given") -- column header in a list (items deposited) | very tight, 110 px, ~14 chars | guild bank deposits
ZO_CreateStringId("FURYSGUILDTOOLSET_JOINED_LEFT", "Joined / left") -- column header in a list | tight, 130 px, ~17 chars | guild roster joins and leaves
ZO_CreateStringId("FURYSGUILDTOOLSET_JOINS_AND_ACCEPTED_APPLICATIONS_LEAVES_AND", "Joins (and accepted applications) / leaves and kicks.") -- column header tooltip | tooltip, wraps | guild roster joins and leaves
ZO_CreateStringId("FURYSGUILDTOOLSET_SELLER", "Seller") -- column header in a list | 150 px | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_BUYER", "Buyer") -- column header in a list | tight, ~150-190 px | raffle buyers, sales history
ZO_CreateStringId("FURYSGUILDTOOLSET_PRICE", "Price") -- column header in a list | 110 px | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_TAX_2", "Tax") -- column header in a list (guild tax on a sale) | very tight, 90 px | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_S_SHARE_OF_THE", "The guild's share of the sale.") -- column header tooltip (Tax column) | tooltip, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_HAPPENED", "What happened") -- column header in a list | wide, 700 px | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GAME_S_OWN_WORDS_FOR", "The game's own words for it.") -- column header tooltip | tooltip, wraps | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES", "Sales") -- column header in a list (number of sales) | very tight, 70 to 90 px | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS_SOLD", "Items sold") -- column header in a list (item quantity sold) | tight, 100 px, ~13 chars | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_BUYERS_PAID_IN_TOTAL", "What buyers paid in total.") -- column header tooltip (Gold column) | tooltip, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_S_SHARE", "The guild's share.") -- column header tooltip (Tax column) | tooltip, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_LAST_SALE", "Last sale") -- column header in a list | 112 px, ~15 chars | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_TOOK_IN_PUT_BACK_KEPT_OTHER", "%s, %s\n%s\nTook %s in %d %s, put back %s, kept %s.\nOther deposits of it: %s\nLast: %s\nPut back counts within %dh of the withdrawal.") -- row tooltip, multi line (member, guild, item, counts, last date, hours) | tooltip, wraps | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_WHOLE_PARTLY_2", "%s%d whole|r, %d partly") -- list cell: x whole, y partly put back | 130 px cell | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS_PUT_BACK_WHOLE_STACKS_PUT", "%s, %s\nStacks put back whole: %d\nStacks put back partly used: %d\nLast activity: %s") -- row tooltip, multi line | tooltip, wraps | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_ITEMS_PAID_TAX_LAST_SALE", "%s, %s\n%d sales, %s items, %s paid, %s tax\nLast sale: %s") -- row tooltip, multi line, per seller | tooltip, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_2", "the guild|r") -- member cell when the guild itself did the event, grey | list cell 150 px | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_ALL_GUILDS_2", "all guilds") -- fragment in the tab summary line (what, when, guilds) | one line | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS_TAKEN_PUT_BACK_KEPT_MEMBER", "%s items taken, %s put back, %s%s kept|r (%d member and item pairs)") -- summary line above the list | one line, wraps | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_2", "%d members") -- summary line above the list, count | short | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_DAYS", "%d days") -- count shown as %d days, in chat and as a list count | short, ~12 chars | time in guild
ZO_CreateStringId("FURYSGUILDTOOLSET_SELLERS", "%d sellers") -- summary line above the list, count | short | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_PAID_TAX", "%s %s, %s paid, %s tax") -- summary line: count, sale/sales, paid, tax | one line | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_SALE", "sale") -- word after a count (singular), lower case | short | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_2", "sales") -- word after a count (plural), lower case | short | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS_TAKEN_PUT_BACK_WHOLE_PARTLY", "%s (%d stacks taken: %d put back whole, %d partly, %d not)") -- summary line above the list | one line, wraps | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_NEWEST_SHOWN", ", newest %s shown") -- fragment appended to the summary line, %s = row limit | one line | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLY_EVENTS_MATCHING_THE_SEARCH_BOX", "%sOnly events matching \"%s\" (the search box; its X clears it).|r  %s") -- summary line when a search is set, %s colour, search, rest | one line, wraps | guild history search
ZO_CreateStringId("FURYSGUILDTOOLSET_LOG_GOES_BACK_TO", "  %sLog goes back to %s.|r") -- fragment appended to the summary line, %s = date | one line | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_HISTORY_IS_STILL_LOADING_EVENTS", "Guild history is still loading. Events appear here as LibHistoire delivers them.") -- empty list message | long, wraps | LibHistoire loading
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTHING_HERE_MATCHES_THE_SEARCH_CLICK", "Nothing here matches the search \"%s\". Click the X in the search box at the top to see everything.") -- empty list message | long, wraps | guild history search
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_EVENTS_MATCH_TRY_ANOTHER_CATEGORY", "No events match. Try another category, a longer time, another guild, or clear the search.") -- empty list message | long, wraps | guild history filters
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTO_NEW", "Auto (%d new)") -- choice in the Category drop-down, %d = new | ~20 chars | automatic guild actions
ZO_CreateStringId("FURYSGUILDTOOLSET_CATEGORY", "Category: ") -- fragment: drop-down button label X .. category name | button, font shrinks | guild history filters
ZO_CreateStringId("FURYSGUILDTOOLSET_WHICH_PART_OF_THE_GUILD_HISTORY", "Which part of the guild history to show. Click to pick:") -- tooltip first line of the Category drop-down | tooltip, wraps | guild history filters
ZO_CreateStringId("FURYSGUILDTOOLSET_WITHDRAWALS_NOT_PUT_BACK_7_DAYS", "Withdrawals not put back (7 days)") -- Quick views menu item | menu, ~40 chars | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_ITEMS_TAKEN_AND_NEVER_PUT", "Bank items taken and never put back, last 7 days.") -- Quick views menu item tooltip | tooltip, wraps | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_TAKEN_PUT_BACK_SUMMARY_7_DAYS", "Taken / put back summary (7 days)") -- Quick views menu item | menu, ~40 chars | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_PER_MEMBER_AND_ITEM_TAKEN_PUT", "Per member and item: taken, put back, kept. Biggest keepers first.") -- Quick views menu item tooltip | tooltip, wraps | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_TAKEN_PUT_BACK_SUMMARY_30_DAYS", "Taken / put back summary (30 days)") -- Quick views menu item | menu, ~40 chars | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_SAME_OVER_30_DAYS", "The same over 30 days.") -- Quick views menu item tooltip | tooltip, wraps | guild bank put back tracking
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_DEPOSITS_7_DAYS", "Gold deposits (7 days)") -- Quick views menu item | menu, ~40 chars | guild bank gold
ZO_CreateStringId("FURYSGUILDTOOLSET_WHO_PUT_GOLD_IN_THE_BANK", "Who put gold in the bank this week (dues, raffle tickets, donations).") -- Quick views menu item tooltip | tooltip, wraps | guild bank gold, dues, raffles
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_DEPOSITS_PER_MEMBER_30_DAYS", "Gold deposits per member (30 days)") -- Quick views menu item | menu, ~40 chars | guild bank gold
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_IN_AND_OUT_PER_MEMBER", "Gold in and out per member over 30 days.") -- Quick views menu item tooltip | tooltip, wraps | guild bank gold
ZO_CreateStringId("FURYSGUILDTOOLSET_JOINED_7_DAYS", "Joined (7 days)") -- Quick views menu item | menu, ~40 chars | guild roster joins
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYONE_WHO_JOINED_IN_THE_LAST", "Everyone who joined in the last 7 days.") -- Quick views menu item tooltip | tooltip, wraps | guild roster joins
ZO_CreateStringId("FURYSGUILDTOOLSET_LEFT_AND_KICKED_30_DAYS", "Left and kicked (30 days)") -- Quick views menu item | menu, ~40 chars | guild roster leaves and kicks
ZO_CreateStringId("FURYSGUILDTOOLSET_LEAVES_AND_KICKS_LAST_30_DAYS", "Leaves and kicks, last 30 days.") -- Quick views menu item tooltip | tooltip, wraps | guild roster leaves and kicks
ZO_CreateStringId("FURYSGUILDTOOLSET_PROMOTIONS_AND_DEMOTIONS_30_DAYS", "Promotions and demotions (30 days)") -- Quick views menu item | menu, ~40 chars | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_RANK_CHANGES_LAST_30_DAYS", "Rank changes, last 30 days.") -- Quick views menu item tooltip | tooltip, wraps | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_KICKS_AND_BLACKLIST_90_DAYS", "Kicks and blacklist (90 days)") -- Quick views menu item | menu, ~40 chars | guild kicks and blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_KICKS_AND_BLACKLIST_CHANGES_LAST_90", "Kicks and blacklist changes, last 90 days.") -- Quick views menu item tooltip | tooltip, wraps | guild kicks and blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_BIDS_AND_HIRES_90_DAYS", "Trader bids and hires (90 days)") -- Quick views menu item | menu, ~40 chars | guild trader bids and hiring
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_S_HIRED_TRADER_BIDS", "The guild's hired trader bids, hires and refunds.") -- Quick views menu item tooltip | tooltip, wraps | guild trader bids and hiring
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_SALES_TODAY", "Trader sales today") -- Quick views menu item | menu, ~40 chars | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERY_SALE_AT_THE_GUILD_S_2", "Every sale at the guild's trader today.") -- Quick views menu item tooltip | tooltip, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_ACTIVITY_PER_DAY_30_DAYS", "Bank activity per day (30 days)") -- Quick views menu item | menu, ~40 chars | guild bank per day
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS_AND_GOLD_IN_AND_OUT", "Items and gold in and out, day by day.") -- Quick views menu item tooltip | tooltip, wraps | guild bank per day
ZO_CreateStringId("FURYSGUILDTOOLSET_READY_MADE_SETUPS_FOR_COMMON_QUESTIONS", "Ready-made setups for common questions. Click to pick one:") -- tooltip first line of the Quick views button | tooltip, wraps | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_AT_THE_BOTTOM_CLEAR_FILTERS_BACK", "At the bottom: Clear filters (back to All, last 7 days) and Reload from LibHistoire.") -- tooltip last line of the Quick views button | tooltip, wraps | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEAR_FILTERS", "Clear filters") -- menu item at the bottom of Quick views | menu, ~40 chars | guild history filters
ZO_CreateStringId("FURYSGUILDTOOLSET_RELOAD_FROM_LIBHISTOIRE", "Reload from LibHistoire") -- menu item at the bottom of Quick views | menu, ~40 chars | LibHistoire
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_6", " to ") -- fragment: date range MM-DD .. X .. MM-DD in the When button | very tight | guild history time filter
ZO_CreateStringId("FURYSGUILDTOOLSET_TYPE", "Type: ") -- fragment: drop-down button label X .. event type | button 250 px, font shrinks | guild history filters
ZO_CreateStringId("FURYSGUILDTOOLSET_WHICH_EVENTS_OF", "Which events of ") -- fragment: tooltip X .. category name .. to show. Click to pick | tooltip, wraps | guild history filters
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_SHOW_CLICK_TO_PICK_THESE", " to show. Click to pick.\nThese are the game's own subcategories, plus finer ones (like Withdrawals not put back).") -- fragment: tooltip Which events of .. category name .. X | tooltip, wraps | guild history filters
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN_2", "When: ") -- fragment: drop-down button label X .. time range | button 180 px, font shrinks | guild history time filter
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_FAR_BACK_TO_LOOK_CLICK", "How far back to look. Click to pick, or Pick dates... for exact dates on a calendar.\nEverything kept = as many days as the History log keeps (settings).") -- tooltip of the When drop-down | tooltip, wraps | guild history time filter
ZO_CreateStringId("FURYSGUILDTOOLSET_WHICH_GUILDS_TO_SHOW", "Which guilds to show.") -- tooltip of the Guild drop-down | tooltip, wraps | guild history filters
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_TO_SHOW", "How to show ") -- fragment: tooltip X .. category name .. . Click to pick: | tooltip, wraps | guild history view mode
ZO_CreateStringId("FURYSGUILDTOOLSET_CLICK_TO_PICK", ". Click to pick:") -- fragment: tooltip How to show .. category name .. X | tooltip, wraps | guild history view mode
ZO_CreateStringId("FURYSGUILDTOOLSET_QUICK_VIEWS", "Quick views") -- drop-down menu button in the tab toolbar | 130 px, font shrinks | guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_HOPPER_JOINED_AND_LEFT_WITHIN", "Bank hopper: joined and left within <<1>>") -- blacklist note written by the addon, <<1>> = time stayed | game blacklist note, keep short | guild hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_WATCHED_JUST_JOINED_NOTE", "Watched: <<1>> just joined <<2>>. Note: <<3>>") -- alert (center screen and chat), <<1>> @name, <<2>> guild, <<3>> note | no limit | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLISTED_JUST_JOINED_ON_THE_BLACKLIST", "Blacklisted: <<1>> just joined <<2>>. On the <<3>> blacklist: <<4>>") -- alert, <<1>> @name, <<2>> guild joined, <<3>> blacklisting guild, <<4>> note | no limit | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_NOTE", "no note") -- placeholder when a blacklist note is empty | short | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_HOPPER_LEFT_AFTER_JOINING", "Hopper: <<1>> left <<2>> <<3>> after joining.") -- alert, <<1>> @name, <<2>> guild, <<3>> time stayed (like 2 hours) | no limit | guild hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_ADDED_TO_YOUR_WATCHLIST", " Added to your watchlist.") -- fragment appended to the hopper alert | no limit | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_JOINED_AND_LEFT_AGAIN_QUICKLY_SINCE", "<<1>> <<1[person/people]>> joined and left again quickly since your last login. /fgt badguys") -- alert with plural form, <<1>> count; /fgt badguys is a slash command | no limit | guild hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_BAD_GUYS_JOINED_WHILE_YOU_WERE", "Bad Guys: <<1>> joined <<2>> while you were offline.") -- alert, Bad Guys = tab name, <<1>> @name, <<2>> guild | no limit | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_WATCHLIST_REMOVED_THE_HISTORY_GAP_CHECK", "Watchlist: removed %d %s the History gap check had added from old history.") -- chat/notice line, %d count, %s person/people | no limit | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_PERSON_2", "person") -- word after a count (singular) | short | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_PEOPLE_2", "people") -- word after a count (plural) | short | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_UNKNOWN_2", "|c8A86B0unknown|r") -- list cell, muted color | ~120 px, ~15 chars | unknown trader location
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLISTED_3", "Blacklisted: ") -- fragment: Level cell X .. guild names | list cell 240 px | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_HOPPER_2", "Hopper: ") -- fragment: Level cell X .. guild names .. (new) | list cell 240 px | guild hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_4", " (new)") -- fragment appended after hopper guild names | list cell | guild hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_WATCH", "Watch") -- Level cell word for an entry on your own watchlist | list cell, short | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYONE", "Everyone") -- drop-down choice (Show filter) | tight, ~12 chars | roster and Bad Guys filters
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_HOPPERS", "New hoppers") -- choice in a Show drop-down on the Bad Guys tab | ~20 chars | guild hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_WATCHED", "Watched") -- choice in a Show drop-down on the Bad Guys tab | ~20 chars | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLISTED_ON_THE_GAME_S_BLACKLIST", "Blacklisted: on the game's blacklist of the guilds named, which keeps them out. Hopper (new): joined and left soon after, nothing done yet. Watch: on your own watchlist, which only you see and which blocks nothing.") -- column header tooltip (Level column) | tooltip, wraps | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLISTED_BY", "Blacklisted by") -- column header in a list | 200 px, ~25 chars | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_WHO_PUT_THEM_ON_THE_BLACKLIST", "Who put them on the blacklist, from the guild history. With several guilds, the guild follows each name. Unknown: they were blacklisted before the guild history saved on your PC starts, and the game can't tell who did it.") -- column header tooltip | tooltip, wraps | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_WHY_THEY_ARE_HERE_EACH_GUILD", "Why they are here: each guild's blacklist note, how long they stayed when they hopped, and your watch reason. A guild's blacklist only shows if your rank there can see it.") -- column header tooltip (Note column) | tooltip, wraps | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_NEWEST_OF_WHEN_THEY_WERE", "The newest of: when they were blacklisted, their last hop, or when you started watching them. Empty when they were blacklisted before your saved guild history starts.") -- column header tooltip (When column) | tooltip, wraps | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_5", "%s %s in %s.") -- chat line: @name, result text, guild | no limit | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_EDIT_BLACKLIST_NOTE", "Edit blacklist note") -- fragment: right-click menu item X .. guild suffix | menu, ~40 chars | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_GAME_S_EDIT_NOTE", "Opens the game's Edit Note box for ") -- fragment: tooltip, joined as X .. @name .. s guild note in .. guild | no limit | guild member notes
ZO_CreateStringId("FURYSGUILDTOOLSET_S_BLACKLIST_NOTE_IN", "'s blacklist note in ") -- fragment: tooltip Opens the game Edit Note box for .. @name .. X .. guild | tooltip, wraps | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_NO_LONGER_ON_THE_BLACKLIST", "%s is no longer on the %s blacklist.") -- chat line, %s @name, %s guild | no limit | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_NO_LONGER_ON_THE_BLACKLIST_2", "%s is no longer on the %s blacklist. Nothing was written.") -- chat line, %s @name, %s guild | no limit | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_HAS_A_NEW_BLACKLIST_NOTE", "has a new blacklist note") -- result text inserted in chat line @name X in guild | no limit | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVE_FROM_BLACKLIST", "Remove from blacklist") -- fragment: right-click menu item X .. guild suffix .. (asks first) | menu, ~40 chars | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_TAKES", "Takes ") -- fragment: tooltip X .. @name .. off the .. guild .. blacklist, so | tooltip, wraps | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_OFF_THE", " off the ") -- fragment: tooltip Takes .. @name .. X .. guild .. blacklist, so | tooltip, wraps | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLIST_SO_THEY_CAN_APPLY_AND", " blacklist, so they can apply and be invited again.") -- fragment: tooltip Takes .. @name .. off the .. guild .. X | tooltip, wraps | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVE_FROM_BLACKLIST_2", "Remove from blacklist?") -- confirm dialog title | one line, ~35 chars | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_TAKE_OFF_THE_BLACKLIST_NOTE", "Take %s off the %s blacklist?\n\nNote: %s") -- confirm dialog text, %s @name, %s guild, %s note | long, wraps | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVE", "Remove") -- confirm dialog button | ~14 chars | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_OFF_THE_BLACKLIST", "is off the blacklist") -- result text inserted in chat line @name X in guild | no limit | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_DISMISS_HOPPER", "Dismiss hopper (") -- fragment: right-click menu item X .. guild name .. ) | menu, ~40 chars | guild hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_TAKES_THIS_HOP_OFF_THE_LIST", "Takes this hop off the list: you decided it was nothing.") -- menu item tooltip | tooltip, wraps | guild hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_STOP_WATCHING", "Stop watching") -- right-click menu item and confirm dialog title | menu, ~30 chars | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_TAKES_THEM_OFF_YOUR_WATCHLIST_THEY", "Takes them off your watchlist. They stay here while they are blacklisted or a new hopper.") -- menu item tooltip | tooltip, wraps | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_TO_WATCHLIST", "Add to watchlist") -- right-click menu item and confirm dialog title | menu, ~30 chars | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_ADDS_THEM_TO_YOUR_OWN_WATCHLIST", "Adds them to your own watchlist, shared by all your guilds, with their note as the reason. You get an alert if they join any of your guilds.") -- menu item tooltip | tooltip, wraps | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_BY_ON", " by %s on %s") -- fragment in a tooltip line: by @name on date | tooltip, wraps | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_BY_WHOM_IS_UNKNOWN", " (by whom is unknown)") -- fragment in a tooltip line instead of by .. on .. | tooltip, wraps | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLISTED_IN_2", "Blacklisted in %s%s: %s") -- row tooltip line: guild, by part, note | tooltip, wraps | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_JOINED_3", "%s %s: joined %s, %s %s") -- row tooltip line: New hopper in/Hopped, guild, joined date, stay | tooltip, wraps | guild hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_HOPPER_IN", "New hopper in") -- word inserted at the start of a tooltip line before a guild name | tooltip | guild hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_HOPPED", "Hopped") -- word inserted at the start of a tooltip line before a guild name | tooltip | guild hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_ON_YOUR_WATCHLIST_SINCE", "On your watchlist since ") -- fragment: tooltip line X .. date .. : reason | tooltip, wraps | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_TO_WATCHLIST_ASKS_FIRST", "Add %d to watchlist (asks first)") -- bulk action menu item, %d count | menu, ~40 chars | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_TO_YOUR_WATCHLIST_EACH_WITH", "Add %d %s to your watchlist, each with their note as the reason?\n\n%s") -- confirm dialog text, %d count, %s person/people, %s name list | long, wraps | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_STOP_WATCHING_ASKS_FIRST", "Stop watching %d (asks first)") -- bulk action menu item, %d count | menu, ~40 chars | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_TAKE_OFF_YOUR_WATCHLIST", "Take %d %s off your watchlist?\n\n%s") -- confirm dialog text, %d count, %s person/people, %s name list | long, wraps | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLIST_IN_ASKS_FIRST", "Blacklist %d in %s (asks first)") -- bulk action menu item, %d count, %s guild | menu, ~40 chars | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLIST_IN", "Blacklist in ") -- confirm dialog title and bulk progress title: X .. guild name | one line, ~35 chars | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_TO_THE_BLACKLIST_OF_EACH", "Add %d %s to the blacklist of %s, each with their note here as the blacklist note?\n\n%s\n\nNobody is kicked and no mail is sent: use a row's own menu for that. They are added one at a time, about %d seconds in all.") -- confirm dialog text, %d count, %s person/people, %s guild, %s names, %d seconds | long, wraps | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLIST_3", "Blacklist ") -- fragment: confirm dialog button X .. count | button ~14 chars | watchlist and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLISTED_IN_YOUR_GUILDS_NEW_HOPPERS", "Blacklisted in your guilds: %d. New hoppers: %d. Watched: %d.") -- status line under the Bad Guys list, joined after Showing | no limit, wraps | guild blacklist and bank hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOWING", "Showing %d. ") -- fragment: status line prefix, followed by the Blacklisted in your guilds line | no limit | guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_HOPPERS_SHOW_ONCE_THE_HOPPER_REPORT", " Hoppers show once the hopper report is on.") -- fragment: appended to the Bad Guys status line | no limit | guild bank hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_HOPPER_LIMIT", " Hopper limit: ") -- fragment: appended to status line, followed by a list like Guild 48h | no limit | guild bank hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYONE_TO_KEEP_OUT_OR_KEEP", "Everyone to keep out or keep an eye on: blacklisted in your guilds, new bank hoppers and your own watchlist.") -- hover tip of the Bad Guys tab | long, wraps | guild blacklist and bank hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_BAD_GUYS_NEW", "Bad Guys (%d, %d new)") -- tab title in the report window | tight, ~20 chars | guild blacklist and bank hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_BAD_GUYS", "Bad Guys (%d)") -- tab title in the report window | tight, ~16 chars | guild blacklist and bank hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_ONE_LIST_WITH_A_LEVEL_FOR", "One list with a level for each person. Blacklisted: on the game's blacklist of the guilds named, which keeps them out. Hopper (new): joined one of your guilds and left again soon after, often to empty the bank. Watch: on your own watchlist, shared by all your guilds, which only you see and which blocks nothing.") -- about text (help paragraph) of the Bad Guys tab | long, wraps | guild blacklist and bank hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLISTED_BY_THE_OFFICER_WHO_PUT", "Blacklisted by: the officer who put them on each guild's blacklist, read from the guild history and kept for good. Unknown: blacklisted before the history saved on your PC starts, or in a guild not ticked under Guilds to get alerts from.") -- about text (help paragraph) of the Bad Guys tab | long, wraps | guild blacklist and guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_RIGHT_CLICK_SOMEONE_TO_DISMISS_A", "Right-click someone to dismiss a hop, watch them or stop watching them, or kick and blacklist them. Blacklisting someone moves them up: the hopper note or your watch reason fills in the reason box.") -- about text (help paragraph) of the Bad Guys tab | long, wraps | guild blacklist and right-click menu
ZO_CreateStringId("FURYSGUILDTOOLSET_HOPPERS_NEED_BANK_HOPPERS_TURNED_ON", "Hoppers need Bank hoppers turned on. How soon a leave counts (48 hours to start), and the alert when someone here joins, are set for each guild on the Guild rules settings page.") -- about text (help paragraph) of the Bad Guys tab | long, wraps | guild bank hoppers settings
ZO_CreateStringId("FURYSGUILDTOOLSET_NOBODY_HERE_MATCHES_SHOW_GUILD_AND", "Nobody here matches Show, Guild and the search box. Set Show to Everyone, Guild to All guilds, or clear the search.") -- empty-list text of the Bad Guys tab | long, wraps | list filters (Show, Guild, search)
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_BAD_GUYS_NOBODY_IS_BLACKLISTED", "No bad guys: nobody is blacklisted in your guilds, a new hopper or on your watchlist.") -- empty-list text of the Bad Guys tab | long, wraps | guild blacklist and bank hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOW_EVERYONE_OR_ONLY_THE_BLACKLISTED", "Show everyone, or only the blacklisted, the new hoppers or the people you watch.") -- hover tip of the Show drop-down button | long, wraps | Bad Guys list filter
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOW_EVERYONE_OR_ONLY_PEOPLE_BLACKLISTED", "Show everyone, or only people blacklisted in or hopped from the guilds you tick. Your watchlist belongs to no guild, so watch-only people show under All guilds.") -- hover tip of the Guild drop-down button | long, wraps | Bad Guys list filter
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLIST_ALL_NEW_HOPPERS", "Blacklist all new hoppers") -- footer button in the Bad Guys tab (Fury button) | ~30 chars, font shrinks | guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLISTS_EVERY_NEW_HOPPER_ON_THIS", "Blacklists every new hopper on this list in the guild they hopped. Asks first.") -- hover tip of the Blacklist all new hoppers button | long, wraps | guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_NEW_HOPPERS_TO_BLACKLIST", "No new hoppers to blacklist.") -- chat line | no limit | guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLIST_HOPPERS", "Blacklist hoppers") -- confirm dialog title | one line, ~30 chars | guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_TO_YOUR_GUILD_BLACKLISTS", "Add <<1>> <<1[person/people]>> to your guild blacklists?") -- confirm dialog text, <<1>> = count with plural form | no limit | guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_GUILDS_WHERE_MAIL_MEMBERS_YOU", "\n\nIn guilds where Mail members you blacklist is on, each of them is mailed the reason.") -- fragment: appended to confirm text; Mail members you blacklist is a setting name | no limit | blacklist mail
ZO_CreateStringId("FURYSGUILDTOOLSET_ENABLE_HOPPER_REPORT", "Enable hopper report") -- settings checkbox label | ~45 chars, wraps | bank hoppers report
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_SOON_A_LEAVE_COUNTS_KICKS", "How soon a leave counts, kicks, the watchlist and the blacklist note are set for each guild in its own box on the Guild rules page. The watchlist itself is shared by all your guilds.") -- settings description text | long, wraps | bank hoppers settings
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_PAGE_WHERE_4", "Opens the Guild rules page, where each guild's hopper settings are set: how soon a leave counts, kicks, the watchlist and the blacklist note.") -- settings button tooltip (Open Guild rules button) | long, wraps | bank hoppers settings
ZO_CreateStringId("FURYSGUILDTOOLSET_OPEN_THE_REPORT_AT_LOGIN_WHEN_2", "Open the report at login when there are new hoppers") -- settings checkbox label | ~45 chars, wraps | bank hoppers report
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_HOPPERS_AND_WATCHLIST", "Bank hoppers and watchlist") -- name of a settings box, referenced in other texts | one line, ~40 chars | bank hoppers and watchlist
ZO_CreateStringId("FURYSGUILDTOOLSET_FLAG_IF_THEY_LEAVE_WITHIN_HOURS", "Flag if they leave within (hours)") -- Guild rules page slider label (per guild) | ~45 chars, wraps | bank hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_ALSO_LIST_PEOPLE_WHO_WERE_KICKED", "Also list people who were kicked") -- Guild rules page checkbox label (per guild) | ~45 chars, wraps | bank hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_HOPPERS_TO_THE_WATCHLIST_AUTOMATICALLY", "Add hoppers to the watchlist automatically") -- Guild rules page checkbox label (per guild) | ~45 chars, wraps | bank hoppers watchlist
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLIST_NOTE", "Blacklist note") -- Guild rules page editbox label (per guild) | ~45 chars | guild blacklist note
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_HOW_LONG_THEY_STAYED", "<<1>> is how long they stayed.") -- tooltip of the Blacklist note editbox, <<1>> = time they stayed | long, wraps | guild blacklist note
ZO_CreateStringId("FURYSGUILDTOOLSET_ALERT_WHEN_A_WATCHED_OR_BLACKLISTED", "Alert when a watched or blacklisted person joins") -- Guild rules page checkbox label (per guild) | ~45 chars, wraps | watchlist and blacklist alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_ANYONE_ON_YOUR_WATCHLIST_OR_ANYONE", "Anyone on your watchlist, or anyone blacklisted in another of your guilds, joining this guild.") -- tooltip of the alert checkbox | long, wraps | watchlist and blacklist alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_OFFICER_LIMIT", "Officer limit") -- drop-down choice on Guild rules page (which limit a rank uses) | ~25 chars | inactivity limits
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBER_LIMIT", "Member limit") -- drop-down choice on Guild rules page (which limit a rank uses) | ~25 chars | inactivity limits
ZO_CreateStringId("FURYSGUILDTOOLSET_RECRUIT_LIMIT", "Recruit limit") -- drop-down choice on Guild rules page (which limit a rank uses) | ~25 chars | inactivity limits
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_CHECKED", "Not checked") -- drop-down choice on Guild rules page (rank not checked) | ~25 chars | inactivity limits
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLINE_3", "Online") -- player status name, shown in tooltip and Show filter choice | tight, ~12 chars | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_AWAY", "Away") -- player status name in roster tooltip | ~15 chars | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_DO_NOT_DISTURB", "Do not disturb") -- player status name in roster tooltip | ~15 chars | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_OFFLINE_3", "Offline") -- player status name, shown in tooltip, Show filter choice and column header | tight, ~10 chars | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_ALDMERI_DOMINION", "Aldmeri Dominion") -- alliance name in roster tooltip | ~20 chars | game alliances
ZO_CreateStringId("FURYSGUILDTOOLSET_DAGGERFALL_COVENANT", "Daggerfall Covenant") -- alliance name in roster tooltip | ~20 chars | game alliances
ZO_CreateStringId("FURYSGUILDTOOLSET_EBONHEART_PACT", "Ebonheart Pact") -- alliance name in roster tooltip | ~20 chars | game alliances
ZO_CreateStringId("FURYSGUILDTOOLSET_DRAGONKNIGHT", "Dragonknight") -- class name in roster tooltip | ~15 chars | game classes
ZO_CreateStringId("FURYSGUILDTOOLSET_SORCERER", "Sorcerer") -- class name in roster tooltip | ~15 chars | game classes
ZO_CreateStringId("FURYSGUILDTOOLSET_NIGHTBLADE", "Nightblade") -- class name in roster tooltip | ~15 chars | game classes
ZO_CreateStringId("FURYSGUILDTOOLSET_WARDEN", "Warden") -- class name in roster tooltip | ~15 chars | game classes
ZO_CreateStringId("FURYSGUILDTOOLSET_NECROMANCER", "Necromancer") -- class name in roster tooltip | ~15 chars | game classes
ZO_CreateStringId("FURYSGUILDTOOLSET_TEMPLAR", "Templar") -- class name in roster tooltip | ~15 chars | game classes
ZO_CreateStringId("FURYSGUILDTOOLSET_ARCANIST", "Arcanist") -- class name in roster tooltip | ~15 chars | game classes
ZO_CreateStringId("FURYSGUILDTOOLSET_HI", "Hi <<1>>, ") -- default contact text (whisper or mail body), <<1>> = @name | no limit | guild member contact
ZO_CreateStringId("FURYSGUILDTOOLSET_WE_MISS_YOU_IN", "We miss you in <<2>>") -- default mail subject, <<2>> = guild | in-game mail subject, ~40 chars | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_HI_YOU_HAVEN_T_LOGGED_IN", "Hi <<1>>, you haven't logged in to <<2>> for <<3>> days, and our limit for your rank is <<4>> days. If you'll be away for a while, let an officer know and we'll hold your spot. Otherwise you may be removed to make room for active players. Hope to see you soon!") -- default mail text to inactive member, <<1>>-<<4>> placeholders | no limit | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVED_FROM_THE_ROSTER", "Removed from the roster") -- default note when kicking (blacklist reason) | ~60 chars | guild roster kick
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVED_FROM_FOR_INACTIVITY", "Removed from <<2>> for inactivity") -- default mail subject after inactivity kick, <<2>> = guild | mail subject, ~40 chars | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_HI_YOU_WERE_REMOVED_FROM_BECAUSE", "Hi <<1>>,\n\nYou were removed from <<2>> because you hadn't logged in for <<3>> days, and our limit for your rank is <<4>> days. Nothing personal, we just keep spots open for active players.\n\nIf you come back to the game, you're welcome back! Mail or whisper an officer, or apply to <<2>> again.\n\nHope to see you soon!") -- default mail text after inactivity kick, <<1>>-<<4>> placeholders | no limit | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_BLACKLIST", "<<2>> guild blacklist") -- default mail subject after blacklisting, <<2>> = guild | mail subject, ~40 chars | guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_HI_YOU_HAVE_BEEN_ADDED_TO", "Hi <<1>>,\n\nYou have been added to the <<2>> guild blacklist for this reason:\n\n<<3>>\n\nThis means you can't rejoin or apply to <<2>>.") -- default mail text after blacklisting, <<3>> = reason | no limit | guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_BEEN_OFFLINE_LONGER_THAN_YOUR_LIMIT", "<<1>> <<1[member has/members have]>> been offline longer than your limit. /fgt inactive") -- alert at login (center screen), <<1>> = count with plural form | one line, no hard limit | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_SINCE", " (since ") -- fragment: joined as duration .. X .. date .. ) | no limit | roster rank and join time
ZO_CreateStringId("FURYSGUILDTOOLSET_SINCE_BEFORE", "since before ") -- fragment: joined as X .. date, start older than roster history | no limit | roster rank and join time
ZO_CreateStringId("FURYSGUILDTOOLSET_NONE_SINCE", "none since ") -- fragment: joined as X .. date, last promotion unknown since date | no limit | roster promotions
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLINE_NOW", "|c5EE6A0online now|r") -- roster cell and tooltip value, colored | ~15 chars | guild roster last online
ZO_CreateStringId("FURYSGUILDTOOLSET_AGO_2", " ago)") -- fragment: joined as date ( duration .. X | no limit | guild roster last online
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOW_ONLY_SOME_RANKS_RANKS_ARE", "Show only some ranks. Ranks are listed in the guild's own order.") -- hover tip of the Rank drop-down button | long, wraps | roster filter
ZO_CreateStringId("FURYSGUILDTOOLSET_RANK_KEEPS_EACH_RANK_TOGETHER_SORTED", "Rank keeps each rank together (sorted within each rank). None shows one list.") -- hover tip of the Group drop-down button (choices Rank, None) | long, wraps | roster sorting
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_3", "Members (%d)") -- tab title in the report window, %d = count | tight, ~18 chars | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_4", "Members (%d/%d)") -- tab title in the report window, %d/%d = shown/total | tight, ~20 chars | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_LEVEL_2", "level ") -- fragment: roster cell, joined as X .. level number | column 54 px, very tight | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLINE_AWAY_DO_NOT_DISTURB_OR", "Online, away, do not disturb or offline. Click to sort by how long they have been offline: online first, then the shortest time offline. Click again to reverse.") -- hover tip of the status column header | long, wraps | roster sorting
ZO_CreateStringId("FURYSGUILDTOOLSET_ALLIANCE", "Alliance") -- column title (icon shown, title used in tooltip) | tight | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_ALLIANCE_OF_THE_CHARACTER_THEY", "The alliance of the character they are on, or were on last.") -- hover tip of the alliance column header | long, wraps | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_LOCATION", "Location") -- column header, width 125 px | tight, ~15 chars | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_WHERE_THE_CHARACTER_THEY_ARE_ON", "Where the character they are on is, or was when they logged off.") -- hover tip of the location column header | long, wraps | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_CLASS", "Class") -- column title (icon shown, title used in tooltip) | tight | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_CLASS_OF_THE_CHARACTER_THEY", "The class of the character they are on, or were on last.") -- hover tip of the class column header | long, wraps | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_LEVEL_OR_CHAMPION_POINTS_AT_LEVEL", "Level, or Champion Points at level 50.") -- hover tip of the level column header | long, wraps | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_TIME_IN_GUILD", "Time in guild") -- column header, width timeWidth (~100 px) | tight, ~14 chars | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_LONG_THEY_HAVE_BEEN_IN", "How long they have been in the guild, from their latest join in roster history. \"before <date>\" means they joined before the oldest roster history you have.") -- hover tip of the Time in guild column header | long, wraps | roster history
ZO_CreateStringId("FURYSGUILDTOOLSET_TIME_AT_RANK", "Time at rank") -- column header, width timeWidth (~100 px) | tight, ~14 chars | guild roster ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_LONG_THEY_HAVE_HELD_THEIR", "How long they have held their current rank, from roster history. \"before <date>\" means their rank has not changed since the oldest roster history you have.") -- hover tip of the Time at rank column header | long, wraps | roster history
ZO_CreateStringId("FURYSGUILDTOOLSET_LAST_ONLINE", "Last online") -- column header, width 145 px (95 px on Inactive tab) | tight, ~15 chars | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_BEFORE", "before") -- roster cell in compact view: joined before the oldest history | column, very tight, ~8 chars | roster history
ZO_CreateStringId("FURYSGUILDTOOLSET_BEFORE_2", "before ") -- fragment: roster cell, joined as X .. date | column, tight | roster history
ZO_CreateStringId("FURYSGUILDTOOLSET_AGO_3", " ago  |cB4B0D8") -- fragment: roster cell, joined as duration .. X .. date, keep color code | column, tight | last online
ZO_CreateStringId("FURYSGUILDTOOLSET_STATUS_2", "Status: ") -- fragment: roster row tooltip line label, joined as X .. status | no limit | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_CHARACTER_2", "Character: ") -- fragment: roster row tooltip line label, joined as X .. character names | no limit | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_LOCATION_2", "Location: ") -- fragment: roster row tooltip line label, joined as X .. zone | no limit | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_GUILD", "In guild: ") -- fragment: roster row tooltip line label, joined as X .. time in guild | no limit | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_HELD", ", held ") -- fragment: tooltip, joined as Rank: name .. X .. time at rank | no limit | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_LAST_PROMOTED", "Last promoted: ") -- fragment: roster row tooltip line label, joined as X .. date | no limit | guild promotions
ZO_CreateStringId("FURYSGUILDTOOLSET_LAST_ONLINE_2", "Last online: ") -- fragment: roster row tooltip line label, joined as X .. date or online now | no limit | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLINE_NOW_2", "online now") -- tooltip value after Last online | no limit | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTE_2", "Note: ") -- fragment: roster row tooltip line label, joined as X .. member note | no limit | guild member notes
ZO_CreateStringId("FURYSGUILDTOOLSET_NONE_3", "(none)") -- tooltip value when there is no member note | ~10 chars | guild member notes
ZO_CreateStringId("FURYSGUILDTOOLSET_C_OPEN", "%s %d/%d (|c%s%d open|r)") -- part of the slot summary line, %s guild %d/%d used/max (%d open) | no limit | guild member slots
ZO_CreateStringId("FURYSGUILDTOOLSET_SLOTS", "Slots: ") -- fragment: status line prefix, followed by the guild slot list | no limit | guild member slots
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_LONG_THEY_HAVE_BEEN_OFFLINE", "How long they have been offline.") -- hover tip of the Offline column header | long, wraps | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_LIMIT", "Limit") -- column header, width 45 px | very tight, ~6 chars | inactivity limit
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_INACTIVITY_LIMIT_FOR_THEIR_RANK", "The inactivity limit for their rank, in days.") -- hover tip of the Limit column header | long, wraps | inactivity limit
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_GUILD_2", "In guild") -- column header on Inactive tab, width 150 px | tight, ~18 chars | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_NO_LONGER_IN_NOTHING_WAS", "%s is no longer in %s. Nothing was written.") -- chat line, %s = @name, %s = guild | no limit | guild member notes
ZO_CreateStringId("FURYSGUILDTOOLSET_EDIT_NOTE", "Edit note") -- right-click menu item | ~30 chars | guild member notes
ZO_CreateStringId("FURYSGUILDTOOLSET_S_GUILD_NOTE_IN", "'s guild note in ") -- fragment: tooltip, joined as Opens ... for .. @name .. X .. guild | no limit | guild member notes
ZO_CreateStringId("FURYSGUILDTOOLSET_PROMOTE_ASKS_FIRST", "Promote (asks first)") -- right-click menu item | ~30 chars | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_UP_ONE_RANK_TO", "Up one rank, to ") -- fragment: menu item tooltip, joined as X .. rank name | no limit | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_DOWN_ONE_RANK_TO", "Down one rank, to ") -- fragment: menu item tooltip, joined as X .. rank name | no limit | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_MAKE_GUILD_MASTER_ASKS_TWICE", "Make guild master (asks twice)") -- right-click menu item | ~35 chars | guild master transfer
ZO_CreateStringId("FURYSGUILDTOOLSET_MAKES", "Makes ") -- fragment: tooltip, X .. @name .. the guild master of .. guild .. You drop to .. rank | no limit | guild master
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_MASTER_OF", " the guild master of ") -- fragment: tooltip, joined as Makes .. @name .. X .. guild | no limit | guild master transfer
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_DROP_TO", ". You drop to ") -- fragment: tooltip, joined as ... guild .. X .. rank name | no limit | guild master transfer
ZO_CreateStringId("FURYSGUILDTOOLSET_MAKE_GUILD_MASTER", "Make guild master?") -- confirm dialog title | one line, ~30 chars | guild master transfer
ZO_CreateStringId("FURYSGUILDTOOLSET_MAKE_THE_GUILD_MASTER_OF_YOU", "Make %s the guild master of %s?\n\nYou drop to %s and can't take it back yourself. The game asks once more.") -- confirm dialog text, %s @name, %s guild, %s rank | no limit | guild master transfer
ZO_CreateStringId("FURYSGUILDTOOLSET_CONTINUE", "Continue") -- confirm dialog button | ~14 chars | guild master transfer
ZO_CreateStringId("FURYSGUILDTOOLSET_S_RANK_CHANGED_NOTHING_WAS_DONE", "%s's rank changed. Nothing was done.") -- chat line, %s = @name | no limit | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_THE_WE_MISS_YOU_TEXT", "Mail the \"we miss you\" text") -- right-click menu item | ~35 chars | inactive members mail
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITE_TO_GROUP", "Invite to group") -- right-click menu item | ~30 chars | grouping (party)
ZO_CreateStringId("FURYSGUILDTOOLSET_SENDS", "Sends ") -- fragment: tooltip, joined as X .. @name .. invite text | no limit | group and Tales of Tribute invites
ZO_CreateStringId("FURYSGUILDTOOLSET_A_GROUP_INVITE_LIKE_THE_GAME", " a group invite, like the game's guild roster.") -- fragment: tooltip, joined as Sends .. @name .. X | no limit | grouping (party)
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITE_TO_TALES_OF_TRIBUTE", "Invite to Tales of Tribute") -- right-click menu item | ~35 chars | Tales of Tribute card game
ZO_CreateStringId("FURYSGUILDTOOLSET_A_TALES_OF_TRIBUTE_INVITE_LIKE", " a Tales of Tribute invite, like the game's guild roster.") -- fragment: tooltip, joined as Sends .. @name .. X | no limit | Tales of Tribute card game
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_FRIEND", "Add friend") -- right-click menu item | ~30 chars | friends list
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_GAME_S_FRIEND_REQUEST", "Opens the game's friend request box for ") -- fragment: tooltip, joined as X .. @name .. . | no limit | friends list
ZO_CreateStringId("FURYSGUILDTOOLSET_WHISPER_THE_CONTACT_TEXT", "Whisper the contact text") -- right-click menu item | ~30 chars | guild member contact
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_THE_CONTACT_TEXT", "Mail the contact text") -- right-click menu item | ~30 chars | guild member contact
ZO_CreateStringId("FURYSGUILDTOOLSET_GIVE_RAFFLE_TICKETS", "Give raffle tickets") -- right-click menu item with submenu | ~30 chars | guild raffles
ZO_CreateStringId("FURYSGUILDTOOLSET_DISMISS_UNTIL_THEY_LOG_IN_AND", "Dismiss (until they log in and go over again)") -- right-click menu item on Inactive tab | ~50 chars | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_PENDING_INVITE", "pending invite") -- search keyword, not shown: must stay all lowercase to match the search box | not shown | guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_PENDING_INVITE_2", "|c8A86B0Pending invite|r") -- roster cell for pending invites, colored | column ~125 px, tight | guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITED_HASN_T_ANSWERED_YET_JOINS", "%s - %s\nInvited, hasn't answered yet. Joins as %s.\nRight-click to take the invite back.") -- row tooltip, %s @name, %s guild, %s rank | no limit | guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITE_TO_GROUP_2", "Invite %d to group") -- bulk right-click menu item, %d = count | ~30 chars | grouping (party)
ZO_CreateStringId("FURYSGUILDTOOLSET_SENDS_A_GROUP_INVITE_TO_EACH", "Sends a group invite to each picked member who is online and not in your group yet.") -- hover tip of the bulk group invite menu item | long, wraps | grouping (party)
ZO_CreateStringId("FURYSGUILDTOOLSET_GROUP_INVITES", "Group invites") -- progress title of a bulk action | ~30 chars | grouping (party)
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_RANK_AND_KICK_PICK_ROWS", "Set rank and Kick: pick rows from one guild") -- bulk right-click menu item | ~45 chars | guild ranks and kicks
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_RANK_AND_KICK_WORK_ON", "Set rank and Kick work on one guild at a time. Pick one guild with the Guild drop-down, then pick the rows.") -- chat line | no limit | guild ranks and kicks
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_RANK_OF", "Set rank of %d") -- bulk right-click menu item with submenu, %d = count | ~30 chars | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_RANK_BELOW_YOURS", "No rank below yours") -- submenu item, disabled | ~25 chars | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_KICK_FROM_ASKS_FIRST", "Kick %d from %s (asks first)") -- bulk right-click menu item, %d count, %s guild | ~40 chars | guild kicks
ZO_CreateStringId("FURYSGUILDTOOLSET_NOBODY_YOU_PICKED_CAN_BE_SET", "Nobody you picked can be set to %s: they are already that rank, at or above your rank, or your rank can't promote or demote.") -- chat line, %s = rank name | no limit | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_IN_TO_THEY_ARE_DONE", "Set %d %s in %s to %s?\n\n%s%s\n\nThey are done one at a time, about %d seconds in all.") -- confirm dialog text, %d count, %s member(s), %s guild, %s rank, %s%s names/left out, %d secs | no limit | ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_LEFT_OUT_ALREADY_THAT_RANK_AT", "\n\n%d left out (already that rank, at or above your rank, or not allowed).") -- fragment: appended to the confirm dialog text, %d count | no limit | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_RANK_TO", "Set rank to ") -- fragment: bulk progress title, joined as X .. rank name | ~30 chars | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_NOBODY_YOU_PICKED_CAN_BE_KICKED", "Nobody you picked can be kicked: they are at or above your rank, or no longer in %s.") -- chat line, %s = guild | no limit | guild kicks
ZO_CreateStringId("FURYSGUILDTOOLSET_AND_MORE_WITH_A_NOTE", "and %d more with a note") -- line in a confirm dialog list, %d = count | no limit | guild member notes
ZO_CreateStringId("FURYSGUILDTOOLSET_THESE_HAVE_A_MEMBER_NOTE_READ", "\n\n|cFFC040These have a member note. Read them before you kick:|r\n") -- fragment: confirm dialog text before a list of notes, keep color codes | no limit | guild kicks
ZO_CreateStringId("FURYSGUILDTOOLSET_KICK_FROM", "Kick from ") -- fragment: confirm dialog title, joined as X .. guild | one line, ~30 chars | guild kicks
ZO_CreateStringId("FURYSGUILDTOOLSET_KICK_FROM_NO_MAIL_IS_SENT", "Kick %d %s from %s?\n\n%s%s%s\n\nNo mail is sent and nobody is blacklisted: use a row's own menu for that. They are removed one at a time, about %d seconds in all.") -- confirm dialog text, %d count, %s member(s), %s guild, %s%s%s, %d seconds | no limit | guild kicks
ZO_CreateStringId("FURYSGUILDTOOLSET_LEFT_OUT_AT_OR_ABOVE_YOUR", "\n\n%d left out (at or above your rank).") -- fragment: appended to the confirm dialog text, %d count | no limit | guild kicks
ZO_CreateStringId("FURYSGUILDTOOLSET_KICK_2", "Kick ") -- fragment: confirm dialog button, joined as X .. count | ~14 chars | guild kicks
ZO_CreateStringId("FURYSGUILDTOOLSET_PENDING_AT_THE_BOTTOM", " %d pending %s at the bottom.") -- fragment: status line, %d count, %s invite or invites | no limit | guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITE_3", "invite") -- fragment: singular word put into %s of the pending line | ~12 chars | guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITES", "invites") -- fragment: plural word put into %s of the pending line | ~12 chars | guild invites
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_CLICK_A_COLUMN_HEADER_TO", "%s: %d members.%s Click a column header to sort. Join and rank dates come from roster history; hover a row for the character, dates and full note.") -- status line under the Members list, %s guilds, %d count, %s pending part | no limit, wraps | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_OFFICERS_D_MEMBERS_D_RECRUITS_D", "%s: officers %dd, members %dd, recruits %dd") -- part of the Inactive status line, %s guild, %d days each | no limit | inactivity limits
ZO_CreateStringId("FURYSGUILDTOOLSET_OFF_4", ": off") -- fragment: joined as guild name .. X (inactivity check off) | no limit | inactivity limits
ZO_CreateStringId("FURYSGUILDTOOLSET_LIMITS", "%s  Limits: %s.") -- status line under the Inactive list, %s slots, %s limit list | no limit, wraps | inactivity limits
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYONE_IN_YOUR_GUILDS_STATUS_ALLIANCE", "Everyone in your guilds: status, alliance, rank, location, class, level, time in guild, time at rank, last online and note. Hover a row for their character and last promotion.") -- hover tip of the Members tab | long, wraps | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_MEMBERS_MATCH_CLEAR_THE_SEARCH", "No members match. Clear the search, or set Show and Rank back to Everyone and All.") -- empty-list text of the Members tab | long, wraps | roster filters
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYONE_OR_ONLY_MEMBERS_WHO_ARE", "Everyone, or only members who are online now, or only those who are offline.") -- hover tip of the Show drop-down button | long, wraps | roster filter
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_WHICH_GUILDS_TO_SHOW", "Pick which guilds to show.") -- hover tip of the Guild drop-down button | long, wraps | roster filter
ZO_CreateStringId("FURYSGUILDTOOLSET_INACTIVITY_ALERTS_ON_THE_GUILD_RULES", "Inactivity alerts (on the Guild rules page)") -- name of the feature in a feature-is-off note on the Inactive tab | one line, ~45 chars | inactivity alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_WHO_HAVE_BEEN_OFFLINE_LONGER", "Members who have been offline longer than the limit for their rank, and how many guild slots are open. Limits and ranks are on the Guild rules settings page (Guild Toolset settings > Guild rules > Open Guild rules settings).") -- hover tip of the Inactive tab | long, wraps | inactivity limits
ZO_CreateStringId("FURYSGUILDTOOLSET_INACTIVE", "Inactive (%d)") -- tab title in the report window, %d = count | tight, ~16 chars | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_LISTS_MEMBERS_WHO_HAVE_BEEN_OFFLINE", "Lists members who have been offline longer than the limit for their rank, so you can free up slots.") -- first-run setup guide, feature list text and settings text | long, wraps | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_RIGHT_CLICK_A_MEMBER_TO_MAIL", "Right-click a member to mail them a \"we miss you\" text, set their rank, kick them or dismiss them. Every change asks first.") -- about text (help paragraph) of the Inactive tab | long, wraps | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_LIMITS_30_DAYS_FOR_OFFICERS_21", "Limits (30 days for officers, 21 for members and 14 for recruits to start) are set for each guild on the Guild rules settings page.") -- about text (help paragraph) of the Inactive tab | long, wraps | inactivity limits
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_ONE_IS_OVER_THEIR_LIMIT", "No one is over their limit.") -- empty-list text of the Inactive tab | long, wraps | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_DISMISS_SHOWN", "Dismiss shown") -- footer button on the Inactive tab (Fury button) | ~20 chars, font shrinks | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_HIDES_EVERYONE_LISTED_UNTIL_THEY_LOG", "Hides everyone listed until they log in again. Asks first.") -- hover tip of the Dismiss shown button | long, wraps | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_DISMISS_INACTIVE", "Dismiss inactive") -- confirm dialog title | one line, ~30 chars | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_HIDE_THE_SHOWN_UNTIL_THEY_LOG", "Hide the <<1>> <<1[member/members]>> shown until they log in again?") -- confirm dialog text, <<1>> = count with plural form | no limit | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOW_DISMISSED_AGAIN", "Show dismissed again") -- footer button on the Inactive tab (Fury button) | ~22 chars, font shrinks | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_BRINGS_BACK_EVERYONE_YOU_DISMISSED", "Brings back everyone you dismissed.") -- hover tip of the Show dismissed again button | long, wraps | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_ALERT_AT_LOGIN", "Alert at login") -- settings checkbox label | ~45 chars, wraps | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_TELL_ME_AT_LOGIN_HOW_MANY", "Tell me at login how many members are over their limit.") -- settings checkbox tooltip | long, wraps | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_INACTIVITY_LIMITS_THE_LIMIT_FOR_EACH", "Inactivity limits, the limit for each rank and the contact texts are set for each guild in its own box on the Guild rules page.") -- settings description text | long, wraps | inactivity limits
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_PAGE_WHERE_5", "Opens the Guild rules page, where each guild's inactivity limits, the limit for each rank, and the \"we miss you\", kick and blacklist mails are set.") -- settings button tooltip (Open Guild rules button) | long, wraps | inactivity limits and mails
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_AND_INACTIVITY", "Members and inactivity") -- name of a settings box | one line, ~40 chars | guild roster and inactivity
ZO_CreateStringId("FURYSGUILDTOOLSET_INACTIVITY_ALERTS", "Inactivity alerts") -- settings checkbox label | ~45 chars | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_OFFICER_LIMIT_DAYS_OFFLINE", "Officer limit (days offline)") -- Guild rules page slider label (per guild) | ~45 chars, wraps | inactivity limits
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBER_LIMIT_DAYS_OFFLINE", "Member limit (days offline)") -- Guild rules page slider label (per guild) | ~45 chars, wraps | inactivity limits
ZO_CreateStringId("FURYSGUILDTOOLSET_RECRUIT_LIMIT_DAYS_OFFLINE", "Recruit limit (days offline)") -- Guild rules page slider label (per guild) | ~45 chars, wraps | inactivity limits
ZO_CreateStringId("FURYSGUILDTOOLSET_FOR_EACH_RANK_CHOOSE_WHICH_LIMIT", "For each rank, choose which limit applies, or Not checked.") -- Guild rules page description text | long, wraps | inactivity limits
ZO_CreateStringId("FURYSGUILDTOOLSET_NAME_GUILD_DAYS_OFFLINE_THEIR_LIMIT", "<<1>> = @name, <<2>> = guild, <<3>> = days offline, <<4>> = their limit in days. Nothing is sent until you press Enter or Send.") -- Guild rules page description text, explains placeholders | long, wraps | guild member contact texts
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_TAB_SUBJECT", "Members tab: subject") -- Guild rules page editbox label (per guild) | ~45 chars | guild member contact texts
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_TAB_MESSAGE", "Members tab: message") -- Guild rules page multiline editbox label | ~45 chars | guild member contact texts
ZO_CreateStringId("FURYSGUILDTOOLSET_INACTIVE_TAB_SUBJECT", "Inactive tab: subject") -- Guild rules page editbox label (per guild) | ~45 chars | inactive members mail
ZO_CreateStringId("FURYSGUILDTOOLSET_INACTIVE_TAB_MESSAGE", "Inactive tab: message") -- Guild rules page multiline editbox label | ~45 chars | inactive members mail
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLIST_REASON_KICK_AND_BLACKLIST", "Blacklist reason (Kick and blacklist)") -- Guild rules page editbox label (per guild) | ~45 chars, wraps | guild blacklist reason
ZO_CreateStringId("FURYSGUILDTOOLSET_FILLED_INTO_THE_REASON_BOX_WHEN", "Filled into the reason box when you click Kick and blacklist on the Members or Inactive tab. You can change it there before confirming.") -- tooltip of the blacklist reason editbox | long, wraps | guild kicks and blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_WHEN_YOU_KICK_OR_BLACKLIST", "Mail when you kick or blacklist") -- Guild rules page header | one line, ~40 chars | guild kick and blacklist mail
ZO_CreateStringId("FURYSGUILDTOOLSET_SENT_IN_THE_BACKGROUND_AFTER_YOU", "Sent in the background after you click Confirm in the kick window (normal postage). The window has a Send mail button to skip it for one person, and hovering it shows the mail.") -- Guild rules page description text | long, wraps | guild kick and blacklist mail
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_MEMBERS_KICKED_FOR_INACTIVITY", "Mail members kicked for inactivity") -- Guild rules page checkbox label (per guild) | ~45 chars, wraps | inactivity kick mail
ZO_CreateStringId("FURYSGUILDTOOLSET_KICK_ON_THE_INACTIVE_TAB_MAILS", "Kick on the Inactive tab mails them why they were removed and that they're welcome back.") -- tooltip of the kick mail checkbox | long, wraps | inactivity kick mail
ZO_CreateStringId("FURYSGUILDTOOLSET_NAME_GUILD_DAYS_OFFLINE_THEIR_LIMIT_2", "<<1>> = @name, <<2>> = guild, <<3>> = days offline, <<4>> = their limit in days.") -- Guild rules page description text, explains placeholders | long, wraps | inactivity kick mail
ZO_CreateStringId("FURYSGUILDTOOLSET_INACTIVITY_KICK_SUBJECT", "Inactivity kick: subject") -- Guild rules page editbox label (per guild) | ~45 chars | inactivity kick mail
ZO_CreateStringId("FURYSGUILDTOOLSET_INACTIVITY_KICK_MESSAGE", "Inactivity kick: message") -- Guild rules page multiline editbox label | ~45 chars | inactivity kick mail
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_MEMBERS_YOU_BLACKLIST", "Mail members you blacklist") -- settings checkbox label | ~45 chars, wraps | mail to members you kick or blacklist (guild roster)
ZO_CreateStringId("FURYSGUILDTOOLSET_KICK_AND_BLACKLIST_OR_BLACKLIST_MAILS", "Kick and blacklist, or Blacklist, mails them the reason you typed. Works from every tab (Members, Inactive, Bank, Bad Guys).") -- settings tooltip | long, wraps | mailing the kick/blacklist reason; names buttons and tabs
ZO_CreateStringId("FURYSGUILDTOOLSET_NAME_GUILD_THE_REASON", "<<1>> = @name, <<2>> = guild, <<3>> = the reason.") -- settings description text | long, wraps | placeholders for the blacklist mail text
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLIST_SUBJECT", "Blacklist: subject") -- settings editbox label | ~45 chars, wraps | subject of the blacklist mail
ZO_CreateStringId("FURYSGUILDTOOLSET_BLACKLIST_MESSAGE", "Blacklist: message") -- settings editbox label | ~45 chars, wraps | body of the blacklist mail
ZO_CreateStringId("FURYSGUILDTOOLSET_HAPPY_TIME_IN_GUILD_MEMBER_THANKS", "Happy {time} in {guild}, {member}! Thanks for being part of the family.") -- default congratulation posted in guild chat, user editable | ~350 chars chat limit | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_N1_YEAR", "1 year") -- time text, plugged into anniversary messages | short | time in guild
ZO_CreateStringId("FURYSGUILDTOOLSET_YEARS", "%d years") -- time text, plugged into anniversary messages | short | time in guild
ZO_CreateStringId("FURYSGUILDTOOLSET_HAS_BEEN_IN_FOR", "%s has been in %s for %s. %s") -- chat line | no limit | args: name, guild, time, [Say congrats] link; keep that order | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_SAY_CONGRATS", "Say congrats") -- clickable chat link text in brackets | short, ~15 chars | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_6", "%s, %s in %s") -- chat link text: name, time, guild | short | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_AND_MORE_ON_THE_GUILD_TOOLSET", " and %d more on the Guild Toolset Members tab (Anniversaries)") -- fragment appended after the links in a chat line | no limit | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_ANNIVERSARIES_WAITING_CLICK_TO_SAY_CONGRATS", "%d anniversaries waiting, click to say congrats: %s%s") -- chat line | no limit | %s%s are links and the and-more fragment | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_CONGRATULATIONS_FOR_IN_ARE_IN_THE", "Congratulations for %s (%s in %s) are in the guild chat box. Press Enter to post them. They stay on the anniversaries list until your line shows in guild chat.") -- chat line | no limit | args: name, time, guild | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_THAT_CONGRATULATION_WAS_ALREADY_SAID_OR", "That congratulation was already said or dismissed.") -- chat line | no limit | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBER_ANNIVERSARIES_ARE_TURNED_OFF_TURN", "Member anniversaries are turned off. Turn them on in /fgtsettings under Member anniversaries.") -- chat line | no limit | member anniversaries; /fgtsettings is a slash command
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_ANNIVERSARY_CONGRATULATIONS_ARE_WAITING", "No anniversary congratulations are waiting.") -- chat line | no limit | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_ONE_WITH_AN_ANNIVERSARY_IS", "No one with an anniversary is online right now (%d waiting, offline).") -- chat line | no limit | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_ANNIVERSARIES_ONLINE", "Anniversaries (%d, %d online)") -- button label in the Report window | ~25 chars, font shrinks | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_ANNIVERSARIES", "Anniversaries (%d)") -- button label in the Report window | ~20 chars, font shrinks | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_WHO_REACHED_A_MILESTONE_IN", "Members who reached a milestone in the guild. Click to pick one: the congratulation goes in that guild's chat box for you to press Enter. Members online now are at the top, marked Online. A name stays here until your line shows in guild chat.") -- button tooltip in the Report window | long, wraps | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLINE_IN", "|c7CE08AOnline: %s: %s in %s|r") -- context menu entry, colored: name, time, guild | ~50 chars | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_OFFLINE", "|c8A86B0%s: %s in %s (offline)|r") -- context menu entry, colored: name, time, guild | ~50 chars | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_DISMISS_ALL", "Dismiss all") -- context menu entry | ~25 chars | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN_A_MEMBER_OF_A_GUILD", "When a member of a guild you get alerts from reaches a milestone in the guild, a congratulation goes in that guild's chat box for you to press Enter (or you get a [Say congrats] link while you're typing). The join date comes from roster history, the same as Time in guild on the Members tab, so members who joined before your oldest roster history are left out.") -- settings description text | long, wraps | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_TURN_ON_MEMBER_ANNIVERSARIES", "Turn on member anniversaries") -- settings checkbox label | ~45 chars, wraps | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_LOOKS_FOR_MILESTONES_AT_LOGIN_AND", "Looks for milestones at login and every 10 minutes, in the guilds ticked under Guilds to get alerts from. Each milestone is offered once, on the day or up to 3 days later.") -- settings tooltip | long, wraps | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_MILESTONES_DAYS", "Milestones (days)") -- settings editbox label | ~45 chars, wraps | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_DAYS_IN_THE_GUILD_SEPARATED_BY", "Days in the guild, separated by commas. 365 shows as \"1 year\" in the message.") -- settings tooltip | long, wraps | member anniversaries; 365 days becomes 1 year
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERY_YEAR_AFTER_THAT_TOO", "Every year after that too") -- settings checkbox label | ~45 chars, wraps | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_ALSO_2_YEARS_3_YEARS_AND", "Also 2 years, 3 years and so on.") -- settings tooltip | long, wraps | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLY_WHILE_THEY_RE_ONLINE", "Only while they're online") -- settings checkbox label | ~45 chars, wraps | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_WAITS_UNTIL_THE_MEMBER_IS_ONLINE", "Waits until the member is online, so they see the message in guild chat. A congratulation not said within 7 days is dropped.") -- settings tooltip | long, wraps | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_PUT_IT_IN_THE_CHAT_BOX", "Put it in the chat box by itself") -- settings checkbox label | ~45 chars, wraps | member anniversaries, auto fill the guild chat box
ZO_CreateStringId("FURYSGUILDTOOLSET_ON_THE_CONGRATULATION_GOES_STRAIGHT_INTO", "On: the congratulation goes straight into the guild chat box when you aren't typing (one a minute at most). Off: you get a [Say congrats] link in chat instead (several at once share one line, up to 3 links, once per login). Either way you press Enter to post it.") -- settings tooltip | long, wraps | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_DING_WHEN_ONE_IS_WAITING", "Ding when one is waiting") -- settings checkbox label | ~45 chars, wraps | member anniversaries, sound alert
ZO_CreateStringId("FURYSGUILDTOOLSET_PLAYS_A_SHORT_SOUND_WITH_EACH", "Plays a short sound with each notice (or when the congratulation goes in the chat box by itself), so you know one is there.") -- settings tooltip | long, wraps | member anniversaries, sound alert
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBER_THEIR_NAME_GUILD_THE_GUILD", "{member} = their @name, {guild} = the guild's name, {time} = \"30 days\" or \"1 year\", {days} = the number of days.") -- settings tooltip | long, wraps | placeholders for the congratulation text
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBER_ANNIVERSARIES", "Member anniversaries") -- name of a settings box, referenced in other texts | one line, ~40 chars | member join anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_RAFFLE", "Raffle (%s)") -- row label when several raffles run, %s = raffle name | short | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_RAFFLE_2", "Raffle") -- name of a settings box, walkthrough feature and tab | one line, ~40 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_OF_YOUR_DEPOSIT_IS_TICKET_GOLD", "%s: %s of your %s deposit is ticket gold that was mailed to you, so that part buys you no tickets.") -- chat line | no limit | args: raffle tag, gold, gold | guild raffle, ticket gold passed on
ZO_CreateStringId("FURYSGUILDTOOLSET_DEPOSITED_AND_NOW_HAS", "%s: %s deposited %s and now has %d %s.") -- chat line | no limit | args: tag, name, gold, count, ticket/tickets | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKET", "ticket") -- word after a count (singular) | short | raffle ticket (lottery ticket, not a support ticket)
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKETS", "tickets") -- word after a count (plural) | short | raffle tickets (lottery tickets)
ZO_CreateStringId("FURYSGUILDTOOLSET_RAFFLE_DEPOSITED_BUT_IT_S_UNCLEAR", "Raffle: %s deposited %s, but it's unclear which raffle it's for (%s). See Unassigned payments on the Raffle tab.") -- chat line | no limit | args: name, gold, reason | guild raffle, unassigned payments
ZO_CreateStringId("FURYSGUILDTOOLSET_RAFFLE_GAP_CHECK_BANK_LIBHISTOIRE_SKIPPED", "Raffle gap check: %d bank %s LibHistoire skipped %s added from the game's own guild history.") -- chat line | no limit | args: count, deposit word, was/were word | guild raffle, guild bank history gap
ZO_CreateStringId("FURYSGUILDTOOLSET_DEPOSIT", "deposit") -- word after a count (singular) | short | raffle, guild bank deposit
ZO_CreateStringId("FURYSGUILDTOOLSET_DEPOSITS_2", "deposits") -- word after a count (plural) | short | raffle, guild bank deposits
ZO_CreateStringId("FURYSGUILDTOOLSET_COUNTED_MAILED_BY_THEY_NOW_HAVE", "%s: counted %s mailed by %s. They now have %d %s.") -- chat line | no limit | args: tag, gold, name, count, ticket word | guild raffle, mailed gold
ZO_CreateStringId("FURYSGUILDTOOLSET_RAFFLE_MAILED_BUT_IT_S_UNCLEAR", "Raffle: %s mailed %s, but it's unclear which raffle it's for (%s). See Unassigned payments on the Raffle tab.") -- chat line | no limit | args: name, gold, reason | guild raffle, unassigned payments
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_STARTED", "not started") -- status text in raffle summary | short, ~20 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_STARTS_IN", "starts in ") -- fragment: joined as X .. time left | short | guild raffle start
ZO_CreateStringId("FURYSGUILDTOOLSET_ENDS_IN", "ends in ") -- fragment: joined as X .. time left | short | guild raffle end
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_ENDED_DRAW", "sales ended, draw!") -- status text in raffle summary | short, ~25 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_WINNERS_DRAWN", "winners drawn") -- status text in raffle summary | short, ~20 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_RAFFLE_3", "Raffle ") -- fragment: joined as X .. time left, short status label | ~12 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_RAFFLE_DRAW", "Raffle: draw!") -- short status label | ~20 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKET_SALES_ARE_OPEN_AGAIN_UNTIL", "%s ticket sales are open again, until %s.") -- chat line | no limit | args: raffle tag, date | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKET_SALES_HAVE_STARTED", "%s ticket sales have started.") -- chat line | no limit | arg: raffle tag | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKET_SALES_HAVE_ENDED_OPEN_FGT", "%s ticket sales have ended. Open /fgt raffle and click Draw winners.") -- center screen alert | no hard limit | guild raffle; /fgt raffle is a slash command
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKET_SALES_END_IN", "%s ticket sales end in %s (%s).") -- center screen alert | args: tag, time left, date | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_RAFFLE_S_KEYWORD_IS_IN", "no raffle's keyword is in the subject") -- reason fragment in an unassigned payment line | short | raffle mail subject keywords
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_SUBJECT_HAS_THE_KEYWORDS_OF", "the subject has the keywords of ") -- fragment: joined as X .. raffle names | short | raffle mail subject keywords
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_A_MULTIPLE_OF_ANY_RAFFLE", "not a multiple of any raffle's ticket price") -- reason fragment in an unassigned payment line | short | raffle ticket price
ZO_CreateStringId("FURYSGUILDTOOLSET_A_MULTIPLE_OF_THE_PRICES_OF", "a multiple of the prices of ") -- fragment: joined as X .. raffle names | short | raffle ticket price
ZO_CreateStringId("FURYSGUILDTOOLSET_HAS_THE_SAME_TICKET_PRICE_SO", "%s has the same ticket price, so bank deposits go to Unassigned. Give each raffle its own odd price (1,001g, 1,003g).") -- settings warning text | long, wraps | raffle ticket price clash
ZO_CreateStringId("FURYSGUILDTOOLSET_A_DEPOSIT_OF_FITS_THE_PRICES", "A deposit of %s fits the prices of both this raffle and %s, so it would go to Unassigned. Odd prices close together (1,001g, 1,003g) avoid this.") -- settings warning text | long, wraps | raffle ticket price clash
ZO_CreateStringId("FURYSGUILDTOOLSET_ALSO_TAKES_MAIL_SO_THIS_RAFFLE", "%s also takes mail, so this raffle needs a mail subject keyword.") -- settings warning text | long, wraps | raffle mail subject keyword
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_KEYWORDS_AND_OVERLAP_SO_MAILS", "The keywords \"%s\" and \"%s\" (%s) overlap, so mails with the longer one go to Unassigned.") -- settings warning text | long, wraps | raffle mail subject keyword overlap
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_WINNERS_OF_ARE_ALREADY_DRAWN", "The winners of %s are already drawn, so tickets can't change. Start a new raffle first.") -- chat line | no limit | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_HAS_NOW", "%s has %d %s now.") -- line inside a dialog: name, count, ticket word | short | raffle tickets
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_RAFFLE_TICKETS", "Add raffle tickets") -- dialog title | ~30 chars | raffle tickets, manual add
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_MANY_TICKETS_DO_YOU_WANT", "How many tickets do you want to add for %s?\n\n%s") -- dialog text, number input | long, wraps | raffle tickets, manual add
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVE_RAFFLE_TICKETS", "Remove raffle tickets") -- dialog title | ~30 chars | raffle tickets, manual remove
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_MANY_TICKETS_DO_YOU_WANT_2", "How many tickets do you want to remove from %s?\n\n%s Their highest numbers come off, and those numbers are not used again.") -- dialog text, number input | long, wraps | raffle tickets, manual remove
ZO_CreateStringId("FURYSGUILDTOOLSET_CHOOSE_HOW_TICKETS_ARE_BOUGHT_IN", "Choose how tickets are bought in the raffle settings first: pick a guild for bank deposits, or turn on mailed gold.") -- chat line | no limit | guild raffle settings
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_END_YOU_PICKED_FOR_HAS", "The end you picked for %s (%s) has already passed. Pick a new end in the raffle settings first.") -- center screen alert | no hard limit | guild raffle end date
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKET_SALES_STARTED_THEY_END", "%s ticket sales started. They end %s.") -- chat line | no limit | args: tag, date | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_END_TICKET_SALES", "End ticket sales") -- confirm dialog title | ~30 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_END_TICKET_SALES_FOR_NOW_PAYMENTS", "End ticket sales for <<1>> now? Payments after this moment won't buy tickets.") -- confirm dialog text | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKET_SALES_ENDED_CLICK_DRAW_WINNERS", "%s ticket sales ended. Click Draw winners in a minute, once the last deposits have arrived.") -- chat line | no limit | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_RAFFLE", "New raffle") -- confirm dialog title | ~30 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_PUT_AWAY_AND_SET_UP_A", "Put <<1>> away and set up a new raffle in its place? Its results are kept, and its settings (guild, price, winners, length) stay for the new raffle.") -- confirm dialog text | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_READY_FOR_A_NEW_RAFFLE_SET", "Ready for a new raffle. Set it up here, then click Start sales now on the Raffle tab.") -- chat line | no limit | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_RAFFLE_ADDED_A_TICKET_SO", "New raffle added (%s a ticket, so bank deposits can tell the raffles apart). Give it its prizes, and a mail subject keyword if it takes mail, then click Start sales now.") -- chat line | no limit | guild raffle; %s = ticket price
ZO_CreateStringId("FURYSGUILDTOOLSET_DELETE_RAFFLE", "Delete raffle") -- confirm dialog title | ~30 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_DELETE_IT_HASN_T_STARTED_SO", "Delete <<1>>? It hasn't started, so nothing is lost but its settings.") -- confirm dialog text | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKET_SALES_HAVEN_T_ENDED_YET", "Ticket sales haven't ended yet.") -- reason text in chat or button tooltip | no limit | raffle draw
ZO_CreateStringId("FURYSGUILDTOOLSET_WAIT_A_MINUTE_AFTER_SALES_END", "Wait a minute after sales end, so the last deposits can arrive.") -- reason text in chat or button tooltip | no limit | raffle draw
ZO_CreateStringId("FURYSGUILDTOOLSET_OPEN_YOUR_MAILBOX_ONCE_FIRST_SO", "Open your mailbox once first, so gold mailed before the end counts.") -- reason text in chat or button tooltip | no limit | raffle draw, mailed gold
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_BANK_HISTORY_IS_STILL_LOADING", "The bank history is still loading (LibHistoire). Try again in a moment.") -- reason text in chat or button tooltip | no limit | raffle draw, guild bank history
ZO_CreateStringId("FURYSGUILDTOOLSET_UNASSIGNED_MIGHT_BE_FOR_THIS_RAFFLE", "%d unassigned %s might be for this raffle. Count or ignore %s first: New / other raffles > Unassigned payments.") -- reason text: count, payment word, it/them word | no limit | raffle unassigned payments
ZO_CreateStringId("FURYSGUILDTOOLSET_PAYMENT", "payment") -- word after a count (singular) | short | raffle payment
ZO_CreateStringId("FURYSGUILDTOOLSET_PAYMENTS", "payments") -- word after a count (plural) | short | raffle payments
ZO_CreateStringId("FURYSGUILDTOOLSET_IT", "it") -- pronoun for one payment in Count or ignore X first | short | raffle unassigned payments
ZO_CreateStringId("FURYSGUILDTOOLSET_THEM", "them") -- pronoun for several payments in Count or ignore X first | short | raffle unassigned payments
ZO_CreateStringId("FURYSGUILDTOOLSET_NOBODY_HAS_ANY_TICKETS", "Nobody has any tickets.") -- reason text in chat or button tooltip | no limit | raffle draw
ZO_CreateStringId("FURYSGUILDTOOLSET_NOBODY_HAS_ANY_TICKETS_YET", "Nobody has any tickets yet.") -- reason text in chat or button tooltip | no limit | raffle draw
ZO_CreateStringId("FURYSGUILDTOOLSET_END_RAFFLE_AND_DRAW_WINNERS", "End raffle and draw winners") -- confirm dialog title | ~35 chars | raffle draw
ZO_CreateStringId("FURYSGUILDTOOLSET_END_TICKET_SALES_FOR_NOW_AND", "End ticket sales for <<1>> now and draw the winners right away?\n\nOnly tickets counted so far are in the draw: a deposit made in the last few seconds, or a mail you haven't opened yet, won't count. The draw can't be redone.<<2>>") -- confirm dialog text, <<2>> = draw show note | long, wraps | raffle draw
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_END_NOW_THE_DRAW_SHOW", "\n\nSales end now; the draw show then opens, and the winners are drawn when you click Start in it.") -- fragment appended to a dialog text | long, wraps | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLY_COULD_BE_DRAWN_THERE_AREN", "Only %d %s could be drawn: there aren't enough buyers.") -- chat line | no limit | args: count, winner word | guild raffle draw
ZO_CreateStringId("FURYSGUILDTOOLSET_WINNER", "winner") -- word after a count (singular) | short | raffle winner
ZO_CreateStringId("FURYSGUILDTOOLSET_WINNERS", "winners") -- word after a count (plural) | short | raffle winners
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_ANNOUNCE_THE_WINNERS_CLICK_WINNERS", "To announce the winners, click Winners to guild chat or Winners for Discord at the bottom of the Raffle tab.") -- chat line | no limit | names two buttons on the Raffle tab | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_DRAW_REPLACES_TICKET_OF_TICKETS", "%s draw %d (replaces %s): ticket #%d of %d, %s (tickets %s)%s.") -- chat line | no limit | args: tag, draw no, name, ticket, total, name, ranges, prize | guild raffle draw
ZO_CreateStringId("FURYSGUILDTOOLSET_DRAW_TICKET_OF_TICKETS", "%s draw %d: ticket #%d of %d, %s (tickets %s)%s.") -- chat line | no limit | args: tag, draw no, ticket, total, name, ranges, prize | guild raffle draw
ZO_CreateStringId("FURYSGUILDTOOLSET_DRAW_A_REPLACEMENT", "Draw a replacement") -- confirm dialog title, also menu wording | ~30 chars | raffle replacement draw
ZO_CreateStringId("FURYSGUILDTOOLSET_VOID_S_WIN_AND_DRAW_A", "Void <<1>>'s win and draw a replacement winner?\n\nThe draw show opens first: the win is voided and the replacement drawn when you click Start.") -- confirm dialog text | long, wraps | raffle replacement draw
ZO_CreateStringId("FURYSGUILDTOOLSET_VOID_S_WIN_AND_DRAW_A_2", "Void <<1>>'s win and draw a replacement winner?") -- confirm dialog text | long, wraps | raffle replacement draw
ZO_CreateStringId("FURYSGUILDTOOLSET_REPLACEMENT_FOR", "Replacement for %s") -- waiting text in the draw show | ~40 chars | raffle replacement draw
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_TICKETS_ARE_LEFT_TO_DRAW", "No tickets are left to draw a replacement from.") -- chat line | no limit | guild raffle draw
ZO_CreateStringId("FURYSGUILDTOOLSET_FULL_SCREEN", "Full screen") -- button in draw show window | fixed width, font shrinks, ~15 chars | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_START", "Start") -- button in draw show window | fixed width, font shrinks, ~12 chars | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_CLOSES_THE_DRAW_SHOW_ESC_DOES", "Closes the draw show (Esc does the same). The winners stay on the Raffle tab.") -- button tooltip | long, wraps | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_NEXT_WINNER", "Next winner") -- button in draw show window | fixed width, font shrinks, ~15 chars | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_STARTS_THE_COUNTDOWN_FOR_THE_NEXT", "Starts the countdown for the next winner.") -- button tooltip | long, wraps | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_RESTORE_WINDOW", "Restore window") -- button in draw show window, swaps with Full screen | fixed width, font shrinks, ~15 chars | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_REHEARSAL", "Rehearsal: ") -- title prefix: joined as X .. raffle name | short | raffle draw show practice run
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_DRAW_SHOW_WINDOW_COULDN_T", "The draw show window couldn't open, so nothing was drawn. To draw without it, turn off Guild Toolset settings > Raffle > Draw show.") -- chat line | no limit | raffle draw show window
ZO_CreateStringId("FURYSGUILDTOOLSET_READY", "READY") -- big tag text on the show screen, caps | short, ~12 chars | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_GOOD_LUCK", "Good luck") -- big text on the show screen | ~20 chars | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKETS_IN_THE_DRAW", "%s tickets in the draw") -- subtitle on the show screen | ~40 chars | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_PRACTICE_RUN_WITH_SAMPLE_NAMES", "Practice run with sample names") -- subtitle on the show screen | ~40 chars | raffle draw show practice run
ZO_CreateStringId("FURYSGUILDTOOLSET_BACK_TO_THE_DRAW_SHOW_WINDOW", "Back to the draw show window. The show keeps running.") -- button tooltip | long, wraps | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_FILLS_THE_WHOLE_SCREEN_WITH_THE", "Fills the whole screen with the draw show, for streaming. The show keeps running; Restore window brings the window back. Guild Toolset settings > Raffle > Draw show remembers your choice.") -- button tooltip | long, wraps | raffle draw show, streaming
ZO_CreateStringId("FURYSGUILDTOOLSET_PICKS_PRETEND_WINNERS_AND_STARTS_THE", "Picks pretend winners and starts the show. Nothing is drawn, saved, posted or mailed.") -- button tooltip | long, wraps | raffle draw show practice run
ZO_CreateStringId("FURYSGUILDTOOLSET_PLAYS_THE_SHOW_AGAIN_WITH_THE", "Plays the show again with the winners already drawn. Nothing is drawn again.") -- button tooltip | long, wraps | raffle draw show replay
ZO_CreateStringId("FURYSGUILDTOOLSET_DRAWS_THE_WINNERS_NOW_AND_STARTS", "Draws the winners now and starts the show. Each draw picks a random ticket. This can't be redone.") -- button tooltip | long, wraps | raffle draw
ZO_CreateStringId("FURYSGUILDTOOLSET_CLOSE_ESC_NOTHING_HAS_BEEN_DRAWN", "Close (Esc). Nothing has been drawn yet.") -- button tooltip | long, wraps | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_CLOSE_ESC_WINNERS_NOT_SHOWN_YET", "Close (Esc). Winners not shown yet are printed in your chat.") -- button tooltip | long, wraps | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_DRAW_SHOW_REHEARSAL_CLICK_START_FOR", "Draw show rehearsal: click Start for pretend winners. Nothing is drawn, saved, posted or mailed.") -- chat line | no limit | raffle draw show window practice run
ZO_CreateStringId("FURYSGUILDTOOLSET_DRAW_SHOW_REHEARSAL_OVER_NOTHING_WAS", "Draw show rehearsal over. Nothing was drawn or saved; the real draw is still to come.") -- chat line | no limit | raffle draw show window practice run
ZO_CreateStringId("FURYSGUILDTOOLSET_THIS_RAFFLE_HAS_NO_WINNERS_TO", "This raffle has no winners to show.") -- chat line | no limit | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_WINNERS_2", "%d winners: %s") -- prize line on show screen: count, prize list | ~60 chars | raffle prizes
ZO_CreateStringId("FURYSGUILDTOOLSET_WINNERS_3", "%d winners") -- prize line on show screen | ~30 chars | raffle prizes
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_PRIZE", "The prize: ") -- fragment: joined as X .. prize text | short | raffle prizes
ZO_CreateStringId("FURYSGUILDTOOLSET_WINNER_OF", "Winner %d of %d") -- heading on the show screen, joined with : prize | ~25 chars | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_WINNER", "The winner") -- heading on the show screen, joined with : prize | ~25 chars | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_REPLACEMENT_WINNER", "Replacement winner") -- heading on the show screen, joined with : prize | ~25 chars | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_COUNTDOWN", "COUNTDOWN") -- big tag text on the show screen, caps | short, ~12 chars | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_DRAWING", "DRAWING") -- big tag text on the show screen, caps | short, ~12 chars | raffle draw show (drawing a ticket)
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKET_2", "Ticket #%d") -- subtitle on the show screen, rolling number | ~20 chars | raffle ticket number
ZO_CreateStringId("FURYSGUILDTOOLSET_WINNER_2", "WINNER") -- big tag text on the show screen, caps | short, ~12 chars | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKET_OF_HELD_TICKETS", "Ticket #%d of %s  |cB4B0D8(held tickets %s)|r") -- subtitle on the show screen: ticket, total, ranges | ~60 chars | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_DRAW_SHOW_CLOSED_BEFORE_START_NOTHING", "Draw show closed before Start: nothing was drawn.") -- chat line | no limit | raffle draw show window
ZO_CreateStringId("FURYSGUILDTOOLSET_PRIZES_LISTED_SO_THE_NUMBER_OF", "%s: %d prizes listed, so the number of winners is now %d.") -- chat line | no limit | args: tag, count, count | guild raffle prizes
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_IN_THE_COPY_WINDOW_CLICK", "%s is in the copy window. Click Select all, press Ctrl+C, and paste it into Discord.") -- chat line | no limit | %s = The winners post or The raffle announcement | Discord export
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_WINNERS_POST", "The winners post") -- name of a text, plugged into the copy window chat line | short | raffle Discord export
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_RAFFLE_ANNOUNCEMENT", "The raffle announcement") -- name of a text, plugged into the copy window chat line | short | raffle Discord export
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_RAFFLE_GUILD_IS_SET_SO", "No raffle guild is set, so the text is in the copy window. Click Copy, then paste it where your group chats.") -- chat line | no limit | guild raffle announcement
ZO_CreateStringId("FURYSGUILDTOOLSET_START_TICKET_SALES_FIRST_OR_SET", "Start ticket sales first (or set a start time in the raffle settings).") -- chat line | no limit | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_CHOOSE_HOW_TICKETS_ARE_BOUGHT_IN_2", "Choose how tickets are bought in the raffle settings first.") -- chat line | no limit | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_STARTED_SET_IT_UP_WITH", "|cB4B0D8Not started.|r Set it up with Raffle settings, then click Start sales now.") -- status line on the Raffle tab, colored | ~90 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_START_IN", "|cFFC857Sales start in %s|r (%s).") -- status line on the Raffle tab: time left, date | ~50 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_END_IN", "|cF2C94CSales end in %s|r (%s).") -- status line on the Raffle tab: time left, date | ~50 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_ENDED", "|cFFA45CSales ended %s.|r") -- status line on the Raffle tab: date or time ago | ~40 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_WINNERS_DRAWN_2", "|c5EE6A0Winners drawn %s.|r") -- status line on the Raffle tab: date or time ago | ~40 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_RAFFLES", "|cECEAF8%s|r (%d raffles): %s") -- summary head: raffle name, count, status | ~90 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_UNASSIGNED_NEW_OTHER_RAFFLES_UNASSIGNED_PAYMENTS", "  |cFFA45C%d unassigned %s: New / other raffles > Unassigned payments.|r") -- warning line on the Raffle tab, colored | ~90 chars | raffle unassigned payments
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_HISTORY_STILL_LOADING", "  |cFFC857Bank history still loading.|r") -- warning line on the Raffle tab | ~60 chars | raffle, guild bank history
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK", " bank") -- fragment: joined as guild name .. X | short | raffle payment source (guild bank)
ZO_CreateStringId("FURYSGUILDTOOLSET_MAILED_GOLD_YOU_PUT_IN_THE", "  |cB4B0D8Mailed gold you put in the bank: %s (counts for the senders, not you).|r") -- info line on the Raffle tab | ~100 chars | raffle ticket gold passed on
ZO_CreateStringId("FURYSGUILDTOOLSET_MAILED_GOLD_YOU_STILL_HOLD_YOUR", "  |cFFC857Mailed gold you still hold: %s. Your next bank deposits pass it on before they buy you tickets.|r") -- info line on the Raffle tab | ~110 chars | raffle ticket gold passed on
ZO_CreateStringId("FURYSGUILDTOOLSET_SOLD_SO_FAR", "  |cECEAF8Sold so far: %s.|r") -- info line on the Raffle tab | ~60 chars | raffle sales total
ZO_CreateStringId("FURYSGUILDTOOLSET_SOLD_3", "  |cECEAF8Sold: %s.|r") -- info line on the Raffle tab | ~60 chars | raffle sales total
ZO_CreateStringId("FURYSGUILDTOOLSET_A_TICKET", "%s%s  %s: %s, %s a ticket, %d %s%s.%s") -- summary line: head, sold, where, prizes, price, winners, one each, warnings | ~120 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_ONE_EACH", " (one each)") -- fragment after winner count | short | raffle, one prize per winner
ZO_CreateStringId("FURYSGUILDTOOLSET_PRIZES_LISTED_FOR_WINNERS", "  |cFFA45C%d prizes listed for %d winners.|r") -- warning line on the Raffle tab | ~50 chars | raffle prizes
ZO_CreateStringId("FURYSGUILDTOOLSET_DRAW_VOID", "|c8A86B0draw %d void|r") -- status cell or tooltip part, colored | short, ~20 chars | raffle draw result
ZO_CreateStringId("FURYSGUILDTOOLSET_WON", "|cF2C94CWON %s|r") -- status cell or tooltip part: prize | short, ~25 chars | raffle draw result
ZO_CreateStringId("FURYSGUILDTOOLSET_WON_DRAW", "|cF2C94CWON draw %d|r") -- status cell or tooltip part | short, ~20 chars | raffle draw result
ZO_CreateStringId("FURYSGUILDTOOLSET_LEFT_OUT", "|cFF6B86left out|r") -- status cell, colored | short, ~15 chars | raffle buyer excluded from draw
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKETS_2", "Tickets ") -- tooltip prefix: joined as X .. ticket number ranges | short | raffle buyer row
ZO_CreateStringId("FURYSGUILDTOOLSET_PAID_BANK", "Paid %s: %d bank %s, %d %s.") -- tooltip line: gold, count, deposit word, count, mail word | ~60 chars | raffle buyer row
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_3", "mail") -- word after a count (singular) | short | raffle payments by mail
ZO_CreateStringId("FURYSGUILDTOOLSET_MAILS", "mails") -- word after a count (plural) | short | raffle payments by mail
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKETS_OVER_THE_CAP_OF", "%d tickets over the cap of %d.") -- tooltip line | ~50 chars | raffle ticket cap
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_USED_EACH_PAYMENT_S_REMAINDER", "Not used: %s (each payment's remainder below the ticket price%s).") -- tooltip line, %s = optional and-gold-over-limit fragment | ~80 chars | raffle refunds
ZO_CreateStringId("FURYSGUILDTOOLSET_AND_GOLD_OVER_THE_LIMIT", ", and gold over the limit") -- fragment inside brackets of the Not used line | short | raffle ticket cap
ZO_CreateStringId("FURYSGUILDTOOLSET_OF_YOUR_BANK_DEPOSITS_WAS_TICKET", "%s of your bank deposits was ticket gold mailed to you. It counts for the senders, not for you.") -- tooltip line | long, wraps | raffle ticket gold passed on
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_STILL_HOLD_OF_MAILED_TICKET", "You still hold %s of mailed ticket gold. Your next deposits pass it on first.") -- tooltip line | long, wraps | raffle ticket gold passed on
ZO_CreateStringId("FURYSGUILDTOOLSET_CONFIRMATION", "Confirmation %s %s: %s.") -- tooltip line: marked/mailed word, date, tickets | ~50 chars | raffle ticket confirmation
ZO_CreateStringId("FURYSGUILDTOOLSET_MARKED", "marked") -- word plugged into Confirmation line (marked by hand) | short | raffle ticket confirmation
ZO_CreateStringId("FURYSGUILDTOOLSET_MAILED", "mailed") -- word plugged into Confirmation line (sent by mail) | short | raffle ticket confirmation
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_TICKET_CONFIRMATION_YET", "No ticket confirmation yet.") -- tooltip line | ~40 chars | raffle ticket confirmation
ZO_CreateStringId("FURYSGUILDTOOLSET_DRAW_TICKET_OF", "Draw %d: ticket #%d of %d%s%s.") -- tooltip line: draw no, ticket, total, prize, voided | ~60 chars | raffle draw result
ZO_CreateStringId("FURYSGUILDTOOLSET_VOIDED", " (voided)") -- fragment appended to the Draw line | short | raffle draw result
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_PRIZE_TO", "Mail prize to ") -- context menu entry: joined as X .. @name | ~35 chars | raffle prize mail
ZO_CreateStringId("FURYSGUILDTOOLSET_VOID_WIN_DRAW_A_REPLACEMENT", "Void win, draw a replacement") -- right-click menu on a buyer row, Raffle tab | ~35 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_TICKETS", "Add tickets...") -- right-click menu on a buyer row, Raffle tab | ~35 chars | guild raffle (opens amount box)
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVE_TICKETS", "Remove tickets...") -- right-click menu on a buyer row, Raffle tab | ~35 chars | guild raffle (opens amount box)
ZO_CreateStringId("FURYSGUILDTOOLSET_PUT_BACK_IN_THE_DRAW", "Put back in the draw") -- right-click menu on a buyer row, Raffle tab | ~35 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_LEAVE_OUT_OF_THE_DRAW", "Leave out of the draw") -- right-click menu on a buyer row, Raffle tab | ~35 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_UNDO_HAND_CHANGES", "Undo hand changes") -- right-click menu on a buyer row, Raffle tab | ~35 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_TICKET_CONFIRMATION", "Mail ticket confirmation") -- right-click menu on a buyer row, Raffle tab | ~35 chars | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_MARK_AS_CONFIRMED_NO_MAIL", "Mark as confirmed (no mail)") -- right-click menu on a buyer row, Raffle tab | ~35 chars | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_MARK_AS_NOT_CONFIRMED", "Mark as not confirmed") -- right-click menu on a buyer row, Raffle tab | ~35 chars | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTHING_I_USE_THE_SEND_CONFIRMATIONS", "Nothing (I use the Send confirmations button)") -- LAM drop-down choice (When a payment arrives) | ~40 chars, box narrow | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_CHAT_LINE_WITH_A_LINK_TO", "Chat line with a link to write it") -- LAM drop-down choice (When a payment arrives) | ~40 chars, box narrow | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_SEND_IT_AUTOMATICALLY", "Send it automatically") -- LAM drop-down choice (When a payment arrives) | ~40 chars, box narrow | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_STOP_SENDING_CONFIRMATIONS", "Stop sending confirmations") -- confirm dialog title | one line, ~35 chars | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_OF_CONFIRMATIONS_SENT_SO_FAR_STOP", "%d of %d confirmations sent so far. Stop sending the rest? Anyone not mailed yet stays on the list for next time.") -- confirm dialog text | long, wraps | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_CONFIRMATIONS_GO_OUT_WHILE_TICKET_SALES", "%s: confirmations go out while ticket sales run and after they end, until the draw.") -- chat line | no limit | raffle ticket confirmation mails
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYONE_HOLDING_TICKETS_HAS_HAD_A", "%s: everyone holding tickets has had a confirmation for all of them.") -- chat line | no limit | raffle ticket confirmation mails
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_A_TICKET_CONFIRMATION_TO_OF", "Mail a ticket confirmation to %d %s of %s?\n\n%s\n\nThey go out one at a time in the background, about one every %d seconds (about %d %s), with normal postage. The game only sends mail while the mailbox is open, so each one opens it quietly; sending waits while you're in combat, at a bank, crafting station or your own mailbox. Click the button again to stop.") -- confirm dialog text before mass mailing | long, wraps | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_BUYER_2", "buyer") -- word inserted as %s after a count in the dialog above (singular) | short | raffle buyers
ZO_CreateStringId("FURYSGUILDTOOLSET_BUYERS", "buyers") -- word inserted as %s after a count in the dialog above (plural) | short | raffle buyers
ZO_CreateStringId("FURYSGUILDTOOLSET_MINUTES", "minutes") -- word inserted as %s after a count in the dialog above (plural of minute) | short | time
ZO_CreateStringId("FURYSGUILDTOOLSET_SEND_CONFIRMATIONS", "Send confirmations") -- dialog title, also button on Raffle tab (Fury) | ~25% over English | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_CONFIRMATION_SENT_TO_OF", "%s: confirmation sent to %s (%d of %d).") -- chat line | no limit | raffle ticket confirmation mails
ZO_CreateStringId("FURYSGUILDTOOLSET_CONFIRMATION_TO_DIDN_T_GO_THROUGH", "%s: confirmation to %s didn't go through (%s). They stay on the list; send again later.") -- chat line | no limit | raffle ticket confirmation mails
ZO_CreateStringId("FURYSGUILDTOOLSET_CONFIRMATIONS_DONE_SENT", "%s: confirmations done, %d sent%s.") -- chat line | no limit | raffle ticket confirmation mails
ZO_CreateStringId("FURYSGUILDTOOLSET_FAILED", ", %d failed") -- fragment: appended to %s at the end of the line above, starts with comma | short | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_SENDING_IN_THE_BACKGROUND_CLICK_STOP", "%s: sending %d %s in the background. Click Stop sending on the Raffle tab to stop.") -- chat line | no limit | raffle ticket confirmation mails
ZO_CreateStringId("FURYSGUILDTOOLSET_CONFIRMATION_2", "confirmation") -- word inserted as %s after a count in the line above (singular) | short | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_CONFIRMATIONS", "confirmations") -- word inserted as %s after a count in the line above (plural) | short | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_STOPPED_SENT_NOT_SENT_THEY_STAY", "%s: stopped. %d sent, %d not sent (they stay on the list). A mail already on its way still finishes.") -- chat line | no limit | raffle ticket confirmation mails
ZO_CreateStringId("FURYSGUILDTOOLSET_HOLDS_NO_TICKETS_NOW", "%s: %s holds no tickets now.") -- chat line | no limit | raffle ticket confirmation mails
ZO_CreateStringId("FURYSGUILDTOOLSET_THAT_S_YOUR_OWN_ACCOUNT_AND", "%s: that's your own account, and the game doesn't send mail to yourself.") -- chat line | no limit | raffle ticket confirmation mails
ZO_CreateStringId("FURYSGUILDTOOLSET_CONFIRMATION_TO_SENT", "%s: confirmation to %s sent.") -- chat line | no limit | raffle ticket confirmation mails
ZO_CreateStringId("FURYSGUILDTOOLSET_CONFIRMATION_SENT_TO", "%s: confirmation sent to %s.") -- chat line | no limit | raffle ticket confirmation mails
ZO_CreateStringId("FURYSGUILDTOOLSET_CONFIRMATION_TO_DIDN_T_GO_THROUGH_2", "%s: confirmation to %s didn't go through (%s). Use Send confirmations on the Raffle tab later.") -- chat line | no limit | raffle ticket confirmation mails
ZO_CreateStringId("FURYSGUILDTOOLSET_CONFIRMATION_FOR_IS_QUEUED_BEHIND_OTHER", "%s: confirmation for %s is queued behind %d other %s.") -- chat line | no limit | raffle ticket confirmation mails
ZO_CreateStringId("FURYSGUILDTOOLSET_RAFFLE_TICKET_HOLDERS_ARE_WAITING_FOR", "Raffle: %d ticket holders are waiting for a confirmation. Send them all with Send confirmations on the Raffle tab.") -- chat line | no limit | raffle ticket confirmation mails
ZO_CreateStringId("FURYSGUILDTOOLSET_HOLDS_NOT_CONFIRMED_YET_MAIL_CONFIRMATION", "%s: %s holds %s, not confirmed yet. |c5CC2FF|H1:%s|h[Mail confirmation]|h|r") -- chat line with clickable [link], keep the |H...|h link codes | no limit | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_THAT_RAFFLE_IS_GONE", "That raffle is gone.") -- chat line | no limit | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_NO_MAIL", "|c8A86B0you (no mail)|r") -- status in the Result column, colored | ~150 px, ~18 chars | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_QUEUED", "|cB4B0D8mail queued|r") -- status in the Result column, colored | ~150 px, ~18 chars | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_CONFIRMED", "|cFFC857not confirmed|r") -- status in the Result column, colored | ~150 px, ~18 chars | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_CONFIRMED_2", "|cFFC857%d not confirmed|r") -- status in the Result column, colored | ~150 px, ~18 chars | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_CONFIRMED", "|c5EE6A0confirmed|r") -- status in the Result column, colored | ~150 px, ~18 chars | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_SENDING_TICKET_CONFIRMATIONS_IN_THE_BACKGROUND", "Sending ticket confirmations in the background: %d of %d sent. Click to stop the rest; anyone not mailed yet stays on the list.") -- button tooltip while mails are sending | long, wraps | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_MAILS_A_TICKET_CONFIRMATION_HOW_MANY", "Mails a ticket confirmation (how many tickets, their numbers, when sales end) to every ticket holder who hasn't had one for all their tickets yet. Asks first. They go out one at a time in the background, with normal postage. The Result column shows who is confirmed. Wording: Guild Toolset settings > Raffle > Ticket confirmations.") -- button tooltip | long, wraps | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_STOP_SENDING_OF", "Stop sending (%d of %d)") -- button on the Raffle tab confirm bar (Fury button) | tight, ~25% over English | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_SEND_CONFIRMATIONS_2", "Send confirmations (%d)") -- button on the Raffle tab confirm bar (Fury button) | tight, ~25% over English | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_WHO_DEPOSITED_OR_MAILED_GOLD_DURING", "Who deposited or mailed gold during the sale, or got tickets by hand. In order of their first payment.") -- column header tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKETS_3", "Tickets") -- raffle list column header | 80 px, ~9 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKETS_IN_THE_DRAW_GOLD_TICKET", "Tickets in the draw: gold / ticket price (up to the cap), plus or minus changes made by hand.") -- column header tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_NUMBERS", "Numbers") -- raffle list column header | 160 px, ~18 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_THIS_BUYER_S_TICKET_NUMBERS_THE", "This buyer's ticket numbers. The draw picks a random number. New raffles (1.20.0) number tickets in the order they were bought, so someone who buys again later gets later numbers; hover a row for all of them.") -- column header tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_DEPOSITED_OR_MAILED_DURING_THE", "Gold deposited or mailed during the sale. Gold mailed to you that you then put in the guild bank counts once, for whoever mailed it.") -- column header tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_USED", "Not used") -- raffle list column header | 110 px, ~12 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_THAT_DIDN_T_BUY_A", "Gold that didn't buy a ticket: each payment's remainder below the ticket price (dropped, not carried over), and gold over the per-person limit.") -- column header tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_CHANCE", "Chance") -- raffle list column header | 80 px, ~9 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_SHARE_OF_ALL_TICKETS", "Share of all tickets.") -- column header tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_LAST_PAYMENT", "Last payment") -- raffle list column header | 130 px, ~15 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_RESULT", "Result") -- raffle list column header | 150 px, ~17 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_WHO_WON_WHICH_PRIZE", "Who won which prize.") -- column header tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_PAID_BY", "Paid by") -- column header, unassigned payments list | 190 px, ~22 chars | raffle payments
ZO_CreateStringId("FURYSGUILDTOOLSET_WHO_DEPOSITED_OR_MAILED_THE_GOLD", "Who deposited or mailed the gold.") -- column header tooltip | long, wraps | raffle payments
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW", "How") -- column header, unassigned payments list | 160 px, ~18 chars | raffle payments
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_BANK_IT_WENT_INTO", "The guild bank it went into, or mail.") -- column header tooltip | long, wraps | raffle payments
ZO_CreateStringId("FURYSGUILDTOOLSET_WHY_IT_S_HERE", "Why it's here") -- column header, unassigned payments list | 250 px, ~28 chars | raffle payments
ZO_CreateStringId("FURYSGUILDTOOLSET_WHY_IT_COULDN_T_BE_COUNTED", "Why it couldn't be counted for one raffle, or what you decided.") -- column header tooltip | long, wraps | raffle payments
ZO_CreateStringId("FURYSGUILDTOOLSET_UNASSIGNED_PAYMENTS_GOLD_THAT_MORE_THAN", "|cECEAF8Unassigned payments|r: gold that more than one raffle could take, and it's unclear which.") -- heading line of the unassigned payments view, colored | long, wraps | raffle payments
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTHING_LEFT_TO_DECIDE", "  |c5EE6A0Nothing left to decide.|r") -- fragment: appended after the heading above, colored | long, wraps | raffle payments
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_DECIDE_RIGHT_CLICK_ONE_TO", "%s  |cFFA45C%d to decide.|r Right-click one to count it for a raffle or ignore it.") -- heading line with count, %s = heading above | long, wraps | raffle payments
ZO_CreateStringId("FURYSGUILDTOOLSET_IGNORED_BY_YOU", "|c8A86B0ignored by you|r") -- status in the Why it is here column, colored | 250 px, ~28 chars | raffle payments
ZO_CreateStringId("FURYSGUILDTOOLSET_COUNTED_FOR_BY_YOU", "|c5EE6A0counted for %s by you|r") -- status in the Why it is here column, colored, %s = raffle name | 250 px, ~28 chars | raffle payments
ZO_CreateStringId("FURYSGUILDTOOLSET_COUNTED_FOR_A_RAFFLE_YOU_PUT", "|c8A86B0counted for a raffle you put away|r") -- status in the Why it is here column, colored | 250 px, ~28 chars | raffle payments
ZO_CreateStringId("FURYSGUILDTOOLSET_COUNT_FOR", "Count for %s (%d %s)") -- menu on unassigned payment row, %s = raffle, %d %s = ticket count | ~45 chars | raffle payments
ZO_CreateStringId("FURYSGUILDTOOLSET_IGNORE_NOT_A_RAFFLE_PAYMENT", "Ignore (not a raffle payment)") -- right-click menu on an unassigned payment row | ~45 chars | raffle payments
ZO_CreateStringId("FURYSGUILDTOOLSET_UNDO_DECIDE_AGAIN", "Undo: decide again") -- right-click menu on an unassigned payment row | ~45 chars | raffle payments
ZO_CreateStringId("FURYSGUILDTOOLSET_A_TICKET_2", "%s (%s a ticket%s)") -- menu item: raffle name (price per ticket, optional keyword) | ~50 chars | raffle payments
ZO_CreateStringId("FURYSGUILDTOOLSET_KEYWORD", ", keyword \"%s\"") -- fragment: inserted as last %s of the line above, starts with comma | short | raffle mail keyword
ZO_CreateStringId("FURYSGUILDTOOLSET_PAID_BY_ON_RAFFLES_SELLING_THEN", "%s paid %s by %s on %s.\nRaffles selling then: %s.") -- row tooltip | long, wraps | raffle payments
ZO_CreateStringId("FURYSGUILDTOOLSET_GIVE", "%sGive %d %s") -- menu item to give free tickets, %s prefix = raffle name | ~35 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_GIVE_ANOTHER_AMOUNT", "Give another amount...") -- menu item to give free tickets, opens amount box | ~35 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_RAFFLE_IS_SELLING_TICKETS", "No raffle is selling tickets") -- disabled menu item | ~35 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOW_3", "%sShow %s (%s)") -- New / other raffles drop-down menu item | ~50 chars | guild raffle (prefix mark, raffle name, status)
ZO_CreateStringId("FURYSGUILDTOOLSET_UNASSIGNED_PAYMENTS_TO_DECIDE", "%sUnassigned payments (%d to decide)") -- New / other raffles drop-down menu item | ~50 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_RAFFLE_PUT_AWAY_AND_SET", "New raffle: put %s away and set up the next one") -- New / other raffles drop-down menu item | ~50 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_ANOTHER_RAFFLE_TO_SELL_AT", "Add another raffle to sell at the same time") -- New / other raffles drop-down menu item | ~50 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_DELETE_NOT_STARTED", "Delete %s (not started)") -- New / other raffles drop-down menu item | ~50 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_RAFFLE_SETTINGS", "Raffle settings") -- menu item in New / other raffles, and footer button (Fury button) | tight on the button | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_OTHER_RAFFLES", "New / other raffles") -- footer drop-down button (Fury button) | tight, ~25% over English | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_RAFFLE_PUTS_THIS_ONE_AWAY", "New raffle (puts this one away and opens the raffle settings), another raffle to sell at the same time, switching between raffles, and Unassigned payments.") -- footer button tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_BACK_TO_RAFFLE", "Back to raffle") -- button in the Raffle tab footer (Fury button) | tight, ~25% over English | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOWS_THE_RAFFLE_AGAIN", "Shows the raffle again.") -- footer button tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_RAFFLE_SETUP_GUILD_PRIZES", "Opens the raffle setup: guild, prizes, ticket price, winners, start and length.") -- footer button tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_START_SALES_NOW", "Start sales now") -- button in the Raffle tab footer (Fury button) | tight, ~25% over English | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_STARTS_TICKET_SALES_NOW_THEY_RUN", "Starts ticket sales now. They run for the length set in the raffle settings.") -- footer button tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_END_SALES_NOW", "End sales now") -- button in the Raffle tab footer (Fury button) | tight, ~25% over English | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_ENDS_TICKET_SALES_EARLY_SO_YOU", "Ends ticket sales early, so you can draw a minute later. Asks first.") -- footer button tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_END_AND_DRAW_NOW", "End and draw now") -- button in the Raffle tab footer (Fury button) | tight, ~25% over English | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_ENDS_TICKET_SALES_AND_DRAWS_THE", "Ends ticket sales and draws the winners right away, with the tickets counted so far. Asks first. The draw can't be redone.") -- footer button tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_ANNOUNCE_IN_GUILD", "Announce in guild") -- button in the Raffle tab footer (Fury button) | tight, ~25% over English | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_PUTS_A_RAFFLE_ANNOUNCEMENT_PRIZES_PRICE", "Puts a raffle announcement (prizes, price, how to buy, time left) in the guild chat box for you to press Enter. Without a raffle guild, shows it to copy.") -- footer button tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_TEXT_FOR_DISCORD", "Text for Discord") -- button in the Raffle tab footer (Fury button) | tight, ~25% over English | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOWS_THE_RAFFLE_ANNOUNCEMENT_AS_TEXT", "Shows the raffle announcement as text to copy and paste into Discord.") -- footer button tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_DRAW_WINNERS", "Draw winners") -- button in the Raffle tab footer (Fury button) | tight, ~25% over English | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_DRAW_SHOW_WAITING_NOTHING", "Opens the draw show, waiting. Nothing is drawn until you click Start in it; then each draw picks a random ticket, and that can't be redone.") -- footer button tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_DRAWS_THE_WINNERS_NOW_EACH_DRAW", "Draws the winners now. Each draw picks a random ticket. This can't be redone.") -- footer button tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_WINNERS_TO_GUILD_CHAT", "Winners to guild chat") -- button in the Raffle tab footer (Fury button) | tight, ~25% over English | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_PUTS_THE_WINNERS_AND_THEIR_PRIZES", "Puts the winners (and their prizes) in the guild chat box, one part at a time, for you to press Enter. Without a raffle guild, shows them to copy.") -- footer button tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_WINNERS_FOR_DISCORD", "Winners for Discord") -- button in the Raffle tab footer (Fury button) | tight, ~25% over English | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOWS_THE_WINNERS_AND_THEIR_PRIZES", "Shows the winners and their prizes as text to copy and paste into Discord.") -- footer button tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_REPLAY_DRAW_SHOW", "Replay draw show") -- button in the Raffle tab footer (Fury button) | tight, ~25% over English | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_DRAW_SHOW_WAITING_START", "Opens the draw show, waiting; Start plays it again with the same winners (nothing is drawn again), for example on stream.") -- footer button tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_REHEARSE_DRAW_SHOW", "Rehearse draw show") -- footer button, and LAM button (half width ~14 chars on LAM) | tight | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_DRAW_SHOW_WAITING_START_2", "Opens the draw show, waiting; Start plays it with pretend winners, so you can try it (and full screen) before going live. Nothing is drawn, saved, posted or mailed, and the real draw is not affected.") -- footer button tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_RUNS_A_GUILD_RAFFLE_MEMBERS_BUY", "Runs a guild raffle: members buy tickets with gold put in a guild bank or mailed to you, and you draw the winners.") -- intro text above the empty Raffle tab | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_THE_PRIZE_THE_TICKET_PRICE", "Set the prize, the ticket price and the sale times on the Raffle settings page. Ticket buyers are listed here as their gold arrives.") -- intro text above the empty Raffle tab | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_TO_YOUR_LOCAL_TIME", "Sales: %s to %s (your local time).") -- info line in the Raffle tab summary | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_START_NOT_SET_SALES_END", "Sales start: not set. Sales end: ") -- fragment: followed by the end date text | long, wraps | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_PRIZES", "Prizes:") -- info line in the Raffle tab summary | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_PRIZES_NONE_LISTED_YET", "Prizes: none listed yet.") -- info line in the Raffle tab summary | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKETS_EACH_TO_BUY", "Tickets: %s each. To buy, %s.") -- info line in the Raffle tab summary | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_OR", " or ") -- fragment: joins the ways to buy in the line above | short | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKETS_EACH_NOBODY_CAN_BUY_YET", "Tickets: %s each. Nobody can buy yet: pick a raffle guild for bank deposits, or turn on mailed gold, in Raffle settings.") -- info line in the Raffle tab summary | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_WINNERS_4", "Winners: ") -- fragment: followed by the winner rules text | short | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_STARTED_CLICK_START_SALES_NOW", "|cFFC857Not started. Click Start sales now below, or set a start time in Raffle settings.|r") -- info line in the Raffle tab summary | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_HAVEN_T_STARTED_YET_BUYERS", "|cFFC857Sales haven't started yet. Buyers show up here as their gold arrives once they do.|r") -- info line in the Raffle tab summary | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_ARE_OPEN_NO_TICKETS_SOLD", "|c5EE6A0Sales are open. No tickets sold yet; buyers show up here as their gold arrives.|r") -- info line in the Raffle tab summary | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_ENDED_WITH_NO_TICKETS_SOLD", "Sales ended with no tickets sold.") -- info line in the Raffle tab summary | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_CHANGE_ANY_OF_THIS_IN_RAFFLE", "Change any of this in Raffle settings (New / other raffles > Raffle settings).") -- info line in the Raffle tab summary | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_RAFFLE_TICKETS_BOUGHT_WITH_GOLD_DEPOSITED", "Raffle tickets bought with gold deposited into a guild bank or mailed to you, and the winners draw.") -- tab tooltip in the Guild Toolset window | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_RAFFLE", "The raffle") -- fragment: feature name inside a this is turned off sentence (guess) | short | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_TICKETS_YET", "No tickets yet.") -- empty list text on the Raffle tab | one line, ~40 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_USAGE_FGT_RAFFLE_NAME_3_OPTIONAL", "Usage: /fgt raffle %s @name 3 (optional reason)") -- chat line, slash command help | no limit | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_RAFFLE_IS_TURNED_OFF_TURN", "The raffle is turned off. Turn it on in the raffle settings.") -- chat line | no limit | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_DID_YOU_MEAN_2", "\n\nDid you mean: ") -- fragment: dialog text, followed by close name matches and ? | long | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_ISN_T_A_RAFFLE_BUYER_A", "%s isn't a raffle buyer, a member of your guilds or a friend.%s") -- chat line | no limit | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_DID_YOU_MEAN_3", " Did you mean: ") -- fragment: chat line, followed by close name matches and ? | long | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_UNKNOWN_ACCOUNT", "Unknown account") -- confirm dialog title | one line, ~35 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_ISN_T_A_RAFFLE_BUYER_A_2", "%s isn't a raffle buyer, a member of any of your guilds or on your friends list. Check the spelling.%s\n\nAdd the tickets to %s anyway?") -- confirm dialog text | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_GUILD", "(no guild)") -- first choice in the Raffle guild drop-down | ~25 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_TYPE_THE_START_AS_YYYY_MM", "Type the start as YYYY-MM-DD HH:MM in your local time, for example 2026-11-23 20:00.") -- chat line on wrong date input | no limit | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_NOW_STARTS_AFTER_ITS_PICKED_END", "%s now starts after its picked end (%s). Pick a new end in the raffle settings.") -- center screen alert | long | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN_TICKET_SALES_START", "When ticket sales start") -- date picker dialog | title, one line ~35 chars | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_START", "Sales start") -- date picker dialog | label of the field, ~20 chars | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_THAT_S_AFTER_SALES_END_PICK", "That's after sales end (%s). Pick the end first, or an earlier start.") -- date picker dialog | error text, wraps | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_START", "Set start") -- date picker dialog | OK button, ~14 chars | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_START_AT_THIS_DATE_AND", "Sales start at this date and time, your local time. A start in the past counts deposits and mails since then.") -- date picker dialog | OK button tooltip, wraps | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKET_SALES_START", "%s ticket sales start %s.") -- chat line | no limit | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN_TICKET_SALES_END", "When ticket sales end") -- date picker dialog | title, one line ~35 chars | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_END", "Sales end") -- date picker dialog | label of the field, ~20 chars; also LAM description title | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_THAT_TIME_HAS_ALREADY_PASSED_PICK", "That time has already passed. Pick a later one.") -- date picker dialog | error text, wraps | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_THAT_S_BEFORE_SALES_START_PICK", "That's before sales start (%s). Pick a later time.") -- date picker dialog | error text, wraps | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_END", "Set end") -- date picker dialog | OK button, ~14 chars | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKET_SALES_END_AT_THIS_DATE", "Ticket sales end at this date and time, your local time. You can change it again while sales run.") -- date picker dialog | OK button tooltip, wraps | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKET_SALES_END", "%s ticket sales end %s.") -- chat line | no limit | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_WINNERS_ARE_DRAWN", ". The winners are drawn.") -- fragment: appended after a date, starts with period | long | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_WINNERS_ARE_DRAWN_2", "The winners are drawn.") -- LAM description text (sales end) | long, wraps | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_ENDED_EARLY_PICK_A_NEW_END", "Ended early, %s. Pick a new end to open sales again.") -- LAM description text (sales end), %s = date | long, wraps | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_LOCAL_TIME_2", " (your local time)") -- fragment: appended after a date | short | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_HOURS_AFTER_THE_START_PICK_A", "%s (%d hours after the start). Pick a date and time to change it.") -- LAM description text (sales end), %s = date | long, wraps | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_HOURS_AFTER_SALES_START_PICK_A", "%d hours after sales start. Pick a date and time to set it.") -- LAM description text (sales end) | long, wraps | raffle sale times
ZO_CreateStringId("FURYSGUILDTOOLSET_TYPE_THE_TICKET_PRICE_AS_A", "Type the ticket price as a whole number of gold, for example 1000 or 1001.") -- chat line on wrong price input | no limit | raffle ticket price
ZO_CreateStringId("FURYSGUILDTOOLSET_TURNING_THE_RAFFLE_ON_PRIZES_TICKET", "Turning the raffle on, prizes, ticket price, sale times and running several raffles are on their own page: \"Fury's Guild Toolset - Raffle\" in the Add-Ons list. The Raffle settings button on the Raffle tab (/fgt raffle) opens it too.") -- LAM pointer text in the main settings | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_SELL_RAFFLE_TICKETS_FOR_GOLD_DEPOSITED", "Sell raffle tickets for gold deposited into a guild bank or mailed to you, then draw the winners in the Raffle tab (/fgt raffle). Changes here apply to the raffle shown on the Raffle tab until its winners are drawn. To run several raffles at once, use New / other raffles on the Raffle tab.") -- LAM description at the top of the Raffle settings page | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_TURN_ON_THE_RAFFLE", "Turn on the raffle") -- LAM settings checkbox label | ~45 chars, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_READS_GUILD_BANK_GOLD_DEPOSITS_THROUGH", "Reads guild bank gold deposits (through LibHistoire) and gold mails when you open your mailbox, and shows the Raffle tab.") -- LAM settings tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_CHAT_LINE_WHEN_SOMEONE_BUYS_TICKETS", "Chat line when someone buys tickets") -- LAM settings checkbox label | ~45 chars, wraps | raffle chat notices
ZO_CreateStringId("FURYSGUILDTOOLSET_PRINTS_A_LINE_IN_YOUR_CHAT", "Prints a line in your chat when a bank deposit during the sale buys tickets. Counted mails always get a line, since you are at your mailbox then. Only you see it.") -- LAM settings tooltip | long, wraps | raffle chat notices
ZO_CreateStringId("FURYSGUILDTOOLSET_WARN_WHEN_SALES_ARE_ENDING_SOON", "Warn when sales are ending soon") -- LAM settings checkbox label | ~45 chars, wraps | raffle end warning
ZO_CreateStringId("FURYSGUILDTOOLSET_A_POP_UP_ONCE_PER_RAFFLE", "A pop-up once per raffle when its ticket sales enter the last hours you set below, so you can remind the guild. The Raffle tile on Fury's Command Center turns yellow at the same time.") -- LAM settings tooltip | long, wraps | raffle end warning
ZO_CreateStringId("FURYSGUILDTOOLSET_ENDING_SOON_THE_LAST_HOURS", "Ending soon: the last ... hours") -- LAM slider label | ~45 chars, wraps | raffle end warning
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_MANY_HOURS_BEFORE_THE_END", "How many hours before the end of the sale count as ending soon, for the warning above and the Raffle tile on Fury's Command Center.") -- LAM settings tooltip | long, wraps | raffle end warning
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKET_CONFIRMATIONS", "Ticket confirmations") -- LAM header and checkbox label | one line, ~40 chars | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_A_MAIL_TO_EACH_TICKET_HOLDER", "A mail to each ticket holder saying their order was received: how many tickets they hold, their numbers and when sales end.") -- LAM header tooltip | long, wraps | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_LETS_TICKET_HOLDERS_KNOW_THEIR_ORDER", "Lets ticket holders know their order was received, whether they paid by guild bank deposit or by mail. Adds a Send confirmations button to the Raffle tab that mails everyone who hasn't had a confirmation for all their tickets yet (it asks first), and the Result column shows who is confirmed. Mails cost normal postage.") -- LAM settings tooltip | long, wraps | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN_A_PAYMENT_ARRIVES", "When a payment arrives") -- LAM drop-down label | ~40 chars, wraps | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTHING_YOU_SEND_CONFIRMATIONS_WITH_THE", "Nothing: you send confirmations with the Send confirmations button on the Raffle tab. Chat line with a link: a line in your chat with a [Mail confirmation] link that opens the mail filled in for you to press Send. Send it automatically: the mail goes out in the background about 30 seconds after the payment (normal postage), only for payments that arrive after you pick this; anyone who paid before uses the button. Waits while you're in combat, busy or at your own mailbox.") -- LAM settings tooltip | long, wraps | raffle ticket confirmations
ZO_CreateStringId("FURYSGUILDTOOLSET_CONFIRMATION_SUBJECT", "Confirmation subject") -- LAM editbox label | ~40 chars, wraps | raffle confirmation mail
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_MAIL_S_SUBJECT_KEEP_IT", "The mail's subject. Keep it short. {raffle} = the raffle's name, {name} = their @name.") -- LAM settings tooltip | long, wraps | raffle confirmation mail, keep {codes}
ZO_CreateStringId("FURYSGUILDTOOLSET_CONFIRMATION_TEXT", "Confirmation text") -- LAM multiline editbox label | ~40 chars, wraps | raffle confirmation mail
ZO_CreateStringId("FURYSGUILDTOOLSET_NAME_THEIR_NAME_TICKETS_HOW_MANY", "{name} = their @name, {tickets} = how many they hold (\"5 tickets\"), {numbers} = their ticket numbers, {gold} = gold they paid, {raffle} = the raffle's name, {end} = when sales end. Empty = the built-in text. A mail holds up to 700 letters; a long list of numbers is shortened to fit.") -- LAM settings tooltip | long, wraps | raffle confirmation mail, keep {codes}
ZO_CreateStringId("FURYSGUILDTOOLSET_DRAW_SHOW", "Draw show") -- LAM header and checkbox label | one line, ~40 chars | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_COUNTDOWN_SPINNING_NAMES_AND_SOUNDS", "The countdown, spinning names and sounds when you draw the winners.") -- LAM header tooltip | long, wraps | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN_YOU_DRAW_THE_WINNERS_A", "When you draw the winners, a window counts down, spins through the buyers' names and reveals each winner with a sound, one winner at a time. Great on stream. Draw winners opens the show waiting, with nothing drawn, so it can sit on screen (or full screen, for streaming) until you click Start; Start draws the winners. Replay it with Replay draw show on the Raffle tab.") -- LAM settings tooltip | long, wraps | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_DRAW_SHOW_COUNTDOWN_SECONDS", "Draw show: countdown (seconds)") -- LAM slider label | ~45 chars, wraps | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_COUNTDOWN_BEFORE_EACH_WINNER_0_NO", "Countdown before each winner. 0 = no countdown.") -- LAM settings tooltip | long, wraps | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_DRAW_SHOW_SPINNING_NAMES_SECONDS", "Draw show: spinning names (seconds)") -- LAM slider label | ~45 chars, wraps | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_LONG_THE_BUYERS_NAMES_SPIN", "How long the buyers' names spin, slowing down, before the winner shows.") -- LAM settings tooltip | long, wraps | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_DRAW_SHOW_SOUNDS", "Draw show: sounds") -- LAM settings checkbox label | ~45 chars, wraps | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_A_TICK_FOR_EACH_SECOND_OF", "A tick for each second of the countdown, clicks while the names spin and a fanfare for the winner.") -- LAM settings tooltip | long, wraps | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_DRAW_SHOW_OPEN_IN_FULL_SCREEN", "Draw show: open in full screen") -- LAM settings checkbox label | ~45 chars, wraps | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_DRAW_SHOW_COVERS_THE_WHOLE", "The draw show covers the whole screen, for streaming. The Full screen and Restore window buttons on the show switch it at any time and change this setting too.") -- LAM settings tooltip | long, wraps | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_PLAYS_THE_DRAW_SHOW_WITH_PRETEND", "Plays the draw show with pretend winners, so you can try it before going live (also /fgt raffle rehearse). Nothing is drawn, saved, posted or mailed, and the real draw is not affected.") -- LAM button tooltip | long, wraps | raffle draw show
ZO_CreateStringId("FURYSGUILDTOOLSET_PRIZES_PRICE_AND_SALE_TIMES", "Prizes, price and sale times") -- LAM header | one line, ~40 chars | raffle setup
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_RAFFLE_YOU_ARE_SETTING_UP", "The raffle you are setting up: its guild, prizes, ticket price and when sales start and end.") -- LAM header tooltip | long, wraps | raffle setup
ZO_CreateStringId("FURYSGUILDTOOLSET_SETTING_UP", "Setting up") -- LAM description title | short, ~20 chars | raffle setup
ZO_CreateStringId("FURYSGUILDTOOLSET_RAFFLE_OF_SWITCH_WITH_NEW_OTHER", ", raffle %d of %d. Switch with New / other raffles on the Raffle tab.") -- fragment: appended after raffle name (status), starts with comma | long, wraps | raffle setup
ZO_CreateStringId("FURYSGUILDTOOLSET_RAFFLE_NAME_OPTIONAL", "Raffle name (optional)") -- LAM editbox label | ~40 chars, wraps | raffle setup
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOWN_IN_YOUR_LISTS_AND_CHAT", "Shown in your lists and chat lines when you run several raffles. Empty: its prize is its name.") -- LAM settings tooltip | long, wraps | raffle setup
ZO_CreateStringId("FURYSGUILDTOOLSET_RAFFLE_GUILD", "Raffle guild") -- LAM drop-down label | ~40 chars, wraps | raffle setup
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_WHOSE_BANK_DEPOSITS_BUY", "The guild whose bank deposits buy tickets, and whose chat gets the announcement and results. Pick (no guild) for a mail-only raffle; posts then show as text to copy. Locked once sales start.") -- LAM settings tooltip | long, wraps | raffle setup
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_BANK_DEPOSITS_BUY_TICKETS", "Guild bank deposits buy tickets") -- settings checkbox label | ~45 chars, wraps | raffle ticket sales via guild bank
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_DEPOSITED_INTO_THE_RAFFLE_GUILD", "Gold deposited into the raffle guild's bank during the sale buys tickets. Locked once sales start.") -- settings tooltip | long, wraps | raffle ticket sales via guild bank
ZO_CreateStringId("FURYSGUILDTOOLSET_MAILED_GOLD_BUYS_TICKETS", "Mailed gold buys tickets") -- settings checkbox label | ~45 chars, wraps | raffle ticket sales via mail
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_MAILED_TO_YOU_DURING_THE", "Gold mailed to you during the sale buys tickets. The addon can only see mail while your mailbox is open: open it before you take the gold out of raffle mails, and once after sales end. Locked once sales start.") -- settings tooltip | long, wraps | raffle ticket sales via mail
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_SUBJECT_KEYWORD", "Mail subject keyword") -- settings editbox label | ~45 chars, wraps | raffle mail filter
ZO_CreateStringId("FURYSGUILDTOOLSET_EMPTY_THE_DEFAULT_EVERY_MAIL_WITH", "Empty (the default): every mail with gold buys tickets, like every bank deposit. Type a word to count only mails whose subject contains it. When two raffles take mail at the same time, each needs its own keyword; mails without one go to Unassigned payments.") -- settings tooltip | long, wraps | raffle mail filter
ZO_CreateStringId("FURYSGUILDTOOLSET_PRIZES_ONE_PER_LINE_OR_SEPARATE", "Prizes (one per line, or separate with ;)") -- settings multiline editbox label | ~45 chars, wraps | raffle prizes
ZO_CreateStringId("FURYSGUILDTOOLSET_ONE_PRIZE_PER_WINNER_IN_ORDER", "One prize per winner, in order: the first goes to the winner of draw 1, the second to draw 2, and so on. Listing several sets the number of winners to match. For one prize everyone wins, type it once.") -- settings tooltip | long, wraps | raffle prizes
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKET_PRICE_GOLD", "Ticket price (gold)") -- settings editbox label | ~45 chars, wraps | raffle ticket price
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_PER_TICKET_ANY_WHOLE_NUMBER", "Gold per ticket, any whole number. When two raffles take deposits into the same guild bank at the same time, a deposit counts for the raffle whose price it is an exact multiple of, so give each its own odd price (1,001, 1,003, ...). Locked once sales start.") -- settings tooltip | long, wraps | raffle ticket price
ZO_CreateStringId("FURYSGUILDTOOLSET_NUMBER_OF_WINNERS", "Number of winners") -- settings slider label | ~45 chars, wraps | raffle draw
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_MANY_TICKETS_TO_DRAW_ONE", "How many tickets to draw, one per prize.") -- settings tooltip | long, wraps | raffle draw
ZO_CreateStringId("FURYSGUILDTOOLSET_ONE_WIN_PER_PERSON", "One win per person") -- settings checkbox label | ~45 chars, wraps | raffle draw
ZO_CreateStringId("FURYSGUILDTOOLSET_ON_ONCE_SOMEONE_WINS_THEIR_OTHER", "On: once someone wins, their other tickets are skipped. Off: someone with many tickets can win more than once.") -- settings tooltip | long, wraps | raffle draw
ZO_CreateStringId("FURYSGUILDTOOLSET_MOST_TICKETS_PER_PERSON_0_NO", "Most tickets per person (0 = no limit)") -- settings slider label | ~45 chars, wraps | raffle ticket limit
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_OVER_THE_LIMIT_SHOWS_AS", "Gold over the limit shows as Not used.") -- settings tooltip | long, wraps | raffle ticket limit
ZO_CreateStringId("FURYSGUILDTOOLSET_START_YYYY_MM_DD_HH_MM", "Start (YYYY-MM-DD HH:MM)") -- settings editbox label | ~45 chars, wraps | raffle sales start time
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN_SALES_START_IN_YOUR_LOCAL", "When sales start, in your local time, for example 2026-11-23 20:00 (8:00 pm works too). Leave it empty and click Start sales now in the Raffle tab instead. A start in the past counts deposits since then. Pick start date and time below fills it in from a calendar.") -- settings tooltip | long, wraps | raffle sales start time
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_START_DATE_AND_TIME", "Pick start date and time") -- settings button, full width | ~30 chars, cut off, no shrink | raffle sales start time
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_A_CALENDAR_CLICK_A_DAY", "Opens a calendar: click a day, set the hour and minutes, then Set start. It fills in the Start box above.") -- settings tooltip | long, wraps | raffle sales start, calendar picker
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_END_DATE_AND_TIME", "Pick end date and time") -- settings button, full width | ~30 chars, cut off, no shrink | raffle sales end time
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_A_CALENDAR_CLICK_A_DAY_2", "Opens a calendar: click a day, set the hour and minutes, then Set end. You can move the end earlier or later while sales run.") -- settings tooltip | long, wraps | raffle sales end, calendar picker
ZO_CreateStringId("FURYSGUILDTOOLSET_WELCOME_TO_GUILD_NEW_GLAD_TO", "Welcome to {guild}, {new}! Glad to have you here. Check the guild MOTD for our rules and say hi any time.") -- default guild chat welcome text, user can edit | chat, ~350 chars max | guild recruiting welcome
ZO_CreateStringId("FURYSGUILDTOOLSET_WELCOME_TO_GUILD", "Welcome to {guild}!") -- default subject of welcome mail, user can edit | mail subject, short | guild recruiting welcome
ZO_CreateStringId("FURYSGUILDTOOLSET_HI_NEW_WELCOME_TO_GUILD_WE", "Hi {new},\n\nWelcome to {guild}! We're glad you joined.\n\nCheck the guild MOTD for our rules and links, say hi in guild chat when you're on, and ask an officer if you need anything.\n\nSee you in game!") -- default body of welcome mail, user can edit | mail body, no limit | guild recruiting welcome
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_GUILD_2", "No guild") -- status bar piece, shown instead of guild name | short, one line | guild recruiting status bar
ZO_CreateStringId("FURYSGUILDTOOLSET_TOUR_ON", "|c5EE6A0Tour on|r") -- status bar piece | short, one line | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONES", "Zones ") -- status bar label, joined as X .. done/total | short, one line | guild recruiting zone cooldowns
ZO_CreateStringId("FURYSGUILDTOOLSET_AD", "Ad ") -- status bar label, joined as X .. ad number | short, one line | guild recruiting saved ads
ZO_CreateStringId("FURYSGUILDTOOLSET_APPLICATIONS_3", "Applications ") -- status bar label, joined as X .. count | short, one line | guild recruiting guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_WHISPERS", "Whispers ") -- status bar label, joined as X .. listening/off | short, one line | guild recruiting whisper leads
ZO_CreateStringId("FURYSGUILDTOOLSET_LISTENING", "|c5EE6A0listening|r") -- status bar value after Whispers label | short, one line | guild recruiting whisper leads
ZO_CreateStringId("FURYSGUILDTOOLSET_OFF_5", "|c8A86B0off|r") -- status bar value after Whispers label | short, one line | guild recruiting whisper leads
ZO_CreateStringId("FURYSGUILDTOOLSET_RECRUITING_STATUS_ZONES_ZONES_YOU_POSTED", "Recruiting status. Zones: zones you posted in that are still on cooldown, out of every zone the tour can visit. Ad: which saved ad is in use (shown when you have more than one; click it to switch to the next one). Applications: pending guild applications (click it to open them). Whispers: whether whispers with your keywords become leads. Drag to move; turn it off in /fgtsettings under Recruiting.") -- tooltip of the recruiting status bar | long, wraps | guild recruiting status bar
ZO_CreateStringId("FURYSGUILDTOOLSET_AN_ALLIANCE_WAR_ZONE_THE_GAME", "an Alliance War zone: the game doesn't let you jump to players there") -- reason cell why a zone is left out of the tour | list cell, wraps in tooltip | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_A_DUNGEON_OR_BATTLEGROUND_MAP_NOT", "a dungeon or battleground map, not a zone with zone chat") -- reason cell why a zone is left out of the tour | list cell, wraps in tooltip | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GAME_DOESN_T_LET_YOU", "the game doesn't let you jump to players there") -- reason cell why a zone is left out of the tour | list cell, wraps in tooltip | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_A_HOUSE", "a house") -- fragment: inserted as %s in You are in %s chat line | short | guild recruiting zone tour, where you are
ZO_CreateStringId("FURYSGUILDTOOLSET_A_BATTLEGROUND", "a battleground") -- fragment: inserted as %s in You are in %s chat line | short | guild recruiting zone tour, where you are
ZO_CreateStringId("FURYSGUILDTOOLSET_A_TRIAL", "a trial") -- fragment: inserted as %s in You are in %s chat line | short | guild recruiting zone tour, where you are
ZO_CreateStringId("FURYSGUILDTOOLSET_A_GROUP_DUNGEON_OR_ARENA", "a group dungeon or arena") -- fragment: inserted as %s in You are in %s chat line | short | guild recruiting zone tour, where you are
ZO_CreateStringId("FURYSGUILDTOOLSET_A_DELVE_OR_PUBLIC_DUNGEON", "a delve or public dungeon") -- fragment: inserted as %s in You are in %s chat line | short | guild recruiting zone tour, where you are
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVED_AD_IS_EMPTY_WRITE_IT", "Saved ad %d is empty. Write it in /fgtsettings under Recruiting.") -- chat line | no limit | guild recruiting saved zone ads
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_AD_IS_NOW_IN_USE", "Zone ad %d is now in use: \"%s\"") -- chat line | no limit | guild recruiting saved zone ads
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_HAVE_SAVED_AD_FOR_SAVE", "You have %d saved ad for %s. Save more ads in /fgtsettings under Recruiting to switch between them.") -- chat line | no limit | guild recruiting saved zone ads
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLY_ONE_SAVED_AD_SO_THERE", "Only one saved ad, so there is nothing to switch to. Save more ads in Guild Toolset settings > Recruiting.") -- tooltip of Ad label on status bar | long, wraps | guild recruiting saved zone ads
ZO_CreateStringId("FURYSGUILDTOOLSET_AD_IS_IN_USE_CLICK_TO", "Ad %d is in use:\n%s\n\nClick to use ad %d:\n%s") -- tooltip of Ad label on status bar | long, wraps | guild recruiting saved zone ads
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_ADS_ARE_TURNED_OFF_TURN", "Zone ads are turned off. Turn on Recruiting in /fgtsettings.") -- chat line | no limit | guild recruiting zone ads
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_HAVEN_T_WRITTEN_A_ZONE", "You haven't written a zone ad for %s yet. Write one in /fgtsettings under Recruiting.") -- chat line | no limit | guild recruiting zone ads
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_RE_IN_ZONE_CHAT_THERE", "You're in %s. Zone chat there doesn't reach the zone. Leave first.") -- chat line | no limit | guild recruiting zone ads, wrong place to post
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_AD", "Zone ad") -- confirm dialog title | one line, ~30 chars | guild recruiting zone ads
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_POSTED_YOUR_AD_IN_ITS", "You posted your ad in <<1>> <<2>>. Its cooldown has <<3>> left.\n\nPut the ad in chat anyway?") -- confirm dialog text, <<1>> zone, <<2>> time ago, <<3>> time left | wraps | guild recruiting zone ad cooldown
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_AD_IS_CHARACTERS_ESO_CUTS", "Your ad is %d characters. ESO cuts chat at %d.") -- chat line | no limit | guild recruiting zone ad length
ZO_CreateStringId("FURYSGUILDTOOLSET_AD_POSTED_IN_IT_S_ON", "Ad posted in %s. It's on cooldown for %d minutes.") -- chat line | no limit | guild recruiting zone ad cooldown
ZO_CreateStringId("FURYSGUILDTOOLSET_NEXT_POST_USES_AD", "Next post uses ad %d.") -- chat line | no limit | guild recruiting saved zone ads
ZO_CreateStringId("FURYSGUILDTOOLSET_THIS_TOUR_USES_AD", "This tour uses ad %d: \"%s\"") -- chat line | no limit | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_TOUR_STARTED_PRESS_ENTER_TO", "Zone tour started. Press Enter to post the ad; you'll travel to the next ready zone after each post. Use the tour key or /fgt tour to stop.") -- chat line | no limit | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_LEFT_OUT_WHILE_ON_COOLDOWN", "Left out while on cooldown: %s.") -- chat line | no limit | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_TOUR_STOPPED", "Zone tour stopped.") -- chat line | no limit | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_NOBODY_YOU_CAN_TRAVEL_TO_IS", "Nobody you can travel to is in %s right now.") -- chat line | no limit | guild recruiting zone tour travel
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_OTHER_ZONE_IS_READY_WITH", "No other zone is ready with a guildmate, friend or house of yours in it.") -- chat line | no limit | guild recruiting zone tour travel
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_NEXT_COOLDOWN_ENDS_IN", " The next cooldown ends in ") -- fragment: chat line, joined as previous sentence .. X .. duration .. period | no limit | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_TOUR_FINISHED", "Zone tour finished. ") -- fragment: chat line, joined as X .. rest of message | no limit | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_TRAVELING_TO_IN", "Traveling to %s in %s...") -- chat line | no limit | guild recruiting zone tour travel, player then zone
ZO_CreateStringId("FURYSGUILDTOOLSET_STILL_IN_COMBAT_AFTER_SEVERAL_TRIES", "Still in combat after several tries, so travel is paused.") -- chat line, inserted as %s before Press the Next zone key | no limit | guild recruiting zone tour travel
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GAME_KEPT_REFUSING_TRAVEL_SO", "The game kept refusing travel, so travel is paused.") -- chat line, inserted as %s before Press the Next zone key | no limit | guild recruiting zone tour travel
ZO_CreateStringId("FURYSGUILDTOOLSET_PRESS_THE_NEXT_ZONE_KEY_WHEN", "%s Press the Next zone key when you're ready to try again.") -- chat line | no limit | guild recruiting zone tour travel, Next zone is a key binding name
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_RE_IN_COMBAT_TRAVEL_WAITS", "You're in combat. Travel waits until it clears...") -- chat line | no limit | guild recruiting zone tour travel
ZO_CreateStringId("FURYSGUILDTOOLSET_COULDN_T_TRAVEL_THE_GAME_SAYS", "Couldn't travel: the game says you're in combat. Waiting until it clears...") -- chat line | no limit | guild recruiting zone tour travel
ZO_CreateStringId("FURYSGUILDTOOLSET_COULDN_T_TRAVEL_THE_GAME_REFUSED", "Couldn't travel: the game refused twice for the same reason, so it's something on your side for a moment. Trying again in a few seconds...") -- chat line | no limit | guild recruiting zone tour travel
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_TRAVEL_DIDN_T_START", "the travel didn't start") -- fragment: fallback reason in Couldnt travel to %s: %s | chat | travel to guild trader
ZO_CreateStringId("FURYSGUILDTOOLSET_COULDN_T_TRAVEL_TO", "Couldn't travel to %s: %s.") -- chat line: trader name, reason | no limit | travel to guild trader
ZO_CreateStringId("FURYSGUILDTOOLSET_TRAVEL_DIDN_T_WORK_AFTER_TRIES", "Travel didn't work after %d tries.") -- chat line | no limit | guild recruiting zone tour travel
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_TOUR_STOPPED_START_IT_AGAIN", " Zone tour stopped. Start it again to keep going.") -- fragment: chat line, joined as previous sentence .. X | no limit | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_COULDN_T_TRAVEL_TO_ANYONE_IN", "Couldn't travel to anyone in %s.") -- chat line | no limit | guild recruiting zone tour travel
ZO_CreateStringId("FURYSGUILDTOOLSET_NOBODY_ELSE_TO_TRY_IN_TRYING", "Nobody else to try in %s. Trying the next zone.") -- chat line | no limit | guild recruiting zone tour travel
ZO_CreateStringId("FURYSGUILDTOOLSET_THAT_PUT_YOU_IN_NOT_THE", "That put you in %s, not the open zone.") -- chat line | no limit | guild recruiting zone tour travel
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_INVITE", "Your rank in %s can't invite.") -- chat line | no limit | guild recruiting guild invite permission
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_ALREADY_IN", "%s is already in %s.") -- chat line | no limit | guild recruiting guild invite, player then guild
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITED_TO", "Invited %s to %s.") -- chat line | no limit | guild recruiting guild invite, player then guild
ZO_CreateStringId("FURYSGUILDTOOLSET_WHISPERED", "%s whispered \"%s\".") -- chat line | no limit | guild recruiting whisper leads, player then text
ZO_CreateStringId("FURYSGUILDTOOLSET_LEAD_WHISPERED", "Lead: %s whispered \"%s\". %s") -- chat line | no limit | guild recruiting whisper leads, last %s is a clickable invite link
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITE_TO", "Invite to ") -- fragment: clickable chat link, joined as X .. guild name | short | guild recruiting guild invite
ZO_CreateStringId("FURYSGUILDTOOLSET_JOINED_MEMBERS_OPEN", "%s joined %s. %d/%d members, %d open.") -- chat line | no limit | guild recruiting new member joined, guild size
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_IS_FULL", " |cFF6B86The guild is full.|r") -- fragment: appended to joined chat line | no limit | guild recruiting guild size
ZO_CreateStringId("FURYSGUILDTOOLSET_NEARLY_FULL", " |cFF6B86Nearly full.|r") -- fragment: appended to joined chat line | no limit | guild recruiting guild size
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_TRADER_HIRED_THIS_WEEK", " |cFFC857No trader hired this week.|r") -- fragment: appended to joined chat line | no limit | guild trader hiring
ZO_CreateStringId("FURYSGUILDTOOLSET_JOINED_4", "%s joined %s. %s") -- chat line | no limit | guild recruiting new member joined, last %s is a clickable link
ZO_CreateStringId("FURYSGUILDTOOLSET_SAY_WELCOME", "Say welcome") -- clickable chat link text | short, ~20 chars | guild recruiting welcome message
ZO_CreateStringId("FURYSGUILDTOOLSET_WELCOME_FOR_IS_IN_THE_CHAT", "Welcome for %s is in the %s chat box. Press Enter to post it.") -- chat line | no limit | guild recruiting welcome message, player then guild
ZO_CreateStringId("FURYSGUILDTOOLSET_WELCOME_MAIL_SENT_TO", "Welcome mail sent to %s (%s).") -- chat line | no limit | guild recruiting welcome mail, player then guild
ZO_CreateStringId("FURYSGUILDTOOLSET_WELCOME_MAIL_TO_FAILED", "Welcome mail to %s failed: %s. %s") -- chat line | no limit | guild recruiting welcome mail, player, reason, clickable link
ZO_CreateStringId("FURYSGUILDTOOLSET_WRITE_IT", "Write it") -- clickable chat link text | short, ~15 chars | guild recruiting welcome mail
ZO_CreateStringId("FURYSGUILDTOOLSET_JOINED_5", "%s joined %s%s. %s") -- chat line | no limit | guild recruiting new member joined, 3rd %s is the while offline fragment, last a link
ZO_CreateStringId("FURYSGUILDTOOLSET_WHILE_OFFLINE", " while offline") -- fragment: inserted right after guild name in joined chat line | short | guild recruiting new member
ZO_CreateStringId("FURYSGUILDTOOLSET_WRITE_WELCOME_MAIL", "Write welcome mail") -- clickable chat link text and right-click menu entry | ~25 chars | guild recruiting welcome mail
ZO_CreateStringId("FURYSGUILDTOOLSET_WELCOMES_ARE_OFF_FOR_SO_THERE", "Welcomes are off for %s, so there's no welcome mail to write.") -- chat line | no limit | guild recruiting welcome mail
ZO_CreateStringId("FURYSGUILDTOOLSET_SCOREBOARD_S_JOIN_COUNTS_FOR_YOUR", "Scoreboard: %s's join counts for your ad in %s (%s).") -- chat line | no limit | guild recruiting scoreboard (stats of which ads bring members)
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_MATCH", "zone match") -- fragment: how a join was credited, inside chat line and list cell | short | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_BY_TIME", "by time") -- fragment: how a join was credited, inside chat line and list cell | short | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_MATCH_2", " zone match") -- fragment: joined as count .. X in a list cell | ~190 px column | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_BY_TIME_2", " by time") -- fragment: joined as count .. X in a list cell | ~190 px column | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_JOINS", "Joins:") -- first line of a row tooltip, list of new members follows | no limit | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_MATCH_YOU_POSTED_THE_AD", "Zone match: you posted the ad in the zone they were in when they joined. By time: you invited them or accepted their application, and this was your last post before they first whispered you or you invited them (for an application, before you accepted it).") -- column header tooltip | long, wraps | guild recruiting scoreboard crediting rules
ZO_CreateStringId("FURYSGUILDTOOLSET_SCOREBOARD_LAST_DAYS_AD_FROM_YOUR", "Scoreboard, last %d days: %d ad %s, %d %s from your ads, %d other %s.  Best first.") -- summary line above list, %s are post/posts and join/joins words | one line, wraps | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_AD_2", "|cA08CFFAd %d|r") -- list cell, Kind column | ~130 px column | guild recruiting scoreboard saved ads
ZO_CreateStringId("FURYSGUILDTOOLSET_OLD_WORDING", "|c8A86B0Old wording|r") -- list cell, Kind column | ~130 px column | guild recruiting scoreboard, ad text no longer saved
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_USE", "|c5EE6A0in use|r") -- list cell, state of a saved ad | short | guild recruiting scoreboard saved ads
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVED", "saved") -- list cell, state of a saved ad | short | guild recruiting scoreboard saved ads
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_SAVED_ANY_MORE", "|c8A86B0not saved any more|r") -- list cell, state of a saved ad | short | guild recruiting scoreboard saved ads
ZO_CreateStringId("FURYSGUILDTOOLSET_NEVER", "never") -- list cell, Last posted column | ~120 px column | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_THIS_WORDING_ISN_T_SAVED_ANY", "\n\nThis wording isn't saved any more: you changed or removed it.") -- fragment: appended to ad text in a row tooltip | no limit | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_USE_2", "In use") -- right-click menu entry | ~25 chars | guild recruiting saved zone ads
ZO_CreateStringId("FURYSGUILDTOOLSET_USE_THIS_AD", "Use this ad") -- right-click menu entry | ~25 chars | guild recruiting saved zone ads
ZO_CreateStringId("FURYSGUILDTOOLSET_EDIT_SAVED_ADS", "Edit saved ads") -- right-click menu entry | ~30 chars | guild recruiting saved zone ads
ZO_CreateStringId("FURYSGUILDTOOLSET_UNKNOWN_ZONE", "Unknown zone") -- list cell, Ad or zone column | ~270 px column | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_SKIPPED_IN_THE_TOUR", "|c8A86B0skipped in the tour|r") -- list cell, state of a zone | ~120 px column | guild recruiting scoreboard zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_THE_TOUR", "in the tour") -- list cell, state of a zone | ~120 px column | guild recruiting scoreboard zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_TRAVEL_HERE", "Travel here") -- right-click menu entry | ~25 chars | guild recruiting zone tour travel
ZO_CreateStringId("FURYSGUILDTOOLSET_INCLUDE_IN_THE_TOUR", "Include in the tour") -- right-click menu entry | ~25 chars | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_SKIP_IN_THE_TOUR", "Skip in the tour") -- right-click menu entry | ~25 chars | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEAR_THE_SCOREBOARD", "Clear the scoreboard") -- confirm dialog title | one line, ~30 chars | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_FORGET_EVERY_AD_POST_AND_JOIN", "Forget every ad post and join the scoreboard has counted? Your saved ads stay.") -- confirm dialog text | wraps | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_SCOREBOARD_CLEARED", "Scoreboard cleared.") -- chat line | no limit | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_RECRUIT_2", "Recruit (%d)") -- tab or menu label with count of waiting items | tight, ~16 chars | guild recruiting (guess)
ZO_CreateStringId("FURYSGUILDTOOLSET_RECRUITING_IS_TURNED_OFF_CLICK_SET", "Recruiting is turned off. Click Set up below, or turn it on in /fgtsettings under Recruiting.") -- info text in the Recruit window | wraps | guild recruiting setup
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_AREN_T_IN_A_GUILD", "You aren't in a guild.") -- info line in the Recruit window | wraps | guild recruiting
ZO_CreateStringId("FURYSGUILDTOOLSET_RECRUITING_FOR_MEMBERS_OPEN", "Recruiting for %s: %d/%d members, %d open") -- summary line in Recruit window, joined with other parts | one line, wraps | guild recruiting guild size
ZO_CreateStringId("FURYSGUILDTOOLSET_PENDING_2", "%d pending %s") -- piece of summary line, %s is application/applications word | short | guild recruiting guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_TRADER_THIS_WEEK", "|cFFC857no trader this week|r") -- piece of summary line | short | guild trader hiring
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONES_READY_OF", "  Zones ready: %d of %d.%s") -- piece of summary line, last %s is the Tour on fragment | one line | guild recruiting zone cooldowns
ZO_CreateStringId("FURYSGUILDTOOLSET_TOUR_ON_2", "  |c5EE6A0Tour on.|r") -- fragment: appended to Zones ready line | short | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_KIND", "Kind") -- column header in a list | tight, 130 px | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_A_SAVED_AD_AN_OLDER_WORDING", "A saved ad, an older wording you no longer have saved, or a zone.") -- column header tooltip | wraps | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_AD_OR_ZONE", "Ad or zone") -- column header in a list | 270 px | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_POSTS", "Posts") -- column header in a list | very tight, 64 px, ~8 chars | guild recruiting scoreboard ad posts
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_MANY_TIMES_YOU_POSTED_IT", "How many times you posted it, over the scoreboard days.") -- column header tooltip | wraps | guild recruiting scoreboard ad posts
ZO_CreateStringId("FURYSGUILDTOOLSET_JOINS_2", "Joins") -- column header in a list | very tight, 60 to 64 px, ~8 chars | guild recruiting new members
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_MEMBERS_IT_BROUGHT_IN_OVER", "New members it brought in, over the scoreboard days. Hover over a row to see who.") -- column header tooltip | wraps | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_CREDITED", "How credited") -- column header in a list | 190 px | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_POSTS_PER_JOIN", "Posts per join") -- column header in a list | tight, 120 px, ~16 chars | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_MANY_POSTS_IT_TOOK_FOR", "How many posts it took for each new member. Lower is better.") -- column header tooltip | wraps | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_LAST_POSTED", "Last posted") -- column header in a list | tight, 120 px, ~16 chars | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_TYPE_2", "Type") -- column header in a list | 140 px | guild recruiting zones list
ZO_CreateStringId("FURYSGUILDTOOLSET_A_WHISPER_LEAD_A_WELCOME_MAIL", "A whisper lead, a welcome mail to write, a zone in the tour, or a zone the tour can't reach.") -- column header tooltip | wraps | guild recruiting zones list
ZO_CreateStringId("FURYSGUILDTOOLSET_NAME", "Name") -- column header in a list | 230 px | guild recruiting zones list
ZO_CreateStringId("FURYSGUILDTOOLSET_WHO_OR_WHICH_ZONE", "Who, or which zone.") -- column header tooltip | wraps | guild recruiting zones list
ZO_CreateStringId("FURYSGUILDTOOLSET_READY_ON_COOLDOWN_SKIPPED_A_LEAD", "Ready, on cooldown, skipped; a lead waiting; a mail to write.") -- column header tooltip (State column) | wraps | guild recruiting zones list
ZO_CreateStringId("FURYSGUILDTOOLSET_READY_IN", "Ready in") -- column header in a list | tight, 90 px, ~11 chars | guild recruiting zone ad cooldown
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_LONG_UNTIL_THE_ZONE_IS", "How long until the zone is ready for your ad again.") -- column header tooltip | wraps | guild recruiting zone ad cooldown
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_LONG_AGO_THE_WHISPER_THE", "How long ago: the whisper, the join, or your last ad in the zone.") -- column header tooltip (Last column) | wraps | guild recruiting zones list
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_MEMBERS_FROM_YOUR_ADS_IN", "New members from your ads in this zone (with the scoreboard on).") -- column header tooltip (Joins column) | wraps | guild recruiting zones list
ZO_CreateStringId("FURYSGUILDTOOLSET_LEAD", "|c5CC2FFLead|r") -- list cell, Type column; lead = player who whispered a keyword | 140 px | guild recruiting whisper leads
ZO_CreateStringId("FURYSGUILDTOOLSET_WAITING", "waiting") -- list cell, State column | 120 px | guild recruiting whisper leads
ZO_CreateStringId("FURYSGUILDTOOLSET_WHISPERED_2", "whispered \"") -- fragment: list cell, joined as X .. whispered text .. closing quote | wraps | guild recruiting whisper leads
ZO_CreateStringId("FURYSGUILDTOOLSET_SOMEONE_WHISPERED_ONE_OF_YOUR_KEYWORDS", "Someone whispered one of your keywords:\n") -- row tooltip, whispered text follows | no limit | guild recruiting whisper leads
ZO_CreateStringId("FURYSGUILDTOOLSET_DISMISS", "Dismiss") -- right-click menu entry | ~25 chars | guild recruiting whisper leads, welcome mails
ZO_CreateStringId("FURYSGUILDTOOLSET_WELCOME_MAIL", "|cA08CFFWelcome mail|r") -- list cell, Type column | 140 px | guild recruiting welcome mail
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_WRITE", "to write") -- list cell, State column | 120 px | guild recruiting welcome mail
ZO_CreateStringId("FURYSGUILDTOOLSET_THEY_JOINED_WHILE_OFFLINE_WRITE_THEM", "They joined while offline. Write them a welcome mail.") -- row tooltip | no limit | guild recruiting welcome mail
ZO_CreateStringId("FURYSGUILDTOOLSET_SKIPPED", "|c8A86B0skipped|r") -- list cell, State column | 120 px | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_ON_COOLDOWN", "on cooldown") -- list cell, State column | 120 px | guild recruiting zone ad cooldown
ZO_CreateStringId("FURYSGUILDTOOLSET_READY_2", "|c5EE6A0ready|r") -- list cell, State column | 120 px | guild recruiting zone ad cooldown
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_ARE_HERE", " |c5CC2FF(you are here)|r") -- fragment: appended to zone name in list cell | short | guild recruiting zones list
ZO_CreateStringId("FURYSGUILDTOOLSET_PUT_THE_AD_IN_CHAT", "Put the ad in chat") -- right-click menu entry | ~30 chars | guild recruiting zone ads
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEAR_COOLDOWN", "Clear cooldown") -- right-click menu entry | ~25 chars | guild recruiting zone ad cooldown
ZO_CreateStringId("FURYSGUILDTOOLSET_RESET_ALL_ZONE_TIMERS", "Reset all zone timers") -- right-click menu entry | ~30 chars | guild recruiting zone ad cooldown
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEARS_THE_COOLDOWN_ON_EVERY_ZONE", "Clears the cooldown on every zone. Asks first.") -- menu entry tooltip | wraps | guild recruiting zone ad cooldown
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_IN_THE_TOUR", "|c8A86B0Not in the tour|r") -- list cell, Type column | 140 px | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_LEFT_OUT_2", "|c8A86B0left out|r") -- list cell, State column | 120 px | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_TOUR_CAN_ONLY_GO_WHERE", "The tour can only go where the game lets you jump to a player.") -- row tooltip | no limit | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_SCOREBOARD", "Scoreboard") -- view picker choice in window footer | ~20 chars | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONES_2", "Zones") -- view picker choice in window footer | ~20 chars | guild recruiting zones list
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONES_ZONE_ADS_THE_TOUR_WHISPER", "Zones: zone ads, the tour, whisper leads and welcome mails. Scoreboard: which zones and ads bring in new members. Applications: the log of guild applications, with accept and decline on right-click.") -- tooltip of the view picker | wraps | guild recruiting window views
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_GAME_S_GUILD_INVITE", "Opens the game's guild invite box for %s. Type an @account or character name and click OK.") -- button tooltip | wraps | guild recruiting guild invite
ZO_CreateStringId("FURYSGUILDTOOLSET_SWITCH_AD", "Switch ad") -- footer button (LibFury, font shrinks) | tight, shares footer with 4 to 5 buttons | guild recruiting saved zone ads
ZO_CreateStringId("FURYSGUILDTOOLSET_PUTS_THE_NEXT_SAVED_AD_IN", "Puts the next saved ad in use (you can save up to five in /fgtsettings under Recruiting). Right-click an ad above to pick one.") -- button tooltip | wraps | guild recruiting saved zone ads
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEAR_SCOREBOARD", "Clear scoreboard") -- footer button (LibFury, font shrinks) | tight, shares footer | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_FORGETS_EVERY_AD_POST_AND_JOIN", "Forgets every ad post and join counted so far. Asks first.") -- button tooltip | wraps | guild recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEAR_LEADS", "Clear leads") -- footer button (LibFury, font shrinks) | tight, shares footer | guild recruiting whisper leads
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVES_EVERY_LEAD_FROM_THE_LIST", "Removes every lead from the list.") -- button tooltip | wraps | guild recruiting whisper leads
ZO_CreateStringId("FURYSGUILDTOOLSET_STOP_TOUR", "Stop tour") -- footer button (LibFury, font shrinks) | tight, shares footer | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_START_TOUR", "Start tour") -- footer button (LibFury, font shrinks) | tight, shares footer | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_TOUR_THE_AD_GOES_IN", "Zone tour: the ad goes in the chat box, and each time you press Enter to post it you travel to the next ready zone. Click again to stop.") -- button tooltip | wraps | guild recruiting zone tour
ZO_CreateStringId("FURYSGUILDTOOLSET_PUT_AD_IN_CHAT", "Put ad in chat") -- footer button (LibFury, font shrinks) | tight, shares footer | guild recruiting zone ads
ZO_CreateStringId("FURYSGUILDTOOLSET_PUTS_YOUR_ZONE_AD_IN_THE", "Puts your zone ad in the chat box. You press Enter to post it. Asks first if this zone is still on cooldown.") -- button tooltip | wraps | guild recruiting zone ads
ZO_CreateStringId("FURYSGUILDTOOLSET_NEXT_ZONE", "Next zone") -- footer button (LibFury, font shrinks), also key binding name | tight | guild recruiting zone tour travel
ZO_CreateStringId("FURYSGUILDTOOLSET_TRAVELS_ONCE_TO_THE_NEXT_READY", "Travels once to the next ready zone through a guildmate, friend or house of yours.") -- button tooltip | wraps | guild recruiting zone tour travel
ZO_CreateStringId("FURYSGUILDTOOLSET_RESET_ZONE_TIMERS", "Reset zone timers") -- footer button and confirm dialog title | tight, font shrinks | guild recruiting zone ad cooldown
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEARS_THE_COOLDOWN_ON_EVERY_ZONE_2", "Clears the cooldown on every zone so the tour can visit them all again right away. Asks first.") -- button tooltip | wraps | guild recruiting zone ad cooldown
ZO_CreateStringId("FURYSGUILDTOOLSET_AD_IS_IN_USE_CLICK_TO_2", "Ad %d is in use. Click to use the next saved ad instead.") -- button tooltip | wraps | guild recruiting saved zone ads
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_ZONES_ARE_ON_COOLDOWN", "No zones are on cooldown.") -- chat line | no limit | guild recruiting zone ad cooldown
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEAR_THE_COOLDOWN_ON_ZONE_THE", "Clear the cooldown on %d zone%s? The tour can then post in every zone again right away.") -- confirm dialog text, %s is English plural s (empty in German) | wraps | guild recruiting zone ad cooldown
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_TIMERS_RESET_EVERY_ZONE_IS", "Zone timers reset. Every zone is ready for your ad.") -- chat line | no limit | guild recruiting zone ad cooldown
ZO_CreateStringId("FURYSGUILDTOOLSET_RECRUITING_ZONE_AD_COOLDOWNS_THE_ZONE", "Recruiting: zone ad cooldowns, the zone tour, whisper leads and welcome mails waiting to be written.") -- tooltip of the Recruit tab or button | wraps | guild recruiting
ZO_CreateStringId("FURYSGUILDTOOLSET_HELPS_YOU_ADVERTISE_IN_ZONE_CHAT", "Helps you advertise in zone chat: which zones are ready for an ad, a tour from zone to zone, and people who whispered you about joining.") -- intro text when the list is empty | wraps | guild recruiting
ZO_CreateStringId("FURYSGUILDTOOLSET_AN_AD_IS_PUT_IN_YOUR", "An ad is put in your chat box and waits for your Enter. Nothing is posted by itself.") -- intro text when the list is empty | wraps | guild recruiting
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVE_UP_TO_FIVE_ADS_AND", "Save up to five ads and switch between them (by hand or after every post), and turn on the scoreboard to see which zones and ads bring in new members.") -- intro text when the list is empty | wraps | guild recruiting
ZO_CreateStringId("FURYSGUILDTOOLSET_WELCOME_MESSAGES_WELCOME_MAILS_AND_WHISPER", "Welcome messages, welcome mails and whisper leads are turned on separately on the Recruiting settings page.") -- intro text when the list is empty | wraps | guild recruiting
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_WHISPER_LEADS_OR_WELCOME_MAILS", "No whisper leads or welcome mails are waiting.") -- empty list text | wraps | guild recruiting
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_FIRST_GUILD", "Your first guild") -- dropdown choice in settings | ~30 chars | guild recruiting which guild to recruit for
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYTHING_HERE_STARTS_TURNED_OFF_CHAT", "Everything here starts turned off. Chat is never sent for you: ads and welcomes go into the chat box and you press Enter. Nobody is invited until you click Invite.") -- settings description at top of Recruiting page | long, wraps | recruiting (zone ads, tour)
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTO_RECRUIT", "Auto recruit") -- settings header | one line, ~40 chars | recruiting (zone ads, tour)
ZO_CreateStringId("FURYSGUILDTOOLSET_TURN_ON_AUTO_RECRUIT_ZONE_ADS", "Turn on Auto recruit (zone ads and the zone tour)") -- settings checkbox label | ~45 chars, wraps | recruiting (zone ads, tour)
ZO_CreateStringId("FURYSGUILDTOOLSET_ADDS_ZONE_COOLDOWNS_AND_THE_ZONE", "Adds zone cooldowns and the zone tour to the Recruit tab (/fgt recruit), plus keybinds to put the ad in chat, start or stop the tour, and travel to the next ready zone.") -- settings tooltip | long, wraps | recruiting (zone ads, tour)
ZO_CreateStringId("FURYSGUILDTOOLSET_RECRUIT_FOR", "Recruit for") -- settings dropdown label (pick a guild) | ~45 chars | recruiting (zone ads, tour)
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_YOUR_ZONE_AD_WHISPER", "The guild your zone ad, whisper leads and the Recruit tab are for.") -- settings tooltip | long, wraps | recruiting (zone ads, tour)
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVE_UP_TO_FIVE_ZONE_ADS", "Save up to five zone ads for the guild picked above and pick the one to use, or let the addon switch to the next one by itself. {guild} becomes the guild's name. ESO cuts chat at 350 characters. Empty ads are skipped.") -- settings description | long, wraps | recruiting (zone ads, tour) saved ad texts
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_AD_1", "Zone ad 1") -- settings editbox label (multiline) | ~45 chars | recruiting (zone ads, tour) saved ad texts
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVED_AD_1_FOR_THE_GUILD", "Saved ad 1 for the guild picked above. Since this addon had one ad, this is the ad you wrote before.") -- settings tooltip | long, wraps | recruiting (zone ads, tour) saved ad texts
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_AD_2", "Zone ad 2") -- settings editbox label (multiline) | ~45 chars | recruiting (zone ads, tour) saved ad texts
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVED_AD_2_FOR_THE_GUILD", "Saved ad 2 for the guild picked above.") -- settings tooltip | long, wraps | recruiting (zone ads, tour) saved ad texts
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_AD_3", "Zone ad 3") -- settings editbox label (multiline) | ~45 chars | recruiting (zone ads, tour) saved ad texts
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVED_AD_3_FOR_THE_GUILD", "Saved ad 3 for the guild picked above.") -- settings tooltip | long, wraps | recruiting (zone ads, tour) saved ad texts
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_AD_4", "Zone ad 4") -- settings editbox label (multiline) | ~45 chars | recruiting (zone ads, tour) saved ad texts
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVED_AD_4_FOR_THE_GUILD", "Saved ad 4 for the guild picked above.") -- settings tooltip | long, wraps | recruiting (zone ads, tour) saved ad texts
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_AD_5", "Zone ad 5") -- settings editbox label (multiline) | ~45 chars | recruiting (zone ads, tour) saved ad texts
ZO_CreateStringId("FURYSGUILDTOOLSET_SAVED_AD_5_FOR_THE_GUILD", "Saved ad 5 for the guild picked above.") -- settings tooltip | long, wraps | recruiting (zone ads, tour) saved ad texts
ZO_CreateStringId("FURYSGUILDTOOLSET_AD_IN_USE", "Ad in use") -- settings dropdown label | ~45 chars | recruiting (zone ads, tour) saved ad texts
ZO_CreateStringId("FURYSGUILDTOOLSET_AD_1", "Ad 1") -- settings dropdown choice | ~20 chars | recruiting (zone ads, tour) saved ad texts
ZO_CreateStringId("FURYSGUILDTOOLSET_AD_2_2", "Ad 2") -- settings dropdown choice | ~20 chars | recruiting (zone ads, tour) saved ad texts
ZO_CreateStringId("FURYSGUILDTOOLSET_AD_3", "Ad 3") -- settings dropdown choice | ~20 chars | recruiting (zone ads, tour) saved ad texts
ZO_CreateStringId("FURYSGUILDTOOLSET_AD_4", "Ad 4") -- settings dropdown choice | ~20 chars | recruiting (zone ads, tour) saved ad texts
ZO_CreateStringId("FURYSGUILDTOOLSET_AD_5", "Ad 5") -- settings dropdown choice | ~20 chars | recruiting (zone ads, tour) saved ad texts
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_SAVED_AD_THAT_GOES_IN", "The saved ad that goes in the chat box. If it is empty, the first saved ad is used. The Switch ad button on the Recruit tab and the \"switch to the next saved ad\" keybind change it too.") -- settings tooltip | long, wraps | recruiting (zone ads, tour) saved ad texts
ZO_CreateStringId("FURYSGUILDTOOLSET_SWITCH_ADS_BY_THEMSELVES", "Switch ads by themselves") -- settings dropdown label | ~45 chars | recruiting (zone ads, tour) ad rotation
ZO_CreateStringId("FURYSGUILDTOOLSET_OFF_ALWAYS_THE_AD_IN_USE", "Off: always the ad in use") -- settings dropdown choice | ~30 chars | recruiting (zone ads, tour) ad rotation
ZO_CreateStringId("FURYSGUILDTOOLSET_NEXT_AD_AFTER_EVERY_POST", "Next ad after every post") -- settings dropdown choice | ~30 chars | recruiting (zone ads, tour) ad rotation
ZO_CreateStringId("FURYSGUILDTOOLSET_NEXT_AD_EACH_TIME_YOU_START", "Next ad each time you start the tour") -- settings dropdown choice | ~30 chars | recruiting (zone ads, tour) ad rotation
ZO_CreateStringId("FURYSGUILDTOOLSET_ROTATES_THROUGH_YOUR_SAVED_ADS_SO", "Rotates through your saved ads so zone chat doesn't see the same words every time. Off: the ad in use stays until you change it.") -- settings tooltip | long, wraps | recruiting (zone ads, tour) ad rotation
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_COOLDOWN_MINUTES", "Zone cooldown (minutes)") -- settings slider label | ~45 chars | recruiting (zone ads, tour)
ZO_CreateStringId("FURYSGUILDTOOLSET_AFTER_YOU_POST_THE_AD_IN", "After you post the ad in a zone, wait this long before posting there again. The tour leaves zones on cooldown out. The time counts from each post, so if a whole tour takes longer than this, the first zones are ready again by the end.") -- settings tooltip | long, wraps | recruiting (zone ads, tour)
ZO_CreateStringId("FURYSGUILDTOOLSET_TRAVEL_THROUGH_FRIENDS_TOO", "Travel through friends too") -- settings checkbox label | ~45 chars, wraps | recruiting (zone ads, tour) travel to players
ZO_CreateStringId("FURYSGUILDTOOLSET_BESIDES_GUILDMATES_THE_TOUR_CAN_TRAVEL", "Besides guildmates, the tour can travel to friends in a zone.") -- settings tooltip | long, wraps | recruiting (zone ads, tour) travel to players
ZO_CreateStringId("FURYSGUILDTOOLSET_STATUS_BAR", "Status bar") -- settings dropdown label | ~45 chars | recruiting on-screen status bar (HUD)
ZO_CreateStringId("FURYSGUILDTOOLSET_WHILE_THE_ZONE_TOUR_RUNS", "While the zone tour runs") -- settings dropdown choice | ~30 chars | recruiting on-screen status bar (HUD)
ZO_CreateStringId("FURYSGUILDTOOLSET_ALWAYS", "Always") -- settings dropdown choice | ~30 chars | recruiting on-screen status bar (HUD)
ZO_CreateStringId("FURYSGUILDTOOLSET_A_SMALL_BAR_ON_SCREEN_WITH", "A small bar on screen with zones posted out of the total (x/y), pending guild applications and whether whisper leads are listening. Drag it to move it. It hides in menus like the rest of the HUD.") -- settings tooltip | long, wraps | recruiting on-screen status bar (HUD)
ZO_CreateStringId("FURYSGUILDTOOLSET_RESET_BAR_POSITION", "Reset bar position") -- settings button, half width | tight, ~14-18 chars, cut off not shrunk | recruiting on-screen status bar (HUD)
ZO_CreateStringId("FURYSGUILDTOOLSET_MOVES_THE_STATUS_BAR_BACK_TO", "Moves the status bar back to the top middle of the screen.") -- settings tooltip | long, wraps | recruiting on-screen status bar (HUD)
ZO_CreateStringId("FURYSGUILDTOOLSET_TRAVEL_TO_MY_HOUSES_WHEN_NOBODY", "Travel to my houses when nobody is there") -- settings checkbox label | ~45 chars, wraps | recruiting (zone ads, tour) travel to player houses
ZO_CreateStringId("FURYSGUILDTOOLSET_IF_NO_GUILDMATE_OR_FRIEND_IS", "If no guildmate or friend is in a zone, the tour travels to a house you own there (you arrive outside).") -- settings tooltip | long, wraps | recruiting (zone ads, tour) travel to player houses
ZO_CreateStringId("FURYSGUILDTOOLSET_RECRUIT_SCOREBOARD", "Recruit scoreboard") -- settings header | one line, ~40 chars | recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_TURN_ON_THE_RECRUIT_SCOREBOARD", "Turn on the recruit scoreboard") -- settings checkbox label | ~45 chars, wraps | recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_COUNTS_YOUR_AD_POSTS_AND_WHICH", "Counts your ad posts, and which of them bring in new members of the guild you recruit for, by zone and by ad. A join counts for your ad when you posted it in the zone the new member is in (zone match), or when you invited or accepted them and it was your last post before they first whispered you or you invited them (by time), within the minutes below. See it with View: Scoreboard on the Recruit tab.") -- settings tooltip | long, wraps | recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_A_JOIN_COUNTS_FOR_AN_AD", "A join counts for an ad posted up to (minutes) before") -- settings slider label | ~45 chars, wraps | recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_LONG_AFTER_AN_AD_POST", "How long after an ad post a new member still counts for that ad.") -- settings tooltip | long, wraps | recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_SCOREBOARD_COVERS_THE_LAST_DAYS", "Scoreboard covers the last (days)") -- settings slider label | ~45 chars | recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_SCOREBOARD_ADDS_UP_THIS_MANY", "The scoreboard adds up this many days. Posts and joins are kept for 90 days.") -- settings tooltip | long, wraps | recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITES_2", "Invites") -- settings header | one line, ~40 chars | recruiting (guild invites)
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITE_FROM_PLAYER_NAMES_IN_CHAT", "Invite from player names in chat") -- settings checkbox label | ~45 chars, wraps | recruiting (invite via chat name right-click menu)
ZO_CreateStringId("FURYSGUILDTOOLSET_RIGHT_CLICK_A_PLAYER_S_NAME", "Right-click a player's name in chat for \"Invite to (guild)\", for each guild where your rank can invite.") -- settings tooltip | long, wraps | recruiting (invite via chat name right-click menu)
ZO_CreateStringId("FURYSGUILDTOOLSET_WHISPER_LEADS", "Whisper leads") -- settings checkbox label | ~45 chars | recruiting whisper leads
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN_SOMEONE_WHO_ISN_T_IN", "When someone who isn't in the guild you recruit for whispers one of the keywords below, you get a chat line with an Invite link and a row on the Recruit tab. Nobody is invited until you click, unless you tick the option below.") -- settings tooltip | long, wraps | recruiting whisper leads
ZO_CreateStringId("FURYSGUILDTOOLSET_INVITE_AUTOMATICALLY", "Invite automatically") -- settings checkbox label | ~45 chars | recruiting whisper leads
ZO_CreateStringId("FURYSGUILDTOOLSET_A_KEYWORD_WHISPER_SENDS_THE_GUILD", "A keyword whisper sends the guild invite right away, without a click, and a chat line says who was invited. Each person gets one invite; whispering again within 10 minutes doesn't send another.") -- settings tooltip | long, wraps | recruiting whisper leads
ZO_CreateStringId("FURYSGUILDTOOLSET_LEAD_KEYWORDS", "Lead keywords") -- settings editbox label | ~45 chars | recruiting whisper leads
ZO_CreateStringId("FURYSGUILDTOOLSET_SEPARATED_BY_COMMAS_WHOLE_WORDS_ONLY", "Separated by commas. Whole words only, upper or lower case. A keyword like + counts only when it's the whole whisper.") -- settings tooltip | long, wraps | recruiting whisper leads
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_MEMBERS", "New members") -- settings header | one line, ~40 chars | recruiting (welcome new members)
ZO_CreateStringId("FURYSGUILDTOOLSET_JOIN_NOTICES", "Join notices") -- settings checkbox label | ~45 chars | recruiting (chat notice when someone joins)
ZO_CreateStringId("FURYSGUILDTOOLSET_A_CHAT_LINE_WHEN_SOMEONE_JOINS", "A chat line when someone joins the guild you recruit for, or a guild you turned welcomes on for (if your rank there can invite), with the member count and open slots. Your other guilds get nothing.\n\nA plain join is a minor chat line; it is important when it says the guild is nearly full or has no trader.") -- settings tooltip | long, wraps | recruiting (chat notice when someone joins)
ZO_CreateStringId("FURYSGUILDTOOLSET_WARN_WHEN_OPEN_SLOTS_ARE_AT", "Warn when open slots are at or below") -- settings slider label, value shown on the slider | ~45 chars, wraps | recruiting (guild nearly full, 500 slots)
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_JOIN_NOTICE_SAYS_THE_GUILD", "The join notice says the guild is nearly full. 0 = never.") -- settings tooltip | long, wraps | recruiting (guild nearly full, 500 slots)
ZO_CreateStringId("FURYSGUILDTOOLSET_SAY_WHEN_THE_GUILD_HAS_NO", "Say when the guild has no trader") -- settings checkbox label | ~45 chars, wraps | recruiting (guild trader hired this week)
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_JOIN_NOTICE_ALSO_SAYS_WHEN", "The join notice also says when the guild hasn't hired a trader this week.") -- settings tooltip | long, wraps | recruiting (guild trader hired this week)
ZO_CreateStringId("FURYSGUILDTOOLSET_WELCOME", "Welcome") -- settings dropdown label: who gets welcomed (verb) | ~45 chars | recruiting (welcome new members)
ZO_CreateStringId("FURYSGUILDTOOLSET_PEOPLE_I_INVITED_OR_ACCEPTED", "People I invited or accepted") -- settings dropdown choice | ~30 chars | recruiting (welcome new members)
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYONE_WHO_JOINS", "Everyone who joins") -- settings dropdown choice | ~30 chars | recruiting (welcome new members)
ZO_CreateStringId("FURYSGUILDTOOLSET_WHO_GETS_THE_WELCOME_MESSAGE_AND", "Who gets the welcome message and welcome mail below. With several officers online, \"People I invited or accepted\" keeps you from welcoming the same person twice.") -- settings tooltip | long, wraps | recruiting (welcome new members)
ZO_CreateStringId("FURYSGUILDTOOLSET_WELCOME_MESSAGE_IN_GUILD_CHAT", "Welcome message in guild chat") -- settings checkbox label | ~45 chars, wraps | recruiting (welcome new members) guild chat
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN_A_NEW_MEMBER_JOINS_WHILE", "When a new member joins while online, the welcome goes into that guild's chat box and you press Enter to post it. If you're typing, or the cooldown hasn't ended, you get a [Say welcome] link instead.") -- settings tooltip | long, wraps | recruiting (welcome new members) guild chat
ZO_CreateStringId("FURYSGUILDTOOLSET_EACH_GUILD_HAS_ITS_OWN_WELCOME", "Each guild has its own welcome message and mail. A guild only gets a welcome after you pick it below and tick \"Welcome new members in this guild\". Your other guilds get nothing.") -- settings description | long, wraps | recruiting (welcome new members)
ZO_CreateStringId("FURYSGUILDTOOLSET_WELCOME_SETTINGS_FOR", "Welcome settings for") -- settings dropdown label (pick a guild) | ~45 chars | recruiting (welcome new members)
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_A_GUILD_TO_SEE_AND", "Pick a guild to see and edit its own welcome. This only chooses what the boxes below show.") -- settings tooltip | long, wraps | recruiting (welcome new members)
ZO_CreateStringId("FURYSGUILDTOOLSET_WELCOME_NEW_MEMBERS_IN_THIS_GUILD", "Welcome new members in this guild") -- settings checkbox label | ~45 chars, wraps | recruiting (welcome new members)
ZO_CreateStringId("FURYSGUILDTOOLSET_TURNS_THE_WELCOME_MESSAGE_AND_WELCOME", "Turns the welcome message and welcome mail on for the guild picked above only, using that guild's own text below.") -- settings tooltip | long, wraps | recruiting (welcome new members)
ZO_CreateStringId("FURYSGUILDTOOLSET_WELCOME_MESSAGE", "Welcome message") -- settings editbox label (multiline) | ~45 chars | recruiting (welcome new members) guild chat
ZO_CreateStringId("FURYSGUILDTOOLSET_FOR_THE_GUILD_PICKED_ABOVE_ONLY", "For the guild picked above only. {new} = the new member's @name, {guild} = the guild's name. Leave it empty for no chat welcome in this guild.") -- settings tooltip | long, wraps | recruiting (welcome new members) guild chat
ZO_CreateStringId("FURYSGUILDTOOLSET_WELCOME_COOLDOWN_MINUTES", "Welcome cooldown (minutes)") -- settings slider label | ~45 chars | recruiting (welcome new members) guild chat
ZO_CreateStringId("FURYSGUILDTOOLSET_AFTER_A_WELCOME_THE_NEXT_ONE", "After a welcome, the next one in the same guild waits this long and comes as a link instead, so a burst of joins doesn't flood guild chat.") -- settings tooltip | long, wraps | recruiting (welcome new members) guild chat
ZO_CreateStringId("FURYSGUILDTOOLSET_WELCOME_MAIL_2", "Welcome mail") -- settings checkbox label | ~45 chars | recruiting (welcome new members) in-game mail
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN_A_NEW_MEMBER_JOINS_WHILE_2", "When a new member joins while offline, you get a [Write welcome mail] link and a row on the Recruit tab. The mail opens filled in for you to send.") -- settings tooltip | long, wraps | recruiting (welcome new members) in-game mail
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_NEW_MEMBERS_WHO_JOIN_WHILE", "Mail new members who join while online too") -- settings checkbox label | ~45 chars, wraps | recruiting (welcome new members) in-game mail
ZO_CreateStringId("FURYSGUILDTOOLSET_NORMALLY_ONLY_MEMBERS_WHO_JOINED_WHILE", "Normally only members who joined while offline get the welcome mail (online ones get the chat welcome). Tick this to mail everyone who joins, online or not.") -- settings tooltip | long, wraps | recruiting (welcome new members) in-game mail
ZO_CreateStringId("FURYSGUILDTOOLSET_SEND_THE_WELCOME_MAIL_AUTOMATICALLY", "Send the welcome mail automatically") -- settings checkbox label | ~45 chars, wraps | recruiting (welcome new members) in-game mail
ZO_CreateStringId("FURYSGUILDTOOLSET_SENDS_THE_WELCOME_MAIL_IN_THE", "Sends the welcome mail in the background instead of opening it (normal postage). Waits while you're in combat or busy. If sending fails, you get the link instead.") -- settings tooltip | long, wraps | recruiting (welcome new members) in-game mail
ZO_CreateStringId("FURYSGUILDTOOLSET_WELCOME_MAIL_SUBJECT", "Welcome mail subject") -- settings editbox label | ~45 chars | recruiting (welcome new members) in-game mail
ZO_CreateStringId("FURYSGUILDTOOLSET_FOR_THE_GUILD_PICKED_ABOVE_ONLY_2", "For the guild picked above only. {new} = their @name, {guild} = the guild's name.") -- settings tooltip | long, wraps | recruiting (welcome new members) in-game mail
ZO_CreateStringId("FURYSGUILDTOOLSET_WELCOME_MAIL_TEXT", "Welcome mail text") -- settings editbox label (multiline) | ~45 chars | recruiting (welcome new members) in-game mail
ZO_CreateStringId("FURYSGUILDTOOLSET_FOR_THE_GUILD_PICKED_ABOVE_ONLY_3", "For the guild picked above only. {new} = their @name, {guild} = the guild's name. Leave it empty for no welcome mail in this guild.") -- settings tooltip | long, wraps | recruiting (welcome new members) in-game mail
ZO_CreateStringId("FURYSGUILDTOOLSET_RECRUITING", "Recruiting") -- name of a settings box, walkthrough feature and tab | one line, ~40 chars | guild recruiting
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_ADS_THE_ZONE_TOUR_WELCOMES", "Zone ads, the zone tour, welcomes, whisper leads, the status bar and the rest of recruiting are on their own page: \"Fury's Guild Toolset - Recruiting\" in the Add-Ons list.") -- settings description on main page pointing to the Recruiting page | long, wraps | recruiting
ZO_CreateStringId("FURYSGUILDTOOLSET_STOPPING_RESTACK", "Stopping restack") -- button on the guild bank key strip at the bottom | ~25 chars | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_STOP_RESTACK", "Stop restack") -- button on the guild bank key strip at the bottom | ~25 chars | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_RESTACK_CHECKING_THE_BANK", "Restack: checking the bank") -- button on the guild bank key strip at the bottom | ~30 chars | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTHING_TO_RESTACK_RESCAN", "Nothing to restack: rescan") -- button on the guild bank key strip at the bottom | ~30 chars | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_RESTACK_STACKS", "Restack %d %s (%d stacks)") -- button on the guild bank key strip at the bottom | ~30 chars | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTHING_TO_RESTACK", "Nothing to restack") -- alert title (center screen) | one line, ~30 chars | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERY_ITEM_IN_THIS_GUILD_BANK", "Every item in this guild bank is already in as few stacks as it can be.") -- alert body text | no hard limit | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_RESTACK", "%s to restack") -- alert title, %s = count plus item word | one line, ~30 chars | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS_CAN_BECOME", "%d stacks can become %d") -- alert body text | no hard limit | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_RESTACKING_NEEDS_FREE_BAG_SLOTS", "Restacking needs %d free bag slots.") -- alert body text | no hard limit | guild bank restack, bag space
ZO_CreateStringId("FURYSGUILDTOOLSET_SIT_IN_PART_STACKS_GUILD_TOOLSET", "%d %s sit in %d part stacks. Guild Toolset takes them out one item at a time and puts each back as full stacks: %d stacks become %d, %d slots freed.\n\nEach move shows in guild history as a withdrawal and a deposit by you. Items you carry stay yours: only what came out of the bank goes back in.") -- confirm dialog body | long, wraps | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_RESTACK_THE_GUILD_BANK", "Restack the %s guild bank?") -- confirm dialog title, %s = guild name | one line, ~40 chars | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_RESTACK", "Restack") -- confirm dialog button | ~15 chars | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_X_CAME_OUT_OF_THE_BANK", "%d x %s came out of the bank but isn't in your bag or craft bag") -- fragment: stop reason in chat, %d x item name | no limit | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_BAG_HAS_NO_FREE_SLOT", "your bag has no free slot to split a stack") -- fragment: stop reason in Restack stopped (X) | no hard limit | guild bank restack, bag space
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_BANK_DIDN_T_ANSWER", "the guild bank didn't answer") -- fragment: stop reason in Restack stopped (X) | short | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_RESTACKED_YET", "Not restacked yet") -- status line (guild bank, Restack info) | ~30 chars | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_LAST_RESTACK_FREED", "Last restack %s, %s freed") -- status line, first %s = time ago, second = count plus slot word | ~40 chars | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_SLOT", "slot") -- fragment: singular word after a count, %d %s | one word | guild bank slots
ZO_CreateStringId("FURYSGUILDTOOLSET_SLOTS_2", "slots") -- fragment: plural word after a count, %d %s | one word | guild bank slots
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTHING_WAS_RESTACKED", "Nothing was restacked.") -- chat line | no limit | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_RESTACKED_IN_TO_FREED", "%s restacked in %s: %s to %d, %s freed.") -- chat summary: items, guild, stacks before, after, slots freed | no limit | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_RESTACK_STOPPED", "Restack stopped (%s). %s") -- chat line: reason, then summary | no limit | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_RESTACK_DONE", "Restack done. %s") -- chat line, %s = summary | no limit | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_RESTACK_STOPPED_2", "Restack stopped: %s. %s") -- chat line: reason, then summary | no limit | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_STILL_IN_YOUR_BAG_FROM_THE_2", "|cFFC857Still in your bag from the %s guild bank: %d x %s. Please put it back.|r") -- chat warning: guild, count, item link | no limit | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_RESTACK_STOPPED_3", "Restack stopped") -- alert title (warning) | one line, ~30 chars | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_X_FROM_THE_GUILD_BANK_IS", "%d x %s from the guild bank is still in your bag") -- alert body text | no hard limit | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_STOP", "Stop") -- button in the restack progress window (LibFury) | tight, ~10 chars, font shrinks | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_STOPS_AFTER_THE_ITEM_IN_HAND", "Stops after the item in hand is put back, so nothing from the bank stays in your bag.") -- button tooltip | long, wraps | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_CLOSES_THIS_SUMMARY", "Closes this summary.") -- button tooltip | long, wraps | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_RESTACK_STOPPED_4", "Restack stopped (%s)") -- window title, %s = reason | one line, ~45 chars | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_RESTACK_DONE_GUILD_BANK", "Restack done: %s guild bank") -- window title, %s = guild name | one line, ~45 chars | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS_RESTACKED_STACKS_JOINED_BANK_FREE", "Items restacked\nStacks joined\nBank free slots\nSlots freed") -- 4 row labels in the summary window, values at 190 px | tight, ~22 chars per line | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_INTO_BEFORE_AFTER_OF", "%d\n%d into %d\n%d before, %d after (of %d)\n%d") -- 4 value lines next to the row labels in the summary window | ~30 chars per line | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_RESTACKING", "Restacking ") -- fragment: window title, joined as X .. guild name .. Y | one line, ~45 chars total | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_BANK", " guild bank") -- fragment: window title, joined as X .. guild name .. Y | one line, ~45 chars total | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEM_OF_STACKS_TO", "Item %d of %d: %s, %d stacks to %d") -- progress line in the restack window | ~50 chars | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_OF_DONE", "%d%% (%d of %d done)%s") -- progress percentage line in the restack window | ~40 chars | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_STOPPING_AFTER_THIS_ITEM", ", stopping after this item") -- fragment: appended to the progress percentage line | ~30 chars | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_PUTS_PART_STACKS_OF_THE_SAME", "Puts part stacks of the same item in a guild bank back together, so the bank holds 1 full stack where it held 3 small ones. A Restack button shows on the key strip at the bottom of the guild bank when there is something to put together, in guilds where you can both take out and put in. Each move shows in guild history as a withdrawal and a deposit by you; Bank alerts count a stack put back whole as returned. Items you carry stay yours: only what came out of the bank goes back in.") -- settings description | long, wraps | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_RESTACK_BUTTON_AT_THE_GUILD_BANK", "Restack button at the guild bank") -- settings checkbox label | ~45 chars | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOWS_THE_RESTACK_BUTTON_AT_THE", "Shows the Restack button at the guild bank when part stacks can be put together. You can also give it a key in Controls > Fury's Addons > Fury's Guild Toolset. Needs 2 free bag slots while it runs.") -- settings tooltip | long, wraps | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOWS_WHAT_WILL_BE_RESTACKED_AND", "Shows what will be restacked and asks first.") -- settings tooltip | long, wraps | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_BANK_RESTACK", "Guild bank restack") -- name of a settings box and its submenu | one line, ~40 chars | guild bank restacking
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_5", "Members") -- first-run setup guide, feature list name | one line, ~30 chars | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYONE_IN_YOUR_GUILDS_RANK_TIME", "Everyone in your guilds: rank, time in guild, time at rank, last online and note. Search, sort and export.") -- first-run setup guide, feature list text | long, wraps | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_ALWAYS_ON_RIGHT_CLICK_A_MEMBER", "Always on. Right-click a member there to whisper, mail, set their rank or kick them (every change asks first).") -- first-run setup guide, feature list tooltip | long, wraps | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_LISTS_MEMBERS_WHO_TAKE_MORE_FROM", "Lists members who take more from a guild bank in one day than your limits allow.") -- first-run setup guide, feature list text | long, wraps | bank alerts (withdrawal limits)
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_DECIDE_WHAT_HAPPENS_WARN_DEMOTE", "You decide what happens: warn, demote, kick or dismiss, each with your click. Stacks put back whole don't count.\nLimits and who to ignore are set for each guild on the Guild rules page.") -- first-run setup guide, feature list tooltip | long, wraps | bank alerts (withdrawal limits)
ZO_CreateStringId("FURYSGUILDTOOLSET_HISTORY_LOG", "History log") -- first-run setup guide, feature list name | one line, ~30 chars | guild history log
ZO_CreateStringId("FURYSGUILDTOOLSET_KEEPS_A_SEARCHABLE_RECORD_OF_BANK", "Keeps a searchable record of bank items, bank gold and roster changes in your ticked guilds, with export.") -- first-run setup guide, feature list text | long, wraps | guild history log
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_ALERTS_AND_BANK_HOPPERS_USE", "Bank alerts and Bank hoppers use this log when you click Rescan, so it is worth turning on with them.\nHow long events are kept is in the settings.") -- first-run setup guide, feature list tooltip | long, wraps | guild history log
ZO_CreateStringId("FURYSGUILDTOOLSET_INACTIVE_MEMBERS", "Inactive members") -- first-run setup guide, feature list name and settings header | one line, ~30 chars | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_TURNS_INACTIVITY_ALERTS_ON_OR_OFF", "Turns inactivity alerts on or off for all your guilds at once. Limits start at 30 days for officers, 21 for members and 14 for recruits.\nTo turn it on for one guild only, or to change a guild's limits, use the Guild rules page.") -- settings tooltip | long, wraps | inactive members
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_HOPPERS", "Bank hoppers") -- first-run setup guide, feature list name | one line, ~30 chars | join and leave to loot the bank
ZO_CreateStringId("FURYSGUILDTOOLSET_LISTS_PEOPLE_WHO_JOIN_A_GUILD", "Lists people who join a guild and leave again soon after, often to empty the bank, on the Bad Guys tab with your watchlist and your guilds' blacklists.") -- first-run setup guide, feature list text | long, wraps | join and leave to loot the bank
ZO_CreateStringId("FURYSGUILDTOOLSET_RIGHT_CLICK_A_HOPPER_TO_BLACKLIST", "Right-click a hopper to blacklist them or add them to your watchlist.\nHow soon counts as a hop (48 hours to start) is set for each guild on the Guild rules page.") -- first-run setup guide, feature list tooltip | long, wraps | join and leave to loot the bank
ZO_CreateStringId("FURYSGUILDTOOLSET_ALERTS_YOU_WHEN_A_GUILD_BANK", "Alerts you when a guild bank is nearly full.") -- first-run setup guide, feature list text | long, wraps | guild bank full
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GAME_ONLY_LETS_AN_ADDON", "The game only lets an addon count a guild bank while it is open, so open each guild bank once to get its first count.\nHow full counts as nearly full (90% to start) is set for each guild on the Guild rules page.") -- first-run setup guide, feature list tooltip | long, wraps | guild bank full
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_AND_SALES", "Trader and sales") -- name of a settings box, walkthrough feature and tab | one line, ~40 chars | guild trader and sales
ZO_CreateStringId("FURYSGUILDTOOLSET_WEEKLY_TOTALS_WHAT_THE_GUILD_TRADER", "Weekly totals: what the guild trader cost, every bid, sales tax earned, and what each member sold, gave or took.") -- first-run setup guide, feature list text | long, wraps | guild trader and sales
ZO_CreateStringId("FURYSGUILDTOOLSET_FILLS_THE_TRADER_TAB_FROM_THE", "Fills the Trader tab from the guild history LibHistoire has saved.") -- first-run setup guide, feature list tooltip | long, wraps | guild trader and sales
ZO_CreateStringId("FURYSGUILDTOOLSET_ZONE_ADS_WITH_COOLDOWNS_AND_A", "Zone ads with cooldowns and a tour from zone to zone. The ad waits in your chat box for your Enter.") -- first-run setup guide, feature list text | long, wraps | recruiting (zone ads, tour)
ZO_CreateStringId("FURYSGUILDTOOLSET_THIS_SWITCH_IS_FOR_AUTO_RECRUIT", "This switch is for Auto recruit: zone ads and the zone tour. Welcome messages, welcome mails and whisper leads are turned on separately on the Recruiting settings page.") -- first-run setup guide, feature list tooltip | long, wraps | recruiting (zone ads, tour)
ZO_CreateStringId("FURYSGUILDTOOLSET_PASTE_A_DISCORD_SIGN_UP_SHEET", "Paste a Discord sign-up sheet and see who is in your group, who is missing and which slots are open.") -- first-run setup guide, feature list text | long, wraps | group events (Discord sign-ups)
ZO_CreateStringId("FURYSGUILDTOOLSET_WORKS_WITH_SESH_POSTS_OR_ANY", "Works with sesh posts or any guild's own sign-up sheet. From the tab you can invite everyone online, advertise open slots and list the group in Group Finder.") -- first-run setup guide, feature list tooltip | long, wraps | group events (Discord sign-ups)
ZO_CreateStringId("FURYSGUILDTOOLSET_RUNS_A_GUILD_RAFFLE_TICKETS_BOUGHT", "Runs a guild raffle: tickets bought with gold put in a guild bank or mailed to you, and a winners draw.") -- first-run setup guide, feature list text | long, wraps | guild raffle (lottery)
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_PRIZE_TICKET_PRICE_AND_SALE", "The prize, ticket price and sale times are on the Raffle settings page.") -- first-run setup guide, feature list tooltip | long, wraps | guild raffle (prize to win vs ticket price)
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN_A_MEMBER_REACHES_30_90", "When a member reaches 30, 90 or 365 days in the guild, a congratulation waits in guild chat for your Enter.") -- first-run setup guide, feature list text | long, wraps | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_USES_THE_JOIN_DATES_FROM_ROSTER", "Uses the join dates from roster history (Time in guild on the Members tab). The milestones and the message are in the settings under Member anniversaries.") -- first-run setup guide, feature list tooltip | long, wraps | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_RIGHT_CLICK_A_GUILD_BANK_ITEM", "Right-click a guild bank item to mark it as junk; a button at the guild bank takes every marked stack out and deconstructs, sells or destroys it.") -- first-run setup guide, feature list text | long, wraps | guild bank junk cleanup
ZO_CreateStringId("FURYSGUILDTOOLSET_DECONSTRUCTABLE_ITEMS_WAIT_FOR_YOUR_NEXT", "Deconstructable items wait for your next crafting station, items a merchant buys are marked as junk in your bag, the rest is destroyed. Each stack taken out shows in guild history as a withdrawal by you.") -- first-run setup guide, feature list tooltip | long, wraps | guild bank junk cleanup
ZO_CreateStringId("FURYSGUILDTOOLSET_A_RESTACK_BUTTON_AT_THE_GUILD", "A Restack button at the guild bank puts part stacks of the same item back together, to free bank slots.") -- first-run setup guide, feature list text | long, wraps | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_EACH_MOVE_SHOWS_IN_GUILD_HISTORY", "Each move shows in guild history as a withdrawal and a deposit by you; Bank alerts count a stack put back whole as returned. Items you carry stay yours.") -- first-run setup guide, feature list tooltip | long, wraps | guild bank restack
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_SAVED_GUILD_ZONE_AND_WHISPER", "Your saved guild, zone and whisper messages (click one to load it into chat; you press Enter), and the weekly guild mail.") -- first-run setup guide, feature list text | long, wraps | saved chat messages (Crier)
ZO_CreateStringId("FURYSGUILDTOOLSET_ALWAYS_ON_OPEN_IT_FROM_THE", "Always on. Open it from the Communications tab, with /fcrier or with a keybind.") -- first-run setup guide, feature list tooltip | long, wraps | saved chat messages (Crier)
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_RULES", "Guild rules") -- settings page title and header, referenced in other texts | one line, ~40 chars | per-guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_MAIN_SETTINGS_PAGE", "the main settings page") -- fragment: inserted into a guide sentence, where to find a setting | no hard limit | setup guide
ZO_CreateStringId("FURYSGUILDTOOLSET_THE", "the ") -- fragment: joined as X .. page name .. Y, where to find a setting | no hard limit | setup guide
ZO_CreateStringId("FURYSGUILDTOOLSET_SETTINGS_PAGE", " settings page") -- fragment: joined as X .. page name .. Y, where to find a setting | no hard limit | setup guide
ZO_CreateStringId("FURYSGUILDTOOLSET_RELOAD_TO_APPLY", "Reload to apply") -- confirm dialog title | one line, ~40 chars | reload UI
ZO_CreateStringId("FURYSGUILDTOOLSET_RELOAD_THE_UI_NOW_A_FEW", "Reload the UI now (a few seconds) so what you changed starts? Your choices are already saved.") -- confirm dialog body | long, wraps | reload UI
ZO_CreateStringId("FURYSGUILDTOOLSET_THESE_START_OR_STOP_AFTER_A", "These start or stop after a reload: ") -- fragment: dialog body, joined as X .. feature names .. Y | long, wraps | reload UI
ZO_CreateStringId("FURYSGUILDTOOLSET_RELOAD_THE_UI_NOW_A_FEW_2", ".\nReload the UI now (a few seconds)? Your choices are already saved. Cancel to reload later.") -- fragment: dialog body, joined as X .. feature names .. Y | long, wraps | reload UI
ZO_CreateStringId("FURYSGUILDTOOLSET_THIS_GUIDE_SHOWS_YOU_EVERY_PART", "This guide shows you every part of Guild Toolset, one step at a time. Back, Next and Skip are at the bottom. Every switch here is the real one: what you set here is set.") -- setup guide note on the first step | long, wraps | setup guide
ZO_CreateStringId("FURYSGUILDTOOLSET_REST_YOUR_MOUSE_ON_A_SWITCH", "Rest your mouse on a switch to see what it does. Some only start after a reload: the last step has a Reload button for that.") -- setup guide note on middle steps | long, wraps | setup guide
ZO_CreateStringId("FURYSGUILDTOOLSET_THESE_ARE_ONLY_THE_BASICS_EACH", "These are only the basics. Each guild's full rules are on the Guild rules settings page; the next step shows what is there.") -- setup guide note on the guild step | long, wraps | setup guide
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_CAN_OPEN_THIS_GUIDE_AGAIN", "You can open this guide again at any time with Start here in the report window's title bar, or by typing /fgt start.") -- walkthrough page note, last step | long, wraps | reopening the setup guide
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLY_IN_THE_GUILDS_YOU_TICKED", "\nOnly in the guilds you ticked in step 2.") -- fragment: appended to a walkthrough checkbox tooltip | long, wraps | per guild features
ZO_CreateStringId("FURYSGUILDTOOLSET_STARTS_OR_STOPS_AFTER_A_RELOAD", "\nStarts or stops after a reload.") -- fragment: appended to a walkthrough checkbox tooltip | long, wraps | features needing UI reload
ZO_CreateStringId("FURYSGUILDTOOLSET_WELCOME_OFFICER_THIS_ADDON_HELPS_YOU", "Welcome, officer. This addon helps you run your guilds: it watches the bank and the roster, keeps your trader weeks, and helps you recruit, run events and raffles.") -- walkthrough welcome text | long, wraps | addon overview for guild officers
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYTHING_STARTS_TURNED_OFF_YOU_PICK", "Everything starts turned off. You pick what you want, one step at a time.") -- walkthrough welcome text | long, wraps | setup guide, all off by default
ZO_CreateStringId("FURYSGUILDTOOLSET_SOME_SWITCHES_SAY_SUGGESTED_THOSE_MAKE", "Some switches say (suggested). Those make a good first setup for an officer. But nothing turns on unless you click it.") -- walkthrough welcome text | long, wraps | suggested switches in setup
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTHING_EVER_HAPPENS_TO_A_MEMBER", "Nothing ever happens to a member without your click. Chat text waits in your chat box until you press Enter.") -- walkthrough welcome text | long, wraps | safety: no automatic member actions
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_WORK_IN_THE_REPORT_WINDOW", "You work in the report window. Type /fgt to open it. Want a key for it? Press Esc, click Controls, then click Fury's Addons.") -- walkthrough welcome text | long, wraps | report window and keybind
ZO_CreateStringId("FURYSGUILDTOOLSET_OPEN_THE_REPORT_WINDOW", "Open the report window") -- settings button, half width | tight, ~14 chars, text is cut off | report window
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_REPORT_WINDOW_FGT_SO", "Opens the report window (/fgt) so you can look at it while you read.") -- tooltip of the Open report window button | long, wraps | setup guide
ZO_CreateStringId("FURYSGUILDTOOLSET_WELCOME_TO_FURY_S_GUILD_TOOLSET", "Welcome to Fury's Guild Toolset") -- walkthrough step title | one line, ~40 chars | welcome page
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_AREN_T_IN_A_GUILD_2", "You aren't in a guild on this account. Join one, then click Start here again.") -- walkthrough text, guild picking step | long, wraps | no guild on this account
ZO_CreateStringId("FURYSGUILDTOOLSET_GET_ALERTS_FROM_THIS_GUILD_ITS", "Get alerts from this guild. Its history is read only while this is on.") -- tooltip of a guild checkbox (label is the guild name) | long, wraps | which guilds get alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_ALERTS_BANK_HOPPERS_INACTIVE_MEMBERS", "Bank alerts, bank hoppers, inactive members and bank space only look at the guilds you tick here. The addon reads no history from the others, so it stays light.") -- walkthrough text, guild picking step | long, wraps | guild bank and roster alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_YOUR_GUILDS", "Pick your guilds") -- walkthrough step title | one line, ~40 chars | choosing guilds
ZO_CreateStringId("FURYSGUILDTOOLSET_TICK_THE_GUILDS_YOU_LOOK_AFTER", "Tick the guilds you look after.") -- walkthrough step intro | long, wraps | choosing guilds
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_DECIDE_WHAT_HAPPENS_WARN_DEMOTE_2", "You decide what happens: warn, demote, kick or dismiss, each with your click. A stack put back whole doesn't count.") -- walkthrough text, bank step | long, wraps | guild bank withdrawal alerts and actions
ZO_CreateStringId("FURYSGUILDTOOLSET_WATCH_THE_GUILD_BANK", "Watch the guild bank") -- walkthrough step title | one line, ~40 chars | guild bank
ZO_CreateStringId("FURYSGUILDTOOLSET_FIVE_SWITCHES_FOR_THE_GUILD_BANK", "Five switches for the guild bank. Bank alerts and the History log work best together.") -- walkthrough step intro | long, wraps | guild bank features
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_MEMBERS_TAB_IS_ALWAYS_ON", "The Members tab is always on: your whole roster with rank, time in guild, last online and notes.") -- walkthrough text, members step | long, wraps | guild roster tab
ZO_CreateStringId("FURYSGUILDTOOLSET_WATCH_YOUR_MEMBERS", "Watch your members") -- walkthrough step title | one line, ~40 chars | guild members
ZO_CreateStringId("FURYSGUILDTOOLSET_THREE_SWITCHES_FOR_THE_PEOPLE_IN", "Three switches for the people in your guilds.") -- walkthrough step intro | long, wraps | guild members features
ZO_CreateStringId("FURYSGUILDTOOLSET_THEN_OPEN_THE_TRADER_TAB_AND", "Then open the Trader tab and use View to pick a list: your weeks, each trader's cost, top sellers, top items and more.") -- walkthrough text, trader step | long, wraps | guild trader statistics
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_BIDDING_VIEW_BIDS_MAKE_YOUR", "Trader bidding (View: Bids): make your own list of traders and amounts. The addon checks that your bids went in as planned. Next trader takes you to the next one you still have to bid on.") -- walkthrough text, trader step | long, wraps | planning guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBER_SALES_WHAT_EACH_MEMBER_SOLD", "Member sales: what each member sold this week. Right-click a seller to thank them.") -- walkthrough text, trader step | long, wraps | member sales in guild store
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_GUILD_TRADER", "Your guild trader") -- walkthrough step title | one line, ~40 chars | guild trader
ZO_CreateStringId("FURYSGUILDTOOLSET_WEEKLY_NUMBERS_FOR_YOUR_GUILD_TRADER", "Weekly numbers for your guild trader and guild store.") -- walkthrough step intro | long, wraps | guild trader and guild store
ZO_CreateStringId("FURYSGUILDTOOLSET_WELCOME_MESSAGES_WELCOME_MAILS_AND_THE", "Welcome messages, welcome mails and the Applications list are on the Recruit tab and its settings page.") -- walkthrough text, community step | long, wraps | recruiting, welcome mails
ZO_CreateStringId("FURYSGUILDTOOLSET_RECRUIT_EVENTS_AND_RAFFLES", "Recruit, events and raffles") -- walkthrough step title | one line, ~40 chars | recruiting, events, raffles
ZO_CreateStringId("FURYSGUILDTOOLSET_THREE_SWITCHES_FOR_GROWING_YOUR_GUILD", "Three switches for growing your guild and keeping it busy.") -- walkthrough step intro | long, wraps | recruiting, events, raffles
ZO_CreateStringId("FURYSGUILDTOOLSET_ALWAYS_ON_GUILD_TAB_AND_COMMUNICATIONS", "Always on: Guild tab and Communications") -- walkthrough step title | one line, ~40 chars | always on tabs
ZO_CreateStringId("FURYSGUILDTOOLSET_TWO_TABS_NEED_NO_SWITCH_THEY", "Two tabs need no switch. They work right away.") -- walkthrough step intro | long, wraps | always on tabs
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_TAB_YOUR_MESSAGE_OF_THE", "Guild tab: your message of the day and About us, your guild finder listing, and your ranks with every permission. Edit them right there. Every change asks first.") -- walkthrough text, always on step | long, wraps | guild MOTD, guild finder, ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_COMMUNICATIONS_TAB_THE_GUILD_CRIER_YOUR", "Communications tab: the Guild Crier (your saved guild, zone and whisper messages: click one and it waits in chat for your Enter) and Guild mail (see every guild mail that is out, write a new one, or send the week's events).") -- walkthrough text, always on step | long, wraps | chat messages and guild mail
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_CAN_ONLY_CHANGE_WHAT_YOUR", "You can only change what your guild rank allows, the same as in the game.") -- walkthrough text, always on step | long, wraps | guild rank permissions
ZO_CreateStringId("FURYSGUILDTOOLSET_TICK_A_GUILD_IN_STEP_2", "Tick a guild in step 2 first (Back).") -- walkthrough text, set up one guild step | long, wraps | guild picking needed first
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_THE_GUILD_TO_SET_UP", "Pick the guild to set up. The others start the same way; set each one on the Guild rules page.") -- walkthrough text, set up one guild step | long, wraps | per guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_LISTS_MEMBERS_OFFLINE_LONGER_THAN_THE", "Lists members offline longer than the limit for their rank.") -- settings checkbox tooltip | long, wraps | inactive guild members
ZO_CreateStringId("FURYSGUILDTOOLSET_OFFICERS_OFFLINE_AFTER_DAYS", "Officers: offline after (days)") -- settings slider label | ~40 chars, wraps | inactive guild members, officer rank
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_OFFLINE_AFTER_DAYS", "Members: offline after (days)") -- settings slider label | ~40 chars, wraps | inactive guild members, member rank
ZO_CreateStringId("FURYSGUILDTOOLSET_RECRUITS_OFFLINE_AFTER_DAYS", "Recruits: offline after (days)") -- settings slider label | ~40 chars, wraps | inactive guild members, recruit rank
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_ALERTS_STACKS_TAKEN_IN_ONE", "Bank alerts: stacks taken in one day") -- settings header | one line, ~40 chars | guild bank withdrawal limit
ZO_CreateStringId("FURYSGUILDTOOLSET_WARN_AT_0_NEVER", "Warn at (0 = never)") -- settings slider label | ~40 chars, wraps | guild bank withdrawal warning
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS_A_MEMBER_TAKES_FROM_THE", "Stacks a member takes from the guild bank in one day before you get a warning. Bank alerts must be on (step 3).") -- settings slider tooltip | long, wraps | guild bank withdrawal warning
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTE_AT_0_NEVER", "Demote at (0 = never)") -- settings slider label | ~40 chars, wraps | guild bank withdrawal, rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS_A_MEMBER_TAKES_IN_ONE", "Stacks a member takes in one day before they are flagged for a demotion. Nothing happens without your click.") -- settings slider tooltip | long, wraps | guild bank withdrawal, rank demotion
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_UP_ONE_GUILD", "Set up one guild") -- walkthrough step title | one line, ~40 chars | per guild setup
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_LIMITS", "Bank limits") -- walkthrough description title (part of Guild rules page) | one line, ~40 chars | guild bank limits
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_MANY_STACKS_OR_HOW_MUCH", "How many stacks, or how much gold, a member may take in a day before a warning, a demotion flag or a kick flag.") -- walkthrough description text under Bank limits | long, wraps | guild bank limits
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_WHO_TO_IGNORE", "Bank: who to ignore") -- walkthrough description title (part of Guild rules page) | one line, ~40 chars | guild bank exceptions
ZO_CreateStringId("FURYSGUILDTOOLSET_RANKS_AND_PEOPLE_THE_BANK_ALERTS", "Ranks and people the bank alerts never flag, such as officers and your bank alts.") -- description of a Guild rules part, also walkthrough text | long, wraps | bank alerts ignore list
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_ACTIONS_AND_MAIL", "Bank: actions and mail") -- walkthrough description title (part of Guild rules page) | one line, ~40 chars | guild bank actions, mail
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_WARN_AND_DEMOTE_DO_THE", "What Warn and Demote do, the texts they send, and auto-demote. Auto-demote is the only thing the toolset ever does by itself, and only if you turn it on.") -- walkthrough description text under Bank: actions and mail | long, wraps | warn, demote, auto demote
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_FULL_COUNTS_AS_NEARLY_FULL", "How full counts as nearly full.") -- walkthrough description text under Bank space | long, wraps | guild bank space
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_SOON_AFTER_JOINING_A_LEAVE", "How soon after joining a leave counts as a hop.") -- walkthrough description text under Bank hoppers | long, wraps | members who join, take, and leave
ZO_CreateStringId("FURYSGUILDTOOLSET_DAYS_OFFLINE_FOR_EACH_RANK_AND", "Days offline for each rank, and which ranks are not checked.") -- walkthrough description text under Inactive members | long, wraps | inactivity limits per rank
ZO_CreateStringId("FURYSGUILDTOOLSET_CONTACT_TEXTS_AND_MAILS", "Contact texts and mails") -- walkthrough description title (part of Guild rules page) | one line, ~40 chars | whisper and mail texts
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_WHISPER_AND_MAIL_TEXTS_FOR", "The whisper and mail texts for this guild, and the mail sent when you kick or blacklist.") -- description of a Guild rules part, also walkthrough text | long, wraps | whisper and mail texts
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_ONE_GUILD_THE_WAY_YOU", "Set one guild the way you like it, then use Copy rules from in the next guild's box. After changing bank limits, click Rescan alerts on that page.") -- walkthrough text, guild rules step | long, wraps | copying rules between guilds
ZO_CreateStringId("FURYSGUILDTOOLSET_OPEN_GUILD_RULES", "Open Guild rules") -- button in walkthrough, half width | tight, ~14 chars, does not shrink | opens Guild rules settings
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_SETTINGS_PAGE", "Opens the Guild rules settings page. Each guild you ticked has its own box there (a guild ticked just now gets its box after a reload).") -- tooltip of the Open Guild rules button | long, wraps | guild rules settings
ZO_CreateStringId("FURYSGUILDTOOLSET_EACH_GUILD_HAS_ITS_OWN_RULES", "Each guild has its own rules") -- walkthrough step title | one line, ~40 chars | per guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_YOU_JUST_SET_IS_A", "What you just set is a small part of one guild's rules. Every guild you ticked has its own full set on the Guild rules settings page, so a strict trading guild and a relaxed social guild can run side by side. Here is what is on that page for each guild.") -- walkthrough step intro | long, wraps | per guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_N1_OPEN_THE_GUILD_WINDOW_G", "1. Open the Guild window (G), then History. LibHistoire's window opens beside it.") -- walkthrough numbered step, LibHistoire setup | long, wraps | guild history library (LibHistoire)
ZO_CreateStringId("FURYSGUILDTOOLSET_N2_CLICK_A_GUILD_THEN_THE", "2. Click a guild, then the gear at the right end of a category's row, then Request Mode.") -- walkthrough numbered step, LibHistoire setup | long, wraps | LibHistoire settings; Request Mode is its English option name
ZO_CreateStringId("FURYSGUILDTOOLSET_N3_IN_THE_GUILDS_YOU_LOOK", "3. In the guilds you look after: Roster, Bank Items, Bank Gold and Trader on Automatic.") -- walkthrough numbered step, LibHistoire setup | long, wraps | guild history categories; Automatic is a LibHistoire option
ZO_CreateStringId("FURYSGUILDTOOLSET_N4_UNLOCKS_CUSTOMIZATION_AND_ALLIANCE_WAR", "4. Unlocks, Customization and Alliance War: Force off.") -- walkthrough numbered step, LibHistoire setup | long, wraps | guild history categories; Force off is a LibHistoire option
ZO_CreateStringId("FURYSGUILDTOOLSET_N5_GUILDS_YOU_DON_T_LOOK", "5. Guilds you don't look after: Force off, unless another addon of yours needs them.") -- walkthrough numbered step, LibHistoire setup | long, wraps | LibHistoire; Force off is a LibHistoire option
ZO_CreateStringId("FURYSGUILDTOOLSET_N6_LIBHISTOIRE_KEEPS_THESE_CHOICES_FOR", "6. LibHistoire keeps these choices for each account: do it once on every account you play.") -- walkthrough numbered step, LibHistoire setup | long, wraps | LibHistoire per account settings
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_UP_LIBHISTOIRE_RECOMMENDED", "Set up LibHistoire (recommended)") -- walkthrough step title | one line, ~40 chars | LibHistoire setup
ZO_CreateStringId("FURYSGUILDTOOLSET_LIBHISTOIRE_FETCHES_THE_GUILD_HISTORY_THE", "LibHistoire fetches the guild history the toolset reads. It keeps up faster when it only fetches what you use. This part happens in LibHistoire's own window, so there are no switches here.") -- walkthrough step intro | long, wraps | LibHistoire guild history
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_TO_USE_THE_REPORT_WINDOW", "How to use the report window") -- walkthrough step title | one line, ~40 chars | report window usage
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_REPORT_WINDOW_IS_WHERE_YOU", "The report window is where you work. Type /fgt to open it.") -- walkthrough step intro | long, wraps | report window
ZO_CreateStringId("FURYSGUILDTOOLSET_N1_EACH_TAB_IS_ONE_FEATURE", "1. Each tab is one feature. A tab that isn't turned on has a dim name, and a Set up button inside.") -- walkthrough numbered tip | long, wraps | report window tabs
ZO_CreateStringId("FURYSGUILDTOOLSET_N2_RIGHT_CLICK_ANY_ROW_TO", "2. Right-click any row to see what you can do with that member: whisper, mail, set rank, kick. Every change asks first.") -- walkthrough numbered tip | long, wraps | member actions from list rows
ZO_CreateStringId("FURYSGUILDTOOLSET_N3_REST_YOUR_MOUSE_ON_ANY", "3. Rest your mouse on any button, tab or row for a short tip.") -- walkthrough numbered tip | long, wraps | mouse over tooltips
ZO_CreateStringId("FURYSGUILDTOOLSET_N4_EXPORT_COPY_ON_EACH_TAB", "4. Export / copy on each tab copies the list, ready to paste into Excel, Google Sheets or Discord.") -- walkthrough numbered tip | long, wraps | export lists
ZO_CreateStringId("FURYSGUILDTOOLSET_N5_THE_GEAR_AT_THE_TOP", "5. The gear at the top right opens the settings of the tab you are on.") -- walkthrough numbered tip | long, wraps | settings gear button
ZO_CreateStringId("FURYSGUILDTOOLSET_N6_ALERTS_COME_TO_YOU_IN", "6. Alerts come to you in chat and on screen while you play.") -- walkthrough numbered tip | long, wraps | alerts in chat and on screen
ZO_CreateStringId("FURYSGUILDTOOLSET_N7_A_GUILD_ACTING_DIFFERENTLY_FROM", "7. A guild acting differently from the others? Its rules are different. Open Guild rules, then that guild's box.") -- walkthrough numbered tip | long, wraps | per guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTHING_IS_ON_YET_SO_THE", "Nothing is on yet, so the toolset won't alert you about anything. The Members tab and the Guild Crier still work. Click Back to pick guilds and features, or come back later with Start here.") -- walkthrough summary text, last step | long, wraps | setup status: nothing on
ZO_CreateStringId("FURYSGUILDTOOLSET_ALERTS_FROM_BUT_NO_FEATURE_IS", "Alerts from %d %s, but no feature is on yet, so there is nothing to alert you about. Click Back to pick some.") -- walkthrough summary text, %d guild count, %s guild/guilds | long, wraps | setup status
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_4", "guild") -- fragment: singular noun for %s in Alerts from %d %s (1 guild) | -- | setup status
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILDS_2", "guilds") -- fragment: plural noun for %s in Alerts from %d %s | -- | setup status
ZO_CreateStringId("FURYSGUILDTOOLSET_ALERTS_FROM_OF_FEATURES_ON", "Alerts from %d %s. %d of %d features on: %s.") -- walkthrough summary text: guild count, guild word, features on, total, list | long, wraps | setup status
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_GUILD_IS_TICKED_SO_THE", "\n|cFFC857No guild is ticked, so the bank, hopper, inactivity and bank space alerts have nowhere to look. Click Back to step 2.|r") -- fragment: appended to walkthrough summary, colored warning | long, wraps | setup status, no guild ticked
ZO_CreateStringId("FURYSGUILDTOOLSET_WAITING_FOR_A_RELOAD", "\n|cFFC857Waiting for a reload: ") -- fragment: joined as X .. list of feature names .. .|r | long, wraps | features waiting for UI reload
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTHING_IS_WAITING_FOR_A_RELOAD", "\nNothing is waiting for a reload.") -- fragment: appended to walkthrough summary | long, wraps | UI reload status
ZO_CreateStringId("FURYSGUILDTOOLSET_RELOADS_THE_INTERFACE_A_FEW_SECONDS", "Reloads the interface (a few seconds) so what you changed starts, after a pop-up that lets you cancel.") -- tooltip of Reload to apply button | long, wraps | UI reload
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_REPORT_WINDOW_FGT_WHERE", "Opens the report window (/fgt), where you work: one tab per feature.") -- settings button tooltip | long, wraps | report window
ZO_CreateStringId("FURYSGUILDTOOLSET_OPEN_SETTINGS", "Open settings") -- button in walkthrough, half width | tight, ~14 chars, does not shrink | opens addon settings
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_GUILD_TOOLSET_SETTINGS_WHERE_EVERY", "Opens Guild Toolset settings, where every feature has its own box with all its details.") -- tooltip of Open settings button | long, wraps | addon settings
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_SETTINGS_PAGE_2", "Opens the Guild rules settings page: each guild's own box with its bank limits, who to ignore, inactivity limits, mail texts and more.") -- tooltip of Guild rules button | long, wraps | guild rules settings
ZO_CreateStringId("FURYSGUILDTOOLSET_VIDEO_TUTORIAL", "Video tutorial") -- button in walkthrough, half width | tight, ~14 chars, does not shrink | video tutorial link
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_VIDEO_TUTORIAL_IN_YOUR", "Opens the video tutorial in your web browser. The game asks first.") -- tooltip of Video tutorial button | long, wraps | external web link
ZO_CreateStringId("FURYSGUILDTOOLSET_TYPE_FGT_HELP_TO_SEE_EVERY", "Type /fgt help to see every chat command.") -- walkthrough text, last step | long, wraps | chat commands
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_RE_SET", "You're set") -- walkthrough step title | one line, ~40 chars | setup finished
ZO_CreateStringId("FURYSGUILDTOOLSET_FURY_S_GUILD_TOOLSET_START_HERE", "Fury's Guild Toolset: Start here") -- window title of the setup walkthrough | one line, ~40 chars | setup guide
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_ALREADY_ON_YOUR_LIST", "%s is already on your %s list.") -- chat line: trader name, guild name | no limit | trader bid planning list
ZO_CreateStringId("FURYSGUILDTOOLSET_ADDED_TO_YOUR_LIST_AS_AT", "Added %s to your %s list as #%d at %s, the bid that is in.") -- chat line: trader, guild, list position, gold amount | no limit | trader bid planning list
ZO_CreateStringId("FURYSGUILDTOOLSET_ADDED_TO_YOUR_LIST_AS_RIGHT", "Added %s to your %s list as #%d. Right-click it to type your amount.") -- chat line: trader, guild, list position | no limit | trader bid planning list
ZO_CreateStringId("FURYSGUILDTOOLSET_TYPE_AN_AMOUNT", "Type an amount") -- edit box placeholder in a dialog, max 10 digits | ~20 chars | planned trader bid amount
ZO_CreateStringId("FURYSGUILDTOOLSET_PLANNED_AMOUNT", "Planned amount") -- dialog title | one line, ~30 chars | planned trader bid amount
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_PLANNED_BID_ON_FOR_NOW", "Your planned bid on %s for %s (now %s). Only you see it; nothing is bid until you press Bid at the trader.") -- dialog text: trader, guild, current amount | long, wraps | planned trader bid
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_LIST_WAS_EMPTY_SO_IT", "Your %s list was empty, so it now holds the %d %s already in this week, highest first.") -- chat line: guild, count, bid/bids word | no limit | trader bid planning list filled from bids
ZO_CreateStringId("FURYSGUILDTOOLSET_BID", "bid") -- fragment: singular for %s in YOUR_LIST_WAS_EMPTY chat line | -- | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_BIDS", "bids") -- fragment: plural for %s in YOUR_LIST_WAS_EMPTY chat line | -- | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_NO_PLANNED_AMOUNT", "in, no planned amount") -- note cell in Bids list row | ~35 chars | bid placed, but no planned amount
ZO_CreateStringId("FURYSGUILDTOOLSET_AS_PLANNED", "as planned") -- note cell in Bids list row | ~35 chars | bid matches plan
ZO_CreateStringId("FURYSGUILDTOOLSET_UNDER_PLAN", "%s under plan") -- note cell in Bids list row, %s is gold amount | ~35 chars | bid lower than planned
ZO_CreateStringId("FURYSGUILDTOOLSET_OVER_PLAN", "%s over plan") -- note cell in Bids list row, %s is gold amount | ~35 chars | bid higher than planned
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_IN_YET", "not in yet") -- note cell in Bids list row | ~35 chars | bid not placed yet
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_IN_YET_NO_PLANNED_AMOUNT", "not in yet, no planned amount") -- note cell in Bids list row | ~35 chars | bid not placed, no plan
ZO_CreateStringId("FURYSGUILDTOOLSET_SAME_AMOUNT_AS", "; same amount as #%d") -- fragment: appended to a Bids list note, %d is list position | ~35 chars | duplicate planned amounts
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_ON_YOUR_LIST", "not on your list") -- note cell in Bids list row | ~35 chars | placed bid not on your plan
ZO_CreateStringId("FURYSGUILDTOOLSET_SAME_BID_AS", "; same bid as ") -- fragment: joined as note .. X .. trader name | ~35 chars | two bids with same amount
ZO_CreateStringId("FURYSGUILDTOOLSET_BIDDING_CLOSES_IN", "%s: bidding closes %s (in %s).") -- status line above Bids list: guild, date, time left | one line, wraps | trader bidding deadline
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_RANK_THERE_CAN_T_SEE", "Your rank there can't see or place trader bids.") -- fragment: part of status line above Bids list | wraps | guild rank lacks bid permission
ZO_CreateStringId("FURYSGUILDTOOLSET_ASKING_THE_GAME_FOR_THIS_WEEK", "|cFFC857Asking the game for this week's bids...|r") -- fragment: part of status line above Bids list, colored | wraps | loading bids from server
ZO_CreateStringId("FURYSGUILDTOOLSET_OF_PLANNED_IN", "%d of %d planned %s in.") -- fragment: status line part: placed, planned, bid is/bids are | wraps | planned trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_BID_IS", "bid is") -- fragment: singular for %s in %d of %d planned %s in. | -- | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_BIDS_ARE", "bids are") -- fragment: plural for %s in %d of %d planned %s in. (dative after von) | -- | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_BIDS_IN_HOLD", "Bids in hold %s%s.") -- fragment: status line part: gold amount, then optional bank note | wraps | gold reserved for placed bids
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_BANK_HAD_WHEN_YOU_LAST", "; the bank had %s when you last opened it (%s)") -- fragment: appended inside Bids in hold line: gold, date | wraps | guild bank gold
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_PLANNED_BIDS_STILL_TO_PLACE", "|cFFC857Your planned bids still to place need %s, more than the bank had.|r") -- fragment: status line part, colored warning | wraps | guild bank gold vs planned bids
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_SEE", "Your rank in %s can't see or place trader bids.") -- chat line: guild name | no limit | guild rank lacks bid permission
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_BIDS_IN_THIS_WEEK_AND", "%s: no bids in this week, and your list is empty.") -- chat line: guild name | no limit | trader bids check
ZO_CreateStringId("FURYSGUILDTOOLSET_OF_PLANNED_BIDS_ARE_IN_BIDS", "%s: %d of %d planned bids are in. Bids in hold %s. Bidding closes in %s.") -- chat line: guild, placed, planned, gold, time left | no limit | trader bids check
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_RE_ALREADY_AT_THE_WAYSHRINE", "You're already at %s, the wayshrine for %s (%s).") -- chat line: wayshrine, trader name, spot | no limit | travel to guild trader
ZO_CreateStringId("FURYSGUILDTOOLSET_NOBODY_YOU_CAN_JUMP_TO_FOR", "Nobody you can jump to for free is in %s, and you haven't found a wayshrine there yet.") -- chat line: zone | no limit | travel to guild trader
ZO_CreateStringId("FURYSGUILDTOOLSET_TRAVEL_COSTS_GOLD", "Travel costs gold") -- confirm dialog title | one line, ~30 chars | paid wayshrine travel
ZO_CreateStringId("FURYSGUILDTOOLSET_NOBODY_YOU_CAN_JUMP_TO_FOR_2", "Nobody you can jump to for free is in %s right now.\n\nTravel to %s for %s, for %s (%s)?") -- confirm dialog text: zone, wayshrine, cost, trader name, spot | long, wraps | paid travel to guild trader
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GAME_GAVE_THE_SAME_ANSWER", "The game gave the same answer twice, so it's about you right now. Try again in a moment.") -- chat line | no limit | travel to guild trader failed
ZO_CreateStringId("FURYSGUILDTOOLSET_NOBODY_TO_PORT_TO_IN_PORTING", "Nobody to port to in %s. Porting free to %s in %s; take the wayshrine there to %s for %s (%s), also free.") -- chat line: zone, player, zone, wayshrine, trader, spot | no limit | free travel to guild trader
ZO_CreateStringId("FURYSGUILDTOOLSET_PORTING_TO_FOR_FREE_THROUGH", "Porting to %s for %s (%s), free through %s.") -- chat line: zone, trader name, spot, player name | no limit | free travel to guild trader
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_TOOLSET_DOESN_T_KNOW_WHERE", "Guild Toolset doesn't know where %s stands yet. Talk to that trader once and it is remembered.") -- chat line: trader name (or that trader) | no limit | guild trader location
ZO_CreateStringId("FURYSGUILDTOOLSET_THAT_TRADER", "that trader") -- fragment: fills %s in doesnt know where %s stands (subject, nominative) | -- | guild trader location
ZO_CreateStringId("FURYSGUILDTOOLSET_COULDN_T_FIND_THE_ZONE", "Couldn't find the zone %s.") -- chat line: zone | no limit | travel to guild trader
ZO_CreateStringId("FURYSGUILDTOOLSET_TRAVELING_TO_IN_FOR_FREE_FROM", "Traveling to %s in %s for %s (%s), free from this wayshrine.") -- chat line: wayshrine, zone, trader, spot | no limit | travel to guild trader
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_ONE_GUILD_IN_THE_TRADER", "Pick one guild in the Trader tab's Guild drop-down first.") -- chat line | no limit | next trader to bid on
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_PLANNED_AMOUNT_YET", "no planned amount yet") -- fragment: fills a %s amount in chat lines | -- | planned trader bid
ZO_CreateStringId("FURYSGUILDTOOLSET_NEXT_RAISE_FROM_TO_FOR", "Next: #%d %s (%s), raise from %s to %s for %s.") -- chat line: list no., trader, place, gold, amount, guild | no limit | next trader to bid on
ZO_CreateStringId("FURYSGUILDTOOLSET_NEXT_FOR", "Next: #%d %s (%s), %s for %s.") -- chat line: list no., trader, place, amount, guild | no limit | next trader to bid on
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERY_BID_ON_YOUR_LIST_IS", "Every bid on your %s list is in, none under your plan.") -- chat line: guild name | no limit | trader bid planning list done
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_LIST_IS_EMPTY_ADD_TRADERS", "Your %s list is empty. Add traders on the Trader tab, View: Bids.") -- chat line: guild name | no limit | empty trader bid planning list
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_ABOUT_M_FROM_WHERE_YOU", "%s is about %d m from where you arrived. Saved as its wayshrine distance.") -- small alert: trader name, meters | no limit | trader distance from wayshrine
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_ON_YOUR_LIST", "%s is #%d on your %s list: %s.%s") -- chat line: trader, list no., guild, amount, bid note | no limit | talking to a listed trader
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_BID_IN", " Your bid in: ") -- fragment: joined as X .. gold .. . at end of chat line | -- | placed trader bid
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_BID_IN_YET", " No bid in yet.") -- fragment: end of chat line | -- | no trader bid placed
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_BANK_HAS_ONLY_NOT_ENOUGH", "The %s bank has only %s, not enough for your planned %s here.") -- chat line: guild, gold, planned amount | no limit | guild bank gold for trader bid
ZO_CreateStringId("FURYSGUILDTOOLSET_OF_YOUR_PLANNED_TRADER_BIDS_AREN", "%s: %d of your %d planned trader bids aren't in. Bidding closes in %s.") -- alert (center screen): guild, missing, planned, time left | no limit | trader bid reminder
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_BIDDING", "Trader bidding") -- settings submenu name | one line, ~40 chars | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_OWN_LIST_OF_TRADERS_TO", "Your own list of traders to bid on, on the Trader tab (View: Bids). Needs Trader and sales turned on.") -- settings submenu tooltip | long, wraps | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_PICK_THE_TRADERS_AND_THE", "You pick the traders and the amounts on the Trader tab, View: Bids. These only help you place them.") -- settings description | long, wraps | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_IT_SHOWS", "What it shows") -- settings header | one line, ~40 chars | trader bid helpers
ZO_CreateStringId("FURYSGUILDTOOLSET_SAY_YOUR_PLANNED_AMOUNT_AT_THE", "Say your planned amount at the trader") -- settings checkbox label | ~45 chars, wraps | trader bid helper in chat
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN_YOU_TALK_TO_A_TRADER", "When you talk to a trader that is on your list, chat says its place on your list, your planned amount and the bid already in.") -- settings checkbox tooltip | long, wraps | trader bid helper in chat
ZO_CreateStringId("FURYSGUILDTOOLSET_FILL_IN_THE_PLANNED_AMOUNT", "Fill in the planned amount") -- settings checkbox label | ~45 chars, wraps | prefill trader bid box
ZO_CreateStringId("FURYSGUILDTOOLSET_PUTS_YOUR_PLANNED_AMOUNT_IN_THE", "Puts your planned amount in the game's bid box when you pick the guild. You still press Bid yourself.") -- settings checkbox tooltip | long, wraps | prefill trader bid box
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN_IT_SHOWS", "When it shows") -- settings header | one line, ~40 chars | trader bid reminders
ZO_CreateStringId("FURYSGUILDTOOLSET_REMIND_ME_WHEN_PLANNED_BIDS_ARE", "Remind me when planned bids are missing") -- settings checkbox label | ~45 chars, wraps | trader bid reminders
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN_BIDDING_CLOSES_WITHIN_24_HOURS", "When bidding closes within 24 hours and a guild where you may bid has planned bids not in yet, a small alert says so: once when the 24 hours start (or at login) and once more in the last hour.") -- settings checkbox tooltip | long, wraps | trader bid reminders
ZO_CreateStringId("FURYSGUILDTOOLSET_THIS_WEEK", "This week (") -- fragment: joined as X .. date range .. ) | ~215 px column / drop-down | trader weeks
ZO_CreateStringId("FURYSGUILDTOOLSET_LAST_WEEK", "Last week (") -- fragment: joined as X .. date range .. ) | ~215 px column / drop-down | trader weeks
ZO_CreateStringId("FURYSGUILDTOOLSET_NEXT_WEEK", "Next week (") -- fragment: joined as X .. date range .. ) | ~215 px column / drop-down | trader weeks
ZO_CreateStringId("FURYSGUILDTOOLSET_ALL_WEEKS_SINCE", "All weeks (since ") -- fragment: joined as X .. date .. ) | drop-down label, ~30 chars | trader weeks
ZO_CreateStringId("FURYSGUILDTOOLSET_ALL_WEEKS", "All weeks") -- drop-down entry / filter button value | tight, ~15 chars | trader weeks
ZO_CreateStringId("FURYSGUILDTOOLSET_WEEK", "Week") -- column header in a list | 215 px, room ok | trader weeks
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_WEEKS_START_WHEN_TRADERS_CHANGE", "Trader weeks start when traders change hands on Tuesday.") -- column header tooltip | long, wraps | trader weeks start Tuesday
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_TRADER_YOU_WON_OR_HIRED", "The trader you won or hired for this week.") -- column header tooltip | long, wraps | won or hired guild trader
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS_SOLD_IN_THE_GUILD_STORE", "Items sold in the guild store.") -- column header tooltip | long, wraps | guild store sales
ZO_CreateStringId("FURYSGUILDTOOLSET_TAX_EARNED", "Tax earned") -- column header in a list | 120 px, ~15 chars | guild store tax income
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_S_SHARE_OF_EACH", "The guild's share of each sale, paid into the guild bank.") -- column header tooltip | long, wraps | guild store tax
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_MEMBERS_DEPOSITED_COUNTS_AS_GUILD", "Gold members deposited. Counts as guild revenue along with the tax.") -- column header tooltip | long, wraps | gold deposits to guild bank
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_COST", "Trader cost") -- column header in a list | 120 px, ~15 chars | guild trader cost
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_THIS_WEEK_S_TRADER_REALLY", "What this week's trader really cost: the winning bid (bids that lost are refunded) plus any trader hired outright. Hover a week for every bid.") -- column header tooltip | long, wraps | guild trader cost
ZO_CreateStringId("FURYSGUILDTOOLSET_REVENUE_COST", "Revenue - cost") -- column header in a list | 130 px, ~16 chars | guild trader profit
ZO_CreateStringId("FURYSGUILDTOOLSET_REVENUE_TAX_EARNED_PLUS_GOLD_MEMBERS", "Revenue (tax earned plus gold members deposited) minus the trader cost. Green when revenue paid for the trader, red when it didn't.") -- column header tooltip | long, wraps | guild trader profit
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERYTHING_THAT_LEFT_THE_BANK_FOR", "Everything that left the bank for this week: the trader cost, heraldry and gold members withdrew.") -- column header tooltip | long, wraps | gold leaving guild bank
ZO_CreateStringId("FURYSGUILDTOOLSET_WON_2", "won") -- list cell / tooltip word for a bid result | tight, ~12 chars | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_LOST_REFUNDED", "lost, refunded") -- list cell / tooltip word for a bid result | tight, ~20 chars | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_BIDDING_OPEN", "bidding open") -- list cell / tooltip word for a bid result | tight, ~15 chars | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_4", "Trader: ") -- fragment: joined as X .. trader name in week tooltip | tooltip | guild trader week
ZO_CreateStringId("FURYSGUILDTOOLSET_BIDDING_STILL_OPEN", " (bidding still open)") -- fragment: appended after trader name in week tooltip | tooltip | guild trader week
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_ITEMS_BY_SELLERS_SOLD_FOR", "Sales: %d (%d items) by %d sellers, sold for %s, tax %s") -- tooltip line: sales, items, sellers, gold, tax | no limit | guild store weekly sales
ZO_CreateStringId("FURYSGUILDTOOLSET_BIDS_FOR_THIS_WEEK_S_TRADER", "Bids for this week's trader, %s in all:") -- tooltip line: total gold | no limit | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_HIRED_OUTRIGHT", "Hired outright: ") -- fragment: joined as X .. list of traders in week tooltip | tooltip | hired guild trader
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_COST_KNOWN_AFTER_THE_TRADER", "Trader cost: known after the trader change") -- tooltip line | no limit | guild trader cost
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_COST_REVENUE_COVERED_OF_IT", "Trader cost: %s. Revenue covered %s of it.") -- tooltip line: cost, percent | no limit | guild trader cost vs revenue
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_COST_UNKNOWN_THE_BID_WAS", "Trader cost: unknown (the bid was placed before the addon could see it)") -- tooltip line | no limit | guild trader cost
ZO_CreateStringId("FURYSGUILDTOOLSET_REVENUE_TAX_MEMBER_DEPOSITS", "Revenue: %s (tax %s + member deposits %s)") -- tooltip line: revenue, tax, deposits | no limit | guild revenue
ZO_CreateStringId("FURYSGUILDTOOLSET_REVENUE_VS_THE_WEEK_BEFORE", "Revenue vs the week before: %s%s") -- tooltip line: +/- amount, percent | no limit | guild revenue trend
ZO_CreateStringId("FURYSGUILDTOOLSET_HERALDRY_2", "Heraldry: ") -- fragment: joined as X .. gold in week tooltip | tooltip | guild heraldry cost
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_IN_DEPOSITS_WITHDRAWN_BY_MEMBERS", "Gold: %s in (%d deposits), %s withdrawn by members (%d withdrawals)") -- tooltip line: gold in, count, gold out, count | no limit | guild bank gold
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_OUT_IN_ALL_TRADER_HERALDRY", "Gold out in all (trader, heraldry, withdrawals): %s") -- tooltip line: gold | no limit | guild bank gold out
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS_STACKS_IN_ITEMS_STACKS_OUT", "Items: %d stacks in (%d items), %d stacks out (%d items)") -- tooltip line: stacks in, items, stacks out, items | no limit | guild bank items
ZO_CreateStringId("FURYSGUILDTOOLSET_NET_TAX_AND_DEPOSITS_MINUS_GOLD", "Net (tax and deposits minus gold out): %s") -- tooltip line: gold | no limit | guild bank net gold
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_GOLD_COUNTED", "Bank gold: %s (counted %s)") -- tooltip line: gold, date | no limit | guild bank gold
ZO_CreateStringId("FURYSGUILDTOOLSET_ROSTER_JOINED_LEFT_KICKED", "Roster: %d joined, %d left, %d kicked") -- tooltip line: joined, left, kicked | no limit | guild roster changes
ZO_CreateStringId("FURYSGUILDTOOLSET_BIDDING", "|cB4B0D8bidding|r") -- list cell in Trader cost column, colored | 120 px, ~15 chars | trader bidding in progress
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS_THIS_MEMBER_SOLD_IN_THE", "Items this member sold in the guild store.") -- column header tooltip | long, wraps | member guild store sales
ZO_CreateStringId("FURYSGUILDTOOLSET_SOLD_FOR", "Sold for") -- column header in the Trader tab list | tight, 125-130px, ellipsis (also 1287, 1460) | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_TOTAL_PRICE_OF_WHAT_THEY_SOLD", "Total price of what they sold.") -- hover tip on a column header | long, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_TAX_MADE", "Tax made") -- column header in the Trader tab list | tight, 115px, ellipsis | guild sales tax
ZO_CreateStringId("FURYSGUILDTOOLSET_TAX_THE_GUILD_EARNED_FROM_THEIR", "Tax the guild earned from their sales.") -- hover tip on a column header | long, wraps | guild sales tax
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_GIVEN", "Gold given") -- column header in the Trader tab list | tight, 120px, ellipsis | guild bank deposits
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_THEY_DEPOSITED_IN_THE_GUILD", "Gold they deposited in the guild bank.") -- hover tip on a column header | long, wraps | guild bank deposits
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS_THEY_DEPOSITED_ITEMS_IN_THE", "Stacks they deposited (items in the hover text).") -- hover tip on a column header | long, wraps | guild bank deposits
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_THEY_WITHDREW", "Gold they withdrew.") -- hover tip on a column header | long, wraps | guild bank withdrawals
ZO_CreateStringId("FURYSGUILDTOOLSET_STACKS_THEY_WITHDREW", "Stacks they withdrew.") -- hover tip on a column header | long, wraps | guild bank withdrawals
ZO_CreateStringId("FURYSGUILDTOOLSET_PART_OF_IS_IN_THE_GUILD", "Part %d of %d is in the guild chat box. Press Enter to send it%s.") -- chat line, last %s gets the AND_THE_NEXT_PART fragment | no limit | posting to guild chat
ZO_CreateStringId("FURYSGUILDTOOLSET_AND_THE_NEXT_PART_FOLLOWS", ", and the next part follows") -- fragment: fills the last %s of PART_OF_IS_IN_THE_GUILD | no limit | posting to guild chat
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_POST_IS_IN_THE_GUILD", "Your post is in the guild chat box. Press Enter to send it.") -- chat line | no limit | posting to guild chat
ZO_CreateStringId("FURYSGUILDTOOLSET_NOBODY_IN_SOLD_ANYTHING", "Nobody in %s sold anything %s.") -- chat line, %s = guild, %s = period text like this week | no limit | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_COPY", "Copy ") -- fragment: right-click menu item, joined as X .. name | ~30 chars | member contact menu
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOUT_OUT", "Shout out ") -- fragment: menu item joined as X .. name .. IN_GUILD_CHAT | ~35 chars | praising a top seller
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_GUILD_CHAT", " in guild chat") -- fragment: menu item end, SHOUT_OUT .. name .. X | ~35 chars | praising a top seller
ZO_CreateStringId("FURYSGUILDTOOLSET_SOLD_LISTINGS_FOR_TAX_GAVE_AND", "%s, %s\nSold %d listings for %s (tax %s)\nGave %s and %d stacks (%d items)\nTook %s and %d stacks (%d items)\n|cB4B0D8%s|r") -- row hover tip, multi line | no limit | member sales and bank activity
ZO_CreateStringId("FURYSGUILDTOOLSET_SELLER_2", "Seller #") -- fragment: tooltip line joined as X .. rank .. RIGHT_CLICK_TO_WHISPER_MAIL | no limit | top sellers
ZO_CreateStringId("FURYSGUILDTOOLSET_RIGHT_CLICK_TO_WHISPER_MAIL", ". Right-click to whisper, mail ") -- fragment: SELLER_2 .. rank .. X .. name .. A_CONGRATULATIONS_NOTE | no limit | top sellers
ZO_CreateStringId("FURYSGUILDTOOLSET_A_CONGRATULATIONS_NOTE_OR_SHOUT_THEM", " a congratulations note, or shout them out in guild chat.") -- fragment: end of RIGHT_CLICK_TO_WHISPER_MAIL .. name .. X | no limit | top sellers
ZO_CreateStringId("FURYSGUILDTOOLSET_RIGHT_CLICK_TO_WHISPER_OR_MAIL", "Right-click to whisper or mail ") -- fragment: tooltip line joined as X .. name .. a period | no limit | member contact
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_TRADER_YOU_WON_OR_HIRED_2", "The trader you won or hired.") -- hover tip on a column header | long, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_WEEKS", "Weeks") -- column header 175px and View drop-down entry | ~20 chars | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_TRADER_WEEKS_YOU_HELD_IT", "The trader weeks you held it, in a row.") -- hover tip on a column header | long, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_COST", "Cost") -- column header in the Trader tab list | tight, 120px, ellipsis | guild trader cost
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_THOSE_WEEKS_COST_THE_WINNING", "What those weeks cost: the winning bids plus traders hired outright.") -- hover tip on a column header | long, wraps | guild trader cost
ZO_CreateStringId("FURYSGUILDTOOLSET_REVENUE", "Revenue") -- column header in the Trader tab list | tight, 120px, ellipsis | guild trader revenue
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_TAX_PLUS_GOLD_MEMBERS_DEPOSITED", "Sales tax plus gold members deposited in those weeks.") -- hover tip on a column header | long, wraps | guild trader revenue
ZO_CreateStringId("FURYSGUILDTOOLSET_REVENUE_MINUS_COST_AND_HOW_MUCH", "Revenue minus cost, and how much of the cost the revenue covered.") -- hover tip on a column header | long, wraps | guild trader profit
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_WEEK", "Sales / week") -- column header in the Trader tab list | tight, 95px, ellipsis, ~12 chars | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_AVERAGE_ITEMS_SOLD_PER_WEEK", "Average items sold per week.") -- hover tip on a column header | long, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_REVENUE_WK", "Revenue / wk") -- column header in the Trader tab list | tight, 110px, ellipsis, ~13 chars | guild trader revenue
ZO_CreateStringId("FURYSGUILDTOOLSET_AVERAGE_REVENUE_TAX_PLUS_MEMBER_DEPOSITS", "Average revenue (tax plus member deposits) per week.") -- hover tip on a column header | long, wraps | guild trader revenue
ZO_CreateStringId("FURYSGUILDTOOLSET_VS_BEFORE", "vs before") -- column header in the Trader tab list | tight, 100px, ellipsis, ~11 chars | guild trader comparison
ZO_CreateStringId("FURYSGUILDTOOLSET_REVENUE_PER_WEEK_COMPARED_WITH_THE", "Revenue per week compared with the trader before it.") -- hover tip on a column header | long, wraps | guild trader comparison
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_TRADER", "No trader") -- cell text in the Trader column (200px) | ~22 chars | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_WEEK_2", "week") -- word after a number in a tooltip, singular | short | guild trader weeks
ZO_CreateStringId("FURYSGUILDTOOLSET_WEEKS_2", "weeks") -- word after a number in a tooltip, plural | short | guild trader weeks
ZO_CreateStringId("FURYSGUILDTOOLSET_SOLD_ITEMS_FOR_TAX", "Sold %d items for %s, tax %s") -- row hover tip line | no limit | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_REVENUE_TAX_MEMBER_DEPOSITS_2", "Revenue %s (tax %s + member deposits %s)") -- row hover tip line | no limit | guild trader revenue
ZO_CreateStringId("FURYSGUILDTOOLSET_COST_2", "Cost %s") -- row hover tip line, %s = gold | no limit | guild trader cost
ZO_CreateStringId("FURYSGUILDTOOLSET_COST_SOME_WEEKS_BIDS_WERE_PLACED", "Cost: some weeks' bids were placed before the addon could see them") -- row hover tip line | no limit | guild trader cost
ZO_CreateStringId("FURYSGUILDTOOLSET_BEFORE_REVENUE_PER_WEEK_OVER", "Before: %s, %s revenue per week over %d %s") -- row hover tip line, last %s = week or weeks | no limit | guild trader comparison
ZO_CreateStringId("FURYSGUILDTOOLSET_NEXT_TRADER_CHANGE_IN", "Next trader change %s (in %s).") -- summary line above the list, %s = date, %s = time left | wraps | trader week change
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_TODAY_SINCE_MIDNIGHT_TAX", " Sales today (since midnight): %d, %s tax%s.") -- fragment of the summary line, last %s = STILL_READING or empty | wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_STILL_READING", " (still reading)") -- fragment: appended after a number or tax amount | short | guild history loading
ZO_CreateStringId("FURYSGUILDTOOLSET_ALL_GUILDS_3", "All guilds.") -- fragment: start of the summary line above the list | wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_A_GUILD_BELOW_TO_SEE", " Pick a guild below to see its trader and bank gold.") -- fragment: end of the summary line above the list | wraps | guild trader and bank gold
ZO_CreateStringId("FURYSGUILDTOOLSET_EACH_TRADER_YOU_HELD_AND_WHETHER", " Each trader you held, and whether its revenue (tax plus member deposits) paid for it.") -- fragment: end of the summary line (Traders view) | wraps | guild trader cost
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_BANK_GOLD", "%s: trader %s.%s Bank gold %s.%s %s") -- summary line above the list: guild, trader, bank gold, extras | wraps | guild trader and bank gold
ZO_CreateStringId("FURYSGUILDTOOLSET_COUNTED", "%s (counted %s)") -- fragment in the summary line: gold amount (counted time ago) | short | guild bank gold
ZO_CreateStringId("FURYSGUILDTOOLSET_UNKNOWN_UNTIL_YOU_OPEN_THIS_GUILD", "unknown until you open this guild bank") -- fragment in the summary line in place of the bank gold | wraps | guild bank gold
ZO_CreateStringId("FURYSGUILDTOOLSET_SOLD_GAVE_OR_TOOK_SOMETHING_CLICK", "%s, %s: %d %s sold, gave or took something. Click a column header to sort, right-click a member to whisper or mail them.") -- summary line above the list, 4th %s = member or members | wraps | member sales and bank activity
ZO_CreateStringId("FURYSGUILDTOOLSET_TOTALS_PER_TRADER_WEEK_TRADER_SALES", "Totals per trader week: trader, sales, tax, deposits, what the trader cost and whether revenue paid for it.") -- hover tip of a View drop-down entry | long, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBER_SALES", "Member sales") -- View drop-down entry in the Trader tab | ~25 chars | member sales
ZO_CreateStringId("FURYSGUILDTOOLSET_ONE_TRADER_WEEK_PER_MEMBER_WHAT", "One trader week per member: what they sold, the tax that earned, and the gold and items they gave to or took from the bank. Right-click a member to whisper or mail them.") -- hover tip of a View drop-down entry | long, wraps | member sales and bank activity
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADERS", "Traders") -- View drop-down entry in the Trader tab | ~25 chars | guild trader cost
ZO_CreateStringId("FURYSGUILDTOOLSET_EACH_TRADER_YOU_HELD_AND_WHETHER_2", "Each trader you held, and whether its revenue (tax plus member deposits) paid for it.") -- hover tip of a View drop-down entry | long, wraps | guild trader cost
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_PER_DAY", "Sales per day") -- View drop-down entry in the Trader tab | ~25 chars | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_AND_TAX_PER_DAY_MIDNIGHT", "Sales and tax per day (midnight to midnight on your PC's clock). The best day is marked. Tuesdays show the whole day, from both sides of the trader change.") -- hover tip of a View drop-down entry | long, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_THIS_WEEK_VS_LAST", "This week vs last") -- View drop-down entry in the Trader tab | ~25 chars | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_THIS_TRADER_WEEK_NEXT_TO_LAST", "This trader week next to last week, for each guild. This week is still running.") -- hover tip of a View drop-down entry | long, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_PROJECTED_WEEK", "Projected week") -- View drop-down entry in the Trader tab | ~25 chars | sales projection
ZO_CreateStringId("FURYSGUILDTOOLSET_WHERE_THIS_WEEK_S_SALES_AND", "Where this week's sales and tax end up at the pace so far, with what members deposited, against what the trader cost.") -- hover tip of a View drop-down entry | long, wraps | sales projection
ZO_CreateStringId("FURYSGUILDTOOLSET_AVERAGE_SALE_AND_SELLERS", "Average sale and sellers") -- View drop-down entry in the Trader tab | ~25 chars | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_PER_TRADER_WEEK_SALES_ITEMS_SELLERS", "Per trader week: sales, items, sellers, the average sale and the average tax per sale.") -- hover tip of a View drop-down entry | long, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_TOP_SELLERS", "Top sellers") -- View drop-down entry in the Trader tab | ~25 chars | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_WHO_SOLD_THE_MOST_AT_YOUR", "Who sold the most at your trader. Right-click a seller to whisper or mail them.") -- hover tip of a View drop-down entry | long, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_TOP_ITEMS", "Top items") -- View drop-down entry in the Trader tab | ~25 chars | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_SELLS_AT_YOUR_TRADER_BY", "What sells at your trader, by sales, items and gold.") -- hover tip of a View drop-down entry | long, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_TOP_BUYERS", "Top buyers") -- View drop-down entry in the Trader tab | ~25 chars | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_WHO_BUYS_THE_MOST_AT_YOUR", "Who buys the most at your trader.") -- hover tip of a View drop-down entry | long, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_BY_HOUR", "Sales by hour") -- View drop-down entry in the Trader tab | ~25 chars | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_WHEN_YOUR_TRADER_SELLS_BY_HOUR", "When your trader sells, by hour of the day on your PC's clock. Handy for timing listings.") -- hover tip of a View drop-down entry | long, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_BIDS_2", "Bids") -- View drop-down entry and column header (60px, very tight) | ~7 chars | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_OWN_LIST_OF_TRADERS_TO_2", "Your own list of traders to bid on, with your planned amounts, next to the bids the game says are in this week. You pick the traders and amounts; the list only checks that they went in as planned.") -- hover tip of a View drop-down entry | long, wraps | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_BID_HISTORY", "Bid history") -- View drop-down entry in the Trader tab | ~25 chars | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERY_TRADER_YOUR_GUILD_BID_ON", "Every trader your guild bid on in the kept trader weeks: how often the bid won, lost (that trader went for more) or was never opened (a higher bid of yours won first).") -- hover tip of a View drop-down entry | long, wraps | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_THIS_WEEK_2", "This week") -- When drop-down entry and column header (140px) | ~16 chars | trader week period
ZO_CreateStringId("FURYSGUILDTOOLSET_LAST_WEEK_2", "Last week") -- When drop-down entry and column header (140px) | ~16 chars | trader week period
ZO_CreateStringId("FURYSGUILDTOOLSET_LAST_4_WEEKS", "Last 4 weeks") -- When drop-down entry, shown on the button as When: X | ~20 chars | trader week period
ZO_CreateStringId("FURYSGUILDTOOLSET_ALL_KEPT_WEEKS", "All kept weeks") -- When drop-down entry, shown on the button as When: X | ~24 chars | trader week period
ZO_CreateStringId("FURYSGUILDTOOLSET_THIS_WEEK_3", "this week") -- fragment: period text inside sentences (Nobody in X sold anything this week) | short | trader week period
ZO_CreateStringId("FURYSGUILDTOOLSET_MIDNIGHT_TO_MIDNIGHT_ON_YOUR_PC", "Midnight to midnight on your PC's clock.") -- hover tip on a column header | long, wraps | sales per day
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS_4", "Items") -- column header in the Trader tab list | tight, 80px, ellipsis, ~7 chars, numeric column | items sold
ZO_CreateStringId("FURYSGUILDTOOLSET_ITEMS_SOLD_A_SALE_CAN_BE", "Items sold (a sale can be a stack).") -- hover tip on a column header | long, wraps | items sold
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_GUILD_S_SHARE_OF_THE_2", "The guild's share of the sales.") -- hover tip on a column header | long, wraps | guild sales tax
ZO_CreateStringId("FURYSGUILDTOOLSET_AVERAGE_SALE", "Average sale") -- column header (120px, ellipsis) and stats row label | ~12 chars | average sale value
ZO_CreateStringId("FURYSGUILDTOOLSET_SHARE", "Share") -- column header in the Trader tab list | tight, 80px, ellipsis, ~7 chars | share in percent
ZO_CreateStringId("FURYSGUILDTOOLSET_THIS_DAY_S_SHARE_OF_THE", "This day's share of the tax in the list.") -- hover tip on a column header | long, wraps | sales per day
ZO_CreateStringId("FURYSGUILDTOOLSET_BEST_DAY", "  best day|r") -- fragment: appended to a day name in a list cell, keeps the color end code | ~12 chars | sales per day
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_ITEMS_FOR_TAX", "%s: %d sales (%d items) for %s, %s tax.") -- row hover tip | no limit | sales per day
ZO_CreateStringId("FURYSGUILDTOOLSET_SELLERS_2", "Sellers") -- row label in stats list and column header (80px) | ~9 chars | sellers
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBER_DEPOSITS", "Member deposits") -- row label in the This week vs last list | ~28 chars | guild bank deposits
ZO_CreateStringId("FURYSGUILDTOOLSET_REVENUE_TAX_DEPOSITS", "Revenue (tax + deposits)") -- row label in the This week vs last list | ~28 chars | guild trader revenue
ZO_CreateStringId("FURYSGUILDTOOLSET_STILL_RUNNING_IT_IS_NOT_A", "Still running: it is not a whole week yet. See View: Projected week.") -- hover tip on a column header | long, wraps | trader week comparison
ZO_CreateStringId("FURYSGUILDTOOLSET_CHANGE_2", "Change %") -- column header in the Trader tab list | tight, 100px, ellipsis, ~11 chars | trader week comparison
ZO_CreateStringId("FURYSGUILDTOOLSET_THIS_TRADER_WEEK_SO_FAR_AGAINST", ": this trader week so far against the whole of last week.") -- fragment: row hover tip, row label .. X | no limit | trader week comparison
ZO_CreateStringId("FURYSGUILDTOOLSET_WEEK_DONE", "Week done") -- column header in the Trader tab list | tight, 90px, ellipsis, ~9 chars; value is a percent | sales projection
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_MUCH_OF_THIS_TRADER_WEEK", "How much of this trader week has passed.") -- hover tip on a column header | long, wraps | sales projection
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_SO_FAR", "Sales so far") -- column header in the Trader tab list | tight, 100px, ellipsis, ~11 chars | sales projection
ZO_CreateStringId("FURYSGUILDTOOLSET_TAX_SO_FAR", "Tax so far") -- column header in the Trader tab list | tight, 115px, ellipsis, ~12 chars | sales projection
ZO_CreateStringId("FURYSGUILDTOOLSET_PROJECTED_TAX", "Projected tax") -- column header in the Trader tab list | tight, 120px, ellipsis, ~13 chars | sales projection
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_TAX_SO_FAR_CARRIED_ON", "The tax so far, carried on at the same pace to the end of the week.") -- hover tip on a column header | long, wraps | sales projection
ZO_CreateStringId("FURYSGUILDTOOLSET_DEPOSITS_SO_FAR", "Deposits so far") -- column header in the Trader tab list | tight, 130px, ellipsis, ~14 chars | sales projection
ZO_CreateStringId("FURYSGUILDTOOLSET_GOLD_MEMBERS_DEPOSITED_THIS_WEEK_SO", "Gold members deposited this week so far. Not carried forward: deposits come in lumps.") -- hover tip on a column header | long, wraps | sales projection
ZO_CreateStringId("FURYSGUILDTOOLSET_TAX_COST", "Tax - cost") -- column header in the Trader tab list | tight, 140px, ellipsis | sales projection
ZO_CreateStringId("FURYSGUILDTOOLSET_PROJECTED_TAX_MINUS_WHAT_THE_TRADER", "Projected tax minus what the trader cost: whether sales alone pay for the trader.") -- hover tip on a column header | long, wraps | sales projection
ZO_CreateStringId("FURYSGUILDTOOLSET_WITH_DEPOSITS", "With deposits") -- column header in the Trader tab list | tight, 160px, ellipsis | sales projection
ZO_CreateStringId("FURYSGUILDTOOLSET_PROJECTED_TAX_PLUS_THE_DEPOSITS_SO", "Projected tax plus the deposits so far, minus what the trader cost.") -- hover tip on a column header | long, wraps | sales projection
ZO_CreateStringId("FURYSGUILDTOOLSET_OF_THE_TRADER_WEEK_HAS_PASSED", "%s: %d%% of the trader week has passed. At this pace the week ends near %d sales and %s tax.%s") -- row hover tip, last %s = WITH_IN_MEMBER_DEPOSITS or TRADER_COST_ISN_T_KNOWN | no limit | sales projection
ZO_CreateStringId("FURYSGUILDTOOLSET_WITH_IN_MEMBER_DEPOSITS_SO_FAR", " With %s in member deposits so far, that is %s against the trader's %s.") -- fragment: appended to OF_THE_TRADER_WEEK_HAS_PASSED | no limit | sales projection
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_TRADER_COST_ISN_T_KNOWN", " The trader cost isn't known for this week.") -- fragment: appended to OF_THE_TRADER_WEEK_HAS_PASSED | no limit | sales projection
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_WHO_SOLD_AT_LEAST_ONCE", "Members who sold at least once.") -- hover tip on a column header | long, wraps | sellers
ZO_CreateStringId("FURYSGUILDTOOLSET_TAX_PER_SALE", "Tax per sale") -- column header in the Trader tab list | tight, 105px, ellipsis, ~12 chars | guild sales tax
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_BY_SELLERS_ON_AVERAGE_TAX", "%s: %d sales by %d sellers, %s on average (%s tax each).") -- row hover tip | no limit | average sale value
ZO_CreateStringId("FURYSGUILDTOOLSET_SHARE_OF_TAX", "Share of tax") -- column header in the Trader tab list | tight, 110px, ellipsis, ~12 chars | top sellers
ZO_CreateStringId("FURYSGUILDTOOLSET_WEEKS_SOLD", "Weeks sold") -- column header in the Trader tab list | tight, 100px, ellipsis, ~11 chars | top sellers
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_WEEKS_IN_THE_PERIOD_THEY", "Trader weeks in the period they sold in.") -- hover tip on a column header | long, wraps | top sellers
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_FOR_TAX_RIGHT_CLICK_TO", "%s, %s: %d sales for %s, %s tax. Right-click to whisper, mail or copy the name.") -- row hover tip | no limit | top sellers
ZO_CreateStringId("FURYSGUILDTOOLSET_PRICE_EACH", "Price each") -- column header in the Trader tab list | tight, 110px, ellipsis | top items
ZO_CreateStringId("FURYSGUILDTOOLSET_AVERAGE_PRICE_PER_SINGLE_ITEM", "Average price per single item.") -- hover tip on a column header | long, wraps | top items
ZO_CreateStringId("FURYSGUILDTOOLSET_SHARE_OF_EVERYTHING_SOLD_IN_THE", "Share of everything sold in the list (by gold).") -- hover tip on a column header | long, wraps | top items
ZO_CreateStringId("FURYSGUILDTOOLSET_SOLD_TIMES_ITEMS_FOR_EACH_ON", "%s: sold %d times (%d items) for %s, %s each on average.") -- row hover tip | no limit | top items
ZO_CreateStringId("FURYSGUILDTOOLSET_PURCHASES", "Purchases") -- column header in the Trader tab list | tight, 100px, ellipsis | top buyers
ZO_CreateStringId("FURYSGUILDTOOLSET_SPENT", "Spent") -- column header in the Trader tab list | tight, 130px, ellipsis | top buyers
ZO_CreateStringId("FURYSGUILDTOOLSET_TAX_IT_MADE", "Tax it made") -- column header in the Trader tab list | tight, 115px, ellipsis | top buyers
ZO_CreateStringId("FURYSGUILDTOOLSET_AVERAGE_BUY", "Average buy") -- column header in the Trader tab list | tight, 115px, ellipsis, ~12 chars | top buyers
ZO_CreateStringId("FURYSGUILDTOOLSET_WHETHER_THEY_ARE_IN_THAT_GUILD", "Whether they are in that guild now.") -- hover tip on a column header | long, wraps | top buyers, guild membership
ZO_CreateStringId("FURYSGUILDTOOLSET_BOUGHT_TIMES_AT_S_TRADER_FOR", "%s bought %d times at %s's trader for %s. Right-click to whisper or copy the name.") -- row hover tip, 3rd %s = guild name | no limit | top buyers
ZO_CreateStringId("FURYSGUILDTOOLSET_HOUR_2", "Hour") -- column header in the Trader tab list | tight, 200px, ellipsis | sales by hour
ZO_CreateStringId("FURYSGUILDTOOLSET_ON_YOUR_PC_S_CLOCK", "On your PC's clock.") -- hover tip on a column header | long, wraps | sales by hour
ZO_CreateStringId("FURYSGUILDTOOLSET_SHARE_OF_SALES", "Share of sales") -- column header in the Trader tab list | tight, 120px, ellipsis, ~13 chars | sales by hour
ZO_CreateStringId("FURYSGUILDTOOLSET_BUSIER_HOURS_HAVE_LONGER_BARS", "Busier hours have longer bars.") -- hover tip on a bar chart column | long, wraps | sales by hour
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_FOR", "%s: %d sales for %s.") -- row hover tip | no limit | sales by hour
ZO_CreateStringId("FURYSGUILDTOOLSET_EDIT_PLANNED_AMOUNT", "Edit planned amount") -- right-click menu item | ~30 chars | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_MOVE_DOWN", "Move down") -- right-click menu item, moves a row in your bid list | ~30 chars | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_MOVE_UP", "Move up") -- right-click menu item, moves a row in your bid list | ~30 chars | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_TO_MY_LIST", "Add to my list") -- right-click menu item | ~30 chars | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_PORT_TO_TRADER", "Port to trader") -- right-click menu item, travels to the trader | ~30 chars | travel to a guild trader
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVE_FROM_MY_LIST", "Remove from my list") -- right-click menu item | ~30 chars | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_ABOUT_M_FROM_THE_WAYSHRINE_YOU", " About %d m from the wayshrine you arrived at.") -- fragment: appended to a trader location line in a hover tip | no limit | trader location
ZO_CreateStringId("FURYSGUILDTOOLSET_WHERE_IT_STANDS_ISN_T_KNOWN", ": where it stands isn't known yet. Talk to it once and it is remembered.") -- fragment: trader name .. X, hover tip | no limit | trader location
ZO_CreateStringId("FURYSGUILDTOOLSET_ITS_PLACE_ON_YOUR_LIST_YOUR", "Its place on your list. Your list's order is yours: the game opens the highest bid first, so put your amounts in the order you want.") -- hover tip on the # column header | long, wraps | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_PLANNED", "Planned") -- column header in the Trader tab list | tight, 120px, ellipsis | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_OWN_AMOUNT_RIGHT_CLICK_A", "Your own amount. Right-click a row to type it.") -- hover tip on a column header | long, wraps | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_PLACED", "Placed") -- column header in the Trader tab list | tight, 120px, ellipsis; a bid that is in | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_BID_THAT_IS_IN_FROM", "The bid that is in, from the game's weekly bids list (the same list as the game's View weekly bids).") -- hover tip on a column header | long, wraps | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_PLACED_BY", "Placed by") -- column header in the Trader tab list | tight, 150px, ellipsis | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_CHECKS_ONLY_THAT_THE_BIDS_WENT", "Checks only that the bids went in as you planned: not in yet, under or over your plan, two bids at the same amount, a bid that's in but not on your list.") -- hover tip on the Note column header | long, wraps | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_RANK_CAN_T_SEE_BIDS", "your rank can't see bids here") -- cell text in the Note column (220px) | ~30 chars, ellipsis | guild rank permissions, bids
ZO_CreateStringId("FURYSGUILDTOOLSET_ON_YOUR_LIST", "#%d on your %s list.") -- row hover tip line, %s = guild name | no limit | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_BID_IN_BY", "Bid in: %s by %s, %s.") -- row hover tip line: amount, who, date | no limit | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_RIGHT_CLICK_FOR_OPTIONS", "|cB4B0D8Right-click for options.|r") -- last line of a row hover tip | no limit | context menu hint
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_RANK_CAN_T_SEE_TRADER", "Your rank can't see trader bids in the guilds shown.") -- summary line above the list | wraps | guild rank permissions, bids
ZO_CreateStringId("FURYSGUILDTOOLSET_LOST", "Lost") -- Show drop-down entry and column header (60px, very tight) | ~7 chars | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_OPENED", "Not opened") -- Show drop-down entry and column header (100px) | ~11 chars | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_WON_3", "Won") -- Show drop-down entry and column header (60px, very tight) | ~7 chars | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_LOST_IT_WENT_FOR_MORE", "lost (it went for more)") -- bid result word in a list cell or tip | ~30 chars | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_OPENED_A_HIGHER_BID_OF", "not opened (a higher bid of yours won)") -- bid result word in a list cell or tip | ~40 chars | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_WON_HERE_AT", "won here at %s (%s)") -- fragment: joined with commas after YOUR_GUILD_S_BIDS in a hover tip | no limit | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_LOST_HERE_AT", "lost here at %s (%s)") -- fragment: joined with commas after YOUR_GUILD_S_BIDS in a hover tip | no limit | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_GUILD_S_BIDS", "Your guild's bids: ") -- fragment: hover tip, X .. won here at .., lost here at .. | no limit | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_YOUR_GUILD_S_BIDS_HERE_WERE", "Your guild's bids here were never opened.") -- hover tip line | no limit | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_BIDS_YOUR_GUILD_PLACED_THERE_IN", "Bids your guild placed there in the kept trader weeks.") -- hover tip on a column header | long, wraps | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENED_AND_LOST_THAT_TRADER_WENT", "Opened and lost: that trader went for more than the bid.") -- hover tip on a column header | long, wraps | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_REFUNDED_WITHOUT_BEING_OPENED_A_HIGHER", "Refunded without being opened: a higher bid of yours won first.") -- hover tip on a column header | long, wraps | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_WON_HERE_AT_2", "Won here at") -- column header in the Trader tab list | tight, 130px, ellipsis, ~12 chars, gold amount below | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_LATEST_AMOUNT_THAT_WON_THERE", "The latest amount that won there.") -- hover tip on a column header | long, wraps | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_LOST_HERE_AT_2", "Lost here at") -- column header in the Trader tab list | tight, 130px, ellipsis, ~12 chars, gold amount below | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_HIGHEST_AMOUNT_THAT_LOST_THERE", "The highest amount that lost there (it went for more).") -- hover tip on a column header | long, wraps | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_LAST_BID", "Last bid") -- column header in the Trader tab list | tight, 200px, ellipsis | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_NEVER_2", "|c8A86B0never|r") -- list cell in place of a gold amount, keeps color code | ~10 chars | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_NOT_OPENED_2", "not opened") -- list cell fragment: date, X | ~20 chars | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_ONE_GUILD_IN_THE_GUILD", "Pick one guild in the Guild drop-down first, so Guild Toolset knows whose list to add to.") -- chat line | no limit | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_M", " (%d m)") -- fragment: distance in meters after a trader location in a menu | short | trader location
ZO_CreateStringId("FURYSGUILDTOOLSET_ON_YOUR_LIST_2", " (on your list)") -- fragment: appended to a trader entry in the Add trader menu | short | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLY_ROWS_MATCHING_THE_SEARCH_BOX", "%s |cFFC857Only rows matching \"%s\" (the search box).|r") -- list description line, first %s = view tip, second = search text | wraps | search filter
ZO_CreateStringId("FURYSGUILDTOOLSET_PERIOD", "Period: ") -- fragment: list description, X .. period text | wraps | trader week period
ZO_CreateStringId("FURYSGUILDTOOLSET_KEPT_FOR_THE_LAST_TRADER_WEEKS", "Kept for the last %d trader weeks, for the guilds ticked in the guild settings.") -- list description line | wraps | data kept, guild settings
ZO_CreateStringId("FURYSGUILDTOOLSET_FOR_THE_GUILDS_TICKED_IN_THE", "For the guilds ticked in the guild settings.") -- list description line | wraps | guild settings
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLY_ROWS_MATCHING_THE_SEARCH_BOX_2", "|cFFC857Only rows matching \"%s\" (the search box).|r") -- list description line, %s = search text | wraps | search filter
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_WHICH_TRADER_WEEK_TO_SHOW", "Pick which trader week to show, or All weeks for each member's totals over everything stored. The addon keeps %d weeks (\"Weeks to keep\" in settings) and the first time it could only read back as far as the first-run look-back.") -- hover tip on the week picker | long, wraps | trader week period
ZO_CreateStringId("FURYSGUILDTOOLSET_POST_TOP_TEN", "Post top ten") -- Fury toolbar button in the Trader tab (font shrinks to 13) | ~16 chars | posting top sellers to guild chat
ZO_CreateStringId("FURYSGUILDTOOLSET_PUT_THE_TOP_TEN_SELLERS", "Put the top ten sellers ") -- fragment: tip, X .. period .. BY_SOLD_FOR_IN_THE_GUILD | long, wraps | posting top sellers to guild chat
ZO_CreateStringId("FURYSGUILDTOOLSET_BY_SOLD_FOR_IN_THE_GUILD", " (by Sold for) in the guild chat box, ready for you to press Enter. A long list is split into parts: each part follows after you send the one before. With more than one guild shown, pick the guild.") -- fragment: button tip, PUT_THE_TOP_TEN_SELLERS .. period .. X | long, wraps | posting top sellers to guild chat
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_AND_SALES_TRACKING", "Trader and sales tracking") -- feature name in an off notice of the Trader tab | ~35 chars | feature on/off
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOWS_WHAT_EACH_WEEK_S_GUILD", "Shows what each week's guild trader cost, every bid, and whether sales tax and member deposits paid for it.") -- about text of the Trader tab | long, wraps | guild trader overview
ZO_CreateStringId("FURYSGUILDTOOLSET_VIEW_MEMBER_SALES_SHOWS_ONE_TRADER", "View: Member sales shows one trader week per member: what they sold, the tax that earned, and the gold and items they gave or took.") -- about text of the Trader tab | long, wraps | member sales
ZO_CreateStringId("FURYSGUILDTOOLSET_TOTALS_ARE_PER_TRADER_WEEK_FROM", "Totals are per trader week, from the guild history LibHistoire has saved. The first weeks fill in a little after you turn it on.") -- about text of the Trader tab | long, wraps | guild history (LibHistoire)
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_SALES_OR_BANK_ACTIVITY_FOR", "No sales or bank activity for this week yet.") -- empty list text | wraps | member sales
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_TRADER_WEEKS_YET_THEY_FILL", "No trader weeks yet. They fill in as guild history loads.") -- empty list text | wraps | guild history loading
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_MANAGEMENT_WHAT_EACH_WEEK_S", "Trader management: what each week's trader cost, every bid, and whether revenue (tax plus member deposits) paid for it.") -- hover tip of the Trader tab button | long, wraps | guild trader overview
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_WHAT_TO_SHOW_WEEKS_MEMBER", "Pick what to show: weeks, member sales, traders, sales per day, this week against last, the projected week, average sale and sellers, top sellers, top items, top buyers, sales by hour, your bids or your bid history.") -- hover tip of the View drop-down button | long, wraps | list views
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_WHICH_TRADER_WEEKS_TO_COUNT", "Pick which trader weeks to count.") -- hover tip of the When drop-down button | long, wraps | trader week period
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_WHICH_BIDS_TO_SHOW_ALL", "Pick which bids to show: all, or only traders where a bid lost, was never opened, or won.") -- hover tip of the Show drop-down button | long, wraps | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_ADD_TRADER", "Add trader") -- Fury toolbar button in the Bids view (font shrinks to 13) | ~16 chars | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_ADDS_A_TRADER_TO_YOUR_LIST", "Adds a trader to your list, picked from every guild trader by zone. It goes to the bottom with no amount: right-click it to type yours. Needs one guild picked in the Guild drop-down.") -- hover tip of the Add trader button | long, wraps | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_CHECK_BIDS", "Check bids") -- Fury toolbar button in the Bids view (font shrinks to 13) | ~16 chars | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_ASKS_THE_GAME_FOR_THIS_WEEK", "Asks the game for this week's bids again and says in chat how they stand against your list.") -- hover tip of the Check bids button | long, wraps | guild trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_ONE_GUILD_IN_THE_GUILD_2", "Pick one guild in the Guild drop-down first.") -- chat line | no limit | trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_NEXT_TRADER", "Next trader") -- button in the Trader tab bid toolbar (LibFury) | tight, ~14 chars (font shrinks to 13) | trader bids
ZO_CreateStringId("FURYSGUILDTOOLSET_TAKES_YOU_TO_THE_FIRST_TRADER", "Takes you to the first trader on your list with no bid in yet, or with a bid under your plan, top of the list first. You still walk to the trader and press Bid. Also on a key: Controls > Fury's Guild Toolset.") -- button tooltip | long, wraps | trader bids, travel to next guild trader
ZO_CreateStringId("FURYSGUILDTOOLSET_KEEP_WEEKLY_TRADER_AND_BANK_TOTALS", "Keep weekly trader and bank totals") -- settings checkbox label | ~45 chars, wraps | trader and sales weekly totals
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_STORE_SALES_AND_TAX_TRADER", "Guild store sales and tax, trader bids, and bank gold and item donations per trader week, for every guild.") -- settings tooltip | long, wraps | trader and sales weekly totals
ZO_CreateStringId("FURYSGUILDTOOLSET_WEEKS_TO_KEEP", "Weeks to keep") -- settings slider label | ~45 chars, wraps | trader week history
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_MANY_TRADER_WEEKS_TO_KEEP", "How many trader weeks to keep, including this one. The first time, the addon can only read as far back as the first-run look-back setting.") -- settings tooltip | long, wraps | trader week history
ZO_CreateStringId("FURYSGUILDTOOLSET_CHAT_LINES", "Chat lines") -- settings box header | one line, ~40 chars | chat message levels
ZO_CreateStringId("FURYSGUILDTOOLSET_WHICH_OF_THIS_PAGE_S_CHAT", "Which of this page's chat lines show.") -- settings header tooltip | long, wraps | chat message levels
ZO_CreateStringId("FURYSGUILDTOOLSET_CLICK_TO_SHOW_OR_HIDE_THE", "Click to show or hide the ") -- fragment: joined as X .. box name .. Y (tooltip) | n/a | settings boxes
ZO_CreateStringId("FURYSGUILDTOOLSET_BOX_ITS_SETTINGS_ARE_ON_A", " box. Its settings are on a page of their own.") -- fragment: joined as X .. box name .. Y (tooltip) | n/a | settings boxes
ZO_CreateStringId("FURYSGUILDTOOLSET_OPEN_5", "Open ") -- fragment: button joined as X .. page name .. Y, half width | tight, ~14 chars, cut off | settings pages
ZO_CreateStringId("FURYSGUILDTOOLSET_SETTINGS", " settings") -- fragment: button joined as X .. page name .. Y, half width | tight, ~14 chars, cut off | settings pages
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE", "Opens the ") -- fragment: tooltip joined as X .. page name .. Y | n/a | settings pages
ZO_CreateStringId("FURYSGUILDTOOLSET_SETTINGS_PAGE_2", " settings page.") -- fragment: tooltip joined as X .. page name .. Y | n/a | settings pages
ZO_CreateStringId("FURYSGUILDTOOLSET_OPEN_GUILD_RULES_SETTINGS", "Open Guild rules settings") -- settings button, half width | tight, ~14 chars, text is cut off | per-guild rules page
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILDS_TO_GET_ALERTS_FROM", "Guilds to get alerts from") -- settings box header and box name, referenced as 1. in other texts | one line, ~40 chars | alert guild selection
ZO_CreateStringId("FURYSGUILDTOOLSET_WHICH_OF_YOUR_GUILDS_THE_ALERTS", "Which of your guilds the alerts watch.") -- settings header tooltip | long, wraps | alert guild selection
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_ALERTS_HOPPER_ALERTS_WATCHLIST_ALERTS", "Bank alerts, hopper alerts, watchlist alerts, inactivity, bank space and auto-demote only happen in the guilds ticked here. Guild history is read and logged only for the ticked guilds, so LibHistoire has less to download. Each ticked guild gets its own box on the Guild rules page (after a reload).") -- settings description text | long, wraps | alert guild selection
ZO_CreateStringId("FURYSGUILDTOOLSET_TICKING_OR_UNTICKING_A_GUILD_ADDS", "Ticking or unticking a guild adds or removes its box on the Guild rules page after a reload.") -- settings checkbox tooltip | long, wraps | alert guild selection
ZO_CreateStringId("FURYSGUILDTOOLSET_N2_BANK_LIMITS", "2. Bank limits") -- numbered part header in a guild box on the Guild rules page | one line, ~40 chars | guild bank limits
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_MUCH_A_MEMBER_MAY_TAKE", "How much a member may take from the guild bank in a day before you get a warning, a demotion flag or a kick flag. Nothing happens to a member without your click.") -- description under a numbered part on the Guild rules page | long, wraps | guild bank limits
ZO_CreateStringId("FURYSGUILDTOOLSET_N3_BANK_WHO_TO_IGNORE", "3. Bank: who to ignore") -- numbered part header in a guild box on the Guild rules page | one line, ~40 chars | bank alerts ignore list
ZO_CreateStringId("FURYSGUILDTOOLSET_N4_BANK_ACTIONS_AND_MAIL", "4. Bank: actions and mail") -- numbered part header in a guild box on the Guild rules page | one line, ~40 chars | bank warn, demote and mail
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_WARN_AND_DEMOTE_DO_THE_2", "What Warn and Demote do, the texts they send, and auto-demote. Auto-demote is the only thing the toolset ever does by itself, and only if you turn it on here.") -- description under a numbered part on the Guild rules page | long, wraps | bank warn, demote and auto-demote
ZO_CreateStringId("FURYSGUILDTOOLSET_N5_BANK_PUT_BACK", "5. Bank: put back") -- numbered part header in a guild box on the Guild rules page | one line, ~40 chars | bank stacks put back
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_LONG_A_MEMBER_HAS_TO", "How long a member has to put a stack back before it counts as taken.") -- description under a numbered part on the Guild rules page | long, wraps | bank stacks put back
ZO_CreateStringId("FURYSGUILDTOOLSET_N6_BANK_SPACE", "6. Bank space") -- numbered part header in a guild box on the Guild rules page | one line, ~40 chars | guild bank capacity
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_FULL_THIS_GUILD_S_BANK", "How full this guild's bank is when you get the nearly full alert.") -- description under a numbered part on the Guild rules page | long, wraps | guild bank capacity
ZO_CreateStringId("FURYSGUILDTOOLSET_N7_BANK_HOPPERS_AND_WATCHLIST", "7. Bank hoppers and watchlist") -- numbered part header in a guild box on the Guild rules page | one line, ~40 chars | bank hoppers and watchlist
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_SOON_AFTER_JOINING_A_LEAVE_2", "How soon after joining a leave counts as a hop, and what happens with the watchlist.") -- description under a numbered part on the Guild rules page | long, wraps | bank hoppers and watchlist
ZO_CreateStringId("FURYSGUILDTOOLSET_N8_INACTIVE_MEMBERS", "8. Inactive members") -- numbered part header in a guild box on the Guild rules page | one line, ~40 chars | guild inactivity
ZO_CreateStringId("FURYSGUILDTOOLSET_DAYS_OFFLINE_BEFORE_A_MEMBER_IS", "Days offline before a member is listed as inactive, for each rank. The switch here is this guild's own.") -- description under a numbered part on the Guild rules page | long, wraps | guild inactivity
ZO_CreateStringId("FURYSGUILDTOOLSET_N9_CONTACT_TEXTS_AND_MAILS", "9. Contact texts and mails") -- numbered part header in a guild box on the Guild rules page | one line, ~40 chars | whisper and mail texts
ZO_CreateStringId("FURYSGUILDTOOLSET_OFF_RIGHT_NOW_THIS_DOES_NOTHING", "\n|cFFC857Off right now: this does nothing until you turn on Guild Toolset settings > ") -- fragment: appended to a part description as X .. box name .. .|r, colored | n/a | feature switched off
ZO_CreateStringId("FURYSGUILDTOOLSET_EVERY_GUILD_YOU_TICKED_HAS_ITS", "Every guild you ticked has its own rules here, so a strict trading guild and a relaxed social guild can run side by side. Open a guild's box, set it up, then copy it to the next guild. Only ticked guilds show: Guild Toolset settings > 1. Guilds to get alerts from.") -- description at the top of the Guild rules page | long, wraps | per-guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_START_HERE", "Start here") -- settings button, half width | tight, ~14 chars, text is cut off | setup walkthrough
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_SHORT_GUIDE_THAT_GETS", "Opens the short guide that gets you started (/fgt start). Its steps Set up one guild and Each guild has its own rules are about this page.") -- settings button tooltip | long, wraps | setup walkthrough
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_REPORT_WINDOW_FGT", "Opens the report window (/fgt).") -- settings button tooltip | long, wraps | report window
ZO_CreateStringId("FURYSGUILDTOOLSET_RESCAN_ALERTS", "Rescan alerts") -- settings button, half width | tight, ~14 chars, text is cut off | rebuild bank alerts from history
ZO_CreateStringId("FURYSGUILDTOOLSET_REBUILDS_BANK_ALERTS_AND_THE_HOPPER", "Rebuilds bank alerts and the hopper report from the History log using your current rules. No reload needed. Use it after changing limits or who to ignore.") -- settings button tooltip | long, wraps | rebuild bank alerts from history
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_GUILD_IS_TICKED_YET_TICK", "No guild is ticked yet. Tick at least one in Guild Toolset settings > 1. Guilds to get alerts from, then reload, to set its rules here.") -- settings description text | long, wraps | per-guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_N1_COPY_RULES_FROM_ANOTHER_GUILD", "1. Copy rules from another guild") -- numbered part header in a guild box on the Guild rules page | one line, ~40 chars | copy guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_ONE_GUILD_THE_WAY_YOU_2", "Set one guild the way you like it, then give the next one the same rules here.") -- settings description text | long, wraps | copy guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_COPY_RULES_FROM", "Copy rules from") -- settings drop-down label, half width | ~20 chars, wraps | copy guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_A_GUILD_THEN_CLICK_COPY", "Pick a guild, then click Copy to give this guild the same settings.") -- settings drop-down tooltip | long, wraps | copy guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_COPY_2", "Copy") -- settings button, half width; also export window title | tight, ~14 chars | copy guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_COPIES_EVERY_SETTING_IN_THIS_BOX", "Copies every setting in this box from the guild picked on the left, except the limit for each rank (ranks differ between guilds). Asks first.") -- settings button tooltip | long, wraps | copy guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_REPLACES_THIS_GUILD_S_SETTINGS_WITH", "Replaces this guild's settings with the other guild's. Click Rescan alerts afterwards.") -- settings button warning | long, wraps | copy guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_COPY_RULES", "Copy rules") -- confirm dialog title | one line, ~30 chars | copy guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_REPLACE_THE_RULES_OF_WITH_THE", "Replace the rules of %s with the rules of %s?\n\nThe limit for each rank is not copied. This can't be undone.") -- confirm dialog text, %s = guild names (target, source) | long, wraps | copy guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_COPIED_THE_RULES_FROM_TO", "Copied the rules from %s to %s.") -- chat line, %s = guild names (source, target) | no limit | copy guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_GET_ALERTS_FROM_ONE_GUILD", "You get alerts from one guild only, so there is nothing to copy. Tick a second guild and its box gets a Copy button.") -- settings description text | long, wraps | copy guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_RULES_FOR", "Rules for ") -- fragment: submenu name joined as X .. guild name | one line, ~40 chars | per-guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_CLICK_TO_SHOW_OR_HIDE_THE_2", "Click to show or hide the rules for ") -- fragment: submenu tooltip joined as X .. guild name .. Y | n/a | per-guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_NINE_NUMBERED_PARTS_COPY_BANK_LIMITS", ". Nine numbered parts: copy, bank limits, who to ignore, actions and mail, put back, bank space, hoppers, inactive members, contact texts.") -- fragment: submenu tooltip joined as X .. guild name .. Y | n/a | per-guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_UP_FIRST", "Set up first") -- group header on the main settings page | one line, ~40 chars | settings layout
ZO_CreateStringId("FURYSGUILDTOOLSET_FIRST_SCAN_AND_RESCAN", "First scan and rescan") -- settings box header and box name | one line, ~40 chars | first history scan and rescan
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_2", "Bank") -- group header on the main settings page | one line, ~40 chars | guild bank
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_AND_TRADER", "Members and trader") -- group header on the main settings page | one line, ~40 chars | settings layout
ZO_CreateStringId("FURYSGUILDTOOLSET_PAGES_OF_THEIR_OWN", "Pages of their own") -- group header on the main settings page | one line, ~40 chars | settings layout
ZO_CreateStringId("FURYSGUILDTOOLSET_MORE_2", "More") -- group header on the main settings page | one line, ~40 chars | settings layout
ZO_CreateStringId("FURYSGUILDTOOLSET_AN_OFFICER_S_TOOLKIT_FGT_OPENS", "An officer's toolkit. /fgt opens the report window. Alerts come to you in chat and on screen while you play, and nothing happens to a member without your click. Each feature below sits in its own box: click a box to open it.") -- description at the top of the main settings page | long, wraps | addon overview
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_A_SHORT_GUIDE_THAT_GETS", "Opens a short guide that gets you started (/fgt start): your guilds, the features you want, one guild's basics, the Guild rules page and LibHistoire. Every choice there is also here.") -- settings button tooltip | long, wraps | setup walkthrough
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_FAR_BACK_THE_FIRST_SCAN", "How far back the first scan reads, and rebuilding the alerts.") -- settings header tooltip | long, wraps | first history scan and rescan
ZO_CreateStringId("FURYSGUILDTOOLSET_FIRST_RUN_LOOK_BACK_DAYS", "First run: look back (days)") -- settings slider label | ~45 chars, wraps | first history scan
ZO_CreateStringId("FURYSGUILDTOOLSET_HOW_FAR_BACK_TO_SCAN_THE", "How far back to scan the first time a guild is checked (up to what LibHistoire has saved). Later logins pick up where the last session stopped, so changing it only affects guilds the toolset has not read yet. The Members tab always reads all saved roster history.") -- settings slider tooltip | long, wraps | first history scan
ZO_CreateStringId("FURYSGUILDTOOLSET_REBUILDS_BANK_ALERTS_AND_THE_HOPPER_2", "Rebuilds bank alerts and the hopper report from the History log using your current settings. No reload needed. Use it after changing thresholds or ignored ranks.") -- settings button tooltip | long, wraps | rebuild bank alerts from history
ZO_CreateStringId("FURYSGUILDTOOLSET_EACH_GUILD_S_OWN_RULES_ARE", "Each guild's own rules are on the Guild rules page; the button here opens it.") -- settings header tooltip | long, wraps | per-guild rules
ZO_CreateStringId("FURYSGUILDTOOLSET_EACH_GUILD_YOU_TICKED_HAS_ITS", "Each guild you ticked has its own box of rules on its own page, \"Fury's Guild Toolset - Guild rules\" in the Add-Ons list: bank limits, who to ignore, actions and mail, put back, bank space, hoppers, inactive members and contact texts.") -- settings description text | long, wraps | per-guild rules page
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_SETTINGS_PAGE_3", "Opens the Guild rules settings page.") -- settings button tooltip | long, wraps | per-guild rules page
ZO_CreateStringId("FURYSGUILDTOOLSET_PENDING_APPLICATIONS_2", "Pending applications") -- Command Center tile title | one line, ~25 chars (guess) | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_REVIEW", "Review") -- Command Center tile action button | tight, ~10 chars (guess) | review pending items
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_GAME_S_APPLICATIONS_PAGE", "Opens the game's Applications page for the guild with the most waiting, where you accept or decline them.") -- Command Center action button tooltip | long, wraps | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_PENDING_APPLICATIONS", "No pending applications") -- Command Center status line | ~45 chars (guess) | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_PENDING_3", "%d pending %s (%s)") -- Command Center status line | ~45 chars (guess) | %d count, %s application(s), %s per-guild counts | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_PLAYERS_WAITING_FOR_AN_ANSWER_TO", "Players waiting for an answer to their application to one of your guilds. Click to open the game's Applications page for the guild with the most, where you accept or decline them; with none waiting, a click opens Fury's Guild Toolset. Shift+click to pick another guild.") -- Command Center tile tooltip | long, wraps | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_APPLICATIONS_4", "Applications: %s (%d)") -- chat or menu line, %s guild name, %d count | ~45 chars | guild applications
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_BANK_ALERTS", "New bank alerts") -- Command Center tile title | one line, ~25 chars (guess) | guild bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_BANK_TAB", "Opens the Bank tab.") -- Command Center action button tooltip | long, wraps | guild bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_ALERTS_ARE_TURNED_OFF", "Bank alerts are turned off") -- Command Center status line | ~45 chars (guess) | guild bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_NEW_BANK_ALERTS", "No new bank alerts") -- Command Center status line | ~45 chars (guess) | guild bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_BANK", "%d new bank %s") -- Command Center status line | ~45 chars (guess) | %d count, %s = alert or alerts | guild bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_WHO_TOOK_MORE_FROM_A", "Members who took more from a guild bank than your limits allow, that you haven't seen yet. Click to open the Bank tab.") -- Command Center tile tooltip | long, wraps | guild bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_WARN_OR_DEMOTE_DUE", "Warn or demote due") -- Command Center tile title | one line, ~25 chars (guess) | bank warn and demote
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_BANK_TAB_WHERE_YOU", "Opens the Bank tab, where you right-click a row to warn, demote or dismiss.") -- Command Center action button tooltip | long, wraps | bank warn and demote
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_WARN_OR_DEMOTE_WAITING", "No warn or demote waiting") -- Command Center status line | ~45 chars (guess) | bank warn and demote
ZO_CreateStringId("FURYSGUILDTOOLSET_WAITING_FOR_A_WARN_OR_DEMOTE", "%d %s waiting for a warn or demote (%s)") -- Command Center status line | ~45 chars (guess) | %d count, %s member(s), %s per-guild counts | bank warn and demote
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_ALERTS_YOU_HAVEN_T_WARNED", "Bank alerts you haven't warned, demoted, kicked or dismissed yet. None right now.") -- Command Center tile tooltip | long, wraps | bank warn and demote
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_ALERTS_YOU_HAVEN_T_DEALT", "Bank alerts you haven't dealt with yet:") -- Command Center tooltip line | no limit | bank warn and demote, list header
ZO_CreateStringId("FURYSGUILDTOOLSET_CLICK_TO_OPEN_THE_BANK_TAB", "Click to open the Bank tab, then right-click a row.") -- Command Center tooltip line | no limit | bank warn and demote
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_BANK_HOPPERS", "New bank hoppers") -- Command Center tile title | one line, ~25 chars (guess) | bank hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_BAD_GUYS_TAB_WHERE", "Opens the Bad Guys tab, where you blacklist or dismiss them.") -- Command Center action button tooltip | long, wraps | bank hoppers blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_HOPPER_REPORT_IS_TURNED_OFF", "Bank hopper report is turned off") -- Command Center status line | ~45 chars (guess) | bank hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_NEW_BANK_HOPPERS", "No new bank hoppers") -- Command Center status line | ~45 chars (guess) | bank hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_N1_NEW_BANK_HOPPER_LEFT_AFTER", "1 new bank hopper: %s left %s after %s") -- Command Center status line | ~45 chars (guess) | %s name, %s guild, %s time in guild | bank hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_NEW_BANK_HOPPERS_2", "%d new bank hoppers (%s)") -- Command Center status line | ~45 chars (guess) | %d count, %s per-guild counts | bank hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_WHO_JOINED_ONE_OF_YOUR", "Members who joined one of your guilds and left again soon after. Turn on \"Enable hopper report\" in Guild Toolset settings > Bank hoppers and watchlist.") -- Command Center tile tooltip | long, wraps | bank hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_WHO_JOINED_ONE_OF_YOUR_2", "Members who joined one of your guilds and left again soon after, often to empty the bank, that you haven't blacklisted or dismissed yet. None right now.") -- Command Center tile tooltip | long, wraps | bank hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_JOINED_AND_LEFT_AGAIN_SOON_AFTER", "Joined and left again soon after, nothing done yet:") -- Command Center tooltip line | no limit | bank hoppers, list header
ZO_CreateStringId("FURYSGUILDTOOLSET_LEFT_AFTER", "%s left %s after %s") -- Command Center tooltip line | no limit | %s name, %s guild, %s time in guild | bank hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_CLICK_TO_OPEN_THE_BAD_GUYS", "Click to open the Bad Guys tab.") -- Command Center tooltip line | no limit | bank hoppers
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTOMATIC_ACTIONS_TO_REVIEW", "Automatic actions to review") -- Command Center tile title | one line, ~25 chars (guess) | automatic actions review
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_HISTORY_ON_THE_AUTO_CATEGORY", "Opens History on the Auto category, showing only the ones you haven't reviewed.") -- Command Center action button tooltip | long, wraps | automatic actions review
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_AUTOMATIC_ACTIONS_TO_REVIEW", "No automatic actions to review") -- Command Center status line | ~45 chars (guess) | automatic actions review
ZO_CreateStringId("FURYSGUILDTOOLSET_N1_AUTOMATIC_ACTION_TO_REVIEW_2", "1 automatic action to review: ") -- fragment: status line joined as X .. newest action text | one line | automatic actions review
ZO_CreateStringId("FURYSGUILDTOOLSET_AUTOMATIC_ACTIONS_TO_REVIEW_NEWEST_2", "%d automatic actions to review, newest: %s") -- Command Center status line | ~45 chars (guess) | %d count, %s newest action text | automatic actions review
ZO_CreateStringId("FURYSGUILDTOOLSET_THINGS_GUILD_TOOLSET_DID_ON_ITS", "Things Guild Toolset did on its own (auto-demotes, demotions it skipped, the auto-demote limit) that you haven't reviewed yet. Click to see them in History, Category: Auto. Right-click a row there and pick Mark reviewed.") -- Command Center tile tooltip | long, wraps | automatic actions review
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_BANKS", "Guild banks") -- Command Center tile title | one line, ~25 chars (guess) | guild bank overview
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_SPACE_BANK_ALERTS_AND_RESTACK", "Bank space, bank alerts and restack are turned off") -- Command Center status line | ~45 chars (guess) | guild bank overview
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_GUILD_BANK_IS_NEARLY_FULL", "No guild bank is nearly full") -- Command Center status line | ~45 chars (guess) | guild bank capacity
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_NEARLY_FULL", "%d guild %s nearly full (%s)") -- Command Center status line | ~45 chars (guess) | %d count, %s = bank or banks, %s guild names | guild bank capacity
ZO_CreateStringId("FURYSGUILDTOOLSET_BANK_3", "bank") -- plural word for X: %d guild %s nearly full, singular | short | guild bank capacity
ZO_CreateStringId("FURYSGUILDTOOLSET_BANKS", "banks") -- plural word for X: %d guild %s nearly full, plural | short | guild bank capacity
ZO_CreateStringId("FURYSGUILDTOOLSET_EACH_GUILD_BANK_HOW_FULL_IT_2", "Each guild bank: how full it is, stacks taken today and put back, and the last restack. Turn on Bank space, Bank alerts or Guild bank restack in Guild Toolset settings.") -- Command Center tile tooltip | long, wraps | guild bank overview
ZO_CreateStringId("FURYSGUILDTOOLSET_CLICK_TO_OPEN_THE_BANK_TAB_2", "Click to open the Bank tab.") -- Command Center tooltip line | no limit | guild bank overview
ZO_CreateStringId("FURYSGUILDTOOLSET_INACTIVITY_ALERTS_ARE_TURNED_OFF", "Inactivity alerts are turned off") -- Command Center status line | ~45 chars (guess) | guild inactivity
ZO_CreateStringId("FURYSGUILDTOOLSET_NOBODY_IS_PAST_YOUR_INACTIVE_LIMITS", "Nobody is past your inactive limits") -- Command Center status line | ~45 chars (guess) | guild inactivity
ZO_CreateStringId("FURYSGUILDTOOLSET_INACTIVE_2", "%d inactive %s (%s)") -- Command Center status line | ~45 chars (guess) | %d count, %s member(s), %s per-guild counts | guild inactivity
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_OFFLINE_LONGER_THAN_THE_LIMIT", "Members offline longer than the limit for their rank. Turn on Inactivity alerts in Guild Toolset settings > Guild rules.") -- Command Center tile tooltip | long, wraps | guild inactivity
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_OFFLINE_LONGER_THAN_THE_LIMIT_2", "Members offline longer than the limit for their rank. None right now.") -- Command Center tile tooltip | long, wraps | guild inactivity
ZO_CreateStringId("FURYSGUILDTOOLSET_OFFLINE_LONGER_THAN_THE_LIMIT_FOR", "Offline longer than the limit for their rank:") -- Command Center tooltip line | no limit | guild inactivity, list header
ZO_CreateStringId("FURYSGUILDTOOLSET_DAYS_LIMIT", "%s (%s): %d days, limit %d") -- Command Center tooltip line | no limit | %s name, %s guild, %d days offline, %d limit | guild inactivity
ZO_CreateStringId("FURYSGUILDTOOLSET_CLICK_TO_OPEN_THE_INACTIVE_TAB", "Click to open the Inactive tab. Counted again once a minute.") -- Command Center tooltip line | no limit | guild inactivity
ZO_CreateStringId("FURYSGUILDTOOLSET_ON_THE_BLACKLIST", "on the %s blacklist") -- tooltip line part, %s guild name | short | guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_WATCHED_PLAYER_JOINED", "Watched player joined") -- Command Center tile title | one line, ~25 chars (guess) | watchlist and blacklist joins
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_WATCHED_PLAYER_JOINED", "No watched player joined") -- Command Center status line | ~45 chars (guess) | watchlist and blacklist joins
ZO_CreateStringId("FURYSGUILDTOOLSET_WATCHED_JOINED", "%d watched %s joined") -- Command Center status line | ~45 chars (guess) | %d count, %s = player or players | watchlist joins
ZO_CreateStringId("FURYSGUILDTOOLSET_PLAYER", "player") -- plural word for X: %d watched %s joined, singular | short | watchlist joins
ZO_CreateStringId("FURYSGUILDTOOLSET_PLAYERS", "players") -- plural word for X: %d watched %s joined, plural | short | watchlist joins
ZO_CreateStringId("FURYSGUILDTOOLSET_SOMEONE_ON_YOUR_WATCHLIST_OR_ON", "Someone on your watchlist, or on another of your guilds' blacklists, joined one of your guilds. Turn on \"Enable hopper report\" in Guild Toolset settings > Bank hoppers and watchlist, and \"Alert when a watched or blacklisted person joins\" in Rules for each guild.") -- Command Center tile tooltip | long, wraps | watchlist and blacklist joins
ZO_CreateStringId("FURYSGUILDTOOLSET_SOMEONE_ON_YOUR_WATCHLIST_OR_ON_2", "Someone on your watchlist, or on another of your guilds' blacklists, joined one of your guilds and is still in it. Nobody right now.") -- Command Center tile tooltip | long, wraps | watchlist and blacklist joins
ZO_CreateStringId("FURYSGUILDTOOLSET_JOINED_RECENTLY_AND_STILL_IN_THE", "Joined recently and still in the guild:") -- Command Center tooltip line | no limit | watchlist joins, list header
ZO_CreateStringId("FURYSGUILDTOOLSET_JOINED_AGO", "%s joined %s %s ago: %s") -- Command Center tooltip line | no limit | %s name, %s guild, %s time ago, %s reason | watchlist joins
ZO_CreateStringId("FURYSGUILDTOOLSET_CLICK_TO_OPEN_THE_BAD_GUYS_2", "Click to open the Bad Guys tab. It clears when they leave, or after your hopper time limit.") -- Command Center tooltip line | no limit | watchlist joins
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_ENDED_DRAW_THE_WINNERS", "sales ended, draw the winners") -- status part of a tile line | ~30 chars | guild raffle draw
ZO_CreateStringId("FURYSGUILDTOOLSET_ENDS_IN_2", "ends in %s") -- status part of a tile line, %s = time left | ~20 chars | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_DRAW", "Draw") -- Command Center tile action button | tight, ~10 chars (guess) | guild raffle draw winners
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_MOST_URGENT_RAFFLE_THE", "Opens the most urgent raffle: the one waiting for its draw, else the one ending first.") -- Command Center action button tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_THE_RAFFLE_IS_TURNED_OFF", "The raffle is turned off") -- Command Center status line | ~45 chars (guess) | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_RAFFLE_SELLING", "No raffle selling") -- Command Center status line | ~45 chars (guess) | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_RAFFLES_2", "%d raffles: %s") -- Command Center status line | ~45 chars (guess) | %d count, %s raffle list | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_RAFFLES_SELLING_TICKETS_OR_WAITING_FOR", "Raffles selling tickets or waiting for their draw. Turn it on in Guild Toolset - Raffle settings.") -- Command Center tile tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_RAFFLES_SELLING_TICKETS_OR_WAITING_FOR_2", "Raffles selling tickets or waiting for their draw. None right now.") -- Command Center tile tooltip | long, wraps | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_GREEN_SELLING_YELLOW_ENDS_WITHIN_HOURS", "Green: selling. Yellow: ends within %d hours. Red: draw the winners.") -- Command Center tooltip line | no limit | %d hours, color legend | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_CLICK_TO_OPEN_THE_RAFFLE_TAB", "Click to open the Raffle tab. Shift+click to pick a raffle.") -- Command Center tooltip line | no limit | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_RAFFLE_4", "Raffle: ") -- fragment: menu item joined as X .. raffle text | one line | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_YEARS_2", " years") -- fragment: number .. X, e.g. 2 years | short | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_DAYS_2", " days") -- fragment: number .. X, e.g. 30 days | short | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_ANNIVERSARIES_WAITING", "Anniversaries waiting") -- Command Center tile title | one line, ~25 chars (guess) | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_OPEN_LIST", "Open list") -- Command Center tile action button | tight, ~10 chars (guess) | member anniversaries list
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_THE_GUILD_TOOLSET_MEMBERS_TAB", "Opens the Guild Toolset Members tab with the anniversaries list showing. Pick one there to put it in the guild's chat box.") -- Command Center action button tooltip | long, wraps | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBER_ANNIVERSARIES_ARE_TURNED_OFF", "Member anniversaries are turned off") -- Command Center status line | ~45 chars (guess) | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_ANNIVERSARY_WAITING", "No anniversary waiting") -- Command Center status line | ~45 chars (guess) | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_TO_CONGRATULATE", "%d %s to congratulate") -- Command Center status line | ~45 chars (guess) | %d count, %s = anniversary or anniversaries | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_ANNIVERSARY", "anniversary") -- plural word for X: %d %s to congratulate, singular | short | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_ANNIVERSARIES_2", "anniversaries") -- plural word for X: %d %s to congratulate, plural | short | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLINE_NOW_3", "%s, %d online now") -- Command Center status line | ~45 chars (guess) | %s previous line, %d online count | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_WHO_REACHED_A_MILESTONE_IN_2", "Members who reached a milestone in the guild. Turn them on in Guild Toolset settings > Member anniversaries.") -- Command Center tile tooltip | long, wraps | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_MEMBERS_WHO_REACHED_A_MILESTONE_IN_3", "Members who reached a milestone in the guild, waiting for your congratulations. None right now.") -- Command Center tile tooltip | long, wraps | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_WAITING_FOR_YOUR_CONGRATULATIONS", "Waiting for your congratulations:") -- Command Center tooltip line | no limit | member anniversaries, list header
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_7", "%s: %s in %s%s") -- Command Center tooltip line | no limit | %s name, %s years or days, %s guild, %s online note | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_ONLINE_NOW_4", " (online now)") -- fragment: appended after guild name in a tooltip line | short | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_CLICK_TO_OPEN_THE_LIST_ON", "Click to open the list on the Members tab. A name stays until your line shows in guild chat.") -- Command Center tooltip line | no limit | member anniversaries
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_SALES_THIS_WEEK", "Trader sales this week") -- Command Center tile title | one line, ~25 chars (guess) | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_TRADER_AND_SALES_ARE_TURNED_OFF", "Trader and sales are turned off") -- Command Center status line | ~45 chars (guess) | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_TRADER_SALES_YET_THIS_WEEK", "No trader sales yet this week") -- Command Center status line | ~45 chars (guess) | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_TODAY_2", "%s %d (today %d)") -- part of a tile line, %s guild, %d week sales, %d today | short | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_THIS_WEEK", "Sales this week: ") -- fragment: tile line joined as X .. per-guild parts | one line | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_AT_YOUR_GUILDS_TRADERS_THIS", "Sales at your guilds' traders this trader week and today. Turn them on in Guild Toolset settings > Trader and sales.") -- Command Center tile tooltip | long, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_AT_YOUR_GUILDS_TRADERS_THIS_2", "Sales at your guilds' traders this trader week and today. No guild is ticked in Guild Toolset's guild settings.") -- Command Center tile tooltip | long, wraps | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_SALES_AT_YOUR_GUILDS_TRADERS_SINCE", "Sales at your guilds' traders since the trader change (%s), from guild history:") -- Command Center tooltip line | no limit | %s = trader change date | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_NO_SALES_READ_YET_THIS_WEEK", "No sales read yet this week.") -- Command Center tooltip line | no limit | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_THIS_WEEK_SALES_TAX_SOLD_TODAY", "%s: %d %s this week, %s sales tax (%s sold). Today (since midnight): %d, %s%s") -- Command Center tooltip line | no limit | guild, sales, sale word, tax, value, today, today tax, read note | trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_COULDN_T_READ_TODAY_S_HISTORY", " (couldn't read today's history)") -- fragment: appended to a tooltip line | short | guild history reading
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_HISTORY_IS_STILL_LOADING_SO", "Guild history is still loading, so these may go up.") -- Command Center tooltip line | no limit | guild history loading
ZO_CreateStringId("FURYSGUILDTOOLSET_CLICK_TO_OPEN_THE_TRADER_TAB", "Click to open the Trader tab.") -- Command Center tooltip line | no limit | guild trader sales
ZO_CreateStringId("FURYSGUILDTOOLSET_GUILD_EVENT", "Guild event: ") -- fragment: upcoming list item joined as X .. event name | one line | guild events
ZO_CreateStringId("FURYSGUILDTOOLSET_RAFFLE_ENDS", "Raffle ends: ") -- fragment: upcoming list item joined as X .. raffle name | one line | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_RAFFLE_STARTS", "Raffle starts: ") -- fragment: upcoming list item joined as X .. raffle name | one line | guild raffle
ZO_CreateStringId("FURYSGUILDTOOLSET_ONE_LINE_PER_ROW_THE_MARKS", "One line per row. The | marks are only on screen: press Select all, then Ctrl+C, and it is copied with tabs, so Excel and Google Sheets split it into columns.") -- hint text in the Export window | long, wraps | Excel export of list rows
ZO_CreateStringId("FURYSGUILDTOOLSET_RIGHT_CLICK_A_ROW_FOR_OPTIONS", "Right-click a row for options.") -- hint line under a list | one line, wide | guild tool list rows
ZO_CreateStringId("FURYSGUILDTOOLSET_STARTS_A_WHISPER_TO_THEM_IN", "Starts a whisper to them in the chat box.") -- tooltip of a right-click menu item | no limit | whisper a guild member
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS_AN_EMPTY_MAIL_TO_THEM", "Opens an empty mail to them.") -- tooltip of a right-click menu item | no limit | mail a guild member
ZO_CreateStringId("FURYSGUILDTOOLSET_FROM_2", " from ") -- fragment: joined as Kick .. from .. guild name .. (asks first) | short | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_KICK_3", "Kick") -- right-click menu item, joined as X .. from guild .. (asks first) | ~35 chars | kick from guild
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVES_FROM_A_WINDOW_ASKS_FIRST", "Removes %s from %s. A window asks first.") -- tooltip of the Kick menu item, %s = @name, %s = guild | no limit | kick from guild
ZO_CreateStringId("FURYSGUILDTOOLSET_REMOVES_FROM_AND_ADDS_THEM_TO", "Removes %s from %s and adds them to the guild blacklist. A window asks first, where you can change the note and choose to mail them the reason.") -- tooltip of a right-click menu item, %s = @name, %s = guild | no limit | kick and guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_NOT_IN_ANY_MORE_SO", "%s is not in %s any more, so this only adds them to its blacklist. A window asks first, where you can change the note and choose to mail them the reason.") -- tooltip of a right-click menu item, %s = @name, %s = guild | no limit | guild blacklist
ZO_CreateStringId("FURYSGUILDTOOLSET_PICK_A_NEW_RANK_FOR_IN", "Pick a new rank for %s in %s (now %s). A window asks first.") -- tooltip of Set rank menu item, %s = @name, guild, current rank | no limit | guild ranks
ZO_CreateStringId("FURYSGUILDTOOLSET_YOU_CAN_ONLY_TRAVEL_TO_GUILDMATES", "You can only travel to guildmates, friends and group members. %s is none of those now.") -- chat line, %s = @name | no limit | travel to player
ZO_CreateStringId("FURYSGUILDTOOLSET_TRAVEL_TO", "Travel to ") -- fragment: right-click menu item, joined as X .. @name | ~35 chars | travel to player
ZO_CreateStringId("FURYSGUILDTOOLSET_JUMPS_TO_THEM_LIKE_THE_GAME", "Jumps to them, like the game's Travel to Player. Free, but they must be online and somewhere you can travel to.") -- tooltip of a right-click menu item | no limit | travel to player
ZO_CreateStringId("FURYSGUILDTOOLSET_VISIT", "Visit ") -- fragment: menu item joined as X .. @name .. Y (S_PRIMARY_RESIDENCE) | ~40 chars | player houses
ZO_CreateStringId("FURYSGUILDTOOLSET_S_PRIMARY_RESIDENCE", "'s Primary Residence") -- fragment: menu item joined as VISIT .. @name .. X | ~40 chars total | player houses
ZO_CreateStringId("FURYSGUILDTOOLSET_TAKES_YOU_TO_THEIR_PRIMARY_HOUSE", "Takes you to their primary house, like the game's Visit Primary Residence. They don't have to be online, but their house must let visitors in.") -- tooltip of a right-click menu item | no limit | player houses
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOWS_THE_NAME_SELECTED_IN_A", "Shows the name selected in a small window. Press Ctrl+C to copy it.") -- tooltip of the Copy @name menu item | no limit | copy a player name
ZO_CreateStringId("FURYSGUILDTOOLSET_IS_SELECTED_PRESS_CTRL_C_TO", "%s is selected. Press Ctrl+C to copy it.") -- chat line, %s = @name | no limit | copy a player name
ZO_CreateStringId("FURYSGUILDTOOLSET_A_SHORT_GUIDE_TO_GET_YOU", "A short guide to get you started: your guilds, the features you want, one guild's basics and LibHistoire. Every choice is also in Guild Toolset settings, with the details. Also /fgt start.") -- tooltip of the Start here button | no limit | addon setup walkthrough
ZO_CreateStringId("FURYSGUILDTOOLSET_CLICK_TO_SORT_BY", "Click to sort by ") -- fragment: column header tooltip, joined as X .. column title (lowercased) .. Y | no limit | list sorting
ZO_CreateStringId("FURYSGUILDTOOLSET_CLICK_AGAIN_TO_REVERSE_THE_ORDER", ". Click again to reverse the order.") -- fragment: end of column header tooltip after the column title | no limit | list sorting
ZO_CreateStringId("FURYSGUILDTOOLSET_SET_UP", "Set up") -- Fury toolbar button | 110 px, font shrinks to 13 | addon settings for a tab
ZO_CreateStringId("FURYSGUILDTOOLSET_OPENS", "Opens ") -- fragment: tooltip joined as X .. settings page name .. Y | no limit | addon settings
ZO_CreateStringId("FURYSGUILDTOOLSET_WHERE_YOU_TURN_THIS_FEATURE_ON", ", where you turn this feature on and set it up.") -- fragment: end of Set up tooltip after the settings page name | no limit | addon settings
ZO_CreateStringId("FURYSGUILDTOOLSET_CTRL_CLICK_OR_SHIFT_CLICK_PICKS", "Ctrl-click or Shift-click picks several rows.") -- summary line under a list | one line, wide | multi-row selection
ZO_CreateStringId("FURYSGUILDTOOLSET_NOTHING_TO_REVIEW", "Nothing to review.") -- summary line or empty list message | one line, wide | guild tool lists
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_THIS_TAB_IS_FOR", "What this tab is for") -- heading line in an empty tab | one line, wide | addon window tabs
ZO_CreateStringId("FURYSGUILDTOOLSET_IT_ISN_T_RUNNING_YET_CLICK", "|cFFA45CIt isn't running yet. Click Set up below.|r") -- line in an empty tab, Set up = button name | one line, wide | addon feature off
ZO_CreateStringId("FURYSGUILDTOOLSET_EXPORT_COPY", "Export / copy") -- Fury footer button | tight, ~16 chars (font shrinks to 13) | CSV export
ZO_CreateStringId("FURYSGUILDTOOLSET_SHOWS_THIS_TAB_AS_COMMA_SEPARATED", "Shows this tab as comma-separated text (CSV) you can copy into Excel, Google Sheets or Discord.") -- tooltip of the Export / copy button | no limit | CSV export
ZO_CreateStringId("FURYSGUILDTOOLSET_SELECTED", "%d selected") -- Fury footer button, %d = count | tight, ~14 chars (font shrinks to 13) | multi-row selection
ZO_CreateStringId("FURYSGUILDTOOLSET_WHAT_YOU_CAN_DO_TO_EVERY", "What you can do to every row you picked. Each action asks first. Ctrl-click a row to add or remove it, Shift-click for a range.") -- tooltip of the selected-count button | no limit | multi-row bulk actions
ZO_CreateStringId("FURYSGUILDTOOLSET_CLEAR_SELECTION", "Clear selection") -- right-click menu item | ~30 chars | multi-row selection
ZO_CreateStringId("FURYSGUILDTOOLSET_STILL_WORKING_ON_THE_LAST_BATCH", "Still working on the last batch. Try again in a moment.") -- chat line | no limit | bulk actions on guild members
ZO_CreateStringId("FURYSGUILDTOOLSET_OF", "%s: %d of %d...") -- chat line, %s = action name, %d of %d | no limit | bulk action progress
ZO_CreateStringId("FURYSGUILDTOOLSET_OF_DONE_2", "%s: %d of %d done.") -- chat line, %s = action name, %d of %d | no limit | bulk action progress
ZO_CreateStringId("FURYSGUILDTOOLSET_AND_MORE_4", " and %d more") -- fragment: appended after a comma list of names | no limit | bulk action confirm text
ZO_CreateStringId("FURYSGUILDTOOLSET_COPY_NAMES", "Copy %d names") -- menu item, %d = count | ~30 chars | copy player names
ZO_CreateStringId("FURYSGUILDTOOLSET_NAMES", "Names") -- Export window title | one line, wide | copy player names
ZO_CreateStringId("FURYSGUILDTOOLSET_ONE_NAME_PER_LINE_PRESS_SELECT", "One name per line. Press Select all, then Ctrl+C.") -- hint text in the Export window | long, wraps | copy player names
ZO_CreateStringId("FURYSGUILDTOOLSET_FOR_THIS_TAB_FGTSETTINGS_ALWAYS_OPENS", " for this tab. /fgtsettings always opens the main settings page.") -- fragment: end of settings button tooltip after the settings page name | no limit | addon settings
ZO_CreateStringId("FURYSGUILDTOOLSET_EXPORT", "Export") -- Export window title | one line, wide | CSV export
ZO_CreateStringId("FURYSGUILDTOOLSET_PART_OF", "Part %d of %d") -- label between Previous/Next part buttons, %d of %d | ~15 chars | long export split in parts
ZO_CreateStringId("FURYSGUILDTOOLSET_PART_IS_SELECTED_PRESS_CTRL_C", "Part %d is selected. Press Ctrl+C to copy it.") -- chat line, %d = part number | no limit | export copy

-- Texts set in the XML files
ZO_CreateStringId("FURYSGUILDTOOLSET_OPEN_LOG", "Open log") -- button on the auto-action alert window | 160 px, ~18 chars | automatic actions log
ZO_CreateStringId("FURYSGUILDTOOLSET_COPY_TEMPLATE", "Copy template") -- button in the Paste sign-ups window | 170 px, ~20 chars, no shrink | guild events sign-ups
ZO_CreateStringId("FURYSGUILDTOOLSET_MAIL_TEMPLATE_2", "Mail template") -- window title | one line, wide | guild mail template
ZO_CreateStringId("FURYSGUILDTOOLSET_WEEKLY_EVENTS_MAIL", "Weekly events mail") -- window title | one line, wide | guild events weekly mail
ZO_CreateStringId("FURYSGUILDTOOLSET_REASON_GOES_IN_THE_BLACKLIST_NOTE", "Reason (goes in the blacklist note and the mail):") -- label above a text box in the Kick dialog | 580 px, wraps | guild blacklist reason
ZO_CreateStringId("FURYSGUILDTOOLSET_CONFIRM", "Confirm") -- button in the Kick/blacklist dialog | 130 px, ~15 chars, no shrink | guild roster
ZO_CreateStringId("FURYSGUILDTOOLSET_CSV_ONE_LINE_PER_ROW_SELECT", "CSV, one line per row. Select all, Ctrl+C, then in Excel: Data > Text to Columns > Comma.") -- hint text in the Export window | long, wraps | CSV export to Excel
ZO_CreateStringId("FURYSGUILDTOOLSET_PREVIOUS_PART", "Previous part") -- button in the Export window | 160 px, ~19 chars, no shrink | long export split in parts
ZO_CreateStringId("FURYSGUILDTOOLSET_NEXT_PART", "Next part") -- button in the Export window | 160 px, ~19 chars, no shrink | long export split in parts
ZO_CreateStringId("FURYSGUILDTOOLSET_SELECT_ALL", "Select all") -- button in the Export window | 160 px, ~19 chars, no shrink | export copy
ZO_CreateStringId("FURYSGUILDTOOLSET_WORD_LEAD", "lead") -- fragment: status bar, (%d lead) after Whispers: listening | tight, one word | recruiting whisper leads
ZO_CreateStringId("FURYSGUILDTOOLSET_WORD_LEADS", "leads") -- fragment: status bar, (%d leads) after Whispers: listening | tight, one word | recruiting whisper leads
ZO_CreateStringId("FURYSGUILDTOOLSET_WORD_POST", "post") -- fragment: singular, scoreboard chat line, %d ad %s | one word | recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_WORD_POSTS", "posts") -- fragment: plural, scoreboard chat line, %d ad %s | one word | recruiting scoreboard
ZO_CreateStringId("FURYSGUILDTOOLSET_WORD_JOIN", "join") -- fragment: singular, scoreboard chat line, %d %s | one word | recruiting scoreboard, new members
ZO_CreateStringId("FURYSGUILDTOOLSET_WORD_JOINS", "joins") -- fragment: plural, scoreboard chat line, %d %s | one word | recruiting scoreboard, new members
ZO_CreateStringId("FURYSGUILDTOOLSET_WORD_APPLICATION", "application") -- fragment: singular word after a count, %d %s | one word | recruiting (guild finder applications)
ZO_CreateStringId("FURYSGUILDTOOLSET_WORD_APPLICATIONS", "applications") -- fragment: plural word after a count, %d %s | one word | recruiting (guild finder applications)
ZO_CreateStringId("FURYSGUILDTOOLSET_PLURAL_S", "s") -- fragment: plural ending appended to zone in a confirm text | one letter | recruiting (reset zone timers)

-- 2026.12.19.11: texts that were still English in the code (date picker plurals, Bank watch words, window tooltips)
ZO_CreateStringId("FURYSGUILDTOOLSET_SPAN_DAYS", "%d days") -- date picker: length of an event, 2 or more | short | time spans
ZO_CreateStringId("FURYSGUILDTOOLSET_SPAN_HOURS", "%d hours") -- date picker: length of an event, 2 or more | short | time spans
ZO_CreateStringId("FURYSGUILDTOOLSET_SPAN_MINUTES", "%d minutes") -- date picker: length of an event, 2 or more | short | time spans
ZO_CreateStringId("FURYSGUILDTOOLSET_GROUP_BY", "Group: ") -- Members tab drop-down label, rows grouped by Rank or None | ~10 chars | roster
ZO_CreateStringId("FURYSGUILDTOOLSET_ALERT_LEVEL", "Level") -- Bank tab column header: how far over the limits (Warn, Demote, Kick) | 90 px, ~10 chars | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_N_STACKS", "<<1>> <<1[stack/stacks]>>") -- amount in bank alerts, mails and the Bank tab; <<1>> = count | short | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_N_ITEMS", "<<1>> <<1[item/items]>>") -- amount in bank alerts, mails and the Bank tab; <<1>> = count | short | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_PER_DAY", "per day") -- bank limit period, after an amount (alerts, rules, status line) | short | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_IN_HOURS", "in %dh") -- bank limit period, rolling hours; %d = hours | short | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_ON_DATE", "on %s") -- bank alert: when it happened; %s = date like December 3 (English month names) | short | bank alerts
ZO_CreateStringId("FURYSGUILDTOOLSET_DEMOTE_AT_RULE", "demote at <<1>> <<2>>") -- Auto tab Rule column: <<1>> = amount, <<2>> = period (per day) | ~40 chars | auto-demote rules
ZO_CreateStringId("FURYSGUILDTOOLSET_BY_MAIL", "mail") -- right-click menu, after Warn by | short | bank warning
ZO_CreateStringId("FURYSGUILDTOOLSET_BY_WHISPER", "whisper") -- right-click menu, after Warn by | short | bank warning
ZO_CreateStringId("FURYSGUILDTOOLSET_TIP_CLOSES_THIS_ALERT_AND_OPENS_HISTORY", "Closes this alert and opens History > Auto with the full reason and every withdrawal (/fgt auto).") -- tooltip on the auto-demote alert button | no limit | auto-demote
ZO_CreateStringId("FURYSGUILDTOOLSET_TIP_CLOSES_THIS_ALERT_ESC_DOES_THE", "Closes this alert (Esc does the same). Everything stays in History > Auto.") -- tooltip on the auto-demote alert close button | no limit | auto-demote
ZO_CreateStringId("FURYSGUILDTOOLSET_TIP_CLEAR_THE_SEARCH", "Clear the search") -- tooltip on the x in the search box | no limit | lists
ZO_CreateStringId("FURYSGUILDTOOLSET_TIP_BIG_EXPORTS_ARE_SPLIT_INTO_PARTS", "Big exports are split into parts. Shows the part before this one.") -- tooltip on Previous part in the export window | no limit | exports
ZO_CreateStringId("FURYSGUILDTOOLSET_TIP_SHOWS_THE_NEXT_PART_OF_THIS", "Shows the next part of this export.") -- tooltip on Next part in the export window | no limit | exports
ZO_CreateStringId("FURYSGUILDTOOLSET_TIP_SELECTS_ALL_THE_TEXT_THEN_PRESS", "Selects all the text. Then press Ctrl+C to copy it.") -- tooltip on Select all in the export window | no limit | exports
ZO_CreateStringId("FURYSGUILDTOOLSET_TIP_CLOSE_ESC_NOTHING_CHANGES", "Close (Esc). Nothing changes.") -- tooltip on the date picker close button | no limit | events
ZO_CreateStringId("FURYSGUILDTOOLSET_TIP_CLOSE_WITHOUT_SAVING_ESC", "Close without saving (Esc)") -- tooltip on the close button of event input windows | no limit | events
ZO_CreateStringId("FURYSGUILDTOOLSET_TIP_SHOWS_HOW_SIGN_UP_SHEETS_ARE", "Shows how sign-up sheets are read (page 1), then examples to copy (Ctrl+C) and post in Discord: a trial with your own roles, a trial, a dungeon and a class with Attending. Pick one with Next part. Their parts mix freely. Sheets made from them read best here.") -- tooltip on the Examples button of the Events paste window | no limit | guild events sign-up sheets
ZO_CreateStringId("FURYSGUILDTOOLSET_TIP_TYPE_A_DATE_AND_TIME_LIKE", "Type a date and time (like Sat Nov 28 8:00 PM CT) and get a Discord time code to copy. Discord shows it in each reader's own time zone, with a countdown.") -- tooltip on the Discord time button; keep the example date exactly as written, it is the format the box reads | no limit | guild events
ZO_CreateStringId("FURYSGUILDTOOLSET_TIP_CLOSE_ASKS_AGAIN_IN_2_HOURS", "Close: asks again in 2 hours.") -- tooltip on the close button of the event reminder window | no limit | guild events
ZO_CreateStringId("FURYSGUILDTOOLSET_TIP_CLOSE_WITHOUT_DOING_ANYTHING_ESC", "Close without doing anything (Esc)") -- tooltip on the close button of the remove/kick dialog | no limit | members

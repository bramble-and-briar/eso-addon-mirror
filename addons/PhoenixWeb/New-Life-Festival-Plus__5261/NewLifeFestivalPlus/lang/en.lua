--en

local strings = {
    --Addon Menu
    aNLFP_MENU_TITLE               = "New Life Festival Plus",

    aNLFP_MENU_HEADER1_HEADER      = "Infos for fast porting...",
    aNLFP_MENU_HEADER1_DESCR_1     = "Leftclick on quest to teleport to a wayshrine of 1st quest-location",
    aNLFP_MENU_HEADER1_DESCR_2     = "Rightclick on quest starts teleport to 2nd Location -IF- there is one",
    aNLFP_MENU_HEADER1_DESCR_3     = "Set Hotkey to port to SnowGlobe-Home (Owner:outside, else inside)",
    aNLFP_MENU_HEADER2_HEADER      = "Infos on miscellaneous...(also see /tnl)",
    aNLFP_MENU_HEADER2_DESCR_1     = "Meadmug ico glows if XP-buff ran out",   --as short as possible
    aNLFP_MENU_HEADER2_DESCR_2     = "Click on meadmug icon to use it",        --as short as possible
    aNLFP_MENU_HEADER2_DESCR_4     = "Marks white quest rewards as junk",      --as short as possible
    aNLFP_MENU_SHOWWINDOW_TEXT     = "Window is shown/controlled in/by:",
    aNLFP_MENU_SHOWWINDOW_OPT1     = "user via keybind",                       --option in combobox
    aNLFP_MENU_SHOWWINDOW_OPT2     = "both game- & cursor-mode",               --option in combobox
    aNLFP_MENU_SHOWWINDOW_OPT3     = "only game-mode (cursor not active)",     --option in combobox
    aNLFP_MENU_SHOWWINDOW_OPT4     = "only cursor-mode (cursor is active)",    --option in combobox
    aNLFP_MENU_SKIPDIALOGS_TEXT    = "Skip quest dialogues:",
    aNLFP_MENU_SKIPDIALOGS_ERR     = "Wrong value return from LAM: %s",
    aNLFP_MENU_USEXPBUFF_TEXT      = "Use XP-Buff automatically:",
    aNLFP_MENU_SHOWDEBUG_TEXT      = "Show debug messages:",
    aNLFP_MENU_AUTOFOLLOWQ_TEXT    = "Accept Breda's follow-up quest:",
    aNLFP_MENU_TRACKEDQUEST_TEXT   = "Mark tracked quest:",
    aNLFP_MENU_SHOWSHRINE_TEXT     = "Show wayshrine icon:",
	aNLFP_MENU_JUNKITEMS_LIST      = "concerns the following items:",
	aNLFP_MENU_MARKJUNK            = "Mark junk",
	aNLFP_MENU_DELETEJUNK          = "Delete junk",
	aNLFP_MENU_PORTRAWLHOME_TEXT   = "Port to Reaper's-M. house instead of wayshrine",
	aNLFP_MENU_GETFISHBANK_TEXT    = "Get fish for quest from bank",
	aNLFP_MENU_CLOSEBANK_TEXT      = "then close Bank",
	aNLFP_MENU_DISMISBANK_TEXT     = "and despawn bank",
	aNLFP_MENU_FASTWAYSHRINE_TEXT  = "Enable wayshrine fast-travel",
	aNLFP_MENU_FASTWAYSHRINE_TTIP  = "When an event quest is active and tracked (the marked one), you get automatically ported FOR FREE to the next quest location when interacting with a wayshrine",
	aNLFP_MENU_CHATMARKJUNK_TEXT   = "Chat message for marking",
	aNLFP_MENU_CHATDELJUNK_TEXT    = "Chat message for deleting",
	aNLFP_MENU_CHATTRAVEL_TEXT     = "Chat message for porting",
	aNLFP_MENU_TIPORKILL_TEXT      = "Grahtwood: tip or kill",
	aNLFP_MENU_TIPORKILL_OPT1      = "donate",                                 --option in combobox
    aNLFP_MENU_TIPORKILL_OPT2      = "kill",                                   --option in combobox
    aNLFP_MENU_TIPORKILL_OPT3      = "ask me each time",                       --option in combobox
	aNLFP_MENU_ALLGOLDONOFF_TEXT   = "switch ALL on (or off)",
	aNLFP_MENU_DELITEM_TEXT        = "delete items:",
	aNLFP_MENU_MAIN_SETTINGS       = "Settings",
	aNLFP_MENU_MAIN_WHITEJUNK      = "White Junk",
	aNLFP_MENU_MAIN_GOLDENJUNK     = "Golden Junk",
	aNLFP_MENU_MAIN_VISUALS        = "Visuals",
	aNLFP_MENU_MAIN_OTHERS         = "Others",
	aNLFP_MENU_AUTOTRACKQUEST      = "Switch on automatic quest tracking",
	
    --Ingame
    aNLFP_INGAME_ERR_USEBUFF       = "Could not drink, something went wrong. Pls try again/yourself",
    aNLFP_INGAME_MARKJUNK          = "Junk",
	aNLFP_INGAME_DELJUNK           = "Deleted",
	aNLFP_INGAME_USEMUGNOW         = "Use Mug now",
	aNLFP_INGAME_JUMPBREDAHOUSE    = "Jump to Bredas house",
	aNLFP_INGAME_JUMPBREDAWS       = "Jump to Bredas wayhrine",
	aNLFP_INGAME_GRAHTINFO_DONATE  = "You donated and can return now",
	aNLFP_INGAME_GRAHTINFO_KILL    = "You chose violence. Go and kill",
	aNLFP_INGAME_GRAHTINFO_ASK     = "Make your decision",
	aNLFP_INGAME_FISHTAKEN         = "retrieved fish (or not possible/needed)", --as short as possible to keep it in one line
	
    --Keybindungs
    aNLFP_KEYBIND_2                = "Toggle Main Window",
    aNLFP_KEYBIND_1                = "Port to Snow-Globe-House",
    aNLFP_KEYBIND_3                = "Port to Bredas Wayshrine",

    --Chat-Commands (/slash)
    -- ### Guess noone really wants them translated as there are as much as hell...
    -- and will propably never used, so lets wait and do them on request

    --Debug messages
    -- ### Guess noone really wants them translated as there are as much as hell...
    -- and will for sure never used, so lets wait and do them on request
}

for stringId, stringValue in pairs(strings) do
   ZO_CreateStringId(stringId, stringValue)
   SafeAddVersion(stringId, 1)
end
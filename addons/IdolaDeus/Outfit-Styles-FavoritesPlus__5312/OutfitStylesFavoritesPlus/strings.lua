-- strings.lua
-- Registers SI_OSFP_* string IDs using ZO_CreateStringId.
-- ZO_CreateStringId auto-allocates a numeric ID from ESO's custom-string pool
-- and sets the English default value — no hardcoded numbers required.
-- Locale-specific overrides live in lang/<locale>.lua (SafeAddString, version 1).

-- Core favorites
ZO_CreateStringId("SI_OSFP_SHOW_FAVORITES",          "Show Favorites")
ZO_CreateStringId("SI_OSFP_ADD_FAVORITE",            "Add to Favorites")
ZO_CreateStringId("SI_OSFP_REMOVE_FAVORITE",         "Remove from Favorites")

-- Tag filter dropdown
ZO_CreateStringId("SI_OSFP_TAG_FILTER_ALL_FMT",      "All Favorites (<<1>>)")
ZO_CreateStringId("SI_OSFP_TAG_FILTER_UNTAGGED_FMT", "Untagged (<<1>>)")
ZO_CreateStringId("SI_OSFP_TAG_FILTER_ITEM_FMT",     "<<1>> (<<2>>)")

-- Toolbar & Tag management
ZO_CreateStringId("SI_OSFP_TAG_MANAGE",              "Tags")
ZO_CreateStringId("SI_OSFP_NEW_TAG_MENU",            "+ New Tag...")
ZO_CreateStringId("SI_OSFP_RENAME_CURRENT_TAG",      "Rename \"<<1>>\"...")
ZO_CreateStringId("SI_OSFP_DELETE_CURRENT_TAG",      "Delete \"<<1>>\"")
ZO_CreateStringId("SI_OSFP_RENAME_TAG_PICK",         "Rename Tag...")
ZO_CreateStringId("SI_OSFP_DELETE_TAG_PICK",         "Delete Tag...")

-- Context menu quick tags
ZO_CreateStringId("SI_OSFP_CONTEXT_TAG_ASSIGNED",    "[x] Tag: <<1>>")
ZO_CreateStringId("SI_OSFP_CONTEXT_TAG_UNASSIGNED",  "+ Tag: <<1>>")
ZO_CreateStringId("SI_OSFP_MORE_TAGS_MENU",          "More Tags...")

-- Batch Edit mode
ZO_CreateStringId("SI_OSFP_BATCH_EDIT",              "Batch Edit")
ZO_CreateStringId("SI_OSFP_BATCH_DONE",              "Done")
ZO_CreateStringId("SI_OSFP_BATCH_SELECTED_COUNT",    "Selected: <<1>>")
ZO_CreateStringId("SI_OSFP_BATCH_SELECT_ALL",        "All")
ZO_CreateStringId("SI_OSFP_BATCH_CLEAR",             "Clear")
ZO_CreateStringId("SI_OSFP_BATCH_FAVS_BTN",          "Fav...")
ZO_CreateStringId("SI_OSFP_BATCH_TAGS_BTN",          "Tag...")
ZO_CreateStringId("SI_OSFP_BATCH_ADD_FAVORITES",     "Add Selected to Favorites")
ZO_CreateStringId("SI_OSFP_BATCH_REMOVE_FAVORITES",  "Remove Selected from Favorites")
ZO_CreateStringId("SI_OSFP_BATCH_NEW_TAG",           "+ New Tag & Apply...")
ZO_CreateStringId("SI_OSFP_BATCH_ADD_TAG_FMT",       "+ Add Tag: <<1>>")
ZO_CreateStringId("SI_OSFP_BATCH_REMOVE_TAG_FMT",    "- Remove Tag: <<1>>")

-- Dialogs
ZO_CreateStringId("SI_OSFP_DIALOG_CREATE_TAG_TITLE", "Create Custom Tag")
ZO_CreateStringId("SI_OSFP_DIALOG_CREATE_TAG_TEXT",  "Enter a name for the new tag:")
ZO_CreateStringId("SI_OSFP_DIALOG_RENAME_TAG_TITLE", "Rename Tag")
ZO_CreateStringId("SI_OSFP_DIALOG_RENAME_TAG_TEXT",  "Enter a new name for \"<<1>>\":")
ZO_CreateStringId("SI_OSFP_DIALOG_DELETE_TAG_TITLE", "Delete Tag")
ZO_CreateStringId("SI_OSFP_DIALOG_DELETE_TAG_TEXT",  "Delete tag \"<<1>>\"? Favorited styles will remain favorited.")

-- Tooltips
ZO_CreateStringId("SI_OSFP_TOOLTIP_TAGS",              "Tags: <<1>>")
ZO_CreateStringId("SI_OSFP_TOOLTIP_FAVORITE_UNTAGGED", "Favorite (Untagged)")
ZO_CreateStringId("SI_OSFP_TOOLTIP_BATCH_HINT",        "Left-click to select / deselect")

-- Profiles
ZO_CreateStringId("SI_OSFP_DEFAULT_PROFILE_NAME",         "Default Profile")
ZO_CreateStringId("SI_OSFP_PROFILE_BTN",                  "Profiles")
ZO_CreateStringId("SI_OSFP_PROFILE_TOOLTIP",              "Active Profile: <<1>>")
ZO_CreateStringId("SI_OSFP_PROFILE_ITEM_ACTIVE",          "[x] <<1>> (<<2>>)")
ZO_CreateStringId("SI_OSFP_PROFILE_ITEM_INACTIVE",        "     <<1>> (<<2>>)")
ZO_CreateStringId("SI_OSFP_PROFILE_NEW_MENU",             "+ New Empty Profile...")
ZO_CreateStringId("SI_OSFP_PROFILE_DUPLICATE_MENU",       "+ Duplicate Current Profile...")
ZO_CreateStringId("SI_OSFP_PROFILE_RENAME_MENU",          "Rename \"<<1>>\"...")
ZO_CreateStringId("SI_OSFP_PROFILE_DELETE_MENU",          "Delete \"<<1>>\"")
ZO_CreateStringId("SI_OSFP_PROFILE_SAVE_DEFAULT_MENU",    "Save Current to \"<<1>>\"...")
ZO_CreateStringId("SI_OSFP_PROFILE_RESTORE_BUILTIN_MENU", "Reset \"<<1>>\" to Built-in Preset...")
ZO_CreateStringId("SI_OSFP_DIALOG_CREATE_PROFILE_TITLE",  "New Profile")
ZO_CreateStringId("SI_OSFP_DIALOG_CREATE_PROFILE_TEXT",   "Enter a name for the new empty profile:")
ZO_CreateStringId("SI_OSFP_DIALOG_DUP_PROFILE_TITLE",     "Duplicate Profile")
ZO_CreateStringId("SI_OSFP_DIALOG_DUP_PROFILE_TEXT",      "Enter a name for the copy of \"<<1>>\":")
ZO_CreateStringId("SI_OSFP_DIALOG_RENAME_PROFILE_TITLE",  "Rename Profile")
ZO_CreateStringId("SI_OSFP_DIALOG_RENAME_PROFILE_TEXT",   "Enter a new name for profile \"<<1>>\":")
ZO_CreateStringId("SI_OSFP_DIALOG_DELETE_PROFILE_TITLE",  "Delete Profile")
ZO_CreateStringId("SI_OSFP_DIALOG_DELETE_PROFILE_TEXT",   "Permanently delete profile \"<<1>>\" and all its favorites/tags?")
ZO_CreateStringId("SI_OSFP_DIALOG_SAVE_DEFAULT_TITLE",    "Save to Default Profile")
ZO_CreateStringId("SI_OSFP_DIALOG_SAVE_DEFAULT_TEXT",     "Overwrite \"<<2>>\" with a copy of \"<<1>>\"?")
ZO_CreateStringId("SI_OSFP_DIALOG_RESTORE_BUILTIN_TITLE", "Reset to Built-in Preset")
ZO_CreateStringId("SI_OSFP_DIALOG_RESTORE_BUILTIN_TEXT",  "Overwrite \"<<1>>\" with the addon's built-in preset and load it? Current edits in \"<<1>>\" will be overwritten; other profiles are unaffected.")

-- Built-in preset tag names (localized)
ZO_CreateStringId("SI_OSFP_PRESET_TAG_VFX",             "Visual Effects")
ZO_CreateStringId("SI_OSFP_PRESET_TAG_MEME",            "Meme & Commemorative")
ZO_CreateStringId("SI_OSFP_PRESET_TAG_HIDDEN_SHEATHED", "Hidden When Sheathed")

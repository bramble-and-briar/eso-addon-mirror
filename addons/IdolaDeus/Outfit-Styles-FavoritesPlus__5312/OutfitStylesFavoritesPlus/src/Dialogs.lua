local OSF = OutfitStylesFavoritesPlus

-- Dialogs.lua
-- Registers native ESO two-button dialogs (ZO_Dialog1, no custom XML required)
-- for creating, renaming, and deleting custom favorite tags.

local DIALOG_CREATE_TAG       = "OUTFIT_STYLES_FAVORITES_PLUS_CREATE_TAG_DIALOG"
local DIALOG_RENAME_TAG       = "OUTFIT_STYLES_FAVORITES_PLUS_RENAME_TAG_DIALOG"
local DIALOG_DELETE_TAG       = "OUTFIT_STYLES_FAVORITES_PLUS_DELETE_TAG_DIALOG"
local DIALOG_CREATE_PROFILE   = "OUTFIT_STYLES_FAVORITES_PLUS_CREATE_PROFILE_DIALOG"
local DIALOG_DUP_PROFILE      = "OUTFIT_STYLES_FAVORITES_PLUS_DUPLICATE_PROFILE_DIALOG"
local DIALOG_RENAME_PROFILE   = "OUTFIT_STYLES_FAVORITES_PLUS_RENAME_PROFILE_DIALOG"
local DIALOG_DELETE_PROFILE   = "OUTFIT_STYLES_FAVORITES_PLUS_DELETE_PROFILE_DIALOG"
local DIALOG_SAVE_TO_DEFAULT  = "OUTFIT_STYLES_FAVORITES_PLUS_SAVE_TO_DEFAULT_PROFILE_DIALOG"
local DIALOG_RESTORE_BUILTIN  = "OUTFIT_STYLES_FAVORITES_PLUS_RESTORE_BUILTIN_PRESET_DIALOG"

function OSF:InitializeDialogs()
    -- 1. Create Tag (optionally assigns the new tag to a single style or batch of styles)
    ZO_Dialogs_RegisterCustomDialog(DIALOG_CREATE_TAG, {
        canQueue = true,
        title = {
            text = SI_OSFP_DIALOG_CREATE_TAG_TITLE,
        },
        mainText = {
            text = SI_OSFP_DIALOG_CREATE_TAG_TEXT,
        },
        editBox = {
            maxInputCharacters = 32,
            selectAll = true,
        },
        buttons = {
            {
                text = SI_DIALOG_CONFIRM,
                requiresTextInput = true,
                callback = function(dialog)
                    local rawName = ZO_Dialogs_GetEditBoxText(dialog)
                    local data = dialog.data or {}
                    if data.styleKeys and #data.styleKeys > 0 then
                        OSF:BatchAddTag(data.styleKeys, rawName)
                    elseif data.styleKey then
                        OSF:AddTagToStyle(data.styleKey, rawName)
                    else
                        OSF:CreateTag(rawName)
                    end
                end,
            },
            {
                text = SI_DIALOG_CANCEL,
            },
        },
    })

    -- 2. Rename Tag
    ZO_Dialogs_RegisterCustomDialog(DIALOG_RENAME_TAG, {
        canQueue = true,
        title = {
            text = SI_OSFP_DIALOG_RENAME_TAG_TITLE,
        },
        mainText = {
            text = SI_OSFP_DIALOG_RENAME_TAG_TEXT,
        },
        editBox = {
            maxInputCharacters = 32,
            selectAll = true,
        },
        buttons = {
            {
                text = SI_DIALOG_CONFIRM,
                requiresTextInput = true,
                callback = function(dialog)
                    local newName = ZO_Dialogs_GetEditBoxText(dialog)
                    local data = dialog.data
                    if data and data.oldName then
                        OSF:RenameTag(data.oldName, newName)
                    end
                end,
            },
            {
                text = SI_DIALOG_CANCEL,
            },
        },
    })

    -- 3. Delete Tag confirmation
    ZO_Dialogs_RegisterCustomDialog(DIALOG_DELETE_TAG, {
        canQueue = true,
        title = {
            text = SI_OSFP_DIALOG_DELETE_TAG_TITLE,
        },
        mainText = {
            text = SI_OSFP_DIALOG_DELETE_TAG_TEXT,
        },
        buttons = {
            {
                text = SI_DIALOG_CONFIRM,
                callback = function(dialog)
                    local data = dialog.data
                    if data and data.tagName then
                        OSF:DeleteTag(data.tagName)
                    end
                end,
            },
            {
                text = SI_DIALOG_CANCEL,
            },
        },
    })

    -- 4. Create Empty Profile
    ZO_Dialogs_RegisterCustomDialog(DIALOG_CREATE_PROFILE, {
        canQueue = true,
        title = {
            text = SI_OSFP_DIALOG_CREATE_PROFILE_TITLE,
        },
        mainText = {
            text = SI_OSFP_DIALOG_CREATE_PROFILE_TEXT,
        },
        editBox = {
            maxInputCharacters = 32,
            selectAll = true,
        },
        buttons = {
            {
                text = SI_DIALOG_CONFIRM,
                requiresTextInput = true,
                callback = function(dialog)
                    local name = ZO_Dialogs_GetEditBoxText(dialog)
                    OSF:CreateProfile(name, true)
                end,
            },
            {
                text = SI_DIALOG_CANCEL,
            },
        },
    })

    -- 5. Duplicate Current Profile
    ZO_Dialogs_RegisterCustomDialog(DIALOG_DUP_PROFILE, {
        canQueue = true,
        title = {
            text = SI_OSFP_DIALOG_DUP_PROFILE_TITLE,
        },
        mainText = {
            text = SI_OSFP_DIALOG_DUP_PROFILE_TEXT,
        },
        editBox = {
            maxInputCharacters = 32,
            selectAll = true,
        },
        buttons = {
            {
                text = SI_DIALOG_CONFIRM,
                requiresTextInput = true,
                callback = function(dialog)
                    local name = ZO_Dialogs_GetEditBoxText(dialog)
                    OSF:DuplicateCurrentProfile(name)
                end,
            },
            {
                text = SI_DIALOG_CANCEL,
            },
        },
    })

    -- 6. Rename Profile
    ZO_Dialogs_RegisterCustomDialog(DIALOG_RENAME_PROFILE, {
        canQueue = true,
        title = {
            text = SI_OSFP_DIALOG_RENAME_PROFILE_TITLE,
        },
        mainText = {
            text = SI_OSFP_DIALOG_RENAME_PROFILE_TEXT,
        },
        editBox = {
            maxInputCharacters = 32,
            selectAll = true,
        },
        buttons = {
            {
                text = SI_DIALOG_CONFIRM,
                requiresTextInput = true,
                callback = function(dialog)
                    local newName = ZO_Dialogs_GetEditBoxText(dialog)
                    local data = dialog.data
                    if data and data.oldName then
                        OSF:RenameProfile(data.oldName, newName)
                    end
                end,
            },
            {
                text = SI_DIALOG_CANCEL,
            },
        },
    })

    -- 7. Delete Profile confirmation
    ZO_Dialogs_RegisterCustomDialog(DIALOG_DELETE_PROFILE, {
        canQueue = true,
        title = {
            text = SI_OSFP_DIALOG_DELETE_PROFILE_TITLE,
        },
        mainText = {
            text = SI_OSFP_DIALOG_DELETE_PROFILE_TEXT,
        },
        buttons = {
            {
                text = SI_DIALOG_CONFIRM,
                callback = function(dialog)
                    local data = dialog.data
                    if data and data.profileName then
                        OSF:DeleteProfile(data.profileName)
                    end
                end,
            },
            {
                text = SI_DIALOG_CANCEL,
            },
        },
    })

    -- 8. Save Current Profile to Default Profile confirmation
    ZO_Dialogs_RegisterCustomDialog(DIALOG_SAVE_TO_DEFAULT, {
        canQueue = true,
        title = {
            text = SI_OSFP_DIALOG_SAVE_DEFAULT_TITLE,
        },
        mainText = {
            text = SI_OSFP_DIALOG_SAVE_DEFAULT_TEXT,
        },
        buttons = {
            {
                text = SI_DIALOG_CONFIRM,
                callback = function()
                    OSF:SaveCurrentToDefaultProfile()
                end,
            },
            {
                text = SI_DIALOG_CANCEL,
            },
        },
    })

    -- 9. Restore Built-in Preset confirmation
    ZO_Dialogs_RegisterCustomDialog(DIALOG_RESTORE_BUILTIN, {
        canQueue = true,
        title = {
            text = SI_OSFP_DIALOG_RESTORE_BUILTIN_TITLE,
        },
        mainText = {
            text = SI_OSFP_DIALOG_RESTORE_BUILTIN_TEXT,
        },
        buttons = {
            {
                text = SI_DIALOG_CONFIRM,
                callback = function()
                    OSF:RestoreBuiltinPreset()
                end,
            },
            {
                text = SI_DIALOG_CANCEL,
            },
        },
    })
end

function OSF:ShowCreateTagDialog(data)
    ZO_Dialogs_ShowDialog(DIALOG_CREATE_TAG, data or {}, {
        initialEditText = "",
    })
end

function OSF:ShowRenameTagDialog(oldKey)
    if not oldKey then return end
    local display = self:GetTagDisplayName(oldKey)
    ZO_Dialogs_ShowDialog(DIALOG_RENAME_TAG, { oldName = oldKey }, {
        mainTextParams = { display },
        initialEditText = display,
    })
end

function OSF:ShowDeleteTagDialog(tagKey)
    if not tagKey then return end
    ZO_Dialogs_ShowDialog(DIALOG_DELETE_TAG, { tagName = tagKey }, {
        mainTextParams = { self:GetTagDisplayName(tagKey) },
    })
end

function OSF:ShowCreateProfileDialog()
    ZO_Dialogs_ShowDialog(DIALOG_CREATE_PROFILE, {}, {
        initialEditText = "",
    })
end

function OSF:ShowDuplicateProfileDialog()
    local display = self:GetProfileDisplayName(self:GetActiveProfileName())
    ZO_Dialogs_ShowDialog(DIALOG_DUP_PROFILE, {}, {
        mainTextParams = { display },
        initialEditText = display .. " (2)",
    })
end

function OSF:ShowRenameProfileDialog(oldKey)
    if not oldKey then return end
    local display = self:GetProfileDisplayName(oldKey)
    ZO_Dialogs_ShowDialog(DIALOG_RENAME_PROFILE, { oldName = oldKey }, {
        mainTextParams = { display },
        initialEditText = display,
    })
end

function OSF:ShowDeleteProfileDialog(profileKey)
    if not profileKey then return end
    ZO_Dialogs_ShowDialog(DIALOG_DELETE_PROFILE, { profileName = profileKey }, {
        mainTextParams = { self:GetProfileDisplayName(profileKey) },
    })
end

function OSF:ShowSaveToDefaultProfileDialog()
    ZO_Dialogs_ShowDialog(DIALOG_SAVE_TO_DEFAULT, {}, {
        mainTextParams = { self:GetProfileDisplayName(self:GetActiveProfileName()), self:GetDefaultProfileName() },
    })
end

function OSF:ShowRestoreBuiltinPresetDialog()
    ZO_Dialogs_ShowDialog(DIALOG_RESTORE_BUILTIN, {}, {
        mainTextParams = { self:GetDefaultProfileName() },
    })
end

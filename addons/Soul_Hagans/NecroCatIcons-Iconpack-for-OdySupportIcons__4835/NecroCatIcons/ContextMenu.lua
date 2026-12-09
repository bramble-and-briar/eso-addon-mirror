local NCI = NecroCatIcons
local LCM = LibCustomMenu

local function AddMenuItems(displayName)
    if not NCI.IsKnownAccount(displayName) then return end

    if NCI.IsHidden(displayName) then
        AddCustomMenuItem(GetString(SI_NCI_MENU_SHOW), function()
            NCI.SetHidden(displayName, false)
        end)
    else
        AddCustomMenuItem(GetString(SI_NCI_MENU_HIDE), function()
            NCI.SetHidden(displayName, true)
        end)
    end

    AddCustomMenuItem(GetString(SI_NCI_MENU_OPEN), function()
        NCI.OpenUI()
    end)
end

local function OnSocialRowMenu(rowData)
    if not rowData or not rowData.displayName then return end
    AddMenuItems(rowData.displayName)
end

local function OnChatPlayerMenu(playerName)
    if not playerName or playerName == "" then return end
    AddMenuItems(playerName)
end

function NCI.InitContextMenu()
    if not LCM then return end

    LCM:RegisterFriendsListContextMenu(OnSocialRowMenu, LCM.CATEGORY_LATE)
    LCM:RegisterGuildRosterContextMenu(OnSocialRowMenu, LCM.CATEGORY_LATE)
    LCM:RegisterGroupListContextMenu(OnSocialRowMenu, LCM.CATEGORY_LATE)
    LCM:RegisterPlayerContextMenu(OnChatPlayerMenu, LCM.CATEGORY_LATE)
end
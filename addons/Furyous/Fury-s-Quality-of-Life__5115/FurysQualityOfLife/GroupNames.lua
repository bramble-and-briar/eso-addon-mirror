-- Fury's Quality of Life - @names in the group window and leaderboards
-- Idea from Group User ID by @Jarva and @Masteroshi430 (credited in the settings, README and
-- ESOUI page). Our own code.
--
-- On PC the group window and the leaderboards show character names. With these switches on
-- they show @names instead, whatever the game's own name setting says, and hovering the name
-- shows the character name. Three switches: the group window, the leaderboards (trials,
-- arenas, Endless Archive, battlegrounds, Tales of Tribute, Cyrodiil), and the Alliance War
-- Emperor list.
-- Each one wraps the game's own row setup: the game fills the row first, then only the name
-- is swapped.

local QOL = FurysQualityOfLife

local hooked = {}

local function AtName(displayName)
    if displayName == nil or displayName == "" then return nil end
    return ZO_FormatUserFacingDisplayName(displayName)
end

-- Remembers the character name on the label, for the hover.
local function Swap(label, displayName, characterName, format)
    local at = AtName(displayName)
    if not at then
        label.furysQolCharacter = nil
        return
    end
    label:SetText(format and format(at) or at)
    label.furysQolCharacter = characterName and ZO_FormatUserFacingCharacterName(characterName) or nil
end

local function HookGroup()
    if hooked.group or not GROUP_LIST then return end
    hooked.group = true
    SecurePostHook(GROUP_LIST, "SetupGroupEntry", function(_, control, data)
        if not QOL.SV().groupNames then
            control.characterNameLabel.furysQolCharacter = nil
            return
        end
        Swap(control.characterNameLabel, data.displayName, data.rawCharacterName or data.characterName,
            function(at) return zo_strformat(SI_GROUP_LIST_PANEL_CHARACTER_NAME, data.index, at) end)
    end)
end

local function HookBoards()
    if hooked.boards or not LEADERBOARDS then return end
    hooked.boards = true
    SecurePostHook(LEADERBOARDS, "SetupLeaderboardPlayerEntry", function(_, control, data)
        if not QOL.SV().boardNames then
            control.nameLabel.furysQolCharacter = nil
            return
        end
        Swap(control.nameLabel, data.displayName, data.characterName)
    end)
end

local function HookEmperor()
    if hooked.emperor or not CAMPAIGN_EMPEROR then return end
    hooked.emperor = true
    SecurePostHook(CAMPAIGN_EMPEROR, "SetupLeaderboardEntry", function(_, control, data)
        if not QOL.SV().emperorNames then
            control.nameLabel.furysQolCharacter = nil
            return
        end
        Swap(control.nameLabel, data.displayName, data.name)
    end)
end

-- Hovering a swapped name shows the character name (the game would show the @name again).
local function HookHover()
    if hooked.hover or not ZO_SocialListKeyboard then return end
    hooked.hover = true
    SecurePostHook(ZO_SocialListKeyboard, "CharacterName_OnMouseEnter", function(_, control)
        local character = control.furysQolCharacter
        if not character then return end
        InitializeTooltip(InformationTooltip)
        local textWidth = control:GetTextDimensions()
        InformationTooltip:ClearAnchors()
        InformationTooltip:SetAnchor(BOTTOM, control, TOPLEFT, textWidth * 0.5, 0)
        SetTooltipText(InformationTooltip, character)
    end)
end

local function RefreshList(list)
    if list and list.RefreshVisible then list:RefreshVisible() end
end

function QOL.RefreshGroupNames()
    local sv = QOL.SV()
    if sv.groupNames then HookGroup() end
    if sv.boardNames then HookBoards() end
    if sv.emperorNames then HookEmperor() end
    if sv.groupNames or sv.boardNames or sv.emperorNames then HookHover() end
    if hooked.group then RefreshList(GROUP_LIST) end
    if hooked.boards then RefreshList(LEADERBOARDS) end
    if hooked.emperor then RefreshList(CAMPAIGN_EMPEROR) end
end

function QOL.InitGroupNames()
    QOL.RefreshGroupNames()
end

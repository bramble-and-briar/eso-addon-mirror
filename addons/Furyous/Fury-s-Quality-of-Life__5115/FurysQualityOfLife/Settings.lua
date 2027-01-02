-- Fury's Quality of Life - settings page (Settings > Addons > Fury's Quality of Life). Each feature
-- is built as a box in the file of its group (SettingsCombat, Gear, Groups, Popups, Upkeep, World) and
-- sorted into eight kinds of help (SettingsKinds.lua). The same kinds fill the main window (/fqol), so
-- both always hold the same settings.

local QOL = FurysQualityOfLife
local Text = GetString

local PANEL = "FurysQualityOfLife_Settings"
local CHAT_WINDOWS = 3
local panel

-- Every box, in the order the Start here guide goes through them. The page sorts them A to Z.
local BOXES = {
    "Deconstruct", "RefineAll", "Fishing", "QueueAlert", "ArmorLock", "DungeonOrder", "StickerbookQueue",
    "CloudrestSwap", "CombatLog", "GroupNames", "Callouts", "WhoPulled", "RunSummary", "GroupShare", "SkillBars", "GroupFrames",
    "ResourceBars", "SidePanel", "StackTracker", "ArmoryStyle", "StickerbookBind", "Food", "Reminders",
    "AutoRepair", "AutoCharge", "DismissPets", "MailNotices", "GroupNotices", "LeaderPrompt", "FriendLines",
    "Wayshrine", "AutoConfirm", "SneakLoot", "AutoInvite", "Leads", "SurveyMaps", "ChatWindows", "ChatNotes", "OwnChat",
    "LootHistory",
    "GroupFinder", "CloseBooks", "Containers", "CraftOrder", "GearSets", "DestroyWrits", "HouseEditor",
    "HouseLights", "Housefly", "Rapport", "SkipDialog", "TomeChallenges", "GearCheck", "QuestTracker",
    "QuickslotPicker", "UiLists", "UiAddons", "UiMenus", "UiTurn", "UiActions", "UiKeyBar", "UiOpen", "UiCompass", "UiDark", "UiShort",
    "UiLoot", "Werewolf",
    -- Not in the guide: nothing to turn on, listed so the window has everything
    "CommandCenter", "LinkGear", "MoveWindows", "Pledges",
}

-- The "Jump to" row at the top of this page: one link per kind of help. A click scrolls the page so that
-- kind's heading sits at the top. Each heading gets a "Back to top" link.
local function ScrollTo(control)
    if panel and panel.container and control then ZO_Scroll_ScrollControlToTop(panel.container, control) end
end

local function TextLink(parent, text, tip, onClick)
    local T = QOL.Theme
    local link = WINDOW_MANAGER:CreateControl(nil, parent, CT_BUTTON)
    link:SetFont(T.FONT_BODY)
    link:SetText(text)
    link:SetNormalFontColor(T.VIOLET:UnpackRGBA())
    link:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
    link:SetClickSound("Click")
    link:SetDimensions(link:GetLabelControl():GetTextDimensions())
    link:SetHandler("OnClicked", onClick)
    T.Tip(link, tip)
    return link
end

local function JumpRow(control)
    local T = QOL.Theme
    local width = control:GetWidth()
    if width < 100 then width = 510 end   -- LibAddonMenu's full-width row
    local label = WINDOW_MANAGER:CreateControl(nil, control, CT_LABEL)
    label:SetFont(T.FONT_BODY)
    label:SetColor(T.SUB:UnpackRGBA())
    label:SetText(Text(SI_FURYSQUALITYOFLIFE_JUMP_TO))
    label:SetAnchor(TOPLEFT, control, TOPLEFT, 0, 4)
    local x, y, gap = label:GetTextWidth() + 12, 4, 18
    for _, kind in ipairs(QOL.kinds) do
        local link = TextLink(control, kind.title,
            zo_strformat(Text(SI_FURYSQUALITYOFLIFE_SCROLLS_THIS_PAGE_TO_THE_GROUP), kind.title),
            function() ScrollTo(_G[kind.reference]) end)
        local w, h = link:GetDimensions()
        if x + w > width and x > 0 then x, y = 0, y + h + 4 end
        link:SetAnchor(TOPLEFT, control, TOPLEFT, x, y)
        x = x + w + gap
    end
end

local function BackToTopLinks()
    for _, kind in ipairs(QOL.kinds) do
        local header = _G[kind.reference]
        if header and not header.furyTop then
            header.furyTop = TextLink(header, Text(SI_FURYSQUALITYOFLIFE_BACK_TO_TOP),
                Text(SI_FURYSQUALITYOFLIFE_SCROLLS_THIS_PAGE_BACK_TO_THE),
                function() ZO_Scroll_ResetToTop(panel.container) end)
            header.furyTop:SetFont(QOL.Theme.FONT_SMALL)
            header.furyTop:SetDimensions(header.furyTop:GetLabelControl():GetTextDimensions())
            header.furyTop:SetNormalFontColor(QOL.Theme.SUB:UnpackRGBA())
            header.furyTop:SetAnchor(BOTTOMRIGHT, header, BOTTOMRIGHT, 0, -2)
        end
    end
end

-- The page
local function RegisterPanel()
    return LibAddonMenu2:RegisterAddonPanel(PANEL, {
        type = "panel",
        name = QOL.title,
        displayName = "|c" .. QOL.Theme.HEX.VIOLET .. QOL.title .. "|r",
        author = "Furyous",
        version = QOL.version,
        registerForRefresh = true,
        registerForDefaults = true,
    })
end

local function RefillDrop(name)
    local drop = _G["FurysQualityOfLife_" .. name]   -- made with the page's controls
    if not drop then return end
    drop:UpdateChoices()
    drop:UpdateValue()
    return drop
end

local function OnPageOpened()
    for _, fill in ipairs(QOL.gfListFills) do fill() end
    QOL.FillChatTabChoices()
    QOL.FillAssistantChoices()
    for _, kind in ipairs(QOL.ASSISTANTS) do
        local drop = RefillDrop("Assist_" .. kind.key)
        if drop then drop:UpdateDisabled() end
    end
    for slot = 1, CHAT_WINDOWS do RefillDrop("ChatWin" .. slot) end
end

-- The Chat windows lists read your chat tabs again each time this page opens, so a tab you just made
-- shows without a reload.
local function WatchPage()
    CALLBACK_MANAGER:RegisterCallback("LAM-BeforePanelControlsCreated", function(opened)
        if opened == panel then
            QOL.FillChatTabChoices()
            QOL.FillAssistantChoices()
        end
    end)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", function(created)
        if created == panel then BackToTopLinks() end
    end)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(opened)
        if opened == panel then OnPageOpened() end
    end)
end

local function Add(options, list)
    for _, option in ipairs(list) do options[#options + 1] = option end
end

-- The big button comes first: it opens the settings window, where the same settings are easier to find.
local function TopOfPage()
    local P = QOL.SettingsParts
    local moveWindows, resetPlaces = P.MoveButtons()
    return {
        QOL.Theme.DoorOption(function() QOL.settingsWindow:Show() end),
        P.Note(Text(SI_FURYSQUALITYOFLIFE_SMALL_COMFORTS_FOR_EVERYDAY_PLAY_FQOL_OPENS)),
        P.Button(Text(SI_LIBFURY_START_HERE), Text(SI_FURYSQUALITYOFLIFE_A_SHORT_GUIDE_THROUGH_THE_FIRST), QOL.ShowWalkthrough),
        moveWindows, resetPlaces,
        { type = "custom", width = "full", minHeight = 30, createFunc = JumpRow },
    }
end

-- Every feature's box by its key, each built once.
local function AllBoxes()
    local boxes = {}
    for _, key in ipairs(BOXES) do boxes[key] = QOL.SettingsBoxes[key]() end
    boxes.GameSettings = {}
    QOL.GameSettingsOptions(boxes.GameSettings)
    return boxes
end

-- Every feature (a box with On/Off) and its first switch, for the Start here walkthrough.
local function FindFeatures(boxes)
    local options = {}
    for _, key in ipairs(BOXES) do Add(options, boxes[key]) end
    Add(options, boxes.GameSettings)
    local features, feature = {}, nil
    for _, option in ipairs(options) do
        if option.type == "header" and not option.sub then
            feature = nil
            if option.state then
                feature = { name = option.name, state = option.state }
                features[#features + 1] = feature
            end
        elseif option.type == "checkbox" and feature and not feature.switch then
            feature.switch = option
        end
    end
    return features
end

-- The main window, Start here and these settings in one (LibFury, T.SettingsWindow).
local function MakeWindow(options)
    QOL.settingsWindow = QOL.Theme.SettingsWindow(options, {
        panel = panel, title = QOL.title, version = QOL.version,
        kinds = QOL.kinds, overview = QOL.Overview(),
        start = function() QOL.ShowWalkthrough() end,   -- Start here opens the walkthrough
        startTip = Text(SI_FURYSQUALITYOFLIFE_NEW_HERE_A_SHORT_GUIDE_THROUGH),
        gear = function() QOL.OpenSettings() end,
        gearTip = Text(SI_FURYSQUALITYOFLIFE_THE_SAME_SETTINGS_IN_THE_GAME),
    })
    -- Made ahead of time, hidden, once you stand idle after login (LibFury).
    QOL.settingsWindow:Prebuild()
end

function QOL.InitSettings()
    local T = QOL.Theme
    panel = RegisterPanel()
    WatchPage()
    local boxes = AllBoxes()
    QOL.walkFeatures = FindFeatures(boxes)
    QOL.kinds = QOL.BuildKinds(boxes)
    -- What is not a feature: the Chat messages and Theme boxes, the same on the page and in the window.
    local rest = {}
    Add(rest, T.ChatOptions())
    Add(rest, T.ThemeOptions())
    rest = T.Boxes(rest)
    -- The page: the big button, then every setting under its kind of help, each row a box, A to Z (LibFury).
    local options = TopOfPage()
    Add(options, T.Boxes(QOL.KindPage(QOL.kinds)))
    Add(options, rest)
    T.MoreOptions(options)
    LibAddonMenu2:RegisterOptionControls(PANEL, options)
    T.StylePanel(panel)   -- glyph and Prose Antique title
    T.MoreOptions(rest)
    MakeWindow(rest)
end

-- The game's own settings page (Settings > Addons > Fury's Quality of Life): the main window's gear,
-- /qol settings, the Command Center tiles and the sidebar.
function QOL.OpenSettings()
    QOL.HideStart()
    LibAddonMenu2:OpenToPanel(panel)
end

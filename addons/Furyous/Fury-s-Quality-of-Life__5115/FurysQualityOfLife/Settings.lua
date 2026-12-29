-- Fury's Quality of Life - settings page (Settings > Addons > Fury's Quality of Life). Each feature
-- sits in its own box that opens and closes, built in the file of its group (SettingsCombat, Gear,
-- Groups, Popups, Upkeep, World). The same list also fills the main window (/qol), so both always hold
-- the same settings.

local QOL = FurysQualityOfLife
local G = GetString

local PANEL = "FurysQualityOfLife_Settings"
local CHAT_WINDOWS = 3
local panel

-- The features in six groups, on this page, in the main window's menu and in the Start here guide.
-- Inside a group the boxes are sorted A to Z by the shared code. A feature that is in no list lands in
-- the last group.
QOL.GROUPS = {
    { name = G(SI_FURYSQUALITYOFLIFE_COMBAT), G(SI_FURYSQUALITYOFLIFE_COMBAT_LOG),
        G(SI_FURYSQUALITYOFLIFE_QUICKSLOT_PICKER), G(SI_FURYSQUALITYOFLIFE_RESOURCE_BARS),
        G(SI_FURYSQUALITYOFLIFE_RUN_SUMMARY), G(SI_FURYSQUALITYOFLIFE_SKILL_BARS),
        G(SI_FURYSQUALITYOFLIFE_STACK_TRACKER), G(SI_FURYSQUALITYOFLIFE_WHO_PULLED) },
    { name = G(SI_FURYSQUALITYOFLIFE_GEAR_AND_BAGS), G(SI_FURYSQUALITYOFLIFE_ARMOR_LOCK),
        G(SI_LIBFURY_W_ARMORY_STYLE), G(SI_FURYSQUALITYOFLIFE_CONTAINERS_2), G(SI_FURYSQUALITYOFLIFE_CRAFT_ORDER),
        G(SI_LIBFURY_W_DECONSTRUCT), G(SI_FURYSQUALITYOFLIFE_DESTROY_EVENT_WRITS_2),
        G(SI_FURYSQUALITYOFLIFE_GEAR_CHECK), G(SI_LIBFURY_GEAR_BOX), G(SI_FURYSQUALITYOFLIFE_LOOT_HISTORY),
        G(SI_FURYSQUALITYOFLIFE_REFINE_ALL), G(SI_FURYSQUALITYOFLIFE_SNEAK_AUTO_LOOT),
        G(SI_FURYSQUALITYOFLIFE_STICKERBOOK_BIND) },
    { name = G(SI_FURYSQUALITYOFLIFE_GROUPS_AND_DUNGEONS), G(SI_FURYSQUALITYOFLIFE_AUTO_INVITE),
        G(SI_FURYSQUALITYOFLIFE_CHEST_AND_HEAVY_SACK), G(SI_FURYSQUALITYOFLIFE_CLOUDREST_BAR_SWAP),
        G(SI_FURYSQUALITYOFLIFE_DISMISS_PETS_AND_COMPANIONS), G(SI_FURYSQUALITYOFLIFE_DUNGEON_A_TO_Z),
        G(SI_FURYSQUALITYOFLIFE_GF_BOX), G(SI_FURYSQUALITYOFLIFE_GROUP_NAMES),
            G(SI_FURYSQUALITYOFLIFE_GROUP_FRAMES),
        G(SI_FURYSQUALITYOFLIFE_QUEUE_ALERT), G(SI_FURYSQUALITYOFLIFE_QUEST_TRACKER_IN_TRIALS),
        G(SI_FURYSQUALITYOFLIFE_STICKERBOOK_QUEUE) },
    { name = G(SI_FURYSQUALITYOFLIFE_POPUPS_AND_PROMPTS), G(SI_FURYSQUALITYOFLIFE_AUTO_CONFIRM),
        G(SI_FURYSQUALITYOFLIFE_CLOSE_BOOKS), G(SI_FURYSQUALITYOFLIFE_FRIENDS_NOTIFICATION),
        G(SI_FURYSQUALITYOFLIFE_GROUP_NOTIFICATIONS), G(SI_FURYSQUALITYOFLIFE_MAIL_NOTIFICATIONS),
        G(SI_FURYSQUALITYOFLIFE_SKIP_THE_FIRST_DIALOG), G(SI_FURYSQUALITYOFLIFE_TOME_CHALLENGES),
        G(SI_FURYSQUALITYOFLIFE_TRAVEL_TO_GROUP_LEADER), G(SI_FURYSQUALITYOFLIFE_WAYSHRINE_CONFIRMATION) },
    { name = G(SI_FURYSQUALITYOFLIFE_UPKEEP), G(SI_FURYSQUALITYOFLIFE_AUTO_CHARGE_WEAPONS),
        G(SI_FURYSQUALITYOFLIFE_AUTO_REPAIR), G(SI_FURYSQUALITYOFLIFE_FOOD), G(SI_FURYSQUALITYOFLIFE_REMINDERS) },
    { name = G(SI_FURYSQUALITYOFLIFE_WORLD_AND_GAME), G(SI_FURYSQUALITYOFLIFE_CHECKER),
        G(SI_FURYSQUALITYOFLIFE_CHAT_WINDOWS),
        G(SI_FURYSQUALITYOFLIFE_COMPANION_RAPPORT), G(SI_FURYSQUALITYOFLIFE_FISHING),
        G(SI_FURYSQUALITYOFLIFE_HIDDEN_GAME_SETTINGS), G(SI_FURYSQUALITYOFLIFE_HE_TITLE),
        G(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS), G(SI_FURYSQUALITYOFLIFE_FLY),
        G(SI_FURYSQUALITYOFLIFE_LEADS), G(SI_FURYSQUALITYOFLIFE_SIDE_PANEL),
        G(SI_FURYSQUALITYOFLIFE_SURVEY_MAPS) },
}

-- Every box, in the order the Start here guide goes through them. The page sorts them A to Z.
local BOXES = {
    "Deconstruct", "RefineAll", "Fishing", "QueueAlert", "ArmorLock", "DungeonOrder", "StickerbookQueue",
    "CloudrestSwap", "CombatLog", "GroupNames", "Callouts", "WhoPulled", "RunSummary", "SkillBars", "GroupFrames",
    "ResourceBars", "SidePanel", "StackTracker", "ArmoryStyle", "StickerbookBind", "Food", "Reminders",
    "AutoRepair", "AutoCharge", "DismissPets", "MailNotices", "GroupNotices", "LeaderPrompt", "FriendLines",
    "Wayshrine", "AutoConfirm", "SneakLoot", "AutoInvite", "Leads", "SurveyMaps", "ChatWindows", "LootHistory",
    "GroupFinder", "CloseBooks", "Containers", "CraftOrder", "GearSets", "DestroyWrits", "HouseEditor",
    "HouseLights", "Housefly", "Rapport", "SkipDialog", "TomeChallenges", "GearCheck", "QuestTracker",
    "QuickslotPicker", "AddonChecker",
}

-- Puts the features under their group headings. What comes before the first feature stays on top;
-- a header with fixed = true and everything after it stays at the end, under "About".
local function Grouped(options)
    local top, parts, tail = {}, {}, {}
    local current, inTail = nil, false
    for _, option in ipairs(options) do
        if option.type == "header" and not option.sub then
            if option.fixed then inTail = true end
            if not inTail then
                current = { name = option.name }
                parts[#parts + 1] = current
            end
        end
        if inTail then
            tail[#tail + 1] = option
        elseif current then
            current[#current + 1] = option
        else
            top[#top + 1] = option
        end
    end
    local groupOf = {}
    for index, group in ipairs(QOL.GROUPS) do
        for _, name in ipairs(group) do groupOf[name] = index end
    end
    local out = top
    for index, group in ipairs(QOL.GROUPS) do
        -- A name, so the Jump to links can scroll the page to it
        out[#out + 1] = { type = "header", name = group.name, group = true, reference = "FurysQualityOfLife_Group" .. index }
        for _, part in ipairs(parts) do
            local here = (groupOf[part.name] or #QOL.GROUPS) == index
            for _, option in ipairs(here and part or {}) do out[#out + 1] = option end
        end
    end
    if #tail > 0 then   -- credits moved to the ESOUI page, so nothing is fixed now
        out[#out + 1] = { type = "header", name = G(SI_FURYSQUALITYOFLIFE_ABOUT), group = true }
        for _, option in ipairs(tail) do out[#out + 1] = option end
    end
    return out
end

-- The "Jump to" row at the top of this page: one link per group. A click scrolls the page so that
-- group's heading sits at the top. Each group heading gets a "Back to top" link.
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
    label:SetText(G(SI_FURYSQUALITYOFLIFE_JUMP_TO))
    label:SetAnchor(TOPLEFT, control, TOPLEFT, 0, 4)
    local x, y, gap = label:GetTextWidth() + 12, 4, 18
    for index, group in ipairs(QOL.GROUPS) do
        local link = TextLink(control, group.name,
            zo_strformat(G(SI_FURYSQUALITYOFLIFE_SCROLLS_THIS_PAGE_TO_THE_GROUP), group.name),
            function() ScrollTo(_G["FurysQualityOfLife_Group" .. index]) end)
        local w, h = link:GetDimensions()
        if x + w > width and x > 0 then x, y = 0, y + h + 4 end
        link:SetAnchor(TOPLEFT, control, TOPLEFT, x, y)
        x = x + w + gap
    end
end

local function BackToTopLinks()
    for index = 1, #QOL.GROUPS do
        local header = _G["FurysQualityOfLife_Group" .. index]
        if header and not header.furyTop then
            header.furyTop = TextLink(header, G(SI_FURYSQUALITYOFLIFE_BACK_TO_TOP),
                G(SI_FURYSQUALITYOFLIFE_SCROLLS_THIS_PAGE_BACK_TO_THE),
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

local function TopOfPage()
    local P = QOL.SettingsParts
    return {
        P.Note(G(SI_FURYSQUALITYOFLIFE_SMALL_COMFORTS_FOR_EVERYDAY_PLAY_FQOL_OPENS)),
        P.HalfButton(G(SI_LIBFURY_START_HERE), G(SI_FURYSQUALITYOFLIFE_A_SHORT_GUIDE_THROUGH_THE_FIRST), QOL.ShowWalkthrough),
        P.HalfButton(G(SI_FURYSQUALITYOFLIFE_OPEN_THE_MAIN_WINDOW), G(SI_FURYSQUALITYOFLIFE_OPENS_QUALITY_OF_LIFE_S_MAIN),
            function() QOL.settingsWindow:Show() end),
        P.HalfButton(G(SI_FURYSQUALITYOFLIFE_MOVE_MY_WINDOWS), G(SI_FURYSQUALITYOFLIFE_CLOSES_THE_SETTINGS_AND_SHOWS_EVERY),
            QOL.StartMoving),
        P.HalfButton(G(SI_FURYSQUALITYOFLIFE_RESET_PLACES), G(SI_FURYSQUALITYOFLIFE_PUTS_EVERY_QUALITY_OF_LIFE_WINDOW),
            QOL.ResetPlaces),
        { type = "custom", width = "full", minHeight = 30, createFunc = JumpRow },
    }
end

local function AllOptions()
    local options = TopOfPage()
    for _, key in ipairs(BOXES) do Add(options, QOL.SettingsBoxes[key]()) end
    QOL.GameSettingsOptions(options)
    Add(options, QOL.Theme.ChatOptions())    -- Chat messages box
    Add(options, QOL.Theme.ThemeOptions())   -- Theme box
    return options
end

-- Every feature (a box with On/Off) and its first switch, for the Start here walkthrough.
local function FindFeatures(options)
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
    local about, overview = QOL.StartGuide()
    QOL.settingsWindow = QOL.Theme.SettingsWindow(options, {
        panel = panel, title = QOL.title, version = QOL.version,
        about = about, overview = overview,
        start = function() QOL.ShowWalkthrough() end,   -- Start here opens the walkthrough
        startTip = G(SI_FURYSQUALITYOFLIFE_NEW_HERE_A_SHORT_GUIDE_THROUGH),
        gear = function() QOL.OpenSettings() end,
        gearTip = G(SI_FURYSQUALITYOFLIFE_THE_SAME_SETTINGS_IN_THE_GAME),
    })
    -- Made ahead of time, hidden, once you stand idle after login (LibFury).
    QOL.settingsWindow:Prebuild()
end

function QOL.InitSettings()
    panel = RegisterPanel()
    WatchPage()
    local options = AllOptions()
    QOL.walkFeatures = FindFeatures(options)
    -- in six groups; LibFury gives every feature a box of its own and sorts the boxes A to Z
    options = QOL.Theme.Boxes(Grouped(options))
    QOL.Theme.MoreOptions(options)
    LibAddonMenu2:RegisterOptionControls(PANEL, options)
    QOL.Theme.StylePanel(panel)   -- glyph and Prose Antique title
    MakeWindow(options)
end

-- The game's own settings page (Settings > Addons > Fury's Quality of Life): the main window's gear,
-- /qol settings, the Command Center tiles and the sidebar.
function QOL.OpenSettings()
    QOL.HideStart()
    LibAddonMenu2:OpenToPanel(panel)
end

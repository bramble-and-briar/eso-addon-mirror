-- Fury's Quality of Life - settings page (Settings > Addons > Fury's Quality of Life)
-- Each feature sits in its own box that opens and closes (see Boxes). 1.0.22: the same list
-- also fills the main window (/qol), so both always hold the same settings.

local QOL = FurysQualityOfLife

local panel
QOL.walkSwitches = {}

-- The features in six groups, on this page, in the main window's menu and in the Start here
-- guide. Inside a group the boxes are sorted A to Z by the shared code. A feature that is in no
-- list lands in the last group.
-- 2026.12.22.02: a sixth group, "Pop-ups and prompts", for everything that answers or hides a
-- question or a line of the game's; Loot history and Sneak auto loot are with Gear and bags.
QOL.GROUPS = {
    { name = GetString(SI_FURYSQUALITYOFLIFE_COMBAT), GetString(SI_FURYSQUALITYOFLIFE_COMBAT_LOG), GetString(SI_FURYSQUALITYOFLIFE_QUICKSLOT_PICKER), GetString(SI_FURYSQUALITYOFLIFE_RESOURCE_BARS), GetString(SI_FURYSQUALITYOFLIFE_RUN_SUMMARY), GetString(SI_FURYSQUALITYOFLIFE_SKILL_BARS), GetString(SI_FURYSQUALITYOFLIFE_STACK_TRACKER), GetString(SI_FURYSQUALITYOFLIFE_WHO_PULLED) },
    { name = GetString(SI_FURYSQUALITYOFLIFE_GEAR_AND_BAGS), GetString(SI_FURYSQUALITYOFLIFE_ARMOR_LOCK), GetString(SI_LIBFURY_W_ARMORY_STYLE), GetString(SI_FURYSQUALITYOFLIFE_CONTAINERS_2), GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ORDER), GetString(SI_LIBFURY_W_DECONSTRUCT), GetString(SI_FURYSQUALITYOFLIFE_DESTROY_EVENT_WRITS_2), GetString(SI_FURYSQUALITYOFLIFE_GEAR_CHECK), GetString(SI_LIBFURY_GEAR_BOX), GetString(SI_FURYSQUALITYOFLIFE_LOOT_HISTORY), GetString(SI_FURYSQUALITYOFLIFE_REFINE_ALL), GetString(SI_FURYSQUALITYOFLIFE_SNEAK_AUTO_LOOT), GetString(SI_FURYSQUALITYOFLIFE_STICKERBOOK_BIND) },
    { name = GetString(SI_FURYSQUALITYOFLIFE_GROUPS_AND_DUNGEONS), GetString(SI_FURYSQUALITYOFLIFE_AUTO_INVITE), GetString(SI_FURYSQUALITYOFLIFE_CHEST_AND_HEAVY_SACK), GetString(SI_FURYSQUALITYOFLIFE_CLOUDREST_BAR_SWAP), GetString(SI_FURYSQUALITYOFLIFE_DISMISS_PETS_AND_COMPANIONS), GetString(SI_FURYSQUALITYOFLIFE_DUNGEON_A_TO_Z), GetString(SI_FURYSQUALITYOFLIFE_GF_BOX), GetString(SI_FURYSQUALITYOFLIFE_GROUP_NAMES), GetString(SI_FURYSQUALITYOFLIFE_GROUP_FRAMES), GetString(SI_FURYSQUALITYOFLIFE_QUEUE_ALERT), GetString(SI_FURYSQUALITYOFLIFE_QUEST_TRACKER_IN_TRIALS), GetString(SI_FURYSQUALITYOFLIFE_STICKERBOOK_QUEUE) },
    { name = GetString(SI_FURYSQUALITYOFLIFE_POPUPS_AND_PROMPTS), GetString(SI_FURYSQUALITYOFLIFE_AUTO_CONFIRM), GetString(SI_FURYSQUALITYOFLIFE_CLOSE_BOOKS), GetString(SI_FURYSQUALITYOFLIFE_FRIENDS_NOTIFICATION), GetString(SI_FURYSQUALITYOFLIFE_GROUP_NOTIFICATIONS), GetString(SI_FURYSQUALITYOFLIFE_MAIL_NOTIFICATIONS), GetString(SI_FURYSQUALITYOFLIFE_SKIP_THE_FIRST_DIALOG), GetString(SI_FURYSQUALITYOFLIFE_TOME_CHALLENGES), GetString(SI_FURYSQUALITYOFLIFE_TRAVEL_TO_GROUP_LEADER), GetString(SI_FURYSQUALITYOFLIFE_WAYSHRINE_CONFIRMATION) },
    { name = GetString(SI_FURYSQUALITYOFLIFE_UPKEEP), GetString(SI_FURYSQUALITYOFLIFE_AUTO_CHARGE_WEAPONS), GetString(SI_FURYSQUALITYOFLIFE_AUTO_REPAIR), GetString(SI_FURYSQUALITYOFLIFE_FOOD), GetString(SI_FURYSQUALITYOFLIFE_REMINDERS) },
    { name = GetString(SI_FURYSQUALITYOFLIFE_WORLD_AND_GAME), GetString(SI_FURYSQUALITYOFLIFE_CHAT_WINDOWS), GetString(SI_FURYSQUALITYOFLIFE_COMPANION_RAPPORT), GetString(SI_FURYSQUALITYOFLIFE_FISHING), GetString(SI_FURYSQUALITYOFLIFE_HIDDEN_GAME_SETTINGS), GetString(SI_FURYSQUALITYOFLIFE_HE_TITLE), GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS), GetString(SI_FURYSQUALITYOFLIFE_LEADS), GetString(SI_FURYSQUALITYOFLIFE_SIDE_PANEL), GetString(SI_FURYSQUALITYOFLIFE_SURVEY_MAPS) },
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
        -- 2026.12.12.13: a name, so the Jump to links can scroll the page to it
        out[#out + 1] = { type = "header", name = group.name, group = true, reference = "FurysQualityOfLife_Group" .. index }
        for _, part in ipairs(parts) do
            if (groupOf[part.name] or #QOL.GROUPS) == index then
                for _, option in ipairs(part) do out[#out + 1] = option end
            end
        end
    end
    if #tail > 0 then   -- 2026.12.08.19: credits moved to the ESOUI page, so nothing is fixed now
        out[#out + 1] = { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_ABOUT), group = true }
        for _, option in ipairs(tail) do out[#out + 1] = option end
    end
    return out
end

-- 2026.12.12.13: the "Jump to" row at the top of this page: one link per group. A click scrolls the
-- page so that group's heading sits at the top. Each group heading gets a "Back to top" link.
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
    label:SetText(GetString(SI_FURYSQUALITYOFLIFE_JUMP_TO))
    label:SetAnchor(TOPLEFT, control, TOPLEFT, 0, 4)
    local x, y, gap = label:GetTextWidth() + 12, 4, 18
    for index, group in ipairs(QOL.GROUPS) do
        local link = TextLink(control, group.name,
            zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_SCROLLS_THIS_PAGE_TO_THE_GROUP), group.name),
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
            header.furyTop = TextLink(header, GetString(SI_FURYSQUALITYOFLIFE_BACK_TO_TOP), GetString(SI_FURYSQUALITYOFLIFE_SCROLLS_THIS_PAGE_BACK_TO_THE),
                function() ZO_Scroll_ResetToTop(panel.container) end)
            header.furyTop:SetFont(QOL.Theme.FONT_SMALL)
            header.furyTop:SetDimensions(header.furyTop:GetLabelControl():GetTextDimensions())
            header.furyTop:SetNormalFontColor(QOL.Theme.SUB:UnpackRGBA())
            header.furyTop:SetAnchor(BOTTOMRIGHT, header, BOTTOMRIGHT, 0, -2)
        end
    end
end

-- One on/off switch bound to a saved field.
-- An Armory style switch is greyed out while an older Fury's Armory Toolset still runs its own copy
local function Moved(option)
    option.disabled = function() return QOL.ArmoryMoved() end
    return option
end

-- 2026.12.22.02: the look switches also rest while Fury's Armory Toolset keeps a look per variation
local function LookRests(option)
    option.disabled = function() return QOL.ArmoryMoved() or QOL.ArmoryLooksElsewhere() end
    return option
end

-- 2026.12.17.01: the trait names for Traits to keep, A-Z in the game's language
local function TraitChoices()
    local names = {}
    for i, key in ipairs(QOL.TraitKeys()) do names[i] = QOL.TraitName(key) end
    return names
end

local function Switch(field, name, tooltip, refresh)
    local function Get() return QOL.SV()[field] end
    local function Set(value)
        QOL.SV()[field] = value
        if refresh then refresh() end
    end
    -- every switch starts turned off (1.0.27: the @name switches too, again)
    local option = { type = "checkbox", name = name, tooltip = tooltip, getFunc = Get, setFunc = Set, default = false }
    QOL.walkSwitches[field] = option   -- 1.0.49: the Start here guide shows some of these by field
    return option
end

-- 2026.12.22.07 (Albert): each feature with a command shows it in its box, so players see it while
-- they set it up. The lines are the same ones /fqol help prints.
local function Cmd(...)
    local lines = {}
    for _, id in ipairs({ ... }) do lines[#lines + 1] = GetString(id) end
    return { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_CMD_TITLE), text = table.concat(lines, "\n") }
end

-- 2026.12.12.01: the side panel's "which banker" (and so on) lists.
function QOL.AssistantSetting(key, title)
    local kind
    for _, k in ipairs(QOL.ASSISTANTS) do
        if k.key == key then kind = k end
    end
    local list = QOL.assistantChoices[kind.key]
    local field = "panel_" .. key
    return { type = "dropdown", name = title,
        tooltip = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_WHICH_ASSISTANT_THE_SIDE_PANEL_SUMMONS), QOL.Lower(title)),
        choices = list.names, choicesValues = list.values,
        reference = "FurysQualityOfLife_Assist_" .. key,
        disabled = function() return #list.values <= 2 end,
        getFunc = function() return QOL.SV()[field] or 0 end,
        setFunc = function(value) QOL.SV()[field] = value; QOL.RefreshSidePanel() end,
        default = 0 }
end

local function GetSound() return QOL.SV().fishSound end
local function SetSound(value) QOL.SV().fishSound = value end

local function GetQueueSound() return QOL.SV().queueSound end
local function SetQueueSound(value) QOL.SV().queueSound = value end

local function GetQuality() return QOL.SV().maxQuality end
local function SetQuality(value) QOL.SV().maxQuality = value end

-- 2026.12.13.01: a screen tick for Select all; these start ticked (the buttons showed on every
-- screen before), so unlike Switch their default is on.
local function ScreenTick(field, name, tooltip)
    return { type = "checkbox", name = name, tooltip = tooltip, default = true,
        getFunc = function() return QOL.SV()[field] ~= false end,
        setFunc = function(value) QOL.SV()[field] = value; QOL.RefreshSelectAll() end }
end

-- 2026.12.13.04: a check for auto refine; these start on (the careful choice), so their default is on.
local function CheckOn(field, name, tooltip)
    return { type = "checkbox", name = name, tooltip = tooltip, default = true,
        disabled = function() return not QOL.SV().autoRefine end,
        getFunc = function() return QOL.SV()[field] ~= false end,
        setFunc = function(value) QOL.SV()[field] = value end }
end

-- 2026.12.13.05: the same for auto deconstruct
local function DeconCheck(field, name, tooltip)
    return { type = "checkbox", name = name, tooltip = tooltip, default = true,
        disabled = function() return not QOL.SV().autoDecon end,
        getFunc = function() return QOL.SV()[field] ~= false end,
        setFunc = function(value) QOL.SV()[field] = value end }
end

-- Quality drop-down entries: "Fine (green)" and so on, one text per colour.
local function QualityChoices(names)
    return { zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_QUALITY_WHITE), names[1]), zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_QUALITY_GREEN), names[2]),
             zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_QUALITY_BLUE), names[3]), zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_QUALITY_PURPLE), names[4]),
             zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_QUALITY_GOLD), names[5]) }
end

-- 2026.12.13.01: best quality for jewelry and glyphs; until set they follow armor and weapons.
local function QualityDrop(name, kind, field, tooltip, names)
    return { type = "dropdown", name = name, tooltip = tooltip,
        choices = QualityChoices(names),
        choicesValues = { 1, 2, 3, 4, 5 },
        getFunc = function() return QOL.BestQuality(kind) end,
        setFunc = function(value) QOL.SV()[field] = value end,
        default = ITEM_FUNCTIONAL_QUALITY_ARCANE }
end

-- 1.0.21: "On" when any of these switches is on, "Off" when none is. Shown beside each box's name
-- on this page and in the settings window's menu.
local function On(...)
    local fields = { ... }
    return function()
        for _, field in ipairs(fields) do
            if QOL.SV()[field] then return true end
        end
        return false
    end
end

-- Every feature sits in its own box that opens and closes. 1.0.17: done by the shared file
-- (LibFury, T.Boxes), which also sorts the boxes A to Z.
local function Boxes(options)
    return QOL.Theme.Boxes(options)
end

-- 2026.12.20.01: the Group finder window's lists kept by right-click (watched places, hidden places,
-- blacklist): a drop-down of the names and a Remove button. The choices table is filled again each
-- time the page opens and after each Remove.
QOL.gfListFills = {}
local function GFList(field, title, tip)
    local choices, chosen = {}, nil
    local ref = "FurysQualityOfLife_GF_" .. field
    local function Fill()
        ZO_ClearNumericallyIndexedTable(choices)
        local sv = QOL.SV()
        if sv[field] then
            for _, name in ipairs(QOL.GroupFinderListChoices(field)) do choices[#choices + 1] = name end
        end
        if #choices == 0 then choices[1] = GetString(SI_FURYSQUALITYOFLIFE_GF_LIST_EMPTY) end
        chosen = choices[1]
        local drop = _G[ref]
        if drop then
            drop:UpdateChoices(choices)
            drop:UpdateValue()
        end
    end
    QOL.gfListFills[#QOL.gfListFills + 1] = Fill
    Fill()
    local list = {}
    list.drop = { type = "dropdown", name = title, tooltip = tip, choices = choices, reference = ref, width = "half",
        disabled = function() return not QOL.SV().gf end,
        getFunc = function() return chosen end,
        setFunc = function(value) chosen = value end }
    list.button = { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_GF_REMOVE), width = "half",
        tooltip = GetString(SI_FURYSQUALITYOFLIFE_GF_REMOVE_TIP),
        disabled = function()
            local sv = QOL.SV()
            return not sv.gf or not sv[field] or not sv[field][chosen]
        end,
        func = function()
            QOL.SV()[field][chosen] = nil
            Fill()
            QOL.GroupFinderResearch()
        end }
    return list
end

-- One tick per group finder category: which ones the window's drop-down and key go through.
local function GFCategoryTicks()
    local out = {}
    for _, c in ipairs(QOL.GroupFinderCategoryChoices()) do
        out[#out + 1] = { type = "checkbox", name = c.name, default = true,
            tooltip = GetString(SI_FURYSQUALITYOFLIFE_GF_CATEGORY_TICK_TIP),
            disabled = function() return not QOL.SV().gf end,
            getFunc = function() return not QOL.SV().gfSkipCat[c.id] end,
            setFunc = function(value) QOL.SV().gfSkipCat[c.id] = (not value) or nil end }
    end
    return out
end

local function GFCheck(field, name, tip, default, refresh)
    return { type = "checkbox", name = name, tooltip = tip, default = default,
        disabled = function() return not QOL.SV().gf end,
        getFunc = function() return QOL.SV()[field] end,
        setFunc = function(value)
            QOL.SV()[field] = value
            if refresh then refresh() end
        end }
end

function QOL.InitSettings()
    local LAM = LibAddonMenu2

    panel = LAM:RegisterAddonPanel("FurysQualityOfLife_Settings", {
        type = "panel",
        name = QOL.title,
        displayName = "|c" .. QOL.Theme.HEX.VIOLET .. QOL.title .. "|r",
        author = "Furyous",
        version = QOL.version,
        registerForRefresh = true,
        registerForDefaults = true,
    })

    -- 2026.12.11.06: the Chat windows lists read your chat tabs again each time this page opens,
    -- so a tab you just made shows without a reload.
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
        if opened ~= panel then return end
        for _, fill in ipairs(QOL.gfListFills) do fill() end
        QOL.FillChatTabChoices()
        QOL.FillAssistantChoices()
        for _, kind in ipairs(QOL.ASSISTANTS) do
            local drop = _G["FurysQualityOfLife_Assist_" .. kind.key]
            if drop then
                drop:UpdateChoices()
                drop:UpdateValue()
                drop:UpdateDisabled()
            end
        end
        for slot = 1, 3 do
            local drop = _G["FurysQualityOfLife_ChatWin" .. slot]   -- made with the page's controls
            if drop then
                drop:UpdateChoices()
                drop:UpdateValue()
            end
        end
    end)

    local names = QOL.QUALITY_NAMES
    local soundNames, soundKeys = {}, {}
    for index, choice in ipairs(QOL.ALERT_SOUNDS) do
        soundKeys[index], soundNames[index] = choice[1], choice[2]
    end
    local stackSoundNames, stackSoundKeys = {}, {}
    for index, choice in ipairs(QOL.STACK_SOUNDS) do
        stackSoundKeys[index], stackSoundNames[index] = choice[1], choice[2]
    end
    QOL.gfListFills = {}
    local gfHidden = GFList("gfHidden", GetString(SI_FURYSQUALITYOFLIFE_GF_HIDDEN_LIST), GetString(SI_FURYSQUALITYOFLIFE_GF_HIDDEN_LIST_TIP))
    local gfWatched = GFList("gfWatchList", GetString(SI_FURYSQUALITYOFLIFE_GF_WATCH_LIST), GetString(SI_FURYSQUALITYOFLIFE_GF_WATCH_LIST_TIP))
    local gfBlack = GFList("gfBlacklist", GetString(SI_FURYSQUALITYOFLIFE_GF_BLACKLIST_LIST), GetString(SI_FURYSQUALITYOFLIFE_GF_BLACKLIST_LIST_TIP))
    local options = {
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_SMALL_COMFORTS_FOR_EVERYDAY_PLAY_FQOL_OPENS) },
        { type = "button", name = GetString(SI_LIBFURY_START_HERE), width = "half",
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_A_SHORT_GUIDE_THROUGH_THE_FIRST),
          func = function() QOL.ShowWalkthrough() end },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_OPEN_THE_MAIN_WINDOW), width = "half",
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_OPENS_QUALITY_OF_LIFE_S_MAIN),
          func = function() QOL.settingsWindow:Show() end },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_MOVE_MY_WINDOWS), width = "half",
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_CLOSES_THE_SETTINGS_AND_SHOWS_EVERY),
          func = function() QOL.StartMoving() end },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_RESET_PLACES), width = "half",
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_PUTS_EVERY_QUALITY_OF_LIFE_WINDOW),
          func = function() QOL.ResetPlaces() end },
        { type = "custom", width = "full", minHeight = 30, createFunc = JumpRow },   -- 2026.12.12.13

        { type = "header", name = GetString(SI_LIBFURY_W_DECONSTRUCT), state = On("selectAll", "autoDecon") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_ADDS_A_SELECT_ALL_BUTTON_NEXT_TO) },
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_SELECT_SELECT_ALL_ON_THE),   -- 2026.12.22.07: the command, seen while setting up
        Switch("selectAll", GetString(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_BUTTONS),
            GetString(SI_FURYSQUALITYOFLIFE_SHOWS_THE_SELECT_ALL_BUTTON_AND), QOL.RefreshSelectAll),
        Switch("keepFilled", GetString(SI_FURYSQUALITYOFLIFE_KEEP_THE_SLOT_FILLED),
            GetString(SI_FURYSQUALITYOFLIFE_AFTER_YOU_CLICK_SELECT_ALL_EACH)),

        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_SHOW_THE_BUTTONS_AT),
          text = GetString(SI_FURYSQUALITYOFLIFE_UNTICK_A_SCREEN_TO_HIDE_SELECT) },
        ScreenTick("atBlacksmith", GetString(SI_TRADESKILLTYPE1), GetString(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_ON)),
        ScreenTick("atClothier", GetString(SI_TRADESKILLTYPE2), GetString(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_ON_2)),
        ScreenTick("atWoodworking", GetString(SI_TRADESKILLTYPE6), GetString(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_ON_3)),
        ScreenTick("atJewelry", GetString(SI_FURYSQUALITYOFLIFE_JEWELRY_2), GetString(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_ON_4)),
        ScreenTick("atEnchanting", GetString(SI_TRADESKILLTYPE3), GetString(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_ON_5)),
        ScreenTick("atAssistant", GetString(SI_FURYSQUALITYOFLIFE_DECONSTRUCTION_ASSISTANT), GetString(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_ON_6)),
        Switch("listSelected", GetString(SI_FURYSQUALITYOFLIFE_LIST_WHAT_WAS_SELECTED_IN_CHAT),
            GetString(SI_FURYSQUALITYOFLIFE_AFTER_SELECT_ALL_CHAT_LINES_WITH)),

        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_WHAT_SELECT_ALL_MAY_PICK_UP),
          text = GetString(SI_FURYSQUALITYOFLIFE_PLAIN_GEAR_AND_GLYPHS_ARE_ALWAYS_PICKED) },
        Switch("takeSets", GetString(SI_FURYSQUALITYOFLIFE_SET_ITEMS_2),
            GetString(SI_FURYSQUALITYOFLIFE_OFF_GEAR_THAT_BELONGS_TO_AN)),
        Switch("takeUncollected", GetString(SI_FURYSQUALITYOFLIFE_SET_PIECES_YOU_HAVE_NOT_COLLECTED_2),
            GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_SET_ITEMS_IS)),
        Switch("takeResearch", GetString(SI_FURYSQUALITYOFLIFE_GEAR_WITH_A_TRAIT_YOU_CAN_2),
            GetString(SI_FURYSQUALITYOFLIFE_OFF_GEAR_WHOSE_TRAIT_THIS_CHARACTER)),
        Switch("takeCrafted", GetString(SI_FURYSQUALITYOFLIFE_CRAFTED_GEAR_2),
            GetString(SI_FURYSQUALITYOFLIFE_OFF_GEAR_MADE_BY_A_PLAYER)),
        Switch("takeArmory", GetString(SI_FURYSQUALITYOFLIFE_GEAR_IN_AN_ARMORY_BUILD_2),
            GetString(SI_FURYSQUALITYOFLIFE_OFF_GEAR_SAVED_IN_ONE_OF)),

        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_ALSO_LEAVE_OUT),
          text = GetString(SI_FURYSQUALITYOFLIFE_EACH_SWITCH_KEEPS_ONE_MORE_KIND) },
        Switch("skipTradeable", GetString(SI_FURYSQUALITYOFLIFE_GEAR_YOU_CAN_STILL_TRADE_WITH_2),
            GetString(SI_FURYSQUALITYOFLIFE_ON_BIND_ON_PICKUP_GEAR_THAT)),
        Switch("skipBound", GetString(SI_FURYSQUALITYOFLIFE_BOUND_GEAR_2),
            GetString(SI_FURYSQUALITYOFLIFE_ON_GEAR_BOUND_TO_YOU_PICKED)),
        Switch("skipRetraited", GetString(SI_FURYSQUALITYOFLIFE_RETRAITED_GEAR_2),
            GetString(SI_FURYSQUALITYOFLIFE_ON_GEAR_WHOSE_TRAIT_WAS_CHANGED)),
        Switch("skipReconstructed", GetString(SI_FURYSQUALITYOFLIFE_RECONSTRUCTED_GEAR_2),
            GetString(SI_FURYSQUALITYOFLIFE_ON_GEAR_MADE_AT_A_RECONSTRUCTION)),
        -- 2026.12.17.01: Traits to keep (took over the Intricate gear and Ornate gear switches)
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_TRAITS_TO_KEEP), multiSelect = true,
          multiSelectTextFormatter = GetString(SI_FURYSQUALITYOFLIFE_TEXT), multiSelectNoSelectionText = GetString(SI_FURYSQUALITYOFLIFE_NONE),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_TICK_EVERY_TRAIT_YOU_WANT_TO),
          choices = TraitChoices(), choicesValues = QOL.TraitKeys(),
          getFunc = function()
              local picked = {}
              for _, key in ipairs(QOL.TraitKeys()) do
                  if QOL.SV().keepTraits and QOL.SV().keepTraits[key] then picked[#picked + 1] = key end
              end
              return picked
          end,
          setFunc = function(picked)
              local keep = {}
              for _, key in ipairs(picked or {}) do keep[key] = true end
              QOL.SV().keepTraits = keep
          end,
          default = {} },

        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_BEST_QUALITY_TO_PICK_UP),
          text = GetString(SI_FURYSQUALITYOFLIFE_ANYTHING_BETTER_IS_LEFT_OUT_JEWELRY) },
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_ARMOR_AND_WEAPONS_2),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_ARMOR_AND_WEAPONS_BETTER_THAN_THIS),
          choices = QualityChoices(names),
          choicesValues = { 1, 2, 3, 4, 5 },
          getFunc = GetQuality, setFunc = SetQuality,
          default = ITEM_FUNCTIONAL_QUALITY_ARCANE },
        QualityDrop(GetString(SI_FURYSQUALITYOFLIFE_JEWELRY_2), "jewelry", "maxQualityJewelry",
            GetString(SI_FURYSQUALITYOFLIFE_RINGS_AND_NECKLACES_BETTER_THAN_THIS), names),
        QualityDrop(GetString(SI_FURYSQUALITYOFLIFE_GLYPHS_2), "glyph", "maxQualityGlyphs",
            GetString(SI_FURYSQUALITYOFLIFE_GLYPHS_BETTER_THAN_THIS_ARE_LEFT), names),

        -- 2026.12.13.05: auto deconstruct
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT),
          text = GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOU_OPEN_A_DECONSTRUCT_SCREEN_TICKED) },
        Switch("autoDecon", GetString(SI_FURYSQUALITYOFLIFE_DECONSTRUCT_BY_ITSELF_WHEN_I_OPEN),
            GetString(SI_FURYSQUALITYOFLIFE_DECONSTRUCTS_AT_A_STATION_ENCHANTING_TABLE), QOL.RefreshAutoDecon),
        DeconCheck("deconAsk", GetString(SI_FURYSQUALITYOFLIFE_ASK_ME_FIRST_WITH_A_POP),
            GetString(SI_FURYSQUALITYOFLIFE_A_POP_UP_LISTS_EVERY_ITEM)),
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_BEST_QUALITY_FOR_AUTO),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_LEAVES_OUT_ANYTHING_BETTER),
          choices = QualityChoices(names),
          choicesValues = { 1, 2, 3, 4, 5 },
          disabled = function() return not QOL.SV().autoDecon end,
          getFunc = function() return QOL.SV().autoDeconQuality or ITEM_FUNCTIONAL_QUALITY_MAGIC end,
          setFunc = function(value) QOL.SV().autoDeconQuality = value end,
          default = ITEM_FUNCTIONAL_QUALITY_MAGIC },
        DeconCheck("deconSkipCrafted", GetString(SI_FURYSQUALITYOFLIFE_LEAVE_OUT_GEAR_CRAFTED_BY_A),
            GetString(SI_FURYSQUALITYOFLIFE_CRAFTED_GEAR_IS_NEVER_AUTO_DECONSTRUCTED)),
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_ALSO_DECONSTRUCT_FROM_MY_BANK), default = false,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_OFF_ONLY_YOUR_BAG_ON_ITEMS),
          disabled = function() return not QOL.SV().autoDecon end,
          getFunc = function() return QOL.SV().deconBank end,
          setFunc = function(value) QOL.SV().deconBank = value end },
        DeconCheck("deconNeedMeticulous", GetString(SI_FURYSQUALITYOFLIFE_ONLY_WITH_METICULOUS_DISASSEMBLY_MAXED),
            GetString(SI_FURYSQUALITYOFLIFE_WAITS_UNLESS_METICULOUS_DISASSEMBLY_CHAMPION_CRA)),
        DeconCheck("deconNeedExtraction", GetString(SI_FURYSQUALITYOFLIFE_ONLY_WITH_THE_EXTRACTION_PASSIVE_MAXED),
            GetString(SI_FURYSQUALITYOFLIFE_WAITS_UNLESS_THAT_CRAFT_S_EXTRACTION)),
        DeconCheck("deconNeedRoom", GetString(SI_FURYSQUALITYOFLIFE_ONLY_WHEN_MY_BAG_HAS_ROOM),
            GetString(SI_FURYSQUALITYOFLIFE_WAITS_WHEN_YOUR_BAG_HAS_FEWER)),
        QOL.Theme.ChatLines("decon", GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_S_LINES_ONE_PER)),

        -- 2026.12.13.03: Refine all has its own box (it got lost among the deconstruct settings)
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_REFINE_ALL), state = On("refineAll", "autoRefine") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_ADDS_A_REFINE_ALL_BUTTON_ON_THE) },
        Switch("refineAll", GetString(SI_FURYSQUALITYOFLIFE_REFINE_ALL_AND_SELECT_NONE_BUTTONS),
            GetString(SI_FURYSQUALITYOFLIFE_SHOWS_THE_REFINE_ALL_BUTTON_AND), QOL.RefreshSelectAll),

        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_AUTO_REFINE),
          text = GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOU_OPEN_A_BLACKSMITHING_CLOTHING_WOODWORKING) },
        Switch("autoRefine", GetString(SI_FURYSQUALITYOFLIFE_REFINE_BY_ITSELF_WHEN_I_OPEN),
            GetString(SI_FURYSQUALITYOFLIFE_REFINES_THE_RAW_MATERIALS_IN_YOUR), QOL.RefreshAutoRefine),
        CheckOn("refineNeedMeticulous", GetString(SI_FURYSQUALITYOFLIFE_ONLY_WITH_METICULOUS_DISASSEMBLY_MAXED),
            GetString(SI_FURYSQUALITYOFLIFE_WAITS_UNLESS_METICULOUS_DISASSEMBLY_CHAMPION_CRA)),
        CheckOn("refineNeedExtraction", GetString(SI_FURYSQUALITYOFLIFE_ONLY_WITH_THE_EXTRACTION_PASSIVE_MAXED),
            GetString(SI_FURYSQUALITYOFLIFE_WAITS_UNLESS_THAT_CRAFT_S_EXTRACTION_2)),
        CheckOn("refineNeedRoom", GetString(SI_FURYSQUALITYOFLIFE_ONLY_WHEN_MY_BAG_HAS_ROOM),
            GetString(SI_FURYSQUALITYOFLIFE_WAITS_WHEN_YOUR_BAG_HAS_FEWER_2)),
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_LEAVE_OUT_JEWELRY_GRAINS), default = false,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_TERNE_IRIDIUM_ZIRCON_AND_CHROMIUM_GRAINS),
          disabled = function() return not QOL.SV().autoRefine end,
          getFunc = function() return QOL.SV().refineSkipGrains end,
          setFunc = function(value) QOL.SV().refineSkipGrains = value end },
        QOL.Theme.ChatLines("refine", GetString(SI_FURYSQUALITYOFLIFE_AUTO_REFINE_S_LINES_ONE_PER)),

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_FISHING), state = On("fishAlert", "fishBait", "fishBagWarn", "fishRare", "filletButton", "autoFillet") },
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_FILLET_FILLET_EVERY_FISH_IN),   -- 2026.12.22.07: the command, seen while setting up
        Switch("fishAlert", GetString(SI_FURYSQUALITYOFLIFE_BITE_ALERT),
            GetString(SI_FURYSQUALITYOFLIFE_PLAYS_A_SOUND_AND_FLASHES_FISH_2), QOL.RefreshFishing),
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_BITE_ALERT_SOUND),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_THE_SOUND_THE_BITE_ALERT_PLAYS),
          choices = soundNames, choicesValues = soundKeys,
          getFunc = GetSound, setFunc = SetSound,
          default = "DUEL_START" },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_TRY_THE_ALERT),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_PLAYS_THE_SOUND_AND_SHOWS_THE),
          func = QOL.FishAlert },
        Switch("fishBait", GetString(SI_FURYSQUALITYOFLIFE_CHOOSE_THE_RIGHT_BAIT),
            GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOU_LOOK_AT_A_FISHING_2), QOL.RefreshFishing),
        Switch("fishBagWarn", GetString(SI_FURYSQUALITYOFLIFE_BAG_NEARLY_FULL_WARNING),
            GetString(SI_FURYSQUALITYOFLIFE_WHEN_A_FISH_BITES_AND_YOUR), QOL.RefreshFishing),
        Switch("fishRare", GetString(SI_FURYSQUALITYOFLIFE_RARE_FISH_CALLOUT),
            GetString(SI_FURYSQUALITYOFLIFE_WHEN_A_RARE_FISH_THE_KIND), QOL.RefreshFishing),
        Switch("filletButton", GetString(SI_FURYSQUALITYOFLIFE_FILLET_ALL_BUTTON),
            GetString(SI_FURYSQUALITYOFLIFE_SHOWS_FILLET_ALL_UNDER_YOUR_WEAPONS), QOL.RefreshOpenAllButtons),
        Switch("autoFillet", GetString(SI_FURYSQUALITYOFLIFE_AUTO_FILLET),
            GetString(SI_FURYSQUALITYOFLIFE_FILLETS_EACH_FISH_AS_IT_LANDS), QOL.RefreshAutoFillet),
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_FILLET_ALL_2),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_FILLETS_EVERY_FISH_IN_YOUR_BAG),
          func = function() QOL.FilletAll() end },
        QOL.Theme.ChatLines("fishing"),

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_QUEUE_ALERT), state = On("queueAlert", "queueAccept") },
        Switch("queueAlert", GetString(SI_FURYSQUALITYOFLIFE_ALERT_WHEN_A_QUEUE_IS_READY),
            GetString(SI_FURYSQUALITYOFLIFE_PLAYS_A_SOUND_AND_FLASHES_YOUR), QOL.RefreshQueueAlert),
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_QUEUE_ALERT_SOUND),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_THE_SOUND_THE_QUEUE_ALERT_PLAYS),
          choices = soundNames, choicesValues = soundKeys,
          getFunc = GetQueueSound, setFunc = SetQueueSound,
          default = "DUEL_START" },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_TRY_THE_QUEUE_ALERT),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_PLAYS_THE_SOUND_AND_SHOWS_THE_2),
          func = QOL.QueueAlert },
        Switch("queueAccept", GetString(SI_FURYSQUALITYOFLIFE_ACCEPT_THE_READY_CHECK_FOR_ME),
            GetString(SI_FURYSQUALITYOFLIFE_WHEN_THE_DUNGEON_FINDER_A_BATTLEGROUND_2), QOL.RefreshQueueAccept),
        { type = "slider", name = GetString(SI_FURYSQUALITYOFLIFE_WAIT_BEFORE_ACCEPTING),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_HOW_MANY_SECONDS_TO_WAIT_BEFORE),
          min = 0, max = 10, step = 1,
          getFunc = function() return QOL.SV().queueAcceptDelay end,
          setFunc = function(value) QOL.SV().queueAcceptDelay = value end,
          disabled = function() return not QOL.SV().queueAccept end,
          default = 3 },
        QOL.Theme.ChatLines("queue"),

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_ARMOR_LOCK), state = On("lockButtons") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_PUTS_THE_GAMES_OWN_LOCK_ON_EVERY) },
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_LOCK_LOCK_EVERYTHING_YOU_ARE, SI_FURYSQUALITYOFLIFE_FQOL_UNLOCK_UNLOCK_EVERYTHING_YOU_ARE),   -- 2026.12.22.07: the command, seen while setting up
        Switch("lockButtons", GetString(SI_FURYSQUALITYOFLIFE_BUTTONS_ON_THE_INVENTORY_SCREEN),
            GetString(SI_FURYSQUALITYOFLIFE_SHOWS_LOCK_WORN_GEAR_AND_UNLOCK), QOL.RefreshLockButtons),
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_LOCK_WHAT_I_M_WEARING), width = "half",
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_LOCKS_EVERY_ITEM_THIS_CHARACTER_HAS),
          func = QOL.LockWorn },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_UNLOCK_WHAT_I_M_WEARING), width = "half",
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_TAKES_THE_LOCK_OFF_EVERY_ITEM),
          func = QOL.UnlockWorn },

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_DUNGEON_A_TO_Z), state = On("dungeonSort", "dungeonDlcGold", "dungeonDaily") },
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_PLEDGES_TODAY_S_AND_TOMORROW),   -- 2026.12.22.07: the command, seen while setting up
        Switch("dungeonSort", GetString(SI_FURYSQUALITYOFLIFE_DUNGEONS_IN_A_TO_Z_ORDER),
            GetString(SI_FURYSQUALITYOFLIFE_PUTS_THE_NORMAL_AND_VETERAN_DUNGEON_2), QOL.RefreshDungeons),
        Switch("dungeonDlcGold", GetString(SI_FURYSQUALITYOFLIFE_DLC_DUNGEONS_IN_GOLD),
            GetString(SI_FURYSQUALITYOFLIFE_SHOWS_DUNGEONS_THAT_COME_WITH_A), QOL.RefreshDungeons),
        Switch("dungeonDaily", GetString(SI_FURYSQUALITYOFLIFE_MARK_TODAY_S_PLEDGES),
            GetString(SI_FURYSQUALITYOFLIFE_ADDS_DAILY_AFTER_TODAY_S_THREE), QOL.RefreshDungeons),

        -- 2026.12.08.11: idea from Dungeon Queue 4 Stickerbook (Stickerbook.lua)
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_STICKERBOOK_QUEUE), state = On("stickerQueue") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_A_STICKERBOOK_QUEUE_DROP_DOWN_BESIDE_THE) },
        Switch("stickerQueue", GetString(SI_FURYSQUALITYOFLIFE_STICKERBOOK_QUEUE_DROP_DOWN),
            GetString(SI_FURYSQUALITYOFLIFE_SHOWS_THE_STICKERBOOK_QUEUE_DROP_DOWN), QOL.RefreshStickerbook),
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_OTHER_ADDONS), text = GetString(SI_FURYSQUALITYOFLIFE_IF_ANOTHER_ADDON_OF_YOURS_TICKS) },

        -- 2026.12.08.11: idea from AdvancedLockWeaponSwap (CloudrestSwap.lua)
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_CLOUDREST_BAR_SWAP), state = On("cloudrestSwap") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_IN_CLOUDREST_VOLTAIC_OVERLOAD_HURTS_YOU_EACH) },
        Switch("cloudrestSwap", GetString(SI_FURYSQUALITYOFLIFE_LOCK_THE_BAR_SWAP_AFTER_ONE),
            GetString(SI_FURYSQUALITYOFLIFE_INSIDE_CLOUDREST_ONLY_AFTER_YOUR_FIRST), QOL.RefreshCloudrestSwap),
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_OTHER_ADDONS), text = GetString(SI_FURYSQUALITYOFLIFE_IF_ANOTHER_ADDON_OF_YOURS_LOCKS) },

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_COMBAT_LOG), state = On("logDungeons", "logTrials", "logArenas", "logEndless", "logHouses", "logBGs", "logCyrodiil", "logIC", "logMarker") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_THE_GAMES_OWN_COMBAT_LOG_ENCOUNTERLOG_WRITES) },
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_LOG_TURN_THE_COMBAT_LOG),   -- 2026.12.22.07: the command, seen while setting up
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_WHEN_IT_LOGS), sub = true },
        Switch("logDungeons", GetString(SI_FURYSQUALITYOFLIFE_LOG_IN_GROUP_DUNGEONS), GetString(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN), QOL.RefreshCombatLog),
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_DUNGEONS_NORMAL_OR_VETERAN),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_THE_SWITCH_ABOVE),
          choices = { GetString(SI_FURYSQUALITYOFLIFE_NORMAL_AND_VETERAN), GetString(SI_FURYSQUALITYOFLIFE_VETERAN_ONLY), GetString(SI_FURYSQUALITYOFLIFE_NORMAL_ONLY) }, choicesValues = { "both", "vet", "normal" },
          getFunc = function() return QOL.SV().logDungeonsMode end,
          setFunc = function(value) QOL.SV().logDungeonsMode = value end,
          default = "both" },
        Switch("logTrials", GetString(SI_FURYSQUALITYOFLIFE_LOG_IN_TRIALS), GetString(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_2), QOL.RefreshCombatLog),
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_TRIALS_NORMAL_OR_VETERAN),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_THE_SWITCH_ABOVE),
          choices = { GetString(SI_FURYSQUALITYOFLIFE_NORMAL_AND_VETERAN), GetString(SI_FURYSQUALITYOFLIFE_VETERAN_ONLY), GetString(SI_FURYSQUALITYOFLIFE_NORMAL_ONLY) }, choicesValues = { "both", "vet", "normal" },
          getFunc = function() return QOL.SV().logTrialsMode end,
          setFunc = function(value) QOL.SV().logTrialsMode = value end,
          default = "both" },
        Switch("logArenas", GetString(SI_FURYSQUALITYOFLIFE_LOG_IN_ARENAS), GetString(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_3), QOL.RefreshCombatLog),
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_ARENAS_NORMAL_OR_VETERAN),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_THE_SWITCH_ABOVE),
          choices = { GetString(SI_FURYSQUALITYOFLIFE_NORMAL_AND_VETERAN), GetString(SI_FURYSQUALITYOFLIFE_VETERAN_ONLY), GetString(SI_FURYSQUALITYOFLIFE_NORMAL_ONLY) }, choicesValues = { "both", "vet", "normal" },
          getFunc = function() return QOL.SV().logArenasMode end,
          setFunc = function(value) QOL.SV().logArenasMode = value end,
          default = "both" },
        Switch("logEndless", GetString(SI_FURYSQUALITYOFLIFE_LOG_IN_THE_ENDLESS_ARCHIVE), GetString(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_4), QOL.RefreshCombatLog),
        Switch("logHouses", GetString(SI_FURYSQUALITYOFLIFE_LOG_IN_HOUSES), GetString(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_5), QOL.RefreshCombatLog),
        Switch("logBGs", GetString(SI_FURYSQUALITYOFLIFE_LOG_IN_BATTLEGROUNDS), GetString(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_6), QOL.RefreshCombatLog),
        Switch("logCyrodiil", GetString(SI_FURYSQUALITYOFLIFE_LOG_IN_CYRODIIL), GetString(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_7), QOL.RefreshCombatLog),
        Switch("logIC", GetString(SI_FURYSQUALITYOFLIFE_LOG_IN_IMPERIAL_CITY), GetString(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_8), QOL.RefreshCombatLog),
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOU_ARRIVE),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_AUTOMATICALLY_THE_LOG_TURNS_ON_BY),
          choices = { GetString(SI_FURYSQUALITYOFLIFE_AUTOMATICALLY), GetString(SI_FURYSQUALITYOFLIFE_ASK_EACH_TIME) }, choicesValues = { "auto", "ask" },
          getFunc = function() return QOL.SV().logAsk and "ask" or "auto" end,
          setFunc = function(value) QOL.SV().logAsk = value == "ask" end,
          default = "auto" },
        { type = "header", name = GetString(SI_LIBFURY_W_LOOK), sub = true },
        Switch("logMarker", GetString(SI_FURYSQUALITYOFLIFE_LOG_MARKER_ON_SCREEN), GetString(SI_FURYSQUALITYOFLIFE_SHOWS_A_SMALL_LOG_MARKER_ON), QOL.RefreshCombatLog),
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_BY_HAND), sub = true },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_APPEAR_ANONYMOUS_IN_COMBAT_LOGS),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_THE_GAME_S_OWN_SETTING_SETTINGS),
          getFunc = QOL.GetLogAnonymous, setFunc = QOL.SetLogAnonymous },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_COMBAT_LOG_ON_OFF),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_OR),
          func = QOL.ToggleCombatLog },

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_GROUP_NAMES), state = On("groupNames", "boardNames", "emperorNames") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_SHOWS_NAMES_INSTEAD_OF_CHARACTER_NAMES_2) },
        Switch("groupNames", GetString(SI_FURYSQUALITYOFLIFE_NAMES_IN_THE_GROUP_WINDOW), GetString(SI_FURYSQUALITYOFLIFE_THE_GROUP_WINDOW_GROUP_MENU_SHOWS), QOL.RefreshGroupNames),
        Switch("boardNames", GetString(SI_FURYSQUALITYOFLIFE_NAMES_IN_THE_LEADERBOARDS), GetString(SI_FURYSQUALITYOFLIFE_THE_LEADERBOARDS_TRIALS_ARENAS_ENDLESS_ARCHIVE), QOL.RefreshGroupNames),
        Switch("emperorNames", GetString(SI_FURYSQUALITYOFLIFE_NAMES_IN_THE_EMPEROR_LIST), GetString(SI_FURYSQUALITYOFLIFE_THE_ALLIANCE_WAR_EMPEROR_LIST_SHOWS), QOL.RefreshGroupNames),

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_CHEST_AND_HEAVY_SACK), state = On("chestCallout", "sackCallout") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_ADDONS_CAN_T_SEND_CHAT_BY_2) },
        Switch("chestCallout", GetString(SI_FURYSQUALITYOFLIFE_CHEST_CALLOUT),
            GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOU_FINISH_PICKING_A_CHEST), QOL.RefreshCallouts),
        Switch("chestOverland", GetString(SI_FURYSQUALITYOFLIFE_CHESTS_OUTSIDE_DUNGEONS_TOO),
            GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_CHEST_CALLOUT_IS)),
        { type = "editbox", name = GetString(SI_FURYSQUALITYOFLIFE_CHEST_TEXT),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_WHAT_THE_CHEST_CALLOUT_PUTS_IN),
          getFunc = function() return QOL.SV().chestText end,
          setFunc = function(value) QOL.SV().chestText = value end,
          default = "Chest found (%s)" },
        Switch("sackCallout", GetString(SI_FURYSQUALITYOFLIFE_HEAVY_SACK_CALLOUT),
            GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOU_LOOT_A_HEAVY_SACK), QOL.RefreshCallouts),
        { type = "editbox", name = GetString(SI_FURYSQUALITYOFLIFE_HEAVY_SACK_TEXT),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_WHAT_THE_HEAVY_SACK_CALLOUT_PUTS),
          getFunc = function() return QOL.SV().sackText end,
          setFunc = function(value) QOL.SV().sackText = value end,
          default = "Heavy sack here" },

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_WHO_PULLED), state = On("pullCallout") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_IN_GROUP_DUNGEONS_TRIALS_AND_ARENAS_WHEN) },
        Switch("pullCallout", GetString(SI_FURYSQUALITYOFLIFE_WHO_PULLED),
            GetString(SI_FURYSQUALITYOFLIFE_WHEN_A_FIGHT_STARTS_ONE_LINE), QOL.RefreshWhoPulled),
        Switch("pullSkipTank", GetString(SI_FURYSQUALITYOFLIFE_SKIP_IT_WHEN_A_TANK_PULLED),
            GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_WHO_PULLED_IS)),
        Switch("pullBossOnly", GetString(SI_FURYSQUALITYOFLIFE_ONLY_BOSS_FIGHTS),
            GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_WHO_PULLED_IS_2)),
        Switch("pullHideUnknown", GetString(SI_FURYSQUALITYOFLIFE_HIDE_COULDN_T_TELL),
            GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_WHO_PULLED_IS_3)),
        Switch("pullFlash", GetString(SI_FURYSQUALITYOFLIFE_FLASH_IT_ON_SCREEN),
            GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_WHO_PULLED_IS_4)),
        Switch("pullShare", GetString(SI_FURYSQUALITYOFLIFE_PUT_IT_IN_THE_GROUP_CHAT),
            GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_WHO_PULLED_IS_5)),
        QOL.Theme.ChatLines("whopulled"),

        -- 2026.12.19.11: Run summary (RunSummary.lua), Albert's ask 2026-12-20
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_RUN_SUMMARY), state = On("runSummary") },
        { type = "description", text = GetString(SI_FURYSQUALITYOFLIFE_RUN_DESC) },
        Cmd(SI_FURYSQUALITYOFLIFE_RUN_HELP),   -- 2026.12.22.07: the command, seen while setting up
        Switch("runSummary", GetString(SI_FURYSQUALITYOFLIFE_RUN_SWITCH), GetString(SI_FURYSQUALITYOFLIFE_RUN_SWITCH_TIP), QOL.RefreshRunSummary),
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_RUN_SHOW), tooltip = GetString(SI_FURYSQUALITYOFLIFE_RUN_SHOW_TIP),
          choices = { GetString(SI_FURYSQUALITYOFLIFE_RUN_SHOW_END), GetString(SI_FURYSQUALITYOFLIFE_RUN_SHOW_OPEN) },
          choicesValues = { "end", "open" },
          disabled = function() return not QOL.SV().runSummary end,
          getFunc = function() return QOL.SV().runShow end,
          setFunc = function(value) QOL.SV().runShow = value end,
          default = "end" },
        { type = "slider", name = GetString(SI_FURYSQUALITYOFLIFE_RUN_KEEP), tooltip = GetString(SI_FURYSQUALITYOFLIFE_RUN_KEEP_TIP),
          min = 1, max = 20, step = 1,
          disabled = function() return not QOL.SV().runSummary end,
          getFunc = function() return QOL.SV().runKeep end,
          setFunc = function(value) QOL.SV().runKeep = value; QOL.TrimRuns() end,
          default = 10 },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_RUN_OPEN_NOW), tooltip = GetString(SI_FURYSQUALITYOFLIFE_RUN_OPEN_TIP),
          disabled = function() return not QOL.SV().runSummary end,
          func = function() QOL.ToggleRunSummary() end },

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_SKILL_BARS), state = On("barWidget") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_OUR_OWN_ACTION_BAR_IN_TWO_ROWS) },
        Switch("barWidget", GetString(SI_FURYSQUALITYOFLIFE_SKILL_BARS), GetString(SI_FURYSQUALITYOFLIFE_SHOWS_OUR_TWO_ROW_ACTION_BAR), QOL.RefreshActionBars),
        Switch("barHideGame", GetString(SI_FURYSQUALITYOFLIFE_HIDE_THE_GAME_S_ACTION_BAR),
            GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_SKILL_BARS_IS), QOL.RefreshActionBars),
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_WHAT_IT_SHOWS), sub = true },
        Switch("barQuickslot", GetString(SI_HOTBARCATEGORY10), GetString(SI_FURYSQUALITYOFLIFE_SHOWS_YOUR_QUICKSLOT_ON_THE_LEFT), QOL.RefreshActionBars),
        Switch("barKeys", GetString(SI_FURYSQUALITYOFLIFE_KEY_LABELS), GetString(SI_FURYSQUALITYOFLIFE_SHOWS_YOUR_KEYS_UNDER_THE_BOTTOM), QOL.RefreshActionBars),
        Switch("barUltPoints", GetString(SI_FURYSQUALITYOFLIFE_ULTIMATE_POINTS), GetString(SI_FURYSQUALITYOFLIFE_SHOWS_YOUR_ULTIMATE_POINTS_ONCE_TO), QOL.RefreshActionBars),
        Switch("barUltCost", GetString(SI_FURYSQUALITYOFLIFE_POINTS_AND_COST), GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_ULTIMATE_POINTS_IS), QOL.RefreshActionBars),
        Switch("barStyles", GetString(SI_FURYSQUALITYOFLIFE_SKILL_STYLES_2), GetString(SI_FURYSQUALITYOFLIFE_SHOWS_THE_ICON_OF_THE_SKILL), QOL.RefreshActionBars),
        Switch("barToggles", GetString(SI_FURYSQUALITYOFLIFE_MARK_TOGGLES_THAT_ARE_ON), GetString(SI_FURYSQUALITYOFLIFE_A_SKILL_YOU_TOGGLE_ON_AND), QOL.RefreshActionBars),
        Switch("barUltLoop", GetString(SI_FURYSQUALITYOFLIFE_ANIMATE_A_READY_ULTIMATE), GetString(SI_FURYSQUALITYOFLIFE_A_READY_ULTIMATE_KEEPS_ITS_GREEN), QOL.RefreshActionBars),
        { type = "header", name = GetString(SI_LIBFURY_W_LOOK), sub = true },
        { type = "slider", name = GetString(SI_FURYSQUALITYOFLIFE_ACTION_BAR_SIZE), tooltip = GetString(SI_FURYSQUALITYOFLIFE_HOW_BIG_OUR_ACTION_BAR_IS),
          min = 50, max = 200, step = 5,
          getFunc = function() return QOL.SV().barScale end,
          setFunc = function(value) QOL.SV().barScale = value; QOL.RefreshActionBars() end,
          default = 100 },
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_TIMER_LOOK),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_HOW_THE_TIME_LEFT_SHOWS_ON),
          choices = { GetString(SI_FURYSQUALITYOFLIFE_CURRENT), GetString(SI_FURYSQUALITYOFLIFE_BRIGHT), GetString(SI_FURYSQUALITYOFLIFE_BIG), GetString(SI_FURYSQUALITYOFLIFE_SMALL_CORNER) },
          choicesValues = { "current", "bright", "big", "corner" },
          getFunc = function() return QOL.SV().barTimerLook or "current" end,
          setFunc = function(value) QOL.SV().barTimerLook = value; QOL.RefreshActionBars() end,
          default = "current" },

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_GROUP_FRAMES), state = On("groupFrames", "groupCompanions") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_OUR_OWN_GROUP_FRAMES_TANKS_FIRST) },
        Switch("groupFrames", GetString(SI_FURYSQUALITYOFLIFE_GROUP_FRAMES), GetString(SI_FURYSQUALITYOFLIFE_SHOWS_OUR_GROUP_FRAMES_ON_THE), QOL.RefreshGroupFrames),
        Switch("groupHideGame", GetString(SI_FURYSQUALITYOFLIFE_HIDE_THE_GAME_S_GROUP_FRAMES_2),
            GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_GROUP_FRAMES_IS), QOL.RefreshGroupFrames),
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_WHAT_IT_SHOWS), sub = true },
        Switch("groupAlways", GetString(SI_FURYSQUALITYOFLIFE_SHOW_WHEN_NOT_IN_A_GROUP), GetString(SI_FURYSQUALITYOFLIFE_KEEPS_THE_GROUP_FRAMES_ON_SCREEN), QOL.RefreshGroupFrames),
        Switch("groupFade", GetString(SI_FURYSQUALITYOFLIFE_FADE_MEMBERS_OUT_OF_RANGE), GetString(SI_FURYSQUALITYOFLIFE_A_MEMBER_OUT_OF_SUPPORT_RANGE), QOL.RefreshGroupFrames),
        Switch("groupDeathSound", GetString(SI_FURYSQUALITYOFLIFE_DEATH_SOUND), GetString(SI_FURYSQUALITYOFLIFE_PLAYS_A_SOUND_WHEN_A_GROUP), QOL.RefreshGroupFrames),

        -- 2026.12.22.02: Group companions is part of this box (it was a box of its own)
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_GROUP_COMPANIONS), sub = true },
        Switch("groupCompanions", GetString(SI_FURYSQUALITYOFLIFE_GROUP_COMPANIONS),
            GetString(SI_FURYSQUALITYOFLIFE_SHOWS_EVERY_COMPANION_IN_YOUR_GROUP), QOL.RefreshGroupFrames),
        Switch("companionHideGame", GetString(SI_FURYSQUALITYOFLIFE_HIDE_THE_GAME_S_COMPANION_FRAME_2),
            GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_GROUP_COMPANIONS_IS), QOL.RefreshGroupFrames),

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_RESOURCE_BARS), state = On("resBars") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_YOUR_OWN_FRAME_CLASS_ICON_NAME_2) },
        Switch("resBars", GetString(SI_FURYSQUALITYOFLIFE_RESOURCE_BARS), GetString(SI_FURYSQUALITYOFLIFE_SHOWS_OUR_RESOURCE_BARS_ON_THE), QOL.RefreshResourceBars),
        Switch("resHideGame", GetString(SI_FURYSQUALITYOFLIFE_HIDE_THE_GAME_S_RESOURCE_BARS_2),
            GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_RESOURCE_BARS_IS), QOL.RefreshResourceBars),

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_SIDE_PANEL), state = On("panelOn") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_SIX_BUTTONS_ON_THE_GAME_SCREEN) },
        { type = "description", text = GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_PANEL_GUIDE) },   -- 2026.12.19.10
        { type = "description", text = GetString(SI_FURYSQUALITYOFLIFE_PANEL_FEATURES_GUIDE) },   -- 2026.12.22.08
        Switch("panelOn", GetString(SI_FURYSQUALITYOFLIFE_SIDE_PANEL), GetString(SI_FURYSQUALITYOFLIFE_SHOWS_THE_SIDE_PANEL_ON_THE), QOL.RefreshSidePanel),
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_WHICH_ASSISTANT), sub = true },
        QOL.AssistantSetting("armorer", GetString(SI_FURYSQUALITYOFLIFE_ARMORER)),
        QOL.AssistantSetting("banker", GetString(SI_FURYSQUALITYOFLIFE_BANKER)),
        QOL.AssistantSetting("merchant", GetString(SI_FURYSQUALITYOFLIFE_MERCHANT)),
        QOL.AssistantSetting("ragpicker", GetString(SI_FURYSQUALITYOFLIFE_RAGPICKER)),
        QOL.AssistantSetting("smuggler", GetString(SI_FURYSQUALITYOFLIFE_SMUGGLER)),

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_STACK_TRACKER), state = On("stackCrux", "stackBA", "stackMW", "stackGF", "stackFS", "stackFI", "cruxCounter") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_A_SMALL_ROW_FOR_EACH_CLASS_STACK) },
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_WHAT_IT_SHOWS), sub = true },
        Switch("stackCrux", GetString(SI_FURYSQUALITYOFLIFE_CRUX_ARCANIST), GetString(SI_FURYSQUALITYOFLIFE_A_ROW_OF_3_BOXES_FOR), QOL.RefreshStacks),
        -- 2026.12.22.02: the Crux counter is part of this box (it was a box of its own)
        Switch("cruxCounter", GetString(SI_FURYSQUALITYOFLIFE_CRUX_COUNTER),
            GetString(SI_FURYSQUALITYOFLIFE_FOR_ARCANISTS_PUTS_THE_NUMBER_OF_2),
            function() QOL.RefreshCrux(); QOL.RefreshActionBars() end),
        Switch("stackBA", GetString(SI_FURYSQUALITYOFLIFE_BOUND_ARMAMENTS_SORCERER), GetString(SI_FURYSQUALITYOFLIFE_A_ROW_OF_4_BOXES_FOR), QOL.RefreshStacks),
        Switch("stackMW", GetString(SI_FURYSQUALITYOFLIFE_MOLTEN_WHIP_DRAGONKNIGHT), GetString(SI_FURYSQUALITYOFLIFE_A_ROW_OF_3_BOXES_FOR_2), QOL.RefreshStacks),
        Switch("stackGF", GetString(SI_FURYSQUALITYOFLIFE_GRIM_FOCUS_NIGHTBLADE), GetString(SI_FURYSQUALITYOFLIFE_A_ROW_OF_BOXES_FOR_YOUR), QOL.RefreshStacks),
        Switch("stackFS", GetString(SI_FURYSQUALITYOFLIFE_FLAME_SKULL_NECROMANCER), GetString(SI_FURYSQUALITYOFLIFE_A_ROW_OF_2_BOXES_FOR), QOL.RefreshStacks),
        Switch("stackFI", GetString(SI_FURYSQUALITYOFLIFE_FETCHER_INFECTION_WARDEN), GetString(SI_FURYSQUALITYOFLIFE_ONE_BOX_THAT_IS_FULL_WHEN), QOL.RefreshStacks),
        Switch("stackTimer", GetString(SI_FURYSQUALITYOFLIFE_TIME_LEFT), GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WITH_A_ROW_TURNED)),
        Switch("stackBar", GetString(SI_FURYSQUALITYOFLIFE_TIMER_BAR), GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WITH_A_ROW_TURNED_2), QOL.RefreshStacks),
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_WARNINGS_AND_SOUNDS), sub = true },
        Switch("stackWarn", GetString(SI_FURYSQUALITYOFLIFE_WARN_BEFORE_THEY_RUN_OUT), GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WITH_A_ROW_TURNED_3)),
        { type = "slider", name = GetString(SI_FURYSQUALITYOFLIFE_WARN_THIS_MANY_SECONDS_BEFORE), tooltip = GetString(SI_FURYSQUALITYOFLIFE_HOW_EARLY_THE_WARNING_STARTS_IN),
          min = 1, max = 10, step = 1,
          getFunc = function() return QOL.SV().stackWarnSec end,
          setFunc = function(value) QOL.SV().stackWarnSec = value end,
          default = 3 },
        Switch("stackWarnSound", GetString(SI_FURYSQUALITYOFLIFE_SOUND_BEFORE_THEY_RUN_OUT), GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_WARN_BEFORE_THEY)),
        Switch("stackFullPulse", GetString(SI_FURYSQUALITYOFLIFE_PULSE_WHEN_FULL), GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WITH_A_ROW_TURNED_4)),
        Switch("stackFullSound", GetString(SI_FURYSQUALITYOFLIFE_SOUND_WHEN_FULL), GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WITH_A_ROW_TURNED_5)),
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_STACK_SOUND),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_THE_SOUND_FOR_SOUND_WHEN_FULL),
          choices = stackSoundNames, choicesValues = stackSoundKeys,
          getFunc = function() return QOL.SV().stackSound end,
          setFunc = function(value) QOL.SV().stackSound = value end,
          default = "ABILITY_ULTIMATE_READY" },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_TRY_THE_SOUND),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_PLAYS_THE_STACK_SOUND_ONCE),
          func = function() QOL.TryStackSound() end },
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_WHEN_IT_SHOWS), sub = true },
        Switch("stackCombat", GetString(SI_LIBFURY_W_ONLY_IN_COMBAT), GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WITH_A_ROW_TURNED_6), QOL.RefreshStacks),
        { type = "header", name = GetString(SI_LIBFURY_W_LOOK), sub = true },
        { type = "slider", name = GetString(SI_FURYSQUALITYOFLIFE_STACK_TRACKER_SIZE), tooltip = GetString(SI_FURYSQUALITYOFLIFE_HOW_BIG_THE_STACK_TRACKER_IS),
          min = 50, max = 200, step = 5,
          getFunc = function() return QOL.SV().stackScale end,
          setFunc = function(value) QOL.SV().stackScale = value; QOL.RefreshStacks() end,
          default = 100 },

        { type = "header", name = GetString(SI_LIBFURY_W_ARMORY_STYLE), state = function() return not QOL.ArmoryMoved() and On("armoryStyle", "armoryLoaded", "armoryShowLook", "armoryLock", "armorySort", "armoryNames")() end },
        -- 2026.12.22.02: Armory style lives here only. A note shows in the two cases a switch is greyed out.
        { type = "description",
          text = function()
              if QOL.ArmoryMoved() then return GetString(SI_FURYSQUALITYOFLIFE_ARMORY_OLD_TOOLSET) end
              if QOL.ArmoryLooksElsewhere() then return GetString(SI_FURYSQUALITYOFLIFE_ARMORY_LOOK_RESTS) end
              return ""
          end },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_THE_GAMES_ARMORY_SAVES_YOUR_GEAR_SKILLS) },
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_STYLES_THE_LOOK_SAVED_WITH),   -- 2026.12.22.07: the command, seen while setting up
        LookRests(Switch("armoryStyle", GetString(SI_FURYSQUALITYOFLIFE_SAVE_MY_LOOK_WITH_ARMORY_BUILDS),
            GetString(SI_FURYSQUALITYOFLIFE_SAVING_AN_ARMORY_BUILD_ALSO_SAVES), QOL.RefreshArmory)),
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_WHAT_IT_SAVES), sub = true },
        LookRests(Switch("armoryTitle", GetString(SI_FURYSQUALITYOFLIFE_THE_TITLE_TOO),
            GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_SAVE_MY_LOOK))),
        LookRests(Switch("armoryRole", GetString(SI_FURYSQUALITYOFLIFE_THE_GROUP_FINDER_ROLE_TOO),
            GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_SAVE_MY_LOOK_2))),
        LookRests(Switch("armorySkillStyles", GetString(SI_LIBFURY_W_SKILL_STYLES_TOO),
            GetString(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_SAVE_MY_LOOK_3))),
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_ON_THE_ARMORY_SCREEN), sub = true },
        Moved(Switch("armoryLoaded", GetString(SI_FURYSQUALITYOFLIFE_CURRENT_BUILD_ON_THE_ARMORY_SCREEN),
            GetString(SI_FURYSQUALITYOFLIFE_SHOWS_CURRENT_BUILD_WITH_THE_ICON), QOL.RefreshArmory)),
        LookRests(Switch("armoryShowLook", GetString(SI_FURYSQUALITYOFLIFE_SHOW_THE_SAVED_LOOK_ON_THE_2),
            GetString(SI_FURYSQUALITYOFLIFE_SMALL_ICONS_AT_THE_RIGHT_OF), QOL.RefreshArmory)),
        Moved(Switch("armoryLock", GetString(SI_FURYSQUALITYOFLIFE_LOCK_BUTTON_FOR_ARMORY_BUILDS),
            GetString(SI_FURYSQUALITYOFLIFE_ADDS_A_LOCK_NEXT_TO_THE), QOL.RefreshArmory)),
        Moved(Switch("armorySort", GetString(SI_FURYSQUALITYOFLIFE_SORT_THE_ARMORY_BUILDS),
            GetString(SI_FURYSQUALITYOFLIFE_ADDS_SORT_AT_THE_TOP_RIGHT), QOL.RefreshArmory)),
        Moved(Switch("armoryNames", GetString(SI_LIBFURY_W_SUGGEST_BUILD_NAMES),
            GetString(SI_FURYSQUALITYOFLIFE_ADDS_SUGGEST_A_NAME_TO_THE), QOL.RefreshArmory)),
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_SHOW_SAVED_STYLES),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_LISTS_IN_YOUR_CHAT_WINDOW_WHAT),
          func = function() QOL.ShowArmoryLooks() end, disabled = function() return QOL.ArmoryMoved() end },
        QOL.Theme.ChatLines("armory"),

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_STICKERBOOK_BIND), state = On("bindOnLoot", "bindAtVendor") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_GEAR_THAT_BINDS_WHEN_EQUIPPED_ONLY_GOES) },
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_BIND_BIND_YOUR_UNCOLLECTED_SET),   -- 2026.12.22.07: the command, seen while setting up
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_BIND_SET_PIECES),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_FINDS_THE_UNCOLLECTED_SET_PIECES_IN),
          func = function() QOL.BindForCollection() end },
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_BEST_QUALITY_TO_BIND),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_PIECES_BETTER_THAN_THIS_ARE_NEVER),
          choices = QualityChoices(names),
          choicesValues = { 1, 2, 3, 4, 5 },
          getFunc = function() return QOL.SV().bindQuality end,
          setFunc = function(value) QOL.SV().bindQuality = value end,
          default = ITEM_FUNCTIONAL_QUALITY_ARTIFACT },
        Switch("bindOnLoot", GetString(SI_FURYSQUALITYOFLIFE_BIND_WHEN_LOOTED),
            GetString(SI_FURYSQUALITYOFLIFE_BINDS_NEW_UNCOLLECTED_SET_PIECES_AS), QOL.RefreshBind),
        Switch("bindAtVendor", GetString(SI_FURYSQUALITYOFLIFE_BIND_WHEN_A_VENDOR_OPENS),
            GetString(SI_FURYSQUALITYOFLIFE_EACH_TIME_YOU_OPEN_A_MERCHANT), QOL.RefreshBind),
        Switch("bindTradeable", GetString(SI_FURYSQUALITYOFLIFE_ALSO_BIND_GROUP_LOOT_YOU_COULD),
            GetString(SI_FURYSQUALITYOFLIFE_DUNGEON_AND_TRIAL_DROPS_BIND_WHEN)),

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_FOOD), state = On("foodEat", "foodWarn") },
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_WHAT_IT_DOES),
          text = GetString(SI_FURYSQUALITYOFLIFE_AUTO_EAT_KEEPS_YOUR_FOOD_BUFF_UP) },
        Switch("foodEat", GetString(SI_FURYSQUALITYOFLIFE_AUTO_EAT),
            GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOUR_FOOD_OR_DRINK_BUFF), QOL.RefreshFood),
        { type = "slider", name = GetString(SI_FURYSQUALITYOFLIFE_EAT_AGAIN_WITH_THIS_MANY_MINUTES),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_AUTO_EAT_EATS_AGAIN_ONCE_THE),
          min = 1, max = 30, step = 1,
          getFunc = function() return QOL.SV().foodMinutes end,
          setFunc = function(value) QOL.SV().foodMinutes = value end,
          disabled = function() return not QOL.SV().foodEat end,
          default = 5 },
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_WHERE_TO_EAT),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_INSTANCES_GROUP_DUNGEONS_TRIALS_ARENAS_THE),
          choices = { GetString(SI_FURYSQUALITYOFLIFE_INSTANCES_ONLY), GetString(SI_FURYSQUALITYOFLIFE_EVERYWHERE) }, choicesValues = { "instance", "always" },
          getFunc = function() return QOL.SV().foodWhere end,
          setFunc = function(value) QOL.SV().foodWhere = value end,
          disabled = function() return not QOL.SV().foodEat end,
          default = "instance" },
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_WARNING), text = GetString(SI_FURYSQUALITYOFLIFE_A_SHORT_FLASH_AND_A_CHAT) },
        Switch("foodWarn", GetString(SI_FURYSQUALITYOFLIFE_NO_FOOD_WARNING),
            GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOU_ARRIVE_IN_A_GROUP_2), QOL.RefreshFood),
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_NO_FOOD_WARNING_SOUND),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_THE_SOUND_THE_NO_FOOD_WARNING),
          choices = soundNames, choicesValues = soundKeys,
          getFunc = function() return QOL.SV().foodWarnSound end,
          setFunc = function(value) QOL.SV().foodWarnSound = value end,
          default = "NEW_NOTIFICATION" },
        { type = "slider", name = GetString(SI_FURYSQUALITYOFLIFE_REMIND_AGAIN_EVERY_THIS_MANY_MINUTES),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_WHILE_YOU_STILL_HAVE_NO_FOOD),
          min = 0, max = 15, step = 1,
          getFunc = function() return QOL.SV().foodWarnRepeat end,
          setFunc = function(value) QOL.SV().foodWarnRepeat = value end,
          disabled = function() return not QOL.SV().foodWarn and not QOL.SV().foodEat end,
          default = 3 },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_TRY_THE_WARNING),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_PLAYS_THE_SOUND_AND_SHOWS_THE_2),
          func = function() QOL.NoFoodAlert() end },
        QOL.Theme.ChatLines("food"),

        -- 2026.12.22.02: one box for both reminders (they were two boxes)
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_REMINDERS), state = On("researchRemind", "ridingRemind") },
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_RESEARCH_REMINDER), sub = true },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_TELLS_YOU_WHEN_THIS_CHARACTER_HAS_AN) },
        Switch("researchRemind", GetString(SI_FURYSQUALITYOFLIFE_REMIND_ME_ABOUT_EMPTY_RESEARCH_SLOTS),
            GetString(SI_FURYSQUALITYOFLIFE_AT_LOGIN_AND_WHEN_A_RESEARCH), QOL.RefreshReminders),
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_SHOW_IT_ON_SCREEN_AS_A),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_ON_A_SMALL_POP_UP_IN),
          getFunc = function() return QOL.SV().researchPopup end,
          setFunc = function(value) QOL.SV().researchPopup = value end,
          disabled = function() return not QOL.SV().researchRemind end,
          default = true },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_TRY_IT),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_SHOWS_THE_REMINDER_NOW_WITH_WHAT),
          func = function() QOL.TryResearchReminder() end },

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_RIDING_REMINDER), sub = true },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_TELLS_YOU_WHEN_THIS_CHARACTER_CAN_TAKE) },
        Switch("ridingRemind", GetString(SI_FURYSQUALITYOFLIFE_REMIND_ME_WHEN_A_RIDING_LESSON),
            GetString(SI_FURYSQUALITYOFLIFE_AT_LOGIN_AND_WHEN_THE_WAIT), QOL.RefreshReminders),
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_SHOW_IT_ON_SCREEN_AS_A),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_ON_A_SMALL_POP_UP_IN),
          getFunc = function() return QOL.SV().ridingPopup end,
          setFunc = function(value) QOL.SV().ridingPopup = value end,
          disabled = function() return not QOL.SV().ridingRemind end,
          default = true },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_TRY_IT),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_SHOWS_THE_REMINDER_NOW_LESSON_READY),
          func = function() QOL.TryRidingReminder() end },
        QOL.Theme.ChatLines("reminders", GetString(SI_FURYSQUALITYOFLIFE_SHARED_BY_THE_RESEARCH_AND_RIDING)),

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_AUTO_REPAIR), state = On("repairKits", "repairMerchant") },
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_WHAT_IT_DOES),
          text = GetString(SI_FURYSQUALITYOFLIFE_REPAIRS_THE_GEAR_YOU_HAVE_ON_WITH) },
        Switch("repairKits", GetString(SI_FURYSQUALITYOFLIFE_AUTO_REPAIR_WITH_REPAIR_KITS),
            GetString(SI_FURYSQUALITYOFLIFE_WHEN_A_PIECE_OF_GEAR_YOU_2), QOL.RefreshRepair),
        { type = "slider", name = GetString(SI_FURYSQUALITYOFLIFE_REPAIR_AT_THIS_DURABILITY),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_A_PIECE_IS_REPAIRED_ONCE_ITS),
          min = 1, max = 99, step = 1,
          getFunc = function() return QOL.SV().repairAt end,
          setFunc = function(value) QOL.SV().repairAt = value end,
          disabled = function() return not QOL.SV().repairKits end,
          default = 25 },
        Switch("repairCrownFirst", GetString(SI_FURYSQUALITYOFLIFE_CROWN_REPAIR_KITS_FIRST),
            GetString(SI_FURYSQUALITYOFLIFE_ON_A_CROWN_REPAIR_KIT_FROM)),
        Switch("repairBag", GetString(SI_FURYSQUALITYOFLIFE_GEAR_IN_YOUR_BAG_TOO),
            GetString(SI_FURYSQUALITYOFLIFE_ALSO_REPAIRS_DAMAGED_GEAR_IN_YOUR), QOL.RefreshRepair),
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_WHERE_TO_REPAIR),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_INSTANCES_GROUP_DUNGEONS_TRIALS_ARENAS_THE_2),
          choices = { GetString(SI_FURYSQUALITYOFLIFE_INSTANCES_ONLY), GetString(SI_FURYSQUALITYOFLIFE_EVERYWHERE) }, choicesValues = { "instance", "always" },
          getFunc = function() return QOL.SV().repairWhere end,
          setFunc = function(value) QOL.SV().repairWhere = value end,
          disabled = function() return not QOL.SV().repairKits end,
          default = "instance" },
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_AT_MERCHANTS), text = GetString(SI_FURYSQUALITYOFLIFE_REPAIR_WITH_GOLD_INSTEAD_OF_KITS) },
        Switch("repairMerchant", GetString(SI_FURYSQUALITYOFLIFE_REPAIR_AT_MERCHANTS),
            GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOU_TALK_TO_A_MERCHANT), QOL.RefreshRepair),
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_WARNING), text = GetString(SI_FURYSQUALITYOFLIFE_A_SHORT_FLASH_AND_A_CHAT_2) },
        Switch("repairWarn", GetString(SI_FURYSQUALITYOFLIFE_OUT_OF_KITS_WARNING),
            GetString(SI_FURYSQUALITYOFLIFE_WHEN_GEAR_NEEDS_A_REPAIR_AND)),
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_OUT_OF_KITS_WARNING_SOUND),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_THE_SOUND_THE_OUT_OF_KITS),
          choices = soundNames, choicesValues = soundKeys,
          getFunc = function() return QOL.SV().repairSound end,
          setFunc = function(value) QOL.SV().repairSound = value end,
          default = "NEW_NOTIFICATION" },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_TRY_THE_WARNING),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_PLAYS_THE_SOUND_AND_SHOWS_THE_2),
          func = function() QOL.OutOfKitsAlert() end },
        QOL.Theme.ChatLines("repair"),

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_AUTO_CHARGE_WEAPONS), state = On("chargeWeapons") },
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_WHAT_IT_DOES),
          text = GetString(SI_FURYSQUALITYOFLIFE_CHARGES_THE_ENCHANTED_WEAPONS_YOU_HAVE_ON) },
        Switch("chargeWeapons", GetString(SI_FURYSQUALITYOFLIFE_AUTO_CHARGE_WEAPONS),
            GetString(SI_FURYSQUALITYOFLIFE_WHEN_AN_ENCHANTED_WEAPON_YOU_HAVE_2), QOL.ChargeSwitched),
        { type = "slider", name = GetString(SI_FURYSQUALITYOFLIFE_CHARGE_AT_THIS_WEAPON_CHARGE),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_A_WEAPON_IS_CHARGED_ONCE_ITS),
          min = 1, max = 99, step = 1,
          getFunc = function() return QOL.SV().chargeAt end,
          setFunc = function(value) QOL.SV().chargeAt = value; QOL.ChargeSettingChanged() end,
          disabled = function() return not QOL.SV().chargeWeapons end,
          default = 20 },
        Switch("chargeCrownFirst", GetString(SI_FURYSQUALITYOFLIFE_CROWN_SOUL_GEMS_FIRST),
            GetString(SI_FURYSQUALITYOFLIFE_ON_CROWN_SOUL_GEMS_FROM_THE)),
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_WHERE_TO_CHARGE),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_INSTANCES_ONLY_TO_BEGIN_WITH_GROUP),
          choices = { GetString(SI_FURYSQUALITYOFLIFE_INSTANCES_ONLY), GetString(SI_FURYSQUALITYOFLIFE_EVERYWHERE) }, choicesValues = { "instance", "always" },
          getFunc = function() return QOL.SV().chargeWhere end,
          setFunc = function(value) QOL.SV().chargeWhere = value; QOL.ChargeSettingChanged() end,
          disabled = function() return not QOL.SV().chargeWeapons end,
          default = "instance" },
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_WARNING), text = GetString(SI_FURYSQUALITYOFLIFE_A_SHORT_FLASH_AND_A_CHAT_3) },
        Switch("chargeWarn", GetString(SI_FURYSQUALITYOFLIFE_OUT_OF_SOUL_GEMS_WARNING),
            GetString(SI_FURYSQUALITYOFLIFE_WHEN_A_WEAPON_NEEDS_A_CHARGE)),
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_OUT_OF_SOUL_GEMS_WARNING_SOUND),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_THE_SOUND_THE_OUT_OF_SOUL),
          choices = soundNames, choicesValues = soundKeys,
          getFunc = function() return QOL.SV().chargeSound end,
          setFunc = function(value) QOL.SV().chargeSound = value end,
          default = "NEW_NOTIFICATION" },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_TRY_THE_WARNING),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_PLAYS_THE_SOUND_AND_SHOWS_THE_2),
          func = function() QOL.OutOfGemsAlert() end },
        QOL.Theme.ChatLines("charge"),

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_DISMISS_PETS_AND_COMPANIONS), state = On("petsAway", "companionAway") },
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_WHAT_IT_DOES),
          text = GetString(SI_FURYSQUALITYOFLIFE_PUTS_YOUR_VANITY_PET_AND_YOUR_COMPANION) },
        Switch("petsAway", GetString(SI_FURYSQUALITYOFLIFE_PUT_MY_PET_AWAY),
            GetString(SI_FURYSQUALITYOFLIFE_PUTS_YOUR_VANITY_PET_AWAY_WHEN), QOL.RefreshPets),
        Switch("companionAway", GetString(SI_FURYSQUALITYOFLIFE_PUT_MY_COMPANION_AWAY),
            GetString(SI_FURYSQUALITYOFLIFE_PUTS_YOUR_COMPANION_AWAY_WHEN_YOU), QOL.RefreshPets),
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_WHERE), text = GetString(SI_FURYSQUALITYOFLIFE_TRIALS_IS_TICKED_TO_BEGIN_WITH) },
        (function() local o = Switch("petsTrials", GetString(SI_RAIDCATEGORY0), GetString(SI_FURYSQUALITYOFLIFE_PUT_THEM_AWAY_IN_TRIALS_TICKED), QOL.RefreshPets); o.default = true; return o end)(),
        Switch("petsDungeons", GetString(SI_FURYSQUALITYOFLIFE_GROUP_DUNGEONS_2), GetString(SI_FURYSQUALITYOFLIFE_PUT_THEM_AWAY_IN_GROUP_DUNGEONS), QOL.RefreshPets),
        Switch("petsArenas", GetString(SI_MAPFILTER19), GetString(SI_FURYSQUALITYOFLIFE_PUT_THEM_AWAY_IN_DRAGONSTAR_MAELSTROM), QOL.RefreshPets),
        Switch("petsEndless", GetString(SI_FURYSQUALITYOFLIFE_ENDLESS_ARCHIVE), GetString(SI_FURYSQUALITYOFLIFE_PUT_THEM_AWAY_IN_THE_ENDLESS), QOL.RefreshPets),
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOU_LEAVE), text = GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOU_LEAVE_FOR_ANYWHERE_ELSE_2) },
        QOL.Theme.ChatLines("pets"),

        -- 1.0.52: ideas from Bandits User Interface ("Automation"), our own code (Automation.lua).
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_MAIL_NOTIFICATIONS), state = On("mailNoAsk") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_DELETING_A_MAIL_WITH_NOTHING_ATTACHED_2) },
        Switch("mailNoAsk", GetString(SI_FURYSQUALITYOFLIFE_DELETE_EMPTY_MAIL_WITHOUT_ASKING),
            GetString(SI_FURYSQUALITYOFLIFE_DELETES_A_MAIL_WITH_NOTHING_ATTACHED), QOL.RefreshPopups),
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_OTHER_ADDONS), text = GetString(SI_FURYSQUALITYOFLIFE_IF_YOU_HAVE_AN_ADDON_THAT) },

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_GROUP_NOTIFICATIONS), state = On("leaveNoAsk", "largeNoAsk", "largeHideLine") },
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_LEAVE_GROUP),
          text = GetString(SI_FURYSQUALITYOFLIFE_LEAVE_GROUP_FROM_THE_GROUP_WINDOW_OR) },
        Switch("leaveNoAsk", GetString(SI_FURYSQUALITYOFLIFE_LEAVE_GROUP_WITHOUT_ASKING),
            GetString(SI_FURYSQUALITYOFLIFE_LEAVES_THE_GROUP_AT_ONCE_WITHOUT), QOL.RefreshPopups),
        (function() local o = Switch("leaveAskInstance", GetString(SI_FURYSQUALITYOFLIFE_STILL_ASK_INSIDE_DUNGEONS_TRIALS_AND),
            GetString(SI_FURYSQUALITYOFLIFE_LEAVING_THERE_THROWS_YOU_OUT_OF), QOL.RefreshPopups)
            o.default = true
            o.disabled = function() return not QOL.SV().leaveNoAsk end
            return o end)(),
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_LARGE_GROUP),
          text = GetString(SI_FURYSQUALITYOFLIFE_INVITING_A_FIFTH_PLAYER_SENDS_THE_2) },
        Switch("largeNoAsk", GetString(SI_FURYSQUALITYOFLIFE_INVITE_INTO_A_LARGE_GROUP_WITHOUT),
            GetString(SI_FURYSQUALITYOFLIFE_SENDS_THE_INVITE_AT_ONCE_WITHOUT), QOL.RefreshPopups),
        Switch("largeHideLine", GetString(SI_FURYSQUALITYOFLIFE_HIDE_THE_LARGE_GROUP_AND_SMALL),
            GetString(SI_FURYSQUALITYOFLIFE_HIDES_YOUR_GROUP_IS_NOW_A), QOL.RefreshChatLines),
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_OTHER_ADDONS), text = GetString(SI_FURYSQUALITYOFLIFE_IF_YOU_HAVE_AN_ADDON_THAT) },

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_TRAVEL_TO_GROUP_LEADER), state = On("leaderNoPrompt") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOU_JOIN_A_GROUP_WHOSE_2) },
        Switch("leaderNoPrompt", GetString(SI_FURYSQUALITYOFLIFE_NO_TRAVEL_TO_GROUP_LEADER_PROMPT),
            GetString(SI_FURYSQUALITYOFLIFE_HIDES_THE_GAME_S_TRAVEL_TO), QOL.RefreshLeaderPrompt),
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_OTHER_ADDONS), text = GetString(SI_FURYSQUALITYOFLIFE_IF_YOU_HAVE_AN_ADDON_THAT) },

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_FRIENDS_NOTIFICATION), state = On("friendLines") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_HIDES_THE_CHAT_LINES_THAT_SAY) },
        Switch("friendLines", GetString(SI_FURYSQUALITYOFLIFE_HIDE_FRIEND_ONLINE_AND_OFFLINE_LINES),
            GetString(SI_FURYSQUALITYOFLIFE_HIDES_THE_CHAT_LINES_HAS_LOGGED), QOL.RefreshChatLines),
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_OTHER_ADDONS), text = GetString(SI_FURYSQUALITYOFLIFE_IF_YOU_HAVE_AN_ADDON_THAT) },

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_WAYSHRINE_CONFIRMATION), state = On("wayshrineNoAsk") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_AT_A_WAYSHRINE_PICKING_A_PLACE_ON) },
        Switch("wayshrineNoAsk", GetString(SI_FURYSQUALITYOFLIFE_TRAVEL_AT_ONCE_FROM_A_WAYSHRINE),
            GetString(SI_FURYSQUALITYOFLIFE_PICKING_A_PLACE_ON_THE_MAP), QOL.RefreshPopups),
        (function() local o = Switch("wayshrineRecall", GetString(SI_FURYSQUALITYOFLIFE_ALSO_FROM_THE_MAP_ANYWHERE_COSTS),
            GetString(SI_FURYSQUALITYOFLIFE_TRAVEL_FROM_THE_MAP_AWAY_FROM_2), QOL.RefreshPopups)
            o.disabled = function() return not QOL.SV().wayshrineNoAsk end
            return o end)(),
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_OTHER_ADDONS), text = GetString(SI_FURYSQUALITYOFLIFE_IF_YOU_HAVE_AN_ADDON_THAT) },

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_AUTO_CONFIRM), state = On("lockedConfirm") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOU_IMPROVE_RETRAIT_OR_ENCHANT_2) },
        Switch("lockedConfirm", GetString(SI_FURYSQUALITYOFLIFE_TYPE_CONFIRM_FOR_ME),
            GetString(SI_FURYSQUALITYOFLIFE_FILLS_IN_CONFIRM_IN_THE_GAME), QOL.RefreshPopups),
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_OTHER_ADDONS), text = GetString(SI_FURYSQUALITYOFLIFE_IF_YOU_HAVE_AN_ADDON_THAT) },

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_SNEAK_AUTO_LOOT), state = On("stolenSneak") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_WHILE_YOU_ARE_HIDDEN_CROUCHED_WITH_2) },
        Switch("stolenSneak", GetString(SI_FURYSQUALITYOFLIFE_TAKE_STOLEN_ITEMS_WHILE_HIDDEN),
            GetString(SI_FURYSQUALITYOFLIFE_TURNS_THE_GAME_S_AUTO_LOOT), QOL.RefreshStolenLoot),
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_OTHER_ADDONS), text = GetString(SI_FURYSQUALITYOFLIFE_IF_YOU_HAVE_AN_ADDON_THAT) },

        -- 2026.12.13.10: Auto invite window (AutoInvite.lua; the work is LibFury's)
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_AUTO_INVITE), state = On("autoInvite") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_INVITE_BY_CODE_ANYONE_WHO_TYPES_YOUR) },
        Cmd(SI_FURYSQUALITYOFLIFE_FAUTOINVITE_OPEN_OR_CLOSE_THE_AUTO),   -- 2026.12.22.07: the command, seen while setting up
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_AUTO_INVITE),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_LETS_THE_WINDOW_FAUTOINVITE_AND_THE),
          getFunc = function() return QOL.SV().autoInvite end,
          setFunc = function(value) QOL.SV().autoInvite = value; QOL.RefreshAutoInvite() end, default = false },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_OPEN_AUTO_INVITE), width = "half",
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_OPENS_THE_AUTO_INVITE_WINDOW_FAUTOINVITE),
          disabled = function() return not QOL.SV().autoInvite end,
          func = function() QOL.ToggleAutoInvite() end },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_RESET_PLACE), width = "half",
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_PUTS_THE_WINDOW_BACK_IN_THE),
          disabled = function() return not QOL.SV().autoInvite end,
          func = function() QOL.ResetAutoInviteSpot() end },
        QOL.Theme.ChatLines("autoinvite"),
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_OTHER_ADDONS), text = GetString(SI_FURYSQUALITYOFLIFE_IF_YOU_HAVE_AN_ADDON_THAT) },

        -- 2026.12.08.23: Leads window (Leads.lua)
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_LEADS), state = On("leads") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_A_WINDOW_WITH_EVERY_ANTIQUITY_LEAD_ZONE) },
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_LEADS_OPEN_OR_CLOSE_THE),   -- 2026.12.22.07: the command, seen while setting up
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_LEADS_WINDOW),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_LETS_FQOL_LEADS_THE_KEY_AND),
          getFunc = function() return QOL.SV().leads end,
          setFunc = function(value) QOL.SV().leads = value end, default = false },
        { type = "button", name = GetString(SI_LIBFURY_W_OPEN_THE_WINDOW), width = "half",
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_OPENS_THE_LEADS_WINDOW_FQOL_LEADS),
          disabled = function() return not QOL.SV().leads end,
          func = function() QOL.ToggleLeads() end },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_RESET_PLACE_AND_SIZE), width = "half",
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_PUTS_THE_WINDOW_BACK_IN_THE_2),
          disabled = function() return not QOL.SV().leads end,
          func = function() QOL.ResetLeadsSpot() end },
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_OTHER_ADDONS), text = GetString(SI_FURYSQUALITYOFLIFE_IF_YOU_HAVE_AN_ADDON_THAT) },

        -- 2026.12.08.20: moved here from Inventory Ledger (Surveys.lua)
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_SURVEY_MAPS), state = On("surveys") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_A_SMALL_LIST_ON_SCREEN_OF_EVERY) },
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_SURVEYS_SHOW_OR_HIDE_THE),   -- 2026.12.22.07: the command, seen while setting up
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_SHOW_THE_SURVEY_MAPS_LIST),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_TURNS_THE_LIST_ON_BAG_ONLY),
          getFunc = function() return QOL.SV().surveys end,
          setFunc = function(value) QOL.SV().surveys = value; QOL.SV().surveysShown = true; QOL.RefreshSurveys() end, default = false },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_ALSO_SHOW_IT_WITH_THE_WORLD),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_SHOWS_THE_LIST_WHILE_THE_WORLD),
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysWorldMap end,
          setFunc = function(value) QOL.SV().surveysWorldMap = value; QOL.RefreshSurveys() end, default = false },
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_WHAT_IT_COUNTS), sub = true },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_COUNT_THE_BANK_TOO),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_ADDS_THE_SURVEY_REPORTS_AND_MAPS),
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysBank end,
          setFunc = function(value) QOL.SV().surveysBank = value; QOL.RefreshSurveys() end, default = false },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_COUNT_MY_OTHER_CHARACTERS_TOO),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_ADDS_THE_SURVEY_REPORTS_AND_MAPS_2),
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysAlts end,
          setFunc = function(value) QOL.SV().surveysAlts = value; QOL.RefreshSurveys() end, default = false },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_ZONES_WITH_SURVEY_REPORTS),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_LISTS_ZONES_YOU_HOLD_SURVEY_REPORTS),
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysShowSurveys end,
          setFunc = function(value) QOL.SV().surveysShowSurveys = value; QOL.RefreshSurveys() end, default = true },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_ZONES_WITH_TREASURE_MAPS),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_LISTS_ZONES_YOU_HOLD_TREASURE_MAPS),
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysShowMaps end,
          setFunc = function(value) QOL.SV().surveysShowMaps = value; QOL.RefreshSurveys() end, default = true },
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_ORDER_AND_TEXT), sub = true },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_THE_ZONE_YOU_ARE_IN_FIRST),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_PUTS_THE_ZONE_YOU_ARE_IN),
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysHereFirst end,
          setFunc = function(value) QOL.SV().surveysHereFirst = value; QOL.RefreshSurveys() end, default = true },
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_SORT_BY),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_THE_ORDER_OF_THE_LIST_NUMBERS),
          choices = { GetString(SI_FURYSQUALITYOFLIFE_ZONE_NAME), GetString(SI_FURYSQUALITYOFLIFE_KINDS_OF_SURVEY), GetString(SI_FURYSQUALITYOFLIFE_SURVEY_REPORTS), GetString(SI_FURYSQUALITYOFLIFE_TREASURE_MAPS) }, choicesValues = { "name", "kinds", "surveys", "maps" },
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysSortBy end,
          setFunc = function(value) QOL.SV().surveysSortBy = value; QOL.RefreshSurveys() end, default = "name" },
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_THEN_BY),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_THE_ORDER_FOR_ZONES_THAT_ARE),
          choices = { GetString(SI_FURYSQUALITYOFLIFE_ZONE_NAME), GetString(SI_FURYSQUALITYOFLIFE_KINDS_OF_SURVEY), GetString(SI_FURYSQUALITYOFLIFE_SURVEY_REPORTS), GetString(SI_FURYSQUALITYOFLIFE_TREASURE_MAPS) }, choicesValues = { "name", "kinds", "surveys", "maps" },
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysThenBy end,
          setFunc = function(value) QOL.SV().surveysThenBy = value; QOL.RefreshSurveys() end, default = "surveys" },
        { type = "editbox", name = GetString(SI_FURYSQUALITYOFLIFE_LINE_FORMAT),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_HOW_EACH_ZONE_S_LINE_READS),
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysFormat end,
          setFunc = function(value) QOL.SV().surveysFormat = value; QOL.RefreshSurveys() end },
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_AT_A_SURVEY_SPOT), sub = true },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_NODE_COUNTER),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_AFTER_YOU_USE_A_SURVEY_REPORT),
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysCounter end,
          setFunc = function(value) QOL.SV().surveysCounter = value; QOL.RefreshSurveys() end, default = true },
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_ALERT_ON_YOUR_LAST_REPORT_FOR),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_WHEN_THE_ALERT_COMES_ON_THE),
          choices = { GetString(SI_FURYSQUALITYOFLIFE_ON_THE_FIRST_NODE), GetString(SI_FURYSQUALITYOFLIFE_ON_THE_LAST_NODE) }, choicesValues = { "first", "last" },
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysAlertWhen end,
          setFunc = function(value) QOL.SV().surveysAlertWhen = value end, default = "last" },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_ALERT_ON_SCREEN),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_SHOWS_LAST_SURVEY_FOR_THIS_SPOT),
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysAlertScreen end,
          setFunc = function(value) QOL.SV().surveysAlertScreen = value end, default = false },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_ALERT_SOUND),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_PLAYS_THE_SOUND_BELOW_STARTS_TURNED),
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysAlertSound end,
          setFunc = function(value) QOL.SV().surveysAlertSound = value end, default = false },
        { type = "dropdown", name = GetString(SI_LIBFURY_W_SOUND),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_THE_ALERT_S_SOUND),
          choices = soundNames, choicesValues = soundKeys,
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysSound end,
          setFunc = function(value) QOL.SV().surveysSound = value end, default = "NEW_NOTIFICATION" },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_TRY_THE_ALERT),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_SHOWS_THE_ON_SCREEN_ALERT_AND),
          func = function() QOL.TrySurveyAlert() end },
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_OTHER_ADDONS), text = GetString(SI_FURYSQUALITYOFLIFE_IF_ANOTHER_ADDON_OF_YOURS_SHOWS) },

        -- 2026.12.11.05: Chat windows (ChatWindows.lua)
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_CHAT_WINDOWS), state = On("chatWindows") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_SHOW_CHAT_TABS_IN_THEIR_OWN_WINDOWS) },
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_FIRST_MAKE_THE_TABS),
          text = GetString(SI_FURYSQUALITYOFLIFE_A_WINDOW_CAN_ONLY_COPY_A) },
        Switch("chatWindows", GetString(SI_FURYSQUALITYOFLIFE_SHOW_CHAT_WINDOWS),
            GetString(SI_FURYSQUALITYOFLIFE_TURNS_THE_CHAT_WINDOWS_ON_PICK), QOL.RefreshChatWindows),
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_WHAT_IT_SHOWS), sub = true },
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_WINDOW_1),
          reference = "FurysQualityOfLife_ChatWin1",
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_THE_CHAT_TAB_THIS_WINDOW_COPIES),
          choices = QOL.chatTabChoices, choicesValues = QOL.chatTabValues,
          disabled = function() return not QOL.SV().chatWindows end,
          getFunc = function() return QOL.SV().chatWinTabs[1] end,
          setFunc = function(value) QOL.SV().chatWinTabs[1] = value; QOL.RefreshChatWindows() end, default = "" },
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_WINDOW_2),
          reference = "FurysQualityOfLife_ChatWin2",
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_THE_CHAT_TAB_THIS_WINDOW_COPIES),
          choices = QOL.chatTabChoices, choicesValues = QOL.chatTabValues,
          disabled = function() return not QOL.SV().chatWindows end,
          getFunc = function() return QOL.SV().chatWinTabs[2] end,
          setFunc = function(value) QOL.SV().chatWinTabs[2] = value; QOL.RefreshChatWindows() end, default = "" },
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_WINDOW_3),
          reference = "FurysQualityOfLife_ChatWin3",
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_THE_CHAT_TAB_THIS_WINDOW_COPIES),
          choices = QOL.chatTabChoices, choicesValues = QOL.chatTabValues,
          disabled = function() return not QOL.SV().chatWindows end,
          getFunc = function() return QOL.SV().chatWinTabs[3] end,
          setFunc = function(value) QOL.SV().chatWinTabs[3] = value; QOL.RefreshChatWindows() end, default = "" },
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_WHEN_IT_SHOWS), sub = true },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_FADE_WHEN_IDLE),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_LIKE_THE_GAME_S_CHAT_THE),
          disabled = function() return not QOL.SV().chatWindows end,
          getFunc = function() return QOL.SV().chatWinFade end,
          setFunc = function(value) QOL.SV().chatWinFade = value; QOL.RefreshChatWindows() end, default = true },
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_HISTORY), sub = true },
        { type = "slider", name = GetString(SI_FURYSQUALITYOFLIFE_HOURS_TO_KEEP),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_LINES_FROM_THIS_MANY_HOURS_BACK),
          min = 0, max = 48, step = 1,
          disabled = function() return not QOL.SV().chatWindows end,
          getFunc = function() return QOL.SV().chatWinHours end,
          setFunc = function(value) QOL.SetChatWinHours(value) end, default = 3 },
        { type = "header", name = GetString(SI_LIBFURY_W_LOOK), sub = true },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_LOCK_WINDOWS),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_STOPS_MOVING_AND_RESIZING_THE_CHAT),
          disabled = function() return not QOL.SV().chatWindows end,
          getFunc = function() return QOL.SV().chatWinLock end,
          setFunc = function(value) QOL.SV().chatWinLock = value; QOL.RefreshChatWindows() end, default = false },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_RESET_WINDOW_SPOTS),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_PUTS_EVERY_CHAT_WINDOW_BACK_IN),
          disabled = function() return not QOL.SV().chatWindows end,
          func = function() QOL.ResetChatWindowSpots() end },
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_OTHER_ADDONS), text = GetString(SI_FURYSQUALITYOFLIFE_IF_YOU_HAVE_AN_ADDON_THAT) },

        -- 2026.12.17.13: Loot history (LootHistory.lua)
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_LOOT_HISTORY), state = On("lootHist") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_FURYS_LOOT_HISTORY_A_SMALL_WINDOW_THAT) },
        Switch("lootHist", GetString(SI_FURYSQUALITYOFLIFE_SHOW_FURY_S_LOOT_HISTORY),
            GetString(SI_FURYSQUALITYOFLIFE_TURNS_THE_LOOT_HISTORY_WINDOW_ON), QOL.RefreshLootHistory),
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_WHAT_IT_SHOWS), sub = true },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_ITEMS_I_GET), default = true,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_NEW_ITEMS_IN_YOUR_BAG_OR),
          disabled = function() return not QOL.SV().lootHist end,
          getFunc = function() return QOL.SV().lootHistMine end,
          setFunc = function(value) QOL.SV().lootHistMine = value; QOL.RefreshLootHistory() end },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_GOLD_AND_OTHER_CURRENCIES), default = true,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_GOLD_TEL_VAR_WRIT_VOUCHERS_AND),
          disabled = function() return not QOL.SV().lootHist end,
          getFunc = function() return QOL.SV().lootHistMoney end,
          setFunc = function(value) QOL.SV().lootHistMoney = value; QOL.RefreshLootHistory() end },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_WHAT_GROUP_MEMBERS_LOOT), default = false,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_ALSO_LISTS_WHAT_THE_PEOPLE_IN),
          disabled = function() return not QOL.SV().lootHist end,
          getFunc = function() return QOL.SV().lootHistGroup end,
          setFunc = function(value) QOL.SV().lootHistGroup = value; QOL.RefreshLootHistory() end },
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_WHEN_IT_SHOWS), sub = true },
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_SHOW_THE_WINDOW),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_ALWAYS_UP_ALL_THE_TIME_BEHIND),
          choices = { GetString(SI_LIBFURY_W_ALWAYS), GetString(SI_FURYSQUALITYOFLIFE_OUT_IN_THE_WORLD) }, choicesValues = { "always", "world" },
          disabled = function() return not QOL.SV().lootHist end,
          getFunc = function() return QOL.SV().lootHistWhere end,
          setFunc = function(value) QOL.SV().lootHistWhere = value; QOL.RefreshLootHistory() end, default = "always" },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_HIDE_THE_GAME_S_OWN_LOOT), default = false,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_TURNS_OFF_THE_GAME_S_LOOT),
          getFunc = function() return QOL.GameLootListHidden() end,
          setFunc = function(value) QOL.HideGameLootList(value) end },
        { type = "header", name = GetString(SI_LIBFURY_W_LOOK), sub = true },
        { type = "slider", name = GetString(SI_FURYSQUALITYOFLIFE_LINES_TO_KEEP),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_THE_WINDOW_AND_THE_SAVED_LIST),
          min = 50, max = 1000, step = 50,
          disabled = function() return not QOL.SV().lootHist end,
          getFunc = function() return QOL.SV().lootHistLines end,
          setFunc = function(value) QOL.SetLootHistLines(value) end, default = 200 },
        { type = "slider", name = GetString(SI_FURYSQUALITYOFLIFE_TEXT_SIZE),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_THE_SIZE_OF_THE_TEXT_IN),
          min = 10, max = 20, step = 1,
          disabled = function() return not QOL.SV().lootHist end,
          getFunc = function() return QOL.SV().lootHistFont end,
          setFunc = function(value) QOL.SV().lootHistFont = value; QOL.RefreshLootHistory() end, default = 12 },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_TIME_ON_EACH_LINE), default = true,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_PUTS_THE_TIME_YOU_GOT_IT),
          disabled = function() return not QOL.SV().lootHist end,
          getFunc = function() return QOL.SV().lootHistTime end,
          setFunc = function(value) QOL.SV().lootHistTime = value end },
        { type = "slider", name = GetString(SI_FURYSQUALITYOFLIFE_BACKGROUND),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_HOW_DARK_THE_WINDOW_S_BACKGROUND),
          min = 0, max = 100, step = 5,
          disabled = function() return not QOL.SV().lootHist end,
          getFunc = function() return QOL.SV().lootHistAlpha end,
          setFunc = function(value) QOL.SV().lootHistAlpha = value; QOL.RefreshLootHistory() end, default = 70 },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_LOCK_THE_WINDOW), default = false,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_STOPS_MOVING_AND_RESIZING_THE_WINDOW),
          disabled = function() return not QOL.SV().lootHist end,
          getFunc = function() return QOL.SV().lootHistLock end,
          setFunc = function(value) QOL.SV().lootHistLock = value; QOL.RefreshLootHistory() end },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_RESET_WINDOW_SPOT),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_PUTS_THE_WINDOW_BACK_IN_ITS),
          disabled = function() return not QOL.SV().lootHist end,
          func = function() QOL.ResetLootHistSpot() end },
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_OTHER_ADDONS), text = GetString(SI_FURYSQUALITYOFLIFE_IF_YOU_HAVE_AN_ADDON_THAT) },

        -- 2026.12.20.01: Group finder window (GroupFinder.lua)
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_GF_BOX), state = On("gf") },
        { type = "description", text = GetString(SI_FURYSQUALITYOFLIFE_GF_DESC) },
        Cmd(SI_FURYSQUALITYOFLIFE_GF_SLASH),   -- 2026.12.22.07: the command, seen while setting up
        Switch("gf", GetString(SI_FURYSQUALITYOFLIFE_GF_SWITCH), GetString(SI_FURYSQUALITYOFLIFE_GF_SWITCH_TIP), function()
            QOL.SV().gfShown = true
            QOL.RefreshGroupFinder()
        end),
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_WHAT_IT_SHOWS), sub = true },
        { type = "description", text = GetString(SI_FURYSQUALITYOFLIFE_GF_CATEGORIES_NOTE) },
        { gfCategoryTicks = true },
        GFCheck("gfAllRoles", GetString(SI_FURYSQUALITYOFLIFE_GF_ALL_ROLES), GetString(SI_FURYSQUALITYOFLIFE_GF_ALL_ROLES_TIP), true, QOL.GroupFinderResearch),
        GFCheck("gfHideCP", GetString(SI_FURYSQUALITYOFLIFE_GF_HIDE_CP), GetString(SI_FURYSQUALITYOFLIFE_GF_HIDE_CP_TIP), false, QOL.GroupFinderResearch),
        GFCheck("gfWords", GetString(SI_FURYSQUALITYOFLIFE_GF_WORDS), GetString(SI_FURYSQUALITYOFLIFE_GF_WORDS_TIP), true, QOL.GroupFinderResearch),
        { type = "editbox", name = GetString(SI_FURYSQUALITYOFLIFE_GF_WORD_LIST),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_GF_WORD_LIST_TIP),
          disabled = function() return not QOL.SV().gf or not QOL.SV().gfWords end,
          getFunc = function() return QOL.GroupFinderWords() end,
          setFunc = function(value) QOL.SetGroupFinderWords(value) end,
          default = GetString(SI_FURYSQUALITYOFLIFE_GF_WORDS_DEFAULT) },
        GFCheck("gfMarks", GetString(SI_FURYSQUALITYOFLIFE_GF_MARKS), GetString(SI_FURYSQUALITYOFLIFE_GF_MARKS_TIP), true, QOL.GroupFinderResearch),
        GFCheck("gfTipName", GetString(SI_FURYSQUALITYOFLIFE_GF_TIP_NAME), GetString(SI_FURYSQUALITYOFLIFE_GF_TIP_NAME_TIP), true),
        gfHidden.drop, gfHidden.button,
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_WHEN_IT_SHOWS), sub = true },
        GFCheck("gfHideInstance", GetString(SI_FURYSQUALITYOFLIFE_GF_HIDE_INSTANCE), GetString(SI_FURYSQUALITYOFLIFE_GF_HIDE_INSTANCE_TIP), false, QOL.RefreshGroupFinder),
        { type = "description", text = GetString(SI_FURYSQUALITYOFLIFE_GF_ALWAYS_HIDDEN) },
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_GF_ALERTS_AND_JOINING), sub = true },
        GFCheck("gfWatch", GetString(SI_FURYSQUALITYOFLIFE_GF_WATCH), GetString(SI_FURYSQUALITYOFLIFE_GF_WATCH_TIP), true),
        gfWatched.drop, gfWatched.button,
        GFCheck("gfWatchBoss", GetString(SI_FURYSQUALITYOFLIFE_GF_WATCH_BOSS), GetString(SI_FURYSQUALITYOFLIFE_GF_WATCH_BOSS_TIP), false),
        { type = "editbox", name = GetString(SI_FURYSQUALITYOFLIFE_GF_WHISPER_TEXT),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_GF_WHISPER_TEXT_TIP),
          disabled = function() return not QOL.SV().gf end,
          getFunc = function() return QOL.GroupFinderWhisper() end,
          setFunc = function(value) QOL.SetGroupFinderWhisper(value) end,
          default = GetString(SI_FURYSQUALITYOFLIFE_GF_WHISPER_DEFAULT) },
        GFCheck("gfGearCheck", GetString(SI_FURYSQUALITYOFLIFE_GF_GEAR_CHECK), GetString(SI_FURYSQUALITYOFLIFE_GF_GEAR_CHECK_TIP), false),
        GFCheck("gfTools", GetString(SI_FURYSQUALITYOFLIFE_GF_TOOLS), GetString(SI_FURYSQUALITYOFLIFE_GF_TOOLS_TIP), true),
        { type = "header", name = GetString(SI_LIBFURY_W_LOOK), sub = true },
        GFCheck("gfVetButton", GetString(SI_FURYSQUALITYOFLIFE_GF_VET_BUTTON), GetString(SI_FURYSQUALITYOFLIFE_GF_VET_BUTTON_TIP), true, QOL.RefreshGroupFinder),
        GFCheck("gfBlink", GetString(SI_FURYSQUALITYOFLIFE_GF_BLINK), GetString(SI_FURYSQUALITYOFLIFE_GF_BLINK_TIP), false, QOL.RefreshGroupFinder),
        GFCheck("gfGrow", GetString(SI_FURYSQUALITYOFLIFE_GF_GROW), GetString(SI_FURYSQUALITYOFLIFE_GF_GROW_TIP), true),
        { type = "slider", name = GetString(SI_FURYSQUALITYOFLIFE_GF_ROWS),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_GF_ROWS_TIP),
          min = 3, max = 30, step = 1,
          disabled = function() return not QOL.SV().gf end,
          getFunc = function() return QOL.SV().gfRows end,
          setFunc = function(value) QOL.SV().gfRows = value; QOL.RefreshGroupFinder() end, default = 15 },
        GFCheck("gfLock", GetString(SI_FURYSQUALITYOFLIFE_LOCK_THE_WINDOW), GetString(SI_FURYSQUALITYOFLIFE_GF_LOCK_TIP), false),
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_RESET_WINDOW_SPOT),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_GF_RESET_SPOT_TIP),
          disabled = function() return not QOL.SV().gf end,
          func = function() QOL.ResetGroupFinderSpot() end },
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_GF_BLACKLIST_HEAD), sub = true },
        gfBlack.drop, gfBlack.button,
        { type = "description", text = GetString(SI_FURYSQUALITYOFLIFE_GF_BLACKLIST_NOTE) },
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_GF_KEYS), text = GetString(SI_FURYSQUALITYOFLIFE_GF_KEYS_NOTE) },
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_OTHER_ADDONS), text = GetString(SI_FURYSQUALITYOFLIFE_IF_YOU_HAVE_AN_ADDON_THAT) },

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_CLOSE_BOOKS), state = On("booksClose", "motifBooksClose") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_BOOKS_NOTES_AND_LETTERS_YOU_OPEN_2) },
        Switch("booksClose", GetString(SI_FURYSQUALITYOFLIFE_CLOSE_BOOKS_AT_ONCE),
            GetString(SI_FURYSQUALITYOFLIFE_CLOSES_BOOKS_NOTES_AND_LETTERS_YOU), QOL.RefreshBooks),

        -- 2026.12.22.02: Close motif books is part of this box (it was a box of its own)
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_CLOSE_MOTIF_BOOKS), sub = true },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOU_LEARN_A_CRAFTING_MOTIF_2) },
        Switch("motifBooksClose", GetString(SI_FURYSQUALITYOFLIFE_CLOSE_MOTIF_BOOKS_AT_ONCE),
            GetString(SI_FURYSQUALITYOFLIFE_CLOSES_THE_BOOK_PAGE_THAT_OPENS), QOL.RefreshMotifBooks),
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_OTHER_ADDONS), text = GetString(SI_FURYSQUALITYOFLIFE_IF_YOU_HAVE_AN_ADDON_THAT) },

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_CONTAINERS_2), state = On("openAll", "bonusOpen") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_A_BUTTON_ON_THE_INVENTORY_SCREEN_UNDER) },
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_OPENALL_OPEN_EVERY_CONTAINER_IN),   -- 2026.12.22.07: the command, seen while setting up
        Switch("openAll", GetString(SI_FURYSQUALITYOFLIFE_OPEN_ALL_BUTTON),
            GetString(SI_FURYSQUALITYOFLIFE_SHOWS_OPEN_ALL_UNDER_YOUR_WEAPONS), QOL.RefreshOpenAllButtons),
        { type = "slider", name = GetString(SI_FURYSQUALITYOFLIFE_STOP_WHEN_FREE_BAG_SLOTS_DROP),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_OPEN_ALL_FILLET_ALL_AND_AUTO),
          min = 0, max = 20, step = 1,
          getFunc = function() return QOL.SV().openAllSlots end,
          setFunc = function(value) QOL.SV().openAllSlots = value end,
          default = 5 },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_OPEN_ALL_2),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_OPENS_EVERY_CONTAINER_IN_YOUR_BAG),
          func = function() QOL.OpenAll() end },
        -- 2026.12.14.10: bonus containers as they land (idea from Kyzderp's Derps)
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_BONUS_CONTAINERS_2), sub = true },
        Switch("bonusOpen", GetString(SI_FURYSQUALITYOFLIFE_OPEN_BONUS_CONTAINERS_AS_THEY_LAND_2),
            GetString(SI_FURYSQUALITYOFLIFE_EACH_CONTAINER_TICKED_BELOW_IS_OPENED), QOL.RefreshAutoBonus),
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_CROW_TOUCHED_CLOCKWORK_COFFER), default = true,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN),
          disabled = function() return not QOL.SV().bonusOpen end,
          getFunc = function() return QOL.SV().bonusCrow ~= false end,
          setFunc = function(value) QOL.SV().bonusCrow = value end },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_MIRRI_S_HIDDEN_TREASURE_BAG), default = true,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN),
          disabled = function() return not QOL.SV().bonusOpen end,
          getFunc = function() return QOL.SV().bonusMirri ~= false end,
          setFunc = function(value) QOL.SV().bonusMirri = value end },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_PELINAL_S_BOON_BOX), default = true,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN),
          disabled = function() return not QOL.SV().bonusOpen end,
          getFunc = function() return QOL.SV().bonusPelinal ~= false end,
          setFunc = function(value) QOL.SV().bonusPelinal = value end },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_TOXIN_SATCHEL), default = true,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN),
          disabled = function() return not QOL.SV().bonusOpen end,
          getFunc = function() return QOL.SV().bonusToxin ~= false end,
          setFunc = function(value) QOL.SV().bonusToxin = value end },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_WET_GUNNY_SACK), default = true,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN),
          disabled = function() return not QOL.SV().bonusOpen end,
          getFunc = function() return QOL.SV().bonusGunny ~= false end,
          setFunc = function(value) QOL.SV().bonusGunny = value end },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_ZENITHAR_S_BOUNTY), default = true,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN),
          disabled = function() return not QOL.SV().bonusOpen end,
          getFunc = function() return QOL.SV().bonusBounty ~= false end,
          setFunc = function(value) QOL.SV().bonusBounty = value end },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_ZENITHAR_S_DELIGHTFUL_PARCEL), default = true,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN),
          disabled = function() return not QOL.SV().bonusOpen end,
          getFunc = function() return QOL.SV().bonusParcel ~= false end,
          setFunc = function(value) QOL.SV().bonusParcel = value end },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_OPEN_THEM_NOW),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_OPENS_THE_TICKED_BONUS_CONTAINERS_IN),
          func = function() QOL.OpenBonusNow() end },
        { type = "description", title = GetString(SI_FURYSQUALITYOFLIFE_OTHER_ADDONS), text = GetString(SI_FURYSQUALITYOFLIFE_IF_YOU_HAVE_AN_ADDON_THAT) },

        -- 2026.12.22.04: Albert's ask (CraftOrder.lua); a button only, nothing runs until pressed
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ORDER) },
        { type = "description", text = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_DESC) },
        Cmd(SI_FURYSQUALITYOFLIFE_CRAFT_SLASH),   -- 2026.12.22.07: the command, seen while setting up
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_OPEN),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_OPEN_TIP),
          func = function() QOL.ToggleCraftOrder() end },

        -- 2026.12.22.09 (Albert: "I would like this in QoL"): LibFury's gear sets, carry kits and groups,
        -- the same list as Fury's Armory Toolset. The three switches under it are shared with it.
        { type = "header", name = GetString(SI_LIBFURY_GEAR_BOX), state = On("gearSets") },
        { type = "description", text = GetString(SI_LIBFURY_GEAR_BOX_TIP) },
        Switch("gearSets", GetString(SI_LIBFURY_GEAR_BOX), GetString(SI_LIBFURY_GEAR_BOX_TIP), QOL.RefreshGearSets),
        { type = "checkbox", name = GetString(SI_LIBFURY_GEAR_OPT_SIDE), tooltip = GetString(SI_LIBFURY_GEAR_OPT_SIDE_TIP), default = false,
          disabled = function() return not QOL.GearSetsOn() end,
          getFunc = function() return LibFury.Gear.Opts().side == true end,
          setFunc = function(value) LibFury.Gear.SetOpt("side", value) end },
        { type = "checkbox", name = GetString(SI_LIBFURY_GEAR_OPT_BAG), tooltip = GetString(SI_LIBFURY_GEAR_OPT_BAG_TIP), default = false,
          disabled = function() return not QOL.GearSetsOn() end,
          getFunc = function() return LibFury.Gear.Opts().bagSide == true end,
          setFunc = function(value) LibFury.Gear.SetOpt("bagSide", value) end },
        { type = "checkbox", name = GetString(SI_LIBFURY_GEAR_OPT_MENU), default = false,
          tooltip = LibFury.Gear.MenuReady() and GetString(SI_LIBFURY_GEAR_OPT_MENU_TIP)
              or GetString(SI_LIBFURY_GEAR_OPT_MENU_TIP) .. "\n\n" .. GetString(SI_LIBFURY_GEAR_OPT_MENU_NEEDS),
          disabled = function() return not QOL.GearSetsOn() or not LibFury.Gear.MenuReady() end,
          getFunc = function() return LibFury.Gear.Opts().menu == true end,
          setFunc = function(value) LibFury.Gear.SetOpt("menu", value) end },
        { type = "description", text = GetString(SI_LIBFURY_GEAR_OPT_KEYS) },

        -- 2026.12.18.08: Albert's ask; writ ids as WritWorthy lists them (credited on the ESOUI page only)
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_DESTROY_EVENT_WRITS_2), state = On("destroyWrits") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_A_BUTTON_ON_THE_INVENTORY_SCREEN_4) },
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_DESTROYWRITS_DESTROY_EVERY_EVENT_WRIT),   -- 2026.12.22.07: the command, seen while setting up
        Switch("destroyWrits", GetString(SI_FURYSQUALITYOFLIFE_DESTROY_EVENT_WRITS_BUTTON),
            GetString(SI_FURYSQUALITYOFLIFE_SHOWS_DESTROY_EVENT_WRITS_UNDER_YOUR), QOL.RefreshOpenAllButtons),
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_DESTROY_EVENT_WRITS_NOW),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_DESTROYS_EVERY_EVENT_WRIT_IN_YOUR),
          func = function() QOL.DestroyEventWrits() end },

        -- 2026.12.22.11: Albert's ask (HouseEditor.lua, HouseEditorWindow.lua)
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_HE_TITLE), state = On("houseEditor") },
        { type = "description", text = GetString(SI_FURYSQUALITYOFLIFE_HE_DESC) },
        Cmd(SI_FURYSQUALITYOFLIFE_HE_SLASH),
        Switch("houseEditor", GetString(SI_FURYSQUALITYOFLIFE_HE_TITLE), GetString(SI_FURYSQUALITYOFLIFE_HE_SWITCH_TIP),
            function() QOL.RefreshHouseEditor(); QOL.RefreshSidePanel() end),
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_HE_WITH_EDITOR), default = true,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_HE_WITH_EDITOR_TIP),
          disabled = function() return not QOL.SV().houseEditor end,
          getFunc = function() return QOL.SV().heWithEditor ~= false end,
          setFunc = function(value) QOL.SV().heWithEditor = value end },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_HE_OPEN),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_HE_OPEN_TIP),
          func = function() QOL.ToggleHouseEditor() end },

        -- 2026.12.19.08: Albert's ask (HouseLights.lua); buttons only, nothing runs until pressed
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS) },
        { type = "description", text = GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_DESC) },
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_LIGHTS_TURN_ON_EVERY_LIGHT),   -- 2026.12.22.07: the command, seen while setting up
        { type = "description", text = GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_PANEL_NOTE) },   -- 2026.12.19.13
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_ON_NOW),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_ON_TIP),
          func = function() QOL.HouseLightsOn() end },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_OFF_NOW),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_OFF_TIP),
          func = function() QOL.HouseLightsOff() end },

        -- 2026.12.14.10: ideas from Kyzderp's Derps by Kyzeragon (credited on the ESOUI page only)
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_COMPANION_RAPPORT), state = On("rapportLines") },
        Switch("rapportLines", GetString(SI_FURYSQUALITYOFLIFE_SAY_IN_CHAT_WHEN_RAPPORT_CHANGES),
            GetString(SI_FURYSQUALITYOFLIFE_ONE_CHAT_LINE_EACH_TIME_YOUR_2), QOL.RefreshRapport),
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_SHOW_THE_NEW_TOTAL_AND_LEVEL), default = true,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_ADDS_YOUR_COMPANION_S_RAPPORT_NOW),
          disabled = function() return not QOL.SV().rapportLines end,
          getFunc = function() return QOL.SV().rapportTotal end,
          setFunc = function(value) QOL.SV().rapportTotal = value end },

        -- 2026.12.17.04: one switch per service, A to Z
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_SKIP_THE_FIRST_DIALOG),
          state = On("skipArmory", "skipBank", "skipDecon", "skipFence", "skipLaunder", "skipMerchant", "skipStable") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_OPENS_WHAT_A_PERSON_OFFERS_AT) },
        Switch("skipArmory", GetString(SI_ARMORY_TITLE), GetString(SI_FURYSQUALITYOFLIFE_ARMORY_ASSISTANTS_AND_ARMORY_STATIONS_OPEN), QOL.RefreshSkipDialog),
        Switch("skipBank", GetString(SI_BAG2), GetString(SI_FURYSQUALITYOFLIFE_BANKERS_AND_BANKER_ASSISTANTS_OPEN_YOUR), QOL.RefreshSkipDialog),
        Switch("skipDecon", GetString(SI_LIBFURY_W_DECONSTRUCT), GetString(SI_FURYSQUALITYOFLIFE_DECONSTRUCTION_ASSISTANTS_OPEN_DECONSTRUCTION_AT), QOL.RefreshSkipDialog),
        Switch("skipFence", GetString(SI_FURYSQUALITYOFLIFE_FENCE), GetString(SI_FURYSQUALITYOFLIFE_FENCES_OPEN_THEIR_STORE_AT_ONCE), QOL.RefreshSkipDialog),
        Switch("skipLaunder", GetString(SI_ITEM_ACTION_LAUNDER), GetString(SI_FURYSQUALITYOFLIFE_FENCES_OPEN_THE_LAUNDER_WINDOW_AT), QOL.RefreshSkipDialog),
        Switch("skipMerchant", GetString(SI_FURYSQUALITYOFLIFE_MERCHANT), GetString(SI_FURYSQUALITYOFLIFE_MERCHANTS_AND_MERCHANT_ASSISTANTS_OPEN_THEIR), QOL.RefreshSkipDialog),
        Switch("skipStable", GetString(SI_FURYSQUALITYOFLIFE_STABLES), GetString(SI_FURYSQUALITYOFLIFE_STABLE_MASTERS_OPEN_THE_STABLE_AT), QOL.RefreshSkipDialog),

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_TOME_CHALLENGES), state = On("tomeClaim") },
        Switch("tomeClaim", GetString(SI_FURYSQUALITYOFLIFE_CLAIM_TOME_POINTS_AT_ONCE),
            GetString(SI_FURYSQUALITYOFLIFE_WHEN_A_TAMRIEL_TOMES_CHALLENGE_IS), QOL.RefreshTome),

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_GEAR_CHECK), state = On("gearCheck") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOU_ARRIVE_IN_A_GROUP_3) },
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_GEARCHECK_CHECK_YOUR_GEAR_NOW),   -- 2026.12.22.07: the command, seen while setting up
        Switch("gearCheck", GetString(SI_FURYSQUALITYOFLIFE_CHECK_MY_GEAR_WHEN_I_ARRIVE),
            GetString(SI_FURYSQUALITYOFLIFE_CHECKS_WHAT_IS_TICKED_BELOW_A), QOL.RefreshGearCheck),
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_ALSO_WHEN_THE_QUEUE_POPS), default = true,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_ALSO_CHECKS_WHEN_THE_GROUP_FINDER),
          disabled = function() return not QOL.SV().gearCheck end,
          getFunc = function() return QOL.SV().gearOnQueue end,
          setFunc = function(value) QOL.SV().gearOnQueue = value end },
        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_WHAT_IT_CHECKS), sub = true },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_EMPTY_GEAR_SLOTS), default = true,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_AN_ARMOR_JEWELRY_OR_WEAPON_SLOT),
          disabled = function() return not QOL.SV().gearCheck end,
          getFunc = function() return QOL.SV().gearEmpty end,
          setFunc = function(value) QOL.SV().gearEmpty = value end },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_SETS_SHORT_OR_OVER), default = true,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_A_SET_SHORT_OF_ITS_FULL),
          disabled = function() return not QOL.SV().gearCheck end,
          getFunc = function() return QOL.SV().gearSets end,
          setFunc = function(value) QOL.SV().gearSets = value end },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_ONE_MONSTER_PIECE_IS_FINE), default = false,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_TICK_IT_IF_YOU_WEAR_A),
          disabled = function() return not (QOL.SV().gearCheck and QOL.SV().gearSets) end,
          getFunc = function() return QOL.SV().gearOneMonster end,
          setFunc = function(value) QOL.SV().gearOneMonster = value end },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_NO_MUNDUS_STONE), default = true,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_NO_MUNDUS_STONE_BOON_ON_YOU),
          disabled = function() return not QOL.SV().gearCheck end,
          getFunc = function() return QOL.SV().gearMundus end,
          setFunc = function(value) QOL.SV().gearMundus = value end },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_ARMOR_WEIGHT_FOR_MY_ROLE), default = false,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_USES_YOUR_GROUP_FINDER_ROLE_TANK),
          disabled = function() return not QOL.SV().gearCheck end,
          getFunc = function() return QOL.SV().gearWeight end,
          setFunc = function(value) QOL.SV().gearWeight = value end },
        { type = "header", name = GetString(SI_LIBFURY_W_LOOK), sub = true },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_SHOW_IT_AS_A_POP_UP), default = true,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_ON_A_SMALL_POP_UP_WITH),
          disabled = function() return not QOL.SV().gearCheck end,
          getFunc = function() return QOL.SV().gearPopup end,
          setFunc = function(value) QOL.SV().gearPopup = value end },
        { type = "button", name = GetString(SI_FURYSQUALITYOFLIFE_CHECK_NOW),
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_CHECKS_YOUR_GEAR_NOW_WHEREVER_YOU),
          func = function() QOL.GearCheckNow() end },

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_QUEST_TRACKER_IN_TRIALS), state = On("trackerHide") },
        Switch("trackerHide", GetString(SI_FURYSQUALITYOFLIFE_HIDE_THE_QUEST_TRACKER_IN_TRIALS),
            GetString(SI_FURYSQUALITYOFLIFE_HIDES_THE_QUEST_TRACKER_TOP_RIGHT_2), QOL.RefreshQuestTracker),
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_IN_GROUP_DUNGEONS_AND_ARENAS_TOO), default = false,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_ALSO_HIDES_IT_IN_GROUP_DUNGEONS),
          disabled = function() return not QOL.SV().trackerHide end,
          getFunc = function() return QOL.SV().trackerDungeons end,
          setFunc = function(value) QOL.SV().trackerDungeons = value; QOL.RefreshQuestTracker() end },

        { type = "header", name = GetString(SI_FURYSQUALITYOFLIFE_QUICKSLOT_PICKER), state = On("quickPicker") },
        { type = "description",
          text = GetString(SI_FURYSQUALITYOFLIFE_SMALL_BOXES_ON_THE_GAME_SCREEN_2) },
        Switch("quickPicker", GetString(SI_FURYSQUALITYOFLIFE_SHOW_THE_QUICKSLOT_PICKER), GetString(SI_FURYSQUALITYOFLIFE_SHOWS_THE_QUICKSLOT_PICKER_ON_THE), QOL.RefreshQuickPicker),
        { type = "dropdown", name = GetString(SI_FURYSQUALITYOFLIFE_DIRECTION), tooltip = GetString(SI_FURYSQUALITYOFLIFE_TWO_COLUMNS_THAT_RUN_UP_AND),
          choices = { GetString(SI_FURYSQUALITYOFLIFE_SIDE_BY_SIDE), GetString(SI_FURYSQUALITYOFLIFE_UP_AND_DOWN) }, choicesValues = { "across", "down" },
          disabled = function() return not QOL.SV().quickPicker end,
          getFunc = function() return QOL.SV().quickDirection end,
          setFunc = function(value) QOL.SV().quickDirection = value; QOL.RefreshQuickPicker() end,
          default = "down" },
        { type = "slider", name = GetString(SI_LIBFURY_W_SIZE), tooltip = GetString(SI_FURYSQUALITYOFLIFE_HOW_BIG_EACH_BOX_IS_IN),
          min = 28, max = 64, step = 2,
          disabled = function() return not QOL.SV().quickPicker end,
          getFunc = function() return QOL.SV().quickSize end,
          setFunc = function(value) QOL.SV().quickSize = value; QOL.RefreshQuickPicker() end,
          default = 40 },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_HIDE_EMPTY_WHEEL_SLOTS), default = true,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_ON_ONLY_THE_SLOTS_THAT_HOLD),
          disabled = function() return not QOL.SV().quickPicker end,
          getFunc = function() return QOL.SV().quickHideEmpty end,
          setFunc = function(value) QOL.SV().quickHideEmpty = value; QOL.RefreshQuickPicker() end },
        { type = "checkbox", name = GetString(SI_FURYSQUALITYOFLIFE_ONLY_IN_GROUP_DUNGEONS_TRIALS_AND), default = false,
          tooltip = GetString(SI_FURYSQUALITYOFLIFE_ON_THE_BOXES_ONLY_SHOW_IN),
          disabled = function() return not QOL.SV().quickPicker end,
          getFunc = function() return QOL.SV().quickInstances end,
          setFunc = function(value) QOL.SV().quickInstances = value; QOL.RefreshQuickPicker() end },
    }
    QOL.GameSettingsOptions(options)
    for _, option in ipairs(QOL.Theme.ChatOptions()) do options[#options + 1] = option end   -- 2026.12.11: Chat messages box
    for _, option in ipairs(QOL.Theme.ThemeOptions()) do options[#options + 1] = option end   -- 2026.12.19.05: Theme box
    -- 1.0.48: every feature (a box with On/Off) and its first switch, for the Start here walkthrough.
    QOL.walkFeatures = {}
    local feature
    for _, option in ipairs(options) do
        if option.type == "header" and not option.sub then
            feature = nil
            if option.state then
                feature = { name = option.name, state = option.state }
                QOL.walkFeatures[#QOL.walkFeatures + 1] = feature
            end
        elseif option.type == "checkbox" and feature and not feature.switch then
            feature.switch = option
        end
    end
    for index, option in ipairs(options) do   -- 2026.12.20.01: the Group finder category ticks
        if option.gfCategoryTicks then
            table.remove(options, index)
            for k, tick in ipairs(GFCategoryTicks()) do table.insert(options, index + k - 1, tick) end
            break
        end
    end
    options = Boxes(Grouped(options))   -- in six groups
    QOL.Theme.MoreOptions(options)
    LAM:RegisterOptionControls("FurysQualityOfLife_Settings", options)
    QOL.Theme.StylePanel(panel)   -- 1.0.17: glyph and Prose Antique title
    -- 1.0.22: the main window, Start here and these settings in one (LibFury, T.SettingsWindow).
    -- It is filled from this same list, so both always hold the same settings.
    local about, overview = QOL.StartGuide()
    QOL.settingsWindow = QOL.Theme.SettingsWindow(options, {
        panel = panel, title = QOL.title, version = QOL.version,
        about = about, overview = overview,
        start = function() QOL.ShowWalkthrough() end,   -- 1.0.48: Start here opens the walkthrough (LibFury 1.0.3)
        startTip = GetString(SI_FURYSQUALITYOFLIFE_NEW_HERE_A_SHORT_GUIDE_THROUGH),
        gear = function() QOL.OpenSettings() end,
        gearTip = GetString(SI_FURYSQUALITYOFLIFE_THE_SAME_SETTINGS_IN_THE_GAME),
    })
    -- 2026.12.21.04 (ESO Profiler: the first open took about 0.2 s): made ahead of time, hidden,
    -- once you stand idle after login (LibFury).
    QOL.settingsWindow:Prebuild()
end

-- The game's own settings page (Settings > Addons > Fury's Quality of Life): the main window's gear,
-- /qol settings, the Command Center tiles and the sidebar.
function QOL.OpenSettings()
    QOL.HideStart()
    LibAddonMenu2:OpenToPanel(panel)
end

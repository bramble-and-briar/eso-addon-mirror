-- Fury's Quality of Life - side panel (one Assistant and one Companion button, load fix, Tools button, Emotes button, buttons A to Z).
-- Idea from Bandits User Interface by secretrob and Hoft (credited on the ESOUI page and in the
-- README). Our own code.
-- A seventh, House lights, between Emotes and Role, only in a house where you may
-- change the lights. An eighth, QoL Features (a menu of this addon's windows).

local QOL = FurysQualityOfLife
QOL.sideInner = {}   -- what the Side panel files share
local I = QOL.sideInner
local PREFIX = "FurysQualityOfLife_SidePanel"

local SIZE = 31                  -- 30% smaller (was 44, gap 6, pad 7)
local GAP = 4
local PAD = 5
local DIM = 0.35
local PLAYER = GAMEPLAY_ACTOR_CATEGORY_PLAYER
local buttons = {}

local function Bold(text)
    return "|c" .. QOL.Theme.HEX.BLUE .. text .. "|r"
end

-- Buttons
-- With a parent the button belongs to a little menu: the menu places it, and it is not one of the bar's own.
local function MakeButton(index, onClick, tip, parent)
    local T = QOL.Theme
    local name = PREFIX .. "Button" .. index
    local button = WINDOW_MANAGER:CreateControl(name, parent or I.piece.body, CT_BUTTON)
    button:SetDimensions(SIZE, SIZE)   -- placed by Layout (a button can be hidden)
    local frame = T.Rect(name .. "Frame", button, T.EDGE, DL_BACKGROUND, 1)
    frame:SetAnchorFill(button)
    local back = T.Rect(name .. "Back", button, T.PANEL, DL_BACKGROUND, 2)
    back:SetAnchor(TOPLEFT, button, TOPLEFT, 1, 1)
    back:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -1, -1)
    local icon = WINDOW_MANAGER:CreateControl(name .. "Icon", button, CT_TEXTURE)
    icon:SetAnchor(TOPLEFT, button, TOPLEFT, 3, 3)
    icon:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -3, -3)
    icon:SetDrawLevel(3)
    local entry = { control = button, frame = frame, icon = icon }
    button:SetHandler("OnMouseEnter", function(self)
        T.Paint(frame, T.VIOLET)
        T.ShowTip(self, tip(entry))
    end)
    button:SetHandler("OnMouseExit", function()
        T.Paint(frame, T.EDGE)
        T.HideTip()
    end)
    button:SetHandler("OnClicked", function(self)
        if I.piece.Moving() then return end
        onClick(entry, self)
    end)
    if parent then return entry end
    I.piece.DragFrom(button)
    buttons[#buttons + 1] = entry
    return entry
end

-- Assistant and Companion buttons: the icon of the one you have out; click for a menu of every one you
-- own (read from the game's collections, so new ones show up by themselves). Pick one to summon it;
-- picking the one that is out sends it away.
local function BackToGame()
    if QOL.IsMoving and QOL.IsMoving() then return end
    QOL.Theme.BackToGame()
end

local function Picker(categoryType, title, noneIcon, noneText)
    local picker = {}
    function picker.Out()
        if categoryType == COLLECTIBLE_CATEGORY_TYPE_COMPANION then
            if not (HasActiveCompanion() or HasPendingCompanion()) then return 0 end
            local id = GetCompanionCollectibleId(GetActiveCompanionDefId())
            if id ~= 0 then return id end
        end
        return GetActiveCollectibleByType(categoryType, PLAYER)
    end
    function picker.Owned()
        local list = {}
        for i = 1, GetTotalCollectiblesByCategoryType(categoryType) do
            local id = GetCollectibleIdFromType(categoryType, i)
            if id and id ~= 0 and IsCollectibleUnlocked(id) then
                list[#list + 1] = { id = id, name = zo_strformat("<<1>>", GetCollectibleName(id)) }
            end
        end
        table.sort(list, function(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end)   -- A to Z
        return list
    end
    function picker.Paint(entry)
        local out = picker.Out()
        if out ~= 0 then
            entry.icon:SetTexture(GetCollectibleIcon(out))
        else
            entry.icon:SetTexture(noneIcon)
        end
        entry.control:SetAlpha(#picker.Owned() > 0 and 1 or DIM)
    end
    function picker.Tip()
        local out = picker.Out()
        local text = Bold(title)
        if out ~= 0 then
            text = text .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_OUT_NOW_NAME), GetCollectibleName(out))
        else
            text = text .. GetString(SI_FURYSQUALITYOFLIFE_NONE_OUT)
        end
        if #picker.Owned() == 0 then return text .. "\n" .. noneText end
        return text .. GetString(SI_FURYSQUALITYOFLIFE_CLICK_TO_PICK_ONE_PICKING_THE)
    end
    function picker.Click(_, control)
        local list = picker.Owned()
        if #list == 0 then return end
        QOL.Theme.HideTip()
        local out = picker.Out()
        ClearMenu()
        for _, item in ipairs(list) do
            local label = zo_iconTextFormat(GetCollectibleIcon(item.id), 24, 24, item.name)
            if item.id == out then
                label = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_NAME_SEND_AWAY), label)
            end
            AddMenuItem(label, function() UseCollectible(item.id, PLAYER); BackToGame() end)
        end
        ShowMenu(control)
    end
    return picker
end

-- Assistant button: the menu lists the KINDS you own (banker, merchant, ...). Picking a kind summons
-- your assistant of that kind (the one picked in the settings, else the first you own); picking the
-- kind that is out sends it away.
QOL.ASSISTANTS = {   -- A to Z
    { key = "armorer",   title = GetString(SI_FURYSQUALITYOFLIFE_ARMORER),   ids = { 9745, 10618, 11876, 13518 } },
    { key = "banker",    title = GetString(SI_FURYSQUALITYOFLIFE_BANKER),    ids = { 267, 6376, 8994, 9743, 11097, 12413 } },
    { key = "merchant",  title = GetString(SI_FURYSQUALITYOFLIFE_MERCHANT),  ids = { 301, 6378, 8995, 9744, 11059, 12414 } },
    { key = "ragpicker", title = GetString(SI_FURYSQUALITYOFLIFE_RAGPICKER_DECONSTRUCTION), ids = { 10184, 10617, 11877, 14018 } },
    { key = "smuggler",  title = GetString(SI_FURYSQUALITYOFLIFE_SMUGGLER_FENCE_AND_LAUNDER), ids = { 300, 14204 } },
}

local function OwnedOfKind(kind)
    local picked = QOL.SV()["panel_" .. kind.key]
    if picked and picked ~= 0 and IsCollectibleUnlocked(picked) then return picked end
    for _, id in ipairs(kind.ids) do
        if IsCollectibleUnlocked(id) then return id end
    end
    return nil
end

local ASSISTANT = Picker(COLLECTIBLE_CATEGORY_TYPE_ASSISTANT, GetString(SI_FURYSQUALITYOFLIFE_ASSISTANT),
    "/esoui/art/icons/mapkey/mapkey_bank.dds",
    GetString(SI_FURYSQUALITYOFLIFE_YOU_DON_T_OWN_AN_ASSISTANT))

-- The menu: one line per kind you own, then any owned assistant that is in none of the kinds.
function ASSISTANT.Click(_, control)
    local known, lines = {}, {}
    for _, kind in ipairs(QOL.ASSISTANTS) do
        for _, id in ipairs(kind.ids) do known[id] = true end
        local id = OwnedOfKind(kind)
        if id then lines[#lines + 1] = { id = id, name = kind.title } end
    end
    for _, item in ipairs(ASSISTANT.Owned()) do
        if not known[item.id] then lines[#lines + 1] = item end
    end
    if #lines == 0 then return end
    table.sort(lines, function(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end)   -- A to Z
    QOL.Theme.HideTip()
    local out = ASSISTANT.Out()
    ClearMenu()
    for _, line in ipairs(lines) do
        local label = zo_iconTextFormat(GetCollectibleIcon(line.id), 24, 24, line.name)
        if line.id == out then
            label = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_NAME_SEND_AWAY), label)
        end
        AddMenuItem(label, function() UseCollectible(line.id, PLAYER); BackToGame() end)
    end
    ShowMenu(control)
end

local assistantTip = ASSISTANT.Tip
function ASSISTANT.Tip()
    return assistantTip() .. GetString(SI_FURYSQUALITYOFLIFE_WHICH_BANKER_MERCHANT_AND_SO_ON)
end

local function ToolsPage()
    local index = GetCategoryInfoFromCollectibleId(GetAntiquityScryingToolCollectibleId())
    if not index then return nil end
    return ZO_COLLECTIBLE_DATA_MANAGER:GetCategoryDataByIndicies(index)
end

local function OwnedTools()
    local list = {}
    local page = ToolsPage()
    if not page then return list end
    for _, data in ipairs(page:GetAllCollectibleDataObjects({ ZO_CollectibleData.IsUnlocked })) do
        list[#list + 1] = { id = data:GetId(), name = data:GetFormattedName(), icon = data:GetIcon() }
    end
    table.sort(list, function(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end)   -- A to Z
    return list
end

local function ClickTools(_, control)
    local list = OwnedTools()
    if #list == 0 then return end
    QOL.Theme.HideTip()
    ClearMenu()
    for _, item in ipairs(list) do
        AddMenuItem(zo_iconTextFormat(item.icon, 24, 24, item.name), function()
            UseCollectible(item.id, PLAYER)
            BackToGame()
        end)
    end
    ShowMenu(control)
end

local function FeatureLines()
    local sv = QOL.SV()
    local onOff = GetString(IsEncounterLogEnabled() and SI_CHECK_BUTTON_ON or SI_CHECK_BUTTON_OFF)
    local list = {
        { name = GetString(SI_FURYSQUALITYOFLIFE_AUTO_INVITE), show = sv.autoInvite, run = QOL.ToggleAutoInvite },
        { name = GetString(SI_FURYSQUALITYOFLIFE_COMBAT_LOG) .. " (" .. onOff .. ")", show = true,
          run = function() QOL.ToggleCombatLog(); BackToGame() end },
        { name = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ORDER), show = true, run = QOL.ToggleCraftOrder },
        { name = GetString(SI_FURYSQUALITYOFLIFE_GF_BOX), show = sv.gf, run = QOL.ToggleGroupFinder },
        { name = GetString(SI_FURYSQUALITYOFLIFE_HE_TITLE), show = sv.houseEditor and QOL.ToggleHouseEditor ~= nil,
          run = function() QOL.ToggleHouseEditor() end },
        { name = GetString(SI_FURYSQUALITYOFLIFE_LEADS), show = sv.leads, run = QOL.ToggleLeads },
        { name = GetString(SI_FURYSQUALITYOFLIFE_LINK_GEAR), show = true, run = QOL.LinkGear },
        { name = GetString(SI_FURYSQUALITYOFLIFE_MOVE_MY_WINDOWS), show = true, run = QOL.StartMoving },
        { name = QOL.title, show = true, run = QOL.ToggleStart },
        { name = GetString(SI_FURYSQUALITYOFLIFE_RUN_SUMMARY), show = sv.runSummary, run = QOL.ToggleRunSummary },
        { name = GetString(SI_FURYSQUALITYOFLIFE_SURVEY_MAPS), show = sv.surveys, run = QOL.ToggleSurveys },
    }
    local shown = {}
    for _, line in ipairs(list) do
        if line.show then shown[#shown + 1] = line end
    end
    table.sort(shown, function(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end)   -- A to Z in every language
    return shown
end

I.PREFIX, I.SIZE, I.GAP, I.PAD, I.DIM, I.buttons, I.Bold, I.MakeButton = PREFIX, SIZE, GAP, PAD, DIM, buttons, Bold, MakeButton
I.BackToGame, I.Picker, I.ASSISTANT, I.ToolsPage, I.OwnedTools = BackToGame, Picker, ASSISTANT, ToolsPage, OwnedTools
I.ClickTools, I.FeatureLines = ClickTools, FeatureLines

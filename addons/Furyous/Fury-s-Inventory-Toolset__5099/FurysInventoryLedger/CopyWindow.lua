-- The Copy window: its pages and its two pickers.

local FIL = FurysInventoryLedger
local I = FIL.inner
local ContainerRows, BuildRows, BuildCopyLines, Paginate = I.ContainerRows, I.BuildRows, I.BuildCopyLines, I.Paginate

-- Copy window
local pages, copyPages, pageIndex, rowCount = {}, {}, 1, 0
local allRows = {}                 -- every row, before the two pickers narrow it
local copyFrom, copyType = nil, nil   -- chosen picker entries (nil = everything / all types)
local ALL_FROM, ALL_TYPES = GetString(SI_FURYSINVENTORYLEDGER_EVERYTHING_ON_THIS_PC), GetString(SI_FURYSINVENTORYLEDGER_ALL_ITEM_TYPES)

local function ShowPage()
    local win = FurysInventoryLedgerWindow
    local edit = win:GetNamedChild("EditBg"):GetNamedChild("Edit")
    edit:SetText(pages[pageIndex] or "")
    win:GetNamedChild("PageLabel"):SetText(zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_PAGE_OF), pageIndex, math.max(#pages, 1)))
    win:GetNamedChild("Prev"):SetEnabled(pageIndex > 1)
    win:GetNamedChild("Next"):SetEnabled(pageIndex < #pages)
end

-- The "List" picker: everything, this account, one character, or one kind of place.
local function FromChoices()
    local key = FIL.accountKey
    local list = { { name = ALL_FROM }, { name = GetString(SI_LIBFURY_W_THIS_ACCOUNT), col = 1, value = key } }
    local names = {}
    for _, ch in pairs(I.acct.chars) do names[#names + 1] = ch.name end
    table.sort(names)
    for _, name in ipairs(names) do list[#list + 1] = { name = name, col = 2, value = name } end
    for _, loc in ipairs({ "Bank", "Craft Bag", "House Storage", "Furniture Vault", "Placed in House" }) do
        list[#list + 1] = { name = FIL.PlaceText(loc), col = 3, value = loc }
    end
    -- Each saved guild bank on its own (they are never part of the other lists), so a bank of a guild
    -- you left can be copied before it is removed.
    local banks = {}
    for guildId, c in pairs(I.acct.guild or {}) do
        banks[#banks + 1] = { name = string.format(GetString(SI_FURYSINVENTORYLEDGER_GUILD_BANK_NAMED), c.container), guild = guildId }
    end
    table.sort(banks, function(a, b) return a.name < b.name end)
    for _, entry in ipairs(banks) do list[#list + 1] = entry end
    return list
end

local function RowsFrom(choice)
    if choice and choice.guild then
        local c = I.acct.guild and I.acct.guild[choice.guild]
        return c and ContainerRows(FIL.accountKey, c).rows or {}
    end
    if not choice or not choice.col then return allRows end
    local key, out = FIL.accountKey, {}
    for _, r in ipairs(allRows) do
        if r[1] == key and r[choice.col] == choice.value then out[#out + 1] = r end
    end
    return out
end

local function ApplyCopyFilter()
    local rows = RowsFrom(copyFrom)
    if copyType then
        local out = {}
        for _, r in ipairs(rows) do
            if r[8] == copyType then out[#out + 1] = r end
        end
        rows = out
    end
    rowCount = #rows
    pages, copyPages = Paginate(BuildCopyLines(rows))
    pageIndex = 1
    local win = FurysInventoryLedgerWindow
    local sepName = (I.SV.settings.sep == "comma") and (GetString(SI_FURYSINVENTORYLEDGER_COMMA_SEPARATED))
        or GetString(SI_FURYSINVENTORYLEDGER_COPIED_WITH_TABS_THE_MARKS_ARE)
    -- Not zo_strformat: it turns the "||" in sepName into "|", which the label then reads as the start of a color code.
    local parts = { ["1"] = LibFury.Num(rowCount), ["2"] = sepName, ["3"] = tostring(#pages) }
    local info = GetString(#pages > 1 and SI_FURYSINVENTORYLEDGER_ROWS_ON_PAGES_ON_EACH_PAGE
        or SI_FURYSINVENTORYLEDGER_ROWS_CLICK_SELECT_ALL_PRESS_CTRL):gsub("<<(%d)>>", parts)
    win:GetNamedChild("Info"):SetText(info)
    ShowPage()
end

-- List and Type are Fury drop-downs (LibFury): "List: Bank" with an arrow, and a ticked box in front
-- of the pick in the menu.
local function CopyDrop(name) return FIL.Theme.DropButton(FurysInventoryLedgerWindow:GetNamedChild(name)) end

-- The "Type" picker only offers item types that the chosen list really holds.
local function FillTypeCombo()
    local seen, types = {}, {}
    for _, r in ipairs(RowsFrom(copyFrom)) do
        local t = r[8]
        if t ~= "" and not seen[t] then seen[t] = true; types[#types + 1] = t end
    end
    table.sort(types)
    if copyType and not seen[copyType] then copyType = nil end
    local choices = { { id = "", label = ALL_TYPES } }
    for _, t in ipairs(types) do choices[#choices + 1] = { id = t, label = t } end
    FIL.Theme.SetDrop(CopyDrop("Type"), { prefix = GetString(SI_LIBFURY_W_TYPE), choices = choices, value = copyType or "", min = 200,
        tip = GetString(SI_FURYSINVENTORYLEDGER_WHICH_ITEM_TYPES_TO_LIST_ONLY),
        onPick = function(id) FIL.PickCopyType(id ~= "" and id or nil) end })
end

local function FillFromCombo()
    local choices, still, value = {}, false, 1
    local from = FromChoices()
    for i, choice in ipairs(from) do
        if copyFrom and copyFrom.name == choice.name then copyFrom, still, value = choice, true, i end
        choices[i] = { id = i, label = choice.name }
    end
    if not still then copyFrom = nil end
    FIL.Theme.SetDrop(CopyDrop("From"), { prefix = GetString(SI_FURYSINVENTORYLEDGER_LIST), choices = choices, value = value, min = 200,
        tip = GetString(SI_FURYSINVENTORYLEDGER_WHOSE_ITEMS_TO_LIST_EVERYTHING_THIS),
        onPick = function(id) FIL.PickCopyFrom(from[id]) end })
end

function FIL.PickCopyFrom(choice)
    copyFrom = choice
    FillFromCombo()
    FillTypeCombo()
    ApplyCopyFilter()
end

function FIL.PickCopyType(itemType)
    copyType = itemType
    FillTypeCombo()
    ApplyCopyFilter()
end

function FIL.OpenWindow()
    FIL.FlushPending()   -- the guarded one: never in combat, at a station or in a loading screen
    allRows = BuildRows()
    FillFromCombo()
    FillTypeCombo()
    ApplyCopyFilter()
    if FIL.copyResize then FIL.copyResize:Fit() end   -- saved size, inside the screen
    SCENE_MANAGER:Show(FIL.COPY_SCENE)
end

function FIL.ToggleCopy()
    if SCENE_MANAGER:IsShowing(FIL.COPY_SCENE) then
        SCENE_MANAGER:Hide(FIL.COPY_SCENE)
    else
        FIL.OpenWindow()
    end
end

function FIL.PrevPage() if pageIndex > 1 then pageIndex = pageIndex - 1; ShowPage() end end
function FIL.NextPage() if pageIndex < #pages then pageIndex = pageIndex + 1; ShowPage() end end

local copyBox
local function CopyBox(shown)
    if copyBox then return copyBox end
    local T = FIL.Theme
    copyBox = WINDOW_MANAGER:CreateControl("FurysInventoryLedgerWindowCopyBox", FurysInventoryLedgerWindow, CT_EDITBOX)
    copyBox:SetFont(FIL.Theme.Font(LibFury.FONT_18))
    copyBox:SetDimensions(1, 1)
    copyBox:SetAlpha(0)
    copyBox:SetAnchor(TOPLEFT, FurysInventoryLedgerWindow, TOPLEFT, 0, 0)
    copyBox:SetMultiLine(true)
    copyBox:SetNewLineEnabled(true)
    copyBox:SetMaxInputChars(32000)
    copyBox:SetHandler("OnFocusGained", function() T.Paint(shown, T.VIOLET) end)
    copyBox:SetHandler("OnFocusLost", function() T.Paint(shown, T.TEXT) end)
    copyBox:SetHandler("OnEscape", function(self) self:LoseFocus() end)
    return copyBox
end

function FIL.SelectAll()
    local edit = FurysInventoryLedgerWindow:GetNamedChild("EditBg"):GetNamedChild("Edit")
    local copy = copyPages[pageIndex]
    -- The text with the real tabs is selected when it differs from what the box shows.
    if copy and copy ~= pages[pageIndex] then
        local shown = edit
        edit = CopyBox(shown)
        edit:SetText(copy)
    end
    edit:TakeFocus()
    edit:SelectAll()
end

function FIL.CloseWindow()
    if SCENE_MANAGER:IsShowing(FIL.COPY_SCENE) then SCENE_MANAGER:Hide(FIL.COPY_SCENE) end
end

-- Each window is its own scene, so Esc closes it, the mouse cursor comes up with it,
-- and opening a game menu (settings, map, inventory) hides it.
function FIL.CreateScene(sceneName, control)
    local scene = ZO_Scene:New(sceneName, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    scene:AddFragment(ZO_SimpleSceneFragment:New(control))
end

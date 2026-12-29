-- Fury's Quality of Life - Group finder window, the tiny window on the HUD: its top row, its place on
-- the screen, the pop-up for watched groups, and drawing the rows (GroupFinderRows.lua).

local QOL = FurysQualityOfLife
local GF = QOL.GF
local S = QOL.SV
local Text, HasDifficulty, CategoryName, Label = GF.Text, GF.HasDifficulty, GF.CategoryName, GF.Label

local NAME, ROW_H, ICON, ROLES = GF.NAME, GF.ROW_H, GF.ICON, GF.ROLES

local ARROW = 12                  -- the small arrow beside the category icon
local HEAD_LEFT = 2 + ICON + ARROW + 4 + ICON + 4 + ICON + 5   -- top row, up to the groups-found number
local TOAST_MS = 20000           -- how long a watch-list pop-up stays
local BLINK_S = 1.2
local BLINK = ZO_ColorDef:New(0.63, 0.55, 1, 0.35)           -- a row or pop-up that wants a look

-- The game's own art for each category (its keyboard Group Finder has no per-category icons, so
-- these are the journal's quest-type icons, the same art the game uses for these kinds of places).
local CATEGORY_ICON = {
    [GROUP_FINDER_CATEGORY_ADVENTURE_ZONE] = "EsoUI/Art/Journal/journal_Quest_AdventureZone.dds",
    [GROUP_FINDER_CATEGORY_ARENA] = "EsoUI/Art/Icons/mapKey/mapKey_solo_dungeon.dds",
    [GROUP_FINDER_CATEGORY_CUSTOM] = "EsoUI/Art/LFG/LFG_indexIcon_groupFinder_up.dds",
    [GROUP_FINDER_CATEGORY_DUNGEON] = "EsoUI/Art/Journal/journal_Quest_Dungeon.dds",
    [GROUP_FINDER_CATEGORY_ENDLESS_DUNGEON] = "EsoUI/Art/Journal/journal_Quest_EndlessDungeon.dds",
    [GROUP_FINDER_CATEGORY_PVP] = "EsoUI/Art/Battlegrounds/Gamepad/gp_battlegrounds_tabIcon_deathmatch.dds",
    [GROUP_FINDER_CATEGORY_TRIAL] = "EsoUI/Art/Journal/journal_Quest_Trial.dds",
    [GROUP_FINDER_CATEGORY_ZONE] = "EsoUI/Art/Journal/journal_Quest_ZoneStory.dds",
}
local CATEGORY_FALLBACK = "EsoUI/Art/LFG/LFG_indexIcon_groupFinder_up.dds"
local NORMAL_ICON = "EsoUI/Art/LFG/LFG_normalDungeon_up.dds"
local VETERAN_ICON = "EsoUI/Art/LFG/LFG_veteranDungeon_up.dds"
local ROLE_ICON = {
    [LFG_ROLE_TANK] = "EsoUI/Art/LFG/LFG_icon_tank.dds",
    [LFG_ROLE_HEAL] = "EsoUI/Art/LFG/LFG_icon_healer.dds",
    [LFG_ROLE_DPS] = "EsoUI/Art/LFG/LFG_icon_dps.dds",
}

local Paint  -- below

local function Icon(parent, texture, size)
    local icon = WINDOW_MANAGER:CreateControl(nil, parent, CT_TEXTURE)
    icon:SetDimensions(size or ICON, size or ICON)
    icon:SetTexture(texture)
    icon:SetMouseEnabled(true)
    icon:SetDrawLevel(2)
    return icon
end

local function Hover(control)
    control:SetHandler("OnMouseEnter", function() control:SetAlpha(1) end, "FuryHover")
    control:SetHandler("OnMouseExit", function() control:SetAlpha(0.85) end, "FuryHover")
    control:SetAlpha(0.85)
end

-- Place and menus
-- Where the window sits: a corner point and its x, y. With "grow away from the edge" the corner
-- nearest the screen edge stays put, so new rows grow toward the middle of the screen.
function GF.Place()
    local spot = S().gfSpot or { point = TOPLEFT, x = 40, y = 220 }
    GF.win.top:ClearAnchors()
    GF.win.top:SetAnchor(spot.point, GuiRoot, TOPLEFT, spot.x, spot.y)
end

local function SaveSpot()
    local top = GF.win.top
    local left, upper, right, lower = top:GetLeft(), top:GetTop(), top:GetRight(), top:GetBottom()
    local point, x, y = TOPLEFT, left, upper
    if S().gfGrow then
        local bottomHalf = (upper + lower) / 2 > GuiRoot:GetHeight() / 2
        local rightHalf = (left + right) / 2 > GuiRoot:GetWidth() / 2
        if bottomHalf and rightHalf then point, x, y = BOTTOMRIGHT, right, lower
        elseif bottomHalf then point, x, y = BOTTOMLEFT, left, lower
        elseif rightHalf then point, x, y = TOPRIGHT, right, upper end
    end
    S().gfSpot = { point = point, x = zo_round(x), y = zo_round(y) }
    GF.Place()
end

local function ShowCategoryMenu()
    ClearMenu()
    for _, category in ipairs(GF.Categories()) do
        local icon = zo_iconFormat(CATEGORY_ICON[category] or CATEGORY_FALLBACK, 16, 16)
        local text = icon .. " " .. CategoryName(category)
        if category == S().gfCategory then text = QOL.Theme.VIOLET:Colorize(text) end
        AddMenuItem(text, function() QOL.GroupFinderCategory(category) end)
    end
    ShowMenu(GF.win.cat)
end

local function ShowRoleMenu()
    if not CanUpdateSelectedLFGRole() then return end
    ClearMenu()
    for _, role in ipairs(ROLES) do
        AddMenuItem(zo_iconTextFormat(ZO_GetKeyboardRoleIcon(role), 20, 20, GetString("SI_LFGROLE", role)), function()
            UpdateSelectedLFGRole(role)
            Paint()
            if not S().gfAllRoles then GF.Search() end
        end)
    end
    ShowMenu(GF.win.role)
end

-- The pop-up under the rows when a watched group posts
local function Toast()
    if GF.win.toast then return GF.win.toast end
    local toast = WINDOW_MANAGER:CreateControl(NAME .. "Toast", GF.win.top, CT_CONTROL)
    toast:SetHeight(ROW_H + 4)
    toast:SetMouseEnabled(true)
    toast:SetHidden(true)
    local bg = WINDOW_MANAGER:CreateControl(nil, toast, CT_TEXTURE)
    bg:SetAnchorFill(toast)
    bg:SetColor(BLINK:UnpackRGBA())
    local label = Label(toast)
    label:SetAnchor(LEFT, toast, LEFT, 6, 0)
    toast.label = label
    toast:SetHandler("OnMouseUp", function(_, button, upInside)
        if not upInside then return end
        toast:SetHidden(true)
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Toast")
        if button == MOUSE_BUTTON_INDEX_LEFT and toast.data then
            for _, d in ipairs(GF.rows) do
                if d.key == toast.data.key then GF.Apply(d) return end
            end
        end
    end)
    QOL.Theme.Tip(toast, GetString(SI_FURYSQUALITYOFLIFE_GF_TOAST_TIP))
    GF.win.toast = toast
    return toast
end

local function HideToast()
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Toast")
    if GF.win.toast then
        GF.win.toast:SetHidden(true)
        GF.Draw()
    end
end

function GF.ShowToast(d)
    local toast = Toast()
    toast.data = d
    local code = d.short ~= "" and string.format("[%s] ", d.short) or ""
    toast.label:SetText(Text(SI_FURYSQUALITYOFLIFE_GF_TOAST, code .. d.title))
    toast:SetHidden(false)
    if S().queueSound ~= "NONE" then PlaySound(SOUNDS[S().queueSound]) end
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Toast")
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Toast", TOAST_MS, HideToast)
end

-- Making the window
-- The window and the top row take no mouse; only the drag grip and the icons do, side by side, so
-- nothing sits under an icon to catch its clicks.
local function MakeTop()
    local top = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    GF.win.top = top
    top:SetClampedToScreen(true)
    top:SetMouseEnabled(false)
    top:SetDrawTier(DT_LOW)
    top:SetDrawLayer(DL_BACKGROUND)
    top:SetHidden(true)
    top:SetDimensions(200, ROW_H + 4)
    top:SetHandler("OnMoveStop", SaveSpot)
    return top
end

-- Shade behind the whole window so the text reads over any ground; the soft edge sits mostly
-- outside the text.
local function MakeShade(top)
    local bg = WINDOW_MANAGER:CreateControl(NAME .. "Bg", top, CT_BACKDROP)
    bg:SetAnchor(TOPLEFT, top, TOPLEFT, -18, -14)
    bg:SetAnchor(BOTTOMRIGHT, top, BOTTOMRIGHT, 18, 14)
    bg:SetEdgeTexture("EsoUI/Art/ChatWindow/chat_BG_edge.dds", 256, 256, 32)
    bg:SetCenterTexture("EsoUI/Art/ChatWindow/chat_BG_center.dds")
    bg:SetInsets(32, 32, -32, -32)
    bg:SetDrawLayer(DL_BACKGROUND)
    GF.win.bg = bg
end

-- Top row: category, Normal/Veteran, your role, groups found ... role column heads.
local function MakeHead(top)
    local head = WINDOW_MANAGER:CreateControl(NAME .. "Head", top, CT_CONTROL)
    head:SetHeight(ROW_H + 2)
    head:SetAnchor(TOPLEFT, top, TOPLEFT, 0, 0)
    head:SetAnchor(TOPRIGHT, top, TOPRIGHT, 0, 0)
    head:SetMouseEnabled(false)
    GF.win.head = head
    return head
end

local function OnLeftClick(icon, action)
    icon:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then action() end
    end)
end

local function CategoryTip()
    return Text(SI_FURYSQUALITYOFLIFE_GF_CATEGORY_TIP, CategoryName(S().gfCategory))
end

local function MakeCategoryIcon(head)
    local T = QOL.Theme
    local cat = Icon(head, CATEGORY_FALLBACK)
    cat:SetAnchor(LEFT, head, LEFT, 2, 0)
    OnLeftClick(cat, ShowCategoryMenu)
    T.Tip(cat, CategoryTip)
    Hover(cat)
    GF.win.cat = cat
    -- A texture, not a text arrow (Prose Antique has no ▼: it drew an empty box).
    local arrow = Icon(head, "EsoUI/Art/Miscellaneous/list_sortDown.dds", ARROW)
    arrow:SetAnchor(LEFT, cat, RIGHT, 0, 1)
    OnLeftClick(arrow, ShowCategoryMenu)
    T.Tip(arrow, CategoryTip)
    GF.win.arrow = arrow
end

local function MakeDifficultyIcon(head)
    local vet = Icon(head, NORMAL_ICON)
    vet:SetAnchor(LEFT, GF.win.arrow, RIGHT, 4, -1)
    OnLeftClick(vet, QOL.GroupFinderDifficulty)
    QOL.Theme.Tip(vet, function()
        return Text(SI_FURYSQUALITYOFLIFE_GF_DIFFICULTY_TIP,
            GetString("SI_DUNGEONDIFFICULTY", S().gfVet and DUNGEON_DIFFICULTY_VETERAN or DUNGEON_DIFFICULTY_NORMAL))
    end)
    Hover(vet)
    GF.win.vet = vet
end

local function MakeRoleIcon(head)
    local role = Icon(head, ROLE_ICON[LFG_ROLE_DPS])
    OnLeftClick(role, ShowRoleMenu)
    QOL.Theme.Tip(role, function()
        local text = Text(SI_FURYSQUALITYOFLIFE_GF_ROLE_TIP, GetString("SI_LFGROLE", GetSelectedLFGRole()))
        if not CanUpdateSelectedLFGRole() then
            text = text .. "\n" .. GetString(SI_FURYSQUALITYOFLIFE_GF_ROLE_LOCKED)
        end
        return text
    end)
    Hover(role)
    GF.win.role = role
end

local function MakeFound(head)
    local found = Label(head, "B4B0D8")
    found:SetAnchor(LEFT, GF.win.role, RIGHT, 5, 0)
    QOL.Theme.Tip(found, function() return Text(SI_FURYSQUALITYOFLIFE_GF_FOUND_TIP, #GF.rows) end)
    found:SetMouseEnabled(true)
    GF.win.found = found
end

-- The drag grip: the empty part of the top row, from the groups-found number to the right edge
-- (the role column heads there take no mouse).
local function MakeGrip(top, head)
    local grip = WINDOW_MANAGER:CreateControl(NAME .. "Grip", head, CT_CONTROL)
    grip:SetAnchor(TOPLEFT, GF.win.found, TOPRIGHT, 4, 0)
    grip:SetAnchor(BOTTOMRIGHT, head, BOTTOMRIGHT, 0, 0)
    grip:SetMouseEnabled(true)
    grip:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and not S().gfLock then
            top:SetMovable(true)
            top:StartMoving()
        end
    end)
    grip:SetHandler("OnMouseUp", function()
        top:StopMovingOrResizing()
        top:SetMovable(false)
    end)
    QOL.Theme.Tip(grip, function()
        return S().gfLock and GetString(SI_FURYSQUALITYOFLIFE_GF_HEAD_TIP_LOCKED) or GetString(SI_FURYSQUALITYOFLIFE_GF_HEAD_TIP)
    end)
    GF.win.grip = grip
end

-- Role column heads, right-aligned over the count columns.
local function MakeRoleHeads(head)
    GF.win.heads = {}
    local previous
    for i = #ROLES, 1, -1 do
        local r = ROLES[i]
        local icon = Icon(head, ROLE_ICON[r], ICON - 2)
        icon:SetMouseEnabled(false)
        if previous then
            icon:SetAnchor(RIGHT, previous, LEFT, -6, 0)
        else
            icon:SetAnchor(RIGHT, head, RIGHT, -(3 + 22), 0)   -- room for the CP column
        end
        previous = icon
        GF.win.heads[r] = icon
    end
end

function GF.MakeWindow()
    if GF.win then return end
    GF.win = { rows = {} }
    local top = MakeTop()
    MakeShade(top)
    local head = MakeHead(top)
    MakeCategoryIcon(head)
    MakeDifficultyIcon(head)
    MakeRoleIcon(head)
    MakeFound(head)
    MakeGrip(top, head)
    MakeRoleHeads(head)
    GF.fragment = ZO_HUDFadeSceneFragment:New(top)
    HUD_SCENE:AddFragment(GF.fragment)
    HUD_UI_SCENE:AddFragment(GF.fragment)
    GF.Place()
end

function GF.SetWindowShown(shown)
    if not GF.win then return end
    if shown then
        if HUD_SCENE:HasFragment(GF.fragment) then return end
        HUD_SCENE:AddFragment(GF.fragment)
        HUD_UI_SCENE:AddFragment(GF.fragment)
    else
        HUD_SCENE:RemoveFragment(GF.fragment)
        HUD_UI_SCENE:RemoveFragment(GF.fragment)
        GF.win.top:SetHidden(true)
    end
end

-- Drawing
-- The top row's icons follow what is chosen.
Paint = function()
    if not GF.win then return end
    GF.win.cat:SetTexture(CATEGORY_ICON[S().gfCategory] or CATEGORY_FALLBACK)
    local showVet = S().gfVetButton and HasDifficulty(S().gfCategory)
    GF.win.vet:SetHidden(not showVet)
    GF.win.vet:SetTexture(S().gfVet and VETERAN_ICON or NORMAL_ICON)
    GF.win.role:ClearAnchors()
    GF.win.role:SetAnchor(LEFT, showVet and GF.win.vet or GF.win.arrow, RIGHT, 4, 0)
    GF.win.role:SetTexture(ROLE_ICON[GetSelectedLFGRole()] or ROLE_ICON[LFG_ROLE_DPS])
    GF.win.found:SetText(tostring(#GF.rows))
end

local blinking = false
local function Blink()
    local t = GetFrameTimeSeconds() % BLINK_S / BLINK_S
    local alpha = 0.45 * (0.5 + 0.5 * math.cos(t * 2 * math.pi))
    for _, row in ipairs(GF.win.rows) do
        if row.blink and not row.control:IsHidden() then row.bg:SetColor(BLINK.r, BLINK.g, BLINK.b, alpha) end
    end
end

function GF.SetBlink(on)
    if on == blinking then return end
    blinking = on
    if on then
        EVENT_MANAGER:RegisterForUpdate(NAME .. "Blink", 50, Blink)
    else
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Blink")
    end
end

local function PlaceToast(width, height)
    local toast = GF.win.toast
    if not toast or toast:IsHidden() then return height end
    toast:ClearAnchors()
    toast:SetAnchor(TOPLEFT, GF.win.top, TOPLEFT, 0, height + 2)
    toast:SetWidth(width)
    return height + ROW_H + 6
end

local function EmptyRowsFrom(first)
    for i = first, #GF.win.rows do
        local row = GF.win.rows[i]
        row.control:SetHidden(true)
        row.data = nil
        row.blink = false
    end
end

-- The top row's own room: with no groups, or only short titles, it is wider than the rows.
local function HeadWidth()
    local number = GF.win.found:GetStringWidth(tostring(#GF.rows)) / GetUIGlobalScale()
    return HEAD_LEFT + zo_ceil(number) + 8 + GF.ROLES_WIDTH + 3
end

-- Fills the rows and sizes the window to fit the longest one.
function GF.Draw()
    local n = zo_min(#GF.rows, S().gfRows)
    local columns = { code = 0, title = 40, marks = 0 }
    local anyBlink = false
    for i = 1, n do
        local row = GF.win.rows[i] or GF.MakeRow(i)
        GF.FillRow(row, GF.rows[i], columns)
        anyBlink = anyBlink or row.blink
    end
    EmptyRowsFrom(n + 1)
    GF.SetBlink(anyBlink)

    local width = zo_max(HeadWidth(), GF.RowWidth(columns))
    for i = 1, n do GF.PlaceRow(GF.win.rows[i], i, columns, width) end
    GF.PlaceRoles(GF.win.heads, GF.win.head, 3)
    GF.win.top:SetDimensions(width, PlaceToast(width, ROW_H + 2 + n * ROW_H))
    Paint()
end

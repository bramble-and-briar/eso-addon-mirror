-- Dual Bar Skills 1.3
-- Shows both hotbars in the skills menu and edits them directly through
-- ACTION_BAR_ASSIGNMENT_MANAGER (same approach as Wizard's Wardrobe).
-- Nothing runs while the skills menu is closed.
local ADDON = "DualBarSkills"

local SLOTS = { 3, 4, 5, 6, 7, 8 }  -- 3-7 skills, 8 ultimate
local BARS = {
    { cat = HOTBAR_CATEGORY_PRIMARY, text = "Primary" },
    { cat = HOTBAR_CATEGORY_BACKUP,  text = "Back"    },
}
local SIZE, GAP, ROW_GAP, LOCK_SIZE = 50, 6, 12, 24
-- padlock icons (copied from the BeamMeUp add-on media folder)
local LOCK_CLOSED = "/DualBarSkills/media/lock_closed.dds"
local LOCK_OPEN   = "/DualBarSkills/media/lock_open.dds"
local BASE_BAR = "ZO_SkillsAssignableActionBar"   -- the default bar incl. its swap arrow

local buttons = {}
local window, lockButton, lockIcon, sv
local baseState
local lastDrop = 0
local refreshQueued = false

---------------------------------------------------------------- slot helpers
local function Hotbar(cat) return ACTION_BAR_ASSIGNMENT_MANAGER:GetHotbar(cat) end

-- What's slotted right now (scribed skills need converting, like Wizard's Wardrobe does).
local function SlottedAbilityId(slot, cat)
    local id = GetSlotBoundId(slot, cat)
    if not id or id == 0 then return nil end
    if GetSlotType(slot, cat) == ACTION_TYPE_CRAFTED_ABILITY then
        id = GetAbilityIdForCraftedAbilityId(id)
    end
    if id and id > 0 then return id end
end

local function BaseAbilityId(abilityId)
    if not abilityId or abilityId == 0 then return nil end
    local progression = SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(abilityId)
    if not progression then return nil end
    local skillData = progression:GetSkillData()
    if skillData.IsCraftedAbility and skillData:IsCraftedAbility() then return abilityId end
    return skillData:GetMorphData(MORPH_SLOT_BASE):GetAbilityId()
end

-- Put a skill on the real game cursor.
local function PickUp(abilityId)
    local base = BaseAbilityId(abilityId)
    if not base then return false end
    local skillType, lineIndex, skillIndex = GetSpecificSkillAbilityKeysByAbilityId(base)
    return CallSecureProtected("PickupAbilityBySkillLine", skillType, lineIndex, skillIndex) and true or false
end

---------------------------------------------------------------- display
local function Refresh()
    for _, b in ipairs(buttons) do
        local id = SlottedAbilityId(b.slot, b.cat)
        if id ~= b.id then               -- only touch the icon when something changed
            b.id = id
            if id then
                b.icon:SetTexture(GetAbilityIcon(id))
                b.icon:SetHidden(false)
            else
                b.icon:SetHidden(true)
            end
        end
    end
end

local function RunQueuedRefresh()
    refreshQueued = false
    if not window:IsHidden() then Refresh() end
end

-- Several slot events can arrive together; collapse them into one refresh.
local function QueueRefresh()
    if refreshQueued then return end
    refreshQueued = true
    zo_callLater(RunQueuedRefresh, 50)
end

---------------------------------------------------------------- drag & drop
local function OnSlotDragStart(b)
    if IsUnitInCombat("player") then return end
    if GetCursorContentType() ~= MOUSE_CONTENT_EMPTY then return end
    local id = SlottedAbilityId(b.slot, b.cat)
    if id and PickUp(id) then
        Hotbar(b.cat):ClearSlot(b.slot)   -- skill is on the cursor now; slot empties like the base game
        Refresh()
        QueueRefresh()
    end
end

local function OnSlotReceive(b)
    if IsUnitInCombat("player") then return end
    if GetCursorContentType() ~= MOUSE_CONTENT_ACTION then return end
    local abilityId = GetCursorAbilityId()
    local progression = SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(abilityId)
    if not progression then return end

    -- ultimates only in the ultimate slot, and vice versa
    if (progression:IsUltimate() and true or false) ~= (b.slot == 8) then return end

    local skillData = progression:GetSkillData()
    local crafted = skillData.IsCraftedAbility and skillData:IsCraftedAbility()
    if not crafted and progression.IsChainingAbility and progression:IsChainingAbility() then
        abilityId = GetEffectiveAbilityIdForAbilityOnHotbar(abilityId, b.cat)
    end

    ClearCursor()
    lastDrop = GetGameTimeMilliseconds()

    if not skillData:IsPurchased() then
        d("[DualBarSkills] You haven't unlocked that skill.")
        return
    end

    local previous = SlottedAbilityId(b.slot, b.cat)
    Hotbar(b.cat):AssignSkillToSlotByAbilityId(b.slot, abilityId)

    -- the skill that was in the slot ends up on the cursor, like the base game
    if previous and BaseAbilityId(previous) ~= BaseAbilityId(abilityId) then
        PickUp(previous)
    end
    Refresh()
    QueueRefresh()
end

local function Safe(label, fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok then d("[DualBarSkills] " .. label .. ": " .. tostring(err)) end
    end
end

local function MakeButton(parent, name, cat, slot, x, y)
    local c = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    c:SetDimensions(SIZE, SIZE)
    c:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    c:SetMouseEnabled(true)

    local bg = WINDOW_MANAGER:CreateControl(name .. "BG", c, CT_BACKDROP)
    bg:SetAnchorFill(c)
    bg:SetCenterColor(0, 0, 0, 0.6)
    bg:SetEdgeColor(0.6, 0.6, 0.6, 1)
    bg:SetEdgeTexture("", 1, 1, 1)

    local icon = WINDOW_MANAGER:CreateControl(name .. "Icon", c, CT_TEXTURE)
    icon:SetAnchorFill(c)

    local b = { icon = icon, slot = slot, cat = cat }
    buttons[#buttons + 1] = b

    c:SetHandler("OnReceiveDrag", Safe("drop", function() OnSlotReceive(b) end))
    c:SetHandler("OnMouseUp", Safe("drop", function(_, button, upInside)
        if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
        if GetGameTimeMilliseconds() - lastDrop < 250 then return end   -- OnReceiveDrag already handled it
        OnSlotReceive(b)
    end))
    c:SetHandler("OnDragStart", Safe("drag", function() OnSlotDragStart(b) end))
    c:SetHandler("OnMouseEnter", function()
        if b.id then
            InitializeTooltip(AbilityTooltip, c, RIGHT, -5, 0, LEFT)
            AbilityTooltip:SetAbilityId(b.id)
        end
    end)
    c:SetHandler("OnMouseExit", function() ClearTooltip(AbilityTooltip) end)
    return c
end

---------------------------------------------------------------- lock icon
local function PlaceWindow()
    window:ClearAnchors()
    if sv.x then
        window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.x, sv.y)
    else
        window:SetAnchor(BOTTOMRIGHT, GuiRoot, BOTTOMRIGHT, -20, -120)
    end
end

-- locked = closed padlock in the same dim gray as before, unlocked = open padlock, a bit whiter
local function ApplyLock()
    window:SetMovable(not sv.locked)
    if sv.locked then
        lockIcon:SetTexture(LOCK_CLOSED)
        lockIcon:SetColor(0.65, 0.65, 0.65, 0.5)
    else
        lockIcon:SetTexture(LOCK_OPEN)
        lockIcon:SetColor(0.95, 0.95, 0.95, 0.9)
    end
end

local function ShowLockTooltip()
    InitializeTooltip(InformationTooltip, lockButton, TOP, 0, -5, BOTTOM)
    SetTooltipText(InformationTooltip, sv.locked and "Locked - click to unlock" or "Unlocked - click to lock")
end

local function ToggleLock()
    sv.locked = not sv.locked
    ApplyLock()
    ClearTooltip(InformationTooltip)
    ShowLockTooltip()
end

---------------------------------------------------------------- default bar
-- The default skills-menu bar (and its swap arrow, a child of it) is hidden while the menu is open.
local function HideBase()
    local bar = _G[BASE_BAR]
    if not bar then return end
    if not baseState then baseState = { hidden = bar:IsHidden(), alpha = bar:GetAlpha() } end
    bar:SetAlpha(0)
    bar:SetHidden(true)
end

local function RestoreBase()
    if not baseState then return end
    local bar = _G[BASE_BAR]
    if bar then
        bar:SetHidden(baseState.hidden)
        bar:SetAlpha(baseState.alpha)
    end
    baseState = nil
end

---------------------------------------------------------------- UI
local function BuildUI()
    local slotsWidth = #SLOTS * SIZE + (#SLOTS - 1) * GAP
    local lockX = GAP + slotsWidth + 8
    local width = lockX + LOCK_SIZE + GAP
    local height = GAP * 2 + #BARS * SIZE + (#BARS - 1) * ROW_GAP

    window = WINDOW_MANAGER:CreateTopLevelWindow("DualBarSkillsWindow")
    window:SetDimensions(width, height)
    window:SetMouseEnabled(true)
    window:SetClampedToScreen(true)
    window:SetHidden(true)
    window:SetDrawTier(DT_HIGH)
    PlaceWindow()
    window:SetHandler("OnMoveStop", function()
        if sv.locked then
            PlaceWindow()   -- safety net: if it was dragged while locked, snap back
        else
            sv.x, sv.y = window:GetLeft(), window:GetTop()
        end
    end)

    -- same font/color as the default hotbar name in the skills menu
    local r, g, b, a = 0.77, 0.76, 0.62, 1
    local ok, cr, cg, cb, ca = pcall(GetInterfaceColor, INTERFACE_COLOR_TYPE_TEXT_COLORS, INTERFACE_TEXT_COLOR_SELECTED)
    if ok and cr then r, g, b, a = cr, cg, cb, ca end
    -- a touch more gray: blend 30% toward a mid gray
    local GRAY, MIX = 0.62, 0.3
    r, g, b = r + (GRAY - r) * MIX, g + (GRAY - g) * MIX, b + (GRAY - b) * MIX

    for row, bar in ipairs(BARS) do
        local y = GAP + (row - 1) * (SIZE + ROW_GAP)
        local first
        for i, slot in ipairs(SLOTS) do
            local c = MakeButton(window, "DualBarSkillsBtn" .. row .. "_" .. slot, bar.cat, slot,
                GAP + (i - 1) * (SIZE + GAP), y)
            first = first or c
        end
        local lbl = WINDOW_MANAGER:CreateControl("DualBarSkillsLabel" .. row, window, CT_LABEL)
        lbl:SetFont("$(BOLD_FONT)|17|soft-shadow-thick")
        lbl:SetColor(r, g, b, a)
        lbl:SetModifyTextType(MODIFY_TEXT_TYPE_UPPERCASE)
        lbl:SetText(bar.text)
        lbl:SetAnchor(RIGHT, first, LEFT, -10, 0)
    end

    -- A real button (clicks work reliably inside a draggable window) holding the padlock image.
    lockButton = WINDOW_MANAGER:CreateControl("DualBarSkillsLock", window, CT_BUTTON)
    lockButton:SetDimensions(LOCK_SIZE, LOCK_SIZE)
    lockButton:SetAnchor(CENTER, window, TOPLEFT, lockX + LOCK_SIZE / 2, height / 2)
    lockButton:SetMouseEnabled(true)
    lockButton:SetHandler("OnClicked", ToggleLock)
    lockButton:SetHandler("OnMouseEnter", ShowLockTooltip)
    lockButton:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)

    lockIcon = WINDOW_MANAGER:CreateControl("DualBarSkillsLockIcon", lockButton, CT_TEXTURE)
    lockIcon:SetAnchorFill(lockButton)
    ApplyLock()
end

---------------------------------------------------------------- setup
local function SetEvents(on)
    if on then
        EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ACTION_SLOT_UPDATED, QueueRefresh)
        EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, QueueRefresh)
    else
        EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ACTION_SLOT_UPDATED)
        EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED)
    end
end

local function OnSceneState(newState)
    if newState == SCENE_SHOWING then
        HideBase()
    elseif newState == SCENE_SHOWN then
        HideBase()
        Refresh()
        window:SetHidden(false)
        SetEvents(true)
    elseif newState == SCENE_HIDING or newState == SCENE_HIDDEN then
        RestoreBase()
        window:SetHidden(true)
        SetEvents(false)
    end
end

local function OnSceneStateChange(_, newState)
    local ok, err = pcall(OnSceneState, newState)
    if not ok then d("[DualBarSkills] " .. tostring(err)) end
end

local function OnLoaded(_, name)
    if name ~= ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("DualBarSkillsSV", 1, nil, { locked = false })

    -- The rows are 16px closer together than before; keep the top row where it was.
    if sv.x and not sv.compact then
        sv.y = sv.y + 16
        sv.compact = true
    end

    BuildUI()

    local scene = SCENE_MANAGER:GetScene("skills")
    if scene then
        scene:RegisterCallback("StateChange", OnSceneStateChange)
    else
        d("[DualBarSkills] Could not find the skills scene.")
    end
end

EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, OnLoaded)

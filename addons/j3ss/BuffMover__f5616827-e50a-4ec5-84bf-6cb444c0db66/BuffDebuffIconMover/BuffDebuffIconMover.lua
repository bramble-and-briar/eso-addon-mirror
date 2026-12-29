-- Buff Debuff Icon Mover
-- Moves the game's own buff/debuff icons. Nothing is redrawn, so timers, stacks,
-- tooltips and the game's Buffs & Debuffs settings all keep working.

BuffDebuffIconMover = {
    name = "BuffDebuffIconMover",
    title = "Buff Debuff Icon Mover",
    version = "1.0.0",
}
local BDIM = BuffDebuffIconMover

BDIM.groups = {
    { key = "debuffs",       label = "My debuffs",       unit = "player",      pool = "debuffPool", debuff = true  },
    { key = "buffs",         label = "My buffs",         unit = "player",      pool = "buffPool",   debuff = false },
    { key = "targetDebuffs", label = "Target's debuffs", unit = "reticleover", pool = "debuffPool", debuff = true  },
}

BDIM.defaults = {
    debuffs       = { enabled = true,  x = 0, y = 150,  size = 40, spacing = 5, grow = "center", perLine = 12 },
    buffs         = { enabled = false, x = 0, y = 260,  size = 40, spacing = 5, grow = "center", perLine = 12 },
    targetDebuffs = { enabled = false, x = 0, y = -250, size = 40, spacing = 5, grow = "center", perLine = 12 },
}

local PREVIEW_COUNT = 5

local function FontSize(size)
    return math.max(10, math.floor(size * 0.42 + 0.5))
end

----------------------------------------------------------------------
-- Layout: where icon i of n sits, measured from the group's anchor
----------------------------------------------------------------------
function BDIM.GetIconOffset(i, n, cfg)
    local perLine = math.max(1, cfg.perLine)
    local line = math.floor((i - 1) / perLine)
    local slot = (i - 1) % perLine
    local stepX = cfg.size + cfg.spacing
    local stepY = cfg.size + FontSize(cfg.size) + 4 + cfg.spacing -- leaves room for the timer text

    if cfg.grow == "right" then
        return slot * stepX, line * stepY
    elseif cfg.grow == "left" then
        return -slot * stepX, line * stepY
    elseif cfg.grow == "down" then
        return line * stepX, slot * stepY
    elseif cfg.grow == "up" then
        return line * stepX, -slot * stepY
    end
    local onThisLine = math.min(perLine, n - line * perLine)
    return (slot - (onThisLine - 1) / 2) * stepX, line * stepY
end

----------------------------------------------------------------------
-- The game's icons
----------------------------------------------------------------------
local function StyleIcon(group, control)
    local size = group.cfg.size
    local platform = group.container.currentPlatformStyle
    local gamepad = platform == ZO_BUFF_DEBUFF_GAMEPAD_STYLE
    local fontSize = FontSize(size)
    local border = (gamepad and 8 or 4) * size / 40
    local font = string.format("%s|%d|soft-shadow-thick", gamepad and "$(GAMEPAD_BOLD_FONT)" or "$(BOLD_FONT)", fontSize)

    control:SetDimensions(size, size)
    control:GetNamedChild("Icon"):SetDimensions(size - border, size - border)
    control:GetNamedChild("Duration"):SetFont(font)
    control:GetNamedChild("Stacks"):SetFont(font)
    control:GetNamedChild("Stacks"):SetHeight(fontSize + 4)

    control.bdimSize = size
    control.bdimPlatform = platform
    -- The game shares icons between groups. Clearing this makes it put its own
    -- size and font back if it uses this icon somewhere else.
    control.platformStyle = nil
end

local function LayoutGroup(group)
    local icons = group.icons
    local count = #icons
    if group.cfg.enabled then
        for i = 1, count do
            local x, y = BDIM.GetIconOffset(i, count, group.cfg)
            icons[i]:ClearAnchors()
            icons[i]:SetAnchor(CENTER, group.holder, CENTER, x, y)
        end
    end
    for i = count, 1, -1 do
        icons[i] = nil
    end
end

local function HookGroup(group)
    local container = BUFF_DEBUFF.containerObjectsByUnitTag[group.unit]
    local pool = container[group.pool]
    group.container = container
    group.box = pool.container
    group.icons = {}

    local acquire = pool.customAcquireBehavior
    pool:SetCustomAcquireBehavior(function(control)
        local cfg = group.cfg
        if not cfg.enabled then
            acquire(control)
            return
        end
        local alreadyStyled = control.platformStyle == nil
            and control.bdimSize == cfg.size
            and control.bdimPlatform == container.currentPlatformStyle
        if alreadyStyled then
            control.platformStyle = container.currentPlatformStyle -- skip needless restyling
        end
        acquire(control)
        if alreadyStyled then
            control.platformStyle = nil
            control:GetNamedChild("Stacks"):SetHeight(FontSize(cfg.size) + 4)
        else
            StyleIcon(group, control)
        end
        group.icons[#group.icons + 1] = control
    end)

    local reset = pool.customResetBehavior
    pool:SetCustomResetBehavior(function(control)
        reset(control)
        control:GetNamedChild("Stacks"):SetHeight(18) -- the game's own height
    end)

    ZO_PostHook(container, "Update", function() LayoutGroup(group) end)
end

-- Detach the group's box from the game's bar, or give it back.
local function AttachBox(group)
    local box = group.box
    if group.cfg.enabled and not group.detached then
        group.originalAnchors = {}
        for i = 0, 1 do
            local isValid, point, relativeTo, relativePoint, x, y = box:GetAnchor(i)
            if isValid then
                table.insert(group.originalAnchors, { point, relativeTo, relativePoint, x, y })
            end
        end
        box:SetResizeToFitDescendents(false)
        box:SetExcludeFromResizeToFitExtents(true) -- so what is left on the bar centres itself
        box:ClearAnchors()
        box:SetAnchor(CENTER, group.holder, CENTER, 0, 0)
        box:SetDimensions(1, 1)
        group.detached = true
    elseif not group.cfg.enabled and group.detached then
        box:ClearAnchors()
        for _, anchor in ipairs(group.originalAnchors) do
            box:SetAnchor(unpack(anchor, 1, 5))
        end
        box:SetExcludeFromResizeToFitExtents(false)
        box:SetResizeToFitDescendents(true)
        group.detached = false
    end
end

----------------------------------------------------------------------
-- Holders (what you drag) and the preview
----------------------------------------------------------------------
local function SavePosition(group)
    local x, y = group.holder:GetCenter()
    local rootX, rootY = GuiRoot:GetCenter()
    group.cfg.x = zo_round(x - rootX)
    group.cfg.y = zo_round(y - rootY)
end

local function CreateHolder(group)
    local wm = WINDOW_MANAGER
    local holder = wm:CreateTopLevelWindow("BuffDebuffIconMover_" .. group.key)
    holder:SetClampedToScreen(true)
    holder:SetMovable(true)
    holder:SetMouseEnabled(false)
    holder:SetDrawTier(DT_HIGH)
    group.holder = holder

    local preview = wm:CreateControl("$(parent)Preview", holder, CT_CONTROL)
    preview:SetAnchor(CENTER, holder, CENTER, 0, 0)
    preview:SetHidden(true)
    group.preview = preview

    local back = wm:CreateControl("$(parent)Back", preview, CT_BACKDROP)
    back:SetCenterColor(0, 0, 0, 0.55)
    back:SetEdgeColor(1, 1, 1, 0.9)
    back:SetEdgeTexture("", 1, 1, 1)
    back:SetMouseEnabled(true)
    back:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            holder:StartMoving()
        end
    end)
    back:SetHandler("OnMouseUp", function()
        holder:StopMovingOrResizing()
        SavePosition(group)
        BDIM.Refresh()
    end)
    group.back = back

    local title = wm:CreateControl("$(parent)Title", preview, CT_LABEL)
    title:SetFont("$(BOLD_FONT)|18|soft-shadow-thick")
    title:SetText(group.label)
    title:SetAnchor(BOTTOM, back, TOP, 0, -2)

    group.samples = {}
    for i = 1, PREVIEW_COUNT do
        local icon = wm:CreateControl("$(parent)Icon" .. i, preview, CT_TEXTURE)
        icon:SetDrawLayer(DL_CONTROLS)
        local frame = wm:CreateControl("$(parent)Frame" .. i, preview, CT_TEXTURE)
        frame:SetDrawLayer(DL_OVERLAY)
        frame:SetTexture(group.debuff and "EsoUI/Art/ActionBar/abilityFrame_debuff.dds" or "EsoUI/Art/ActionBar/abilityFrame_buff.dds")
        frame:SetTextureCoords(0.1875, 0.8125, 0.1875, 0.8125)
        frame:SetAnchorFill(icon)
        group.samples[i] = icon
    end
end

local function UpdatePreview(group)
    local cfg = group.cfg
    local show = cfg.enabled and (BDIM.moving or BDIM.previewing) or false
    group.preview:SetHidden(not show)
    if not show then
        return
    end

    group.preview:SetDimensions(cfg.size, cfg.size)
    local half = cfg.size / 2
    local left, right, top, bottom = -half, half, -half, half
    for i, icon in ipairs(group.samples) do
        local x, y = BDIM.GetIconOffset(i, PREVIEW_COUNT, cfg)
        -- Sample pictures are your own slotted skills
        local texture = GetSlotTexture(i + 2)
        icon:SetTexture((texture and texture ~= "") and texture or "EsoUI/Art/Icons/icon_missing.dds")
        icon:SetDimensions(cfg.size, cfg.size)
        icon:ClearAnchors()
        icon:SetAnchor(CENTER, group.holder, CENTER, x, y)
        left, right = math.min(left, x - half), math.max(right, x + half)
        top, bottom = math.min(top, y - half), math.max(bottom, y + half)
    end
    group.back:ClearAnchors()
    group.back:SetAnchor(CENTER, group.holder, CENTER, (left + right) / 2, (top + bottom) / 2)
    group.back:SetDimensions(right - left + 12, bottom - top + 12)
end

----------------------------------------------------------------------
-- Public actions
----------------------------------------------------------------------
function BDIM.Refresh()
    for _, group in ipairs(BDIM.groups) do
        local cfg = group.cfg
        group.holder:SetDimensions(cfg.size, cfg.size)
        group.holder:ClearAnchors()
        group.holder:SetAnchor(CENTER, GuiRoot, CENTER, cfg.x, cfg.y)
        AttachBox(group)
        UpdatePreview(group)
        group.container.isDirty = true -- the game redraws its icons next frame
    end
end

local function Say(text)
    CHAT_ROUTER:AddSystemMessage("|cFF8AD8[Icon Mover]|r " .. text)
end

function BDIM.GameIconsAreOff()
    return tonumber(GetSetting(SETTING_TYPE_BUFFS, BUFFS_SETTING_ALL_ENABLED)) == BUFF_DEBUFF_ENABLED_CHOICE_DONT_SHOW
end

function BDIM.TurnOnGameIcons()
    if BDIM.GameIconsAreOff() then
        SetSetting(SETTING_TYPE_BUFFS, BUFFS_SETTING_ALL_ENABLED, tostring(BUFF_DEBUFF_ENABLED_CHOICE_ALWAYS_SHOW))
    end
    local sv = BDIM.sv
    if sv.debuffs.enabled or sv.targetDebuffs.enabled then
        SetSetting(SETTING_TYPE_BUFFS, BUFFS_SETTING_DEBUFFS_ENABLED, "true")
    end
    if sv.debuffs.enabled then
        SetSetting(SETTING_TYPE_BUFFS, BUFFS_SETTING_DEBUFFS_ENABLED_FOR_SELF, "true")
    end
    if sv.targetDebuffs.enabled then
        SetSetting(SETTING_TYPE_BUFFS, BUFFS_SETTING_DEBUFFS_ENABLED_FOR_TARGET, "true")
    end
    if sv.buffs.enabled then
        SetSetting(SETTING_TYPE_BUFFS, BUFFS_SETTING_BUFFS_ENABLED, "true")
        SetSetting(SETTING_TYPE_BUFFS, BUFFS_SETTING_BUFFS_ENABLED_FOR_SELF, "true")
    end
end

function BDIM.SetPreview(on)
    BDIM.previewing = on
    BDIM.Refresh()
end

function BDIM.StopMoving()
    if not BDIM.moving then
        return
    end
    BDIM.moving = false
    BDIM.cursorReady = false
    BDIM.doneButton:SetHidden(true)
    BDIM.Refresh()
    Say("Position saved.")
end

function BDIM.StartMoving()
    if BDIM.moving then
        return
    end
    BDIM.moving = true
    BDIM.doneButton:SetHidden(false)
    BDIM.Refresh()
    Say("Drag the boxes where you want them, then press Done (or type /bdim).")
    if BDIM.GameIconsAreOff() then
        Say("The game's Buffs & Debuffs display is turned off, so no icons will show. Type /bdim on to turn it on.")
    end
    SCENE_MANAGER:ShowBaseScene()
    -- Wait for the menu to close, then bring up the mouse cursor
    zo_callLater(function()
        if BDIM.moving then
            SCENE_MANAGER:SetInUIMode(true)
            BDIM.cursorReady = true
        end
    end, 400)
end

function BDIM.ResetPosition(key)
    BDIM.sv[key].x = BDIM.defaults[key].x
    BDIM.sv[key].y = BDIM.defaults[key].y
    BDIM.Refresh()
end

local function OnSlashCommand(text)
    text = zo_strlower(text or "")
    if text == "on" then
        BDIM.TurnOnGameIcons()
        Say("The game's buff and debuff icons are on.")
    elseif text == "reset" then
        for _, group in ipairs(BDIM.groups) do
            BDIM.ResetPosition(group.key)
        end
        Say("Positions reset.")
    elseif BDIM.moving then
        BDIM.StopMoving()
    else
        BDIM.StartMoving()
    end
end

local function CreateDoneButton()
    local window = WINDOW_MANAGER:CreateTopLevelWindow("BuffDebuffIconMover_Done")
    window:SetDimensions(160, 40)
    window:SetAnchor(TOP, GuiRoot, TOP, 0, 120)
    window:SetDrawTier(DT_HIGH)
    window:SetHidden(true)
    local button = CreateControlFromVirtual("$(parent)Button", window, "ZO_DefaultButton")
    button:SetAnchorFill(window)
    button:SetText("Done")
    button:SetHandler("OnClicked", BDIM.StopMoving)
    BDIM.doneButton = window
end

local function OnAddOnLoaded(_, addOnName)
    if addOnName ~= BDIM.name then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(BDIM.name, EVENT_ADD_ON_LOADED)

    BDIM.sv = ZO_SavedVars:NewAccountWide("BuffDebuffIconMoverSV", 1, nil, BDIM.defaults)
    for _, group in ipairs(BDIM.groups) do
        group.cfg = BDIM.sv[group.key]
        CreateHolder(group)
        HookGroup(group)
    end
    CreateDoneButton()
    BDIM.Refresh()

    -- Leaving cursor mode also finishes moving, so boxes never get stuck on screen
    SCENE_MANAGER:GetScene("hudui"):RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_HIDDEN and BDIM.cursorReady then
            BDIM.StopMoving()
        end
    end)

    SLASH_COMMANDS["/bdim"] = OnSlashCommand
    SLASH_COMMANDS["/buffdebufficonmover"] = OnSlashCommand
    BDIM.CreateSettings()
end

EVENT_MANAGER:RegisterForEvent(BDIM.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)

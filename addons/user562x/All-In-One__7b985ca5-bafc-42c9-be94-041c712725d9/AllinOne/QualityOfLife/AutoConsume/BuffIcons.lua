local ME = AllinOne
local AutoConsume = ME.AutoConsume
local AC = AutoConsume
local Shared = AutoConsume.share

--------------------------------------------------
-- HUD CONFIG
--------------------------------------------------
local AC_HUD_PLACEHOLDER = nil

local HUD_ICON_SIZE = 40
Shared.HUD_SIDE_MARGIN = 4
local HUD_RING_PAD = 10
Shared.HUD_FRAME_PAD = 14
local HUD_RING_WINDOW = 60

local hudRowCounter = 0

local HUD_ORANGE_THRESHOLD = 0.50
local HUD_RED_THRESHOLD    = 0.25

function Shared.GetHUDTimerColor(remaining, totalDuration)
    if totalDuration <= 0 then return 0.2, 1.0, 0.2 end
    local pct = remaining / totalDuration
    if pct <= HUD_RED_THRESHOLD then
        return 1.0, 0.2, 0.2
    elseif pct <= HUD_ORANGE_THRESHOLD then
        return 1.0, 0.55, 0.0
    else
        return 0.2, 1.0, 0.2
    end
end
local HUD_DELVE_BUFF_ID = 66282

--------------------------------------------------
-- HUD
--------------------------------------------------

function Shared.AcHudIsFood(abilityId, buffName)
    if Shared.FOOD_BUFF_ABILITY_IDS[abilityId] then return true end
    if abilityId and ABILITY_TYPE_INTERACTIVES and abilityId == ABILITY_TYPE_INTERACTIVES then return true end
    return false
end

function Shared.AcHudIsXP(buffName)
    local lower = (buffName or ""):lower()
    for _, match in ipairs(Shared.XP_BUFF_NAMES) do
        if lower:find(match, 1, true) then return true end
    end
    return false
end

function Shared.AcHudIsAP(buffName)
    local lower = (buffName or ""):lower()
    for _, match in ipairs(Shared.AP_BUFF_NAMES) do
        if lower:find(match, 1, true) then return true end
    end
    return false
end

function Shared.AcHudIsDelve(abilityId)
    return abilityId == HUD_DELVE_BUFF_ID
end

local function AcHudCreateRow(parent, index)
    hudRowCounter = hudRowCounter + 1

    local row = WINDOW_MANAGER:CreateControlFromVirtual(
        "AllinOne_AutoConsumeRow" .. hudRowCounter,
        parent,
        "AllinOne_AutoConsumeRow"
    )

    row.frame  = row:GetNamedChild("Frame")
    row.radial = row:GetNamedChild("Radial")
    row.inner  = row:GetNamedChild("Inner")
    row.icon   = row:GetNamedChild("Icon")
    row.timer  = row:GetNamedChild("Timer")

    row.timer:SetColor(1, 1, 1, 1)
    row.timer:SetHidden(true)
    row.radial:SetHidden(true)

    row:SetHidden(true)
    return row
end

function Shared.AcHudSizeRow(row, iconSize)
    local frameSize = iconSize + Shared.HUD_FRAME_PAD

    if row.sizedFor ~= iconSize then
        row:SetDimensions(frameSize, frameSize)
        row.frame:SetDimensions(frameSize, frameSize)
        row.radial:SetDimensions(iconSize + HUD_RING_PAD, iconSize + HUD_RING_PAD)
        row.inner:SetDimensions(iconSize, iconSize)
        row.icon:SetDimensions(iconSize, iconSize)
        row.timer:SetDimensions(iconSize, iconSize)
        row.timer:SetFont(string.format("EsoUI/Common/Fonts/univers67.otf|%d|soft-shadow-thick",
            math.max(10, math.floor(iconSize * 0.55))))
        row.sizedFor = iconSize
    end

    return frameSize
end

local function AcHudRingSeconds(entry, now)
    local remaining = entry.endTime - now

    if entry.buffType == "food" and AC.savedVariables.autoFood then
        return remaining - (AC.savedVariables.foodMinutes * 60), "eat"
    end

    return remaining, "end"
end

function Shared.AcHudUpdateRing(row, entry, now)
    local seconds, mode = AcHudRingSeconds(entry, now)

    if seconds <= 0 or seconds > HUD_RING_WINDOW then
        row.ringActive = false
        row.ringKey    = nil
        row.radial:SetHidden(true)
        return false
    end

    local key = entry.buffType .. ":" .. entry.endTime .. ":" .. mode

    if not row.ringActive or row.ringKey ~= key then
        row.ringKey    = key
        row.ringActive = true
        row.radial:StartCooldown(seconds * 1000, HUD_RING_WINDOW * 1000,
            CD_TYPE_RADIAL, CD_TIME_TYPE_TIME_UNTIL, false)
    end

    row.radial:SetHidden(false)
    return true
end

function AC:HUDInit()
    if Shared.AC_HUD.panel then return end

    Shared.AC_HUD.panel = WINDOW_MANAGER:CreateTopLevelWindow("AllinOne_AutoConsumePanel")
    Shared.AC_HUD.panel:SetClampedToScreen(true)
    Shared.AC_HUD.panel:SetDrawLayer(DL_BACKGROUND)
    Shared.AC_HUD.panel:SetDrawTier(DT_LOW)
    Shared.AC_HUD.panel:SetDimensions(HUD_ICON_SIZE + Shared.HUD_FRAME_PAD,
        (HUD_ICON_SIZE + Shared.HUD_FRAME_PAD) * 4 + Shared.HUD_SIDE_MARGIN * 3)
    Shared.AC_HUD.panel:ClearAnchors()
    Shared.AC_HUD.panel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT,
        AC.savedVariables.hudPosX,
        AC.savedVariables.hudPosY)
    ME:ApplyStretch(Shared.AC_HUD.panel, AC.savedVariables.hudStretch)
    Shared.AC_HUD.panel:SetHidden(true)

    Shared.AC_HUD.hudFragment = ZO_HUDFadeSceneFragment:New(Shared.AC_HUD.panel)

    local function UpdateHUDScenes()
        if not Shared.AC_HUD.hudFragment then return end
        local valid_scenes = {"hud", "hudui"}

        for _, s_name in ipairs(valid_scenes) do
            local scene = SCENE_MANAGER:GetScene(s_name)
            if scene then
                scene:RemoveFragment(Shared.AC_HUD.hudFragment)
            end
        end

        if AC.savedVariables.hudEnabled then
            for _, s_name in ipairs(valid_scenes) do
                local scene = SCENE_MANAGER:GetScene(s_name)
                if scene then
                    scene:AddFragment(Shared.AC_HUD.hudFragment)
                end
            end
        end

        local cur_scene = SCENE_MANAGER:GetCurrentScene()
        if not AC.savedVariables.hudEnabled then
            Shared.AC_HUD.panel:SetHidden(true)
        else
            local should_show = cur_scene and cur_scene:HasFragment(Shared.AC_HUD.hudFragment)
            Shared.AC_HUD.panel:SetHidden(not should_show)
        end
    end

    Shared.AC_HUD.updateScenes = UpdateHUDScenes
    Shared.AC_HUD.hadEntries = false

    Shared.AC_HUD.rows = {}
    for i = 1, 4 do
        Shared.AC_HUD.rows[i] = AcHudCreateRow(Shared.AC_HUD.panel, i)
    end
end

function AC:ApplyHUDPosition()
    if not Shared.AC_HUD.panel then return end
    Shared.AC_HUD.panel:ClearAnchors()
    Shared.AC_HUD.panel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT,
        AC.savedVariables.hudPosX,
        AC.savedVariables.hudPosY)
    ME:ApplyStretch(Shared.AC_HUD.panel, AC.savedVariables.hudStretch)
end

--------------------------------------------------
-- PREVIEW
--------------------------------------------------

local function PreviewIcon(itemID)
    local slotId = Shared.FindItemSlot(itemID)
    if slotId then
        local icon = GetItemInfo(BAG_BACKPACK, slotId)
        if icon and icon ~= "" then return icon end
    end
    return Shared.ICON_GENERIC
end

function AC:StartPreview()
    if AC.previewing then return end
    AC.previewing = true
    AC.previewIcons = {
        PreviewIcon(AC.savedVariables.foodID),
        PreviewIcon(AC.savedVariables.xpItemID),
        PreviewIcon(AC.savedVariables.apItemID),
    }
    AC:HUDRefresh()
end

function AC:EndPreview()
    if not AC.previewing then return end
    AC.previewing = false
    AC.previewIcons = nil
    Shared.AC_HUD.hadEntries = false
    if Shared.AC_HUD.updateScenes then Shared.AC_HUD.updateScenes() end
    AC:HUDRefresh()
end

--------------------------------------------------
-- MOVE
--------------------------------------------------

function AC:StartMove()
    if AC.moving or not Shared.AC_HUD.panel then return end
    AC.moving = true
    local started = LibUser562:StartMove({
        controls    = { Shared.AC_HUD.panel },
        moveSpeed   = Shared.MOVE_SPEED,
        scaleSpeed  = Shared.SCALE_SPEED,
        sizeMin     = Shared.SIZE_MIN,
        sizeMax     = Shared.SIZE_MAX,
        defaults    = {
            x       = Shared.DEFAULTS.hudPosX,
            y       = Shared.DEFAULTS.hudPosY,
            size    = Shared.DEFAULTS.hudIconSize,
            stretch = Shared.DEFAULTS.hudStretch,
        },
        getPosition = function() return AC.savedVariables.hudPosX, AC.savedVariables.hudPosY end,
        setPosition = function(x, y)
            AC.savedVariables.hudPosX, AC.savedVariables.hudPosY = x, y
            AC:ApplyHUDPosition()
        end,
        getSize     = function() return AC.savedVariables.hudIconSize end,
        setSize     = function(size)
            AC.savedVariables.hudIconSize = size
            AC:HUDRefresh()
        end,
        getStretch  = function() return AC.savedVariables.hudStretch or 100 end,
        setStretch  = function(percent)
            AC.savedVariables.hudStretch = percent
            ME:ApplyStretch(Shared.AC_HUD.panel, percent)
        end,
        onShow      = function()
            AC.movePreview = AC.previewing == true
            AC:StartPreview()
            ME:SetPlacing(true)
            AC:HUDRefresh()
        end,
        onHide      = function()
            AC.moving = false
            if not AC.movePreview then AC:EndPreview() end
            ME:SetPlacing(false)
            AC:HUDRefresh()
        end,
    })
    if not started then AC.moving = false end
end

function AC:OnPlacing(placing)
    if AC.moving then return end
    if placing then
        if AC.savedVariables.hudEnabled and not AC.previewing then
            AC.placingPreview = true
            AC:StartPreview()
        end
    elseif AC.placingPreview then
        AC.placingPreview = false
        AC:EndPreview()
    end
end

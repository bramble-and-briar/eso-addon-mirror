-- Fury's Tank Toolset - crosshair warning. An icon shows near the crosshair when the enemy you are
-- looking at is fighting (aggroed on anyone: you, a healer, a pet) but not taunted (by you or by
-- anyone else). Written from scratch. How it knows: the game lists the effects on the unit under the
-- crosshair ("reticleover").

local TT = FurysTankTools

local TAUNT_IDS  = { [38254] = true, [38541] = true }   -- the Taunt effect on a mob
local IMMUNE_IDS = { [52788] = true }                    -- Taunt Immunity
local TAUNT_NAME = zo_strformat(SI_ABILITY_NAME, GetAbilityName(38254))

local TICK = 200
local UPDATE_NAME = "FurysTankTools_Crosshair"

TT.CROSS_SHAPES = {
    { key = "shield",  name = GetString(SI_LIBFURY_W_TANK_SHIELD),  file = "EsoUI/Art/LFG/LFG_tank_up.dds" },
    { key = "warning", name = GetString(SI_FURYSTANKTOOLS_WARNING_SIGN), file = "EsoUI/Art/Miscellaneous/ESO_Icon_Warning.dds" },
    { key = "square",  name = GetString(SI_FURYSTANKTOOLS_PLAIN_SQUARE), file = nil },
}

local win, icon, grip
local running = false

local function ShapeFile(key)
    for _, shape in ipairs(TT.CROSS_SHAPES) do
        if shape.key == key then return shape.file end
    end
    return TT.CROSS_SHAPES[1].file
end

-- What the target carries right now: taunted (by anyone) and taunt immune.
-- A taunt is any effect of the game's "set target" kind (what every taunt skill applies), or the
-- Taunt effect by ID or by its name in the game's language.
local function TargetTaunt(unit)
    local taunted, immune = false, false
    for index = 1, GetNumBuffs(unit) do
        local buffName, _, _, _, _, _, _, _, abilityType, _, abilityId = GetUnitBuffInfo(unit, index)
        if abilityType == ABILITY_TYPE_SETTARGET or TAUNT_IDS[abilityId]
            or TT.AbilityName(buffName) == TAUNT_NAME then   -- the name is cleaned once and remembered
            taunted = true
        end
        if IMMUNE_IDS[abilityId] then immune = true end
    end
    return taunted, immune
end

-- True when the mob is in a fight with anyone: in combat by the game's word, or hurt.
local function InFight(unit)
    if IsUnitInCombat(unit) then return true end
    local current, maximum = GetUnitPower(unit, POWERTYPE_HEALTH)
    return maximum > 0 and current < maximum
end

-- True when the unit under the crosshair is an enemy mob that is in a fight (aggroed on anyone)
-- and that nobody has taunted.
local function TargetNeedsTaunt()
    local unit = "reticleover"
    if not DoesUnitExist(unit) then return false end
    if IsUnitDead(unit) or IsUnitPlayer(unit) then return false end
    if GetUnitReaction(unit) ~= UNIT_REACTION_HOSTILE then return false end
    if not InFight(unit) then return false end
    local taunted, immune = TargetTaunt(unit)
    return not taunted and not immune
end

-- True when your role is Tank. The role picked in the group finder is there solo too; the
-- group's role is checked as well, for when you are grouped and the group shows you as Tank.
-- Also used by "Track fights for the page" (Taunts.lua, Page.lua).
function TT.IsTankRole()
    if GetSelectedLFGRole() == LFG_ROLE_TANK then return true end
    return IsUnitGrouped("player") and GetGroupMemberSelectedRole("player") == LFG_ROLE_TANK
end

-- True when fights are tracked right now (for the tank page or the Battle Box): one of them is on and,
-- with "Only track fights when my role is Tank" on, your role is Tank.
local TRACK_KEEP = 500
local trackAt, trackIs = nil, false
-- A part's "only when my group role is Tank" switch lets it run (true when the switch is off). With
-- "Follow my group role" on (two or more Fury role toolsets installed), every part follows your role,
-- whatever its own switch says.
function TT.RoleOk(field)
    if LibFury.Roles.Follow() then return TT.IsTankRole() end
    return not TT.SV()[field] or TT.IsTankRole()
end

function TT.FightTracking()
    local now = GetFrameTimeMilliseconds()
    if trackAt and now - trackAt >= 0 and now - trackAt < TRACK_KEEP then return trackIs end
    local sv = TT.SV()
    trackIs = (sv.fightOn or sv.miniOn) and TT.RoleOk("fightTankOnly")
        and not (sv.fightOffPvP and TT.InPvP())
    trackAt = now
    return trackIs
end

function TT.FightTrackingChanged()
    trackAt = nil
end

local function RoleAllows()
    return TT.RoleOk("crossTankOnly")
end

-- /ftank target: a watch for testing. Typing in chat hides the crosshair target, so the command only
-- switches the watch on; then close chat and look at mobs.
local watchOn = false
local watchLast, watchListed = nil, {}

local function WatchTick()
    local unit = "reticleover"
    if not DoesUnitExist(unit) then
        if watchLast ~= "none" then watchLast = "none" end
        return
    end
    local name = zo_strformat("<<1>>", GetUnitName(unit))
    local taunted, immune = TargetTaunt(unit)
    local health, healthMax = GetUnitPower(unit, POWERTYPE_HEALTH)
    local line = string.format("%s: hostile %s, in combat %s, hurt %s, dead %s, taunted %s, immune %s, icon %s",
        name, tostring(GetUnitReaction(unit) == UNIT_REACTION_HOSTILE), tostring(IsUnitInCombat(unit)),
        tostring(healthMax > 0 and health < healthMax),
        tostring(IsUnitDead(unit)), tostring(taunted), tostring(immune), tostring(TargetNeedsTaunt()))
    local sv = TT.SV()
    line = line .. string.format(" | you in combat %s, warning switch %s, role ok %s, icon drawn %s",
        tostring(IsUnitInCombat("player")), tostring(sv.crossOn), tostring(RoleAllows()),
        tostring(icon ~= nil and not icon:IsHidden() and not win:IsHidden()))
    if line == watchLast then return end
    watchLast = line
    TT.Msg(line)
    local count = GetNumBuffs(unit)
    if watchListed[name] ~= count then
        watchListed[name] = count
        for index = 1, count do
            local buffName, _, _, _, stack, _, _, _, abilityType, _, abilityId, _, mine = GetUnitBuffInfo(unit, index)
            TT.Msg(string.format("  %s (id %d, type %d, stacks %d%s)", zo_strformat(SI_ABILITY_NAME, buffName),
                abilityId, abilityType, stack, mine and ", yours" or ""))
        end
    end
end

function TT.TargetDebug()
    watchOn = not watchOn
    watchLast, watchListed = nil, {}
    if watchOn then
        EVENT_MANAGER:RegisterForUpdate("FurysTankTools_TargetWatch", 300, WatchTick)
        TT.Msg(GetString(SI_FURYSTANKTOOLS_TARGET_WATCH_ON_CLOSE_CHAT_AND))
    else
        EVENT_MANAGER:UnregisterForUpdate("FurysTankTools_TargetWatch")
        TT.Msg(GetString(SI_FURYSTANKTOOLS_TARGET_WATCH_OFF))
    end
end

local Update

local function StartLoop()
    if running then return end
    running = true
    EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, TICK, function() Update() end)
end

local function StopLoop()
    if not running then return end
    running = false
    EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
end

-- The 200 ms check ran the whole time the warning was switched on, also with nothing under the
-- crosshair.
local function WorthWatching()
    local unit = "reticleover"
    return DoesUnitExist(unit) and not IsUnitDead(unit) and not IsUnitPlayer(unit)
        and GetUnitReaction(unit) == UNIT_REACTION_HOSTILE
end

Update = function()
    local sv = TT.SV()
    if sv.moving then
        icon:SetHidden(false)
        return
    end
    local on = sv.crossOn and RoleAllows()
    if on and WorthWatching() then StartLoop() else StopLoop() end
    local show = on and TargetNeedsTaunt()
    icon:SetHidden(not show)
end

-- Applies the saved look and place, and starts or stops the watching.
local Build

function TT.RefreshCrosshair()
    local sv = TT.SV()
    -- Nothing is made until the warning is turned on (or the boxes are unlocked to move)
    if not win then
        if not (sv.crossOn or sv.moving) then return end
        Build()
    end
    local file = ShapeFile(sv.crossShape)
    if file then icon:SetTexture(file) else icon:SetTexture("") end
    icon:SetColor(unpack(sv.crossColor))
    win:SetDimensions(sv.crossSize, sv.crossSize)
    win:ClearAnchors()
    win:SetAnchor(CENTER, GuiRoot, CENTER, sv.crossX, sv.crossY)
    win:SetMouseEnabled(sv.moving)
    win:SetMovable(sv.moving)
    grip:SetHidden(not sv.moving)

    EVENT_MANAGER:UnregisterForEvent(UPDATE_NAME, EVENT_RETICLE_TARGET_CHANGED)
    if sv.crossOn then
        EVENT_MANAGER:RegisterForEvent(UPDATE_NAME, EVENT_RETICLE_TARGET_CHANGED, function() Update() end)
    end
    -- Not only while you are in combat: a mob can be hitting a healer before you are in the fight.
    -- Update starts the 200 ms check when there is a living enemy under the crosshair.
    if not sv.crossOn then StopLoop() end
    Update()
end

local function OnMoveStop()
    local sv = TT.SV()
    local x, y = win:GetCenter()
    local cx, cy = GuiRoot:GetCenter()
    sv.crossX, sv.crossY = zo_round(x - cx), zo_round(y - cy)
end

-- Made the first time the warning is turned on or the boxes are unlocked (before, at load).
Build = function()
    win = WINDOW_MANAGER:CreateTopLevelWindow("FurysTankTools_Crosshair")
    win:SetClampedToScreen(true)
    win:SetHandler("OnMoveStop", OnMoveStop)
    icon = WINDOW_MANAGER:CreateControl("FurysTankTools_CrosshairIcon", win, CT_TEXTURE)
    icon:SetAnchorFill(win)
    icon:SetHidden(true)
    grip = LibFury.RoleBox.SizeGrip(TT.Theme, win, { low = 16, high = 128, step = 2,
        get = function() return TT.SV().crossSize end,
        set = function(size)
            TT.SV().crossSize = size
            TT.RefreshCrosshair()
        end })

    -- Only on the game screen (with or without the mouse cursor), never in menus.
    local fragment = ZO_HUDFadeSceneFragment:New(win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

function TT.InitCrosshair()
    TT.RefreshCrosshair()
end

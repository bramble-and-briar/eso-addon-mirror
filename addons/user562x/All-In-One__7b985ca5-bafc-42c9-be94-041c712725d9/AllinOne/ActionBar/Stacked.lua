local ME = AllinOne
local AB = ME.ActionBar
local Shared = AB.share

--------------------------------------------------
-- Config
--------------------------------------------------
local S = {
    on = false,
}

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function Gamepad()
    return IsInGamepadPreferredMode() == true
end

local function RowGap()
    return Gamepad() and 6 or 4
end

local function Anchor(control, point, target, targetPoint, x, y)
    if not (control and target) then return end
    control:ClearAnchors()
    control:SetAnchor(point, target, targetPoint, x or 0, y or 0)
end

local function Controls()
    return {
        health   = GetControl("ZO_PlayerAttributeHealth"),
        magicka  = GetControl("ZO_PlayerAttributeMagicka"),
        stamina  = GetControl("ZO_PlayerAttributeStamina"),
        werewolf = GetControl("ZO_PlayerAttributeWerewolf"),
        mount    = GetControl("ZO_PlayerAttributeMountStamina"),
        siege    = GetControl("ZO_PlayerAttributeSiegeHealth"),
    }
end

--------------------------------------------------
-- Placement
--------------------------------------------------
local function Place(on)
    local c = Controls()
    if not (c.health and c.magicka and c.stamina) then return end
    if on then
        local gap = RowGap()
        Anchor(c.magicka, TOPRIGHT, c.health, BOTTOM, 0, gap)
        Anchor(c.stamina, TOPLEFT, c.health, BOTTOM, 0, gap)
        Anchor(c.siege, BOTTOM, c.health, TOP, 0, 1)
    else
        local bars = GetControl("ZO_PlayerAttribute")
        Anchor(c.magicka, RIGHT, bars, LEFT, Shared.RESOURCE_SIDE_OFFSET, 0)
        Anchor(c.stamina, LEFT, bars, RIGHT, -Shared.RESOURCE_SIDE_OFFSET, 0)
        Anchor(c.siege, TOP, c.health, BOTTOM, 0, -1)
    end
    Anchor(c.werewolf, TOPRIGHT, c.magicka, BOTTOMRIGHT, 0, -1)
    Anchor(c.mount, TOPLEFT, c.stamina, BOTTOMLEFT, 0, -1)
end

--------------------------------------------------
-- Apply
--------------------------------------------------
function AB:StackedOn()
    return S.on
end

function AB:ApplyStacked(on)
    on = on == true
    if not on and not S.on then return end
    S.on = on
    Place(on)
end

function AB:RestyleStacked()
    if not S.on then return end
    Place(true)
end

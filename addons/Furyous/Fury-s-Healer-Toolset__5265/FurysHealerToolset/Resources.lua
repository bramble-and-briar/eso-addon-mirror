-- Fury's Healer Toolset - Resources
-- The horn: with a War Horn (or a morph) slotted, whether it is ready, and when someone else's
-- Major Force is already up (so two horns don't land on top of each other). Magicka, stamina and
-- ultimate are left out on purpose: the game already shows them. Hidden when it has nothing to say.

local HT = FurysHealerToolset

local NAME = "FurysHealerToolset_Res"
local TICK = 250
local ROW_H, WIDTH, PAD = 22, 300, 6

local b
local lines = {}
local looping = false
local skills, skillsAt = nil, -100000

local function SV() return HT.SV() end

local function Build()
    local T = HT.Theme
    b = HT.MakeBox(NAME, "resX", "resY", "resScale")
    for i = 1, 2 do
        local line = {}
        line.name = HT.Label(NAME .. "Name" .. i, b.box, 15, T.TEXT)
        line.name:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD, PAD + (i - 1) * ROW_H)
        line.name:SetDimensions(WIDTH - PAD * 2, ROW_H)
        line.name:SetMaxLineCount(1)
        lines[i] = line
    end
    b.win:SetWidth(WIDTH)
end

local function Skills(now)
    local _, current = HT.Fight.Current()
    if current then return current end
    if not skills or now - skillsAt > 10000 then skills, skillsAt = HT.Skills.Cached(), now end
    return skills
end

-- Major Force on you from someone else: seconds left, or nil.
local function OthersForce()
    local now = GetFrameTimeSeconds()
    local force = HT.EffectName("Major Force")
    for _, e in ipairs(LibFury.Fight.Buffs("player")) do
        if not e.byMe and e.name == force and e.ending > now then return e.ending - now end
    end
    return nil
end

local function Update()
    -- 2026.12.23.02 (full review C2): a box that cannot show does no reading and no drawing.
    if not HT.SV().moving and not HT.WhenOk("res") then
        b.Show(false)
        return
    end
    local T = HT.Theme
    local now = GetFrameTimeMilliseconds()
    local ult = GetUnitPower("player", POWERTYPE_ULTIMATE)
    local n = 0
    local sk = Skills(now)
    if sk.horn then
        n = n + 1
        local hornCost = GetSlotAbilityCost(LibFury.ULT_SLOT, COMBAT_MECHANIC_FLAGS_ULTIMATE, sk.horn.bar)
        local text
        if ult >= hornCost then
            text = string.format(GetString(SI_FURYSHEALERTOOLSET_HORN_READY), zo_strformat(SI_ABILITY_NAME, GetAbilityName(sk.horn.id)))
            T.Paint(lines[n].name, T.GOLD)
        else
            text = string.format(GetString(SI_FURYSHEALERTOOLSET_HORN_NOT_READY), zo_strformat(SI_ABILITY_NAME, GetAbilityName(sk.horn.id)), ult, hornCost)
            T.Paint(lines[n].name, T.SUB)
        end
        lines[n].name:SetText(text)
        lines[n].name:SetHidden(false)
    end
    local force = OthersForce()
    if force then
        n = n + 1
        lines[n].name:SetText(string.format(GetString(SI_FURYSHEALERTOOLSET_FORCE_UP), math.ceil(force)))
        T.Paint(lines[n].name, T.BLUE)
        lines[n].name:SetHidden(false)
    end
    for i = n + 1, 2 do lines[i].name:SetHidden(true) end
    b.win:SetHeight(PAD * 2 + math.max(n, 1) * ROW_H)
    b.Show(n > 0 and HT.WhenOk("res"))
end

local function Refresh()
    local sv = SV()
    local want = sv.resOn == true
    if want and not b then Build() end
    if b then b.Place() end
    if want and not looping then
        looping = true
        EVENT_MANAGER:RegisterForUpdate(NAME, TICK, Update)
    elseif not want and looping then
        looping = false
        EVENT_MANAGER:UnregisterForUpdate(NAME)
    end
    if b then
        if want then Update() else b.Show(false) end
    end
end
HT.OnRefresh(Refresh)

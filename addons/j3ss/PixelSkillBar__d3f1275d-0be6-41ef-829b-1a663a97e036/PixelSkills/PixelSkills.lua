-- Pixel Skills: a pixel skill bar. It only displays; the game still casts your skills.
PixelSkills = {}
local PS = PixelSkills
PS.name = "PixelSkills"

local FIRST = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1   -- skill 1
local ULT = ACTION_BAR_ULTIMATE_SLOT_INDEX + 1         -- ultimate
local FRONT, BACK = HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP
local QUICK, PET = HOTBAR_CATEGORY_QUICKSLOT_WHEEL, HOTBAR_CATEGORY_COMPANION
local ART = "PixelSkills/art/"
local WM, EM = WINDOW_MANAGER, EVENT_MANAGER
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min

PS.ICONS = { "Game icon", "Sword", "Flame", "Shield", "Star", "Heart", "Crown", "Leaf", "Gem", "Skull", "Drop", "Sun", "Bolt" }

PS.defaults = {
    mode = "both",          -- both, one, front, back, hide
    hideGameBar = true,
    combatOnly = false,
    size = 100, gap = 0, x = 0, y = -30,
    unlocked = false,
    frame = { 0.93, 0.58, 0.69 },
    timers = true, numbers = true, warnAt = 3,
    timerStyle = "line",    -- line, top, shade, none
    lineColor = { 1, 1, 1 },
    timerColor = { 1, 1, 1 }, warnColor = { 0.98, 0.78, 0.46 },
    toggleStyle = "auto",   -- auto, up, light
    onColor = { 0.4, 0.95, 0.65 }, bannerEvery = 5,
    ultText = "points",     -- points, percent, hundred, none
    movedToPoints = false,
    ultWhenReady = true,
    rainbow = true, rainbowSpeed = 5, rainbowGlow = 6,
    bounce = true, quickslot = true, companion = true,
    keys = not IsConsoleUI(),
}
PS.charDefaults = { slots = {} }
for _, bar in ipairs({ "front", "back" }) do
    for i = 1, 6 do
        PS.charDefaults.slots[bar .. i] = { show = true, timer = true, icon = 1, own = false, r = 1, g = 1, b = 1 }
    end
end

local sv, cv, root, ring
local big, small, quick, pet = {}, {}, nil, nil
local all = {}
local setup, inCombat = false, false

---------------------------------------------------------------- drawing helpers
local function Tex(parent, level, file)
    local t = WM:CreateControl(nil, parent, CT_TEXTURE)
    if file then t:SetTexture(file) end
    t:SetDrawLayer(DL_CONTROLS)
    t:SetDrawLevel(level)
    return t
end

local function Place(t, parent, x, y, w, h)
    t:ClearAnchors()
    t:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    t:SetDimensions(w, h)
end

local function NewSlot(isUlt)
    local s = { ult = isUlt, digits = {}, nub = {} }
    local c = WM:CreateControl(nil, root, CT_CONTROL)
    s.c = c
    s.edgeA, s.edgeB = Tex(c, 1), Tex(c, 1)
    s.face, s.back = Tex(c, 2), Tex(c, 3)
    s.icon = Tex(c, 4)
    s.shade = Tex(c, 5)
    s.track, s.line = Tex(c, 5), Tex(c, 6)
    for i = 1, 4 do s.nub[i] = Tex(c, 6) end
    for i = 1, 4 do s.digits[i] = {} end
    s.back:SetColor(0.14, 0.11, 0.2, 1)
    s.shade:SetColor(0.05, 0.03, 0.1, 0.72)
    s.track:SetColor(0.05, 0.03, 0.1, 0.85)
    s.track:SetHidden(true)
    s.line:SetHidden(true)
    s.key = WM:CreateControl(nil, c, CT_LABEL)
    s.key:SetFont("ZoFontGameSmall")
    s.key:SetHidden(true)
    c:SetHidden(true)
    all[#all + 1] = s
    return s
end

-- p is the size of one "pixel". Skills are 16 pixels wide, ultimates 20.
local function LayoutSlot(s, p, x, y)
    local n = s.ult and 20 or 16
    local w = n * p
    s.p, s.w, s.x, s.y = p, w, x, y
    Place(s.c, root, x, y, w, w)
    Place(s.edgeA, s.c, 0, 2 * p, w, w - 4 * p)
    Place(s.edgeB, s.c, 2 * p, 0, w - 4 * p, w)
    Place(s.face, s.c, p, p, w - 2 * p, w - 2 * p)
    Place(s.back, s.c, 2 * p, 2 * p, w - 4 * p, w - 4 * p)
    local a, b = 2 * p, w - 3 * p
    Place(s.nub[1], s.c, a, a, p, p)
    Place(s.nub[2], s.c, b, a, p, p)
    Place(s.nub[3], s.c, a, b, p, p)
    Place(s.nub[4], s.c, b, b, p, p)
    s.key:ClearAnchors()
    s.key:SetAnchor(TOP, s.c, BOTTOM, 0, 2)
    s.text, s.shadeH, s.lineAt = nil, nil, nil
end

local function PaintFrame(s, r, g, b)
    s.edgeA:SetColor(r * 0.5, g * 0.4, b * 0.5, 1)
    s.edgeB:SetColor(r * 0.5, g * 0.4, b * 0.5, 1)
    s.face:SetColor(r, g, b, 1)
    for i = 1, 4 do s.nub[i]:SetColor(r, g, b, 1) end
end

-- Numbers are built from plain blocks (x, y, width, height on a 5 x 7 grid), so they need no image or font.
local DIGITS = {
    { { 0, 1, 2, 5 }, { 3, 1, 2, 5 }, { 1, 0, 3, 1 }, { 1, 6, 3, 1 } },
    { { 2, 0, 2, 7 }, { 1, 6, 4, 1 }, { 1, 1, 1, 1 } },
    { { 0, 6, 5, 1 }, { 3, 1, 2, 2 }, { 1, 0, 3, 1 }, { 0, 1, 2, 1 }, { 0, 5, 2, 1 }, { 1, 4, 2, 1 }, { 2, 3, 2, 1 } },
    { { 3, 0, 1, 7 }, { 0, 0, 3, 1 }, { 0, 6, 3, 1 }, { 1, 3, 2, 1 }, { 4, 1, 1, 2 }, { 4, 4, 1, 2 } },
    { { 3, 0, 1, 7 }, { 0, 2, 2, 3 }, { 1, 1, 2, 1 }, { 2, 4, 3, 1 }, { 2, 0, 1, 1 } },
    { { 0, 0, 2, 3 }, { 3, 3, 2, 3 }, { 1, 6, 3, 1 }, { 2, 0, 3, 1 }, { 0, 5, 2, 1 }, { 2, 2, 2, 1 } },
    { { 0, 1, 2, 5 }, { 3, 4, 2, 2 }, { 1, 0, 3, 1 }, { 1, 6, 3, 1 }, { 2, 3, 2, 1 } },
    { { 3, 0, 2, 3 }, { 1, 5, 2, 2 }, { 2, 3, 2, 2 }, { 0, 0, 3, 1 } },
    { { 1, 0, 1, 7 }, { 3, 0, 1, 7 }, { 0, 1, 1, 2 }, { 0, 4, 1, 2 }, { 4, 1, 1, 2 }, { 4, 4, 1, 2 }, { 2, 0, 1, 1 }, { 2, 3, 1, 1 }, { 2, 6, 1, 1 } },
    { { 3, 1, 2, 5 }, { 0, 1, 2, 2 }, { 1, 0, 3, 1 }, { 1, 6, 3, 1 }, { 1, 3, 2, 1 } },
    { { 0, 0, 2, 2 }, { 3, 5, 2, 2 }, { 4, 0, 1, 1 }, { 3, 1, 1, 2 }, { 2, 3, 1, 1 }, { 1, 4, 1, 2 }, { 0, 6, 1, 1 } },  -- % sign
}

local function DrawDigit(s, i, value, x, y, u)
    local blocks = value and DIGITS[value + 1] or {}
    local parts = s.digits[i]
    for n = 1, max(#blocks, #parts) do
        local b, part = blocks[n], parts[n]
        if b then
            if not part then
                part = { Tex(s.c, 7), Tex(s.c, 8) }
                part[1]:SetColor(0.04, 0.02, 0.08, 1)
                parts[n] = part
            end
            Place(part[1], s.c, x + (b[1] - 1) * u, y + (b[2] - 1) * u, (b[3] + 2) * u, (b[4] + 2) * u)
            Place(part[2], s.c, x + b[1] * u, y + b[2] * u, b[3] * u, b[4] * u)
        end
        if part then
            part[1]:SetHidden(not b)
            part[2]:SetHidden(not b)
        end
    end
end

local function SetNumber(s, value, col)
    local text = value and tostring(value) or ""
    local changed = text ~= s.text
    if changed then
        s.text = text
        local n = #text
        local u = s.p * ((n > 3 or n > 2 and not s.ult) and 0.5 or 2 / 3)
        local x = (s.w - (7 * n - 2) * u) / 2
        local y = s.w - 2 * s.p - 8 * u
        for i = 1, 4 do
            local ch = text:sub(i, i)
            DrawDigit(s, i, ch == "%" and 10 or tonumber(ch), x + (i - 1) * 7 * u, y, u)
        end
    end
    if col and (changed or s.textCol ~= col) then
        s.textCol = col
        for i = 1, 4 do
            for _, part in ipairs(s.digits[i]) do part[2]:SetColor(col[1], col[2], col[3], 1) end
        end
    end
end

-- part: 0 = icon fully lit, 1 = fully shaded (shade hangs from the top)
local function SetShade(s, part)
    local full = s.w - 4 * s.p
    local h = floor(full * part / s.p + 0.5) * s.p
    if h ~= s.shadeH then
        s.shadeH = h
        s.shade:SetHidden(h <= 0)
        if h > 0 then Place(s.shade, s.c, 2 * s.p, 2 * s.p, full, h) end
    end
end

-- left: 1 = just cast, 0 = run out, nil = no timer
local function SetTimeLine(s, left, col)
    local style = sv.timerStyle
    if not left or (style ~= "line" and style ~= "top") then
        if s.lineAt ~= false then
            s.lineAt = false
            s.line:SetHidden(true)
            s.track:SetHidden(true)
        end
        return
    end
    local p, full = s.p, s.w - 4 * s.p
    if style == "line" then             -- slides down the icon, shading what is above it
        local y = (full - p) * (1 - left)
        Place(s.shade, s.c, 2 * p, 2 * p, full, max(0.1, y))
        Place(s.line, s.c, 2 * p, 2 * p + y, full, p)
        s.shade:SetHidden(false)
        s.shadeH = nil
    else                                -- bar along the top edge that drains to the left
        if not s.lineAt then
            Place(s.track, s.c, 2 * p, 2 * p, full, 2 * p)
            s.track:SetHidden(false)
        end
        Place(s.line, s.c, 2 * p, 2 * p, max(0.1, full * left), p * 1.5)
    end
    s.line:SetColor(col[1], col[2], col[3], 1)
    if not s.lineAt then s.line:SetHidden(false) end
    s.lineAt = true
end

---------------------------------------------------------------- one slot's content
local function IsAbility(slot, cat)
    local t = GetSlotType(slot, cat)
    return t == ACTION_TYPE_ABILITY or t == ACTION_TYPE_CRAFTED_ABILITY
end

local function SlotSettings(s)
    if s.cat == QUICK or s.cat == PET then return nil end
    return cv.slots[(s.cat == BACK and "back" or "front") .. s.index]
end

local function RefreshState(s)
    if not s.cat then return end
    local lit = true
    if s.cat == QUICK then
        lit = GetSlotType(s.slot, s.cat) ~= ACTION_TYPE_ITEM or (GetSlotItemCount(s.slot, s.cat) or 0) > 0
    elseif s.active and not s.ult and IsSlotUsed(s.slot, s.cat) then
        lit = not (ActionSlotHasCostFailure(s.slot, s.cat) or ActionSlotHasNonCostStateFailure(s.slot, s.cat))
    end
    local v = lit and 1 or 0.45
    s.icon:SetColor(v, v, v, 1)
    s.icon:SetDesaturation(lit and 0 or 0.7)
end

local function RefreshUlt(s)
    if not s.cat then return end
    local power = GetUnitPower(s.cat == PET and "companion" or "player", COMBAT_MECHANIC_FLAGS_ULTIMATE)
    local cost = IsSlotUsed(s.slot, s.cat) and GetSlotAbilityCost(s.slot, COMBAT_MECHANIC_FLAGS_ULTIMATE, s.cat) or 0
    s.ready = cost > 0 and power >= cost
    SetShade(s, cost > 0 and 1 - min(1, power / cost) or 0)
    local n
    if IsSlotUsed(s.slot, s.cat) and sv.ultText ~= "none" and (sv.ultWhenReady or not s.ready) then
        if sv.ultText ~= "points" and cost > 0 then
            n = min(100, floor(power / cost * 100))
            if sv.ultText == "percent" then n = n .. "%" end
        else
            n = min(999, power)
        end
    end
    SetNumber(s, n, sv.timerColor)
    if s == big[6] then
        ring:SetHidden(not (s.ready and sv.rainbow and not s.c:IsHidden()))
    end
end

local function PaintSlot(s)
    local o, col = SlotSettings(s), sv.frame
    if s.toggled then col = sv.onColor
    elseif o and o.own then PaintFrame(s, o.r, o.g, o.b) return end
    PaintFrame(s, col[1], col[2], col[3])
end

-- A toggled skill has no end, so it repeats a short countdown (banner) or counts up.
local function DrawToggle(s, now)
    local on, style = s.toggled, sv.toggleStyle
    local o = SlotSettings(s)
    if style == "light" or not sv.timers or not (o and o.timer) then
        SetTimeLine(s, nil)
        SetShade(s, 0)
        SetNumber(s, nil)
        return true
    end
    local past = max(0, now - on.start)
    if style == "auto" and on.banner then
        local every = sv.bannerEvery * 1000
        local left = every - past % every
        SetNumber(s, sv.numbers and ceil(left / 1000) or nil, sv.timerColor)
        SetShade(s, sv.timerStyle == "shade" and 1 - left / every or 0)
        SetTimeLine(s, left / every, sv.lineColor)
    else
        SetTimeLine(s, nil)
        SetShade(s, 0)
        SetNumber(s, sv.numbers and min(999, floor(past / 1000)) or nil, sv.timerColor)
    end
    return true
end

local function DrawTimer(s, now)
    if s.toggled then return DrawToggle(s, now) end
    local left = s.ends and s.ends - now or 0
    if left <= 0 then
        s.ends = nil
        SetTimeLine(s, nil)
        SetShade(s, 0)
        local count
        if s.cat == QUICK and GetSlotType(s.slot, QUICK) == ACTION_TYPE_ITEM then
            count = min(999, GetSlotItemCount(s.slot, QUICK) or 0)
        end
        SetNumber(s, count, sv.timerColor)
        return false
    end
    local secs = min(999, ceil(left / 1000))
    local warn = secs <= sv.warnAt
    SetNumber(s, sv.numbers and secs or nil, warn and sv.warnColor or sv.timerColor)
    local part = s.length > 0 and min(1, left / s.length) or nil
    if sv.timerStyle ~= "line" or not part then
        SetShade(s, sv.timerStyle == "shade" and part and 1 - part or 0)
    end
    SetTimeLine(s, part, warn and sv.warnColor or sv.lineColor)
    return true
end

---------------------------------------------------------------- our own timers
-- ESO's bar timers can be switched off or drop out early, so casts and effects are tracked here too.
local track, byId, byName = {}, {}, {}
local function Key(cat, slot) return cat * 100 + slot end

local function AbilityIn(slot, cat)
    local kind = GetSlotType(slot, cat)
    local id = GetSlotBoundId(slot, cat)
    if kind == ACTION_TYPE_CRAFTED_ABILITY then return GetAbilityIdForCraftedAbilityId(id) end
    if kind == ACTION_TYPE_ABILITY then return GetEffectiveAbilityIdForAbilityOnHotbar(id, cat) end
    return 0
end

local function LearnSkills()
    byId, byName = {}, {}
    local function learn(cat)
        for slot = FIRST, FIRST + 4 do
            local id, key = AbilityIn(slot, cat), Key(cat, slot)
            if track[key] and track[key].id ~= id then track[key] = nil end      -- skill was swapped out
            if id and id > 0 then
                local spot = { key = key, cat = cat, slot = slot, id = id }
                byId[id] = byId[id] or {}
                table.insert(byId[id], spot)
                local name = zo_strformat("<<C:1>>", GetAbilityName(id, "player"))
                byName[name] = byName[name] or {}
                table.insert(byName[name], spot)
            end
        end
    end
    learn(FRONT)
    learn(BACK)
    local now = GetActiveHotbarCategory()
    if now ~= FRONT and now ~= BACK then learn(now) end
end

local toggles = {}          -- by ability id, so the time carries over when it is on both bars

local function ToggleState(s, now)
    if s.cat == QUICK or s.cat == PET or not IsAbility(s.slot, s.cat) then return nil end
    local id = AbilityIn(s.slot, s.cat)
    local on = IsSlotToggled(s.slot, s.cat)
    local t = toggles[id]
    if not on and not s.active and t and t.on then
        -- the resting bar may not report it, so ask the slot in use that holds the same skill
        local cat = GetActiveHotbarCategory()
        for slot = FIRST, FIRST + 4 do
            if AbilityIn(slot, cat) == id and IsSlotToggled(slot, cat) then on = true end
        end
    end
    if on then
        if not t or (not t.on and now - t.offAt > 1500) then
            t = { start = now, banner = GetSlotType(s.slot, s.cat) == ACTION_TYPE_CRAFTED_ABILITY }
            toggles[id] = t
        end
        t.on = true
        return t
    end
    if s.active and t and t.on then t.on, t.offAt = false, now end
    return nil
end

local RefreshTimer
local ticking = false
local function Tick()
    local now, any = GetFrameTimeMilliseconds(), false
    for i = 1, #all do
        local s = all[i]
        if s.toggled then
            if ToggleState(s, now) then DrawTimer(s, now) else RefreshTimer(s) end
            any = true
        elseif s.ends and DrawTimer(s, now) then
            any = true
        end
    end
    if not any and ticking then
        ticking = false
        EM:UnregisterForUpdate("PixelSkillsTick")
    end
end

function RefreshTimer(s)
    if not s.cat or s.ult then return end
    local left, length = 0, 0
    if s.cat == QUICK then
        local global
        left, length, global = GetSlotCooldownInfo(s.slot, QUICK)
        if global then left = 0 end
    elseif sv.timers and SlotSettings(s).timer then
        left = GetActionSlotEffectTimeRemaining(s.slot, s.cat)
        length = GetActionSlotEffectDuration(s.slot, s.cat)
        local t = track[Key(s.cat, s.slot)]
        if left <= 0 and t then
            left, length = t.ends - GetFrameTimeMilliseconds(), t.length
        end
    end
    local now = GetFrameTimeMilliseconds()
    local toggled = ToggleState(s, now)
    if toggled and left > 0 and not IsAbilityDurationToggled(AbilityIn(s.slot, s.cat), "player") then toggled = nil end
    if toggled ~= s.toggled then
        s.toggled = toggled
        PaintSlot(s)
    end
    s.ends = left > 0 and now + left or nil
    s.length = length
    if DrawTimer(s, now) and not ticking then
        ticking = true
        EM:RegisterForUpdate("PixelSkillsTick", (sv.timerStyle == "line" or sv.timerStyle == "top") and 33 or 100, Tick)
    end
end

local function RefreshSpot(cat, slot)
    for i = 1, #all do
        local s = all[i]
        if s.cat == cat and s.slot == slot and not s.c:IsHidden() then RefreshTimer(s) end
    end
end

local function OnSkillUsed(slot)
    local cat = GetActiveHotbarCategory()
    if slot < FIRST or slot > FIRST + 4 then return end
    local id = AbilityIn(slot, cat)
    if not id or id == 0 or IsAbilityDurationToggled(id, "player") then return end
    local length = GetAbilityDuration(id, nil, "player") or 0
    if length < 1000 then return end                -- instant skills have nothing to count down
    track[Key(cat, slot)] = { id = id, ends = GetFrameTimeMilliseconds() + length, length = length }
    RefreshSpot(cat, slot)
end

local function OnEffect(_, change, _, effectName, unitTag, beginTime, endTime, _, _, _, _, _, _, _, _, abilityId)
    local spots = byId[abilityId] or byName[zo_strformat("<<C:1>>", effectName)]
    if not spots then return end
    local now = GetFrameTimeMilliseconds()
    for _, spot in ipairs(spots) do
        local t = track[spot.key]
        if change == EFFECT_RESULT_FADED then
            -- only trust "ended" for the very effect we timed, on ourselves
            if t and unitTag == "player" and t.effect == abilityId then track[spot.key] = nil end
        elseif endTime - beginTime >= 1 then
            local ends = now + (endTime - GetFrameTimeSeconds()) * 1000
            if not t or ends >= t.ends - 250 then
                track[spot.key] = { id = spot.id, effect = abilityId, ends = ends, length = (endTime - beginTime) * 1000 }
            end
        end
        RefreshSpot(spot.cat, spot.slot)
    end
end

-- Fake 10 second timers on every skill, to check the drawing without casting anything.
function PS.TestTimers()
    local now = GetFrameTimeMilliseconds()
    for _, cat in ipairs({ FRONT, BACK }) do
        for slot = FIRST, FIRST + 4 do
            track[Key(cat, slot)] = { id = AbilityIn(slot, cat), ends = now + 10000, length = 10000 }
            RefreshSpot(cat, slot)
        end
    end
end

local function RefreshSlot(s)
    if not s.cat then s.c:SetHidden(true) s.ends, s.toggled = nil, nil return end
    local o = SlotSettings(s)
    if o and not o.show then s.c:SetHidden(true) s.ends, s.toggled = nil, nil if s == big[6] then ring:SetHidden(true) end return end
    s.c:SetHidden(false)
    s.c:SetAlpha(s.active and 1 or 0.7)
    s.toggled = nil
    PaintSlot(s)

    local used = IsSlotUsed(s.slot, s.cat)
    s.icon:SetHidden(not used)
    if used then
        local p, inner = s.p, s.w - 4 * s.p
        local pick = o and o.icon or 1
        if pick > 1 and IsAbility(s.slot, s.cat) then
            -- pixel icons are 16 x 16 art pixels, four across the sheet
            local col4, row = (pick - 2) % 4, floor((pick - 2) / 4)
            s.icon:SetTexture(ART .. "icons.dds")
            s.icon:SetTextureCoords(col4 / 4, (col4 + 1) / 4, row / 4, (row + 1) / 4)
            local w = 16 * p * (s.ult and 1 or 0.75)
            Place(s.icon, s.c, (s.w - w) / 2, (s.w - w) / 2, w, w)
        else
            s.icon:SetTexture(GetSlotTexture(s.slot, s.cat))
            s.icon:SetTextureCoords(0.06, 0.94, 0.06, 0.94)
            Place(s.icon, s.c, 2 * p, 2 * p, inner, inner)
        end
    end
    RefreshState(s)
    if s.ult then RefreshUlt(s) else RefreshTimer(s) end
end

---------------------------------------------------------------- which bar goes where
local function Assign(row, cat, active)
    for i = 1, 6 do
        local s = row[i]
        s.cat, s.active = cat, active
        s.index, s.slot = i, i == 6 and ULT or FIRST + i - 1
    end
end

function PS.RefreshBars()
    local now = GetActiveHotbarCategory()
    local normal = now == FRONT or now == BACK
    local mode = sv.mode
    if not normal then                       -- werewolf, overload and other special bars
        Assign(big, mode ~= "hide" and now or nil, true)
        Assign(small, nil)
    elseif mode == "both" then
        Assign(big, now, true)
        Assign(small, now == FRONT and BACK or FRONT, false)
    elseif mode == "one" then
        Assign(big, now, true)
        Assign(small, nil)
    elseif mode == "front" or mode == "back" then
        local cat = mode == "front" and FRONT or BACK
        Assign(big, cat, cat == now)
        Assign(small, nil)
    else
        Assign(big, nil)
        Assign(small, nil)
    end
    local extras = mode ~= "hide"
    quick.cat, quick.active = extras and sv.quickslot and QUICK or nil, true
    quick.slot = GetCurrentQuickslot()
    pet.cat = extras and sv.companion and DoesUnitExist("companion") and HasActiveCompanion() and PET or nil
    pet.active, pet.slot = true, ULT
    ring:SetHidden(true)
    LearnSkills()
    for i = 1, #all do RefreshSlot(all[i]) end
end

---------------------------------------------------------------- rainbow ultimate
local cells, CELLS = {}, 72
local hue = {}
for i = 0, CELLS - 1 do
    local h = i / CELLS * 6
    local x = 1 - math.abs(h % 2 - 1)
    local r, g, b = 0, 0, 0
    if h < 1 then r, g = 1, x elseif h < 2 then r, g = x, 1 elseif h < 3 then g, b = 1, x
    elseif h < 4 then g, b = x, 1 elseif h < 5 then r, b = x, 1 else r, b = 1, x end
    hue[i] = { 0.32 + 0.68 * r, 0.32 + 0.68 * g, 0.32 + 0.68 * b }
end

local function BuildRing()
    ring = WM:CreateControl(nil, root, CT_CONTROL)
    ring:SetHidden(true)
    local path = {}
    local function add(x, y, dx, dy) path[#path + 1] = { x, y, dx, dy } end
    for i = 3, 18 do add(i, 0, 0, -1) end   add(19, 1, 1, -1)  add(20, 2, 1, -1)
    for i = 3, 18 do add(21, i, 1, 0) end   add(20, 19, 1, 1)  add(19, 20, 1, 1)
    for i = 18, 3, -1 do add(i, 21, 0, 1) end  add(2, 20, -1, 1)  add(1, 19, -1, 1)
    for i = 18, 3, -1 do add(0, i, -1, 0) end  add(1, 2, -1, -1)  add(2, 1, -1, -1)
    for i = 1, CELLS do
        local core, glow = Tex(ring, 9), Tex(ring, 8)
        glow:SetBlendMode(TEX_BLEND_MODE_ADD)
        cells[i] = { core = core, glow = glow, at = path[i] }
    end
    local last = 0
    ring:SetHandler("OnUpdate", function(_, time)
        if time - last < 0.033 then return end      -- about 30 steps a second is plenty
        last = time
        local head = floor(time * sv.rainbowSpeed * 7)
        local shift = floor(time * sv.rainbowSpeed * 3)
        local bright = sv.rainbowGlow / 10
        for i = 1, CELLS do
            local tail = (head - i) % 24            -- three lines, 24 cells apart
            local k = tail < 17 and 1 - tail / 17 or 0
            local c, h = cells[i], hue[(i - shift) % CELLS]
            if tail < 2 then
                c.core:SetColor(0.6 + 0.4 * h[1], 0.6 + 0.4 * h[2], 0.6 + 0.4 * h[3], 1)
            else
                c.core:SetColor(h[1], h[2], h[3], 0.25 + 0.75 * k)
            end
            c.glow:SetColor(h[1], h[2], h[3], (0.12 + 0.88 * k) * bright)
        end
    end)
end

local function LayoutRing(s)
    local p = s.p
    Place(ring, s.c, 0, 0, s.w, s.w)
    for i = 1, CELLS do
        local c = cells[i]
        local a = c.at
        local x, y = (a[1] - 1) * p, (a[2] - 1) * p
        Place(c.core, ring, x, y, p, p)
        Place(c.glow, ring, x + a[3] * p, y + a[4] * p, p, p)
    end
end

---------------------------------------------------------------- layout, visibility
function PS.Layout()
    local p = 3 * sv.size / 100
    local q = p * 2 / 3
    local gap = sv.gap
    local step, qstep = 16 * p + gap, 16 * q + gap
    local ultGap = 4 * p + gap
    local mainW = 5 * step - gap + ultGap + 20 * p
    local side = 16 * p + 5 * p                     -- room for quickslot left, companion right
    local topH = sv.mode == "both" and 20 * q + 4 * p or 2 * p
    local width, height = mainW + 2 * side + 4 * p, topH + 20 * p

    root:SetDimensions(width, height)
    root:ClearAnchors()
    root:SetAnchor(BOTTOM, GuiRoot, BOTTOM, sv.x, sv.y)
    root:SetMovable(sv.unlocked)
    root:SetMouseEnabled(sv.unlocked)

    local x0, y0 = side, topH + 2 * p
    for i = 1, 5 do LayoutSlot(big[i], p, x0 + (i - 1) * step, y0) end
    LayoutSlot(big[6], p, x0 + 5 * step - gap + ultGap, topH)
    local smallW = 5 * qstep - gap + 2 * q + gap + 20 * q
    local x1 = x0 + (mainW - smallW) / 2
    for i = 1, 5 do LayoutSlot(small[i], q, x1 + (i - 1) * qstep, 2 * q) end
    LayoutSlot(small[6], q, x1 + 5 * qstep + 2 * q, 0)
    LayoutSlot(quick, p, 0, y0)
    LayoutSlot(pet, p * 0.8, x0 + mainW + 5 * p, topH + 4 * p)
    LayoutRing(big[6])

    for i = 1, 6 do big[i].key:SetHidden(not sv.keys) end
    quick.key:SetHidden(not sv.keys)
    pet.key:SetHidden(not sv.keys)
end

function PS.UpdateVisibility()
    local hud = HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()
    local show = setup or (hud and (not sv.combatOnly or inCombat))
    root:SetHidden(not show)
    root:SetDrawTier(setup and DT_HIGH or DT_LOW)
    ACTION_BAR_FRAGMENT:SetHiddenForReason("PixelSkills", sv.hideGameBar)
end

function PS.Refresh()
    ticking = false                                 -- restarts at the right speed for the timer style
    EM:UnregisterForUpdate("PixelSkillsTick")
    PS.Layout()
    PS.RefreshBars()
    PS.UpdateVisibility()
end

function PS.SetSetup(on) setup = on PS.UpdateVisibility() end
function PS.IsSetup() return setup end

local function Bounce(s)
    if not sv.bounce or not s.cat then return end
    s.hop = (s.hop or 0) + 1
    local id = s.hop
    local function At(lift)
        s.c:ClearAnchors()
        s.c:SetAnchor(TOPLEFT, root, TOPLEFT, s.x, s.y - lift * s.p)
    end
    At(2)
    zo_callLater(function() if s.hop == id then At(1) end end, 90)
    zo_callLater(function() if s.hop == id then At(0) end end, 170)
end

---------------------------------------------------------------- start up
local function Each(cat, slot, fn)
    for i = 1, #all do
        local s = all[i]
        if s.cat == cat and s.slot == slot and not s.c:IsHidden() then fn(s) end
    end
end

local function RegisterEvents()
    local function on(event, fn) EM:RegisterForEvent("PixelSkills", event, fn) end
    local function bars() PS.RefreshBars() end
    on(EVENT_PLAYER_ACTIVATED, function()
        inCombat = IsUnitInCombat("player")
        PS.Refresh()
    end)
    on(EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED, bars)
    on(EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, bars)
    on(EVENT_ACTIVE_COMPANION_STATE_CHANGED, bars)
    on(EVENT_ACTIVE_QUICKSLOT_CHANGED, bars)
    on(EVENT_HOTBAR_SLOT_UPDATED, function(_, slot, cat) LearnSkills() Each(cat, slot, RefreshSlot) end)
    on(EVENT_HOTBAR_SLOT_STATE_UPDATED, function(_, slot, cat)
        Each(cat, slot, RefreshState)
        Each(cat, slot, RefreshTimer)
    end)
    on(EVENT_ACTION_SLOT_EFFECT_UPDATE, function(_, cat, slot) Each(cat, slot, RefreshTimer) end)
    on(EVENT_ACTION_SLOT_EFFECTS_CLEARED, function()
        for i = 1, #all do RefreshTimer(all[i]) end
    end)
    on(EVENT_ACTION_UPDATE_COOLDOWNS, function()
        if quick.cat then RefreshTimer(quick) RefreshState(quick) end
    end)
    on(EVENT_ACTION_SLOT_ABILITY_USED, function(_, slot)
        OnSkillUsed(slot)
        local cat = GetActiveHotbarCategory()       -- toggles switch a moment after the press
        zo_callLater(function() Each(cat, slot, RefreshTimer) end, 300)
        Each(GetActiveHotbarCategory(), slot, Bounce)
    end)
    on(EVENT_PLAYER_DEAD, function()
        track = {}
        for i = 1, #all do RefreshTimer(all[i]) end
    end)
    EM:RegisterForEvent("PixelSkillsEffects", EVENT_EFFECT_CHANGED, OnEffect)
    EM:AddFilterForEvent("PixelSkillsEffects", EVENT_EFFECT_CHANGED, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    on(EVENT_PLAYER_COMBAT_STATE, function(_, state) inCombat = state PS.UpdateVisibility() end)
    local function ults() RefreshUlt(big[6]) RefreshUlt(small[6]) RefreshUlt(pet) end
    on(EVENT_ULTIMATE_ABILITY_COST_CHANGED, ults)
    for _, unit in ipairs({ "player", "companion" }) do
        local id = "PixelSkillsUlt" .. unit
        EM:RegisterForEvent(id, EVENT_POWER_UPDATE, ults)
        EM:AddFilterForEvent(id, EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_ULTIMATE,
            REGISTER_FILTER_UNIT_TAG, unit)
    end
    local function scene() PS.UpdateVisibility() end
    HUD_SCENE:RegisterCallback("StateChange", scene)
    HUD_UI_SCENE:RegisterCallback("StateChange", scene)
end

local function BindKeys()
    for i = 1, 6 do
        local n = i == 6 and ULT or FIRST + i - 1
        ZO_Keybindings_RegisterLabelForBindingUpdate(big[i].key, "ACTION_BUTTON_" .. n, false, "GAMEPAD_ACTION_BUTTON_" .. n)
    end
    ZO_Keybindings_RegisterLabelForBindingUpdate(quick.key, "ACTION_BUTTON_9", false, "GAMEPAD_ACTION_BUTTON_9")
    ZO_Keybindings_RegisterLabelForBindingUpdate(pet.key, "COMMAND_PET", false, "COMMAND_PET")
end

function PS.ResetAll()
    for k, v in pairs(PS.defaults) do sv[k] = type(v) == "table" and { v[1], v[2], v[3] } or v end
    sv.movedToPoints = true
    PS.ResetSlots()
end

function PS.ResetSlots()
    for key, d in pairs(PS.charDefaults.slots) do
        for k, v in pairs(d) do cv.slots[key][k] = v end
    end
    PS.Refresh()
end

local function Load(_, addon)
    if addon ~= PS.name then return end
    EM:UnregisterForEvent("PixelSkills", EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("PixelSkillsSV", 1, nil, PS.defaults)
    cv = ZO_SavedVars:NewCharacterIdSettings("PixelSkillsSV", 1, "skills", PS.charDefaults)
    PS.sv, PS.cv = sv, cv
    if not sv.movedToPoints then                    -- older versions saved percent as the default
        sv.movedToPoints = true
        if sv.ultText == "percent" then sv.ultText = "points" end
    end

    root = WM:CreateTopLevelWindow("PixelSkillsBar")
    root:SetClampedToScreen(true)
    root:SetHidden(true)
    root:SetHandler("OnMoveStop", function()
        sv.x = floor((root:GetLeft() + root:GetRight()) / 2 - GuiRoot:GetWidth() / 2 + 0.5)
        sv.y = floor(root:GetBottom() - GuiRoot:GetHeight() + 0.5)
        PS.Layout()
        PS.RefreshBars()
    end)
    PS.root, PS.slots = root, all
    BuildRing()
    for i = 1, 6 do big[i], small[i] = NewSlot(i == 6), NewSlot(i == 6) end
    quick, pet = NewSlot(false), NewSlot(true)
    BindKeys()
    PS.Layout()
    RegisterEvents()
    PS.CreateSettings()

    local modes = { both = true, one = true, front = true, back = true, hide = true }
    SLASH_COMMANDS["/pixelskills"] = function(arg)
        arg = (arg or ""):lower()
        if modes[arg] then
            sv.mode = arg
            PS.Refresh()
        elseif arg == "gamebar" then
            sv.hideGameBar = not sv.hideGameBar
            PS.UpdateVisibility()
        else
            d("Pixel Skills: /pixelskills both, one, front, back, hide or gamebar")
        end
    end
end
EM:RegisterForEvent("PixelSkills", EVENT_ADD_ON_LOADED, Load)

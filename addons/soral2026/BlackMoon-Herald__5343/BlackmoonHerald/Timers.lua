-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- Second row of skills (the other weapon), a countdown on every skill that is running, the
-- short sweep after each skill, and the ultimate points. The game's own countdowns are
-- made invisible, so nothing is shown twice.
local HUD = BlackmoonHerald
local WM, EM = WINDOW_MANAGER, EVENT_MANAGER
local NAME = "BlackmoonHeraldTimers"
local FIRST, LAST, ULTIMATE = 3, 7, 8
local SLOT, ICON = 50, 47

local back, holder = {}, nil
local front = {}
local value, strip -- ultimate points

local function Texture(parent, suffix, size, level)
    local t = WM:CreateControl(parent:GetName() .. "BlackmoonHerald" .. suffix, parent, CT_TEXTURE)
    t:SetDimensions(size, size)
    t:SetAnchor(CENTER, parent, CENTER, 0, 0)
    t:SetMouseEnabled(false)
    t:SetDrawTier(DT_MEDIUM)
    t:SetDrawLayer(DL_CONTROLS)
    t:SetDrawLevel(level)
    return t
end

local function Label(parent, suffix, font, colour, point, y)
    local l = WM:CreateControl(parent:GetName() .. "BlackmoonHerald" .. suffix, parent, CT_LABEL)
    l:SetFont(font)
    l:SetDimensions(SLOT, 24)
    l:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetAnchor(point, parent, point, 0, y)
    l:SetColor(colour[1], colour[2], colour[3], 1)
    l:SetMouseEnabled(false)
    l:SetDrawTier(DT_HIGH)
    l:SetDrawLayer(DL_TEXT)
    return l
end

local function AddCounters(entry, parent)
    entry.time = Label(parent, "Time", "$(BOLD_FONT)|22|soft-shadow-thick", { 1, 0.93, 0.72 }, BOTTOM, 1)
    entry.stack = Label(parent, "Stack", "$(BOLD_FONT)|16|soft-shadow-thick", { 0.95, 0.8, 0.45 }, TOP, -3)
end

-- Made once; afterwards only handed out. Order of the slots: left to right.
function HUD.BackRow(gap)
    if holder then return back[FIRST], back[LAST] end
    holder = WM:CreateControl(NAME .. "Back", ZO_ActionBar1, CT_CONTROL)
    holder:SetMouseEnabled(false)
    holder:SetAnchor(CENTER, ZO_ActionBar1, CENTER, 0, 0)
    local last
    for i = FIRST, LAST do
        local slot = WM:CreateControl(NAME .. "Back" .. i, holder, CT_CONTROL)
        slot:SetDimensions(SLOT, SLOT)
        slot:SetMouseEnabled(false)
        if last then slot:SetAnchor(LEFT, last, RIGHT, gap, 0) end
        last = slot
        local dark = Texture(slot, "Dark", ICON, 0)
        dark:SetTexture("BlackmoonHerald/media/fr_flat.dds")
        dark:SetColor(0.04, 0.035, 0.03, 0.85)
        local entry = { slot = slot, icon = Texture(slot, "Icon", ICON, 1) }
        AddCounters(entry, slot)
        back[i] = entry
    end
    return back[FIRST], back[LAST]
end

-- Top of the skill bar on screen, second row included when it is shown.
function HUD.SkillBarTop()
    local entry = HUD.backRowShown and back[FIRST] or front[FIRST]
    local top = entry and entry.slot:GetTop()
    local badge = not HUD.backRowShown and HUD.SwapBadgeTop and HUD.SwapBadgeTop()
    return top and badge and zo_min(top, badge) or top
end

function HUD.BackSlot(number) return back[number] end

function HUD.AddFrontTimers(slotNumber, button)
    if front[slotNumber] or not button then return end
    local slot = button.slot
    local entry = { slot = slot, button = button }
    AddCounters(entry, slot)
    if slotNumber <= LAST then
        local sweep = WM:CreateControl(slot:GetName() .. "BlackmoonHeraldSweep", slot, CT_COOLDOWN)
        sweep:SetDimensions(ICON, ICON)
        sweep:SetAnchor(CENTER, slot, CENTER, 0, 0)
        sweep:SetFillColor(0, 0, 0, 0.55)
        sweep:SetDrawTier(DT_MEDIUM)
        sweep:SetDrawLayer(DL_OVERLAY)
        sweep:SetDrawLevel(2)
        sweep:SetMouseEnabled(false)
        entry.sweep = sweep
    end
    front[slotNumber] = entry
end

-- Seconds until the next potion, on the quickslot, with a dark veil that is wiped away.
local potion
function HUD.AddPotionTimer(slot)
    if potion then return end
    potion = { slot = slot, time = Label(slot, "PotionTime", "$(BOLD_FONT)|24|thick-outline", { 1, 0.93, 0.72 }, CENTER, 0) }
    potion.time:SetDimensions(SLOT, 30)
    local veil = WM:CreateControl(slot:GetName() .. "BlackmoonHeraldVeil", slot, CT_COOLDOWN)
    veil:SetDimensions(ICON, ICON)
    veil:SetAnchor(CENTER, slot, CENTER, 0, 0)
    veil:SetFillColor(0, 0, 0, 0.6)
    veil:SetDrawTier(DT_MEDIUM)
    veil:SetDrawLayer(DL_OVERLAY)
    veil:SetDrawLevel(2)
    veil:SetMouseEnabled(false)
    potion.veil = veil
end

-- "117/275" on the lower edge of the ultimate, on a dark strip so it reads on any picture.
-- The countdown of a running ultimate stands above it.
function HUD.AddUltimatePoints(slot)
    if value then return end
    value = Label(slot, "Points", "$(BOLD_FONT)|14|soft-shadow-thick", { 1, 0.9, 0.64 }, BOTTOM, -1)
    value:SetDimensions(SLOT, 16)
    value:SetDrawLevel(2)
    strip = Texture(slot, "PointsStrip", ICON, 1)
    strip:SetTexture("BlackmoonHerald/media/fr_flat.dds")
    strip:SetDimensions(ICON, 16)
    strip:ClearAnchors()
    strip:SetAnchor(BOTTOM, slot, BOTTOM, 0, (ICON - SLOT) / 2)
    strip:SetDrawTier(DT_HIGH)
    strip:SetDrawLayer(DL_BACKGROUND)
    strip:SetColor(0.03, 0.025, 0.02, 0.8)
    local time = front[ULTIMATE] and front[ULTIMATE].time
    if time then
        time:ClearAnchors()
        time:SetAnchor(BOTTOM, slot, BOTTOM, 0, -15)
    end
end

-- Ultimate ready: a gold edge that breathes for as long as it can be used, and above the
-- ultimate, where the second row has no slot, a short word at the moment it fills up.
local ready
local CUE = 2.5
local function CreateReady(slot)
    ready = { edges = {} }
    local thick, out = 3, 4
    for i, p in ipairs({ { TOPLEFT, SLOT + out * 2, thick }, { BOTTOMLEFT, SLOT + out * 2, thick }, { TOPLEFT, thick, SLOT + out * 2 }, { TOPRIGHT, thick, SLOT + out * 2 } }) do
        local e = Texture(slot, "Ready" .. i, 1, 1)
        e:SetTexture("BlackmoonHerald/media/fr_flat.dds")
        e:SetDimensions(p[2], p[3])
        e:ClearAnchors()
        e:SetAnchor(p[1], slot, p[1], (p[1] == TOPRIGHT) and out or -out, (p[1] == BOTTOMLEFT) and out or -out)
        e:SetDrawTier(DT_HIGH)
        e:SetDrawLayer(DL_BACKGROUND)
        e:SetHidden(true)
        ready.edges[i] = e
    end
    ready.shine = Texture(slot, "ReadyShine", ICON, 1)
    ready.shine:SetTexture("BlackmoonHerald/media/fr_flat.dds")
    ready.shine:SetBlendMode(TEX_BLEND_MODE_ADD)
    ready.shine:SetHidden(true)
    ready.word = Label(slot, "ReadyWord", "$(ANTIQUE_FONT)|19|soft-shadow-thick", { 1, 0.84, 0.42 }, TOP, -44)
    ready.word:SetDimensions(110, 40)
    ready.word:SetText("Ready")
    ready.word:SetHidden(true)
end

local function UpdateReady(slot, points, cost)
    if not ready then CreateReady(slot) end
    local is = HUD.sv.ultimateReady and cost > 0 and points >= cost and not IsUnitDead("player")
    local now = GetFrameTimeSeconds()
    -- Only when it fills up, not at every loading screen or when the weapons are swapped.
    if is and ready.was == false and ready.cost == cost and (now - (ready.said or -60)) > 5 then ready.said = now end
    if cost > 0 then ready.was, ready.cost = is, cost end
    local glow = is and 0.5 + 0.5 * math.sin(now * 3.5) or 0
    for _, e in ipairs(ready.edges) do
        e:SetHidden(not is)
        if is then e:SetColor(1, 0.72 + 0.12 * glow, 0.25, 0.45 + 0.55 * glow) end
    end
    local t = ready.said and now - ready.said or CUE
    ready.shine:SetHidden(not is or t >= 0.9)
    if t < 0.9 then ready.shine:SetColor(1, 0.75, 0.3, 0.5 * (1 - t / 0.9)) end
    ready.word:SetHidden(t >= CUE)
    if t < CUE then ready.word:SetAlpha(zo_clamp(zo_min(t * 6, (CUE - t) * 1.6), 0, 1)) end
end

local function Write(label, text)
    if label.shown ~= text then
        label.shown = text
        label:SetText(text)
    end
end

local function UpdatePotion(now)
    if not HUD.sv.potion then
        potion.ends = nil
        potion.veil:SetHidden(true)
        Write(potion.time, "")
        return
    end
    local left, length, global = GetSlotCooldownInfo(GetCurrentQuickslot(), HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
    local running = left and left > 0 and not global and length > 1500
    if running and (not potion.ends or zo_abs(potion.ends - now - left) > 1200) then
        potion.ends = now + left
        potion.veil:SetHidden(false)
        potion.veil:StartCooldown(left, length, CD_TYPE_RADIAL, CD_TIME_TYPE_TIME_UNTIL, false)
    elseif not running and potion.ends then
        potion.ends = nil
        potion.veil:SetHidden(true)
    end
    left = running and zo_max(potion.ends - now, 0) / 1000 or 0
    Write(potion.time, left >= 10 and string.format("%d", left) or left > 0.05 and string.format("%.1f", left) or "")
end

-- The game's value does not move every moment, so it is counted down between changes.
local function Count(entry, slotNumber, hotbar, now)
    local left = GetActionSlotEffectTimeRemaining(slotNumber, hotbar) or 0
    if entry.hotbar ~= hotbar or entry.read ~= left then
        entry.hotbar, entry.read, entry.ends = hotbar, left, now + left
    end
    left = left > 0 and (entry.ends - now) / 1000 or 0
    local text = ""
    if left >= 100 then
        text = string.format("%dm", zo_floor(left / 60))
    elseif left >= 10 then
        text = string.format("%d", left)
    elseif left > 0.05 then
        text = string.format("%.1f", left)
    end
    Write(entry.time, text)
    local stacks = GetActionSlotEffectStackCount(slotNumber, hotbar) or 0
    Write(entry.stack, stacks > 0 and tostring(stacks) or "")
end

local function OtherHotbar(active)
    if active == HOTBAR_CATEGORY_PRIMARY then return HOTBAR_CATEGORY_BACKUP end
    if active == HOTBAR_CATEGORY_BACKUP then return HOTBAR_CATEGORY_PRIMARY end
end

local function Update()
    if not holder then return end
    local now, active = GetFrameTimeMilliseconds(), GetActiveHotbarCategory()
    for number, entry in pairs(front) do
        Count(entry, number, active, now)
        for _, key in ipairs({ "timerText", "timerOverlay", "stackCountText" }) do
            if entry.button[key] then entry.button[key]:SetAlpha(0) end
        end
        if HUD.IsPad() then HUD.QuietPadArt(entry.button) end
    end
    local other, used = OtherHotbar(active), false
    if other then
        for number, entry in pairs(back) do
            local icon = GetSlotTexture(number, other)
            local has = icon and icon ~= "" and IsSlotUsed(number, other)
            if has and entry.file ~= icon then
                entry.file = icon
                entry.icon:SetTexture(icon)
            end
            entry.icon:SetHidden(not has)
            if has then used = true end
            Count(entry, number, other, now)
        end
    end
    holder:SetHidden(not used) -- nothing on the second weapon yet, or a transformation
    HUD.backRowShown = used
    if potion then UpdatePotion(now) end
    if value then
        local cost = GetSlotAbilityCost(ULTIMATE, COMBAT_MECHANIC_FLAGS_ULTIMATE, active) or 0
        local points = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE)
        Write(value, cost > 0 and string.format("%d/%d", points, cost) or "")
        strip:SetHidden(cost <= 0)
        UpdateReady(value:GetParent(), points, cost)
    end
end

local function Sweep()
    for number, entry in pairs(front) do
        if entry.sweep then
            local left, length, global = GetSlotCooldownInfo(number)
            if global and left > 0 and length > 0 then
                entry.sweep:SetHidden(false)
                entry.sweep:StartCooldown(left, length, CD_TYPE_RADIAL, CD_TIME_TYPE_TIME_UNTIL, false)
            end
        end
    end
end

local function Guard(name, f)
    return function()
        local ok, message = pcall(f)
        if not ok then
            HUD.sv.timerError = tostring(message)
            EM:UnregisterForUpdate(name)
        end
    end
end

function HUD.InitTimers()
    EM:RegisterForUpdate(NAME, 100, Guard(NAME, Update))
    EM:RegisterForEvent(NAME, EVENT_ACTION_UPDATE_COOLDOWNS, Guard("none", Sweep))
    EM:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        pcall(HUD.SetGameSetting, "backRow", SETTING_TYPE_UI, UI_SETTING_SHOW_ACTION_BAR_BACK_ROW, "false")
        pcall(HUD.SetGameSetting, "ultimate", SETTING_TYPE_UI, UI_SETTING_ULTIMATE_NUMBER, "false")
    end)
end

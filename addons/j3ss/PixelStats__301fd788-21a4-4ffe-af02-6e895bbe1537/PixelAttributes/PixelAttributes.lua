PixelAttributes = PixelAttributes or {}
local PA = PixelAttributes
PA.name = "PixelAttributes"

local PAD, ICON, ROW, TITLE_H = 4, 9, 12, 12
local COLUMN_GAP = 8
local FLASH_MS, PEEK_MS, HIDE_DELAY_MS, SWAP_QUIET_MS = 1500, 8000, 100, 500
local RESIST_PER_PERCENT = 660    -- level 50 / CP160
local CRIT_RESIST_PER_PERCENT = 66

-- Same order as the panel, top to bottom.
PA.rows = {
    { key = "spellCrit",  label = "SPELL CRIT",  name = "Spell Critical",      stat = STAT_SPELL_CRITICAL,      kind = "crit" },
    { key = "weaponCrit", label = "WEAPON CRIT", name = "Weapon Critical",     stat = STAT_CRITICAL_STRIKE,     kind = "crit" },
    { key = "spellDmg",   label = "SPELL DMG",   name = "Spell Damage",        stat = STAT_SPELL_POWER,         kind = "flat" },
    { key = "weaponDmg",  label = "WEAPON DMG",  name = "Weapon Damage",       stat = STAT_POWER,               kind = "flat" },
    { key = "critRes",    label = "CRIT RES",    name = "Critical Resistance", stat = STAT_CRITICAL_RESISTANCE, kind = "critres" },
    { key = "spellRes",   label = "SPELL RES",   name = "Spell Resistance",    stat = STAT_SPELL_RESIST,        kind = "resist" },
    { key = "physRes",    label = "PHYS RES",    name = "Physical Resistance", stat = STAT_PHYSICAL_RESIST,     kind = "resist" },
    -- extras, off by default
    { key = "spellPen", label = "SPELL PEN", name = "Spell Penetration", stat = STAT_SPELL_PENETRATION, kind = "flat" },
    { key = "physPen", label = "PHYS PEN", name = "Physical Penetration", stat = STAT_PHYSICAL_PENETRATION, kind = "flat" },
    { key = "maxHealth", label = "MAX HP", name = "Max Health", stat = STAT_HEALTH_MAX, kind = "flat" },
    { key = "maxMagicka", label = "MAX MAG", name = "Max Magicka", stat = STAT_MAGICKA_MAX, kind = "flat" },
    { key = "maxStamina", label = "MAX STAM", name = "Max Stamina", stat = STAT_STAMINA_MAX, kind = "flat" },
    { key = "healthRec", label = "HP REC", name = "Health Recovery (in combat)", stat = STAT_HEALTH_REGEN_COMBAT, kind = "flat" },
    { key = "magickaRec", label = "MAG REC", name = "Magicka Recovery (in combat)", stat = STAT_MAGICKA_REGEN_COMBAT, kind = "flat" },
    { key = "staminaRec", label = "STAM REC", name = "Stamina Recovery (in combat)", stat = STAT_STAMINA_REGEN_COMBAT, kind = "flat" },
}

PA.defaults = {
    x = 0.02, y = 0.4,
    size = 2,
    columns = 1,
    showTitle = true, showLabels = true, showFrame = true,
    background = 0.75,
    pve = true, pvp = true, combatOnly = false,
    resistPercent = false,
    flash = true,
    unlocked = false,
    show = { spellCrit = true, weaponCrit = true, spellDmg = true, weaponDmg = true, critRes = true, spellRes = true, physRes = true,
        spellPen = false, physPen = false, maxHealth = false, maxMagicka = false, maxStamina = false, healthRec = false, magickaRec = false, staminaRec = false },
    colors = {
        spellCrit  = { 0.72, 0.45, 1.00, 1 },
        weaponCrit = { 1.00, 0.72, 0.20, 1 },
        spellDmg   = { 0.30, 0.65, 1.00, 1 },
        weaponDmg  = { 1.00, 0.38, 0.30, 1 },
        critRes    = { 1.00, 0.55, 0.75, 1 },
        spellRes   = { 0.30, 0.85, 0.90, 1 },
        physRes    = { 0.55, 0.85, 0.35, 1 },
        spellPen = { 0.55, 0.60, 1.00, 1 },
        physPen = { 1.00, 0.55, 0.25, 1 },
        maxHealth = { 0.95, 0.25, 0.30, 1 },
        maxMagicka = { 0.25, 0.50, 1.00, 1 },
        maxStamina = { 0.30, 0.80, 0.30, 1 },
        healthRec = { 1.00, 0.50, 0.50, 1 },
        magickaRec = { 0.50, 0.72, 1.00, 1 },
        staminaRec = { 0.60, 0.95, 0.50, 1 },
        text   = { 0.96, 0.94, 0.86, 1 },
        title  = { 1.00, 0.85, 0.40, 1 },
        border = { 0.55, 0.50, 0.75, 1 },
        back   = { 0.07, 0.06, 0.13, 1 },
        up     = { 0.35, 1.00, 0.40, 1 },
        down   = { 1.00, 0.30, 0.30, 1 },
    },
}

local shown, live = {}, {}     -- rows on screen; per-row value state
local peekUntil, quietUntil, refreshQueued = 0, 0, false

local function UIScale()
    local s = GetUIGlobalScale()
    return (s and s > 0) and s or 1
end

-- Real screen pixels per art pixel. Size 2 (100%) is two pixels on a 1080p screen.
local function PixelUnit()
    return PA.sv.size * GuiRoot:GetHeight() * UIScale() / 1080
end

local function Snap(v)
    local scale = UIScale()
    return math.floor(v * scale + 0.5) / scale
end

local function ReadRow(row)
    local value = GetPlayerStat(row.stat, STAT_BONUS_OPTION_APPLY_BONUS) or 0
    if row.kind == "crit" then
        value = GetCriticalStrikeChance(value)
        return value, string.format("%.1f%%", value)
    elseif PA.sv.resistPercent and row.kind == "resist" then
        return value, string.format("%.1f%%", math.min(50, value / RESIST_PER_PERCENT))
    elseif PA.sv.resistPercent and row.kind == "critres" then
        return value, string.format("%.1f%%", value / CRIT_RESIST_PER_PERCENT)
    end
    return value, string.format("%d", value)
end

local function DrawValue(row)
    local s, sv = live[row.key], PA.sv
    local color = sv.colors.text
    if s.flash == 1 then color = sv.colors.up elseif s.flash == -1 then color = sv.colors.down end
    row.painter:Begin(PA.unit, UIScale())
    row.painter:Text(s.text, row.right - PA.TextWidth(s.text), row.y + 1, color)
    row.painter:Finish()
end

local function FlashTick()
    local now, busy = GetFrameTimeMilliseconds(), false
    for _, row in ipairs(PA.rows) do
        local s = live[row.key]
        if s and s.flash then
            if now >= s.flashEnd then
                s.flash = nil
                if shown[row.key] then DrawValue(row) end
            else
                busy = true
            end
        end
    end
    if not busy then EVENT_MANAGER:UnregisterForUpdate(PA.name .. "Flash") end
end

function PA.Refresh(force)
    if not PA.unit then return end
    local now, started = GetFrameTimeMilliseconds(), false
    for _, row in ipairs(PA.rows) do
        if shown[row.key] then
            local value, text = ReadRow(row)
            local s = live[row.key]
            if not s then
                live[row.key] = { value = value, text = text }
                DrawValue(row)
            elseif force or text ~= s.text then
                if PA.sv.flash and not force and now >= quietUntil and value ~= s.value then
                    s.flash = value > s.value and 1 or -1
                    s.flashEnd = now + FLASH_MS
                    started = true
                end
                s.value, s.text = value, text
                DrawValue(row)
            end
        end
    end
    if started then
        EVENT_MANAGER:UnregisterForUpdate(PA.name .. "Flash")
        EVENT_MANAGER:RegisterForUpdate(PA.name .. "Flash", 100, FlashTick)
    end
end

-- Stats can change many times in one moment in a fight; redraw at most 10x a second.
local function QueueRefresh()
    if refreshQueued then return end
    refreshQueued = true
    zo_callLater(function()
        refreshQueued = false
        PA.Refresh()
    end, 100)
end

-- Your two bars have different stats, so a swap would flash nearly every row. Update quietly instead.
local function OnBarSwap()
    quietUntil = GetFrameTimeMilliseconds() + SWAP_QUIET_MS
    QueueRefresh()
end

-- In combat, also re-read the stats 5x a second in case the game skips an update event.
-- Only numbers that really changed are redrawn.
local function UpdateCombat()
    EVENT_MANAGER:UnregisterForUpdate(PA.name .. "Combat")
    if IsUnitInCombat("player") then
        EVENT_MANAGER:RegisterForUpdate(PA.name .. "Combat", 200, function() PA.Refresh() end)
    end
    PA.Refresh()
    PA.UpdateVisibility()
end

function PA.Place()
    local freeX = math.max(0, GuiRoot:GetWidth() - PA.window:GetWidth())
    local freeY = math.max(0, GuiRoot:GetHeight() - PA.window:GetHeight())
    PA.window:ClearAnchors()
    PA.window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, Snap(PA.sv.x * freeX), Snap(PA.sv.y * freeY))
end

function PA.Layout()
    local sv, u = PA.sv, PixelUnit()
    local c = sv.colors
    PA.unit = u

    local list = {}
    for _, row in ipairs(PA.rows) do
        shown[row.key] = sv.show[row.key]
        row.painter.control:SetHidden(not shown[row.key])
        if shown[row.key] then list[#list + 1] = row end
    end
    PA.rowCount = #list

    -- Fill each column top to bottom, sharing the rows out evenly.
    local top = PAD + (sv.showTitle and TITLE_H or 0)
    local cols = math.max(1, math.min(sv.columns, #list))
    local base, extra = math.floor(#list / cols), #list % cols
    local tallest = base + (extra > 0 and 1 or 0)
    local valueW = PA.TextWidth("100.0%")
    local x, n, dividers = PAD, 0, {}
    for col = 1, cols do
        local count, labelW = base + (col <= extra and 1 or 0), 0
        if sv.showLabels then
            for k = n + 1, n + count do labelW = math.max(labelW, PA.TextWidth(list[k].label)) end
        end
        local colW = ICON + 4 + (labelW > 0 and labelW + 7 or 0) + valueW
        for k = 1, count do
            local row = list[n + k]
            row.x, row.right, row.y = x, x + colW, top + (k - 1) * ROW
        end
        n = n + count
        x = x + colW
        if col < cols then
            dividers[#dividers + 1] = x + COLUMN_GAP / 2
            x = x + COLUMN_GAP + 1
        end
    end
    PA.width = x + PAD
    if sv.showTitle then PA.width = math.max(PA.width, PA.TextWidth("STATS") + PAD * 2) end
    PA.height = top + tallest * ROW - (ROW - ICON) + PAD
    local w, h = PA.width, PA.height

    -- If the panel would be bigger than the screen, use the largest size that fits.
    local scale = UIScale()
    u = math.min(u, GuiRoot:GetHeight() * scale / (h + 2), GuiRoot:GetWidth() * scale / (w + 2))
    PA.unit = u

    PA.window:SetDimensions(math.floor(w * u + 0.5) / scale, math.floor(h * u + 0.5) / scale)
    local p = PA.frame
    p:Begin(u, scale)
    if sv.background > 0 then
        p:Rect(0, 0, w, h, c.back[1], c.back[2], c.back[3], sv.background, 0)
    end
    if sv.showFrame then
        local b = c.border
        -- black outline with cut corners, then a lit top/left and shaded bottom/right bevel
        p:Rect(0, -1, w, 1, 0, 0, 0, 1, 1)
        p:Rect(0, h, w, 1, 0, 0, 0, 1, 1)
        p:Rect(-1, 0, 1, h, 0, 0, 0, 1, 1)
        p:Rect(w, 0, 1, h, 0, 0, 0, 1, 1)
        p:Rect(0, 0, w, 1, b[1], b[2], b[3], 1, 2)
        p:Rect(0, 1, 1, h - 1, b[1], b[2], b[3], 1, 2)
        p:Rect(1, h - 1, w - 1, 1, b[1] * 0.45, b[2] * 0.45, b[3] * 0.45, 1, 2)
        p:Rect(w - 1, 1, 1, h - 2, b[1] * 0.45, b[2] * 0.45, b[3] * 0.45, 1, 2)
    end
    if sv.showTitle then
        p:Text("STATS", math.floor((w - PA.TextWidth("STATS")) / 2), PAD - 1, c.title)
        p:Rect(PAD, PAD + 8, w - PAD * 2, 1, c.border[1] * 0.6, c.border[2] * 0.6, c.border[3] * 0.6, 1, 2)
    end
    for _, dx in ipairs(dividers) do
        p:Rect(dx, top, 1, tallest * ROW - (ROW - ICON), c.border[1] * 0.6, c.border[2] * 0.6, c.border[3] * 0.6, 1, 2)
    end
    for _, row in ipairs(list) do
        p:Icon(row.key, row.x, row.y, c[row.key])
        if sv.showLabels then p:Text(row.label, row.x + ICON + 4, row.y + 1, c[row.key]) end
    end
    p:Finish()

    PA.Place()
    PA.Refresh(true)
    PA.UpdateVisibility()
end

-- Every screen the panel belongs on, including while you are using siege.
local function HudScenes()
    return { HUD_SCENE, HUD_UI_SCENE, SIEGE_BAR_SCENE, SIEGE_BAR_UI_SCENE }
end

local function OnHud()
    for _, scene in pairs(HudScenes()) do
        if scene:IsShowing() then return true end
    end
    return false
end

-- The game hides one screen a moment before showing the next. Waiting briefly before
-- hiding stops the panel blinking when it moves between two screens it belongs on.
local function OnSceneChange()
    if OnHud() then
        PA.UpdateVisibility()
    else
        zo_callLater(PA.UpdateVisibility, HIDE_DELAY_MS)
    end
end

function PA.UpdateVisibility()
    local sv, show = PA.sv, false
    local peeking = GetFrameTimeMilliseconds() < peekUntil and not OnHud()
    if (PA.rowCount or 0) == 0 then
        show = false
    elseif peeking then
        show = true
    elseif OnHud() then
        local pvp = IsPlayerInAvAWorld() or IsActiveWorldBattleground()
        show = (pvp and sv.pvp) or (not pvp and sv.pve)
        if sv.combatOnly and not IsUnitInCombat("player") then show = false end
    end
    PA.window:SetDrawTier(peeking and DT_HIGH or DT_LOW)
    PA.window:SetMouseEnabled(sv.unlocked)
    PA.window:SetMovable(sv.unlocked)
    PA.window:SetHidden(not show)
end

-- Show the panel over the settings menu for a few seconds after each change.
function PA.Peek()
    peekUntil = GetFrameTimeMilliseconds() + PEEK_MS
    PA.UpdateVisibility()
    zo_callLater(PA.UpdateVisibility, PEEK_MS + 50)
end

function PA.ResetSettings()
    for k, v in pairs(PA.defaults) do
        PA.sv[k] = type(v) == "table" and ZO_DeepTableCopy(v) or v
    end
    PA.Layout()
    PA.Peek()
end

local function OnLoaded(_, addonName)
    if addonName ~= PA.name then return end
    EVENT_MANAGER:UnregisterForEvent(PA.name, EVENT_ADD_ON_LOADED)
    PA.sv = ZO_SavedVars:NewAccountWide("PixelAttributesSV", 1, nil, PA.defaults)

    local window = WINDOW_MANAGER:CreateTopLevelWindow("PixelAttributesWindow")
    window:SetClampedToScreen(true)
    window:SetHidden(true)
    window:SetHandler("OnMoveStop", function(self)
        local freeX = math.max(1, GuiRoot:GetWidth() - self:GetWidth())
        local freeY = math.max(1, GuiRoot:GetHeight() - self:GetHeight())
        PA.sv.x = zo_clamp(self:GetLeft() / freeX, 0, 1)
        PA.sv.y = zo_clamp(self:GetTop() / freeY, 0, 1)
        PA.Place()
    end)
    PA.window = window
    PA.frame = PA.NewPainter(window)
    for _, row in ipairs(PA.rows) do row.painter = PA.NewPainter(window) end

    PA.Layout()
    PA.CreateSettings()

    for _, scene in pairs(HudScenes()) do scene:RegisterCallback("StateChange", OnSceneChange) end
    EVENT_MANAGER:RegisterForEvent(PA.name, EVENT_STATS_UPDATED, QueueRefresh)
    EVENT_MANAGER:AddFilterForEvent(PA.name, EVENT_STATS_UPDATED, REGISTER_FILTER_UNIT_TAG, "player")
    EVENT_MANAGER:RegisterForEvent(PA.name, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, OnBarSwap)
    EVENT_MANAGER:RegisterForEvent(PA.name, EVENT_PLAYER_COMBAT_STATE, UpdateCombat)
    EVENT_MANAGER:RegisterForEvent(PA.name, EVENT_PLAYER_ACTIVATED, function() PA.Layout() UpdateCombat() end)
    EVENT_MANAGER:RegisterForEvent(PA.name, EVENT_SCREEN_RESIZED, function() PA.Layout() end)
end
EVENT_MANAGER:RegisterForEvent(PA.name, EVENT_ADD_ON_LOADED, OnLoaded)

-- Fury's Tank Tools - Battle Box (live fight numbers)
-- A small box of its own with what is happening in the fight right now. None of it is the same as
-- the meter: the meter shows your stats, this box shows the fight.
--   Fight         how long this fight has gone on (grey once it is over)
--   Taunt up      how much of the time the mobs you taunted were taunted by you (Taunts.lua)
--   Block up      how much of the fight you held block
--   Health, Stamina, Magicka  the average level this fight (% of max) and the time spent under 25%
--   Damage taken  all damage you took this fight, and per second over the last 5 seconds
--   If base only  what that damage would have been with only your resistances: each hit divided
--                 back by your block and damage reduction (Protection, champion stars) at that
--                 moment, and shielded damage added back the same way
--   Healing in    all healing you got this fight, and per second over the last 5 seconds
--   Shielded      damage your shields soaked up this fight
--   Hits blocked  how many enemy hits you blocked, of all enemy hits (damage over time is no hit)
--   Biggest hit   the most damage one hit did to you this fight
--   Debuffs       optional: uptime of Major Breach, Minor Breach, Minor Vulnerability and Off
--                 Balance on your target (the same reading as the tank page, Page.lua)
--   Missed blocks optional line, from MissedBlocks.lua
-- The numbers start over when a new fight starts (after more than 3 seconds out of combat), and
-- the last fight's numbers stay until then. Read from the game's combat events on you, and
-- every half second while you fight. Written from scratch.

local TT = FurysTankTools

local TICK = 500
local NAME = "FurysTankTools_Mini"
local ROW_H, WIDTH, PAD = 18, 210, 6
local WINDOW_MS = 5000     -- "per second" is over the last 5 seconds
local NEW_FIGHT_GAP = 3000 -- ms out of combat before the next fight starts new numbers
local LOW = 0.25           -- a resource under this share of max counts as low
local RESOURCES = {
    { key = "health",  power = POWERTYPE_HEALTH },
    { key = "stamina", power = POWERTYPE_STAMINA },
    { key = "magicka", power = POWERTYPE_MAGICKA },
}

local function UptimeTip(text)
    return text .. " Green 90% or more, yellow 70% or more."
end

local ROWS = {
    { key = "fight",   label = "Fight",
      tip = "How long this fight has gone on. Grey once the fight is over; the numbers stay until the next fight starts." },
    { key = "taunt",   label = "Taunt up",
      tip = UptimeTip("How much of the time the mobs you taunted this fight were taunted by you, from your first taunt on each until it died. All of them together; the tank page lists them one by one.") },
    { key = "block",   label = "Block up",
      tip = "How much of the fight you held block (read every half second)." },
    { key = "health",  label = "Health",
      tip = "Your average health this fight, as a share of your max, then how long it was under 25%. Green 60% or more, yellow 35% or more, red under that." },
    { key = "stamina", label = "Stamina",
      tip = "Your average stamina this fight, as a share of your max, then how long it was under 25%. A tank who runs out can't block or roll. Green 60% or more, yellow 35% or more, red under that." },
    { key = "magicka", label = "Magicka",
      tip = "Your average magicka this fight, as a share of your max, then how long it was under 25%. Green 60% or more, yellow 35% or more, red under that." },
    { key = "taken",   label = "Damage taken",
      tip = "All the damage you took this fight (after your resistances, block and shields), then how much per second over the last 5 seconds (once the fight is over: the average for the whole fight)." },
    { key = "base",    label = "If base only",
      tip = "What the damage you took this fight would have been with only your resistances working: no block, no Major/Minor Protection, no defensive champion stars and no damage shields. Then how much of that your active mitigation saved. Worked out from each hit you took and your numbers at that moment. Other things that cut damage (Evasion, sets, passives, Maim on the enemy) stay in both numbers." },
    { key = "healed",  label = "Healing in",
      tip = "All the healing you got this fight (from you and from others, only what actually healed you), then how much per second over the last 5 seconds (once the fight is over: the average for the whole fight)." },
    { key = "shield",  label = "Shielded",
      tip = "The damage your damage shields soaked up this fight." },
    { key = "blocked", label = "Hits blocked",
      tip = "How many enemy hits you blocked, of all the enemy hits on you this fight. Damage over time is not counted as a hit. Green 70% or more, yellow 40% or more." },
    { key = "biggest", label = "Biggest hit",
      tip = "The most damage one hit did to you this fight (after your resistances, block and shields)." },
    { key = "majorBreach", label = "Major Breach", debuff = true,
      tip = UptimeTip("How much of the fight Major Breach was on your target (the boss, or with no boss the enemy under your crosshair). From anyone in your group.") },
    { key = "minorBreach", label = "Minor Breach", debuff = true,
      tip = UptimeTip("How much of the fight Minor Breach was on your target (Crusher and others). From anyone in your group.") },
    { key = "minorVuln", label = "Minor Vuln", debuff = true,
      tip = UptimeTip("How much of the fight Minor Vulnerability was on your target. From anyone in your group.") },
    { key = "offBalance", label = "Off Balance", debuff = true,
      tip = UptimeTip("How much of the fight Off Balance was on your target. From anyone in your group.") },
    { key = "missed",  label = "Missed blocks", missed = true, tip = function() return TT.MissedTip() end },
}

-- The lines, for the per-line switches in the settings (missed blocks has its own switch).
TT.MINI_LINES = {}
for _, spec in ipairs(ROWS) do
    if not spec.missed then
        TT.MINI_LINES[#TT.MINI_LINES + 1] = { key = spec.key, label = spec.label, debuff = spec.debuff,
            tip = spec.tip }
    end
end

local DEBUFF_NAMES = {
    majorBreach = "Major Breach", minorBreach = "Minor Breach",
    minorVuln = "Minor Vulnerability", offBalance = "Off Balance",
}

local win, box, bg, edge, closeX
local rows = {}
local running = false
local listening = false
local sampling = false
local shownCount = 0       -- lines the box was last sized for
local Layout               -- defined below Update

-- The fight's numbers.
local function NewFight(now)
    return { startMs = now, endMs = nil, zone = zo_strformat("<<1>>", GetUnitZone("player")), boss = nil, taken = 0, healed = 0, shield = 0, hits = 0, blocks = 0,
             biggest = 0, base = 0, recentTaken = {}, recentHealed = {}, samples = 0, blockSamples = 0,
             level = { health = 0, stamina = 0, magicka = 0 }, low = { health = 0, stamina = 0, magicka = 0 } }
end
local fight = NewFight(0)
local active = { physical = 1, spell = 1, block = 1 }   -- TT.ActiveLeft(), read every half second

local PHYSICAL = {
    [DAMAGE_TYPE_PHYSICAL] = true, [DAMAGE_TYPE_BLEED] = true,
    [DAMAGE_TYPE_POISON] = true, [DAMAGE_TYPE_DISEASE] = true,
}
local outSince = 0         -- when combat last ended (0: in combat or never)

local function Short(n)
    if n >= 1000000 then return string.format("%.2fm", n / 1000000) end
    if n >= 1000 then return string.format("%.1fk", n / 1000) end
    return tostring(zo_round(n))
end

local function Duration(ms)
    local seconds = math.floor(ms / 1000)
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

-- Sum per second over the last 5 seconds; also drops what is older.
local function PerSecond(list, now)
    local sum, keep = 0, {}
    for _, entry in ipairs(list) do
        if now - entry.ms <= WINDOW_MS then
            sum = sum + entry.value
            keep[#keep + 1] = entry
        end
    end
    return sum / (WINDOW_MS / 1000), keep
end

local DAMAGE = {
    [ACTION_RESULT_DAMAGE] = "hit", [ACTION_RESULT_CRITICAL_DAMAGE] = "hit",
    [ACTION_RESULT_BLOCKED_DAMAGE] = "blocked",
    [ACTION_RESULT_DOT_TICK] = "dot", [ACTION_RESULT_DOT_TICK_CRITICAL] = "dot",
}
local HEAL = {
    [ACTION_RESULT_HEAL] = true, [ACTION_RESULT_CRITICAL_HEAL] = true,
    [ACTION_RESULT_HOT_TICK] = true, [ACTION_RESULT_HOT_TICK_CRITICAL] = true,
}

local function OnCombatEvent(_, result, isError, _, _, _, _, sourceType, _, _, hitValue, _, damageType)
    if isError or hitValue <= 0 then return end
    if not TT.FightTracking() then return end
    local now = GetFrameTimeMilliseconds()
    if HEAL[result] then
        fight.healed = fight.healed + hitValue
        fight.recentHealed[#fight.recentHealed + 1] = { ms = now, value = hitValue }
        return
    end
    local reductionLeft = PHYSICAL[damageType] and active.physical or active.spell
    if result == ACTION_RESULT_DAMAGE_SHIELDED then
        fight.shield = fight.shield + hitValue
        fight.base = fight.base + hitValue / reductionLeft
        return
    end
    local kind = DAMAGE[result]
    if not kind then return end
    fight.taken = fight.taken + hitValue
    local left = reductionLeft * (kind == "blocked" and active.block or 1)
    fight.base = fight.base + hitValue / math.max(left, 0.05)
    fight.recentTaken[#fight.recentTaken + 1] = { ms = now, value = hitValue }
    local enemy = sourceType ~= COMBAT_UNIT_TYPE_PLAYER and sourceType ~= COMBAT_UNIT_TYPE_PLAYER_PET
    if kind ~= "dot" and enemy then
        fight.hits = fight.hits + 1
        if kind == "blocked" then fight.blocks = fight.blocks + 1 end
        fight.biggest = math.max(fight.biggest, hitValue)
    end
end

local function OnFightState(_, inCombat)
    local now = GetFrameTimeMilliseconds()
    if inCombat then
        if not TT.FightTracking() then return end
        if outSince == 0 and fight.startMs > 0 and fight.endMs == nil then return end
        if fight.startMs == 0 or now - outSince > NEW_FIGHT_GAP then
            fight = NewFight(now)
            TT.DetailsNewFight(now)
        else
            fight.endMs = nil   -- a short break: the same fight goes on
            TT.DetailsResume()
        end
        outSince = 0
    elseif fight.startMs > 0 and fight.endMs == nil then
        outSince = now
        fight.endMs = now
        TT.DetailsFightEnded()
        -- Saved fights (Page.lua): once it is clear the fight is over (no new fight started
        -- within the gap), save it once.
        local ended = fight
        zo_callLater(function()
            if ended ~= fight or not ended.endMs or ended.saved or IsUnitInCombat("player") then return end
            ended.saved = true
            TT.FightEnded({ boss = ended.boss, zone = ended.zone, durationMs = ended.endMs - ended.startMs })
        end, NEW_FIGHT_GAP + 500)
    end
end

local function Listen(want)
    if want == listening then return end
    listening = want
    if want then
        EVENT_MANAGER:RegisterForEvent(NAME .. "Combat", EVENT_COMBAT_EVENT, OnCombatEvent)
        EVENT_MANAGER:AddFilterForEvent(NAME .. "Combat", EVENT_COMBAT_EVENT,
            REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
        EVENT_MANAGER:RegisterForEvent(NAME .. "Fight", EVENT_PLAYER_COMBAT_STATE, OnFightState)
        if IsUnitInCombat("player") then OnFightState(nil, true) end
    else
        EVENT_MANAGER:UnregisterForEvent(NAME .. "Combat", EVENT_COMBAT_EVENT)
        EVENT_MANAGER:UnregisterForEvent(NAME .. "Fight", EVENT_PLAYER_COMBAT_STATE)
    end
end

local function Set(key, text, color)
    rows[key].value:SetText(text)
    TT.Theme.Paint(rows[key].value, color)
end

-- One sample every half second while the fight goes on: block, resources, and your block and
-- damage reduction numbers for "If base only". Runs while the Battle Box or "Track fights for the
-- page" is on, even with the box hidden, so the tank page always has every number.
local function Sample()
    if not TT.FightTracking() then return end
    active = TT.ActiveLeft()
    if fight.startMs > 0 and fight.endMs == nil and IsUnitInCombat("player") and not IsUnitDead("player") then
        if not fight.boss and DoesUnitExist("boss1") then
            fight.boss = zo_strformat("<<1>>", GetUnitName("boss1"))
        end
        fight.samples = fight.samples + 1
        if IsBlockActive() then fight.blockSamples = fight.blockSamples + 1 end
        for _, resource in ipairs(RESOURCES) do
            local current, maximum = GetUnitPower("player", resource.power)
            local share = maximum > 0 and current / maximum or 0
            fight.level[resource.key] = fight.level[resource.key] + share
            if share < LOW then fight.low[resource.key] = fight.low[resource.key] + 1 end
        end
    end
end

local function Uptime(share)
    local T = TT.Theme
    if not share then return "-", T.MUTED end
    return string.format("%d%%", zo_round(share * 100)),
        share >= 0.9 and T.GOOD or share >= 0.7 and T.WARN or T.BAD
end

-- Every line of the fight, whatever is switched off: { key, label, tip, text, color }, in the
-- box's order. Used by the Battle Box and by "Your last fight" on the tank page.
function TT.LiveLines(now)
    local T = TT.Theme
    local v = {}
    if fight.startMs == 0 then
        v.fight = { "-", T.MUTED }
    else
        v.fight = { Duration((fight.endMs or now) - fight.startMs), fight.endMs and T.MUTED or T.TEXT }
    end
    v.taunt = { Uptime(TT.TauntUptime(now)) }
    if fight.samples == 0 then
        v.block = { "-", T.MUTED }
    else
        v.block = { string.format("%d%%", zo_round(fight.blockSamples / fight.samples * 100)), T.TEXT }
    end
    for _, resource in ipairs(RESOURCES) do
        local key = resource.key
        if fight.samples == 0 then
            v[key] = { "-", T.MUTED }
        else
            local average = fight.level[key] / fight.samples
            local lowSeconds = fight.low[key] * TICK / 1000
            local text = string.format("%d%%", zo_round(average * 100))
            if lowSeconds >= 1 then text = text .. ", low " .. Duration(lowSeconds * 1000) end
            v[key] = { text, average >= 0.6 and T.GOOD or average >= 0.35 and T.WARN or T.BAD }
        end
    end
    local takenRate, healedRate
    takenRate, fight.recentTaken = PerSecond(fight.recentTaken, now)
    healedRate, fight.recentHealed = PerSecond(fight.recentHealed, now)
    -- While the fight goes on: the last 5 seconds. Once it is over: the average for the whole fight.
    local rateWord = ""
    if fight.endMs and fight.endMs > fight.startMs then
        local seconds = (fight.endMs - fight.startMs) / 1000
        takenRate, healedRate, rateWord = fight.taken / seconds, fight.healed / seconds, "avg "
    end
    v.taken = { string.format("%s, %s%s/s", Short(fight.taken), rateWord, Short(takenRate)), T.TEXT }
    if fight.base <= 0 then
        v.base = { "-", T.MUTED }
    else
        local saved = 1 - fight.taken / fight.base
        v.base = { string.format("%s, saved %d%%", Short(fight.base), zo_round(math.max(saved, 0) * 100)), T.TEXT }
    end
    v.healed = { string.format("%s, %s%s/s", Short(fight.healed), rateWord, Short(healedRate)), T.GOOD }
    v.shield = { Short(fight.shield), T.TEXT }
    if fight.hits == 0 then
        v.blocked = { "-", T.MUTED }
    else
        local share = fight.blocks / fight.hits
        v.blocked = { string.format("%d / %d (%d%%)", fight.blocks, fight.hits, zo_round(share * 100)),
            share >= 0.7 and T.GOOD or share >= 0.4 and T.WARN or T.BAD }
    end
    v.biggest = { Short(fight.biggest), T.TEXT }
    local counts, total = TT.DebuffUptime()
    for key, name in pairs(DEBUFF_NAMES) do
        v[key] = { Uptime(total > 0 and (counts[name] or 0) / total or nil) }
    end
    v.missed = { TT.MissedLine(false) }
    local lines = {}
    for _, spec in ipairs(ROWS) do
        local value = v[spec.key]
        lines[#lines + 1] = { key = spec.key, label = spec.label, tip = spec.tip,
                              text = value[1], color = value[2] }
    end
    return lines
end

-- What the current (or last) fight was, for saving it: boss, zone, durationMs. nil before the
-- first fight.
function TT.LiveFightInfo()
    if fight.startMs == 0 then return nil end
    return { boss = fight.boss, zone = fight.zone,
             durationMs = (fight.endMs or GetFrameTimeMilliseconds()) - fight.startMs }
end

-- The hover tips of the lines, by key (the tank page shows them on saved fights too).
function TT.MiniTips()
    local tips = {}
    for _, spec in ipairs(ROWS) do tips[spec.key] = spec.tip end
    return tips
end

-- Boss fights: a fight counts as a boss fight while the game shows a boss health bar at the top
-- of the screen (any of the boss units). sawBoss remembers it for "After a fight".
local sawBoss = false
local function BossUp()
    for index = 1, MAX_BOSSES do
        if DoesUnitExist("boss" .. index) then return true end
    end
    return false
end

-- The rows that show (Battle Box).
local function Update()
    local sv = TT.SV()
    local now = GetFrameTimeMilliseconds()
    for _, line in ipairs(TT.LiveLines(now)) do
        local row = rows[line.key]
        if not row.value:IsHidden() then
            local text = line.text
            if line.key == "missed" then text = TT.MissedLine(true) end
            Set(line.key, text, line.color)
        end
    end
    local roleOk = not sv.miniTankOnly or TT.IsTankRole()
    local inCombat = IsUnitInCombat("player")
    local fightOk = inCombat or TT.BoxesHeld()
    if sv.miniCombatOnly and sv.miniBossOnly then
        if inCombat then
            if BossUp() then sawBoss = true end
            fightOk = sawBoss
        else
            fightOk = sawBoss and TT.BoxesHeld()
        end
    end
    local hide = not sv.moving and (not sv.miniOn or not roleOk
        or (sv.miniCombatOnly and not fightOk))
    box:SetHidden(hide)
    closeX:SetHidden(not (sv.miniOn and roleOk and sv.miniCombatOnly and TT.CloseXShown()))
    -- Safety: if the lines showing don't match what the box was sized for, size it again.
    local visible = 0
    for _, row in pairs(rows) do
        if not row.name:IsHidden() then visible = visible + 1 end
    end
    if visible ~= shownCount then Layout(sv) end
end

local function StartLoop()
    if running then return end
    running = true
    EVENT_MANAGER:RegisterForUpdate(NAME, TICK, Update)
end

local function StopLoop()
    if not running then return end
    running = false
    EVENT_MANAGER:UnregisterForUpdate(NAME)
end

local function OnCombat(_, inCombat)
    if inCombat then sawBoss = false end
    TT.RefreshMini()
end

-- Lays out the rows in use (the debuff and missed-block lines are optional). The row height
-- follows the font's real height (it can be taller than ROW_H at some UI sizes), and the box is
-- sized to the bottom of the last line, so the last line is never cut off.
Layout = function(sv)
    local count = 0
    local rowH = ROW_H
    for _, spec in ipairs(ROWS) do
        rowH = math.max(rowH, math.ceil(rows[spec.key].name:GetFontHeight()) + 2)
    end
    for _, spec in ipairs(ROWS) do
        local row = rows[spec.key]
        local show = (not spec.debuff or sv.miniDebuffs) and (not spec.missed or sv.miniMissed)
            and not sv.miniHide[spec.key]
        row.name:SetHidden(not show)
        row.value:SetHidden(not show)
        if show then
            local y = PAD + count * rowH
            row.name:ClearAnchors()
            row.name:SetAnchor(TOPLEFT, box, TOPLEFT, PAD, y)
            row.value:ClearAnchors()
            row.value:SetAnchor(TOPRIGHT, box, TOPRIGHT, -PAD, y)
            count = count + 1
        end
    end
    win:SetDimensions(WIDTH, PAD * 2 + count * rowH + 2)
    shownCount = count
end

function TT.RefreshMini()
    local sv = TT.SV()
    local tracking = sv.miniOn or sv.fightOn
    Listen(tracking)
    if tracking and not sampling then
        sampling = true
        EVENT_MANAGER:RegisterForUpdate(NAME .. "Sample", TICK, Sample)
    elseif not tracking and sampling then
        sampling = false
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Sample")
    end
    Layout(sv)
    local scale = sv.miniScale / 100
    win:SetScale(scale)
    local halfW = WIDTH * scale / 2
    local halfH = win:GetHeight() * scale / 2
    local maxX = GuiRoot:GetWidth() / 2 - halfW
    local maxY = GuiRoot:GetHeight() / 2 - halfH
    sv.miniX = zo_clamp(sv.miniX, -maxX, maxX)
    sv.miniY = zo_clamp(sv.miniY, -maxY, maxY)
    win:ClearAnchors()
    win:SetAnchor(CENTER, GuiRoot, CENTER, sv.miniX, sv.miniY)
    win:SetMouseEnabled(sv.moving)
    win:SetMovable(sv.moving)
    bg:SetHidden(not sv.meterBg and not sv.moving)
    edge:SetHidden(not sv.moving)

    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE)
    if sv.miniOn and sv.miniCombatOnly then
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, OnCombat)
    end
    local needed = sv.moving or (sv.miniOn and (not sv.miniCombatOnly or IsUnitInCombat("player") or TT.BoxesHeld()))
    if needed then StartLoop() else StopLoop() end
    Update()
end

-- The Battle Box switch also starts the fight bookkeeping in the taunt list and the tank page.
function TT.RefreshMiniAll()
    TT.RefreshTaunts()
    TT.RefreshPageTracking()
    TT.RefreshMini()
end

local function OnMoveStop()
    local sv = TT.SV()
    local x, y = win:GetCenter()
    local cx, cy = GuiRoot:GetCenter()
    sv.miniX, sv.miniY = zo_round(x - cx), zo_round(y - cy)
end

function TT.InitMini()
    local T = TT.Theme
    win = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    win:SetClampedToScreen(true)
    win:SetHandler("OnMoveStop", OnMoveStop)
    win:SetDimensions(WIDTH, PAD * 2 + #ROWS * ROW_H)
    box = WINDOW_MANAGER:CreateControl(NAME .. "Box", win, CT_CONTROL)
    box:SetAnchorFill(win)
    edge = T.Rect(NAME .. "Edge", box, T.VIOLET, DL_BACKGROUND, 0)
    edge:SetAnchorFill(box)
    bg = T.Rect(NAME .. "Bg", box, T.PANEL, DL_BACKGROUND, 1)
    bg:SetAnchor(TOPLEFT, box, TOPLEFT, 1, 1)
    bg:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, -1, -1)
    bg:SetAlpha(0.85)
    closeX = TT.AddCloseX(box, NAME .. "Close")

    for _, spec in ipairs(ROWS) do
        local row = {}
        row.name = WINDOW_MANAGER:CreateControl(NAME .. spec.key .. "Name", box, CT_LABEL)
        row.name:SetFont("ZoFontGameSmall")
        T.Paint(row.name, T.SUB)
        row.name:SetText(spec.label)
        row.name:SetMouseEnabled(true)
        T.Tip(row.name, spec.tip)
        row.value = WINDOW_MANAGER:CreateControl(NAME .. spec.key .. "Value", box, CT_LABEL)
        row.value:SetFont("ZoFontGameSmall")
        row.value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        T.Paint(row.value, T.TEXT)
        rows[spec.key] = row
    end
    box:SetHidden(true)

    -- Only on the game screen (with or without the mouse cursor), never in menus.
    local fragment = ZO_HUDFadeSceneFragment:New(win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)

    TT.RefreshMini()
end

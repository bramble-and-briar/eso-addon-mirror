-- =====================================================================
-- DamageCrit
--   * Every hit you deal floats up on screen and fades out
--   * Crits are bigger and orange; DoT ticks are colored by damage type
--   * DPS panel: DPS, crit rate, total damage and a per-ability breakdown
--   * Status panel: health/magicka/stamina with recovery, your debuffs,
--     and healing done per ability
--   * Chat commands: type /dc in chat
-- Every section is commented (lines starting with --) to explain what it does.
--
-- Written with the help of an AI assistant (Claude by Anthropic) and reviewed/tested by the author.
--
-- This addon is not created by, affiliated with, or sponsored by ZeniMax Media
-- Inc. or its affiliates. The Elder Scrolls Online is a trademark of ZeniMax.
-- =====================================================================

-- 1) The addon's "box". All settings and functions live inside it.
local DC = {}

DC.name = "DamageCrit"

-- Default values for saved settings (panel positions and options)
DC.defaults = {
    offsetX = 450,
    offsetY = 350,
    statusX = 100,         -- Status panel position
    statusY = 350,
    showTarget = true,     -- Show debuffs above the enemy health bar?
    targetAll = true,      -- Include debuffs applied by other players (false = only yours)
    targetY = 4,           -- Vertical distance below the enemy health bar (pixels)
    showUlt = true,        -- Show ultimate points in the status panel?
    locked = false,        -- Are the panels locked?
    showPanel = true,      -- Show the DPS panel?
    showStatus = true,     -- Show the status panel?
    showFloat = true,      -- Show floating combat text?
    floatScale = 1,        -- Floating text size
    panelScale = 1,        -- Panel size
    critColor = "FFAA00",  -- Crit color (hex)
}

-- 2) SETTINGS (easy to tweak)
local FLOAT_POOL_SIZE = 12        -- Max number of floating texts on screen at once
local FLOAT_RISE      = 90        -- How many pixels the text floats upward
local FLOAT_DURATION  = 1000      -- Total duration in milliseconds
local FLOAT_Y         = -120      -- Start height (negative = above screen center)
local FLOAT_SPREAD    = 80        -- How far texts spread left and right
local NORMAL_FONT     = "ZoFontGameBold"
local CRIT_FONT       = "ZoFontWinH1"     -- Bigger font for crits
local NORMAL_COLOR    = { 1, 1, 1 }       -- White (red, green, blue: 0 to 1)
local CRIT_COLOR      = { 1, 0.67, 0 }    -- Orange

-- 3) Counters
local totalHits = 0
local totalCrits = 0
local totalDamage = 0
local fightActive = false         -- Are we in a fight right now?
local startTime = nil             -- Time of the first hit
local lastHitTime = 0             -- Time of the last hit
local abilities = {}              -- Total damage per ability
local MAX_ABILITY_LINES = 8       -- How many abilities to show in the DPS panel
local heals = {}                  -- Healing done per ability
local totalHeal = 0               -- Total healing done
local MAX_HEAL_LINES = 5          -- How many healing abilities to show in the status panel
local MAX_DEBUFF_LINES = 6        -- How many debuffs to show in the status panel
local MAX_TARGET_DEBUFFS = 8      -- How many debuffs to show above the enemy health bar

-- Colors by damage type (used for DoT texts and the ability list)
local TYPE_COLOR_LIST = {
    BLEED    = { 1, 0.15, 0.15 },   -- Bleed: red
    FIRE     = { 1, 0.5, 0.1 },     -- Flame: orange
    FROST    = { 0.4, 0.8, 1 },     -- Frost: ice blue
    SHOCK    = { 1, 1, 0.3 },       -- Shock: yellow
    POISON   = { 0.3, 0.9, 0.3 },   -- Poison: green
    DISEASE  = { 0.6, 0.7, 0.2 },   -- Disease: olive green
    MAGIC    = { 0.7, 0.4, 1 },     -- Magic: purple
    OBLIVION = { 0.6, 0.2, 0.8 },   -- Oblivion: dark purple
    PHYSICAL = { 0.8, 0.8, 0.8 },   -- Physical: light gray
    EARTH    = { 0.7, 0.5, 0.3 },   -- Earth: brown
    DROWN    = { 0.2, 0.7, 0.8 },   -- Drown: teal
}

-- Look up the game's constants safely (skip any type the game doesn't define)
local TYPE_COLORS = {}
for typeName, color in pairs(TYPE_COLOR_LIST) do
    local id = _G["DAMAGE_TYPE_" .. typeName]
    if id ~= nil then TYPE_COLORS[id] = color end
end

local function GetTypeColor(damageType)
    return TYPE_COLORS[damageType] or NORMAL_COLOR
end

local function ToHex(c)
    return string.format("%02X%02X%02X", zo_round(c[1] * 255), zo_round(c[2] * 255), zo_round(c[3] * 255))
end

-- 4) Calculate the elapsed fight time used for DPS
local function GetDuration()
    if not startTime then return 0 end
    local stopTime = fightActive and GetGameTimeMilliseconds() or lastHitTime
    return math.max((stopTime - startTime) / 1000, 1)  -- At least 1 second (avoids silly DPS values)
end

-- 5) Update the DPS panel
local function UpdateDisplay()
    if not DC.label then return end

    local dps = 0
    if totalHits > 0 then
        dps = zo_round(totalDamage / GetDuration())
    end

    local pct = 0
    if totalHits > 0 then
        pct = zo_round(totalCrits / totalHits * 100)
    end

    local text = string.format("DPS: |cFFAA00%s|r\nCrit: %d/%d (%%%d)\nTotal: %s",
        ZO_CommaDelimitNumber(dps), totalCrits, totalHits, pct, ZO_CommaDelimitNumber(totalDamage))

    -- Per-ability damage list, highest damage first
    local list = {}
    for _, a in pairs(abilities) do list[#list + 1] = a end
    table.sort(list, function(x, y) return x.total > y.total end)
    for i = 1, math.min(#list, MAX_ABILITY_LINES) do
        local a = list[i]
        text = text .. string.format("\n|c%s%s: %s (%%%d)|r",
            ToHex(GetTypeColor(a.damageType)), a.name,
            ZO_CommaDelimitNumber(a.total), zo_round(a.total / totalDamage * 100))
    end

    DC.label:SetText(text)
end

-- 6) Reset all counters
local function ResetStats()
    totalHits = 0
    totalCrits = 0
    totalDamage = 0
    startTime = nil
    lastHitTime = 0
    abilities = {}
    heals = {}
    totalHeal = 0
    UpdateDisplay()
end

-- 7) FLOATING TEXT SYSTEM
-- Instead of creating a new text for every hit, we prepare 12 texts in advance
-- and reuse them in turn (this is called a "pool" and keeps the game running smoothly).
local floatPool = {}
local floatIndex = 0

local function CreateFloatPool()
    local wm = WINDOW_MANAGER

    -- An invisible container window that covers the whole screen
    local win = wm:CreateTopLevelWindow("DamageCritFloatWindow")
    win:SetAnchorFill(GuiRoot)
    DC.floatWindow = win

    for i = 1, FLOAT_POOL_SIZE do
        local label = wm:CreateControl("DamageCritFloat" .. i, win, CT_LABEL)
        label:SetFont(NORMAL_FONT)
        label:SetHidden(true)

        -- Animation: float upward + fade out after a short delay
        local timeline = ANIMATION_MANAGER:CreateTimeline()

        local move = timeline:InsertAnimation(ANIMATION_TRANSLATE, label, 0)
        move:SetTranslateOffsets(0, 0, 0, -FLOAT_RISE)
        move:SetDuration(FLOAT_DURATION)
        move:SetEasingFunction(ZO_EaseOutQuadratic)

        local fade = timeline:InsertAnimation(ANIMATION_ALPHA, label, FLOAT_DURATION * 0.45)
        fade:SetAlphaValues(1, 0)
        fade:SetDuration(FLOAT_DURATION * 0.55)

        -- Hide the text when the animation ends
        timeline:SetHandler("OnStop", function() label:SetHidden(true) end)

        floatPool[i] = { label = label, timeline = timeline }
    end
end

local function SpawnFloatingText(amount, isCrit, isDot, damageType)
    if not DC.sv.showFloat then return end   -- Floating text turned off with /dc float

    -- Take the next ready text from the pool (wrap around after 12)
    floatIndex = (floatIndex % FLOAT_POOL_SIZE) + 1
    local item = floatPool[floatIndex]
    local label = item.label

    item.timeline:Stop()  -- Stop it if it is still playing

    -- Look: crits are big and orange, DoT ticks use their damage type color and are slightly faded
    local color = isDot and GetTypeColor(damageType) or (isCrit and CRIT_COLOR or NORMAL_COLOR)
    label:SetFont(isCrit and CRIT_FONT or NORMAL_FONT)
    label:SetScale(DC.sv.floatScale)
    label:SetColor(color[1], color[2], color[3], 1)
    label:SetText(ZO_CommaDelimitNumber(amount) .. (isCrit and "!" or ""))

    -- Random horizontal position (so texts don't stack on top of each other)
    local x = math.random(-FLOAT_SPREAD, FLOAT_SPREAD)
    local y = FLOAT_Y + math.random(-15, 15)
    label:ClearAnchors()
    label:SetAnchor(CENTER, GuiRoot, CENTER, x, y)

    label:SetAlpha(isDot and 0.7 or 1)
    label:SetHidden(false)
    item.timeline:PlayFromStart()
end

-- 8) THE MAIN PART: the game calls this function for every combat event
local function OnCombatEvent(eventCode, result, isError, abilityName, abilityGraphic,
                             abilityActionSlotType, sourceName, sourceType, targetName,
                             targetType, hitValue, powerType, damageType, log,
                             sourceUnitId, targetUnitId, abilityId, overflow)

    -- Healing events (direct heal / HoT tick): add to the healing list and stop here
    if result == ACTION_RESULT_HEAL or result == ACTION_RESULT_CRITICAL_HEAL
       or result == ACTION_RESULT_HOT_TICK or result == ACTION_RESULT_HOT_TICK_CRITICAL then
        if hitValue > 0 then
            local healName = zo_strformat("<<1>>", abilityName)
            heals[healName] = (heals[healName] or 0) + hitValue
            totalHeal = totalHeal + hitValue
        end
        return
    end

    -- Is it a crit? Is it a DoT (damage over time) tick?
    local isCrit = (result == ACTION_RESULT_CRITICAL_DAMAGE
                 or result == ACTION_RESULT_DOT_TICK_CRITICAL)
    local isDot  = (result == ACTION_RESULT_DOT_TICK
                 or result == ACTION_RESULT_DOT_TICK_CRITICAL)

    -- Ignore anything that is not damage, or is zero damage
    local isDamage = isCrit or isDot or result == ACTION_RESULT_DAMAGE
    if not isDamage or hitValue <= 0 then return end

    -- Don't count damage you deal to yourself
    if targetType == COMBAT_UNIT_TYPE_PLAYER then return end

    -- First hit of a new fight: reset the counters and start the clock
    local now = GetGameTimeMilliseconds()
    if not fightActive then
        fightActive = true
        ResetStats()
    end
    if not startTime then startTime = now end
    lastHitTime = now

    -- Update the counters
    totalHits = totalHits + 1
    totalDamage = totalDamage + hitValue
    if isCrit then totalCrits = totalCrits + 1 end

    -- Add to the ability list (DoT and direct damage get separate lines)
    local name = zo_strformat("<<1>>", abilityName) .. (isDot and " (DoT)" or "")
    local a = abilities[name]
    if not a then
        a = { name = name, total = 0 }
        abilities[name] = a
    end
    a.total = a.total + hitValue
    a.damageType = damageType

    SpawnFloatingText(hitValue, isCrit, isDot, damageType)
    UpdateDisplay()
end

-- 9) When combat ends, stop the clock (DPS stays at its final value)
local function OnCombatState(eventCode, inCombat)
    if not inCombat then
        fightActive = false
        UpdateDisplay()
    end
end

-- 10) Create the DPS panel
local function CreatePanel()
    local wm = WINDOW_MANAGER

    local win = wm:CreateTopLevelWindow("DamageCritWindow")
    win:SetDimensions(280, 200)
    win:SetClampedToScreen(true)   -- Keep it on screen
    win:SetMovable(true)           -- Allow dragging
    win:SetMouseEnabled(true)
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, DC.sv.offsetX, DC.sv.offsetY)

    -- Save the new position when dragging ends
    win:SetHandler("OnMoveStop", function()
        DC.sv.offsetX = win:GetLeft()
        DC.sv.offsetY = win:GetTop()
    end)

    local label = wm:CreateControl("DamageCritLabel", win, CT_LABEL)
    label:SetFont("ZoFontGameBold")
    label:SetAnchor(TOPLEFT, win, TOPLEFT, 0, 0)

    DC.window = win
    DC.label = label

    -- Show the panel and floating texts only in the game HUD (hidden while menus are open)
    local panelFragment = ZO_SimpleSceneFragment:New(win)
    local floatFragment = ZO_SimpleSceneFragment:New(DC.floatWindow)
    HUD_SCENE:AddFragment(panelFragment)
    HUD_UI_SCENE:AddFragment(panelFragment)
    HUD_SCENE:AddFragment(floatFragment)
    HUD_UI_SCENE:AddFragment(floatFragment)
end

-- 10b) STATUS PANEL: health/magicka/stamina + recovery, your debuffs, healing done
-- Ultimate gain tracking: the game tells us whenever ultimate points change.
local ultLast = nil
local ultGain, ultGainTime = 0, 0
local ULT_GAIN_SHOW = 1.5          -- Seconds the "+N" stays visible

local function OnUltPower(eventCode, unitTag, powerIndex, powerType, powerValue)
    local now = GetFrameTimeSeconds()
    if ultLast and powerValue > ultLast then
        if now - ultGainTime > ULT_GAIN_SHOW then ultGain = 0 end   -- Start a fresh sum
        ultGain = ultGain + (powerValue - ultLast)
        ultGainTime = now
    elseif ultLast and powerValue < ultLast then
        ultGain = 0                                                 -- Ultimate was used
    end
    ultLast = powerValue
end

-- Ultimate points: "current/cost" (cost of the ability in your ultimate slot).
-- If the cost can't be read, only the current amount is shown.
local function GetUltimateText()
    local cur = GetUnitPower("player", POWERTYPE_ULTIMATE) or 0
    local cost
    for _, slot in ipairs({ 8, ACTION_BAR_ULTIMATE_SLOT_INDEX + 1 }) do
        local c = GetSlotAbilityCost(slot)
        if c and c > 0 then cost = c break end
    end
    local color = (cost and cur >= cost) and "FFD040" or "C0A060"   -- bright when ready
    local text
    if cost then
        -- Never show more than the cost (points above it are hidden)
        text = string.format("|c%sULT: %d/%d|r", color, math.min(cur, cost), cost)
    else
        text = string.format("|c%sULT: %d|r", color, cur)
    end

    -- Recent gain, e.g. "+3" (gains within a short time add up, then it disappears)
    if ultGain > 0 and GetFrameTimeSeconds() - ultGainTime <= ULT_GAIN_SHOW then
        local gain = ultGain
        if cost then
            -- Only count the part of the gain that is below the cost
            local before = cur - ultGain
            gain = math.min(ultGain, cost - before)
        end
        if gain > 0 then
            text = text .. string.format("  |c80FF80+%d|r", gain)
        end
    end
    return text
end

local function UpdateStatus()
    if not DC.statusLabel then return end

    -- In combat use the combat recovery stat, otherwise the idle recovery stat
    local combat = IsUnitInCombat("player")
    local hp, mg, st = GetUnitPower("player", POWERTYPE_HEALTH),
                       GetUnitPower("player", POWERTYPE_MAGICKA),
                       GetUnitPower("player", POWERTYPE_STAMINA)
    local hpRegen = GetPlayerStat(combat and STAT_HEALTH_REGEN_COMBAT or STAT_HEALTH_REGEN_IDLE)
    local mgRegen = GetPlayerStat(combat and STAT_MAGICKA_REGEN_COMBAT or STAT_MAGICKA_REGEN_IDLE)
    local stRegen = GetPlayerStat(combat and STAT_STAMINA_REGEN_COMBAT or STAT_STAMINA_REGEN_IDLE)

    -- Format: current/recovery (example: 25,000/350)
    local text = string.format("|cFF5050HP: %s/%s|r\n|c6699FFMG: %s/%s|r\n|c50E050ST: %s/%s|r",
        ZO_CommaDelimitNumber(hp), ZO_CommaDelimitNumber(zo_round(hpRegen)),
        ZO_CommaDelimitNumber(mg), ZO_CommaDelimitNumber(zo_round(mgRegen)),
        ZO_CommaDelimitNumber(st), ZO_CommaDelimitNumber(zo_round(stRegen)))

    if DC.sv.showUlt then
        text = text .. "\n" .. GetUltimateText()
    end

    -- Debuffs on you
    local shown = 0
    local debuffText = ""
    for i = 1, GetNumBuffs("player") do
        local buffName, _, timeEnding, _, stackCount, _, _, effectType = GetUnitBuffInfo("player", i)
        if effectType == BUFF_EFFECT_TYPE_DEBUFF and shown < MAX_DEBUFF_LINES then
            local line = zo_strformat("<<1>>", buffName)
            if stackCount and stackCount > 1 then line = line .. " x" .. stackCount end
            local left = timeEnding - GetFrameTimeSeconds()
            if left > 0 then line = line .. string.format(" (%.0fs)", left) end
            debuffText = debuffText .. "\n" .. line
            shown = shown + 1
        end
    end
    if shown > 0 then
        text = text .. "\n\n|cFF8080Debuffs:|r" .. debuffText
    end

    -- Healing done (per ability, highest first)
    if totalHeal > 0 then
        local list = {}
        for name, amount in pairs(heals) do list[#list + 1] = { name = name, amount = amount } end
        table.sort(list, function(x, y) return x.amount > y.amount end)
        text = text .. "\n\n|c80FF80Healing: " .. ZO_CommaDelimitNumber(totalHeal) .. "|r"
        for i = 1, math.min(#list, MAX_HEAL_LINES) do
            text = text .. string.format("\n%s: %s", list[i].name, ZO_CommaDelimitNumber(list[i].amount))
        end
    end

    DC.statusLabel:SetText(text)
end

local function CreateStatusPanel()
    local wm = WINDOW_MANAGER
    local win = wm:CreateTopLevelWindow("DamageCritStatusWindow")
    win:SetDimensions(240, 260)
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:SetMouseEnabled(true)
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, DC.sv.statusX, DC.sv.statusY)
    win:SetHandler("OnMoveStop", function()
        DC.sv.statusX = win:GetLeft()
        DC.sv.statusY = win:GetTop()
    end)

    local label = wm:CreateControl("DamageCritStatusLabel", win, CT_LABEL)
    label:SetFont("ZoFontGameBold")
    label:SetAnchor(TOPLEFT, win, TOPLEFT, 0, 0)
    DC.statusLabel = label
    DC.statusWindow = win

    local fragment = ZO_SimpleSceneFragment:New(win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

-- 10b2) TARGET DEBUFFS: debuffs YOU applied to the enemy you are looking at,
-- shown BELOW its health bar (so it does not overlap the compass) with the seconds left.
local targetAnchored = false

local function UpdateTarget()
    local label = DC.targetLabel
    if not label then return end

    if not DC.sv.showTarget or not DoesUnitExist("reticleover")
       or IsUnitDead("reticleover") or not IsUnitAttackable("reticleover") then
        label:SetHidden(true)
        return
    end

    -- Attach to the default enemy health bar once it exists (otherwise stay at the top of the screen)
    if not targetAnchored and ZO_TargetUnitFramereticleover then
        DC.targetWindow:ClearAnchors()
        DC.targetWindow:SetAnchor(TOP, ZO_TargetUnitFramereticleover, BOTTOM, 0, DC.sv.targetY)
        targetAnchored = true
    end

    local now = GetFrameTimeSeconds()
    local lines = {}
    for i = 1, GetNumBuffs("reticleover") do
        local name, _, timeEnding, _, stack, _, _, effectType, _, _, _, _, castByPlayer =
            GetUnitBuffInfo("reticleover", i)
        if effectType == BUFF_EFFECT_TYPE_DEBUFF and (castByPlayer or DC.sv.targetAll) then
            local line = zo_strformat("<<1>>", name)
            if stack and stack > 1 then line = line .. " x" .. stack end
            local left = timeEnding - now
            if left > 0 then line = line .. string.format("  %.1fs", left) end
            -- Your own debuffs are red, debuffs from other players are yellow
            local color = castByPlayer and "FF8080" or "FFC070"
            lines[#lines + 1] = { text = "|c" .. color .. line .. "|r", mine = castByPlayer }
        end
    end

    -- Your own debuffs first, then the others
    table.sort(lines, function(a, b)
        if a.mine ~= b.mine then return a.mine and not b.mine end
        return false
    end)

    local out = {}
    for i = 1, math.min(#lines, MAX_TARGET_DEBUFFS) do out[i] = lines[i].text end

    if #out == 0 then
        label:SetHidden(true)
    else
        label:SetText(table.concat(out, "\n"))
        label:SetHidden(false)
    end
end

local function CreateTargetPanel()
    local wm = WINDOW_MANAGER
    local win = wm:CreateTopLevelWindow("DamageCritTargetWindow")
    win:SetDimensions(260, 120)
    win:SetAnchor(TOP, GuiRoot, TOP, 0, 110)  -- Fallback position until the enemy bar is found

    local label = wm:CreateControl("DamageCritTargetLabel", win, CT_LABEL)
    label:SetFont("ZoFontGameBold")
    label:SetAnchor(TOP, win, TOP, 0, 0)       -- The list grows downward
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetHidden(true)

    DC.targetWindow = win
    DC.targetLabel = label

    local fragment = ZO_SimpleSceneFragment:New(win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

-- 10c) CHAT COMMANDS (/dc)
local function Say(msg)
    CHAT_SYSTEM:AddMessage("|cFFAA00[DamageCrit]|r " .. msg)
end

-- Apply a hex color like "RRGGBB" as the crit color
local function ApplyCritColor(hex)
    local r, g, b = hex:match("^(%x%x)(%x%x)(%x%x)$")
    if not r then return false end
    CRIT_COLOR[1] = tonumber(r, 16) / 255
    CRIT_COLOR[2] = tonumber(g, 16) / 255
    CRIT_COLOR[3] = tonumber(b, 16) / 255
    return true
end

-- Apply the saved settings to the screen
local function ApplySettings()
    local sv = DC.sv
    for _, w in ipairs({ DC.window, DC.statusWindow }) do
        w:SetMovable(not sv.locked)
        w:SetMouseEnabled(not sv.locked)
        w:SetScale(sv.panelScale)
    end
    DC.label:SetHidden(not sv.showPanel)
    DC.statusLabel:SetHidden(not sv.showStatus)
    ApplyCritColor(sv.critColor)
end

local function OnOff(value)
    return value and "on" or "off"
end

local function ShowHelp()
    Say("Commands:")
    CHAT_SYSTEM:AddMessage("/dc lock | unlock  - lock / unlock panel dragging")
    CHAT_SYSTEM:AddMessage("/dc panel  - toggle the DPS panel")
    CHAT_SYSTEM:AddMessage("/dc status  - toggle the status panel")
    CHAT_SYSTEM:AddMessage("/dc float  - toggle floating combat text")
    CHAT_SYSTEM:AddMessage("/dc target  - toggle debuffs above the enemy health bar")
    CHAT_SYSTEM:AddMessage("/dc debuffs  - switch between all debuffs and only yours")
    CHAT_SYSTEM:AddMessage("/dc targety -200-400  - move the enemy debuff list up/down (example: /dc targety 20)")
    CHAT_SYSTEM:AddMessage("/dc ult  - toggle the ultimate display")
    CHAT_SYSTEM:AddMessage("/dc size 0.5-3  - floating text size")
    CHAT_SYSTEM:AddMessage("/dc scale 0.5-2  - panel size")
    CHAT_SYSTEM:AddMessage("/dc crit RRGGBB  - crit color (example: /dc crit FF0000)")
    CHAT_SYSTEM:AddMessage("/dc resetpos  - move panels back to default position")
    CHAT_SYSTEM:AddMessage("/dc reset  - reset counters")
end

local function HandleCommand(args)
    local cmd, value = (args or ""):match("^(%S*)%s*(%S*)")
    cmd = cmd:lower()
    local sv = DC.sv

    if cmd == "lock" then
        sv.locked = true
        ApplySettings()
        Say("Panels locked.")
    elseif cmd == "unlock" then
        sv.locked = false
        ApplySettings()
        Say("Panels unlocked. Open chat to show the cursor, then drag the panels.")
    elseif cmd == "panel" then
        sv.showPanel = not sv.showPanel
        ApplySettings()
        Say("DPS panel: " .. OnOff(sv.showPanel))
    elseif cmd == "status" then
        sv.showStatus = not sv.showStatus
        ApplySettings()
        Say("Status panel: " .. OnOff(sv.showStatus))
    elseif cmd == "float" then
        sv.showFloat = not sv.showFloat
        Say("Floating text: " .. OnOff(sv.showFloat))
    elseif cmd == "target" then
        sv.showTarget = not sv.showTarget
        Say("Target debuffs: " .. OnOff(sv.showTarget))
    elseif cmd == "targety" then
        local n = tonumber(value)
        if n and n >= -200 and n <= 400 then
            sv.targetY = n
            targetAnchored = false   -- Re-attach with the new distance
            Say("Enemy debuff distance below the health bar: " .. n)
        else
            Say("Usage: /dc targety -200 to 400 (example: /dc targety 20)")
        end
    elseif cmd == "debuffs" then
        sv.targetAll = not sv.targetAll
        Say("Enemy debuffs shown: " .. (sv.targetAll and "all players" or "only yours"))
    elseif cmd == "ult" then
        sv.showUlt = not sv.showUlt
        Say("Ultimate display: " .. OnOff(sv.showUlt))
    elseif cmd == "size" then
        local n = tonumber(value)
        if n and n >= 0.5 and n <= 3 then
            sv.floatScale = n
            Say("Floating text size: " .. n)
        else
            Say("Usage: /dc size 0.5-3 (example: /dc size 1.5)")
        end
    elseif cmd == "scale" then
        local n = tonumber(value)
        if n and n >= 0.5 and n <= 2 then
            sv.panelScale = n
            ApplySettings()
            Say("Panel size: " .. n)
        else
            Say("Usage: /dc scale 0.5-2 (example: /dc scale 1.2)")
        end
    elseif cmd == "crit" then
        if ApplyCritColor(value) then
            sv.critColor = value:upper()
            Say("Crit color: " .. sv.critColor)
        else
            Say("Usage: /dc crit RRGGBB (example: /dc crit FF0000)")
        end
    elseif cmd == "resetpos" then
        sv.offsetX, sv.offsetY = DC.defaults.offsetX, DC.defaults.offsetY
        sv.statusX, sv.statusY = DC.defaults.statusX, DC.defaults.statusY
        DC.window:ClearAnchors()
        DC.window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.offsetX, sv.offsetY)
        DC.statusWindow:ClearAnchors()
        DC.statusWindow:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.statusX, sv.statusY)
        Say("Panels moved to the default position.")
    elseif cmd == "reset" then
        ResetStats()
        Say("Counters reset.")
    else
        ShowHelp()
    end
end

-- 11) Runs when the addon is loaded
local function OnAddOnLoaded(eventCode, addonName)
    if addonName ~= DC.name then return end
    EVENT_MANAGER:UnregisterForEvent(DC.name, EVENT_ADD_ON_LOADED)

    -- Load saved settings
    DC.sv = ZO_SavedVars:NewAccountWide("DamageCritSV", 1, nil, DC.defaults)

    CreateFloatPool()
    CreatePanel()
    CreateStatusPanel()
    CreateTargetPanel()
    ApplySettings()
    UpdateDisplay()
    UpdateStatus()

    -- Listen for combat events, but only those where YOU (the player) are the source
    -- One registration per result type, so the game filters events before they reach Lua
    local results = { ACTION_RESULT_DAMAGE, ACTION_RESULT_CRITICAL_DAMAGE, ACTION_RESULT_DOT_TICK,
                      ACTION_RESULT_DOT_TICK_CRITICAL, ACTION_RESULT_HEAL, ACTION_RESULT_CRITICAL_HEAL,
                      ACTION_RESULT_HOT_TICK, ACTION_RESULT_HOT_TICK_CRITICAL }
    for i = 1, 8 do
        local result = results[i]
        if result then
            local ns = DC.name .. "Combat" .. result
            EVENT_MANAGER:RegisterForEvent(ns, EVENT_COMBAT_EVENT, OnCombatEvent)
            EVENT_MANAGER:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result)
            EVENT_MANAGER:AddFilterForEvent(ns, EVENT_COMBAT_EVENT,
                REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
        end
    end

    EVENT_MANAGER:RegisterForEvent(DC.name, EVENT_PLAYER_COMBAT_STATE, OnCombatState)

    -- Watch your ultimate points to show how much each gain is
    ultLast = GetUnitPower("player", POWERTYPE_ULTIMATE)
    EVENT_MANAGER:RegisterForEvent(DC.name .. "Ult", EVENT_POWER_UPDATE, OnUltPower)
    EVENT_MANAGER:AddFilterForEvent(DC.name .. "Ult", EVENT_POWER_UPDATE,
        REGISTER_FILTER_UNIT_TAG, "player")
    EVENT_MANAGER:AddFilterForEvent(DC.name .. "Ult", EVENT_POWER_UPDATE,
        REGISTER_FILTER_POWER_TYPE, POWERTYPE_ULTIMATE)

    -- Refresh both panels 4 times per second (so DPS keeps updating during a fight)
    EVENT_MANAGER:RegisterForUpdate(DC.name .. "Update", 250, function()
        UpdateDisplay()
        UpdateStatus()
        UpdateTarget()
    end)

    -- Register the chat commands (/dc and the shortcut /dcreset)
    SLASH_COMMANDS["/dc"] = HandleCommand
    SLASH_COMMANDS["/dcreset"] = ResetStats
end

EVENT_MANAGER:RegisterForEvent(DC.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)

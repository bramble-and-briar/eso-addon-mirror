-- Pixel Kills: counts your killing blows and deaths for this login.
PixelKills = PixelKills or {}
local PK = PixelKills
PK.name = "PixelKills"
PK.version = "1.0.1"

PK.defaults = {
    showCounter = true, counterWhere = "always", counterSize = 2,
    counterX = 50, counterY = 16, unlocked = false,
    showKD = true, showStreak = true, showFrame = true, showCombo = true,
    colKills = { 1.00, 0.80, 0.25, 1 }, colDeaths = { 0.95, 0.35, 0.35, 1 },
    colText  = { 0.75, 0.80, 0.95, 1 }, colStreak = { 1.00, 0.50, 0.15, 1 },
    colFrame = { 0.45, 0.42, 0.62, 1 }, colBack   = { 0.07, 0.06, 0.12, 0.85 },

    hype = true, hypeSingle = true, hypeSub = true, hypeDeath = true, hypeFx = true,
    hypeSize = 3, hypeX = 50, hypeY = 34, hypeTime = 2.0,
    hypeHeat = true, colHype = { 1.00, 0.80, 0.25, 1 },
    pack = "classic", window = 20,
    custom = { "DOUBLE KILL", "TRIPLE KILL", "QUAD KILL", "PENTA KILL", "MEGA KILL" },
    sound = "BATTLEGROUND_KILL_KILLING_BLOW",

    countNPC = false,
}

-- Word sets. Entry 1 is for 2 kills in a row, entry 2 for 3, and so on.
-- The last entry is used for anything higher.
PK.packs = {
    classic = { "DOUBLE KILL", "TRIPLE KILL", "QUAD KILL", "PENTA KILL", "MEGA KILL", "ULTRA KILL", "INSANE KILL" },
    savage  = { "TWO DOWN", "HAT TRICK", "WIPEOUT", "MASSACRE", "BLOODBATH", "CARNAGE", "NO MERCY" },
    tamriel = { "TWIN SOULS", "SOUL REAPER", "DAEDRIC FURY", "OBLIVION", "DRAGONFALL", "WARLORD", "GODSLAYER" },
}

-- Kills without dying
PK.sprees = {
    { 3, "KILLING SPREE" }, { 5, "RAMPAGE" }, { 7, "DOMINATING" },
    { 10, "UNSTOPPABLE" }, { 15, "GODLIKE" }, { 20, "LEGENDARY" },
}

local HYPE_LINES = { "KEEP GOING!", "WHO'S NEXT?", "DON'T STOP NOW", "STAY HUNGRY", "NO BRAKES!", "THEY FEAR YOU", "ONE MORE!" }
local DEATH_LINES = { "GET BACK UP", "GO AGAIN", "SHAKE IT OFF", "GET YOUR REVENGE" }

local HEAT = {
    { 1.00, 1.00, 1.00 }, { 1.00, 0.84, 0.30 }, { 1.00, 0.58, 0.15 }, { 1.00, 0.30, 0.22 },
    { 1.00, 0.30, 0.75 }, { 0.72, 0.42, 1.00 }, { 0.30, 0.90, 1.00 },
}
local DEATH_COLOR = { 0.62, 0.62, 0.72 }

-- Session numbers. Never saved, so every login or character swap starts at zero.
local S = { kills = 0, deaths = 0, streak = 0, best = 0, multi = 0, lastKill = 0, nemesis = nil }
PK.session = S

local function Now() return GetGameTimeMilliseconds() end
local function SV() return PK.sv end

----------------------------------------------------------------------
-- Windows
----------------------------------------------------------------------
local counterWin, hypeWin, counterCanvas, hypeCanvas, comboFill
local comboWidth, comboPx, comboShown = 0, 1, nil
local counterDirty = false
local flashUntil, flashWhat = 0, nil
local previewUntil = 0
local H = { sparks = {}, active = false }  -- the hype message on screen

local function NewWindow(name)
    local w = WINDOW_MANAGER:CreateTopLevelWindow(name)
    w:SetMouseEnabled(false)
    w:SetClampedToScreen(true)
    w:SetDrawTier(DT_HIGH)
    w:SetHidden(true)
    return w
end

local function Place(win, xPct, yPct, dx, dy)
    win:ClearAnchors()
    win:SetAnchor(CENTER, GuiRoot, TOPLEFT, GuiRoot:GetWidth() * xPct / 100 + (dx or 0), GuiRoot:GetHeight() * yPct / 100 + (dy or 0))
end

local SCENES = { "HUD_SCENE", "HUD_UI_SCENE", "SIEGE_BAR_SCENE", "SIEGE_BAR_UI_SCENE" }

local function OnHud()
    for _, n in ipairs(SCENES) do
        local scene = _G[n]
        if scene and scene:IsShowing() then return true end
    end
    return false
end

local function InPvP() return IsPlayerInAvAWorld() or IsActiveWorldBattleground() end
local function Previewing() return Now() < previewUntil end

function PK.RefreshVisibility()
    if not counterWin then return end
    local sv, show = SV(), Previewing()
    local counter = show or (OnHud() and (sv.counterWhere ~= "pvp" or InPvP()))
    counterWin:SetHidden(not (sv.showCounter and counter))
    if H.active and H.step then hypeWin:SetHidden(not (show or OnHud())) end
end

----------------------------------------------------------------------
-- Counter
----------------------------------------------------------------------
local WHITE = { 1, 1, 1 }

function PK.DrawCounter()
    if not counterWin then return end
    counterDirty = false
    local sv, c = SV(), counterCanvas
    local px = PK.PixelSize(sv.counterSize)
    local flashing = Now() < flashUntil and flashWhat
    c:Begin(px)

    local kd = string.format("%.2f", S.kills / zo_max(S.deaths, 1))
    local parts = {
        { PK.ICONS.sword, tostring(S.kills), sv.colKills, flashing == "kill" },
        { PK.ICONS.skull, tostring(S.deaths), sv.colDeaths, flashing == "death" },
    }
    if sv.showKD then parts[#parts + 1] = { nil, kd, sv.colText } end
    if sv.showStreak then parts[#parts + 1] = { PK.ICONS.flame, tostring(S.streak), sv.colStreak, flashing == "kill" } end

    local x, y = 5, 5
    for i, p in ipairs(parts) do
        if i > 1 then x = x + 6 end
        if p[1] then
            x = x + c:Bitmap(p[1], x, y, p[3], true) + 3
        else
            x = c:Text("K/D", x, y, sv.colFrame, true) + 3
        end
        x = c:Text(p[2], x, y, p[4] and WHITE or p[3], true)
    end
    local w, h = x + 5, sv.showCombo and 21 or 17

    if sv.showFrame then
        local b, f = sv.colBack, sv.colFrame
        c:Rect(1, 0, w - 2, h, 0.02, 0.02, 0.04, f[4], 0)
        c:Rect(0, 1, w, h - 2, 0.02, 0.02, 0.04, f[4], 0)
        c:Rect(2, 2, w - 4, h - 4, b[1], b[2], b[3], b[4], 1)
        c:Rect(2, 1, w - 4, 1, zo_min(f[1] * 1.4, 1), zo_min(f[2] * 1.4, 1), zo_min(f[3] * 1.4, 1), f[4], 1)
        c:Rect(1, 2, 1, h - 4, f[1], f[2], f[3], f[4], 1)
        c:Rect(w - 2, 2, 1, h - 4, f[1] * 0.7, f[2] * 0.7, f[3] * 0.7, f[4], 1)
        c:Rect(2, h - 2, w - 4, 1, f[1] * 0.5, f[2] * 0.5, f[3] * 0.5, f[4], 1)
    end
    comboFill = nil
    if sv.showCombo then
        comboWidth, comboPx = w - 10, px
        c:Rect(4, h - 6, w - 8, 3, 0.02, 0.02, 0.04, 0.9, 2)
        local s = sv.colStreak
        comboFill = c:Rect(5, h - 5, comboWidth, 1, s[1], s[2], s[3], 1, 3)
        comboShown = nil
    end
    c:Finish()
    counterWin:SetDimensions(w * px, h * px)
    Place(counterWin, sv.counterX, sv.counterY)
    PK.UpdateCombo()
end

-- The little bar under the numbers: how long you have to chain the next kill.
function PK.UpdateCombo()
    local left = 0
    if S.multi > 0 then left = 1 - (Now() - S.lastKill) / (SV().window * 1000) end
    if left <= 0 and Previewing() then left = 0.6 end
    if comboFill then
        -- step in whole screen pixels, and only when it really moves
        local one = PK.PixelSize(0.01)
        local w = left > 0 and zo_max(zo_floor(comboWidth * comboPx * left / one) * one, one) or 0
        if w ~= comboShown then
            comboShown = w
            if comboFill.shown ~= (w > 0) then
                comboFill.shown = w > 0
                comboFill.t:SetHidden(w <= 0)
            end
            if w > 0 then comboFill.w = w comboFill.t:SetWidth(w) end
        end
    end
    return left
end

local ticking = false
local function Tick()
    local now = Now()
    if flashWhat and now >= flashUntil then
        flashWhat = nil
        counterDirty = true
    end
    if counterDirty then PK.DrawCounter() end
    if S.multi > 0 and now - S.lastKill > SV().window * 1000 then S.multi = 0 end
    PK.UpdateCombo()
    if previewUntil > 0 and now >= previewUntil then
        previewUntil = 0
        PK.UpdateCombo()
        PK.RefreshVisibility()
    end
    if S.multi == 0 and not flashWhat and previewUntil == 0 and not counterDirty then
        ticking = false
        EVENT_MANAGER:UnregisterForUpdate(PK.name .. "Tick")
    end
end

-- Only runs while something is moving, so it costs nothing the rest of the time.
local function StartTick()
    if ticking then return end
    ticking = true
    EVENT_MANAGER:RegisterForUpdate(PK.name .. "Tick", 30, Tick)
end

----------------------------------------------------------------------
-- Hype words
----------------------------------------------------------------------
local MAX_SPARKS = 18
local POP = { { 0, 1.6 }, { 50, 0.85 }, { 100, 1.0 } }  -- time, size

local function DrawHype(scale, white)
    local sv, c = SV(), hypeCanvas
    local px = PK.PixelSize(sv.hypeSize * scale)
    local mw, sw = PK.TextWidth(H.main), H.sub and PK.TextWidth(H.sub) * 0.5 or 0
    local w, h = zo_max(mw, sw) + 4, 18
    -- never wider than the screen, however long the word or big the size
    local fit = GuiRoot:GetWidth() * 0.95 / (w * px)
    if fit < 1 then
        scale = scale * fit
        px = px * fit
    end
    c:Begin(px)
    c:Text(H.main, zo_floor((w - mw) / 2), 2, white and WHITE or H.color, true)
    if H.sub then
        -- second line at half size
        local small = PK.PixelSize(sv.hypeSize * scale * 0.5)
        local k = px / small
        c.px = small
        c:Text(H.sub, zo_floor((w * k - PK.TextWidth(H.sub)) / 2), zo_floor(12 * k), WHITE, true)
        c.px = px
    end
    c:Finish()
    hypeWin:SetDimensions(w * px, h * px)
    H.w, H.h = w * px, h * px
end

local function StopHype()
    EVENT_MANAGER:UnregisterForUpdate(PK.name .. "Hype")
    H.active = false
    hypeWin:SetHidden(true)
    for _, s in ipairs(H.sparks) do s.on = false s.t:SetHidden(true) end
end
PK.StopHype = StopHype

local function NewSpark()
    local t = WINDOW_MANAGER:CreateControl(nil, hypeWin, CT_TEXTURE)
    t:SetHidden(true)
    t:SetDrawLevel(4)
    H.sparks[#H.sparks + 1] = { t = t, on = false }
end

local function LaunchSparks(count)
    local size = PK.PixelSize(SV().hypeSize)
    for i, s in ipairs(H.sparks) do
        s.on = i <= count
        if s.on then
            local side = i % 2 == 0 and 1 or -1
            s.x, s.y = H.w * (0.5 + side * (0.25 + math.random() * 0.25)), H.h * (0.25 + math.random() * 0.5)
            s.vx, s.vy = side * (40 + math.random() * 130), -60 - math.random() * 130
            s.life = 0.5 + math.random() * 0.35
            s.t:SetDimensions(size, size)
            local c = i % 3 == 0 and WHITE or H.color
            s.t:SetColor(c[1], c[2], c[3], 1)
        end
        s.t:SetHidden(not s.on)
    end
end

local function PlaceHype(dx, dy)
    local sv = SV()
    Place(hypeWin, sv.hypeX, sv.hypeY, dx, dy)
end

local function HypeTick()
    local sv, age = SV(), Now() - H.start
    local total = sv.hypeTime * 1000
    if age >= total then return StopHype() end

    -- pop in, in chunky steps
    local step = #POP
    if sv.hypeFx then
        step = age >= POP[3][1] and 3 or age >= POP[2][1] and 2 or 1
    end
    if step ~= H.step then
        local first = H.step == nil
        H.step = step
        DrawHype(POP[step][2], step < #POP)
        if first then
            LaunchSparks(H.sparkCount)
            hypeWin:SetAlpha(1)
            PlaceHype()
            PK.RefreshVisibility()
        end
    end

    -- shake harder the hotter you are, then settle once
    if H.shake > 0 then
        if age < 350 then
            local amp = H.shake * PK.PixelSize(sv.hypeSize) * (1 - age / 350)
            PlaceHype((math.random() - 0.5) * 2 * amp, (math.random() - 0.5) * 2 * amp)
        else
            H.shake = 0
            PlaceHype()
        end
    end

    if H.sparkCount > 0 then
        local t, alive = age / 1000, 0
        for i = 1, H.sparkCount do
            local s = H.sparks[i]
            if s.on then
                if t < s.life then
                    alive = alive + 1
                    s.t:SetSimpleAnchorParent(s.x + s.vx * t, s.y + s.vy * t + 260 * t * t)
                else
                    s.on = false
                    s.t:SetHidden(true)
                end
            end
        end
        if alive == 0 then H.sparkCount = 0 end
    end

    local fade = zo_min(400, total * 0.3)
    if age > total - fade then hypeWin:SetAlpha((total - age) / fade) end
end

-- heat: 1 (calm) to 7 (on fire)
function PK.ShowHype(main, sub, heat, color)
    local sv = SV()
    heat = zo_clamp(heat or 1, 1, #HEAT)
    H.main, H.sub = main, sv.hypeSub and sub or nil
    H.color = color or (sv.hypeHeat and HEAT[heat]) or sv.colHype
    local fx = sv.hypeFx and not color
    H.shake = fx and heat - 1 or 0
    H.sparkCount = fx and zo_min((heat - 1) * 4, MAX_SPARKS) or 0
    H.start, H.step = Now(), nil
    -- Drawing waits for the next frame, so several kills at once are drawn only once.
    if H.active then return end
    H.active = true
    EVENT_MANAGER:RegisterForUpdate(PK.name .. "Hype", 16, HypeTick)
end

local lastSound = -1000
function PK.PlayHypeSound()
    local id, now = SOUNDS[SV().sound], Now()
    if id and now - lastSound > 150 then
        lastSound = now
        PlaySound(id)
    end
end

local function MultiWord(n)
    local sv = SV()
    local words = sv.pack == "custom" and sv.custom or PK.packs[sv.pack] or PK.packs.classic
    local word = PK.CleanText(words[zo_min(n - 1, #words)])
    if word == "" then word = PK.packs.classic[zo_min(n - 1, 7)] end
    return word
end

local function SpreeWord(streak)
    for _, s in ipairs(PK.sprees) do if s[1] == streak then return s[2] end end
    if streak > 20 and streak % 5 == 0 then return "LEGENDARY" end
end

local function NextSpree(streak)
    for _, s in ipairs(PK.sprees) do if s[1] > streak then return s[1] - streak, s[2] end end
end

local function Pick(list) return list[math.random(#list)] end

-- Works out what to say. Kept free of side effects so the test button can use it too.
function PK.BuildKillHype(kills, multi, streak, payback)
    local spree, main, sub = SpreeWord(streak), nil, nil
    if multi >= 2 then
        main = MultiWord(multi)
        sub = spree and (spree .. "!") or payback and "PAYBACK!" or nil
        if not sub then
            local nxt = MultiWord(multi + 1)
            sub = nxt ~= main and ("NEXT: " .. nxt) or (multi .. " IN A ROW")
        end
    elseif spree then
        main, sub = spree, payback and "PAYBACK!" or streak .. " KILLS, NO DEATHS"
    elseif payback then
        main, sub = "PAYBACK", "DEBT SETTLED"
    elseif kills == 1 then
        main, sub = "FIRST BLOOD", Pick(HYPE_LINES)
    elseif SV().hypeSingle then
        main = "ENEMY DOWN"
        local need, word = NextSpree(streak)
        sub = need and need <= 2 and (need .. " MORE FOR " .. word) or Pick(HYPE_LINES)
    end
    local heat = zo_max(multi, 1)
    if spree then
        for i, s in ipairs(PK.sprees) do if streak >= s[1] then heat = zo_max(heat, i + 1) end end
    end
    return main, sub, heat
end

----------------------------------------------------------------------
-- Counting
----------------------------------------------------------------------
local function CleanName(n) return n and zo_strlower((n:gsub("%^.*$", ""))) or "" end

-- One kill can be reported twice: once by combat, and again by the kill feed, which can
-- arrive many seconds later. Combat reports are exact, so the feed only fills in gaps.
local recent = {}
local function AlreadyCounted(key, fromFeed)
    local now = Now()
    for k, r in pairs(recent) do if now - r.at > 25000 then recent[k] = nil end end
    local r = recent[key]
    if r then
        local gap = now - r.at
        if fromFeed then
            if gap < 25000 then return true end
        elseif gap < (r.feed and 5000 or 1500) then
            return true
        end
    end
    recent[key] = { at = now, feed = fromFeed }
    return false
end

function PK.AddKill(victim)
    local sv, now = SV(), Now()
    S.multi = (S.multi > 0 and now - S.lastKill <= sv.window * 1000) and S.multi + 1 or 1
    S.lastKill = now
    S.kills, S.streak = S.kills + 1, S.streak + 1
    S.best = zo_max(S.best, S.streak)
    local payback = victim and victim ~= "" and victim == S.nemesis
    if payback then S.nemesis = nil end

    flashWhat, flashUntil = "kill", now + 180
    counterDirty = true
    StartTick()
    if sv.hype then
        local main, sub, heat = PK.BuildKillHype(S.kills, S.multi, S.streak, payback)
        if main then
            PK.ShowHype(main, sub, heat)
            PK.PlayHypeSound()
        end
    end
end

function PK.AddDeath()
    local sv, now, streak = SV(), Now(), S.streak
    S.deaths = S.deaths + 1
    S.streak, S.multi = 0, 0
    flashWhat, flashUntil = "death", now + 180
    counterDirty = true
    StartTick()
    if sv.hype and sv.hypeDeath and streak >= 3 then
        PK.ShowHype("STREAK ENDED: " .. streak, Pick(DEATH_LINES), 1, DEATH_COLOR)
    end
end

function PK.Reset()
    S.kills, S.deaths, S.streak, S.best, S.multi, S.lastKill, S.nemesis = 0, 0, 0, 0, 0, 0, nil
    PK.DrawCounter()
end

local function OnCombat(_, result, isError, abilityName, _, _, sourceName, sourceType, targetName, targetType, _, _, _, _, _, targetUnitId, abilityId)
    if isError then return end
    local mine = sourceType == COMBAT_UNIT_TYPE_PLAYER or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET
    local victim = CleanName(targetName)

    if result == ACTION_RESULT_KILLING_BLOW then
        if targetType == COMBAT_UNIT_TYPE_PLAYER then
            if not mine and sourceName ~= "" then S.nemesis = CleanName(sourceName) end
            return
        end
        -- The game also sends an empty one of these when a victim respawns. Skip it.
        if not mine or ((abilityName or "") == "" and (abilityId or 0) == 0) then return end
        if victim ~= "" and AlreadyCounted("p" .. victim) then return end
        PK.AddKill(victim)
    elseif SV().countNPC and mine and targetType ~= COMBAT_UNIT_TYPE_PLAYER then
        local r = recent["p" .. victim]
        if r and Now() - r.at < 1500 then return end
        if targetUnitId and targetUnitId > 0 and AlreadyCounted("u" .. targetUnitId) then return end
        PK.AddKill(nil)
    end
end

-- The server's own kill feed. It names the player who landed the final blow.
local function OnKillFeed(_, _, killerDisplay, killerChar, _, _, victimDisplay, victimChar)
    local me = GetDisplayName()
    local victim = CleanName(victimChar)
    if victimDisplay == me then
        if killerDisplay ~= me then S.nemesis = CleanName(killerChar) end
    elseif killerDisplay == me then
        if victim == "" then victim = CleanName(victimDisplay) end
        if victim ~= "" and not AlreadyCounted("p" .. victim, true) then PK.AddKill(victim) end
    end
end

-- Monster deaths are only listened to while that setting is on.
function PK.WatchMonsters()
    for i, result in ipairs({ ACTION_RESULT_DIED_XP, ACTION_RESULT_DIED }) do
        local name = PK.name .. "Monster" .. i
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_COMBAT_EVENT)
        if SV().countNPC then
            EVENT_MANAGER:RegisterForEvent(name, EVENT_COMBAT_EVENT, OnCombat)
            EVENT_MANAGER:AddFilterForEvent(name, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result)
        end
    end
end

local isDead, deadAt = false, 0
local function OnDead()
    if isDead and Now() - deadAt < 8000 then return end
    isDead, deadAt = true, Now()
    PK.AddDeath()
end

----------------------------------------------------------------------
-- Preview and test
----------------------------------------------------------------------
-- Settings hide the normal screen, so show the counter for a moment while you adjust it.
function PK.Preview(withHype)
    if not counterWin then return end
    previewUntil = Now() + 5000
    counterDirty = true
    PK.RefreshVisibility()
    StartTick()
    if withHype and SV().hype then PK.ShowHype(MultiWord(3), "KEEP GOING!", 3) end
end

local testStep = 0
function PK.Test()
    testStep = testStep % 8 + 1
    previewUntil = Now() + 5000
    PK.RefreshVisibility()
    StartTick()
    local main, sub, heat = PK.BuildKillHype(testStep, testStep, testStep, false)
    if testStep == 1 then main = "FIRST BLOOD" end
    PK.ShowHype(main, sub, heat)
    PK.PlayHypeSound()
end

function PK.SetUnlocked(on)
    SV().unlocked = on
    counterWin:SetMouseEnabled(on)
    counterWin:SetMovable(on)
end

----------------------------------------------------------------------
-- Start up
----------------------------------------------------------------------
local function OnLoaded(_, addon)
    if addon ~= PK.name then return end
    EVENT_MANAGER:UnregisterForEvent(PK.name, EVENT_ADD_ON_LOADED)
    PK.sv = ZO_SavedVars:NewAccountWide("PixelKillsSavedVars", 1, nil, PK.defaults)

    counterWin, hypeWin = NewWindow("PixelKillsCounter"), NewWindow("PixelKillsHype")
    counterCanvas, hypeCanvas = PK.NewCanvas(counterWin, 140), PK.NewCanvas(hypeWin, 545)
    for i = 1, MAX_SPARKS do NewSpark() end
    counterWin:SetHandler("OnMoveStop", function(self)
        local x, y = self:GetCenter()
        PK.sv.counterX = x / GuiRoot:GetWidth() * 100
        PK.sv.counterY = y / GuiRoot:GetHeight() * 100
        Place(self, PK.sv.counterX, PK.sv.counterY)
    end)
    PK.SetUnlocked(PK.sv.unlocked)
    PK.DrawCounter()

    for _, n in ipairs(SCENES) do
        if _G[n] then _G[n]:RegisterCallback("StateChange", function() PK.RefreshVisibility() end) end
    end

    EVENT_MANAGER:RegisterForEvent(PK.name .. "Blow", EVENT_COMBAT_EVENT, OnCombat)
    EVENT_MANAGER:AddFilterForEvent(PK.name .. "Blow", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_KILLING_BLOW)
    PK.WatchMonsters()
    EVENT_MANAGER:RegisterForEvent(PK.name, EVENT_PVP_KILL_FEED_DEATH, OnKillFeed)
    EVENT_MANAGER:RegisterForEvent(PK.name, EVENT_PLAYER_DEAD, OnDead)
    EVENT_MANAGER:RegisterForEvent(PK.name, EVENT_PLAYER_ALIVE, function() isDead = false end)
    EVENT_MANAGER:RegisterForEvent(PK.name, EVENT_PLAYER_ACTIVATED, function()
        isDead = IsUnitDead("player")
        deadAt = Now()
        PK.DrawCounter()
        PK.RefreshVisibility()
    end)
    EVENT_MANAGER:RegisterForEvent(PK.name, EVENT_SCREEN_RESIZED, PK.DrawCounter)
    EVENT_MANAGER:RegisterForEvent(PK.name, EVENT_ALL_GUI_SCREENS_RESIZED, PK.DrawCounter)

    SLASH_COMMANDS["/pixelkills"] = function(arg)
        if zo_strlower(arg or "") == "reset" then PK.Reset() else PK.Test() end
    end
    PK.CreateSettings()
end
EVENT_MANAGER:RegisterForEvent(PK.name, EVENT_ADD_ON_LOADED, OnLoaded)

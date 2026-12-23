-- Fury's DPS Toolset - the boxes on the game screen
--   Rhythm            this fight: the share of your skills with a light attack before them,
--                     skills a minute, and the share of the time you were casting; a tick marks
--                     each aim
--   What you keep up  each effect on your bars that lasts 8 seconds or longer, with the seconds
--                     left since your last cast of it (red when it is off)
--   Alerts            the enemy is under your finisher's line; one of your effects is off; your
--                     ultimate is ready (you have the cost of your most expensive slotted one);
--                     your main resource is low; your potion is ready again
-- Each box is a switch, with the same four "when it shows" choices as Fury's other role toolsets:
-- only in combat, only when my group role is Damage, stay up after a fight, and its size.
-- Nothing here updates unless one of the boxes is on.

local DT = FurysDPSToolset

local NAME = "FurysDPSToolset_Box"
local TICK = 250
local WIDTH, PAD, ROW_H = 270, 8, 22
local MAX_KEEP, MAX_ALERTS = 8, 5

local boxes = {}
local looping = false
local hadFight = false

local function MakeBox(key, title, rows, withBar)
    local T = DT.Theme
    local b = DT.MakeBox(NAME .. key, key .. "X", key .. "Y", key .. "Scale")
    b.key, b.rows = key, {}
    b.win:SetWidth(WIDTH)
    b.title = DT.Label(NAME .. key .. "Title", b.box, 15, T.VIOLET)
    b.title:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD, 4)
    b.title:SetText(title)
    for i = 1, rows do
        local row = {}
        row.name = DT.Label(NAME .. key .. "Name" .. i, b.box, 16, T.TEXT)
        row.name:SetDimensions(withBar and 116 or (WIDTH - PAD * 2 - 60), ROW_H)
        row.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        row.name:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD, 24 + (i - 1) * ROW_H)
        row.value = DT.Label(NAME .. key .. "Value" .. i, b.box, 16, T.SUB, TEXT_ALIGN_RIGHT)
        row.value:SetDimensions(56, ROW_H)
        row.value:SetAnchor(TOPRIGHT, b.box, TOPRIGHT, -PAD, 24 + (i - 1) * ROW_H)
        if withBar then
            row.bar = DT.Bar(NAME .. key .. "Bar" .. i, b.box, 74, 10)
            row.bar.back:SetAnchor(LEFT, row.name, RIGHT, 4, 0)
        end
        b.rows[i] = row
    end
    function b.Row(i, name, value, share, color, aim)
        local row = b.rows[i]
        if not row then return end
        row.name:SetText(name)
        row.name:SetHidden(false)
        T.Paint(row.name, (not withBar and color) or T.TEXT)
        row.value:SetText(value or "")
        row.value:SetHidden(false)
        if row.bar then
            row.bar.back:SetHidden(false)
            row.bar.Set(share, color, aim)
        end
    end
    function b.Count(n)
        for i = n + 1, #b.rows do
            local row = b.rows[i]
            row.name:SetHidden(true)
            row.value:SetHidden(true)
            if row.bar then
                row.bar.back:SetHidden(true)
                row.bar.fill:SetHidden(true)
                row.bar.tick:SetHidden(true)
            end
        end
        b.win:SetHeight(24 + math.max(n, 1) * ROW_H + PAD)
    end
    boxes[key] = b
    return b
end

-- A box shows when it is on, your role fits, and you are in a fight (or it need not be).
local function Shown(key)
    local sv = DT.SV()
    if not sv[key .. "On"] or not DT.RoleOk(key .. "DpsOnly") then return false end
    -- 2026.12.21.09: in combat counts too. The fight recorder only runs for Rhythm, What you keep
    -- up, Alerts, Fights and the test, so Enemy debuffs and Set timers alone never showed with
    -- "Only in combat" on.
    if DT.Fight.Current() then return true end
    if IsUnitInCombat("player") then
        hadFight = true
        return true
    end
    return not sv[key .. "CombatOnly"] or (sv[key .. "Stay"] and hadFight)
end

local function UpdateRhythm(b)
    local T = DT.Theme
    local AIM = DT.Report.AIM
    local light, perMin, casting = DT.Fight.Rhythm()
    if not light then
        local rec = DT.Fight.Last()
        if rec and rec.casts > 0 then
            light, perMin, casting = 1 - rec.misses / rec.casts, rec.casts * 60000 / math.max(rec.ms, 1000), rec.casting
        else
            light, perMin, casting = 0, 0, 0
        end
    end
    local n = 0
    if not DT.SV().heavyBuild then
        n = n + 1
        b.Row(n, GetString(SI_FURYSDPSTOOLSET_LIGHT_ATTACKS), DT.Pct(light), light, light >= AIM.light and T.GOOD or T.WARN, AIM.light)
    end
    n = n + 1
    b.Row(n, GetString(SI_FURYSDPSTOOLSET_SKILLS_A_MINUTE), tostring(zo_round(perMin)), perMin / 60, T.VIOLET)
    n = n + 1
    b.Row(n, GetString(SI_FURYSDPSTOOLSET_TIME_CASTING), DT.Pct(casting), casting, casting >= AIM.casting and T.GOOD or T.WARN, AIM.casting)
    b.Count(n)
end

local function UpdateKeep(b)
    local T = DT.Theme
    local F = DT.Fight.Current()
    local now = GetFrameTimeMilliseconds()
    local n = 0
    local rows = F and F.sk.rows or DT.Skills.Cached().rows
    for _, info in ipairs(rows) do
        if n >= MAX_KEEP then break end
        n = n + 1
        local k = F and F.keep[info.name]
        local left = k and k.n > 0 and (k.untilMs - now) or 0
        if left > 0 then
            b.Row(n, info.name, string.format("%.0f s", left / 1000), left / info.dur, left <= 3000 and T.WARN or T.GOOD)
        else
            local off = ""
            if F then off = GetString(SI_FURYSDPSTOOLSET_OFF) end
            b.Row(n, info.name, off, 0, T.BAD)
            T.Paint(b.rows[n].name, F and T.BAD or T.SUB)
        end
    end
    if n == 0 then
        n = 1
        b.Row(1, GetString(SI_FURYSDPSTOOLSET_NOTHING_TO_KEEP), "", 0, T.SUB)
    end
    b.Count(n)
end

local function PotionReady()
    local slot = GetCurrentQuickslot()
    local link = GetSlotItemLink(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
    if link == "" or GetItemLinkItemType(link) ~= ITEMTYPE_POTION then return false end
    return GetSlotCooldownInfo(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL) <= 0
end

local function UpdateAlerts(b)
    local T = DT.Theme
    local sv = DT.SV()
    local F = DT.Fight.Current()
    local now = GetFrameTimeMilliseconds()
    local n = 0
    local function Add(text, value, color)
        if n >= MAX_ALERTS then return end
        n = n + 1
        b.Row(n, text, value, nil, color)
    end
    if F then
        local sk = F.sk
        if sv.alertFinisher and sk.line and F.tgtShare and F.tgtShare > 0 and F.tgtShare * 100 < sk.line then
            Add(GetString(SI_FURYSDPSTOOLSET_ALERT_FINISHER_NOW), DT.Pct(F.tgtShare), T.GOLD)
        end
        if sv.alertOff then
            for _, info in ipairs(sk.rows) do
                local k = F.keep[info.name]
                if k.n > 0 and now > k.untilMs then
                    Add(string.format(GetString(SI_FURYSDPSTOOLSET_ALERT_OFF_NOW), info.name), string.format("%.0f s", (now - k.untilMs) / 1000), T.BAD)
                end
            end
        end
        if sv.alertUlt and sk.ults > 0 and F.readySince then
            Add(GetString(SI_LIBFURY_W_ULTIMATE_READY), string.format("%.0f s", (now - F.readySince) / 1000), T.VIOLET)
        end
        if sv.alertDry and F.mainShare and F.mainShare * 100 <= sv.dryPct then
            Add(GetString(SI_FURYSDPSTOOLSET_ALERT_DRY_NOW), DT.Pct(F.mainShare), T.WARN)
        end
        if sv.alertPotion and PotionReady() then
            Add(GetString(SI_FURYSDPSTOOLSET_ALERT_POTION_NOW), "", T.BLUE)
        end
    end
    b.Count(n)
    return n > 0
end

local UPDATE = { rhythm = UpdateRhythm, keep = UpdateKeep, alerts = UpdateAlerts }
local TITLE = { rhythm = SI_FURYSDPSTOOLSET_RHYTHM, keep = SI_FURYSDPSTOOLSET_KEEP_TITLE, alerts = SI_FURYSDPSTOOLSET_ALERTS }
local ROWS = { rhythm = 3, keep = MAX_KEEP, alerts = MAX_ALERTS }

local function Update()
    for key, fn in pairs(UPDATE) do
        local b = boxes[key]
        if b then
            local shown = Shown(key)
            local any = true
            if shown or DT.SV().moving then any = fn(b) ~= false end
            b.Show(shown and any)
        end
    end
end

-- Builds the boxes that are on, places them, and runs the update only while one of them is on
-- and there is something to show (a fight, or a box that also shows out of combat).
function DT.RefreshBoxes()
    local sv = DT.SV()
    if DT.Fight.Current() then hadFight = true end
    local want = false
    for key in pairs(UPDATE) do
        local on = sv[key .. "On"] == true
        if on and not boxes[key] then MakeBox(key, GetString(TITLE[key]), ROWS[key], key ~= "alerts") end
        if boxes[key] then boxes[key].Place() end
        if on and (DT.Fight.Current() or not sv[key .. "CombatOnly"] or sv.moving) then want = true end
    end
    if want and not looping then
        looping = true
        EVENT_MANAGER:RegisterForUpdate(NAME, TICK, Update)
    elseif not want and looping then
        looping = false
        EVENT_MANAGER:UnregisterForUpdate(NAME)
    end
    Update()
end
DT.OnRefresh(DT.RefreshBoxes)

------------------------------------------------------------------------------
-- Enemy debuffs and Set timers (2026.12.21.07): drawn by LibFury.RoleBox, the piece Fury's role
-- toolsets share, so with more than one toolset installed each box shows once. Nothing here
-- listens or runs while its switch is off.
------------------------------------------------------------------------------
local function RoleBox(make, key, name)
    DT.OnRefresh(make({
        name = NAME .. name, role = "dps", T = DT.Theme,
        on = function() return DT.SV()[key .. "On"] == true end,
        when = function() return Shown(key) end,
        moving = function() return DT.SV().moving == true end,
        makeBox = function(control) return DT.MakeBox(control, key .. "X", key .. "Y", key .. "Scale") end,
        label = DT.Label,
    }))
end
RoleBox(LibFury.RoleBox.Debuffs, "deb", "Debuffs")
RoleBox(LibFury.RoleBox.Sets, "sets", "Sets")

-- Imperial Group Frames
-- Trake za clanove grupe u imperijalnom stilu:
-- uloga (tank / heal / DPS), ime, kruna za vodju, health sa tacnim brojevima,
-- stanje: u borbi, mrtav, daleko, offline. Traka iz crvene prelazi u narandzastu kad health padne.

ImperialGroupFrames = ImperialGroupFrames or {}
local IG = ImperialGroupFrames
IG.name = "ImperialGroupFrames"

local WM = WINDOW_MANAGER
local EM = EVENT_MANAGER

local GOLD    = { 0.79, 0.65, 0.35 }
local GOLD_LT = { 0.95, 0.87, 0.65 }
local CRIMSON = { 0.33, 0.06, 0.06 }
local BG      = { 0.10, 0.06, 0.055 }
local TEXT    = { 0.96, 0.92, 0.81 }
local STATUS  = { 0.79, 0.69, 0.48 }
local DEADC   = { 0.88, 0.35, 0.29 }

local HEADER_H = 34
local ROW_H    = 38
local MAX_ROWS = 12

local ROLE_ICON = {
    tank = "EsoUI/Art/LFG/LFG_icon_tank.dds",
    heal = "EsoUI/Art/LFG/LFG_icon_healer.dds",
    dps  = "EsoUI/Art/LFG/LFG_icon_dps.dds",
}
local LEADER_ICON = "EsoUI/Art/UnitFrames/groupIcon_leader.dds"
local ROLE_ORDER = { tank = 1, heal = 2, dps = 3, none = 4 }

local defaults = {
    enabled     = true,
    point       = LEFT,
    relPoint    = LEFT,
    x           = 30,
    y           = -40,
    width       = 260,
    scale       = 1,
    locked      = true,
    showSelf    = true,
    bgAlpha     = 0.9,
    hideDefault = true,
}

IG.rows = {}
IG.test = nil   -- probna grupa (/igroup test)

------------------------------------------------------------
-- Pomocne funkcije
------------------------------------------------------------
local function Print(msg)
    d("|cC9A55A[Imperial Group]|r " .. msg)
end

local function Tex(parent, layer, level, c, a)
    local t = WM:CreateControl(nil, parent, CT_TEXTURE)
    t:SetDrawLayer(layer)
    t:SetDrawLevel(level)
    if c then t:SetColor(c[1], c[2], c[3], a or 1) end
    return t
end

local function Label(parent, font, c, align)
    local l = WM:CreateControl(nil, parent, CT_LABEL)
    l:SetFont(font)
    l:SetColor(c[1], c[2], c[3], 1)
    l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetDrawLayer(DL_OVERLAY)
    return l
end

local function Frame(parent, inset, thick, c, level)
    local e = {}
    for i = 1, 4 do e[i] = Tex(parent, DL_BACKGROUND, level, c, 1) end
    e[1]:SetAnchor(TOPLEFT, parent, TOPLEFT, inset, inset); e[1]:SetAnchor(TOPRIGHT, parent, TOPRIGHT, -inset, inset); e[1]:SetHeight(thick)
    e[2]:SetAnchor(BOTTOMLEFT, parent, BOTTOMLEFT, inset, -inset); e[2]:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, -inset, -inset); e[2]:SetHeight(thick)
    e[3]:SetAnchor(TOPLEFT, parent, TOPLEFT, inset, inset); e[3]:SetAnchor(BOTTOMLEFT, parent, BOTTOMLEFT, inset, -inset); e[3]:SetWidth(thick)
    e[4]:SetAnchor(TOPRIGHT, parent, TOPRIGHT, -inset, inset); e[4]:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, -inset, -inset); e[4]:SetWidth(thick)
    return e
end

-- boja trake po procentu health-a: crvena -> narandzasta
local function HealthColor(p)
    if p > 0.5 then return 0.66, 0.11, 0.11 end
    if p > 0.25 then return 0.75, 0.22, 0.11 end
    return 0.83, 0.34, 0.11
end

local function RoleOf(tag)
    local role
    if GetGroupMemberSelectedRole then role = GetGroupMemberSelectedRole(tag) end
    if (not role or role == LFG_ROLE_INVALID) and GetGroupMemberAssignedRole then role = GetGroupMemberAssignedRole(tag) end
    if role == LFG_ROLE_TANK then return "tank" end
    if role == LFG_ROLE_HEAL then return "heal" end
    if role == LFG_ROLE_DPS then return "dps" end
    return "none"
end

------------------------------------------------------------
-- Podaci o clanovima
------------------------------------------------------------
local function ReadMember(tag)
    local cur, _, max = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
    return {
        tag     = tag,
        name    = zo_strformat("<<C:1>>", GetUnitName(tag)),
        role    = RoleOf(tag),
        leader  = IsUnitGroupLeader(tag),
        online  = IsUnitOnline(tag),
        dead    = IsUnitDead(tag),
        far     = IsUnitInGroupSupportRange and not IsUnitInGroupSupportRange(tag) or false,
        combat  = IsUnitInCombat and IsUnitInCombat(tag) or false,
        hp      = cur or 0,
        max     = max or 0,
        isSelf  = AreUnitsEqual(tag, "player"),
    }
end

function IG.Members()
    if IG.test then return IG.test end
    local list = {}
    if not IsUnitGrouped("player") then return list end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag then
            local m = ReadMember(tag)
            if IG.sv.showSelf or not m.isSelf then table.insert(list, m) end
        end
    end
    table.sort(list, function(a, b)
        local ra, rb = ROLE_ORDER[a.role] or 4, ROLE_ORDER[b.role] or 4
        if ra ~= rb then return ra < rb end
        return a.name < b.name
    end)
    return list
end

------------------------------------------------------------
-- Prozor
------------------------------------------------------------
local function CreateRow(i)
    local w = IG.win
    local r = {}
    local y = HEADER_H + (i - 1) * ROW_H
    r.ctrl = WM:CreateControl(nil, w, CT_CONTROL)
    r.ctrl:SetAnchor(TOPLEFT, w, TOPLEFT, 10, y)
    r.ctrl:SetAnchor(TOPRIGHT, w, TOPRIGHT, -10, y)
    r.ctrl:SetHeight(ROW_H)

    -- uloga
    r.roleBox = Tex(r.ctrl, DL_CONTROLS, 1, GOLD, 1)
    r.roleBox:SetDimensions(26, 26)
    r.roleBox:SetAnchor(LEFT, r.ctrl, LEFT, 0, 0)
    r.roleBg = Tex(r.ctrl, DL_CONTROLS, 2, { 0.16, 0.08, 0.07 }, 1)
    r.roleBg:SetDimensions(22, 22)
    r.roleBg:SetAnchor(CENTER, r.roleBox, CENTER, 0, 0)
    r.role = Tex(r.ctrl, DL_CONTROLS, 3)
    r.role:SetDimensions(20, 20)
    r.role:SetAnchor(CENTER, r.roleBox, CENTER, 0, 0)

    -- ime, kruna, stanje
    r.leader = Tex(r.ctrl, DL_OVERLAY, 1)
    r.leader:SetTexture(LEADER_ICON)
    r.leader:SetDimensions(14, 14)
    r.leader:SetAnchor(TOPLEFT, r.roleBox, TOPRIGHT, 6, -6)
    r.name = Label(r.ctrl, "$(ANTIQUE_FONT)|15|soft-shadow-thin", TEXT)
    r.status = Label(r.ctrl, "$(MEDIUM_FONT)|12|soft-shadow-thin", STATUS, TEXT_ALIGN_RIGHT)
    r.status:SetAnchor(TOPRIGHT, r.ctrl, TOPRIGHT, 0, 0)
    r.status:SetHeight(16)
    r.name:SetHeight(16)
    r.name:SetAnchor(RIGHT, r.status, LEFT, -6, 0)
    r.name:SetMaxLineCount(1)
    r.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

    -- health traka (zlatni okvir, crvena traka)
    r.bar = WM:CreateControl(nil, r.ctrl, CT_CONTROL)
    r.bar:SetAnchor(BOTTOMLEFT, r.roleBox, BOTTOMRIGHT, 8, 4)
    r.bar:SetAnchor(BOTTOMRIGHT, r.ctrl, BOTTOMRIGHT, -2, -4)
    r.bar:SetHeight(14)
    local dark = Tex(r.bar, DL_CONTROLS, 0, { 0.10, 0.06, 0.03 }, 1)
    dark:SetAnchor(TOPLEFT, r.bar, TOPLEFT, -3, -3); dark:SetAnchor(BOTTOMRIGHT, r.bar, BOTTOMRIGHT, 3, 3)
    local gold = Tex(r.bar, DL_CONTROLS, 1, { 0.68, 0.53, 0.24 }, 1)
    gold:SetAnchor(TOPLEFT, r.bar, TOPLEFT, -2, -2); gold:SetAnchor(BOTTOMRIGHT, r.bar, BOTTOMRIGHT, 2, 2)
    local goldHi = Tex(r.bar, DL_CONTROLS, 2, { 0.93, 0.82, 0.54 }, 1)
    goldHi:SetAnchor(TOPLEFT, r.bar, TOPLEFT, -2, -2); goldHi:SetAnchor(TOPRIGHT, r.bar, TOPRIGHT, 2, -2); goldHi:SetHeight(1)
    r.track = Tex(r.bar, DL_CONTROLS, 3, { 0.11, 0.07, 0.06 }, 1)
    r.track:SetAnchorFill(r.bar)
    r.fill = Tex(r.bar, DL_CONTROLS, 4, { 0.66, 0.11, 0.11 }, 1)
    r.fill:SetAnchor(TOPLEFT, r.bar, TOPLEFT, 0, 0)
    r.fill:SetHeight(14)
    r.shade = Tex(r.bar, DL_CONTROLS, 5, { 0, 0, 0 }, 0.3)
    r.shade:SetAnchor(BOTTOMLEFT, r.fill, BOTTOMLEFT, 0, 0); r.shade:SetAnchor(BOTTOMRIGHT, r.fill, BOTTOMRIGHT, 0, 0); r.shade:SetHeight(6)
    r.shine = Tex(r.bar, DL_CONTROLS, 5, { 1, 1, 1 }, 0.18)
    r.shine:SetAnchor(TOPLEFT, r.fill, TOPLEFT, 0, 1); r.shine:SetAnchor(TOPRIGHT, r.fill, TOPRIGHT, 0, 1); r.shine:SetHeight(4)
    r.hp = Label(r.bar, "$(BOLD_FONT)|12|soft-shadow-thick", TEXT, TEXT_ALIGN_CENTER)
    r.hp:SetAnchor(CENTER, r.bar, CENTER, 0, 0)
    r.hp:SetDrawLevel(6)

    r.ctrl:SetHidden(true)
    IG.rows[i] = r
    return r
end

function IG.Create()
    local sv = IG.sv
    local w = WM:CreateTopLevelWindow("ImperialGroupFramesWindow")
    IG.win = w
    w:SetClampedToScreen(true)
    w:SetHidden(true)
    w:SetHandler("OnMoveStop", function(self)
        local _, point, _, rel, x, y = self:GetAnchor(0)
        sv.point, sv.relPoint, sv.x, sv.y = point, rel, x, y
    end)
    IG.bg = Tex(w, DL_BACKGROUND, 0, BG, sv.bgAlpha)
    IG.bg:SetAnchorFill(w)
    Frame(w, 0, 1, { 0.07, 0.04, 0.02 }, 1)
    Frame(w, 1, 2, GOLD, 2)
    Frame(w, 5, 1, CRIMSON, 2)

    local title = Label(w, "$(ANTIQUE_FONT)|17|soft-shadow-thick", GOLD_LT)
    title:SetAnchor(TOPLEFT, w, TOPLEFT, 12, 6)
    title:SetHeight(22)
    title:SetText("Group")
    IG.count = Label(w, "$(ANTIQUE_FONT)|14|soft-shadow-thin", GOLD, TEXT_ALIGN_RIGHT)
    IG.count:SetAnchor(TOPRIGHT, w, TOPRIGHT, -12, 6)
    IG.count:SetHeight(22)
    local div = Tex(w, DL_CONTROLS, 0, GOLD, 0.8)
    div:SetAnchor(TOPLEFT, w, TOPLEFT, 10, HEADER_H - 5)
    div:SetAnchor(TOPRIGHT, w, TOPRIGHT, -10, HEADER_H - 5)
    div:SetHeight(1)

    for i = 1, MAX_ROWS do CreateRow(i) end
    IG.fragment = ZO_HUDFadeSceneFragment:New(w)
end

function IG.Apply()
    local sv, w = IG.sv, IG.win
    if not w then return end
    w:ClearAnchors()
    w:SetAnchor(sv.point, GuiRoot, sv.relPoint, sv.x, sv.y)
    w:SetScale(sv.scale)
    w:SetMovable(not sv.locked)
    w:SetMouseEnabled(not sv.locked)
    IG.bg:SetAlpha(sv.bgAlpha)
    IG.Refresh()
end

function IG.Refresh()
    local sv, w = IG.sv, IG.win
    if not w then return end
    local list = IG.Members()
    local shown = #list > 0 and sv.enabled

    if shown then
        HUD_SCENE:AddFragment(IG.fragment)
        HUD_UI_SCENE:AddFragment(IG.fragment)
    else
        HUD_SCENE:RemoveFragment(IG.fragment)
        HUD_UI_SCENE:RemoveFragment(IG.fragment)
        w:SetHidden(true)
        return
    end

    local count = math.min(#list, MAX_ROWS)
    w:SetDimensions(sv.width, HEADER_H + count * ROW_H + 6)

    local online = 0
    for _, m in ipairs(list) do if m.online then online = online + 1 end end
    IG.count:SetText(online .. " / " .. #list)

    for i, r in ipairs(IG.rows) do
        local m = list[i]
        if not m then
            r.ctrl:SetHidden(true)
        else
            r.ctrl:SetHidden(false)
            r.role:SetTexture(ROLE_ICON[m.role] or ROLE_ICON.dps)
            r.role:SetHidden(m.role == "none")
            r.role:SetDesaturation(m.dead and 1 or 0)
            r.leader:SetHidden(not m.leader)
            r.name:ClearAnchors()
            r.name:SetAnchor(TOPLEFT, r.roleBox, TOPRIGHT, m.leader and 22 or 8, -6)
            r.name:SetAnchor(RIGHT, r.status, LEFT, -6, 0)
            r.name:SetText(m.name)

            local status, sc = "", STATUS
            if not m.online then status = "offline"
            elseif m.dead then status, sc = "dead", DEADC
            elseif m.far then status = "far away"
            elseif m.combat then status = "in combat" end
            r.status:SetText(status)
            r.status:SetColor(sc[1], sc[2], sc[3], 1)

            local p = (m.max > 0 and not m.dead) and zo_clamp(m.hp / m.max, 0, 1) or 0
            local bw = r.bar:GetWidth()
            r.fill:SetWidth(math.max(0, bw * p))
            r.fill:SetHidden(p <= 0)
            r.shade:SetHidden(p <= 0)
            r.shine:SetHidden(p <= 0)
            if not m.online or m.dead then
                r.fill:SetColor(0.35, 0.33, 0.30, 1)
            else
                r.fill:SetColor(HealthColor(p))
            end
            if not m.online then
                r.hp:SetText("")
            elseif m.dead then
                r.hp:SetText("0")
            else
                r.hp:SetText(ZO_CommaDelimitNumber(m.hp) .. " / " .. ZO_CommaDelimitNumber(m.max))
            end
            r.ctrl:SetAlpha((not m.online) and 0.4 or (m.far and 0.55 or 1))
        end
    end
end

------------------------------------------------------------
-- Standardne trake grupe iz igre
------------------------------------------------------------
local function HideDefault()
    if not IG.sv.hideDefault then return end
    local ok = false
    if UNIT_FRAMES and UNIT_FRAMES.SetGroupAndRaidFramesHiddenForReason then
        ok = pcall(UNIT_FRAMES.SetGroupAndRaidFramesHiddenForReason, UNIT_FRAMES, "ImperialGroupFrames", true)
    end
    if not ok then
        for _, name in ipairs({ "ZO_SmallGroupAnchorFrame", "ZO_LargeGroupAnchorFrame1", "ZO_LargeGroupAnchorFrame2", "ZO_LargeGroupAnchorFrame3" }) do
            local c = rawget(_G, name)
            if c and c.SetAlpha then c:SetAlpha(0) end
        end
    end
end

------------------------------------------------------------
-- Probna grupa: da vidis izgled i kad si sam
------------------------------------------------------------
local function MakeTest()
    return {
        { name = "Valerius", role = "tank", leader = true,  online = true,  dead = false, far = false, combat = true,  hp = 31200, max = 42000 },
        { name = "Aurelia",  role = "heal", leader = false, online = true,  dead = false, far = false, combat = true,  hp = 24100, max = 26000 },
        { name = "Me",       role = "dps",  leader = false, online = true,  dead = false, far = false, combat = true,  hp = 9800,  max = 24910 },
        { name = "Marcus",   role = "dps",  leader = false, online = true,  dead = true,  far = false, combat = false, hp = 0,     max = 22800 },
        { name = "Livia",    role = "dps",  leader = false, online = true,  dead = false, far = true,  combat = false, hp = 23500, max = 23500 },
        { name = "Cassia",   role = "dps",  leader = false, online = false, dead = false, far = false, combat = false, hp = 0,     max = 22000 },
    }
end

------------------------------------------------------------
-- Komande: /igroup
------------------------------------------------------------
local function PrintHelp()
    Print("Commands:")
    d("  /igroup test          - test group (see the look while solo), again = off")
    d("  /igroup unlock | lock - move it (press . for the cursor)")
    d("  /igroup scale 1.2     - size")
    d("  /igroup width 260     - width")
    d("  /igroup self on | off - include yourself in the list")
    d("  /igroup bg 90         - background opacity (0-100)")
    d("  /igroup default on | off - default group frames (then /reloadui)")
    d("  /igroup on | off      - turn on / off")
    d("  /igroup reset         - reset position and size")
end

local function HandleSlash(args)
    local cmd, val = zo_strsplit(" ", args or "")
    cmd = cmd and string.lower(cmd) or ""
    local num = tonumber(val)
    local sv = IG.sv
    if cmd == "test" then
        IG.test = (not IG.test) and MakeTest() or nil
        Print(IG.test and "Test group on (/igroup test again to turn it off)." or "Test group off.")
    elseif cmd == "unlock" or cmd == "lock" then
        sv.locked = (cmd == "lock")
        Print(sv.locked and "Locked." or "Unlocked. Press . (period) and drag the window. (When solo, type /igroup test first.)")
    elseif cmd == "scale" and num then
        sv.scale = zo_clamp(num, 0.5, 3)
    elseif cmd == "width" and num then
        sv.width = zo_clamp(math.floor(num), 180, 600)
    elseif cmd == "self" and (val == "on" or val == "off") then
        sv.showSelf = (val == "on")
    elseif cmd == "bg" and num then
        sv.bgAlpha = zo_clamp(num, 0, 100) / 100
    elseif cmd == "default" and (val == "on" or val == "off") then
        sv.hideDefault = (val == "off")
        Print("Saved. Type /reloadui to apply.")
    elseif cmd == "on" or cmd == "off" then
        sv.enabled = (cmd == "on")
    elseif cmd == "reset" then
        sv.point, sv.relPoint, sv.x, sv.y = defaults.point, defaults.relPoint, defaults.x, defaults.y
        sv.width, sv.scale = defaults.width, defaults.scale
    else
        PrintHelp()
        return
    end
    IG.Apply()
end

------------------------------------------------------------
-- Pokretanje
------------------------------------------------------------
local function OnAddOnLoaded(_, addonName)
    if addonName ~= IG.name then return end
    EM:UnregisterForEvent(IG.name, EVENT_ADD_ON_LOADED)
    SLASH_COMMANDS["/igroup"] = HandleSlash
    IG.sv = ZO_SavedVars:NewAccountWide("ImperialGroupFrames_SV", 1, nil, defaults)

    local ok, err = pcall(function()
        IG.Create()
        IG.Apply()
    end)
    if not ok then Print("Error creating the window: " .. tostring(err)) return end

    local function refresh() IG.Refresh() end
    for i, ev in ipairs({ EVENT_GROUP_UPDATE, EVENT_GROUP_MEMBER_JOINED, EVENT_GROUP_MEMBER_LEFT,
                          EVENT_LEADER_UPDATE, EVENT_GROUP_MEMBER_ROLE_CHANGED, EVENT_GROUP_MEMBER_CONNECTED_STATUS,
                          EVENT_PLAYER_ACTIVATED }) do
        if ev then EM:RegisterForEvent(IG.name .. "_G" .. i, ev, refresh) end
    end
    EM:RegisterForEvent(IG.name .. "_PA", EVENT_PLAYER_ACTIVATED, HideDefault)
    -- health, smrt, domet i borba se osvezavaju 4 puta u sekundi
    EM:RegisterForUpdate(IG.name .. "_Tick", 250, function()
        if IG.win and not IG.win:IsHidden() then
            local ok2, err2 = pcall(IG.Refresh)
            if not ok2 and not IG.errShown then
                IG.errShown = true
                Print("Error: " .. tostring(err2))
            end
        end
    end)
end

EM:RegisterForEvent(IG.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)

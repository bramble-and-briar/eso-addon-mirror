local DDT = {}
local ADDON = "IADPSStatusTracker"

---------------------------------------------------------------- constants
local COLW, ROWH, PAD = 260, 18, 8            -- column width, row height, padding
local MAX_ROWS = 20                           -- most breakdown rows that can be shown
local TITLE_H, HEAD_H = 22, 22
local OPACITY_MIN, OPACITY_MAX = 0.1, 1.0
local SLIDER_X, SLIDER_BOTTOM, SLIDER_H = 80, 11, 4      -- where the opacity slider sits in the window
local GRACE_MS = 5000                         -- out of combat longer than this = the next fight is a new battle

-- LibGroupBroadcast: protocol id 271 is inside the 270-279 block reserved on the ESOUI wiki.
-- One message is limited to 32 bytes, so the breakdown is sent a few abilities at a time.
local PROTOCOL_ID = 271
local PAGE_SIZE, MAX_PAGES = 3, 8             -- 3 abilities per message, up to 24 abilities

local DAMAGE_RESULTS = {
    ACTION_RESULT_DAMAGE, ACTION_RESULT_CRITICAL_DAMAGE,
    ACTION_RESULT_DOT_TICK, ACTION_RESULT_DOT_TICK_CRITICAL,
    ACTION_RESULT_BLOCKED_DAMAGE, ACTION_RESULT_DAMAGE_SHIELDED,
    ACTION_RESULT_PRECISE_DAMAGE, ACTION_RESULT_WRECKING_DAMAGE,
}
local SOURCE_TYPES = {
    COMBAT_UNIT_TYPE_PLAYER, COMBAT_UNIT_TYPE_PLAYER_PET, COMBAT_UNIT_TYPE_PLAYER_COMPANION,
}

---------------------------------------------------------------- state
local win, fragment
local active = false                         -- is the window currently added to the HUD?
local leftDown = false                       -- left mouse button state, from the window's mouse events
local layoutPartner                          -- last layout used (with or without the duo column)
-- first / last = game time (ms) of your first and last damage in this battle
local me = { units = {} }     -- units[unitId] = { name, total, abilities = { [name] = { dmg, id } }, first, last }: one entry per enemy you hit
local bossIds, bossNames = {}, {}   -- the bosses: by unit id (exact), and by name (fallback)
local partner                                -- { name, total, seconds, count, ranks = { [i] = { id, dmg } } }
local inBattle, lastCombatEnd = false, 0
local protocol
local nameCache = {}

---------------------------------------------------------------- saved data (per server)
local function SV()
    IADPSStatusTrackerSV = IADPSStatusTrackerSV or {}
    local world = GetWorldName()              -- NA / EU megaserver: keep their settings apart
    IADPSStatusTrackerSV[world] = IADPSStatusTrackerSV[world] or {}
    local sv = IADPSStatusTrackerSV[world]
    if sv.rows == nil then sv.rows = 10 end
    if sv.short == nil then sv.short = false end     -- false: 123,456   true: 123.5K
    if sv.auto == nil then sv.auto = true end        -- show the window automatically during Infinite Archive runs
    if sv.scope == nil then sv.scope = "auto" end    -- "auto": boss damage once a boss was hit, else everything   "boss"   "all"
    if sv.timeBase == nil then sv.timeBase = "damage" end   -- "damage": first to last hit   "combat": time in combat
    return sv
end

---------------------------------------------------------------- helpers
local function Num(n)
    n = math.floor(n + 0.5)
    if SV().short then
        if n >= 1000000000 then return string.format("%.2fB", n / 1000000000) end
        if n >= 1000000 then return string.format("%.2fM", n / 1000000) end
        if n >= 1000 then return string.format("%.1fK", n / 1000) end
    end
    return ZO_CommaDelimitNumber(n)
end

local function Pct(part, whole)
    if whole <= 0 then return "0.0%" end
    return string.format("%.1f%%", part / whole * 100)
end

local function FormatTime(sec)
    sec = math.floor(sec)
    local h = math.floor(sec / 3600)
    local m = math.floor((sec % 3600) / 60)
    if h > 0 then return string.format("%d:%02d:%02d", h, m, sec % 60) end
    return string.format("%d:%02d", m, sec % 60)
end

-- Is this enemy a boss? By unit id when the boss unit ids are known (exact), otherwise by name.
local function IsBoss(unitId, name)
    if next(bossIds) then return bossIds[unitId] ~= nil end
    return bossNames[name] == true
end

-- Adds up the enemies (all of them, or only the bosses). Because every enemy is kept separately,
-- "boss" is decided afterwards, so damage dealt before the boss was recognised still counts.
local function Combine(onlyBoss)
    local view = { total = 0, abilities = {} }
    for unitId, u in pairs(me.units) do
        if not onlyBoss or IsBoss(unitId, u.name) then
            view.total = view.total + u.total
            if u.first and (not view.first or u.first < view.first) then view.first = u.first end
            if u.last and (not view.last or u.last > view.last) then view.last = u.last end
            for name, a in pairs(u.abilities) do
                local v = view.abilities[name]
                if v then
                    v.dmg = v.dmg + a.dmg
                else
                    view.abilities[name] = { dmg = a.dmg, id = a.id }
                end
            end
        end
    end
    return view
end

-- Which damage the window shows, chosen with /ddscope:
--   "boss": only damage to bosses, timed from your first to your last boss hit (like Combat Metrics' Boss DPS)
--   "all":  damage to every enemy
--   "auto": boss damage as soon as a boss has been hit, otherwise everything
-- Returns the damage and whether it is the boss view.
local function View()
    local scope = SV().scope
    if scope == "all" then return Combine(false), false end
    local boss = Combine(true)
    if scope == "boss" or boss.total > 0 then return boss, true end
    return Combine(false), false
end

-- The time DPS is divided by. Two ways, chosen with /ddtime:
--   "damage": from your first to your last hit of the battle (of the damage being shown)
--   "combat": from entering combat until combat ends (or until now, while still fighting)
-- Either way it stops counting when the fight is over, so the numbers stay put.
local function DpsSeconds(set)
    if SV().timeBase == "combat" then
        if not me.start then return 1 end
        local stop = IsUnitInCombat("player") and GetGameTimeMilliseconds() or math.max(lastCombatEnd, me.start)
        return math.max((stop - me.start) / 1000, 1)
    end
    if not set.first then return 1 end
    return math.max((set.last - set.first) / 1000, 1)
end

-- "@Poppykap" -> "Poppykap"
local function ShortName(name)
    return (string.gsub(name, "^@", ""))
end

-- The other player in your group, if there is one
local function GetPartnerName()
    local mine = GetDisplayName()
    for i = 1, GetGroupSize() do
        local name = GetUnitDisplayName(GetGroupUnitTagByIndex(i))
        if name ~= mine then return name end
    end
    return nil
end

local function AbilityNameById(id)
    local name = nameCache[id]
    if not name then
        name = zo_strformat(SI_ABILITY_NAME, GetAbilityName(id))
        nameCache[id] = name
    end
    return name
end

local function SortedList(abilities)
    local list = {}
    for name, a in pairs(abilities) do
        list[#list + 1] = { name = name, dmg = a.dmg, id = a.id }
    end
    table.sort(list, function(x, y) return x.dmg > y.dmg end)
    return list
end

-- The partner's breakdown arrives in pieces; merge it into one list sorted highest first.
local function PartnerList()
    local byName, list = {}, {}
    for i = 1, PAGE_SIZE * MAX_PAGES do
        local r = partner.ranks[i]
        if r then
            local name = AbilityNameById(r.id)
            local e = byName[name]
            if e then
                e.dmg = e.dmg + r.dmg
            else
                e = { name = name, dmg = r.dmg }
                byName[name] = e
                list[#list + 1] = e
            end
        end
    end
    table.sort(list, function(x, y) return x.dmg > y.dmg end)
    return list
end

---------------------------------------------------------------- collecting your damage
local targetNameCache = {}

local function TargetName(raw)
    local name = targetNameCache[raw]
    if not name then
        name = zo_strformat(SI_UNIT_NAME, raw)
        targetNameCache[raw] = name
    end
    return name
end

-- The enemies the game currently marks as bosses (unit tags boss1, boss2, ...): remember their names
local function RefreshBosses()
    for i = 1, 12 do
        local tag = "boss" .. i
        if DoesUnitExist(tag) then bossNames[TargetName(GetUnitName(tag))] = true end
    end
end

-- Effects on the boss unit tags tell us the bosses' unit ids
local function OnBossEffect(_, _, _, _, _, _, _, _, _, _, _, _, _, unitName, unitId)
    if unitId and unitId > 0 then bossIds[unitId] = TargetName(unitName) end
end

local function AddHit(set, name, abilityId, hitValue, now)
    if not set.first then set.first = now end
    set.last = now
    local a = set.abilities[name]
    if not a then
        a = { dmg = 0, id = abilityId }
        set.abilities[name] = a
    end
    a.dmg = a.dmg + hitValue
    set.total = set.total + hitValue
end

local function OnCombat(_, _, _, abilityName, _, _, _, _, targetName, targetType, hitValue, _, _, _, _, targetUnitId, abilityId)
    if hitValue <= 0 then return end
    -- ignore damage aimed at ourselves, our group or our pets
    if targetType == COMBAT_UNIT_TYPE_PLAYER or targetType == COMBAT_UNIT_TYPE_GROUP
        or targetType == COMBAT_UNIT_TYPE_PLAYER_PET then
        return
    end
    local unit = me.units[targetUnitId]
    if not unit then
        unit = { name = TargetName(targetName), total = 0, abilities = {} }
        me.units[targetUnitId] = unit
    end
    AddHit(unit, zo_strformat(SI_ABILITY_NAME, abilityName), abilityId, hitValue, GetGameTimeMilliseconds())
end

-- Every enemy you hit, biggest first, so the boss choice can be checked (/ddtargets, /ddexport)
local function TargetLines()
    local list = {}
    for unitId, u in pairs(me.units) do
        list[#list + 1] = { name = u.name, id = unitId, dmg = u.total, boss = IsBoss(unitId, u.name) }
    end
    table.sort(list, function(x, y) return x.dmg > y.dmg end)
    local lines = {}
    for _, e in ipairs(list) do
        lines[#lines + 1] = string.format("  %s (id %d)%s  %s", e.name, e.id, e.boss and " [boss]" or "", Num(e.dmg))
    end
    return lines
end

-- A new battle starts when you enter combat after having been out of it for more than GRACE_MS.
-- The numbers then reset; they stay on screen after the fight ends.
local function OnCombatState(_, inCombat)
    local now = GetGameTimeMilliseconds()
    if inCombat then
        if not inBattle or now - lastCombatEnd > GRACE_MS then DDT.Reset() end
        inBattle = true
        RefreshBosses()
    else
        lastCombatEnd = now
    end
end

---------------------------------------------------------------- sharing with your partner
local page, cycleActive, cycleTotal, cycleList, cycleSeconds = 0, false, 0, nil, 1
local lastTotalSent, lastCycleEnd = -1, 0

local function OnPartnerData(unitTag, data)
    local name = GetUnitDisplayName(unitTag)
    if name == GetDisplayName() then return end
    if not partner or partner.name ~= name then
        partner = { name = name, ranks = {} }
    end
    partner.total = data.total * 1000
    partner.seconds = math.max(data.time / 10, 1)
    partner.count = data.count
    local ids, dmg = data.ids or {}, data.dmg or {}
    for i = 1, #ids do
        partner.ranks[data.page * PAGE_SIZE + i] = { id = ids[i], dmg = (dmg[i] or 0) * 1000 }
    end
    for i = data.count + 1, PAGE_SIZE * MAX_PAGES do partner.ranks[i] = nil end
end

local function SetupBroadcast()
    local LGB = LibGroupBroadcast             -- optional dependency: nil when the library is not installed
    if not LGB then return end
    local handler = LGB:RegisterHandler(ADDON)
    handler:SetDisplayName("IA DPS/Status Effect Tracker")
    handler:SetDescription("Shares your damage total and damage breakdown with your duo partner.")

    protocol = handler:DeclareProtocol(PROTOCOL_ID, "IADPSShare")
    protocol:AddField(LGB.CreateNumericField("total", { minValue = 0, maxValue = 268435455 }))   -- thousands of damage
    protocol:AddField(LGB.CreateNumericField("time", { minValue = 0, maxValue = 262143 }))       -- DPS time, tenths of a second
    protocol:AddField(LGB.CreateNumericField("count", { minValue = 0, maxValue = PAGE_SIZE * MAX_PAGES }))
    protocol:AddField(LGB.CreateNumericField("page", { minValue = 0, maxValue = MAX_PAGES - 1 }))
    protocol:AddField(LGB.CreateArrayField(
        LGB.CreateNumericField("ids", { minValue = 0, maxValue = 524287 }), { maxLength = PAGE_SIZE }))
    protocol:AddField(LGB.CreateArrayField(
        LGB.CreateNumericField("dmg", { minValue = 0, maxValue = 16777215 }), { maxLength = PAGE_SIZE }))
    protocol:OnData(OnPartnerData)
    protocol:Finalize({ replaceQueuedMessages = true })
end

-- Sends one page of your breakdown. A full set of pages goes out whenever your damage changed,
-- and again every 15 seconds so a partner who just joined or relogged catches up.
local function ShareTick()
    if not protocol or SV().share == false or not IsUnitGrouped("player") then return end
    local now = GetGameTimeMilliseconds()
    if not cycleActive then
        local view = View()
        if view.total == lastTotalSent and now - lastCycleEnd < 15000 then return end
        cycleActive, page = true, 0
        cycleTotal = view.total
        cycleSeconds = DpsSeconds(view)
        cycleList = SortedList(view.abilities)
    end

    local count = math.min(#cycleList, PAGE_SIZE * MAX_PAGES)
    local pages = math.max(1, math.ceil(count / PAGE_SIZE))
    local ids, dmg = {}, {}
    for i = page * PAGE_SIZE + 1, math.min(count, (page + 1) * PAGE_SIZE) do
        ids[#ids + 1] = math.min(cycleList[i].id, 524287)
        dmg[#dmg + 1] = math.min(math.floor(cycleList[i].dmg / 1000), 16777215)
    end
    protocol:Send({
        total = math.min(math.floor(cycleTotal / 1000), 268435455),
        time = math.min(math.floor(cycleSeconds * 10), 262143),
        count = count, page = page, ids = ids, dmg = dmg,
    })

    page = page + 1
    if page >= pages then
        cycleActive = false
        lastTotalSent, lastCycleEnd = cycleTotal, now
    end
end

---------------------------------------------------------------- window
-- Shows the duo column only while you have a partner, and sizes the window to fit.
local function Layout(showPartner)
    if not win then return end
    local rows = SV().rows
    for c, col in ipairs(win.cols) do
        local visible = (c == 1) or showPartner
        col.header:SetHidden(not visible)
        for i = 1, MAX_ROWS do
            local hide = (not visible) or i > rows
            col.rows[i].name:SetHidden(hide)
            col.rows[i].value:SetHidden(hide)
        end
    end
    local columns = showPartner and 2 or 1
    local width = PAD + columns * (COLW + PAD)
    local height = PAD + TITLE_H + HEAD_H + PAD + rows * ROWH + PAD + 24   -- 24 = opacity slider
    win.localW, win.localH = width, height
    win.slider.w = math.max(width - 110, 40)
    win:SetWidth(width)
    win:SetHeight(height)
    win.slider.track:SetWidth(win.slider.w)
    DDT.SetOpacity(SV().alpha or 0.65)
end

-- Every row shows how much DPS that ability contributed, so the rows add up to the DPS in the header.
local function FillColumn(col, header, list, seconds)
    col.header:SetText(header)
    for i = 1, SV().rows do
        local e = list[i]
        col.rows[i].name:SetText(e and e.name or "")
        col.rows[i].value:SetText(e and Num(e.dmg / seconds) or "")
    end
end

local function Refresh()
    if not win or win:IsHidden() then return end

    local partnerName = GetPartnerName()
    local showPartner = partnerName ~= nil
    if showPartner ~= layoutPartner then
        layoutPartner = showPartner
        Layout(showPartner)
    end

    local view, isBoss = View()
    local mySeconds = DpsSeconds(view)
    local myDps = view.total / mySeconds
    local haveData = showPartner and partner and partner.name == partnerName and partner.total ~= nil
    local partnerDps = haveData and (partner.total / partner.seconds) or 0
    local groupDps = myDps + partnerDps

    win.title:SetText(string.format("Group DPS %s%s     Time %s", Num(groupDps),
        isBoss and " (boss)" or "", FormatTime(view.first and mySeconds or 0)))

    FillColumn(win.cols[1],
        string.format("%s %s/%s", ShortName(GetDisplayName()), Num(myDps), Pct(myDps, groupDps)),
        SortedList(view.abilities), mySeconds)

    if showPartner then
        if haveData then
            FillColumn(win.cols[2],
                string.format("%s %s/%s", ShortName(partnerName), Num(partnerDps), Pct(partnerDps, groupDps)),
                PartnerList(), partner.seconds)
        else
            local why = LibGroupBroadcast and "waiting for their addon" or "LibGroupBroadcast missing"
            FillColumn(win.cols[2], ShortName(partnerName) .. " (" .. why .. ")", {}, 1)
        end
    end
end

-- Window background opacity (0.1 - 1.0), set with the slider along the bottom edge.
function DDT.SetOpacity(a)
    a = math.max(OPACITY_MIN, math.min(OPACITY_MAX, a))
    SV().alpha = a
    if not win then return end
    win.bg:SetCenterColor(0, 0, 0, a)
    win.slider.knob:ClearAnchors()
    win.slider.knob:SetAnchor(CENTER, win.slider.track, LEFT, (a - OPACITY_MIN) / (OPACITY_MAX - OPACITY_MIN) * (win.slider.w or 100), 0)
end

function DDT.SetScale(v)
    v = math.max(0.5, math.min(2.0, v))
    SV().scale = v
    if win then win:SetScale(v) end
end

-- Put the window's top-left corner at (x, y), correcting for any scale-related offset error.
function DDT.PlaceWindow(x, y)
    if not win then return end
    local ox, oy = x, y
    win:ClearAnchors()
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, ox, oy)
    for i = 1, 3 do
        zo_callLater(function()
            local dx, dy = x - win:GetLeft(), y - win:GetTop()
            if math.abs(dx) > 0.5 or math.abs(dy) > 0.5 then
                ox, oy = ox + dx, oy + dy
                win:ClearAnchors()
                win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, ox, oy)
            end
        end, i * 50)
    end
end

-- The window lives in the HUD scenes, so it stays on screen during play and tucks away
-- with menus and the map.
local function SetActive(show)
    active = show
    if not win then return end
    if not fragment then
        fragment = ZO_SimpleSceneFragment:New(win)
        fragment:RegisterCallback("StateChange", function(_, newState)
            if newState == SCENE_FRAGMENT_SHOWN then Refresh() end
        end)
    end
    if show then
        HUD_SCENE:AddFragment(fragment)
        HUD_UI_SCENE:AddFragment(fragment)
    else
        HUD_SCENE:RemoveFragment(fragment)
        HUD_UI_SCENE:RemoveFragment(fragment)
    end
end

local function RunIsActive()
    return IsInstanceEndlessDungeon() and IsEndlessDungeonStarted() and not IsEndlessDungeonCompleted()
end

-- Shown from the start of an Infinite Archive run until you leave the Archive.
function DDT.UpdateVisibility()
    if SV().auto == false then return end
    if RunIsActive() then
        SetActive(true)                          -- a run is going
    elseif not IsInstanceEndlessDungeon() then
        SetActive(false)                         -- you left the Archive
    elseif IsEndlessDungeonCompleted() then
        SetActive(true)                          -- the run is over (no threads left) but you are still in the Archive
    end
end

local function BuildWindow()
    local sv = SV()
    win = WINDOW_MANAGER:CreateTopLevelWindow("IADPSTracker_Window")
    win:SetMovable(false)   -- moving and resizing are handled by PollResize below
    win:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then leftDown = true end
    end)
    win:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then leftDown = false end
    end)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    win:SetScale(sv.scale or 1)
    win:SetHandler("OnMouseWheel", function(_, delta)       -- Ctrl + mouse wheel also resizes
        if IsControlKeyDown() then DDT.SetScale((SV().scale or 1) + delta * 0.05) end
    end)
    if sv.pos then
        DDT.PlaceWindow(sv.pos.x, sv.pos.y)
    else
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 40, 300)
    end

    local bg = WINDOW_MANAGER:CreateControl(nil, win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetCenterColor(0, 0, 0, sv.alpha or 0.65)
    bg:SetEdgeColor(1, 1, 1, 0.3)
    bg:SetEdgeTexture("", 1, 1, 1)
    win.bg = bg

    win.title = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    win.title:SetFont("ZoFontGameBold")
    win.title:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, PAD)

    win.cols = {}
    for c = 1, 2 do
        local x = PAD + (c - 1) * (COLW + PAD)
        local col = { rows = {} }

        col.header = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
        col.header:SetFont("ZoFontGameBold")
        col.header:SetDimensions(COLW, HEAD_H)
        col.header:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        col.header:SetAnchor(TOPLEFT, win, TOPLEFT, x, PAD + TITLE_H)

        for i = 1, MAX_ROWS do
            local y = PAD + TITLE_H + HEAD_H + PAD + (i - 1) * ROWH
            local name = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
            name:SetFont("ZoFontGame")
            name:SetDimensions(COLW - 100, ROWH)
            name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
            name:SetAnchor(TOPLEFT, win, TOPLEFT, x, y)

            local value = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
            value:SetFont("ZoFontGame")
            value:SetDimensions(100, ROWH)
            value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
            value:SetAnchor(TOPLEFT, win, TOPLEFT, x + COLW - 100, y)

            col.rows[i] = { name = name, value = value }
        end
        win.cols[c] = col
    end

    -- resize grips (bottom-left and bottom-right corners); drag them in cursor mode
    win.grips = {}
    for _, side in ipairs({ "left", "right" }) do
        local g = WINDOW_MANAGER:CreateControl(nil, win, CT_BACKDROP)
        g:SetDimensions(16, 16)
        g:SetCenterColor(1, 1, 1, 0.45)
        g:SetEdgeColor(1, 1, 1, 0.9)
        g:SetEdgeTexture("", 1, 1, 1)
        g:SetMouseEnabled(false)
        local corner = side == "left" and BOTTOMLEFT or BOTTOMRIGHT
        g:SetAnchor(corner, win, corner, 0, 0)
        win.grips[side] = g
    end

    -- opacity slider along the bottom (drag the knob in cursor mode)
    win.slider = {}
    win.slider.label = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    win.slider.label:SetFont("ZoFontGameSmall")
    win.slider.label:SetText("Opacity")
    win.slider.label:SetMouseEnabled(false)
    win.slider.label:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 24, -5)
    win.slider.track = WINDOW_MANAGER:CreateControl(nil, win, CT_BACKDROP)
    win.slider.track:SetDimensions(100, 4)
    win.slider.track:SetCenterColor(1, 1, 1, 0.35)
    win.slider.track:SetEdgeColor(1, 1, 1, 0.6)
    win.slider.track:SetEdgeTexture("", 1, 1, 1)
    win.slider.track:SetMouseEnabled(false)
    win.slider.track:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 80, -11)
    win.slider.knob = WINDOW_MANAGER:CreateControl(nil, win, CT_BACKDROP)
    win.slider.knob:SetDimensions(10, 16)
    win.slider.knob:SetCenterColor(1, 1, 1, 0.9)
    win.slider.knob:SetEdgeColor(0, 0, 0, 0.8)
    win.slider.knob:SetEdgeTexture("", 1, 1, 1)
    win.slider.knob:SetMouseEnabled(false)

    layoutPartner = false
    Layout(false)
end

---------------------------------------------------------------- move + resize (cursor mode)
-- Press "." for cursor mode, then:
--   * drag anywhere on the window  -> move it
--   * drag a bottom corner square  -> resize (scales the window); the opposite top corner stays put
local rs, mv, sl, prevDown

-- The slider's on-screen box. The track is measured as width x window scale, so the knob reaches
-- both ends at any window size.
-- The slider's box on screen. Everything is worked out from the window's own screen size and the sizes
-- stored when the window was laid out, so it is right at any window scale.
local function SliderBounds()
    local left, top = win:GetLeft(), win:GetTop()
    local perUnit = (win:GetRight() - left) / math.max(win.localW or 1, 1)      -- screen pixels per window unit
    local x = left + SLIDER_X * perUnit
    local y = top + ((win.localH or 0) - SLIDER_BOTTOM - SLIDER_H) * perUnit
    return x, y, x + (win.slider.w or 100) * perUnit, y + SLIDER_H * perUnit
end

local function OverSlider(mx, my)
    local left, top, right, bottom = SliderBounds()
    return mx >= left - 8 and mx <= right + 8 and my >= top - 10 and my <= bottom + 10
end

local function SetOpacityFromMouse(mx)
    local left, _, right = SliderBounds()
    local frac = (mx - left) / math.max(right - left, 1)
    if frac > 0.97 then frac = 1 elseif frac < 0.03 then frac = 0 end     -- easy to reach both ends
    DDT.SetOpacity(OPACITY_MIN + frac * (OPACITY_MAX - OPACITY_MIN))
end


local function Inside(c, mx, my, pad)
    pad = pad or 0
    return mx >= c:GetLeft() - pad and mx <= c:GetRight() + pad
        and my >= c:GetTop() - pad and my <= c:GetBottom() + pad
end

local function StartResize(side)
    local mx, my = GetUIMousePosition()
    rs = { side = side, scale = win:GetScale(), left = win:GetLeft(), top = win:GetTop(),
           right = win:GetRight(), mx = mx, my = my }
    win:ClearAnchors()
    if side == "right" then
        rs.ox, rs.oy = rs.left, rs.top
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, rs.ox, rs.oy)
    else
        rs.ox, rs.oy = rs.right, rs.top
        win:SetAnchor(TOPRIGHT, GuiRoot, TOPLEFT, rs.ox, rs.oy)
    end
end

local function StartMove(mx, my)
    mv = { dx = mx - win:GetLeft(), dy = my - win:GetTop() }
    mv.ox, mv.oy = win:GetLeft(), win:GetTop()
    win:ClearAnchors()
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, mv.ox, mv.oy)
end

local function EndDrag()
    local sv = SV()
    sv.pos = { x = win:GetLeft(), y = win:GetTop() }
    rs, mv = nil, nil
    DDT.PlaceWindow(sv.pos.x, sv.pos.y)   -- back to a normal top-left anchor
end

local function PollResize()
    if not win or win:IsHidden() then rs, mv, sl, prevDown = nil, nil, nil, false return end
    local down = leftDown
    local mx, my = GetUIMousePosition()
    local pressed = down and not prevDown     -- the moment the button goes down
    prevDown = down

    if not rs and not mv and not sl then
        if pressed and SCENE_MANAGER:IsShowing("hudui") then
            local onGrip
            for side, g in pairs(win.grips) do
                if Inside(g, mx, my, 2) then onGrip = side break end
            end
            if OverSlider(mx, my) then
                sl = true
                SetOpacityFromMouse(mx)
            elseif onGrip then
                StartResize(onGrip)
            elseif Inside(win, mx, my) then
                StartMove(mx, my)
            end
        end
        return
    end

    if not down then
        if sl then sl = nil else EndDrag() end
        return
    end

    if sl then SetOpacityFromMouse(mx) return end

    if mv then
        mv.ox = mv.ox + ((mx - mv.dx) - win:GetLeft())
        mv.oy = mv.oy + ((my - mv.dy) - win:GetTop())
        win:ClearAnchors()
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, mv.ox, mv.oy)
        return
    end

    local sx
    if rs.side == "right" then
        sx = (mx - rs.left) / math.max(rs.mx - rs.left, 8)
    else
        sx = (rs.right - mx) / math.max(rs.right - rs.mx, 8)
    end
    local sy = (my - rs.top) / math.max(rs.my - rs.top, 8)
    DDT.SetScale(rs.scale * ((sx + sy) / 2))

    win:ClearAnchors()
    if rs.side == "right" then
        rs.ox = rs.ox + (rs.left - win:GetLeft())
        rs.oy = rs.oy + (rs.top - win:GetTop())
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, rs.ox, rs.oy)
    else
        rs.ox = rs.ox + (rs.right - win:GetRight())
        rs.oy = rs.oy + (rs.top - win:GetTop())
        win:SetAnchor(TOPRIGHT, GuiRoot, TOPLEFT, rs.ox, rs.oy)
    end
end

---------------------------------------------------------------- reset
function DDT.Reset()
    me = { units = {}, start = GetGameTimeMilliseconds() }
    bossNames = {}
    cycleActive, lastTotalSent = false, -1
    Refresh()
end

---------------------------------------------------------------- export (copy box)
-- /ddexport opens a small window with the numbers as plain text, already selected.
-- Press Ctrl+C to copy it, then paste it anywhere (Discord, notes, ...).
local exportWin, exportBox

local function BuildExportText()
    local view, isBoss = View()
    local seconds = DpsSeconds(view)
    local myDps = view.total / seconds
    local partnerName = GetPartnerName()
    local haveData = partnerName and partner and partner.name == partnerName and partner.total ~= nil
    local partnerDps = haveData and (partner.total / partner.seconds) or 0
    local groupDps = myDps + partnerDps

    local lines = {
        string.format("Group DPS %s%s   Time %s", Num(groupDps), isBoss and " (boss)" or "",
            FormatTime(view.first and seconds or 0)),
        "",
        string.format("%s %s/%s", ShortName(GetDisplayName()), Num(myDps), Pct(myDps, groupDps)),
    }
    for _, e in ipairs(SortedList(view.abilities)) do
        lines[#lines + 1] = string.format("  %s %s", e.name, Num(e.dmg / seconds))
    end
    if haveData then
        lines[#lines + 1] = ""
        lines[#lines + 1] = string.format("%s %s/%s", ShortName(partnerName), Num(partnerDps), Pct(partnerDps, groupDps))
        for _, e in ipairs(PartnerList()) do
            lines[#lines + 1] = string.format("  %s %s", e.name, Num(e.dmg / partner.seconds))
        end
    end
    local targets = TargetLines()
    if #targets > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "Enemies hit (total damage):"
        for _, t in ipairs(targets) do lines[#lines + 1] = t end
    end
    return table.concat(lines, "\n")
end

local function BuildExportWindow()
    exportWin = WINDOW_MANAGER:CreateTopLevelWindow("IADPSTracker_Export")
    exportWin:SetDimensions(380, 430)
    exportWin:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    exportWin:SetMouseEnabled(true)
    exportWin:SetClampedToScreen(true)
    exportWin:SetHidden(true)

    local bg = WINDOW_MANAGER:CreateControl(nil, exportWin, CT_BACKDROP)
    bg:SetAnchorFill(exportWin)
    bg:SetCenterColor(0, 0, 0, 0.85)
    bg:SetEdgeColor(1, 1, 1, 0.4)
    bg:SetEdgeTexture("", 1, 1, 1)

    local hint = WINDOW_MANAGER:CreateControl(nil, exportWin, CT_LABEL)
    hint:SetFont("ZoFontGameBold")
    hint:SetText("Press Ctrl+C to copy.  /ddexport again to close.")
    hint:SetAnchor(TOPLEFT, exportWin, TOPLEFT, 10, 8)

    exportBox = WINDOW_MANAGER:CreateControl("IADPSTracker_ExportBox", exportWin, CT_EDITBOX)
    exportBox:SetDimensions(360, 380)
    exportBox:SetAnchor(TOPLEFT, exportWin, TOPLEFT, 10, 36)
    exportBox:SetFont("ZoFontGame")
    exportBox:SetMultiLine(true)
    exportBox:SetMaxInputChars(10000)
    exportBox:SetMouseEnabled(true)
    exportBox:SetHandler("OnEscape", function()
        exportBox:LoseFocus()
        exportWin:SetHidden(true)
    end)
end

local function ToggleExport()
    if not exportWin then BuildExportWindow() end
    if not exportWin:IsHidden() then
        exportBox:LoseFocus()
        exportWin:SetHidden(true)
        return
    end
    exportBox:SetText(BuildExportText())
    exportWin:SetHidden(false)
    -- wait a moment: the chat box that ran the command would otherwise take the focus back
    zo_callLater(function()
        exportBox:TakeFocus()
        exportBox:SelectAll()
    end, 150)
end

---------------------------------------------------------------- commands
-- /dd : show or hide the window by hand
SLASH_COMMANDS["/dd"] = function()
    SetActive(not active)
    Refresh()
end

-- /ddauto on|off : show the window automatically while an Infinite Archive run is going
SLASH_COMMANDS["/ddauto"] = function(arg)
    local sv = SV()
    if arg == "on" then sv.auto = true elseif arg == "off" then sv.auto = false else sv.auto = not sv.auto end
    d("[IA DPS] Automatic show/hide during runs: " .. (sv.auto and "ON" or "OFF"))
    DDT.UpdateVisibility()
end

-- /ddexport : open a box with the numbers as text you can copy with Ctrl+C
SLASH_COMMANDS["/ddexport"] = ToggleExport

-- /ddtargets : lists every enemy you hit in this battle and whether it counts as a boss
SLASH_COMMANDS["/ddtargets"] = function()
    local lines = TargetLines()
    d(string.format("[IA DPS] Enemies hit: %d. Boss ids known: %s", #lines, next(bossIds) and "yes" or "no (using names)"))
    for i = 1, math.min(#lines, 20) do d(lines[i]) end
end

-- /ddscope auto|boss|all : which damage to show. "boss" = only damage to bosses over the time you were hitting
-- them (like Combat Metrics' Boss DPS), "all" = every enemy, "auto" = boss damage once a boss has been hit.
-- You and your partner should use the same setting.
SLASH_COMMANDS["/ddscope"] = function(arg)
    local sv = SV()
    if arg == "auto" or arg == "boss" or arg == "all" then
        sv.scope = arg
    else
        sv.scope = (sv.scope == "auto") and "boss" or ((sv.scope == "boss") and "all" or "auto")
    end
    d("[IA DPS] Damage shown: " .. sv.scope)
    Refresh()
end

-- /ddtime damage|combat : what DPS is divided by (see DpsSeconds). Both of you should use the same setting.
SLASH_COMMANDS["/ddtime"] = function(arg)
    local sv = SV()
    if arg == "damage" or arg == "combat" then sv.timeBase = arg
    else sv.timeBase = (sv.timeBase == "damage") and "combat" or "damage" end
    d("[IA DPS] DPS time: " .. (sv.timeBase == "damage"
        and "first hit to last hit" or "time in combat (from entering combat)"))
    Refresh()
end

-- /ddreset : clear the numbers by hand
SLASH_COMMANDS["/ddreset"] = function()
    DDT.Reset()
    d("[IA DPS] Numbers reset.")
end

-- /ddrows 3-20 : how many abilities to list under each name
SLASH_COMMANDS["/ddrows"] = function(arg)
    local n = tonumber(arg)
    if not n then
        d("[IA DPS] Rows shown: " .. SV().rows .. ". Use /ddrows 3 to 20.")
        return
    end
    SV().rows = math.max(3, math.min(MAX_ROWS, math.floor(n)))
    Layout(layoutPartner)
    Refresh()
end

-- /ddfmt : switch between 123,456 and 123.5K
SLASH_COMMANDS["/ddfmt"] = function()
    local sv = SV()
    sv.short = not sv.short
    d("[IA DPS] Number format: " .. (sv.short and "short (123.5K)" or "full (123,456)"))
    Refresh()
end

-- /ddscale 0.5-2.0 : resize the window (you can also drag a bottom corner in cursor mode)
SLASH_COMMANDS["/ddscale"] = function(arg)
    local v = tonumber(arg)
    if not v then
        d(string.format("[IA DPS] Window scale is %.2f. Drag a bottom corner in cursor mode, use /ddscale 0.5 to 2.0, or Ctrl+mouse wheel over the window.", SV().scale or 1))
        return
    end
    DDT.SetScale(v)
end

-- /ddshare on|off, and a status line
SLASH_COMMANDS["/ddshare"] = function(arg)
    local sv = SV()
    if arg == "on" then sv.share = true elseif arg == "off" then sv.share = false end
    d(string.format("[IA DPS] Sharing: %s | LibGroupBroadcast: %s | partner: %s",
        (sv.share ~= false) and "ON" or "OFF",
        LibGroupBroadcast and (protocol and "ready" or "found but not set up") or "NOT installed",
        partner and partner.name or "none seen yet"))
end

---------------------------------------------------------------- start up
EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)

    BuildWindow()
    SetupBroadcast()

    -- Only listen for damage that comes from you, your pets or your companion, and only damage results.
    for _, sourceType in ipairs(SOURCE_TYPES) do
        for _, result in ipairs(DAMAGE_RESULTS) do
            local namespace = ADDON .. "Dmg" .. sourceType .. "_" .. result
            EVENT_MANAGER:RegisterForEvent(namespace, EVENT_COMBAT_EVENT, OnCombat)
            EVENT_MANAGER:AddFilterForEvent(namespace, EVENT_COMBAT_EVENT,
                REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, sourceType,
                REGISTER_FILTER_COMBAT_RESULT, result)
        end
    end

    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_PLAYER_COMBAT_STATE, OnCombatState)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_BOSSES_CHANGED, RefreshBosses)
    EVENT_MANAGER:RegisterForEvent(ADDON .. "Boss", EVENT_EFFECT_CHANGED, OnBossEffect)
    EVENT_MANAGER:AddFilterForEvent(ADDON .. "Boss", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")

    -- show / hide with the Infinite Archive run
    local function Later() zo_callLater(DDT.UpdateVisibility, 500) end
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_STARTED, function()
        DDT.Reset()
        Later()
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_INITIALIZED, Later)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_COMPLETED, Later)

    local announced = false
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_PLAYER_ACTIVATED, function()
        if not announced then
            announced = true
            d("[IA DPS] v0.12 loaded. Commands: /dd  /ddauto  /ddexport  /ddtargets  /ddscope  /ddtime  /ddreset  /ddrows  /ddfmt  /ddscale  /ddshare")
        end
        Later()
    end)

    EVENT_MANAGER:RegisterForUpdate(ADDON .. "UI", 500, Refresh)
    EVENT_MANAGER:RegisterForUpdate(ADDON .. "Share", 1500, ShareTick)
    EVENT_MANAGER:RegisterForUpdate(ADDON .. "Drag", 30, PollResize)
end)

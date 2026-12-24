-- Role boxes: the Enemy debuffs box and the Set timers box of Fury's role toolsets, drawn by this one
-- piece, and shown once however many toolsets have them on.

local L = LibFury

local RoleBox = { want = {}, claims = {} }
L.RoleBox = RoleBox
local BOX_ROLES = { "tank", "healer", "dps" }
local BOX_LFG = { tank = LFG_ROLE_TANK, healer = LFG_ROLE_HEAL, dps = LFG_ROLE_DPS }

function RoleBox.Claim(kind, role, fn)
    RoleBox.claims[kind] = RoleBox.claims[kind] or {}
    RoleBox.claims[kind][role] = fn
end

local function Wants(kind, role)
    local list = RoleBox.want[kind]
    local fn = list and list[role]
    return fn ~= nil and fn() == true
end

function RoleBox.Mine(kind, role)
    local claims = RoleBox.claims[kind]
    if claims then
        for _, key in ipairs(BOX_ROLES) do
            if claims[key] and claims[key]() == true then return key == role end
        end
    end
    local mine = IsUnitGrouped("player") and GetGroupMemberSelectedRole("player") or GetSelectedLFGRole()
    for _, key in ipairs(BOX_ROLES) do
        if BOX_LFG[key] == mine and Wants(kind, key) then return key == role end
    end
    for _, key in ipairs(BOX_ROLES) do
        if Wants(kind, key) then return key == role end
    end
    return true
end

local function Want(kind, cfg)
    RoleBox.want[kind] = RoleBox.want[kind] or {}
    RoleBox.want[kind][cfg.role] = function() return cfg.on() == true and cfg.when() == true end
end

local BOX_ROW_H, BOX_W, BOX_PAD, BOX_TICK = 20, 260, 6, 250

local function BoxRows(cfg, b, count, timeW)
    local rows = {}
    for i = 1, count do
        local row = {}
        row.name = cfg.label(cfg.name .. "Name" .. i, b.box, 15, cfg.T.TEXT)
        row.name:SetAnchor(TOPLEFT, b.box, TOPLEFT, BOX_PAD, BOX_PAD + (i - 1) * BOX_ROW_H)
        row.name:SetDimensions(BOX_W - BOX_PAD * 2 - timeW, BOX_ROW_H)
        row.name:SetMaxLineCount(1)
        row.time = cfg.label(cfg.name .. "Time" .. i, b.box, 15, cfg.T.TEXT, TEXT_ALIGN_RIGHT)
        row.time:SetAnchor(TOPRIGHT, b.box, TOPRIGHT, -BOX_PAD, BOX_PAD + (i - 1) * BOX_ROW_H)
        row.time:SetDimensions(timeW, BOX_ROW_H)
        rows[i] = row
    end
    b.win:SetWidth(BOX_W)
    return rows
end

local function HideRows(rows, from)
    for i = from, #rows do
        rows[i].name:SetHidden(true)
        rows[i].time:SetHidden(true)
    end
end

-- The Major and Minor debuffs the game names, by one ability id each (the name comes from the
-- game client, so it is in the player's language).
local DEBUFF_IDS = { 53881, 61742, 106754, 79717, 61725, 61723, 145977, 145975, 147643, 79069, 88606, 26220,
    79907, 79117, 140699 }
local debuffNames
function RoleBox.DebuffNames()
    if not debuffNames then
        debuffNames = {}
        for _, id in ipairs(DEBUFF_IDS) do
            local name = zo_strformat(SI_ABILITY_NAME, GetAbilityName(id))
            if name ~= "" then debuffNames[name] = true end
        end
    end
    return debuffNames
end

function RoleBox.Debuffs(cfg)
    local MAX, LOW = 16, 3
    local b, rows
    local looping = false
    Want("debuffs", cfg)

    local function Read(tag, own, now)
        local list, seen = {}, {}
        local known = RoleBox.DebuffNames()
        for _, e in ipairs(L.Fight.Buffs(tag)) do
            if e.effectType == BUFF_EFFECT_TYPE_DEBUFF and (known[e.name] or e.byMe) then
                local entry = seen[e.name]
                local left = e.ending - now
                if not entry then
                    entry = { name = e.name, left = left, mine = e.byMe }
                    seen[e.name] = entry
                    list[#list + 1] = entry
                end
                if e.byMe then entry.mine = true end
                if left > entry.left then entry.left = left end
            end
        end
        for name in pairs(own) do
            if not seen[name] then list[#list + 1] = { name = name, gone = true } end
        end
        table.sort(list, function(a, c) return a.name < c.name end)
        return list
    end

    local function Update()
        local T = cfg.T
        local now = GetFrameTimeSeconds()
        local moving = cfg.moving()
        -- A box that cannot show does no reading at all.
        local may = cfg.when() and RoleBox.Mine("debuffs", cfg.role)
        if not may and not moving then
            b.Show(false)
            return
        end
        local enemies = {}
        if DoesUnitExist("boss1") and not IsUnitDead("boss1") then
            enemies[#enemies + 1] = { "boss1", SI_LIBFURY_BOX_BOSS }
        end
        if DoesUnitExist("reticleover") and IsUnitAttackable("reticleover") and not IsUnitDead("reticleover")
            and not (enemies[1] and AreUnitsEqual("reticleover", "boss1")) then
            enemies[#enemies + 1] = { "reticleover", SI_LIBFURY_BOX_TARGET }
        end
        local show = #enemies > 0 and may
        if not show and not moving then
            b.Show(false)
            return
        end
        local own = cfg.own and cfg.own() or {}
        local n = 0
        local function Line(text, time, color, timeColor)
            if n >= MAX then return end
            n = n + 1
            rows[n].name:SetText(text)
            T.Paint(rows[n].name, color)
            rows[n].time:SetText(time or "")
            T.Paint(rows[n].time, timeColor or color)
            rows[n].name:SetHidden(false)
            rows[n].time:SetHidden(false)
        end
        for _, enemy in ipairs(enemies) do
            Line(string.format(GetString(enemy[2]), zo_strformat(SI_UNIT_NAME, GetUnitName(enemy[1]))), nil, T.BLUE)
            local list = Read(enemy[1], own, now)
            if #list == 0 then Line(GetString(SI_LIBFURY_BOX_NO_DEBUFFS), nil, T.SUB) end
            for _, entry in ipairs(list) do
                if entry.gone then
                    Line(entry.name, "x", T.BAD)
                else
                    local color = entry.mine and T.GOOD or T.TEXT
                    local time = (entry.left > 0 and entry.left < 100) and string.format("%ds", math.floor(entry.left)) or "+"
                    Line(entry.name, time, color, (entry.left > 0 and entry.left < LOW) and T.GOLD or color)
                end
            end
        end
        if n == 0 and moving then Line(GetString(SI_LIBFURY_BOX_DEBUFFS), nil, T.SUB) end
        HideRows(rows, n + 1)
        b.win:SetHeight(BOX_PAD * 2 + math.max(n, 1) * BOX_ROW_H)
        b.Show(show == true)
    end

    return function()
        local want = cfg.on() == true
        if want and not b then
            b = cfg.makeBox(cfg.name)
            rows = BoxRows(cfg, b, MAX, 44)
        end
        if b then b.Place() end
        if want and not looping then
            looping = true
            EVENT_MANAGER:RegisterForUpdate(cfg.name, BOX_TICK, Update)
        elseif not want and looping then
            looping = false
            EVENT_MANAGER:UnregisterForUpdate(cfg.name)
        end
        if b then
            if want then Update() else b.Show(false) end
        end
    end
end

-- Your worn sets whose bonus has a cooldown, when the addon has no reading of its own: the
-- "once every N seconds" of English set text; on other clients any bonus that names seconds
-- is listed without a cooldown.
local BOX_SLOTS = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
    EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF,
}
local BOX_FRONT = { [EQUIP_SLOT_MAIN_HAND] = true, [EQUIP_SLOT_OFF_HAND] = true }
local BOX_BACK = { [EQUIP_SLOT_BACKUP_MAIN] = true, [EQUIP_SLOT_BACKUP_OFF] = true }

-- The set of a worn piece, a perfected set counted as its plain one: key, name, number of bonuses.
local function BoxSetOf(link)
    local hasSet, setName, numBonuses, _, _, setId = GetItemLinkSetInfo(link, true)
    if not hasSet then return end
    local base = GetItemSetUnperfectedSetId(setId)
    if base > 0 then return base, GetItemSetName(base), numBonuses end
    return setId, setName, numBonuses
end

local function BoxNamesSeconds(low, word)
    for piece in string.gmatch(word, "[^,]+") do
        if string.find(low, "%d%s*" .. piece) then return true end
    end
    return false
end

-- True, and the cooldown where the text gives one, when a bonus you wear enough pieces for runs on a timer.
local function BoxTimer(f, english, word)
    local all = f.body + math.max(f.front, f.back)
    for index = 1, f.bonuses do
        local need, text = GetItemLinkSetBonusInfo(f.link, true, index)
        if text and all >= need then
            local low = zo_strlower((string.gsub(string.gsub(text, "|c%x%x%x%x%x%x", ""), "|r", "")))
            local cd = english and tonumber(string.match(low, "once every (%d+%.?%d*) second")) or nil
            if cd or (not english and BoxNamesSeconds(low, word)) then return true, cd end
        end
    end
end

function RoleBox.WornTimedSets()
    local english = L.LANG == "en"
    local found, order, list = {}, {}, {}
    for _, slot in ipairs(BOX_SLOTS) do
        local link = GetItemLink(BAG_WORN, slot)
        local key, name, numBonuses
        if link ~= "" then key, name, numBonuses = BoxSetOf(link) end
        local f = key and found[key]
        if key and not f then
            f = { link = link, bonuses = numBonuses, name = zo_strformat("<<1>>", name), body = 0, front = 0, back = 0 }
            found[key] = f
            order[#order + 1] = f
        end
        if f then
            local weight = GetItemLinkEquipType(link) == EQUIP_TYPE_TWO_HAND and 2 or 1
            local part = BOX_FRONT[slot] and "front" or BOX_BACK[slot] and "back" or "body"
            f[part] = f[part] + weight
        end
    end
    local word = GetString(SI_LIBFURY_BOX_MATCH_SECONDS)
    for _, f in ipairs(order) do
        local timed, cd = BoxTimer(f, english, word)
        if timed then
            f.timed = true
            list[#list + 1] = { name = f.name, cd = cd }
        end
    end
    return list
end

function RoleBox.Sets(cfg)
    local MAX = 8
    local b, rows
    local looping = false
    local worn, dirty = {}, true
    local byName, rawNames, fired = {}, {}, {}
    Want("sets", cfg)

    local function Scan()
        worn, byName, rawNames = {}, {}, {}
        for _, set in ipairs(cfg.sets and cfg.sets() or RoleBox.WornTimedSets()) do
            worn[#worn + 1] = set
            byName[set.name] = set
        end
    end

    local function Seen(raw)
        if not raw or raw == "" then return end
        local name = rawNames[raw]
        if name == nil then
            name = zo_strformat("<<1>>", raw)
            if not byName[name] then name = false end
            rawNames[raw] = name
        end
        if name then fired[name] = GetFrameTimeSeconds() end
    end

    local function SetLine(set, at, now, T)
        if set.cd and at then
            local left = at + set.cd - now
            if left <= 0 then return GetString(SI_LIBFURY_BOX_SET_READY), T.GOOD end
            return string.format(GetString(SI_LIBFURY_BOX_SET_IN), math.ceil(left)), T.SUB
        elseif at then
            return string.format(GetString(SI_LIBFURY_BOX_SET_AGO), math.floor(now - at)), T.TEXT
        end
        return GetString(SI_LIBFURY_BOX_SET_NOT_SEEN), T.SUB
    end

    local function Update()
        local T = cfg.T
        if dirty then
            dirty = false
            Scan()
        end
        local now = GetFrameTimeSeconds()
        local moving = cfg.moving()
        -- A box that cannot show writes no rows.
        local show = #worn > 0 and cfg.when() and RoleBox.Mine("sets", cfg.role)
        if not show and not moving then
            b.Show(false)
            return
        end
        local n = 0
        for _, set in ipairs(worn) do
            if n < MAX then
                n = n + 1
                local text, color = SetLine(set, fired[set.name], now, T)
                rows[n].name:SetText(set.name)
                rows[n].time:SetText(text)
                T.Paint(rows[n].name, T.TEXT)
                T.Paint(rows[n].time, color)
                rows[n].name:SetHidden(false)
                rows[n].time:SetHidden(false)
            end
        end
        if n == 0 and moving then
            n = 1
            rows[1].name:SetText(GetString(SI_LIBFURY_BOX_SETS))
            rows[1].time:SetText("")
            T.Paint(rows[1].name, T.SUB)
            rows[1].name:SetHidden(false)
            rows[1].time:SetHidden(false)
        end
        HideRows(rows, n + 1)
        b.win:SetHeight(BOX_PAD * 2 + math.max(n, 1) * BOX_ROW_H)
        b.Show(show)
    end

    -- Through the shared fight reader (one game event for every Fury addon that reads it).
    local FEEDS = {
        -- A used weapon charge and armour wear also come as a worn-slot update. They change no set, so
        -- they no longer start a new scan.
        worn = function(_, _, _, _, reason)
            if reason ~= INVENTORY_UPDATE_REASON_ITEM_CHARGE and reason ~= INVENTORY_UPDATE_REASON_DURABILITY_CHANGE then
                dirty = true
            end
        end,
        bars = function() dirty = true end,
        playerHit = function(_, _, abilityName) Seen(abilityName) end,
        playerEffect = function(changeType, _, effectName, _, _, _, _, _, _, _, _, _, _, _, _, sourceType)
            if changeType == EFFECT_RESULT_GAINED and sourceType == COMBAT_UNIT_TYPE_PLAYER then
                Seen(effectName)
            end
        end,
    }

    return function()
        local want = cfg.on() == true
        if want and not b then
            b = cfg.makeBox(cfg.name)
            rows = BoxRows(cfg, b, MAX, 70)
        end
        if b then b.Place() end
        if want and not looping then
            looping = true
            dirty = true
            EVENT_MANAGER:RegisterForUpdate(cfg.name, BOX_TICK, Update)
            for feed, fn in pairs(FEEDS) do L.Fight.On(cfg.name, feed, fn) end
        elseif not want and looping then
            looping = false
            EVENT_MANAGER:UnregisterForUpdate(cfg.name)
            for feed in pairs(FEEDS) do L.Fight.Off(cfg.name, feed) end
        end
        if b then
            if want then Update() else b.Show(false) end
        end
    end
end

-- The pieces a role toolset's own boxes and windows are made of. T is the addon's theme; Saved()
-- returns its saved table.
function RoleBox.Label(T, name, parent, size, color, align)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(T.Font("$(ANTIQUE_FONT)|" .. (size or 16) .. "|soft-shadow-thin"))
    label:SetColor((color or T.TEXT):UnpackRGBA())
    label:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    return label
end

-- The corner you drag to size a box while it is being moved. o: low, high and step of the size,
-- get() and set(size); topLeft = true when the box keeps its top left corner (else its middle).
-- The caller shows it while moving (grip:SetHidden).
function RoleBox.SizeGrip(T, win, o)
    local name = win:GetName() .. "FurySizeGrip"
    local grip = WINDOW_MANAGER:CreateControl(name, win, CT_CONTROL)
    grip:SetDimensions(16, 16)
    grip:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, 0, 0)
    grip:SetDrawLayer(DL_OVERLAY)
    grip:SetMouseEnabled(true)
    grip:SetHidden(true)
    T.Rect(name .. "Fill", grip, T.VIOLET, DL_OVERLAY, 5):SetAnchorFill(grip)
    T.Tip(grip, GetString(SI_LIBFURY_SIZE_GRIP_TIP))
    local drag   -- while dragging: the fixed point, the size at the start and the mouse's way from the point

    local function Away(x, y)
        local mx, my = GetUIMousePosition()
        return (mx - x) + (my - y)
    end
    local function Follow()
        local size = drag.size * Away(drag.x, drag.y) / drag.away
        size = zo_clamp(zo_round(size / o.step) * o.step, o.low, o.high)
        if size ~= o.get() then o.set(size) end
    end
    local function Stop()
        if not drag then return end
        drag = nil
        EVENT_MANAGER:UnregisterForUpdate(name)
        WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE)
    end

    grip:SetHandler("OnMouseDown", function(_, button)
        if button ~= MOUSE_BUTTON_INDEX_LEFT then return end
        local x, y = win:GetCenter()
        if o.topLeft then x, y = win:GetLeft(), win:GetTop() end
        drag = { x = x, y = y, size = o.get(), away = zo_max(Away(x, y), 10) }
        EVENT_MANAGER:RegisterForUpdate(name, 0, Follow)
    end)
    grip:SetHandler("OnMouseUp", Stop)
    grip:SetHandler("OnEffectivelyHidden", Stop)
    grip:SetHandler("OnMouseEnter", function() WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_RESIZE_NWSE) end, "FuryGrip")
    grip:SetHandler("OnMouseExit", function()
        if not drag then WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE) end
    end, "FuryGrip")
    return grip
end

-- A box on the HUD that remembers its place and size: b.Place(), b.Show(shown).
function RoleBox.Frame(T, name, Saved, xKey, yKey, scaleKey)
    local b = {}
    local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
    win:SetClampedToScreen(true)
    win:SetDimensions(200, 40)
    win:SetHandler("OnMoveStop", function(self)
        local x, y = self:GetCenter()
        local cx, cy = GuiRoot:GetCenter()
        local sv = Saved()
        sv[xKey], sv[yKey] = zo_round(x - cx), zo_round(y - cy)
    end)
    local box = WINDOW_MANAGER:CreateControl(name .. "Box", win, CT_CONTROL)
    box:SetAnchorFill(win)
    b.win, b.box = win, box
    b.hud = T.Hud(name, box)
    local fragment = ZO_HUDFadeSceneFragment:New(win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    function b.Place()
        local sv = Saved()
        win:SetScale((sv[scaleKey] or 100) / 100)
        win:ClearAnchors()
        win:SetAnchor(CENTER, GuiRoot, CENTER, sv[xKey], sv[yKey])
    end
    local grip = RoleBox.SizeGrip(T, win, { low = 50, high = 150, step = 5,
        get = function() return Saved()[scaleKey] or 100 end,
        set = function(size)
            Saved()[scaleKey] = size
            b.Place()
        end })
    function b.Show(shown)
        local moving = Saved().moving == true
        grip:SetHidden(not moving)
        win:SetMouseEnabled(moving)
        win:SetMovable(moving)
        b.hud.Set(true, moving)
        box:SetHidden(not (shown or moving))
    end
    b.Place()
    return b
end

-- A Fury window with a title and a close button; Esc closes it. With `scroll`, win.child is a
-- scrolling body that ends `scroll` above the bottom.
function RoleBox.Window(T, name, w, h, title, scroll)
    local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
    win:SetDimensions(w, h)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    local bg = WINDOW_MANAGER:CreateControl(name .. "Bg", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    local label = RoleBox.Label(T, name .. "Title", win, 26, T.TEXT)
    label:SetFont(T.Font(T.FONT_TITLE))
    label:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 14)
    label:SetText(title)
    local close = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Close", win, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -12, 12)
    close:SetHandler("OnClicked", function() SCENE_MANAGER:HideTopLevel(win) end)
    T.Window(win)
    SCENE_MANAGER:RegisterTopLevel(win, false)
    if scroll then
        local body = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Body", win, "ZO_ScrollContainer")
        body:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 62)
        body:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -(scroll or 20))
        win.child = body:GetNamedChild("ScrollChild")
        win.lineWidth = w - 64
        win.lineCount = 0
    end
    return win
end

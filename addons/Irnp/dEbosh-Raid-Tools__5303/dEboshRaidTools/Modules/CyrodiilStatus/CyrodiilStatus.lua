local L = RaidTools.L
-- Inspired by RdK Group Tool by Sordrak (@s0rdrak).
-- Cyrodiil Status module for .Ebosh Raid Tools
local ZO_SavedVars = RaidTools.SavedVars
local LibAddonMenu2 = LibAddonMenu2 and RaidTools.LAM("RTCyrodiil")
local EVENT_MANAGER = RaidTools.Events("RTCyrodiil", "RTCyrodiil")

local NAME = "RTCyrodiil"
local CS = RaidTools.Cyro
local CTX = BGQUERY_LOCAL
local AD, EP, DC = ALLIANCE_ALDMERI_DOMINION, ALLIANCE_EBONHEART_PACT, ALLIANCE_DAGGERFALL_COVENANT

local function rgb(r, g, b) return { r = r, g = g, b = b } end

local defaults = {
    x = 40, y = 220, locked = false, growUp = false, onMap = false, hideInCombat = false,
    scale = 100, alpha = 100, rowHeight = 28, spacing = 2, maxRows = 12,
    nameWidth = 170, flagWidth = 46, font = "BOLD_FONT", fontSize = 17, outline = "soft-shadow-thick",
    lang = "client", short = false,
    bgAlpha = 0, edgeAlpha = 0, tintAlpha = 25,
    header = true, title = "СИРОДИЛ", score = true,
    icon = true, flags = true, sieges = true, timer = true, stripe = true,
    show = { keep = true, outpost = true, resource = true, town = true, temple = true, bridge = false },
    filter = "active", owner = "all", sort = "priority", linger = 45,
    anim = true, animSpeed = 100, slide = true, pulse = true, pulseStrength = 45, flash = true,
    colors = {
        ad = rgb(0.98, 0.83, 0.26), ep = rgb(0.91, 0.30, 0.26), dc = rgb(0.36, 0.60, 0.96),
        none = rgb(0.65, 0.65, 0.65), text = rgb(0.95, 0.93, 0.86), time = rgb(1, 1, 1),
        captured = rgb(0.45, 0.95, 0.55), attack = rgb(1.0, 0.45, 0.15),
    },
    allianceNames = true,
}

local sv, window, rowsParent, pool, fragment
local preview, inCyro, polling = false, false, false
local rows = {}          -- keepId -> row control
local flagIds = {}       -- keepId -> { objectiveId, ... }
local fills = {}         -- keepId -> { objectiveId -> { part, alliance } }
local attackedAt, changedAt, parents = {}, {}, {}
local FLIP_SECONDS = 20  -- от захвата всех флагов до смены цвета крепости
-- keepId -> false (флаги не все взяты) или { alliance, time } с момента взятия последнего
local flips = {}
local dirty = true

local function now() return GetGameTimeMilliseconds() end

local function color(alliance)
    local c = sv.colors
    local v = alliance == AD and c.ad or alliance == EP and c.ep or alliance == DC and c.dc or c.none
    return v.r, v.g, v.b
end

local function hex(alliance)
    local r, g, b = color(alliance)
    return string.format("%02x%02x%02x", zo_round(r * 255), zo_round(g * 255), zo_round(b * 255))
end

local function font(size)
    return string.format("$(%s)|%d|%s", sv.font, size, sv.outline)
end

local KIND = {
    [KEEPTYPE_KEEP] = "keep", [KEEPTYPE_OUTPOST] = "outpost", [KEEPTYPE_RESOURCE] = "resource",
    [KEEPTYPE_TOWN] = "town", [KEEPTYPE_ARTIFACT_KEEP] = "temple",
    [KEEPTYPE_BRIDGE] = "bridge", [KEEPTYPE_MILEGATE] = "bridge",
}
local KIND_ORDER = { keep = 1, outpost = 2, town = 3, temple = 4, resource = 5, bridge = 6 }

local RESOURCE = {
    [RESOURCETYPE_FOOD] = { "Farm", "farm" },
    [RESOURCETYPE_ORE] = { "Mine", "mine" },
    [RESOURCETYPE_WOOD] = { "Lumber Mill", "lumbermill" },
}

---------------------------------------------------------------- names
local function nearestKeep(id)
    if parents[id] then return parents[id] end
    local _, x, y = GetKeepPinInfo(id, CTX)
    if not x or (x == 0 and y == 0) then return nil end
    local best, bestDist
    for keepId in pairs(CS.EN) do
        if keepId <= 20 then
            local _, kx, ky = GetKeepPinInfo(keepId, CTX)
            if kx and not (kx == 0 and ky == 0) then
                local dist = (kx - x) ^ 2 + (ky - y) ^ 2
                if not bestDist or dist < bestDist then best, bestDist = keepId, dist end
            end
        end
    end
    parents[id] = best
    return best
end

local function shorten(name)
    if not sv.short then return name end
    return (name:gsub("^Fort ", ""):gsub("^Castle ", ""):gsub(" Keep", ""):gsub(" Outpost", "")
        :gsub("^Temple of ", ""))
end

local function keepName(id, kind)
    local client = zo_strformat("<<1>>", GetKeepName(id))
    if sv.lang ~= "en" or GetCVar("language.2") == "en" then return client end
    if CS.EN[id] then return shorten(CS.EN[id]) end
    if kind == "resource" then
        local parent = CS.PARENT[id] or nearestKeep(id)
        local res = RESOURCE[GetKeepResourceType(id)]
        if parent and res then return shorten(CS.EN[parent]) .. " " .. res[1] end
    elseif kind == "bridge" then
        local parent = nearestKeep(id)
        local word = GetKeepType(id) == KEEPTYPE_BRIDGE and "Bridge" or "Milegate"
        return parent and (word .. " · " .. shorten(CS.EN[parent])) or word
    end
    local lower = zo_strlower(client)
    for _, entry in ipairs(CS.MATCH[kind] or {}) do
        for i = 2, #entry do
            if lower:find(entry[i], 1, true) or client:find(entry[i], 1, true) then return shorten(entry[1]) end
        end
    end
    return client
end

local function iconFor(id, kind)
    if kind == "keep" then return "/esoui/art/mappins/ava_largekeep_neutral.dds" end
    if kind == "outpost" then return "/esoui/art/mappins/ava_outpost_neutral.dds" end
    if kind == "town" then return "/esoui/art/mappins/ava_town_neutral.dds" end
    if kind == "temple" then return "/esoui/art/icons/mapkey/mapkey_temple.dds" end
    if kind == "resource" then
        local res = RESOURCE[GetKeepResourceType(id)]
        return "/esoui/art/compass/ava_" .. (res and res[2] or "farm") .. "_neutral.dds"
    end
    local gate = GetKeepType(id) == KEEPTYPE_BRIDGE and "bridge" or "milegate"
    local state = IsKeepPassable(id, CTX) and "passable" or "not_passable"
    return "/esoui/art/mappins/ava_" .. gate .. "_" .. state .. ".dds"
end

---------------------------------------------------------------- data
local function scanFlags()
    flagIds = {}
    for i = 1, GetNumObjectives() do
        local keepId, objectiveId, ctx = GetObjectiveIdsForIndex(i)
        if ctx == CTX and GetObjectiveType(keepId, objectiveId, ctx) == OBJECTIVE_CAPTURE_AREA then
            flagIds[keepId] = flagIds[keepId] or {}
            table.insert(flagIds[keepId], objectiveId)
        end
    end
    for _, list in pairs(flagIds) do table.sort(list) end
end

local function readFlags(id)
    local out = {}
    for i, objectiveId in ipairs(flagIds[id] or {}) do
        if i > 3 then break end
        local seen = fills[id] and fills[id][objectiveId]
        out[i] = {
            alliance = seen and seen.alliance or GetCaptureAreaObjectiveOwner(id, objectiveId, CTX),
            part = seen and seen.part or 1,
        }
    end
    return out
end

-- флаг отбит или сбит у хозяина крепости
local function contested(id, owner)
    for _, objectiveId in ipairs(flagIds[id] or {}) do
        if GetCaptureAreaObjectiveOwner(id, objectiveId, CTX) ~= owner then return true end
    end
    return false
end

-- Игра не отдаёт этот таймер, поэтому считаем сами с момента, когда увидели,
-- что все флаги у одного атакующего. Если застали уже взятыми, отсчёта нет.
local function flipLeft(id, owner, t)
    local list = flagIds[id]
    if not list or #list < 2 then return end
    local attacker
    for _, objectiveId in ipairs(list) do
        local a = GetCaptureAreaObjectiveOwner(id, objectiveId, CTX)
        if a == owner or a == ALLIANCE_NONE or (attacker and a ~= attacker) then
            flips[id] = false
            return
        end
        attacker = a
    end
    local flip = flips[id]
    if flip == nil then return end
    if not flip or flip.alliance ~= attacker then
        flip = { alliance = attacker, time = t }
        flips[id] = flip
    end
    local left = FLIP_SECONDS - (t - flip.time) / 1000
    if left > 0 then return math.ceil(left) end
end

local function demoList()
    local t = now()
    local function item(id, kind, name, owner, attacked, ad, ep, dc, age, captured, flags)
        local real = ({ [-1] = 9, [-2] = 6, [-3] = 132 })[id]
        local client = sv.lang == "client" and real and zo_strformat("<<1>>", GetKeepName(real)) or ""
        return { id = id, kind = kind, name = client ~= "" and client or shorten(name), owner = owner, attacked = attacked,
            sieges = { ad, ep, dc }, seconds = age + math.floor(t / 1000) % 60, captured = captured,
            flags = flags, icon = "/esoui/art/mappins/ava_" .. (kind == "keep" and "largekeep"
                or kind == "town" and "town" or "outpost") .. "_neutral.dds" }
    end
    local wave = (math.sin(t / 1400) + 1) / 2
    return {
        item(-1, "keep", "Chalman Keep", EP, true, 4, 6, 0, 75, false,
            { { alliance = EP, part = wave }, { alliance = AD, part = 1 - wave } }),
        item(-2, "keep", "Fort Ash", DC, true, 0, 3, 2, 20, false,
            { { alliance = DC, part = 1 }, { alliance = DC, part = 0.6 } }),
        item(-3, "outpost", "Nikel Outpost", AD, false, 0, 0, 0, 5, true,
            { { alliance = AD, part = 1 }, { alliance = AD, part = 1 } }),
        item(-4, "town", "Bruma", DC, true, 0, 0, 0, 12, false,
            { { alliance = DC, part = 1 }, { alliance = EP, part = wave }, { alliance = AD, part = 0.3 } }),
    }
end

local function collect()
    if preview then return demoList(), { [AD] = 6, [EP] = 7, [DC] = 5 } end
    local list, score, seen = {}, { [AD] = 0, [EP] = 0, [DC] = 0 }, {}
    local t, mine = now(), GetUnitAlliance("player")
    for i = 1, GetNumKeeps() do
        local id, ctx = GetKeepKeysByIndex(i)
        local kind = IsLocalBattlegroundContext(ctx) and not seen[id] and KIND[GetKeepType(id)]
        if kind then
            seen[id] = true
            local owner = GetKeepAlliance(id, CTX)
            if kind == "keep" and score[owner] then score[owner] = score[owner] + 1 end
            local attacked = GetKeepUnderAttack(id, CTX)
            local flipping = contested(id, owner)
            attackedAt[id] = (attacked or flipping) and (attackedAt[id] or t) or nil
            local sieges = { GetNumSieges(id, CTX, AD), GetNumSieges(id, CTX, EP), GetNumSieges(id, CTX, DC) }
            local siegeTotal = sieges[1] + sieges[2] + sieges[3]
            local captured = changedAt[id] ~= nil and t - changedAt[id] < sv.linger * 1000
            local closed = kind == "bridge" and not IsKeepPassable(id, CTX)
            local active = attacked or flipping or siegeTotal > 0 or captured or closed
            local ownerOk = sv.owner == "all" or (sv.owner == "own") == (owner == mine)
            if sv.show[kind] and ownerOk and (sv.filter == "all" or active) then
                local since = attackedAt[id] or captured and changedAt[id]
                local left = (kind == "keep" or kind == "outpost") and flipLeft(id, owner, t) or nil
                table.insert(list, {
                    id = id, kind = kind, name = keepName(id, kind), owner = owner,
                    attacked = attacked, captured = captured and not attacked,
                    sieges = sieges, siegeTotal = siegeTotal,
                    seconds = since and math.floor((t - since) / 1000), left = left,
                    flags = readFlags(id), icon = iconFor(id, kind),
                })
            end
        end
    end
    return list, score
end

local function order(a, b)
    if sv.sort == "priority" then
        local function rank(x) return x.attacked and 1 or x.captured and 2 or (x.siegeTotal or 0) > 0 and 3 or 4 end
        if rank(a) ~= rank(b) then return rank(a) < rank(b) end
    elseif sv.sort == "alliance" and a.owner ~= b.owner then
        return a.owner < b.owner
    end
    if sv.sort ~= "name" and a.kind ~= b.kind then return KIND_ORDER[a.kind] < KIND_ORDER[b.kind] end
    if a.name ~= b.name then return a.name < b.name end
    return a.id < b.id
end

---------------------------------------------------------------- rows
local function child(control, name) return control:GetNamedChild(name) end

local function place(control, parent, x, width, height, shown)
    control:SetHidden(not shown)
    if not shown then return x end
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, 0)
    control:SetDimensions(width, height)
    return x + width
end

local function rowWidth()
    local h, f = sv.rowHeight, sv.fontSize
    local w = 8
    if sv.icon then w = w + h + 2 end
    w = w + sv.nameWidth
    if sv.flags then w = w + sv.flagWidth + 6 end
    if sv.sieges then w = w + 3 * (f + 6) end
    if sv.timer then w = w + f * 3 + 4 end
    return w + 6
end

local function layout(row)
    local h, f = sv.rowHeight, sv.fontSize
    row:SetDimensions(rowWidth(), h)
    local x = 8
    local icon, burst = child(row, "Icon"), child(row, "Burst")
    icon:SetHidden(not sv.icon)
    burst:SetHidden(not sv.icon)
    if sv.icon then
        icon:ClearAnchors()
        icon:SetAnchor(CENTER, row, LEFT, x + h / 2, 0)
        icon:SetDimensions(h + 2, h + 2)
        burst:ClearAnchors()
        burst:SetAnchor(CENTER, icon, CENTER)
        burst:SetDimensions(h + 8, h + 8)
        x = x + h + 2
    end
    local name = child(row, "Name")
    name:SetFont(font(f))
    x = place(name, row, x, sv.nameWidth, h, true)
    local flags = child(row, "Flags")
    x = place(flags, row, x, sv.flagWidth, h, sv.flags)
    if sv.flags then x = x + 6 end
    for _, a in ipairs({ "AD", "EP", "DC" }) do
        local label = child(row, a)
        label:SetFont(font(f))
        x = place(label, row, x, f + 6, h, sv.sieges)
    end
    local time = child(row, "Time")
    time:SetFont(font(f - 1))
    place(time, row, x, f * 3 + 4, h, sv.timer)
    child(row, "Stripe"):SetHidden(not sv.stripe)
end

local function setFlags(row, flags)
    local holder = child(row, "Flags")
    local count = #flags
    local gap = 2
    local barH = count > 0 and zo_min(8, zo_floor((sv.rowHeight - 6 - gap * (count - 1)) / count)) or 0
    local top = (sv.rowHeight - (barH * count + gap * (count - 1))) / 2
    for i = 1, 3 do
        local bar, flag = child(holder, tostring(i)), flags[i]
        bar:SetHidden(not flag)
        if flag then
            bar:ClearAnchors()
            bar:SetAnchor(TOPLEFT, holder, TOPLEFT, 0, top + (i - 1) * (barH + gap))
            bar:SetDimensions(sv.flagWidth, barH)
            child(bar, "Track"):SetColor(0, 0, 0, 0.6)
            local fill = child(bar, "Fill")
            fill:SetColor(color(flag.alliance))
            fill:SetHeight(zo_max(1, barH - 2))
            row.target[i] = zo_clamp(flag.part, 0, 1)
            row.current[i] = row.current[i] or row.target[i]
        end
    end
end

local function update(row, data)
    local r, g, b = color(data.owner)
    local tint = sv.tintAlpha / 100
    child(row, "Tint"):SetGradientColors(ORIENTATION_HORIZONTAL, r, g, b, tint, r, g, b, 0)
    child(row, "Stripe"):SetColor(r, g, b, 1)
    local a = sv.colors.attack
    child(row, "Glow"):SetGradientColors(ORIENTATION_HORIZONTAL, a.r, a.g, a.b, sv.pulseStrength / 250,
        a.r, a.g, a.b, 0)
    child(row, "Burst"):SetColor(a.r, a.g, a.b, 1)
    local icon = child(row, "Icon")
    icon:SetTexture(data.icon)
    icon:SetColor(r, g, b, 1)

    local name = child(row, "Name")
    name:SetText(data.name)
    if sv.allianceNames then name:SetColor(r, g, b, 1)
    else name:SetColor(sv.colors.text.r, sv.colors.text.g, sv.colors.text.b, 1) end

    setFlags(row, data.flags)
    for i, key in ipairs({ "AD", "EP", "DC" }) do
        local label = child(row, key)
        label:SetText(data.sieges[i] > 0 and data.sieges[i] or "")
        label:SetColor(color(({ AD, EP, DC })[i]))
    end
    local time = child(row, "Time")
    time:SetText(data.seconds and string.format("%d:%02d", zo_floor(data.seconds / 60), data.seconds % 60) or "")
    local c = data.captured and sv.colors.captured or sv.colors.time
    if data.left then -- обратный отсчёт вместо времени с начала атаки
        time:SetText(string.format(L("%dс"), data.left))
        c = sv.colors.attack
    end
    time:SetColor(c.r, c.g, c.b, 1)

    -- attack pulse
    local glow, burst = child(row, "Glow"), child(row, "Burst")
    local pulsing = data.attacked and sv.anim and sv.pulse
    if pulsing then
        if not row.glowAnim:IsPlaying() then row.glowAnim:PlayFromStart() end
    else
        row.glowAnim:Stop()
        glow:SetAlpha(data.attacked and 0.8 or 0)
    end
    burst:SetAlpha(data.attacked and 0.3 or 0)

    -- owner change flash
    if row.owner and row.owner ~= data.owner and sv.anim and sv.flash then
        child(row, "Flash"):SetColor(r, g, b, 1)
        row.flashAnim:PlayFromStart()
    end
    row.owner = data.owner
end

local function acquire()
    local row = pool:AcquireObject()
    if not row.glowAnim then
        row.glowAnim = ANIMATION_MANAGER:CreateTimelineFromVirtual("dEboshRaidTools_CyrodiilPulse", child(row, "Glow"))
        row.flashAnim = ANIMATION_MANAGER:CreateTimelineFromVirtual("dEboshRaidTools_CyrodiilFlash", child(row, "Flash"))
    end
    return row
end

local function release(row)
    row.glowAnim:Stop()
    row.flashAnim:Stop()
    child(row, "Flash"):SetAlpha(0)
    row.owner, row.y, row.leaving = nil, nil, nil
    pool:ReleaseObject(row.poolKey)
end

-- per-frame: gliding, fading and flag filling
local lastFrame = 0
local function move(k)
    for id, row in pairs(rows) do
        row.alpha = row.alpha + ((row.leaving and 0 or 1) - row.alpha) * k
        row.y = row.y + (row.targetY - row.y) * k
        row.dx = row.dx * (1 - k)
        row:SetAlpha(row.alpha)
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, rowsParent, TOPLEFT, row.dx, row.y)
        local holder = child(row, "Flags")
        for i, target in pairs(row.target) do
            row.current[i] = row.current[i] + (target - row.current[i]) * k
            local fill = child(child(holder, tostring(i)), "Fill")
            fill:SetWidth((sv.flagWidth - 2) * row.current[i])
            fill:SetHidden(row.current[i] < 0.01)
        end
        if row.leaving and row.alpha < 0.03 then
            rows[id] = nil
            release(row)
        end
    end
end

local function onFrame()
    local t = now()
    local dt = zo_min(0.1, (t - lastFrame) / 1000)
    lastFrame = t
    move(sv.anim and (1 - math.exp(-dt * 12 * sv.animSpeed / 100)) or 1)
end

-- put every row in its final state at once, without fading or gliding
local function settle()
    for _, row in pairs(rows) do
        row.flashAnim:Stop()
        child(row, "Flash"):SetAlpha(0)
    end
    move(1)
    lastFrame = now()
end

local function refresh()
    if not (inCyro or preview) then return end
    local list, score = collect()
    table.sort(list, order)
    local count = zo_min(#list, sv.maxRows)
    local width = rowWidth()
    local headerH = sv.header and (sv.fontSize + 12) or 0
    local wanted = {}
    for index = 1, count do
        local data = list[index]
        local y = (index - 1) * (sv.rowHeight + sv.spacing)
        local row = rows[data.id]
        if not row then
            row = acquire()
            row.y, row.alpha = y, sv.anim and 0 or 1
            row.dx = sv.anim and sv.slide and -40 or 0
            row.target, row.current = {}, {}
            rows[data.id] = row
            dirty = true
            layout(row)
        elseif dirty then
            layout(row)
        end
        row.leaving, row.targetY = nil, y
        row.target = {}
        update(row, data)
        wanted[data.id] = true
    end
    for id, row in pairs(rows) do
        if not wanted[id] then row.leaving = true end
    end
    dirty = false

    local header = child(window, "Header")
    header:SetHidden(not sv.header)
    header:SetDimensions(width, headerH)
    local title = child(header, "Title")
    title:SetFont(font(sv.fontSize + 1))
    title:SetText(L(sv.title))
    title:SetColor(sv.colors.text.r, sv.colors.text.g, sv.colors.text.b, 1)
    local scoreLabel = child(header, "Score")
    scoreLabel:SetFont(font(sv.fontSize))
    scoreLabel:SetText(sv.score and string.format("|c%s%d|r  |c%s%d|r  |c%s%d|r",
        hex(AD), score[AD], hex(EP), score[EP], hex(DC), score[DC]) or "")
    child(header, "Line"):SetGradientColors(ORIENTATION_HORIZONTAL, 1, 0.82, 0.38, 0.8, 1, 0.82, 0.38, 0)

    rowsParent:ClearAnchors()
    rowsParent:SetAnchor(TOPLEFT, window, TOPLEFT, 0, headerH + (sv.header and 3 or 0))
    local height = headerH + 3 + count * (sv.rowHeight + sv.spacing)
    window:SetDimensions(width, zo_max(height, 24))
    -- nothing animates behind a menu, so nothing replays when the menu closes
    if window:IsHidden() then settle() end
end

---------------------------------------------------------------- window
local function anchorWindow()
    window:ClearAnchors()
    window:SetAnchor(sv.growUp and BOTTOMLEFT or TOPLEFT, GuiRoot, TOPLEFT, sv.x, sv.y)
end

local moving, previewBefore = false, false -- unlocked together with the whole interface, not saved
local function applyStyle()
    window:SetScale(sv.scale / 100)
    child(window, "Header"):SetAlpha(sv.alpha / 100)
    rowsParent:SetAlpha(sv.alpha / 100)
    window:SetMovable(moving or not sv.locked)
    window:SetMouseEnabled(moving or not sv.locked)
    local back = child(window, "Back")
    back:SetCenterColor(0.03, 0.03, 0.04, sv.bgAlpha / 100)
    back:SetEdgeColor(0.85, 0.7, 0.35, sv.edgeAlpha / 100)
    dirty = true
    refresh()
end

local function setScenes()
    local function set(sceneName, wanted)
        local scene = SCENE_MANAGER:GetScene(sceneName)
        if not scene then return end
        if wanted then
            if not scene:HasFragment(fragment) then scene:AddFragment(fragment) end
        elseif scene:HasFragment(fragment) then
            scene:RemoveFragment(fragment)
        end
    end
    set("hud", true)
    set("hudui", true)
    set("worldMap", sv.onMap)
    set("gamepad_worldMap", sv.onMap)
    set("gameMenuInGame", preview)
end

local function setActive()
    local active = inCyro or preview
    fragment:SetHiddenForReason("away", not active)
    fragment:SetHiddenForReason("combat", sv.hideInCombat and not preview and IsUnitInCombat("player"))
    if active and not polling then
        polling = true
        EVENT_MANAGER:RegisterForUpdate(NAME, 500, refresh)
    elseif not active and polling then
        polling = false
        EVENT_MANAGER:UnregisterForUpdate(NAME)
    end
    refresh()
end

local function setPreview(value)
    preview = value
    setScenes()
    setActive()
end

local function onActivated()
    inCyro = IsInCyrodiil()
    fills, attackedAt, changedAt, parents, flips = {}, {}, {}, {}, {}
    if inCyro then scanFlags() end
    setActive()
end

---------------------------------------------------------------- settings
local function buildMenu()
    local LAM = LibAddonMenu2
    local function changed() applyStyle() end
    local function field(t, key, control)
        control.getFunc = control.getFunc or function() return t()[key] end
        control.setFunc = control.setFunc or function(v) t()[key] = v changed() end
        return control
    end
    local function root() return sv end
    local function show() return sv.show end
    local function check(key, name, tooltip)
        return field(root, key, { type = "checkbox", name = name, tooltip = tooltip })
    end
    local function slider(key, name, min, max, step)
        return field(root, key, { type = "slider", name = name, min = min, max = max, step = step or 1 })
    end
    local function drop(key, name, choices, values)
        return field(root, key, { type = "dropdown", name = name, choices = choices, choicesValues = values })
    end
    local function picker(key, name)
        return { type = "colorpicker", name = name,
            getFunc = function() local c = sv.colors[key] return c.r, c.g, c.b end,
            setFunc = function(r, g, b) sv.colors[key] = rgb(r, g, b) changed() end }
    end
    local function header(name) return { type = "header", name = name } end

    local options = {
        { type = "checkbox", name = "Предпросмотр (тестовые данные)", tooltip = "Показывает окно вне Сиродила. Команда: /rtcs",
            getFunc = function() return preview end, setFunc = setPreview },
        header("Названия"),
        drop("lang", "Язык названий объектов", { "Как в клиенте", "English" }, { "client", "en" }),
        check("short", "Короткие английские названия", "Chalman вместо Chalman Keep"),
        header("Окно"),
        check("locked", "Закрепить окно"),
        check("growUp", "Расти вверх"),
        check("onMap", "Показывать на карте мира"),
        check("hideInCombat", "Скрывать в бою"),
        slider("scale", "Масштаб, %", 50, 200, 5),
        slider("alpha", "Непрозрачность всего окна, %", 20, 100, 5),
        slider("bgAlpha", "Фон, % (0 = прозрачный)", 0, 100, 5),
        slider("edgeAlpha", "Рамка, %", 0, 100, 5),
        slider("tintAlpha", "Подсветка строки цветом альянса, %", 0, 80, 5),
        { type = "button", name = "Сбросить позицию", func = function()
            sv.x, sv.y = defaults.x, defaults.y
            anchorWindow()
        end },
        header("Шрифт и размеры"),
        drop("font", "Шрифт", { "Жирный", "Обычный", "Чат", "Античный", "Каменный", "Геймпад" },
            { "BOLD_FONT", "MEDIUM_FONT", "CHAT_FONT", "ANTIQUE_FONT", "STONE_TABLET_FONT", "GAMEPAD_BOLD_FONT" }),
        drop("outline", "Обводка текста", { "Толстая тень", "Тонкая тень", "Контур", "Нет" },
            { "soft-shadow-thick", "soft-shadow-thin", "thick-outline", "none" }),
        slider("fontSize", "Размер шрифта", 12, 28),
        slider("rowHeight", "Высота строки", 20, 48),
        slider("spacing", "Отступ между строками", 0, 12),
        slider("nameWidth", "Ширина названия", 80, 320, 5),
        slider("flagWidth", "Ширина полос флагов", 20, 120, 2),
        slider("maxRows", "Максимум строк", 3, 40),
        header("Что показывать в строке"),
        check("header", "Шапка"),
        { type = "editbox", name = "Заголовок", getFunc = function() return sv.title end,
            setFunc = function(v) sv.title = v changed() end },
        check("score", "Счёт крепостей в шапке"),
        check("icon", "Иконки"), check("stripe", "Цветная полоска"), check("flags", "Флаги"),
        check("sieges", "Осадные орудия"), check("timer", "Таймер атаки и захвата"),
        header("Фильтры"),
        drop("filter", "Объекты", { "Только активные", "Все" }, { "active", "all" }),
        drop("owner", "Владелец", { "Любой", "Мой альянс", "Противники" }, { "all", "own", "enemy" }),
        drop("sort", "Сортировка", { "По важности", "По типу", "По названию", "По альянсу" },
            { "priority", "type", "name", "alliance" }),
        slider("linger", "Держать захваченный объект, сек", 0, 180, 5),
    }
    for _, k in ipairs({ { "keep", "Крепости" }, { "outpost", "Форпосты" }, { "resource", "Ресурсы" },
        { "town", "Города" }, { "temple", "Храмы свитков" }, { "bridge", "Мосты и заставы" } }) do
        table.insert(options, field(show, k[1], { type = "checkbox", name = k[2] }))
    end
    for _, control in ipairs({
        header("Анимации"),
        check("anim", "Анимации включены"),
        slider("animSpeed", "Скорость движения, %", 30, 250, 10),
        check("slide", "Выезд новых строк"),
        check("pulse", "Пульсация при атаке"),
        slider("pulseStrength", "Яркость пульсации, %", 10, 90, 5),
        check("flash", "Вспышка при смене владельца"),
        header("Цвета"),
        check("allianceNames", "Названия цветом владельца"),
        picker("ad", "Альдмерский Доминион"), picker("ep", "Эбонхартский Пакт"),
        picker("dc", "Даггерфольский Ковенант"), picker("none", "Нейтральный"),
        picker("text", "Текст"), picker("time", "Таймер атаки"), picker("captured", "Таймер захвата"),
        picker("attack", "Подсветка атаки"),
    }) do table.insert(options, control) end

    -- changing the anchor corner keeps the window where it is
    for _, control in ipairs(options) do
        if control.name == "Расти вверх" then
            control.setFunc = function(v)
                sv.growUp = v
                sv.x, sv.y = window:GetLeft(), v and window:GetBottom() or window:GetTop()
                anchorWindow()
            end
        elseif control.name == "Показывать на карте мира" then
            control.setFunc = function(v) sv.onMap = v setScenes() end
        elseif control.name == "Скрывать в бою" then
            control.setFunc = function(v) sv.hideInCombat = v setActive() end
        end
    end

    LAM:RegisterAddonPanel(NAME .. "Panel", { type = "panel", name = "Cyrodiil Status" })
    LAM:RegisterOptionControls(NAME .. "Panel", options)
end

local function command(arg)
    if arg == "lock" then
        sv.locked = not sv.locked
        applyStyle()
    elseif arg == "ids" then
        for i = 1, GetNumKeeps() do
            local id, ctx = GetKeepKeysByIndex(i)
            local kind = KIND[GetKeepType(id)]
            if kind and IsLocalBattlegroundContext(ctx) then
                d(string.format("%d %s: %s -> %s", id, kind, GetKeepName(id), keepName(id, kind)))
            end
        end
    else
        setPreview(not preview)
    end
end

local function onLoaded(_, addon)
    if addon ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("RTCyrodiilSV", 1, nil, defaults)

    window = dEboshRaidTools_CyrodiilWindow
    rowsParent = child(window, "Rows")
    pool = ZO_ControlPool:New("dEboshRaidTools_CyrodiilRow", rowsParent, "dEboshRaidTools_CyrodiilRow")
    local acquireObject = pool.AcquireObject
    pool.AcquireObject = function(self)
        local row, key = acquireObject(self)
        row.poolKey = key
        return row, key
    end

    anchorWindow()
    window:SetHandler("OnMoveStop", function()
        sv.x, sv.y = window:GetLeft(), sv.growUp and window:GetBottom() or window:GetTop()
    end)
    window:SetHandler("OnUpdate", onFrame)
    window:SetHandler("OnEffectivelyShown", function()
        refresh()
        settle()
    end)

    -- no fade: a fading fragment made all rows blink on every menu
    fragment = ZO_SimpleSceneFragment:New(window)
    ZO_MixinHideableSceneFragment(fragment)
    fragment:SetHiddenForReason("away", true)
    setScenes()
    applyStyle()
    buildMenu()
    SLASH_COMMANDS["/rtcs"] = command
    RaidTools.AddMover(function(value)
        moving = value
        if value then previewBefore = preview end
        setPreview(value or previewBefore) -- the test rows show the size of the window
        applyStyle()
    end)

    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, onActivated)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, function() setActive() end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_KEEPS_INITIALIZED, function()
        if inCyro then scanFlags() end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_KEEP_ALLIANCE_OWNER_CHANGED, function(_, keepId, ctx)
        if not IsLocalBattlegroundContext(ctx) then return end
        changedAt[keepId] = now()
        fills[keepId], flips[keepId] = nil, false
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CAPTURE_AREA_STATUS,
        function(_, keepId, objectiveId, ctx, value, size, _, _, owner)
            if not IsLocalBattlegroundContext(ctx) or size <= 0 then return end
            fills[keepId] = fills[keepId] or {}
            fills[keepId][objectiveId] = { part = value / size, alliance = owner }
        end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_OBJECTIVE_CONTROL_STATE, function(_, keepId, objectiveId, ctx)
        -- a flag changed hands or reset: forget the stored capture progress
        if not IsLocalBattlegroundContext(ctx) then return end
        if fills[keepId] then fills[keepId][objectiveId] = nil end
        refresh() -- чтобы отсчёт начался в момент взятия флага, а не на следующем опросе
    end)
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, onLoaded)

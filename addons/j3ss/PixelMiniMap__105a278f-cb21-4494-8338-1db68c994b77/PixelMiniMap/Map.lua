-- Pixel Mini Map : the map itself
local PMM = PixelMiniMap
local P = PMM.Pixel
local WM = GetWindowManager()
local M = {}
PMM.Map = M

local cos, sin, abs, sqrt, floor, max, min = math.cos, math.sin, math.abs, math.sqrt, math.floor, math.max, math.min
local GetMapPlayerPosition, GetPlayerCameraHeading, GetFrameTimeSeconds = GetMapPlayerPosition, GetPlayerCameraHeading, GetFrameTimeSeconds

local win, view, inner, over, root, sv
local tiles, numH, numV = {}, 0, 0
local viewW, viewH, round = 260, 260, false
local mapW, mapH = 0, 0
local drawnX, drawnY, drawnRot, drawnFacing, drawnCam     -- what is on screen right now
local zoomNow                       -- metres across, eased toward the setting
local pool, near = {}, {}           -- free pin controls, pins close enough to draw
local dyn = {}                      -- quest, waypoint, rally, group: always live
local dynN = 0
local lastTick, lastNear, lastSlow = 0, 0, 0
local clipX, clipY, clipR
local alpha, stillFor, lastX, lastY = 1, 0, 0, 0

---------------------------------------------------------------- pin controls
local function ClipTo(t)
    if round then t:SetCircularClip(clipX, clipY, clipR) else t:ClearClips() end
end

local function Take()
    local t = table.remove(pool)
    if not t then
        t = P.Texture(over, "icons.dds", 20)
        t:SetPixelRoundingEnabled(false)
        t.w = 0
    end
    ClipTo(t)
    t.hidden = true
    t:SetHidden(true)
    return t
end
local Give
function Give(p)
    local t = p.ctl
    if t then
        t:SetHidden(true)
        p.ctl = nil
        pool[#pool + 1] = t
    end
    if p.burst then
        local b = p.burst
        p.burst = nil
        Give(b)
    end
end

local function Visible(p)
    if not sv.icons then return false end
    local kind = p.kind
    if kind == "shops" or kind == "keeps" then return sv[kind] end
    local mode = sv[kind]
    return mode == "ALL" or (mode == "UNFOUND" and p.todo)
end

local function Side(alliance)
    local c = PMM.ALLIANCE[alliance]
    if c then return c[1], c[2], c[3], 1 end
    return 0.86, 0.86, 0.88, 1                      -- nobody holds it
end
local function GameArt(t, file, frames)
    t:SetTexture(file)
    t:SetTextureCoords(0, 1 / (frames or 1), 0, 1)
end

local function Dress(p, t)
    local known = p.gameIcon and p.gameIcon ~= "" and not p.gameIcon:find("icon_missing", 1, true)
    if p.kind == "shops" or (sv.gameIcons and known) then
        GameArt(t, p.gameIcon)
        t:SetColor(1, 1, 1, 1)                      -- the game's war icons already come in faction colours
        p.scale = p.kind == "keeps" and (p.small and 1.3 or 2.3) * sv.keepSize / 100 or 1.1
    else
        P.SetIcon(t, p.icon)
        if p.kind == "keeps" then
            t:SetColor(Side(p.alliance))
            p.scale = (p.small and 1.15 or 1.5) * sv.keepSize / 100
        else
            t:SetColor(PMM.Color(p.todo and PMM.Data.COLOR[p.kind] or "found"))
            p.scale = p.todo and 1 or 0.85
        end
    end
    t:SetTextureRotation(0, 0.5, 0.5)
    t:SetDrawLevel(p.todo and 24 or p.kind == "keeps" and 22 or 20)

    -- flagged: a burst behind the icon, like on the big map
    if p.kind == "keeps" and p.flagged and sv.flagged then
        local b = p.burst or { x = p.x, y = p.y }
        b.ctl = b.ctl or Take()
        if sv.gameIcons and known then
            GameArt(b.ctl, p.small and "EsoUI/Art/MapPins/AvA_attackBurst_32.dds" or "EsoUI/Art/MapPins/AvA_attackBurst_64.dds")
            b.ctl:SetColor(1, 1, 1, 1)
            b.scale = p.scale * 1.32
        else
            P.SetIcon(b.ctl, "burst")
            b.ctl:SetColor(PMM.Color("flagged"))
            b.scale = p.scale * 1.6
        end
        b.ctl:SetTextureRotation(0, 0.5, 0.5)
        b.ctl:SetDrawLevel(18)
        p.burst = b
    elseif p.burst then
        local b = p.burst
        p.burst = nil
        Give(b)
    end
    p.placed = nil
end

local function ClearNear()
    for i = #near, 1, -1 do Give(near[i]) near[i] = nil end
end

-- Four times a second: pick the pins that can appear on screen. Every frame only moves those.
local function RefreshNear(x, y)
    local reach = zoomNow * max(viewW, viewH) / viewW * 0.75 + 20
    local rx, ry = reach / PMM.Data.metresX, reach / PMM.Data.metresY
    for i = #near, 1, -1 do
        local p = near[i]
        if abs(p.x - x) > rx or abs(p.y - y) > ry then
            Give(p)
            table.remove(near, i)
        end
    end
    for _, p in ipairs(PMM.Data.pins) do
        if not p.ctl and abs(p.x - x) <= rx and abs(p.y - y) <= ry and Visible(p) then
            p.ctl = Take()
            Dress(p, p.ctl)
            near[#near + 1] = p
        end
    end
end

---------------------------------------------------------------- live targets
local function Dyn(i, x, y, icon, colorKey, edge, size, ease, id, game, frames, gameSize, own)
    local d = dyn[i]
    if not d then d = {} dyn[i] = d end
    if not d.ctl then d.ctl = Take() d.icon = nil end
    if not sv.gameIcons and not own then game = nil end          -- own: this one picks its art itself
    if d.icon ~= icon or d.colorKey ~= colorKey or d.game ~= game then
        d.icon, d.colorKey, d.game = icon, colorKey, game
        if game then
            GameArt(d.ctl, game, frames)
            if icon == "flag" then d.ctl:SetColor(PMM.Color(colorKey)) else d.ctl:SetColor(1, 1, 1, 1) end
        else
            P.SetIcon(d.ctl, icon)
            if colorKey == "asis" then d.ctl:SetColor(1, 1, 1, 1) elseif type(colorKey) == "number" or PMM.ALLIANCE[colorKey] then d.ctl:SetColor(Side(colorKey)) else d.ctl:SetColor(PMM.Color(colorKey)) end
        end
        d.ctl:SetTextureRotation(0, 0.5, 0.5)
        d.ctl:SetDrawLevel(colorKey == "asis" and 21 or colorKey == "group" and 26 or 28)      -- fights lie under keeps, as on the big map
        d.placed = nil
    end
    d.tx, d.ty, d.edge, d.scale, d.ease = x, y, edge, game and gameSize or size, ease
    if not d.x or d.id ~= id or not ease or abs(d.x - x) + abs(d.y - y) > 0.1 then d.x, d.y = x, y end
    d.id = id
end

local ART = "EsoUI/Art/"
-- Camp ranges lie on the map picture itself, drawn to the game's own radius.
local ranges, rangeN = {}, 0
local function RefreshRanges()
    local camps = PMM.Data.camps
    rangeN = (sv.icons and sv.camps and sv.campRange) and #camps or 0
    for i = 1, rangeN do
        local t = ranges[i]
        if not t then
            t = P.Texture(inner, "range.dds", 8)
            t:SetPixelRoundingEnabled(false)
            ranges[i] = t
        end
        ClipTo(t)
        t.inside, t.off = nil, nil
    end
    for i = rangeN + 1, #ranges do ranges[i]:SetHidden(true) ranges[i].off = true end
    drawnX = nil
end
local function MoveRanges(x, y, w, h, c, s)
    for i = 1, rangeN do
        local t, camp = ranges[i], PMM.Data.camps[i]
        if camp then
            local dx, dy = (camp.x - x) * w, (camp.y - y) * h
            local r = camp.r * w
            local inside = dx * dx + dy * dy <= r * r
            if inside ~= t.inside then                      -- brighter while you stand in it
                t.inside = inside
                local cr, cg, cb = Side(camp.side)
                t:SetColor(cr, cg, cb, inside and 1 or 0.7)
            end
            if c then dx, dy = dx * c - dy * s, dx * s + dy * c end
            local off = r <= 0 or abs(dx) > viewW / 2 + r or abs(dy) > viewH / 2 + r
            if off ~= t.off then t.off = off t:SetHidden(off) end
            if not off then
                local size = 2 * r / 0.99
                t:SetDimensions(size, size)
                t:SetSimpleAnchorParent(viewW / 2 + dx - size / 2, viewH / 2 + dy - size / 2)
            end
        end
    end
end

local quests = {}
local function RefreshDynamic()
    local n = 0
    if sv.icons and sv.hammer then
        local x, y, side, game = PMM.Data.Hammer(GetFrameTimeSeconds())
        if x then
            n = n + 1
            Dyn(n, x, y, "hammer", side, sv.hammerEdge, 1.7 * sv.keepSize / 100, true, "hammer", game, 1, 2 * sv.keepSize / 100)
        end
    end
    if sv.icons and sv.camps then
        for i, c in ipairs(PMM.Data.camps) do
            n = n + 1
            Dyn(n, c.x, c.y, "camp", c.side, false, 1.4 * sv.keepSize / 100, false, "camp" .. i, c.game, 1, 2.3 * sv.keepSize / 100)
        end
    end
    if sv.icons and sv.fights and M.x and zoomNow then
        local reach = zoomNow * max(viewW, viewH) / viewW * 0.75 + 20
        local rx, ry = reach / PMM.Data.metresX, reach / PMM.Data.metresY
        for i, f in ipairs(PMM.Data.fights) do
            if abs(f.x - M.x) < rx and abs(f.y - M.y) < ry then
                n = n + 1
                local size = f.size * sv.fightSize / 100
                Dyn(n, f.x, f.y, f.icon, "asis", false, 1.2 * size, false, "fight" .. i, sv.fightArt == "ESO" and f.game or nil, 1, 1.2 * size, true)
            end
        end
    end
    if sv.icons and sv.quest then
        for i = 1, min(8, PMM.Data.QuestTargets(quests)) do
            n = n + 1
            Dyn(n, quests[i].x, quests[i].y, "quest", "quest", sv.edge, 1.05, false, "q" .. i, ART .. "Compass/quest_icon_assisted.dds", 1, 1.6)
        end
    end
    if sv.icons and sv.waypoint then
        local x, y = GetMapPlayerWaypoint()
        if x and (x ~= 0 or y ~= 0) then n = n + 1 Dyn(n, x, y, "flag", "waypoint", sv.edge, 1.05, false, "way", ART .. "MapPins/UI_Worldmap_pin_customDestination_white.dds", 1, 1.5) end
        x, y = GetMapRallyPoint()
        if x and (x ~= 0 or y ~= 0) then n = n + 1 Dyn(n, x, y, "rally", "leader", sv.edge, 1.05, false, "rally", ART .. "MapPins/MapRallyPoint.dds", 32, 2.6) end
    end
    if sv.icons and sv.group and IsUnitGrouped("player") then
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            if tag and not AreUnitsEqual("player", tag) and IsUnitOnline(tag) then
                local x, y, _, shown = GetMapPlayerPosition(tag)
                if shown and (x ~= 0 or y ~= 0) then
                    n = n + 1
                    local leader = IsUnitGroupLeader(tag)
                    Dyn(n, x, y, leader and "crown" or "dot", leader and "leader" or "group", sv.edge, leader and 1 or 0.7, true, tag,
                        ART .. (leader and "Compass/groupLeader.dds" or "MapPins/UI-WorldMapGroupPip.dds"), 1, 1.2)
                end
            end
        end
    end
    for i = n + 1, dynN do
        if dyn[i] and dyn[i].ctl then Give(dyn[i]) dyn[i].x = nil end
    end
    dynN = n
end

---------------------------------------------------------------- map picture
local function LoadTiles()
    numH, numV = GetMapNumTiles()
    numH, numV = numH or 0, numV or 0
    local n = numH * numV
    for i = 1, n do
        local t = tiles[i]
        if not t then
            t = WM:CreateControl("PixelMiniMapTile" .. i, root, CT_TEXTURE)
            t:SetDrawLevel(6)
            t:SetMouseEnabled(false)
            t:SetPixelRoundingEnabled(false)
            tiles[i] = t
        end
        t:SetTexture(GetMapTileTexture(i))
        t:SetHidden(false)
        t.off = false
    end
    for i = n + 1, #tiles do tiles[i]:SetHidden(true) end
    M.noMap:Hide(n > 0)
    mapW, drawnX, M.texels, M.lastLook = 0, nil, nil, 0
    M.PaintTiles()
end

function M.PaintTiles()
    local st = PMM.MAPSTYLES[sv.mapStyle] or PMM.MAPSTYLES[1]
    local c, b = st[3] and PMM.Hex(st[3]) or sv.colors.mapTint, sv.mapBright / 100
    for _, t in ipairs(tiles) do
        t:SetDesaturation(st[2])
        t:SetColor(c[1] * b, c[2] * b, c[3] * b, sv.mapAlpha / 100)
        ClipTo(t)
    end
end

local function SizeTiles(w, h)
    mapW, mapH = w, h
    local tw, th = w / numH, h / numV
    for i = 1, numH * numV do
        local t = tiles[i]
        t:SetDimensions(tw, th)
        t:SetSimpleAnchorParent(((i - 1) % numH) * tw, floor((i - 1) / numH) * th)
    end
end

---------------------------------------------------------------- every frame
local function MovePin(p, t, dx, dy, c, s, half, wobble)
    if c then dx, dy = dx * c - dy * s, dx * s + dy * c end
    local size = half * 2 * (p.scale or 1)
    local out
    if round then
        local r, lim = sqrt(dx * dx + dy * dy), viewW / 2 - half * 0.9
        if r > lim then
            if p.edge then dx, dy = dx * lim / r, dy * lim / r size = size * 0.8
            else out = r > lim + half * 2 end
        end
    else
        local lx, ly = viewW / 2, viewH / 2
        if p.edge then
            local ex, ey = lx - half * 0.8, ly - half * 0.8
            local k = max(abs(dx) / ex, abs(dy) / ey)
            if k > 1 then dx, dy = dx / k, dy / k size = size * 0.8 end
        else out = abs(dx) > lx + half or abs(dy) > ly + half end
    end
    if out then
        if not t.hidden then t.hidden = true t:SetHidden(true) end
        return
    end
    if wobble then size = size * wobble end
    if abs(t.w - size) > 0.05 then t.w = size t:SetDimensions(size, size) end
    t:SetSimpleAnchorParent(viewW / 2 + dx - size / 2, viewH / 2 + dy - size / 2)
    if t.hidden then t.hidden = false t:SetHidden(false) end
end

local lastFrame, lastFx = 0, 0
local H = {}                                   -- plain copy of the settings, quicker to read every frame
function M.Hot()
    for k in pairs(PMM.defaults) do H[k] = PMM.sv[k] end
    drawnX, drawnFacing, drawnCam = nil, nil, nil          -- draw everything once more
end

local function Step(now)
    local sv = H
    if now - lastTick > 0.2 then
        lastTick = now
        PMM.Data.Tick(now)
    end
    PMM.Data.Work()
    if now - (M.lastText or 0) > 0.25 then
        M.lastText = now
        M.RefreshText()
    end
    if numH == 0 or not PMM.Data.metresX then return end
    local dt = min(0.1, now - lastFrame)
    lastFrame = now

    local x, y, facing = GetMapPlayerPosition("player")
    if x == 0 and y == 0 then return end                   -- the game is still loading the spot
    local cam = GetPlayerCameraHeading()
    M.x, M.y, M.cam = x, y, cam

    -- fades: in on arrival, down while standing still or fighting
    if abs(x - lastX) + abs(y - lastY) > 0.000005 then stillFor = 0 else stillFor = stillFor + dt end
    lastX, lastY = x, y
    local goal = 1
    if not M.peek then
        if M.fighting then goal = sv.combatAlpha / 100
        elseif stillFor > sv.stillWait then goal = sv.stillAlpha / 100 end
    end
    if alpha ~= goal then
        local step = sv.fadeIn > 0 and dt / sv.fadeIn or 1
        alpha = alpha < goal and min(goal, alpha + step) or max(goal, alpha - step)
        win:SetAlpha(alpha)
    end
    if now - lastFx > 0.03 then
        lastFx = now
        if sv.borderFx ~= "NONE" then
            local r, g, b, k = P.BorderFx(sv.borderFx, sv.colors.border, now)
            k = (k or 1) * sv.borderAlpha / 100
            if round then M.ring:SetColor(r, g, b, k) if sv.style == "GLOW" then M.disc:SetColor(r, g, b, k) end
            else M.frame:Border(r, g, b, k) end
        end
        M.titleText:Effect(sv.titleFx, now)
    end

    local want = PMM.Data.war and sv.zoomWar or IsMounted() and sv.zoomMount or sv.zoom
    if sv.sharp then
        -- never stretch the game's map picture so far that it blurs
        if not M.texels and now - (M.lastLook or 0) > 0.5 then
            M.lastLook = now
            if tiles[1]:IsTextureLoaded() then
                local tw = tiles[1]:GetTextureFileDimensions()
                if tw and tw > 0 then M.texels = tw * numH end
            end
        end
        if M.texels then want = max(want, min(want * (PMM.Data.war and 1.5 or 2.5), viewW * PMM.Data.metresX / (M.texels * 1.6))) end
    end
    if not zoomNow or not sv.zoomSmooth then zoomNow = want
    elseif zoomNow ~= want then
        zoomNow = zoomNow + (want - zoomNow) * min(1, dt * 7)
        if abs(zoomNow - want) < 0.5 then zoomNow = want end
    end
    local perMetre = viewW / zoomNow
    local w, h = PMM.Data.metresX * perMetre, PMM.Data.metresY * perMetre
    if w ~= mapW or h ~= mapH then SizeTiles(w, h) drawnX = nil end

    local rot, c, s = 0, nil, nil
    if sv.rotate then
        rot = cam
        c, s = cos(cam), sin(cam)
    end
    -- nothing is touched unless it would shift by at least a sliver of a pixel
    local moved = not drawnX or abs(x - drawnX) * w > 0.02 or abs(y - drawnY) * h > 0.02 or abs(rot - drawnRot) > 0.0004
    if moved then
        drawnX, drawnY = x, y
        local px, py = x * w, y * h
        root:SetSimpleAnchorParent(viewW / 2 - px, viewH / 2 - py)       -- the whole picture moves as one
        local tw, th = w / numH, h / numV
        local reach = (sqrt(viewW * viewW + viewH * viewH) + sqrt(tw * tw + th * th)) / 2
        for i = 1, numH * numV do
            local t = tiles[i]
            local tx, ty = ((i - 1) % numH) * tw, floor((i - 1) / numH) * th
            local dx, dy = tx + tw / 2 - px, ty + th / 2 - py
            local off = dx * dx + dy * dy > reach * reach                -- pieces out of sight are switched off
            if t.off ~= off then t.off = off t:SetHidden(off) end
            if not off and (sv.rotate or t.turned) then
                t:SetTextureRotation(-rot, (px - tx) / tw, (py - ty) / th)
                t.turned = sv.rotate
            end
        end
    end
    if moved and rangeN > 0 then MoveRanges(x, y, w, h, c, s) end
    local turned = moved and rot ~= drawnRot or drawnFacing == nil
    drawnRot = rot

    if turned or facing ~= drawnFacing then
        drawnFacing = facing
        M.arrow:SetTextureRotation(facing - rot, 0.5, 0.5)
    end
    if sv.cone and (turned or cam ~= drawnCam) then
        drawnCam = cam
        M.cone:SetTextureRotation(cam - rot, 0.5, 0.5)
    end

    if now - lastNear > 0.25 and (moved or lastNear == 0 or now - lastNear > 2) then lastNear = now RefreshNear(x, y) end
    if now - lastSlow > 0.15 then lastSlow = now RefreshDynamic() end

    local half = 9 * sv.pinSize / 100 * (0.8 + viewW / 1300)
    local target = PMM.Nearby.target
    for i = 1, #near do
        local p = near[i]
        local beat = p == target
        if moved or beat or p.placed ~= p.ctl then
            p.placed = p.ctl
            MovePin(p, p.ctl, (p.x - x) * w, (p.y - y) * h, c, s, half, beat and sv.nPulse and 1.15 + 0.2 * sin(now * 6) or nil)
        elseif p.beat then MovePin(p, p.ctl, (p.x - x) * w, (p.y - y) * h, c, s, half, nil) end
        p.beat = beat
        local b = p.burst
        if b then MovePin(b, b.ctl, (p.x - x) * w, (p.y - y) * h, c, s, half, 1 + 0.1 * sin(now * 5)) end
    end
    for i = 1, dynN do
        local d = dyn[i]
        local shift = moved or d.placed ~= d.ctl
        if d.x ~= d.tx or d.y ~= d.ty then
            shift = true
            local k = d.ease and min(1, dt * 9) or 1
            d.x, d.y = d.x + (d.tx - d.x) * k, d.y + (d.ty - d.y) * k
            if abs(d.tx - d.x) * w + abs(d.ty - d.y) * h < 0.05 then d.x, d.y = d.tx, d.ty end
        end
        if shift then
            d.placed = d.ctl
            MovePin(d, d.ctl, (d.x - x) * w, (d.y - y) * h, c, s, half, nil)
        end
    end

    if sv.north and turned then
        local nx, ny = 0, -1
        if c then nx, ny = s, -c end
        local ns = M.northSize
        local rx, ry = viewW / 2 - ns * 0.62, viewH / 2 - ns * 0.62
        local k
        if round then k = rx else k = 1 / max(abs(nx) / rx, abs(ny) / ry) end
        M.north:SetSimpleAnchorParent(viewW / 2 + nx * k - ns / 2, viewH / 2 + ny * k - ns / 2)
    end

    PMM.Nearby.Update(now, dt)
end

-- One bad moment must never spam the screen: a hiccup is skipped, and if it keeps happening the map rests and says so once.
local slips = 0
local function OnUpdate(_, now)
    if win.off or M.resting then return end
    local ok, err = pcall(Step, now)
    if ok then
        if slips > 0 then slips = slips - 0.01 end
        return
    end
    slips = slips + 1
    if slips >= 5 then
        M.resting = true
        win:SetHidden(true)
        d("Pixel Mini Map stopped to keep your game smooth. Type /reloadui to start it again. " .. tostring(err))
    end
end

---------------------------------------------------------------- words
M.DECOR = { ["- X -"] = { "- ", " -" }, ["* X *"] = { "* ", " *" }, ["[ X ]"] = { "[ ", " ]" }, ["< X >"] = { "< ", " >" }, ["= X ="] = { "= ", " =" } }
function M.RefreshText()
    if sv.title then
        local t
        if sv.titleMode == "MY WORDS" then t = sv.titleText
        elseif sv.titleMode ~= "ZONE" then
            t = GetPlayerActiveSubzoneName()
            if not t or t == "" then t = GetPlayerLocationName() end
        end
        if not t or t == "" then t = GetPlayerActiveZoneName() end
        if t ~= M.rawTitle then
            M.rawTitle = t
            t = P.Plain(PMM.Clean(t))
            local d = M.DECOR[sv.titleDecor]
            if d then t = d[1] .. P.Fit(t, viewW - 24 * sv.titlePx, sv.titlePx) .. d[2] end
            M.titleText:Set(t, true)
        end
    end
    if sv.footer then
        local n = PMM.Data.counts
        if sv.countShards then
            M.shardText:Set(n.shardsAll and (n.shards .. "/" .. n.shardsAll) or "-")
        end
        if sv.countPlaces then
            M.placeText:Set((n.placesAll and n.placesAll > 0) and (n.places .. "/" .. n.placesAll) or "-")
        end
        local right = ""
        if sv.coords and M.x then right = string.format("%d,%d", M.x * 100, M.y * 100) end
        if sv.clock then right = right .. (right ~= "" and " " or "") .. string.sub(GetTimeString(), 1, 5) end
        M.rightText:Set(right)
        -- small maps: drop what does not fit instead of drawing over it
        local px = sv.footPx
        local room = viewW
        local rightW = right ~= "" and (#right * 6 + 3) * px or 0
        local shardW, placeW = 0, 0
        if sv.countShards then shardW = (M.shardText.n * 6 + 13) * px end
        if sv.countPlaces then placeW = (M.placeText.n * 6 + 13) * px end
        local showRight = right ~= "" and shardW + placeW + rightW <= room
        local showPlace = sv.countPlaces and shardW + placeW <= room
        M.rightText:Hide(not showRight)
        M.placeText:Hide(not showPlace)
        M.placeIcon:SetHidden(not showPlace)
    end
end

---------------------------------------------------------------- build and lay out
local function UpdateClip()
    if not round then return end
    clipX, clipY = view:GetCenter()
    clipR = viewW / 2
end

function M.Reclip()
    UpdateClip()
    M.PaintTiles()
    for _, p in ipairs(near) do ClipTo(p.ctl) end
    for i = 1, dynN do ClipTo(dyn[i].ctl) end
    ClipTo(M.cone)
    ClipTo(M.shade)
    for i = 1, rangeN do ClipTo(ranges[i]) end
end

function M.Place()
    local gw, gh = GuiRoot:GetDimensions()
    sv.x = zo_clamp(sv.x, 6, max(6, gw - M.totalW - 6))
    sv.y = zo_clamp(sv.y, 6, max(6, gh - M.totalH - 6))
    win:ClearAnchors()
    -- while you change settings the map stands on the free side of the screen
    local x = M.peek == "side" and gw - M.totalW - 80 or sv.x
    local y = M.peek == "side" and min(sv.y, gh * 0.4) or sv.y
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
    M.bottom = y + M.totalH
    if round then M.Reclip() end
end

function M.Layout()
    sv = PMM.sv
    P.StyleAll()
    M.Hot()
    local tp, fp, C = sv.titlePx, sv.footPx, sv.colors
    round = sv.shape == "ROUND"
    viewW, viewH = sv.size, sv.size
    if sv.shape == "WIDE" then viewH = floor(sv.size * 0.66)
    elseif sv.shape == "TALL" then viewW = floor(sv.size * 0.75) end

    local pad = round and 0 or sv.pad
    local lines = sv.lines and not round
    local th = lines and 2 or 0                                      -- thin rule beside the words
    local titleH = sv.title and sv.titlePos ~= "INSIDE" and (10 * tp + 2 * th) or 0
    local above = sv.titlePos == "ABOVE" and titleH or 0
    local below = sv.titlePos == "BELOW" and titleH or 0
    -- with everything on it hidden, the bottom line closes up
    local footer = sv.footer and (sv.countShards or sv.countPlaces or sv.coords or sv.clock)
    local foot = footer and (11 * fp + 2 * th) or 0
    local top = pad + above
    M.totalW = viewW + pad * 2
    M.totalH = viewH + above + below + foot + pad * 2
    if round then
        local e = viewW * 0.03
        if above > 0 then top = top + e M.totalH = M.totalH + e end
        if below + foot > 0 then M.totalH = M.totalH + e below = below + e end
    end
    win:SetDimensions(M.totalW, M.totalH)
    for _, v in ipairs({ view, inner, over }) do v:SetDimensions(viewW, viewH) end
    view:SetSimpleAnchorParent(pad, top)
    over:SetSimpleAnchorParent(pad, top)

    ---- border
    local la = sv.borderAlpha / 100
    if round then M.frame:Hide() else
        M.frame.bg:SetHidden(false)
        M.frame:Layout(M.totalW, M.totalH, sv.border, sv.style, sv.cornerStyle, sv.outline, sv.soft)
        M.frame:Paint(C.border, C.corner, C.bg, sv.bgAlpha / 100, la)
    end
    M.ring:SetHidden(not round or sv.style == "SOFT" or sv.style == "NONE")
    M.disc:SetHidden(not round)
    M.disc2:SetHidden(not round or sv.style ~= "GLOW")
    if round then
        local t = floor(zo_clamp(sv.border, 1, 5) + 0.5)
        local kind = sv.style == "PIXEL" and (sv.outline and "ring_pixel" or "ring_plain") or sv.style == "DOUBLE" and "ring_double"
            or sv.style == "DASHED" and "ring_dashed" or "ring_plain"
        if sv.style == "THIN" then t = 1 end
        M.ring:SetTexture(PMM.TEX .. kind .. t .. ".dds")
        local e = viewW * (0.012 + 0.015 * t)
        M.ring:SetDimensions(viewW + e, viewH + e)
        M.ring:SetSimpleAnchorParent(-e / 2, top - e / 2)
        M.ring:SetColor(C.border[1], C.border[2], C.border[3], la)
        local softly = sv.style == "SOFT" or sv.style == "GLOW"
        local d = softly and sv.soft * 1.6 or 0
        M.disc:SetTexture(PMM.TEX .. (softly and "disc_soft.dds" or "disc.dds"))
        M.disc:SetDimensions(viewW + d * 2, viewH + d * 2)
        M.disc:SetSimpleAnchorParent(-d, top - d)
        M.disc2:SetDimensions(viewW, viewH)
        M.disc2:SetSimpleAnchorParent(0, top)
        M.disc2:SetColor(C.bg[1], C.bg[2], C.bg[3], sv.bgAlpha / 100)
        if sv.style == "GLOW" then M.disc:SetColor(C.border[1], C.border[2], C.border[3], la)
        else M.disc:SetColor(C.bg[1], C.bg[2], C.bg[3], sv.bgAlpha / 100) end
    end

    ---- the picture's own edges melt away (two fades per layer is all the game allows, so two layers share the work)
    local f = round and 0 or sv.edgeFade / 100
    view:SetFadeGradient(1, 0, f > 0 and 1 or 0, viewH * f)
    view:SetFadeGradient(2, 0, f > 0 and -1 or 0, viewH * f)
    inner:SetFadeGradient(1, f > 0 and 1 or 0, 0, viewW * f)
    inner:SetFadeGradient(2, f > 0 and -1 or 0, 0, viewW * f)
    M.shade:SetHidden(not round or sv.edgeFade == 0)
    M.shade:SetDimensions(viewW * 1.02, viewH * 1.02)
    M.shade:SetColor(C.bg[1], C.bg[2], C.bg[3], min(1, sv.edgeFade / 35))

    ---- rules between picture and words
    M.line1:SetHidden(not lines or titleH == 0)
    M.line2:SetHidden(not lines or foot == 0)
    for _, l in ipairs({ M.line1, M.line2 }) do
        l:SetColor(C.line[1], C.line[2], C.line[3], 1)
        l:SetDimensions(viewW, th)
    end
    M.line1:SetSimpleAnchorParent(pad, sv.titlePos == "BELOW" and top + viewH + th or top - 2 * th)
    M.line2:SetSimpleAnchorParent(pad, top + viewH + below + th)

    ---- title
    M.titleText:Px(tp):Color(PMM.Color("title")):Hide(not sv.title)
    M.titleText.max = viewW - (sv.titlePos == "INSIDE" and 6 * tp or 0)
    M.titleText.str = nil
    M.rawTitle = nil
    local ty = sv.titlePos == "INSIDE" and top + 3 * tp or sv.titlePos == "BELOW" and top + viewH + below - 7 * tp - (lines and 0 or tp) or pad
    local tx = sv.titlePos == "INSIDE" and pad + 3 * tp or pad
    if sv.titleAlign == "LEFT" then M.titleText:At(TOPLEFT, win, TOPLEFT, tx, ty)
    elseif sv.titleAlign == "RIGHT" then M.titleText:At(TOPRIGHT, win, TOPRIGHT, -tx, ty)
    else M.titleText:At(TOP, win, TOP, 0, ty) end

    ---- bottom line
    local fy = -pad
    local tr, tg, tb = PMM.Color("text")
    local showShards, showPlaces = footer and sv.countShards, footer and sv.countPlaces
    local is = 11 * fp
    M.shardIcon:SetHidden(not showShards)
    M.placeIcon:SetHidden(not showPlaces)
    M.shardIcon:SetDimensions(is, is)
    M.placeIcon:SetDimensions(is, is)
    M.shardIcon:SetColor(PMM.Color("shard"))
    M.placeIcon:SetColor(PMM.Color("place"))
    M.shardIcon:ClearAnchors()
    M.shardIcon:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, pad - fp, fy + 2 * fp)
    M.shardText:Px(fp):Color(tr, tg, tb):Hide(not showShards):At(LEFT, M.shardIcon, RIGHT, 0, 0)
    M.placeIcon:ClearAnchors()
    if showShards then M.placeIcon:SetAnchor(LEFT, M.shardText.ctl, RIGHT, 2 * fp, 0)
    else M.placeIcon:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, pad - fp, fy + 2 * fp) end
    M.placeText:Px(fp):Color(tr, tg, tb):Hide(not showPlaces):At(LEFT, M.placeIcon, RIGHT, 0, 0)
    M.rightText:Px(fp):Color(PMM.Color("coords")):Hide(not footer):At(BOTTOMRIGHT, win, BOTTOMRIGHT, -pad, fy)

    local as = 26 * sv.arrowSize / 100
    M.arrow:SetDimensions(as, as)
    M.arrow:SetColor(PMM.Color("arrow"))
    local cs = min(viewW, viewH) * 0.62
    M.cone:SetHidden(numH == 0 or not sv.cone)
    M.cone:SetDimensions(cs, cs)
    M.cone:SetColor(PMM.Color("cone"))

    M.northSize = 22 * sv.pinSize / 100
    M.north:SetDimensions(M.northSize, M.northSize)
    M.north:SetColor(PMM.Color("corner"))
    M.north:SetHidden(not sv.north)
    M.noMap:Color(tr, tg, tb)

    -- repaint pins
    RefreshRanges()
    ClearNear()
    for i = 1, dynN do if dyn[i].ctl then Give(dyn[i]) end end
    dynN = 0
    lastNear, lastSlow, M.lastText = 0, 0, 0

    M.Place()
    M.Reclip()
    M.Refresh()
end

function M.FadeIn()
    if sv.fadeIn > 0 and not M.peek then alpha = 0 win:SetAlpha(0) end
end

-- Show the map for a moment over the settings list, so a change can be seen.
local peekNo = 0
function M.EndPeek()
    if not M.peek then return end
    M.peek = nil
    PMM.Nearby.Preview(false)
    M.tlw:SetDrawTier(DT_LOW)
    M.tlw:SetHidden(not M.fragment:IsShowing())
    M.Place()
    PMM.Nearby.Place()
    M.Refresh()
end
function M.Peek(kind)
    if M.fragment:IsShowing() then return end                  -- already on screen
    peekNo = peekNo + 1
    local mine = peekNo
    PMM.Nearby.Preview(false)
    PMM.Nearby.Clear()
    M.peek = kind == "place" and "true" or "side"
    alpha = 1
    win:SetAlpha(1)
    M.tlw:SetDrawTier(DT_HIGH)
    M.tlw:SetHidden(false)
    M.Place()
    M.Refresh()
    PMM.Nearby.Preview(kind == "box")
    zo_callLater(function() if mine == peekNo then M.EndPeek() end end, 4000)
end

function M.Refresh()
    M.fighting = IsUnitInCombat("player")
    local was = win.off
    local off = not sv.enabled or (sv.hideCombat and IsUnitInCombat("player") and not M.peek)
    win.off = off
    win:SetHidden(off)
    if off then PMM.Nearby.Clear() elseif was then M.FadeIn() end
end

function M.Init()
    sv = PMM.sv
    local tlw = WM:CreateTopLevelWindow("PixelMiniMapRoot")
    tlw:SetAnchorFill(GuiRoot)
    tlw:SetMouseEnabled(false)
    tlw:SetHidden(true)
    tlw:SetDrawTier(DT_LOW)
    M.tlw = tlw

    win = P.NewControl(tlw, CT_CONTROL)
    M.win = win
    M.frame = P.Frame(win, 0)
    M.disc = P.Texture(win, "disc.dds", 0)
    M.disc2 = P.Texture(win, "disc.dds", 1)

    view = P.NewControl(win, CT_SCROLL)
    M.view = view
    inner = P.NewControl(view, CT_SCROLL)
    inner:SetSimpleAnchorParent(0, 0)
    over = P.NewControl(win, CT_SCROLL)              -- icons sit here so they never fade with the picture
    root = P.NewControl(inner, CT_CONTROL)
    root:SetDimensions(1, 1)

    M.shade = P.Texture(inner, "shade.dds", 12)
    M.shade:SetAnchor(CENTER, inner, CENTER, 0, 0)
    M.cone = P.Texture(inner, "cone.dds", 15)
    M.cone:SetAnchor(CENTER, inner, CENTER, 0, 0)
    M.arrow = P.Texture(over, "icons.dds", 40)
    P.SetIcon(M.arrow, "arrow")
    M.arrow:SetAnchor(CENTER, over, CENTER, 0, 0)

    M.ring = P.Texture(win, "ring_pixel2.dds", 50)
    M.north = P.Texture(over, "icons.dds", 45)
    P.SetIcon(M.north, "north")
    M.line1 = P.Texture(win, "white.dds", 5)
    M.line2 = P.Texture(win, "white.dds", 5)

    M.titleText = P.Text(win, 2, 60)
    M.shardIcon = P.Texture(win, "icons.dds", 60)
    M.placeIcon = P.Texture(win, "icons.dds", 60)
    P.SetIcon(M.shardIcon, "shard")
    P.SetIcon(M.placeIcon, "place")
    M.shardText = P.Text(win, 2, 60)
    M.placeText = P.Text(win, 2, 60)
    M.rightText = P.Text(win, 2, 60)
    M.noMap = P.Text(over, 2, 60)
    M.noMap:Set("NO MAP HERE"):At(CENTER, over, CENTER, 0, -30):Hide(true)

    PMM.On("map", function()
        ClearNear()
        LoadTiles()
        for i = 1, dynN do
            Give(dyn[i])
            dyn[i].x = nil
        end
        dynN, lastSlow = 0, 0
        PMM.Nearby.Clear()
        M.arrow:SetHidden(numH == 0)
        M.cone:SetHidden(numH == 0 or not sv.cone)
    end)
    PMM.On("pins", function() ClearNear() lastNear = 0 end)
    PMM.On("camps", function()
        RefreshRanges()
        lastSlow = 0
    end)
    PMM.On("keep", function(p)
        if p.ctl then Dress(p, p.ctl) end
    end)
    PMM.On("layout", M.Layout)
    PMM.On("hot", M.Hot)

    M.fragment = ZO_SimpleSceneFragment:New(tlw)
    M.fragment:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_FRAGMENT_SHOWING then M.EndPeek() end
    end)
    HUD_SCENE:AddFragment(M.fragment)
    HUD_UI_SCENE:AddFragment(M.fragment)

    EVENT_MANAGER:RegisterForEvent("PixelMiniMapMap", EVENT_PLAYER_COMBAT_STATE, M.Refresh)
    EVENT_MANAGER:RegisterForEvent("PixelMiniMapMap", EVENT_SCREEN_RESIZED, M.Layout)
    tlw:SetHandler("OnUpdate", OnUpdate)
    tlw:SetHandler("OnEffectivelyShown", function()
        lastTick = 0
        PMM.Data.shownAt = GetFrameTimeSeconds()
        -- straight back after the big map, no fade on top of it
        if PMM.Data.sawBigMap then PMM.Data.sawBigMap = false else M.FadeIn() end
    end)
end

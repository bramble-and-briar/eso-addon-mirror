-- Pixel Mini Map : the little box that says something new is close by
local PMM = PixelMiniMap
local P = PMM.Pixel
local N = { target = nil }
PMM.Nearby = N

local sqrt, max, min, floor, sin, atan2, pi = math.sqrt, math.max, math.min, math.floor, math.sin, math.atan2, math.pi
local TOGGLE = { places = "nPlaces", events = "nEvents", shrines = "nShrines", dungeons = "nDungeons", bosses = "nBosses", shards = "nShards", books = "nBooks" }
local HINT = {
    places = "SOMEWHERE NEW TO EXPLORE.", events = "A WORLD EVENT YOU HAVE NOT FOUND YET.", shrines = "WALK UP TO IT TO UNLOCK FAST TRAVEL.",
    dungeons = "A DUNGEON OR DELVE YOU HAVE NOT FOUND YET.", bosses = "A WORLD BOSS YOU HAVE NOT FOUND YET. BRING FRIENDS!",
    shards = "A SKYSHARD IS CLOSE BY.", books = "A BOOK YOU HAVE NOT READ YET.",
}
local sv, box, win
local seen = {}                 -- key -> time it was last announced
local shownAt, foundAt, lastScan, lastText = 0, nil, 0, 0
local show, showGoal = 0, 0     -- slide / fade progress
local previewPin = { key = "preview", kind = "shards", icon = "shard", word = "SKYSHARD", name = "SKYSHARD",
    hint = "Search near the old mill, close to the water.", todo = true, preview = true }

local function Distance(p)
    if p.preview then return 34, -0.7 end
    local D, M = PMM.Data, PMM.Map
    local dx, dy = (p.x - M.x) * D.metresX, (p.y - M.y) * D.metresY
    -- angle on screen, turning left from straight ahead
    return sqrt(dx * dx + dy * dy), atan2(-dx, -dy) - (M.cam or 0)
end

---------------------------------------------------------------- look
local boxW, boxH = 360, 90
function N.Layout()
    sv = PMM.sv
    local px, b = sv.nPx, sv.border
    local pad = 4 * px
    local icon = 20 * px
    local tx = pad + icon + 3 * px
    boxW = max(sv.nWidth, tx + 60 * px)
    N.textW = boxW - tx - pad
    local lines = 0
    if sv.nHint and N.hintLines then lines = #N.hintLines end
    local y = pad
    N.icon:SetDimensions(icon, icon)
    N.icon:SetSimpleAnchorParent(pad - px, pad - px)
    N.kicker:Px(px):At(TOPLEFT, win, TOPLEFT, tx, y)
    N.dist:Px(px):At(TOPRIGHT, win, TOPRIGHT, -pad, y)
    N.arrow:SetDimensions(12 * px, 12 * px)
    N.arrow:ClearAnchors()
    N.arrow:SetAnchor(RIGHT, N.dist.ctl, LEFT, -2 * px, 0)
    y = y + 10 * px
    N.name:Px(px):At(TOPLEFT, win, TOPLEFT, tx, y)
    y = y + 10 * px
    for i = 1, 3 do
        N.hints[i]:Px(px):At(TOPLEFT, win, TOPLEFT, tx, y):Hide(i > lines)
        if i <= lines then y = y + 9 * px end
    end
    y = max(y, pad + icon)
    N.bar.ctl:SetHidden(not sv.nBar)
    if sv.nBar then
        y = y + px
        N.bar:Size(boxW - pad * 2, 8 * px, px)
        N.bar.ctl:SetSimpleAnchorParent(pad, y)
        y = y + 8 * px
    end
    boxH = y + pad - px
    win:SetDimensions(boxW, boxH)
    local style = sv.nStyle == "SAME" and sv.style or sv.nStyle
    N.frame:Layout(boxW, boxH, b, style, sv.cornerStyle, sv.outline, sv.soft)
    N.frame:Paint(sv.colors.blurb, sv.colors.corner, sv.colors.blurbBg, sv.nBgAlpha / 100, sv.borderAlpha / 100)
    N.Place()
end

function N.Default()
    local gw, gh = GuiRoot:GetDimensions()
    return floor((gw - boxW) / 2), floor(gh * 0.2)
end

local ox, oy = 0, 0
function N.Place()
    local gw, gh = GuiRoot:GetDimensions()
    if not sv.nx then ox, oy = N.Default()
    else
        sv.nx = zo_clamp(sv.nx, 6, max(6, gw - boxW - 6))
        sv.ny = zo_clamp(sv.ny, 6, max(6, gh - boxH - 6))
        ox, oy = sv.nx, sv.ny
    end
    if PMM.Map.peek == "side" then ox, oy = gw - boxW - 80, min(gh - boxH - 60, PMM.Map.bottom + 30) end
    win:SetSimpleAnchorParent(ox, oy)
end
-- where the box lives when nothing is being previewed
function N.Home()
    if sv.nx then return sv.nx, sv.ny, boxW, boxH end
    local x, y = N.Default()
    return x, y, boxW, boxH
end

local function Words(w)
    local s = sv.nWords
    return s == "NAME ONLY" and w or s == "SPOTTED!" and w .. " SPOTTED!" or s == "FIND THE" and "FIND THE " .. w or w .. " NEARBY"
end

local function Fill(p)
    local r, g, b = PMM.Color(PMM.Data.COLOR[p.kind])
    P.SetIcon(N.icon, p.icon)
    N.icon:SetColor(r, g, b, 1)
    N.arrow:SetColor(r, g, b, 1)
    local box = sv.colors.blurbBg
    local light = box[1] * 0.3 + box[2] * 0.59 + box[3] * 0.11 > 0.55 and 0.5 or 1       -- darker letters on a light box
    if sv.nTitleColor == "BY TYPE" then N.kicker:Color(r * light, g * light, b * light) else N.kicker:Color(PMM.Color("nTitle")) end
    N.name:Color(PMM.Color("nName"))
    N.dist:Color(PMM.Color("nDist"))
    local br, bg, bb = PMM.Color("bar")
    N.bar:Color(br, bg, bb)
    local px = sv.nPx
    local textW = max(sv.nWidth, 87 * px) - 31 * px
    N.kicker.max = textW - 45 * px
    N.name.max = textW
    N.kicker:Set(Words(p.word or "NEW PLACE"))
    -- a skyshard has no name of its own, so say what it is
    N.name:Set(p.kind == "shards" and "UNCLAIMED SKYSHARD" or p.name)
    local hint = p.hint and p.hint ~= "" and p.hint or HINT[p.kind] or ""
    N.hintLines = P.Wrap(hint, textW, px, 3)
    local hr, hg, hb = PMM.Color("blurbText")
    for i = 1, 3 do N.hints[i]:Color(hr, hg, hb):Set(N.hintLines[i] or "", true) end
    N.Layout()
end

---------------------------------------------------------------- behaviour
local function Open(p, now)
    N.target, shownAt, foundAt, showGoal, lastText = p, now, nil, 1, 0
    seen[p.key] = now
    Fill(p)
    if sv.nSound and not p.preview then PlaySound(SOUNDS.NEW_NOTIFICATION) end
end

local function Close() showGoal = 0 end

function N.Clear()
    if N.preview then return end
    N.target, show, showGoal = nil, 0, 0
    if win then win:SetHidden(true) end
end

local function StillTodo(key)
    local p = PMM.Data.byKey and PMM.Data.byKey[key]
    if p then return p.todo, p end
    return nil
end

local function Scan(now)
    if N.target or not sv.nearby or N.preview or PMM.Map.peek then return end
    if not sv.nCombat and PMM.Map.fighting then return end
    local best, bestD
    local M = PMM.Map
    if not M.x then return end
    for _, p in ipairs(PMM.Data.pins) do
        if p.todo and sv[TOGGLE[p.kind] or ""] then
            local d = Distance(p)
            local last = seen[p.key]
            if d <= sv.nRange and (not last or now - last > sv.nRepeat * 60) and (not bestD or d < bestD) then best, bestD = p, d end
        end
    end
    if best then Open(best, now) end
end

function N.Update(now, dt)
    if now - lastScan > 0.4 then
        lastScan = now
        if not sv.nearby and N.target and not N.preview then Close() end
        Scan(now)
    end
    if not N.target and show == 0 and showGoal == 0 then return end      -- nothing to do, nothing done

    local p = N.target
    if p then
        local d, angle = Distance(p)
        N.kicker:Effect(sv.nTitleFx, now)
        if sv.borderFx ~= "NONE" then
            local r, g, b, k = P.BorderFx(sv.borderFx, sv.colors.blurb, now)
            N.frame:Border(r, g, b, (k or 1) * sv.borderAlpha / 100)
        end
        if sv.nArrow then N.arrow:SetTextureRotation(angle, 0.5, 0.5) end
        N.arrow:SetHidden(not sv.nArrow or foundAt ~= nil or not PMM.Data.measured and not p.preview)
        N.bar:Value(foundAt and 1 or (1 - d / max(1, sv.nRange)))
        if now - lastText > 0.1 then
            lastText = now
            if not p.preview then
                local todo, fresh = StillTodo(p.key)
                if fresh and fresh ~= p then N.target = fresh p = fresh end
                if todo == nil then Close()                                   -- walked onto another map
                elseif not todo and not foundAt then                          -- got it!
                    foundAt = now
                    if not sv.nFound then foundAt = now - 10 end
                    if sv.nFound then N.kicker:Set("FOUND!") end
                    N.dist:Set("")
                    P.SetIcon(N.icon, "check")
                    if sv.nSound and sv.nFound then PlaySound(SOUNDS.POSITIVE_CLICK) end
                end
            end
            if not foundAt then N.dist:Set((PMM.Data.measured or p.preview) and (floor(d + 0.5) .. "M") or "") end
        end
        if foundAt then
            if now - foundAt > 2.5 then Close() end
        elseif not p.preview then
            if d > sv.nRange * 1.35 then Close()
            elseif sv.nStay then seen[p.key] = now
            elseif now - shownAt > sv.nTime then Close() end
        end
    end

    -- opening and closing movement
    if show ~= showGoal then
        local speed = sv.nAnim == "NONE" and 1000 or 6
        if show < showGoal then show = min(showGoal, show + dt * speed) else show = max(showGoal, show - dt * speed) end
        if show == 0 then N.target = nil end
    end
    win:SetHidden(show == 0)
    if show > 0 then
        local e = 1 - (1 - show) * (1 - show)
        win:SetAlpha(e)
        local dy = 0
        if show < 1 then
            if sv.nAnim == "SLIDE" then dy = (1 - e) * -30
            elseif sv.nAnim == "BOUNCE" then dy = -40 * (1 - show) * math.cos(show * pi * 2.5) end
        end
        win:SetSimpleAnchorParent(ox, oy + dy)
    end
end

-- shown while the menu is on a page that changes the box
function N.Preview(on)
    if on then
        N.preview = true
        N.Place()
        Open(previewPin, GetFrameTimeSeconds())
        show = 1
    elseif N.preview then
        N.preview = false
        N.Clear()
    end
end
function N.Repaint()
    if N.target then Fill(N.target) else N.Layout() end
end

function N.Init()
    sv = PMM.sv
    win = P.NewControl(PMM.Map.tlw, CT_CONTROL)
    N.win = win
    win:SetHidden(true)
    win:SetDrawLayer(DL_OVERLAY)
    N.frame = P.Frame(win, 0)
    N.icon = P.Texture(win, "icons.dds", 10)
    N.arrow = P.Texture(win, "icons.dds", 10)
    P.SetIcon(N.arrow, "pointer")
    N.kicker, N.name, N.dist = P.Text(win, 2, 10), P.Text(win, 2, 10), P.Text(win, 2, 10)
    N.hints = { P.Text(win, 2, 10), P.Text(win, 2, 10), P.Text(win, 2, 10) }
    N.bar = P.Bar(win, 10)
    PMM.On("layout", N.Repaint)
    N.Layout()
end

-- One panel per chosen buff: title and count on top, one bar per group member.
local PGB = PixelGroupBuffs
local Pixel, Tracker = PGB.Pixel, PGB.Tracker
local Panels = { list = {}, memberPool = {}, preview = false }
PGB.Panels = Panels

-- All in pixels, before scaling.
local HEADER = 21       -- header box height
local HEADER_GAP = 1
local PAD = 5           -- from the edge of the member box to the bars
local BAR_FULL, BAR_THIN, NAME_LINE = 13, 9, 10
local PREVIEW_NAMES = { "@CrownPlayer", "@Jesko", "@PixelMage", "@Healer_01", "@Bomber-X", "@FrontLine",
    "@OutOfRange", "@NoAddon", "@TankLord", "@Sneaky99", "@Siege_Pro", "@LastPull" }
local PREVIEW_ROLES = { "tanks", "damage", "damage", "healers", "damage", "tanks",
    "damage", "damage", "tanks", "healers", "damage", "damage" }
local WHITE = { 1, 1, 1 }
-- Stands in for a panel that is being edited but has no buff yet.
local EMPTY = { key = "empty", name = "No buff yet", ids = { 61745 } }

-- Each panel reads its own choice first, then the shared one.
local function ViewOf(cfg)
    return setmetatable({}, { __index = function(_, key)
        local own = cfg.look[key]
        if own ~= nil then return own end
        return PGB.sv[key]
    end })
end

local function RowHeight(v)
    return (v.nameStyle == "over" and BAR_FULL or NAME_LINE + BAR_THIN) + v.barExtra
end

local function HeaderHeight(v)
    return (v.showIcon or v.showTitle or v.showCount) and HEADER + HEADER_GAP or 0
end

local function BoxHeight(v, rows)
    return rows * (RowHeight(v) + v.rowGap) - v.rowGap + 2 * PAD
end

function Panels:Create()
    local root = WINDOW_MANAGER:CreateTopLevelWindow("PixelGroupBuffsRoot")
    root:SetAnchorFill(GuiRoot)
    root:SetDrawTier(DT_LOW)
    root:SetMouseEnabled(false)
    root:SetHidden(true)
    self.root = root
    for i = 1, PGB.NUM_PANELS do
        local control = WINDOW_MANAGER:CreateControl(nil, root, CT_CONTROL)
        local panel = { control = control, rows = {}, pool = {}, entries = {}, ends = {}, pops = {}, scale = 1 }
        panel.header = Pixel.NewBox(control, false)
        panel.box = Pixel.NewBox(control, true)
        panel.iconFrame = Pixel.NewTexture(panel.header.control, nil, 10)
        panel.icon = Pixel.NewTexture(panel.header.control, nil, 11)
        panel.title = Pixel.NewText(panel.header.control, 12)
        panel.count = Pixel.NewText(panel.header.control, 12)
        panel.label = Pixel.NewText(control, 25)
        self.list[i] = panel
    end
    self.note = Pixel.NewText(root, 25)
    self.note:SetStyle(2, "bold")
    self.note:SetColor(1, 0.85, 0.3)
    self.note.control:SetAnchor(TOPLEFT, root, TOPLEFT, 20, 20)
end

local function GetRow(panel, i)
    local row = panel.rows[i]
    if not row then
        local control = WINDOW_MANAGER:CreateControl(nil, panel.box.control, CT_CONTROL)
        row = { control = control, bar = Pixel.NewBar(control, 10), name = Pixel.NewText(control, 20), time = Pixel.NewText(control, 20) }
        panel.rows[i] = row
    end
    if row.version ~= panel.version then
        row.version = panel.version
        local v, s = panel.view, panel.scale
        local over = v.nameStyle == "over"
        row.index = i
        local width, height = v.panelWidth - 2 * PAD, RowHeight(v)
        local textX, textY = over and 3 or 0, over and 2 + math.floor(v.barExtra / 2) or 0
        row.control:ClearAnchors()
        row.control:SetAnchor(TOPLEFT, panel.box.control, TOPLEFT, PAD * s, (PAD + (i - 1) * (height + v.rowGap)) * s)
        row.control:SetDimensions(width * s, height * s)
        row.bar:Layout(row.control, over and 0 or NAME_LINE, width, (over and BAR_FULL or BAR_THIN) + v.barExtra, s,
            v.tipColor, v.emptyColor, v.pattern, v.drain)
        for text, point in pairs({ [row.name] = TOPLEFT, [row.time] = TOPRIGHT }) do
            text:SetStyle(s, v.font)
            text.control:ClearAnchors()
            text.control:SetAnchor(point, row.control, point, (point == TOPLEFT and textX or -textX) * s, textY * s)
        end
        row.look = nil
    end
    return row
end

-- Applies every setting. Called on load and whenever a setting changes.
function Panels:Refresh()
    if not self.root then return end
    self.names = {}
    self.version = (self.version or 0) + 1
    self.maxRows, self.wantMe = nil, false
    local anyBuff = false
    for _, cfg in ipairs(PGB.sv.panels) do anyBuff = anyBuff or PGB.BuffFor(cfg) ~= nil end
    for i, panel in ipairs(self.list) do
        local cfg = PGB.sv.panels[i]
        if panel.cfg ~= cfg then panel.cfg, panel.view = cfg, ViewOf(cfg) end
        panel.buff = PGB.BuffFor(cfg)
        -- With nothing picked at all, panel 1 still previews so the look can be set.
        if not panel.buff and self.preview and (PGB.editing == i or (i == 1 and PGB.editing == 0 and not anyBuff)) then
            panel.buff = EMPTY
        end
        -- Panels for another build disappear; the preview keeps them and says so.
        panel.away = panel.buff ~= nil and panel.buff ~= EMPTY and not PGB.Build:Allows(cfg, panel.buff)
        if panel.away and not self.preview then panel.buff = nil end
        if panel.buff and panel.view.who == "me" then self.wantMe = true end
        local showing = (panel.buff and panel.buff.key or "") .. tostring(self.preview)
        if panel.showing ~= showing then panel.showing, panel.ends, panel.pops = showing, {}, {} end
        panel.control:SetHidden(panel.buff == nil)
    end
    self:Update()
end

-- Draws the parts of a panel that do not change from moment to moment.
function Panels:DrawPanel(index, panel)
    local v, s, cfg = panel.view, panel.scale, panel.cfg
    local header = panel.header.control
    panel.version, panel.boxRows = self.version, nil
    panel.control:SetAlpha(v.opacity / 100)
    header:SetHidden(HeaderHeight(v) == 0)
    panel.header:Layout(0, 0, v.panelWidth, HEADER, s, v.trimColor, v.tipColor, v.panelColor)

    local left = v.showIcon and 21 or 5
    panel.iconFrame:SetHidden(not v.showIcon)
    panel.icon:SetHidden(not v.showIcon)
    Pixel.Rect(panel.iconFrame, header, s, 4, 3, 15, 15, cfg.color, 1, 1)
    Pixel.Rect(panel.icon, header, s, 5, 4, 13, 13, WHITE)
    panel.icon:SetTexture(GetAbilityIcon(panel.buff.ids[1]))

    panel.title:SetStyle(s, v.titleFont)
    panel.title.control:ClearAnchors()
    panel.title.control:SetAnchor(TOPLEFT, header, TOPLEFT, left * s, 6 * s)
    panel.title.control:SetHidden(not v.showTitle)
    panel.title:SetColor(v.titleColor[1], v.titleColor[2], v.titleColor[3])
    local room = v.panelWidth - left - 5 - (v.showCount and Pixel.Width("12/12", v.titleFont) + 3 or 0)
    local title = Pixel.Clean((panel.buff.name:gsub(" %(any%)", "")))
    if Pixel.Width(title, v.titleFont) > room then
        title = (panel.buff.title or title):gsub("^Major ", "Maj "):gsub("^Minor ", "Min ")
    end
    -- A wide font falls back to a narrow one before any letters are cut.
    local font = Pixel.Width(title, v.titleFont) > room and "caps" or v.titleFont
    panel.title:SetStyle(s, font)
    panel.title:Set(Pixel.Fit(title, room, font))

    panel.count:SetStyle(s, v.titleFont)
    panel.count.control:ClearAnchors()
    panel.count.control:SetAnchor(TOPRIGHT, header, TOPRIGHT, -5 * s, 6 * s)
    panel.count.control:SetHidden(not v.showCount)
    panel.count:SetColor(v.countColor[1], v.countColor[2], v.countColor[3])

    -- In the menu, say which panel is which and which one is being edited.
    local editing = PGB.editing == index
    panel.label.control:SetHidden(not (self.preview and (self.menuOpen or self.moving)))
    panel.label:SetStyle(2, "bold")
    panel.label:SetColor(editing and 0.55 or 1, 1, editing and 0.22 or 1)
    panel.label:Set((editing and "Editing panel " or "Panel ") .. index .. (panel.away and " - other build" or ""))
end

-- Percent of the free space, so a panel can reach every edge but never leave.
local function ToPixels(percent, free)
    return math.floor(math.max(0, free) * percent / 100 + 0.5)
end
local function ToPercent(pixels, free)
    if free <= 0 then return 0 end
    return math.min(100, math.max(0, pixels / free * 100))
end

local function Shrink(scale, factor)
    if factor >= 1 then return scale end
    return math.max(0.25, math.floor(scale * factor * 4) / 4)
end

-- Total size of a set of panels laid out in lines, before shrinking.
local function Measure(shared, perLine, stacked, gap)
    local totalLong, totalDeep, lines = 0, 0, {}
    for first = 1, #shared, perLine do
        local long, deep = -gap, 0
        for i = first, math.min(#shared, first + perLine - 1) do
            local w, h = shared[i].w, shared[i].h
            long = long + gap + (stacked and h or w)
            deep = math.max(deep, stacked and w or h)
        end
        lines[#lines + 1] = deep
        totalLong = math.max(totalLong, long)
        totalDeep = totalDeep + deep + (first > 1 and gap or 0)
    end
    if stacked then return totalDeep, totalLong, lines end
    return totalLong, totalDeep, lines
end

-- Works out where every panel goes. Panels wrap onto another line before they
-- shrink, and always stay on screen with a full group.
-- listed is how many players group panels show; hasMe is for "just me" panels.
function Panels:PlaceAll(listed, hasMe)
    local rowKey = listed * 2 + (hasMe and 1 or 0)
    if self.maxRows == rowKey and not self.moved then return end
    -- Sliding panels around only needs new positions, not a full redraw.
    local redraw = self.maxRows ~= rowKey
    self.maxRows, self.moved = rowKey, false
    self.listed, self.hasMe = listed, hasMe
    for _, panel in ipairs(self.list) do
        panel.most = panel.view.who == "me" and (hasMe and 1 or 0) or listed
        panel.active = panel.buff ~= nil and panel.most > 0
        if not panel.active then panel.control:SetHidden(true) end
    end
    local sv = PGB.sv
    local screenW, screenH = GuiRoot:GetDimensions()
    local shared = {}
    local function Size(panel, scale)
        local v = panel.view
        panel.w, panel.h = v.panelWidth * scale, (HeaderHeight(v) + BoxHeight(v, panel.most)) * scale
        return panel.w, panel.h
    end
    local function Place(panel, x, y)
        panel.control:ClearAnchors()
        panel.control:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
        panel.control:SetDimensions(panel.w, panel.h)
        panel.left, panel.top = x, y
        panel.freeX, panel.freeY = screenW - panel.w, screenH - panel.h
        panel.x, panel.y = ToPercent(x, panel.freeX), ToPercent(y, panel.freeY)
        -- The name tag sits above the panel, or below it at the top of the screen.
        panel.label.control:ClearAnchors()
        panel.label.control:SetAnchor(TOPLEFT, panel.control, TOPLEFT, 0, y < 24 and panel.h + 2 or -22)
    end

    for _, panel in ipairs(self.list) do
        if panel.active then
            local w, h = Size(panel, panel.view.scale)
            if panel.cfg.own then
                panel.scale = Shrink(panel.view.scale, math.min(screenW / w, screenH / h))
                Size(panel, panel.scale)
                Place(panel, ToPixels(panel.cfg.x, screenW - panel.w), ToPixels(panel.cfg.y, screenH - panel.h))
            else
                shared[#shared + 1] = panel
            end
        end
    end

    self.groupFreeX, self.groupFreeY = nil, nil
    if #shared > 0 then
        local gap = sv.gap * sv.scale
        local best, perLine = 0, #shared
        for lines = 1, #shared do
            local each = math.ceil(#shared / lines)
            local w, h = Measure(shared, each, sv.stacked, gap)
            local factor = math.min(1, screenW / w, screenH / h)
            if factor > best then best, perLine = factor, each end
            if best >= 1 then break end
        end
        for _, panel in ipairs(shared) do
            panel.scale = Shrink(panel.view.scale, best)
            Size(panel, panel.scale)
        end
        gap = gap * best
        local totalW, totalH, lines = Measure(shared, perLine, sv.stacked, gap)
        -- Placed by the shared size, so restyling one panel does not nudge the rest.
        local plain = {}
        for i = 1, #shared do
            plain[i] = { w = sv.panelWidth * sv.scale * best, h = (HeaderHeight(sv) + BoxHeight(sv, math.max(1, listed))) * sv.scale * best }
        end
        local plainW, plainH = Measure(plain, perLine, sv.stacked, gap)
        self.groupFreeX, self.groupFreeY = screenW - plainW, screenH - plainH
        local startX = math.max(0, math.min(screenW - totalW, ToPixels(sv.x, screenW - plainW)))
        local startY = math.max(0, math.min(screenH - totalH, ToPixels(sv.y, screenH - plainH)))
        local along, across = 0, 0
        for i, panel in ipairs(shared) do
            Place(panel, startX + (sv.stacked and across or along), startY + (sv.stacked and along or across))
            along = along + (sv.stacked and panel.h or panel.w) + gap
            if i % perLine == 0 then along, across = 0, across + lines[i / perLine] + gap end
        end
    end

    -- Keep the on-screen note out of the way of the panels.
    local noteLow = false
    for _, panel in ipairs(self.list) do
        if panel.active and panel.top < 50 and panel.left < 720 then noteLow = true end
    end
    self.note.control:ClearAnchors()
    self.note.control:SetAnchor(TOPLEFT, self.root, TOPLEFT, 20, noteLow and screenH - 140 or 20)

    if not redraw then return end
    self.version = self.version + 1
    for i, panel in ipairs(self.list) do
        if panel.active then self:DrawPanel(i, panel) end
    end
end

-- Slides one panel, or everything (index 0), by screen units. Everything stops
-- together at the edge, so panels keep their spacing.
function Panels:MoveBy(index, dx, dy)
    local sv, moving = PGB.sv, {}
    if index > 0 then
        local panel = self.list[index]
        if not panel.active or not panel.freeX then return end
        local cfg = panel.cfg
        if not cfg.own then cfg.own, cfg.x, cfg.y = true, panel.x, panel.y end
        moving[1] = { cfg, panel.freeX, panel.freeY }
    else
        if self.groupFreeX then moving[1] = { sv, self.groupFreeX, self.groupFreeY } end
        for _, panel in ipairs(self.list) do
            if panel.active and panel.cfg.own and panel.freeX then
                moving[#moving + 1] = { panel.cfg, panel.freeX, panel.freeY }
            end
        end
    end
    for axis, step in pairs({ x = dx, y = dy }) do
        local slot = axis == "x" and 2 or 3
        for _, item in ipairs(moving) do
            local free = math.max(0, item[slot])
            local at = item[1][axis] * free / 100
            step = math.max(-at, math.min(free - at, step))
        end
        for _, item in ipairs(moving) do
            if item[slot] > 0 then
                item[1][axis] = math.min(100, math.max(0, item[1][axis] + step / item[slot] * 100))
            end
        end
    end
    self.moved = true
    if self.maxRows then self:PlaceAll(self.listed, self.hasMe) end
end

function Panels:SetMoving(moving)
    self.moving = moving
    self.maxRows = nil
end

-- Who to show -----------------------------------------------------------------
-- Every way a name can be shown: username, username without the @, character.
local function NamesOf(tag)
    local character = Pixel.Clean(zo_strformat("<<1>>", GetUnitName(tag) or ""))
    local user = Pixel.Clean(GetUnitDisplayName(tag) or "")
    if user == "" then user = character end
    return { user = user, bare = (user:gsub("^@", "")), character = character }
end

local function RoleShown(tag)
    local sv = PGB.sv
    if sv.tanks and sv.healers and sv.damage then return true end
    local role = GetGroupMemberSelectedRole(tag)
    if role == LFG_ROLE_TANK then return sv.tanks end
    if role == LFG_ROLE_HEAL then return sv.healers end
    if role == LFG_ROLE_DPS then return sv.damage end
    return true -- no role picked
end

-- Names are only looked up again when the group changes.
function Panels:NamesFor(tag)
    if self.nameScan ~= Tracker.scans then
        self.nameScan, self.names = Tracker.scans, {}
    end
    local names = self.names[tag]
    if not names then
        names = NamesOf(tag)
        self.names[tag] = names
    end
    return names
end

function Panels:PreviewMembers()
    local sv, members = PGB.sv, {}
    for i = 1, math.max(2, sv.previewCount) do
        local me = i == 2
        local listed = sv[PREVIEW_ROLES[i]] and (sv.showSelf or not me) and i <= sv.previewCount
        if listed or (me and self.wantMe) then
            local name = PREVIEW_NAMES[i]
            members[#members + 1] = { preview = i, me = me, listed = listed,
                names = { user = name, bare = name:sub(2), character = (name:sub(2):gsub("[_%-]", " ")) } }
        end
    end
    return members
end

function Panels:Members()
    local tags, members, listedFlags = {}, {}, {}
    if self.preview then return tags, self:PreviewMembers() end
    if IsUnitGrouped("player") then
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            if tag and DoesUnitExist(tag) then
                local me = AreUnitsEqual(tag, "player")
                local listed = RoleShown(tag) and (PGB.sv.showSelf or not me)
                if listed or (me and self.wantMe) then
                    tags[#tags + 1] = tag
                    listedFlags[#tags] = listed
                end
            end
        end
    elseif PGB.sv.solo or self.wantMe then
        tags[1], listedFlags[1] = "player", PGB.sv.solo
    end
    for i, tag in ipairs(tags) do
        local me = tag == "player" or AreUnitsEqual(tag, "player")
        local online = me or IsUnitOnline(tag)
        local state
        if not online then state = "OFF"
        elseif IsUnitDead(tag) then state = "DEAD"
        elseif not me and not IsUnitInGroupSupportRange(tag) then state = "FAR" end
        local member = self.memberPool[i] or {}
        self.memberPool[i] = member
        member.tag, member.names, member.state, member.me = tag, self:NamesFor(tag), state, me
        member.listed = listedFlags[i]
        members[i] = member
    end
    return tags, members
end

local function PreviewTimer(member, panelIndex, now)
    -- One player is always about to lose the buff, to show the running-out options.
    if member.preview == 3 then
        local left = 0.9 - (now * 0.3 + panelIndex * 0.2) % 0.8
        return left / 3, left, false
    end
    if member.preview == 4 or (member.preview > 4 and (member.preview + panelIndex) % 5 == 0) then return nil end
    local length = 10 + panelIndex * 4
    local left = length - (now + member.preview * 2.3 + panelIndex) % length
    return left / length, left, false
end

-- Preview --------------------------------------------------------------------
local function OnHud()
    return SCENE_MANAGER:IsShowingBaseScene() or SCENE_MANAGER:IsShowing("hudui")
end

-- The settings menu calls this whenever it shows or changes one of our options.
function Panels:MenuSeen()
    if not self.menuOpen and not OnHud() then
        self.menuOpen = true
        self:Update()
    end
end

-- "menu": while the settings are open. "always": until turned off. "off": never.
Panels.previewMode = "menu"
function Panels:SetPreviewMode(mode)
    self.previewMode = mode
    self:Update()
end

function Panels:WantPreview()
    if OnHud() then
        self.menuOpen = false
        PGB.Move:Stop() -- leaving the menu ends moving
        -- A real fight always shows the real group; the preview returns after it.
        return self.previewMode == "always" and not IsUnitInCombat("player")
    end
    return self.moving or self.previewMode ~= "off" and (self.menuOpen or self.previewMode == "always")
end

function Panels:ShouldShow()
    local sv = PGB.sv
    if PGB.problem then return false end
    if self.preview then return true end
    if not sv.enabled or not OnHud() then return false end
    if sv.combatOnly and not IsUnitInCombat("player") then return false end
    if IsPlayerInAvAWorld() or IsActiveWorldBattleground() then return sv.pvp end
    return sv.pve
end

function Panels:Update()
    if not self.root then return end
    local preview = self:WantPreview()
    if preview ~= self.preview then
        self.preview = preview
        -- Sit above the settings menu while previewing, below menus otherwise.
        self.root:SetDrawTier(preview and DT_HIGH or DT_LOW)
        return self:Refresh()
    end
    local onHud = OnHud()
    if self.wasOnHud ~= onHud or self.wasMenuOpen ~= self.menuOpen or self.wasMoving ~= self.moving then
        self.wasOnHud, self.wasMenuOpen, self.wasMoving = onHud, self.menuOpen, self.moving
        self.note:Set(self.moving and "Right stick: move. Turn it off in the menu when you are done."
            or "Preview is on. Turn it off in the settings.")
        self.note.control:SetHidden(not (self.moving or (preview and onHud)))
        self.maxRows = nil
    end

    local show = self:ShouldShow()
    local tags, members
    if show then
        tags, members = self:Members()
        show = #members > 0
    end
    if show ~= self.shown then
        self.shown = show
        self.root:SetHidden(not show)
    end
    if not show then return end

    local now = GetFrameTimeSeconds()
    Tracker:Update(tags, now)
    local listed, hasMe = 0, false
    for _, member in ipairs(members) do
        if member.listed then listed = listed + 1 end
        if member.me then hasMe = true end
    end
    self:PlaceAll(listed, hasMe)
    for i, panel in ipairs(self.list) do
        if panel.active then self:UpdatePanel(panel, i, members, now) end
    end
end

-- Sort orders. Members who tie stay in group order.
local function TimeLeft(entry)
    if not entry.fraction then return -1 end
    return entry.left or math.huge
end
local SORTS = {
    needs = function(a, b)
        local x, y = TimeLeft(a), TimeLeft(b)
        if x ~= y then return x < y end
        return a.order < b.order
    end,
    longest = function(a, b)
        local x, y = TimeLeft(a), TimeLeft(b)
        if x ~= y then return x > y end
        return a.order < b.order
    end,
    name = function(a, b)
        local x, y = a.name:lower(), b.name:lower()
        if x ~= y then return x < y end
        return a.order < b.order
    end,
}

local function TimeText(v, entry)
    local left = entry.left
    if not entry.fraction then return entry.member.state or "--" end
    if not v.showTime then return "" end
    if entry.permanent then return "ON" end
    if left >= 100 then return math.floor(left / 60) .. "m" end
    if left < 10 and v.decimals then return string.format("%.1f", math.floor(left * 10) / 10) end
    return tostring(math.floor(left))
end

function Panels:UpdatePanel(panel, index, members, now)
    local v = panel.view
    local have, total, count = 0, 0, 0
    -- Reuses the same tables every update to keep memory use low.
    local entries = panel.entries
    local nameKey = v.charNames and "character" or v.showAt and "user" or "bare"
    for order, member in ipairs(members) do
        if (v.who == "me" and member.me) or (v.who ~= "me" and member.listed) then
            local fraction, left, permanent
            if member.preview then
                fraction, left, permanent = PreviewTimer(member, index, now)
            elseif member.state ~= "OFF" and member.state ~= "DEAD" then
                fraction, left, permanent = Tracker:Get(member.tag, panel.buff.key, now)
            end
            if member.state ~= "OFF" then total = total + 1 end
            if fraction then have = have + 1 end
            if v.rows == "all" or (v.rows == "have") == (fraction ~= nil) then
                local entry = panel.pool[order] or {}
                panel.pool[order] = entry
                entry.member, entry.order, entry.fraction, entry.left, entry.permanent = member, order, fraction, left, permanent
                entry.name = member.names[nameKey]
                count = count + 1
                entries[count] = entry
            end
        end
    end
    for i = #entries, count + 1, -1 do entries[i] = nil end

    local when = panel.cfg.when
    local hidden = not self.preview and ((when == "missing" and have >= total) or (when == "have" and have == 0))
    panel.control:SetHidden(hidden)
    panel.asleep = hidden
    if hidden then return end

    if SORTS[v.sort] then table.sort(entries, SORTS[v.sort]) end
    if panel.boxRows ~= count then
        -- The box hugs the rows that are showing.
        panel.boxRows = count
        panel.box.control:SetHidden(count == 0)
        if count > 0 then
            panel.box:Layout(0, HeaderHeight(v), v.panelWidth, BoxHeight(v, count),
                panel.scale, v.trimColor, v.tipColor, v.panelColor)
        end
    end
    for i, entry in ipairs(entries) do self:UpdateRow(panel, GetRow(panel, i), entry, now) end
    for i = count + 1, panel.used or 0 do panel.rows[i].control:SetHidden(true) end
    panel.used = count
    panel.count:Set(have .. "/" .. total)
end

function Panels:UpdateRow(panel, row, entry, now)
    local v = panel.view
    -- When the buff ends, so every frame can work out the exact length.
    row.on, row.endsAt, row.length = entry.fraction ~= nil, nil, nil
    if entry.left then
        row.endsAt, row.length = now + entry.left, entry.left / math.max(0.001, entry.fraction)
    end
    -- A buff that was just gained or refreshed.
    local who = entry.member.preview or entry.member.names.user
    local ends = row.on and (row.endsAt or math.huge) or 0
    local before = panel.ends[who]
    if before and ends > before + 0.5 then panel.pops[who] = now end
    panel.ends[who] = ends
    row.popAt = panel.pops[who]

    local label = TimeText(v, entry)
    row.time:Set(label)
    -- Same room for every short timer, so names do not twitch as digits change.
    local room = v.panelWidth - 2 * PAD - 8 - math.max(v.showTime and Pixel.Width("0.0", v.font) or 0, Pixel.Width(label, v.font))
    if row.fitName ~= entry.name or row.fitRoom ~= room or row.fitVersion ~= panel.version then
        row.fitName, row.fitRoom, row.fitVersion = entry.name, room, panel.version
        row.name:Set(v.showNames and Pixel.Fit(entry.name, room, v.font) or "")
    end

    local marked = entry.member.me and v.markSelf
    local look = (entry.fraction and "on" or "off") .. (marked and "me" or "")
    if row.look ~= look then
        row.look = look
        local k = entry.fraction and 1 or v.dimLevel / 100
        local t, time = marked and v.selfColor or v.textColor, v.timeColor
        row.bar:SetDim(k, v.tipColor)
        row.name:SetColor(t[1] * k, t[2] * k, t[3] * k)
        row.time:SetColor(time[1] * k, time[2] * k, time[3] * k)
    end
    row.control:SetHidden(false)
    PGB.Effects:Row(panel, row, v, now)
end

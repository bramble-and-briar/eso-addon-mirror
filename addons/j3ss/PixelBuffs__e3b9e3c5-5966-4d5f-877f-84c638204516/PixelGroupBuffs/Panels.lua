-- One panel per chosen buff: title and count on top, one bar per group member.
local PGB = PixelGroupBuffs
local Pixel, Tracker = PGB.Pixel, PGB.Tracker
local Panels = { list = {}, memberPool = {}, preview = 0 }
PGB.Panels = Panels

-- All in pixels, before scaling.
local HEADER = 21       -- header box height
local HEADER_GAP = 1
local PAD = 5           -- from the edge of the member box to the bars
local BAR_FULL, BAR_THIN, NAME_LINE = 13, 9, 10
local PREVIEW_NAMES = { "@CrownPlayer", "@Jesko", "@PixelMage", "@Healer_01", "@Bomber-X", "@FrontLine",
    "@OutOfRange", "@NoAddon", "@TankLord", "@Sneaky99", "@Siege_Pro", "@LastPull" }

local function RowHeight()
    return PGB.sv.nameStyle == "over" and BAR_FULL + PGB.sv.barExtra or NAME_LINE + BAR_THIN + PGB.sv.barExtra
end

local function HeaderHeight()
    local sv = PGB.sv
    return (sv.showIcon or sv.showTitle or sv.showCount) and HEADER + HEADER_GAP or 0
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
        local panel = { control = control, rows = {} }
        panel.header = Pixel.NewBox(control, false)
        panel.box = Pixel.NewBox(control, true)
        panel.iconFrame = Pixel.NewTexture(panel.header.control, nil, 10)
        panel.icon = Pixel.NewTexture(panel.header.control, nil, 11)
        panel.title = Pixel.NewText(panel.header.control, 12)
        panel.count = Pixel.NewText(panel.header.control, 12)
        self.list[i] = panel
    end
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
        local sv, s = PGB.sv, Panels.scale
        local over = sv.nameStyle == "over"
        local width, height = sv.panelWidth - 2 * PAD, RowHeight()
        local textX, textY = over and 3 or 0, over and 2 + math.floor(sv.barExtra / 2) or 0
        row.control:ClearAnchors()
        row.control:SetAnchor(TOPLEFT, panel.box.control, TOPLEFT, PAD * s, (PAD + (i - 1) * (height + sv.rowGap)) * s)
        row.control:SetDimensions(width * s, height * s)
        row.bar:Layout(row.control, over and 0 or NAME_LINE, width, (over and BAR_FULL or BAR_THIN) + sv.barExtra, s,
            sv.tipColor, sv.emptyColor, sv.pattern, sv.drain)
        for text, point in pairs({ [row.name] = TOPLEFT, [row.time] = TOPRIGHT }) do
            text:SetScale(s)
            text.control:ClearAnchors()
            text.control:SetAnchor(point, row.control, point, (point == TOPLEFT and textX or -textX) * s, textY * s)
        end
        row.look = nil
    end
    return row
end

-- Finds a pixel size and arrangement that keep a full group on screen. Panels
-- wrap onto another row (or column) first, and only shrink if that is not enough.
-- Returns the size and how many panels go in each row (or column).
function Panels:Fit(memberCount)
    local sv = PGB.sv
    local screenW, screenH = GuiRoot:GetDimensions()
    local shared, own = 0, 0
    for _, panel in ipairs(self.list) do
        if panel.buff then
            if panel.cfg.own then own = own + 1 else shared = shared + 1 end
        end
    end
    local width = sv.panelWidth
    local height = HeaderHeight() + memberCount * (RowHeight() + sv.rowGap) - sv.rowGap + 2 * PAD
    local function Limit(across, down)
        return math.min(screenW / (across * (width + sv.gap) - sv.gap), screenH / (down * (height + sv.gap) - sv.gap))
    end
    local best, perLine = 0, math.max(1, shared)
    for lines = 1, math.max(1, shared) do
        local each = math.ceil(shared / lines)
        if each < 1 then each = 1 end
        local limit = sv.stacked and Limit(lines, each) or Limit(each, lines)
        if limit > best then best, perLine = limit, each end
        if best >= sv.scale then break end
    end
    if own > 0 then best = math.min(best, Limit(1, 1)) end
    if sv.scale <= best then return sv.scale, perLine end
    return math.max(0.25, math.floor(best * 4) / 4), perLine
end

-- Applies every setting. Called on load and whenever a setting changes.
function Panels:Refresh()
    if not self.root then return end
    self.scale = PGB.sv.scale
    self.names = {}
    self:Layout()
    self:Update()
end

function Panels:Layout()
    local sv = PGB.sv
    local s = self.scale
    self.version = (self.version or 0) + 1
    self.root:SetAlpha(sv.opacity / 100)
    self.maxRows = nil
    for i, panel in ipairs(self.list) do
        local cfg = sv.panels[i]
        panel.cfg, panel.buff = cfg, PGB.BuffFor(cfg)
        panel.boxRows = nil
        panel.version = self.version
        panel.control:SetHidden(panel.buff == nil)
        if panel.buff then
            local header = panel.header.control
            header:SetHidden(HeaderHeight() == 0)
            panel.header:Layout(0, 0, sv.panelWidth, HEADER, s, sv.trimColor, sv.tipColor, sv.panelColor)

            local left = sv.showIcon and 21 or 5
            panel.iconFrame:SetHidden(not sv.showIcon)
            panel.icon:SetHidden(not sv.showIcon)
            Pixel.Rect(panel.iconFrame, header, s, 4, 3, 15, 15, cfg.color, 1, 1)
            Pixel.Rect(panel.icon, header, s, 5, 4, 13, 13, { 1, 1, 1 })
            panel.icon:SetTexture(GetAbilityIcon(panel.buff.ids[1]))

            panel.title:SetScale(s)
            panel.title.control:ClearAnchors()
            panel.title.control:SetAnchor(TOPLEFT, header, TOPLEFT, left * s, 6 * s)
            panel.title.control:SetHidden(not sv.showTitle)
            panel.title:SetColor(sv.titleColor[1], sv.titleColor[2], sv.titleColor[3])
            local room = sv.panelWidth - left - 5 - (sv.showCount and Pixel.Width("12/12") + 3 or 0)
            local title = Pixel.Clean((panel.buff.name:gsub(" %(any%)", "")))
            if Pixel.Width(title) > room then
                title = (panel.buff.title or title):gsub("^Major ", "Maj "):gsub("^Minor ", "Min ")
            end
            panel.title:Set(Pixel.Fit(title, room))

            panel.count:SetScale(s)
            panel.count.control:ClearAnchors()
            panel.count.control:SetAnchor(TOPRIGHT, header, TOPRIGHT, -5 * s, 6 * s)
            panel.count.control:SetHidden(not sv.showCount)
            panel.count:SetColor(sv.countColor[1], sv.countColor[2], sv.countColor[3])
        end
    end
end

-- Percent sliders cover the whole screen without letting a panel leave it.
local function PlaceAt(control, x, y, width, height)
    local screenW, screenH = GuiRoot:GetDimensions()
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT,
        math.floor(math.max(0, screenW - width) * x / 100 + 0.5),
        math.floor(math.max(0, screenH - height) * y / 100 + 0.5))
    control:SetDimensions(width, height)
end

function Panels:PlaceAll(memberCount)
    if self.maxRows == memberCount then return end
    local scale, perLine = self:Fit(memberCount)
    if scale ~= self.scale then
        self.scale = scale
        self:Layout()
    end
    self.maxRows = memberCount
    for _, panel in ipairs(self.list) do panel.boxRows = nil end
    local sv, s = PGB.sv, self.scale
    local width = sv.panelWidth * s
    local shared = {}
    for _, panel in ipairs(self.list) do
        if panel.buff then
            local height = (HeaderHeight() + memberCount * (RowHeight() + sv.rowGap) - sv.rowGap + 2 * PAD) * s
            if panel.cfg.own then
                PlaceAt(panel.control, panel.cfg.x, panel.cfg.y, width, height)
            else
                shared[#shared + 1] = { panel = panel, height = height }
            end
        end
    end
    if #shared == 0 then return end

    local gap = sv.gap * s
    local one = shared[1].height
    local lines = math.ceil(#shared / perLine)
    local across, down = perLine, lines
    if sv.stacked then across, down = lines, perLine end
    local totalW = across * (width + gap) - gap
    local totalH = down * (one + gap) - gap
    local screenW, screenH = GuiRoot:GetDimensions()
    local x = math.floor(math.max(0, screenW - totalW) * sv.x / 100 + 0.5)
    local y = math.floor(math.max(0, screenH - totalH) * sv.y / 100 + 0.5)
    for i, entry in ipairs(shared) do
        local along, line = (i - 1) % perLine, math.floor((i - 1) / perLine)
        local column, rowIndex = along, line
        if sv.stacked then column, rowIndex = line, along end
        entry.panel.control:ClearAnchors()
        entry.panel.control:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT,
            x + column * (width + gap), y + rowIndex * (one + gap))
        entry.panel.control:SetDimensions(width, one)
    end
end

-- Who to show -----------------------------------------------------------------
local function NameOf(tag)
    local name
    if not PGB.sv.charNames then name = GetUnitDisplayName(tag) end
    if not name or name == "" then name = zo_strformat("<<1>>", GetUnitName(tag) or "") end
    if not PGB.sv.showAt then name = name:gsub("^@", "") end
    return Pixel.Clean(name)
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
function Panels:NameFor(tag)
    if self.nameScan ~= Tracker.scans then
        self.nameScan, self.names = Tracker.scans, {}
    end
    local name = self.names[tag]
    if not name then
        name = NameOf(tag)
        self.names[tag] = name
    end
    return name
end

function Panels:Members()
    local tags, members = {}, {}
    if self.preview > 0 then
        for i = 1, self.preview do
            local name = PREVIEW_NAMES[i]
            members[i] = { name = PGB.sv.showAt and name or name:sub(2), preview = i, me = i == 2 }
        end
        return tags, members
    end
    if IsUnitGrouped("player") then
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            if tag and DoesUnitExist(tag) and RoleShown(tag)
                and (PGB.sv.showSelf or not AreUnitsEqual(tag, "player")) then tags[#tags + 1] = tag end
        end
    elseif PGB.sv.solo then
        tags[1] = "player"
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
        member.tag, member.name, member.state, member.me = tag, self:NameFor(tag), state, me
        members[i] = member
    end
    return tags, members
end

local function PreviewTimer(member, panelIndex, now)
    if (member.preview + panelIndex) % 5 == 0 then return nil end
    local length = 10 + panelIndex * 4
    local left = length - (now + member.preview * 2.3 + panelIndex) % length
    return left / length, left, false
end

local function OnHud()
    return SCENE_MANAGER:IsShowingBaseScene() or SCENE_MANAGER:IsShowing("hudui")
end

function Panels:ShouldShow()
    local sv = PGB.sv
    if self.preview > 0 then return true end
    if not sv.enabled or not OnHud() then return false end
    if sv.combatOnly and not IsUnitInCombat("player") then return false end
    if IsPlayerInAvAWorld() or IsActiveWorldBattleground() then return sv.pvp end
    return sv.pve
end

function Panels:Update()
    if not self.root then return end
    -- A preview started in the settings menu ends when you leave the menus.
    if self.preview > 0 and self.previewInMenu and OnHud() then return self:SetPreview(0) end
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
    self:PlaceAll(#members)
    for i, panel in ipairs(self.list) do
        if panel.buff then self:UpdatePanel(panel, i, members, now) end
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
        local x, y = a.member.name:lower(), b.member.name:lower()
        if x ~= y then return x < y end
        return a.order < b.order
    end,
}

local function TimeText(entry)
    local sv, left = PGB.sv, entry.left
    if not entry.fraction then return entry.member.state or "--" end
    if not sv.showTime then return "" end
    if entry.permanent then return "ON" end
    if left >= 100 then return math.floor(left / 60) .. "m" end
    if left < 10 and sv.decimals then return string.format("%.1f", math.floor(left * 10) / 10) end
    return tostring(math.floor(left))
end

function Panels:UpdatePanel(panel, index, members, now)
    local sv = PGB.sv
    local have, total, count = 0, 0, 0
    -- Reuses the same tables every update to keep memory use low.
    panel.pool, panel.entries = panel.pool or {}, panel.entries or {}
    local entries = panel.entries
    for order, member in ipairs(members) do
        local fraction, left, permanent
        if member.preview then
            fraction, left, permanent = PreviewTimer(member, index, now)
        elseif member.state ~= "OFF" and member.state ~= "DEAD" then
            fraction, left, permanent = Tracker:Get(member.tag, panel.buff.key, now)
        end
        if member.state ~= "OFF" then total = total + 1 end
        if fraction then have = have + 1 end
        if sv.rows == "all" or (sv.rows == "have") == (fraction ~= nil) then
            local entry = panel.pool[order] or {}
            panel.pool[order] = entry
            entry.member, entry.order, entry.fraction, entry.left, entry.permanent = member, order, fraction, left, permanent
            count = count + 1
            entries[count] = entry
        end
    end
    for i = #entries, count + 1, -1 do entries[i] = nil end

    local when = panel.cfg.when
    local hidden = self.preview == 0 and ((when == "missing" and have >= total) or (when == "have" and have == 0))
    panel.control:SetHidden(hidden)
    if hidden then return end

    if SORTS[sv.sort] then table.sort(entries, SORTS[sv.sort]) end
    if panel.boxRows ~= #entries then
        -- The box hugs the rows that are showing.
        panel.boxRows = #entries
        panel.box.control:SetHidden(#entries == 0)
        if #entries > 0 then
            panel.box:Layout(0, HeaderHeight(), sv.panelWidth, #entries * (RowHeight() + sv.rowGap) - sv.rowGap + 2 * PAD,
                self.scale, sv.trimColor, sv.tipColor, sv.panelColor)
        end
    end
    for i, entry in ipairs(entries) do self:UpdateRow(panel, GetRow(panel, i), entry, now) end
    for i = #entries + 1, panel.used or 0 do panel.rows[i].control:SetHidden(true) end
    panel.used = #entries
    panel.count:Set(have .. "/" .. total)
end

function Panels:UpdateRow(panel, row, entry, now)
    local sv, member = PGB.sv, entry.member
    local c, shade = panel.cfg.color, 1
    if entry.left and sv.warnOn and entry.left <= sv.warnAt then c = sv.warnColor end
    if entry.left and sv.flash and entry.left <= sv.warnAt and now % 0.5 < 0.25 then shade = 0.5 end
    row.bar:Set(entry.fraction or 0, c[1] * shade, c[2] * shade, c[3] * shade)

    local label = TimeText(entry)
    row.time:Set(label)
    -- Same room for every short timer, so names do not twitch as digits change.
    local room = sv.panelWidth - 2 * PAD - 8 - math.max(sv.showTime and Pixel.Width("0.0") or 0, Pixel.Width(label))
    if row.fitName ~= member.name or row.fitRoom ~= room or row.fitVersion ~= panel.version then
        row.fitName, row.fitRoom, row.fitVersion = member.name, room, panel.version
        row.name:Set(sv.showNames and Pixel.Fit(member.name, room) or "")
    end

    local marked = member.me and sv.markSelf
    local look = (entry.fraction and "on" or "off") .. (marked and "me" or "")
    if row.look ~= look then
        row.look = look
        local k = entry.fraction and 1 or sv.dimLevel / 100
        local t, time = marked and sv.selfColor or sv.textColor, sv.timeColor
        row.bar:SetDim(k, sv.tipColor)
        row.name:SetColor(t[1] * k, t[2] * k, t[3] * k)
        row.time:SetColor(time[1] * k, time[2] * k, time[3] * k)
    end
    row.control:SetHidden(false)
end

function Panels:SetPreview(members)
    self.preview = members
    self.previewInMenu = not OnHud()
    -- Sit above the settings menu while previewing, below menus otherwise.
    self.root:SetDrawTier(members > 0 and DT_HIGH or DT_LOW)
    self:Refresh()
end

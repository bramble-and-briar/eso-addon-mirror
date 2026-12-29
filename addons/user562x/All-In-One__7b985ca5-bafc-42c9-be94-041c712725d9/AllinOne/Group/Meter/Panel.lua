local ME = AllinOne
local MT = ME.Meter
local Shared = MT.share

--------------------------------------------------
-- Panel
--------------------------------------------------
local function CreateRow(name, parent)
    local row = {}
    row.control = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)

    row.bg = ME:CreateScreenBox(name .. "Bg", row.control, 2)
    row.bg.control:SetAnchorFill(row.control)
    row.bg:SetFillColor(0, 0, 0, 0.55)
    if row.bg.SetGlow then row.bg:SetGlow(0) end
    for i = 1, #row.bg.edge do row.bg.edge[i]:SetDrawLevel(3) end

    row.bar = ME:CreateScreenBox(name .. "Bar", row.control, 3)
    if row.bar.SetGlow then row.bar:SetGlow(0) end
    ME:ClearScreenEdge(row.bar, 0, 0, 0, 0)

    row.icon = WINDOW_MANAGER:CreateControl(name .. "Icon", row.control, CT_TEXTURE)
    row.icon:SetDrawLevel(5)

    row.name = WINDOW_MANAGER:CreateControl(name .. "Name", row.control, CT_LABEL)
    row.name:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    row.name:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    row.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    row.name:SetColor(1, 1, 1, 1)
    row.name:SetDrawLevel(5)

    row.value = WINDOW_MANAGER:CreateControl(name .. "Value", row.control, CT_LABEL)
    row.value:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    row.value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    row.value:SetColor(1, 1, 1, 1)
    row.value:SetDrawLevel(5)
    return row
end

function MT:CreatePanel()
    local panel = WINDOW_MANAGER:CreateTopLevelWindow("AllinOne_MeterPanel")
    panel:SetDrawLayer(DL_BACKGROUND)
    panel:SetDrawTier(DT_LOW)
    panel:SetDrawLevel(1)
    panel:SetMouseEnabled(false)
    panel:SetDimensions(10, 10)
    panel:SetHidden(true)
    self.panel = panel

    local box = ME:CreateScreenBox("AllinOne_MeterBox", panel, 0)
    box:SetHidden(true)
    self.box = box

    local header = WINDOW_MANAGER:CreateControl("AllinOne_MeterHeader", panel, CT_LABEL)
    header:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    header:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    header:SetColor(1, 1, 1, 1)
    header:SetDrawLevel(5)
    self.header = header

    local total = WINDOW_MANAGER:CreateControl("AllinOne_MeterTotal", panel, CT_LABEL)
    total:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    total:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    total:SetColor(1, 1, 1, 1)
    total:SetDrawLevel(5)
    self.total = total

    local divider = WINDOW_MANAGER:CreateControl("AllinOne_MeterDivider", panel, CT_BACKDROP)
    divider:SetEdgeTexture("", 1, 1, 1, 0)
    divider:SetEdgeColor(0, 0, 0, 0)
    divider:SetCenterColor(0.55, 0.55, 0.55, 0.8)
    divider:SetDrawLevel(5)
    divider:SetHidden(true)
    self.divider = divider

    self.rows = { dps = {}, hps = {} }
    self.counts = { dps = -1, hps = -1 }
end

function MT:EnsurePanel()
    if self.panel then return end
    self:CreatePanel()
    ME:RaiseNewPreview(self)
    self:ApplyPosition()
    self:Layout()
    self:Render()
end

function MT:GetRow(key, index)
    local list = self.rows[key]
    if not list[index] then
        list[index] = CreateRow("AllinOne_Meter" .. key .. index, self.panel)
    end
    return list[index]
end

local function LayoutRow(row, width, height, size)
    local corner = zo_floor(height / 2)
    row.control:SetDimensions(width, height)
    row.bg:SetCorner(corner)
    row.bar:SetCorner(corner)
    row.height = height
    row.width = width

    local iconSize = zo_floor(height * Shared.ICON_SCALE)
    local inset = zo_floor(height * 0.35)
    row.icon:SetDimensions(iconSize, iconSize)
    row.icon:ClearAnchors()
    row.icon:SetAnchor(LEFT, row.control, LEFT, inset, 0)

    row.value:SetFont(Shared.TextFont(size))
    row.value:ClearAnchors()
    row.value:SetAnchor(RIGHT, row.control, RIGHT, -inset - zo_floor(corner / 3), 0)

    row.name:SetFont(Shared.TextFont(size))
    row.name:ClearAnchors()
    row.name:SetAnchor(LEFT, row.icon, RIGHT, zo_floor(size * 0.35), 0)
    row.name:SetAnchor(RIGHT, row.value, LEFT, -zo_floor(size * 0.5), 0, ANCHOR_CONSTRAINS_X)
end

function MT:Layout(counts)
    if not self.panel then return end
    counts = counts or self.counts
    local sv = Shared.SV()
    local size = sv.meterSize or Shared.DEFAULTS.meterSize
    local width = zo_floor(size * Shared.ROW_WIDTH)
    local height = zo_floor(size * Shared.ROW_HEIGHT)
    local gap = zo_max(2, zo_floor(size * Shared.ROW_GAP))

    local y = 0
    local inset = zo_floor(height * 0.35)
    self.header:SetFont(Shared.TextFont(zo_floor(size * 0.9)))
    self.header:ClearAnchors()
    self.header:SetHidden(not sv.meterTimer)
    self.total:SetFont(Shared.TextFont(zo_floor(size * 0.9)))
    self.total:ClearAnchors()
    self.total:SetHidden(not sv.meterTimer)
    if sv.meterTimer then
        self.header:SetAnchor(TOPRIGHT, self.panel, TOPRIGHT, -inset, 0)
        self.total:SetAnchor(TOPLEFT, self.panel, TOPLEFT, inset, 0)
        y = zo_floor(size * 1.3)
    end

    local shown = 0
    self.divider:SetHidden(true)
    for s = 1, #Shared.SECTIONS do
        local key = Shared.SECTIONS[s]
        local count = zo_max(counts[key] or 0, 0)
        local list = self.rows[key]
        if count > 0 and shown > 0 then
            local line = zo_max(2, zo_floor(size * 0.12))
            self.divider:ClearAnchors()
            self.divider:SetAnchor(TOPLEFT, self.panel, TOPLEFT, zo_floor(height * 0.35), y + gap)
            self.divider:SetDimensions(width - zo_floor(height * 0.7), line)
            self.divider:SetHidden(false)
            y = y + gap * 3 + line
        end
        for i = 1, zo_max(count, #list) do
            local row = (i <= count) and self:GetRow(key, i) or list[i]
            row.control:SetHidden(i > count)
            if i <= count then
                LayoutRow(row, width, height, size)
                row.control:ClearAnchors()
                row.control:SetAnchor(TOPLEFT, self.panel, TOPLEFT, 0, y)
                y = y + height + gap
                shown = shown + 1
            end
        end
    end
    if shown > 0 then y = y - gap end
    self.panel:SetDimensions(width, zo_max(y, 1))
    self.layoutSize = size
    self:ApplyBox()
end

function MT:ApplyBox()
    if not self.box then return end
    local sv = Shared.SV()
    local show = sv.meterBackground == true
    self.box:SetHidden(not show)
    if not show then return end
    local size = sv.meterSize or Shared.DEFAULTS.meterSize
    local pad = zo_max(4, zo_floor(size * Shared.BOX_PAD))
    local opacity = tonumber(sv.meterBackgroundOpacity) or Shared.DEFAULTS.meterBackgroundOpacity
    ME:StyleScreenBox(self.box, opacity / 100)
    self.box:SetCorner(zo_max(6, zo_floor(size * Shared.ROW_HEIGHT / 2) + pad))
    self.box.control:ClearAnchors()
    self.box.control:SetAnchor(TOPLEFT, self.panel, TOPLEFT, -pad, -pad)
    self.box.control:SetAnchor(BOTTOMRIGHT, self.panel, BOTTOMRIGHT, pad, pad)
end

function MT:ApplyPosition()
    if not self.panel then return end
    local sv = Shared.SV()
    self.panel:ClearAnchors()
    self.panel:SetAnchor(CENTER, GuiRoot, TOPLEFT, sv.meterPosX, sv.meterPosY)
    ME:ApplyStretch(self.panel, sv.meterStretch)
end

local function FillRow(row, value, top, text, color)
    local r, g, b = Shared.ColorOf(color, Shared.SCOPED.meterDpsColor)
    row.bar:SetFillColor(r, g, b, 0.9)
    local pct = 0
    if top > 0 then pct = zo_clamp(value / top, 0, 1) end
    local width = zo_floor((row.width or 0) * pct)
    local minimum = (row.height or 0)
    row.bar:SetHidden(pct <= 0)
    row.bar.control:ClearAnchors()
    row.bar.control:SetAnchor(TOPLEFT, row.control, TOPLEFT, 0, 0)
    row.bar.control:SetDimensions(zo_max(width, minimum), row.height or 0)
    row.value:SetText(text)
end

local SORT_KEYS = { dps = "dps", hps = "raw" }

function Shared.InPvP()
    return IsPlayerInAvAWorld() or IsActiveWorldBattleground()
end

function Shared.ShareText(share)
    if not share or share <= 0 or share >= 99.5 or not Shared.SV().meterShare or Shared.InPvP() then return "" end
    return " (" .. zo_round(share) .. "%)"
end

local function ValueText(key, entry)
    if key == "hps" then
        return Shared.Short(entry.hps or 0) .. " / " .. Shared.Short(entry.raw or 0) .. " HPS"
    end
    return Shared.Short(entry.dps or 0) .. " DPS" .. Shared.ShareText(entry.share)
end

function MT:Stats()
    return Shared.CurrentInfo()
end

function MT:UsesFrames()
    local sv = Shared.SV()
    local frames = ME.GroupFrames
    return sv.meterShow == true and sv.meterWhere == "frames" and frames ~= nil and frames:IsOn()
end

function MT:InFrames()
    return self:UsesFrames() and ME.GroupFrames:IsLive()
end

local function FightShowing()
    if Shared.SV().meterHidePvP and Shared.InPvP() then return false end
    return (Shared.fight.active and Shared.fight.hit) or Shared.lingering
end

function MT:UsesStrips()
    return self:UsesFrames() and not (Shared.SV().meterHidePvP and Shared.InPvP())
end

function MT:RefreshFrames()
    if self:UsesFrames() then ME.GroupFrames:Render() end
end

function MT:NumbersShowing()
    return Shared.numbersOn
end

function MT:UpdateNumbers()
    local on = self:InFrames() and FightShowing() == true
    if on == Shared.numbersOn then return end
    Shared.numbersOn = on
    if ME.GroupFrames then ME.GroupFrames:MarkAll() end
end

function MT:ShowsGroup()
    return Shared.SV().meterGroup == true and ME.GroupShare ~= nil
end

local ownEntry = { own = true }
local entryPool = {}
local result = { dps = {}, hps = {} }
local members = {}

local function ByDps(a, b) return (a.dps or 0) > (b.dps or 0) end
local function ByRaw(a, b) return (a.raw or 0) > (b.raw or 0) end
local SORTERS = { dps = ByDps, hps = ByRaw }

local function PoolEntry(i)
    local entry = entryPool[i]
    if not entry then
        entry = {}
        entryPool[i] = entry
    end
    return entry
end

local function ClearList(list)
    for i = #list, 1, -1 do list[i] = nil end
end

function MT:Entries(info)
    local own = ownEntry
    own.name = self:NameText(Shared.PlayerName())
    own.icon, own.iconR, own.iconG, own.iconB = Shared.RoleIcon(Shared.OwnRole(), GetUnitClassId("player"))
    own.dps, own.hps, own.raw = info.dps, info.hps, info.raw
    own.share = info.share
    ClearList(members)
    members[1] = own
    local group = false
    if self:ShowsGroup() then
        if self.preview or self.moving then
            group = true
            for i = 1, #Shared.PREVIEW_GROUP do
                local p = Shared.PREVIEW_GROUP[i]
                local entry = PoolEntry(i)
                entry.name = p.name
                entry.icon, entry.iconR, entry.iconG, entry.iconB = Shared.RoleIcon(p.role, p.classId)
                entry.dps, entry.hps, entry.raw = p.dps, p.hps, p.raw
                members[#members + 1] = entry
            end
        elseif IsUnitGrouped("player") then
            group = true
            local used = 0
            for i = 1, GetGroupSize() do
                local tag = GetGroupUnitTagByIndex(i)
                if tag and not AreUnitsEqual(tag, "player") then
                    local data = ME.GroupShare:Get(tag)
                    if data and ((data.dps or 0) > 0 or (data.raw or 0) > 0) then
                        local name = ZO_GetPrimaryPlayerNameFromUnitTag(tag) or GetUnitName(tag)
                        used = used + 1
                        local entry = PoolEntry(used)
                        entry.name = ME.GroupShare.ColorName(name, data.nameMode, data.r, data.g, data.b)
                        entry.icon, entry.iconR, entry.iconG, entry.iconB = Shared.RoleIcon(GetGroupMemberSelectedRole(tag), GetUnitClassId(tag))
                        entry.dps, entry.hps, entry.raw = data.dps, data.hps, data.raw
                        members[#members + 1] = entry
                    end
                end
            end
        end
    end

    ClearList(result.dps)
    ClearList(result.hps)
    if group then
        for i = 1, #members do
            local entry = members[i]
            local key = Shared.IsHealing(entry) and "hps" or "dps"
            result[key][#result[key] + 1] = entry
        end
    else
        local mode = Shared.SV().meterSolo or Shared.SCOPED.meterSolo
        if mode == "auto" then mode = Shared.IsHealing(own) and "hps" or "dps" end
        if mode == "dps" or mode == "both" then result.dps[1] = own end
        if mode == "hps" or mode == "both" then result.hps[1] = own end
    end
    for s = 1, #Shared.SECTIONS do
        local key = Shared.SECTIONS[s]
        table.sort(result[key], SORTERS[key])
    end
    return result
end

function MT:Render()
    if not self.panel then return end
    local sv = Shared.SV()
    local info
    if self.preview or self.moving then
        info = Shared.PREVIEW
    else
        info = Shared.CurrentInfo()
    end

    self.header:SetText(Shared.Clock(info.seconds))

    local entries = self:Entries(info)
    if #entries.dps == 0 and #entries.hps > 0 then
        self.total:SetText(Shared.Short(info.healing or 0) .. " healing")
    else
        self.total:SetText(Shared.Short(info.damage or 0) .. " damage")
    end
    local size = sv.meterSize or Shared.DEFAULTS.meterSize
    if #entries.dps ~= self.counts.dps or #entries.hps ~= self.counts.hps or size ~= self.layoutSize then
        self.counts.dps, self.counts.hps = #entries.dps, #entries.hps
        self:Layout(self.counts)
    end

    for s = 1, #Shared.SECTIONS do
        local key = Shared.SECTIONS[s]
        do
            local section = entries[key]
            local sortKey = SORT_KEYS[key]
            local top = section[1] and section[1][sortKey] or 0
            for i = 1, #section do
                local entry = section[i]
                local row = self:GetRow(key, i)
                row.icon:SetTexture(entry.icon or "")
                row.icon:SetColor(entry.iconR or 1, entry.iconG or 1, entry.iconB or 1, 1)
                row.icon:SetHidden((entry.icon or "") == "")
                row.name:SetText(entry.name)
                FillRow(row, entry[sortKey] or 0, top, ValueText(key, entry), sv[Shared.SECTION_COLORS[key]])
            end
        end
    end
end

--------------------------------------------------
-- Visibility
--------------------------------------------------
function MT:ShouldShow()
    if self.moving then return true end
    if self.preview then return not self:UsesFrames() end
    local sv = Shared.SV()
    if not sv.meterShow or self:InFrames() then return false end
    if not (LibUser562:IsHudShowing() or ME.placing == true) then return false end
    if sv.meterHidePvP and Shared.InPvP() and ME.placing ~= true then return false end
    return (Shared.fight.active and Shared.fight.hit) or Shared.lingering
end

function MT:UpdateVisibility()
    self:UpdateNumbers()
    if Shared.SV().meterShow or self.preview or self.moving then self:EnsurePanel() end
    if not self.panel then return end
    local show = self:ShouldShow()
    if show then self:Render() end
    self.panel:SetHidden(not show)
    self:UpdateTicking()
end

function MT:OnTick()
    if Shared.numbersOn then
        ME.GroupFrames:MarkDirty("player")
    else
        self:Render()
    end
end

function MT:UpdateTicking()
    local tick = (Shared.numbersOn or not self.panel:IsHidden()) and Shared.fight.active and Shared.fight.hit and not (self.preview or self.moving)
    if tick == Shared.ticking then return end
    Shared.ticking = tick
    if tick then
        EVENT_MANAGER:RegisterForUpdate(Shared.EVENT_NAME .. "Tick", Shared.TICK_MS, function() MT:OnTick() end)
    else
        EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Tick")
    end
end

function MT:StopLinger()
    Shared.lingering = false
    EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Linger")
end

function MT:LingerFor(ms)
    self:StopLinger()
    if ms <= 0 then return end
    Shared.lingering = true
    Shared.lingerUntil = Shared.Now() + ms
    EVENT_MANAGER:RegisterForUpdate(Shared.EVENT_NAME .. "Linger", ms, function()
        MT:StopLinger()
        MT:UpdateVisibility()
    end)
end

function MT:StartLinger()
    local seconds = tonumber(Shared.SV().meterHideAfter) or Shared.DEFAULTS.meterHideAfter
    self:LingerFor(seconds * 1000)
end

--------------------------------------------------
-- Preview
--------------------------------------------------
function MT:OnPlacing()
    self:UpdateVisibility()
end

function MT:SetPreview(value)
    self.preview = value == true
    if ME.GroupFrames then ME.GroupFrames:SetNumbersPreview(self.preview and self:UsesFrames()) end
    self:Render()
    self:UpdateVisibility()
end

function MT:RegisterScenes()
    LibUser562:WatchHud(function() MT:UpdateVisibility() end)
end

function MT:Refresh()
    self:UpdateListening()
    if ME.GroupFrames then
        ME.GroupFrames:SetNumbersPreview(self.preview and self:UsesFrames())
        ME.GroupFrames:OnLayoutChanged()
    end
    self:ApplyPosition()
    self:Layout()
    self:Render()
    self:UpdateVisibility()
end

--------------------------------------------------
-- Move
--------------------------------------------------
function MT:StartMove()
    if self.moving then return end
    self.movePreview = self.preview
    self.moving = true
    self:EnsurePanel()
    local started = LibUser562:StartMove({
        controls    = { self.panel },
        moveSpeed   = Shared.MOVE_SPEED,
        scaleSpeed  = Shared.SCALE_SPEED,
        sizeMin     = Shared.SIZE_MIN,
        sizeMax     = Shared.SIZE_MAX,
        defaults    = {
            x    = Shared.DEFAULTS.meterPosX,
            y    = Shared.DEFAULTS.meterPosY,
            size = Shared.DEFAULTS.meterSize,
        },
        getPosition = function() return Shared.SV().meterPosX, Shared.SV().meterPosY end,
        setPosition = function(x, y)
            local sv = Shared.SV()
            sv.meterPosX, sv.meterPosY = x, y
            MT:ApplyPosition()
        end,
        getSize    = function() return Shared.SV().meterSize end,
        setSize    = function(size)
            Shared.SV().meterSize = size
            MT:Layout()
            MT:Render()
        end,
        getStretch = function() return Shared.SV().meterStretch or 100 end,
        setStretch = function(percent)
            Shared.SV().meterStretch = percent
            ME:ApplyStretch(MT.panel, percent)
        end,
        onShow = function()
            ME:SetPlacing(true)
            MT:Render()
            MT:UpdateVisibility()
        end,
        onHide = function()
            MT.moving = false
            ME:SetPlacing(false)
            if MT.movePreview then
                MT.movePreview = false
                MT:SetPreview(true)
            else
                MT:Render()
                MT:UpdateVisibility()
            end
        end,
    })
    if not started then self.moving = false end
end

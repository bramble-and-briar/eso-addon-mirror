local ME = AllinOne
local Gear = ME.Gear
local Shared = Gear.share

--------------------------------------------------
-- Sets
--------------------------------------------------
local function AddPiece(sets, order, link, pieces)
    local hasSet, setName, _, _, maxEquipped, setId = GetItemLinkSetInfo(link, false)
    if not hasSet then return end

    local baseId = setId
    local perfected = false
    local unperfectedId = GetItemSetUnperfectedSetId(setId)
    if unperfectedId and unperfectedId ~= 0 then
        baseId = unperfectedId
        perfected = true
    end

    local set = sets[baseId]
    if not set then
        local name = setName
        if perfected then name = GetItemSetName(baseId) end
        set = { id = baseId, name = Shared.CleanName(name), count = 0, max = maxEquipped or 0 }
        sets[baseId] = set
        order[#order + 1] = set
    end
    set.count = set.count + pieces
end

local function AddSlots(sets, order, list)
    for i = 1, #list do
        local entry = list[i]
        if not entry.poison then
            local link = Shared.WornLink(entry.slot)
            if link then
                local pieces = 1
                if entry.weapon and GetItemLinkEquipType(link) == EQUIP_TYPE_TWO_HAND then pieces = 2 end
                AddPiece(sets, order, link, pieces)
            end
        end
    end
end

local function BarSets(weapons)
    local sets, order = {}, {}
    AddSlots(sets, order, Shared.ARMOR)
    AddSlots(sets, order, Shared.JEWELRY)
    AddSlots(sets, order, weapons)
    return sets, order
end

local function CompareLines(a, b)
    local aDone, bDone = a.complete, b.complete
    if aDone ~= bDone then return aDone end
    if a.count ~= b.count then return a.count > b.count end
    if a.max ~= b.max then return a.max > b.max end
    return a.name < b.name
end

function Gear:BuildLines()
    ZO_ClearNumericallyIndexedTable(Shared.lines)
    local frontSets, frontOrder = BarSets(Shared.FRONT)
    local backSets, backOrder = BarSets(Shared.BACK)

    local seen = {}
    local function Add(set)
        if seen[set.id] then return end
        seen[set.id] = true
        local front = frontSets[set.id]
        local back = backSets[set.id]
        local frontCount = front and front.count or 0
        local backCount = back and back.count or 0
        local count = math.max(frontCount, backCount)
        local tag
        if frontCount > backCount then
            tag = "Front Bar"
        elseif backCount > frontCount then
            tag = "Back Bar"
        end
        local shown = set.max > 0 and math.min(count, set.max) or count
        Shared.lines[#Shared.lines + 1] = {
            name     = set.name,
            count    = shown,
            max      = set.max,
            tag      = tag,
            complete = set.max > 0 and count >= set.max,
        }
    end
    for i = 1, #frontOrder do Add(frontOrder[i]) end
    for i = 1, #backOrder do Add(backOrder[i]) end
    table.sort(Shared.lines, CompareLines)
end

--------------------------------------------------
-- Overlay
--------------------------------------------------
function Gear:CreatePanel()
    local panel = WINDOW_MANAGER:CreateTopLevelWindow("AllinOne_GearPanel")
    panel:SetDrawLayer(DL_BACKGROUND)
    panel:SetDrawTier(DT_LOW)
    panel:SetDrawLevel(1)
    panel:SetMouseEnabled(false)
    panel:SetHidden(true)
    self.panel = panel

    local box = ME:CreateRoundBox("AllinOne_GearBox", panel)
    box:SetHidden(true)
    self.box = box

    local title = WINDOW_MANAGER:CreateControl("AllinOne_GearTitle", panel, CT_LABEL)
    title:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, 0)
    title:SetDrawLevel(2)
    title:SetText(Shared.TITLE_TEXT)
    self.title = title
end

function Gear:EnsurePanel()
    if self.panel then return end
    self:CreatePanel()
    ME:RaiseNewPreview(self)
    self:ApplyPosition()
    self:Render()
end

local function GetRow(index)
    local row = Shared.rows[index]
    if not row then
        row = WINDOW_MANAGER:CreateControl("AllinOne_GearRow" .. index, Gear.panel, CT_LABEL)
        row:SetDrawLevel(2)
        Shared.rows[index] = row
    end
    return row
end

function Gear:ApplyBox(width, height)
    if not self.box then return end
    local sv = Shared.SV()
    local show = sv.gearBackground == true and width > 0 and height > 0
    self.box:SetHidden(not show)
    if not show then return end
    local size = sv.gearSize or self.defaults.gearSize
    local padX = math.max(4, zo_floor(size * Shared.BOX_PAD_X))
    local padY = math.max(2, zo_floor(size * Shared.BOX_PAD_Y))
    local opacity = tonumber(sv.gearBackgroundOpacity) or self.defaults.gearBackgroundOpacity
    self.box:SetFillColor(0, 0, 0, opacity / 100)
    self.box:SetCorner(math.max(6, size * Shared.BOX_CORNER))
    self.box.control:ClearAnchors()
    self.box.control:SetAnchor(TOPLEFT, self.panel, TOPLEFT, -padX, -padY)
    self.box.control:SetDimensions(zo_ceil(width) + padX * 2, zo_ceil(height) + padY * 2)
end

function Gear:ApplyPosition()
    if not self.panel then return end
    local sv = Shared.SV()
    self.panel:ClearAnchors()
    self.panel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.gearPosX, sv.gearPosY)
    ME:ApplyStretch(self.panel, Shared.SV().gearStretch)
end

function Gear:Render()
    if not self.panel then return end
    local sv = Shared.SV()
    local font = Shared.RowFont()
    local spacing = zo_floor(sv.gearSize * 1.3)
    local doneR, doneG, doneB = Shared.StyleColor(sv.gearCompleteStyle, sv.gearCompleteColor)
    local partR, partG, partB = Shared.StyleColor(sv.gearPartialStyle, sv.gearPartialColor)

    local y = 0
    local width, height = 0, 0
    local showTitle = sv.gearTitle == true
    self.title:SetHidden(not showTitle)
    if showTitle then
        self.title:SetFont(font)
        self.title:SetColor(1, 1, 1, 1)
        width = self.title:GetTextWidth() or 0
        height = self.title:GetTextHeight() or 0
        y = spacing
    end

    local list = Shared.lines
    if (self.preview or self.moving) and #list == 0 then
        list = {
            { name = "Example Set", count = 5, max = 5, complete = true, tag = "Front Bar" },
            { name = "Example Set", count = 3, max = 5, complete = false },
        }
    end

    for i = 1, #list do
        local line = list[i]
        local row = GetRow(i)
        local text = "(" .. line.count .. "/" .. line.max .. ") " .. line.name
        if line.tag then text = text .. ", " .. line.tag end
        row:SetFont(font)
        row:SetText(text)
        if line.complete then
            row:SetColor(doneR, doneG, doneB, 1)
        else
            row:SetColor(partR, partG, partB, 1)
        end
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, self.panel, TOPLEFT, 0, y)
        row:SetHidden(false)
        width = math.max(width, row:GetTextWidth() or 0)
        height = y + (row:GetTextHeight() or 0)
        y = y + spacing
    end
    for i = #list + 1, #Shared.rows do
        Shared.rows[i]:SetHidden(true)
    end

    self.panel:SetDimensions(400, math.max(y, spacing))
    self:ApplyBox(width, height)
end

function Gear:Refresh()
    if Shared.watchingWorn then
        self:BuildLines()
        self:Render()
    end
    self:UpdateVisibility()
end

local function RunRefresh()
    Shared.pending = false
    EVENT_MANAGER:UnregisterForUpdate(ME.name .. "_GearRefresh")
    Gear:Refresh()
    if not Gear.dirty then Shared.RefreshPanelPages() end
end

function Gear:QueueRefresh()
    if Shared.pending then
        EVENT_MANAGER:UnregisterForUpdate(ME.name .. "_GearRefresh")
    end
    Shared.pending = true
    EVENT_MANAGER:RegisterForUpdate(ME.name .. "_GearRefresh", Shared.REFRESH_MS, RunRefresh)
end

--------------------------------------------------
-- Visibility
--------------------------------------------------
local function OnWornChanged()
    Gear:QueueRefresh()
end

function Gear:WatchWorn(on)
    if on == (Shared.watchingWorn == true) then return end
    Shared.watchingWorn = on
    local name = ME.name .. "_Gear"
    if on then
        EVENT_MANAGER:RegisterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnWornChanged)
        EVENT_MANAGER:AddFilterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
        EVENT_MANAGER:RegisterForEvent(name, EVENT_ARMORY_BUILD_RESTORE_RESPONSE, OnWornChanged)
        self:BuildLines()
        self:Render()
    else
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_ARMORY_BUILD_RESTORE_RESPONSE)
    end
end

function Gear:UpdateVisibility()
    local wanted = Shared.SV().gearShow == true or self.preview == true or self.moving == true
    if wanted then self:EnsurePanel() end
    self:WatchWorn(wanted)
    if not self.panel then return end
    local onHud = LibUser562:IsHudShowing()
    local hasLines = #Shared.lines > 0 or Shared.SV().gearTitle == true
    local inPvP = IsPlayerInAvAWorld() or IsActiveWorldBattleground()
    local hiddenHere = Shared.SV().gearHidePvP == true and inPvP and not ME.placing
    local show = self.preview or self.moving or (Shared.SV().gearShow and (onHud or ME.placing) and hasLines and not hiddenHere)
    self.panel:SetHidden(not show)
end

function Gear:OnPlacing()
    self:UpdateVisibility()
end

function Gear:SetPreview(value)
    self.preview = value == true
    self:Render()
    self:UpdateVisibility()
end

function Gear:RegisterScenes()
    LibUser562:WatchHud(function() Gear:UpdateVisibility() end)
end

--------------------------------------------------
-- Move
--------------------------------------------------
function Gear:StartMove()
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
            x    = self.defaults.gearPosX,
            y    = self.defaults.gearPosY,
            size = self.defaults.gearSize,
        },
        getPosition = function() return Shared.SV().gearPosX, Shared.SV().gearPosY end,
        setPosition = function(x, y)
            local sv = Shared.SV()
            sv.gearPosX, sv.gearPosY = x, y
            Gear:ApplyPosition()
        end,
        getSize    = function() return Shared.SV().gearSize end,
        setSize    = function(size)
            Shared.SV().gearSize = size
            Gear:Render()
        end,
        getStretch = function() return Shared.SV().gearStretch or 100 end,
        setStretch = function(percent)
            Shared.SV().gearStretch = percent
            ME:ApplyStretch(Gear.panel, percent)
        end,
        onShow = function()
            ME:SetPlacing(true)
            Gear:Render()
            Gear:UpdateVisibility()
        end,
        onHide = function()
            Gear.moving = false
            ME:SetPlacing(false)
            if Gear.movePreview then
                Gear.movePreview = false
                Gear:SetPreview(true)
            else
                Gear:Render()
                Gear:UpdateVisibility()
            end
        end,
    })
    if not started then self.moving = false end
end

--------------------------------------------------
-- Items
--------------------------------------------------
local function ItemDetails(entry, link)
    local details = { "Slot: " .. entry.label }

    if entry.poison then
        local _, stack = GetItemInfo(BAG_WORN, entry.slot)
        details[#details + 1] = "Count: " .. tostring(stack or 0)
        return table.concat(details, "\n")
    end

    local weight = Shared.WEIGHT_NAMES[GetItemLinkArmorType(link)]
    if weight then details[#details + 1] = "Weight: " .. weight end

    local hasSet, setName = GetItemLinkSetInfo(link, false)
    details[#details + 1] = "Set: " .. (hasSet and Shared.CleanName(setName) or "None")

    local traitType = GetItemLinkTraitInfo(link)
    if traitType and traitType ~= ITEM_TRAIT_TYPE_NONE then
        details[#details + 1] = "Trait: " .. GetString("SI_ITEMTRAITTYPE", traitType)
    else
        details[#details + 1] = "Trait: None"
    end

    local _, enchantHeader, enchantDescription = GetItemLinkEnchantInfo(link)
    if type(enchantHeader) == "string" and enchantHeader ~= "" then
        details[#details + 1] = "Enchantment: " .. Shared.CleanName(enchantHeader)
        if type(enchantDescription) == "string" and enchantDescription ~= "" then
            details[#details + 1] = enchantDescription
        end
    else
        details[#details + 1] = "Enchantment: None"
    end

    return table.concat(details, "\n")
end

local function ItemOption(entry)
    local link = Shared.WornLink(entry.slot)
    if not link then
        return {
            type    = "button",
            name    = "|c" .. Shared.EMPTY_COLOR .. entry.label .. ": Empty|r",
            tooltip = "Nothing is equipped in this slot.",
        }
    end

    local icon = GetItemLinkIcon(link)
    return {
        type       = "button",
        name       = zo_iconFormat(icon, Shared.ICON_SIZE, Shared.ICON_SIZE) .. " " .. Shared.QualityName(link),
        tooltip    = ItemDetails(entry, link),
        sampleIcon = function() return icon, Shared.DETAILS_ICON end,
    }
end

function Shared.AddSection(options, title, list)
    options[#options + 1] = { type = "header", name = title }
    local twoHanded = false
    for i = 1, #list do
        local entry = list[i]
        if entry.weapon and i == 1 then twoHanded = Shared.IsTwoHanded(entry.slot) end
        local skip = twoHanded and entry.weapon and i == 2 and not Shared.WornLink(entry.slot)
        if not skip then
            options[#options + 1] = ItemOption(entry)
        end
    end
end

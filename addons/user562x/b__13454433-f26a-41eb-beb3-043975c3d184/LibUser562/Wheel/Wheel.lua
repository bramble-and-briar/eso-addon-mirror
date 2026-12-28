local L = LibUser562
if not L then return end

--------------------------------------------------
-- Config
--------------------------------------------------
local W = L.wheelData or { groups = {}, order = {} }
L.wheelData = W

local CATEGORY       = (HOTBAR_CATEGORY_MAX_VALUE or 14) + 161
local MIN_SLOTS      = 1
local MAX_SLOTS      = 16
local SCAN_LIMIT     = 32
local LRM_PREFIX     = "lrm:"
local SETTINGS_GROUP = "l562settings"
local SETTINGS_ORDER = 900
local LRM_ORDER      = 1000
local SETTINGS_ICON  = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_settings.dds"
local DEFAULT_ICON   = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_misc.dds"
local OPEN_DELAY_MS  = 100

L.WHEEL_MIN_SLOTS = MIN_SLOTS
L.WHEEL_MAX_SLOTS = MAX_SLOTS

local STRING_NAME = "SI_HOTBARCATEGORY" .. CATEGORY
if _G[STRING_NAME] == nil then ZO_CreateStringId(STRING_NAME, "") end

local LOCATION_CATEGORIES = {
    HOTBAR_CATEGORY_QUICKSLOT_WHEEL,
    HOTBAR_CATEGORY_ALLY_WHEEL,
    HOTBAR_CATEGORY_MEMENTO_WHEEL,
    HOTBAR_CATEGORY_TOOL_WHEEL,
    HOTBAR_CATEGORY_EMOTE_WHEEL,
}
L.WHEEL_DEFAULT_LOCATION = HOTBAR_CATEGORY_EMOTE_WHEEL

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function Resolve(value, ...)
    if type(value) == "function" then return value(...) end
    return value
end

local function Text(value)
    value = Resolve(value)
    if type(value) == "number" then return GetString(value) end
    if value == nil then return "" end
    return tostring(value)
end

local function Plain(text)
    text = tostring(text or ""):gsub("|[cC]%w%w%w%w%w%w", ""):gsub("|[rR]", "")
    return text
end

local function Clamp(value, low, high, fallback)
    value = tonumber(value)
    if not value then return fallback end
    value = math.floor(value + 0.5)
    if value < low then return low end
    if value > high then return high end
    return value
end

local function Host()
    return W.host
end

local function HostValue(name)
    local host = Host()
    if not host then return nil end
    return Resolve(host[name])
end

function L:WheelActive()
    return HostValue("IsOn") == true
end

function L:WheelSlotCount()
    return Clamp(HostValue("Slots"), MIN_SLOTS, MAX_SLOTS, 8)
end

--------------------------------------------------
-- Register
--------------------------------------------------
function L:WheelGroup(id, name, icon, order)
    if type(id) ~= "string" or id == "" then return nil end
    local group = W.groups[id]
    if not group then
        group = { id = id, entries = {}, list = {} }
        W.groups[id] = group
        W.order[#W.order + 1] = group
    end
    if name ~= nil then group.name = name end
    if group.name == nil then group.name = id end
    if icon ~= nil then group.icon = icon end
    if order ~= nil then group.order = order end
    if group.order == nil then group.order = 100 + #W.order end
    return group
end

function L:WheelEntry(groupId, entryId, info)
    if type(entryId) ~= "string" or entryId == "" then return nil end
    if type(info) ~= "table" or type(info.callback) ~= "function" then return nil end
    local group = W.groups[groupId] or self:WheelGroup(groupId)
    if not group then return nil end
    local entry = group.entries[entryId]
    if not entry then
        entry = {}
        group.entries[entryId] = entry
        group.list[#group.list + 1] = entryId
    end
    entry.id           = entryId
    entry.key          = groupId .. "/" .. entryId
    entry.group        = group
    entry.name         = info.name
    entry.icon         = info.icon
    entry.callback     = info.callback
    entry.description  = info.description
    entry.available    = info.available
    entry.delay        = info.delay
    entry.perCharacter = info.perCharacter == true
    return entry
end

function L:WheelClearGroup(groupId)
    local group = W.groups[groupId]
    if not group then return end
    group.entries = {}
    group.list = {}
end

function L:WheelHost(host)
    if type(host) ~= "table" then return false end
    if W.host and W.host ~= host then return false end
    W.host = host
    return true
end

--------------------------------------------------
-- Built-in Groups
--------------------------------------------------
local function PanelTitle(panel)
    local menu = panel.menu or {}
    local title = Plain(Text(menu.menuTitle or menu.title or panel.name))
    if title == "" then title = panel.name end
    return title
end

local function SettingsEntry(panel)
    local title = PanelTitle(panel)
    return {
        id           = panel.name,
        key          = SETTINGS_GROUP .. "/" .. panel.name,
        name         = "Open " .. title .. " Settings",
        icon         = (panel.menu and panel.menu.menuIcon) or SETTINGS_ICON,
        description  = "Opens the " .. title .. " settings menu.",
        delay        = true,
        callback     = function() if panel.Open then panel:Open() end end,
        groupName    = "Add-on Settings",
    }
end

local function LibRadialMenu()
    local lib = rawget(_G, "LibRadialMenu")
    if type(lib) ~= "table" then return nil end
    if type(lib.registeredEntries) ~= "table" or type(lib.addonNames) ~= "table" then return nil end
    return lib
end

local function RadialEntry(lib, addonId, entryId)
    local entries = lib.registeredEntries[addonId]
    local data = type(entries) == "table" and entries[entryId]
    if type(data) ~= "table" or type(data.callback) ~= "function" then return nil end
    local addonName = Text(lib.addonNames[addonId])
    if addonName == "" then addonName = tostring(addonId) end
    return {
        id          = entryId,
        key         = LRM_PREFIX .. addonId .. "/" .. entryId,
        name        = Text(data.name),
        icon        = data.icon,
        description = Text(data.description),
        callback    = data.callback,
        groupName   = addonName,
    }
end

local function SplitKey(key)
    if type(key) ~= "string" then return nil end
    local groupId, entryId = key:match("^(.-)/(.+)$")
    return groupId, entryId
end

local function IsAvailable(entry)
    if entry.available == nil then return true end
    return Resolve(entry.available) == true
end

function L:WheelFind(key)
    local groupId, entryId = SplitKey(key)
    if not groupId then return nil end
    if groupId:sub(1, #LRM_PREFIX) == LRM_PREFIX then
        local lib = LibRadialMenu()
        if not lib then return nil end
        return RadialEntry(lib, groupId:sub(#LRM_PREFIX + 1), entryId)
    end
    if groupId == SETTINGS_GROUP then
        local panel = self.panels and self.panels[entryId]
        if panel then return SettingsEntry(panel) end
        return nil
    end
    local group = W.groups[groupId]
    local entry = group and group.entries[entryId]
    if entry and IsAvailable(entry) then return entry end
    return nil
end

function L:WheelEntryName(entry)
    return entry and Text(entry.name) or ""
end

function L:WheelEntryIcon(entry)
    local icon = entry and Text(entry.icon) or ""
    if icon == "" then icon = DEFAULT_ICON end
    return icon
end

function L:WheelEntryGroupName(entry)
    if not entry then return "" end
    if entry.groupName then return entry.groupName end
    return entry.group and Text(entry.group.name) or ""
end

function L:WheelEntryDescription(entry)
    return entry and Text(entry.description) or ""
end

function L:WheelGroups()
    local groups = {}
    local sorted = {}
    for i = 1, #W.order do sorted[i] = W.order[i] end
    table.sort(sorted, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return Text(a.name) < Text(b.name)
    end)
    for _, group in ipairs(sorted) do
        local entries = {}
        for _, entryId in ipairs(group.list) do
            local entry = group.entries[entryId]
            if entry and IsAvailable(entry) then entries[#entries + 1] = entry end
        end
        if #entries > 0 then
            groups[#groups + 1] = { id = group.id, name = Text(group.name), icon = group.icon, entries = entries }
        end
    end

    local panels = {}
    for _, panel in ipairs(self.panelList or {}) do panels[#panels + 1] = SettingsEntry(panel) end
    table.sort(panels, function(a, b) return a.name < b.name end)
    if #panels > 0 then
        groups[#groups + 1] = { id = SETTINGS_GROUP, name = "Add-on Settings", icon = SETTINGS_ICON, entries = panels }
    end

    local lib = LibRadialMenu()
    if lib then
        local ids = {}
        for addonId in pairs(lib.registeredEntries) do ids[#ids + 1] = addonId end
        table.sort(ids, function(a, b) return Text(lib.addonNames[a]) < Text(lib.addonNames[b]) end)
        for _, addonId in ipairs(ids) do
            local entries = {}
            local entryIds = {}
            for entryId in pairs(lib.registeredEntries[addonId] or {}) do entryIds[#entryIds + 1] = entryId end
            table.sort(entryIds, function(a, b) return tostring(a) < tostring(b) end)
            for _, entryId in ipairs(entryIds) do
                local entry = RadialEntry(lib, addonId, entryId)
                if entry then entries[#entries + 1] = entry end
            end
            if #entries > 0 then
                groups[#groups + 1] = {
                    id      = LRM_PREFIX .. addonId,
                    name    = entries[1].groupName .. " (LibRadialMenu)",
                    entries = entries,
                    order   = LRM_ORDER,
                }
            end
        end
    end
    return groups
end

--------------------------------------------------
-- Clock Order
--------------------------------------------------
local TWO_PI = 2 * math.pi
local clockMaps = {}

local function ClockMap(count)
    local map = clockMaps[count]
    if map then return map end
    local arc = TWO_PI / count
    local start = (count == 2 and math.pi / 2 or 0) + arc
    local spots = {}
    for game = 1, count do
        local angle = start + (game - 1) * arc
        local turn = math.atan2(math.sin(angle), -math.cos(angle))
        if turn < -1e-6 then turn = turn + TWO_PI end
        if turn > TWO_PI - 1e-6 then turn = 0 end
        spots[game] = { game = game, turn = turn }
    end
    table.sort(spots, function(a, b) return a.turn < b.turn end)
    map = { toNumber = {}, toGame = {} }
    for number = 1, count do
        local game = spots[number].game
        map.toNumber[game] = number
        map.toGame[number] = game
    end
    clockMaps[count] = map
    return map
end

function L:WheelSlotNumber(game, count)
    count = Clamp(count, MIN_SLOTS, MAX_SLOTS, 8)
    return ClockMap(count).toNumber[game] or game
end

function L:WheelGamePosition(number, count)
    count = Clamp(count, MIN_SLOTS, MAX_SLOTS, 8)
    return ClockMap(count).toGame[number] or number
end

--------------------------------------------------
-- Slots
--------------------------------------------------
local function ToClockOrder(root)
    if root.clockOrder then return end
    root.clockOrder = true
    local old = root.slots
    if type(old) ~= "table" or next(old) == nil then return end
    local count = L:WheelSlotCount()
    local map = ClockMap(count)
    local slots = {}
    for game, key in pairs(old) do
        local number = type(game) == "number" and game <= count and map.toNumber[game] or game
        slots[number] = key
    end
    root.slots = slots
end

local function SlotTable(root, create)
    if type(root) ~= "table" then return nil end
    if type(root.slots) ~= "table" then
        if type(root.pages) == "table" and type(root.pages[1]) == "table" then
            root.slots = root.pages[1]
            root.pages = nil
        elseif create then
            root.slots = {}
            root.clockOrder = true
        else
            return nil
        end
    end
    ToClockOrder(root)
    return root.slots
end

function L:WheelSlot(slot)
    local charSlots = SlotTable(HostValue("Character"), false)
    local key = charSlots and charSlots[slot]
    if key ~= nil then return key, true end
    local accountSlots = SlotTable(HostValue("Account"), false)
    return accountSlots and accountSlots[slot], false
end

function L:WheelSetSlot(slot, key)
    local charSlots = SlotTable(HostValue("Character"), true)
    local accountSlots = SlotTable(HostValue("Account"), true)
    if not (charSlots and accountSlots) then return end
    if key == nil then
        if charSlots[slot] ~= nil then
            charSlots[slot] = nil
        else
            accountSlots[slot] = nil
        end
        return
    end
    local entry = self:WheelFind(key)
    if entry and entry.perCharacter then
        charSlots[slot] = key
    else
        accountSlots[slot] = key
        charSlots[slot] = nil
    end
end

--------------------------------------------------
-- Wheel
--------------------------------------------------
function L:WheelLocations()
    local list = {}
    for _, category in ipairs(LOCATION_CATEGORIES) do
        list[#list + 1] = { name = "After " .. GetString("SI_HOTBARCATEGORY", category), value = category }
    end
    return list
end

local lastTitle

local function UpdateName()
    local title = Plain(Text(HostValue("Title")))
    if title == "" then title = "Add-ons" end
    if title == lastTitle then return end
    lastTitle = title
    SafeAddString(_G[STRING_NAME], title, 1)
end

local original = {}
local cacheFrame, cacheOwner, cacheList

local function BaseList(self)
    local list = {}
    local probe = setmetatable({}, { __index = self })
    for index = 1, SCAN_LIMIT do
        probe.currentHotbarCategoryIndex = index
        local ok, category = pcall(original.GetHotbarCategory, probe)
        if not ok or category == nil then break end
        list[#list + 1] = category
    end
    return list
end

local function List(self)
    local frame = GetFrameTimeMilliseconds()
    if cacheList and cacheFrame == frame and cacheOwner == self then return cacheList end
    local list = BaseList(self)
    if L:WheelActive() and #list > 0 then
        UpdateName()
        local after = HostValue("Location") or L.WHEEL_DEFAULT_LOCATION
        local at = #list + 1
        for i = 1, #list do
            if list[i] == after then at = i + 1 break end
        end
        if at < 2 then at = 2 end
        table.insert(list, at, CATEGORY)
    end
    cacheFrame, cacheOwner, cacheList = frame, self, list
    return list
end

local function CurrentIndex(self, list)
    local index = self.currentHotbarCategoryIndex or 1
    if index < 1 or index > #list then index = 1 end
    return index
end

local function RunEntry(entry)
    if entry.delay then
        zo_callLater(entry.callback, OPEN_DELAY_MS)
    else
        entry.callback()
    end
end

local function Populate(self)
    local count = L:WheelSlotCount()
    local map = ClockMap(count)
    for game = 1, count do
        local slot = map.toNumber[game] or game
        local entry = L:WheelFind((L:WheelSlot(slot)))
        if entry then
            local name = L:WheelEntryName(entry)
            local groupName = L:WheelEntryGroupName(entry)
            local label = name
            if groupName ~= "" then label = name .. "\n" .. ZO_NORMAL_TEXT:Colorize(groupName) end
            local icon = L:WheelEntryIcon(entry)
            self.menu:AddEntry(label, icon, icon, function() RunEntry(entry) end, { slotNum = slot, name = label })
        else
            self.menu:AddEntry(ZO_UTILITY_SLOT_EMPTY_STRING, ZO_UTILITY_SLOT_EMPTY_TEXTURE, ZO_UTILITY_SLOT_EMPTY_TEXTURE, nil, { slotNum = slot })
        end
    end
    if self.previousCategoryControl then self.previousCategoryControl:SetHidden(false) end
    if self.nextCategoryControl then self.nextCategoryControl:SetHidden(false) end
    self:RefreshCategories()
end

local function Install()
    local class = rawget(_G, "ZO_UtilityWheel_Shared")
    if type(class) ~= "table" or W.installed then return end
    if type(class.GetHotbarCategory) ~= "function" then return end
    W.installed = true
    original.GetHotbarCategory = class.GetHotbarCategory

    function class:GetHotbarCategory()
        local list = List(self)
        return list[CurrentIndex(self, list)]
    end

    function class:GetNextHotbarCategoryIndex()
        local list = List(self)
        return CurrentIndex(self, list) % #list + 1
    end

    function class:GetPreviousHotbarCategoryIndex()
        local list = List(self)
        local index = CurrentIndex(self, list) - 1
        if index < 1 then index = #list end
        return index
    end

    function class:GetNextHotbarCategory()
        return List(self)[self:GetNextHotbarCategoryIndex()]
    end

    function class:GetPreviousHotbarCategory()
        return List(self)[self:GetPreviousHotbarCategoryIndex()]
    end

    ZO_PreHook(class, "PopulateMenu", function(self)
        if self:GetHotbarCategory() ~= CATEGORY then return false end
        Populate(self)
        return true
    end)
end

function L:WheelRefresh()
    cacheList = nil
    lastTitle = nil
end

Install()

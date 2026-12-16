-- SurvivalMode_Tooltips.lua
-- Adds a marker line to item tooltips for food, drink and potions that count
-- for hunger / thirst / curing sickness right now:
--   [icon] Restores hunger | Restores thirst | Cures sickness   (pink by default, configurable)
--   [icon] No held meals/potions left ...                       (grey)
-- Items without a crafted/bought credit get no marker.
--
-- Where it hooks (found at runtime, all guarded): every Layout*Item* method on
-- the gamepad tooltip classes / ZO_Tooltip / GAMEPAD_TOOLTIPS, plus the keyboard
-- ItemTooltip:SetBagItem. See /survivaltooltips probe.
-- The hooked methods can call each other (LayoutBagItem -> LayoutItem), so a
-- depth counter makes sure only the OUTERMOST call adds the marker - never two.

SurvivalMode = SurvivalMode or {}
local RN = SurvivalMode

local Tooltips = {}
RN.Tooltips = Tooltips

local ICON_PATH = "SurvivalMode/textures/icons/"
local function Icon(name, size)
    size = size or 24
    return string.format("|t%d:%d:%s%s.dds|t", size, size, ICON_PATH, name)
end

local CATEGORY = {
    food   = { icon = "Hunger", good = "Restores hunger",  empty = "No held meals left" },
    drink  = { icon = "Thirst", good = "Restores thirst",  empty = "No held drinks left" },
    potion = { icon = "Potion", good = "Cures sickness",   empty = "No held potions left" },
}

-- Marker text for an item link, or nil when the item gets no marker.
function Tooltips.GetMarkerText(itemLink)
    local sv = RN.SavedVars
    if not sv or sv.settings.showTooltipMarkers == false or sv.settings.masterEnabled == false then return nil end
    if not RN.Food or not itemLink or itemLink == "" then return nil end

    local category, state = RN.Food.GetItemStatus(sv, itemLink)
    local info = category and CATEGORY[category]
    if not info then return nil end

    if state == "usable" then
        local c = sv.settings.tooltipMarkerColor or { r = 1.0, g = 0.41, b = 0.71 }
        local function Byte(v) return math.max(0, math.min(255, math.floor((v or 0) * 255 + 0.5))) end
        local hex = string.format("%02X%02X%02X", Byte(c.r), Byte(c.g), Byte(c.b))
        return Icon(info.icon) .. " |c" .. hex .. info.good .. "|r"
    elseif state == "held" then
        return Icon(info.icon) .. " |c9A9A9A" .. info.empty .. " - refills when you next craft or buy|r"
    end
    return nil
end

local _debug = false
local function Dbg(fmt, ...)
    if _debug and CHAT_SYSTEM then
        CHAT_SYSTEM:AddMessage("|c88CCFF[Survival Mode tooltips]|r " .. string.format(fmt, ...))
    end
end

-- Gamepad tooltip objects are sometimes a scroll-tooltip wrapper that holds the
-- real ZO_Tooltip in .tooltip. Return the object that can take sections.
local function ResolveTooltip(t)
    if not t then return nil end
    if t.AcquireSection and t.AddSection then return t end
    if type(t.tooltip) == "table" and t.tooltip.AcquireSection then return t.tooltip end
    return t
end

local function AddMarker(tooltip, text)
    tooltip = ResolveTooltip(tooltip)
    if not tooltip or not text then return false end
    local ok, err = pcall(function()
        if tooltip.AcquireSection and tooltip.GetStyle and tooltip.AddSection then
            local section = tooltip:AcquireSection(tooltip:GetStyle("bodySection"))
            section:AddLine(text, tooltip:GetStyle("bodyDescription"))
            tooltip:AddSection(section)
        elseif tooltip.AddLine then
            tooltip:AddLine(text, "", 1, 1, 1)
        else
            error("tooltip object has neither AddSection nor AddLine")
        end
    end)
    if not ok then Dbg("AddMarker failed: %s", tostring(err)) end
    return ok
end

local _depth = 0

-- Link from the method's arguments (after any leading tooltipType): either an
-- item link string, or bagId + slotIndex.
local function LinkFromArgs(a, b)
    if type(a) == "string" and a:find("|H", 1, true) then return a end
    if type(a) == "number" and type(b) == "number" then
        local ok, link = pcall(GetItemLink, a, b)
        if ok and link and link ~= "" then return link end
    end
    return nil
end

-- Replaces obj[name] with a wrapper that runs the original and then, if it was
-- the outermost hooked call, adds the marker. `resolve(...)` returns the
-- tooltip and the item link from the method's arguments.
local function Wrap(obj, name, resolve)
    if not obj then return false end
    local ok, original = pcall(function() return obj[name] end)
    if not ok or type(original) ~= "function" then return false end

    obj[name] = function(...)
        _depth = _depth + 1
        local results = { pcall(original, ...) }
        _depth = _depth - 1
        if not results[1] then error(results[2], 0) end   -- depth is restored; pass the error on

        if _depth == 0 then
            local args = { ... }
            local ok2, err2 = pcall(function()
                local tooltip, link = resolve(unpack(args, 1, 8))
                local text = Tooltips.GetMarkerText(link)
                Dbg("%s  link=%s  marker=%s", name, tostring(link), tostring(text ~= nil))
                AddMarker(tooltip, text)
            end)
            if not ok2 then Dbg("%s hook error: %s", name, tostring(err2)) end
        end
        return unpack(results, 2)
    end
    return true
end

local _initialized = false
local _hooked = {}
local _classes = {}      -- class table -> label, for the probe command

local function ClassOf(obj)
    local mt = obj and getmetatable(obj)
    if not mt then return nil end
    return type(mt.__index) == "table" and mt.__index or mt
end

local function LayoutItemNames(class)
    local names = {}
    for name, fn in pairs(class) do
        if type(name) == "string" and type(fn) == "function" and name:find("^Layout") and name:find("Item") then
            names[#names + 1] = name
        end
    end
    table.sort(names)
    return names
end

-- Hooks every Layout*Item* method found on a class, whatever this client calls
-- them. The marker is only ever added when an item link can be read from the
-- arguments, so unrelated tooltips are left alone.
local function HookClass(class, label, resolve)
    if type(class) ~= "table" or _classes[class] then return end
    _classes[class] = label
    for _, name in ipairs(LayoutItemNames(class)) do
        if Wrap(class, name, resolve) then table.insert(_hooked, label .. ":" .. name) end
    end
end

-- ── Item name color (gamepad lists) ─────────────────────────────────────────
-- Items that count right now ("usable") get their NAME drawn in the highlight
-- color in gamepad item lists. Two guarded hooks, because it depends on which
-- of them this client's list code goes through:
--   ZO_SharedGamepadEntryLabelSetup(label, data, selected)  -> recolors the label
--   ZO_GamepadEntryData:GetNameColor(selected)               -> returns our color
local function HighlightColor()
    local sv = RN.SavedVars
    local c = (sv and sv.settings.tooltipMarkerColor) or { r = 1.0, g = 0.41, b = 0.71 }
    return c.r, c.g, c.b
end

local function IsUsableEntry(entry)
    local sv = RN.SavedVars
    if not sv or not RN.Food or type(entry) ~= "table" then return false end
    if sv.settings.colorItemNames == false or sv.settings.masterEnabled == false then return false end
    local bagId, slotIndex = entry.bagId, entry.slotIndex
    if type(bagId) ~= "number" or type(slotIndex) ~= "number" then return false end
    -- Per slot, not per item type: only the stacks your held meals can actually
    -- cover are highlighted (see Food.GetUsableSlots).
    return RN.Food.IsSlotUsable(sv, bagId, slotIndex)
end

local function HookNameColor()
    local n = 0
    local labelSetup = rawget(_G, "ZO_SharedGamepadEntryLabelSetup")
    if type(labelSetup) == "function" then
        _G.ZO_SharedGamepadEntryLabelSetup = function(label, data, ...)
            local r1, r2, r3 = labelSetup(label, data, ...)
            pcall(function()
                if label and label.SetColor and IsUsableEntry(data) then
                    local r, g, b = HighlightColor()
                    label:SetColor(r, g, b, 1)
                    Dbg("name colored via label setup")
                end
            end)
            return r1, r2, r3
        end
        n = n + 1
        table.insert(_hooked, "ZO_SharedGamepadEntryLabelSetup")
    end

    local class = rawget(_G, "ZO_GamepadEntryData")
    if type(class) == "table" and type(class.GetNameColor) == "function" and type(ZO_ColorDef) == "table" then
        local original = class.GetNameColor
        class.GetNameColor = function(self, ...)
            local result = original(self, ...)
            local ok, color = pcall(function()
                if IsUsableEntry(self) then
                    local r, g, b = HighlightColor()
                    return ZO_ColorDef:New(r, g, b, 1)
                end
            end)
            if ok and color then return color end
            return result
        end
        n = n + 1
        table.insert(_hooked, "ZO_GamepadEntryData:GetNameColor")
    end
    return n
end

function Tooltips.Initialize()
    if _initialized then return end

    -- (self, itemLink, ...) or (self, bagId, slotIndex, ...)
    local direct = function(self, a, b) return self, LinkFromArgs(a, b) end
    -- (self, tooltipType, itemLink, ...) or (self, tooltipType, bagId, slotIndex, ...)
    local viaType = function(self, tooltipType, a, b)
        local t = self.GetTooltip and self:GetTooltip(tooltipType)
        return t, LinkFromArgs(a, b)
    end

    -- the actual gamepad tooltip objects, and the classes they are built from
    if GAMEPAD_TOOLTIPS and GAMEPAD_TOOLTIPS.GetTooltip then
        for _, tt in ipairs({ GAMEPAD_LEFT_TOOLTIP, GAMEPAD_RIGHT_TOOLTIP, GAMEPAD_MOVABLE_TOOLTIP }) do
            local ok, obj = pcall(GAMEPAD_TOOLTIPS.GetTooltip, GAMEPAD_TOOLTIPS, tt)
            if ok and obj then
                HookClass(ClassOf(obj), "tooltip", direct)
                if type(obj.tooltip) == "table" then HookClass(ClassOf(obj.tooltip), "tooltip.inner", direct) end
            end
        end
    end
    HookClass(ZO_Tooltip, "ZO_Tooltip", direct)
    HookClass(ClassOf(GAMEPAD_TOOLTIPS), "GAMEPAD_TOOLTIPS", viaType)

    -- keyboard UI
    if Wrap(ItemTooltip, "SetBagItem", direct) then table.insert(_hooked, "ItemTooltip:SetBagItem") end

    HookNameColor()

    Tooltips.hookedCount = #_hooked
    _initialized = #_hooked > 0
end

-- /survivaltooltips        -> status report
-- /survivaltooltips debug  -> toggle per-tooltip logging to chat (hover an item to see it)
-- /survivaltooltips probe  -> list the item-layout methods this client has on the tooltip classes
SLASH_COMMANDS["/survivaltooltips"] = function(args)
    local say = function(m) CHAT_SYSTEM:AddMessage("|c88CCFF[Survival Mode tooltips]|r " .. m) end
    args = tostring(args or ""):lower()
    if args:find("debug") then
        _debug = not _debug
        say("debug logging " .. (_debug and "ON - hover an item" or "OFF"))
        return
    end
    if args:find("probe") then
        say("GAMEPAD_TOOLTIPS: " .. tostring(GAMEPAD_TOOLTIPS ~= nil) .. "  ZO_Tooltip: " .. tostring(ZO_Tooltip ~= nil))
        say("ZO_SharedGamepadEntryLabelSetup: " .. tostring(type(rawget(_G, "ZO_SharedGamepadEntryLabelSetup")) == "function")
            .. "  ZO_GamepadEntryData:GetNameColor: "
            .. tostring(type(ZO_GamepadEntryData) == "table" and type(ZO_GamepadEntryData.GetNameColor) == "function"))
        for class, label in pairs(_classes) do
            say(label .. ": " .. table.concat(LayoutItemNames(class), ", "))
        end
        return
    end
    local sv = RN.SavedVars
    say("hooks installed (" .. #_hooked .. "): " .. (#_hooked > 0 and table.concat(_hooked, ", ") or "NONE"))
    if sv then
        say(string.format("showTooltipMarkers=%s  masterEnabled=%s  craftedOnlyEnabled=%s  craftedOnlyCharacter='%s'",
            tostring(sv.settings.showTooltipMarkers), tostring(sv.settings.masterEnabled),
            tostring(sv.settings.craftedOnlyEnabled), tostring(sv.settings.craftedOnlyCharacter)))
        if RN.Food and RN.Food.IsRuleActive then
            say("food/drink rule active for this character: " .. tostring(RN.Food.IsRuleActive(sv)))
        end
    end
end

EVENT_MANAGER:RegisterForEvent("SurvivalMode_TooltipsInit", EVENT_PLAYER_ACTIVATED, function() Tooltips.Initialize() end)

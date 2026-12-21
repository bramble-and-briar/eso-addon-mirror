-- BSD Zero Clause License
--
-- Copyright (C) 2026 flyingparchment
--
-- Permission to use, copy, modify, and/or distribute this software for any
-- purpose with or without fee is hereby granted.
--
-- THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
-- WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
-- MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
-- ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
-- WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
-- ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
-- OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

local NAME = "LFDeconstructor"
local UI = LibLFCrafting.UI
local Button, SetButton = UI.Button, UI.SetButton
local HEIGHT = 690

local scene = UNIVERSAL_DECONSTRUCTION_KEYBOARD_SCENE
local stock = UNIVERSAL_DECONSTRUCTION
local settings, view, session, hidden
local ShowAddon, RestoreStock, WatchBank

local function CanShow()
    return scene:IsShowing() and not IsInGamepadPreferredMode()
        and GetCraftingInteractionMode() == CRAFTING_INTERACTION_MODE_UNIVERSAL_DECONSTRUCTION
end

local function SelectTab(tab)
    session.tab = tab
    for key, button in pairs(view.tabs) do SetButton(button, key == tab) end
end

local function SetTab(tab)
    if not session or session.pending then return end
    local previous = session.tab
    SelectTab(tab)
    if tab == "enchantments" then
        session.queued = nil
        view.gear:Hide()
        view.extraction:Show()
    else
        if previous == "enchantments" then view.extraction:Hide() end
        view.gear:Show(tab)
    end
end

local function Finish(message, keepSelection)
    if not session or not session.pending then return end
    session.pending = nil
    SetButton(view.default, false, true)
    if session.tab == "enchantments" then
        view.extraction:Finish(message, not keepSelection)
    else
        view.gear:Finish(message)
    end
end

local function BeginRequest()
    local request = {}
    session.pending = request
    SetButton(view.default, false, false)
    zo_callLater(function()
        if session and session.pending == request then
            Finish("No result received. Check your inventory.")
        end
    end, 20000)
end

local function CreateView()
    view = UI.StationFrame({
        name = NAME, settings = settings, minHeight = HEIGHT, title = "Deconstruction",
        stock = stock, backWidth = 192,
        onReturn = ShowAddon, onDefault = RestoreStock,
    })

    local root = view.root

    local x = 24
    for _, tab in ipairs({
        { "all", "All", 80 }, { "weapons", "Weapons", 127 }, { "armor", "Armor", 117 },
        { "jewelry", "Jewelry", 131 }, { "enchantments", "Glyphs", 110 },
    }) do
        local key, label, width = unpack(tab)
        view.tabs[key] = Button(root, x, 80, width, 32, label, function()
            SetTab(key)
        end, ZO_GetUniversalDeconstructionFilterType(key).iconUp)
        x = x + width + 7
    end

    if UI.StyleTabs then UI.StyleTabs(view) end

    local function Pending() return session and session.pending end
    local function Bank() return settings.bank end
    local function SetBank(value)
        settings.bank = value
        WatchBank(value)
    end
    view.gear = LibLFCrafting.Deconstruction.Create({
        parent = root, name = NAME,
        active = function() return session and session.tab ~= "enchantments" and CanShow() end,
        pending = Pending, bank = Bank, setBank = SetBank, begin = BeginRequest,
        failed = Finish,
        cancelRefresh = function() session.queued = nil end,
        flushRefresh = function() if session.queued then session.queued() end end,
        reset = function()
            view.extraction:Hide(true)
            SelectTab("all")
        end,
    })
    view.extraction = LibLFCrafting.Extraction.Create({
        parent = root, name = NAME,
        typeSelector = UI.GlyphTypeSelector,
        active = function() return session and session.tab == "enchantments" and CanShow() end,
        pending = Pending, bank = Bank, setBank = SetBank, begin = BeginRequest,
        failed = function(message) Finish(message, true) end,
        eligible = function(bag, slot)
            local shared = ZO_UniversalDeconstructionPanel_Shared
            return shared.IsDeconstructableBagItem(bag, slot) and shared.DoesItemPassFilter(bag, slot)
                and CanItemBeDeconstructed(bag, slot, CRAFTING_TYPE_ENCHANTING)
        end,
    })
end

local function ScheduleRefresh()
    if not session or session.queued or session.pending then return end
    local function RunRefresh()
        if not session or session.queued ~= RunRefresh then return end
        session.queued = nil
        if session.pending then return end
        if session.tab == "enchantments" then view.extraction:Refresh() else view.gear:Refresh() end
    end
    session.queued = RunRefresh
    zo_callLater(RunRefresh, 100)
end

local function WatchBag(bag, enable)
    local namespace = NAME .. "Bag" .. bag
    for _, event in ipairs({ EVENT_INVENTORY_SINGLE_SLOT_UPDATE, EVENT_INVENTORY_SLOT_LOCKED, EVENT_INVENTORY_SLOT_UNLOCKED }) do
        if enable then
            EVENT_MANAGER:RegisterForEvent(namespace, event, ScheduleRefresh)
            EVENT_MANAGER:AddFilterForEvent(namespace, event, REGISTER_FILTER_BAG_ID, bag)
        else
            EVENT_MANAGER:UnregisterForEvent(namespace, event)
        end
    end
end

WatchBank = function(enable)
    WatchBag(BAG_BANK, enable)
    WatchBag(BAG_SUBSCRIBER_BANK, enable)
end

local function WatchInventory(enable)
    WatchBag(BAG_BACKPACK, enable)
    if settings.bank then WatchBank(enable) end
    if enable then
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INVENTORY_FULL_UPDATE, ScheduleRefresh)
    else
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_INVENTORY_FULL_UPDATE)
    end
end

-- Leave the universal scene and its panel in place so ESO's OnShown,
-- skill bars, crafting results and other addons still see the interaction.
local function HideStock()
    if hidden then return end
    local panel = stock.deconstructionPanel
    -- The gold divider and tab bar are siblings in ZO_CraftingModeMenu.
    local modeMenu = stock.control:GetNamedChild("ModeMenu") or stock.modeBar
    hidden = { controls = {} }
    for _, control in ipairs({ modeMenu, panel.inventory.control, panel.slotContainer }) do
        if not control:IsControlHidden() then
            hidden.controls[#hidden.controls + 1] = control
            control:SetHidden(true)
        end
    end
    if scene:HasFragment(RIGHT_PANEL_BG_FRAGMENT) then
        hidden.background = true
        scene:RemoveFragment(RIGHT_PANEL_BG_FRAGMENT)
    end
    if KEYBIND_STRIP:HasKeybindButtonGroup(stock.keybindStripDescriptor) then
        hidden.keybinds = true
        KEYBIND_STRIP:RemoveKeybindButtonGroup(stock.keybindStripDescriptor)
    end
end

local function Close()
    if session then
        view.extraction:Hide(true)
        session = nil
        WatchInventory(false)
        view.gear:Hide(true)
        view.root:SetHidden(true)
    end
    view.back:SetHidden(true)
end

RestoreStock = function()
    Close()
    if not hidden then return end
    for _, control in ipairs(hidden.controls) do control:SetHidden(false) end
    if hidden.background and not scene:HasFragment(RIGHT_PANEL_BG_FRAGMENT) then
        scene:AddFragment(RIGHT_PANEL_BG_FRAGMENT)
    end
    if scene:IsShowing() then
        if hidden.keybinds and not KEYBIND_STRIP:HasKeybindButtonGroup(stock.keybindStripDescriptor) then
            KEYBIND_STRIP:AddKeybindButtonGroup(stock.keybindStripDescriptor)
        end
        stock.deconstructionPanel.inventory:PerformFullRefresh()
        view.back:SetHidden(not CanShow())
    end
    hidden = nil
end

ShowAddon = function()
    if session or not CanShow() then return end
    HideStock()
    stock.deconstructionPanel:ClearSelections()
    view.back:SetHidden(true)
    view.fit()
    session = {}
    SetButton(view.default, false, true)
    SetTab("all")
    WatchInventory(true)
    view.root:SetHidden(false)
end

local function LoadSettings()
    settings = ZO_SavedVars:NewCharacterIdSettings(NAME .. "SavedVariables", 1, nil, {})
    if type(settings.height) ~= "number" or not (settings.height >= HEIGHT and settings.height < math.huge) then
        settings.height = HEIGHT
    end
    if type(settings.position) ~= "table" then settings.position = {} end
    for _, axis in ipairs({ "x", "y" }) do
        local value = settings.position[axis]
        if type(value) ~= "number" or not (math.abs(value) < math.huge) then settings.position[axis] = nil end
    end
    if type(settings.bank) ~= "boolean" then settings.bank = false end
end

local function RegisterCallbacks()
    scene:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_SHOWING then
            if CanShow() then HideStock() end
        elseif state == SCENE_SHOWN then
            if CanShow() then ShowAddon() else RestoreStock() end
        elseif state == SCENE_HIDING then
            Close()
        elseif state == SCENE_HIDDEN then
            RestoreStock()
        end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SCREEN_RESIZED, view.fit)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function()
        if IsInGamepadPreferredMode() then
            RestoreStock()
        elseif CanShow() then
            ShowAddon()
        end
    end)
    CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStarted", function()
        view.gear:UpdateAction()
        view.extraction:UpdateAction()
    end)
    CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStopped", ScheduleRefresh)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_COMPLETED, function() Finish() end)
    EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_CRAFT_COMPLETED, REGISTER_FILTER_IS_IN_GAMEPAD_PREFERRED_MODE, false)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_FAILED, function(_, result)
        if session and session.pending then Finish(GetString("SI_TRADESKILLRESULT", result), true) end
    end)
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    LoadSettings()
    CreateView()
    RegisterCallbacks()
end)

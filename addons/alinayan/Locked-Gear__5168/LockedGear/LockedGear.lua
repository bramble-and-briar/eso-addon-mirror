-- Locked Gear 1.5.3 | alinayan
-- AI-assisted Lua and icons. List filtering via LibFilters-3.0.
local NAME = "LockedGear"
local ID = "AlinayanLockedGear"
local TAG = "LockedGear_Visibility" -- Public integration tag used by TCL.
local lib, saved, active, button, icon, tooltipOwner
local labels = {
    en = {"Hide locked items", "Show locked items"},
    ru = {"Скрыть заблокированные предметы", "Показать заблокированные предметы"},
    de = {"Gesperrte Gegenstände ausblenden", "Gesperrte Gegenstände anzeigen"},
    fr = {"Masquer les objets verrouillés", "Afficher les objets verrouillés"},
    es = {"Ocultar objetos bloqueados", "Mostrar objetos bloqueados"},
    ja = {"ロック中のアイテムを非表示にする", "ロック中のアイテムを表示する"},
    zh = {"隐藏已锁定的物品", "显示已锁定的物品"},
    pl = {"Ukryj zablokowane przedmioty", "Pokaż zablokowane przedmioty"},
    pt = {"Ocultar itens bloqueados", "Mostrar itens bloqueados"},
}
labels.jp, labels.cn, labels.br = labels.ja, labels.zh, labels.pt

-- LibFilters provides slot data for inventory lists and two numbers for crafting.
-- Always allow unknown rows and equipped items. Never change bag APIs or slot data.
local function Visible(row, slot)
    if saved.showLocked or not active or IsInGamepadPreferredMode() then return true end
    local bag = row
    if type(row) == "table" then
        bag, slot = row.bagId, row.slotIndex
    end
    if type(bag) ~= "number" or type(slot) ~= "number" or bag < 0
        or slot < 0 or bag == BAG_WORN or bag == BAG_COMPANION_WORN then return true end
    return not IsItemPlayerLocked(bag, slot)
end

local function Sync()
    if not active then return end
    local registered = lib:IsFilterRegistered(TAG, active)
    if saved.showLocked then
        if registered then lib:UnregisterFilter(TAG, active) end
    elseif not registered then
        lib:RegisterFilter(TAG, active, Visible)
    end
    lib:RequestUpdate(active)
end

local function ClearHint()
    if tooltipOwner then
        ClearTooltip(InformationTooltip)
        tooltipOwner = nil
    end
end

local function Hint(self)
    tooltipOwner = self
    local language = string.lower(GetCVar("language.2")):sub(1, 2)
    local text = labels[language] or labels.en
    InitializeTooltip(InformationTooltip, self, BOTTOM, 0, 3)
    SetTooltipText(InformationTooltip, text[saved.showLocked and 1 or 2])
end

local function Paint()
    icon:SetTexture(saved.showLocked and "LockedGear/textures/lock_plus.dds"
        or "LockedGear/textures/lock_minus.dds")
    if tooltipOwner then Hint(button) end
end

local function Toggle()
    saved.showLocked = not saved.showLocked
    Paint()
    Sync()
end

local function Close()
    ClearHint()
    button:SetHidden(true)
    if active and lib:IsFilterRegistered(TAG, active) then
        lib:UnregisterFilter(TAG, active)
    end
    active = nil
end

-- Sales, laundering, deposits, mail and trades all use the backpack.
-- Resolve the active list again after the scene has finished laying out.
local function Anchor(kind)
    if active ~= kind then return end
    local panel, search, tabs
    if kind == LF_BANK_WITHDRAW then
        panel = ZO_PlayerBank
        search = ZO_PlayerBankSearchBox or ZO_PlayerBankSearchFiltersTextSearchBox
        tabs = ZO_PlayerBankTabs
    elseif kind == LF_GUILDBANK_WITHDRAW then
        panel = ZO_GuildBank
    elseif kind == LF_HOUSE_BANK_WITHDRAW then
        panel = ZO_HouseBank
    elseif kind == LF_FURNITURE_VAULT_WITHDRAW then
        panel = ZO_FurnitureVault
    elseif kind == LF_RETRAIT or kind == LF_SMITHING_IMPROVEMENT or kind == LF_JEWELRY_IMPROVEMENT then
        local craft = kind == LF_RETRAIT and ZO_RETRAIT_KEYBOARD or SMITHING.improvementPanel
        panel = craft and ((craft.inventory and craft.inventory.control) or craft.control)
    else
        panel = ZO_PlayerInventory
        search = ZO_PlayerInventorySearchBox or ZO_PlayerInventorySearchFiltersTextSearchBox
        tabs = ZO_PlayerInventoryTabs
    end
    if panel then
        search = search or panel:GetNamedChild("SearchBox") or panel:GetNamedChild("SearchFiltersTextSearchBox")
        tabs = tabs or panel:GetNamedChild("Tabs")
    end
    button:ClearAnchors()
    button:SetParent(panel or GuiRoot)
    if kind == LF_INVENTORY and ZO_PlayerInventorySearchBox then
        button:SetAnchor(CENTER, ZO_PlayerInventorySearchBox, BOTTOMLEFT, 8, 75)
        return
    end
    local sx = search and search:GetLeft()
    local tx = tabs and tabs:GetLeft()
    if tx and tabs:GetWidth() > 0 and not tabs:IsHidden() then
        local left = panel and panel:GetLeft()
        if not sx or search:IsHidden() then sx = left end
        local x = (sx or tx) + 8
        if left and panel:GetWidth() >= 40 then
            x = math.max(left + 20, math.min(x, left + panel:GetWidth() - 20))
        end
        button:SetAnchor(CENTER, tabs, LEFT, x - tx, 0)
    elseif search and not search:IsHidden() then
        button:SetAnchor(CENTER, search, BOTTOMLEFT, 8, 75)
    elseif panel then
        button:SetAnchor(CENTER, panel, TOPLEFT, 22, 24)
    else
        button:SetAnchor(RIGHT, GuiRoot, RIGHT, -60, -160)
    end
end

local function Open(kind)
    Close()
    if IsInGamepadPreferredMode() then return end
    active = kind
    Anchor(kind)
    if kind ~= LF_INVENTORY then
        zo_callLater(function() Anchor(kind) end, 50)
    end
    Paint()
    button:SetHidden(false)
    Sync()
end

local function Watch(kind)
    local shown = lib:RegisterCallbackName(ID, kind, true, false)
    local hidden = lib:RegisterCallbackName(ID, kind, false, false)
    CALLBACK_MANAGER:RegisterCallback(shown, function(_, _, _, gamepad)
        if not gamepad then Open(kind) end
    end)
    CALLBACK_MANAGER:RegisterCallback(hidden, function()
        -- A previous tab can finish hiding after the next one has opened.
        if active == kind then Close() end
    end)
end

local function Initialize(_, name)
    if name ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ID, EVENT_ADD_ON_LOADED)
    lib = LibFilters3
    lib:InitializeLibFilters()
    saved = ZO_SavedVars:NewAccountWide("LockedGearToggleSaved", 1, nil,
        { showLocked = true }, GetWorldName())
    -- Keep legacy UI names when available. Do not overwrite another add-on.
    local prefix = (LockedGearButton or LockedGearButtonIcon) and ID or NAME
    button = WINDOW_MANAGER:CreateControl(prefix .. "Button", ZO_PlayerInventory, CT_BUTTON)
    button:SetHidden(true)
    button:SetDimensions(38, 38)
    button:SetMouseEnabled(true)
    button:SetHandler("OnClicked", Toggle)
    button:SetHandler("OnMouseEnter", Hint)
    button:SetHandler("OnMouseExit", ClearHint)
    icon = WINDOW_MANAGER:CreateControl(prefix .. "ButtonIcon", button, CT_TEXTURE)
    icon:SetDimensions(34, 34)
    icon:SetAnchor(CENTER, button, CENTER, 0, 0)
    Paint()
    for _, kind in ipairs({
        LF_INVENTORY, LF_BANK_DEPOSIT, LF_BANK_WITHDRAW,
        LF_GUILDBANK_DEPOSIT, LF_GUILDBANK_WITHDRAW,
        LF_HOUSE_BANK_DEPOSIT, LF_HOUSE_BANK_WITHDRAW,
        LF_FURNITURE_VAULT_DEPOSIT, LF_FURNITURE_VAULT_WITHDRAW,
        LF_VENDOR_SELL, LF_GUILDSTORE_SELL, LF_FENCE_SELL, LF_FENCE_LAUNDER,
        LF_MAIL_SEND, LF_TRADE, LF_SMITHING_IMPROVEMENT, LF_JEWELRY_IMPROVEMENT,
        LF_RETRAIT,
    }) do Watch(kind) end
    EVENT_MANAGER:RegisterForEvent(ID, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED,
        function(_, gamepad) if gamepad then Close() end end)
    if SLASH_COMMANDS["/lgt"] == nil then
        SLASH_COMMANDS["/lgt"] = Toggle
    end
end
EVENT_MANAGER:RegisterForEvent(ID, EVENT_ADD_ON_LOADED, Initialize)

AlinayanTinyCompanionLocker = { version = "1.0.1" }
local A = AlinayanTinyCompanionLocker
local EVENT_NAMESPACE = "AlinayanTinyCompanionLocker"
local translations = {
    en = {lock="Lock (TCL)", unlock="Unlock (TCL)", locked="Item locked", unlocked="Item unlocked", blocked="Unlock this item first.", count="locks"},
    ru = {lock="Заблокировать (TCL)", unlock="Разблокировать (TCL)", locked="Предмет заблокирован", unlocked="Блокировка снята", blocked="Сначала разблокируйте предмет.", count="замки"},
    de = {lock="Sperren (TCL)", unlock="Entsperren (TCL)", locked="Gegenstand gesperrt", unlocked="Gegenstand entsperrt", blocked="Entsperre zuerst diesen Gegenstand.", count="Sperren"},
    fr = {lock="Verrouiller (TCL)", unlock="Déverrouiller (TCL)", locked="Objet verrouillé", unlocked="Objet déverrouillé", blocked="Déverrouillez d’abord cet objet.", count="verrous"},
    es = {lock="Bloquear (TCL)", unlock="Desbloquear (TCL)", locked="Objeto bloqueado", unlocked="Objeto desbloqueado", blocked="Desbloquea primero este objeto.", count="bloqueos"},
    jp = {lock="ロック (TCL)", unlock="ロック解除 (TCL)", locked="アイテムをロックしました", unlocked="アイテムのロックを解除しました", blocked="先にこのアイテムのロックを解除してください。", count="ロック数"},
    zh = {lock="锁定 (TCL)", unlock="解锁 (TCL)", locked="物品已锁定", unlocked="物品已解锁", blocked="请先解锁此物品。", count="锁定数量"},
}
local rows = setmetatable({}, {__mode="k"})
local function key(bag, slot)
    if type(bag) ~= "number" or type(slot) ~= "number" then return end
    if GetItemActorCategory(bag, slot) ~= GAMEPLAY_ACTOR_CATEGORY_COMPANION then return end
    if GetItemLink(bag, slot) == "" then return end
    local id = GetItemUniqueId(bag, slot)
    if not id then return end
    local s = Id64ToString(id)
    if s ~= "0" and s ~= "" then return s end
end
function A.IsLocked(bag, slot)
    local k = key(bag, slot)
    return k ~= nil and A.saved ~= nil and A.saved.locks[k] == true
end
local function getSlot(control)
    if not control then return end
    return ZO_Inventory_GetBagAndIndex(control)
end
local function warn()
    d("TCL: " .. A.text.blocked)
end
local function refresh()
    for row, data in pairs(rows) do
        if not row:IsHidden() then ZO_UpdateStatusControlIcons(row, data) end
    end
end
local function menu(control, actions)
    local bag, slot = getSlot(control)
    local k = key(bag, slot)
    if not k then return end
    actions:AddCustomSlotAction(A.saved.locks[k] and SI_ALINAYAN_TINY_COMPANION_LOCKER_UNLOCK or SI_ALINAYAN_TINY_COMPANION_LOCKER_LOCK, function()
        local b, s = getSlot(control)
        if key(b, s) ~= k then return end
        A.saved.locks[k] = not A.saved.locks[k] or nil
        refresh()
        if A.RefreshLockedGear then A.RefreshLockedGear() end
        d("TCL: " .. (A.saved.locks[k] and A.text.locked or A.text.unlocked))
    end, "")
end
local function init(_, name)
    if name ~= "TCL" then return end
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAMESPACE, EVENT_ADD_ON_LOADED)
    A.text = translations[GetCVar("language.2")] or translations.en
    ZO_CreateStringId("SI_ALINAYAN_TINY_COMPANION_LOCKER_LOCK", A.text.lock)
    ZO_CreateStringId("SI_ALINAYAN_TINY_COMPANION_LOCKER_UNLOCK", A.text.unlock)
    A.saved = ZO_SavedVars:NewAccountWide("TCLSavedVariables", 1, nil, {locks={}}, GetWorldName())
    if A.InitLockedGearBridge then A.InitLockedGearBridge() end
    LibCustomMenu:RegisterContextMenu(menu, LibCustomMenu.CATEGORY_LATE)
    do
        SecurePostHook("ZO_UpdateStatusControlIcons", function(row, data)
            if not row or not data then return end
            rows[row] = data
            if A.IsLocked(data.bagId, data.slotIndex) and not data.isPlayerLocked then
                local status = row:GetNamedChild("StatusTexture")
                if status and ZO_KEYBOARD_LOCKED_ICON then
                    status:AddIcon(ZO_KEYBOARD_LOCKED_ICON)
                    status:Show()
                end
            end
        end)
    end
    -- Guard stock keyboard slot actions at the UI boundary, not protected APIs.
    do
        local original = ZO_InventorySlotActions.AddSlotAction
        ZO_InventorySlotActions.AddSlotAction = function(self, actionId, callback, ...)
            if actionId == SI_ITEM_ACTION_SELL or actionId == SI_ITEM_ACTION_DESTROY then
                local control = self.m_inventorySlot
                local b, s = getSlot(control)
                local expected = key(b, s)
                if expected then
                    local run = callback
                    callback = function(...)
                        local cb, cs = getSlot(control)
                        if key(cb, cs) ~= expected then warn(); return end
                        if A.IsLocked(cb, cs) then warn(); return end
                        return run(...)
                    end
                end
            end
            return original(self, actionId, callback, ...)
        end
    end
    do
        ZO_PreHook("ZO_InventorySlot_InitiateDestroyItem", function(control)
            local b, s = getSlot(control)
            if A.IsLocked(b, s) then warn(); return true end
            return false
        end)
    end
    SLASH_COMMANDS["/tcl"] = function()
        local n = 0
        for _ in pairs(A.saved.locks) do n = n + 1 end
        d("TCL " .. A.version .. " | " .. A.text.count .. ": " .. n)
    end
end
EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_ADD_ON_LOADED, init)

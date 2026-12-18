local ME = AllinOne
local QoL = ME.QualityOfLife
local Shared = QoL.share

--------------------------------------------------
-- Stay Mounted
--------------------------------------------------
local function MountAllowed()
    local action = GetGameCameraInteractableActionInfo()
    if type(action) ~= "string" or action == "" then return false end
    local sv = Shared.SV()
    for value, key in pairs(Shared.MOUNT_KEYS) do
        if sv[key] and Shared.MOUNT_ACTIONS[value] and action == GetString(Shared.MOUNT_ACTIONS[value]) then return true end
    end
    return false
end

local function BlockInteract()
    if not Shared.SV().qolStayMounted or not IsMounted() then return false end
    return not MountAllowed()
end

function Shared.HookMount()
    if Shared.hooked.mount or not RETICLE then return end
    if type(RETICLE.GetInteractPromptVisible) ~= "function" or type(RETICLE.UpdateInteractText) ~= "function" then return end
    ZO_PreHook(RETICLE, "GetInteractPromptVisible", function()
        return BlockInteract()
    end)
    ZO_PostHook(RETICLE, "UpdateInteractText", function(self)
        if not (self.interact and not self.interact:IsHidden()) then return end
        if not BlockInteract() then return end
        if self.additionalInfo then
            self.additionalInfo:SetHidden(false)
            self.additionalInfo:SetText(Shared.BLOCKED_TEXT)
        end
        if self.interactKeybindButton then
            self.interactKeybindButton:SetEnabled(false)
        end
    end)
    Shared.hooked.mount = true
end

--------------------------------------------------
-- Riding Reminder
--------------------------------------------------
local function RidingLeft()
    if not GetRidingStats then return false end
    local inventory, inventoryMax, stamina, staminaMax, speed, speedMax = GetRidingStats()
    return (inventory or 0) < (inventoryMax or 0)
        or (stamina or 0) < (staminaMax or 0)
        or (speed or 0) < (speedMax or 0)
end

local function Announce(text)
    ME:Chat(ME:ChatPrefix(Shared.RIDING_FEATURE) .. text)
end

function Shared.CurrencyIcon(currency)
    if not currency then return "" end
    local data = rawget(_G, "ZO_CURRENCIES_DATA")
    local entry = type(data) == "table" and data[currency]
    if type(entry) == "table" and type(entry.keyboardTexture) == "string" and entry.keyboardTexture ~= "" then
        return ME:Icon(entry.keyboardTexture)
    end
    local ok, icon = pcall(ZO_Currency_GetPlatformFormattedCurrencyIcon, currency)
    if ok and type(icon) == "string" and icon ~= "" then return icon .. " " end
    return ""
end

function QoL:CheckRiding()
    EVENT_MANAGER:UnregisterForUpdate(Shared.RIDING_NAME)
    if not (Shared.active and Shared.ridingWatch and GetTimeUntilCanBeTrained) or not RidingLeft() then
        Shared.ridingShown = false
        return
    end
    local wait = GetTimeUntilCanBeTrained() or 0
    if wait <= 0 then
        if not Shared.ridingShown then
            Shared.ridingShown = true
            Announce(ME:Icon(Shared.RIDING_ICON) .. "Lesson ready.")
        end
        return
    end
    Shared.ridingShown = false
    EVENT_MANAGER:RegisterForUpdate(Shared.RIDING_NAME, zo_min(wait + 1000, Shared.RIDING_MAX_MS), function()
        QoL:CheckRiding()
    end)
end

local function OnRidingImproved()
    Shared.ridingShown = false
    zo_callLater(function() QoL:CheckRiding() end, 1000)
end

function QoL:WatchRiding(on)
    if on == Shared.ridingWatch then
        if on then self:CheckRiding() end
        return
    end
    Shared.ridingWatch = on
    if on then
        EVENT_MANAGER:RegisterForEvent(Shared.RIDING_NAME, EVENT_RIDING_SKILL_IMPROVEMENT, OnRidingImproved)
        self:CheckRiding()
    else
        EVENT_MANAGER:UnregisterForEvent(Shared.RIDING_NAME, EVENT_RIDING_SKILL_IMPROVEMENT)
        EVENT_MANAGER:UnregisterForUpdate(Shared.RIDING_NAME)
        Shared.ridingShown = false
    end
end

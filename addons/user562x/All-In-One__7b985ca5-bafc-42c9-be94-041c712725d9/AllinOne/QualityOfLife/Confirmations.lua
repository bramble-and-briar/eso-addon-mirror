local ME = AllinOne
local QoL = ME.QualityOfLife
local Shared = QoL.share

--------------------------------------------------
-- Config
--------------------------------------------------
QoL.skipChoices = {
    { name = "Travel", value = "travel" },
    { name = "Logout", value = "logout" },
}

local SKIP_KEYS = { travel = "qolSkipTravel", logout = "qolSkipLogout" }

--------------------------------------------------
-- Skip Travel
--------------------------------------------------
local function CanSkip(pin)
    if not (pin and pin.GetFastTravelNodeIndex) then return false end
    if pin.IsLockedByLinkedCollectible and pin:IsLockedByLinkedCollectible() then return false end
    return type(pin:GetFastTravelNodeIndex()) == "number"
end

local function CanAffordRecall(nodeIndex)
    if not (GetRecallCost and GetRecallCurrency and GetCurrencyAmount) then return true end
    local currency = GetRecallCurrency(nodeIndex)
    return GetRecallCost(nodeIndex) <= GetCurrencyAmount(currency, CURRENCY_LOCATION_CHARACTER)
end

local function TravelNow(nodeIndex, playSound)
    ZO_Dialogs_ReleaseDialog("FAST_TRAVEL_CONFIRM")
    ZO_Dialogs_ReleaseDialog("RECALL_CONFIRM")
    ZO_Dialogs_ReleaseDialog("TRAVEL_TO_HOUSE_CONFIRM")
    if not ME:CallGame("FastTravelToNode", nodeIndex) then return false end
    if playSound then PlaySound(SOUNDS.MAP_WAYSHRINE_TELEPORT) end
    SCENE_MANAGER:ShowBaseScene()
    return true
end

function Shared.HookTravel()
    if Shared.hooked.travel then return end
    local handlers = ZO_MapPin and ZO_MapPin.PIN_CLICK_HANDLERS
    handlers = handlers and handlers[MOUSE_BUTTON_INDEX_LEFT]
    handlers = handlers and handlers[MAP_PIN_TYPE_FAST_TRAVEL_WAYSHRINE]
    if type(handlers) ~= "table" then return end
    local recall, travel = handlers[1], handlers[2]
    if type(recall) ~= "table" or type(travel) ~= "table" then return end
    if type(recall.callback) ~= "function" or type(travel.callback) ~= "function" then return end

    local recallCallback = recall.callback
    local travelCallback = travel.callback

    recall.callback = function(pin, ...)
        if Shared.SV().qolSkipTravel and CanSkip(pin) and GetRecallCooldown then
            local nodeIndex = pin:GetFastTravelNodeIndex()
            local _, premiumTimeLeft = GetRecallCooldown()
            if premiumTimeLeft == 0 and CanAffordRecall(nodeIndex) and TravelNow(nodeIndex, false) then return end
        end
        return recallCallback(pin, ...)
    end

    travel.callback = function(pin, ...)
        if Shared.SV().qolSkipTravel and CanSkip(pin) then
            if TravelNow(pin:GetFastTravelNodeIndex(), true) then return end
        end
        return travelCallback(pin, ...)
    end

    Shared.hooked.travel = true
end

--------------------------------------------------
-- Skip Logout
--------------------------------------------------
function Shared.HookLogout()
    if Shared.hooked.logout then return end
    local ids = ZO_MENU_MAIN_ENTRIES
    if type(ZO_MENU_ENTRIES) ~= "table" or type(ids) ~= "table" or ids.LOG_OUT == nil then return end
    for _, entry in ipairs(ZO_MENU_ENTRIES) do
        local data = entry.data
        if entry.id == ids.LOG_OUT and type(data) == "table" and type(data.activatedCallback) == "function" then
            local original = data.activatedCallback
            data.activatedCallback = function(...)
                if Shared.SV().qolSkipLogout and ME:CallGame("Logout") then return end
                return original(...)
            end
            Shared.hooked.logout = true
            return
        end
    end
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function QoL:ConfirmationOptions()
    local options = {
        {
            type    = "checklist",
            name    = "Skip Confirmations",
            choices = self.skipChoices,
            default = Shared.ChecklistDefault(self.skipChoices, SKIP_KEYS),
            details = function()
                return "Skips the \"Are you sure?\" pop-up when you:\n" .. ME:Bullets({
                       "Travel: travel or recall to a wayshrine",
                       "Logout: log out from the menu",
                   }) .. "\n\nIf you don't have enough " .. ME:GameIcon("gold") .. "gold for a recall, it still asks.\n\n" .. ME:DefaultTip("None")
            end,
            getFunc = function() return Shared.ChecklistGet(QoL.skipChoices, SKIP_KEYS) end,
            setFunc = function(values)
                Shared.ChecklistSet(values, SKIP_KEYS)
                QoL:Refresh()
            end,
        },
    }
    if ME.InstantConfirm then options[#options + 1] = ME.InstantConfirm:Option() end
    return options
end

-- SatchelExchangeQuantityActions.lua: Puts the hold rule (QuantityUtils) on the
-- gamepad vendor's own quantity spinner.
--
-- The game reads the stick and the d-pad every frame and turns them into one
-- OnButtonDown per press and one OnButtonUp per release (ZO_Spinner_Gamepad).
-- OnButtonDown changes the quantity by one, notes the time, and asks
-- GetOnUpdateFunction what to run each frame until the release. That answer is
-- the one thing replaced, and on this one spinner: the class, and every other
-- spinner made from it, stay the game's.

local QuantityUtils = SatchelExchange.QuantityUtils

local SatchelExchangeQuantityActions = {}

---The spinner the vendor's buy and sell lists share; the fence shares it too.
---@return table|nil spinner
local function GetVendorSpinner()
    local store = STORE_WINDOW_GAMEPAD
    return store and store.spinner and store.spinner.spinner or nil
end

---@return boolean
local function IsOn()
    local settings = SatchelExchange.state.savedVars
    return settings.enabled and settings.fasterQuantity
end

---Asked on every press, so the switch takes effect on the next one.
function SatchelExchangeQuantityActions.Initialize()
    local spinner = GetVendorSpinner()
    if not spinner then
        return
    end

    -- Runs every frame of a hold: it must allocate nothing. startTime,
    -- lastUpdate and direction are the game's own fields, set at the press.
    local function OnHeldUpdate()
        local now = GetGameTimeMilliseconds()
        local startTime = spinner.startTime
        local step = QuantityUtils.GetStepDue(spinner.lastUpdate - startTime, now - startTime)
        spinner.lastUpdate = now
        if step then
            local quantity = spinner:GetValue()
            local nextQuantity = QuantityUtils.GetNextQuantity(quantity, spinner.direction, step, spinner:GetMin(), spinner:GetMax())
            spinner:ModifyValue(nextQuantity - quantity)
        end
    end

    local getGameUpdateFunction = spinner.GetOnUpdateFunction
    spinner.GetOnUpdateFunction = function(self)
        if IsOn() then
            return OnHeldUpdate
        end
        return getGameUpdateFunction(self)
    end
end

SatchelExchange.QuantityActions = SatchelExchangeQuantityActions

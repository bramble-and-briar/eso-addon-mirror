-- SatchelExchangeQuantityUtils.lua: Pure rules for changing a vendor quantity
-- while the button is held. The step grows with the hold.

local SatchelExchangeQuantityUtils = {}

---@class SatchelExchangeHoldStage
---@field fromMs integer How long the button has been held when the stage begins
---@field step integer The quantity lands on multiples of this
---@field everyMs integer Time between two changes

-- Each stage hands over near the next one's first round number: from 1, the
-- tens reach 100 as the hundreds begin, and 999 comes at 3.8 seconds.
--   1s: a press shorter than 400ms changes the quantity by exactly one.
--   100s: a quarter second each, about the time it takes to see a number and
--   let go, so a player can stop on the hundred they want.
---@type SatchelExchangeHoldStage[]
SatchelExchangeQuantityUtils.HOLD_STAGES = {
    { fromMs = 0, step = 1, everyMs = 400 },
    { fromMs = 800, step = 10, everyMs = 100 },
    { fromMs = 1800, step = 100, everyMs = 250 },
}

---The step of the change that fell due since the last look, or nil when none
---did. Several due at once (a long frame) count as one, so a hitch never makes
---the quantity leap. The press itself, at 0, is the game's own change.
---@param previousHeldMs integer How long the button had been held at the last look
---@param heldMs integer How long it has been held now
---@return integer|nil step
function SatchelExchangeQuantityUtils.GetStepDue(previousHeldMs, heldMs)
    local stages = SatchelExchangeQuantityUtils.HOLD_STAGES
    local index = #stages
    while index > 1 and heldMs < stages[index].fromMs do
        index = index - 1
    end
    local stage = stages[index]
    local latestDueMs = heldMs - (heldMs - stage.fromMs) % stage.everyMs
    if latestDueMs > previousHeldMs then
        return stage.step
    end
    return nil
end

---The next multiple of the step in the direction held, kept within the ends.
---@param quantity integer
---@param direction integer 1 to increase, -1 to decrease
---@param step integer
---@param minimum integer
---@param maximum integer
---@return integer
function SatchelExchangeQuantityUtils.GetNextQuantity(quantity, direction, step, minimum, maximum)
    local nextQuantity
    if direction > 0 then
        nextQuantity = (zo_floor(quantity / step) + 1) * step
    else
        nextQuantity = (zo_ceil(quantity / step) - 1) * step
    end
    return zo_clamp(nextQuantity, minimum, maximum)
end

SatchelExchange.QuantityUtils = SatchelExchangeQuantityUtils

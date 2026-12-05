-- ConfirmButtonFixListing.lua: keeps the guild trader's "begin a listing" function the game's own.
--
-- The fault. TSC Price Fetcher places ZO_PostHook on
-- ZO_TradingHouse_CreateListing_Gamepad_BeginCreateListing, so the game's function runs inside
-- an add-on's wrapper: the Create Listing screen is pushed and built there, its Confirm button is
-- not trusted by the game, and the "list this item?" prompt it asks for builds the button
-- objects every gamepad prompt shares untrusted too. From then until the UI reloads, the confirm
-- button of any prompt that ends in a protected call does nothing (the craft bag's quantity
-- prompt: "Attempt to access a private function 'PickupInventoryItem' from insecure code").
--
-- The fix. No add-on's code is changed and none is called early:
--   1. As this file runs (every add-on's files run before the first add-on's load event, which
--      is when TSC places its hook), the game's function is kept and a stand-in that does
--      nothing is put in its place. Whatever add-ons hook from here on, they wrap the stand-in.
--   2. When the world is entered, the game's function is put back, and everything that was
--      placed on the stand-in is hooked after it with SecurePostHook, whole and in its order.
-- So the game's function runs on the game's own stack, and the add-ons' hooks run after it as
-- they did before. A hook that was to run before the game's function, or to stop it, runs after
-- it instead; TSC's and Guild Sales Ledger's are both after-hooks.
--
-- Until step 2 the stand-in, if the game calls it after all, calls the game's function itself:
-- the state without this add-on, never a listing that does not begin.
local NAME = "ConfirmButtonFixListing"   -- the name its events are registered under
local PARENT = "ConfirmButtonFix"
local TARGET = "ZO_TradingHouse_CreateListing_Gamepad_BeginCreateListing"

local Patch = {
    name = NAME,
    target = TARGET,
    state = "not set up",
    restored = false,
    hooksKept = false,
    calledEarly = 0,
    chainErrors = 0,
    lastChainError = nil,
}

local original = rawget(_G, TARGET)
local standIn = nil

---@param fn any
---@return boolean|nil trusted nil where the game has no way to ask
local function Trusted(fn)
    local probe = rawget(_G, "IsTrustedFunction")
    if type(probe) ~= "function" or type(fn) ~= "function" then
        return nil
    end
    local ok, result = pcall(probe, fn)
    if not ok then
        return nil
    end
    return result == true
end

local function Log(fmt, ...)
    local parent = rawget(_G, PARENT)
    if type(parent) == "table" and type(parent.Log) == "function" then
        parent.Log("trader listing: " .. fmt, ...)
    end
end

---Step 2: the game's function back in its place, what was hooked onto the stand-in after it.
---@param reason string
local function Restore(reason)
    if Patch.restored or not standIn then
        return
    end
    local chain = rawget(_G, TARGET)
    Patch.restored = true
    _G[TARGET] = original
    if chain ~= standIn and type(chain) == "function" then
        Patch.hooksKept = true
        SecurePostHook(_G, TARGET, function(...)
            local ok, err = pcall(chain, ...)
            if not ok then
                Patch.chainErrors = Patch.chainErrors + 1
                Patch.lastChainError = tostring(err)
                if Patch.chainErrors == 1 then
                    Log("a hook placed on the stand-in raised: %s", Patch.lastChainError)
                end
            end
        end)
    end
    Patch.state = string.format("the game's function is back (%s); %s", reason,
        Patch.hooksKept and "the add-ons' hooks run after it" or "no add-on had hooked it")
    Log("%s; the game's function trusted=%s, what the game now calls trusted=%s; called before this %d time(s)", Patch.state,
        tostring(Trusted(original)), tostring(Trusted(rawget(_G, TARGET))), Patch.calledEarly)
end

---Whether a later add-on has wrapped the function again (looked at when a guild store opens).
local function CheckStillTrusted()
    if not Patch.restored then
        return
    end
    local now = rawget(_G, TARGET)
    if Trusted(now) == false and not Patch.wrappedAgain then
        Patch.wrappedAgain = true
        Patch.state = Patch.state .. "; WRAPPED AGAIN by an add-on after the world was entered"
        Log("the function was wrapped again by an add-on after the world was entered: the Create Listing screen is untrusted once more")
    end
end

local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
    Restore("the world was entered")
end

-- Step 1, as this file runs.
if type(original) ~= "function" then
    Patch.state = "the game has no " .. TARGET .. " here: nothing to do"
elseif type(rawget(_G, "SecurePostHook")) ~= "function" then
    Patch.state = "no SecurePostHook on this client: nothing done"
elseif Trusted(original) == false then
    -- An add-on wrapped it as its own file ran, ahead of this one: the game's function is out of reach.
    Patch.state = "the function was wrapped before this add-on's file ran: nothing done"
else
    standIn = function(...)
        if Patch.restored then
            return
        end
        -- The game began a listing before the world was entered, which it has no way to: act as
        -- the game's function, so the listing begins.
        Patch.calledEarly = Patch.calledEarly + 1
        return original(...)
    end
    _G[TARGET] = standIn
    Patch.state = "the stand-in is in place until the world is entered"
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    local opened = rawget(_G, "EVENT_OPEN_TRADING_HOUSE")
    if opened then
        EVENT_MANAGER:RegisterForEvent(NAME .. "_Open", opened, CheckStillTrusted)
    end
end

---@return string what the patch has done, for another add-on or a test to read
function Patch.StateText()
    return Patch.state
end

local parent = rawget(_G, PARENT)
if type(parent) == "table" then
    parent.listing = Patch
end

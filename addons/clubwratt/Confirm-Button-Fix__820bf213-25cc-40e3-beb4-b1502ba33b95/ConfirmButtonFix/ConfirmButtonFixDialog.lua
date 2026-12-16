-- ConfirmButtonFixDialog.lua: keeps the game's dialog function the game's own.
--
-- The fault. An add-on that places ZO_PreHook or ZO_PostHook on ZO_Dialogs_ShowDialog puts a closure made by
-- add-on code in front of the game's function (zo_hook.lua), so every dialog the game shows, its own included,
-- is set up inside an untrusted frame: the buttons every gamepad prompt shares are built untrusted, and any prompt
-- whose setup or button makes a private call fails. Part 1 (prompt buttons) cannot help here: no prompt ever
-- builds trusted buttons to keep. Dolgubon's Lazy Writ Creator 4.0.5.7.9 does this as its ReticleChanges.lua
-- runs. Seen on the console 2026-12-11 with it enabled: the add-on browser's listing options raised
-- "Attempt to access a private function 'GetModListingInstallState' from insecure code", untrusted frame
-- "ZO_Hook.lua:19 'ZO_Dialogs_ShowDialog' (hook by DolgubonsLazyWritCreator)", and Get Me Unstuck's Accept
-- raised the same for SendPlayerStuck. A wrapper's own upvalues cannot be read there to undo it afterwards:
-- the console has no debug.getupvalue (Lazy Writ Crafter (Memory Patch) 0.2.0, the same day).
--
-- The fix, as ConfirmButtonFixListing.lua does for the trader:
--   1. As this file runs, the game's function is kept and a stand-in is put in its place. Whatever add-ons hook
--      from here on, they wrap the stand-in.
--   2. When the world is entered, the game's function is put back, and everything that was placed on the
--      stand-in is hooked after it with SecurePostHook, whole and in its order. The stand-in then does nothing
--      when that chain reaches it, so a dialog is shown once.
-- A hook that was to run before the game's function runs after it instead; the writ crafter's only reads the
-- dialog ten milliseconds later.
--
-- It works only where this file runs before the hooking add-on's: the console runs add-ons' files in the order
-- of its add-on list, with each one's dependencies pulled ahead of it. The load-first placeholder (an add-on
-- named HomeStationMarker, which LibLazyCrafting names and the writ crafter requires) names this add-on so it
-- is pulled ahead of both. Where it runs too late it changes nothing and says so.
local NAME = "ConfirmButtonFixDialog"
local PARENT = "ConfirmButtonFix"
local TARGET = "ZO_Dialogs_ShowDialog"

local Patch = {
    name = NAME,
    target = TARGET,
    state = "not set up",
    restored = false,
    hooksKept = false,
    calledEarly = 0,
    chainErrors = 0,
    lastChainError = nil,
    wrappedAgain = false,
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
        parent.Log("dialogs: " .. fmt, ...)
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
    Patch.state = string.format("the game's dialog function is back (%s); %s", reason,
        Patch.hooksKept and "the add-ons' hooks run after it" or "no add-on had hooked it")
    Log("%s; the game's function trusted=%s, what the game now calls trusted=%s; called before this %d time(s)", Patch.state,
        tostring(Trusted(original)), tostring(Trusted(rawget(_G, TARGET))), Patch.calledEarly)
end

---Whether an add-on has wrapped the function again since (looked at each later arrival).
local function CheckStillTrusted()
    if Patch.wrappedAgain or Trusted(rawget(_G, TARGET)) ~= false then
        return
    end
    Patch.wrappedAgain = true
    Patch.state = Patch.state .. "; WRAPPED AGAIN by an add-on after the world was entered"
    Log("the dialog function was wrapped again by an add-on after the world was entered: prompts are untrusted once more")
end

local function OnPlayerActivated()
    if Patch.restored then
        CheckStillTrusted()
    else
        Restore("the world was entered")
    end
end

-- Step 1, as this file runs.
if type(original) ~= "function" then
    Patch.state = "the game has no " .. TARGET .. " here: nothing to do"
elseif type(rawget(_G, "SecurePostHook")) ~= "function" then
    Patch.state = "no SecurePostHook on this client: nothing done"
elseif Trusted(original) == false then
    -- An add-on wrapped it as its own file ran, ahead of this one: the game's function is out of reach.
    Patch.state = "the dialog function was wrapped before this add-on's file ran: nothing done (install the load-first placeholder)"
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
        Log("%s", Patch.state)
    end)
else
    standIn = function(...)
        if Patch.restored then
            -- Reached through an add-on's hook moved after the game's function: the dialog is shown already.
            return
        end
        -- A dialog before the world was entered: show it, as without this add-on.
        Patch.calledEarly = Patch.calledEarly + 1
        return original(...)
    end
    _G[TARGET] = standIn
    Patch.state = "the stand-in is in place until the world is entered"
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

---@return string what the patch has done, for another add-on or a test to read
function Patch.StateText()
    return Patch.state
end

local parent = rawget(_G, PARENT)
if type(parent) == "table" then
    parent.dialog = Patch
end

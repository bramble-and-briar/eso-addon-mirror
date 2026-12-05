-- ConfirmButtonFixPromptButtons.lua: a prompt's untrusted buttons are thrown away when it closes.
--
-- The fault. Every gamepad prompt takes its buttons from one pool
-- (g_keybindStripDescriptors, ZO_GenericDialog_Gamepad.lua): a button object is built the first
-- time a prompt needs it and used again by every later prompt until the UI reloads. Built for a
-- prompt an add-on asked for (BulkBuy's "buy this many?", any add-on's own yes/no), the object
-- is not trusted by the game, and the game's next prompt gets that same object: its confirm
-- does nothing where it ends in a protected call (the craft bag's quantity prompt: "Attempt to
-- access a private function 'PickupInventoryItem' from insecure code").
--
-- The fix. When a prompt has closed, the pool takes its buttons back
-- (OnDialogHidden -> g_keybindStripDescriptors:ReleaseAllObjects()). A SecurePostHook follows
-- that call and removes from the pool's free list every button object whose callback the game
-- does not trust. The next prompt finds fewer objects than it needs and builds new ones, on the
-- stack that asked for it: the game's prompts get trusted buttons, whichever add-on showed a
-- prompt before. Trusted objects stay in the pool and are used again as the game means them to.
--
-- Nothing of the game is wrapped, replaced or called: the hook reads the pool and clears keys
-- of its free list. An add-on's own prompt works as before, its buttons built for it each time.
local PARENT = "ConfirmButtonFix"
local RELEASE = "ReleaseAllObjects"
local MAX_LOGGED_DISCARDS = 20

local Buttons = {
    state = "not set up",
    pool = nil,             -- the game's pool of prompt buttons, once seen
    closes = 0,             -- prompts closed since the pool was seen
    discards = 0,           -- closes that left untrusted buttons to throw away
    discarded = 0,          -- button objects thrown away
    errors = 0,
    lastError = nil,
}

local function Log(fmt, ...)
    local parent = rawget(_G, PARENT)
    if type(parent) == "table" and type(parent.Log) == "function" then
        parent.Log(fmt, ...)
    end
end

---@param fn any
---@return boolean|nil trusted nil where the game has no way to ask
local function Trusted(fn)
    local ok, result = pcall(IsTrustedFunction, fn)
    if not ok then
        return nil
    end
    return result == true
end

---Whether a pool is the one prompt buttons come from, by the first object it has free: the
---pool numbers its objects from 1, and a prompt button has these two methods and a callback.
---@param pool table
---@return boolean
local function IsPromptButtonPool(pool)
    local free = rawget(pool, "m_Free")
    if type(free) ~= "table" then
        return false
    end
    local first = rawget(free, 1)
    return type(first) == "table"
        and type(first.callback) == "function"
        and type(first.SetDefaultSoundFromKeybind) == "function"
        and type(first.GetOnShowCooldown) == "function"
end

---The untrusted button objects out of the pool's free list.
---@param pool table
---@return number discarded, number kept
local function DiscardUntrusted(pool)
    local free = pool.m_Free
    local untrustedKeys, kept = {}, 0
    for key, object in pairs(free) do
        if type(object) == "table" and Trusted(object.callback) == false then
            untrustedKeys[#untrustedKeys + 1] = key
        else
            kept = kept + 1
        end
    end
    for _, key in ipairs(untrustedKeys) do
        free[key] = nil
    end
    return #untrustedKeys, kept
end

---@param pool table
local function OnPromptClosed(pool)
    Buttons.closes = Buttons.closes + 1
    local discarded, kept = DiscardUntrusted(pool)
    if discarded == 0 then
        return
    end
    Buttons.discards = Buttons.discards + 1
    Buttons.discarded = Buttons.discarded + discarded
    Buttons.state = string.format("%d untrusted prompt button(s) thrown away over %d of %d prompt(s) closed",
        Buttons.discarded, Buttons.discards, Buttons.closes)
    if Buttons.discards <= MAX_LOGGED_DISCARDS then
        Log("prompt closed: %d untrusted button(s) thrown away, %d trusted kept; the next prompt builds its own (#%d this UI load%s)",
            discarded, kept, Buttons.discards,
            Buttons.discards == MAX_LOGGED_DISCARDS and ", the last one logged" or "")
    end
end

---After ZO_ObjectPool:ReleaseAllObjects, for every pool of the game until the prompts' own is seen.
---@param pool any
local function AfterReleaseAll(pool)
    if pool == Buttons.pool then
        OnPromptClosed(pool)
    elseif Buttons.pool == nil and type(pool) == "table" and IsPromptButtonPool(pool) then
        Buttons.pool = pool
        Buttons.state = "the prompt buttons' pool is watched; none untrusted so far"
        Log("the prompt buttons' pool was found as the first prompt closed")
        OnPromptClosed(pool)
    end
end

---A fault of this file stays here: the hook runs inside the game's own call, which goes on.
---Once the prompts' pool is known, any other pool costs one comparison.
---@param pool any
local function Guarded(pool)
    if Buttons.pool ~= nil and pool ~= Buttons.pool then
        return
    end
    local ok, err = pcall(AfterReleaseAll, pool)
    if not ok then
        Buttons.errors = Buttons.errors + 1
        Buttons.lastError = tostring(err)
        if Buttons.errors == 1 then
            Log("the prompt button watch raised: %s", Buttons.lastError)
        end
    end
end

local poolClass = rawget(_G, "ZO_ObjectPool")
if type(rawget(_G, "SecurePostHook")) ~= "function" then
    Buttons.state = "no SecurePostHook on this client: nothing done"
elseif type(rawget(_G, "IsTrustedFunction")) ~= "function" then
    Buttons.state = "no IsTrustedFunction on this client: nothing done"
elseif type(poolClass) ~= "table" or type(poolClass[RELEASE]) ~= "function" then
    Buttons.state = "the game has no ZO_ObjectPool:" .. RELEASE .. " here: nothing done"
else
    SecurePostHook(poolClass, RELEASE, Guarded)
    Buttons.state = "waiting for the first prompt to close"
end

---@return string what this file has done, for another add-on or a test to read
function Buttons.StateText()
    return Buttons.state
end

local parent = rawget(_G, PARENT)
if type(parent) == "table" then
    parent.promptButtons = Buttons
end

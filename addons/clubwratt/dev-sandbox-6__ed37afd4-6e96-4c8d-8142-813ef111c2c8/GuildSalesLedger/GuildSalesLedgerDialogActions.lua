-- GuildSalesLedgerDialogActions.lua: the game's shared gamepad dialog buttons stay trusted after this add-on's dialogs.
--
-- The fault. Every gamepad dialog takes its buttons from one pool (g_keybindStripDescriptors, a local of
-- ZO_GenericDialog_Gamepad.lua:183). A button object is built the first time a dialog needs it
-- (OnDialogShown -> TryShowKeybinds -> AcquireObject, :233) and used again by every later dialog until the UI
-- reloads; its callback closure (:23-33) is made as the object is built. A dialog this add-on asks for (the buy
-- confirmation, the item card, the shortlist) is shown on this add-on's stack: the fragment's animation that ends
-- in OnDialogShown is set going there, so the objects built for it are untrusted for good. When such a dialog is
-- the first of a UI load, the game's later dialogs get those objects, and a confirm that ends in a private call
-- fails: James's add-on browser Update, 2026-12-08 ("Attempt to access a private function
-- 'GetModListingInstallState' ... became untrusted 4 stack frame(s) from the top", the count landing on :25), and
-- with it the browser's own Select read again as that dialog hid (the hide set going by the untrusted press).
--
-- The clean-up. When any gamepad dialog has closed, the pool takes its buttons back (OnDialogHidden ->
-- g_keybindStripDescriptors:ReleaseAllObjects(), :390). A SecurePostHook follows that call and removes from the
-- pool's free list every object whose callback the game does not trust. The next dialog finds fewer objects than
-- it needs and the game builds new ones on the stack that asked for it: the game's own dialogs get trusted buttons,
-- whichever add-on showed a dialog before. Trusted objects stay in the pool and are used again, this add-on's own
-- dialogs included (they then show on trusted objects and plant nothing).
-- ONE CASE IT DOES NOT COVER (the release gate's S1, reproduced with its probe): a game dialog that was QUEUED behind
-- an add-on's dialog is shown from inside that dialog's own closing (zo_dialog.lua:1016-1021, called at
-- ZO_GenericDialog_Gamepad.lua:394), after the pool was emptied and on the untrusted stack of the add-on dialog's
-- button press: that one queued dialog builds untrusted buttons and its confirm can be refused once; they are removed
-- as it closes, and the game's next dialog is trusted again. Main has the same fault for every later dialog; here it
-- is one dialog, and the log names it (`... read UNTRUSTED`).
--
-- Why pool-wide. The pool is a local of the game's file: the one way to it is the release, and the release is a
-- method every object pool of the game shares (ZO_ObjectPool). This add-on's own dialogs' callbacks (setup,
-- finishedCallback) run before the release (:376-394), when the objects are still active. So the hook runs for
-- every pool the game releases; once the dialogs' pool is known, any other pool costs two comparisons. And it
-- cleans whatever planted the objects (another add-on's dialog too), which the game's next dialog needs either way.
--
-- With Confirm Button Fix (James's add-on that does the same at the pool) loaded too: both are SecurePostHooks after
-- the same release, neither replaces the game's function; whichever runs first removes the untrusted objects and the
-- other finds none. Nothing of the game is wrapped, replaced or called: the hooks read, and clear keys of a free list.
local GSL = GuildSalesLedger
local Dialogs = {}

local RELEASE = "ReleaseAllObjects"
local SHOW = "ZO_Dialogs_ShowDialog"
local MAX_OTHER_LINES = 5           -- closes of other dialogs that left untrusted buttons, written a UI load

local on = false                    -- the clean-up is watching (off for the UI load after a fault)
local dialogPool = nil              -- the game's pool of gamepad dialog buttons, once seen
local isTrusted = nil               -- IsTrustedFunction, read at set-up
local own = {}                      -- this add-on's dialog names
local lastAsked = nil               -- the last dialog asked for, any
local ownClosed = false             -- one of this add-on's dialogs has closed this UI load
local gameLineWritten = false       -- the first game dialog after it has been written
local otherLines = 0
local totals = { closes = 0, removed = 0 }
local stateText = "not set up"

---Off for the rest of the UI load, said once. Never throws.
---@param err any
local function Fault(err)
    on = false
    stateText = "off after a fault: " .. tostring(err)
    pcall(GSL.RecordError, "dialogs", "the clean-up of the shared dialog buttons raised: " .. tostring(err) .. "; it is off till the UI reloads")
end

---Whether a pool is the one gamepad dialog buttons come from, by an object it has free: a dialog button has a
---callback of its own and the class's SetDefaultSoundFromKeybind and GetOnShowCooldown.
---@param pool any
---@return boolean
local function IsDialogButtonPool(pool)
    if type(pool) ~= "table" then
        return false
    end
    local free = rawget(pool, "m_Free")
    if type(free) ~= "table" then
        return false
    end
    local _, first = next(free)
    return type(first) == "table"
        and type(rawget(first, "callback")) == "function"
        and type(first.SetDefaultSoundFromKeybind) == "function"
        and type(first.GetOnShowCooldown) == "function"
end

---The pool's free objects, trusted and not.
---@param free table
---@return integer trusted, integer untrusted
local function Count(free)
    local trusted, untrusted = 0, 0
    for _, object in pairs(free) do
        if type(object) == "table" and isTrusted(rawget(object, "callback")) == false then
            untrusted = untrusted + 1
        else
            trusted = trusted + 1
        end
    end
    return trusted, untrusted
end

---Removes the untrusted objects from the free list.
---@param free table
---@return integer removed, integer kept
local function Sweep(free)
    local keys, n, kept = {}, 0, 0
    for key, object in pairs(free) do
        if type(object) == "table" and isTrusted(rawget(object, "callback")) == false then
            n = n + 1
            keys[n] = key
        else
            kept = kept + 1
        end
    end
    for index = 1, n do
        free[keys[index]] = nil
    end
    return n, kept
end

---The dialog closing now. It still reads showing at the release: the game lets it go after (OnDialogHidden :390,
---then ZO_CompleteReleaseDialogOnDialogHidden :394; zo_dialog.lua: "During the animation, showing is still true").
---So one of this add-on's that reads showing is the one; otherwise the game's, named by the last asked for.
---@return string name, boolean isOwn
local function ClosingName()
    local isShowing = rawget(_G, "ZO_Dialogs_IsShowing")
    if type(isShowing) ~= "function" then
        local name = lastAsked or "?"
        return name, own[name] == true
    end
    for name in pairs(own) do
        if isShowing(name) then
            return name, true
        end
    end
    if lastAsked and not own[lastAsked] then
        return lastAsked, false
    end
    return "a dialog not this add-on's", false
end

local function OtherAddOnNote()
    return type(rawget(_G, "ConfirmButtonFix")) == "table" and "; Confirm Button Fix is loaded and clears the same pool, so it may have removed them first" or ""
end

---@param pool table the dialogs' pool, its objects just released
local function OnDialogClosed(pool)
    local removed, kept = Sweep(pool.m_Free)
    totals.closes = totals.closes + 1
    totals.removed = totals.removed + removed
    local name, isOwn = ClosingName()
    if isOwn then
        ownClosed = true
        GSL.Log("dialogs: %s closed: %d untrusted button(s) removed from the shared pool, %d left trusted%s", name, removed, kept,
            removed == 0 and OtherAddOnNote() or "")
    elseif ownClosed and not gameLineWritten then
        gameLineWritten = true
        if removed == 0 then
            GSL.Log("dialogs: the game's first dialog after this add-on's, %s, closed: its buttons read trusted (%d in the shared pool, none untrusted)", name, kept)
        else
            GSL.Log("dialogs: the game's first dialog after this add-on's, %s, closed: its buttons read UNTRUSTED (%d of them, removed now; %d trusted)", name, removed, kept)
        end
    elseif removed > 0 and otherLines < MAX_OTHER_LINES then
        otherLines = otherLines + 1
        GSL.Log("dialogs: %s closed: %d untrusted button(s) removed from the shared pool, %d left trusted (built for a dialog asked from add-on code, not this add-on's%s)",
            name, removed, kept, otherLines == MAX_OTHER_LINES and "; the last such line this UI load" or "")
    end
    stateText = string.format("%d untrusted dialog button(s) removed over %d dialog(s) closed", totals.removed, totals.closes)
end

---After ZO_ObjectPool:ReleaseAllObjects, for every pool of the game. Never throws.
---@param pool any
local function AfterRelease(pool)
    if pool ~= dialogPool then
        if dialogPool ~= nil or not on then
            return
        end
        local ok, isDialogs = pcall(IsDialogButtonPool, pool)
        if not ok then
            Fault(isDialogs)
            return
        end
        if not isDialogs then
            return
        end
        dialogPool = pool
    end
    if not on then
        return
    end
    -- (The meter's door, 0.56.0: only here, where a dialog has closed; the lines above run for every pool the game
    -- releases and stay bare, two comparisons.)
    GSL.MeterEnter()
    local ok, err = pcall(OnDialogClosed, pool)
    GSL.MeterLeave("dialogs: a dialog closed")
    if not ok then
        Fault(err)
    end
end

---@param name any
local function OnAsked(name)
    lastAsked = tostring(name)
    if not own[lastAsked] then
        return
    end
    if dialogPool == nil then
        GSL.Log("dialogs: %s asked for: the shared pool's buttons are not built yet (no dialog has closed this UI load): those it needs are built for it, untrusted, and removed as it closes", lastAsked)
        return
    end
    local trusted, untrusted = Count(dialogPool.m_Free)
    GSL.Log("dialogs: %s asked for: the shared pool holds %d button(s) built before it, %d trusted, %d untrusted%s", lastAsked,
        trusted + untrusted, trusted, untrusted, untrusted > 0 and " (they are removed as it closes)" or "")
end

---After ZO_Dialogs_ShowDialog, which every dialog goes through. Never throws.
---@param name any
local function AfterShow(name)
    if not on then
        return
    end
    GSL.MeterEnter()
    local ok, err = pcall(OnAsked, name)
    GSL.MeterLeave("dialogs: a dialog asked for")
    if not ok then
        Fault(err)
    end
end

---Once, as the add-on loads.
---@return boolean set up
function Dialogs.Initialize()
    for _, pair in ipairs({ { GSL.Buy, "CONFIRM" }, { GSL.Card, "DIALOG" }, { GSL.Shortlist, "DIALOG" } }) do
        local module = pair[1]
        local name = type(module) == "table" and module[pair[2]] or nil
        if type(name) == "string" then
            own[name] = true
        end
    end
    local poolClass = rawget(_G, "ZO_ObjectPool")
    if type(rawget(_G, "IsTrustedFunction")) ~= "function" then
        stateText = "no IsTrustedFunction: nothing done"
        GSL.Log("dialogs: the game has no IsTrustedFunction here: the shared dialog buttons are not cleaned up")
        return false
    end
    if type(rawget(_G, "SecurePostHook")) ~= "function" or type(poolClass) ~= "table" or type(poolClass[RELEASE]) ~= "function" then
        stateText = "no SecurePostHook or ZO_ObjectPool:" .. RELEASE .. ": nothing done"
        GSL.Log("dialogs: the game has no SecurePostHook or ZO_ObjectPool:%s here: the shared dialog buttons are not cleaned up", RELEASE)
        return false
    end
    isTrusted = IsTrustedFunction
    SecurePostHook(poolClass, RELEASE, AfterRelease)
    if type(rawget(_G, SHOW)) == "function" then
        SecurePostHook(_G, SHOW, AfterShow)
    end
    on = true
    stateText = "watching the shared dialog buttons"
    local names, n = {}, 0
    for name in pairs(own) do
        n = n + 1
        names[n] = name
    end
    table.sort(names)
    GSL.Log("dialogs: the shared gamepad dialog buttons are cleaned up as every dialog closes; this add-on's dialogs: %s%s",
        table.concat(names, ", "), type(rawget(_G, "ConfirmButtonFix")) == "table" and "; Confirm Button Fix is loaded too and clears the same pool" or "")
    return true
end

---@return string what the clean-up has done
function Dialogs.StateText()
    return stateText
end

GSL.Dialogs = Dialogs

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("DialogActions")
end

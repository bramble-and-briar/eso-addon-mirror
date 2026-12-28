-- 0.11.82: Ultra spam mode (opt-in, per character).
--
-- While it is on, Rotation Helper is on, the player is in combat and the HUD
-- shows a centre card, the native action-button gate lets through only the
-- skill on the centre card. Every other skill press is dropped, and weapon
-- swap is dropped while the centre card's skill is on the active bar.
--
-- Nothing is cast, swapped, stored or replayed by the addon: a blocked press
-- simply does nothing, exactly as when the game itself refuses it. Light and
-- heavy attacks, block, dodge, synergies and quickslots are never touched.
-- Skill presses go through ZO_ActionBar_CanUseActionSlots (the same public
-- gate ToggleGuard uses); swaps through a binding layer that only holds the
-- three native weapon-swap actions (Bindings.xml, RotationHelperSwapGuard).
local RH = RotationHelper
local U = {}
RH.UltraSpam = U
local T = RH.T or function(text) return text end

local LAYER = "RotationHelperSwapGuard"
-- 0.11.83: the dedicated Bash key (SPECIAL_MOVE_INTERRUPT) outside Pummeling
-- Goliath, for a character that has Goliath slotted.
local BASH_LAYER = "RotationHelperBashGuard"
local TIMER = "RotationHelperUltraSpam"
-- ESO asks the gate on key press and again on release (the cast happens on
-- release, ~70 ms later). Both answers of one press must agree, so the
-- release reuses the press's decision when it comes within this window.
local RELEASE_WINDOW = 1.0
local ULTIMATE_SLOT = 8

local installed, ticking = false, false
local layers = {} -- layer name -> pushed by us
local presses = {}

local function now()
    return GetFrameTimeSeconds and GetFrameTimeSeconds() or GetGameTimeMilliseconds() / 1000
end

function U.IsOn()
    local saved = RH.saved
    return saved ~= nil and saved.enabled ~= false and saved.ultraSpam == true
end

-- The centre card as the HUD shows it right now, or nil when there is none
-- or the HUD is hidden (menus, mounted, dead, out of combat when hidden).
local function centre()
    local ui = RH.UI
    if not ui or not ui.window or ui.window:IsHidden() then return end
    local model = ui.centerCard and ui.centerCard.model
    return model and model.skill and model.skill.key and model or nil
end

function U.Active()
    if not U.IsOn() then return false end
    if not IsUnitInCombat("player") or IsUnitDead("player") then return false end
    return centre() ~= nil
end

local function skillAt(bar, slot)
    for _, skill in ipairs(RH.State.skills or {}) do
        if skill.bar == bar and skill.slot == slot then return skill end
    end
end

-- Does the active bar hold the centre card's skill? Then no swap is needed.
local function centreOnBar(model, bar)
    if model.skill.bar == bar then return true end
    for _, skill in ipairs(RH.State.skills or {}) do
        if skill.bar == bar and skill.key == model.skill.key then return true end
    end
    return false
end

function U.ShouldBlockSlot(slot, bar)
    if type(slot) ~= "number" or slot < 3 or slot > ULTIMATE_SLOT then return false end
    if not U.Active() then return false end
    if slot == ULTIMATE_SLOT and RH.saved.ultraAllowUltimate ~= false then return false end
    local model = centre()
    bar = bar or GetActiveHotbarCategory()
    local skill = skillAt(bar, slot)
    -- The same skill on this bar (e.g. Molten Whip on both bars) is the same press.
    if (model.skill.bar == bar and model.skill.slot == slot) or (skill and skill.key == model.skill.key) then
        local selected = skill or model.skill
        if selected.stackGroup == "crux" and selected.minStacks then
            return math.min(selected.stackLive or 0, selected.stackCount or 0) < selected.minStacks
                or (selected.stackExpiresAt and selected.stackExpiresAt > 0 and selected.stackExpiresAt <= now()) == true
        end
        return false
    end
    return true
end

-- 0.11.86: a channel set to hold the weapon swap (Fatecarver's beam).
U.channelUntil = nil
function U.ChannelLocked()
    if not U.channelUntil then return false end
    if now() >= U.channelUntil or not RH.saved or RH.saved.enabled == false then
        U.channelUntil, U.channelKey = nil, nil
        return false
    end
    return true
end

function U.ShouldBlockSwap()
    if U.ChannelLocked() then return true end
    if not U.Active() then return false end
    return centreOnBar(centre(), GetActiveHotbarCategory())
end

local function goliathSlotted()
    for _, skill in ipairs(RH.State.skills or {}) do
        if skill.goliath then return true end
    end
    return false
end

-- Bash only while transformed: outside Goliath a Bash costs Stamina and can
-- drop a skill already queued in the GCD.
function U.ShouldBlockBash()
    if RH.saved.ultraBashGoliathOnly == false or not U.Active() or not goliathSlotted() then return false end
    local active = RH.Weave and RH.Weave.IsGoliathActive and RH.Weave.IsGoliathActive(now())
    return not active
end

local function decide(slot, at)
    local last = presses[slot]
    if last and last.waiting and at - last.at <= RELEASE_WINDOW then
        last.waiting = false
        return last.blocked
    end
    local blocked = U.ShouldBlockSlot(slot)
    presses[slot] = {at = at, blocked = blocked, waiting = true}
    return blocked
end

local function gate()
    if not U.IsOn() then return false end
    local ok, blocked = pcall(function()
        local slot = tonumber(debug.traceback():match("ACTION_BUTTON_(%d+)"))
        if not slot then return false end
        return decide(slot, now())
    end)
    -- An error here must never turn into a stuck action bar.
    return ok and blocked == true
end

local function layerActive(name)
    if type(IsActionLayerActiveByName) ~= "function" then return layers[name] == true end
    local ok, active = pcall(IsActionLayerActiveByName, name)
    return ok and active == true
end

local function setLayer(name, want)
    if want == (layers[name] == true) and layerActive(name) == want then return end
    if want then
        if type(PushActionLayerByName) == "function" then pcall(PushActionLayerByName, name) end
    elseif type(RemoveActionLayerByName) == "function" then
        pcall(RemoveActionLayerByName, name)
    end
    layers[name] = layerActive(name)
end

local function wantTicker() return U.IsOn() or U.channelUntil ~= nil end

function U.Refresh()
    local ok, want = pcall(U.ShouldBlockSwap)
    setLayer(LAYER, ok and want == true)
    local bashOk, bash = pcall(U.ShouldBlockBash)
    setLayer(BASH_LAYER, bashOk and bash == true)
    if ticking and not wantTicker() then U.Apply() end
    if U.ultraLabel then
        local shown = U.IsOn() and RH.UI and RH.UI.window and not RH.UI.window:IsHidden()
        U.ultraLabel:SetHidden(not shown)
    end
end

local function ensureLabel()
    if U.ultraLabel or not (RH.UI and RH.UI.backgrounds and RH.UI.backgrounds.center) then return end
    local card = RH.UI.backgrounds.center
    local label = WINDOW_MANAGER:CreateControl("RotationHelperUltraLabel", card, CT_LABEL)
    label:SetFont("ZoFontGameSmall")
    label:SetColor(1, 0.35, 0.25, 1)
    label:SetText("ULTRA SPAM")
    label:SetAnchor(BOTTOM, card, TOP, 0, -2)
    label:SetHidden(true)
    U.ultraLabel = label
end

-- State: a new own cast. A locked channel holds the swap for its length;
-- any other cast ends the hold (the beam was cancelled by it).
function U.OnCast(skill)
    if skill and skill.channelSwapLocked and (skill.castDuration or 0) > 0 then
        U.channelUntil = now() + skill.castDuration
        U.channelKey = skill.key
    elseif U.channelUntil then
        U.channelUntil, U.channelKey = nil, nil
    else
        return
    end
    U.Apply()
end

-- Align the provisional lock with the game's first channel-start callback.
function U.OnChannelStart(key, endsAt)
    if U.channelUntil and U.channelKey == key then U.channelUntil = endsAt end
end

-- State: a cast was taken back (it never happened): free its swap hold.
function U.OnUndo(key)
    if U.channelUntil and U.channelKey == key then
        U.channelUntil, U.channelKey = nil, nil
        U.Refresh()
    end
end

-- Settings changed / load / addon switched on or off.
function U.Apply()
    local on = wantTicker()
    if U.IsOn() then
        ensureLabel()
        if not installed and type(ZO_PreHook) == "function" and type(ZO_ActionBar_CanUseActionSlots) == "function"
            and type(debug) == "table" and type(debug.traceback) == "function" then
            installed = ZO_PreHook("ZO_ActionBar_CanUseActionSlots", gate) ~= nil
        end
    end
    if U.IsOn() ~= (presses.on == true) then presses = {on = U.IsOn()} end
    if EVENT_MANAGER and on ~= ticking then
        if on then EVENT_MANAGER:RegisterForUpdate(TIMER, 50, U.Refresh)
        else EVENT_MANAGER:UnregisterForUpdate(TIMER) end
        ticking = on
    end
    U.Refresh()
end

function U.Toggle()
    if not RH.saved then return end
    RH.saved.ultraSpam = RH.saved.ultraSpam ~= true
    U.Apply()
    if RH.Panel and RH.Panel.Refresh and RH.Panel.window and not RH.Panel.window:IsHidden() then RH.Panel.Refresh() end
    if RH.Print then
        RH.Print(T(RH.saved.ultraSpam and "Ultra spam modu açık: savaşta sadece önerilen skill basılır."
            or "Ultra spam modu kapalı."))
    end
end

-- A layer left from before a /reloadui is removed on load.
function U.Initialize()
    if type(RemoveActionLayerByName) == "function" then
        pcall(RemoveActionLayerByName, LAYER)
        pcall(RemoveActionLayerByName, BASH_LAYER)
    end
    layers = {}
    U.Apply()
end

-- Fury's Quality of Life - chest and heavy sack callout
-- Idea from Lockpick Notifier by Rednas (credited in the settings, README and ESOUI page), with
-- heavy sacks added. Our own code.
--
-- Addons can't send chat by themselves, so this only fills the group chat box: you press Enter
-- to send it, or Escape to drop it.
--   Chests: when you finish picking a chest's lock (opened, or the time ran out), the group chat
--           box opens with "Chest found (Advanced)". In group dungeons and trials, and with its
--           own switch also everywhere else while you are in a group. It waits for the
--           lockpicking screen to close, so typing never gets in the way of the pick.
--   Sacks:  when you loot a Heavy Sack while you are in a group, the box opens with
--           "Heavy sack here". Reads the English name, so it needs the game in English.
-- Never while you are already typing, and once per chest or sack.
-- 1.0.32 (Albert: "going off before [I loot it] screws up my running"): the sack callout used to
-- open the chat box the moment your crosshair touched a sack, so your running keys went into chat
-- before you even reached it. Now it waits until you actually loot the sack. Looking at a sack only
-- starts listening for loot, nothing else.
-- 1.0.33 (Albert: "I looted a heavy sack but no message"): 1.0.32 only counted loot that came in
-- within 1 second of the crosshair last showing the sack, and stopped listening 2 seconds after.
-- Searching a sack takes a moment and the crosshair goes blank meanwhile, so the loot came too
-- late. Now it keeps listening until the crosshair lands on something else (or 8 seconds pass),
-- and /qol sackdebug prints each step in chat.
-- 1.0.18 (Albert: "it keeps calling out the same heavy sack every time I glance at one"): a sack
-- used to be remembered by the exact spot you stood on, and only for a minute, so one step or a
-- look away called it out again. Now every spot where a sack was called out is remembered until
-- the next loading screen, and a sack seen from within SACK_SAME_CM of one is the same sack.
-- 1.0.10: never during a fight either. The chat box opening mid-fight sent your next key presses
-- into chat instead of to your skills. A sack you look at in a fight is called out when the fight
-- is over, if your crosshair is still (or again) on it.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "Callouts"
local SACK_UPDATE = QOL.name .. "SackWatch"
-- You can target a sack from about 7 m on any side of it, so two looks at the same sack can be
-- up to about 14 m apart. World positions are in centimeters.
local SACK_SAME_CM = 1600

local lockQuality = nil
local calledSacks = {}   -- { x, y, z } of where you stood for each sack called out since the last loading screen

local function InGroupContent()
    return IsPlayerInRaid() or GetCurrentZoneDungeonDifficulty() ~= DUNGEON_DIFFICULTY_NONE
end

local function CanFill()
    return IsUnitGrouped("player") and not CHAT_SYSTEM:IsTextEntryOpen()
end

local function Fill(text)
    StartChatInput(text, CHAT_CHANNEL_PARTY)
end

------------------------------------------------------------------------------
-- Chests
------------------------------------------------------------------------------
local function QualityWord(quality)
    local word = GetString("SI_LOCKQUALITY", quality)
    if word == nil or word == "" then return "?" end
    return word
end

local function OnBeginLockpick()
    lockQuality = GetLockQuality()
end

local function OnLockpickDone()
    local quality = lockQuality
    lockQuality = nil
    if quality == nil or quality == LOCK_QUALITY_PRACTICE then return end
    local sv = QOL.SV()
    if not (InGroupContent() or sv.chestOverland) then return end
    -- the lockpicking screen is closing: open the chat box a moment later
    zo_callLater(function()
        if not CanFill() or IsUnitInCombat("player") then return end
        local text = sv.chestText
        if text == nil or text == "" then text = QOL.CHEST_TEXT end
        local message = string.gsub(text, "%%s", QualityWord(quality), 1)
        Fill(message)
    end, 600)
end

------------------------------------------------------------------------------
-- Heavy sacks
------------------------------------------------------------------------------
local function SackAlreadyCalled(x, y, z)
    for _, spot in ipairs(calledSacks) do
        local dx, dy, dz = x - spot.x, y - spot.y, z - spot.z
        if dx * dx + dy * dy + dz * dz < SACK_SAME_CM * SACK_SAME_CM then return true end
    end
    return false
end

local SACK_LOOT = QOL.name .. "SackLoot"
local SACK_LISTEN_MS = 8000       -- keep listening for loot this long after the crosshair leaves the sack
local sackSeenAt = 0              -- GetGameTimeMilliseconds() when the crosshair was last on a sack
local sackSpot = nil              -- { x, y, z } where you stood when you last looked at a sack
local sackListening = false
local sackWaiting = false         -- looted in a fight: call it out when the fight ends
local sackWindowOpen = false      -- the loot window is open on the sack (keep listening until it closes)

local function Dbg(text)
    if QOL.sackDebug then QOL.Msg("Sack: " .. text) end
end

local function IsSackName(name)
    if name == nil or name == "" then return false end
    -- names can carry grammar codes like "^n"
    name = zo_strlower(name)
    name = string.gsub(name, "%^.*$", "")
    return name == "heavy sack"
end

local StopSackListen

local function FillSack()
    if not IsUnitGrouped("player") then Dbg("not in a group, no callout") return end
    if CHAT_SYSTEM:IsTextEntryOpen() then Dbg("you were typing, no callout") return end
    Dbg("callout")
    local text = QOL.SV().sackText
    if text == nil or text == "" then text = QOL.SACK_TEXT end
    Fill(text)
end

local function OnSackCombatState(_, inCombat)
    if inCombat then return end
    EVENT_MANAGER:UnregisterForEvent(SACK_LOOT .. "Fight", EVENT_PLAYER_COMBAT_STATE)
    sackWaiting = false
    FillSack()
end

-- You just looted the sack in front of you.
local function SackLooted()
    local spot = sackSpot
    StopSackListen("looted")
    if spot == nil then return end
    if SackAlreadyCalled(spot.x, spot.y, spot.z) then Dbg("already called out this sack") return end
    if not IsUnitGrouped("player") then Dbg("not in a group, no callout") return end
    calledSacks[#calledSacks + 1] = spot
    if IsUnitInCombat("player") then
        Dbg("in a fight, waiting until it ends")
        if not sackWaiting then
            sackWaiting = true
            EVENT_MANAGER:RegisterForEvent(SACK_LOOT .. "Fight", EVENT_PLAYER_COMBAT_STATE, OnSackCombatState)
        end
        return
    end
    -- let the loot settle (and the loot window close) before the chat box opens
    zo_callLater(FillSack, 400)
end

-- Loot window (auto loot off, or bags full): fires when it opens on the sack.
local function OnSackLootUpdated()
    local name = GetLootTargetInfo()
    Dbg("loot window opened on \"" .. tostring(name) .. "\"")
    if IsSackName(name) then
        sackWindowOpen = true
        EVENT_MANAGER:UnregisterForEvent(SACK_LOOT, EVENT_LOOT_UPDATED)
        EVENT_MANAGER:RegisterForEvent(SACK_LOOT, EVENT_LOOT_CLOSED, function()
            EVENT_MANAGER:UnregisterForEvent(SACK_LOOT, EVENT_LOOT_CLOSED)
            SackLooted()
        end)
    end
end

-- Auto loot: the items land in your bags while your crosshair is still on the sack.
local function OnSackLootReceived(_, _, _, _, _, _, lootedBySelf)
    if not lootedBySelf then return end
    Dbg("loot received")
    SackLooted()
end

local function StartSackListen()
    if sackListening then return end
    Dbg("crosshair on a sack, listening for loot")
    sackListening = true
    EVENT_MANAGER:RegisterForEvent(SACK_LOOT, EVENT_LOOT_UPDATED, OnSackLootUpdated)
    EVENT_MANAGER:RegisterForEvent(SACK_LOOT, EVENT_LOOT_RECEIVED, OnSackLootReceived)
end

StopSackListen = function(why)
    if sackListening and why then Dbg("stopped listening (" .. why .. ")") end
    sackListening = false
    sackWindowOpen = false
    sackSpot = nil
    EVENT_MANAGER:UnregisterForEvent(SACK_LOOT, EVENT_LOOT_UPDATED)
    EVENT_MANAGER:UnregisterForEvent(SACK_LOOT, EVENT_LOOT_RECEIVED)
    EVENT_MANAGER:UnregisterForEvent(SACK_LOOT, EVENT_LOOT_CLOSED)
end

-- Looks at the crosshair only to know a sack is in front of you; it never opens the chat box.
local function WatchSack()
    local now = GetGameTimeMilliseconds()
    local name = nil
    if not IsUnitInCombat("player") then
        local _
        _, name = GetGameCameraInteractableActionInfo()
    end
    if IsUnitGrouped("player") and IsSackName(name) then
        local _, x, y, z = GetUnitRawWorldPosition("player")
        if not SackAlreadyCalled(x, y, z) then
            sackSeenAt = now
            sackSpot = { x = x, y = y, z = z }
            StartSackListen()
        end
    elseif sackListening and not sackWindowOpen then
        -- while you search the sack the crosshair is blank: keep listening. Something else under
        -- the crosshair (a body, a chest, a door) means you moved on.
        if name ~= nil and name ~= "" then
            StopSackListen("crosshair on " .. name)
        elseif now - sackSeenAt > SACK_LISTEN_MS then
            StopSackListen("no loot came")
        end
    end
end

-- /qol sackdebug: print each step of the heavy sack callout in chat (until the next reload).
function QOL.SackDebug()
    QOL.sackDebug = not QOL.sackDebug
    if not QOL.sackDebug then QOL.Msg("Sack debug off.") return end
    local sv = QOL.SV()
    QOL.Msg("Sack debug on. Heavy sack callout is " .. (sv.sackCallout and "on" or "OFF") ..
        ", you are " .. (IsUnitGrouped("player") and "in a group" or "NOT in a group") ..
        ", game language " .. tostring(GetCVar("Language.2")) .. ". Type /qol sackdebug again to stop.")
end

-- A loading screen (new zone, new instance, a wayshrine): the sacks ahead are new ones.
local function OnSackZoneChange()
    calledSacks = {}
    StopSackListen()
end

------------------------------------------------------------------------------
QOL.CHEST_TEXT = "Chest found (%s)"
QOL.SACK_TEXT = "Heavy sack here"

function QOL.RefreshCallouts()
    local sv = QOL.SV()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_BEGIN_LOCKPICK)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_LOCKPICK_SUCCESS)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_LOCKPICK_FAILED)
    EVENT_MANAGER:UnregisterForUpdate(SACK_UPDATE)
    EVENT_MANAGER:UnregisterForEvent(SACK_UPDATE, EVENT_PLAYER_ACTIVATED)
    StopSackListen()
    EVENT_MANAGER:UnregisterForEvent(SACK_LOOT .. "Fight", EVENT_PLAYER_COMBAT_STATE)
    sackWaiting = false
    if sv.chestCallout then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_BEGIN_LOCKPICK, OnBeginLockpick)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_LOCKPICK_SUCCESS, OnLockpickDone)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_LOCKPICK_FAILED, OnLockpickDone)
    end
    if sv.sackCallout then
        EVENT_MANAGER:RegisterForUpdate(SACK_UPDATE, 300, WatchSack)
        EVENT_MANAGER:RegisterForEvent(SACK_UPDATE, EVENT_PLAYER_ACTIVATED, OnSackZoneChange)
    end
end

function QOL.InitCallouts()
    QOL.RefreshCallouts()
end

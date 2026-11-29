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
--   Sacks:  when your crosshair lands on a Heavy Sack while you are in a group, the box opens
--           with "Heavy sack here". Reads the English name, so it needs the game in English.
-- Never while you are already typing, and once per chest or sack.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "Callouts"
local SACK_UPDATE = QOL.name .. "SackWatch"
local SACK_AGAIN_MS = 60000   -- the same sack is called out again only after a minute away

local lockQuality = nil
local lastSack, lastSackTime = nil, 0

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
        if not CanFill() then return end
        local text = sv.chestText
        if text == nil or text == "" then text = QOL.CHEST_TEXT end
        local message = string.gsub(text, "%%s", QualityWord(quality), 1)
        Fill(message)
    end, 600)
end

------------------------------------------------------------------------------
-- Heavy sacks
------------------------------------------------------------------------------
local function WatchSack()
    if not IsUnitGrouped("player") then return end
    local _, name = GetGameCameraInteractableActionInfo()
    if name == nil or zo_strlower(name) ~= "heavy sack" then return end
    local x, y = GetMapPlayerPosition("player")
    local here = string.format("%d:%.2f:%.2f", GetUnitZoneIndex("player"), x, y)
    local now = GetGameTimeMilliseconds()
    if here == lastSack and now - lastSackTime < SACK_AGAIN_MS then
        lastSackTime = now
        return
    end
    if not CanFill() then return end
    lastSack, lastSackTime = here, now
    local text = QOL.SV().sackText
    if text == nil or text == "" then text = QOL.SACK_TEXT end
    Fill(text)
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
    if sv.chestCallout then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_BEGIN_LOCKPICK, OnBeginLockpick)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_LOCKPICK_SUCCESS, OnLockpickDone)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_LOCKPICK_FAILED, OnLockpickDone)
    end
    if sv.sackCallout then
        EVENT_MANAGER:RegisterForUpdate(SACK_UPDATE, 300, WatchSack)
    end
end

function QOL.InitCallouts()
    QOL.RefreshCallouts()
end

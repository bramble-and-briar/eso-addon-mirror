-- Fishing Assistant v1.0.0
-- A fishing companion for ESO (built for console / PS5).
-- Built with AI assistance (disclosed per ESOUI/Bethesda add-on rules).
--
-- What it does:
--   * Flashes a big REEL IN alert (plus a sound) the moment a fish bites,
--     so you can look away from the screen while you wait. YOU still reel.
--   * Tells you the water type at the hole you are fishing and which two
--     baits that water wants.
--   * Counts your catches: this hole (holes run dry at about 15), this
--     session, and lifetime - split into common fish, rare fish, and bait
--     catches, with a chat callout when a rare fish lands.
--   * Pairs with Roe Counter: this one counts what you CATCH, that one
--     counts what you FILLET and the Perfect Roe you get from it.
--
-- How it works (honest version): the game gives add-ons no "a fish bit"
-- event and no "you caught a fish" event, so the assistant infers them
-- from things the game does expose:
--   * CAST: casting consumes exactly 1 bait, so a bait count going down
--     in your backpack or craft bag means a line just went in the water.
--     (This is the same trick the PC add-on FishBreak documents.)
--   * BITE: while a line is in the water, the assistant polls the game's
--     own interaction prompt; when the prompt becomes "Reel In", a fish
--     is on. This is the one experimental piece - see the README.
--   * CATCH: fish arrive as loot, so EVENT_LOOT_RECEIVED while a line is
--     in the water (or just was) is a catch.
--   * WATER TYPE: read from the fishing hole's name when you interact
--     with it; if that fails, inferred from the first common fish caught
--     there (each common fish lives in exactly one water type).
--   * NEW HOLE: if you cast from noticeably different map coordinates
--     than your last cast, the hole counter restarts.

local ADDON_NAME = "FishingAssistant"

-- The 8 common (white) fish, and the water each one lives in.
local FISH_WATER = {
    ["Slaughterfish"] = "Foul",
    ["Trodh"] = "Foul",
    ["Salmon"] = "River",
    ["River Betty"] = "River",
    ["Spadetail"] = "Lake",
    ["Silverside Perch"] = "Lake",
    ["Dhufish"] = "Saltwater",
    ["Longfin"] = "Saltwater",
}

-- The two baits each water type wants (UESP bait guide).
local WATER_BAIT = {
    ["Foul"] = "Crawlers or Fish Roe",
    ["River"] = "Insect Parts or Shad",
    ["Lake"] = "Guts or Minnow",
    ["Saltwater"] = "Worms or Chub",
}

-- All 9 baits. A bait stack shrinking = a cast. Bait can also be CAUGHT
-- while fishing (the third catch in each water), so catches check here too.
local BAIT_NAMES = {
    ["Simple Bait"] = true,
    ["Crawlers"] = true,
    ["Fish Roe"] = true,
    ["Insect Parts"] = true,
    ["Shad"] = true,
    ["Guts"] = true,
    ["Minnow"] = true,
    ["Worms"] = true,
    ["Chub"] = true,
}

local HOLE_CAPACITY = 15        -- a fishing hole gives about 15 catches, then dries up
local HOLE_WARN_AT = 13         -- start warning "nearly dry" here
local NEW_HOLE_DISTANCE = 0.02  -- map-coordinate distance that counts as a different hole
local CAST_TIMEOUT_MS = 45000   -- line considered dead if no bite by now
local POLL_MS = 150             -- how often the bite check runs while a line is in

local FA = {
    state = "IDLE",             -- IDLE | CAST | BITE
    castAtMs = 0,
    water = nil,                -- "Foul" | "River" | "Lake" | "Saltwater" | nil
    holeX = nil,
    holeY = nil,
    holeCatches = 0,
    session = { catches = 0, common = 0, rare = 0, bait = 0 },
    baitSnapshot = nil,         -- name -> total count, for cast detection
    baitScanPending = false,
    sv = nil,
}

----------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------

local function CleanName(bagId, slotIndex)
    local rawName = GetItemName(bagId, slotIndex)
    if rawName == nil or rawName == "" then return "" end
    return zo_strformat("<<1>>", rawName)
end

local function Chat(msg)
    d("|c7FD4FFFishing Assistant:|r " .. msg)
end

local function NowMs()
    return GetGameTimeMilliseconds()
end

----------------------------------------------------------------------
-- Display
----------------------------------------------------------------------

local function UpdateDisplay()
    if not FishingAssistantWindow then return end
    local s = FA.session
    local life = FA.sv.lifetime

    if FA.water and WATER_BAIT[FA.water] then
        FishingAssistantWindow:GetNamedChild("Water"):SetText(
            FA.water .. " water - bait: " .. WATER_BAIT[FA.water])
    else
        FishingAssistantWindow:GetNamedChild("Water"):SetText(
            "Water: ? - first catch will tell")
    end

    local holeText = "This hole: " .. FA.holeCatches .. " catches (about " ..
        HOLE_CAPACITY .. " per hole)"
    if FA.holeCatches >= HOLE_CAPACITY then
        holeText = holeText .. " - DRY, move on!"
    elseif FA.holeCatches >= HOLE_WARN_AT then
        holeText = holeText .. " - nearly dry"
    end
    FishingAssistantWindow:GetNamedChild("Hole"):SetText(holeText)

    FishingAssistantWindow:GetNamedChild("Session"):SetText(
        "Session: " .. s.catches .. " catches - " .. s.common .. " common, " ..
        s.rare .. " rare, " .. s.bait .. " bait")
    FishingAssistantWindow:GetNamedChild("Lifetime"):SetText(
        "Lifetime: " .. life.catches .. " catches - " .. life.rare .. " rare")
end

local function ShowBiteAlert()
    if FishingAssistantAlert then
        FishingAssistantAlert:SetHidden(false)
    end
    -- Sound is a bonus, never a dependency: guard it so a missing sound
    -- constant on console can never break the alert.
    pcall(function() PlaySound(SOUNDS.LEVEL_UP) end)
end

local function HideBiteAlert()
    if FishingAssistantAlert then
        FishingAssistantAlert:SetHidden(true)
    end
end

----------------------------------------------------------------------
-- State machine
----------------------------------------------------------------------

local function StopPolling()
    EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "Poll")
end

local function SetState(newState)
    FA.state = newState
    if newState == "CAST" then
        FA.castAtMs = NowMs()
        EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "Poll", POLL_MS, FishingAssistant_PollTick)
    else
        StopPolling()
        if newState == "IDLE" then HideBiteAlert() end
    end
end

-- The bite check: scan everything the interaction-prompt call returns
-- for the "Reel In" text. Scanning all returns (instead of trusting one
-- position) keeps this working even if the return order differs on
-- console. Guarded with pcall for the same reason.
local function PromptSaysReelIn()
    local ok, results = pcall(function()
        return { GetGameCameraInteractableActionInfo() }
    end)
    if not ok or results == nil then return false end
    for i = 1, #results do
        local v = results[i]
        if type(v) == "string" and string.find(string.lower(v), "reel", 1, true) then
            return true
        end
    end
    return false
end

function FishingAssistant_PollTick()
    if FA.state == "CAST" then
        if PromptSaysReelIn() then
            SetState("BITE")
            ShowBiteAlert()
            Chat("Fish on - reel in!")
        elseif NowMs() - FA.castAtMs > CAST_TIMEOUT_MS then
            SetState("IDLE")
        end
    elseif FA.state == "BITE" then
        -- Safety net: if the prompt goes away without a catch (fish got
        -- away, or the catch event was missed), don't flash forever.
        if NowMs() - FA.castAtMs > CAST_TIMEOUT_MS then
            SetState("IDLE")
        end
    else
        StopPolling()
    end
end

----------------------------------------------------------------------
-- Hole / water tracking
----------------------------------------------------------------------

local function PlayerMapPos()
    local x, y = GetMapPlayerPosition("player")
    return x, y
end

local function OnCast()
    local x, y = PlayerMapPos()
    if x ~= nil and y ~= nil then
        if FA.holeX == nil or FA.holeY == nil then
            FA.holeX, FA.holeY = x, y
            FA.holeCatches = 0
        else
            local dx = x - FA.holeX
            local dy = y - FA.holeY
            if (dx * dx + dy * dy) > (NEW_HOLE_DISTANCE * NEW_HOLE_DISTANCE) then
                FA.holeX, FA.holeY = x, y
                FA.holeCatches = 0
                -- Water unknown at the new hole unless the interact
                -- name (handled separately) says otherwise.
                FA.water = nil
            end
        end
    end
    SetState("CAST")
    UpdateDisplay()
end

-- Interacting with a hole hands us its name, which carries the water
-- type in English (e.g. "Lake Fishing Hole"). Best-effort: any failure
-- just leaves the first-catch inference to do the job.
local function OnClientInteractResult(eventCode, result, interactTargetName)
    if result ~= INTERACT_RESULT_SUCCESS then return end
    if interactTargetName == nil then return end
    local name = string.lower(interactTargetName)
    if not string.find(name, "fishing", 1, true) then return end
    if string.find(name, "lake", 1, true) then
        FA.water = "Lake"
    elseif string.find(name, "river", 1, true) then
        FA.water = "River"
    elseif string.find(name, "foul", 1, true) then
        FA.water = "Foul"
    elseif string.find(name, "salt", 1, true) or string.find(name, "ocean", 1, true) then
        FA.water = "Saltwater"
    end
    UpdateDisplay()
end

----------------------------------------------------------------------
-- Cast detection (bait snapshot, same pattern as Roe Counter)
----------------------------------------------------------------------

local function CountBaitsInto(counts, bagId)
    local size = GetBagSize(bagId)
    for slotIndex = 0, size - 1 do
        local name = CleanName(bagId, slotIndex)
        if BAIT_NAMES[name] then
            local stack = GetSlotStackSize(bagId, slotIndex)
            if stack and stack > 0 then
                counts[name] = (counts[name] or 0) + stack
            end
        end
    end
end

local function CountVirtualBaitsInto(counts)
    local slotId = GetNextVirtualBagSlotId(BAG_VIRTUAL, nil)
    local guard = 0
    while slotId ~= nil and guard < 10000 do
        guard = guard + 1
        local name = CleanName(BAG_VIRTUAL, slotId)
        if BAIT_NAMES[name] then
            local stack = GetSlotStackSize(BAG_VIRTUAL, slotId)
            if stack and stack > 0 then
                counts[name] = (counts[name] or 0) + stack
            end
        end
        slotId = GetNextVirtualBagSlotId(BAG_VIRTUAL, slotId)
    end
end

local function ComputeBaitSnapshot()
    local counts = {}
    CountBaitsInto(counts, BAG_BACKPACK)
    CountVirtualBaitsInto(counts)
    return counts
end

local function RescanBaits()
    local newCounts = ComputeBaitSnapshot()
    local old = FA.baitSnapshot
    FA.baitSnapshot = newCounts
    if old == nil then return end

    local used = 0
    for name in pairs(BAIT_NAMES) do
        local diff = (old[name] or 0) - (newCounts[name] or 0)
        if diff > 0 then used = used + diff end
    end
    if used > 0 and FA.state == "IDLE" then
        -- Bait only ever leaves the bag one way while standing at a
        -- hole: a cast. (If a bite is already being handled, a second
        -- cast signal is the reel - ignore it.)
        OnCast()
    end
end

local function ScheduleBaitRescan()
    if FA.baitScanPending then return end
    FA.baitScanPending = true
    zo_callLater(function()
        FA.baitScanPending = false
        RescanBaits()
    end, 300)
end

----------------------------------------------------------------------
-- Catch counting
----------------------------------------------------------------------

local function OnLootReceived(eventCode, receivedBy, itemLink, quantity, soundCategory, lootType, isSelf)
    if not isSelf then return end
    -- Only count loot that arrives while a line is in the water or a
    -- bite is up; that is what makes it a catch and not a random drop.
    if FA.state ~= "CAST" and FA.state ~= "BITE" then return end
    if itemLink == nil or itemLink == "" then return end

    local name = zo_strformat("<<1>>", GetItemLinkName(itemLink))
    local n = quantity or 1
    if n < 1 then n = 1 end

    FA.holeCatches = FA.holeCatches + n
    FA.session.catches = FA.session.catches + n
    FA.sv.lifetime.catches = FA.sv.lifetime.catches + n

    if FISH_WATER[name] then
        FA.session.common = FA.session.common + n
        if FA.water == nil then
            FA.water = FISH_WATER[name]
        end
    elseif BAIT_NAMES[name] then
        FA.session.bait = FA.session.bait + n
    else
        -- Not a common fish and not bait: a rare fish (or a wet gunny
        -- sack / similar fishing bonus). Rare fish are the ones that
        -- count toward the fishing achievements, so call them out.
        FA.session.rare = FA.session.rare + n
        FA.sv.lifetime.rare = FA.sv.lifetime.rare + n
        Chat("Rare catch: " .. name .. "! That's " .. FA.session.rare ..
            " this session, " .. FA.sv.lifetime.rare .. " lifetime.")
    end

    SetState("IDLE")
    UpdateDisplay()
end

----------------------------------------------------------------------
-- Window position
----------------------------------------------------------------------

function FishingAssistant_OnMoveStop()
    if FA.sv then
        FA.sv.offsetX = FishingAssistantWindow:GetLeft()
        FA.sv.offsetY = FishingAssistantWindow:GetTop()
    end
end

local function RestoreWindowPosition()
    if FA.sv.offsetX ~= nil and FA.sv.offsetY ~= nil then
        FishingAssistantWindow:ClearAnchors()
        FishingAssistantWindow:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, FA.sv.offsetX, FA.sv.offsetY)
    end
    FishingAssistantWindow:SetHidden(not FA.sv.showWindow)
end

----------------------------------------------------------------------
-- Init + slash commands
----------------------------------------------------------------------

local function OnPlayerActivated()
    -- Zone changes and reloads end any fishing state cleanly.
    SetState("IDLE")
    FA.baitSnapshot = ComputeBaitSnapshot()
    UpdateDisplay()
end

local function OnAddOnLoaded(eventCode, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    local defaults = {
        lifetime = { catches = 0, rare = 0 },
        showWindow = true,
        offsetX = nil,
        offsetY = nil,
    }
    FA.sv = ZO_SavedVars:NewAccountWide("FishingAssistantSavedVariables", 1, nil, defaults)

    FA.baitSnapshot = ComputeBaitSnapshot()
    RestoreWindowPosition()
    UpdateDisplay()

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "Backpack", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, ScheduleBaitRescan)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "Backpack", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "Virtual", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, ScheduleBaitRescan)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "Virtual", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_VIRTUAL)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "Loot", EVENT_LOOT_RECEIVED, OnLootReceived)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "Interact", EVENT_CLIENT_INTERACT_RESULT, OnClientInteractResult)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "Activated", EVENT_PLAYER_ACTIVATED, OnPlayerActivated)

    SLASH_COMMANDS["/fish"] = function(args)
        if args == "hide" then
            FA.sv.showWindow = false
            FishingAssistantWindow:SetHidden(true)
        elseif args == "show" then
            FA.sv.showWindow = true
            FishingAssistantWindow:SetHidden(false)
            UpdateDisplay()
        elseif args == "reset" then
            FA.session = { catches = 0, common = 0, rare = 0, bait = 0 }
            FA.holeCatches = 0
            Chat("Session counter reset.")
            UpdateDisplay()
        elseif args == "test" then
            -- Preview the bite alert without waiting for a fish.
            ShowBiteAlert()
            zo_callLater(HideBiteAlert, 2500)
        else
            Chat("Commands: /fish show|hide|reset|test")
        end
    end
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)

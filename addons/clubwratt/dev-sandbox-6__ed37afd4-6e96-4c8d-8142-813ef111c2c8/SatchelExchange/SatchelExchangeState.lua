-- SatchelExchangeState.lua: Pure data initialization
-- Creates the initial state structure (defaults).

local SatchelExchangeState = {}

---@return SatchelExchangeRunState
function SatchelExchangeState.CreateRun()
    return {
        active = false,
        phase = "idle",
        token = 0,
        entryIndex = nil,
        itemLink = nil,
        itemId = nil,
        entryName = nil,
        startedAtMs = 0,
    }
end

---@return SatchelExchangeState
function SatchelExchangeState.Create()
    return {
        savedVars = {
            enabled = true,
            watchdogMs = 4000,
            autoCloseStore = true,
            resumeWindowMs = 60000,
            autoUnbox = true,
            unboxTimeoutMs = 5000,
            -- Opt-in: opening every container a player receives is theirs to turn on.
            autoOpenMode = "off",
            openGeodes = false,
            -- The game's Unopened items are kept as they are: each kind is opened only
            -- once its own switch is on (BagUtils.UNOPENED_GROUPS maps item to switch;
            -- openUnopenedOther is for the rest: antiquity leads, the Nowhere Key).
            openSurveyAlchemist = false,
            openSurveyBlacksmith = false,
            openSurveyClothier = false,
            openSurveyEnchanter = false,
            openSurveyJewelry = false,
            openSurveyWoodworker = false,
            openWritAlchemy = false,
            openWritBlacksmithing = false,
            openWritClothier = false,
            openWritEnchanting = false,
            openWritJewelry = false,
            openWritProvisioning = false,
            openWritWoodworking = false,
            openTreasureMaps = false,
            openUnopenedOther = false,
            -- Contents can land beside a stack the bag already holds; merge them.
            stackAfterOpening = true,
            -- The player's list. A plain container or an event box is opened only
            -- once its own item id is in openContainers; knownContainers names
            -- every one the addon has met, which is what the settings page offers;
            -- toldContainers holds the ones already announced as left shut, or
            -- decided on in the settings, so each is announced once (ListActions).
            openContainers = {},
            knownContainers = {},
            toldContainers = {},
            announceKeptBoxed = true,
        },
        run = SatchelExchangeState.CreateRun(),
        session = {
            resumeItemLink = nil,
            resumeArmedAtMs = 0,
            buysThisSession = 0,
        },
        list = {
            lastAnnouncedAtMs = nil,
        },
        unbox = {
            active = false,
            pendingItemLink = nil,
            expectItemId = nil,
            expectDeadlineMs = 0,
            queue = {},
            queuedSource = {},
            skipped = {},
            inFlight = nil,
            resendSends = 0,
            resendUniqueId = nil,
            startedAtMs = 0,
            openedCount = 0,
            lastOpenedAtMs = 0,
            stackSentAtMs = 0,
            stackGaveUp = false,
            attemptIntervalMs = 0,
            nextAttemptAtMs = 0,
            attemptCount = 0,
            itemBlockSinceMs = 0,
            lastBlockKey = nil,
            lootWatchUntilMs = 0,
        },
    }
end

---Carry saved settings of an earlier release over to today's shape.
---
---0.11 and 0.12 had one switch, openUnopened, labelled "Open unopened maps,
---surveys and writs". Each kind now has its own; the surveys, writs and maps
---start at the value the single switch had, so the addon opens what the
---player asked for until they narrow it. The switch for the rest of the
---Unopened type (antiquity leads, the Nowhere Key) starts off: the old switch
---opened those too, but its label never named them. The old key is removed,
---so this happens once.
---@param savedVars SatchelExchangeSavedVars
function SatchelExchangeState.MigrateSavedVars(savedVars)
    local openUnopened = savedVars["openUnopened"]
    if openUnopened == nil then
        return
    end
    for _, group in ipairs(SatchelExchange.BagUtils.UNOPENED_GROUPS) do
        for _, entry in ipairs(group.entries) do
            -- An entry with an item id is one of the kinds the old label named.
            savedVars[entry.setting] = entry.itemId ~= nil and openUnopened == true
        end
    end
    savedVars["openUnopened"] = nil
end

SatchelExchange.State = SatchelExchangeState

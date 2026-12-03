-- ErrorCatcherLedgerActions.lua: where the add-on pool changed, by scene, and what happened while it rose
--
-- The pool and the Lua heap are read each time the scene under way begins to leave, so that what the next
-- scene allocates as it builds and shows counts to that scene, and their change goes to the scene's entry.
-- The stretch from leaving a zone to some seconds after arriving in the next is an entry of its own. A few
-- game events are counted as they come. Whenever the pool stands above the last line written, a minute or
-- more after it, a line says by how much, in which scenes, and how often each event came in that stretch.
-- The entries are the record's own (SessionActions keeps them in the saved variables), so the UI load after
-- one the game ended words where its pool went.
local LedgerActions = {}

local Log = ErrorCatcher.LogUtils
local GameUtils = ErrorCatcher.GameUtils
local LedgerUtils = ErrorCatcher.LedgerUtils
local SessionUtils = ErrorCatcher.SessionUtils

local EVENT_NAMESPACE = ErrorCatcher.name .. "_Ledger"
-- Lines for a stretch per UI load, and listings of every scene.
local MAX_LINES = 100
local MAX_LISTINGS = 12
-- The scenes are listed again when the pool stands this far above the last listing.
local LISTING_STEP_MB = 5
-- An arrival lasts this long after the world is entered: the add-ons' work on arriving is counted to it.
local ARRIVAL_SECONDS = 20

-- The events counted, each with its words. One this client lacks is passed over. None of them comes more
-- than a few times a second, and each costs one addition: the events of combat and of every unit in sight
-- are left alone, since a handler there would add to what is measured.
local COUNTED = {
    { "EVENT_LOOT_RECEIVED", "loot" },
    { "EVENT_INVENTORY_SINGLE_SLOT_UPDATE", "slot updates" },
    { "EVENT_INVENTORY_FULL_UPDATE", "full inventory updates" },
    { "EVENT_CLIENT_INTERACT_RESULT", "interactions" },
    { "EVENT_CRAFT_COMPLETED", "crafts" },
    { "EVENT_CURRENCY_UPDATE", "currency updates" },
    { "EVENT_EXPERIENCE_GAIN", "experience gains" },
    { "EVENT_PLAYER_COMBAT_STATE", "combat changes" },
    { "EVENT_EFFECT_CHANGED", "effects on the player", unitTag = "player" },
    { "EVENT_CHAT_MESSAGE_CHANNEL", "chat messages" },
    { "EVENT_GUILD_MEMBER_PLAYER_STATUS_CHANGED", "guild status changes" },
    { "EVENT_FRIEND_PLAYER_STATUS_CHANGED", "friend status changes" },
    { "EVENT_MAIL_INBOX_UPDATE", "mail updates" },
    { "EVENT_ZONE_CHANGED", "subzone changes" },
    { "EVENT_RETICLE_TARGET_CHANGED", "reticle targets" },
    { "EVENT_MOUNTED_STATE_CHANGED", "mount changes" },
}

---@return ErrorCatcherLedger
local function Ledger()
    return ErrorCatcher.state.ledger
end

---The HUD is two scenes, one with the cursor: they change places at every menu and count as one.
---@param name any
---@return string
local function SceneName(name)
    name = tostring(name)
    return name == "hudui" and "hud" or name
end

---@return number|nil pool, number|nil heap, number clock nil when the game gives no pool figure
local function ReadNow()
    local pool = GameUtils.Read("GetTotalUserAddOnMemoryPoolUsageMB")
    if type(pool) ~= "number" then
        return nil, nil, 0
    end
    return pool, GameUtils.HeapMB(), GameUtils.GameClock()
end

---End the stretch under way at a reading, counting it to its scene, and begin the next from that reading.
---@param ledger ErrorCatcherLedger
---@param pool number
---@param heap number|nil
---@param clock number
local function Close(ledger, pool, heap, clock)
    if ledger.spanPool then
        local name = ledger.place or LedgerUtils.BETWEEN
        local megabytes = pool - ledger.spanPool
        local heapBy = heap and ledger.spanHeap and (heap - ledger.spanHeap) or 0
        local seconds = math.max(0, clock - ledger.spanClock)
        LedgerUtils.Add(ledger.places, name, megabytes, heapBy, seconds)
        LedgerUtils.Add(ledger.window, name, megabytes, heapBy, seconds)
    end
    ledger.spanPool, ledger.spanHeap, ledger.spanClock = pool, heap, clock
end

---Give the stretch under way its scene. The same scene again right after itself is no new visit.
---@param ledger ErrorCatcherLedger
---@param name string
local function Name(ledger, name)
    ledger.place = name
    local place = LedgerUtils.Place(ledger.places, name)
    if name ~= ledger.lastPlace then
        ledger.lastPlace = name
        place.n = place.n + 1
    end
    if not place.by then
        place.by = ledger.shownBy[name]
    end
end

---What was counted besides the events, since the last line: hooks placed, dialogs, errors, map pins built.
---@param ledger ErrorCatcherLedger
---@param pinsBuilt number|nil
---@return string[]
local function Extra(ledger, pinsBuilt)
    local counters, mark = ErrorCatcher.state.counters, ledger.mark
    local extra = {}
    local function Since(label, now, before)
        if type(now) == "number" and type(before) == "number" and now > before then
            extra[#extra + 1] = string.format("%s %d", label, now - before)
        end
    end
    Since("hook calls by add-ons", counters.hooks, mark.hooks)
    Since("dialogs", counters.dialogs, mark.dialogs)
    Since("errors", counters.errors, mark.errors)
    Since("map pin controls built", pinsBuilt, mark.pins)
    return extra
end

---Move the mark to a reading: the next line counts from here.
---@param ledger ErrorCatcherLedger
---@param pool number
---@param heap number|nil
---@param clock number
---@param pinsBuilt number|nil
local function Mark(ledger, pool, heap, clock, pinsBuilt)
    local counters, mark = ErrorCatcher.state.counters, ledger.mark
    mark.pool, mark.heap, mark.clock = pool, heap, clock
    mark.hooks, mark.dialogs, mark.errors = counters.hooks, counters.dialogs, counters.errors
    mark.pins = pinsBuilt or mark.pins
    LedgerUtils.Clear(ledger.window)
    local counts = ledger.counts
    for index = 1, #counts do
        counts[index] = 0
    end
end

---The scenes of this UI load so far, as a line.
---@param ledger ErrorCatcherLedger
---@param pool number The pool now
---@return string|nil
local function Listing(ledger, pool)
    local words = LedgerUtils.Words(ledger.places, LedgerUtils.MAX_NAMED, LedgerUtils.MIN_NAMED_MB)
    if not words then
        return nil
    end
    return string.format("pool change by scene this UI load (add-on pool now %.1f MB, %s since this add-on's load event): %s",
        pool, LedgerUtils.Signed(LedgerUtils.Total(ledger.places)), words)
end

---Write the scenes so far, under a few words that say why now.
---@param why string
function LedgerActions.WriteListing(why)
    local ledger = Ledger()
    if not ledger.started or ledger.listings >= MAX_LISTINGS then
        return
    end
    local pool, heap, clock = ReadNow()
    if not pool then
        return
    end
    Close(ledger, pool, heap, clock)
    local line = Listing(ledger, pool)
    if line then
        ledger.listings = ledger.listings + 1
        ledger.listedPool = pool
        Log.Line("%s | %s", line, why)
    end
end

---The scenes so far as a line, written nowhere; nil when nothing is counted.
---@return string|nil
function LedgerActions.Describe()
    local ledger = Ledger()
    if not ledger.started then
        return nil
    end
    local pool, heap, clock = ReadNow()
    if not pool then
        return nil
    end
    Close(ledger, pool, heap, clock)
    return Listing(ledger, pool)
end

---The arrival is over: what came since the zone before was left is counted to it, and the scene now begins.
---@param ledger ErrorCatcherLedger
---@param sample ErrorCatcherMemorySample
local function EndArrival(ledger, sample)
    Close(ledger, sample.used, sample.heap, sample.gameClock)
    ledger.arriving, ledger.activatedClock = false, nil
    Name(ledger, SceneName(GameUtils.SceneName()))
    if not ledger.mark.pool then
        -- The first arrival of the UI load: the lines count from its end, not from the add-ons loading.
        Mark(ledger, sample.used, sample.heap, sample.gameClock, sample.pinsBuilt)
        ledger.listedPool = sample.used
    end
end

---A stretch in which the pool changed, as a line; the mark moves to it.
---@param ledger ErrorCatcherLedger
---@param sample ErrorCatcherMemorySample
local function WriteStretch(ledger, sample)
    -- The stretch under way is counted up to this reading, so the scenes of the line add up to its figure.
    Close(ledger, sample.used, sample.heap, sample.gameClock)
    local mark = ledger.mark
    if ledger.lines < MAX_LINES then
        ledger.lines = ledger.lines + 1
        Log.Line("pool change: add-on pool %.1f MB, %s in %s%s; by scene: %s; counted in that time: %s%s | %d s after UI load, zone=%s",
            sample.used, LedgerUtils.Signed(sample.used - mark.pool), SessionUtils.Span(sample.gameClock - mark.clock),
            sample.heap and mark.heap and string.format(" (Lua heap %s)", LedgerUtils.Signed(sample.heap - mark.heap)) or "",
            LedgerUtils.Words(ledger.window, LedgerUtils.MAX_NAMED, 0) or "none read",
            LedgerUtils.CountWords(ledger.labels, ledger.counts, Extra(ledger, sample.pinsBuilt)),
            ledger.lines == MAX_LINES and " (the last such line of this UI load)" or "",
            sample.age, sample.zone or "?")
    end
    Mark(ledger, sample.used, sample.heap, sample.gameClock, sample.pinsBuilt)
    if ledger.listedPool and sample.used >= ledger.listedPool + LISTING_STEP_MB then
        LedgerActions.WriteListing(string.format("written every %d MB the pool rises", LISTING_STEP_MB))
    end
end

---With every memory reading: an arrival that has lasted its time ends, and a stretch that is worth a line gets one.
---@param sample ErrorCatcherMemorySample
function LedgerActions.OnReading(sample)
    local ledger = Ledger()
    if not ledger.started then
        return
    end
    if ledger.arriving then
        if ledger.activatedClock and sample.gameClock - ledger.activatedClock >= ARRIVAL_SECONDS then
            EndArrival(ledger, sample)
        end
        return
    end
    local mark = ledger.mark
    if mark.pool and LedgerUtils.Reason(sample.used, sample.rangeHigh, mark.pool, sample.gameClock - mark.clock) then
        WriteStretch(ledger, sample)
    end
end

---A scene changed its state. Called by TrailActions' hook, which every scene's every state goes through.
---@param name string
---@param newState any
function LedgerActions.OnScene(name, newState)
    local ledger = Ledger()
    if not ledger.started or ledger.arriving then
        return
    end
    name = SceneName(name)
    local hiding = rawget(_G, "SCENE_HIDING")
    if hiding ~= nil and newState == hiding then
        -- The scene under way begins to leave: from here on the pool is the next scene's.
        if ledger.place == name then
            local pool, heap, clock = ReadNow()
            if pool then
                Close(ledger, pool, heap, clock)
                ledger.place = nil
            end
        end
        return
    end
    local showing, shown = rawget(_G, "SCENE_SHOWING"), rawget(_G, "SCENE_SHOWN")
    if (showing ~= nil and newState == showing) or (shown ~= nil and newState == shown) then
        if ledger.place == nil then
            Name(ledger, name)
        elseif ledger.place ~= name then
            -- A scene that shows with none seen leaving before it.
            local pool, heap, clock = ReadNow()
            if pool then
                Close(ledger, pool, heap, clock)
                Name(ledger, name)
            end
        end
    end
end

---A scene was shown from add-on code: its entry says by whom. Called by ButtonActions, which sees the stack.
---@param sceneName any
---@param addons string[] The add-ons on the stack, innermost first
function LedgerActions.ShownBy(sceneName, addons)
    local ledger = Ledger()
    local name = SceneName(sceneName)
    if ledger.shownBy[name] or #addons == 0 then
        return
    end
    local by = table.concat(addons, ", ")
    if #by > LedgerUtils.MAX_BY_CHARS then
        by = string.sub(by, 1, LedgerUtils.MAX_BY_CHARS) .. "..."
    end
    ledger.shownBy[name] = by
    local place = ledger.places[name]
    if place and not place.by then
        place.by = by
    end
end

local function OnDeactivated()
    local ledger = Ledger()
    if not ledger.started then
        return
    end
    local pool, heap, clock = ReadNow()
    if pool then
        Close(ledger, pool, heap, clock)
    else
        -- A stretch that cannot be ended is let go: its scene's time is not the arrival's.
        ledger.spanPool = nil
    end
    ledger.arriving, ledger.activatedClock = true, nil
    -- Every loading screen is a visit, two in a row too.
    ledger.lastPlace = nil
    Name(ledger, LedgerUtils.ARRIVAL)
end

local function OnActivated()
    local ledger = Ledger()
    if ledger.started and ledger.arriving then
        ledger.activatedClock = GameUtils.GameClock()
    end
end

---Count the events of the list above. A handler is one addition and cannot fail, so it runs unguarded.
---@param ledger ErrorCatcherLedger
local function CountEvents(ledger)
    local counts, labels = ledger.counts, ledger.labels
    for _, entry in ipairs(COUNTED) do
        local event = _G[entry[1]]
        if event ~= nil then
            local index = #labels + 1
            local name = EVENT_NAMESPACE .. index
            counts[index] = 0
            EVENT_MANAGER:RegisterForEvent(name, event, function()
                counts[index] = counts[index] + 1
            end)
            local kept = true
            if entry.unitTag then
                -- An event of every unit in sight is counted for the player alone, or not at all.
                local filter = rawget(_G, "REGISTER_FILTER_UNIT_TAG")
                local ok, added = false, nil
                if filter ~= nil then
                    ok, added = pcall(function()
                        return EVENT_MANAGER:AddFilterForEvent(name, event, filter, entry.unitTag)
                    end)
                end
                kept = ok and added ~= false
                if not kept then
                    EVENT_MANAGER:UnregisterForEvent(name, event)
                end
            end
            if kept then
                labels[index] = entry[2]
            end
        end
    end
end

---At this add-on's own load event: the first stretch is the add-ons loading and the arrival after it.
function LedgerActions.Start()
    local ledger = Ledger()
    local pool, heap, clock = ReadNow()
    if not pool then
        return
    end
    ledger.started = true
    Close(ledger, pool, heap, clock)
    ledger.arriving = true
    Name(ledger, LedgerUtils.ARRIVAL)
    -- The record holds the entries themselves: whatever the game saves last is where the pool went.
    local record = ErrorCatcher.state.session.record
    if record then
        record.places = ledger.places
    end
    CountEvents(ledger)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_PLAYER_DEACTIVATED, GameUtils.Guard("Ledger.OnDeactivated", OnDeactivated))
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_PLAYER_ACTIVATED, GameUtils.Guard("Ledger.OnActivated", OnActivated))
end

ErrorCatcher.LedgerActions = LedgerActions

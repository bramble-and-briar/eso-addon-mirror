-- On console the game saves the whole profile each time the map, inventory, guild store and other menus close.
-- That save can freeze the screen for a moment. This skips it there and lets it happen when it cannot be felt.
-- /menufix turns it off and on. /menucheck finds out what is behind a freeze that is left.
local NAME = "MenuFreezeStopper"
local EM = EVENT_MANAGER
local GAME, CLEANUP = "The game's own menus", "Memory cleanup (all add-ons)"
local PAUSE_MS = 80             -- a frame this long can be felt
local RESTART_MS, GIVE_UP_MS = 3000, 60000
local NEAR_MS = 3000            -- a pause this soon after a screen change belongs to it

local window, label
local state = "off"             -- off, watching, caught, reading
local armedAt, startedAt, lastAt, changedAt, longest, where, wait, worker, early
local fresh = false             -- the profiler was restarted in the last frame
local FixState
local sample                    -- a file name nothing could be made of

-- The save is swapped for a harmless function of the game's own. The real one goes back in place:
--   while the settings menus are open, so changed settings are always saved,
--   and now and then for one menu outside a fight, if the game does not let add-ons save during loading screens.
local LET_THROUGH_MS = 20 * 60000
local SETTINGS = { gamepad_options_root = true, gamepad_options_panel = true }
local fixOn, fixReady = true, false
local realSave, lastSave, unsaved, letting, inSettings
local canSave = false           -- whether add-ons may start the save themselves

local function Swap()
    ZO_SavePlayerConsoleProfile = (fixOn and fixReady and not letting and not inSettings) and ZO_IsConsoleOrGameCoreUI or realSave
end

function FixState()
    if not fixReady then return "not available" end
    return (fixOn and "on" or "off") .. (canSave and ", saves while loading" or ", saves every 20 min")
end

-- Runs after the menu's own closing work is done.
local function MenuChanged(scene, _, new)
    if not fixReady then return end
    local name = scene:GetName()
    if name == "hud" or name == "hudui" then return end
    local now = GetGameTimeMilliseconds()
    if SETTINGS[name] then
        if new == SCENE_SHOWING then
            inSettings = name
        elseif new == SCENE_HIDDEN and inSettings == name then
            inSettings, lastSave, unsaved = nil, now, false
        end
    elseif new == SCENE_SHOWING then
        letting = nil
    elseif new == SCENE_HIDING then
        if not canSave and now - lastSave > LET_THROUGH_MS and not IsUnitInCombat("player") then letting = name end
    elseif new == SCENE_HIDDEN then
        if letting == name then
            letting, lastSave, unsaved = nil, now, false
        else
            unsaved = true
        end
    end
    Swap()
end

-- A loading screen, or logging out: nobody feels a save here.
local function Leaving()
    letting, inSettings = nil, nil
    Swap()
    if canSave and unsaved then
        if pcall(realSave) then
            unsaved, lastSave = false, GetGameTimeMilliseconds()
        else
            canSave = false
        end
    end
end

local function Show(text)
    if not window then
        window = WINDOW_MANAGER:CreateTopLevelWindow("MenuFreezeStopperWindow")
        window:SetDrawTier(DT_HIGH)
        window:SetDimensions(860, 480)
        window:SetAnchor(TOP, GuiRoot, TOP, 0, 110)
        local back = WINDOW_MANAGER:CreateControl(nil, window, CT_TEXTURE)
        back:SetAnchorFill(window)
        back:SetColor(0, 0, 0, 0.88)
        label = WINDOW_MANAGER:CreateControl(nil, window, CT_LABEL)
        label:SetAnchor(TOPLEFT, window, TOPLEFT, 24, 18)
        label:SetDimensions(812, 444)
        label:SetFont("$(GAMEPAD_MEDIUM_FONT)|27|soft-shadow-thick")
        label:SetColor(1, 1, 1, 1)
    end
    label:SetText(text)
    window:SetHidden(false)
end

local function InMenu()
    return not (SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui") or SCENE_MANAGER:IsShowingBaseScene())
end

-- The game's own files give nothing. Anything else is an add-on, whatever its path looks like on this machine.
local function AddOnOf(file)
    if not file or file == "" then return end
    local path = file:gsub("\\", "/")
    if path:lower():find("esoui/", 1, true) then return end
    local name = path:match("[Aa][Dd][Dd][Oo][Nn][Ss]/([^/]+)/") or path:match("([^/:@]+)/[^/]+$") or path:match("([^/:@]+)%.lua")
    if not name then sample = sample or file end
    return name
end

local function Breathe(count)
    if count % 2000 == 0 then coroutine.yield() end
end

local function FunctionName(kind, index)
    if kind == SCRIPT_PROFILER_RECORD_DATA_TYPE_CFUNCTION then return GetScriptProfilerCFunctionInfo(index) end
    if kind == SCRIPT_PROFILER_RECORD_DATA_TYPE_CLOSURE then
        local name, file, line = GetScriptProfilerClosureInfo(index)
        return string.format("%s (%s:%d)", tostring(name), tostring(file):match("[^/\\]+$") or "?", line or 0)
    end
end

local function ReadFrame(frame, totals, functions)
    local count = GetScriptProfilerFrameNumRecords(frame)
    local spent, caller, owner, kinds, indexes = {}, {}, {}, {}, {}
    for i = 1, count do
        local index, from, to, parent, kind = GetScriptProfilerRecordInfo(frame, i)
        spent[i] = (spent[i] or 0) + (to - from) / 1000000
        caller[i], kinds[i], indexes[i] = parent, kind, index
        if kind == SCRIPT_PROFILER_RECORD_DATA_TYPE_CLOSURE then
            local _, file = GetScriptProfilerClosureInfo(index)
            owner[i] = AddOnOf(file)
        elseif kind == SCRIPT_PROFILER_RECORD_DATA_TYPE_GARBAGE_COLLECTION then
            owner[i] = CLEANUP
        end
        -- Time spent in something it called is counted there, not twice.
        if parent then spent[parent] = (spent[parent] or 0) - (to - from) / 1000000 end
        Breathe(i)
    end
    local scripts = 0
    for i = 1, count do
        local at, steps = i, 0
        while at and not owner[at] and steps < 200 do at, steps = caller[at], steps + 1 end
        local who = at and owner[at] or GAME
        totals[who] = (totals[who] or 0) + spent[i]
        scripts = scripts + spent[i]
        if spent[i] > 0.05 then
            local name = FunctionName(kinds[i], indexes[i])
            if name then functions[name] = (functions[name] or 0) + spent[i] end
        end
        Breathe(i)
    end
    return scripts
end

-- The add-ons with the most saved data. More of it can make the save slower.
local function SavedData()
    local list = {}
    local ok = pcall(function()
        local manager = GetAddOnManager()
        for i = 1, manager:GetNumAddOns() do
            local mb = manager:GetUserAddOnSavedVariablesDiskUsageMB(i)
            if mb and mb > 0 then list[#list + 1] = { name = manager:GetAddOnInfo(i), mb = mb } end
        end
    end)
    if not ok then return "unknown" end
    local total = 0
    for _, a in ipairs(list) do total = total + a.mb end
    table.sort(list, function(a, b) return a.mb > b.mb end)
    local text = string.format("%.2f MB", total)
    for i = 1, zo_min(3, #list) do text = text .. string.format("%s %s %.2f", i == 1 and "  (" or ",", list[i].name, list[i].mb) end
    return text .. (#list > 0 and ")" or "")
end

local function Read()
    local starts, worst = {}, nil
    for f = 1, GetScriptProfilerNumFrames() do
        if GetScriptProfilerFrameNumRecords(f) > 0 then
            local _, from = GetScriptProfilerRecordInfo(f, 1)
            starts[#starts + 1] = { frame = f, at = from }
        end
        Breathe(f)
    end
    for i = 1, #starts - 1 do
        local ms = (starts[i + 1].at - starts[i].at) / 1000000
        if not worst or ms > worst.ms then worst = { frame = starts[i].frame, ms = ms } end
    end
    if not worst then return Show("Menu Check saw a pause but could not read the timings.\nPlease send me a picture of this.") end

    local totals, functions = {}, {}
    local scripts = ReadFrame(worst.frame, totals, functions)
    local names, addons = {}, 0
    totals["Loading and drawing (not scripts)"] = zo_max(0, worst.ms - scripts)
    for who, ms in pairs(totals) do
        if ms >= 0.5 then names[#names + 1] = { who = who, ms = ms } end
    end
    table.sort(names, function(a, b) return a.ms > b.ms end)
    for _, n in ipairs(names) do
        if n.who ~= GAME and n.who ~= CLEANUP and not n.who:find("^Loading and") then addons = addons + n.ms end
    end

    local text = string.format("|cFFD84DMENU CHECK|r   pause: %d ms, %s", zo_round(worst.ms), where)
    for i = 1, zo_min(5, #names) do
        text = text .. string.format("\n|c8FD0FF%d ms|r  %s", zo_round(names[i].ms), names[i].who)
    end
    text = text .. string.format("\nAll add-ons together: %d ms", zo_round(addons))
    if GetTotalUserAddOnMemoryPoolUsageMB and GetTotalUserAddOnMemoryPoolCapacityMB then
        text = text .. string.format("   Memory: %d of %d MB", GetTotalUserAddOnMemoryPoolUsageMB(), GetTotalUserAddOnMemoryPoolCapacityMB())
    end
    local slow = {}
    for name, ms in pairs(functions) do slow[#slow + 1] = { name = name, ms = ms } end
    table.sort(slow, function(a, b) return a.ms > b.ms end)
    text = text .. "\n|cFFD84DSlowest functions|r"
    for i = 1, zo_min(3, #slow) do text = text .. string.format("\n%d ms  %s", zo_round(slow[i].ms), slow[i].name) end
    text = text .. "\nSaved data: " .. SavedData()
    text = text .. "\nFix: " .. FixState()
    Show(text .. "\nTake a picture of this. /menucheck closes it.")
end

local function Finish(message)
    if IsScriptProfilerEnabled() then StopScriptProfiler() end
    EM:UnregisterForUpdate(NAME)
    state = "off"
    if message then Show(message) end
end

local function Update()
    local now = GetGameTimeMilliseconds()
    if state == "watching" then
        local frame = now - lastAt
        lastAt = now
        local skip = fresh or now - armedAt < 1500          -- closing the chat box is not what is being measured
        fresh = false
        if not skip then
            local near = now - frame - changedAt < NEAR_MS
            if not near and not InMenu() and frame >= PAUSE_MS and not early then
                early = { at = now, ms = frame }            -- may be a menu about to open; the next second tells
            elseif early and changedAt >= early.at then
                longest = zo_max(longest, early.ms)
                state, wait, where, early = "caught", 1, "just before a menu opened", nil
                return
            elseif early and now - early.at > 1000 then
                early = nil                                 -- nothing to do with a menu
                startedAt = 0
            end
            if near or InMenu() then
                if frame > longest then longest = frame end
                if frame >= PAUSE_MS then
                    where = InMenu() and (near and "as a menu opened" or "in a menu") or "as a menu closed"
                    state, wait = "caught", 3       -- a few more frames, so the slow one has an end to measure to
                    return
                end
            end
        end
        if now - armedAt > GIVE_UP_MS then
            Finish(string.format("|cFFD84DMENU CHECK|r   no pause found in one minute.\nThe longest frame around menus was %d ms.\nThat is not a freeze, just the game fading menus in and out.\nTake a picture of this. /menucheck closes it.", longest) .. "\nFix: " .. FixState())
        elseif now - startedAt > RESTART_MS and not early then
            -- Starting afresh now and then keeps the recording small.
            StopScriptProfiler()
            StartScriptProfiler()
            startedAt, fresh = now, true
        end
    elseif state == "caught" then
        wait = wait - 1
        if wait <= 0 then
            StopScriptProfiler()
            state = "reading"
            Show("Caught a pause. Reading the results...")
            worker = coroutine.create(Read)
        end
    elseif state == "reading" then
        local ok, problem = coroutine.resume(worker)
        if not ok then
            Finish("Menu Check hit a problem:\n" .. tostring(problem))
        elseif coroutine.status(worker) == "dead" then
            Finish()
        end
    end
end

local function SceneChanged()
    if state ~= "watching" then return end
    changedAt = GetGameTimeMilliseconds()
    if InMenu() then window:SetHidden(true) end
end

local listening
SLASH_COMMANDS["/menucheck"] = function()
    if state ~= "off" then return Finish("Menu Check stopped.") end
    if window and not window:IsHidden() then return window:SetHidden(true) end
    if not StartScriptProfiler then return Show("This version of the game does not offer timings to add-ons.") end
    if not listening then
        listening = true
        SCENE_MANAGER:RegisterCallback("SceneStateChanged", SceneChanged)
    end
    local now = GetGameTimeMilliseconds()
    state, armedAt, startedAt, lastAt = "watching", now, now, now
    changedAt, longest, sample, early = -NEAR_MS, 0, nil, nil
    StartScriptProfiler()
    EM:RegisterForUpdate(NAME, 0, Update)
    Show("|cFFD84DMENU CHECK|r is watching for one minute.\nOpen and close the menu that freezes, a few times.\nA box appears when it catches a pause.")
end

EM:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= NAME then return end
    EM:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    realSave = ZO_SavePlayerConsoleProfile
    if not realSave or not ZO_IsConsoleOrGameCoreUI or not ZO_IsConsoleOrGameCoreUI() then return end
    fixReady, lastSave, unsaved = true, GetGameTimeMilliseconds(), false
    canSave = not (IsPrivateFunction("SavePlayerConsoleProfile") or IsProtectedFunction("SavePlayerConsoleProfile"))
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", MenuChanged)
    EM:RegisterForEvent(NAME, EVENT_PLAYER_DEACTIVATED, Leaving)
    Swap()
end)

SLASH_COMMANDS["/menufix"] = function()
    if state ~= "off" then Finish() end
    fixOn = not fixOn
    if fixReady then Swap() end
    Show("|cFFD84DMENU FREEZE STOPPER|r is " .. (fixReady and (fixOn and "ON" or "OFF") or "not available here") .. ".\n/menucheck closes this.")
end

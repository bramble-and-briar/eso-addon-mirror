-- Standalone gamepad quest dialogue automation. No saved variables,
-- chat output, libraries, or replacement of protected game functions.
local NAME = "JHQuestSkip"
local MAX_STEPS = 64
local MAX_READY_WAIT = 1200
local priority = {}
local function addRank(rank, ...)
    for i = 1, select("#", ...) do
        local id = _G[select(i, ...)]
        if type(id) == "number" then priority[id] = rank end
    end
end
addRank(1, "CHATTER_COMPLETE_QUEST", "CHATTER_START_COMPLETE_QUEST")
addRank(2, "CHATTER_GENERIC_ACCEPT", "CHATTER_START_NEW_QUEST_BESTOWAL")
addRank(3, "CHATTER_START_ADVANCE_COMPLETABLE_QUEST_CONDITIONS", "CHATTER_START_GIVE_ITEM")
-- Optional dedicated variants, if defined by the client. Otherwise these
-- choices are handled like any other available CHATTER_TALK_CHOICE.
addRank(4, "CHATTER_TALK_CHOICE_PERSUADE", "CHATTER_TALK_CHOICE_INTIMIDATE",
    "CHATTER_TALK_CHOICE_PERSUADE_ENABLED", "CHATTER_TALK_CHOICE_INTIMIDATE_ENABLED",
    "CHATTER_TALK_CHOICE_USE_PERSUADE", "CHATTER_TALK_CHOICE_USE_INTIMIDATE")
addRank(5, "CHATTER_TALK_CHOICE", "CHATTER_START_TALK")

local epoch, steps = 0, 0
local lastPage, tried, npc = nil, {}, nil
local blocked = false
local pending = false

local function reset()
    epoch = epoch + 1
    pending = false
    steps, lastPage, tried, npc, blocked = 0, nil, {}, nil, false
end

local function gamepadMode()
    return (IsConsoleUI and IsConsoleUI()) or
           (IsInGamepadPreferredMode and IsInGamepadPreferredMode())
end

local function activeInteraction()
    if not gamepadMode() then return nil end
    if GetInteractionType and GetInteractionType() ~= INTERACTION_CONVERSATION then return nil end
    local object
    if SYSTEMS and SYSTEMS.GetObject and ZO_INTERACTION_SYSTEM_NAME then
        object = SYSTEMS:GetObject(ZO_INTERACTION_SYSTEM_NAME)
    end
    object = object or GAMEPAD_INTERACTION
    if not object or type(object.HandleChatterOptionClicked) ~= "function" then return nil end
    return object
end

local function ready()
    local object = activeInteraction()
    if not object or not object.itemList then return nil end
    if not SCENE_MANAGER or not SCENE_MANAGER.GetScene then return nil end
    local scene = SCENE_MANAGER:GetScene("gamepadInteract")
    if not scene or not scene.IsShowing or not scene:IsShowing() then return nil end
    if ZO_Dialogs_IsShowingDialog and ZO_Dialogs_IsShowingDialog() then return nil end
    return object
end

local function encode(value)
    local s = tostring(value or "")
    return #s .. ":" .. s
end

-- Dialogue data already contains its native callback/index and usability.
-- Text is used only to detect repeats, never to classify the option.
local function nextChoice(object)
    local list = object.itemList
    if type(list.dataList) ~= "table" or type(list.GetDataForDataIndex) ~= "function" then
        return nil
    end
    local options, signature = {}, {}
    local body = object.textControl
    if body and body.GetText then signature[1] = encode(body:GetText()) end
    local hasOther = false
    local goodbye
    for i = 1, #list.dataList do
        local data = list:GetDataForDataIndex(i)
        if data and data.isChatterOption then
            local kind = data.optionType
            local rank = priority[kind]
            local usable = data.optionUsable == true and data.optionsEnabled ~= false
            local key = encode(kind) .. encode(data.optionText) .. encode(data.chosenBefore)
            signature[#signature + 1] = key .. encode(usable)
            if rank then
                if usable and (rank <= 3 or not data.chosenBefore) then
                    options[#options + 1] = {data = data, rank = rank, key = key .. ":" .. i}
                elseif not data.chosenBefore then
                    hasOther = true -- unusable quest choice: leave it for the player
                end
            elseif kind ~= nil and kind == CHATTER_GOODBYE then
                if usable then goodbye = data end
            else
                hasOther = true -- shops, stables, paid choices, unknown options
            end
        end
    end
    local page = table.concat(signature, "|")
    if page == lastPage then return nil end
    local seen = tried[page] or {}
    local best
    for _, option in ipairs(options) do
        if not seen[option.key] and (not best or option.rank < best.rank) then best = option end
    end
    if best then
        seen[best.key] = true
        tried[page] = seen
        lastPage = page
        return best.data
    end
    -- Close only an exhausted conversation, not an NPC service menu.
    if not hasOther and goodbye and (#options == 0 or steps > 0) then
        lastPage = page
        return goodbye
    end
    return nil
end

local function act(object)
    local currentNpc = GetUnitName and GetUnitName("interact") or ""
    if npc and npc ~= currentNpc then
        steps, lastPage, tried, blocked = 0, nil, {}, false
    end
    npc = currentNpc
    if blocked or steps >= MAX_STEPS then return end
    local choice = nextChoice(object)
    if not choice then return end
    steps = steps + 1
    -- The same gamepad UI handler is used for a real confirmation.
    -- If the platform rejects automated execution, stop, do not retry
    -- protected calls through alternative paths.
    local ok = pcall(object.HandleChatterOptionClicked, object, choice)
    if not ok then blocked = true end
end

local function queue()
    if pending or blocked or steps >= MAX_STEPS or not gamepadMode() then return end
    pending = true
    local token = epoch
    local started = GetGameTimeMilliseconds()
    local function run()
        if token ~= epoch then return end
        if not gamepadMode() then pending = false; return end
        local ok, object = pcall(ready)
        if not ok then pending = false; blocked = true; return end
        if object then
            pending = false
            -- Mark a failed read/dispatch as blocked for this conversation.
            if not pcall(act, object) then blocked = true end
        elseif GetGameTimeMilliseconds() - started < MAX_READY_WAIT then
            -- Wait only while the UI is being opened. No polling in idle play.
            zo_callLater(run, 16)
        else
            pending = false
        end
    end
    -- Never click within the NPC event or native list-building call stack.
    zo_callLater(run, 1)
end

local function hookGamepad()
    if not ZO_PostHook then return end
    local class = ZO_GamepadInteraction
    if class and type(class.FinalizeChatterOptions) == "function" then
        ZO_PostHook(class, "FinalizeChatterOptions", function(self)
            if gamepadMode() then queue() end
        end)
    elseif GAMEPAD_INTERACTION and type(GAMEPAD_INTERACTION.FinalizeChatterOptions) == "function" then
        ZO_PostHook(GAMEPAD_INTERACTION, "FinalizeChatterOptions", function(self)
            if gamepadMode() then queue() end
        end)
    end
end

local function onLoaded(_, addonName)
    if addonName ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    if not zo_callLater or not GetGameTimeMilliseconds then return end
    -- Event fallback also handles clients whose native class uses a different
    -- internal list-finalization implementation.
    pcall(hookGamepad)
    local function reg(event, callback)
        if event ~= nil then EVENT_MANAGER:RegisterForEvent(NAME, event, callback) end
    end
    reg(EVENT_CHATTER_BEGIN, queue)
    reg(EVENT_CONVERSATION_UPDATED, queue)
    reg(EVENT_QUEST_OFFERED, queue)
    reg(EVENT_QUEST_COMPLETE_DIALOG, queue)
    reg(EVENT_CHATTER_END, reset)
    reg(EVENT_PLAYER_DEACTIVATED, reset)
    reg(EVENT_PLAYER_ACTIVATED, reset)
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, onLoaded)

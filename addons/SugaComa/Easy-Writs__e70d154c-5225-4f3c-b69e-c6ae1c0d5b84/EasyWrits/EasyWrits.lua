local VERSION = "1.1.9"
local KEY = "EasyWrits"
local offering = false
local enabled = {}
local bankSession = 0
local boardCrafts = {
    provisioner = true, enchanter = true, alchemist = true,
    clothier = true, blacksmith = true, woodworker = true,
    ["jewelry crafting"] = true, ["jewellery crafting"] = true,
}
local trace = false
local conversation = 0

local function IsBoardOffer(label, kind)
    if kind ~= 200 and kind ~= CHATTER_START_NEW_QUEST_BESTOWAL then return false end
    local clean = string.lower(label:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""))
    local craft = clean:match("^%s*<?examine the ([%a ]+) writs%.>?%s*$")
    return craft ~= nil and boardCrafts[craft] == true
end

local function Say(message)
    d("[Easy Writs] " .. message)
end

local function IsDaily(index)
    return IsValidQuestIndex(index)
        and GetJournalQuestType(index) == QUEST_TYPE_CRAFTING
        and GetJournalQuestRepeatType(index) == QUEST_REPEAT_DAILY
end

local function MatchBankItem(quest, step, condition)
    for _, bag in ipairs({ BAG_BANK, BAG_SUBSCRIBER_BANK }) do
        for slot = 0, GetBagSize(bag) - 1 do
            local count = GetSlotStackSize(bag, slot)
            local kind = GetItemType(bag, slot)
            if count > 0 and (kind == ITEMTYPE_ARMOR or kind == ITEMTYPE_WEAPON
                or kind == ITEMTYPE_GLYPH_ARMOR or kind == ITEMTYPE_GLYPH_WEAPON
                or kind == ITEMTYPE_GLYPH_JEWELRY or kind == ITEMTYPE_FOOD
                or kind == ITEMTYPE_DRINK or kind == ITEMTYPE_POTION or kind == ITEMTYPE_POISON)
                and not IsItemPlayerLocked(bag, slot)
                and DoesItemFulfillJournalQuestCondition(bag, slot, quest, step, condition) then
                return bag, slot, count
            end
        end
    end
end

local function RunBank(session)
    if not enabled.withdraw or session ~= bankSession then return end
    local target = FindFirstEmptySlotInBag(BAG_BACKPACK)
    if target == nil then return end
    local step = QUEST_MAIN_STEP_INDEX
    for quest = 1, MAX_JOURNAL_QUESTS do
        if IsDaily(quest) and not GetJournalQuestIsComplete(quest) then
            for condition = 1, GetJournalQuestNumConditions(quest, step) do
                local current, required, failed, complete, _, visible =
                    GetJournalQuestConditionValues(quest, step, condition)
                local itemId = GetQuestConditionItemInfo(quest, step, condition)
                if itemId and itemId > 0 and visible and not failed and not complete and current < required then
                    local bag, slot, count = MatchBankItem(quest, step, condition)
                    if bag then
                        local amount = math.min(required - current, count)
                        local link = GetItemLink(bag, slot)
                        local questId = GetJournalQuestId(quest)
                        if IsProtectedFunction("RequestMoveItem") then
                            CallSecureProtected("RequestMoveItem", bag, slot, BAG_BACKPACK, target, amount)
                        else
                            RequestMoveItem(bag, slot, BAG_BACKPACK, target, amount)
                        end
                        zo_callLater(function()
                            if not enabled.withdraw or session ~= bankSession then return end
                            if GetItemLink(BAG_BACKPACK, target) == link
                                and GetSlotStackSize(BAG_BACKPACK, target) == amount
                                and IsDaily(quest) and GetJournalQuestId(quest) == questId
                                and (GetJournalQuestIsComplete(quest)
                                    or GetJournalQuestConditionValues(quest, step, condition) >= current + amount) then
                                RunBank(session)
                            else
                                Say("Stopped withdrawals because the transfer or quest progress could not be confirmed.")
                            end
                        end, 800)
                        return
                    end
                end
            end
        end
    end
end

local function ScanOffers()
    if offering or not (enabled.pickup or enabled.turnin) then return end
    for index = 1, GetChatterOptionCount() do
        local label, kind = GetChatterOption(index)
        if trace then Say(string.format("Option %d [%s] %s", index, tostring(kind), tostring(label))) end
        local name = string.lower(label or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
        name = name:match("^%s*[<%[]?%s*(.-)%s*[>%]]?%s*$")
        if enabled.pickup and IsBoardOffer(label or "", kind) then
            offering = true
            if trace then Say("Selecting writ option " .. index) end
            SelectChatterOption(index)
            local generation = conversation
            zo_callLater(function()
                if generation == conversation and offering then
                    offering = false
                    if trace then Say("No quest offer arrived after selecting a writ.") end
                end
            end, 1200)
            return
        end
        if enabled.turnin and name
            and ((name == "place the goods within the crate." and
                (kind == 4000 or kind == CHATTER_START_ADVANCE_COMPLETABLE_QUEST_CONDITIONS
                    or kind == CHATTER_START_COMPLETE_QUEST))
                or (name:find("^sign the manifest") and kind == CHATTER_START_COMPLETE_QUEST)) then
            if trace then Say("Selecting daily writ delivery option " .. index) end
            SelectChatterOption(index)
            return
        end
    end
end

local function Register(event, callback)
    EVENT_MANAGER:RegisterForEvent(KEY, event, callback)
end

Register(EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= "EasyWrits" then return end
    EVENT_MANAGER:UnregisterForEvent(KEY, EVENT_ADD_ON_LOADED)
    zo_callLater(function()
        if WritCreater then
            Say("Disable Lazy Writ Creator and reload to use Easy Writs.")
            return
        end
        enabled = ZO_SavedVars:NewAccountWide("EasyWrits_SV", 1, nil, {
            pickup = false, withdraw = false, craft = false, turnin = false,
        })
        local lib = LibHarvensAddonSettings
        if not lib then Say("LibHarvensAddonSettings is required.") return end
        local panel = lib:AddAddon("Easy Writs " .. VERSION, { allowDefaults = false })
        if not panel then return end
        local options = {
            { "pickup", "Collect daily writs" },
            { "withdraw", "Withdraw finished writ items" },
            { "hirelingMail", "Collect hireling materials", false,
                "Collects crafting hireling attachments when you open Mail. Follows Delete After Claim in Mail settings." },
            { "craft", "Craft daily writs at all stations" },
            { "turnin", "Place goods and complete daily writs" },

        }
        for _, station in ipairs(EasyWritsMaster.stations) do
            options[#options + 1] = { "master" .. station[1], "Master Writs — " .. station[2] }
        end
        for _, option in ipairs(options) do
            local key, label, pending, help = unpack(option)
            panel:AddSetting({
                type = lib.ST_CHECKBOX,
                label = label,
                tooltip = help or (pending and "Pending implementation." or "Defaults to off. Changes are saved across reloads."),
                disable = function() return pending == true or WritCreater ~= nil end,
                getFunction = function() return enabled[key] == true end,
                setFunction = function(value)
                    enabled[key] = not pending and not WritCreater and value == true
                    if key == "pickup" then offering = false end
                    if key == "withdraw" then bankSession = bankSession + 1 end
                end,
            })
        end
        panel:AddSetting({
            type = lib.ST_SECTION,
            label = "|cFFD700Built on tea, toast and ADHD - tested live on PS5.|r\n"
                .. "|cB427D3Su|c546D6Aga|c889764Co|cDA34CDma|r",
        })
        panel:AddSetting({
            type = lib.ST_LABEL,
            label = "Contact",
            tooltip = "PlayStation User / PSN: SugaComa\nEmail: eso.addons@rik-sprint.co.uk",
        })
        local search, craftIssued
        local character = ZO_SavedVars:NewCharacterIdSettings("EasyWrits_SV", 1, nil, { prepared = {} })
        EasyWritsInstallHirelingMail(enabled)
        EasyWritsMaster:Install(enabled, character.prepared, function() return search or craftIssued end)
        SLASH_COMMANDS["/easywrits"] = function(argument)
            if argument == "trace" then
                trace = not trace
                Say(trace and ("Board trace on. Collection is " .. (enabled.pickup and "on." or "off."))
                    or "Board trace off.")
                return
            end
            if argument == "off" then
                EasyWritsMaster:Leave()
                for _, option in ipairs(options) do enabled[option[1]] = false end
                offering = false
                bankSession = bankSession + 1
            end
            Say("Open Easy Writs " .. VERSION .. " in Add-on Settings.")
        end

        local stationVisit = 0
        local function CraftNext(craft, visit, finishedCraft)
            if visit ~= stationVisit or not enabled.craft or craftIssued or search or EasyWritsMaster.batch
                or GetCraftingInteractionType() ~= craft then return end
            local step = QUEST_MAIN_STEP_INDEX
            local hadMissing = false
            local worker = coroutine.create(function()
                local checks = 0
                local function Tick()
                    checks = checks + 1
                    if checks >= 64 then
                        checks = 0
                        coroutine.yield()
                    end
                end
                for quest = 1, MAX_JOURNAL_QUESTS do
                    if IsDaily(quest) and not GetJournalQuestIsComplete(quest) then
                        local questId = GetJournalQuestId(quest)
                        for condition = 1, GetJournalQuestNumConditions(quest, step) do
                            local current, required, failed, done, _, visible =
                                GetJournalQuestConditionValues(quest, step, condition)
                            local id, material, station = GetQuestConditionItemInfo(quest, step, condition)
                            if id and id > 0 and visible and not failed and not done
                                and current < required and station == craft then
                                hadMissing = true
                                local function Matches(link)
                                    return link and link ~= "" and DoesItemLinkFulfillJournalQuestCondition(
                                        link, quest, step, condition, true)
                                end
                                local _, call, arguments = EasyWritsPlan(craft, id, material, Matches, Tick)
                                if call and IsDaily(quest) and GetJournalQuestId(quest) == questId then
                                    local now, _, _, complete = GetJournalQuestConditionValues(quest, step, condition)
                                    if now == current and not complete then
                                        craftIssued = { quest = quest, id = questId, condition = condition,
                                            before = current, craft = craft }
                                        -- Alchemy has two optional argument holes before the iteration count.
                                        call(unpack(arguments, 1, craft == CRAFTING_TYPE_ALCHEMY and 9 or #arguments))
                                        return
                                    end
                                end
                            end
                        end
                    end
                end
                return hadMissing
            end)
            search = worker
            local function ContinueSearch()
                if search ~= worker then return end
                if visit ~= stationVisit or not enabled.craft or GetCraftingInteractionType() ~= craft then
                    search = nil
                    return
                end
                local ok, message = coroutine.resume(worker)
                if not ok or coroutine.status(worker) == "dead" then
                    search = nil
                    if not ok then
                        Say("Crafting stopped: " .. tostring(message))
                        craftIssued = nil
                    elseif message then
                        Say("No available recipe or materials matched the remaining daily writ requirements.")
                    elseif finishedCraft and not craftIssued and not EasyWritsMaster.batch
                        and not EasyWritsMaster.scan and not EasyWritsMaster.page
                        and visit == stationVisit and GetInteractionType() == INTERACTION_CRAFT then
                        EndInteraction(INTERACTION_CRAFT)
                    end
                else
                    zo_callLater(ContinueSearch, 20)
                end
            end
            ContinueSearch()

        end

        Register(EVENT_END_CRAFTING_STATION_INTERACT, function()
            EasyWritsMaster:Leave()
            stationVisit = stationVisit + 1
            search = nil
            craftIssued = nil
        end)
        Register(EVENT_CRAFTING_STATION_INTERACT, function(_, craft)
            zo_callLater(function()
                if GetCraftingInteractionType() == craft then EasyWritsMaster:Enter(craft) end
            end, 0)
            if not enabled.craft or not EasyWritsSupportsCraft(craft) then return end
            local visit = stationVisit
            zo_callLater(function() CraftNext(craft, visit) end, 250)
        end)
        Register(EVENT_CRAFT_FAILED, function(_, reason)
            if EasyWritsMaster.batch then
                EasyWritsMaster.batch = nil
                Say("Master writ craft failed: " .. tostring(reason))
            end
            if craftIssued and trace then Say("Writ craft failed: " .. tostring(reason)) end
            craftIssued = nil
        end)
        Register(EVENT_CRAFT_COMPLETED, function(_, craft)
            EasyWritsMaster:Completed(craft)
            local issued = craftIssued
            if not issued or craft ~= issued.craft then return end
            local visit = stationVisit
            local function CheckProgress(attempt)
                if visit ~= stationVisit or craftIssued ~= issued then return end
                if not enabled.craft or not IsDaily(issued.quest) or GetJournalQuestId(issued.quest) ~= issued.id then
                    craftIssued = nil
                    return
                end
                local current, _, _, complete = GetJournalQuestConditionValues(
                    issued.quest, QUEST_MAIN_STEP_INDEX, issued.condition)
                if GetJournalQuestIsComplete(issued.quest) or complete or current > issued.before then
                    craftIssued = nil
                    CraftNext(craft, visit, true)
                elseif attempt < 6 then
                    zo_callLater(function() CheckProgress(attempt + 1) end, 200)
                else
                    craftIssued = nil
                    Say("Crafting paused because the writ did not record the craft.")
                end
            end
            zo_callLater(function() CheckProgress(1) end, 250)
        end)

        local function ScheduleScan()
            local generation = conversation
            zo_callLater(function()
                if generation == conversation and GetInteractionType() == INTERACTION_CONVERSATION then
                    ScanOffers()
                end
            end, 0)
        end
        Register(EVENT_CHATTER_BEGIN, function()
            conversation = conversation + 1
            offering = false
            ScheduleScan()
        end)
        Register(EVENT_CONVERSATION_UPDATED, ScheduleScan)
        Register(EVENT_CHATTER_END, function()
            conversation = conversation + 1
            offering = false
        end)
        Register(EVENT_QUEST_OFFERED, function()
            if enabled.pickup and offering then
                offering = false
                if trace then Say("Quest offer received. Accepting.") end
                AcceptOfferedQuest()
            end
        end)
        Register(EVENT_QUEST_ADDED, function(_, index)
            if enabled.pickup and IsDaily(index) then ScheduleScan() end
        end)
        Register(EVENT_QUEST_COMPLETE_DIALOG, function(_, index)
            if not IsDaily(index) then return end
            if enabled.turnin and GetJournalQuestIsComplete(index) then CompleteQuest() end
        end)
        Register(EVENT_OPEN_BANK, function(_, bag)
            bankSession = bankSession + 1
            if bag ~= BAG_BANK and bag ~= BAG_SUBSCRIBER_BANK then return end
            local session = bankSession
            zo_callLater(function()
                if enabled.withdraw then RunBank(session) end
            end, 200)
        end)
        Register(EVENT_CLOSE_BANK, function() bankSession = bankSession + 1 end)
    end, 0)
end)


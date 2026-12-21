-- Copyright (C) 2026 flyingparchment
--
-- Permission to use, copy, modify, and/or distribute this software for any
-- purpose with or without fee is hereby granted.
--
-- THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
-- WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
-- MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
-- ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
-- WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
-- ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
-- OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

local Writs = LibLFCrafting.Writs

-- Material shipments inside equipment rewards. The highest tiers have
-- separate IDs (gamedata/lang/en.lang, item names in table 242841733).
local function Shipments(first, last, ...)
    local items = {}

    for id = first, last do items[id] = true end
    for _, id in ipairs({ ... }) do items[id] = true end

    return items
end

-- ESO's board prompts differ from the journal titles. These are from
-- gamedata/lang/*.lang, table 249936564, records 6485, 6475, 6489 and
-- 7587. Delivery crate names come from table 87370069, records 19798,
-- 19801, 19802, 24134, 19804 and 19805. Use all regional quest variants.
local crafts = {
    { skill = CRAFTING_TYPE_BLACKSMITHING, quests = { 5377, 5368, 5392 },
      shipments = Shipments(142134, 142142, 142174),
      rewards = { 57851, 58131, 58503, 58504, 58505, 58506, 58507, 58508, 58509, 71234, 121298 },
      crates = {
        "Blacksmith Delivery Crate",
        "Schmiedelieferung^f",
        "caja de entregas de la herrería^f",
        "caisse de livraison du forgeron^fd",
        "鍛冶屋の配達箱",
        "Ящик с грузом кузнеца",
        "铁匠货物箱",
    }, prompts = {
        "<Examine the Blacksmith Writs.>",
        "<Die Schmiedeschriebe betrachten.>",
        "<Revisar los encargos de herrería.>",
        "<Parcourir les commandes de forge.>",
        "<鍛冶屋の依頼を調べる>",
        "<Прочесть заказы для кузнецов.>",
        "<检查铁匠委托。>",
    } },

    { skill = CRAFTING_TYPE_CLOTHIER, quests = { 5374, 5388, 5389 },
      shipments = Shipments(142143, 142160, 142176, 142177), -- cloth and leather
      rewards = { 58519, 58520, 58521, 58522, 58523, 58524, 58525, 58526, 58527, 71233, 121297, 147607, 147608, 147609, 147610, 147611, 147612, 147613, 147614, 147615, 147616 },
      crates = {
        "Clothier Delivery Crate",
        "Schneiderlieferung^f",
        "caja de entregas de la sastrería^f",
        "caisse de livraison du tailleur^fd",
        "仕立師の配達箱",
        "Ящик с грузом портного",
        "制衣匠货物箱",
    }, prompts = {
        "<Examine the Clothier Writs.>",
        "<Die Schneiderschriebe betrachten.>",
        "<Revisar los encargos de sastrería.>",
        "<Parcourir les commandes de couture.>",
        "<仕立屋の依頼を調べる>",
        "<Прочесть заказы для портных.>",
        "<查阅制衣匠委托。>",
    } },

    { skill = CRAFTING_TYPE_WOODWORKING, quests = { 5395, 5394, 5396 },
      shipments = Shipments(142161, 142169, 142175),
      rewards = { 58510, 58511, 58512, 58513, 58514, 58515, 58516, 58517, 58518, 71235, 121299 },
      crates = {
        "Woodworker Delivery Crate",
        "Schreinerlieferung^f",
        "caja de entregas de la carpintería^f",
        "caisse de livraison du travailleur du bois^fd",
        "木工師の配達箱",
        "Ящик с грузом столяра",
        "木匠货物箱",
    }, prompts = {
        "<Examine the Woodworker Writs.>",
        "<Die Schreinerschriebe betrachten.>",
        "<Revisar los encargos de carpintería.>",
        "<Parcourir les commandes de travail du bois.>",
        "<木工師の依頼を調べる>",
        "<Прочесть заказы для столяров.>",
        "<检查木匠委托。>",
    } },

    { skill = CRAFTING_TYPE_JEWELRYCRAFTING, quests = { 6228, 6218, 6227 },
      shipments = Shipments(142170, 142173, 147603),
      rewards = { 138801, 138802, 138803, 138804, 138805 },
      crates = {
        "Jewelry Crafting Delivery Crate",
        "Schmucklieferung^f",
        "caja de entrega de joyería^f",
        "caisse de livraison de joaillerie^f",
        "宝飾師の配達箱",
        "Ящик с грузом ювелира",
        "珠宝工艺交付箱",
    }, prompts = {
        "<Examine the Jewelry Crafting Writs.>",
        "<Die Schmuckhandwerksschriebe betrachten.>",
        "<Revisar los encargos de joyería.>",
        "<Examiner les commandes de joaillerie.>",
        "<宝飾師のクラフト依頼を調べる>",
        "<Прочесть заказы для ювелиров.>",
        "<查看珠宝制作委托。>",
    } },

    { skill = CRAFTING_TYPE_ENCHANTING, quests = { 5400, 5406, 5407 },
      rewards = { 58528, 58529, 58530, 58531, 58532, 58533, 58534, 59735, 59736, 71236, 121300 },
      crates = {
        "Enchanter Delivery Crate", "Verzaubererlieferung^f", "caja de entregas de encantamientos^f",
        "caisse de livraison de l'enchanteur^fd", "付呪師の配達箱", "Ящик с грузом зачарователя", "附魔师货物箱",
    }, prompts = {
        "<Examine the Enchanter Writs.>", "<Die Verzaubererschriebe betrachten.>",
        "<Revisar los encargos de encantamiento.>", "<Parcourir les commandes d'enchantement.>",
        "<付呪師の依頼を調べる>", "<Прочесть заказы для зачарователей.>", "<查看附魔师委托。>",
    } },

    -- Alchemist board prompts 6508-6511 and delivery crate 19803.
    { skill = CRAFTING_TYPE_ALCHEMY, quests = { 5415, 5416, 5417, 5418, 6098, 6099, 6100, 6101, 6102, 6103, 6104, 6105 },
      rewards = { 59705, 59706, 59707, 59708, 59709, 59710, 71238, 121302 },
      crates = {
        "Alchemist Delivery Crate", "Alchemistenlieferung^f", "caja de entregas de alquimia^f",
        "caisse de livraison de l'alchimiste^fd", "錬金術師の配達箱", "Ящик с грузом алхимика", "炼金术士货物箱",
    }, prompts = {
        "<Examine the Alchemist Writs.>", "<Die Alchemistenschriebe betrachten.>",
        "<Revisar los encargos de alquimia.>", "<Parcourir les commandes d'alchimie.>",
        "<錬金術師の依頼を見る>", "<Прочесть заказы для алхимиков.>", "<查看炼金术士委托。>",
    } },

    { skill = CRAFTING_TYPE_PROVISIONING, quests = { 5409, 5412, 5413, 5414 },
      rewards = { 59714, 59715, 59716, 59717, 59718, 59719, 59720, 59721, 59723, 59724, 59725, 71237, 121301 },
      crates = {
        "Provisioner Delivery Crate", "Versorgerlieferung^f", "caja de entregas de cocina^f",
        "caisse de livraison du cuisinier^fd", "調理師の配達箱", "Ящик с грузом снабженца", "厨师货物箱",
    }, prompts = {
        "<Examine the Provisioner Writs.>", "<Die Versorgerschriebe betrachten.>",
        "<Revisar los encargos de cocina.>", "<Parcourir les commandes de cuisine.>",
        "<調理師の依頼を見る>", "<Прочесть заказы для снабженцев.>", "<查看烹饪师委托。>",
        "<Examine the Provisioner Writs>", "<Examiner les commandes de cuisine>",
    } },
}

-- Return the shared, read-only craft record for a crafting type, or nil
-- if unsupported. quests and rewards contain IDs for all daily variants.
function Writs.GetCraft(skill)
    for _, craft in ipairs(crafts) do
        if craft.skill == skill then return craft end
    end
end

-- Normalise a board prompt or quest title for case and trailing punctuation.
local function BoardTitle(text)
    if not text or text == "" then return "" end

    return (zo_strlower(zo_strformat("<<1>>", text)):gsub("%.$", ""))
end

-- These prompts are shared with other crafts. Check the interaction
-- target and the journal entry before selecting either option.
-- Source: tables 150525940 (44243) and 232026500 (10437).
local placeGoods = {
    ["<Place the goods within the crate.>"] = true,
    ["<Die Waren in die Kiste legen.>"] = true,
    ["<Colocar los objetos dentro de la caja.>"] = true,
    ["<Placer les produits dans la caisse.>"] = true,
    ["<品物を木箱の中に置く>"] = true,
    ["<Положить предметы в ящик.>"] = true,
    ["<将货物放进箱子。>"] = true,
}

local signManifest = {
    ["<Sign the Manifest.>"] = true,
    ["<Das Manifest unterschreiben.>"] = true,
    ["<Firmar el manifiesto.>"] = true,
    ["<Signer le manifeste.>"] = true,
    ["<伝票に署名する>"] = true,
    ["<Подписать манифест.>"] = true,
    ["<签订清单。>"] = true,
}

-- Rolis Hlaalu (8290981/74874), job prompts (150525940) and
-- completion prompts (232026500) from gamedata/lang/*.lang.
local rolis, masterJobs, finishJob = {}, {}, {}

local function Prompts(target, value, ...)
    for _, text in ipairs({ ... }) do target[text] = value end
end

Prompts(masterJobs, CRAFTING_TYPE_PROVISIONING,
    "I've finished the Provisioning job.",
    "Ich habe den Versorgerauftrag erledigt.",
    "He terminado el encargo de cocina.",
    "J'ai rempli la commande de cuisine.",
    "調理の仕事を終えた",
    "Я закончил работу снабженца.",
    "Я закончила работу снабженца.",
    "我已经做好盛宴了。")

Prompts(masterJobs, CRAFTING_TYPE_ENCHANTING,
    "I've finished the Enchanting job.",
    "Ich habe den Verzaubererauftrag erledigt.",
    "Ich habe den Verzauberungsauftrag erledigt.",
    "He terminado el encargo de encantamiento.",
    "J'ai accompli la tâche d'enchantement.",
    "付呪の仕事を終えた",
    "Я закончил зачарование.",
    "Я закончила зачарование.",
    "我已经附魔好了。")

Prompts(masterJobs, CRAFTING_TYPE_BLACKSMITHING,
    "I've finished the Blacksmithing job.",
    "Ich habe den Schmiedeauftrag erledigt.",
    "He terminado el encargo de herrería.",
    "J'ai accompli la tâche de forge.",
    "鍛冶の仕事を終えた",
    "Я закончил работу кузнеца.",
    "Я закончила работу кузнеца.",
    "我已经锻造好了。")

Prompts(masterJobs, CRAFTING_TYPE_WOODWORKING,
    "I've finished the Woodworking job.",
    "Ich habe den Schreinerauftrag erledigt.",
    "He terminado el encargo de carpintería.",
    "J'ai accompli la tâche du bois.",
    "木工の仕事を終えた",
    "Я закончил работу столяра.",
    "Я закончила работу столяра.",
    "我已经做完木工活了。")

Prompts(masterJobs, CRAFTING_TYPE_CLOTHIER,
    "I've finished the Clothier job.",
    "Ich habe den Schneiderauftrag erledigt.",
    "He terminado el encargo de sastrería.",
    "J'ai accompli la tâche de couture.",
    "仕立の仕事を終えた",
    "Я закончил работу портного.",
    "Я закончила работу портного.",
    "我已经缝制好服装。",
    "我已经缝制好了。")

Prompts(masterJobs, CRAFTING_TYPE_ALCHEMY,
    "I've finished the Alchemy job.",
    "Ich habe den Alchemieauftrag erledigt.",
    "He terminado el encargo de alquimia.",
    "J'ai accompli la tâche d'alchimie.",
    "錬金術の仕事を終えた",
    "Я закончил работу алхимика.",
    "Я закончила работу алхимика.",
    "我已经炼制好了。")

Prompts(masterJobs, CRAFTING_TYPE_JEWELRYCRAFTING,
    "I've finished the Jewelry job.",
    "Ich habe den Schmuckauftrag erledigt.",
    "He terminado el encargo de joyería.",
    "J'ai accompli la tâche de joaillerie.",
    "宝飾の仕事を終えた",
    "Я закончил ювелирную работу.",
    "Я закончила ювелирную работу.",
    "我完成了制作珠宝的任务。")

Prompts(finishJob, true,
    "<Finish the job.>",
    "<Auftrag abschließen.>",
    "<Den Auftrag abschließen.>",
    "<Terminar el trabajo.>",
    "<Finir le travail.>",
    "<仕事を終える>",
    "<Закончить работу.>",
    "<完工。>")

-- Some French and Japanese job prompts omit the trade.
Prompts(masterJobs, true, "J'ai accompli la tâche.", "仕事を終えた")

local function TargetName(name)
    -- Some languages include a grammatical suffix such as ^fd.
    local title = (name or ""):gsub("%^.*$", "")
    return zo_strlower(title)
end

for _, name in ipairs({ "Rolis Hlaalu", "ロリス・フラール", "Ролис Хлаалу", "罗利斯·哈拉鲁" }) do
    rolis[TargetName(name)] = true
end

-- A manual delivery can interrupt reward looting even when no addon
-- has registered for that trade. Recognise all seven crafts here.
local dailyQuests, deliveryCrates = {}, {}

for _, craft in ipairs(crafts) do
    for _, id in ipairs(craft.quests) do dailyQuests[id] = craft end
    for _, name in ipairs(craft.crates) do deliveryCrates[TargetName(name)] = craft end
end

function Writs.IsDailyQuestId(id)
    return dailyQuests[id] ~= nil
end

function Writs.IsTargetingDeliveryCrate()
    local _, name = GetGameCameraInteractableActionInfo()
    return deliveryCrates[TargetName(name)] ~= nil
end

-- Recognise daily quest IDs and translated interaction names without
-- exposing the lookup tables or requiring the caller to normalise text.
function Writs.IsDailyQuest(skill, index)
    local craft = Writs.GetCraft(skill)
    if not craft or not IsValidQuestIndex(index) or GetJournalQuestRepeatType(index) ~= QUEST_REPEAT_DAILY
        or GetJournalQuestType(index) ~= QUEST_TYPE_CRAFTING then return false end

    return dailyQuests[GetJournalQuestId(index)] == craft
end

function Writs.IsDeliveryCrate(skill, name)
    local craft = Writs.GetCraft(skill)
    return craft ~= nil and deliveryCrates[TargetName(name)] == craft
end

-- Rolis also takes event quests. These are the master writs in gamedata/lang,
-- table 52420949. Some trades share a title, so match by ID when available.
local masterIds = { [6204] = true, [6205] = true }
for id = 5972, 5991 do masterIds[id] = true end
for id = 6016, 6022 do masterIds[id] = true end
for id = 6450, 6452 do masterIds[id] = true end

function Writs.IsMasterQuestId(id)
    return masterIds[id] == true
end

-- Unlike automation, announcement filtering covers all seven crafts even
-- when only one addon is installed. Completion events have no journal slot.
local function AnnouncementQuests()
    local ids, titles = {}, {}

    local function Include(id)
        ids[id] = true

        local title = TargetName(GetQuestName(id))
        local kind = GetQuestType(id)

        if title ~= "" then
            titles[kind] = titles[kind] or {}
            titles[kind][title] = true
        end
    end

    for _, craft in ipairs(crafts) do
        for _, id in ipairs(craft.quests) do Include(id) end
    end

    for id in pairs(masterIds) do Include(id) end

    return ids, titles
end

-- ESO announces new objectives directly, outside the quest event handlers.
-- Match only text the stock advance handler can display for this journal slot.
local function HasObjective(index, text)
    for step = QUEST_MAIN_STEP_INDEX, GetJournalQuestNumSteps(index) do
        local _, visibility, _, override, count = GetJournalQuestStepInfo(index, step)

        if not visibility or visibility == QUEST_STEP_VISIBILITY_OPTIONAL then
            if override ~= "" then
                if override == text then return true end
            else
                for i = 1, count do
                    local condition, _, _, fail, complete, _, visible = GetJournalQuestConditionInfo(index, step, i)

                    if visible and not fail and not complete and condition == text then return true end
                end
            end
        end
    end

    return false
end

-- A raw step announcement has no quest ID. Keep it if any non-writ
-- shares the exact objective, or the journal has already moved on.
local function WritObjective(ids, text)
    if not text or text == "" then return false end

    local found = false

    for index = 1, MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(index) and HasObjective(index, text) then
            if not ids[GetJournalQuestId(index)] then return false end

            found = true
        end
    end

    return found
end

-- Filter the stock announcement handlers only. Quest events still reach
-- the tracker, crafting stations, reward processing and other addons.
local function FilterAnnouncements(profile)
    local ids, titles = AnnouncementQuests()
    local handlers = ZO_CenterScreenAnnounce_GetEventHandlers()

    local function Hidden(index)
        return profile.hideWritAnnouncements and IsValidQuestIndex(index) and ids[GetJournalQuestId(index)]
    end

    ZO_PreHook(handlers, EVENT_QUEST_ADDED, Hidden)
    ZO_PreHook(handlers, EVENT_QUEST_CONDITION_COUNTER_CHANGED, function(index, _, _, _, _, _, _, failed)
        return not failed and Hidden(index)
    end)

    -- Keep the stock XP or champion point bar attached to a hand-in.
    -- ESO releases no-text messages without a bar back to its pool.
    local complete = handlers[EVENT_QUEST_COMPLETE]

    handlers[EVENT_QUEST_COMPLETE] = function(name, level, before, after, cp, kind, ...)
        local message = complete(name, level, before, after, cp, kind, ...)

        if message and profile.hideWritAnnouncements and titles[kind] and titles[kind][TargetName(name)] then
            message:SetCategory(CSA_CATEGORY_NO_TEXT)
        end

        return message
    end

    ZO_PreHook(CENTER_SCREEN_ANNOUNCE, "AddMessageWithParams", function(_, message)
        if not message or not profile.hideWritAnnouncements
            or message:GetCSAType() ~= CENTER_SCREEN_ANNOUNCE_TYPE_QUEST_PROGRESSION_CHANGED then return end

        local sound = message:GetSound()

        if (not sound or sound == SOUNDS.QUEST_OBJECTIVE_STARTED) and WritObjective(ids, message:GetMainText()) then
            message:SetCategory(CSA_CATEGORY_NO_TEXT)
        end
    end)
end

local profile, filtering

function Writs.HideAnnouncements()
    return profile.hideWritAnnouncements
end

-- Install the shared hooks once, on first use. Leave any later hooks from
-- other addons in place when the player turns announcements back on.
function Writs.SetHideAnnouncements(value)
    profile.hideWritAnnouncements = value == true

    if profile.hideWritAnnouncements and not filtering then
        FilterAnnouncements(profile)
        filtering = true
    end
end

-- Find this craft's daily delivery by quest ID even after the advisor
-- drops it. Return the skill, journal index and quest ID together.
local function DeliveryQuest(craft)
    for index = 1, MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(index) then
            local id = GetJournalQuestId(index)

            for _, quest in ipairs(craft.quests) do
                if id == quest and GetJournalQuestRepeatType(index) == QUEST_REPEAT_DAILY then
                    return { skill = craft.skill, index = index, quest = id }
                end
            end
        end
    end
end

-- Check bag space and currency limits for this journal reward before
-- claiming it automatically.
local function CanCollectRewards(index)
    -- Use the same currency check as the keyboard reward window. Leave
    -- the dialogue open if the player needs to review a warning.
    local slots = GetNumBagFreeSlots(BAG_BACKPACK)
    local count = GetJournalQuestNumRewards(index)
    if count == 0 then return false end

    for i = 1, count do
        local kind, _, amount, _, _, _, itemType = GetJournalQuestRewardInfo(index, i)

        if INTERACTION:WouldCurrencyExceedMax(kind, amount) then return false end

        if kind == REWARD_TYPE_AUTO_ITEM and (not itemType or itemType == REWARD_ITEM_TYPE_ITEM) then
            slots = slots - 1
        end
    end

    return slots >= 0
end

local titles, crates, quests, options = {}, {}, {}, {}
local LazyWritWarning = LibLFCrafting.DailyWrits.LazyWritWarning

-- Read the action callback and defer to LWC for that action alone.
local function Enabled(skill, name)
    local check = options[skill] and options[skill][name]
    return check and check() and not LazyWritWarning(skill, name)
end

-- Unlike a delivery crate, Rolis can offer several crafts at once.
-- Match before checking preferences so a disabled craft still counts
-- when deciding whether an unnamed option is ambiguous.
local function MatchMaster(ready, skill, previous)
    local match

    for _, order in ipairs(ready) do
        local eligible

        if skill then
            eligible = skill == true or skill == order.skill
        elseif previous and previous.master then
            -- "Finish the job" doesn't name the craft. Stay with the
            -- job we chose even if another writ is already at its end.
            eligible = previous.index == order.index and previous.quest == order.quest
                and previous.skill == order.skill
        else
            eligible = LibLFCrafting.DailyWrits.Ending(order.index)
        end

        if eligible then
            if match then return end

            match = order
        end
    end

    return match
end

-- Return the chatter index and matching master writ. If none can be
-- automated, the third result says whether to leave a hand-in for the player.
local function MasterOption(count, previous)
    local master = LibLFCrafting.MasterWrits
    local ready = {}
    local hasHandIn = false

    for index = 1, MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(index) then
            local order = master.Delivery(index)

            if order then ready[#ready + 1] = order end
        end
    end

    for i = 1, count do
        local text, kind = GetChatterOption(i)

        -- Leave even unrecognised or disabled hand-ins for the player.
        local handIn = kind == CHATTER_START_ADVANCE_COMPLETABLE_QUEST_CONDITIONS or kind == CHATTER_START_COMPLETE_QUEST
        if handIn then hasHandIn = true end

        local skill = masterJobs[text]
        local finish = kind == CHATTER_START_COMPLETE_QUEST and finishJob[text]

        if finish or (skill and handIn) then
            local match = MatchMaster(ready, skill, previous)

            if match and Enabled(match.skill, "handIn") and (finish or master.CanDeliver(match)) then
                return i, match
            end
        end
    end

    return nil, nil, hasHandIn
end

-- Recheck a daily writ at the crate, even if the HUD is hidden. Without
-- a deliveryCheck this returns true. With one, require journal credit
-- and safe == true. Check the handIn preference separately.
function Writs.CanDeliver(skill, index)
    local check = options[skill] and options[skill].deliveryCheck
    if not check then return true end

    local journal = LibLFCrafting.DailyWrits.Read(index)
    local result = check(index, journal)
    return journal.crafted and result and result.safe == true
end

-- Two addons selecting different offers in the same dialogue still race
-- for EVENT_QUEST_OFFERED. Let LWC go first, even for a craft we don't
-- manage, then rescan when the board refreshes.
local function LazyPickup(skill, text)
    if skill then return LazyWritWarning(skill, "pickup") end

    local names = type(WritCreater) == "table" and WritCreater.writNames
    if type(names) ~= "table" or not names.G then return end

    local option = zo_strlower(text)
    if not option:find(zo_strlower(names.G), 1, true) then return end

    for i = 1, 7 do
        if names[i] and option:find(zo_strlower(names[i]), 1, true) and LazyWritWarning(i, "pickup") then
            return true
        end
    end
end

-- Install one set of board and delivery handlers shared by all crafts.
-- The first registration calls this before populating the lookup tables.
local function Initialize()
    local tracker = LibLFCrafting.Tracker
    profile = ZO_SavedVars:NewCharacterIdSettings("LibLFCraftingSavedVariables", 1, nil, {})
    Writs.SetHideAnnouncements(profile.hideWritAnnouncements)
    tracker.Initialize(crafts, quests, options, profile)

    -- EVENT_QUEST_OFFERED has no quest ID. Only accept the next offer
    -- after selecting a matching entry in this interaction.
    local pending, claim

    local function Cancel() pending, claim = nil, nil end

    -- Remember which option we chose until its matching event or timeout.
    local function Select(i, selection)
        pending = selection

        zo_callLater(function()
            if pending == selection then Cancel() end
        end, 3000)

        SelectChatterOption(i)
    end

    local function Target()
        return TargetName(GetUnitName("interact"))
    end

    -- The refreshed conversation and successful journal removal can
    -- arrive in either order. Neither alone means we're done at Rolis.
    local function CloseIfDone()
        if not claim.completed or not claim.refreshed then return end

        local skill = claim.skill
        claim = nil

        if rolis[Target()] and GetInteractionType() == INTERACTION_CONVERSATION
            and not IsInGamepadPreferredMode() and Enabled(skill, "handIn") then
            EndInteraction(INTERACTION_CONVERSATION)
        end
    end

    local key = "LibLFCraftingWrits"

    EVENT_MANAGER:RegisterForEvent(key, EVENT_CHATTER_END, Cancel)
    EVENT_MANAGER:RegisterForEvent(key, EVENT_PLAYER_DEACTIVATED, Cancel)
    EVENT_MANAGER:RegisterForEvent(key, EVENT_QUEST_LOG_IS_FULL, Cancel)

    EVENT_MANAGER:RegisterForEvent(key, EVENT_QUEST_REMOVED, function(_, completed, index, _, _, _, id)
        if not claim or claim.index ~= index or claim.quest ~= id then return end

        if not completed then
            claim = nil
            return
        end

        claim.completed = true
        CloseIfDone()
    end)

    EVENT_MANAGER:RegisterForEvent(key, EVENT_CHATTER_BEGIN, function(_, count)
        local previous, lastClaim = pending, claim

        Cancel()

        local target = Target()
        if crates[target] then tracker.WritInteraction() end

        if count > MAX_CHATTER_OPTIONS or IsInGamepadPreferredMode() then return end

        if rolis[target] then
            local i, selection, hasHandIn = MasterOption(count, previous)

            if i then
                Select(i, selection)
            elseif lastClaim and not hasHandIn then
                claim = lastClaim
                claim.refreshed = true
                CloseIfDone()
            end

            return
        end

        local offer, pickup

        for i = 1, count do
            local text, kind = GetChatterOption(i)

            if kind == CHATTER_START_NEW_QUEST_BESTOWAL then
                local skill = titles[BoardTitle(text)]
                if skill then tracker.WritInteraction() end

                if LazyPickup(skill, text) then return end

                if not offer and Enabled(skill, "pickup") then offer, pickup = i, skill end
            elseif (kind == CHATTER_START_ADVANCE_COMPLETABLE_QUEST_CONDITIONS and placeGoods[text])
                or (kind == CHATTER_START_COMPLETE_QUEST and (placeGoods[text] or signManifest[text])) then
                local craft = crates[target]

                if craft and Enabled(craft.skill, "handIn") then
                    local selection = DeliveryQuest(craft)

                    if selection and Writs.CanDeliver(craft.skill, selection.index) then
                        return Select(i, selection)
                    end
                end
            end
        end

        if offer and GetNumJournalQuests() < MAX_JOURNAL_QUESTS then Select(offer, { skill = pickup }) end
    end)

    EVENT_MANAGER:RegisterForEvent(key, EVENT_QUEST_OFFERED, function()
        local selection = pending
        Cancel()

        if selection and not selection.quest and Enabled(selection.skill, "pickup") and not IsInGamepadPreferredMode()
            and GetNumJournalQuests() < MAX_JOURNAL_QUESTS then
            tracker.ExpectPickup(selection.skill)
            AcceptOfferedQuest()
        end
    end)

    EVENT_MANAGER:RegisterForEvent(key, EVENT_QUEST_COMPLETE_DIALOG, function(_, index)
        local selection = pending
        Cancel()

        if IsInGamepadPreferredMode() or not IsValidQuestIndex(index) then return end

        local id = GetJournalQuestId(index)

        if selection and selection.master then
            -- Goods can already be gone. Check the selected journal
            -- identity and reward limits without expecting a daily crate.
            if selection.index == index and selection.quest == id and GetJournalQuestIsComplete(index)
                and rolis[Target()] and Enabled(selection.skill, "handIn")
                and CanCollectRewards(index) then
                claim = selection

                zo_callLater(function()
                    if claim == selection then claim = nil end
                end, 3000)

                CompleteQuest()
            end

            return
        end

        local craft = quests[id]

        if not craft or GetJournalQuestRepeatType(index) ~= QUEST_REPEAT_DAILY
            or not GetJournalQuestIsComplete(index) then return end

        -- Capture rewards before either the player or this addon claims them.
        -- The crafting advisor may have dropped the quest by this stage.
        if Enabled(craft.skill, "openRewards") then
            LibLFCrafting.Rewards.Expect(index, id, craft, function()
                return Enabled(craft.skill, "openRewards")
            end)
        end

        if selection and selection.index == index and selection.quest == id
            and craft == crates[Target()] and Enabled(craft.skill, "handIn")
            and Writs.CanDeliver(craft.skill, index) and CanCollectRewards(index) then
            CompleteQuest()
        end
    end)
end

-- Register once per crafting type after loading settings. A later call
-- replaces that craft's callbacks. A pickup preference can be as simple as
--
--     LibLFCrafting.Writs.Register(CRAFTING_TYPE_CLOTHIER, {
--         pickup = function() return settings.takeWrits end,
--     })
--
-- pickup(), progress(), handIn() and openRewards() read live preferences.
-- Omitted actions are off. Without progress the HUD follows pickup and
-- reward settings. handIn covers daily and master writs.
--
-- Optional station() returns whether crafting is in progress and whether
-- materials are missing. Call Tracker.Refresh(skill) when either changes.
--
-- requirement(index, condition, cache) returns a name and optional backpack
-- and bank counts. Return nil for the journal label. Each tooltip shares
-- cache.items and cache.check across its conditions.
--
-- For daily writs, deliveryCheck(index, journal) receives a DailyWrits.Read
-- snapshot. Return { safe = true } to permit delivery. To warn, return
-- { safe = false, status = text, message = detail, condition = i }.
-- Omit condition to keep all counts visible.
function Writs.Register(skill, callbacks)
    local craft = assert(Writs.GetCraft(skill), "Unknown daily writ craft")

    if not next(options) then Initialize() end
    if callbacks.deliveryCheck then LibLFCrafting.Tracker.WatchDelivery(skill) end

    options[skill] = callbacks

    for _, name in ipairs(craft.crates) do crates[TargetName(name)] = craft end
    for _, prompt in ipairs(craft.prompts) do titles[BoardTitle(prompt)] = skill end
    for _, id in ipairs(craft.quests) do quests[id] = craft end

    local title = BoardTitle(GetQuestName(craft.quests[1]))

    if title ~= "" then titles[title] = skill end
end

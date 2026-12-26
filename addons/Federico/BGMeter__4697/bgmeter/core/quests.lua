BGMeter = BGMeter or {}
local BGMeter = BGMeter

local A = BGMeter.zenimax.api
local C = BGMeter.zenimax.constants

local Quests = {}
local rev = 0

local function progress(i)
    for step = 1, A.quest_steps(i) do
        for cond = 1, A.quest_conditions(i, step) do
            local text, cur, max, fail, complete, _, visible = A.quest_condition(i, step, cond)
            if visible and not fail and not complete and max > 0 then return text, cur, max end
        end
    end
    return nil
end

function Quests.held()
    local list = {}
    for i = 1, C.MAX_JOURNAL_QUESTS do
        if A.quest_valid(i) and A.quest_type(i) == C.QUEST_TYPE_BATTLEGROUND then
            local text, cur, max = progress(i)
            list[#list + 1] = {
                name = A.quest_name(i),
                daily = A.quest_repeat(i) == C.QUEST_REPEAT_DAILY,
                ready = A.quest_ready(i),
                text = text, cur = cur, max = max,
            }
        end
    end
    return list
end

function Quests.first()
    local list = Quests.held()
    for i = 1, #list do
        if list[i].daily then return list[i] end
    end
    return list[1]
end

function Quests.rev() return rev end

function Quests.touch()
    rev = rev + 1
    if BGMeter.UI and BGMeter.UI.menu then BGMeter.UI.menu.refresh_if_visible() end
end

function Quests.init()
    local E = BGMeter.zenimax.events
    local function changed() Quests.touch() end
    E.register("BGMeterQuestAdded", C.EVENT_QUEST_ADDED, changed)
    E.register("BGMeterQuestRemoved", C.EVENT_QUEST_REMOVED, changed)
    E.register("BGMeterQuestAdvanced", C.EVENT_QUEST_ADVANCED, changed)
    E.register("BGMeterQuestCounter", C.EVENT_QUEST_CONDITION_COUNTER_CHANGED, changed)
end

function Quests.probe()
    local out = { "--- journal probe: index, type, repeat, ready, name, conditions ---",
        string.format("battleground type = %s, daily repeat = %s", tostring(C.QUEST_TYPE_BATTLEGROUND), tostring(C.QUEST_REPEAT_DAILY)) }
    for i = 1, C.MAX_JOURNAL_QUESTS do
        if A.quest_valid(i) then
            local conds = {}
            for step = 1, A.quest_steps(i) do
                for cond = 1, A.quest_conditions(i, step) do
                    local text, cur, max, fail, complete, _, visible = A.quest_condition(i, step, cond)
                    conds[#conds + 1] = string.format("[s%d c%d %s %d/%d%s%s%s]", step, cond, tostring(text), cur, max,
                        fail and " fail" or "", complete and " complete" or "", visible and "" or " hidden")
                end
            end
            out[#out + 1] = string.format("%d  type %s  repeat %s  ready %s  %s  %s", i, tostring(A.quest_type(i)),
                tostring(A.quest_repeat(i)), tostring(A.quest_ready(i)), tostring(A.quest_name(i)), table.concat(conds, " "))
        end
    end
    if #out == 2 then out[#out + 1] = "the journal is empty" end
    return out
end

BGMeter.Quests = Quests

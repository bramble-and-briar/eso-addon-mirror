-- Fury's Armory Toolset: scribing at an altar (2026.12.19.14).
--   Albert: "if the build calls for a different scribe skill than you have, give them the option
--   ... ensure a warning pop-up gets their click to confirm before making the new scribed skill".
--   Modeled on Caro's Skill Point Saver (Irniben): the game only scribes while you stand at a
--   scribing altar, so when you open one, the variation you loaded last is checked. Its scribed
--   skills on the bars whose scripts differ from yours are offered in one confirm pop-up with
--   the ink cost; nothing is scribed without that click. They are scribed one at a time, each
--   after the game says the last one is done; the first failure stops it with the game's reason.
local A = FurysArmory

local function T() return A.Theme end
local function Clean(text) return zo_strformat("<<1>>", text or "") end
local EVENT_NAME = A.name .. "Scribe"

local function InkLink() return GetScribingInkItemLink() end
local function InkHave() return GetItemLinkInventoryCount(InkLink(), INVENTORY_COUNT_BAG_OPTION_BACKPACK_AND_BANK_AND_CRAFT_BAG) end
local function InkName() return Clean(GetItemLinkName(InkLink())) end

-- The scribed skills on snapshot s's bars whose saved scripts differ from yours:
-- { { craftedId, a, b, c, name, scripts, cost, why } } (why = nil when it can be scribed).
function A.ScribeNeeds(s)
    local out = {}
    if not s or not s.scripts then return out end
    local slotted, live = A.SlottedKeys(s), A.LiveScripts()
    for key, want in pairs(s.scripts) do
        if slotted[key] and live[key] ~= want then
            local l, i = key:match("(%d+):(%d+)")
            local skill = A.SkillData(tonumber(l), tonumber(i))
            if skill and skill:IsCraftedAbility() then
                local craftedId = skill:GetCraftedAbilityId()
                local a, b, c = want:match("(%d+):(%d+):(%d+)")
                a, b, c = tonumber(a) or 0, tonumber(b) or 0, tonumber(c) or 0
                local e = { craftedId = craftedId, a = a, b = b, c = c, scripts = want,
                            name = Clean(GetCraftedAbilityDisplayName(craftedId)), cost = 0 }
                local locked = not IsCraftedAbilityUnlocked(craftedId)
                for _, id in ipairs({ a, b, c }) do
                    if id ~= 0 and not IsCraftedAbilityScriptUnlocked(id) then locked = true end
                end
                if locked then
                    e.why = GetString(SI_FURYSARMORY_SCRIBE_WHY_LOCKED)
                elseif not IsScribableScriptCombinationForCraftedAbility(craftedId, a, b, c) then
                    e.why = GetString(SI_FURYSARMORY_SCRIBE_WHY_COMBO)
                else
                    e.cost = GetCostToScribeScripts(craftedId, a, b, c)
                end
                out[#out + 1] = e
            end
        end
    end
    table.sort(out, function(x, y) return x.name < y.name end)
    return out
end

-- The ink the scribable ones need: a number for the load note.
function A.ScribeCost(needs)
    local cost = 0
    for _, e in ipairs(needs) do if not e.why then cost = cost + e.cost end end
    return cost
end

local queue

local function Stop()
    queue = nil
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Done", EVENT_CRAFT_COMPLETED)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Failed", EVENT_CRAFT_FAILED)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "End", EVENT_END_CRAFTING_STATION_INTERACT)
end

local function Next()
    if not queue then return end
    local e = table.remove(queue, 1)
    if not e then
        Stop()
        A.Msg(GetString(SI_FURYSARMORY_SCRIBE_ALL_DONE))
        A.RefreshPicked()
        A.RefreshChecklist(true)   -- 2026.12.19.26: the Scribing step ticks
        return
    end
    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_SCRIBE_GO), e.name, A.ScriptText(e.scripts)))
    RequestScribe(e.craftedId, e.a, e.b, e.c)
end

local function Start(list)
    queue = list
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Done", EVENT_CRAFT_COMPLETED, function(_, craft)
        if craft == CRAFTING_TYPE_SCRIBING then Next() end
    end)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Failed", EVENT_CRAFT_FAILED, function(_, result)
        Stop()
        A.Msg(GetString(SI_FURYSARMORY_SCRIBE_FAILED) .. " " .. GetString("SI_TRADESKILLRESULT", result))
    end)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "End", EVENT_END_CRAFTING_STATION_INTERACT, Stop)
    Next()
end

-- At a scribing altar: offer to scribe what the variation you loaded last needs.
-- (2026.12.19.26: also called by the load checklist when you are at the altar already.)
function A.ScribeOffer()
    if queue or not IsScribingEnabled() then return end
    local var = A.Var(A.Char().current)
    if not var then return end
    local needs = A.ScribeNeeds(A.VarSnap(var))
    if #needs == 0 then return end
    local can, cant, cost = {}, {}, 0
    for _, e in ipairs(needs) do
        if e.why then
            cant[#cant + 1] = "|c" .. A.Theme.HEX.BAD .. e.name .. ": " .. e.why .. "|r"
        else
            can[#can + 1] = e
            cost = cost + e.cost
        end
    end
    local lines = {}
    for _, e in ipairs(can) do lines[#lines + 1] = e.name .. ": " .. A.ScriptText(e.scripts) end
    for _, line in ipairs(cant) do lines[#lines + 1] = line end
    local have = InkHave()
    if #can == 0 then
        T().Confirm(GetString(SI_FURYSARMORY_SCRIBE_TITLE), zo_strformat(GetString(SI_FURYSARMORY_SCRIBE_NONE), var.name) .. "\n\n" .. table.concat(lines, "\n"), GetString(SI_OK), function() end)
        return
    end
    if cost > have then
        T().Confirm(GetString(SI_FURYSARMORY_SCRIBE_TITLE), zo_strformat(GetString(SI_FURYSARMORY_SCRIBE_NO_INK), var.name, cost, InkName(), have) .. "\n\n" .. table.concat(lines, "\n"), GetString(SI_OK), function() end)
        return
    end
    T().Confirm(GetString(SI_FURYSARMORY_SCRIBE_TITLE),
        zo_strformat(GetString(SI_FURYSARMORY_SCRIBE_ASK), #can, var.name) .. "\n\n" .. table.concat(lines, "\n") .. "\n\n"
            .. zo_strformat(GetString(SI_FURYSARMORY_SCRIBE_COST), cost, InkName(), have),
        GetString(SI_FURYSARMORY_SCRIBE_BUTTON), function() Start(can) end)
end

local function OnStation(_, craftingType)
    if craftingType == CRAFTING_TYPE_SCRIBING then A.ScribeOffer() end
end

function A.ScribeListen(on)
    if on then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_CRAFTING_STATION_INTERACT, OnStation)
    else
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_CRAFTING_STATION_INTERACT)
        Stop()
    end
end

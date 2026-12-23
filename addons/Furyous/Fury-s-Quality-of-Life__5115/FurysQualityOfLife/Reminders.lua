-- Fury's Quality of Life - reminders (1.0.54): research and riding lessons, for the character you
-- are on. Albert: "so everyone, even people with one toon, can use them". Fury's Character Toolset
-- keeps its own alerts for all characters; these are the small one-character version.
--
-- Research: a craft is named when it has an empty research slot AND traits still to learn, so a
-- craft with every trait learned is never named. Riding: a lesson is ready when the wait is over
-- and speed, stamina and carry are not all maxed yet.
--
-- When: once at login (a few seconds after the loading screen), when research finishes while you
-- play (the game's own event), and when the riding wait runs out (one timer for that moment).
-- How: each box has "Show it on screen as a pop-up" (on to begin with): a small game pop-up with
-- an OK button. Unticked, a chat line instead. Never shown in combat: it waits for the fight to end.
--
-- Off means off: nothing is registered until one of the two switches is on.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "Reminders"
local RIDING_TIMER = QOL.name .. "RidingTimer"
local LOGIN_TIMER = QOL.name .. "RemindLogin"
local DIALOG = "FURYSQUALITYOFLIFE_REMINDER"
local LOGIN_WAIT_MS = 5000

local CRAFTS = { CRAFTING_TYPE_BLACKSMITHING, CRAFTING_TYPE_CLOTHIER, CRAFTING_TYPE_WOODWORKING, CRAFTING_TYPE_JEWELRYCRAFTING }

local registered, loginDone = false, false
local pending = { popup = {}, chat = {} }

------------------------------------------------------------------------------
-- What is due
------------------------------------------------------------------------------

-- Empty research slots that can still be used, per craft: "Blacksmithing 1, Jewelry Crafting 1".
local function EmptySlots()
    local total, parts = 0, {}
    for _, craft in ipairs(CRAFTS) do
        local busy, unknown = 0, 0
        for line = 1, GetNumSmithingResearchLines(craft) do
            local _, _, numTraits = GetSmithingResearchLineInfo(craft, line)
            for trait = 1, numTraits do
                local duration = GetSmithingResearchLineTraitTimes(craft, line, trait)
                if duration and duration > 0 then
                    busy = busy + 1
                else
                    local _, _, known = GetSmithingResearchLineTraitInfo(craft, line, trait)
                    if not known then unknown = unknown + 1 end
                end
            end
        end
        local free = zo_min(GetMaxSimultaneousSmithingResearch(craft) - busy, unknown)
        if free > 0 then
            total = total + free
            parts[#parts + 1] = string.format("%s %d", zo_strformat("<<1>>", GetCraftingSkillName(craft)), free)
        end
    end
    return total, table.concat(parts, ", ")
end

local function RidingMaxed()
    local inv, maxInv, stam, maxStam, speed, maxSpeed = GetRidingStats()
    return inv >= maxInv and stam >= maxStam and speed >= maxSpeed
end

local function ResearchText(prefix)
    local total, list = EmptySlots()
    if total == 0 then return nil end
    if total == 1 then return string.format(GetString(SI_FURYSQUALITYOFLIFE_RESEARCH_1_EMPTY_SLOT), prefix or "", list) end
    return string.format(GetString(SI_FURYSQUALITYOFLIFE_RESEARCH_N_EMPTY_SLOTS), prefix or "", total, list)
end

------------------------------------------------------------------------------
-- Showing it
------------------------------------------------------------------------------

local function Dialog()
    if not ESO_Dialogs[DIALOG] then
        ZO_Dialogs_RegisterCustomDialog(DIALOG, {
            gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
            title = { text = QOL.title },
            mainText = { text = "<<1>>" },
            buttons = { { text = SI_OK } },
        })
    end
    return DIALOG
end

local function Flush()
    if IsUnitInCombat("player") or IsUnitDead("player") then return end   -- waits for the fight to end
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Combat", EVENT_PLAYER_COMBAT_STATE)
    for _, text in ipairs(pending.chat) do QOL.Msg(text, "reminders", "imp") end
    if #pending.popup > 0 then
        local text = table.concat(pending.popup, "\n")
        ZO_Dialogs_ReleaseDialog(Dialog())
        ZO_Dialogs_ShowDialog(Dialog(), nil, { mainTextParams = { text } })
    end
    pending = { popup = {}, chat = {} }
end

-- popupField: the box's "Show it on screen as a pop-up" switch.
local function Tell(text, popupField)
    if not text then return end
    local list = QOL.SV()[popupField] and pending.popup or pending.chat
    list[#list + 1] = text
end

local function Show()
    if #pending.popup == 0 and #pending.chat == 0 then return end
    if IsUnitInCombat("player") or IsUnitDead("player") then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Combat", EVENT_PLAYER_COMBAT_STATE, Flush)
        return
    end
    Flush()
end

------------------------------------------------------------------------------
-- Riding: one timer for the moment the wait is over
------------------------------------------------------------------------------

local function ScheduleRiding()
    EVENT_MANAGER:UnregisterForUpdate(RIDING_TIMER)
    if not QOL.SV().ridingRemind or RidingMaxed() then return end
    local ms = GetTimeUntilCanBeTrained()
    if ms <= 0 then return end
    EVENT_MANAGER:RegisterForUpdate(RIDING_TIMER, ms + 1000, function()
        EVENT_MANAGER:UnregisterForUpdate(RIDING_TIMER)
        if QOL.SV().ridingRemind and not RidingMaxed() and GetTimeUntilCanBeTrained() <= 0 then
            Tell(GetString(SI_FURYSQUALITYOFLIFE_RIDING_LESSON_READY), "ridingPopup")
            Show()
        else
            ScheduleRiding()
        end
    end)
end

------------------------------------------------------------------------------
-- Login and events
------------------------------------------------------------------------------

local function LoginCheck()
    EVENT_MANAGER:UnregisterForUpdate(LOGIN_TIMER)
    loginDone = true
    local sv = QOL.SV()
    if sv.researchRemind then Tell(ResearchText(), "researchPopup") end
    if sv.ridingRemind and not RidingMaxed() and GetTimeUntilCanBeTrained() <= 0 then
        Tell(GetString(SI_FURYSQUALITYOFLIFE_RIDING_LESSON_READY), "ridingPopup")
    end
    Show()
    ScheduleRiding()
end

local function OnResearchDone(_, craft, line, trait)
    if not loginDone or not QOL.SV().researchRemind then return end
    local item = GetSmithingResearchLineInfo(craft, line)
    local traitType = GetSmithingResearchLineTraitInfo(craft, line, trait)
    local done = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_RESEARCH_DONE), item, GetString("SI_ITEMTRAITTYPE", traitType))
    Tell(ResearchText(done) or (done .. GetString(SI_FURYSQUALITYOFLIFE_NO_EMPTY_SLOT_LEFT_TO_FILL)), "researchPopup")
    Show()
end

local function OnRidingImproved()
    ScheduleRiding()
end

-- Called by both switches. Registers only while one of them is on.
function QOL.RefreshReminders()
    local sv = QOL.SV()
    local want = sv.researchRemind or sv.ridingRemind
    if want and not registered then
        registered = true
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_SMITHING_TRAIT_RESEARCH_COMPLETED, OnResearchDone)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_RIDING_SKILL_IMPROVEMENT, OnRidingImproved)
    elseif not want and registered then
        registered = false
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_SMITHING_TRAIT_RESEARCH_COMPLETED)
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_RIDING_SKILL_IMPROVEMENT)
    end
    if loginDone then ScheduleRiding() end
end

-- "Try it" buttons: show what this character has now, even when nothing is due.
function QOL.TryResearchReminder()
    Tell(ResearchText() or GetString(SI_FURYSQUALITYOFLIFE_RESEARCH_NO_EMPTY_SLOT_WITH_TRAITS), "researchPopup")
    Show()
end

function QOL.TryRidingReminder()
    local text
    if RidingMaxed() then
        text = GetString(SI_FURYSQUALITYOFLIFE_RIDING_SPEED_STAMINA_AND_CARRY_ARE)
    elseif GetTimeUntilCanBeTrained() <= 0 then
        text = GetString(SI_FURYSQUALITYOFLIFE_RIDING_LESSON_READY)
    else
        text = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_RIDING_NEXT_LESSON_IN_TIME), ZO_FormatTimeMilliseconds(GetTimeUntilCanBeTrained(), TIME_FORMAT_STYLE_DESCRIPTIVE_SHORT, TIME_FORMAT_PRECISION_SECONDS))
    end
    Tell(text, "ridingPopup")
    Show()
end

-- At login (from FurysQualityOfLife.lua, after the saved settings load).
function QOL.InitReminders()
    QOL.RefreshReminders()
    local sv = QOL.SV()
    if not (sv.researchRemind or sv.ridingRemind) then
        loginDone = true   -- turned on later: the switches check from then on
        return
    end
    -- after the first loading screen, then a few seconds for the game to settle
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Login", EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Login", EVENT_PLAYER_ACTIVATED)
        EVENT_MANAGER:RegisterForUpdate(LOGIN_TIMER, LOGIN_WAIT_MS, LoginCheck)
    end)
end

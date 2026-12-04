local AH = _G.MarkTrialHelper
local IS_RU = (GetCVar("language.2") == "ru")

ZO_CreateStringId("SI_BINDING_NAME_MARKTRIALHELPER_LEAVE_INSTANCE", IS_RU and "Быстрый выход из группы в данже / триале" or "Quick Leave Group in Dungeon / Trial")

local function IsInGroupInstance()
    if not IsUnitGrouped("player") then return false end
    if IsInstanceEndlessDungeon() then return false end
    return GetCurrentZoneDungeonDifficulty() ~= DUNGEON_DIFFICULTY_NONE
end

function AH.LeaveGroupInstance()
    if not IsInGroupInstance() then
        d(IS_RU and "|cff9900[Mark Trial Helper]|r Выход работает только в группе внутри подземелья или триала."
                or "|cff9900[Mark Trial Helper]|r Quick leave works only while grouped inside a dungeon or trial.")
        return
    end

    d(IS_RU and "|cff9900[Mark Trial Helper]|r Выходим из группы — нажмите |c00ff00X|r, чтобы покинуть локацию."
            or "|cff9900[Mark Trial Helper]|r Left group — press |c00ff00X|r to exit the instance.")
    GroupLeave()
end

local function OnDungeonCompleted()
    if not AH.Vars or AH.Vars.NotifyDungeonComplete == false then return end
    if IsInGroupInstance() then
        d(IS_RU and "|cff9900[Mark Trial Helper]|r Подземелье пройдено! Нажмите горячую клавишу (или |c00ff00/mleave|r), чтобы выйти из группы, затем |c00ff00X|r."
                or "|cff9900[Mark Trial Helper]|r Dungeon complete! Press your keybind (or type |c00ff00/mleave|r) to leave the group, then press |c00ff00X|r.")
    end
end

EVENT_MANAGER:RegisterForEvent(AH.Name .. "_LfgComplete", EVENT_LFG_ACTIVITY_COMPLETED, OnDungeonCompleted)
SLASH_COMMANDS["/mleave"] = function() AH.LeaveGroupInstance() end
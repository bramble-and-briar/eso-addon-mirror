-- Hide Enemy Rank
-- Runs only when the game redraws the target bar. No timers, no polling.

local NAME = "HideEnemyRank"
local DEFAULTS = { enabled = true, allies = false, warRank = false, showCP = true, showClass = true }
local TARGET_TAGS = { reticleover = true, reticleovertarget = true }
local sv

-- True for players this add-on is allowed to change on the target bar.
local function IsCovered(unitTag)
    if not (sv and TARGET_TAGS[unitTag] and IsUnitPlayer(unitTag)) then return false end
    return sv.allies or IsUnitAttackable(unitTag) or not AreUnitsCurrentlyAllied("player", unitTag)
end

local function ClassIcon(unitTag)
    local getIcon = ZO_GetPlatformClassIcon or GetPlatformClassIcon
    local classId = GetUnitClassId(unitTag)
    local path = getIcon and classId and classId > 0 and getIcon(classId)
    if not path then return nil end
    local size = IsInGamepadPreferredMode() and 36 or 24
    return zo_iconFormat(path, size, size)
end

local function AfterUpdateLevel(frame)
    local unitTag = frame:GetUnitTag()
    if not (frame.levelLabel and IsCovered(unitTag)) then return end

    local battlePass = frame:ShouldShowVeterancyInfo()
    local parts = {}
    if sv.showClass then
        parts[#parts + 1] = ClassIcon(unitTag)
    end
    if battlePass and not sv.enabled then
        parts[#parts + 1] = frame.levelLabel:GetText() -- the rank text the game just wrote
    end
    if IsUnitChampion(unitTag) then
        local cp = GetUnitEffectiveChampionPoints(unitTag) or 0
        if sv.showCP and cp > 0 then
            parts[#parts + 1] = "CP " .. cp
        end
    elseif not battlePass then
        parts[#parts + 1] = tostring(GetUnitLevel(unitTag)) -- under level 50
    end

    if #parts > 0 then
        frame.levelLabel:SetText(table.concat(parts, "  "))
        frame.levelLabel:SetHidden(false)
        frame.nameLabel:SetAnchor(TOPLEFT, frame.levelLabel, TOPRIGHT, 10, 0)
    else
        frame.levelLabel:SetHidden(true)
        frame.nameLabel:SetAnchor(TOPLEFT) -- slide the name into the gap
    end
    if frame.championIcon then
        frame.championIcon:SetHidden(true) -- "CP" text replaces it
    end
    if sv.enabled and frame.veterancyRankIcon then
        frame.veterancyRankIcon:SetHidden(true)
    end
end

local function AfterUpdateRank(frame)
    if frame.rankIcon and IsCovered(frame:GetUnitTag()) and sv.warRank then
        frame.rankIcon:SetHidden(true)
    end
end

local function Refresh()
    for unitTag in pairs(TARGET_TAGS) do
        local frame = ZO_UnitFrames_GetUnitFrame(unitTag)
        if frame and DoesUnitExist(unitTag) then
            frame:UpdateLevel()
            frame:UpdateRank()
        end
    end
end

local function BuildSettings()
    local LHAS = LibHarvensAddonSettings
    if not LHAS then return end
    local panel = LHAS:AddAddon("Hide Enemy Rank", { allowDefaults = true })
    if not panel then return end
    local function Checkbox(key, label, tooltip)
        panel:AddSetting({
            type = LHAS.ST_CHECKBOX,
            label = label,
            tooltip = tooltip,
            default = DEFAULTS[key],
            getFunction = function() return sv[key] end,
            setFunction = function(value) sv[key] = value; Refresh() end,
        })
    end
    Checkbox("enabled", "Hide battle pass rank", "Hides the Veterancy rank, title and icon on enemy players.")
    Checkbox("showCP", "Show CP number", "Shows the player's Champion Points beside their name.")
    Checkbox("showClass", "Show class", "Shows the player's class icon beside their name.")
    Checkbox("warRank", "Hide Alliance War rank icon", "Hides the older Alliance War rank icon beside their name too.")
    Checkbox("allies", "Use on friendly players too", "Applies these options to your own side as well.")
end

local function OnCommand(text)
    text = zo_strlower(text or "")
    local key = (text:find("class") and "showClass") or (text:find("cp") and "showCP")
        or (text:find("war") and "warRank") or (text:find("all") and "allies") or "enabled"
    sv[key] = not sv[key]
    Refresh()
    local names = { enabled = "Hide battle pass rank", warRank = "Hide Alliance War icon", allies = "Use on friendly players",
        showCP = "Show CP number", showClass = "Show class" }
    CHAT_ROUTER:AddSystemMessage(names[key] .. ": " .. (sv[key] and "ON" or "OFF"))
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("HideEnemyRankSV", 1, nil, DEFAULTS)
    SecurePostHook(ZO_UnitFrameObject, "UpdateLevel", AfterUpdateLevel)
    SecurePostHook(ZO_UnitFrameObject, "UpdateRank", AfterUpdateRank)
    BuildSettings()
    SLASH_COMMANDS["/hiderank"] = OnCommand
end)

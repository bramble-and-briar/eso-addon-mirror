local ME = AllinOne
local DT = ME.DungeonsTrials

--------------------------------------------------
-- Config
--------------------------------------------------
local HUD_SCENES   = { hud = true, hudui = true }
local CRATE_SCENES = { crownCrateGamepad = true, crownCrateKeyboard = true }

local FIRST_SLOT        = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1
local SLOT_COUNT        = 5
local GRAVE_LORD_LINE   = 131
local LIVING_DEATH_LINE = 133
local SIPHON_IDS = { [115924] = true, [118008] = true, [118763] = true }
local TETHER_IDS = { [115926] = true, [118070] = true, [118122] = true }

local PLACE_KEYS = {
    dungeons = "dungeonsHideDungeons",
    trials   = "dungeonsHideTrials",
}

DT.placeChoices = {
    { name = "Dungeons", value = "dungeons" },
    { name = "Trials",   value = "trials"   },
}

local hiding      = false
local corpseShown = false
local paused      = false
local watching    = false

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function SV()
    return DT:Settings()
end

local function IsOn()
    local sv = SV()
    return sv ~= nil and sv.dungeonsHidePlayers == true
end

local function CurrentPlace()
    if IsActiveWorldBattleground() or IsPlayerInAvAWorld() then return nil end
    if IsPlayerInRaid() then return "trials" end
    if IsInstanceEndlessDungeon() then return "dungeons" end
    if IsUnitInDungeon("player") and GetCurrentZoneDungeonDifficulty() ~= DUNGEON_DIFFICULTY_NONE then
        return "dungeons"
    end
    return nil
end

local function LineActive(skillLineId)
    if not (SKILLS_DATA_MANAGER and SKILLS_DATA_MANAGER.GetSkillLineDataById) then return false end
    local data = SKILLS_DATA_MANAGER:GetSkillLineDataById(skillLineId)
    return data ~= nil and data:IsActive() == true
end

local function Slotted(ids)
    for i = 0, SLOT_COUNT - 1 do
        local slot = FIRST_SLOT + i
        if ids[GetSlotBoundId(slot, HOTBAR_CATEGORY_PRIMARY)] or ids[GetSlotBoundId(slot, HOTBAR_CATEGORY_BACKUP)] then
            return true
        end
    end
    return false
end

local function UsesCorpses()
    return (LineActive(GRAVE_LORD_LINE) and Slotted(SIPHON_IDS))
        or (LineActive(LIVING_DEATH_LINE) and Slotted(TETHER_IDS))
end

local function SetPlayersHidden(hide)
    if type(SetCrownCrateNPCVisible) ~= "function" then return end
    pcall(SetCrownCrateNPCVisible, hide == true)
end

local function InHud()
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end

local function SwitchOn()
    if InHud() then
        paused = false
        SetPlayersHidden(true)
    else
        paused = true
        SetPlayersHidden(false)
    end
end

--------------------------------------------------
-- Hide Players
--------------------------------------------------
function DT:ShouldHide()
    if not IsOn() then return false end
    local place = CurrentPlace()
    if not place then return false end
    return SV()[PLACE_KEYS[place]] == true
end

local function OnSceneChanged(scene, _, newState)
    DT:OnSceneChanged(scene, newState)
end

local function Watch(on)
    if on == watching then return end
    watching = on
    local name = ME.name .. "_HidePlayers"
    if on then
        SCENE_MANAGER:RegisterCallback("SceneStateChanged", OnSceneChanged)
        EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_COMBAT_STATE,
            function(_, inCombat) DT:OnCombatState(inCombat) end)
    else
        SCENE_MANAGER:UnregisterCallback("SceneStateChanged", OnSceneChanged)
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_PLAYER_COMBAT_STATE)
    end
end

function DT:Apply(force)
    Watch(IsOn())
    if self:ShouldHide() then
        if corpseShown and not force then return end
        if IsUnitInCombat("player") and UsesCorpses() then return end
        corpseShown = false
        if force or not hiding then SwitchOn() end
        hiding = true
    elseif hiding then
        SetPlayersHidden(false)
        hiding = false
        paused = false
    end
end

function DT:IsHiding()
    return IsOn()
end

function DT:SetHiding(value)
    SV().dungeonsHidePlayers = value == true
    self:Apply()
end

function DT:OnCombatState(inCombat)
    if not (inCombat and hiding) then return end
    if not UsesCorpses() then return end
    SetPlayersHidden(false)
    hiding = false
    paused = false
    corpseShown = true
end

function DT:OnSceneChanged(scene, newState)
    if not hiding then return end
    local name = scene:GetName()
    if HUD_SCENES[name] then
        if newState == SCENE_SHOWN and paused then SwitchOn() end
    elseif CRATE_SCENES[name] then
        if newState == SCENE_SHOWING then paused = true end
    elseif newState == SCENE_SHOWING and not paused then
        paused = true
        SetPlayersHidden(false)
    end
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function DT:HidePlayersOptions()
    local defaults = self.defaults

    local function IsOff() return not IsOn() end

    return {
        {
            type    = "toggle",
            name    = "Enabled",
            preset  = "YES_NO",
            default = defaults.dungeonsHidePlayers,
            tooltip = "Hides your group's characters so you only see yourself. Helps with lag and clutter.\n\n"
                   .. "They can pop back in after loading screens, deaths and menus, and hide again when they:\n"
                   .. ME:Bullets({ "Bar swap", "Do something that changes how they look" })
                   .. "\n\nWith a Necromancer Siphon or Tether skill slotted, they show again "
                   .. "in combat so you can use corpses.\n\n" .. ME:DefaultTip("No"),
            getFunc = function() return SV().dungeonsHidePlayers end,
            setFunc = function(val)
                SV().dungeonsHidePlayers = val
                DT:Apply()
            end,
        },
        {
            type     = "checklist",
            name     = "Hide in",
            choices  = self.placeChoices,
            default  = { "dungeons", "trials" },
            details  = "Where it hides your group:\n" .. ME:Bullets({ "Dungeons", "Trials" }) .. "\n\n" .. ME:DefaultTip("Both"),
            disabled = IsOff,
            getFunc  = function()
                local sv = SV()
                local values = {}
                for i = 1, #DT.placeChoices do
                    local value = DT.placeChoices[i].value
                    if sv[PLACE_KEYS[value]] then values[#values + 1] = value end
                end
                return values
            end,
            setFunc  = function(values)
                local sv = SV()
                local set = {}
                if type(values) == "table" then
                    for i = 1, #values do set[values[i]] = true end
                end
                for value, key in pairs(PLACE_KEYS) do
                    sv[key] = set[value] == true
                end
                DT:Apply()
            end,
        },
    }
end

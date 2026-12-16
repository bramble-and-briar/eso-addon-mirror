--[[
  Tamriel Splits — Hide group
  Makes your group members invisible to you, the same way HideGroup / HideGroupNecro do it:
  while the Crown Crates NPC is "out", the game hides group members. So hiding turns that NPC on
  (each group member then vanishes the next time they update, e.g. a bar swap or a loading screen),
  and showing turns it off again from the Character screen so everyone reappears straight away.

  Necromancers need group members visible to use corpses with Siphon (Grave Lord) or Tether
  (Living Death), so if you have one of those slotted, entering combat brings the group back
  until your next loading screen.

  While the group is hidden, group member nameplates and health bars can be hidden, always shown,
  or left as your own settings; your own settings are put back afterwards.
]]

local TS = TamrielSplits
local EM = EVENT_MANAGER

local HG = {}
TS.HideGroup = HG

local npcOut = false           -- is the hiding trick currently active?

-- Necromancer skills that need corpses from the group visible
local GRAVE_LORD_LINE, LIVING_DEATH_LINE = 131, 133
local SIPHON = { [115924] = true, [118008] = true, [118763] = true }   -- Shocking / Mystic / Detonating Siphon
local TETHER = { [115926] = true, [118070] = true, [118122] = true }   -- Restoring / Braided Tether, Mortal Coil

local function Msg(text) d(TS.Tag() .. " " .. text) end

local function LineActive(id)
    if not (SKILLS_DATA_MANAGER and SKILLS_DATA_MANAGER.GetSkillLineDataById) then return false end
    local line = SKILLS_DATA_MANAGER:GetSkillLineDataById(id)
    return line ~= nil and line:IsActive()
end

local function AnySlotted(ids)
    if type(GetSlotBoundId) ~= "function" then return false end
    for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        for slot = 3, 7 do
            if ids[GetSlotBoundId(slot, bar)] then return true end
        end
    end
    return false
end

-- Necromancer with Siphon or Tether slotted (they need the group's corpses)
function HG.NeedsCorpses()
    return (LineActive(GRAVE_LORD_LINE) and AnySlotted(SIPHON))
        or (LineActive(LIVING_DEATH_LINE) and AnySlotted(TETHER))
end

----------------------------------------------------------------------
-- Nameplates and health bars of group members while hidden
----------------------------------------------------------------------
local function Plates()
    return SETTING_TYPE_NAMEPLATES, NAMEPLATE_TYPE_GROUP_MEMBER_NAMEPLATES, NAMEPLATE_TYPE_GROUP_MEMBER_HEALTHBARS
end

local function ApplyPlates()
    local sv = TS.sv
    if type(GetSetting) ~= "function" or not NAMEPLATE_TYPE_GROUP_MEMBER_NAMEPLATES then return end
    local stype, plates, bars = Plates()
    -- remember your own settings once, so they can be put back
    if sv.hgSavedPlates == nil then
        sv.hgSavedPlates = GetSetting(stype, plates)
        sv.hgSavedBars = GetSetting(stype, bars)
    end
    -- "never" hides them, "always" shows them for everyone, "keep" leaves your own setting alone
    local function Apply(id, mode)
        if mode == "never" then SetSetting(stype, id, tostring(NAMEPLATE_CHOICE_NEVER))
        elseif mode == "always" and NAMEPLATE_CHOICE_ALWAYS then SetSetting(stype, id, tostring(NAMEPLATE_CHOICE_ALWAYS)) end
    end
    Apply(plates, sv.hgPlates)
    Apply(bars, sv.hgBars)
end

local function RestorePlates()
    local sv = TS.sv
    if type(SetSetting) ~= "function" or sv.hgSavedPlates == nil then return end
    local stype, plates, bars = Plates()
    SetSetting(stype, plates, sv.hgSavedPlates)
    SetSetting(stype, bars, sv.hgSavedBars)
    sv.hgSavedPlates, sv.hgSavedBars = nil, nil
end

----------------------------------------------------------------------
-- The trick itself
----------------------------------------------------------------------
local function NpcOut()
    if type(SetCrownCrateNPCVisible) ~= "function" then return end
    SetCrownCrateNPCVisible(true)
    npcOut = true
end

-- Brings group members back right away: briefly opens the Character screen, turns the NPC off,
-- and returns to where you were.
local function ForceVisible()
    npcOut = false
    if type(SetCrownCrateNPCVisible) ~= "function" then return end
    if type(IsPlayerActivated) == "function" and not IsPlayerActivated() then return end
    local current = SCENE_MANAGER and SCENE_MANAGER.currentScene and SCENE_MANAGER.currentScene:GetName() or ""
    if current == "stats" then
        SetCrownCrateNPCVisible(false)
        return
    end
    SCENE_MANAGER:Show("stats")
    zo_callLater(function()
        SetCrownCrateNPCVisible(false)
        if current == "hudui" or current == "" then SCENE_MANAGER:Show("hud")
        else SCENE_MANAGER:Show(current) end
    end, 20)
end

function HG.IsOn() return TS.sv and TS.sv.hideGroup == true end

-- on = true hides the group, false shows it, nil toggles
function HG.Set(on)
    if on == nil then on = not HG.IsOn() end
    TS.sv.hideGroup = on and true or false
    if on then
        NpcOut()
        ApplyPlates()
        if TS.sv.chatMessages ~= false then Msg("Group hidden. Members vanish the next time they bar swap or load in.") end
    else
        ForceVisible()
        RestorePlates()
        if TS.sv.chatMessages ~= false then Msg("Group shown.") end
    end
    if TS.Settings_Sync then TS.Settings_Sync() end
end

function HG.Toggle() HG.Set(nil) end

-- Nameplate / health bar choices changed while hidden: apply them now.
function HG.RefreshPlates()
    if not HG.IsOn() then return end
    RestorePlates()
    ApplyPlates()
end

----------------------------------------------------------------------
-- Events
----------------------------------------------------------------------
local function OnPlayerActivated()
    -- every loading screen: hide again (unless you're in combat)
    if HG.IsOn() and not IsUnitInCombat("player") then NpcOut() end
end

local function OnCombat(_, inCombat)
    -- necromancers need corpses: bring the group back for the fight (hidden again after the next load)
    if inCombat and HG.IsOn() and npcOut and HG.NeedsCorpses() then
        SetCrownCrateNPCVisible(false)
        npcOut = false
    end
end

function HG.Init()
    EM:RegisterForEvent(TS.name .. "_HideGroup", EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EM:RegisterForEvent(TS.name .. "_HideGroupCombat", EVENT_PLAYER_COMBAT_STATE, OnCombat)
    -- /hidegroup like the original addon, unless another addon already uses that command
    if SLASH_COMMANDS and not SLASH_COMMANDS["/hidegroup"] then
        SLASH_COMMANDS["/hidegroup"] = function(arg)
            arg = zo_strlower(zo_strtrim(arg or ""))
            if arg == "" then HG.Toggle()
            elseif arg == "1" or arg == "true" or arg == "on" then HG.Set(true)
            else HG.Set(false) end
        end
    end
end

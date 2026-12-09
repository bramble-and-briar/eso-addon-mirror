-- BSD Zero Clause License
--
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
-- Minimal ESO controls and events used by the addon. Unexpected methods fail.

local constants = {
    "COMBAT_MECHANIC_FLAGS_HEALTH", "COMBAT_MECHANIC_FLAGS_MAGICKA", "COMBAT_MECHANIC_FLAGS_STAMINA",
    "COMBAT_MECHANIC_FLAGS_MOUNT_STAMINA", "ATTRIBUTE_VISUAL_POWER_SHIELDING", "ATTRIBUTE_VISUAL_TRAUMA",
    "ATTRIBUTE_VISUAL_NO_HEALING", "STAT_MITIGATION", "ATTRIBUTE_HEALTH", "BUFF_TYPE_MAJOR_DEFILE",
    "BUFF_TYPE_MINOR_DEFILE", "BUFF_EFFECT_TYPE_DEBUFF", "EFFECT_RESULT_GAINED", "EFFECT_RESULT_FADED",
    "EVENT_ADD_ON_LOADED", "EVENT_EFFECT_CHANGED", "EVENT_EFFECTS_FULL_UPDATE", "EVENT_POWER_UPDATE",
    "EVENT_PLAYER_ACTIVATED", "EVENT_PLAYER_DEACTIVATED", "EVENT_MOUNTED_STATE_CHANGED", "EVENT_PLAYER_COMBAT_STATE",
    "EVENT_GROUP_UPDATE", "EVENT_RETICLE_TARGET_CHANGED", "EVENT_DISPOSITION_UPDATE",
    "UNIT_REACTION_FRIENDLY", "UNIT_REACTION_NEUTRAL", "UNIT_REACTION_HOSTILE", "UNIT_REACTION_COMPANION",
    "UNIT_REACTION_NPC_ALLY", "UNIT_REACTION_PLAYER_ALLY",
    "EVENT_TARGET_MARKER_UPDATE", "EVENT_UNIT_CHARACTER_NAME_CHANGED", "TARGET_MARKER_TYPE_NONE",
    "MONSTER_DIFFICULTY_EASY", "MONSTER_DIFFICULTY_NORMAL", "MONSTER_DIFFICULTY_HARD", "MONSTER_DIFFICULTY_DEADLY",
    "SI_TOOLTIP_UNIT_CAPTION",
    "ALLIANCE_NONE", "ALLIANCE_EBONHEART_PACT", "ALLIANCE_DAGGERFALL_COVENANT",
    "EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED", "EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED", "EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED",
    "EVENT_ATTRIBUTE_UPGRADE_UPDATED", "EVENT_ARMORY_BUILD_RESTORE_RESPONSE", "EVENT_INVENTORY_SINGLE_SLOT_UPDATE",
    "ARMORY_BUILD_RESTORE_RESULT_SUCCESS", "REGISTER_FILTER_UNIT_TAG", "REGISTER_FILTER_POWER_TYPE",
    "BAG_WORN", "CT_TEXTURE", "CT_LABEL", "DT_LOW", "DL_BACKGROUND",
    "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT", "TOP", "BOTTOM", "LEFT", "RIGHT", "CENTER", "CT_CONTROL",
    "SCENE_SHOWING", "SCENE_SHOWN", "SCENE_HIDING", "SCENE_HIDDEN",
    "EVENT_COMBAT_EVENT", "REGISTER_FILTER_IS_ERROR", "REGISTER_FILTER_COMBAT_RESULT",
    "REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE", "COMBAT_UNIT_TYPE_PLAYER", "COMBAT_UNIT_TYPE_OTHER",
    "ACTION_RESULT_DAMAGE", "ACTION_RESULT_CRITICAL_DAMAGE", "ACTION_RESULT_BLOCKED_DAMAGE",
    "ACTION_RESULT_DOT_TICK", "ACTION_RESULT_DOT_TICK_CRITICAL", "ACTION_RESULT_FALL_DAMAGE",
    "ACTION_RESULT_PRECISE_DAMAGE", "ACTION_RESULT_WRECKING_DAMAGE", "ACTION_RESULT_DAMAGE_SHIELDED",
    "ANIMATION_ALPHA", "ANIMATION_PLAYBACK_ONE_SHOT",
    "CT_BACKDROP", "NUMBER_ABBREVIATION_PRECISION_TENTHS", "EVENT_STATS_UPDATED", "EVENT_ACTIVE_WEAPON_PAIR_CHANGED",
    "REGISTER_FILTER_BAG_ID", "REGISTER_FILTER_ABILITY_ID", "REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE",
    "EVENT_EXPERIENCE_UPDATE", "EVENT_LEVEL_UPDATE", "EVENT_CHAMPION_POINT_UPDATE", "EVENT_CHAMPION_LEVEL_ACHIEVED",
    "SI_UNIT_NAME", "TEXT_WRAP_MODE_ELLIPSIS", "TEXT_ALIGN_LEFT", "TEXT_ALIGN_RIGHT",
    "DUNGEON_DIFFICULTY_NORMAL",
    "CHAMPION_DISCIPLINE_TYPE_CONDITIONING", "CHAMPION_DISCIPLINE_TYPE_WORLD", "CHAMPION_DISCIPLINE_TYPE_COMBAT",
}
for index, name in ipairs(constants) do _G[name] = index end

local unpack = table.unpack or unpack
local methods = {}
function methods:SetTexture(path)
    local originalArc = path:gsub("%-soft%-bevel%.dds$", ".dds"):gsub("%-matte%.dds$", ".dds")
    assert(path == "/LFPlayerFrames/art/horse.dds"
        or originalArc == "/LFPlayerFrames/art/arcs.dds" or originalArc == "/LFPlayerFrames/art/mount-arc.dds"
        or originalArc == "/LFPlayerFrames/art/mount-arc-outside.dds"
        or path == "/LFPlayerFrames/art/health-outline.dds" or path == "/LFPlayerFrames/art/straight-bar.dds"
        or path == "/LFPlayerFrames/art/soft-bevel-bar.dds" or path == "/LFPlayerFrames/art/soft-bevel-cap.dds"
        or path == "/LFPlayerFrames/art/matte-bar.dds" or path == "LuiMedia/media/unitframes/textures/Minimalistic.dds"
        or path == "LuiMedia/media/unitframes/textures/InnerShadow.dds"
        or path == "/esoui/art/icons/class/class_warden.dds" or path == "/esoui/art/icons/class/class_sorcerer.dds")
    self.texture = path
end
function methods:SetHidden(hidden)
    self.hiddenWrites = (self.hiddenWrites or 0) + 1
    local wasHidden = self.hidden
    self.hidden = hidden
    if wasHidden and not hidden and self.OnShow then self:OnShow() end
end
function methods:SetDrawTier(tier) self.tier = tier end
function methods:SetDrawLayer(layer) self.layer = layer end
function methods:SetDrawLevel(level) self.level = level end
function methods:SetMouseEnabled(enabled) self.mouseEnabled = enabled end
function methods:SetClampedToScreen(clamped) self.clamped = clamped end
function methods:ClearAnchors() self.anchor = nil end
function methods:SetAnchor(...) self.anchor = { ... } end
function methods:SetDimensions(width, height)
    assert(width > 0 and height > 0)
    self.width, self.height = width, height
end
function methods:SetWidth(width)
    assert(width > 0)
    self.width = width
end
function methods:SetHeight(height)
    assert(height > 0)
    self.height = height
end
function methods:SetTextureCoords(u1, u2, v1, v2)
    assert(u1 >= 0 and u1 <= 1 and u2 >= 0 and u2 <= 1)
    assert(v1 >= 0 and v1 < v2 and v2 <= 1)
    self.coords = { u1, u2, v1, v2 }
end
function methods:SetColor(...)
    assert(self.kind ~= CT_BACKDROP)
    self.color = { ... }
end
function methods:SetCenterColor(...) self.centerColor = { ... } end
function methods:SetEdgeColor(...) self.edgeColor = { ... } end
function methods:SetAlpha(alpha) self.alpha = alpha end
function methods:SetScale(scale) self.scale = scale end
function methods:SetTransformNormalizedOriginPoint(...) self.transformOrigin = { ... } end
function methods:SetTransformRotation(...) self.rotation = { ... } end
function methods:SetFont(font) self.font = font end
function methods:GetFontHeight() return 16 end
function methods:SetHorizontalAlignment(alignment) self.alignment = alignment end
function methods:SetWrapMode(mode) self.wrapMode = mode end
function methods:SetMaxLineCount(count) self.maxLineCount = count end
function methods:SetText(value) self.text = value end
function methods:GetTextWidth()
    assert(self.text and not self.hidden)
    local iconWidth = 0
    local text = self.text:gsub("|t(%d+):%d+:[^|]+|t", function(width)
        iconWidth = iconWidth + tonumber(width)
        return ""
    end)
    return #text * 8 + iconWidth
end
function methods:GetTextHeight()
    assert(self.text and not self.hidden)
    return 16
end

local function control()
    return setmetatable({ children = {}, hidden = false }, { __index = methods })
end

local function matches(event, args, filter, expected)
    if filter == REGISTER_FILTER_UNIT_TAG then
        local unitIndex = event == EVENT_EFFECT_CHANGED and 4 or 1
        return args[unitIndex] == expected
    elseif filter == REGISTER_FILTER_POWER_TYPE then
        assert(event == EVENT_POWER_UPDATE)
        return args[3] == expected
    elseif filter == REGISTER_FILTER_IS_ERROR then
        assert(event == EVENT_COMBAT_EVENT)
        return args[2] == expected
    elseif filter == REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE then
        assert(event == EVENT_COMBAT_EVENT)
        return args[9] == expected
    elseif filter == REGISTER_FILTER_COMBAT_RESULT then
        assert(event == EVENT_COMBAT_EVENT)
        return args[1] == expected
    elseif filter == REGISTER_FILTER_BAG_ID then
        assert(event == EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        return args[1] == expected
    elseif filter == REGISTER_FILTER_ABILITY_ID then
        assert(event == EVENT_COMBAT_EVENT)
        return args[16] == expected
    elseif filter == REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE then
        assert(event == EVENT_COMBAT_EVENT)
        return args[7] == expected
    end
    error("Unexpected filter")
end

local function copySavedVariables(source, destination)
    for key, value in pairs(source or {}) do
        destination[key] = type(value) == "table" and copySavedVariables(value, {}) or value
    end
    return destination
end

return function(character, savedHud, savedSettings)
    LuiMedia = nil
    LFPlayerFramesSavedVariables = nil
    local mock = {
        powers = {
            [COMBAT_MECHANIC_FLAGS_HEALTH] = { 30000, 30000, 30000 },
            [COMBAT_MECHANIC_FLAGS_MAGICKA] = { 24000, 24000, 24000 },
            [COMBAT_MECHANIC_FLAGS_STAMINA] = { 18000, 18000, 18000 },
            [COMBAT_MECHANIC_FLAGS_MOUNT_STAMINA] = { 100, 100, 100 },
        },
        visuals = {},
        visualReads = {},
        buffs = {},
        buffTypes = {},
        events = {},
        updates = {},
        windows = {},
        character = copySavedVariables(character, {}),
        savedHud = savedHud or { keyboard = {}, gamepad = {} },
        hudElements = { keyboard = {}, gamepad = {} },
        hudProfileReady = true,
        redraws = 0,
        dodgeCost = 3500,
        dodgeCostReads = 0,
        progressionReads = 0,
        progression = { name = "Test Character", level = 21, xp = 2000, xpMaximum = 8000, points = 0, cpXP = 0,
            classId = 4, classIcon = "/esoui/art/icons/class/class_warden.dds", championIcon = "champion-icon.dds" },
        editorRefreshes = 0,
        time = 0,
        timelines = {},
    }

    EVENT_MANAGER = {}
    function EVENT_MANAGER:RegisterForEvent(namespace, event, callback)
        mock.events[event] = mock.events[event] or {}
        assert(mock.events[event][namespace] == nil, "Already registered for event")
        mock.events[event][namespace] = { callback = callback, filters = {} }
    end
    function EVENT_MANAGER:UnregisterForEvent(namespace, event) mock.events[event][namespace] = nil end
    function EVENT_MANAGER:AddFilterForEvent(namespace, event, ...)
        mock.events[event][namespace].filters = { ... }
    end
    function EVENT_MANAGER:RegisterForUpdate(namespace, delay, callback)
        assert(mock.updates[namespace] == nil, "Already registered for update")
        mock.updates[namespace] = { delay = delay, due = mock.time + delay, callback = callback }
    end
    function EVENT_MANAGER:UnregisterForUpdate(namespace) mock.updates[namespace] = nil end

    function mock:fire(event, ...)
        local args = { n = select("#", ...), ... }
        for _, handler in pairs(self.events[event] or {}) do
            local accepted = true
            for index = 1, #handler.filters, 2 do
                accepted = accepted and matches(event, args, handler.filters[index], handler.filters[index + 1])
            end
            if accepted then handler.callback(event, unpack(args, 1, args.n)) end
        end
    end

    function mock:flush(elapsed)
        if elapsed then self:advance(elapsed) end
        for _ = 1, 8 do
            local ready = {}
            for name, timer in pairs(self.updates) do
                if timer.due <= self.time then ready[name] = timer end
            end
            if next(ready) == nil then return end
            for name, timer in pairs(ready) do
                if self.updates[name] == timer then
                    timer.due = self.time + timer.delay
                    if timer.delay == 0 then self.redraws = self.redraws + 1 end
                    timer.callback()
                    assert(timer.delay > 0 or self.updates[name] ~= timer, "Unexpected repeating zero-delay timer")
                end
            end
        end
        error("Update queue did not drain")
    end

    function mock:power(power, value, maximum, effectiveMaximum)
        effectiveMaximum = effectiveMaximum or maximum
        self.powers[power] = { value, maximum, effectiveMaximum }
        self:fire(EVENT_POWER_UPDATE, "player", 0, power, value, maximum, effectiveMaximum)
    end
    function mock:target(value, maximum, effectiveMaximum)
        self.targetPower = value and { value, maximum, effectiveMaximum or maximum } or nil
        self:fire(EVENT_RETICLE_TARGET_CHANGED)
    end
    function mock:targetHealth(value, maximum, effectiveMaximum)
        assert(self.targetPower)
        effectiveMaximum = effectiveMaximum or maximum
        self.targetPower = { value, maximum, effectiveMaximum }
        self:fire(EVENT_POWER_UPDATE, "reticleover", 0, COMBAT_MECHANIC_FLAGS_HEALTH, value, maximum, effectiveMaximum)
    end
    function mock:damage(result, amount, source, target, isError)
        self:fire(EVENT_COMBAT_EVENT, result, isError or false, "Damage", 0, 0,
            "Attacker", source or COMBAT_UNIT_TYPE_OTHER, "Target", target or COMBAT_UNIT_TYPE_PLAYER, amount)
    end
    function mock:dodge(source)
        self:fire(EVENT_COMBAT_EVENT, 0, false, "Roll Dodge", 0, 0, "Player", source or COMBAT_UNIT_TYPE_PLAYER,
            "Player", COMBAT_UNIT_TYPE_PLAYER, 0, COMBAT_MECHANIC_FLAGS_STAMINA, 0, false, 1, 1, 28549, 0)
    end

    function GetFrameTimeMilliseconds() return mock.time end
    function GetUnitLevel(unit)
        if unit == "reticleover" then return mock.targetLevel or 0 end
        assert(unit == "player")
        mock.progressionReads = mock.progressionReads + 1
        return mock.progression.level
    end
    function GetUnitName(unit)
        if unit == "reticleover" then return mock.targetName or "Test Target" end
        assert(unit == "player")
        return mock.progression.name
    end
    function GetDisplayName() return "@test" end
    function GetCurrentCharacterId() return "12345" end
    function GetUnitClassId(unit)
        if unit == "reticleover" then return mock.targetClassId or 0 end
        assert(unit == "player")
        return mock.progression.classId
    end
    function ZO_GetClassIcon(classId)
        if classId == mock.progression.classId then return mock.progression.classIcon end
        assert(classId == mock.targetClassId)
        return mock.targetClassIcon
    end
    function GetUnitAlliance(unit)
        if unit == "reticleover" then return mock.targetAlliance or ALLIANCE_NONE end
        assert(unit == "player")
        return mock.progression.alliance or ALLIANCE_NONE
    end
    function ZO_GetAllianceSymbolIcon(alliance)
        assert(alliance ~= ALLIANCE_NONE)
        return "alliance-" .. alliance .. ".dds"
    end
    function ZO_GetKeyboardDungeonDifficultyIcon(difficulty)
        assert(difficulty == DUNGEON_DIFFICULTY_NORMAL)
        return "normal-dungeon-icon.dds"
    end
    function ZO_GetChampionPointsIconSmall() return mock.progression.championIcon end
    function zo_strformat(format, text)
        assert(format == SI_UNIT_NAME or format == SI_TOOLTIP_UNIT_CAPTION)
        return text
    end
    function zo_iconFormat(icon, width, height) return string.format("|t%d:%d:%s|t", width, height, icon) end
    function CanUnitGainChampionPoints(unit) assert(unit == "player"); return mock.progression.canGainChampion == true end
    function IsUnitChampion(unit)
        if unit == "reticleover" then return mock.targetChampion == true end
        assert(unit == "player")
        return mock.progression.champion == true
    end
    function GetUnitChampionPoints(unit)
        if unit == "reticleover" then return mock.targetPoints or 0 end
        assert(unit == "player")
        return mock.progression.points
    end
    function GetPlayerChampionPointsEarned() return mock.progression.points end
    function GetPlayerChampionXP() return mock.progression.cpXP end
    function GetNumChampionXPInChampionPoint(rank)
        assert(rank == mock.progression.points)
        return mock.progression.cpMaximum
    end
    function GetChampionPointsPlayerProgressionCap() return 160 end -- Gear progression, not earned Champion Points.
    function GetChampionPointPoolForRank(rank)
        mock.progression.iconRank = rank
        local disciplines = { CHAMPION_DISCIPLINE_TYPE_CONDITIONING, CHAMPION_DISCIPLINE_TYPE_WORLD,
            CHAMPION_DISCIPLINE_TYPE_COMBAT }
        return disciplines[rank % #disciplines + 1]
    end
    function GetUnitXP(unit) assert(unit == "player"); return mock.progression.xp end
    function GetNumExperiencePointsInLevel(level)
        assert(level == mock.progression.level)
        return mock.progression.xpMaximum
    end
    function CreateSimpleAnimation(kind, widget)
        assert(kind == ANIMATION_ALPHA)
        local animation = {}
        function animation:SetDuration(duration) self.duration = duration end
        function animation:SetAlphaValues(from, to) self.from, self.to = from, to end
        local timeline = { widget = widget, animation = animation, plays = 0 }
        function timeline:SetPlaybackType(playback, loops)
            assert(playback == ANIMATION_PLAYBACK_ONE_SHOT and loops == 0)
        end
        function timeline:SetHandler(event, handler)
            assert(event == "OnStop")
            self.onStop = handler
        end
        function timeline:PlayFromStart()
            assert(not self.startedAt, "Stop the previous fade before restarting")
            self.startedAt = mock.time
            self.widget.alpha = self.animation.from
            self.plays = self.plays + 1
        end
        function timeline:Stop()
            if not self.startedAt then return end
            self.startedAt = nil
            self.onStop(self)
        end
        table.insert(mock.timelines, timeline)
        return animation, timeline
    end
    function mock:advance(milliseconds)
        self.time = self.time + milliseconds
        for _, timeline in ipairs(self.timelines) do
            if timeline.startedAt then
                local animation = timeline.animation
                local progress = math.min(1, (self.time - timeline.startedAt) / animation.duration)
                timeline.widget.alpha = animation.from + (animation.to - animation.from) * progress
                if progress == 1 then timeline:Stop() end
            end
        end
    end
    function mock:visual(event, kind, total, sequence, eventValue, oldEventValue)
        local health = COMBAT_MECHANIC_FLAGS_HEALTH
        local snapshot = self.visuals[kind]
        if not snapshot or sequence > snapshot[3] then
            self.visuals[kind] = { total, total, sequence }
        end
        if event == EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED then
            self:fire(event, "player", kind, STAT_MITIGATION, ATTRIBUTE_HEALTH, health,
                oldEventValue or 0, eventValue or total, 0, 0, sequence)
        else
            self:fire(event, "player", kind, STAT_MITIGATION, ATTRIBUTE_HEALTH, health,
                eventValue or total, 0, sequence)
        end
    end
    function mock:effect(change, slot, id)
        self:fire(EVENT_EFFECT_CHANGED, change, slot, "Effect", "player", 0, 0, 0, "", "",
            BUFF_EFFECT_TYPE_DEBUFF, 0, 0, "Player", 1, id, 0)
    end

    function GetUnitPower(unit, power)
        if unit == "reticleover" then
            assert(power == COMBAT_MECHANIC_FLAGS_HEALTH and mock.targetPower)
            return unpack(mock.targetPower)
        end
        assert(unit == "player")
        return unpack(mock.powers[power])
    end
    function DoesUnitExist(unit) assert(unit == "reticleover"); return mock.targetPower ~= nil end
    function GetUnitReaction(unit)
        assert(unit == "reticleover" and mock.targetPower)
        return mock.targetReaction or UNIT_REACTION_NEUTRAL
    end
    function IsUnitPlayer(unit) assert(unit == "reticleover"); return mock.targetPlayer == true end
    function ZO_GetPrimaryPlayerNameFromUnitTag(unit) assert(unit == "reticleover"); return mock.targetPrimaryName end
    function GetUnitTargetMarkerType(unit) assert(unit == "reticleover"); return mock.targetMarker or TARGET_MARKER_TYPE_NONE end
    function ZO_GetPlatformTargetMarkerIcon(marker) return "marker-" .. marker .. ".dds" end
    function GetUnitDifficulty(unit) assert(unit == "reticleover"); return mock.targetDifficulty or MONSTER_DIFFICULTY_EASY end
    function IsUnitAttackable(unit) assert(unit == "reticleover"); return mock.targetAttackable == true end
    function GetUnitCaption(unit) assert(unit == "reticleover"); return mock.targetCaption end
    function IsPlayerActivated() return mock.activated == true end
    function IsMounted() return mock.mounted == true end
    function IsInGamepadPreferredMode() return mock.gamepad == true end
    function IsUnitInCombat(unit) assert(unit == "player"); return mock.combat == true end
    function IsUnitGrouped(unit) assert(unit == "player"); return mock.grouped == true end
    function GetUnitAttributeVisualizerEffectInfo(unit, kind, stat, attribute, power)
        assert(unit == "player" and stat == STAT_MITIGATION and attribute == ATTRIBUTE_HEALTH)
        assert(power == COMBAT_MECHANIC_FLAGS_HEALTH)
        mock.visualReads[kind] = (mock.visualReads[kind] or 0) + 1
        return unpack(mock.visuals[kind] or {})
    end
    function GetNumBuffs(unit) assert(unit == "player"); return #mock.buffs end
    function GetUnitBuffInfo(unit, index)
        assert(unit == "player")
        local buff = mock.buffs[index]
        return "Effect", 0, 0, buff.slot, 0, "", "", buff.kind or BUFF_EFFECT_TYPE_DEBUFF, 0, 0, buff.id
    end
    function GetAbilityBuffType(ability, unit) assert(unit == "player"); return mock.buffTypes[ability] end
    function GetAbilityCost(ability, power, rank, unit)
        assert(ability == 28549 and power == COMBAT_MECHANIC_FLAGS_STAMINA and rank == nil and unit == "player")
        mock.dodgeCostReads = mock.dodgeCostReads + 1
        return mock.dodgeCost
    end
    function ZO_CommaDelimitNumber(value) return tostring(value) end
    function ZO_AbbreviateAndLocalizeNumber(value, precision, lowercase)
        assert(precision == NUMBER_ABBREVIATION_PRECISION_TENTHS and lowercase)
        return value >= 1000 and string.format("%.1fK", value / 1000) or value
    end
    function ZO_PreHookHandler(bar, event, callback)
        assert(not bar[event], "Duplicate hook")
        bar[event] = callback
    end
    function ReloadUI() mock.reloads = (mock.reloads or 0) + 1 end

    GuiRoot = control()
    ZO_Anchor = {}
    function ZO_Anchor:New(point, relativeTo, relativePoint, x, y)
        local anchor = { x = x, y = y }
        function anchor:Set(widget)
            widget:ClearAnchors()
            widget:SetAnchor(point, relativeTo, relativePoint, self.x, self.y)
        end
        function anchor:SetOffsets(offsetX, offsetY) self.x, self.y = offsetX, offsetY end
        return anchor
    end
    for _, name in ipairs({ "Health", "Magicka", "Stamina", "MountStamina", "SiegeHealth", "Werewolf" }) do
        _G["ZO_PlayerAttribute" .. name] = control()
    end
    mock.stockTarget = { hiddenReasons = {}, writes = 0 }
    function mock.stockTarget:SetHiddenForReason(reason, hidden)
        self.writes = self.writes + 1
        self.hiddenReasons[reason] = hidden or nil
    end
    UNIT_FRAMES = {}
    function UNIT_FRAMES:GetFrame(unit)
        assert(unit == "reticleover")
        return mock.stockTarget
    end
    WINDOW_MANAGER = {}
    function WINDOW_MANAGER:CreateTopLevelWindow(name)
        assert(mock.windows[name] == nil)
        local window = control()
        window.name = name
        mock.windows[name] = window
        return window
    end
    function WINDOW_MANAGER:CreateControl(name, parent, kind)
        assert(kind == CT_TEXTURE or kind == CT_LABEL or kind == CT_CONTROL or kind == CT_BACKDROP)
        local widget = control()
        widget.name = name
        widget.kind = kind
        table.insert(parent.children, widget)
        return widget
    end
    ZO_SimpleSceneFragment = {}
    function ZO_SimpleSceneFragment:New(window)
        local fragment = { window = window, scenes = {} }
        function fragment:SetConditional(conditional) self.conditional = conditional end
        function fragment:Refresh()
            local shown = false
            for _, scene in ipairs(self.scenes) do
                shown = shown or scene.state == SCENE_SHOWING or scene.state == SCENE_SHOWN
            end
            self.window:SetHidden(not (shown and self.conditional()))
        end
        return fragment
    end
    local function newScene()
        local scene = { fragments = {}, callbacks = {}, state = SCENE_HIDDEN }
        function scene:AddFragment(fragment)
            table.insert(self.fragments, fragment)
            table.insert(fragment.scenes, self)
            fragment:Refresh()
        end
        function scene:RegisterCallback(event, callback) self.callbacks[event] = callback end
        function scene:changeState(state)
            local oldState = self.state
            self.state = state
            for _, fragment in ipairs(self.fragments) do fragment:Refresh() end
            if self.callbacks.StateChange then self.callbacks.StateChange(oldState, state) end
        end
        return scene
    end
    HUD_SCENE, HUD_UI_SCENE, HUD_EDITOR_SCENE_KEYBOARD = newScene(), newScene(), newScene()
    HUD_EDITOR_KEYBOARD = { RefreshAllElements = function() mock.editorRefreshes = mock.editorRefreshes + 1 end }

    local function registerHudElement(mode, window, title, config)
        local reference = window.hudElementRef
        assert(reference.anchor[2] == window and reference.width == window.width and reference.height == window.height)
        local default = window.anchor
        assert(default[2] == GuiRoot and default[1] == default[3])
        local positions = mock.savedHud[mode]
        local element = { window = window, title = title }
        function element:IsValid() return config.isValid(self) end
        function element:IsUsingDefaultAnchor() return positions[window.name] == nil end
        function element:RevertOffsetModifications()
            assert(mock.hudProfileReady)
            local position = positions[window.name]
            if position then
                window:SetAnchor(default[1], GuiRoot, default[3], position.x, position.y)
            else
                config.defaultAnchor:Set(window)
            end
        end
        function element:move(x, y)
            positions[window.name] = { x = x, y = y }
            self:RevertOffsetModifications()
        end
        mock.hudElements[mode][window.name] = element
        return element
    end
    HUD_MANAGER = { callbacks = {} }
    function HUD_MANAGER:RegisterKeyboardElement(window, title, config)
        return registerHudElement("keyboard", window, title, config)
    end
    function HUD_MANAGER:RegisterGamepadElement(window, title, config)
        return registerHudElement("gamepad", window, title, config)
    end
    function HUD_MANAGER:RebuildAllElements() mock.editorRebuilds = (mock.editorRebuilds or 0) + 1 end
    function HUD_MANAGER:GetSavedProfile(index)
        assert(index == 1)
        return mock.hudProfileReady and mock.savedHud or nil
    end
    function HUD_MANAGER:RegisterCallback(event, callback)
        self.callbacks[event] = self.callbacks[event] or {}
        table.insert(self.callbacks[event], callback)
    end
    function mock:loadHudProfile()
        self.hudProfileReady = true
        for _, callback in ipairs(HUD_MANAGER.callbacks.SavedVarsReady or {}) do callback() end
    end
    ZO_SavedVars = {}
    function ZO_SavedVars:NewAccountWide(name, version, namespace, defaults)
        assert(name == "LFPlayerFramesSavedVariables" and version == 1 and namespace == "Settings")
        mock.settings = copySavedVariables(savedSettings, copySavedVariables(defaults, {}))
        return setmetatable({}, { __index = mock.settings, __newindex = mock.settings })
    end
    function ZO_SavedVars:NewCharacterIdSettings(name, version, namespace)
        assert(name == "LFPlayerFramesSavedVariables" and version == 1 and namespace == "Character")
        return setmetatable({}, { __index = mock.character, __newindex = mock.character })
    end
    LibAddonMenu2 = {}
    function LibAddonMenu2:RegisterAddonPanel(panel, data) mock.panel = { id = panel, data = data } end
    local function refreshDisabledOptions()
        mock.panel.disabledOptions = {}
        for _, option in ipairs(mock.options) do
            if option.disabled then mock.panel.disabledOptions[option.name] = option.disabled() end
        end
    end
    function LibAddonMenu2:RegisterOptionControls(panel, options)
        assert(panel == mock.panel.id)
        mock.options = options
        refreshDisabledOptions()
    end
    function mock:selectMenuOption(name, value)
        assert(not self.panel.disabledOptions[name], "Menu option is disabled: " .. name)
        for _, option in ipairs(self.options) do
            if option.name == name then
                option.setFunc(value)
                if self.panel.data.registerForRefresh then refreshDisabledOptions() end
                return
            end
        end
        error("Missing menu option " .. name)
    end
    function mock:clickMenuButton(name)
        assert(not self.panel.disabledOptions[name], "Menu button is disabled: " .. name)
        for _, option in ipairs(self.options) do
            if option.name == name then
                assert(option.type == "button")
                if option.isDangerous then
                    assert(option.warning and option.warning ~= "")
                    self.menuConfirmation = option
                else
                    option.func()
                    if self.panel.data.registerForRefresh then refreshDisabledOptions() end
                end
                return
            end
        end
        error("Missing menu button " .. name)
    end
    function mock:answerMenuConfirmation(confirmed)
        local option = assert(self.menuConfirmation)
        self.menuConfirmation = nil
        if confirmed then
            option.func()
            if self.panel.data.registerForRefresh then refreshDisabledOptions() end
        end
    end
    function mock:resetMenuDefaults()
        assert(self.panel.data.registerForDefaults)
        for _, option in ipairs(self.options) do
            if option.default ~= nil then option.setFunc(option.default) end
        end
        refreshDisabledOptions()
    end

    -- Use the manifest order instead of loading the Lua files independently.
    for line in io.lines("LFPlayerFrames.txt") do
        if line:match("%.lua$") then dofile(line) end
    end
    return mock
end

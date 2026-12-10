local beast = GeurtsESOBeast
local snapshot = {}
beast.snapshot = snapshot
local log = beast.log
local trace = log.For("BuildSnapshot", "Snapshot")
local ADDON_NAME = "GeurtsBuildSnapshot"
local PLAYER = "player"
local FIRST_SKILL_SLOT = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1
local ULTIMATE_SLOT = ACTION_BAR_ULTIMATE_SLOT_INDEX + 1

local EQUIPMENT_SLOTS = {
    head = EQUIP_SLOT_HEAD,
    shoulders = EQUIP_SLOT_SHOULDERS,
    chest = EQUIP_SLOT_CHEST,
    hands = EQUIP_SLOT_HAND,
    waist = EQUIP_SLOT_WAIST,
    legs = EQUIP_SLOT_LEGS,
    feet = EQUIP_SLOT_FEET,
    neck = EQUIP_SLOT_NECK,
    ring1 = EQUIP_SLOT_RING1,
    ring2 = EQUIP_SLOT_RING2,
    frontMainHand = EQUIP_SLOT_MAIN_HAND,
    frontOffHand = EQUIP_SLOT_OFF_HAND,
    frontPoison = EQUIP_SLOT_POISON,
    backMainHand = EQUIP_SLOT_BACKUP_MAIN,
    backOffHand = EQUIP_SLOT_BACKUP_OFF,
    backPoison = EQUIP_SLOT_BACKUP_POISON,
    costume = EQUIP_SLOT_COSTUME,
}

local WEAPON_PAIRS = {
    [ACTIVE_WEAPON_PAIR_MAIN] = "front",
    [ACTIVE_WEAPON_PAIR_BACKUP] = "back",
}

local playerActive = false
local jumpPending = false
local equipmentDirty = true
local equipmentOptions
local queuedCaptures
local skillsDirty = true
local keybindingsDirty = true
local saved
local guildChoices, guildValues = {"No preference"}, {0}
local GUILD_DROPDOWN = ADDON_NAME .. "ExportGuild"
local THEMED_GUILD_DROPDOWN = ADDON_NAME .. "ThemedExportGuild"
local defaults = {
    captureOnLogin = true,
    captureOnChange = true,
    captureGearChanges = true,
    captureEquippedItems = true,
    captureActionBars = true,
    captureWeaponSwaps = true,
    captureSkillChanges = true,
    captureBindingChanges = true,
    captureDelayMs = 150,
    deferCaptureInCombat = false,
    reloadAfterBuildCommand = true,
    includeSkillMenu = true,
    includeKeybindings = true,
    includeItemLinks = false,
    includeWeaponPoisons = true,
    includeCostumeSlot = true,
    preferredGuildId = 0,
    includeGuildCharacters = true,
    includeGuildClasses = true,
    includeGuildProgress = true,
    reloadAfterGuildExport = false,
}
local setupTriggers = { captureEquippedItems = true, captureActionBars = true, captureWeaponSwaps = true }

local function CleanName(name)
    if name and name ~= "" then
        return zo_strformat("<<1>>", name)
    end
end

local function ReadCraftedAbility(id, slotName)
    local abilityId = GetAbilityIdForCraftedAbilityId(id)
    local name = CleanName(GetCraftedAbilityDisplayName(id)) or slotName
    if not name and abilityId > 0 then
        name = CleanName(GetAbilityName(abilityId, PLAYER))
    end

    local scripts = {}
    local scriptIds = { GetCraftedAbilityActiveScriptIds(id) }
    for index = 1, 3 do
        local scriptId = scriptIds[index]
        if scriptId and scriptId > 0 then
            scripts[index] = {
                id = scriptId,
                name = CleanName(GetCraftedAbilityScriptDisplayName(scriptId)),
            }
        end
    end

    return {
        name = name or "Unknown scribed ability",
        craftedAbilityId = id,
        abilityId = abilityId,
        scripts = scripts,
    }
end

local function ReadAction(slot, category)
    local actionType = GetSlotType(slot, category)
    if actionType == ACTION_TYPE_NOTHING then
        return { empty = true }
    end

    local id = GetSlotBoundId(slot, category)
    local slotName = CleanName(GetSlotName(slot, category))
    if actionType == ACTION_TYPE_CRAFTED_ABILITY and id > 0 then
        return ReadCraftedAbility(id, slotName)
    end

    if actionType == ACTION_TYPE_ABILITY and id > 0 then
        return {
            name = slotName or CleanName(GetAbilityName(id, PLAYER)) or "Unknown ability",
            abilityId = id,
        }
    end

    return { name = slotName or "Unknown action", actionType = actionType, actionId = id }
end

local function ReadBar(category)
    local bar = { skills = {} }
    for slot = FIRST_SKILL_SLOT, ULTIMATE_SLOT - 1 do
        bar.skills[slot - FIRST_SKILL_SLOT + 1] = ReadAction(slot, category)
    end
    bar.ultimate = ReadAction(ULTIMATE_SLOT, category)
    return bar
end

local function ReadEquipment(options)
    local equipment = {}
    for label, slot in pairs(EQUIPMENT_SLOTS) do
        local excluded = (label == "frontPoison" or label == "backPoison") and not options.includeWeaponPoisons
            or label == "costume" and not options.includeCostumeSlot
        local link = not excluded and GetItemLink(BAG_WORN, slot, LINK_STYLE_DEFAULT)
        if link and link ~= "" then
            local hasSet, setName = GetItemLinkSetInfo(link, false)
            local trait = GetItemLinkTraitInfo(link)
            equipment[label] = {
                name = CleanName(GetItemLinkName(link)) or "Unknown item",
                set = hasSet and CleanName(setName) or nil,
                trait = trait ~= ITEM_TRAIT_TYPE_NONE and CleanName(GetString("SI_ITEMTRAITTYPE", trait)) or nil,
                level = GetItemLinkRequiredLevel(link),
                championPoints = GetItemLinkRequiredChampionPoints(link),
                itemId = GetItemLinkItemId(link),
                link = options.includeItemLinks and link or nil,
            }
        end
    end
    return equipment
end

local function ReadMenuSkill(skillData)
    local learned = skillData:IsPurchased()
    local kind = skillData:IsUltimate() and "ultimate" or "active"
    local skill

    if skillData:IsCraftedAbility() then
        local id = skillData:GetCraftedAbilityId()
        skill = ReadCraftedAbility(id)
        skill.unlocked = IsCraftedAbilityUnlocked(id)
        skill.scribed = IsCraftedAbilityScribed(id)
    elseif skillData:IsPassive() then
        kind = "passive"
        -- ESO uses rank 1 for the preview of an unlearned passive.
        local rank = learned and skillData:GetCurrentRank() or 0
        local progression = skillData:GetRankData(math.max(1, rank))
        skill = {
            name = progression and CleanName(progression:GetName()),
            abilityId = progression and progression:GetAbilityId(),
            rank = rank,
            maxRank = skillData:GetNumRanks(),
        }
    else
        local base = skillData:GetMorphData(MORPH_SLOT_BASE)
        local progression = learned and skillData:GetCurrentProgressionData() or base
        local morphSlot = learned and skillData:GetCurrentMorphSlot()
        skill = {
            name = progression and CleanName(progression:GetName()),
            abilityId = progression and progression:GetAbilityId(),
            baseName = base and CleanName(base:GetName()),
            morphSlot = morphSlot and morphSlot ~= MORPH_SLOT_BASE and morphSlot or nil,
            rank = learned and progression and progression:GetCurrentRank() or 0,
        }
    end

    skill.name = skill.name or "Unknown skill"
    skill.kind = kind
    skill.learned = learned
    skill.index = skillData:GetSkillIndex()
    skill.pointsAllocated = skillData:GetNumPointsAllocated()
    skill.requiredLineRank = skillData:GetLineRankNeededToPurchase()
    skill.requiredCharacterLevel = skillData:GetCharacterLevelNeededToPurchase()
    return skill
end

local function ReadSkillMenu(capturedAt)
    local manager = SKILLS_DATA_MANAGER
    if not manager or not manager:IsDataReady() then
        return nil
    end

    local menu = {
        capturedAtUnix = capturedAt,
        availableSkillPoints = GetAvailableSkillPoints(),
        categories = {},
    }

    -- Match the Skills screen's line and ability visibility.
    for _, categoryData in manager:SkillTypeIterator() do
        local lines = {}
        for _, lineData in categoryData:SkillLineIterator() do
            local available = lineData:IsAvailable()
            local advised = lineData:IsAdvised()
            if available or advised then
                local line = {
                    id = lineData:GetId(),
                    name = CleanName(lineData:GetName()),
                    rank = lineData:GetCurrentRank(),
                    discovered = lineData:IsDiscovered(),
                    active = lineData:IsActive(),
                    available = available,
                    advised = advised,
                    classMastery = lineData:IsClassMastery(),
                    abilities = {},
                }
                for _, skillData in lineData:SkillIterator() do
                    if not skillData:IsHidden() then
                        table.insert(line.abilities, ReadMenuSkill(skillData))
                    end
                end
                table.insert(lines, line)
            end
        end
        if #lines > 0 then
            table.insert(menu.categories, {
                id = categoryData:GetSkillType(),
                name = CleanName(categoryData:GetName()),
                lines = lines,
            })
        end
    end
    return menu
end

local function ReadBindingInput(keyId)
    local device = "unknown"
    if IsKeyCodeMouseKey(keyId) then
        device = "mouse"
    elseif IsKeyCodeGamepadKey(keyId) then
        device = "gamepad"
    elseif IsKeyCodeKeyboardKey(keyId) then
        device = "keyboard"
    end
    return {
        id = keyId,
        name = CleanName(GetKeyName(keyId)) or CleanName(GetKeyNarrationText(keyId)) or tostring(keyId),
        device = device,
    }
end

local function ReadBindingSlots(layerIndex, categoryIndex, actionIndex, maxSlots)
    local slots = {}
    for slot = 1, maxSlots do
        local keyId, mod1, mod2, mod3, mod4 = GetActionBindingInfo(layerIndex, categoryIndex, actionIndex, slot)
        if keyId and keyId ~= KEY_INVALID then
            local key = ReadBindingInput(keyId)
            local modifierIds = { mod1, mod2, mod3, mod4 }
            local modifiers = {}
            local names = {}
            for index = 1, 4 do
                local modifierId = modifierIds[index]
                if modifierId and modifierId ~= KEY_INVALID then
                    local modifier = ReadBindingInput(modifierId)
                    modifiers[index] = modifier
                    table.insert(names, modifier.name)
                end
            end
            table.insert(names, key.name)
            slots[slot] = {
                key = key,
                modifiers = modifiers,
                chord = table.concat(names, " + "),
            }
        end
    end
    return slots
end

local function ReadKeybindings(capturedAt)
    local layers = {}
    local maxSlots = GetMaxBindingsPerAction()
    for layerIndex = 1, GetNumActionLayers() do
        local layerName, categoryCount = GetActionLayerInfo(layerIndex)
        local categories = {}
        for categoryIndex = 1, categoryCount do
            local categoryName, actionCount = GetActionLayerCategoryInfo(layerIndex, categoryIndex)
            local actions = {}
            for actionIndex = 1, actionCount do
                local actionId, rebindable, hidden = GetActionInfo(layerIndex, categoryIndex, actionIndex)
                if actionId and rebindable and not hidden then
                    -- The Controls menu shows actions with a localized binding label.
                    local labelId = _G["SI_BINDING_NAME_" .. actionId]
                    local name = labelId and CleanName(GetString(labelId))
                    if name then
                        table.insert(actions, {
                            id = actionId,
                            name = name,
                            index = actionIndex,
                            slots = ReadBindingSlots(layerIndex, categoryIndex, actionIndex, maxSlots),
                        })
                    end
                end
            end
            if #actions > 0 then
                table.insert(categories, { index = categoryIndex, name = categoryName, actions = actions })
            end
        end
        if #categories > 0 then
            table.insert(layers, { index = layerIndex, name = layerName, categories = categories })
        end
    end

    if #layers > 0 then
        return {
            capturedAtUnix = capturedAt,
            keyboardLayout = GetKeyboardLayout(),
            maxSlots = maxSlots,
            layers = layers,
        }
    end
end

local function CanReadCharacter()
    return playerActive and not jumpPending and IsPlayerActivated() and not SCENE_MANAGER.isLoadingScreenShown
end

local function CaptureBuild(forceRefresh)
    if not CanReadCharacter() then return false end
    local characterId = GetCurrentCharacterId()
    local characterName = CleanName(GetUnitName(PLAYER))
    local world = GetWorldName()
    local level = GetUnitLevel(PLAYER)
    if not characterName or not characterId or characterId == "" or not world or world == ""
        or not level or level < 1 then
        return false, "character data"
    end

    local capturedAt = GetTimeStamp()
    trace.Sample("capture", "forced", forceRefresh == true, "skill-tree-dirty", skillsDirty, "bindings-dirty", keybindingsDirty)
    local previous = saved.characters[characterId]
    local options = saved.options
    local skillMenu, keybindings
    local skillsUnavailable, keybindingsUnavailable = false, false
    if options.includeSkillMenu then
        skillMenu = previous and previous.skillMenu
        -- Rebuild the skill tree after skill changes or an explicit capture.
        if forceRefresh or skillsDirty or not skillMenu then
            local refreshedMenu = ReadSkillMenu(capturedAt)
            skillsUnavailable = refreshedMenu == nil
            skillMenu = refreshedMenu or skillMenu
        end
    end

    if options.includeKeybindings then
        keybindings = previous and previous.keybindings
        if forceRefresh or keybindingsDirty or not keybindings then
            local refreshedBindings = ReadKeybindings(capturedAt)
            keybindingsUnavailable = refreshedBindings == nil
            keybindings = refreshedBindings or keybindings
        end
    end

    if forceRefresh and (skillsUnavailable or keybindingsUnavailable) then
        skillsDirty = skillsDirty or skillsUnavailable
        keybindingsDirty = keybindingsDirty or keybindingsUnavailable
        if skillsUnavailable and keybindingsUnavailable then return false, "skill and keybinding data" end
        return false, skillsUnavailable and "skill data" or "keybinding data"
    end

    local equipment = previous and previous.equipment
    local equipmentKey = tostring(options.includeItemLinks) .. ":" .. tostring(options.includeWeaponPoisons)
        .. ":" .. tostring(options.includeCostumeSlot)
    if forceRefresh or equipmentDirty or not equipment or equipmentOptions ~= equipmentKey then
        equipment = ReadEquipment(options)
        equipmentOptions, equipmentDirty = equipmentKey, false
    end

    saved.characters[characterId] = {
        characterName = characterName,
        characterId = characterId,
        server = world,
        capturedAtUnix = capturedAt,
        level = level,
        class = CleanName(GetUnitClass(PLAYER)),
        race = CleanName(GetUnitRace(PLAYER)),
        championPoints = GetUnitChampionPoints(PLAYER),
        activeWeaponBar = WEAPON_PAIRS[GetActiveWeaponPairInfo()],
        attributes = {
            health = GetAttributeSpentPoints(ATTRIBUTE_HEALTH),
            magicka = GetAttributeSpentPoints(ATTRIBUTE_MAGICKA),
            stamina = GetAttributeSpentPoints(ATTRIBUTE_STAMINA),
            unspent = GetAttributeUnspentPoints(),
        },
        stats = {
            maxHealth = GetPlayerStat(STAT_HEALTH_MAX),
            maxMagicka = GetPlayerStat(STAT_MAGICKA_MAX),
            maxStamina = GetPlayerStat(STAT_STAMINA_MAX),
            magickaRecovery = GetPlayerStat(STAT_MAGICKA_REGEN_COMBAT),
            staminaRecovery = GetPlayerStat(STAT_STAMINA_REGEN_COMBAT),
            physicalResistance = GetPlayerStat(STAT_PHYSICAL_RESIST),
            spellResistance = GetPlayerStat(STAT_SPELL_RESIST),
            weaponDamage = GetPlayerStat(STAT_POWER),
            spellDamage = GetPlayerStat(STAT_SPELL_POWER),
        },
        bars = {
            front = ReadBar(HOTBAR_CATEGORY_PRIMARY),
            back = ReadBar(HOTBAR_CATEGORY_BACKUP),
        },
        equipment = equipment,
        skillMenu = skillMenu,
        skillMenuUnavailable = skillsUnavailable or nil,
        keybindings = keybindings,
        keybindingsUnavailable = keybindingsUnavailable or nil,
    }
    skillsDirty = not options.includeSkillMenu or skillsUnavailable
    keybindingsDirty = not options.includeKeybindings or keybindingsUnavailable
    return true
end

local function TriggerEnabled(trigger)
    local options = saved.options
    if trigger == "captureOnLogin" then return options.captureOnLogin end
    return options.captureOnChange and options[trigger] and (not setupTriggers[trigger] or options.captureGearChanges)
end

local function CancelCaptureTimer(batch)
    if not batch.timer then return end
    zo_removeCallLater(batch.timer)
    batch.timer = nil
end

local function CancelQueuedCapture(event)
    if not queuedCaptures then return end
    CancelCaptureTimer(queuedCaptures)
    queuedCaptures = nil
    if event then trace.Event("capture-cancelled", "event", event) end
end

local function DelayCapture(batch, callback, delayMs)
    if batch.timer then return end
    batch.timer = zo_callLater(function()
        batch.timer = nil
        callback(batch)
    end, delayMs or saved.options.captureDelayMs)
end

local function FlushCapture(batch)
    if queuedCaptures ~= batch or not playerActive then return end
    if not CanReadCharacter() then
        DelayCapture(batch, FlushCapture)
        return
    end
    CancelCaptureTimer(batch)
    for trigger in pairs(batch.reasons) do
        if TriggerEnabled(trigger) then
            if saved.options.deferCaptureInCombat and IsUnitInCombat(PLAYER) then
                batch.waitingForCombat = true
                return
            end
            batch.waitingForCombat = nil
            local captured, unavailable = CaptureBuild()
            if queuedCaptures ~= batch then return end
            if captured then
                if batch.retryUntil then trace.Event("capture-retry-succeeded", "trigger", trigger) end
            else
                local now = GetFrameTimeMilliseconds()
                if not batch.retryUntil then
                    batch.retryUntil = now + 5000
                    trace.Event("capture-retry-queued", "trigger", trigger, "unavailable", unavailable)
                end
                if now < batch.retryUntil then
                    DelayCapture(batch, FlushCapture, 250)
                    return
                end
                trace.Event("capture-retry-expired", "trigger", trigger, "unavailable", unavailable)
            end
            CancelQueuedCapture()
            return
        end
    end
    CancelQueuedCapture()
end

local function QueueCapture(trigger, immediately)
    if not playerActive or not TriggerEnabled(trigger) then return end
    queuedCaptures = queuedCaptures or {reasons = {}}
    local batch = queuedCaptures
    batch.reasons[trigger] = true
    if immediately then
        FlushCapture(batch)
    elseif not batch.waitingForCombat then
        DelayCapture(batch, FlushCapture)
    end
end

local function PreferredGuildSlot()
    local wanted = saved.options.preferredGuildId
    if wanted and wanted ~= 0 then
        for slot = 1, GetNumGuilds() do
            if GetGuildId(slot) == wanted then return slot end
        end
    end
end

local function UpdateGuildChoices()
    for index = #guildValues, 2, -1 do
        guildChoices[index], guildValues[index] = nil, nil
    end
    for slot = 1, GetNumGuilds() do
        local id = GetGuildId(slot)
        if id and id > 0 then
            local name = GetGuildName(id)
            guildChoices[#guildChoices + 1] = name and name ~= "" and name or string.format("Guild %d", slot)
            guildValues[#guildValues + 1] = id
        end
    end
    local selected = saved.options.preferredGuildId
    if selected ~= 0 and not PreferredGuildSlot() then
        guildChoices[#guildChoices + 1] = "Previously selected guild (unavailable)"
        guildValues[#guildValues + 1] = selected
    end
    for _, reference in ipairs({GUILD_DROPDOWN, THEMED_GUILD_DROPDOWN}) do
        local control = _G[reference]
        if control then
            control:UpdateChoices(guildChoices, guildValues)
            control:UpdateValue()
        end
    end
end

local function ExportGuildRoster(guildSlotText)
    trace.Event("guild-export-requested")
    if not CanReadCharacter() then
        d("Geurts Build Snapshot: wait until your character has finished loading.")
        return
    end

    local guildCount = GetNumGuilds()
    if guildCount == 0 then
        d("Geurts Build Snapshot: no guilds are available to export.")
        return
    end

    local guildSlot = tonumber(guildSlotText)
    if not guildSlotText or guildSlotText:match("^%s*$") then
        guildSlot = PreferredGuildSlot()
        if not guildSlot and saved.options.preferredGuildId == 0 and guildCount == 1 then
            guildSlot = 1
        end
    end
    if not guildSlot or guildSlot % 1 ~= 0 or guildSlot < 1 or guildSlot > guildCount then
        d("Geurts Build Snapshot: choose a preferred guild in Settings or run /geurtsguild with a guild number:")
        for slot = 1, guildCount do
            d(string.format("%d. %s", slot, GetGuildName(GetGuildId(slot))))
        end
        return
    end

    local guildId = GetGuildId(guildSlot)
    local guildName = GetGuildName(guildId)
    local memberCount = GetNumGuildMembers(guildId)
    local expectedCount = GetGuildInfo(guildId)
    if not guildName or guildName == "" or memberCount == 0 or not expectedCount or memberCount < expectedCount then
        d("Geurts Build Snapshot: the guild roster is still loading. Open it in ESO and try again.")
        return
    end

    local members = {}
    local characterCount = 0
    for memberIndex = 1, memberCount do
        local accountName = GetGuildMemberInfo(guildId, memberIndex)
        if not accountName or accountName == "" then
            d("Geurts Build Snapshot: the guild roster is still loading. Open it in ESO and try again.")
            return
        end

        local member = { accountName = accountName }
        if saved.options.includeGuildCharacters then
            local hasCharacter, rawName, _, classId, _, level, championPoints =
                GetGuildMemberCharacterInfo(guildId, memberIndex)
            if hasCharacter then
                member.characterName = CleanName(rawName)
                if saved.options.includeGuildClasses and classId > 0 then
                    member.classId = classId
                    member.class = CleanName(GetClassName(GetGenderFromNameDescriptor(rawName), classId))
                end
                if saved.options.includeGuildProgress and level > 0 then
                    member.level = level
                    member.championPoints = championPoints
                end
                if member.characterName then
                    characterCount = characterCount + 1
                end
            end
        end
        members[memberIndex] = member
    end

    trace.Event("guild-export-complete", "members", memberCount, "characters", characterCount)
    saved.guildRoster = {
        guildId = guildId,
        guildName = guildName,
        world = GetWorldName(),
        capturedAt = GetTimeStamp(),
        members = members,
    }
    local status = string.format("Geurts Build Snapshot: captured %s (%d members, %d character names).",
        guildName, memberCount, characterCount)
    if saved.options.reloadAfterGuildExport then
        d(status)
        ReloadUI("ingame")
    else
        d(status .. " Use /reloadui or log out to save the export.")
    end
end

local function ManualCapture(reload)
    local captured, unavailable = CaptureBuild(true)
    if not captured then
        d("Geurts Build Snapshot: " .. (unavailable or "character data") .. " is not ready. Try again after loading finishes.")
        return
    end
    CancelQueuedCapture()
    if reload then
        ReloadUI("ingame")
    else
        d("Geurts Build Snapshot: build captured. ESO saves it when you reload or log out.")
    end
end

local function SetCaptureDelay(value)
    value = tonumber(value)
    if not value or value ~= value then value = defaults.captureDelayMs end
    saved.options.captureDelayMs = math.max(50, math.min(2000, math.floor(value / 50 + 0.5) * 50))
end

local function CaptureStatus()
    local character = CanReadCharacter() and saved.characters[GetCurrentCharacterId()]
    if not character then return "No build captured for this character yet." end
    local timestamp = character.capturedAtUnix
    if type(timestamp) ~= "number" then return "A saved build is available for this character." end
    local minutes = math.floor(math.max(0, GetTimeStamp() - timestamp) / 60)
    if minutes == 0 then return "Last capture less than a minute ago." end
    if minutes == 1 then return "Last capture 1 minute ago." end
    if minutes < 60 then return string.format("Last capture %d minutes ago.", minutes) end
    return string.format("Last capture on %s.", GetDateStringFromTimestamp(timestamp))
end

local function RegisterSettings()
    local function Checkbox(name, key, tooltip, disabled, onChanged)
        return {
            type = "checkbox", name = name, tooltip = tooltip, default = defaults[key], disabled = disabled,
            getFunc = function() return saved.options[key] end,
            setFunc = function(value)
                saved.options[key] = value
                if onChanged then onChanged(value) end
            end,
        }
    end
    local function ChangeCaptureIsOff() return not saved.options.captureOnChange end
    local function SetupCaptureIsOff() return ChangeCaptureIsOff() or not saved.options.captureGearChanges end
    local function NoGuildCharacters() return not saved.options.includeGuildCharacters end
    local controls = {
        { type = "description", text = CaptureStatus },
        Checkbox("Capture when entering the world", "captureOnLogin",
            "Update the snapshot on login and after loading into a new area."),
        Checkbox("Capture when the build changes", "captureOnChange",
            "Update the snapshot after equipment, skill, keybind or progression changes."),
        Checkbox("Defer automatic captures during combat", "deferCaptureInCombat",
            "Capture once combat ends. You can still capture manually during combat.", nil, function(enabled)
                if not enabled and queuedCaptures and queuedCaptures.waitingForCombat then FlushCapture(queuedCaptures) end
            end),
        { type = "button", name = "Capture current build", func = function() ManualCapture(false) end,
            disabled = function() return not playerActive end,
            tooltip = "ESO writes SavedVariables when you reload the UI or log out." },
        { type = "header", name = "Guild roster export" },
        { type = "dropdown", name = "Preferred guild", reference = GUILD_DROPDOWN,
            choices = guildChoices, choicesValues = guildValues, default = defaults.preferredGuildId,
            tooltip = "Used by the export button and by /geurtsguild when you omit a guild number.",
            getFunc = function() return saved.options.preferredGuildId end,
            setFunc = function(value) saved.options.preferredGuildId = value end },
        { type = "button", name = "Export guild roster", func = function() ExportGuildRoster() end,
            disabled = function() return not playerActive or GetNumGuilds() == 0 end,
            tooltip = "Choose a preferred guild or run /geurtsguild with a guild number to export a different guild." },
        Checkbox("Include character names in guild exports", "includeGuildCharacters",
            "Include character names and their enabled details alongside account names."),
        { type = "description", text = "ESO writes the roster to SavedVariables when you reload the UI or log out." },
        { type = "submenu", name = "Advanced", tooltip = "Choose what to capture, when to capture it, and what to include in roster exports.", controls = {
            { type = "header", name = "Snapshot contents" },
            Checkbox("Include the full skill tree", "includeSkillMenu",
                "Include skill lines, progression and unlocks in future snapshots. Your equipped ability bars are always captured."),
            Checkbox("Include keybindings", "includeKeybindings",
                "Include keyboard and gamepad bindings in future snapshots."),
            Checkbox("Include equipment item links", "includeItemLinks",
                "Store the ESO item links in addition to equipment names and traits."),
            Checkbox("Include weapon poisons", "includeWeaponPoisons",
                "Save the poisons equipped on your weapon bars in future build snapshots."),
            Checkbox("Include the costume slot", "includeCostumeSlot",
                "Include the equipped costume slot in future build snapshots."),
            { type = "header", name = "Automatic capture triggers" },
            Checkbox("Combat setup changes", "captureGearChanges",
                "Enable automatic captures from the equipment, ability bar, and weapon swap triggers below.", ChangeCaptureIsOff),
            Checkbox("Changes to worn equipment", "captureEquippedItems", "Queue a snapshot when worn equipment changes and combat setup capture is enabled.", SetupCaptureIsOff),
            Checkbox("Changes to slotted abilities", "captureActionBars", "Queue a snapshot when you change a slotted ability.", SetupCaptureIsOff),
            Checkbox("Weapon bar swaps", "captureWeaponSwaps", "Queue a snapshot when you swap the active weapon bar.", SetupCaptureIsOff),
            Checkbox("Skill and progression changes", "captureSkillChanges",
                "Capture when skills, attributes, character levels or Champion Points change.", ChangeCaptureIsOff),
            Checkbox("Keybinding changes", "captureBindingChanges",
                "Capture after an edit to your keybindings or a change to your input language.", ChangeCaptureIsOff),
            { type = "slider", name = "Delay after first build change (ms)", min = 50, max = 2000, step = 50,
                default = defaults.captureDelayMs, setFunc = SetCaptureDelay,
                getFunc = function() return saved.options.captureDelayMs end,
                disabled = ChangeCaptureIsOff,
                tooltip = "Group several rapid changes into one automatic capture." },
            { type = "header", name = "Manual capture and guild export" },
            Checkbox("Reload the UI after /geurtsbuild", "reloadAfterBuildCommand",
                "Write the snapshot to SavedVariables immediately when using the slash command."),
            Checkbox("Include guild member classes", "includeGuildClasses", "Include each member character's class when ESO reports it.", NoGuildCharacters),
            Checkbox("Include guild member levels and Champion Points", "includeGuildProgress", "Include reported character levels and Champion Points in the roster export.", NoGuildCharacters),
            Checkbox("Reload the UI after guild export", "reloadAfterGuildExport",
                "Write the guild roster to SavedVariables immediately after a successful export."),
        } },
    }
    beast.settingsMenu.Register(ADDON_NAME, controls)
    local function CopyForThemedSettings(source)
        local themed = {}
        for index, option in ipairs(source) do
            local copy = {}
            for key, value in pairs(option) do copy[key] = value end
            copy.reference = option.reference == GUILD_DROPDOWN and THEMED_GUILD_DROPDOWN or nil
            copy.refreshChoices = option.reference == GUILD_DROPDOWN or nil
            if option.controls then copy.controls = CopyForThemedSettings(option.controls) end
            themed[index] = copy
        end
        return themed
    end
    snapshot.settings = {
        GetControls = function() return CopyForThemedSettings(controls) end,
    }
    if LibAddonMenu2 then
        CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(panel)
            local control = _G[GUILD_DROPDOWN]
            if control and LibAddonMenu2.util.GetTopPanel(control) == panel then UpdateGuildChoices() end
        end)
    end
end

local function OnLoaded(_, addonName)
    if addonName ~= ADDON_NAME then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    if type(GeurtsBuildSnapshotVerboseLog) ~= "table" then GeurtsBuildSnapshotVerboseLog = {} end
    log.Attach("BuildSnapshot", GeurtsBuildSnapshotVerboseLog, ADDON_NAME)
    SLASH_COMMANDS["/esobeastlog"] = log.ShowRecent
    trace.Event("initialize", GetAPIVersion())
    saved = ZO_SavedVars:NewAccountWide("GeurtsBuildSnapshotSavedVariables", 1, nil,
        {characters = {}, options = defaults}, GetWorldName())
    SetCaptureDelay(saved.options.captureDelayMs)
    saved.options.preferredGuildId = tonumber(saved.options.preferredGuildId) or 0
    UpdateGuildChoices()

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, function()
        trace.Event("player-activated")
        CancelQueuedCapture()
        playerActive, jumpPending = true, false
        equipmentDirty = true
        skillsDirty = true
        UpdateGuildChoices()
        QueueCapture("captureOnLogin", true)
    end)
    local function SuspendCapture(event)
        playerActive = false
        CancelQueuedCapture(event)
        trace.Event("capture-suspended", "event", event)
    end
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_DEACTIVATED, SuspendCapture)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_DISCONNECTED_FROM_SERVER, function(event)
        jumpPending = false
        SuspendCapture(event)
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PREPARE_FOR_JUMP, function(event)
        jumpPending = true
        SuspendCapture(event)
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_JUMP_FAILED, function(_, reason)
        if not jumpPending then return end
        playerActive, jumpPending = true, false
        trace.Event("capture-returned-after-jump-failed", "reason", reason)
    end)

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
        if not inCombat and queuedCaptures and queuedCaptures.waitingForCombat then FlushCapture(queuedCaptures) end
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_GUILD_SELF_JOINED_GUILD, UpdateGuildChoices)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_GUILD_SELF_LEFT_GUILD, UpdateGuildChoices)

    local function OnEquipmentChanged()
        equipmentDirty = true
        QueueCapture("captureEquippedItems")
    end
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_INVENTORY_FULL_UPDATE, OnEquipmentChanged)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnEquipmentChanged)
    local function OnActionBarsChanged() QueueCapture("captureActionBars") end
    local actionBarEvents = {
        EVENT_ACTION_SLOT_UPDATED,
        EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED,
    }
    for _, event in ipairs(actionBarEvents) do
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, event, OnActionBarsChanged)
    end
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED,
        function(_, didActiveHotbarChange, shouldUpdateAbilityAssignments)
            if not didActiveHotbarChange and shouldUpdateAbilityAssignments then OnActionBarsChanged() end
        end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, function()
        QueueCapture("captureWeaponSwaps")
    end)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)

    local function OnSkillsChanged()
        skillsDirty = true
        QueueCapture("captureSkillChanges")
    end
    local skillEvents = {
        EVENT_SKILLS_FULL_UPDATE,
        EVENT_SKILL_LINE_ADDED,
        EVENT_SKILL_RANK_UPDATE,
        EVENT_SKILL_POINTS_CHANGED,
        EVENT_SKILL_RESPEC_RESULT,
        EVENT_ABILITY_PROGRESSION_RANK_UPDATE,
        EVENT_CRAFTED_ABILITY_LOCK_STATE_CHANGED,
        EVENT_CRAFTED_ABILITY_RESET,
        EVENT_SKILL_BUILD_SELECTION_UPDATED,
    }
    for _, event in ipairs(skillEvents) do
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, event, OnSkillsChanged)
    end
    SKILLS_DATA_MANAGER:RegisterCallback("FullSystemUpdated", OnSkillsChanged)
    SKILLS_DATA_MANAGER:RegisterCallback("CraftedAbilityUpdated", OnSkillsChanged)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ATTRIBUTE_UPGRADE_UPDATED, function()
        QueueCapture("captureSkillChanges")
    end)

    local function OnKeybindingsChanged()
        keybindingsDirty = true
        QueueCapture("captureBindingChanges")
    end
    local bindingEvents = {
        EVENT_KEYBINDINGS_LOADED,
        EVENT_KEYBINDING_SET,
        EVENT_KEYBINDING_CLEARED,
        EVENT_INPUT_LANGUAGE_CHANGED,
    }
    for _, event in ipairs(bindingEvents) do
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, event, OnKeybindingsChanged)
    end

    local function OnPlayerProgress() QueueCapture("captureSkillChanges") end
    for _, event in ipairs({EVENT_LEVEL_UPDATE, EVENT_CHAMPION_POINT_UPDATE}) do
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, event, OnPlayerProgress)
        EVENT_MANAGER:AddFilterForEvent(ADDON_NAME, event, REGISTER_FILTER_UNIT_TAG, PLAYER)
    end

    SLASH_COMMANDS["/geurtsguild"] = ExportGuildRoster

    -- ESO writes SavedVariables at its normal UI reload and logout boundaries.
    SLASH_COMMANDS["/geurtsbuild"] = function() ManualCapture(saved.options.reloadAfterBuildCommand) end
    RegisterSettings()
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnLoaded)

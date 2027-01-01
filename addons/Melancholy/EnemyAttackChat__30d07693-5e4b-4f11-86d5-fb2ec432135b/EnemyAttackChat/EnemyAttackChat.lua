local addonName = "EnemyAttackChat"
local lastEventTime = {}

-- Edit these directly if you ever want to change behavior
local CONFIG = {
    showCasts = true,
    showPlayerDebuffs = true,
    showEnemyBuffs = true,
    showPlayerBuffs = true,
    cooldownMs = 1000,
    ignorePassiveNames = true, -- Hides indefinite effects with no duration timer
    ignoreMajorMinor = true,   -- Skips standard Major/Minor buffs & debuffs (e.g., Resolve, Breach)
    ignoreAbilityAndSetBuffs = true, -- "You are blessed with" skips buffs from skills and armor sets

    -- On-screen boxes
    lineSeconds = 6,        -- how long each line stays up
    enemyMaxLines = 6,
    debuffMaxLines = 3,
    buffMaxLines = 3,
    fontSize = 22,           -- starting size; change in game with /eac font
    showBackground = true,   -- starting setting; change in game with /eac bg
    backgroundAlpha = 0.3,   -- same strength as the game's subtitle background
    showSeparators = true,   -- diamond divider between the boxes
    separatorAlpha = 0.8,    -- colour matches the Skyrim Dialogue divider
    -- Position and size, as fractions of the screen
    boxWidth = 0.171,
    rightMargin = 0.004,     -- the gamepad chat sits flush with the right edge
    bottomMargin = 0.024,
    boxGap = 0.03,
}

local saved                        -- saved.hidden[lowercase name] = name
local seen, seenByKey = {}, {}     -- names met since the UI loaded, numbered for /eac

-- Adds the name to the /eac list and says whether you've hidden it.
local function IsHidden(name, kind)
    local key = string.lower(name)
    if not seenByKey[key] then
        local entry = { key = key, name = name, kind = kind }
        table.insert(seen, entry)
        seenByKey[key] = entry
    end
    return saved.hidden[key] ~= nil
end

-- Boxes in stacking order, bottom first. An empty box takes no space.
local boxes = {
    { id = "enemy",  maxLines = CONFIG.enemyMaxLines,  lines = {} },
    { id = "debuff", maxLines = CONFIG.debuffMaxLines, lines = {} },
    { id = "buff",   maxLines = CONFIG.buffMaxLines,   lines = {} },
}
local boxById = {}
local PADDING = 8      -- above and below the text
local SIDE_PADDING = 24
local CAP_WIDTH = 64   -- soft ends of the subtitle background
local separators = {}  -- one between each pair of visible boxes

-- Sizes offered by /eac font (these are the sizes the console UI defines)
local FONT_SIZES = { 18, 20, 22, 25, 27, 34, 36, 42 }
local FONT_NAMES = { small = 22, medium = 27, large = 34 }

local function ApplySettings()
    local font = string.format("$(GAMEPAD_MEDIUM_FONT)|$(GP_%d)|soft-shadow-thick", saved.fontSize)
    for _, box in ipairs(boxes) do
        for _, label in ipairs(box.labels) do label:SetFont(font) end
        box.background:SetHidden(not saved.background)
    end
end

local function Layout()
    local screenWidth, screenHeight = GuiRoot:GetDimensions()
    local width = screenWidth * CONFIG.boxWidth
    local offsetX = -screenWidth * CONFIG.rightMargin
    local offsetY = -screenHeight * CONFIG.bottomMargin
    local gap = screenHeight * CONFIG.boxGap
    local shown = 0

    for _, separator in ipairs(separators) do separator:SetHidden(true) end

    for _, box in ipairs(boxes) do
        if #box.lines == 0 then
            box.control:SetHidden(true)
        else
            -- One label per line: the game drops line breaks at some font sizes
            local textHeight = 0
            for i, label in ipairs(box.labels) do
                local line = box.lines[i]
                label:SetHidden(line == nil)
                if line then
                    label:SetWidth(width - SIDE_PADDING * 2)
                    label:SetHeight(0) -- grows to fit, so long lines can still wrap
                    label:SetText(line.text)
                    label:ClearAnchors()
                    label:SetAnchor(TOPLEFT, box.control, TOPLEFT, SIDE_PADDING, PADDING + textHeight)
                    textHeight = textHeight + math.max(label:GetTextHeight(), saved.fontSize)
                end
            end
            local height = textHeight + PADDING * 2

            -- Divider in the middle of the gap under this box
            if shown > 0 and CONFIG.showSeparators and separators[shown] then
                local separator = separators[shown]
                separator:SetWidth(width)
                separator:ClearAnchors()
                separator:SetAnchor(CENTER, GuiRoot, BOTTOMRIGHT, offsetX - width / 2, offsetY + gap / 2)
                separator:SetHidden(false)
            end

            box.control:SetDimensions(width, height)
            box.control:ClearAnchors()
            box.control:SetAnchor(BOTTOMRIGHT, GuiRoot, BOTTOMRIGHT, offsetX, offsetY)
            box.control:SetHidden(false)
            offsetY = offsetY - height - gap
            shown = shown + 1
        end
    end
end

-- The same three textures the game puts behind NPC subtitles
local function CreateBackground(parent)
    local background = WINDOW_MANAGER:CreateControl(nil, parent, CT_CONTROL)
    background:SetAnchorFill(parent)

    local function Piece(file)
        local texture = WINDOW_MANAGER:CreateControl(nil, background, CT_TEXTURE)
        texture:SetTexture("EsoUI/Art/Subtitles/" .. file)
        texture:SetAlpha(CONFIG.backgroundAlpha)
        return texture
    end

    local center = Piece("subtitle_background_centerBlur.dds")
    center:SetAnchor(TOPLEFT, background, TOPLEFT, CAP_WIDTH, -PADDING)
    center:SetAnchor(BOTTOMRIGHT, background, BOTTOMRIGHT, -CAP_WIDTH, PADDING)

    local left = Piece("subtitle_background_blurCap.dds")
    left:SetWidth(CAP_WIDTH)
    left:SetAnchor(TOPRIGHT, center, TOPLEFT)
    left:SetAnchor(BOTTOMRIGHT, center, BOTTOMLEFT)

    local right = Piece("subtitle_background_blurCap.dds")
    right:SetTextureCoords(1, 0, 0, 1) -- mirrored
    right:SetWidth(CAP_WIDTH)
    right:SetAnchor(TOPLEFT, center, TOPRIGHT)
    right:SetAnchor(BOTTOMLEFT, center, BOTTOMRIGHT)

    return background
end

-- A thin line that fades out at both ends, broken by a diamond
local function CreateSeparator(parent)
    local wm = WINDOW_MANAGER
    local separator = wm:CreateControl(nil, parent, CT_CONTROL)
    separator:SetHeight(20)
    separator:SetHidden(true)
    local alpha = CONFIG.separatorAlpha
    local r, g, b = ZO_NORMAL_TEXT:UnpackRGB() -- same colour as Skyrim Dialogue

    local function Half(fromPoint, toPoint, inner, startAlpha, endAlpha)
        local half = wm:CreateControl(nil, separator, CT_TEXTURE)
        half:SetAnchor(fromPoint, separator, fromPoint, 0, 0)
        half:SetAnchor(toPoint, separator, CENTER, inner, 0)
        half:SetHeight(2)
        half:SetColor(1, 1, 1, 1)
        half:SetGradientColors(ORIENTATION_HORIZONTAL, r, g, b, startAlpha, r, g, b, endAlpha)
    end
    Half(LEFT, RIGHT, -14, 0, alpha)
    Half(RIGHT, LEFT, 14, alpha, 0)

    local function Diamond(radius)
        local corners = { { 0, -radius }, { radius, 0 }, { 0, radius }, { -radius, 0 } }
        for i = 1, 4 do
            local from, to = corners[i], corners[i % 4 + 1]
            local edge = wm:CreateControl(nil, separator, CT_LINE)
            edge:SetAnchor(TOPLEFT, separator, CENTER, from[1], from[2])
            edge:SetAnchor(BOTTOMRIGHT, separator, CENTER, to[1], to[2])
            edge:SetThickness(2)
            edge:SetColor(r, g, b, alpha)
        end
    end
    Diamond(9)
    Diamond(4)

    return separator
end

local function CreateBoxes()
    local wm = WINDOW_MANAGER
    local root = wm:CreateTopLevelWindow("EnemyAttackChatWindow")
    root:SetAnchorFill(GuiRoot)
    root:SetMouseEnabled(false)

    for _, box in ipairs(boxes) do
        box.control = wm:CreateControl("EnemyAttackChat_" .. box.id, root, CT_CONTROL)
        box.background = CreateBackground(box.control)

        box.labels = {}
        for i = 1, box.maxLines do
            box.labels[i] = wm:CreateControl(nil, box.control, CT_LABEL)
            box.labels[i]:SetDrawLevel(1)
        end

        box.control:SetHidden(true)
        boxById[box.id] = box
    end
    for i = 1, #boxes - 1 do separators[i] = CreateSeparator(root) end
    ApplySettings()

    -- Only show during normal play, not over menus or the map
    local fragment = ZO_SimpleSceneFragment:New(root)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

local function AddLine(boxId, text, seconds)
    local box = boxById[boxId]
    local expires = GetGameTimeMilliseconds() + (seconds or CONFIG.lineSeconds) * 1000

    -- A line already on screen just stays up longer instead of repeating
    for _, line in ipairs(box.lines) do
        if line.text == text then
            line.expires = expires
            return
        end
    end

    table.insert(box.lines, { text = text, expires = expires })
    if #box.lines > box.maxLines then
        table.remove(box.lines, 1)
    end
    Layout()
end

local function RemoveExpiredLines()
    local now = GetGameTimeMilliseconds()
    local changed = false
    for _, box in ipairs(boxes) do
        for i = #box.lines, 1, -1 do
            if now >= box.lines[i].expires then
                table.remove(box.lines, i)
                changed = true
            end
        end
    end
    if changed then Layout() end
end

local function ShouldThrottle(key)
    local now = GetGameTimeMilliseconds()
    if lastEventTime[key] and (now - lastEventTime[key]) < CONFIG.cooldownMs then
        return true
    end
    lastEventTime[key] = now
    return false
end

local function IsMajorMinorEffect(rawName, formattedName)
    local candidates = { rawName, formattedName }
    for _, name in ipairs(candidates) do
        if type(name) == "string" and name ~= "" then
            local lower = string.lower(name)
            if string.find(lower, "^major%s+") or string.find(lower, "^minor%s+") then
                return true
            end
        end
    end
    return false
end

-- Names and icons of every skill, and names of every armor set, used to filter your buffs
local skillNames, skillIcons, setNames

local function Normalize(name)
    local clean = string.lower(zo_strformat("<<1>>", name))
    return (string.gsub(clean, "^perfected%s+", ""))
end

local function AddSkillName(name)
    if name and name ~= "" then skillNames[Normalize(name)] = true end
end

local function AddSkillIcon(icon)
    if icon and icon ~= "" then skillIcons[string.lower(icon)] = true end
end

local function BuildFilterLists()
    skillNames, skillIcons, setNames = {}, {}, {}

    for skillType = 1, GetNumSkillTypes() do
        for line = 1, GetNumSkillLines(skillType) do
            for index = 1, GetNumSkillAbilities(skillType, line) do
                local name, icon, _, passive = GetSkillAbilityInfo(skillType, line, index)
                AddSkillName(name)
                AddSkillIcon(icon)
                local progressionId = GetProgressionSkillProgressionId(skillType, line, index)
                if not passive and progressionId and progressionId > 0 then
                    for _, morph in ipairs({ MORPH_SLOT_BASE, MORPH_SLOT_MORPH_1, MORPH_SLOT_MORPH_2 }) do
                        local abilityId = GetProgressionSkillMorphSlotAbilityId(progressionId, morph)
                        if abilityId and abilityId > 0 then
                            AddSkillName(GetAbilityName(abilityId))
                            AddSkillIcon(GetAbilityIcon(abilityId))
                        end
                    end
                end
            end
        end
    end

    for i = 1, GetNumCraftedAbilities() do
        AddSkillName(GetCraftedAbilityDisplayName(GetCraftedAbilityIdAtIndex(i)))
    end

    -- Set ids have gaps, so try them all; unused ids give an empty name
    for setId = 1, 2000 do
        local name = GetItemSetName(setId)
        if name and name ~= "" then setNames[Normalize(name)] = true end
    end
end

local function IsAbilityOrSetBuff(effectName, iconName, sourceType)
    -- Buffs cast on you by other players come from their skills and sets
    if sourceType == COMBAT_UNIT_TYPE_GROUP or sourceType == COMBAT_UNIT_TYPE_OTHER then
        return true
    end
    if not skillNames then BuildFilterLists() end
    local name = Normalize(effectName)
    if skillNames[name] or setNames[name] then return true end
    -- Your own skills' side effects often have another name but keep the skill's icon
    return sourceType == COMBAT_UNIT_TYPE_PLAYER and skillIcons[string.lower(iconName or "")] == true
end

-- 1. Incoming Enemy Casts & Hits (No Damage Numbers)
local function OnCombatEvent(
    eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType,
    sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType,
    log, sourceUnitId, targetUnitId, abilityId
)
    if not CONFIG.showCasts then return end
    if isError or abilityName == "" then return end

    -- Ignore yourself, your pets, and group members (keep COMBAT_UNIT_TYPE_NONE for AoEs/NPCs)
    if sourceType == COMBAT_UNIT_TYPE_PLAYER
        or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET
        or sourceType == COMBAT_UNIT_TYPE_GROUP then
        return
    end

    local isChannel = (result == ACTION_RESULT_BEGIN_CHANNEL)
    local isCast = (result == ACTION_RESULT_BEGIN) or isChannel
    local isHitOnPlayer = (targetType == COMBAT_UNIT_TYPE_PLAYER) and (
        result == ACTION_RESULT_DAMAGE
        or result == ACTION_RESULT_CRITICAL_DAMAGE
        or result == ACTION_RESULT_BLOCKED_DAMAGE
        or result == ACTION_RESULT_DODGED
    )

    if not isCast and not isHitOnPlayer then return end

    local cleanAbility = zo_strformat("<<1>>", abilityName)
    if IsHidden(cleanAbility, "attack") then return end

    if ShouldThrottle("atk_" .. tostring(sourceUnitId) .. "_" .. tostring(abilityId)) then return end

    local cleanSource = zo_strformat("<<1>>", sourceName)
    if cleanSource == "" then cleanSource = "Unknown Enemy" end

    local verb = isChannel and "is casting" or "used"
    AddLine("enemy", string.format("|cFF6666%s|r|cFFFFFF %s |r|cFFD700%s|r", cleanSource, verb, cleanAbility))
end

-- 2. Debuffs on You, Buffs on You & Buffs on Your Target Enemy
local function OnEffectChanged(
    eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
    stackCount, iconName, buffType, effectType, abilityType, statusEffectType,
    unitName, unitId, abilityId, sourceType
)
    if changeType ~= EFFECT_RESULT_GAINED then return end
    if effectName == "" then return end

    local cleanEffect = zo_strformat("<<1>>", effectName)
    if CONFIG.ignoreMajorMinor and IsMajorMinorEffect(effectName, cleanEffect) then return end

    local duration = (endTime and beginTime) and (endTime - beginTime) or 0
    if CONFIG.ignorePassiveNames and duration <= 0 then return end

    -- Case A: Debuff inflicted on YOU
    if unitTag == "player" and CONFIG.showPlayerDebuffs and effectType == BUFF_EFFECT_TYPE_DEBUFF then
        if IsHidden(cleanEffect, "debuff on you") then return end
        if ShouldThrottle("pdebuff_" .. tostring(abilityId)) then return end
        AddLine("debuff", string.format("|cFFFFFFYou are inflicted with |r|cFFD700%s|r", cleanEffect))
    end

    -- Case B: Buff on YOU
    if unitTag == "player" and CONFIG.showPlayerBuffs and effectType == BUFF_EFFECT_TYPE_BUFF then
        if CONFIG.ignoreAbilityAndSetBuffs and IsAbilityOrSetBuff(effectName, iconName, sourceType) then return end
        if IsHidden(cleanEffect, "buff on you") then return end
        if ShouldThrottle("pbuff_" .. tostring(abilityId)) then return end
        AddLine("buff", string.format("|cFFFFFFYou are blessed with |r|cFFD700%s|r", cleanEffect))
    end

    -- Case C: Buff granted to the ENEMY you are looking at (reticleover)
    if unitTag == "reticleover" and CONFIG.showEnemyBuffs and effectType == BUFF_EFFECT_TYPE_BUFF then
        if GetUnitReaction("reticleover") ~= UNIT_REACTION_HOSTILE then return end
        if IsHidden(cleanEffect, "enemy buff") then return end
        if ShouldThrottle("ebuff_" .. tostring(unitId) .. "_" .. tostring(abilityId)) then return end

        local enemyName = zo_strformat("<<1>>", GetUnitName("reticleover"))
        if enemyName == "" then enemyName = "Enemy" end

        AddLine("enemy", string.format("|cFF6666%s|r|cFFFFFF gained |r|cFFD700%s|r", enemyName, cleanEffect))
    end
end

local function HiddenList()
    local list = {}
    for key, name in pairs(saved.hidden) do table.insert(list, { key = key, name = name }) end
    table.sort(list, function(a, b) return a.key < b.key end)
    return list
end

-- /eac              list the last 20 different names seen
-- /eac hide 3       hide number 3 from that list
-- /eac hidden       list what you've hidden
-- /eac show 1       unhide number 1 from the hidden list
-- /eac test         fill all three boxes for 20 seconds (close chat to see them)
-- /eac bg           turn the background off or on (also /eac bg off, /eac bg on)
-- /eac font medium  text size: small, medium, large or a number
local function OnCommand(text)
    local command, argument = string.match(string.lower(text or ""), "^%s*(%a*)%s*(%w*)")
    local number = tonumber(argument)

    if command == "" then
        if #seen == 0 then d("Enemy Attack Chat: nothing seen yet.") end
        for i = math.max(1, #seen - 19), #seen do
            local entry = seen[i]
            d(string.format("%d. %s (%s)%s", i, entry.name, entry.kind, saved.hidden[entry.key] and " - hidden" or ""))
        end
    elseif command == "hide" and seen[number] then
        saved.hidden[seen[number].key] = seen[number].name
        -- Take any matching line off the screen straight away
        for _, box in ipairs(boxes) do
            for i = #box.lines, 1, -1 do
                if string.find(box.lines[i].text, "|cFFD700" .. seen[number].name .. "|r", 1, true) then
                    table.remove(box.lines, i)
                end
            end
        end
        Layout()
        d("Enemy Attack Chat: hidden " .. seen[number].name)
    elseif command == "hidden" then
        local list = HiddenList()
        if #list == 0 then d("Enemy Attack Chat: nothing is hidden.") end
        for i, entry in ipairs(list) do d(string.format("%d. %s", i, entry.name)) end
    elseif command == "show" and HiddenList()[number] then
        local entry = HiddenList()[number]
        saved.hidden[entry.key] = nil
        d("Enemy Attack Chat: showing " .. entry.name)
    elseif command == "bg" and (argument == "" or argument == "on" or argument == "off") then
        if argument == "" then
            saved.background = not saved.background
        else
            saved.background = (argument == "on")
        end
        ApplySettings()
        d("Enemy Attack Chat: background " .. (saved.background and "on" or "off"))
    elseif command == "font" then
        local size = FONT_NAMES[argument]
        for _, allowed in ipairs(FONT_SIZES) do
            if number == allowed then size = allowed end
        end
        if size then
            saved.fontSize = size
            ApplySettings()
            Layout()
            d("Enemy Attack Chat: font size " .. size)
        else
            d("Enemy Attack Chat: font size is " .. saved.fontSize .. ". Use /eac font small, medium, large, or "
                .. table.concat(FONT_SIZES, ", "))
        end
    elseif command == "test" then
        AddLine("enemy", "|cFF6666Enemy|r|cFFFFFF gained |r|cFFD700Building|r", 20)
        AddLine("enemy", "|cFF6666Enemy|r|cFFFFFF used |r|cFFD700Bite|r", 20)
        AddLine("debuff", "|cFFFFFFYou are inflicted with |r|cFFD700Curse|r", 20)
        AddLine("buff", "|cFFFFFFYou are blessed with |r|cFFD700Example Blessing|r", 20)
    else
        d("Enemy Attack Chat: /eac, /eac hide <number>, /eac hidden, /eac show <number>, /eac test, /eac bg, /eac font <size>")
    end
end

local function OnAddOnLoaded(event, name)
    if name ~= addonName then return end
    EVENT_MANAGER:UnregisterForEvent(addonName, EVENT_ADD_ON_LOADED)

    saved = ZO_SavedVars:NewAccountWide("EnemyAttackChatSaved", 1, nil,
        { hidden = {}, background = CONFIG.showBackground, fontSize = CONFIG.fontSize })
    SLASH_COMMANDS["/eac"] = OnCommand
    CreateBoxes()
    EVENT_MANAGER:RegisterForUpdate(addonName .. "_Expire", 250, RemoveExpiredLines)
    -- Read skill and set names once the character has loaded, not mid-fight
    EVENT_MANAGER:RegisterForEvent(addonName .. "_Activated", EVENT_PLAYER_ACTIVATED, function()
        if not skillNames then BuildFilterLists() end
    end)

    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_COMBAT_EVENT, OnCombatEvent)

    EVENT_MANAGER:RegisterForEvent(addonName .. "_PlayerEffect", EVENT_EFFECT_CHANGED, OnEffectChanged)
    EVENT_MANAGER:AddFilterForEvent(addonName .. "_PlayerEffect", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")

    EVENT_MANAGER:RegisterForEvent(addonName .. "_TargetEffect", EVENT_EFFECT_CHANGED, OnEffectChanged)
    EVENT_MANAGER:AddFilterForEvent(addonName .. "_TargetEffect", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "reticleover")
end

EVENT_MANAGER:RegisterForEvent(addonName, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
local NAME = "AlduinRotation"
local VERSION = "0.5.1"
local initialized = false
local front, back = HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP
-- Identify the morph by its game icon or known bound ID, independently of client language.
local byIcon, byId = {}, {}
local function skill(iconName, seconds, ...)
    local action = {seconds = seconds}
    byIcon[iconName] = action
    for i = 1, select("#", ...) do byId[select(i, ...)] = action end
    return action
end
local prep = skill("ability_necromancer_003_a", 20, 118680)
local bones = skill("ability_necromancer_002_a", 3, 117690, 117693)
local ult = skill("ability_necromancer_012_a")
local ground = skill("ability_necromancer_004_b", 10)
local siphon = skill("ability_necromancer_005_b", 20, 118764)
local filler = skill("ability_necromancer_001_a", nil, 117624, 123699, 123704)
-- Working identification of the three secondary effects in the video profile.
local back2 = skill("ability_2handed_002_a", 32, 38745)
local back4 = skill("ability_fightersguild_004_a", 20, 40382)
local back5 = skill("ability_2handed_003_a", 15, 38788)
-- Timer resets observed in the existing 0.25-speed screenshots.
-- Intermediate attacks without a readable activation are omitted.
-- Secondary skill identities remain provisional, as in the original profile.
local function step(time, action, uncertain)
    return {time = time, action = action, uncertain = uncertain}
end
local sequence = {
    step(3.7, prep), step(5.7, bones), step(6.7, ult),
    step(8.7, back4, true), step(9.7, back5, true),
    step(10.7, bones), step(11.7, ground),
    step(13.7, bones), step(14.7, siphon),
    step(16.9, bones, true), step(17.7, siphon),
    step(18.7, back2, true), step(19.7, bones), step(20.7, siphon),
    step(22.7, bones), step(23.7, ground), step(25.7, bones),
    step(26.7, prep), step(27.7, back2, true), step(29.7, siphon),
    step(30.7, back4, true), step(31.7, bones), step(32.7, siphon),
    step(33.7, ground), step(34.7, bones), step(35.7, siphon),
    step(38.7, siphon), step(40.0, back5, true), step(40.7, bones),
    step(41.7, siphon), step(43.7, bones), step(44.7, ground),
    step(45.7, siphon), step(47.7, prep), step(49.7, back2, true),
    step(51.7, siphon), step(53.7, back4, true), step(54.7, ground),
    step(55.7, back5, true), step(56.7, bones), step(57.7, siphon),
    step(60.7, siphon),
}
local tracked = {prep, bones, ult, ground, siphon, filler, back2, back4, back5}
local stage, last, visibleKey = 1, {}, nil
local saved, root, label, title, timing
local lastSkillAt, lastTimingText
local running, manual = false, false
local combatStart
local bars = {front, back}
local function iconAction(path)
    local file = path and path:lower():match("([^/\\]+)%.dds$")
    return byIcon[file]
end
local function scan()
    visibleKey = nil
    for _, action in ipairs(tracked) do action.bar, action.slot = nil, nil end
    local active = GetActiveHotbarCategory()
    for _, bar in ipairs(bars) do
        for slot = 3, 8 do
            local id = GetSlotBoundId(slot, bar)
            if id and id > 0 then
                local action = byId[id] or iconAction(GetSlotTexture(slot, bar)) or iconAction(GetAbilityIcon(id))
                if action and (slot == 8) == (action == ult) and (not action.slot or bar == active) then
                    action.bar, action.slot = bar, slot
                end
            end
        end
    end
end
local function skillCount()
    local count = 0
    for _, action in ipairs(tracked) do
        if action.slot then count = count + 1 end
    end
    return count
end
local function slotted(action)
    return action.slot ~= nil
end
local function nextSlottedIndex(index)
    while sequence[index] and not slotted(sequence[index].action) do index = index + 1 end
    return index
end
local function hudVisible()
    local scene = SCENE_MANAGER and SCENE_MANAGER.GetCurrentScene and SCENE_MANAGER:GetCurrentScene()
    if scene and scene.GetName then
        local name = scene:GetName()
        return name == "hud" or name == "hudui"
    end
    return SCENE_MANAGER and (SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui"))
end
local function cooldownRemaining()
    if type(GetSlotCooldownInfo) == "function" then
        local remaining = 0
        for slot = 3, 7 do
            local left, _, global = GetSlotCooldownInfo(slot, GetActiveHotbarCategory())
            if global and type(left) == "number" then remaining = math.max(remaining, left / 1000) end
        end
        return remaining, false
    end
    -- Approximate fallback only when the game API is unavailable. Never
    -- replace a reported zero cooldown with an artificial one-second delay.
    return lastSkillAt and math.max(0, 1 - (GetFrameTimeSeconds() - lastSkillAt)) or 0, true
end
local function drawTiming(first, swap)
    local text, ready
    if not first then
        text = skillCount() == 0 and "Passende Profil-Skills auf die Leisten legen" or "Abfolge beendet · /alduin startet neu"
    elseif swap then
        text = first.bar == front and "Auf die vordere Leiste wechseln" or "Auf die hintere Leiste wechseln"
    else
        local remaining, approximate = cooldownRemaining()
        if remaining > 0 then
            local seconds = string.format("%.1f", math.ceil(remaining * 10) / 10):gsub("%.", ",")
            text = (approximate and "Rhythmus ca. " or "Nächster Skill in ") .. seconds .. " s"
        elseif IsSlotUsable and not IsSlotUsable(first.slot, first.bar) then
            text = "Skill momentan nicht nutzbar"
        else text, ready = "Bereit", true end
    end
    if lastTimingText ~= text then
        lastTimingText = text
        timing:SetText(text)
        if ready then timing:SetColor(0.35, 1, 0.5, 1) else timing:SetColor(1, 0.8, 0.35, 1) end
    end
end
local tiles, chosen, chosenEntries = {}, {}, {}
local function draw()
    if not root or not label or not timing or not saved then return end
    if not saved.enabled or IsUnitDead("player") or not hudVisible() then
        root:SetHidden(true)
        return
    end
    root:SetHidden(false)
    local cursor = stage
    for i = 1, 4 do
        -- Missing profile skills are skipped without substituting another ability.
        cursor = nextSlottedIndex(cursor)
        local entry = sequence[cursor]
        chosenEntries[i] = entry
        chosen[i] = entry and entry.action
        -- Rendering must never consume steps: hotbar data can still be loading.
        cursor = cursor + 1
    end
    for i = 1, 4 do
        local tile, step = tiles[i], chosen[i]
        local slot = step and step.slot
        local bar = step and step.bar
        local id = slot and GetSlotBoundId(slot, bar) or 0
        local texture = slot and GetSlotTexture(slot, bar)
        if slot and (not texture or texture == "") then texture = GetAbilityIcon(id) or "" end
        if tile.id ~= id or tile.slot ~= slot or tile.bar ~= bar or tile.texture ~= texture then
            tile.id, tile.slot, tile.bar = id, slot, bar
            tile.texture = texture
            tile.icon:SetHidden(not step)
            if step then
                tile.icon:SetTexture(texture)
            end
            tile.caption:SetText(step and ((bar == front and "V" or "H") .. " · " .. (slot == 8 and "Ulti" or slot-2)) or "")
        end
    end
    local first = chosen[1]
    if first then
        local id = GetSlotBoundId(first.slot, first.bar)
        local swap = GetActiveHotbarCategory() ~= first.bar
        local key = stage*4 + (swap and 1 or 0)
        if key ~= visibleKey then
            visibleKey = key
            local entry = chosenEntries[1]
            label:SetText((swap and "Leiste wechseln · " or "Nächster Skill · ") ..
                zo_strformat("<<1>>", GetSlotName(first.slot,first.bar)) ..
                (entry.uncertain and "\nZuordnung im Profil noch unsicher" or ""))
        end
        drawTiming(first, swap)
    else
        local message = skillCount() == 0 and "Keine Profil-Skills auf deinen Leisten erkannt" or "Skill-Abfolge beendet"
        if visibleKey ~= message then visibleKey = message label:SetText(message) end
        drawTiming(nil)
    end
end
local function displayReady()
    return hudVisible() and skillCount() > 0 and chosen[1] and tiles[1].texture and tiles[1].texture ~= ""
end
local function stop()
    EVENT_MANAGER:UnregisterForUpdate(NAME)
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Ready")
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Scene")
    combatStart = nil
    lastSkillAt, lastTimingText = nil, nil
    running, manual, stage, visibleKey = false, false, 1, nil
    for _, action in ipairs(tracked) do last[action] = nil end
    if root then root:SetHidden(true) end
end
local function start()
    if not saved.enabled or IsUnitDead("player") then return end
    if not running then
        scan()
        running = true
        EVENT_MANAGER:RegisterForUpdate(NAME, 100, draw)
    end
    draw()
end
local function aimed()
    return DoesUnitExist("reticleover") and IsUnitAttackable("reticleover") and not IsUnitDead("reticleover")
end
local function targetChanged()
    if aimed() then start()
    elseif running and not manual and stage == 1 and not IsUnitInCombat("player") then stop() draw() end
end
local function used(_, slot)
    -- The HUD contains skills only. Light/heavy attacks neither advance the
    -- queue nor gate progress; weaving is performed manually by the player.
    if slot < 3 or slot > 8 then return end
    local bar = GetActiveHotbarCategory()
    if not running then
        scan()
        local entry = sequence[nextSlottedIndex(stage)]
        local expected = entry and entry.action
        if expected and expected.slot == slot and expected.bar == bar then start()
        elseif IsUnitInCombat("player") or aimed() then start() end
    end
    if not running then return end
    lastSkillAt = GetFrameTimeSeconds()
    for _, action in ipairs(tracked) do
        if action.slot == slot and action.bar == bar then
            last[action] = GetFrameTimeSeconds()
            local expected = nextSlottedIndex(stage)
            if sequence[expected] and sequence[expected].action == action then stage = expected + 1 end
            draw()
            return
        end
    end
    draw()
end
local startCommand

SLASH_COMMANDS["/alduin"] = function(arg)
    if startCommand then startCommand(arg)
    elseif d then d("[Alduin Rotation " .. VERSION .. "] Datei geladen, Initialisierung noch nicht abgeschlossen.")
    end
end

local function initialize(_, addon)
    if addon ~= NAME and _ ~= EVENT_PLAYER_ACTIVATED then return end
    if initialized then return end
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Boot", EVENT_PLAYER_ACTIVATED)

    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    saved = ZO_SavedVars:NewAccountWide("AlduinRotationSaved", 1, nil, {enabled = true})
    -- Activate the newly requested HUD once when migrating from the old helper.
    -- Subsequent explicit OFF settings are respected.
    if saved.hudVersion ~= 1 then saved.enabled, saved.hudVersion = true, 1 end
    -- Own top-level HUD window, as used by the other working meter HUDs.
    -- Do not let a scene fragment and draw() independently hide the same root.
    root = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Prompt")
    root:SetHidden(true)
    root:SetClampedToScreen(true)
    root:SetDrawTier(DT_HIGH)
    root:SetDimensions(520, 238)
    root:SetAnchor(CENTER, GuiRoot, CENTER, 0, 100)
    local background = WINDOW_MANAGER:CreateControl(NAME .. "Background", root, CT_BACKDROP)
    background:SetAnchorFill(root)
    background:SetCenterColor(0.025, 0.025, 0.035, 0.8)
    background:SetEdgeColor(0.6, 0.48, 0.2, 0.9)
    background:SetDrawLayer(DL_BACKGROUND)
    title = WINDOW_MANAGER:CreateControl(NAME .. "Title", root, CT_LABEL)
    title:SetAnchor(TOP, root, TOP, 0, 8)
    title:SetDimensions(500, 28)
    title:SetFont("ZoFontGamepadBold22")
    title:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    title:SetColor(1, 0.83, 0.4, 1)
    title:SetText("ALDUIN ROTATION")
    for i = 1, 4 do
        local tile = {}
        tiles[i] = tile
        tile.icon = WINDOW_MANAGER:CreateControl(NAME .. "Skill" .. i, root, CT_TEXTURE)
        local size = i == 1 and 76 or 56
        local x = -150 + (i-1)*100
        tile.icon:SetDimensions(size,size)
        tile.icon:SetAnchor(TOP, root, TOP, x, 116-size)
        tile.caption = WINDOW_MANAGER:CreateControl(NAME .. "Slot" .. i, root, CT_LABEL)
        tile.caption:SetFont("ZoFontGamepadBold22")
        tile.caption:SetAnchor(TOP, root, TOP, x, 120)
        tile.caption:SetDimensions(96, 28)
        tile.caption:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        tile.caption:SetColor(1, 1, 1, 1)
    end
    label = WINDOW_MANAGER:CreateControl(NAME .. "Label", root, CT_LABEL)
    label:SetAnchor(TOP, root, TOP, 0, 152)
    label:SetDimensions(500, 52)
    label:SetFont("ZoFontGamepadBold22")
    label:SetColor(1, 1, 1, 1)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    timing = WINDOW_MANAGER:CreateControl(NAME .. "Timing", root, CT_LABEL)
    timing:SetAnchor(TOP, root, TOP, 0, 206)
    timing:SetDimensions(500, 28)
    timing:SetFont("ZoFontGamepadBold22")
    timing:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    initialized = true
    stop()

    local function layoutChanged()
        scan()
        draw()
    end
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_HOTBAR_SLOT_UPDATED, layoutChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, layoutChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED, layoutChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOT_ABILITY_USED, used)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_RETICLE_TARGET_CHANGED, targetChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, function(_, combat)
        if combat then
            combatStart = GetFrameTimeSeconds()

            start()
        else stop() draw() end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_DEAD, stop)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_DEACTIVATED, stop)
    local function restart()
        stop()
        saved.enabled = true
        scan()
        manual = true
        if SCENE_MANAGER and SCENE_MANAGER.ShowBaseScene then SCENE_MANAGER:ShowBaseScene() end
        start()
    end
    local function enable(value)
        saved.enabled = value
        if value then scan() targetChanged() draw() else stop() end
    end
    startCommand = function(arg)
        arg = (arg or ""):lower():match("^%s*(.-)%s*$")
        if arg == "status" then
            scan()
            local expected = sequence[nextSlottedIndex(stage)]
            local nextName = expected and GetSlotName(expected.action.slot, expected.action.bar) or "kein erkannter Schritt"
            d("[Alduin Rotation " .. VERSION .. "] Geladen | Aktiv: " .. (saved.enabled and "ja" or "nein") ..
                " | HUD: " .. (hudVisible() and "ja" or "nein") .. " | Profil-Skills: " .. skillCount() .. "/" .. #tracked)
            d("[Alduin Rotation] Nächster Schritt: " .. tostring(nextName) .. " | /alduin startet ab Vorbereitung.")
            local scene = SCENE_MANAGER and SCENE_MANAGER.GetCurrentScene and SCENE_MANAGER:GetCurrentScene()
            local sceneName = scene and scene.GetName and scene:GetName() or "unbekannt"
            d("[Alduin Rotation] Szene: " .. sceneName .. " | Fenster: " .. (root:IsHidden() and "ausgeblendet" or "eingeblendet"))
            return
        end
        if arg == "off" then enable(false)
        elseif arg == "on" then enable(true)
        else restart() end
    end

    local function activated()
        scan()
        targetChanged()
        draw()
        -- PLAYER_ACTIVATED can precede HUD visibility or populated hotbars.
        -- Retry only during startup (at most five seconds), never indefinitely.
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Ready")
        if not saved.enabled or displayReady() then return end
        local attempts = 0
        EVENT_MANAGER:RegisterForUpdate(NAME .. "Ready", 250, function()
            attempts = attempts + 1
            scan()
            targetChanged()
            draw()
            if attempts >= 20 or not saved.enabled or displayReady() then
                EVENT_MANAGER:UnregisterForUpdate(NAME .. "Ready")
            end
        end)
    end
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, activated)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ALIVE, activated)
    if SCENE_MANAGER and SCENE_MANAGER.RegisterCallback then
        SCENE_MANAGER:RegisterCallback("SceneStateChanged", function()
            draw()
            EVENT_MANAGER:UnregisterForUpdate(NAME .. "Scene")
            if not saved.enabled or IsUnitDead("player") then return end
            -- A scene callback may arrive before the current scene is switched.
            -- Recheck once on the next update, even while idle without a target.
            EVENT_MANAGER:RegisterForUpdate(NAME .. "Scene", 50, function()
                EVENT_MANAGER:UnregisterForUpdate(NAME .. "Scene")
                draw()
            end)
        end)
    end
    if _ == EVENT_PLAYER_ACTIVATED or hudVisible() then activated() end
    if LibHarvensAddonSettings then
        local lib = LibHarvensAddonSettings
        local panel = lib:AddAddon("Alduin Rotation")
        if panel then panel:AddSettings({
            {type=lib.ST_CHECKBOX, label="Rotationshilfe aktiv", default=true,
             getFunction=function() return saved.enabled end, setFunction=enable},
            {type=lib.ST_BUTTON, label="Ab Vorbereitung beginnen", buttonText="Start", clickHandler=function() SCENE_MANAGER:ShowBaseScene() restart() end},
        }) end
    end
end
EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, initialize)

EVENT_MANAGER:RegisterForEvent(NAME .. "Boot", EVENT_PLAYER_ACTIVATED, initialize)

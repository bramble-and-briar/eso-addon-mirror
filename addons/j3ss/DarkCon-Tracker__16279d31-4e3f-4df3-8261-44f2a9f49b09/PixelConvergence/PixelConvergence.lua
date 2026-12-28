-- Pixel Convergence: a movable pixel-art timer for the Dark Convergence set.
PixelConvergence = PixelConvergence or {}
local PC = PixelConvergence
local NAME = "PixelConvergence"
local ART = NAME .. "/art/"

------------------------------------------------------------------ numbers
local SET_ID = 616
local KNOWN_ABILITY = 159388        -- Dark Convergence proc
local SCAN_FROM, SCAN_TO = 159200, 159600 -- sibling IDs are matched by name here
local COOLDOWN_MS = 25000
local PULL_MS = 1000                -- the pull lands 1 second after the area appears
local PANEL_W, PANEL_H = 207, 47    -- widget size in art pixels

local DEFAULTS = {
    x = 0, y = 220,                 -- offset from the centre of the screen
    scale = 2,
    showMine = true,
    onlyWithSet = true,
    showEnemy = true,
    hideReady = false,
    sound = true,
    blast = 4,                      -- seconds from area appearing to explosion
}

local sv
local now = GetGameTimeMilliseconds
local ui = {}
local mineEnd = 0                   -- when my cooldown ends
local enemyStart, enemySource       -- the enemy Convergence I am caught in
local enemySeen = 0                 -- when that one began, kept after it ends
local flashUntil = 0
local wearingSet = false
local moving = false
local debugOn = false
local testing = false

local function Say(text) d("|cd892ffPixel Convergence:|r " .. text) end

------------------------------------------------------------------ drawing
local function NewTexture(file)
    local t = WINDOW_MANAGER:CreateControl(nil, ui.root, CT_TEXTURE)
    t:SetTexture(ART .. file)
    t:SetPixelRoundingEnabled(true)
    return t
end

local function SetCoords(tex, x, y, w, h, atlasW, atlasH)
    tex:SetTextureCoords(x / atlasW, (x + w) / atlasW, y / atlasH, (y + h) / atlasH)
end

local function Place(tex, x, y, w, h)
    local s = sv.scale
    tex:ClearAnchors()
    tex:SetAnchor(TOPLEFT, ui.root, TOPLEFT, x * s, y * s)
    tex:SetDimensions(w * s, h * s)
end

-- Draws one sprite from glyphs.dds, skipping the work if nothing changed.
local function DrawSprite(tex, key, x, y)
    if tex.key == key and tex.x == x and tex.scale == sv.scale then return end
    tex.key, tex.x, tex.scale = key, x, sv.scale
    if not key then tex:SetHidden(true) return end
    local r = PC.sprites[key]
    SetCoords(tex, r[1], r[2], r[3], r[4], 128, 64)
    Place(tex, x, y, r[3], r[4])
    tex:SetHidden(false)
end

-- Where things sit inside the widget, in art pixels.
local FRAME_Y = 13                  -- the title sits above the frame
local BAR_X, BAR_Y, BAR_W, BAR_H = 15, 20, 178, 12
local TEXT_Y, TEXT_LEFT, TEXT_RIGHT = 20, 18, 193
local FILL_LOOP = 224               -- the energy pattern repeats after this many pixels

-- Right-aligned, like "10.0s".
local function DrawNumber(text)
    local width = 0
    if text == "READY" then
        width = PC.sprites.READY[3]
        DrawSprite(ui.digits[1], "READY", TEXT_RIGHT - width, TEXT_Y)
        for i = 2, #ui.digits do DrawSprite(ui.digits[i]) end
        return
    end
    -- Neighbouring outlines overlap by one pixel.
    for i = 1, #text do width = width + PC.sprites[text:sub(i, i)][3] - 1 end
    local x = TEXT_RIGHT - width - 1
    for i = 1, #ui.digits do
        local c = i <= #text and text:sub(i, i) or nil
        DrawSprite(ui.digits[i], c, x, TEXT_Y)
        if c then x = x + PC.sprites[c][3] - 1 end
    end
end

local function DrawFill(amount, enemy, frameMs)
    local w = math.floor(BAR_W * math.max(0, math.min(1, amount)) + 0.5)
    local capW, capH = PC.sprites.CAP[3], PC.sprites.CAP[4]
    ui.fill:SetHidden(w < capW)
    -- The slanted end is drawn over the fill. A full bar has a square end.
    local capped = w >= capW and w < BAR_W
    DrawSprite(ui.cap, capped and (enemy and "CAP_HOT" or "CAP") or nil, BAR_X + w - capW, BAR_Y)
    if w < capW then return end
    -- Sliding the window backwards makes the energy flow to the right.
    local offset = FILL_LOOP - 1 - math.floor(now() / frameMs) % FILL_LOOP
    SetCoords(ui.fill, offset, enemy and 16 or 0, w, BAR_H, 512, 32)
    Place(ui.fill, BAR_X, BAR_Y, w, BAR_H)
end

local function Draw(state, word, text, fill, frameMs)
    local enemy = state == "enemy"
    DrawFill(fill, enemy, frameMs)
    DrawSprite(ui.word, word, TEXT_LEFT, TEXT_Y)
    DrawNumber(text)
    -- The frame flashes for a moment when it becomes ready.
    ui.flash:SetHidden(now() >= flashUntil)
end

local function Layout()
    local s = sv.scale
    ui.window:SetDimensions(PANEL_W * s, PANEL_H * s)
    ui.window:ClearAnchors()
    ui.window:SetAnchor(CENTER, GuiRoot, CENTER, sv.x, sv.y)
    Place(ui.trough, BAR_X, BAR_Y, BAR_W, BAR_H)
    Place(ui.frame, 0, FRAME_Y, 207, 34)
    Place(ui.flash, 0, FRAME_Y, 207, 34)
    Place(ui.title, 11, 0, 184, 17)
end

-- Keeps the whole widget on screen.
local function MoveTo(x, y)
    local maxX = math.max(0, (GuiRoot:GetWidth() - PANEL_W * sv.scale) / 2)
    local maxY = math.max(0, (GuiRoot:GetHeight() - PANEL_H * sv.scale) / 2)
    sv.x = math.max(-maxX, math.min(maxX, x))
    sv.y = math.max(-maxY, math.min(maxY, y))
    Layout()
end

------------------------------------------------------------------ timer loop
local ticking = false
local StartTicking

-- Rounded up to a tenth, so it never reads 0 early.
local function Format(ms)
    return string.format("%.1fs", math.ceil(ms / 100) / 10)
end

local function Tick()
    local t = now()
    if mineEnd > 0 and t >= mineEnd then
        mineEnd = 0
        flashUntil = t + 300
        if sv.sound and sv.showMine and (wearingSet or not sv.onlyWithSet) then
            PlaySound(SOUNDS.ABILITY_ULTIMATE_READY)
        end
    end
    local blastMs = sv.blast * 1000
    if enemyStart and t - enemyStart >= blastMs then enemyStart = nil end

    local showMine = sv.showMine and (wearingSet or not sv.onlyWithSet or testing)
    if enemyStart and (sv.showEnemy or testing) then
        local e = t - enemyStart
        if e < PULL_MS then
            Draw("enemy", "PULL", Format(PULL_MS - e), 1 - e / PULL_MS, 25)
        else
            Draw("enemy", "BLAST", Format(blastMs - e), (blastMs - e) / (blastMs - PULL_MS), 35)
        end
    elseif mineEnd > 0 and (showMine or moving) then
        local left = mineEnd - t
        Draw("cooldown", nil, Format(left), 1 - left / COOLDOWN_MS, 80)
    elseif moving or (showMine and (not sv.hideReady or t < flashUntil)) then
        Draw("ready", nil, "READY", 1, 50)
    else
        ui.root:SetHidden(true)
        if mineEnd == 0 and not enemyStart then
            testing = false
            ticking = false
            EVENT_MANAGER:UnregisterForUpdate(NAME)
        end
        return
    end
    if testing and mineEnd == 0 and not enemyStart then testing = false end
    ui.root:SetHidden(false)
end

StartTicking = function()
    if ticking then return end
    ticking = true
    EVENT_MANAGER:RegisterForUpdate(NAME, 50, Tick)
end

------------------------------------------------------------------ combat events
local function StartMine()
    local left = mineEnd - now()
    -- One Convergence fires several events. Only the first starts the cooldown.
    -- The last second is forgiving, in case lag stretched the previous one.
    if left > 1000 then return end
    mineEnd = now() + COOLDOWN_MS
    StartTicking()
end

local DAMAGE = {
    [ACTION_RESULT_DAMAGE] = true,
    [ACTION_RESULT_CRITICAL_DAMAGE] = true,
    [ACTION_RESULT_DAMAGE_SHIELDED] = true,
    [ACTION_RESULT_BLOCKED_DAMAGE] = true,
}
if ACTION_RESULT_PRECISE_DAMAGE then DAMAGE[ACTION_RESULT_PRECISE_DAMAGE] = true end
if ACTION_RESULT_WRECKING_DAMAGE then DAMAGE[ACTION_RESULT_WRECKING_DAMAGE] = true end

local function StartEnemy(source, result)
    if DAMAGE[result] then              -- it has already gone off
        if enemySource == source then enemyStart = nil end
        return
    end
    if enemyStart then return end       -- keep the one that lands first
    -- Leftover events from one that just exploded must not start a new count.
    if enemySource == source and now() - enemySeen < 8000 then return end
    enemyStart, enemySource, enemySeen = now(), source, now()
    StartTicking()
end

local function OnCombatEvent(_, result, isError, _, _, _, _, sourceType, _, targetType, _, _, _, _, sourceUnitId, _, abilityId)
    if isError then return end
    if debugOn then
        Say(string.format("id %d result %d source %d target %d", abilityId, result, sourceType, targetType))
    end
    if sourceType == COMBAT_UNIT_TYPE_PLAYER then
        StartMine()
    elseif targetType == COMBAT_UNIT_TYPE_PLAYER and sourceType ~= COMBAT_UNIT_TYPE_GROUP
        and sourceType ~= COMBAT_UNIT_TYPE_PLAYER_PET and sourceType ~= COMBAT_UNIT_TYPE_PLAYER_COMPANION then
        StartEnemy(sourceUnitId, result)
    end
end

-- Filtering by ability keeps this silent in big fights: the game only calls us
-- for Dark Convergence. Matching by name works in every language.
local function RegisterAbilities()
    local ids = { [KNOWN_ABILITY] = true }
    local wanted = GetAbilityName(KNOWN_ABILITY)
    if wanted and wanted ~= "" then
        for id = SCAN_FROM, SCAN_TO do
            if DoesAbilityExist(id) and GetAbilityName(id) == wanted then ids[id] = true end
        end
    end
    PC.abilityIds = ids
    for id in pairs(ids) do
        local key = NAME .. id
        EVENT_MANAGER:RegisterForEvent(key, EVENT_COMBAT_EVENT, OnCombatEvent)
        EVENT_MANAGER:AddFilterForEvent(key, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, id)
    end
end

------------------------------------------------------------------ gear check
local BODY = { EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2 }

local function PiecesIn(slot)
    local link = GetItemLink(BAG_WORN, slot, LINK_STYLE_DEFAULT)
    if not link or link == "" then return 0 end
    local _, _, _, _, _, setId = GetItemLinkSetInfo(link, false)
    if setId ~= SET_ID then return 0 end
    return GetItemLinkEquipType(link) == EQUIP_TYPE_TWO_HAND and 2 or 1
end

local function CheckGear()
    local body = 0
    for _, slot in ipairs(BODY) do body = body + PiecesIn(slot) end
    local front = PiecesIn(EQUIP_SLOT_MAIN_HAND) + PiecesIn(EQUIP_SLOT_OFF_HAND)
    local back = PiecesIn(EQUIP_SLOT_BACKUP_MAIN) + PiecesIn(EQUIP_SLOT_BACKUP_OFF)
    wearingSet = body + math.max(front, back) >= 5
    StartTicking()
end

------------------------------------------------------------------ moving it
local mover = {}

function mover:UpdateDirectionalInput(delta)
    local x, y = DIRECTIONAL_INPUT:GetXY(ZO_DI_LEFT_STICK)
    local dx, dy = DIRECTIONAL_INPUT:GetXY(ZO_DI_DPAD)
    local size = DIRECTIONAL_INPUT:GetY(ZO_DI_RIGHT_STICK)
    DIRECTIONAL_INPUT:ConsumeAll()
    if math.abs(size) > 0.2 then
        sv.scale = math.max(1, math.min(4, sv.scale + size * delta * 1.5))
    end
    MoveTo(sv.x + (x * 700 + dx * 60) * delta, sv.y - (y * 700 + dy * 60) * delta)
end

local moveScene
local moveButtons = {
    alignment = KEYBIND_STRIP_ALIGN_LEFT,
    { name = "Done", keybind = "UI_SHORTCUT_PRIMARY", callback = function() SCENE_MANAGER:HideCurrentScene() end },
    { name = "Back", keybind = "UI_SHORTCUT_NEGATIVE", callback = function() SCENE_MANAGER:HideCurrentScene() end },
    { name = "Reset", keybind = "UI_SHORTCUT_SECONDARY", callback = function()
        sv.scale = DEFAULTS.scale
        MoveTo(DEFAULTS.x, DEFAULTS.y)
    end },
}

local function SetMoving(on)
    moving = on
    ui.hint:SetHidden(not on)
    ui.window:SetMouseEnabled(on)
    ui.window:SetMovable(on)
    StartTicking()
end

local function CreateMoveScene(fragment)
    moveScene = ZO_Scene:New(NAME .. "Move", SCENE_MANAGER)
    moveScene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    moveScene:AddFragment(fragment)
    moveScene:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_SHOWING then
            KEYBIND_STRIP:RemoveDefaultExit()
            KEYBIND_STRIP:AddKeybindButtonGroup(moveButtons)
            ui.hint:SetText("Left stick: move     D-pad: nudge     Right stick up/down: size")
            DIRECTIONAL_INPUT:Activate(mover, ui.window)
            SetMoving(true)
        elseif state == SCENE_HIDING then
            DIRECTIONAL_INPUT:Deactivate(mover)
            KEYBIND_STRIP:RemoveKeybindButtonGroup(moveButtons)
            KEYBIND_STRIP:RestoreDefaultExit()
            SetMoving(false)
        end
    end)
end

function PC.Move()
    if IsInGamepadPreferredMode() then
        SCENE_MANAGER:Push(NAME .. "Move")
    else                                -- PC with a mouse: unlock, drag, lock
        ui.hint:SetText("Drag me. Type /pixelcon move again to lock.")
        SetMoving(not moving)
    end
end

function PC.Test()
    testing = true
    enemyStart, enemySource = now(), "test"
    mineEnd = now() + 12000
    StartTicking()
end

------------------------------------------------------------------ settings menu
local function BuildSettings()
    local lib = LibHarvensAddonSettings
    if not lib then return end
    local panel = lib:AddAddon("Pixel Convergence", { allowDefaults = true, allowRefresh = true })
    if not panel then return end

    local function Check(key, label, tooltip)
        panel:AddSetting({ type = lib.ST_CHECKBOX, label = label, tooltip = tooltip, default = DEFAULTS[key],
            getFunction = function() return sv[key] end,
            setFunction = function(v) sv[key] = v StartTicking() end })
    end
    local function Slider(key, label, tooltip, min, max, step, format, set)
        panel:AddSetting({ type = lib.ST_SLIDER, label = label, tooltip = tooltip, default = DEFAULTS[key],
            min = min, max = max, step = step, format = format,
            getFunction = function() return sv[key] end, setFunction = set })
    end
    local function Button(label, text, tooltip, fn)
        panel:AddSetting({ type = lib.ST_BUTTON, label = label, buttonText = text, tooltip = tooltip, clickHandler = fn })
    end
    local function Section(label) panel:AddSetting({ type = lib.ST_SECTION, label = label }) end

    Section("Position")
    Button("Move the timer", "Move", "Move it with the left stick, resize it with the right stick.", PC.Move)
    Slider("scale", "Size", "How big the bar is.", 1, 4, 0.25, "%.2f", function(v) sv.scale = v MoveTo(sv.x, sv.y) end)
    Slider("x", "Left / right", "0 is the middle of the screen.", -1200, 1200, 5, "%d", function(v) MoveTo(v, sv.y) end)
    Slider("y", "Up / down", "0 is the middle of the screen.", -700, 700, 5, "%d", function(v) MoveTo(sv.x, v) end)

    Section("My Dark Convergence")
    Check("showMine", "Show my cooldown", "Counts down the 25 seconds until yours can fire again.")
    Check("onlyWithSet", "Only when wearing the set", "Hides your cooldown unless 5 pieces are equipped.")
    Check("hideReady", "Hide when ready", "Only shows the timer while it is counting.")
    Check("sound", "Sound when ready", "Plays a sound when the cooldown finishes.")

    Section("Enemy Dark Convergence")
    Check("showEnemy", "Show pull and blast countdown", "Appears when an enemy Dark Convergence catches you.")
    Slider("blast", "Blast time (seconds)", "Time from the area appearing to the explosion. Raise or lower it if the countdown looks off.",
        3, 6, 0.1, "%.1f", function(v) sv.blast = v end)

    Section("Test")
    Button("Preview both timers", "Test", "Close the menu after pressing this to watch it.", PC.Test)
end

local function OnSlash(arg)
    arg = (arg or ""):lower():gsub("%s+", "")
    if arg == "move" then PC.Move()
    elseif arg == "test" then PC.Test()
    elseif arg == "reset" then sv.scale = DEFAULTS.scale MoveTo(DEFAULTS.x, DEFAULTS.y)
    elseif arg == "debug" then
        debugOn = not debugOn
        Say("debug " .. (debugOn and "on" or "off"))
        for id in pairs(PC.abilityIds) do Say("watching ability " .. id) end
    else Say("/pixelcon move, test, reset or debug") end
end

------------------------------------------------------------------ start-up
local function BuildUI()
    ui.window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Window")
    ui.window:SetClampedToScreen(true)
    ui.window:SetHidden(true)
    ui.window:SetHandler("OnMoveStop", function(self)
        local cx, cy = self:GetCenter()
        local gx, gy = GuiRoot:GetCenter()
        MoveTo(cx - gx, cy - gy)
    end)
    -- The scene shows and hides the window. The timer shows and hides the root.
    ui.root = WINDOW_MANAGER:CreateControl(nil, ui.window, CT_CONTROL)
    ui.root:SetAnchorFill(ui.window)
    ui.root:SetHidden(true)

    local function Layer(file, level)
        local t = NewTexture(file)
        t:SetDrawLevel(level)
        return t
    end
    -- Back to front: empty bar, energy, slanted end, frame, title, text.
    ui.trough = Layer("frame.dds", 1)
    SetCoords(ui.trough, 0, 52, BAR_W, BAR_H, 256, 64)
    ui.fill = Layer("fill.dds", 2)
    ui.cap = Layer("glyphs.dds", 3)
    ui.frame = Layer("frame.dds", 4)
    SetCoords(ui.frame, 0, 0, 207, 34, 256, 64)
    ui.flash = Layer("frame.dds", 5)
    SetCoords(ui.flash, 0, 0, 207, 34, 256, 64)
    ui.flash:SetBlendMode(TEX_BLEND_MODE_ADD)
    ui.flash:SetHidden(true)
    ui.title = Layer("frame.dds", 6)
    SetCoords(ui.title, 0, 34, 184, 17, 256, 64)
    ui.word = Layer("glyphs.dds", 7)
    ui.digits = {}
    for i = 1, 5 do ui.digits[i] = Layer("glyphs.dds", 7) end

    ui.hint = WINDOW_MANAGER:CreateControl(nil, ui.window, CT_LABEL)
    ui.hint:SetFont("ZoFontGamepad22")
    ui.hint:SetAnchor(BOTTOM, ui.window, TOP, 0, -8)
    ui.hint:SetHidden(true)
    MoveTo(sv.x, sv.y)
end

local function OnLoaded(_, addonName)
    if addonName ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("PixelConvergence_SV", 1, nil, DEFAULTS)

    BuildUI()
    local fragment = ZO_SimpleSceneFragment:New(ui.window)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    CreateMoveScene(fragment)
    RegisterAbilities()
    BuildSettings()
    SLASH_COMMANDS["/pixelcon"] = OnSlash

    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        enemyStart = nil
        CheckGear()
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, CheckGear)
    EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)

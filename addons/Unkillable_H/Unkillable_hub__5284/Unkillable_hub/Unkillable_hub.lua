-- Unkillable_hub 2.1.1
local NAME = "Unkillable_hub"
local TEX = "Unkillable_hub/textures/"
local WM = WINDOW_MANAGER
local EM = EVENT_MANAGER

-- Medidas em pixels da imagem de referencia, convertidas para a tela por K.
local K, OX, OY = 0.45, 210, 236
local ULT_SLOT = 8
local SEETHING_ID = 122658

local DEFAULTS = {
    x = 30, y = -320, scale = 1, locked = true,
    numbers = true, percent = true, potion = true, hideDefault = true,
    swap = false, keys = 1, combatOnly = false, autoKeys = true, hideButtons = true,
    healthColor = 1, magickaColor = 1, staminaColor = 1,
}

local KEYS = { {"L1","L2"}, {"L1","R1"}, {"R1","R2"}, {"LB","RB"}, {"LB","LT"}, {"R",false} }

local COLORS = {
    { "Original" },
    { "Green", 0.3, 1, 0.1 }, { "Purple", 0.55, 0.1, 1 }, { "Blue", 0.1, 0.55, 1 },
    { "Red", 1, 0.1, 0.05 }, { "Gold", 1, 0.75, 0.15 }, { "Cyan", 0.1, 0.95, 0.95 },
    { "Pink", 1, 0.3, 0.7 }, { "Orange", 1, 0.5, 0.05 },
}

local sv, root, fragment, config
local bars, segments, keyUI, configRows = {}, {}, {}, {}
local diskFill, glows, ultText, potionIcon, potionText = nil, {}, nil, nil, nil
local ring = {}
local potionFlask

local function S(v) return v * K end

local function Place(control, parent, x, y, w, h)
    control:SetDimensions(S(w), S(h))
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, S(x - OX), S(y - OY))
end

local function Tex(id, file, x, y, w, h, level)
    local c = WM:CreateControl(NAME .. id, root, CT_TEXTURE)
    Place(c, root, x, y, w, h)
    c:SetTexture(TEX .. file .. ".dds")
    c:SetDrawLayer(DL_CONTROLS)
    c:SetDrawLevel(level)
    return c
end

local function Text(id, x, y, w, h, size, level)
    local c = WM:CreateControl(NAME .. id, root, CT_LABEL)
    Place(c, root, x, y, w, h)
    c:SetFont(string.format("$(BOLD_FONT)|%d|soft-shadow-thin", size))
    c:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    c:SetColor(1, 1, 1, 1)
    c:SetDrawLayer(DL_TEXT)
    c:SetDrawLevel(level)
    return c
end

-- 40123 -> "40.123"
local function Format(n)
    local s = tostring(math.floor(n or 0))
    local r = s:reverse():gsub("(%d%d%d)", "%1.")
    r = r:reverse():gsub("^%.", "")
    return r
end

local function UpdateBar(powerType, current, maximum)
    local bar = bars[powerType]
    if not bar then return end
    local fraction = 0
    if maximum and maximum > 0 then fraction = math.min(current / maximum, 1) end
    bar.current, bar.maximum = current, maximum
    bar.fill:SetDimensions(S(bar.width) * fraction, S(bar.height))
    bar.fill:SetTextureCoords(0, fraction, 0, 1)
    bar.fill:SetHidden(fraction <= 0)
    local text = string.format("%s / %s", Format(current), Format(maximum))
    if sv.percent then
        text = string.format("%s (%d%%)", text, math.floor(fraction * 100 + 0.5))
    end
    bar.text:SetText(text)
    bar.text:SetHidden(not sv.numbers)
end

local function UltimateCost()
    local ok, cost = pcall(GetSlotAbilityCost, ULT_SLOT, COMBAT_MECHANIC_FLAGS_ULTIMATE, GetActiveHotbarCategory())
    if ok and cost and cost > 0 then return cost end
    return 500
end

local function UpdateUltimate()
    local current = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE) or 0
    local fraction = math.min(current / UltimateCost(), 1)
    -- o vermelho vivo sobe de baixo para cima
    local d = 296
    diskFill:ClearAnchors()
    diskFill:SetAnchor(BOTTOMLEFT, root, TOPLEFT, S(590 - d / 2 - OX), S(420 + d / 2 - OY))
    diskFill:SetDimensions(S(d), S(d) * fraction)
    diskFill:SetTextureCoords(ring.u0, ring.u1, ring.v1 - (ring.v1 - ring.v0) * fraction, ring.v1)
    diskFill:SetHidden(fraction <= 0)
    for _, glow in ipairs(glows) do glow:SetAlpha(fraction >= 1 and 1 or 0.4) end
    ultText:SetText(tostring(current))
    ultText:SetHidden(not sv.numbers)
end

local function UpdateFury()
    local stacks = 0
    for i = 1, GetNumBuffs("player") do
        local name, _, _, _, count, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", i)
        if abilityId == SEETHING_ID or zo_strformat("<<1>>", name) == "Seething Fury" then
            stacks = math.max(stacks, math.max(count or 0, 1))
        end
    end
    for i = 1, 3 do segments[i]:SetAlpha(i <= stacks and 1 or 0.18) end
end

-- cor pelo nome da pocao (cliente em ingles); a ordem importa
local POTION_COLORS = {
    { "weapon power", 1, 0.5, 0.1 }, { "spell power", 0.65, 0.3, 1 },
    { "weapon crit", 1, 0.8, 0.15 }, { "spell crit", 0.3, 0.85, 1 },
    { "health", 1, 0.15, 0.12 }, { "magicka", 0.2, 0.45, 1 }, { "stamina", 0.25, 0.95, 0.2 },
    { "ravage", 0.6, 0.1, 0.2 }, { "armor", 0.75, 0.75, 0.8 }, { "resist", 0.75, 0.75, 0.8 },
    { "speed", 0.2, 0.95, 0.8 }, { "invisib", 0.45, 0.45, 0.6 }, { "detection", 1, 0.95, 0.45 },
    { "immovab", 0.8, 0.55, 0.25 }, { "unstoppable", 0.8, 0.55, 0.25 },
}

local function PotionColor(slot)
    local link = GetSlotItemLink(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
    local name = zo_strlower(GetItemLinkName(link) or "")
    for _, entry in ipairs(POTION_COLORS) do
        if name:find(entry[1], 1, true) then return entry[2], entry[3], entry[4] end
    end
    return 0.55, 0.55, 0.55 -- vazio ou nao reconhecido
end

local function UpdatePotion()
    local slot = GetCurrentQuickslot()
    local count = GetSlotItemCount(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL) or 0
    potionIcon:SetHidden(not sv.potion)
    potionText:SetHidden(not sv.potion)
    potionText:SetText(tostring(count))
    local r, g, b = PotionColor(slot)
    potionIcon:SetColor(r, g, b, 1)
    potionFlask:SetHidden(not sv.potion)
end

local function UpdateAll()
    for powerType in pairs(bars) do
        local current, maximum = GetUnitPower("player", powerType)
        UpdateBar(powerType, current, maximum)
    end
    UpdateUltimate()
    UpdateFury()
    UpdatePotion()
end

-- Automatico: L1+L2 no controle, R no teclado. Manual: o que foi escolhido no menu.
local function CurrentKeys()
    if sv.autoKeys then
        return IsInGamepadPreferredMode() and { "L1", "L2" } or { "R", false }
    end
    return KEYS[sv.keys] or KEYS[1]
end

local function ApplyStyle()
    local list = {
        { COMBAT_MECHANIC_FLAGS_HEALTH, "bar_health", sv.healthColor },
        { COMBAT_MECHANIC_FLAGS_MAGICKA, "bar_magicka", sv.magickaColor },
        { COMBAT_MECHANIC_FLAGS_STAMINA, "bar_stamina", sv.staminaColor },
    }
    for _, item in ipairs(list) do
        local color = COLORS[item[3]] or COLORS[1]
        local fill = bars[item[1]].fill
        fill:SetTexture(TEX .. (color[2] and "bar_gray" or item[2]) .. ".dds")
        fill:SetColor(color[2] or 1, color[3] or 1, color[4] or 1, 1)
    end
    local keys = CurrentKeys()
    keyUI[1].label:SetText(keys[1])
    keyUI[2].label:SetText(keys[2] or "")
    keyUI[2].label:SetHidden(not keys[2])
    keyUI[2].badge:SetHidden(not keys[2])
    keyUI[2].glow:SetHidden(not keys[2])
    for _, part in ipairs(keyUI.plus) do part:SetHidden(not keys[2]) end
end

local function ApplyPosition()
    root:ClearAnchors()
    root:SetAnchor(BOTTOMLEFT, GuiRoot, BOTTOMLEFT, sv.x, sv.y)
    root:SetScale(sv.scale)
    root:SetMovable(not sv.locked)
end

local function ApplyDefaultBars()
    for _, n in ipairs({ "ZO_PlayerAttributeHealth", "ZO_PlayerAttributeMagicka", "ZO_PlayerAttributeStamina" }) do
        local c = GetControl(n)
        if c then c:SetHidden(sv.hideDefault) end
    end
end

local function ApplyVisibility()
    -- com a HUD solta ela fica visivel para poder ser arrastada
    local hide = sv.combatOnly and sv.locked and not IsUnitInCombat("player")
    fragment:SetHiddenForReason("combat", hide)
end

-- esconde so o botao de ultimate e o quickslot da barra do jogo (as skills ficam).
-- Usa transparencia porque o jogo chama SetHidden nesses botoes e nao mexe no alpha.
local function ApplyDefaultButtons()
    local ultimate = ZO_ActionBar_GetButton(ULT_SLOT)
    if ultimate then ultimate.slot:SetAlpha(sv.hideButtons and 0 or 1) end
    local quickslot = ZO_ActionBar_GetButton(GetCurrentQuickslot(), HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
    -- se a pocao do addon estiver desligada, a do jogo continua visivel
    if quickslot then quickslot.slot:SetAlpha(sv.hideButtons and sv.potion and 0 or 1) end
end

local function CreateHUD()
    root = WM:CreateTopLevelWindow(NAME .. "Root")
    root:SetDimensions(S(1520), S(420))
    root:SetMouseEnabled(true) -- a engrenagem precisa receber cliques
    root:SetClampedToScreen(true)
    root:SetDrawTier(DT_MEDIUM)
    root:SetHandler("OnMoveStop", function()
        sv.x = root:GetLeft()
        sv.y = root:GetBottom() - GuiRoot:GetHeight()
    end)

    local rows = {
        { COMBAT_MECHANIC_FLAGS_HEALTH, "Health", "bar_health", 329, 44, 1002, 16 },
        { COMBAT_MECHANIC_FLAGS_MAGICKA, "Magicka", "bar_magicka", 377, 44, 1002, 16 },
        { COMBAT_MECHANIC_FLAGS_STAMINA, "Stamina", "bar_stamina", 425, 44, 1002, 16 },
    }
    if sv.swap then rows[2][4], rows[3][4] = rows[3][4], rows[2][4] end
    for _, r in ipairs(rows) do
        local powerType, id, file, y, height, width, font = unpack(r)
        local back = Tex(id .. "Back", "white", 720, y - 2, width + 4, height + 4, 1)
        back:SetColor(0.03, 0.03, 0.05, 0.85)
        bars[powerType] = {
            fill = Tex(id .. "Fill", file, 720, y, width, height, 2),
            text = Text(id .. "Text", 850, y - 4, 774, height + 8, font, 3),
            width = width, height = height,
        }
    end

    for i, x in ipairs({ 751, 1002, 1243 }) do
        local back = Tex("FuryBack" .. i, "white", x - 2, 475, 219, 37, 1)
        back:SetColor(0.1, 0, 0, 0.7)
        segments[i] = Tex("Fury" .. i, "bar_fury", x, 477, 215, 33, 2)
    end

    -- coordenadas da textura do disco (mesmo recorte do anel: 383,236 - 783,612)
    ring.u0, ring.u1 = (442 - 383) / 400, (738 - 383) / 400
    ring.v0, ring.v1 = (272 - 236) / 376, (568 - 236) / 376
    local dark = Tex("DiskBack", "disk", 383, 236, 400, 376, 4)
    dark:SetColor(0.3, 0.3, 0.3, 1)
    diskFill = Tex("DiskFill", "disk", 442, 272, 296, 296, 5)
    Tex("Symbol", "symbol", 383, 236, 400, 376, 6)
    Tex("Ring", "ring", 383, 236, 400, 376, 7)
    ultText = Text("Ultimate", 530, 525, 120, 40, 14, 8)

    potionIcon = Tex("Potion", "potion_frame", 212, 310, 160, 158, 4)
    potionFlask = Tex("Flask", "potion_flask", 212, 310, 160, 158, 5)
    potionText = Text("PotionCount", 300, 305, 90, 46, 16, 6)

    local gear = Tex("Gear", "gear", 745, 546, 90, 90, 6)
    gear:SetMouseEnabled(true)
    gear:SetHandler("OnMouseUp", function(_, button, inside)
        if inside and button == MOUSE_BUTTON_INDEX_LEFT then
            config:SetHidden(not config:IsHidden())
        end
    end)

    for i, x in ipairs({ 858, 1010 }) do
        keyUI[i] = {
            glow = Tex("Glow" .. i, "glow", x, 540, 108, 108, 3),
            badge = Tex("Badge" .. i, "badge", x, 540, 108, 108, 4),
            label = Text("Key" .. i, x, 540, 108, 108, 18, 5),
        }
        keyUI[i].label:SetColor(0.06, 0.06, 0.06, 1)
        keyUI[i].label:SetFont("$(BOLD_FONT)|18")
        glows[i] = keyUI[i].glow
    end
    keyUI.plus = { Tex("PlusH", "white", 973, 591, 30, 6, 4), Tex("PlusV", "white", 985, 579, 6, 30, 4) }

    fragment = ZO_HUDFadeSceneFragment:New(root)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

local function OnOff(v) return v and "On" or "Off" end
local function Cycle(key, n, dir) sv[key] = (sv[key] - 1 + dir) % n + 1 end

local function ColorOption(title, key)
    return { title, function() return COLORS[sv[key]][1] end,
        function(dir) Cycle(key, #COLORS, dir); ApplyStyle() end, color = key }
end

local function Toggle(title, key, apply)
    return { title, function() return OnOff(sv[key]) end,
        function() sv[key] = not sv[key]; apply() end }
end

-- cores mostradas na amostra quando a opcao e "Original"
local ORIGINAL = { healthColor = { 0.3, 0.8, 0.1 }, magickaColor = { 0.35, 0.05, 0.65 }, staminaColor = { 0.05, 0.5, 0.95 } }

local OPTIONS = {
    { "Size", function() return string.format("%d%%", math.floor(sv.scale * 100 + 0.5)) end,
        function(dir) sv.scale = math.max(0.6, math.min(1.6, sv.scale + 0.1 * dir)); ApplyPosition() end },
    { "Move HUD", function() return sv.locked and "Locked" or "Unlocked" end,
        function() sv.locked = not sv.locked; ApplyPosition(); ApplyVisibility() end },
    { "Show HUD", function() return sv.combatOnly and "Only in combat" or "Always" end,
        function() sv.combatOnly = not sv.combatOnly; ApplyVisibility() end },
    ColorOption("Health color", "healthColor"),
    ColorOption("Magicka color", "magickaColor"),
    ColorOption("Stamina color", "staminaColor"),
    Toggle("Numbers", "numbers", UpdateAll),
    Toggle("Percentage", "percent", UpdateAll),
    Toggle("Potion", "potion", function() UpdatePotion(); ApplyDefaultButtons() end),
    Toggle("Hide default bars", "hideDefault", ApplyDefaultBars),
    Toggle("Hide default ult/potion", "hideButtons", function() ApplyDefaultButtons() end),
    Toggle("Auto button labels", "autoKeys", function() ApplyStyle() end),
    { "Button labels", function() local k = CurrentKeys(); return k[2] and (k[1] .. "+" .. k[2]) or k[1] end,
        function(dir) sv.autoKeys = false; Cycle("keys", #KEYS, dir); ApplyStyle() end },
    { "Magicka/Stamina", function() return sv.swap and "Stamina on top" or "Magicka on top" end,
        function() sv.swap = not sv.swap; ReloadUI() end },
}

local function RefreshConfig()
    for i, row in ipairs(configRows) do
        local option = OPTIONS[i]
        row.value:SetText(option[2]())
        if row.swatch then
            local color = COLORS[sv[option.color]]
            local rgb = color[2] and { color[2], color[3], color[4] } or ORIGINAL[option.color]
            row.swatch:SetCenterColor(rgb[1], rgb[2], rgb[3], 1)
        end
    end
end

local function Box(id, x, y, w, h, r, g, b)
    local c = WM:CreateControl(NAME .. id, config, CT_BACKDROP)
    c:SetDimensions(w, h)
    c:SetAnchor(TOPLEFT, config, TOPLEFT, x, y)
    c:SetCenterColor(r, g, b, 1)
    c:SetEdgeColor(0.75, 0.6, 0.35, 1)
    c:SetEdgeTexture("", 1, 1, 1)
    c:SetDrawLevel(2)
    return c
end

local function Label(id, x, y, w, h, text, align)
    local c = WM:CreateControl(NAME .. id, config, CT_LABEL)
    c:SetDimensions(w, h)
    c:SetAnchor(TOPLEFT, config, TOPLEFT, x, y)
    c:SetFont("ZoFontGameBold")
    c:SetColor(0.95, 0.92, 0.84, 1)
    c:SetHorizontalAlignment(align or TEXT_ALIGN_CENTER)
    c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    c:SetText(text)
    c:SetDrawLevel(3)
    return c
end

local function Button(id, x, y, w, text, onClick)
    local box = Box(id, x, y, w, 26, 0.3, 0.07, 0.05)
    Label(id .. "Text", x, y, w, 26, text)
    box:SetMouseEnabled(true)
    box:SetHandler("OnMouseUp", function(_, button, inside)
        if inside and button == MOUSE_BUTTON_INDEX_LEFT then onClick() end
    end)
end

local function CreateConfig()
    config = WM:CreateTopLevelWindow(NAME .. "Config")
    config:SetDimensions(500, 106 + 34 * #OPTIONS)
    config:SetAnchor(RIGHT, GuiRoot, RIGHT, -40, 0)
    config:SetMouseEnabled(true)
    config:SetMovable(true)
    config:SetClampedToScreen(true)
    config:SetDrawTier(DT_HIGH)
    config:SetHidden(true)

    local back = WM:CreateControl(NAME .. "ConfigBack", config, CT_BACKDROP)
    back:SetAnchorFill(config)
    back:SetCenterColor(0.04, 0.04, 0.04, 0.96)
    back:SetEdgeColor(0.6, 0.1, 0.05, 1)
    back:SetEdgeTexture("", 1, 1, 2)

    Label("ConfigTitle", 20, 10, 460, 30, "Unkillable_hub")
    Button("ConfigX", 456, 12, 30, "X", function() config:SetHidden(true) end)

    for i, option in ipairs(OPTIONS) do
        local y = 52 + 34 * (i - 1)
        local id = "Option" .. i
        Label(id .. "Name", 20, y, 200, 26, option[1], TEXT_ALIGN_LEFT)
        Button(id .. "Prev", 236, y, 34, "<", function() option[3](-1); RefreshConfig() end)
        configRows[i] = { value = Label(id .. "Value", 276, y, 160, 26, "") }
        if option.color then configRows[i].swatch = Box(id .. "Swatch", 280, y + 6, 14, 14, 1, 1, 1) end
        Button(id .. "Next", 442, y, 34, ">", function() option[3](1); RefreshConfig() end)
    end

    Button("ConfigReset", 90, 62 + 34 * #OPTIONS, 150, "Reset", function()
        for key, value in pairs(DEFAULTS) do
            if key ~= "swap" then sv[key] = value end
        end
        ApplyStyle(); ApplyPosition(); ApplyVisibility(); ApplyDefaultBars(); ApplyDefaultButtons(); UpdateAll(); RefreshConfig()
    end)
    Button("ConfigClose", 260, 62 + 34 * #OPTIONS, 150, "Close", function() config:SetHidden(true) end)
    RefreshConfig()
end

local function Command(text)
    text = zo_strlower(text or "")
    if text == "reset" then
        sv.x, sv.y, sv.scale = DEFAULTS.x, DEFAULTS.y, DEFAULTS.scale
        ApplyPosition()
    elseif text == "lock" then
        sv.locked = not sv.locked
        ApplyPosition()
        ApplyVisibility()
        d(sv.locked and "HUD locked." or "HUD unlocked: show the cursor and drag it.")
    elseif text == "debug" then
        -- diagnostico: versao, pasta instalada e tamanho de cada textura carregada
        d("Unkillable_hub 2.1.1")
        local manager = GetAddOnManager()
        for i = 1, manager:GetNumAddOns() do
            if manager:GetAddOnInfo(i) == NAME then d("Folder: " .. manager:GetAddOnRootDirectoryPath(i)) end
        end
        for _, name in ipairs({ "white", "ring", "gear", "bar_health" }) do
            local probe = GetControl(NAME .. "Probe" .. name) or WM:CreateControl(NAME .. "Probe" .. name, root, CT_TEXTURE)
            probe:SetHidden(true)
            probe:SetTexture(TEX .. name .. ".dds")
            zo_callLater(function()
                local w, h = probe:GetTextureFileDimensions()
                d(string.format("%s: %d x %d", name, w, h))
            end, 1000)
        end
    elseif text == "buffs" then
        for i = 1, GetNumBuffs("player") do
            local name, _, _, _, count, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", i)
            d(string.format("%s | id %d | stacks %d", name, abilityId, count))
        end
    else
        config:SetHidden(not config:IsHidden())
        RefreshConfig()
        SCENE_MANAGER:SetInUIMode(not config:IsHidden())
    end
    if config and not config:IsHidden() then RefreshConfig() end
end

local function OnLoaded(_, addon)
    if addon ~= NAME then return end
    EM:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("Unkillable_hub_SV", 3, nil, DEFAULTS, GetWorldName())

    CreateHUD()
    CreateConfig()
    ApplyStyle()
    ApplyPosition()
    ApplyDefaultBars()
    ApplyDefaultButtons()
    ApplyVisibility()
    EM:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, ApplyVisibility)
    EM:RegisterForEvent(NAME, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function()
        ApplyStyle(); ApplyDefaultButtons(); RefreshConfig()
    end)

    EM:RegisterForEvent(NAME, EVENT_POWER_UPDATE, function(_, _, _, powerType, current, maximum)
        if powerType == COMBAT_MECHANIC_FLAGS_ULTIMATE then
            UpdateUltimate()
        else
            UpdateBar(powerType, current, maximum)
        end
    end)
    EM:AddFilterForEvent(NAME, EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
    EM:RegisterForEvent(NAME, EVENT_EFFECT_CHANGED, UpdateFury)
    EM:AddFilterForEvent(NAME, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    EM:RegisterForEvent(NAME, EVENT_ACTIVE_QUICKSLOT_CHANGED, UpdatePotion)
    EM:RegisterForEvent(NAME, EVENT_HOTBAR_SLOT_UPDATED, function() UpdatePotion(); UpdateUltimate() end)
    EM:RegisterForEvent(NAME, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, UpdateUltimate)
    EM:RegisterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, UpdatePotion)
    EM:AddFilterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
    EM:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function() UpdateAll(); ApplyDefaultBars(); ApplyDefaultButtons(); ApplyVisibility() end)

    SLASH_COMMANDS["/uh"] = Command
    SLASH_COMMANDS["/unkillablehub"] = Command
end

EM:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)

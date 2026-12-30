local L = RaidTools.L
local ZO_SavedVars = RaidTools.SavedVars
local LibAddonMenu2 = LibAddonMenu2 and RaidTools.LAM("CrownCompass")
local EVENT_MANAGER = RaidTools.Events("CrownCompass", "CrownCompass")
local NAME = "CrownCompass"

-- bearing is counter-clockwise from north, the same direction as the camera heading
local SIDES = {
    { key = "n", bearing = 0 },
    { key = "w", bearing = math.pi / 2 },
    { key = "s", bearing = math.pi },
    { key = "e", bearing = -math.pi / 2 },
}
local FONTS = { "thin", "regular", "bold", "serif" }
local FONT_NAMES = { "Тонкий", "Обычный", "Жирный", "С засечками" }
local RINGS = { "none", "ringthin", "ringbold", "ringdash" }
local RING_NAMES = { "Нет", "Тонкое", "Плотное", "Пунктирное" }
local MARKS = { "tick", "dot" }
local MARK_NAMES = { "Чёрточки", "Точки" }
local COUNTS = { 0, 4, 12, 20, 36 }
local COUNT_NAMES = { "Нет", "Только между сторонами", "Редко", "Средне", "Часто" }
local WHEN = { "always", "combat", "peace" }
local WHEN_NAMES = { "Всегда", "Только в бою", "Только вне боя" }
local POSES = { "flat", "stand" }
local POSE_NAMES = { "Лежат на земле", "Стоят вертикально" }
local TURNS = { "out", "camera" }
local TURN_NAMES = { "Верхом от персонажа", "Всегда читаются с камеры" }

local ARROWS = { "chevron", "double", "triple", "classic", "triangle", "needle", "dart", "crowned", "drop", "diamond" }
local ARROW_NAMES = { "Галочка", "Двойная галочка", "Тройная галочка", "Классическая", "Треугольник",
    "Игла", "Навигатор", "С короной", "Капля", "Ромб" }

local defaults = {
    hideNames = false,   -- location names under the game compass
    hideGameFrame = false, hideGameCompass = false,
    hud = {
        preset = "Минимализм", enabled = true, when = "always",
        lettersOn = true, ringOn = true, marksOn = true,
        n = true, e = true, s = true, w = true,
        font = "regular", size = 18, northScale = 1.15, upright = true, shadow = true,
        radius = 80, squash = 1, offsetX = 0, offsetY = 0,
        color = { 1, 1, 1 }, northColor = { 1, 0.3, 0.25 }, opacity = 0.85, backOpacity = 0.4, frontScale = 1,
        ring = "ringthin", ringColor = { 1, 1, 1 }, ringOpacity = 0.25,
        count = 12, mark = "tick", markSize = 10, markOpacity = 0.4,
        pointer = false, pointerSize = 12,
        arrow = true, aShape = "chevron", aSize = 34, aWidth = 1, aRadius = 110,
        aColor = { 1, 0.8, 0.2 }, aByDistance = false, aFarColor = { 1, 0.25, 0.2 }, aFar = 60,
        aOpacity = 0.95, aShadow = true, aPulse = 0, aCount = 1, aSpacing = 14, aRun = 0,
        aHideNear = 4, aFade = 10, aLookStart = 45, aLookEnd = 10, aLookFrom = 0, aLookNear = false, aDistance = false, aTextSize = 16,
        aSizeByDistance = false, aFarSize = 56, aSizeFar = 60,
    },
    ground = {
        preset = "Минимализм", enabled = false, when = "always",
        lettersOn = true, ringOn = true, marksOn = true,
        n = true, e = true, s = true, w = true,
        font = "regular", size = 0.9, northScale = 1.25, pose = "flat", turn = "out",
        radius = 4, height = 0.1, throughWalls = true, flip = false, mirror = false,
        color = { 1, 1, 1 }, northColor = { 1, 0.3, 0.25 }, opacity = 0.85, backOpacity = 0.6,
        ring = "none", ringColor = { 1, 1, 1 }, ringOpacity = 0.3,
        count = 0, mark = "dot", markSize = 0.35, markOpacity = 0.5,
        arrow = false, aShape = "chevron", aSize = 1.2, aWidth = 1, aRadius = 2.5, aHeight = 0.1,
        aColor = { 1, 0.8, 0.2 }, aByDistance = false, aFarColor = { 1, 0.25, 0.2 }, aFar = 60,
        aOpacity = 0.95, aPulse = 0, aCount = 1, aSpacing = 0.8, aRun = 0,
        aHideNear = 4, aFade = 10, aLookStart = 45, aLookEnd = 10, aLookFrom = 0, aLookNear = false,
        aSizeByDistance = false, aFarSize = 2, aSizeFar = 60,
    },
}

-- every preset of one tab sets the same keys, so switching leaves nothing behind
local PRESET_NAMES = {
    hud = { "Минимализм", "Только буквы", "Только север", "Прибор" },
    ground = { "Минимализм", "Круг", "Стоячие буквы", "Широкий" },
}
local function hudPreset(font, radius, size, ring, count, e, s, w, pointer)
    return { font = font, radius = radius, size = size, ring = ring, count = count,
        n = true, e = e, s = s, w = w, pointer = pointer }
end
local function groundPreset(radius, size, pose, ring, count)
    return { radius = radius, size = size, pose = pose, ring = ring, count = count }
end
local PRESETS = {
    hud = {
        ["Минимализм"] = hudPreset("regular", 80, 18, "ringthin", 12, true, true, true, false),
        ["Только буквы"] = hudPreset("thin", 70, 16, "none", 0, true, true, true, false),
        ["Только север"] = hudPreset("bold", 60, 16, "none", 0, false, false, false, false),
        ["Прибор"] = hudPreset("regular", 130, 20, "ringthin", 36, true, true, true, true),
    },
    ground = {
        ["Минимализм"] = groundPreset(4, 0.9, "flat", "none", 0),
        ["Круг"] = groundPreset(5, 1, "flat", "ringthin", 12),
        ["Стоячие буквы"] = groundPreset(5, 0.7, "stand", "none", 4),
        ["Широкий"] = groundPreset(12, 2.2, "flat", "ringdash", 0),
    },
}

local sv, hudWindow, worldWindow
local hud, ground = {}, {}
local preview            -- fake leader for the preview and /compass test
local menuFragment       -- показывает стрелку поверх меню настроек, пока включён предпросмотр

local function inMenu()
    return preview ~= nil and SCENE_MANAGER:IsShowing("gameMenuInGame")
end

local function setPreview(on)
    local scene = SCENE_MANAGER:GetScene("gameMenuInGame")
    if on then
        -- точка в 30 м перед камерой: после закрытия меню повернитесь, и стрелка будет вести к ней
        local _, x, _, z = GetUnitRawWorldPosition("player")
        local heading = GetPlayerCameraHeading()
        preview = { x = x - math.sin(heading) * 3000, z = z - math.cos(heading) * 3000 }
        menuFragment = menuFragment or ZO_SimpleSceneFragment:New(hudWindow)
        scene:AddFragment(menuFragment)
        hudWindow:SetDrawTier(DT_HIGH)
    else
        preview = nil
        if menuFragment then scene:RemoveFragment(menuFragment) end
        hudWindow:SetDrawTier(DT_MEDIUM)
    end
end

-- Рамка и фон: игра и другие аддоны возвращают им видимость и прозрачность, и до следующего
-- нашего обновления они успевают мелькнуть. Поэтому куски рамки переносятся в скрытый элемент.
-- Значки: только прозрачность. Полоска здоровья босса не затрагивается.
local FRAME_PARTS = { "ZO_CompassFrameLeft", "ZO_CompassFrameCenter", "ZO_CompassFrameRight" }
local frameHolder, frameParents = nil, {}
local containerHidden = false
local function applyGameCompass()
    local hideFrame = sv.hideGameFrame or sv.hideGameCompass
    for _, name in ipairs(FRAME_PARTS) do
        local control = _G[name]
        if control and hideFrame and not frameParents[name] then
            frameHolder = frameHolder or WINDOW_MANAGER:CreateControl(NAME .. "FrameHolder", GuiRoot, CT_CONTROL)
            frameHolder:SetHidden(true)
            frameParents[name] = control:GetParent()
            control:SetParent(frameHolder)
        elseif control and not hideFrame and frameParents[name] then
            control:SetParent(frameParents[name])
            frameParents[name] = nil
        end
    end

    local container = ZO_CompassContainer
    -- возвращаем только то, что прятали сами
    if container and (sv.hideGameCompass or containerHidden) then
        containerHidden = sv.hideGameCompass
        container:SetAlpha(containerHidden and 0 or 1)
    end
end

-- Игра сама меняет видимость и прозрачность подписи локации, поэтому подпись
-- переносится в скрытый элемент: там она не видна, что бы с ней ни делали.
local nameHolder, nameParent
local function applyNames()
    local label = ZO_CompassCenterOverPinLabel
    local hide = sv.hideNames or sv.hideGameCompass
    if hide and not nameParent then
        nameHolder = nameHolder or WINDOW_MANAGER:CreateControl(NAME .. "NameHolder", GuiRoot, CT_CONTROL)
        nameHolder:SetHidden(true)
        nameParent = label:GetParent()
        label:SetParent(nameHolder)
    elseif not hide and nameParent then
        label:SetParent(nameParent)
        nameParent = nil
    end
end

local function path(name) return "dEboshRaidTools/Modules/CrownCompass/" .. name .. ".dds" end

local function allowed(cfg)
    if cfg.when == "always" then return true end
    return IsUnitInCombat("player") == (cfg.when == "combat")
end

-- textures are created once and reused: pool[id]
local function get(pool, id, parent, is3d)
    local control = pool[id]
    if not control then
        control = WINDOW_MANAGER:CreateControl(nil, parent, CT_TEXTURE)
        if is3d then control:Create3DRenderSpace() end
        control:SetHidden(true)
        pool[id] = control
    end
    control.inUse = true
    return control
end

local function begin(pool)
    for _, control in pairs(pool) do control.inUse = false end
end

local function finish(pool)
    for _, control in pairs(pool) do
        if not control.inUse then control:SetHidden(true) end
    end
end

local function paint(control, texture, color, alpha, level)
    control:SetTexture(path(texture))
    control:SetColor(color[1], color[2], color[3], 1)
    control:SetAlpha(math.max(0, math.min(1, alpha)))
    control:SetDrawLevel(level)
    control:SetHidden(false)
end

-- bearings of the marks; the four letters' places stay free
local function markBearings(count)
    local list = {}
    if count == 4 then
        for i = 0, 3 do list[#list + 1] = math.pi / 4 + i * math.pi / 2 end
    elseif count > 0 then
        for i = 0, count - 1 do
            if (i * 4) % count ~= 0 then list[#list + 1] = i * 2 * math.pi / count end
        end
    end
    return list
end

local BLACK = { 0, 0, 0 }

-- bearing and distance (m) from the player to the group leader, or nil
local function leader()
    local _, px, _, pz = GetUnitRawWorldPosition("player")
    local x, z
    if preview then
        x, z = preview.x, preview.z
    else
        if not IsUnitGrouped("player") then return end
        local tag = GetGroupLeaderUnitTag()
        if not tag or tag == "" or not IsUnitOnline(tag) or AreUnitsEqual(tag, "player") then return end
        local zone, lx, ly, lz = GetUnitRawWorldPosition(tag)
        if zone ~= GetUnitRawWorldPosition("player") or (lx == 0 and ly == 0 and lz == 0) then return end
        x, z = lx, lz
    end
    local dx, dz = x - px, z - pz
    return math.atan2(-dx, -dz), math.sqrt(dx * dx + dz * dz) / 100
end

-- what the arrow looks like right now, or nil when it should not be seen
local function arrowState(cfg, heading, demo)
    if not cfg.arrow then return end
    local bearing, distance
    if demo then
        bearing, distance = heading, 30   -- в меню: стрелка вперёд, «лидер» в 30 м
    else
        bearing, distance = leader()
        if not bearing or distance < math.max(0.5, cfg.aHideNear) then return end
    end
    local rel = bearing - heading
    -- angle between the view and the leader, 0..180
    local off = math.deg(math.abs(math.atan2(math.sin(rel), math.cos(rel))))
    local color = cfg.aColor
    if cfg.aByDistance then
        local t = math.min(1, distance / cfg.aFar)
        color = {}
        for i = 1, 3 do color[i] = cfg.aColor[i] + (cfg.aFarColor[i] - cfg.aColor[i]) * t end
    end
    -- размер: aSize вплотную, плавно растёт до aFarSize на дистанции aSizeFar и дальше
    local size = cfg.aSize
    if cfg.aSizeByDistance then
        size = size + (cfg.aFarSize - size) * math.min(1, distance / cfg.aSizeFar)
    end
    local time = GetGameTimeSeconds()
    local alpha = cfg.aOpacity * (1 - cfg.aPulse * (0.5 + 0.5 * math.sin(time * 5)))
    -- smooth fade while approaching the leader, gone at aHideNear
    if cfg.aFade > 0 and not demo then
        local t = math.max(0, math.min(1, (distance - cfg.aHideNear) / cfg.aFade))
        alpha = alpha * t * t * (3 - 2 * t)
    end
    -- smooth fade while looking at the leader: full at aLookStart degrees, gone at aLookEnd
    if cfg.aLookStart > 0 and not demo then
        local range = cfg.aLookStart - cfg.aLookEnd
        local t = off > cfg.aLookEnd and 1 or 0
        if range > 0 then t = math.max(0, math.min(1, (off - cfg.aLookEnd) / range)) end
        -- aLookFrom: с какой дистанции действует это затухание (0 = всегда), переход за 3 м
        local strength, from = 1, cfg.aLookFrom or 0
        if from > 0 then
            local beyond = cfg.aLookNear and from - distance or distance - from
            strength = math.max(0, math.min(1, beyond / 3))
        end
        alpha = alpha * (1 - strength * (1 - t * t * (3 - 2 * t)))
    end
    return { bearing = bearing, rel = rel, distance = distance, color = color, alpha = alpha, time = time, size = size }
end

-- offset and brightness of arrow number i in a chain; running arrows move outwards
local function chain(cfg, state, i)
    if cfg.aRun <= 0 or cfg.aCount < 2 then return (i - 1) * cfg.aSpacing, 1 end
    local position = (i - 1 + state.time * cfg.aRun) % cfg.aCount
    return position * cfg.aSpacing, math.max(0.15, math.min(1, position + 0.2, cfg.aCount - position))
end

local function drawHud(heading)
    local cfg = sv.hud
    begin(hud)
    local demo = inMenu()
    local offsetX, offsetY = cfg.offsetX, cfg.offsetY
    -- в меню рисуется справа от окна настроек
    if demo then offsetX, offsetY = GuiRoot:GetWidth() * 0.32, 0 end
    if demo or allowed(cfg) then
        local compass = cfg.enabled
        local function put(id, texture, x, y, width, height, color, alpha, rotation, level)
            local control = get(hud, id, hudWindow)
            control:ClearAnchors()
            control:SetAnchor(CENTER, hudWindow, CENTER, offsetX + x, offsetY + y)
            control:SetDimensions(width, height)
            control:SetTextureRotation(rotation or 0)
            paint(control, texture, color, alpha, level)
        end
        local function point(rel, radius)
            return -math.sin(rel) * radius, -math.cos(rel) * radius * cfg.squash
        end

        if compass and cfg.ringOn and cfg.ring ~= "none" then
            -- the ring sits at 90% of its texture
            local d = cfg.radius * 2 / 0.9
            put("ring", cfg.ring, 0, 0, d, d * cfg.squash, cfg.ringColor, cfg.ringOpacity, 0, 0)
        end
        for i, bearing in ipairs(markBearings(compass and cfg.marksOn and cfg.count or 0)) do
            local x, y = point(bearing - heading, cfg.radius)
            put("mark" .. i, cfg.mark, x, y, cfg.markSize, cfg.markSize, cfg.color,
                cfg.markOpacity, math.atan2(-x, -y), 1)
        end
        for _, side in ipairs(SIDES) do
            if compass and cfg.lettersOn and cfg[side.key] then
                local rel = side.bearing - heading
                local ahead = math.max(0, math.cos(rel))
                local x, y = point(rel, cfg.radius)
                local size = cfg.size / 0.7 * (side.key == "n" and cfg.northScale or 1)
                    * (1 + (cfg.frontScale - 1) * ahead ^ 8)
                -- 1 in front of the camera, backOpacity behind it
                local alpha = cfg.opacity * (cfg.backOpacity + (1 - cfg.backOpacity) * (1 + math.cos(rel)) / 2)
                local rotation = cfg.upright and 0 or math.atan2(-x, -y)
                local texture = side.key .. "_" .. cfg.font
                if cfg.shadow then
                    put("shadow" .. side.key, texture, x + 1.5, y + 1.5, size, size, BLACK, alpha * 0.7, rotation, 2)
                end
                put(side.key, texture, x, y, size, size,
                    side.key == "n" and cfg.northColor or cfg.color, alpha, rotation, 3)
            end
        end
        if compass and cfg.pointer then
            local y = -cfg.radius * cfg.squash - cfg.size - cfg.pointerSize / 2
            put("pointer", "pointer", 0, y, cfg.pointerSize, cfg.pointerSize, cfg.color, cfg.opacity, 0, 3)
        end

        local state = arrowState(cfg, heading, demo)
        if state then
            local texture = "arrow_" .. cfg.aShape
            for i = 1, cfg.aCount do
                local offset, fade = chain(cfg, state, i)
                local x, y = point(state.rel, cfg.aRadius + offset * state.size / cfg.aSize)
                local rotation = math.atan2(-x, -y)
                local width, height = state.size * cfg.aWidth, state.size
                if cfg.aShadow then
                    put("arrowShadow" .. i, texture, x + 2, y + 2, width, height, BLACK,
                        state.alpha * fade * 0.6, rotation, 4)
                end
                put("arrow" .. i, texture, x, y, width, height, state.color, state.alpha * fade, rotation, 5)
            end
            if cfg.aDistance then
                local label = hud.distance
                if not label then
                    label = WINDOW_MANAGER:CreateControl(nil, hudWindow, CT_LABEL)
                    hud.distance = label
                end
                label.inUse = true
                local x, y = point(state.rel, cfg.aRadius - state.size / 2 - cfg.aTextSize)
                label:ClearAnchors()
                label:SetAnchor(CENTER, hudWindow, CENTER, offsetX + x, offsetY + y)
                label:SetFont(string.format("$(BOLD_FONT)|%d|soft-shadow-thick", cfg.aTextSize))
                label:SetText(string.format(L("%d м"), math.floor(state.distance + 0.5)))
                label:SetColor(state.color[1], state.color[2], state.color[3], 1)
                label:SetAlpha(state.alpha)
                label:SetHidden(false)
            end
        end
    end
    finish(hud)
end

local function drawGround(heading)
    local cfg = sv.ground
    begin(ground)
    if allowed(cfg) then
        local _, wx, wy, wz = GetUnitRawWorldPosition("player")
        local cx, cy, cz = RaidTools.ToRender(wx, wy, wz)
        cy = cy + cfg.height
        local turnAll = cfg.flip and math.pi or 0

        local function put(id, texture, bearing, radius, size, color, alpha, pitch, yaw, level)
            local control = get(ground, id, worldWindow, true)
            control:Set3DLocalDimensions(size, size)
            control:Set3DRenderSpaceOrigin(cx - math.sin(bearing) * radius, cy, cz - math.cos(bearing) * radius)
            control:Set3DRenderSpaceOrientation(pitch, yaw, 0)
            control:Set3DRenderSpaceUsesDepthBuffer(not cfg.throughWalls)
            paint(control, texture, color, alpha, level)
            return control
        end

        local flat = math.pi / 2
        if cfg.enabled and cfg.ringOn and cfg.ring ~= "none" then
            put("ring", cfg.ring, 0, 0, cfg.radius * 2 / 0.9, cfg.ringColor, cfg.ringOpacity, flat, 0, 0)
        end
        for i, bearing in ipairs(markBearings(cfg.enabled and cfg.marksOn and cfg.count or 0)) do
            put("mark" .. i, cfg.mark, bearing, cfg.radius, cfg.markSize, cfg.color,
                cfg.markOpacity, flat, bearing, 1)
        end
        for _, side in ipairs(SIDES) do
            if cfg.enabled and cfg.lettersOn and cfg[side.key] then
                local standing = cfg.pose == "stand"
                local size = cfg.size / 0.7 * (side.key == "n" and cfg.northScale or 1)
                local alpha = cfg.opacity
                    * (cfg.backOpacity + (1 - cfg.backOpacity) * (1 + math.cos(side.bearing - heading)) / 2)
                local yaw = heading
                if not standing and cfg.turn == "out" then yaw = side.bearing end
                local control = put(side.key, side.key .. "_" .. cfg.font, side.bearing, cfg.radius, size,
                    side.key == "n" and cfg.northColor or cfg.color, alpha,
                    standing and 0 or flat, yaw + (standing and 0 or turnAll), 2)
                if cfg.mirror then
                    control:SetTextureCoords(1, 0, 0, 1)
                else
                    control:SetTextureCoords(0, 1, 0, 1)
                end
            end
        end

        local state = arrowState(cfg, heading)
        if state then
            for i = 1, cfg.aCount do
                local offset, fade = chain(cfg, state, i)
                local radius = cfg.aRadius + offset * state.size / cfg.aSize
                local control = put("arrow" .. i, "arrow_" .. cfg.aShape, state.bearing, radius, state.size,
                    state.color, state.alpha * fade, flat, state.bearing + turnAll, 5)
                control:Set3DLocalDimensions(state.size * cfg.aWidth, state.size)
                control:Set3DRenderSpaceOrigin(cx - math.sin(state.bearing) * radius,
                    cy - cfg.height + cfg.aHeight, cz - math.cos(state.bearing) * radius)
            end
        end
    end
    finish(ground)
end

local function update()
    applyGameCompass()   -- игра перерисовывает рамку и может вернуть ей прозрачность
    local heading = GetPlayerCameraHeading()
    drawHud(heading)
    drawGround(heading)
end

local function initSettings()
    local LAM = LibAddonMenu2

    -- controls of one large section; every header starts its own nested submenu
    local function section(tab, title, build)
        local cfg = function() return sv[tab] end
        local function option(kind, name, key, extra)
            local o = { type = kind, name = name, default = defaults[tab][key],
                getFunc = function() return cfg()[key] end,
                setFunc = function(v) cfg()[key] = v end }
            for k, v in pairs(extra or {}) do o[k] = v end
            return o
        end
        local ui = {}
        function ui.slider(name, key, min, max, step)
            return option("slider", name, key, { min = min, max = max, step = step, decimals = 2 })
        end
        function ui.check(name, key) return option("checkbox", name, key) end
        function ui.list(name, key, values, names)
            return option("dropdown", name, key, { choices = names, choicesValues = values })
        end
        function ui.color(name, key)
            local d = defaults[tab][key]
            return { type = "colorpicker", name = name, default = { r = d[1], g = d[2], b = d[3] },
                getFunc = function() return unpack(cfg()[key]) end,
                setFunc = function(r, g, b) cfg()[key] = { r, g, b } end }
        end
        function ui.header(name) return { type = "header", name = name } end
        function ui.preset()
            return { type = "dropdown", name = "Готовый стиль компаса", choices = PRESET_NAMES[tab],
                getFunc = function() return cfg().preset end,
                setFunc = function(name)
                    cfg().preset = name
                    for key, value in pairs(PRESETS[tab][name]) do cfg()[key] = value end
                end }
        end
        local groups, group = {}, nil
        local function open(name)
            group = { type = "submenu", name = name, controls = {} }
            groups[#groups + 1] = group
        end
        open("Основное")
        for _, control in ipairs(build(ui)) do
            if control.type == "header" then
                open(control.name)
            else
                group.controls[#group.controls + 1] = control
            end
        end
        return { type = "submenu", name = title, controls = groups }
    end

    local function join(...)
        local result = {}
        for _, part in ipairs({ ... }) do
            for _, control in ipairs(part) do result[#result + 1] = control end
        end
        return result
    end

    local function main(ui, sizeName, min, max, step)
        return {
            ui.check("Показывать компас", "enabled"),
            ui.list("Когда показывать", "when", WHEN, WHEN_NAMES),
            ui.slider(sizeName, "size", min, max, step),
            ui.preset(),
        }
    end
    local function letters(ui, extra)
        return join({ ui.header("Буквы"),
            ui.check("Показывать буквы", "lettersOn"),
            ui.check("Буква N", "n"), ui.check("Буква E", "e"), ui.check("Буква S", "s"),
            ui.check("Буква W", "w"), ui.list("Начертание", "font", FONTS, FONT_NAMES),
            ui.slider("Увеличение N", "northScale", 1, 2, 0.05) }, extra)
    end
    local function colors(ui)
        return { ui.header("Цвет и прозрачность"),
            ui.color("Цвет букв и делений", "color"), ui.color("Цвет N", "northColor"),
            ui.slider("Непрозрачность букв", "opacity", 0.1, 1, 0.05),
            ui.slider("Яркость букв позади (доля)", "backOpacity", 0, 1, 0.05) }
    end
    local function decor(ui, min, max, step)
        return { ui.header("Кольцо и деления"),
            ui.check("Показывать кольцо", "ringOn"),
            ui.check("Показывать деления", "marksOn"),
            ui.list("Кольцо", "ring", RINGS, RING_NAMES),
            ui.color("Цвет кольца", "ringColor"),
            ui.slider("Непрозрачность кольца", "ringOpacity", 0.05, 1, 0.05),
            ui.list("Деления", "count", COUNTS, COUNT_NAMES),
            ui.list("Вид делений", "mark", MARKS, MARK_NAMES),
            ui.slider("Размер делений", "markSize", min, max, step),
            ui.slider("Непрозрачность делений", "markOpacity", 0.05, 1, 0.05),
        }
    end
    local function arrow(ui, extra, sizeMin, sizeMax, sizeStep, radiusMin, radiusMax, radiusStep, spaceMax)
        return join({ ui.header("Стрелка на корону"),
            { type = "button", name = "Предпросмотр стрелки: вкл / выкл",
                func = function() setPreview(not preview) end,
                tooltip = "Группа не нужна. В меню стрелка у прицела видна справа от настроек. "
                    .. "После закрытия меню стрелки ведут к точке в 30 м от вас. Повторное нажатие убирает." },
            ui.check("Показывать стрелку на корону", "arrow"),
            ui.list("Форма", "aShape", ARROWS, ARROW_NAMES),
            ui.slider("Размер стрелки", "aSize", sizeMin, sizeMax, sizeStep),
            ui.slider("Ширина стрелки (доля)", "aWidth", 0.4, 2, 0.05),
            ui.slider("Расстояние от центра", "aRadius", radiusMin, radiusMax, radiusStep),
            ui.check("Менять размер по дальности лидера", "aSizeByDistance"),
            ui.slider("Размер вдалеке", "aFarSize", sizeMin, sizeMax * 2, sizeStep),
            ui.slider("Размер растёт до дистанции, м", "aSizeFar", 10, 200, 5),
            ui.color("Цвет", "aColor"),
            ui.check("Менять цвет по дальности лидера", "aByDistance"),
            ui.color("Цвет вдалеке", "aFarColor"),
            ui.slider("Что считать «вдалеке», м", "aFar", 10, 200, 5),
            ui.slider("Непрозрачность", "aOpacity", 0.1, 1, 0.05),
            ui.slider("Пульсация (0 = нет)", "aPulse", 0, 0.8, 0.05),
            ui.slider("Стрелок в цепочке", "aCount", 1, 6, 1),
            ui.slider("Шаг между стрелками", "aSpacing", sizeStep, spaceMax, sizeStep),
            ui.slider("Бег стрелок по цепочке (0 = стоят)", "aRun", 0, 6, 0.25),
            ui.slider("Прятать, если лидер ближе, м", "aHideNear", 0, 30, 1),
            ui.slider("Плавное затухание на подходе, м (0 = резко)", "aFade", 0, 50, 1),
            ui.slider("Взгляд на лидера: начинать затухать с, ° (0 = выкл)", "aLookStart", 0, 180, 1),
            ui.slider("Взгляд на лидера: полностью исчезать при, °", "aLookEnd", 0, 180, 1),
            ui.slider("Взгляд на лидера: затухать, если он дальше, м (0 = всегда)", "aLookFrom", 0, 200, 1),
            ui.check("Наоборот: затухать, если он ближе этого расстояния", "aLookNear"),
        }, extra)
    end

    local hudSection = section("hud", "|cFFD060КОМПАС И СТРЕЛКА У ПРИЦЕЛА|r", function(ui)
        return join(
            main(ui, "Размер букв", 8, 60, 1),
            { ui.header("Положение"),
                ui.slider("Радиус", "radius", 30, 400, 5),
                ui.slider("Сплюснуть по вертикали (1 = круг)", "squash", 0.2, 1, 0.05),
                ui.slider("Сдвиг по горизонтали", "offsetX", -600, 600, 1),
                ui.slider("Сдвиг по вертикали", "offsetY", -400, 400, 1) },
            letters(ui, {
                ui.slider("Увеличение буквы впереди", "frontScale", 1, 2, 0.05),
                ui.check("Буквы всегда ровно", "upright"),
                ui.check("Тень под буквами", "shadow") }),
            colors(ui),
            decor(ui, 4, 40, 1),
            { ui.check("Метка направления взгляда", "pointer"),
                ui.slider("Размер метки", "pointerSize", 6, 40, 1) },
            arrow(ui, {
                ui.check("Тень под стрелкой", "aShadow"),
                ui.check("Подписывать расстояние до лидера", "aDistance"),
                ui.slider("Размер цифр", "aTextSize", 10, 36, 1),
            }, 12, 120, 1, 20, 450, 5, 60))
    end)

    local groundSection = section("ground", "|cFFD060КОМПАС И СТРЕЛКА НА ЗЕМЛЕ|r", function(ui)
        return join(
            main(ui, "Размер букв, м", 0.2, 5, 0.1),
            { ui.header("Положение"),
                ui.slider("Радиус, м", "radius", 1, 30, 0.5),
                ui.slider("Высота над землёй, м", "height", -1, 6, 0.05),
                ui.check("Видно сквозь предметы и рельеф", "throughWalls") },
            letters(ui, {
                ui.list("Положение букв", "pose", POSES, POSE_NAMES),
                ui.list("Поворот лежащих букв", "turn", TURNS, TURN_NAMES),
                ui.check("Перевернуть лежащие буквы и стрелку на 180°", "flip"),
                ui.check("Отразить буквы зеркально", "mirror") }),
            colors(ui),
            decor(ui, 0.1, 2, 0.05),
            arrow(ui, { ui.slider("Высота стрелки над землёй, м", "aHeight", -1, 6, 0.05) },
                0.2, 5, 0.1, 0.5, 20, 0.25, 4))
    end)

    local id = NAME .. "Panel"
    LAM:RegisterAddonPanel(id, { type = "panel", name = "Compass and Pointer",
        registerForRefresh = true, registerForDefaults = true })
    LAM:RegisterOptionControls(id, {
        { type = "description", text = "Изменения видны после закрытия меню. Проверить стрелку без группы: кнопка предпросмотра или /compass test" },
        { type = "checkbox", name = "Убрать названия локаций на компасе игры", default = false,
            tooltip = "Скрывает подпись под стандартным компасом. Значки остаются.",
            getFunc = function() return sv.hideNames end,
            setFunc = function(value)
                sv.hideNames = value
                applyNames()
            end },
        { type = "checkbox", name = "Скрыть рамку и фон компаса игры", default = false,
            tooltip = "Остаются только значки, стороны света и названия.",
            disabled = function() return sv.hideGameCompass end,
            getFunc = function() return sv.hideGameFrame end,
            setFunc = function(value)
                sv.hideGameFrame = value
                applyGameCompass()
            end },
        { type = "checkbox", name = "Выключить компас игры полностью", default = false,
            tooltip = "Убирает рамку, фон, значки и названия. Здоровье босса остаётся.",
            getFunc = function() return sv.hideGameCompass end,
            setFunc = function(value)
                sv.hideGameCompass = value
                applyGameCompass()
                applyNames()
            end },
        hudSection,
        groundSection,
    })
end

local function onLoaded(_, addon)
    if addon ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("CrownCompassSaved", 1, nil, defaults)

    hudWindow = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Hud")
    hudWindow:SetAnchorFill(GuiRoot)
    worldWindow = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "World")
    RaidTools.Window3D(worldWindow)
    for _, window in ipairs({ hudWindow, worldWindow }) do
        local fragment = ZO_SimpleSceneFragment:New(window)
        HUD_SCENE:AddFragment(fragment)
        HUD_UI_SCENE:AddFragment(fragment)
    end

    initSettings()
    RaidTools.AddHandle("Компас и стрелка", function()
        local cfg = sv.hud
        return cfg.offsetX, cfg.offsetY, cfg.radius * 2, math.max(60, cfg.radius * 2 * cfg.squash)
    end, function(x, y) sv.hud.offsetX, sv.hud.offsetY = x, y end,
        function() return sv.hud.enabled or sv.hud.arrow end)
    EVENT_MANAGER:RegisterForUpdate(NAME, 0, update)
    SLASH_COMMANDS["/compass"] = function(args)
        if args == "test" then
            setPreview(not preview)
            d(L("Compass and Pointer: проверка стрелки ") .. (preview and L("включена") or L("выключена")))
            return
        end
        local tab, key, what = "hud", "enabled", L("компас у прицела ")
        if args == "ground" then tab, what = "ground", L("компас на земле ")
        elseif args == "arrow" then key, what = "arrow", L("стрелка у прицела ") end
        sv[tab][key] = not sv[tab][key]
        d("Compass and Pointer: " .. what .. (sv[tab][key] and L("вкл") or L("выкл")))
    end
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, applyGameCompass)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        setPreview(false)
        applyNames()
        applyGameCompass()
    end)
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, onLoaded)

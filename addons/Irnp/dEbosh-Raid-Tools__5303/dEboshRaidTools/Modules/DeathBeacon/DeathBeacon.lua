local L = RaidTools.L
local ZO_SavedVars = RaidTools.SavedVars
local LibAddonMenu2 = LibAddonMenu2 and RaidTools.LAM("DeathBeacon")
local EVENT_MANAGER = RaidTools.Events("DeathBeacon", "DeathBeacon")
local NAME = "DeathBeacon"

local STYLES = { "skull", "cross", "soul", "diamond", "ring" }
local STYLE_NAMES = { "Череп", "Крест", "Душа", "Ромб", "Кольцо" }

local defaults = {
    enabled = true, style = "skull", size = 1.6, height = 4, opacity = 0.95,
    throughWalls = true, widen = true, pulse = true, onlyCombat = false,
    dead = { 1, 0.15, 0.1 }, rezzing = { 1, 0.8, 0.1 }, ready = { 0.2, 1, 0.35 },
}

local sv, window
local beacons = {}     -- by unit tag: { icon, beam, color, inUse }
local preview          -- fake corpses for /beacon test
local lastTime = 0

local function texture()
    local control = WINDOW_MANAGER:CreateControl(nil, window, CT_TEXTURE)
    control:Create3DRenderSpace()
    control:SetHidden(true)
    return control
end

-- "dead", "rezzing", "ready" (resurrected, not up yet) or nil
local function stateOf(tag)
    local reincarnating = IsUnitReincarnating(tag)
    if not (IsUnitDead(tag) or reincarnating) then return end
    if reincarnating or DoesUnitHaveResurrectPending(tag) then return "ready" end
    if IsUnitBeingResurrected(tag) then return "rezzing" end
    return "dead"
end

local function corpses()
    if preview then return preview end
    local list = {}
    if not IsUnitGrouped("player") then return list end
    if sv.onlyCombat and not IsUnitInCombat("player") then return list end
    local myZone = GetUnitRawWorldPosition("player")
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and IsUnitOnline(tag) and not AreUnitsEqual(tag, "player") then
            local state = stateOf(tag)
            if state then
                local zone, x, y, z = GetUnitRawWorldPosition(tag)
                if zone == myZone and not (x == 0 and y == 0 and z == 0) then
                    list[#list + 1] = { id = tag, x = x, y = y, z = z, state = state }
                end
            end
        end
    end
    return list
end

local function place(control, x, y, z, heading, width, height, color, alpha)
    control:SetTextureCoords(0, 1, 0.01, 0.99)
    control:Set3DLocalDimensions(width, height)
    control:Set3DRenderSpaceOrigin(x, y, z)
    control:Set3DRenderSpaceOrientation(0, heading, 0)
    control:Set3DRenderSpaceUsesDepthBuffer(not sv.throughWalls)
    control:SetColor(color[1], color[2], color[3], 1)
    control:SetAlpha(math.max(0, math.min(1, alpha)))
    control:SetHidden(false)
end

local function update()
    local time = GetGameTimeSeconds()
    local step = math.max(0, math.min(0.1, time - lastTime))
    lastTime = time
    for _, beacon in pairs(beacons) do beacon.inUse = false end

    if sv.enabled or preview then
        local heading = GetPlayerCameraHeading()
        local _, px, _, pz = GetUnitRawWorldPosition("player")
        for _, corpse in ipairs(corpses()) do
            local beacon = beacons[corpse.id]
            if not beacon then
                beacon = { icon = texture(), beam = texture() }
                beacons[corpse.id] = beacon
            end
            beacon.inUse = true

            -- the colour flows into the next state's colour instead of jumping
            local goal = sv[corpse.state]
            if not beacon.shown then beacon.color = { goal[1], goal[2], goal[3] } end
            for i = 1, 3 do
                beacon.color[i] = beacon.color[i] + (goal[i] - beacon.color[i]) * math.min(1, step * 10)
            end
            beacon.shown = true

            local alpha = sv.opacity
            if sv.pulse and corpse.state == "rezzing" then
                alpha = alpha * (0.7 + 0.3 * math.sin(time * 7))
            end

            local distance = math.sqrt((corpse.x - px) ^ 2 + (corpse.z - pz) ^ 2) / 100
            local far = sv.widen and 1 + math.min(2, math.max(0, distance - 20) / 40) or 1
            local size = sv.size * far
            -- grows upwards when far; the beam always ends exactly where the emblem begins
            local centre = sv.height + (size - sv.size) / 2
            local beamHeight = math.max(0.1, centre - size / 2)

            local x, y, z = RaidTools.ToRender(corpse.x, corpse.y, corpse.z)
            beacon.icon:SetTexture("dEboshRaidTools/Modules/DeathBeacon/emblem_" .. sv.style .. ".dds")
            beacon.beam:SetTexture("dEboshRaidTools/Modules/DeathBeacon/beam_" .. sv.style .. ".dds")
            place(beacon.icon, x, y + centre, z, heading, size, size, beacon.color, alpha)
            place(beacon.beam, x, y + beamHeight / 2, z, heading, size, beamHeight, beacon.color, alpha)
        end
    end

    for _, beacon in pairs(beacons) do
        if not beacon.inUse and beacon.shown then
            beacon.icon:SetHidden(true)
            beacon.beam:SetHidden(true)
            beacon.shown = false
        end
    end
end

-- three fake corpses ahead, one per state
local function togglePreview()
    if preview then preview = nil return false end
    local _, x, y, z = GetUnitRawWorldPosition("player")
    local h = GetPlayerCameraHeading()
    preview = {}
    for i, state in ipairs({ "dead", "rezzing", "ready" }) do
        local side = (i - 2) * 350
        preview[i] = { id = "test" .. i, state = state, y = y,
            x = x - math.sin(h) * 1000 + math.cos(h) * side,
            z = z - math.cos(h) * 1000 - math.sin(h) * side }
    end
    return true
end

local function initSettings()
    local LAM = LibAddonMenu2
    local function option(kind, name, key, extra)
        local o = { type = kind, name = name, default = defaults[key],
            getFunc = function() return sv[key] end,
            setFunc = function(v) sv[key] = v end }
        for k, v in pairs(extra or {}) do o[k] = v end
        return o
    end
    local function slider(name, key, min, max, step)
        return option("slider", name, key, { min = min, max = max, step = step, decimals = 2 })
    end
    local function check(name, key) return option("checkbox", name, key) end
    local function color(name, key)
        local d = defaults[key]
        return { type = "colorpicker", name = name, default = { r = d[1], g = d[2], b = d[3] },
            getFunc = function() return unpack(sv[key]) end,
            setFunc = function(r, g, b) sv[key] = { r, g, b } end }
    end

    LAM:RegisterAddonPanel(NAME .. "Panel", { type = "panel", name = "Death Beacon",
        registerForRefresh = true, registerForDefaults = true })
    LAM:RegisterOptionControls(NAME .. "Panel", {
        { type = "description", text = "Проверить без группы: закройте меню и напишите /beacon test (ещё раз, чтобы убрать)." },
        check("Включить", "enabled"),
        option("dropdown", "Вариант маяка", "style", { choices = STYLE_NAMES, choicesValues = STYLES }),
        { type = "header", name = "Состояния" },
        color("Мёртв", "dead"),
        color("Его поднимают", "rezzing"),
        color("Поднят, но ещё не встал", "ready"),
        check("Мигать, пока поднимают", "pulse"),
        { type = "header", name = "Вид" },
        slider("Размер значка и ширина столба, м", "size", 0.8, 4, 0.1),
        slider("Высота значка над телом, м", "height", 2, 10, 0.25),
        slider("Непрозрачность", "opacity", 0.2, 1, 0.05),
        check("Крупнее издалека", "widen"),
        check("Видно сквозь стены", "throughWalls"),
        check("Только в бою", "onlyCombat"),
    })
end

local function onLoaded(_, addon)
    if addon ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("DeathBeaconSaved", 1, nil, defaults)

    window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Window")
    RaidTools.Window3D(window)
    local fragment = ZO_SimpleSceneFragment:New(window)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)

    initSettings()
    EVENT_MANAGER:RegisterForUpdate(NAME, 0, update)
    SLASH_COMMANDS["/beacon"] = function(args)
        if args == "test" then
            d(L("Death Beacon: предпросмотр ") .. (togglePreview() and L("включён") or L("выключен")))
        else
            sv.enabled = not sv.enabled
            d("Death Beacon: " .. (sv.enabled and L("включён") or L("выключен")))
        end
    end
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function() preview = nil end)
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, onLoaded)

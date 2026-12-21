-- RaviBlock 1.0.0 | Read-only HUD for ESO
local NAME = "RaviBlock"
local DEFAULT = {
    enabled = true, blockOnly = false, details = true,
    size = 72, opacity = 0.9, offsetY = 84
}
local saved, panel, info, healthBG, healthFill, edges
local memory, previousBlock, previousText = nil, false, nil
local initialized = false
local de = false
local function read(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
    return nil
end
local function word(ger, eng) return de and ger or eng end
local function number(v, fallback, low, high)
    v = tonumber(v)
    if not v or v ~= v then return fallback end
    return math.max(low, math.min(high, v))
end
local function validate()
    for k, v in pairs(DEFAULT) do
        if type(v) == "boolean" and type(saved[k]) ~= "boolean" then saved[k] = v end
    end
    saved.size = number(saved.size, DEFAULT.size, 32, 180)
    saved.opacity = number(saved.opacity, DEFAULT.opacity, 0.15, 1)
    saved.offsetY = number(saved.offsetY, DEFAULT.offsetY, 60, 220)
end
local function texture(name, parent, r, g, b, a)
    local x = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
    x:SetTexture("EsoUI/Art/Miscellaneous/white.dds")
    x:SetColor(r,g,b,a)
    x:SetMouseEnabled(false)
    return x
end
local function layout()
    local s, length, thickness = saved.size, math.floor(saved.size * 0.32), 3
    for i, edge in ipairs(edges) do
        local corner = math.floor((i-1)/2)
        local x = corner % 2 == 0 and -s/2 or s/2
        local y = corner < 2 and -s/2 or s/2
        local horizontal = i % 2 == 1
        edge:ClearAnchors()
        edge:SetDimensions(horizontal and length or thickness, horizontal and thickness or length)
        edge:SetAnchor(CENTER, panel, CENTER,
            x + (horizontal and (x < 0 and length/2 or -length/2) or 0),
            y + (not horizontal and (y < 0 and length/2 or -length/2) or 0))
        edge:SetColor(1,0.12,0.12,saved.opacity)
    end
    info:ClearAnchors()
    info:SetAnchor(TOP, panel, CENTER, 0, saved.offsetY)
    info:SetAlpha(saved.opacity)
    healthBG:SetAlpha(saved.opacity)
end
local function clear()
    memory, previousBlock, previousText = nil, false, nil
    panel:SetHidden(true)
end
local function hudVisible()
    if read(IsGameCameraUIModeActive) == true or read(IsReticleHidden) == true then return false end
    if HUD_SCENE and HUD_UI_SCENE then
        return HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()
    end
    return true
end
local function snapshot()
    local block = read(IsBlockActive) == true
    local exists = read(DoesUnitExist, "reticleover") == true
    -- Fail closed: never mark an unknown or friendly unit.
    local hostile = exists and read(IsUnitAttackable, "reticleover") == true
    if exists and read(IsUnitDead, "reticleover") == true then hostile = false end
    local label = ""
    if hostile then
        local name = read(GetUnitName, "reticleover")
        if type(name) == "string" then
            label = read(zo_strformat, SI_UNIT_NAME, name) or name
            if type(label) ~= "string" then label = name end
        end
    end
    local locked = read(IsGameCameraPreferredTargetValid)
    local pct = nil
    if hostile and POWERTYPE_HEALTH then
        local hp, max = read(GetUnitPower, "reticleover", POWERTYPE_HEALTH)
        if type(hp) == "number" and type(max) == "number" and max > 0 then
            pct = math.floor(math.max(0, math.min(100, hp/max*100)) + 0.5)
        end
    end
    return block, hostile, label, locked, pct
end
local function update()
    if not saved.enabled or not hudVisible() then clear(); return end
    local block, hostile, name, locked, pct = snapshot()
    if not block or not previousBlock then memory = nil end
    if block and hostile and name ~= "" then memory = name end
    previousBlock = block
    local visible = hostile and (block or not saved.blockOnly)
    local lost = block and memory ~= nil and not hostile
    local showInfo = saved.details and (visible or lost)
    panel:SetHidden(not visible and not showInfo)
    for _, edge in ipairs(edges) do edge:SetHidden(not visible) end
    info:SetHidden(not showInfo)
    local showHealth = showInfo and visible and pct ~= nil
    healthBG:SetHidden(not showHealth)
    healthFill:SetHidden(not showHealth or pct == 0)
    if showHealth then healthFill:SetWidth(math.max(1, 150*pct/100)) end
    local message = ""
    if visible then
        message = name ~= "" and name or word("Feind", "Enemy")
        if pct then message = message .. "  " .. pct .. "%" end
        if block then message = message .. "\n" .. word("BLOCKEN", "BLOCKING") end
        if locked == true then message = message .. "  |  " .. word("Native Zielfixierung", "Native target lock") end
    elseif lost then
        message = word("Kein Gegner im Visier", "No hostile in reticle") .. "\n" ..
            word("Zuletzt gesehen: ", "Last seen: ") .. memory
    end
    if previousText ~= message then info:SetText(message); previousText = message end
end
local function message(s)
    if type(d) == "function" then d(NAME .. ": " .. s) end
end
local function command(arg)
    arg = tostring(arg or ""):lower()
    local k, val = arg:match("^(%a+)%s+(%d+)$")
    if arg == "on" then saved.enabled = true
    elseif arg == "off" then saved.enabled = false
    elseif arg == "block" then saved.blockOnly = not saved.blockOnly
    elseif arg == "details" then saved.details = not saved.details
    elseif k == "size" then saved.size = number(val,DEFAULT.size,32,180)
    elseif k == "opacity" then saved.opacity = number(tonumber(val)/100,DEFAULT.opacity,0.15,1)
    elseif k == "offset" then saved.offsetY = number(val,DEFAULT.offsetY,60,220)
    elseif arg == "reset" then for key, v in pairs(DEFAULT) do saved[key] = v end
    else
        message("/raviblock on | off | block | details | size 72 | opacity 90 | offset 84 | reset")
        return
    end
    validate(); layout(); update()
    message(word("Einstellung gespeichert.", "Setting saved."))
end
local function init(_, loaded)
    if loaded ~= NAME or initialized then return end
    initialized = true
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    de = read(GetCVar, "language.2") == "de"
    saved = ZO_SavedVars:NewAccountWide("RaviBlockSaved", 1, nil, DEFAULT)
    validate()
    panel = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Window")
    panel:SetDimensions(1,1)
    panel:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    panel:SetMouseEnabled(false)
    panel:SetHidden(true)
    edges = {}
    for i=1,8 do edges[i] = texture(NAME.."Edge"..i,panel,1,0.12,0.12,saved.opacity) end
    info = WINDOW_MANAGER:CreateControl(NAME.."Info",panel,CT_LABEL)
    info:SetFont("ZoFontGame")
    info:SetColor(1,1,1,1)
    info:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    info:SetMouseEnabled(false)
    healthBG = texture(NAME.."HealthBG",panel,0.15,0.04,0.04,0.95)
    healthBG:SetDimensions(150,5)
    healthBG:SetAnchor(TOP,info,BOTTOM,0,6)
    healthFill = texture(NAME.."HealthFill",healthBG,1,0.12,0.12,1)
    healthFill:SetDimensions(150,5)
    healthFill:SetAnchor(LEFT,healthBG,LEFT,0,0)
    layout()
    if type(SLASH_COMMANDS) == "table" then SLASH_COMMANDS["/raviblock"] = command end
    -- Fixed low frequency refresh, no hooks or input handling.
    EVENT_MANAGER:RegisterForUpdate(NAME,100,update)
    update()
end
EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, init)

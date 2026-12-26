local NAME = "AggroArrows"
local VERSION = "0.1.9"
local NATIVE = "EsoUI/Art/FloatingMarkers/quest_icon.dds"
local saved, session
local diagnosis
local markerAttempted, markerApplied = false, false
local queuedEnabled, queuedGreen, queuedSize
local savePending = false
local saveResult
local markerTexture
local arrowPath = NAME .. "/arrow.dds"

local function Size(value)
    local n = tonumber(value) or 48
    if n ~= n or n == math.huge or n == -math.huge then n = 48 end
    return math.max(16, math.min(96, 4 * math.floor(n / 4 + 0.5)))
end

local function Changed()
    return saved.enabled ~= session.enabled or saved.green ~= session.green or saved.size ~= session.size
end

local function Status()
    if Changed() then
        local state = savePending and "Speicherung ausstehend" or saveResult == "requested" and "Speicherung angefordert" or "Auswahl geändert"
        return state .. ". Erst regulär abmelden, danach ESO schließen und neu starten."
    end
    if not session.enabled then return "Eigene Gegnerpfeile ausgeschaltet. ESO verwendet seine Standardanzeige." end
    if not markerApplied then return "Gegnerpfeile noch nicht gesetzt. Verfügbarkeit der ESO-Funktion prüfen." end
    return "Build " .. VERSION .. " | Übergeben: " .. tostring(markerTexture) .. " | Größe " .. session.size
end

local function HidePreview()
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Preview")
    if diagnosis then
        diagnosis.root:SetHidden(true)
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Diagnosis")
    end
end

local function ApplyOnce()
    if markerAttempted then return end
    markerAttempted = true
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
    if not session.enabled or type(SetFloatingMarkerInfo) ~= "function" or MAP_PIN_TYPE_AGGRO == nil then return end
    -- One renderer configuration per UI load. Settings never swap world
    -- textures or repeatedly rebuild markers during gameplay or zoning.
    -- Aggro arrows use only the primary texture. Keep the addon-relative
    -- asset name; an OS/package-root path is not a portable texture identifier.
    markerTexture = session.green and arrowPath or NATIVE
    -- Explicitly disable the breadcrumb layer. No clear.dds is needed or loaded.
    SetFloatingMarkerInfo(MAP_PIN_TYPE_AGGRO, session.size, markerTexture, "", false, false)
    markerApplied = true
end

local function TextureResult(control)
    local width, height = control:GetTextureFileDimensions()
    return (control:IsTextureLoaded() and "ja" or "nein") .. ", " .. tostring(width) .. "x" .. tostring(height)
end

local function ReportTextures()
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Diagnosis")
    if not diagnosis then return end
    -- Sample while visible. Hiding first can release a streamed addon texture
    -- and turn a successful load into a misleading negative result.
    local greenResult, nativeResult = TextureResult(diagnosis.green), TextureResult(diagnosis.native)
    diagnosis.root:SetHidden(true)
    d("Aggro Arrows " .. VERSION .. " | Grafiktest DATEI: " .. greenResult .. " | ESO: " .. nativeResult)
    d("Datei: " .. arrowPath .. " | Dies prüft die HUD-Grafik, nicht den 3D-Renderer.")
end

local function Preview()
    HidePreview()
    if not diagnosis then
        local root = WINDOW_MANAGER:CreateControl(NAME .. "Diagnosis", GuiRoot, CT_CONTROL)
        root:SetAnchor(CENTER, GuiRoot, CENTER, 0, -180)
        root:SetDimensions(360,150)
        root:SetDrawTier(DT_HIGH)
        local green = WINDOW_MANAGER:CreateControl(NAME .. "DiagnosisGreen", root, CT_TEXTURE)
        green:SetAnchor(TOPLEFT, root, TOPLEFT, 50, 40)
        green:SetDimensions(64,64)
        green:SetTexture(arrowPath)
        local native = WINDOW_MANAGER:CreateControl(NAME .. "DiagnosisNative", root, CT_TEXTURE)
        native:SetAnchor(TOPLEFT, root, TOPLEFT, 240, 40)
        native:SetDimensions(64,64)
        native:SetTexture(NATIVE)
        for index, text in ipairs({"Eigene Datei", "ESO-Grafik"}) do
            local label = WINDOW_MANAGER:CreateControl(NAME .. "DiagnosisLabel" .. index, root, CT_LABEL)
            label:SetAnchor(TOPLEFT, root, TOPLEFT, index == 1 and 0 or 190, 0)
            label:SetDimensions(170,30)
            label:SetFont("$(BOLD_FONT)|20|soft-shadow-thick")
            label:SetText(text)
        end
        diagnosis = {root=root,green=green,native=native}
    end
    diagnosis.root:SetHidden(false)
    if SCENE_MANAGER and SCENE_MANAGER.ShowBaseScene then SCENE_MANAGER:ShowBaseScene() end
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Diagnosis", 15000, ReportTextures)
    d("Aggro Arrows " .. VERSION .. " | Grafiktest: HUD ansehen, nach 15 Sekunden Ergebnis im Chat lesen.")
end

local function FlushSettings()
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Save")
    savePending = false
    if queuedEnabled == saved.enabled and queuedGreen == saved.green and queuedSize == saved.size then return end
    local manager = GetAddOnManager and GetAddOnManager()
    if manager and type(manager.RequestAddOnSavedVariablesPrioritySave) == "function" then
        local ok = pcall(manager.RequestAddOnSavedVariablesPrioritySave, manager, NAME)
        saveResult = ok and "requested" or "logout"
    else
        saveResult = "logout"
    end
    -- Keep normal saved-variable persistence as fallback. A priority request is
    -- asynchronous, not confirmation that the disk write has already finished.
    queuedEnabled, queuedGreen, queuedSize = saved.enabled, saved.green, saved.size
end

local function SaveChange()
    HidePreview()
    if queuedEnabled == saved.enabled and queuedGreen == saved.green and queuedSize == saved.size then return end
    -- Coalesce rapid slider/menu changes into one bounded save request.
    if not savePending then
        savePending = true
        EVENT_MANAGER:RegisterForUpdate(NAME .. "Save", 500, FlushSettings)
    end
end

local function Settings()
    local lib = LibHarvensAddonSettings
    if not lib then return end
    local panel = lib:AddAddon("Aggro Arrows", {allowDefaults = true, allowRefresh = true})
    if not panel then return end
    panel:AddSettings({
        {type = lib.ST_LABEL, label = "Nach Änderungen erst regulär abmelden. Danach ESO vollständig schließen und neu starten."},
        {type = lib.ST_CHECKBOX, label = "Eigene Gegnerpfeile aktivieren", default = true,
            getFunction = function() return saved.enabled end,
            setFunction = function(v) saved.enabled = v == true SaveChange() end},
        {type = lib.ST_CHECKBOX, label = "Eigene Pfeilgrafik verwenden", default = true,
            tooltip = "Ausschalten zeigt ein ESO-Questsymbol. Nach dem Ändern regulär abmelden und ESO neu starten.",
            getFunction = function() return saved.green end,
            setFunction = function(v) saved.green = v == true SaveChange() end},
        {type = lib.ST_SLIDER, label = "Pfeilgröße", min = 16, max = 96, step = 4,
            format = "%d", default = 48,
            getFunction = function() return saved.size end,
            setFunction = function(v) saved.size = Size(v) SaveChange() end},
        {type = lib.ST_BUTTON, label = "Eigene Datei und ESO-Grafik prüfen (15 Sekunden)",
            buttonText = "Vorschau", clickHandler = function()
                SCENE_MANAGER:ShowBaseScene()
                Preview()
            end},
        {type = lib.ST_LABEL, label = Status},
    })
end

local function Initialize(_, name)
    if name ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    saved = ZO_SavedVars:NewAccountWide("AggroArrowsSaved", 1, nil, {enabled = true, size = 48, green = true})
    saved.size = Size(saved.size)
    queuedEnabled, queuedGreen, queuedSize = saved.enabled, saved.green, saved.size
    session = {enabled = saved.enabled, size = saved.size, green = saved.green}
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, ApplyOnce)
    SLASH_COMMANDS["/aggroarrows"] = function(arg)
        arg = string.lower(arg or "")
        if arg == "test" or arg == "diagnose" then Preview() return end
        if arg == "native" or arg == "green" then saved.green = arg == "green"
        elseif arg == "on" or arg == "off" then saved.enabled = arg == "on"
        elseif tonumber(arg) then saved.size = Size(arg) end
        SaveChange()
        d("Aggro Arrows " .. VERSION .. " | " .. Status() .. " /aggroarrows on, off, green, native, status, test, diagnose, 16–96")
    end
    Settings()
end
EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, Initialize)

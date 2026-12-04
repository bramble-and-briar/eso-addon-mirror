-- AlchemySurveyRerollerMarkerActions.lua: the site's dots in the 3D world (dev sandbox 3's renderer)
--
-- Every 100 ms while the HUD is up and a site is active, Survey.Draw places one dot per node 1.5 m above the site's
-- height, or one white dot on a site with no node. CT_TEXTURE controls with a render space, billboarded, constant
-- apparent size, half that at FAR_M. Each dot has a black outline: a second texture 30 % larger drawn just behind it.
-- No per-tick allocation: a fixed pool of MAX controls is repositioned in place.
local Markers = {}

local Utils = AlchemySurveyReroller.MarkerUtils
local Survey = AlchemySurveyReroller.Survey

local MAX = 24
local TEXTURE = "AlchemySurveyReroller/textures/dot_plain.dds"
local OUTLINE_SCALE = 1.3
local FAR_M, FAR_SCALE = 100, 0.5

Markers.pool = {}
Markers.outlines = {}
Markers.shown = 0

local function S() return AlchemySurveyReroller.state.savedVars.settings end

local function EnsureControls()
    if Markers.tl then return end
    local tl = WINDOW_MANAGER:CreateTopLevelWindow(AlchemySurveyReroller.name .. "_MarkersTL")
    tl:SetDrawLayer(DL_BACKGROUND)
    tl:SetMouseEnabled(false)
    local probe = WINDOW_MANAGER:CreateControl(AlchemySurveyReroller.name .. "_MarkersProbe", tl, CT_CONTROL)
    probe:Create3DRenderSpace()
    for i = 1, MAX do
        local m = WINDOW_MANAGER:CreateControl(AlchemySurveyReroller.name .. "_Marker" .. i, tl, CT_TEXTURE)
        m:Create3DRenderSpace()
        m:SetTexture(TEXTURE)
        m:SetHidden(true)
        Markers.pool[i] = m
        local o = WINDOW_MANAGER:CreateControl(AlchemySurveyReroller.name .. "_Outline" .. i, tl, CT_TEXTURE)
        o:Create3DRenderSpace()
        o:SetTexture(TEXTURE)
        o:SetHidden(true)
        Markers.outlines[i] = o
    end
    local fragment = ZO_HUDFadeSceneFragment:New(tl)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    Markers.tl, Markers.probe = tl, probe
end

local function HideFrom(i)
    local pool, outlines = Markers.pool, Markers.outlines
    for j = i, Markers.shown do pool[j]:SetHidden(true); outlines[j]:SetHidden(true) end
    if Markers.shown >= i then Markers.shown = i - 1 end
end

-- per-tick state (set in Update, read by Place)
local camX, camY, camZ, pitch, yaw, nextIndex, dotSizeM, outline

---Place the next pooled dot at world metres (x, z, h) with colour (r, g, b, a).
local function Place(x, z, h, r, g, b, a)
    if nextIndex > MAX then return end
    local mx, my, mz = WorldPositionToGuiRender3DPosition(x * 100, h * 100, z * 100)
    local dx, dy, dz = mx - camX, my - camY, mz - camZ
    local camDist = math.sqrt(dx * dx + dy * dy + dz * dz)
    local size = Utils.BillboardSize(dotSizeM, camDist) * Utils.DistanceScale(camDist, FAR_M, FAR_SCALE)
    local level = -math.floor(camDist * 100)
    local m = Markers.pool[nextIndex]
    m:Set3DRenderSpaceOrigin(mx, my, mz)
    m:Set3DLocalDimensions(size, size)
    m:Set3DRenderSpaceOrientation(pitch, yaw, 0)
    m:SetColor(r, g, b, a)
    m:SetDrawLevel(level)
    m:SetHidden(false)
    local o = Markers.outlines[nextIndex]
    if outline then
        local osize = size * OUTLINE_SCALE
        o:Set3DRenderSpaceOrigin(mx, my, mz)
        o:Set3DLocalDimensions(osize, osize)
        o:Set3DRenderSpaceOrientation(pitch, yaw, 0)
        o:SetColor(0, 0, 0, a)
        o:SetDrawLevel(level - 1)
        o:SetHidden(false)
    else
        o:SetHidden(true)
    end
    nextIndex = nextIndex + 1
end

local function Update()
    if IsReticleHidden() or not Survey.site then
        HideFrom(1)
        return
    end
    local s = S()
    local _, _, pry = GetUnitRawWorldPosition("player")
    local probe = Markers.probe
    Set3DRenderSpaceToCurrentCamera(probe:GetName())
    camX, camY, camZ = probe:Get3DRenderSpaceOrigin()
    local fx, fy, fz = probe:Get3DRenderSpaceForward()
    pitch, yaw = Utils.BillboardEuler(fx, fy, fz)
    nextIndex = 1
    dotSizeM = s.dotSizeCm / 100
    outline = s.outline
    Survey.Draw(Place, pry / 100)
    HideFrom(nextIndex)
    Markers.shown = nextIndex - 1
end

function Markers.Initialize()
    EnsureControls()
    EVENT_MANAGER:RegisterForUpdate(AlchemySurveyReroller.name .. "_Markers", 100, Update)
end

AlchemySurveyReroller.Markers = Markers

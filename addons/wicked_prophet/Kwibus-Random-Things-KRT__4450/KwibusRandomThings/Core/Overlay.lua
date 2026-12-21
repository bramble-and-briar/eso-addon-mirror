-- =========================================================
-- KwibusRandomThings Core: Overlay / MovableFrame Module
-- =========================================================
-- Deep reusable abstraction for movable ESO top-level frames,
-- scene-fragment management, LAM position controls, and
-- auto-sized text overlays.
--
-- Pure Lua 5.1 loadable: all ESO globals are accessed lazily
-- through the injectable UI adapter seam.
-- =========================================================

KwibusRandomThings = KwibusRandomThings or {}
local KRT = KwibusRandomThings
KRT.Overlay = KRT.Overlay or {}

-- =========================================================
-- Constants & Injectable UI Adapter Seam
-- =========================================================

local DEFAULT_CONSTANTS = {
    CENTER = CENTER or 128,
    TOPLEFT = TOPLEFT or 3,
    CT_LABEL = CT_LABEL or 3,
    CT_BACKDROP = CT_BACKDROP or 1,
    DT_HIGH = DT_HIGH or 3,
    DL_OVERLAY = DL_OVERLAY or 3,
    TEXT_ALIGN_LEFT = TEXT_ALIGN_LEFT or 0,
    TEXT_ALIGN_CENTER = TEXT_ALIGN_CENTER or 1,
    TEXT_ALIGN_RIGHT = TEXT_ALIGN_RIGHT or 2,
    TEXT_WRAP_MODE_TRUNCATE = TEXT_WRAP_MODE_TRUNCATE or 0,
    TEXT_WRAP_MODE_ELLIPSIS = TEXT_WRAP_MODE_ELLIPSIS or 1,
    MOUSE_BUTTON_INDEX_LEFT = MOUSE_BUTTON_INDEX_LEFT or 1,
}

local DEFAULT_UI_ADAPTER = {
    createTopLevelWindow = function(name)
        return WINDOW_MANAGER and WINDOW_MANAGER:CreateTopLevelWindow(name)
    end,
    getControlByName = function(name)
        if not name then return nil end
        local existing = _G[name]
        if existing then return existing end
        return WINDOW_MANAGER and WINDOW_MANAGER:GetControlByName(name)
    end,
    createControl = function(name, parent, controlType)
        return WINDOW_MANAGER and WINDOW_MANAGER:CreateControl(name, parent, controlType)
    end,
    getRoot = function()
        return GuiRoot
    end,
    getRootDimensions = function()
        if GuiRoot then
            if GuiRoot.GetWidth and GuiRoot.GetHeight then
                return GuiRoot:GetWidth(), GuiRoot:GetHeight()
            elseif GuiRoot.GetDimensions then
                return GuiRoot:GetDimensions()
            end
        end
        return 0, 0
    end,
    getRootCenter = function()
        if GuiRoot and GuiRoot.GetCenter then
            return GuiRoot:GetCenter()
        end
        local w, h = 0, 0
        if GuiRoot then
            if GuiRoot.GetWidth and GuiRoot.GetHeight then
                w, h = GuiRoot:GetWidth(), GuiRoot:GetHeight()
            elseif GuiRoot.GetDimensions then
                w, h = GuiRoot:GetDimensions()
            end
        end
        return w * 0.5, h * 0.5
    end,
    createHUDFadeFragment = function(ctrl)
        return ZO_HUDFadeSceneFragment and ZO_HUDFadeSceneFragment:New(ctrl)
    end,
    createSimpleFragment = function(ctrl)
        return ZO_SimpleSceneFragment and ZO_SimpleSceneFragment:New(ctrl)
    end,
    getScene = function(name)
        if name == "hud" then
            return HUD_SCENE or (SCENE_MANAGER and SCENE_MANAGER:GetScene("hud"))
        elseif name == "hudui" then
            return HUD_UI_SCENE or (SCENE_MANAGER and SCENE_MANAGER:GetScene("hudui"))
        end
        return SCENE_MANAGER and SCENE_MANAGER:GetScene(name)
    end,
    isSceneShowing = function(name)
        return SCENE_MANAGER and SCENE_MANAGER:IsShowing(name)
    end,
    constants = DEFAULT_CONSTANTS,
}

local function BuildUIAdapter(overrides)
    local adapter = {}
    for k, v in pairs(DEFAULT_UI_ADAPTER) do
        if k ~= "constants" then
            adapter[k] = v
        end
    end

    local constants = {}
    for k, v in pairs(DEFAULT_CONSTANTS) do
        constants[k] = v
    end

    if type(overrides) == "table" then
        for k, v in pairs(overrides) do
            if k == "constants" and type(v) == "table" then
                for ck, cv in pairs(v) do
                    constants[ck] = cv
                end
            else
                adapter[k] = v
            end
        end
    end

    adapter.constants = constants
    return adapter
end

local _uiAdapter = BuildUIAdapter(nil)

function KRT.Overlay.SetUIAdapter(adapter)
    _uiAdapter = BuildUIAdapter(adapter)
    return _uiAdapter
end

function KRT.Overlay.GetUIAdapter()
    return _uiAdapter
end

-- =========================================================
-- Internal Helpers
-- =========================================================

local function Round(v)
    return math.floor((tonumber(v) or 0) + 0.5)
end

local function Clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function UnpackColor(c, defR, defG, defB, defA)
    defR = defR or 1
    defG = defG or 1
    defB = defB or 1
    defA = defA or 1
    if type(c) ~= "table" then
        return defR, defG, defB, defA
    end
    local r = (c.r ~= nil) and c.r or ((c[1] ~= nil) and c[1] or defR)
    local g = (c.g ~= nil) and c.g or ((c[2] ~= nil) and c[2] or defG)
    local b = (c.b ~= nil) and c.b or ((c[3] ~= nil) and c[3] or defB)
    local a = (c.a ~= nil) and c.a or ((c[4] ~= nil) and c[4] or defA)
    return r, g, b, a
end

local function AddFragmentIdempotent(scene, fragment)
    if not (scene and fragment) then return end
    if scene.HasFragment then
        if not scene:HasFragment(fragment) then
            scene:AddFragment(fragment)
        end
    elseif scene.AddFragment then
        scene:AddFragment(fragment)
    end
end

local function RemoveFragmentIdempotent(scene, fragment)
    if not (scene and fragment) then return end
    if scene.HasFragment then
        if scene:HasFragment(fragment) then
            scene:RemoveFragment(fragment)
        end
    elseif scene.RemoveFragment then
        scene:RemoveFragment(fragment)
    end
end

local function ResolveWrapMode(wrapMode, C)
    if wrapMode == nil then return nil end
    if type(wrapMode) == "number" then
        return wrapMode
    end
    if type(wrapMode) == "string" then
        local lower = string.lower(wrapMode)
        if lower == "ellipsis" then
            return C.TEXT_WRAP_MODE_ELLIPSIS
        elseif lower == "truncate" then
            return C.TEXT_WRAP_MODE_TRUNCATE
        end
    end
    return nil
end

local function ResolveAlignment(side, C)
    if type(side) == "number" then
        return side
    end
    local lower = type(side) == "string" and string.lower(side) or "center"
    if lower == "left" then
        return C.TEXT_ALIGN_LEFT
    elseif lower == "right" then
        return C.TEXT_ALIGN_RIGHT
    end
    return C.TEXT_ALIGN_CENTER
end

-- =========================================================
-- MovableFrame
-- =========================================================

function KRT.CreateMovableFrame(spec)
    spec = spec or {}

    local function UI()
        return KRT.Overlay.GetUIAdapter()
    end

    local ui = UI()
    local C = ui.constants or DEFAULT_CONSTANTS

    local rawKeys = spec.svKeys or {}
    local svKeys = {
        x = (rawKeys.x == nil) and "offsetX" or rawKeys.x,
        y = (rawKeys.y == nil) and "offsetY" or rawKeys.y,
        reposition = (rawKeys.reposition == nil) and "enableReposition" or rawKeys.reposition,
        scale = rawKeys.scale, -- nil by default
    }

    local anchorMode = spec.anchorMode or "CENTER"
    local defaultX = spec.defaultX
    local defaultY = spec.defaultY
    if anchorMode == "CENTER" then
        if defaultX == nil then defaultX = 0 end
        if defaultY == nil then defaultY = 0 end
    end

    local alwaysMovable = (spec.alwaysMovable == true)
    local dragTarget = spec.dragTarget or "tlw"
    local clampedToScreen = (spec.clampedToScreen ~= false)

    local fragCfg = spec.sceneFragment
    local fragType = fragCfg and (fragCfg.type or "hudFade") or nil
    local fragScenes = fragCfg and (fragCfg.scenes or { "hud", "hudui" }) or nil
    local fragMenuScenes = fragCfg and fragCfg.menuScenes or nil

    local detachFragmentOnReposition
    if spec.detachFragmentOnReposition ~= nil then
        detachFragmentOnReposition = (spec.detachFragmentOnReposition == true)
    else
        detachFragmentOnReposition = (fragType == "hudFade")
    end

    local function GetSV()
        if type(spec.getSV) == "function" then
            return spec.getSV()
        end
        return nil
    end

    -- Reuse existing TLW if present (e.g. XML-defined controls), else create
    local reused = false
    local control = ui.getControlByName and ui.getControlByName(spec.name) or nil
    if control then
        reused = true
    elseif ui.createTopLevelWindow then
        control = ui.createTopLevelWindow(spec.name)
    end

    if control then
        if spec.width ~= nil or spec.height ~= nil then
            if control.SetDimensions then
                control:SetDimensions(spec.width or 120, spec.height or 40)
            end
        elseif not reused and control.SetDimensions then
            control:SetDimensions(120, 40)
        end

        if control.SetClampedToScreen then
            control:SetClampedToScreen(clampedToScreen)
        end
        if spec.drawTier ~= nil and control.SetDrawTier then
            control:SetDrawTier(spec.drawTier)
        end
        if spec.drawLayer ~= nil and control.SetDrawLayer then
            control:SetDrawLayer(spec.drawLayer)
        end
        if spec.drawLevel ~= nil and control.SetDrawLevel then
            control:SetDrawLevel(spec.drawLevel)
        end
        if control.SetHidden then
            control:SetHidden(true)
        end
    end

    -- Optional drag backdrop
    local dragBG = nil
    if spec.dragBackdrop and control then
        local bgCfg = (type(spec.dragBackdrop) == "table") and spec.dragBackdrop or {}
        local bgName = bgCfg.name or (spec.name and (spec.name .. "_DragBG") or nil)
        local bgReused = false
        if bgName and ui.getControlByName then
            dragBG = ui.getControlByName(bgName)
            if dragBG then bgReused = true end
        end
        if not dragBG and ui.createControl then
            dragBG = ui.createControl(bgName, control, C.CT_BACKDROP)
        end
        if dragBG then
            if not bgReused then
                if dragBG.SetAnchorFill then
                    dragBG:SetAnchorFill(control)
                elseif dragBG.SetAnchor then
                    dragBG:SetAnchor(C.TOPLEFT, control, C.TOPLEFT, 0, 0)
                end
            end
            if dragBG.SetMouseEnabled then
                dragBG:SetMouseEnabled(false)
            end
            if (bgCfg.centerColor ~= nil or not bgReused) and dragBG.SetCenterColor then
                dragBG:SetCenterColor(UnpackColor(bgCfg.centerColor, 0, 0, 0, 0.4))
            end
            if (bgCfg.edgeColor ~= nil or not bgReused) and dragBG.SetEdgeColor then
                dragBG:SetEdgeColor(UnpackColor(bgCfg.edgeColor, 1, 1, 1, 0.7))
            end
            if (bgCfg.edgeSize ~= nil or not bgReused) and dragBG.SetEdgeTexture then
                dragBG:SetEdgeTexture("", 1, 1, bgCfg.edgeSize or 1)
            end
            if dragBG.SetHidden then
                dragBG:SetHidden(true)
            end
        end
    end

    local initSV = GetSV()
    local initialEnabled
    if spec.enabled ~= nil then
        initialEnabled = (spec.enabled == true)
    elseif initSV and initSV.enabled ~= nil then
        initialEnabled = (initSV.enabled == true)
    else
        initialEnabled = true
    end

    local frame = {
        name = spec.name,
        control = control,
        dragBG = dragBG,
        fragment = nil,
        svKeys = svKeys,
        anchorMode = anchorMode,
        _enabled = initialEnabled,
        _repositioning = false,
        _dragControl = spec.dragControl,
        _hiddenReasons = {},
        _lastFragmentShow = true,
        _lastFragmentIncludeMenus = false,
        _hasSyncedFragments = false,
    }

    local savedDuringStop = false

    local function EnsureFragment()
        if frame.fragment ~= nil then
            return frame.fragment
        end
        if not (fragCfg and frame.control) then
            return nil
        end
        local adapter = UI()
        local frag = nil
        if fragType == "simple" then
            if adapter.createSimpleFragment then
                frag = adapter.createSimpleFragment(frame.control)
            end
        else
            if adapter.createHUDFadeFragment then
                frag = adapter.createHUDFadeFragment(frame.control)
            end
        end
        if frag then
            frame.fragment = frag
            if type(fragCfg.onStateChange) == "function" and frag.RegisterCallback then
                frag:RegisterCallback("StateChange", fragCfg.onStateChange)
            end
        end
        return frame.fragment
    end

    local function RemoveFragmentFromAllScenes()
        if not (fragCfg and frame.fragment) then return end
        local adapter = UI()
        if not adapter.getScene then return end

        if fragScenes then
            for i = 1, #fragScenes do
                local scene = adapter.getScene(fragScenes[i])
                RemoveFragmentIdempotent(scene, frame.fragment)
            end
        end
        if fragMenuScenes then
            for i = 1, #fragMenuScenes do
                local scene = adapter.getScene(fragMenuScenes[i])
                RemoveFragmentIdempotent(scene, frame.fragment)
            end
        end
    end

    local function SavePosition()
        local ctrl = frame.control
        if not ctrl then return end
        local sv = GetSV()
        if sv then
            if anchorMode == "CENTER" then
                local cx, cy = ctrl:GetCenter()
                local rootCX, rootCY = UI().getRootCenter()
                if cx ~= nil and cy ~= nil and rootCX ~= nil and rootCY ~= nil then
                    if svKeys.x then sv[svKeys.x] = Round(cx - rootCX) end
                    if svKeys.y then sv[svKeys.y] = Round(cy - rootCY) end
                end
                frame:ApplyAnchor()
            else
                local left = ctrl.GetLeft and ctrl:GetLeft() or nil
                local top = ctrl.GetTop and ctrl:GetTop() or nil
                if svKeys.x and left ~= nil then sv[svKeys.x] = left end
                if svKeys.y and top ~= nil then sv[svKeys.y] = top end
            end
        end
        if type(spec.onDragStop) == "function" then
            spec.onDragStop(frame)
        end
    end

    local function OnMoveStop()
        savedDuringStop = true
        SavePosition()
    end

    local function OnChildMouseDown(_, button)
        local leftBtn = (UI().constants or DEFAULT_CONSTANTS).MOUSE_BUTTON_INDEX_LEFT
        if button ~= nil and button ~= leftBtn then return end
        if frame.control and frame.control.StartMoving then
            frame.control:StartMoving()
        end
    end

    local function OnChildMouseUp(_, button)
        local leftBtn = (UI().constants or DEFAULT_CONSTANTS).MOUSE_BUTTON_INDEX_LEFT
        if button ~= nil and button ~= leftBtn then return end
        savedDuringStop = false
        if frame.control and frame.control.StopMovingOrResizing then
            frame.control:StopMovingOrResizing()
        end
        if not savedDuringStop then
            SavePosition()
        end
    end

    local function DisableDraggingInternal()
        local ctrl = frame.control
        if ctrl then
            if ctrl.SetMovable then ctrl:SetMovable(false) end
            if ctrl.SetMouseEnabled then ctrl:SetMouseEnabled(false) end
            if not alwaysMovable and ctrl.SetHandler then
                ctrl:SetHandler("OnMoveStop", nil)
            end
        end
        local dc = frame._dragControl
        if dc then
            if dc.SetMouseEnabled then dc:SetMouseEnabled(false) end
            if not alwaysMovable and dc.SetHandler then
                dc:SetHandler("OnMouseDown", nil)
                dc:SetHandler("OnMouseUp", nil)
            end
        end
    end

    function frame:GetControl()
        return self.control
    end

    function frame:GetFragment()
        return EnsureFragment()
    end

    function frame:IsEnabled()
        return self._enabled == true
    end

    function frame:IsRepositioning()
        return self._repositioning == true
    end

    function frame:IsHidden()
        if not (self.control and self.control.IsHidden) then
            return true
        end
        return self.control:IsHidden() == true
    end

    function frame:SetHidden(hidden)
        if not self.control or not self.control.SetHidden then return end
        if not self._enabled then
            self.control:SetHidden(true)
            return
        end
        self.control:SetHidden(hidden == true)
    end

    function frame:SetHiddenForReason(reason, hidden)
        if reason == nil then return end
        local isHidden = (hidden == true)
        self._hiddenReasons[reason] = isHidden or nil

        local frag = EnsureFragment()
        if frag and frag.SetHiddenForReason then
            frag:SetHiddenForReason(reason, isHidden)
        else
            local anyReason = (next(self._hiddenReasons) ~= nil)
            self:SetHidden(anyReason)
        end
    end

    function frame:SetDimensions(w, h)
        if self.control and self.control.SetDimensions then
            self.control:SetDimensions(w, h)
        end
    end

    function frame:SetScale(scale)
        if self.control and self.control.SetScale and type(scale) == "number" then
            self.control:SetScale(scale)
        end
    end

    function frame:ApplyAnchor()
        local ctrl = self.control
        if not ctrl then return end

        local adapter = UI()
        local consts = adapter.constants or DEFAULT_CONSTANTS
        local sv = GetSV()

        if svKeys.scale and sv and type(sv[svKeys.scale]) == "number" and ctrl.SetScale then
            ctrl:SetScale(sv[svKeys.scale])
        end

        if ctrl.ClearAnchors then
            ctrl:ClearAnchors()
        end

        local root = adapter.getRoot and adapter.getRoot() or nil
        if not ctrl.SetAnchor then return end

        if anchorMode == "CENTER" then
            local ox = (sv and svKeys.x and sv[svKeys.x] ~= nil) and sv[svKeys.x] or defaultX
            local oy = (sv and svKeys.y and sv[svKeys.y] ~= nil) and sv[svKeys.y] or defaultY
            ctrl:SetAnchor(consts.CENTER, root, consts.CENTER, ox or 0, oy or 0)
        else
            local sx = (sv and svKeys.x and sv[svKeys.x] ~= nil) and sv[svKeys.x] or defaultX
            local sy = (sv and svKeys.y and sv[svKeys.y] ~= nil) and sv[svKeys.y] or defaultY
            if sx ~= nil and sy ~= nil then
                ctrl:SetAnchor(consts.TOPLEFT, root, consts.TOPLEFT, sx, sy)
            else
                ctrl:SetAnchor(consts.CENTER, root, consts.CENTER, 0, 0)
            end
        end
    end

    function frame:ResetHorizontal()
        local sv = GetSV()
        if not sv then return end

        if anchorMode == "CENTER" then
            if svKeys.x then sv[svKeys.x] = defaultX or 0 end
        else
            local adapter = UI()
            local rootW, rootH = adapter.getRootDimensions()
            local ctrl = self.control
            local w = (ctrl and ctrl.GetWidth and ctrl:GetWidth()) or spec.width or 120
            local h = (ctrl and ctrl.GetHeight and ctrl:GetHeight()) or spec.height or 40
            local scale = (svKeys.scale and type(sv[svKeys.scale]) == "number") and sv[svKeys.scale] or 1.0

            if svKeys.x then
                sv[svKeys.x] = (rootW - w * scale) / 2
            end
            if svKeys.y and sv[svKeys.y] == nil then
                local currentTop = ctrl and ctrl.GetTop and ctrl:GetTop() or nil
                if currentTop ~= nil then
                    sv[svKeys.y] = currentTop
                elseif defaultY ~= nil then
                    sv[svKeys.y] = defaultY
                else
                    sv[svKeys.y] = (rootH - h * scale) / 2
                end
            end
        end

        self:ApplyAnchor()
    end

    function frame:ResetVertical()
        local sv = GetSV()
        if not sv then return end

        if anchorMode == "CENTER" then
            if svKeys.y then sv[svKeys.y] = defaultY or 0 end
        else
            local adapter = UI()
            local rootW, rootH = adapter.getRootDimensions()
            local ctrl = self.control
            local w = (ctrl and ctrl.GetWidth and ctrl:GetWidth()) or spec.width or 120
            local h = (ctrl and ctrl.GetHeight and ctrl:GetHeight()) or spec.height or 40
            local scale = (svKeys.scale and type(sv[svKeys.scale]) == "number") and sv[svKeys.scale] or 1.0

            if svKeys.y then
                sv[svKeys.y] = (rootH - h * scale) / 2
            end
            if svKeys.x and sv[svKeys.x] == nil then
                local currentLeft = ctrl and ctrl.GetLeft and ctrl:GetLeft() or nil
                if currentLeft ~= nil then
                    sv[svKeys.x] = currentLeft
                elseif defaultX ~= nil then
                    sv[svKeys.x] = defaultX
                else
                    sv[svKeys.x] = (rootW - w * scale) / 2
                end
            end
        end

        self:ApplyAnchor()
    end

    function frame:SyncSceneFragments(opts)
        if not fragCfg then return end

        if type(opts) == "table" then
            if opts.show ~= nil then
                self._lastFragmentShow = (opts.show == true)
            end
            if opts.includeMenus ~= nil then
                self._lastFragmentIncludeMenus = (opts.includeMenus == true)
            end
        end
        self._hasSyncedFragments = true

        local show = self._lastFragmentShow
        local includeMenus = self._lastFragmentIncludeMenus

        if not self._enabled or show == false then
            RemoveFragmentFromAllScenes()
            if self.control and self.control.SetHidden then
                self.control:SetHidden(true)
            end
            return
        end

        -- While repositioning with detached fragment, keep detached and visible
        if self._repositioning and detachFragmentOnReposition then
            RemoveFragmentFromAllScenes()
            if self.control and self.control.SetHidden then
                self.control:SetHidden(false)
            end
            return
        end

        local frag = EnsureFragment()
        if not frag then return end

        local adapter = UI()
        local attachedScenes = {}

        if fragScenes and adapter.getScene then
            for i = 1, #fragScenes do
                local sName = fragScenes[i]
                local scene = adapter.getScene(sName)
                AddFragmentIdempotent(scene, frag)
                attachedScenes[#attachedScenes + 1] = sName
            end
        end

        if fragMenuScenes and adapter.getScene then
            for i = 1, #fragMenuScenes do
                local sName = fragMenuScenes[i]
                local scene = adapter.getScene(sName)
                if includeMenus then
                    AddFragmentIdempotent(scene, frag)
                    attachedScenes[#attachedScenes + 1] = sName
                else
                    RemoveFragmentIdempotent(scene, frag)
                end
            end
        end

        if type(adapter.isSceneShowing) == "function" and self.control and self.control.SetHidden then
            local anyShowing = false
            for i = 1, #attachedScenes do
                if adapter.isSceneShowing(attachedScenes[i]) then
                    anyShowing = true
                    break
                end
            end
            if not anyShowing then
                self.control:SetHidden(true)
            elseif next(self._hiddenReasons) == nil then
                self.control:SetHidden(false)
            end
        end
    end

    function frame:SetEnabled(enabled)
        self._enabled = (enabled == true)

        if not self._enabled then
            self._repositioning = false
            DisableDraggingInternal()
            if self.dragBG and self.dragBG.SetHidden then
                self.dragBG:SetHidden(true)
            end
            RemoveFragmentFromAllScenes()
            if self.control and self.control.SetHidden then
                self.control:SetHidden(true)
            end
            return
        end

        if alwaysMovable and self.control then
            if self.control.SetMovable then self.control:SetMovable(true) end
            if self.control.SetMouseEnabled then self.control:SetMouseEnabled(true) end
            if self.control.SetHandler then self.control:SetHandler("OnMoveStop", OnMoveStop) end
        end
    end

    function frame:SetRepositioning(enabled, dragControl)
        if dragControl ~= nil then
            self._dragControl = dragControl
        end

        local want = (enabled == true)

        -- Enabled-gated: disabled modules can NEVER enter reposition mode or ghost-appear
        if not self._enabled then
            self._repositioning = false
            DisableDraggingInternal()
            if self.dragBG and self.dragBG.SetHidden then
                self.dragBG:SetHidden(true)
            end
            if self.control and self.control.SetHidden then
                self.control:SetHidden(true)
            end
            return
        end

        self._repositioning = want

        local ctrl = self.control
        local dc = self._dragControl

        if dragTarget == "child" and dc then
            if want then
                if ctrl then
                    if ctrl.SetMovable then ctrl:SetMovable(true) end
                    if ctrl.SetMouseEnabled then ctrl:SetMouseEnabled(true) end
                    if ctrl.SetHandler then ctrl:SetHandler("OnMoveStop", OnMoveStop) end
                end
                if dc.SetMouseEnabled then dc:SetMouseEnabled(true) end
                if dc.SetHandler then
                    dc:SetHandler("OnMouseDown", OnChildMouseDown)
                    dc:SetHandler("OnMouseUp", OnChildMouseUp)
                end
            else
                if ctrl and not alwaysMovable then
                    if ctrl.SetMovable then ctrl:SetMovable(false) end
                    if ctrl.SetMouseEnabled then ctrl:SetMouseEnabled(false) end
                    if ctrl.SetHandler then ctrl:SetHandler("OnMoveStop", nil) end
                end
                if dc.SetMouseEnabled then dc:SetMouseEnabled(false) end
                if dc.SetHandler then
                    dc:SetHandler("OnMouseDown", nil)
                    dc:SetHandler("OnMouseUp", nil)
                end
            end
        else
            if ctrl then
                if want then
                    if ctrl.SetMovable then ctrl:SetMovable(true) end
                    if ctrl.SetMouseEnabled then ctrl:SetMouseEnabled(true) end
                    if ctrl.SetHandler then ctrl:SetHandler("OnMoveStop", OnMoveStop) end
                elseif not alwaysMovable then
                    if ctrl.SetMovable then ctrl:SetMovable(false) end
                    if ctrl.SetMouseEnabled then ctrl:SetMouseEnabled(false) end
                    if ctrl.SetHandler then ctrl:SetHandler("OnMoveStop", nil) end
                end
            end
        end

        if self.dragBG and self.dragBG.SetHidden then
            self.dragBG:SetHidden(not want)
        end

        if fragCfg and detachFragmentOnReposition then
            if want then
                RemoveFragmentFromAllScenes()
            else
                self:SyncSceneFragments()
            end
        end

        if want and ctrl and ctrl.SetHidden then
            ctrl:SetHidden(false)
        end

        if type(spec.onRepositionChanged) == "function" then
            spec.onRepositionChanged(want)
        end
    end

    function frame:AppendPositionLAMControls(controls, opts)
        controls = controls or {}
        opts = opts or {}

        local includeReposition = (opts.includeReposition ~= false)

        local function BaseDisabled()
            if type(opts.disabled) == "function" then
                return opts.disabled() == true
            elseif type(opts.disabled) == "boolean" then
                return opts.disabled
            end
            local sv = GetSV()
            if sv and sv.enabled ~= nil then
                return not sv.enabled
            end
            return false
        end

        local repositionDisabled
        if opts.repositionDisabled ~= nil then
            repositionDisabled = opts.repositionDisabled
        elseif opts.disabled ~= nil then
            repositionDisabled = opts.disabled
        else
            repositionDisabled = BaseDisabled
        end

        local requireRepositionForReset
        if opts.requireRepositionForReset ~= nil then
            requireRepositionForReset = (opts.requireRepositionForReset == true)
        else
            requireRepositionForReset = (includeReposition and not alwaysMovable)
        end

        local resetDisabled
        if opts.resetDisabled ~= nil then
            resetDisabled = opts.resetDisabled
        else
            resetDisabled = function()
                if BaseDisabled() then return true end
                if requireRepositionForReset then
                    local sv = GetSV()
                    if sv and svKeys.reposition then
                        return not sv[svKeys.reposition]
                    end
                    return not self:IsRepositioning()
                end
                return false
            end
        end

        if includeReposition then
            controls[#controls + 1] = {
                type = "checkbox",
                name = opts.repositionName or opts.name or "Enable Repositioning (Drag)",
                tooltip = opts.repositionTooltip or opts.tooltip or "Allows you to drag and reposition the overlay.",
                getFunc = function()
                    local sv = GetSV()
                    if sv and svKeys.reposition then
                        return sv[svKeys.reposition] == true
                    end
                    return self:IsRepositioning()
                end,
                setFunc = function(val)
                    local flag = (val == true)
                    local sv = GetSV()
                    if sv and svKeys.reposition then
                        sv[svKeys.reposition] = flag
                    end
                    if type(opts.onRepositionSet) == "function" then
                        opts.onRepositionSet(flag)
                    else
                        self:SetRepositioning(flag)
                    end
                end,
                default = (opts.repositionDefault ~= nil) and opts.repositionDefault or ((opts.default ~= nil) and opts.default or false),
                width = "full",
                disabled = repositionDisabled,
            }
        end

        controls[#controls + 1] = {
            type = "button",
            name = opts.resetHorizontalName or "Reset Horizontal Position",
            tooltip = opts.resetHorizontalTooltip,
            func = function()
                self:ResetHorizontal()
                if type(opts.onReset) == "function" then
                    opts.onReset("horizontal")
                end
            end,
            width = "half",
            disabled = resetDisabled,
        }

        controls[#controls + 1] = {
            type = "button",
            name = opts.resetVerticalName or "Reset Vertical Position",
            tooltip = opts.resetVerticalTooltip,
            func = function()
                self:ResetVertical()
                if type(opts.onReset) == "function" then
                    opts.onReset("vertical")
                end
            end,
            width = "half",
            disabled = resetDisabled,
        }

        return controls
    end

    -- Apply initial movability and anchor
    if control then
        if alwaysMovable and frame._enabled then
            if control.SetMovable then control:SetMovable(true) end
            if control.SetMouseEnabled then control:SetMouseEnabled(true) end
            if control.SetHandler then control:SetHandler("OnMoveStop", OnMoveStop) end
        else
            if control.SetMovable then control:SetMovable(false) end
            if control.SetMouseEnabled then control:SetMouseEnabled(false) end
        end
        frame:ApplyAnchor()
    end

    return frame
end

-- =========================================================
-- TextOverlay
-- =========================================================

function KRT.CreateTextOverlay(spec)
    spec = spec or {}

    local function UI()
        return KRT.Overlay.GetUIAdapter()
    end

    local ui = UI()
    local C = ui.constants or DEFAULT_CONSTANTS

    local rawKeys = spec.svKeys or {}
    local scaleKey = (rawKeys.scale == nil) and "fontScale" or rawKeys.scale
    local repositionKey = (rawKeys.reposition == nil) and "enableReposition" or rawKeys.reposition
    local textKey = (rawKeys.text == nil) and "text" or rawKeys.text
    local colorKey = (rawKeys.color == nil) and "color" or rawKeys.color
    local alignKey = (rawKeys.alignment == nil) and (rawKeys.textSide or "textSide") or rawKeys.alignment

    local minScale = spec.minScale or 0.5
    local maxScale = spec.maxScale or 3.0
    local defaultScale = spec.defaultScale or 1.0
    local minW = spec.minWidth or spec.minW or 60
    local minH = spec.minHeight or spec.minH or 30
    local autoResize = (spec.autoResize ~= false)
    local fillLabel = (spec.fillLabel == true)
    local resizeKey = "KRT_OverlayResize_" .. tostring(spec.name or "unnamed")

    local function GetSV()
        if type(spec.getSV) == "function" then
            return spec.getSV()
        end
        return nil
    end

    local function GetClampedScale()
        local sv = GetSV()
        local raw = (sv and scaleKey and sv[scaleKey]) or defaultScale
        local num = tonumber(raw) or defaultScale
        return Clamp(num, minScale, maxScale)
    end

    -- Build underlying MovableFrame WITHOUT svKeys.scale so TLW is never double-scaled
    local frameSpec = {
        name = spec.name,
        getSV = spec.getSV,
        svKeys = {
            x = rawKeys.x,
            y = rawKeys.y,
            reposition = rawKeys.reposition,
            scale = nil,
        },
        anchorMode = spec.anchorMode,
        defaultX = spec.defaultX,
        defaultY = spec.defaultY,
        width = spec.width,
        height = spec.height,
        drawTier = (spec.drawTier == nil) and C.DT_HIGH or (spec.drawTier ~= false and spec.drawTier or nil),
        drawLayer = (spec.drawLayer == nil) and C.DL_OVERLAY or (spec.drawLayer ~= false and spec.drawLayer or nil),
        drawLevel = spec.drawLevel,
        clampedToScreen = spec.clampedToScreen,
        alwaysMovable = spec.alwaysMovable,
        dragTarget = spec.dragTarget or "child",
        dragBackdrop = spec.dragBackdrop,
        sceneFragment = spec.sceneFragment,
        detachFragmentOnReposition = spec.detachFragmentOnReposition,
        onDragStop = spec.onDragStop,
        onRepositionChanged = spec.onRepositionChanged,
        enabled = spec.enabled,
    }

    local frame = KRT.CreateMovableFrame(frameSpec)
    local control = frame.control

    -- Reuse or create CT_LABEL child
    local labelName = spec.labelName or (spec.name and (spec.name .. "_Lbl") or nil)
    local label = nil
    if labelName and ui.getControlByName then
        label = ui.getControlByName(labelName)
    end
    if not label and control and ui.createControl then
        label = ui.createControl(labelName, control, C.CT_LABEL)
    end

    if label then
        if label.SetFont then
            label:SetFont(spec.font or "ZoFontWinH1")
        end
        if label.SetVerticalAlignment then
            label:SetVerticalAlignment(C.TEXT_ALIGN_CENTER)
        end
        if label.SetHorizontalAlignment then
            local initSV = GetSV()
            local side = (initSV and alignKey and initSV[alignKey]) or spec.alignment or "center"
            label:SetHorizontalAlignment(ResolveAlignment(side, C))
        end
        if spec.color ~= nil and label.SetColor then
            label:SetColor(UnpackColor(spec.color, 1, 1, 1, 1))
        end
        if spec.wrapMode ~= nil and label.SetWrapMode then
            local wm = ResolveWrapMode(spec.wrapMode, C)
            if wm ~= nil then
                label:SetWrapMode(wm)
            end
        end
        if label.ClearAnchors then
            label:ClearAnchors()
        end
        if fillLabel then
            if label.SetAnchorFill then
                label:SetAnchorFill(control)
            elseif label.SetAnchor then
                label:SetAnchor(C.TOPLEFT, control, C.TOPLEFT, 0, 0)
            end
        else
            if label.SetAnchor then
                label:SetAnchor(C.CENTER, control, C.CENTER, 0, 0)
            end
        end
        if label.SetScale then
            label:SetScale(GetClampedScale())
        end
    end

    if frameSpec.dragTarget == "child" and label then
        frame._dragControl = label
    end

    local overlay = {
        name = spec.name,
        frame = frame,
        control = control,
        label = label,
        dragBG = frame.dragBG,
        _enabled = frame._enabled,
        _fallbackTimerId = nil,
        _resizeGeneration = 0,
    }

    local function CancelAutoHideTimer()
        if spec.mod then
            if spec.mod.CancelTimer then
                spec.mod:CancelTimer("overlay_autohide")
            elseif spec.mod.ClearTimer then
                spec.mod:ClearTimer("overlay_autohide")
            end
        end
        if overlay._fallbackTimerId ~= nil then
            local rt = KRT.GetRuntime and KRT.GetRuntime() or nil
            if rt and rt.removeCallLater then
                rt.removeCallLater(overlay._fallbackTimerId)
            elseif type(zo_removeCallLater) == "function" then
                zo_removeCallLater(overlay._fallbackTimerId)
            end
            overlay._fallbackTimerId = nil
        end
    end

    local function ScheduleAutoHideTimer(durationMs)
        CancelAutoHideTimer()
        local function OnAutoHide()
            overlay._fallbackTimerId = nil
            if not overlay:IsRepositioning() then
                overlay.frame:SetHidden(true)
            end
        end
        if spec.mod and spec.mod.SetTimer then
            spec.mod:SetTimer("overlay_autohide", durationMs, OnAutoHide)
        else
            local rt = KRT.GetRuntime and KRT.GetRuntime() or nil
            if rt and rt.callLater then
                overlay._fallbackTimerId = rt.callLater(OnAutoHide, durationMs)
            elseif type(zo_callLater) == "function" then
                overlay._fallbackTimerId = zo_callLater(OnAutoHide, durationMs)
            end
        end
    end

    local function ScheduleAutoResize()
        if not autoResize then return end
        if not (overlay.control and overlay.label) then return end

        overlay._resizeGeneration = overlay._resizeGeneration + 1
        local myGen = overlay._resizeGeneration
        local tries = 0

        local function AttemptResize()
            if myGen ~= overlay._resizeGeneration then return end
            tries = tries + 1

            local curScale = GetClampedScale()
            local tw = (overlay.label.GetTextWidth and overlay.label:GetTextWidth()) or 0
            local th = (overlay.label.GetTextHeight and overlay.label:GetTextHeight()) or 0

            if (tw <= 0 or th <= 0) and tries < 6 and type(KRT.DebounceNextFrame) == "function" then
                KRT.DebounceNextFrame(resizeKey, AttemptResize)
                return
            end

            local targetW = math.max(minW, tw * curScale + 16)
            local targetH = math.max(minH, th * curScale + 10)

            -- Only resize the TLW hitbox; never constrain an un-filled CT_LABEL's dimensions
            -- or ESO will clip/wrap text to that box on subsequent SetText calls.
            if overlay.control.SetDimensions then
                overlay.control:SetDimensions(targetW, targetH)
            end
        end

        if type(KRT.DebounceNextFrame) == "function" then
            KRT.DebounceNextFrame(resizeKey, AttemptResize)
        else
            AttemptResize()
        end
    end

    local function ResolveRepositionPlaceholder()
        local ph = spec.repositionPlaceholder
        if ph == nil then return nil, nil end
        if type(ph) == "function" then
            local a, b = ph(overlay)
            if type(a) == "table" then
                return a.text or a[1], a.color or a[2]
            end
            return a, b
        elseif type(ph) == "table" then
            return ph.text or ph[1], ph.color or ph[2]
        elseif type(ph) == "string" then
            return ph, nil
        end
        return nil, nil
    end

    function overlay:SetText(text, color)
        if not self.label then return end
        if self.label.SetText then
            self.label:SetText(text or "")
        end
        if color ~= nil and self.label.SetColor then
            self.label:SetColor(UnpackColor(color, 1, 1, 1, 1))
        end
        local scale = GetClampedScale()
        if self.label.SetScale then
            self.label:SetScale(scale)
        end
        if autoResize then
            ScheduleAutoResize()
        end
    end

    function overlay:SetAlignment(side)
        if not (self.label and self.label.SetHorizontalAlignment) then return end
        local consts = UI().constants or DEFAULT_CONSTANTS
        self.label:SetHorizontalAlignment(ResolveAlignment(side, consts))
    end

    function overlay:ApplyStyle()
        if not self.label then return end
        local sv = GetSV()

        local side = (sv and alignKey and sv[alignKey]) or spec.alignment or "center"
        self:SetAlignment(side)

        local color = (sv and colorKey and type(sv[colorKey]) == "table") and sv[colorKey] or spec.color
        local text = nil
        if sv and textKey and type(sv[textKey]) == "string" and sv[textKey] ~= "" then
            text = sv[textKey]
        elseif spec.defaultText ~= nil then
            text = spec.defaultText
        end

        if text ~= nil then
            self:SetText(text, color)
        else
            if color ~= nil and self.label.SetColor then
                self.label:SetColor(UnpackColor(color, 1, 1, 1, 1))
            end
            local scale = GetClampedScale()
            if self.label.SetScale then
                self.label:SetScale(scale)
            end
            if autoResize then
                ScheduleAutoResize()
            end
        end
    end

    function overlay:CancelAutoHide()
        CancelAutoHideTimer()
    end

    function overlay:Show(opts)
        if not self._enabled then return end
        opts = opts or {}

        CancelAutoHideTimer()

        if opts.text ~= nil then
            self:SetText(opts.text, opts.color)
        elseif opts.color ~= nil then
            if self.label and self.label.SetColor then
                self.label:SetColor(UnpackColor(opts.color, 1, 1, 1, 1))
            end
            if self.label and self.label.SetScale then
                self.label:SetScale(GetClampedScale())
            end
            if autoResize then
                ScheduleAutoResize()
            end
        else
            self:ApplyStyle()
        end

        self.frame:SetHidden(false)

        if opts.durationMs and opts.durationMs > 0 and not self:IsRepositioning() then
            ScheduleAutoHideTimer(opts.durationMs)
        end
    end

    function overlay:Hide(force)
        CancelAutoHideTimer()
        if force or not self:IsRepositioning() then
            self.frame:SetHidden(true)
        end
    end

    function overlay:SetEnabled(enabled)
        self._enabled = (enabled == true)
        CancelAutoHideTimer()
        if not self._enabled and type(KRT.CancelDebounce) == "function" then
            self._resizeGeneration = self._resizeGeneration + 1
            KRT.CancelDebounce(resizeKey)
        end

        self.frame:SetEnabled(self._enabled)

        if self._enabled then
            local sv = GetSV()
            if sv and repositionKey and sv[repositionKey] == true then
                self:SetRepositioning(true)
            end
        end
    end

    function overlay:SetRepositioning(enabled)
        local flag = (enabled == true)
        local sv = GetSV()
        if sv and repositionKey then
            sv[repositionKey] = flag
        end

        CancelAutoHideTimer()
        self.frame:SetRepositioning(flag, self.label)

        if self:IsRepositioning() and spec.repositionPlaceholder ~= nil then
            local phText, phColor = ResolveRepositionPlaceholder()
            if phText ~= nil or phColor ~= nil then
                self:SetText(phText, phColor)
            end
        end
    end

    -- Forwarded MovableFrame methods
    function overlay:GetControl()
        return self.control
    end

    function overlay:GetLabel()
        return self.label
    end

    function overlay:GetFragment()
        return self.frame:GetFragment()
    end

    function overlay:IsEnabled()
        return self._enabled == true
    end

    function overlay:ApplyAnchor()
        return self.frame:ApplyAnchor()
    end

    function overlay:ResetHorizontal()
        return self.frame:ResetHorizontal()
    end

    function overlay:ResetVertical()
        return self.frame:ResetVertical()
    end

    function overlay:IsRepositioning()
        return self.frame:IsRepositioning()
    end

    function overlay:IsHidden()
        return self.frame:IsHidden()
    end

    function overlay:SyncSceneFragments(opts)
        return self.frame:SyncSceneFragments(opts)
    end

    function overlay:SetHiddenForReason(reason, hidden)
        return self.frame:SetHiddenForReason(reason, hidden)
    end

    function overlay:SetDimensions(w, h)
        return self.frame:SetDimensions(w, h)
    end

    function overlay:AppendPositionLAMControls(controls, opts)
        local forwarded = {}
        if type(opts) == "table" then
            for k, v in pairs(opts) do
                forwarded[k] = v
            end
        end
        local userCallback = forwarded.onRepositionSet
        forwarded.onRepositionSet = function(val)
            self:SetRepositioning(val)
            if type(userCallback) == "function" then
                userCallback(val)
            end
        end
        return self.frame:AppendPositionLAMControls(controls, forwarded)
    end

    -- Apply initial SV text/color/style if available (without unhiding)
    if label then
        local initSV = GetSV()
        local initText = nil
        if initSV and textKey and type(initSV[textKey]) == "string" and initSV[textKey] ~= "" then
            initText = initSV[textKey]
        elseif spec.defaultText ~= nil then
            initText = spec.defaultText
        end
        local initColor = (initSV and colorKey and type(initSV[colorKey]) == "table") and initSV[colorKey] or spec.color
        if initColor ~= nil and label.SetColor then
            label:SetColor(UnpackColor(initColor, 1, 1, 1, 1))
        end
        if initText ~= nil and label.SetText then
            label:SetText(initText)
        end
    end

    return overlay
end

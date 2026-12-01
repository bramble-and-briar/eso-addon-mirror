local Markers = {}
Markers.__index = Markers
ESOHousing.HouseMarkers = Markers

local PIN_NAME = "ESOHousingLocalHousePin"
local ACTION_LAYER = "ESOHousingEntrance"
local UPDATE_NAME = "ESOHousingEntranceUpdate"
local VISIBLE_DISTANCE, INTERACT_DISTANCE = 1800, 800 -- ESO world coordinates are centimetres.
local MARKER_LIFT = 4 -- Metres above the calibrated ground point.
local Theme, Locale = ESOHousing.Theme, ESOHousing.Locale

local function Name(value)
    return zo_strlower((value or ""):gsub("%^.*$", ""):gsub("’", "'"):gsub("‘", "'")):gsub("[%p%s]", "")
end

function Markers.IsLocalMap()
    local kind = GetMapType()
    return kind == MAPTYPE_ZONE or kind == MAPTYPE_SUBZONE
end

-- Invert the current map's local world-to-map basis. This also handles rotated
-- maps, without changing the player's selected map or requiring fixed coordinates.
function Markers.MapToWorld(zoneId, x, y, z, mapX, mapY)
    local u, v = GetNormalizedWorldPosition(zoneId, x, y, z)
    if not (u and v) or (u == 0 and v == 0) then return end
    -- A large probe can cross one of Blackreach's coordinate regions. Try
    -- nearby samples in both directions and verify the inverse against ESO.
    for _, range in ipairs({100, 500, 2000, 10000}) do
        for _, sign in ipairs({1, -1}) do
            local step = range * sign
            local ux, vx = GetNormalizedWorldPosition(zoneId, x + step, y, z)
            local uz, vz = GetNormalizedWorldPosition(zoneId, x, y, z + step)
            if ux and vx and uz and vz then
                local a, b, c, e = ux-u, uz-u, vx-v, vz-v
                local determinant = a*e-b*c
                if math.abs(determinant) >= 1e-14 then
                    local du, dv = mapX-u, mapY-v
                    local wx = math.floor(x + step*(du*e-b*dv)/determinant + .5)
                    local wz = math.floor(z + step*(a*dv-du*c)/determinant + .5)
                    local ru, rv = GetNormalizedWorldPosition(zoneId, wx, y, wz)
                    if ru and rv and math.abs(ru-mapX) < .0002 and math.abs(rv-mapY) < .0002 then return wx, wz end
                end
            end
        end
    end
end

function Markers:New(addon)
    local markers = setmetatable({ addon = addon, entries = {}, nextScan = 0 }, self)
    if not (GetNormalizedWorldPosition and GetUnitRawWorldPosition and GetNumPOIs
        and ZO_WorldMap_GetPinManager and Set3DRenderSpaceToCurrentCamera
        and EVENT_MANAGER.RegisterForUpdate) then return markers end
    markers.available = true
    markers.camera = WINDOW_MANAGER:CreateControl("ESOHousingEntranceCamera", GuiRoot, CT_CONTROL)
    markers.camera:Create3DRenderSpace()
    markers.renderRoot = WINDOW_MANAGER:CreateTopLevelWindow("ESOHousingEntranceRenderRoot")
    markers.renderRoot:SetHidden(false)
    markers.renderRoot:SetMouseEnabled(false)
    markers.renderRoot:SetDrawLayer(DL_BACKGROUND)
    markers.renderRoot:Create3DRenderSpace()
    markers.renderRoot:SetAlpha(1)
    if ZO_SimpleSceneFragment then
        markers.worldFragment = ZO_SimpleSceneFragment:New(markers.renderRoot)
        if HUD_SCENE then HUD_SCENE:AddFragment(markers.worldFragment) end
        if HUD_UI_SCENE then HUD_UI_SCENE:AddFragment(markers.worldFragment) end
    end
    markers.world = WINDOW_MANAGER:CreateControl("ESOHousingEntranceWorldMarker", markers.renderRoot, CT_CONTROL)
    markers.world:Create3DRenderSpace()
    markers.world:Set3DRenderSpaceUsesDepthBuffer(false)
    markers.world:SetAlpha(1)
    markers.world:SetMouseEnabled(false)
    markers.world:SetHidden(true)
    markers.icon = WINDOW_MANAGER:CreateControl("ESOHousingEntranceWorldTexture",markers.world,CT_TEXTURE)
    markers.icon:Create3DRenderSpace()
    markers.icon:Set3DRenderSpaceUsesDepthBuffer(false)
    markers.icon:Set3DRenderSpaceOrigin(0,MARKER_LIFT,0)
    markers.icon:Set3DLocalDimensions(1.6,1.6)
    markers.icon:SetTexture(Theme.houseWorldMarker.path)
    markers.icon:SetTextureCoords(0,1,0,1)
    markers.icon:SetAddressMode(TEX_MODE_CLAMP)
    markers.icon:SetColor(1,1,1,1)
    markers.icon:SetAlpha(1)
    if markers.icon.SetBlendMode and TEX_BLEND_MODE_ALPHA then markers.icon:SetBlendMode(TEX_BLEND_MODE_ALPHA) end
    markers.icon:SetMouseEnabled(false)
    markers.icon:SetHidden(false)
    markers:RefreshWorldOrigin()

    local prompt = WINDOW_MANAGER:CreateTopLevelWindow("ESOHousingEntrancePrompt")
    prompt:SetDimensions(600, 64)
    prompt:SetAnchor(CENTER, GuiRoot, CENTER, 0, 106)
    prompt:SetDrawTier(DT_HIGH)
    prompt:SetMouseEnabled(false)
    prompt:SetHidden(true)
    markers.prompt = prompt
    Theme.Block(prompt, 50, 0, 500, 64, DL_BACKGROUND, 0):SetCenterColor(.025,.03,.045,.88)
    markers.promptText = Theme.Control(prompt, CT_LABEL, 0, 0, 600, 30)
    markers.promptText:SetFont("$(BOLD_FONT)|20|soft-shadow-thin")
    markers.promptText:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    markers.promptText:SetColor(.95,.93,.86,1)
    markers.promptProperty = Theme.Control(prompt, CT_LABEL, 0, 31, 600, 27)
    markers.promptProperty:SetFont("$(MEDIUM_FONT)|18|soft-shadow-thin")
    markers.promptProperty:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    markers.promptProperty:SetColor(.88,.65,.31,1)

    local manager = ZO_WorldMap_GetPinManager()
    manager:AddCustomPin(PIN_NAME, function(pinManager) markers:DrawPins(pinManager) end, nil,
        { level = 55, size = 32, texture = Theme.houseMarker.path },
        { tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION, creator = function(pin) markers:Tooltip(pin) end })
    markers.pinType = _G[PIN_NAME]
    manager:SetCustomPinEnabled(markers.pinType, true)
    ZO_MapPin.PIN_CLICK_HANDLERS[MOUSE_BUTTON_INDEX_LEFT][markers.pinType] = {{
        name = function() return Locale:Get("markerOpen") end,
        gamepadName = function() return Locale:Get("markerOpen") end,
        callback = function(pin)
            local _, tag = pin:GetPinTypeAndTag()
            addon:OpenProperty(tag.propertyId)
        end,
    }}
    -- Reuse ESO's own pins and click handlers. Only the icon getter changes;
    -- tags, ownership, tooltips, travel dialogs and left-click actions stay native.
    for _,method in ipairs({"GetFastTravelIcons","GetPOIIcon"}) do
        local original=ZO_MapPin[method]
        if original then
            ZO_MapPin[method]=function(pin,...)
                if markers:NativePropertyId(pin) then return Theme.houseMarker.path end
                return original(pin,...)
            end
        end
    end
    manager:RefreshCustomPins(markers.pinType)
    if ZO_PostHook then
        local function RefreshHousePins() manager:RefreshCustomPins(markers.pinType) end
        if ZO_WorldMap_RefreshWayshrines then ZO_PostHook("ZO_WorldMap_RefreshWayshrines",RefreshHousePins) end
        if ZO_WorldMap_RefreshAllPOIs then ZO_PostHook("ZO_WorldMap_RefreshAllPOIs",RefreshHousePins) end
    end
    EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, 50, function() markers:Update() end)
    return markers
end

function Markers:Scan()
    self.entries = {}
    if not self.available or not Markers.IsLocalMap() then return end
    local names, seen = {}, {}
    -- Housing travel nodes expose the house ID directly, including unowned
    -- properties. Prefer this over matching localized place names.
    if GetNumFastTravelNodes and GetFastTravelNodeHouseId and GetFastTravelNodeInfo then
        for node = 1, GetNumFastTravelNodes() do
            local id = GetFastTravelNodeHouseId(node)
            if self.addon.catalog.propertyById[id] and not seen[id] then
                local _, _, u, v, _, _, _, shown = GetFastTravelNodeInfo(node)
                if shown and u >= 0 and u <= 1 and v >= 0 and v <= 1 then
                    self.entries[#self.entries + 1] = { propertyId = id, mapX = u, mapY = v }
                    seen[id] = true
                end
            end
        end
    end
    local zoneIndex = GetCurrentMapZoneIndex()
    if not zoneIndex or zoneIndex < 1 then return end
    for id, group in pairs(self.addon.catalog.propertyById) do
        if not seen[id] then
            local collectible = GetCollectibleIdForHouse(id)
            if collectible and collectible > 0 then names[Name(GetCollectibleName(collectible))] = group end
            if Name(group.property) ~= "" then names[Name(group.property)] = group end
        end
    end
    for index = 1, GetNumPOIs(zoneIndex) do
        local poiName = GetPOIInfo(zoneIndex, index)
        local group = names[Name(poiName)]
        if group and not seen[group.propertyId]
            and (not GetPOIType or not POI_TYPE_HOUSE or GetPOIType(zoneIndex,index) == POI_TYPE_HOUSE) then
            local u, v, _, _, shown = GetPOIMapInfo(zoneIndex, index)
            if shown and u >= 0 and u <= 1 and v >= 0 and v <= 1 then
                self.entries[#self.entries + 1] = { propertyId = group.propertyId, mapX = u, mapY = v }
                seen[group.propertyId] = true
            end
        end
    end
end

function Markers:EntrancePoints()
    local points = {}
    for id,point in pairs(ESOHousing.Presentation.entrances or {}) do points[id]=point end
    for id,point in pairs(ESOHousingSettings.entranceAnchors or {}) do points[tonumber(id) or id]=point end
    return points
end

function Markers:NativePropertyId(pin)
    if not Markers.IsLocalMap() then return end
    if pin.IsFastTravelWayShrine and pin:IsFastTravelWayShrine() then
        local id=GetFastTravelNodeHouseId(pin:GetFastTravelNodeIndex())
        if self.addon.catalog.propertyById[id] then return id end
    elseif pin.IsPOI and pin:IsPOI() then
        local zone,index=pin:GetPOIZoneIndex(),pin:GetPOIIndex()
        if GetPOIType(zone,index)~=POI_TYPE_HOUSE then return end
        if not self.nativeNames then
            self.nativeNames={}
            for id,group in pairs(self.addon.catalog.propertyById) do
                self.nativeNames[Name(group.property)]=id
                local collectible=GetCollectibleIdForHouse(id)
                if collectible and collectible>0 then self.nativeNames[Name(GetCollectibleName(collectible))]=id end
            end
            self.nativeNames[""]=nil
        end
        return self.nativeNames[Name(GetPOIInfo(zone,index))]
    end
end

function Markers:AddNativeGalleryAction(kind)
    local right=ZO_MapPin.PIN_CLICK_HANDLERS[MOUSE_BUTTON_INDEX_RIGHT]
    if not right then return end
    self.nativeActionKinds=self.nativeActionKinds or {}
    if self.nativeActionKinds[kind] then return end
    self.nativeActionKinds[kind]=true
    right[kind]=right[kind] or {}
    right[kind][#right[kind]+1]={
        name=function()return Locale:Get("markerOpen")end,
        gamepadName=function()return Locale:Get("markerOpen")end,
        show=function(pin)return self:NativePropertyId(pin)~=nil end,
        callback=function(pin)
            local id=self:NativePropertyId(pin)
            if id then self.addon:OpenProperty(id) end
        end,
    }
end

function Markers:StyleNativeHousePins(manager)
    local represented={}
    if not manager.GetActiveObjects then return represented end
    for _,pin in pairs(manager:GetActiveObjects()) do
        local id=self:NativePropertyId(pin)
        if id or pin.esohousingStyled then
            local icon,_,glow
            if pin.IsFastTravelWayShrine and pin:IsFastTravelWayShrine() then
                icon,_,glow=pin:GetFastTravelIcons()
            elseif pin.IsPOI and pin:IsPOI() then icon=pin:GetPOIIcon() end
            if icon and pin.backgroundControl then pin.backgroundControl:SetTexture(icon) end
            if pin.highlightControl then
                pin.highlightControl:SetHidden(not glow)
                if glow then pin.highlightControl:SetTexture(glow) end
            end
            pin.esohousingStyled=id~=nil
        end
        if id then
            represented[id]=true
            local kind=pin:GetPinTypeAndTag()
            self:AddNativeGalleryAction(kind)
        end
    end
    return represented
end

function Markers:DrawPins(manager)
    self:Scan()
    local represented=self:StyleNativeHousePins(manager)
    local points=self:EntrancePoints()
    local zoneIndex=GetCurrentMapZoneIndex()
    local mapZone=GetZoneId and zoneIndex and GetZoneId(zoneIndex)
    for _,entry in ipairs(self.entries) do
        -- A second pin on top would intercept native house travel clicks.
        -- Use a gallery-only fallback only when ESO has no native pin here.
        if not represented[entry.propertyId] then
            local u,v=entry.mapX,entry.mapY
            local point=points[entry.propertyId]
            if point and point.zoneId==mapZone then
                local x,y=GetNormalizedWorldPosition(point.zoneId,point.x,point.y,point.z)
                if x and y and x>0 and x<1 and y>0 and y<1 then u,v=x,y end
            end
            manager:CreatePin(self.pinType or _G[PIN_NAME],entry,u,v)
        end
    end
end

function Markers:Tooltip(pin)
    local _, tag = pin:GetPinTypeAndTag()
    local group = self.addon.catalog.propertyById[tag.propertyId]
    if not group then return end
    local authors = {}
    for _, builder in ipairs(group.builders) do authors[#authors + 1] = Locale.language == "ru" and builder.nameRu or builder.name end
    SetTooltipText(InformationTooltip, string.format(Locale:Get("markerTooltip"),
        self.addon.catalog:PropertyName(group), Locale:BuildCount(#group.houses),
        string.format(Locale:Get("propertyAuthors"), table.concat(authors, " · "))))
end

function Markers:SetActive(entry)
    self.active = entry
    if not self.available then return end
    self.prompt:SetHidden(not entry)
    if entry and not self.actionLayer then
        PushActionLayerByName(ACTION_LAYER)
        self.actionLayer = true
    elseif not entry and self.actionLayer then
        RemoveActionLayerByName(ACTION_LAYER)
        self.actionLayer = false
    end
end

function Markers:Hide()
    self:SetActive(nil)
    if self.world then self.world:SetHidden(true) end
end

function Markers:RefreshWorldOrigin()
    if not self.available then return end
    -- Match HarvestMap/IQCustom: one root carries ESO's floating render origin;
    -- descendant pins use raw world metres and inherit that root transform.
    local x,y,z = WorldPositionToGuiRender3DPosition(0,0,0)
    self.renderRoot:Set3DRenderSpaceOrigin(x,y,z)
end

function Markers:RefreshCatalog()
    self.nativeNames=nil
    self.nextScan, self.worldZoneId, self.worldEntries = 0, nil, nil
    self:Hide()
    if self.available then ZO_WorldMap_GetPinManager():RefreshCustomPins(self.pinType) end
end

function Markers:LocateEntrances(zoneId, x, y, z)
    local originalMap = GetCurrentMapId()
    local changedMap = not DoesCurrentMapMatchMapForPlayerLocation()
    local entries, anchored = {}, {}
    local overrides = ESOHousingSettings.entranceAnchors or {}
    for id, point in pairs(self:EntrancePoints()) do
        local propertyId = tonumber(id)
        if self.addon.catalog.propertyById[propertyId] and type(point) == "table" and point.zoneId == zoneId
            and type(point.x) == "number" and type(point.y) == "number" and type(point.z) == "number" then
            entries[#entries + 1] = {propertyId=propertyId,x=point.x,y=point.y,z=point.z,source=overrides[propertyId] and "anchor" or "calibrated"}
            anchored[propertyId] = true
        end
    end
    local ok, scanError = pcall(function()
        if changedMap then SetMapToPlayerLocation() end
        if not DoesCurrentMapMatchMapForPlayerLocation() then return end
        self:Scan()
        for _, entry in ipairs(self.entries) do
            local wx, wz = Markers.MapToWorld(zoneId, x, y, z, entry.mapX, entry.mapY)
            if wx and wz and not anchored[entry.propertyId] then entries[#entries + 1] = { propertyId = entry.propertyId, x = wx, z = wz, source="map" } end
        end
    end)
    if changedMap then SetMapToMapId(originalMap) end
    self.lastScanError = not ok and tostring(scanError) or nil
    self.worldZoneId, self.worldEntries = zoneId, entries
end

function Markers:Update()
    if not self.available then return end
    local blocked = not IsPlayerActivated() and "inactive" or not IsGameCameraActive() and "camera"
        or self.addon.browsing and "gallery" or self.addon.guideOpen and "guide"
        or not (SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")) and "menu" or GetCurrentZoneHouseId() ~= 0 and "inside-house"
        or (ZO_GetChatSystem and ZO_GetChatSystem():IsTextEntryOpen()) and "chat"
        or IsUnitInCombat("player") and "combat" or IsUnitDead("player") and "dead"
    if blocked then self.status = blocked; self:Hide(); return end
    local now = GetFrameTimeMilliseconds()
    local zoneId, px, py, pz = GetUnitRawWorldPosition("player")
    if not zoneId or zoneId <= 0 then self.status = "no-world-position"; self:Hide(); return end
    self:RefreshWorldOrigin()
    if self.worldZoneId ~= zoneId or now >= self.nextScan then
        self.nextScan = now + 2000
        self:LocateEntrances(zoneId, px, py, pz)
    end
    local nearest, nearestDistance, wx, wz
    self.closestDistance, self.closestPropertyId, self.closestSource = nil, nil, nil
    for _, entry in ipairs(self.worldEntries or {}) do
        local x, z = entry.x, entry.z
        if x and z then
            local distance = math.sqrt((x-px)^2 + (z-pz)^2)
            if not self.closestDistance or distance < self.closestDistance then
                self.closestDistance, self.closestPropertyId, self.closestSource = distance, entry.propertyId, entry.source
            end
            if distance <= VISIBLE_DISTANCE and (not nearestDistance or distance < nearestDistance) then
                nearest, nearestDistance, wx, wz = entry, distance, x, z
            end
        end
    end
    if not nearest then self.status = #self.worldEntries == 0 and "no-entrance-coordinates" or "out-of-range"; self:Hide(); return end
    local height = nearest.y or py
    self.world:Set3DRenderSpaceOrigin(wx/100,height/100,wz/100)
    local heading = GetPlayerCameraHeading and GetPlayerCameraHeading() or math.atan2(px-wx,pz-wz)
    self.world:Set3DRenderSpaceOrientation(0,heading,0)
    self.world:SetAlpha(1)
    self.icon:Set3DRenderSpaceOrigin(0,MARKER_LIFT,0)
    self.icon:Set3DLocalDimensions(1.6,1.6)
    self.icon:SetAlpha(1)
    self.world:SetHidden(false)
    -- Aiming compares two points in render space; rendering itself uses the
    -- inherited root -> raw-metre pin -> local-height texture hierarchy above.
    local x,y,z = WorldPositionToGuiRender3DPosition(math.floor(wx+.5),height+MARKER_LIFT*100,math.floor(wz+.5))
    Set3DRenderSpaceToCurrentCamera(self.camera:GetName())
    local fx, fy, fz = self.camera:Get3DRenderSpaceForward()
    local cx, cy, cz = self.camera:Get3DRenderSpaceOrigin()
    local dx, dy, dz = x-cx, y-cy, z-cz
    local length = math.sqrt(dx*dx+dy*dy+dz*dz)
    local forward = length > 0 and (dx*fx+dy*fy+dz*fz)/length or -1
    local aimed = forward >= .985
    local action, name = GetGameCameraInteractableActionInfo()
    local nativeTarget = action and action ~= "" and name and name ~= ""
    local key = ZO_Keybindings_GetBindingStringFromAction("GAME_CAMERA_INTERACT")
    local canInteract = aimed and nearestDistance <= INTERACT_DISTANCE and not nativeTarget and not IsGameCameraUIModeActive()
        and type(key) == "string" and key ~= ""
    self.status = canInteract and "interactable" or "visible"
    self.icon:SetTexture(canInteract and Theme.houseMarkerNear.path or Theme.houseWorldMarker.path)
    self:SetActive(canInteract and nearest or nil)
    if canInteract then
        self.promptText:SetText(string.format(Locale:Get("markerInteract"), key))
        self.promptProperty:SetText(self.addon.catalog:PropertyName(self.addon.catalog.propertyById[nearest.propertyId]))
    end
end

function Markers:Debug()
    if not d then return end
    self.nextScan = 0
    self:Update()
    local zoneId = GetUnitRawWorldPosition and GetUnitRawWorldPosition("player") or 0
    local distance = self.closestDistance and string.format("%.1fm", self.closestDistance/100) or "none"
    local scene = SCENE_MANAGER.GetCurrentSceneName and SCENE_MANAGER:GetCurrentSceneName()
        or (SCENE_MANAGER:IsShowing("hud") and "hud" or (SCENE_MANAGER:IsShowing("hudui") and "hudui" or "menu"))
    local texture = self.icon and self.icon.IsTextureLoaded and self.icon:IsTextureLoaded() and "loaded" or "pending"
    local facing = self.icon and self.icon.Is3DQuadFacingCamera and self.icon:Is3DQuadFacingCamera() and "yes" or "no"
    d(string.format("ESOHousing: renderer=world-pin status=%s scene=%s zone=%s house=%s entrances=%d nearest=%s distance=%s source=%s texture=%s facing=%s",
        self.status or (self.available and "waiting" or "unavailable"), scene, tostring(zoneId),
        tostring(GetCurrentZoneHouseId and GetCurrentZoneHouseId() or 0), #(self.worldEntries or {}),
        tostring(self.closestPropertyId or "none"), distance, self.closestSource or "none", texture, facing))
    if self.renderRoot and self.world then
        local x,y,z=self.renderRoot:Get3DRenderSpaceOrigin()
        local hidden=self.icon.IsControlHidden and self.icon:IsControlHidden() or self.world:IsHidden()
        d(string.format("ESOHousing: origin=%.2f,%.2f,%.2f hidden=%s hudFragment=%s alpha=%s",
            x,y,z,tostring(hidden),tostring(self.worldFragment~=nil),tostring(self.icon.GetAlpha and self.icon:GetAlpha() or 1)))
    end
    if self.lastScanError then d("ESOHousing: "..self.lastScanError) end
end

function Markers:SaveEntrance(propertyId, reset)
    local group = self.addon.catalog.propertyById[propertyId]
    if not group or not IsPlayerActivated() or GetCurrentZoneHouseId() ~= 0 then
        if d then d(Locale:Get("anchorHelp")) end
        return false
    end
    ESOHousingSettings.entranceAnchors = ESOHousingSettings.entranceAnchors or {}
    if reset then ESOHousingSettings.entranceAnchors[propertyId] = nil
    else
        local zoneId, x, y, z = GetUnitRawWorldPosition("player")
        if not zoneId or zoneId <= 0 then return false end
        ESOHousingSettings.entranceAnchors[propertyId] = {zoneId=zoneId,x=x,y=y,z=z}
    end
    self.worldZoneId, self.nextScan = nil, 0
    self:Hide()
    if self.available then ZO_WorldMap_GetPinManager():RefreshCustomPins(self.pinType) end
    if d then d(string.format(Locale:Get(reset and "anchorReset" or "anchorSaved"), self.addon.catalog:PropertyName(group))) end
    return true
end

function Markers:Interact()
    self:Update()
    local entry = self.active
    if not entry then return false end
    self:Hide()
    self.addon:OpenProperty(entry.propertyId)
    return true
end

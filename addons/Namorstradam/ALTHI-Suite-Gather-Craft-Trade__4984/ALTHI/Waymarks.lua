-- Private manual world-waymark prototype. No route generation or movement calls.
local A=ALTHarvestItems
local cameraName='ALTHarvestItemsWaymarkCamera'
local ticker='ALTHarvestItemsWaymarks'
local styleKeys={stone='WAY_STONE',wood='WAY_WOOD',random='WAY_RANDOM',signwood='WAY_SIGNWOOD',
    cairn='WAY_CAIRN',crosswood='WAY_CROSSWOOD',slab='WAY_SLAB',fishing='WAY_FISHING',treasure='WAY_TREASURE',thieves='WAY_THIEVES'}
A.waymarkStyleKeys=styleKeys
A.waymarkStyleOrder={'stone','wood','signwood','cairn','crosswood','slab','fishing','treasure','thieves','random'}
local upright={signwood={1.6,1.6},cairn={1.5,0.75},crosswood={1.6,1.6},slab={1.3,1.1},
    fishing={1.1,1.5},treasure={1.1,1.5},thieves={1.1,1.5}}
function A:WaymarkStyleChoices()
    local names,values={},{}
    for _,key in ipairs(self.waymarkStyleOrder) do names[#names+1]=self:T(styleKeys[key]); values[#values+1]=key end
    return names,values
end
local maxStored,maxVisible,range=200,24,10000 -- raw coordinates: centimetres
local function finite(n) return type(n)=='number' and n==n and math.abs(n)<math.huge end
local function valid(mark)
    return type(mark)=='table' and finite(mark.x) and finite(mark.y) and finite(mark.z)
        and finite(mark.dx) and finite(mark.dz) and mark.dx^2+mark.dz^2>0.00001
end
function A:WaymarkState()
    self.db.waymarks=self.db.waymarks or {enabled=false,nextId=0,worlds={}}
    self.db.waymarks.woodVolume=true;self.db.waymarks.woodLayers=true;self.db.waymarks.woodLayerCount=10
    return self.db.waymarks
end
function A:WaymarkStyle()
    local style=self:WaymarkState().style
    return styleKeys[style] and style or 'stone'
end
function A:SetWaymarkStyle(style)
    if not styleKeys[style] then return end
    self:WaymarkState().style=style
    if self.mainSettings then self:RefreshMainSettings() end
    self:Say(self:T('WAY_STYLE')..': '..self:T(styleKeys[style]))
end
function A:CycleWaymarkStyle()
    local nextStyle={stone='wood',wood='random',random='stone'}
    self:SetWaymarkStyle(nextStyle[self:WaymarkStyle()] or 'stone')
end
function A:WaymarkTexture(mark)
    local style=styleKeys[mark.style] and mark.style~='random' and mark.style or 'stone'
    return 'ALTHI/art/waymark_'..style..'.dds'
end
function A:WaymarkOpacity()
    local value=tonumber(self:WaymarkState().opacity)
    if not finite(value) then return 0.6 end
    return math.max(0,math.min(1,value))
end
function A:SetWaymarkOpacity(value)
    value=tonumber(value)
    if not finite(value) then return end
    self:WaymarkState().opacity=math.max(0,math.min(1,value))
    self:UpdateWaymarks()
    if self.mainSettings then self:RefreshMainSettings() end
end
function A:WaymarksSupported()
    return type(GetUnitRawWorldPosition)=='function' and type(WorldPositionToGuiRender3DPosition)=='function'
        and type(Set3DRenderSpaceToCurrentCamera)=='function' and type(GuiRoot.Create3DRenderSpace)=='function'
end
function A:WaymarkHud()
    return not (IsUnitInDungeon and IsUnitInDungeon('player')) and not self.waymarksLoading and (not SCENE_MANAGER or not SCENE_MANAGER.IsShowing
        or SCENE_MANAGER:IsShowing('hud') or SCENE_MANAGER:IsShowing('hudui'))
end
function A:WaymarkPosition()
    if not self:WaymarksSupported() or not self:WaymarkHud() then return end
    local zone,x,y,z=GetUnitRawWorldPosition('player')
    if zone and zone>0 and finite(x) and finite(y) and finite(z) then return zone,x,y,z end
end
function A:WaymarkList(zone,create)
    local worlds=self:WaymarkState().worlds; local server=GetWorldName()
    if create then worlds[server]=worlds[server] or {}; worlds[server][zone]=worlds[server][zone] or {} end
    return worlds[server] and worlds[server][zone]
end
function A:WaymarkRoot()
    if not self.waymarkRoot then
        local root=WINDOW_MANAGER:CreateTopLevelWindow('ALTHarvestItemsWaymarkRoot')
        root:SetAnchorFill(GuiRoot); root:SetMouseEnabled(false)
        root:SetDrawTier(DT_LOW); root:SetDrawLayer(DL_BACKGROUND); root:SetDrawLevel(0)
        root:SetHidden(false); self.waymarkRoot=root
        self.waymarkFragment=ZO_SimpleSceneFragment:New(root)
        HUD_SCENE:AddFragment(self.waymarkFragment)
        HUD_UI_SCENE:AddFragment(self.waymarkFragment)
    end
    return self.waymarkRoot
end
function A:ReportWaymarks()
    local zone=self:WaymarkPosition()
    local list=zone and self:WaymarkList(zone) or {}
    self:Say(string.format(self:T('WAY_DIAG'),zone or 0,#(list or {}),self.waymarkNearby or 0,
        self.waymarkSubmitted or 0,self:T(self:WaymarkHud() and 'ON' or 'OFF'),
        self:T(self.waymarkRoot and not self.waymarkRoot:IsHidden() and 'ON' or 'OFF')))
end
function A:WaymarkDirection()
    if not self.waymarkCamera then
        local control=WINDOW_MANAGER:CreateControl(cameraName,self:WaymarkRoot(),CT_CONTROL)
        control:Create3DRenderSpace(); control:SetHidden(true); self.waymarkCamera=control
    end
    Set3DRenderSpaceToCurrentCamera(cameraName)
    local x,_,z=self.waymarkCamera:Get3DRenderSpaceForward()
    if not finite(x) or not finite(z) then return end
    local length=math.sqrt(x*x+z*z)
    if length<0.001 then return end
    return x/length,z/length
end
function A:NearestWaymark(radius)
    local zone,x,y,z=self:WaymarkPosition(); if not zone then return end
    local list=self:WaymarkList(zone); if not list then return end
    local best,index,distance
    for i=1,math.min(#list,maxStored) do
        local mark=list[i]
        if valid(mark) then
            local horizontal=(mark.x-x)^2+(mark.z-z)^2
            local d=horizontal+(mark.y-y)^2
            if horizontal<=radius^2 and math.abs(mark.y-y)<=250 and (not distance or d<distance) then best,index,distance=mark,i,d end
        end
    end
    return best,index,list
end
function A:AddWaymark()
    local zone,x,y,z=self:WaymarkPosition()
    if not zone then self:Say(self:T('WAY_UNAVAILABLE')); return end
    local dx,dz=self:WaymarkDirection()
    if not dx then self:Say(self:T('WAY_LOOK')); return end
    local state=self:WaymarkState(); local list=self:WaymarkList(zone,true)
    local mark=self:NearestWaymark(150)
    if not mark then
        if #list>=maxStored then self:Say(self:T('WAY_LIMIT')); return end
        local style=self:WaymarkStyle()
        if style=='random' then style=math.random(2)==1 and 'stone' or 'wood' end
        state.nextId=state.nextId+1; mark={id=state.nextId,style=style}; list[#list+1]=mark
        self:Say(self:T('WAY_ADDED'))
    else self:Say(self:T('WAY_UPDATED')) end
    mark.x,mark.y,mark.z=x,y+25,z; mark.dx,mark.dz=dx,dz
    state.enabled=true; self:RefreshWaymarkTicker()
    if self.mainSettings then self:RefreshMainSettings() end
end
function A:RemoveWaymark()
    local mark,index,list=self:NearestWaymark(600)
    if not mark then self:Say(self:T('WAY_NONE')); return end
    table.remove(list,index); self:Say(self:T('WAY_REMOVED')); self:RefreshWaymarkTicker()
end
function A:TurnWaymark(degrees)
    local mark=self:NearestWaymark(600)
    if not mark then self:Say(self:T('WAY_NONE')); return end
    local angle=math.rad(degrees); local c,s=math.cos(angle),math.sin(angle)
    mark.dx,mark.dz=mark.dx*c+mark.dz*s,mark.dz*c-mark.dx*s
    self:UpdateWaymarks(); self:Say(self:T('WAY_TURNED'))
end
function A:ShiftWaymarkHeight(centimetres)
    local mark=self:NearestWaymark(600)
    if not mark then self:Say(self:T('WAY_NONE')); return end
    local offset=tonumber(mark.offsetY) or 0
    mark.offsetY=math.max(-200,math.min(200,offset+centimetres))
    self:UpdateWaymarks(); self:Say(string.format(self:T('WAY_HEIGHT'),mark.offsetY))
end
function A:AlignWaymark()
    local mark=self:NearestWaymark(600)
    if not mark then self:Say(self:T('WAY_NONE')); return end
    local x,z=self:WaymarkDirection()
    if not x then self:Say(self:T('WAY_LOOK')); return end
    mark.dx,mark.dz=x,z; self:UpdateWaymarks(); self:Say(self:T('WAY_TURNED'))
end
function A:HideWaymarks()
    for _,control in ipairs(self.waymarkControls or {}) do control:SetHidden(true) end
end
function A:UpdateWaymarks()
    self.waymarkNearby,self.waymarkSubmitted=0,0
    if not self:WaymarkState().enabled then self:HideWaymarks(); return end
    local zone,x,y,z=self:WaymarkPosition()
    if not zone then self:HideWaymarks(); return end
    local list=self:WaymarkList(zone) or {}; local near={}
    for i=1,math.min(#list,maxStored) do
        local mark=list[i]
        if valid(mark) then
            local distance=(mark.x-x)^2+(mark.y-y)^2+(mark.z-z)^2
            if distance<=range^2 then near[#near+1]={mark=mark,distance=distance,index=i} end
        end
    end
    self.waymarkNearby=#near
    table.sort(near,function(a,b) return a.distance==b.distance and a.index<b.index or a.distance<b.distance end)
    self.waymarkControls=self.waymarkControls or {}
    local drawOrder={}
    if #near>0 then
        self:WaymarkDirection()
        local cx,cy,cz=self.waymarkCamera:Get3DRenderSpaceOrigin()
        for i=1,math.min(#near,maxVisible) do
            local mark=near[i].mark; local spec=upright[mark.style]
            local height=mark.y+(mark.offsetY or 0)+(self.waymarkVisibilityTest and 150 or spec and (spec[2]*50-25) or 0)
            local gx,gy,gz=WorldPositionToGuiRender3DPosition(math.floor(mark.x),math.floor(height),math.floor(mark.z))
            drawOrder[#drawOrder+1]={entry=near[i],distance=(gx-cx)^2+(gy-cy)^2+(gz-cz)^2}
        end
        table.sort(drawOrder,function(a,b)
            return a.distance==b.distance and a.entry.index<b.entry.index or a.distance>b.distance
        end)
        for rank,entry in ipairs(drawOrder) do entry.entry.drawLevel=rank end
    end
    for i=1,math.min(#near,maxVisible) do
        local control=self.waymarkControls[i]
        if not control then
            control=WINDOW_MANAGER:CreateControl('ALTHarvestItemsWayArrow'..i,self:WaymarkRoot(),CT_TEXTURE)
            control:Create3DRenderSpace(); control:SetMouseEnabled(false)
            control:SetDrawTier(DT_LOW); control:SetDrawLayer(DL_BACKGROUND); control:SetDrawLevel(1)
            control:SetDimensions(32,32); control:Set3DLocalDimensions(1.4,1.8)
            control:Set3DRenderSpaceUsesDepthBuffer(true) -- world geometry must occlude markers, including diagnostic mode
            self.waymarkControls[i]=control
        end
        local mark=near[i].mark
        -- Far markers first, then near ones: transparent sprite rectangles
        -- must not erase already drawn distant signs through the depth buffer.
        control.waymarkDrawLevel=near[i].drawLevel
        control:SetDrawLevel(control.waymarkDrawLevel)
        local spec=upright[mark.style]
        control:Set3DLocalDimensions(spec and spec[1] or 1.4,spec and spec[2] or 1.8)
        local texture=self:WaymarkTexture(mark)
        if control.waymarkTexture~=texture then control:SetTexture(texture); control.waymarkTexture=texture end
        local height=mark.y+(mark.offsetY or 0)+(self.waymarkVisibilityTest and 150 or spec and (spec[2]*50-25) or 0)
        local gx,gy,gz=WorldPositionToGuiRender3DPosition(math.floor(mark.x),math.floor(height),math.floor(mark.z))
        control:Set3DRenderSpaceOrigin(gx,gy,gz)
        local length=math.sqrt(mark.dx^2+mark.dz^2); local dx,dz=mark.dx/length,mark.dz/length
        if self.waymarkVisibilityTest then
            control:Set3DRenderSpaceForward(self.waymarkCamera:Get3DRenderSpaceForward())
            control:Set3DRenderSpaceRight(self.waymarkCamera:Get3DRenderSpaceRight())
            control:Set3DRenderSpaceUp(self.waymarkCamera:Get3DRenderSpaceUp())
        elseif spec then
            if spec[3] and self.waymarkCamera then
                local vx,_,vz=self.waymarkCamera:Get3DRenderSpaceForward()
                local norm=math.sqrt(vx*vx+vz*vz)
                if norm>0.001 then dx,dz=vz/norm,-vx/norm end
            end
            -- Upright thin artwork; the right-pointing arrow follows the saved heading.
            control:Set3DRenderSpaceForward(-dz,0,dx)
            control:Set3DRenderSpaceRight(dx,0,dz)
            control:Set3DRenderSpaceUp(0,1,0)
        else
            control:Set3DRenderSpaceForward(0,1,0)
            control:Set3DRenderSpaceRight(dz,0,-dx)
            control:Set3DRenderSpaceUp(dx,0,dz)
        end
        local alpha=self:WaymarkOpacity()*math.max(0.25,0.85-0.6*math.sqrt(near[i].distance)/range)
        control:SetColor(1,1,1,alpha)
        if self.RenderWoodWaymarkVolume then self:RenderWoodWaymarkVolume(control,mark,dx,dz,alpha) end
        control.waymarkId=mark.id; control:SetHidden(false)
        self.waymarkSubmitted=self.waymarkSubmitted+1
    end
    for i=math.min(#near,maxVisible)+1,#self.waymarkControls do self.waymarkControls[i]:SetHidden(true) end
end
function A:RefreshWaymarkTicker()
    local state=self:WaymarkState(); local any=false
    for _,list in pairs(state.worlds[GetWorldName()] or {}) do if #list>0 then any=true; break end end
    local wanted=state.enabled and any and not self.waymarksLoading and self:WaymarksSupported()
    if wanted and not self.waymarkTicker then
        self.waymarkTicker=true; EVENT_MANAGER:RegisterForUpdate(ticker,250,function() self:UpdateWaymarks() end)
    elseif not wanted and self.waymarkTicker then
        EVENT_MANAGER:UnregisterForUpdate(ticker); self.waymarkTicker=nil
    end
    if wanted then self:UpdateWaymarks() else self:HideWaymarks() end
end
function A:SetWaymarksVisible(value)
    if value and not self:WaymarksSupported() then self:Say(self:T('WAY_UNAVAILABLE')); return end
    self:WaymarkState().enabled=value==true; self:RefreshWaymarkTicker()
    self:Say(self:T('WAY_VISIBLE')..': '..self:T(value and 'ON' or 'OFF'))
    if self.mainSettings then self:RefreshMainSettings() end
end
local command=A.Command
function A:Command(text)
    local action=text:match('^%s*way%s+([%a]+)%s*$')
    if action then
        if styleKeys[action] then self:SetWaymarkStyle(action)
        elseif action=='status' then self:UpdateWaymarks(); self:ReportWaymarks()
        elseif action=='check' then
            self.waymarkVisibilityTest=not self.waymarkVisibilityTest
            self:SetWaymarksVisible(true)
            self:Say(self:T('WAY_CHECK')..': '..self:T(self.waymarkVisibilityTest and 'ON' or 'OFF'))
            self:ReportWaymarks()
        elseif action=='add' then self:AddWaymark() elseif action=='remove' then self:RemoveWaymark()
        elseif action=='up' then self:ShiftWaymarkHeight(10) elseif action=='down' then self:ShiftWaymarkHeight(-10)
        elseif action=='normal' then self.waymarkVisibilityTest=nil; self:UpdateWaymarks()
        elseif action=='left' then self:TurnWaymark(-15) elseif action=='right' then self:TurnWaymark(15)
        elseif action=='align' then self:AlignWaymark()
        elseif action=='on' or action=='off' then self:SetWaymarksVisible(action=='on') else self:Say(self:T('WAY_HELP')) end
        return
    elseif text:match('^%s*way%s*$') then self:Say(self:T('WAY_HELP')); return end
    return command(self,text)
end
local language=A.InitializeLanguage
function A:InitializeLanguage()
    language(self)
    for _,suffix in ipairs({'ADD','REMOVE','LEFT','RIGHT','ALIGN','TOGGLE','UP','DOWN'}) do
        ZO_CreateStringId('SI_BINDING_NAME_ALTHARVESTITEMS_WAY_'..suffix,self:T('WAY_BIND_'..suffix))
    end
end
local refresh=A.RefreshMainSettings
function A:RefreshMainSettings()
    refresh(self)
    if self.mainSettings.waymarkOpacity then
        self.mainSettings.waymarkOpacitySync=true
        self.mainSettings.waymarkOpacity:SetValue(self:WaymarkOpacity()*100)
        self.mainSettings.waymarkOpacityLabel:SetText(self:T('WAY_OPACITY')..': '..math.floor(self:WaymarkOpacity()*100+0.5)..'%')
        self.mainSettings.waymarkOpacitySync=nil
    end
    if self.mainSettings.waymarkStyle then self.mainSettings.waymarkStyle:SetText(self:T('WAY_STYLE')..': '..self:T(styleKeys[self:WaymarkStyle()])) end
    if self.mainSettings.waymarks then self.mainSettings.waymarks:SetText(self:T('WAY_VISIBLE')..': '..self:T(self:WaymarkState().enabled and 'ON' or 'OFF')) end
end
local initialize=A.Initialize
function A:Initialize()
    self.waymarksLoading=true
    initialize(self)
    self.waymarksLoading=nil; self:RefreshWaymarkTicker()
    EVENT_MANAGER:RegisterForEvent('ALTHarvestItemsWaymarkExit',EVENT_PLAYER_DEACTIVATED,function()
        self.waymarksLoading=true; self:RefreshWaymarkTicker()
    end)
    EVENT_MANAGER:RegisterForEvent('ALTHarvestItemsWaymarkEnter',EVENT_PLAYER_ACTIVATED,function()
        self.waymarksLoading=nil; self:RefreshWaymarkTicker()
    end)
end

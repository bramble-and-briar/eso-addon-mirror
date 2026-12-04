-- Bounded native marker layers/shells and painted contact patches.
local A=ALTHarvestItems
local maxModels,maxParts=6,96
local boardDepth,postDepth=0.12,0.14
local profiles={}
local function make(style,w,h,outlines,post,bands,boardUV,postUV)
    local function px(x) return (x/512-.5)*w end
    local function py(y) return (1-y/512)*h end
    local faces={{role='back',x=0,y=h/2,z=-boardDepth/2,width=w,height=h,
        right={-1,0,0},up={0,1,0},uv={1,0,0,1},shade=.9}}
    for band,outline in ipairs(outlines) do
        for i,p in ipairs(outline) do
            local q=outline[i%#outline+1]
            local x1,y1,x2,y2=px(p[1]),py(p[2]),px(q[1]),py(q[2])
            local length=math.sqrt((x2-x1)^2+(y2-y1)^2)
            faces[#faces+1]={role='edge'..band..'_'..i,x=(x1+x2)/2,y=(y1+y2)/2,z=0,
                width=length,height=boardDepth,right={(x2-x1)/length,(y2-y1)/length,0},up={0,0,-1},uv=boardUV,shade=.82}
        end
    end
    local left,right,top,bottom=post[1],post[2],post[3],post[4]
    local centre=(px(left)+px(right))/2
    faces[#faces+1]={role='postLeft',x=px(left),y=(py(top)+py(bottom))/2,z=0,width=postDepth,height=py(top)-py(bottom),right={0,0,1},up={0,1,0},uv=postUV,shade=.84}
    faces[#faces+1]={role='postRight',x=px(right),y=(py(top)+py(bottom))/2,z=0,width=postDepth,height=py(top)-py(bottom),right={0,0,-1},up={0,1,0},uv=postUV,shade=.78}
    faces[#faces+1]={role='postTop',x=centre,y=py(top),z=0,width=px(right)-px(left),height=postDepth,right={1,0,0},up={0,0,-1},uv=boardUV,shade=.94}
    -- Add post faces only outside the plaque bands, preserving the original
    -- nails/symbols where the board crosses the post.
    for i,band in ipairs(bands) do
        local y=(py(band[1])+py(band[2]))/2
        for _,side in ipairs({1,-1}) do
            faces[#faces+1]={role=(side==1 and 'postFront' or 'postBack')..i,x=centre,y=y,z=side*postDepth/2,
                width=px(right)-px(left),height=py(band[1])-py(band[2]),right={side,0,0},up={0,1,0},
                uv={side==1 and left/512 or right/512,side==1 and right/512 or left/512,band[1]/512,band[2]/512},shade=side==1 and 1 or .9}
        end
    end
    profiles[style]={width=w,height=h,faces=faces,texture='ALTHI/art/waymark_'..style..'.dds'}
end
make('signwood',1.6,1.6,{{{59,130},{348,130},{350,106},{460,184},{350,262},{348,244},{60,244}}},
    {203,276,32,492},{{32,98},{270,492}},{.54,.60,.30,.40},{.405,.53,.60,.92})
make('crosswood',1.6,1.6,{{{112,132},{346,94},{405,130},{350,183},{112,208}},{{136,222},{337,244},{398,282},{337,314},{134,300}}},
    {210,251,32,490},{{32,86},{209,218},{316,490}},{.35,.42,.27,.32},{.415,.49,.65,.90})
local oval={}
for i=0,15 do local a=i*math.pi/8; oval[#oval+1]={255+170*math.cos(a),242+107*math.sin(a)} end
for _,style in ipairs({'fishing','treasure','thieves'}) do
    make(style,1.1,1.5,{oval},{214,285,40,490},{{40,132},{352,490}},{.21,.25,.43,.48},{.43,.51,.75,.91})
end
-- Five/ten complete parallel sprites across 8mm, including the existing front.
-- Keep the previous shell for direct visual comparison, with no asset copies.
local layerDepth=.008
local function layers(style,w,h,count)
    local profile={layered=true,width=w,height=h,texture='ALTHI/art/waymark_'..style..'.dds',faces={
        {role='back',x=0,y=h/2,z=-layerDepth/2,width=w,height=h,
            right={-1,0,0},up={0,1,0},uv={1,0,0,1},shade=.9}}}
    for i=1,count-2 do
        profile.faces[#profile.faces+1]={role='woodLayer'..i,x=0,y=h/2,z=-layerDepth/2+i*layerDepth/(count-1),
            width=w,height=h,right={1,0,0},up={0,1,0},uv={0,1,0,1},shade=.94}
    end
    return profile
end
local layeredProfiles={}
local shadowSizes={signwood={.5,.28},crosswood={.5,.28},fishing={.4,.26},treasure={.4,.26},thieves={.4,.26},cairn={.7,.4},slab={.65,.35}}
for style,size in pairs({signwood={1.6,1.6},crosswood={1.6,1.6},fishing={1.1,1.5},treasure={1.1,1.5},thieves={1.1,1.5},cairn={1.5,.75},slab={1.3,1.1}}) do
    layeredProfiles[style]={[5]=layers(style,size[1],size[2],5),[10]=layers(style,size[1],size[2],10)}
end
function A:WoodWaymarkVolumeEnabled() return self:WaymarkState().woodVolume~=false end
local function vector(v,dx,dz) return v[1]*dx-v[3]*dz,v[2],v[1]*dz+v[3]*dx end
local function point(mark,x,y,z,dx,dz)
    return WorldPositionToGuiRender3DPosition(math.floor(mark.x+100*(x*dx-z*dz)),
        math.floor(mark.y-25+(mark.offsetY or 0)+100*y),math.floor(mark.z+100*(x*dz+z*dx)))
end
function A:RenderWoodWaymarkVolume(front,mark,dx,dz,alpha)
    self:RenderWaymarkShadow(front,mark,dx,dz,alpha)
    local profile=profiles[mark.style]
    if layeredProfiles[mark.style] and self:WaymarkState().woodLayers~=false then
        profile=layeredProfiles[mark.style][self:WaymarkState().woodLayerCount==5 and 5 or 10]
    end
    if not profile or self.waymarkVisibilityTest or not self:WoodWaymarkVolumeEnabled() then return end
    if self.waymarkVolumeUsed>=maxModels or self.waymarkVolumeFaceUsed+#profile.faces>maxParts then return end
    self.waymarkVolumeUsed=self.waymarkVolumeUsed+1
    self.waymarkVolumes=self.waymarkVolumes or {}; self.waymarkVolumeParts=self.waymarkVolumeParts or {}
    local model=self.waymarkVolumes[self.waymarkVolumeUsed] or {}; self.waymarkVolumes[self.waymarkVolumeUsed]=model
    model.waymarkId=mark.id; model.style=mark.style
    local layerOrigin
    if profile.layered then
        -- Raw-world coordinates are integer centimetres. Convert metre basis
        -- vectors first, then apply millimetre offsets in render space so the
        -- layers do not round onto the same plane or jump while turning.
        local x,y,z=math.floor(mark.x),math.floor(mark.y-25+(mark.offsetY or 0)+profile.height*50),math.floor(mark.z)
        local gx,gy,gz=WorldPositionToGuiRender3DPosition(x,y,z)
        local xx,xy,xz=WorldPositionToGuiRender3DPosition(x+100,y,z)
        local zx,zy,zz=WorldPositionToGuiRender3DPosition(x,y,z+100)
        local nx,ny,nz=-dz*(xx-gx)+dx*(zx-gx),-dz*(xy-gy)+dx*(zy-gy),-dz*(xz-gz)+dx*(zz-gz)
        layerOrigin=function(depth) return gx+depth*nx,gy+depth*ny,gz+depth*nz end
        front:Set3DRenderSpaceOrigin(layerOrigin(layerDepth/2))
    else
        front:Set3DRenderSpaceOrigin(point(mark,0,profile.height/2,boardDepth/2,dx,dz))
    end
    for i,face in ipairs(profile.faces) do
        self.waymarkVolumeFaceUsed=self.waymarkVolumeFaceUsed+1
        local index=self.waymarkVolumeFaceUsed; local c=self.waymarkVolumeParts[index]
        if not c then
            c=WINDOW_MANAGER:CreateControl('ALTHarvestItemsWayVolumePart'..index,self:WaymarkRoot(),CT_TEXTURE)
            c:Create3DRenderSpace(); c:SetMouseEnabled(false)
            c:SetDrawTier(DT_LOW); c:SetDrawLayer(DL_BACKGROUND); c:SetDrawLevel(1); c:SetDimensions(32,32)
            c:Set3DRenderSpaceUsesDepthBuffer(true); self.waymarkVolumeParts[index]=c
        end
        if c.volumeFace~=face then
            c:SetTexture(profile.texture); c:SetTextureCoords(unpack(face.uv)); c:Set3DLocalDimensions(face.width,face.height)
            c.volumeFace=face; c.volumeRole=face.role
        end
        if layerOrigin then c:Set3DRenderSpaceOrigin(layerOrigin(face.z))
        else c:Set3DRenderSpaceOrigin(point(mark,face.x,face.y,face.z,dx,dz)) end
        c:SetDrawLevel(front.waymarkDrawLevel)
        local rx,ry,rz=vector(face.right,dx,dz); local ux,uy,uz=vector(face.up,dx,dz)
        c:Set3DRenderSpaceForward(ry*uz-rz*uy,rz*ux-rx*uz,rx*uy-ry*ux)
        c:Set3DRenderSpaceRight(rx,ry,rz); c:Set3DRenderSpaceUp(ux,uy,uz)
        c:SetColor(face.shade,face.shade,face.shade,alpha); c:SetHidden(false); model[i]=c
    end
    for i=#profile.faces+1,#model do model[i]=nil end
end
function A:RenderWaymarkShadow(front,mark,dx,dz,alpha)
    local size=shadowSizes[mark.style]
    if not size or self:WaymarkState().contactShadows==false or self.waymarkVisibilityTest then return end
    -- A small painted contact patch on the stored ground plane, not a light-
    -- cast shadow or a terrain-conforming decal. Raised markers fade the patch.
    local height=mark.offsetY or 0
    if height < -10 or height >= 200 then return end
    self.waymarkShadowUsed=self.waymarkShadowUsed+1
    self.waymarkShadows=self.waymarkShadows or {}
    local index=self.waymarkShadowUsed; local c=self.waymarkShadows[index]
    if not c then
        c=WINDOW_MANAGER:CreateControl('ALTHarvestItemsWayShadow'..index,self:WaymarkRoot(),CT_TEXTURE)
        c:Create3DRenderSpace(); c:SetMouseEnabled(false); c:SetDimensions(32,32)
        c:SetDrawTier(DT_LOW); c:SetDrawLayer(DL_BACKGROUND); c:Set3DRenderSpaceUsesDepthBuffer(true)
        c:SetTexture('ALTHI/art/waymark_contact_shadow.dds'); self.waymarkShadows[index]=c
    end
    c:Set3DLocalDimensions(size[1],size[2]); c:SetDrawLevel(front.waymarkDrawLevel)
    c:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(math.floor(mark.x),math.floor(mark.y-24),math.floor(mark.z)))
    c:Set3DRenderSpaceForward(0,1,0); c:Set3DRenderSpaceRight(dx,0,dz); c:Set3DRenderSpaceUp(dz,0,-dx)
    c:SetColor(1,1,1,.22*alpha*(1-math.max(0,height)/200)); c:SetHidden(false)
    c.waymarkId=mark.id
end
function A:HideUnusedWaymarkVolumes()
    for i=(self.waymarkVolumeFaceUsed or 0)+1,#(self.waymarkVolumeParts or {}) do self.waymarkVolumeParts[i]:SetHidden(true) end
    for i=(self.waymarkVolumeUsed or 0)+1,#(self.waymarkVolumes or {}) do
        local model=self.waymarkVolumes[i]; model.waymarkId=nil
        for j=#model,1,-1 do model[j]=nil end
    end
    for i=(self.waymarkShadowUsed or 0)+1,#(self.waymarkShadows or {}) do self.waymarkShadows[i]:SetHidden(true) end
end
local update=A.UpdateWaymarks
function A:UpdateWaymarks()
    self.waymarkVolumeUsed,self.waymarkVolumeFaceUsed,self.waymarkShadowUsed=0,0,0
    update(self); self:HideUnusedWaymarkVolumes()
end
local hide=A.HideWaymarks
function A:HideWaymarks()
    hide(self); self.waymarkVolumeUsed,self.waymarkVolumeFaceUsed,self.waymarkShadowUsed=0,0,0; self:HideUnusedWaymarkVolumes()
end
function A:SetWoodWaymarkVolume(value)
    self:WaymarkState();self:UpdateWaymarks();self:Say(self:T('SET_MARKER_FIXED'))
    self:RefreshWaymarkRenderSettings()
end
function A:WaymarkRenderMode()
    return 'layers10'
end
function A:WaymarkRenderChoices()
    return {self:T('WMR_TEN')},{'layers10'}
end
function A:SetWaymarkRenderMode(mode)
    if mode~='layers10' then self:Say(self:T('SET_MARKER_FIXED'));return end
    if mode~='flat' and mode~='shell' and mode~='layers5' and mode~='layers10' then return end
    local state=self:WaymarkState()
    state.woodVolume=mode~='flat'
    if mode~='flat' then
        state.woodLayers=mode~='shell'
        if mode=='layers5' then state.woodLayerCount=5 elseif mode=='layers10' then state.woodLayerCount=10 end
    end
    self:UpdateWaymarks(); self:RefreshWaymarkRenderSettings()
end
function A:CycleWaymarkRenderMode()
    local _,values=self:WaymarkRenderChoices()
    for i,mode in ipairs(values) do if mode==self:WaymarkRenderMode() then self:SetWaymarkRenderMode(values[i%#values+1]); return end end
end
function A:SetWaymarkContactShadows(value)
    self:WaymarkState().contactShadows=value==true
    self:UpdateWaymarks(); self:RefreshWaymarkRenderSettings()
end
function A:RefreshWaymarkRenderSettings()
    local w=self.mainSettings; if not w then return end
    if w.waymarkRenderMode then
        local names,values=self:WaymarkRenderChoices()
        for i,mode in ipairs(values) do
            if mode==self:WaymarkRenderMode() then w.waymarkRenderMode:SetText(self:T('WMR_MODE')..': '..names[i]); break end
        end
    end
    if w.waymarkShadows then
        w.waymarkShadows:SetText(self:T('WMR_SHADOW')..': '..self:T(self:WaymarkState().contactShadows~=false and 'ON' or 'OFF'))
    end
end
local command=A.Command
function A:Command(text)
    if text:match('^%s*way%s+layers%d*%s*$') or text:match('^%s*way%s+shell%s*$')
        or text:match('^%s*way%s+solid%s*$') or text:match('^%s*way%s+flat%s*$') then
        self:WaymarkState();self:UpdateWaymarks();self:Say(self:T('SET_MARKER_FIXED'));return
    end
    local shadow=text:match('^%s*way%s+shadow%s+(%a+)%s*$')
    if shadow=='on' or shadow=='off' then
        self:SetWaymarkContactShadows(shadow=='on')
        self:Say(self:T(shadow=='on' and 'WM_SHADOW_ON' or 'WM_SHADOW_OFF')); return
    end
    local count=text:match('^%s*way%s+layers([%d]+)%s*$')
    if count=='5' or count=='10' then
        self:WaymarkState().woodLayerCount=tonumber(count)
        return self:Command('way layers')
    end
    if text:match('^%s*way%s+layers%s*$') or text:match('^%s*way%s+shell%s*$') then
        local layers=text:match('layers%s*$')~=nil
        self:WaymarkState().woodLayers=layers
        self:WaymarkState().woodVolume=true; self:UpdateWaymarks()
        self:RefreshWaymarkRenderSettings()
        local key=layers and (self:WaymarkState().woodLayerCount==5 and 'WV_LAYERS' or 'WV_LAYERS10') or 'WV_SHELL'
        self:Say(self:T(key)); return
    end
    if text:match('^%s*way%s+solid%s*$') then self:SetWoodWaymarkVolume(true); return end
    if text:match('^%s*way%s+flat%s*$') then self:SetWoodWaymarkVolume(false); return end
    return command(self,text)
end

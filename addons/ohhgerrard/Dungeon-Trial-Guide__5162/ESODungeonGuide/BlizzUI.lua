-- Illustrated journal layout. Runtime controls, text and verified ESO photographs
-- sit above generated artwork; no images or data are downloaded in game.
local G=ESODungeonGuide
local U=G.ui
local wm=WINDOW_MANAGER
local art="ESODungeonGuide/Textures/Blizz/"
local placeholder="EsoUI/Art/Journal/Gamepad/gp_questTypeIcon_dungeon.dds"
local function active() return G.saved and G.saved.theme.ui=="Blizz" end
local function place(c,p,x,y,w,h)
    c:ClearAnchors();c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y)
    if w then c:SetWidth(w) end
    if h then c:SetHeight(h) end
end
local function pageScroll(c,x,y,w,h)
    place(c,G.window,x,y,w,h);c.child:SetWidth(w);c.viewport=h
end
local function photoFor(instance)
    for _,e in ipairs(instance.encounters) do
        local p=G.portraits[e.id]
        if p and p.members and p.members[1] then return p.members[1].texture end
    end
    return nil
end
local function centered(c)
    c.caption:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    place(c.caption,c,8,math.max(4,(U.height(c)-U.height(c.caption))/2),U.width(c)-16)
end
-- Fixed-size corners and edge widths: never stretch a whole decorative strip
-- into a panel. The blank leather/parchment center is the only flexible region.
local function frame(c,file)
    c.art:SetTexture(art..file..".dds");c.art:SetTextureCoords(.35,.85,.40,.70)
    c.art:SetColor(1,1,1,1)
    c.frameParts=c.frameParts or {}
    local w,h=U.width(c),U.height(c);local b=5
    local regions={
        {0,0,b,b,1,.985,.13,.29},{b,0,w-2*b,b,.35,.85,.13,.29},{w-b,0,b,b,.985,1,.13,.29},
        {0,b,b,h-2*b,1,.985,.40,.70},{w-b,b,b,h-2*b,.985,1,.40,.70},
        {0,h-b,b,b,1,.96,.84,1},{b,h-b,w-2*b,b,.30,.94,.84,1},{w-b,h-b,b,b,.96,1,.84,1},
    }
    for i,r in ipairs(regions) do
        local t=c.frameParts[i]
        if not t then t=wm:CreateControl(nil,c.art,CT_TEXTURE);t:SetMouseEnabled(false);c.frameParts[i]=t end
        place(t,c.art,r[1],r[2],r[3],r[4]);t:SetTexture(art..file..".dds")
        t:SetTextureCoords(r[5],r[6],r[7],r[8]);t:SetHidden(false)
    end
end
function G:IsBlizzGallery()
    return not self.settingsOpen and (self.saved.journal.screen~="encounter" or not self.byId[self.saved.journal.instance])
end

function G:Layout(skipRender)
    local styled=active()
    if styled then
        self.blizzSizeLocked=true
        self.window:SetDimensionConstraints(1200,800,1200,800)
        self.window:SetDimensions(1200,800)
        self.window:SetScale(math.min(1,(GuiRoot:GetWidth()-40)/1200,(GuiRoot:GetHeight()-40)/800))
    else
        self.window:SetDimensionConstraints(940,600,2000,1400)
        if self.blizzSizeLocked then
            self.window:SetDimensions(self.saved.width,self.saved.height)
            self.window:SetScale(self.saved.scale);self.blizzSizeLocked=false
        end
    end
    self.window:SetResizeHandleSize(styled and 0 or 16)
    if self.window.resizeGrip then self.window.resizeGrip:SetHidden(styled) end
    local w,h=U.width(self.window),U.height(self.window)
    local gallery=self:IsBlizzGallery()
    self.journalArt:SetTexture(art..(gallery and "gallery.dds" or "journal.dds"))
    self.journalArt:SetHidden(not styled)
    if not self.brandCrown then
        self.brandCrown=wm:CreateControl(nil,self.window,CT_TEXTURE)
        self.brandCrown:SetTexture("ESODungeonGuide/Textures/Branding/crown.dds")
        self.brandCrown:SetMouseEnabled(false)
    end
    place(self.brandCrown,self.window,20,8,76,76);self.brandCrown:SetHidden(styled)
    place(self.guideTitle,self.window,styled and w*.10 or 112,8,w*.52,26)
    self.guideTitle:SetText("DUNGEON & TRIAL GUIDE")
    self.toolbar[1]:SetHidden(true)
    place(self.dungeonTab,self.window,108,52,124,34)
    place(self.trialTab,self.window,242,52,100,34)
    place(self.themeButton,self.window,w-292,8,86,28)
    place(self.settingsButton,self.window,w-202,8,90,28)
    place(self.closeButton,self.window,w-54,8,32,28)
    place(self.searchBg,self.window,w-270,54,186,30)
    place(self.searchButton,self.window,w-78,54,54,30)
    self.searchBg:SetHidden(false);self.searchButton:SetHidden(false)
    local leftW=styled and 520 or math.floor(w*.40)-40
    local rightX=styled and 642 or math.floor(w*.40)+28
    local rightW=w-rightX-48
    place(self.breadcrumb,self.window,40,128,leftW,28)
    if gallery then self.breadcrumb:SetText(self.saved.journal.category=="trial" and "TRIALS" or "DUNGEONS") end
    self.backButton:SetHidden(true);self.listHeading:SetHidden(true);self.sidebar:SetHidden(true)
    self.list:SetHidden(gallery)
    pageScroll(self.list,40,170,leftW,h-246)
    pageScroll(self.detail,gallery and 40 or rightX,gallery and 164 or 130,gallery and w-80 or rightW,gallery and h-240 or h-206)
    self.header:SetWidth(U.width(self.detail)-12)
    place(self.reportBugButton,self.window,w*.035,h-54,144,32)
    place(self.guideAuthor,self.window,w*.035+156,h-49,174,25)
    place(self.versionLabel,self.window,w*.035+336,h-49,92,25)
    place(self.shareButton,self.window,rightX+(rightW-190)/2,h-50,190,34)
    self.status:SetHidden(true);self.prompts:SetHidden(true)
    if not skipRender then self:Render(true) end
end

local originalRender=G.Render
function G:Render(keepScroll)
    if not self.window then return end
    self:Layout(true)
    if not self:IsBlizzGallery() then
        originalRender(self,keepScroll)
        self:Layout(true);self:SkinUI();self:Highlight()
        return
    end
    self:ClearDynamic();self.header:SetHidden(true);self.roleBar:SetHidden(true)
    self.shareButton:SetHidden(true)
    self.dungeonTab.selected=self.saved.journal.category~="trial"
    self.trialTab.selected=self.saved.journal.category=="trial"
    for _,b in ipairs(self.toolbar) do if not b:IsHidden() then self.focus[2][#self.focus[2]+1]=b end end
    local destinations=self:Search(self.saved.journal.category or "dungeon",self.query or "")
    local y=self:DestinationGrid(destinations)
    if #destinations==0 then y=self:Item("label",self.detail,"No matches. Try another name.",0) end
    self.list.contentHeight=0;self.list.child:SetHeight(1);self.list.track:SetHidden(true)
    self.detail.contentHeight=y;self.detail.child:SetHeight(math.max(1,y))
    if not keepScroll then self.detail.offset=0 end
    self:Scroll(self.detail,0);self:SkinUI();self:Highlight()
end

local originalItem=G.Item
function G:Item(kind,panel,text,y,action,minHeight)
    if active() and (text=="Smaller interface" or text=="Larger interface") then return y end
    local result=originalItem(self,kind,panel,text,y,action,minHeight)
    local c=self.dynamic[#self.dynamic]
    c.artKind=kind=="button" and "section" or nil;c.selected=false
    if text=="Overview" then
        c.artKind=nil;place(c,panel.child,(U.width(panel)-140)/2,y,140,34);U.fit(c.caption,text,124);centered(c)
        return y+44
    end
    return result
end

local originalTile=G.Tile
function G:Tile(panel,title,body,y,action,selected,number,encounter)
    local result=originalTile(self,panel,title,body,y,action,selected,number,encounter)
    local c=self.dynamic[#self.dynamic]
    c.artKind=action and "section" or "plain"
    if encounter then
        c.artKind="row"
        local w=U.width(c);local rowH=76
        local portraitSize=60
        local p=self.portraits[encounter.id];local photo=p and p.members and p.members[1]
        if selected then photo=self:GetPortrait(encounter) end
        place(c.thumbnail,c,10,8,portraitSize,portraitSize)
        c.thumbnail:SetTextureCoords(0,1,0,1);c.thumbnail:SetMaskTexture(art.."portrait-mask.dds")
        c.thumbnail:SetMaskMode(CONTROL_MASK_MODE_BASIC)
        c.thumbnail:SetTexture(photo and photo.texture or placeholder)
        c.thumbnail:SetColor(photo and 1 or .7,photo and 1 or .58,photo and 1 or .38,1)
        local tx=84
        place(c.caption,c,tx,12);U.fit(c.caption,title,w-tx-18)
        local by=14+U.height(c.caption)
        place(c.body,c,tx,by);U.fit(c.body,body or "",w-tx-18)
        rowH=math.max(rowH,by+((body and body~="") and U.height(c.body) or 0)+14)
        local textH=U.height(c.caption)+((body and body~="") and U.height(c.body)+4 or 0)
        place(c.caption,c,tx,(rowH-textH)/2)
        place(c.body,c,tx,(rowH-textH)/2+U.height(c.caption)+4)
        c:SetHeight(rowH);c.number:SetHidden(true)
        result=y+rowH+9
    elseif c.thumbnail then c.thumbnail:SetMaskTexture("");c.thumbnail:SetMaskMode(CONTROL_MASK_MODE_NONE) end
    return result
end

function G:DestinationGrid(instances)
    local panel=self.detail;local width=U.width(panel)-12
    local cols=width>=1100 and 4 or 3
    local gap=16;local tileW=(width-(cols-1)*gap)/cols
    local imageH=tileW*.56;local rowY,rowHeight=0,0
    for n,instance in ipairs(instances) do
        local target=instance;local col=(n-1)%cols
        self:Tile(panel,instance.name,"",rowY,function() self:SelectInstance(target) end)
        local c=self.dynamic[#self.dynamic];c.artKind="gallery"
        place(c,panel.child,4+col*(tileW+gap),rowY,tileW,200)
        if not c.thumbnail then c.thumbnail=wm:CreateControl(nil,c,CT_TEXTURE);c.thumbnail:SetMouseEnabled(false) end
        local photo=photoFor(instance)
        c.missingPhoto=not photo
        place(c.thumbnail,c,photo and 7 or (tileW-48)/2,photo and 7 or (imageH-48)/2+7,photo and tileW-14 or 48,photo and imageH or 48)
        c.thumbnail:SetHidden(false);c.thumbnail:SetMaskTexture("");c.thumbnail:SetMaskMode(CONTROL_MASK_MODE_NONE)
        c.thumbnail:SetTexture(photo or placeholder);c.thumbnail:SetColor(photo and 1 or .64,photo and 1 or .53,photo and 1 or .32,1)
        -- Crop the square photograph to the displayed aspect; never stretch it.
        local crop=imageH/(tileW-14)
        c.thumbnail:SetTextureCoords(0,1,photo and (1-crop)/2 or 0,photo and (1+crop)/2 or 1)
        place(c.caption,c,14,imageH+12);U.fit(c.caption,instance.name,tileW-28)
        c.body:SetHidden(true);c.number:SetHidden(true)
        c:SetHeight(imageH+U.height(c.caption)+24)
        rowHeight=math.max(rowHeight,U.height(c))
        if col==cols-1 or n==#instances then
            local last=#self.dynamic
            for k=last-col,last do self.dynamic[k]:SetHeight(rowHeight) end
            rowY=rowY+rowHeight+gap;rowHeight=0
        end
    end
    return rowY
end

local originalHeader=G.EncounterHeader
function G:EncounterHeader(e)
    self.header:SetHidden(false);self.portraitBox:SetHidden(true)
    self.portraitText:SetHidden(true)
    local w=U.width(self.detail)-20;local photo,count=self:GetPortrait(e)
    place(self.encounterTitle,self.header,0,0);U.fit(self.encounterTitle,e.name,w)
    self.encounterTitle:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    local y=U.height(self.encounterTitle)+12
    local bw=154
    local start=(w-(count>1 and bw+10+152 or bw))/2
    place(self.difficulty,self.header,start,y,bw,34);U.fit(self.difficulty.caption,self.saved.journal.difficulty.."  >",bw-20)
    self.difficulty.y,self.difficulty.panel=y,self.detail;self.focus[3][#self.focus[3]+1]=self.difficulty
    place(self.nextPortrait,self.header,start+bw+10,y,152,34)
    self.nextPortrait:SetHidden(count<2)
    self.portraitIdentity:SetHidden(count<2)
    y=y+44
    if count>1 then
        self.nextPortrait.y,self.nextPortrait.panel=y-44,self.detail;self.focus[3][#self.focus[3]+1]=self.nextPortrait
        place(self.portraitIdentity,self.header,0,y);U.fit(self.portraitIdentity,photo.member,w)
        y=y+U.height(self.portraitIdentity)+8
    end
    self.header:SetHeight(y);return y+6
end

local originalRoles=G.RoleControls
function G:RoleControls(y)
    local result=originalRoles(self,y)
    local width=math.min(94,(U.width(self.detail)-36)/4)
    local start=(U.width(self.detail)-12-(width*4+24))/2
    for n,b in ipairs(self.roleButtons) do
        place(b,self.roleBar,start+(n-1)*(width+8),0,width,34)
        U.fit(b.caption,b.caption:GetText(),width-20)
    end
    return result
end

-- Apply textures after legacy palette/highlight code so only clicked selections
-- receive the selected artwork. Mouse hover never changes the texture.
function G:IllustratedSkin()
    local styled=active()
    if not self.journalArt then return end
    self.journalArt:SetHidden(not styled)
    self.bookPage:SetHidden(true);self.bookSpine:SetHidden(true)
    self.windowBackdrop:SetHidden(styled);self.sideBackdrop:SetHidden(true)
    self.cardBackdrop:SetHidden(styled)
    self.card.art:SetTexture(art.."popup.dds");self.card.art:SetHidden(not styled)
    self.card.banner:SetHidden(true)
    for _,bg in ipairs(self.themeBorders or {}) do
        if bg.paper then bg.paper:SetHidden(true) end
        local c=bg.owner
        if c and c.art then
            c.art:SetHidden(not styled or c.artKind=="plain")
            c.caption:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
            if styled then
                local kind=c.artKind
                local file=kind=="row" and (c.selected and "row-selected" or "section") or kind=="section" and "section" or c.selected and "row-selected" or "tab"
                if kind~="plain" then frame(c,file) end
                bg:SetCenterColor(0,0,0,0);bg:SetEdgeColor(0,0,0,0)
                if c.focused and not c.selected then bg:SetEdgeColor(.9,.9,.8,1) end
                local paper=kind=="row" or kind=="section" or kind=="plain" or c.selected
                if paper then c.caption:SetColor(0,0,0,1) else c.caption:SetColor(1,.88,.57,1) end
                if c.body then c.body:SetColor(.045,.035,.025,1) end
                if not kind then centered(c) end
                if kind=="gallery" then c.caption:SetHorizontalAlignment(TEXT_ALIGN_CENTER) end
                if kind=="plain" then c.caption:SetHorizontalAlignment(TEXT_ALIGN_CENTER) end
            else
                -- Original captions use their existing left aligned inset.
                if not c.artKind then centered(c) end
                if c.artKind=="gallery" or c.artKind=="plain" then c.caption:SetHorizontalAlignment(TEXT_ALIGN_CENTER) end
            end
        end
    end
    if styled then
        self.breadcrumb:SetFont("$(BOLD_FONT)|$(KB_18)")
        U.fit(self.breadcrumb,self.breadcrumb:GetText(),U.width(self.list)-20)
        self.breadcrumb:SetHorizontalAlignment(self:IsBlizzGallery() and TEXT_ALIGN_LEFT or TEXT_ALIGN_CENTER)
        self.breadcrumb:SetColor(self:IsBlizzGallery() and .94 or 0,self:IsBlizzGallery() and .79 or 0,self:IsBlizzGallery() and .46 or 0,1)
        self.encounterTitle:SetColor(0,0,0,1)
        for _,c in ipairs(self.dynamic or {}) do
            if not c.caption then c:SetColor(self:IsBlizzGallery() and .94 or .045,self:IsBlizzGallery() and .79 or .035,self:IsBlizzGallery() and .46 or .025,1) end
        end
        self.guideAuthor:SetColor(.20,.12,.05,1);self.versionLabel:SetColor(.20,.12,.05,1)
        if self:IsBlizzGallery() then self.guideAuthor:SetColor(.94,.79,.46,1);self.versionLabel:SetColor(.94,.79,.46,1) end
        self.card.title:SetColor(1,.87,.52,1);self.card.subtitle:SetColor(.95,.82,.62,1)
        self.cardHint:SetColor(.95,.82,.62,1)
        self.card.priorityHeading:SetFont("$(BOLD_FONT)|$(KB_18)");self.card.priorityHeading:SetColor(0,0,0,1)
        self.card.roleHeading:SetColor(0,0,0,1)
        self.card.body:SetColor(.045,.035,.025,1);self.card.roleBody:SetColor(.045,.035,.025,1)
    end
    self.encounterTitle:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    self.breadcrumb:SetHorizontalAlignment(self:IsBlizzGallery() and TEXT_ALIGN_LEFT or TEXT_ALIGN_CENTER)
end
local originalSkin=G.SkinUI
function G:SkinUI() originalSkin(self);self:IllustratedSkin() end
local originalHighlight=G.Highlight
function G:Highlight() originalHighlight(self);self:IllustratedSkin() end

local originalCreate=G.CreateUI
function G:CreateUI()
    originalCreate(self)
    self.search:SetHandler("OnTextChanged",function()
        self.query=self.search:GetText()
        if self.saved.journal.screen=="list" or self:IsBlizzGallery() then self:Render() end
    end)
end

local originalCard=G.RenderCard
function G:RenderCard()
    if self.card and active() then self.card:SetWidth(500);self.blizzCardLocked=true
    elseif self.card and self.blizzCardLocked then self.card:SetWidth(self.saved.card.width);self.blizzCardLocked=false end
    originalCard(self)
    if not self.card then return end
    if active() then
        self.card:SetResizeHandleSize(0)
        if self.card.resizeGrip then self.card.resizeGrip:SetHidden(true) end
        U.fit(self.cardHint,"Drag photo or title to move",460)
        local y=U.height(self.card)-78
        for n,b in ipairs(self.cardButtons) do
            place(b,self.card,66+(n-1)*190,y,178,34)
            U.fit(b.caption,b.caption:GetText(),162);centered(b)
            frame(b,"tab")
        end
    elseif self.card.resizeGrip then self.card.resizeGrip:SetHidden(false) end
end

local originalCategory=G.Category
function G:Category(category)
    originalCategory(self,category)
    if self.saved.journal.screen~="list" then
        self.saved.journal.screen="list";self:Render()
    end
end
local originalBack=G.Back
function G:Back()
    if self:IsBlizzGallery() then self:Close() else originalBack(self) end
end

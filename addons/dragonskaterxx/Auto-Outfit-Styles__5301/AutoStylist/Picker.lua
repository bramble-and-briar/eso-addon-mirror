-- Keyboard theme library. Checking a row stages a mix. Clicking the name
-- picks it alone. A staged mix never edits the outfit until the user chooses it.
local D=AutoStylistData
local entries=D.entries
local searchable={}
for i,t in ipairs(entries) do searchable[i]=D.key(t[1]) end
local function category(id)
    return id<=#D.themes and "Presets" or entries[id].group
end
local function favoriteKey(id)
    return category(id).."/"..entries[id][1]
end
local function position(list,id)
    for i,v in ipairs(list) do if v==id then return i end end
end

-- Keep ESO's native dye control at its original scale. Only add-on windows
-- scale. Pin the upper left during a drag so the grip follows the cursor.
local function fit(w,h,bottom,value)
    local sw,sh=GuiRoot:GetDimensions()
    local limit=math.min(1.6,(sw-12)/w,(sh-bottom-12)/h)
    return math.min(limit,math.max(.7,value))
end
function D.resizeGrip(window,key,width,height,bottom)
    if type(AutoStylistSizes)~="table" then AutoStylistSizes={} end
    local sizes=AutoStylistSizes
    local wm=WINDOW_MANAGER
    local grip=wm:CreateControl("AutoStylistSize"..key,window,CT_CONTROL)
    grip:SetDimensions(21,21)
    grip:SetAnchor(BOTTOMRIGHT,window,BOTTOMRIGHT,-1,-1)
    grip:SetMouseEnabled(true)
    grip:SetDrawLayer(DL_OVERLAY)
    local dots={}
    for y=0,2 do
        for x=0,2-y do
            local dot=wm:CreateControl(nil,grip,CT_TEXTURE)
            dot:SetDimensions(3,3)
            dot:SetAnchor(BOTTOMRIGHT,grip,BOTTOMRIGHT,-3-5*x,-3-5*y)
            dot:SetMouseEnabled(false)
            dot:SetDrawLayer(DL_OVERLAY)
            dots[#dots+1]=dot
        end
    end
    local function highlight(on)
        for _,dot in ipairs(dots) do
            if on then dot:SetColor(1,.9,.6,1) else dot:SetColor(.83,.68,.42,.95) end
        end
    end
    local scale,drag
    local function apply(value)
        scale=fit(width,height,bottom,value)
        window:SetScale(scale)
    end
    local function update()
        if not drag then return end
        local x,y=wm:GetUIMousePosition()
        local dx,dy=(x-drag.x)/width,(y-drag.y)/height
        local delta
        if dx*dy<0 then delta=dx+dy
        else delta=math.abs(dx)>math.abs(dy) and dx or dy end
        local value=fit(width,height,bottom,drag.scale+delta)
        if value==scale then return end
        scale=value
        window:SetScale(scale)
        -- Keep the preview footer reachable even when dragging near a screen edge.
        local sw,sh=GuiRoot:GetDimensions()
        local left=math.max(0,math.min(drag.left,sw-width*scale))
        local top=math.max(0,math.min(drag.top,sh-height*scale-bottom))
        window:ClearAnchors()
        window:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,left,top)
    end
    local function finish()
        if not drag then return end
        drag=nil
        grip:SetHandler("OnUpdate",nil)
        sizes[key]=scale
        highlight(false)
    end
    grip:SetHandler("OnMouseDown",function(_,button)
        if button==MOUSE_BUTTON_INDEX_RIGHT then
            finish()
            sizes[key]=nil
            apply(1)
        elseif button==MOUSE_BUTTON_INDEX_LEFT then
            ClearTooltip(InformationTooltip)
            local left,top=window:GetScreenRect()
            local x,y=wm:GetUIMousePosition()
            window:ClearAnchors()
            window:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,left,top)
            drag={x=x,y=y,scale=scale,left=left,top=top}
            grip:SetHandler("OnUpdate",update)
        end
    end)
    grip:SetHandler("OnMouseUp",function(_,button)
        if button==MOUSE_BUTTON_INDEX_LEFT then update();finish() end
    end)
    grip:SetHandler("OnEffectivelyHidden",finish)
    grip:SetHandler("OnMouseEnter",function(self)
        highlight(true)
        if drag then return end
        InitializeTooltip(InformationTooltip,self,TOP,0,-6,BOTTOM)
        SetTooltipText(InformationTooltip,"Drag to resize  /  Right-click to reset")
    end)
    grip:SetHandler("OnMouseExit",function()
        ClearTooltip(InformationTooltip)
        if not drag then highlight(false) end
    end)
    highlight(false)
    apply(tonumber(sizes[key]) or 1)
    window:SetHandler("OnEffectivelyShown",function() apply(tonumber(sizes[key]) or 1) end,"AutoStylistSize")
end

function D.makePicker(panel,onPick)
    if type(AutoStylistFavorites)~="table" then AutoStylistFavorites={} end
    local favorites=AutoStylistFavorites
    local wm=WINDOW_MANAGER
    local function button(parent,id,caption,x,y,w,handler,plain)
        local b=wm:CreateControlFromVirtual("AutoStylist"..id,parent,plain and "ZO_DefaultTextButton" or "ZO_DefaultButton")
        b:SetDimensions(w,30)
        b:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y)
        b:SetText(caption)
        b:SetHandler("OnClicked",handler)
        return b
    end
    local function label(parent,x,y,w,font)
        local l=wm:CreateControl(nil,parent,CT_LABEL)
        l:SetDimensions(w,26)
        l:SetFont(font or "ZoFontGame")
        l:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y)
        l:SetMaxLineCount(1)
        l:SetMouseEnabled(false)
        l:SetColor(.88,.75,.52,1)
        return l
    end
    local function tint(parent,x,y,w,h)
        local bg=wm:CreateControl(nil,parent,CT_TEXTURE)
        bg:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y)
        bg:SetDimensions(w,h)
        bg:SetDrawLayer(DL_BACKGROUND)
        bg:SetColor(.78,.68,.48,.35)
        bg:SetMouseEnabled(false)
        return bg
    end
    local function tip(control,getText)
        control:SetHandler("OnMouseEnter",function(self)
            local text=getText()
            if text then
                InitializeTooltip(InformationTooltip,self,TOP,0,-6,BOTTOM)
                SetTooltipText(InformationTooltip,text)
            end
        end,"AutoStylist")
        control:SetHandler("OnMouseExit",function() ClearTooltip(InformationTooltip) end,"AutoStylist")
    end
    local menu=wm:CreateTopLevelWindow("AutoStylistLibrary")
    menu:SetDimensions(552,460)
    menu:SetAnchor(CENTER,panel,CENTER,0,0)
    menu:SetClampedToScreen(true)
    menu:SetDrawTier(DT_HIGH)
    menu:SetMouseEnabled(true)
    menu:SetHidden(true)
    local bg=wm:CreateControl(nil,menu,CT_BACKDROP)
    bg:SetAnchorFill(menu)
    bg:SetCenterColor(.035,.045,.06,.99)
    bg:SetEdgeColor(.64,.51,.31,1)
    label(menu,15,12,165,"ZoFontWinH3"):SetText("Theme Library")
    local frame=wm:CreateControlFromVirtual("AutoStylistFilterFrame",menu,"ZO_SingleLineEditBackdrop_Keyboard")
    frame:SetAnchor(TOPLEFT,menu,TOPLEFT,181,9)
    frame:SetDimensions(313,31)
    local filter=wm:CreateControlFromVirtual("AutoStylistFilter",frame,"ZO_DefaultEditForBackdrop")
    filter:SetDefaultText("Search this category")
    filter:SetMaxInputChars(60)
    local selected,tab,first=D.randomId,"Presets",1
    local per=8
    local results,rows,tabs,mix,chips={},{},{},{},{}
    local function close()
        filter:LoseFocus()
        ClearTooltip(InformationTooltip)
        menu:SetHidden(true)
    end
    local function pick(id)
        if id then close(); onPick(id) end
    end
    button(menu,"LibraryClose","X",503,9,36,close)
    tint(menu,12,47,528,1)
    tint(menu,145,54,1,292)
    tint(menu,12,354,528,1)
    local count=label(menu,264,321,166,"ZoFontGameSmall")
    count:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    local status=label(menu,15,365,521,"ZoFontGameSmall")
    local empty=label(menu,167,156,366)
    empty:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    local apply=button(menu,"Blend","Use blend",397,417,129,function() pick(D.blend(mix)) end)
    local draw
    local function toggle(id)
        if not id then return end
        local i=position(mix,id)
        if i then table.remove(mix,i)
        elseif #mix<3 then mix[#mix+1]=id
        else
            draw()
            status:SetText("Three selected. Remove one below before adding another.")
            return
        end
        draw()
    end
    for i=1,3 do
        local n=i
        local chip=button(menu,"Mix"..i,"",13+(i-1)*176,383,173,function() toggle(mix[n]) end)
        chip:SetFont("ZoFontGameSmall")
        tip(chip,function() return mix[n] and ("Remove "..entries[mix[n]][1]) end)
        chips[i]=chip
    end
    button(menu,"ClearBlend","Clear",13,417,110,function() mix={}; draw() end)
    local help=label(menu,130,424,270,"ZoFontGameSmall")
    help:SetText("Click a name to use it alone.")
    local previous,more
    draw=function()
        local max=math.max(1,#results-per+1)
        first=math.min(max,math.max(1,first))
        count:SetText(#results==0 and "0 results" or first.."–"..math.min(#results,first+per-1).." of "..#results)
        previous:SetEnabled(first>1)
        more:SetEnabled(first<max)
        for name,bg in pairs(tabs) do bg:SetHidden(name~=tab) end
        empty:SetHidden(#results>0)
        empty:SetText(tab=="Favorites" and filter:GetText()=="" and "Click Favorite beside a theme to add it here." or "No matching themes.")
        status:SetText("Blend   "..#mix.." / 3      Check themes across categories. Click a pick to remove it.")
        apply:SetEnabled(#mix>0)
        apply:SetText(#mix==1 and "Use theme" or "Use blend")
        for i,b in ipairs(chips) do
            b:SetHidden(not mix[i])
            if mix[i] then
                local name=entries[mix[i]][1]
                if name=="Nightblade" and category(mix[i])=="Presets" then name="Nightblade preset" end
                b:SetText(i..". "..(#name>20 and name:sub(1,18).."..." or name).."  x")
            end
        end
        for i,r in ipairs(rows) do
            local id=results[first+i-1]
            r.id=id
            r.base:SetHidden(not id)
            if id then
                local checked=position(mix,id)~=nil
                local name=entries[id][1]
                if name=="Nightblade" and tab=="Favorites" then name=name.."  /  "..category(id) end
                r.name:SetText(name)
                r.star:SetText(favorites[favoriteKey(id)] and "|cD9B778Remove|r" or "Favorite")
                ZO_CheckButton_SetCheckState(r.check,checked)
                r.bg:SetColor(.78,.65,.4,checked and .26 or selected==id and .16 or i%2==1 and .055 or 0)
            end
        end
    end
    local function find(opening)
        local q=D.key(filter:GetText() or "")
        results={}
        first=1
        local rank={}
        for id,t in ipairs(entries) do
            local show=tab=="Favorites" and favorites[favoriteKey(id)] or category(id)==tab
            if show and (q=="" or t.search:find(q,1,true)) then
                local name=searchable[id]
                rank[id]=q=="" and 1 or name==q and 1 or name:find(q,1,true)==1 and 2 or name:find(q,1,true) and 3 or 4
                results[#results+1]=id
            end
        end
        table.sort(results,function(a,b)
            if rank[a]~=rank[b] then return rank[a]<rank[b] end
            if entries[a][1]==entries[b][1] then return a<b end
            return entries[a][1]<entries[b][1]
        end)
        if opening then
            local index=position(results,type(selected)=="table" and selected.ids[1] or selected) or 1
            first=1+math.floor((index-1)/per)*per
        end
        draw()
    end
    for i,name in ipairs({"Favorites","Presets","Races","Classes"}) do
        local section=name
        local y=58+(i-1)*36
        tabs[name]=tint(menu,12,y,125,30)
        button(menu,"Tab"..name,name,12,y,125,function()
            tab=section
            filter:SetText("")
            find(false)
        end)
    end
    local randomButton=button(menu,"Random","Random",12,202,125,function() pick(D.randomId) end)
    tip(randomButton,function() return "Shuffle all unlocked armor and roll a new palette each look. Locks and weight choices stay in effect." end)
    tint(menu,17,240,115,1)
    label(menu,20,246,120,"ZoFontGameBold"):SetText("Blend order")
    for i,line in ipairs({"1   Base","2   Details","3   Finishing touch"}) do
        label(menu,20,247+i*23,120,"ZoFontGameSmall"):SetText(line)
    end
    local function turn(delta)
        ClearTooltip(InformationTooltip)
        first=first+delta
        draw()
    end
    local function wheel(_,delta) if delta~=0 then turn(delta>0 and -1 or 1) end end
    previous=button(menu,"PagePrevious","Previous",155,314,106,function() turn(-per) end)
    more=button(menu,"PageMore","More",433,314,106,function() turn(per) end)
    menu:SetHandler("OnMouseWheel",wheel)
    for i=1,per do
        local base=wm:CreateControl(nil,menu,CT_CONTROL)
        base:SetDimensions(384,31)
        base:SetAnchor(TOPLEFT,menu,TOPLEFT,155,55+(i-1)*32)
        local r={base=base,bg=tint(base,0,0,384,31)}
        rows[i]=r
        r.name=button(base,"Pick"..i,"",0,0,269,function() pick(r.id) end,true)
        r.name:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        r.star=button(base,"Save"..i,"",270,0,76,function()
            if not r.id then return end
            local key=favoriteKey(r.id)
            if favorites[key] then favorites[key]=nil else favorites[key]=true end
            if tab=="Favorites" then
                local old=first
                find(false)
                first=old
            end
            draw()
        end,true)
        r.star:SetFont("ZoFontGameSmall")
        local check=wm:CreateControlFromVirtual("AutoStylistBlendCheck"..i,base,"ZO_CheckButton")
        r.check=check
        check:SetDimensions(25,25)
        check:SetAnchor(RIGHT,base,RIGHT,-5,0)
        ZO_CheckButton_SetToggleFunction(check,function() toggle(r.id) end)
        for _,b in ipairs({r.name,r.star,check}) do b:SetHandler("OnMouseWheel",wheel) end
        tip(r.name,function()
            if r.id then
                local t=entries[r.id]
                return t[1].."  /  "..t.group.."\n"..t.cue
            end
        end)
        tip(r.star,function() return "Add to or remove from Favorites" end)
        tip(check,function() return r.id and ("Blend "..entries[r.id][1]) end)
    end
    filter:SetHandler("OnTextChanged",function() find(false) end)
    filter:SetHandler("OnEscape",close)
    filter:SetHandler("OnEnter",function() pick(results[first]) end)
    D.resizeGrip(menu,"Library",552,460,0)
    local activeName,hasSelection="",false
    local opener=button(panel,"Theme","Themes",11,29,388,function()
        if not menu:IsHidden() then close(); return end
        mix={}
        if type(selected)=="table" then
            for i,id in ipairs(selected.ids) do mix[i]=id end
        elseif hasSelection and selected~=D.randomId then
            mix[1]=selected
        end
        if mix[1] and (tab~="Favorites" or not favorites[favoriteKey(mix[1])]) then tab=category(mix[1]) end
        filter:SetText("")
        find(true)
        menu:ClearAnchors()
        menu:SetAnchor(CENTER,panel,CENTER,0,0)
        menu:SetHidden(false)
        menu:BringWindowToTop()
        filter:TakeFocus()
    end)
    tip(opener,function() return "Theme Library\n"..activeName end)
    panel:SetHandler("OnEffectivelyHidden",close)
    return function(id,hasLook)
        selected=id
        hasSelection=hasLook~=false
        activeName=D.choice(id)[1]
        local text=activeName
        if #text>32 and type(id)=="table" then text=entries[id.ids[1]][1].." + "..(#id.ids-1).." more" end
        opener:SetFont(#text>20 and "ZoFontGameSmall" or "ZoFontGameBold")
        opener:SetText("|cD9B778Themes|r    "..text)
    end
end

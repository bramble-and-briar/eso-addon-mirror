-- Gamepad-first HUD. All geometry can be changed without a cursor.
local W=WritLedger
local WIDTH,ROW,TOP=540,36,132
local gold={1,.82,.48,1}
local pale={.97,.96,.91,1}
local muted={.72,.81,.82,1}
local mint={.45,.91,.78,1}
local amber={1,.72,.38,1}
local panel,rows,headers=nil,{},{}
local page,pages,noticeSerial=1,1,0
local function place(c,x,y,w,h)
    c:ClearAnchors()
    c:SetAnchor(TOPLEFT,panel,TOPLEFT,x,y)
    c:SetDimensions(w,h)
    return c
end
local function box(x,y,w,h,r,g,b,a)
    local c=place(WINDOW_MANAGER:CreateControl(nil,panel,CT_BACKDROP),x,y,w,h)
    c:SetCenterColor(r,g,b,a)
    c:SetEdgeColor(0,0,0,0)
    c:SetDrawLayer(DL_BACKGROUND)
    return c
end
local function label(x,y,w,h,font,colour,right)
    local c=place(WINDOW_MANAGER:CreateControl(nil,panel,CT_LABEL),x,y,w,h)
    c:SetFont(font)
    c:SetMaxLineCount(1)
    c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    if right then c:SetHorizontalAlignment(TEXT_ALIGN_RIGHT) end
    c:SetColor(unpack(colour))
    c:SetDrawLayer(DL_TEXT)
    return c
end
local function initRow(i)
    local y=TOP+(i-1)*ROW
    local r={
        shade=box(7,y,WIDTH-14,ROW-1,.15,.25,.27,i%2==1 and .50 or .20),
        icon=place(WINDOW_MANAGER:CreateControl(nil,panel,CT_TEXTURE),16,y+3,30,30),
        name=label(54,y,252,ROW,"ZoFontGamepad22",pale),
        need=label(308,y,62,ROW,"ZoFontGamepad22",pale,true),
        have=label(372,y,84,ROW,"ZoFontGamepad22",muted,true),
        buy=label(460,y,62,ROW,"ZoFontGamepadBold22",mint,true)
    }
    r.price=label(437,y,85,ROW,"ZoFontGamepad20",gold,true)
    rows[i]=r
    return r
end
local function scaleRoom()
    local s=W.sv.scale/100
    local x,y=GuiRoot:GetDimensions()
    return math.max(0,x-WIDTH*s),math.max(0,y-panel:GetHeight()*s)
end
local function position()
    local x,y=scaleRoom()
    panel:ClearAnchors()
    panel:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x*W.sv.x/100,y*W.sv.y/100)
end
function W.createPanel()
    panel=WINDOW_MANAGER:CreateTopLevelWindow("WritLedgerWindow")
    panel:SetHidden(true)
    panel:SetClampedToScreen(true)
    panel:SetDrawTier(DT_HIGH)
    if not IsConsoleUI() then
        panel:SetMovable(true)
        panel:SetMouseEnabled(true)
        panel:SetHandler("OnMoveStop",function()
            local x,y=scaleRoom()
            local function pct(v,limit)
                return math.min(100,math.max(0,math.floor(v*100/math.max(1,limit)+.5)))
            end
            W.sv.x,W.sv.y=pct(panel:GetLeft(),x),pct(panel:GetTop(),y)
        end)
    end
    panel.base=box(0,0,WIDTH,TOP,.027,.049,.062,.95)
    panel.base:SetEdgeColor(.61,.52,.34,.9)
    panel.base:SetDrawLevel(0)
    box(1,1,WIDTH-2,3,.88,.69,.35,1)
    label(16,7,265,32,"ZoFontGamepadBold25",gold):SetText("Writ Ledger")
    panel.total=label(270,7,252,32,"ZoFontGamepadBold22",mint,true)
    panel.summary=label(16,39,WIDTH-32,30,"ZoFontGamepad20",pale)
    panel.crafts=label(16,68,WIDTH-32,28,"ZoFontGamepad20",gold)
    box(14,99,WIDTH-28,1,.71,.72,.66,.36)
    for _,v in ipairs({{"INGREDIENT",16,282},{"NEED",305,65},{"HAVE",372,84},{"BUY",460,62}}) do
        local c=label(v[2],102,v[3],29,"ZoFontGamepadBold18",muted,v[2]~=16)
        c:SetText(v[1])
        headers[#headers+1]=c
    end
    headers[5]=label(437,102,85,29,"ZoFontGamepadBold18",gold,true)
    headers[5]:SetText("TSC EA.")
    panel.status=label(16,0,WIDTH-92,42,"ZoFontGamepad20",muted)
    panel.page=label(455,0,67,42,"ZoFontGamepad20",gold,true)
end

function W.lines(p)
    local list={}
    for id,n in pairs(p.need) do
        local have=p.stock[id] or 0
        local short=W.outstanding(p,id)
        if short>0 or not W.sv.shortOnly then
            local material=W.material(id)
            list[#list+1]={id=id,name=material.name,icon=material.icon,need=n,
                           have=have,buy=short}
        end
    end
    table.sort(list,function(a,b)
        if (a.buy>0)~=(b.buy>0) then return a.buy>0 end
        if a.name==b.name then return a.id<b.id end
        return a.name<b.name
    end)
    return list
end
local function status(p)
    if W.shopStatus then return W.shopStatus end
    if W.inFlight then return "Crafting "..W.inFlight.quantity.." items. Please wait." end
    if W.brewing then return "Checking the next recipe..." end
    if W.notice then return W.notice end
    if p.active then return "Finish the active "..W.crafts[p.activeCraft].name.." writ first." end
    if p.total==0 then return "Put sealed master writs in your backpack." end
    if p.warnings[1] then return p.warnings[1] end
    if p.pending==0 and #p.ready>0 then
        return W.nextReady(p) and "Ready to deliver. Talk to Rolis Hlaalu." or "Ready. Rolis automation is off."
    end
    if p.pending==0 then return "Check held or unsupported writs." end
    if p.todo.alchemy and not p.skillOK then return "Check Solvent Proficiency and Laboratory Use." end
    if p.missing>0 then
        if next(W.sv.incoming) then return "Check deliveries. Buy shows the net shortfall." end
        return "Buy shows the exact shortfall."
    end
    local stations={}
    for _,k in ipairs(W.craftOrder) do
        if p.todo[k] and W.auto(k) then
            local c=W.crafts[k]
            if c.gear then
                for _,job in ipairs(p.jobs) do
                    if job.group.craft==k then return c.name.." / "..job.group.spec.setName end
                end
            end
            stations[#stations+1]=c.name
        end
    end
    if #stations==0 then return "All stocked. Automatic crafting is off." end
    return "Visit "..table.concat(stations," / ")
end
function W.render()
    if not panel then return end
    local p,sv=W.current,W.sv
    local visible=W.online and p and sv.show and (p.total>0 or sv.empty or W.notice or p.active)
        and not (sv.hideCombat and IsUnitInCombat("player"))
    panel:SetHidden(not visible)
    if not visible then return end
    local list=W.lines(p)
    local prices=sv.showPrices and (TSCPriceDataAPI~=nil or LibPrice~=nil)
    local fit=math.floor((GuiRoot:GetHeight()*100/sv.scale-TOP-45)/ROW)
    local per=math.max(1,math.min(sv.rows,fit))
    pages=math.max(1,math.ceil(#list/per))
    if page>pages then page=1 end
    local start=(page-1)*per
    local count=math.min(per,#list-start)
    local footer=count>0 and TOP+ROW*count or 102
    panel:SetScale(sv.scale/100)
    panel:SetDimensions(WIDTH,footer+45)
    panel.base:SetDimensions(WIDTH,footer+45)
    position()
    local net=0
    for id in pairs(p.need) do net=net+W.outstanding(p,id) end
    local counts={}
    local short={alchemy="Alch",provisioning="Prov",enchanting="Ench",blacksmithing="BS",
        clothier="Cloth",woodworking="Wood",jewelry="JC"}
    for _,k in ipairs(W.craftOrder) do
        if W.tracks(k) then counts[#counts+1]=short[k].." "..(p.counts[k] or 0) end
    end
    panel.crafts:SetText(#counts>0 and table.concat(counts,"   ") or "No crafts enabled")
    panel.total:SetText((p.warnings[1] and p.missing==0 and "Check writs") or p.missing>0 and (net>0 and ("Buy "..net.." units") or "In transit") or
        (p.pending>0 and "Fully stocked" or (#p.ready>0 and "Ready" or "Master writs")))
    panel.total:SetColor(unpack((p.missing>0 or p.warnings[1]) and amber or mint))
    local line=p.total.." sealed    "..#p.ready.." ready    "..p.pending.." to craft"
    if p.protected>0 then line=line.."    "..p.protected.." held" end
    if p.blocked>0 then line=line.."    "..p.blocked.." blocked" end
    panel.summary:SetText(line)
    for _,h in ipairs(headers) do h:SetHidden(count==0) end
    headers[5]:SetHidden(count==0 or not prices)
    local left=prices and {16,250,305,381} or {16,305,372,460}
    local widths=prices and {217,54,75,54} or {282,65,84,62}
    for i=1,4 do place(headers[i],left[i],102,widths[i],29) end
    for i=1,math.max(#rows,count) do
        local r=rows[i] or initRow(i)
        for _,c in pairs(r) do c:SetHidden(i>count) end
        if i<=count then
            local v=list[start+i]
            local y=TOP+(i-1)*ROW
            r.name:SetDimensions(prices and 195 or 252,ROW)
            r.name:SetFont(prices and "ZoFontGamepad20" or "ZoFontGamepad22")
            place(r.need,left[2],y,widths[2],ROW)
            place(r.have,left[3],y,widths[3],ROW)
            place(r.buy,left[4],y,widths[4],ROW)
            r.price:SetHidden(not prices)
            if prices then
                local gold=W.spot(v.id)
                local price=gold and string.format("%.2f",gold):gsub("%.00$","") or "--"
                r.price:SetText(price)
            end
            r.icon:SetTexture(v.icon or "")
            r.name:SetText(v.name)
            r.need:SetText(tostring(v.need))
            r.have:SetText(tostring(v.have))
            local short=W.outstanding(p,v.id)
            r.buy:SetColor(unpack(short>0 and amber or mint))
            r.buy:SetText(tostring(short))
        end
    end
    place(panel.status,16,footer,WIDTH-(pages>1 and 94 or 32),42):SetText(status(p))
    place(panel.page,455,footer,67,42):SetText(pages>1 and (page.." / "..pages) or "")
end
function W.message(msg)
    noticeSerial=noticeSerial+1
    local serial=noticeSerial
    W.notice=msg
    if W.sv.chat then d("|cEAC17CWrit Ledger|r  "..msg) end
    W.render()
    zo_callLater(function()
        if serial==noticeSerial then W.notice=nil W.render() end
    end,7200)
end
function W.nextPage()
    if pages>1 and not panel:IsHidden() then page=(page%pages)+1 W.render() end
end
local function shopping()
    local p=W.refresh()
    if not p then return end
    d("|cEAC17CWrit Ledger|r  Remaining shortfalls")
    for _,v in ipairs(W.lines(p)) do
        local n=W.outstanding(p,v.id)
        if n>0 then d(v.name.."  x"..n) end
    end
end
function W.settings(defaults)
    local lib=LibHarvensAddonSettings
    local menu=lib:AddAddon("Writ Ledger",{allowRefresh=true,allowDefaults=true})
    if not menu then return end
    menu.author="Writ Ledger"
    menu.version=W.version
    local function heading(title)
        -- Flat labels keep every toggle on one controller list.
        if lib.ST_LABEL then
            menu:AddSetting({type=lib.ST_LABEL,label="|cEAC17C"..title.."|r"})
        end
    end
    local function option(key,title,help,lo,hi,step)
        menu:AddSetting({
            type=lo and lib.ST_SLIDER or lib.ST_CHECKBOX,
            label=title,tooltip=help,default=defaults[key],min=lo,max=hi,step=step,format="%d",
            getFunction=function() return W.sv[key] end,
            setFunction=function(v)
                if lo then v=math.floor(v+.5) end
                if W.sv[key]==v then return end
                local track=W.crafts[key]
                if track or key:find("Shop$") or key=="trade" or key=="autoBuy" or key=="flexStacks" or key=="tradeLimit" then
                    W.stopTrading()
                end
                if track or key:find("Rolis$") or key=="open" or key=="accept" or key=="deliver" or key=="finishMap" then
                    W.cancelDelivery()
                end
                W.sv[key]=v
                local k=W.stations[W.station]
                if k and not W.auto(k) then W.stationClosed(nil,W.station) end
                if track or key=="shortOnly" or key=="rows" then page=1 end
                if track or key:find("Shop$") then W.refresh() else W.render() end
            end
        })
    end
    local function button(title,text,fn,tip)
        menu:AddSetting({type=lib.ST_BUTTON,label=title,buttonText=text,
            tooltip=tip or title,clickHandler=function() fn() end})
    end
    local function profession(k,autoLabel,tip)
        local c=W.crafts[k]
        heading(string.upper(c.name))
        option(k,"Track "..c.name,"Include these sealed writs in the list. Switching this off also stops this craft's automation.")
        option(c.auto,autoLabel,tip)
        option(k.."Shop","Shop for "..c.name,"Include missing "..c.name.." supplies in guild trader searches. Your purchase and gold limit settings apply.")
        option(k.."Rolis",c.name.." at Rolis","Allow the shared Rolis settings to open, accept and deliver "..c.name.." writs.")
    end
    profession("alchemy","Auto-brew on station entry","Use available reagents and solvents when visiting an Alchemy station. Lock a seal to skip it.")
    profession("provisioning","Cook food and drinks automatically","Use known recipes and ingredients at a cooking fire. Chef and Brewer affect the number of servings.")
    profession("enchanting","Craft glyphs automatically","Use translated runes when the glyph preview matches the writ. Legendary glyphs consume Kuta.")
    for _,key in ipairs(W.craftOrder) do
        if W.crafts[key].gear then
            profession(key,"Auto-craft and improve on entry",
                "Craft sealed writs at matching or unlocked Grand Master stations. Uses style, trait and improvement materials, including gold upgrades, at 100% chance only. Lock a seal to skip it.")
        end
    end
    heading("ROLIS HLAALU")
    option("open","Open ready writs at Rolis","Use one verified seal at a time. You still press Talk. English only.")
    option("accept","Accept opened writs","Accept a verified contract opened by Writ Ledger. Turn off to review it yourself.")
    option("deliver","Hand in completed writs","Select the matching job and collect the reward at Rolis. Includes manually accepted writs. English only.")
    option("finishMap","Open map after last hand-in","Leave Rolis and open the map after the last ready enabled writ. Press B to close the map.")
    heading("GUILD TRADERS")
    option("trade","Scan guild traders on open","Search for supplies enabled above. Skip items without a TSC quote or above 115% of it.")
    option("autoBuy","Buy without basket confirmation","Spend gold automatically at the trader. Off by default. The price and visit limits still apply.")
    option("tradeLimit","Gold limit per visit","Maximum spend for the entire basket across all crafts.",1000,1000000,1000)
    option("flexStacks","Allow larger stacks","Aim for the next ten. Allow a whole larger stack if smaller listings fall short.")
    button("Clear pending orders after checking mail","Reset",W.resetOrders,"Check deliveries before clearing reservations to avoid buying twice.")
    heading("INGREDIENT WINDOW")
    option("show","Show ingredient window","Hiding the window keeps enabled automation running.")
    option("shortOnly","Only show missing items","Hide rows where Buy is zero.")
    option("showPrices","Show TSC unit prices","Display the price column when a supported price source is present. Shopping limits always apply.")
    option("empty","Show when empty","Keep the window visible for positioning.")
    option("hideCombat","Hide in combat","Show the window again when combat ends.")
    option("rotate","Change page every 10 seconds","Turn off to keep the current page on screen.")
    button("Show next page","Next",W.nextPage)
    heading("SIZE AND POSITION")
    option("scale","Window size (%)","Adjust text, icons and the window together.",70,130,5)
    option("rows","Rows per page","The screen height also limits the number of rows.",4,16,1)
    option("x","Horizontal position (%)","Move left or right.",0,100,1)
    option("y","Vertical position (%)","Move up or down.",0,100,1)
    heading("CHAT AND TOOLS")
    option("chat","Show status in chat","Show crafting, shopping and delivery messages.")
    button("Rescan backpack and stock","Rescan",W.refresh)
    button("Print missing ingredients to chat","Print",shopping)
    button("Check writs in chat","Check",function()
        local p=W.refresh()
        if not p then return end
        local seen={}
        for _,w in ipairs(p.writs) do
            local reason=w.reason or (w.spec and w.spec.warning)
            if not w.protected and not w.key and not reason then reason="Unsupported target" end
            if w.spec and w.spec.gear and not seen[w.link] then
                d(w.spec.title.."  "..w.link)
                seen[w.link]=true
                if reason then d(reason) end
            elseif reason and not seen[w.link] then
                seen[w.link]=true
                d("|cEAC17C"..W.crafts[w.craft].name.."|r  "..reason.."  "..w.link)
                local data=w.link:match("|H%d+:item:([%d:]+)|h")
                if data then d("Seal data  "..data) end
            end
        end
        if not next(seen) then d("Writ Ledger  No unresolved writs.") end
    end,"Print blocked seals and missing recipes. Include the seal data when reporting a problem.")
    button("TSC prices and rounded targets in chat","Prices",W.printPrices)
    button("Last trader scan in chat","Report",W.printScan)
end

local A=ALTHarvestItems
local function L(key) return A:T(key) end
function A:RefreshGoldHeader()
    if not self.goldHeaderLabels then return end
    local active=self.db.ui.activity=='gold'
    for _,control in ipairs({self.status,self.sessionTotal,self.bagTotal,self.rate,self.guildStatus,self.resumeStatus}) do
        control:SetHidden(active)
    end
    if not active then self.bagTotal:SetHidden(not self.db.ui.showStock) end
    for _,control in ipairs(self.goldHeaderLabels) do control:SetHidden(not active) end
    if not active then return end
    local g=self:GoldState(); local current=g.characters[self:GoldCharacterId()]
    local money=self:GoldInboxAmount(); local post
    if money and money>0 then post=string.format(L('GOLD_HEADER_POST_GOLD'),self.Gold(money))
    elseif money==nil and self:GoldHasMailNotice() then post=L('GOLD_HEADER_POST_UNKNOWN')
    else post=L('GOLD_HEADER_POST_NONE') end
    local texts={L('GOLD_HEADER_ACCOUNT')..self.Gold(self:GoldWealth()),
        L('GOLD_HEADER_BANK')..(g.bankKnown and self.Gold(g.bank) or '—'),
        L('GOLD_HEADER_INVENTORY')..(current and self.Gold(current.balance) or '—'),post}
    local width=(self.window:GetWidth()-44)/2
    for i,control in ipairs(self.goldHeaderLabels) do
        control:ClearAnchors(); control:SetAnchor(TOPLEFT,self.window,TOPLEFT,18+((i-1)%2)*(width+8),i<=2 and 60 or 84)
        control:SetDimensions(width,20); control:SetText(texts[i])
    end
end
function A:GoldChooseCharacter(control)
    ClearMenu()
    local entries={}
    if GetNumCharacters and GetCharacterInfo then
        for i=1,GetNumCharacters() do
            local name,_,_,_,_,_,id=GetCharacterInfo(i)
            if id then entries[#entries+1]={id=tostring(id),name=zo_strformat('<<1>>',name)} end
        end
    end
    if #entries==0 then
        for id,name in pairs(self:GoldRoster()) do entries[#entries+1]={id=id,name=name} end
        table.sort(entries,function(a,b) return a.name<b.name end)
    end
    for _,entry in ipairs(entries) do
        local id=entry.id
        AddMenuItem(entry.name,function() self.db.ui.goldCharacter=id; self.goldOffset=0; self:QueueRefresh() end)
    end
    ShowMenu(control)
end
function A:GoldChooseExpense(control)
    ClearMenu(); local g=self:GoldState(); local added=0
    for i=#g.purchases,1,-1 do
        local entry=g.purchases[i]
        if not g.live.imports[entry.id] then
            local id=entry.id; local char=g.characters[entry.charId]
            local detail=entry.item and (entry.item..' × '..tostring(entry.count)) or L(entry.category)
            AddMenuItem((char and char.name or '?')..' · '..detail..' · '..self.Gold(entry.amount),function() self:GoldImportExpense(id) end)
            added=added+1; if added==30 then break end
        end
    end
    if added==0 then AddMenuItem(L('GOLD_NO_EXPENSES'),function() end) end
    ShowMenu(control)
end
function A:GoldSummaryData()
    local g=self:GoldState(); local mode=self.db.ui.goldTab or 'overview'
    if mode=='characters' then
        local c=g.characters[self.db.ui.goldCharacter or self:GoldCharacterId()]
        local income,expenses=self:GoldPersonalTotals(c)
        return c and {title=c.name,balance=c.balance,income=income,expenses=expenses} or {title=L('GOLD_NOT_VISITED')}
    end
    local income=g.income; local title=L('GOLD_INCOME')
    if g.trades and (self.goldTradeSupported or g.trades.count>0) then
        local collected=g.categories.GOLD_GUILD_SALE and g.categories.GOLD_GUILD_SALE.income or 0
        local pending=0
        for _,credit in ipairs(self.goldMailCredits or {}) do
            if self.Now()-credit.at<=10 then pending=pending+credit.amount end
        end
        -- The cash ledger stays untouched. Replace its collected guild-sale
        -- component with confirmed sales, with a conservative cash floor when
        -- history is incomplete or old receipts cannot be matched precisely.
        income=g.income+math.max(0,g.trades.value-collected-pending)
        title=L('GOLD_INCOME_WITH_SALES')
    end
    return {title=L('GOLD_OVERVIEW'),balance=self:GoldWealth(),income=income,incomeTitle=title,expenses=g.expenses}
end
function A:GoldDisplayLines()
    local g=self:GoldState(); local lines={}; local mode=self.db.ui.goldTab or 'overview'
    self.goldLineKeys={}; self.goldRowLabels={}; self.goldRowValues={}
    local function add(key,value)
        lines[#lines+1]=L(key)..(value~=nil and ': '..value or '')
        self.goldLineKeys[#lines]=key; self.goldRowLabels[#lines]=L(key); self.goldRowValues[#lines]=value
    end
    local function named(name,value)
        lines[#lines+1]=name..': '..value
        self.goldRowLabels[#lines]=name; self.goldRowValues[#lines]=value
    end
    local function positive(n) return '|c44CC66+'..self.Gold(n)..'|r' end
    local function negative(n) return '|cDD5555−'..self.Gold(n)..'|r' end
    local function category(key,values)
        if values.income==0 and values.expenses==0 then return end
        if key=='GOLD_VENDOR' then
            if values.income>0 then add('GOLD_NPC_SALES',positive(values.income)) end
            if values.expenses>0 then add('GOLD_NPC_BUYS',negative(values.expenses)) end
        else
            local value=values.income>0 and positive(values.income) or ''
            if values.expenses>0 then value=value..(value~='' and ' / ' or '')..negative(values.expenses) end
            add(key,value)
        end
    end
    local function guilds(rows)
        local list={}; for _,row in pairs(rows or {}) do if row.amount>0 then list[#list+1]=row end end
        table.sort(list,function(a,b) return (a.name or L('GOLD_UNKNOWN_GUILD'))<(b.name or L('GOLD_UNKNOWN_GUILD')) end)
        for _,row in ipairs(list) do named('    '..(row.name or L('GOLD_UNKNOWN_GUILD')),self.Gold(row.amount)) end
    end
    if mode=='live' then
        self:GoldAccrue(); self:GoldCheckBreakEven()
        local live=g.live; local value,missing=self:GoldValue(); local cost=live.expenses
        add('GOLD_EXPENSES',self.Gold(live.expenses))
        add('GOLD_MATERIAL_VALUE',(missing>0 and L('PARTIAL') or '')..self.Gold(value))
        add('GOLD_BALANCE',(value-cost>=0 and '|c44CC66' or '|cDD5555')..self.Gold(value-cost)..'|r')
        add('GOLD_RECOVERED',cost>0 and string.format('%.1f %%',value*100/cost) or '—')
        add('GOLD_LIVE_TIME',self.Time(live.elapsed))
        add('GOLD_BREAK_EVEN',live.breakEven and self.Time(live.breakEven) or '—')
        add('GOLD_LIVE_CAPITAL',self.Gold(live.startCapital or self:GoldWealth()))
        if missing>0 then add('GOLD_MISSING',tostring(missing)) end
        if self.db.ui.goldShowExpenses then
            add('GOLD_ASSIGNED')
            for i=#live.receipts,1,-1 do
                local entry=live.receipts[i]; local char=g.characters[entry.charId]
                local name=entry.item and entry.item..' × '..tostring(entry.count) or L(entry.category)
                named((char and char.name..' · ' or '')..name,negative(entry.amount))
            end
            if #live.receipts==0 then add('GOLD_NO_EXPENSES') end
        end
    else
        local target=mode=='characters' and g.characters[self.db.ui.goldCharacter or self:GoldCharacterId()] or g
        if not target then add('GOLD_NOT_VISITED'); return lines end
        if mode~='characters' then
            local trade=self:GoldTradeSummary()
            add('GOLD_TRADE_OVERVIEW')
            add('GOLD_TRADES_ACCOUNT',trade.value>0 and positive(trade.value) or '—'); guilds(trade.guilds)
            add('GOLD_GUILD_BUY',trade.costs>0 and negative(trade.costs) or '—')
            local balance=trade.value+trade.refunds-trade.costs-trade.fees
            add('GOLD_TRADE_BALANCE',(balance>0 and positive(balance) or balance<0 and negative(-balance) or self.Gold(0)))
            if trade.partial then add('GOLD_PERIOD_PARTIAL') end
        else
            add('GOLD_CHARACTER_MOVEMENTS')
            -- These are actual credits/debits on this character, never account sales.
            for _,key in ipairs({'GOLD_QUEST','GOLD_VENDOR','GOLD_LOOT'}) do
                local values=target.categories[key]
                if values and (values.income>0 or values.expenses>0) then
                    category(key,values)
                end
            end
        end
        if self.db.ui.goldShowDetails then
            add('GOLD_OTHER_MOVEMENTS')
            if mode~='characters' then
                local _,known,all=self:GoldWealth()
                add('GOLD_RECEIVED_INCOME',self.Gold(g.income))
                add('GOLD_OPENING',self.Gold(g.opening))
                lines[#lines+1]=string.format(L('GOLD_COVERAGE'),known,all)
                local trade=self:GoldTradeSummary()
                if trade.fees>0 then add('GOLD_LISTING',negative(trade.fees)) end
            end
            if (target.adjustment or 0)~=0 then add('GOLD_ADJUSTMENT',self.Gold(target.adjustment)) end
            local keys={}
            for key in pairs(target.categories) do
                if mode~='characters' and key~='GOLD_GUILD_BUY' and key~='GOLD_GUILD_SALE' and key~='GOLD_LISTING'
                    or mode=='characters' and key~='GOLD_QUEST' and key~='GOLD_VENDOR' and key~='GOLD_LOOT' and key~='GOLD_GUILD_SALE' then keys[#keys+1]=key end
            end
            table.sort(keys,function(a,b) return L(a)<L(b) end)
            for _,key in ipairs(keys) do category(key,target.categories[key]) end
        end
    end
    return lines
end
local oldCreate=A.CreateWindow
function A:CreateWindow()
    oldCreate(self)
    self.goldHeaderLabels={}
    for i=1,4 do self.goldHeaderLabels[i]=self:Label(self.window,'ZoFontGameSmall') end
    local tab=self:MenuButton(self.window,L('GOLD_MODULE'),140,function() self:SelectActivity('gold') end)
    tab:SetAnchor(TOPLEFT,self.window,TOPLEFT,314,114); self.activityButtons[3]=tab
    -- Make the existing activity buttons explicit manual selections as well.
    for i,key in ipairs({'resources','fishing','gold'}) do
        local activity=key
        self.activityButtons[i]:SetHandler('OnClicked',function()
            self.goldManualSelection=true; self:SelectActivity(activity); self.goldManualSelection=nil
        end)
    end
    self.goldPanel=WINDOW_MANAGER:CreateControl(nil,self.window,CT_CONTROL)
    local panel=self.goldPanel
    panel:SetAnchor(TOPLEFT,self.window,TOPLEFT,18,174); panel:SetAnchor(BOTTOMRIGHT,self.window,BOTTOMRIGHT,-18,-18)
    panel:SetMouseEnabled(true); panel:SetHandler('OnMouseWheel',function(_,delta) self.goldOffset=math.max(0,(self.goldOffset or 0)-delta*3); self:QueueRefresh() end)
    self.goldTabs={}
    for i,spec in ipairs({{'GOLD_OVERVIEW','overview'},{'GOLD_CHARACTERS','characters'},{'GOLD_LIVE','live'}}) do
        local key=spec[2]
        self.goldTabs[i]=self:MenuButton(panel,L(spec[1]),140,function() self.db.ui.goldTab=key; self.goldOffset=0; self:QueueRefresh() end)
    end
    self.goldChoose=self:MenuButton(panel,L('GOLD_CHOOSE_CHARACTER'),280,function(control) self:GoldChooseCharacter(control) end)
    self.goldChoose:SetAnchor(TOPLEFT,panel,TOPLEFT,0,38)
    self.goldPeriodButton=self:MenuButton(panel,L('GOLD_PERIOD_ALL'),280,function(control) self:GoldChoosePeriod(control) end)
    self.goldPeriodButton:SetAnchor(TOPLEFT,panel,TOPLEFT,0,38)
    self.goldExpand=self:MenuButton(panel,L('GOLD_INCOME_SOURCES'),280,function()
        local field=self.db.ui.goldTab=='live' and 'goldShowExpenses' or 'goldShowDetails'
        self.db.ui[field]=not self.db.ui[field]; self.goldOffset=0; self:QueueRefresh()
    end)
    self.goldExpand:SetAnchor(TOPLEFT,panel,TOPLEFT,0,38)
    self.goldInfo=self:MenuButton(panel,'?',30,function(control)
        if ZO_Tooltips_ShowTextTooltip then
            local text=table.concat({L('GOLD_LAST_KNOWN'),L('GOLD_TRANSFER_NOTE'),L('GOLD_ESTIMATE_NOTE'),L('GOLD_LIVE_SCOPE'),L('GOLD_MAIL_HELP'),L('GOLD_TRADE_HELP'),L('GOLD_POST_HELP'),L('GOLD_INCOME_HELP')},'\n\n')
            ZO_Tooltips_ShowTextTooltip(control,TOP,text)
        end
    end)
    self.goldInfo:SetAnchor(TOPRIGHT,panel,TOPRIGHT,0,38)
    self.goldInfo:SetHandler('OnMouseExit',function() if ZO_Tooltips_HideTextTooltip then ZO_Tooltips_HideTextTooltip() end end)
    self.goldLines={}
    self.goldValues={}
    self.goldHero=WINDOW_MANAGER:CreateControl(nil,panel,CT_CONTROL)
    self.goldHeroLabels={}
    for _,key in ipairs({'title','caption','balance','post','incomeCaption','income','expenseCaption','expense','current','bank','others','known','currentValue','bankValue','othersValue'}) do
        self.goldHeroLabels[key]=self:Label(self.goldHero,'ZoFontWinT2')
    end
    for _,key in ipairs({'currentValue','bankValue','othersValue'}) do self.goldHeroLabels[key]:SetHorizontalAlignment(TEXT_ALIGN_RIGHT) end
    self.goldHeroLine=WINDOW_MANAGER:CreateControl(nil,self.goldHero,CT_TEXTURE)
    self.goldHeroLine:SetColor(0.65,0.65,0.6,0.35)
    self.goldScroll=self:MakeSlider('ALTHIGoldScrollbar',panel,82,-44,function(value) self.goldOffset=value; self:QueueRefresh() end)
    self.goldActions={
        self:MenuButton(panel,L('GOLD_START'),120,function() self:GoldToggleLive() end),
        self:MenuButton(panel,L('GOLD_IMPORT'),200,function(control) self:GoldChooseExpense(control) end),
        self:MenuButton(panel,L('RESET'),100,function() ZO_Dialogs_ShowDialog((self.db.ui.goldTab=='live') and 'ALTHI_GOLD_LIVE_RESET' or 'ALTHI_GOLD_RESET') end),
    }
    self:Refresh()
end
function A:RefreshGoldPanel()
    if not self.goldPanel then return end
    self:RefreshGoldHeader()
    local active=self.db.ui.activity=='gold'; local minimized=self.db.ui.minimized
    self.goldPanel:SetHidden(not active or minimized==true)
    for i,button in ipairs(self.activityButtons) do
        local keys={'resources','fishing','gold'}
        button:SetAlpha((self.db.ui.activity or 'resources')==keys[i] and 1 or 0.55)
        local width=(self.window:GetWidth()-52)/3
        button:ClearAnchors(); button:SetAnchor(TOPLEFT,self.window,TOPLEFT,18+(i-1)*(width+8),114); button:SetWidth(width)
    end
    if not active then return end
    for _,controls in ipairs({self.rowControls,self.headers,self.dividers,self.runButtons}) do for _,c in ipairs(controls) do c:SetHidden(true) end end
    for _,c in ipairs({self.sessionGroup,self.stockGroup,self.empty,self.slider,self.stockButton,self.priceNote}) do if c then c:SetHidden(true) end end
    if minimized then return end
    if self.RefreshSuiteGold and self.db.ui.goldTab~='live' then self:RefreshSuiteGold(); return end
    local mode=self.db.ui.goldTab or 'overview'; local panel=self.goldPanel
    local width=self.window:GetWidth()-36
    for i,button in ipairs(self.goldTabs) do
        button:ClearAnchors(); button:SetAnchor(TOPLEFT,panel,TOPLEFT,(i-1)*(width+6)/3,0); button:SetWidth((width-12)/3)
        button:SetFont('ZoFontWinT2'); button:SetAlpha(mode==({'overview','characters','live'})[i] and 1 or 0.55)
    end
    local selected=self:GoldState().characters[self.db.ui.goldCharacter or self:GoldCharacterId()]
    self.goldChoose:SetText(selected and selected.name or L('GOLD_CHOOSE_CHARACTER'))
    self.goldChoose:SetWidth(math.min(280,width-40)); self.goldChoose:SetHidden(mode~='characters')
    self.goldPeriodButton:SetText(L('GOLD_TRADE_OVERVIEW')..' · '..L(self:GoldPeriodKey()))
    self.goldPeriodButton:SetWidth(width-40); self.goldPeriodButton:SetHidden(mode~='overview')
    self.goldExpand:ClearAnchors()
    if mode=='live' then
        self.goldExpand:SetAnchor(TOPLEFT,panel,TOPLEFT,0,38); self.goldExpand:SetWidth(width-40)
    else
        self.goldExpand:SetAnchor(BOTTOMLEFT,panel,BOTTOMLEFT,0,0); self.goldExpand:SetWidth((width-12)*2/3)
    end
    self.goldExpand:SetHidden(false)
    self.goldExpand:SetText(L(mode=='live' and 'GOLD_ASSIGNED' or self.db.ui.goldShowDetails and 'GOLD_HIDE_DETAILS' or 'GOLD_SHOW_DETAILS'))
    local lines=self:GoldDisplayLines(); local top=78
    self.goldHero:SetHidden(mode=='live')
    if mode~='live' then
        local summary=self:GoldSummaryData(); local heroTop=78
        local labels=self.goldHeroLabels
        self.goldHero:ClearAnchors(); self.goldHero:SetAnchor(TOPLEFT,panel,TOPLEFT,6,heroTop)
        local function place(key,x,y,w,h,font,text)
            local label=labels[key]; label:ClearAnchors(); label:SetAnchor(TOPLEFT,self.goldHero,TOPLEFT,x,y)
            label:SetDimensions(w,h); label:SetFont(font); label:SetText(text)
        end
        local overview=mode~='characters'
        local g=self:GoldState(); local c=g.characters[self:GoldCharacterId()]
        for _,key in ipairs({'current','bank','others','known','currentValue','bankValue','othersValue'}) do labels[key]:SetHidden(not overview) end
        local shift=overview and 100 or 0
        if overview then
            local total,known,all=self:GoldWealth()
            local left=(width-30)*0.65; local right=(width-30)*0.35
            place('current',0,28,left,24,'ZoFontWinT2',L('GOLD_WALLET')..' · '..(c and c.name or '?'))
            place('currentValue',left,28,right,24,'ZoFontWinT2',c and self.Gold(c.balance) or '—')
            place('bank',0,52,left,24,'ZoFontWinT2',L('GOLD_BANK'))
            place('bankValue',left,52,right,24,'ZoFontWinT2',g.bankKnown and self.Gold(g.bank) or '—')
            place('others',0,76,left,24,'ZoFontWinT2',L('GOLD_OTHER_CHARACTERS'))
            place('othersValue',left,76,right,24,'ZoFontWinT2',self.Gold(total-(g.bankKnown and g.bank or 0)-(c and c.balance or 0)))
            place('known',0,100,width-30,22,'ZoFontWinT2',string.format(L('GOLD_KNOWN_BALANCES'),known,all))
        end
        place('title',0,0,width-40,26,'ZoFontGameBold',overview and L('GOLD_ACCOUNT_HOLDINGS') or summary.title)
        place('caption',0,28+shift,width-30,22,'ZoFontWinT2',L(overview and 'GOLD_ACCOUNT_TOTAL' or 'GOLD_WALLET'))
        local balance=summary.balance~=nil and self.Gold(summary.balance) or '—'
        place('balance',0,50+shift,width-30,36,'ZoFontWinH3',balance)
        local money=self:GoldInboxAmount(); local post=''
        if (money and money>0) or self:GoldHasMailNotice() then
            post='|t22:22:EsoUI/Art/Mail/mail_inbox_unreadMessage.dds|t '..L('GOLD_MAIL_SEPARATE')
            if money and money>0 then post=post..': '..self.Gold(money) end
        end
        labels.post:SetFont('ZoFontWinT2')
        place('post',0,90+shift,width-30,28,'ZoFontWinT2',post)
        labels.post:SetHidden(post=='')
        local extra=post~='' and 32 or 0; local half=(width-30)/2
        place('incomeCaption',0,92+shift+extra,half,22,'ZoFontWinT2',summary.incomeTitle or L('GOLD_INCOME'))
        place('expenseCaption',half,92+shift+extra,half,22,'ZoFontWinT2',L('GOLD_EXPENSES'))
        place('income',0,114+shift+extra,half,28,'ZoFontGameBold',summary.income~=nil and '|c44CC66+'..self.Gold(summary.income)..'|r' or '—')
        place('expense',half,114+shift+extra,half,28,'ZoFontGameBold',summary.expenses~=nil and '|cDD5555−'..self.Gold(summary.expenses)..'|r' or '—')
        self.goldHeroLine:ClearAnchors(); self.goldHeroLine:SetAnchor(TOPLEFT,self.goldHero,TOPLEFT,0,149+shift+extra)
        self.goldHeroLine:SetDimensions(width-30,1); self.goldHero:SetDimensions(width,154+shift+extra)
        top=heroTop+166+shift+extra
    end
    local minimum=174+18+top+45+50
    if mode~='live' and self.window:GetHeight()<minimum then self.window:SetHeight(minimum) end
    local visible=math.max(1,math.floor((self.window:GetHeight()-174-18-top-45)/25))
    local maximum=math.max(0,#lines-visible); self.goldOffset=math.min(maximum,self.goldOffset or 0)
    self.goldScroll:SetMinMax(0,math.max(1,maximum)); self.goldScroll:SetValue(self.goldOffset); self.goldScroll:SetHidden(maximum==0)
    for i=1,math.max(visible,#self.goldLines) do
        if not self.goldLines[i] then self.goldLines[i]=self:Label(panel,'ZoFontWinT2') end
        if not self.goldValues[i] then self.goldValues[i]=self:Label(panel,'ZoFontWinT2'); self.goldValues[i]:SetHorizontalAlignment(TEXT_ALIGN_RIGHT) end
        local label=self.goldLines[i]; local text=i<=visible and lines[self.goldOffset+i]
        local value=self.goldValues[i]; local amount=text and self.goldRowValues[self.goldOffset+i]
        label:SetHidden(not text)
        value:SetHidden(not amount)
        if text then
            label:ClearAnchors(); label:SetAnchor(TOPLEFT,panel,TOPLEFT,6,top+(i-1)*25)
            label:SetDimensions(amount and (width-30)*0.65 or width-30,25)
            label:SetText(amount and self.goldRowLabels[self.goldOffset+i] or text)
            value:ClearAnchors(); value:SetAnchor(TOPRIGHT,panel,TOPRIGHT,-24,top+(i-1)*25)
            value:SetDimensions((width-30)*0.35,25); value:SetText(amount or '')
            local field=self.goldLineKeys[self.goldOffset+i]
            label:SetFont((field=='GOLD_BALANCE' or field=='GOLD_MATERIAL_VALUE' or field=='GOLD_EXPENSES') and 'ZoFontGameBold' or 'ZoFontWinT2')
            value:SetFont((field=='GOLD_BALANCE' or field=='GOLD_MATERIAL_VALUE' or field=='GOLD_EXPENSES') and 'ZoFontGameBold' or 'ZoFontWinT2')
        end
    end
    for i,button in ipairs(self.goldActions) do
        button:ClearAnchors(); button:SetAnchor(BOTTOMLEFT,panel,BOTTOMLEFT,(i-1)*(width+6)/3,0); button:SetWidth((width-12)/3)
        button:SetFont('ZoFontWinT2'); button:SetHidden(i<3 and mode~='live' or i==3 and mode=='characters')
    end
    self.goldActions[1]:SetText(L(self:GoldState().live.running and 'PAUSE' or 'GOLD_START'))
end
local oldRefresh=A.Refresh
function A:Refresh() oldRefresh(self); self:RefreshGoldPanel() end

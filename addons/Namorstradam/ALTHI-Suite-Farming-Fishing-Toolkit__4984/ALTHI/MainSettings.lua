local A=ALTHarvestItems
local function L(key) return A:T(key) end
A.priceProviders={
    {key="useAGS",short="AGS",name="Awesome Guild Store"},
    {key="useTTC",short="TTC",name="Tamriel Trade Centre"},
    {key="useATT",short="ATT",name="Arkadius' Trade Tools"},
    {key="useMM",short="MM",name="Master Merchant"},
}
function A:WindowActions()
    return {
        {name=L("OPEN_FILTER_LIST"),run=function() self:OpenSettings() end},
        {name=L("SHOW_MAIN_WINDOW"),run=function() self:ToggleWindow(true) end},
        {name=L("VIEW_AND_TRANSPARENCY"),run=function() self:OpenViewSettings() end},
        {name=L("CHOOSE_LANGUAGE"),run=function() self:OpenLanguagePicker(false) end},
    }
end
function A:SetAutomatic(value)
    self.db.options.autoStart=true; self.db.options.autoResume=value==true
    self:QueueRefresh()
    if self.mainSettings then self:RefreshMainSettings() end
end
function A:RefreshMainSettings()
    local window=self.mainSettings
    window.trader:SetText(L(self.db.options.guildTrader and "ACCOUNT_FOR_GUILD_TRADER" or "IGNORE_GUILD_TRADER"))
    window.auto:SetText(L("AUTO_RESUME_ON_FIND_SETTING")..": "..(self.db.options.autoResume and L("ON") or L("OFF")))
    window.menuHiding:SetText(L("HIDE_OVERVIEW_IN_ESO_MENUS")..": "..(self.db.options.hideInMenus~=false and L("ON") or L("OFF")))
    for _,provider in ipairs(self.priceProviders) do
        window.providers[provider.key]:SetText(provider.short.." – "..provider.name.."  ·  "..(self.db.options[provider.key] and L("ON") or L("OFF")))
    end
end
function A:HasIntegratedSettings()
    local lam=LibAddonMenu2
    local panel=self.lamPanel or _G.ALTHIOptions
    return lam and type(lam.OpenToPanel)=="function" and panel~=nil
end
function A:OpenMainSettings()
    local lam=LibAddonMenu2
    local panel=self.lamPanel or _G.ALTHIOptions
    if self:HasIntegratedSettings() then
        self:CloseAllDialogs()
        lam:OpenToPanel(panel)
        return
    end
    self:OpenStandaloneSettings()
end
function A:OpenStandaloneSettings()
    if not self.mainSettings then
        local window=WINDOW_MANAGER:CreateTopLevelWindow("ALTHIMainSettings")
        local screenHeight=GuiRoot:GetHeight() or 1000
        window:SetDimensions(920,math.max(430,math.min(850,screenHeight-40)))
        window:SetAnchor(CENTER,GuiRoot,CENTER,0,0); window:SetMouseEnabled(true)
        window:SetMovable(true); window:SetClampedToScreen(true); self:Backdrop(window)
        local title=self:Label(window,"ZoFontWinH2"); title:SetAnchor(TOPLEFT,window,TOPLEFT,22,14)
        title:SetText(self:GoldText("ALTHI Suite"))
        local subtitle=self:Label(window,"ZoFontGame")
        subtitle:SetAnchor(TOPLEFT,window,TOPLEFT,22,48); subtitle:SetText("")
        local authors=self:Label(window,"ZoFontGameSmall")
        authors:SetAnchor(TOPLEFT,window,TOPLEFT,22,78); authors:SetText(L("AUTHORS")..self.authors)
        local viewport=WINDOW_MANAGER:CreateControl(nil,window,CT_CONTROL)
        viewport:SetAnchor(TOPLEFT,window,TOPLEFT,22,112); viewport:SetAnchor(BOTTOMRIGHT,window,BOTTOMRIGHT,-44,-60)
        viewport:SetAutoRectClipChildren(true)
        local body=WINDOW_MANAGER:CreateControl(nil,viewport,CT_CONTROL); body:SetDimensions(850,2380)
        local function Text(text,y,height,font)
            local label=self:Label(body,font); label:SetAnchor(TOPLEFT,body,TOPLEFT,0,y)
            label:SetDimensions(840,height); label:SetMaxLineCount(4); label:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE)
            label:SetText(text); return label
        end
        Text(L("SEARCH_CATEGORIES_CHOOSE_MATERIALS_AND_SET_CUSTOM_PRICES_TOTALS_INCLUD"),0,64)
        Text(self:GoldText(L("WINDOWS_DISPLAY")),76,28,"ZoFontWinH3")
        for index,action in ipairs(self:WindowActions()) do
            local button=self:MenuButton(body,action.name,400,action.run)
            button:SetAnchor(TOPLEFT,body,TOPLEFT,((index-1)%2)*430,110+math.floor((index-1)/2)*40)
        end
        window.auto=self:Button(body,"",830,function() self:SetAutomatic(not self.db.options.autoResume) end)
        window.auto:SetAnchor(TOPLEFT,body,TOPLEFT,0,202)
        window.menuHiding=self:MenuButton(body,"",830,function() self:SetMenuHiding(self.db.options.hideInMenus==false) end)
        window.menuHiding:SetAnchor(TOPLEFT,body,TOPLEFT,0,242)
        window.recallConfirmation=self:MenuButton(body,'',830,function() self:SetSurveyTravelConfirmation(self.db.options.confirmSurveyTravel==false) end)
        window.recallConfirmation:SetAnchor(TOPLEFT,body,TOPLEFT,0,277); window.recallConfirmation:SetHeight(25)
        Text(self:GoldText(L("PRICE_SOURCES")),302,30,"ZoFontWinH3")
        window.trader=self:MenuButton(body,"",830,function() self:SetGuildTrader(not self.db.options.guildTrader) end)
        window.trader:SetAnchor(TOPLEFT,body,TOPLEFT,0,340)
        Text(L("THIS_SETTING_CONTROLS_PRICES_THROUGHOUT_THE_ADDON_ACCOUNT_FOR_GUILD_TR"),378,88,"ZoFontGameSmall")
        Text(L("ALL_SOURCE_AND_CUSTOM_PRICES_ARE_GROSS_WHEN_ENABLED_GROSS_0_93_7_SALE_"),478,88,"ZoFontGameSmall")
        Text(L("CHOOSE_THE_PRICE_ADDONS_TO_USE_THE_FIRST_ENABLED_SOURCE_WITH_AN_AVAILA"),572,56)
        Text(L("ORDER_ALTHI_OVERRIDE_AGS_TTC_ATT_MM_NPC_VENDOR_PRICE"),640,56)
        window.providers={}
        for index,provider in ipairs(self.priceProviders) do
            local key=provider.key; local y=712+(index-1)*67
            local button=self:MenuButton(body,"",820,function()
                self.db.options[key]=not self.db.options[key]; self:RefreshPrices(); self:RefreshMainSettings()
            end)
            button:SetAnchor(TOPLEFT,body,TOPLEFT,0,y); window.providers[key]=button
        end
        Text(L("AGS_USES_YOUR_LAST_OWN_LISTING_PRICE_PER_UNIT_NOT_A_CONFIRMED_SALE_NPC"),998,88,"ZoFontGameSmall")
        Text(L("REFINE_LONG_STATS"),1090,28,"ZoFontWinH3")
        window.resetFishing=self:MenuButton(body,L("REFINE_RESET_FISHING"),830,function() ZO_Dialogs_ShowDialog("ALTHI_FISHING_TOTAL_RESET") end)
        window.resetFishing:SetAnchor(TOPLEFT,body,TOPLEFT,0,1126)
        window.resetRefining=self:MenuButton(body,L('REFINE_RESET_TOTAL'),830,function() ZO_Dialogs_ShowDialog('ALTHARVESTITEMS_REFINING_RESET') end)
        window.resetRefining:SetAnchor(TOPLEFT,body,TOPLEFT,0,1166)
        Text(L('GOLD_MODULE'),1240,28,'ZoFontWinH3')
        local import=self:MenuButton(body,L('GOLD_IMPORT_BUTTON'),830,function() self:ConfirmGoldImport() end)
        import:SetAnchor(TOPLEFT,body,TOPLEFT,0,1276)
        Text(L('GOLD_IMPORT_HELP'),1312,76,'ZoFontGameSmall')
        window.cartography=self:MenuButton(body,'',830,function() self:SetCartographyEnabled(not self:CartographyState().enabled) end)
        window.cartography:SetAnchor(TOPLEFT,body,TOPLEFT,0,1396)
        local control=self:MenuButton(body,L('CARTO_CHECK'),830,function() self:CartographySummary() end)
        control:SetAnchor(TOPLEFT,body,TOPLEFT,0,1436)
        window.cartographyPins=self:MenuButton(body,'',830,function() self:SetCartographyPins(self:CartographyState().pins==false) end)
        window.cartographyPins:SetAnchor(TOPLEFT,body,TOPLEFT,0,1476)
        Text(L('CARTO_PIN_DEPENDENCY'),1510,45,'ZoFontGameSmall')
        window.biteNotice=self:MenuButton(body,'',830,function() self:SetBiteOption('fishingBiteNotice',self.db.options.fishingBiteNotice==false) end)
        window.biteNotice:SetAnchor(TOPLEFT,body,TOPLEFT,0,1570)
        window.biteSound=self:MenuButton(body,'',830,function() self:SetBiteOption('fishingBiteSound',self.db.options.fishingBiteSound==false) end)
        window.biteSound:SetAnchor(TOPLEFT,body,TOPLEFT,0,1610)
        window.farmMode=self:MenuButton(body,'',830,function() self:SetNormalFarmMode(not self:FarmRateState().enabled) end)
        window.farmMode:SetAnchor(TOPLEFT,body,TOPLEFT,0,1660)
        Text(L('FARM_HELP'),1698,70,'ZoFontGameSmall')
        window.characterWindows=self:MenuButton(body,'',830,function() self:SetCharacterWindowMode(not self:WindowProfileState().perCharacter) end)
        window.characterWindows:SetAnchor(TOPLEFT,body,TOPLEFT,0,1784)
        Text(L('WINDOW_CHARACTER_HELP'),1822,70,'ZoFontGameSmall')
        window.waymarks=self:MenuButton(body,'',830,function() self:SetWaymarksVisible(not self:WaymarkState().enabled) end)
        window.waymarks:SetAnchor(TOPLEFT,body,TOPLEFT,0,1910)
        Text(L('WAY_HELP'),1948,96,'ZoFontGameSmall')
        window.waymarkStyle=self:MenuButton(body,'',830,function() self:CycleWaymarkStyle() end)
        window.waymarkStyle:SetAnchor(TOPLEFT,body,TOPLEFT,0,2050)
        Text(L('WAY_STYLE_HELP'),2088,60,'ZoFontGameSmall')
        window.waymarkOpacityLabel=Text('',2160,28,'ZoFontGameSmall')
        local track=WINDOW_MANAGER:CreateControl(nil,body,CT_TEXTURE)
        track:SetAnchor(TOPLEFT,body,TOPLEFT,6,2210); track:SetDimensions(798,3); track:SetColor(0.65,0.6,0.4,0.6)
        window.waymarkOpacity=WINDOW_MANAGER:CreateControl(nil,body,CT_SLIDER)
        local opacity=window.waymarkOpacity
        opacity:SetAnchor(TOPLEFT,body,TOPLEFT,0,2195); opacity:SetDimensions(810,30)
        opacity:SetOrientation(ORIENTATION_HORIZONTAL); opacity:SetMouseEnabled(true)
        opacity:SetMinMax(0,100); opacity:SetValueStep(1)
        opacity:SetThumbTexture('EsoUI/Art/Miscellaneous/scrollbox_elevator.dds',
            'EsoUI/Art/Miscellaneous/scrollbox_elevator_disabled.dds',
            'EsoUI/Art/Miscellaneous/scrollbox_elevator.dds',16,26,0,0,1,1)
        opacity:SetHandler('OnValueChanged',function(_,value)
            if not window.waymarkOpacitySync then self:SetWaymarkOpacity(value/100) end
        end)
        Text(L('WAY_OPACITY_HELP'),2232,64,'ZoFontGameSmall')
        local diary=self:MenuButton(body,L('DIARY_TITLE'),830,function() self:OpenFieldDiary() end)
        diary:SetAnchor(TOPLEFT,body,TOPLEFT,0,2318)
        local maxOffset=math.max(0,2380-(window:GetHeight()-172))
        local slider=self:MakeSlider("ALTHIMainSettingsSlider",window,116,-64,function(value)
            window.offset=value; body:ClearAnchors(); body:SetAnchor(TOPLEFT,viewport,TOPLEFT,0,-value)
        end)
        slider:SetMinMax(0,math.max(1,maxOffset)); slider:SetValue(0); slider:SetHidden(maxOffset==0)
        window:SetHandler("OnMouseWheel",function(_,delta) slider:SetValue(math.max(0,math.min(maxOffset,(window.offset or 0)-delta*60))) end)
        window.althiRoot=true; self:CloseIcon(window)
        self.mainSettings=window
    end
    self:RefreshMainSettings(); self:ShowDialog(self.mainSettings)
end
function A:RegisterLAM()
    local lam=LibAddonMenu2
    if not lam or not lam.RegisterAddonPanel or not lam.RegisterOptionControls then return end
    self.lamPanel=lam:RegisterAddonPanel("ALTHIOptions",{type="panel",name="ALTHI",displayName=self.title,
        author=self.authors,version=self.version,registerForRefresh=true})
    local options={
        {type="description",text=L("SEARCH_CATEGORIES_CHOOSE_MATERIALS_AND_SET_CUSTOM_PRICES_TOTALS_INCLUD")},
        {type="header",name=L("WINDOWS_DISPLAY")},
    }
    for _,action in ipairs(self:WindowActions()) do options[#options+1]={type="button",name=action.name,func=action.run} end
    options[#options+1]={type="checkbox",name=L("AUTO_RESUME_ON_FIND_SETTING"),
        getFunc=function() return self.db.options.autoResume end,setFunc=function(value) self:SetAutomatic(value) end}
    options[#options+1]={type="checkbox",name=L("HIDE_OVERVIEW_IN_ESO_MENUS"),
        getFunc=function() return self.db.options.hideInMenus~=false end,setFunc=function(value) self:SetMenuHiding(value) end}
    options[#options+1]={type='checkbox',name=L('SURVEY_CONFIRM_SETTING'),
        getFunc=function() return self.db.options.confirmSurveyTravel~=false end,
        setFunc=function(value) self:SetSurveyTravelConfirmation(value) end}
    options[#options+1]={type="checkbox",name=L("AUTO_BAIT"),
        getFunc=function() return self.db.options.autoBait end,
        setFunc=function(value) self.db.options.autoBait=value; self:QueueRefresh() end}
    options[#options+1]={type="header",name=L("PRICE_SOURCES")}
    options[#options+1]={type="dropdown",name=L("GUILD_TRADER"),
        choices={L("IGNORE_GUILD_TRADER"),L("ACCOUNT_FOR_GUILD_TRADER")},
        getFunc=function() return L(self.db.options.guildTrader and "ACCOUNT_FOR_GUILD_TRADER" or "IGNORE_GUILD_TRADER") end,
        setFunc=function(value) self:SetGuildTrader(value==L("ACCOUNT_FOR_GUILD_TRADER")) end}
    options[#options+1]={type="description",text=L("THIS_SETTING_CONTROLS_PRICES_THROUGHOUT_THE_ADDON_ACCOUNT_FOR_GUILD_TR")}
    options[#options+1]={type="description",text=L("ALL_SOURCE_AND_CUSTOM_PRICES_ARE_GROSS_WHEN_ENABLED_GROSS_0_93_7_SALE_")}
    options[#options+1]={type="description",text=L("CHOOSE_THE_PRICE_ADDONS_TO_USE_THE_FIRST_ENABLED_SOURCE_WITH_AN_AVAILA")}
    options[#options+1]={type="description",text=L("ORDER_ALTHI_OVERRIDE_AGS_TTC_ATT_MM_NPC_VENDOR_PRICE")}
    for _,provider in ipairs(self.priceProviders) do
        local key=provider.key
        options[#options+1]={type="checkbox",name=provider.short.." – "..provider.name,getFunc=function() return self.db.options[key] end,
            setFunc=function(value) self.db.options[key]=value; self:RefreshPrices(); if self.mainSettings then self:RefreshMainSettings() end end}
        options[#options+1]={type="divider"}
    end
    options[#options+1]={type="description",text=L("AGS_USES_YOUR_LAST_OWN_LISTING_PRICE_PER_UNIT_NOT_A_CONFIRMED_SALE_NPC")}
    options[#options+1]={type="header",name=L("REFINE_LONG_STATS")}
    options[#options+1]={type="button",name=L("REFINE_RESET_FISHING"),func=function() ZO_Dialogs_ShowDialog("ALTHI_FISHING_TOTAL_RESET") end}
    options[#options+1]={type='button',name=L('REFINE_RESET_TOTAL'),func=function() ZO_Dialogs_ShowDialog('ALTHARVESTITEMS_REFINING_RESET') end}
    options[#options+1]={type='header',name=L('GOLD_MODULE')}
    options[#options+1]={type='button',name=L('GOLD_IMPORT_BUTTON'),func=function() self:ConfirmGoldImport() end}
    options[#options+1]={type='description',text=L('GOLD_IMPORT_HELP')}
    options[#options+1]={type='checkbox',name=L('CARTO_ENABLE'),getFunc=function() return self:CartographyState().enabled end,
        setFunc=function(v) self:SetCartographyEnabled(v) end}
    options[#options+1]={type='button',name=L('CARTO_CHECK'),func=function() self:CartographySummary() end}
    options[#options+1]={type='checkbox',name=L('CARTO_MAP_PINS'),tooltip=L('CARTO_PIN_DEPENDENCY'),
        getFunc=function() return self:CartographyState().pins~=false end,setFunc=function(v) self:SetCartographyPins(v) end}
    options[#options+1]={type='checkbox',name=L('FISH_BITE_SETTING'),tooltip=L('FISH_BITE_HELP'),
        getFunc=function() return self.db.options.fishingBiteNotice~=false end,setFunc=function(v) self:SetBiteOption('fishingBiteNotice',v) end}
    options[#options+1]={type='checkbox',name=L('FISH_BITE_SOUND'),
        getFunc=function() return self.db.options.fishingBiteSound~=false end,setFunc=function(v) self:SetBiteOption('fishingBiteSound',v) end}
    options[#options+1]={type='checkbox',name=L('FARM_MODE'),tooltip=L('FARM_HELP'),
        getFunc=function() return self:FarmRateState().enabled end,setFunc=function(v) self:SetNormalFarmMode(v) end}
    options[#options+1]={type='checkbox',name=L('WINDOW_CHARACTER_MODE'),tooltip=L('WINDOW_CHARACTER_HELP'),
        getFunc=function() return self:WindowProfileState().perCharacter end,setFunc=function(v) self:SetCharacterWindowMode(v) end}
    options[#options+1]={type='slider',name=L('WAY_OPACITY'),tooltip=L('WAY_OPACITY_HELP'),min=0,max=100,step=1,
        getFunc=function() return self:WaymarkOpacity()*100 end,setFunc=function(value) self:SetWaymarkOpacity(value/100) end}
    options[#options+1]={type='dropdown',name=L('WAY_STYLE'),tooltip=L('WAY_STYLE_HELP'),
        choices={L('WAY_STONE'),L('WAY_WOOD'),L('WAY_RANDOM')},choicesValues={'stone','wood','random'},
        getFunc=function() return self:WaymarkStyle() end,setFunc=function(value) self:SetWaymarkStyle(value) end}
    options[#options+1]={type='checkbox',name=L('WAY_VISIBLE'),tooltip=L('WAY_HELP'),
        getFunc=function() return self:WaymarkState().enabled end,setFunc=function(v) self:SetWaymarksVisible(v) end}
    options[#options+1]={type='button',name=L('DIARY_TITLE'),func=function() self:OpenFieldDiary() end}
    lam:RegisterOptionControls("ALTHIOptions",options)
end

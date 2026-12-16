-- Shared option model: native LAM submenus and standalone accordion.
local A=ALTHarvestItems
local function L(k) return A:T(k) end
A.priceProviders={{key='useAGS',short='AGS',name='Awesome Guild Store'},{key='useTTC',short='TTC',name='Tamriel Trade Centre'},
 {key='useATT',short='ATT',name="Arkadius' Trade Tools"},{key='useMM',short='MM',name='Master Merchant'}}
function A:WindowActions()
 return {{name=L('OPEN_FILTER_LIST'),run=function() self:OpenSettings() end},{name=L('SHOW_MAIN_WINDOW'),run=function() self:ToggleWindow(true) end},
 {name=L('VIEW_AND_TRANSPARENCY'),run=function() self:OpenViewSettings() end},{name=L('CHOOSE_LANGUAGE'),run=function() self:OpenLanguagePicker(false) end}}
end
function A:SetAutomatic(v)
 self.db.options.autoStart=true;self.db.options.autoResume=v==true;self:QueueRefresh()
 if self.mainSettings then self:RefreshMainSettings() end
end
function A:SettingsGroups()
 local groups={}
 local function group(id,key) local g={id=id,name=L(key),controls={}};groups[#groups+1]=g;return g.controls end
 local function button(t,key,fn,tip) t[#t+1]={type='button',name=L(key),func=fn,tooltip=tip and L(tip),width='full'} end
 local function check(t,key,get,set,tip) t[#t+1]={type='checkbox',name=L(key),getFunc=get,setFunc=set,tooltip=tip and L(tip),width='full'} end
 local function desc(t,key) t[#t+1]={type='description',text=L(key)} end
 local t=group('general','SET_GENERAL')
 for _,a in ipairs(self:WindowActions()) do t[#t+1]={type='button',name=a.name,func=a.run,width='full'} end
 button(t,'SET_DIARY_OPEN',function() self:OpenFieldDiary() end,'SET_DIARY_ACCESS')
 button(t,'SET_KEYBINDS',function() self:OpenNativeKeybindings() end)
 check(t,'AUTO_RESUME_ON_FIND_SETTING',function() return self.db.options.autoResume end,function(v) self:SetAutomatic(v) end,'SET_AUTO_HELP')
 check(t,'SURVEY_CONFIRM_SETTING',function() return self.db.options.confirmSurveyTravel~=false end,function(v) self:SetSurveyTravelConfirmation(v) end)
 check(t,'WINDOW_CHARACTER_MODE',function() return self:WindowProfileState().perCharacter end,function(v) self:SetCharacterWindowMode(v) end,'WINDOW_CHARACTER_HELP')
 check(t,'IP_SETTING',function() return self:InventoryPriceState().enabled end,function(v) self:SetInventoryPrices(v) end,'IP_SETTING_HELP')
 check(t,'SVA_SETTING',function() return self:SurveyValueAutomatic() end,function(v) self:SetSurveyValueAutomatic(v) end,'SVA_HELP')
 t=group('prices','PRICE_SOURCES')
 check(t,'GUILD_TRADER',function() return self.db.options.guildTrader end,function(v) self:SetGuildTrader(v) end)
 desc(t,'THIS_SETTING_CONTROLS_PRICES_THROUGHOUT_THE_ADDON_ACCOUNT_FOR_GUILD_TR')
 desc(t,'ALL_SOURCE_AND_CUSTOM_PRICES_ARE_GROSS_WHEN_ENABLED_GROSS_0_93_7_SALE_');desc(t,'SET_TRADER_ACCESS')
 t[#t+1]={type='divider'};desc(t,'CHOOSE_THE_PRICE_ADDONS_TO_USE_THE_FIRST_ENABLED_SOURCE_WITH_AN_AVAILA')
 desc(t,'ORDER_ALTHI_OVERRIDE_AGS_TTC_ATT_MM_NPC_VENDOR_PRICE')
 for _,p in ipairs(self.priceProviders) do local key=p.key
  t[#t+1]={type='checkbox',name=p.short..' – '..p.name,width='full',getFunc=function() return self.db.options[key] end,
   setFunc=function(v) self.db.options[key]=v;self:RefreshPrices();if self.mainSettings then self:RefreshMainSettings() end end}
 end
 desc(t,'AGS_USES_YOUR_LAST_OWN_LISTING_PRICE_PER_UNIT_NOT_A_CONFIRMED_SALE_NPC')
 t=group('fishing','FISHING')
 check(t,'AUTO_BAIT',function() return self.db.options.autoBait end,function(v) self.db.options.autoBait=v;self:QueueRefresh() end,'SET_BAIT_HELP')
 check(t,'FISH_BITE_SETTING',function() return self.db.options.fishingBiteNotice~=false end,function(v) self:SetBiteOption('fishingBiteNotice',v) end,'FISH_BITE_HELP')
 check(t,'FISH_BITE_SOUND',function() return self.db.options.fishingBiteSound~=false end,function(v) self:SetBiteOption('fishingBiteSound',v) end)
 button(t,'REFINE_RESET_FISHING',function() ZO_Dialogs_ShowDialog('ALTHI_FISHING_TOTAL_RESET') end,'SET_FISH_RESET_HELP')
 t=group('statistics','REFINE_LONG_STATS');button(t,'REFINE_RESET_TOTAL',function() ZO_Dialogs_ShowDialog('ALTHARVESTITEMS_REFINING_RESET') end)
 t=group('gold','GOLD_MODULE');button(t,'SET_IMPORT',function() self:ConfirmGoldImport() end,'GOLD_IMPORT_HELP');desc(t,'GOLD_IMPORT_HELP')
 t=group('cartography','SET_CARTOGRAPHY')
 check(t,'CARTO_ENABLE',function() return self:CartographyState().enabled end,function(v) self:SetCartographyEnabled(v) end)
 button(t,'CARTO_CHECK',function() self:CartographySummary() end)
 check(t,'CARTO_MAP_PINS',function() return self:CartographyState().pins~=false end,function(v) self:SetCartographyPins(v) end,'CARTO_PIN_DEPENDENCY')
 check(t,'WAY_VISIBLE',function() return self:WaymarkState().enabled end,function(v) self:SetWaymarksVisible(v) end,'WAY_HELP')
 t[#t+1]={type='slider',name=L('WAY_OPACITY'),tooltip=L('WAY_OPACITY_HELP'),min=0,max=100,step=1,width='full',
  getFunc=function() return self:WaymarkOpacity()*100 end,setFunc=function(v) self:SetWaymarkOpacity(v/100) end}
 local names,values=self:WaymarkStyleChoices()
 t[#t+1]={type='dropdown',name=L('WAY_STYLE'),tooltip=L('WAY_STYLE_HELP'),choices=names,choicesValues=values,width='full',
  getFunc=function() return self:WaymarkStyle() end,setFunc=function(v) self:SetWaymarkStyle(v) end}
 check(t,'WMR_SHADOW',function() return self:WaymarkState().contactShadows~=false end,function(v) self:SetWaymarkContactShadows(v) end,'WMR_SHADOW_HELP')
 t=group('diary','DIARY_TITLE');button(t,'SET_DIARY_OPEN',function() self:OpenFieldDiary() end,'SET_DIARY_ACCESS')
 check(t,'FARM_MODE',function() return self:FarmRateState().enabled end,function(v) self:SetNormalFarmMode(v) end,'FARM_HELP')
 return groups
end
function A:HasIntegratedSettings()
 return LibAddonMenu2 and type(LibAddonMenu2.OpenToPanel)=='function' and (self.lamPanel or _G.ALTHIOptions)~=nil
end
function A:OpenMainSettings()
 if self:HasIntegratedSettings() then self:CloseAllDialogs();LibAddonMenu2:OpenToPanel(self.lamPanel or _G.ALTHIOptions) else self:OpenStandaloneSettings() end
end
function A:RegisterLAM()
 local lam=LibAddonMenu2;if not lam or not lam.RegisterAddonPanel or not lam.RegisterOptionControls then return end
 self.lamPanel=lam:RegisterAddonPanel('ALTHIOptions',{type='panel',name='ALTHI',displayName=self.title,author=self.authors,version=self.version,registerForRefresh=true})
 local options={{type='description',text=L('SEARCH_CATEGORIES_CHOOSE_MATERIALS_AND_SET_CUSTOM_PRICES_TOTALS_INCLUD')}}
 for _,g in ipairs(self:SettingsGroups()) do options[#options+1]={type='submenu',name=g.name,controls=g.controls} end
 lam:RegisterOptionControls('ALTHIOptions',options)
end
function A:RefreshMainSettings()
 local w=self.mainSettings;if not w then return end
 for _,g in ipairs(w.groups or {}) do for _,c in ipairs(g.controls) do local d=c.option
  if d.type=='checkbox' then c:SetText(d.name..': '..L(d.getFunc() and 'ON' or 'OFF'))
  elseif d.type=='dropdown' then local text='';for i,k in ipairs(d.choicesValues or d.choices) do if k==d.getFunc() then text=d.choices[i];break end end;c:SetText(d.name..': '..text)
  elseif d.type=='slider' then c.syncing=true;c:SetValue(d.getFunc());c.syncing=nil;c.caption:SetText(d.name..': '..math.floor(d.getFunc()+.5)..'%') end
 end end
end
function A:LayoutMainSettings()
 local w=self.mainSettings;local y=0
 for _,g in ipairs(w.groups) do
  g.header:ClearAnchors();g.header:SetAnchor(TOPLEFT,w.body,TOPLEFT,0,y);y=y+44;g.header:SetText((g.expanded and '− ' or '+ ')..g.name)
  g.body:ClearAnchors();g.body:SetAnchor(TOPLEFT,w.body,TOPLEFT,0,y);g.body:SetHidden(not g.expanded)
  if g.expanded then y=y+g.height+12 end
 end
 w.body:SetHeight(math.max(1,y));w.maxOffset=math.max(0,y-(w:GetHeight()-172));w.offset=math.min(w.offset or 0,w.maxOffset)
 w.slider:SetMinMax(0,math.max(1,w.maxOffset));w.slider:SetHidden(w.maxOffset==0);w.slider:SetValue(w.offset)
end
function A:OpenStandaloneSettings()
 if not self.mainSettings then
  local w=WINDOW_MANAGER:CreateTopLevelWindow('ALTHIMainSettings');self.mainSettings=w
  w:SetDimensions(920,math.max(430,math.min(850,(GuiRoot:GetHeight() or 1000)-40)));w:SetAnchor(CENTER,GuiRoot,CENTER,0,0)
  w:SetMouseEnabled(true);w:SetMovable(true);w:SetClampedToScreen(true);self:Backdrop(w)
  local title=self:Label(w,'ZoFontWinH2');title:SetAnchor(TOPLEFT,w,TOPLEFT,22,14);title:SetText(self:GoldText('ALTHI Suite – Gather, Craft & Trade'))
  local authors=self:Label(w,'ZoFontGameSmall');authors:SetAnchor(TOPLEFT,w,TOPLEFT,22,58);authors:SetText(L('AUTHORS')..self.authors)
  local viewport=WINDOW_MANAGER:CreateControl(nil,w,CT_CONTROL);viewport:SetAnchor(TOPLEFT,w,TOPLEFT,22,112);viewport:SetAnchor(BOTTOMRIGHT,w,BOTTOMRIGHT,-44,-60);viewport:SetAutoRectClipChildren(true)
  w.body=WINDOW_MANAGER:CreateControl(nil,viewport,CT_CONTROL);w.body:SetWidth(850);w.groups={}
  -- Keep the established internal control references used by feature refresh
  -- wrappers, while the actual layout now belongs to the grouped model.
  local references={CARTO_ENABLE='cartography',CARTO_MAP_PINS='cartographyPins',
   FISH_BITE_SETTING='biteNotice',FISH_BITE_SOUND='biteSound',FARM_MODE='farmMode',
   REFINE_RESET_FISHING='resetFishing',REFINE_RESET_TOTAL='resetRefining',
   WINDOW_CHARACTER_MODE='characterWindows',WAY_STYLE='waymarkStyle',WAY_VISIBLE='waymarks',
   WMR_SHADOW='waymarkShadows',IP_SETTING='inventoryPrices'}
  w.slider=self:MakeSlider('ALTHIMainSettingsSlider',w,116,-64,function(v) w.offset=v;w.body:ClearAnchors();w.body:SetAnchor(TOPLEFT,viewport,TOPLEFT,0,-v) end)
  for _,spec in ipairs(self:SettingsGroups()) do
   local g={id=spec.id,name=spec.name,expanded=false,controls={}};w.groups[#w.groups+1]=g
   g.header=self:MenuButton(w.body,'',830,function() g.expanded=not g.expanded;self:LayoutMainSettings() end);g.header:SetHeight(36)
   g.body=WINDOW_MANAGER:CreateControl(nil,w.body,CT_CONTROL);g.body:SetWidth(840);local y=0
   for _,d in ipairs(spec.controls) do local c,height
    if d.type=='description' then c=self:Label(g.body,'ZoFontGameSmall');c:SetDimensions(820,84);c:SetMaxLineCount(4);c:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE);c:SetText(d.text);height=92
    elseif d.type=='divider' then c=WINDOW_MANAGER:CreateControl(nil,g.body,CT_TEXTURE);c:SetDimensions(820,1);c:SetColor(.65,.6,.4,.6);height=14
    elseif d.type=='slider' then
     c=WINDOW_MANAGER:CreateControl(nil,g.body,CT_SLIDER);c:SetDimensions(820,28);c:SetOrientation(ORIENTATION_HORIZONTAL);c:SetMouseEnabled(true);c:SetMinMax(d.min,d.max);c:SetValueStep(d.step)
     c:SetThumbTexture('EsoUI/Art/Miscellaneous/scrollbox_elevator.dds','EsoUI/Art/Miscellaneous/scrollbox_elevator_disabled.dds','EsoUI/Art/Miscellaneous/scrollbox_elevator.dds',16,26,0,0,1,1)
     c.caption=self:Label(g.body,'ZoFontGameSmall');c.caption:SetDimensions(820,26);c.caption:SetAnchor(TOPLEFT,g.body,TOPLEFT,0,y);y=y+28
     c:SetHandler('OnValueChanged',function(control,v) if not control.syncing then d.setFunc(v);self:RefreshMainSettings() end end);height=40
    else c=self:MenuButton(g.body,d.name,820,function()
     if d.type=='button' then d.func() elseif d.type=='checkbox' then d.setFunc(not d.getFunc())
     else local choices=d.choicesValues or d.choices;for i,v in ipairs(choices) do if v==d.getFunc() then d.setFunc(choices[i%#choices+1]);break end end end
     self:RefreshMainSettings()
    end);c:SetFont('ZoFontGame');c:SetHeight(36);height=44 end
    c.option=d;c:SetAnchor(TOPLEFT,g.body,TOPLEFT,0,y);g.controls[#g.controls+1]=c;y=y+height
    for key,field in pairs(references) do if d.name==L(key) then w[field]=c;break end end
    if d.tooltip then c:SetHandler('OnMouseEnter',function(control) self:ShowSuiteTip(control,TOP,d.tooltip) end);c:SetHandler('OnMouseExit',function() self:HideSuiteTip() end) end
   end
   g.height=y;g.body:SetHeight(math.max(1,y))
  end
  w:SetHandler('OnMouseWheel',function(_,delta) w.slider:SetValue(math.max(0,math.min(w.maxOffset,(w.offset or 0)-delta*60))) end)
  w.althiRoot=true;self:CloseIcon(w)
 end
 self:RefreshMainSettings();self:LayoutMainSettings();self:ShowDialog(self.mainSettings)
end

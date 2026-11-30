-- Gold Standard | Console-friendly, collapsible settings.
-- Native Add-Ons menu keeps controller focus. No ESO scene switching.
local GS = GoldStandard

function GS:InitializeSettings()
    local lam = LibAddonMenu2
    if type(lam) ~= "table" or type(lam.RegisterAddonPanel) ~= "function" then return end
    local panelId="GoldStandard_Options"
    lam:RegisterAddonPanel(panelId,{
        type="panel",name="Gold Standard",
        displayName="|cE8BC63GOLD STANDARD|r  |cCCCCCCKnow What It's Worth.|r",
        author="Trash Man Enterprises",version=self.version,
        registerForRefresh=true,registerForDefaults=true,
    })
    local function settingKey(key)
        local id,axis=key:match("^(%a+)Pos([XY])$")
        if not id then id=key:match("^(%a+)Scale$");if id then axis="scale" end end
        return id,axis
    end
    local function get(key)
        local id,axis=settingKey(key)
        if id then return self:LayoutValue(id,axis=="X" and "x" or axis=="Y" and "y" or "scale") end
        return self.saved[key]
    end
    local function set(key,value)
        local id,axis=settingKey(key)
        if id then
            self:ChangeLayoutSetting(id,axis=="X" and "x" or axis=="Y" and "y" or "scale",value)
            return
        end
        self.saved[key]=value
        if key:match("^wealth.*Keep$") then self.wealthSnapshot=nil;self.empireCache=nil end
        if key=="minProfit" or key=="minROI" or key=="resaleFee" or key=="marketMultiplier" then
            self:AnalyzeAllFlips()
        end
        self:Refresh()
    end
    local function toggle(name,key,tip)
        return {type="checkbox",name=name,tooltip=tip,getFunc=function()return get(key)end,
            setFunc=function(v)set(key,v)end,default=self.defaults[key]}
    end
    local function slider(name,key,min,max,step,tip)
        return {type="slider",name=name,tooltip=tip,min=min,max=max,step=step,
            getFunc=function()return get(key)end,setFunc=function(v)set(key,v)end,
            default=self.defaults[key] or 100}
    end
    local function action(name,fn)
        return {type="button",name=name,func=fn}
    end
    local function submenu(name,items)
        return {type="submenu",name=name,controls=items}
    end
    local reserves={
        {type="description",text="Reserve is per individual material, not the category total. Surplus above the reserve may be withdrawn. Zero keeps none."},
    }
    for _,c in ipairs(self.materialCategories) do
        reserves[#reserves+1]=slider(c.name,c.key,0,50000,c.basic and 100 or 1,"Quantity of each individual material to keep in the Craft Bag.")
    end
    reserves[#reserves+1]=slider("Upgrade Materials (all crafts)","wealthUpgradeKeep",0,5000,1,"Tempers, wax, rosin, plating and upgrade grains. Overrides the craft category reserve.")
    reserves[#reserves+1]=slider("Furnishings (Vault)","wealthFurnitureKeep",0,1000,1,"Separate from furnishing crafting materials.")
    local layout={}
    local function addWindow(name,id)
        layout[#layout+1]={type="header",name=name}
        layout[#layout+1]=slider(name.." X",id.."PosX",0,100,1)
        layout[#layout+1]=slider(name.." Y",id.."PosY",0,100,1)
        layout[#layout+1]=slider(name.." Size",id.."Scale",65,150,5)
        layout[#layout+1]=action("Preview / Hide "..name,function()self:ShowLayoutSliderPreview(id)end)
        layout[#layout+1]=action("Reset "..name,function()self:ResetSliderLayout(id)end)
    end
    addWindow("Tracker HUD","hud")
    addWindow("Surplus HUD","wealth")
    addWindow("Loot Popup","toast")
    addWindow("Dashboard","panel")
    addWindow("Flip Finder Popup","popup")
    layout[#layout+1]=action("Hide All Previews",function()self:CloseSliderPreview()end)
    local controls={
        action("Surplus Advisor / Withdraw / Return",function()self:OpenPanelFromSettings("advisor")end),
        action("Trader Sales & Postings",function()self:OpenPanelFromSettings("sales")end),
        action("Open Tracker",function()self:OpenPanelFromSettings("tracker")end),
        action("Open Empire",function()self:OpenPanelFromSettings("empire")end),
        action("Flip Finder Results",function()self:OpenPanelFromSettings("flip")end),
        action("Close Dashboard",function()self:HidePanel()end),
        submenu("Earnings & Currencies",{
            toggle("Enable Tracking","tracking"),
            toggle("Show Tracker HUD","showHUD"),
            toggle("Show Gold Balances","hudShowGold"),
            toggle("Show AP Conversion","hudShowAP"),
            toggle("Show Tel Var Conversion","hudShowTelVar"),
            action("Reset Session",function()self:ResetSession()end),
        }),
        submenu("Loot Popups",{
            toggle("Show Loot Popups","showLootToast"),
            toggle("Show Missing Prices","showUnpriced"),
            slider("Minimum Loot Value (g)","minToast",0,100000,100),
            slider("Display Time (sec)","toastSeconds",1,10,1),
        }),
        submenu("Material Reserves",reserves),
        submenu("Surplus & Wealth",{
            toggle("Show Surplus HUD","showWealthHUD"),
            slider("Open Trader Slots","surplusSlots",1,150,1,"Maximum number of separate backpack stacks to prepare."),
            {type="dropdown",name="Withdrawal Priority",choices={"Highest stack value","Most excess"},getFunc=function()return self:SurplusPriorityName()end,setFunc=function(v)set("surplusPriority",v=="Most excess" and 2 or 1)end,default="Highest stack value"},
            toggle("Include Furnishing Vault","surplusIncludeVault"),
            action("Refresh Surplus",function()self:ScanWealth(true);self:Refresh()end),
        }),
        submenu("FLIP FINDER",{
            toggle("Auto-Scan Visited Traders","autoFlipScan"),
            toggle("Show Trader Popup","flipPopup"),
            slider("Maximum Scan Pages","autoScanPages",1,40,1),
            slider("Minimum Profit (g)","minProfit",0,1000000,500),
            slider("Minimum ROI (%)","minROI",0,500,5),
            slider("Selling Costs (%)","resaleFee",0,30,1),
            slider("Market Price Adjustment (%)","marketMultiplier",25,150,5),
        }),
        submenu("HUD Position & Size",layout),
    }
    lam:RegisterOptionControls(panelId,controls)
end

function GS:OpenPanelFromSettings(tab)
    self.dashboardFromSettings=true
    self:ShowPanel(tab)
end
function GS:SettingsDashboardNavigate(direction)
    if not self.panel or self.panel:IsHidden() then self:OpenPanelFromSettings("tracker") end
    self:SwitchTab(direction)
end
function GS:SettingsDashboardPage(direction)
    if not self.panel or self.panel:IsHidden() then self:OpenPanelFromSettings("tracker") end
    self:PageScroll(direction)
end

local ADDON_NAME = "MyOmBuffHUD"
local TIMER_NAME = ADDON_NAME .. "_Timer"
local ICON_GAP, DEFAULT_SIZE, PREVIEW_SECONDS = 12, 64, 3
local MAJOR_SLAYER_ID, RO_COOLDOWN_SECONDS = 93109, 22

local BUFF_DEFINITIONS = {
    major = {
        [61745]={name="Major Berserk",order=1},
        [61665]={name="Major Brutality",order=2},
        [109966]={name="Major Courage",order=3},
        [61705]={name="Major Endurance",order=4},
        [61716]={name="Major Evasion",order=5},
        [61736]={name="Major Expedition",order=6},
        [61747]={name="Major Force",order=7},
        [61698]={name="Major Fortitude",order=8},
        [61709]={name="Major Heroism",order=9},
        [61707]={name="Major Intellect",order=10},
        [61711]={name="Major Mending",order=11},
        [61722]={name="Major Protection",order=12},
        [61694]={name="Major Resolve",order=13},
        [61667]={name="Major Savagery",order=14},
        [93109]={name="Major Slayer",order=15},
    },
    minor = {
        [76618]={name="Minor Aegis",order=1},
        [61744]={name="Minor Berserk",order=2},
        [61662]={name="Minor Brutality",order=3},
        [147417]={name="Minor Courage",order=4},
        [61704]={name="Minor Endurance",order=5},
        [61715]={name="Minor Evasion",order=6},
        [61735]={name="Minor Expedition",order=7},
        [61746]={name="Minor Force",order=8},
        [61697]={name="Minor Fortitude",order=9},
        [61708]={name="Minor Heroism",order=10},
        [61706]={name="Minor Intellect",order=11},
        [61710]={name="Minor Mending",order=12},
        [61721]={name="Minor Protection",order=13},
        [61693]={name="Minor Resolve",order=14},
        [61666]={name="Minor Savagery",order=15},
        [76617]={name="Minor Slayer",order=16},
        [88490]={name="Minor Toughness",order=17},
        [61549]={name="Minor Vitality",order=18},
    },
    unique = {
        [61737]={name="Empower",order=1},
        [63569]={name="Gallop",order=2},
        [61771]={name="Powerful Assault",order=3},
    },
}
local CATEGORIES = {"major", "minor", "unique"}
local DEFAULT_ORDER = {61744, 61747, 93109}
local ALL_BUFFS = {}
for _, category in ipairs(CATEGORIES) do
    for id, data in pairs(BUFF_DEFINITIONS[category]) do ALL_BUFFS[id] = data end
end

MyOmBuffHUD = MyOmBuffHUD or {}
local controls, activeEnds = {}, {}
local root, hudFragment
local previewUntil = 0
local previewScene = nil
local roCooldownEnd = nil -- Estimated from observed GAINED; not persisted.

local function Size()
    return MyOmBuffHUD.saved and MyOmBuffHUD.saved.iconSize or DEFAULT_SIZE
end
local function Order()
    return MyOmBuffHUD.saved and MyOmBuffHUD.saved.selectedBuffOrder or DEFAULT_ORDER
end
local function Width()
    local n = #Order()
    return n == 0 and 0 or n * Size() + (n-1) * ICON_GAP
end
local function CenterX() return math.floor(GuiRoot:GetWidth() / 2) end
local function CenterY() return math.floor((GuiRoot:GetHeight() - Size()) / 2) end
local function IsSelected(id)
    for _, value in ipairs(Order()) do if value == id then return true end end
    return false
end
local function NormalizeOrder(order)
    local normalized, seen = {}, {}
    if type(order) ~= "table" then order = DEFAULT_ORDER end
    for _, id in ipairs(order) do
        if ALL_BUFFS[id] and not seen[id] then
            normalized[#normalized + 1] = id
            seen[id] = true
        end
    end
    return normalized
end
local function ChangeSelected(id, enabled)
    local selected = MyOmBuffHUD.saved.selectedBuffOrder
    local found
    for i, value in ipairs(selected) do if value == id then found = i; break end end
    if enabled and not found then selected[#selected+1] = id
    elseif not enabled and found then table.remove(selected, found)
    else return false end
    return true
end
local function InitSavedVars()
    local saved = ZO_SavedVars:NewAccountWide("MyOmBuffHUD_Saved", 1, nil, {
        iconSize=DEFAULT_SIZE,
        posY=CenterY(),
        selectedBuffOrder={61744,61747,93109},
        roaringMode=false,
    })
    MyOmBuffHUD.saved = saved
    saved.selectedBuffOrder = NormalizeOrder(saved.selectedBuffOrder)
    if saved.roaringMode == nil then saved.roaringMode = false end
    if saved.centerX == nil then
        if type(saved.posX) == "number" and saved.posX > 0 then
            saved.centerX = math.min(GuiRoot:GetWidth(), math.max(0,
                saved.posX + (3*DEFAULT_SIZE + 2*ICON_GAP)/2))
        else
            saved.centerX = CenterX()
        end
    end
end
local function ApplyPosition()
    root:ClearAnchors()
    root:SetAnchor(TOP, GuiRoot, TOPLEFT, MyOmBuffHUD.saved.centerX, MyOmBuffHUD.saved.posY)
end
local function ApplyIconSize()
    if not root then return end
    local size = Size()
    root:SetDimensions(math.max(1,Width()), size)
    local shown = {}
    for i, id in ipairs(Order()) do
        local entry = controls[id]
        shown[id] = true
        if entry then
            entry.control:SetDimensions(size,size)
            entry.control:ClearAnchors()
            entry.control:SetAnchor(TOPLEFT,root,TOPLEFT,(i-1)*(size+ICON_GAP),0)
            entry.timer:SetFont(string.format("$(BOLD_FONT)|%d|soft-shadow-thick",math.max(16,math.floor(size*.5))))
        end
    end
    for id, entry in pairs(controls) do
        if not shown[id] then entry.control:SetHidden(true) end
    end
    MyOmBuffHUD.saved.posY = math.min(MyOmBuffHUD.saved.posY, math.max(0,GuiRoot:GetHeight()-size))
    ApplyPosition()
end

-- This HUD is attached only to the two gameplay scenes. During settings
-- adjustment we explicitly override visibility for three seconds, then
-- restore it according to the CURRENT scene, not the scene at preview start.
local function IsGameplayScene()
    if not SCENE_MANAGER or not SCENE_MANAGER.GetCurrentScene then return false end
    local scene = SCENE_MANAGER:GetCurrentScene()
    return scene ~= nil and (scene == HUD_SCENE or scene == HUD_UI_SCENE)
end
local function RestoreSceneVisibility()
    if root then root:SetHidden(not IsGameplayScene()) end
end
local function Previewing() return previewUntil > GetFrameTimeSeconds() end
local function EndPreview()
    previewUntil = 0
    previewScene = nil
    RestoreSceneVisibility()
end

local function Inactive(id)
    activeEnds[id] = nil
    local entry = controls[id]
    if not entry then return end
    entry.timer:SetText("")
    if IsSelected(id) then
        entry.icon:SetColor(.4,.4,.4,1)
        entry.control:SetHidden(false)
        if id == MAJOR_SLAYER_ID and MyOmBuffHUD.saved.roaringMode and roCooldownEnd then
            local remaining = roCooldownEnd - GetFrameTimeSeconds()
            if remaining > 0 then
                entry.timer:SetFont(string.format("$(BOLD_FONT)|%d|soft-shadow-thick",math.max(16,math.floor(Size()*.5))))
                entry.timer:SetText(tostring(math.ceil(remaining)))
            else
                entry.timer:SetFont(string.format("$(BOLD_FONT)|%d|soft-shadow-thick",math.max(12,math.floor(Size()*.27))))
                entry.timer:SetText("READY")
            end
        end
    else
        entry.control:SetHidden(true)
    end
end
local function Active(id, endTime, icon)
    if not IsSelected(id) then return end
    local entry = controls[id]
    if not entry then return end
    activeEnds[id] = endTime
    entry.icon:SetTexture(icon and icon ~= "" and icon or GetAbilityIcon(id))
    entry.icon:SetColor(1,1,1,1)
    entry.control:SetHidden(false)
    if id == MAJOR_SLAYER_ID and MyOmBuffHUD.saved.roaringMode then
        entry.timer:SetFont(string.format("$(BOLD_FONT)|%d|soft-shadow-thick",math.max(16,math.floor(Size()*.5))))
    end
end
local function UpdateTimers()
    local now = GetFrameTimeSeconds()
    if previewUntil > 0 then
        -- Opening a different menu or returning to gameplay cancels the preview.
        if now >= previewUntil or (previewScene and SCENE_MANAGER:GetCurrentScene() ~= previewScene) then
            EndPreview()
        else
            root:SetHidden(false)
            return
        end
    end
    for _, id in ipairs(Order()) do
        local entry = controls[id]
        local ending = activeEnds[id]
        if entry then
            if ending and ending > now then
                entry.icon:SetColor(1,1,1,1)
                entry.control:SetHidden(false)
                if id == MAJOR_SLAYER_ID and MyOmBuffHUD.saved.roaringMode then
                    entry.timer:SetFont(string.format("$(BOLD_FONT)|%d|soft-shadow-thick",math.max(16,math.floor(Size()*.5))))
                end
                entry.timer:SetText(tostring(math.ceil(ending-now)))
            else
                Inactive(id)
            end
        end
    end
end
local function RefreshCurrentBuffs()
    for id in pairs(activeEnds) do activeEnds[id]=nil end
    for _, id in ipairs(Order()) do Inactive(id) end
    local now = GetFrameTimeSeconds()
    for i=1,GetNumBuffs("player") do
        local _,_,ending,_,_,icon,_,_,_,_,id = GetUnitBuffInfo("player",i)
        if IsSelected(id) and ending and ending > now then Active(id,ending,icon) end
    end
    UpdateTimers()
end
local function StartPreview()
    if not root then return end
    previewScene = SCENE_MANAGER and SCENE_MANAGER:GetCurrentScene() or nil
    previewUntil = GetFrameTimeSeconds() + PREVIEW_SECONDS
    root:SetHidden(false) -- Important: child preview alone is hidden by menu scene.
    for _, id in ipairs(Order()) do
        local entry = controls[id]
        if entry then
            entry.control:SetHidden(false)
            entry.icon:SetColor(1,1,1,1)
            entry.timer:SetText("8")
            entry.timer:SetFont(string.format("$(BOLD_FONT)|%d|soft-shadow-thick",math.max(16,math.floor(Size()*.5))))
        end
    end
end
local function OnEffectChanged(_,changeType,_,_,unitTag,_,ending,_,icon,
    _,_,_,_,_,_,id)
    if unitTag ~= "player" or not IsSelected(id) then return end
    if changeType == EFFECT_RESULT_GAINED or changeType == EFFECT_RESULT_UPDATED then
        if id == MAJOR_SLAYER_ID and MyOmBuffHUD.saved.roaringMode
            and changeType == EFFECT_RESULT_GAINED then
            local now = GetFrameTimeSeconds()
            if not roCooldownEnd or now >= roCooldownEnd then
                roCooldownEnd = now + RO_COOLDOWN_SECONDS
            end
        end
        Active(id,ending,icon)
        if not Previewing() then UpdateTimers() end
    elseif changeType == EFFECT_RESULT_FADED then
        if not Previewing() then Inactive(id) else activeEnds[id] = nil end
    end
end
local function MakeBuff(id)
    local size = Size()
    local control = WINDOW_MANAGER:CreateControl(ADDON_NAME.."_Buff_"..id,root,CT_CONTROL)
    control:SetDimensions(size,size)
    control:SetAnchor(TOPLEFT,root,TOPLEFT,0,0)
    control:SetHidden(true)
    local icon = WINDOW_MANAGER:CreateControl(ADDON_NAME.."_Icon_"..id,control,CT_TEXTURE)
    icon:SetAnchorFill(control)
    icon:SetTexture(GetAbilityIcon(id))
    icon:SetTextureCoords(0,1,0,1)
    icon:SetColor(.4,.4,.4,1)
    local border = WINDOW_MANAGER:CreateControl(nil,control,CT_BACKDROP)
    border:SetAnchorFill(control)
    border:SetCenterColor(0,0,0,0)
    border:SetEdgeColor(0,0,0,1)
    border:SetEdgeTexture(nil,2,2,2)
    local timer = WINDOW_MANAGER:CreateControl(ADDON_NAME.."_Timer_"..id,control,CT_LABEL)
    timer:SetAnchor(CENTER,control,CENTER,0,0)
    timer:SetFont(string.format("$(BOLD_FONT)|%d|soft-shadow-thick",math.max(16,math.floor(size*.5))))
    timer:SetColor(1,1,1,1)
    timer:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    timer:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    controls[id]={control=control,icon=icon,timer=timer}
end
local function MakeUI()
    root = WINDOW_MANAGER:CreateTopLevelWindow(ADDON_NAME.."_Root")
    root:SetDimensions(math.max(1,Width()),Size())
    root:SetDrawLayer(DL_OVERLAY)
    root:SetMouseEnabled(false)
    root:SetMovable(false)
    root:SetClampedToScreen(false)
    root:SetHidden(true)
    ApplyPosition()
    for id in pairs(ALL_BUFFS) do MakeBuff(id) end
    ApplyIconSize()
    RefreshCurrentBuffs()
end
local function SetupHUDVisibility()
    hudFragment = ZO_SimpleSceneFragment:New(root)
    HUD_SCENE:AddFragment(hudFragment)
    HUD_UI_SCENE:AddFragment(hudFragment)
end
local function MakeSettings()
    local settings = LibHarvensAddonSettings:AddAddon(ADDON_NAME,{
        allowDefaults=true,allowRefresh=true,
        defaultsFunction=function()
            local s=MyOmBuffHUD.saved
            s.centerX,s.posY,s.iconSize=CenterX(),CenterY(),DEFAULT_SIZE
            s.selectedBuffOrder=NormalizeOrder(DEFAULT_ORDER)
            s.roaringMode=false
            roCooldownEnd=nil
            ApplyIconSize()
            RefreshCurrentBuffs()
            StartPreview()
        end,
    })
    local L=LibHarvensAddonSettings
    settings:AddSettings({
        {type=L.ST_SECTION,label="表示設定"},
        {type=L.ST_SLIDER,label="アイコンサイズ",min=32,max=128,step=4,default=DEFAULT_SIZE,
            getFunction=function() return MyOmBuffHUD.saved.iconSize end,
            setFunction=function(v) MyOmBuffHUD.saved.iconSize=v;ApplyIconSize();StartPreview() end},
        {type=L.ST_SECTION,label="位置調整"},
        {type=L.ST_SLIDER,label="横軸（HUDの中心）",min=0,max=GuiRoot:GetWidth(),step=10,default=CenterX(),
            getFunction=function() return MyOmBuffHUD.saved.centerX end,
            setFunction=function(v) MyOmBuffHUD.saved.centerX=v;ApplyPosition();StartPreview() end},
        {type=L.ST_SLIDER,label="縦軸",min=0,max=math.max(0,GuiRoot:GetHeight()-Size()),step=10,default=CenterY(),
            getFunction=function() return MyOmBuffHUD.saved.posY end,
            setFunction=function(v) MyOmBuffHUD.saved.posY=v;ApplyPosition();StartPreview() end},
    })
    settings:AddSettings({
        {type=L.ST_SECTION,label="好機の雄叫び"},
        {type=L.ST_CHECKBOX,label="好機モード（Major Slayer）",
            tooltip="Major Slayer付与時から22秒を推定。バフ終了後はクールタイム、終了時はREADYを表示。",
            default=false,
            getFunction=function() return MyOmBuffHUD.saved.roaringMode end,
            setFunction=function(enabled)
                MyOmBuffHUD.saved.roaringMode=enabled
                roCooldownEnd=nil
                RefreshCurrentBuffs()
                StartPreview()
            end},
    })
    for _, category in ipairs(CATEGORIES) do
        local list={}
        for id,data in pairs(BUFF_DEFINITIONS[category]) do
            list[#list+1]={id=id,name=data.name,order=data.order}
        end
        table.sort(list,function(a,b) return a.order < b.order end)
        settings:AddSetting({type=L.ST_SECTION,
            label=category=="major" and "Major Buffs" or
            (category=="minor" and "Minor Buffs" or "Unique Buffs")})
        for _,data in ipairs(list) do
            local id=data.id
            settings:AddSetting({type=L.ST_CHECKBOX,label=data.name,
                tooltip=function()
                    -- GetAbilityName follows the current game client language.
                    local localizedName = GetAbilityName(id)
                    if type(localizedName) ~= "string" or localizedName == "" then
                        localizedName = data.name
                    end
                    return string.format("%s\nAbility ID: %d", localizedName, id)
                end,
                default=(id==61744 or id==61747 or id==93109),
                getFunction=function() return IsSelected(id) end,
                setFunction=function(v)
                    if ChangeSelected(id,v) then
                        if not v then activeEnds[id]=nil; controls[id].control:SetHidden(true) end
                        ApplyIconSize()
                        RefreshCurrentBuffs()
                        StartPreview()
                    end
                end})
        end
    end
end
local function Initialize()
    InitSavedVars()
    MakeUI()
    SetupHUDVisibility()
    MakeSettings()
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME,EVENT_EFFECT_CHANGED,OnEffectChanged)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME,EVENT_EFFECT_CHANGED,REGISTER_FILTER_UNIT_TAG,"player")
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME.."_PlayerActivated",EVENT_PLAYER_ACTIVATED,RefreshCurrentBuffs)
    EVENT_MANAGER:RegisterForUpdate(TIMER_NAME,100,UpdateTimers)
end
local function OnAddOnLoaded(_,name)
    if name~=ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME,EVENT_ADD_ON_LOADED)
    Initialize()
end
EVENT_MANAGER:RegisterForEvent(ADDON_NAME,EVENT_ADD_ON_LOADED,OnAddOnLoaded)

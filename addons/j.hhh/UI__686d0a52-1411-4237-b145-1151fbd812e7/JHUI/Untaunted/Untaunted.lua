-- Based on Untaunted 1.1.6 by Solinur (Artistic-2.0; see LICENSE.md).
-- JH UI console integration: original effects, source rules, colours and options.
local Untaunted = {}
MyUIMover.Untaunted=Untaunted
local em=EVENT_MANAGER
local NS="JHUI_Untaunted"
local scaleOk,scaleValue=pcall(GetSetting,SETTING_TYPE_UI, UI_SETTING_CUSTOM_SCALE)
local dx=1/math.max(.1,scaleOk and tonumber(scaleValue) or 1)
local db,window
local rows, free, tracked, registered = {}, {}, {}, {}
local activeCount=0
local running=false
local preview=false
local pvpDisabled=false
local function splitCSV(text)
    local result,seen={},{}
    for token in tostring(text or ""):gmatch("[^,]+") do
        local id=tonumber(token)
        if id and id>0 and id==math.floor(id) and not seen[id] then
            result[#result+1]=id; seen[id]=true
        end
    end
    return result
end
local defaults = {
	["window"]           = { x = 150 * dx, y = 150 * dx, height = zo_round(25 / dx) * dx, width = zo_round(300 / dx) * dx },
	["showmarker"]       = false,
	["markersize"]       = 26,
	["growthdirection"]  = false, --false=down
	["maxbars"]          = 15, --false=down
	["bardirection"]     = false, --false=to the left
	["accountwide"]      = true,
	["trackonlyplayer"]  = true,
	["disablePvP"]       = false,
	["trackedabilities"] = {
		{ 38541,  true }, -- Taunt
		{ 52788,  true }, -- Taunt Immunity
		{ 17906,  false }, -- Crusher
		{ 68588,  false }, -- Minor Breach (PotL)
		{ 62787,  false }, -- Major Breach
		{ 80020,  false }, -- Minor Lifesteal
		{ 39100,  false }, -- Minor Magickasteal
		{ 81519,  false }, -- Minor Vulnerability
		{ 122389, false }, -- Major Vulnerability
		{ 62988,  false }, -- Off Balance
		{ 134599, false }, -- Off Balance Immunity
		{ 17945,  false }, -- Weakening
		{ 40224,  false }, -- Aggresive Horn
		{ 21763,  false }, -- Power of the Light
		{ 44373,  false }, -- Burning Embers
		{ 127070, false }, -- Way of Martial Knowledge
		{ 126597, false }, -- Touch of Z'en
	},
	["customabilities"]  = {}

}

local AbilityCopies = {	
	[81519] = { 51434, 61782, 68359, 79715, 79717, 79720, 79723, 79726, 79843, 79844, 79845, 79846, 117025, 118613, 120030, 124803, 124804, 124806, 130155, 130168, 130173, 130809 }, -- Minor Vulnerability
	[80020] = { 86304, 86305, 86307, 88565, 88575, 88606, 92653, 121634, 148043 }, -- Minor Lifesteal
	[64144] = { 79090, 79091, 79309, 79311, 60416, 84358 }, -- Minor Fracture
	[68588] = { 38688, 61742, 83031, 84358, 108825, 120019, 126685, 146908 }, -- Minor Breach	
	[62988] = { 62968, 39077, 130145, 130129, 130139, 45902, 25256, 34733, 34737, 23808, 20806, 34117, 125750, 131562, 45834, 137257, 137312, 120014 }, -- Off Balance
	[62787] = { 28307, 33363, 34386, 36972, 36980, 40254, 48946, 53881, 61743, 62474, 62485, 62775, 78609, 85362, 91175, 91200, 100988, 108951, 111788, 117818, 118438, 120010 }, -- Major Breach
	[122389] = { 106754, 106755, 106758, 106760, 106762, 122177, 122397 }, -- Major Vulnerability
	[39100] = { 26220, 26809, 88401, 88402, 88576, 125316, 148044 }, -- Minor Magickasteal
	[38541] = { 38254 }, -- Taunt
}

local function now() return GetFrameTimeSeconds() end
local function layout()
    local h,w=db.window.height,db.window.width
    window:SetDimensions(w, math.max(1,#rows)*(h+4))
    local anchor=db.growthdirection and BOTTOMLEFT or TOPLEFT
    for i,r in ipairs(rows) do
        local c=r.control
        c:ClearAnchors()
        c:SetAnchor(anchor,window,anchor,0,(i-1)*(h+4)*(db.growthdirection and -1 or 1))
        c:SetDimensions(w,h)
        r.bg:SetDimensions(w,h)
        r.icon:SetDimensions(h,h)
        r.timer:SetDimensions(math.max(38,h*1.65),h)
        local font=string.format("%s|%d|soft-shadow-thin",GetString(SI_UNTAUNTED_FONT),math.max(10,math.floor(h*5/6+4-4*dx)))
        r.label:SetFont(font); r.timer:SetFont(font)
        r.bar:ClearAnchors()
        if db.bardirection then
            r.bar:SetAnchor(TOPRIGHT,r.bg,TOPRIGHT,-dx,dx)
        else
            r.bar:SetAnchor(TOPLEFT,r.icon,TOPRIGHT,dx,dx)
        end
        r.bar:SetHeight(math.max(1,h-2*dx))
    end
end
local function applyPosition()
    local a=db.growthdirection and BOTTOMLEFT or TOPLEFT
    window:ClearAnchors(); window:SetAnchor(a,GuiRoot,a,db.window.x,db.window.y)
end
function Untaunted.SaveLoc()
    if not window then return end
    local x=window:GetLeft()-GuiRoot:GetLeft()
    local y=db.growthdirection and (window:GetBottom()-GuiRoot:GetBottom()) or (window:GetTop()-GuiRoot:GetTop())
    db.window.x,db.window.y=x,y
    applyPosition()
end
local function acquire(id,ability,name,source,t0,t1,icon)
    local row=table.remove(free)
    if not row then
        local c=WINDOW_MANAGER:CreateControlFromVirtual("JHUI_UntauntedRow"..tostring(activeCount+1),window,"JHUI_UntauntedItemTemplate")
        activeCount=activeCount+1
        row={control=c,bg=c:GetNamedChild("Bg"),bar=c:GetNamedChild("Bar"),icon=c:GetNamedChild("Icon"),
             label=c:GetNamedChild("Label"),timer=c:GetNamedChild("Timer")}
    end
    row.id,row.ability,row.source,row.begin,row.finish=id,ability,source,t0,t1
    row.key=tostring(id)..":"..ability
    row.name=name or ""
    row.faded=false
    row.label:SetText(zo_strformat("<<!aC:1>>",row.name))
    row.icon:SetTexture(icon and icon~="" and icon or GetAbilityIcon(ability))
    row.bar:SetMinMax(0,1); row.bar:SetValue(1)
    row.bg:SetEdgeTexture(nil,1,1,dx)
    row.bg:SetEdgeColor(1,1,0,0)
    row.control:SetHidden(false)
    rows[#rows+1]=row; tracked[row.key]=row
    layout()
    return row
end
local function remove(index)
    local row=table.remove(rows,index)
    tracked[row.key]=nil
    row.control:SetHidden(true)
    row.id,row.ability,row.key,row.name=nil,nil,nil,nil
    free[#free+1]=row
end
local function clear()
    for i=#rows,1,-1 do remove(i) end
    window:SetHidden(true)
    if running then em:UnregisterForUpdate(NS.."Tick"); running=false end
end
local function paint(r,t)
    local left=math.max(0,r.finish-t)
    local fraction=zo_clamp(left/math.max(.01,r.finish-r.begin),0,1)
    local red,green,blue
    if r.source==COMBAT_UNIT_TYPE_PLAYER then
        if fraction>=.5 then red,green,blue=(1-fraction)*1.4,.7+(.1*(fraction-.5)*2),0
        else red,green,blue=.8-.2*fraction,1.4*fraction,0 end
    else
        if fraction>=.5 then red,green,blue=.5-.4*(fraction-.5),.5,.2+.6*(fraction-.5)
        else red,green,blue=.5,.3+.4*fraction,.3-.2*fraction end
    end
    r.bar:SetWidth(math.max(0,(db.window.width-db.window.height-2*dx)*fraction))
    r.bar:SetColor(red,green,blue,1)
    r.timer:SetText(left>0 and string.format("%.1f",left) or "")
end
local recentUnits={}
local function tick()
    local t=now()
    local changed=false
    -- Preserve original: an unfaded expired timer is released after one second;
    -- a faded entry remains while the same unit has another recent effect.
    for id in pairs(recentUnits) do recentUnits[id]=nil end
    for _,r in ipairs(rows) do
        if t-r.finish<=5 then recentUnits[r.id]=true end
    end
    for i=#rows,1,-1 do
        local r=rows[i]
        if not preview and ((not r.faded and t-r.finish>1) or (r.faded and not recentUnits[r.id])) then remove(i); changed=true
        else paint(r,t) end
    end
    if changed then layout() end
    if #rows==0 then clear() else window:SetHidden(false) end
end
local function startTick()
    if not running then
        running=true
        em:RegisterForUpdate(NS.."Tick",200,tick)
    end
    tick()
end
local function onTarget()
    for _,r in ipairs(rows) do r.bg:SetEdgeColor(1,1,0,0) end
    if #rows==0 or preview or not DoesUnitExist("reticleover") then return end
    local target=GetUnitName("reticleover")
    for i=1,GetNumBuffs("reticleover") do
        local _,_,finish,_,_,_,_,_,_,_,ability=GetUnitBuffInfo("reticleover",i)
        for _,r in ipairs(rows) do
            if r.ability==ability and math.abs(r.finish-(finish or 0))<.01 and zo_strformat("<<!aC:1>>",target)==zo_strformat("<<!aC:1>>",r.name) then
                r.bg:SetEdgeColor(1,1,0,1)
            end
        end
    end
end
local specialSources={[88401]=true,[120014]=true,[134599]=true}
local function effect(_,change,slot,_,tag,begin,finish,_,icon,_,effectType,_,_,name,id,ability,source)
    if preview or pvpDisabled or not id or id==0 then return end
    if effectType~=BUFF_EFFECT_TYPE_DEBUFF and effectType~=BUFF_EFFECT_TYPE_BUFF then return end
    if source~=COMBAT_UNIT_TYPE_PLAYER and source~=COMBAT_UNIT_TYPE_PLAYER_PET and source~=COMBAT_UNIT_TYPE_GROUP and not specialSources[ability] then return end
    local key=tostring(id)..":"..ability
    local r=tracked[key]
    if change==EFFECT_RESULT_FADED then
        if r and (not finish or finish==0 or finish>=r.finish-.05) then
            r.finish=math.min(r.finish,now())
            r.faded=true
            r.bg:SetEdgeColor(1,1,0,0)
            if not IsUnitInCombat("player") then
                for i,v in ipairs(rows) do if v==r then remove(i);layout();break end end
            end
            tick()
        end
        return
    end
    if change~=EFFECT_RESULT_GAINED and change~=EFFECT_RESULT_UPDATED then return end
    if not finish or finish<=now() then return end
    if not r then
        if #rows>=db.maxbars then return end
        r=acquire(id,ability,name,source,begin or now(),finish,icon)
    else
        r.begin,r.finish,r.source=begin or now(),finish,source
        r.faded=false
    end
    startTick()
    onTarget()
end
local function death(_,_,_,_,_,_,_,_,_,_,_,_,_,_,_,id)
    if preview or not id then return end
    local changed=false
    for i=#rows,1,-1 do if rows[i].id==id then remove(i);changed=true end end
    if changed then layout();tick() end
end
local function combat(_,state)
    if not state and not preview then clear() end
end
local function registerAbilities()
    for id in pairs(registered) do em:UnregisterForEvent(NS.."Ability"..id,EVENT_EFFECT_CHANGED);registered[id]=nil end
    pvpDisabled=db.disablePvP and ((IsPlayerInAvAWorld and IsPlayerInAvAWorld()) or (IsActiveWorldBattleground and IsActiveWorldBattleground()))
    if pvpDisabled then clear();return end
    local function register(id,base)
        if registered[id] then return end
        local key=NS.."Ability"..id
        em:RegisterForEvent(key,EVENT_EFFECT_CHANGED,effect)
        local filters={REGISTER_FILTER_ABILITY_ID,id}
        if REGISTER_FILTER_IS_ERROR then filters[#filters+1]=REGISTER_FILTER_IS_ERROR;filters[#filters+1]=false end
        if db.trackonlyplayer and base~=134599 and base~=39100 and base~=52788 and id~=120014 and id~=88401 then
            filters[#filters+1]=REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE;filters[#filters+1]=COMBAT_UNIT_TYPE_PLAYER
        end
        if base==40224 then filters[#filters+1]=REGISTER_FILTER_UNIT_TAG;filters[#filters+1]="player" end
        em:AddFilterForEvent(key,EVENT_EFFECT_CHANGED,unpack(filters))
        registered[id]=true
    end
    for _,data in ipairs(db.trackedabilities) do
        if data[2] then
            register(data[1],data[1])
            for _,id in ipairs(AbilityCopies[data[1]] or {}) do register(id,data[1]) end
        end
    end
    for _,id in ipairs(db.customabilities) do register(id,id) end
end
local function setMarker(size)
    if db.showmarker and SetFloatingMarkerInfo and MAP_PIN_TYPE_AGGRO then
        pcall(SetFloatingMarkerInfo,MAP_PIN_TYPE_AGGRO,size,"/JHUI/Untaunted/textures/redarrow.dds")
        if SetFloatingMarkerGlobalAlpha then pcall(SetFloatingMarkerGlobalAlpha,1) end
    end
end
function Untaunted.ToggleMarkerSize()
    db.markerSizeToggleEnabled=not db.markerSizeToggleEnabled
    setMarker(db.markersize*(db.markerSizeToggleEnabled and 2.5 or 1))
end
function Untaunted.SetPreview(enabled)
    if preview==enabled then return end
    if enabled and IsUnitInCombat("player") then return end
    clear();preview=enabled
    if enabled then
        local t=now()
        for i=1,math.min(db.maxbars,3) do
            acquire(-i,38541,"Unit "..i,COMBAT_UNIT_TYPE_PLAYER,t-2*i,t+15-i*2)
        end
        for _,r in ipairs(rows) do paint(r,t) end
        window:SetHidden(false)
    end
end
function Untaunted.GetControl() return window end
local function updateSettings()
    layout(); if #rows>0 then tick() end
end
local function makeMenu(accountSettings)
    local def=defaults
	local options = {
		{
			type = "checkbox",
			name = GetString(SI_UNTAUNTED_MENU_AW_NAME),
			tooltip = GetString(SI_UNTAUNTED_MENU_AW_NAME_TOOLTIP),
			default = def.accountwide,
			getFunc = function() return accountSettings.accountwide end,
			setFunc = function(value) accountSettings.accountwide = value end,
			requiresReload = true,
		},
		{
			type = "button",
			name = GetString(SI_UNTAUNTED_MENU_MOVE_BUTTON),
			tooltip = "Use the JH UI controller frame editor.",
			func = function() MyUIMover.StartMoveFramesFromChat() end,
		},
		{
			type = "slider",
			name = GetString(SI_UNTAUNTED_MENU_WINDOW_WIDTH),
			tooltip = GetString(SI_UNTAUNTED_MENU_WINDOW_WIDTH_TOOLTIP),
			min = 100,
			max = 500,
			step = 10,
			default = def.window.width,
			getFunc = function() return zo_round(db.window.width) end,
			setFunc = function(value)
				db.window.width = zo_round(value / dx) * dx
				updateSettings()
			end,
		},
		{
			type = "slider",
			name = GetString(SI_UNTAUNTED_MENU_WINDOW_HEIGHT),
			tooltip = GetString(SI_UNTAUNTED_MENU_WINDOW_HEIGHT_TOOLTIP),
			min = 15,
			max = 40,
			step = 1,
			default = def.window.height,
			getFunc = function() return zo_round(db.window.height) end,
			setFunc = function(value)
				db.window.height = zo_round(value / dx) * dx
				updateSettings()
			end,
		},
		{
			type = "slider",
			name = GetString(SI_UNTAUNTED_MENU_MAX_BARS),
			tooltip = GetString(SI_UNTAUNTED_MENU_MAX_BARS_TOOLTIP),
			min = 5,
			max = 25,
			step = 1,
			default = def.maxbars,
			getFunc = function() return zo_round(db.maxbars) end,
			setFunc = function(value)
				db.maxbars = value
                while #rows>value do remove(#rows) end
				updateSettings()
			end,
		},
		{
			type = "checkbox",
			name = GetString(SI_UNTAUNTED_MENU_GROWTH_DIRECTION),
			tooltip = GetString(SI_UNTAUNTED_MENU_GROWTH_DIRECTION_TOOLTIP),
			default = def.growthdirection,
			getFunc = function() return db.growthdirection end,
			setFunc = function(value)
				db.growthdirection = value;
				applyPosition()
				updateSettings()
				applyPosition()
			end,
		},
		{
			type = "checkbox",
			name = GetString(SI_UNTAUNTED_MENU_BAR_DIRECTION),
			tooltip = GetString(SI_UNTAUNTED_MENU_BAR_DIRECTION_TOOLTIP),
			default = def.bardirection,
			getFunc = function() return db.bardirection end,
			setFunc = function(value)
				db.bardirection = value; updateSettings()
			end,
		},
		{
			type = "checkbox",
			name = GetString(SI_UNTAUNTED_MENU_DISABLE_PVP),
			tooltip = GetString(SI_UNTAUNTED_MENU_DISABLE_PVP_TOOLTIP),
			default = def.disablePvP,
			getFunc = function() return db.disablePvP end,
			setFunc = function(value) db.disablePvP = value; registerAbilities() end,
		},
		{
			type = "checkbox",
			name = GetString(SI_UNTAUNTED_MENU_SHOWMARKER),
			tooltip = GetString(SI_UNTAUNTED_MENU_SHOWMARKER_TOOLTIP),
			default = def.showmarker,
            disabled=function() return not SetFloatingMarkerInfo or not MAP_PIN_TYPE_AGGRO end,
			getFunc = function() return db.showmarker end,
			setFunc = function(value) db.showmarker = value end,
			requiresReload = true,
		},
		{
			type = "slider",
			name = GetString(SI_UNTAUNTED_MENU_MARKERSIZE),
			tooltip = GetString(SI_UNTAUNTED_MENU_MARKERSIZE_TOOLTIP),
			min = 16,
			max = 60,
			step = 2,
			default = def.markersize,
            disabled=function() return not db.showmarker or not SetFloatingMarkerInfo end,
			getFunc = function() return db.markersize end,
			setFunc = function(value)
				db.markersize = value
				setMarker(value)
			end,
		},
		{
			type = "checkbox",
			name = GetString(SI_UNTAUNTED_MENU_TRACKONLYPLAYER),
			tooltip = GetString(SI_UNTAUNTED_MENU_TRACKONLYPLAYER_TOOLTIP),
			default = def.trackonlyplayer,
			getFunc = function() return db.trackonlyplayer end,
			setFunc = function(value)
				db.trackonlyplayer = value
                clear(); registerAbilities()
			end,
		},
	}

	for i, data in ipairs(db.trackedabilities) do
		local id = data[1]
		local name = GetAbilityName(id)
        if not name or name=="" then name=tostring(id) end
		local entry = {
			type = "checkbox",
			name = string.format(GetString(SI_UNTAUNTED_MENU_TRACK), zo_strformat(SI_ABILITY_NAME, name)),
			tooltip = string.format(GetString(SI_UNTAUNTED_MENU_TRACK_TOOLTIP), zo_strformat(SI_ABILITY_NAME, name)),
			default = def.trackedabilities[i][2],
			getFunc = function() return data[2] end,
			setFunc = function(value)
				data[2] = value
                clear(); registerAbilities()
			end,
		}

		table.insert(options, entry)
	end

	options[#options + 1] = {
		type = "editbox",
		name = GetString(SI_UNTAUNTED_MENU_CUSTOM),
		tooltip = GetString(SI_UNTAUNTED_MENU_CUSTOM_TOOLTIP),
		getFunc = function() return table.concat(db.customabilities, ",") end,
		setFunc = function(text)
			clear(); db.customabilities = splitCSV(text)
			registerAbilities()
		end,
		isMultiline = true,
		isExtraWide = true,
		maxChars = 3000,                            -- number (optional)
		textType = TEXT_TYPE_ALL,                   -- number (optional) or function returning a number. Valid TextType numbers: TEXT_TYPE_ALL, TEXT_TYPE_ALPHABETIC, TEXT_TYPE_ALPHABETIC_NO_FULLWIDTH_LATIN, TEXT_TYPE_NUMERIC, TEXT_TYPE_NUMERIC_UNSIGNED_INT, TEXT_TYPE_PASSWORD
		width = "full",                             -- or "half" (optional)
		default = table.concat(def.customabilities, ","), -- default value or function that returns the default value (optional)
	}

    if SetFloatingMarkerInfo and MAP_PIN_TYPE_AGGRO then
        options[#options+1]={type="button",name="Toggle enemy marker size",func=Untaunted.ToggleMarkerSize}
    end
    MyUIMover.extraOptions[#MyUIMover.extraOptions+1]={type="submenu",name="Untaunted",controls=options}
end

local function initialize()
    local account=ZO_SavedVars:NewAccountWide("JHUIUntauntedVars",7,nil,defaults)
    db=account
    if not account.accountwide then db=ZO_SavedVars:NewCharacterIdSettings("JHUIUntauntedVars",7,nil,defaults); db.accountwide=false end
    window=JHUI_Untaunted_TLW
    if not window then return end
    applyPosition();layout();window:SetHidden(true)
    local fragment=ZO_SimpleSceneFragment:New(window)
    Untaunted.fragment=fragment
    for _,scene in pairs({HUD_SCENE,HUD_UI_SCENE,SIEGE_BAR_SCENE,SIEGE_BAR_UI_SCENE}) do scene:AddFragment(fragment) end
    registerAbilities()
    em:RegisterForEvent(NS,EVENT_PLAYER_COMBAT_STATE,combat)
    em:RegisterForEvent(NS,EVENT_RETICLE_TARGET_CHANGED,onTarget)
    em:RegisterForEvent(NS,EVENT_PLAYER_ACTIVATED,function() if not IsUnitInCombat("player") then clear() end; setMarker(db.markersize);registerAbilities() end)
    for i,result in ipairs({ACTION_RESULT_DIED or 2260,ACTION_RESULT_DIED_XP or 2262}) do
        local key=NS.."Death"..i
        em:RegisterForEvent(key,EVENT_COMBAT_EVENT,death)
        em:AddFilterForEvent(key,EVENT_COMBAT_EVENT,REGISTER_FILTER_COMBAT_RESULT,result)
    end
    makeMenu(account)
    setMarker(db.markersize)
end
MyUIMover.Register(initialize)

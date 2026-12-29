-- PC keyboard UI. No automatic trades, outgoing mail or chat.
local C=CZMiniGames
local E=EVENT_MANAGER
local defaults={language=1,invites=1,scale=100,opacity=95,level=2,minimize=true,spectators=true,radial=true,theme=1,sound=true,hudShortcut=true,skinEffects=true,stats={},history={},active={}}
local function account()
    local me=GetUnitDisplayName("player")
    if not me or me=="" then me=GetDisplayName() end
    return me
end
local function group(o)
    local list={}
    local me=account()
    if me and me~="" and o.phase=="home" then o.me=me end
    for i=1,GetGroupSize() do
        local unit=GetGroupUnitTagByIndex(i)
        if unit then
            local name=GetUnitDisplayName(unit)
            if name and name~="" and not AreUnitsEqual(unit,"player") then
                list[#list+1]={name=name,char=GetRawUnitName(unit),unit=unit,online=IsUnitOnline(unit),
                    block=IsUnitIgnored(unit) or (CanCommunicateWith and not CanCommunicateWith(name))}
            end
        end
    end
    o.group=list
    if o.phase=="home" then o.dirty=true end
end
local function title(o)
    if C.language(o.sv)==1 then return "游玩小游戏" end
    return "Play Mini Games"
end
local function contact(o,name)
    if not name or name=="" or IsIgnored(name) or C.same(name,o.me) then return end
    group(o)
    if o.phase~="home" then o:show(true) return end
    o:invite(name)
end
local function hooks(o)
    if o.hooked then return end
    local pt=PLAYER_TO_PLAYER
    if pt and pt.AddMenuEntry and pt.GetRadialMenu and ZO_PreHook then
        o.hooked=true
        -- Insert before Cancel while the standard keyboard wheel is assembled.
        -- Never suppress, replace or re-order the built-in actions.
        ZO_PreHook(pt,"AddMenuEntry",function(self,text)
            if not o.sv.radial or not o.wire or IsInGamepadPreferredMode() or
                text~=GetString(SI_RADIAL_MENU_CANCEL_BUTTON) then return end
            local unit="reticleoverplayer"
            -- Only add our shortcut for a known, current group member.
            -- Do not query unknown players or inspect hidden unit data.
            local name
            if AreUnitsEqual then
                for _,member in ipairs(o.group) do
                    if member.unit and member.online and not member.block and AreUnitsEqual(unit,member.unit) then name=member.name;break end
                end
            end
            if not name or name=="" or IsUnitIgnored(unit) or C.same(name,o.me)
                or (CanCommunicateWith and not CanCommunicateWith(name)) then return end
            local r=self:GetRadialMenu()
            if not r or not r.AddEntry then return end
            local art="CZMiniGames/art/crest.dds"
            r:AddEntry(title(o),art,art,function()
                zo_callLater(function() contact(o,name) end,40)
            end)
        end)
    end
end
local function contexts(o)
    local m=LibCustomMenu
    if not m or not AddCustomMenuItem or not o.wire then return end
    local function add(row)
        if type(row)~="table" or row.isPlayer or row.online==false then return end
        local name=row.displayName or row.accountName or (row.unitTag and GetUnitDisplayName(row.unitTag))
        if not name or name=="" or C.same(name,o.me) or IsIgnored(name) then return end
        AddCustomMenuItem(title(o),function() contact(o,name) end)
    end
    if m.RegisterFriendsListContextMenu then m:RegisterFriendsListContextMenu(add,m.CATEGORY_LATE) end
    if m.RegisterGroupListContextMenu then m:RegisterGroupListContextMenu(add,m.CATEGORY_LATE) end
end
local function menu(o)
    local m=LibAddonMenu2
    if not m or not m.RegisterAddonPanel or not m.RegisterOptionControls
        or not C.Compat.supports("LibAddonMenu-2.0",43) then return end
    local l=C.language(o.sv)
    local zh=l==1
    local panel="CZMiniGamesOptions"
    m:RegisterAddonPanel(panel,{type="panel",name="CZ Mini Games",displayName=zh and "CZ 桌游厅" or "CZ Mini Games",
        author="@CZminus",version=C.version,registerForRefresh=true})
    local controls={
        {type="description",text=C.support(l)},
        {type="button",name=zh and "打开桌游厅" or "Open game table",func=function() o:show(true) end},
        {type="description",text=zh and "语言立即应用到桌游窗口。重载界面后此设置页语言也会更新。" or
            "Language changes apply to the game table now. Reload the UI to refresh this settings page."}
    }
    for _,row in ipairs(C.settingRows(l)) do
        local k=row[1]
        local item={name=row[2],getFunc=function() return o.sv[k] end,setFunc=function(v)
            if k=="scale" then v=C.scaleValue(v);o.recenter=true end
            o.sv[k]=v
            o.dirty=true
        end}
        if type(row[3])=="table" then
            item.type,item.choices,item.choicesValues="dropdown",row[3],{1,2,3}
        elseif row[3] then item.type,item.min,item.max,item.step="slider",row[3],row[4],row[5]
        else item.type="checkbox" end
        controls[#controls+1]=item
    end
    controls[#controls+1]={type="description",text=C.donation(l)}
    m:RegisterOptionControls(panel,controls)
end
local function setup(_,name)
    if name~=C.name then return end
    E:UnregisterForEvent(C.name,EVENT_ADD_ON_LOADED)
    local sv=ZO_SavedVars:NewAccountWide("CZMiniGames_Saved",1,nil,defaults)
    if sv.skinEffects==nil then sv.skinEffects=true end
    sv.stats=sv.stats or {}; sv.history=sv.history or {}; sv.active=sv.active or {}; sv.scale=C.scaleValue(sv.scale)
    local o=C.Room.new(account(),sv)
    o.records=C.Compat.records(sv,GetWorldName())
    if C.Collection then C.Collection.init(o) end
    if C.CollectionTrade and C.CollectionTrade.init then C.CollectionTrade.init(o) end
    C.room=o
    C.UI.init(o)
    if C.HUD then C.HUD.init(o) end
    C.Wire.attach(o)
    group(o)
    o:restoreCheckpoint()
    local function rebuild()
        group(o)
        hooks(o)
    end
    E:RegisterForEvent(C.name,EVENT_PLAYER_ACTIVATED,rebuild)
    E:RegisterForEvent(C.name,EVENT_PLAYER_DEACTIVATED,function() o.nextSaveAt=0;o:checkpoint() end)
    E:RegisterForEvent(C.name,EVENT_GROUP_MEMBER_LEFT,function(_,char,reason,localPlayer,_,accountName)
        o:memberLeft(char,reason,localPlayer,accountName)
        group(o)
    end)
    for _,event in ipairs({EVENT_GROUP_UPDATE,EVENT_GROUP_MEMBER_JOINED,
            EVENT_GROUP_MEMBER_CONNECTED_STATUS,EVENT_GROUP_MEMBER_ACCOUNT_NAME_UPDATED}) do
        E:RegisterForEvent(C.name,event,function() group(o) end)
    end
    E:RegisterForEvent(C.name,EVENT_SCREEN_RESIZED,function() o.dirty=true end)
    hooks(o)
    contexts(o)
    menu(o)
    SLASH_COMMANDS["/czgame"]=function(input)
        local arg=(input or ""):match("^%s*(.-)%s*$")
        local cmd=string.lower(arg)
        if arg~="" and o.phase=="home" then
            if cmd=="ddz" then C.DDZTables.open(o)
            elseif C.PartyGames and C.PartyGames[cmd] then C.PartyTable.open(o,cmd)
            elseif cmd=="ai" then o:practice()
            elseif cmd=="watch" then o:watch() o:show(true)
            elseif cmd=="settings" then o:show(true) o.view="settings"
            elseif cmd=="history" then o:show(true) o.view="history" o.page=1
            elseif cmd=="collection" then o:show(true) o.view="collection" o.page=1
            elseif cmd=="trade" then o:show(true) o.view="collectionTrade" o.page=1
            elseif cmd=="reset" then
                sv.x,sv.y,sv.scale=nil,nil,100
                if C.HUD then C.HUD.reset(o) end
                o.recenter=true o:show(true)
            else contact(o,arg) end
        else o:show(true) end
        C.UI.refresh()
    end
    local before=GetFrameTimeSeconds()
    E:RegisterForUpdate(C.name.."Pulse",100,function()
        local now=GetFrameTimeSeconds()
        local dt=math.max(0,now-before)
        before=now
        local busy=false
        if o.id and not o.ai then
            for _,u in ipairs(o.group) do
                if (u.name==o.peer or (o.viewer and o.watchNames and
                    (u.name==o.watchNames[1] or u.name==o.watchNames[2]))) and u.online
                    and IsUnitInCombat(u.unit) then busy=true break end
            end
        end
        local combat=IsUnitInCombat("player")
        o:tick(dt,combat,busy)
        if C.DDZTables then C.DDZTables.tick(o,dt,combat) end
        if C.PartyTable then C.PartyTable.tick(o,dt,combat) end
        if C.CollectionTrade then C.CollectionTrade.tick(o,dt,combat) end
        C.UI.refresh()
        o:checkpoint()
    end)
end
E:RegisterForEvent(C.name,EVENT_ADD_ON_LOADED,setup)

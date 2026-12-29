-- Account library and per-character actions. SavedVariables contain plain
-- tables only. Neither the active view nor shared aliases are serialized.
local A=AddonProfilesCN
local T=A.T
local character,personal,shared
local sharedFields={profiles=true,tags=true,pins=true,serial=true,slots=true}
local function copy(t)
    if type(t)~="table" then return t end
    local result={}
    for k,v in pairs(t) do result[k]=copy(v) end
    return result
end
local function locate(list,uid)
    if uid then
        for i,p in ipairs(list) do if p.uid==uid then return p,i end end
    end
end
local function prepare(lib)
    local serial=tonumber(lib.serial) or 0
    for _,p in ipairs(lib.profiles) do serial=math.max(serial,tonumber(p.uid) or 0) end
    local seen={}
    for _,p in ipairs(lib.profiles) do
        p.picks=p.picks or {}
        if not p.uid or seen[p.uid] then serial=serial+1 p.uid=serial end
        seen[p.uid]=true
    end
    lib.serial=serial
    -- A separate flag preserves an intentionally empty set of bindings when
    -- the game omits empty saved tables.
    lib.slots=lib.slots or {}
    if not lib.slotsInitialized then
        for i=1,math.min(3,#lib.profiles) do lib.slots[i]=lib.profiles[i].uid end
        lib.slotsInitialized=true
    end
end
local function view(lib,isShared)
    local selected=character.selected
    if isShared then
        local _,idx=locate(lib.profiles,character.accountSelected)
        selected=idx or 0
    end
    return setmetatable({},{
        __index=function(_,key)
            if sharedFields[key] then return lib[key] end
            if key=="selected" then return selected end
            if key=="applied" and (character.lastShared==true)~=isShared then return nil end
            return character[key]
        end,
        __newindex=function(_,key,value)
            if sharedFields[key] then lib[key]=value return end
            if key=="selected" then
                selected=value
                if isShared then
                    local profile=lib.profiles[value]
                    character.accountSelected=profile and profile.uid or nil
                    return
                end
            end
            if key=="applied" then character.lastShared=isShared end
            character[key]=value
        end,
    })
end
function A.initScopes(db)
    character=db
    prepare(db)
    personal=view(db,false)
    shared=nil
    local lib=A.settings.accountProfiles
    if lib and lib.profiles and #lib.profiles>0 then
        prepare(lib)
        lib.tags=lib.tags or {}
        lib.pins=lib.pins or {}
        shared=view(lib,true)
    end
    A.db=db.useAccount and shared or personal
end
function A.isShared() return shared~=nil and A.db==shared end
function A.setShared(value)
    if value and not shared then
        local lib={slotsInitialized=true}
        for k in pairs(sharedFields) do lib[k]=copy(character[k]) end
        A.settings.accountProfiles=lib
        shared=view(lib,true)
        shared.selected=character.selected
    end
    character.useAccount=value==true
    A.db=value and shared or personal
end
function A.getSlot(p)
    if not p or not p.uid then return end
    for n=1,5 do if A.db.slots[n]==p.uid then return n end end
end
function A.slotProfile(n)
    return locate(A.db.profiles,A.db.slots[n])
end
function A.assignSlot(p,n)
    if not p or not p.uid or locate(A.db.profiles,p.uid)~=p then return end
    if n and (type(n)~="number" or n<0 or n>5 or n%1~=0) then return end
    local old=A.getSlot(p)
    if old then A.db.slots[old]=nil end
    if n and n>0 then A.db.slots[n]=p.uid end
end
function A.logoutInfo()
    local target=character.logout
    if not target then return end
    local scope=personal
    if target.account then scope=shared end
    local p=scope and locate(scope.profiles,target.uid)
    if not p then character.logout=nil return end
    return p,target.account==true
end
function A.isLogout(p)
    local target=A.logoutInfo()
    return target~=nil and target==p
end
function A.assignLogout(p,enabled)
    if not p or not p.uid or locate(A.db.profiles,p.uid)~=p then return end
    if enabled then character.logout={account=A.isShared(),uid=p.uid}
    elseif A.isLogout(p) then character.logout=nil end
end
function A.forgetProfile(p)
    A.assignSlot(p,nil)
    A.assignLogout(p,false)
    if A.db.applied==p.uid then A.db.applied=nil end
    if A.isShared() then
        for _,db in pairs(A.settings.characters) do
            if db.logout and db.logout.account and db.logout.uid==p.uid then db.logout=nil end
            if db.accountSelected==p.uid then db.accountSelected=nil end
            if db.lastShared and db.applied==p.uid then db.applied=nil end
        end
    end
end

function A.message(text)
    d("|c60E5D1"..T("插件分类","Addon Profiles").."|r  "..text)
end
local function apply(index,leaving)
    local p=A.db.profiles[index]
    if not p then return false,T("没有指定配置。","No profile assigned.") end
    if IsUnitInCombat("player") then return false,T("战斗中无法切换。","Cannot switch in combat.") end
    local plan=A.plan(A.read(),p)
    if #plan.issues>0 then return false,plan.issues[1] end
    local old=A.db.selected
    A.db.selected=index
    if #plan.changes==0 then
        A.db.applied=p.uid
        if not leaving then
            if A.panel.win and not A.panel.win:IsControlHidden() then A.open(index) end
            A.message(A.profileName(p)..T(" 已生效，无需重载。"," is already active."))
        end
        return true
    end
    local ok,reason=A.commit(plan,leaving)
    if not ok then A.db.selected=old end
    return ok,reason,plan
end
local requested
function A.quickSwitch(n)
    if not A.db then return end
    if requested or (A.sharingOpen and A.sharingOpen()) or (A.canQuickSwitch and not A.canQuickSwitch()) then
        A.message(T("请先完成当前修改再切换。","Finish your current edits before switching."))
        return
    end
    local p,index=A.slotProfile(n)
    if not p then
        A.message(T("快捷位 "..n.." 为空，请在编辑配置中指定。","Slot "..n.." is empty. Assign it in Edit profile."))
        return
    end
    if A.dismissZone then A.dismissZone() end
    local ok,err=apply(index,false)
    if not ok then A.message(err) end
end

-- Set game flags before ESO serializes settings on logout. No ReloadUI and
-- no hook on ordinary zone changes. A cancelled request restores the flags.
local function arm()
    if requested or IsUnitInCombat("player") then return end
    local p,account=A.logoutInfo()
    if not p then return end
    local previous=A.db
    local scope=account and shared or personal
    local _,index=locate(scope.profiles,p.uid)
    local saved={scope=scope,selected=scope.selected,applied=character.applied,
        lastShared=character.lastShared,previous=character.previous}
    -- Always restore the active view, even if the logout profile belongs to
    -- another scope and a game API raises an error during the switch.
    A.db=scope
    local success,done,message,plan=pcall(apply,index,true)
    A.db=previous
    if not success or not done then
        scope.selected=saved.selected
        character.logoutIssue=success and message or T("退出配置未能生效。","Unable to apply your logout profile.")
    else
        saved.plan=plan
        requested=saved
        character.logoutIssue=nil
    end
end
local function clear()
    local saved=requested
    if not saved then return end
    requested=nil
    local plan=saved.plan
    if plan and not A.revertLogout(plan.want,plan.base) then
        A.message(T("退出已取消，插件状态已改变，请检查或还原上次切换。",
            "Logout cancelled. Check your add-ons or use Undo last switch."))
        return
    end
    saved.scope.selected=saved.selected
    character.applied,character.lastShared,character.previous=saved.applied,saved.lastShared,saved.previous
end
function A.registerSwitches()
    for n=1,5 do
        ZO_CreateStringId("SI_BINDING_NAME_ADDONPROFILESCN_SLOT"..n,
            T("直接切换配置 · 快捷位 "..n.."（重载）","Apply profile slot "..n.." and reload"))
    end
    if not ZO_PreHook then return end
    -- Hooks observe only. Returning true would swallow the game's action.
    if Logout then ZO_PreHook("Logout",arm) end
    if Quit then ZO_PreHook("Quit",arm) end
    if CancelLogout then ZO_PreHook("CancelLogout",clear) end
    if ConfirmLogout then
        ZO_PreHook("ConfirmLogout",function(_,option)
            -- The original result can be DISALLOWED even for a forced quit.
            if option==LOGOUT_TYPE_CANCEL then clear()
            elseif option==LOGOUT_TYPE_NORMAL or option==LOGOUT_TYPE_FORCED then arm() end
        end)
    end
    if ReloadUI then ZO_PreHook("ReloadUI",clear) end
    local ns=A.name.."Switch"
    EVENT_MANAGER:RegisterForEvent(ns,EVENT_LOGOUT_DISALLOWED,clear)
    EVENT_MANAGER:RegisterForEvent(ns,EVENT_LOGOUT_DEFERRED,arm)
    EVENT_MANAGER:RegisterForEvent(ns,EVENT_PLAYER_ACTIVATED,clear)
end

local A=AddonProfilesCN
local T=A.T
local function msg(s)
    d("|c60E5D1"..T("插件分类","Addon Profiles").."|r  "..s)
end
local function slash(input)
    local arg=A.clean(input):lower()
    if arg=="new" or arg=="新插件" then A.openNew() return end
    if arg=="health" or arg=="检查" or arg=="异常检查" then A.openHealth() return end
    if arg=="scene" or arg=="场景" then A.reviewZone() return end
    if arg=="share" or arg=="分享" then A.openSharing() return end
    if A.sharingOpen() then A.closeSharing() return end
    if arg=="" then A.toggle() return end
    if arg=="0" or arg=="原始配置" or arg=="original" or arg=="original profile"
        or (A.db.original and A.clean(A.profileName(A.db.original)):lower()==arg) then
        A.open(0)
        return
    end
    local scene=({pve="pve",pvp="pvp",life="life",crafting="life",
        ["采集制造"]="life",["制造采集"]="life",["采集与制造"]="life"})[arg]
    for i,p in ipairs(A.db.profiles) do
        if tonumber(arg)==i or A.clean(p.name):lower()==arg or A.clean(A.profileName(p)):lower()==arg then
            A.open(i)
            return
        end
    end
    if scene then
        for i,p in ipairs(A.db.profiles) do if p.scene==scene then A.open(i) return end end
        A.open(math.max(1,A.db.selected))
        local activity=scene=="life" and T("采集制造","Crafting") or scene:upper()
        msg(T("还没有这类配置，请选择上方的“"..activity.."推荐”。",
            "No profile for this activity yet. Select "..activity.." at the top of the window."))
        return
    end
    msg(T("输入 /cjfl 或 /apcn 打开面板，后接序号、名称、pve、pvp 或 crafting。0 查看原始配置，new 分配新插件，health 检查异常。",
        "Type /apcn or /cjfl with a profile number, name, pve, pvp or crafting. Use 0 for Original, new to assign new add-ons or health to check add-ons."))
end
local firstActivation=true
local found
local function activated()
    if firstActivation then
        firstActivation=false
        if A.resumeAfterLanguage then A.resumeAfterLanguage() end
        if A.db.logoutIssue then
            msg(T("退出配置未应用 · ","Logout profile skipped · ")..A.db.logoutIssue)
            A.db.logoutIssue=nil
        end
    end
    A.zoneActivated()
    if found then
        local rows=found
        found=nil
        A.showNewAlert(rows)
    end
end
local function loaded(_,name)
    if name~=A.name then return end
    EVENT_MANAGER:UnregisterForEvent(A.name,EVENT_ADD_ON_LOADED)
    A.init()
    if A.scanNew then
        local rows=A.scanNew(A.g)
        if #rows>0 then found=rows end
    end
    ZO_CreateStringId("SI_ADDONPROFILESCN_CATEGORY",T("插件分类","Addon Profiles"))
    ZO_CreateStringId("SI_BINDING_NAME_ADDONPROFILESCN_OPEN",T("打开 / 关闭插件分类","Toggle Addon Profiles"))
    SLASH_COMMANDS["/cjfl"]=slash
    SLASH_COMMANDS["/apcn"]=slash
    A.registerSwitches()
    A.registerZones()
    A.registerMenu()
    EVENT_MANAGER:RegisterForEvent(A.name,EVENT_PLAYER_ACTIVATED,activated)
end
EVENT_MANAGER:RegisterForEvent(A.name,EVENT_ADD_ON_LOADED,loaded)

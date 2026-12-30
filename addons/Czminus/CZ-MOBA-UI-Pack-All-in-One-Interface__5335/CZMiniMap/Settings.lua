local A=CZMiniMap
function A.settings()
    local LAM=LibAddonMenu2
    if not LAM then return end
    local T=A.tr
    LAM:RegisterAddonPanel("CZMiniMapSettings",{
        type="panel",name="CZ MiniMap",displayName=T("CZ MiniMap","CZ 峡谷小地图"),author="@CZminus",version="1.0.0",
        registerForRefresh=true,registerForDefaults=true,
    })
    local opts={}
    local function check(k,en,zh,tipEn,tipZh,reload)
        opts[#opts+1]={type="checkbox",name=T(en,zh),tooltip=tipEn and T(tipEn,tipZh) or nil,
            getFunc=function()return A.sv[k]end,setFunc=function(v)A.sv[k]=v;if not reload then A.apply()end end,
            default=A.defaults[k],requiresReload=reload or nil}
    end
    local function slider(k,en,zh,min,max,step)
        opts[#opts+1]={type="slider",name=T(en,zh),min=min,max=max,step=step,
            getFunc=function()return A.sv[k]end,setFunc=function(v)A.sv[k]=v;A.apply()end,default=A.defaults[k]}
    end
    local function header(en,zh)opts[#opts+1]={type="header",name=T(en,zh)}end
    local function desc(en,zh)opts[#opts+1]={type="description",text=T(en,zh)}end
    header("Minimap","小地图")
    check("enable","Enable CZ MiniMap","启用 CZ 小地图")
    check("showMap","Show square minimap","显示方形小地图")
    slider("scale","HUD scale (%)","界面缩放 (%)",60,150,5)
    slider("zoom","Map zoom","地图缩放",1,9,.25)
    slider("pinScale","Map marker size (%)","地图图标大小 (%)",80,280,5)
    check("locked","Lock position","锁定位置")
    opts[#opts+1]={type="button",name=T("Reset position and zoom","重置位置和缩放"),func=function()A.sv.x=4;A.sv.y=4;A.sv.scale=100;A.sv.zoom=A.defaults.zoom;A.sv.pinScale=A.defaults.pinScale;A.apply()end}
    desc("Left-click the map to open the normal world map; right-click places a player waypoint. Wheel / +/- zoom. No movement automation or enemy tracking.",
        "左键点击小地图打开原生大地图，右键放置个人路标；滚轮或加减按钮缩放。无自动移动或敌人追踪。")
    check("showPOI","Discovered / nearby native landmarks","已发现及附近原生地标")
    check("showQuest","Native visible quest pins","原生可见任务标记")
    check("showQuestAreas","Quest search areas","任务搜索范围")
    check("showDigAreas","Antiquity survey areas","古物挖掘搜索范围")
    check("showAddonPins","Show enabled third-party map pins","兼容其他插件地图标记","Mirrors enabled standard map pins and supports HarvestMap composite markers directly (including unknown nodes). Disabled in PvP maps.","读取大地图已启用的标准插件标记，并直接兼容 HarvestMap 的复合标记（包括未知采集节点）；PvP 区域不显示。")
    check("showGroupPins","Visible group members on map","地图显示可见队友")
    check("showWaypoint","Show player waypoint","显示个人路标")
    check("showZone","Show map name","显示地图名称")
    check("avoidLoot","Move loot history away from minimap","拾取提示自动避让小地图","Temporarily moves overlapping keyboard loot history; restores its original HUD position when hidden.","临时移动与小地图重叠的键鼠拾取提示；隐藏时恢复原有 HUD 位置。")
    header("Party frames","队友面板")
    check("showTeam","Show teammate portraits","显示队友头像")
    opts[#opts+1]={type="dropdown",name=T("Portrait type","头像显示类型"),choices={T("Original illustrated portrait","原创角色头像"),T("Native class icon","原生职业图标"),T("Group role icon","队伍职责图标")},
        choicesValues={"art","class","role"},getFunc=function()return A.sv.portrait end,setFunc=function(v)A.sv.portrait=v;A.apply()end,default=A.defaults.portrait}
    check("showResource","Show secondary resource if exposed","显示可读取的魔力／耐力")
    check("showLevel","Show level / CP","显示等级／勇士点")
    check("shareUltimate","Opt in to sharing my ultimate via LibGroupCombatStats","通过 LibGroupCombatStats 共享自己的终极点",
        "Optional library required. This enables the library's normal group-only Ultimate broadcast after reload. Disabling this addon option cannot override other addons' sharing.",
        "需要可选库。重载界面后启用库的组内终极技能共享。关闭本选项不会影响其他插件独立启用的共享。",true)
    desc("Green: enough shared ultimate points for at least one equipped bar. Gray: confirmed still charging. Dark with ?: missing shared ultimate data or offline. Uses the library’s last reported rounded points; unchanged values do not expire while online. Requires compatible LibGroupCombatStats users (e.g. HodorReflexes) sharing data. Native health works independently. Four teammates per row, additional rows grow upward.",
        "绿色：共享数值确认至少一栏终极点充足；灰色：已确认未满；深色问号：无共享数据或离线。使用共享库报告的近似点数，在线队友的未变点数不会因时间经过变问号。需队友使用兼容 LibGroupCombatStats 的插件（如 HodorReflexes）并共享。血量独立读取原生数据。每行最多四个队友，超出往上排列。")
    LAM:RegisterOptionControls("CZMiniMapSettings",opts)
end

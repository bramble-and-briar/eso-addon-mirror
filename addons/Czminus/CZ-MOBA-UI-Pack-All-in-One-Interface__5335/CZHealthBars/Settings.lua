local A=CZHealthBars
local LAM,WM=LibAddonMenu2,WINDOW_MANAGER
local tr=A.tr
local panelId="CZHealthBarsSettings"
local preview,partyPreview
local demo={{current=24300,max=32000},{current=17200,max=24000},{current=14200,max=26000}}
function A.refreshPreview()
    if not preview then return end
    local enabled=not A.theme().native and A.sv.enabled
    preview.root:SetHidden(not enabled)
    if partyPreview then partyPreview.root:SetHidden(not enabled or not A.sv.groupEnabled) end
    if not enabled then return end
    A.layout(preview,math.min(260,A.sv.width))
    A.draw(preview,demo,"1280",GetFrameTimeMilliseconds(),5500,10000)
    if partyPreview and A.sv.groupEnabled then
        partyPreview.hasMana=A.sv.groupResources;partyPreview.hasStamina=A.sv.groupResources;partyPreview.hasLevel=true
        A.layout(partyPreview,math.min(260,A.sv.groupWidth))
        A.draw(partyPreview,demo,"1780",GetFrameTimeMilliseconds(),38007,12500)
    end
end
local function createPreview(control)
    local pane=WM:CreateControl(nil,control,CT_CONTROL)
    pane:SetDimensions(300,60);pane:SetAnchor(TOP,control,TOP,0,8)
    pane:SetMouseEnabled(false)
    preview=A.makeWidget(pane)
    local other=WM:CreateControl(nil,control,CT_CONTROL)
    other:SetDimensions(300,60);other:SetAnchor(TOP,control,TOP,0,67)
    other:SetMouseEnabled(false)
    partyPreview=A.makeWidget(other);partyPreview.group=true
    A.refreshPreview()
end
function A.initSettings()
    local title=tr("CZ Health Bars","CZ 头顶血条美化")
    A.panel=LAM:RegisterAddonPanel(panelId,{type="panel",name=title,displayName="|cA7D97B"..title.."|r",
        author="@CZminus",version=A.version,registerForRefresh=true,registerForDefaults=true})
    local options={}
    local function add(o) options[#options+1]=o end
    local function header(en,zh) add({type="header",name=tr(en,zh)}) end
    local function desc(en,zh) add({type="description",text=tr(en,zh)}) end
    local function checkbox(key,en,zh,tipEn,tipZh)
        add({type="checkbox",name=tr(en,zh),tooltip=tipEn and tr(tipEn,tipZh) or nil,default=A.defaults[key],
             getFunc=function()return A.sv[key] end,setFunc=function(v) A.sv[key]=v;A.refresh() end})
    end
    local function slider(key,en,zh,lo,hi,step)
        add({type="slider",name=tr(en,zh),min=lo,max=hi,step=step or 1,default=A.defaults[key],
             getFunc=function()return A.sv[key] end,setFunc=function(v) A.sv[key]=v;A.refresh() end})
    end
    local function dropdown(key,en,zh,choices,values,reload)
        add({type="dropdown",name=tr(en,zh),choices=choices,choicesValues=values,requiresReload=reload,default=A.defaults[key],
             getFunc=function()return A.sv[key] end,setFunc=function(v) A.sv[key]=v;if not reload then A.refresh() end end})
    end
    desc("Original MOBA-inspired overhead bars for you and grouped PvE allies. No opponent markers. Only the native group-healthbar visibility setting may be temporarily changed.",
         "原创 MOBA 风格的自身与 PvE 同队成员头顶血条，不读取敌人信息；仅临时切换原生队友头顶血条显示选项。")
    checkbox("enabled","Enable overhead bars","启用头顶属性条")
    local choices={}
    for i,id in ipairs(A.themeOrder) do local t=A.themes[id];choices[i]=tr(t.en,t.zh) end
    dropdown("theme","Style","血条风格",choices,A.themeOrder)
    dropdown("language","Language (reload UI)","语言（重载界面生效）",{tr("Automatic","自动"),"English","简体中文"},{"auto","en","zh"},true)
    header("Live settings preview","实时设置预览")
    add({type="custom",width="full",reference="CZHealthBarsPreview",minHeight=135,maxHeight=135,createFunc=createPreview,refreshFunc=A.refreshPreview})
    desc("Example CP and resources (player above, ally below). White = damage shield; gray or blue-gray = healing absorption. In-game values use native data.","演示属性与 CP：上方自己、下方队友。白色为普通护盾，灰色或蓝灰色为重创盾（治疗吸收）。实战读取原生数据。")
    header("Appearance","外观")
    slider("width","Resource bar width","属性条宽度",120,320,5)
    slider("scale","Overall scale (%)","整体缩放（%）",60,160,5)
    slider("opacity","Opacity (%)","不透明度（%）",30,100,5)
    checkbox("showCP","Show CP / level badge","显示 CP / 等级")
    checkbox("showMana","Show Magicka","显示魔力条")
    checkbox("showStamina","Show Stamina","显示耐力条")
    dropdown("staminaColor","Stamina color","耐力条颜色",{tr("Gold (MOBA style)","金黄（MOBA 风格）"),tr("Green","绿色")},{"gold","green"})
    checkbox("grid","Health segment dividers","血条黑色网格")
    dropdown("gridStep","Health per segment","每格生命值",{"1000","2000","5000","10000"},{"1000","2000","5000","10000"})
    checkbox("damageTrail","Damage loss trail","受伤时消失的尾迹")
    checkbox("showShield","White damage shield overlay","白色护盾叠层",
        "Displays reported absorption in the same row, after health. Health is proportionally compressed when combined HP and shield exceed normal maximum HP. Actual HP is unchanged.","护盾直接显示为右侧同排白色区域。生命与白盾合计超过最大生命时按真实数值比例缩放，不改变实际生命值。")
    checkbox("showTrauma","Trauma overlay","显示重创盾",
        "Healing absorption recolors the right side of actual HP. It does not add health or alter the white damage shield. Disappears as healing absorbs it.","原生治疗吸收覆盖在实际生命值右侧，治疗消耗吸收量后逐步缩短，不改变真实血量或白色护盾。")
    local traumaChoices={}
    for i,id in ipairs(A.traumaStyleOrder) do local ts=A.traumaStyles[id];traumaChoices[i]=tr(ts.en,ts.zh) end
    dropdown("traumaStyle","Trauma appearance","重创盾样式",traumaChoices,A.traumaStyleOrder)
    checkbox("showTraumaBorder","Thin red Trauma outline","重创盾细红框",
        "Adds a thin, physical-pixel-aligned red outline around Trauma only, without altering the white damage shield. Enabled by default.","只在重创盾外缘绘制细红框，按物理像素对齐，不影响白色伤害护盾；默认开启。")
    checkbox("showTraumaAmount","Show remaining Trauma amount","显示重创盾剩余数值",
        "Optional number above the health bar, including amounts beyond the visible HP. Hidden without Trauma.","可选在血条上方显示真实剩余治疗吸收量，包括超过可见生命值的部分；无重创盾时隐藏。")
    header("PvE party members","PvE 队友血条")
    checkbox("groupEnabled","Show party overhead bars","显示队友头顶血条")
    dropdown("groupNativeMode","Hide duplicate native party health bars","自动隐藏重复的原生队友蓝条",
        {tr("Automatic (while any custom party bar is visible)","自动（有美化队友血条时）"),
         tr("Only when all local allies have custom bars","仅当同场队友全部显示美化血条时"),
         tr("Off (keep native bars)","关闭（保留原生蓝条）")},{"auto","complete","off"})
    desc("Automatic temporarily hides the game's entire party health-bar category, including allies outside custom display range. Complete coverage mode retains native bars if any local ally lacks an overlay. Restores the previous native setting when overlays stop; no permanent settings save.",
        "自动模式在有美化队友血条时临时隐藏整组原生头顶蓝条，可能包含超出美化距离的队友。完整覆盖模式在同场队友未全部显示美化时保留原生蓝条。覆盖停止时恢复原设置，不永久保存改动。")
    checkbox("groupResources","Show shared Magicka and Stamina","显示队友共享魔力及耐力",
        "Requires optional LibGroupBroadcast and LibGroupResources on participating clients. Unknown or stale rows are hidden.","需要参与共享的玩家安装可选库 LibGroupBroadcast 和 LibGroupResources；无数据或过期时隐藏对应资源条。")
    slider("groupWidth","Party health bar width","队友血条宽度",100,260,5)
    slider("groupScale","Party scale (%)","队友整体缩放（%）",60,150,5)
    slider("groupHeadHeight","Party estimated head height (cm)","队友头顶估计高度（厘米）",150,400,5)
    slider("groupRange","Maximum party display distance (m)","队友最大显示距离（米）",5,35,1)
    desc("Blue segmented health uses native group data. Magic and stamina use the optional library's last-known shared percentages (hidden after 30 seconds). PvP areas and duels are excluded, including friendly party bars there.",
         "蓝色分格生命条读取原生组队数据；魔力、耐力来自可选库最近共享的百分比，30 秒无更新后隐藏。PvP 区域和决斗禁用队友覆盖。")
    header("Position & visibility","位置与显示")
    checkbox("combatOnly","Only show in combat","仅在战斗中显示")
    checkbox("hideDead","Hide while dead","死亡时隐藏")
    slider("headHeight","Estimated head height (cm)","头顶估计高度（厘米）",150,400,5)
    slider("mountExtra","Extra mounted height (cm)","骑乘额外高度（厘米）",0,250,5)
    slider("offsetX","Horizontal adjustment","头顶水平微调",-250,250,1)
    slider("offsetY","Vertical adjustment","头顶垂直微调",-250,250,1)
    checkbox("fallback","Fixed-screen fallback","无法投影时固定位置备用",
        "Off by default: hides if the estimated head cannot be projected.","默认关闭：无法投影到头顶时隐藏。")
    slider("fixedX","Fallback horizontal offset","备用水平偏移",-600,600,5)
    slider("fixedY","Fallback vertical offset","备用垂直偏移",-450,450,5)
    desc("Third-person head position is an estimate, not a skeleton attachment. Adjust the height for your character and mount. The native name text, enemy health bars, player and group frames remain untouched. AI-assisted development; no extracted Riot assets.",
         "第三人称角色头顶是坐标估计，不是骨骼挂点。可按种族和坐骑调高度。不改动原生姓名文字、敌人血条、自身原生血条或队伍框。AI 辅助开发；没有提取 Riot 素材。")
    LAM:RegisterOptionControls(panelId,options)
end
function A.openSettings() LAM:OpenToPanel(A.panel) end

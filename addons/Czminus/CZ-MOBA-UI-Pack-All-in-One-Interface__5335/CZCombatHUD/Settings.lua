local A=CZCombatHUD
local WM,LAM=WINDOW_MANAGER,LibAddonMenu2
local tr=A.tr
local preview
function A.preview()
    if not preview then return end
    local use=A.sv.enabled and A.sv.theme~="native"
    preview.root:SetHidden(not use)
    if use then
        preview.root:SetAlpha(A.sv.opacity/100)
        preview.root:SetScale(.53)
        A.draw(preview,A.read())
    end
end
function A.initSettings()
    local name=tr("CZ Combat HUD","CZ 峡谷战斗面板")
    A.panel=LAM:RegisterAddonPanel("CZCombatHUDSettings",{type="panel",name=name,displayName="|cC7B383"..name.."|r",author="@CZminus",version=A.version,registerForRefresh=true,registerForDefaults=true})
    local opts={}
    local function add(o)opts[#opts+1]=o end
    local function header(en,zh)add({type="header",name=tr(en,zh)})end
    local function desc(en,zh)add({type="description",text=tr(en,zh)})end
    local function checkbox(k,en,zh,t1,t2)
        add({type="checkbox",name=tr(en,zh),tooltip=t1 and tr(t1,t2) or nil,default=A.defaults[k],getFunc=function()return A.sv[k]end,setFunc=function(v)A.sv[k]=v;A.refresh()end})
    end
    local function slider(k,en,zh,m,M,step)
        add({type="slider",name=tr(en,zh),min=m,max=M,step=step,default=A.defaults[k],getFunc=function()return A.sv[k]end,setFunc=function(v)A.sv[k]=v;A.refresh()end})
    end
    local function dropdown(k,en,zh,choices,values,reload)
        add({type="dropdown",name=tr(en,zh),choices=choices,choicesValues=values,requiresReload=reload,default=A.defaults[k],getFunc=function()return A.sv[k]end,setFunc=function(v)A.sv[k]=v;if not reload then A.refresh()end end})
    end
    desc("Original, read-only MOBA-style keyboard HUD. All casting, quickslot and weapon swap keys remain native ESO. No Riot assets. AI-assisted development.",
        "独立原创 MOBA 风格键鼠战斗面板。施法、快捷栏、切换武器完全由 ESO 原生按键执行，不提取 Riot 素材。AI 辅助开发。")
    checkbox("enabled","Enable combat HUD","启用底部战斗面板")
    dropdown("theme","HUD theme","面板风格",{tr("Rift (MOBA inspired)","峡谷（MOBA 致敬）"),tr("ESO classic (hide panel)","ESO经典（关闭面板）")},{"rift","native"})
    dropdown("language","Language (reload UI)","语言（重载界面生效）",{tr("Automatic","自动"),"English","简体中文"},{"auto","en","zh"},true)
    header("Live preview","实时预览")
    add({type="custom",width="full",minHeight=165,maxHeight=165,createFunc=function(control)
        local p=WM:CreateControl(nil,control,CT_CONTROL)
        p:SetAnchor(TOP,control,TOP,0,70);p:SetDimensions(A.W,A.H);p:SetScale(.53);p:SetMouseEnabled(false)
        preview=A.make(p);A.preview()
    end,refreshFunc=A.preview})
    desc("Preview uses the selected portrait and your real equipped gear, slots and resources. The original illustrated portraits are character archetypes, not the player's exact likeness.",
        "预览读取所选头像、实际装备、技能栏和资源。原创肖像是职业种族角色风格图，并非玩家的实际个人肖像。")
    header("Character portrait","角色头像")
    local portraitChoices,portraitValues=A.getPortraitChoices()
    local portraitOption={type="dropdown",name=tr("Portrait style","头像显示模式"),
        reference="CZCombatHUDPortraitDropdown",choices=portraitChoices,choicesValues=portraitValues,default="auto",
        tooltip=tr("140 original portraits, native emblem, and successfully loaded numbered personal portraits. Saved separately per character.",
            "140张原创头像、原生徽记及成功加载的编号自定义头像。每个角色单独保存。"),
        getFunc=A.getPortraitMenuMode,setFunc=function(v)A.setPortraitMode(v);A.refresh()end}
    add(portraitOption)
    A.onCustomPortraitsChanged=function()
        local labels,values=A.getPortraitChoices()
        portraitOption.choices,portraitOption.choicesValues=labels,values
        local control=CZCombatHUDPortraitDropdown
        if control and control.UpdateChoices then
            control:UpdateChoices(labels,values);control:UpdateValue()
        end
    end
    desc("Optional personal portraits: use your own or authorized images only. Convert to square 256 × 256 DDS (DXT5/BC3). With ESO closed, place files named Portrait01.dds through Portrait10.dds in the folder below, launch ESO, then click Refresh. A circular mask is applied automatically. No files are uploaded or shared. New textures may require a full client restart.",
        "可选自定义头像：只使用你拥有或获授权的图片。转换为256×256的DDS（DXT5/BC3），关闭ESO后命名为Portrait01.dds至Portrait10.dds并放入以下文件夹，重新进入ESO后点击刷新。自动圆形裁切，不上传或分享。新贴图可能需要重启游戏。")
    desc("DDS ONLY: JPG, PNG, WebP and other formats are not supported. For free optional image conversion tools and instructions, see the CZ Combat HUD add-on description on ESOUI. Convert your photo outside ESO; this add-on does not open or call any external tool.",
        "仅支持DDS：不支持JPG、PNG、WebP或其他格式。如需转换图片，请前往ESOUI上CZ Combat HUD的插件简介查看免费可选图片转换工具及说明。请在游戏外完成转换，插件不会打开或调用外部工具。")
    local windowsPath=[[%USERPROFILE%\Documents\Elder Scrolls Online\live\AddOns\CZCombatHUD\CustomPortraits]]
    add({type="editbox",name=tr("Personal portrait folder path (copy)","自定义头像文件夹路径（复制）"),
        isExtraWide=true,isMultiline=true,getFunc=function()return windowsPath end,setFunc=function()end,
        tooltip=tr("Select and copy the path into Windows File Explorer. If Documents is redirected, press Win+R, enter shell:Personal, then navigate to Elder Scrolls Online/live/AddOns/CZCombatHUD/CustomPortraits. Mac: Documents/Elder Scrolls Online/live/AddOns/CZCombatHUD/CustomPortraits.",
            "选择并复制路径到 Windows 文件资源管理器。如果文档被重定向，按Win+R输入shell:Personal后进入Elder Scrolls Online/live/AddOns/CZCombatHUD/CustomPortraits。Mac路径相对于文档目录。")})
    add({type="button",name=tr("Refresh personal portraits","刷新自定义头像"),
        func=A.scanCustomPortraits,
        tooltip=tr("Shows a temporary native texture preview for up to five seconds and tests only the ten known DDS paths. No file reading or listing. If still missing after a full restart, use /czhud portraitdebug.",
            "临时显示原生贴图预览（最多5秒），仅测试10个预留DDS路径，不读取或扫描文件夹。完全重启ESO后仍无法识别，可输入 /czhud portraitdebug 查看状态。")})
    header("Layout and features","布局与功能")
    slider("scale","Panel scale (%)","面板缩放（%）",60,150,5)
    slider("opacity","Opacity (%)","透明度（%）",30,100,5)
    slider("offsetX","Horizontal offset","水平位置", -400,400,5)
    slider("offsetY","Vertical offset","垂直位置",-140,300,5)
    checkbox("showStats","Show combat stats","显示战斗属性")
    desc("In ESO cursor mode (default: period key), click 1 or 2 to view stats. Page 1: weapon/spell damage, physical/spell resistance, crit chance/damage. Page 2: physical/spell penetration, health/magicka/stamina recovery, critical resistance. Click gold to open the native inventory. No changes to combat keys.",
        "在ESO鼠标模式（默认句号键）点击头像旁1/2切换属性。第一页：物伤/法伤、物抗/法抗、暴击率/暴伤。第二页：物穿/法穿、生命/魔力/耐力恢复、暴击抗性。点击金币打开原生背包；不改变战斗按键。")
    checkbox("showGear","Show equipped items and gold","显示装备与金币")
    checkbox("showGearCooldown","Show equipment/set cooldowns","显示装备 / 套装内置 CD",
      "Actual native equipped-item cooldown where available. Internal set cooldowns require a confirmed proc-ID rule; unavailable cooldowns are not guessed.","原生可用时显示装备冷却；套装内置冷却需要已确认的触发 ID 规则，不猜测未知套装。")
    local gearLabels,gearValues={},{}
    for i,q in ipairs(A.gearChoices)do gearLabels[i]=tr(q[3],q[4]);gearValues[i]=q[1]end
    for i=1,6 do dropdown("gear"..i,"Gear slot "..i,"装备显示格 "..i,gearLabels,gearValues)end
    add({type="editbox",name=tr("Custom set cooldown rules","自定义套装 CD 规则"),isMultiline=true,isExtraWide=true,
      tooltip=tr("One rule per line: set ID, exact proc ability ID, seconds, effect/damage. Example format only: 123,456,5,effect. Use /czhud sets for real worn set IDs. Empty = native item cooldown only.","每行：套装ID, 准确触发技能ID, 冷却秒数, effect/damage。示例格式 123,456,5,effect（非真实预设）。/czhud sets 查看实际装备的套装 ID。留空仅显示原生物品CD。"),
      getFunc=function()return A.sv.setCDRules end,setFunc=function(v)A.sv.setCDRules=v;A.SetCD.reload();A.refresh()end,default=""})
    checkbox("showKeys","Show skill key labels","显示技能键位标签")
    checkbox("showUltimatePoints","Show Ultimate point numbers and meters","显示终极点数值及进度",
      "Off by default. Controls this custom HUD only; does not change ESO's native Ultimate display setting or the ready animation.",
      "默认关闭，仅控制该自定义面板的终极点数字和进度线，不修改 ESO 原生终极点设置，也不影响大招就绪特效。")
    checkbox("showUltimateLiquid","Liquid Ultimate charge animation","终极技液面充能特效",
      "Only the uncharged skill image is grayscale. Its original colors rise from the bottom with animated ripples as actual points accumulate; full charge returns to the normal ready state. Independent of numeric point display.",
      "充能不足时图标底部随真实终极点逐渐恢复彩色，液面带微小波浪；充满后恢复原图及原有就绪特效。不受终极点数字开关影响。")
    header("Custom skill key labels","自定义技能键位标签")
    desc("Leave a field empty to follow the actual ESO keybind. Enter a short label to change display only, never the binding itself.",
      "留空则自动显示 ESO 实际按键；填入简短文字或数字只改变面板显示，不修改实际按键。")
    local keyNames={{"Skill 1","技能 1"},{"Skill 2","技能 2"},{"Skill 3","技能 3"},{"Skill 4","技能 4"},{"Skill 5","技能 5"},{"Ultimate","终极技"},{"Quickslot","快捷栏"},{"Companion","盟友终极技"}}
    for i,n in ipairs(keyNames)do
        local k="key"..i
        add({type="editbox",name=tr(n[1].." label",n[2].." 标签"),
            tooltip=tr("Short text or numbers; blank = actual native keybind. Long text is clipped to fit the icon.","简短文字或数字；留空为原生按键。过长文字会自动限制在技能格宽度内。"),
            getFunc=function()return A.sv[k] or "" end,
            setFunc=function(v)A.sv[k]=A.cleanKeyLabel(v);A.refresh()end,default=""})
    end
    add({type="button",name=tr("Restore actual key labels","恢复原生键位标签"),func=function()
        for i=1,8 do A.sv["key"..i]="" end;A.refresh()
    end})
    header("Combat indicators","战斗提示")
    checkbox("showEffects","Show skill effect duration","技能格显示持续时间","Only individual cooldown or native active-effect duration; GCD is confined to the passive slot.","仅技能独立冷却或原生实际持续时间；GCD只在被动格中显示。")
    checkbox("showBuffs","Show player effects above the skills","技能栏上方显示自身增益/减益")
    checkbox("showPermanentBuffs","Include permanent effects","显示永久效果","Off by default, to keep timed effects clear.","默认关闭，优先显示有时限的战斗效果。")
    checkbox("showGCD","Show passive-style GCD monitor","显示被动位 GCD 监控","Reads actual native global cooldown on the current bar; no simulated fixed duration.","读取原生当前栏全局冷却，不伪造固定时长。")
    checkbox("showCompanion","Show companion ultimate","显示盟友终极技","Native companion ultimate and command-pet key only while available.","盟友存在且技能可读取时显示真实终极技及原生指令按键。")
    checkbox("showResourceTint","Tint skills when resources are insufficient","资源不足时变色","Light blue and a drop: insufficient Magicka. Pale yellow and a drop: insufficient Stamina.","魔力不足显示浅蓝水滴遮罩，耐力不足显示淡黄水滴遮罩。")
    checkbox("showAmounts","Show resource values","显示生命/魔力/耐力数值")
    checkbox("animateResources","Animated resource bars","资源条动态特效","Actual resources remain exact; continuously flowing light, fading loss trails and gain glints are cosmetic only.","真实资源数值与填充宽度保持精确，持续流光、受伤残影与恢复亮边仅为视觉动画。")
    checkbox("showRecovery","Show combat recovery per second","显示每秒战斗恢复","Live native combat recovery stat divided by two; not a prediction of actual gains during blocking or other mechanics.","读取实时原生战斗恢复属性并除以二，表示标准每秒恢复，不预测格挡等情况下的实际收益。")
    checkbox("showSkillRanks","Show actual skill rank pips","显示技能等级圆点","Four polished gold orbs show native I-IV ability rank, not fictional skill points. Unsupported abilities show no dots.","四个渐变金色小球仅显示真实I–IV技能等级，不伪造技能点；未知等级不显示。")
    checkbox("showShield","White damage shield","白色普通护盾")
    checkbox("showTrauma","Gray Trauma (healing absorption)","灰色重创盾（治疗吸收）")
    checkbox("showTraumaBorder","Thin red Trauma outline","重创盾细红框")
    desc("Enabling this HUD automatically hides the original action bar, resource bars and player effects in normal keyboard gameplay. Disabling it, choosing ESO classic or /czhud restore restores the original UI. The entire custom HUD is hidden while dead or reincarnating and returns when alive. Special bars, menus and gamepad use native controls. Native keybinds and target effects are unchanged.",
        "普通键鼠战斗中启用面板自动隐藏原生技能栏、资源条和自身增益栏。关闭总开关、切换经典样式或 /czhud restore 即恢复。死亡或复活过渡时隐藏整个自定义面板，恢复存活后自动显示。特殊技能栏、菜单和手柄自动使用原版，原生按键及目标效果不变。")
    LAM:RegisterOptionControls("CZCombatHUDSettings",opts)
end
function A.openSettings()LAM:OpenToPanel(A.panel)end

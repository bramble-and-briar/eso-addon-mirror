local A=CZDangerAlert
local LAM=LibAddonMenu2
local function isChinese()
    local language=GetCVar("language.2"):lower()
    return A.sv.language=="zh" or (A.sv.language=="auto" and (language:sub(1,2)=="zh" or language=="cn"))
end
local function tr(en,zh) return isChinese() and zh or en end
function A:setupSettings()
    local t=function(en,zh) return tr(en,zh) end
    local sv=self.sv
    local opts={}
    local function add(o) opts[#opts+1]=o end
    local function check(key,en,zh,ten,tzh,disabled,after)
        add({type="checkbox",name=t(en,zh),tooltip=t(ten or "",tzh or ""),
            getFunc=function() return sv[key] end,
            setFunc=function(v) sv[key]=v;if after then after() end end,
            disabled=disabled,default=A.defaults[key],width="full"})
    end
    local function slider(key,en,zh,min,max,step,after)
        add({type="slider",name=t(en,zh),min=min,max=max,step=step,
            getFunc=function() return sv[key] end,setFunc=function(v) sv[key]=v;if after then after() end end,
            default=A.defaults[key],width="full"})
    end
    local function header(en,zh) add({type="header",name=t(en,zh),width="full"}) end
    local function desc(en,zh) add({type="description",text=t(en,zh),width="full"}) end
    local function button(en,zh,fn)
        add({type="button",name=t(en,zh),func=fn,width="full"})
    end
    self.panel=LAM:RegisterAddonPanel(self.name.."Panel",{
        type="panel",name=t("CZ Danger Alert","CZ 危字提示"),
        displayName="|cFF7835"..t("CZ Danger Alert","CZ 危字提示").."|r",
        author="@CZminus",version=self.version,registerForRefresh=true,registerForDefaults=true})
    desc("An original crimson danger animation for PvE. Advance warnings rely on exposed self-target casts or optional native heavy-attack cues. No PvP or duels. Instant attacks may have no warning event.",
        "原创红色危字辉光动画，仅在 PvE 使用。预警依据游戏公开、指向自己的施法开始事件或可选原生重击提示；瞬发攻击可能没有预警事件。不支持 PvP 或决斗。")
    check("enabled","Enable addon","启用插件",nil,nil,nil,function() A:refresh() end)
    button("Preview danger animation","预览危字动画",function() A:show(true) end)
    add({type="dropdown",name=t("Language (reload UI)","语言（重新加载界面后生效）"),
        choices={t("Automatic","自动"),"English","简体中文"},choicesValues={"auto","en","zh"},
        getFunc=function() return sv.language end,setFunc=function(v) sv.language=v end,
        default="auto",width="full"})
    header("Attack filters","攻击来源与类型")
    check("outside","Show warnings outside instanced dungeons","副本外也显示危字提示",
        "When off, alerts only run where ESO reports the player in a dungeon or Infinite Archive instance. PvP and duels are always excluded.",
        "关闭后，仅在游戏识别为副本或无限档案馆实例中提示；大世界不显示。PvP 和决斗始终排除。",nil,function() A:refresh() end)
    desc("Boss tags take priority; other ranks use matching visible targets and native monster difficulty. Leave unidentified-rank and unidentified-attack switches enabled to cover events with incomplete information.",
        "首领标签优先；其他等级通过可见目标名称及游戏原生怪物难度识别。未识别等级和类型有独立开关，建议保持开启以覆盖信息不完整的事件。")
    local ranks={mob={"Normal monsters","普通小怪"},elite={"Elite monsters","精英怪物"},
        boss={"Bosses","副本／世界首领"},unknown={"Unidentified enemy rank","未识别等级敌人"}}
    local kinds={light={"Light attacks","轻击／普通攻击"},heavy={"Heavy attacks","重击"},
        skill={"Abilities","技能"},unknown={"Unidentified attack type","未识别攻击类型"}}
    for _,rank in ipairs(A.ranks) do
        local r=ranks[rank]
        local controls={}
        for _,kind in ipairs(A.kinds) do
            local k=kinds[kind];local key=rank.."_"..kind
            controls[#controls+1]={type="checkbox",name=t(k[1],k[2]),
                getFunc=function() return sv[key] end,setFunc=function(v) sv[key]=v end,default=true,width="full"}
        end
        add({type="submenu",name=t(r[1],r[2]),controls=controls})
    end
    header("Negative effects","负面效果与控制筛选")
    check("onlyDebuff","Only abilities with observed negative effects","仅提示已识别负面效果的攻击",
        "Requires evidence of a debuff or crowd control for the same ability ID. Unverified effects are not guessed.",
        "要求同一技能 ID 已有负面效果或控制的记录。不猜测未经识别的效果。",nil,function() A:reconfigure() end)
    check("onlyCC","Only observed crowd-control abilities","仅提示已识别控制效果的攻击",
        "Nested within the negative-effect filter. Includes stun, fear, knockback, roots, snares and similar effects. Actual application depends on immunity and conditions.",
        "仅在上方负面效果筛选开启时生效。涵盖眩晕、恐惧、击退、定身、减速等；实际是否中招仍取决于免疫等条件。",
        function() return not sv.onlyDebuff end)
    check("learn","Learn from confirmed PvE combat effects","从实际 PvE 战斗效果学习",
        "Stores up to 1,024 public ability IDs and effect evidence. Does not store player or NPC names. Cleared when the ESO API changes.",
        "最多记录 1024 个公开技能 ID 的实际效果，不存储玩家或怪物名称。API 版本改变时清空重新学习。",nil,function() A:reconfigure() end)
    check("impact","Optional effect on impact (not a prediction)","同时允许命中时播放（不是提前预警）",
        "Can show the first observed control when no pre-cast event or evidence is available. Off by default to keep advance warnings distinct.",
        "首次遭遇控制、没有预警事件或未知效果时，也可在真正命中时播放。默认关闭，避免把命中当成预警。",nil,function() A:reconfigure() end)
    check("nativeHeavy","Use native incoming-heavy cue in broad mode","宽松模式同时使用游戏原生重击提示",
        "Requires Active Combat Tips enabled in ESO combat settings. The native cue has no ability ID or rank and never bypasses negative-effect filters. Uses the unknown-rank heavy switch.",
        "需要 ESO 战斗设置启用主动战斗提示。原生提示不提供技能 ID 或来源等级，不绕过负面效果筛选；受未识别等级的重击开关控制。",nil,function() A:reconfigure() end)
    button("Show diagnostics (/czdanger status)","查看事件诊断（/czdanger status）",function() SLASH_COMMANDS["/czdanger"]("status") end)
    button("Reset diagnostics","清空事件诊断",function() SLASH_COMMANDS["/czdanger"]("debugreset") end)
    button("Clear learned ability IDs","清空已学习技能 ID",function() sv.learned={} end)
    desc("Default: broad pre-attack warnings inside dungeons only. If you turn on the negative-effect filter, unfamiliar effects may not warn until observed. Test the animation with Preview.",
        "默认仅在副本内宽松预警。如果开启负面效果筛选，首次遇到的未知效果可能不会预警。预览按钮可随时测试动画。")
    header("Animation","动画设置")
    slider("size","Glyph size","图标大小",100,500,10)
    slider("duration","Duration (ms)","动画持续时间（毫秒）",400,2000,10)
    slider("cooldown","Minimum interval (ms)","最短提示间隔（毫秒）",300,2000,50)
    slider("opacity","Opacity (%)","不透明度（%）",20,100,5)
    header("Position and camera","位置与镜头")
    add({type="dropdown",name=t("Display position","显示位置"),
        choices={t("Above my character (experimental)","跟随自己角色头顶（实验性）"),t("Fixed screen position","屏幕固定位置")},
        choicesValues={"head","fixed"},getFunc=function() return sv.positionMode end,
        setFunc=function(v) sv.positionMode=v;A:reposition() end,default="head",width="full"})
    desc("Head height is estimated from your character's public world position, not an exact model bone. Adjust it for your race, camera, and mount. First-person/off-screen or unavailable camera projection can use the optional fixed fallback.",
        "头顶高度由角色公开世界坐标估算，不是精确头骨坐标。可按种族、镜头和骑乘情况校准。第一人称、头顶离屏或投影不可用时可选择固定位置备用。")
    local function reposition() A:reposition() end
    slider("headHeight","Head height above character (cm)","头顶高度（厘米）",100,400,10,reposition)
    slider("mountExtra","Extra height while mounted (cm)","骑乘额外高度（厘米）",0,250,10,reposition)
    slider("headX","Overhead horizontal adjustment","头顶水平微调",-200,200,5,reposition)
    slider("headY","Overhead vertical adjustment","头顶垂直微调",-200,200,5,reposition)
    check("headFallback","Fixed fallback if head projection unavailable","无法定位头顶时备用固定位置",
        "Turn off to hide rather than show at a fixed point when projection is unavailable.",
        "关闭后，无法定位角色头顶时隐藏，不显示在固定位置。",function() return sv.positionMode~="head" end,reposition)
    slider("x","Fixed / fallback horizontal offset","固定／备用位置水平偏移",-600,600,10,reposition)
    slider("y","Fixed / fallback vertical offset","固定／备用位置垂直偏移",-450,450,10,reposition)
    button("Preview updated settings","预览当前设置",function() A:show(true) end)
    desc("AI-assisted code and artwork. Independently drawn vector glyph and effects inspired by Sekiro's danger-warning presentation. No extracted game assets. Commands: /czdanger, /czdanger preview, /czdanger status.",
        "AI 辅助代码与美术制作。危字视觉灵感来自《只狼》，独立绘制矢量轮廓及特效，不包含提取的游戏资源。指令：/czdanger、/czdanger preview、/czdanger status。")
    LAM:RegisterOptionControls(self.name.."Panel",opts)
end

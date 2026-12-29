local A=CZDeathScreen
local LAM=LibAddonMenu2

function A:setupSettings()
    local sv=self.sv
    local function t(en,zh) return self:tr(en,zh) end
    local options={}
    local function add(o) options[#options+1]=o end
    local function check(key,en,zh,ten,tzh,after)
        add({type="checkbox",name=t(en,zh),tooltip=t(ten,tzh),width="full",
            getFunc=function() return sv[key] end,
            setFunc=function(v) sv[key]=v;if after then after() end;self:refreshVisual() end,
            default=A.defaults[key]})
    end
    local function slider(key,en,zh,min,max,step,after)
        add({type="slider",name=t(en,zh),min=min,max=max,step=step,width="full",
            getFunc=function() return sv[key] end,
            setFunc=function(v) sv[key]=v;if after then after() end;self:refreshVisual() end,
            default=A.defaults[key]})
    end
    local function desc(en,zh) add({type="description",text=t(en,zh),width="full"}) end
    local function button(en,zh,fn) add({type="button",name=t(en,zh),func=fn,width="full"}) end
    self.panel=LAM:RegisterAddonPanel(self.name.."Panel",{
        type="panel",name=t("CZ Death Screen","CZ 死亡动画"),
        displayName="|cDA5551"..t("CZ Death Screen","CZ 死亡动画").."|r",
        author="@CZminus",version=self.version,registerForRefresh=true,registerForDefaults=true})
    desc("A cinematic, original 2D UI death overlay inspired by GTA V. Only triggers on your own confirmed death and stays visible until resurrection. No true grayscale, game slow-motion, camera control, or extracted assets.",
        "受 GTA V 启发的原创电影式死亡 UI，仅在自己的角色确认死亡时触发，持续显示至复活。不修改真实黑白渲染、游戏速度或镜头，不包含提取素材。")
    check("enabled","Enable death animation","启用死亡动画","Play after your own death.","自己的角色死亡后播放。",function() self:setEnabled(sv.enabled) end)
    button("Preview animation","预览死亡动画",function() self:show(true) end)
    button("Hide preview","结束预览",function() if self.mode=="preview" then self:previewFinished() end end)
    add({type="dropdown",name=t("Language (reload UI)","语言（重新加载界面后生效）"),
        choices={t("Automatic","自动"),"English","简体中文"},choicesValues={"auto","en","zh"},
        getFunc=function() return sv.language end,setFunc=function(v) sv.language=v end,
        default="auto",width="full"})
    add({type="header",name=t("Death animation style","死亡动画风格"),width="full"})
    local styleNames,styleIds={},{}
    for _,style in ipairs(A.styleOrder) do
        styleNames[#styleNames+1]=t(style.en,style.zh)
        styleIds[#styleIds+1]=style.id
    end
    add({type="dropdown",name=t("Select death animation","选择死亡动画风格"),
        tooltip=t("Choose one of six independently designed styles. GTA V-inspired is the default.","六种独立动画风格可自由切换，默认 GTA5 风格。"),
        choices=styleNames,choicesValues=styleIds,
        getFunc=function() return A:getStyle(sv.styleId).id end,
        setFunc=function(v) self:setStyle(v) end,
        default=A.defaults.styleId,width="full"})
    add({type="header",name=t("Where to play","场景筛选"),width="full"})
    add({type="checkbox",name=t("Allow in dungeons, trials and arenas","允许在副本、试炼和竞技场播放"),
        tooltip=t("Off by default, including solo/group arenas and Infinite Archive. Applies to real deaths and automatic sound only.","默认关闭，包括单人/多人竞技场和无限档案馆；实际死亡动画及自动音效都会被禁用。"),
        getFunc=function() return sv.allowInstances end,
        setFunc=function(v) sv.allowInstances=v;self:refreshScene() end,
        default=false,width="full"})
    add({type="checkbox",name=t("Allow in PvP and duels","允许在 PvP 和决斗中播放"),
        tooltip=t("Off by default: battlegrounds, Cyrodiil, Imperial City and duels. PvP preference takes priority over instance preference.","默认关闭：战场、赛洛迪尔、帝都及决斗。PvP 开关优先于副本开关。"),
        getFunc=function() return sv.allowPvP end,
        setFunc=function(v) sv.allowPvP=v;self:refreshScene() end,
        default=false,width="full"})
    add({type="header",name=t("Death sound","死亡音效"),width="full"})
    add({type="checkbox",name=t("Play a native sound when I die","死亡时播放原生音效"),
        tooltip=t("Optional local ESO UI cue on your own confirmed death. Off by default.","本人角色确认死亡时额外播放一段 ESO 原生界面音效，默认关闭。"),
        getFunc=function() return sv.deathSoundEnabled end,
        setFunc=function(v) sv.deathSoundEnabled=v end,
        default=false,width="full"})
    local names,keys={},{}
    for _,choice in ipairs(A.soundChoices) do
        names[#names+1]=t(choice.en,choice.zh)
        keys[#keys+1]=choice.key
    end
    add({type="dropdown",name=t("Death sound effect","死亡音效选择"),
        tooltip=t("Native cue names describe their original ESO use; preview to choose your favorite.","名称对应 ESO 原生用途，建议试听后选择喜欢的音效。"),
        choices=names,choicesValues=keys,
        getFunc=function() return A:getSoundChoice(sv.deathSoundId).key end,
        setFunc=function(v) sv.deathSoundId=A:getSoundChoice(v).key end,
        disabled=function() return not sv.deathSoundEnabled end,
        default=A.defaults.deathSoundId,width="full"})
    add({type="button",name=t("Preview selected sound","试听当前音效"),
        func=function() self:playSelectedSound(true) end,
        disabled=function() return not sv.deathSoundEnabled end,width="full"})
    desc("Uses ESO's own UI sound volume. The visual preview stays silent; a selected sound plays once per death, not during resurrection or reload.",
        "使用 ESO 原生界面音效音量。视觉预览保持静音；实机每次死亡仅播放一次，不会在复活或重新加载时重复触发。")
    add({type="header",name=t("Visual effects","视觉特效"),width="full"})
    slider("introDuration","Entrance duration (ms)","入场动画时长（毫秒）",250,1000,25)
    slider("duration","Preview duration (ms)","预览持续时间（毫秒）",1400,5000,100)
    slider("opacity","Overall opacity (%)","整体不透明度（%）",20,100,5)
    slider("shade","Gray overlay intensity (%)","灰色遮罩强度（%）",0,95,1)
    slider("vignette","Dark vignette intensity (%)","黑色暗角强度（%）",0,100,5)
    slider("banner","Banner opacity (%)","灰色横幅不透明度（%）",0,100,5)
    slider("textSize","WASTED text size (%)","WASTED 文字大小（%）",60,160,5)
    check("grain","Subtle film grain","轻微胶片颗粒","Adds an optional neutral static texture. Off by default.","添加可选的轻微中性颗粒纹理，默认关闭。")
    check("flash","Brief soft flash","短暂柔和闪光","One low-opacity flash; turn off if sensitive to light.","单次低透明度闪光；对光线敏感时可关闭。")
    desc("The gray overlay reduces apparent color but is not a real black-and-white filter. The real death screen holds until the native resurrection event. All themes use an adjustable entrance duration; more complex themes may take longer. The original revive here, wayshrine and death recap controls keep their native keybinds and availability above the overlay. Preview ends automatically.",
        "灰色遮罩仅用于模拟褪色氛围，并非真正的黑白滤镜。实际死亡画面保持至游戏确认复活；复杂风格的入场动画会相应延长；底部原生原地复活、路点神龛及切换回顾按游戏实际可用状态保留在覆盖层上方，不拦截或模拟操作。预览会自动结束。")
    button("Preview current settings","预览当前设置",function() self:show(true) end)
    desc("Commands: /czdeath, /czdeath preview, /czdeath sound, /czdeath hide, /czdeath toggle, /czdeath status.",
        "指令：/czdeath、/czdeath preview、/czdeath sound、/czdeath hide、/czdeath toggle、/czdeath status。")
    LAM:RegisterOptionControls(self.name.."Panel",options)
end

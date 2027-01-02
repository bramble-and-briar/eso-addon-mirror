-- In-game addon settings. Visual options apply immediately; language applies on reload.
local A=CZMapStyles
local LAM=LibAddonMenu2
local tr=A.tr
local function off() return not A.saved.fx end
local function cloudOff() return off() or not A.saved.clouds end
local function check(key,en,zh,tipEn,tipZh,disabled)
    return {type="checkbox",name=tr(en,zh),tooltip=tr(tipEn,tipZh),
        getFunc=function() return A.saved[key] end,
        setFunc=function(v) A.setEffect(key,v) end,default=true,disabled=disabled}
end
function A.initSettings()
    A.settingsPanel=LAM:RegisterAddonPanel("CZMapStylesSettings",{
        type="panel",name=tr("CZ Ultra-Realistic Map Overhaul","CZ 超级写实地图美化"),displayName=tr("CZ Ultra-Realistic Map Overhaul","CZ 超级写实地图美化"),
        author="@CZminus",version=A.version,registerForRefresh=true,registerForDefaults=true})
    LAM:RegisterOptionControls("CZMapStylesSettings",{
        {type="description",text=tr("Decorative satellite map overlays. All effects are fictional and do not change gameplay, map pins or travel. Switch map styles on the world map itself.",
            "卫星风格地图装饰。所有特效均为虚构视觉表现，不改变游戏行为、传送点或标记；地图样式可在地图左侧即时切换。")},
        {type="dropdown",name=tr("Language (requires UI reload)","语言（重载界面后生效）"),
            tooltip=tr("Auto follows the game language. Select English or Simplified Chinese to override it.",
                "自动跟随游戏语言，也可以手动选择英文或简体中文。"),
            choices={tr("Auto","自动"),"English","简体中文"},choicesValues={"auto","en","zh"},
            getFunc=function() return A.saved.language end,setFunc=function(v) A.saved.language=v end,
            default="auto",requiresReload=true},
        {type="header",name=tr("Satellite terrain","卫星大陆贴图")},
        {type="dropdown",name=tr("Tamriel terrain style","泰姆瑞尔大陆样式"),
            tooltip=tr("Changes the artistic terrain on both satellite map layers together. Original retains the previous texture; the two 4K options use separately restored terrain artwork. The native Classic style, map markers, outlines and animations are unchanged.",
                "同步切换两层卫星地图的泰姆瑞尔大陆贴图。原版保留旧贴图；两款高清图使用独立重绘的4K地形。经典地图、标记、轮廓与动态特效保持不变。"),
            choices={tr("Original (previous satellite)","原版卫星贴图"),tr("4K HD - Dense forests","4K 高清 · 茂密森林"),tr("4K HD - Regional vegetation","4K 高清 · 分区植被")},
            choicesValues={"original","dense","regional"},
            getFunc=function() return A.saved.tamrielTexture end,setFunc=A.setTamrielTexture,default="dense"},
        {type="header",name=tr("Dynamic effects","动态特效")},
        check("fx","Enable dynamic map effects","开启地图动态特效","Master switch. Individual choices are retained when disabled.","总开关。关闭时暂时停用全部动画，保留各分项设置。"),
        check("clouds","Enable clouds","开启动态云层","Master cloud switch for both map layers.","控制两层地图的云层特效。",off),
        {type="slider",name=tr("Cloud opacity (%)","云层不透明度（%）"),tooltip=tr("Lower for clearer terrain. Both layers use this value.","越低越透明，两层地图共用此值。"),min=10,max=80,step=1,default=38,
            getFunc=function() return A.saved.cloudOpacity end,setFunc=function(v) A.setEffect("cloudOpacity",v) end,disabled=cloudOff},
        check("tamrielClouds","Tamriel clouds","泰姆瑞尔云层","Slow east-southeast winds over Tamriel.","大陆卫星地图的东南向云层。",cloudOff),
        check("aurbisClouds","Aurbis globe clouds","奥比斯星球云层","Moving clouds projected onto Nirn.","星球表面的动态云层。",cloudOff),
        {type="header",name=tr("Tamriel satellite","泰姆瑞尔卫星地图")},
        check("ocean","Ocean currents","海面动态特效","Decorative flowing ocean and sunlight.","海流和海面光泽。",off),
        check("dragon","Elsweyr dragon flight","艾斯维尔巨龙飞行","Original decorative bronze dragon flying over Northern and Southern Elsweyr on the Tamriel satellite map. Not a boss tracker.","仅在第二层泰姆瑞尔卫星地图显示原创铜龙盘旋飞越南北艾斯维尔，不是世界首领追踪器。",off),
        {type="dropdown",name=tr("Dragon wingbeat style","巨龙振翅样式"),
            tooltip=tr("Measured: restrained heavy wingbeats. Classic: the original 1.3.6 bronze animation. Both use smooth patrol routes.","稳重：缓慢有力且不过度收翼。经典：恢复1.3.6铜龙动作。两者使用相同平缓巡游路线。"),
            choices={tr("Measured wingbeats","稳重飞行"),tr("Classic bronze","经典动作（1.3.6）")},choicesValues={"calm","legacy"},
            getFunc=function() return A.saved.dragonMotion or "legacy" end,setFunc=function(v) A.saved.dragonMotion=v end,
            default="legacy",disabled=function() return off() or not A.saved.dragon end},
        check("volcano","Volcano smoke and glow","火山烟雾及岩浆辉光","Continuous downwind ash and lava illumination.","火山灰连续顺风移动和岩浆辉光。",off),
        check("lighting","Original subtle lighting","原版轻微光照","Legacy subtle lighting cycle, used only with Original light.","原版轻微光照动画，仅选择原版光线时启用。",off),
        {type="header",name=tr("Solar lighting","昼夜光照")},
        {type="description",text=tr("Enable day/night on the world map to follow the local clock, or turn off synchronization to choose a manual phase. The default disabled mode keeps the original map.","地图左侧开启昼夜循环后默认跟随当地时钟，也可关闭同步手动选择时段。默认关闭，保留原版地图。")},
        {type="checkbox",name=tr("Enable day/night cycle","开启昼夜循环"),tooltip=tr("Off preserves the original map. Enabling starts local-clock synchronization.","关闭保留原版光线，开启自动跟随现实时间。"),
            getFunc=function() return A.saved.daynightEnabled end,setFunc=A.daynight.setEnabled,default=false},
        check("smoothSolar","Smooth sun movement","平滑太阳移动","Animate manual time choices and switching between original and timed lighting. Local-clock updates continue even if disabled.","手动切换时段及原版光线时播放平滑动画。关闭后直接切换，现实时间同步仍正常更新。"),
        check("cityLights","Night city lights","开启夜间城市灯光","Show the geography-aligned settlement lights on both satellite maps. Turning this off does not change daylight, magma or the clock.","两层卫星地图显示按地理分布布置的聚落夜灯。关闭不影响光照、岩浆或时间。"),
        {type="header",name=tr("Aurbis satellite","奥比斯卫星地图")},
        {type="dropdown",name=tr("Space background","宇宙背景"),
            tooltip=tr("Switch between the original dark space and a slightly brighter blue-gray starfield. Applies immediately, without changing the globe, constellations or motion.","原版深色太空与稍微提亮的蓝灰色星空可即时切换，不改变星球、星座或动画。"),
            choices={tr("Original","原版背景"),tr("Softly brightened","柔和提亮背景")},choicesValues={"original","bright"},
            getFunc=function() return A.saved.aurbisBackground end,setFunc=A.setAurbisBackground,default="original"},
        check("stars","Starfield drift","星空动态移动","Slow curved sky drift, not rotation around the globe.","星空沿缓慢弧线移动，不围绕星球打转。",off),
        check("meteors","Meteors","流星特效","Occasional meteors crossing the sky.","偶尔飞过地图的流星。",off),
        {type="description",text=tr("AI-assisted development. Original artwork. /czmap status displays motion counters for troubleshooting.",
            "AI 辅助开发，原创美术。/czmap status 可查看动画计数用于故障排查。")}
    })
end
function A.openSettings() LAM:OpenToPanel(A.settingsPanel) end

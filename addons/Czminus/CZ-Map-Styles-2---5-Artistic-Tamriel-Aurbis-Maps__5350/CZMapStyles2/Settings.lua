local A=CZMapStyles2
local LAM=LibAddonMenu2
local tr=A.tr
local function off() return not A.saved.fx end
local function cloudOff() return off() or not A.saved.clouds or not A.saved.inkClouds end
local function styleOption(kind)
    local names,values={},{}
    for i,entry in ipairs(A.styleOptions(kind)) do names[i]=tr(entry.en,entry.zh);values[i]=entry.id end
    return {type="dropdown",name=kind=="aurbis" and tr("Aurbis map style","奥比斯地图样式") or tr("Tamriel map style","泰姆瑞尔地图样式"),
        choices=names,choicesValues=values,getFunc=function()return A.getStyle(kind)end,
        setFunc=function(v) A.selectStyle(v,kind) end,default="palette",disabled=function() return A.incompatible end}
end
local function check(key,en,zh,tipEn,tipZh,disabled)
    return {type="checkbox",name=tr(en,zh),tooltip=tr(tipEn,tipZh),
        getFunc=function()return A.saved[key]end,
        setFunc=function(v)A.saved[key]=v;A.refresh()end,default=true,disabled=disabled}
end
function A.initSettings()
    local name=A.name.."Settings"
    A.settingsPanel=LAM:RegisterAddonPanel(name,{
        type="panel",name=tr("CZ Map Styles 2","CZ 地图样式 2"),displayName=tr("CZ Map Styles 2","CZ 地图样式 2"),
        author="@CZminus",version=A.version,registerForRefresh=true,registerForDefaults=true})
    local mode
    if A.incompatible then
        mode=tr("The installed CZMapStyles is missing a required integration interface. Update it or disable it to use standalone custom styles. No map changes are made in this mode.",
            "检测到 CZMapStyles 缺少兼容所需接口。请更新写实地图或停用它以独立使用艺术地图。当前不修改地图。")
    elseif A.legacy then
        mode=tr("Connected to CZMapStyles. One world-map menu switches Classic, Satellite, Ink Wash, Nautical Chart, Pixel Map, Palette Knife and Stained Glass. Both custom map layers switch together. Satellite settings and assets remain in the original addon.",
            "已连接 CZMapStyles。大地图共用一个菜单，随时切换经典、卫星、水墨、航海、像素、刮刀油画与教堂彩玻璃。两层自定义地图联动，原插件的卫星贴图和设置保留。")
    else
        mode=tr("Standalone mode. Classic, Ink Wash, Nautical Chart, Pixel Map, Palette Knife and Stained Glass are available on both map layers; no other CZ map addon is required.",
            "独立模式。两层地图均可切换经典、水墨、航海、像素、刮刀油画与教堂彩玻璃，无需安装原地图插件。")
    end
    local controls={
        {type="description",text=mode},
        {type="dropdown",name=tr("Language (requires UI reload)","语言（重载界面后生效）"),
            choices={tr("Auto","自动"),"English","简体中文"},choicesValues={"auto","en","zh"},
            getFunc=function()return A.saved.language end,setFunc=function(v)A.saved.language=v end,default="auto",requiresReload=true},
        {type="header",name=tr("Map styles","地图样式")},
        styleOption("tamriel"),styleOption("aurbis"),
    }
    if A.legacy then
        for _,kind in ipairs({"tamriel","aurbis"}) do
            local k=kind
            local values,names=A.variantChoices(k)
            controls[#controls+1]={type="dropdown",name=k=="aurbis" and tr("Space Background","宇宙背景") or tr("Continent","大陆"),
                choices=names,choicesValues=values,getFunc=function()return A.variantValue(k)end,
                setFunc=function(v)A.setVariant(k,v)end,default=k=="aurbis" and "original" or "dense",
                disabled=function()return A.getStyle(k)~="satellite" and A.getStyle(k)~="celestial" end}
        end
        controls[#controls+1]={type="button",name=tr("Open satellite settings","打开原卫星地图设置"),func=function()A.legacy.openSettings()end}
    end
    controls[#controls+1]={type="header",name=tr("Custom map highlights","自定义地图高亮")}
    controls[#controls+1]=check("hover","Custom map hover highlights","自定义地图悬停高亮","All five custom styles use their own painted region masks, shared with map clicks.","五个自定义风格的两层地图均使用各自区域轮廓，并与实际点击同步。")
    controls[#controls+1]={type="header",name=tr("Ink Wash effects","水墨地图特效")}
    controls[#controls+1]=check("fx","Enable dynamic ink effects","开启水墨动态特效","Master switch for ink only.","仅控制水墨模式动态效果。")
    controls[#controls+1]=check("clouds","Enable ink cloud layer","开启水墨云层","Keep gentle drifting mist over both maps.","两层地图均可显示淡墨流云。",off)
    controls[#controls+1]=check("inkClouds","Ink drifting clouds","水墨流云","Clouds follow the artwork during zoom and dragging.","流云跟随地图贴图缩放、拖动。",function()return off() or not A.saved.clouds end)
    controls[#controls+1]={type="slider",name=tr("Ink cloud opacity (%)","水墨云层不透明度（%）"),min=10,max=80,step=1,default=38,disabled=cloudOff,
        getFunc=function()return A.saved.cloudOpacity end,setFunc=function(v)A.saved.cloudOpacity=v;A.refresh()end}
    controls[#controls+1]={type="header",name=tr("Pixel Map effects","像素地图特效")}
    controls[#controls+1]=check("pixelFx","Enable pixel map effects","开启像素动态特效","The animation runs only when a pixel map is open.","仅打开像素地图时运行动画。")
    controls[#controls+1]=check("pixelOcean","Moving water texture","像素海洋动态水纹","Slowly moving horizontal wave dashes, masked below the land.","断续的横向海纹缓慢流动，仅覆盖海洋。",function()return not A.saved.pixelFx end)
    controls[#controls+1]=check("pixelLandFx","Animated map landmarks","地标动态特效","Pixel lava, waterfalls, Apocrypha portal and Coldharbour water.","像素岩浆、瀑布、异典传送门和冷港水流。",function()return not A.saved.pixelFx end)
    controls[#controls+1]={type="description",text=tr("AI-assisted development. Original custom map artwork; no official map texture or navigation edits. /czmap2 status shows compatibility state.",
        "AI 辅助开发，原创地图美术；不修改官方地图文件与导航。/czmap2 status 查看兼容状态。")}
    LAM:RegisterOptionControls(name,controls)
end
function A.openSettings()LAM:OpenToPanel(A.settingsPanel)end

local A=CZHareAlerts
function A.initSettings(defaults)
    local LAM=LibAddonMenu2
    local t=A.tr
    local function set(k,v)
        A.sv[k]=v
        if k=="justiceEnabled" and not v then A.Justice.previewStart=nil end
        A.Justice.refresh()
    end
    LAM:RegisterAddonPanel(A.name,{
        type="panel",name=t("CZ Hare Alerts","CZ 兔子警戒提示"),displayName="CZ Hare Alerts",
        author="@CZminus",version=A.version,registerForRefresh=true,registerForDefaults=true,
    })
    LAM:RegisterOptionControls(A.name,{
        {type="description",text=t("Original hare artwork displays actual ESO trespassing, near detection, detection, bounty increases, arrest or kill-on-sight state and related combat. No hidden NPC AI is inferred.","原创兔子图标对应 ESO 实际擅闯、即将被发现、被发现、赏金增加、逮捕／格杀勿论与相关战斗状态。不推测守卫隐藏行为。")},
        {type="checkbox",name=t("Enable hare indicators","启用兔子警戒提示"),getFunc=function()return A.sv.justiceEnabled end,setFunc=function(v)set("justiceEnabled",v)end,default=defaults.justiceEnabled},
        {type="checkbox",name=t("Also show ordinary combat","普通战斗也显示双兔交剑"),tooltip=t("Off: red crossed swords are limited to combat with a concurrent justice context. On: also display during ordinary PvE combat.","关闭时，红色交剑只在与犯罪状态同时发生的战斗中显示；开启时，普通 PvE 战斗也显示。"),getFunc=function()return A.sv.justiceAllCombat end,setFunc=function(v)set("justiceAllCombat",v)end,default=defaults.justiceAllCombat},
        {type="checkbox",name=t("Show status text","显示警戒状态文字"),getFunc=function()return A.sv.justiceText end,setFunc=function(v)set("justiceText",v)end,default=defaults.justiceText},
        {type="slider",name=t("Hare icon scale (%)","兔子图标尺寸（%）"),min=60,max=160,step=5,getFunc=function()return A.sv.justiceScale end,setFunc=function(v)set("justiceScale",v)end,default=defaults.justiceScale},
        {type="slider",name=t("Hare top margin","兔子图标顶部距离"),min=0,max=600,step=2,getFunc=function()return A.sv.justiceTop end,setFunc=function(v)set("justiceTop",v)end,default=defaults.justiceTop},
        {type="dropdown",name=t("Language","语言"),choices={"Auto","English","简体中文"},choicesValues={"auto","en","zh"},getFunc=function()return A.sv.language end,setFunc=function(v)set("language",v)end,default=defaults.language,requiresReload=true},
        {type="dropdown",name=t("Animation cadence","动画节奏"),tooltip=t("Original: 12 illustrated poses per second, following the reference timing. Smooth: continuous red effects at approximately 60 FPS; the other hand-drawn poses retain their cadence. The horn indicator is static in either mode.","原版节奏：每秒12个独立绘制的关键姿态。流畅模式：红光效果约60帧/秒；其余逐帧原画保持原版节奏。两种模式下吹号角均为静态图。"),choices={t("Original cadence (default)","原版节奏（默认）"),t("Smooth effects (60 FPS)","60 FPS 特效流畅模式")},choicesValues={"original","smooth"},getFunc=function()return A.sv.animationCadence end,setFunc=function(v)set("animationCadence",v);A.Justice.preview()end,default=defaults.animationCadence},
        {type="button",name=t("Preview all six hare icons","预览六种兔子效果"),func=function()A.Justice.preview()end},
    })
end

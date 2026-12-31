local A=CZCompanionRapport
function A.initSettings(defaults)
    local LAM=LibAddonMenu2
    local t=A.tr
    local function set(k,v)A.sv[k]=v;A.clear();if k=="enabled" then A.seedRapport() end end
    LAM:RegisterAddonPanel(A.name,{
        type="panel",name=t("CZ Companion Rapport","CZ 同伴好感度"),displayName="CZ Companion Rapport",
        author="@CZminus",version=A.version,registerForRefresh=true,registerForDefaults=true,
    })
    LAM:RegisterOptionControls(A.name,{
        {type="description",text=t("Medieval-inspired corner notifications for actual companion rapport changes. No gameplay or companion data is modified.","中世纪风格的右上角提示，显示实际同伴好感增减。不修改任何好感度或游戏逻辑。")},
        {type="checkbox",name=t("Enable notifications","启用提示"),getFunc=function()return A.sv.enabled end,setFunc=function(v)set("enabled",v)end,default=defaults.enabled},
        {type="checkbox",name=t("Replace native rapport message","替换原生好感提示"),tooltip=t("Only the original rapport notification is hidden when the custom notification is accepted. Other loot notifications are unchanged.","仅在自定义提示成功接收时隐藏原版好感度提示，其他拾取消息不受影响。"),getFunc=function()return A.sv.replaceNative end,setFunc=function(v)set("replaceNative",v)end,default=defaults.replaceNative},
        {type="dropdown",name=t("Notification wording","提示文字样式"),tooltip=t("Changes only the displayed words, not the actual companion rapport event.","仅切换文字样式，实际触发仍是同伴好感度变化。"),choices={t("Rapport gained / lost","获得好感／失去好感"),t("Reputation gained / lost","获得声望／失去声望")},choicesValues={"rapport","reputation"},getFunc=function()return A.sv.wording end,setFunc=function(v)set("wording",v);A.preview() end,default=defaults.wording},
        {type="dropdown",name=t("Font weight","字体粗细"),tooltip=t("Thin uses the original regular outlines with the new antialiasing. Bold retains the 1.0.6 font weight.","细体采用接近原版的未加粗笔画，并保留抗锯齿；粗体保留 1.0.6 的较粗效果。"),choices={t("Thin (original style)","细体（原版风格）"),t("Bold (1.0.6 style)","粗体（上一版样式）")},choicesValues={"thin","bold"},getFunc=function()return A.sv.fontWeight end,setFunc=function(v)set("fontWeight",v);A.preview()end,default=defaults.fontWeight},
        {type="checkbox",name=t("Show exact rapport change","显示具体好感度数值"),getFunc=function()return A.sv.showAmount end,setFunc=function(v)set("showAmount",v)end,default=defaults.showAmount},
        {type="slider",name=t("Notification scale (%)","提示尺寸（%）"),min=60,max=160,step=5,getFunc=function()return A.sv.scale end,setFunc=function(v)set("scale",v)end,default=defaults.scale},
        {type="slider",name=t("Right margin","右侧距离"),min=0,max=600,step=2,getFunc=function()return A.sv.right end,setFunc=function(v)set("right",v)end,default=defaults.right},
        {type="slider",name=t("Top margin","顶部距离"),min=0,max=600,step=2,getFunc=function()return A.sv.top end,setFunc=function(v)set("top",v)end,default=defaults.top},
        {type="slider",name=t("Display duration (seconds)","显示时间（秒）"),min=1.5,max=8,step=.1,getFunc=function()return A.sv.duration end,setFunc=function(v)set("duration",v)end,default=defaults.duration},
        {type="dropdown",name=t("Language","语言"),choices={"Auto","English","简体中文"},choicesValues={"auto","en","zh"},getFunc=function()return A.sv.language end,setFunc=function(v)set("language",v)end,default=defaults.language,requiresReload=true},
        {type="button",name=t("Preview rapport gained","预览获得好感"),func=function()A.preview("gain")end},
        {type="button",name=t("Preview rapport lost","预览失去好感"),func=function()A.preview("loss")end},
        {type="button",name=t("Preview both","同时预览两种效果"),func=function()A.preview()end},
    })
end

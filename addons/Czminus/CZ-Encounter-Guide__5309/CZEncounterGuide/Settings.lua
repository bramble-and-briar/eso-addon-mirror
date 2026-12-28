local A=CZEncounterGuide
function A:BuildSettings()
    local LAM=LibAddonMenu2
    if not LAM then return end
    self.panel=LAM:RegisterAddonPanel("CZEncounterGuideSettings",{
        type="panel",name=self:L("title"),displayName="|cE5C78B"..self:L("title").."|r",
        author="@CZminus",version=self.version,registerForRefresh=true,registerForDefaults=true,
    })
    local opts={}
    local s,def=self.sv,self.defaults
    local function add(v) opts[#opts+1]=v end
    local function info(k) add({type="description",text=self:L(k)}) end
    local function header(k) add({type="header",name=self:L(k)}) end
    local function bool(key,k,refresh)
        add({type="checkbox",name=self:L(k),getFunc=function()return s[key]end,setFunc=function(v)
            s[key]=v
            if refresh then A:RefreshAppearance() else
                A:HideCard();A.lastStamp=nil;A:Scan()
            end
        end,default=def[key]})
    end
    local function slider(key,k,lo,hi,step,mult)
        mult=mult or 1
        add({type="slider",name=self:L(k),min=lo,max=hi,step=step,
            getFunc=function()return math.floor(s[key]*mult+.5)end,
            setFunc=function(v)s[key]=v/mult;A:RefreshAppearance()end,default=def[key]*mult})
    end
    local function color(key,k)
        add({type="colorpicker",name=self:L(k),getFunc=function()return s[key][1],s[key][2],s[key][3],1 end,
            setFunc=function(r,g,b)s[key]={r,g,b};A:RefreshAppearance()end,
            default={r=def[key][1],g=def[key][2],b=def[key][3],a=1}})
    end
    local function btn(k,f,width) add({type="button",name=self:L(k),func=f,width=width or "full"}) end
    info("donation")
    add({type="dropdown",name=self:L("lang"),choices={self:L("autoLang"),"English","简体中文"},choicesValues={"auto","en","zh"},
        getFunc=function()return s.language end,setFunc=function(v)s.language=v end,default="auto",requiresReload=true,tooltip=self:L("reload")})
    slider("bookOpacity","bookAlpha",35,100,1,100)
    bool("art","pictures",true)
    bool("diagrams","diagrams",true)
    header("auto")
    bool("enabled","auto")
    info("guideOnly")
    header("autosub")
    bool("dungeon","autoD");bool("trial","autoT");bool("arena","autoA")
    bool("nonHM","autoN");bool("hm","autoH");bool("unknown","autoU")
    info("hmLearnHint")
    header("preview")
    bool("background","bg",true)
    slider("opacity","alpha",10,100,5,100)
    slider("fontSize","font",14,32,1)
    slider("width","width",300,850,25)
    slider("duration","seconds",0,90,5)
    color("textColor","textColor");color("skillColor","skillColor");color("hmColor","hColor")
    btn("drag",function() A:BeginDrag() end)
    btn("centerX",function()A:Center("x")end,"half")
    btn("centerY",function()A:Center("y")end,"half")
    btn("lock",function()A:EndDrag()end)
    btn("dismiss",function()A:EndDrag()end)
    info("ttcNote")
    info("help")
    btn("diag",function()A:Diagnostic()end)
    LAM:RegisterOptionControls("CZEncounterGuideSettings",opts)
end

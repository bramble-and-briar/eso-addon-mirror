local A = CZNPCSubtitles
local L = A.L
-- Optional settings library: use the supported global and verify its manifest
-- version at runtime (OptionalDependsOn does not support version operators).
local function getLAM()
    local lam=LibAddonMenu2
    if not lam then return nil end
    local manager=GetAddOnManager()
    for index=1,manager:GetNumAddOns() do
        if manager:GetAddOnInfo(index)=="LibAddonMenu-2.0" then
            local version=manager:GetAddOnVersion(index)
            if version>=43 then return lam end
            return nil
        end
    end
end
local MODE_VALUES={"smart","reticle","screen"}

function A:RegisterSettings()
    local lam=getLAM()
    if not lam then return end
    local panel=lam:RegisterAddonPanel("CZNPCSubtitlesPanel",{
        type="panel",name=self.title,displayName="|cC9E9FF"..self.title.."|r",
        author = "@CZminus",version=self.version,registerForRefresh=true,registerForDefaults=true,
    })
    self.panel=panel
    self.lam=lam
    local s,defaults=self.saved,self.defaults
    local options={}
    local function add(t) options[#options+1]=t end
    local function header(name) add({type="header",name=name}) end
    local function info(text) add({type="description",text=text}) end
    local function checkbox(key,label,tooltip,changed)
        add({type="checkbox",name=label,tooltip=tooltip,
            getFunc=function() return s[key] end,
            setFunc=function(v) if changed then changed(v) else s[key]=v; A:Refresh() end end,
            default=defaults[key],
        })
    end
    local function slider(key,label,tooltip,lo,hi,step,changed)
        add({type="slider",name=label,tooltip=tooltip,min=lo,max=hi,step=step,
            getFunc=function() return s[key] end,
            setFunc=function(v) s[key]=v; if changed then changed(v) end; A:Refresh() end,
            default=defaults[key]})
    end
    local function color(key,label)
        add({type="colorpicker",name=label,
            getFunc=function() return s[key][1],s[key][2],s[key][3],1 end,
            setFunc=function(r,g,b) s[key]={r,g,b}; A:Refresh() end,
            default={r=defaults[key][1],g=defaults[key][2],b=defaults[key][3],a=1},
        })
    end
    local MODE_NAMES={L("智能头顶定位（实验）"),L("准星上方气泡"),L("固定屏幕字幕")}
    header(L("赞助与反馈"))
    info(L("如果你喜欢本插件，欢迎自愿赞助游戏内金币，或提出建议、反馈问题。请在游戏内发送邮件至 @CZminus（PC/NA）。插件完全免费，赞助不会解锁额外功能。"))
    add(A:LanguageOption())

    header(L("总开关"))
    checkbox("enabled",L("启用 NPC 字幕"),L("关闭后立即隐藏全部字幕，不影响游戏原生聊天或字幕。"),function(v) A:SetEnabled(v) end)
    add({type="dropdown",name=L("字幕显示模式"),
        tooltip=L("智能模式使用游戏可公开读取的 NPC 坐标；没有坐标时尝试准星气泡与固定字幕。准星模式不是实际空间跟踪。"),
        choices=MODE_NAMES,choicesValues=MODE_VALUES,
        getFunc=function() return s.mode end,
        setFunc=function(v) s.mode=v; A:Refresh() end,default=defaults.mode})
    checkbox("fallback",L("无法定位时显示浮动字幕"),L("建议开启，不能定位的说话者也能显示独立字幕。"))
    checkbox("approximate",L("智能模式允许准星近似气泡"),L("准星正对且名称匹配的 NPC 未返回世界坐标时，在准星上方显示；不是真实头顶位置。"))
    info(L("智能头顶定位为实验功能，ESO 可能不向插件提供 NPC 坐标。PvP 地图不执行头顶定位。普通玩家聊天不会被复制。原生字幕和聊天设置保持不变。"))

    header(L("显示哪些对白"))
    checkbox("npc",L("普通 NPC 对白"),L("包含无法判定具体类型的游戏对白。"))
    checkbox("companion",L("可识别同伴对白"),L("仅在游戏提供的同伴标签与说话者姓名匹配时能单独过滤。"))
    checkbox("boss",L("可识别 Boss 对白"),L("仅在游戏提供的 Boss 标签与说话者姓名匹配时能单独过滤。"))
    checkbox("emote",L("NPC 动作文字"),L("显示怪物表情、动作提示类文字。"))
    checkbox("interactive",L("显示主动交互对话"),L("与 NPC 主动对话时，也尝试获取交互文字；可能和任务对话界面重复。"))
    checkbox("inCombat",L("战斗中显示字幕"),L("关闭后战斗期间不接收 / 显示字幕。"))
    checkbox("useChat",L("监听 NPC 聊天频道"),L("接收游戏原生 NPC 的说话、喊叫和低语事件。"))
    checkbox("useSubtitle",L("监听原生 NPC 字幕事件"),L("接收独立字幕通知，和 NPC 聊天频道重复的句子会合并。"))

    header(L("气泡外观"))
    checkbox("showName",L("显示说话者姓名"),L("在对白上方显示 NPC 名称。"))
    checkbox("showBackground",L("显示气泡背景"),L("关闭后只显示带阴影的文字。"))
    slider("fontSize",L("字体大小"),L("单位为游戏 UI 像素。"),16,40,1)
    checkbox("adaptiveWidth",L("字幕宽度自动适应"),L("短句自动收窄；长句适度扩宽并换行。极长对白按屏幕空间分页。"))
    slider("width",L("气泡参考宽度"),L("自动适应时作为参考宽度；关闭后使用指定宽度。文字始终换行。"),240,900,20)
    slider("opacity",L("背景不透明度"),L("数值越高，背景越深。"),10,100,5)
    color("textColor",L("字幕字体颜色（自定义）"))
    color("nameColor",L("NPC 姓名字体颜色（自定义）"))
    slider("maxBubbles",L("同时显示的对白数量"),L("最多四条；同一个说话者的新句替换旧句。"),1,4,1)
    checkbox("fade",L("消失时淡出"),L("对白在最后约 0.7 秒渐隐。"))
    slider("minTime",L("最短显示时间（秒）"),L("短句最少保留多少秒。"),2,12,1,function(v) if s.maxTime<v then s.maxTime=v end end)
    slider("maxTime",L("最长显示时间（秒）"),L("长句最多保留多少秒。"),8,35,1,function(v) if s.minTime>v then s.minTime=v end end)
    slider("readingSpeed",L("每秒阅读字符数"),L("越低则长句显示越久。"),6,35,1)

    header(L("位置调整"))
    info(L("点击下方按钮，拖动带蓝边的示例字幕到任意位置，然后点击保存并锁定。拖动时会切换为固定屏幕字幕模式；智能模式也会将此位置用于备用字幕。"))
    add({type="button",name=L("拖动字幕位置 / 锁定位置"),tooltip=L("显示可用鼠标拖动的定位框，再按一次或点击框内保存并锁定。"),func=function() A:BeginEdit() end})
    add({type="button",name=L("水平居中"),width="half",func=function() A:Center("x") end})
    add({type="button",name=L("垂直居中"),width="half",func=function() A:Center("y") end})
    add({type="button",name=L("水平 + 垂直居中"),func=function() A:Center() end})
    slider("headHeight",L("实验性头顶高度（厘米）"),L("通用模型的近似头部高度，巨型 Boss 可能需要手动调高。"),100,800,25)
    slider("reticleOffset",L("准星气泡向上距离"),L("调整准星上方的气泡高度。"),40,350,10)
    add({type="button",name=L("预览当前气泡"),tooltip=L("显示 8 秒示例字幕，实际对白来自游戏。"),func=function() A:Preview() end})
    add({type="button",name=L("清空当前字幕"),func=function() A:Clear() end})
    add({type="button",name=L("查看定位统计"),tooltip=L("聊天框将显示本次登录以来的三种显示方式次数。"),func=function() A:Status() end})
    info(L("快捷指令：/cznpc 打开设置；/cznpc move 拖动；/cznpc lock 保存；/cznpc toggle 开关；/cznpc preview 预览。"))

    lam:RegisterOptionControls("CZNPCSubtitlesPanel",options)
end

function A:OpenSettings()
    if self.lam and self.panel then self.lam:OpenToPanel(self.panel)
    else
        d(L("|cC9E9FF[CZ NPC字幕助手]|r 未找到新版 LibAddonMenu-2.0（r43+）。请安装或更新依赖，或使用 /cznpc on、off、preview、smart、reticle、screen、status 指令。"))
    end
end

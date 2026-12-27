local A = CZCollectionAssistant
local L = A.L
local function getLAM()
    return LibAddonMenu2
end

function A:OpenSettings()
    local lam = getLAM()
    if lam and self.panel then
        lam:OpenToPanel(self.panel)
    elseif type(d) == "function" then
        d(L("[CZ 图鉴助手] LibAddonMenu-2.0 设置面板尚未加载。"))
    end
end

function A:RegisterSettings()
    local lam = getLAM()
    if not lam then return end
    self.panel = lam:RegisterAddonPanel("CZCA_Options", {
        type = "panel", name = L("CZ 智能图鉴助手"),
        displayName = L("|c73D8B1CZ 智能图鉴助手|r"),
        author = "@CZminus", version = self.version,
        registerForRefresh = true, registerForDefaults = true,
    })
    local opts = {}
    local function header(name)
        opts[#opts+1] = {type="header",name=name}
    end
    local function desc(text)
        opts[#opts+1] = {type="description",text=text}
    end
    local function checkbox(key, name, tooltip, warning, onChange)
        opts[#opts+1] = {
            type="checkbox",name=name,tooltip=tooltip, warning=warning,
            getFunc=function() return A.saved[key] end,
            setFunc=function(value)
                A.saved[key]=value
                if not value and key ~= "chat" and key ~= "showButton" and key ~= "confirmManual" then
                    A:ClearQueue()
                end
                if key == "protectTradeWindow" then A:ClearQueue() end
                if onChange then onChange() end
            end,
            default=A.defaults[key],
        }
    end
    local function button(name, tooltip, func, warning)
        opts[#opts+1] = {type="button",name=name,tooltip=tooltip,func=func,warning=warning}
    end

    header(L("赞助与反馈"))
    desc(L("如果你喜欢本插件，欢迎自愿赞助游戏内金币，或提出建议、反馈问题。请在游戏内发送邮件至 @CZminus（PC/NA）。插件完全免费，赞助不会解锁额外功能。"))
    opts[#opts+1] = A:LanguageOption()

    header(L("自动处理总开关"))
    desc(L("首次安装默认暂停。先选择功能，再开启自动处理。仅检查新进入背包的物品；不会主动扫描银行、仓库或已穿戴装备。绑定和学习不可撤销。"))
    checkbox("autoEnabled",L("启用自动处理"),L("关闭即可停止新的自动操作并清空待处理队列。已发给游戏服务器的单个操作无法撤销。"))
    button(L("关闭全部自动功能"),L("暂停自动处理并关闭下方所有物品类别，不影响背包按钮是否显示。"),function()
        A:Stop()
        for _, key in ipairs({"unknownGear","knownGear","companionGear","motifs","styles","furnishingPlans","furnishingCollectibles","maps","writs","sealedWrits"}) do
            A.saved[key] = false
        end
        if CALLBACK_MANAGER then CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", A.panel) end
    end)

    header(L("装备与套装图鉴"))
    checkbox("unknownGear",L("绑定未解锁的套装装备"),L("发现可绑定且图鉴未解锁的武器、护甲或珠宝时自动绑定。每个图鉴位置只尝试一次；已解锁的重复装备会保留。"))
    checkbox("knownGear",L("也绑定已解锁的套装装备"),L("将图鉴已解锁的可绑定套装装备也绑定。关闭则保留重复套装的交易资格。"),L("此操作可能让原本可以出售或交易的装备永久失去交易资格。"))
    checkbox("companionGear",L("绑定同伴装备"),L("同伴装备不按玩家套装图鉴判断，仅在游戏允许绑定时执行。"),L("同伴装备可能很值钱，建议仅在确定需要保留时开启。"))
    checkbox("protectTradeWindow",L("保护副本可交易装备"),L("不绑定处于拾取绑定但仍可与队友交易的装备。开启后可能暂时不会将这类副本掉落收录图鉴。"))
    desc(L("始终跳过锁定、赃物、垃圾标记、已永久绑定、不能确认身份或无明确套装图鉴的普通装备。不会装备、出售、销毁或移动物品。"))

    header(L("自动学习"))
    checkbox("motifs",L("学习未掌握的制作样式图纸"),L("仅当游戏确认当前角色未学习制作样式，且物品可以学习时使用。"),L("制作样式学习使用当前角色的知识状态，图纸会被消耗。"))
    checkbox("styles",L("学习未解锁的外观样式页"),L("仅当可确认外观收藏品 ID、类别及未解锁状态时使用外观页。"))
    checkbox("furnishingPlans",L("学习未掌握的家具图纸"),L("仅使用当前角色未学习且可学习的家具制造图纸（不含食谱）。"))
    checkbox("furnishingCollectibles",L("解锁家具收藏品"),L("仅使用明确授予未解锁家具收藏品的物品；不摆放、不绑定普通实物家具。"))

    header(L("藏宝图与委托"))
    checkbox("maps",L("自动开启未开启的藏宝图"),L("仅打开已确认的未开启藏宝图容器；不预览已有地图、不自动挖宝、不触碰调查报告或考古线索。"))
    checkbox("writs",L("自动开启未开启的大师委托"),L("仅开启已确认的七种制作专业的未开启委托容器，生成密封委托；不会接任务。"))
    checkbox("sealedWrits",L("打开密封大师委托任务提示"),L("额外尝试打开密封委托任务对话，需要你自己确认是否接受；不会自动接取、制作或交付。"),L("开启后可能弹出任务窗口。若使用 WritWorthy 准备委托，建议关闭。"))
    desc(L("游戏若限制 UseItem 或拒绝使用，助手会跳过而不是反复尝试。可在背包右键使用或使用下方的手动操作。"))

    header(L("背包按钮与手动操作"))
    checkbox("showButton",L("在背包显示“一键绑定”按钮"),L("按钮仅绑定符合三个装备选项的现有背包装备；不会学习图纸或打开容器。"),nil,function() A:RefreshButton() end)
    checkbox("confirmManual",L("一键绑定前弹出确认"),L("关闭后，点按钮就会直接加入绑定队列。"),L("绑定不可撤销。"))
    local function slider(key,name,min,max)
        opts[#opts+1] = {
            type="slider",name=name,min=min,max=max,step=1,
            getFunc=function() return A.saved[key] end,
            setFunc=function(v) A.saved[key]=v; A:RefreshButton() end,
            default=A.defaults[key],
        }
    end
    slider("xOffset",L("背包按钮横向位置"),-300,180)
    slider("yOffset",L("背包按钮纵向位置"),0,650)
    button(L("预览背包"),L("只统计当前符合设置的候选物品，不执行任何操作。"),function() A:Preview() end)
    button(L("立即一键绑定"),L("与背包按钮相同；总开关关闭时也能手动执行所选装备类别。"),function() A:ManualBind(false) end)
    button(L("手动使用下一件物品"),L("按当前样式、家具、藏宝图或委托设置，仅手动处理一件符合条件的物品，不绑定装备。"),function() A:ManualUse() end,L("可能消耗物品，请确认已选择正确类别。"))
    checkbox("chat",L("在聊天栏显示处理结果"),L("关闭后仅保留失败等重要提示及手动操作反馈。"))
    desc(L("快捷命令：/czbind（设置） · /czbind bind（一键绑定） · /czbind use（手动使用一件） · /czbind preview（预览） · /czbind stop（暂停并清空队列）"))
    lam:RegisterOptionControls("CZCA_Options",opts)
end

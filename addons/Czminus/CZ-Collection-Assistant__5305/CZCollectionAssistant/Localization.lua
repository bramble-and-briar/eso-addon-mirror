-- Bilingual localization. All game-provided item names and dialogue remain untouched.
local A = CZCollectionAssistant
local english = {
    ["CZ 智能图鉴助手"] = "CZ Collection Assistant",
    ["|c73D8B1[CZ 图鉴助手]|r "] = "|c73D8B1[CZ Collection Assistant]|r ",
    ["同伴装备"] = "Companion gear",
    ["未收录套装"] = "Uncollected set piece",
    ["已收录套装"] = "Collected set piece",
    ["未学习样式图纸"] = "Unknown crafting motif",
    ["未学习家具图纸"] = "Unknown furnishing plan",
    ["未解锁外观样式页"] = "Uncollected outfit style page",
    ["未解锁家具收藏"] = "Uncollected furnishing collectible",
    ["未开启藏宝图"] = "Unopened treasure map",
    ["未开启大师委托"] = "Unopened master writ",
    ["大师委托任务提示"] = "Master writ quest prompt",
    ["API 不可用"] = "API unavailable",
    ["受保护 API 不可用"] = "Protected API unavailable",
    ["游戏拒绝自动操作"] = "The game refused the automatic action",
    ["游戏拒绝操作"] = "The game refused the action",
    ["自动操作已暂停，待处理队列已清空。"] = "Automatic processing paused and pending queue cleared.",
    ["已绑定："] = "Bound: ",
    ["（"] = " (",
    ["）"] = ")",
    ["未能确认绑定结果，已跳过："] = "Could not verify binding; skipped: ",
    ["。可在背包中手动绑定。"] = ". You can bind it manually in your inventory.",
    ["已请求打开委托任务提示；请自行确认是否接受："] = "Requested the master writ quest prompt. Please confirm whether to accept: ",
    ["已提交使用，原背包格数量减少或物品消失："] = "Use requested; the original stack decreased or the item disappeared: ",
    ["未能确认使用结果，已跳过："] = "Could not verify use; skipped: ",
    ["。请检查背包或手动使用。"] = ". Check your inventory or use the item manually.",
    ["背包已满，未开启："] = "Inventory full; unopened: ",
    ["，请手动处理："] = "; please handle manually: ",
    ["当前无法安全地处理背包，请结束战斗或交互再试。"] = "Cannot safely process inventory right now. Leave combat or end the interaction and try again.",
    ["确认窗口不可用。请在设置检查确认选项，或手动绑定。"] = "Confirmation dialog unavailable. Check the confirmation option in Settings or bind manually.",
    ["没有符合绑定设置的装备。"] = "No gear matches the binding settings.",
    ["已将 "] = "Queued ",
    [" 件符合设置的装备加入绑定队列；会逐件复核图鉴状态。"] = " matching gear items for binding. Collection status will be checked again for each item.",
    ["当前正在处理或无法操作，请稍后再试。"] = "Currently processing or unable to act. Please try again shortly.",
    ["请先腾出背包空间。"] = "Please free up inventory space first.",
    ["，请在背包右键使用："] = "; please right-click and use the item in your inventory: ",
    ["没有符合当前学习或开启设置的物品。"] = "No items match the current learning or opening settings.",
    ["："] = ": ",
    ["预览（仅检查，不执行）："] = "Preview (check only; no actions): ",
    ["无符合条件的物品"] = "No matching items",
    ["一键绑定"] = "Bind All",
    ["一键绑定装备"] = "Bind matching gear",
    ["根据当前装备设置绑定背包中的装备。绑定不可撤销，并可能失去交易资格。不会学习图纸、打开藏宝图或委托。确定继续？"] = "Bind gear in your inventory according to your current gear settings? Binding cannot be undone and may remove trade eligibility. This will not learn plans or open treasure maps or writs. Continue?",
    ["确认绑定"] = "Confirm Bind",
    ["取消"] = "Cancel",
    ["命令：/czbind settings | bind | use | preview | stop"] = "Commands: /czbind settings | bind | use | preview | stop",
    ["[CZ 图鉴助手] LibAddonMenu-2.0 设置面板尚未加载。"] = "[CZ Collection Assistant] The LibAddonMenu-2.0 settings panel is not loaded.",
    ["|c73D8B1CZ 智能图鉴助手|r"] = "|c73D8B1CZ Collection Assistant|r",
    ["自动处理总开关"] = "Automatic Processing",
    ["首次安装默认暂停。先选择功能，再开启自动处理。仅检查新进入背包的物品；不会主动扫描银行、仓库或已穿戴装备。绑定和学习不可撤销。"] = "Automatic processing is paused on first installation. Select features before enabling it. Only new items entering your backpack are checked; banks, storage and equipped gear are not scanned automatically. Binding and learning cannot be undone.",
    ["启用自动处理"] = "Enable automatic processing",
    ["关闭即可停止新的自动操作并清空待处理队列。已发给游戏服务器的单个操作无法撤销。"] = "Turn this off to stop new automatic actions and clear the pending queue. A single action already sent to the game server cannot be undone.",
    ["关闭全部自动功能"] = "Disable all automatic features",
    ["暂停自动处理并关闭下方所有物品类别，不影响背包按钮是否显示。"] = "Pause automatic processing and disable every item category below. Does not change inventory button visibility.",
    ["装备与套装图鉴"] = "Gear & Item Set Collections",
    ["绑定未解锁的套装装备"] = "Bind uncollected set gear",
    ["发现可绑定且图鉴未解锁的武器、护甲或珠宝时自动绑定。每个图鉴位置只尝试一次；已解锁的重复装备会保留。"] = "Bind eligible weapons, armor or jewelry not yet in your set collection. Each collection slot is attempted once; already collected duplicates are preserved.",
    ["也绑定已解锁的套装装备"] = "Also bind collected set gear",
    ["将图鉴已解锁的可绑定套装装备也绑定。关闭则保留重复套装的交易资格。"] = "Also bind eligible set gear already in your collection. Leave disabled to preserve the trade eligibility of duplicates.",
    ["此操作可能让原本可以出售或交易的装备永久失去交易资格。"] = "This may permanently remove the ability to sell or trade otherwise tradable gear.",
    ["绑定同伴装备"] = "Bind companion gear",
    ["同伴装备不按玩家套装图鉴判断，仅在游戏允许绑定时执行。"] = "Companion gear is not checked against player set collections. Binding is attempted only when the game permits it.",
    ["同伴装备可能很值钱，建议仅在确定需要保留时开启。"] = "Companion gear can be valuable. Enable only if you are sure you want to keep it.",
    ["保护副本可交易装备"] = "Protect group-tradable loot",
    ["不绑定处于拾取绑定但仍可与队友交易的装备。开启后可能暂时不会将这类副本掉落收录图鉴。"] = "Skip bind-on-pickup gear that is still tradable with group members. Enabled means this loot may not immediately enter your collection.",
    ["始终跳过锁定、赃物、垃圾标记、已永久绑定、不能确认身份或无明确套装图鉴的普通装备。不会装备、出售、销毁或移动物品。"] = "Always skip locked, stolen, junk-marked, permanently bound or unidentified items, and ordinary gear without a confirmed set collection. Never equips, sells, destroys or moves items.",
    ["自动学习"] = "Automatic Learning",
    ["学习未掌握的制作样式图纸"] = "Learn unknown crafting motifs",
    ["仅当游戏确认当前角色未学习制作样式，且物品可以学习时使用。"] = "Use a motif only when the game confirms the current character does not know it and can learn it.",
    ["制作样式学习使用当前角色的知识状态，图纸会被消耗。"] = "Crafting motif knowledge is character-specific; the motif is consumed.",
    ["学习未解锁的外观样式页"] = "Learn uncollected outfit style pages",
    ["仅当可确认外观收藏品 ID、类别及未解锁状态时使用外观页。"] = "Use style pages only when the collectible ID, category and uncollected state can be confirmed.",
    ["学习未掌握的家具图纸"] = "Learn unknown furnishing plans",
    ["仅使用当前角色未学习且可学习的家具制造图纸（不含食谱）。"] = "Only use furnishing crafting plans that this character does not know and can learn (excluding food and drink recipes).",
    ["解锁家具收藏品"] = "Unlock furnishing collectibles",
    ["仅使用明确授予未解锁家具收藏品的物品；不摆放、不绑定普通实物家具。"] = "Only use items confirmed to grant an uncollected furnishing collectible. Never places or binds ordinary physical furnishings.",
    ["藏宝图与委托"] = "Treasure Maps & Master Writs",
    ["自动开启未开启的藏宝图"] = "Open unopened treasure maps",
    ["仅打开已确认的未开启藏宝图容器；不预览已有地图、不自动挖宝、不触碰调查报告或考古线索。"] = "Only open confirmed unopened treasure-map containers. Does not inspect existing maps, dig for treasure, or touch surveys or antiquity leads.",
    ["自动开启未开启的大师委托"] = "Open unopened master writs",
    ["仅开启已确认的七种制作专业的未开启委托容器，生成密封委托；不会接任务。"] = "Only open confirmed unopened writ containers for the seven crafts to obtain sealed writs. Does not accept quests.",
    ["打开密封大师委托任务提示"] = "Open sealed master writ quest prompt",
    ["额外尝试打开密封委托任务对话，需要你自己确认是否接受；不会自动接取、制作或交付。"] = "Also attempt to open the sealed writ quest prompt. You must confirm acceptance yourself; no automatic acceptance, crafting or turn-in.",
    ["开启后可能弹出任务窗口。若使用 WritWorthy 准备委托，建议关闭。"] = "May open a quest window. Leave disabled if you use WritWorthy to prepare writs.",
    ["游戏若限制 UseItem 或拒绝使用，助手会跳过而不是反复尝试。可在背包右键使用或使用下方的手动操作。"] = "If the game restricts or refuses UseItem, the assistant skips the item instead of repeatedly retrying. Right-click the item in inventory or use the manual action below.",
    ["背包按钮与手动操作"] = "Inventory Button & Manual Actions",
    ["在背包显示“一键绑定”按钮"] = "Show Bind All button in inventory",
    ["按钮仅绑定符合三个装备选项的现有背包装备；不会学习图纸或打开容器。"] = "The button binds existing backpack gear that matches the three gear options; it does not learn plans or open containers.",
    ["一键绑定前弹出确认"] = "Confirm before binding all",
    ["关闭后，点按钮就会直接加入绑定队列。"] = "If disabled, clicking the button directly queues items for binding.",
    ["绑定不可撤销。"] = "Binding cannot be undone.",
    ["背包按钮横向位置"] = "Inventory button horizontal offset",
    ["背包按钮纵向位置"] = "Inventory button vertical offset",
    ["预览背包"] = "Preview inventory",
    ["只统计当前符合设置的候选物品，不执行任何操作。"] = "Count items matching the current settings without performing any action.",
    ["立即一键绑定"] = "Bind matching gear now",
    ["与背包按钮相同；总开关关闭时也能手动执行所选装备类别。"] = "Same as the inventory button. You can manually process the selected gear categories even when automatic processing is off.",
    ["手动使用下一件物品"] = "Manually use next matching item",
    ["按当前样式、家具、藏宝图或委托设置，仅手动处理一件符合条件的物品，不绑定装备。"] = "Use one matching style, furnishing, map or writ item according to your settings. Does not bind gear.",
    ["可能消耗物品，请确认已选择正确类别。"] = "May consume an item. Make sure the correct categories are selected.",
    ["在聊天栏显示处理结果"] = "Show processing results in chat",
    ["关闭后仅保留失败等重要提示及手动操作反馈。"] = "When disabled, only important notices such as failures and manual-action feedback are shown.",
    ["快捷命令：/czbind（设置） · /czbind bind（一键绑定） · /czbind use（手动使用一件） · /czbind preview（预览） · /czbind stop（暂停并清空队列）"] = "Commands: /czbind (settings) · /czbind bind (bind all) · /czbind use (use one item) · /czbind preview (preview) · /czbind stop (pause and clear queue)",
    ["赞助与反馈"] = "Support & Feedback",
    ["如果你喜欢本插件，欢迎自愿赞助游戏内金币，或提出建议、反馈问题。请在游戏内发送邮件至 @CZminus（PC/NA）。插件完全免费，赞助不会解锁额外功能。"] = "If you enjoy this addon, voluntary in-game gold donations, suggestions and bug reports are welcome. Please send in-game mail to @CZminus (PC/NA). The addon is free; donations do not unlock any additional features.",
    ["自动会根据游戏语言选择：中文客户端使用中文，其他语言使用英文。手动选择会覆盖自动检测；点击重新加载界面即可生效。"] = "Auto selects Chinese for Chinese game clients and English for all other languages. A manual selection overrides detection. Reload the UI to apply the change.",
}

-- A manual override is stored separately in each addon's existing account-wide SavedVariables.
-- Resolve once per UI load so existing LAM controls and dialogs remain consistent.
local function detectLanguage()
    if type(GetCVar) == "function" then
        local ok, code = pcall(GetCVar, "language.2")
        if ok and type(code) == "string" then
            code = code:lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("_", "-")
            if code == "zh" or code:match("^zh%-") or code == "zhs" or code == "zht" then
                return "zh"
            end
        end
    end
    return "en"
end

function A.L(text)
    if A.language == "zh" then return text end
    return english[text] or text
end

function A:InitLocale()
    local preference = self.saved.language
    if preference ~= "zh" and preference ~= "en" then
        self.saved.language = "auto"
        preference = detectLanguage()
    end
    self.language = preference
    self.title = self.L("CZ 智能图鉴助手")
end

function A:LanguageOption()
    return {
        type = "dropdown",
        name = "Language / 语言",
        tooltip = self.L("自动会根据游戏语言选择：中文客户端使用中文，其他语言使用英文。手动选择会覆盖自动检测；点击重新加载界面即可生效。"),
        choices = {"Auto / 跟随游戏", "中文 (Chinese)", "English (英文)"},
        choicesValues = {"auto", "zh", "en"},
        getFunc = function() return self.saved.language end,
        setFunc = function(value)
            if value == "auto" or value == "zh" or value == "en" then
                self.saved.language = value
            end
        end,
        default = "auto",
        requiresReload = true,
    }
end

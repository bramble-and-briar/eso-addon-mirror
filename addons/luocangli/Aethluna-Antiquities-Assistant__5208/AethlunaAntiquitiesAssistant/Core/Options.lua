--[[
    Aethluna Antiquities Assistant
    Core/Options.lua -- 统一设置面板

    ══════════════════════════════════════════════════════════════
    设计
    ══════════════════════════════════════════════════════════════

    整个插件只注册【一个】LAM 面板，名字叫"小曼波考古助手"。

    各模块不自己建面板，而是把自己的一组选项交给这里：

        Addon.Core.options.AddSection("AntiquitiesMap", "古物地图标点", {
            { type = "header", name = "显示" },
            { type = "slider", name = "标记大小", ... },
        })

    面板里按模块分组，每组之间用分隔标题隔开，玩家在一个页面里
    就能看到全部设置，不用在插件列表里来回切换。

    ══════════════════════════════════════════════════════════════
    顺序
    ══════════════════════════════════════════════════════════════

    通用设置（语言等）→ 各模块按注册顺序排列。
    注册顺序由 manifest 的加载顺序决定：
        AntiquariansEye 先于 AntiquitiesMap
--]]

local Addon = AethlunaAA
local Utils = Addon.Core.utils

local Options = {}
Addon.Core.options = Options

-- 面板 ID 不能与插件名相同。
--
-- LAM 会用它创建一个同名控件，而 ESO 会把控件注册成同名全局变量
-- （类型是 userdata）。插件名一旦被这样占用，
-- Core/Init.lua 里的 `AethlunaAntiquitiesAssistant = {}` 就永远不生效，
-- 整个插件因此无法初始化。
--
-- 加 _Panel 后缀，与插件名错开。
Options.PANEL_ID = "AethlunaAntiquitiesAssistant_Panel"
Options.sections = {}
Options.panel = nil
Options.built = false

------------------------------------------------------------
-- 注册选项组
------------------------------------------------------------
--- 添加一个模块的选项组。
--- @param key string      唯一标识（同时作为排序依据）
--- @param title string    分组标题（显示为 header）
--- @param items table     该模块的选项列表
--- @param order number|nil 排序权重，小的在前
function Options.AddSection(key, title, items, order)
    Options.sections[key] = {
        key   = key,
        title = title,
        items = items or {},
        order = order or (#Options.sections + 10),
    }
end

------------------------------------------------------------
-- 构建面板
------------------------------------------------------------
function Options.Build()
    if Options.built then
        -- 已建过：重建一次让新注册的组生效
        Options.Refresh()
        return
    end

    -- LibAddonMenu-2.0 由 manifest 的
    --   ## DependsOn: LibAddonMenu-2.0>=43
    -- 保证存在：版本不满足时游戏根本不会加载本插件。
    -- 所以这里不需要再判空。
    local LAM = LibAddonMenu2

    local function S(tag) return Utils.GetString(tag) end

    local panelData = {
        type                = "panel",
        name                = S("SETTINGS_NAME"),
        displayName         = "|c66ccff" .. S("SETTINGS_NAME") .. "|r",
        author              = "|c66ccffAethluna|r",
        -- 从 manifest 读来的版本号（见 Addon:RefreshVersion）
        version             = Addon.version,
        registerForRefresh  = true,
        registerForDefaults = true,
    }

    -- 插件主页按钮
    --
    -- LAM 会把它渲染成作者行右侧的「访问网站」链接，
    -- 点击调用 RequestOpenUnsafeURL 打开系统浏览器。
    --
    -- LAM 的判断是 if panelData.website then ... ，
    -- 而空字符串在 Lua 里是真值，会把按钮渲染成一个点了没反应的链接，
    -- 所以这里显式把空串转成 nil。
    local website = Addon.Config and Addon.Config.website
    if type(website) == "string" and website ~= "" then
        panelData.website = website
    end

    Options.panel = LAM:RegisterAddonPanel(Options.PANEL_ID, panelData)

    -- 组装全部选项：通用设置在最前，其余按 order 排序
    local ordered = {}
    for _, section in pairs(Options.sections) do
        table.insert(ordered, section)
    end
    table.sort(ordered, function(a, b) return a.order < b.order end)

    -- 顶层标题与模块标题必须同字号同颜色，
    -- 这样"通用设置"和两个模块在视觉上是一个层级。
    local TITLE_COLOR = "|c66ccff"
    local function Title(text)
        return TITLE_COLOR .. text .. "|r"
    end

    local all = {}

    -- ------------------------------------------------------------
    -- 通用设置（第一个折叠容器）
    --
    -- ⚠ 目前整组隐藏（SHOW_COMMON = false）：
    --   语言下拉已随 $(language) 动态加载移除，debugMode 没有界面开关，
    --   核心设置里没有任何可显示的项。
    --   分组里原本只剩「重置通用设置」按钮，但各模块面板都有自己的
    --   重置按钮，这一组显得冗余，所以先隐藏。
    --   将来若加回核心级设置项，把 SHOW_COMMON 置 true 并往
    --   commonControls 里插入控件即可恢复。
    -- ------------------------------------------------------------
    local SHOW_COMMON = false

    local commonControls = {}

    -- ── 重置通用设置 ──
    --
    -- 置顶：玩家找重置按钮时通常先看顶部。
    -- 只重置核心自己的字段（见 Addon.CORE_SETTING_KEYS），
    -- 不动各模块的设置。模块的重置按钮在各自的面板里。
    table.insert(commonControls, {
        type    = "button",
        name    = S("OPT_RESET_COMMON"),
        warning = S("OPT_RESET_COMMON_WARNING"),
        func    = function()
            -- 从总表里挑出核心字段，组成一个临时默认值表
            local coreDefaults = {}
            for _, key in ipairs(Addon.CORE_SETTING_KEYS or {}) do
                coreDefaults[key] = Addon.defaultSettings[key]
            end

            Utils.ResetToDefaults(coreDefaults)

            local LAM = LibAddonMenu2
            if LAM and LAM.RefreshPanel and Options.PANEL_ID then
                pcall(function()
                    LAM:RefreshPanel(Options.PANEL_ID)
                end)
            end

            Utils.Print(Utils.GetString("MSG_RESET_DONE"))
        end,
        width   = "full",
    })

    if SHOW_COMMON and #commonControls > 0 then
        table.insert(all, {
            type     = "submenu",
            name     = Title(S("SEC_COMMON")),
            controls = commonControls,
            reference = "AAA_Submenu_Common",
        })
    end

    -- 各模块分组（同样包成折叠容器）
    local submenuIndex = 0
    for _, section in ipairs(ordered) do
        submenuIndex = submenuIndex + 1
        table.insert(all, {
            type      = "submenu",
            name      = Title(section.title),
            controls  = section.items,
            reference = "AAA_Submenu_" .. tostring(submenuIndex),
        })
    end

    ------------------------------------------------------------
    -- 数据同步（面板顶层，公会宣传上方）
    --
    -- 为什么不放在「古物地图标点」子菜单里：
    --   三个模块子菜单默认是折叠的，玩家打开面板只看到三行标题，
    --   看不到上传/下载入口，也就不会去上传自己的数据。
    --   传数据的人越少，合并出来的点位覆盖越差。
    --
    -- 这里只放「说明文字」，不放任何设置项：
    --   设置项（更新后清空旧点位）留在「古物地图标点」子菜单里，
    --   保持"设置都在模块内、顶层只做说明"的分层。
    --
    -- 标题用 Title() 统一上色（与公会宣传一致），
    -- 正文里的两个子标题自带 |c8080ff，用来区分段落。
    ------------------------------------------------------------
    do
        local function S2(tag) return Utils.GetString(tag) end

        -- 说明文案：共建呼吁 + 上传 + 下载 (+ 插件目录)
        --
        -- 开头那个 "\n" 是刻意加的：让正文与标题之间空出一行，
        -- 与下面的公会宣传保持一致（那边也是在 Config.lua 的
        -- text 开头写了 \n）。
        --
        -- 「插件目录」这条只在非英文界面显示：
        --   中文客户端里插件叫「小曼波考古助手」，而磁盘上的文件夹是
        --   英文名 AethlunaAntiquitiesAssistant，玩家找目录时容易对不上。
        --   英文客户端里两者一致，这条是多余的。
        local function SyncBody()
            local parts = {
                S2("MSG_SHARE_APPEAL"),
                "",
                S2("MSG_MERGE_HINT"),
                "",
                S2("MSG_SYNC_HINT"),
            }

            -- 补插件目录说明（所有语言都显示）
            -- 键缺失时 GetString 会回退成键名本身，跳过即可
            local pathHint = S2("MSG_ADDON_PATH")
            if pathHint and pathHint ~= "" and pathHint ~= "MSG_ADDON_PATH" then
                parts[#parts + 1] = ""
                parts[#parts + 1] = pathHint
            end

            return "\n" .. table.concat(parts, "\n")
        end

        table.insert(all, { type = "divider" })

        table.insert(all, {
            type  = "description",
            title = function() return Title(S2("SEC_MERGE")) end,
            text  = SyncBody,
            width = "full",
        })
    end

    ------------------------------------------------------------
    -- 联系作者 / 捐赠（数据同步与公会宣传之间）
    --
    -- 文案与收件人、金币数都在 Core/Config.lua 的 donate 表里，
    -- 改内容不用动这里。
    --
    -- 实现方式：
    --   打开邮件界面 → 填收件人 / 标题 → 附带金币
    --   正文留空，让玩家自己写。
    --
    -- ⚠ 必须延迟填表：
    --   SCENE_MANAGER:Show("mailSend") 只是发起切换，
    --   邮件控件的文本字段要等场景真正显示后才能设置，
    --   否则 SetText 会作用到还没初始化的控件上。
    ------------------------------------------------------------
    local donate = Addon.Config and Addon.Config.donate

    if donate then
        -- 文案统一从 Locales 取，Config 只提供键名
        local function DS(key, fallback)
            local v = Utils.GetString(key)
            if type(v) == "string" and v ~= "" and v ~= key then return v end
            return fallback or ""
        end

        table.insert(all, { type = "divider" })

        -- 说明文字
        table.insert(all, {
            type  = "description",
            title = function()
                return Title(DS(donate.titleKey, "Contact"))
            end,
            text  = function()
                return "\n" .. DS(donate.textKey)
            end,
            width = "full",
        })

        -- 「联系作者」按钮
        table.insert(all, {
            type  = "button",
            name  = function()
                return DS(donate.buttonKey, "Contact")
            end,
            func  = function()
                -- 打开邮件界面
                SCENE_MANAGER:Show("mailSend")

                -- 延迟填表：等场景真正显示后再设置字段
                zo_callLater(function()
                    ZO_MailSendToField:SetText(donate.mailTo or "")
                    ZO_MailSendSubjectField:SetText(DS(donate.subjectKey))

                    -- 正文：留空则不预填，让玩家自己写
                    if donate.body and donate.body ~= "" then
                        ZO_MailSendBodyField:SetText(donate.body)
                    end

                    -- 附带金币（0 = 不附带）
                    local amount = tonumber(donate.amount) or 0
                    if amount > 0 and type(QueueMoneyAttachment) == "function" then
                        pcall(QueueMoneyAttachment, amount)
                    end
                end, 200)
            end,
            width = "full",
        })
    end

    ------------------------------------------------------------
    -- 公会宣传（整个面板最底部，不属于任何模块）
    --
    -- 公会 ID / 名称 / 群号在 Core/Config.lua 的 guild 表里，
    -- 文案在 Locales 的 GUILD_TITLE / GUILD_TEXT / GUILD_BUTTON。
    --
    -- ⚠ 这三项都用函数而不是字符串：
    --   LAM 的 getFunc/name 支持函数，每次打开面板会重新求值，
    --   所以切换语言后不用重建面板，公会文案自动跟着变。
    --
    -- 正文里的占位符：
    --   {GUILD_NAME} → 黄色高亮的 [公会名]（纯文本，带方括号）
    --   {QQ}         → 黄色高亮的群号
    --
    -- ⚠ 正文不放 |H1:guild:..|h..|h 链接：
    --   游戏渲染公会链接时会自动加 "[公会: ]" 前缀，
    --   嵌在句子里变成病句。跳转统一走下面的按钮。
    ------------------------------------------------------------
    local guild = Addon.Config and Addon.Config.guild

    if guild then
        --- 按当前语言取文案，取不到返回 fallback
        local function GS(key, fallback)
            local v = Utils.GetString(key)
            if type(v) == "string" and v ~= "" and v ~= key then return v end
            return fallback or ""
        end

        --- 生成正文（含占位符替换）
        ---
        --- 开头那个 "\n" 是刻意加的：让正文与标题之间空出一行。
        local function GuildBody()
            local color = guild.linkColor or "66ccff"
            local body  = GS(guild.textKey, "")

            body = body:gsub("{GUILD_NAME}",
                string.format("|c%s[%s]|r", color, tostring(guild.guildName or "")))
            body = body:gsub("{QQ}",
                string.format("|c%s%s|r", color, tostring(guild.qq or "")))

            -- 标题与正文之间空一行（与「数据同步」的处理方式一致）
            return "\n" .. body
        end

        table.insert(all, { type = "divider" })

        -- 标题 + 正文合在一个 description 里：
        --   title 用 ZoFontWinH4（比 header 的 SectionTitleLabel 更大更醒目）
        --   正文紧贴在 title 下方
        -- 两者都传函数，LAM 每次刷新时会重新取值
        table.insert(all, {
            type  = "description",
            title = function()
                return Title(GS(guild.titleKey, ""))
            end,
            text  = GuildBody,
            width = "full",
        })

        -- 按钮：名称也传函数，跟随语言
        table.insert(all, {
            type  = "button",
            name  = function()
                return GS(guild.buttonKey, guild.guildName or "")
            end,
            func  = function()
                local link = string.format("|H1:guild:%s|h%s|h",
                    tostring(guild.guildId or ""), tostring(guild.guildName or ""))
                pcall(function()
                    ZO_LinkHandler_OnLinkClicked(link, MOUSE_BUTTON_INDEX_LEFT)
                end)
            end,
            width = "full",
        })
    end

    Options.optionsTable = all

    -- 注册前先过滤掉 LAM 不认识的类型，并在聊天框报告
    -- （未知类型会被 LAM 静默跳过，导致整项消失）
    local known = {
        header = true, divider = true, description = true, submenu = true,
        checkbox = true, slider = true, dropdown = true, editbox = true,
        button = true, colorpicker = true, texture = true,
        iconpicker = true, custom = true,
    }

    local cleaned, dropped = {}, {}
    for _, item in ipairs(all) do
        if item.type and not known[item.type] then
            table.insert(dropped, tostring(item.name or "?") .. "(" .. item.type .. ")")
        else
            table.insert(cleaned, item)
        end
    end

    if #dropped > 0 then
        Utils.PrintError(Utils.GetString("ERR_OPT_UNKNOWN_CTRL"),
            #dropped, table.concat(dropped, ", "))
    end

    LAM:RegisterOptionControls(Options.PANEL_ID, cleaned)
    Options.built = true
end

--- 选项变化后重建面板（LAM 支持动态增删）
function Options.Refresh()
    if not Options.built or not LibAddonMenu2 then return end
    if Options.optionsTable then
        LibAddonMenu2:RegisterOptionControls(Options.PANEL_ID, Options.optionsTable)
    end
end

-- 打开面板
------------------------------------------------------------
function Options.Open()
    Options.Build()
    if LibAddonMenu2 and LibAddonMenu2.OpenToPanel then
        pcall(function()
            LibAddonMenu2:OpenToPanel(Options.PANEL_ID)
        end)
    elseif SCENE_MANAGER and SCENE_MANAGER.Show then
        pcall(function()
            SCENE_MANAGER:Show("settings")
        end)
    end
end

------------------------------------------------------------
-- 初始化
------------------------------------------------------------

--- 预期注册的模块选项组数量。
---
--- 三个模块（鉴宝者之眼 / 古物地图标点 / 古物线索）各注册一个。
--- 新增模块时这里要同步 +1。
local EXPECTED_SECTIONS = 3

--- 等所有模块都注册完再构建面板。
---
--- 为什么不能只用一个固定延迟：
---   zo_callLater 的回调在帧里统一处理，执行顺序取决于到期队列，
---   并不保证「延迟短的先跑」。游戏启动时如果某一帧卡顿跨过多个
---   到期时间，就可能出现 Core 的 Build() 抢在模块注册之前执行，
---   结果少显示一个模块的设置组（/reloadui 后又正常）。
---
--- 所以这里轮询等待，直到 section 数量够了或超时。
function Options.Finalize()
    local MAX_ATTEMPTS = 30      -- 30 次 × 100ms = 最多等 3 秒
    local INTERVAL_MS  = 100

    local function CountSections()
        local n = 0
        for _ in pairs(Options.sections) do n = n + 1 end
        return n
    end

    local function TryBuild(attempt)
        local count = CountSections()

        if count >= EXPECTED_SECTIONS then
            Options.Build()
            return
        end

        if attempt >= MAX_ATTEMPTS then
            -- 超时：把已注册的组先建出来，避免整个面板空白
            Utils.PrintError(string.format(
            Utils.GetString("ERR_OPT_PARTIAL"),
                count, EXPECTED_SECTIONS))
            Options.Build()
            return
        end

        zo_callLater(function()
            TryBuild(attempt + 1)
        end, INTERVAL_MS)
    end

    TryBuild(0)
end

-- 纳入初始化队列（放在各模块之后，确保能收集到所有分组）
table.insert(Addon.modules, Options)
Options.__name = "coreOptions"

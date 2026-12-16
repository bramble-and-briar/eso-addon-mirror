--[[
    Aethluna Antiquities Assistant
    Core/Config.lua -- 构建期配置

    这些值随插件发布，玩家不可修改。
    玩家自己的设置存在 SavedVariables 里，与此无关。

    ⚠ 本文件不放任何自然语言文本：
      公会宣传、联系作者的标题/正文/按钮文字全部在
      Locales/zh.lua 与 Locales/en.lua 里（GUILD_* / DONATE_* 键），
      这里只保留结构 ID（公会 ID、群号、收件人、金币数）。
      新增语言时只改 Locales，不用碰本文件。
]]

------------------------------------------------------------------------
-- 配置表
------------------------------------------------------------------------
local Config = {
    -- 插件版本号
    version = "1.1.0",

    -- ── 插件主页 ──
    --
    -- 显示在设置面板的作者行右侧，点「访问网站」会打开这个地址。
    -- 留空（"" 或 nil）时，LAM 不生成该按钮。
    --
    -- 必须带 https:// 协议头：游戏调用的是系统浏览器，
    -- 缺协议的地址会被当成相对路径，点了没反应。
    website = "https://www.esoui.com/downloads/info5208-AethlunaAntiquitiesAssistant.html",

    -- ── 公会宣传 ──
    --
    -- 显示在设置面板最底部。
    -- guildId 是游戏的公会 ID，用于生成按钮的跳转链接。
    --
    -- 文案在 Locales 里，键名见 Core/Options.lua 的渲染部分：
    --     GUILD_TITLE / GUILD_TEXT / GUILD_BUTTON
    guild = {
        guildId   = "913581",
        guildName = "Lost Ark",
        qq        = "736291512",

        -- 公会名与群号的显示颜色（|cRRGGBB 格式）
        -- ffff00 = 黄色
        linkColor = "ffff00",

        -- 文本占位符：{GUILD_NAME} → 公会名，{QQ} → 群号
        -- 文案本身在 Locales 的 GUILD_TEXT 里
        titleKey  = "GUILD_TITLE",
        textKey   = "GUILD_TEXT",
        buttonKey = "GUILD_BUTTON",
    },

    -- ── 联系作者 / 捐赠 ──
    --
    -- 点「联系作者」按钮会打开游戏的邮件界面，
    -- 自动填好收件人、标题和附件金币。
    --
    -- 文案在 Locales 里，键名：
    --     DONATE_TITLE / DONATE_TEXT / DONATE_BUTTON / DONATE_SUBJECT
    donate = {
        -- 收件人（作者的账号名，带 @）
        mailTo = "@Aethluna",

        -- 默认附带的金币数量
        -- 0 = 不附带金币（纯反馈邮件）
        -- 玩家可以在邮件界面自己改数量
        amount = 0,

        -- 正文（留空 = 不预填，玩家自己写）
        body = "",

        titleKey   = "DONATE_TITLE",
        textKey    = "DONATE_TEXT",
        buttonKey  = "DONATE_BUTTON",
        subjectKey = "DONATE_SUBJECT",
    },

    -- ── 黑名单 ──
    --
    -- 在这个列表里的账户，插件完全不启用：
    --   · 不初始化任何模块
    --   · 不注册设置面板
    --   · 不显示聊天消息
    --
    -- 账户名格式：@账号名（带 @ 前缀）
    -- 例：{ "@TestName", "@AnotherUser" }
    blacklist = {
        "@pzpzpzpz",
        "@cn.people",
    },
}

------------------------------------------------------------------------
-- 导出
--
-- 挂到全局命名空间下（见 Core/Namespace.lua）。
-- 本文件在 manifest 里位于 Namespace.lua 之后，所以表一定存在；
-- 仍做一次判空，避免将来调整加载顺序时静默失败。
------------------------------------------------------------------------
if type(AethlunaAA) ~= "table" then
    AethlunaAA = {}
end
AethlunaAA.Config = Config

return Config
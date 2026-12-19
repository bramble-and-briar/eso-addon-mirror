--[[
    Aethluna Antiquities Assistant
    Locales/zh.lua -- 简体中文
--]]

AethlunaAA = AethlunaAA or {}
AethlunaAA.Strings = AethlunaAA.Strings or {}

AethlunaAA.Strings.zh = {

    ------------------------------------------------------------
    -- 通用
    ------------------------------------------------------------
    CHAT_PREFIX = "小曼波考古助手",
    MSG_LOADED = "小曼波考古助手 v%s 已加载。输入 |cffff00/aaa help|r 查看命令。",

    ------------------------------------------------------------
    -- 记录
    ------------------------------------------------------------
    MSG_RECORD_FAILED = "记录失败：无法获取有效坐标或地图。",
    MSG_NO_MAP = "无法确定当前地图。",

    ------------------------------------------------------------
    -- 数据
    ------------------------------------------------------------
    MSG_COUNT = "共 |cffffff%d|r 个点位，覆盖 |cffffff%d|r 张地图。",
    MSG_COUNT_MAP = "地图 |cffffff%s|r：|cffffff%d|r 个点位。",
    MSG_CLEARED_MAP = "已清除地图 |cffffff%s|r 上的 %d 条记录。",
    MSG_CLEARED_ALL = "已清除全部 %d 条记录。",
    MSG_NEAREST_DELETED = "已删除最近的一条记录（距离 %.1f 米）。",
    MSG_NO_NEAREST = "%.0f 米内没有记录。",
    MSG_MERGED_LOADED = "已加载合并数据：|cffffff%d|r 条记录，覆盖 |cffffff%d|r 张地图（生成时间 %s）。",
    MSG_MERGED_EMPTY = "未加载合并数据。请先在插件目录运行合并工具。",

    ------------------------------------------------------------
    -- 调试
    ------------------------------------------------------------
    MSG_DEBUG_HEADER = "|c66ccff--- 小曼波考古助手 调试信息 ---|r",
    MSG_DEBUG_LINE = "%s = %s",
    MSG_RENDER_HEADER = "|c66ccff--- 小曼波考古助手 渲染诊断 ---|r",
    MSG_EVENT_MISSING = "没有找到 INTERACTION_ANTIQUITY_DIG_SPOT，也没有古物场景，自动记录已停用。请用快捷键手动记录。",

    ------------------------------------------------------------
    -- 命令
    ------------------------------------------------------------
    CMD_HELP = "|c66ccff/aaa|r 命令列表：",
    CMD_HELP_LIST = "列出各地图的点位数量",
    CMD_HELP_COUNT = "显示点位总数",
    CMD_HELP_DEL = "删除本图最近的一条记录",
    CMD_HELP_CLEAR = "清除本图记录",
    CMD_HELP_CLEARALL = "清除全部记录",
    CMD_HELP_DEBUG = "输出检测诊断信息",

    ------------------------------------------------------------
    -- 设置面板
    ------------------------------------------------------------
    SETTINGS_NAME = "小曼波考古助手",
    MAP_PANEL_NAME = "古物地图标点",
    MSG_SHARE_APPEAL = "|cffcc66插件仍在完善中|r，挖掘点位的覆盖范围取决于大家分享的数据量。\n\n你上传的每条记录，都会成为其他玩家的路标；数据越丰富，所有人找到挖掘点就越容易。\n\n如果这个插件帮到了你，也希望你能回馈一份数据。",
    -- 面板顶层「数据同步」说明段的标题（颜色由 Options.lua 的 Title() 统一加）
    SEC_MERGE = "数据同步",
    -- 「古物地图标点」子菜单里的「数据同步」项（自带颜色，与同级其他子菜单一致）
    SEC_MERGE_SUBMENU = "|c8080ff数据同步|r",
    -- 总开关 / 分项开关
    OPT_MAP_ENABLED = "显示地图标记",
    OPT_MAP_ENABLED_TOOLTIP = "关闭后罗盘和 3D 标记都不再显示，也不消耗性能。\n可在下方的「按键绑定」里绑定快捷键。",
    OPT_COMPASS_ENABLED = "显示罗盘标记",
    OPT_COMPASS_ENABLED_TOOLTIP = "屏幕上方罗盘条上的图标。只想看 3D 标记时可以把这里关掉。",
    OPT_WORLD_ENABLED = "显示 3D 标记",
    OPT_WORLD_ENABLED_TOOLTIP = "3D 世界中的光柱和悬浮图标。",

    -- 角色开关
    DESC_CHARACTERS = "取消勾选的角色不启用古物地图标点系统。新角色默认启用。",
    CHAR_NO_LIST = "|c888888没有可用的角色列表|r",
    CHAR_CURRENT_SUFFIX = "|c888888（当前）|r",

    -- 地图快捷键
    MAP_SEC_KEYBIND = "|c8080ff按键绑定|r",
    MAP_KEYBIND_CURRENT = "一键开关地图标记显示：%s",
    MAP_KEYBIND_UNBOUND = "|c888888未绑定|r",
    MAP_KEYBIND_OPEN = "打开按键绑定设置",
    MAP_BIND_TOGGLE = "一键开关地图标记显示",

    MSG_MAP_TOGGLE_ON = "地图标记已开启。",
    MSG_MAP_TOGGLE_OFF = "地图标记已关闭。",

    SEC_WORLD_PINS = "|c8080ff3D 标记|r",
    SEC_WORLD_PINS_TOOLTIP = "3D 世界中的光柱和悬浮图标。",
    SEC_COMPASS_PINS = "|c8080ff罗盘标记|r",
    SEC_COMPASS_PINS_TOOLTIP = "屏幕上方罗盘条上的图标。",
    SEC_COMPASS_SCALE = "|c8080ff近大远小尺寸|r",
    SEC_COMPASS_SCALE_TOOLTIP = "越近越大、越远越小。这里设置两端的具体像素值。",
    OPT_COMPASS_FOLLOW_COLOR = "罗盘颜色跟随 3D 标记",
    OPT_COMPASS_FOLLOW_COLOR_TOOLTIP = "勾选时罗盘用 3D 标记的颜色。取消后可以单独设一个颜色。",
    OPT_COMPASS_COLOR = "罗盘标记颜色",
    OPT_COMPASS_COLOR_TOOLTIP = "仅在上面的跟随开关取消时生效。",
    SEC_CHARACTER_TOGGLE = "|c8080ff角色开关|r",
    SEC_DISPLAY = "|c8080ff显示|r",



    OPT_PIN_SIZE = "标记大小",
    OPT_PIN_ICON = "标记图标",
    OPT_PIN_ICON_TOOLTIP = "选择地图标记的图案：铲子、放大镜、镐子或毛刷。",
    OPT_PIN_COLOR = "标记颜色",

    OPT_COMPASS_FOLLOW = "罗盘标记尺寸跟随 3D 标记",
    OPT_COMPASS_FOLLOW_TOOLTIP = "勾选时罗盘用「标记大小」的尺寸。取消后罗盘可以用独立尺寸。",
    OPT_COMPASS_PIN_SIZE = "罗盘标记大小（像素）",
    OPT_COMPASS_PIN_SIZE_TOOLTIP = "仅在上面的跟随开关取消时生效。",
    OPT_COMPASS_SCALE = "罗盘近大远小",
    OPT_COMPASS_SCALE_TOOLTIP = "开启后罗盘标记按距离缩放：越近越大，越远越小。范围由「罗盘范围」决定。开启时上面的罗盘尺寸设置会被忽略，由下面两个尺寸接管。",
    OPT_COMPASS_SCALE_MIN = "最远显示尺寸（像素，远则小）",
    OPT_COMPASS_SCALE_MIN_TOOLTIP = "距离达到罗盘范围（最远）时的尺寸。",
    OPT_COMPASS_SCALE_MAX = "最近显示尺寸（像素，近则大）",
    OPT_COMPASS_SCALE_MAX_TOOLTIP = "距离 0（最近）时的尺寸。",
    OPT_COMPASS_RANGE = "罗盘范围（米）",
    OPT_WORLD_RANGE = "3D 标记范围（米）",


    EYE_OPT_RESET_ALL = "重置鉴宝者之眼设置",
    EYE_OPT_RESET_ALL_WARNING = "只重置本模块的设置，不影响数据和其它模块的设置。",
    MSG_RESET_DONE = "设置已重置为默认值。",
    OPT_RESET_COMMON = "重置通用设置",
    OPT_RESET_COMMON_WARNING = "只重置本模块的设置，不影响数据和其它模块的设置。",
    MAP_OPT_RESET = "重置地图标点设置",
    MAP_OPT_RESET_WARNING = "只重置本模块的设置，不影响数据和其它模块的设置。",
    MSG_MERGE_HINT = "|c8080ff【上传自己的记录】|r\n\n  1. |cffcc66先退出到角色选择界面|r，让游戏保存进度\n     |c888888（如果这次登录后没记录过新点位，第 1 步可以跳过）|r\n  2. 双击插件目录下的 |cffffffUploadMapData.bat|r\n  3. 看到「上传成功」就可以了",

    ------------------------------------------------------------
    -- 坐标来源
    ------------------------------------------------------------

    ------------------------------------------------------------
    -- 快捷键
    ------------------------------------------------------------

    ------------------------------------------------------------
    -- AntiquariansEye 模块
    ------------------------------------------------------------
    EYE_PANEL_NAME = "鉴宝者之眼",
    EYE_SEC_SETTINGS = "|c8080ff功能设置|r",
    EYE_SEC_POSITION = "|c8080ff按钮位置|r",

    EYE_OPT_UPDATE_INTERVAL = "刷新间隔（毫秒）",
    EYE_OPT_UPDATE_INTERVAL_TOOLTIP = "按钮的刷新频率。数值越小冷却倒计时越顺滑，CPU 开销略高。",
    EYE_OPT_DRAG = "允许拖动按钮",
    EYE_OPT_DRAG_TOOLTIP = "按住鼠标右键即可拖动按钮位置。",
    EYE_OPT_ZONE_MSG = "进出发掘区域时提示",
    EYE_OPT_CD_MSG = "鉴宝者之眼就绪时提示",
    EYE_OPT_RESET_POS = "重置按钮位置",
    EYE_POSITION_HINT = "按住鼠标右键可拖动按钮。也可用 /aaa reseteye 重置位置。",

    EYE_ENTER_ZONE = "进入发掘区域",
    EYE_EXIT_ZONE = "离开发掘区域",
    EYE_ZONE_MAP_OFF = "|cff9955（地图标记已关闭）|r",
    EYE_ZONE_KEYBIND_UNBOUND = "|cff9955（你的鉴宝者之眼工具没有绑定快捷键，建议绑定快捷键使用）|r",
    EYE_READY = "鉴宝者之眼已就绪",
    EYE_BUTTON_RESET = "按钮位置已重置",
    EYE_BIND_USE = "使用鉴宝者之眼",
    CMD_UNKNOWN = "未知命令：|cffff00%s|r",
    CMD_AMBIGUOUS = "命令 '|cffff00%s|r' 有歧义，匹配：%s",
    EYE_CMD_RESET_HELP = "重置鉴宝者之眼按钮位置",
    EYE_CMD_USE_HELP = "使用鉴宝者之眼",
    CMD_HELP_OPTIONS = "显示此帮助",
    SEC_COMMON = "通用设置",
    EYE_SEC_COMMANDS = "|c8080ff命令列表|r",
    EYE_COMMANDS_TEXT = "|cffff00/aaa help|r - 列出全部命令\n|cffff00/aaa eye|r - 使用鉴宝者之眼\n|cffff00/aaa reseteye|r - 重置鉴宝者之眼按钮位置",
    MAP_SEC_COMMANDS = "|c8080ff命令列表|r",
    MAP_COMMANDS_TEXT = "|cffff00/aaa help|r - 列出全部命令\n|cffff00/aaa count|r - 显示记录总数\n|cffff00/aaa list|r - 列出各地图的记录数量\n|cffff00/aaa debug|r - 输出检测诊断信息\n|cffff00/aaa del [半径]|r - 删除本图最近的一条记录\n|cffff00/aaa clear|r - 清除本图记录\n|cffff00/aaa clearall|r - 清除全部记录",
    BIND_CATEGORY = "|c66ccff小曼波考古助手|r",
    EYE_CMD_INFO_HELP = "诊断鉴宝者之眼按键",
    MSG_OWN_CLEARED_AFTER_MERGE = "数据已更新：清理了 %d 个重复点位，保留 %d 个本机独有记录。",
    EYE_SEC_KEYBIND = "|c8080ff按键绑定|r",
    EYE_KEYBIND_CURRENT = "使用鉴宝者之眼：%s",
    EYE_KEYBIND_UNBOUND = "|c888888未绑定|r",
    EYE_KEYBIND_OPEN = "打开按键绑定设置",
    OPT_CLEAR_AFTER_MERGE = "更新后清空旧点位",
    OPT_CLEAR_AFTER_MERGE_TOOLTIP = "下载到新数据后，清空本机记录的挖掘点位，避免同一位置显示两次。关闭则保留本机记录，但可能与云端数据重叠。",
    EYE_OPT_USE_NATIVE = "使用原生鉴宝者之眼工具",
    EYE_OPT_USE_NATIVE_TOOLTIP = "开启后完全使用游戏原生的鉴宝者之眼：不屏蔽原生使用提示，不显示插件按钮，也不进行任何轮询监听。关闭则恢复插件接管。",
    -- 公会宣传
    MSG_SYNC_HINT = "|c8080ff【下载最新数据】|r\n\n  双击插件目录下的 |cffffffSyncMapData.bat|r，自动下载云端最新数据。\n\n云端数据比本地新才会覆盖。更新后回游戏执行 /reloadui 生效。",

    -- 插件在 AddOns 下的路径提示。
    --
    -- 只在非英文界面显示：中文玩家看到的插件名是「小曼波考古助手」，
    -- 但磁盘上的文件夹是英文的，找目录时容易对不上。
    -- 英文界面下插件名和文件夹名一致，不需要这条。
    MSG_ADDON_PATH = "|c8080ff【插件目录】|r\n\n  默认在：我的文档\\Elder Scrolls Online\\live\\AddOns\\\n  AethlunaAntiquitiesAssistant",
    -- 古物线索：面板与子菜单
    LEADS_PANEL_NAME = "古物线索",
    LEADS_SEC_EXPIRY = "|c8080ff古物线索过期提示|r",
    LEADS_SEC_KEYBIND = "|c8080ff按键绑定|r",
    LEADS_SEC_COMMANDS = "|c8080ff命令列表|r",

    -- 古物线索：重置
    LEADS_OPT_RESET = "重置古物线索设置",
    LEADS_OPT_RESET_WARNING = "把「古物线索」的所有设置恢复为默认值。不会影响其他模块。",

    -- 古物线索：过期提示设置
    LEADS_OPT_EXPIRY_ENABLED = "启用过期提示",
    LEADS_OPT_EXPIRY_ENABLED_TOOLTIP = "开启后，切换地图时会在聊天框提示即将过期的线索。关闭则完全不提示。",
    LEADS_OPT_EXPIRY_SCOPE = "提示范围",
    LEADS_OPT_EXPIRY_SCOPE_TOOLTIP = "当前区域（动态）：只提示玩家所在区域的线索，切图后自动跟着变。\n全部区域：不论在哪个区域都提示。",
    LEADS_OPT_EXPIRY_TIER = "提示期限",
    LEADS_OPT_EXPIRY_TIER_TOOLTIP = "剩余时间小于该档位的线索会被提示。",
    LEADS_SCOPE_CURRENT = "当前区域（动态）",
    LEADS_SCOPE_ALL = "全部区域",

    -- 古物线索：到期档位
    LEADS_TIER_1H = "1 小时内",
    LEADS_TIER_1D = "1 天内",
    LEADS_TIER_3D = "3 天内",
    LEADS_TIER_7D = "7 天内",
    LEADS_TIER_30D = "30 天内",
    LEADS_TIER_90D = "90 天内",
    LEADS_TIER_90D_PLUS = "90 天以上",

    -- 剩余时间格式（%d 为数字占位）
    LEADS_TIME_EXPIRED    = "已过期",
    LEADS_TIME_MINS       = "%d 分钟",
    LEADS_TIME_HOURS_MINS = "%d 小时 %d 分",
    LEADS_TIME_DAYS_HOURS_MINS = "%d 天 %d 小时 %d 分",
    LEADS_TIME_DAYS       = "%d 天",

    -- 古物线索：品质
    LEADS_QUALITY_0 = "白色",
    LEADS_QUALITY_1 = "绿色",
    LEADS_QUALITY_2 = "蓝色",
    LEADS_QUALITY_3 = "紫色",
    LEADS_QUALITY_4 = "金色",
    LEADS_QUALITY_5 = "橙色",

    -- 古物线索：类型
    LEADS_TYPE_FURNISHING = "装饰品",
    LEADS_TYPE_TREASURE = "财宝",
    LEADS_TYPE_CONTAINER = "容器",
    LEADS_TYPE_MOTIF = "样式书",
    LEADS_TYPE_HAT = "帽子",
    LEADS_TYPE_FACIAL_ACCESSORY = "主要饰品",
    LEADS_TYPE_HEAD_MARKING = "头部纹饰",
    LEADS_TYPE_BODY_MARKING = "躯干纹饰",
    LEADS_TYPE_EMOTE = "表情",
    LEADS_TYPE_SET = "套装",

    -- 古物线索：状态
    LEADS_STATE_PENDING_DIG = "待挖掘",
    LEADS_STATE_PENDING_SCRY = "待占卜",
    LEADS_STATE_BASIC = "基础古物",
    LEADS_STATE_DUG = "已挖过",
    LEADS_STATE_NEVER_DUG = "未挖过",

    -- 古物线索：筛选维度名称
    LEADS_DIM_ZONE = "区域",
    LEADS_DIM_QUALITY = "品质",
    LEADS_DIM_TYPE = "类型",
    LEADS_DIM_STATE = "状态",
    LEADS_DIM_EXPIRY = "到期",
    LEADS_FILTER_ALL_ZONES = "全部区域",
    LEADS_FILTER_CURRENT_ZONE = "当前区域（动态）",
    LEADS_FILTER_ALL_QUALITY = "全部品质",
    LEADS_FILTER_ALL_TYPE = "全部类型",
    LEADS_SEARCH_HINT = "搜索古物名或套装名…",
    LEADS_FILTER_ALL_STATE = "全部状态",
    LEADS_FILTER_ALL_EXPIRY = "全部时间",

    -- 古物线索：窗口
    LEADS_WINDOW_TITLE = "古物线索",
    LEADS_COL_NAME = "古物名称",
    LEADS_COL_QUALITY = "品质",
    LEADS_COL_STATE = "状态",
    LEADS_COL_SETTYPE = "套装 / 类型",
    LEADS_COL_ZONE = "区域",
    LEADS_ZONE_WESTERN_SKYRIM_CIRCLE = "西天际 · 古文物协会",
    LEADS_ZONE_UNKNOWN = "未知区域",
    LEADS_COL_TIME = "剩余时间",
    LEADS_STATS = "共 %d 条 · 显示 %d 条",
    LEADS_WARN_NO_SCRYING = "|cff9955当前角色未学考古技能，「待挖掘」状态无法正常显示|r",
    LEADS_EMPTY = "没有符合条件的古物",
    LEADS_REFRESH = "刷新",

    -- 古物线索：按键绑定
    LEADS_KEYBIND_CURRENT_DESC = "打开线索界面：",
    LEADS_KEYBIND_UNBOUND = "未绑定",
    LEADS_KEYBIND_OPEN_SETTINGS = "打开按键绑定设置",
    LEADS_BTN_OPEN_WINDOW = "打开线索界面",
    LEADS_BIND_OPEN = "打开线索界面",

    -- 古物线索：命令
    LEADS_CMD_HELP = "打开古物线索窗口",
    LEADS_CMD_STATE_HELP = "查某个古物的状态判定详情",
    LEADS_COMMANDS_TEXT = "|cffff00/aaa help|r - 列出全部命令\n|cffff00/aaa lead|r - 打开古物线索窗口",

    -- 古物线索：切图提示
    LEADS_NOTIFY_CURRENT = "本区域有 %d 条线索即将过期。\n最短：%s（%s），还剩 %s。",
    LEADS_NOTIFY_ALL = "共有 %d 条线索即将过期。\n最短：%s（%s），还剩 %s。",

    ------------------------------------------------------------
    -- 公会宣传（Core/Config.lua 的 guild 表引用这些键）
    ------------------------------------------------------------
    GUILD_TITLE  = "公会宣传",
    GUILD_TEXT   = "我们是 {GUILD_NAME} 遗落方舟 公会，华人最大的公会之一，新人友好型的综合性公会。\n欢迎所有喜欢 PVE、PVP、做任务、角色扮演、装修住宅、钓鱼、考古、打牌、拍摄、公会交易以及所有其他内容的玩家。\n我们友善、互助、氛围友好，如果你正在寻求这样一个公会，我们非常欢迎你的加入。\nQQ 群：{QQ}",
    GUILD_BUTTON = "查看 Lost Ark 公会主页",

    ------------------------------------------------------------
    -- 联系作者 / 捐赠（Core/Config.lua 的 donate 表引用这些键）
    ------------------------------------------------------------
    DONATE_TITLE   = "联系作者",
    DONATE_TEXT    = "如果关于这个插件你有什么建议想要提，或者这个插件帮助了你，你想进行捐赠，可以通过这里联系作者。",
    DONATE_BUTTON  = "联系作者",
    DONATE_SUBJECT = "关于小曼波考古助手",

    ------------------------------------------------------------
    -- 设置面板 / 模块标题
    ------------------------------------------------------------
    OPT_PANEL_NAME     = "小曼波考古助手",
    OPT_SEC_MAP        = "古物地图标点",
    OPT_SEC_EYE        = "鉴宝者之眼",
    OPT_SEC_LEADS      = "古物线索",
    OPT_SEC_COMMON     = "通用设置",
    OPT_CONTACT_AUTHOR = "联系作者",

    ------------------------------------------------------------
    -- 调试诊断（仅 debugMode 下输出，但保持可翻译）
    ------------------------------------------------------------
    DBG_EYE_HEADER      = "--- 鉴宝者之眼 按键诊断 ---",
    DBG_READY           = "已就绪",
    DBG_NOT_CREATED     = "|cff5555未创建|r",
    DBG_EXISTS          = "存在",
    DBG_MISSING         = "|cff5555不存在|r",
    DBG_ABSENT          = "|cff5555缺失|r",
    DBG_NONE            = "无",
    DBG_EYE_COMPONENT   = "eyeButton 组件: %s",
    DBG_EYE_COLLECTIBLE = "收藏品 ID: %s",
    DBG_IN_ANTIQUITY    = "在古物区域: %s",
    DBG_DRAG_ENABLED    = "拖动已启用: %s",
    DBG_SCRYING_API     = "GetAntiquityScryingToolCollectibleId: %s",
    DBG_BLOCKED_API     = "IsCollectibleBlocked: %s",
    DBG_USE_API         = "UseCollectible: %s",
    DBG_GLOBAL_BIND     = "全局绑定函数: %s",
    DBG_LAST_ERROR      = "上次失败原因: %s",
    DBG_NATIVE_HIDDEN   = "AAE: 原生鉴宝者之眼提示已屏蔽",
    DBG_NATIVE_RESTORED = "AAE: 原生鉴宝者之眼提示已恢复",

    ------------------------------------------------------------
    -- 命令帮助
    ------------------------------------------------------------
    CMD_RESETEYE_HELP = "重置鉴宝者之眼按钮位置",
    CMD_MARK_HELP     = "手动记录点位",

    ------------------------------------------------------------
    -- 地图标点诊断（/aaa debug 时显示的原因）
    ------------------------------------------------------------
    MAP_WHY_NO_MODULE   = "地图模块未加载",
    MAP_WHY_DISABLED    = "地图显示已关闭",
    MAP_WHY_CHAR_OFF    = "当前角色已关闭地图显示",
    MAP_WHY_NO_SKILL    = "未学考古技能",
    MAP_WHY_INDOOR      = "不在户外大世界",
    MAP_WHY_POLLING = "轮询中",
    MAP_WHY_OK = "条件全部满足",
    MAP_WHY_PVP         = "位于 PvP 区域",

    ------------------------------------------------------------
    -- 内部错误 / 诊断
    ------------------------------------------------------------
    ERR_OPT_UNKNOWN_CTRL = "设置面板：跳过 %s 个未知控件类型：%s",
    ERR_OPT_PARTIAL      = "设置面板：只收到 %d/%d 个模块设置组，先按现有内容构建。",

    ------------------------------------------------------------
    -- 古物线索：/aaa leadstate 诊断输出
    ------------------------------------------------------------
    LEADS_ST_USAGE1   = "|cffff00用法: /aaa leadstate <古物名称>|r",
    LEADS_ST_USAGE2   = "|c888888支持部分匹配，例如: /aaa leadstate 化石|r",
    LEADS_ST_NO_DATA  = "|cff6666没有扫描到任何古物|r",
    LEADS_ST_NOT_FOUND= "|cff6666没找到名字含「%s」的古物|r",
    LEADS_ST_TOO_MANY = "|cffaa00匹配到 %d 条，请把名字写得更具体|r",
    LEADS_ST_LEAD     = "  |c888888线索:|r     %s",
    LEADS_ST_YES      = "|c2DC50E有|r",
    LEADS_ST_NO       = "|cff6666无|r",
    LEADS_ST_PROGRESS = "  |c888888进度:|r     %d",
    LEADS_ST_DUG      = "  |c888888已挖:|r     %d 次",
    LEADS_ST_REPEAT   = "  |c888888可重复:|r   %s",
    LEADS_ST_REP_YES  = "|c66ccff是|r",
    LEADS_ST_REP_NO   = "|c888888否|r",
    LEADS_ST_LORE     = "  |c888888传说:|r     %d / %d",
    LEADS_ST_ZONE     = "  |c888888区域:|r     %s",
    LEADS_ST_NAME     = "  |c888888名称:|r     %s",
    LEADS_ST_SET      = "  |c888888套装:|r     %s",
    LEADS_ST_NOT_SET  = "（非套装）",
    LEADS_ST_STATE    = "  |c888888→ 状态:|r   |c%s%s|r  (优先级 %d)",
}

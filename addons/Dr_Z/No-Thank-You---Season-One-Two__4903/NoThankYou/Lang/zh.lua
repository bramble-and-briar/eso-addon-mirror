-------------------------------------
-- Chinese localization for No, Thank You --
-------------------------------------

SafeAddString(NOTY_INTERACTION_TAKE,			"拿", 1)
SafeAddString(NOTY_INSECT_BUTTERFLY,			"蝴蝶", 1)
SafeAddString(NOTY_INSECT_TORCHBUG,			"萤火虫", 1)
SafeAddString(NOTY_INSECT_WASP,				"黄蜂", 1)
SafeAddString(NOTY_INSECT_FLESHFLIES,			"肉蝇", 1)
SafeAddString(NOTY_INSECT_DRAGONFLY,			"蜻蜓", 1)
SafeAddString(NOTY_INSECT_NETCHCALF,			"网虫幼体", 1)
SafeAddString(NOTY_INSECT_FETCHERFLY,			"收藏家飞", 1)
SafeAddString(NOTY_INSECT_DOVAH,			"赛斯的多瓦飞", 1)

SafeAddString(NOTY_ENTERING_GROUP_AREA,			"您正在进入组队区域.", 1)
SafeAddString(NOTY_LEAVING_GROUP_AREA,			"您即将离开组队区域.", 1)

SafeAddString(NOTY_RAID_COMPLETE,			" 完全的", 1)
SafeAddString(NOTY_RAID_OTHERS,				"和 <<1>> 其他", 1)

SafeAddString(NOTY_GUILD_INV_OPTION_0,			"显示所有邀请", 1)
SafeAddString(NOTY_GUILD_INV_OPTION_1,			"仅在通知中显示", 1)
SafeAddString(NOTY_GUILD_INV_OPTION_2,			"自动拒绝", 1)

SafeAddString(NOTY_AVA_MODE_OPTION_0,			"不要禁用", 1)
SafeAddString(NOTY_AVA_MODE_OPTION_1,			"聊天消息", 1)
SafeAddString(NOTY_AVA_MODE_OPTION_2,			"禁用", 1)

SafeAddString(NOTY_SOUND_MODE_OPTION_0,			"绝不", 1)
SafeAddString(NOTY_SOUND_MODE_OPTION_1,			"脱离战斗", 1)
SafeAddString(NOTY_SOUND_MODE_OPTION_2,			"在战斗中", 1)
SafeAddString(NOTY_SOUND_MODE_OPTION_3,			"总是", 1)

SafeAddString(NOTY_GALERTS_OPTION_0,			"不要禁用", 1)
SafeAddString(NOTY_GALERTS_OPTION_1,			"聊天消息", 1)
SafeAddString(NOTY_GALERTS_OPTION_2,			"禁用", 1)

SafeAddString(NOTY_RAID_OPTION_0,			"总是", 1)
SafeAddString(NOTY_RAID_OPTION_1,			"从不", 1)


SafeAddString(NOTY_GUILDLEAVE_OPTION_0,			"没有人", 1)
SafeAddString(NOTY_GUILDLEAVE_OPTION_1,			"所有公会", 1)
SafeAddString(NOTY_GUILDLEAVE_OPTION_2,			"指定公会", 1)

SafeAddString(NOTY_MOTD_OPTION_0,			"不要禁用", 1)
SafeAddString(NOTY_MOTD_OPTION_1,			"聊天消息", 1)
SafeAddString(NOTY_MOTD_OPTION_2,			"禁用", 1)

SafeAddString(NOTY_LUAERR_OPTION_0,			"不要禁用", 1)
SafeAddString(NOTY_LUAERR_OPTION_1,			"通知", 1)
SafeAddString(NOTY_LUAERR_OPTION_2,			"聊天消息", 1)

SafeAddString(NOTYOU_LUAERR_MESSAGE,			"发生 Lua 错误", 1)
SafeAddString(NOTYOU_LUAERR_HEADING,			"Lua 错误", 1)
SafeAddString(NOTYOU_LUAERR_SHORT,			"Lua 错误", 1)

SafeAddString(NOTYOU_LUAMEM_MESSAGE,			"附加组件已耗尽所有可用内存", 1)
SafeAddString(NOTYOU_LUAMEM_HEADING,			"Lua内存错误", 1)
SafeAddString(NOTYOU_LUAMEM_SHORT,			"Lua内存错误", 1)


SafeAddString(NOTYOU_AVA_HEADER,			"联盟对抗", 1)
SafeAddString(NOTYOU_AVA,				"通知设置", 1)
SafeAddString(NOTYOU_AVA_TOOLTIP,			"选择你想如何处理联盟战争地点之外的联盟战争消息：\n|cFFFFFF不要禁用|r - 没有变化\n|cFFFFFF消息到聊天|r - 将消息重定向到聊天\n|cFFFFFF禁用|r - 禁用消息", 1)

SafeAddString(NOTYOU_GROUPZONE_HEADER,			"组区", 1)
SafeAddString(NOTYOU_GROUPZONE,				"通知设置", 1)
SafeAddString(NOTYOU_GROUPZONE_TOOLTIP,			"选择您希望如何处理有关进入或离开群组区域的消息：\n|cFFFFFF不要禁用|r - 没有更改\n|cFFFFFF消息到聊天|r - 将消息重定向到聊天\n|cFFFFFF禁用|r - 禁用消息", 1)

SafeAddString(NOTYOU_FRIENDS_HEADER,			"朋友状态消息", 1)
SafeAddString(NOTYOU_FRIENDS_ACTIVITY,			"屏蔽好友登录和退出消息", 1)
SafeAddString(NOTYOU_FRIENDS_ACTIVITY_TOOLTIP,		"好友加入或离开游戏时禁用聊天消息：\n- |cFFFFFF[@username] 以 [name]|r 登录\n- |cFFFFFF[@username] 以 [name]|r 退出", 1)

SafeAddString(NOTYOU_TEXT_ALERTS_HEADER,		"文字通知", 1)
SafeAddString(NOTYOU_MOB_IMMUNE,			"禁用通知 \"目标免疫\"", 1)
SafeAddString(NOTYOU_MOB_IMMUNE_TOOLTIP,		"禁用在 Boss 战中经常出现的通知：\n- |cFFFFFF".. GetErrorString(162) .."|r\n- |cFFFFFF".. GetErrorString(177) .."|r\n- |cFFFFFF" .. GetString("SI_ACTIONRESULT", ACTION_RESULT_MISSING_EMPTY_SOUL_GEM) .. "|r\n- |cFFFFFF" .. GetString("SI_ACTIONRESULT", ACTION_RESULT_IMMUNE) .. "|r", 1)
SafeAddString(NOTYOU_SCREENSHOT,			"禁用通知“已保存截图”", 1)
SafeAddString(NOTYOU_SCREENSHOT_TOOLTIP,		"截屏时禁用通知：\n- |cFFFFFFScreenshot 保存在文件夹中：<路径>|r", 1)
SafeAddString(NOTYOU_ENLIGHTENED,			"禁用发现新地点通知", 1)
SafeAddString(NOTYOU_ENLIGHTENED_TOOLTIP,		"禁用启蒙通知\n- |cFFFFFF您已发现|r", 1)
SafeAddString(NOTYOU_CRAFTRESULT,			"禁用物品制作通知", 1)
SafeAddString(NOTYOU_CRAFTRESULT_TOOLTIP,		"禁用项目创建通知:\n- |cFFFFFF" .. GetString(SI_TRADESKILLRESULT119) .."|r\n- |cFFFFFF" .. GetString(SI_SMITHING_EXTRACTION_FAILED) .."|r\n- |cFFFFFF" .. GetString(SI_SMITHING_DECONSTRUCTION_LEVEL_PENALTY) .. "|r\n- |cFFFFFF" .. GetString(SI_ALCHEMY_NO_YIELD) .. "|r\n- |cFFFFFF" .. GetString(SI_ENCHANT_NO_YIELD) .. "|r", 1)
SafeAddString(NOTYOU_REPAIR,				"禁用修复通知", 1)
SafeAddString(NOTYOU_REPAIR_TOOLTIP,			"禁用修复通知：\n- |cFFFFFF<Item> 修复|r", 1)
SafeAddString(NOTYOU_ALERT_THROTTLING,			"相同通知之间的延迟。", 1)
SafeAddString(NOTYOU_ALERT_THROTTLING_TOOLTIP,		"仅在选定的秒数后显示相同的通知.", 1)

SafeAddString(NOTYOU_SOUND_HEADER,			"声音通知", 1)
SafeAddString(NOTYOU_ULTISOUND,				"静音终极技能准备声音", 1)
SafeAddString(NOTYOU_ULTISOUND_TOOLTIP,			"选择何时关闭终极就绪声音.", 1)

SafeAddString(NOTYOU_MARKET_ADS,			"禁用皇冠商店优惠", 1)
SafeAddString(NOTYOU_MARKET_ADS_TOOLTIP,		"禁用登录时出现的皇冠商店优惠.", 1)

SafeAddString(NOTYOU_MAIL_HEADER,			"删除消息对话框", 1)
SafeAddString(NOTYOU_MAIL,				"禁用“删除邮件”对话框", 1)
SafeAddString(NOTYOU_MAIL_TOOLTIP,			"删除电子邮件时禁用确认。", 1)

SafeAddString(NOTYOU_FAST_TRAVEL_HEADER,		"快速旅行", 1)
SafeAddString(NOTYOU_FAST_TRAVEL_WAYSHRINE,		"使用传送神龛时跳过确认", 1)
SafeAddString(NOTYOU_FAST_TRAVEL_WAYSHRINE_TOOLTIP,	"在传送神龛处选择目的地后立即旅行。", 1)
SafeAddString(NOTYOU_FAST_TRAVEL_RECALL,		"未使用传送神龛时跳过确认", 1)
SafeAddString(NOTYOU_FAST_TRAVEL_RECALL_TOOLTIP,	"在传送神龛之外选择目的地后立即旅行。仍需支付正常的金币费用。", 1)
SafeAddString(NOTYOU_FAST_TRAVEL_HOUSE,			"传送至拥有的住宅", 1)
SafeAddString(NOTYOU_FAST_TRAVEL_HOUSE_TOOLTIP,		"保留通常的室内或室外选项，或直接传送至所拥有住宅的室内或室外。", 1)
SafeAddString(NOTYOU_FAST_TRAVEL_HOUSE_NORMAL,		"正常", 1)
SafeAddString(NOTYOU_FAST_TRAVEL_HOUSE_INSIDE,		"仅室内", 1)
SafeAddString(NOTYOU_FAST_TRAVEL_HOUSE_OUTSIDE,		"仅室外", 1)

SafeAddString(NOTYOU_FENCE_HEADER,			"赃物买主", 1)
SafeAddString(NOTYOU_FENCE,				"删除对话框“无法从围栏回购”", 1)
SafeAddString(NOTYOU_FENCE_TOOLTIP,			"向赃物买家出售稀有物品时禁用确认.", 1)

SafeAddString(NOTYOU_GROUPS_HEADER,			"小组对话", 1)
SafeAddString(NOTYOU_GROUPS_DISBAND,			"禁用对话框 \"离开群组\"", 1)
SafeAddString(NOTYOU_GROUPS_DISBAND_TOOLTIP,		"离开群组时禁用确认.", 1)
SafeAddString(NOTYOU_GROUPS_LARGE,			"移除大型队伍“对话框和聊天消息”", 1)
SafeAddString(NOTYOU_GROUPS_LARGE_TOOLTIP,		"开启时跳过大型队伍确认对话框，并隐藏队伍变为大型或小型队伍时的聊天消息。对队长和队员均生效。关闭时保留游戏正常行为。", 1)

SafeAddString(NOTYOU_CRAFT_HEADER,			"工艺对话", 1)
SafeAddString(NOTYOU_CRAFT,				"禁用对话框“尝试改进项目\"", 1)
SafeAddString(NOTYOU_CRAFT_TOOLTIP,			"尝试升级设备时禁用确认.", 1)

SafeAddString(NOTYOU_CHAMELEON_HEADER,			"皇冠风格石", 1)
SafeAddString(NOTYOU_CHAMELEON,				"取消选中皇冠风格是", 1)
SafeAddString(NOTYOU_CHAMELEON_TOOLTIP,			"如果您没有，请取消选中装备制作窗口中的皇冠风格石。.", 1)

SafeAddString(NOTYOU_CHAT_HEADER,			"聊天图标", 1)
SafeAddString(NOTYOU_CHAT,				"隐藏在线好友图标", 1)
SafeAddString(NOTYOU_CHAT_TOOLTIP,			"启用隐藏聊天窗口顶部的在线好友图标。", 1)

SafeAddString(NOTYOU_RETICLE_HEADER,			"目标", 1)
SafeAddString(NOTYOU_RETICLE_TAKE,			"禁用与昆虫互动", 1)
SafeAddString(NOTYOU_RETICLE_TAKE_TOOLTIP,		"禁用与蝴蝶、苍蝇等的交互。", 1)
SafeAddString(NOTYOU_EMPTY_INTERACT,			"禁用空容器互动", 1)
SafeAddString(NOTYOU_EMPTY_INTERACT_TOOLTIP,		"容器为空时禁止互动.", 1)

SafeAddString(NOTYOU_NOWRITQUESTS,			"禁用自动显示大师命令任务", 1)
SafeAddString(NOTYOU_NOWRITQUESTS_TOOLTIP,		"不要在战利品大师命令时自动显示大师命令任务", 1)

SafeAddString(NOTYOU_NOREPORTONITEMS,			"除去项目 \"得到帮助\" 从主题的上下文菜单中", 1)
SafeAddString(NOTYOU_NOREPORTONITEMS_TOOLTIP,		"除去项目 \"得到帮助\" 从主题的上下文菜单中.", 1)

SafeAddString(NOTYOU_NOBINDALERT,			"装备可绑定物品时不通知", 1)
SafeAddString(NOTYOU_NOBINDALERT_TOOLTIP,		"装备绑定在装备上的物品时禁用确认.", 1)

SafeAddString(NOTYOU_NOPORTONLEADER,			"禁用移动到组长对话框", 1)
SafeAddString(NOTYOU_NOPORTONLEADER_TOOLTIP,		"禁用提示您移动到组长的对话.", 1)

SafeAddString(NOTY_NOPORTONLEADER_0,			"绝不", 1)
SafeAddString(NOTY_NOPORTONLEADER_1,			"当目的地不可用时", 1)
SafeAddString(NOTY_NOPORTONLEADER_2,			"总是", 1)





SafeAddString(NOTYOU_GUILDS_HEADER,			"公会邀请函", 1)
SafeAddString(NOTYOU_GUILDS,				"将“公会邀请”设为...", 1)
SafeAddString(NOTYOU_GUILDS_TOOLTIP,			"正常显示公会邀请、仅在通知中显示，或自动拒绝新收到和待处理的邀请。", 1)
SafeAddString(NOTYOU_GUILDSAPP,				"隐藏公会申请通知", 1)
SafeAddString(NOTYOU_GUILDSAPP_TOOLTIP,			"隐藏公会申请通知。", 1)

SafeAddString(NOTYOU_GROSTER_HEADER,			"公会通告", 1)
SafeAddString(NOTYOU_GROSTER_HEADER_TOOLTIP,		"选择如何处理公会通知.", 1)
SafeAddString(NOTYOU_GROSTER,				"关机设置", 1)
SafeAddString(NOTYOU_GROSTER_TOOLTIP,			"选择, 如何处理公会通知:\n|cFFFFFF不要禁用|r - 没有变化\n|cFFFFFF聊天消息|r - 将通知重定向到聊天\n|cFFFFFF禁用|r - 禁用通知", 1)

SafeAddString(NOTYOU_RAIDSCORE_HEADER,			"突袭结果通知", 1)
SafeAddString(NOTYOU_RAIDSCORE_HEADER_TOOLTIP,		"选择您希望如何处理突袭结果通知.", 1)
SafeAddString(NOTYOU_RAIDSCORE_ONLYFOR,			"显示结果:", 1)
SafeAddString(NOTYOU_RAIDSCORE_ONLYFOR_TOOLTIP,		"选择何时显示试炼分数通知：\n|cFFFFFF总是|r - 保留通知\n|cFFFFFF从不|r - 屏蔽所有试炼分数通知", 1)
SafeAddString(NOTYOU_RAIDSCORE_REDIRECT,		"将通知重定向到聊天", 1)

SafeAddString(NOTYOU_MOTD_HEADER,			"\"当天的消息\" 公会", 1)
SafeAddString(NOTYOU_MOTD_HEADER_TOOLTIP,		"选择您希望如何处理公会日消息.", 1)
SafeAddString(NOTYOU_MOTD_BLOCK,			"关机设置", 1)
SafeAddString(NOTYOU_MOTD_BLOCK_TOOLTIP,		"选择您希望如何处理公会日消息:\n|cFFFFFF不要禁用|r - 没有变化\n|cFFFFFF聊天消息|r - 将消息重定向到聊天\n|cFFFFFF禁用|r - 禁用消息", 1)

SafeAddString(NOTYOU_GUILDLEAVE_HEADER,			"公会退出键", 1)
SafeAddString(NOTYOU_GUILDLEAVE_HEADER_TOOLTIP,		"选择您希望如何自定义退出公会热键的显示方式", 1)
SafeAddString(NOTYOU_GUILDLEAVE_BLOCK,			"禁用", 1)
SafeAddString(NOTYOU_GUILDLEAVE_BLOCK_TOOLTIP,		"选择您希望如何自定义退出公会热键的显示方式:\n|cFFFFFF没有人|r - 没有变化\n|cFFFFFF所有公会|r - 禁用所有公会\n|cFFFFFF指定公会|r - 选择要禁用密钥的公会", 1)

SafeAddString(NOTYOU_OWNED_HOUSES,			"隐藏“已拥有住宅”", 2)
SafeAddString(NOTYOU_OWNED_HOUSES_TOOLTIP,		"在泰姆瑞尔和区域地图上隐藏已拥有住宅，包括主要住宅和已拥有的收藏住宅。", 2)
SafeAddString(NOTYOU_UNOWNED_HOUSES,			"隐藏“未拥有住宅”", 2)
SafeAddString(NOTYOU_UNOWNED_HOUSES_TOOLTIP,		"在泰姆瑞尔和区域地图上隐藏未拥有住宅，包括未拥有的收藏住宅。", 2)

SafeAddString(NOTYOU_CAMERA_HEADER,			"相机和互动", 1)
SafeAddString(NOTYOU_CAMERA_INTERRUPT,			"不要打断互动", 1)
SafeAddString(NOTYOU_CAMERA_INTERRUPT_TOOLTIP,		"不要打断互动 (采集资源、钓鱼等.), 当您打开地图、库存或其他窗口时.", 1)
SafeAddString(NOTYOU_CAMERA_ROTATE,			"不要旋转相机", 1)
SafeAddString(NOTYOU_CAMERA_ROTATE_TOOLTIP,		"打开地图、库存或其他窗口时不要旋转相机.", 1)
SafeAddString(NOTYOU_CAMERA_ROTATE_STATS,		"显示状态时不要旋转游戏镜头", 1)
SafeAddString(NOTYOU_CAMERA_ROTATE_STATS_TOOLTIP,	"显示状态时不要旋转游戏镜头. 如果您打开此功能，您将无法通过 ESO 功能更改状态窗口中的服装.", 1)
SafeAddString(NOTYOU_CAMERA_ROTATE_INV,			"显示库存时不要旋转游戏镜头", 1)
SafeAddString(NOTYOU_CAMERA_ROTATE_INV_TOOLTIP,		"显示库存时不要旋转游戏摄像机。 如果您打开此功能，您将无法通过 ESO 功能预览任何项目.", 1)
SafeAddString(NOTYOU_CAMERA_ROTATE_GAME_MENU,		"在“游戏主菜单”中不旋转镜头", 1)
SafeAddString(NOTYOU_CAMERA_ROTATE_GAME_MENU_TOOLTIP,	"在游戏主菜单中停止镜头旋转。", 1)

SafeAddString(NOTYOU_AUTOLOOTITEMS_HEADER,		"自动拾取", 1)
SafeAddString(NOTYOU_AUTOLOOTITEMS,			"自动从容器中拾取", 1)
SafeAddString(NOTYOU_AUTOLOOTITEMS_TOOLTIP,		"如果启用了自动拾取，则自动从容器中拾取物品。 如果启用了适当的设置，被盗物品会自动从容器中拾取.", 1)

SafeAddString(NOTYOU_NOLOREREADER,			"不要阅读找到的书籍", 1)
SafeAddString(NOTYOU_NOLOREREADER_TOOLTIP,		"如果您不在图书馆，请勿展示您刚刚找到的书籍.", 1)

SafeAddString(NOTYOU_NOLOREDISCOVERIES,			"禁用消息“找到知识书\"", 1)
SafeAddString(NOTYOU_NOLOREDISCOVERIES_TOOLTIP,		"选择您希望如何处理有关已找到的知识书籍的消息:\n|cFFFFFF不要禁用|r - 没有变化\n|cFFFFFF聊天消息|r - 将消息重定向到聊天\n|cFFFFFF禁用|r - 禁用消息", 1)

SafeAddString(NOTYOU_NOSKILLSPROGRESS,			"禁用消息“技能升级到等级 X”", 1)
SafeAddString(NOTYOU_NOSKILLSPROGRESS_TOOLTIP,		"选择您希望如何处理技能提升消息:\n|cFFFFFF不要禁用|r - 没有变化\n|cFFFFFF聊天消息|r - 将消息重定向到聊天\n|cFFFFFF禁用|r - 屏蔽消息", 1)

SafeAddString(NOTYOU_HOME_TOURS_HEADER,			"住宅巡览", 1)
SafeAddString(NOTYOU_HOME_TOURS_NOTIF,			"屏蔽住宅巡览推荐通知", 1)
SafeAddString(NOTYOU_HOME_TOURS_NOTIF_TOOLTIP,		"开启后，阻止推荐通知窗口弹出。", 1)

SafeAddString(NOTYOU_NOCRAFTBAG_NOTIF,			"禁用移动到生产背包的通知", 1)
SafeAddString(NOTYOU_NOCRAFTBAG_NOTIF_TOOLTIP,		"不要通知您的物品已移至生产背包.", 1)

SafeAddString(NOTYOU_NOCHATAUTOCOMPLETE,		"在聊天中禁用自动完成", 1)
SafeAddString(NOTYOU_NOCHATAUTOCOMPLETE_TOOLTIP,	"禁用聊天命令的自动完成，例如启用表情和切换频道.", 1)

SafeAddString(NOTYOU_NOCHATDISABLE,			"在交易中心禁用聊天最小化", 1)
SafeAddString(NOTYOU_NOCHATDISABLE_TOOLTIP,		"将禁用交易场所场景中的聊天最小化", 1)

SafeAddString(NOTYOU_LUA_HEADER,			"Lua 错误", 1)
SafeAddString(NOTYOU_LUA_MEMORY,			"重定向 Lua 错误", 1)
SafeAddString(NOTYOU_LUA_MEMORY_TOOLTIP,		"将 Lua 错误显示为通知而不是弹出对话框.", 1)
SafeAddString(NOTYOU_LUA_ERROR,				"重定向 Lua 错误", 1)
SafeAddString(NOTYOU_LUA_ERROR_TOOLTIP,			"将 Lua 错误显示为通知而不是弹出对话框.", 1)

SafeAddString(NOTYOU_RAIDSCORE_ENDLESS,			"显示无尽档案塔通知", 1)
SafeAddString(NOTYOU_RAIDSCORE_SOUND,			"启用通知音效", 1)
SafeAddString(NOTYOU_RAIDSCORE_SOUND_TOOLTIP,		"开启或关闭所有使用 NEW_NOTIFICATION 的通知音效。", 1)



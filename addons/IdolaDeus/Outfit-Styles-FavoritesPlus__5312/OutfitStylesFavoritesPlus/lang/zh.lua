-- lang/zh.lua
-- Simplified Chinese string overrides.
-- Returns immediately for non-Chinese clients — SafeAddString is never called,
-- so the English defaults set by ZO_CreateStringId remain in effect.

if GetCVar("language.2") ~= "zh" then return end

local SAS = SafeAddString

-- Core favorites
SAS(SI_OSFP_SHOW_FAVORITES,          "显示收藏", 1)
SAS(SI_OSFP_ADD_FAVORITE,            "添加到收藏", 1)
SAS(SI_OSFP_REMOVE_FAVORITE,         "取消收藏", 1)

-- Tag filter dropdown
SAS(SI_OSFP_TAG_FILTER_ALL_FMT,      "全部收藏 (<<1>>)", 1)
SAS(SI_OSFP_TAG_FILTER_UNTAGGED_FMT, "未分组 (<<1>>)", 1)
SAS(SI_OSFP_TAG_FILTER_ITEM_FMT,     "<<1>> (<<2>>)", 1)

-- Toolbar & Tag management
SAS(SI_OSFP_TAG_MANAGE,              "标签管理", 1)
SAS(SI_OSFP_NEW_TAG_MENU,            "+ 新建标签...", 1)
SAS(SI_OSFP_RENAME_CURRENT_TAG,      "重命名「<<1>>」...", 1)
SAS(SI_OSFP_DELETE_CURRENT_TAG,      "删除「<<1>>」", 1)
SAS(SI_OSFP_RENAME_TAG_PICK,         "重命名标签...", 1)
SAS(SI_OSFP_DELETE_TAG_PICK,         "删除标签...", 1)

-- Context menu quick tags
SAS(SI_OSFP_CONTEXT_TAG_ASSIGNED,    "√ 标签：<<1>>", 1)
SAS(SI_OSFP_CONTEXT_TAG_UNASSIGNED,  "+ 标签：<<1>>", 1)
SAS(SI_OSFP_MORE_TAGS_MENU,          "更多标签...", 1)

-- Batch Edit mode
SAS(SI_OSFP_BATCH_EDIT,              "批量编辑", 1)
SAS(SI_OSFP_BATCH_DONE,              "退出批量", 1)
SAS(SI_OSFP_BATCH_SELECTED_COUNT,    "已选：<<1>> 项", 1)
SAS(SI_OSFP_BATCH_SELECT_ALL,        "全选", 1)
SAS(SI_OSFP_BATCH_CLEAR,             "清空", 1)
SAS(SI_OSFP_BATCH_FAVS_BTN,          "收藏...", 1)
SAS(SI_OSFP_BATCH_TAGS_BTN,          "标签...", 1)
SAS(SI_OSFP_BATCH_ADD_FAVORITES,     "批量添加到收藏", 1)
SAS(SI_OSFP_BATCH_REMOVE_FAVORITES,  "批量取消收藏", 1)
SAS(SI_OSFP_BATCH_NEW_TAG,           "+ 新建标签并应用...", 1)
SAS(SI_OSFP_BATCH_ADD_TAG_FMT,       "+ 添加标签：<<1>>", 1)
SAS(SI_OSFP_BATCH_REMOVE_TAG_FMT,    "- 移除标签：<<1>>", 1)

-- Dialogs
SAS(SI_OSFP_DIALOG_CREATE_TAG_TITLE, "新建自定义标签", 1)
SAS(SI_OSFP_DIALOG_CREATE_TAG_TEXT,  "请输入新标签名称：", 1)
SAS(SI_OSFP_DIALOG_RENAME_TAG_TITLE, "重命名标签", 1)
SAS(SI_OSFP_DIALOG_RENAME_TAG_TEXT,  "请输入「<<1>>」的新名称：", 1)
SAS(SI_OSFP_DIALOG_DELETE_TAG_TITLE, "删除标签", 1)
SAS(SI_OSFP_DIALOG_DELETE_TAG_TEXT,  "确定要删除标签「<<1>>」吗？已收藏的样式不会被取消收藏。", 1)

-- Tooltips
SAS(SI_OSFP_TOOLTIP_TAGS,              "标签：<<1>>", 1)
SAS(SI_OSFP_TOOLTIP_FAVORITE_UNTAGGED, "已收藏（未分组）", 1)
SAS(SI_OSFP_TOOLTIP_BATCH_HINT,        "左键点击选择 / 取消选择", 1)

-- Profiles
SAS(SI_OSFP_DEFAULT_PROFILE_NAME,         "默认配置", 1)
SAS(SI_OSFP_PROFILE_BTN,                  "配置切换", 1)
SAS(SI_OSFP_PROFILE_TOOLTIP,              "当前配置：<<1>>", 1)
SAS(SI_OSFP_PROFILE_ITEM_ACTIVE,          "√ <<1>> (<<2>>)", 1)
SAS(SI_OSFP_PROFILE_ITEM_INACTIVE,        "    <<1>> (<<2>>)", 1)
SAS(SI_OSFP_PROFILE_NEW_MENU,             "+ 新建空白配置...", 1)
SAS(SI_OSFP_PROFILE_DUPLICATE_MENU,       "+ 复制当前配置为...", 1)
SAS(SI_OSFP_PROFILE_RENAME_MENU,          "重命名「<<1>>」...", 1)
SAS(SI_OSFP_PROFILE_DELETE_MENU,          "删除「<<1>>」", 1)
SAS(SI_OSFP_PROFILE_SAVE_DEFAULT_MENU,    "保存当前配置到「<<1>>」...", 1)
SAS(SI_OSFP_PROFILE_RESTORE_BUILTIN_MENU, "用初始预设覆盖「<<1>>」...", 1)
SAS(SI_OSFP_DIALOG_CREATE_PROFILE_TITLE,  "新建收藏配置", 1)
SAS(SI_OSFP_DIALOG_CREATE_PROFILE_TEXT,   "请输入新配置的名称：", 1)
SAS(SI_OSFP_DIALOG_DUP_PROFILE_TITLE,     "复制当前配置", 1)
SAS(SI_OSFP_DIALOG_DUP_PROFILE_TEXT,      "请输入「<<1>>」副本的新名称：", 1)
SAS(SI_OSFP_DIALOG_RENAME_PROFILE_TITLE,  "重命名配置", 1)
SAS(SI_OSFP_DIALOG_RENAME_PROFILE_TEXT,   "请输入配置「<<1>>」的新名称：", 1)
SAS(SI_OSFP_DIALOG_DELETE_PROFILE_TITLE,  "删除配置", 1)
SAS(SI_OSFP_DIALOG_DELETE_PROFILE_TEXT,   "确定要永久删除配置「<<1>>」及其所有收藏和标签吗？", 1)
SAS(SI_OSFP_DIALOG_SAVE_DEFAULT_TITLE,    "保存到默认配置", 1)
SAS(SI_OSFP_DIALOG_SAVE_DEFAULT_TEXT,     "确定要用当前配置「<<1>>」覆盖保存到「<<2>>」吗？", 1)
SAS(SI_OSFP_DIALOG_RESTORE_BUILTIN_TITLE, "还原为初始预设", 1)
SAS(SI_OSFP_DIALOG_RESTORE_BUILTIN_TEXT,  "确定要用插件内置的初始预设覆盖「<<1>>」并加载吗？「<<1>>」当前的更改将被覆盖，其他配置不受影响。", 1)

-- Built-in preset tag names (localized)
SAS(SI_OSFP_PRESET_TAG_VFX,             "特效", 1)
SAS(SI_OSFP_PRESET_TAG_MEME,            "梗&纪念", 1)
SAS(SI_OSFP_PRESET_TAG_HIDDEN_SHEATHED, "收起时隐藏", 1)

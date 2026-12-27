-- Bilingual localization. All game-provided item names and dialogue remain untouched.
local A = CZNPCSubtitles
local english = {
    ["智能头顶定位（实验）"] = "Smart overhead (experimental)",
    ["准星上方气泡"] = "Above-crosshair bubble",
    ["固定屏幕字幕"] = "Fixed screen subtitles",
    ["总开关"] = "General",
    ["启用 NPC 字幕"] = "Enable NPC subtitles",
    ["关闭后立即隐藏全部字幕，不影响游戏原生聊天或字幕。"] = "Immediately hides all addon subtitles when disabled, without affecting native chat or subtitles.",
    ["字幕显示模式"] = "Subtitle display mode",
    ["智能模式使用游戏可公开读取的 NPC 坐标；没有坐标时尝试准星气泡与固定字幕。准星模式不是实际空间跟踪。"] = "Smart mode uses NPC coordinates exposed by the game. Without coordinates, it tries crosshair bubbles and then fixed subtitles. Crosshair mode is not true positional tracking.",
    ["无法定位时显示浮动字幕"] = "Show floating subtitles if positioning fails",
    ["建议开启，不能定位的说话者也能显示独立字幕。"] = "Recommended so speakers who cannot be located can still display separate subtitles.",
    ["智能模式允许准星近似气泡"] = "Allow approximate crosshair bubbles in Smart mode",
    ["准星正对且名称匹配的 NPC 未返回世界坐标时，在准星上方显示；不是真实头顶位置。"] = "Display above the crosshair if a matching NPC is targeted but world coordinates are unavailable. This is not a true overhead position.",
    ["智能头顶定位为实验功能，ESO 可能不向插件提供 NPC 坐标。PvP 地图不执行头顶定位。普通玩家聊天不会被复制。原生字幕和聊天设置保持不变。"] = "Smart overhead positioning is experimental; ESO may not expose NPC coordinates. Overhead positioning is disabled in PvP areas. Player chat is not copied. Native subtitle and chat settings are unchanged.",
    ["显示哪些对白"] = "Dialogue Filters",
    ["普通 NPC 对白"] = "Regular NPC dialogue",
    ["包含无法判定具体类型的游戏对白。"] = "Includes game dialogue that cannot be classified more specifically.",
    ["可识别同伴对白"] = "Identifiable companion dialogue",
    ["仅在游戏提供的同伴标签与说话者姓名匹配时能单独过滤。"] = "Can be filtered separately only when a companion unit tag provided by the game matches the speaker name.",
    ["可识别 Boss 对白"] = "Identifiable boss dialogue",
    ["仅在游戏提供的 Boss 标签与说话者姓名匹配时能单独过滤。"] = "Can be filtered separately only when a boss unit tag provided by the game matches the speaker name.",
    ["NPC 动作文字"] = "NPC emotes",
    ["显示怪物表情、动作提示类文字。"] = "Show monster emotes and action text.",
    ["显示主动交互对话"] = "Show interactive dialogue",
    ["与 NPC 主动对话时，也尝试获取交互文字；可能和任务对话界面重复。"] = "Also attempt to capture text when talking directly to NPCs. May duplicate the quest dialogue window.",
    ["战斗中显示字幕"] = "Show subtitles during combat",
    ["关闭后战斗期间不接收 / 显示字幕。"] = "When disabled, subtitles are not received or displayed during combat.",
    ["监听 NPC 聊天频道"] = "Listen to NPC chat channels",
    ["接收游戏原生 NPC 的说话、喊叫和低语事件。"] = "Receive native NPC say, yell and whisper events.",
    ["监听原生 NPC 字幕事件"] = "Listen to native NPC subtitle events",
    ["接收独立字幕通知，和 NPC 聊天频道重复的句子会合并。"] = "Receive separate subtitle notifications. Duplicate lines from NPC chat are merged.",
    ["气泡外观"] = "Bubble Appearance",
    ["显示说话者姓名"] = "Show speaker name",
    ["在对白上方显示 NPC 名称。"] = "Display the NPC name above the dialogue.",
    ["显示气泡背景"] = "Show bubble background",
    ["关闭后只显示带阴影的文字。"] = "When disabled, only shadowed text is shown.",
    ["字体大小"] = "Font size",
    ["单位为游戏 UI 像素。"] = "Measured in game UI pixels.",
    ["字幕宽度自动适应"] = "Adaptive subtitle width",
    ["短句自动收窄；长句适度扩宽并换行。极长对白按屏幕空间分页。"] = "Short lines use a narrower bubble; longer lines expand moderately and wrap. Extremely long dialogue is paginated to fit the screen.",
    ["气泡参考宽度"] = "Preferred bubble width",
    ["自动适应时作为参考宽度；关闭后使用指定宽度。文字始终换行。"] = "Acts as a reference when adaptive width is enabled. Otherwise the specified width is used. Text always wraps.",
    ["背景不透明度"] = "Background opacity",
    ["数值越高，背景越深。"] = "Higher values make the background darker.",
    ["字幕字体颜色（自定义）"] = "Subtitle text color",
    ["NPC 姓名字体颜色（自定义）"] = "NPC name color",
    ["同时显示的对白数量"] = "Maximum simultaneous dialogues",
    ["最多四条；同一个说话者的新句替换旧句。"] = "Up to four. A new line from the same speaker replaces the previous line.",
    ["消失时淡出"] = "Fade out",
    ["对白在最后约 0.7 秒渐隐。"] = "Dialogue fades out during the last approximately 0.7 seconds.",
    ["最短显示时间（秒）"] = "Minimum display time (seconds)",
    ["短句最少保留多少秒。"] = "Minimum time that short lines stay visible.",
    ["最长显示时间（秒）"] = "Maximum display time (seconds)",
    ["长句最多保留多少秒。"] = "Maximum display time for a long line.",
    ["每秒阅读字符数"] = "Reading speed (characters per second)",
    ["越低则长句显示越久。"] = "Lower values keep long lines visible for longer.",
    ["位置调整"] = "Position",
    ["点击下方按钮，拖动带蓝边的示例字幕到任意位置，然后点击保存并锁定。拖动时会切换为固定屏幕字幕模式；智能模式也会将此位置用于备用字幕。"] = "Click the button below, drag the blue-bordered sample subtitle anywhere, then save and lock it. Dragging switches to fixed-screen subtitles. Smart mode also uses this position for fallback subtitles.",
    ["拖动字幕位置 / 锁定位置"] = "Move / lock subtitle position",
    ["显示可用鼠标拖动的定位框，再按一次或点击框内保存并锁定。"] = "Show a movable position editor. Click again or select Save & Lock inside the box.",
    ["水平居中"] = "Center horizontally",
    ["垂直居中"] = "Center vertically",
    ["水平 + 垂直居中"] = "Center horizontally & vertically",
    ["实验性头顶高度（厘米）"] = "Experimental head height (cm)",
    ["通用模型的近似头部高度，巨型 Boss 可能需要手动调高。"] = "Approximate head height for generic models. Large bosses may need a higher value.",
    ["准星气泡向上距离"] = "Crosshair bubble offset",
    ["调整准星上方的气泡高度。"] = "Adjust the bubble height above the crosshair.",
    ["预览当前气泡"] = "Preview current bubble",
    ["显示 8 秒示例字幕，实际对白来自游戏。"] = "Display an eight-second sample. Actual dialogue comes from the game.",
    ["清空当前字幕"] = "Clear current subtitles",
    ["查看定位统计"] = "View positioning statistics",
    ["聊天框将显示本次登录以来的三种显示方式次数。"] = "Shows the count for each of the three display methods since login in chat.",
    ["快捷指令：/cznpc 打开设置；/cznpc move 拖动；/cznpc lock 保存；/cznpc toggle 开关；/cznpc preview 预览。"] = "Commands: /cznpc (settings); /cznpc move (drag); /cznpc lock (save); /cznpc toggle (enable/disable); /cznpc preview (preview).",
    ["|cC9E9FF[CZ NPC字幕助手]|r 未找到 LibAddonMenu-2.0。请安装依赖，或使用 /cznpc on、off、preview、smart、reticle、screen、status 指令。"] = "|cC9E9FF[CZ NPC Subtitles]|r LibAddonMenu-2.0 not found. Install it or use /cznpc on, off, preview, smart, reticle, screen, status.",
    ["CZ NPC字幕助手"] = "CZ NPC Subtitles",
    ["|cC9E9FF[CZ NPC字幕助手]|r "] = "|cC9E9FF[CZ NPC Subtitles]|r ",
    ["CZ NPC字幕助手 · 拖动此框"] = "CZ NPC Subtitles · Drag here",
    ["用鼠标拖动字幕到你喜欢的位置。完成后点击锁定位置。"] = "Drag this subtitle to your preferred position, then click Save & Lock.",
    ["保存并锁定"] = "Save & Lock",
    ["拖动带蓝色边框的字幕框，完成后点击保存并锁定。"] = "Drag the blue-bordered subtitle box, then click Save & Lock.",
    ["字幕位置已保存。"] = "Subtitle position saved.",
    ["请先开启 NPC 字幕。"] = "Please enable NPC subtitles first.",
    ["字幕预览 · 固定位置"] = "Subtitle preview · Fixed position",
    ["欢迎来到泰姆瑞尔！这里是 NPC 对话字幕的显示效果。较长的文字将自动换行，字幕框会自动调整高度。"] = "Welcome to Tamriel! This is what NPC dialogue subtitles look like. Longer text automatically wraps, and the subtitle box adjusts its height.",
    ["当前："] = "Status: ",
    ["已开启"] = "Enabled",
    ["已关闭"] = "Disabled",
    [" | 收到对白 "] = " | Dialogue received: ",
    [" | 头顶定位 "] = " | Overhead: ",
    [" | 准星气泡 "] = " | Crosshair: ",
    [" | 固定字幕 "] = " | Fixed subtitles: ",
    ["模式已切换："] = "Mode changed to: ",
    ["请安装 LibAddonMenu-2.0；/cznpc on|off|toggle|move|lock|preview|status"] = "Install LibAddonMenu-2.0; /cznpc on|off|toggle|move|lock|preview|status",
    ["命令：/cznpc [on|off|toggle|move|lock|center|smart|reticle|screen|preview|status|clear]"] = "Commands: /cznpc [on|off|toggle|move|lock|center|smart|reticle|screen|preview|status|clear]",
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
    self.title = self.L("CZ NPC字幕助手")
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

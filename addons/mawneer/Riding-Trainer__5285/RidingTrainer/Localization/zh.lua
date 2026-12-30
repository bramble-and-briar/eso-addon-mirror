-- Chinese. Full-width punctuation and no space around values, as in the game's own texts.

if GetCVar("language.2") ~= "zh" then return end
local T = RidingTrainer.Text

-- Banner and login alert
T.banner = "骑术课程准备完毕：<<1>>"
T.preview = "骑术课程准备完毕（预览）"
T.fromTo = "从<<1>>到<<2>>"
T.bring = "请携带<<1>>（现有<<2>>）"
T.alertThis = "该角色的骑术课程准备完毕"
T.alertAlso = "其他准备完毕的角色：<<1>>"
T.alertOther = "另一个角色的骑术课程准备完毕"
T.alertOthers = "另外<<1>>个角色的骑术课程准备完毕"
T.comma = "、"
T.listEnd = "<<1>>和<<2>>"
T.more = "另外<<1>>个"

-- Chat
T.gold = "<<1>>金币"
T.trained = "<<1>> <<2>>，花费<<3>>。<<4>>。"
T.lessonsLeft = "还剩<<1>>节课程"
T.fullyTrained = "该角色的骑术技能已全部升级到上限"
T.bankTook = "已从银行取出<<1>>，用于骑术课程。"
T.bankShort = "其余课程还需要<<1>>。"
T.bankEmpty = "银行里没有金币用于骑术课程：还缺<<1>>。"
T.bankClosed = "银行已关闭，未能取出用于骑术课程的<<1>>。"

-- /ridetrain
T.character = "<<1>>：<<2>>。<<3>>（<<4>>），<<5>>。"
T.readyNow = "课程准备完毕"
T.trainedToday = "今日已训练"
T.unknown = "<<1>>：暂无数据，请用该角色登录一次。"
T.charactersDone = "<<1>>个角色的骑术技能已全部升级到上限。"

-- Settings. A dropdown shows about 10 of these characters.
T.setFirst = "首先训练"
T.setFirstTip = "该技能训练到上限后，再训练下一项。"
T.setSecond = "其次训练"
T.setSecondTip = "该技能训练到上限后，再训练最后一项。"
T.setGold = "离开银行时携带的金币"
T.setGoldTip = "只取出角色缺少的金币。插件绝不会把金币存入银行。"
T.setGoldAll = "全部剩余课程"
T.setGoldOne = "一节课程"
T.setGoldNone = "不携带金币"
T.setAlert = "登录提醒"
T.setAlertTip = "登录时在屏幕中央显示哪些角色的骑术课程准备完毕。不影响横幅。"
T.setBanner = "显示横幅"
T.setBannerTip = "角色完成训练前一直显示在屏幕上的一行文字。"
T.setCombat = "战斗中隐藏横幅"
T.setCombatTip = "战斗结束后横幅会重新显示。"
T.setX = "横幅左右位置（%）"
T.setXTip = "0为屏幕左边缘，50为中间，100为右边缘。打开这些设置时会显示横幅。"
T.setY = "横幅上下位置（%）"
T.setYTip = "0为屏幕顶部，位于罗盘上方，100为底部。打开这些设置时会显示横幅。"

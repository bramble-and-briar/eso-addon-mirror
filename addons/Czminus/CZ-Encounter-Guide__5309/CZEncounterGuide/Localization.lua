CZEncounterGuide = { name = "CZEncounterGuide", version = "1.1.0", sceneName = "CZEncounterGuideScene" }
local A = CZEncounterGuide
A.strings = {
  mechanicsShort={"Mechanics","机制"},lootShort={"Rewards","奖励"},stylesShort={"Styles","图纸"},notesShort={"Notes","笔记"},
  title={"CZ Encounter Guide","CZ 副本攻略助手"},
  donation={"Guides are updated regularly. Send corrections, additions or optional in-game Gold by mail to @CZminus (PC NA).","攻略会持续更新。勘误、补充或自愿赠送游戏金币，请在游戏内寄信给 @CZminus（PC 美服）。"},
  oneMode={"Single difficulty","单一难度"},soloTitle={"Solo variant  ·  Meted Misfortunes","单人版本 · 可选挑战"},
  bookAlpha={"Guide panel opacity","攻略面板不透明度"}, nothing={"No matches. Try a shorter name.","没有匹配结果，请尝试更短的关键词。"},
  diagrams={"Show positioning diagrams","显示站位示意图"},pictures={"Show activity artwork","显示场景横幅"},
  summary={"Quick call","战斗速记"}, tactic={"Positioning","站位示意"}, encounters={"Encounters","首领与阶段"},
  more={"See Sources.txt in the addon folder for references.","资料来源见插件目录的 Sources.txt。"},
  nameTip={"Search by activity or boss","输入副本或首领名称"},
  dungeon={"Dungeons","地下城"}, trial={"Trials","试炼"}, arena={"Arenas","竞技场"},
  all={"All","全部"}, current={"Here","当前"}, search={"Filter","筛选条件"},
  close={"Close","关闭"}, settings={"Settings","设置"}, prev={"Previous","上一场"}, next={"Next","下一场"},
  mechanics={"Boss mechanics","首领机制"}, loot={"Loot & achievements","掉落与成就"}, notes={"Notes / calibration","笔记 / 识别校准"},
  normal={"Normal","普通"}, vet={"Veteran / non-HM","老兵 / 非 HM"}, hm={"Hard Mode (HM)","困难模式 (HM)"},
  unknown={"HM status unconfirmed","HM 状态未确认"}, modeAuto={"Auto / unknown","自动 / 未确认"},
  notIn={"You are not inside a known dungeon, trial or arena.","你当前不在已识别的地下城、试炼或竞技场中。"},
  noBoss={"No active documented boss was detected.","未识别到有攻略的当前首领。"},
  noData={"This activity was added from the game directory. Check Rewards or use your notes.","游戏目录自动识别的新活动。可先查阅奖励或记录自己的打法。"},
  noHM={"No separate HM mechanic is documented for this encounter.","此首领暂无独立 HM 机制资料。"},
  hmExtra={"Hard Mode changes","困难模式 · HM 变化"},
  hmConditional={"If HM is active:","若已开启 HM："},

  showTip={"Show reference card","预览提示框"}, learn={"Match active boss to selected entry","将当前首领关联到选中的攻略"},
  learnHint={"For localized names: select the correct boss, then stand in its encounter and click Match. Only use this when sure of the identity.","中文名称不匹配时，选择正确的首领攻略，进入该首领战斗后点关联。请确认身份才操作。"},
  learned={"Saved local boss-name mapping.","已保存本地首领名称关联。"},
  ambiguous={"More than one boss is active. Use /czguide boss to see names; specify the correct boss slot.","检测到多个首领。输入 /czguide boss 查看名称，再指定正确序号。"},
  chooseBoss={"Select a boss first.","请先选择首领。"},
  wrongZone={"Select the guide for the activity you are inside.","请选择你当前所在副本的攻略。"},
  auto={"Automatic boss cards","自动首领提示"}, autosub={"Show automatic cards in these activities","选择开启自动提示的场景"},
  autoD={"Dungeons","地下城"}, autoT={"Trials","试炼"}, autoA={"Arenas","竞技场"},
  autoN={"Non-HM / normal","非 HM / 普通"}, autoH={"HM (manual or locally calibrated)","HM（手动或本地校准）"},
  autoU={"Unconfirmed HM (only when both mode filters enabled)","HM 未确认时提示（需同时允许两种模式）"},
  font={"Card font size","提示字体大小"}, width={"Card width","提示框宽度"}, bg={"Show background","显示背景"},
  alpha={"Background opacity","背景不透明度"}, textColor={"Text color","正文颜色"}, skillColor={"Mechanic title color","招式高亮颜色"},
  hColor={"HM title color","HM 高亮颜色"}, seconds={"Display duration (seconds; 0 = until fight ends)","显示秒数（0 = 战斗结束前常驻）"},
  drag={"Move card with mouse","鼠标拖动提示框"}, lock={"Finish dragging","完成拖动"}, centerX={"Center horizontally","水平居中"},
  centerY={"Center vertically","垂直居中"}, lang={"Language","语言"}, autoLang={"Game language / Auto","跟随游戏 / 自动"},
  reload={"Language change applies after UI reload.","切换语言后需重载界面。"},
  preview={"Position / style preview","位置与样式预览"}, previewText={"Block heavy attacks. Leave dangerous ground effects.","格挡重击，离开危险地面区域。"},
  combatPreview={"Manual preview — not a live mechanic trigger","手动预览 — 不是实时招式预警"},
  replay={"Repeat last encounter card","重复最近提示"}, dismiss={"Dismiss","关闭提示"},
  guideOnly={"This card is a strategy reference, not a real-time cast detector.","此提示是攻略摘要，不是实时招式侦测。"},
  setTitle={"Equipment sets • game collection data","装备套装 · 游戏图鉴数据"},
  genericLoot={"Dungeon sets: bosses/chests; monster helm: final boss on Veteran (where applicable). Trial and arena perfected variants depend on difficulty and rewards. Check the game collection for exact sets.","地下城套装通常由首领和宝箱产出；适用的怪物头盔来自老兵尾王。试炼及竞技场完美版本取决于难度与奖励，具体套装以游戏图鉴为准。"},
  setsMissing={"No matching collection category was found. The game collection remains authoritative.","未匹配到套装图鉴分类，请以游戏收藏为准。"},
  achTitle={"Achievements & actual collectible rewards","成就与实际收藏奖励"}, trifecta={"Trifecta / challenge information","三合一 / 挑战信息"},
  achMissing={"No matching achievement group yet; not evidence that rewards do not exist.","暂未匹配成就分类；不代表该副本没有奖励。"},
  achUnknown={"No verified trifecta entry yet. Related achievements below are not necessarily trifectas.","暂无已核实的三合一条目；下方相关成就不一定是三合一。"},
  openCollect={"Open collectible","查看收藏品"}, titleReward={"Title","称号"}, dyeReward={"Dye","染料"},
  complete={"Completed","已完成"}, incomplete={"Incomplete","未完成"}, navFail={"Direct navigation unavailable. Open Collections and search for the reward name.","当前无法精准跳转，请在收藏中搜索奖励名称。"},
  ttcTitle={"TTC local market prices • listing average","TTC 本地市场估价 · 挂单均价"}, ttcMissing={"TTC is not loaded. Install it and update its price table with its official client.","未加载 TTC。请安装 TTC 并使用其官方客户端更新价格表。"},
  ttcNoPrice={"No local listing price.","本地暂无挂单价格。"}, ttcNote={"Read from the loaded TTC table; no direct internet access. Price-table age is not verified. Gold values are estimates, not guaranteed sales.","读取当前已加载的 TTC 价格表；插件不能直接联网，无法验证表的更新日期。金币估值不保证成交。"},
  guideSource={"Guide reference sources","攻略参考资料"},
  permanentMotifs={"Permanent crafting motifs · price high to low","常驻样式图纸 · 按估价降序"},
  noPermanentMotif={"No permanent tradeable crafting motif is verified for this activity in the included index.","目前本数据库未核实该活动有常驻可交易样式图纸。"},
  lckMissing={"Install/update LibCharacterKnowledge to automatically resolve all chapter item links. The series and drop sources are already built in.","安装或更新 LibCharacterKnowledge 即可自动解析各章节物品链接；系列及掉落来源已内置，无需手工录入。"},
  motifUnresolved={"The installed motif library has no usable chapter IDs for this series. Update the library; do not enter guessed IDs.","现有图纸库未提供该系列可用章节 ID。请更新库，不要输入猜测的物品 ID。"},
  limitedMotifs={"Limited-time style pages / extra watchlist","限时样式书页 / 额外关注"},
  limitedNote={"Monster-mask pages rotate and may not be dropping now. Add the exact link only when the event or drop is confirmed. Other verified rare tradeable items may also be added.","怪物面具书页轮换，当前未必掉落。确认活动或掉落后添加准确链接；其他已核实稀有可交易物品也可加入。"},
  noTraditionalHM={"This activity does not use the traditional encounter Hard Mode banner.","此活动不使用传统的首领困难模式挑战旗。"},
  watchHint={"Add an exact link for limited-time pages or other verified extra drops.","粘贴限时书页或其他已确认额外掉落的物品链接后点击添加。"},
  add={"Add item link","添加物品链接"}, remove={"Remove","删除"}, refresh={"Refresh local data","刷新本地数据"}, badLink={"Please paste a valid ESO item link.","请粘贴有效 ESO 物品链接。"},
  lootSource={"Research notes","资料记录"}, recordHM={"Record confirmed HM health","记录已确认 HM 血量"}, recordVet={"Record confirmed non-HM health","记录已确认非 HM 血量"},
  hmLearnHint={"Optional calibration: record BOTH exact max HP values for the same boss while verified in Veteran and HM. Only distinct, exact matches are used; conditional HM may be indistinguishable. Never record guesses. Data is local, keyed by game API version.","可选 HM 校准：同一首领在已确认非 HM 和 HM 时分别记录准确最大生命值。仅在两个记录不同且完全匹配时采用；条件型 HM 可能无法区分。不要猜测。仅本机保存，按 API 版本隔离。"},
  modeSet={"Encounter mode override","本场难度手动选择"}, modeSaved={"Mode override set for the current fight.","已设置本场战斗难度。"},
  hpSaved={"Calibration recorded. Both distinct values are required.","已记录校准值，需两种难度的不同记录才生效。"},
  hmUnavailable={"Requires a recognized active boss in Veteran difficulty.","需要处于老兵难度并识别到对应首领。"},
  notesHint={"Personal strategy notes (local, per activity; click Save).","个人攻略笔记（本地保存，按副本区分，点击保存）。"},
  save={"Save notes","保存笔记"}, saved={"Saved.","已保存。"}, unset={"No active boss","无当前首领"},
  diag={"Zone ID / boss names / max HP (local diagnostic only)","区域 ID / 首领名称 / 最大生命值（仅本地诊断）"},
  overflow={"Open the full guide for further details.","完整内容请打开攻略页。"}, 
  role={"Role notes","职责提示"}, intro={"Normal and Veteran share many mechanics. Veteran notes emphasize dangerous attacks; HM changes are listed separately.","普通和老兵共享许多机制；基础攻略强调危险招式，HM 变化单独列出。"},
  unsupported={"Unsupported or unclassified activity. Use the directory manually.","未支持或未分类的活动，请手动查看目录。"},
  help={"Commands: /czguide (current), /czguides (directory), /czguide replay, /czguide boss, /czguide hm, /czguide vet, /czguide auto, /czguide map <guide boss #> <boss slot #>, /czguide recordhm, /czguide recordvet","命令：/czguide（当前副本）、/czguides（目录）、/czguide replay（重播）、/czguide boss（诊断）、/czguide hm / vet / auto（本场难度）、/czguide map <攻略首领序号> <游戏首领槽序号>、/czguide recordhm / recordvet（血量校准）"},
}
function A:L(k)
  local t=self.strings[k]
  return t and t[self.language=="zh" and 2 or 1] or k
end
function A:T(pair)
  if type(pair)=="table" then return pair[self.language=="zh" and 2 or 1] or pair[1] or "" end
  return pair or ""
end
function A:ResolveLanguage()
  local selected=self.sv and self.sv.language or "auto"
  local game=(GetCVar("language.2") or ""):lower()
  self.language = (selected=="zh" or (selected=="auto" and (game:sub(1,2)=="zh" or game=="cn"))) and "zh" or "en"
end

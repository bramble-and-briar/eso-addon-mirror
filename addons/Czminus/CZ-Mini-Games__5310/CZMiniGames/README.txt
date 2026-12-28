# CZ Mini Games · CZ 桌游厅
**1.1.5 · @CZminus · 免费功能完整版（实服测试候选）**

AI-assisted development / 本插件由 AI 协助开发。已执行本地双端传输、游戏规则及双语界面模拟，尚未在真实 ESO 客户端进行多人测试。

## 1.1.0 视觉版 / Visual edition
1.1.0 在原有免费完整版上重做视觉与桌游操作体验。1.1.1 仅解决公开发布前发现的通信编号冲突，从 487 改为 400；消息格式、游戏规则、战绩和存档不变。与旧编号版本不能联机。斗地主须所有参与者更新到同一版本，推荐 1.1.5。
This is a presentation and interaction upgrade to the free edition. Game rules, packet format, statistics and save data remain intact. Version 1.1.1 changes the transport protocol ID from 487 to 400 to avoid a conflict. All DDZ participants should update to the same release, 1.1.5. The original games retain the 1.1.1 channel and packet format.
- 有质感的棋盘、立体棋子、棋子阴影与落子动画；仍使用 ESO 的二维插件界面模拟立体效果。
- 可拖动的桌游快捷入口（默认开启：设置 → 显示屏幕快捷按钮），位置按账号保存。游戏锁定视角时先按默认 `.` 键开启 ESO 光标，再单击或拖动图标；非原生三维模型，真实帧率取决于游戏客户端。
- 中英双语游戏规则手册，涵盖八款游戏。
- 打开完整桌游面板时管理鼠标光标，关闭/最小化后归还由插件启用的光标模式，不抢占原生菜单或聊天；如果打开前已开启原生光标，则尊重原状态。
- Textured boards, dimensional pieces and smoother move feedback, a draggable HUD shortcut, bilingual rules guide, and cursor-mode management.

## 1.1.5 自愿支持信息 / Optional support information
- 设置页和可选 LAM 设置页末尾显示静态中英文自愿金币支持说明，玩家自行操作游戏原生邮件；仅 PC/NA @CZminus。无弹窗、提醒、自动发信、金额预填、捐赠追踪、付费解锁或捐赠奖励。
- A passive bilingual note in settings explains optional manual in-game gold gifts to @CZminus (PC/NA). No pop-up, nag, prefilled mail, automated send, tracking, perks or feature restrictions. All games remain free. No gameplay or protocol changes.

## 1.1.2 新增斗地主 / Fight the King
- 大厅和原双人准备房间中均有斗地主入口，或输入 `/czgame ddz`。打开后为独立三席位牌桌，空位自动由本地电脑补全。
- 其他同队、使用相同版本及 LibGroupBroadcast 的玩家可打开斗地主后刷新牌桌，按「加入」自动占用一个空席，可中途接管 AI；点击「观战」进入只读窗口，空席时可选择入座。观战需要房主开启允许观战设置。
- 主动离桌或队伍成员离线/离队，空席回归 AI；正常房主退出时在同队其他真人中移交牌桌。断线导致最后状态无法核对时可能需要重开；斗地主不保证重载界面/客户端崩溃后继续原局。
- 54 张牌、每人 17 张、3 张底牌；依次 0–3 叫分选地主（非金币），无人叫分重发；桌面支持点牌、多选、提示、取消选择、出牌和不出。地主或任一农民先出完决定双方胜负；无金钱、交易、押注或积分兑换。
- 牌型包括单张、对子、三张、三带一/对、顺子、连对、飞机（及带单/对）、四带二/两对、炸弹、王炸。顺子、连对和飞机不得包含 2 与大小王。飞机单翼可为重复的一对，但不能含机身同等级牌或另一组三/四张；对子翼需为不同对子。
- 原创 54 张牌面 DDS、金边卡背、绿色牌桌、选牌抬升和出牌过渡；使用 ESO 原生翻页/点击/结算音效，遵循原音效设置。无 MP3 或外部服务。
- 默认纯休闲，未修改的客户端隐藏他人手牌及未揭晓底牌；队伍广播不是加密信道，修改过的客户端可以检查原始同步信息，不适合竞技反作弊或有价值的赌注。斗地主牌局不混入原双人战绩/回放系统。
- This separate casual three-seat table supports one, two or three humans with AI filling each empty seat, opt-in group discovery, mid-round seats, spectating, bidding and legal play. All clients should use the same version (1.1.5). Normal host handoff and offline substitution are supported; interrupted games may need a fresh table. The stock UI conceals hidden cards, but group broadcast data is not encrypted; not a competitive anti-cheat system. No currency or wagering. UI-only AI, no ESO character automation.

## 安装与升级
退出 ESO，将 `CZMiniGames` 文件夹解压至 `Documents/Elder Scrolls Online/live/AddOns/`（Mac 请使用对应 ESO live/AddOns 文件夹）。建议先将原 `CZMiniGames` 文件夹移出 AddOns 再安装，避免 Beta 2 遗留的 Gold.lua 混在新版里。保留 SavedVariables 以保留已有战绩。

- 单人练习无需额外库。
- 双人联机、观战需要参与者均安装相同的发布版本、LibGroupBroadcast 和其依赖（LibAddonMenu-2.0、LibDebugLogger 等），在同一个 ESO 队伍中。
- 1.1.0、free.1 和早期 Beta 使用旧通信编号，无法与使用协议 400 的 1.1.1、1.1.2 或 1.1.5 联机，必须同时更新。大厅的 OK 表示收到兼容广播，! 表示在相同通道收到不兼容消息版本，? 表示尚未确认；未知不代表没有安装。
- LibCustomMenu 为可选依赖，用于好友及队伍列表右键菜单。长按 F 的交互入口仅对已组队玩家提供，并需要游戏实机验证；若入口被另一插件覆盖，使用 `/czgame @账号` 或大厅队友列表。

## 命令
- `/czgame`：大厅 / Hall
- `/czgame @account`：邀请好友 / Invite player；未组队时先确认组队邀请
- `/czgame ai`：电脑练习 / Practice
- `/czgame ddz`：独立斗地主牌桌 / Fight the King
- `/czgame watch`：观战 / Spectate
- `/czgame history`：战绩和回放 / History and replays
- `/czgame settings`：语言、隐私、难度、大小、透明度、主题及音效 / Preferences
- `/czgame reset`：在大厅重置位置与缩放 / Reset position

## 免费对战
所有模式完全免费。不提供押注、金额确认、支付、交易、欠款或账本功能；旧版个人账本不会被新版调用，也不会被自动删除。移除旧插件文件夹即可清除旧模块，SavedVariables 中旧字段仅为历史数据。

| 游戏 | 规则 |
| --- | --- |
| 五子棋/Gomoku | 15×15，自由规则，五连或以上获胜。 |
| 国际象棋/Chess | 合法走法、将军、王车易位、吃过路兵、四种升变；自动三次重复、五十回合及子力不足和棋。 |
| 井字棋/Tic-tac-toe | 3×3，先连三；高级人机搜索。 |
| 黑白棋/Reversi | 8×8，翻子、无棋可走自动跳过，终局计子。 |
| 石头剪刀布/RPS | 一局、三局两胜、五局三胜，5 秒选招，超时随机；锁定及校验后 3 秒揭晓，平局重赛。 |
| 四子棋/Connect Four | 7×6，按列落子，先连四。 |
| 海战棋/Sea Battle | 6×6，随机自动布置 3/2/2 格三艘船，轮流射击，命中七格后核验布阵。不能撤回已公开射击。 |

邀请者为初始房主，可转让房主；修改规则后双方重新准备。棋类支持房主先手、对手先手、随机、轮换，以及不限时、30 秒、1 分钟、5 分钟；猜拳双方同时选择。电脑难度三档。关闭窗体前会确认投降；最小化及普通游戏菜单不认输，计时继续。战斗暂停时钟并可自动最小化。

和棋/悔棋请求冻结回合倒计时，拒绝后恢复；接受悔棋重开回合。请求有冷却及超时处理。结果需要双方独立核对才会计入联机战绩；若双方同时投降、传输中断或结果不一致，判为无结果，不记录单方面胜负。掉线可等待最多 30 秒，主动离队或无法恢复的连接按无结果处理。正常 `/reloadui` 后尝试恢复本地棋盘和传输序列；服务器或客户端崩溃无法保证保存，其他玩家仍需在线且在同一个房间。计时显示可能受通信延迟影响。不要将客户端记录视为服务器裁决。

## 观战、战绩与体验
- 双方允许观战才能从队伍中观战。公开棋盘（五子棋、国际象棋、井字棋、黑白棋、四子棋）支持中途加入、分批同步已有棋步；猜拳和海战棋为保护隐藏信息，需在开局前等待下一局。长棋局同步可能需要较久，如对局在同步中结束，需要等待下一局。
- 最近 60 场确认赛果、个人胜负平和对手交战记录；最近 12 场保留棋步、猜拳轮次或海战射击回放，历史中点击回放；只有核验成功的海战终局显示双方完整布阵。
- 中英双语自动识别或手动切换、三种主题、棋盘缩放与透明度、最新落子标记、将军高亮、胜利连线、简短棋子移动过渡及可关闭的猜拳倒计时与结算音效。

## 实机与发布前检查
本包为公开发布候选；斗地主尚需实服联机测试。实际客户端的 F 轮盘、右键菜单、组队邀请、LibGroupBroadcast 传输和重载存盘仍需要两到三位真人联机测试。先联机井字棋，测试邀请/拒绝、房主转让、准备、倒计时、悔棋、关窗、再来一局、重载及观战，再测其他游戏。所有联机功能使用组队广播，不能向不在同一队伍的玩家直接传输棋步；不通过聊天或地图标记传数据。

LibGroupBroadcast handler `CZMiniGames`，协议名 `CZMiniGamesTableV1`，数据版本 2，编号 **400**。旧编号 487 属于另一插件保留区间。1.1.2 及 1.1.5 沿用 400 号和现有协议字段，通过独立消息类型实现斗地主。已于 2026-12-27 确认 ESOUI Wiki 公开登记包含本插件 handler 及协议 400。

## English quick start
All eight games are free. There are no wagering, payment, trading or gold-transfer features. Back up and replace the old add-on folder; keep SavedVariables. Use `/czgame`, `/czgame ai`, `/czgame @account`, `/czgame watch`, `/czgame history`, or `/czgame settings`. All human participants should use this exact build and LibGroupBroadcast, and be grouped. The optional LibCustomMenu enables context-menu shortcuts. The hold-F shortcut is restricted to known group members and is subject to live testing.

Choose a game, timing, and first-player policy; transfer the host if desired. The window does not concede when minimized or when ordinary menus open. Explicit resignation or confirmed close concedes. Pending draw/undo requests pause turn clocks. Both peers must agree on the result before multiplayer statistics are recorded. Conflicting results or an unrecoverable disconnect are no-contests. Clean reloads attempt to recover locally saved state and ordered messages; crashes or incompatible versions cannot be guaranteed to recover. Spectators may catch up to public-information board games if both players allow it. RPS and Sea Battle support spectators from the start only. The last 60 confirmed outcomes and 12 recent game replays are retained. Theme, window scale, language and sounds are configurable.

Local simulation verified game logic and mocked UI; no live ESO clients were available. This is a release candidate; the public ESOUI registry was checked on December 27, 2026 and contains the CZMiniGames handler and protocol 400. Versions before 1.1.1 use a different ID and cannot connect. Fight the King participants should install the same current release (1.1.5). Keep the AI disclosure in public descriptions.

## Libraries / resources
- LibGroupBroadcast by sirinsidiator — https://www.esoui.com/downloads/info1337-LibGroupBroadcast.html
- LibAddonMenu-2.0 — https://www.esoui.com/downloads/info7-LibAddonMenu.html
- LibDebugLogger — https://www.esoui.com/downloads/info2275-LibDebugLogger.html
- LibCustomMenu — https://www.esoui.com/downloads/info1146-LibCustomMenu.html
- Registry — https://wiki.esoui.com/LibGroupBroadcast_IDs
- ESOUI author guidance — https://www.esoui.com/forums/showthread.php?t=10790

## Release notices
PC keyboard/mouse add-on, not a console or gamepad UI add-on. The game panel is hidden while native non-HUD scenes are open. Group communication uses only LibGroupBroadcast and never map pings or outgoing chat; no idle presence announcement when the lobby is closed. Local settings and limited history contain the names of actual opponents; they remain in ESO SavedVariables and are not uploaded by this add-on. All features are free of charge. A passive optional support note appears only in settings; donations confer no benefit and must be sent manually by the player. No solicitation pop-ups or automated mail. LibGroupBroadcast 2.0.0 (build 95) is required only for multiplayer, with its own dependencies. LAM r43 is optional for the native settings panel, and LibCustomMenu 7.3.0 is optional for social menus. This add-on is AI-assisted and independently developed; thanks to the library authors and contributors.

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

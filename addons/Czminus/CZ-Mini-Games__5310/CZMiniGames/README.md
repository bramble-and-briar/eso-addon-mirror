# CZ Mini Games · CZ 桌游厅
**AI disclosure:** AI-assisted code development and original AI-assisted UI artwork. / 本插件使用 AI 辅助编程及原创界面资源。

**1.2.4 · @CZminus · 免费功能版（实服测试候选）**

This is a launcher-only update of the previously published 1.2.3 build (its internal source version was 1.3.2). All sixteen games, rules, collection data, dependencies and wire schema are unchanged. The numeric AddOnVersion advances from 10302 to 10303 to avoid downgrading the installed revision. Local tests are not live ESO validation or ESOUI moderation approval.

## 1.2.4 HUD launcher / 悬浮入口

- Original transparent hexagonal crest without the surrounding square or hover tooltip.
- Remains visible in keyboard-mode gameplay and ordinary native game menus such as inventory and map; hidden in loading/character selection, gamepad mode or while the full games panel is visible on the HUD. Native modal dialogs do not receive launcher input. Clicking the launcher in an ordinary native menu returns to the HUD to open the existing games panel.
- Hover-only gold neon outline, breathing halo and traveling gold glint. Animation stops when the pointer leaves, while dragging, or when the launcher is hidden. Existing drag/save, shortcut settings, mouse-mode management and active game state are unchanged.
- 六边形图标去掉方框和提示，悬停金色呼吸辉光与流动高亮，背包/地图等普通键鼠界面仍可见。读取设置、拖动位置与联机规则不变。

## 1.3.2 Review fixes / 审核修正

- Optional dependency declarations contain names only. Check the installed numeric AddOnVersion through the ESO AddOnManager during initialization: LGB build 95+, LAM r43+. A missing, outdated or incompatible optional integration does not disable solo play; the internal settings still work.
- Removed the reported unnecessary checks for documented native API controls, events and language CVar. The single protected optional LGB registration call remains intentionally: its documented protocol declaration can raise errors; a collision or incompatible library must not disable solo games.
- Converted solid.dds from DXT1 to DXT5 without changing its decoded pixels. Every DDS in this release uses DXT5.
- The same account-wide SavedVariables name/version remain; preferences, local addon-only cosmetic ownership, equipped items and tickets are intentionally account-wide. Existing unfinished match recovery and collection exchange data already have realm/account keys. New match history and statistics are separated per megaserver. Legacy history has no realm metadata: it is imported only once into the first server used after upgrade, with the old data retained as a backup. No copying collectibles or transaction receipts across realms. Back up SavedVariables before updating; upgrade on your usual server first.
- 所有游戏规则、积分、160件收藏品及动效保留。依赖清单更正，运行时检查 LGB 95+、LAM 43+；旧对局记录首次升级只导入当前服务器，历史原记录保留备份。以后战绩按服务器单独保存，界面设置和插件独有收藏仍由本地同一账号共享，交易和恢复数据保持原有服务器隔离。请先在常用服务器登录升级，并备份旧存档。
- Keep the existing registered protocol 400 and payload version 4. For multiplayer, all participants should use the same current release. Actual client tests and clarification of the novel collection/exchange feature are still required before public distribution.

## 1.3.1 Rarity art and legendary effects / 品质美术与传说流光

- 160件皮肤ID、已拥有份数、装备、收藏券、开包概率与交易规则全部保留，不会在升级时清空。经典皮肤原样保留。
- 白色普通：仅换色；绿色精良：轻微材质抛光及颜色；蓝色稀有：颜色加纹理；紫色史诗：改变造型或装饰结构、纹理与静态霓虹边缘；金色传说：在重制造型和纹理基础上，添加东方金色流光和星点循环动画。饰边与粒子仅属于插件自己的二维 UI，不修改 ESO 世界模型或特效，保持可辨识的游戏符号、棋子身份和卡牌颜色。
- 传说级棋子/牌面和桌面均可见持续循环动效；收藏簿中已解锁传说品也可预览。未解锁仍仅有黑色剪影，不显示动画。设置「传说皮肤动态特效」默认开启；关闭保留静态金色美术。只在显示时更新，关闭或最小化时停用动画，不承诺实机60FPS。
- Existing collection IDs and save data remain valid. Common recolors, Fine material finish, Superior texture, Epic redesigned appearance and neon accents, Legendary upgraded geometry plus continuously cycling gold shimmer/star effects. The visual-only animation is implemented inside the add-on UI, not with external animation files or native ESO world edits. Toggle Legendary skin effects in settings, enabled by default. Already unlocked Legendary previews animate; locked items remain silhouettes.
- Same group wire version 4, collection protocol, dependencies, reward and exchange behavior as 1.3.0. This historical release used the same wire schema; use 1.2.4 now. No actual client cross-version verification.

## 1.3.0 Cosmetic collection / 收藏图鉴

- 新增独立收藏图鉴、免费收藏券、原创皮肤预览和装备。经典牌面/桌面始终免费可用；新皮肤只改变本插件自己的 UI 外观，不改变 ESO 角色、物品、属性或原有游戏规则。按游戏与棋子/卡牌、桌面分类浏览；未解锁只显示黑色剪影，重复收藏显示数量。
- 正常完成符合条件的真人联机对局才会获得收藏券，胜负不影响领取。设置不同游戏最低时长（12–60秒）、有效操作数、每位真人实际参与量、每天最多10券以及每位同伴每天最多3券（UTC日期）；短局、投降、超时、掉线、中止、纯电脑、观战与不完整同步不发券。柜台仅免费开包，每张券开一件皮肤。品质概率：白55%、绿27%、蓝12%、紫5%、金1%；同品质内等概率。可重复获得。
- 队内收藏品交换只允许多余的皮肤（必须保留一份），双边各自确认准确的发盘，允许其中一方空发盘以赠送。修改发盘撤销旧确认。双方必须同队、同版本，且非对局/非战斗状态。交易中断时可重新组队恢复未完成的状态。邀请60秒超时，未完成的最终确认不可单方面解除。
- 不买卖收藏券、收藏品或积分；无真实货币、皇冠、金币、ESO 物品、外部经济、付费抽取、赌注或与捐赠挂钩的奖励。收藏品无现实/ESO 价值；不允许以任何货币私下兑换。所有资产仅供插件娱乐。
- 所有权仅存于客户端 SavedVariables，并非 ZOS 官方库存；无服务器托管、绝对防修改或强一致性保证。正常交换会验证份数、版本、发盘与确认，断线时可能需恢复，突然崩溃、备份回滚或恶意改档仍可能导致数据不一致。不要用作真实价值交易。
- Collection book, free earned-only tickets, five rarity tiers, duplicate counts and original local UI cosmetics. Classic is always available. Eligible completed human multiplayer matches require game-specific 12–60 second minimum duration and accepted actions by each human, max ten tickets/day and three per distinct partner/day, UTC; no reward for forfeits, aborted games, spectators, AI-only practice, or incomplete verification. Rarity odds per ticket 55/27/12/5/1%; uniform within tier. Private local ownership; group-only cosmetic swaps/gifts, mutual confirmation, extras only, retain one. No ESO currency, real money, wager, purchase, cash-out, donation reward, native inventory/mail/trade, or external service. Local files are editable and transactions are not server-backed; disconnect recovery is best effort.
- /czgame collection 打开图鉴 / Open collection; /czgame trade 打开收藏品交换 / Open exchange. Same current release recommended; payload version 4 using the existing registered group protocol. Existing settings preserved.

## 1.2.2 Classic decks and depth / 经典牌面与立体桌面

- 斗地主使用重新绘制的经典扑克牌，传统角标、花色点数排列、对称人头牌、大小王、细致牌背，牌面具有厚度和边缘阴影。
- UNO 式接龙牌采用原创经典四色设计、白色椭圆与清晰的功能符号、角标及背面。不使用商业卡牌图像或官方标志。
- 两款游戏的桌面更新为与麻将风格协调的透视牌台、边框及绒布与堆叠阴影；保留1.2.1的相对座位、当前回合高亮、出牌动画及100%默认/300%上限。
- 此更新只改视觉资源和UI。规则、积分、通信、依赖库、旧存档和设置不变。1.2.0–1.2.2同为数据版本3，建议多人统一使用1.2.2；未经真实客户端跨版本同步测试。
- Original, classic playing card faces and color-match cards, raised table/felt perspective, and dimensional shadows. No third-party card art or logos. Game rules, table points, wire layout, dependencies, and SavedVariables remain unchanged; data version 3 is unchanged, with this exact release recommended for all participants.

## 1.2.1 Table presentation / 围桌视觉更新

- 麻将、斗地主、UNO、狼人杀与画猜改为以本地玩家为下方/观察点的相对围桌布局；观战以固定锚点观察全部公开座位，不公开隐藏牌面或身份。当前回合显示显眼金色座位高亮、行动玩家姓名及「轮到你了」等状态。
- 麻将换为原创经典麻将牌面、万筒条/字牌、绿背与厚度阴影，四边玩家、中央牌河、余牌及庄家/方位提示。保持 1.2.0 的四种规则、积分、动作与通信状态不变；1.2.0 国标仍为常用番型简化计分，不是完整81番裁判。
- 斗地主、UNO 保留手牌、底牌/抽弃牌区域、出牌和功能牌操作；狼人杀及画猜保留原阶段与选择、画布/猜词交互。
- 窗口大小范围 70%–300%，新安装默认 100%。在设置中点击百分比恢复100%、±5或±25快速调整；实际显示会根据屏幕可用尺寸自动缩小以避免窗口出界，保存的目标比例不变。4K等足够大屏幕才可实际显示300%。
- Five party game presentations are now seat-relative with gold active-turn emphasis, original classic Mahjong tiles and improved table depth. Window size 70–300% (default 100%; screen fitting limits effective size). No rules, point/payment logic, transport schema, wire version or dependencies changed. Same protocol version 3 as 1.2.0; 1.2.1 recommended for all clients. Mixed-build behavior remains untested in live ESO.

## 1.2.0 What's new / 更新内容

16 games, now organized into two unified menu categories.
- 单人 / 双人：五子棋、国际象棋、井字棋、黑白棋、石头剪刀布、四子棋、海战棋、中国象棋、连连看、扫雷、2048。
- 多人独立房间：斗地主、UNO 式彩色接龙牌、麻将、狼人杀、你画我猜。
- Solo / two-player: Gomoku, Chess, Tic-tac-toe, Reversi, Rock Paper Scissors, Connect Four, Sea Battle, Xiangqi, Link Match, Minesweeper, 2048.
- Separate party tables: Fight the King (Dou Dizhu), UNO-style color match, Mahjong, Werewolf, Draw & Guess.
- 原有七款游戏、HUD快捷按钮、鼠标光标管理、双语设置、近期战绩及回放、手动自愿支持说明均保留。新游戏有独立规则和房间积分，不混入原双人历史。
- New original visual themes, highlighted seats, card and Mahjong tile UI, animated discard/movement/merge/phase transitions, native game UI sound effects. No added MP3/music assets, no real 3D models. Actual frame rate and sound depend on ESO.

## 游戏与规则 / Games and rules

### 单人及双人 / Solo and two-player
Select the game in the Solo / Two-player catalog. For original seven games, select it then Practice vs AI or Invite teammate (choose group member). In new Xiangqi or puzzle tables, open the matching room on both clients, enable seat 2 when needed and join as spectator, then choose an empty seat.
- 五子棋 Gomoku: 15×15 freestyle, five or more in line.
- 国际象棋 Chess: legal moves, check, castling, en passant, 4 promotions, repetition, fifty-move and insufficient-material draws.
- 井字棋 Tic-tac-toe: 3×3, first line of three.
- 黑白棋 Reversi: 8×8, flip pieces, skip if no legal move, count at end.
- 石头剪刀布 RPS: best of 1/3/5, 5-second selection, revealed after commitment checks; ties replay.
- 四子棋 Connect Four: 7×6, drop by column.
- 海战棋 Sea Battle: 6×6, random ships of lengths 3/2/2. Verified terminal placements.
- 中国象棋 Xiangqi: red first, horse legs, elephant eyes/river, palace, cannon screens, facing generals, checkmate and stalemate. Threefold repetition / 120 quiet half-moves / 300-ply cap are casual rules rather than official perpetual chase adjudication.
- 连连看 Link Match: 8×8 pairs, at most two right-angle turns through open cells, outer border allowed, automatic shuffle if stuck, hints, cooperative two-player.
- 扫雷 Minesweeper: three difficulties; first reveal and its neighbors safe; flag/chord/zero expansion; two-player co-op alternates actions.
- 2048: merge tiles, independent identical-seed boards for two-person alternating score duel; 120 successful moves per player in duel, solo continues until no move.

### 多人房间 / Party rooms
All human participants should use the same compatible 1.2.4 release and same ESO group. Select the same game on each client. Click Refresh if no room appears. UNO, Werewolf and Draw & Guess allow the host to open/close each vacant seat before starting, never below their minimum. Other players join as spectators by default and explicitly choose a seat. UNO fills open empty seats with AI. Werewolf and Draw & Guess are human-only: all open seats must be occupied before the host starts. If a human-only seat becomes empty during a match, it waits; a spectator can take that seat. Mahjong uses four fixed seats with AI filling empties. For all new party games, open Seats to inspect or take vacant seats. Host can start when seat requirements are satisfied. Close and leave are voluntary and have no financial consequences.

UNO-style / 彩色接龙牌 (2–6): Classic 108-card color/rank/action matching, skip, reverse (skip in two-player), +2, wild, +4 challenges, draw/pass, UNO call and missed-call catch, remaining-hand scoring to 500. No stacking. For the synchronized implementation, a player can pre-call when holding two cards; the next active player can catch before starting the next action; no off-turn race. Original UI art, no official UNO logo.
狼人杀 Werewolf (6–12 humans): 2/3/4 werewolves by人数, Seer, Witch/Guard/Hunter by count, Villagers. Sequential night action in two passes keeps UI role timing uniform; wolf attack, seer investigation, protection and limited potions; Dawn discussion via manual group chat or voice, secret votes, one runoff, hunter shot if appropriate, faction victory. No AI and no automated chat.
你画我猜 Draw & Guess (3–12 humans): 132 bilingual words and aliases, 28×16 pixel canvas, 9 colors, 3 brush widths, erase/undo/clear, compressed up-to-four-point drag strokes; each stroke is a group action. Guess in Chinese or English via native text input (only numeric hashes transmitted), eight guesses per person/turn, scored winners, each person draws once/twice. No AI. The artist controls reveal and advance; no freehand audio or external chat service.
麻将 Mahjong (fixed 4, AI fills open seats): 13-tile gameplay; draw/discard, pung, chow when permitted, concealed/exposed/added kong, hu priority, replacement draw, robbing an added kong, wall exhaust, supported special hands. Pick one of four presets:
  1. 国标麻将（简化计番） MCR-inspired: 144 tiles incl. flowers, automatic replacement, supported common fan patterns, minimum 8 fan, MCR-style payments. **NOT a complete 81-fan tournament judge**. Some special hands, wait fans and exact composite exclusion rules are not implemented. The in-game guide explicitly marks this.
  2. 大众十三张 Casual 13: 136 tiles, chow/pung/kong, no minimum fan; discard pays 10, self-draw each pays 10, no separate kong score.
  3. 四川血战 Sichuan: 108 tiles, exchange-three, declare missing suit (discard it first), no chow, multiple discard winners, blood battle until 3 winners or wall exhaust, fan/root/kong and ready/flower-pig scores. Casual regional subset; not complete tournament/house rules, no refund kong tax or passed-win restriction.
  4. 北方推倒胡 Northern: 136 tiles, no wild/floating wagers/chow, pung/kong only, discard pays 10, self-draw each 20, exposed/concealed/added kong scores. Casual regional preset; local house variants differ.
  每席初始 **500分**，可负；每局结算显示变化和累计积分。全部真人点击「再来一局」才继续，AI 自动准备；同桌保留累计分数，重开房间重置。积分不保存、不兑换、与金币毫无关系。
Fight the King / 斗地主 (fixed 3, AI fills empty seats): 54 cards, 17×3 plus kitty; bid 0–3 for King, all pass redeal. Single/pair/triple/triple plus wing, sequences, airplanes, four plus two, bombs and rocket. Same growing score system, **500 initial per seat, 50 base per farmer, each actual bomb/rocket doubles**. King wins receives 50×multiplier from each farmer; both farmers win receive 50×multiplier each from King. No bid or spring multiplier in this casual preset. Negative balances allowed. All human seats must accept rematch; AI auto-ready. Same table retains score; new room resets, physical seat replacement carries its table score. Host handoff / snapshot retain scoreboard.

## 通信与隐私 / Network and privacy

- Uses previously registered LibGroupBroadcast handler CZMiniGames, protocol **400** (CZMiniGamesTableV1), same field layout and opcode 31 extended with game-specific subcodes. Payload version **4**, so **all players should update to 1.2.4**; protocol matches 1.3.0–1.3.1, incompatible with releases before 1.3.0. No new protocol ID required for the existing registered handler; do not claim an existing ID for another add-on.
- The official channel is shared and bandwidth-limited. New party messages are paced (approximately one eligible send every 1.25 seconds per client before library scheduling); actual synchronization may take several seconds. Late observers replay bounded action history, so long games may need significant catch-up time. The room log has a 12,000-event safety cap; start a fresh room if reached. No combat sends; eligible gameplay pauses, with optional auto-minimize.
- Protocol is public among ESO group members, NOT encrypted. Ordinary game UI hides private cards, tile hands, roles and answers; modified clients can reconstruct secret state from deterministic seed/replay messages. Play with trusted friends; not suitable for competitive anti-cheat or anything of value.
- All games are free. No gold handling, wagering, payout, native ESO trade/mail automation, map pings, outgoing chat for data, external connections, executable, music or external sound file. Scores are fictional in-memory game points and may become negative. The original passive optional support message still appears only in settings, never automatically sends mail or prompts.
- New party rooms are in-memory; host disconnect/exit closes a new party room, and reload/crash recovery is not guaranteed. DDZ retains existing host migration and scored snapshots, with no crash guarantee. Original seven games retain their old clean-reload attempt and confirmed 60-result/12-replay history. Do not conflate this history with new games. Only the same-room rematch carries Mahjong/DDZ scores.

## Installation / 安装

1. Exit ESO, back up and move the old CZMiniGames add-on folder out of AddOns. Do not install over Beta 2 (obsolete Gold.lua). Keep and back up SavedVariables to retain history, settings and collection ownership. Log into your usual realm first so the old unlabelled history is imported there exactly once.
2. Extract CZMiniGames into Documents/Elder Scrolls Online/live/AddOns/ (Mac: the corresponding ESO live/AddOns). PC/Mac keyboard/mouse, not gamepad or console.
3. Solo/practice: no additional dependency necessary. Multiplayer or spectator: everyone needs same recommended version 1.2.4, LibGroupBroadcast build 95 or compatible later, its dependencies LibAddonMenu-2.0 r43+ and LibDebugLogger, and same ESO group. LibCustomMenu is optional for right-click social menus. LAM optional for offline native settings. If Allow spectators is off, new room discovery and spectator joins are restricted.
4. /reloadui or restart the game; use /czgame. If shortcut HUD icon is enabled, use the default ESO cursor toggle (.) before clicking or dragging the icon. The icon stays visible in ordinary native menus; clicking it returns to the HUD to open the game. Native modal scenes retain cursor/UI ownership.

Commands:
- /czgame — main hall
- /czgame ai — original seven-game practice lobby
- /czgame @account — invite group member to original two-player lobby
- /czgame watch — original seven-game group spectate
- /czgame ddz, uno, mahjong, werewolf, drawguess, xiangqi, linkmatch, minesweeper, puzzle2048 — matching standalone game room
- /czgame settings, history, reset — preferences/history/reset UI position

## Testing / 测试
See TEST_REPORT.txt. Original, new game and mocked networking tests were run locally; no live ESO game session was available. Test two same-version clients first, then UNO seats and observer, three-person DDZ, four-person Mahjong, six-person Werewolf, three-person drawing/typing, switching seats, host departure and rematch. Actual UI edit control/drag input, native sounds, bandwidth and competing mods must be tested in-game. Do not claim official MCR adjudication or real-time Drawing sync.

## Libraries, credits and references / 依赖、署名与参考
- LibGroupBroadcast — sirinsidiator and contributors: https://www.esoui.com/downloads/info1337-LibGroupBroadcast.html
- LibAddonMenu-2.0 — sirinsidiator, Seerah and contributors: https://www.esoui.com/downloads/info7-LibAddonMenu.html
- LibDebugLogger — sirinsidiator and contributors: https://www.esoui.com/downloads/info2275-LibDebugLogger.html
- LibCustomMenu — votan and contributors: https://www.esoui.com/downloads/info1146-LibCustomMenu.html
- Registry: https://wiki.esoui.com/LibGroupBroadcast_IDs
- UNO reference: https://service.mattel.com/instruction_sheets/g7942-0720.pdf
- MCR: https://ukmahjong.co.uk/wp-content/uploads/2023/02/MCR-Summary.pdf
- Sichuan: https://worldmahjongtour.live/tournament-rules-sichuan-mahjong/
- General Chinese Mahjong: https://theworldatplay.com/zh-CN/games/mahjong
- Northern variant: https://www.gametea.com/ask/201811/7968.html
- ESO AddOnManager API (ZeniMax): https://forums.elderscrollsonline.com/en/discussion/454530/update-21-api-patch-notes-change-log-pts
- ESOUI author guidance (Baertram): https://www.esoui.com/forums/showthread.php?t=10790

ESO native UI/sound resources and the base game belong to ZeniMax. The referenced libraries are installed separately, not bundled in this archive. AI-assisted independent implementation of casual tabletop rules. No affiliation with any official tabletop game brand. Attribution retained; all new UI elements are drawn with native primitives and existing original artwork.

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

Release review: https://www.esoui.com/forums/showthread.php?t=10790 and https://www.esoui.com/forums/showthread.php?t=9865 ; official group broadcast library https://www.esoui.com/downloads/info1337-libgroupbroadcast.html. This candidate is not reviewed or approved by ZOS/ESOUI. Given the novel reward/exchange design, seek ESOUI/ZOS clarification before public distribution.

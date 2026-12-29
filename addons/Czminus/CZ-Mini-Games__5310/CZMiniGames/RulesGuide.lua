-- Bilingual in-game rules reference. Describes CZ Mini Games' implemented rules.
local C=CZMiniGames
local function pair(zh,en) return {zh,en} end
local function section(zh,en,zhBody,enBody)
    return {title=pair(zh,en),text=pair(zhBody,enBody)}
end
C.RulesGuide={
    {
        title=pair("入门与操作","Getting started"),
        short=pair("入门与操作","Getting started"),
        sections={
            section("如何开始","Start a game",
                "大厅选择单人练习，或与队友联机。\n房间内选择游戏、先手和每回合限时。\n练习可设置三档电脑难度。",
                "Choose Practice or invite a group member in the hall.\nPick a game, first-player policy and turn timer.\nPractice offers three computer skill levels."),
            section("轮流落子与计时","Turns and clocks",
                "常规棋类按先后顺序轮流行动；猜拳同时选招。\n限时为不限时、30 秒、1 分钟或 5 分钟。\n回合倒计时归零，未完成行动的一方落败。",
                "Board games alternate turns; RPS is simultaneous.\nChoose untimed, 30 seconds, 1 minute or 5 minutes.\nFailing to move before your turn expires loses the match."),
            section("悔棋与和棋","Undo and draw",
                "部分棋类可请求悔棋、和棋；联机须对方同意。\n请求期间暂停计时。猜拳没有这两项操作。\n海战棋可请求和棋，已射击目标不能撤销。",
                "Request an undo or draw; online, both must agree.\nThe clock pauses while waiting. Neither is used in RPS.\nSea Battle allows draws but shots cannot be undone."),
            section("窗口与暂停","Window and pause",
                "最小化不认输，回合计时继续；关窗须确认投降。\n双方任一进入战斗时暂停联机对局。\n设置可自动最小化，战斗结束后可继续。",
                "Minimizing is not resignation; the clock keeps running.\nConfirming Close during a match forfeits it.\nCombat pauses play; optional auto-minimize is available.")
        },
    },
    {
        title=pair("联机、观战与战绩","Multiplayer, spectators & records"),
        short=pair("联机与观战","Multiplayer & spectators"),
        sections={
            section("邀请好友","Invite a player",
                "双方启用兼容版本和 LibGroupBroadcast，并组队。\n在大厅选队友，或输入 /czgame @账号。\n未组队时先完成游戏内组队邀请。",
                "Both need compatible add-ons and LibGroupBroadcast.\nInvite a teammate in the hall or /czgame @account.\nPlayers must join the same ESO group first."),
            section("开局与房主","Host and setup",
                "房主配置玩法，双方准备后开启对局。\n房主可转让；修改规则需双方重新准备。\n先手可指定房主、对手、随机或轮换。",
                "The host sets the game. Both players must ready up.\nThe host can transfer ownership; changes reset readiness.\nChoose host first, guest first, random or alternating starts."),
            section("观战","Spectators",
                "双方允许观战时，队友才可观看对局。\n公开棋盘支持中途加入；猜拳和海战棋须等下一局。\n观战只能查看，不能落子或干预。",
                "Both players must allow spectators from the group.\nJoin public boards mid-match; RPS and Sea Battle require\nwaiting for the next match. Spectators are read-only."),
            section("结算与历史","Results and history",
                "联机赛果须双方核对；无法确认的结果不计入。\n最近 60 场赛果和最近 12 场回放可在历史中查看。\n失联会等待重连，最终无法核对则不计战绩。",
                "Online results count only after both sides confirm them.\nHistory stores 60 results and 12 recent replays.\nUnrecoverable disconnections do not create a valid result.")
        },
    },
    {
        title=pair("五子棋 · 15 × 15","Gomoku / 15 x 15"),
        short=pair("五子棋","Gomoku"),
        sections={
            section("棋盘与先手","Board and first move",
                "15×15 棋盘。先手使用黑子，后手使用白子。\n开局为空棋盘，双方轮流在空交叉点放下一枚棋子。\n落子后不能再移动，除非使用悔棋。",
                "Play on a 15 x 15 empty grid. Black goes first.\nAlternate placing one stone on a vacant intersection.\nPlaced stones do not move, except by an agreed undo."),
            section("胜利条件","Winning",
                "横、竖或任意斜方向连成五枚或更多同色棋子获胜。\n必须连续，中间不能有空格或敌方棋子。\n不要求恰好五枚。",
                "Join five or more of your stones in an unbroken line:\nacross a row, along a column, or on either diagonal.\nA line of more than five also wins."),
            section("自由规则","Freestyle rules",
                "采用自由五子棋规则，而非连珠禁手规则。\n黑白双方均可形成双三、双四或长连。\n没有吃子机制。",
                "This is freestyle Gomoku, not restricted Renju.\nDouble-threes, double-fours and overlines are allowed\nfor either player. Stones cannot be captured."),
            section("平局与提醒","Draw and hints",
                "棋盘满且双方未形成五连即平局。\n最新落子与胜利连线会被标记。\n有计时限制时须在规定时间内落子。",
                "A full board with no winning line is a draw.\nThe last move and the winning line are marked.\nComplete your move before the selected timer expires.")
        },
    },
    {
        title=pair("国际象棋 · 棋子走法","Chess / Piece movement"),
        short=pair("国际象棋 · 走法","Chess: movement"),
        sections={
            section("先手与操作","Sides and controls",
                "白方先行，黑方后行。点击己方棋子，再点击目标格。\n合法目标会提示；不可吃自己的棋子或暴露己方王。\n除马外，任何棋子不能越过中间的棋子。",
                "White moves first; Black moves second. Select your piece,\nthen a marked legal square. Never expose your own king.\nOnly knights can jump over other pieces."),
            section("王、后、车","King, queen and rook",
                "王：向任意方向移动一格，不可进入被攻击的格子。\n后：沿直线或斜线移动任意距离。\n车：沿横线或竖线移动任意距离。",
                "King: one square in any direction, never into check.\nQueen: any clear horizontal, vertical or diagonal distance.\nRook: any clear distance along ranks or files."),
            section("象、马","Bishop and knight",
                "象：沿斜线移动任意距离，始终处于相同颜色的格子。\n马：移动为「两格加一格」的 L 形，可以越过棋子。\n到达敌方棋子所在格可将其吃掉。",
                "Bishop: any clear distance diagonally, on the same color.\nKnight: jumps in an L shape, two squares plus one sideways.\nLanding on an opposing piece captures it."),
            section("兵","Pawns",
                "兵向前走一格，起始位置可走两格（路径须为空）。\n普通吃子须斜向前走一格，不可以向后或直走吃子。\n走到最后一排时必须升变，详见下一页。",
                "A pawn moves forward 1 square, or 2 on its initial move\nif both squares are empty. Capture one square diagonally\nforward. Reaching the last rank requires promotion.")
        },
    },
    {
        title=pair("国际象棋 · 特殊与胜负","Chess / Special rules & results"),
        short=pair("国际象棋 · 特殊规则","Chess: special rules"),
        sections={
            section("将军与将死","Check and checkmate",
                "王受到攻击即将军；必须用合法走法解除将军。\n将军且无合法走法时即被将死，对方获胜。\n不在将军且无合法走法时为逼和。",
                "Check means a king is attacked; escape by a legal move.\nCheck with no legal move is checkmate and a loss.\nNo legal move while not in check is stalemate (draw)."),
            section("王车易位","Castling",
                "王与对应车均未移动、两者间无棋，方可易位。\n王不能处于将军，也不能穿过或到达受攻击的格子。\n选择王向车方向走两格，车自动移到王的另一侧。",
                "The king and rook must be unmoved; their path must be clear.\nThe king cannot be in check, cross check or end in check.\nMove the king two squares toward the rook; it moves too."),
            section("吃过路兵与升变","En passant and promotion",
                "敌兵从起点前进两格并与你的兵相邻时，可在紧接的\n下一步斜吃过路兵，走入其越过的格子。\n兵到达底排可选择升为后、车、象或马。",
                "If an adjacent enemy pawn just moved two squares, capture\nthrough its crossed square on your very next move only.\nPromote on the last rank to a queen, rook, bishop or knight."),
            section("自动和棋","Automatic draw",
                "相同局面第三次出现（含行棋方、易位及吃过路兵权）\n或双方各走 50 步均无吃子、无兵移动，自动和棋。\n仅王、王与单马/单象等子力不足的局面也自动和棋。",
                "Draws trigger automatically on threefold position repetition\n(including turn and legal rights), 50 moves each without\na capture or pawn move, or insufficient mating material.")
        },
    },
    {
        title=pair("井字棋 · 3 × 3","Tic-tac-toe / 3 x 3"),
        short=pair("井字棋","Tic-tac-toe"),
        sections={
            section("开始游戏","Starting the game",
                "空的 3×3 格子，一方为 X，另一方为 O。\nX 先行，双方轮流选择一个未占用的格子。\n每回合只能标记一次。",
                "Start with an empty 3 x 3 grid, one side X and one O.\nX goes first. Alternate marking one unoccupied square.\nOnly one mark per turn."),
            section("连成三格","Three in a row",
                "自己的标记横向、纵向或斜向连续占满三格即获胜。\n共有三条横线、三条竖线和两条对角线。\n不允许覆盖已经拥有 X 或 O 的格子。",
                "Win by filling any row, column or diagonal with your mark.\nThere are three rows, three columns and two diagonals.\nYou cannot overwrite an occupied square."),
            section("平局","Draw",
                "九格全部被占用且无人连成三格时，判定平局。\n胜利连线在界面中标记。",
                "If all nine squares are occupied and no line of three exists,\nthe match is a draw. A winning line is marked on the board."),
            section("练习建议","Practice",
                "可以尝试中心位和角落，优先挡住对方下一步三连。\n高级电脑将搜索后续局面；双方完美落子通常会平局。",
                "Try center and corner squares; block an imminent line.\nAdvanced practice searches future moves.\nPerfect play by both sides leads to a draw.")
        },
    },
    {
        title=pair("黑白棋 · 8 × 8","Reversi / 8 x 8"),
        short=pair("黑白棋","Reversi"),
        sections={
            section("开局","Initial setup",
                "8×8 棋盘，中心四格预放两黑两白，斜向同色。\n黑方先行。双方轮流选择合法空格落子。",
                "An 8 x 8 board starts with four center discs, two per side.\nMatching colors are diagonally opposite. Black moves first."),
            section("夹子与翻转","Capture and flip",
                "新棋子与己方现有棋子形成一条连续夹线。\n两端之间须至少有一枚连续的敌方棋子，不能有空格。\n横、竖、斜八个方向所有满足条件的棋子同时翻色。",
                "Your new disc must bracket one or more consecutive enemy\ndiscs against your existing disc, without an empty gap.\nFlip every bracketed line in all eight directions."),
            section("合法落子与跳过","Legal moves and passes",
                "至少能翻转一枚棋子的空格才可落子，界面会提示。\n如果轮到你而无合法落子，系统自动跳过你的回合。\n若仍有合法走法则必须走棋。",
                "A legal empty square must flip at least one enemy disc.\nLegal squares are marked. Your turn is automatically passed\nif none exist. You must move if a legal move is available."),
            section("终局计子","Counting discs",
                "双方均无合法走法（包括棋盘已满）时结束。\n数棋盘上的黑白棋子，棋子多的一方获胜。\n数量相同则平局；不计未占用的空格。",
                "The match ends when neither side has a legal move.\nCount the actual discs on the board; the larger count wins.\nEqual counts draw. Empty squares are not counted.")
        },
    },
    {
        title=pair("石头剪刀布 · 猜拳","Rock Paper Scissors"),
        short=pair("石头剪刀布","Rock Paper Scissors"),
        sections={
            section("同时出招","Simultaneous choices",
                "每轮在 5 秒内点击石头、剪刀或布。\n点击后锁定，不能更改；对手招式不会提前显示。\n超时未选时，系统自动随机选一招。",
                "Both pick Rock, Scissors or Paper within 5 seconds.\nLocked choices cannot change or be seen by the opponent.\nA random throw is selected if you run out of time."),
            section("胜负关系","Which hand wins",
                "石头胜剪刀；剪刀胜布；布胜石头。\n若双方出招相同，本轮平局，双方均不加分。\n平局后进入下一轮。",
                "Rock beats Scissors; Scissors beat Paper; Paper beats Rock.\nMatching throws tie: no points; play a new round."),
            section("胜局与赛制","Scoring and match format",
                "一局定胜负：先得 1 分；三局两胜：先得 2 分；\n五局三胜：先得 3 分。每次获胜增加一分。\n平局不计入有效胜负轮次。",
                "Best of 1: first to 1 win. Best of 3: first to 2 wins.\nBest of 5: first to 3 wins. A winning throw earns one point.\nTied rounds never count toward the target."),
            section("安全校验与揭晓","Lock and reveal",
                "两人均锁定后，联机先核对出招承诺再开始 3 秒倒数。\n倒数结束展示双方招式与本轮结果。\n猜拳不能悔棋或请求和棋，主动投降则结束整场。",
                "After both lock in, online choices are verified, then revealed\nafter 3 seconds. Both hands and the result are shown.\nNo undo or draw request; resignation ends the match.")
        },
    },
    {
        title=pair("四子棋 · 7 × 6","Connect Four / 7 x 6"),
        short=pair("四子棋","Connect Four"),
        sections={
            section("棋盘","Board",
                "七列六行的棋盘，黑方先行、白方后行。\n空棋盘开局，双方轮流投入一枚己方棋子。",
                "Start on an empty board, 7 columns by 6 rows.\nBlack goes first, then White; alternate adding one disc."),
            section("按列落子","Gravity",
                "点击任意未满的一列，棋子自动落入该列最低空格。\n不能直接把棋子放到悬空的位置。\n一列完全填满后，不可再向该列投棋。",
                "Click a column with space. The disc settles into its lowest\nvacant cell. Discs cannot float above empty spaces.\nA completely filled column cannot accept a disc."),
            section("连成四枚","Four in a row",
                "横线、竖线或任意斜方向，连续四枚或以上同色棋子\n即可获胜。中间不得出现空格或敌方棋子。\n胜利连线会在棋盘中标记。",
                "Connect four or more of your discs in an unbroken row,\ncolumn or diagonal. No empty spaces or opposing discs.\nThe winning line is marked when the match ends."),
            section("平局与提醒","Draw and hints",
                "所有 42 格填满且无获胜连线时为平局。\n最新落子会标记。注意：填入某列可能为对手提供\n上一格的支撑，使对手下一步获胜。",
                "A full 42-square board without a winning line is a draw.\nThe last disc is marked. A move may support the empty cell\nabove it, creating a new threat for your opponent.")
        },
    },
    {
        title=pair("海战棋 · 6 × 6","Sea Battle / 6 x 6"),
        short=pair("海战棋","Sea Battle"),
        sections={
            section("布置舰队","Deploy fleets",
                "每方使用一个 6×6 海域，系统随机自动部署三艘船。\n三艘分别占 3、2、2 格，共 7 个舰船格。\n船体横放或竖放，不可重叠；无需手动布阵。",
                "Each side has a 6 x 6 sea grid. Three ships are placed\nautomatically: lengths 3, 2 and 2, seven sections in total.\nShips lie horizontally or vertically without overlap."),
            section("射击与反馈","Fire and feedback",
                "左侧为己方舰队，右侧为敌方海域。轮到你时，点击\n敌方任一未射击的格子，叉号为命中、圆点为落空。\n无论命中或落空，下一次都由对手射击。",
                "Your fleet is on the left; enemy waters are on the right.\nOn your turn, click an untried enemy cell. Cross = hit;\ndot = miss. Both hit and miss end your turn."),
            section("保密与核对","Hidden placements",
                "游戏期间敌方舰队位置不公开，不能重复射击同一格。\n联机时先锁定布阵；终局再核对各次报告与原始布阵。\n仅完成舰队胜利核验后才公开敌方完整布阵。",
                "Enemy ship positions stay hidden; never fire twice at a cell.\nOnline placements are committed and later checked against\nall hit reports. Full fleets reveal only on a verified fleet win."),
            section("胜利条件","Winning",
                "先命中敌方全部 7 个舰船格的一方获胜。\n不能撤销已经公开的射击结果；可以请求和棋。\n限时模式超时落败，观战须在游戏开始时加入。",
                "Hit all seven enemy ship sections first to win.\nShots cannot be undone; draw requests are allowed.\nTimed-out turns lose. Spectators must join before the start.")
        },
    },
    {
        title=pair("斗地主 · 三人牌桌","Fight the King / 3 seats"),
        short=pair("斗地主","Fight the King"),
        sections={
            section("入座与联机","Seats and group play",
                "空位自动由 AI 补齐，同队玩家可加入或观战。\n座位积分归本房间，玩家离开由 AI 接管。手牌仅本人可见；\n插件通信未加密，不适合防作弊竞赛。",
                "AI fills vacancies; join/watch group tables.\nPoints belong to seats. AI replaces leavers.\nHands hidden in normal UI; group data not encrypted."),
            section("发牌与叫地主","Deal and bid",
                "三人各 17 张，3 张底牌。轮流叫 0–3 分且须递增，\n3 分立即成为地主，无人叫分重发。地主取底牌先出。\n叫分只选择地主，不更改基础结算 50 分。",
                "Deal 17 each + 3 kitty. Bid 0–3, higher than last bid.\n3 wins; all pass: redeal. King takes kitty and leads.\nBids select King only; fixed base is 50 points."),
            section("出牌牌型","Legal plays",
                "单、对、三、三带一/对；顺子、连对、飞机及带牌；\n四带二、四带两对、炸弹、王炸。连牌不能含 2 或王。\n后手同类型同长度压大；炸弹可压普通牌，王炸最大。",
                "Single, pair, triple, triples with wings; straights,\npair runs, airplanes, four with wings, bombs, rocket.\nMatch type/length and beat rank; bombs and rocket override."),
            section("胜负与房间积分","Winning & room points",
                "两人不出后回到上次出牌者，地主或任一农民先出完即胜。\n每席500起，地主胜各收50、农民胜各得50；炸弹王炸翻倍。\n积分可负，全员再来一局保留，新建房间重置。无任何金币。",
                "Two passes reset lead. King or either farmer out wins.\n500 pts each; ±50 per farmer, each bomb/rocket doubles.\nNegative allowed; unanimous rematch keeps score; no gold.")
        },
    },
}

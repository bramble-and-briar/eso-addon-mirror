-- PB's Translate X -- Japanese to English
--
-- Used by /enx and by the "Japanese to English" chat direction. Japanese has no spaces, drops
-- its subjects and puts the verb last, so the result is a rough reading, not a translation.
--
-- Two sources of words:
--
--   * the hand-written tables below -- fixed expressions (ありがとう -> ty) and Cyrodiil
--     callouts (チャルマン砦の正門が攻撃されている -> chal fd lit), in the short forms chat uses.
--     They always win.
--   * the English -> Japanese dictionary read backwards, built on first use: nouns,
--     adjectives, adverbs and expressions by their Japanese, and every verb in the forms
--     Conjugate.lua would make of it (食べる 食べた 食べない 食べたい 食べられる ...), so both
--     directions agree on what a verb looks like.
--
-- The sentence is cut into pieces by the reading that leaves the fewest characters unknown
-- (T.JaSegment), then read clause by clause: は/が mark the subject, を the object,
-- に/で/へ/から a place, and the predicate -- a verb, an adjective, or a noun with です --
-- puts them in English order. Anything not in either source is reported back, never guessed.

PBsTranslateX = PBsTranslateX or {}
local T = PBsTranslateX

-- ---------------------------------------------------------------------------------------
-- Hand-written tables
-- ---------------------------------------------------------------------------------------

-- Whole expressions. Matched as pieces, so "了解、向かってる" is two of them.
local EXPRESSIONS = {
	["ありがとうございます"] = "thank you", ["ありがとう"] = "ty", ["サンキュー"] = "ty",
	["グループありがとう"] = "ty for group", ["蘇生ありがとう"] = "ty for rez",
	["よろしくお願いします"] = "hi, nice to meet you", ["よろしく"] = "hi",
	["お疲れ様でした"] = "gg", ["お疲れさまでした"] = "gg", ["お疲れ様"] = "gg", ["おつかれ"] = "gg",
	["いい戦いでした"] = "gf", ["ナイス"] = "nice", ["ナイスプレイ"] = "wp",
	["こんにちは"] = "hello", ["こんばんは"] = "good evening", ["おはよう"] = "good morning",
	["おはようございます"] = "good morning", ["おやすみ"] = "good night", ["おやすみなさい"] = "good night",
	["またね"] = "cya", ["さようなら"] = "bye", ["また明日"] = "see you tomorrow",
	["ごめんなさい"] = "sorry", ["ごめん"] = "sorry", ["すみません"] = "sorry", ["私のミスです"] = "my bad",
	["了解"] = "roger", ["了解です"] = "roger", ["わかりました"] = "ok", ["分かりました"] = "ok", ["OK"] = "ok",
	["はい"] = "yes", ["いいえ"] = "no", ["大丈夫"] = "np", ["問題ない"] = "np",
	["ちょっと待って"] = "wait a sec", ["待って"] = "wait", ["すぐ戻ります"] = "brb", ["すぐ戻る"] = "brb",
	["離席"] = "afk", ["離席します"] = "afk", ["戻りました"] = "back", ["もう寝ます"] = "going to bed",
	["おめでとう"] = "gz", ["おめでとうございます"] = "congrats",
	["招待してください"] = "inv pls", ["招待して"] = "inv pls", ["グループ募集"] = "lfg",
	["グループメンバーを探している"] = "lfg", ["蘇生してください"] = "rez pls", ["蘇生して"] = "rez pls", ["蘇生お願いします"] = "rez pls",
	["助けて"] = "help", ["助けてください"] = "help pls",
	["向かっている途中"] = "omw", ["向かっています"] = "omw", ["向かってる"] = "omw", ["今行きます"] = "omw",
	["破城槌に乗って"] = "ram on", ["突入"] = "go in", ["撤退"] = "retreat", ["後退"] = "fall back",
	["散開"] = "spread", ["固まって"] = "stack", ["集合"] = "stack", ["待機"] = "hold",
	["英語は話せません"] = "I don't speak English", ["英語は苦手です"] = "my English is not good", ["英語が苦手です"] = "my English is not good",
	["また今度よろしくお願いします"] = "see you next time", ["また今度"] = "next time",
	["いくらで売っていますか"] = "how much are you selling it for?", ["いくらですか"] = "how much is it?",
	["気をつけてください"] = "be careful", ["気をつけて"] = "be careful",
	["気を付けてください"] = "be careful", ["気を付けて"] = "be careful",
	["よくわかりません"] = "I don't really understand", ["よく分かりません"] = "I don't really understand",
	["わかりません"] = "I don't know", ["分かりません"] = "I don't know",
	["大丈夫ですか"] = "are you okay?",
	["ハードモードをやりますか"] = "are we doing HM?", ["HMやりますか"] = "are we doing HM?",
	["回線が重いです"] = "I'm lagging", ["回線が重い"] = "I'm lagging",
	["落ちました"] = "I crashed", ["落ちた"] = "I crashed",
	["回線落ちしました"] = "I DCed", ["回線落ち"] = "DCed",
	["気にしないでください"] = "no worries", ["気にしないで"] = "no worries",
	["ゆっくりで大丈夫です"] = "take your time", ["ゆっくりでいいよ"] = "take your time", ["ゆっくりでいいです"] = "take your time",
	["またよろしくお願いします"] = "look forward to playing with you again",
	["誰か手伝ってくれませんか"] = "can anyone help?", ["誰か手伝ってください"] = "can anyone help?",
	["5分後に戻ります"] = "brb in 5 mins", ["10分後に戻ります"] = "brb in 10 mins",
	["日本人です"] = "I'm Japanese", ["翻訳アドオンを使っています"] = "I'm using a translation add-on",
	["今日はありがとうございました"] = "thanks for today",
	["お先に失礼します"] = "gotta go, see you later", ["お先に失礼しますね"] = "gotta go, see you later",
	["今ログインしました"] = "just logged in", ["ログインしました"] = "logged in",
	["トイレに行ってきます"] = "brb bio", ["トイレ行ってきます"] = "brb bio", ["ちょっとトイレに行ってきます"] = "brb bio",
	["蘇生ありがとうございます"] = "thanks for the rez", ["蘇生ありがとうございました"] = "thanks for the rez",
	["もう一回やりましょう"] = "let's try one more time", ["もう一度やりましょう"] = "let's try one more time",
	["もう一回"] = "one more time", ["もう一度"] = "one more time",
	["あと1回だけ行けますか"] = "can we do one more run?", ["あと一回だけ行けますか"] = "can we do one more run?",
	["あと1回"] = "one more run", ["あと一回"] = "one more run",
	["準備できたら教えてください"] = "let me know when you're ready", ["準備ができたら教えてください"] = "let me know when you're ready",
	["また明日よろしくお願いします"] = "see you tomorrow!",
	["誰か共有できるクエストはありますか"] = "anyone have a quest to share?",
	["ラグいです"] = "I'm lagging", ["ラグい"] = "I'm lagging",
	["少しラグいです"] = "I'm lagging a bit", ["ちょっとラグいです"] = "I'm lagging a bit",
	["タンクできます"] = "I can tank", ["ヒーラーできます"] = "I can heal", ["DPSできます"] = "I can dps",
	["初見です"] = "first time here", ["初見"] = "first time",
	["ギミックを教えていただけますか"] = "could you explain the mechs?",
	["ギミックを教えてください"] = "please explain the mechs", ["ギミック教えて"] = "can you explain the mechs?",
	["ここをスキップしますか"] = "are we skipping this?", ["スキップしますか"] = "are we skipping?",
	["ハードモードに挑戦しますか"] = "are we trying HM?", ["HMに挑戦しますか"] = "are we trying HM?",
	["雑魚を先に倒しましょう"] = "let's kill adds first", ["雑魚を先に倒して"] = "kill adds first",
	["すぐ蘇生します"] = "rezzing now", ["今蘇生します"] = "rezzing now", ["蘇生します"] = "rezzing",
	["招待ありがとうございます"] = "thanks for the invite", ["招待ありがとう"] = "ty for inv",
	["今すぐ向かいます"] = "omw right now",
	["クラフトをお願いできますか"] = "could you craft something for me?",
	["素材は自分で用意します"] = "I have my own mats",
	["代金引換で送ってください"] = "please send it via COD",
	["もう少し安くなりますか"] = "could you go a bit lower?",
	["ギルドに招待してもらえますか"] = "could you invite me to the guild?",
	["空きはありますか"] = "is there an open spot?",
	["何時から始まりますか"] = "what time does it start?",
	["少し遅れます"] = "I'll be a bit late", ["ちょっと遅れます"] = "I'll be a bit late",
	["先に始めていてください"] = "go ahead and start without me",
	["すぐ追いつきます"] = "I'll catch up right away",
	["もう1回説明してもらえますか"] = "could you explain that one more time?",
	["もう一回説明してもらえますか"] = "could you explain that one more time?",
	["また遊んでください"] = "let's play again sometime",
	["初心者です"] = "I'm a beginner",
	["まだ慣れていません"] = "I'm still getting used to it", ["まだ慣れてないです"] = "I'm still getting used to it",
	["おすすめの装備はありますか"] = "any gear recommendations?", ["おすすめのビルドはありますか"] = "any build recommendations?",
	["どのスキルがいいですか"] = "which skill is best?",
	["よかったらどうぞ"] = "feel free to take it",
	["いりません"] = "I don't need it",
	["探していました"] = "I was looking for this", ["探してました"] = "I was looking for this",
	["ナイスヒール"] = "nice heals", ["ナイスタンク"] = "nice tanking", ["ナイスDPS"] = "nice dps",
	["惜しかったですね"] = "that was so close", ["惜しかった"] = "so close",
	["次はいけます"] = "we got it next pull", ["次はクリアできます"] = "we can clear next pull",
	["もう1回挑戦しましょう"] = "let's try one more time", ["もう一回挑戦しましょう"] = "let's try one more time",
	["ちょっと休憩しませんか"] = "shall we take a short break?",
	["5分休憩しましょう"] = "let's take a 5 min break", ["10分休憩しましょう"] = "let's take a 10 min break",
	["戦闘が解除されません"] = "I'm stuck in combat", ["戦闘状態が解除されません"] = "I'm stuck in combat",
	["画面が固まりました"] = "my screen froze", ["再起動してきます"] = "restarting my game, brb",
	["お待たせしました"] = "sorry to keep you waiting", ["今戻りました"] = "just got back",
	["本当にありがとうございました"] = "thank you so much", ["本当にありがとうございます"] = "thank you so much",
	["ボイスチャットは聞き専でも大丈夫ですか"] = "is listen-only okay in voice chat?",
	["聞き専でも大丈夫ですか"] = "is listen-only okay?", ["聞き専です"] = "I'm listen-only",
	["マイクがミュートになっています"] = "your mic is muted", ["ミュートになっています"] = "you're muted",
	["Discordにリンクを貼りました"] = "I posted the link in Discord",
	["ちょっと体調が悪いので今日は休みます"] = "I'm feeling a bit under the weather so I'll skip today",
	["体調が悪いので今日は休みます"] = "I'm not feeling well so I'll sit out today",
	["体調が悪いです"] = "I'm not feeling well",
	["お大事にしてください"] = "get well soon", ["お大事に"] = "get well soon",
	["仕事が終わりました"] = "just got off work", ["今から入ります"] = "logging in now",
	["遅れてすみません"] = "sorry I'm late", ["すぐ行きます"] = "omw right now",
	["クラウンの交換レートは今いくらですか"] = "what's the current crown exchange rate?",
	["詐欺に気をつけてくださいね"] = "watch out for scammers", ["詐欺に気をつけてください"] = "watch out for scammers",
	["今日はここまでにしておきましょう"] = "let's call it a night", ["今日はここまでにしましょう"] = "let's call it a night",
	["ヴァンパイアの噛みつきをお願いできますか"] = "can I get a vampire bite please?",
	["ウェアウルフの噛みつきをお願いできますか"] = "can I get a werewolf bite please?",
	["ヴァンパイアの噛みつきを無料で譲れます"] = "I have a free vampire bite",
	["ウェアウルフの噛みつきを無料で譲れます"] = "I have a free werewolf bite",
	["無料の噛みつき本当にありがとうございます"] = "thank you so much for the free bite",
	["無料の噛みつきありがとうございます"] = "thanks for the free bite",
	["フェーズ1はとても綺麗でした"] = "phase 1 was very clean",
	["処刑フェーズのためにアルティメットを温存してください"] = "save your ult for execute",
	["攻撃を止めてください"] = "stop dps", ["DPSを止めてください"] = "stop dps",
	["攻撃を待ってください"] = "hold dps",
	["私の合図でウォーホーンを撃ってください"] = "drop war horn on my mark",
	["合図でウォーホーンを撃ってください"] = "drop war horn on my mark",
	["ボスの攻撃を避けてください"] = "dodge the boss's attacks",
	["重攻撃をブロックしてください"] = "block the heavy attack",
	["バフをかけ直してください"] = "please rebuff",
	["ギミックを説明しますね"] = "let me explain the mechanics",
	["誤解しないでください"] = "don't get me wrong",
	["もう一度挑戦しましょう"] = "let's try again",
	["5分間の休憩を取りましょう"] = "let's take a 5 minute break",
	["ギルドホールに試練用ダミーはありますか"] = "do you have a trial dummy in the guild hall?",
	["バッグも銀行もいっぱいです"] = "both my bag and bank are full",
	["ゲームが強制終了しました"] = "my game crashed",
	["コントローラーの電池が切れました"] = "my controller battery died",
	["30秒ください"] = "give me 30 seconds",
	["少し時間をください"] = "give me a moment",
	["ブルースクリーンが出たのでPCを再起動しています"] = "got a blue screen, restarting my PC",
	["キックしないでください"] = "please don't kick me",
	["来週の新しい試練が楽しみです"] = "I'm excited for the new trial next week",
	["水分補給を忘れずに"] = "remember to stay hydrated",
	["停電して落ちました"] = "my power went out and I disconnected",
	["ルーターを再起動してきます"] = "restarting my router, brb",
	["書記はもう解放しましたか"] = "have you unlocked scribing yet?",
	["ルミナスインクはどこで集められますか"] = "where can I farm luminous ink?",
	["今週のギルド抽選会に参加しました"] = "I entered this week's guild raffle",
	["今週の会費をギルド銀行に預けました"] = "I deposited my weekly dues in the guild bank",
	["Discordサーバーで参加登録してください"] = "please sign up on our discord server",
	["控えメンバーを2人募集しています"] = "looking for two backups",
	["今夜は初心者歓迎の練習ランです"] = "tonight is an open learning run, beginners welcome",
	["装備の上限はCP160なのでそれまで待った方がいいですよ"] = "gear caps at CP 160, so wait until then",
	["装備の上限はCP160です"] = "gear caps at CP 160",
	["いつウォーホーンを撃てばいいか教えてください"] = "let me know when to drop war horn",
	["残すべきか売るべきか迷っています"] = "I'm not sure whether to keep it or sell it",
	["間違っていたら訂正してください"] = "correct me if I'm wrong",
	["神々特性の秩序の怒りセットをクラフトしてもらえますか"] = "can someone craft me Order's Wrath in divines?",
	["秩序の怒りセットをクラフトしてもらえますか"] = "can someone craft me Order's Wrath?",
	["研究用にニルンホーンの剣を作ってもらえますか"] = "can someone craft a nirnhoned sword for research?",
	["不要なドロップ品があればステッカーブック用に譲ってもらえますか"] = "could I have any unwanted drops for my sticker book?",
	["ステッカーブック用に譲ってもらえますか"] = "could I have that for my sticker book?",
	["タンクかヒーラーを担当できます"] = "I can flex tank or healer",
	["あと1人分の空きはありますか"] = "got room for one more?",
	["急用ができたのでこのボスの後で抜けます"] = "something came up, I have to drop group after this boss",
	["ドロップ品は全部早い者勝ちです"] = "all my drops are up for grabs",
	["テルヴァーを銀行に預けてから中央に行きましょう"] = "let's bank our Tel Var before heading to the center",
	["防衛APティックまで内門を守りましょう"] = "let's hold the inner keep for the defensive tick",
	["次の旗へ一緒に移動しましょう"] = "let's rotate to the next flag together",
	["ラグスパイクのせいで全滅しました"] = "we wiped because of a lag spike",
	["ボスがもうすぐ発狂します"] = "the boss is about to enrage",
	["一気に削ってください"] = "burn it down now",
	["前回の続きから再開しましょう"] = "let's pick up where we left off",
	["割り込んで申し訳ありません"] = "excuse me for interrupting",
	["あらかじめありがとうございます"] = "thank you in advance",
	["ヴェロシのアミュレットはアルカニスト最強装備です"] = "Velothi amulet is best in slot for arcanist",
	["防御上限を超えています"] = "you are over the armor cap",
	["次のパッチまで変性クリスタルは温存します"] = "saving my transmutes until the next patch",
	["それなら木曜日に延期しましょう"] = "in that case let's postpone it to Thursday",
	["つまりサブタンク不要ということですか"] = "so does that mean we don't need an off tank?",
	["初ベテラン試練のキャリーありがとうございました"] = "thanks a ton for carrying me through my first vet trial",
	["私はそれで大丈夫です"] = "works for me",
	["ヒーラーを出します"] = "I'll bring my healer",
	["今夜はパスします"] = "count me out tonight",
	["明日早いので"] = "I have to wake up early tomorrow",
	["先に言われてしまいました"] = "you beat me to it",
	["なるほど筋が通っていますね"] = "that checks out",
	["みんなが準備できる前にボスを釣らないでください"] = "make sure not to pull the boss before everyone is ready",
	["威力(強)と脆弱(弱)の維持率を上げましょう"] = "let's keep high uptime on Major Force and Minor Brittle",
	["ボスにバランス崩しを維持してください"] = "keep Off Balance up on the boss",
	["予想よりずっと早くクリアできました"] = "we cleared much sooner than expected",
	["今回のパッチでお気に入りのアドオンが壊れました"] = "this patch broke my favorite add-on",
	["キャリーのお返しにゴールド素材を送りました"] = "I sent you some gold mats in return for the carry",
	["血の牢獄に入ったらすぐに救出してください"] = "break them out of Sanguine Prison immediately",
	["メンテナンスがあと2時間延長されました"] = "maintenance got extended by another two hours",
	["お誕生日おめでとうございます"] = "happy birthday",
	["休暇はどうでしたか"] = "how was your vacation?",
	["おかえりなさい"] = "welcome back",
	["猫がキーボードに飛び乗りました"] = "my cat jumped on my keyboard",
	["キューがついにマッチしたみたいですね"] = "looks like the queue finally popped",
	["ESO Plusの無料トライアルは今やっていますか"] = "is the ESO Plus free trial active right now?",
	["誰か解体助手を出してもらえますか"] = "can someone pull out a ragpicker?",
	["無法者の隠れ家に急いで逃げてください"] = "run to the outlaws refuge quickly",
	["メンテナンスが終わるまであとどのくらいかかりますか"] = "how much longer until maintenance is over?",
	["それはきついですね"] = "that's rough",
	["次はうまくいくといいですね"] = "better luck next time",
	["自分を責めないでください"] = "don't beat yourself up",
	["少し息抜きしましょう"] = "let's take a breather",
	["頑張って耐えてください"] = "hang in there",
	-- Wave 17 (Cycle 195): reflexive, IA/ToT/dungeons, contrast, PvP & idioms
	["自由にどうぞ"] = "help yourself",
	["無理をしすぎないでください"] = "don't push yourself too hard",
	["イベントを楽しんでください"] = "enjoy yourself during the event",
	["無限のアーカイブに行きませんか"] = "anyone up for Infinite Archive?",
	["賛辞の物語のクイックマッチに行きませんか"] = "anyone up for a quick match of Tales of Tribute?",
	["隠しボスを全部倒しましょう"] = "let's kill all secret bosses",
	["トリフェクタ称号を狙っています"] = "going for the trifecta title",
	["死んだからといって全滅とは限りません"] = "just because you died doesn't mean it's a wipe",
	["表バーも裏バーも金強化する必要があります"] = "both front bar and back bar need to be golded",
	["油と肉袋を設置してください"] = "get oils and meatbags up",
	["蘇生キャンプを置いてください"] = "drop a rez camp",
	["みんなの認識を合わせましょう"] = "let's make sure everyone is on the same page",
	["今回はここまでにしましょう"] = "let's call it a day",
	["このボスで切り上げましょう"] = "let's wrap things up after this boss",
	-- Wave 18 (Cycle 205): wishes, housing/antiquities, guild trading, time idioms & raid support sets
	["イベント中に集めておけばよかったです"] = "I wish I had farmed it during the event",
	["そろそろクリアする頃です"] = "it's high time we cleared this",
	["占術と発掘をレベル上げしています"] = "I'm leveling scrying and excavating",
	["本宅を見に来てください"] = "come check out my primary residence",
	["TTC相場を教えてもらえますか"] = "can I get a TTC price check?",
	["代金引換で送ってもらえますか"] = "can you COD it to me?",
	["結局のところ楽しむのが一番です"] = "at the end of the day, it's all about having fun",
	["長い目で見ればお得です"] = "in the long run, it saves gold",
	["これからはボスの後ろに集まりましょう"] = "from now on, let's stack behind the boss",
	["遅かれ早かれドロップしますよ"] = "sooner or later it will drop",
	["ダンジョンの最中です"] = "I'm in the middle of a dungeon",
	["ESO Logsをアップロードしてもらえますか"] = "can you upload the esologs?",
	["メインタンクはターニングタイド装備です"] = "main tank is running Turning Tide",
	["頑張って続けてください"] = "keep at it",
	-- Wave 19 (Cycle 215): inversion, ESO skills, seasonal events & VC/network troubleshooting
	["こんな悪い運は見たことがありません"] = "never have I seen such bad RNG",
	["正直なところ4人用ダンジョンの方が好きです"] = "truth be told, I prefer 4-man dungeons",
	["有刺の罠と不安定な壁を維持してください"] = "keep barbed trap and unstable wall up",
	["イベントチケットを支配人で使ってください"] = "spend your event tickets at the Impresario",
	["ホワイトストレークの騒乱が始まります"] = "Whitestrake's Mayhem is starting",
	["十中八九タンクギミックです"] = "nine times out of ten it's a tank mechanic",
	["無限ロード画面に遭遇しました"] = "I hit an infinite load screen",
	["マイクにエコーがかかっています"] = "your mic is echoing",
	["プッシュトゥトークに切り替えてもらえますか"] = "can you switch to push to talk?",
	["Discordで声が途切れています"] = "you are cutting out in Discord",
	["マイクがミュートになっていますよ"] = "your mic is muted",
	["勝手に先釣りしないでください"] = "please don't ninja pull",
	["偽タンクを引きました"] = "we got a fake tank",
	["デスクトップに強制終了しました"] = "I crashed to desktop",
	-- Wave 20 (Cycle 225): double comparatives, crafting/mats, world events & roster scheduling
	["練習すればするほどDPSが上がります"] = "the more you practice, the higher your DPS gets",
	["ラグがどんどんひどくなっています"] = "the lag is getting worse and worse",
	["クリアが毎週速くなっています"] = "our clears are getting faster each week",
	["クロムめっきと完璧な魚卵を売ります"] = "WTS chromium plating and perfect roe",
	["調査報告書と宝の地図を集めています"] = "I'm collecting survey reports and treasure maps",
	["サマーセットのゲイザーを周回しませんか"] = "anyone want to farm Summerset geysers?",
	["パブリックダンジョンのグループイベントを手伝ってもらえますか"] = "can someone help with the public dungeon group event?",
	["ギミックが常に最優先です"] = "mechanics always come first",
	["今夜のレイドはすごくうまくいきました"] = "tonight's raid went great",
	["コアチームの補充枠を探しています"] = "our core team needs a fill spot",
	["少し遅れています、10分で着きます"] = "running a bit late, I'll be there in 10 mins",
	["Discordのメンバー表に登録してください"] = "please sign up on the Discord roster",
	["レイドの日程を変更する必要があります"] = "we need to reschedule raid night",
	["最低DPS要件は90kです"] = "minimum parse requirement is 90k",
	-- Wave 21 (Cycle 235): teamwork phrasal verbs, BG/IC, Chapters & IRL banter
	["交代でボスを妨害してください"] = "take turns interrupting the boss",
	["残り10パーセントを押し切りましょう"] = "let's power through the last 10 percent",
	["遅れをとりました、追いつくまで待ってください"] = "I fell behind, wait for me to catch up",
	["カオスボールのキューがマッチしました"] = "queue popped for Chaosball",
	["インペリアルシティの下水道で周回しています"] = "farming in the Imperial City sewers",
	["ゴールドロードのストーリーを進めています"] = "working on the Gold Road story",
	["ヒーラーのおかげで誰も死にませんでした"] = "thanks to our healer, nobody died",
	["サーバーラグのせいで延期になりました"] = "postponed due to server lag",
	["ちょっとトイレ休憩してきます"] = "quick bio break, brb",
	["猫がキーボードの上を歩いてしまいました"] = "my cat walked on my keyboard",
	["アルティメットを押し間違えました"] = "I fat fingered my ult",
	["チャットを間違えました、すみません"] = "wrong chat, sorry",
	["遅れてすみません、もうすぐ落ちます"] = "sorry for the delay, I have to log off soon",
	["皆さんイベントに参加してくれてありがとうございます"] = "thank you all for joining the event!",
	-- Wave 22 (Cycle 245): hedges, deduction, Trials, cosmetics & UI/addon support
	["要するにラグで全滅しました"] = "long story short, we wiped because of lag",
	["悪気はないのですがDPSが少し低いです"] = "no offense, but your DPS is a bit low",
	["もう今頃サーバーは復旧しているはずです"] = "the server should be back up by now",
	["ポータル担当が必要です"] = "we need a portal team",
	["カイトヒーラーは誰がやりますか"] = "who is playing kite healer?",
	["氷の檻と炎のブレスに気をつけてください"] = "watch for ice cage and fire breath",
	["武装台でビルドを保存してください"] = "save your build at the armory station",
	["外見変更台で防具を染色しましょう"] = "let's dye our armor at the outfit station",
	["試練に入る前に装備の耐久度を確認してください"] = "check your gear durability before entering the trial",
	["一度も全滅せずにクリアしました"] = "we cleared without wiping once",
	["アドオンがLuaエラーを出しています"] = "my addons are throwing Lua errors",
	["描画距離を下げるとFPSが改善します"] = "lowering view distance helps FPS",
	["アクセシビリティモードをオフにしてください"] = "turn off accessibility mode",
	["キーバインドをやり直す必要があります"] = "I need to redo my keybinds",
	-- Wave 23 (Cycle 255): polite requests, arenas, guild hall, scheduling & combat recovery
	["デイリークエストを共有してもらえますか"] = "would you mind sharing the daily quest?",
	["ヒーラーに切り替えてもいいですか"] = "do you mind if I swap to my healer?",
	["新しいスキル回しに慣れてきました"] = "I'm getting used to the new rotation",
	["今夜ヒーラーが不足しています"] = "we are short on healers tonight",
	["戦闘バグにうんざりしています"] = "I'm fed up with this stuck combat bug",
	["完璧な征服者をついに取りました"] = "I finally got Flawless Conqueror",
	["インベントリがいっぱいです"] = "my inventory space is full",
	["本日のメッセージを確認してください"] = "check the message of the day",
	["午後9時きっかりに開始します"] = "raid starts at 9 pm sharp",
	["明日の朝一番にゴールドを送ります"] = "I'll mail you the gold first thing tomorrow",
	["一度全滅してやり直しましょう"] = "wipe it up, let's reset the fight",
	["柱の後ろで弓兵の射線を切ってください"] = "line of sight the archers behind the pillar",
	["今のは間一髪でした"] = "that was such a close call",
	["最初の挑戦できれいにクリアしました"] = "we got a clean clear on the first try",
	-- Wave 24 (Cycle 265): past modals, meta/QoL, PvP sets, housing & gamer reactions
	["階段に固まるべきでした"] = "we should have stacked on the stairs",
	["これは本当にゲームチェンジャーです"] = "this is an absolute game changer",
	["すごい快適性向上アップデートですね"] = "huge quality of life update",
	["そのセットは絶対に試す価値があります"] = "that set is definitely worth a try",
	["メタ外のビルドでも十分実用的です"] = "off-meta builds are totally viable",
	["ボムブレードに気をつけてください"] = "watch out for the bomb blade",
	["虚ろの都の高級家具商人を見ましたか"] = "did you check the luxury furnisher in Hollow City?",
	["家の設置上限に達してしまいました"] = "I hit the item limit in my house",
	["残りの素材は今夜メールで送ります"] = "I'll mail you the rest of the mats tonight",
	["大成功です、ヒーラーがキャリーしました"] = "big W, healer carried hard",
	["了解、今すぐタンクに切り替えます"] = "say less, swapping to my tank right now",
	["そのタンク圧倒的に上手いですね"] = "that tank is absolutely cracked",
	["一晩中デスなしでした"] = "zero deaths all night",
	["本当にクリアしたなんて信じられません"] = "no shot we actually cleared that",
	-- Wave 25 (Cycle 275): aspectual verbs, crown exchange, social events & raid directions
	["ボスがジャンプした瞬間に回避してください"] = "the moment the boss jumps, dodge roll",
	["現在のクラウン交換レートはいくらですか"] = "what is the current gold to crown ratio?",
	["信頼できる仲介人を使ってください"] = "always use a trusted middleman",
	["モーンホールドでギルドトレーダーを取りました"] = "we won a guild trader in Mournhold",
	["詐欺師を無視リストに入れて通報してください"] = "ignore and report that scammer",
	["土曜日にファッションコンテストを開催します"] = "hosting a fashion contest on Saturday",
	["アリクルのドルメン周回に参加しませんか"] = "anyone joining the Alikir dolmen train?",
	["この試練は断トツで一番難しいです"] = "this trial is by far the hardest",
	["スコアランの準備はほぼできています"] = "we are pretty much ready for the score push",
	["グループ1は左側、グループ2は右側です"] = "group 1 takes left side, group 2 takes right side",
	["メテオを一緒に受け止めてください"] = "soak the meteor together",
	["その場を維持して光線を渡らないでください"] = "hold your position and don't cross the beam",
	["質問があれば遠慮なくささやいてください"] = "don't hesitate to whisper me if you have questions",
	["サブタンクは左側の雑魚を取ってください"] = "off tank grab the adds on the left side",
	-- Wave 26 (Cycle 285): scribing, raid synergies, coaching & trade mail
	["その障壁がなかったら全滅していました"] = "if it weren't for that barrier, we would have wiped",
	["ルミナスインクを集めています"] = "I'm farming luminous ink",
	["エネルギーオーブと血の祭壇を使ってください"] = "hit the energy orb and blood altar synergies",
	["戦いの祈りを維持してください"] = "keep combat prayer up",
	["集中攻撃の前に氷河のコロッサスを撃ってください"] = "drop glacial colossus before the burn phase",
	["裏バーを稲妻の杖に変えてみましたか"] = "have you tried a lightning staff on back bar?",
	["念のためお知らせすると8分で発狂します"] = "just a heads up, boss enrages at 8 mins",
	["滝の後ろに隠しボスがいるのを覚えておいてください"] = "keep in mind there's a secret boss behind the waterfall",
	["メールを確認してください、ポーションを送りました"] = "check your mail, I sent the potions",
	["受信箱がいっぱいでした、再送してもらえますか"] = "my inbox was full, can you resend?",
	["ダンジョン装備は2時間取引可能です"] = "dungeon gear is tradeable for 2 hours",
	["ルミナスインクの今の相場はいくらですか"] = "what's the going rate for luminous ink?",
	["惜しい、あと2パーセントでした"] = "so close, we almost had it at 2 percent",
	["落胆しないでください、どんどん近づいています"] = "don't get discouraged, we are getting closer",
	-- Wave 27 (Cycle 295 — 30-Wave Milestone): meta-discourse, endgame titles & PTS/patch notes
	["さらに悪いことにヒーラーが切断しました"] = "to make matters worse, the healer disconnected",
	["良い面を見るとギミックを覚えられました"] = "on the bright side, we learned the mechanics",
	["振り返ってみると障壁を温存すべきでした"] = "in hindsight, we should have saved barrier",
	["大事なのはみんなが楽しむことです"] = "all that matters is that everyone has fun",
	["前回この試練をやったときはデスなしでした"] = "last time we ran this trial, we had zero deaths",
	["次にボスがテレポートしたら中央に集合です"] = "next time the boss teleports, stack center",
	["ゴッドスレイヤー取得おめでとうございます"] = "huge congrats on getting Godslayer!",
	["ドーンブリンガーの攻略グループを探しています"] = "looking for a Dawnbringer prog group",
	["エンデバーシールがやっと貯まりました"] = "I finally saved enough endeavor seals",
	["新しいPTSパッチノートを読みましたか"] = "did you read the new PTS patch notes?",
	["大きなクラスリワークが来ます"] = "huge class rework is coming",
	["メンテナンス時間は午前4時からです"] = "maintenance window starts at 4 am",
	["ロールバックの補償があるといいですね"] = "hopefully we get compensation after the rollback",
	["すべてを考慮すると良い攻略練習でした"] = "all things considered, it was a great prog night",
	-- Wave 28 (Cycle 315): console shorthand, Cyrodiil calls & modern gamer slang
	["グループを探しています"] = "x",
	["次のプルの準備はいいですか"] = "u ready for the next pull?",
	["グループリーダーのところで蘇生が必要です"] = "need rez on crown",
	["パクトが今チャルマン正門を攻めています"] = "red pushing chal fd right now",
	["ナイス防衛です、みんな"] = "nice hold everyone!",
	["セヤヌス基地が占領開始されました"] = "sej flagged",
	["下水道周回かICボス周回しませんか"] = "anyone doing sewer run or ic boss farm?",
	["このビルドめっちゃ強いです"] = "lowkey this build slaps",
	["さっきの戦闘でボコボコにされました"] = "ngl we got cooked on that fight",
	["ヒーラーが処刑フェーズで大活躍しました"] = "healer popped off in execute",
	["一撃で倒されました"] = "I just got one tapped",
	["裏バーで何を使っていますか"] = "whatcha running on your back bar?",
	["ヒーラーを援護します"] = "I'll peel for the healer",
	["砦から撤退してください"] = "bail out of the keep",
	-- Wave 29 (Cycle 325): Cyrodiil siege, banter, copula-less questions & meta balance
	["チャルマンの外壁が突破されました"] = "outer wall breached at chal",
	["砦はもう安全です、ナイス防衛"] = "keep is safe now, good defense",
	["橋で敵を圧倒しました"] = "they got steamrolled at the bridge",
	["そのボマー即座に倒されましたね"] = "that bomber got clapped instantly",
	["今どこにいますか、祠で待っています"] = "where u at? waiting at the wayshrine",
	["今夜の試練に参加しますか"] = "u coming to the trial tonight?",
	["誓約の後で何をしますか"] = "what u doing after pledges?",
	["そういう時もありますよ、気にしないで"] = "it be like that sometimes, don't sweat it",
	["ナイスプレイ、きれいな奇襲でした"] = "fair play, super clean gank",
	["アルカニストのビームビルドまだ強すぎます"] = "arcanist beam build is still overtuned",
	["前回のパッチでそのセット徹底的に弱体化されました"] = "they gutted that set in the last patch",
	["表バーにステータス用セットを使っています"] = "running a stat stick on front bar",
	["ワールドボスのために私にテレポートしてください"] = "tp to me for the world boss",
	-- Wave 30 (Cycle 335): idiomatic verbs, combat phases, curated drops & guild social
	["最後のプルで本当にやり遂げましたね"] = "we actually pulled it off on the last pull!",
	["シロディールのラグにもう我慢できません"] = "I can't put up with this Cyrodiil lag anymore",
	["新しいタンクに優しくしてあげてください"] = "take it easy on the new tank",
	["シールドフェーズを飛ばしました"] = "we skipped the shield phase",
	["無敵フェーズ中はアルティメットを温存してください"] = "save ults during the immune phase",
	["キュレートドロップのおかげでコンプしました"] = "finished my sticker book thanks to curated drops",
	["再構築は変性クリスタル25個だけです"] = "reconstructing only costs 25 transmutes",
	["中装5部位と軽装2部位を使っています"] = "running 5 medium and 2 light armor pieces",
	["戻ってきてくれて嬉しいです"] = "glad you are back!",
	["最近どうしていましたか"] = "what have you been up to lately?",
	["特に何もないよ、デイリー依頼をしています"] = "nothing much, just doing daily writs",
	["まあまあ順調です、ハウジングが終わりました"] = "can't complain, finished my housing project",
	["もっと良い戦略を考えましょう"] = "let's come up with a better strategy",
	["レイドでみんなに会えなくて寂しかったです"] = "we missed you guys in raid!",
	-- Wave 31 (Cycle 345 — 35-Wave Milestone): raid leadership, niche roles & comparisons
	["もう一回挑戦しましょう、今夜最後のプルです"] = "let's give it one more shot, last pull of the night",
	["今夜お疲れ様でした、来てくれてありがとう"] = "great effort tonight everyone, thanks for coming!",
	["マイルゲートで大集団に押し潰されました"] = "we got zerged down at the milegate",
	["扉が閉まってボス部屋から締め出されました"] = "got locked out of the boss room when the door closed",
	["ECネクロとゼンコシュDKが必要です"] = "we need an EC cro and a Zenkosh DK",
	["雑魚用構成からボス用構成に切り替えてください"] = "switch from your trash setup to your boss setup",
	["試練に出せる状態になっています"] = "I'm trial ready",
	["今週の抽選会の特賞は100万ゴールドです"] = "grand prize for this week's raffle is 1 million gold!",
	["抽選会当選者のみなさんおめでとうございます"] = "congrats to our raffle winners!",
	["秩序の怒りとニルンの柱で間違いありません"] = "you can't go wrong with Order's Wrath and Pillar of Nirn",
	["文句なしでソロアリーナ最強です"] = "hands down the best option for solo arenas",
	["念のためのお知らせです、今夜8時締切です"] = "friendly reminder, deadline is tonight at 8 pm",
	["ポーションを補充して装備を修理してください"] = "restock potions and repair your gear",
	["専任ヒーラーに変えたら天と地ほどの差でした"] = "switching to a dedicated healer made a night and day difference",
	-- Wave 32 (Cycle 355): tether/puzzle mechs, guild recruitment & idioms
	["どうしてもウィービングのリズムが掴めません"] = "for the life of me, I can't get this weaving rhythm down",
	["処刑フェーズは安全策を取って欲張らないようにしましょう"] = "let's play it safe on execute and not get greedy",
	["本当にギリギリでした、タイマー残り1秒でした"] = "that was cutting it really close, one second left on the timer!",
	["今夜はここで切り上げましょう"] = "let's call it quits for tonight",
	["すぐに詠唱を妨害して、さもないとボスが全回復します"] = "interrupt the channel right away or the boss heals to full",
	["テザーで繋がれたら離れて走って切ってください"] = "if you get tethered, run apart to break the tether",
	["割り当てられた感圧板に立ってください"] = "stand on your assigned pressure plate",
	["ルーンパネルを踏んで導管を作動させてください"] = "step on the rune pads to activate the conduit",
	["会費なし、初心者歓迎、全レベル歓迎です"] = "no dues, new player friendly, all levels welcome!",
	["ゲーマータグを教えるか招待希望とささやいてください"] = "drop your gamertag or whisper for invite",
	["グループに合う方で大丈夫です、タンクでもヒーラーでもやります"] = "whatever works for the group, I'm down to tank or heal",
	-- Wave 33 (Cycle 365): crafting, potions, trade & gear locking
	["ニルンホーン特性の金強化業火の杖を作ってもらえますか"] = "can someone craft me a golded inferno staff with nirnhoned trait?",
	["素材込み、チップ歓迎です"] = "mats included, tips appreciated!",
	["クラフト料金なし、自分の素材だけ用意してください"] = "no crafting fee, just provide your own mats",
	["3種回復ポーションか呪文クリティカルポーションはいくらですか"] = "how much for tri-pots or spell crit pots?",
	["武器クリティカルポーションと行動妨害耐性ポーションが必要です"] = "I need weapon crit pots and immovability pots",
	["ハケイジョのルーンの余りはありますか"] = "does anyone have extra hakeijo runes?",
	["素材をメールしてくれればすぐに装備を送り返します"] = "mail me the mats and I'll send the gear right back",
	["お釣りは取っておいてください、素早いクラフトありがとう"] = "keep the change, thanks for the quick craft!",
	["前払いでゴールドを求める詐欺師に気をつけてください"] = "watch out for scammers asking for gold up front",
	["間違って分解しないように装備をロックしてください"] = "lock your gear so you don't decon it by mistake",
	["すぐにあなたのためにクラフトしますね"] = "let me get that crafted for you right away",
	-- Wave 34 (Cycle 375): raid countdowns, ult calls & combat execution
	["カウントダウン3、2、1、プル！"] = "countdown in 3 2 1 pull!",
	["プルの前に全員事前バフと事前ポーションをお願いします"] = "everyone pre-buff and pre-pot before the pull",
	["3でアルティメット一斉投入、コロッサスと角笛を同時に"] = "ult dump on 3, drop colo and warhorn together",
	["次のバーンフェーズまでアルティメットを温存して"] = "hold ults for the next burn phase",
	["角笛はあと5秒で使用可能です、準備できたらコールして"] = "horn up in 5 seconds, call horn when ready",
	["コロッサス使用可能、ボスに脆弱(強)入りました"] = "colo up, major vuln on boss now!",
	["25パーセントで処刑スキルに切り替えてください"] = "swap to execute skills at 25 percent",
	["回復雑魚を先に集中攻撃して、そのあとボスを範囲攻撃で"] = "hard focus the healer add first, then cleave the boss",
	["ボスを角に釣ってグループと逆向きにしてください"] = "pull boss to the corner and turn it away from the group",
	["戦いの祈りのためにボスの背後にぴったり密集して"] = "stack tight on boss butt for heals and combat prayer",
	["重攻撃が着弾したらブロックを解除してください"] = "drop block after the heavy attack lands",
	["みんなナイスリカバリー、綺麗なクリアでした！"] = "good recovery everyone, clean clear!",
	-- Wave 35 (Cycle 385): nuanced conversation, discourse markers & idioms
	["このボスはヒーラーよりタンクをやりたいです"] = "I'd rather tank than heal on this boss",
	["ここでは範囲攻撃ではなく単体ダメージがもっと必要です"] = "we need more single target damage as opposed to AoE here",
	["それで思い出した、ログアウト前に馬に餌をあげなきゃ"] = "that reminds me, I need to feed my horse before logging off",
	["念のため言っておくと、先月弱体化について警告しましたよ"] = "for the record, I warned everyone about the nerf last month",
	["簡単に言うと、赤い範囲から離れていれば大丈夫です"] = "to put it simply, just stay out of the red circles",
	["念願のクリアでした、待った甲斐がありました！"] = "that clear was a long time coming, totally worth the wait!",
	["やっと戦闘状態が解けないバグを直してくれましたね！"] = "about damn time they fixed the stuck in combat bug!",
	["少なくともリセット前にデイリーのイベントチケットを取って"] = "at the very least, grab your daily event tickets before reset",
	["どうにもならなければ盾をセットして押し切りましょう"] = "if all else fails, we can just slot a shield and power through",
	["ところで、ギルドトレーダーの入札は2時間後に締切です"] = "by the way, guild trader bids close in two hours",
	["本サーバーに実装されるまで話半分に聞いておいてください"] = "take it with a grain of salt until it hits live",
	-- Wave 36 (Cycle 395 — 40-Wave / 400-Cycle Milestone): cross-domain stress audit
	["Pingが999+に跳ね上がってログイン画面に追い出されました"] = "my ping jumped to 999+ and I got booted to the login screen",
	["5分休憩を取りましょう、そうすれば水を取ったり修理できます"] = "let's take a five minute break so everyone can grab water and repair",
	["料理バフを食べて武器をチャージするのを忘れないでください"] = "don't forget to eat your food buff and recharge your weapons",
	["ついに21m試練用ダミーで120kを出しました！"] = "I finally hit 120k on the 21m trial dummy!",
	["要するに、ちょうど5パーセントでタンクが切断されました"] = "long story short, the tank disconnected right at 5 percent",
	["興味本位ですが、その神話アイテムにどのくらいかかりましたか"] = "out of curiosity, how long did it take you to farm that mythic?",
	["最良なら2プルでクリア、最悪でも別の日に練習しましょう"] = "best case scenario we clear in two pulls, worst case we prog another night",
	["ウェアウルフの噛みつきを探しています、チップ払います"] = "looking for a werewolf bite, willing to tip",
	["皇帝砦で皇帝交代が来ています、ドミニオン全員集合"] = "emp flip incoming at emp keep, all yellow regroup",
	["旗のボマーに気をつけて、散開して！"] = "watch out for bombers on the flag, spread out!",
	-- Wave 37 (Cycle 405): casual chat slang, quick reactions & how-long-take
	["トリフェクタを取るのにどのくらいかかりましたか"] = "how long did it take you to get the trifecta?",
	["今夜私も入れてください、ヒーラーで登録お願いします"] = "count me in for tonight, sign me up as healer!",
	["そのダンジョンは絶対パスです、最終ボスが嫌いです"] = "hard pass on that dungeon, I hate the last boss",
	["うわ痛すぎる、1パーセントで全滅しました！"] = "big oof, we wiped at 1 percent!",
	["それはつらいですね、ノーデスまであと少しだったのに"] = "feels bad man, we were so close to the no death",
	["いつでも大丈夫です、準備できたら連絡してください"] = "I'm down whenever, just hit me up when you're ready",
	["開始5分前にちょっと事前に知らせてください"] = "just give me a heads up five minutes before we start",
	["お安い御用です、誰にでもあることですよ"] = "no sweat, happens to the best of us",
	["今夜は運が渋いです、10周してもドロップなしです"] = "rough RNG tonight, zero drops after ten runs",
	["やっぱりいいです、銀行で見つかりました！"] = "nvm, I found it in my bank!",
	-- Wave 38 (Cycle 415): endgame trial mechanics (portal, bridge, kite, tomb, whirlpool)
	["ポータル担当は準備して、あと10秒でポータルが湧きます"] = "portal team get ready, portal spawns in 10 seconds!",
	["グループを左の橋と右の橋に分けてください"] = "split group into left bridge and right bridge",
	["橋フェーズが終わったら角笛のために中央に集合して"] = "meet middle after the bridge phase for warhorn",
	["メインタンクが前方カイト、サブタンクが後方カイト担当です"] = "main tank takes front kite, off tank takes back kite",
	["氷の墓の中の人を全回復させてください"] = "heal the person inside the ice tomb to full",
	["光線が中央に届く前に鏡を揃えてください"] = "align the mirrors before the beam hits the center",
	["サメを倒して渦潮から離れてください"] = "kill the sharks and stay out of the whirlpool",
	["ボスが反対側にテレポートしたら左右を入れ替えて"] = "swap sides when the boss teleports across the room",
	["ポータル終わりました、今上の階に戻っています"] = "portal is clear, coming back upstairs now!",
	["まだボスを削りすぎないで、先に中ボスを倒してください"] = "don't push boss yet, finish the mini first",
	-- Wave 39 (Cycle 425): guild operations, onboarding, Discord & bank
	["ギルドへようこそ！参加してくれて嬉しいです！"] = "welcome to the guild! glad to have you with us!",
	["ボイスチャットは聞き専OK、試練周回はマイク不要です"] = "voice chat is listen only, no mic required for trial runs",
	["今夜補充ヒーラーを1名募集、招待はオフィサーまで"] = "we need one fill healer for tonight, whisper an officer for invite",
	["ギルド銀行アクセスは2週間後に正規メンバーで解放されます"] = "guild bank access unlocks after two weeks as a full member",
	["余った素材やゴールドをギルド銀行に寄付歓迎です"] = "feel free to donate spare mats or gold to the guild bank",
	["メモを残さない場合、14日間の長期未ログイン規定があります"] = "we have a 14 day inactivity policy unless you leave a note",
	["認証チャンネルにDPS測定スクショを提出してください"] = "submit your parse screenshot in the verification channel",
	["初心者講習レイドを企画してくれたリーダーに感謝！"] = "shout out to our raid lead for organizing these teaching runs!",
	["みんなを生かし続けてくれたヒーラーに心から感謝します！"] = "huge shoutout to the healers for keeping us alive!",
	-- Wave 40 (Cycle 435): complex English syntax, concession & idiomatic adverbs
	["難しいわけではないんです、ただタイミングがきついだけです"] = "it's not that the fight is hard, it's just that the timing is tight",
	["それだけでなく、処刑フェーズで追加の雑魚も湧きます"] = "not only that, the boss also spawns extra adds during execute",
	["夜更かしすることになっても今夜クリアする必要があります"] = "we need to clear tonight, even if it means staying up late",
	["タンクセットに関して言えば、潮の変わり目が今でも最強です"] = "as far as tank sets go, Turning Tide is still top tier",
	["私としては、ベテランダンジョンならワンバービルドで十分です"] = "as far as I'm concerned, one-bar builds are fine for vet dungeons",
	["誰かが橋から落ちるたびに思わず笑ってしまいます"] = "I can't help but laugh every time someone falls off the bridge",
	["遅かれ早かれシロディールではみんな戦闘状態が解けなくなります"] = "sooner or later, everyone gets stuck in combat in Cyrodiil",
	["長い目で見ればポーションは自作する方がゴールドを節約できます"] = "in the long run, crafting your own potions saves a ton of gold",
	["ときどき気分転換にワーデンに戻して遊んでいます"] = "from time to time, I switch back to my warden just for fun",
	["長い話を短くすると、最後のプルでトリフェクタを取りました"] = "to make a long story short, we got the trifecta on our last pull",
	-- Wave 41 (Cycle 445 — 45-Wave / 450-Cycle Milestone): cross-domain audit
	["魂石をほとんど切らしています、10個ほど分けてもらえますか"] = "I'm almost out of soul gems, can someone spare ten?",
	["戦闘中にコントローラーの充電が切れました、10秒待って！"] = "my controller just died mid fight, give me ten seconds!",
	["準備完了です、クラフト装備はメールを確認してください"] = "you're all set, check your mail for the crafted gear",
	["最終ボスを釣る前に素早く準備確認をしてもいいですか"] = "can we do a quick ready check before pulling the final boss?",
	["あの新しい神話アイテムはPvPで強すぎて絶対弱体化されます"] = "that new mythic is busted in PvP, it's definitely getting nerfed",
	["皆さんお疲れさまでした、また来週の同じ時間に会いましょう"] = "gg everyone, see you all same time next week!",
	["気をつけて、残りの週末を楽しんでくださいね！"] = "take care and have a great rest of your weekend!",
	["南の門からパクトの大集団が来ています、油を使って！"] = "red zerg incoming from south gate, man the oils!",
	["今すぐ砦の裏に前線キャンプが必要です"] = "we need a forward camp behind the keep right now",
	["予備の攻城修理キットありますか？壁が15パーセントです"] = "anyone got a spare siege repair kit? wall is at 15 percent",
	-- Wave 42 (Cycle 455 — Live PS5 Cyrodiil Feedback #2): real console chat patterns
	["私が出せるダメージ以上に回復してきます"] = "they heal more than I can dmg",
	["彼は悪いプレイヤーじゃないよ、しかもDKだし"] = "he not a bad player plus he a DK",
	["彼がそうだとは一度も言っていません"] = "never said he was",
	["破城槌に来てください"] = "come 2 ram pls",
	["砦の壁を100%にしてくれた人に心から感謝します"] = "big shoutout to whoever has the keeps walls 100%",
	["ログインするとき普段これをやっています、ありがとう"] = "I usually do this when I log, ty",
	["ニケリ基地の後でそこに行きます"] = "be there after nik",
	["すぐそこに行きます"] = "be right there",
	["ローベック砦の資源拠点にいます"] = "im at roe rss",
	["バトルグラウンド用ヒーラーしかいません、シロディール用はまだです"] = "I only have battle ground healers, never tried for a cyro one",
	-- Wave 43 (Cycle 465): console Cyrodiil shorthand & PvP calls
	["今すぐチャルマン砦の正門に向かっています、キャンプ必要"] = "omw 2 chal fd rn, need camp",
	["アッシュ砦の内門で修理が必要です、壁が20パーセントです"] = "need reps on ash inner, wall is at 20 percent",
	["フェアユール砦でいい攻撃ティックでした、いい戦いでした"] = "nice o tick at fare, gg",
	["パクト勢がニケリ基地製材所を奪っています、誰か近くにいますか"] = "reds flipping nik lm, anyone close?",
	["チャルマン砦は安全です、次はブリンドル砦に向かいます"] = "chal clear, moving 2 brin next",
	["キルを追いかけないで、旗に乗ってください！"] = "stop chasing kills and get on the flag!",
	["突破口を守って、燃え盛る油が設置されました！"] = "hold the breach, oil is up!",
	["今走っているボールグループありますか？グループ希望"] = "any ball group running rn? x",
	-- Wave 44 (Cycle 475): housing, antiquities, fashion, companions & solo arenas
	["ついにエンバーとのコンパニオン親密度が最大になりました！"] = "I finally maxed out companion rapport with Ember!",
	["オーケンソウルの古遺物の手がかりはどこで落ちますか"] = "where does the antiquity lead for Oakensoul drop?",
	["今アルテウムで占術と発掘のレベル上げをしています"] = "leveling scrying and excavation in Artaeum right now",
	["この金色の手がかりの発掘現場はどこですか"] = "where is the dig site for this golden lead?",
	["この家具を置けるように装飾権限をもらえますか"] = "can you give me decorator permissions so I can place this furnishing?",
	["いつでも本宅に遊びに来てください、ギルドメンバー全員歓迎です"] = "feel free to visit my primary home anytime, open to all guildies!",
	["その胴スタイルの染料は何ですか？外見めちゃくちゃかっこいい！"] = "what dye is that on your chest motif? your outfit looks sick!",
	["ベテランメイルストロームで初のノーデス完璧クリア達成！"] = "just finished my first flawless run in vet Maelstrom Arena!",
	["ヴァテシュラン洞窟はエッセンスバフを集めるとずっと楽です"] = "Vateshran Hollows is way easier once you grab the essence buffs",
	["最初の挑戦で宝箱からレアな手がかりが出ました！"] = "I got the rare lead from a treasure chest on my first try!",
	-- Wave 45 (Cycle 485): advanced conversational clauses, supposition & concession
	["どうりで全滅したわけです、誰も詠唱敵を妨害していませんでした"] = "no wonder we wiped, nobody was interrupting the caster!",
	["どうりでこのセットはギルドトレーダーでとても高いわけです"] = "it's no wonder this set is so expensive on guild traders",
	["ハードモード練習でヒーラー3人編成にしたらどうでしょう"] = "what if we run three healers for the hard mode prog?",
	["サーバーラグにもかかわらず初回でクリアしました"] = "we cleared on the first try despite the server lag",
	["クラスに関係なく誰でもノーマル試練に参加できます"] = "regardless of your class, anyone can join our normal trials",
	["処刑フェーズで誰か死んだ場合に備えて魂石を余分に持ってきて"] = "bring extra soul gems just in case someone dies during execute",
	["いいですね、そうしましょう、10分後にDiscordで！"] = "sounds like a plan, see you in Discord in ten minutes!",
	["待って、あなたの騎乗速度についていけません！"] = "wait up, I can't keep up with your mount speed!",
	["次のチャプターの前にメインストーリーに追いつこうとしています"] = "trying to catch up with the main story before the next chapter",
	["2回全滅したのに、今夜みんな大幅に上達しましたね"] = "even though we wiped twice, everyone improved a ton tonight",
	-- Wave 46 (Cycle 495 — 50-Wave / 500-Cycle Grand Milestone & v1.8.0 Release)
	["変性クリスタル集めにランダムベテランダンジョン行く人いますか"] = "anyone down to run daily random vet dungeons for transmutes?",
	["予備のワックスか鍛造用合金をTTC相場で売ってくれる人いますか"] = "anyone have spare wax or alloy to sell for TTC price?",
	["コーヒー淹れて5分後にすぐ戻ります"] = "gonna grab a quick coffee and be right back in five minutes",
	["彼はスタミナテンプラーで110kを出しました！"] = "he pulled 110k on a stamina templar!",
	["今月で一番楽しいレイドナイトでした"] = "hands down the most fun raid night we've had all month",
	["チャルマン砦の内門突破、全員中に入って破城槌を燃やして"] = "chal inner breached, everyone get inside and burn the rams!",
	["グループリーダーは誰ですか？グループ招待ください、x"] = "who has crown? can I get a group invite please, x",
	["ブリーカーズがドミニオンに占領開始されました、防衛者急募"] = "bleakers flagged by yellow, need defenders asap",
	["みんなお疲れ様でした、シロディール楽しかった、また明日！"] = "gg everyone, fun night in cyro, see you tomorrow!",
	-- Wave 47 (Wave 51 blind-test hardening): embedded or-questions, take <NP>, mid-pull & clap
	["フェアユールが攻撃中かドミニオンが全滅したか誰か知ってますか"] = "anyone know if fare is still lit or did yellow wipe?",
	["コアチームでvSS HMをクリアするのにどのくらいかかりましたか"] = "how long did it take your core team to clear vSS HM?",
	["ごめん、Ping999+でプル中に追い出されました！"] = "sorry my ping jumped to 999+ and I got booted mid pull!",
	["試練が難しすぎるわけじゃない、もっと練習が必要なだけです"] = "it's not that the trial is too hard, we just need more practice",
	["彼は神話アイテムなしでパクト勢3人をボコボコにしました"] = "he isn't even running a mythic and still clapped three reds",
	["アッシュ農場でこんなに多くのボマーを見たのは初めてです"] = "never seen so many bombers at ash farm before",
	-- Wave 48 (Wave 52 / v1.8.1): running <dur> late, way <adj>, work tomorrow morning, hitting CP/k & channel
	["ごめん10分遅れています、今日渋滞がひどくて"] = "sorry I'm running ten minutes late, traffic was terrible",
	["5分遅れます、先にはじめていてください"] = "I'm running 5 mins late, start without me",
	["その家具の設計図は高すぎます、イベント終了まで待って"] = "that furnishing blueprint is way overpriced, wait until the event ends",
	["今夜は切り上げます、明日の朝仕事があるので、また後で！"] = "gonna call it a night, work tomorrow morning, catch you guys later!",
	["CP 160到達おめでとう！これでエンド装備を集められますね"] = "congrats on hitting CP 160! now you can farm endgame gear",
	["詠唱が終わる前にキャスター雑魚を妨害するのを忘れずに"] = "don't forget to bash the caster add before it finishes its channel",
	-- Wave 49 (Wave 53 PS5 Live Feedback #3): Cyrodiil shorthand & everyday live chat
	["ファラガット砦は大丈夫です"] = "farr g",
	["カーマラ基地の正門2分、ごめん"] = "car fd 2 mins mb",
	["学院を救ってくれてありがとう"] = "thanks for saving the academy",
	["チケットを提出することこそが正解です"] = "submitting tickets is the way",
	["バーストタイミングを合わせることがすべてです"] = "all about timing burst windows",
	["どうやってキルを確認しますか"] = "how u check kills",
	["いっそそうしよう"] = "might as well",
	["全力全開"] = "all gas",
	["それでもね"] = "still though",
	["ドーンプリズムの鍵を送ってください、ありがとう"] = "send me dawnprism key thanks",
	["実はうん、たぶんログアウトします"] = "actually yeah prolly will get off",
	-- Wave 50 (Wave 54 PS5 Live Feedback #4): idioms, ESO skills & everyday live chat
	["疲れているようですね"] = "you sound tired",
	["良い面を見ましょう"] = "look on the bright side",
	["一本取られましたね"] = "got me there",
	["うまいね、兄弟"] = "good one bro",
	["敬礼、相棒"] = "o7 dawg",
	["寝る時間"] = "bedtime",
	["銀の矢はどうなっているんですか"] = "what is up with silver shards?",
	["それは33k超えでした"] = "it was over 33k",
	["無限の武器ダメージスタック"] = "infinite weapon dmg stack",
	-- Wave 51 (Wave 55 PS5 Live Feedback #5): Group Finder, 100% adverb & 1-shotting
	["ナジ・カルディーシュのセット周回、グループ検索にて"] = "naj farming set gf",
	["グループ検索を確認してください"] = "check gf",
	["昨日彼は間違いなくそうでした"] = "he 100% was yesterday",
	["彼はムチで一撃で倒していました"] = "he was 1 shotting with whip",
}

-- Everyday chat the dictionary does not read well on its own.
for japanese, english in pairs({
	["草"] = "lol", ["笑"] = "lol", ["ｗｗ"] = "lol", ["ｗｗｗ"] = "lol", ["やばい"] = "omg", ["ヤバい"] = "omg",
	["マジ"] = "seriously", ["マジで"] = "seriously", ["おつ"] = "gg", ["乙"] = "gg", ["よろ"] = "hi",
	["ドンマイ"] = "nt", ["いいね"] = "nice",
	["お腹すいた"] = "I'm hungry", ["お腹空いた"] = "I'm hungry", ["腹減った"] = "I'm hungry",
	["準備できた"] = "ready", ["準備できました"] = "ready", ["準備OK"] = "ready", ["準備完了"] = "ready",
	["準備はいいですか"] = "ready?", ["準備いい"] = "ready?",
	["助かりました"] = "that helped, ty", ["助かった"] = "that helped, ty", ["助かる"] = "that helps, ty",
	["ありがとうございました"] = "thank you", ["最高"] = "awesome", ["最高です"] = "awesome",
}) do
	EXPRESSIONS[japanese] = english
end

-- Nouns, with the English chat uses for them.
local NOUNS = {
	-- keeps, outposts, towns
	["チャルマン砦"] = "chal", ["アリウス砦"] = "arrius", ["キングクレスト砦"] = "kc", ["ファラガット砦"] = "farra",
	["ブルーロード砦"] = "brk", ["ドレイクロー砦"] = "drake", ["セヤヌス基地"] = "sej", ["ハルルン基地"] = "ho",
	["ブラックブート砦"] = "bb", ["ブラッドメイン砦"] = "bm", ["フェアユール砦"] = "fare", ["ローベック砦"] = "roe",
	["アレッシア砦"] = "alessia", ["ブリンドル砦"] = "brindle", ["ニケリ基地"] = "nikel", ["カーマラ基地"] = "carmala",
	["ウォーデン砦"] = "warden", ["レイレス砦"] = "rayles", ["グレイドミスト砦"] = "glade", ["アッシュ砦"] = "ash",
	["アレスウェル砦"] = "ales", ["ドラゴンクロー砦"] = "dragon", ["侵入者の基地"] = "bleaks",
	["ウィンターズ・ピークス基地"] = "wp", ["ブルーマの街"] = "bruma", ["ブルーマ"] = "bruma",
	["クロップスの街"] = "cropsford", ["ヴラスタルスの街"] = "vlastarus", ["インペリアルシティ"] = "ic",
	["チャルマン"] = "chal", ["アリウス"] = "arrius", ["キングクレスト"] = "kc", ["ファラガット"] = "farra",
	["ブルーロード"] = "brk", ["ドレイクロー"] = "drake", ["ブラックブート"] = "bb", ["ブラッドメイン"] = "bm",
	["フェアユール"] = "fare", ["ローベック"] = "roe", ["アレッシア"] = "alessia", ["ブリンドル"] = "brindle",
	["グレイドミスト"] = "glade", ["アレスウェル"] = "ales", ["ドラゴンクロー"] = "dragon",
	-- keep structure and resources
	["正門"] = "fd", ["裏門"] = "bd", ["内門"] = "inner", ["内郭の扉"] = "ifd", ["外壁"] = "outer",
	["通用門"] = "postern", ["壁"] = "wall", ["門"] = "door", ["旗"] = "flag",
	["資源"] = "rss", ["リソース"] = "rss", ["農場"] = "farm", ["鉱山"] = "mine", ["製材所"] = "lm",
	["鉱山サイド"] = "ms", ["製材所サイド"] = "ls", ["農場サイド"] = "fs", ["マイルゲート"] = "milegate", ["橋"] = "bridge",
	-- siege and camps
	["破城槌"] = "rams", ["燃え盛る油"] = "oils", ["油"] = "oils", ["攻城兵器"] = "siege",
	["カタパルト"] = "catas", ["トレビュシェット"] = "trebs", ["バリスタ"] = "ballistas", ["肉袋"] = "meatbags",
	["前線キャンプ"] = "camp", ["テント"] = "camp", ["キャンプ"] = "camp", ["修理キット"] = "repair kits",
	["塁壁石工修理キット"] = "wall repair kits", ["扉維持用木工修理キット"] = "door repair kits",
	-- the war
	["皇帝"] = "emp", ["星霜の書"] = "scroll", ["ヴォレンドラング"] = "hammer", ["トランシタスの祠"] = "transitus",
	["大集団"] = "zerg", ["ボールグループ"] = "ball group", ["敵"] = "enemy", ["ボマー"] = "bomber",
	["ガンカー"] = "ganker", ["ドミニオン"] = "ad", ["カバナント"] = "dc", ["パクト"] = "ep",
	["アルドメリ・ドミニオン"] = "ad", ["ダガーフォール・カバナント"] = "dc", ["エボンハート・パクト"] = "ep",
	["グループリーダー"] = "crown", ["クラウン"] = "crown", ["リーダー"] = "crown",
	-- roles and group
	["タンク"] = "tank", ["ヒーラー"] = "healer", ["DPS"] = "dps", ["グループ"] = "group", ["みんな"] = "everyone",
	["蘇生"] = "rez", ["食事"] = "food", ["雑魚"] = "adds",
	["私"] = "me", ["ここ"] = "here", ["そこ"] = "there", ["ヒール"] = "heal", ["回復"] = "heal",
	-- determiners read as the word before the noun: このダンジョン -> this dungeon
	["この"] = "this", ["その"] = "that", ["あの"] = "that", ["どの"] = "which",
	["次の"] = "next", ["前の"] = "previous", ["最後の"] = "last", ["最初の"] = "first",
}

-- Predicates. {np} is where the noun phrase goes; a template without {np} ignores it.
-- The polite and casual endings players actually type are listed as separate keys.
local PREDICATES = {}

local function Predicate(template, ...)
	for index = 1, select("#", ...) do
		PREDICATES[select(index, ...)] = template
	end
end

Predicate("{np} lit", "攻撃されている", "攻撃されています", "攻撃されてる", "攻撃中", "攻撃を受けている", "攻撃を受けています")
Predicate("{np} ua", "奇襲", "奇襲されている", "奇襲されています")
Predicate("{np} down", "破られた", "破られました", "破られている", "破られています", "壊れた", "壊れました", "壊れています")
Predicate("{np} inc", "インカミング", "来る", "来ます", "来てる", "来ています", "向かってきている", "向かってきます")
Predicate("{np} lost", "奪われた", "奪われました", "取られた", "取られました")
Predicate("stack at {np}", "集合", "集合して", "集合してください", "集まって", "集まってください")
Predicate("push {np}", "攻めて", "攻めてください", "攻める", "攻めます", "攻めろ", "押して")
Predicate("def {np}", "防衛", "防衛して", "防衛してください", "守って", "守ってください", "防衛お願いします")
Predicate("need {np}", "必要", "必要です", "が必要", "が必要です", "欲しい", "欲しいです", "募集")
Predicate("omw to {np}", "向かっている", "向かっています", "向かってる", "向かっている途中", "向かいます")
Predicate("port to {np}", "ポートして", "ポートしてください", "テレポートして", "テレポートしてください")
Predicate("go {np}", "行って", "行ってください", "行こう", "行きます")
Predicate("repair {np}", "修理して", "修理してください", "直して", "直してください")
Predicate("drop {np}", "置いて", "置いてください", "出して", "出してください")
Predicate("retake {np}", "取り戻して", "取り戻してください", "奪還")
Predicate("{np} open", "開いた", "開いています")
Predicate("heal {np}", "回復して", "回復してください", "ヒールして", "ヒールしてください", "ヒールお願いします", "回復お願いします")
Predicate("follow {np}", "についていって", "について行って", "についてきて", "についてきてください")
Predicate("pull {np}", "引っ張ります", "引っ張る", "引っ張って", "引っ張ってください")
Predicate("changing {np}", "変更しています", "変更してる", "変えています", "変えてる")
Predicate("change {np}", "変更します", "変更する", "変更して", "変更してください")
Predicate("picked up {np}", "受けました", "受けた")
Predicate("going to repair {np}", "修理してきます", "修理してくる")
Predicate("going to grab {np}", "取ってきます", "取ってくる")
Predicate("going to change {np}", "変えてきます", "変えてくる", "変更してきます", "変更してくる")
Predicate("{np} ran out", "がなくなりました", "がなくなった", "なくなりました", "なくなった", "が切れました", "が切れた")
Predicate("focus on {np}", "に集中して", "に集中してください", "に集中しましょう", "に集中")
Predicate("skip {np}", "スキップして", "スキップしてください", "スキップします", "スキップする", "スキップしましょう")
Predicate("save {np}", "温存して", "温存してください", "温存します", "温存する")

-- Particles. は/が/も mark the subject, を the object; に/で/へ/から/まで a place.
local PARTICLES = {
	["が"] = "subject", ["は"] = "subject", ["も"] = "subject", ["を"] = "object",
	["に"] = "at", ["で"] = "at", ["へ"] = "to", ["から"] = "from", ["まで"] = "to",
	["の"] = "of", ["と"] = "and",
}
-- Pieces that carry no meaning of their own.
local FILLERS = {
	["ます"] = true, ["ください"] = true, ["よ"] = true, ["ね"] = true, ["な"] = true, ["わ"] = true,
	["！"] = true, ["!"] = true, ["・"] = true, [" "] = true, ["　"] = true, ["〜"] = true,
	["。"] = "break", ["、"] = "break", ["，"] = "break", ["．"] = "break",
	["？"] = "question", ["?"] = "question", ["か"] = "question", ["の？"] = "question",
	["お願いします"] = "please", ["お願い"] = "please", ["おねがい"] = "please",
}
-- です and its relatives, after a noun or an adjective.
local COPULA = {
	["です"] = "present", ["だ"] = "present", ["でした"] = "past", ["だった"] = "past",
	["じゃない"] = "neg", ["ではない"] = "neg", ["じゃないです"] = "neg", ["ではありません"] = "neg",
	["じゃありません"] = "neg", ["じゃなかった"] = "pastneg", ["ではなかった"] = "pastneg",
	["ではありませんでした"] = "pastneg", ["じゃありませんでした"] = "pastneg",
	["でしょう"] = "maybe", ["だろう"] = "maybe",
}

-- Adverbs the reverse dictionary reads as something else (少し -> "bit").
local ADVERBS = {
	["少し"] = "a little", ["ちょっと"] = "a bit", ["すこし"] = "a little", ["もう少し"] = "a little more",
	["初めて"] = "for the first time",
}

-- いる / ある: read as "there is" rather than whatever the dictionary calls them. ない is the
-- negative of ある (not あらない).
local EXISTENCE = {
	["いる"] = "present", ["います"] = "present", ["いた"] = "past", ["いました"] = "past", ["いない"] = "neg",
	["いません"] = "neg", ["いなかった"] = "pastneg", ["ある"] = "present", ["あります"] = "present",
	["あった"] = "past", ["ありました"] = "past", ["ない"] = "neg", ["ありません"] = "neg", ["なかった"] = "pastneg",
	["いる？"] = "present", ["ありません？"] = "neg",
}

-- Every hand-written key, by its Japanese.
local CURATED = {}
local CURATED_MAX = 0
do
	local function Collect(tableOfKeys, kind)
		for key, value in pairs(tableOfKeys) do
			if not CURATED[key] then
				CURATED[key] = { kind = kind, key = key, value = value }
			end
		end
	end
	Collect(PREDICATES, "predicate")
	Collect(EXPRESSIONS, "expression")
	Collect(NOUNS, "noun")
	Collect(PARTICLES, "particle")
	Collect(FILLERS, "filler")
	Collect(COPULA, "copula")
	Collect(ADVERBS, "adverb")
end

-- ---------------------------------------------------------------------------------------
-- Text helpers
-- ---------------------------------------------------------------------------------------

-- Byte length of the UTF-8 character starting at i.
local function CharLength(text, i)
	local byte = text:byte(i)
	if not byte or byte < 0x80 then
		return 1
	elseif byte >= 0xF0 then
		return 4
	elseif byte >= 0xE0 then
		return 3
	elseif byte >= 0xC0 then
		return 2
	end
	return 1
end

local function CountChars(text)
	local count, i = 0, 1
	while i <= #text do
		count = count + 1
		i = i + CharLength(text, i)
	end
	return count
end

local function IsASCIIWordByte(byte)
	return byte and ((byte >= 48 and byte <= 57) or (byte >= 65 and byte <= 90) or (byte >= 97 and byte <= 122)
		or byte == 43 or byte == 45)
end

-- One kana on its own (て, な, ア) says nothing as a dictionary word and would shred the
-- sentence, so the reverse dictionary never keys on one.
local function IsSingleKana(text)
	if #text ~= 3 or text:byte(1) ~= 0xE3 then
		return false
	end
	local b2 = text:byte(2)
	return b2 == 0x81 or b2 == 0x82 or b2 == 0x83
end

-- ---------------------------------------------------------------------------------------
-- English inflection
-- ---------------------------------------------------------------------------------------

local function DoublesFinal(word)
	return #word <= 4 and word:match("^[^aeiou]*[aeiou][bdgklmnprt]$") ~= nil
end

local function PastWord(word)
	if word == "login" then return "logged in" end
	local irregular = T.irregularPast and T.irregularPast[word]
	if irregular then return irregular end
	if word:sub(-1) == "e" then return word .. "d" end
	if word:match("[^aeiou]y$") then return word:sub(1, -2) .. "ied" end
	if DoublesFinal(word) then return word .. word:sub(-1) .. "ed" end
	return word .. "ed"
end

local function ParticipleWord(word)
	local irregular = T.irregularParticiple and T.irregularParticiple[word]
	return irregular or PastWord(word)
end

local function IngWord(word)
	if word == "be" then return "being" end
	if word:sub(-2) == "ie" then return word:sub(1, -3) .. "ying" end
	if word:sub(-1) == "e" and not word:match("[eoy]e$") then return word:sub(1, -2) .. "ing" end
	if DoublesFinal(word) then return word .. word:sub(-1) .. "ing" end
	return word .. "ing"
end

-- Inflect the first word of a phrase: "give up" -> "gave up".
local function OnFirst(phrase, inflect)
	local first, rest = phrase:match("^(%S+)(.*)$")
	if not first then return phrase end
	return inflect(first) .. rest
end

local function Be(subject, past)
	if subject == "I" then return past and "was" or "am" end
	if subject == "you" or subject == "we" or subject == "they" then return past and "were" or "are" end
	return past and "was" or "is"
end

-- The English for a verb in one of the forms the reader recognizes.
local function VerbEnglish(base, form, subject)
	if form == "present" or form == "te" then return base
	elseif form == "past" then return OnFirst(base, PastWord)
	elseif form == "neg" then return "don't " .. base
	elseif form == "pastneg" then return "didn't " .. base
	elseif form == "please" then return "please " .. base
	elseif form == "dont" then return "don't " .. base
	elseif form == "lets" then return "let's " .. base
	elseif form == "shall" then return "shall we " .. base
	elseif form == "want" then return "want to " .. base
	elseif form == "wantneg" then return "don't want to " .. base
	elseif form == "wantpast" then return "wanted to " .. base
	elseif form == "wantpastneg" then return "didn't want to " .. base
	elseif form == "prog" then return (subject and (Be(subject) .. " ") or "") .. OnFirst(base, IngWord)
	elseif form == "progneg" then return (subject and (Be(subject) .. " ") or "") .. "not " .. OnFirst(base, IngWord)
	elseif form == "progpast" then return Be(subject, true) .. " " .. OnFirst(base, IngWord)
	elseif form == "can" then return "can " .. base
	elseif form == "cannot" then return "can't " .. base
	elseif form == "could" then return "could " .. base
	elseif form == "couldnt" then return "couldn't " .. base
	elseif form == "passive" then return Be(subject) .. " " .. OnFirst(base, ParticipleWord)
	elseif form == "passivepast" then return Be(subject, true) .. " " .. OnFirst(base, ParticipleWord)
	elseif form == "must" then return "must " .. base
	elseif form == "try" then return "try to " .. base
	elseif form == "couldyou" then return "could you " .. base
	end
	return base
end

-- ---------------------------------------------------------------------------------------
-- The reverse dictionary
-- ---------------------------------------------------------------------------------------

-- Endings on a verb stem, and the form they make. Each ending is tried against the stem
-- table it attaches to; the longest ending wins.
local STEM_ENDINGS = {
	masu = {
		{ "ませんでした", "pastneg" }, { "ましょうか", "shall" }, { "ましょう", "lets" }, { "ません", "neg" },
		{ "ました", "past" }, { "ます", "present" }, { "たくなかった", "wantpastneg" }, { "たくないです", "wantneg" },
		{ "たくない", "wantneg" }, { "たかった", "wantpast" }, { "たいです", "want" }, { "たい", "want" },
		{ "なさい", "please" },
	},
	nai = {
		{ "なければならない", "must" }, { "なければいけない", "must" }, { "なくてはいけない", "must" },
		{ "なきゃ", "must" }, { "なかった", "pastneg" }, { "ないでください", "dont" }, { "ないで", "dont" },
		{ "ないです", "neg" }, { "ない", "neg" },
	},
	te = {
		{ "ください", "please" }, { "くれ", "please" }, { "ほしい", "please" }, { "いました", "progpast" },
		{ "いません", "progneg" }, { "います", "prog" }, { "いない", "progneg" }, { "いる", "prog" },
		{ "いた", "progpast" }, { "ない", "progneg" }, { "ます", "prog" }, { "る", "prog" }, { "た", "progpast" },
		{ "しまった", "past" }, { "みる", "try" }, { "みます", "try" },
		{ "くれませんか", "couldyou" }, { "くれますか", "couldyou" }, { "くれない", "couldyou" },
		{ "もらえませんか", "couldyou" }, { "もらえますか", "couldyou" }, { "もらえる", "couldyou" },
		{ "いただけませんか", "couldyou" }, { "いただけますか", "couldyou" },
		{ "きます", "present" }, { "くる", "present" },
	},
	pot = {
		{ "なかった", "couldnt" }, { "ません", "cannot" }, { "ました", "could" }, { "ない", "cannot" },
		{ "ます", "can" }, { "る", "can" }, { "た", "could" },
	},
	pass = {
		{ "ています", "passive" }, { "ている", "passive" }, { "てる", "passive" }, { "ました", "passivepast" },
		{ "ます", "passive" }, { "る", "passive" }, { "た", "passivepast" },
	},
}
STEM_ENDINGS.potr = STEM_ENDINGS.pot
local STEM_ORDER = { "masu", "nai", "te", "pot", "potr", "pass" }
-- Every ending, filed under its last character: a surface is only tried against the endings
-- that could close it. In stem-table order, longest ending first.
local ENDINGS_BY_LAST = {}
for order, name in ipairs(STEM_ORDER) do
	for _, ending in ipairs(STEM_ENDINGS[name]) do
		local suffix = ending[1]
		local last = suffix:sub(-3)
		ENDINGS_BY_LAST[last] = ENDINGS_BY_LAST[last] or {}
		table.insert(ENDINGS_BY_LAST[last], { suffix = suffix, stems = name, form = ending[2], order = order })
	end
end
for _, list in pairs(ENDINGS_BY_LAST) do
	table.sort(list, function(a, b)
		if a.order ~= b.order then return a.order < b.order end
		return #a.suffix > #b.suffix
	end)
end

-- o-row of a godan ending, for the volitional: 行く -> 行こう
local O_ROW = { ["う"] = "お", ["く"] = "こ", ["ぐ"] = "ご", ["す"] = "そ", ["つ"] = "と", ["ぬ"] = "の", ["ぶ"] = "ぼ", ["む"] = "も", ["る"] = "ろ" }

local REV            -- built by BuildReverse
local reverseUserTable

-- Lower is better: the player's own words, then the dictionary in definition order, and never
-- an English spelled with digits (gr8, 2ez) when a word will do.
local function Score(english, entry, bias)
	local score = (entry.seq or 1e6) + bias
	if english:find("%d") then score = score + 1e7 end
	-- "late for", "afraid of": a dictionary phrase whose object was cut off
	local last = english:match("(%a+)$")
	if last and english:find(" ", 1, true) and ({ ["for"] = 1, ["to"] = 1, ["of"] = 1, ["at"] = 1, ["on"] = 1,
		["in"] = 1, ["with"] = 1, ["about"] = 1, ["from"] = 1 })[last] then
		score = score + 5e6
	end
	-- "be late": an English-side phrase built on be loses to the plain word (遅れる -> late)
	if english:sub(1, 3) == "be " then
		score = score + 8e6
	end
	-- "bblr", "thx": chat shorthand only when no word says it
	if not english:find("[aeiouy]") then
		score = score + 2e6
	end
	return score
end

-- A dictionary value that is a whole clause (攻城兵器を置く, 破城槌が必要です) is left to the
-- reader, which puts the same clause together from its parts -- and keeps the callout form.
local function IsClause(surface)
	if surface:find("を", 1, true) then return true end
	local at = surface:find("が", 4, true)
	if not at then return false end
	local b1, b2, b3 = surface:byte(at - 3, at - 1)
	local hiragana = b1 == 0xE3 and (b2 == 0x81 or (b2 == 0x82 and b3 <= 0x9F))
	return not hiragana
end

-- Scores of what each table holds, kept only while building: lower wins.
local buildScores

-- Store value under surface in map, unless something better is already there. stem: the key
-- only ever matches with an ending after it, so one kana is safe (いる -> い|ます). formMap and
-- form record which form of the word the surface is, beside it rather than in a table of its own.
local function Offer(map, surface, value, score, stem, formMap, form)
	if not surface or surface == "" or (IsSingleKana(surface) and not stem) or not surface:find("[\128-\255]")
		or IsClause(surface) then
		return
	end
	local scores = buildScores[map]
	if not scores then
		scores = {}
		buildScores[map] = scores
	end
	local current = scores[surface]
	if not current or score < current then
		scores[surface] = score
		map[surface] = value
		if formMap then formMap[surface] = form end
		local chars = CountChars(surface)
		if chars > REV.maxChars then REV.maxChars = chars end
	end
end

local function AddVerb(english, entry, score)
	local word, class = entry.ja, entry.class
	if type(word) ~= "string" or word == "" then return end
	local record = { english = english }
	local verb, forms = REV.verb, REV.verbForm
	Offer(verb, word, record, score, false, forms, "present")
	Offer(verb, T.PlainPast(word, class), record, score, false, forms, "past")
	Offer(verb, T.TeForm(word, class), record, score, false, forms, "te")
	local stems = REV.stems
	Offer(stems.masu, T.Stem(word, class), record, score, true)
	Offer(stems.nai, T.NaiStem(word, class), record, score, true)
	Offer(stems.te, T.TeForm(word, class), record, score, true)
	Offer(stems.pot, T.PotentialStem(word, class), record, score, true)
	Offer(stems.pass, T.PassiveStem(word, class), record, score, true)
	local head, last = word:sub(1, -4), word:sub(-3)
	if class == "1" then
		Offer(stems.potr, head .. "れ", record, score, true)
		Offer(verb, head .. "よう", record, score, false, forms, "lets")
	elseif class == "5" and O_ROW[last] then
		Offer(verb, head .. O_ROW[last] .. "う", record, score, false, forms, "lets")
	elseif class == "s" then
		local base = word:sub(-6) == "する" and word:sub(1, -7) or word
		Offer(verb, base .. "しよう", record, score, false, forms, "lets")
	elseif class == "k" then
		Offer(stems.potr, T.NaiStem(word, class) .. "れ", record, score, true)
		Offer(verb, T.NaiStem(word, class) .. "よう", record, score, false, forms, "lets")
	end
end

-- English verbs whose Japanese is an adjective and whose が-noun is the object.
local VERBAL = { like = true, love = true, hate = true, dislike = true, want = true, need = true, prefer = true,
	fear = true, envy = true, miss = true }

-- verbal: a verb whose Japanese is an adjective (like = 好き, want = 欲しい). Its が-noun is
-- the object: ケーキが好き -> I like cake.
local function AddAdjective(english, entry, score, class, verbal)
	local word = entry.ja
	if type(word) ~= "string" or word == "" then return end
	local record = { english = english, verbal = verbal }
	local adj, forms = REV.adj, REV.adjForm
	local function Form(surface, form)
		Offer(adj, surface, record, score, false, forms, form)
	end
	Form(word, "plain")
	if class == "i" and word:sub(-3) == "い" then
		local head = (word == "いい" and "よ") or word:sub(1, -4)
		Form(head .. "くない", "neg")
		Form(head .. "くないです", "neg")
		Form(head .. "かった", "past")
		Form(head .. "かったです", "past")
		Form(head .. "くなかった", "pastneg")
		Form(head .. "くて", "plain")
		Form(head .. "く", "adverb")
	elseif class == "na" then
		Form(word .. "な", "plain")
	end
end

local function AddEntry(english, entry, bias)
	if type(entry) ~= "table" or type(entry.ja) ~= "string" then return end
	local pos, class = entry.pos, entry.class
	english = english == "i" and "I" or english
	local score = Score(english, entry, bias)
	if pos == "n" or pos == "pn" then
		Offer(REV.noun, entry.ja, english, score)
	elseif pos == "a" then
		AddAdjective(english, entry, score, class)
	elseif pos == "v" then
		if class == "i" or class == "na" then
			-- 好き (like) takes an object; 忙しい (busy) is only an adjective with a verb's pos
			local plain = english:gsub("^be ", "")
			AddAdjective(plain, entry, score, class, VERBAL[plain] or false)
		else
			AddVerb(english, entry, score)
		end
	elseif pos == "adv" then
		Offer(REV.adv, entry.ja, english, score)
	elseif pos == "wh" then
		-- 何 / 誰 / どこ read as the noun they stand for: 何をしていますか -> what are you doing?
		Offer(REV.noun, entry.ja, english, score)
	elseif pos == "x" then
		-- A long run of consonants (bblr, dbmib) is shorthand no reader of English knows;
		-- leave the Japanese to be read word by word.
		if not (#english >= 4 and not english:find("[aeiouy]")) then
			Offer(REV.expr, entry.ja, english, score)
		end
	end
end

local function AddLexicon(lexicon, bias)
	local scanned = 0
	for english, entry in pairs(lexicon or {}) do
		scanned = scanned + 1
		if scanned % 64 == 0 then T.ReclaimTemporaryMemory() end
		if type(english) == "string" then
			AddEntry(english, entry, bias)
			for _, alternative in pairs(entry.alts or {}) do
				AddEntry(english, alternative, bias)
			end
		end
	end
end

-- Built on first use, after every dictionary file has loaded, and again whenever the player's
-- own words change (SetUserEntries replaces the table).
local function BuildReverse()
	REV = {
		noun = {}, adj = {}, adjForm = {}, adv = {}, expr = {}, verb = {}, verbForm = {},
		stems = { masu = {}, nai = {}, te = {}, pot = {}, potr = {}, pass = {} },
		maxChars = 1,
	}
	buildScores = {}
	AddLexicon(T.userLexicon, -1e9)
	AddLexicon(T.lexicon, 0)
	AddLexicon(T.cyrodiilLexicon, 1e8)
	buildScores = nil
	for key in pairs(CURATED) do
		local chars = CountChars(key)
		if chars > REV.maxChars then REV.maxChars = chars end
	end
	-- An ending can make a surface longer than any stored key.
	REV.maxChars = math.min(REV.maxChars + 8, 32)
	reverseUserTable = T.userLexicon
	T.ReclaimTemporaryMemory(true)
end

local function EnsureReverse()
	if not REV or reverseUserTable ~= T.userLexicon then
		BuildReverse()
	end
end

-- What a stretch of text is, or nil. The hand-written tables win, then grammar, then the
-- reverse dictionary: verbs, adjectives, nouns, adverbs, expressions.
local function Lookup(surface)
	local curated = CURATED[surface]
	if curated then
		return { kind = curated.kind, key = surface, value = curated.value }
	end
	local existence = EXISTENCE[surface]
	if existence then
		return { kind = "verb", key = surface, value = "be", form = existence }
	end
	local record = REV.verb[surface]
	if record then
		return { kind = "verb", key = surface, value = record.english, form = REV.verbForm[surface] }
	end
	for _, ending in ipairs(ENDINGS_BY_LAST[surface:sub(-3)] or {}) do
		local suffix = ending.suffix
		if #surface > #suffix and surface:sub(-#suffix) == suffix then
			local stemRecord = REV.stems[ending.stems][surface:sub(1, -#suffix - 1)]
			if stemRecord then
				return { kind = "verb", key = surface, value = stemRecord.english, form = ending.form }
			end
		end
	end
	record = REV.adj[surface]
	if record then
		return { kind = "adjective", key = surface, value = record.english, form = REV.adjForm[surface], verbal = record.verbal }
	end
	local english = REV.noun[surface]
	if english then
		return { kind = "noun", key = surface, value = english }
	end
	english = REV.adv[surface]
	if english then
		return { kind = "adverb", key = surface, value = english }
	end
	english = REV.expr[surface]
	if english then
		return { kind = "expression", key = surface, value = english }
	end
end

-- ---------------------------------------------------------------------------------------
-- Segmentation
-- ---------------------------------------------------------------------------------------

local UNKNOWN_COST = 10
-- A particle costs a little less than a word, so that on a tie 敵|は|いない beats 敵|はい|ない.
local PARTICLE_COST = 0.9

-- Cut the text into pieces: { kind, key, value, form }. kind is one of noun, verb, adjective,
-- adverb, expression, predicate, particle, filler, copula, ascii, unknown.
-- Every reading is scored -- one point a piece (a particle a little less), ten a character
-- nobody knows -- and the cheapest wins, so 今日はいい reads as 今日|は|いい, not 今日|はい|い.
function T.JaSegment(text)
	EnsureReverse()
	local starts = {}
	local i = 1
	while i <= #text do
		starts[#starts + 1] = i
		i = i + CharLength(text, i)
	end
	local n = #starts
	starts[n + 1] = #text + 1

	local best, choice = {}, {}
	best[n + 1] = 0
	for index = n, 1, -1 do
		local from = starts[index]
		best[index] = math.huge
		-- A run of ASCII passes through as itself: "vMA", "2", "x"
		if IsASCIIWordByte(text:byte(from)) then
			local length = 0
			while IsASCIIWordByte(text:byte(from + length)) do length = length + 1 end
			local cost = 1 + best[index + length]
			local curated = CURATED[text:sub(from, from + length - 1)]
			best[index] = cost
			choice[index] = curated and { kind = curated.kind, key = curated.key, value = curated.value, span = length }
				or { kind = "ascii", key = text:sub(from, from + length - 1), value = text:sub(from, from + length - 1), span = length }
		end
		for span = math.min(REV.maxChars, n - index + 1), 1, -1 do
			local surface = text:sub(from, starts[index + span] - 1)
			local piece = Lookup(surface)
			if piece then
				local cost = (piece.kind == "particle" and PARTICLE_COST or 1) + best[index + span]
				if cost < best[index] then
					piece.span = span
					best[index], choice[index] = cost, piece
				end
			end
		end
		local cost = UNKNOWN_COST + best[index + 1]
		if cost < best[index] then
			best[index] = cost
			choice[index] = { kind = "unknown", key = text:sub(from, starts[index + 1] - 1), span = 1 }
		end
	end

	local pieces = {}
	local index = 1
	while index <= n do
		local piece = choice[index]
		local last = pieces[#pieces]
		if piece.kind == "unknown" and last and last.kind == "unknown" then
			last.key = last.key .. piece.key
		else
			pieces[#pieces + 1] = piece
		end
		index = index + piece.span
	end
	return pieces
end

-- ---------------------------------------------------------------------------------------
-- Reading
-- ---------------------------------------------------------------------------------------

local function Join(...)
	local words = {}
	for index = 1, select("#", ...) do
		local part = select(index, ...)
		if type(part) == "table" then
			for _, word in ipairs(part) do words[#words + 1] = word end
		elseif type(part) == "string" and part ~= "" then
			words[#words + 1] = part
		end
	end
	return table.concat(words, " ")
end

local function Tidy(english)
	english = english:gsub("^ +", ""):gsub(" +$", ""):gsub(" +", " ")
	-- The dictionary is lower case; the pronoun is not.
	english = (" " .. english .. " "):gsub(" i([ '])", " I%1"):gsub(" i([ '])", " I%1")
	return english:sub(2, -2)
end

local function SubjectWord(words)
	local text = Join(words)
	if text == "me" or text == "i" then return "I" end
	return text ~= "" and text or nil
end

-- Translate. Returns the English, a list of the Japanese it could not read (empty when
-- everything was understood), and how many pieces it did read.
local function TranslateText(text, skipGroup)
	T.ReclaimTemporaryMemory()
	local out, unknown, known = {}, {}, 0
	text = tostring(text or "")
	if not skipGroup and T.GroupChat and not CURATED[text] then
		local line, missing, count = T.GroupChat.ReadJapanese(text)
		if line then return line, missing, count end
	end
	local pieces = T.JaSegment(text)

	-- The clause being read: who (は/が), what (を), the noun phrase still open, where.
	local subject, object, phrase = nil, nil, {}
	local subjectByGa -- the subject came with が, not は
	local place, placeWord
	local adverbs = {}

	local function Emit(english)
		out[#out + 1] = Tidy(english)
	end

	local function Reset()
		subject, object, phrase, place, placeWord, adverbs = nil, nil, {}, nil, nil, {}
		subjectByGa = nil
	end

	-- Whatever is left of a clause with no predicate: the words, in the order they came.
	local function Flush()
		if place then
			out[#out + 1] = (placeWord == "from" and "from " or "") .. place
		end
		local rest = Join(subject, object, phrase, adverbs)
		if rest ~= "" then
			out[#out + 1] = rest
		end
		Reset()
	end

	-- に after a verb of motion is "to" (go to roe); after anything else "at" (drop siege at bd).
	local MOTION = { go = true, come = true, move = true, run = true, walk = true, head = true, ["return"] = true,
		travel = true, port = true, teleport = true, arrive = true, get = true, send = true, bring = true, fly = true }
	-- Verbs whose に-noun is their object: 馬に乗る -> ride horse, 彼に会う -> meet him
	local NI_OBJECT = { ride = true, meet = true, join = true, enter = true, answer = true, reply = true, tell = true,
		ask = true, call = true, win = true, lose = true, follow = true, touch = true, board = true, attend = true }
	local function PlaceTail(verb)
		if not place then return "" end
		local first = verb and verb:match("^(%a+)")
		local word = placeWord
		if (word == "at" or word == "to") and (place == "here" or place == "there") then return " " .. place end
		if word == "from" and verb and (verb:sub(-3) == " of" or verb:sub(-5) == " from") then return " " .. place end
		if word == "at" and first and NI_OBJECT[first] then return " " .. place end
		if word == "at" and first and MOTION[first] then word = "to" end
		return " " .. word .. " " .. place
	end

	local WH = { what = true, where = true, who = true, when = true, why = true, how = true, which = true }
	-- The question word of a clause, taken out of where it stood: 何を / どこに
	local function TakeQuestionWord()
		local function From(list)
			if type(list) ~= "table" then return nil end
			for position, word in ipairs(list) do
				if WH[word] then return table.remove(list, position) end
			end
		end
		local word = From(object) or From(phrase)
		if not word and place and WH[place] then
			word, place = place, nil
		end
		return word
	end
	-- The auxiliary a question moves to the front: どこに行きますか -> where do you go?
	local QUESTION_AUX = { present = "do", te = "do", past = "did", neg = "don't", pastneg = "didn't", want = "do",
		wantneg = "don't", wantpast = "did", can = "can", cannot = "can't", could = "could", prog = "are" }

	-- Is the next piece that carries anything a question mark?
	local function AsksAt(index)
		for next = index + 1, #pieces do
			local piece = pieces[next]
			if piece.kind == "filler" and piece.value == "question" then
				return true
			elseif not (piece.kind == "filler" and piece.value ~= "break") then
				return false
			end
		end
		return false
	end

	local skip = 0
	local lastAdverb -- index of the adverb just read, so only とても強い attaches to the adjective
	for index, piece in ipairs(pieces) do
		local kind = piece.kind
		if skip > 0 then
			skip = skip - 1
		elseif kind == "noun" or kind == "ascii" then
			if kind == "noun" then known = known + 1 end
			phrase[#phrase + 1] = piece.value
		elseif kind == "particle" then
			local role = piece.value
			if role == "subject" and #phrase == 0 and lastAdverb == index - 1 then
				-- 今日は: the topic is a time, which stays an adverb
				lastAdverb = index
			elseif role == "subject" and subject and piece.key == "が" then
				-- 私はケーキが好き: after a topic, the が-noun is what is liked or wanted
				if #phrase > 0 then object, phrase = phrase, {} end
			elseif role == "subject" then
				if #phrase > 0 then subject, phrase, subjectByGa = phrase, {}, piece.key == "が" end
			elseif role == "object" then
				if #phrase > 0 then object, phrase = phrase, {} end
			elseif role == "at" or role == "to" or role == "from" then
				if #phrase > 0 then
					place, placeWord, phrase = table.concat(phrase, " "), role, {}
				end
			elseif role == "and" then
				if #phrase > 0 then phrase[#phrase + 1] = "and" end
			end
			-- の joins nouns as they stand: チャルマン砦の正門 -> chal fd
		elseif kind == "predicate" then
			-- The hand-written callouts: {np} takes every noun of the clause.
			known = known + 1
			local np = Join(subject, object, phrase)
			local extra = ""
			if np == "" and place then
				np = (placeWord == "from" and "from " or "") .. place
			elseif place then
				extra = " " .. (placeWord == "to" and "at" or placeWord) .. " " .. place
			end
			local english = Join(piece.value:gsub("{np}", np), adverbs) .. extra
			if WH[np] and AsksAt(index) and not piece.value:find("^{np}") then
				-- どこに行きますか -> where do you go?  何が欲しいですか -> what do you need?
				english = Join(np, "do you", (piece.value:gsub(" ?{np}", "")), adverbs) .. "?"
			end
			english = Tidy(english)
			-- "to" or "at" with nothing after it: "omw to" -> "omw"
			english = english:gsub(" to$", ""):gsub(" at$", "")
			english = english:gsub(" at here", " here"):gsub(" to here", " here"):gsub(" at there", " there"):gsub(" to there", " there")
			english = english:gsub("^stack at crown", "stack on crown"):gsub(" to from ", " from "):gsub(" at from ", " from ")
			local p1, p2, p3 = pieces[index + 1], pieces[index + 2], pieces[index + 3]
			if p1 and p1.kind == "particle" and p1.key == "も"
				and p2 and p2.kind == "adjective" and (p2.value == "good" or p2.value == "ok" or p2.value == "fine") then
				local skipN = 2
				if p3 and p3.kind == "copula" then skipN = 3 end
				local asksPerm = AsksAt(index + skipN)
				english = (asksPerm and "can I " or "you can ") .. english .. (asksPerm and "?" or "")
				skip = skipN
			end
			Emit(english)
			Reset()
		elseif kind == "verb" then
			known = known + 1
			-- "〜してもいいですか？" / "〜てもいいですか？" -> "can I <verb> ...?"
			local p1, p2, p3 = pieces[index + 1], pieces[index + 2], pieces[index + 3]
			if piece.form == "te" and p1 and p1.kind == "particle" and p1.key == "も"
				and p2 and p2.kind == "adjective" and (p2.value == "good" or p2.value == "ok" or p2.value == "fine") then
				local skipN = 2
				if p3 and p3.kind == "copula" then skipN = 3 end
				local asksPerm = AsksAt(index + skipN)
				local what = object and Join(object, phrase) or Join(phrase)
				local english = Join(asksPerm and "can I" or "you can", piece.value, what, adverbs) .. PlaceTail(piece.value)
				if asksPerm then english = english .. "?" end
				Emit(english)
				Reset()
				skip = skipN
			else
			local who = SubjectWord(subject)
			-- 食べたい with nobody named is the speaker's own wish.
			local asksHere = piece.form == "shall" or piece.form == "couldyou" or AsksAt(index)
			if not who and not asksHere and (piece.form == "want" or piece.form == "wantneg" or piece.form == "wantpast"
				or piece.form == "wantpastneg") then
				who = "I"
			end
			local asks = piece.form == "shall" or piece.form == "couldyou" or AsksAt(index)
			local english
			if piece.value == "be" then
				-- いる / ある: ヒーラーいますか -> any healer?  敵がいない -> no enemy
				local thing = Join(subject, object, phrase)
				local form = piece.form
				if asks then
					english = (form == "neg" and "no " or "any ") .. thing
				elseif form == "neg" or form == "pastneg" then
					english = "no " .. thing
				elseif form == "past" then
					english = "there was " .. thing
				else
					english = "there is " .. thing
				end
				english = Join(english, adverbs) .. PlaceTail()
			else
				local wh = asks and QUESTION_AUX[piece.form] and TakeQuestionWord()
				local what = object and Join(object, phrase) or Join(phrase)
				if wh and wh ~= who then
					-- 何をしていますか -> what are you doing?
					local verb = piece.form == "prog" and OnFirst(piece.value, IngWord) or
						((piece.form == "want" or piece.form == "wantneg" or piece.form == "wantpast") and ("want to " .. piece.value) or piece.value)
					local person = who == "I" and (piece.form == "want" or piece.form == "wantneg" or piece.form == "wantpast") and "you" or (who or "you")
					local aux = QUESTION_AUX[piece.form]
					if aux == "are" then aux = Be(person) end
					english = Join(wh, aux, person, verb, what, adverbs) .. PlaceTail(piece.value)
				elseif asks and not who and QUESTION_AUX[piece.form] then
					-- 明日行けますか -> can you go tomorrow?  魔法を使えますか -> can you use magic?
					local verb = piece.form == "prog" and OnFirst(piece.value, IngWord) or
						((piece.form == "want" or piece.form == "wantneg" or piece.form == "wantpast") and ("want to " .. piece.value) or piece.value)
					local aux = QUESTION_AUX[piece.form]
					if aux == "do" and verb:match("^[a-z]+ing$") then aux = "are" end
					english = Join(aux, "you", verb, what, adverbs) .. PlaceTail(piece.value)
				else
					local verb = VerbEnglish(piece.value, piece.form, who)
					if what == "" and not place then
						-- a dictionary phrase whose object was cut off: 遅れて -> late
						verb = verb:gsub(" for$", ""):gsub(" to$", ""):gsub(" of$", ""):gsub(" with$", ""):gsub(" about$", "")
					end
					english = Join(who, verb, what, adverbs) .. PlaceTail(piece.value)
				end
			end
			if asks then english = english .. "?" end
			Emit(english)
			Reset()
			end
		elseif kind == "adjective" then
			known = known + 1
			local nextPiece = pieces[index + 1]
			local adjective = piece.value
			if #adverbs > 0 and lastAdverb == index - 1 and not (pieces[index - 1] and pieces[index - 1].kind == "particle") then
				-- とても強い -> very strong
				adjective = Join(table.remove(adverbs), adjective)
			end
			if piece.form == "adverb" then
				adverbs[#adverbs + 1] = adjective
			elseif nextPiece and (nextPiece.kind == "noun" or nextPiece.kind == "ascii") then
				-- いい天気 -> good weather
				phrase[#phrase + 1] = (piece.form == "neg" and "not " or "") .. adjective
			else
				-- A predicate: 強い / 強くない / 静かじゃない
				local form = piece.form
				if nextPiece and nextPiece.kind == "copula" then
					local copula = nextPiece.value
					if copula == "neg" or copula == "pastneg" or copula == "past" then form = copula end
					skip = 1
				end
				local english
				if piece.verbal then
					-- 好き / 欲しい behave as verbs: (私は)ケーキが好き -> I like cake
					if subjectByGa and not object then
						object, subject = subject, nil
					end
					local who = SubjectWord(subject) or "I"
					local verbForm = form == "plain" and "present" or form
					english = Join(who, VerbEnglish(adjective, verbForm, who), object, phrase, adverbs) .. PlaceTail()
				else
					local who = SubjectWord(subject) or (#phrase > 0 and Join(phrase)) or nil
					local be = ""
					if who then
						be = Be(who, form == "past" or form == "pastneg") .. ((form == "neg" or form == "pastneg") and " not" or "")
					elseif form == "neg" then be = "not"
					elseif form == "past" then be = "it was"
					elseif form == "pastneg" then be = "it wasn't"
					end
					if who and AsksAt(index + skip) then
						-- このクエストは難しいですか -> is this quest hard?
						english = Join(Be(who, form == "past" or form == "pastneg"), who,
							(form == "neg" or form == "pastneg") and "not" or "", adjective, adverbs) .. PlaceTail()
					else
						english = Join(who, be, adjective, adverbs) .. PlaceTail()
					end
				end
				if AsksAt(index + skip) then english = english .. "?" end
				Emit(english)
				Reset()
			end
		elseif kind == "copula" then
			-- 天気です, 敵じゃない
			local form = piece.value
			local who = SubjectWord(subject)
			local what = Join(object, phrase)
			if who or what ~= "" then
				local english
				if who and what ~= "" and AsksAt(index) then
					-- 彼はヒーラーですか -> is he healer?
					english = Join(Be(who, form == "past" or form == "pastneg"), who,
						(form == "neg" or form == "pastneg") and "not" or "", what)
				elseif who and what ~= "" then
					english = Join(who, Be(who, form == "past" or form == "pastneg")
						.. ((form == "neg" or form == "pastneg") and " not" or ""), form == "maybe" and "probably" or "", what)
				else
					local only = who or what
					english = (form == "neg" and "not " or (form == "past" and "was " or (form == "pastneg" and "wasn't " or
						(form == "maybe" and "probably " or "")))) .. only
				end
				english = Join(english, adverbs)
				english = english .. PlaceTail()
				if AsksAt(index) then english = english .. "?" end
				Emit(english)
				Reset()
			end
		elseif kind == "adverb" then
			known = known + 1
			adverbs[#adverbs + 1] = piece.value
			lastAdverb = index
		elseif kind == "expression" then
			known = known + 1
			local pending = (#phrase == 0 and not subject and not object and not place) and adverbs or nil
			if pending then adverbs = {} end
			Flush()
			local english = Join(piece.value, pending)
			if AsksAt(index) then
				-- 元気ですか: the dictionary's "I am fine", asked, is about the other person
				english = english:gsub("^[Ii] am ", "are you "):gsub("^[Ii]'m ", "are you ")
				if english:sub(-1) ~= "?" then english = english .. "?" end
			end
			Emit(english)
		elseif kind == "filler" then
			if piece.value == "break" then
				Flush()
			elseif piece.value == "please" then
				-- ヒールお願いします -> heal please
				local np = Join(subject, object, phrase)
				if np ~= "" then
					Emit(np .. " please")
					Reset()
				end
			end
		elseif kind == "unknown" then
			unknown[#unknown + 1] = piece.key
		end
	end
	Flush()

	-- One clause per callout, joined the way chat joins them.
	return table.concat(out, ", "), unknown, known
end

function T.TranslateJaToEn(text, skipGroup)
	if skipGroup or not T.PlayerNames or type(text) ~= "string" then return TranslateText(text, skipGroup) end
	local masked, restore = T.PlayerNames.Chat(text, true)
	local english, unknown, known = TranslateText(masked)
	if restore then
		english = restore(english)
		if not english then return "", {text}, 0 end
	end
	return english, unknown, known
end

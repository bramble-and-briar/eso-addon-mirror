-- Japanese ("jp" is the game's code). ": ", "( )" and ", " are half-width, as in the game's own texts.

if GetCVar("language.2") ~= "jp" then return end
local T = RidingTrainer.Text

-- Banner and login alert
T.banner = "騎乗レッスン準備完了: <<1>>"
T.preview = "騎乗レッスン準備完了(プレビュー)"
T.fromTo = "<<1>>から<<2>>"
T.bring = "<<1>>を持参してください(所持金<<2>>)"
T.alertThis = "このキャラクターは騎乗レッスンを受けられます"
T.alertAlso = "他に受けられるキャラクター: <<1>>"
T.alertOther = "他のキャラクターが騎乗レッスンを受けられます"
T.alertOthers = "他の<<1>>人のキャラクターが騎乗レッスンを受けられます"
T.comma = ", "
T.listEnd = "<<1>>, <<2>>"
T.more = "他<<1>>人"

-- Chat
T.gold = "<<1>>ゴールド"
T.trained = "<<1>> <<2>>、費用<<3>>。<<4>>。"
T.lessonsLeft = "レッスン残り<<1>>回"
T.fullyTrained = "このキャラクターの騎乗スキルは最大限にアップグレード済みです"
T.bankTook = "騎乗レッスン用に銀行から<<1>>を引き出しました。"
T.bankShort = "残りのレッスンにはあと<<1>>必要です。"
T.bankEmpty = "銀行に騎乗レッスン用のゴールドがありません。<<1>>不足しています。"
T.bankClosed = "騎乗レッスン用の<<1>>を引き出す前に銀行が閉じました。"

-- /ridetrain
T.character = "<<1>>: <<2>>。<<3>>(<<4>>)、<<5>>。"
T.readyNow = "レッスン準備完了"
T.trainedToday = "本日はレッスン済み"
T.unknown = "<<1>>: まだ情報がありません。このキャラクターで一度ログインしてください。"
T.charactersDone = "<<1>>人のキャラクターが最大限にアップグレード済みです。"

-- Settings. A dropdown shows about 10 of these characters.
T.setFirst = "最初に訓練"
T.setFirstTip = "このスキルを上限まで訓練してから、次のスキルに進みます。"
T.setSecond = "2番目に訓練"
T.setSecondTip = "このスキルを上限まで訓練してから、最後のスキルに進みます。"
T.setGold = "銀行を出る時に持つゴールド"
T.setGoldTip = "キャラクターに足りない分だけを引き出します。銀行にゴールドを預けることはありません。"
T.setGoldAll = "残りのレッスンすべて"
T.setGoldOne = "レッスン1回"
T.setGoldNone = "ゴールドを持たない"
T.setAlert = "ログイン時の通知"
T.setAlertTip = "ログイン時、騎乗レッスンを受けられるキャラクターを画面中央に表示します。バナーには影響しません。"
T.setBanner = "バナーを表示"
T.setBannerTip = "キャラクターがレッスンを受けるまで画面に表示される行です。"
T.setCombat = "戦闘中はバナーを隠す"
T.setCombatTip = "戦闘が終わるとバナーは再び表示されます。"
T.setX = "バナーの左右の位置(%)"
T.setXTip = "0は画面の左端、50は中央、100は右端です。この設定を開いている間、バナーが表示されます。"
T.setY = "バナーの上下の位置(%)"
T.setYTip = "0は画面の上端(コンパスの上)、100は下端です。この設定を開いている間、バナーが表示されます。"

local s = PBS_FURNITURE_PREVIEW_STRINGS
local jp = {
	note = "ギルドトレーダーやハウジングの家具ブラウザで、家具の横に等身大の青い人型と2 mのものさしを立てます。人型の位置は下のスライダーで調整できます。クラウンストアの保護画面では、ESOがアドオンの表示を制限します。",
	secureScene = "直近の保護画面（%s）では、ESOがアドオンの人型と文字の表示を制限しました。",
	logEmpty = "（まだありません）",

	figureCaption = "青い人型：身長 %.2f m%s",
	rulerCaption = "、ものさし：2 m（50 cm ごとの色分け）",

	figureSection = "等身大の人型",
	figure = "プレビュー中の家具の横に等身大の人型を表示する",
	inWorld = "インベントリのプレビューでも表示する（こちらは周りの景色と自分のキャラクターが映ります）",
	caption = "上に家具の名前を表示する",
	figureHeight = "人型の身長（cm）",
	figureSide = "人型を左右にずらす（cm、マイナスで左）",
	figureGap = "家具と人型のすき間（cm）",
	figureForward = "人型を奥へずらす（cm、マイナスで手前）",
	figureOpacity = "不透明度（%）",
	ruler = "2 m のものさしも表示する",
	figureDepth = "家具の陰になる部分を隠す（ギルドストアなど、ワールド座標で表示する画面）",
	housingScreenGuides = "ハウジングと家具商人の人型とものさしを常に2Dで表示する",
	housingUIOn = "ハウジングと家具商人の人型とものさしを2D表示にしました。",
	housingUIAuto = "ハウジングと家具商人の人型とものさしを自動表示に戻しました。",
	diagnose = "診断表示（名前の下に数値を出す）",

	otherSection = "その他",
	statusLabel = "状態をチャットに出す（報告用）",
	statusButton = "状態",

	bannerLine = "%s の準備ができました。/pbfp でコマンドを表示します。",
	noPanel = "設定パネルを作れませんでした（%s）。詳しくは /pbfp status。",
	help = "/pbfp status（状態の表示） | /pbfp 2d（ハウジングと家具商人の2D表示を切替） | /pbfp test（赤い人型で確認）",
}
for key, value in pairs(jp) do
	s[key] = value
end

local s = PBS_ITEMSEARCH_STRINGS
local jp = {
	-- where an item is (the game's own words: SI_GAMEPAD_INVENTORY_STACK_COUNT_BAG_*)
	placeWorn = "装備中",
	placeBackpack = "所持品",
	placeBank = "銀行",
	placeCraftBag = "クラフトバッグ",
	placeHouseBank = "家の銀行",
	placeVault = "家具の宝物庫",
	placeJoin = "・",
	countFormat = "×%d",

	agoNow = "たった今",
	agoMinutes = "%d分前",
	agoHours = "%d時間前",
	agoDays = "%d日前",
	agoNever = "未記録",

	windowTitle = "PB’s Item Search",
	windowQuery = "「%s」: %d件",
	windowNothing = "「%s」: 見つかりません",
	windowNoQuery = "左の検索欄にアイテム名（一部でも可）を入力してください。",
	windowPage = "%d / %d ページ（左の「次のページ」「前のページ」で切り替え）",
	windowMorePlaces = "…ほか%dか所",
	windowRecorded = "記録の状況",
	windowKinds = "%d種類・%s",
	windowCurrent = "（このキャラ）",
	windowHint = "キャラは、このアドオンを入れてログインした時に記録されます。家の銀行は自宅の中で記録されます。",

	note = "アイテムがどこにあるかを探します。対象は、各キャラの所持品と装備、銀行、クラフトバッグ、家の銀行です。キャラはこのアドオンを入れてログインした時に記録されるので、最初に全キャラで一度ずつログインしてください。この画面を開いている間、右側に結果が出ます。",
	queryField = "探すアイテム名",
	queryTooltip = "名前の一部だけでも探せます。スペースで区切ると、すべての語を含むものを探します。大文字/小文字、ひらがな/カタカナ、全角/半角は区別しません。",
	nextPage = "次のページ",
	prevPage = "前のページ",
	pageButton = "移動",
	clearLabel = "検索欄を空にする",
	clearButton = "クリア",
	statusLabel = "ゲームから読めた値をチャットに出す（不具合の報告用）",
	statusButton = "状態",

	bannerLine = "%s を読み込みました。/pbis アイテム名 で探せます。",
	chatQuery = "「%s」: %d件",
	chatNothing = "「%s」は、記録済みの%dキャラ・銀行・クラフトバッグに見つかりません。",
	chatItem = "%s %s: %s",
	chatMore = "…ほか%d件。語を足して絞り込むか、設定画面（アドオン > PB’s Item Search）で全件を見てください。",
	chatPlaceSep = "、",
	help = "/pbis アイテム名 - アイテムの場所 | /pbis status - 記録の状況",
}
for key, value in pairs(jp) do
	s[key] = value
end

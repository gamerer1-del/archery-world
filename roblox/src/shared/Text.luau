--!strict
-- 画面の文字。英語が基本、日本語の端末では日本語。ほかの言語はロブロックスの自動翻訳に任せる。
local Text = {}

local S: { [string]: { en: string, ja: string } } = {
	-- 共通
	coins = { en = "%d coins", ja = "%d コイン" },
	level = { en = "Lv %d", ja = "Lv %d" },
	next_unlock_bow = { en = "Next at Lv %d: %s", ja = "次: Lv%d で%s" },
	next_unlock_dist = { en = "Next at Lv %d: %dm range", ja = "次: Lv%d で %dm の的" },
	close = { en = "Close", ja = "閉じる" },
	-- レーン
	enter_lane = { en = "Shoot here", ja = "レーンに入る" },
	open_shop = { en = "Open shop", ja = "お店を開く" },
	leave_lane = { en = "Leave", ja = "レーンを出る" },
	distance = { en = "%dm", ja = "%dm" },
	arrows_left = { en = "Arrows", ja = "残りの矢" },
	total = { en = "Score %d", ja = "合計 %d 点" },
	wind_none = { en = "Wind: none", ja = "風: なし" },
	wind = { en = "Wind: %s %.1f", ja = "風: %s %.1f" },
	locked_lv = { en = "Lv %d", ja = "Lv%d で解放" },
	-- 結果
	pts = { en = "%d", ja = "%d点" },
	bullseye = { en = "BULLSEYE! 10", ja = "BULLSEYE! 10点" },
	rim = { en = "Rim  0", ja = "ふち 0点" },
	miss = { en = "Miss", ja = "はずれ" },
	result_title = { en = "Round over", ja = "ラウンド終了" },
	result_score = { en = "%d / %d", ja = "%d / %d 点" },
	result_coins = { en = "+%d coins", ja = "+%d コイン" },
	result_xp = { en = "+%d XP", ja = "+%d 経験値" },
	friend_bonus = { en = "Friend bonus x1.2", ja = "フレンドボーナス 1.2倍" },
	new_best = { en = "NEW BEST!", ja = "NEW BEST! 自己ベスト更新" },
	again = { en = "Again", ja = "もう一回" },
	level_up = { en = "LEVEL UP! Lv %d", ja = "レベルアップ! Lv %d" },
	unlocked_dist = { en = "%dm range unlocked!", ja = "%dm の的が解放!" },
	unlocked_bow = { en = "%s is now in the shop!", ja = "%s がお店で買えるように!" },
	-- チュートリアル
	tut1 = { en = "Left circle: turn and tilt your bow", ja = "左の丸で、向きと弓の角度を合わせよう" },
	tut2 = { en = "Pull the right circle down-left... and let go!", ja = "右の丸を左下へ引いて…離すと発射!" },
	tut3 = { en = "Hit the target!", ja = "的に当てよう!" },
	tut_pc = { en = "PC: A/D turn, W/S tilt, hold mouse or Space to draw", ja = "PC: A/Dで向き、W/Sで角度、マウスかスペースを押しっぱなしで引く" },
	first_hit = { en = "First hit! +%d coins", ja = "はじめての命中! +%d コイン" },
	first_bull = { en = "First bullseye! +%d coins", ja = "はじめてのど真ん中! +%d コイン" },
	-- 毎日
	daily = { en = "Daily", ja = "毎日" },
	daily_title = { en = "Daily reward", ja = "毎日のごほうび" },
	daily_day = { en = "Day %d", ja = "%d日目" },
	daily_claim = { en = "Claim", ja = "受け取る" },
	daily_done = { en = "Come back tomorrow!", ja = "また明日!" },
	daily_got = { en = "Daily reward +%d coins", ja = "毎日のごほうび +%d コイン" },
	daily_trail = { en = "Sun trail unlocked!", ja = "太陽の光（矢の光）を手に入れた!" },
	daily_note = { en = "Miss one day and your streak still counts.", ja = "1日休んでも連続は続きます" },
	-- おつかい
	quests = { en = "Quests", ja = "おつかい" },
	quests_title = { en = "Today's quests", ja = "今日のおつかい" },
	quest_bulls = { en = "Hit the bullseye %d times", ja = "真ん中に%d回当てる" },
	quest_arrows = { en = "Shoot %d arrows", ja = "矢を%d本射る" },
	quest_round30 = { en = "Score 30+ in a round", ja = "1ラウンドで30点以上を取る" },
	quest_rounds = { en = "Finish %d rounds", ja = "ラウンドを%d回終える" },
	quest_far = { en = "Hit a 30m+ target %d times", ja = "30m以上の的に%d回当てる" },
	quest_score8 = { en = "Score 8+ on %d arrows", ja = "8点以上を%d回出す" },
	quest_done = { en = "Quest done! +%d coins", ja = "おつかい達成! +%d コイン" },
	quest_reward = { en = "+%d", ja = "+%d" },
	-- 遊んだ時間
	playtime_got = { en = "Playtime gift +%d coins", ja = "遊んだ時間のプレゼント +%d コイン" },
	playtime_next = { en = "Gift in %d:%02d", ja = "プレゼントまで %d:%02d" },
	-- お店
	shop = { en = "Shop", ja = "お店" },
	shop_title = { en = "Bow shop", ja = "弓のお店" },
	buy = { en = "Buy %d", ja = "%d で買う" },
	equip = { en = "Equip", ja = "使う" },
	equipped = { en = "Equipped", ja = "使用中" },
	need_lv = { en = "Lv %d", ja = "Lv%d から" },
	from_boss = { en = "Boss reward (soon)", ja = "ボス戦で入手（準備中）" },
	pass_btn = { en = "%d R$", ja = "%d R$" },
	soon = { en = "Soon", ja = "準備中" },
	not_enough = { en = "Not enough coins", ja = "コインが足りません" },
	bought = { en = "Got %s!", ja = "%s を手に入れた!" },
	trails_title = { en = "Arrow trails", ja = "矢の光" },
	trail_none = { en = "Bow color", ja = "弓の色" },
	trail_sun = { en = "Sun", ja = "太陽" },
	trail_rainbow = { en = "Rainbow", ja = "虹" },
	passes_title = { en = "Passes & coins", ja = "ゲームパスとコイン" },
	pass_coins2x = { en = "2x coins", ja = "コイン2倍" },
	pass_trails = { en = "Rainbow trail", ja = "虹の矢の光" },
	pass_thunder = { en = "Thunder bow", ja = "雷の弓" },
	product_coins_s = { en = "%d coins", ja = "%d コイン" },
	product_coins_m = { en = "%d coins", ja = "%d コイン" },
	-- 弓の名前
	bow_wood = { en = "Wooden Bow", ja = "木の弓" },
	bow_hunter = { en = "Hunter Bow", ja = "狩人の弓" },
	bow_ice = { en = "Ice Bow", ja = "氷の弓" },
	bow_fire = { en = "Fire Bow", ja = "炎の弓" },
	bow_crystal = { en = "Forest Crystal Bow", ja = "森の結晶の弓" },
	bow_thunder = { en = "Thunder Bow", ja = "雷の弓" },
	-- 看板
	board_today = { en = "Today's Top", ja = "今日のランキング" },
	board_all = { en = "All-time Top", ja = "歴代ランキング" },
	board_note = { en = "Round score x range bonus", ja = "ラウンド点 × 距離ボーナス" },
}

local isJa = false
function Text.setLocale(localeId: string)
	isJa = string.sub(string.lower(localeId), 1, 2) == "ja"
end

function Text.isJa(): boolean
	return isJa
end

function Text.get(key: string, ...: any): string
	local entry = S[key]
	if not entry then
		return key
	end
	local fmt = if isJa then entry.ja else entry.en
	if select("#", ...) > 0 then
		local ok, res = pcall(string.format, fmt, ...)
		return if ok then res else fmt
	end
	return fmt
end

return Text

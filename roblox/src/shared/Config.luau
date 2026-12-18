--!strict
-- アーチェリーワールド（ロブロックス版）の調整用の数値。試作（Three.js）の値をスタッドに換算している。
local Config = {}

Config.VERSION = "v0.1.0"

local M = 3.57 -- 1m = 約3.57スタッド
Config.STUDS_PER_METER = M

-- ---- 弓と矢（試作 src/main.ts の値） ----
Config.ARROWS_PER_ROUND = 5
Config.GRAVITY = 9.8 * M
Config.SPEED_MIN = 18 * M
Config.SPEED_MAX = 60 * M
Config.MIN_DRAW = 0.2
Config.YAW_RATE = math.rad(35)
Config.PITCH_RATE = math.rad(20)
Config.FINE_MAX = math.rad(6)
Config.YAW_LIMIT = 1.0
Config.PITCH_MIN = math.rad(-10)
Config.PITCH_MAX = math.rad(45)
Config.PITCH_START = math.rad(3)
Config.PREVIEW_RATIO = 0.4
Config.WIND_MAX = 1.5 * M -- 横風（加速度）
Config.ARROW_LEN = 0.88 * M
Config.ARROW_MAX_AGE = 5
Config.FIRE_COOLDOWN = 0.6
Config.PC_CHARGE_TIME = 1.0 -- PC: 押しっぱなしで100%になるまでの秒数

-- ---- 的 ----
Config.TARGET_RADIUS = 1.2 * M
Config.TARGET_RIM = 0.08 * M
Config.TARGET_HEIGHT = 1.6 * M
Config.RING_SCORES = { 10, 8, 6, 4, 2 }

-- 距離（レベルで解放）。coin = コインと順位ポイントの倍率
Config.DISTANCES = {
	{ meters = 10, level = 1, mult = 1 },
	{ meters = 20, level = 2, mult = 1.5 },
	{ meters = 30, level = 4, mult = 2 },
	{ meters = 50, level = 6, mult = 3 },
}

-- ---- 練習場 ----
Config.LANE_COUNT = 8
Config.LANE_SPACING = 24

-- ---- 成長 ----
function Config.xpToNext(level: number): number
	return 40 + (level - 1) * 30
end
Config.ROUND_XP_BONUS = 5
Config.FRIEND_BONUS = 1.2

-- 弓。trail = 矢の光の色（nil = なし）。強さは全部同じ（見た目だけ違う）
export type Bow = {
	id: string,
	level: number,
	price: number,
	color: Color3,
	trail: Color3?,
	pass: string?,
	locked: string?,
}
Config.BOWS = {
	{ id = "wood", level = 1, price = 0, color = Color3.fromRGB(139, 94, 52), trail = nil },
	{ id = "hunter", level = 5, price = 300, color = Color3.fromRGB(92, 64, 40), trail = Color3.fromRGB(255, 255, 255) },
	{ id = "ice", level = 10, price = 800, color = Color3.fromRGB(150, 220, 255), trail = Color3.fromRGB(110, 210, 255) },
	{ id = "fire", level = 15, price = 1500, color = Color3.fromRGB(255, 120, 40), trail = Color3.fromRGB(255, 140, 40) },
	{ id = "crystal", level = 1, price = 0, color = Color3.fromRGB(80, 220, 120), trail = Color3.fromRGB(80, 255, 130), locked = "boss" },
	{ id = "thunder", level = 1, price = 0, color = Color3.fromRGB(160, 90, 255), trail = Color3.fromRGB(170, 110, 255), pass = "thunder" },
} :: { Bow }

function Config.bow(id: string): Bow?
	for _, b in Config.BOWS do
		if b.id == id then
			return b
		end
	end
	return nil
end

-- 矢の光（弓の色より優先）
Config.TRAILS = {
	sun = { color = Color3.fromRGB(255, 210, 60) }, -- 毎日のごほうび7日目
	rainbow = { color = Color3.fromRGB(255, 80, 200), rainbow = true }, -- ゲームパス
}

-- ---- 収益（IDは公開時にゲームパス・商品を作ってから入れる。0 = 準備中） ----
Config.PASSES = {
	thunder = { id = 0, price = 199 },
	coins2x = { id = 0, price = 149 },
	trails = { id = 0, price = 99 },
}
Config.PRODUCTS = {
	coins_s = { id = 0, price = 25, coins = 300 },
	coins_m = { id = 0, price = 49, coins = 800 },
}

-- ---- 人が離れにくい仕組み ----
-- 毎日のごほうび（7日周期）。1日空いても連続は続く、2日空くとリセット
Config.DAILY_REWARDS = { 50, 75, 100, 150, 200, 300, 500 }
Config.DAILY_DAY7_TRAIL = "sun"
Config.DAILY_GRACE_DAYS = 2 -- 前回からこの日数以内なら連続を続ける

-- 1回の滞在で遊んだ時間のごほうび（分, コイン）
Config.PLAYTIME_REWARDS = {
	{ minutes = 5, coins = 30 },
	{ minutes = 10, coins = 50 },
	{ minutes = 20, coins = 80 },
	{ minutes = 30, coins = 120 },
}

-- 今日のおつかい（毎日3つ選ぶ）
Config.QUESTS = {
	{ id = "bulls", stat = "bullseye", goal = 3, reward = 100 },
	{ id = "arrows", stat = "arrows", goal = 30, reward = 60 },
	{ id = "round30", stat = "round30", goal = 1, reward = 80 },
	{ id = "rounds", stat = "rounds", goal = 5, reward = 80 },
	{ id = "far", stat = "farHits", goal = 5, reward = 100 },
	{ id = "score8", stat = "score8", goal = 10, reward = 90 },
}
Config.QUESTS_PER_DAY = 3

Config.FIRST_HIT_COINS = 100
Config.FIRST_BULLSEYE_COINS = 150

Config.SOUNDS = {
	shoot = "rbxasset://sounds/swordlunge.wav",
	hit = "rbxasset://sounds/electronicpingshort.wav",
	ui = "rbxasset://sounds/button.wav",
}

function Config.today(): number
	return math.floor(os.time() / 86400)
end

return Config

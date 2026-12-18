--!strict
-- プレイヤーの保存データ。60秒ごと・退出時・サーバー終了時に保存。
-- 読み込みに失敗した人のデータは絶対に上書きしない。
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Data = {}

local STORE_NAME = "ArcheryWorld_v1"

export type Profile = {
	coins: number,
	xp: number,
	level: number,
	bows: { [string]: boolean },
	equipped: string,
	trails: { [string]: boolean },
	trail: string, -- "" = 弓の色
	bests: { [string]: number }, -- 距離ごとの自己ベスト
	daily: { streak: number, lastDay: number },
	quests: { day: number, ids: { string }, progress: { [string]: number }, done: { [string]: boolean } },
	tutorialDone: boolean,
	firstHit: boolean,
	firstBull: boolean,
	rankDay: { day: number, pts: number },
	rankAll: number,
	purchases: { string },
	totalArrows: number,
}

local function defaults(): Profile
	return {
		coins = 0,
		xp = 0,
		level = 1,
		bows = { wood = true },
		equipped = "wood",
		trails = {},
		trail = "",
		bests = {},
		daily = { streak = 0, lastDay = 0 },
		quests = { day = 0, ids = {}, progress = {}, done = {} },
		tutorialDone = false,
		firstHit = false,
		firstBull = false,
		rankDay = { day = 0, pts = 0 },
		rankAll = 0,
		purchases = {},
		totalArrows = 0,
	}
end

-- 古い保存データに新しい項目が足りなければ足す
local function reconcile(saved: any): Profile
	local base = defaults() :: any
	if type(saved) ~= "table" then
		return base
	end
	for k, v in base do
		if saved[k] == nil then
			saved[k] = v
		elseif type(v) == "table" and type(saved[k]) == "table" then
			for k2, v2 in v do
				if saved[k][k2] == nil then
					saved[k][k2] = v2
				end
			end
		end
	end
	return saved
end

local store: DataStore? = nil
do
	local ok, res = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = res
	else
		warn("[Data] DataStore が使えません（Studio では「ゲーム設定 > セキュリティ > API サービスへのアクセス」をオン）:", res)
	end
end

local profiles: { [Player]: Profile } = {}
local loadFailed: { [Player]: boolean } = {}

function Data.load(player: Player): Profile
	local key = "u_" .. player.UserId
	local result: any = nil
	local ok = false
	if store then
		for attempt = 1, 3 do
			local s, res = pcall(function()
				return (store :: DataStore):GetAsync(key)
			end)
			if s then
				ok = true
				result = res
				break
			end
			warn("[Data] 読み込み失敗", attempt, res)
			task.wait(attempt)
		end
	end
	if not ok then
		loadFailed[player] = true
	end
	local profile = reconcile(result)
	profiles[player] = profile
	return profile
end

function Data.get(player: Player): Profile?
	return profiles[player]
end

function Data.canSave(player: Player): boolean
	return store ~= nil and not loadFailed[player] and profiles[player] ~= nil
end

function Data.save(player: Player): boolean
	if not Data.canSave(player) then
		return false
	end
	local profile = profiles[player]
	local key = "u_" .. player.UserId
	local ok, err = pcall(function()
		(store :: DataStore):UpdateAsync(key, function()
			return profile
		end)
	end)
	if not ok then
		warn("[Data] 保存失敗", player.Name, err)
	end
	return ok
end

function Data.release(player: Player)
	Data.save(player)
	profiles[player] = nil
	loadFailed[player] = nil
end

function Data.start()
	task.spawn(function()
		while true do
			task.wait(60)
			for player in profiles do
				task.spawn(Data.save, player)
			end
		end
	end)
	game:BindToClose(function()
		local pending = 0
		for _, player in Players:GetPlayers() do
			pending += 1
			task.spawn(function()
				Data.save(player)
				pending -= 1
			end)
		end
		local t0 = os.clock()
		while pending > 0 and os.clock() - t0 < 25 do
			task.wait(0.1)
		end
	end)
end

return Data

--!strict
-- アーチェリーワールド サーバー本体。
-- 当たり判定・点数・コイン・保存はすべてここで決める（スマホ側の申告は信用しない）。
local MarketplaceService = game:GetService("MarketplaceService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Ballistics = require(Shared:WaitForChild("Ballistics"))
local Server = ServerScriptService:WaitForChild("Server")
local Data = require(Server:WaitForChild("Data"))
local Map = require(Server:WaitForChild("Map"))

local M = Config.STUDS_PER_METER

-- ---- 通信 ----
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function remote(name: string): RemoteEvent
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
	return r
end
local Fire = remote("Fire") -- スマホ → サーバー: 射った
local Action = remote("Action") -- スマホ → サーバー: ボタン操作
local ShotFx = remote("ShotFx") -- サーバー → 全員: 矢を見せる
local Push = remote("Push") -- サーバー → 1人: 状態・お知らせ
remotes.Parent = ReplicatedStorage

local map = Map.build()

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { map.range }

-- ---- 状態 ----
type LaneState = {
	lane: Map.Lane,
	meters: number,
	arrowsLeft: number,
	score: number,
	hits: { number },
	wind: number,
	lastFire: number,
	phase: string, -- "aim" | "wait" | "result"
}
local laneOf: { [Player]: LaneState } = {}
local laneTaken: { [number]: Player } = {}
local passes: { [Player]: { [string]: boolean } } = {}
local friendOnline: { [Player]: boolean } = {}
local joinClock: { [Player]: number } = {}
local playtimeClaimed: { [Player]: number } = {}
local lastMeters: { [Player]: number } = {}
local rng = Random.new()

local function toast(player: Player, key: string, ...: any)
	Push:FireClient(player, "toast", key, { ... })
end

local function celebrate(player: Player, key: string, ...: any)
	Push:FireClient(player, "celebrate", key, { ... })
end

local function distInfo(meters: number)
	for _, d in Config.DISTANCES do
		if d.meters == meters then
			return d
		end
	end
	return Config.DISTANCES[1]
end

local function bowTrail(p: Data.Profile): (Color3?, boolean)
	if p.trail ~= "" and p.trails[p.trail] then
		local t = (Config.TRAILS :: any)[p.trail]
		if t then
			return t.color, t.rainbow == true
		end
	end
	local b = Config.bow(p.equipped)
	return if b then b.trail else nil, false
end

-- ---- 毎日・おつかい ----
local function ensureQuests(p: Data.Profile, today: number)
	if p.quests.day == today and #p.quests.ids == Config.QUESTS_PER_DAY then
		return
	end
	local pool = {}
	for _, q in Config.QUESTS do
		table.insert(pool, q.id)
	end
	local r = Random.new(today * 7919 + 13)
	for i = #pool, 2, -1 do
		local j = r:NextInteger(1, i)
		pool[i], pool[j] = pool[j], pool[i]
	end
	p.quests = { day = today, ids = {}, progress = {}, done = {} }
	for i = 1, Config.QUESTS_PER_DAY do
		table.insert(p.quests.ids, pool[i])
	end
end

local function questDef(id: string)
	for _, q in Config.QUESTS do
		if q.id == id then
			return q
		end
	end
	return nil
end

local function dailyNext(p: Data.Profile, today: number): (number, number, boolean)
	-- 戻り値: 次に受け取る日（1〜7）, 新しい連続日数, 今日受け取れるか
	if p.daily.lastDay == today then
		local idx = ((math.max(p.daily.streak, 1) - 1) % 7) + 1
		return idx, p.daily.streak, false
	end
	local streak = 1
	if p.daily.lastDay > 0 and today - p.daily.lastDay <= Config.DAILY_GRACE_DAYS then
		streak = p.daily.streak + 1
	end
	return ((streak - 1) % 7) + 1, streak, true
end

local function setLeaderstats(player: Player, p: Data.Profile)
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		local lv = ls:FindFirstChild("Lv") :: IntValue?
		local coins = ls:FindFirstChild("Coins") :: IntValue?
		if lv then
			lv.Value = p.level
		end
		if coins then
			coins.Value = p.coins
		end
	end
end

local function snapshot(player: Player, p: Data.Profile)
	local today = Config.today()
	ensureQuests(p, today)
	local idx, _, canClaim = dailyNext(p, today)
	local quests = {}
	for _, id in p.quests.ids do
		local q = questDef(id)
		if q then
			table.insert(quests, { id = id, goal = q.goal, progress = math.min(p.quests.progress[id] or 0, q.goal), done = p.quests.done[id] == true, reward = q.reward })
		end
	end
	local nextPlay = nil
	local claimed = playtimeClaimed[player] or 0
	local pr = Config.PLAYTIME_REWARDS[claimed + 1]
	if pr and joinClock[player] then
		nextPlay = math.max(0, pr.minutes * 60 - (os.clock() - joinClock[player]))
	end
	return {
		coins = p.coins,
		level = p.level,
		xp = p.xp,
		xpNext = Config.xpToNext(p.level),
		bows = p.bows,
		equipped = p.equipped,
		trails = p.trails,
		trail = p.trail,
		bests = p.bests,
		daily = { index = idx, canClaim = canClaim, streak = p.daily.streak },
		quests = quests,
		tutorialDone = p.tutorialDone,
		playtimeNext = nextPlay,
		passes = passes[player] or {},
		canSave = Data.canSave(player),
	}
end

local function pushState(player: Player)
	local p = Data.get(player)
	if not p then
		return
	end
	setLeaderstats(player, p)
	Push:FireClient(player, "state", snapshot(player, p))
end

local function grantCoins(player: Player, p: Data.Profile, n: number)
	p.coins += math.max(0, math.floor(n))
	setLeaderstats(player, p)
end

local function addStat(player: Player, p: Data.Profile, stat: string, n: number)
	ensureQuests(p, Config.today())
	for _, id in p.quests.ids do
		local q = questDef(id)
		if q and q.stat == stat and not p.quests.done[id] then
			local v = (p.quests.progress[id] or 0) + n
			p.quests.progress[id] = v
			if v >= q.goal then
				p.quests.done[id] = true
				grantCoins(player, p, q.reward)
				toast(player, "quest_done", q.reward)
			end
		end
	end
end

local function addXp(player: Player, p: Data.Profile, n: number)
	local ups = {}
	local dists = {}
	local bows = {}
	p.xp += n
	while p.xp >= Config.xpToNext(p.level) do
		p.xp -= Config.xpToNext(p.level)
		p.level += 1
		table.insert(ups, p.level)
		for _, d in Config.DISTANCES do
			if d.level == p.level then
				table.insert(dists, d.meters)
			end
		end
		for _, b in Config.BOWS do
			if b.level == p.level and b.price > 0 and not b.pass and not b.locked then
				table.insert(bows, b.id)
			end
		end
	end
	setLeaderstats(player, p)
	return ups, dists, bows
end

-- ---- ランキング ----
local rankAllStore: OrderedDataStore? = nil
pcall(function()
	rankAllStore = DataStoreService:GetOrderedDataStore("Rank_All_v1")
end)
local function rankDayStore(day: number): OrderedDataStore?
	local ok, s = pcall(function()
		return DataStoreService:GetOrderedDataStore("Rank_Day_v1_" .. day)
	end)
	return if ok then s else nil
end

local function updateRanking(player: Player, p: Data.Profile, pts: number)
	if pts <= 0 then
		return
	end
	local today = Config.today()
	if p.rankDay.day ~= today then
		p.rankDay = { day = today, pts = 0 }
	end
	local key = tostring(player.UserId)
	if pts > p.rankDay.pts then
		p.rankDay.pts = pts
		local s = rankDayStore(today)
		if s then
			task.spawn(pcall, function()
				(s :: OrderedDataStore):SetAsync(key, pts)
			end)
		end
	end
	if pts > p.rankAll then
		p.rankAll = pts
		if rankAllStore then
			task.spawn(pcall, function()
				(rankAllStore :: OrderedDataStore):SetAsync(key, pts)
			end)
		end
	end
end

local nameCache: { [number]: string } = {}
local function nameOf(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local ok, n = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local name = if ok then n else ("#" .. userId)
	nameCache[userId] = name
	return name
end

local function renderBoard(frame: Frame, title: string, rows: { { name: string, pts: number } })
	frame:ClearAllChildren()
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 4)
	list.Parent = frame
	local function line(text: string, size: number, color: Color3)
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, -20, 0, size)
		l.BackgroundTransparency = 1
		l.Text = text
		l.TextScaled = true
		l.Font = Enum.Font.FredokaOne
		l.TextColor3 = color
		l.Parent = frame
	end
	line(title, 70, Color3.fromRGB(255, 214, 80))
	line("Round score x range bonus / ラウンド点 × 距離ボーナス", 26, Color3.fromRGB(190, 190, 200))
	if #rows == 0 then
		line("---", 34, Color3.fromRGB(200, 200, 200))
	end
	for i, r in rows do
		line(string.format("%d. %s   %d", i, r.name, r.pts), 34, if i <= 3 then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(210, 210, 215))
	end
end

local function fetchTop(s: OrderedDataStore?): { { name: string, pts: number } }
	local rows = {}
	if not s then
		return rows
	end
	local ok, pages = pcall(function()
		return (s :: OrderedDataStore):GetSortedAsync(false, 10)
	end)
	if not ok then
		return rows
	end
	for _, e in (pages :: DataStorePages):GetCurrentPage() do
		local uid = tonumber(e.key)
		table.insert(rows, { name = if uid then nameOf(uid) else tostring(e.key), pts = e.value })
	end
	return rows
end

task.spawn(function()
	while true do
		renderBoard(map.boards.today, "Today's Top / 今日のランキング", fetchTop(rankDayStore(Config.today())))
		renderBoard(map.boards.all, "All-time Top / 歴代ランキング", fetchTop(rankAllStore))
		task.wait(60)
	end
end)

-- ---- 弓を手に持たせる（仮の見た目） ----
local function attachBow(character: Model, bowId: string)
	local old = character:FindFirstChild("HeldBow")
	if old then
		old:Destroy()
	end
	local hand = (character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")) :: BasePart?
	if not hand then
		return
	end
	local b = Config.bow(bowId) or Config.BOWS[1]
	local model = Instance.new("Model")
	model.Name = "HeldBow"
	local base = hand.CFrame * CFrame.new(0, -0.2, -0.3)
	local function bp(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material)
		local p = Instance.new("Part")
		p.Size = size
		p.CFrame = base * cf
		p.Color = color
		p.Material = material
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.Anchored = false
		p.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0 = hand
		w.Part1 = p
		w.Parent = p
		return p
	end
	local mat = if b.trail then Enum.Material.Neon else Enum.Material.Wood
	bp(Vector3.new(0.3, 0.9, 0.3), CFrame.new(), Color3.fromRGB(60, 40, 25), Enum.Material.Fabric)
	for _, sy in { 1, -1 } do
		bp(Vector3.new(0.22, 1.6, 0.22), CFrame.new(0, sy * 1.15, -0.2) * CFrame.Angles(math.rad(sy * 18), 0, 0), b.color, mat)
		bp(Vector3.new(0.18, 1.2, 0.18), CFrame.new(0, sy * 2.35, 0.05) * CFrame.Angles(math.rad(sy * -20), 0, 0), b.color, mat)
	end
	bp(Vector3.new(0.05, 5.6, 0.05), CFrame.new(0, 0, 0.45), Color3.fromRGB(240, 240, 240), Enum.Material.SmoothPlastic)
	model.Parent = character
end

-- ---- レーン ----
local function setLaneAttrs(player: Player, st: LaneState?)
	if not st then
		for _, k in { "Lane", "LaneMeters", "ArrowsLeft", "RoundScore", "Wind", "LanePhase", "StandCF", "TargetPos" } do
			player:SetAttribute(k, nil)
		end
		return
	end
	player:SetAttribute("Lane", st.lane.index)
	player:SetAttribute("LaneMeters", st.meters)
	player:SetAttribute("ArrowsLeft", st.arrowsLeft)
	player:SetAttribute("RoundScore", st.score)
	player:SetAttribute("Wind", st.wind)
	player:SetAttribute("LanePhase", st.phase)
	player:SetAttribute("StandCF", st.lane.standCF)
	player:SetAttribute("TargetPos", st.lane.face.Position)
end

local function resetRound(player: Player, st: LaneState)
	st.arrowsLeft = Config.ARROWS_PER_ROUND
	st.score = 0
	st.hits = {}
	st.wind = math.round((rng:NextNumber() * 2 - 1) * (Config.WIND_MAX / M) * 10) / 10 * M
	st.phase = "aim"
	st.lastFire = 0
	setLaneAttrs(player, st)
end

local function freeLane(player: Player, teleport: boolean)
	local st = laneOf[player]
	if not st then
		return
	end
	laneOf[player] = nil
	if laneTaken[st.lane.index] == player then
		laneTaken[st.lane.index] = nil
	end
	st.lane.prompt.Enabled = true
	setLaneAttrs(player, nil)
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = 16
		hum.JumpHeight = 7.2
		hum.AutoRotate = true
	end
	if teleport and character then
		character:PivotTo(st.lane.standCF * CFrame.new(0, 0, 9))
	end
end

local function enterLane(player: Player, index: number)
	if laneOf[player] or laneTaken[index] then
		return
	end
	local lane = map.lanes[index]
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local p = Data.get(player)
	if not lane or not character or not hum or hum.Health <= 0 or not p then
		return
	end
	laneTaken[index] = player
	lane.prompt.Enabled = false
	local meters = lastMeters[player] or 10
	if p.level < distInfo(meters).level then
		meters = 10
	end
	lane:setDistance(meters)
	local st: LaneState = {
		lane = lane,
		meters = meters,
		arrowsLeft = Config.ARROWS_PER_ROUND,
		score = 0,
		hits = {},
		wind = 0,
		lastFire = 0,
		phase = "aim",
	}
	laneOf[player] = st
	hum.WalkSpeed = 0
	hum.JumpHeight = 0
	hum.AutoRotate = false
	character:PivotTo(lane.standCF)
	resetRound(player, st)
end

for _, lane in map.lanes do
	lane.prompt.Triggered:Connect(function(player)
		enterLane(player, lane.index)
	end)
end

local function finishRound(player: Player, st: LaneState)
	if laneOf[player] ~= st or st.phase ~= "wait" then
		return
	end
	local p = Data.get(player)
	if not p then
		return
	end
	local d = distInfo(st.meters)
	local base = math.floor(st.score * d.mult + 0.5)
	local coins = base
	local friend = friendOnline[player] == true
	if friend then
		coins = math.floor(coins * Config.FRIEND_BONUS + 0.5)
	end
	local pp = passes[player]
	if pp and pp.coins2x then
		coins *= 2
	end
	grantCoins(player, p, coins)
	local xp = st.score + Config.ROUND_XP_BONUS
	local ups, dists, bows = addXp(player, p, xp)
	local key = tostring(st.meters)
	local newBest = st.score > 0 and st.score > (p.bests[key] or 0)
	if newBest then
		p.bests[key] = st.score
	end
	addStat(player, p, "rounds", 1)
	if st.score >= 30 then
		addStat(player, p, "round30", 1)
	end
	updateRanking(player, p, base)
	st.phase = "result"
	setLaneAttrs(player, st)
	Push:FireClient(player, "roundResult", {
		score = st.score,
		max = Config.ARROWS_PER_ROUND * Config.RING_SCORES[1],
		hits = st.hits,
		meters = st.meters,
		coins = coins,
		xp = xp,
		friend = friend,
		newBest = newBest,
		levelUps = ups,
		unlockedDists = dists,
		unlockedBows = bows,
	})
	pushState(player)
end

Fire.OnServerEvent:Connect(function(player: Player, origin: any, dir: any, draw: any)
	if typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" or type(draw) ~= "number" then
		return
	end
	local st = laneOf[player]
	local p = Data.get(player)
	if not st or not p or st.phase ~= "aim" or st.arrowsLeft <= 0 then
		return
	end
	local now = os.clock()
	if now - st.lastFire < Config.FIRE_COOLDOWN - 0.1 then
		return
	end
	if draw ~= draw or draw < Config.MIN_DRAW then
		return
	end
	draw = math.min(draw, 1)
	local mag = dir.Magnitude
	if mag < 0.5 or mag > 1.5 or mag ~= mag then
		return
	end
	dir = dir.Unit
	local pitch = math.asin(math.clamp(dir.Y, -1, 1))
	if pitch < Config.PITCH_MIN - Config.FINE_MAX - 0.05 or pitch > Config.PITCH_MAX + Config.FINE_MAX + 0.05 then
		return
	end
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp or (origin - hrp.Position).Magnitude > 8 then
		return
	end

	st.lastFire = now
	st.arrowsLeft -= 1
	local vel = dir * Ballistics.speedFor(draw)
	local res = Ballistics.simulate(origin, vel, st.wind, rayParams)
	local score = 0
	local onTarget = false
	if res.hit and res.hit.Instance == st.lane.face then
		onTarget = true
		score = Ballistics.scoreFor(st.lane.face, res.pos)
	end
	local trailColor, rainbow = bowTrail(p)
	ShotFx:FireAllClients(player, origin, vel, st.wind, res.pos, res.time, score, onTarget, trailColor, rainbow)

	st.score += score
	table.insert(st.hits, score)
	player:SetAttribute("ArrowsLeft", st.arrowsLeft)

	p.totalArrows += 1
	addStat(player, p, "arrows", 1)
	if score == 10 then
		addStat(player, p, "bullseye", 1)
	end
	if score >= 8 then
		addStat(player, p, "score8", 1)
	end
	if score > 0 and st.meters >= 30 then
		addStat(player, p, "farHits", 1)
	end

	local firstHit = score > 0 and not p.firstHit
	local firstBull = score == 10 and not p.firstBull
	if firstHit then
		p.firstHit = true
		p.tutorialDone = true
		grantCoins(player, p, Config.FIRST_HIT_COINS)
	end
	if firstBull then
		p.firstBull = true
		grantCoins(player, p, Config.FIRST_BULLSEYE_COINS)
	end

	local last = st.arrowsLeft == 0
	if last then
		st.phase = "wait"
	end
	task.delay(res.time, function()
		if laneOf[player] ~= st then
			return
		end
		player:SetAttribute("RoundScore", st.score)
		player:SetAttribute("LanePhase", st.phase)
		if firstBull then
			celebrate(player, "first_bull", Config.FIRST_BULLSEYE_COINS)
		elseif firstHit then
			celebrate(player, "first_hit", Config.FIRST_HIT_COINS)
		end
		pushState(player)
	end)
	if last then
		task.delay(res.time + 0.9, finishRound, player, st)
	end
end)

-- ---- ボタン操作 ----
local function buyBow(player: Player, p: Data.Profile, id: string)
	local b = Config.bow(id)
	if not b or b.pass or b.locked or p.bows[id] then
		return
	end
	if p.level < b.level then
		toast(player, "need_lv", b.level)
		return
	end
	if p.coins < b.price then
		toast(player, "not_enough")
		return
	end
	p.coins -= b.price
	p.bows[id] = true
	p.equipped = id
	if player.Character then
		attachBow(player.Character, id)
	end
	toast(player, "bought", "@bow_" .. id)
end

local handlers: { [string]: (Player, Data.Profile, any) -> () } = {
	again = function(player, _p, _v)
		local st = laneOf[player]
		if st and st.phase == "result" then
			resetRound(player, st)
		end
	end,
	distance = function(player, p, v)
		local st = laneOf[player]
		if not st or type(v) ~= "number" then
			return
		end
		local d = distInfo(v)
		if d.meters ~= v or p.level < d.level then
			return
		end
		local fresh = st.phase == "aim" and st.arrowsLeft == Config.ARROWS_PER_ROUND
		if st.phase ~= "result" and not fresh then
			return
		end
		st.meters = v
		lastMeters[player] = v
		st.lane:setDistance(v)
		resetRound(player, st)
	end,
	leave = function(player, _p, _v)
		freeLane(player, true)
	end,
	claimDaily = function(player, p, _v)
		local today = Config.today()
		local idx, streak, can = dailyNext(p, today)
		if not can then
			return
		end
		p.daily = { streak = streak, lastDay = today }
		local amount = Config.DAILY_REWARDS[idx]
		grantCoins(player, p, amount)
		toast(player, "daily_got", amount)
		if idx == 7 and not p.trails[Config.DAILY_DAY7_TRAIL] then
			p.trails[Config.DAILY_DAY7_TRAIL] = true
			celebrate(player, "daily_trail")
		end
	end,
	buyBow = function(player, p, v)
		if type(v) == "string" then
			buyBow(player, p, v)
		end
	end,
	equipBow = function(player, p, v)
		if type(v) == "string" and p.bows[v] and Config.bow(v) then
			p.equipped = v
			if player.Character then
				attachBow(player.Character, v)
			end
		end
	end,
	equipTrail = function(_player, p, v)
		if v == "" or (type(v) == "string" and p.trails[v]) then
			p.trail = v
		end
	end,
	buyPass = function(player, _p, v)
		local info = type(v) == "string" and (Config.PASSES :: any)[v]
		if not info or info.id == 0 then
			toast(player, "soon")
			return
		end
		MarketplaceService:PromptGamePassPurchase(player, info.id)
	end,
	buyProduct = function(player, _p, v)
		local info = type(v) == "string" and (Config.PRODUCTS :: any)[v]
		if not info or info.id == 0 then
			toast(player, "soon")
			return
		end
		MarketplaceService:PromptProductPurchase(player, info.id)
	end,
	tutorialDone = function(_player, p, _v)
		p.tutorialDone = true
	end,
	requestState = function(_player, _p, _v) end,
}

local lastAction: { [Player]: number } = {}
Action.OnServerEvent:Connect(function(player: Player, name: any, value: any)
	if type(name) ~= "string" then
		return
	end
	local h = handlers[name]
	local p = Data.get(player)
	if not h or not p then
		return
	end
	local now = os.clock()
	if lastAction[player] and now - lastAction[player] < 0.15 then
		return
	end
	lastAction[player] = now
	h(player, p, value)
	pushState(player)
end)

-- ---- ゲームパス・商品 ----
local function applyPasses(player: Player, p: Data.Profile)
	local pp = passes[player] or {}
	if pp.thunder then
		p.bows.thunder = true
	end
	if pp.trails then
		p.trails.rainbow = true
	end
end

local function checkPasses(player: Player)
	local owned = {}
	for key, info in Config.PASSES :: any do
		if info.id ~= 0 then
			local ok, has = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, info.id)
			end)
			owned[key] = ok and has == true
		end
	end
	passes[player] = owned
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
	if not purchased then
		return
	end
	for key, info in Config.PASSES :: any do
		if info.id == passId then
			passes[player] = passes[player] or {}
			passes[player][key] = true
		end
	end
	local p = Data.get(player)
	if p then
		applyPasses(player, p)
		pushState(player)
	end
end)

MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local p = player and Data.get(player)
	if not player or not p or not Data.canSave(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	for _, id in p.purchases do
		if id == receipt.PurchaseId then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
	end
	local product = nil
	for _, info in Config.PRODUCTS :: any do
		if info.id == receipt.ProductId then
			product = info
		end
	end
	if not product then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	grantCoins(player, p, product.coins)
	table.insert(p.purchases, receipt.PurchaseId)
	while #p.purchases > 50 do
		table.remove(p.purchases, 1)
	end
	if not Data.save(player) then
		-- 保存できなかったら取り消して次の機会に
		p.coins -= product.coins
		table.remove(p.purchases)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	toast(player, "result_coins", product.coins)
	pushState(player)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- ---- フレンド ----
local function refreshFriends()
	local list = Players:GetPlayers()
	for _, a in list do
		local found = false
		for _, b in list do
			if a ~= b then
				local ok, yes = pcall(function()
					return a:IsFriendsWith(b.UserId)
				end)
				if ok and yes then
					found = true
					break
				end
			end
		end
		friendOnline[a] = found
	end
end

-- ---- 入退室 ----
local function onCharacter(player: Player, character: Model)
	local p = Data.get(player)
	task.defer(function()
		if p then
			attachBow(character, p.equipped)
		end
	end)
	local hum = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if hum then
		hum.Died:Connect(function()
			freeLane(player, false)
		end)
	end
end

local function onPlayerAdded(player: Player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local lv = Instance.new("IntValue")
	lv.Name = "Lv"
	lv.Parent = ls
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Parent = ls
	ls.Parent = player

	local p = Data.load(player)
	if player.Parent == nil then
		Data.release(player)
		return
	end
	joinClock[player] = os.clock()
	playtimeClaimed[player] = 0
	checkPasses(player)
	applyPasses(player, p)
	if not p.bows[p.equipped] then
		p.equipped = "wood"
	end
	player:SetAttribute("DataReady", true)
	player.CharacterAdded:Connect(function(c)
		onCharacter(player, c)
	end)
	if player.Character then
		onCharacter(player, player.Character)
	end
	pushState(player)
	task.spawn(refreshFriends)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, pl in Players:GetPlayers() do
	task.spawn(onPlayerAdded, pl)
end

Players.PlayerRemoving:Connect(function(player)
	freeLane(player, false)
	Data.release(player)
	passes[player] = nil
	friendOnline[player] = nil
	joinClock[player] = nil
	playtimeClaimed[player] = nil
	lastMeters[player] = nil
	lastAction[player] = nil
	task.spawn(refreshFriends)
end)

-- 遊んだ時間のごほうび
task.spawn(function()
	while true do
		task.wait(5)
		for player, t0 in joinClock do
			local p = Data.get(player)
			local claimed = playtimeClaimed[player] or 0
			local nextR = Config.PLAYTIME_REWARDS[claimed + 1]
			if p and nextR and os.clock() - t0 >= nextR.minutes * 60 then
				playtimeClaimed[player] = claimed + 1
				grantCoins(player, p, nextR.coins)
				toast(player, "playtime_got", nextR.coins)
				pushState(player)
			end
		end
	end
end)

Data.start()
print("[ArcheryWorld] server ready", Config.VERSION)

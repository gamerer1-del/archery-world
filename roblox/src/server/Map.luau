--!strict
-- 練習場（ロビー）をパーツで組み立てる。見た目は仮。あとで Meshy のモデルに差し替える。
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Map = {}

export type Lane = {
	index: number,
	x: number,
	standCF: CFrame,
	target: Model,
	face: BasePart,
	meters: number,
	setDistance: (self: Lane, meters: number) -> (),
	pad: BasePart,
	prompt: ProximityPrompt,
}

export type Built = {
	range: Folder, -- 矢が当たる物（地面・的・柵）
	lanes: { Lane },
	boards: { today: Frame, all: Frame },
	shopPrompt: ProximityPrompt,
	spawn: SpawnLocation,
}

local M = Config.STUDS_PER_METER
local DECK_TOP = 1
local STAND_Z = 3

local function part(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		p.Shape = props.Shape -- 形を先に決めてから大きさを入れる
	end
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local function sign(parent: Instance, cf: CFrame, size: Vector3, text: string, bg: Color3, fg: Color3, face: Enum.NormalId?): Part
	local p = part({ Name = "Sign", Size = size, CFrame = cf, Color = bg, Material = Enum.Material.SmoothPlastic }, parent)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Back -- 指定なしは +Z（手前）を向く
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = fg
	label.Parent = gui
	return p
end

local function buildTarget(parent: Instance, name: string): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = name
	local R = Config.TARGET_RADIUS
	local rim = Config.TARGET_RIM
	-- 円柱は X 軸が向き。Y 軸まわりに90度回して Z 方向（射手の方）へ向ける
	local rot = CFrame.Angles(0, math.rad(90), 0)
	local face = part({
		Name = "Face",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.6, (R + rim) * 2, (R + rim) * 2),
		CFrame = rot,
		Color = Color3.fromRGB(245, 245, 240),
		Material = Enum.Material.SmoothPlastic,
	}, model)
	local colors = {
		Color3.fromRGB(255, 214, 40), -- 10
		Color3.fromRGB(230, 50, 50), -- 8
		Color3.fromRGB(40, 140, 230), -- 6
		Color3.fromRGB(30, 30, 35), -- 4
	}
	for i = 4, 1, -1 do
		local rr = R * i / #Config.RING_SCORES
		part({
			Name = "Ring" .. i,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.05, rr * 2, rr * 2),
			CFrame = CFrame.new(0, 0, 0.3 + (5 - i) * 0.02) * rot,
			Color = colors[i],
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		}, model)
	end
	local wood = Color3.fromRGB(120, 80, 45)
	for _, sx in { -1, 1 } do
		part({
			Name = "Leg",
			Size = Vector3.new(0.5, Config.TARGET_HEIGHT + R, 0.5),
			CFrame = CFrame.new(sx * R * 0.7, -(Config.TARGET_HEIGHT) / 2 + 0.2, -0.8) * CFrame.Angles(math.rad(-12), 0, 0),
			Color = wood,
			Material = Enum.Material.Wood,
		}, model)
	end
	model.PrimaryPart = face
	model.Parent = parent
	return model, face
end

function Map.build(): Built
	local root = Instance.new("Folder")
	root.Name = "Lobby"
	root.Parent = workspace
	local range = Instance.new("Folder")
	range.Name = "Range"
	range.Parent = root
	local deco = Instance.new("Folder")
	deco.Name = "Deco"
	deco.Parent = root

	-- 地面
	part({
		Name = "Ground",
		Size = Vector3.new(700, 2, 700),
		Position = Vector3.new(0, -1, -60),
		Color = Color3.fromRGB(96, 168, 72),
		Material = Enum.Material.Grass,
	}, range)

	local laneCount = Config.LANE_COUNT
	local spacing = Config.LANE_SPACING
	local width = laneCount * spacing + 24

	-- 木のデッキ
	part({
		Name = "Deck",
		Size = Vector3.new(width, DECK_TOP, 26),
		Position = Vector3.new(0, DECK_TOP / 2, 10),
		Color = Color3.fromRGB(160, 110, 65),
		Material = Enum.Material.WoodPlanks,
	}, range)
	-- 手前の柵（腰の高さ）
	part({
		Name = "Rail",
		Size = Vector3.new(width, 0.6, 0.6),
		Position = Vector3.new(0, DECK_TOP + 3, -2.5),
		Color = Color3.fromRGB(110, 72, 40),
		Material = Enum.Material.Wood,
		CanCollide = true,
	}, range)
	for i = 0, laneCount do
		local x = (i - laneCount / 2) * spacing
		part({
			Name = "Post",
			Size = Vector3.new(0.8, 3.6, 0.8),
			Position = Vector3.new(x, DECK_TOP + 1.8, -2.5),
			Color = Color3.fromRGB(110, 72, 40),
			Material = Enum.Material.Wood,
		}, range)
	end
	-- 射場の左右と奥の壁
	local far = 50 * M + 30
	for _, sx in { -1, 1 } do
		part({
			Name = "SideFence",
			Size = Vector3.new(1, 6, far),
			Position = Vector3.new(sx * (width / 2 + 2), 3, -far / 2),
			Color = Color3.fromRGB(130, 88, 50),
			Material = Enum.Material.WoodPlanks,
		}, range)
	end
	part({
		Name = "Backstop",
		Size = Vector3.new(width + 6, 18, 4),
		Position = Vector3.new(0, 9, -far),
		Color = Color3.fromRGB(110, 150, 80),
		Material = Enum.Material.Grass,
	}, range)

	-- 距離の線と看板
	for _, d in Config.DISTANCES do
		local z = -d.meters * M
		part({
			Name = "Line" .. d.meters,
			Size = Vector3.new(width - 4, 0.05, 0.4),
			Position = Vector3.new(0, 0.03, z + 3),
			Color = Color3.fromRGB(255, 255, 255),
			Material = Enum.Material.SmoothPlastic,
			CanQuery = false,
			CanCollide = false,
		}, deco)
		for _, sx in { -1, 1 } do
			sign(
				deco,
				CFrame.new(sx * (width / 2 - 3), 1.2, z + 4),
				Vector3.new(4, 2, 0.3),
				d.meters .. "m",
				Color3.fromRGB(255, 205, 40),
				Color3.fromRGB(40, 30, 20)
			)
		end
	end

	-- レーン
	local lanes: { Lane } = {}
	for i = 1, laneCount do
		local x = (i - (laneCount + 1) / 2) * spacing
		local standCF = CFrame.new(x, DECK_TOP + 3, STAND_Z) -- 体の中心の高さ。-Z を向く
		local pad = part({
			Name = "Pad" .. i,
			Size = Vector3.new(7, 0.1, 7),
			Position = Vector3.new(x, DECK_TOP + 0.05, STAND_Z),
			Color = Color3.fromRGB(255, 205, 40),
			Material = Enum.Material.Neon,
			Transparency = 0.35,
			CanCollide = false,
			CanQuery = false,
		}, deco)
		local post = part({
			Name = "LanePost" .. i,
			Size = Vector3.new(1, 4, 1),
			Position = Vector3.new(x + 5, DECK_TOP + 2, STAND_Z + 4),
			Color = Color3.fromRGB(110, 72, 40),
			Material = Enum.Material.Wood,
		}, deco)
		sign(deco, CFrame.new(x + 5, DECK_TOP + 4.6, STAND_Z + 4.6), Vector3.new(2.4, 1.4, 0.2), tostring(i), Color3.fromRGB(30, 30, 35), Color3.fromRGB(255, 255, 255))
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "LanePrompt"
		prompt.ActionText = "Shoot here"
		prompt.ObjectText = "Lane " .. i
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("Lane", i)
		prompt.Parent = post

		local target, face = buildTarget(range, "Target" .. i)
		local lane = {
			index = i,
			x = x,
			standCF = standCF,
			target = target,
			face = face,
			meters = 10,
			pad = pad,
			prompt = prompt,
		} :: any
		function lane.setDistance(self: Lane, meters: number)
			self.meters = meters
			self.target:PivotTo(CFrame.new(self.x, Config.TARGET_HEIGHT, -meters * M) * CFrame.Angles(0, math.rad(90), 0))
		end
		lane:setDistance(10)
		table.insert(lanes, lane :: Lane)
	end

	-- スポーン
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.Position = Vector3.new(0, 0.5, 44)
	spawn.Color = Color3.fromRGB(200, 170, 120)
	spawn.Material = Enum.Material.Slate
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = deco
	-- デッキへの段
	part({
		Name = "Step",
		Size = Vector3.new(width, 0.5, 4),
		Position = Vector3.new(0, 0.25, 25),
		Color = Color3.fromRGB(150, 100, 60),
		Material = Enum.Material.WoodPlanks,
	}, range)

	-- お店の小屋
	local hut = Instance.new("Model")
	hut.Name = "ShopHut"
	hut.Parent = deco
	local hutZ = 78
	local wallC = Color3.fromRGB(225, 195, 150)
	part({ Name = "Floor", Size = Vector3.new(36, 1, 22), Position = Vector3.new(0, 0.5, hutZ), Color = Color3.fromRGB(150, 110, 70), Material = Enum.Material.WoodPlanks }, hut)
	part({ Name = "Back", Size = Vector3.new(36, 14, 1), Position = Vector3.new(0, 7, hutZ + 11), Color = wallC, Material = Enum.Material.WoodPlanks }, hut)
	for _, sx in { -1, 1 } do
		part({ Name = "Side", Size = Vector3.new(1, 14, 22), Position = Vector3.new(sx * 18, 7, hutZ), Color = wallC, Material = Enum.Material.WoodPlanks }, hut)
		part({ Name = "Roof", Size = Vector3.new(22, 1, 26), CFrame = CFrame.new(sx * 9.5, 16, hutZ) * CFrame.Angles(0, 0, math.rad(sx * -22)), Color = Color3.fromRGB(150, 60, 45), Material = Enum.Material.Slate }, hut)
	end
	local counter = part({ Name = "Counter", Size = Vector3.new(16, 3.5, 3), Position = Vector3.new(0, 2.75, hutZ - 6), Color = Color3.fromRGB(120, 80, 45), Material = Enum.Material.Wood }, hut)
	-- 壁に飾った弓（色見本）
	for i, b in Config.BOWS do
		local bx = -12.5 + (i - 1) * 5
		part({ Name = "RackBow", Size = Vector3.new(0.4, 6, 0.4), Position = Vector3.new(bx, 8, hutZ + 10.2), Color = b.color, Material = Enum.Material.SmoothPlastic, CanCollide = false }, hut)
	end
	sign(hut, CFrame.new(0, 13.5, hutZ - 11.2), Vector3.new(14, 3, 0.4), "BOW SHOP", Color3.fromRGB(60, 40, 25), Color3.fromRGB(255, 220, 120), Enum.NormalId.Front)
	local shopPrompt = Instance.new("ProximityPrompt")
	shopPrompt.Name = "ShopPrompt"
	shopPrompt.ActionText = "Open shop"
	shopPrompt.ObjectText = "Shop"
	shopPrompt.HoldDuration = 0
	shopPrompt.MaxActivationDistance = 14
	shopPrompt.RequiresLineOfSight = false
	shopPrompt.Parent = counter

	-- ランキング看板
	local function board(x: number, key: string): Frame
		local p = part({ Name = "Board_" .. key, Size = Vector3.new(22, 16, 1), Position = Vector3.new(x, 11, 32), Color = Color3.fromRGB(35, 35, 40), Material = Enum.Material.SmoothPlastic }, deco)
		for _, sx in { -1, 1 } do
			part({ Name = "BoardLeg", Size = Vector3.new(1, 6, 1), Position = Vector3.new(x + sx * 9, 1.5, 32), Color = Color3.fromRGB(110, 72, 40), Material = Enum.Material.Wood }, deco)
		end
		local gui = Instance.new("SurfaceGui")
		gui.Name = "BoardGui"
		gui.Face = Enum.NormalId.Back
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.Parent = p
		local frame = Instance.new("Frame")
		frame.Name = key
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundTransparency = 1
		frame.Parent = gui
		return frame
	end
	local boards = { today = board(-(width / 2) - 16, "today"), all = board(width / 2 + 16, "all") }

	-- 観客席
	for row = 0, 3 do
		part({
			Name = "Bleacher",
			Size = Vector3.new(30, 1 + row * 1.6, 4),
			Position = Vector3.new(width / 2 + 16, (1 + row * 1.6) / 2, 50 + row * 4),
			Color = Color3.fromRGB(170, 120, 75),
			Material = Enum.Material.WoodPlanks,
		}, deco)
	end

	-- 木（ブロック風）
	local rng = Random.new(7)
	local placed = 0
	while placed < 70 do
		local x = rng:NextNumber(-320, 320)
		local z = rng:NextNumber(-380, 240)
		local outside = math.abs(x) > width / 2 + 30 or z > 110 or z < -far - 15
		if outside then
			placed += 1
			local h = rng:NextNumber(8, 16)
			part({ Name = "Trunk", Size = Vector3.new(2.5, h, 2.5), Position = Vector3.new(x, h / 2, z), Color = Color3.fromRGB(105, 70, 40), Material = Enum.Material.Wood }, deco)
			local s = rng:NextNumber(9, 14)
			part({ Name = "Leaves", Size = Vector3.new(s, s * 0.8, s), Position = Vector3.new(x, h + s * 0.3, z), Color = Color3.fromRGB(60 + rng:NextInteger(0, 30), 140 + rng:NextInteger(0, 40), 60), Material = Enum.Material.Grass }, deco)
		end
	end

	-- 光（昼）
	Lighting.ClockTime = 14
	Lighting.Brightness = 2.5
	Lighting.EnvironmentDiffuseScale = 0.8
	Lighting.EnvironmentSpecularScale = 0.6
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atm = Instance.new("Atmosphere")
		atm.Density = 0.25
		atm.Haze = 1
		atm.Color = Color3.fromRGB(200, 220, 240)
		atm.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		local bloom = Instance.new("BloomEffect")
		bloom.Intensity = 0.4
		bloom.Threshold = 1.6
		bloom.Parent = Lighting
	end

	return {
		range = range,
		lanes = lanes,
		boards = boards,
		shopPrompt = shopPrompt,
		spawn = spawn,
	}
end

return Map

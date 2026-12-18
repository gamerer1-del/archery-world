--!strict
-- アーチェリーワールド スマホ・PC 側。操作、カメラ、矢の見た目、画面の表示。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local LocalizationService = game:GetService("LocalizationService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Ballistics = require(Shared:WaitForChild("Ballistics"))
local Text = require(Shared:WaitForChild("Text"))
local Sticks = require(script:WaitForChild("Sticks"))
local Ui = require(script:WaitForChild("Ui"))
local T = Text.get

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

pcall(function()
	Text.setLocale(LocalizationService.RobloxLocaleId)
end)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Fire = Remotes:WaitForChild("Fire") :: RemoteEvent
local Action = Remotes:WaitForChild("Action") :: RemoteEvent
local ShotFx = Remotes:WaitForChild("ShotFx") :: RemoteEvent
local Push = Remotes:WaitForChild("Push") :: RemoteEvent

local lobby = workspace:WaitForChild("Lobby")
local range = lobby:WaitForChild("Range")

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { range }

-- ---- 画面 ----
local gui = Instance.new("ScreenGui")
gui.Name = "ArcheryHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local function sendAction(name: string, value: any?)
	Action:FireServer(name, value)
end

local ui = Ui.new(gui, sendAction)
local leftStick, rightStick = Sticks.new(gui)
leftStick.frame.Visible = false
rightStick.frame.Visible = false

-- 看板の文字を自分の言語に
local function localizePrompt(p: Instance)
	if p:IsA("ProximityPrompt") then
		if p.Name == "LanePrompt" then
			p.ActionText = T("enter_lane")
		elseif p.Name == "ShopPrompt" then
			p.ActionText = T("open_shop")
			p.ObjectText = T("shop")
		end
	end
end
for _, d in lobby:GetDescendants() do
	localizePrompt(d)
end
lobby.DescendantAdded:Connect(localizePrompt)

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "ShopPrompt" then
		ui.openPanel("shop")
	end
end)

-- ---- サーバーからのお知らせ ----
local shownDaily = false
local tutorialStep: number? = nil

Push.OnClientEvent:Connect(function(kind: string, a: any, b: any)
	if kind == "state" then
		ui.setState(a)
		if not shownDaily and a.daily.canClaim then
			shownDaily = true
			ui.openPanel("daily")
		end
		if a.tutorialDone and tutorialStep then
			tutorialStep = nil
			ui.setTutorial(nil)
		end
	elseif kind == "toast" then
		ui.toast(Ui.format(a, b))
		Ui.playSound(Config.SOUNDS.ui)
	elseif kind == "celebrate" then
		ui.celebrate(Ui.format(a, b))
	elseif kind == "roundResult" then
		task.delay(0.3, function()
			ui.showResult(a)
		end)
	end
end)

-- ---- 矢の見た目 ----
local arrowFolder = Instance.new("Folder")
arrowFolder.Name = "LocalArrows"
arrowFolder.Parent = workspace

type Flying = {
	model: Model,
	head: BasePart,
	origin: Vector3,
	vel: Vector3,
	wind: number,
	hitPos: Vector3,
	time: number,
	t0: number,
	onLand: (() -> ())?,
}
local flying: { Flying } = {}
local stuck: { Model } = {}

local function makeArrow(trailColor: Color3?, rainbow: boolean): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = "Arrow"
	local len = Config.ARROW_LEN
	local shaft = Instance.new("Part")
	shaft.Name = "Shaft"
	shaft.Size = Vector3.new(0.12, 0.12, len)
	shaft.Color = Color3.fromRGB(200, 160, 110)
	shaft.Material = Enum.Material.Wood
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(0.22, 0.22, 0.4)
	head.Color = Color3.fromRGB(170, 170, 180)
	head.Material = Enum.Material.Metal
	local fl = Instance.new("Part")
	fl.Name = "Fletch"
	fl.Size = Vector3.new(0.4, 0.05, 0.5)
	fl.Color = trailColor or Color3.fromRGB(240, 240, 240)
	fl.Material = Enum.Material.SmoothPlastic
	for _, p in { shaft, head, fl } do
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = model
	end
	if trailColor then
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 0.12, 0)
		a0.Parent = shaft
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -0.12, 0)
		a1.Parent = shaft
		local tr = Instance.new("Trail")
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.Lifetime = 0.35
		tr.LightEmission = 1
		tr.FaceCamera = true
		tr.WidthScale = NumberSequence.new(1, 0)
		if rainbow then
			tr.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 60, 60)),
				ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 60)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 230, 100)),
				ColorSequenceKeypoint.new(0.75, Color3.fromRGB(70, 160, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 90, 255)),
			})
		else
			tr.Color = ColorSequence.new(trailColor)
		end
		tr.Transparency = NumberSequence.new(0.1, 1)
		tr.Parent = shaft
	end
	model.PrimaryPart = head
	model.Parent = arrowFolder
	return model, head
end

-- 矢じりの位置 tip、向き dir に矢を置く
local function placeArrow(model: Model, tip: Vector3, dir: Vector3)
	if dir.Magnitude < 1e-4 then
		return
	end
	local d = dir.Unit
	local up = if math.abs(d.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	local cf = CFrame.lookAt(tip, tip + d, up)
	local len = Config.ARROW_LEN
	local shaft = model:FindFirstChild("Shaft") :: BasePart
	local head = model:FindFirstChild("Head") :: BasePart
	local fl = model:FindFirstChild("Fletch") :: BasePart
	head.CFrame = cf * CFrame.new(0, 0, 0.1)
	shaft.CFrame = cf * CFrame.new(0, 0, len / 2)
	fl.CFrame = cf * CFrame.new(0, 0, len - 0.3)
end

local function spawnFlight(origin: Vector3, vel: Vector3, wind: number, hitPos: Vector3, time: number, trailColor: Color3?, rainbow: boolean, onLand: (() -> ())?)
	local model, head = makeArrow(trailColor, rainbow)
	placeArrow(model, origin, vel)
	table.insert(flying, { model = model, head = head, origin = origin, vel = vel, wind = wind, hitPos = hitPos, time = time, t0 = os.clock(), onLand = onLand })
end

local function stepArrows()
	local now = os.clock()
	for i = #flying, 1, -1 do
		local f = flying[i]
		local t = now - f.t0
		if t >= f.time then
			local v = Ballistics.velocity(f.vel, f.wind, f.time)
			placeArrow(f.model, f.hitPos + v.Unit * 0.4, v)
			table.remove(flying, i)
			table.insert(stuck, f.model)
			local m = f.model
			task.delay(10, function()
				local idx = table.find(stuck, m)
				if idx then
					table.remove(stuck, idx)
				end
				m:Destroy()
			end)
			while #stuck > 60 do
				local old = table.remove(stuck, 1)
				if old then
					old:Destroy()
				end
			end
			if f.onLand then
				f.onLand()
			end
		else
			placeArrow(f.model, Ballistics.position(f.origin, f.vel, f.wind, t), Ballistics.velocity(f.vel, f.wind, t))
		end
	end
end

local function myTrail(): (Color3?, boolean)
	local s = ui.state
	if not s then
		return nil, false
	end
	if s.trail ~= "" and s.trails[s.trail] then
		local t = (Config.TRAILS :: any)[s.trail]
		if t then
			return t.color, t.rainbow == true
		end
	end
	local b = Config.bow(s.equipped)
	return if b then b.trail else nil, false
end

-- ---- 軌道の点線 ----
local DOTS = 24
local dots: { BasePart } = {}
for i = 1, DOTS do
	local d = Instance.new("Part")
	d.Name = "AimDot"
	d.Shape = Enum.PartType.Ball
	d.Size = Vector3.new(0.35, 0.35, 0.35)
	d.Anchored = true
	d.CanCollide = false
	d.CanQuery = false
	d.CanTouch = false
	d.CastShadow = false
	d.Material = Enum.Material.Neon
	d.Color = Color3.fromRGB(255, 240, 180)
	d.Transparency = 1
	d.Parent = arrowFolder
	dots[i] = d
end
local function hideDots()
	for _, d in dots do
		d.Transparency = 1
	end
end

-- ---- レーンのモード ----
local inLane = false
local standCF = CFrame.new()
local targetPos = Vector3.zero
local baseYaw = 0
local basePitch = Config.PITCH_START
local fineYaw, finePitch = 0, 0
local draw = 0
local fullDrawBuzzed = false
local busyUntil = 0
local pcCharging = false
local pcCharge = 0
local leftUsedTime = 0
local lastArrowPos: Vector3? = nil
local lookNow: Vector3? = nil

type Pending = { t0: number }
local pendingShots: { Pending } = {}

local controls: any = nil
pcall(function()
	local pm = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule") :: any)
	controls = pm:GetControls()
end)

local function laneInfo()
	local lane = player:GetAttribute("Lane")
	if not lane then
		return nil
	end
	return {
		lane = lane,
		meters = player:GetAttribute("LaneMeters") or 10,
		arrowsLeft = player:GetAttribute("ArrowsLeft") or 0,
		score = player:GetAttribute("RoundScore") or 0,
		wind = player:GetAttribute("Wind") or 0,
		phase = player:GetAttribute("LanePhase") or "aim",
	}
end

local function setTouchControls(on: boolean)
	pcall(function()
		GuiService.TouchControlsEnabled = on
	end)
	if controls then
		pcall(function()
			if on then
				controls:Enable()
			else
				controls:Disable()
			end
		end)
	end
end

local function enterLaneMode()
	inLane = true
	standCF = player:GetAttribute("StandCF") or CFrame.new()
	targetPos = player:GetAttribute("TargetPos") or (standCF.Position + Vector3.new(0, 0, -36))
	baseYaw = 0
	basePitch = Config.PITCH_START
	fineYaw, finePitch = 0, 0
	lookNow = nil
	setTouchControls(false)
	camera.CameraType = Enum.CameraType.Scriptable
	leftStick.frame.Visible = true
	rightStick.frame.Visible = true
	local s = ui.state
	if s and not s.tutorialDone then
		tutorialStep = 1
		ui.setTutorial(1)
	end
end

local function exitLaneMode()
	inLane = false
	setTouchControls(true)
	camera.CameraType = Enum.CameraType.Custom
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		camera.CameraSubject = hum
	end
	leftStick.frame.Visible = false
	rightStick.frame.Visible = false
	Sticks.reset(leftStick)
	Sticks.reset(rightStick)
	hideDots()
	ui.hideResult()
	ui.setTutorial(nil)
	tutorialStep = nil
	pcCharging = false
	draw = 0
end

local function refreshLane()
	local info = laneInfo()
	if info and not inLane then
		enterLaneMode()
	elseif not info and inLane then
		exitLaneMode()
	end
	if info then
		targetPos = player:GetAttribute("TargetPos") or targetPos
		if info.phase == "aim" and info.arrowsLeft == Config.ARROWS_PER_ROUND then
			ui.hideResult()
		end
	end
	ui.setLane(info)
end
for _, k in { "Lane", "LaneMeters", "ArrowsLeft", "RoundScore", "Wind", "LanePhase", "TargetPos" } do
	player:GetAttributeChangedSignal(k):Connect(refreshLane)
end
refreshLane()

local function canShoot(): boolean
	local info = laneInfo()
	return inLane and info ~= nil and info.phase == "aim" and info.arrowsLeft > 0 and os.clock() >= busyUntil
end

local function aimDirection(): Vector3
	return Ballistics.aimDir(baseYaw + fineYaw, basePitch + finePitch)
end

local function launchPoint(): Vector3
	local flat = Ballistics.aimDir(baseYaw + fineYaw, 0)
	return standCF.Position + Vector3.new(0, 1.3, 0) + flat * 1.6
end

-- 右の丸: 引いた反対方向へ飛ぶ。基準は「左下へ引く = 右上（的の方）」。ずれを微調整に使う
local function updateFineAim()
	local s = rightStick.state
	if s.mag <= 0 then
		return
	end
	local ax, ay = -s.x, -s.y
	local rx, ry = math.sqrt(0.5), math.sqrt(0.5)
	local theta = math.atan2(rx * ay - ry * ax, rx * ax + ry * ay)
	theta = math.clamp(theta, -math.pi / 2, math.pi / 2)
	local t = theta / (math.pi / 2)
	finePitch = t * Config.FINE_MAX
	fineYaw = -t * Config.FINE_MAX
end

local function shoot(power: number)
	local info = laneInfo()
	if not info then
		return
	end
	local origin = launchPoint()
	local dir = aimDirection()
	local vel = dir * Ballistics.speedFor(power)
	local res = Ballistics.simulate(origin, vel, info.wind, rayParams)
	local color, rainbow = myTrail()
	busyUntil = os.clock() + math.max(Config.FIRE_COOLDOWN, res.time + 0.5)
	table.insert(pendingShots, { t0 = os.clock() })
	lastArrowPos = nil
	spawnFlight(origin, vel, info.wind, res.pos, res.time, color, rainbow, function()
		lastArrowPos = res.pos
	end)
	Fire:FireServer(origin, dir, power)
	Ui.playSound(Config.SOUNDS.shoot)
	if tutorialStep and tutorialStep < 3 then
		tutorialStep = 3
		ui.setTutorial(3)
	end
end

rightStick.onStart = function()
	fullDrawBuzzed = false
end
rightStick.onEnd = function(last)
	if canShoot() and last.mag >= Config.MIN_DRAW then
		shoot(last.mag)
	end
	draw = 0
	fineYaw, finePitch = 0, 0
end

-- PC: スペースかマウス（丸の外）を押しっぱなしで引く
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not inLane then
		return
	end
	if input.KeyCode == Enum.KeyCode.Space or input.UserInputType == Enum.UserInputType.MouseButton1 then
		task.defer(function()
			if not rightStick.state.active and not leftStick.state.active and canShoot() then
				pcCharging = true
				pcCharge = 0
			end
		end)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if not pcCharging then
		return
	end
	if input.KeyCode == Enum.KeyCode.Space or input.UserInputType == Enum.UserInputType.MouseButton1 then
		pcCharging = false
		if canShoot() and pcCharge >= Config.MIN_DRAW then
			shoot(pcCharge)
		end
		pcCharge = 0
		draw = 0
	end
end)

local function keyAxis(pos: Enum.KeyCode, neg: Enum.KeyCode, pos2: Enum.KeyCode, neg2: Enum.KeyCode): number
	local v = 0
	if UserInputService:IsKeyDown(pos) or UserInputService:IsKeyDown(pos2) then
		v += 1
	end
	if UserInputService:IsKeyDown(neg) or UserInputService:IsKeyDown(neg2) then
		v -= 1
	end
	return v
end

-- 他の人の矢と、自分の矢の点数
ShotFx.OnClientEvent:Connect(function(shooter: Player, origin: Vector3, vel: Vector3, wind: number, hitPos: Vector3, time: number, score: number, onTarget: boolean, trailColor: Color3?, rainbow: boolean)
	if shooter == player then
		local p = table.remove(pendingShots, 1)
		local t0 = if p then p.t0 else os.clock()
		local wait = math.max(0, t0 + time - os.clock())
		task.delay(wait, function()
			if score == 10 then
				ui.popup(T("bullseye"), true)
				Ui.playSound(Config.SOUNDS.hit)
			elseif score > 0 then
				ui.popup(T("pts", score), false)
				Ui.playSound(Config.SOUNDS.hit)
			elseif onTarget then
				ui.popup(T("rim"), false)
			else
				ui.popup(T("miss"), false)
			end
		end)
	else
		spawnFlight(origin, vel, wind, hitPos, time, trailColor, rainbow, nil)
	end
end)

-- ---- 毎フレーム ----
RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 1 / 20)
	stepArrows()
	if not inLane then
		return
	end

	-- 左の丸（PC は A/D・W/S・矢印キー）: 向きと弓の角度。離すとそのまま保持
	local lx = leftStick.state.x + keyAxis(Enum.KeyCode.D, Enum.KeyCode.A, Enum.KeyCode.Right, Enum.KeyCode.Left)
	local ly = leftStick.state.y + keyAxis(Enum.KeyCode.W, Enum.KeyCode.S, Enum.KeyCode.Up, Enum.KeyCode.Down)
	lx, ly = math.clamp(lx, -1, 1), math.clamp(ly, -1, 1)
	baseYaw = math.clamp(baseYaw + lx * Config.YAW_RATE * dt, -Config.YAW_LIMIT, Config.YAW_LIMIT)
	basePitch = math.clamp(basePitch + ly * Config.PITCH_RATE * dt, Config.PITCH_MIN, Config.PITCH_MAX)
	if tutorialStep == 1 then
		if math.abs(lx) + math.abs(ly) > 0.3 then
			leftUsedTime += dt
			if leftUsedTime > 0.6 then
				tutorialStep = 2
				ui.setTutorial(2)
			end
		end
	end

	if rightStick.state.active and canShoot() then
		draw = rightStick.state.mag
		updateFineAim()
		if draw >= 0.999 and not fullDrawBuzzed then
			fullDrawBuzzed = true
			Ui.playSound(Config.SOUNDS.ui)
		end
	elseif pcCharging then
		pcCharge = math.min(1, pcCharge + dt / Config.PC_CHARGE_TIME)
		draw = pcCharge
		fineYaw, finePitch = 0, 0
	elseif not rightStick.state.active then
		draw = 0
	end

	-- 体の向き
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		hrp.CFrame = CFrame.new(standCF.Position) * CFrame.Angles(0, -(baseYaw + fineYaw), 0)
	end

	-- 軌道の点線（手前 40% だけ）
	local info = laneInfo()
	if draw > 0 and canShoot() and info then
		local o = launchPoint()
		local v = aimDirection() * Ballistics.speedFor(draw)
		local pts = {}
		local h = 1 / 30
		local t = 0
		while t < Config.ARROW_MAX_AGE do
			local p = Ballistics.position(o, v, info.wind, t)
			if p.Y < 0 then
				break
			end
			table.insert(pts, p)
			t += h
		end
		local n = math.max(2, math.floor(#pts * Config.PREVIEW_RATIO))
		for i, d in dots do
			local idx = math.floor((i - 1) / (DOTS - 1) * (n - 1)) + 1
			local p = pts[idx]
			if p then
				d.Position = p
				d.Transparency = 0.15
			else
				d.Transparency = 1
			end
		end
	else
		hideDots()
	end

	-- カメラ: 右うしろから的の方を見る（キャラは左下、的は右上に見える）
	local back = 10
	local camPos = standCF.Position + Vector3.new(5.5, 4.5, back)
	local dist = math.max(standCF.Position.Z - targetPos.Z, 20)
	local lookBase = Vector3.new(standCF.Position.X + math.sin(baseYaw) * dist, targetPos.Y - 1.5, standCF.Position.Z - math.cos(baseYaw) * dist)
	local goal = lookBase
	if #flying > 0 then
		goal = lookBase:Lerp(flying[#flying].head.Position, 0.35)
	elseif lastArrowPos and os.clock() < busyUntil then
		goal = lookBase:Lerp(lastArrowPos, 0.35)
	end
	local cur = lookNow or goal
	cur = cur:Lerp(goal, 1 - math.exp(-dt * 4))
	lookNow = cur
	camera.CFrame = CFrame.lookAt(camPos, cur)
	camera.FieldOfView = 60
end)

-- 初回: 状態をもらう
task.spawn(function()
	while not player:GetAttribute("DataReady") do
		task.wait(0.2)
	end
	sendAction("requestState")
end)

player.CharacterAdded:Connect(function()
	if inLane then
		exitLaneMode()
	end
end)

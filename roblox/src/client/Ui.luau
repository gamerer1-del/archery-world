--!strict
-- 画面の表示（レベル・コイン・レーンの情報・結果・毎日・おつかい・お店）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Text = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Text"))
local T = Text.get

local Ui = {}

local FONT = Enum.Font.FredokaOne
local GOLD = Color3.fromRGB(255, 205, 50)
local DARK = Color3.fromRGB(28, 30, 38)
local WHITE = Color3.fromRGB(255, 255, 255)
local GREEN = Color3.fromRGB(70, 190, 90)
local RED = Color3.fromRGB(230, 70, 70)

local function mk(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	if parent then
		o.Parent = parent
	end
	return o
end

local function round(o: Instance, r: number?)
	mk("UICorner", { CornerRadius = UDim.new(0, r or 12) }, o)
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local base = {
		BackgroundTransparency = 1,
		Font = FONT,
		TextColor3 = WHITE,
		TextScaled = true,
		Text = "",
	}
	for k, v in props do
		base[k] = v
	end
	local l = mk("TextLabel", base, parent)
	mk("UIStroke", { Thickness = 2, Color = Color3.fromRGB(0, 0, 0), Transparency = 0.4 }, l)
	return l
end

local function button(parent: Instance, text: string, color: Color3, props: { [string]: any }?): TextButton
	local base = {
		BackgroundColor3 = color,
		Font = FONT,
		TextColor3 = WHITE,
		TextScaled = true,
		Text = text,
		AutoButtonColor = true,
	}
	for k, v in props or {} do
		base[k] = v
	end
	local b = mk("TextButton", base, parent)
	round(b, 10)
	mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, b)
	return b
end

local function playSound(id: string)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = 0.6
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function()
		s:Destroy()
	end)
	task.delay(4, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end
Ui.playSound = playSound

-- サーバーから来た引数で "@key" は文字に置き換える
function Ui.format(key: string, args: { any }?): string
	local a = {}
	for i, v in args or {} do
		if type(v) == "string" and string.sub(v, 1, 1) == "@" then
			a[i] = T(string.sub(v, 2))
		else
			a[i] = v
		end
	end
	return T(key, table.unpack(a))
end

export type UiApi = {
	gui: ScreenGui,
	setState: (s: any) -> (),
	setLane: (info: any?) -> (),
	popup: (text: string, gold: boolean) -> (),
	toast: (text: string) -> (),
	showResult: (r: any) -> (),
	hideResult: () -> (),
	setTutorial: (step: number?) -> (),
	celebrate: (text: string) -> (),
	openPanel: (name: string?) -> (),
	state: any,
}

function Ui.new(gui: ScreenGui, onAction: (string, any?) -> ()): UiApi
	local api = {} :: any
	api.gui = gui
	api.state = nil

	-- ---- 左上: レベル・コイン ----
	local top = mk("Frame", { Name = "Top", BackgroundColor3 = DARK, BackgroundTransparency = 0.35, Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(300, 112) }, gui)
	round(top)
	local lvLabel = label(top, { Position = UDim2.fromOffset(10, 6), Size = UDim2.fromOffset(90, 30), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GOLD })
	local coinLabel = label(top, { Position = UDim2.fromOffset(110, 6), Size = UDim2.fromOffset(180, 30), TextXAlignment = Enum.TextXAlignment.Right })
	local barBg = mk("Frame", { BackgroundColor3 = Color3.fromRGB(60, 62, 75), Position = UDim2.fromOffset(10, 42), Size = UDim2.fromOffset(280, 14) }, top)
	round(barBg, 7)
	local bar = mk("Frame", { BackgroundColor3 = GREEN, Size = UDim2.fromScale(0, 1) }, barBg)
	round(bar, 7)
	local nextLabel = label(top, { Position = UDim2.fromOffset(10, 62), Size = UDim2.fromOffset(280, 20), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(220, 220, 230) })
	local playLabel = label(top, { Position = UDim2.fromOffset(10, 86), Size = UDim2.fromOffset(200, 18), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(180, 230, 255) })
	label(top, { Position = UDim2.fromOffset(220, 88), Size = UDim2.fromOffset(70, 14), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(150, 150, 160), Text = Config.VERSION })

	-- ---- 左のボタン（毎日・おつかい・お店） ----
	local side = mk("Frame", { Name = "Side", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 134), Size = UDim2.fromOffset(110, 170) }, gui)
	mk("UIListLayout", { Padding = UDim.new(0, 8) }, side)
	local dailyBtn = button(side, T("daily"), Color3.fromRGB(240, 150, 40), { Size = UDim2.fromOffset(110, 46) })
	local questBtn = button(side, T("quests"), Color3.fromRGB(80, 150, 230), { Size = UDim2.fromOffset(110, 46) })
	local shopBtn = button(side, T("shop"), Color3.fromRGB(150, 90, 200), { Size = UDim2.fromOffset(110, 46) })
	local function dot(parent: Instance): Frame
		local d = mk("Frame", { BackgroundColor3 = RED, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -2, 0, 2), Size = UDim2.fromOffset(16, 16), Visible = false, ZIndex = 3 }, parent)
		round(d, 8)
		return d
	end
	local dailyDot = dot(dailyBtn)
	local questDot = dot(questBtn)

	-- ---- レーンの情報（上の真ん中） ----
	local laneHud = mk("Frame", { Name = "LaneHud", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(420, 64), BackgroundColor3 = DARK, BackgroundTransparency = 0.35, Visible = false }, gui)
	round(laneHud)
	local distLabel = label(laneHud, { Position = UDim2.fromOffset(10, 6), Size = UDim2.fromOffset(70, 30), TextColor3 = GOLD })
	local arrowsLabel = label(laneHud, { Position = UDim2.fromOffset(90, 6), Size = UDim2.fromOffset(140, 30) })
	local totalLabel = label(laneHud, { Position = UDim2.fromOffset(240, 6), Size = UDim2.fromOffset(170, 30) })
	local windLabel = label(laneHud, { Position = UDim2.fromOffset(10, 38), Size = UDim2.fromOffset(400, 20), TextColor3 = Color3.fromRGB(180, 230, 255) })

	local leaveBtn = button(gui, T("leave_lane"), Color3.fromRGB(90, 90, 105), { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 60), Size = UDim2.fromOffset(140, 40), Visible = false })
	leaveBtn.Activated:Connect(function()
		onAction("leave")
	end)

	-- 距離の切り替え
	local distRow = mk("Frame", { Name = "DistRow", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 84), Size = UDim2.fromOffset(4 * 92, 40), BackgroundTransparency = 1, Visible = false }, gui)
	mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center }, distRow)
	local distBtns: { [number]: TextButton } = {}
	for _, d in Config.DISTANCES do
		local b = button(distRow, T("distance", d.meters), Color3.fromRGB(70, 75, 90), { Size = UDim2.fromOffset(84, 40) })
		b.Activated:Connect(function()
			onAction("distance", d.meters)
		end)
		distBtns[d.meters] = b
	end

	-- ---- 真ん中の大きな文字 ----
	local popupLabel = label(gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.38), Size = UDim2.fromOffset(520, 70), Visible = false, ZIndex = 5 })
	local popupToken = 0

	-- ---- お知らせ（右） ----
	local toasts = mk("Frame", { Name = "Toasts", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 110), Size = UDim2.fromOffset(340, 300), BackgroundTransparency = 1 }, gui)
	mk("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Right }, toasts)

	-- ---- チュートリアル ----
	local tut = label(gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 132), Size = UDim2.fromOffset(620, 40), Visible = false, TextColor3 = GOLD, ZIndex = 4 })
	local tutPc = label(gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 174), Size = UDim2.fromOffset(620, 22), Visible = false, TextColor3 = Color3.fromRGB(220, 220, 230), ZIndex = 4, Text = T("tut_pc") })

	-- ---- パネル（共通の枠） ----
	local panels: { [string]: Frame } = {}
	local function panel(name: string, title: string, h: number): (Frame, Frame)
		local f = mk("Frame", { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(520, h), BackgroundColor3 = DARK, BackgroundTransparency = 0.05, Visible = false, ZIndex = 10 }, gui)
		round(f, 16)
		mk("UISizeConstraint", { MaxSize = Vector2.new(9999, 9999) }, f)
		label(f, { Position = UDim2.fromOffset(20, 10), Size = UDim2.new(1, -140, 0, 40), Text = title, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GOLD, ZIndex = 11 })
		local closeBtn = button(f, T("close"), Color3.fromRGB(90, 90, 105), { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 12), Size = UDim2.fromOffset(100, 36), ZIndex = 11 })
		closeBtn.Activated:Connect(function()
			f.Visible = false
		end)
		local body = mk("ScrollingFrame", { Position = UDim2.fromOffset(16, 60), Size = UDim2.new(1, -32, 1, -76), BackgroundTransparency = 1, ScrollBarThickness = 6, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 11 }, f)
		mk("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, body)
		panels[name] = f
		return f, body
	end

	local function openPanel(name: string?)
		for n, f in panels do
			f.Visible = n == name
		end
		playSound(Config.SOUNDS.ui)
	end
	api.openPanel = openPanel
	dailyBtn.Activated:Connect(function()
		openPanel("daily")
	end)
	questBtn.Activated:Connect(function()
		openPanel("quests")
	end)
	shopBtn.Activated:Connect(function()
		openPanel("shop")
	end)

	local _, dailyBody = panel("daily", T("daily_title"), 330)
	local _, questBody = panel("quests", T("quests_title"), 300)
	local _, shopBody = panel("shop", T("shop_title"), 420)

	local function row(parent: Instance, h: number, order: number): Frame
		local r = mk("Frame", { Size = UDim2.new(1, -8, 0, h), BackgroundColor3 = Color3.fromRGB(48, 50, 62), LayoutOrder = order, ZIndex = 12 }, parent)
		round(r, 10)
		return r
	end

	-- ---- 毎日のごほうび ----
	local function renderDaily(s: any)
		dailyBody:ClearAllChildren()
		mk("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, dailyBody)
		local days = mk("Frame", { Size = UDim2.new(1, -8, 0, 110), BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 12 }, dailyBody)
		mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }, days)
		for i, amount in Config.DAILY_REWARDS do
			local got = (i < s.daily.index) or (i == s.daily.index and not s.daily.canClaim)
			local isNext = i == s.daily.index and s.daily.canClaim
			local c = mk("Frame", { Size = UDim2.fromOffset(62, 104), BackgroundColor3 = if isNext then Color3.fromRGB(240, 150, 40) elseif got then Color3.fromRGB(60, 120, 70) else Color3.fromRGB(60, 62, 75), ZIndex = 12 }, days)
			round(c, 10)
			label(c, { Position = UDim2.fromOffset(4, 6), Size = UDim2.new(1, -8, 0, 22), Text = T("daily_day", i), ZIndex = 13 })
			label(c, { Position = UDim2.fromOffset(4, 36), Size = UDim2.new(1, -8, 0, 30), Text = tostring(amount), TextColor3 = GOLD, ZIndex = 13 })
			label(c, { Position = UDim2.fromOffset(4, 72), Size = UDim2.new(1, -8, 0, 22), Text = if i == 7 then "+ " .. T("trail_sun") elseif got then "OK" else "", ZIndex = 13 })
		end
		local btn = button(dailyBody, if s.daily.canClaim then T("daily_claim") else T("daily_done"), if s.daily.canClaim then GREEN else Color3.fromRGB(90, 90, 105), { Size = UDim2.new(1, -8, 0, 48), LayoutOrder = 2, ZIndex = 12 })
		btn.Activated:Connect(function()
			if s.daily.canClaim then
				onAction("claimDaily")
			end
		end)
		label(dailyBody, { Size = UDim2.new(1, -8, 0, 22), LayoutOrder = 3, Text = T("daily_note"), TextColor3 = Color3.fromRGB(190, 190, 200), ZIndex = 12 })
	end

	-- ---- 今日のおつかい ----
	local function renderQuests(s: any)
		questBody:ClearAllChildren()
		mk("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, questBody)
		for i, q in s.quests do
			local r = row(questBody, 62, i)
			label(r, { Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -110, 0, 26), Text = T("quest_" .. q.id, q.goal), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 13 })
			local bg = mk("Frame", { Position = UDim2.fromOffset(12, 40), Size = UDim2.new(1, -110, 0, 12), BackgroundColor3 = Color3.fromRGB(70, 72, 85), ZIndex = 13 }, r)
			round(bg, 6)
			local fill = mk("Frame", { Size = UDim2.fromScale(math.clamp(q.progress / q.goal, 0, 1), 1), BackgroundColor3 = if q.done then GREEN else GOLD, ZIndex = 14 }, bg)
			round(fill, 6)
			label(r, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8), Size = UDim2.fromOffset(86, 44), Text = if q.done then "OK" else (q.progress .. "/" .. q.goal .. "\n+" .. q.reward), TextColor3 = if q.done then GREEN else GOLD, ZIndex = 13 })
		end
	end

	-- ---- お店 ----
	local function renderShop(s: any)
		shopBody:ClearAllChildren()
		mk("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, shopBody)
		local order = 0
		local function nextOrder()
			order += 1
			return order
		end
		for _, b in Config.BOWS do
			local r = row(shopBody, 56, nextOrder())
			local sw = mk("Frame", { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(36, 36), BackgroundColor3 = b.color, ZIndex = 13 }, r)
			round(sw, 18)
			label(r, { Position = UDim2.fromOffset(56, 8), Size = UDim2.new(1, -220, 0, 40), Text = T("bow_" .. b.id), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 13 })
			local owned = s.bows[b.id] == true
			local text, color, act, val = "", Color3.fromRGB(90, 90, 105), nil :: string?, nil :: any
			if owned and s.equipped == b.id then
				text = T("equipped")
			elseif owned then
				text, color, act, val = T("equip"), GREEN, "equipBow", b.id
			elseif b.pass then
				local info = (Config.PASSES :: any)[b.pass]
				text, color, act, val = (if info.id == 0 then T("soon") else T("pass_btn", info.price)), Color3.fromRGB(40, 160, 90), "buyPass", b.pass
			elseif b.locked then
				text = T("from_boss")
			elseif s.level < b.level then
				text = T("need_lv", b.level)
			else
				text, color, act, val = T("buy", b.price), Color3.fromRGB(200, 140, 30), "buyBow", b.id
			end
			local btn = button(r, text, color, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(150, 40), ZIndex = 13 })
			btn.Activated:Connect(function()
				if act then
					onAction(act, val)
				end
			end)
		end
		label(shopBody, { Size = UDim2.new(1, -8, 0, 30), LayoutOrder = nextOrder(), Text = T("trails_title"), TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12 })
		local trailRow = mk("Frame", { Size = UDim2.new(1, -8, 0, 44), BackgroundTransparency = 1, LayoutOrder = nextOrder(), ZIndex = 12 }, shopBody)
		mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) }, trailRow)
		for _, t in { "", "sun", "rainbow" } do
			local has = t == "" or s.trails[t] == true
			local name = if t == "" then T("trail_none") else T("trail_" .. t)
			local b = button(trailRow, name, if s.trail == t then GREEN elseif has then Color3.fromRGB(70, 75, 90) else Color3.fromRGB(50, 50, 58), { Size = UDim2.fromOffset(140, 44), ZIndex = 13 })
			if not has then
				b.TextTransparency = 0.5
			end
			b.Activated:Connect(function()
				if has then
					onAction("equipTrail", t)
				end
			end)
		end
		label(shopBody, { Size = UDim2.new(1, -8, 0, 30), LayoutOrder = nextOrder(), Text = T("passes_title"), TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12 })
		local items = {
			{ key = "coins2x", kind = "buyPass", name = T("pass_coins2x"), price = Config.PASSES.coins2x.price, id = Config.PASSES.coins2x.id, owned = s.passes.coins2x },
			{ key = "trails", kind = "buyPass", name = T("pass_trails"), price = Config.PASSES.trails.price, id = Config.PASSES.trails.id, owned = s.passes.trails },
			{ key = "coins_s", kind = "buyProduct", name = T("product_coins_s", Config.PRODUCTS.coins_s.coins), price = Config.PRODUCTS.coins_s.price, id = Config.PRODUCTS.coins_s.id, owned = false },
			{ key = "coins_m", kind = "buyProduct", name = T("product_coins_m", Config.PRODUCTS.coins_m.coins), price = Config.PRODUCTS.coins_m.price, id = Config.PRODUCTS.coins_m.id, owned = false },
		}
		for _, it in items do
			local r = row(shopBody, 52, nextOrder())
			label(r, { Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -190, 0, 36), Text = it.name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 13 })
			local text = if it.owned then "OK" elseif it.id == 0 then T("soon") else T("pass_btn", it.price)
			local btn = button(r, text, if it.owned then Color3.fromRGB(90, 90, 105) else Color3.fromRGB(40, 160, 90), { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(150, 38), ZIndex = 13 })
			btn.Activated:Connect(function()
				if not it.owned then
					onAction(it.kind, it.key)
				end
			end)
		end
	end

	-- ---- 結果 ----
	local result = mk("Frame", { Name = "Result", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(440, 300), BackgroundColor3 = DARK, BackgroundTransparency = 0.08, Visible = false, ZIndex = 8 }, gui)
	round(result, 16)
	local resTitle = label(result, { Position = UDim2.fromOffset(20, 12), Size = UDim2.new(1, -40, 0, 34), TextColor3 = GOLD, ZIndex = 9 })
	local resScore = label(result, { Position = UDim2.fromOffset(20, 52), Size = UDim2.new(1, -40, 0, 56), ZIndex = 9 })
	local resHits = label(result, { Position = UDim2.fromOffset(20, 110), Size = UDim2.new(1, -40, 0, 22), TextColor3 = Color3.fromRGB(200, 200, 210), ZIndex = 9 })
	local resGain = label(result, { Position = UDim2.fromOffset(20, 138), Size = UDim2.new(1, -40, 0, 28), TextColor3 = GOLD, ZIndex = 9 })
	local resExtra = label(result, { Position = UDim2.fromOffset(20, 170), Size = UDim2.new(1, -40, 0, 50), TextColor3 = Color3.fromRGB(140, 230, 140), ZIndex = 9 })
	local againBtn = button(result, T("again"), GREEN, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(200, 50), ZIndex = 9 })
	againBtn.Activated:Connect(function()
		onAction("again")
	end)

	-- ---- 更新 ----
	local laneInfo: any = nil

	local function refreshDistButtons()
		local s = api.state
		local show = laneInfo ~= nil and (laneInfo.phase == "result" or (laneInfo.phase == "aim" and laneInfo.arrowsLeft == Config.ARROWS_PER_ROUND))
		distRow.Visible = show
		if not show then
			return
		end
		for _, d in Config.DISTANCES do
			local b = distBtns[d.meters]
			local unlocked = s ~= nil and s.level >= d.level
			b.Text = if unlocked then T("distance", d.meters) else T("locked_lv", d.level)
			b.BackgroundColor3 = if laneInfo.meters == d.meters then GOLD elseif unlocked then Color3.fromRGB(70, 75, 90) else Color3.fromRGB(45, 45, 52)
			b.TextColor3 = if laneInfo.meters == d.meters then DARK else WHITE
		end
	end

	function api.setState(s: any)
		api.state = s
		lvLabel.Text = T("level", s.level)
		coinLabel.Text = T("coins", s.coins)
		bar.Size = UDim2.fromScale(math.clamp(s.xp / math.max(s.xpNext, 1), 0, 1), 1)
		-- 次の目標（距離か弓）
		local nextText = ""
		local bestLv = math.huge
		for _, d in Config.DISTANCES do
			if d.level > s.level and d.level < bestLv then
				bestLv = d.level
				nextText = T("next_unlock_dist", d.level, d.meters)
			end
		end
		for _, b in Config.BOWS do
			if b.price > 0 and b.level > s.level and b.level < bestLv then
				bestLv = b.level
				nextText = T("next_unlock_bow", b.level, T("bow_" .. b.id))
			end
		end
		nextLabel.Text = nextText
		dailyDot.Visible = s.daily.canClaim
		local anyOpen = false
		for _, q in s.quests do
			if not q.done then
				anyOpen = true
			end
		end
		questDot.Visible = anyOpen
		renderDaily(s)
		renderQuests(s)
		renderShop(s)
		refreshDistButtons()
	end

	-- 遊んだ時間の残りは毎秒数える
	task.spawn(function()
		while gui.Parent do
			local s = api.state
			if s and s.playtimeNext then
				s.playtimeNext = math.max(0, s.playtimeNext - 1)
				local sec = math.floor(s.playtimeNext)
				playLabel.Text = T("playtime_next", sec // 60, sec % 60)
			else
				playLabel.Text = ""
			end
			task.wait(1)
		end
	end)

	function api.setLane(info: any?)
		laneInfo = info
		local inLane = info ~= nil
		laneHud.Visible = inLane
		leaveBtn.Visible = inLane
		if info then
			distLabel.Text = T("distance", info.meters)
			local dots = ""
			for i = 1, Config.ARROWS_PER_ROUND do
				dots ..= if i <= info.arrowsLeft then "●" else "○"
			end
			arrowsLabel.Text = dots
			totalLabel.Text = T("total", info.score)
			local w = info.wind / Config.STUDS_PER_METER
			if math.abs(w) < 0.05 then
				windLabel.Text = T("wind_none")
			else
				windLabel.Text = T("wind", if w > 0 then "→" else "←", math.abs(w))
			end
		end
		refreshDistButtons()
	end

	function api.popup(text: string, gold: boolean)
		popupToken += 1
		local my = popupToken
		popupLabel.Text = text
		popupLabel.TextColor3 = if gold then GOLD else WHITE
		popupLabel.Visible = true
		popupLabel.Size = UDim2.fromOffset(380, 50)
		TweenService:Create(popupLabel, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(520, 70) }):Play()
		task.delay(1.1, function()
			if popupToken == my then
				popupLabel.Visible = false
			end
		end)
	end

	function api.toast(text: string)
		local f = mk("Frame", { Size = UDim2.fromOffset(330, 40), BackgroundColor3 = DARK, BackgroundTransparency = 0.2 }, toasts)
		round(f, 10)
		label(f, { Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -20, 1, -8), Text = text, TextColor3 = GOLD })
		task.delay(3.5, function()
			f:Destroy()
		end)
	end

	function api.showResult(r: any)
		resTitle.Text = T("result_title") .. "  " .. T("distance", r.meters)
		resScore.Text = T("result_score", r.score, r.max)
		local hits = {}
		for _, h in r.hits do
			table.insert(hits, tostring(h))
		end
		resHits.Text = table.concat(hits, " + ")
		resGain.Text = T("result_coins", r.coins) .. "   " .. T("result_xp", r.xp)
		local extra = {}
		if r.newBest then
			table.insert(extra, T("new_best"))
		end
		if r.friend then
			table.insert(extra, T("friend_bonus"))
		end
		for _, lv in r.levelUps do
			table.insert(extra, T("level_up", lv))
		end
		for _, m in r.unlockedDists do
			table.insert(extra, T("unlocked_dist", m))
		end
		for _, id in r.unlockedBows do
			table.insert(extra, T("unlocked_bow", T("bow_" .. id)))
		end
		resExtra.Text = table.concat(extra, "\n")
		result.Visible = true
		if r.newBest or #r.levelUps > 0 then
			api.celebrate(if #r.levelUps > 0 then T("level_up", r.levelUps[#r.levelUps]) else T("new_best"))
		end
	end

	function api.hideResult()
		result.Visible = false
	end

	function api.setTutorial(step: number?)
		if not step then
			tut.Visible = false
			tutPc.Visible = false
			return
		end
		tut.Text = T("tut" .. step)
		tut.Visible = true
		tutPc.Visible = step <= 2
	end

	-- 紙吹雪と大きな文字
	function api.celebrate(text: string)
		api.popup(text, true)
		local size = gui.AbsoluteSize
		local colors = { GOLD, RED, Color3.fromRGB(80, 170, 255), GREEN, Color3.fromRGB(255, 120, 200) }
		for _ = 1, 60 do
			local x = math.random() * size.X
			local c = mk("Frame", { Size = UDim2.fromOffset(math.random(8, 14), math.random(10, 18)), Position = UDim2.fromOffset(x, -20), BackgroundColor3 = colors[math.random(1, #colors)], Rotation = math.random(0, 360), ZIndex = 20 }, gui)
			local dur = 1.6 + math.random() * 1.2
			TweenService:Create(c, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromOffset(x + math.random(-120, 120), size.Y + 30), Rotation = c.Rotation + math.random(-360, 360) }):Play()
			task.delay(dur, function()
				c:Destroy()
			end)
		end
		playSound(Config.SOUNDS.hit)
	end

	return api :: UiApi
end

return Ui

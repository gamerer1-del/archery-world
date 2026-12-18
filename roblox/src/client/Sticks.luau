--!strict
-- 2つの丸（バーチャルスティック）。左右同時タッチ対応。マウスでも動く。
-- 値は x: 右が+、y: 上が+、mag: 0〜1（不感帯を除いた後）
local UserInputService = game:GetService("UserInputService")

local DEADZONE = 0.1

export type State = { active: boolean, x: number, y: number, mag: number }
export type Stick = {
	frame: Frame,
	knob: Frame,
	state: State,
	input: InputObject?,
	onStart: (() -> ())?,
	onEnd: ((last: State) -> ())?,
	enabled: boolean,
}

local Sticks = {}

local function make(parent: Instance, side: string, color: Color3): Stick
	local frame = Instance.new("Frame")
	frame.Name = "Stick_" .. side
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(150, 150)
	frame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	frame.BackgroundTransparency = 0.75
	frame.Active = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 3
	stroke.Transparency = 0.2
	stroke.Parent = frame
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.fromScale(0.5, 0.5)
	knob.Size = UDim2.fromScale(0.42, 0.42)
	knob.BackgroundColor3 = color
	knob.BackgroundTransparency = 0.15
	local kc = Instance.new("UICorner")
	kc.CornerRadius = UDim.new(1, 0)
	kc.Parent = knob
	knob.Parent = frame
	frame.Parent = parent
	return {
		frame = frame,
		knob = knob,
		state = { active = false, x = 0, y = 0, mag = 0 },
		input = nil,
		onStart = nil,
		onEnd = nil,
		enabled = true,
	}
end

-- 画面の大きさに合わせて下の角に置く
local function layout(left: Stick, right: Stick, gui: ScreenGui)
	local size = gui.AbsoluteSize
	local short = math.min(size.X, size.Y)
	local d = math.clamp(short * 0.34, 120, 220)
	local margin = d / 2 + 24
	left.frame.Size = UDim2.fromOffset(d, d)
	right.frame.Size = UDim2.fromOffset(d, d)
	left.frame.Position = UDim2.new(0, margin, 1, -margin)
	right.frame.Position = UDim2.new(1, -margin, 1, -margin - 10)
end

local function center(s: Stick): (Vector2, number)
	local p = s.frame.AbsolutePosition
	local sz = s.frame.AbsoluteSize
	return p + sz / 2, sz.X / 2
end

local function update(s: Stick, pos: Vector2)
	local c, r = center(s)
	local dx, dy = pos.X - c.X, pos.Y - c.Y
	local len = math.sqrt(dx * dx + dy * dy)
	local clamped = math.min(len / r, 1)
	local nx = if len > 0 then dx / len * clamped else 0
	local ny = if len > 0 then dy / len * clamped else 0
	s.knob.Position = UDim2.fromScale(0.5 + nx / 2, 0.5 + ny / 2)
	local mag = if clamped < DEADZONE then 0 else (clamped - DEADZONE) / (1 - DEADZONE)
	local km = if clamped > 0 then mag / clamped else 0
	s.state.x = nx * km
	s.state.y = -ny * km
	s.state.mag = mag
end

local function reset(s: Stick)
	s.state.active = false
	s.state.x, s.state.y, s.state.mag = 0, 0, 0
	s.input = nil
	s.knob.Position = UDim2.fromScale(0.5, 0.5)
end

function Sticks.new(gui: ScreenGui): (Stick, Stick, () -> ())
	local left = make(gui, "left", Color3.fromRGB(120, 200, 255))
	local right = make(gui, "right", Color3.fromRGB(255, 200, 70))
	local sticks = { left, right }
	layout(left, right, gui)
	local conns = {}
	table.insert(conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		layout(left, right, gui)
	end))

	local function inPos(input: InputObject): Vector2
		return Vector2.new(input.Position.X, input.Position.Y)
	end

	table.insert(conns, UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local t = input.UserInputType
		if t ~= Enum.UserInputType.Touch and t ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local pos = inPos(input)
		for _, s in sticks do
			if s.enabled and s.frame.Visible and not s.input then
				local c, r = center(s)
				if (pos - c).Magnitude <= r * 1.35 then
					s.input = input
					s.state.active = true
					update(s, pos)
					if s.onStart then
						s.onStart()
					end
					break
				end
			end
		end
	end))

	table.insert(conns, UserInputService.InputChanged:Connect(function(input)
		for _, s in sticks do
			if s.input then
				local match = s.input == input
					or (s.input.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)
				if match then
					update(s, inPos(input))
				end
			end
		end
	end))

	table.insert(conns, UserInputService.InputEnded:Connect(function(input)
		for _, s in sticks do
			if s.input == input then
				local last = { active = false, x = s.state.x, y = s.state.y, mag = s.state.mag }
				reset(s)
				if s.onEnd then
					s.onEnd(last)
				end
			end
		end
	end))

	local function destroy()
		for _, c in conns do
			c:Disconnect()
		end
		left.frame:Destroy()
		right.frame:Destroy()
	end
	return left, right, destroy
end

function Sticks.reset(s: Stick)
	reset(s)
end

return Sticks

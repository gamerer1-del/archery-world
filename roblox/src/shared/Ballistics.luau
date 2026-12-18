--!strict
-- 矢の飛び方。サーバー（当たり判定）とスマホ（見た目）で同じ計算を使う。
local Config = require(script.Parent.Config)

local Ballistics = {}

-- 練習場のレーンは全部 -Z 向き。横風は +X（右）が正。
function Ballistics.accel(wind: number): Vector3
	return Vector3.new(wind, -Config.GRAVITY, 0)
end

function Ballistics.position(origin: Vector3, vel: Vector3, wind: number, t: number): Vector3
	return origin + vel * t + Ballistics.accel(wind) * (0.5 * t * t)
end

function Ballistics.velocity(vel: Vector3, wind: number, t: number): Vector3
	return vel + Ballistics.accel(wind) * t
end

function Ballistics.speedFor(draw: number): number
	return Config.SPEED_MIN + (Config.SPEED_MAX - Config.SPEED_MIN) * draw
end

-- yaw: 右が正、pitch: 上が正。0,0 で -Z（的の方向）
function Ballistics.aimDir(yaw: number, pitch: number): Vector3
	return Vector3.new(math.cos(pitch) * math.sin(yaw), math.sin(pitch), -math.cos(pitch) * math.cos(yaw))
end

export type Result = {
	hit: RaycastResult?,
	pos: Vector3,
	time: number,
}

-- 飛んでいく途中を少しずつ光線で調べ、最初に当たった物を返す
function Ballistics.simulate(origin: Vector3, vel: Vector3, wind: number, params: RaycastParams): Result
	local h = 1 / 60
	local t = 0
	local prev = origin
	while t < Config.ARROW_MAX_AGE do
		local nt = t + h
		local p = Ballistics.position(origin, vel, wind, nt)
		local seg = p - prev
		local res = workspace:Raycast(prev, seg, params)
		if res then
			local frac = (res.Position - prev).Magnitude / math.max(seg.Magnitude, 1e-6)
			return { hit = res, pos = res.Position, time = t + h * frac }
		end
		prev = p
		t = nt
		if p.Y < -50 then
			break
		end
	end
	return { hit = nil, pos = prev, time = t }
end

-- 的の面に当たった点から点数を出す（真ん中10点）
function Ballistics.scoreFor(face: BasePart, hitPos: Vector3): number
	local normal = face.CFrame.RightVector -- 円柱の軸
	local rel = hitPos - face.Position
	local flat = rel - normal * rel:Dot(normal)
	local r = flat.Magnitude
	local ringW = Config.TARGET_RADIUS / #Config.RING_SCORES
	local ring = math.floor(r / ringW) + 1
	return Config.RING_SCORES[ring] or 0
end

return Ballistics

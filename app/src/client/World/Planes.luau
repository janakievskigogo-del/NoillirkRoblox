--!strict
-- Horizontal pixel airliners cruising through the cloud bands. A new plane only spawns while the
-- camera is between SPAWN_MIN and SPAWN_MAX metres (never over the forest or in deep space), at most
-- MAX_ACTIVE at once with a random cooldown. Planes are anchored to track pixels, so they scroll with
-- the clouds during a climb. Driven by the World's single RenderStepped loop: no connections.

local Art = require(script.Parent.Art)

export type Update = (dt: number, altitude: number, pixels: number, center: number, reduced: boolean) -> ()

local Planes = {}

local SPAWN_MIN, SPAWN_MAX = 600, 4500
local MAX_ACTIVE = 2

-- Facing right (+x is the nose). { x, y, w, h, colour }.
local SPRITE: { { any } } = {
	{ -42, -2, 12, 3, "#D9E2EC" }, -- tailplane
	{ -40, -18, 8, 13, "#D7322E" }, -- tail fin
	{ -36, -22, 5, 4, "#D7322E" },
	{ -40, -5, 78, 10, "#FFFFFF" }, -- fuselage
	{ -38, 3, 74, 2, "#C9D4E0" }, -- belly shade
	{ 38, -3, 5, 6, "#FFFFFF" }, -- nose
	{ 33, -4, 6, 3, "#1F2A3C" }, -- cockpit
	{ -8, 2, 24, 4, "#B8C4D2" }, -- wing
	{ 2, 6, 10, 4, "#59657A" }, -- engine
	{ 10, 6, 2, 4, "#D7322E" }, -- engine accent
}
local WINDOWS = 8
local TRAIL = 8

type Part = { frame: Frame, left: UDim2, right: UDim2 }
type Plane = {
	root: Frame,
	parts: { Part },
	zoom: UIScale,
	active: boolean,
	dir: number,
	x: number,
	track: number,
	speed: number,
}

local function draw(root: Frame): { Part }
	local parts: { Part } = {}
	local function box(x: number, y: number, w: number, h: number, color: Color3, alpha: number?)
		local part = Art.box(root, x, y, w, h, color)
		part.BackgroundTransparency = alpha or 0
		table.insert(parts, { frame = part, left = UDim2.fromOffset(-(x + w), y), right = part.Position })
	end
	for j = 1, TRAIL do
		box(-42 - j * 16, -2, 16, 3, Color3.new(1, 1, 1), 0.25 + j * 0.09)
	end
	for _, r in SPRITE do
		box(r[1], r[2], r[3], r[4], Color3.fromHex(r[5]))
	end
	for k = 0, WINDOWS - 1 do
		box(-26 + k * 7, -2, 3, 2, Color3.fromHex("#2B3A52"))
	end
	return parts
end

function Planes.create(parent: Frame): Update
	local rng = Random.new(5150)
	local planes: { Plane } = {}
	for i = 1, MAX_ACTIVE do
		local root = Art.box(parent, 0, 0, 1, 1, Color3.new())
		root.BackgroundTransparency = 1
		root.Visible = false
		local zoom = Instance.new("UIScale")
		zoom.Parent = root
		planes[i] = {
			root = root,
			parts = draw(root),
			zoom = zoom,
			active = false,
			dir = 1,
			x = 0,
			track = 0,
			speed = 0,
		}
	end
	local cooldown = rng:NextNumber(2, 5)
	return function(dt: number, altitude: number, pixels: number, center: number, reduced: boolean)
		local size = parent.AbsoluteSize
		if reduced or size.Y <= 0 then
			for _, plane in planes do
				plane.active, plane.root.Visible = false, false
			end
			return
		end
		cooldown -= dt
		if cooldown <= 0 and altitude >= SPAWN_MIN and altitude <= SPAWN_MAX then
			for _, plane in planes do
				if not plane.active then
					plane.active = true
					plane.dir = if rng:NextNumber() < 0.5 then 1 else -1
					plane.x = if plane.dir > 0 then -0.15 else 1.15
					-- Clear of the mascot line: a band above or below it.
					local lane = rng:NextNumber(0.16, 0.38)
						* size.Y
						* (if rng:NextNumber() < 0.6 then 1 else -1)
					plane.track = pixels + lane
					plane.speed = rng:NextNumber(0.05, 0.08)
					for _, part in plane.parts do
						part.frame.Position = if plane.dir > 0 then part.right else part.left
					end
					plane.zoom.Scale = rng:NextNumber(0.9, 1.3)
					break
				end
			end
			cooldown = rng:NextNumber(6, 14)
		end
		for _, plane in planes do
			if plane.active then
				plane.x += plane.dir * plane.speed * dt
				local y = center + pixels - plane.track
				plane.active = plane.x > -0.2 and plane.x < 1.2 and y > -200 and y < size.Y + 200
				plane.root.Visible = plane.active
				-- The layer sits inside the camera frame, which is already offset by `center`.
				plane.root.Position = UDim2.new(plane.x, 0, 0, y - center)
			else
				plane.root.Visible = false
			end
		end
	end
end

return Planes

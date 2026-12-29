--!strict
-- White pixel airliners with red tail fins and thin fading contrails, cruising high over the sunset
-- mountains. A new plane only spawns between SPAWN_MIN and SPAWN_MAX metres, with the camera past the cloud
-- deck (at or above Bands.CLEAR_TO, so never over the village, the foothills or deep space), at most
-- MAX_ACTIVE at once with a random cooldown. Each crosses the full width in a high lane (LANE, a fraction of
-- the screen height from the top): well above the mascot and its balloons, so it only passes over the
-- centre columns up there, and always below Roblox's topbar buttons (GuiService:GetGuiInset()). It sinks a
-- little as the climb goes on (DRIFT, a slow parallax). The layer is Scenery's Airliners frame: in front of
-- the cloud sea, behind the foreground cliffs and every HUD element. Driven by the World's single
-- RenderStepped loop: no connections.

local GuiService = game:GetService("GuiService")

local Art = require(script.Parent.Art)
local Sounds = require(script.Parent.Parent.Sounds)
local Bands = require(script.Parent.Bands)

export type Update = (dt: number, altitude: number, pixels: number, center: number, reduced: boolean) -> ()

local Planes = {}

local SPAWN_MIN, SPAWN_MAX = 1400, 5500
-- Camera pixels where the mountains are open ahead (the climb rests here at the earliest, past the deck).
local MOUNTAIN_PIXELS = Bands.altitudeToPixels(Bands.CLEAR_TO)
-- The plane's centre line: a fraction of the screen height from the top.
local LANE = { 0.1, 0.21 }
-- Screen px the lane sinks per track pixel climbed since the plane spawned, up to DRIFT_MAX of the height
-- either way.
local DRIFT, DRIFT_MAX = 0.08, 0.03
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
-- The drawing's reach (px at zoom 1): the nose ahead of the centre, the contrail's end behind it, the fin
-- top above the centre line.
local NOSE, TAIL, FIN = 43, 42 + TRAIL * 16, 22

type Part = { frame: Frame, left: UDim2, right: UDim2 }
type Plane = {
	root: Frame,
	parts: { Part },
	zoom: UIScale,
	active: boolean,
	dir: number,
	x: number,
	lane: number,
	spawn: number,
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
		root.Name = "Airliner"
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
			lane = 0,
			spawn = 0,
			speed = 0,
		}
	end
	local cooldown = rng:NextNumber(2, 5)
	return function(dt: number, altitude: number, pixels: number, _center: number, reduced: boolean)
		local size = parent.AbsoluteSize
		-- Back below the mountains (a new round), any plane still out is put away at once.
		if reduced or size.X <= 0 or size.Y <= 0 or pixels < MOUNTAIN_PIXELS - 1 then
			for _, plane in planes do
				plane.active, plane.root.Visible = false, false
			end
			return
		end
		cooldown -= dt
		if cooldown <= 0 and altitude >= SPAWN_MIN and altitude <= SPAWN_MAX then
			for _, plane in planes do
				if not plane.active then
					local zoom = rng:NextNumber(0.9, 1.3)
					plane.active = true
					Sounds.spot("spot_airliner")
					plane.zoom.Scale = zoom
					plane.dir = if rng:NextNumber() < 0.5 then 1 else -1
					-- In from just off the screen edge, nose first.
					plane.x = if plane.dir > 0 then -(NOSE * zoom + 4) else size.X + NOSE * zoom + 4
					plane.lane = rng:NextNumber(LANE[1], LANE[2])
					plane.spawn = pixels
					plane.speed = rng:NextNumber(0.05, 0.08)
					for _, part in plane.parts do
						part.frame.Position = if plane.dir > 0 then part.right else part.left
					end
					break
				end
			end
			cooldown = rng:NextNumber(6, 14)
		end
		-- The topbar's safe area: the fin never rises into Roblox's core buttons.
		local inset = GuiService:GetGuiInset().Y
		for _, plane in planes do
			if plane.active then
				local zoom = plane.zoom.Scale
				plane.x += plane.dir * plane.speed * size.X * dt
				-- Out once the end of the contrail has left the far edge.
				local tail = plane.x - plane.dir * TAIL * zoom
				plane.active = if plane.dir > 0 then tail < size.X + 4 else tail > -4
				local drift = math.clamp((pixels - plane.spawn) * DRIFT, -DRIFT_MAX * size.Y, DRIFT_MAX * size.Y)
				local y = math.max(size.Y * plane.lane + drift, inset + FIN * zoom + 4)
				plane.root.Visible = plane.active
				plane.root.Position = UDim2.fromOffset(math.round(plane.x), math.round(y))
			else
				plane.root.Visible = false
			end
		end
	end
end

return Planes

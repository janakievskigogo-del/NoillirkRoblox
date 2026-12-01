--!strict
-- Room nameplate with full-bleed illustrated mascot art and a tier-colored username.
-- All nameplates share one Heartbeat animator; each removes itself when destroyed.

local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Catalog = require(Shared.Catalog)
local Theme = require(Shared.Theme)
local buildMascot = require(script.Parent.Mascots)
local Screen = require(script.Parent.Screen)
local Ui = require(script.Parent.Ui)

type Particle = {
	frame: Frame,
	seed: Vector2,
	dx: number,
	dy: number,
	twinkle: boolean?,
	sway: boolean?,
	baseH: number,
	pulse: boolean?,
	wobble: number?,
	rotation: number?,
	bob: number?,
	fixed: boolean?,
}
type Live = { plate: Frame, particles: { Particle }, speed: number, elapsed: number }

local live: { Live } = {}
local connection: RBXScriptConnection? = nil

local function visibleInTree(plate: Frame): boolean
	local ancestor: Instance? = plate
	while ancestor do
		if ancestor:IsA("GuiObject") and not ancestor.Visible then
			return false
		end
		if ancestor:IsA("LayerCollector") and not ancestor.Enabled then
			return false
		end
		ancestor = ancestor.Parent
	end
	return true
end

local function step(dt: number)
	if Screen.reduceMotion then
		return
	end
	for _, entry in live do
		if entry.plate.AbsoluteSize.X <= 0 or not visibleInTree(entry.plate) then
			continue
		end
		entry.elapsed += dt
		local clock = entry.elapsed
		for i, p in entry.particles do
			if p.fixed then
				p.frame.BackgroundTransparency = 0.05 + 0.6 * (0.5 + 0.5 * math.sin(clock * 4 + i * 1.3))
				continue
			end
			local travel = clock * entry.speed * (0.65 + (i % 3) * 0.22)
			local x = (
				p.seed.X
				+ travel * p.dx * 0.14
				+ (if p.sway then math.sin(clock * 2.2 + i) * 0.02 else 0)
			) % 1
			local y = (p.seed.Y + travel * p.dy * 0.32) % 1
			if p.dx == 0 and p.dy == 0 and not p.sway then
				-- Anchored scenery keeps its exact spot (no wrap at the 1.0 edge).
				x, y = p.seed.X, p.seed.Y
			end
			p.frame.Position =
				UDim2.new(x, 0, y, if p.bob then math.round(math.sin(clock * 1.7 + i) * p.bob) else 0)
			if p.wobble then
				p.frame.Rotation = (p.rotation or 0) + math.sin(clock * 1.8 + i * 0.9) * p.wobble
			end
			if p.twinkle then
				p.frame.BackgroundTransparency = 0.12 + 0.58 * (0.5 + 0.5 * math.sin(clock * 6 + i * 1.7))
			end
			if p.pulse then
				local h = math.max(4, math.round(p.baseH * (0.7 + 0.5 * math.sin(clock * 7 + i * 1.3))))
				p.frame.Size = UDim2.fromOffset(p.frame.Size.X.Offset, h)
			end
		end
	end
end

local function track(entry: Live)
	table.insert(live, entry)
	if not connection then
		connection = RunService.Heartbeat:Connect(step)
	end
	entry.plate.Destroying:Once(function()
		local index = table.find(live, entry)
		if index then
			table.remove(live, index)
		end
		if #live == 0 and connection then
			connection:Disconnect()
			connection = nil
		end
	end)
end

local function makeBox(
	parent: Instance,
	pos: UDim2,
	size: UDim2,
	color: Color3,
	alpha: number?,
	corner: number?,
	z: number?
): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = color
	f.BackgroundTransparency = alpha or 0
	f.ZIndex = z or 1
	f.Parent = parent
	if corner then
		Ui.make("UICorner", { CornerRadius = UDim.new(corner, 0), Parent = f })
	end
	return f
end

-- Each gradient supports the illustrated scene drawn above it.
local BACKDROPS: { [string]: { string } } = {
	Capybara = { "#8FD3E8", "#7CC9A0", "#F7D98A" },
	Krill = { "#91E9EA", "#45B8D3", "#F1A1CA" },
	SkyFrog = { "#8ACDE4", "#4CBBA5", "#9CDEAC" },
	Snail = { "#C8DA87", "#86BE76", "#F4CE8C" },
	Ladybug = { "#A8E07F", "#75C85C", "#FFE8A3" },
	Squirrel = { "#F2B66B", "#D9772F", "#FFD9A0" },
	FlyingSquirrel = { "#6871B3", "#756AA9", "#E5AEAF" },
	Bumblebee = { "#FFD45A", "#F2B134", "#FFE9A0" },
	Balloon = { "#9FD8FF", "#6FB8F0", "#DDF1FF" },
	Monarch = { "#FFC9A3", "#F2A65A", "#FFE7C2" },
	MossTurtle = { "#ABD27D", "#63A981", "#CEE999" },
	Macaw = { "#7BC589", "#389E78", "#F6C477" },
	HotAirBalloon = { "#EC99AD", "#F7976A", "#FFE0A8" },
	Dragonfly = { "#8FE3D9", "#5CC9B5", "#D9F7B8" },
	PaperPlane = { "#CFE3FF", "#9CC2F0", "#F4F8FF" },
	Owl = { "#324077", "#5464A8", "#8C8FD0" },
	NimbusAlpaca = { "#B9CEFF", "#DDACEE", "#FFE0F0" },
	GoldenEagle = { "#78AED5", "#F5BD77", "#FFE4A0" },
	Stork = { "#F4A198", "#C86C92", "#FFD0A5" },
	Airship = { "#EFA370", "#C48165", "#F4C695" },
	JellyPuff = { "#235F9D", "#4166B5", "#B57AC7" },
	Axolotl = { "#B68ADA", "#E987BF", "#FFBFD0" },
	CloudShiba = { "#FFCC8F", "#F7B967", "#FFE9C9" },
	PrismOwl = { "#53489E", "#8172CE", "#C994D7" },
	Satellite = { "#283F92", "#4C65C5", "#7471BC" },
	Thundercloud = { "#434F8A", "#6667A4", "#ACAEFF" },
	FlyingSaucer = { "#30397C", "#5147A2", "#7585CB" },
	Albatross = { "#538BC4", "#52AEC8", "#A7DFDF" },
	SolarKoi = { "#F77A60", "#E95C4E", "#FFCE6E" },
	Phoenix = { "#E64756", "#E76736", "#FFC466" },
	SkyWhale = { "#334492", "#455BC1", "#876BD1" },
	SkyDragon = { "#4AA894", "#71BA96", "#FBDB8B" },
	CometGecko = { "#2A4B95", "#5464BB", "#83BDCF" },
	VoidCore = { "#29205F", "#482A78", "#A04E85" },
	MoonFisher = { "#24316B", "#344487", "#6659A1" },
	BoneDragon = { "#294370", "#316497", "#537CB4" },
	StarAngler = { "#29346F", "#4A428C", "#5D65B5" },
	RedBalloon = { "#5FA8E8", "#8CC6F2", "#DDF0FF" },
	NoillirkPrime = { "#6249AA", "#9664C7", "#8CD9EA" },
	AstralSovereign = { "#3E348A", "#6264C1", "#978AE4" },
	TungTungSahur = { "#C8642A", "#E8A04A", "#FFE3A8" },
}

-- { x, y (scale, centre-anchored), w, h (px), colour, alpha, round, rotation?, wobble?, bob?, outline? }
type Shape = { any }
local SCENES: { [string]: { Shape } } = {
	Capybara = {
		-- Sunlit pond: water band, lily pads with a lotus, reeds and a warm sun.
		{ 0.5, 1.0, 2000, 18, "#4FB3D9", 0.1, 0 },
		{ 0.5, 0.76, 2000, 2, "#DDF7FF", 0.35, 0 },
		{ 0.36, 0.86, 26, 9, "#5FB548", 0, 0.5, 0, 6, 1 },
		{ 0.55, 0.9, 30, 10, "#4FA43C", 0, 0.5, 0, 6, 1 },
		{ 0.78, 0.84, 24, 8, "#6CC75A", 0, 0.5, 0, 6, 1 },
		{ 0.55, 0.78, 7, 7, "#FF9AC8", 0, 0.5, 0, 0, 1 },
		{ 0.92, 0.25, 44, 44, "#FFF3B0", 0.55, 0.5 },
		{ 0.92, 0.25, 28, 28, "#FFE38A", 0.05, 0.5 },
		{ 0.68, 0.45, 3, 20, "#3F7A2C", 0, 0, -8, 5 },
		{ 0.7, 0.42, 3, 24, "#3F7A2C", 0, 0, 6, 5 },
		{ 0.7, 0.18, 4, 9, "#8A5A2B", 0, 0.5, 6, 5 },
		{ 0.92, 0.75, 15, 15, "#FFBF50", 0.06, 0.5, 0, 0, 2 },
		{ 0.93, 0.57, 8, 4, "#65994D", 0.05, 0.5, -24, 4 },
	},
	Krill = {
		-- Shallow water, surface shimmer and pink coral fronds.
		{ 0.5, 0.15, 2000, 3, "#C9FFFF", 0.4, 0.5 },
		{ 0.5, 0.98, 2000, 11, "#5AC8C9", 0.3, 0.5 },
		{ 0.72, 0.35, 120, 3, "#D6FFFF", 0.5, 0.5, -8, 2 },
		{ 0.82, 0.84, 6, 29, "#EE699C", 0.1, 0.5, -8, 4 },
		{ 0.79, 0.79, 5, 17, "#FF9DBC", 0, 0.5, -40, 5 },
		{ 0.85, 0.72, 5, 18, "#FFA0C8", 0, 0.5, 34, 5 },
		{ 0.93, 0.91, 12, 18, "#F192BF", 0.15, 0.5, 14, 4 },
	},
	SkyFrog = {
		{ 0.6, 0.95, 40, 12, "#4FA43C", 0, 0.5, 0, 0, 1 },
		{ 0.82, 0.92, 34, 10, "#5FB548", 0, 0.5, 0, 0, 1 },
		{ 0.75, 0.25, 70, 18, "#DCEBEF", 0.4, 0.5 },
		{ 0.9, 0.18, 46, 14, "#FFFFFF", 0.45, 0.5 },
		{ 0.5, 0.98, 2000, 20, "#5DC3AE", 0.1, 0.5 },
		{ 0.68, 0.71, 86, 11, "#D2FFF0", 1, 0.5, 0, 0, 1, "#D2FFF0" },
		{ 0.88, 0.58, 58, 8, "#C3F9E9", 1, 0.5, 0, 0, 1, "#C3F9E9" },
	},
	Snail = {
		{ 0.7, 1.0, 600, 14, "#4F8F2E", 0, 0 },
		{ 0.62, 0.72, 4, 14, "#F2E6C8", 0, 0 },
		{ 0.62, 0.55, 18, 10, "#D8352A", 0, 0.5 },
		{ 0.88, 0.7, 4, 12, "#F2E6C8", 0, 0 },
		{ 0.88, 0.56, 14, 8, "#E9B25A", 0, 0.5 },
		{ 0.78, 0.3, 16, 16, "#F2CF8A", 0.55, 0.5, 0, 25 },
		{ 0.6, 0.71, 66, 16, "#78AE62", 0.13, 0.5, -21, 4 },
		{ 0.79, 0.76, 58, 16, "#A1C767", 0.1, 0.5, 19, 5 },
		{ 0.83, 0.41, 19, 16, "#F1EAAE", 1, 0.5, 22, 4, nil, "#F1EAAE" },
		{ 0.83, 0.41, 10, 8, "#FFE6AA", 1, 0.5, 22, 4, nil, "#FFE6AA" },
		{ 0.83, 0.41, 3, 3, "#FFF1CC", 0.1, 0.5 },
	},
	Ladybug = {
		-- Sunny meadow: a big curling leaf, daisies and soft sunlight.
		{ 0.5, 1.0, 2000, 10, "#5FB548", 0, 0 },
		{ 0.72, 0.68, 130, 34, "#7CD45F", 0.1, 0.5, -10, 3 },
		{ 0.72, 0.68, 120, 2, "#3E8A2E", 0.2, 0, -10, 3 },
		{ 0.45, 0.85, 11, 11, "#FFFFFF", 0, 0.5, 0, 8 },
		{ 0.45, 0.85, 4, 4, "#FFD15A", 0, 0.5 },
		{ 0.9, 0.84, 11, 11, "#FFFFFF", 0, 0.5, 0, 8 },
		{ 0.9, 0.84, 4, 4, "#FFD15A", 0, 0.5 },
		{ 0.95, 0.2, 30, 30, "#FFF3B0", 0.3, 0.5 },
		{ 0.78, 0.81, 2, 14, "#3F954B", 0.05, 0.5, 20, 5 },
		{ 0.77, 0.68, 8, 8, "#82C96B", 0.03, 0.5 },
		{ 0.79, 0.74, 8, 8, "#82C96B", 0.03, 0.5 },
		{ 0.76, 0.79, 8, 8, "#82C96B", 0.03, 0.5 },
	},
	Squirrel = {
		-- Autumn oak: trunk, branch, glowing foliage, leaf litter and a bobbing acorn.
		{ 0.9, 0.5, 16, 80, "#7A4520", 0, 0 },
		{ 0.82, 0.32, 44, 5, "#7A4520", 0, 0, -18 },
		{ 0.72, 0.12, 84, 26, "#E0892F", 0.1, 0.5 },
		{ 0.96, 0.05, 72, 24, "#C9592A", 0.1, 0.5 },
		{ 0.56, 0.18, 52, 18, "#F2B134", 0.25, 0.5 },
		{ 0.5, 1.0, 2000, 7, "#C9822E", 0.2, 0 },
		{ 0.66, 0.8, 8, 9, "#8A5A2B", 0, 0.5, 0, 12, 1 },
	},
	FlyingSquirrel = {
		-- Twilight canopy and a silhouetted branch.
		{ 0.54, 0.04, 190, 24, "#4E508C", 0.15, 0.5, -8 },
		{ 0.85, 0.02, 180, 26, "#45457E", 0.1, 0.5, 10 },
		{ 0.91, 0.77, 170, 6, "#51436C", 0.15, 0.5, -14 },
		{ 0.75, 0.59, 22, 9, "#C9A1BB", 0.1, 0.5, 25, 6 },
		{ 0.87, 0.5, 20, 8, "#9385BA", 0, 0.5, 32, 6 },
		{ 0.68, 0.35, 24, 24, "#FFE1CF", 0.2, 0.5 },
	},
	Bumblebee = {
		-- Honeycomb wall on the right, a honey band along the top with golden drips.
		{ 0.5, 0.0, 2000, 6, "#E89A0C", 0, 0 },
		{ 0.62, 0.05, 6, 14, "#E89A0C", 0, 0.5, 0, 0, 2 },
		{ 0.74, 0.08, 7, 18, "#F2B134", 0, 0.5, 0, 0, 3 },
		{ 0.86, 0.05, 6, 12, "#E89A0C", 0, 0.5, 0, 0, 2 },
		{ 0.66, 0.55, 16, 16, "#FFF2B8", 0.6, 0.25, 45, 0, nil, "#C98A0C" },
		{ 0.75, 0.32, 16, 16, "#FFF2B8", 0.6, 0.25, 45, 0, nil, "#C98A0C" },
		{ 0.75, 0.78, 16, 16, "#FFF2B8", 0.6, 0.25, 45, 0, nil, "#C98A0C" },
		{ 0.84, 0.55, 16, 16, "#FFF2B8", 0.6, 0.25, 45, 0, nil, "#C98A0C" },
		{ 0.93, 0.32, 16, 16, "#FFF2B8", 0.6, 0.25, 45, 0, nil, "#C98A0C" },
		{ 0.93, 0.78, 16, 16, "#FFF2B8", 0.6, 0.25, 45, 0, nil, "#C98A0C" },
		{ 0.56, 0.87, 11, 11, "#FFFFF2", 0.08, 0.5 },
		{ 0.56, 0.87, 4, 4, "#EB9A25", 0.08, 0.5 },
	},
	Balloon = {
		-- Open sky: sun with halo and soft drifting clouds.
		{ 0.9, 0.25, 40, 40, "#FFF3B0", 0.5, 0.5 },
		{ 0.9, 0.25, 22, 22, "#FFE38A", 0.05, 0.5 },
		{ 0.58, 0.72, 70, 16, "#FFFFFF", 0.2, 0.5, 0, 0, 1 },
		{ 0.62, 0.62, 36, 14, "#FFFFFF", 0.25, 0.5, 0, 0, 1 },
		{ 0.8, 0.88, 90, 18, "#FFFFFF", 0.25, 0.5, 0, 0, 1 },
		{ 0.77, 0.24, 10, 13, "#FDA6B5", 0.12, 0.5, -10, 5, 2 },
		{ 0.77, 0.47, 1, 9, "#6D90BB", 0.25, 0.5, 7, 5, 2 },
		{ 0.86, 0.45, 8, 10, "#F5C375", 0.12, 0.5, 6, 4, 2 },
		{ 0.86, 0.63, 1, 7, "#6D90BB", 0.25, 0.5, -5, 4, 2 },
	},
	Monarch = {
		-- Flower field: grass, blooms in four colours and a warm sun.
		{ 0.5, 1.0, 2000, 12, "#6CC75A", 0, 0 },
		{ 0.42, 0.8, 11, 11, "#FF8FC0", 0, 0.5, 0, 10 },
		{ 0.6, 0.82, 10, 10, "#FFFFFF", 0, 0.5, 0, 10 },
		{ 0.76, 0.78, 12, 12, "#FFD15A", 0, 0.5, 0, 10 },
		{ 0.9, 0.82, 10, 10, "#C98FFF", 0, 0.5, 0, 10 },
		{ 0.95, 0.2, 34, 34, "#FFE7A8", 0.25, 0.5 },
	},
	MossTurtle = {
		-- Moss-covered mounds and a three-leaf clover.
		{ 0.5, 0.97, 2000, 18, "#4D8A69", 0.15, 0.5 },
		{ 0.76, 0.94, 140, 23, "#659A58", 0.1, 0.5 },
		{ 0.9, 0.9, 92, 23, "#8CB568", 0.1, 0.5 },
		{ 0.73, 0.68, 3, 16, "#37734F", 0, 0.5, 15, 3 },
		{ 0.73, 0.49, 9, 8, "#B1E486", 0, 0.5, 30, 4 },
		{ 0.7, 0.55, 8, 8, "#9AD46E", 0, 0.5, -20, 4 },
		{ 0.75, 0.54, 8, 8, "#D1ED98", 0, 0.5, 10, 4 },
	},
	Macaw = {
		{ 0.62, 0.1, 60, 20, "#2E8A3A", 0.1, 0.5, 30, 6 },
		{ 0.8, 0.0, 70, 22, "#1E6B2B", 0.1, 0.5, -20, 6 },
		{ 0.96, 0.9, 60, 20, "#2E8A3A", 0.1, 0.5, 20, 6 },
		{ 0.56, 0.88, 150, 15, "#258A69", 0.28, 0.5, 12, 3 },
		{ 0.7, 0.53, 15, 5, "#FDCE71", 0.1, 0.5, -32, 7 },
		{ 0.83, 0.68, 17, 5, "#E85C57", 0.12, 0.5, 27, 6 },
	},
	HotAirBalloon = {
		-- Sunset sky: big low sun, far-off balloons and a cloud wisp.
		{ 0.86, 0.85, 56, 56, "#FFE7A8", 0.5, 0.5 },
		{ 0.86, 0.85, 38, 38, "#FFD27A", 0.1, 0.5 },
		{ 0.62, 0.3, 10, 12, "#5CA8E0", 0.1, 0.5, 0, 0, 2 },
		{ 0.72, 0.18, 8, 10, "#F2C230", 0.1, 0.5, 0, 0, 2 },
		{ 0.5, 0.35, 7, 9, "#E85A4F", 0.1, 0.5, 0, 0, 2 },
		{ 0.7, 0.62, 60, 10, "#FFFFFF", 0.4, 0.5, 0, 0, 1 },
	},
	Dragonfly = {
		-- Pond light: water band with a glint line, reeds and a lily pad.
		{ 0.5, 1.0, 2000, 14, "#4FC3D9", 0.25, 0 },
		{ 0.5, 0.8, 2000, 2, "#E6FFFA", 0.4, 0 },
		{ 0.6, 0.6, 3, 34, "#2E8A4A", 0, 0, 0, 6 },
		{ 0.64, 0.55, 3, 40, "#3E9A5A", 0, 0, 0, 6 },
		{ 0.92, 0.6, 3, 36, "#2E8A4A", 0, 0, 0, 6 },
		{ 0.8, 0.9, 26, 8, "#5FB548", 0, 0.5, 0, 5, 1 },
	},
	PaperPlane = {
		-- Notebook sky: ruled lines, red margin and puffy clouds.
		{ 0.5, 0.25, 2000, 1, "#FFFFFF", 0.4, 0 },
		{ 0.5, 0.5, 2000, 1, "#FFFFFF", 0.4, 0 },
		{ 0.5, 0.75, 2000, 1, "#FFFFFF", 0.4, 0 },
		{ 0.22, 0.5, 2, 200, "#FF8A8A", 0.3, 0 },
		{ 0.7, 0.3, 46, 14, "#FFFFFF", 0.2, 0.5, 0, 0, 1 },
		{ 0.9, 0.75, 56, 16, "#FFFFFF", 0.2, 0.5, 0, 0, 1 },
		{ 0.75, 0.35, 22, 3, "#657EBA", 0.08, 0.5, -25, 4 },
		{ 0.76, 0.39, 19, 3, "#657EBA", 0.08, 0.5, 4, 4 },
		{ 0.76, 0.46, 10, 2, "#657EBA", 0.08, 0.5, -38, 4 },
		{ 0.69, 0.53, 17, 2, "#8D9AC5", 0.4, 0.5, -15 },
	},
	Owl = {
		-- Starlit branches: moon with halo, a long branch with a twig and a few leaves.
		{ 0.88, 0.3, 42, 42, "#FFF0B8", 0.7, 0.5 },
		{ 0.88, 0.3, 24, 24, "#FFF0B8", 0, 0.5 },
		{ 0.7, 0.9, 220, 6, "#4A3420", 0, 0, -4 },
		{ 0.6, 0.72, 34, 4, "#4A3420", 0, 0, 25 },
		{ 0.56, 0.6, 8, 5, "#4F8F4A", 0, 0.5, 20, 8 },
		{ 0.76, 0.82, 8, 5, "#4F8F4A", 0, 0.5, -20, 8 },
		{ 0.52, 0.91, 10, 33, "#3C457D", 0.15, 0.5 },
		{ 0.54, 0.91, 12, 27, "#455284", 0.15, 0.5 },
		{ 0.93, 0.9, 15, 32, "#455284", 0.12, 0.5 },
	},
	NimbusAlpaca = {
		-- Overlapping nimbus puffs and a high wind ribbon.
		{ 0.52, 0.9, 110, 25, "#FFF6FE", 0.15, 0.5, 0, 0, 2 },
		{ 0.53, 0.63, 57, 25, "#FFF6FE", 0.15, 0.5, 0, 0, 2 },
		{ 0.82, 0.85, 140, 29, "#FFEAFB", 0.06, 0.5, 0, 0, 2 },
		{ 0.83, 0.64, 76, 28, "#FFEAFB", 0.1, 0.5, 0, 0, 2 },
		{ 0.9, 0.55, 32, 23, "#FFFBFF", 0.12, 0.5, 0, 0, 2 },
		{ 0.75, 0.22, 120, 3, "#FFFFFF", 0.4, 0.5, -8, 3 },
	},
	GoldenEagle = {
		-- Sun rays over layered, snow-capped peaks.
		{ 0.81, 0.3, 36, 36, "#FFEBAA", 0.12, 0.5 },
		{ 0.74, 0.12, 86, 2, "#FFF1B4", 0.4, 0.5, 18, 2 },
		{ 0.9, 0.64, 96, 3, "#FFE2A0", 0.4, 0.5, 15, 2 },
		{ 0.56, 1, 52, 52, "#B3756D", 0.2, 0.12, 45, 0, nil },
		{ 0.69, 1, 59, 59, "#816B87", 0.12, 0.12, 45, 0, nil },
		{ 0.69, 0.55, 21, 21, "#FFF1D5", 0.1, 0.12, 45, 0, nil },
		{ 0.92, 1, 60, 60, "#976F85", 0.1, 0.12, 45, 0, nil },
		{ 0.92, 0.55, 21, 21, "#FFF4DA", 0.12, 0.12, 45, 0, nil },
	},
	Stork = {
		-- Sunset rooftops and a thin bank of clouds.
		{ 0.86, 0.44, 35, 35, "#FFE2A7", 0.15, 0.5 },
		{ 0.67, 0.21, 104, 8, "#FFECEC", 0.45, 0.5, 0, 0, 2 },
		{ 0.5, 1, 2000, 9, "#81587B", 0.1, 0.5 },
		{ 0.61, 0.94, 25, 25, "#A55077", 0, 0.08, 45, 0, nil },
		{ 0.61, 0.96, 16, 12, "#805475", 0, 0.08, 0, 0, nil },
		{ 0.79, 0.92, 24, 24, "#B05276", 0, 0.08, 45, 0, nil },
		{ 0.79, 0.95, 16, 14, "#805475", 0, 0.08, 0, 0, nil },
		{ 0.96, 0.96, 26, 26, "#A55077", 0, 0.08, 45, 0, nil },
	},
	Airship = {
		-- Brass sunset, low clouds and a distant dirigible.
		{ 0.5, 0.82, 2000, 2, "#FFE6B0", 0.65, 0.5 },
		{ 0.61, 0.88, 96, 14, "#FFD8A7", 0.24, 0.5, 0, 0, 2 },
		{ 0.92, 0.3, 85, 13, "#FFE5BC", 0.25, 0.5, 0, 0, 2 },
		{ 0.77, 0.39, 52, 15, "#FFE0A3", 0.1, 0.5, -7, 3 },
		{ 0.76, 0.58, 2, 10, "#7A4C54", 0.2, 0.5, -14, 4 },
		{ 0.8, 0.55, 2, 10, "#7A4C54", 0.2, 0.5, 14, 4 },
		{ 0.78, 0.67, 23, 6, "#A75856", 0, 0.5, -7, 4 },
	},
	JellyPuff = {
		-- Underwater coral glow: light shafts, sand, swaying coral and a glowing orb.
		{ 0.6, 0.3, 14, 120, "#FFFFFF", 0.8, 0, 18, 4 },
		{ 0.75, 0.3, 10, 120, "#FFFFFF", 0.85, 0, 18, 4 },
		{ 0.9, 0.3, 16, 120, "#FFFFFF", 0.8, 0, 18, 4 },
		{ 0.5, 1.0, 2000, 6, "#F2DDB0", 0.2, 0 },
		{ 0.62, 0.9, 8, 24, "#FF7FA8", 0, 0.4, -10, 6 },
		{ 0.66, 0.92, 8, 18, "#FF9F7F", 0, 0.4, 15, 6 },
		{ 0.9, 0.9, 10, 26, "#F27BC0", 0, 0.4, 5, 6 },
		{ 0.8, 0.4, 14, 14, "#FFE1F2", 0.5, 0.5, 0, 0, 2 },
	},
	Axolotl = {
		-- Aquarium pond: water plants, coral, sand and bubble rings.
		{ 0.62, 0.85, 5, 30, "#3FA36A", 0, 0, 0, 10 },
		{ 0.66, 0.9, 5, 22, "#2E8A55", 0, 0, 0, 12 },
		{ 0.9, 0.85, 5, 28, "#3FA36A", 0, 0, 0, 10 },
		{ 0.78, 0.9, 10, 20, "#FF9AB8", 0, 0.4, 10, 6 },
		{ 0.5, 1.0, 2000, 8, "#E8D2A6", 0.2, 0 },
		{ 0.72, 0.35, 12, 12, "#FFFFFF", 1, 0.5, 0, 0, 2, "#FFFFFF" },
		{ 0.86, 0.25, 8, 8, "#FFFFFF", 1, 0.5, 0, 0, 2, "#FFD6E3" },
	},
	CloudShiba = {
		-- Fluffy cloudscape with a soft sun.
		{ 0.92, 0.2, 30, 30, "#FFF3B0", 0.3, 0.5 },
		{ 0.6, 0.95, 90, 24, "#FFFFFF", 0.1, 0.5, 0, 0, 1 },
		{ 0.8, 1.0, 110, 28, "#FFF6E5", 0.15, 0.5, 0, 0, 1 },
		{ 0.95, 0.9, 80, 22, "#FFFFFF", 0.1, 0.5, 0, 0, 1 },
		{ 0.7, 0.35, 50, 14, "#FFFFFF", 0.3, 0.5, 0, 0, 1 },
	},
	PrismOwl = {
		-- Twilight light bands and floating crystal points.
		{ 0.62, 0.63, 120, 10, "#E1A4FB", 0.56, 0.5, -12, 3 },
		{ 0.84, 0.25, 105, 7, "#8FF3ED", 0.62, 0.5, 8, 3 },
		{ 0.75, 0.68, 12, 26, "#AEF9F0", 0.1, 0.2, -21, 5, nil },
		{ 0.8, 0.76, 7, 18, "#F8B8FF", 0.1, 0.18, 16, 4, nil },
		{ 0.9, 0.54, 11, 24, "#C5BCFF", 0.12, 0.2, 28, 6, nil },
		{ 0.91, 0.44, 4, 10, "#EDFFFF", 0.16, 0.5, 28, 6 },
	},
	Satellite = {
		-- The lit edge of Earth, orbit lines and a small beacon.
		{ 0.72, 1.7, 375, 129, "#67ACEA", 0.11, 0.5, -7 },
		{ 0.72, 1.51, 376, 120, "#A6E7FF", 0.2, 0.5, -7 },
		{ 0.72, 1.64, 344, 120, "#4994D4", 0.1, 0.5, -7 },
		{ 0.78, 0.49, 164, 30, "#B5F5FF", 1, 0.5, -8, 4, nil, "#9DD8FA" },
		{ 0.79, 0.42, 119, 22, "#D4BDFF", 1, 0.5, 13, 3, nil, "#D4BDFF" },
		{ 0.68, 0.31, 6, 6, "#FBE9A6", 0.1, 0.5 },
	},
	Thundercloud = {
		-- Layered storm banks and jagged bolts.
		{ 0.58, 0.1, 200, 16, "#555B95", 0.2, 0.5 },
		{ 0.81, 0.11, 160, 23, "#59538C", 0.2, 0.5 },
		{ 0.64, 0.39, 81, 18, "#ABA6D8", 0.24, 0.5, 4, 3 },
		{ 0.86, 0.3, 92, 16, "#D2BBE9", 0.31, 0.5, -5, 4 },
		{ 0.78, 0.38, 4, 14, "#FFF3AC", 0.08, 0.5, 36 },
		{ 0.78, 0.52, 13, 3, "#FFF3AC", 0.08, 0.5, -22 },
		{ 0.78, 0.67, 4, 17, "#FFF3AC", 0.08, 0.5, 38 },
		{ 0.91, 0.59, 3, 11, "#FDF1C4", 0.22, 0.5, 33 },
		{ 0.91, 0.75, 3, 12, "#FDF1C4", 0.22, 0.5, 40 },
	},
	FlyingSaucer = {
		-- A distant saucer and cyan tractor-beam rings.
		{ 0.74, 0.61, 23, 47, "#89FFED", 0.72, 0.5, 13, 4 },
		{ 0.76, 0.76, 41, 13, "#8FFFEF", 0.58, 0.5, 0, 0, 2 },
		{ 0.76, 0.91, 51, 10, "#A8FCEF", 1, 0.5, 0, 0, 2, "#A8FCEF" },
		{ 0.76, 0.63, 26, 8, "#B1FFF7", 1, 0.5, 0, 0, 2, "#B1FFF7" },
		{ 0.72, 0.26, 40, 10, "#BDADFF", 0.03, 0.5, 12, 5 },
		{ 0.72, 0.18, 16, 11, "#BBFFF2", 0.1, 0.5, 12, 5 },
	},
	Albatross = {
		{ 0.9, 0.3, 24, 24, "#FFF0B8", 0.15, 0.5 },
		{ 0.72, 1.0, 600, 12, "#1E4E7A", 0, 0 },
		{ 0.6, 0.84, 30, 3, "#FFFFFF", 0.3, 0, 0, 0, 1 },
		{ 0.85, 0.86, 26, 3, "#FFFFFF", 0.3, 0, 0, 0, 1 },
		{ 0.5, 0.67, 210, 3, "#D0FAF8", 0.3, 0.5, -4, 2 },
		{ 0.73, 0.54, 136, 3, "#E9FDFF", 0.34, 0.5, -4, 2 },
		{ 0.9, 0.71, 118, 3, "#E5FDFF", 0.35, 0.5, -4, 2 },
	},
	SolarKoi = {
		-- Gold ripples spreading across crimson water.
		{ 0.5, 0.7, 2000, 4, "#FFE099", 0.5, 0.5 },
		{ 0.65, 0.88, 175, 14, "#FFE7A2", 1, 0.5, -8, 3, nil, "#FFE7A2" },
		{ 0.87, 0.73, 125, 14, "#FFCE74", 1, 0.5, -8, 3, nil, "#FFCE74" },
		{ 0.77, 0.48, 98, 14, "#FFE99C", 1, 0.5, 8, 3, nil, "#FFE99C" },
		{ 0.78, 0.28, 27, 27, "#FFDC84", 0.33, 0.5 },
	},
	Phoenix = {
		-- The rolling fire front under the animated plumes.
		{ 0.52, 0.99, 2000, 19, "#E96248", 0.2, 0.5 },
		{ 0.81, 1, 210, 27, "#FFD976", 0.35, 0.5, -9 },
		{ 0.88, 0.75, 60, 18, "#FF9F51", 0.3, 0.5, -26, 5 },
		{ 0.63, 0.85, 100, 16, "#FFBD54", 0.35, 0.5, -18, 4 },
	},
	SkyWhale = {
		-- Cosmic-blue clouds beneath a ringed light.
		{ 0.49, 0.72, 120, 25, "#7CA5F4", 0.45, 0.5, -7, 2 },
		{ 0.67, 0.86, 180, 23, "#91AEFC", 0.33, 0.5, -5, 3 },
		{ 0.86, 0.76, 84, 25, "#AFCCFF", 0.3, 0.5, 0, 0, 2 },
		{ 0.95, 0.89, 130, 26, "#89BFF0", 0.38, 0.5 },
		{ 0.72, 0.24, 20, 20, "#CCE8FF", 0.21, 0.5 },
		{ 0.75, 0.26, 29, 7, "#AABFFA", 1, 0.5, -20, 2, nil, "#C4CDFF" },
	},
	SkyDragon = {
		-- Golden eddies threading through jade cloud banks.
		{ 0.57, 0.31, 132, 8, "#FFE7A2", 1, 0.5, -7, 3, nil, "#FFE7A2" },
		{ 0.72, 0.54, 195, 14, "#FFF0A5", 1, 0.5, 7, 4, nil, "#FFE69C" },
		{ 0.83, 0.83, 127, 12, "#F6CE75", 1, 0.5, -10, 4, nil, "#F6CE75" },
		{ 0.91, 0.32, 75, 13, "#D4F5BD", 0.43, 0.5, 8, 4 },
		{ 0.6, 0.92, 99, 10, "#97DFB1", 0.5, 0.5, -7 },
	},
	CometGecko = {
		-- A cyan-gold meteor streak with a bright nucleus.
		{ 0.65, 0.56, 143, 13, "#91E9FF", 0.52, 0.5, -12, 2 },
		{ 0.72, 0.49, 110, 5, "#B9F6FF", 0.24, 0.5, -12, 2 },
		{ 0.79, 0.39, 94, 3, "#FFE5A5", 0.2, 0.5, -12, 2 },
		{ 0.91, 0.28, 13, 13, "#FFE9A3", 0.05, 0.35, 45, 6, nil },
		{ 0.91, 0.28, 6, 6, "#FFFDF0", 0, 0.35, 45, 6, nil },
		{ 0.79, 0.83, 28, 3, "#BAF4FF", 0.29, 0.5, -12 },
	},
	VoidCore = {
		{ 0.68, 0.5, 120, 46, "#FFB347", 0.75, 0.5, -14 },
	},
	MoonFisher = {
		{ 0.86, 0.5, 120, 40, "#3A4AA0", 0.75, 0.5 },
		{ 0.6, 0.85, 140, 8, "#B6BEF5", 0.59, 0.5, -7, 3 },
	},
	BoneDragon = {
		{ 0.52, 0.81, 180, 17, "#83DBF7", 0.66, 0.5, -8, 2 },
		{ 0.83, 0.72, 126, 13, "#BDF7FF", 0.72, 0.5, 8, 3 },
		{ 0.91, 0.35, 74, 5, "#92ECFF", 0.64, 0.5, -16, 3 },
	},
	StarAngler = {
		-- Deep-space nebula and a suspended lure.
		{ 0.78, 0.54, 146, 34, "#B585E6", 0.72, 0.5, -9 },
		{ 0.82, 0.44, 93, 19, "#878AFA", 0.75, 0.5, 10 },
		{ 0.92, 0.3, 18, 18, "#89FBDD", 0.67, 0.5 },
		{ 0.92, 0.3, 7, 7, "#C7FFE9", 0.05, 0.5 },
		{ 0.9, 0.51, 2, 17, "#9EEFEA", 0.25, 0.5, 30 },
	},
	RedBalloon = {
		{ 0.6, 0.85, 80, 18, "#FFFFFF", 0.1, 0.5, 0, 0, 1 },
		{ 0.85, 0.78, 100, 22, "#FFFFFF", 0.15, 0.5, 0, 0, 1 },
		{ 0.95, 0.25, 60, 14, "#FFFFFF", 0.3, 0.5, 0, 0, 1 },
		{ 0.71, 0.18, 83, 14, "#F5FCFF", 0.2, 0.5, 0, 0, 2 },
	},
	NoillirkPrime = {
		-- Rainbow comet bands sweeping behind a radiant crown.
		{ 0.57, 0.86, 185, 7, "#B4F6F2", 0.35, 0.5, -11, 3 },
		{ 0.62, 0.75, 195, 6, "#DB9CFF", 0.28, 0.5, -11, 3 },
		{ 0.65, 0.64, 180, 5, "#FFBEAA", 0.24, 0.5, -11, 3 },
		{ 0.69, 0.53, 160, 4, "#FFEB9C", 0.25, 0.5, -11, 3 },
		{ 0.86, 0.52, 51, 30, "#C6F4FF", 0.58, 0.5 },
		{ 0.86, 0.64, 27, 6, "#FFEBA0", 0.04, 0.5 },
		{ 0.84, 0.49, 6, 14, "#FFEBA0", 0.04, 0.5, -18 },
		{ 0.86, 0.45, 7, 17, "#FFEBA0", 0.04, 0.5 },
		{ 0.88, 0.49, 6, 14, "#FFEBA0", 0.04, 0.5, 18 },
		{ 0.86, 0.41, 6, 6, "#ECA8FF", 0.03, 0.5, 45, 7 },
	},
	AstralSovereign = {
		-- Aurora bands, an orbit and a star-forged crown.
		{ 0.68, 0.52, 190, 20, "#9692FA", 0.52, 0.5, -10, 3 },
		{ 0.85, 0.47, 71, 33, "#A4A8FF", 0.48, 0.5, 0, 0, 2 },
		{ 0.85, 0.48, 54, 25, "#FFEAAA", 1, 0.5, -12, 3, nil, "#FFEAAA" },
		{ 0.85, 0.61, 26, 5, "#FFEAAA", 0.08, 0.5 },
		{ 0.83, 0.49, 5, 13, "#FFEAAA", 0.08, 0.5, -24 },
		{ 0.85, 0.43, 5, 15, "#FFEAAA", 0.08, 0.5 },
		{ 0.87, 0.49, 5, 13, "#FFEAAA", 0.08, 0.5, 24 },
		{ 0.85, 0.31, 6, 6, "#D2FCFF", 0.03, 0.5, 45, 5 },
	},
	TungTungSahur = {
		{ 0.5, 0.15, 2000, 3, "#F2B134", 0.4, 0 },
		{ 0.5, 0.85, 2000, 3, "#F2B134", 0.4, 0 },
		{ 0.82, 0.5, 36, 24, "#8E2F2A", 0, 0.5 },
		{ 0.82, 0.38, 36, 6, "#F2B134", 0, 0.5 },
		{ 0.95, 0.4, 6, 40, "#C98A52", 0, 0.3, 30, 25 },
	},
}

local MOTIF_COLORS: { [string]: { colors: { string }, dx: number, dy: number, w: number, h: number, twinkle: boolean? } } =
	{
		leaves = { colors = { "#6AD483", "#3FA34D" }, dx = 1, dy = 0.35, w = 6, h = 4 },
		drops = { colors = { "#A6E3F2", "#FFFFFF" }, dx = 0, dy = 1, w = 3, h = 6 },
		spirals = { colors = { "#F2CF8A", "#C9822E" }, dx = 1, dy = 0, w = 5, h = 5 },
		spots = { colors = { "#1E1A1D", "#F7E9E4" }, dx = 0.6, dy = 0, w = 5, h = 5 },
		bubbles = { colors = { "#FFFFFF", "#C8F4FF" }, dx = 0.1, dy = -1, w = 6, h = 6 },
		petals = { colors = { "#FFD6E8", "#F7B85B" }, dx = 1, dy = 0.3, w = 6, h = 4 },
		honey = { colors = { "#F2C230", "#FFE36E" }, dx = 0.5, dy = -0.3, w = 6, h = 6 },
		stars = { colors = { "#FFF6C2", "#9FB7FF" }, dx = 0.15, dy = 0, w = 3, h = 3, twinkle = true },
		wind = { colors = { "#FFFFFF", "#9FD8FF" }, dx = 1.8, dy = 0, w = 22, h = 2 },
		ripples = { colors = { "#C8F4FF", "#5CE1E6" }, dx = 1.2, dy = 0, w = 14, h = 2 },
		feathers = { colors = { "#2F64C8", "#F2C230", "#D8352A" }, dx = 1, dy = 0.4, w = 8, h = 3 },
		flames = {
			colors = { "#FFD15A", "#FF8A3C", "#FF4D8D" },
			dx = 0,
			dy = -1.2,
			w = 5,
			h = 8,
			twinkle = true,
		},
		clouds = { colors = { "#FFFFFF", "#F2E2C4" }, dx = 0.7, dy = 0, w = 16, h = 6 },
		wisps = { colors = { "#4DE8FF", "#9CF6FF" }, dx = 0.1, dy = -1.0, w = 4, h = 9, twinkle = true },
		blackhole = {
			colors = { "#FFE799", "#FFB347", "#9E7BFF" },
			dx = 0.25,
			dy = 0,
			w = 3,
			h = 3,
			twinkle = true,
		},
		notes = { colors = { "#F2B134", "#FFE6A8" }, dx = 1, dy = -0.6, w = 5, h = 7 },
		sparkle = { colors = { "#FFFFFF", "#FFF6C2" }, dx = 0.1, dy = 0, w = 3, h = 3, twinkle = true },
		mist = { colors = { "#F2FCFF", "#DDF7FF" }, dx = 0.5, dy = -0.2, w = 12, h = 4 },
		autumn = { colors = { "#E0892F", "#C9592A", "#F2B134" }, dx = 0.8, dy = 0.6, w = 6, h = 4 },
		pollen = { colors = { "#FFE36E", "#FFFFFF" }, dx = 0.4, dy = -0.3, w = 3, h = 3, twinkle = true },
		honeydrip = { colors = { "#F2B134", "#E89A0C" }, dx = 0, dy = 1, w = 4, h = 7 },
		owlfeather = { colors = { "#E9D9B8", "#C9A87A" }, dx = 0.4, dy = 0.5, w = 3, h = 8 },
		glints = { colors = { "#FFFFFF", "#C8FFF8" }, dx = 1.6, dy = 0, w = 12, h = 2 },
		dew = { colors = { "#FFFFFF", "#BDF8EF" }, dx = 0.2, dy = 0.5, w = 4, h = 5, twinkle = true },
		acorns = { colors = { "#B06134", "#F3AD59" }, dx = 0.65, dy = 0.65, w = 4, h = 5 },
		spores = { colors = { "#F2F9A9", "#B9FFCA" }, dx = 0.3, dy = -0.7, w = 3, h = 3, twinkle = true },
		paper = { colors = { "#FFFFFF", "#D8E9FF" }, dx = 1.2, dy = -0.5, w = 6, h = 3 },
		sunrays = { colors = { "#FFE68C", "#FFF3C1" }, dx = 0.45, dy = -0.48, w = 6, h = 3, twinkle = true },
		steam = { colors = { "#FFFFFF", "#FFD9BF" }, dx = 0.55, dy = -0.5, w = 10, h = 5 },
		pinkBubbles = { colors = { "#FFF5FC", "#FFB5D6" }, dx = 0.1, dy = -1, w = 5, h = 5 },
		crystals = {
			colors = { "#D2FFFF", "#E8B6FF", "#8FEDE6" },
			dx = 0.5,
			dy = 0.35,
			w = 4,
			h = 7,
			twinkle = true,
		},
		telemetry = { colors = { "#BCF9FF", "#E8DCFF" }, dx = 0.55, dy = 0, w = 4, h = 3, twinkle = true },
		beamMotes = { colors = { "#99FFF3", "#B7E9FF" }, dx = 0.05, dy = -0.9, w = 2, h = 5, twinkle = true },
		rain = { colors = { "#8FB6F3", "#E1D5FF" }, dx = -0.3, dy = 1.3, w = 2, h = 8 },
		staticSparks = { colors = { "#FFE38B", "#FFF7CF" }, dx = 0.5, dy = 0.5, w = 3, h = 4, twinkle = true },
		goldRipples = { colors = { "#FFEAAA", "#FFB372" }, dx = 1, dy = 0, w = 13, h = 2 },
		meteors = { colors = { "#9DF6FF", "#FFFFBA" }, dx = 1.5, dy = -0.45, w = 9, h = 2, twinkle = true },
		prism = {
			colors = { "#E4A4FF", "#9CFFEA", "#FFF18E", "#FFB2CD" },
			dx = 0.6,
			dy = -0.24,
			w = 4,
			h = 4,
			twinkle = true,
		},
	}

-- Every scene has its own moving detail layer.
local BANNER_MOTIFS: { [string]: { string } } = {
	Capybara = { "leaves", "mist", "sparkle" },
	Krill = { "bubbles", "glints" },
	SkyFrog = { "ripples", "drops" },
	Snail = { "spirals", "dew" },
	Ladybug = { "pollen", "leaves" },
	Squirrel = { "autumn", "acorns" },
	FlyingSquirrel = { "autumn", "leaves" },
	Bumblebee = { "honeydrip", "pollen" },
	Balloon = { "clouds", "sparkle" },
	Monarch = { "pollen", "petals" },
	MossTurtle = { "spores", "leaves" },
	Macaw = { "feathers", "leaves" },
	HotAirBalloon = { "clouds", "sparkle" },
	Dragonfly = { "glints", "sparkle" },
	PaperPlane = { "wind", "paper" },
	Owl = { "stars", "owlfeather" },
	NimbusAlpaca = { "clouds", "mist" },
	GoldenEagle = { "sunrays", "pollen" },
	Stork = { "clouds", "owlfeather" },
	Airship = { "steam", "clouds" },
	JellyPuff = { "bubbles", "sparkle" },
	Axolotl = { "bubbles", "pinkBubbles" },
	CloudShiba = { "clouds", "wind" },
	PrismOwl = { "crystals", "sparkle" },
	Satellite = { "stars", "telemetry" },
	Thundercloud = { "rain", "staticSparks" },
	FlyingSaucer = { "stars", "beamMotes" },
	Albatross = { "wind", "glints" },
	SolarKoi = { "sunrays", "goldRipples" },
	Phoenix = { "flames", "sunrays" },
	SkyWhale = { "stars", "mist" },
	SkyDragon = { "goldRipples", "spores" },
	CometGecko = { "stars", "meteors" },
	VoidCore = { "blackhole", "stars" },
	MoonFisher = { "stars", "sparkle" },
	BoneDragon = { "wisps", "sparkle" },
	StarAngler = { "stars", "glints" },
	RedBalloon = { "clouds", "sparkle" },
	NoillirkPrime = { "prism", "meteors" },
	AstralSovereign = { "stars", "prism" },
	TungTungSahur = { "notes" },
}

local Banner = {}

-- Pixel positions keep constellation lines aligned as the banner changes width.
local function drawConstellation(
	art: Frame,
	particles: { Particle },
	x: number,
	points: { Vector2 },
	tint: string
)
	local sky = Screen.frame(art, { Position = UDim2.fromScale(x, 0), Size = UDim2.fromOffset(110, 44) })
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local mid, delta = (a + b) / 2, b - a
		local line = makeBox(
			sky,
			UDim2.fromOffset(mid.X, mid.Y),
			UDim2.fromOffset(delta.Magnitude, 1),
			Color3.fromHex(tint),
			0.35,
			nil,
			1
		)
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Rotation = math.deg(math.atan2(delta.Y, delta.X))
	end
	for _, point in points do
		local star = makeBox(
			sky,
			UDim2.fromOffset(point.X, point.Y),
			UDim2.fromOffset(4, 4),
			Color3.fromHex("#FFF6C2"),
			0,
			0.5,
			1
		)
		star.AnchorPoint = Vector2.new(0.5, 0.5)
		table.insert(particles, {
			frame = star,
			seed = Vector2.new(0, 0),
			dx = 0,
			dy = 0,
			baseH = 4,
			fixed = true,
		})
	end
end

function Banner.create(parent: Instance, mascotId: string, name: string, props: { [string]: any }?): Frame
	local def = Catalog.mascot(mascotId)
	local rank = Catalog.rank(def.rarity)
	local values: { [string]: any } = { Name = "Banner", Size = UDim2.new(1, 0, 0, 44) }
	for key, value in (props or {}) :: { [string]: any } do
		values[key] = value
	end
	local tierColor = Catalog.color(def.rarity)
	local plate = Screen.panel(parent, values, tierColor)
	plate.ClipsDescendants = true
	plate.BackgroundColor3 = Color3.new(1, 1, 1)

	local backdrop = BACKDROPS[def.id] or BACKDROPS.Capybara
	local leftCol, midCol, rightCol =
		Color3.fromHex(backdrop[1]), Color3.fromHex(backdrop[2]), Color3.fromHex(backdrop[3])

	Ui.make("UIGradient", {
		Rotation = 0,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, leftCol),
			ColorSequenceKeypoint.new(0.52, midCol),
			ColorSequenceKeypoint.new(1, rightCol),
		}),
		Parent = plate,
	})
	local stroke = plate:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Thickness = if rank >= 5 then 3 else 2
		if Catalog.prismatic(def.rarity) then
			stroke.Color = Color3.new(1, 1, 1)
			Ui.make("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromHex("#FF98DC")),
					ColorSequenceKeypoint.new(0.5, Color3.fromHex("#FFF194")),
					ColorSequenceKeypoint.new(1, Color3.fromHex("#89F5F2")),
				}),
				Parent = stroke,
			})
		end
	end

	local art = Screen.frame(plate, { Name = "Art", Size = UDim2.fromScale(1, 1), ZIndex = 1 })
	local particles: { Particle } = {}
	local rngSeed = rank
	for index = 1, #def.id do
		rngSeed += index * string.byte(def.id, index)
	end
	local rng = Random.new(rngSeed)

	for _, shape in SCENES[def.id] or SCENES.Capybara do
		local x, y, w, h, hex, alpha, round, rot, wobble, bob =
			shape[1],
			shape[2],
			shape[3],
			shape[4],
			shape[5],
			shape[6],
			shape[7],
			shape[8],
			shape[9],
			shape[10]
		local piece = makeBox(
			art,
			UDim2.fromScale(x, y),
			UDim2.fromOffset(w, h),
			Color3.fromHex(hex),
			alpha,
			if round and round > 0 then round else nil,
			1
		)
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		if shape[11] then
			-- Outline-only shape (honeycomb cells, bubble rings): no fill.
			piece.BackgroundTransparency = 1
			Ui.stroke(Color3.fromHex(shape[11]), 1.5).Parent = piece
		end
		piece.Rotation = rot or 0
		if (wobble and wobble ~= 0) or bob then
			table.insert(particles, {
				frame = piece,
				seed = Vector2.new(x, y),
				dx = 0,
				dy = 0,
				baseH = h,
				wobble = if wobble and wobble ~= 0 then wobble else nil,
				rotation = rot,
				bob = bob,
			})
		end
	end

	if def.id == "Phoenix" then
		-- Blazing fire waves across the bottom & right + rising glowing embers.
		local flamePalette = {
			Color3.fromHex("#FF4D8D"),
			Color3.fromHex("#F06A2A"),
			Color3.fromHex("#FFD15A"),
			Color3.fromHex("#FFF6C2"),
		}
		for i = 1, 22 do
			local x = (i - 1) / 21
			local baseH = 12 + (i % 4) * 5
			local flame = makeBox(
				art,
				UDim2.fromScale(x, 0.88),
				UDim2.fromOffset(14, baseH + 6),
				flamePalette[i % #flamePalette + 1],
				0.22,
				0.5,
				1
			)
			flame.AnchorPoint = Vector2.new(0.5, 0.5)
			Ui.make("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new(Color3.fromHex("#FFF6C2"), flamePalette[i % #flamePalette + 1]),
				Transparency = NumberSequence.new(0.5, 0),
				Parent = flame,
			})
			table.insert(particles, {
				frame = flame,
				seed = Vector2.new(x, 0.88),
				dx = 0,
				dy = 0,
				baseH = baseH,
				pulse = true,
			})
		end
		for i = 1, 16 do
			local sz = 3 + (i % 3) * 2
			local ember = makeBox(
				art,
				UDim2.fromScale(0, 0),
				UDim2.fromOffset(sz, sz),
				flamePalette[i % #flamePalette + 1],
				0.15,
				nil,
				1
			)
			local seed = Vector2.new(rng:NextNumber(), rng:NextNumber())
			ember.Position = UDim2.fromScale(seed.X, seed.Y)
			table.insert(
				particles,
				{ frame = ember, seed = seed, dx = 0.2, dy = -1.4, twinkle = true, sway = true, baseH = sz }
			)
		end
	elseif def.id == "VoidCore" then
		-- Illustrated glowing orange-gold accretion disk & dark event horizon + twinkling starfield.
		local glow = makeBox(
			art,
			UDim2.fromScale(0.68, 0.5),
			UDim2.fromOffset(78, 34),
			Color3.fromHex("#FF6B2B"),
			0.52,
			0.5,
			1
		)
		glow.AnchorPoint = Vector2.new(0.5, 0.5)
		glow.Rotation = -14
		local disk = makeBox(
			art,
			UDim2.fromScale(0.68, 0.5),
			UDim2.fromOffset(64, 20),
			Color3.fromHex("#FFB347"),
			0.2,
			0.5,
			1
		)
		disk.AnchorPoint = Vector2.new(0.5, 0.5)
		disk.Rotation = -14
		Ui.stroke(Color3.fromHex("#FFE799"), 2).Parent = disk
		local horizon = makeBox(
			art,
			UDim2.fromScale(0.68, 0.5),
			UDim2.fromOffset(32, 32),
			Color3.fromHex("#05040C"),
			0.05,
			0.5,
			2
		)
		horizon.AnchorPoint = Vector2.new(0.5, 0.5)
		Ui.stroke(Color3.fromHex("#FFD15A"), 2).Parent = horizon
		for i, size in { Vector2.new(110, 30), Vector2.new(140, 40) } do
			local orbit = makeBox(
				art,
				UDim2.fromScale(0.68, 0.5),
				UDim2.fromOffset(size.X, size.Y),
				Color3.new(),
				1,
				0.5,
				1
			)
			orbit.AnchorPoint = Vector2.new(0.5, 0.5)
			Ui.stroke(Color3.fromHex(if i == 1 then "#FFE799" else "#9E7BFF"), 1).Parent = orbit
			table.insert(particles, {
				frame = orbit,
				seed = Vector2.new(0.68, 0.5),
				dx = 0,
				dy = 0,
				baseH = size.Y,
				wobble = if i == 1 then 10 else -8,
			})
		end
		for i = 1, 20 do
			local sz = if i % 5 == 0 then 4 else 2
			local star = makeBox(
				art,
				UDim2.fromScale(0, 0),
				UDim2.fromOffset(sz, sz),
				Color3.fromHex(if i % 3 == 0 then "#FFE799" else "#B8A6FF"),
				0.2,
				nil,
				1
			)
			local seed = Vector2.new(rng:NextNumber(), rng:NextNumber())
			star.Position = UDim2.fromScale(seed.X, seed.Y)
			table.insert(
				particles,
				{ frame = star, seed = seed, dx = 0.25, dy = 0, twinkle = true, baseH = sz }
			)
		end
	elseif def.id == "RedBalloon" then
		-- Floating glossy red balloons with highlights & strings across the banner.
		for i = 1, 11 do
			local w, h = 10 + (i % 3) * 3, 12 + (i % 3) * 4
			local wrap = Screen.frame(art, { Size = UDim2.fromOffset(w, h + 8), ZIndex = 1 })
			local bulb = makeBox(
				wrap,
				UDim2.fromOffset(0, 0),
				UDim2.fromOffset(w, h),
				if i % 2 == 0 then Color3.fromHex("#C8102E") else Color3.fromHex("#E81E40"),
				0.08,
				0.5,
				1
			)
			Ui.stroke(Color3.fromHex("#7E0A1C"), 1).Parent = bulb
			makeBox(
				bulb,
				UDim2.fromOffset(2, 2),
				UDim2.fromOffset(3, 3),
				Color3.fromHex("#FF9AA8"),
				0.1,
				0.5,
				1
			)
			makeBox(
				wrap,
				UDim2.fromOffset(math.floor(w / 2), h),
				UDim2.fromOffset(1, 7),
				Color3.fromHex("#1F1216"),
				0.3,
				nil,
				1
			)
			local seed = Vector2.new(rng:NextNumber(), rng:NextNumber())
			wrap.Position = UDim2.fromScale(seed.X, seed.Y)
			table.insert(
				particles,
				{ frame = wrap, seed = seed, dx = 0.06, dy = -1.1, sway = true, baseH = h }
			)
		end
	elseif def.id == "BoneDragon" then
		-- Illustrated skeletal rib stripes + rising spectral blue flames across the banner.
		for r = 1, 5 do
			makeBox(
				art,
				UDim2.fromScale(0.56 + r * 0.07, 0.2),
				UDim2.fromOffset(4, 26),
				Color3.fromHex("#EDE6D3"),
				0.72,
				0.3,
				1
			).Rotation =
				16
		end
		for k = 0, 9 do
			local vertebra = makeBox(
				art,
				UDim2.new(0.3 + k * 0.035, 0, 0.5, math.round(math.sin(k * 0.8) * 8)),
				UDim2.fromOffset(7, 5),
				Color3.fromHex("#EDE6D3"),
				0.45,
				0.5,
				1
			)
			vertebra.AnchorPoint = Vector2.new(0.5, 0.5)
		end
		for k = 0, 2 do
			local wingBone = makeBox(
				art,
				UDim2.fromScale(0.42 + k * 0.04, 0.42),
				UDim2.fromOffset(3, 26 - k * 5),
				Color3.fromHex("#BDF7FF"),
				0.5,
				0.5,
				1
			)
			wingBone.AnchorPoint = Vector2.new(0.5, 1)
			wingBone.Rotation = -40 + k * 25
		end
		local skull = Screen.frame(art, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.52, 0.5),
			Size = UDim2.fromOffset(21, 21),
		})
		for row, line in { ".bbbbb.", "bbbbbbb", "bkkbkkb", "bkkbkkb", "bbbkbbb", ".bbbbb.", ".b.b.b." } do
			for col = 1, #line do
				local ch = line:sub(col, col)
				if ch ~= "." then
					makeBox(
						skull,
						UDim2.fromOffset((col - 1) * 3, (row - 1) * 3),
						UDim2.fromOffset(3, 3),
						Color3.fromHex(if ch == "k" then "#4DE8FF" else "#EDE6D3"),
						if ch == "k" then 0 else 0.25,
						nil,
						1
					)
				end
			end
		end
		local blueFlames = { Color3.fromHex("#4DE8FF"), Color3.fromHex("#9CF6FF"), Color3.fromHex("#2B7CFF") }
		for i = 1, 18 do
			local w, h = 4 + (i % 3) * 2, 7 + (i % 4) * 3
			local flame = makeBox(
				art,
				UDim2.fromScale(0, 0),
				UDim2.fromOffset(w, h),
				blueFlames[i % #blueFlames + 1],
				0.18,
				0.3,
				1
			)
			local seed = Vector2.new(rng:NextNumber(), rng:NextNumber())
			flame.Position = UDim2.fromScale(seed.X, seed.Y)
			table.insert(
				particles,
				{ frame = flame, seed = seed, dx = 0.08, dy = -1.2, twinkle = true, sway = true, baseH = h }
			)
		end
		-- Floating soul wisps: glowing rings drifting slowly upward with a sway.
		for _ = 1, 8 do
			local wisp = makeBox(
				art,
				UDim2.fromScale(0, 0),
				UDim2.fromOffset(5, 5),
				Color3.fromHex("#BDF7FF"),
				0.35,
				0.5,
				1
			)
			Ui.stroke(Color3.fromHex("#4DE8FF"), 1).Parent = wisp
			local seed = Vector2.new(rng:NextNumber(), rng:NextNumber())
			wisp.Position = UDim2.fromScale(seed.X, seed.Y)
			table.insert(
				particles,
				{ frame = wisp, seed = seed, dx = 0.05, dy = -0.5, twinkle = true, sway = true, baseH = 5 }
			)
		end
	elseif def.id == "MoonFisher" then
		-- Crescent moon silhouette + twinkling starfield.
		local moon = makeBox(
			art,
			UDim2.fromScale(0.76, 0.5),
			UDim2.fromOffset(26, 26),
			Color3.fromHex("#F4E7A1"),
			0.18,
			0.5,
			1
		)
		moon.AnchorPoint = Vector2.new(0.5, 0.5)
		local cutout = makeBox(moon, UDim2.fromOffset(8, -2), UDim2.fromOffset(22, 22), rightCol, 0, 0.5, 1)
		cutout.ZIndex = 1
		for i = 1, 18 do
			local sz = if i % 4 == 0 then 4 else 2
			local star = makeBox(
				art,
				UDim2.fromScale(0, 0),
				UDim2.fromOffset(sz, sz),
				Color3.fromHex(if i % 2 == 0 then "#F4E7A1" else "#9FB7FF"),
				0.2,
				nil,
				1
			)
			local seed = Vector2.new(rng:NextNumber(), rng:NextNumber())
			star.Position = UDim2.fromScale(seed.X, seed.Y)
			table.insert(
				particles,
				{ frame = star, seed = seed, dx = 0.15, dy = 0, twinkle = true, baseH = sz }
			)
		end
		drawConstellation(art, particles, 0.46, {
			Vector2.new(6, 30),
			Vector2.new(28, 12),
			Vector2.new(52, 22),
			Vector2.new(76, 8),
			Vector2.new(100, 18),
		}, "#9FB7FF")
		-- Dangling star lantern swinging on a thread from the top edge.
		local lantern = Screen.frame(art, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.9, 0),
			Size = UDim2.fromOffset(12, 34),
		})
		makeBox(
			lantern,
			UDim2.fromOffset(5, 0),
			UDim2.fromOffset(1, 22),
			Color3.fromHex("#E8E4FF"),
			0.3,
			nil,
			1
		)
		local bulb = makeBox(
			lantern,
			UDim2.fromOffset(0, 21),
			UDim2.fromOffset(12, 12),
			Color3.fromHex("#FFE38A"),
			0,
			0.5,
			1
		)
		Ui.stroke(Color3.fromHex("#FFF6C2"), 2).Parent = bulb
		table.insert(particles, {
			frame = lantern,
			seed = Vector2.new(0.9, 0),
			dx = 0,
			dy = 0,
			baseH = 34,
			wobble = 14,
		})
	elseif def.id == "StarAngler" then
		drawConstellation(art, particles, 0.45, {
			Vector2.new(8, 30),
			Vector2.new(25, 16),
			Vector2.new(46, 19),
			Vector2.new(63, 5),
			Vector2.new(87, 13),
		}, "#A0EBF6")
	elseif def.id == "TungTungSahur" then
		for i, look in
			{
				{ color = "#F2D24B", width = 16, height = 7 },
				{ color = "#7FB7E8", width = 16, height = 9 },
				{ color = "#E85A4F", width = 14, height = 8 },
				{ color = "#8E9AA8", width = 16, height = 10 },
			}
		do
			local prop = makeBox(
				art,
				UDim2.fromScale(0, 0),
				UDim2.fromOffset(look.width, look.height),
				Color3.fromHex(look.color),
				0,
				0.5,
				1
			)
			Ui.stroke(Color3.fromHex("#1A1012"), 1).Parent = prop
			makeBox(
				prop,
				UDim2.fromOffset(3, 2),
				UDim2.fromOffset(2, 2),
				Color3.fromHex("#1A1012"),
				0,
				nil,
				1
			)
			makeBox(
				prop,
				UDim2.fromOffset(look.width - 6, 2),
				UDim2.fromOffset(2, 2),
				Color3.fromHex("#1A1012"),
				0,
				nil,
				1
			)
			local seed = Vector2.new(0.4 + i * 0.12, 0.3 + (i % 2) * 0.35)
			prop.Position = UDim2.fromScale(seed.X, seed.Y)
			-- They bob in place and spin, as if just smacked.
			table.insert(
				particles,
				{ frame = prop, seed = seed, dx = 0, dy = 0, baseH = look.height, wobble = 40, bob = 4 }
			)
		end
		for i = 1, 3 do
			local burst = makeBox(
				art,
				UDim2.fromScale(0.5 + i * 0.12, 0.5),
				UDim2.fromOffset(14, 14),
				Color3.new(),
				1,
				0.5,
				1
			)
			burst.AnchorPoint = Vector2.new(0.5, 0.5)
			Ui.stroke(Color3.fromHex("#F2B134"), 1.5).Parent = burst
		end
	end

	do
		local mix = BANNER_MOTIFS[def.id] or BANNER_MOTIFS.Capybara
		local total = if #particles >= 18 then 8 else 10 + rank * 2
		for _, motifName in mix do
			local motif = MOTIF_COLORS[motifName]
			local bubble = motifName == "bubbles" or motifName == "pinkBubbles"
			local isRound = bubble
				or motifName == "spots"
				or motifName == "clouds"
				or motifName == "sparkle"
				or motifName == "pollen"
				or motifName == "mist"
			for i = 1, math.ceil(total / #mix) do
				local bit = makeBox(
					art,
					UDim2.fromScale(0, 0),
					UDim2.fromOffset(motif.w, motif.h),
					Color3.fromHex(motif.colors[i % #motif.colors + 1]),
					0.24,
					if isRound then 0.5 else 0.3,
					1
				)
				if bubble then
					-- Translucent bubbles: a light rim with a see-through middle.
					bit.BackgroundTransparency = 0.7
					Ui.stroke(bit.BackgroundColor3, 1).Parent = bit
				end
				local seed = Vector2.new(rng:NextNumber(), rng:NextNumber())
				bit.Position = UDim2.fromScale(seed.X, seed.Y)
				table.insert(particles, {
					frame = bit,
					seed = seed,
					dx = motif.dx,
					dy = motif.dy,
					twinkle = motif.twinkle,
					baseH = motif.h,
				})
			end
		end
	end

	track({ plate = plate, particles = particles, speed = 0.6 + rank * 0.12, elapsed = 0 })

	local badge = Screen.frame(plate, {
		Name = "Badge",
		Position = UDim2.fromOffset(4, 0),
		Size = UDim2.new(0, 44, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 3,
	})
	local holder =
		Screen.frame(badge, { Position = UDim2.fromScale(0.5, 0.56), Size = UDim2.fromOffset(1, 1) })
	local _, animate = buildMascot(holder, def.id)
	animate(0, "idle")
	Ui.make("UIScale", { Scale = 0.44, Parent = holder })

	-- Reserve a proportional column for the altitude or rarity label on narrow room rows.
	local nameplate = Screen.frame(plate, {
		Name = "Name",
		Position = UDim2.fromOffset(48, 0),
		Size = UDim2.new(0.75, -50, 1, 0),
		ClipsDescendants = true,
		BackgroundTransparency = 1,
		ZIndex = 4,
	})
	local nameColor = tierColor:Lerp(Color3.new(1, 1, 1), 0.5)
	local label = Screen.label(nameplate, name, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 2, 0.5, 0),
		Size = UDim2.new(1, -4, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = nameColor,
		Font = Theme.Title,
		MaxTextSize = 16,
		ZIndex = 4,
	})
	local minNameSize = 12
	local nameSize = label:FindFirstChildOfClass("UITextSizeConstraint")
	if nameSize then
		nameSize.MinTextSize = minNameSize
	end
	-- Roblox couples TextScaled with wrapping and disables it for truncation.
	-- The 20 px label fits one line while scaled. Overflow uses the minimum size and an ellipsis.
	local function fitName()
		local width = label.AbsoluteSize.X
		local textWidth =
			TextService:GetTextSize(label.Text, minNameSize, label.Font, Vector2.new(10000, 10000)).X
		local overflow = width > 0 and textWidth > width
		label.TextSize = minNameSize
		label.TextTruncate = if overflow then Enum.TextTruncate.AtEnd else Enum.TextTruncate.None
		label.TextScaled = not overflow
		label.TextWrapped = not overflow
	end
	label:GetPropertyChangedSignal("Text"):Connect(fitName)
	label:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitName)
	fitName()
	Ui.make("UIStroke", {
		Color = tierColor:Lerp(Color3.fromHex("#101022"), 0.82),
		Thickness = 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		Parent = label,
	})

	local rarity = Screen.label(plate, Catalog.mark(def.rarity), {
		Name = "Rarity",
		Position = UDim2.fromScale(0.75, 0),
		Size = UDim2.new(0.25, -6, 1, 0),
		Font = Theme.Mono,
		TextColor3 = Catalog.color(def.rarity),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Right,
		MaxTextSize = 12,
		ZIndex = 4,
	})
	rarity.TextStrokeTransparency = 0.15
	rarity.TextStrokeColor3 = Color3.fromHex("#070A12")
	return plate
end

return Banner

--!strict
-- Room nameplate: full-bleed animated/illustrated theme art per mascot, clean mascot on the left
-- (no box behind it), and username styled to match the mascot with crisp contrast (no black box).
-- All nameplates share one Heartbeat animator; each removes itself when destroyed.

local RunService = game:GetService("RunService")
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
	bob: number?,
	fixed: boolean?,
}
type Live = { plate: Frame, particles: { Particle }, speed: number }

local live: { Live } = {}
local connection: RBXScriptConnection? = nil
local clock = 0

local function step(dt: number)
	clock += dt
	if Screen.reduceMotion then
		return
	end
	for _, entry in live do
		if not entry.plate.Visible or entry.plate.AbsoluteSize.X <= 0 then
			continue
		end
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
				p.frame.Rotation = math.sin(clock * 1.8 + i * 0.9) * p.wobble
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

-- Bright, themed gradients for the grounded-to-Cloud-Nine set (no dark band behind icon or name);
-- `outline` is the username stroke matched to the mascot.
local BACKDROPS: { [string]: { left: string, mid: string, right: string, text: string, outline: string? } } =
	{
		Capybara = {
			left = "#8FD3E8",
			mid = "#7CC9A0",
			right = "#F7D98A",
			text = "#FFF7E0",
			outline = "#2E6B3A",
		},
		SkyFrog = { left = "#123A3F", mid = "#2E7A6E", right = "#7CC9B5", text = "#E4FFD9" },
		Snail = { left = "#3A2A12", mid = "#7A5A22", right = "#C99A48", text = "#FFF0C8" },
		Ladybug = {
			left = "#A8E07F",
			mid = "#5FB548",
			right = "#FFE8A3",
			text = "#FFFFFF",
			outline = "#B3261E",
		},
		Squirrel = {
			left = "#F2B66B",
			mid = "#D9772F",
			right = "#FFD9A0",
			text = "#FFF4E0",
			outline = "#6B3415",
		},
		Balloon = {
			left = "#9FD8FF",
			mid = "#6FB8F0",
			right = "#DDF1FF",
			text = "#FFFFFF",
			outline = "#1C4E8A",
		},
		Monarch = {
			left = "#FFC9A3",
			mid = "#F2A65A",
			right = "#FFE7C2",
			text = "#FFFFFF",
			outline = "#8A3A10",
		},
		Bumblebee = {
			left = "#FFD45A",
			mid = "#F2B134",
			right = "#FFE9A0",
			text = "#FFFFFF",
			outline = "#6B4A05",
		},
		Owl = { left = "#3B4A8C", mid = "#5464A8", right = "#8C8FD0", text = "#FFE7A8", outline = "#1B2150" },
		PaperPlane = {
			left = "#CFE3FF",
			mid = "#9CC2F0",
			right = "#F4F8FF",
			text = "#FFFFFF",
			outline = "#2A4A7A",
		},
		JellyPuff = {
			left = "#5FB8D9",
			mid = "#7A8FD9",
			right = "#F2A6D9",
			text = "#FFFFFF",
			outline = "#7A2E6E",
		},
		Axolotl = {
			left = "#6FD0D9",
			mid = "#5FB0C9",
			right = "#FFB8CC",
			text = "#FFFFFF",
			outline = "#B3416B",
		},
		Dragonfly = {
			left = "#8FE3D9",
			mid = "#5CC9B5",
			right = "#D9F7B8",
			text = "#FFFFFF",
			outline = "#145A55",
		},
		Macaw = { left = "#102F42", mid = "#1E5B4F", right = "#9E2E2B", text = "#FFF3C4" },
		HotAirBalloon = {
			left = "#FFB38A",
			mid = "#F28A5A",
			right = "#FFE0A8",
			text = "#FFF6E0",
			outline = "#7A2E1E",
		},
		CloudShiba = {
			left = "#A8D4FF",
			mid = "#8EC2F2",
			right = "#FFE9C9",
			text = "#FFFFFF",
			outline = "#8A5A2E",
		},
		Albatross = { left = "#18335C", mid = "#2D5F8F", right = "#4E8EC2", text = "#E8F6FF" },
		Phoenix = { left = "#3B0909", mid = "#B83214", right = "#F58A1F", text = "#FFE89E" },
		MoonFisher = {
			left = "#05081A",
			mid = "#141B4A",
			right = "#24306E",
			text = "#FFE38A",
			outline = "#2A2266",
		},
		BoneDragon = {
			left = "#07111F",
			mid = "#0E253D",
			right = "#153A57",
			text = "#BFF8FF",
			outline = "#0B5A73",
		},
		VoidCore = {
			left = "#060510",
			mid = "#170D36",
			right = "#2A154A",
			text = "#F2E6CC",
			outline = "#B8741A",
		},
		RedBalloon = {
			left = "#5FA8E8",
			mid = "#8CC6F2",
			right = "#DDF0FF",
			text = "#FFFFFF",
			outline = "#C8102E",
		},
		TungTungSahur = {
			left = "#C8642A",
			mid = "#E8A04A",
			right = "#FFE3A8",
			text = "#FFD15A",
			outline = "#5A2A0C",
		},
	}

-- Illustrated scenery per mascot, drawn once beneath the moving motif particles.
-- { x, y (scale, centre-anchored), w, h (px), colour, alpha?, round?, rotation?, wobble?, bob? }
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
	},
	SkyFrog = {
		{ 0.6, 0.95, 40, 12, "#4FA43C", 0, 0.5, 0, 0, 1 },
		{ 0.82, 0.92, 34, 10, "#5FB548", 0, 0.5, 0, 0, 1 },
		{ 0.75, 0.25, 70, 18, "#DCEBEF", 0.4, 0.5 },
		{ 0.9, 0.18, 46, 14, "#FFFFFF", 0.45, 0.5 },
	},
	Snail = {
		{ 0.7, 1.0, 600, 14, "#4F8F2E", 0, 0 },
		{ 0.62, 0.72, 4, 14, "#F2E6C8", 0, 0 },
		{ 0.62, 0.55, 18, 10, "#D8352A", 0, 0.5 },
		{ 0.88, 0.7, 4, 12, "#F2E6C8", 0, 0 },
		{ 0.88, 0.56, 14, 8, "#E9B25A", 0, 0.5 },
		{ 0.78, 0.3, 16, 16, "#F2CF8A", 0.55, 0.5, 0, 25 },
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
	Balloon = {
		-- Open sky: sun with halo and soft drifting clouds.
		{ 0.9, 0.25, 40, 40, "#FFF3B0", 0.5, 0.5 },
		{ 0.9, 0.25, 22, 22, "#FFE38A", 0.05, 0.5 },
		{ 0.58, 0.72, 70, 16, "#FFFFFF", 0.2, 0.5, 0, 0, 1 },
		{ 0.62, 0.62, 36, 14, "#FFFFFF", 0.25, 0.5, 0, 0, 1 },
		{ 0.8, 0.88, 90, 18, "#FFFFFF", 0.25, 0.5, 0, 0, 1 },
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
	},
	Owl = {
		-- Starlit branches: moon with halo, a long branch with a twig and a few leaves.
		{ 0.88, 0.3, 42, 42, "#FFF0B8", 0.7, 0.5 },
		{ 0.88, 0.3, 24, 24, "#FFF0B8", 0, 0.5 },
		{ 0.7, 0.9, 220, 6, "#4A3420", 0, 0, -4 },
		{ 0.6, 0.72, 34, 4, "#4A3420", 0, 0, 25 },
		{ 0.56, 0.6, 8, 5, "#4F8F4A", 0, 0.5, 20, 8 },
		{ 0.76, 0.82, 8, 5, "#4F8F4A", 0, 0.5, -20, 8 },
	},
	PaperPlane = {
		-- Notebook sky: ruled lines, red margin and puffy clouds.
		{ 0.5, 0.25, 2000, 1, "#FFFFFF", 0.4, 0 },
		{ 0.5, 0.5, 2000, 1, "#FFFFFF", 0.4, 0 },
		{ 0.5, 0.75, 2000, 1, "#FFFFFF", 0.4, 0 },
		{ 0.22, 0.5, 2, 200, "#FF8A8A", 0.3, 0 },
		{ 0.7, 0.3, 46, 14, "#FFFFFF", 0.2, 0.5, 0, 0, 1 },
		{ 0.9, 0.75, 56, 16, "#FFFFFF", 0.2, 0.5, 0, 0, 1 },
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
		{ 0.72, 0.35, 12, 12, "#FFFFFF", 0, 0.5, 0, 0, 2, "#FFFFFF" },
		{ 0.86, 0.25, 8, 8, "#FFFFFF", 0, 0.5, 0, 0, 2, "#FFD6E3" },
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
	Macaw = {
		{ 0.62, 0.1, 60, 20, "#2E8A3A", 0.1, 0.5, 30, 6 },
		{ 0.8, 0.0, 70, 22, "#1E6B2B", 0.1, 0.5, -20, 6 },
		{ 0.96, 0.9, 60, 20, "#2E8A3A", 0.1, 0.5, 20, 6 },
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
	CloudShiba = {
		-- Fluffy cloudscape with a soft sun.
		{ 0.92, 0.2, 30, 30, "#FFF3B0", 0.3, 0.5 },
		{ 0.6, 0.95, 90, 24, "#FFFFFF", 0.1, 0.5, 0, 0, 1 },
		{ 0.8, 1.0, 110, 28, "#FFF6E5", 0.15, 0.5, 0, 0, 1 },
		{ 0.95, 0.9, 80, 22, "#FFFFFF", 0.1, 0.5, 0, 0, 1 },
		{ 0.7, 0.35, 50, 14, "#FFFFFF", 0.3, 0.5, 0, 0, 1 },
	},
	Albatross = {
		{ 0.9, 0.3, 24, 24, "#FFF0B8", 0.15, 0.5 },
		{ 0.72, 1.0, 600, 12, "#1E4E7A", 0, 0 },
		{ 0.6, 0.84, 30, 3, "#FFFFFF", 0.3, 0, 0, 0, 1 },
		{ 0.85, 0.86, 26, 3, "#FFFFFF", 0.3, 0, 0, 0, 1 },
	},
	MoonFisher = {
		{ 0.86, 0.5, 120, 40, "#3A4AA0", 0.75, 0.5 },
	},
	BoneDragon = {
		-- Obsidian frame top and bottom.
		{ 0.5, 0.0, 2000, 5, "#1A1A22", 0, 0 },
		{ 0.5, 1.0, 2000, 5, "#1A1A22", 0, 0 },
	},
	VoidCore = {
		{ 0.68, 0.5, 120, 46, "#FFB347", 0.75, 0.5, -14 },
	},
	RedBalloon = {
		{ 0.6, 0.85, 80, 18, "#FFFFFF", 0.1, 0.5, 0, 0, 1 },
		{ 0.85, 0.78, 100, 22, "#FFFFFF", 0.15, 0.5, 0, 0, 1 },
		{ 0.95, 0.25, 60, 14, "#FFFFFF", 0.3, 0.5, 0, 0, 1 },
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
	}

-- Bespoke particle mixes for the Grounded-to-Cloud-Nine banners (otherwise the catalog motif).
local BANNER_MOTIFS: { [string]: { string } } = {
	Capybara = { "leaves", "mist", "sparkle" },
	Ladybug = { "pollen", "petals" },
	Squirrel = { "autumn" },
	Monarch = { "pollen", "petals" },
	Balloon = { "clouds", "sparkle" },
	HotAirBalloon = { "clouds", "sparkle" },
	PaperPlane = { "wind" },
	Bumblebee = { "honeydrip", "pollen" },
	Owl = { "stars", "owlfeather" },
	JellyPuff = { "bubbles", "sparkle" },
	Axolotl = { "bubbles", "sparkle" },
	Dragonfly = { "glints", "sparkle" },
	CloudShiba = { "clouds", "wind" },
}

local Banner = {}

function Banner.create(parent: Instance, mascotId: string, name: string, props: { [string]: any }?): Frame
	local def = Catalog.mascot(mascotId)
	local rank = Catalog.rank(def.rarity)
	local values: { [string]: any } = { Name = "Banner", Size = UDim2.new(1, 0, 0, 44) }
	for key, value in (props or {}) :: { [string]: any } do
		values[key] = value
	end
	local edge = def.color:Lerp(Color3.new(1, 1, 1), if rank >= 5 then 0.35 else 0.15)
	local plate = Screen.panel(parent, values, edge)
	plate.ClipsDescendants = true
	plate.BackgroundColor3 = Color3.new(1, 1, 1)

	local trail = def.trail or { def.color, def.color }
	local backdrop = BACKDROPS[def.id]
	local leftCol = if backdrop
		then Color3.fromHex(backdrop.left)
		else def.color:Lerp(Color3.new(0, 0, 0), 0.58)
	local midCol = if backdrop
		then Color3.fromHex(backdrop.mid)
		else def.color:Lerp(Color3.new(0, 0, 0), 0.34)
	local rightCol = if backdrop
		then Color3.fromHex(backdrop.right)
		else (trail[2] or def.color):Lerp(Color3.new(0, 0, 0), 0.22)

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
	end

	-- Full-banner custom illustrated & animated background art (no opaque boxes behind icon or name).
	local art = Screen.frame(plate, { Name = "Art", Size = UDim2.fromScale(1, 1), ZIndex = 1 })
	local particles: { Particle } = {}
	local rng = Random.new(#def.id * 131 + rank)

	for _, shape in SCENES[def.id] or {} do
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
				UDim2.new(x, -4, 1, -baseH),
				UDim2.fromOffset(14, baseH + 6),
				flamePalette[i % #flamePalette + 1],
				0.22,
				0.25,
				1
			)
			flame.AnchorPoint = Vector2.new(0, 0.5)
			Ui.make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = flame })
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
		-- Fixed-size constellation so its lines keep their angles at every banner width.
		local sky =
			Screen.frame(art, { Position = UDim2.fromScale(0.46, 0), Size = UDim2.fromOffset(110, 44) })
		local points = {
			Vector2.new(6, 30),
			Vector2.new(28, 12),
			Vector2.new(52, 22),
			Vector2.new(76, 8),
			Vector2.new(100, 18),
		}
		for i = 1, #points - 1 do
			local a, b = points[i], points[i + 1]
			local mid, delta = (a + b) / 2, b - a
			local line = makeBox(
				sky,
				UDim2.fromOffset(mid.X, mid.Y),
				UDim2.fromOffset(delta.Magnitude, 1),
				Color3.fromHex("#9FB7FF"),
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
	elseif def.id == "TungTungSahur" then
		for i, look in
			{ { "#F2D24B", 16, 7 }, { "#7FB7E8", 16, 9 }, { "#E85A4F", 14, 8 }, { "#8E9AA8", 16, 10 } }
		do
			local prop = makeBox(
				art,
				UDim2.fromScale(0, 0),
				UDim2.fromOffset(look[2], look[3]),
				Color3.fromHex(look[1]),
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
				UDim2.fromOffset(look[2] - 6, 2),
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
				{ frame = prop, seed = seed, dx = 0, dy = 0, baseH = look[3], wobble = 40, bob = 4 }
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
		local motif = MOTIF_COLORS.notes
		for i = 1, 10 do
			local bit = makeBox(
				art,
				UDim2.fromScale(0, 0),
				UDim2.fromOffset(motif.w, motif.h),
				Color3.fromHex(motif.colors[i % #motif.colors + 1]),
				0.24,
				0.5,
				1
			)
			local seed = Vector2.new(rng:NextNumber(), rng:NextNumber())
			bit.Position = UDim2.fromScale(seed.X, seed.Y)
			table.insert(
				particles,
				{ frame = bit, seed = seed, dx = motif.dx, dy = motif.dy, baseH = motif.h }
			)
		end
	else
		local mix = BANNER_MOTIFS[def.id] or { def.motif or "leaves" }
		local total = 10 + rank * 2
		for _, motifName in mix do
			local motif = MOTIF_COLORS[motifName] or MOTIF_COLORS.leaves
			local isRound = motifName == "bubbles"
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
				if motifName == "bubbles" then
					-- Translucent bubbles: a light rim with a see-through middle.
					bit.BackgroundTransparency = 0.7
					Ui.stroke(Color3.fromHex("#FFFFFF"), 1).Parent = bit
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

	track({ plate = plate, particles = particles, speed = 0.6 + rank * 0.12 })

	-- Clean mascot on the left with NO background box.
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

	-- Clean username directly on the themed art (NO black box behind the name).
	local nameplate = Screen.frame(plate, {
		Name = "Name",
		Position = UDim2.fromOffset(50, 0),
		Size = UDim2.new(1, -140, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 4,
	})
	local nameColor = if backdrop
		then Color3.fromHex(backdrop.text)
		else def.color:Lerp(Color3.new(1, 1, 1), 0.65)
	local label = Screen.label(nameplate, name, {
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = nameColor,
		Font = Theme.Title,
		MaxTextSize = 16,
		ZIndex = 4,
	})
	Ui.make("UIStroke", {
		Color = if backdrop and backdrop.outline
			then Color3.fromHex(backdrop.outline)
			else (if backdrop then Color3.fromHex(backdrop.left) else def.color):Lerp(
				Color3.new(0, 0, 0),
				0.55
			),
		Thickness = if backdrop and backdrop.outline then 2 else 1.6,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		Parent = label,
	})

	local rarity = Screen.label(plate, Catalog.mark(def.rarity), {
		Name = "Rarity",
		Position = UDim2.new(1, -90, 0, 0),
		Size = UDim2.new(0, 84, 1, 0),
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

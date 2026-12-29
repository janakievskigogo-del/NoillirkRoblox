--!strict
-- The crown whoever is first on a TOP 100 board wears. It hangs in the part of the pet its head is drawn in, so it moves
-- and turns with the head. The gems have the colour of the board (Screens/LeaderArt has the same four).

local Players = game:GetService("Players")
local Screen = require(script.Parent.Screen)
local Skin = require(script.Parent.Skin)
local kit = Skin.kit

local ROWS = {
	"b.....b.....b",
	"yy...yyy...oo",
	"hyy.yyyyy.yoo",
	"hyyyyywyyyyyo",
	"hyygyyyyygyyo",
	"hyyyyyyyyyyyo",
	"ooooooooooooo",
}
local GEMS: { [string]: { string } } = {
	rank = { "#f3e2ff", "#a45cf0" },
	time = { "#d8fdff", "#23a9c4" },
	["true"] = { "#ffe0ee", "#ff3d8a" },
	robux = { "#ffffff", "#8b95a9" },
}
-- picture: the board it belongs to.
Skin.register("crown", function(_, _w: number, _h: number, o: any)
	local gem = GEMS[o.picture] or GEMS.rank
	local inks: { [string]: string } =
		{ h = "#fff6c4", y = "#ffd24d", o = "#c67a18", w = "#ffffff", b = gem[1], g = gem[2] }
	local map = {}
	for j, row in ROWS do
		for i = 1, #row do
			local ink = inks[row:sub(i, i)]
			if ink then
				map[kit.key(i - 1, j)] = ink
			end
		end
	end
	kit.blob(map, "#3a1a06")
end, function()
	return 13, 8
end)

-- Where the crown's foot sits on each pet as it is built, and the crown's cell: 13 of them across. The other two are a
-- point in the part it hangs in, where that is not the one right under it: feelers and leaves drawn over the head.
local SPOTS: { [string]: { number } } = {
	Capybara = { 3, -10, 1.5 },
	Krill = { -6, -9, 1.5 },
	SkyFrog = { 0, -3, 1 },
	Snail = { -1, -13, 1.5, -4, -17 },
	Ladybug = { 0, -14, 1.25, -7, -21 },
	Squirrel = { 1, -11, 1.25 },
	Bumblebee = { 25, -4, 1, 28, -8 },
	Balloon = { 0, -45, 2 },
	Monarch = { 0, -17, 1, 8, -30 },
	MossTurtle = { -1, -13, 1.75 },
	HotAirBalloon = { 0, -45, 2 },
	Dragonfly = { 20, -4, 1 },
	Owl = { 0, -37, 2.5 },
	NimbusAlpaca = { 14, -12, 1 },
	Macaw = { 7, -28, 1.5 },
	GoldenEagle = { 15, -31, 2 },
	Stork = { 14, -17, 1 },
	Airship = { -7, -39, 2.5 },
	JellyPuff = { 0, -12, 2 },
	Axolotl = { 0, -10, 2 },
	CloudShiba = { 0, -4, 1.25 },
	PrismOwl = { 0, -8, 1.25 },
	Satellite = { 9, -9, 1, 8, -21 },
	Thundercloud = { -1, -15, 1.75 },
	FlyingSaucer = { 0, -19, 1.5 },
	Albatross = { 22, -22, 1.25 },
	SolarKoi = { 4, -10, 1 },
	Phoenix = { 24, -96, 2.5 },
	SkyWhale = { 4, -16, 2 },
	SkyDragon = { 24, -23, 1 },
	CometGecko = { 14, -8, 1 },
	BoneDragon = { 24, -33, 1.25 },
	StarAngler = { 14, -14, 1.25 },
	RedBalloon = { 0, -30, 1.75 },
	MoonFisher = { 13, -20, 1 },
	VoidCore = { 2, -12, 1.75 },
	NoillirkPrime = { 0, -76, 2.5 },
	AstralSovereign = { 40, -37, 2 },
	TungTungSahur = { 0, -15, 2 },
}

local Crown = { spots = SPOTS }

-- Every box a pet is drawn with, at rest: its middle, its axes and its size, as the pet's own frame sees them, and where
-- it stands in its part.
type Visit = (box: Frame, center: Vector2, x: Vector2, y: Vector2, size: Vector2, offset: Vector2) -> ()
local function walk(model: Frame, visit: Visit)
	local function step(frame: Frame, origin: Vector2, around: Vector2, xAxis: Vector2, yAxis: Vector2)
		if not frame.Visible then
			return
		end
		local position, size = frame.Position, frame.Size
		local offset = Vector2.new(
			position.X.Offset + around.X * position.X.Scale,
			position.Y.Offset + around.Y * position.Y.Scale
		)
		local own =
			Vector2.new(size.X.Offset + around.X * size.X.Scale, size.Y.Offset + around.Y * size.Y.Scale)
		local zoom = frame:FindFirstChildOfClass("UIScale")
		local scale = if zoom then zoom.Scale else 1
		local angle = math.rad(frame.Rotation)
		local cos, sin = math.cos(angle), math.sin(angle)
		local x, y = (xAxis * cos + yAxis * sin) * scale, (yAxis * cos - xAxis * sin) * scale
		local pivot = offset + own * (Vector2.new(0.5, 0.5) - frame.AnchorPoint) * scale
		local center = origin + xAxis * pivot.X + yAxis * pivot.Y
		visit(frame, center, x, y, own, offset)
		local corner = center - (x * own.X + y * own.Y) / 2
		for _, child in frame:GetChildren() do
			if child:IsA("Frame") then
				step(child, corner, own, x, y)
			end
		end
	end
	step(model, Vector2.zero, Vector2.one, Vector2.new(1, 0), Vector2.new(0, 1))
end

-- The box around everything a pet shows right now.
function Crown.bounds(model: Frame): Rect
	local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge
	walk(model, function(frame, center, x, y, size)
		if frame.BackgroundTransparency < 0.6 then
			local wide = (math.abs(x.X) * size.X + math.abs(y.X) * size.Y) / 2
			local high = (math.abs(x.Y) * size.X + math.abs(y.Y) * size.Y) / 2
			left, right = math.min(left, center.X - wide), math.max(right, center.X + wide)
			top, bottom = math.min(top, center.Y - high), math.max(bottom, center.Y + high)
		end
	end)
	return if left < right then Rect.new(left, top, right, bottom) else Rect.new(-20, -20, 20, 20)
end

-- The part of a pet that is drawn at `touch` (the smallest box there, or the nearest), where `point` lies in it, and how
-- much bigger than the pet it is drawn.
function Crown.part(model: Frame, point: Vector2, touch: Vector2): (Frame?, Vector2, number)
	local best, least, at = nil :: Frame?, math.huge, Vector2.zero
	local zoom = 1
	walk(model, function(frame, center, x, y, size, offset)
		if frame.BackgroundTransparency > 0.5 then
			return
		end
		local parent = frame.Parent
		if not parent or not parent:IsA("Frame") then
			return
		end
		-- Into the box's own directions; the nearest, smallest box is the head's.
		local long = x.X * x.X + x.Y * x.Y
		if long == 0 then
			return
		end
		local function into(spot: Vector2): Vector2
			local gap = spot - center
			return Vector2.new(gap:Dot(x) / long, gap:Dot(y) / long)
		end
		local near = into(touch)
		local out = math.max(0, math.abs(near.X) - size.X / 2) + math.max(0, math.abs(near.Y) - size.Y / 2)
		local cost = out + size.X * size.Y * 1e-5
		if cost < least then
			-- A box drawn turned inside its part would turn the crown too: those parts are never heads.
			least, best, zoom = cost, parent, math.sqrt(long)
			at = into(point) + size / 2 + offset - size * frame.AnchorPoint
		end
	end)
	return best, at, zoom
end

-- The top of a pet's head and a point in the part it belongs to. nil for the eggs, which have no head yet.
function Crown.spot(id: string): (Vector2?, Vector2)
	local spot = SPOTS[id]
	if not spot then
		return nil, Vector2.zero
	end
	local foot = Vector2.new(spot[1], spot[2])
	return foot, if spot[4] then Vector2.new(spot[4], spot[5]) else foot + Vector2.new(0, 3)
end

-- Marks the crown's place on a pet that was just built, or was moved by `shift` since. nil for the eggs.
function Crown.anchor(model: Frame, id: string, shift: Vector2?): Frame?
	local foot, touch = Crown.spot(id)
	if not foot then
		return nil
	end
	if shift then
		foot, touch = foot + shift, touch + shift
	end
	local best, at, zoom = Crown.part(model, foot, touch)
	if not best then
		return nil
	end
	local anchor = Screen.frame(best, {
		Name = "CrownAnchor",
		Position = UDim2.fromOffset(at.X, at.Y),
		Size = UDim2.fromOffset(1, 1),
		ZIndex = 60,
	})
	anchor:SetAttribute("Cell", SPOTS[id][3])
	anchor:SetAttribute("Zoom", zoom) -- of the part it hangs in
	return anchor
end

-- A crown with the middle of its foot on a point. Offsets are whole numbers, so it is drawn at two a cell and scaled.
function Crown.draw(parent: Instance, board: string, x: number, foot: number, cell: number): Frame
	local root = Screen.frame(parent, {
		Name = "Crown",
		Position = UDim2.fromOffset(math.round(x), math.round(foot)),
		Size = UDim2.fromOffset(1, 1),
		ZIndex = 60,
	})
	local zoom = Instance.new("UIScale")
	zoom.Scale = cell / 2
	zoom.Parent = root
	for i, r in Skin.art("crown", "forest", 13, 8, { picture = board }) do
		Screen.frame(root, {
			Name = "Px",
			Position = UDim2.fromOffset(r.x * 2 - 13, r.y * 2 - 16),
			Size = UDim2.fromOffset(r.w * 2, r.h * 2),
			BackgroundColor3 = r.color,
			BackgroundTransparency = 0,
			ZIndex = i,
		})
	end
	return root
end

-- Puts the crown of a board on a marked pet, or takes it off.
function Crown.wear(anchor: Frame?, board: string?)
	if not anchor then
		return
	end
	local old = anchor:FindFirstChild("Crown")
	if old then
		old:Destroy()
	end
	if board then
		Crown.draw(anchor, board, 0, 0, anchor:GetAttribute("Cell") or 1.5)
	end
end

-- The board a player in this server is first on; the server marks them (TopService).
function Crown.of(userId: number): string?
	local player = Players:GetPlayerByUserId(userId)
	local board = player and player:GetAttribute("Crown")
	return if type(board) == "string" and GEMS[board] then board else nil
end

return Crown

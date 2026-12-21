--!strict
-- Phoenix: a pixel rig rebuilt cell by cell from the Phoenix reference sheet at half resolution (one art cell is a
-- 2x2 block of reference pixels, 6 screen px), with the sky-blue backdrop stripped. Two poses share one scale: the
-- IDLE hover (wings spread, three plumes curling below) and the CLIMB soar (wings raised in a V, plumes streaming
-- down-left), so the climb never resizes the bird.
--
-- Each art row (or column, whichever needs fewer) is ONE frame whose UIGradient carries up to ten hard-edged colour
-- runs plus the transparent gaps between them. Both poses share one pool of these strips, re-skinned on a pose swap,
-- so the whole rig (strips, joints, blink lid and ember pool) stays under 160 GuiObjects. Joints: the head; the near
-- (left) and far (right) inner wings, each carrying its outer wingtip on a wrist hinge; three tail plumes. There is
-- no RunService loop here: Mascot, Preview and the Shop drive animate(), and a still render (dt 0) parks every joint,
-- opens the eye and puts the embers away.
local Pixel = require(script.Parent.Pixel)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)

type Part = { x: number, y: number, rows: { string } }
type Pose = {
	parts: { [string]: Part },
	pivots: { [string]: Vector2 },
	tips: { [string]: Vector2 },
	eye: Vector2,
}

local CELL = 3 -- model px per art cell; the model's UIScale doubles it
local SCALE = 2
local CLEAR = "."
local PALETTE: { [string]: Color3 } = {
	o = Color3.fromHex("#1A0A0A"), -- outline
	d = Color3.fromHex("#A3141B"), -- crimson shadow
	r = Color3.fromHex("#D92027"), -- crimson
	h = Color3.fromHex("#F23D3D"), -- crimson highlight
	c = Color3.fromHex("#C9182B"), -- wing coverts
	e = Color3.fromHex("#E8481C"), -- ember red
	f = Color3.fromHex("#FF6B1A"), -- flame orange
	g = Color3.fromHex("#FF8C1A"), -- crest and plume orange
	a = Color3.fromHex("#FF9F1C"), -- chest amber
	y = Color3.fromHex("#FFD426"), -- gold
	p = Color3.fromHex("#FFE680"), -- pale gold
	w = Color3.fromHex("#FFFFFF"), -- eye white
	k = Color3.fromHex("#111111"), -- pupil
	b = Color3.fromHex("#E09F14"), -- beak shade
}

-- Art: x, y are the part's top-left cell relative to the model origin (the body's centre), rows are its cells (one
-- character per cell, "." clear). Pivots, wingtip/plume tips and the eye (top-left of its 3x2 white-and-pupil block)
-- are in the same cells. Parts tuck their hidden edges under the part in front so a turning joint never opens a gap.
local IDLE: Pose = {
	parts = {
		RO = { x = 13, y = -7, rows = {
			"...c",
			"..cco",
			".cccco",
			".ccccco",
			".cccdcco",
			".dddeccco",
			".fffefcccoo",
			".gggfdffccco",
			"fffeggoefffco",
			"fffdeggooooo",
			"eeefofggo",
			"..ofooooo",
			"...o",
		} },
		RI = { x = 5, y = -9, rows = {
			".......oo",
			"......offoo",
			".....occccfo",
			"ddoooccccccf",
			"ddddcccdddd",
			"ddddddddddd",
			"ddooddddcdd",
			"ddodddddccd",
			"ddoddddddee",
			"ddodddedeee",
			"ddoeeeeeee",
			"ddoeeeeeee",
			"ddooofoeeo",
			".....o.oo",
		} },
		P3 = { x = -4, y = 6, rows = {
			".oo",
			"oeeo",
			"oeo",
			"oeo",
			"oeo",
			"oeeo",
			"oefo.....oooo",
			"oeffo..ooyyyyoo",
			"oeffooogyyyyyayo",
			".oeggggggaoooyyyo",
			"..ooggggoo...ooyo",
			"....oooo.......o",
		} },
		P2 = { x = -12, y = 6, rows = {
			"....oo.oo",
			"...ofeoeeo",
			"...ofeoeeo",
			"..ofeooeeo",
			"..ofeooefo",
			".ofeo.oefo",
			".ofeo.oefo",
			"ofeo..oego",
			"ofeo..oego",
			"ogeo..oggo",
			"oggo..oggo",
			"oggo..ogggoooo",
			"ogggooooggyyyyo",
			".oayggyyyyyyyyyo",
			"..oyyyyyaaaooyyyo",
			"...oooooooo..oyyo",
			"..............oyo",
			"...............o",
		} },
		P1 = { x = -19, y = 6, rows = {
			".........oo",
			"........ofeo",
			".......offeo",
			".....oogffeo",
			"....oygffoo",
			"...oygeoo",
			"..oyggo",
			".oyago",
			"oygao",
			"oyygo",
			"oyyyo",
			".oyyo",
			"..oyyo",
			"...oo",
		} },
		B = { x = -8, y = -9, rows = {
			".......ddrrddd",
			"......dddrrdddd",
			"......dodrrddo",
			".....dddrrrrddo",
			".....rrrrrrrrrr",
			".....rrrrrrrrrr",
			".....rrrrrryrra",
			".....rrrrrayyaa",
			".....rrrrfayyaa",
			".....rrrffaaaaa",
			".....rrrfffaaag",
			"....drrrffffaff",
			"..dddrrrrfffffo",
			".ddddrrrrffffo",
			".dddrrrdddeeo",
			"odddrrrddddo",
			"oddddrrddddo",
		} },
		LO = { x = -25, y = -5, rows = {
			"........o",
			".......offf",
			".....ooccddd",
			"....ogcccfff",
			"..oofccffffff",
			"oocccffefffff",
			"ocfffooggaaaaa",
			"ooooooggaaaaaaa",
			"...odgaaooaaoggg",
			"...oaaoooyao.oo",
			"....oo..ooo",
		} },
		LI = { x = -16, y = -10, rows = {
			"......ooo",
			"....oofffo",
			"...offcccfo",
			"..ofcccccco...o",
			".ffcccddcccoooo",
			".cccdddddcccccc",
			"ccddccddddccccc",
			".ddccdccddddccc",
			".eeddccdccddddd",
			"..eeeeedcdcdddd",
			"..deeeeddcddddd",
			"...faeeeeeeeddd",
			"....dfeeeeedddd",
			".....foffodddd",
			".......ooodd",
			".........o",
		} },
		H = { x = -8, y = -22, rows = {
			"...oo...o",
			"..opo..opo",
			"..oypo.oyo",
			"o..ogyooayo",
			"opo.ogyyogyyo",
			"oypooogyyhhaao",
			".oayyyyyahhrrgo",
			"..ogafgerhhrrrro",
			"...ooofordoorrrfo",
			".ogggforrrwwkrryo",
			"..oeeodrrrwwkdeypo",
			"...ooodrrrrrdyaaypo",
			".....oddrrrroooooyo",
			"......odrrdddbbboyo",
			"......oorrdddooo.o",
		} },
	},
	pivots = {
		H = Vector2.new(2, -8.5),
		LI = Vector2.new(-4.5, -5.5),
		LO = Vector2.new(-16, -3.5),
		RI = Vector2.new(7, -5),
		RO = Vector2.new(15.5, -4),
		P1 = Vector2.new(-9, 7.5),
		P2 = Vector2.new(-6, 8),
		P3 = Vector2.new(-2.5, 7.5),
	},
	tips = {
		LO = Vector2.new(-23.5, 1.5),
		RO = Vector2.new(24.5, 1.5),
		P1 = Vector2.new(-15.5, 18.5),
		P2 = Vector2.new(3.5, 22.5),
		P3 = Vector2.new(11.5, 16.5),
	},
	eye = Vector2.new(2, -13),
}
local CLIMB: Pose = {
	parts = {
		RO = { x = 14, y = -22, rows = {
			".......oo",
			".......oyo",
			"......opgo",
			"......oafo",
			".....opaooo",
			"....opadoyo",
			"...oopaopfo",
			"..ooygeggfo",
			"gggdaegggo",
			".ggdyyggooo",
			"..gdyygaaao",
			".....yga",
		} },
		RI = { x = 4, y = -15, rows = {
			".........dd",
			"........ddoo",
			"........ddoccde",
			"...dd....ccccdfffc",
			"..dddd..occcddffda",
			".dddo...ocddddeeee",
			"ddddo..occdddeeeeo",
			"ddddo.occddddeeee",
			"cccdooccddddeeeee",
			"ccccodcddddeeeeeo",
			"cccccddddddeeeeo",
			"cccccoddddeeeeg",
			"cccaaddddeeeooo",
			"aaaaaddeeeeefo",
			"aaaafcceeeooo",
			".aaafcceee",
			"..aafcceee",
		} },
		P3 = { x = -19, y = 8, rows = {
			"...........oo.oo",
			"..........oeeoeeo",
			"..........oeeoeeo",
			"..........oeeoefo",
			".........offocgo",
			".........ogfofgo",
			"........oggfofgo",
			"........ogfoofgo",
			".......ogagooggo",
			"......ogygo.oggo",
			"....ooyygo.oggo",
			"..ooyyyyo.oggo",
			".oyyyyyo...oo",
			"oyyyooo",
			".ooo",
		} },
		P2 = { x = -26, y = 8, rows = {
			"...............oo",
			"..............oeeo",
			"..............ogeeo",
			"............oogeeo",
			"........ooooggego",
			"......ooyyggggggo",
			"....ooyyyygaggoo",
			"...oyyyygaaaao",
			"..oyyyyyaoooo",
			".oyyyyooo",
			".oyooo",
			"oyo",
			".o",
		} },
		P1 = { x = -22, y = 6, rows = {
			"....oooo....oo",
			"..ooyyyyooooffo",
			".oyyyyyyyygfeeo",
			"oyyyyggggggfeo",
			"oyooooooooooo",
			".o",
		} },
		B = { x = -10, y = -12, rows = {
			".......ddddddrrdd",
			"......dddddddrrddd",
			".......ooooodrrdd",
			"...........odrrd",
			"..........oddrrr",
			".......ddoodrrrr",
			"........ddddrrrr",
			".........rrrrrrr",
			".........rrrrrar",
			".........rrrraaa",
			".........rrrraaa",
			"........rrrrfaaa",
			"........rrrrffaaaafreeoe",
			"....dddrrrrffffafforoeoo",
			"...ddddrrrrfffffffoo.o",
			"....oddrrrrrfffffo",
			"....oddrrrdrrfffo",
			"...odddrrrddddoo",
			"oooddddrrrddddo",
			"feeddddddooddo",
			"eeeeeeoeo.odo",
			"oeeeeeeo...o",
		} },
		LO = { x = -25, y = -23, rows = {
			"...oo",
			"..oppo",
			"..oappo",
			"...oappo",
			".oooeapoo",
			"oapoofapoo",
			"ofapoogappooo",
			".ogaypoaappdfo",
			"..ofaapdfaaddfo",
			"..oofaaaafdcdccc",
			".oyooogaaafcccc",
			".oayapodffdddd",
			"..ofaaaaefdccc",
			"...offfaaafff",
			"...dfffaaaff",
			"...dfffaaaf",
		} },
		LI = { x = -22, y = -14, rows = {
			"...........coo",
			"..........dccfo",
			".........dcddcco",
			".........cccdcco",
			"........dcccddcgo",
			"ooooccceddcccddco",
			"oaaafffeddccdddccoo",
			".ogfffffeeddcdddcccoo",
			"..ooooceeedccdddoccccc",
			"...oaaaaffedddddddccccc",
			"...oaaafeeeedddddddodcc",
			"....ooooggeeeeddddddddc",
			".....offggggeeedddddddc",
			"......ooooggeffeeccddd",
			".........oeeefeeeecddd",
			"..........ooeeeeoodddc",
			"............ooooooddcc",
		} },
		H = { x = -7, y = -19, rows = {
			"....o",
			"...opooooooooooo",
			"...oyypppygghhrroooo",
			"oo..oaaafyrooorrppyyo",
			"oyoooooyarrwwkreyaaypo",
			".oypppygdrrwwkdaooooy",
			"..ogggoderrrrrdobbboy",
			"...ooogeorrrrrrdooo.o",
			"...oggeoddrrrrddo",
		} },
	},
	pivots = {
		H = Vector2.new(3.5, -10.5),
		LI = Vector2.new(-3, -6.5),
		LO = Vector2.new(-14, -13),
		RI = Vector2.new(7, -7),
		RO = Vector2.new(17.5, -12.5),
		P1 = Vector2.new(-9, 8.5),
		P2 = Vector2.new(-9.5, 10),
		P3 = Vector2.new(-6, 10),
	},
	tips = {
		LO = Vector2.new(-21.5, -21.5),
		RO = Vector2.new(22.5, -20.5),
		P1 = Vector2.new(-20.5, 10.5),
		P2 = Vector2.new(-24.5, 19.5),
		P3 = Vector2.new(-17.5, 21.5),
	},
	eye = Vector2.new(4, -15),
}

-- Back to front: the far (right) wing and the plumes tuck behind the body; the near (left) wing and the head overlap
-- it. "B" draws straight into the model; every other part is a hinged joint.
local ORDER = { "RO", "RI", "P3", "P2", "P1", "B", "LO", "LI", "H" }
-- Each outer wingtip hangs inside its inner wing, so it follows the shoulder and only adds its own lag.
local HOST: { [string]: string } = { RO = "RI", LO = "LI" }
local NAMES: { [string]: string } = {
	RI = "RightWing",
	RO = "RightWingtip",
	P3 = "TailPlume3",
	P2 = "TailPlume2",
	P1 = "TailPlume1",
	LI = "LeftWing",
	LO = "LeftWingtip",
	H = "Head",
}
-- Stacking among the model's children; the embers drift behind the whole bird. Inside a joint the strips draw at 2,
-- over a nested wingtip (1) and under the blink lid (3).
local LAYER: { [string]: number } = { Embers = 1, RI = 2, P3 = 3, P2 = 4, P1 = 5, B = 6, LI = 7, H = 8 }

type Strip = {
	position: Vector2,
	size: Vector2,
	rotation: number,
	color: ColorSequence,
	alpha: NumberSequence,
}

-- Splits a line of cells into strips of at most ten opaque colour runs and ten opacity runs (a gradient holds twenty
-- keys). Gaps borrow the colour before them, so only real colour changes spend keys.
local function spans(cells: { string }): { { number } }
	local out: { { number } } = {}
	local last = #cells
	while last > 0 and cells[last] == CLEAR do
		last -= 1
	end
	local first = 1
	while first <= last and cells[first] == CLEAR do
		first += 1
	end
	while first <= last do
		local colors, opacities = 0, 0
		local color: string? = nil
		local opaque: boolean? = nil
		local stop = first
		while stop <= last do
			local cell = cells[stop]
			local solid = cell ~= CLEAR
			local nextColors = colors + (if solid and cell ~= color then 1 else 0)
			local nextOpacities = opacities + (if solid ~= opaque then 1 else 0)
			if nextColors > 10 or nextOpacities > 10 then
				break
			end
			colors, opacities = nextColors, nextOpacities
			if solid then
				color = cell
			end
			opaque = solid
			stop += 1
		end
		local finish = stop - 1
		while cells[finish] == CLEAR do
			finish -= 1
		end
		table.insert(out, { first, finish })
		first = stop
		while first <= last and cells[first] == CLEAR do
			first += 1
		end
	end
	return out
end

-- Hard-edged colour and opacity keys for cells first..finish of a line.
local function gradient(cells: { string }, first: number, finish: number): (ColorSequence, NumberSequence)
	local width = finish - first + 1
	local current = cells[first]
	local colors = { ColorSequenceKeypoint.new(0, PALETTE[current]) }
	local alphas = { NumberSequenceKeypoint.new(0, 0) }
	local solid = true
	for i = first + 1, finish do
		local cell = cells[i]
		local at = (i - first) / width
		local isSolid = cell ~= CLEAR
		if isSolid and cell ~= current then
			table.insert(colors, ColorSequenceKeypoint.new(at - 0.001, PALETTE[current]))
			table.insert(colors, ColorSequenceKeypoint.new(at, PALETTE[cell]))
			current = cell
		end
		if isSolid ~= solid then
			table.insert(alphas, NumberSequenceKeypoint.new(at - 0.001, if solid then 0 else 1))
			table.insert(alphas, NumberSequenceKeypoint.new(at, if isSolid then 0 else 1))
			solid = isSolid
		end
	end
	table.insert(colors, ColorSequenceKeypoint.new(1, PALETTE[current]))
	table.insert(alphas, NumberSequenceKeypoint.new(1, 0))
	return ColorSequence.new(colors), NumberSequence.new(alphas)
end

-- A part's strips, by row or by column (whichever needs fewer frames), placed relative to its joint's pivot.
local function partStrips(part: Part, pivot: Vector2): { Strip }
	local height, width = #part.rows, 0
	for _, row in part.rows do
		width = math.max(width, #row)
	end
	local function line(byRow: boolean, index: number): { string }
		local cells: { string } = table.create(if byRow then width else height, CLEAR)
		if byRow then
			local row = part.rows[index]
			for c = 1, #row do
				cells[c] = row:sub(c, c)
			end
		else
			for r, row in part.rows do
				if index <= #row then
					cells[r] = row:sub(index, index)
				end
			end
		end
		return cells
	end
	local rows, columns = 0, 0
	for r = 1, height do
		rows += #spans(line(true, r))
	end
	for c = 1, width do
		columns += #spans(line(false, c))
	end
	local byRow = rows <= columns
	local out: { Strip } = {}
	for index = 1, if byRow then height else width do
		local cells = line(byRow, index)
		for _, span in spans(cells) do
			local first, finish = span[1], span[2]
			local color, alpha = gradient(cells, first, finish)
			local length = finish - first + 1
			local cell = if byRow
				then Vector2.new(first - 1, index - 1)
				else Vector2.new(index - 1, first - 1)
			table.insert(out, {
				position = (Vector2.new(part.x, part.y) + cell - pivot) * CELL,
				size = (if byRow then Vector2.new(length, 1) else Vector2.new(1, length)) * CELL,
				rotation = if byRow then 0 else 90,
				color = color,
				alpha = alpha,
			})
		end
	end
	return out
end

local function poseStrips(pose: Pose): { [string]: { Strip } }
	local out: { [string]: { Strip } } = {}
	for _, name in ORDER do
		out[name] = partStrips(pose.parts[name], if name == "B" then Vector2.zero else pose.pivots[name])
	end
	return out
end

-- Built once per client: both poses' strips, and how many frames each part keeps across a swap.
local STRIPS = { idle = poseStrips(IDLE), climb = poseStrips(CLIMB) }
local KEPT: { [string]: number } = {}
local FLOATING = 0
do
	local idleExtra, climbExtra = 0, 0
	for _, name in ORDER do
		local idle, climb = #STRIPS.idle[name], #STRIPS.climb[name]
		KEPT[name] = math.min(idle, climb)
		idleExtra += idle - KEPT[name]
		climbExtra += climb - KEPT[name]
	end
	FLOATING = math.max(idleExtra, climbExtra)
end

local TAU = math.pi * 2
local IDLE_HZ, CLIMB_HZ = 2.2, 2.7
local BLINK = 0.11
local EMBERS = 8
local EMBER_GOLD, EMBER_ORANGE = Color3.fromHex("#FFD426"), Color3.fromHex("#FF6B1A")
local SOURCES = { "LO", "RO", "P1", "P2", "P3" }

-- Wingtip lift in degrees over the drawn pose (+ raises the tips): idle -16..+14, climb -22..+28 (a high V).
local function stroke(phase: number, climb: number): number
	local s = math.sin(phase)
	return (-1 + 15 * s) * (1 - climb) + (3 + 25 * s) * climb
end

-- The ascent kick: a snappy 0.09 s rise, then a quick settle.
local function impulse(age: number): number
	if age < 0 then
		return 0
	elseif age < 0.09 then
		local u = age / 0.09
		return u * u * (3 - 2 * u)
	end
	return math.exp(-(age - 0.09) * 4.5)
end

local function turn(v: Vector2, degrees: number): Vector2
	local angle = math.rad(degrees)
	local c, s = math.cos(angle), math.sin(angle)
	return Vector2.new(v.X * c - v.Y * s, v.X * s + v.Y * c)
end

type Ember = { frame: Frame, age: number, life: number, position: Vector2, velocity: Vector2 }

return function(parent: Instance): (Frame, Pixel.Animate)
	local model = Screen.frame(parent, { Name = "Phoenix", Size = UDim2.fromOffset(1, 1) })
	Ui.make("UIScale", { Scale = SCALE, Parent = model })
	local joints: { [string]: Frame } = {}
	for _, name in { "RI", "RO", "P3", "P2", "P1", "LI", "LO", "H" } do
		local host = HOST[name]
		joints[name] = Screen.frame(if host then joints[host] else model, {
			Name = NAMES[name],
			Size = UDim2.fromOffset(0, 0),
			ZIndex = if host then 1 else LAYER[name],
		})
	end

	-- The strip pool: each part keeps KEPT[part] frames through a swap; the floating rest move between parts.
	type Item = { frame: Frame, gradient: UIGradient }
	local pool: { Item } = {}
	local kept: { [string]: { number } } = {}
	for _, name in ORDER do
		local list = {}
		for k = 1, KEPT[name] do
			table.insert(pool, { frame = nil :: any, gradient = nil :: any })
			list[k] = #pool
		end
		kept[name] = list
	end
	local floatFrom = #pool
	for _ = 1, FLOATING do
		table.insert(pool, { frame = nil :: any, gradient = nil :: any })
	end
	for _, item in pool do
		local frame = Instance.new("Frame")
		frame.Name = "Strip"
		frame.BorderSizePixel = 0
		frame.BackgroundColor3 = Color3.new(1, 1, 1)
		frame.Size = UDim2.fromOffset(0, 0)
		frame.Visible = false
		local gradient = Instance.new("UIGradient")
		gradient.Parent = frame
		frame.Parent = model
		item.frame, item.gradient = frame, gradient
	end

	-- The blink lid: head crimson over the eye with a 1-cell dark closed-lid line along its foot.
	local lid = Screen.frame(joints.H, {
		Name = "EyeBlinkOverlay",
		Size = UDim2.fromOffset(3 * CELL, 2 * CELL),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 3,
		Visible = false,
	})
	Ui.make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, PALETTE.r),
			ColorSequenceKeypoint.new(0.499, PALETTE.r),
			ColorSequenceKeypoint.new(0.5, PALETTE.o),
			ColorSequenceKeypoint.new(1, PALETTE.o),
		}),
		Parent = lid,
	})

	-- Pooled square embers (one art cell = 2x2 reference pixels), recycled in place, never created per frame.
	local embers: { Ember } = {}
	for i = 1, EMBERS do
		local frame = Screen.frame(model, {
			Name = "Ember",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(CELL, CELL),
			BackgroundTransparency = 0,
			BackgroundColor3 = EMBER_GOLD,
			ZIndex = LAYER.Embers,
			Visible = false,
		})
		embers[i] = { frame = frame, age = 0, life = 0, position = Vector2.zero, velocity = Vector2.zero }
	end
	local function clearEmbers()
		for _, ember in embers do
			ember.age, ember.life = 0, 0
			ember.frame.Visible = false
		end
	end

	local dressed: "idle" | "climb" | nil = nil
	local pose = IDLE
	local function dress(key: "idle" | "climb")
		if dressed == key then
			return
		end
		dressed = key
		pose = if key == "climb" then CLIMB else IDLE
		local used = table.create(#pool, false)
		local float = floatFrom
		for _, name in ORDER do
			local host: Instance = if name == "B" then model else joints[name]
			local z = if name == "B" then LAYER.B else 2
			for k, spec in STRIPS[key][name] do
				local index = if k <= KEPT[name] then kept[name][k] else nil
				if not index then
					float += 1
					index = float
				end
				local item = pool[index :: number]
				used[index :: number] = true
				local frame = item.frame
				frame.Position = UDim2.fromOffset(spec.position.X, spec.position.Y)
				frame.Size = UDim2.fromOffset(spec.size.X, spec.size.Y)
				frame.ZIndex = z
				item.gradient.Rotation = spec.rotation
				item.gradient.Color = spec.color
				item.gradient.Transparency = spec.alpha
				if frame.Parent ~= host then
					frame.Parent = host
				end
				frame.Visible = true
			end
		end
		for index, item in pool do
			if not used[index] then
				item.frame.Visible = false
			end
		end
		for name, joint in joints do
			local host = HOST[name]
			local base = if host then pose.pivots[host] else Vector2.zero
			local at = (pose.pivots[name] - base) * CELL
			joint.Position = UDim2.fromOffset(at.X, at.Y)
		end
		local eye = (pose.eye - pose.pivots.H) * CELL
		lid.Position = UDim2.fromOffset(eye.X, eye.Y)
	end
	dress("idle")

	-- Where a tip cell sits in model space with the joints as currently turned.
	local function tipAt(name: string): Vector2
		local tip, pivots = pose.tips[name], pose.pivots
		local host = HOST[name]
		if host then
			local inHost = (pivots[name] - pivots[host]) * CELL
				+ turn((tip - pivots[name]) * CELL, joints[name].Rotation)
			return pivots[host] * CELL + turn(inHost, joints[host].Rotation)
		end
		return pivots[name] * CELL + turn((tip - pivots[name]) * CELL, joints[name].Rotation)
	end

	local rng = Random.new(20261216)
	local lastClock: number? = nil
	local flap, sway, climbBlend = 0, 0, 0
	local head, glance, nextGlance = 0, 0, 0.8
	local blinkAt, blinkTwice, nextBlink = -10, false, 2.5 + rng:NextNumber() * 2
	local launchAt, ignited = -10, false
	local debt = 0

	local function rest()
		for _, joint in joints do
			joint.Rotation = 0
		end
		model.Position, model.Rotation = UDim2.fromOffset(0, 0), 0
		lid.Visible = false
		clearEmbers()
		flap, sway, head, glance, debt = 0, 0, 0, 0, 0
		launchAt, ignited = -10, false
		lastClock = nil
	end

	return model,
		Pixel.motion(function(_t, energy, flinch, lift, brake, flight, clock)
			if clock == 0 or clock == (lastClock or clock) then
				-- A still pose (cards, the banner badge, Reduce Motion, the first frame after one): drawn exactly as
				-- the reference, joints square, lid open, embers recycled.
				dress(if lift >= 0.5 then "climb" else "idle")
				climbBlend = if dressed == "climb" then 1 else 0
				rest()
				lastClock = if clock == 0 then nil else clock
				return
			end
			local dt = math.clamp(clock - (lastClock :: number), 0, 1 / 15)
			lastClock = clock

			-- Swap art with a little hysteresis so a wavering lift never flickers between the poses.
			local climbing = dressed == "climb"
			if (climbing and lift < 0.2) or (not climbing and lift > 0.35) then
				dress(if climbing then "idle" else "climb")
				if not climbing and not flight then
					-- No flight driver: the swap itself is the launch. Start at the top so the first stroke is down.
					launchAt, flap = clock, math.pi / 2
				end
			end
			climbBlend += ((if dressed == "climb" then 1 else 0) - climbBlend) * (1 - math.exp(-dt * 10))
			local launch = if flight then flight.launch else nil
			if launch and not ignited then
				ignited, flap = true, math.pi / 2
			elseif not launch and flight then
				ignited = false
			end
			local kick = impulse(if launch then launch else clock - launchAt)

			-- Wings: a brisk 2.2 Hz hover beat, a faster high-V climb stroke; the outer primaries trail the arm.
			local hz = (IDLE_HZ + (CLIMB_HZ - IDLE_HZ) * climbBlend)
				* (if energy > 2 then 1.25 elseif energy < 0.5 then 0.6 else 1)
			flap += dt * hz * TAU
			local lag = (0.08 - 0.03 * climbBlend) * hz * TAU
			local lift0 = stroke(flap, climbBlend)
			local outer = stroke(flap - lag, climbBlend) - lift0
			local prep = if flight then math.clamp(flight.prep, 0, 1) else 0
			lift0 += (20 - lift0) * prep
			lift0 += (-6 - lift0) * math.clamp(brake, 0, 1)
			lift0 += 12 * flinch
			joints.LI.Rotation, joints.RI.Rotation = lift0, -lift0
			joints.LO.Rotation, joints.RO.Rotation = outer, -outer

			-- Head: quick seeded micro-tilts within 4 degrees, settling between glances.
			if clock >= nextGlance then
				glance = rng:NextNumber(-4, 4)
				nextGlance = clock + 0.45 + rng:NextNumber() * 1.1
			end
			head += (glance - head) * (1 - math.exp(-dt * 16))
			joints.H.Rotation = head - 3 * kick + 5 * flinch

			-- Plumes: sinusoidal sway, phase-shifted plume to plume, wider and quicker in the climb.
			sway += dt * TAU * (1.5 + 0.6 * climbBlend)
			local amplitude = 10 + 6 * climbBlend
			for i, name in { "P1", "P2", "P3" } do
				joints[name].Rotation = amplitude * math.sin(sway - (i - 1) * 0.95) + 8 * kick
			end

			-- Blink every 2.5-4.5 s (one in five a double blink), the lid shut for 110 ms each time.
			if clock >= nextBlink then
				blinkAt, blinkTwice = clock, rng:NextNumber() < 0.2
				nextBlink = clock + 2.5 + rng:NextNumber() * 2
			end
			local since = clock - blinkAt
			lid.Visible = since < BLINK or (blinkTwice and since >= BLINK + 0.09 and since < 2 * BLINK + 0.09)

			-- The body rides each downstroke; the launch kicks it up.
			local bob = math.sin(flap) * (2.2 + 1.2 * climbBlend)
			model.Position = UDim2.fromOffset(0, bob + 3 * flinch - 14 * kick)
			model.Rotation = 0

			-- Embers drift off the wingtips and the plume tips, gold cooling to orange as they fade.
			debt += dt * (4 + 6 * climbBlend)
			while debt >= 1 do
				debt -= 1
				local free: Ember? = nil
				for _, ember in embers do
					if ember.age >= ember.life then
						free = ember
						break
					end
				end
				if not free then
					debt = 0
					break
				end
				local source = SOURCES[math.clamp(math.floor(rng:NextNumber() * #SOURCES) + 1, 1, #SOURCES)]
				local at = tipAt(source)
				local outward = at
					- pose.pivots[if source == "LO" then "LI" elseif source == "RO" then "RI" else source]
						* CELL
				outward = if outward.Magnitude > 0 then outward.Unit else Vector2.new(0, 1)
				local ember = free :: Ember
				ember.position = at + Vector2.new(rng:NextNumber(-2, 2), rng:NextNumber(-2, 2))
				ember.velocity = outward * (5 + 3 * rng:NextNumber())
					+ Vector2.new(rng:NextNumber(-2, 2), -8 + 18 * climbBlend)
				ember.age, ember.life = 0, 0.45 + 0.25 * rng:NextNumber()
				ember.frame.BackgroundColor3 = EMBER_GOLD
				ember.frame.BackgroundTransparency = 0
				ember.frame.Visible = true
			end
			for _, ember in embers do
				if ember.age < ember.life then
					ember.age += dt
					if ember.age >= ember.life then
						ember.frame.Visible = false
					else
						ember.position += ember.velocity * dt
						local u = ember.age / ember.life
						ember.frame.Position = UDim2.fromOffset(ember.position.X, ember.position.Y)
						ember.frame.BackgroundColor3 = EMBER_GOLD:Lerp(EMBER_ORANGE, u)
						ember.frame.BackgroundTransparency = math.clamp((u - 0.5) / 0.5, 0, 1)
					end
				end
			end
		end, { model = model, crouch = 4, rise = 5, pitch = 0, stopPitch = 7 })
end

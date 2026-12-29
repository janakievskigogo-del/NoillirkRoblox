--!strict
-- Small pictures and boxes for the 3 dots menu, the Rewards window, the friend boost and the volume sliders, and the
-- heavy lettering they share. Same drawings as docs/rewards_preview/src/rewards.js.

local TextService = game:GetService("TextService")
local Screen = require(script.Parent.Screen)
local Skin = require(script.Parent.Skin)
local Ui = require(script.Parent.Ui)
local kit = Skin.kit
local rect, oct = kit.rect, kit.oct

local DARK = "#0b1120"
local INKS = {
	y = "#ffd24d",
	h = "#fff3b0",
	o = "#d98f24",
	w = "#fff3dc",
	r = "#ff5a5f",
	R = "#c22f45",
	g = "#c3ccdc",
	G = "#7f8aa3",
	n = "#26334d",
	c = "#5ce1e6",
	C = "#2fa7b4",
	p = "#ff7eac",
	P = "#c92c66",
	e = "#7ecb45",
	E = "#4b8f2a",
	s = "#e3c79a",
	q = "#a8651a",
	u = "#ecd6ff",
	v = "#b98af5",
	V = "#7446b8",
	["1"] = "#f2f5fa",
	["2"] = "#cfd6e2",
	["3"] = "#a3adbf",
}
local PICTURES: { [string]: { string } } = {
	crest = {
		"vvvvvvvvvvv",
		"vuvvvvvvvVV",
		"vuvvvhvvvVV",
		"vuvvhhhvvVV",
		"vuhhhhhhhVV",
		"vuvhhhhhvVV",
		"vuvhhhhhvVV",
		"vuhhvvvhhVV",
		".vuvvvvvVV.",
		"..vuvvvVV..",
		"...vuvVV...",
		"....vVV....",
	},
	prism = {
		".....h.....",
		".....h.....",
		"....hhy....",
		"...phhyc...",
		".pphhhyycc.",
		"hhhhhwhyyyy",
		".PPyhhyoCC.",
		"...PyyoC...",
		"....yyo....",
		".....o.....",
		".....o.....",
	},
	-- Today's Robux sign: a gray hexagon ring around a hexagon with a square hole.
	robux = {
		"....111....",
		"..111.111..",
		"111..1..112",
		"1..11111..2",
		"1.11...12.2",
		"1.12...22.2",
		"2.12...22.3",
		"2..12222..3",
		"222..2..333",
		"..222.333..",
		"....333....",
	},
	gift = {
		"..yy...yy..",
		".y..y.y..y.",
		"..yyyyyyy..",
		"rrrrryrrrrr",
		"RRRRRoRRRRR",
		".rrrryrrrr.",
		".rrrryrrrr.",
		".rrrryrrrr.",
		".RRRRoRRRR.",
		".RRRRoRRRR.",
	},
	swap = {
		".......cc....",
		".......cccc..",
		"ccccccccccccc",
		"CCCCCCCCCCCC.",
		".......CCC...",
		".....y.......",
		"...yyy.......",
		".yyyyyyyyyyyy",
		"yyyyyyyyyyyyy",
		"..oooo.......",
	},
	clock = {
		"...ooooo...",
		".oowwwwwoo.",
		".owwwnwwwo.",
		"owwwwnwwwwo",
		"owwwwnwwwwo",
		"owwwwnnnwwo",
		"owwwwwwwwwo",
		"owwwwwwwwwo",
		".owwwwwwwo.",
		".oowwwwwoo.",
		"...ooooo...",
	},
	cal = {
		"..g.....g..",
		"rrgrrrrrgrr",
		"rrrrrrrrrrr",
		"RRRRRRRRRRR",
		"wwwwwwwwwww",
		"wnnwnnwnnww",
		"wwwwwwwwwww",
		"wnnwnnwrrww",
		"wwwwwwwrrww",
		"sssssssssss",
	},
	folk = {
		"..cc...pp..",
		".cccc.pppp.",
		".cccc.pppp.",
		"..cc...pp..",
		"...........",
		"cccccpppppp",
		"cccccpppppp",
		"cccccpppppp",
		"CCCCCPPPPPP",
	},
	feather = {
		"..........yy.",
		"........yyyhy",
		".......yyyhqy",
		"......yyyhqyo",
		"....yyyyhqyo.",
		"...yyyyhqyyo.",
		"...yyyhqyo...",
		"..yyyhqyyyo..",
		"..yyhqyyo....",
		"..yhqyyo.....",
		"..hqoo.......",
		".qq..........",
		"q............",
	},
	bulb = {
		"..yyyyy..",
		".yhhyyyo.",
		"yhhyyyyyo",
		"yhyyyyyyo",
		"yyyyyyyoo",
		".yyyyyoo.",
		"..yyyoo..",
		"..ggggg..",
		"..GGGGG..",
		"...ggg...",
	},
	skip = {
		"c....c....cc",
		"cc...cc...cc",
		"ccc..ccc..cc",
		"cccc.cccc.cc",
		"CCCC.CCCC.CC",
		"CCC..CCC..CC",
		"CC...CC...CC",
		"C....C....CC",
	},
	egg = {
		"....www....",
		"..wwwwwww..",
		".wwhhwwwws.",
		".whhwwwyys.",
		"wwwwwwwyyss",
		"wwyywwwwwss",
		"wwyywwwwwss",
		"wwwwwwwwwss",
		"wwwwwyywwss",
		".wwwwyywss.",
		".wwwwwwsss.",
		"..ssssss...",
	},
	check = {
		"........ee",
		".......eee",
		"ee....eee.",
		"eee..eee..",
		".eeeeee...",
		"..eeee....",
		"...EE.....",
	},
	cross = {
		"ww.....ww",
		"www...www",
		".www.www.",
		"..wwwww..",
		"...www...",
		"..wwwww..",
		".www.www.",
		"www...www",
		"ww.....ww",
	},
	thumb = {
		"....yy....",
		"....yyy...",
		"...yyyy...",
		"cc.yyyyyyy",
		"cc.yyyyyyy",
		"cc.yyyyyy.",
		"cc.yyyyyy.",
		"CC.ooooo..",
	},
	star = {
		".....y.....",
		"....yyy....",
		"....yyy....",
		"yyyyyyyyyyy",
		".yyyyyyyyy.",
		"..yyyyyyy..",
		"..yyyyyyy..",
		".yyyyoyyyy.",
		".yyo...oyy.",
		".o.......o.",
	},
	note = {
		"...cccccc",
		"...cccccc",
		"...C....C",
		"...C....C",
		"...C....C",
		".ccc..ccc",
		"cccc.cccc",
		".CC...CC.",
	},
	horn = {
		"....w....c.",
		"...ww.c...c",
		"wwwww..c..c",
		"wwwww..c..c",
		"wwwww..c..c",
		"...ww.c...c",
		"....w....c.",
	},
	plus = {
		"..nn..",
		"..nn..",
		"nnnnnn",
		"nnnnnn",
		"..nn..",
		"..nn..",
	},
}

-- picture: which one; edge: the colour of its one-cell outline, or none.
Skin.register("icon", function(_, _w: number, _h: number, o: any)
	local rows = PICTURES[o.picture]
	if not o.edge then
		kit.sprite(rows, 0, 0, INKS)
		return
	end
	local map = {}
	for j, row in rows do
		for i = 1, #row do
			local ink = INKS[row:sub(i, i)]
			if ink then
				map[kit.key(i - 1, j - 1)] = ink
			end
		end
	end
	kit.blob(map, o.edge)
end, function(o: any)
	return #PICTURES[o.picture][1], #PICTURES[o.picture]
end)

-- One reward's box. edge: its rim; tone: "got", "ready" or "wait".
Skin.register("prize", function(_, w: number, h: number, o: any)
	oct(0, 0, w, h, 1, "#0a0f19")
	oct(1, 1, w - 2, h - 2, 1, o.edge)
	rect(
		2,
		2,
		w - 4,
		h - 4,
		if o.tone == "ready" then "#2f6a2b" elseif o.tone == "got" then "#111a2b" else "#1b2742"
	)
	if o.tone ~= "got" then
		rect(2, 2, w - 4, 1, if o.tone == "ready" then "#6fb046" else "#2b3956")
	end
end)

-- The community gift: a gold card around a dark window. foot: how many cells of gold are left under the window.
Skin.register("gift", function(_, w: number, h: number, o: any)
	oct(0, 0, w, h, 1, "#0a0f19")
	oct(1, 1, w - 2, h - 2, 1, "#fff0b0")
	local bands = { "#ffd24d", "#ffc13f", "#fbad32", "#f39a27" }
	local tall = h - 4
	for i, color in bands do
		local from = math.floor(tall * (i - 1) / #bands)
		rect(2, 2 + from, w - 4, math.floor(tall * i / #bands) - from, color)
	end
	rect(2, h - 3, w - 4, 1, "#c8741a")
	local inner = h - 8 - o.foot
	oct(4, 4, w - 8, inner, 1, "#0a0f19")
	rect(5, 5, w - 10, inner - 2, "#1b2742")
	rect(5, 5, w - 10, 1, "#2b3956")
end)

-- A volume bar, six cells high. thick: how many cells are lit.
Skin.register("volume", function(_, w: number, _h: number, o: any)
	oct(0, 0, w, 6, 1, DARK)
	rect(1, 1, w - 2, 4, "#0f1829")
	rect(1, 1, w - 2, 1, "#070b14")
	if o.thick > 0 then
		rect(1, 1, o.thick, 4, "#5ce1e6")
		rect(1, 1, o.thick, 1, "#b9f6f7")
		rect(1, 4, o.thick, 1, "#2fa7b4")
	end
end)
-- Its handle. flip: under the pointer.
Skin.register("knob", function(_, _w: number, _h: number, o: any)
	oct(0, 0, 6, 12, 1, DARK)
	rect(1, 1, 4, 10, if o.flip then "#ffffff" else "#fff3dc")
	rect(1, 1, 4, 1, "#ffffff")
	rect(1, 9, 4, 2, "#cdbf9c")
end, function()
	return 6, 12
end)

-- The friend boost: a navy plate that ends in a gold square.
Skin.register("boost", function(_, w: number, h: number)
	oct(0, 0, w, h, 2, DARK)
	oct(1, 1, w - 2, h - 2, 1, "#26334d")
	rect(2, 2, w - 4, h - 6, "#26334d")
	rect(2, 1, w - 4, 1, "#3a4968")
	rect(1, h - 5, w - 2, 3, "#1b2539")
	rect(2, h - 2, w - 4, 1, "#1b2539")
	local gold = w - h
	rect(gold - 1, 1, 1, h - 2, DARK)
	rect(gold, 1, h - 1, h - 2, "#ffcf4a")
	rect(gold, 1, h - 1, 1, "#ffeaa0")
	rect(gold, h - 5, h - 1, 4, "#d8952a")
	rect(w - 1, 1, 1, h - 2, DARK)
	rect(w - 2, 1, 1, 1, DARK)
	rect(w - 2, h - 2, 1, 1, DARK)
end)

local RewardArt = { outline = DARK }

-- A picture with its middle on a point. line: false for no outline.
function RewardArt.icon(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	cell: number,
	line: boolean?,
	z: number?
): Frame
	local at = Screen.frame(parent, {
		Name = "Icon",
		Position = UDim2.fromOffset(math.round(x), math.round(y)),
		Size = UDim2.fromOffset(1, 1),
		ZIndex = z or 2,
	})
	RewardArt.setIcon(at, name, cell, line)
	return at
end
function RewardArt.setIcon(at: Frame, name: string, cell: number, line: boolean?)
	Skin.dress(
		at,
		"icon",
		{ picture = name, cell = cell, edge = if line == false then nil else DARK, theme = "forest" }
	)
end

local HEAVY = Enum.Font.BuilderSansExtraBold
local PLENTY = Vector2.new(4096, 200)
-- The preview gives letter heights; Roblox counts the whole line.
local LINE = 1.2
function RewardArt.width(words: string, size: number): number
	return TextService:GetTextSize(words, math.round(size * LINE), HEAVY, PLENTY).X
end

export type Words = {
	color: Color3?,
	align: string?, -- "Left" or "Right" from x; the middle otherwise
	max: number?, -- the widest it may be: longer words get smaller
	line: number?, -- a dark outline this thick
	z: number?,
	name: string?,
}
-- One line of heavy lettering with its middle (or its end) on a point. Returns the label and a way to change it.
function RewardArt.words(
	parent: Instance,
	text: string,
	x: number,
	y: number,
	size: number,
	o: Words?
): (TextLabel, (string, Color3?) -> ())
	local opts: Words = o or {}
	local label: TextLabel = Ui.make("TextLabel", {
		Name = opts.name or "Words",
		BackgroundTransparency = 1,
		Font = HEAVY,
		TextColor3 = opts.color or Color3.fromHex("#FFF3DC"),
		TextXAlignment = (Enum.TextXAlignment :: any)[opts.align or "Center"],
		AnchorPoint = Vector2.new(
			if opts.align == "Left" then 0 elseif opts.align == "Right" then 1 else 0.5,
			0.5
		),
		Position = UDim2.fromOffset(math.round(x), math.round(y)),
		ZIndex = opts.z or 3,
		Parent = parent,
	})
	if opts.line then
		Ui.make("UIStroke", { Color = Color3.fromHex(DARK), Thickness = opts.line, Parent = label })
	end
	local function write(words: string, color: Color3?)
		if color then
			label.TextColor3 = color
		end
		if label.Text == words and label.Size.X.Offset > 0 then
			return
		end
		local tall = math.round(size * LINE)
		local wide = TextService:GetTextSize(words, tall, HEAVY, PLENTY).X
		local most = opts.max
		while most and wide > most and tall > 9 do
			tall -= 1
			wide = TextService:GetTextSize(words, tall, HEAVY, PLENTY).X
		end
		label.Text, label.TextSize = words, tall
		label.Size = UDim2.fromOffset(wide + 4, tall + 4)
	end
	write(text)
	return label, write
end

-- Button faces: their colour, and the ink on them.
local FACES: { [string]: { Color3 } } = {
	navy = { Color3.fromHex("#26334D"), Color3.fromHex("#FFFAF0") },
	cyan = { Color3.fromHex("#5CE1E6"), Color3.fromHex("#13202E") },
	gold = { Color3.fromHex("#FFCF4A"), Color3.fromHex("#13202E") },
	coral = { Color3.fromHex("#FF4D8D"), Color3.fromHex("#FFFAF0") },
	violet = { Color3.fromHex("#B98AF5"), Color3.fromHex("#13202E") },
	silver = { Color3.fromHex("#C3CBD9"), Color3.fromHex("#13202E") },
	red = { Color3.fromHex("#EF5548"), Color3.fromHex("#FFFAF0") },
	green = { Color3.fromHex("#5DB83A"), Color3.fromHex("#FFFAF0") },
}
RewardArt.faces = FACES

-- A box in px; a button's dark line is part of it.
export type Box = { x: number, y: number, w: number, h: number }
function RewardArt.seat(button: GuiObject, box: Box)
	local cell = Screen.cell()
	button.Position = UDim2.fromOffset(math.round(box.x) + cell, math.round(box.y) + cell)
	button.Size = UDim2.fromOffset(math.round(box.w) - 2 * cell, math.round(box.h) - 2 * cell)
end

-- A plain button with heavy lettering. Returns it and a way to change its words and face.
function RewardArt.button(
	parent: Instance,
	name: string,
	words: string,
	kind: string,
	size: number,
	box: Box,
	action: () -> ()
): (TextButton, (string, string) -> ())
	local button =
		Screen.button(parent, "", action, { Name = name, BackgroundColor3 = FACES[kind][1], ZIndex = 3 })
	local cell = Screen.cell()
	RewardArt.seat(button, box)
	-- White on green needs a dark edge to read well.
	local label, write = RewardArt.words(button, words, 0, 0, size, {
		color = FACES[kind][2],
		max = box.w - 6 * cell,
		line = if kind == "green" then (if cell == 3 then 2 else 1.5) else nil,
	})
	label.Position = UDim2.new(0.5, 0, 0.5, -cell // 2)
	return button,
		function(text: string, face: string)
			write(text, FACES[face][2])
			Screen.buttonColors(button, FACES[face][1], FACES[face][2])
		end
end

return RewardArt

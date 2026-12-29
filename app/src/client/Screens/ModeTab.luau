--!strict
-- The lobby's four buttons, drawn whole on one pixel grid: the painted panel's wood frame and gold studs, a plain, lit
-- or gem-red face, the picture and the words. Nothing is cut or stretched, so there is nothing to join. The art is
-- drawn in screen pixels inside the scaled panel and always starts on a whole one.

local RewardArt = require(script.Parent.Parent.RewardArt)
local Screen = require(script.Parent.Parent.Screen)
local Skin = require(script.Parent.Parent.Skin)
local Ui = require(script.Parent.Parent.Ui)
local kit = Skin.kit

local ModeTab = {}

local PICTURES: { [string]: { string } } = {
	Daily = {
		"...gg....gg...",
		"...gg....gg...",
		".rrggrrrrggrr.",
		"rrrGGrrrrGGrrr",
		"rrrrrrrrrrrrrr",
		"RRRRRRRRRRRRRR",
		"wwwwwwwwwwwwww",
		"wwnnwwnnwwnnww",
		"wwnnwwnnwwnnww",
		"wwwwwwwwwwwwww",
		"wwnnwwnnwwnnww",
		"wwnnwwnnwwnnww",
		"wwwwwwwwwwwwww",
		".ssssssssssss.",
	},
	Classic = {
		".........ww.........",
		"........wwvv........",
		".......wwwvvv.......",
		"......wwwwvvvv......",
		"......wwbwvBvv......",
		"...w.wwbbbBBBvv.v...",
		"..wwwbbbbbBBBBBwvv..",
		".wwbwbbbbbBBBBBbBvv.",
		".bbbbbbbeeBBBBBBBBB.",
		"ebbbebbeeeeBBEBBBBBE",
		"eebeeeeeeeeeEEEBBEEE",
		"eeeeeeeeeeeEEEEEEEEE",
		"eeeeeeeeeEEEEEEEEEEE",
	},
	Multiplayer = {
		"...ccccc.............",
		"..ccccccc............",
		"..ccccccc.....sssss..",
		"..ccccccc....sssssss.",
		"..ccccccC....sssssss.",
		"..cccccCC....sssssss.",
		"...cccCC.....ssssssS.",
		"....kkk......sssssSS.",
		"..ttkkktt.....sssSS..",
		".tlttttttt.....kkk...",
		"tlltttttttt..mmkkkmm.",
		"tltttttttttkmqmmmmmmm",
		"ttttttttttTkmmmmmmmmM",
		"tttttttttTTkmmmmmmmMM",
		"tttttttttTTkmmmmmmMMM",
	},
	Begin = {
		".......xx.......",
		"......xxxx......",
		".....xxxxxx.....",
		"....xxxxxxxx....",
		"...xxxxUUxxxx...",
		"..xxxxU..Uxxxx..",
		".xxxxU.xx.Uxxxx.",
		".xxxU.xxxx.Uxxx.",
		"xxxU.xxxxxx.Uxxx",
		"xxU.xxxxxxxx.Uxx",
		"UU.xxxxUUxxxx.UU",
		"..xxxxU..Uxxxx..",
		".xxxxU....Uxxxx.",
		".xxxU......Uxxx.",
		"xxxU........Uxxx",
		"xxU..........Uxx",
		"UU............UU",
	},
	Egg = {
		"....aaaa....",
		"...aaaaaa...",
		"..aaaaaaaz..",
		"..aaaaaaaz..",
		".aaaaKaaaaz.",
		".aaaKaaaaaz.",
		"aaaaaKaaaazz",
		"aaaaKaaaaazz",
		"aaaKaaKaaazz",
		"aaaaaKaaaazz",
		"aaaaaaaaazzz",
		".aaaaaaazzz.",
		".aaaaaazzzz.",
		"..aaaazzzz..",
		"....zzzz....",
	},
}
local INKS = {
	g = "#dfe6f0",
	G = "#8d98ad",
	r = "#f2404f",
	R = "#c22f45",
	w = "#fbf6ea",
	v = "#c3d6ea",
	b = "#79a9d1",
	B = "#5585b3",
	n = "#26334d",
	s = "#d9c9a6",
	e = "#74c043",
	E = "#3f8f2f",
	c = "#f8ecd0",
	C = "#dcc49c",
	S = "#d9a27c",
	k = "#0b1120",
	t = "#55b9ee",
	T = "#3d97cf",
	l = "#aee3ff",
	m = "#fb86a2",
	M = "#e0627f",
	q = "#ffc2cf",
	x = "#fff6ee",
	U = "#9b0f42",
	a = "#fff3dc",
	z = "#f3c9a0",
	K = "#7d1734",
}
local STUD = { ".hhy.", "hhyyo", "hyyyo", "yyyoo", ".ooo." }
local GOLD = { h = "#fff0a0", y = "#ffc93f", o = "#d48a1c" }
local LINE, EDGE = "#0d0403", "#0b0a12"

-- Every colour, times a tint: a locked button is dark, one under the pointer is warm.
local function times(color: string, tint: Color3): string
	local c = Color3.fromHex(color)
	return "#" .. Color3.new(c.R * tint.R, c.G * tint.G, c.B * tint.B):ToHex()
end
local function inks(from: { [string]: string }, tint: Color3): { [string]: string }
	local out = {}
	for key, color in from do
		out[key] = times(color, tint)
	end
	return out
end

-- The gem-red face between columns 6 and w - 7, rows 5 and h - 7: light along the top, dark along the foot, and its
-- corners cut back behind the studs.
local function gem(w: number, h: number, t: (string) -> string)
	local wide, high = w - 12, h - 11
	for j = 0, high - 1 do
		local down = high - 1 - j
		local body = if j < high * 0.36 then "#fb3160" elseif j < high * 0.68 then "#f42c5a" else "#ea2954"
		kit.rect(6, 5 + j, wide, 1, t(if j < 3 then "#ff9aa4" elseif down < 4 then "#82063b" else body))
		local near = math.min(j, down)
		local top = j < down
		for i = 0, 9 - near do
			local d = i + near
			local color = if d < 7 then LINE elseif top then "#ff7088" else "#a80a44"
			kit.rect(6 + i, 5 + j, 1, 1, t(color))
			kit.rect(w - 7 - i, 5 + j, 1, 1, t(color))
		end
	end
end

-- tone: "bright" for the chosen one, "gem" for BEGIN ASCENT; edge: the tint; picture: which one, thick: its left cell.
Skin.register("mode", function(_, w: number, h: number, o: any)
	local tint = Color3.fromHex(o.edge)
	local function t(color: string): string
		return times(color, tint)
	end
	local rect, oct = kit.rect, kit.oct
	local lit = o.tone == "bright"
	oct(0, 0, w, h, 4, t(LINE))
	oct(1, 1, w - 2, h - 2, 4, t("#2a1208"))
	-- Wood: gold on the top rail, an orange lip and its shade on the lower one, lighter in the middle of the sides.
	oct(2, 2, w - 4, h - 4, 3, t("#8f431d"))
	rect(5, 2, w - 10, 1, t("#f6cb5b"))
	rect(5, 3, w - 10, 1, t("#dd9438"))
	rect(5, h - 5, w - 10, 1, t("#f79a35"))
	rect(5, h - 4, w - 10, 1, t("#b3591f"))
	rect(3, 5, 1, h - 10, t("#b9672c"))
	rect(w - 4, 5, 1, h - 10, t("#b9672c"))
	-- The face.
	rect(5, 4, w - 10, h - 9, t(EDGE))
	if o.tone == "gem" then
		gem(w, h, t)
	else
		rect(6, 5, w - 12, h - 11, t(if lit then "#0fe0df" else "#141e32"))
		rect(6, h - 7, w - 12, 1, t(if lit then "#04bccb" else "#0e1523"))
	end
	local gold = inks(GOLD, tint)
	for _, x in { 4, w - 9 } do
		for _, y in { 3, h - 9 } do
			local map = {}
			for j, row in STUD do
				for i = 1, #row do
					local color = gold[row:sub(i, i)]
					if color then
						map[kit.key(x + i - 1, y + j - 1)] = color
					end
				end
			end
			kit.blob(map, t("#2a1208"))
		end
	end
	local rows = PICTURES[o.picture]
	local colors, map = inks(INKS, tint), {}
	-- On the red face: in the middle of its plain part, over the dark foot.
	local top = math.floor((h - #rows) / 2) - (if o.tone == "gem" then 1 else 0)
	for j, row in rows do
		for i = 1, #row do
			local color = colors[row:sub(i, i)]
			if color and o.picture == "Begin" then
				rect(o.thick + i - 1, top + j - 1, 1, 1, color) -- its shade is drawn, it has no outline
			elseif color then
				map[kit.key(o.thick + i - 1, top + j - 1)] = color
			end
		end
	end
	kit.blob(map, t(if o.tone == "gem" then "#7d1734" else "#0b1120"))
end)

local DARK_WORD, LIGHT_WORD = Color3.fromHex("#0E1428"), Color3.fromHex("#FFF3DC")
local BRIGHT_WORD = Color3.fromHex("#FFF6EE")
local WHITE = Color3.new(1, 1, 1)

export type Tab = { select: (boolean) -> (), layout: (number) -> (), say: (string, string?) -> () }
-- Where the rows are: the panel, and how many rows down this button is. The wood between two rows is about half as
-- thick as the panel's side posts, and so is the wood between the two halves (side) of a row.
export type Row = { panel: GuiObject, step: number, side: string? }
ModeTab.WOOD = 5 -- in the panel's own units

-- The art's pixel, the rows' width and height and the wood between them, all in screen pixels. All are whole
-- numbers of art pixels, and what the wood leaves of a row makes two equal halves.
local function measure(panel: GuiObject, scale: number): (number, number, number, number)
	-- A little wood stays free under the frame, as under the painted buttons.
	local h = math.round(math.round(44 * scale) * 0.95)
	local cell = math.max(1, math.round(h / 35))
	local wide = math.round(panel.AbsoluteSize.X / cell)
	local wood = math.round(ModeTab.WOOD * scale / cell)
	wide -= (wide - wood) % 2
	return cell, wide * cell, math.round(h / cell) * cell, wood * cell
end

-- art: the button's picture, whose ImageColor3 tints the whole of it; say: its words, the mode's name if left out.
function ModeTab.create(button: TextButton, art: ImageLabel, mode: string, row: Row, say: string?): Tab
	art.Image = ""
	local look = Screen.frame(art, { Name = "Look", ZIndex = 1 })
	local zoom = Ui.make("UIScale", { Parent = look })
	local words = say or string.upper(mode)
	local shadow, writeShadow =
		RewardArt.words(look, words, 0, 0, 12, { align = "Left", name = "Shadow", z = 2 })
	local word, writeWord = RewardArt.words(look, words, 0, 0, 12, { align = "Left", name = "Word", z = 3 })
	local gemmed, picture = mode == "Begin", mode
	shadow.TextColor3 = Color3.fromHex(if gemmed then "#9b0f42" else "#05070d")
	local on, scale, shape = false, 0, ""

	local function paint()
		local tint = art.ImageColor3
		local size = button.AbsoluteSize
		if scale <= 0 or size.X < 1 then
			return
		end
		local cell, w, h, wood = measure(row.panel, scale)
		if row.side then
			w = (w - wood) / 2
		end
		local cellsWide = math.round(w / cell)
		-- A whole-width button has room for bigger words; the main one has the biggest.
		local text = h * (if gemmed then 0.5 elseif say then 0.41 else 0.355)
		local gap = math.round(h * 0.16)
		local art1 = #PICTURES[picture][1] * cell
		local wide = RewardArt.width(words, text)
		local left = math.round((cellsWide * cell - art1 - gap - wide + h * 0.04) / 2 / cell)
		look.Size = UDim2.fromOffset(w, h)
		Skin.dress(look, "mode", {
			cell = cell,
			theme = "forest",
			picture = picture,
			thick = left,
			tone = if gemmed then "gem" elseif on then "bright" else "dark",
			edge = "#" .. tint:ToHex(),
		})
		local at = `{words}|{text}|{left}|{cell}|{picture}`
		if at ~= shape then
			shape = at
			local tall = math.round(text * 1.2)
			local x = left * cell + art1 + gap
			local y = math.floor(look.Size.Y.Offset / 2) - (if gemmed then math.round(1.5 * cell) else 0)
			for _, label in { word, shadow } do
				label.TextSize = tall
				label.Size = UDim2.fromOffset(wide + 4, tall + 4)
			end
			word.Position = UDim2.fromOffset(x, y)
			shadow.Position = UDim2.fromOffset(x, y + math.max(1, cell))
		end
		local ink = if on then DARK_WORD elseif gemmed then BRIGHT_WORD else LIGHT_WORD
		word.TextColor3 = Color3.new(ink.R * tint.R, ink.G * tint.G, ink.B * tint.B)
		shadow.Visible = not on
	end
	-- Onto the nearest whole screen pixel, wherever the scaled panel puts the button.
	local function seat()
		if scale > 0 then
			local from, size = button.AbsolutePosition, button.AbsoluteSize
			local panel = row.panel
			local _, wide, high, wood = measure(panel, scale)
			local x = math.round(panel.AbsolutePosition.X + (panel.AbsoluteSize.X - wide) / 2)
			if row.side == "right" then
				x += wide - look.Size.X.Offset
			end
			local y = math.round(panel.AbsolutePosition.Y) + row.step * (high + wood)
			-- Offsets are whole numbers of the panel's own units, too coarse for this.
			look.Position = UDim2.fromScale((x - from.X) / size.X, (y - from.Y) / size.Y)
		end
	end
	art:GetPropertyChangedSignal("ImageColor3"):Connect(paint)
	button:GetPropertyChangedSignal("AbsolutePosition"):Connect(seat)
	button:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		paint()
		seat()
	end)
	if art.ImageColor3 ~= WHITE then
		paint()
	end

	return {
		select = function(chosen: boolean)
			if on ~= chosen then
				on = chosen
				paint()
			end
		end,
		-- Other words on the same button, and another picture.
		say = function(new: string, other: string?)
			if words ~= new then
				words, picture = new, other or mode
				writeShadow(new)
				writeWord(new)
				paint()
			end
		end,
		-- The panel's own scale.
		layout = function(panel: number)
			scale = panel
			zoom.Scale = 1 / panel
			paint()
			seat()
		end,
	}
end

return ModeTab

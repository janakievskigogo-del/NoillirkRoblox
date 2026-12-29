--!strict
-- The lobby's small squares, trade slots, and small whole-pixel pictures (pet markers, the padlock). Same
-- drawing code as docs/calm_preview/src/topbar.js and docs/lobby_preview/src/page.html.

local Screen = require(script.Parent.Screen)
local Skin = require(script.Parent.Skin)
local PetMarkers = require(script.Parent.PetMarkers)
local kit = Skin.kit
local rect, sprite = kit.rect, kit.sprite

local LINE = "#1c0e08"

type Tile = { rim: { string }, rows: { string }, inks: { [string]: string }? }
local TILES: { [string]: Tile } = {
	Shop = {
		rim = { "#ff94ae", "#ff4d78", "#b81f4c" },
		rows = {
			"....wwwww....",
			"...ww...ww...",
			"...w.....w...",
			"hhhwhhhhhwhhh",
			"pppwpppppwppp",
			"ppppppppppppd",
			"ppppyypyypppd",
			"ppppyyyyypppd",
			"pppppyyyppppd",
			"ppppppyppppdd",
			"ddddddddddddd",
		},
	},
	Top = {
		rim = { "#fff0a8", "#ffc93f", "#b9741a" },
		inks = { h = "#fff3b0", y = "#ffd24d", o = "#d98f24", w = "#fff3dc" },
		rows = {
			"...hyyyyyyyo...",
			".yyhyyywyyyooo.",
			".y.hyywwwyyo.o.",
			".y.hyyywyyyo.o.",
			".yyhyyyyyyyooo.",
			"...hyyyyyyyo...",
			"....hyyyyyo....",
			"......hyo......",
			"......hyo......",
			"....hyyyyyo....",
			"...ooooooooo...",
		},
	},
}
local INKS = {
	w = "#fff3dc",
	h = "#ff94ae",
	p = "#ff4d78",
	d = "#d02a55",
	y = "#ffd24d",
}
local SHUT_RIM = { "#56637e", "#3b4760", "#222c40" }
local SHUT_INKS = {
	w = "#8d97ab",
	h = "#717c92",
	p = "#5b667e",
	d = "#48536b",
	y = "#8d97ab",
}
local TILE, FOOT = 27, 9 -- cells: its side, and the coloured foot that holds its name

-- A small dark square with a coloured edge and foot, and a picture. goods: which one; shut: grey, still locked.
Skin.register("tile", function(_, _w: number, _h: number, o: any)
	local tile = TILES[o.goods]
	local rim, inks = if o.shut then SHUT_RIM else tile.rim, if o.shut then SHUT_INKS else tile.inks or INKS
	for j = 0, TILE - 1 do
		local cut = math.max(0, 2 - math.min(j, TILE - 1 - j))
		rect(cut, j, TILE - 2 * cut, 1, LINE)
	end
	local inside = TILE - 2
	for j = 0, inside - 1 do
		local cut = if j == 0 or j == inside - 1 then 1 else 0
		rect(1 + cut, 1 + j, inside - 2 * cut, 1, rim[if j == 0 then 1 elseif j >= inside - 3 then 3 else 2])
	end
	rect(2, 2, TILE - 4, TILE - FOOT - 5, "#141d31")
	rect(2, TILE - FOOT - 3, TILE - 4, 1, rim[3])
	local picture = {}
	for j, row in tile.rows do
		for i = 1, #row do
			local ink = inks[row:sub(i, i)]
			if ink then
				picture[kit.key((TILE - #row) // 2 + i - 1, 2 + j)] = ink
			end
		end
	end
	kit.blob(picture, "#070b14")
end, function()
	return TILE, TILE
end)

-- The rim of a trade slot, over the slot's own colour. picture: the rim's colour.
Skin.register("slot", function(_, w: number, h: number, o: any)
	local rim = o.picture
	rect(1, 0, w - 2, 1, "#0a0f19")
	rect(1, h - 1, w - 2, 1, "#0a0f19")
	rect(0, 1, 1, h - 2, "#0a0f19")
	rect(w - 1, 1, 1, h - 2, "#0a0f19")
	rect(1, 1, w - 2, 1, rim)
	rect(1, h - 2, w - 2, 1, rim)
	rect(1, 2, 1, h - 4, rim)
	rect(w - 2, 2, 1, h - 4, rim)
	rect(2, 2, w - 4, 1, "#0a0f19")
end)

-- The red mark behind a waiting count.
Skin.register("dot", function()
	kit.oct(0, 0, 9, 9, 2, LINE)
	kit.oct(1, 1, 7, 7, 1, function(_, j)
		return if j < 1 then "#ff94ae" else "#ff3b5f"
	end)
end, function()
	return 9, 9
end)

type Picture = { rows: { string }, colors: { [string]: string } }
local PICTURES: { [string]: Picture } = {
	padlock = {
		rows = {
			"..KKKKKKK..",
			".KttttttsK.",
			".KtTKKKTsK.",
			".KtTK.KTsK.",
			".KtTK.KTsK.",
			"KKTTKKKTsKK",
			"KhhhhhhhhyK",
			"KyyyKKKyyoK",
			"KyyyKKKyyoK",
			"KyyyyKyyyoK",
			"KyyyyKyyyoK",
			"KoooooooooK",
			"KKKKKKKKKKK",
		},
		colors = {
			K = "#15131a",
			t = "#e6ecf6",
			T = "#c3ccdc",
			s = "#8c97ad",
			h = "#fff0a0",
			y = "#ffd24d",
			o = "#d48a1c",
		},
	},
}
Skin.register("picture", function(_, _w: number, _h: number, o: any)
	local picture = PICTURES[o.picture]
	sprite(picture.rows, 0, 0, picture.colors, o.flip)
end, function(o: any)
	local rows = PICTURES[o.picture].rows
	return #rows[1], #rows
end)

-- A pet's own ruler marker, 16 cells square.
Skin.register("petmarker", function(_, _w: number, _h: number, o: any)
	local pet = PetMarkers.markers[o.picture] or PetMarkers.markers.Capybara
	for i = 1, #pet.rects, 5 do
		local x, y, w, h, c =
			pet.rects[i], pet.rects[i + 1], pet.rects[i + 2], pet.rects[i + 3], pet.rects[i + 4]
		rect(if o.flip then PetMarkers.size - x - w else x, y, w, h, "#" .. pet.palette[c])
	end
end, function()
	return PetMarkers.size, PetMarkers.size
end)

local StallArt = {}

local function spot(parent: Instance, name: string, x: number, y: number, z: number?): Frame
	return Screen.frame(parent, {
		Name = name,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(1, 1),
		ZIndex = z or 2,
	})
end
-- Small pictures sit centred on a point.
function StallArt.picture(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	cell: number,
	z: number?
): Frame
	local at = spot(parent, name, x, y, z)
	Skin.dress(at, "picture", { picture = name, cell = cell, theme = "forest" })
	return at
end
function StallArt.pet(
	parent: Instance,
	id: string,
	x: number,
	y: number,
	cell: number,
	flip: boolean?,
	z: number?
): Frame
	local at = spot(parent, "Pet", x, y, z)
	StallArt.setPet(at, id, cell, flip)
	return at
end
function StallArt.setPet(at: Frame, id: string, cell: number, flip: boolean?)
	Skin.dress(at, "petmarker", { picture = id, cell = cell, flip = flip == true, theme = "forest" })
end

-- Whether a tile has a picture in this cell of itself, for the light that runs over it.
function StallArt.filled(tile: string, x: number, y: number): boolean
	local rows = TILES[tile].rows
	local row = rows[y - 2]
	local i = x - (TILE - #rows[1]) // 2 + 1
	return row ~= nil and i >= 1 and i <= #row and row:sub(i, i) ~= "."
end

return StallArt

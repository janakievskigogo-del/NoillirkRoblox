--!strict
-- A look for every rank: one board shape in eight materials, from grey stone (Unranked) to the winged Ascendant frame.
-- Drawn on Skin's whole-pixel canvas; same drawing code as docs/lobby_preview/src/ranks.js, where it was approved.
-- Ranks count as in RankBadge: 1 Unranked, 2 Bronze ... 8 Ascendant.

local Screen = require(script.Parent.Screen)
local Skin = require(script.Parent.Skin)
local kit = Skin.kit
local set, rect, oct, sprite, key, blob = kit.set, kit.rect, kit.oct, kit.sprite, kit.key, kit.blob
local floor, max, min = math.floor, math.max, math.min

type Look = {
	K: string, -- outline
	hi: string, -- frame, light to dark
	lt: string,
	md: string,
	dk: string,
	sh: string,
	line: { string }, -- the inlay
	face: { string }, -- the panel, top and foot
	on: string, -- its button and progress bar
	ink: string, -- words on that button
	text: string, -- the rank's name
}
local LOOKS: { Look } = {
	{
		K = "#14171f",
		hi = "#8d98ad",
		lt = "#6c778d",
		md = "#525c71",
		dk = "#3f485b",
		sh = "#2c3444",
		line = { "#79859c", "#4c566a" },
		face = { "#151b27", "#1b2331" },
		on = "#6b7890",
		ink = "#ffffff",
		text = "#c4cede",
	},
	{
		K = "#22100a",
		hi = "#ffc79a",
		lt = "#dd8f58",
		md = "#b4683a",
		dk = "#874827",
		sh = "#5b2c17",
		line = { "#ffb478", "#8f4d29" },
		face = { "#1d1720", "#261c23" },
		on = "#d9834a",
		ink = "#fff6ea",
		text = "#ffb478",
	},
	{
		K = "#1a2030",
		hi = "#ffffff",
		lt = "#d3dcee",
		md = "#a3afc8",
		dk = "#76829f",
		sh = "#4e5976",
		line = { "#eef4ff", "#7e8cab" },
		face = { "#151d2e", "#1c263b" },
		on = "#cbd5e8",
		ink = "#1d2537",
		text = "#e4edff",
	},
	{
		K = "#2a1604",
		hi = "#fff3b0",
		lt = "#ffd24d",
		md = "#e8ab2c",
		dk = "#b97a17",
		sh = "#7d4d0e",
		line = { "#fff0a0", "#a86c14" },
		face = { "#1b1a26", "#25212b" },
		on = "#f9c943",
		ink = "#2a1608",
		text = "#ffd24d",
	},
	{
		K = "#062420",
		hi = "#d9fff1",
		lt = "#86ecca",
		md = "#46bd9b",
		dk = "#298570",
		sh = "#18574b",
		line = { "#b6ffe6", "#2a8f78" },
		face = { "#0f1f28", "#152a33" },
		on = "#66dfb8",
		ink = "#06251f",
		text = "#76f5ca",
	},
	{
		K = "#071a38",
		hi = "#e8fbff",
		lt = "#8fe0ff",
		md = "#48aef0",
		dk = "#2877c4",
		sh = "#194c8c",
		line = { "#d3f6ff", "#2f86d6" },
		face = { "#0e1a33", "#142443" },
		on = "#6ad2fb",
		ink = "#06203f",
		text = "#7adcff",
	},
	{
		K = "#1e060c",
		hi = "#ff9d96",
		lt = "#e2474c",
		md = "#b4262f",
		dk = "#7f1722",
		sh = "#4d0c17",
		line = { "#ffcf5a", "#a8641a" },
		face = { "#1a0f18", "#251420" },
		on = "#e0413f",
		ink = "#fff4e6",
		text = "#ff8088",
	},
	{
		K = "#1a0c33",
		hi = "#ffffff",
		lt = "#efe2ff",
		md = "#c3a0f5",
		dk = "#8a5fd0",
		sh = "#54349a",
		line = { "#ffe28a", "#c98a2c" },
		face = { "#150f2b", "#1f163c" },
		on = "#cfa6ff",
		ink = "#24104a",
		text = "#e0bcff",
	},
}

local STUD = { ".KKK.", "KhhlK", "KhlmK", "KlmdK", ".KKK." }
-- The piece standing on a board's name plate, from Gold up.
local TOPS: { [number]: { string } } = {
	[4] = {
		"....K....",
		"...KhK...",
		"...KhK...",
		"KKKKhlKKK",
		"KhhhllllK",
		".KhllllK.",
		"..KlllK..",
		".KllKlmK.",
		".KmK.KmK.",
		"..K...K..",
	},
	[5] = {
		"......K......",
		".....KhK.....",
		"....KhhlK....",
		"...KhhllmK...",
		"..KhhlllmmK..",
		".KhhllllmmdK.",
		".KhhllllmmdK.",
		"..KhlllmmdK..",
		"...KhllmdK...",
		"....KlmdK....",
		".....KdK.....",
		"......K......",
	},
	[6] = {
		"...KKKKKKK...",
		"..KhhhlllmK..",
		".KhhhlllmmmK.",
		"KhhhhlllmmmmK",
		"KKKKKKKKKKKKK",
		".KhhllllmmdK.",
		"..KhlllmmdK..",
		"...KhllmdK...",
		"....KhldK....",
		".....KdK.....",
		"......K......",
	},
	[7] = {
		"...K.....K.....K...",
		"..KhK...KhK...KhK..",
		"..KlK...KlK...KlK..",
		".KhlK..KhllK..KhlK.",
		".KhllKKhlllmKKllmK.",
		".KhlllllrrllllllmK.",
		".KhllllrRRrlllllmK.",
		".KhlllllrrllllllmK.",
		".KmmmmmmmmmmmmmmmK.",
		".KKKKKKKKKKKKKKKKK.",
	},
	[8] = {
		"........K........",
		".......KhK.......",
		".......KhK.......",
		"......KhhlK......",
		"......KhhlK......",
		".....KhhhllK.....",
		"...KKhhhhlllKK...",
		".KKhhhhhhlllmmKK.",
		"...KKhhhllmmKK...",
		"....KKhhlmmK.....",
		"......KhlmK......",
		"......KhlmK......",
		".......KmK.......",
		".......KmK.......",
		"........K........",
	},
}

type Blob = { [number]: string }

-- Swept feathers growing out of a corner. side: -1 left, 1 right; x, y: where the lowest feather leaves the frame.
local function wing(x: number, y: number, side: number, count: number, long: number, R: Look, tip: string?)
	local m: Blob = {}
	for k = 0, count - 1 do
		local length = long - k * max(1, floor(long / (count + 2)))
		local base = y + k * 3
		for i = 0, length - 1 do
			local up = math.round(i * i / (long * 1.15))
			for j = 0, if i > length - 3 then 1 else 2 do
				m[key(x + side * i, base - up + j)] = if i > length - 4 and tip
					then tip
					elseif j == 0 then R.hi
					elseif j == 1 then R.lt
					else R.md
			end
		end
	end
	blob(m, R.K)
end
local function spike(
	m: Blob,
	x: number,
	y: number,
	h: number,
	w: number,
	direction: number,
	hi: string,
	lt: string,
	dk: string
)
	for j = 0, h - 1 do
		local k = max(1, math.round(w * (1 - j / h)))
		local o = floor((w - k) / 2)
		for i = 0, k - 1 do
			m[key(x + o + i, y + direction * j)] = if i == 0 then hi elseif i < k - 1 then lt else dk
		end
	end
end

-- What is carved into the beams. t: beam thickness, s: post thickness, both with the outline.
local function pattern(rank: number, R: Look, w: number, h: number, t: number, s: number)
	local n = t - 2
	if rank == 1 then
		for i = t + 6, w - t - 5, 17 do
			rect(i, 2, 1, n - 1, R.sh)
			rect(i + 1, 2, 1, n - 1, R.lt)
			rect(i - 8, h - n, 1, n - 2, R.sh)
		end
		for j = t + 8, h - t - 1, 15 do
			rect(1, j, s - 1, 1, R.sh)
			rect(w - s, j + 6, s - 1, 1, R.K)
		end
	elseif rank == 2 then
		for i = t + 8, w - t - 7, 16 do
			rect(i, 1, 1, n, R.sh)
			rect(i + 1, 2, 1, n - 1, R.lt)
			rect(i, h - n - 1, 1, n, R.sh)
			if n > 4 then
				rect(i - 7, 3, 2, 2, R.hi)
				set(i - 6, 4, R.dk)
				rect(i - 7, h - 5, 2, 2, R.lt)
			end
		end
		for j = t + 9, h - t - 4, 14 do
			rect(1, j, s - 1, 1, R.sh)
			rect(2, j + 1, s - 2, 1, R.lt)
			rect(w - s, j, s - 1, 1, R.sh)
		end
	elseif rank == 3 or rank == 6 then
		for i = t + 5, w - t - 7, 23 do
			for j = 0, n - 1 do
				set(i + n - j, 1 + j, R.hi)
				set(i + n - j + 1, 1 + j, R.hi)
				set(i + n - j + 4, 1 + j, R.lt)
				set(i + 9 + n - j, h - 1 - n + j, R.lt)
			end
		end
		for j = t + 7, h - t - 7, 21 do
			for i = 0, s - 2 do
				set(1 + i, j + s - i, R.hi)
				set(1 + i, j + s - i + 3, R.lt)
				set(w - s + i, j + 5 + s - i, R.md)
			end
		end
	elseif rank == 4 or rank == 8 then
		local y = 1 + n // 2
		for i = t + 3, w - t - 4 do
			local q = i % 8
			local step, c = if q < 4 then 0 else 1, R.line[if q % 4 == 3 then 1 else 2]
			set(i, y + step, c)
			set(i, h - 1 - y - step, c)
		end
		for j = t + 3, h - t - 4 do
			local q = j % 8
			local step = if q < 4 then 0 else 1
			set(s // 2 + step, j, R.line[if q % 4 == 3 then 1 else 2])
			set(w - 1 - s // 2 - step, j, R.line[2])
		end
	elseif rank == 5 then
		for i = t + 4, w - t - 9, 12 do
			for k = 0, 3 do
				local y = 1 + n // 2 + (if k < 2 then k else 3 - k)
				set(i + k, y - 1, R.hi)
				set(i + k, y, R.sh)
			end
		end
		for j = t + 6, h - t - 7, 10 do
			for k = 0, s - 3 do
				local u = math.round(math.abs(k - (s - 3) / 2))
				set(1 + k, j + u, R.hi)
				set(w - s + k, j + u, R.lt)
			end
		end
	else
		for i = t + 5, w - t - 8, 11 do
			local y = 1 + n // 2
			for k = -2, 2 do
				for q = 0, 2 - math.abs(k) do
					local c = R.line[if q == 0 then 1 else 2]
					set(i + k, y - q, c)
					if q > 0 then
						set(i + k, y + q, c)
					end
					set(i + k, h - 1 - y - q, c)
				end
			end
		end
		for j = t + 8, h - t - 6, 11 do
			rect(2, j, s - 3, 1, R.line[1])
			rect(2, j + 1, s - 3, 1, R.line[2])
			rect(w - s + 1, j, s - 3, 1, R.line[2])
		end
	end
end

local function ornaments(rank: number, R: Look, w: number, h: number, small: boolean)
	local long = not small
	local m: Blob = {}
	local function both(x: number, y: number, tall: number, wide: number, direction: number)
		spike(m, x, y, tall, wide, direction, R.hi, R.lt, R.dk)
		spike(m, w - x - wide, y, tall, wide, direction, R.hi, R.lt, R.dk)
	end
	local function wings(y: number, count: number, length: number, tip: string?)
		wing(1, y, -1, count, length, R, tip)
		wing(w - 2, y, 1, count, length, R, tip)
	end
	if rank == 3 then
		wings(2, 3, if long then 9 else 7)
	elseif rank == 4 then
		wings(2, 3, if long then 10 else 7)
		-- Corner blocks with a red stone.
		for _, x in { -2, w - 8 } do
			for v = 0, 9 do
				for u = 0, 9 do
					local e = min(u, v, 9 - u, 9 - v)
					if (u == 0 or u == 9) and (v == 0 or v == 9) then
						continue
					end
					set(
						x + u,
						h - 8 + v,
						if e == 0 or e == 3
							then R.K
							elseif e == 1 then (if u + v < 9 then R.hi else R.dk)
							elseif e == 2 then R.lt
							else "#ff5a5f"
					)
				end
			end
		end
	elseif rank == 5 then
		wings(2, 4, if long then 12 else 8, R.line[1])
		both(0, h - 1, 6, 7, 1)
	elseif rank == 6 then
		for _, c in { { -3, 4, 11 }, { 1, 5, 17 }, { 6, 4, 9 } } do
			both(c[1], 3, c[3], c[2], -1)
		end
		for _, c in { { -3, 4, 8 }, { 1, 4, 12 }, { 5, 3, 6 } } do
			both(c[1], h - 3, c[3], c[2], 1)
		end
	elseif rank == 7 then
		-- Horns.
		for f = 0, 1 do
			for j = 0, 14 do
				local k = max(1, math.round(6 - j * 0.36))
				local x = math.round(-1 - 3.6 * math.sin(j / 14 * 2.6))
				for i = 0, k - 1 do
					local lit = if f == 1 then k - 1 - i else i
					m[key(if f == 1 then w - 1 - x - i else x + i, 4 - j)] = if lit == 0
						then R.hi
						elseif lit < k - 1 then R.lt
						else R.dk
				end
			end
		end
		both(0, h - 1, 8, 5, 1)
	elseif rank == 8 then
		wings(3, 6, if long then 16 else 10, "#ffe28a")
		both(0, h - 1, 9, 6, 1)
	end
	blob(m, R.K)
end

-- options: rank, thick (beam cells, 8 unless given), deco = 0 (no studs or ornaments), plain (studs only), small.
Skin.register("rank", function(_, w: number, h: number, o: any)
	local rank = o.rank or 1
	local R = LOOKS[rank]
	local t = o.thick or 8
	local s = if t < 5 then t + 1 else t - 1
	local n = t - 2
	kit.seed(31 + rank * 97 + w * 3 + h)
	oct(0, 0, w, h, 3, R.K)
	-- Light falls from the top left: the top and left beams run light to dark, the others the opposite way.
	oct(1, 1, w - 2, h - 2, 3, function(i, j)
		local W, H = w - 2, h - 2
		if j < n then
			return if j == 0 then R.hi elseif j == 1 then R.lt elseif j == n - 1 then R.dk else R.md
		elseif j >= H - n then
			local k = H - 1 - j
			return if k == 0 then R.sh elseif k == 1 then R.dk elseif k == n - 1 then R.lt else R.md
		elseif i < s - 1 then
			return if i == 0 then R.lt elseif i == s - 2 then R.dk else R.md
		end
		local k = W - 1 - i
		return if k == 0 then R.sh elseif k == s - 2 then R.lt else R.dk
	end)
	-- Thin frames stay plain: a pattern has no room there.
	if t >= 5 then
		pattern(rank, R, w, h, t, s)
	end
	local iw, ih = w - 2 * s, h - 2 * t
	oct(s, t - 1, iw, ih + 2, 1, R.K)
	oct(s + 1, t, iw - 2, ih, 1, function(i, j)
		return R.line[if i < 2 and j < ih - 1 or j < 2 and i < iw - 3 then 1 else 2]
	end)
	oct(s + 2, t + 1, iw - 4, ih - 2, 1, R.K)
	local fw, fh = iw - 6, ih - 4
	local split = math.ceil(fh * 0.8)
	for j = 0, fh - 1 do
		local cut = if j == 0 or j == fh - 1 then 1 else 0
		rect(
			s + 3 + cut,
			t + 2 + j,
			fw - 2 * cut,
			1,
			if j == 0 then R.K else R.face[if j >= split then 2 else 1]
		)
	end
	if o.deco == 0 then
		return
	end
	local stud = if rank >= 7
		then { K = R.K, h = "#fff0a0", l = "#ffd24d", m = "#e8ab2c", d = "#b97a17" }
		elseif rank == 1 then { K = R.K, h = R.hi, l = R.lt, m = R.md, d = R.dk }
		else { K = R.K, h = R.line[1], l = R.lt, m = R.md, d = R.line[2] }
	for _, u in { 1, w - 6 } do
		sprite(STUD, u, 1, stud)
		sprite(STUD, u, h - 6, stud)
	end
	if not o.plain then
		ornaments(rank, R, w, h, o.small == true)
	end
end)

-- A button's frame: the box's own colour shows through its face, lit on top and shaded at the foot.
Skin.register("rankbutton", function(_, w: number, h: number, o: any)
	local R = LOOKS[o.rank or 1]
	kit.seed(1)
	oct(0, 0, w, h, 2, R.K)
	oct(1, 1, w - 2, h - 2, 2, function(i, j)
		return if j == 0
			then R.hi
			elseif j == h - 3 then R.sh
			elseif i < 2 then R.lt
			elseif i > w - 5 then R.dk
			elseif j == 1 then R.lt
			else R.md
	end)
	oct(3, 3, w - 6, h - 6, 1, R.K)
	for j = 4, h - 5 do
		local cut = if j == 4 or j == h - 5 then 1 else 0
		local n, v = h - 8, j - 4
		local code = if v == 0
			then "#ffffff@0.35"
			elseif v < n * 0.34 then "#ffffff@0.68"
			elseif v < n * 0.66 then nil
			elseif v < n - 1 then "#000000@0.86"
			else "#000000@0.5"
		for i = 4 + cut, w - 5 - cut do
			set(i, j, code :: any)
		end
	end
end)

Skin.register("ranktop", function(_, _w: number, _h: number, o: any)
	local rows, R = TOPS[o.rank], LOOKS[o.rank]
	local gold = o.rank == 7
	sprite(rows, 0, 0, {
		K = if gold then "#2a1604" else R.K,
		h = if gold then "#fff3b0" else R.hi,
		l = if gold then "#ffd24d" else R.lt,
		m = if gold then "#d48a1c" else R.md,
		d = if gold then "#8f5512" else R.dk,
		r = "#ff6a6a",
		R = "#c42334",
	})
end, function(o: any)
	local rows = TOPS[o.rank]
	return #rows[1], #rows
end)

local RankArt = {}

function RankArt.color(rank: number): Color3
	return Color3.fromHex(LOOKS[rank].text)
end
function RankArt.button(rank: number): (Color3, Color3)
	return Color3.fromHex(LOOKS[rank].on), Color3.fromHex(LOOKS[rank].ink)
end
-- A tier's metal: its outline and five shades. Tiers count from 1.
function RankArt.metal(rank: number): { [string]: string }
	return LOOKS[rank] :: any
end
function RankArt.outline(rank: number): Color3
	return Color3.fromHex(LOOKS[rank].K)
end

-- Frames a box in a rank's look. options: thick, deco, plain, small, cell.
function RankArt.dress(target: GuiObject, rank: number, options: { [string]: any }?)
	local o = table.clone(options or {})
	o.rank, o.theme = rank, "forest"
	Skin.dress(target, "rank", o)
end

-- Turns a box into a rank's button. Its face is a plain frame under the painted rim, returned for hover and press tints.
function RankArt.face(target: GuiObject): Frame
	return Screen.frame(target, {
		Name = "Fill",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 0,
		ZIndex = -6,
	})
end

-- The name plate on a board's top beam, with the rank's own piece on it. `layout` seats it: the plate's centre and
-- size in px; the cells follow the board.
function RankArt.plate(parent: GuiObject, text: string, title: boolean?)
	local plate = Screen.frame(parent, {
		Name = "NamePlate",
		AnchorPoint = Vector2.new(0.5, 0),
		ZIndex = 3,
	})
	local top = Screen.frame(parent, { Name = "Topper", Size = UDim2.fromOffset(1, 1), ZIndex = 2 })
	local label = Screen.label(plate, text, {
		Name = "Title",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -1),
		Font = if title then Enum.Font.Arcade else Enum.Font.BuilderSansExtraBold,
		TextColor3 = Color3.fromHex("#fff3dc"),
	})
	return {
		plate = plate,
		label = label,
		layout = function(
			rank: number,
			x: number,
			y: number,
			w: number,
			h: number,
			cell: number,
			textSize: number,
			bare: boolean? -- no piece on top
		)
			plate.Position, plate.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
			label.Size = UDim2.fromOffset(w - 12 * cell, h - 6 * cell)
			local limit = label:FindFirstChildOfClass("UITextSizeConstraint")
			if limit then
				limit.MaxTextSize = textSize
			end
			RankArt.dress(plate, rank, { thick = 3, deco = 0, cell = cell })
			local rows = TOPS[rank]
			top.Visible = rows ~= nil and not bare
			if top.Visible then
				top.Position = UDim2.fromOffset(x, y + 2 * cell - math.ceil(#rows * cell / 2))
				Skin.dress(top, "ranktop", { rank = rank, cell = cell, theme = "forest" })
			end
			if title then
				label.TextColor3 = RankArt.color(rank)
			end
		end,
	}
end

return RankArt

--!strict
-- Original pixel props for each emote (confetti, tears, clover, trophy...), drawn around a mascot centred
-- on the parent's origin. draw() returns a tick(t) that animates the prop; t is seconds since it began.

local Art = require(script.Parent.World.Art)

local EmoteArt = {}

local PALETTE: { [string]: Color3 } = {
	g = Color3.fromHex("#F2C230"),
	k = Color3.fromHex("#231F20"),
	m = Color3.fromHex("#3FA34D"),
	r = Color3.fromHex("#FF4D8D"),
	c = Color3.fromHex("#B8C2CC"),
	b = Color3.fromHex("#5CB8F0"),
	w = Color3.fromHex("#FFFFFF"),
	y = Color3.fromHex("#FFE36E"),
	n = Color3.fromHex("#2E3A8C"),
	o = Color3.fromHex("#FF9A3C"),
}

local SHAPES: { [string]: { string } } = {
	trophy = { "g.ggg.g", "ggggggg", ".ggggg.", "..ggg..", "...g...", "..ggg..", ".kkkkk." },
	clover = { ".mm.mm.", "mmmmmmm", ".mmmmm.", "mmmmmmm", ".mm.mm.", "...m...", "...m..." },
	flag = { "krrrr", "krrr.", "krr..", "k....", "k....", "k...." },
	cloud = { ".ccc..", "cccccc", "cccccc", ".b.b.b", "b.b.b." },
	question = { ".kkk.", "k...k", "...k.", "..k..", ".....", "..k.." },
	z = { "kkk", "..k", ".k.", "kkk" },
	cap = { "...nw", "..nn.", ".nnn.", "nnnnn" },
	sparkle = { "..y..", "..y..", "yyyyy", "..y..", "..y.." },
	drop = { ".b.", "bbb", "bbb", ".b." },
	bang = { "r", "r", "r", ".", "r" },
	wing = { "w...", "ww..", "www.", "wwww" },
	wingR = { "...w", "..ww", ".www", "wwww" },
}

local function shape(parent: Instance, name: string, x: number, y: number, unit: number?): Frame
	local size = unit or 3
	local layer = Instance.new("Frame")
	layer.BackgroundTransparency = 1
	layer.Size = UDim2.fromOffset(1, 1)
	layer.Position = UDim2.fromOffset(x, y)
	layer.Parent = parent
	for row, line in SHAPES[name] do
		for col = 1, #line do
			local color = PALETTE[line:sub(col, col)]
			if color then
				Art.box(layer, (col - 1) * size, (row - 1) * size, size, size, color)
			end
		end
	end
	return layer
end

function EmoteArt.draw(parent: Instance, id: string): (number) -> ()
	if id == "GG" then
		local bits = {}
		local keys = { "r", "y", "b", "m", "o" }
		for i = 1, 12 do
			local bit = Art.box(parent, 0, 0, 4, 4, PALETTE[keys[i % #keys + 1]])
			bits[i] = bit
		end
		return function(t)
			for i, bit in bits do
				local x = -40 + (i * 37) % 84
				local fall = (t * 40 + i * 13) % 70
				bit.Position = UDim2.fromOffset(x + math.sin(t * 3 + i) * 4, -46 + fall)
				bit.Rotation = t * 200 + i * 30
			end
		end
	elseif id == "Hehehe" then
		local left, right = shape(parent, "drop", -24, -6, 2), shape(parent, "drop", 18, -6, 2)
		return function(t)
			local drip = (t * 18) % 16
			left.Position = UDim2.fromOffset(-24 - drip * 0.4, -6 + drip)
			right.Position = UDim2.fromOffset(18 + drip * 0.4, -6 + drip)
		end
	elseif id == "Nice" then
		local star = shape(parent, "sparkle", 22, -30)
		return function(t)
			star.Rotation = math.sin(t * 4) * 15
			star.Visible = t % 0.8 < 0.6
		end
	elseif id == "Oops" then
		local drop = shape(parent, "drop", 20, -26)
		return function(t)
			drop.Position = UDim2.fromOffset(20, -26 + (t * 10) % 8)
		end
	elseif id == "LetsGo" then
		local flag = shape(parent, "flag", 26, -24)
		return function(t)
			flag.Rotation = math.sin(t * 6) * 8
		end
	elseif id == "SoClose" then
		local cloud = shape(parent, "cloud", -9, -48)
		return function(t)
			cloud.Position = UDim2.fromOffset(-9 + math.sin(t * 1.5) * 3, -48)
		end
	elseif id == "GoodLuck" then
		local clover = shape(parent, "clover", 24, -18)
		return function(t)
			clover.Rotation = math.sin(t * 3) * 10
		end
	elseif id == "Wow" then
		local a, b = shape(parent, "sparkle", -36, -30), shape(parent, "sparkle", 26, -36)
		local bang = shape(parent, "bang", 2, -46)
		return function(t)
			a.Visible = t % 0.6 < 0.4
			b.Visible = not a.Visible
			bang.Position = UDim2.fromOffset(2, -46 - math.abs(math.sin(t * 6)) * 4)
		end
	elseif id == "Hmm" then
		local mark = shape(parent, "question", 18, -42)
		return function(t)
			mark.Rotation = math.sin(t * 2) * 12
		end
	elseif id == "Zzz" then
		shape(parent, "cap", -12, -30)
		local zs =
			{ shape(parent, "z", 14, -24, 2), shape(parent, "z", 22, -36, 3), shape(parent, "z", 32, -50, 4) }
		return function(t)
			for i, z in zs do
				z.Visible = (t * 1.5) % 3 >= i - 1
			end
		end
	elseif id == "SkyHigh" then
		local left, right = shape(parent, "wing", -36, -12), shape(parent, "wingR", 24, -12)
		shape(parent, "cloud", -9, 18)
		return function(t)
			local flap = math.sin(t * 8) * 14
			left.Rotation, right.Rotation = flap, -flap
		end
	elseif id == "Bravo" then
		local trophy = shape(parent, "trophy", 22, -24)
		local shine = shape(parent, "sparkle", 38, -36, 2)
		return function(t)
			trophy.Position = UDim2.fromOffset(22, -24 - math.abs(math.sin(t * 4)) * 4)
			shine.Visible = t % 0.7 < 0.35
		end
	end
	return function() end
end

return EmoteArt

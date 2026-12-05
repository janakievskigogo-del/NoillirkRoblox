--!strict
local Pixel = require(script.Parent.Pixel)
local Screen = require(script.Parent.Parent.Screen)

-- Right-hand artwork, mirrored across the thorax. The forewing sweeps out to the head's height.
local FOREWING = {
	".......kkkk.",
	".....kkwlwkk",
	"...kkllkbbwk",
	"..kllgkllbwk",
	".klggkbbbsk.",
	"klggkbbsswk.",
	"kggkbbsskk..",
	"kgbbksswk...",
	"kbbsskk.....",
	"kkkk........",
}
local HINDWING = {
	"kkkk.....",
	"kgblkk...",
	"kglkbskk.",
	".kgbkbwwk",
	".kbbksbsk",
	"..kssbswk",
	"...kwwsk.",
	"....kkk..",
}

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#F28C28", "#C4561A", "#FFB347", "#4F454B", nil, {
		palette = {
			k = Color3.fromHex("#1A1A1A"),
			g = Color3.fromHex("#FFD166"),
			w = Color3.fromHex("#FFF9ED"),
		},
		outline = Color3.fromHex("#0B0B12"),
	}, "scanlines")
	model.Name = "MonarchModel"
	local wings = {}
	for _, side in { -1, 1 } do
		local pair = Screen.frame(model, { Name = "WingSurface", Size = UDim2.fromOffset(1, 1) })
		local function membrane(name: string, y: number, rows: { string }): Frame
			local glyphs = if side > 0 then rows else table.clone(rows)
			if side < 0 then
				for index, row in rows do
					glyphs[index] = string.reverse(row)
				end
			end
			local panel = Pixel.hinge(part(if side > 0 then 0 else -#rows[1] * 3, y, glyphs), 0, 0, true)
			panel.Name, panel.Parent = name, pair
			return panel
		end
		local hind = membrane("Hindwing", 0, HINDWING)
		local fore = membrane("Forewing", -18, FOREWING)
		table.insert(wings, { pair = pair, fore = fore, hind = hind, side = side })
	end

	local abdomen = part(-4, -3, { "kak", "waw", "kak", "kak", ".k." })
	abdomen.Name = "Abdomen"
	local thorax = part(-7, -9, { ".kak.", "kkakk", "kwawk", ".kak." })
	thorax.Name = "Thorax"
	local head = part(-7, -18, { ".kak.", "kwawk", ".kkk." })
	head.Name = "Head"
	part(-13, -33, { ".ak...ka.", "ak.....ka", ".kk...kk.", "...k.k...", "...k.k..." }).Name = "Antennae"

	return model,
		Pixel.motion(function(t, _energy, _flinch, lift)
			local cycle = t * 4.4
			local fold = 0.5 - 0.5 * math.cos(cycle)
			local lag = 0.5 - 0.5 * math.cos(cycle - 0.38)
			for _, wing in wings do
				wing.fore.Rotation = wing.side * (-4 + fold * (8 + lift * 4))
				wing.hind.Rotation = wing.side * (-2 + lag * (7 + lift * 3))
				Pixel.fade(wing.pair, lift ^ 3)
			end
		end, { model = model, crouch = 2, rise = 2, pitch = -2, stopPitch = 4 })
end

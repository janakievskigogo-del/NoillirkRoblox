--!strict
-- Ladybug (GROUNDED): red spotted wing cases, black head, cream eye highlights.
local Pixel = require(script.Parent.Pixel)

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#D7322E", "#8E1F1F", "#FF6D59", "#3A2A2A", nil, {
		palette = { k = Color3.fromHex("#211B25") },
		outline = Color3.fromHex("#0B0B12"),
	}, "scanlines")

	part(-15, 15, { "k.k.....k.k", ".k.......k." })
	local body = part(-16.5, -6, {
		"...aaaaa...",
		".aakaaaka..",
		".aakaaakaa.",
		".akkaaakka.",
		".kkaaaakkk.",
		"..kkkkkkk..",
		"...kkkkk...",
		"....kkk....",
	})
	body.Name = "Body"
	part(-4.5, -6, { ".k.", "lks", "bks", "bks", "bks", "sks", ".k." }).Name = "ShellSeam"
	-- The two spotted shell halves are the moving parts in a climb. Each hinges at the shoulder
	-- (side * 9, 2); the climb spectacle drives these pivots.
	local leftShell = part(-21, -6, {
		"..wllb.",
		".llkbbb",
		"llbbkbb",
		"bkbbbbs",
		"bbbksss",
		".bbbsss",
		"..ssss.",
	})
	local rightShell = part(0.5, -6, {
		".bllw..",
		"bbbkll.",
		"bbbkbll",
		"sbbbbkb",
		"ssskbbb",
		"sssbbb.",
		".ssss..",
	})
	leftShell.Name, rightShell.Name = "WingSurface", "WingSurface"
	Pixel.hinge(leftShell, -9, 2).Name = "ShellLeft"
	Pixel.hinge(rightShell, 9, 2).Name = "ShellRight"
	part(-10, -15, { ".kakak.", "kwkakwk", "kkkkkkk" }).Name = "Head"
	local antennae = part(-7, -21, { "k...k", ".k.k." })

	return model,
		Pixel.motion(function(t, _energy, flinch)
			antennae.Position = UDim2.fromOffset(-7, -21 + flinch * 2 + math.sin(t * 2))
		end, { model = model, crouch = 5, rise = 4, pitch = -5, stopPitch = 11 })
end

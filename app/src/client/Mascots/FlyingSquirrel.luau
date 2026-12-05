--!strict
local Pixel = require(script.Parent.Pixel)
local Ui = require(script.Parent.Parent.Ui)

-- The forepaw and hind paw form the two outer corners of each filled patagium.
local RIGHT_MEMBRANE = {
	"..........llbb.",
	"........lrwlbbw",
	".....rllrrlabb.",
	"..lrrrraallbs..",
	"llraaarraablbs.",
	"lraaaabrrballs.",
	"lraabbbbarlabb.",
	"laabbbabbbarlbs",
	"aaabbbbbabbarbd",
	"aabbbbbbbbabsd.",
	"aabbabbbbabbds.",
	"abbbbbbsssbds..",
	"abbbssdssbbs...",
	".bbdsrlbbbs....",
	"..dsrrlbwbb....",
	"....dsbbwb.....",
	"......dds......",
}

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#A96239", "#774735", "#E3A66A", "#CE8754", 0.78, {
		palette = { r = Color3.fromHex("#F2BB7E"), d = Color3.fromHex("#59382F") },
		outline = Color3.fromHex("#0B0B12"),
	}, "scanlines")

	local leftRows: { string } = {}
	for i, row in RIGHT_MEMBRANE do
		leftRows[i] = string.reverse(row)
	end
	local left = Pixel.hinge(part(-52, -22, leftRows), -8, -2)
	local right = Pixel.hinge(part(7, -22, RIGHT_MEMBRANE), 8, -2)
	left.Name, right.Name = "WingSurface", "WingSurface"
	local leftSpan: UIScale = Ui.make("UIScale", { Parent = left })
	local rightSpan: UIScale = Ui.make("UIScale", { Parent = right })

	-- The belly and the curled tail share the same silhouette.
	part(-39, -4, {
		"...........sbbbs..",
		"..........bllllbs.",
		".........bllwwllbs",
		".........bllwwllbs",
		".........bllwllbbs",
		".........bllwlbbs.",
		"..lwl....blbbbbs..",
		".lwlbb...lbbbs....",
		"lwlbbbl.lbbs......",
		"llbbbbllbbbs......",
		".lbbbbbbbbbs......",
		"..lbbbbsbbs.......",
		"...sbbssbs........",
		"....sssss.........",
	})
	local head = Pixel.hinge(
		part(-15, -26, {
			".ll.....ll.",
			"labl...lbal",
			"lbbblllbbbl",
			".blllllllb.",
			"bbklllllkbb",
			"bkwllwllwkb",
			"blwlkkwlllb",
			".bwwllwwlb.",
			"..bwwwwlb..",
			"...sbbbs...",
		}),
		0,
		-7
	)

	return model,
		Pixel.motion(function(t, _energy, flinch, lift, brake)
			local bank = math.sin(t * 2.1)
			local wave = math.sin(t * 5) * lift
			local billow = wave * 5
			model.Position = UDim2.fromOffset(0, 1.8 * bank + 4 * flinch)
			model.Rotation = bank * (1.5 + lift * 4) + flinch * 8
			local flare = 6 - 8 * lift + 23 * brake
			left.Rotation, right.Rotation = -flare + billow, flare - billow
			leftSpan.Scale = 1 + 0.045 * lift + 0.035 * wave + 0.1 * brake
			rightSpan.Scale = 1 + 0.045 * lift - 0.035 * wave + 0.1 * brake
			head.Rotation = 4 * lift - bank * 2
		end, { model = model, crouch = 4, rise = 8, pitch = -13, stopPitch = 24 })
end

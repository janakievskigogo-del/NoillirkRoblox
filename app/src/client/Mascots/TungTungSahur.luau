--!strict
-- Tung-Tung Sahur, the flagship Robux mascot, in richly shaded pixel art: a tall, slender kentongan of
-- golden oak with five-band cylinder shading (rim falloff, sunlit highlight, warm core, mid-amber turn,
-- deep edge shadow), bevelled top and bottom rims and vertical grain. A happy, slightly goofy face with
-- no eyebrows and no nose: big bright eyes with glints and a soft lower rim, and an open grin.
-- Smooth slender arms end in rounded fists and skinny legs end in compact, smooth bare feet. Every
-- shape is a grid of 3 px cells with a 1 px #0B101B outline; nothing is a circle.
-- His right arm hinges at the shoulder as "Mallet" and the bat hinges in its fist as "BatGrip" (the
-- spectacle, room banner and impact anchor find those layers by name). Kit.tungSwing gives both angles:
-- a ready batter stance with the bat up and out at about 45 degrees, then the coil, smash and
-- follow-through.
local Pixel = require(script.Parent.Pixel)
local Kit = require(script.Parent.Parent.Spectacles.Kit)

local STYLE = {
	palette = {
		l = Color3.fromHex("#DDA15E"), -- sunlit wood highlight
		b = Color3.fromHex("#B97A3D"), -- golden-oak core
		m = Color3.fromHex("#9E622B"), -- mid-amber turn, rim falloff and grain
		s = Color3.fromHex("#6E3F16"), -- deep curved edge shadow
		e = Color3.fromHex("#EDB878"), -- top rim light
		u = Color3.fromHex("#8C5320"), -- limb shade
		w = Color3.fromHex("#FFFFFF"), -- eyes
		q = Color3.fromHex("#DCD2C4"), -- soft lower eye rim
		k = Color3.fromHex("#0B101B"), -- pupils, grin
		c = Color3.fromHex("#D08A5C"), -- warm cheeks
		t = Color3.fromHex("#FFF3DE"), -- teeth
		a = Color3.fromHex("#A8682A"), -- bat
		h = Color3.fromHex("#D4914B"), -- bat sheen
		z = Color3.fromHex("#6E3F16"), -- bat underside and knob
	},
	outline = Color3.fromHex("#0B101B"),
}

-- 11 x 26 cells.
local BODY = {
	"..eeeeeee..",
	".ellllllbm.",
	"mllbbbbbbms",
	"mllbbbbbbms",
	"mlbbbbbbbms",
	"mbwwbbbwwbs",
	"mwwkwbwwkws",
	"mwkkwbwkkws",
	"mbqqbbbqqbs",
	"mlcbbbbbcms",
	"mlbbbbbbkms",
	"mlkbbbbbkms",
	"mlbktttkbms",
	"mlbbkkkbbms",
	"mlbbbbbbbms",
	"mllbbmbbbms",
	"mllbbmbbmms",
	"mlbbbbbbmms",
	"mlbmbbbbmms",
	"mlbmbbbmbms",
	"mllbbbbmbms",
	"mllbbmbbbms",
	"mlbbbmbbbms",
	"mlbbbbbbbms",
	".mbbbbbbbs.",
	"..msssssm..",
}

-- Eyelids for the blink: wood over each eye with a closed lash line. Drawn without an outline.
local LIDS = {
	"bbbb.bbbb",
	"bbbb.bbbb",
	"mkkm.mkkm",
	"bbbb.bbbb",
}

-- Right arm (hinged at the shoulder), the rounded fist drawn over the handle, and the tapered bat as
-- its own layer hinged in the fist ("BatGrip"), drawn pointing down: knob, slim handle, throat, barrel.
local ARM = {
	".bu",
	".bu",
	".bu",
	".bu",
	".bu",
	".bu",
	".bu",
}
local FIST = {
	".lbu",
	"lbbbu",
	"mbbbu",
	".muu",
}
local BAT = {
	".zz..",
	".ha..",
	".ha..",
	".ha..",
	".ha..",
	".ha..",
	".ha..",
	".ha..",
	".haz.",
	"hhaz.",
	"hhaaz",
	"hhaaz",
	"hhaaz",
	"hhaaz",
	"hhaaz",
	"hhaaz",
	"hhaaz",
	"hhaaz",
	".haz.",
}

-- Relaxed left arm ending in a rounded hand.
local FREE_ARM = {
	"bu..",
	"bu..",
	"bu..",
	"bu..",
	"bu..",
	"bu..",
	"bu..",
	"lbbu",
	"mbbu",
	".mu.",
}

-- Compact, smooth bare feet: rounded heel and front, no toes.
local LEFT_FOOT = {
	"...bu.",
	".lbbbu",
	"lbbbbu",
	".uuuu.",
}
local RIGHT_FOOT = {
	".ub...",
	"ubbbl.",
	"ubbbbl",
	".uuuu.",
}

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#B97A3D", "#6E3F16", "#DDA15E", "#A8682A", nil, STYLE, "scanlines")
	model.Name = "TungTungRig"
	local leg = { "bu", "bu", "bu", "bu", "bu", "bu", "bu", "bu" }
	part(-9, 18, leg)
	part(3, 18, leg)
	part(-18, 39, LEFT_FOOT)
	part(0, 39, RIGHT_FOOT)
	local leftArm = Pixel.hinge(part(-22, -30, FREE_ARM), -19, -30)
	leftArm.Name = "LeftArm"
	local body = part(-16, -57, BODY)
	-- Lids sit over both eyes (body columns 2-10, rows 6-9) and only show for a blink.
	local lids = part(-13, -42, LIDS, 0)
	lids.Name = "Blink"
	lids.Visible = false
	local mallet = Pixel.hinge(part(14, -30, ARM), 20, -30)
	mallet.Name = "Mallet"
	-- The bat hinges at the grip (handle row 3) and sits in the fist, 25.5 px down the arm.
	local grip = Pixel.hinge(part(0, 0, BAT), 6, 7.5)
	grip.Name = "BatGrip"
	grip.Parent = mallet
	grip.Position = UDim2.fromOffset(1.5, 25.5)
	local fist = part(15, -10, FIST)
	fist.Parent = mallet
	fist.Position = UDim2.fromOffset(15 - 20, -10 + 30)

	-- Everything above the hips bobs together; the legs and feet stay planted.
	local bobbing = { body, lids, leftArm, mallet }
	local rest: { UDim2 } = {}
	for i, layer in bobbing do
		rest[i] = layer.Position
	end

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local lively = math.clamp(energy, 0, 1)
			-- A happy rhythmic bounce, in whole pixels so the pixel art stays crisp.
			local bob = math.round((math.abs(math.sin(t * 2.6)) * 3 - 1.5) * lively)
			for i, layer in bobbing do
				layer.Position = rest[i] + UDim2.fromOffset(0, bob)
			end
			lids.Visible = (t % 3.3) < 0.14 or flinch > 0.5
			-- The bat rests in his fist with a small swing; the free arm sways against it.
			-- Ready batter stance: arm down by his side, bat held up and out at about 45 degrees.
			local arm, bat = Kit.tungSwing(0)
			mallet.Rotation = arm + math.sin(t * 1.9) * 4 * lively - lift * 6
			grip.Rotation = bat + math.sin(t * 1.9 + 0.6) * 5 * lively
			leftArm.Rotation = math.sin(t * 1.7 + 1) * (6 + lift * 5) - flinch * 8
		end, { model = model, crouch = 6, rise = 4, pitch = -5, stopPitch = 13 })
end

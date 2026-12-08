--!strict
local Pixel = require(script.Parent.Pixel)
local Kit = require(script.Parent.Parent.Spectacles.Kit)

local GOLD = Color3.fromHex("#FFCD58")
local VERMILION = Color3.fromHex("#DE5C47")

return function(parent: Instance): (Frame, Pixel.Animate)
	local model, part = Pixel.rig(parent, "#EEA842", "#C7554B", "#FFF1AE", "#F9754F")

	-- Only the live stage (Home and the Shop preview) carries the idle golden tail trail. Cards, banners and
	-- every other thumbnail show the plain fish. The climb spectacle draws the same trail, so this hands over.
	local trail: Frame? = nil
	local trailBody: ((number) -> ())?
	local trailScales: ((number) -> ())?
	if parent.Name == "StageBody" then
		trail = Kit.group(model, -8, 7)
		trail.Rotation = 163
		trailBody = Kit.ribbon(trail, 0, 0, 66, 8, 12, GOLD, 10)
		trailScales = Kit.ribbon(trail, 0, 0, 60, 8, 4, VERMILION, 9)
	end

	local tail = part(-23, -15, {
		"a.......",
		"aa......",
		"ala.....",
		".aaa....",
		"..abbss.",
		"..aabbs.",
		".aab....",
		".as.....",
	})
	part(-15, -10, {
		".....aa.......",
		"...aasaa......",
		".ablblbbll....",
		"sllbbllblkwl..",
		".sabbabalblll.",
		"..sslbblblls..",
		"....sabsss....",
		".....aab......",
	})

	return model,
		Pixel.motion(function(t, energy, flinch, lift)
			local bob = math.sin(t * 2.8) * 2.1 * energy
			model.Position = UDim2.fromOffset(0, bob - 3 * lift + 4 * flinch)
			tail.Rotation = math.sin(t * 4.2) * (7 + 9 * lift)
			-- Idle swims level; the climb keeps its sway and upward angle.
			local climb = math.min(1, lift * 4)
			model.Rotation = (math.sin(t * 2.6) * 4 - 7 * lift) * climb + 9 * flinch
			if trail and trailBody and trailScales then
				trail.Visible = lift < 0.05
				if trail.Visible then
					trail.Rotation = 163 + math.sin(t * 3) * 4
					trailBody(t * 3)
					trailScales(t * 3)
				end
			end
		end, { model = model, crouch = 4, rise = 4, pitch = -6, stopPitch = 14 })
end

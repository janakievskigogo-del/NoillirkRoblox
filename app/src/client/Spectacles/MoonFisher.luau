--!strict
local Kit = require(script.Parent.Kit)
local Pixel = require(script.Parent.Parent.Mascots.Pixel)
local Screen = require(script.Parent.Parent.Screen)

local CATCH = {
	"...l...",
	"..lbl..",
	"lllblls",
	".lbkbs.",
	"..bbs..",
	".ls.ss.",
}

return function(_kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local lure = Kit.bodyAnchor(ctx.body, "Lure", ctx.front)
	local rod = ctx.body and ctx.body:FindFirstChild("FishingRod", true)
	local caught, part =
		Pixel.rig(ctx.front, "#FFD84D", "#C998EA", "#FFF3B0", "#B2D7FF", 0.65, nil, "scanlines")
	caught.Name = "StarCatch"
	caught.Visible = false
	local star = part(-10, -13, CATCH)
	local glints: { Frame } = {}
	for i = 1, 4 do
		glints[i] = Screen.frame(caught, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(2, 2),
			Rotation = 45,
			BackgroundColor3 = if i % 2 == 0 then Color3.fromHex("#FFF3B0") else Color3.fromHex("#B2D7FF"),
		})
	end

	return {
		frequency = 1.52,
		step = function() end,
		afterBody = function()
			local angle = if rod and rod:IsA("Frame") then rod.Rotation else 0
			local pull = math.clamp((-angle - 8) / 18, 0, 1)
			caught.Visible = not ctx.reduceMotion() and pull > 0.02
			if not caught.Visible then
				return
			end
			local point = lure()
			caught.Position = UDim2.fromOffset(point.X - 3, point.Y - 6)
			star.Rotation = -25 + 38 * pull
			Pixel.fade(star, 1 - pull)
			for i, glint in glints do
				local angleAround = i * math.pi / 2 + pull
				local radius = 7 + pull * 9
				glint.Position =
					UDim2.fromOffset(math.cos(angleAround) * radius, math.sin(angleAround) * radius - 5)
				glint.BackgroundTransparency = 1 - pull
			end
		end,
	}
end

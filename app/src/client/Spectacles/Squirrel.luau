--!strict
local Kit = require(script.Parent.Kit)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)

local INK = Color3.fromHex("#302018")
local ACORN = { "#F8CC83", "#CA8242", "#8B4625" }
local CAP = { "#C68C54", "#9C5F34", "#613E2A" }
local HAZELNUT = { "#F5B871", "#B66637", "#784124" }
local LEAF = { "#E1D475", "#A6AE53", "#677E3F" }
local TOP, BOTTOM = -54, 49

local function tile(parent: Instance, x: number, y: number, w: number, h: number, ramp: { string }): Frame
	local frame = Screen.frame(parent, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
	})
	local hi, mid, lo = Color3.fromHex(ramp[1]), Color3.fromHex(ramp[2]), Color3.fromHex(ramp[3])
	local keys = {
		ColorSequenceKeypoint.new(0, hi),
		ColorSequenceKeypoint.new(0.25, hi),
		ColorSequenceKeypoint.new(0.26, mid),
		ColorSequenceKeypoint.new(0.70, mid),
		ColorSequenceKeypoint.new(0.71, lo),
		ColorSequenceKeypoint.new(1, lo),
	}
	assert(#keys <= 20, "Squirrel sprite color ramps exceed the Roblox keypoint limit")
	Ui.make("UIGradient", { Color = ColorSequence.new(keys), Rotation = 55, Parent = frame })
	Ui.stroke(INK, 1).Parent = frame
	return frame
end

return function(_kit: Kit.Tools, ctx: Kit.Context): Kit.Recipe
	local falling = {}
	for i, x in { -50, 42, -31, 57, -67, 25 } do
		local root: Frame
		local leaf = i > 4
		if i <= 2 then
			root = tile(ctx.back, x, 0, 9, 7, ACORN)
			root.Name = "FallingAcorn"
			tile(root, 4.5, 7, 5, 2, ACORN)
			tile(root, 4.5, 0, 11, 4, CAP).Name = "AcornCap"
		elseif not leaf then
			root = tile(ctx.back, x, 0, 8, 7, HAZELNUT)
			root.Name = "FallingHazelnut"
			tile(root, 4, 0, 5, 3, HAZELNUT)
		else
			root = tile(ctx.back, x, 0, 7, 3, LEAF)
			root.Name = "FallingLeaf"
			tile(root, 7, 1, 3, 2, LEAF)
		end
		root.Visible = false
		table.insert(falling, { root = root, x = x, leaf = leaf })
	end
	local function hide()
		for _, item in falling do
			item.root.Visible = false
		end
	end
	return {
		frequency = 1.25,
		visibility = function(visible)
			if not visible then
				hide()
			end
		end,
		rest = hide,
		step = function(_dt, t)
			for i, item in falling do
				local speed = if item.leaf then 25 + i else 39 + i * 6
				local y = TOP + (t * speed + i * 23) % (BOTTOM - TOP)
				local wave = math.sin(t * 3.2 + i * 2)
				local x = item.x + wave * (if item.leaf then 8 else 3)
				item.root.Position = UDim2.fromOffset(math.round(x), math.round(y))
				item.root.Rotation = if item.leaf then 55 * wave else (t * (75 + i * 22) + i * 37) % 360
				item.root.Visible = true
			end
		end,
	}
end

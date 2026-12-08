--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Art = require(script.Parent.World.Art)
local Screen = require(script.Parent.Screen)

local DEFAULT_BALLOONS = {
	Color3.fromHex("#83BDEA"),
	Color3.fromHex("#F2C75E"),
	Color3.fromHex("#EE9FB7"),
	Color3.fromHex("#A6D6A7"),
}
local OUTLINE = Color3.fromHex("#302B37")

local patterns: { [string]: { { number } } } = {
	Sunrise = { { -11, -6, 22, 3 }, { -8, 1, 16, 2 } },
	Mint = { { -10, -8, 5, 3 }, { -6, -5, 5, 3 }, { -2, -2, 5, 3 }, { 2, -5, 5, 3 }, { 6, -8, 5, 3 } },
	Grape = { { -11, -5, 22, 4 }, { -10, -1, 20, 5 }, { -8, 4, 16, 6 } },
	Ember = { { -6, 1, 10, 6 }, { -4, -5, 4, 8 }, { 1, -9, 3, 13 }, { 4, -1, 3, 6 } },
	Polka = { { -9, -8, 4, 4 }, { 3, -10, 4, 4 }, { -2, -2, 4, 4 }, { 6, 4, 4, 4 }, { -8, 6, 4, 4 } },
	Starlight = { { -1, -11, 3, 17 }, { -7, -5, 15, 3 }, { -4, -7, 9, 7 } },
}
return function(root: Frame)
	local bundle = Screen.frame(root, { Name = "BalloonBundle", Size = UDim2.fromOffset(1, 1) })
	local balloons = {}
	local anchor: Frame? = nil
	local anchorCheck = -1
	for i = 1, 4 do
		local form = Screen.frame(bundle, { Size = UDim2.fromOffset(1, 1), Visible = false })
		local stringLine = Art.box(bundle, 0, 0, 1, 1, Color3.fromHex("#EBDBBD"))
		stringLine.Visible = false
		stringLine.AnchorPoint = Vector2.new(0.5, 0.5)

		Art.box(form, -15, -18, 30, 31, OUTLINE)
		Art.box(form, -10, -23, 20, 41, OUTLINE)
		Art.box(form, -4, 18, 8, 5, OUTLINE)
		local fills = {
			Art.box(form, -12, -17, 24, 28, DEFAULT_BALLOONS[i]),
			Art.box(form, -9, -20, 18, 35, DEFAULT_BALLOONS[i]),
			Art.box(form, -5, 12, 10, 5, DEFAULT_BALLOONS[i]),
		}
		Art.box(form, -8, -15, 5, 8, Color3.fromHex("#FFF1DF"))
		Art.box(form, -8, -5, 3, 3, Color3.fromHex("#FFF1DF"))
		local marks: { Frame } = {}
		for j = 1, 5 do
			marks[j] = Art.box(form, 0, 0, 1, 1, OUTLINE)
		end
		table.insert(balloons, { form = form, line = stringLine, fills = fills, marks = marks })
		form.ZIndex, stringLine.ZIndex = 2, 1
	end

	local function skin(id: string)
		local shape = patterns[id] or patterns.Sunrise
		local base = Config.Skins[1].color
		for _, item in Config.Skins do
			if item.id == id then
				base = item.color
			end
		end
		for i, balloon in balloons do
			local color = if id == "Sunrise"
				then DEFAULT_BALLOONS[i]
				else base:Lerp(DEFAULT_BALLOONS[i], (i - 1) * 0.12)
			for _, fill in balloon.fills do
				fill.BackgroundColor3 = color
			end
			for j, mark in balloon.marks do
				local rect = shape[j]
				mark.Visible = rect ~= nil
				if rect then
					mark.Position = UDim2.fromOffset(rect[1], rect[2])
					mark.Size = UDim2.fromOffset(rect[3], rect[4])
					mark.BackgroundColor3 = if id == "Ember" or id == "Starlight"
						then Color3.fromHex("#FFF0AC")
						else color:Lerp(
							Color3.fromHex("#FFF3DD"),
							if id == "Grape" then j * 0.19 else 0.55
						)
				end
			end
		end
	end
	local function update(time: number, count: number, climb: number, hideAll: boolean, hidden: number)
		-- A sprite can mark where the strings end with a "BalloonAnchor" frame (the Pond Frog does).
		if anchor and not anchor:IsDescendantOf(root) then
			anchor = nil
		end
		if not anchor and time - anchorCheck > 0.5 then
			anchorCheck = time
			local found = root:FindFirstChild("BalloonAnchor", true)
			anchor = if found and found:IsA("Frame") then found else nil
		end
		local ax, ay = 0, 0
		if anchor then
			local scale = math.max(bundle.AbsoluteSize.X, 0.001)
			local point = anchor.AbsolutePosition + anchor.AbsoluteSize / 2 - bundle.AbsolutePosition
			ax, ay = point.X / scale, point.Y / scale
		end
		for i, balloon in balloons do
			local hiddenByPop = hideAll or i == hidden
			local visible = i <= count and not hiddenByPop
			balloon.form.Visible, balloon.line.Visible = visible, visible
			if visible then
				-- Lift tilt: on a fast climb the cluster fans out and leans with the rush.
				local side = i - (count + 1) / 2
				local x = side * (31 + climb * 8) + math.sin(time * 1.4 + i) * 4
				local y = -69 - (if i == 2 then 15 else 0) - math.sin(time * 1.9 + i) * 5 - climb * 13
				balloon.form.Position = UDim2.fromOffset(x, y)
				balloon.form.Rotation = math.sin(time * 1.8 + i) * 7 * (1 - climb * 0.5) + side * climb * 14
				local dx, dy = x - ax, y + 23 - ay
				balloon.line.Position = UDim2.fromOffset(ax + dx / 2, ay + dy / 2)
				balloon.line.Size = UDim2.fromOffset(1, math.sqrt(dx * dx + dy * dy))
				balloon.line.Rotation = -math.deg(math.atan2(dx, dy))
			end
		end
	end
	return {
		root = bundle,
		skin = skin,
		update = update,
		position = function(index: number)
			return balloons[index].form.Position
		end,
		destroy = function()
			bundle:Destroy()
		end,
	}
end

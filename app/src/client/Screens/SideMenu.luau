--!strict
-- The lobby's small square buttons on the left, each with its name on its own foot: SHOP and TOP 100. A new one
-- needs an entry in ORDER and LABELS and a picture in StallArt's TILES; the squares fill a column from the top, then start the next one.

local RunService = game:GetService("RunService")
local RewardArt = require(script.Parent.Parent.RewardArt)
local Screen = require(script.Parent.Parent.Screen)
local StallArt = require(script.Parent.Parent.StallArt)

local SideMenu = {}

local ORDER = { "Shop", "Top" }
-- Its name, and how big on monitors and on phones.
local LABELS: { [string]: { any } } = { Shop = { "SHOP", 16.5, 11.5 }, Top = { "TOP 100", 15, 10.5 } }
-- In art cells: a square, and the way to the next one.
local SIDE, STEP = 27, 32
SideMenu.STEP = STEP

local function square(parent: GuiObject, key: string, action: () -> ())
	local button = Screen.button(parent, "", action, {
		Name = key,
		Skin = false,
		Outlined = false,
		BackgroundTransparency = 1,
	})
	-- Screen's hover would fill the whole box; only the square lights up.
	button:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function()
		if button.BackgroundTransparency ~= 1 then
			button.BackgroundTransparency = 1
		end
	end)
	local art = Screen.frame(button, { Name = "Art", Size = UDim2.fromScale(1, 1) })
	art:SetAttribute("Rest", UDim2.new())
	local light = Screen.frame(art, {
		Name = "Light",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.86,
		Visible = false,
		ZIndex = 2,
	})
	local label: TextLabel? = nil
	local shut, cell = false, 3
	for signal, on in
		{
			[button.MouseEnter] = true,
			[button.SelectionGained] = true,
			[button.MouseLeave] = false,
			[button.SelectionLost] = false,
		} :: { [any]: boolean }
	do
		signal:Connect(function()
			light.Visible = on
		end)
	end
	local function paint()
		Screen.dress(art, "tile", { goods = key, shut = shut, cell = cell, theme = "forest" })
		if label then
			label.TextColor3 = if shut then Color3.fromHex("#AEB8CA") else Color3.fromHex("#FFFAF0")
		end
	end
	return {
		button = button,
		art = art,
		lock = function(on: boolean)
			if shut ~= on then
				shut = on
				paint()
			end
		end,
		-- The padlock sits on the square's upper right corner, clear of the name.
		lockSpot = function(): (UDim2, number)
			return UDim2.fromOffset((SIDE - 4) * cell, 3 * cell), 0.8 * cell
		end,
		layout = function(size: number, x: number, y: number)
			cell = size
			button.Position = UDim2.fromOffset(x, y)
			button.Size = UDim2.fromOffset(SIDE * cell, SIDE * cell)
			art.Size = UDim2.fromOffset(SIDE * cell, SIDE * cell)
			light.Position = UDim2.fromOffset(2 * cell, 2 * cell)
			light.Size = UDim2.fromOffset(23 * cell, 13 * cell)
			if label then
				label:Destroy()
			end
			label = RewardArt.words(
				art,
				LABELS[key][1],
				SIDE * cell / 2,
				(SIDE - 6.6) * cell,
				if cell == 2 then LABELS[key][3] else LABELS[key][2] * cell / 3,
				{
					name = "Title",
					max = (SIDE - (if key == "Shop" then 4 else 5)) * cell,
					line = math.max(2, cell - 0.5),
				}
			)
			paint()
		end,
	}
end

function SideMenu.create(parent: GuiObject, actions: { [string]: () -> () })
	local root = Screen.frame(parent, { Name = "SideMenu" })
	local squares: { [string]: typeof(square(root, "Shop", function() end)) } = {}
	for _, key in ORDER do
		squares[key] = square(root, key, actions[key])
	end
	-- Now and then a light runs over the trophy: two cells in every row, only where the trophy is.
	local gleam = {}
	for row = 1, 11 do
		for i = 1, 2 do
			gleam[(row - 1) * 2 + i] = Screen.frame(squares.Top.art, {
				Name = "Gleam",
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.45,
				Visible = false,
				ZIndex = 2,
			})
		end
	end
	local trophyCell, seen = 3, -1
	RunService.Heartbeat:Connect(function()
		local u = os.clock() * 0.3 % 2
		local at = if u < 1 and root.Visible and not Screen.reduceMotion then math.floor(u * 30) else -1
		if at == seen then
			return
		end
		seen = at
		for i, spark in gleam do
			local row, column = (i - 1) // 2, (i - 1) % 2
			local x, y = math.round(4 + at - row * 0.6) + column, 3 + row
			spark.Visible = at >= 0 and StallArt.filled("Top", x, y)
			spark.Position = UDim2.fromOffset(x * trophyCell, y * trophyCell)
			spark.Size = UDim2.fromOffset(trophyCell, trophyCell)
		end
	end)
	return {
		root = root,
		squares = squares,
		-- cell: px per art cell; rows: squares that fit in one column.
		layout = function(cell: number, rows: number)
			rows = math.max(1, rows)
			trophyCell = cell
			for i, key in ORDER do
				squares[key].layout(cell, (i - 1) // rows * STEP * cell, (i - 1) % rows * STEP * cell)
			end
			local columns, long = math.ceil(#ORDER / rows), math.min(#ORDER, rows)
			root.Size =
				UDim2.fromOffset(((columns - 1) * STEP + SIDE) * cell, ((long - 1) * STEP + SIDE) * cell)
		end,
	}
end

return SideMenu

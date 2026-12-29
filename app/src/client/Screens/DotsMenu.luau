--!strict
-- The 3 dots at the right end of Roblox's own top row. They open into REWARDS and TRADING: along the row where there is
-- room beside the gear, else as a short list under the dots. Until the egg hatches, TRADING keeps a padlock.

local GuiService = game:GetService("GuiService")
local RewardArt = require(script.Parent.Parent.RewardArt)
local Screen = require(script.Parent.Parent.Screen)
local StallArt = require(script.Parent.Parent.StallArt)
local Ui = require(script.Parent.Parent.Ui)

local DotsMenu = {}

local FILL, OVER, OPEN = Color3.fromHex("#121215"), Color3.fromHex("#2A2B33"), Color3.fromHex("#3C3F4A")
local WHITE, GREY = Color3.fromHex("#F7F7F8"), Color3.fromHex("#8D93A3")
local MARGIN = 16 -- as far from the edge as Roblox's first button is from the other one
local ROW, LIST = 46, 168 -- the list's row height and width
local LEAD = 4 -- the first button starts at the row's round end and fills it when lit
local SECONDS = 0.14

export type Item = { key: string, words: string, icon: string, go: () -> () }

-- A round red count.
local function badge(parent: Instance, x: number, y: number, r: number)
	local ring = Screen.frame(parent, {
		Name = "Count",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(2 * r + 3, 2 * r + 3),
		BackgroundColor3 = FILL,
		BackgroundTransparency = 0,
		ZIndex = 6,
		Visible = false,
	})
	Ui.corner(20).Parent = ring
	local face = Screen.frame(ring, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(2 * r, 2 * r),
		BackgroundColor3 = Color3.fromHex("#E5383B"),
		BackgroundTransparency = 0,
	})
	Ui.corner(20).Parent = face
	local _, write = RewardArt.words(face, "", r, r, r * 1.42, { color = Color3.new(1, 1, 1) })
	return ring,
		function(number: number)
			ring.Visible = number > 0
			write(if number > 9 then "9+" else tostring(number))
		end
end

-- parent: the layer of the Settings gear. busy: closes a window that is in the way, true if there was one.
function DotsMenu.create(parent: GuiObject, items: { Item }, busy: () -> boolean)
	local root = Screen.frame(parent, { Name = "Dots", Size = UDim2.fromScale(1, 1), ZIndex = 0 })
	local open, amount = false, 0
	local list = false -- under the dots instead of beside them
	local right, top, scale = 0, 0, 1
	local locked = false
	local counts: { [string]: number } = {}

	-- Closes the menu when anything else is pressed.
	local outside: TextButton = Ui.make("TextButton", {
		Name = "Outside",
		Text = "",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Selectable = false,
		Visible = false,
		Parent = root,
	})
	local pill = Screen.frame(root, {
		Name = "Menu",
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = FILL,
		BackgroundTransparency = 0.05,
		ClipsDescendants = true,
		Visible = false,
		ZIndex = 2,
	})
	Ui.corner(22).Parent = pill
	local setOpen: (boolean) -> ()

	type Entry = { item: Item, button: TextButton, count: (number) -> (), draw: () -> () }
	local entries: { Entry } = {}
	local place: () -> ()
	for order, item in items do
		local button = Screen.button(pill, "", function()
			setOpen(false)
			item.go()
		end, {
			Name = item.key,
			Skin = false,
			Outlined = false,
			BackgroundColor3 = OVER,
			BackgroundTransparency = 1,
		})
		local icon = RewardArt.icon(button, item.icon, 0, 0, 2, false)
		local lock = StallArt.picture(button, "padlock", 0, 0, 2, 4)
		local label = RewardArt.words(button, item.words, 0, 0, 15, { align = "Left", color = WHITE })
		local ring, write = badge(button, 0, 0, 9)
		entries[order] = {
			item = item,
			button = button,
			count = write,
			draw = function()
				local shut = locked and item.key == "Trading"
				local big = not list and scale > 1
				local size = if list then 15 elseif big then 17 else 14
				label.TextSize = math.round(size * 1.2)
				-- When lit, the button follows the round end of the row, or the list's corners from 4 px inside.
				local corner = button:FindFirstChildOfClass("UICorner")
				if corner then
					corner.CornerRadius = UDim.new(0, if list then 18 else 22)
				end
				local wide = RewardArt.width(item.words, size)
				local middle = button.Size.Y.Offset / 2
				local pad = if list then 14 elseif big then 16 else 11
				if order == 1 and not list then
					pad += LEAD
				end
				icon.Position = UDim2.fromOffset(pad + 13, middle)
				icon.Visible, lock.Visible = not shut, shut
				lock.Position = icon.Position
				label.Position = UDim2.fromOffset(pad + 34, middle)
				label.Size = UDim2.fromOffset(wide + 4, 26)
				label.TextColor3 = if shut then GREY else WHITE
				ring.Position = if list
					then UDim2.new(1, -20, 0, middle)
					else UDim2.new(1, if big then -9 else -7, 0, 11)
			end,
		}
	end

	local dots = Screen.button(root, "", function()
		if open or not busy() then
			setOpen(not open)
		end
	end, {
		Name = "Menu3Dots",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(44, 44),
		BackgroundColor3 = FILL,
		BackgroundTransparency = 0.08,
		Outlined = false,
		Skin = false,
		ZIndex = 3,
	})
	local points = Screen.frame(dots, { Name = "Points", Size = UDim2.fromScale(1, 1) })
	for i = 0, 2 do
		Screen.frame(points, {
			BackgroundColor3 = Color3.fromHex("#E6EDF8"),
			BackgroundTransparency = 0,
			Position = UDim2.fromOffset(12 + i * 8, 20),
			Size = UDim2.fromOffset(4, 4),
		})
	end
	local cross = RewardArt.icon(dots, "cross", 22, 22, 2, false)
	cross.Visible = false
	local total, setTotal = badge(dots, 39, 6, 9)

	local function sum(): number
		local number = 0
		for _, count in counts do
			number += count
		end
		return number
	end
	local function widths(): ({ number }, number)
		local wide, all = {}, 0
		for i, entry in entries do
			local big = scale > 1
			wide[i] = RewardArt.width(entry.item.words, if big then 17 else 14) + (if big then 72 else 59)
			if i == 1 then
				wide[i] += LEAD
			end
			all += wide[i]
		end
		return wide, all
	end
	place = function()
		dots.Position = UDim2.new(1, -right, 0, top)
		local eased = 1 - (1 - amount) ^ 3
		pill.Visible = amount > 0
		if list then
			local tall = 8 + #entries * ROW
			pill.Position = UDim2.new(1, -right, 0, top + 50)
			pill.Size = UDim2.fromOffset(LIST, math.round(tall * eased))
			for i, entry in entries do
				entry.button.Position = UDim2.fromOffset(4, 4 + (i - 1) * ROW)
				entry.button.Size = UDim2.fromOffset(LIST - 8, ROW)
			end
		else
			local wide, all = widths()
			local full = 44 + all + 2
			local width = math.round(44 + (full - 44) * eased)
			pill.Position = UDim2.new(1, -right, 0, top)
			pill.Size = UDim2.fromOffset(width, 44)
			local x = width - full
			for i, entry in entries do
				entry.button.Position = UDim2.fromOffset(x, 0)
				entry.button.Size = UDim2.fromOffset(wide[i], 44)
				x += wide[i]
			end
		end
	end
	local function draw()
		for _, entry in entries do
			entry.draw()
		end
	end
	setOpen = function(on: boolean)
		if open == on then
			return
		end
		open = on
		outside.Visible = on
		points.Visible, cross.Visible = not on, on
		total.Visible = not on and sum() > 0
		Screen.buttonColors(dots, if on then OPEN else FILL, WHITE)
		if Screen.reduceMotion then
			amount = if on then 1 else 0
		end
		place()
		for _, entry in entries do
			entry.button.Interactable = on
		end
		if GuiService.SelectedObject then
			GuiService.SelectedObject = if on then entries[1].button else dots
		end
	end
	outside.Activated:Connect(function()
		setOpen(false)
	end)
	for _, entry in entries do
		entry.button.Interactable = false
	end

	return {
		root = root,
		dots = dots,
		isOpen = function(): boolean
			return open
		end,
		close = function()
			setOpen(false)
		end,
		-- key: an item's key; number: what waits there.
		count = function(key: string, number: number)
			counts[key] = number
			for _, entry in entries do
				if entry.item.key == key then
					entry.count(number)
				end
			end
			setTotal(sum())
			if open then
				total.Visible = false
			end
		end,
		lock = function(on: boolean)
			if locked ~= on then
				locked = on
				draw()
			end
		end,
		-- free: px between the gear and the right end of the row; y: level with Roblox's buttons; lift moves it for the
		-- lobby's arrival and scenes.
		layout = function(free: number, y: number)
			scale = if Screen.cell() == 3 then 2 else 1
			top, right = y, MARGIN
			local _, all = widths()
			list = 44 + all + 2 + MARGIN + 8 > free
			place()
			draw()
		end,
		update = function(dt: number)
			local goal = if open then 1 else 0
			if amount ~= goal then
				amount = math.clamp(amount + (if goal == 1 then dt else -dt) / SECONDS, 0, 1)
				place()
			end
		end,
	}
end

return DotsMenu

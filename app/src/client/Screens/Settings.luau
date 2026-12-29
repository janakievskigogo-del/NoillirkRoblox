--!strict
-- The settings window: two volume sliders, two switches and the rules. Presses go through `change`; `update` shows the
-- values again after they changed.

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local RewardArt = require(script.Parent.Parent.RewardArt)
local Screen = require(script.Parent.Parent.Screen)
local Sounds = require(script.Parent.Parent.Sounds)
local Skin = require(script.Parent.Parent.Skin)
local Board = require(script.Parent.Board)
local Toolbar = require(script.Parent.Toolbar)

export type Key = "music" | "sfx" | "reduceMotion" | "tradeRequests"
export type Values = { music: number, sfx: number, reduceMotion: boolean, tradeRequests: boolean }

type Entry = { key: string, words: string, icon: string, kind: string }
local ROWS: { Entry } = {
	{ key = "music", words = "MUSIC", icon = "note", kind = "slider" },
	{ key = "sfx", words = "SFX", icon = "horn", kind = "slider" },
	{ key = "reduceMotion", words = "REDUCE MOTION", icon = "cloud", kind = "switch" },
	{ key = "tradeRequests", words = "TRADE REQUESTS", icon = "people", kind = "switch" },
	{ key = "help", words = "HOW TO PLAY", icon = "help", kind = "open" },
}
local CREAM, CYAN = Color3.fromHex("#FFF3DC"), Color3.fromHex("#5CE1E6")
local LIT, OFF = Color3.fromHex("#8FF0F4"), Color3.fromHex("#8F9BB2")
local STEP = 5 -- percent

local Settings = {}

-- A volume bar with a handle. The strip around it is as high as a finger.
local function slider(parent: Instance, key: string, value: () -> number, move: (number, boolean) -> ())
	local strip = Screen.button(parent, "", function() end, {
		Name = key,
		Skin = false,
		Outlined = false,
		BackgroundTransparency = 1,
		ZIndex = 3,
		Cue = "none",
	})
	strip:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function()
		if strip.BackgroundTransparency ~= 1 then
			strip.BackgroundTransparency = 1
		end
	end)
	-- Left and right change the volume instead of leaving the bar.
	strip.NextSelectionLeft, strip.NextSelectionRight = strip, strip
	local bar = Screen.frame(
		strip,
		{ Name = "Bar", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5) }
	)
	local knob = Screen.frame(strip, { Name = "Knob", ZIndex = 2 })
	local held: InputObject? = nil
	local over, width, cell = false, 100, 2
	local function draw()
		local share = value() / 100
		local knobWidth = 6 * cell
		local at = math.round((width - knobWidth) * share / cell)
		Skin.dress(bar, "volume", { thick = if share > 0 then at + 3 else 0, cell = cell, theme = "forest" })
		knob.Position = UDim2.new(0, at * cell, 0.5, -6 * cell)
		Skin.dress(knob, "knob", { flip = over or held ~= nil, cell = cell, theme = "forest" })
	end
	local function follow(input: InputObject)
		local knobWidth = 6 * cell
		local share = (input.Position.X - strip.AbsolutePosition.X - knobWidth / 2)
			/ math.max(1, width - knobWidth)
		local number = math.round(math.clamp(share, 0, 1) * 100 / STEP) * STEP
		if number ~= value() then
			move(number, false)
		end
	end
	local links: { RBXScriptConnection } = {}
	strip.InputBegan:Connect(function(input)
		if
			held == nil
			and (
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			held = input
			follow(input)
			draw()
		end
	end)
	table.insert(
		links,
		UserInputService.InputChanged:Connect(function(input)
			if
				held
				and (
					input == held
					or held.UserInputType == Enum.UserInputType.MouseButton1
						and input.UserInputType == Enum.UserInputType.MouseMovement
				)
			then
				follow(input)
			end
		end)
	)
	table.insert(
		links,
		UserInputService.InputEnded:Connect(function(input)
			if held and (input == held or input.UserInputType == held.UserInputType) then
				held = nil
				move(value(), true)
				draw()
			end
		end)
	)
	table.insert(
		links,
		UserInputService.InputBegan:Connect(function(input)
			if GuiService.SelectedObject ~= strip then
				return
			end
			local code = input.KeyCode
			local way = if code == Enum.KeyCode.DPadLeft or code == Enum.KeyCode.Left
				then -1
				elseif code == Enum.KeyCode.DPadRight or code == Enum.KeyCode.Right then 1
				else 0
			if way ~= 0 then
				move(math.clamp(value() + 2 * STEP * way, 0, 100), true)
			end
		end)
	)
	for signal, on in
		{
			[strip.MouseEnter] = true,
			[strip.SelectionGained] = true,
			[strip.MouseLeave] = false,
			[strip.SelectionLost] = false,
		} :: { [any]: boolean }
	do
		signal:Connect(function()
			over = on
			draw()
		end)
	end
	strip.Destroying:Once(function()
		for _, link in links do
			link:Disconnect()
		end
		if held then
			move(value(), true)
		end
	end)
	return draw,
		-- y: the middle of the bar.
		function(x: number, y: number, w: number, size: number)
			width, cell = math.round(w / size) * size, size
			strip.Position = UDim2.fromOffset(x, y - 22)
			strip.Size = UDim2.fromOffset(width, 44)
			bar.Size = UDim2.fromOffset(width, 6 * size)
			knob.Size = UDim2.fromOffset(6 * size, 12 * size)
			draw()
		end
end

-- change(key, value, final): final is false while a slider is still held.
function Settings.open(
	parent: Instance,
	values: Values,
	change: (Key, any, boolean) -> (),
	close: () -> (),
	help: () -> ()
): (Frame, () -> ())
	local window = Board.open(parent, "SETTINGS", close)
	local shade = window.shade
	window.title("SETTINGS", Color3.fromHex("#FFD24D"))
	local any: { [string]: any } = values :: any
	local draws: { () -> () } = {}
	local places: { (Board.Box, string, number) -> () } = {}

	local rows = Screen.frame(window.content, { Name = "Rows", Size = UDim2.fromScale(1, 1) })
	for i, entry in ROWS do
		local row = Screen.panel(rows, { Name = entry.words, Skin = "well", SkinOptions = {} })
		local key = entry.key
		local slide = entry.kind == "slider"
		local pixel = entry.icon == "note" or entry.icon == "horn"
		local icon: Frame? = if pixel then RewardArt.icon(row, entry.icon, 0, 0, 2) else nil
		local glyph: Frame? = nil
		local label: TextLabel? = nil
		local percent: TextLabel, writePercent: (string, Color3?) -> ()
		local drawBar, placeBar
		local button: TextButton?, setButton: ((string, string) -> ())?
		if slide then
			drawBar, placeBar = slider(row, key, function()
				return any[key]
			end, function(number, final)
				change(key :: Key, number, final)
			end)
		end
		local function draw()
			if slide then
				local number = any[key]
				if writePercent then
					writePercent(number .. "%", if number > 0 then LIT else OFF)
				end
				drawBar()
			elseif setButton and entry.kind == "switch" then
				setButton(if any[key] then "ON" else "OFF", if any[key] then "cyan" else "navy")
			end
		end
		draws[i] = draw
		places[i] = function(box, shape, cell)
			local big = shape == "big"
			row.Position, row.Size = UDim2.fromOffset(box.x, box.y), UDim2.fromOffset(box.w, box.h)
			local middle = math.round(box.h / 2) - cell // 2
			local y = if slide and not big then 20 else middle
			local iconX = if big then 42 else 25
			if icon then
				icon.Position = UDim2.fromOffset(iconX, y)
				RewardArt.setIcon(icon, entry.icon, cell)
			else
				if glyph then
					glyph:Destroy()
				end
				glyph = Toolbar.icon(row, entry.icon, UDim2.fromOffset(iconX, y), cell, CREAM, CYAN)
			end
			if label then
				label:Destroy()
			end
			label = RewardArt.words(row, entry.words, if big then 78 else 46, y, if big then 20 else 13.5, {
				align = "Left",
				color = CREAM,
				max = if slide and big then 150 else box.w - (if slide then 100 else 130),
				name = "Title",
			})
			if slide then
				if percent then
					percent:Destroy()
				end
				percent, writePercent =
					RewardArt.words(row, "", box.w - (if big then 18 else 14), y, if big then 19 else 13.5, {
						align = "Right",
						name = "Percent",
					})
				if big then
					local x = 177
					placeBar(x, middle, box.w - x - 89, cell)
				else
					placeBar(12, box.h - 20, box.w - 24, cell)
				end
			else
				local w, h = if big then 102 else 68, math.min(if big then 54 else 48, box.h - 8)
				local seat = { x = box.w - w - (if big then 12 else 8), y = (box.h - h) // 2, w = w, h = h }
				if button then
					button:Destroy()
				end
				local words = if entry.kind == "open" then "OPEN" else "OFF"
				button, setButton = RewardArt.button(
					row,
					key,
					words,
					if entry.kind == "open" then "gold" else "navy",
					if big then 19 else 13.5,
					seat,
					function()
						if entry.kind == "open" then
							help()
						else
							change(key :: Key, not any[key], true)
							Sounds.play(if any[key] then "ui_toggle_on" else "ui_toggle_off")
						end
					end
				)
			end
			draw()
		end
	end

	local laid = ""
	local function fit()
		local size = shade.AbsoluteSize
		if size.X < 100 or size.Y < 100 then
			return
		end
		local cell, shape = math.max(1, Screen.cell()), Board.shape(size)
		local id = `{size.X} {size.Y} {cell}`
		if id == laid then
			return
		end
		laid = id
		local big, two = shape == "big", shape == "wide"
		local w = if big then 620 elseif two then math.min(size.X - 12, 528) else math.min(size.X - 13, 440)
		local middle, free = Screen.clear(size, w + 8)
		w = math.min(w, free - 12)
		local top = Board.top(shape)
		local h = math.min(if big then 516 elseif two then 288 else 430, size.Y - top - 5)
		local y = Board.middle(shade, shape, h)
		-- Phones hang it near the top row; an upright tablet has the room to centre it.
		if two or not big and size.Y < Board.TABLET then
			y = math.min(y, if two then 20 else 34)
		end
		window.place({ x = math.round(middle - w / 2), y = y, w = w, h = h })
		local inset, first, gap = if big then 45 else 28, if big then 51 else 32, if big then 9 else 8
		local lines = if two then 3 else 5
		local room = w - 2 * inset
		local high = math.min(
			if big then 75 elseif two then 70 else 66,
			math.floor((h - first - (if big then 37 else 26) - gap * (lines - 1)) / lines)
		)
		local half = (room - gap) // 2
		for i, place in places do
			local alone = two and i == #ROWS
			local column = if two and not alone then (i - 1) % 2 else 0
			local line = if two then (i - 1) // 2 else i - 1
			place({
				x = inset + column * (half + gap),
				y = first + line * (high + gap),
				w = if two and not alone then half else room,
				h = high,
			}, shape, cell)
		end
	end
	shade:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return shade, function()
		for _, draw in draws do
			draw()
		end
	end
end

return Settings

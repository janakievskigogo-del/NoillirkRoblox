--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local function noop() end
local now = 1
local event = { Connect = noop, Once = noop }
roblox.implementMethod("Instance", "GetPropertyChangedSignal", function()
	return event
end)
roblox.implementProperty("Instance", "Destroying", function()
	return event
end)
for _, name in { "Activated", "MouseEnter", "MouseLeave", "SelectionGained", "SelectionLost", "InputBegan" } do
	roblox.implementProperty("TextButton", name, function()
		return event
	end)
end
local focusLost: ((boolean) -> ())? = nil
roblox.implementProperty("TextBox", "Focused", function()
	return event
end)
roblox.implementProperty("TextBox", "FocusLost", function()
	return {
		Connect = function(_, callback: (boolean) -> ())
			focusLost = callback
		end,
	}
end)
roblox.implementMethod("TextBox", "IsFocused", function()
	return false
end)
roblox.implementMethod("TextBox", "CaptureFocus", noop)
roblox.implementMethod("TextBox", "ReleaseFocus", noop)

local keyboardChanges: { [string]: () -> () } = {}
local keyboard = {
	OnScreenKeyboardVisible = false,
	OnScreenKeyboardPosition = roblox.Vector2.zero,
	OnScreenKeyboardSize = roblox.Vector2.zero,
	GetPropertyChangedSignal = function(_, property: string)
		return {
			Connect = function(_, callback: () -> ())
				keyboardChanges[property] = callback
				return {
					Disconnect = function()
						keyboardChanges[property] = nil
					end,
				}
			end,
		}
	end,
}
local shared = { Config = "Config", Remotes = "Remotes", Theme = "Theme" }
local client = {
	Ui = "Ui",
	Screen = "Screen",
	Sounds = "Sounds",
	PromptFrame = "PromptFrame",
	Spectacles = { Kit = "Kit" },
}
local services: { [string]: any } = {
	ReplicatedStorage = {
		Shared = shared,
		WaitForChild = function()
			return shared
		end,
	},
	UserInputService = keyboard,
	ContextActionService = { UnbindAction = noop },
	StarterGui = {
		GetCoreGuiEnabled = function()
			return true
		end,
	},
	GuiService = {
		GetGuiInset = function()
			return roblox.Vector2.new(0, 58), roblox.Vector2.zero
		end,
	},
}
local guesses: { string } = {}
local modules: { [string]: any } = {
	Config = { SubmitDebounce = 0.2, MaxAnswerLength = 60 },
	Remotes = { Submit = {
		FireServer = function(_, _, text)
			table.insert(guesses, text)
		end,
	} },
	Sounds = setmetatable({}, {
		__index = function()
			return function() end
		end,
	}) :: any,
	Toolbar = { mark = noop },
	Kit = {},
	Timer = {
		create = function(parent: Frame)
			local shell = roblox.Instance.new("Frame")
			shell.Parent = parent
			return shell, noop
		end,
	},
}
local place: { [string]: any } = {
	GetServerTimeNow = function()
		return now
	end,
}
local function load(name: string, path: string, parent: any)
	local env: { [string]: any } = table.clone(roblox)
	env.script = { Parent = parent }
	env.game = {
		GetService = function(_, service: string)
			return services[service]
		end,
	}
	env.require = function(id: string)
		return assert(modules[id], id)
	end
	env.task = { defer = noop }
	env.workspace = place
	modules[name] = luau.load(fs.readFile(path), { debugName = name, environment = env })()
end

load("Theme", "src/shared/Theme.luau", shared)
for _, name in { "Ui", "Screen", "PromptFrame" } do
	load(name, "src/client/" .. name .. ".luau", client)
end
load("Round", "src/client/Screens/Round.luau", { Parent = client, Timer = "Timer", Toolbar = "Toolbar" })
local Round, PromptFrame, Theme = modules.Round, modules.PromptFrame, modules.Theme

assert(not Round.sideBySide(375) and not Round.sideBySide(770) and Round.sideBySide(1080))
local desktopX, desktopWidth = Round.promptHorizontal(1607, 12, 110)
assert(desktopX == 0 and desktopWidth == 560)
local _, mediumWidth = Round.promptHorizontal(1080, 12, 110)
assert(mediumWidth == 486)
local _, minimumWidth = Round.promptHorizontal(640, 12, 110)
assert(minimumWidth == 300)
for _, width in { 1080, 1607 } do
	local panelX = width - 12 - 102 - math.min(250, math.max(180, width * 0.28))
	local cardX, cardWidth = Round.promptHorizontal(width, 12, 110, panelX)
	local center = width / 2 + cardX
	assert(cardX == 0 and cardWidth >= 280)
	assert(center - cardWidth / 2 - PromptFrame.outset >= 12)
	assert(
		center + cardWidth / 2 + PromptFrame.outset < panelX,
		"The entire question frame clears the Party panel"
	)
end

local parent = roblox.Instance.new("Frame")
local openStates: { boolean } = {}
local view = Round.create(
	parent,
	{ text = "Name a bird", round = 1, total = 7, endsAt = 60 },
	noop,
	function()
		return true
	end,
	function(open)
		table.insert(openStates, open)
	end
)
view.layout(375, 667, 12, 16, 12, 200, 78)
view.mascotFrame("NoillirkPrime")
local root = view.root
local card, footer = root.QuestionCard, root.Answers
local prompt = card.Prompt
local cardLeft, cardWidth = view.cardBounds()
assert(card.Position.X == roblox.UDim.new(0.5, 0) and cardLeft + cardWidth / 2 == 375 / 2)
assert(cardLeft - PromptFrame.outset >= 12)
assert(cardLeft + cardWidth + PromptFrame.outset <= 375 - 12 - 78)
local boosts, hint = prompt.Boosts, footer.Hint
local stroke = assert(prompt:FindFirstChildOfClass("UIStroke"))
local prime = prompt.MascotFrame
prime.AbsoluteSize = roblox.Vector2.new(prompt.Size.X.Offset, prompt.Size.Y.Offset)
view.update()
assert(not prime.Visible and stroke.Color ~= Theme.PromptEdge and prompt.Size.Y.Offset == 108)
view.layout(1100, 667, 12, 16, 12, 200, 78)
assert(prime.Visible and hint.Parent == root)

view.hint({ "Owl", "Stork" })
assert(hint.Parent == root and hint.Visible)
keyboard.OnScreenKeyboardPosition = roblox.Vector2.new(0, 350)
keyboard.OnScreenKeyboardVisible = true
root.AbsolutePosition = roblox.Vector2.zero
modules.Screen.keyboardHeight = 317
view.layout(375, 667, 12, 16, 12, 160, 78)
view.update()
local _, _, cardTop = view.cardBounds()
local cardHeight = prompt.Size.Y.Offset
local dockTop = 667 + footer.Position.Y.Offset - footer.Size.Y.Offset
assert(dockTop == 256 and cardTop >= 160 and cardTop + cardHeight + 2 < dockTop)
assert(prompt.Visible and cardHeight < 108 and not prime.Visible)
local buttonTop = cardHeight * boosts.Position.Y.Scale + boosts.Position.Y.Offset
assert(buttonTop >= 2 and buttonTop + boosts.Size.Y.Offset <= cardHeight - 2)
assert(hint.Parent == footer and hint.Visible and hint.Position.Y.Offset < footer.Guess.Position.Y.Offset)

keyboard.OnScreenKeyboardPosition = roblox.Vector2.new(0, 330)
modules.Screen.keyboardHeight = 337
view.layout(375, 667, 12, 16, 12, 160, 78)
assert(boosts:FindFirstChildOfClass("UISizeConstraint").MinSize.Y <= boosts.Size.Y.Offset)

-- Sideways screens: with the keyboard up the row stops short of Roblox's capture buttons (110 px from the right edge to
-- 66, 67 px either side of the middle), with it down it is as wide as ever. Upright phones keep the full width.
for _, case in
	{
		{ 667, 375, 162, 120 },
		{ 844, 390, 190, 120 },
		{ 956, 440, 200, 120 },
		{ 1024, 768, 400, 120 },
		{ 375, 667, 317, 12 },
	}
do
	local w, h, tall, free = case[1], case[2] - 58, case[3], case[4]
	place.CurrentCamera = { ViewportSize = roblox.Vector2.new(w, case[2]) }
	keyboard.OnScreenKeyboardPosition = roblox.Vector2.new(0, h - tall)
	modules.Screen.keyboardHeight = tall
	view.layout(w, h, 12, 16, 12, 57, 78)
	local function rightEdge(): number
		return w / 2 + footer.Position.X.Offset + (w + footer.Size.X.Offset) / 2
	end
	assert(rightEdge() == w - free, `{w}x{case[2]}: the answer row ends at {rightEdge()}`)
	assert(rightEdge() - (w + footer.Size.X.Offset) == 12, "and still starts at the left edge")
	modules.Screen.keyboardHeight = 0
	view.layout(w, h, 12, 16, 12, 57, 78)
	assert(rightEdge() == w - 12, `{w}x{case[2]}: full width without the keyboard`)
end
place.CurrentCamera = nil

keyboard.OnScreenKeyboardVisible = false
modules.Screen.keyboardHeight = 0
view.layout(1100, 667, 12, 16, 12, 200, 78)
assert(prompt.Size.Y.Offset == 108 and prime.Visible and hint.Parent == root)
view.mascotFrame("AstralSovereign")
local astral = prompt.MascotFrame
assert(prime.Parent == nil and astral ~= prime and astral.Visible)
view.mascotFrame("Capybara")
view.update()
assert(
	astral.Parent == nil and prompt:FindFirstChild("MascotFrame") == nil and stroke.Color == Theme.PromptEdge
)
assert(card.GroupTransparency == 1)
now = 1.2
view.update()
assert(card.Visible and card.GroupTransparency == 0)
assert(#openStates == 1 and openStates[1] == true, "A laid-out unanswered card requests dimming")
footer.Guess.Text = "Owl"
assert(focusLost, "The answer box handles Enter")(true)
assert(
	guesses[1] == "Owl" and #openStates == 2 and openStates[2] == false,
	"Submitting immediately clears the dim"
)
view.bounce("Try another bird")
assert(#openStates == 3 and openStates[3] == true, "A bounced answer reopens the dim")
view.lock()
assert(#openStates == 4 and openStates[4] == false, "A locked card clears the dim")
print("Round card backdrop passed open, submit, bounce and lock")
assert(not card.Visible and not boosts.Interactable and not footer.Guess.Visible)
now = 1.29
assert(not view.retire() and card.GroupTransparency == 1)
now = 1.4
assert(not view.updateFade() and card.GroupTransparency == 1)
view.destroy()
assert(next(keyboardChanges) == nil)

print("Round layout clears Party and keyboard and replaces equipped mascot frames")
for _, size in { { 1460, 760 }, { 844, 390 }, { 667, 375 }, { 390, 844 }, { 320, 568 } } do
	local duel = Round.create(
		parent,
		{ ranked = {}, text = string.rep("Long prompt ", 8), round = 7, total = 7, endsAt = 60 },
		error,
		function()
			return true
		end,
		noop
	)
	duel.root.AbsolutePosition = roblox.Vector2.zero
	local dock = duel.root.Answers
	local function layout()
		duel.layout(size[1], size[2] - 58, 8, 10, 8, 57, 78)
		local _, _, y = duel.cardBounds()
		assert(y >= 0 and y < size[2] - 58 + dock.Position.Y.Offset - dock.Size.Y.Offset)
	end
	layout()
	assert(not duel.root:FindFirstChild("Boosts", true))
	duel.hint({ "Hidden" })
	assert(not duel.root:FindFirstChild("Hint", true).Visible)
	assert(not dock.Locked.Visible)
	modules.Screen.keyboardHeight = math.floor(size[2] * 0.43)
	layout()
	assert(dock.Guess.Visible and not dock.Locked.Visible)
	modules.Screen.keyboardHeight = 0
	duel.lock()
	layout()
	assert(dock.Visible and dock.Locked.Visible and not dock.Guess.Visible)
	duel.destroy()
end
print("Ranked dock, keyboard, boost exclusion and server lock passed")

-- Typing on a phone held upright, with the location frames on: the question is as wide as the free space, Boosts hangs on
-- its top edge, and ASCEND sits under the answer box, all clear of Roblox's capture buttons.
local Screen = modules.Screen
assert(not Round.upright(375, 609), "without the frames nothing changes")
Screen.skin, Screen.dress, Screen.tint = {}, noop, noop
Screen.cell = function()
	return 2
end
Screen.sign = function(holder: Instance)
	return Screen.frame(holder, {})
end
for _, case in
	{ { 375, 667, 216, 111 }, { 390, 763, 214, 111 }, { 440, 860, 335, 111 }, { 375, 667, 216, 185 } }
do
	for _, ranked in { false, true } do
		local w, h, tall, stage = case[1], case[2] - 58, case[3], case[4]
		place.CurrentCamera = { ViewportSize = roblox.Vector2.new(w, case[2]) }
		keyboard.OnScreenKeyboardPosition = roblox.Vector2.new(0, h - tall)
		Screen.keyboardHeight = tall
		local open = Round.create(
			parent,
			{
				ranked = if ranked then {} else nil,
				text = "Name something people always forget to pack for a holiday",
				round = 3,
				total = 7,
				endsAt = 60,
				settings = { scoring = "Crowd" },
			},
			noop,
			function()
				return true
			end,
			noop
		)
		open.root.AbsolutePosition = roblox.Vector2.zero
		local dock = open.root.Answers
		local board = open.root:FindFirstChild("Prompt", true)
		local boost = board:FindFirstChild("Boosts")
		local press = dock:FindFirstChildOfClass("TextButton")
		local function check(message: boolean)
			open.layout(w, h, 8, 8, 8, stage, 0)
			local at = `{w}x{case[2]} stage {stage} ranked {ranked} message {message}`
			local tight = Round.tight(w, h, stage)
			local boardLeft, boardWidth, boardTop = open.cardBounds()
			local boardHeight = board.Size.Y.Offset
			local dockTop = h + dock.Position.Y.Offset - dock.Size.Y.Offset
			local dockRight = w / 2 + dock.Position.X.Offset + (w + dock.Size.X.Offset) / 2
			assert(dockRight == w - 120, `{at}: the answer panel ends at {dockRight}`)
			assert(dockTop + dock.Size.Y.Offset <= h - tall - 6, `{at}: it stays above the keyboard`)
			assert(boardLeft == 8 and boardWidth >= w - 128, `{at}: the question is {boardWidth} px wide`)
			assert(boardHeight >= 72, `{at}: and {boardHeight} px tall`)
			assert(boardTop + boardHeight + 4 <= dockTop, `{at}: it clears the answer panel`)
			assert(
				boardTop - (if ranked then 4 else 24) >= (if tight then 56 else stage),
				`{at}: and the HUD`
			)
			local boxBottom = dock.Guess.Position.Y.Offset + 44
			assert(press.Position.Y.Offset >= boxBottom + 8, `{at}: ASCEND is under the answer box`)
			assert(press.Position.Y.Offset + 44 <= dock.Size.Y.Offset - 8, `{at}: inside its panel`)
			if boost then
				assert(boost.Visible and boost.Position.Y.Offset < 0, `{at}: Boosts hangs on the top edge`)
			end
			local line = dock.BounceMessage
			assert(line.Visible == message)
			if message then
				assert(line.Size.Y.Offset >= 26, `{at}: two readable lines`)
				assert(line.Position.Y.Offset + line.Size.Y.Offset <= dock.Guess.Position.Y.Offset, at)
			end
		end
		check(false)
		open.bounce("Not recognized — bounce back and try another answer!")
		check(true)
		Screen.keyboardHeight = 0
		open.layout(w, h, 8, 8, 8, stage, 0)
		assert(
			dock.Size.Y.Offset == 88 and w + dock.Size.X.Offset == w - 16,
			"closing it brings the row back"
		)
		assert(press.Position.X.Scale == 1, "with ASCEND beside the box")
		open.destroy()
	end
end
place.CurrentCamera = nil
print("Upright typing keeps the question big and clear of the capture buttons")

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
}
local guesses: { string } = {}
local modules: { [string]: any } = {
	Config = { SubmitDebounce = 0.2, MaxAnswerLength = 60 },
	Remotes = { Submit = {
		FireServer = function(_, _, text)
			table.insert(guesses, text)
		end,
	} },
	Sounds = { play = noop },
	Kit = {},
	Timer = {
		create = function(parent: Frame)
			local shell = roblox.Instance.new("Frame")
			shell.Parent = parent
			return shell, noop
		end,
	},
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
	env.workspace = {
		GetServerTimeNow = function()
			return now
		end,
	}
	modules[name] = luau.load(fs.readFile(path), { debugName = name, environment = env })()
end

load("Theme", "src/shared/Theme.luau", shared)
for _, name in { "Ui", "Screen", "PromptFrame" } do
	load(name, "src/client/" .. name .. ".luau", client)
end
load("Round", "src/client/Screens/Round.luau", { Parent = client, Timer = "Timer" })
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
local boosts, hint = prompt.Boosts, root.Hint
local stroke = assert(prompt:FindFirstChildOfClass("UIStroke"))
local prime = prompt.MascotFrame
prime.AbsoluteSize = roblox.Vector2.new(prompt.Size.X.Offset, prompt.Size.Y.Offset)
view.update()
assert(prime.Visible and stroke.Color ~= Theme.PromptEdge and prompt.Size.Y.Offset == 108)

view.hint({ "Owl", "Stork" })
assert(hint.Parent == root and hint.Visible)
keyboard.OnScreenKeyboardPosition = roblox.Vector2.new(0, 350)
keyboard.OnScreenKeyboardVisible = true
keyboardChanges.OnScreenKeyboardVisible()
view.update()
local _, _, cardTop = view.cardBounds()
local cardHeight = prompt.Size.Y.Offset
local dockTop = 667 + footer.Position.Y.Offset - footer.Size.Y.Offset
assert(dockTop == 256 and cardTop >= 200 and cardTop + cardHeight + 2 < dockTop)
assert(prompt.Visible and cardHeight < 108 and not prime.Visible)
local buttonTop = cardHeight * boosts.Position.Y.Scale + boosts.Position.Y.Offset
assert(buttonTop >= 2 and buttonTop + boosts.Size.Y.Offset <= cardHeight - 2)
assert(hint.Parent == footer and hint.Visible and hint.Position.Y.Offset < footer.Guess.Position.Y.Offset)

keyboard.OnScreenKeyboardPosition = roblox.Vector2.new(0, 330)
keyboardChanges.OnScreenKeyboardPosition()
assert(boosts:FindFirstChildOfClass("UISizeConstraint").MinSize.Y <= boosts.Size.Y.Offset)

keyboard.OnScreenKeyboardVisible = false
keyboardChanges.OnScreenKeyboardVisible()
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
assert(card.Visible and not boosts.Interactable and not footer.Guess.Visible)
now = 1.29
assert(view.retire() and card.GroupTransparency > 0 and card.GroupTransparency < 1)
now = 1.4
assert(not view.updateFade() and card.GroupTransparency == 1)
view.destroy()
assert(next(keyboardChanges) == nil)

print("Round layout clears Party and keyboard and replaces equipped mascot frames")

--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local function noop() end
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
for _, name in { "Focused", "FocusLost" } do
	roblox.implementProperty("TextBox", name, function()
		return event
	end)
end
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
local modules: { [string]: any } = {
	Config = {},
	Remotes = {},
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
			return 1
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

assert(not Round.sideBySide(375) and Round.sideBySide(770))
for _, width in { 770, 1607 } do
	local panelX = width - 12 - 102 - math.min(250, math.max(180, width * 0.28))
	local cardX, cardWidth = Round.promptHorizontal(width, 12, 12, panelX)
	local center = width / 2 + cardX
	assert(center - cardWidth / 2 - PromptFrame.outset >= 12)
	assert(
		center + cardWidth / 2 + PromptFrame.outset < panelX,
		"The entire question frame clears the Party panel"
	)
end

local parent = roblox.Instance.new("Frame")
local view = Round.create(
	parent,
	{ text = "Name a bird", round = 1, total = 7, endsAt = 60 },
	noop,
	function()
		return true
	end
)
local center = view.layout(375, 667, 12, 16, 12, 200)
view.mascotFrame("NoillirkPrime")
local root = view.root
local prompt, footer = root.Prompt, root.Answers
local boosts, hint = prompt.Boosts, root.Hint
local stroke = assert(prompt:FindFirstChildOfClass("UIStroke"))
local prime = prompt.MascotFrame
prime.AbsoluteSize = roblox.Vector2.new(prompt.Size.X.Offset, prompt.Size.Y.Offset)
view.update(center)
assert(prime.Visible and stroke.Color ~= Theme.PromptEdge and prompt.Size.Y.Offset == 108)

view.hint({ "Owl", "Stork" })
assert(hint.Parent == root and hint.Visible)
keyboard.OnScreenKeyboardPosition = roblox.Vector2.new(0, 350)
keyboard.OnScreenKeyboardVisible = true
keyboardChanges.OnScreenKeyboardVisible()
view.update(center)
local cardTop, cardHeight = prompt.Position.Y.Offset, prompt.Size.Y.Offset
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
view.update(center)
assert(
	astral.Parent == nil and prompt:FindFirstChild("MascotFrame") == nil and stroke.Color == Theme.PromptEdge
)
view.destroy()
assert(next(keyboardChanges) == nil)

print("Round layout clears Party and keyboard and replaces equipped mascot frames")

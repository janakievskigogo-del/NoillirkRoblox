--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local function signal()
	local callbacks: { [() -> ()]: (...any) -> () } = {}
	local function connect(_: any, callback: (...any) -> ())
		local function disconnect()
			callbacks[disconnect] = nil
		end
		callbacks[disconnect] = callback
		return { Disconnect = disconnect }
	end
	return {
		Connect = connect,
		Once = function(self: any, callback: (...any) -> ())
			local connection
			connection = self:Connect(function(...)
				connection:Disconnect()
				callback(...)
			end)
			return connection
		end,
		fire = function(...: any)
			for disconnect, callback in table.clone(callbacks) do
				if callbacks[disconnect] then
					callback(...)
				end
			end
		end,
		hasListeners = function()
			return next(callbacks) ~= nil
		end,
	}
end

-- Lune provides the GUI instances but needs signal dispatch supplied by the test.
local heartbeat = signal()
local signals: { [any]: { [string]: typeof(heartbeat) } } = {}
local function event(instance: any, name: string)
	local events = signals[instance]
	if not events then
		events = {}
		signals[instance] = events
	end
	events[name] = events[name] or signal()
	return events[name]
end
roblox.implementMethod("Instance", "GetPropertyChangedSignal", event)
roblox.implementProperty("Instance", "Destroying", function(instance)
	return event(instance, "Destroying")
end)
for _, name in { "Activated", "MouseEnter", "MouseLeave", "SelectionGained", "SelectionLost", "InputBegan" } do
	roblox.implementProperty("TextButton", name, function(instance)
		return event(instance, name)
	end)
end

local clock = 1
local client = { Screen = "Screen", Ui = "Ui", Sounds = "Sounds" }
local shared = { Theme = "Theme", RunSettings = "RunSettings", Topics = "Topics", Scoring = "Scoring" }
local screens = { Parent = client, Toolbar = "Toolbar" }
local services = {
	ReplicatedStorage = {
		Shared = shared,
		WaitForChild = function()
			return shared
		end,
	},
	RunService = { Heartbeat = heartbeat },
}
local modules: { [string]: any } = { Sounds = { play = function() end } }
local function load(name: string, path: string, parent: any)
	local env: { [string]: any } = table.clone(roblox)
	env.script = { Parent = parent }
	env.os = {
		clock = function()
			return clock
		end,
	}
	env.game = {
		GetService = function(_, key)
			return services[key]
		end,
	}
	env.require = function(id: string)
		return assert(modules[id], id)
	end
	modules[name] = luau.load(fs.readFile(path), { debugName = name, environment = env })()
end

for _, name in { "Theme", "Topics", "Scoring", "RunSettings" } do
	load(name, "src/shared/" .. name .. ".luau", shared)
end
for _, name in { "Ui", "Screen" } do
	load(name, "src/client/" .. name .. ".luau", client)
end
for _, name in { "Toolbar", "Home" } do
	load(name, "src/client/Screens/" .. name .. ".luau", screens)
end

local gui = roblox.Instance.new("ScreenGui")
local layer = roblox.Instance.new("Frame")
layer.Parent = gui
local selected: string? = nil
local function noop() end
local home = modules.Home.create(layer, {
	solo = noop,
	multiplayer = noop,
	help = noop,
	sound = noop,
	shop = noop,
	mode = function(mode: string)
		selected = mode
	end,
}, gui)
home.selection(nil, false)
local dock = home.root:FindFirstChild("LobbyActions")
local daily, ranked, classic =
	dock:FindFirstChild("Daily", true),
	dock:FindFirstChild("Ranked", true),
	dock:FindFirstChild("Classic", true)
for _, viewport in { roblox.Vector2.new(375, 480), roblox.Vector2.new(1440, 900) } do
	home.layout(viewport.X, viewport.Y, 12, 64, 12, 12, 100, 12, 140, roblox.Rect.new(0, 0, 120, 90))
	local width = dock.Size.X.Offset
	local function px(value: any): number
		return width * value.Scale + value.Offset
	end
	local pillWidth = px(daily.Size.X)
	assert(daily.Parent.Size.Y.Offset == 44 and ranked.Size == daily.Size and ranked.Size == classic.Size)
	assert(math.abs(px(ranked.Position.X) - pillWidth - 12) < 0.001, "Daily and Ranked have a 12px gap")
	assert(math.abs(px(classic.Position.X) - px(ranked.Position.X) - pillWidth - 12) < 0.001)
	assert(px(daily.Position.X) == 0 and math.abs(px(classic.Position.X) + pillWidth - width) < 0.001)
	assert(px(dock.BeginAscent.Size.X) == width and px(dock.PlayMultiplayer.Size.X) == width)
end

home.selection(nil, true)
local activeColor = daily.BackgroundColor3
assert(ranked.BackgroundColor3 == classic.BackgroundColor3 and activeColor ~= ranked.BackgroundColor3)
assert(ranked.Font == daily.Font and ranked.UICorner.CornerRadius == daily.UICorner.CornerRadius)
assert(ranked.UIStroke.Color == daily.UIStroke.Color and ranked.TextColor3 == classic.TextColor3)

local function open()
	clock += 1
	event(ranked, "Activated").fire()
	return assert(gui:FindFirstChild("RankedComingSoon"))
end
local modal = open()
assert(open() == modal and #gui:GetChildren() == 2, "Repeated opens reuse the modal")
assert(selected == nil and daily.BackgroundColor3 == activeColor, "RANKED preserves the active mode")
local card = modal:FindFirstChildOfClass("Frame")
local label = card:FindFirstChildOfClass("TextLabel")
local dismiss = modal.Dismiss
local closeButton = assert(card:FindFirstChild("Close"), "The card has a close button")
assert(closeButton:IsA("TextButton") and closeButton.Text == "X")
assert(card.Position == roblox.UDim2.fromScale(0.5, 0.5))
assert(
	closeButton.ZIndex > dismiss.ZIndex and card.ZIndex > dismiss.ZIndex,
	"The X sits above the dismiss area"
)
local buttonSize = closeButton.Size
assert(buttonSize.X.Scale == 0 and buttonSize.Y.Scale == 0)
assert(buttonSize.X.Offset >= 44 and buttonSize.Y.Offset >= 44)
for _, viewportWidth in { 375, 1440 } do
	local cardWidth =
		math.min(viewportWidth * card.Size.X.Scale + card.Size.X.Offset, card.UISizeConstraint.MaxSize.X)
	local cardHeight = card.Size.Y.Offset
	local position, anchor = closeButton.Position, closeButton.AnchorPoint
	local left = cardWidth * position.X.Scale + position.X.Offset - buttonSize.X.Offset * anchor.X
	local top = cardHeight * position.Y.Scale + position.Y.Offset - buttonSize.Y.Offset * anchor.Y
	local right, bottom = left + buttonSize.X.Offset, top + buttonSize.Y.Offset
	-- The X straddles the card's top-right corner with most of it outside, up and to the right.
	assert(left < cardWidth and right > cardWidth and cardWidth - left < buttonSize.X.Offset / 2)
	assert(top < 0 and bottom > 0 and bottom < buttonSize.Y.Offset / 2)
	assert(right - cardWidth <= (viewportWidth - cardWidth) / 2, "The X stays on screen")
end
local restColor = roblox.Color3.fromHex("#64748B")
local restTransparency = closeButton.BackgroundTransparency
assert(closeButton.BackgroundColor3 == restColor and restTransparency > 0 and restTransparency < 1)
assert(closeButton.TextColor3 == roblox.Color3.fromHex("#94A3B8"))
event(closeButton, "MouseEnter").fire()
local hoverColor = closeButton.BackgroundColor3
assert(hoverColor.R > restColor.R, "Hover lightens the close button")
local inputState = signal()
local press = {
	UserInputType = roblox.Enum.UserInputType.MouseButton1,
	GetPropertyChangedSignal = function()
		return inputState
	end,
	UserInputState = roblox.Enum.UserInputState.Begin,
}
event(closeButton, "InputBegan").fire(press)
assert(closeButton.BackgroundColor3.R < restColor.R, "Press darkens the close button")
press.UserInputState = roblox.Enum.UserInputState.End
inputState.fire()
assert(closeButton.BackgroundColor3 == hoverColor)
event(closeButton, "MouseLeave").fire()
assert(closeButton.BackgroundColor3 == restColor and closeButton.BackgroundTransparency == restTransparency)
assert(dismiss.Size == roblox.UDim2.fromScale(1, 1) and dismiss.BackgroundTransparency == 1)
for _, message in { "Coming soon.", "Coming soon..", "Coming soon...", "Coming soon." } do
	assert(label.Text == message)
	heartbeat.fire(0.45)
end
heartbeat.fire(60)
assert(modal.Parent == gui and heartbeat.hasListeners(), "The overlay stays open indefinitely")
local animatedMessage = label.Text
modules.Screen.reduceMotion = true
for _ = 1, 3 do
	heartbeat.fire(0.45)
	assert(label.Text == "Coming soon...")
end
modules.Screen.reduceMotion = false
heartbeat.fire(0)
assert(label.Text == animatedMessage, "The dots resume at the paused phase")
event(closeButton, "Activated").fire()
event(closeButton, "Destroying").fire()
assert(modal.Parent == nil and not heartbeat.hasListeners(), "X destroys the overlay and stops the dots")
assert(modules.Screen.pressed == nil, "Destroying X clears the last pressed button")

modules.Screen.reduceMotion = true
modal = open()
assert(modal:FindFirstChildWhichIsA("TextLabel", true).Text == "Coming soon...")
event(modal.Dismiss, "Activated").fire()
modules.Screen.reduceMotion = false
assert(
	modal.Parent == nil and not heartbeat.hasListeners(),
	"Dismiss destroys the overlay and stops the dots"
)

modal = open()
home.root.Visible = false
event(home.root, "Visible").fire()
assert(modal.Parent == nil and not heartbeat.hasListeners(), "Leaving Home dismisses the overlay")
home.root.Visible = true
modal = open()
layer.Visible = false
event(layer, "Visible").fire()
assert(modal.Parent == nil and not heartbeat.hasListeners(), "Hiding Home's layer also dismisses the overlay")
layer.Visible = true
modal = open()
event(home.root, "Destroying").fire()
home.root:Destroy()
assert(modal.Parent == nil and not heartbeat.hasListeners(), "Destroying Home releases the overlay")
print("Home Ranked layout, mode selection and overlay lifecycle passed")

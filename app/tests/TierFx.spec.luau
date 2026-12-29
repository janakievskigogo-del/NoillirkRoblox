--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local modules: { [string]: any } =
	{ Sounds = setmetatable({}, {
		__index = function()
			return function() end
		end,
	}) :: any }
local paths = { Ui = "Ui", Screen = "Screen", Sounds = "Sounds" }
local time = 0
local frame: (() -> ())? = nil
local inset = roblox.Vector2.new(0, 60)
local shared = { Theme = "Theme" }
local services = {
	ReplicatedStorage = {
		Shared = shared,
		WaitForChild = function()
			return shared
		end,
	},
	GuiService = {
		GetGuiInset = function()
			return inset, roblox.Vector2.zero
		end,
	},
	RunService = {
		PreRender = {
			Connect = function(_, callback: () -> ())
				frame = callback
				return {
					Disconnect = function()
						frame = nil
					end,
				}
			end,
		},
	},
}
local function load(name: string, file: string)
	local env: { [string]: any } = table.clone(roblox)
	env.script = { Parent = paths }
	env.require = function(id: string)
		return assert(modules[id], id)
	end
	env.game = {
		GetService = function(_, service: string)
			return (services :: any)[service]
		end,
	}
	env.os = {
		clock = function()
			return time
		end,
	}
	modules[name] = luau.load(fs.readFile(file), { debugName = name, environment = env })()
end

load("Theme", "src/shared/Theme.luau")
load("Ui", "src/client/Ui.luau")
load("Screen", "src/client/Screen.luau")
load("TierFx", "src/client/TierFx.luau")
local TierFx = modules.TierFx
local host = roblox.Instance.new("Frame") :: any
host.Parent = roblox.Instance.new("Frame")
host.AbsoluteSize = roblox.Vector2.new(1607, 753)
host.AbsolutePosition = roblox.Vector2.zero

for round, tier in { "Jet Stream", "Sky High", "True Noillirk" } do
	local climaxes = 0
	local options = {
		compact = true,
		current = function()
			return true
		end,
		origin = function()
			return roblox.Vector2.new(803, 310)
		end,
		climax = function()
			climaxes += 1
		end,
		title = function()
			error("Compact effects leave the reveal title alone")
		end,
	}
	assert(TierFx.play(host, tier, 14, round, options))
	local field = host:FindFirstChild("Effects")
	assert(field.Size == roblox.UDim2.fromOffset(440, 300) and field.Position.Y.Offset >= inset.Y)
	time += 0.92
	assert(frame)()
	local visiblePixels = 0
	for _, child in field:GetChildren() do
		if child.Name == "Frame" and child.Visible then
			visiblePixels += 1
		end
	end
	assert(visiblePixels > 3 and climaxes == 1, tier .. " plays through its climax")
	for _, child in host:GetChildren() do
		if child ~= field then
			assert(child.BackgroundTransparency == 1, tier .. " has no full-screen background")
		end
	end
	time += 4
	assert(frame)()
	assert(not host.Visible and climaxes == 1)
	assert(not TierFx.play(host, tier, 14, round, options), "Room and round replay guard")
end

print("Compact Party tier arrivals, climaxes and replay guard passed")

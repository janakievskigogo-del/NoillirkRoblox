--!strict
-- Emote motions and the speech bubble. Every emote is performed by the player's equipped mascot.

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Screen)
local Ui = require(script.Parent.Ui)

local Emotes = {}

local byId: { [string]: any } = {}
for _, emote in Config.Emotes do
	byId[emote.id] = emote
end

function Emotes.get(id: string): any
	return byId[id]
end

-- Offset, rotation and scale for `motion` at time t of `duration`. All motions settle to rest at the end.
function Emotes.pose(motion: string, t: number, duration: number): (number, number, number, number)
	local p = math.clamp(t / duration, 0, 1)
	local fade = 1 - p
	if motion == "hop" then
		return 0, -math.abs(math.sin(p * math.pi * 3)) * 14 * fade, 0, 1
	elseif motion == "shake" then
		return math.sin(t * 34) * 4 * fade, 0, math.sin(t * 17) * 5 * fade, 1
	elseif motion == "nod" then
		return 0, math.abs(math.sin(t * 9)) * 4 * fade, math.sin(t * 9) * 4 * fade, 1
	elseif motion == "wave" then
		return 0, 0, math.sin(t * 8) * 14 * fade, 1
	elseif motion == "bounce" then
		return 0,
			-math.abs(math.sin(p * math.pi * 4)) * 10 * fade,
			0,
			1 + math.sin(p * math.pi * 4) * 0.08 * fade
	elseif motion == "droop" then
		return 0, math.sin(p * math.pi) * 8, -math.sin(p * math.pi) * 10, 1
	elseif motion == "flip" then
		local spin = math.clamp(p / 0.6, 0, 1)
		return 0, -math.sin(spin * math.pi) * 18, spin * 360 % 360, 1
	elseif motion == "tilt" then
		return 0, 0, math.sin(p * math.pi) * 16, 1
	elseif motion == "float" then
		return math.sin(t * 2) * 3, -math.sin(p * math.pi) * 12, math.sin(t * 2) * 4, 1
	elseif motion == "spin" then
		return 0, -math.sin(p * math.pi) * 10, (1 - (1 - p) ^ 3) * 360 % 360, 1 + math.sin(p * math.pi) * 0.12
	end
	return 0, 0, 0, 1
end

-- High-contrast pixel speech bubble, hung up and to the left of its anchor (the prompt card sits to
-- the right of the mascot), with the tail pointing back at the mascot.
function Emotes.bubble(parent: Instance, text: string): Frame
	local bubble = Screen.panel(parent, {
		Name = "EmoteBubble",
		AnchorPoint = Vector2.new(1, 1),
		Size = UDim2.fromOffset(math.max(56, #text * 11 + 20), 32),
		BackgroundColor3 = Theme.Card,
		ZIndex = 6,
	}, Theme.Ink)
	Ui.corner(4).Parent = bubble
	Screen.label(bubble, text, {
		Size = UDim2.new(1, -10, 1, -6),
		Position = UDim2.fromOffset(5, 3),
		Font = Theme.Title,
		TextColor3 = Theme.Ink,
		MaxTextSize = 18,
		ZIndex = 7,
	})
	local tail = Screen.frame(bubble, {
		Position = UDim2.new(1, -14, 1, 0),
		Size = UDim2.fromOffset(8, 6),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.Card,
		ZIndex = 6,
	})
	tail.BorderSizePixel = 0
	return bubble
end

return Emotes

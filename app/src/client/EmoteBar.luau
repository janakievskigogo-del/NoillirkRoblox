--!strict
-- Bottom multiplayer emote quick bar: 4 visual slots showing the equipped mascot + emote label.
-- Shown ONLY during multiplayer climbs (never on the solo lobby or solo climbs).

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Theme = require(Shared.Theme)
local Emotes = require(script.Parent.Emotes)
local buildMascot = require(script.Parent.Mascots)
local Screen = require(script.Parent.Screen)
local Ui = require(script.Parent.Ui)

local EmoteBar = {}

function EmoteBar.create(parent: Instance)
	local root = Screen.panel(parent, {
		Name = "EmoteBar",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(316, 68),
		BackgroundColor3 = Theme.LobbyNavy,
		Visible = false,
	}, Theme.LobbyCyan)
	root.BackgroundTransparency = 0.14

	Screen.label(root, "EMOTES  ·  YOUR BAR", {
		Position = UDim2.fromOffset(10, 3),
		Size = UDim2.new(1, -20, 0, 14),
		Font = Theme.Mono,
		TextColor3 = Theme.LobbyCoral,
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 11,
	})

	local row = Screen.frame(root, {
		Position = UDim2.fromOffset(6, 18),
		Size = UDim2.new(1, -12, 0, 44),
	})

	local slots: { { button: TextButton, holder: Frame, text: TextLabel } } = {}
	local ids: { string } = {}
	local currentMascot = Config.Mascots[1].id
	local coolUntil = 0

	for i = 1, Config.EmoteBarSize do
		local button = Screen.button(row, "", function()
			local id = ids[i]
			if id and os.clock() >= coolUntil then
				local def = Emotes.get(id)
				coolUntil = os.clock() + (if def then def.cooldown else 3)
				Remotes.Emote:FireServer(id)
			end
		end, {
			Name = "Emote" .. i,
			Position = UDim2.fromOffset((i - 1) * 76, 0),
			Size = UDim2.fromOffset(72, 44),
			BackgroundColor3 = Theme.SlateRaised,
		})
		local holder = Screen.frame(button, {
			Position = UDim2.fromOffset(16, 20),
			Size = UDim2.fromOffset(1, 1),
		})
		Ui.make("UIScale", { Scale = 0.28, Parent = holder })
		local _, animate = buildMascot(holder, currentMascot)
		animate(0, "idle")

		local label = Screen.label(button, "", {
			Position = UDim2.fromOffset(30, 0),
			Size = UDim2.new(1, -33, 1, 0),
			Font = Theme.Mono,
			TextColor3 = Color3.new(1, 1, 1),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			MaxTextSize = 11,
		})
		slots[i] = { button = button, holder = holder, text = label }
	end

	return {
		root = root,
		mascot = function(mascotId: string)
			if mascotId == currentMascot then
				return
			end
			currentMascot = mascotId
			for _, slot in slots do
				for _, child in slot.holder:GetChildren() do
					if child:IsA("Frame") then
						child:Destroy()
					end
				end
				local _, animate = buildMascot(slot.holder, currentMascot)
				animate(0, "idle")
			end
		end,
		set = function(bar: { string }?)
			ids = bar or {}
			for i, slot in slots do
				local def = ids[i] and Emotes.get(ids[i])
				slot.text.Text = if def then def.text else ""
				slot.button.Visible = def ~= nil
			end
		end,
		layout = function(width: number, _height: number, bottom: number)
			local barW = math.min(316, width - 24)
			root.Size = UDim2.fromOffset(barW, 68)
			root.Position = UDim2.new(0.5, 0, 1, -math.max(8, bottom))
			local slotW = math.floor((barW - 12 - 12) / Config.EmoteBarSize)
			for i, slot in slots do
				slot.button.Position = UDim2.fromOffset((i - 1) * (slotW + 4), 0)
				slot.button.Size = UDim2.fromOffset(slotW, 44)
			end
		end,
	}
end

return EmoteBar

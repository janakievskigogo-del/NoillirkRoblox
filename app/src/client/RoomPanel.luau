--!strict
-- Multiplayer room panel: room controls (INVITE, MUTE EMOTES, LEAVE) and every climber as a themed
-- nameplate, highest first, with their altitude. Rows are rebuilt only when the line-up changes.

local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Catalog = require(Shared.Catalog)
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Banner = require(script.Parent.Banner)
local Crown = require(script.Parent.Crown)
local EmoteArt = require(script.Parent.EmoteArt)
local EmotePen = require(script.Parent.EmotePen)
local Emotes = require(script.Parent.Emotes)
local Mascot = require(script.Parent.Mascot)
local Screen = require(script.Parent.Screen)
local Sounds = require(script.Parent.Sounds)
local Kit = require(script.Parent.Spectacles.Kit)

local RoomPanel = {}

type Climber = { userId: number, name: string, mascot: string?, altitude: number }
type Row = {
	plate: Frame,
	rarity: TextLabel,
	name: TextLabel?,
	label: string,
	emoteSerial: number,
	picture: Frame?,
	mascot: string?,
	badge: Frame,
	holder: Frame,
	restPosition: UDim2,
	tint: Color3,
	crown: string?,
	mark: Frame?,
	size: number,
}

local function makeRow(parent: GuiObject, climber: Climber): Row
	local def = Catalog.mascot(climber.mascot)
	local main = def.trail and def.trail[1] or def.color
	local plate = Banner.create(parent, def.id, "", { Size = UDim2.new(1, -4, 0, 40) })
	local badge = plate:FindFirstChild("Badge") :: Frame
	local name = plate:FindFirstChild("Name")
	local holder = badge:FindFirstChildOfClass("Frame") :: Frame
	local model, zoom = holder:FindFirstChildOfClass("Frame"), holder:FindFirstChildOfClass("UIScale")
	-- The badge has moved its pet: to its standing pose, or to the middle of its silhouette.
	local moved = if model then Vector2.new(model.Position.X.Offset, model.Position.Y.Offset) else nil
	return {
		plate = plate,
		name = name and name:FindFirstChildOfClass("TextLabel"),
		rarity = plate:FindFirstChild("Rarity") :: TextLabel,
		label = "",
		emoteSerial = 0,
		picture = nil,
		mascot = climber.mascot,
		badge = badge,
		holder = holder,
		restPosition = holder.Position,
		tint = main,
		mark = model and Crown.anchor(model, def.id, moved),
		size = if zoom then zoom.Scale else 1,
	}
end

-- First on a TOP 100 board: their pet wears the crown, a pixel a cell, and makes room for it in the row.
local CROWN_ROOM = 8
local function wear(row: Row, crown: string?)
	local mark, zoom = row.mark, row.holder:FindFirstChildOfClass("UIScale")
	if not mark or not zoom then
		return
	end
	local drop = if crown then CROWN_ROOM else 0
	row.badge.Position = UDim2.fromOffset(4, drop)
	row.badge.Size = UDim2.new(0, 44, 1, -drop)
	local royal = Mascot.royalIdleBounds(Catalog.mascot(row.mascot).id)
	if royal then
		row.badge.ClipsDescendants = crown == nil
		row.size = math.min(40 / royal.Width, (36 - drop) / royal.Height)
	end
	local scale = row.size
	if crown and not royal then
		local middle = drop + (40 - drop) * row.restPosition.Y.Scale
		local foot = Crown.spots[Catalog.mascot(row.mascot).id][2]
		scale = math.min(scale, (middle - CROWN_ROOM - 1) / math.max(1, -foot))
	end
	zoom.Scale = scale
	mark:SetAttribute("Cell", 1 / (scale * mark:GetAttribute("Zoom")))
	Crown.wear(mark, crown)
end

function RoomPanel.create(parent: Instance, leave: () -> (), muted: (boolean) -> ())
	local root = Screen.panel(
		parent,
		{ Name = "RoomPanel", Visible = false, BackgroundColor3 = Theme.LobbyNavy },
		Theme.LobbyCyan
	)
	root.BackgroundTransparency = if Screen.skin then 0 else 0.15
	-- What the frame takes on every side.
	local edge = if Screen.skin then 7 else 0
	local header = Screen.label(root, "PLAYERS", {
		Position = UDim2.fromOffset(8 + edge, 4 + edge),
		Size = UDim2.new(1, -16 - 2 * edge, 0, 18),
		Font = Theme.Mono,
		TextColor3 = Theme.LobbyCyan,
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 13,
	})
	local controls = Screen.frame(root, {
		Position = UDim2.fromOffset(6 + edge, 24 + edge),
		Size = UDim2.new(1, -12 - 2 * edge, 0, 44),
	})
	local invite = Screen.button(controls, "INVITE", function()
		local player = Players.LocalPlayer
		local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
		if ok and can then
			pcall(SocialService.PromptGameInvite, SocialService, player)
		end
	end, { Name = "Invite", BackgroundColor3 = Theme.SlateRaised })
	local isMuted = false
	local mute = Screen.button(
		controls,
		"MUTE",
		function() end,
		{ Name = "MuteEmotes", BackgroundColor3 = Theme.SlateRaised }
	)
	mute.Activated:Connect(function()
		isMuted = not isMuted
		mute.Text = if isMuted then "UNMUTE" else "MUTE"
		muted(isMuted)
	end)
	local leaveButton = Screen.button(controls, "LEAVE", leave, { Name = "Leave", Cue = "ui_back_close" })
	Screen.buttonColors(leaveButton, Theme.Danger, Color3.new(1, 1, 1))
	Screen.columns(controls, { invite, mute, leaveButton }, if edge > 0 then 8 else 4)
	local list = Screen.scroll(
		root,
		UDim2.new(1, -8 - 2 * edge, 1, -76 - 2 * edge - 3),
		UDim2.fromOffset(4 + edge, 75 + edge)
	)
	Screen.stack(list, 2, 4)

	local auras: { { frame: Frame, edge: UIStroke } } = {}
	for i = 1, Config.PartyCapacity - 1 do
		local frame = Kit.ring(root, 0, 0, 34, 34, Theme.LobbyCyan, 2, 0.28)
		frame.ZIndex, frame.Visible, frame.Interactable = 4, false, false
		auras[i] = { frame = frame, edge = frame:FindFirstChildOfClass("UIStroke") :: UIStroke }
	end
	local function removeRow(row: Row)
		for _, aura in auras do
			if aura.frame.Parent == row.badge then
				aura.frame.Visible = false
				aura.frame.Parent = root
			end
		end
		row.plate:Destroy()
	end

	local rows: { [number]: Row } = {}
	local order: { number } = {}
	local present = 0
	return {
		root = root,
		set = function(climbers: { Climber })
			local sorted = table.clone(climbers)
			table.sort(sorted, function(a, b)
				return if a.altitude == b.altitude then a.userId < b.userId else a.altitude > b.altitude
			end)
			header.Text = `PLAYERS ({#sorted})`
			if present > 0 and #sorted > 0 and #sorted ~= present then
				Sounds.play(if #sorted > present then "lobby_join" else "lobby_leave")
			end
			present = #sorted
			local seen: { [number]: boolean } = {}
			table.clear(order)
			for i, climber in sorted do
				local id = climber.userId
				seen[id], order[i] = true, id
				local row = rows[id]
				if not row or row.mascot ~= climber.mascot then
					if row then
						removeRow(row)
					end
					local created: Row = makeRow(list, climber)
					rows[id] = created
					row = created
				end
				local you = id == Players.LocalPlayer.UserId
				row.label = `{i}. {climber.name}{if you then " (you)" else ""}`
				if row.name then
					row.name.Text = row.label
				end
				row.plate.LayoutOrder = i
				local crown = Crown.of(id)
				if row.crown ~= crown then
					row.crown = crown
					wear(row, crown)
				end
				row.rarity.Text = `{Screen.format(climber.altitude)}m`
			end
			for id, row in rows do
				if not seen[id] then
					removeRow(row)
					rows[id] = nil
				end
			end
		end,
		climbs = function(active: { [number]: number }, clock: number, budget: Kit.FrameBudget)
			local still = Screen.reduceMotion
			local used = 0
			for _, id in order do
				local row = rows[id]
				local alpha = active[id] or 0
				local aura = auras[used + 1]
				if aura and root.Visible and alpha > 0.01 and budget.claim(1) then
					used += 1
					if aura.frame.Parent ~= row.badge then
						aura.frame.Parent = row.badge
						aura.edge.Color = row.tint
					end
					local beat = if still then 0.54 else 0.5 + 0.5 * math.sin(clock * 11 + id % 9)
					local diameter = 30 + beat * 8
					aura.frame.Position = row.holder.Position
					aura.frame.Size = UDim2.fromOffset(diameter, diameter)
					aura.frame.Visible = true
					aura.edge.Transparency = 1 - alpha * (0.42 + beat * 0.52)
				end
			end
			for i = used + 1, #auras do
				auras[i].frame.Visible = false
			end
		end,
		-- Another climber's emote: its picture stands in for their altitude while it lasts.
		emote = function(userId: number, id: string)
			local row = rows[userId]
			local def = Emotes.get(id)
			local art = EmoteArt.icon(id)
			if not row or not def or not art then
				return
			end
			row.emoteSerial += 1
			local serial = row.emoteSerial
			if row.picture then
				row.picture:Destroy()
			end
			local rarity = row.rarity
			local spot = Screen.frame(row.plate, {
				Name = "Emote",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -8, 0.5, 0),
				Size = UDim2.fromOffset(art.w, 36),
				ZIndex = 6,
			})
			EmotePen.still(spot, art, 1)
			row.picture = spot
			rarity.Visible = false
			task.delay(def.duration, function()
				if row.emoteSerial == serial then
					spot:Destroy()
					row.picture = nil
					rarity.Visible = true
				end
			end)
		end,
		layout = function(left: number, top: number, width: number, height: number)
			root.Position = UDim2.fromOffset(left, top)
			root.Size = UDim2.fromOffset(width, math.max(120, height))
		end,
	}
end

return RoomPanel

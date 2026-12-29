--!strict
-- The emotes in the player's bar, each with its own small picture. Shown while playing with others only: in a friend
-- room and in a ranked match, never in the lobby or on a solo climb. After an emote the pictures stay shaded until the
-- next one may be used. On a phone held sideways the row is folded behind one button, so that the pets and the question
-- keep their room; it folds again after a press.

local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Theme = require(Shared.Theme)
local EmoteArt = require(script.Parent.EmoteArt)
local EmotePen = require(script.Parent.EmotePen)
local Emotes = require(script.Parent.Emotes)
local Screen = require(script.Parent.Screen)

local EmoteBar = {}

local TALL, GAP = 44, 6
-- What the button's own frame takes on every side.
local RIM = 7

type Slot = { button: TextButton, picture: Frame?, id: string?, room: number, shade: Frame }

-- `muted`: the player wants to see (or no longer wants to see) what the others send.
function EmoteBar.create(parent: Instance, muted: (boolean) -> ())
	local root = Screen.panel(parent, {
		Name = "EmoteBar",
		ZIndex = 6, -- the open row goes over the small boards of the HUD
		BackgroundColor3 = Theme.LobbyNavy,
		Visible = false,
	}, Theme.LobbyCyan)
	root.BackgroundTransparency = if Screen.skin then 0 else 0.14
	local edge = if Screen.skin then 10 else 6

	local slots: { Slot } = {}
	local ids: { string } = {}
	local coolUntil = 0
	local open = false
	local fold: () -> ()
	local relay: () -> ()
	local opener = Screen.button(root, "", function()
		open = not open
		relay()
	end, {
		Name = "Open",
		BackgroundColor3 = Theme.SlateRaised,
		Visible = false,
	})
	EmotePen.still(opener, EmoteArt.laugh(), 1.5, 2)

	local function draw(slot: Slot, id: string?, room: number)
		if slot.id == id and slot.room == room then
			return
		end
		slot.id, slot.room = id, room
		if slot.picture then
			slot.picture:Destroy()
			slot.picture = nil
		end
		local picture = if id then EmoteArt.icon(id) else nil
		if picture then
			-- Whole pixels when there is room for them.
			local wide, tall = room - 2 * RIM, TALL - 2 * RIM + 4
			local cell = math.clamp(math.floor(math.min(wide / picture.w, tall / picture.h) * 2) / 2, 1, 2)
			slot.picture = EmotePen.still(slot.button, picture, cell, 2)
		end
		slot.button.Visible = picture ~= nil
	end
	local function cool(seconds: number)
		coolUntil = os.clock() + seconds
		for _, slot in slots do
			slot.shade.Size = UDim2.new(1, -2 * (RIM - 3), 1, -2 * (RIM - 3))
			slot.shade.Visible = true
			local tween = TweenService:Create(
				slot.shade,
				TweenInfo.new(seconds, Enum.EasingStyle.Linear),
				{ Size = UDim2.new(1, -2 * (RIM - 3), 0, 0) }
			)
			tween.Completed:Once(function(state)
				if state == Enum.PlaybackState.Completed then
					slot.shade.Visible = false
				end
			end)
			tween:Play()
		end
	end

	for i = 1, Config.EmoteBarSize do
		local button = Screen.button(root, "", function()
			local id = ids[i]
			local def = if id then Emotes.get(id) else nil
			if def and os.clock() >= coolUntil then
				-- A touch longer than the server's own wait, so that no press gets lost on the way.
				cool(def.cooldown + 0.15)
				Remotes.Emote:FireServer(id)
				fold()
			end
		end, {
			Name = "Emote" .. i,
			Cue = "none", -- the emote brings its own
			BackgroundColor3 = Theme.SlateRaised,
			Visible = false,
		})
		local shade = Screen.frame(button, {
			Name = "Wait",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -(RIM - 3)),
			BackgroundColor3 = Color3.new(),
			BackgroundTransparency = 0.45,
			Visible = false,
			ZIndex = 3,
		})
		slots[i] = { button = button, picture = nil, id = nil, room = 0, shade = shade }
	end
	local isMuted = false
	local mute: TextButton
	mute = Screen.button(root, "MUTE", function()
		isMuted = not isMuted
		mute.Text = if isMuted then "UNMUTE" else "MUTE"
		muted(isMuted)
	end, { Name = "MuteEmotes", BackgroundColor3 = Theme.SlateRaised, Visible = false })

	local place: { number | boolean } = { 0, 0, 0, 4, false }
	local folds = false
	-- Folded: everything stands in one row to the right of the button that opens it.
	local function layFolded()
		local step, count = TALL + GAP, if open then 1 else 0
		opener.Position, opener.Size = UDim2.fromOffset(edge, edge), UDim2.fromOffset(TALL, TALL)
		for i, slot in slots do
			draw(slot, ids[i], TALL)
			slot.button.Visible = open and ids[i] ~= nil
			slot.button.Position = UDim2.fromOffset(edge + i * step, edge)
			slot.button.Size = UDim2.fromOffset(TALL, TALL)
			if open and ids[i] then
				count += 1
			end
		end
		mute.Visible = open and place[5] == true
		if mute.Visible then
			mute.Position, mute.Size = UDim2.fromOffset(edge + count * step, edge), UDim2.fromOffset(84, TALL)
		end
		local long = 2 * edge + math.max(1, count) * step - GAP + (if mute.Visible then 84 + GAP else 0)
		root.Position = UDim2.fromOffset(
			math.max(8, math.min(place[1] :: number, place[3] :: number - long)),
			place[2] :: number
		)
		root.Size = UDim2.fromOffset(long, 2 * edge + TALL)
	end
	local function lay()
		opener.Visible = folds
		if folds then
			layFolded()
			return
		end
		local x, y, width, columns, sound =
			place[1] :: number,
			place[2] :: number,
			place[3] :: number,
			place[4] :: number,
			place[5] :: boolean
		local shown = 0
		for i in slots do
			shown += if ids[i] then 1 else 0
		end
		local cells = shown + (if sound then 1 else 0)
		-- The mute button takes a row of its own under a block of pictures.
		local across = math.max(1, math.min(columns, cells))
		local step = math.floor((width - 2 * edge + GAP) / columns)
		local rows = math.max(1, math.ceil(shown / columns))
		local below = sound and columns < Config.EmoteBarSize + 1
		if below then
			rows += 1
		end
		for i, slot in slots do
			draw(slot, ids[i], step - GAP)
			slot.button.Visible = ids[i] ~= nil
			slot.button.Position = UDim2.fromOffset(
				edge + (i - 1) % columns * step,
				edge + math.floor((i - 1) / columns) * (TALL + GAP)
			)
			slot.button.Size = UDim2.fromOffset(step - GAP, TALL)
		end
		mute.Visible = sound
		if below then
			mute.Position = UDim2.fromOffset(edge, edge + (rows - 1) * (TALL + GAP))
			mute.Size = UDim2.fromOffset(across * step - GAP, TALL)
		else
			mute.Position = UDim2.fromOffset(edge + shown * step, edge)
			mute.Size = UDim2.fromOffset(step - GAP, TALL)
		end
		root.Position = UDim2.fromOffset(x, y)
		root.Size = UDim2.fromOffset(2 * edge - GAP + across * step, 2 * edge - GAP + rows * (TALL + GAP))
	end

	fold = function()
		if folds and open then
			open = false
			lay()
		end
	end
	relay = lay

	return {
		root = root,
		-- Closes the row again.
		fold = fold,
		set = function(bar: { string }?)
			ids = bar or {}
			lay()
		end,
		-- `columns`: pictures beside each other. `sound`: with a mute button of its own, where no room list has one.
		-- `folded`: behind one button; `width` is then where the open row has to end.
		layout = function(
			x: number,
			y: number,
			width: number,
			columns: number,
			sound: boolean,
			folded: boolean?
		)
			place = { x, y, width, columns, sound }
			folds = folded == true
			lay()
		end,
		height = function(): number
			return root.Size.Y.Offset
		end,
		empty = function(): boolean
			return ids[1] == nil and place[5] ~= true
		end,
	}
end

return EmoteBar

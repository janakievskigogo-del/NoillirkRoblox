--!strict
-- The trading window: everyone here, who can be asked for a trade and who is asking. Also the board that shows new pets
-- after a trade or from the daily egg.
-- It only shows what TradeService sent; `act` passes a press on.

local Shared = game:GetService("ReplicatedStorage").Shared
local Catalog = require(Shared.Catalog)
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
local StallArt = require(script.Parent.Parent.StallArt)
local RankBadge = require(script.Parent.RankBadge)

local Market = {}

local SOFT = Color3.fromHex("#B9C3D6")
local LEFT = Enum.TextXAlignment.Left

-- The button on a row, by what the other player can do right now.
local WORDS: { [string]: string } = {
	free = "TRADE",
	asked = "ASKED",
	later = "LATER",
	off = "OFF",
	playing = "PLAYING",
	trading = "TRADING",
	asks = "ACCEPT",
}
-- Shown in place of the list when this player cannot trade.
local BLOCKED: { [string]: string } = {
	account = "TRADING ISN'T AVAILABLE FOR YOUR ACCOUNT",
	wait = "ONE MOMENT...",
	egg = "HATCH YOUR EGG TO OPEN TRADING",
	busy = "LEAVE THE QUEUE TO TRADE",
}

type Row = {
	frame: Frame,
	pet: Frame,
	badge: Frame,
	setBadge: (number?) -> (),
	name: TextLabel,
	under: TextLabel,
	no: TextButton,
	yes: TextButton,
	state: string,
	petId: string,
}

function Market.open(
	parent: Instance,
	requests: () -> boolean,
	switch: () -> (),
	act: (string, number) -> (),
	close: () -> ()
): (Frame, (any) -> (), () -> ())
	local dims = Vector2.new(680, 518)
	local shade, body = Screen.modal(parent, "TRADING", nil, dims)
	Screen.seat(shade, dims)
	local scroll = Screen.scroll(body, UDim2.new(1, 0, 1, -60))
	Screen.stack(scroll, 4, 8)
	local empty = Screen.label(body, BLOCKED.wait, {
		Name = "Empty",
		Size = UDim2.new(1, -40, 1, -60),
		Position = UDim2.fromOffset(20, 0),
		TextColor3 = SOFT,
		MaxTextSize = 20,
		TextWrapped = true,
	})
	local rows: { [number]: Row } = {}
	local wide = false

	local function build(id: number): Row
		local frame = Screen.panel(
			scroll,
			{ Size = UDim2.new(1, -6, 0, 84), BackgroundColor3 = Theme.SlateRaised, Skin = "well" },
			Theme.PromptEdge
		)
		local badge, setBadge = RankBadge.create(frame)
		badge.AnchorPoint = Vector2.new(0.5, 0.5)
		local row: Row
		row = {
			frame = frame,
			pet = StallArt.pet(frame, "Capybara", 0, 0, 2),
			badge = badge,
			setBadge = setBadge,
			name = Screen.label(frame, "", { TextXAlignment = LEFT }),
			under = Screen.label(frame, "", { TextXAlignment = LEFT }),
			no = Screen.button(frame, "NO", function()
				act("decline", id)
			end, { Name = "No", AnchorPoint = Vector2.new(1, 0.5) }),
			yes = Screen.button(frame, "", function()
				local state = row.state
				if state == "asks" then
					act("accept", id)
				elseif state == "asked" then
					act("unask", id)
				elseif state == "free" then
					act("ask", id)
				end
			end, { Name = "Trade", AnchorPoint = Vector2.new(1, 0.5) }),
			state = "",
			petId = "",
		}
		return row
	end

	local function place(row: Row)
		local high = if wide then 84 else 54
		local button = if wide then 120 else 78
		row.frame.Size = UDim2.new(1, -6, 0, high)
		row.pet.Position = UDim2.fromOffset(if wide then 45 else 27, high // 2)
		row.badge.Position = UDim2.fromOffset(if wide then 118 else 68, high // 2)
		row.badge.Size = UDim2.fromOffset(if wide then 60 else 34, if wide then 60 else 34)
		local asks = row.state == "asks"
		-- An upright phone has no room for the badge beside two buttons.
		local bare = asks and body.AbsoluteSize.X < 400
		row.badge.Visible = not bare
		local x = if wide then 160 elseif bare then 50 else 92
		row.yes.Position = UDim2.new(1, if wide then -14 else -9, 0.5, 0)
		row.yes.Size = UDim2.fromOffset(button, if wide then 54 else 44)
		row.no.Position = UDim2.new(1, -(button + (if wide then 25 else 17)), 0.5, 0)
		row.no.Size = UDim2.fromOffset(if wide then 84 else 52, if wide then 54 else 44)
		row.no.Visible = asks
		local taken = button + (if wide then 30 else 20) + (if asks then (if wide then 95 else 60) else 0)
		for i, label in { row.name, row.under } do
			local tall = if wide then (if i == 1 then 26 else 20) else (if i == 1 then 19 else 15)
			label.Position = UDim2.fromOffset(x, high // 2 - (if i == 1 then tall else -2))
			label.Size = UDim2.new(1, -x - taken, 0, tall)
			local limit = label:FindFirstChildOfClass("UITextSizeConstraint")
			if limit then
				limit.MaxTextSize = if wide then (if i == 1 then 21 else 15) else (if i == 1 then 15 else 12)
			end
		end
		if row.petId ~= "" then
			StallArt.setPet(row.pet, row.petId, if wide then 4 else 2)
		end
	end

	local footer = Screen.button(body, "", switch, {
		Name = "Requests",
		Position = UDim2.new(0, 4, 1, -48),
		Size = UDim2.new(0.58, -8, 0, 46),
	})
	Screen.accent(
		Screen.button(body, "DONE", close, {
			Position = UDim2.new(0.58, 4, 1, -48),
			Size = UDim2.new(0.42, -8, 0, 46),
		}),
		Theme.Gold
	)
	local function setting()
		local on = requests()
		footer.Text = "TRADE REQUESTS " .. (if on then "ON" else "OFF")
		Screen.buttonColors(
			footer,
			if on then Theme.LobbyCyan else Theme.PanelDeep,
			if on then Theme.Ink else Theme.InkOnDark
		)
	end
	setting()

	local function fit()
		wide = body.AbsoluteSize.X >= 520 and body.AbsoluteSize.Y >= 330
		for _, row in rows do
			place(row)
		end
	end
	body:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	local function update(view: any)
		local seen: { [number]: boolean } = {}
		local list = if view.blocked then {} else view.rows
		for order, entry in list do
			seen[entry.userId] = true
			local row = rows[entry.userId] or build(entry.userId)
			rows[entry.userId] = row
			row.frame.LayoutOrder = order
			row.name.Text = entry.name
			local asks = entry.state == "asks"
			row.under.Text = if asks
				then "WANTS TO TRADE"
				else string.upper(RankBadge.names[entry.badge]) .. "  ·  " .. entry.pets .. (if entry.pets
						== 1
					then " PET"
					else " PETS")
			row.under.TextColor3 = if asks then Theme.Gold else SOFT
			row.setBadge(entry.badge)
			row.state, row.petId = entry.state, entry.pet
			local open = asks or entry.state == "free"
			row.yes.Text = WORDS[entry.state] or "OFF"
			row.yes.Interactable = open or entry.state == "asked"
			Screen.buttonColors(
				row.yes,
				if asks then Theme.Gold elseif open then Theme.LobbyCyan else Theme.PanelDeep,
				if open then Theme.Ink elseif entry.state == "asked" then Theme.InkOnDark else SOFT
			)
			place(row)
		end
		for id, row in rows do
			if not seen[id] then
				row.frame:Destroy()
				rows[id] = nil
			end
		end
		empty.Visible = #list == 0
		empty.Text = if view.blocked then BLOCKED[view.blocked] or BLOCKED.wait else "NO ONE ELSE IS HERE YET"
	end
	return shade, update, setting
end

-- What the trade brought, or the egg.
function Market.done(parent: Instance, result: any, close: () -> (), title: string?): Frame
	local dims = Vector2.new(600, 420)
	local shade, body = Screen.modal(parent, title or "TRADE DONE", nil, dims)
	Screen.seat(shade, dims)
	local count = #result.got
	local pets, names, tiers = {}, {}, {}
	for i, id in result.got do
		local mascot = Catalog.mascot(id)
		pets[i] = StallArt.pet(body, id, 0, 0, 4)
		names[i] = Screen.label(body, mascot.name)
		tiers[i] = Screen.label(body, mascot.rarity, { TextColor3 = Catalog.color(mascot.rarity) })
	end
	local line = Screen.label(
		body,
		if count == 0
			then "YOU GAVE " .. #result.gave .. (if #result.gave == 1 then " PET" else " PETS")
			elseif count == 1 then "IS YOURS NOW"
			else "ARE YOURS NOW",
		{ TextColor3 = if count == 0 then Theme.InkOnDark else SOFT }
	)
	local button = Screen.button(body, "DONE", close, {
		Position = UDim2.new(0, 8, 1, -50),
		Size = UDim2.new(1, -16, 0, 48),
	})
	Screen.accent(button, Theme.Gold)
	local function fit()
		local w, h = body.AbsoluteSize.X, body.AbsoluteSize.Y - 58
		if h < 60 or w < 120 then
			return
		end
		local tall = h >= 250
		local text = if tall then 24 else 18
		local step = math.min(if tall then 210 else 130, w / math.max(1, count))
		local cell = math.clamp(math.min((h - 3 * text - 16) // 18, (step - 8) // 16), 2, 8)
		local top = (h - 16 * cell - 3 * text - 8) / 2
		for i, pet in pets do
			local x = w / 2 + (i - (count + 1) / 2) * step
			StallArt.setPet(pet, result.got[i], cell)
			pet.Position = UDim2.fromOffset(math.round(x), math.round(top + 8 * cell))
			for j, label in { names[i], tiers[i] } do
				label.Size = UDim2.fromOffset(step - 8, if j == 1 then text else text - 6)
				label.Position = UDim2.fromOffset(
					math.round(x - step / 2 + 4),
					math.round(top + 16 * cell + 8 + (if j == 1 then 0 else text))
				)
			end
		end
		line.Size = UDim2.new(1, 0, 0, if count == 0 then text + 4 else text - 6)
		line.Position = UDim2.fromOffset(
			0,
			if count == 0 then h / 2 - text / 2 else math.round(top + 16 * cell + 12 + 2 * text)
		)
	end
	body:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return shade
end

return Market

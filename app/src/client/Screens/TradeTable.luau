--!strict
-- The trade table: what both players give, in the frames of their ranks, and this player's pets underneath. After both
-- press READY it turns into the last look, where CONFIRM only works once the wait is over.
-- It only shows what TradeService sent; `act` passes a press on.

local Shared = game:GetService("ReplicatedStorage").Shared
local Catalog = require(Shared.Catalog)
local Config = require(Shared.Config)
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
local RankArt = require(script.Parent.Parent.RankArt)
local StallArt = require(script.Parent.Parent.StallArt)
local Skin = require(script.Parent.Parent.Skin)

local TradeTable = {}

local SOFT = Color3.fromHex("#C3CCDE")
local GREEN = Color3.fromHex("#7EF0B4")
local WARN = Color3.fromHex("#FF9A8C")
local FACE, OVER, BARE = Color3.fromHex("#18233A"), Color3.fromHex("#26365A"), Color3.fromHex("#111A2B")
local NO_RIM = "#2C3850"
local LOCKED_RIM = "#3A455C"
local offset = UDim2.fromOffset

local function put(node: GuiObject, x: number, y: number, w: number, h: number)
	node.Position, node.Size = offset(math.round(x), math.round(y)), offset(math.round(w), math.round(h))
end
local function textSize(label: TextLabel, size: number)
	local limit = label:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		limit.MaxTextSize = size
	end
end

type Slot = {
	button: TextButton,
	show: (id: string?, off: boolean?, flip: boolean?) -> (),
	size: (w: number, h: number, cell: number) -> (),
}
-- One pet tile. Empty slots are dark; pets that cannot be given are dimmed and carry a padlock.
local function slot(parent: Instance, press: () -> ()): Slot
	local button = Screen.button(parent, "", press, {
		Name = "Slot",
		Skin = false,
		Outlined = false,
		BackgroundTransparency = 1,
	})
	button:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function()
		if button.BackgroundTransparency ~= 1 then
			button.BackgroundTransparency = 1
		end
	end)
	local limit = button:FindFirstChildOfClass("UISizeConstraint")
	if limit then
		limit:Destroy()
	end
	local face = Screen.frame(button, { Name = "Face", BackgroundTransparency = 0, ZIndex = -6 })
	-- Under the rim, which is drawn after it.
	local pet = StallArt.pet(button, "Capybara", 0, 0, 2, false, -5)
	local lock = StallArt.picture(button, "padlock", 0, 0, 1, 4)
	local name, tier = Screen.label(button, ""), Screen.label(button, "")
	local shown: string? = nil
	local dim, turned, over = false, false, false
	local width, height, px = 52, 54, 2
	local function paint()
		face.BackgroundColor3 = if not shown then BARE elseif over and not dim then OVER else FACE
	end
	local function draw()
		put(button, button.Position.X.Offset, button.Position.Y.Offset, width, height)
		put(face, px, px, width - 2 * px, height - 2 * px)
		local named = width >= 86 and height >= 110
		pet.Visible, lock.Visible = shown ~= nil, shown ~= nil and dim
		name.Visible, tier.Visible = shown ~= nil and named, shown ~= nil and named
		local rim = NO_RIM
		if shown then
			local mascot = Catalog.mascot(shown)
			local color = Catalog.color(mascot.rarity)
			rim = if dim then LOCKED_RIM else "#" .. color:ToHex()
			local cell = if named then math.min(5, (height - 58) // 16) else math.min(3, (height - 6) // 16)
			StallArt.setPet(pet, shown, cell, turned)
			Screen.fade(pet, if dim then 0.62 else 0)
			pet.Position = offset(width // 2, if named then px * 3 + 8 * cell + 2 else height // 2)
			name.Text, tier.Text = mascot.name, mascot.rarity
			name.TextColor3 = if dim then Color3.fromHex("#8F9BB2") else Theme.InkOnDark
			tier.TextColor3 = if dim then Color3.fromHex("#7A879F") else color
			put(name, 7, height - 43, width - 14, 18)
			put(tier, 7, height - 25, width - 14, 14)
			textSize(name, 14)
			textSize(tier, 12)
			lock.Position = offset(width - (if named then 18 else 12), if named then 22 else 14)
		end
		Skin.dress(button, "slot", { picture = rim, cell = px, theme = "forest" })
		paint()
	end
	for _, signal in { button.MouseEnter, button.SelectionGained } :: { RBXScriptSignal } do
		signal:Connect(function()
			over = true
			paint()
		end)
	end
	for _, signal in { button.MouseLeave, button.SelectionLost } :: { RBXScriptSignal } do
		signal:Connect(function()
			over = false
			paint()
		end)
	end
	return {
		button = button,
		show = function(id, off, flip)
			if shown ~= id or dim ~= (off == true) or turned ~= (flip == true) then
				shown, dim, turned = id, off == true, flip == true
				draw()
			end
		end,
		size = function(w, h, cell)
			width, height, px = w, h, cell
			draw()
		end,
	}
end

-- How much a side is worth, roughly: each rarity counts three times the one below it.
local function weight(pets: { string }): number
	local sum = 0
	for _, id in pets do
		sum += 3 ^ Catalog.rank(Catalog.mascot(id).rarity)
	end
	return sum
end

type Side = {
	frame: Frame,
	plate: any,
	slots: { Slot },
	under: TextLabel,
}

function TradeTable.open(
	parent: Instance,
	owned: { string },
	act: (string, any) -> (),
	first: any
): (Frame, (any) -> (), () -> ())
	local shade = Screen.frame(parent, {
		Name = "TradeTable",
		Size = UDim2.fromScale(1, 1),
		Active = true,
		ZIndex = 50,
	})
	Screen.backdrop(shade, Color3.fromHex("#050A10"), 0.35)
	local view = first
	local say: string? = nil -- why a pet cannot be given, for a moment
	local sayEnds = 0
	local paint: () -> ()

	local function reason(id: string): string?
		if id == Config.Mascots[1].id then
			return "YOUR STARTER PET STAYS WITH YOU"
		elseif not Catalog.tradable(id) then
			return "GAME PASS PETS CAN'T BE TRADED"
		elseif table.find(view.kept or {}, id) then
			return "PETS FROM THE DAILY EGG STAY WITH YOU"
		elseif table.find(view.taken, id) then
			return string.upper(view.them.name) .. " ALREADY HAS THIS PET"
		end
		return nil
	end

	local function side(mine: boolean): Side
		local frame = Screen.frame(shade, { Name = if mine then "You" else "Them" })
		local slots = {}
		for i = 1, Config.TradePets do
			slots[i] = slot(frame, function()
				local id = view.you.give[i]
				if mine and id and view.stage == "open" then
					say = nil
					act("remove", id)
				end
			end)
		end
		return {
			frame = frame,
			plate = RankArt.plate(
				frame,
				if mine then "YOU GIVE" else string.upper(view.them.name) .. " GIVES"
			),
			slots = slots,
			under = Screen.label(frame, ""),
		}
	end
	local you, them = side(true), side(false)

	local strip = Screen.panel(shade, {
		Name = "Pets",
		BackgroundColor3 = Theme.Slate,
		SkinOptions = { deco = 0, seed = 3 },
	}, Theme.PanelEdge)
	local title = Screen.label(strip, "YOUR PETS")
	local scroll = Screen.scroll(strip, UDim2.fromScale(1, 1))
	scroll.ScrollingDirection = Enum.ScrollingDirection.XY
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.None
	-- Pets that can be given first, rarest first.
	local pets = table.clone(owned)
	table.sort(pets, function(a, b)
		local x, y = reason(a) == nil, reason(b) == nil
		if x ~= y then
			return x
		end
		local p, q = Catalog.rank(Catalog.mascot(a).rarity), Catalog.rank(Catalog.mascot(b).rarity)
		return if p == q then a < b else p > q
	end)
	local tiles: { Slot } = {}
	for i, id in pets do
		tiles[i] = slot(scroll, function()
			if view.stage ~= "open" then
				return
			end
			local why = reason(id)
			say, sayEnds = why, os.clock() + 4
			if table.find(view.you.give, id) then
				act("remove", id)
			elseif not why then
				if #view.you.give >= Config.TradePets then
					say = Config.TradePets .. " PETS AT MOST"
				else
					act("add", id)
				end
			end
			paint()
		end)
	end
	local look = Screen.label(strip, "LOOK AGAIN BEFORE YOU CONFIRM")
	local forever = Screen.label(strip, "A TRADE CAN'T BE UNDONE", { TextColor3 = SOFT })
	local warning = Screen.label(strip, "", { TextColor3 = WARN })

	local back = Screen.button(shade, "CANCEL", function()
		act(if view.stage == "check" then "change" else "leave", nil)
	end, { Name = "Back" })
	local go = Screen.button(shade, "READY", function()
		if view.stage == "check" then
			act("confirm", view.version)
		elseif view.you.ready then
			act("unready", nil)
		else
			act("ready", view.version)
		end
	end, { Name = "Go" })

	local function layout()
		local size = shade.AbsoluteSize
		local w, h = size.X, size.Y
		if w < 200 or h < 150 then
			return
		end
		local upright = h > w
		local big = w >= 1180 and h >= 640
		local phone = not big and not upright and h < 540
		local tight = phone and h < 300
		local cell = if big then 3 else 2
		local art = math.min(cell, math.max(Screen.cell(), 2))
		local gap = if big then 96 elseif phone then 10 elseif upright then 12 else 60
		local _, free = Screen.clear(size, 0)
		local pw = if big
			then 510
			elseif phone then math.min(262, (free - gap - 16) // 2)
			elseif upright then math.min(400, (w - gap - 24) // 2)
			else math.min(440, (w - gap - 76) // 2)
		local plain = phone or upright
		local rim = if big then 33 else 16
		local roomy = upright and w >= 600 -- an upright tablet: two lines of big tiles
		local columns = if upright and (pw < 330 or roomy) then 2 else 4
		local between = if big then 9 elseif phone then 4 else 6
		local sw = math.min(
			if phone then 52 elseif roomy then 124 else 102,
			(pw - 2 * rim - (columns - 1) * between) // columns
		)
		local sh = if phone then sw + 2 elseif sw >= 86 then (if big or roomy then 138 else 126) else sw
		local lines = Config.TradePets // columns
		local plateH = if big then 48 else 26
		local head = if big then 48 elseif tight then 22 else 28
		local foot = if big then 72 elseif tight then 34 else 40
		local ph = head + lines * sh + (lines - 1) * between + foot
		local bh = if big then 66 elseif tight then 40 elseif phone then 44 else 54
		local tileW = if phone then 52 elseif w < 600 then 64 else 102
		local tileH = if tileW == 102 then (if big then 138 else 126) else tileW + 2
		local stripHead = if big then 50 elseif phone then 24 else 32
		local stripFoot = if big then 20 else 14
		local stripH = stripHead + tileH + stripFoot
		local space = if big then 32 elseif tight then 5 else 12
		local top = if big then 44 elseif phone then 10 else 26
		local total = top + ph + 2 * space + stripH + bh + 6
		local whole = 2 * pw + gap
		if upright then
			-- Room to spare: the pets get more lines.
			local more = math.max(0, (h - total) // (tileH + 6))
			more = math.min(more, 3)
			stripH += more * (tileH + 6)
			total += more * (tileH + 6)
		end
		top += math.floor(math.max(0, h - total) * 0.45)
		local cx = Screen.clear(size, whole + 16)
		for i, part in { you, them } do
			local x = if i == 1 then cx - gap / 2 - pw else cx + gap / 2
			put(part.frame, x, top, pw, ph)
			local rank = if i == 1 then view.you.badge else view.them.badge
			RankArt.dress(part.frame, rank, {
				cell = art,
				thick = if big then 8 else 5,
				plain = plain,
				small = not big,
			})
			part.plate.layout(
				rank,
				pw // 2,
				-(plateH // 3),
				math.min(pw - 40, if big then 276 else 150),
				plateH,
				art,
				if big then 20 else 13,
				plain
			)
			local left = (pw - columns * sw - (columns - 1) * between) // 2
			for n, one in part.slots do
				local column, line = (n - 1) % columns, (n - 1) // columns
				one.button.Position = offset(left + column * (sw + between), head + line * (sh + between))
				one.size(sw, sh, cell)
			end
			local lower = head + lines * sh + (lines - 1) * between
			put(part.under, rim, lower + 2, pw - 2 * rim, ph - lower - (if plain then 14 else 26))
			textSize(part.under, if big then 16 elseif phone then 12 else 14)
		end
		local y = top + ph + space
		put(strip, cx - whole / 2, y, whole, stripH)
		put(title, 20, if big then 14 else 7, whole - 40, stripHead - (if big then 20 else 9))
		textSize(title, if big then 17 else 13)
		local inside = 6 * cell
		put(scroll, inside, stripHead, whole - 2 * inside, stripH - stripHead - 4 * cell)
		local perLine = if upright
			then math.max(1, (whole - 2 * inside - 6 + between) // (tileW + between))
			else #tiles
		local used = math.min(perLine, #tiles)
		local start = math.max(2, (whole - 2 * inside - used * tileW - math.max(0, used - 1) * between) // 2)
		for i, tile in tiles do
			local column, line = (i - 1) % perLine, (i - 1) // perLine
			tile.button.Position = offset(start + column * (tileW + between), line * (tileH + between))
			tile.size(tileW, tileH, cell)
		end
		local count = math.ceil(#tiles / math.max(1, perLine))
		scroll.CanvasSize = offset(
			if upright then 0 else start * 2 + used * (tileW + between) - between,
			count * (tileH + between) - between
		)
		scroll.ScrollingDirection = if upright then Enum.ScrollingDirection.Y else Enum.ScrollingDirection.X
		local line = math.min(stripH * 0.24, if big then 50 else 34)
		for i, label in { look, forever, warning } do
			put(label, 24, stripH * 0.54 + line * (i - 2) - 14, whole - 48, 28)
			textSize(label, if big then (if i == 1 then 25 else 18) else (if i == 1 then 17 else 13))
		end
		local wide = if big then 330 elseif phone then 190 else math.min(250, whole * 0.6 - 8)
		local small = if big then 210 elseif phone then 112 else math.min(150, whole * 0.4)
		y += stripH + space
		put(back, cx - (small + wide + 12) / 2, y, small, bh)
		put(go, cx - (small + wide + 12) / 2 + small + 12, y, wide, bh)
	end

	local function names(list: { string }): string
		local words = {}
		for i, id in list do
			words[i] = Catalog.mascot(id).name
		end
		return table.concat(words, " + ")
	end
	local function tick()
		if say and os.clock() > sayEnds then
			say = nil
			paint()
			return
		end
		local check = view.stage == "check"
		local wait = if check then math.ceil(view.confirmAt - workspace:GetServerTimeNow()) else 0
		local mine = if check then view.you.confirmed else view.you.ready
		local filled = #view.you.give + #view.them.give > 0
		local text = if view.stage == "trading"
			then "TRADING..."
			elseif mine then "WAITING FOR " .. string.upper(view.them.name)
			elseif wait > 0 then "CONFIRM IN " .. wait
			elseif check then "CONFIRM"
			else "READY"
		local bright = view.stage ~= "trading" and not mine and wait <= 0 and filled
		if go.Text ~= text or go:GetAttribute("Bright") ~= bright then
			go.Text = text
			go:SetAttribute("Bright", bright)
			go.Interactable = bright or (mine and view.stage == "open")
			Screen.buttonColors(
				go,
				if bright then Theme.Gold else Theme.PanelDeep,
				if bright then Theme.Ink else SOFT
			)
		end
	end
	paint = function()
		local check = view.stage ~= "open"
		for i, part in { you, them } do
			local data = if i == 1 then view.you else view.them
			for n, one in part.slots do
				one.show(data.give[n], false, i == 2)
				one.button.Interactable = i == 1 and not check and data.give[n] ~= nil
				one.button.Selectable = one.button.Interactable
			end
			local done = if check then data.confirmed or view.stage == "trading" else data.ready
			local small = part.frame.AbsoluteSize.X < 300
			part.under.Text = if done
				then (if check then "CONFIRMED" else "READY")
				elseif #data.give == 0 then (if check
					then "NOTHING"
					elseif i == 1 then "TAP A PET BELOW"
					else "CHOOSING...")
				elseif small then names(data.give)
				elseif check then (if i == 1 then "YOU GIVE THIS" else "YOU GET THIS")
				elseif i == 1 then "TAP A PET TO TAKE IT BACK"
				else "NOT READY YET"
			part.under.TextColor3 = if done then GREEN else SOFT
		end
		title.Visible, scroll.Visible = not check, not check
		title.Text = say or "YOUR PETS"
		title.TextColor3 = if say then Theme.Gold else Theme.InkOnDark
		for i, tile in tiles do
			local id = pets[i]
			local used = table.find(view.you.give, id) ~= nil
			tile.show(if used then nil else id, reason(id) ~= nil)
		end
		look.Visible, forever.Visible = check, check
		local risky = weight(view.you.give) > weight(view.them.give) * 1.5
		warning.Visible = check and risky
		warning.Text = if #view.them.give == 0
			then "YOU GET NOTHING BACK"
			else "YOUR SIDE IS RARER THAN THEIRS"
		back.Text = if view.stage == "check" then "CHANGE" else "CANCEL"
		back.Interactable = view.stage ~= "trading"
		tick()
	end
	shade:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		layout()
		paint()
	end)
	layout()
	paint()
	return shade, function(latest: any)
		view = latest
		paint()
	end, tick
end

return TradeTable

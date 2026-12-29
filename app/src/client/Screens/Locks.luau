--!strict
-- A new player's lobby while the Cracked Egg is unopened: padlocks over the closed buttons, a sign counting the games
-- left, JOIN A FRIEND in place of PLAY MULTIPLAYER, and OPEN THE EGG once the shell is ready.

local TextService = game:GetService("TextService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Theme = require(Shared.Theme)
local CrackedEgg = require(script.Parent.Parent.Mascots.CrackedEgg)
local Screen = require(script.Parent.Parent.Screen)
local Sounds = require(script.Parent.Parent.Sounds)
local Ui = require(script.Parent.Parent.Ui)

local Locks = {}

-- art moves with the button's shake (its "Rest" attribute is where it stays); swell: it also grows as it opens.
type Closed = {
	button: GuiObject,
	art: GuiObject,
	lock: (boolean) -> (), -- paints it closed, or as it was
	spot: () -> (UDim2, number), -- the padlock's middle and px per pixel of the padlock
	swell: boolean?,
}
type Parts = {
	root: Frame,
	closed: { [string]: Closed }, -- Shop, Ranked, Daily
	multi: { art: ImageLabel, friends: (boolean) -> () }, -- friends: whether it says JOIN A FRIEND
	begin: (boolean) -> (), -- whether BEGIN ASCENT says OPEN THE EGG
}

local SHADE = 0.16 -- s a padlock's shackle takes to open; the button lights up then
-- on: when it opens, in seconds of the hatch.
local CLOSED: { [string]: { say: string, on: number } } = {
	Ranked = { say = "RANKED", on = 5.15 },
	Daily = { say = "THE DAILY", on = 5.45 },
	Shop = { say = "THE SHOP", on = 5.75 },
}
local FRIEND_ON = 6.05
local LAST_ON = 6.05

local METAL = { K = "#15131A", t = "#E6ECF6", T = "#C3CCDC", s = "#8C97AD" }
local BRASS = { K = "#15131A", h = "#FFF0A0", y = "#FFD24D", o = "#D48A1C" }
local SHACKLE = {
	"..KKKKKKK..",
	".KttttttsK.",
	".KtTKKKTsK.",
	".KtTK.KTsK.",
	".KtTK.KTsK.",
	".KtTK.KTsK.",
	".KtTK.KTsK.",
}
local CASE = {
	"KK..KKK..KK",
	"KhhhhhhhhyK",
	"KyyyKKKyyoK",
	"KyyyKKKyyoK",
	"KyyyyKyyyoK",
	"KyyyyKyyyoK",
	"KoooooooooK",
	"KKKKKKKKKKK",
}
local PIP = { "..KKK..", ".KwwsK.", "KwwwwsK", "KwwwwsK", "KwwwssK", ".KsssK.", "..KKK.." }
local PIP_ON = { K = "#0A0F19", w = "#FFE9BD", s = "#D9B07A" }
local PIP_OFF = { K = "#0A0F19", w = "#4A5A80", s = "#364466" }
local function countdown(games: number): string
	return if games >= 3
		then "READY TO HATCH"
		elseif games == 2 then "1 GAME TO HATCH"
		else `{3 - games} GAMES TO HATCH`
end

function Locks.create(home: Parts)
	local stage: number? = nil -- finished games shown, or nil when nothing is locked
	local clock = 0
	local hatch: number? = nil -- seconds into the hatch
	local crack: number? = nil -- seconds into the crack after a game
	local nudged: { key: string, say: string, at: number }? = nil

	type Lock = {
		part: Closed,
		frame: Frame,
		shackle: Frame,
		pieces: { Frame },
		light: Frame,
		scale: UIScale?,
		spot: UDim2,
		open: boolean,
	}
	local function light(art: GuiObject): Frame
		local glow = Screen.frame(art, {
			Name = "Unlocked",
			BackgroundColor3 = Color3.fromHex("#FFF3C8"),
			Position = UDim2.fromScale(0.03, 0.06),
			Size = UDim2.fromScale(0.94, 0.88),
			ZIndex = 5,
			Visible = false,
		})
		Ui.corner(6).Parent = glow
		return glow
	end
	local locks: { [string]: Lock } = {}
	for key in CLOSED do
		local part = home.closed[key]
		local frame = Screen.frame(part.button, {
			Name = "Padlock",
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 6,
			Visible = false,
		})
		local shackle = CrackedEgg.picture(frame, "Shackle", SHACKLE, METAL)
		shackle.Size = UDim2.fromScale(1, 7 / 12)
		local case = CrackedEgg.picture(frame, "Case", CASE, BRASS)
		case.Position, case.Size, case.ZIndex = UDim2.fromScale(0, 4 / 12), UDim2.fromScale(1, 8 / 12), 2
		local pieces = {}
		for _, piece in frame:GetDescendants() do
			if piece:IsA("Frame") and piece.BackgroundTransparency == 0 then
				table.insert(pieces, piece)
			end
		end
		locks[key] = {
			part = part,
			frame = frame,
			shackle = shackle,
			pieces = pieces,
			light = light(part.art),
			scale = if part.swell then Ui.make("UIScale", { Parent = part.art }) else nil,
			spot = UDim2.new(),
			open = true,
		}
	end

	local multi = home.multi
	local multiGlow, multiScale = light(multi.art), Ui.make("UIScale", { Parent = multi.art })

	-- The sign on the panel's top beam.
	local sign = Screen.panel(home.root, {
		Name = "HatchSign",
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = Theme.Slate,
		ZIndex = 4,
		Visible = false,
		SkinOptions = { theme = "forest", deco = 1, seed = 3 },
	}, Theme.GoldEdge)
	local face = Screen.frame(sign, {
		Name = "Face",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ClipsDescendants = true,
	})
	local pips: { { on: Frame, off: Frame } } = {}
	for i = 1, 3 do
		local function pip(name: string, palette: { [string]: string }): Frame
			local frame = CrackedEgg.picture(face, name .. i, PIP, palette)
			frame.AnchorPoint = Vector2.new(0.5, 0.5)
			return frame
		end
		pips[i] = { on = pip("PipOn", PIP_ON), off = pip("PipOff", PIP_OFF) }
	end
	local label = Ui.make("TextLabel", {
		Name = "Words",
		BackgroundTransparency = 1,
		Font = Theme.Title,
		TextXAlignment = Enum.TextXAlignment.Left,
		AnchorPoint = Vector2.new(0, 0.5),
		Parent = face,
	})
	local cell, textSize = 3, 16

	local function write()
		if not stage then
			return
		end
		local locked = nudged
		local done = if crack and crack < 0.62 then math.max(0, stage - 1) else stage
		local text = if locked then `HATCH TO OPEN {locked.say}` else countdown(done)
		local wide = TextService:GetTextSize(text, textSize, Theme.Title, Vector2.new(4096, 100)).X
		local room = if locked then 0 else 30 * cell -- three 7-block pips, 2 between, 5 before the words
		local x = -(wide + room) / 2
		for i, pip in pips do
			local on = i <= done
			pip.on.Visible, pip.off.Visible = not locked and on, not locked and not on
			local spot = UDim2.new(0.5, x + (3.5 + (i - 1) * 9) * cell, 0.5, 0)
			pip.on.Position, pip.off.Position = spot, spot
		end
		label.Text = text
		label.TextSize = textSize
		label.TextColor3 = if locked then Color3.fromHex("#FFD24D") else Color3.fromHex("#FFE9B8")
		label.Size = UDim2.fromOffset(wide + 2, textSize + 4)
		label.Position = UDim2.new(0.5, x + room, 0.5, 1)
	end

	local function refresh()
		local time = hatch or -1
		for key, lock in locks do
			local open = stage == nil or time >= CLOSED[key].on + SHADE
			if open ~= lock.open then
				lock.open = open
				lock.part.lock(not open)
			end
			lock.frame.Visible = stage ~= nil and time < CLOSED[key].on + 0.7
		end
		multi.friends(stage ~= nil and time < FRIEND_ON + SHADE)
		home.begin(stage == 3 and time < 2 and not (crack and crack < 0.62))
		sign.Visible = stage ~= nil and time < 1
		write()
	end

	-- Everything that moves: opening padlocks, the shake of a locked button, the sign turning over.
	local function pose()
		local time = hatch or -1
		local nudge = nudged
		local shake = 0
		if nudge and not Screen.reduceMotion then
			local age = clock - nudge.at
			shake = if age < 0.35 then math.round(math.sin(age * 55) * 4 * (1 - age / 0.35)) else 0
		end
		for key, lock in locks do
			local closed = CLOSED[key]
			local x = if nudge and nudge.key == key then shake else 0
			local opened = math.clamp((time - closed.on) / SHADE, 0, 1)
			local fall = math.clamp((time - closed.on - 0.2) / 0.5, 0, 1) ^ 2
			lock.shackle.Position = UDim2.fromScale(0, -math.floor(opened * 3) / 12)
			lock.frame.Position = lock.spot + UDim2.fromOffset(x, fall * 34)
			for _, piece in lock.pieces do
				piece.BackgroundTransparency = fall
			end
			local pop = math.clamp((time - closed.on - SHADE) / 0.34, 0, 1)
			if lock.scale then
				lock.scale.Scale = if pop > 0 and pop < 1 then 1 + math.sin(pop * math.pi) * 0.07 else 1
			end
			lock.light.Visible = pop > 0 and pop < 1
			lock.light.BackgroundTransparency = 0.65 + 0.35 * pop
			local rest = lock.part.art:GetAttribute("Rest") :: UDim2
			lock.part.art.Position = rest + UDim2.fromOffset(x, 0)
		end
		local pop = math.clamp((time - FRIEND_ON - SHADE) / 0.34, 0, 1)
		multiScale.Scale = if pop > 0 and pop < 1 then 1 + math.sin(pop * math.pi) * 0.07 else 1
		multiGlow.Visible = pop > 0 and pop < 1
		multiGlow.BackgroundTransparency = 0.65 + 0.35 * pop

		local turn = if nudge and not Screen.reduceMotion
			then math.min(1, math.abs((clock - nudge.at) / 0.09 - 1))
			else 1
		face.Size = UDim2.fromScale(1, math.max(0.04, turn))
		local bump = if crack then math.sin(math.clamp((crack - 0.62) / 0.33, 0, 1) * math.pi) * 0.45 else 0
		for i, pip in pips do
			local size = 7 * cell * (if i == stage then 1 + bump else 1)
			pip.on.Size = UDim2.fromOffset(size, size)
			pip.off.Size = UDim2.fromOffset(7 * cell, 7 * cell)
		end
	end

	return {
		-- games: 0 to 3 finished, or nil once the egg is open.
		stage = function(games: number?)
			if games ~= stage then
				stage = games
				refresh()
				pose()
			end
		end,
		ready = function(): boolean
			return stage == 3
		end,
		-- True when the button is locked; it shakes and the sign says why.
		blocked = function(key: string): boolean
			if not stage or not CLOSED[key] then
				return false
			end
			nudged = { key = key, say = CLOSED[key].say, at = clock }
			Sounds.play("ui_disabled")
			write()
			return true
		end,
		-- The sign says what the egg still locks, for buttons outside the lobby's own.
		nudge = function(say: string)
			if stage then
				nudged = { key = "", say = say, at = clock }
				Sounds.play("ui_disabled")
				write()
			end
		end,
		-- Seconds into the crack or the hatch; nil when neither plays.
		scene = function(cracking: number?, hatching: number?)
			local before = hatch or -1
			crack, hatch = cracking, hatching
			if hatching then
				for _, lock in CLOSED do
					if before < lock.on and hatching >= lock.on then
						Sounds.play("lock_open")
					end
				end
			end
			refresh()
			pose()
		end,
		finished = LAST_ON + 0.7,
		update = function(dt: number)
			clock += dt
			local nudge = nudged
			if not nudge then
				return
			end
			if clock - nudge.at > 1.9 then
				nudged = nil
				write()
			end
			pose()
		end,
		-- Seats the sign on the dock and sizes the padlocks. Returns the sign's resting place and its height.
		layout = function(centerX: number, dockTop: number, scale: number, usable: number): (UDim2, number)
			local large = Screen.cell() ~= 2 and scale >= 1.3
			cell, textSize = if large then 3 else 2, if large then 16 else 12
			local longest, counted = 0, 0
			local function measure()
				longest = 0
				for _, closed in CLOSED do
					longest = math.max(
						longest,
						TextService:GetTextSize(
							`HATCH TO OPEN {closed.say}`,
							textSize,
							Theme.Title,
							Vector2.new(4096, 100)
						).X
					)
				end
				counted =
					TextService:GetTextSize(countdown(0), textSize, Theme.Title, Vector2.new(4096, 100)).X
			end
			measure()
			while textSize > 9 and math.max(longest, counted + 30 * cell) + 18 * cell > usable do
				textSize -= 1
				measure()
			end
			local width = math.max(longest, counted + 30 * cell) + 18 * cell
			local height = if large then 48 else 28
			sign.Size = UDim2.fromOffset(math.min(usable, math.ceil(width / cell) * cell), height)
			for _, lock in locks do
				local spot, size = lock.part.spot()
				lock.spot = spot
				lock.frame.Size = UDim2.fromOffset(11 * size, 12 * size)
			end
			write()
			pose()
			return UDim2.new(0.5, centerX, 1, dockTop - 1), height
		end,
		sign = sign,
	}
end

return Locks

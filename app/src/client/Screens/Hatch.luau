--!strict
-- The Cracked Egg's two lobby scenes. After a finished game it drops onto the lobby sign and cracks further; once
-- three are done the player opens it: the lobby slides away, the shell breaks and the capybara jumps out.
-- Both pose the real pet through Mascot.perform, so it is already in its place when a scene ends.

local Shared = game:GetService("ReplicatedStorage").Shared
local Theme = require(Shared.Theme)
local CrackedEgg = require(script.Parent.Parent.Mascots.CrackedEgg)
local Screen = require(script.Parent.Parent.Screen)
local Sounds = require(script.Parent.Parent.Sounds)

local Hatch = {}

type Context = {
	layer: Frame, -- the full-screen layer behind the lobby
	stage: Frame, -- holds the pet
	mascot: any,
	home: any,
	swap: () -> (), -- the egg becomes the capybara
	done: () -> (),
}

local FOOT = 32 -- the pets' feet under their centre, with the outline
local MIDDLE = 26 -- the shell's middle above the feet
local CRACK_END = 2.3
local FORWARD, BURST, FLIP, BACK, HOME = 0.55, 1.65, 3.1, 4.45, 5.05
local CREAM = Color3.fromHex("#FFF3C8")
local OUTLINE = Color3.fromHex("#0B0B12")
local CHIPS = { Color3.fromHex("#F6E6C8"), Color3.fromHex("#E0C298"), Color3.fromHex("#FFFAF0") }

local function part(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end
local function ease(u: number): number
	return 1 - (1 - math.clamp(u, 0, 1)) ^ 3
end

-- Bits of shell thrown up from one point.
local function crumbs(parent: Instance, count: number, seed: number): (number, number, number, number) -> ()
	local bits: { Frame } = {}
	for i = 0, count - 1 do
		local bit = Screen.frame(parent, {
			Name = "Crumb",
			BackgroundTransparency = 0,
			BackgroundColor3 = OUTLINE,
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 6,
			Visible = false,
		})
		Screen.frame(bit, {
			BackgroundTransparency = 0,
			BackgroundColor3 = CHIPS[i % 3 + 1],
			Position = UDim2.fromOffset(1, 1),
			Size = UDim2.new(1, -2, 1, -2),
		})
		bits[i + 1] = bit
	end
	return function(t, x, y, unit)
		for n, bit in bits do
			local i = n - 1
			bit.Visible = t >= 0 and t <= 1.1
			if bit.Visible then
				local angle = i * 2.4 + seed
				local speed = 60 + (i * 37 + seed * 13) % 50
				local size = math.max(3, math.round((if i % 3 == 0 then 4.5 else 3) * unit)) + 2
				bit.Size = UDim2.fromOffset(size, size)
				bit.Position = UDim2.new(
					0.5,
					x + math.cos(angle) * (8 + speed * t) * unit,
					0,
					y + (math.sin(angle) * 14 - 70 * t + 260 * t * t) * unit
				)
			end
		end
	end
end

local function pose(puppet: any, x: number, foot: number, unit: number)
	puppet.display.Scale = unit / puppet.stage.Scale
	puppet.root.Position = UDim2.new(0.5, x, 0, foot - FOOT * unit)
end

-- Runs `step(seconds)` on the pet every frame until it returns true. Returns a function that ends the scene now.
local function run(
	context: Context,
	props: { Instance },
	step: (number, any) -> boolean,
	last: () -> ()
): () -> ()
	local started: number? = nil
	local over = false
	local function finish()
		if over then
			return
		end
		over = true
		context.mascot.perform(nil)
		last()
		for _, prop in props do
			prop:Destroy()
		end
		context.home.slide(0)
		context.home.scene(nil, nil)
		context.done()
	end
	context.mascot.perform(function(time)
		local began = started or time
		started = began
		if step(time - began, context.mascot.puppet()) then
			finish()
		end
	end)
	return finish
end

-- The crack after a game. `from` is how cracked the egg was, `stage` how cracked it is now.
function Hatch.crack(context: Context, from: number, stage: number): () -> ()
	local home = context.home
	local burst = crumbs(context.stage, if stage == 3 then 9 else 5, stage)
	local pieces = crumbs(context.stage, 6, 4)
	local props: { Instance } = {}
	for _, child in context.stage:GetChildren() do
		if child.Name == "Crumb" then
			table.insert(props, child)
		end
	end
	local held: any = nil
	local bumped = false
	return run(context, props, function(t, puppet)
		if t >= CRACK_END then
			return true
		end
		local live = CrackedEgg.live(puppet.model)
		if not live then
			return true
		end
		live.held, held = true, live
		home.slide(1 - ease(t / 0.5))
		home.scene(t, nil)
		if t >= 0.6 and not bumped then
			bumped = true
			Sounds.play("egg_crack")
		end
		local unit = puppet.rest * puppet.stage.Scale
		local rest = puppet.root.Position
		local restFoot = rest.Y.Offset + FOOT * unit
		local signTop = home.signTop() - context.layer.AbsolutePosition.Y
		local rise = ease(part(t, 0.72, 1.5))
		local foot = if t < 0.6
			then -60 + (signTop + 60) * part(t, 0, 0.6) ^ 2
			else signTop + (restFoot - signTop) * rise - math.sin(part(t, 0.72, 1.5) * math.pi) * 10
		local hit = math.sin(part(t, 0.6, 0.74) * math.pi)
		local shake = if t > 0.74 and t < 1.5 then math.sin(t * 40) * 6 * (1 - part(t, 0.74, 1.5)) else 0
		pose(puppet, rest.X.Offset, foot, unit)
		puppet.body.Rotation *= rise
		live.lean(shake, 1 + hit * 0.12, 1 - hit * 0.16)
		local look = CrackedEgg.still(stage)
		look.from = from
		look.grow = part(t, 0.62, 0.98)
		look.hole = from >= 2 or (stage >= 2 and t > 1.05)
		look.eyes = from >= 2 or t > 1.75
		look.glow = if t > 0.98 then look.glow else 0
		live.set(look)
		burst(t - 0.62, rest.X.Offset, signTop - MIDDLE * unit, unit)
		if stage >= 2 and from < 2 then
			pieces(t - 1.05, rest.X.Offset, foot - MIDDLE * unit, unit)
		end
		return false
	end, function()
		if held then
			held.held = false
		end
	end)
end

function Hatch.open(context: Context): () -> ()
	local home, layer, stage = context.home, context.layer, context.stage
	local calm = Screen.reduceMotion
	local props: { Instance } = {}
	local function prop<T>(item: T & Instance): T
		table.insert(props, item)
		return item
	end
	local dim = prop(Screen.frame(layer, {
		Name = "HatchShade",
		BackgroundColor3 = Color3.fromHex("#080C16"),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 0,
	}))
	local board = prop(Screen.panel(layer, {
		Name = "HatchBoard",
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Theme.Slate,
		ZIndex = 0,
		Skin = "board",
		SkinOptions = { theme = "forest", small = true, seed = 5 },
	}, Theme.GoldEdge))
	local face = Screen.frame(board, {
		Name = "Face",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ClipsDescendants = true,
	})
	local function words(text: string, props_: { [string]: any }): TextLabel
		local label = Screen.label(face, text, props_)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.TextScaled = false
		return label
	end
	local before = words("CRACKED EGG", { Font = Theme.Title, TextColor3 = Color3.fromHex("#FFE9B8") })
	local small = words("YOU HATCHED", { TextColor3 = Color3.fromHex("#D7DEEA") })
	local big = words("CAPYBARA", { Font = Theme.Title, TextColor3 = Color3.fromHex("#FFD24D") })

	-- The broken shell: its inside wall behind the pet, the rest in front.
	local function holder(name: string, z: number): (Frame, UIScale)
		local frame = prop(Screen.frame(stage, {
			Name = name,
			Size = UDim2.fromOffset(1, 1),
			ZIndex = z,
			Visible = false,
		}))
		local scale = Instance.new("UIScale")
		scale.Parent = frame
		return frame, scale
	end
	local behind, behindScale = holder("ShellBehind", 0)
	local front, frontScale = holder("ShellFront", 4)
	CrackedEgg.piece(behind, "Wall")
	local cups = { CrackedEgg.piece(front, "CupLeft"), CrackedEgg.piece(front, "CupRight") }
	local lid = CrackedEgg.piece(front, "Lid")
	local rest = lid.Position
	local rays: { Frame } = {}
	for i = 1, 7 do
		rays[i] = prop(Screen.frame(stage, {
			Name = "Ray",
			BackgroundTransparency = 0,
			BackgroundColor3 = CREAM,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = 180 + (i - 1) * 30,
			ZIndex = 5,
			Visible = false,
		}))
	end
	local chips = crumbs(stage, 11, 1)
	for _, child in stage:GetChildren() do
		if child.Name == "Crumb" then
			table.insert(props, child)
		end
	end

	local swapped = false
	local inflate: UIScale? = nil
	local fruit: Frame? = nil
	local landed = false
	local function burstOpen()
		if not swapped then
			swapped = true
			context.swap()
			Sounds.play("egg_crack")
			Sounds.play("egg_hatch")
		end
	end

	local function step(t: number, puppet: any): boolean
		local size = layer.AbsoluteSize
		local compact = size.Y < 480 or size.X < 480
		local unitUp = if compact then 1.9 else math.clamp(size.Y * 0.00445, 2.6, 4.4)
		local width, height = if compact then 216 else 396, if compact then 76 else 120
		local titleSize = if compact then 16 else 27
		local top = math.round(size.Y * (if compact then 0.667 else 0.636))
		local jumpHeight = if compact then 0.6 else 1
		if calm then
			-- Reduce Motion: the same moment in still pictures.
			local out = t >= 0.8
			if out then
				burstOpen()
				puppet = context.mascot.puppet()
			end
			dim.BackgroundTransparency = 0.58
			t = if out then 3.4 else FORWARD
		end
		local k = if t < 3 then ease(part(t, 0, FORWARD)) else 1 - ease(part(t, BACK, HOME))
		home.slide(k)
		dim.BackgroundTransparency = 1 - 0.42 * k

		local y = math.round(top + (1 - k) * (size.Y - top + 30))
		board.Position = UDim2.new(0.5, 0, 0, y)
		board.Size = UDim2.fromOffset(width, height)
		face.Size = UDim2.fromScale(1, math.clamp(math.abs((t - FLIP) / 0.1), 0.04, 1))
		local out = t > FLIP
		before.Visible, small.Visible, big.Visible = not out, out, out
		before.TextSize = math.round(titleSize * 0.8)
		small.TextSize, big.TextSize = math.round(titleSize * 0.64), titleSize
		before.Size = UDim2.fromOffset(width, titleSize + 6)
		small.Size, big.Size = before.Size, before.Size
		before.Position = UDim2.fromScale(0.5, 0.5)
		small.Position = UDim2.new(0.5, 0, 0.5, -math.round(titleSize * 0.78))
		big.Position = UDim2.new(0.5, 0, 0.5, math.round(titleSize * 0.4))

		if t >= BURST and not swapped then
			burstOpen()
			puppet = context.mascot.puppet()
		end
		local balloons = puppet.balloons
		if balloons and not inflate then
			local scale = Instance.new("UIScale")
			scale.Parent = balloons
			inflate = scale
		end
		if inflate then
			-- The balloons let go of their air for the scene and fill again on the way home.
			local air = if t < 3 then 1 - part(t, 0, 0.3) else ease(part(t, BACK + 0.2, HOME))
			inflate.Scale = math.max(0.01, air)
			if balloons then
				balloons.Visible = air > 0.02
			end
		end

		local home_ = puppet.root.Position
		local unitHome = puppet.rest * puppet.stage.Scale
		local unit = unitHome + (unitUp - unitHome) * k
		local homeFoot = home_.Y.Offset + FOOT * unitHome
		local foot = homeFoot + (top + Screen.cell() - homeFoot) * k
		local x = home_.X.Offset * (1 - k)
		pose(puppet, x, foot, unit)
		puppet.body.Rotation *= 1 - k

		local live = CrackedEgg.live(puppet.model)
		if live then
			local shaking, squeeze = part(t, FORWARD, BURST - 0.15), part(t, BURST - 0.15, BURST)
			if calm then
				shaking, squeeze = 0, 0
			end
			live.held = true
			live.lean(
				math.sin(t * 44) * shaking * (1.5 + shaking * 5) * (1 - squeeze),
				1 + squeeze * 0.12,
				1 - squeeze * 0.16
			)
			local look = CrackedEgg.still(3)
			look.lid = if t > BURST - 0.25 then 2 else 0
			look.look = if calm then 0 elseif math.sin(t * 9) > 0 then 1 else -1
			look.glow = 0.4 + 0.6 * shaking
			live.set(look)
			return false
		end
		if calm then
			return false
		end

		-- Out it jumps, the cup breaks in two under it, and its tangerine comes down last.
		local since = t - BURST
		local jump, fly = part(since, 0, 0.85), part(since, 0.1, 1.35)
		local up = 74 * jumpHeight * 4 * jump * (1 - jump)
		local land, tap = part(since, 0.85, 1.1), part(since, 1.35, 1.55)
		puppet.body.Position = UDim2.fromOffset(0, -up)
		puppet.squash.Scale = 1 - 0.07 * math.sin(land * math.pi) - 0.04 * math.sin(tap * math.pi)
		-- The squash pulls towards the pet's middle: keep its feet down.
		puppet.body.Position += UDim2.fromOffset(0, FOOT * (1 - puppet.squash.Scale))
		if land > 0 and not landed then
			landed = true
			Sounds.play("egg_voice")
		end
		if not fruit then
			local found = puppet.model:FindFirstChild("Tangerine")
			if found and found:IsA("Frame") then
				fruit = found
			end
		end
		if fruit then
			local above = math.max(0, 120 * jumpHeight * 4 * fly * (1 - fly) - up)
			fruit.Position = UDim2.fromOffset(-5, -12 - above)
		end
		local showing = since < 1.15
		behind.Visible, front.Visible = showing and since < 0.35, showing
		if showing then
			behindScale.Scale, frontScale.Scale = unit, unit
			behind.Position = UDim2.new(0.5, x, 0, foot - FOOT * unit)
			front.Position = behind.Position
			local drop = (size.Y - foot) / unit
			local apart = part(since, 0.35, 1.05)
			for i, cup in cups do
				local side = if i == 1 then -1 else 1
				cup.Position = rest
					+ UDim2.fromOffset(side * apart * 88, -40 * apart + apart * apart * (drop + 110))
				cup.Rotation = side * math.deg(apart * 1.5)
			end
			local away = part(since, 0, 1.1)
			lid.Position = rest + UDim2.fromOffset(away * 120, -190 * away + (drop + 320) * away * away)
			lid.Rotation = math.deg(away * 3.2)
		end
		local shine = part(since, 0, 0.26)
		for i, ray in rays do
			ray.Visible = shine < 1
			local angle = math.pi * (1 + (i - 1) / 6)
			local reach, long = (34 + shine * 40) * unit, (1 - shine) * 12 * unit
			ray.Size = UDim2.fromOffset(long, 3 * unit)
			ray.Position = UDim2.new(
				0.5,
				x + math.cos(angle) * (reach + long / 2),
				0,
				foot - MIDDLE * unit + math.sin(angle) * (reach + long / 2)
			)
		end
		chips(since, x, foot - MIDDLE * unit, unit)
		return false
	end

	return run(context, props, function(t, puppet)
		step(t, puppet)
		home.scene(nil, if calm then (if t < 0.8 then 0 else 1) else t)
		return t >= (if calm then 2.8 else home.sceneEnd)
	end, function()
		burstOpen()
		if inflate then
			local bundle = inflate.Parent
			inflate:Destroy()
			if bundle and bundle:IsA("GuiObject") then
				bundle.Visible = true
			end
		end
		if fruit then
			fruit.Position = UDim2.fromOffset(-5, -12)
		end
		local puppet = context.mascot.puppet()
		puppet.squash.Scale = 1
	end)
end

return Hatch

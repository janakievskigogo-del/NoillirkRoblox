--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Art = require(script.Parent.World.Art)
local BalloonArt = require(script.Parent.BalloonArt)
local Screen = require(script.Parent.Screen)

-- What the balloons take from the frames a pet may use (MascotSpectacle): the same for every set, so a pet keeps all its
-- effects whichever balloons it wears.
local COST = 61
local FRAMES = 12 -- pictures a second
local SCARE_SECONDS = 0.7
local WORD_SECONDS = 3.2
local FLIP_SECONDS = 0.28
local GAP = 38
local STILL = 2 -- the moment shown under Reduce Motion: eyes open, nobody hiding
local W, H, FAINT = BalloonArt.W, BalloonArt.H, BalloonArt.FAINT

type Layer = { color: ColorSequence, clear: NumberSequence }
type Row = { Layer }
type Picture = { rows: { Row }, tie: number, low: number, params: { number } }

local HIDDEN = NumberSequence.new(1)
local NOTHING: Row = {}
-- A gradient holds 20 keys: a row busier than this many changes takes another strip on top.
local MOST_KEYS = 18
local rowCache: { [string]: Row } = {}
local rowsKept = 0
local function row(g: buffer, y: number): Row
	local key = buffer.readstring(g, y * W * 2, W * 2)
	local known = rowCache[key]
	if known then
		return known
	end
	local layers: Row = {}
	local colors: { ColorSequenceKeypoint }, clears: { NumberSequenceKeypoint } = {}, {}
	local color, clear = 0, 1
	local function close(at: number)
		if color ~= 0 then
			local last = BalloonArt.palette[color]
			table.insert(colors, ColorSequenceKeypoint.new(1, last))
			if at < W and clear < 1 then
				table.insert(clears, NumberSequenceKeypoint.new(at / W - 0.001, clear))
				table.insert(clears, NumberSequenceKeypoint.new(at / W, 1))
				clear = 1
			end
			table.insert(clears, NumberSequenceKeypoint.new(1, clear))
			table.insert(layers, { color = ColorSequence.new(colors), clear = NumberSequence.new(clears) })
		end
		colors, clears, color, clear = {}, { NumberSequenceKeypoint.new(0, 1) }, 0, 1
	end
	close(0)
	for x = 0, W - 1 do
		local cell = buffer.readu16(g, (y * W + x) * 2)
		local faint = cell >= FAINT
		local tint = if faint then cell - FAINT else cell
		local see = if cell == 0 then 1 elseif faint then 0.58 else 0
		if color ~= 0 and tint ~= 0 and (tint ~= color or see ~= clear) then
			if #colors + 3 > MOST_KEYS or #clears + 5 > MOST_KEYS then
				close(x)
			end
		end
		if tint ~= 0 and tint ~= color then
			if color == 0 then
				table.insert(colors, ColorSequenceKeypoint.new(0, BalloonArt.palette[tint]))
			else
				table.insert(colors, ColorSequenceKeypoint.new(x / W - 0.001, BalloonArt.palette[color]))
				table.insert(colors, ColorSequenceKeypoint.new(x / W, BalloonArt.palette[tint]))
			end
			color = tint
		end
		if see ~= clear then
			if x == 0 then
				clears = { NumberSequenceKeypoint.new(0, see) }
			else
				table.insert(clears, NumberSequenceKeypoint.new(x / W - 0.001, clear))
				table.insert(clears, NumberSequenceKeypoint.new(x / W, see))
			end
			clear = see
		end
	end
	close(W)
	if rowsKept > 6000 then
		table.clear(rowCache)
		rowsKept = 0
	end
	rowsKept += 1
	rowCache[key] = if #layers > 0 then layers else NOTHING
	return rowCache[key]
end

local grid = buffer.create(W * H * 2)
local pictures: { [string]: Picture } = {}
local picturesKept = 0
local function finish(params: { number }, info: BalloonArt.Info): Picture
	local rows = table.create(H)
	local low = 0
	local tie = info.tie or 16
	for y = 0, H - 1 do
		rows[y + 1] = row(grid, y)
		if buffer.readu16(grid, (y * W + tie) * 2) ~= 0 then
			low = y
		end
	end
	return { rows = rows, tie = tie, low = info.low or low, params = params }
end
local function picture(id: string, set: BalloonArt.Set, i: number, params: { number }): Picture
	local key = if set.keep then `{id}{i}:{table.concat(params, ",")}` else ""
	local known = if set.keep then pictures[key] else nil
	if known then
		return known
	end
	buffer.fill(grid, 0, 0)
	local info: BalloonArt.Info = {}
	set.paint(grid, i, params, info)
	local drawn = finish(params, info)
	if set.keep then
		if picturesKept > 900 then
			table.clear(pictures)
			picturesKept = 0
		end
		picturesKept += 1
		pictures[key] = drawn
	end
	return drawn
end

-- One balloon on screen: a fixed strip per row of pixels. A strip never moves or resizes, only its colours change, so
-- a gradient the engine draws a frame late never shows in the wrong place.
type Strip = { frame: Frame, gradient: UIGradient }
type Canvas = { frame: Frame, strips: { { Strip } }, shown: { Row } }
local function canvas(parent: Instance, name: string, zIndex: number): Canvas
	local frame =
		Screen.frame(parent, { Name = name, Size = UDim2.fromOffset(1, 1), Visible = false, ZIndex = zIndex })
	return { frame = frame, strips = {}, shown = {} }
end
local function show(target: Canvas, rows: { Row })
	for y = 1, H do
		local want, have = rows[y], target.shown[y] or NOTHING
		if want ~= have then
			target.shown[y] = want
			local strips = target.strips[y] or {}
			target.strips[y] = strips
			for n = 1, math.max(#want, #have) do
				local layer, strip = want[n], strips[n]
				if layer then
					if not strip then
						local frame = Art.box(
							target.frame,
							-BalloonArt.CX * 2,
							(y - 1 - BalloonArt.CY) * 2,
							W * 2,
							2,
							Color3.new(1, 1, 1)
						)
						frame.Name = "Strip"
						frame.ZIndex = n
						local gradient = Instance.new("UIGradient")
						gradient.Color, gradient.Transparency = layer.color, layer.clear
						gradient.Parent = frame
						strips[n] = { frame = frame, gradient = gradient }
					else
						if strip.gradient.Color ~= layer.color then
							strip.gradient.Color = layer.color
						end
						if strip.gradient.Transparency ~= layer.clear then
							strip.gradient.Transparency = layer.clear
						end
					end
				elseif strip then
					strip.gradient.Transparency = HIDDEN
				end
			end
		end
	end
end

export type Bundle = {
	root: Frame,
	cost: number,
	skin: (id: string) -> (),
	update: (
		time: number,
		count: number,
		climb: number,
		hideAll: boolean,
		hidden: number,
		lag: number?
	) -> (),
	position: (index: number) -> UDim2,
	pop: (index: number, count: number) -> (),
	cheer: () -> (),
	clock: (share: number?) -> (),
	-- How far this set stands above the others.
	tall: () -> number,
	destroy: () -> (),
}

local function build(bundle: Frame, id: string, set: BalloonArt.Set)
	local STRING = 3
	local POP_SECONDS = BalloonArt.popSeconds(id)
	local holder = Screen.frame(bundle, { Name = id, Size = UDim2.fromOffset(1, 1) })
	type Balloon =
		{ canvas: Canvas, line: { Frame }, side: number, tick: number, x: number, picture: Picture? }
	local balloons: { Balloon } = {}
	local function balloon(i: number): Balloon
		local known = balloons[i]
		if known then
			return known
		end
		local line = {}
		for n = 1, STRING do
			local piece = Art.box(holder, 0, 0, 1, 1, set.line)
			piece.AnchorPoint = Vector2.new(0.5, 0.5)
			piece.Visible = false
			piece.Name = "String"
			line[n] = piece
		end
		local made: Balloon = {
			canvas = canvas(holder, "Balloon", if i == 2 then 3 else 2),
			line = line,
			side = 0,
			tick = -1,
			x = 0,
			picture = nil,
		}
		balloons[i] = made
		return made
	end
	local loose = canvas(holder, "Popped", 4)
	local looseScale: UIScale = Instance.new("UIScale")
	looseScale.Parent = loose.frame
	local dots: { Frame } = {}
	local now, rush = 0, 0
	local poppedAt, poppedIndex, poppedX, poppedY, poppedTick = -math.huge, 1, 0, 0, -1
	local poppedParams: { number } = {}
	local share: number? = nil
	local word, wordBefore, wordAt = "SKY", "SKY", -math.huge
	local mood, moodAt = "idle" :: "idle" | "good" | "lost", -math.huge
	local shownCount = 3
	local slots = 3 -- how many places the balloons keep: a gap closes only once the pop in it has been seen
	local function say(text: string)
		if text ~= word then
			wordBefore, word, wordAt = word, text, now
		end
	end

	local function drawPop()
		local a = (now - poppedAt) / POP_SECONDS
		if a < 0 or a >= 1 then
			if loose.frame.Visible then
				loose.frame.Visible = false
				for _, spot in dots do
					spot.Visible = false
				end
			end
			return
		end
		local used = 0
		local place: BalloonArt.Loose = { x = 0, y = 0, turn = 0, scale = 1 }
		buffer.fill(grid, 0, 0)
		set.pop(grid, (poppedIndex - 1) % 3 + 1, a, poppedParams, place, function(x, y, size, color)
			used += 1
			local spot = dots[used]
			if not spot then
				spot = Art.box(holder, 0, 0, 2, 2, color)
				spot.ZIndex = if set.behind then 1 else 4
				spot.Name = "PopPixel"
				dots[used] = spot
			end
			spot.Visible = true
			spot.BackgroundColor3 = color
			spot.Size = UDim2.fromOffset(size, size)
			spot.Position = UDim2.fromOffset(
				poppedX + math.floor(x / 2 + 0.5) * 2 - size / 2,
				poppedY + math.floor(y / 2 + 0.5) * 2 - size / 2
			)
		end)
		for n = used + 1, #dots do
			dots[n].Visible = false
		end
		local tick = math.floor(a * POP_SECONDS * FRAMES * 2)
		if tick ~= poppedTick then
			poppedTick = tick
			show(loose, finish(poppedParams, {}).rows)
		end
		loose.frame.Visible = true
		loose.frame.Position = UDim2.fromOffset(poppedX + place.x, poppedY + place.y)
		loose.frame.Rotation = place.turn
		looseScale.Scale = math.max(0.01, place.scale)
	end

	return {
		position = function(index: number): UDim2
			return balloon(index).canvas.frame.Position
		end,
		pop = function(index: number, count: number)
			local last = balloon(index)
			local place = last.canvas.frame.Position
			poppedAt, poppedIndex, poppedTick = now, index, -1
			poppedX, poppedY = place.X.Offset, place.Y.Offset
			mood, moodAt = "lost", now
			word, wordBefore = BalloonArt.word(count, "lost"), BalloonArt.word(count, "lost")
			poppedParams = set.frame((index - 1) % 3 + 1, now, {
				climb = 0,
				rush = rush,
				x = poppedX,
				y = poppedY,
				scared = false,
				word = word,
				flip = 1,
				fuse = share,
			})
		end,
		cheer = function()
			mood, moodAt = "good", now
		end,
		clock = function(value: number?)
			share = value
		end,
		update = function(
			time: number,
			count: number,
			climb: number,
			hideAll: boolean,
			hidden: number,
			lag: number,
			ax: number,
			ay: number
		)
			local dt = math.clamp(time - now, 0, 0.1)
			if time < now then
				-- The clock started over: nothing from before belongs on it.
				poppedAt, moodAt, wordAt = -math.huge, -math.huge, -math.huge
			end
			now = time
			rush += climb * dt
			if count > 0 then
				shownCount = count
			end
			if count >= slots or now - poppedAt > POP_SECONDS * 0.85 then
				slots = count
			end
			if mood ~= "idle" and now - moodAt > WORD_SECONDS then
				mood = "idle"
			end
			if mood ~= "lost" then
				say(BalloonArt.word(shownCount, mood))
			end
			local scared = now - poppedAt < SCARE_SECONDS
			for i = 1, math.max(count, #balloons) do
				local item = balloon(i)
				local visible = i <= count and not hideAll and i ~= hidden
				local wasVisible = item.canvas.frame.Visible
				item.canvas.frame.Visible = visible
				for _, piece in item.line do
					piece.Visible = visible
				end
				if not visible then
					continue
				end
				local home = i - (slots + 1) / 2
				if not wasVisible or dt == 0 then
					item.side = home
				else
					item.side += (home - item.side) * (1 - math.exp(-dt * 7))
				end
				local side = item.side
				-- Lift tilt: on a fast climb the cluster fans out and leans with the rush.
				local x = side * ((set.gap or GAP) + climb * 8) + math.sin(time * 1.4 + i) * 4
				local y = -69 - (if i == 2 then 15 else 0) - math.sin(time * 1.9 + i) * 5 - climb * 13 - lag
				local turn = if set.upright
					then 0
					else math.sin(time * 1.8 + i) * 4 * (1 - climb * 0.5) + side * climb * 8
				-- Whole units: an offset drops fractions, and the string has to meet the balloon.
				x, y = math.round(x), math.round(y)
				item.canvas.frame.Position = UDim2.fromOffset(x, y)
				item.canvas.frame.Rotation = turn
				-- The three take turns, so no frame draws them all.
				local tick = math.floor(time * FRAMES + i / 3)
				if tick ~= item.tick or not wasVisible or (dt == 0 and (set.keep or x ~= item.x)) then
					item.tick, item.x = tick, x
					local kind = (i - 1) % 3 + 1
					local spelled, flip = word, 1
					local turning = (now - wordAt - (i - 1) * 0.09) / FLIP_SECONDS
					if dt > 0 and turning < 1 then
						flip = math.abs(math.cos(math.max(0, turning) * math.pi))
						if turning < 0.5 then
							spelled = wordBefore
						end
					end
					local params = set.frame(kind, if time == 0 then STILL else tick / FRAMES, {
						climb = climb,
						rush = rush,
						x = x,
						y = y,
						scared = scared,
						word = spelled,
						flip = flip,
						fuse = share,
					})
					local fresh = picture(id, set, kind, params)
					item.picture = fresh
					show(item.canvas, fresh.rows)
				end
				local shown = item.picture :: Picture
				-- The string runs from the pet to the balloon's foot and hangs a little while nothing pulls.
				local angle = math.rad(turn)
				local footX = (shown.tie + 0.5 - BalloonArt.CX) * 2
				local footY = (shown.low + 1 - BalloonArt.CY) * 2 - 1
				local ex = x + math.cos(angle) * footX - math.sin(angle) * footY
				local ey = y + math.sin(angle) * footX + math.cos(angle) * footY
				local slack = 1 - climb
				local bx = (ax + ex) / 2 + math.sin(time * 2.1 + i) * 2.2 * slack
				local by = (ay + ey) / 2 + 3 * slack
				local px, py = ax, ay
				for n, piece in item.line do
					local u = n / STRING
					local qx = (1 - u) * (1 - u) * ax + 2 * u * (1 - u) * bx + u * u * ex
					local qy = (1 - u) * (1 - u) * ay + 2 * u * (1 - u) * by + u * u * ey
					local dx, dy = qx - px, qy - py
					-- The holder is one unit big, so scale places the pieces between whole units and they line up.
					piece.Position = UDim2.fromScale((px + qx) / 2, (py + qy) / 2)
					piece.Size = UDim2.fromScale(1, math.sqrt(dx * dx + dy * dy) + 0.6)
					piece.Rotation = -math.deg(math.atan2(dx, dy))
					px, py = qx, qy
				end
			end
			drawPop()
		end,
	}
end

return function(root: Frame): Bundle
	local bundle = Screen.frame(root, { Name = "BalloonBundle", Size = UDim2.fromOffset(1, 1) })
	local anchor: Frame? = nil
	local anchorCheck = -1
	-- Where the strings end on the pet. A sprite can mark it with a "BalloonAnchor" frame (the Pond Frog does).
	local function tied(time: number): (number, number)
		if anchor and not anchor:IsDescendantOf(root) then
			anchor = nil
		end
		if not anchor and time - anchorCheck > 0.5 then
			anchorCheck = time
			local found = root:FindFirstChild("BalloonAnchor", true)
			anchor = if found and found:IsA("Frame") then found else nil
		end
		if not anchor then
			return 0, 0
		end
		local scale = math.max(bundle.AbsoluteSize.X, 0.001)
		local point = anchor.AbsolutePosition + anchor.AbsoluteSize / 2 - bundle.AbsolutePosition
		return point.X / scale, point.Y / scale
	end
	local wearing: any = nil
	local set: BalloonArt.Set
	local share: number? = nil
	local worn = ""
	local function skin(id: string)
		-- Balloons that are no longer sold: another server may still name them.
		if not BalloonArt.sets[id] then
			id = Config.Skins[1].id
		end
		if worn == id then
			return
		end
		for _, child in bundle:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		worn, set = id, BalloonArt.sets[id]
		wearing = build(bundle, id, set)
		wearing.clock(share)
	end
	skin(Config.Skins[1].id)
	return {
		root = bundle,
		cost = COST,
		skin = skin,
		update = function(time, count, climb, hideAll, hidden, lag)
			local ax, ay = tied(time)
			wearing.update(time, count, climb, hideAll, hidden, lag or 0, ax, ay)
		end,
		position = function(index)
			return wearing.position(index)
		end,
		pop = function(index, count)
			wearing.pop(index, count)
		end,
		cheer = function()
			wearing.cheer()
		end,
		clock = function(value)
			share = value
			wearing.clock(value)
		end,
		tall = function()
			return set.tall or 0
		end,
		destroy = function()
			bundle:Destroy()
		end,
	}
end

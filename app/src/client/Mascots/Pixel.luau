--!strict
local Art = require(script.Parent.Parent.World.Art)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)

local Pixel = {}
local OUTLINE = Color3.fromHex("#0B0B12")
export type State = "idle" | "climb" | "pop" | "cheer"
export type Animate = (number, State) -> ()
export type Builder = (Instance) -> (Frame, Animate)

export type FlightPose = {
	lift: number,
	prep: number,
	brake: number,
	bob: number,
	phase: number,
	power: number,
	-- Seconds since the ascent ignited after its wind-up; nil before ignition.
	launch: number?,
}
type BodyFlight = { model: Frame, crouch: number, rise: number, pitch: number, stopPitch: number }
local flightPoses = setmetatable({} :: { [Instance]: FlightPose? }, { __mode = "k" })

function Pixel.setFlight(stage: Instance, pose: FlightPose?)
	flightPoses[stage] = pose
end

type FadePixel = { frame: Frame, base: number }
type FadeStroke = { stroke: UIStroke, base: number }
type FadeLayer = { pixels: { FadePixel }, strokes: { FadeStroke }, used: boolean, amount: number? }
local fadeLayers = setmetatable({} :: { [Instance]: FadeLayer? }, { __mode = "k" })

local function cacheLayer(layer: Instance): FadeLayer
	local pixels: { FadePixel } = {}
	local strokes: { FadeStroke } = {}
	for _, child in layer:GetDescendants() do
		if child:IsA("Frame") then
			table.insert(pixels, { frame = child, base = child.BackgroundTransparency })
		elseif child:IsA("UIStroke") then
			table.insert(strokes, { stroke = child, base = child.Transparency })
		end
	end
	local cached = { pixels = pixels, strokes = strokes, used = false }
	fadeLayers[layer] = cached
	return cached
end

-- A scanline packs both color and gaps into the gradient. Long runs are split
-- before they reach the engine's 20-key limit.
local function packedRow(
	parent: Frame,
	row: number,
	pattern: string,
	palette: { [string]: Color3 },
	alpha: number
)
	for first, span in string.gmatch(pattern, "()([^.].*)") do
		local last = #span
		while span:sub(last, last) == "." do
			last -= 1
		end
		local start = 1
		while start <= last do
			local stop, changes = start + 1, 0
			while stop <= last do
				if span:sub(stop, stop) ~= span:sub(stop - 1, stop - 1) then
					changes += 1
					if changes == 10 then
						break
					end
				end
				stop += 1
			end
			local width = stop - start
			local fill =
				Art.box(parent, (first + start - 2) * 3, (row - 1) * 3, width * 3, 3, Color3.new(1, 1, 1))
			fill.BackgroundTransparency = alpha
			local colors: { ColorSequenceKeypoint } = {}
			local opacity: { NumberSequenceKeypoint } = {}
			local function key(at: number, glyph: string)
				table.insert(colors, ColorSequenceKeypoint.new(at, palette[glyph] or Color3.new()))
				table.insert(opacity, NumberSequenceKeypoint.new(at, if glyph == "." then 1 else 0))
			end
			key(0, span:sub(start, start))
			for i = start + 1, stop - 1 do
				local before, after = span:sub(i - 1, i - 1), span:sub(i, i)
				if before ~= after then
					local at = (i - start) / width
					key(at - 0.001, before)
					key(at, after)
				end
			end
			key(1, span:sub(stop - 1, stop - 1))
			Ui.make("UIGradient", {
				Color = ColorSequence.new(colors),
				Transparency = NumberSequence.new(opacity),
				Parent = fill,
			})
			start = stop
		end
	end
end
function Pixel.rig(
	parent: Instance,
	body: string,
	shade: string,
	light: string,
	accent: string,
	scale: number?,
	style: { palette: { [string]: Color3 }, outline: Color3 }?,
	compact: (boolean | "scanlines")?
)
	local model = Screen.frame(parent, { Size = UDim2.fromOffset(1, 1) })
	if scale then
		Ui.make("UIScale", { Scale = scale, Parent = model })
	end
	local palette = {
		b = Color3.fromHex(body),
		s = Color3.fromHex(shade),
		l = Color3.fromHex(light),
		a = Color3.fromHex(accent),
		k = Color3.fromHex("#362B35"),
		w = Color3.fromHex("#FFF3DD"),
		g = Color3.fromHex("#F2B134"),
		m = Color3.fromHex("#78B87C"),
	} :: { [string]: Color3 }
	local outline = if style then style.outline else OUTLINE
	if style then
		for key, tint in style.palette do
			palette[key] = tint
		end
	end
	-- Each character covers a 3 px square. Merge horizontal runs within each layer.
	local function part(x: number, y: number, rows: { string }, alpha: number?): Frame
		local layer =
			Screen.frame(model, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(1, 1) })
		local runs: { { x: number, y: number, width: number, height: number, tint: Color3 } } = {}
		local last: { [string]: number } = {}
		-- Compacted bodies merge vertically adjacent runs of the same color.
		local function draw(left: number, top: number, w: number, h: number, tint: Color3)
			if not compact then
				Art.box(layer, left, top, w, h, tint).BackgroundTransparency = alpha or 0
				return
			end
			local key = `{left}/{w}/{tint}/{h}`
			local index = last[key]
			local run = if index then runs[index] else nil
			if run and run.y + run.height + 3 - h == top then
				run.height += 3
			else
				table.insert(runs, { x = left, y = top, width = w, height = h, tint = tint })
				last[key] = #runs
			end
		end
		-- Opaque parts get a 1 px black silhouette: every run's outline is drawn first so neighbouring
		-- rows never cut lines through the fill. Translucent parts (flames, glows) stay soft.
		local packed = compact == "scanlines"
		for pass = if alpha then 2 else 1, if packed then 1 else 2 do
			for row, pattern in rows do
				local col = 1
				while col <= #pattern do
					local key = pattern:sub(col, col)
					local stop = col + 1
					-- Advance over a whole solid span (or a whole gap of dots).
					while stop <= #pattern and (pattern:sub(stop, stop) == ".") == (key == ".") do
						stop += 1
					end
					if key ~= "." then
						if pass == 1 then
							draw((col - 1) * 3 - 1, (row - 1) * 3 - 1, (stop - col) * 3 + 2, 5, outline)
						else
							-- Colour runs split per key inside the solid span.
							local run = col
							while run < stop do
								local tint = pattern:sub(run, run)
								local finish = run + 1
								while finish < stop and pattern:sub(finish, finish) == tint do
									finish += 1
								end
								draw((run - 1) * 3, (row - 1) * 3, (finish - run) * 3, 3, palette[tint])
								run = finish
							end
						end
					end
					col = stop
				end
			end
		end
		for _, run in runs do
			Art.box(layer, run.x, run.y, run.width, run.height, run.tint).BackgroundTransparency = alpha or 0
		end
		if packed then
			for row, pattern in rows do
				packedRow(layer, row, pattern, palette, alpha or 0)
			end
		end
		cacheLayer(layer)
		return layer
	end
	return model, part
end

-- Set the pivot in place for rigs that need to save one frame per joint.
function Pixel.hinge(layer: Frame, x: number, y: number, inPlace: boolean?): Frame
	if inPlace then
		local pivot = UDim2.fromOffset(x, y)
		local shift = layer.Position - pivot
		for _, child in layer:GetChildren() do
			if child:IsA("GuiObject") then
				child.Position += shift
			end
		end
		layer.Position = pivot
		return layer
	end

	-- A separate pivot preserves the entire layer for callers that move or fade it independently.
	local pivot = Screen.frame(
		layer.Parent :: Instance,
		{ Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(1, 1) }
	)
	layer.Position = UDim2.fromOffset(layer.Position.X.Offset - x, layer.Position.Y.Offset - y)
	layer.Parent = pivot
	return pivot
end

-- Mirrors a built sprite left-to-right in place (calling it twice restores the original). Pixel layers are
-- offset-positioned frames, so each child swaps to -(x + width), rotations negate and gradients turn about
-- the vertical axis.
function Pixel.mirror(node: Instance)
	for _, child in node:GetChildren() do
		if child:IsA("GuiObject") then
			local p, s = child.Position, child.Size
			child.Position = UDim2.new(p.X.Scale, -(p.X.Offset + s.X.Offset), p.Y.Scale, p.Y.Offset)
			child.Rotation = -child.Rotation
			Pixel.mirror(child)
		elseif child:IsA("UIGradient") then
			child.Rotation = 180 - child.Rotation
		end
	end
end

-- Cross-fades a static pixel layer (e.g. folded wings) out while the organic spectacle wings fade in.
-- amount 0 = as drawn, 1 = hidden.
function Pixel.fade(layer: Instance, amount: number)
	local cached = fadeLayers[layer] or cacheLayer(layer)
	cached.used = true
	local alpha = math.clamp(amount, 0, 1)
	if cached.amount == alpha then
		return
	end
	cached.amount = alpha
	for _, pixel in cached.pixels do
		pixel.frame.BackgroundTransparency = pixel.base + (1 - pixel.base) * alpha
	end
	for _, edge in cached.strokes do
		edge.stroke.Transparency = edge.base + (1 - edge.base) * alpha
	end
end

-- Capture the layers the builder fades after applying its static idle pose.
function Pixel.frozenFade(model: Frame): (number) -> ()
	local layers: { Instance } = {}
	for _, layer in model:GetDescendants() do
		local cached = fadeLayers[layer]
		if cached and cached.used then
			table.insert(layers, layer)
		end
	end
	return function(alpha)
		for _, layer in layers do
			Pixel.fade(layer, alpha)
		end
	end
end

-- pose(phase, energy, flinch, lift): lift eases 0 -> 1 while climbing or cheering so each mascot can
-- play its own ascent pose without a hard snap.
function Pixel.motion(
	pose: (number, number, number, number, number, FlightPose?, number) -> (),
	bodyFlight: BodyFlight?
): Animate
	local phase, lift, clock = 0, 0, 0
	local model = if bodyFlight then bodyFlight.model else nil
	local basePosition: UDim2? = nil
	local baseRotation = 0
	return function(dt, state)
		if model and basePosition then
			model.Position, model.Rotation = basePosition, baseRotation
			basePosition = nil
		end
		local climbing = state == "climb"
		if model and dt == 0 and (state == "idle" or climbing) then
			pose(0, 1, 0, if climbing then 1 else 0, 0, nil, 0)
			return
		end
		local energy = if state == "cheer"
			then 2.4
			elseif climbing then 1.55
			elseif state == "pop" then 0.45
			else 1
		phase += dt * energy
		clock += dt
		local target = if climbing or state == "cheer" then 1 else 0
		lift += (target - lift) * (1 - math.exp(-dt * 6))
		local parent = if model then model.Parent else nil
		local stage = if parent then parent.Parent else nil
		local flight = if stage then flightPoses[stage] else nil
		pose(
			phase,
			energy,
			if state == "pop" then 1 else 0,
			if flight then flight.lift else lift,
			if flight then flight.brake else 0,
			flight,
			clock
		)
		if model and bodyFlight and flight then
			basePosition, baseRotation = model.Position, model.Rotation
			model.Position += UDim2.fromOffset(
				0,
				bodyFlight.crouch * flight.prep - bodyFlight.rise * flight.lift + flight.bob
			)
			model.Rotation += bodyFlight.pitch * (flight.lift - flight.prep * 0.35) + bodyFlight.stopPitch * flight.brake
		end
	end
end
return Pixel

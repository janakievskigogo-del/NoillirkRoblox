--!strict
local Art = require(script.Parent.Parent.World.Art)
local Screen = require(script.Parent.Parent.Screen)

local Pixel = {}
local OUTLINE = Color3.fromHex("#0B0B12")
export type State = "idle" | "climb" | "pop" | "cheer"
export type Animate = (number, State) -> ()
export type Builder = (Instance) -> (Frame, Animate)

type FadePixel = { frame: Frame, base: number }
type FadeLayer = { pixels: { FadePixel }, used: boolean }
local fadeLayers: { [Instance]: FadeLayer } = setmetatable({}, { __mode = "k" })

local function cacheLayer(layer: Instance): FadeLayer
	local pixels: { FadePixel } = {}
	for _, child in layer:GetDescendants() do
		if child:IsA("Frame") then
			table.insert(pixels, { frame = child, base = child.BackgroundTransparency })
		end
	end
	local cached = { pixels = pixels, used = false }
	fadeLayers[layer] = cached
	return cached
end

function Pixel.rig(parent: Instance, body: string, shade: string, light: string, accent: string)
	local model = Screen.frame(parent, { Size = UDim2.fromOffset(1, 1) })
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
	-- Each character covers a 3 px square. Merge horizontal runs within each layer.
	local function part(x: number, y: number, rows: { string }, alpha: number?): Frame
		local layer =
			Screen.frame(model, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(1, 1) })
		-- Opaque parts get a 1 px black silhouette: every run's outline is drawn first so neighbouring
		-- rows never cut lines through the fill. Translucent parts (flames, glows) stay soft.
		for pass = if alpha then 2 else 1, 2 do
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
							Art.box(
								layer,
								(col - 1) * 3 - 1,
								(row - 1) * 3 - 1,
								(stop - col) * 3 + 2,
								5,
								OUTLINE
							)
						else
							-- Colour runs split per key inside the solid span.
							local run = col
							while run < stop do
								local tint = pattern:sub(run, run)
								local finish = run + 1
								while finish < stop and pattern:sub(finish, finish) == tint do
									finish += 1
								end
								Art.box(
									layer,
									(run - 1) * 3,
									(row - 1) * 3,
									(finish - run) * 3,
									3,
									palette[tint]
								).BackgroundTransparency = alpha
									or 0
								run = finish
							end
						end
					end
					col = stop
				end
			end
		end
		cacheLayer(layer)
		return layer
	end
	return model, part
end

-- Re-parents a layer under a pivot at (x, y) so it rotates around that joint instead of its corner.
function Pixel.hinge(layer: Frame, x: number, y: number): Frame
	local pivot =
		Screen.frame(layer.Parent, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(1, 1) })
	layer.Position = UDim2.fromOffset(layer.Position.X.Offset - x, layer.Position.Y.Offset - y)
	layer.Parent = pivot
	return pivot
end

-- Cross-fades a static pixel layer (e.g. folded wings) out while the organic spectacle wings fade in.
-- amount 0 = as drawn, 1 = hidden.
function Pixel.fade(layer: Instance, amount: number)
	local cached = fadeLayers[layer] or cacheLayer(layer)
	cached.used = true
	local alpha = math.clamp(amount, 0, 1)
	for _, pixel in cached.pixels do
		pixel.frame.BackgroundTransparency = pixel.base + (1 - pixel.base) * alpha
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
function Pixel.motion(pose: (number, number, number, number) -> ()): Animate
	local phase, lift = 0, 0
	return function(dt, state)
		local energy = if state == "cheer"
			then 2.4
			elseif state == "climb" then 1.55
			elseif state == "pop" then 0.45
			else 1
		phase += dt * energy
		local target = if state == "climb" or state == "cheer" then 1 else 0
		lift += (target - lift) * (1 - math.exp(-dt * 6))
		pose(phase, energy, if state == "pop" then 1 else 0, lift)
	end
end
return Pixel

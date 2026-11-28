--!strict
local Art = require(script.Parent.Parent.World.Art)
local Screen = require(script.Parent.Parent.Screen)

local Pixel = {}
export type State = "idle" | "climb" | "pop" | "cheer"
export type Animate = (number, State) -> ()
export type Builder = (Instance) -> (Frame, Animate)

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
		for row, pattern in rows do
			local col = 1
			while col <= #pattern do
				local key = pattern:sub(col, col)
				local stop = col + 1
				while stop <= #pattern and pattern:sub(stop, stop) == key do
					stop += 1
				end
				if key ~= "." then
					Art.box(layer, (col - 1) * 3, (row - 1) * 3, (stop - col) * 3, 3, palette[key]).BackgroundTransparency = alpha
						or 0
				end
				col = stop
			end
		end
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

--!strict
-- Shows the pictures of an emote. The emote says every frame what stands where; a picture keeps its strips under its own
-- name and only what changed is written. Whatever is not mentioned in a frame is hidden.

local EmoteArt = require(script.Parent.EmoteArt)
local Screen = require(script.Parent.Screen)

local CELL = 2
local HIDDEN = NumberSequence.new(1)
local EmotePen = { CELL = CELL }

type Strip = { frame: Frame, gradient: UIGradient }
type Sprite = {
	frame: Frame,
	zoom: UIScale,
	strips: { { Strip } },
	picture: EmoteArt.Picture?,
	x: number,
	y: number,
	turn: number,
	scale: number,
	order: number,
	seen: boolean,
}
type Dot = {
	frame: Frame,
	color: Color3,
	x: number,
	y: number,
	w: number,
	h: number,
	clear: number,
	order: number,
}

export type Options = {
	turn: number?, -- radians
	scale: number?,
	ax: number?, -- the point of the picture that stands on x, y
	ay: number?,
}
export type Pen = {
	root: Frame,
	begin: () -> (),
	put: (slot: string, picture: EmoteArt.Picture, x: number, y: number, options: Options?) -> (),
	box: (x: number, y: number, w: number, h: number, color: Color3, clear: number?) -> (),
	dot: (x: number, y: number, ink: string, size: number) -> (),
	done: () -> (),
	wipe: () -> (),
}

local function strip(parent: Frame, w: number, layer: EmoteArt.Layer): Strip
	local frame = Screen.frame(parent, {
		Name = "Strip",
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromOffset(w * CELL, CELL),
	})
	local gradient = Instance.new("UIGradient")
	gradient.Color, gradient.Transparency = layer.color, layer.clear
	gradient.Parent = frame
	return { frame = frame, gradient = gradient }
end

-- Lays a picture's strips into a frame with its corner at x, y (whole units).
local function lay(
	frame: Frame,
	strips: { { Strip } },
	picture: EmoteArt.Picture,
	old: EmoteArt.Picture?,
	x: number,
	y: number
)
	for row = 1, math.max(picture.h, if old then old.h else 0) do
		local want = picture.rows[row] or {}
		local have = strips[row]
		if not have then
			have = {}
			strips[row] = have
		end
		for n = 1, math.max(#want, #have) do
			local layer, piece = want[n], have[n]
			if layer then
				if not piece then
					piece = strip(frame, picture.w, layer)
					piece.frame.ZIndex = n
					have[n] = piece
				else
					if piece.gradient.Color ~= layer.color then
						piece.gradient.Color = layer.color
					end
					if piece.gradient.Transparency ~= layer.clear then
						piece.gradient.Transparency = layer.clear
					end
					local size = UDim2.fromOffset(picture.w * CELL, CELL)
					if piece.frame.Size ~= size then
						piece.frame.Size = size
					end
				end
				local position = UDim2.fromOffset(x, y + (row - 1) * CELL)
				if piece.frame.Position ~= position then
					piece.frame.Position = position
				end
			elseif piece and piece.gradient.Transparency ~= HIDDEN then
				piece.gradient.Transparency = HIDDEN
			end
		end
	end
end

function EmotePen.create(parent: Instance, name: string, zIndex: number): Pen
	local root = Screen.frame(parent, { Name = name, Size = UDim2.fromOffset(1, 1), ZIndex = zIndex })
	local sprites: { [string]: Sprite } = {}
	local dots: { Dot } = {}
	local used, order = 0, 0

	local function box(x: number, y: number, w: number, h: number, color: Color3, clear: number?)
		used += 1
		order += 1
		x, y, w, h = math.round(x), math.round(y), math.round(w), math.round(h)
		local see = clear or 0
		local dot = dots[used]
		if not dot then
			local frame =
				Screen.frame(root, { Name = "Dot", BackgroundColor3 = color, BackgroundTransparency = see })
			dot = { frame = frame, color = color, x = 0, y = 0, w = 0, h = 0, clear = see, order = 0 }
			dots[used] = dot
		end
		local frame = dot.frame
		if dot.color ~= color then
			dot.color, frame.BackgroundColor3 = color, color
		end
		if dot.clear ~= see then
			dot.clear, frame.BackgroundTransparency = see, see
		end
		if dot.x ~= x or dot.y ~= y then
			dot.x, dot.y, frame.Position = x, y, UDim2.fromOffset(x, y)
		end
		if dot.w ~= w or dot.h ~= h then
			dot.w, dot.h, frame.Size = w, h, UDim2.fromOffset(w, h)
		end
		if dot.order ~= order then
			dot.order, frame.ZIndex = order, order
		end
		if not frame.Visible then
			frame.Visible = true
		end
	end

	return {
		root = root,
		begin = function()
			used, order = 0, 0
			for _, sprite in sprites do
				sprite.seen = false
			end
		end,
		put = function(slot, picture, x, y, options)
			local o: Options = options or {}
			local scale = o.scale or 1
			if scale <= 0.02 then
				return
			end
			order += 1
			local sprite = sprites[slot]
			if not sprite then
				local frame = Screen.frame(root, { Name = slot, Size = UDim2.fromOffset(1, 1) })
				local zoom = Instance.new("UIScale")
				zoom.Parent = frame
				sprite = {
					frame = frame,
					zoom = zoom,
					strips = {},
					picture = nil,
					x = 0,
					y = 0,
					turn = 0,
					scale = 1,
					order = 0,
					seen = true,
				}
				sprites[slot] = sprite
			end
			sprite.seen = true
			local frame = sprite.frame
			if sprite.picture ~= picture then
				lay(
					frame,
					sprite.strips,
					picture,
					sprite.picture,
					-math.round(picture.w * (o.ax or 0.5)) * CELL,
					-math.round(picture.h * (o.ay or 0.5)) * CELL
				)
				sprite.picture = picture
			end
			x, y = math.round(x), math.round(y)
			if sprite.x ~= x or sprite.y ~= y then
				sprite.x, sprite.y, frame.Position = x, y, UDim2.fromOffset(x, y)
			end
			local turn = math.round(math.deg(o.turn or 0) * 5) / 5
			if sprite.turn ~= turn then
				sprite.turn, frame.Rotation = turn, turn
			end
			if sprite.scale ~= scale then
				sprite.scale, sprite.zoom.Scale = scale, scale
			end
			if sprite.order ~= order then
				sprite.order, frame.ZIndex = order, order
			end
			if not frame.Visible then
				frame.Visible = true
			end
		end,
		box = box,
		dot = function(x, y, ink, size)
			-- On the props' own cells, so that sparks belong to them.
			local px, py = math.round(x / CELL) * CELL, math.round(y / CELL) * CELL
			box(px - size, py - size, size * 2, size * 2, EmoteArt.tint(ink))
		end,
		done = function()
			for i = used + 1, #dots do
				if dots[i].frame.Visible then
					dots[i].frame.Visible = false
				end
			end
			for _, sprite in sprites do
				if not sprite.seen and sprite.frame.Visible then
					sprite.frame.Visible = false
				end
			end
		end,
		wipe = function()
			for _, child in root:GetChildren() do
				if child:IsA("Frame") then
					child:Destroy()
				end
			end
			table.clear(sprites)
			table.clear(dots)
		end,
	}
end

-- One still picture with its middle on the middle of `parent`, `cell` screen pixels to a cell.
function EmotePen.still(parent: Instance, picture: EmoteArt.Picture, cell: number, zIndex: number?): Frame
	local root = Screen.frame(parent, {
		Name = "Picture",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(picture.w * CELL, picture.h * CELL),
		ZIndex = zIndex or 1,
	})
	if cell ~= CELL then
		local zoom = Instance.new("UIScale")
		zoom.Scale = cell / CELL
		zoom.Parent = root
	end
	lay(root, {}, picture, nil, 0, 0)
	return root
end

return EmotePen

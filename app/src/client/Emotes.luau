--!strict
-- Plays the emotes on a pet: it poses the pet, follows its face and draws the props around it. What happens in each one
-- is in EmoteActs, how a pet wears them in EmoteFit.

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Crown = require(script.Parent.Crown)
local EmoteActs = require(script.Parent.EmoteActs)
local EmoteFit = require(script.Parent.EmoteFit)
local EmotePen = require(script.Parent.EmotePen)
local Screen = require(script.Parent.Screen)

local Emotes = {}

local byId: { [string]: any } = {}
for _, emote in Config.Emotes do
	byId[emote.id] = emote
end

function Emotes.get(id: string): any
	return byId[id]
end
function Emotes.act(id: string): EmoteActs.Act?
	return EmoteActs[id]
end
function Emotes.hits(id: string): boolean
	local act = EmoteActs[id]
	return act ~= nil and act.hits == true
end

type Pose = EmoteActs.Pose
type Pet = EmoteActs.Pet
-- Where a place on the pet is right now: the part it belongs to and the point in it.
type Mark = { part: Frame, at: Vector2, turn: number }
type Track =
	{ act: EmoteActs.Act, at: number, scene: EmoteActs.Scene, pen: EmotePen.Pen, back: EmotePen.Pen? }

-- What an emote needs to know beside its name.
export type Options = {
	score: number?,
	rival: any?, -- the pet it is meant for (a Mascot)
	side: number?, -- the side a hit comes from: 1 when it flies to the right
	ground: number?, -- how far under its middle the pet stands on something, at scale 1
}

export type Actor = {
	-- A pet that was just built, `scale` times its own units.
	pet: (id: string, model: Frame, scale: number) -> (),
	play: (id: string, now: number, options: Options?) -> (),
	hit: (id: string, now: number, options: Options?) -> (),
	busy: (now: number) -> boolean,
	-- The pose for this moment in the root's units, or nil when nothing plays.
	step: (now: number) -> Pose?,
	draw: (now: number) -> (),
	stop: () -> (),
	face: () -> Vector2,
	half: () -> number,
	feet: () -> number, -- on the screen
	-- In a bath that stands on something: no swaying.
	grounded: () -> boolean,
	drawn: () -> Rect, -- the pet itself, at the scale it was built with
}

-- A part's own corner and axes, measured from the corner of \`root\`.
local function place(part: Frame, root: Instance): (Vector2, Vector2)
	local chain = { part }
	local above = part.Parent
	while above and above ~= root and above:IsA("Frame") do
		table.insert(chain, above)
		above = above.Parent
	end
	local corner, x, around = Vector2.zero, Vector2.new(1, 0), Vector2.one
	for i = #chain, 1, -1 do
		local frame = chain[i]
		local p, s = frame.Position, frame.Size
		local own = Vector2.new(s.X.Offset + around.X * s.X.Scale, s.Y.Offset + around.Y * s.Y.Scale)
		local zoom = frame:FindFirstChildOfClass("UIScale")
		local scale = if zoom then zoom.Scale else 1
		local pivot = Vector2.new(p.X.Offset + around.X * p.X.Scale, p.Y.Offset + around.Y * p.Y.Scale)
			+ own * (Vector2.new(0.5, 0.5) - frame.AnchorPoint) * scale
		local center = corner + x * pivot.X + Vector2.new(-x.Y, x.X) * pivot.Y
		local angle = math.rad(frame.Rotation)
		local cos, sin = math.cos(angle) * scale, math.sin(angle) * scale
		x = Vector2.new(x.X * cos - x.Y * sin, x.X * sin + x.Y * cos)
		corner = center - (x * own.X + Vector2.new(-x.Y, x.X) * own.Y) / 2
		around = own
	end
	return corner, x
end

local function rest(): Pose
	return { x = 0, y = 0, turn = 0, scale = 1, lift = 0, cut = nil }
end

function Emotes.actor(root: Frame): Actor
	-- One unit of the root on the screen; the root itself has no size.
	local gauge = Screen.frame(root, { Name = "Gauge", Size = UDim2.fromOffset(1, 1) })
	local own: Track?, hits: Track? = nil, nil
	local pens: { [string]: EmotePen.Pen } = {}
	local face: Mark?, faceEnd: Mark?, nose: Mark?, top: Mark? = nil, nil, nil, nil
	local a: Pet
	local pose = rest()
	-- Parts of the pet that the bath takes away.
	local tucked: { GuiObject } = {}
	local away = false
	local function tuck(on: boolean)
		if on or away then
			away = on
			for _, part in tucked do
				part.Visible = not on
			end
		end
	end

	local function pen(name: string, order: number): EmotePen.Pen
		local known = pens[name]
		if not known then
			known = EmotePen.create(root, name, order)
			local zoom = Instance.new("UIScale")
			zoom.Name = "PropZoom"
			zoom.Parent = known.root
			pens[name] = known
		end
		local zoom = known.root:FindFirstChildOfClass("UIScale")
		if zoom then
			zoom.Scale = a.zoom
		end
		return known
	end
	local function clear(track: Track?)
		if track then
			track.pen.begin()
			track.pen.done()
			if track.back then
				track.back.begin()
				track.back.done()
			end
		end
	end
	-- Everything the props hang on, in their own units.
	local function look()
		local function find(mark: Mark?, fallback: Vector2): (Vector2, number)
			if not mark or not mark.part:IsDescendantOf(root) then
				return fallback, 0
			end
			local corner, x = place(mark.part, root)
			local spot = corner + x * mark.at.X + Vector2.new(-x.Y, x.X) * mark.at.Y
			return spot / a.zoom, math.atan2(x.Y, x.X) - mark.turn
		end
		local first, tilt = find(face, a.mid)
		local second = if faceEnd then find(faceEnd, first) else first
		a.eyes[1] = first
		if faceEnd then
			a.eyes[2] = second
		end
		a.mid, a.tilt = (first + second) / 2, tilt
		a.nose = find(nose, a.nose)
		local crown, lean = find(top, a.top)
		a.top, a.lean = crown, lean
	end

	local drawn = Rect.new(0, 0, 0, 0)
	local actor: Actor
	local function scene(options: Options?): EmoteActs.Scene
		local o: Options = options or {}
		local rival = o.rival
		local function gap(): Vector2?
			if not rival then
				return nil
			end
			local unit = math.max(gauge.AbsoluteSize.X, 0.001) * a.zoom
			return (rival.face() - root.AbsolutePosition) / unit
		end
		local apart, reach, rise = 150, 30, 0
		if rival then
			local unit = math.max(gauge.AbsoluteSize.X, 0.001) * a.zoom
			local far = (rival.middle() - root.AbsolutePosition) / unit
			apart, reach = far.X, rival.half() / unit
			rise = math.clamp((rival.feet() - actor.feet()) / unit, -60, 60)
		end
		local side = o.side or (if apart < 0 then -1 else 1)
		return {
			side = side,
			score = o.score or 0,
			apart = math.abs(apart),
			reach = reach,
			rise = rise,
			target = function()
				return gap() or Vector2.new(side * 260, -30)
			end,
			ground = if o.ground then o.ground / a.zoom else nil,
		}
	end
	local function alive(track: Track?, now: number): boolean
		return track ~= nil and now - track.at < track.act.seconds and now >= track.at
	end

	actor = {
		pet = function(id, model, scale)
			actor.stop()
			local bounds = Crown.bounds(model)
			drawn = Rect.new(bounds.Min * scale, bounds.Max * scale)
			local fit = EmoteFit.of(id, bounds.Min.Y)
			local zoom = fit.zoom or 1
			table.clear(tucked)
			for _, name in fit.tub.hide or {} do
				local part = model:FindFirstChild(name, true)
				if part and part:IsA("GuiObject") then
					table.insert(tucked, part)
				end
			end
			local unit = scale / zoom
			local function mark(point: Vector2, touch: Vector2): Mark?
				local part, at = Crown.part(model, point, touch)
				if not part then
					return nil
				end
				local _, x = place(part, model)
				return { part = part, at = at, turn = math.atan2(x.Y, x.X) }
			end
			local eyes = fit.eyes
			local one = Vector2.new(eyes[1], eyes[2])
			local two = if eyes[3] then Vector2.new(eyes[3], eyes[4]) else nil
			local tip = Vector2.new(fit.nose[1], fit.nose[2])
			face = mark(one, one)
			faceEnd = if two then mark(two, one) else nil
			nose = mark(tip, one)
			local crown, touch = Crown.spot(id)
			local head = if fit.top then Vector2.new(fit.top[1], fit.top[2]) else crown or one
			top = mark(head, if fit.top then one else touch)
			local gap = if two then math.max(3, math.round((two - one).Magnitude * unit / 2)) else 0
			a = {
				eyes = if two then { one * unit, two * unit } else { one * unit },
				mid = (if two then (one + two) / 2 else one) * unit,
				gap = gap,
				tilt = 0,
				nose = tip * unit,
				top = head * unit,
				lean = 0,
				facing = if tip.X < one.X and not two then -1 else 1,
				noseX = tip.X * unit,
				wide = fit.wide * unit,
				half = fit.half * unit,
				up = fit.up * unit,
				low = fit.low * unit,
				zoom = zoom,
				tub = {
					x = fit.tub.x * unit,
					rim = fit.tub.rim * unit,
					half = fit.tub.half * unit,
					cut = fit.tub.cut == true,
				},
				pose = pose,
			}
		end,
		play = function(id, now, options)
			local act = EmoteActs[id]
			if act then
				clear(own)
				own = {
					act = act,
					at = now,
					scene = scene(options),
					pen = pen("EmoteFront", 6),
					back = if act.back then pen("EmoteBack", 0) else nil,
				}
			end
		end,
		hit = function(id, now, options)
			local act = EmoteActs[id]
			if act and act.react then
				clear(hits)
				hits = { act = act, at = now, scene = scene(options), pen = pen("EmoteHit", 7), back = nil }
			end
		end,
		busy = function(now)
			return alive(own, now) or alive(hits, now)
		end,
		step = function(now)
			if own and not alive(own, now) then
				clear(own)
				own = nil
			end
			if hits and not alive(hits, now) then
				clear(hits)
				hits = nil
			end
			if not own and not hits then
				return nil
			end
			pose.x, pose.y, pose.turn, pose.scale, pose.lift, pose.cut = 0, 0, 0, 1, 0, nil
			local still = Screen.reduceMotion
			if own then
				if still then
					-- Only what keeps the picture right: the bath still hides what is under it.
					local held = rest()
					own.act.pose(own.act.still, held, a, own.scene)
					pose.cut = held.cut
					if own.act.tucks then
						pose.y = math.round(held.y)
					end
				else
					own.act.pose(now - own.at, pose, a, own.scene)
				end
			end
			if hits and not still and hits.act.reactPose then
				local x, y, turn = pose.x, pose.y, pose.turn
				pose.x, pose.y, pose.turn = 0, 0, 0
				hits.act.reactPose(now - hits.at, pose, a, hits.scene)
				pose.x, pose.y, pose.turn = pose.x + x, pose.y + y, pose.turn + turn
			end
			return {
				x = pose.x * a.zoom,
				y = pose.y * a.zoom,
				turn = pose.turn,
				scale = pose.scale,
				lift = pose.lift * a.zoom,
				cut = if pose.cut then pose.cut * a.zoom else nil,
			}
		end,
		draw = function(now)
			if not own and not hits then
				tuck(false)
				return
			end
			look()
			local still = Screen.reduceMotion
			tuck(own ~= nil and own.act.tucks ~= nil and (still or own.act.tucks(now - own.at)))
			if own then
				local t = if still then own.act.still else now - own.at
				own.pen.begin()
				own.act.front(own.pen, t, a, own.scene)
				own.pen.done()
				if own.back and own.act.back then
					own.back.begin()
					own.act.back(own.back, t, a, own.scene)
					own.back.done()
				end
			end
			if hits and hits.act.react then
				hits.pen.begin()
				hits.act.react(
					hits.pen,
					if still then math.max(hits.act.still, 1.95) else now - hits.at,
					a,
					hits.scene
				)
				hits.pen.done()
			end
		end,
		stop = function()
			clear(own)
			clear(hits)
			own, hits = nil, nil
			tuck(false)
		end,
		face = function()
			look()
			return root.AbsolutePosition + a.mid * (math.max(gauge.AbsoluteSize.X, 0.001) * a.zoom)
		end,
		half = function()
			return a.half * a.zoom * gauge.AbsoluteSize.X
		end,
		feet = function()
			return root.AbsolutePosition.Y + drawn.Max.Y * gauge.AbsoluteSize.X
		end,
		grounded = function()
			return own ~= nil and own.act.tucks ~= nil and own.scene.ground ~= nil
		end,
		drawn = function()
			return drawn
		end,
	}
	return actor
end

return Emotes

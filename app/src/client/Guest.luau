--!strict
-- Play Together: the pet of a friend who uses an emote drops by, does it next to yours and floats off again. On the
-- screen of whoever threw something it is the friend's pet that drops by, to be hit. One visitor at a time.

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Crown = require(script.Parent.Crown)
local Emotes = require(script.Parent.Emotes)
local Mascot = require(script.Parent.Mascot)
local Screen = require(script.Parent.Screen)

local Guest = {}

local ARRIVE, LEAVE = 0.45, 0.4
local REST = 0.25 -- s it stays after the emote
local GAP = 26
local LEAST = 0.6 -- a visitor that would have to be smaller than this stays away
-- What goes over a pet at scale 1: its balloons from its middle, a prop from the top of its head.
local BALLOONS, OVERHEAD = 125, 34

export type Visit = {
	userId: number,
	mascot: string,
	balloons: string?,
	emote: string,
	score: number?,
	-- True when the visitor does the emote, false when it is only there to be hit.
	acts: boolean,
}
-- The room beside the player's pet: how far it goes sideways, what the visitor stands on and what is over its head.
-- `from`: where the room begins when it is not right beside the pet.
export type Side = { edge: number, feet: number, top: number, from: number? }
-- Where the player's own pet is: x from the middle of the parent, everything else from its top.
export type Place = {
	x: number,
	ground: number, -- the feet from the middle of the pet at scale 1
	scale: number,
	left: Side,
	right: Side,
}

export type Guest = {
	-- False when somebody is already here or there is no room.
	call: (visit: Visit, host: any, place: Place) -> boolean,
	-- `place`: nil when there is nowhere to stand any more.
	update: (dt: number, time: number, place: Place?) -> (),
	busy: () -> boolean,
	leave: () -> (),
	arrive: number,
}

function Guest.create(parent: Instance): Guest
	local stage = Screen.frame(parent, { Name = "GuestStage", Size = UDim2.fromScale(1, 1) })
	local pet: any = nil
	local host: any = nil
	local visit: Visit? = nil
	local begun: number? = nil
	local side = 1
	local started = false

	local function leave()
		visit, begun, host, started = nil, nil, nil, false
		if pet then
			pet.destroy()
			pet = nil
		end
	end
	-- Where the visitor's middle goes on that side of the player's pet and how large it is there: the size of the
	-- player's pet, less only for the largest pets, which have to fit between the board and the top of the screen.
	local function spot(on: number, place: Place): (number, number)
		local theirs, mine = pet.drawn(), host.drawn()
		local room = if on > 0 then place.right else place.left
		local from = place.x + (if on > 0 then mine.Max.X else mine.Min.X) * place.scale + on * GAP
		if room.from then
			from = if on > 0 then math.max(from, room.from) else math.min(from, room.from)
		end
		local tall = theirs.Max.Y + math.max(BALLOONS, OVERHEAD - theirs.Min.Y)
		local scale =
			math.min(place.scale, (room.edge - from) * on / theirs.Width, (room.feet - room.top) / tall)
		return from - (if on > 0 then theirs.Min.X else theirs.Max.X) * scale, scale
	end

	return {
		call = function(asked, own, place)
			if visit then
				return false
			end
			visit, host = asked, own
			-- Whoever does the emote is in front: it may walk up to the other one.
			stage.ZIndex = if asked.acts then 2 else 0
			pet = Mascot.create(stage)
			pet.colors(asked.balloons or Config.Skins[1].id, asked.mascot)
			pet.setCount(3, false, 0)
			pet.champion(Crown.of(asked.userId))
			pet.stand(true)
			-- To the right when it is as large there: that is where most pets look.
			local _, right = spot(1, place)
			local _, left = spot(-1, place)
			side = if right >= left then 1 else -1
			if math.max(right, left) < place.scale * LEAST then
				leave()
				return false
			end
			return true
		end,
		busy = function()
			return visit ~= nil
		end,
		leave = leave,
		arrive = ARRIVE,
		update = function(dt, time, place)
			local now = visit
			if not now then
				return
			end
			if not place then
				-- The keyboard opened or the climb started: nobody hangs around in the way.
				leave()
				return
			end
			local x, scale = spot(side, place)
			local from = begun or time
			begun = from
			local age = time - from
			-- Whoever does the emote begins on landing; whoever gets hit is awaited by the throw.
			local first = if now.acts then ARRIVE else 0
			local stay = first + Emotes.get(now.emote).duration + REST
			if scale < place.scale * LEAST or age > stay + LEAVE then
				leave()
				return
			end
			local ground = pet.drawn().Max.Y
			local y = (if side > 0 then place.right else place.left).feet - ground * scale
			local above = y + pet.showcaseBounds(false).Max.Y * scale + 40
			local gone = if Screen.reduceMotion
				then 0
				else math.max(
					(1 - math.clamp(age / ARRIVE, 0, 1)) ^ 2,
					math.clamp((age - stay) / LEAVE, 0, 1) ^ 2
				)
			pet.layout(scale)
			pet.perch(x, 0, y - above * gone)
			pet.update(0, dt, time, y)
			if not started and age >= first then
				started = true
				local actor, other, way =
					if now.acts then pet else host,
					if now.acts then host else pet,
					if now.acts then -side else side
				actor.emote(now.emote, {
					score = now.score,
					rival = other,
					side = way,
					ground = if now.acts then ground else place.ground,
				})
				if Emotes.hits(now.emote) then
					other.struck(now.emote, { side = way })
				end
			end
		end,
	}
end

return Guest

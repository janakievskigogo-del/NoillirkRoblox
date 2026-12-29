--!strict
-- What each moment of a run sounds like. The client says what happened; this picks the sounds and their timing.
-- `live` tells whether the moment is still on screen, so nothing rings on after leaving.

local Screen = require(script.Parent.Screen)
local Sounds = require(script.Parent.Sounds)
local Kit = require(script.Parent.Spectacles.Kit) :: any

local Cues = {}

type Live = () -> boolean
local BAR = 0.6 -- s the rank bar takes to move
local SOLO_LAST = 0.9 -- s before the end of a solo run's last climb: its results open right on the landing
local TUNG_PROPS = { "mascot_tung_shark", "mascot_tung_croc", "mascot_tung_cappuccino" }

local function later(seconds: number, live: Live, run: () -> ())
	task.delay(seconds, function()
		if live() then
			run()
		end
	end)
end

function Cues.tier(tier: string?): string
	return if tier then "tier_" .. tier:lower():gsub(" ", "_") else "tier_miss"
end

function Cues.round(payload: { [string]: any }, quiet: boolean)
	Sounds.turn(true, quiet)
	Sounds.play(if payload.round == 1 then "game_start" else "prompt_appear")
end

-- wait: s until the climb has landed. sky: this answer's tier has its own show, which plays the tier's sound.
-- highlight: a duel's own line about this round.
function Cues.reveal(payload: { [string]: any }, wait: number, sky: boolean, highlight: string?, live: Live)
	if payload.outcome == "timeout" then
		Sounds.play("time_up")
	elseif payload.outcome == "passed" then
		Sounds.play("skip_pass")
	elseif not payload.tier then
		Sounds.play("tier_miss")
	elseif not sky then
		local last = payload.kind == "Solo" and payload.finished == true
		later(math.max(0, wait - (if last then SOLO_LAST else 0)), live, function()
			Sounds.play(Cues.tier(payload.tier))
		end)
	end
	if payload.popped and payload.balloons == 1 then
		later(0.5, live, function()
			Sounds.play("last_balloon_warn")
		end)
	end
	if payload.saved or payload.restored or payload.usedReserve then
		later(if payload.popped then 0.5 else 0.15, live, function()
			Sounds.play("balloon_reinflate")
		end)
	end
	if payload.fell or (payload.popped and payload.balloons == 0) then
		later(0.2, live, function()
			Sounds.play("fall_shake")
		end)
	end
	if highlight == "ROUND WON" or highlight == "YOU TOOK THE LEAD" then
		later(wait + 0.6, live, function()
			Sounds.play("best_answer_pill")
		end)
	end
end

function Cues.results(payload: { [string]: any })
	Sounds.play(if payload.newBest then "personal_best" else "results_open")
end

function Cues.ranked(result: { [string]: any }, live: Live)
	Sounds.play(
		if result.result == "win"
			then "ranked_win"
			elseif result.result == "draw" then "ranked_draw"
			else "ranked_loss"
	)
	local moves = not Screen.reduceMotion and (result.delta or 0) ~= 0 and (result.placementsLeft or 0) == 0
	if moves then
		local bar = if result.delta > 0 then "rp_fill_loop" else "rp_drain_loop"
		Sounds.loop(bar, 1, 0.05)
		task.delay(BAR, function()
			Sounds.loop(bar, 0, 0.1)
		end)
	end
	if result.promoted then
		later(BAR + 0.1, live, function()
			Sounds.play("rank_up")
		end)
	end
end

-- Tung-Tung's sky scene: the bat's whoosh just before each hit, the hit, then the prop that flies off.
local tungBeat: number? = nil
function Cues.tung(cycles: number, gain: number)
	local beat = cycles - (Kit.tungStrikePhase or Kit.drumStrikePhase)
	local last = tungBeat
	tungBeat = beat
	if Screen.reduceMotion or not last or beat < last or beat - last > 0.5 then
		return
	end
	local function passed(at: number): boolean
		return beat >= at and math.floor(last - at) < math.floor(beat - at)
	end
	if passed(-0.12) then
		Sounds.play("mascot_tung_bat_whoosh", gain)
	end
	if passed(0) then
		Sounds.play("mascot_tung_impact", gain)
	end
	if passed(0.12) then
		Sounds.play(TUNG_PROPS[math.floor(beat - 0.12) % #TUNG_PROPS + 1], gain)
	end
end

return Cues

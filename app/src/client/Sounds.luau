--!strict
-- Noillirk sounds, on the player's own device only. SoundList holds each sound's loudness and asset id; every sound is
-- created once and reused.

local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local List = require(script.Parent.SoundList)

-- Roblox's built-in sounds, for a cue whose own file has no asset id yet.
type Old = { id: string, volume: number?, speed: number? }
local OLD: { [string]: Old } = {
	click = { id = "rbxasset://sounds/button.wav" },
	tick = { id = "rbxasset://sounds/button.wav" },
	submit = { id = "rbxasset://sounds/electronicpingshort.wav" },
	pop = { id = "rbxasset://sounds/snap.mp3" },
	sting = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.8, speed = 1.5 },
	chime = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.35, speed = 2.2 },
}
local LOCAL = "rbxasset://sounds/noillirk-picks-v1/"
local BED_FADE = 2 -- s for one zone's background to give way to the next
local OVERLAP = 1.5 -- s a big moment keeps smaller ones quiet
-- Pets whose file is not simply their id.
local VOICES = {
	SkyFrog = "mascot_pond_frog",
	Snail = "mascot_garden_snail",
	Balloon = "mascot_sad_balloon",
	TungTungSahur = "mascot_tung_tung_drum",
}

local folder = Instance.new("Folder")
folder.Name = "NoillirkSounds"
folder.Parent = SoundService

local Sounds = {}
local level = 1
-- In Studio resolve approved local audio per file. A missing local pack never
-- changes the cloud fallback or forces a second warm-up during the first round.
local installed: { [string]: boolean } = {}
local buses: { [string]: SoundGroup } = {}
local pitch = Random.new()
local function bus(name: string): SoundGroup
	local key = if name:match("^biome_") or name:match("^wind_") then "Ambience"
		elseif name:match("^ui_") or name == "lock_open" or name == "trade_closed" or name == "bonus_spark" then "UI"
		else "SFX"
	if not buses[key] then
		local group = Instance.new("SoundGroup")
		group.Name = key
		group.Volume = 1
		group.Parent = SoundService
		buses[key] = group
	end
	return buses[key]
end
type Voice = { sound: Sound, volume: number, speed: number, gain: number }
local made: { [string]: Voice } = {}
type Loop = { name: string, gain: number, goal: number, rate: number }
local loops: { [string]: Loop } = {}
local bed: string? = nil
local stepping: RBXScriptConnection? = nil
local pending: { cue: string, plain: boolean }? = nil
local big = { rank = 0, at = -math.huge, name = "" }

local watching = false
local silent = false
local spotted: { [string]: boolean } = {}

-- "HotAirBalloon" to "hot_air_balloon".
local function snake(id: string): string
	return (id:gsub("(%l)(%u)", "%1_%2")):lower()
end

local function source(name: string): string?
	local cue = List[name]
	if not cue then
		return nil
	end
	local file = cue.as or name
	local from = List[file]
	if from.id and from.id ~= 0 then
		return `rbxassetid://{from.id}`
	end
	if from.file and installed[file] then
		return LOCAL .. from.file
	end
	return if from.fallbackId then `rbxassetid://{from.fallbackId}` else nil
end

local function create(name: string, id: string, volume: number, speed: number): Voice
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = id
	sound.Volume = volume * level
	sound.PlaybackSpeed = speed
	sound.SoundGroup = bus(name)
	local cue = List[name]
	if cue and cue.highGain and (installed[name] or cue.id ~= 0) then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain, eq.MidGain, eq.HighGain = 0, 0, cue.highGain
		eq.Parent = sound
	end
	sound.Parent = folder
	local voice = { sound = sound, volume = volume, speed = speed, gain = 1 }
	made[name] = voice
	return voice
end

local function get(name: string): Voice?
	if made[name] then
		return made[name]
	end
	local cue, id = List[name], source(name)
	if id then
		local fallback = cue.id == 0 and not installed[name]
		local volume = if fallback then cue.fallbackVolume or cue.volume else cue.volume
		return create(name, id, volume, cue.speed or 1)
	end
	local key = if cue then cue.old else name
	local old = key and OLD[key]
	if not key or not old then
		return nil
	end
	return made[key] or create(key, old.id, old.volume or 0.5, old.speed or 1)
end

-- Loads the short sounds ahead of their first use. Pets' voices and zone backgrounds wait until they are needed.
local function warm()
	for name, cue in List do
		if not name:find("^mascot_") and not name:find("^biome_") and not cue.as then
			get(name)
		end
	end
end

if RunService:IsStudio() then
	local ids: { Sound } = {}
	local names: { [string]: string } = {}
	for name, cue in List do
		if cue.file and cue.id == 0 then
			local uri = LOCAL .. cue.file
			names[uri] = name
			local probe = Instance.new("Sound")
			probe.SoundId = uri
			table.insert(ids, probe)
		end
	end
	if #ids > 0 then
		pcall(function()
			ContentProvider:PreloadAsync(ids, function(uri: string, status: Enum.AssetFetchStatus)
				local key = names[uri]
				if key and status == Enum.AssetFetchStatus.Success then
					installed[key] = true
				end
			end)
		end)
		for _, probe in ids do
			probe:Destroy()
		end
	end
end
warm()

-- Ends a loop. The long zone backgrounds give their memory back too.
local function silence(name: string)
	local voice = made[name]
	if not voice then
		return
	end
	if name:find("^biome_") then
		made[name] = nil
		voice.sound:Destroy()
	elseif voice.sound.Looped then
		voice.sound.Looped = false
		voice.sound:Stop()
	end
end

local function step(dt: number)
	local live = false
	for key, loop in loops do
		loop.gain = if loop.gain < loop.goal
			then math.min(loop.goal, loop.gain + dt * loop.rate)
			else math.max(loop.goal, loop.gain - dt * loop.rate)
		if loop.gain <= 0 and loop.goal <= 0 then
			loops[key] = nil
			silence(loop.name)
			continue
		end
		live = true
		if level <= 0 then
			silence(loop.name)
			continue
		end
		local voice = get(loop.name)
		if voice then
			voice.gain = loop.gain
			voice.sound.Volume = voice.volume * voice.gain * level
			if not voice.sound.Looped then
				voice.sound.Looped = true
				voice.sound:Play()
			end
		end
	end
	if not live and stepping then
		stepping:Disconnect()
		stepping = nil
	end
end

-- Runs a looping sound at `gain` (0 to 1), getting there in `fade` seconds; 0 fades it out and stops it.
function Sounds.loop(name: string, gain: number, fade: number?)
	local loop = loops[name]
	if not loop then
		if gain <= 0 then
			return
		end
		loop = { name = name, gain = 0, goal = 0, rate = 1 }
		loops[name] = loop
	end
	loop.goal = gain
	loop.rate = 1 / math.max(fade or 0.15, 0.01)
	if not stepping then
		stepping = RunService.Heartbeat:Connect(step)
	end
end

-- The quiet background of the zone the player is in.
function Sounds.bed(name: string?)
	if bed == name then
		return
	end
	if bed then
		Sounds.loop(bed, 0, BED_FADE)
	end
	bed = name
	if name then
		Sounds.loop(name, 1, BED_FADE)
	end
end

-- 0 to 1.
function Sounds.volume(value: number)
	level = value
	for _, voice in made do
		voice.sound.Volume = voice.volume * voice.gain * value
		if value == 0 and not voice.sound.Looped then
			voice.sound:Stop()
		end
	end
end

-- gain: of the cue's own loudness. Plays in place of the click of the button that caused it.
function Sounds.play(name: string, gain: number?)
	pending = nil
	local cue = List[name]
	local rank = if cue then cue.rank or 0 else 0
	if rank > 0 then
		local before = made[big.name]
		if before and before.sound.IsPlaying and big.name ~= name then
			if big.rank > rank and os.clock() - big.at < OVERLAP then
				return
			end
			before.sound:Stop()
		end
		big.rank, big.at, big.name = rank, os.clock(), name
	end
	local voice = if level > 0 then get(name) else nil
	if voice then
		voice.gain = gain or 1
		voice.sound.Volume = voice.volume * voice.gain * level
		local jitter = if cue then cue.jitter else nil
		if jitter then
			voice.sound.PlaybackSpeed = voice.speed * (1 + pitch:NextNumber(-jitter, jitter))
		end
		voice.sound.TimePosition = if cue then cue.from or 0 else 0
		voice.sound:Play()
	end
end

-- A button press. Its sound waits until the button's own action has run, which may name a better one.
function Sounds.press(cue: string?)
	local press = { cue = cue or "ui_click", plain = cue == nil }
	pending = press
	task.defer(function()
		if pending == press then
			Sounds.play(press.cue)
		end
	end)
end

-- What a plain button turned out to do, such as open a window. Nothing outside a press.
function Sounds.instead(cue: string)
	if pending and pending.plain then
		pending.cue = cue
	end
end

-- The voice of a pet; false when it has none.
function Sounds.available(name: string): boolean
	return source(name) ~= nil
end

function Sounds.voice(id: string): boolean
	local name = (VOICES :: { [string]: string })[id] or `mascot_{snake(id)}`
	if not List[name] or not source(name) then
		return false
	end
	Sounds.play(name)
	return true
end

-- Rare sights sound once per question, and only during a climb. A quiet climb (Noillirk Prime) has neither
-- sights nor milestone bells.
function Sounds.turn(climbing: boolean, quiet: boolean?)
	table.clear(spotted)
	silent = quiet == true
	watching = climbing and not silent
end

function Sounds.bell()
	if not silent then
		Sounds.play("milestone_bell")
	end
end

function Sounds.spot(name: string)
	if watching and not spotted[name] then
		spotted[name] = true
		Sounds.play(name)
	end
end

-- An emote's own sound, on the beats of what happens in it; other players' are softer. `wait`: s before it starts.
local told = 0
local telling: string? = nil
-- Set by the client: how long the music steps back for an emote.
Sounds.overMusic = function(_seconds: number) end
function Sounds.emote(id: string, mine: boolean, wait: number?)
	local name = `emote_{snake(id)}`
	local cue = List[name]
	if not cue then
		return
	end
	told += 1
	telling = name
	local turn = told
	local function sound()
		Sounds.play(name, if mine then 1 else 0.5)
		local voice = made[name]
		if voice and level > 0 then
			local long = voice.sound.TimeLength - (cue.from or 0)
			Sounds.overMusic(if long > 0 then long else 1.5)
		end
	end
	for _, at in cue.at or { 0 } do
		local after = at + (wait or 0)
		if after <= 0 then
			sound()
		else
			task.delay(after, function()
				if told == turn then
					sound()
				end
			end)
		end
	end
end
-- Leaves out the rest of the last emote's sound.
function Sounds.hushEmote()
	told += 1
	if telling then
		Sounds.stop(telling)
		telling = nil
		Sounds.overMusic(0)
	end
end

-- Silences a cue that is still ringing (for example when the player leaves mid-ascent).
function Sounds.stop(name: string)
	local voice = made[name]
	if voice then
		voice.sound:Stop()
	end
end

return Sounds

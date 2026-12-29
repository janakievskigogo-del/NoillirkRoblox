--!strict
-- Quiet background music: the tracks in Config.Music one after another, in a new order every visit.

local SoundService = game:GetService("SoundService")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local Music = {}

local LEVEL = 0.20 -- of a track's own loudness, with the slider at 100%
local FADE = 1.2 -- s for the whole way from silence
local INTRO = 3 -- s for each new track to settle into the background
local DIP = 0.3 -- what is left of it while an emote sounds, so the emote is heard
local DIP_IN, DIP_OUT = 0.12, 0.9 -- s to get there and back
local WAIT = 12 -- s a track may take to load before the next one gets its turn

local player: AudioPlayer? = nil
local wanted, level = 0, 0
local fading, started = false, false
local gain = 0
local dip, dipEnds, dipping = 1, 0, false

local function apply()
	if player then
		player.Volume = level * LEVEL * gain * dip
	end
end

local function make(): AudioPlayer
	local track = Instance.new("AudioPlayer")
	track.Name = "NoillirkMusic"
	track.Volume = 0
	local output = Instance.new("AudioDeviceOutput")
	output.Parent = track
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = track, output
	wire.Parent = track
	track.Parent = SoundService
	return track
end

local function follow()
	if fading then
		return
	end
	fading = true
	task.spawn(function()
		while level ~= wanted do
			local step = task.wait() / FADE
			level = if level < wanted
				then math.min(wanted, level + step)
				else math.max(wanted, level - 3 * step)
			apply()
		end
		fading = false
	end)
end

local function run(track: AudioPlayer)
	local random = Random.new()
	local order = table.clone(Config.Music)
	local last: any = nil
	while true do
		random:Shuffle(order)
		if #order > 1 and order[1] == last then
			order[1], order[#order] = order[#order], order[1]
		end
		local played = false
		for _, song in order do
			-- Silent music costs nothing: the next track loads once it can be heard.
			while wanted == 0 do
				task.wait(0.5)
			end
			gain = 0
			apply()
			track.Asset = `rbxassetid://{song.id}`
			track.TimePosition = 0
			local since = os.clock()
			while not track.IsReady and os.clock() - since < WAIT do
				task.wait(0.25)
			end
			if track.IsReady then
				played, last = true, song
				track:Play()
				local elapsed = 0
				while track.IsPlaying and elapsed < INTRO do
					elapsed += task.wait()
					local t = math.min(elapsed / INTRO, 1)
					gain = song.gain * t * t * (3 - 2 * t)
					apply()
				end
				while track.IsPlaying do
					task.wait(0.5)
				end
				task.wait(random:NextNumber(8, 14))
			end
		end
		if not played then
			task.wait(60)
		end
	end
end

-- 0 to 1.
function Music.volume(value: number)
	wanted = if started then value else 0
	follow()
end

-- Steps back for `seconds`; 0 ends that early.
function Music.dip(seconds: number)
	dipEnds = os.clock() + seconds
	if dipping or not player or seconds <= 0 then
		return
	end
	dipping = true
	task.spawn(function()
		repeat
			local dt = task.wait()
			local low = os.clock() < dipEnds
			dip = if low
				then math.max(DIP, dip - dt * (1 - DIP) / DIP_IN)
				else math.min(1, dip + dt * (1 - DIP) / DIP_OUT)
			apply()
		until dip == 1 and not low
		dipping = false
	end)
end

function Music.start(value: number)
	if started or #Config.Music == 0 then
		return
	end
	started = true
	local track = make()
	player = track
	task.spawn(run, track)
	Music.volume(value)
end

return Music

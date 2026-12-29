-- Measures how loud sounds really come out, without a sound being heard: nothing here is wired to an output.
-- Run in Studio's Edit command bar (or through the Studio MCP). It prints, in dB at the volume in SoundList:
--   loud: the loudest 0.4 s (what a player hears), peak: the highest point (stay under -3, or it can crackle).
local SoundService = game:GetService("SoundService")
local List = require(game.StarterPlayer.StarterPlayerScripts.Client.SoundList:Clone())
local Config = require(game.ReplicatedStorage.Shared.Config:Clone())
local MUSIC_LEVEL = 0.45 -- Music.luau

local folder = Instance.new("Folder")
folder.Name = "LoudnessProbe"
folder.Parent = SoundService
local jobs, rows = {}, {}
for name, cue in List do
	if name:find("^emote_") or name:find("^ui_") then
		table.insert(jobs, { name, cue.id or List[cue.as].id, cue.volume, cue.from or 0 })
	end
end
for i, song in Config.Music do
	table.insert(jobs, { "music_" .. i, song.id, MUSIC_LEVEL * song.gain, 20 })
end
table.sort(jobs, function(a, b)
	return a[1] < b[1]
end)

local function db(power: number): number
	return 10 * math.log10(math.max(power, 1e-12))
end
local left = #jobs
local function measure(job)
	local player, meter, wire =
		Instance.new("AudioPlayer"), Instance.new("AudioAnalyzer"), Instance.new("Wire")
	player.Asset = `rbxassetid://{job[2]}`
	player.Parent, meter.Parent, wire.Parent = folder, folder, folder
	wire.SourceInstance, wire.TargetInstance = player, meter
	local since = os.clock()
	while not player.IsReady and os.clock() - since < 10 do
		task.wait(0.1)
	end
	player.TimePosition = job[4]
	player:Play()
	local started, peak, samples = os.clock(), 0, {}
	while os.clock() - started < math.min(player.TimeLength - job[4] + 0.1, 6) do
		task.wait()
		peak = math.max(peak, meter.PeakLevel)
		-- The ear is less open to deep sound and more to high sound.
		local all, heard = 0, 0
		local spectrum = meter:GetSpectrum()
		for i, level in spectrum do
			local hz = (i - 0.5) * 24000 / #spectrum
			local power = level * level
			all += power
			heard += power * (if hz < 60 then 0.2 elseif hz > 2000 then 2.5 elseif hz > 1000 then 1.5 else 1)
		end
		table.insert(
			samples,
			{ os.clock() - started, meter.RmsLevel ^ 2 * (if all > 0 then heard / all else 1) }
		)
	end
	local loudest = 0
	for i, first in samples do
		local sum, count = 0, 0
		for j = i, #samples do
			if samples[j][1] - first[1] > 0.4 then
				break
			end
			sum, count = sum + samples[j][2], count + 1
		end
		-- A sound shorter than that counts as if silence followed it.
		if samples[#samples][1] - first[1] < 0.35 then
			count = math.max(count, 24)
		end
		loudest = math.max(loudest, sum / math.max(count, 1))
	end
	local gain = 20 * math.log10(job[3])
	rows[job[1]] = `loud {math.round(db(loudest) + gain)}  peak {math.round(db(peak * peak) + gain)}`
end
for _, job in jobs do
	task.spawn(function()
		local ok, problem = pcall(measure, job)
		if not ok then
			rows[job[1]] = tostring(problem)
		end
		left -= 1
	end)
	task.wait(0.05)
end
local since = os.clock()
while left > 0 and os.clock() - since < 40 do
	task.wait(0.2)
end
folder:Destroy()
local lines = {}
for _, job in jobs do
	table.insert(lines, `{job[1]}: {rows[job[1]] or "did not load"}`)
end
local report = table.concat(lines, "\n")
print(report)
return report

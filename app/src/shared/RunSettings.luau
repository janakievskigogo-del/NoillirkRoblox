--!strict

local Topics = require(script.Parent.Topics)
local Scoring = require(script.Parent.Scoring)

export type Settings = {
	scoring: Scoring.Mode,
	length: number,
	topic: string,
	seconds: number?, -- room round timer; solo runs use Config.RoundSeconds
}

local RunSettings = {
	Lengths = { 7, 10, 15, 20, 0 },
	RoomLengths = { 5, 7, 10, 15, 25, 50 },
	MinSeconds = 10,
	MaxSeconds = 60,
}

function RunSettings.defaults(): Settings
	return { scoring = "Crowd", length = 7, topic = "All" }
end

function RunSettings.read(value: any): Settings?
	if type(value) ~= "table" then
		return nil
	end
	local scoring, length, topic, seconds = value.scoring, value.length, value.topic, value.seconds
	if
		(scoring ~= "Crowd" and scoring ~= "Rare")
		or type(length) ~= "number"
		or (not table.find(RunSettings.Lengths, length) and not table.find(RunSettings.RoomLengths, length))
		or type(topic) ~= "string"
		or #topic > 24
		or not Topics.Labels[topic]
	then
		return nil
	end
	if seconds ~= nil then
		if type(seconds) ~= "number" or seconds ~= seconds then
			return nil
		end
		seconds = math.clamp(math.floor(seconds), RunSettings.MinSeconds, RunSettings.MaxSeconds)
	end
	return { scoring = scoring, length = length, topic = topic, seconds = seconds }
end

return RunSettings

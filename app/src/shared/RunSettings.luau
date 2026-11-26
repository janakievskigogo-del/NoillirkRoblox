--!strict

local Topics = require(script.Parent.Topics)
local Scoring = require(script.Parent.Scoring)

export type Settings = {
	scoring: Scoring.Mode,
	length: number,
	format: "SkyClimb" | "Unlimited",
	topic: string,
}

local RunSettings = {}

function RunSettings.defaults(): Settings
	return { scoring = "Crowd", length = 10, format = "SkyClimb", topic = "All" }
end

function RunSettings.read(value: any): Settings?
	if type(value) ~= "table" then
		return nil
	end
	local scoring, length, format, topic = value.scoring, value.length, value.format, value.topic
	if
		(scoring ~= "Crowd" and scoring ~= "Rare")
		or (length ~= 10 and length ~= 20 and length ~= 0)
		or (format ~= "SkyClimb" and format ~= "Unlimited")
		or type(topic) ~= "string"
		or #topic > 24
		or not Topics.Labels[topic]
	then
		return nil
	end
	return { scoring = scoring, length = length, format = format, topic = topic }
end

return RunSettings

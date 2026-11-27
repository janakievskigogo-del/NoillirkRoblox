--!strict

local Topics = require(script.Parent.Topics)
local Scoring = require(script.Parent.Scoring)

export type Settings = {
	scoring: Scoring.Mode,
	length: number,
	topic: string,
}

local RunSettings = { Lengths = { 7, 10, 15, 20, 0 } }

function RunSettings.defaults(): Settings
	return { scoring = "Crowd", length = 10, topic = "All" }
end

function RunSettings.read(value: any): Settings?
	if type(value) ~= "table" then
		return nil
	end
	local scoring, length, topic = value.scoring, value.length, value.topic
	if
		(scoring ~= "Crowd" and scoring ~= "Rare")
		or type(length) ~= "number"
		or not table.find(RunSettings.Lengths, length)
		or type(topic) ~= "string"
		or #topic > 24
		or not Topics.Labels[topic]
	then
		return nil
	end
	return { scoring = scoring, length = length, topic = topic }
end

return RunSettings

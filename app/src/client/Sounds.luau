--!strict
-- Noillirk sounds: only sounds bundled with the Roblox client, so nothing fails to load.

local SoundService = game:GetService("SoundService")

local IDS: { [string]: string } = {
	click = "rbxasset://sounds/button.wav",
	tick = "rbxasset://sounds/button.wav",
	submit = "rbxasset://sounds/electronicpingshort.wav",
	pop = "rbxasset://sounds/snap.mp3",
	whoosh = "rbxasset://sounds/swoosh.wav",
	sting = "rbxasset://sounds/electronicpingshort.wav",
}

local folder = Instance.new("Folder")
folder.Name = "NoillirkSounds"
folder.Parent = SoundService

local sounds: { [string]: Sound } = {}
for name, id in IDS do
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = id
	sound.Volume = 0.5
	if name == "sting" then
		-- True Noillirk celebration: a brighter, louder ping than the submit chime.
		sound.PlaybackSpeed, sound.Volume = 1.5, 0.8
	end
	sound.Parent = folder
	sounds[name] = sound
end

local Sounds = {}
local enabled = true

function Sounds.setEnabled(value: boolean)
	enabled = value
	if not enabled then
		for _, sound in sounds do
			sound:Stop()
		end
	end
end

function Sounds.play(name: string)
	local sound = sounds[name]
	if sound and enabled then
		sound:Play()
	end
end

return Sounds

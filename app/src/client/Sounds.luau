--!strict
-- Noillirk sounds: only sounds bundled with the Roblox client, so nothing fails to load.

local SoundService = game:GetService("SoundService")

local IDS: { [string]: string } = {
	click = "rbxasset://sounds/button.wav",
	submit = "rbxasset://sounds/electronicpingshort.wav",
	pop = "rbxasset://sounds/snap.mp3",
	whoosh = "rbxasset://sounds/swoosh.wav",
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
	sound.Parent = folder
	sounds[name] = sound
end

-- Session preferences live here so rebuilding the HUD preserves the toggles.
-- Music has no playback until a bundled looping track is available.
local Sounds = { enabled = true, musicEnabled = true }

function Sounds.toggleMusic()
	Sounds.musicEnabled = not Sounds.musicEnabled
end

function Sounds.play(name: string)
	local sound = sounds[name]
	if sound and Sounds.enabled then
		SoundService:PlayLocalSound(sound)
	end
end

return Sounds

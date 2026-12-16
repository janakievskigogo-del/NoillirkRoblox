--!strict
-- Noillirk sounds are created once and reused.

local SoundService = game:GetService("SoundService")

type Spec = { id: string, volume: number?, speed: number? }
local IDS: { [string]: Spec } = {
	click = { id = "rbxasset://sounds/button.wav" },
	tick = { id = "rbxasset://sounds/button.wav" },
	submit = { id = "rbxasset://sounds/electronicpingshort.wav" },
	pop = { id = "rbxasset://sounds/snap.mp3" },
	whoosh = { id = "rbxasset://sounds/swoosh.wav" },
	-- True Noillirk celebration: a brighter, louder ping than the submit chime.
	sting = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.8, speed = 1.5 },
	-- Shop shelf cards: a short, high 16-bit ding.
	chime = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.35, speed = 2.2 },
}

local folder = Instance.new("Folder")
folder.Name = "NoillirkSounds"
folder.Parent = SoundService

local sounds: { [string]: Sound } = {}
for name, spec in IDS do
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = spec.id
	sound.Volume = spec.volume or 0.5
	sound.PlaybackSpeed = spec.speed or 1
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

-- Silences a cue that is still ringing (for example when the player leaves mid-ascent).
function Sounds.stop(name: string)
	local sound = sounds[name]
	if sound then
		sound:Stop()
	end
end

return Sounds

--!strict
-- Every sound the client asks for is in the list with its file, and the engine keeps its promises: one sound per press,
-- the bigger moment wins, loops end, a muted slider is silent, and sounds without an id fall back or stay quiet.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local clock = 0
local deferred: { () -> () } = {}
local beat: ((number) -> ())? = nil
local sounds: { any } = {}
local function sound(): any
	local self: any =
		{ IsPlaying = false, Looped = false, Volume = 0.5, TimePosition = 0, TimeLength = 2, plays = 0 }
	function self.Play(s)
		s.IsPlaying = true
		s.plays += 1
	end
	function self.Stop(s)
		s.IsPlaying = false
	end
	function self.Destroy(s)
		s.IsPlaying, s.gone = false, true
	end
	table.insert(sounds, self)
	return self
end

-- blank: as if nothing had been uploaded.
local function load(studio: boolean, blank: boolean): (any, any)
	table.clear(sounds)
	table.clear(deferred)
	beat = nil
	local env: any
	env = setmetatable({
		Instance = { new = sound },
		Enum = { AssetFetchStatus = { Success = "ok" } },
		os = {
			clock = function()
				return clock
			end,
		},
		task = {
			spawn = function(run)
				run()
			end,
			delay = function(_, run)
				run()
			end,
			defer = function(run)
				table.insert(deferred, run)
			end,
		},
		game = {
			GetService = function(_, name)
				if name == "RunService" then
					return {
						IsStudio = function()
							return studio
						end,
						Heartbeat = {
							Connect = function(_, run)
								beat = run
								return {
									Disconnect = function()
										beat = nil
									end,
								}
							end,
						},
					}
				elseif name == "ContentProvider" then
					return {
						PreloadAsync = function(_, _, report)
							report("", "ok")
						end,
					}
				end
				return {}
			end,
		},
		script = { Parent = { SoundList = "list" } },
	}, { __index = getfenv(0) } :: any)
	local list = luau.load(fs.readFile("src/client/SoundList.luau"), { environment = env })() :: any
	for _, cue in list do
		cue.id = if blank and cue.id then 0 else cue.id
	end
	env.require = function()
		return list
	end
	local engine =
		luau.load(fs.readFile("src/client/Sounds.luau"), { debugName = "Sounds", environment = env })() :: any
	return engine, list
end
local function flush()
	local runs = table.clone(deferred)
	table.clear(deferred)
	for _, run in runs do
		run()
	end
end
local function playing(): { string }
	local names = {}
	for _, s in sounds do
		if s.IsPlaying then
			table.insert(names, s.Name)
		end
	end
	table.sort(names)
	return names
end
local function hush()
	for _, s in sounds do
		s.IsPlaying = false
	end
	clock += 10
end
local function only(name: string, why: string)
	local names = playing()
	assert(#names == 1 and names[1] == name, `{why}: {table.concat(names, ", ")}`)
	hush()
end

-- The list and the files.
local Sounds, List = load(true, true)
local files: { [string]: boolean } = {}
for _, folder in fs.readDir("assets/sounds") do
	for _, file in fs.readDir("assets/sounds/" .. folder) do
		files[file] = true
	end
end
local source = fs.readFile("src/client/SoundList.luau")
for name, cue in List do
	local file = cue.as or name
	assert(List[file] and not List[file].as, name .. " borrows a sound that is not there")
	-- The ids are taken out for this run, so they are read from the file.
	local library = name:find("^emote_") and source:find(`\n\t{file} = \{[^\n]-id = %d%d%d+`)
	assert(files[`{file}.{if List[file].ogg then "ogg" else "mp3"}`] or library, name .. " has no file")
	-- A library file can be quiet in itself; Roblox goes up to 10.
	local most = if library then 10 else 1
	assert(cue.volume > 0 and cue.volume <= most, `{name} has a volume outside 0 to {most}`)
end

-- Every name in the code is in the list.
local used = 0
local function scan(path: string)
	for _, entry in fs.readDir(path) do
		local full = `{path}/{entry}`
		if fs.isDir(full) then
			scan(full)
		elseif entry:find("%.luau$") and entry ~= "AtlasPixels.luau" then
			local source = fs.readFile(full)
			for _, pattern in
				{
					'Sounds%.%a+%(\n?%s*"([%w_]+)"',
					'Cue = "([%w_]+)"',
					'"(ui_[%w_]+)"',
					'"(biome_[%w_]+)"',
					'"(wind_[%w_]+)"',
					'"(mascot_[%w_]+)"',
				}
			do
				for name in source:gmatch(pattern) do
					assert(name == "none" or List[name], `{full} asks for {name}`)
					used += 1
				end
			end
		end
	end
end
scan("src/client")
assert(used > 80, "The scan found the client's sounds")
for _, tier in { "Grounded", "Treetop", "Kite", "Cloud Nine", "Jet Stream", "Sky High", "True Noillirk" } do
	assert(List["tier_" .. tier:lower():gsub(" ", "_")], tier .. " has a sound")
end
local config = fs.readFile("src/shared/Config.luau")
local pets, emotes = 0, 0
local dips = 0
Sounds.overMusic = function(seconds)
	assert(seconds > 0 and seconds <= 2, "The music steps back for as long as the sound")
	dips += 1
end
for id in config:match("\n\tEmotes = {(.-)\n\t}"):gmatch('id = "(%w+)"') do
	emotes += 1
	Sounds.emote(id, true)
	assert(#playing() == 1, id .. " emote is silent")
	hush()
end
for id in config:match("\n\tMascots = {(.-)\n\t}"):gmatch('id = "(%w+)"') do
	pets += 1
	assert(Sounds.voice(id), id .. " has no voice")
	assert(#playing() == 1, id .. " is silent")
	hush()
end
assert(dips >= emotes, "The music steps back for every emote")
Sounds.overMusic = function() end
assert(emotes == 13 and pets == 39, `Checked {emotes} emotes and {pets} pets`)

-- One sound per press.
Sounds.press(nil)
assert(#playing() == 0, "A press waits for its action")
flush()
only("ui_click", "A plain button clicks")
Sounds.press(nil)
Sounds.instead("ui_modal_close")
Sounds.instead("ui_modal_open")
flush()
only("ui_modal_open", "Opening a window replaces the click")
Sounds.press("ui_primary_btn")
Sounds.instead("ui_modal_open")
flush()
only("ui_primary_btn", "A button's own sound stays")
Sounds.press(nil)
Sounds.play("answer_submit")
flush()
only("answer_submit", "The action's sound replaces the click")
Sounds.instead("ui_modal_open")
flush()
assert(#playing() == 0, "Windows that open by themselves are quiet")

-- The bigger moment wins, in either order.
Sounds.play("new_zone_banner")
Sounds.play("milestone_bell")
only("milestone_bell", "The bell beats the new zone")
Sounds.play("moon_gate")
Sounds.play("tier_kite")
only("moon_gate", "The Moon Gate beats the tier")

-- Loops rise, swap and end; a zone's background is unloaded.
local function run(seconds: number)
	for _ = 1, math.ceil(seconds / 0.05) do
		if beat then
			beat(0.05)
		end
	end
end
Sounds.bed("biome_fernhollow")
run(2.2)
Sounds.bed("biome_cloudharbor")
run(1)
assert(#playing() == 2, "Zones crossfade")
run(1.5)
assert(#playing() == 1 and playing()[1] == "biome_cloudharbor", "The old zone is gone")
Sounds.loop("wind_lvl_5", 1, 0.1)
run(0.3)
assert(#playing() == 2, "The wind joins the background")
Sounds.loop("wind_lvl_5", 0, 0.1)
run(0.3)
assert(#playing() == 1, "The wind ends")
Sounds.volume(0)
run(0.1)
Sounds.play("ui_click")
assert(#playing() == 0, "A muted slider is silent")
Sounds.volume(1)
run(0.1)
assert(#playing() == 1, "The background comes back")
Sounds.bed(nil)
run(2.2)
assert(#playing() == 0 and beat == nil, "Nothing is left running")

-- Rare sights: once per question, only in a climb.
Sounds.spot("spot_airliner")
assert(#playing() == 0, "The lobby does not announce airliners")
Sounds.turn(true)
Sounds.spot("spot_airliner")
only("spot_airliner", "The first airliner is heard")
Sounds.spot("spot_airliner")
assert(#playing() == 0, "The second one is not")
Sounds.turn(true, true)
Sounds.spot("spot_airliner")
Sounds.bell()
assert(#playing() == 0, "Noillirk Prime climbs in silence")
Sounds.turn(false)
Sounds.bell()
only("milestone_bell", "The bells come back afterwards")

-- The live game before the upload: the old sounds, and quiet where there was none.
Sounds, List = load(false, true)
Sounds.play("ui_modal_open")
only("click", "A missing file keeps the old click")
Sounds.play("tier_true_noillirk")
only("sting", "The old celebration stays")
Sounds.play("tier_kite")
Sounds.play("wind_lvl_5")
assert(#playing() == 0 and not Sounds.voice("Owl"), "New sounds without an id are quiet")
Sounds.bed("biome_fernhollow")
run(1)
assert(#playing() == 0, "So are the backgrounds")

-- The live game today: an uploaded sound plays its own asset, and a pet without one says so and stays quiet.
Sounds, List = load(false, false)
local seen: { [number]: string } = {}
for name, cue in List do
	if cue.id and cue.id ~= 0 then
		assert(not seen[cue.id], `{name} and {seen[cue.id]} share an id`)
		seen[cue.id] = name
		Sounds.play(name)
		local names = playing()
		assert(#names == 1 and names[1] == name, name .. " does not play")
		for _, s in sounds do
			assert(not s.IsPlaying or s.SoundId == `rbxassetid://{cue.id}`, name .. " plays another asset")
		end
		hush()
	elseif name:find("^mascot_") then
		Sounds.play(name)
		assert(#playing() == 0, name .. " has no id but plays")
	end
end
for id in config:match("\n\tMascots = {(.-)\n\t}"):gmatch('id = "(%w+)"') do
	assert(Sounds.voice(id) == (#playing() == 1), id .. " says it spoke but did not")
	hush()
end
print("Sound list, presses, big moments, loops, mute, sights, fallbacks and uploaded ids passed")

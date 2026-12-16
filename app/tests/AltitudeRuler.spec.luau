--!strict
-- lune run tests/AltitudeRuler.spec
-- The altitude ruler floats on the open sky: no panel behind it or its header, an ivory spine and ticks in a
-- #0F172A outline, ivory / gold labels with a 2 px #0F172A UIStroke, no meter dots anywhere, and the local
-- climber's 2x pixel pet centred on the spine with the gold altitude pill to its right, on both ruler widths.

local fs = require("@lune/fs")
local luau = require("@lune/luau")

local RulerPlacement =
	luau.load(fs.readFile("src/client/RulerPlacement.luau"), { debugName = "RulerPlacement" })()
local PetMarkers = luau.load(fs.readFile("src/client/PetMarkers.luau"), { debugName = "PetMarkers" })()
local source = fs.readFile("src/client/AltitudeBar.luau")

local narrowWidth, wideWidth = source:match("return if viewportWidth < %d+ then (%d+) else (%d+)")
assert(narrowWidth, "AltitudeBar.width keeps its narrow / wide rule")
local PET = PetMarkers.size * PetMarkers.scale
assert(PET >= 28 and PET <= 32, `The local pet marker is 28-32 px ({PET})`)

-- RobotoMono advances 0.6 em per character: "100,000m" at the readout's smallest size must fit the pill.
local MONO_ADVANCE = 0.6
local READOUT_MIN, READOUT_MAX = source:match("local READOUT_MIN, READOUT_MAX = (%d+), (%d+)")
assert(
	tonumber(READOUT_MIN) == 8 and tonumber(READOUT_MAX) == 13,
	"The pill readout steps between 8 and 13 px"
)

for _, width in { tonumber(narrowWidth) :: number, tonumber(wideWidth) :: number } do
	local g = RulerPlacement.geometry(width, PET)
	local label = `{width} px ruler`
	local spineCentre = g.spineX + g.spineWidth / 2
	assert(g.spineWidth == 3, `{label}: the spine is 3 px`)
	assert(g.spineOutline >= 1.5 and g.spineOutline <= 2, `{label}: the spine's navy outline is 1.5-2 px`)
	assert(math.abs(g.petCenter - spineCentre) <= 0.5, `{label}: the pet is centred on the spine`)
	assert(g.petCenter - g.petSize / 2 >= 0, `{label}: the pet stays inside the ruler`)
	assert(g.spineX - g.spineOutline >= 0, `{label}: the spine's outline stays inside the ruler`)
	assert(g.pillX - g.pillStroke >= g.petCenter + g.petSize / 2, `{label}: the pill sits right of the pet`)
	assert(g.pillX + g.pillWidth + g.pillStroke <= width, `{label}: the pill stays inside the ruler`)
	local widest = #"100,000m" * READOUT_MIN * MONO_ADVANCE
	assert(
		widest <= g.pillWidth - 2,
		`{label}: "100,000m" fits the pill on one line ({widest} <= {g.pillWidth - 2})`
	)
	assert(g.tickX == g.spineX + g.spineWidth, `{label}: ticks join the spine`)
	assert(g.labelX > g.tickX + g.rungLength + 1, `{label}: labels clear the ticks and rungs`)
	assert(g.spineTop > g.header, `{label}: the spine starts below the header`)
	for _, key in { "spineX", "spineTop", "petCenter", "pillX", "pillWidth", "tickX", "labelX" } do
		local v = g[key]
		assert(math.floor(v) == v, `{label}: {key} is a whole pixel ({v})`)
	end
end

-- The look, checked against the source.
assert(not source:find("Screen.panel", 1, true), "No panel (black box) behind the ruler")
assert(not source:find("PanelDeep", 1, true), "No dark backdrop colour behind the ruler or its header")
assert(not source:find("ClimberDot", 1, true) and not source:find("DOT_SIZE", 1, true), "No meter dots")
assert(not source:find("Ui.corner(DOT", 1, true), "No round dots on the spine")
assert(source:find('Color3.fromHex("#0F172A")', 1, true), "Outlines are midnight navy #0F172A")
assert(source:find('Color3.fromHex("#FFFDF7")', 1, true), "Marks are warm ivory #FFFDF7")
assert(source:find('Color3.fromHex("#FACC15")', 1, true), "Gold is #FACC15")
assert(source:find("local TEXT_STROKE = 2", 1, true), "Labels carry a 2 px navy UIStroke")
assert(source:find('pixelPet("PetMarker", PET_SCALE', 1, true), "The local pet is drawn at PetMarkers.scale")
assert(source:find("UDim2.fromOffset(G.petCenter, half", 1, true), "The pet rides the spine's centre")
assert(source:find("readout.TextWrapped = false", 1, true), "The pill readout stays on one line")
-- Milestone-only labels: plain ticks carry no text; the seven biome / gate milestones are the only labels.
local Landmarks = luau.load(fs.readFile("src/shared/Landmarks.luau"), { debugName = "Landmarks" })()
local MILESTONES = {
	{ 500, "Village" },
	{ 1000, "Foothills" },
	{ 5000, "Frostspire" },
	{ 10000, "Stormreach" },
	{ 25000, "Stratoveil" },
	{ 50000, "Starfall" },
	{ 100000, "Moon Gate" },
}
assert(#Landmarks == #MILESTONES, "Exactly the seven ruler milestones")
for i, want in MILESTONES do
	local landmark = Landmarks[i]
	assert(
		landmark.height == want[1] and landmark.name == want[2],
		`Milestone {i} is {want[1]}m · {want[2]}`
	)
	assert(landmark.bonus > 0 and landmark.bonus % 25 == 0, `{want[2]} credits a small Feather bonus`)
end
assert(not source:find('markLabel("", IVORY', 1, true), "Plain ticks have no label pool")
assert(not source:find("tick.label", 1, true), "Plain ticks never show text")
assert(source:find('Screen.format(landmark.height) .. "m"', 1, true), "Each milestone shows its metres")
assert(source:find("markLabel(landmark.name, GOLD", 1, true), "Each milestone shows its name in gold")
-- Crossing a credited milestone flashes it and pops the credited Feathers (pooled; never built per frame).
assert(source:find("bonus = function(", 1, true), "The ruler takes the server-credited milestone bonuses")
assert(source:find('Name = "MilestonePop"', 1, true), "Feather pops are pooled")

-- Pooled: the per-frame update never creates instances.
local update = source:match("\t\tupdate = function%(altitude: number%)(.-)\n\t\tdestroy = function")
assert(update, "AltitudeBar has an update function")
assert(not update:find("Instance.new", 1, true), "update never calls Instance.new")
assert(
	not update:find("Screen.frame", 1, true) and not update:find("Screen.label", 1, true),
	"update builds nothing"
)

print(
	`AltitudeRuler passed: floating ruler geometry at {narrowWidth} and {wideWidth} px with a {PET} px pet on the line`
)

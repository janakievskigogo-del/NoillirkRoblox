--!strict
-- lune run tests/RulerPlacement.spec
-- While Roblox's Captures toolbar is showing, the altitude ruler (and the side-by-side players panel beside it)
-- never overlaps it and stays inside the safe area. The ruler takes whichever side (right, shifted past the
-- toolbar, or mirrored to the left edge) leaves the round's prompt card wider, and on real device viewports the
-- card keeps its usable width. With Captures off the layout is unchanged.

local fs = require("@lune/fs")
local luau = require("@lune/luau")

local RulerPlacement =
	luau.load(fs.readFile("src/client/RulerPlacement.luau"), { debugName = "RulerPlacement" })()

-- The ruler's width rule, read from AltitudeBar so the two cannot drift apart.
local altitudeSource = fs.readFile("src/client/AltitudeBar.luau")
local cutoff, narrowWidth, wideWidth =
	altitudeSource:match("return if viewportWidth < (%d+) then (%d+) else (%d+)")
assert(cutoff, "AltitudeBar.width keeps its narrow / wide rule")
local function rulerWidth(width: number): number
	return if width < tonumber(cutoff) :: number
		then tonumber(narrowWidth) :: number
		else tonumber(wideWidth) :: number
end

-- The real Round.promptHorizontal, lifted out of Round.luau, to check the placement against the real card.
local roundSource = fs.readFile("src/client/Screens/Round.luau")
local promptSource = roundSource:match("(function Round%.promptHorizontal.-\nend)\n")
assert(promptSource, "Round.promptHorizontal is still a top-level function")
local outset = tonumber(fs.readFile("src/client/PromptFrame.luau"):match("outset = (%d+)"))
assert(outset, "PromptFrame.outset is readable")
local Round = luau.load(`local FRAME_PADDING = {outset}\nlocal Round = \{\}\n{promptSource}\nreturn Round`, {
	debugName = "Round.promptHorizontal",
})()

-- init.client: the side-by-side players panel sits 102 px left of the ruler's right offset (1080 px and up).
local initSource = fs.readFile("src/client/init.client.luau")
assert(
	initSource:find("width - (if compactPlayers then right else rulerRight + 102) - panelW", 1, true),
	"init.client places the players panel beside the ruler's right offset"
)
assert(
	initSource:find("rulerPlace.reserve,", 1, true),
	"init.client reserves the ruler's placement for the card"
)

-- Measured in Studio: the toolbar sits 1356-1400 on a 1466 px desktop and 264-308 on a 374 px portrait phone.
local x0, x1 = RulerPlacement.captureSpan(1466)
assert(x0 == 1356 and x1 == 1400, `Desktop toolbar footprint is 1356-1400 ({x0}-{x1})`)
x0, x1 = RulerPlacement.captureSpan(374)
assert(x0 == 264 and x1 == 308, `Portrait phone toolbar footprint is 264-308 ({x0}-{x1})`)

type Layout = { card: number, rulerX0: number, rulerX1: number, panelX: number?, panelW: number }

-- Everything init.client and Round lay out for one placement.
local function lay(width: number, left: number, right: number, players: boolean, place: any): Layout
	local wide = rulerWidth(width)
	local panelW = math.min(250, math.max(180, width * 0.28))
	local rulerX0 = if place.side == "Right" then width - place.offset - wide else place.offset
	local rulerRight = if place.side == "Right" then place.offset else right
	local panelX = if players then math.max(left, width - rulerRight - 102 - panelW) else nil
	local _, card = Round.promptHorizontal(width, left, right + place.reserve, panelX)
	return { card = card, rulerX0 = rulerX0, rulerX1 = rulerX0 + wide, panelX = panelX, panelW = panelW }
end

local function check(width: number, left: number, right: number, players: boolean): (Layout, Layout)
	local wide = rulerWidth(width)
	local panelW = math.min(250, math.max(180, width * 0.28))
	local extra = if players then panelW + 10 else 0
	local label = `{width} px, insets {left}/{right}{if players then ", players panel" else ""}`

	-- Captures off: exactly the layout from before.
	local off = RulerPlacement.place(width, left, right, wide, false, extra)
	assert(
		off.side == "Right" and off.offset == right and off.reserve == wide,
		`{label}: unchanged with Captures off`
	)
	local before = lay(width, left, right, players, off)

	local place = RulerPlacement.place(width, left, right, wide, true, extra)
	local now = lay(width, left, right, players, place)
	local captureX0, captureX1 = RulerPlacement.captureSpan(width)
	assert(
		now.rulerX1 <= captureX0 or now.rulerX0 >= captureX1,
		`{label}: ruler {now.rulerX0}-{now.rulerX1} clears the toolbar {captureX0}-{captureX1}`
	)
	assert(now.rulerX0 >= left and now.rulerX1 <= width - right, `{label}: ruler stays inside the safe area`)

	-- The other side, for comparison: the chosen one is never the worse of the two, unless it already keeps
	-- the card usable (then the ruler stays on the right, where players expect it).
	local shifted = math.max(right, RulerPlacement.CAPTURE_INNER + RulerPlacement.GAP)
	local other = if place.side == "Right"
		then { side = "Left", offset = left, reserve = math.max(0, left + wide - right) }
		else { side = "Right", offset = shifted, reserve = wide + shifted - right }
	local alt = lay(width, left, right, players, other)
	assert(
		now.card >= alt.card or now.card >= math.min(before.card, RulerPlacement.CARD_MIN),
		`{label}: {place.side} card {now.card} is no worse than {other.side} card {alt.card}`
	)

	if place.side == "Left" then
		-- The card is centred with symmetric margins, so its frame clears a ruler on the left edge.
		local cardX0 = width / 2 - now.card / 2 - (outset :: number)
		assert(
			cardX0 >= now.rulerX1 - 0.5,
			`{label}: card frame ({cardX0}) clears the left ruler ({now.rulerX1})`
		)
	end
	if now.panelX then
		local panelX1 = now.panelX + now.panelW
		assert(panelX1 <= captureX0, `{label}: players panel ({now.panelX}-{panelX1}) clears the toolbar`)
		if place.side == "Right" then
			assert(panelX1 <= now.rulerX0, `{label}: players panel ends before the ruler`)
		end
	end
	return before, now
end

-- Every width against every inset pair, solo and (from 1080 px, Round.sideBySide) with the players panel.
local WIDTHS = { 320, 360, 374, 375, 390, 414, 440, 568, 640, 667, 736, 780, 812, 844, 896, 926, 956 }
for _, width in { 1024, 1080, 1180, 1280, 1366, 1440, 1466, 1920, 2560 } do
	table.insert(WIDTHS, width)
end
local INSETS = { { 12, 12 }, { 44, 44 }, { 12, 47 }, { 59, 12 } }
local checked = 0
for _, width in WIDTHS do
	for _, inset in INSETS do
		for _, players in { false, true } do
			if players and width < 1080 then
				continue
			end
			check(width, inset[1], inset[2], players)
			checked += 1
		end
	end
end

-- Real viewports (GetGuiInset side insets, floored at 12): the card keeps its usable width on every one.
local DEVICES = {
	{ "iPhone 7 portrait", 375, 12, 12 },
	{ "iPhone 7 portrait (Studio sim)", 374, 12, 12 },
	{ "Galaxy A16 portrait", 360, 12, 12 },
	{ "iPhone 16 Pro Max portrait", 440, 12, 12 },
	{ "iPhone 7 landscape", 667, 12, 12 },
	{ "iPhone 8 Plus landscape", 736, 12, 12 },
	{ "Galaxy S25 Ultra landscape", 780, 12, 12 },
	{ "iPhone X landscape", 812, 44, 44 },
	{ "iPhone 13 landscape", 844, 47, 47 },
	{ "iPhone 13 Pro Max landscape", 926, 47, 47 },
	{ "iPhone 16 Pro Max landscape", 956, 62, 62 },
	{ "iPad 6th gen", 1024, 12, 12 },
	{ "Average Windows", 1366, 12, 12 },
	{ "Studio desktop", 1466, 12, 12 },
	{ "HD 1080", 1920, 12, 12 },
}
for _, device in DEVICES do
	local name, width, left, right = device[1], device[2], device[3], device[4]
	for _, players in { false, true } do
		if players and width < 1080 then
			continue
		end
		local before, now = check(width, left, right, players)
		assert(
			now.card >= math.min(before.card, RulerPlacement.CARD_MIN),
			`{name}{if players then " (players panel)" else ""}: card keeps a usable width ({before.card} -> {now.card})`
		)
	end
end

-- The two screens this was verified on in Studio.
local desktop = RulerPlacement.place(1466, 12, 12, 98, true, 0)
assert(desktop.side == "Right" and desktop.offset == 116, "1466 px desktop: ruler stays right, 116 px in")
local phone = RulerPlacement.place(374, 12, 12, 78, true, 0)
assert(phone.side == "Left" and phone.offset == 12, "374 px phone: ruler mirrors to the left edge")
local landscape = RulerPlacement.place(844, 47, 47, 98, true, 0)
assert(landscape.side == "Right", "844 px landscape phone: ruler stays right")

print(`RulerPlacement: {checked} layouts and {#DEVICES} devices clear the Captures toolbar`)

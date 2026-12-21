--!strict
-- Where the altitude ruler sits so Roblox's Captures toolbar never covers it.
--
-- While Captures is enabled, Roblox shows its record / screenshot / gallery toolbar (CoreGui, 44 x 160) on the
-- right side of the screen, vertically centred, with its left side 110 px and its right side 66 px in from the
-- right edge, on desktop and phones alike. Game scripts cannot read CoreGui, so this models that footprint. The
-- ruler always runs through the middle of the screen, so on the right it has to sit fully left of the toolbar.
-- It does that whenever the round's prompt card keeps a usable width; on narrow screens (portrait phones),
-- where the shift would crush the card, the ruler moves to the left edge instead, where the card's symmetric
-- margins already leave it room, so the card keeps exactly the width it had.

local RulerPlacement = {}

RulerPlacement.CAPTURE_INNER = 110 -- the toolbar's left side, measured in from the right edge of the screen
RulerPlacement.CAPTURE_OUTER = 66 -- its right side
RulerPlacement.GAP = 6
-- Round.promptHorizontal: the card prefers 45% of the width (300-560 px) inside PromptFrame.outset padding.
RulerPlacement.CARD_MIN = 300
local PROMPT_PAD = 24

export type Placement = {
	side: "Right" | "Left",
	offset: number, -- distance from that side's screen edge to the ruler
	reserve: number, -- width kept clear for the ruler past the right inset (Round.layout's rulerWidth)
}

-- The prompt card width Round.promptHorizontal gives when `reserved` px are kept clear on the right.
function RulerPlacement.cardWidth(viewportWidth: number, left: number, reserved: number): number
	local preferred = math.clamp(viewportWidth * 0.45, RulerPlacement.CARD_MIN, 560)
	local margin = math.max(left, reserved) + PROMPT_PAD
	return math.max(1, math.floor(math.min(preferred, viewportWidth - 2 * margin)))
end

-- `extra` is any further width the card keeps clear past the ruler (the side-by-side players panel).
function RulerPlacement.place(
	viewportWidth: number,
	left: number,
	right: number,
	rulerWidth: number,
	captures: boolean,
	extra: number?
): Placement
	if not captures then
		return { side = "Right", offset = right, reserve = rulerWidth }
	end
	local beyond = extra or 0
	local shifted = math.max(right, RulerPlacement.CAPTURE_INNER + RulerPlacement.GAP)
	local before = RulerPlacement.cardWidth(viewportWidth, left, right + rulerWidth + beyond)
	local after = RulerPlacement.cardWidth(viewportWidth, left, shifted + rulerWidth + beyond)
	local mirrored = math.max(0, left + rulerWidth - right)
	local leftCard = RulerPlacement.cardWidth(
		viewportWidth,
		left,
		math.max(left + rulerWidth, right + rulerWidth + beyond)
	)
	if after >= math.min(before, RulerPlacement.CARD_MIN) or after >= leftCard then
		return { side = "Right", offset = shifted, reserve = rulerWidth + shifted - right }
	end
	-- Mirrored to the left edge: the card's margins stay symmetric, so it clears the ruler there.
	return { side = "Left", offset = left, reserve = mirrored }
end

-- The toolbar's horizontal span on screen (x0, x1) for a viewport width, for checks and tests.
function RulerPlacement.captureSpan(viewportWidth: number): (number, number)
	return viewportWidth - RulerPlacement.CAPTURE_INNER, viewportWidth - RulerPlacement.CAPTURE_OUTER
end

-- The floating ruler's own geometry, in whole px from its left edge (no panel behind it). A 3 px ivory spine in a
-- 2 px navy outline runs below the next-landmark header; the local climber's pet (petSize px square) is centred
-- on the spine as the altitude marker, the gold pill sits to the pet's right, and ticks, landmark rungs and
-- their labels extend to the right of the spine. Widths that depend on the ruler's width (the pill) fill it.
export type Geometry = {
	header: number, -- height of the next-landmark header (name + distance), text only
	spineX: number, -- left edge of the spine's ivory fill
	spineWidth: number,
	spineOutline: number, -- navy outline around the spine
	spineTop: number,
	petCenter: number, -- the pet marker's centre x (AnchorPoint 0.5, 0.5)
	petSize: number,
	pillX: number,
	pillWidth: number,
	pillHeight: number,
	pillStroke: number,
	tickX: number, -- where tick and rung fills start (they cover the spine's right outline, so they join it)
	majorLength: number,
	minorLength: number,
	rungLength: number,
	labelX: number,
}

function RulerPlacement.geometry(rulerWidth: number, petSize: number): Geometry
	local half = petSize // 2
	local spineWidth = 3
	local spineX = half - spineWidth // 2
	local tickX = spineX + spineWidth
	local pillStroke = 2
	local pillX = petSize + pillStroke
	local header = 30
	return {
		header = header,
		spineX = spineX,
		spineWidth = spineWidth,
		spineOutline = 2,
		spineTop = header + 4,
		petCenter = half,
		petSize = petSize,
		pillX = pillX,
		pillWidth = rulerWidth - pillX - pillStroke,
		pillHeight = 22,
		pillStroke = pillStroke,
		tickX = tickX,
		majorLength = 8,
		minorLength = 4,
		rungLength = 10,
		labelX = tickX + 13,
	}
end

return RulerPlacement

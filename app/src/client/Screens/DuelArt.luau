--!strict
local Shared = game:GetService("ReplicatedStorage").Shared
local Theme = require(Shared.Theme)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)
local Badge = require(script.Parent.RankBadge)
local hex = Color3.fromHex
local Art = {
	gold = hex("F5C642"),
	cream = hex("FAF5E8"),
	muted = hex("ADA793"),
	cyan = hex("5CE1E6"),
	pink = hex("FF8AAC"),
}
local offset = UDim2.fromOffset
function Art.rect(node: GuiObject, x: number, y: number, w: number, h: number)
	node.Position = offset(x, y)
	node.Size = offset(w, h)
end
function Art.box(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3?,
	radius: number?,
	edge: Color3?
)
	local node = Screen.frame(parent, { Name = name })
	Art.rect(node, x, y, w, h)
	if color then
		node.BackgroundColor3 = color
		node.BackgroundTransparency = 0
	end
	if radius then
		Ui.corner(radius).Parent = node
	end
	if edge then
		Ui.stroke(edge, 2).Parent = node
	end
	return node
end
function Art.text(
	parent: Instance,
	value: string,
	x: number,
	y: number,
	w: number,
	h: number,
	size: number,
	color: Color3?,
	font: Enum.Font?,
	align: Enum.TextXAlignment?
)
	local t = Screen.label(parent, value, {
		Position = offset(x, y),
		Size = offset(w, h),
		MaxTextSize = size,
		Font = font or Theme.BodyBold,
		TextColor3 = color or Art.cream,
		TextXAlignment = align or Enum.TextXAlignment.Center,
	})
	return t
end
function Art.name(t: TextLabel, size: number)
	t.TextScaled = false
	t.TextWrapped = false
	t.TextSize = size
	t.TextTruncate = Enum.TextTruncate.AtEnd
end
function Art.badge(parent: Instance, i: number?, x: number, y: number, size: number)
	local root, set = Badge.create(parent)
	root.Position = offset(x, y)
	root.Size = offset(size, size)
	set(i)
	return root
end
function Art.display(row: any, other: any)
	if not row then
		return "Opponent"
	end
	if other and row.display == other.display then
		return "@" .. row.name
	end
	return row.display or row.name
end
return Art

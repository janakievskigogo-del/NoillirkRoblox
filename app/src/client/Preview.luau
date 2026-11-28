--!strict
local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local buildMascot = require(script.Parent.Mascots)
local buildBalloons = require(script.Parent.Balloons)
local Emotes = require(script.Parent.Emotes)
local Screen = require(script.Parent.Screen)
local Art = require(script.Parent.World.Art)
local Ui = require(script.Parent.Ui)
-- The equipped mascot performs emote previews; Shop keeps this in sync with the profile.
local Preview = { emoteMascot = "Capybara" }
type Entry = { owner: GuiObject, root: Frame, scroll: ScrollingFrame?, tick: (number) -> () }
local entries: { [Frame]: Entry } = {}

local icons: { [string]: { string } } = {
	ExtraBalloon = { ".ggg.", "ggggg", "ggggg", ".ggg.", "..g..", "..w..", "...w." },
	DoubleCoins = { ".ggg..", "ggwgg.", "ggwggg", ".ggggg", "..ggg." },
	ReInflateRevive = { "..m..", ".mmm.", "mmmmm", "..m..", "..m..", ".www.", "wwwww" },
	HintPeek = { "..www..", ".wwgww.", "wwgkgww", ".wwgww.", "..www.." },
	SkipPrompt = { "g...g", "gg..g", "ggg.g", "ggggg", "ggg.g", "gg..g", "g...g" },
}
local function icon(parent: Frame, id: string)
	local colors =
		{ g = Theme.Gold, w = Theme.InkOnDark, m = Theme.Mint, k = Theme.Ink } :: { [string]: Color3 }
	for y, line in icons[id] do
		for x = 1, #line do
			local color = colors[line:sub(x, x)]
			if color then
				Art.box(parent, (x - 4) * 4, (y - 4) * 4, 4, 4, color)
			end
		end
	end
end
function Preview.add(parent: Instance, owner: GuiObject, kind: string, id: string, position: UDim2)
	local root = Screen.frame(parent, { Size = UDim2.fromOffset(1, 1), Position = position })
	local content = Screen.frame(root, { Size = UDim2.fromOffset(1, 1) })
	local tickFrame: (number) -> ()
	local t = 0
	if kind == "Emote" then
		local emote = Emotes.get(id)
		local built, model, animate = "", nil :: Frame?, nil :: any
		Ui.make("UIScale", { Scale = 0.7, Parent = content })
		tickFrame = function(dt)
			t += dt
			if built ~= Preview.emoteMascot then
				if model then
					model:Destroy()
				end
				built = Preview.emoteMascot
				model, animate = buildMascot(content, built)
			end
			-- Loop: perform, then rest briefly.
			local cycle = t % (emote.duration + 0.8)
			local dx, dy, rotation = Emotes.pose(emote.motion, cycle, emote.duration)
			content.Position = UDim2.fromOffset(dx, dy)
			content.Rotation = rotation
			animate(dt, if cycle < emote.duration then "cheer" else "idle")
		end
	elseif kind == "Mascot" then
		local _, animate = buildMascot(content, id)
		Ui.make("UIScale", { Scale = 0.8, Parent = content })
		tickFrame = function(dt)
			t += dt
			animate(dt, "idle")
			content.Rotation = math.sin(t * 1.6) * 4
		end
	elseif kind == "Skin" then
		Ui.make("UIScale", { Scale = 0.45, Parent = content })
		content.Position = UDim2.fromOffset(0, 20)
		local bundle = buildBalloons(content)
		bundle.skin(id)
		tickFrame = function(dt)
			t += dt
			bundle.update(t, 3, 0, false, 0)
		end
	else
		if kind == "Theme" then
			local palette = Theme.CardThemes[id]
			local panel = Art.box(content, -23, -15, 46, 30, Theme.PromptFill:Lerp(palette.card, 0.12))
			Ui.stroke(palette.panel, 1).Parent = panel
			Art.box(panel, 4, 4, 13, 3, Theme.Gold)
			Art.box(panel, 4, 11, 35, 3, Theme.InkOnDark)
			Art.box(panel, 4, 16, 21, 3, Theme.InkOnDark)
			Art.box(panel, 4, 23, 25, 2, palette.panel)
		else
			icon(content, id)
		end
		tickFrame = function(dt)
			t += dt
			content.Position = UDim2.fromOffset(0, math.sin(t * 2) * 2)
			content.Rotation = math.sin(t) * 4
		end
	end
	local scroll = root:FindFirstAncestorWhichIsA("ScrollingFrame") :: ScrollingFrame?
	entries[root] = { owner = owner, root = root, scroll = scroll, tick = tickFrame }
	root.Destroying:Once(function()
		entries[root] = nil
	end)
	tickFrame(0)
end
function Preview.update(dt: number)
	for _, entry in entries do
		if entry.owner.Visible then
			local scroll = entry.scroll
			local at = entry.root.AbsolutePosition
			if
				not scroll
				or (
					at.Y + 30 >= scroll.AbsolutePosition.Y
					and at.Y - 30 <= scroll.AbsolutePosition.Y + scroll.AbsoluteSize.Y
					and at.X + 40 >= scroll.AbsolutePosition.X
					and at.X - 40 <= scroll.AbsolutePosition.X + scroll.AbsoluteSize.X
				)
			then
				entry.tick(dt)
			end
		end
	end
end
return Preview

--!strict
-- Presentation only. The stored tier IDs and reward names stay in Shared.Ranked.
local Ranked = require(game:GetService("ReplicatedStorage").Shared.Ranked)
local Ui = require(script.Parent.Parent.Ui)
local Screen = require(script.Parent.Parent.Screen)
local Badge = {}
Badge.names = { "Unranked", "Bronze", "Silver", "Gold", "Platinum", "Diamond", "Master", "Ascendant" }
Badge.colors = {}
for i, hex in { "B4BFD3", "FFB478", "DBE7FF", "FFCF46", "76F5CA", "66D5FF", "FF737D", "DFB6FF" } do
	Badge.colors[i] = Color3.fromHex(hex)
end

function Badge.index(record: Ranked.Record?): number?
	if not record then
		return nil
	end
	return if record.placements < Ranked.PLACEMENTS then 1 else Ranked.tierIndex(record.rp) + 1
end

local atlas: Content?
local fallback: buffer?
local templates: { [number]: Frame } = {}
local function load()
	local encoding = game:GetService("EncodingService")
	local packed = encoding:Base64Decode(buffer.fromstring(require(script.Parent.RankPixels)))
	local pixels = encoding:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	local size = Vector2.new(64, 512)
	assert(buffer.len(pixels) == 64 * 512 * 4, "Invalid rank badge atlas size")
	local editable: EditableImage?
	local ok, content = pcall(function()
		local image = assert(game:GetService("AssetService"):CreateEditableImage({ Size = size }))
		editable = image
		image:WritePixelsBuffer(Vector2.zero, size, pixels)
		return Content.fromObject(image)
	end)
	if ok then
		atlas = content
	else
		if editable then
			editable:Destroy()
		end
		fallback = pixels
	end
end

-- No image permission or memory budget. Pack up to ten opaque pixels into one
-- strip with hard color steps (20 keypoints). Transparent gaps stay empty.
local function strips(index: number, pixels: buffer): Frame
	if templates[index] then
		return templates[index]
	end
	local root = Ui.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }) :: Frame
	for y = 0, 63 do
		local row = ((index - 1) * 64 + y) * 256
		local x = 0
		while x < 64 do
			if buffer.readu8(pixels, row + x * 4 + 3) == 0 then
				x += 1
				continue
			end
			local first = x
			while x < 64 and x - first < 10 and buffer.readu8(pixels, row + x * 4 + 3) > 0 do
				x += 1
			end
			local n = x - first
			local keys = {}
			for j = 0, n - 1 do
				local p = row + (first + j) * 4
				local color = Color3.fromRGB(
					buffer.readu8(pixels, p),
					buffer.readu8(pixels, p + 1),
					buffer.readu8(pixels, p + 2)
				)
				table.insert(keys, ColorSequenceKeypoint.new(j / n, color))
				table.insert(
					keys,
					ColorSequenceKeypoint.new(if j == n - 1 then 1 else (j + 0.999) / n, color)
				)
			end
			local strip = Screen.frame(root, {
				Position = UDim2.fromScale(first / 64, y / 64),
				Size = UDim2.fromScale(n / 64, 1 / 64),
				BackgroundTransparency = 0,
				BackgroundColor3 = Color3.new(1, 1, 1),
			})
			Ui.make("UIGradient", { Color = ColorSequence.new(keys), Parent = strip })
		end
	end
	templates[index] = root
	return root
end

-- A full ladder can exhaust Studio's UIGradient budget. Sample the same
-- atlas into solid horizontal runs for the multi-icon panel only.
local panelTemplates: { [number]: Frame } = {}
local function panelBadge(index: number, pixels: buffer): Frame
	if panelTemplates[index] then
		return panelTemplates[index]
	end
	local root = Ui.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }) :: Frame
	local side = 40
	for y = 0, side - 1 do
		local row = ((index - 1) * 64 + math.floor((y + 0.5) * 64 / side)) * 256
		local first = 0
		local previous: Color3? = nil
		for x = 0, side do
			local p = row + math.floor((x + 0.5) * 64 / side) * 4
			local color: Color3? = nil
			if x < side and buffer.readu8(pixels, p + 3) > 0 then
				color = Color3.fromRGB(
					buffer.readu8(pixels, p),
					buffer.readu8(pixels, p + 1),
					buffer.readu8(pixels, p + 2)
				)
			end
			local same = false
			if previous and color then
				same = math.max(
					math.abs(previous.R - color.R),
					math.abs(previous.G - color.G),
					math.abs(previous.B - color.B)
				) < 0.075
			end
			if not same then
				if previous then
					Screen.frame(root, {
						Position = UDim2.fromScale(first / side, y / side),
						Size = UDim2.fromScale((x - first) / side, 1 / side),
						BackgroundTransparency = 0,
						BackgroundColor3 = previous,
					})
				end
				first, previous = x, color
			end
		end
	end
	panelTemplates[index] = root
	return root
end

function Badge.create(parent: Instance, panel: boolean?)
	local root = Screen.frame(parent, {
		Name = "Badge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(38, 38),
	})
	local last: number? = nil
	local function set(index: number?)
		if index == last then
			return
		end
		last = index
		root:ClearAllChildren()
		if not index then
			return
		end
		if not atlas and not fallback then
			load()
		end
		if fallback then
			local template = if panel then panelBadge(index, fallback) else strips(index, fallback)
			template:Clone().Parent = root
		else
			Ui.make("ImageLabel", {
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				ImageContent = atlas,
				ImageRectSize = Vector2.new(64, 64),
				ImageRectOffset = Vector2.new(0, (index - 1) * 64),
				ResampleMode = Enum.ResamplerMode.Pixelated,
				Parent = root,
			})
		end
	end
	return root, set
end
return Badge

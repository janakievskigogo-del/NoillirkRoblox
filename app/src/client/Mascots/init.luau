--!strict
local Pixel = require(script.Pixel)
local builders: { [string]: Pixel.Builder } = {
	Capybara = require(script.Capybara),
	SkyFrog = require(script.SkyFrog),
	Monarch = require(script.Monarch),
	JellyPuff = require(script.JellyPuff),
	Axolotl = require(script.Axolotl),
	CloudShiba = require(script.CloudShiba),
	TungTungSahur = require(script.TungTungSahur),
}
return function(parent: Instance, id: string): (Frame, Pixel.Animate)
	return (builders[id] or builders.Capybara)(parent)
end

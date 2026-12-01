--!strict
local Pixel = require(script.Pixel)
local builders: { [string]: Pixel.Builder } = {
	Capybara = require(script.Capybara),
	SkyFrog = require(script.SkyFrog),
	Snail = require(script.Snail),
	Ladybug = require(script.Ladybug),
	Squirrel = require(script.Squirrel),
	Balloon = require(script.Balloon),
	Monarch = require(script.Monarch),
	Bumblebee = require(script.Bumblebee),
	Owl = require(script.Owl),
	PaperPlane = require(script.PaperPlane),
	JellyPuff = require(script.JellyPuff),
	Axolotl = require(script.Axolotl),
	Dragonfly = require(script.Dragonfly),
	Macaw = require(script.Macaw),
	HotAirBalloon = require(script.HotAirBalloon),
	CloudShiba = require(script.CloudShiba),
	Albatross = require(script.Albatross),
	Phoenix = require(script.Phoenix),
	MoonFisher = require(script.MoonFisher),
	BoneDragon = require(script.BoneDragon),
	VoidCore = require(script.VoidCore),
	RedBalloon = require(script.RedBalloon),
	TungTungSahur = require(script.TungTungSahur),
	AstralSovereign = require(script.AstralSovereign),
}
return function(parent: Instance, id: string): (Frame, Pixel.Animate)
	return (builders[id] or builders.Capybara)(parent)
end

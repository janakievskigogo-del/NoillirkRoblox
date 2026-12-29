--!strict
-- Phoenix: a pixel rig rebuilt cell by cell from the Phoenix reference sheet at half resolution (one art cell is a
-- 2x2 block of reference pixels, 6 screen px), with the sky-blue backdrop stripped. Two poses share one scale: the
-- IDLE hover (wings spread, three plumes curling below) and the CLIMB soar (wings raised in a V, plumes streaming
-- down-left), so the climb never resizes the bird.
--
-- Both shoulders live in the breast's fixed twenty columns [-10, 10).
-- Six pre-drawn feather fans per mode meet the breast on that same pixel grid.
-- Only the neck and ribbons have independent rotating joints. All art shares a
-- single reusable pool of RLE strips driven by Mascot, Preview or the Shop.
local Pixel = require(script.Parent.Pixel)
local Screen = require(script.Parent.Parent.Screen)
local Ui = require(script.Parent.Parent.Ui)

type Part = { x: number, y: number, rows: { string } }
type Pose = {
	parts: { [string]: Part },
	pivots: { [string]: Vector2 },
	tips: { [string]: Vector2 },
	eye: Vector2,
}

local CELL = 3 -- model px per art cell; the model's UIScale doubles it
local SCALE = 2
local CLEAR = "."
local PALETTE: { [string]: Color3 } = {
	o = Color3.fromHex("#1A0A0A"), -- outline
	d = Color3.fromHex("#A3141B"), -- crimson shadow
	r = Color3.fromHex("#D92027"), -- crimson
	h = Color3.fromHex("#F23D3D"), -- crimson highlight
	c = Color3.fromHex("#C9182B"), -- wing coverts
	e = Color3.fromHex("#E8481C"), -- ember red
	f = Color3.fromHex("#FF6B1A"), -- flame orange
	g = Color3.fromHex("#FF8C1A"), -- crest and plume orange
	a = Color3.fromHex("#FF9F1C"), -- chest amber
	y = Color3.fromHex("#FFD426"), -- gold
	p = Color3.fromHex("#FFE680"), -- pale gold
	w = Color3.fromHex("#FFFFFF"), -- eye white
	k = Color3.fromHex("#111111"), -- pupil
	b = Color3.fromHex("#E09F14"), -- beak shade
}

-- Positions are in art cells, relative to the body center.
local IDLE: Pose = {
	parts = {
		P3 = {
			x = -4,
			y = 6,
			rows = {
				".oo",
				"oeeo",
				"oeo",
				"oeo",
				"oeo",
				"oeeo",
				"oefo.....oooo",
				"oeffo..ooyyyyoo",
				"oeffooogyyyyyayo",
				".oeggggggaoooyyyo",
				"..ooggggoo...ooyo",
				"....oooo.......o",
			},
		},
		P2 = {
			x = -12,
			y = 6,
			rows = {
				"....ddddd",
				"...ofedeeo",
				"...ofeeeeo",
				"..ofeeeeeo",
				"..ofeedefo",
				".ofeo.oefo",
				".ofeo.oefo",
				"ofeo..oego",
				"ofeo..oego",
				"ogeo..oggo",
				"oggo..oggo",
				"oggo..ogggoooo",
				"ogggooooggyyyyo",
				".oayggyyyyyyyyyo",
				"..oyyyyyaaaooyyyo",
				"...oooooooo..oyyo",
				"..............oyo",
				"...............o",
			},
		},
		P1 = {
			x = -19,
			y = 6,
			rows = {
				".........oo",
				"........ofeo",
				".......offeo",
				".....oogffeo",
				"....oygffoo",
				"...oygeoo",
				"..oyggo",
				".oyago",
				"oygao",
				"oyygo",
				"oyyyo",
				".oyyo",
				"..oyyo",
				"...oo",
			},
		},
		B = {
			x = -10,
			y = -10,
			rows = {
				"oooo................",
				"ffffo.....ddrrddd...",
				"cccccfo..dddrrdddd..",
				"cccccco..odrrrdddo.o",
				"ddccccdddddrrrrdddcc",
				"ddccccccrrrrrrrrdccc",
				"ddcccccrrrrrrrrrrddd",
				"dddcddrrrrrryrracddd",
				"cdddddrrrrrayyaacddd",
				"ceeddrrrrrfayyaacddd",
				"eeeedrrrrffaaaaaddee",
				"eeeeedrrrfffaaagdeee",
				"effeedddrffffaffeeee",
				"foeedddrrrfffffooooo",
				"oooddddrrrrffffo....",
				"...odddrrrdddeo.....",
				"..odddrrrddddo......",
				"..oddddrrddddo......",
				"...odddeeedoo.......",
				"....ooeeoo..........",
			},
		},
		H = {
			x = -8,
			y = -22,
			rows = {
				"...oo...o",
				"..opo..opo",
				"..oypo.oyo",
				"o..ogyooayo",
				"opo.ogyyogyyo",
				"oypooogyyhhaao",
				".oayyyyyahhrrgo",
				"..ogafgerhhrrrro",
				"...ooofordoorrrfo",
				".ogggforrrwwkrryo",
				"..oeeodrrrwwkdeypo",
				"...ooodrrrrrdyaaypo",
				".....oddrrrroooooyo",
				"......odrrdddbbboyo",
				"......oorrdddooo.o",
			},
		},
	},
	pivots = {
		H = Vector2.new(2, -8.5),
		P1 = Vector2.new(-9, 7.5),
		P2 = Vector2.new(-6, 8),
		P3 = Vector2.new(-2.5, 7.5),
	},
	tips = {
		P1 = Vector2.new(-15.5, 18.5),
		P2 = Vector2.new(3.5, 22.5),
		P3 = Vector2.new(11.5, 16.5),
	},
	eye = Vector2.new(2, -13),
}
local CLIMB: Pose = {
	parts = {
		P3 = {
			x = -19,
			y = 8,
			rows = {
				"...........eeeee",
				"..........oeedeeo",
				"..........oeedeeo",
				"..........oeeoefo",
				".........offocgo",
				".........ogfofgo",
				"........oggfofgo",
				"........ogfoofgo",
				".......ogagooggo",
				"......ogygo.oggo",
				"....ooyygo.oggo",
				"..ooyyyyo.oggo",
				".oyyyyyo...oo",
				"oyyyooo",
				".ooo",
			},
		},
		P2 = {
			x = -26,
			y = 8,
			rows = {
				"...............oo",
				"..............oeeo",
				"..............ogeeo",
				"............oogeeo",
				"........ooooggego",
				"......ooyyggggggo",
				"....ooyyyygaggoo",
				"...oyyyygaaaao",
				"..oyyyyyaoooo",
				".oyyyyooo",
				".oyooo",
				"oyo",
				".o",
			},
		},
		P1 = {
			x = -22,
			y = 6,
			rows = {
				"....oooo....oo",
				"..ooyyyyooooffo",
				".oyyyyyyyygfeeo",
				"oyyyyggggggfeo",
				"oyooooooooooo",
				".o",
			},
		},
		B = {
			x = -10,
			y = -14,
			rows = {
				"oo..................",
				"ffo.................",
				"ccco...ddddddrrdd...",
				"dccc...ddddddrrddd..",
				"dcdo...ooooodrrdd...",
				"ddcco.....oddrrdd...",
				"dddcco...odddrrrd...",
				"ddcccccdddrrrrrdo..o",
				"dddccccccddrrrrrdocc",
				"ddddcccccrrrrrrrdccc",
				"ddddddcccrrrarrccccc",
				"dddddddcdrraaarrccdd",
				"eedddddddrraaafadddd",
				"eeeedddrrrfaaaafddde",
				"eeeedddrrrffaaaafeee",
				"feeedddrrrffffaffeee",
				"ooooeddrrrfffffffooo",
				"....oddrrrrrfffffo..",
				"....oddrrrdrrfffo...",
				"...odddrrrddddoo....",
				"oooddddrrrddddo.....",
				"feeddddddooddo......",
				"eeeeeeedddodo.......",
				"oeeeeeedooo.........",
			},
		},
		H = {
			x = -7,
			y = -19,
			rows = {
				"....o",
				"...opooooooooooo",
				"...oyypppygghhrroooo",
				"oo..oaaafyrooorrppyyo",
				"oyoooooyarrwwkreyaaypo",
				".oypppygdrrwwkdaooooy",
				"..ogggoderrrrrdobbboy",
				"...ooogeorrrrrrdooo.o",
				"...oggeoddrrrrddo",
			},
		},
	},
	pivots = {
		H = Vector2.new(3.5, -10.5),
		P1 = Vector2.new(-9, 8.5),
		P2 = Vector2.new(-9.5, 10),
		P3 = Vector2.new(-6, 10),
	},
	tips = {
		P1 = Vector2.new(-20.5, 10.5),
		P2 = Vector2.new(-24.5, 19.5),
		P3 = Vector2.new(-17.5, 21.5),
	},
	eye = Vector2.new(4, -15),
}

-- Low to high. Elbows rise before the primary feathers fan out. Each
-- drawing includes its own tip locations so sparks follow the painted tips.
type Drawing = { left: Part, right: Part, leftTip: Vector2, rightTip: Vector2 }
local HOVER: { Drawing } = {
	{
		left = {
			x = -25,
			y = -9,
			rows = {
				"..............o",
				".............of",
				"............ofc",
				"...........ofcc",
				"..........ofccd",
				"..........occdd",
				".........occccd",
				".........ocddcc",
				"........ocddddc",
				"........oceeeee",
				".......occeeeee",
				".......ocffffee",
				"......ocfffafff",
				".....ocfegaaaoo",
				"....offfgaaao",
				"...ocfogaayo",
				"..ocffogo.o",
				"..ofoooyo",
				"...o...o",
			},
		},
		right = {
			x = 10,
			y = -7,
			rows = {
				"oo",
				"ccoo",
				"ccffo",
				"dcccco",
				"ddcccfo",
				"dddddco",
				"ddddddfo",
				"dddcddco",
				"eedccdcco",
				"eeddeddcco",
				"fedeeeecco",
				"ooeeeeefcco",
				".oeeeefdfcco",
				"..ooofggofcco",
				"....ofeggeffco",
				".....oofooooo",
				".......o",
			},
		},
		leftTip = Vector2.new(-21.5, 7.5),
		rightTip = Vector2.new(22.5, 7.5),
	},
	{
		left = {
			x = -25,
			y = -9,
			rows = {
				"..............o",
				".............of",
				"............ofc",
				"...........ofcc",
				"..........ofccd",
				".........occcdd",
				".........occccd",
				"........ocdddcc",
				".......occedddc",
				".......occeeeee",
				"......ocfffeeee",
				".....ocfeffffee",
				"....offfggaafff",
				"...ocfogaaaaaoo",
				"..ocffogooyao",
				"..ofoooyo.oo",
				"...o...o",
			},
		},
		right = {
			x = 10,
			y = -7,
			rows = {
				"oooo",
				"ccffo",
				"ccccco",
				"dccccfo",
				"dddddcfo",
				"ddddddco",
				"dddcddcco",
				"dddccddcco",
				"eeddedecco",
				"eedeeeefcco",
				"feeeeefdfcco",
				"ooeeeeggofcco",
				"..ooofeggeffco",
				"....ofofooooo",
				".....o.o",
			},
		},
		leftTip = Vector2.new(-21.5, 5.5),
		rightTip = Vector2.new(22.5, 5.5),
	},
	{
		left = {
			x = -25,
			y = -9,
			rows = {
				".............oo",
				"............off",
				"...........ofcc",
				"..........ofccc",
				".........occcdd",
				"........occcccd",
				"......ooccdddcd",
				".....ogcccedddc",
				"....ofccffeeeec",
				"..ooccffeffeeee",
				".occffooggfffee",
				".offoooggaaaffe",
				"..ooodgyaoaaaof",
				"....oaaaooyao.o",
				".....ooo..oo",
			},
		},
		right = {
			x = 10,
			y = -8,
			rows = {
				".ooo",
				"ocffoo",
				"cccccfo",
				"ccccccfo",
				"ddddddcco",
				"ddddddccco",
				"dddcdddccco",
				"dddccdefccco",
				"deddeeedffccoo",
				"eedeeefgoeffcco",
				"eeeeeegggooofo",
				"foeeefefggo.o",
				"o.ooofoooo",
				".....o",
			},
		},
		leftTip = Vector2.new(-22.5, 1.5),
		rightTip = Vector2.new(23.5, 1.5),
	},
	{
		left = {
			x = -25,
			y = -9,
			rows = {
				"............ooo",
				"..........oofff",
				".........ocfccc",
				"........occcccc",
				"......ooccdccdd",
				".....ogccceddcd",
				"....ofccffeddcd",
				"..ooccffeffeedc",
				".occffooggfeeec",
				".offoooggaaffee",
				"..ooodgyaoaafee",
				"....oaaaooyaafe",
				".....ooo..oaoof",
				"...........o..o",
			},
		},
		right = {
			x = 10,
			y = -9,
			rows = {
				"..oo",
				".offoo",
				"occccfo",
				"ccccccfo",
				"ccddddcco",
				"ddddddccco",
				"dddcdddccco",
				"dddccdefcccooo",
				"ddddeeedffcccco",
				"dedeeefgoefffo",
				"eeeeeegggoooo",
				"eeeeefefggo",
				"foooofoooo",
				"o....o",
			},
		},
		leftTip = Vector2.new(-22.5, -0.5),
		rightTip = Vector2.new(23.5, -0.5),
	},
	{
		left = {
			x = -25,
			y = -10,
			rows = {
				"...........oo",
				".........ooffoo",
				"........occccff",
				"......ooccccccc",
				".....ogcccddccc",
				"....ofccffedddd",
				"..ooccffefeedcd",
				".occffooggfeecd",
				".offoooggaffedc",
				"..ooodgyaoaafec",
				"....oaaaooaafee",
				".....ooo.oyaaee",
				"..........ooofe",
				".............of",
				"..............o",
			},
		},
		right = {
			x = 10,
			y = -10,
			rows = {
				"...ooo",
				"..ofcfo",
				".ofcccfo",
				"occcddcco",
				"cccdddccco",
				"ccdddddccco",
				"dddccdefcccooo",
				"dddceeedffcccco",
				"ddddeefgoefffo",
				"dddeeegggoooo",
				"dedeefefggo",
				"eeeeofoooo",
				"eeeo.o",
				"foo",
				"o",
			},
		},
		leftTip = Vector2.new(-22.5, -2.5),
		rightTip = Vector2.new(23.5, -2.5),
	},
	{
		left = {
			x = -25,
			y = -11,
			rows = {
				"..........ooo",
				".........ocffo",
				"......oooccccfo",
				".....ogcccdcccf",
				"..ooofccccedccc",
				".occccffffedddc",
				".offffooeffedcd",
				"..ooooogggfeecd",
				"....odgygaafedd",
				"....oaaaaoaafec",
				".....oooooyafec",
				"..........oaaee",
				"...........oofe",
				".............oe",
				".............of",
				"..............o",
			},
		},
		right = {
			x = 10,
			y = -11,
			rows = {
				"...ooo",
				"..ofcfoo",
				".ofcccfco",
				".occddccco",
				"occdddcccco",
				"ccdddddfcccooo",
				"ccdccdedffcccco",
				"dddceeegoefffo",
				"ddddeefggoooo",
				"dddeeegfggo",
				"dddeefeooo",
				"deeeofo",
				"eeeo.o",
				"eeo",
				"fo",
				"o",
			},
		},
		leftTip = Vector2.new(-22.5, -5.5),
		rightTip = Vector2.new(23.5, -4.5),
	},
}

local SOAR: { Drawing } = {
	{
		left = {
			x = -25,
			y = -14,
			rows = {
				".............oo",
				"............off",
				"...........ofcc",
				"..........ogccc",
				".........ogfccd",
				"........oyacccc",
				".......opafcdcc",
				"......ofyfcdddc",
				"...ooogcaccdddd",
				"..oyyyfcfcddedd",
				".opyggfccddeeed",
				"..oogffceeeeeee",
				"....oofeeeeffee",
				"...oyyfggfffffe",
				"..oppaaggffggff",
				"...ooooyyaagoof",
				"......oppaoo..o",
				".......ooo",
			},
		},
		right = {
			x = 10,
			y = -10,
			rows = {
				"..oooo",
				".occcco",
				"occcccgo",
				"cccccccyo",
				"cccccdcgcooooo",
				"ddddddddcgypyfo",
				"ddddddddccgyfo",
				"dddddddddccfo",
				"dddddedeedoo",
				"eeedeeeeeeffo",
				"eeeeeeeeefffo",
				"oeeeeeeeffoo",
				".ooeeeeeoo",
				"...oooffo",
				"......oo",
			},
		},
		leftTip = Vector2.new(-22.5, -3.5),
		rightTip = Vector2.new(23.5, -4.5),
	},
	{
		left = {
			x = -25,
			y = -14,
			rows = {
				"............ooo",
				".........ooofff",
				"........oyggccc",
				"......ooyaafccc",
				"....ooyggffcccd",
				"..ooyagfacccdcc",
				".opyggfffccddcc",
				"..ooffcecdddddc",
				"...ooogfeeddedd",
				"..opyyagffeeedd",
				"...ooyyaggfeeed",
				".....ooggafffee",
				".....opyyaagffe",
				"......oooyaggfe",
				".........oaaaff",
				"..........oooof",
				"..............o",
			},
		},
		right = {
			x = 10,
			y = -11,
			rows = {
				"...oooo",
				"..occcgoo",
				".occcccycooooo",
				"occccccgcgypyfo",
				"cccccdddccgyfo",
				"cccddddddccfo",
				"ddddddddedoo",
				"dddddddeeeffo",
				"dddddeeeefffo",
				"ddddeeeeffoo",
				"eeeeeeeeoo",
				"eeeeeeeeo",
				"oeeeeeffo",
				".ooooooo",
			},
		},
		leftTip = Vector2.new(-22.5, -7.5),
		rightTip = Vector2.new(23.5, -7.5),
	},
	{
		left = {
			x = -25,
			y = -15,
			rows = {
				"...ooooo...ooo",
				"..oppyygooocffo",
				"...oyyyaggcfccf",
				"....ooaaaagcccc",
				"...ooooofffcccc",
				"..oppyaagfcddcd",
				"...oyyagcccddcc",
				"....oogfddddddc",
				".....oofeedeedc",
				"....opyagfeeedd",
				".....oyyaaffeed",
				"......oofgfffed",
				"......oyyaggfee",
				".......oyyaggfe",
				"........ooooofe",
				".............of",
				".............of",
				"..............o",
			},
		},
		right = {
			x = 10,
			y = -14,
			rows = {
				"......o...oo",
				".....ocooopyo",
				"....ocgggpago",
				"..ooccgypaao",
				".occcccgaaooo",
				".occcdcdgegyyo",
				"occccdcdegfgfo",
				"ccccddddfffffo",
				"ccdddddeffdoo",
				"dddddedeeeeo",
				"dddddedeeeo",
				"ddddeeeeeeo",
				"ddedeeeeeo",
				"eeeeeeefeo",
				"eeeeeeeoo",
				"oeeeoofo",
				".ooo..o",
			},
		},
		leftTip = Vector2.new(-21.5, -13.5),
		rightTip = Vector2.new(22.5, -8.5),
	},
	{
		left = {
			x = -25,
			y = -18,
			rows = {
				".....ooo",
				"....oppyo",
				"....oyypao.oo",
				".....oayygoffo",
				"...ooooayagfcfo",
				"..opyyoogffcccf",
				"...opyagfcccccc",
				"....ooyafccddcc",
				".....oogdddddcd",
				"....oyogeedddcc",
				"....opyafeeeedc",
				".....oyaafeeedc",
				"......ooagffedd",
				"......opyagffed",
				".......oyaagfed",
				"........oooggee",
				"...........oofe",
				"............ofe",
				".............of",
				".............of",
				"..............o",
			},
		},
		right = {
			x = 10,
			y = -17,
			rows = {
				"..........oo",
				".........opyo",
				".........oago",
				".....oooopao",
				"....ocgypaooo",
				"...occggaagyyo",
				"..occccdgefgfo",
				".occcdcdegfffo",
				".occcdddffdoo",
				"occcdddeffeo",
				"cccddddeeeo",
				"ccdddedeeeo",
				"dddddeeeeeo",
				"ddddeeeeeo",
				"ddddeeefeo",
				"ddeeeeeoo",
				"eeeeeefo",
				"eeeeooo",
				"oeoo",
				".o",
			},
		},
		leftTip = Vector2.new(-21.5, -12.5),
		rightTip = Vector2.new(22.5, -11.5),
	},
	{
		left = {
			x = -25,
			y = -21,
			rows = {
				".....oo",
				"....oppo",
				"....oyyo",
				".....oypoo",
				"......oypyoo",
				"....o..oypggo",
				"...opoooyaaffo",
				"...opyyaaffccfo",
				"....oygafcccccf",
				".....ofacccdccc",
				".....oofdddddcc",
				"....opyfeddddcd",
				".....oyafeeedcc",
				"......oyafeeedc",
				"......oggaffedc",
				"......oyaggfedd",
				"......opyaafedd",
				".......oyaggfed",
				"........oooogee",
				"............ofe",
				"............ofe",
				".............of",
				".............of",
				"..............o",
			},
		},
		right = {
			x = 10,
			y = -20,
			rows = {
				"..........oo",
				".........opyo",
				"........opago",
				".......opaao",
				"......oyaaooo",
				".....ogggegyyo",
				".....ocdegfgfo",
				"....occdfffffo",
				"...occddffdoo",
				"..occddeeeeo",
				".occcddeeeo",
				".occdddeeeo",
				"occdddeeeo",
				"cccddeeeeo",
				"ccdddeefo",
				"ddddeeefo",
				"ddddeefo",
				"dddeeeo",
				"ddeeeo",
				"eeeeo",
				"eeeo",
				"oeo",
				".o",
			},
		},
		leftTip = Vector2.new(-20.5, -14.5),
		rightTip = Vector2.new(22.5, -14.5),
	},
	{
		left = {
			x = -25,
			y = -23,
			rows = {
				".....oo",
				"....oppo",
				"....oyypoo",
				".....oyppyo",
				"....o.oaypgo",
				"...opooogyao",
				"...opyyaaffgo",
				"....oyaffccffo",
				".....ofaccccco",
				"......offddccfo",
				".....oofedddccf",
				"....opygfeeddcc",
				".....oyafeeddcc",
				"......oyaffedcd",
				"......ogaggeecc",
				"......oyyaafedc",
				".......oyaafedc",
				"........ooggfdd",
				"..........ogfed",
				"...........oged",
				"............oee",
				"............ofe",
				"............ofe",
				".............of",
				".............of",
				"..............o",
			},
		},
		right = {
			x = 10,
			y = -22,
			rows = {
				"..........oo",
				".........opyo",
				"........opago",
				".......opaao",
				"......oyaaooo",
				".....ogggegyyo",
				".....ocdegfgfo",
				".....ocdfffffo",
				".....oddffdoo",
				"....oddeeeeo",
				"...ocddeeeo",
				"..occddeeeo",
				".occddeeeo",
				".occdeeeeo",
				"occddeefo",
				"cccddeefo",
				"ccddeefo",
				"ddddeeo",
				"ddddeo",
				"dddeeo",
				"ddeeo",
				"eeeeo",
				"eeeo",
				"oeo",
				".o",
			},
		},
		leftTip = Vector2.new(-20.5, -17.5),
		rightTip = Vector2.new(22.5, -16.5),
	},
}

local ORDER = { "P3", "P2", "P1", "B", "H" }
local NAMES: { [string]: string } = {
	P3 = "TailPlume3",
	P2 = "TailPlume2",
	P1 = "TailPlume1",
	B = "Breast",
	H = "Head",
	L = "LeftWing",
	R = "RightWing",
}
local LAYER: { [string]: number } = { Embers = 1, P3 = 3, P2 = 4, P1 = 5, B = 6, L = 6, R = 6, H = 8 }

type Strip = {
	position: UDim2,
	size: UDim2,
	rotation: number,
	color: ColorSequence,
	alpha: NumberSequence,
}

-- Splits a line of cells into strips of at most ten opaque colour runs and ten opacity runs (a gradient holds twenty
-- keys). Gaps borrow the colour before them, so only real colour changes spend keys.
local function spans(cells: { string }): { { number } }
	local out: { { number } } = {}
	local last = #cells
	while last > 0 and cells[last] == CLEAR do
		last -= 1
	end
	local first = 1
	while first <= last and cells[first] == CLEAR do
		first += 1
	end
	while first <= last do
		local colors, opacities = 0, 0
		local color: string? = nil
		local opaque: boolean? = nil
		local stop = first
		while stop <= last do
			local cell = cells[stop]
			local solid = cell ~= CLEAR
			local nextColors = colors + (if solid and cell ~= color then 1 else 0)
			local nextOpacities = opacities + (if solid ~= opaque then 1 else 0)
			if nextColors > 10 or nextOpacities > 10 then
				break
			end
			colors, opacities = nextColors, nextOpacities
			if solid then
				color = cell
			end
			opaque = solid
			stop += 1
		end
		local finish = stop - 1
		while cells[finish] == CLEAR do
			finish -= 1
		end
		table.insert(out, { first, finish })
		first = stop
		while first <= last and cells[first] == CLEAR do
			first += 1
		end
	end
	return out
end

-- Hard-edged colour and opacity keys for cells first..finish of a line.
local function gradient(cells: { string }, first: number, finish: number): (ColorSequence, NumberSequence)
	local width = finish - first + 1
	local current = cells[first]
	local colors = { ColorSequenceKeypoint.new(0, PALETTE[current]) }
	local alphas = { NumberSequenceKeypoint.new(0, 0) }
	local solid = true
	for i = first + 1, finish do
		local cell = cells[i]
		local at = (i - first) / width
		local isSolid = cell ~= CLEAR
		if isSolid and cell ~= current then
			table.insert(colors, ColorSequenceKeypoint.new(at - 0.001, PALETTE[current]))
			table.insert(colors, ColorSequenceKeypoint.new(at, PALETTE[cell]))
			current = cell
		end
		if isSolid ~= solid then
			table.insert(alphas, NumberSequenceKeypoint.new(at - 0.001, if solid then 0 else 1))
			table.insert(alphas, NumberSequenceKeypoint.new(at, if isSolid then 0 else 1))
			solid = isSolid
		end
	end
	table.insert(colors, ColorSequenceKeypoint.new(1, PALETTE[current]))
	table.insert(alphas, NumberSequenceKeypoint.new(1, 0))
	return ColorSequence.new(colors), NumberSequence.new(alphas)
end

-- A part's strips, by row or by column (whichever needs fewer frames), placed relative to its joint's pivot.
local function partStrips(part: Part, pivot: Vector2, vertical: boolean?): { Strip }
	local height, width = #part.rows, 0
	for _, row in part.rows do
		width = math.max(width, #row)
	end
	local function line(byRow: boolean, index: number): { string }
		local cells: { string } = table.create(if byRow then width else height, CLEAR)
		if byRow then
			local row = part.rows[index]
			for c = 1, #row do
				cells[c] = row:sub(c, c)
			end
		else
			for r, row in part.rows do
				if index <= #row then
					cells[r] = row:sub(index, index)
				end
			end
		end
		return cells
	end
	local byRow = false
	if not vertical then
		local rows, columns = 0, 0
		for r = 1, height do
			rows += #spans(line(true, r))
		end
		for c = 1, width do
			columns += #spans(line(false, c))
		end
		byRow = rows <= columns
	end
	local out: { Strip } = {}
	for index = 1, if byRow then height else width do
		local cells = line(byRow, index)
		for _, span in spans(cells) do
			local first, finish = span[1], span[2]
			local color, alpha = gradient(cells, first, finish)
			local length = finish - first + 1
			local cell = if byRow
				then Vector2.new(first - 1, index - 1)
				else Vector2.new(index - 1, first - 1)
			local offset = (Vector2.new(part.x, part.y) + cell - pivot) * CELL
			local size = (if byRow then Vector2.new(length, 1) else Vector2.new(1, length)) * CELL
			table.insert(out, {
				position = UDim2.fromOffset(offset.X, offset.Y),
				size = UDim2.fromOffset(size.X, size.Y),
				rotation = if byRow then 0 else 90,
				color = color,
				alpha = alpha,
			})
		end
	end
	return out
end

local function poseStrips(pose: Pose): { [string]: { Strip } }
	local out: { [string]: { Strip } } = {}
	for _, name in ORDER do
		out[name] =
			partStrips(pose.parts[name], if name == "B" then Vector2.zero else pose.pivots[name], name == "B")
	end
	return out
end

local STRIPS = { idle = poseStrips(IDLE), climb = poseStrips(CLIMB) }
local capacity: { [string]: number } = { L = 0, R = 0 }
for _, name in ORDER do
	capacity[name] = math.max(#STRIPS.idle[name], #STRIPS.climb[name])
end

type Beat = { left: { Strip }, right: { Strip }, leftTip: Vector2, rightTip: Vector2 }
local function compile(drawings: { Drawing }): { Beat }
	local beats: { Beat } = {}
	for i, drawing in drawings do
		local left = partStrips(drawing.left, Vector2.zero, true)
		local right = partStrips(drawing.right, Vector2.zero, true)
		capacity.L = math.max(capacity.L, #left)
		capacity.R = math.max(capacity.R, #right)
		beats[i] = { left = left, right = right, leftTip = drawing.leftTip, rightTip = drawing.rightTip }
	end
	return beats
end
local BEATS = { idle = compile(HOVER), climb = compile(SOAR) }

local TAU = math.pi * 2
local IDLE_HZ, CLIMB_HZ = 2.2, 2.7
local BLINK = 0.11
local EMBERS = 8
local EMBER_GOLD, EMBER_ORANGE = Color3.fromHex("#FFD426"), Color3.fromHex("#FF6B1A")
local SOURCES = { "LO", "RO", "P1", "P2", "P3" }

-- The ascent kick: a snappy 0.09 s rise, then a quick settle.
local function impulse(age: number): number
	if age < 0 then
		return 0
	elseif age < 0.09 then
		local u = age / 0.09
		return u * u * (3 - 2 * u)
	end
	return math.exp(-(age - 0.09) * 4.5)
end

local function turn(v: Vector2, degrees: number): Vector2
	local angle = math.rad(degrees)
	local c, s = math.cos(angle), math.sin(angle)
	return Vector2.new(v.X * c - v.Y * s, v.X * s + v.Y * c)
end

type Ember = { frame: Frame, age: number, life: number, position: Vector2, velocity: Vector2 }

return function(parent: Instance): (Frame, Pixel.Animate)
	local model = Screen.frame(parent, { Name = "Phoenix", Size = UDim2.fromOffset(1, 1) })
	Ui.make("UIScale", { Scale = SCALE, Parent = model })
	local joints: { [string]: Frame } = {}
	type Item = { frame: Frame, gradient: UIGradient }
	local pool: { [string]: { Item } } = {}
	for name, count in capacity do
		local joint = Screen.frame(model, {
			Name = NAMES[name],
			Position = UDim2.fromOffset(0, 0),
			Rotation = 0,
			Size = UDim2.fromOffset(0, 0),
			ZIndex = LAYER[name],
		})
		joints[name] = joint
		local items: { Item } = {}
		for i = 1, count do
			local frame = Instance.new("Frame")
			frame.Name = "Strip"
			frame.BorderSizePixel = 0
			frame.BackgroundColor3 = Color3.new(1, 1, 1)
			frame.Visible = false
			frame.ZIndex = 2
			local shading = Instance.new("UIGradient")
			shading.Parent = frame
			frame.Parent = joint
			items[i] = { frame = frame, gradient = shading }
		end
		pool[name] = items
	end

	local function paint(name: string, strips: { Strip })
		for i, item in pool[name] do
			local spec = strips[i]
			if spec then
				item.frame.Position = spec.position
				item.frame.Size = spec.size
				item.gradient.Rotation = spec.rotation
				item.gradient.Color = spec.color
				item.gradient.Transparency = spec.alpha
			end
			item.frame.Visible = spec ~= nil
		end
	end

	-- The blink lid: head crimson over the eye with a 1-cell dark closed-lid line along its foot.
	local lid = Screen.frame(joints.H, {
		Name = "EyeBlinkOverlay",
		Size = UDim2.fromOffset(3 * CELL, 2 * CELL),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 3,
		Visible = false,
	})
	Ui.make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, PALETTE.r),
			ColorSequenceKeypoint.new(0.499, PALETTE.r),
			ColorSequenceKeypoint.new(0.5, PALETTE.o),
			ColorSequenceKeypoint.new(1, PALETTE.o),
		}),
		Parent = lid,
	})

	-- Pooled square embers (one art cell = 2x2 reference pixels), recycled in place, never created per frame.
	local embers: { Ember } = {}
	for i = 1, EMBERS do
		local frame = Screen.frame(model, {
			Name = "Ember",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(CELL, CELL),
			BackgroundTransparency = 0,
			BackgroundColor3 = EMBER_GOLD,
			ZIndex = LAYER.Embers,
			Visible = false,
		})
		embers[i] = { frame = frame, age = 0, life = 0, position = Vector2.zero, velocity = Vector2.zero }
	end
	local function clearEmbers()
		for _, ember in embers do
			ember.age, ember.life = 0, 0
			ember.frame.Visible = false
		end
	end

	local dressed: "idle" | "climb" | nil = nil
	local pose = IDLE
	local drawings = BEATS.idle
	local current: Beat? = nil
	local function showBeat(index: number)
		local beat = drawings[index]
		if current ~= beat then
			-- No yielding or reparenting between sides. Both change on the same render.
			paint("L", beat.left)
			paint("R", beat.right)
			current = beat
		end
	end

	local function dress(key: "idle" | "climb")
		if dressed == key then
			return
		end
		dressed = key
		pose = if key == "climb" then CLIMB else IDLE
		drawings = BEATS[key]
		for _, name in ORDER do
			paint(name, STRIPS[key][name])
		end
		for name, pivot in pose.pivots do
			joints[name].Position = UDim2.fromOffset(pivot.X * CELL, pivot.Y * CELL)
		end
		local eye = (pose.eye - pose.pivots.H) * CELL
		lid.Position = UDim2.fromOffset(eye.X, eye.Y)
	end
	dress("idle")
	showBeat(3)

	local function tipAt(name: string): Vector2
		if name == "LO" or name == "RO" then
			local beat = current :: Beat
			return (if name == "LO" then beat.leftTip else beat.rightTip) * CELL
		end
		local pivot = pose.pivots[name]
		return pivot * CELL + turn((pose.tips[name] - pivot) * CELL, joints[name].Rotation)
	end

	local emission = 0
	local lastClock = 0
	local flap, climbBlend = 0, 0
	local launchAt = -10
	local debt = 0
	local elapsed = 0

	local function rest()
		showBeat(if dressed == "climb" then 4 else 3)
		for name in pose.pivots do
			joints[name].Rotation = 0
		end
		model.Position, model.Rotation = UDim2.fromOffset(0, 0), 0
		lid.Visible = false
		clearEmbers()
		flap, debt, elapsed, emission = 0, 0, 0, 0
		launchAt = -10
	end

	return model,
		Pixel.motion(function(_t, energy, flinch, lift, brake, flight, clock)
			if clock == 0 or clock == lastClock then
				-- A still pose (cards, the banner badge, Reduce Motion, frozen previews): drawn exactly as
				-- the reference, joints square, lid open, embers recycled.
				dress(if lift >= 0.5 then "climb" else "idle")
				climbBlend = if dressed == "climb" then 1 else 0
				rest()
				-- Pixel.motion sends a zero sentinel without advancing its internal clock.
				if clock > 0 then
					lastClock = clock
				end
				return
			end
			local dt = math.max(0, clock - lastClock)
			elapsed += dt
			lastClock = clock

			-- Swap art with a little hysteresis so a wavering lift never flickers between the poses.
			local climbing = dressed == "climb"
			if (climbing and lift < 0.2) or (not climbing and lift > 0.35) then
				dress(if climbing then "idle" else "climb")
				if not climbing and not flight then
					launchAt = clock
				end
			end
			-- Integrate the changing beat rate analytically, including across a long frame.
			local target = if dressed == "climb" then 1 else 0
			local prior = climbBlend
			climbBlend = target + (prior - target) * math.exp(-dt * 10)
			local blendedTime = target * dt + (prior - climbBlend) / 10
			local launch = if flight then flight.launch else nil
			local kick = impulse(if launch then launch else clock - launchAt)

			-- Wings: a brisk 2.2 Hz hover beat, a faster high-V climb stroke; the outer primaries trail the arm.
			local speed = if energy > 2 then 1.25 elseif energy < 0.5 then 0.6 else 1
			flap += TAU * speed * (IDLE_HZ * dt + (CLIMB_HZ - IDLE_HZ) * blendedTime)
			-- Play six cels with eased reversals. The fan trails the body.
			-- Prep and braking select poses on this same grid.
			local sweep = math.sin(flap - 0.14)
			local prep = if flight then math.clamp(flight.prep, 0, 1) else 0
			sweep += (1 - sweep) * prep
			sweep += (-0.25 - sweep) * math.clamp(brake, 0, 1)
			showBeat(math.clamp(math.round(3.5 + sweep * 2.5 + flinch), 1, 6))

			-- One two-beat cycle: neck counterbalances the torso, then the tail follows.
			local sway = flap * 0.5
			local head = 2.25 * math.sin(sway - 0.4) - 0.75 * math.sin(flap)
			joints.H.Rotation = head - 2 * kick + 3 * flinch
			local amplitude = 10 + 6 * climbBlend
			for i, name in { "P1", "P2", "P3" } do
				joints[name].Rotation = amplitude * math.sin(sway - 0.7 - (i - 1) * 0.17) + 4 * kick
			end
			lid.Visible = elapsed % 3.6 >= 3.6 - BLINK

			-- The body rides each downstroke; the launch kicks it up.
			local bob = math.sin(flap) * (2.2 + 1.2 * climbBlend)
			model.Position = UDim2.fromOffset(0, bob + 3 * flinch - 14 * kick)
			model.Rotation = 1.3 * math.sin(flap - 0.6)

			-- Embers drift off the wingtips and the plume tips, gold cooling to orange as they fade.
			debt += math.min(dt, 0.25) * (4 + 6 * climbBlend)
			while debt >= 1 do
				debt -= 1
				local free: Ember? = nil
				for _, ember in embers do
					if ember.age >= ember.life then
						free = ember
						break
					end
				end
				if not free then
					debt = 0
					break
				end
				local source = SOURCES[emission % #SOURCES + 1]
				emission += 1
				local at = tipAt(source)
				local outward = at - (pose.pivots[source] or Vector2.zero) * CELL
				outward = if outward.Magnitude > 0 then outward.Unit else Vector2.new(0, 1)
				local ember = free :: Ember
				ember.position = at
				ember.velocity = outward * 7 + Vector2.new(emission % 3 - 1, -8 + 18 * climbBlend)
				ember.age, ember.life = 0, 0.55
				ember.frame.BackgroundColor3 = EMBER_GOLD
				ember.frame.BackgroundTransparency = 0
				ember.frame.Visible = true
			end
			for _, ember in embers do
				if ember.age < ember.life then
					ember.age += dt
					if ember.age >= ember.life then
						ember.frame.Visible = false
					else
						ember.position += ember.velocity * dt
						local u = ember.age / ember.life
						ember.frame.Position = UDim2.fromOffset(ember.position.X, ember.position.Y)
						ember.frame.BackgroundColor3 = EMBER_GOLD:Lerp(EMBER_ORANGE, u)
						ember.frame.BackgroundTransparency = math.clamp((u - 0.5) / 0.5, 0, 1)
					end
				end
			end
		end, { model = model, crouch = 4, rise = 5, pitch = 0, stopPitch = 7 })
end

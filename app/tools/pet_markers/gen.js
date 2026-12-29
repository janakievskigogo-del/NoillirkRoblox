// Noillirk altitude-ruler pet markers: one chunky, goofy-cute pixel sprite per mascot in Config.Mascots.
//
//   node tools/pet_markers/gen.js [preview.png]
//
// Each sprite is hand-drawn on a 14x14 grid ('.' is empty). The generator centres it on a 16x16 canvas and
// wraps the silhouette in a 1-art-pixel #0F172A outline, then writes src/client/PetMarkers.luau: per mascot, a
// palette and a list of solid rectangles (row runs merged downward), in art pixels. The ruler draws the local
// climber's pet at SCALE GUI pixels per art pixel (28 px of art inside a 32 px box, centred on the ruler line)
// from a pool of plain Frames on whole pixels, so it stays razor-sharp at any resolution and needs no image
// upload; rival climbers ride the line at 1x.
// With a path argument it also writes a zoomed preview sheet (not part of the game).

const fs = require("fs");
const path = require("path");
const { Img, encodePNG } = require("../world_art/raster");

const SIZE = 16;
const SCALE = 2; // GUI pixels per art pixel for the local climber's marker
const INNER = SIZE - 2;
const OUTLINE = "#0F172A";
const COMMON = { k: OUTLINE, w: "#FFFFFF" };

// prettier-ignore
const MARKERS = [
	{ id: "Capybara", pal: { B: "#B88560", D: "#7A5034", L: "#D9AC80", O: "#F6A23A", G: "#5FB84A", N: "#4A2E1E" }, rows: [
		"..........G...",
		".........OOO..",
		"........OOOOO.",
		"...BBBBBDBBBD.",
		"..BLLLBBBBBBB.",
		".BLLBBBBBBkBB.",
		".BLBBBBBBBBBBB",
		".BBBBBBBBBBBNN",
		".BBBBBBBBBBBB.",
		"..BBBBBBBBBB..",
		"..DD.DD.DD.DD.",
	] },
	{ id: "Krill", pal: { P: "#FF91B1", p: "#D9577A", l: "#FFD0E0", A: "#C2456A" }, rows: [
		"AA..A.........",
		"..AA.PPPP.....",
		"....PPkPPPP...",
		"....lPPPPPPP..",
		"......lpPPPPP.",
		".........pPPP.",
		"........lPPpP.",
		"........lPPPP.",
		"PP......lpPPP.",
		"PPP....lPPPpP.",
		".PPPpPPPpPPP..",
		"..PPPpPPpPP...",
		"...lPPpPPP....",
		".....lll......",
	] },
	{ id: "SkyFrog", pal: { G: "#81BC65", g: "#4F8A3A", L: "#C9E89A", r: "#F28CA0" }, rows: [
		"..GGG....GGG..",
		".GwwwG..GwwwG.",
		".GwkkGGGGkkwG.",
		".GGGGGGGGGGGG.",
		"GGGGGGGGGGGGGG",
		"GrrGGGGGGGGrrG",
		"GGkGGGGGGGGkGG",
		".GGkkkkkkkkGG.",
		".LLLLLLLLLLLL.",
		".gLLLLLLLLLLg.",
		"..gg......gg..",
	] },
	{ id: "Snail", pal: { S: "#E9B25A", s: "#B07A2A", l: "#FFDD99", H: "#C8BBA0", h: "#9C8C70" }, rows: [
		"..........k..k",
		"..........H..H",
		"...SSSSS..H..H",
		"..SllllsS.HHHH",
		".SlSSSSlsS.HkH",
		".SlSsssSlsS.HH",
		".SlSslsSlsS.HH",
		".SlSssSSlsS.HH",
		".SlsSSSSlsS.HH",
		"..SllllllS.HHH",
		"...SSSSSSHHHHH",
		"hHHHHHHHHHHHHH",
		".hhhhhhhhhhhh.",
	] },
	{ id: "Ladybug", pal: { R: "#E5322E", l: "#FF8A80" }, rows: [
		".....kkkk.....",
		"....kwkkwk....",
		"...RRRkkRRR...",
		"..RlRRkkRRRR..",
		".RlkkRkkRkkRR.",
		".RRkkRkkRkkRR.",
		".RRRRRkkRRRRR.",
		".RkkRRkkRRkkR.",
		".RkkRRkkRRkkR.",
		"..RRRRkkRRRR..",
		"...RkkkkkkR...",
		"....kk..kk....",
	] },
	{ id: "Squirrel", pal: { F: "#C0652E", f: "#7E4219", c: "#F5D2A6" }, rows: [
		".ffff.........",
		"fFFFFf........",
		"fFccFFf...f...",
		"fFc.fFf..fFf..",
		"fFc..fF.fFFFf.",
		".fFc.fFfFFFkFF",
		"..fFcfFFFFFFFk",
		"...ffFFFFccFF.",
		".....fFFcccF..",
		".....fFFcccF..",
		".....fFFFccFf.",
		"......ff..ff..",
	] },
	{ id: "Bumblebee", pal: { Y: "#F7C628", y: "#D99A06", W: "#D6EEFF" }, rows: [
		".....WWW.WWW..",
		"....WwwWWwwWW.",
		"....WwWWWwWWW.",
		".....WWW.WWW..",
		"...YYkkYYkkYY.",
		"..YYYkkYYkkYYY",
		"kYYYYkkYYkkYkY",
		".YYYYkkYYkkYYY",
		"..yyykkyykkyy.",
		"...yykkyykky..",
	] },
	{ id: "Balloon", pal: { B: "#6FD3EA", b: "#3A9DC0", l: "#D2F6FF", s: "#CBD5E1", t: "#9DE6FF" }, rows: [
		"...BBBBBBB....",
		"..BllBBBBBB...",
		".BlBBBBBBBBB..",
		".BlBBBBBBBBB..",
		".BBBkBBBkBBB..",
		".BBBtBBBBBBB..",
		".BBBBBkkkBBB..",
		"..BBBkBBBkB...",
		"...BBBBBBb....",
		".....bbb......",
		"......s.......",
		".......s......",
		"......s.......",
		".....s........",
	] },
	{ id: "Monarch", pal: { O: "#F59E0B", o: "#EA580C" }, rows: [
		"...k......k...",
		"....k....k....",
		".OOOO.kk.OOOO.",
		"OOOOOOkkOOOOOO",
		"OOkOOOkkOOOkOO",
		"OOOkOOkkOOkOOO",
		".OOOkOkkOkOOO.",
		"..oooOkkOooo..",
		"..OOOOkkOOOO..",
		".OOkOOkkOOkOO.",
		".wOOOokkoOOOw.",
		"..wOO.kk.OOw..",
	] },
	{ id: "MossTurtle", pal: { S: "#4E9F48", s: "#2E6E2E", m: "#A8D45A", H: "#C3C97E", h: "#7C7A3E" }, rows: [
		"...mmmmmm.....",
		"..mmSmSSmm....",
		".mSSsSSsSSm...",
		".SSsSSsSSsS.HH",
		"SsSSsSSsSSsSHk",
		"SSSSSSSSSSSHHH",
		"hhhhhhhhhhhhH.",
		".HH.HH..HH.HH.",
	] },
	{ id: "Macaw", pal: { R: "#E0352A", r: "#A31F17", Y: "#FACC15", B: "#2E6BE6", b: "#1E3FA8", W: "#FFFFFF", g: "#3B4252" }, rows: [
		"......RRR.....",
		".....RRRRR....",
		"....RRWkWgg...",
		"....RRWWWggg..",
		"....RRRRWgg...",
		"...RRRRRR.....",
		"...RYYRRR.....",
		"..RYYYYRR.....",
		"..RBBYYRR.....",
		"..BBBBBRr.....",
		"...bBBBr......",
		"....RRr.......",
		".....RB.......",
		"......RB......",
	] },
	{ id: "HotAirBalloon", pal: { R: "#E8463C", r: "#B02A22", W: "#FFF4EC", N: "#9A6232", n: "#5E3A1A", s: "#7A5A3A" }, rows: [
		"....WWRRWW....",
		"...RWWRRWWr...",
		"..RRWWRRWWrr..",
		"..RwWWRRWWrr..",
		"..RRWWRRWWrr..",
		"..RRWWRRWWrr..",
		"...RWWRRWWr...",
		"....WWRRWW....",
		".....WRRW.....",
		".....s..s.....",
		".....s..s.....",
		".....NNNN.....",
		".....nnnn.....",
	] },
	{ id: "Dragonfly", pal: { C: "#2FD0C0", c: "#16877C", W: "#D4FBF6", V: "#9EEDE4" }, rows: [
		".....kCCk.....",
		".....CCCC.....",
		".VVV..CC..VVV.",
		"VWWWVVCCVVWWWV",
		".VWWWVCCVWWWV.",
		"..VVVVCCVVVV..",
		".VWWVVCCVVWWV.",
		"VWWWVVCCVVWWWV",
		".VVV..CC..VVV.",
		"......Cc......",
		"......Cc......",
		"......Cc......",
		"......cc......",
	] },
	{ id: "Owl", pal: { B: "#8A6440", b: "#5E4128", L: "#D9B88E", O: "#F59E0B" }, rows: [
		".bb........bb.",
		".bBBBBBBBBBBb.",
		"BBwwwwBBwwwwBB",
		"BwwkkwwwwkkwwB",
		"BwwkkwOOwkkwwB",
		"BBwwwwOOwwwwBB",
		"BBBBBBBBBBBBBB",
		"BBLLbLLLLbLLBB",
		"BBLbLLbLLLbLBB",
		".BLLLbLLbLLLB.",
		".BBLLLLLLLLBB.",
		"..BBBBBBBBBB..",
		"...OO....OO...",
	] },
	{ id: "NimbusAlpaca", pal: { W: "#FFFFFF", l: "#E6D4FF", L: "#B9A3F0", p: "#F9A8D4" }, rows: [
		".........L..L.",
		".........lWWl.",
		"........lWWWWl",
		"........WkWWkW",
		"........WWppWW",
		".........WWWW.",
		"..lWl.l..lWW..",
		".lWWWlWllWWl..",
		"lWWWWWWWWWWWl.",
		"lWWlWWWWlWWWl.",
		".lWWWWlWWWWWl.",
		"..lllllllll...",
		"..LL.LL.LL.LL.",
	] },
	{ id: "GoldenEagle", pal: { D: "#6B4423", d: "#3F2814", W: "#FFFFFF", s: "#D7DEE8", Y: "#FACC15", y: "#C99A06" }, rows: [
		".......WWWW...",
		"......WWWWWW..",
		"......WWkWWYY.",
		".....sWWWWYYYy",
		".....DsWWW..y.",
		"....DDDsss....",
		"...DDdDDDD....",
		"..DDdDDdDD....",
		".DDdDDdDDD....",
		"DDdDDdDDDD....",
		".DDDdDDDD.....",
		"...DDDDD......",
		"....YY.YY.....",
	] },
	{ id: "Stork", pal: { W: "#FFFFFF", s: "#CBD5E1", O: "#F97316" }, rows: [
		".......WWW....",
		"......WWkWOOOO",
		"......WWWW....",
		".......WW.....",
		".......WW.....",
		".......WW.....",
		"....sWWWW.....",
		"..kksWWWWW....",
		".kkksWWWWW....",
		"..kkksssss....",
		".......O......",
		".......O......",
		"......OO......",
	] },
	{ id: "Airship", pal: { G: "#D49A48", g: "#9C6A2A", l: "#F4D08A", F: "#8B5A2B", n: "#5E3A1A", Y: "#FDE68A" }, rows: [
		"F.............",
		"FF..llllll....",
		"FFlGGGGGGGGG..",
		".GGlllGGGGGGG.",
		"FGGGGGGGGGGGGG",
		"FGgGGgGGgGGGGG",
		"FFggggggggggg.",
		"F..gggggggg...",
		".....nnnn.....",
		".....nYYn.....",
		"......nn......",
	] },
	{ id: "JellyPuff", pal: { P: "#F0A8E0", p: "#C77DD8", l: "#FFE4F6", T: "#E080EE" }, rows: [
		"....PPPPPP....",
		"..PPllPPPPPP..",
		".PPlPPPPPPPPP.",
		".PlPPPPPPPPPP.",
		"PPPPkPPPPkPPPP",
		"PPPPPPkkPPPPPP",
		"pppppppppppppp",
		".T..T..T..T...",
		"..T..T..T..T..",
		".T..T..T..T...",
		"..T..T..T..T..",
		"..T.....T.....",
	] },
	{ id: "Axolotl", pal: { P: "#F7B8CC", p: "#E0408E", l: "#FFE4EE" }, rows: [
		"pp..........pp",
		".pp.PPPPPP.pp.",
		"pp.PPPPPPPP.pp",
		".pPPPPPPPPPPp.",
		"pPPkkPPPPkkPPp",
		".PPkkPPPPkkPP.",
		".PPPPPPPPPPPP.",
		".PPPPkPPkPPPP.",
		"..PPPPkkPPPP..",
		"..PPPPPPPPPP..",
		"...PllllllP...",
		"...PP....PP...",
	] },
	{ id: "CloudShiba", pal: { T: "#E39A52", t: "#B06A2A", c: "#FFF3DC", p: "#F9A8D4" }, rows: [
		"..T.......T...",
		".TpT.....TpT..",
		".TTTTTTTTTTT..",
		"TTTkTTTTTkTTT.",
		"TccTTTTTTTccT.",
		"TcccccckcccccT",
		".TccckkkcccT..",
		"..TcccccccT.TT",
		"..TTcccccTT..T",
		"..TTTcccTTT.TT",
		"..TTTTTTTTTTT.",
		"...tt.....tt..",
	] },
	{ id: "PrismOwl", pal: { L: "#C4B5FD", l: "#9B7FEA", C: "#67E8F9", c: "#22B8D0", O: "#FACC15" }, rows: [
		".ll........ll.",
		".lLLLLLLLLLLl.",
		"LLCCCCLLCCCCLL",
		"LCwwkCCCwwkCCL",
		"LCwkkCOOCwkkCL",
		"LLCCCCOOCCCCLL",
		"LLLLLLLLLLLLLL",
		"LLwwCwwCwwCwLL",
		"LLwCwwCwwCwwLL",
		".LwwCwwCwwCwL.",
		".LLwwwwwwwwLL.",
		"..LLLLLLLLLL..",
		"...OO....OO...",
	] },
	{ id: "Satellite", pal: { B: "#4F86E8", b: "#2A4FA8", l: "#A8C8FF", P: "#1E3A8A", C: "#60A5FA", s: "#CBD5E1", Y: "#FDE047" }, rows: [
		"......Y.......",
		"......s.......",
		".....bBBb.....",
		"PPPP.BlBB.PPPP",
		"CPCPsBBBBsCPCP",
		"PPPP.BBBb.PPPP",
		"CPCPsBBbbsCPCP",
		"PPPP.bbbb.PPPP",
		"......ss......",
		".....s..s.....",
	] },
	{ id: "Thundercloud", pal: { G: "#8C96C8", g: "#5A6296", l: "#C9CFEA", Y: "#FACC15" }, rows: [
		"....lll.......",
		"...lGGGl.ll...",
		"..lGGGGGlGGl..",
		".lGGGGGGGGGGl.",
		"lGGkGGGGGkGGGl",
		"GGGGGGGGGGGGGG",
		"gGGGGGkkGGGGGg",
		".gggggggggggg.",
		"......YY......",
		".....YY.......",
		"....YYYY......",
		"......YY......",
		".....YY.......",
		".....Y........",
	] },
	{ id: "FlyingSaucer", pal: { T: "#1FB5A8", t: "#0F766E", C: "#7FF0E8", D: "#BAE6FD", d: "#7DD3FC", Y: "#FDE047" }, rows: [
		".....DDDD.....",
		"....DwDDDd....",
		"....DDDDdd....",
		"..TTTTTTTTTT..",
		".TTTTTTTTTTTT.",
		"TTYTTCTTCTTYTT",
		".tttttttttttt.",
		"...tttttttt...",
	] },
	{ id: "Albatross", pal: { W: "#FFFFFF", s: "#CBD5E1", c: "#334155", Y: "#FACC15" }, rows: [
		"c............c",
		"cc..........cc",
		".cs...WW...sc.",
		".css.WWWW.ssc.",
		"..cssWkWkssc..",
		"...ssWYYWss...",
		"....sWWWWs....",
		"......WW......",
	] },
	{ id: "SolarKoi", pal: { O: "#F5872A", o: "#C2410C", G: "#FACC15", W: "#FFF1DE" }, rows: [
		".......GGG....",
		"......GOOOO...",
		"OO...OOWOOOO..",
		"OGO.OWOOOOkOO.",
		"OOGOOOOGGOOOOO",
		"OGOOOOGGOOOOOW",
		"OO.oOOOOOOOOo.",
		".....ooOOOoo..",
		".......ooo....",
	] },
	{ id: "Phoenix", pal: { R: "#E0301E", r: "#A31A10", O: "#F97316", Y: "#FACC15" }, rows: [
		".....Y..Y.....",
		"OY...YRRY...YO",
		"ROY.RkRRkR.YOR",
		"RROY.RYYR.YORR",
		".RROYRRRRYORR.",
		"..RROORROORR..",
		"...RRRRRRRR...",
		".....RRRR.....",
		"....ORYYRO....",
		"...O.YRRY.O...",
		"..Y..O..O..Y..",
		".....Y..Y.....",
	] },
	{ id: "SkyWhale", pal: { B: "#5879CB", b: "#3A55A0", P: "#DDE8FF", S: "#9FD8FF" }, rows: [
		"........S.S...",
		"B........S....",
		"BB..BBBBBBBB..",
		".BBBBBwBBBBBB.",
		"..BBBBBBBBBkBB",
		"..BBwBBBBBBBBB",
		"..BPPPPPPPPPPB",
		"...PPPPPPPPPP.",
		"....bbbbbbbb..",
	] },
	{ id: "SkyDragon", pal: { G: "#3DBA78", g: "#1F7A4C", H: "#FDF1C8", Y: "#FDE68A" }, rows: [
		"........H..H..",
		"........GGGG..",
		".......GGkGGGG",
		"........GGGGGg",
		".........GG...",
		"....gGGGGGG...",
		"...GGYYYYg....",
		"...GG.........",
		"...GGGGGGG....",
		"....gYYYYGG...",
		".........GG...",
		".....GGGGGG...",
		"...GGYYYgg....",
		"..GG..........",
	] },
	{ id: "CometGecko", pal: { B: "#3B82F6", C: "#68D7F2", l: "#C8F4FF", Y: "#FDE047" }, rows: [
		"...........Y..",
		"..........YYY.",
		"...........Y..",
		"..........B...",
		".........B....",
		"..........B...",
		".........BB...",
		"..CCC...BB....",
		".CCkCCBBBB....",
		"CCCCCCCBlB....",
		".lCCClCCCC....",
		"..C.CC..BB....",
		".CC..C..B.B...",
	] },
	{ id: "VoidCore", pal: { V: "#3B0764", v: "#6B21A8", O: "#F97316", Y: "#FFB347" }, rows: [
		".....vvvv.....",
		"...vVVVVVVv...",
		"..vVVkkkkVVv..",
		"OOYVkkkkkkVYOO",
		"OYYOOkkkkOOYYO",
		".OOOYYYYYYOOO.",
		"..vVVkkkkVVv..",
		"...vVVVVVVv...",
		".....vvvv.....",
	] },
	{ id: "MoonFisher", pal: { Y: "#FACC15", y: "#CA9A08", B: "#B88560", L: "#D9AC80", R: "#8B5A2B", s: "#E2E8F0" }, rows: [
		"..YYYY.......R",
		".YYyy.......Rs",
		"YYy........R.s",
		"YY...BBB..R..s",
		"YY..BBBBBR...s",
		"YY..BkBBR....k",
		"YYy.BLLB......",
		"YYYyBBBBB.....",
		".YYYYYYyy.....",
		"..YYYYYYYYYY..",
		"....YYYYYY....",
	] },
	{ id: "BoneDragon", pal: { I: "#F2EBD5", i: "#C9BD98", V: "#9B5CF6" }, rows: [
		"..ii..........",
		"...iI.........",
		"....IIIIII....",
		"...IIIIIIIII..",
		"..IIkkIIIIIIII",
		"..IkVkIIIIIIII",
		"..IIkIIIIIiIII",
		"...IIIIIkIkIk.",
		"....iIIi.i.i..",
		"....IIIIIIIII.",
	] },
	{ id: "StarAngler", pal: { P: "#6E68C5", p: "#463E96", l: "#A8A2EE", Y: "#FDE047", s: "#3A3470" }, rows: [
		"...........Y..",
		".......ssssYY.",
		"......s....Y..",
		"..PPPPPP......",
		".PPlPPPPPP....",
		"PPlPPPPkPPP...",
		"PPPPPPPPPPPP..",
		"pPPPPPPwkwkwP.",
		"ppPPPPPwwwwwP.",
		".pppPPPPPPPP..",
		"..pppppppp....",
	] },
	{ id: "RedBalloon", pal: { R: "#D81B3C", r: "#9F1239", l: "#FFA8B8", s: "#CBD5E1", P: "#FF7A9A" }, rows: [
		"...RRRRRRR....",
		"..RllRRRRRR...",
		".RlRRRRRRRRR..",
		".RlRkRRRkRRR..",
		".RRRkRRRkRRR..",
		".RRRRRRRRRRR..",
		".RRkRRRRRkRR..",
		"..RRkkkkkRR...",
		"...RRRPPRr....",
		".....rrr......",
		"......s.......",
		".......s......",
		"......s.......",
		".....s........",
	] },
	// Noillirk Prime: a winged purple-and-white serpentine sky dragon (never a golden capybara): curved gold
	// horns, white face with a purple brow and orange dot eyes, starlight wings (lavender, cream, gold, cyan),
	// an S-curved violet / silver-white body with gold dorsal spines, and a fanned gold-and-purple tail tip.
	{ id: "NoillirkPrime", pal: { V: "#8B5CF6", v: "#6234C8", W: "#FFFBEB", s: "#DCE3EE", Y: "#FACC15", C: "#38BDF8", L: "#C4B5FD", O: "#F97316" }, rows: [
		"L..Y......Y..L",
		"LL..Y....Y..LL",
		"LWL.YVVVVY.LWL",
		"LCWLVWWWWVLWCL",
		"LWYWVOWWOVWYWL",
		".LCWVWkkWVWCL.",
		"..LLL.VWW.LLL.",
		"......VWWY....",
		".......VWWY...",
		".......VWWY...",
		"......VWWV....",
		"....YVWWV.....",
		"...YVWWV......",
		".YVYVV........",
	] },
	{ id: "AstralSovereign", pal: { V: "#7965CF", v: "#4C3A9A", Y: "#FACC15", y: "#C9960A", C: "#A5F3FC", W: "#FFFFFF" }, rows: [
		"....Y.YY.Y....",
		"Y...YYYYYY...Y",
		"VY..VVVVVV..YV",
		"VVY.WkVVkW.YVV",
		"VCVYVVVVVVYVCV",
		".VVVVVYYVVVVV.",
		"..VCVVVVVVCV..",
		"...VvVVVVvV...",
		".....VYYV.....",
		"....vV..Vv....",
		"....YY..YY....",
	] },
	{ id: "TungTungSahur", pal: { N: "#BD8150", n: "#7A5230", L: "#DDAA74", C: "#5E3A1A", W: "#FFFFFF" }, rows: [
		"...NNNNNN.....",
		"..NLLLLLNN....",
		"..NWWNNWWN....",
		"..WWkWWkWWN...",
		"..NWWNNWWN....",
		"..NNNNNNNN..C.",
		"..NkkkkkkN.CCC",
		"..NNNNNNNNNCC.",
		"..NnNNnNNN....",
		"..NNNNNNNN....",
		"..NnNNnNNN....",
		"..NN....NN....",
		"..nn....nn....",
	] },
	// The starter pet, not a roster mascot: one marker for all of its stages (Catalog.isEgg).
	{ id: "CrackedEgg", pal: { E: "#F6E6C8", e: "#D3AD7F" }, rows: [
		".....EEE......",
		"....EEEEEE....",
		"...EEEEEEEe...",
		"..EEEEEEEEe...",
		"..EEEEkEEEee..",
		".EEEEkEEEEee..",
		".EEEEEkEEEee..",
		".EEEEkEEEeee..",
		".EEEEEEEEeee..",
		"..EEEEEEeee...",
		"...EEEeeee....",
	] },
];

function hexRgb(h) {
	const v = parseInt(h.slice(1), 16);
	return [(v >> 16) & 255, (v >> 8) & 255, v & 255];
}

// Returns a 16x16 grid of hex colours (null = empty): the art centred, wrapped in a 1px outline.
function rasterize(m) {
	const pal = { ...COMMON, ...m.pal };
	if (m.rows.length > INNER) throw new Error(`${m.id}: ${m.rows.length} rows (max ${INNER})`);
	let x0 = INNER, x1 = -1, y0 = INNER, y1 = -1;
	m.rows.forEach((row, y) => {
		if (row.length > INNER) throw new Error(`${m.id}: row ${y} is ${row.length} wide (max ${INNER}): "${row}"`);
		for (let x = 0; x < row.length; x++) {
			const ch = row[x];
			if (ch === ".") continue;
			if (!pal[ch]) throw new Error(`${m.id}: row ${y} uses '${ch}' with no palette entry`);
			x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y);
		}
	});
	const w = x1 - x0 + 1, h = y1 - y0 + 1;
	// Centre the art (plus its outline) on the canvas; odd leftovers go right / down.
	const ox = 1 + Math.floor((INNER - w) / 2) - x0;
	const oy = 1 + Math.floor((INNER - h) / 2) - y0;
	const grid = Array.from({ length: SIZE }, () => Array(SIZE).fill(null));
	m.rows.forEach((row, y) => {
		for (let x = 0; x < row.length; x++) if (row[x] !== ".") grid[y + oy][x + ox] = pal[row[x]];
	});
	// 1px outline: every empty cell touching the silhouette (orthogonally or diagonally) turns #0F172A, so
	// thin strokes (strings, legs, antennae) read as bold chunky pixels.
	const filled = grid.map((r) => r.map((c) => c !== null));
	for (let y = 0; y < SIZE; y++) for (let x = 0; x < SIZE; x++) {
		if (filled[y][x]) continue;
		let near = false;
		for (let dy = -1; dy <= 1 && !near; dy++) for (let dx = -1; dx <= 1; dx++) {
			const yy = y + dy, xx = x + dx;
			if (yy >= 0 && xx >= 0 && yy < SIZE && xx < SIZE && filled[yy][xx]) { near = true; break; }
		}
		if (near) grid[y][x] = OUTLINE;
	}
	return grid;
}

// Row runs of one colour, merged downward into rectangles when the next row repeats the same run.
function rectangles(grid) {
	const open = new Map(); // "x,w,c" -> rect still growing
	const rects = [];
	for (let y = 0; y < SIZE; y++) {
		const runs = [];
		for (let x = 0; x < SIZE; ) {
			const c = grid[y][x];
			if (!c) { x++; continue; }
			let e = x;
			while (e + 1 < SIZE && grid[y][e + 1] === c) e++;
			runs.push({ x, w: e - x + 1, c });
			x = e + 1;
		}
		const next = new Map();
		for (const r of runs) {
			const key = `${r.x},${r.w},${r.c}`;
			const prev = open.get(key);
			if (prev) { prev.h++; next.set(key, prev); open.delete(key); }
			else { const rect = { x: r.x, y, w: r.w, h: 1, c: r.c }; rects.push(rect); next.set(key, rect); }
		}
		open.clear();
		for (const [k, v] of next) open.set(k, v);
	}
	return rects;
}

function luauModule(entries) {
	const lines = [
		"--!strict",
		"-- GENERATED by tools/pet_markers/gen.js. Do not edit by hand: change the sprite grids there and rerun",
		"-- `node tools/pet_markers/gen.js`.",
		"--",
		`-- One ${SIZE}x${SIZE} chunky pixel marker per mascot for the altitude ruler. palette: hex colours; rects: flat`,
		"-- x, y, w, h, colour-index quintuples in art pixels (top-left origin), drawn as plain Frames. Colour 1 is",
		"-- the outline: those rects are the solid silhouette, drawn under every other colour. The local climber's",
		`-- marker is drawn at scale (${SCALE}) GUI pixels per art pixel: a ${SIZE * SCALE}x${SIZE * SCALE} box centred on the ruler line.`,
		"",
		"export type Marker = { palette: { string }, rects: { number } }",
		"",
		"-- stylua: ignore",
		"local PetMarkers: { size: number, scale: number, outline: string, markers: { [string]: Marker } } = {",
		`\tsize = ${SIZE},`,
		`\tscale = ${SCALE},`,
		`\toutline = "${OUTLINE.slice(1)}",`,
		"\tmarkers = {",
	];
	for (const e of entries) {
		lines.push(`\t\t${e.id} = {`);
		lines.push(`\t\t\tpalette = { ${e.palette.map((c) => `"${c.slice(1)}"`).join(", ")} },`);
		const flat = e.rects.map((r) => `${r.x}, ${r.y}, ${r.w}, ${r.h}, ${e.palette.indexOf(r.c) + 1}`);
		const chunks = [];
		for (let i = 0; i < flat.length; i += 8) chunks.push("\t\t\t\t" + flat.slice(i, i + 8).join(", ") + ",");
		lines.push("\t\t\trects = {", ...chunks, "\t\t\t},");
		lines.push("\t\t},");
	}
	lines.push("\t},", "}", "", "return PetMarkers", "");
	return lines.join("\n");
}

function main() {
const root = path.join(__dirname, "..", "..");
const entries = MARKERS.map((m) => {
	const grid = rasterize(m);
	// Two layers: the whole silhouette (art + outline) as a few solid #0F172A blocks underneath, then only the
	// coloured cells on top (dark detail pixels like eyes are already covered by the base). Far fewer Frames.
	const base = rectangles(grid.map((r) => r.map((c) => (c ? OUTLINE : null))));
	const colour = rectangles(grid.map((r) => r.map((c) => (c && c !== OUTLINE ? c : null))));
	const rects = [...base, ...colour];
	const palette = [OUTLINE];
	for (const r of colour) if (!palette.includes(r.c)) palette.push(r.c);
	// Repaint both layers in order and make sure they reproduce the sprite exactly.
	const paint = Array.from({ length: SIZE }, () => Array(SIZE).fill(null));
	for (const r of rects) for (let y = r.y; y < r.y + r.h; y++) for (let x = r.x; x < r.x + r.w; x++) paint[y][x] = r.c;
	for (let y = 0; y < SIZE; y++) for (let x = 0; x < SIZE; x++)
		if (paint[y][x] !== grid[y][x]) throw new Error(`${m.id}: layered rects differ from the sprite at ${x},${y}`);
	return { id: m.id, grid, rects, palette };
});
fs.writeFileSync(path.join(root, "src", "client", "PetMarkers.luau"), luauModule(entries));
const most = Math.max(...entries.map((e) => e.rects.length));
console.log(`markers: ${entries.length}, rects per marker: max ${most}, mean ${(entries.reduce((a, e) => a + e.rects.length, 0) / entries.length).toFixed(1)}`);

// Optional preview: every marker zoomed on a ruler-blue tile, 8 per row, in Config order.
const out = process.argv[2];
if (out) {
	const Z = 8, PAD = 6, COLS = 8;
	const cell = SIZE * Z + PAD * 2;
	const rows = Math.ceil(entries.length / COLS);
	const img = new Img(COLS * cell, rows * cell);
	const bg = hexRgb("#1E2A44");
	for (let y = 0; y < img.h; y++) for (let x = 0; x < img.w; x++) img.set(x, y, ((Math.floor(x / cell) + Math.floor(y / cell)) % 2) ? bg : [40, 54, 84]);
	entries.forEach((e, i) => {
		const cx = (i % COLS) * cell + PAD, cy = Math.floor(i / COLS) * cell + PAD;
		for (let y = 0; y < SIZE; y++) for (let x = 0; x < SIZE; x++) {
			const c = e.grid[y][x];
			if (!c) continue;
			const rgb = hexRgb(c);
			for (let a = 0; a < Z; a++) for (let b = 0; b < Z; b++) img.set(cx + x * Z + a, cy + y * Z + b, rgb);
		}
	});
	fs.writeFileSync(out, img.png ? img.png() : encodePNG(img.w, img.h, img.d));
	console.log(`preview: ${out}`);
}

}

if (require.main === module) main();

module.exports = { MARKERS, rasterize, rectangles };

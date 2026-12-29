// node src/build.js -> writes the one-file preview (index.html). Art kit, fonts and pets come from the older previews.
const fs=require('fs'),p=require('path'),at=(...a)=>p.join(__dirname,...a),r=(...a)=>fs.readFileSync(at(...a),'utf8');
const b64=(m,...a)=>`data:image/${m};base64,`+fs.readFileSync(at(...a)).toString('base64');
const gui=r('../../gui_preview/src/page.html'),cut=(a,b)=>{const i=gui.indexOf(a),j=gui.indexOf(b,i);if(i<0||j<0)throw Error('gui_preview changed: '+a);return gui.slice(i,j)};
// every pet's own 16x16 marker, read from the game
const lua=r('../../../src/client/PetMarkers.luau'),PETS={};for(const m of lua.matchAll(/\t\t(\w+) = \{\s*palette = \{([^}]*)\},\s*rects = \{([^}]*)\}/g))PETS[m[1]]={p:m[2].match(/\w{6}/g).map(x=>'#'+x),r:m[3].match(/\d+/g).map(Number)};
if(!PETS.Capybara||!PETS.Phoenix)throw Error('PetMarkers changed shape');
const out=r('page.html').replace('/*FONTS*/',()=>r('../../gui_preview/src/fonts.css')).replace('/*ART*/',()=>r('../../gui_preview/src/art.js'))
 .replace('/*KIT*/',()=>cut('const INK=','\n// ---- the climb HUD')+'\n'+cut('function petMark(){','\nconst Q=')).replace('/*PET*/',()=>r('../../egg_preview/src/pet.js')).replace('/*RANKS*/',()=>r('ranks.js')).replace('/*TRADE*/',()=>'const PETS='+JSON.stringify(PETS)+';\n'+r('trade.js'))
 .replace('/*BG*/',()=>b64('jpeg','../../gui_preview/art/bg_forest.jpg')).replace('/*HOME*/',()=>b64('png','../../../assets/home/Home.png')).replace('/*BADGES*/',()=>b64('png','../art/badges.png'));
for(const m of out.matchAll(/<script>([\s\S]*?)<\/script>/g))new(require('vm').Script)(m[1]); // stop here if a script does not parse
fs.writeFileSync(at('../index.html'),out);

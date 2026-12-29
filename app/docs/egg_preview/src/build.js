// node src/build.js -> writes the one-file preview (index.html). Fonts, frame art and the climb screen come from ../gui_preview.
const fs=require('fs'),p=require('path'),at=(...a)=>p.join(__dirname,...a),r=(...a)=>fs.readFileSync(at(...a),'utf8');
const b64=(m,...a)=>`data:image/${m};base64,`+fs.readFileSync(at(...a)).toString('base64');
const gui=r('../../gui_preview/src/page.html');
const cut=(a,b)=>{const i=gui.indexOf(a),j=gui.indexOf(b,i);if(i<0||j<0)throw Error('gui_preview changed: '+a);return gui.slice(i,j)};
const kit=cut('const LOC=','\nconst SCR=')+'\nconst W=1454,H=764,img={};\n'+cut('const INK=','result(k,L){')+'};\n';
// on the height ruler the marker is the pet the player has
const MARK="function petMark(){if(S.stage<4){const a=new Art(16,16);a.sprite(['....KKKK....','...KwwwwK...','..KwwwwwwK..','..KwwwwwsK..','.KwwwwKwwsK.','.KwwwKwwwsK.','.KwwwwKwwsK.','.KwwwKwwssK.','.KwwwwwwssK.','..KwwwsssK..','...KKKKKK...'],2,3,{K:'#0F172A',w:'#f6e6c8',s:'#d3ad7f'});return a}";
const out=r('page.html')
 .replace('/*FONTS*/',()=>r('../../gui_preview/src/fonts.css')).replace('/*ART*/',()=>r('../../gui_preview/src/art.js')).replace('/*KIT*/',()=>kit.replace('function petMark(){',()=>MARK).replace("put('mk',petMark","put('mk'+(S.stage>3),petMark")).replace('/*PET*/',()=>r('pet.js'))
 .replace('/*BG*/',()=>b64('jpeg','../../gui_preview/art/bg_forest.jpg')).replace('/*HOME*/',()=>b64('png','../../../assets/home/Home.png'));
for(const m of out.matchAll(/<script>([\s\S]*?)<\/script>/g))new(require('vm').Script)(m[1]); // stop here if a script does not parse
fs.writeFileSync(at('../index.html'),out);

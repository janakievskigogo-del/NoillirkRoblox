// node src/build.js -> ../index.html. The approved lobby preview's page (../calm_preview) with rewards.js added.
const fs=require('fs'),p=require('path'),at=(...a)=>p.join(__dirname,...a);
let s=fs.readFileSync(at('../../calm_preview/index.html'),'utf8');
const swap=(a,b)=>{if(s.split(a).length!==2)throw Error('found '+(s.split(a).length-1)+'x: '+a);s=s.replace(a,()=>b)};
const cut=(a,b,n)=>{const i=s.indexOf(a),j=s.indexOf(b,i);if(i<0||j<0)throw Error('cut '+a);s=s.slice(0,i)+n+s.slice(j)};
swap('<title>Noillirk lobby after your drawing','<title>Noillirk rewards, 3 dots menu and sliders');
swap("set:{sound:true,motion:false,trade:true}","set:{music:.7,sfx:1,motion:false,trade:true},tab:q.get('tab')||'playtime',menu:q.get('menu')==='1',where:q.get('where')||'both',boost:q.get('boost')||'on'");
swap("txt(fr?'0':'12,480'","txt(fr?'0':money()");
swap('const VIEWS={',fs.readFileSync(at('rewards.js'),'utf8')+"\nconst VIEWS={rewards(){lobby();rewards();topRow()},");
swap("market(){lobby();market()}","market(){lobby();market();topRow()}");
swap("const lobbyWin=()=>S.phone?{cx:300,w:490}","const lobbyWin=()=>S.dev==='tall'?{cx:187.5,w:361}:S.phone?{cx:300,w:490}");
swap("call?'WANTS TO TRADE'","call?S.dev==='tall'?'TRADE?':'WANTS TO TRADE'");
swap(" {const[x,y,w,h]=L.wallet;src('Balance')(x,y,w,h);txt(fr"," if(!tidy()){const[x,y,w,h]=L.wallet;src('Balance')(x,y,w,h);txt(fr");
swap("x=cx-w/2,y=Math.round((L.h-h)/2+(m?18:10)),rh=","x=cx-w/2,y=S.dev==='phone'?68:Math.round((L.h-h)/2+(m?18:10)),rh=");
cut('<div id="bar">','<script>','<div id="bar"><div class="g" id="views"><span>Show</span></div><div class="g" id="wheres"><span>Market</span></div><div class="g" id="boosts"><span>Friend boost</span></div><div class="g" id="devs"><span>Screen</span></div><div class="g"><button id="fresh" aria-pressed="false">New player</button><button id="again">Start over</button></div></div>\n');
cut("for(const[v,l]of[['lobby','Lobby'],['setup'","const spot=",`for(const[v,l]of[['lobby','Lobby'],['menu','3 dots open'],['playtime','Playtime'],['daily','Daily'],['community','Community'],['settings','Settings']])add('views',l,v,()=>{S.fresh=false;S.menu=v==='menu';if(['playtime','daily','community'].includes(v)){S.tab=v;set('rewards')}else set(v==='menu'?'lobby':v)});
for(const[v,l]of[['both','Left and in the 3 dots'],['menu','Only in the 3 dots']])add('wheres',l,v,()=>{S.where=v;sync()});
for(const[v,l]of[['on','With'],['off','Without']])add('boosts',l,v,()=>{S.boost=v;sync()});
for(const[v,l]of[['pc','Computer'],['phone','Phone sideways'],['tall','Phone upright']])add('devs',l,v,()=>{S.dev=v;S.phone=v!=='pc';sync()});
$('fresh').onclick=()=>{S.fresh=!S.fresh;S.menu=false;S.view='lobby';S.mode='Classic';sync()};$('again').onclick=()=>{fill();sync()};
`);
cut('function sync(){','\nconst add=',"function sync(){const now=S.view==='rewards'?S.tab:S.view==='lobby'&&S.menu?'menu':S.view;for(const[i,k]of[['views',now],['wheres',S.where],['boosts',S.boost],['devs',S.dev]])for(const b of $(i).querySelectorAll('button'))b.setAttribute('aria-pressed',b.dataset.v===k);$('fresh').setAttribute('aria-pressed',S.fresh)}");
// sliders: press, drag, let go
swap("cv.onclick=e=>{const b=spot(e);if(b){b.go();sync()}}","let held=null;cv.onpointerdown=e=>{const b=spot(e);if(b&&b.key.startsWith('drag')){held=b;cv.setPointerCapture(e.pointerId);slide(e)}};const slide=e=>{const r=cv.getBoundingClientRect(),x=(e.clientX-r.left)/r.width*cv.width/RES;S.set[held.key.slice(4)]=Math.round(Math.min(1,Math.max(0,(x-held.x-SLIDE)/(held.w-2*SLIDE)))*20)/20};cv.addEventListener('pointermove',e=>{if(held)slide(e)});cv.onpointerup=cv.onpointercancel=()=>held=null;cv.onclick=e=>{const b=spot(e);if(b)b.go();else if(S.view==='lobby')S.menu=false;sync()}");
swap('#cv{display:block;border-radius:6px;touch-action:manipulation}','#cv{display:block;border-radius:6px;touch-action:none}');
for(const m of s.matchAll(/<script>([\s\S]*?)<\/script>/g))new(require('vm').Script)(m[1]);
fs.writeFileSync(at('../index.html'),s);console.log('ok',s.length);

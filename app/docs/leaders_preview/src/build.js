// node src/build.js -> ../index.html. The approved rewards preview's page with the TOP 100 (leaders.js) added.
const fs=require('fs'),p=require('path'),at=(...a)=>p.join(__dirname,...a);
let s=fs.readFileSync(at('../../rewards_preview/index.html'),'utf8');
const swap=(a,b)=>{if(s.split(a).length!==2)throw Error('found '+(s.split(a).length-1)+'x: '+a);s=s.replace(a,()=>b)};
const last=(a,b)=>{const i=s.lastIndexOf(a);if(i<0)throw Error('last '+a);s=s.slice(0,i)+b+s.slice(i+a.length)};
const cut=(a,b,n)=>{const i=s.indexOf(a),j=s.indexOf(b,i);if(i<0||j<0)throw Error('cut '+a);s=s.slice(0,i)+n+s.slice(j)};
swap('<title>Noillirk rewards, 3 dots menu and sliders','<title>Noillirk TOP 100');
swap("where:q.get('where')||'both'","where:'menu',board:q.get('board')||'rank',period:q.get('period')||'season',you:q.get('you')||'far',tile:q.get('tile')||'champ'");
swap('\nconst VIEWS={','\n'+fs.readFileSync(at('leaders.js'),'utf8').replace('/*CHAMPS*/{}',()=>fs.readFileSync(at('../art/champs.json'),'utf8'))+'\nconst VIEWS={leaders(){list_=null;lobby();leaders();topRow()},');
swap(" stands(L,px);\n const[pcx,z]"," stands(L,px);topTile(L,px);\n const[pcx,z]");
last(":capybara(t)}c.restore();",":(capybara(t),S.you==='first'&&crown(lb(S.board),CROWN[0],CROWN[1],CROWN[2]))}c.restore();");
swap("()=>{c.imageSmoothingEnabled=true;c.drawImage(wide(k+(S.mode===k?'On':''),286),x,Y,w,44*s);if(shut){c.fillStyle='rgba(10,14,22,.62)';c.fillRect(x+9*s,Y+6*s,w-18*s,31*s);padlock(x+w-24*s,Y+21*s,m?3:1.5)}}","()=>{modeTab(k,S.mode===k,x,Y,w,44*s,shut);if(shut)padlock(x+w-20*s,Y+21*s,m?3:1.5)}");
swap("set('rewards')},trade(){S.menu=false;set('market')}","set('lobby')},trade(){S.menu=false;set('lobby')}");
cut('<div id="bar">','<script>','<div id="bar"><div class="g" id="views"><span>Show</span></div><div class="g" id="tiles"><span>In the lobby</span></div><div class="g" id="yous"><span>You are</span></div><div class="g" id="devs"><span>Screen</span></div></div>\n');
cut("for(const[v,l]of[['lobby','Lobby'],['menu'","const spot=",`for(const[v,l]of[['lobby','Lobby'],['rank','Ranked'],['time','Time played'],['true','True Noillirk'],['robux','Robux spent']])add('views',l,v,()=>{S.fresh=false;S.menu=false;if(v==='lobby')set(v);else{S.board=v;set('leaders')}});
for(const[v,l]of[['champ','With the champion'],['plain','Only the square']])add('tiles',l,v,()=>{S.tile=v;sync()});
for(const[v,l]of[['far','Not in the top 100'],['seven','#7'],['first','#1'],['empty','First day']])add('yous',l,v,()=>{S.you=v;if(v==='first')wonAt=clock;sync()});
for(const[v,l]of[['pc','Computer'],['phone','Phone sideways'],['tall','Phone upright']])add('devs',l,v,()=>{S.dev=v;S.phone=v!=='pc';sync()});
`);
cut('function sync(){','\nconst add=',"function sync(){const now=S.view==='leaders'?S.board:'lobby';for(const[i,k]of[['views',now],['tiles',S.tile],['yous',S.you],['devs',S.dev]])for(const b of $(i).querySelectorAll('button'))b.setAttribute('aria-pressed',b.dataset.v===k)}");
// the list: wheel, or press and drag
swap("cv.onpointerup=cv.onpointercancel=()=>held=null;","cv.onpointerup=cv.onpointercancel=()=>{held=null;drag=null};let drag=null,moved=0;const at=e=>{const r=cv.getBoundingClientRect();return[(e.clientX-r.left)/r.width*cv.width/RES,(e.clientY-r.top)/r.height*cv.height/RES]},over=(x,y)=>S.view==='leaders'&&list_&&x>=list_.x&&x<=list_.x+list_.w&&y>=list_.y&&y<=list_.y+list_.h;cv.addEventListener('pointerdown',e=>{const[x,y]=at(e);moved=0;if(over(x,y)){drag={y,from:scroll[list_.key]||0};cv.setPointerCapture(e.pointerId)}});cv.addEventListener('pointermove',e=>{if(drag&&list_){const[,y]=at(e);moved=Math.abs(y-drag.y);scroll[list_.key]=drag.from+drag.y-y}});cv.addEventListener('wheel',e=>{const[x,y]=at(e);if(over(x,y)){scroll[list_.key]=(scroll[list_.key]||0)+e.deltaY*.6;e.preventDefault()}},{passive:false});");
swap("requestAnimationFrame(frame);document.body.dataset.ready=1","Promise.all(Object.values(CH).map(d=>d.img.complete&&d.img.naturalWidth?1:new Promise((ok,no)=>{d.img.onload=ok;d.img.onerror=()=>no(Error('pet picture'))}))).then(()=>{requestAnimationFrame(frame);document.body.dataset.ready=1})");
s=s.replace('aria-label="Noillirk lobby with the new layout and rank looks"','aria-label="Noillirk lobby with the TOP 100 boards"');
for(const m of s.matchAll(/<script>([\s\S]*?)<\/script>/g))new(require('vm').Script)(m[1]);
fs.writeFileSync(at('../index.html'),s);console.log('ok',(s.length/1048576).toFixed(1)+' MB');

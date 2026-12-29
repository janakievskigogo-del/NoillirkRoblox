// ==== TOP 100: the lobby tile and the four boards ====
const CH=/*CHAMPS*/{};for(const k in CH){CH[k].img=new Image;CH[k].img.src=CH[k].src}
Object.assign(FACES,{violet:['#ecd6ff','#b98af5','#7446b8'],silver:['#ffffff','#c3cbd9','#7d879b']});
Object.assign(RP,{1:'#f2f5fa',2:'#cfd6e2',3:'#a3adbf',v:'#b98af5',V:'#7446b8',u:'#ecd6ff'});
Object.assign(PX,{
 crest:['vvvvvvvvvvv','vuvvvvvvvVV','vuvvvhvvvVV','vuvvhhhvvVV','vuhhhhhhhVV','vuvhhhhhvVV','vuvhhhhhvVV','vuhhvvvhhVV','.vuvvvvvVV.','..vuvvvVV..','...vuvVV...','....vVV....'],
 prism:['.....h.....','.....h.....','....hhy....','...phhyc...','.pphhhyycc.','hhhhhwhyyyy','.PPyhhyoCC.','...PyyoC...','....yyo....','.....o.....','.....o.....'],
 // today's Robux sign: a gray hexagon ring round a hexagon with a square hole
 rbx:['....111....','..111.111..','111..1..112','1..11111..2','1.11...12.2','1.12...22.2','2.12...22.3','2..12222..3','222..2..333','..222.333..','....333....'],
 trophy:['...hyyyyyyyo...','.yyhyyywyyyooo.','.y.hyywwwyyo.o.','.y.hyyywyyyo.o.','.yyhyyyyyyyooo.','...hyyyyyyyo...','....hyyyyyo....','......hyo......','......hyo......','....hyyyyyo....','...ooooooooo...'],
});
const LB=[
 {k:'rank',tab:'RANKED',short:'RANK',title:'TOP RANKED',ic:'crest',kind:'violet',c:'#dcb8ff',gem:['#f3e2ff','#a45cf0'],say:n=>fmt(n),more:n=>fmt(n)+' PTS'},
 {k:'time',tab:'TIME PLAYED',short:'TIME',title:'MOST TIME PLAYED',ic:'clock',kind:'cyan',c:'#7feaf0',gem:['#d8fdff','#23a9c4'],say:n=>fmt(n)+' H',more:n=>fmt(n)+' H'},
 {k:'true',tab:'TRUE NOILLIRK',short:'TRUE',title:'MOST TRUE NOILLIRKS',ic:'prism',kind:'coral',c:'#ff9fc8',gem:['#ffe0ee','#ff3d8a'],say:n=>fmt(n),more:n=>fmt(n)},
 {k:'robux',tab:'ROBUX SPENT',short:'ROBUX',title:'MOST ROBUX SPENT',ic:'rbx',kind:'silver',c:'#dfe5ef',gem:['#ffffff','#8b95a9'],say:n=>fmt(n),more:n=>fmt(n)},
];
const lb=k=>LB.find(b=>b.k===k);
// ---- made-up players
const NAMES='LunaClimbs,GoldenGus,PipSkips,Miloverse,JunoSky,CloudNoah,SunnyBee,Tofu,RocketRae,MapleFox,ZigZagZoe,Kumo,BreezyBen,StarryIvy,Otto,PixelPenny,WindyWill,Nori,HappyHugo,SkylarSix,MossyMax,Bubbles,TinyTheo,CometCleo,Waffle,FinnFlies,DaisyDrop,Echo,LofiLeo,MintyMia,Dune,KiteKid,NovaNell,Pebble,AriaUp,Biscuit,TurboTess,Ozzy,PeachyPam,Frost,VistaVee,Gizmo,HoneyHal,Indigo,JazzyJo,Koi,LemonLou,Mango,NimbusNed,Olive,PuddlePat,Quill,RustyRob,Saffron,TwigTom,Umi,VelvetVi,Willow,Yuzu,Zephyr'.split(',');
const TOP3={rank:{season:['GoldenEagle','Phoenix','BoneDragon'],all:['AstralSovereign','GoldenEagle','Macaw']},time:{season:['Owl','MoonFisher','CloudShiba'],all:['GoldenEagle','Owl','StarAngler']},true:{season:['NoillirkPrime','Monarch','Macaw'],all:['Owl','NoillirkPrime','Phoenix']},robux:{season:['TungTungSahur','SkyDragon','Axolotl'],all:['NoillirkPrime','AstralSovereign','TungTungSahur']}};
const NUM={rank:{season:[2874,1362,.17],all:[3942,1810,.17]},time:{season:[214,38,.36],all:[1486,204,.42]},true:{season:[386,23,.6],all:[2214,141,.6]},robux:{season:[12400,350,.72],all:[61300,1700,.76]}};
const MINE_={rank:[1248,1690],time:[21,148],true:[14,97],robux:[0,0]},ROWPETS=Object.keys(PETS).filter(p=>p!=='CrackedEgg');
const tables={};
function table(k,per){const id=[k,per,S.you].join();if(tables[id])return tables[id];if(S.you==='empty')return tables[id]=[];
 const[hi,lo,p]=NUM[k][per],off=LB.findIndex(b=>b.k===k)*13+(per==='all'?7:0),rows=[];
 for(let i=0;i<100;i++){const u=i/99,e=1/(1+i*p),z=1/(1+99*p);rows.push({name:NAMES[(i*7+off)%60]+(i<60?'':String((i*37+off)%90+10)),pet:i<3?TOP3[k][per][i]:ROWPETS[(i*11+off*5)%ROWPETS.length],v:Math.round(lo+(hi-lo)*(e-z)/(1-z))})}
 for(let i=11;i>=0;i--)if(rows[i].v<=rows[i+1].v)rows[i].v=rows[i+1].v+1+i%3;
 const at=S.you==='seven'?6:S.you==='first'?0:-1;if(at>=0){const v=at?rows[at].v:rows[0].v+Math.max(3,Math.round(rows[0].v*.02));rows.splice(at,0,{name:'You',pet:'Capybara',v,you:true});rows.pop()}
 return tables[id]=rows}

// ---- colours
const hx=s=>[1,3,5].map(i=>parseInt(s.substr(i,2),16)),mixc=(a,b,t)=>{const A=hx(a),B_=hx(b);return'#'+A.map((v,i)=>Math.round(v+(B_[i]-v)*t).toString(16).padStart(2,'0')).join('')};
const BAY=[0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5];
// flat bands of sky; only where two meet are they woven together
const sky=(st,h)=>(i,j)=>{const t=Math.max(0,Math.min(.9999,j/h))*(st.length-1),k=Math.floor(t),f=Math.max(0,Math.min(1,(t-k-.3)/.4));return BAY[(j%4)*4+i%4]/16<f?st[k+1]:st[k]};
const SCENE={
 rank:{st:['#120c2e','#1b1244','#2a1a63','#43297f','#6a3f9c','#9a5fb4'],ray:'#c79aff',cl:['#e9d8ff','#b79be6','#7f64ba'],far:['#33205f','#251748']},
 time:{st:['#3a2a6e','#6b3a86','#a84a86','#e0687a','#f79468','#ffc278'],ray:'#fff0b0',cl:['#fff3dc','#ffc9a0','#e08a7c'],far:['#7d3a72','#5b2b63']},
 true:{st:['#07061a','#120a33','#240f52','#451669','#7a1f78','#b8327f'],ray:'#ff8fd0',cl:['#ffd9f0','#ee86c0','#9c3f8d'],far:['#3a1358','#260c42']},
 robux:{st:['#0b0e16','#151a26','#232a3a','#384154','#566075','#828da3'],ray:'#eef3ff',cl:['#eef2f8','#c0c8d6','#8791a6'],far:['#2a3243','#1c2230']},
};
function sceneArt(k,w,h,ty){const a=new Art(w,h),q=SCENE[k],base=sky(q.st,h),cx=w/2;seed=71+LB.findIndex(b=>b.k===k)*31+w;
 a.rect(0,0,w,h,(i,j)=>{let v=base(i,j);const an=Math.atan2(j-ty,i-cx),r=Math.hypot(j-ty,i-cx),n=((an/Math.PI*9)%2+2)%2;if(n<1&&r>8)v=mixc(v,q.ray,Math.max(0,.2-r/w*.16));return v});
 const star=(x,y,b)=>{a.set(x,y,b>1?'#ffffff':mixc(base(x,y),'#ffffff',.6));if(b>1)for(const[u,v]of[[1,0],[-1,0],[0,1],[0,-1]])a.set(x+u,y+v,mixc(base(x,y),'#ffffff',.5))};
 if(k!=='time')for(let i=0;i<w*h/230;i++)star(3+(rnd()*(w-6)|0),3+(rnd()*h*.62|0),rnd()<.14?2:1);
 if(k==='rank')for(let b=0;b<2;b++)for(let i=0;i<w;i++){const y=h*(.13+b*.13)+4*Math.sin(i/11+b*2)+3*Math.sin(i/23),L=11+5*Math.sin(i/6+b);for(let j=0;j<L;j++){const u=1-j/L;if(BAY[((y+j|0)%4)*4+i%4]/16<u*.8)a.set(i,y+j|0,mixc(base(i,y+j|0),b?'#7df5d6':'#c48bff',.16+.42*u))}}
 if(k==='time'){const R=Math.round(w*.2);for(let j=-R;j<=R;j++)for(let i=-R;i<=R;i++)if(i*i+j*j<=R*R){const y=ty+j+2|0,cut=j>R*.1&&((j-R*.1|0)%6)<Math.min(3,1+(j/R*3|0));if(!cut)a.set(cx+i|0,y,j<-R*.35?'#fff6c8':j<R*.3?'#ffe79a':'#ffd27a')}
  for(const[x,y,l]of[[.02,.16,.24],[.74,.1,.22],[.8,.3,.18],[.03,.36,.15]])for(let i=0;i<l*w;i++){const e=Math.min(i,l*w-1-i),X=x*w+i|0,Y=y*h|0;if(e>1)a.set(X,Y,'#ffd9b8');a.set(X,Y+1,'#f7a58e');if(e>3&&e%7<5)a.set(X,Y-1,'#fff0dc')}}
 if(k==='true'){for(let n=0;n<3;n++){const X=[.2,.78,.55][n]*w,Y=[.3,.22,.44][n]*h,R=[.22,.2,.24][n]*w;for(let j=-R|0;j<R;j++)for(let i=-R|0;i<R;i++){const u=1-Math.hypot(i,j*1.7)/R,x=X+i|0,y=Y+j|0;if(u>0&&x>=0&&x<w&&y>=0&&BAY[(((y%4)+4)%4)*4+x%4]/16<u*.62)a.set(x,y,mixc(base(x,y),n===1?'#6aa8ff':'#ff6fc4',.3*u+.1))}}if(w<h*1.4)planet(a,w*.14|0,h*.2|0,Math.max(4,w/28|0));disk(a,w*.88|0,h*.31|0,2,['#d6f4ff','#7fc4ee','#4f86c4'],'#120a33')}
 if(k==='robux')for(let n=0;n<4;n++){const X=[.08,.27,.72,.91][n]*w;for(let j=0;j<h*.7;j++)for(let i=0;i<5+j*.05;i++){const x=X+i+(cx-X)*j/h*.35|0;if(x>=0&&x<w)a.set(x,j,mixc(a.get(x,j)||base(x,j),'#f4f8ff',.13*(1-j/(h*.7))))}}
 // what stands far away
 for(let l=0;l<2;l++){let y=0;for(let i=0;i<w;i++){const z=i+l*37;if(k==='robux'){const t=(z*(l?1:1.3))%13;y=h*(l?.74:.66)-Math.max(0,9-Math.abs(t-6.5)*1.7)}else y=h*(l?.75:.66)-Math.abs(((z/(l?17:23))%2+2)%2-1)*h*(l?.1:.15)-2*Math.sin(z/3.1);for(let j=y|0;j<h;j++)a.set(i,j,j===(y|0)?mixc(q.far[l],q.cl[1],.35):q.far[l])}}
 return a}
function cloudRow(k,w,h,up,s){const a=new Art(w,h),q=SCENE[k].cl,m=new Map();seed=s;const C=[];for(let x=-3;x<w+6;x+=5+(rnd()*4|0))C.push([x,h-up*.35-rnd()*up*.35,3.5+rnd()*up*.34]);for(let j=0;j<h;j++)for(let i=0;i<w;i++){let d=9;for(const[x,y,r]of C)d=Math.min(d,Math.hypot(i-x,j-y)-r);if(d<0||j>h-up*.3)m.set(i+','+j,0)}for(const z of m.keys()){const[i,j]=z.split(',').map(Number);let t=0;while(t<6&&m.has(i+','+(j-t-1)))t++;a.set(i,j,t<1?'#ffffff':t<3?q[0]:t<6?q[1]:mixc(q[1],q[2],.5))}return a}
function rimArt(w,h,col){const a=new Art(w,h);for(let j=0;j<h;j++)for(let i=0;i<w;i++){const e=Math.min(i,j,w-1-i,h-1-j),co=Math.min(i,w-1-i)+Math.min(j,h-1-j);if(co<1)a.set(i,j,NAVY);else if(e===0||co<2)a.set(i,j,KO);else if(e===1||co<3)a.set(i,j,j===1||i===1?col[0]:col[1]);else if(e===2)a.set(i,j,KO)}return a}

// ---- the podium
const DIG={1:['..##.','.###.','####.','..##.','..##.','..##.','#####'],2:['####.','#####','...##','.###.','##...','#####','#####'],3:['####.','#####','...##','.###.','...##','#####','####.']};
const METAL=[3,2,1];
function pedestal(n,w,h,open){const R=RANKS[METAL[n-1]],a=new Art(w,h);
 a.oct(0,0,w,6,1,R.K);a.rect(1,1,w-2,4,(i,j)=>j===0?R.hi:j<3?R.lt:R.dk);
 a.rect(2,6,w-4,h-6,R.K);a.rect(3,6,w-6,h-6,(i,j)=>j===0?R.sh:i<1?R.hi:i<3?R.lt:i>w-10?R.dk:i>w-8?R.sh:R.md);
 const z=2,x=Math.round((w-5*z)/2),y=n===1?11:9;DIG[n].forEach((r,j)=>[...r].forEach((v,i)=>{if(v==='#'){a.rect(x+i*z,y+j*z+1,z,z,R.hi)}}));DIG[n].forEach((r,j)=>[...r].forEach((v,i)=>{if(v==='#')a.rect(x+i*z,y+j*z,z,z,R.sh)}));
 return a}
const crownArt=b=>{const a=new Art(13,8),m=new Map(),I={h:'#fff6c4',y:'#ffd24d',o:'#c67a18',b:b.gem[0],g:b.gem[1],w:'#ffffff'};['b.....b.....b','yy...yyy...oo','hyy.yyyyy.yoo','hyyyyywyyyyyo','hyygyyggyygyo'.replace('ggyyg','gyyyg'),'hyyyyyyyyyyyo','ooooooooooooo'].forEach((r,j)=>[...r].forEach((v,i)=>{if(v!=='.')m.set(i+','+(j+1),I[v])}));a.blob(m,'#3a1a06');return a};
// the crown with its foot at (x, y), as wide as the head it sits on
function crown(b,x,y,wide){const key='crown'+b.k;if(!cache.has(key))cache.set(key,crownArt(b).canvas());const a=cache.get(key),cell=Math.max(1,Math.round(wide*RES/13)/RES),X=Math.round((x-6.5*cell)*RES)/RES,Y=Math.round((y-8*cell)*RES)/RES;c.imageSmoothingEnabled=false;c.drawImage(a,X-M*cell,Y-M*cell,a.width*cell,a.height*cell)}
// a real pet standing with its feet at (x, foot); its crown stays on its head while it moves
function champ(id,x,foot,mw,mh,b,drop=0){const d=CH[id],over_=b&&d.crown.length?Math.max(0,d.cw*8/13-Math.min(...d.crown.map(p=>p[1]))):0,k=Math.min(mw/d.w,mh/(d.foot+over_)),N=d.n,u=still?0:Math.floor(clock*9)%(2*N-2),f=N-1-(u<N?u:2*N-2-u),X=x-d.w/2*k+(d.w/2-d.mid)*k*.5,Y=foot-d.foot*k;c.imageSmoothingEnabled=true;c.imageSmoothingQuality='high';c.drawImage(d.img,f*d.w,0,d.w,d.h,X,Y,d.w*k,d.h*k);
 if(b&&d.crown.length){const[u,v]=d.crown[f];c.globalAlpha=Math.min(1,1-drop*.6);crown(b,X+u*k,Y+v*k-drop*70,d.cw*k);c.globalAlpha=1}}
const clip=(s,max,size,w=800)=>{c.font=w+' '+size+'px Builder';if(c.measureText(s).width<=max)return s;while(s.length>1&&c.measureText(s+'…').width>max)s=s.slice(0,-1);return s+'…'};
// a picture and a number, centred together
function amount(b,n,x,y,size,cell,o={}){const s=b.say(n);c.font='800 '+size+'px Builder';const w=c.measureText(s).width,iw=PX[b.ic][0].length*cell,g=size*.3,l=o.al==='right'?x-w-iw-g:x-(w+iw+g)/2;pix(b.ic,l+iw/2,y,cell,o.line===undefined?'#0b1120':o.line);txt(s,l+iw+g,y,size,{al:'left',out:0,c:o.c||b.c});return w+iw+g}
const seasonLeft=()=>{const d=new Date,e=Date.UTC(d.getUTCFullYear(),d.getUTCMonth()+1,1),m=Math.max(0,(e-d)/6e4|0);return(m/1440|0)+'D '+((m/60|0)%24)+'H'};
let wonAt=-9;
function podium(b,X,Y,W,H,px,rows){const w=Math.floor(W/px),h=Math.floor(H/px),big=px===3,tall=S.dev==='tall',pw=Math.floor((w-8)/3),hs=big?[70,60,52]:tall?[55,48,44]:[59,52,47],fl=big?9:6;
 const base=Y+(h-3)*px,cx=i=>X+Math.round(w/2)*px+[0,-pw,pw][i]*px,topY=i=>base-hs[i]*px,room=hs[0];
 c.save();c.beginPath();c.rect(X+px,Y+px,(w-2)*px,(h-2)*px);c.clip();
 put(['sc',b.k,w,h].join(),()=>sceneArt(b.k,w,h,h-3-room-(big?24:18)),X,Y,px);
 if(!still)for(let i=0;i<9;i++){const z=Math.sin(clock*1.3+i*1.9);if(z<.35)continue;const u=X+((i*61+17)%(w-8)+4)*px,v=Y+((i*37+9)%Math.round(h*.45)+4)*px;c.fillStyle='#ffffff';c.globalAlpha=(z-.35)*1.3;c.fillRect(u,v,px,px);if(z>.8){c.fillRect(u-px,v,3*px,px);c.fillRect(u,v-px,px,3*px)}c.globalAlpha=1}
 put(['cb',b.k,w].join(),()=>cloudRow(b.k,w,24,big?17:12,5),X,base-(big?22:19)*px,px);
 const drop=still?0:Math.max(0,1-(clock-wonAt)/.55),bounce=drop*drop;
 for(const i of[2,1,0]){const x=cx(i)-Math.round(pw/2)*px,y=topY(i),r=rows[i],bw=pw-(i?1:0);
  put(['pd',i,pw,hs[i],px].join(),()=>pedestal(i+1,pw,hs[i]+3),x,y,px);
  if(i===0&&!still){const u=(clock*.34)%2.2;if(u<1){c.save();c.beginPath();c.rect(x+3*px,y+px,(pw-6)*px,(hs[0]-2)*px);c.clip();c.globalAlpha=.3;c.fillStyle='#fff';const a=x+u*(pw*px+hs[0]*px)-hs[0]*px*.4;for(let j=0;j<hs[0];j++)c.fillRect(Math.round((a-j*px*.5)/px)*px,y+j*px,px*4,px);c.restore()}}
  // the plaque: who, and how much
  const ph=big?17:15,py=y+(i===0?big?29:27:big?25:24)*px,pn=big?pw-8:pw-6,pl=pn*px,pX=x+(big?4:3)*px;put(['pq',i,pn,ph,px].join(),()=>{const a=new Art(pn,ph),R=RANKS[METAL[i]];a.oct(0,0,pn,ph,1,R.K);a.oct(1,1,pn-2,ph-2,1,'#141e31');a.rect(2,1,pn-4,1,'#0b1120');a.rect(1,ph-1,pn-2,1,R.lt);return a},pX,py,px);
  const mid=pX+pl/2,ns=big?15:12,vs=big?16:12.5;
  if(r){txt(clip(r.name,pl-(big?4:2.5)*px,ns),mid,py+ph*px*(big?.26:.3),ns,{out:0,c:r.you?GO:CREAM});amount(b,r.v,mid,py+ph*px*(big?.65:.7),vs,big?2:1)}else txt('OPEN',mid,py+ph*px/2-1,big?16:12.5,{out:0,c:'#8f9bb2'});
  const mw=(i?pw*1.04:pw*1.38)*px,mh=(i?big?40:tall?27:28:big?62:tall?38:42)*px;
  if(r){c.globalAlpha=.28;c.fillStyle='#1a0a00';c.fillRect(cx(i)-pw*px*.3,y+px,pw*px*.6,px);c.globalAlpha=1;champ(r.pet,cx(i)-(pw%2?0:0),y+px*1.5,mw,mh,i===0?b:null,i===0&&r.you?bounce:0)}
  else if(i===0)crown(b,cx(0),y+px,pw*px*.5)}
 put(['cf',b.k,w].join(),()=>cloudRow(b.k,w,14,fl,9),X,Y+(h-15)*px,px);
 if(S.period==='season'){const s='ENDS IN '+seasonLeft(),z=big?15:12;c.font='800 '+z+'px Builder';const tw=Math.round((c.measureText(s).width+(big?26:16))/px),th=big?10:11;put(['tm',tw,th,px].join(),()=>{const a=new Art(tw,th);a.oct(0,0,tw,th,1,KO);a.oct(1,1,tw-2,th-2,1,(i,j)=>j===0?'#33415f':'#1b2742');return a},X+(tall?4:Math.round((w-tw)/2))*px,Y+(big?5:4)*px,px);txt(s,X+(tall?4+tw/2:Math.round((w-tw)/2)+tw/2)*px,Y+((big?5:4)+th/2)*px-(big?1:.5),z,{out:0,c:CREAM})}
 c.restore();put(['rim',b.k,w,h].join(),()=>rimArt(w,h,[mixc(FACES[b.kind][1],'#ffffff',.25),FACES[b.kind][2]]),X,Y,px)}

// ---- the list
let list_=null;const scroll={};
const plate_=(x,y,w,h,px,rim,face)=>put(['ro',w,h,px,rim,face].join(),()=>{const W=Math.round(w/px),H=Math.round(h/px),a=new Art(W,H);a.oct(0,0,W,H,1,'#0a0f19');a.oct(1,1,W-2,H-2,1,rim);a.oct(2,2,W-4,H-4,0,(i,j)=>j===0?mixc(face,'#ffffff',.08):face);return a},x,y,px);
function person(b,r,n,x,y,w,h,px,you){const big=px===3,mid=y+h/2-(big?1:.5),s=big?16:12.5;plate_(x,y,w,h,px,r.you?'#d98f24':'#2c3a58',r.you?'#3a2f1c':'#1a2540');
 txt('#'+n,x+(big?27:17),mid,big?16:12,{out:0,c:r.you?GO:'#b9c3d6'});pm(r.pet,x+(big?72:46),mid,2);
 let R=x+w-(big?14:9);const aw=amount(b,r.v,R,mid,s,big?2:1,{al:'right',c:CREAM});txt(clip(r.name,R-aw-(x+(big?96:66))-6,s),x+(big?96:66),mid,s,{al:'left',out:0,c:r.you?GO:CREAM})}
function listing(b,X,Y,W,H,px,rows){const big=px===3,per=S.period,g=px*2,sh=big?48:36,hw=Math.floor((W-g)/2/px)*px;
 [['season','THIS SEASON'],['all','ALL TIME']].forEach(([k,l],i)=>{const on=per===k,x=X+i*(hw+g);lift('per'+k,x,Y,hw,sh,()=>{btn('forest',x,Y,hw,sh,on?b.kind:'navy','',null,{},px);txt(l,x+hw/2,Y+sh/2-px*.6,big?16:12,{out:0,c:on&&b.kind!=='coral'?'#13202e':'#fffaf0',max:hw-8})});hit('per'+k,x,Y-4,hw,sh+8,()=>S.period=k)});
 const mine=S.you==='far'||S.you==='empty'?null:rows.find(r=>r.you),none=b.k==='robux'&&!mine,uh=none?0:big?75:50,top=Y+sh+px*3,LH=Y+H-top-(uh?uh+px*3:0),rh=big?48:36,step=rh+(big?6:4),sw=big?9:6;
 if(rows.length){const n=rows.length-3,full=n*step-(big?6:4),key=b.k+per;list_={x:X,y:top,w:W,h:LH,max:Math.max(0,full-LH),key};const off=Math.max(0,Math.min(list_.max,scroll[key]||0));scroll[key]=off;
  c.save();c.beginPath();c.rect(X-2,top,W+4,LH);c.clip();for(let i=Math.floor(off/step);i<n&&i*step-off<LH;i++)person(b,rows[i+3],i+4,X,Math.round(top+i*step-off),W-sw-px,rh,px);c.restore();
  const bh=Math.max(24,Math.round(LH*LH/full)),by=top+(LH-bh)*(off/list_.max||0),bx=X+W-sw;c.fillStyle='#0b1120';c.fillRect(bx,top,sw,LH);c.fillStyle='#3f4f73';c.fillRect(bx+px,Math.round(by)+px,sw-2*px,bh-2*px)}
 else{list_=null;plate_(X,top,W,Math.floor(LH/px)*px,px,'#2c3a58','#141e31');txt('NOBODY YET',X+W/2,top+LH/2-(big?14:9),big?21:14,{out:0,c:CREAM});txt('BE THE FIRST ONE',X+W/2,top+LH/2+(big?16:10),big?16:12,{out:0,c:b.c})}
 if(!uh)return;
 // you, always in sight
 const y=Y+H-uh,i=mine?rows.indexOf(mine):-1,v=mine?mine.v:S.you==='empty'?0:MINE_[b.k][per==='all'?1:0],nx=mine?i?rows[i-1]:rows[1]:rows[99];plate_(X,y,W,Math.floor(uh/px)*px,px,'#ffc93f','#2b2a35');
 const m1=y+uh*(big?.33:.32),m2=y+uh*(big?.7:.69),s=big?18:13,no=mine?'#'+(i+1):S.you==='empty'?'':'100+';let tx=X+123;if(big){txt(no,X+33,y+uh/2-1,mine?21:16,{out:0,c:GO});pm('Capybara',X+90,y+uh/2-1,3)}else{tx=X+11;pm('Capybara',tx+8,m1,1);const k=txt(no,tx+22,m1,13,{al:'left',out:0,c:GO});txt('YOU',tx+22+k+(k?7:0),m1,s,{al:'left',out:0,c:CREAM})}if(big)txt('YOU',tx,m1,s,{al:'left',out:0,c:CREAM});amount(b,v,X+W-(big?17:11),m1,s,big?2:1,{al:'right',c:CREAM});
 const say=S.you==='empty'?{rank:'PLAY A RANKED GAME',time:'KEEP PLAYING',true:'FIND A TRUE NOILLIRK',robux:''}[b.k]+' TO TAKE #1':!mine?b.more(nx.v-v+1)+' MORE FOR THE TOP 100':i?b.more(nx.v-v+1)+' MORE TO PASS '+nx.name.toUpperCase():b.more(v-nx.v)+' AHEAD OF '+nx.name.toUpperCase();
 txt(say,tx,m2,big?14.5:12,{al:'left',out:0,c:GO,max:X+W-(big?17:10)-tx})}

function ltab(b,x,y,w,h,px){const on=S.board===b.k,big=px===3,ink=on&&b.kind!=='coral'?'#13202e':'#fffaf0';lift('lt'+b.k,x,y,w,h,()=>{btn('forest',x,y,w,h,on?b.kind:'navy','',null,{},px);if(big){pix(b.ic,x+33,y+h/2-3,3);txt(b.tab,x+60,y+h/2-1.5,17,{al:'left',out:0,c:ink,max:w-72})}else{pix(b.ic,x+w/2,y+h*.36,2);txt(b.short,x+w/2,y+h-12,12,{out:0,c:ink,max:w-10})}});hit('lt'+b.k,x,y,w,h,()=>S.board=b.k)}
function leaders(){dim(.6);hits=[];const L=lay(),d=S.dev,m=d==='pc',px=L.px,b=lb(S.board),f={L,px,m,d,...(m?{x:399,y:126,w:870,h:543}:d==='phone'?{x:104,y:78,w:540,h:292}:{x:7,y:92,w:362,h:552})},{x,y,w,h}=f;
 for(const X of[x+w*.2,x+w*.8])hang('forest',X-7,-9,y+6,px);B('forest',x,y,w,h,{seed:2,small:!m,keepRight:m?20:26},px);head(f,b.title,b.c);closeX(f,()=>set('lobby'));
 const X=x+(m?42:28),RW=w-(m?84:56);let Y=y+(m?48:30);const bot=y+h-(m?33:22);
 if(d==='tall'){const tw=Math.floor((RW-18)/4);LB.forEach((t,i)=>ltab(t,X+i*(tw+6),Y+2,tw,52,px));Y+=62}else{const th=m?66:52,g=m?14:7,tw=m?198:86,tx=m?186:12,all=4*th+3*g,ty=y+h/2-all/2+(d==='phone'?6:0);LB.forEach((t,i)=>ltab(t,tx,Math.round(ty+i*(th+g)),tw,th,px))}
 const rows=table(b.k,S.period),H=bot-Y;
 if(d==='tall'){const ph=196;podium(b,X,Y,RW,ph,px,rows);listing(b,X,Y+ph+8,RW,H-ph-8,px,rows)}else{const pw=m?423:248,g=m?15:8;podium(b,X,Y,pw,H,px,rows);listing(b,X+pw+g,Y,RW-pw-g,H,px,rows)}}

// ---- the tile under SHOP
RIM.top=['#fff0a8','#ffc93f','#b9741a'];
function topTile(L,px){if(tidy())return;const[x0,y0]=L.grid,big=px===3,w=SQ*px,step=w+(big?15:8),x=x0,y=y0+step*(S.where==='both'?2:1),wide=S.tile==='champ'&&S.you!=='empty'&&S.view==='lobby',W=SQ+(wide?big?67:S.dev==='phone'?66:57:0),q=RIM.top;
 lift('top',x,y,W*px,w,()=>{put(['tt',W,px].join(),()=>{const a=new Art(W,SQ);a.oct(0,0,W,SQ,2,LINE);a.oct(1,1,W-2,SQ-2,1,(i,j)=>j===0?q[0]:j>=SQ-5?q[2]:q[1]);a.rect(2,2,SQ-4,SQ-FOOT_-5,'#141d31');a.rect(2,SQ-FOOT_-3,SQ-4,1,q[2]);if(W>SQ){a.rect(SQ-1,2,W-SQ-1,SQ-7,(i,j)=>j===0?'#0b1120':'#141d31');a.rect(SQ-2,2,1,SQ-5,q[2])}const m=new Map();PX.trophy.forEach((r,j)=>[...r].forEach((v,i)=>{if(v!=='.')m.set((6+i)+','+(3+j),RP[v])}));a.blob(m,'#070b14');return a},x,y,px);
  txt('TOP 100',x+w/2,y+(SQ-6.6)*px,big?15:10.5,{c:'#fffaf0',max:w-5*px,lw:big?5:3.5});
  if(!still){const u=(clock*.3)%2;if(u<1){c.save();c.beginPath();c.rect(x+6*px,y+3*px,15*px,11*px);c.clip();c.globalAlpha=.45;c.fillStyle='#fff';c.globalCompositeOperation='overlay';for(let j=0;j<11;j++)c.fillRect(x+Math.round(4+u*24-j*.6)*px,y+(3+j)*px,2*px,px);c.restore()}}
  if(wide){const T=still?.5:clock/4.2,n=Math.floor(T)%4,p=T%1*4.2,fade=still?1:Math.min(1,p/.3,(4.2-p)/.3),b=LB[n],r=table(b.k,'season')[0],X=x+(SQ-1)*px,ww=(W-SQ-1)*px,hh=(SQ-7)*px,Y=y+2*px,pc=big?74:46;c.save();c.beginPath();c.rect(X,Y,ww,hh);c.clip();c.globalAlpha=1;
   c.fillStyle=mixc('#141d31',FACES[b.kind][2],.38);c.fillRect(X,Y+px,pc+2*px,hh-px);
   const sl=(1-fade)*(big?10:6);c.translate(0,sl);champ(r.pet,X+pc/2+px,Y+hh-2*px,pc-px,hh-(big?8:5),b);const tx=X+pc+(big?15:9),tw=X+ww-tx-px*2;txt('#1 '+b.short,tx,Y+hh*.21,big?14:11,{al:'left',out:0,c:b.c,max:tw});txt(clip(r.name,tw,big?16:12),tx,Y+hh*.51,big?16:12,{al:'left',out:0,c:r.you?GO:CREAM});
   {const s=big?15:11.5,z=b.say(r.v);pix(b.ic,tx+(big?8:5.5),Y+hh*.81,big?1.5:1);txt(z,tx+(big?22:15),Y+hh*.81,s,{al:'left',out:0,c:CREAM,max:tw-20})}c.restore();
   if(fade<1){c.globalAlpha=1-fade;c.fillStyle='#141d31';c.fillRect(X,Y+px,ww,hh-px);c.globalAlpha=1}}});
 hit('top',x-2,y-2,W*px+4,w+4,()=>{if(wide&&!still)S.board=LB[Math.floor(clock/4.2)%4].k;set('leaders')})}

// ---- DAILY and CLASSIC as they are in the game now (Screens/ModeTab.luau)
const MODE={Daily:['...gg....gg...','...gg....gg...','.rrggrrrrggrr.','rrrGGrrrrGGrrr','rrrrrrrrrrrrrr','RRRRRRRRRRRRRR','wwwwwwwwwwwwww','wwnnwwnnwwnnww','wwnnwwnnwwnnww','wwwwwwwwwwwwww','wwnnwwnnwwnnww','wwnnwwnnwwnnww','wwwwwwwwwwwwww','.ssssssssssss.'],Classic:['.........ww.........','........wwvv........','.......wwwvvv.......','......wwwwvvvv......','......wwbwvBvv......','...w.wwbbbBBBvv.v...','..wwwbbbbbBBBBBwvv..','.wwbwbbbbbBBBBBbBvv.','.bbbbbbbeeBBBBBBBBB.','ebbbebbeeeeBBEBBBBBE','eebeeeeeeeeeEEEBBEEE','eeeeeeeeeeeEEEEEEEEE','eeeeeeeeeEEEEEEEEEEE']};
const MI={g:'#dfe6f0',G:'#8d98ad',r:'#f2404f',R:'#c22f45',w:'#fbf6ea',v:'#c3d6ea',b:'#79a9d1',B:'#5585b3',n:'#26334d',s:'#d9c9a6',e:'#74c043',E:'#3f8f2f'},MS=['.hhy.','hhyyo','hyyyo','yyyoo','.ooo.'],MG={h:'#fff0a0',y:'#ffc93f',o:'#d48a1c'};
function modeTab(k,on,x,y,w0,h0,shut){const h1=Math.round(h0*.95),cell=Math.max(1,Math.round(h1/35)),w=Math.round(w0/cell),h=Math.round(h1/cell),size=h1*.355,gap=Math.round(h1*.16),pic=MODE[k][0].length*cell,word=k.toUpperCase();c.font='800 '+size+'px Builder';const ww=c.measureText(word).width,left=Math.round((w*cell-pic-gap-ww+h1*.04)/2/cell),X=Math.round(x),Y=Math.round(y),t=s=>shut?mixc('#0a0e16',s,.4):s;
 put(['mt',k,on,w,h,cell,shut].join(),()=>{const a=new Art(w,h),R=(...p)=>a.rect(...p);a.oct(0,0,w,h,4,t('#0d0403'));a.oct(1,1,w-2,h-2,4,t('#2a1208'));a.oct(2,2,w-4,h-4,3,t('#8f431d'));R(5,2,w-10,1,t('#f6cb5b'));R(5,3,w-10,1,t('#dd9438'));R(5,h-5,w-10,1,t('#f79a35'));R(5,h-4,w-10,1,t('#b3591f'));R(3,5,1,h-10,t('#b9672c'));R(w-4,5,1,h-10,t('#b9672c'));R(5,4,w-10,h-9,t('#0b0a12'));R(6,5,w-12,h-11,t(on?'#0fe0df':'#141e32'));R(6,5,w-12,1,t(on?'#b2fbfb':'#7583a0'));R(6,h-7,w-12,1,t(on?'#04bccb':'#0e1523'));
  const add=(rows,x,y,I,l)=>{const m=new Map();rows.forEach((r,j)=>[...r].forEach((v,i)=>{if(v!=='.')m.set((x+i)+','+(y+j),t(I[v]))}));a.blob(m,t(l))};for(const u of[4,w-9])for(const v of[3,h-9])add(MS,u,v,MG,'#2a1208');add(MODE[k],left,Math.floor((h-MODE[k].length)/2),MI,'#0b1120');return a},X,Y,cell);
 const tx=X+left*cell+pic+gap,ty=Y+Math.floor(h*cell/2);if(!on)txt(word,tx,ty+Math.max(1,cell),size,{al:'left',out:0,c:'#05070d'});txt(word,tx,ty,size,{al:'left',out:0,c:t(on?'#0E1428':'#FFF3DC')})}
const CROWN=[2.7,-10.2,20]; // on the lobby capybara: x, foot, width

// The pets are recordings of the game's own pets (bake.luau); the balloons move by the formula of Balloons.luau.
const rowAt=(n,f)=>{let a=0,b=n.at.length-1;if(n.at[0]>f)return null;while(a<b){const m=(a+b+1)>>1;n.at[m]<=f?a=m:b=m-1}return n.rows[a]};
const lerpKeys=(k,t)=>{let i=1;while(i<k.length-1&&k[i][0]<t)i++;const a=k[i-1],b=k[i]||a,u=b[0]===a[0]?1:clamp((t-a[0])/(b[0]-a[0]));return a[1].map((v,j)=>v+(b[1][j]-v)*u)};
const rgb=h=>[0,2,4].map(i=>parseInt(h.substr(i,2),16)),gcache=new Map;
function gradient(key){let g=gcache.get(key);if(g)return g;const[r,o,c,t]=key.split('|'),pc=c?c.split(' ').map(s=>{const[a,b]=s.split(':');return[+a,rgb(b)]}):[[0,[255,255,255]],[1,[255,255,255]]],pt=t?t.split(' ').map(s=>{const[a,b]=s.split(':');return[+a,[+b]]}):[[0,[0]],[1,[0]]];
  const times=[...new Set([...pc,...pt].map(k=>k[0]))].sort((a,b)=>a-b);g={rot:+r*Math.PI/180,off:o.split(',').map(Number),stops:times.map(x=>[x,lerpKeys(pc,x),1-lerpKeys(pt,x)[0]])};gcache.set(key,g);return g}
function fillOf(c,r,w,h){const base=rgb(r[15]),a=r[16];if(!r[19])return`rgba(${base},${a})`;const g=gradient(r[19]),L=Math.abs(w*Math.cos(g.rot))+Math.abs(h*Math.sin(g.rot)),dx=Math.cos(g.rot)*L/2,dy=Math.sin(g.rot)*L/2,x=w/2+g.off[0]*w,y=h/2+g.off[1]*h,lg=c.createLinearGradient(x-dx,y-dy,x+dx,y+dy);
  for(const[t,k,o]of g.stops)lg.addColorStop(clamp(t),`rgba(${k.map((v,i)=>Math.round(v*base[i]/255))},${o*a})`);return lg}
function paintPet(ctx,d,f,k){const rows=d.nodes.map(n=>rowAt(n,f)),kids=d.nodes.map(()=>[]);let top=-1;rows.forEach((r,i)=>{if(!r)return;if(r[0]===0)top=i;else kids[r[0]-1].push(i)});for(const l of kids)l.sort((a,b)=>rows[a][1]-rows[b][1]||a-b);
  const go=(c,i,pw,ph)=>{const r=rows[i];if(!r[2]||d.fx.has(i))return;const w=pw*r[9]+r[7],h=ph*r[10]+r[8],s=r[14],cx=pw*r[5]+r[3]-r[11]*w*s+w*s/2,cy=ph*r[6]+r[4]-r[12]*h*s+h*s/2;
    c.save();c.translate(cx,cy);if(r[13])c.rotate(r[13]*Math.PI/180);if(s!==1)c.scale(s,s);c.translate(-w/2,-h/2);
    if(r[16]>.004&&w>0&&h>0){c.fillStyle=fillOf(c,r,w,h);const e=r[16]>=.99?.3/k:0;if(r[17]){const[a,b]=r[17].split(',').map(Number),q=Math.min(Math.min(w,h)/2,Math.min(w,h)*a+b);c.beginPath();c.roundRect(0,0,w,h,q);c.fill()}else c.fillRect(-e,-e,w+2*e,h+2*e)}
    if(r[18]){const[col,t,al]=r[18].split(',');if(1-al>.004){c.strokeStyle=`rgba(${rgb(col)},${1-al})`;c.lineWidth=+t;c.strokeRect(-t/2,-t/2,w+ +t,h+ +t)}}
    for(const j of kids[i])go(c,j,w,h);c.restore()};if(top>=0)go(ctx,top,0,0)}
for(const p of Object.values(PETS)){p.nodes=p.tracks.map(t=>{let row=[];const at=[],rows=[];for(const[f,ch]of t){row=row.slice();for(let i=0;i<ch.length;i+=2)row[ch[i]-1]=ch[i+1];at.push(f);rows.push(row)}return{at,rows}});p.fx=new Set((Array.isArray(p.fx)?p.fx:[]).map(i=>i-1))}

const ANCHOR={SkyFrog:[0,3]},IDLE=240,CLIMB=135; // recorded frames at 30 fps
const tiny=document.createElement('canvas');tiny.width=W;tiny.height=H;const tctx=tiny.getContext('2d',{willReadFrequently:true}),colors=new Map;
const parse=c=>{let v=colors.get(c);if(!v){v=c[0]==='#'?[...hx(c),255]:(()=>{const m=c.match(/[\d.]+/g).map(Number);return[m[0],m[1],m[2],Math.round(m[3]*255)]})();if(colors.size<4000)colors.set(c,v)}return v};
function toCanvas(g){const im=tctx.createImageData(W,H),d=im.data;g.d.forEach((c,i)=>{if(c){const v=parse(c);d[i*4]=v[0];d[i*4+1]=v[1];d[i*4+2]=v[2];d[i*4+3]=v[3]}});tctx.putImageData(im,0,0);return tiny}
const put=(c,g,alpha=1)=>{c.globalAlpha=alpha;c.drawImage(toCanvas(g),-CX*2,-CY*2,W*2,H*2);c.globalAlpha=1};
const dot=(c,x,y,col,n=1)=>{c.fillStyle=col;c.fillRect(Math.round(x/2)*2-n,Math.round(y/2)*2-n,n*2,n*2)};
const out=u=>1-(1-u)*(1-u);

// How each set goes when a balloon is lost. a runs 0..1; (0, 0) is where the balloon was.
const POPS={
  _burst(c,a,i,cols,n=9,r=34,fall=16){for(let k=0;k<n;k++){const q=k/n*6.283+i,d=out(a)*(r*.6+r*.5*hash(k,i));if(a<.6+.4*hash(k,9))dot(c,Math.cos(q)*d,Math.sin(q)*d+a*a*fall,cols[k%cols.length],a<.4?2:1)}},
  crew(c,a,i){ // a sharp snap, then the empty rubber flutters down, still pulling a face
    if(a<.16){c.fillStyle='#fff8ea';const r=6+a*150;for(let k=0;k<8;k++)for(let n=0;n<3;n++){const q=k*.785;c.fillRect(Math.round(Math.cos(q)*(r+n*3)/2)*2-1,Math.round(Math.sin(q)*(r+n*3)/2)*2-1,2,2)}}
    if(a>.05){const r=CREW[i],g=new G,w=Math.sin(a*16)>0?1:0;g.poly([[9,11+w],[14,9],[20,10],[24,13-w],[22,18],[19,17+w],[17,23],[14,23],[14,18],[10,17]],(x,y)=>x+y<24?r[3]:x+y>36?r[1]:r[2]);g.outline();for(const x of[12,18])g.set(x,12,INK).set(x+2,12,INK).set(x+1,13,INK).set(x,14,INK).set(x+2,14,INK);
      c.save();c.translate(Math.sin(a*8)*14,-10*Math.sin(Math.min(1,a*4)*3.14)+a*a*92);c.rotate(Math.sin(a*8)*.5);put(c,g,a>.85?(1-a)/.15:1);c.restore()}},
  puffers(c,a,i,f){fly(c,a,i,f,1);for(let k=0;k<3;k++){const b=a-.08*(k+1);if(b>0&&a<.9){const[x,y]=path(b,1,i);dot(c,x,y,'#ffffff',k<1?3:2)}}},
  twisties(c,a,i,f){fly(c,a,i,f,-1)},
  cranes(c,a,i){ // unfolds into the sheet it was folded from; the creases are still in it
    const r=CRN[i],u=ease(clamp(a*3.5)),h=4+5.5*u,g=new G,b=Math.sin(a*14)*1.2;for(let y=-10;y<=10;y++)for(let x=-10;x<=10;x++){const Y=y-Math.round(Math.sin((x+10)/20*3.14)*b);if(Math.abs(x)>h||Math.abs(Y)>h)continue;const d=Math.abs(x)===Math.abs(Y)||x===0||Y===0;g.set(CX+x,CY+y,d?r[2]:(x>0)!==(Y>0)?r[4]:r[3])}g.outline(mix(r[0],INK,.6));
    c.save();c.translate(Math.sin(a*9)*16*a,a*a*74);c.rotate(.78*(1-u)+Math.sin(a*9)*.35);put(c,g,a>.85?(1-a)/.15:1);c.restore()},
  boo(c,a,i,f){if(a<.35)put(c,f({}),1-a/.35);if(a<.9&&!(a>.55&&a<.62)){c.fillStyle='#1e1836';for(const x of[-10,6]){c.fillRect(x-2,-10,8,10);c.fillStyle='#ffffff';c.fillRect(x,-8,4,6);c.fillStyle='#1e1836';c.fillRect(x+(a>.62?2:0),-6,2,4)}}},
  bombs(c,a,i){const R=out(Math.min(1,a*1.7))*34,L=[['#ffffff',.62],['#fff3b8',.8],['#ffd23f',1]];if(a<.5){const cols=a<.1?['#ffffff']:['#c2321a','#ff8a2a','#ffd23f','#fffbe6'];cols.forEach((col,k)=>{const q=R*(1-k*.22)*(a<.3?1:1-(a-.3)*1.6);for(let y=-40;y<40;y+=2)for(let x=-40;x<40;x+=2){const an=Math.atan2(y,x),rr=q*(.78+.22*Math.cos(an*8+k*.5+i));if(x*x+y*y<rr*rr){c.fillStyle=col;c.fillRect(x,y,2,2)}}})}
    if(a>.22)for(let k=0;k<8;k++){const q=k*.785+.3,d=16+a*24,z=Math.max(0,(1-a)*8*(.6+hash(k)));const n=Math.round(z/2)*2;c.fillStyle=k%2?'#5b5f78':'#8a8fa8';c.fillRect(Math.round(Math.cos(q)*d/2)*2-n/2,Math.round((Math.sin(q)*d-a*14)/2)*2-n/2,n,n)}},
  fish(c,a,i){for(let k=0;k<16;k++){const q=k/16*6.283,v=20+22*hash(k,i),x=Math.cos(q)*v*out(a),y=Math.sin(q)*v*.7*out(a)-14*a+80*a*a;if(a<.85)dot(c,x,y,['#5cc9f5','#e4fbff','#3aa9e4'][k%3],k%4?1:2)}
    const F=FISH[i],g=new G;g.stamp(12,13,F.rows,F.pal);g.outline();c.save();c.translate(a*16,-54*a+110*a*a);c.rotate(a*5);put(c,g);c.restore()},
  lanterns(c,a,i,f){if(a<.3){c.save();c.beginPath();c.rect(-60,-60+a*220,120,200);c.clip();put(c,f({}));c.restore()}for(let k=0;k<16;k++){const b=clamp((a-hash(k,3)*.3)/.7);if(b<=0||b>=1)continue;dot(c,(hash(k,i)-.5)*30+Math.sin(b*7+k)*6,14-b*64-hash(k,7)*12,b<.3?'#fffbe6':b<.6?'#ffc64a':'#e8542a',b<.35?2:1)}},
  letters(c,a,i,f){c.save();c.globalAlpha=a>.7?(1-a)/.3:1;c.translate(Math.sin(a*30)*3*(1-a),a*a*80);c.rotate((i-1)*.6*a+.3*a);c.scale(1-.35*a,1-.62*out(a));put(c,f({}));c.restore();if(a<.35)POPS._burst(c,a/.35,i,['#ffffff',FOIL[i][3]],6,24,0)},
  worlds(c,a,i){const cols=['#e6f7ff','#ffffff','#a9d8ee'];for(let k=0;k<12;k++){const q=k/12*6.283,d=out(a)*(18+18*hash(k,2));if(a>.92)continue;const x=Math.cos(q)*d,y=Math.sin(q)*d+60*a*a;c.save();c.translate(x,y);c.rotate(a*6+k);c.fillStyle=cols[k%cols.length];c.beginPath();c.moveTo(-4,3);c.lineTo(4,2);c.lineTo(0,-5);c.fill();c.restore()}
    for(let k=0;k<10;k++)dot(c,(hash(k,5)-.5)*50+Math.sin(a*8+k)*4,-20+hash(k,6)*20+a*46,i===0&&k%2?'#ff9ec0':'#ffffff');c.fillStyle=INK;c.fillRect(-13,13+90*a*a,26,10);c.fillStyle='#b8672f';c.fillRect(-11,15+90*a*a,22,4);c.fillStyle='#5a2c14';c.fillRect(-11,19+90*a*a,22,2)},
  planets(c,a,i,f){const u=clamp(a/.45);if(u<1){c.save();c.rotate(u*u*7);c.scale(1-u*.92,1-u*.92);put(c,f({}));c.restore()}const R=a<.45?u*9:9*(1-ease(clamp((a-.6)/.25)));
    for(let y=-30;y<30;y+=2)for(let x=-34;x<34;x+=2){const d=Math.hypot(x+1,(y+1)),e=Math.hypot(x+1,(y+1)*3.2);if(d<R){c.fillStyle='#07040f';c.fillRect(x,y,2,2)}else if(d<R+2.2||(e<R*2.5&&e>R*1.8)){c.fillStyle=e<R*2.5&&d>R+2.2?'#c58bff':'#ffd98a';c.fillRect(x,y,2,2)}}
    if(a<.5)for(let k=0;k<10;k++){const q=k*.628+a*9,d=40*(1-u);dot(c,Math.cos(q)*d,Math.sin(q)*d,'#ffffff')}if(a>.82){const r=(a-.82)/.18*40;for(let k=0;k<20;k++){const q=k*.314;dot(c,Math.cos(q)*r,Math.sin(q)*r*.5,'#c58bff')}}},
  holes(c,a,i,f){const u=clamp(a/.5);if(u<1){const h=Math.max(1,44*(1-ease(u)));c.save();c.beginPath();c.rect(-30,-1-h/2,60,h);c.clip();put(c,f({}));c.restore();c.fillStyle='#ffffff';const w=Math.round((10+Math.min(1,u*2)*8)*(1-u*.4))*2;if(u>.35)c.fillRect(-w/2,-1,w,2)}else{const b=(a-.5)/.5,n=Math.round(10*(1-b));c.fillStyle='#ffffff';c.fillRect(-n,-1,n*2,2);c.fillRect(-1,-n,2,n*2)}},
};
POPS.now=(c,a,i)=>POPS._burst(c,a,i,BASE,6,30,20);
const path=(a,d,i)=>[d*(Math.sin(a*11+i)*26+a*30),-a*130+Math.sin(a*17)*16];
const fly=(c,a,i,f,d)=>{const[x,y]=path(a,d,i),z=1-a*.72;c.save();c.translate(x,y);c.rotate(d*a*13);c.scale(z,z);if(a<.93)put(c,f({climb:Math.max(0,.6-a)}));c.restore()};

// One scene: a pet, its three balloons and what they are doing.
class Scene{
  constructor(canvas,set,pet,opt={}){Object.assign(this,{canvas,set,pet,k:1.5,t:hash(set.id.length,set.id.charCodeAt(1))*3,q:0,climb:0,mode:'idle',at:0,lost:[],bg:[727,420],cy:.7},opt);this.c=canvas.getContext('2d');this.words='SKY';this.next='SKY';this.flip=1}
  go(mode){if(mode==='pop'){const alive=[0,1,2].filter(i=>this.lost[i]===undefined);if(!alive.length){this.lost=[];return}this.lost[alive[alive.length-1]]=0;this.scare=this.t;this.say('OOF')}else if(this.mode==='idle'){this.mode='climb';this.at=0;this.say('WOW')}}
  say(w){this.next=w;this.wordAt=this.t}
  step(dt){this.t+=dt;if(this.mode==='climb'){this.at+=dt;const a=this.at,u=a<.35?a/.35:a<1.9?1:a<2.4?1-(a-1.9)/.5:0;this.climb=ease(u);if(a>=CLIMB/30){this.mode='idle';this.climb=0}}this.q+=this.climb*dt;
    this.lost=this.lost.map(v=>v===undefined?v:v+dt);if(this.wordAt!==undefined&&this.t-this.wordAt>3.2&&this.next!=='SKY')this.say('SKY');if(this.lost.some(v=>v>3.4))this.lost=[]}
  draw(){const c=this.c,cw=this.canvas.width,ch=this.canvas.height,k=this.k*this.dpr,X=Math.round(cw/2),Y=Math.round(ch*this.cy);c.setTransform(1,0,0,1,0,0);c.imageSmoothingEnabled=false;
    const z=this.dpr*(this.zoom||1),lift=this.climb*26,bw=cw/z,bh=ch/z;c.drawImage(FOREST,clamp(this.bg[0]-bw/2,215,1240-bw),clamp(this.bg[1]-bh*this.cy-lift,146,764-bh),bw,bh,0,0,cw,ch);
    if(this.climb>.05){c.fillStyle='rgba(255,255,255,.5)';for(let n=0;n<14;n++){const x=Math.round(hash(n,4)*cw/k/2)*2*k,h=(14+20*hash(n,5))*k*this.climb,y=((hash(n,6)*ch+this.q*900*this.dpr*(.6+hash(n,8)))%(ch+h*2))-h;if(Math.abs(x-X)>32*k)c.fillRect(x,y,k*2,h)}}
    c.setTransform(k,0,0,k,X,Y);const t=this.t,cl=this.climb,s0=this.set,T=Math.floor(t*12)/12,[ax,ay]=ANCHOR[this.pet]||[0,0],gap=s0.gap||38,popped=this.lost.findIndex(v=>v!==undefined&&v<.7);
    const forms=[1,2,3].map(i=>{const side=i-2,x=side*(gap+cl*8)+Math.sin(t*1.4+i)*4,y=-69-(i===2?15:0)-Math.sin(t*1.9+i)*5-cl*13,rot=s0.still?0:(Math.sin(t*1.8+i)*(s0.old?7:4)*(1-cl*.5)+side*cl*(s0.old?14:8));return{x,y,rot}});
    // letters turn over one after another when the word changes
    let word=()=>'SKY',flips=[1,1,1];if(s0.id==='letters'){const a=t-(this.wordAt??-9);const old=this.prev||'SKY';flips=[0,1,2].map(i=>{const u=clamp((a-i*.09)/.28);return u>=1?1:Math.abs(Math.cos(u*Math.PI))});word=i=>[0,1,2].map(j=>clamp((a-j*.09)/.28)>=.5?this.next[j]:old[j]).join('');if(a>.6)this.prev=this.next}
    const sprite=(i,more={})=>s0.draw(i,T,{climb:cl,q:this.q,wx:forms[i].x,wy:forms[i].y,scared:popped>=0&&popped!==i,word:word(i),flip:flips[i],...more});
    const shots=forms.map((f,i)=>this.lost[i]===undefined?sprite(i):null);
    forms.forEach((f,i)=>{const g=shots[i];if(!g)return;let low=H-1;if(s0.old)low=27;else if(g.low)low=g.low;else while(low>0&&!g.get(g.tie??16,low))low--;const ty=(low+1-CY)*2,tx=((g.tie??16)+.5-CX)*2,a=f.rot*Math.PI/180,x=f.x+Math.cos(a)*tx-Math.sin(a)*ty,y=f.y+Math.sin(a)*tx+Math.cos(a)*ty,mx=(x+ax)/2+Math.sin(t*2.1+i)*2.2*(1-cl),my=(y+ay)/2+3*(1-cl);c.strokeStyle=s0.line;c.lineWidth=1.2;c.beginPath();c.moveTo(ax,ay);s0.old?c.lineTo(x,y-1):c.quadraticCurveTo(mx,my,x,y-1);c.stroke()});
    for(const i of[0,2,1]){const f=forms[i];c.save();c.translate(Math.round(f.x*this.k)/this.k,Math.round(f.y*this.k)/this.k);c.rotate(f.rot*Math.PI/180);
      if(shots[i])s0.old?paintNow(c,i,t):put(c,shots[i]);else{c.rotate(-f.rot*Math.PI/180);const a=this.lost[i]/(s0.pop||1.25);if(a<.12&&!['now','cranes','planets','holes','lanterns','boo'].includes(s0.id)&&this.lost[i]<.07){put(c,sprite(i,{scared:true}))}else if(a<1)POPS[s0.id](c,a,i,m=>sprite(i,{scared:false,...m}))}c.restore()}
    c.save();const pt=t%16,idle=Math.floor((pt<8?pt:16-pt)*30),fr=this.mode==='climb'?IDLE+Math.min(CLIMB-1,Math.floor(this.at*30)):Math.min(IDLE-1,idle);c.translate(0,-cl*6);paintPet(c,PETS[this.pet],fr,k);c.restore()}
}

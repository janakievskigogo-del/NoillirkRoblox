'use strict';
// Every balloon is drawn on a small grid of pixels (one pixel = 2 of the pets' units), the same way the game draws its pets.
// draw(i, t, s) -> G: i which of the three, t seconds, s {climb 0..1, wx, wy where the balloon is, scared, puff}
const W=33,H=38,CX=16.5,CY=16.5,INK='#1b1726';
const hx=h=>[1,3,5].map(i=>parseInt(h.substr(i,2),16));
const mix=(a,b,u)=>{const p=hx(a),q=hx(b);return'#'+p.map((v,i)=>Math.round(v+(q[i]-v)*u).toString(16).padStart(2,'0')).join('')};
const hash=(x,y=0)=>{let h=Math.imul(x|0,374761393)+Math.imul(y|0,668265263)|0;h=Math.imul(h^h>>>13,1274126177);return((h^h>>>16)>>>0)/4294967296};
const clamp=(v,a=0,b=1)=>Math.max(a,Math.min(b,v)),ease=u=>u*u*(3-2*u);
class G{
  constructor(w=W,h=H){this.w=w;this.h=h;this.d=new Array(w*h).fill(null)}
  set(x,y,c){x=Math.floor(x);y=Math.floor(y);if(c&&x>=0&&y>=0&&x<this.w&&y<this.h)this.d[y*this.w+x]=c;return this}
  get(x,y){x=Math.floor(x);y=Math.floor(y);return x<0||y<0||x>=this.w||y>=this.h?null:this.d[y*this.w+x]}
  cut(x,y){x=Math.floor(x);y=Math.floor(y);if(x>=0&&y>=0&&x<this.w&&y<this.h)this.d[y*this.w+x]=null}
  rect(x,y,w,h,c){for(let j=0;j<h;j++)for(let i=0;i<w;i++)this.set(x+i,y+j,c);return this}
  // an ellipse; f a colour or (nx, ny, x, y) -> colour; taper narrows its lower half like a balloon
  ell(cx,cy,rx,ry,f,taper=0,rot=0){const c=Math.cos(rot),s=Math.sin(rot),R=Math.max(rx,ry)+1;
    for(let y=Math.floor(cy-R);y<=cy+R;y++)for(let x=Math.floor(cx-R);x<=cx+R;x++){const dx=x+.5-cx,dy=y+.5-cy,u=(dx*c+dy*s),v=(dy*c-dx*s),ny=v/ry,k=ny>0?1-taper*ny*ny:1,nx=u/(rx*k);
      if(nx*nx+ny*ny<=1)this.set(x,y,typeof f==='function'?f(nx,ny,x,y):f)}return this}
  poly(p,c){const xs=p.map(q=>q[0]),ys=p.map(q=>q[1]),x0=Math.max(0,Math.floor(Math.min(...xs))),x1=Math.min(this.w-1,Math.max(...xs)),y0=Math.max(0,Math.floor(Math.min(...ys))),y1=Math.min(this.h-1,Math.max(...ys));for(let y=y0;y<=y1;y++)for(let x=x0;x<=x1;x++){const X=x+.5,Y=y+.5;let ins=false;for(let i=0,j=p.length-1;i<p.length;j=i++){const[a,b]=p[i],[e,f]=p[j];if(b>Y!==f>Y&&X<(e-a)*(Y-b)/(f-b)+a)ins=!ins}if(ins)this.set(x,y,typeof c==='function'?c(x,y):c)}return this}
  stamp(x,y,rows,pal,flip){rows.forEach((r,j)=>{for(let i=0;i<r.length;i++){const c=pal[r[flip?r.length-1-i:i]];if(c)this.set(x+i,y+j,c)}});return this}
  blit(o,x=0,y=0){for(let j=0;j<o.h;j++)for(let i=0;i<o.w;i++){const c=o.d[j*o.w+i];if(c)this.set(x+i,y+j,c)}return this}
  under(o){for(let k=0;k<this.d.length;k++)this.d[k]=this.d[k]||o.d[k];return this}
  outline(c=INK){const s=this.d.slice(),q=(x,y)=>x>=0&&y>=0&&x<this.w&&y<this.h&&s[y*this.w+x];for(let y=0;y<this.h;y++)for(let x=0;x<this.w;x++)if(!s[y*this.w+x]&&(q(x-1,y)||q(x+1,y)||q(x,y-1)||q(x,y+1)))this.d[y*this.w+x]=c;return this}
}
// light from the upper left: 0 darkest .. 4 lightest
const lit=(nx,ny,sharp=1)=>{const z=Math.sqrt(Math.max(0,1-nx*nx-ny*ny)),l=-.48*nx-.58*ny+.66*z;return l<.08?0:l<.42?1:l<.82?2:l<.955?3:4};
const ball=r=>(nx,ny)=>r[lit(nx,ny)];
const knot=(g,r,y=25)=>g.rect(15,y,3,1,r[1]).rect(14,y+1,5,1,r[2]).set(14,y+1,r[3]).set(18,y+1,r[0]);
const shine=(g,x=11,y=10,c='#fff8ea')=>g.rect(x,y+1,2,3,c).rect(x+1,y,2,1,c).set(x,y+5,c);
const body=(g,r)=>{knot(g,r);g.ell(CX,CY,7.5,8.6,ball(r),.18);return g};
const blinkAt=(t,i,every=3.7)=>((t+i*1.31)%every)<.13;

// ---------------------------------------------------------------- what the shop sells today
// painted exactly like Balloons.luau does, in the pets' own units; the view goes through all six skins
const BASE=['#83bdea','#f2c75e','#ee9fb7'],SKINS=[['Sunrise','',[[-11,-6,22,3],[-8,1,16,2]]],['Mint','#78d6aa',[[-10,-8,5,3],[-6,-5,5,3],[-2,-2,5,3],[2,-5,5,3],[6,-8,5,3]]],['Grape','#966ed2',[[-11,-5,22,4],[-10,-1,20,5],[-8,4,16,6]]],['Ember','#e65032',[[-6,1,10,6],[-4,-5,4,8],[1,-9,3,13],[4,-1,3,6]]],['Polka','#f5a0c8',[[-9,-8,4,4],[3,-10,4,4],[-2,-2,4,4],[6,4,4,4],[-8,6,4,4]]],['Starlight','#fadc6e',[[-1,-11,3,17],[-7,-5,15,3],[-4,-7,9,7]]]];
const paintNow=(c,i,t)=>{const[id,base,marks]=SKINS[Math.floor(t/2.2)%6],col=base?mix(base,BASE[i],i*.12):BASE[i],b=(x,y,w,h,f)=>{c.fillStyle=f;c.fillRect(x,y,w,h)};b(-15,-18,30,31,'#302b37');b(-10,-23,20,41,'#302b37');b(-4,18,8,5,'#302b37');b(-12,-17,24,28,col);b(-9,-20,18,35,col);b(-5,12,10,5,col);b(-8,-15,5,8,'#fff1df');b(-8,-5,3,3,'#fff1df');marks.forEach((m,j)=>b(...m,id==='Ember'||id==='Starlight'?'#fff0ac':mix(col,'#fff3dd',id==='Grape'?(j+1)*.19:.55)))};
const now=()=>new G;

// ---------------------------------------------------------------- 1 THE CREW: three friends with moods
const CREW=[['#2a5fb0','#3f86dc','#5fb0f5','#9ad6ff','#d8f3ff'],['#b8650f','#e39320','#ffc53d','#ffe07a','#fff5c2'],['#a53a72','#dc5b93','#ff8fb8','#ffbdd5','#ffe6ef']];
const crew=(i,t,s)=>{const g=body(new G,CREW[i]),k='#241a33',w='#fff8ea',up=s.climb>.35,sh=s.scared;g.outline();shine(g,11,9);
  const look=sh?0:Math.round(Math.sin(t*.9+i*2)*1.2),bl=blinkAt(t,i);
  if(sh){g.rect(12,13,3,4,w).rect(18,13,3,4,w).rect(13,14,1,2,k).rect(19,14,1,2,k).rect(15,19,3,3,k).rect(16,21,1,1,'#ff6f7d');return g}
  if(i===0){ // the happy one
    if(bl)g.rect(12,16,3,1,k).rect(18,16,3,1,k);else{g.rect(12+look,14,2,3,k).rect(19+look,14,2,3,k).set(12+look,14,w).set(19+look,14,w)}
    if(up)g.rect(14,18,5,1,k).rect(14,19,5,2,k).rect(15,21,3,1,k).rect(15,20,3,1,'#ff6f7d');else g.set(14,18,k).rect(15,19,3,1,k).set(18,18,k);
    g.rect(10,17,2,1,'#ff9fb5').rect(21,17,2,1,'#ff9fb5')}
  if(i===1){ // the grumpy one, who never admits that it is fun
    g.set(11,12,k).rect(12,13,3,1,k).rect(18,13,3,1,k).set(21,12,k);
    if(bl)g.rect(12,16,3,1,k).rect(18,16,3,1,k);else g.rect(12+look,14,2,3,k).rect(19+look,14,2,3,k).set(12+look,15,w).set(19+look,15,w);
    if(up)g.rect(14,20,4,1,k).set(18,19,k);else g.set(14,20,k).rect(15,19,3,1,k).set(18,20,k)}
  if(i===2){ // the sleepy one, who wakes up for the climb
    if(up){g.rect(12,13,3,4,w).rect(18,13,3,4,w).rect(13,14,2,2,k).rect(18,14,2,2,k).rect(15,19,3,2,k)}
    else{g.rect(12,15,3,1,k).set(11,14,k).rect(18,15,3,1,k).set(21,14,k);const b=(t*.8)%1;b<.75?g.rect(16,18,2,2,k).set(17,18,'#ff6f7d'):g.rect(16,19,2,1,k);
      const z=(t*.55)%1.4;if(z<1){const zx=22+Math.floor(z*4),zy=9-Math.floor(z*7);g.rect(zx,zy,3,1,w).set(zx+1,zy+1,w).rect(zx,zy+2,3,1,w)}}
    g.rect(10,17,2,1,'#ff6f9c').rect(21,17,2,1,'#ff6f9c')}
  return g};

// ---------------------------------------------------------------- 2 PUFFERS: pufferfish that blow up when you climb
const PUFF=[['#a8620f','#d98c1c','#ffbe3b','#ffdc78','#fff2bd'],['#0f6f78','#1a9d9c','#36cfc0','#86eed8','#d8fff2'],['#5b35a8','#7d50d6','#a67cf5','#cbacff','#eee0ff']];
const puffers=(i,t,s)=>{ // seen from the side, all three swim to the right
  const g=new G,r=PUFF[i],k=INK,w='#ffffff',p=s.scared?1:clamp(s.climb*1.2+.06*Math.sin(t*2.2+i)),R=6+2*p,cx=17,cy=15.5,big=p>.5,belly=['#b9a27a','#dccb9f','#f8ebcc','#fffaf0','#ffffff'];
  const n=16,len=.3+2.7*p;for(let q=0;q<n;q++){const a=(q+.5)/n*Math.PI*2,e=Math.cos(a),f=Math.sin(a);if(e>.9||e<-.9||f>.9)continue;const x=cx+e*(R-.8),y=cy+f*(R-.8);g.poly([[x-f*1.2,y+e*1.2],[x+f*1.2,y-e*1.2],[x+e*(len+1),y+f*(len+1)]],f>.25?belly[1]:r[1])}
  const wag=Math.sin((t*5+s.q*13)+i)>0?1:0,tx=Math.floor(cx-R-4);
  g.poly([[cx-R+1,cy-1.6],[cx-R+1,cy+1.8],[tx,cy+4.4-wag],[tx+1.4,cy],[tx,cy-4.4+(1-wag)]],(x,y)=>(x+y)%3?r[1]:r[3]);
  if(!big)g.poly([[cx-3,cy-R+1.4],[cx-1,cy-R-2.4],[cx+3,cy-R+1.4]],r[1]);
  g.rect(15,cy+R-.5,3,2,belly[1]).rect(14,cy+R+1.5,5,1,belly[2]);
  g.ell(cx,cy,R,R*.98,(nx,ny,x,y)=>{const l=lit(nx,ny);return ny>.26+.2*nx?belly[l]:r[l]});
  for(const[x,y]of[[-3.4,-R+2.2],[-.6,-R+1.1],[-4.8,-1.2],[-2.2,-1.9]])g.rect(cx+x,cy+y,2,1,r[1]);
  g.outline();
  const ex=Math.floor(cx+R*.18),ey=Math.floor(cy-3.4),ew=big?5:4,bl=blinkAt(t,i,4.1)&&!big;
  if(bl)g.rect(ex,ey+2,4,1,k);else{g.rect(ex,ey+1,ew,ew-2,w).rect(ex+1,ey,ew-2,ew,w);g.rect(ex+(big?2:1),ey+1,2,big?2:3,k).set(ex+(big?2:1),ey+1,'#ffffff')}
  const mx=Math.floor(cx+R-1.6),my=Math.floor(cy+1.4);if(big)g.rect(mx,my,3,3,'#e2566f').rect(mx+1,my+1,2,1,k).outline&&0;else g.rect(mx,my,2,1,'#e2566f').rect(mx,my+1,2,1,'#c23a5a');
  g.rect(ex-1,my,2,1,'#ff9f9a');
  const f=Math.sin((t*6+s.q*15)+i)>0?1:0;g.rect(cx-3,cy+1-f,3,2,r[3]).rect(cx-4,cy+2-f,3,2,r[2]).rect(cx-4,cy+4-f,2,1,r[1]);
  return g};

// ---------------------------------------------------------------- 3 TWISTIES: twisted balloon animals
const TW={blue:['#1c4fae','#2f77e0','#4f9dff','#93c8ff','#eaf6ff'],pink:['#ad2a63','#e14283','#ff6ea6','#ffabc9','#fff0f6'],green:['#1c7a3c','#2fa655','#55d077','#9defa9','#efffef'],gold:['#b8650f','#e39320','#ffc53d','#ffe07a','#fffbe0'],red:['#9a1c2c','#cf3040','#f7505c','#ff929a','#ffeaea']};
const seg=(g,x,y,rx,ry,r,rot=0)=>{const o=new G;o.ell(x,y,rx,ry,ball(r),0,rot);const L=mix(r[0],INK,.62);o.outline(L);const c=Math.cos(rot),s=Math.sin(rot),q=rx>ry?[-rx*.35,-ry*.45]:[-rx*.4,-ry*.45];o.set(x+q[0]*c-q[1]*s,y+q[0]*s+q[1]*c,r[4]);g.blit(o)};
const twisties=(i,t,s)=>{const g=new G,u=s.climb,run=t*3+s.q*13;
  if(i===0){const r=TW.blue,a=u>.2?Math.sin(run)*2.2:0,wag=Math.sin(t*5+s.q*6)*.35;
    {const a=-(.5+wag);seg(g,8.6+3.2*Math.sin(a),14.6-3.2*Math.cos(a),1.8,3.4,r,a)}seg(g,9.6+a*.6,21,1.9,3.5,r,-a*.14);seg(g,20.2-a*.6,21,1.9,3.5,r,a*.14);seg(g,14.3,16.2,5.4,2.6,r);seg(g,12-a*.6,21.4,2,3.7,r,a*.14);seg(g,22.6+a*.6,21.4,2,3.7,r,-a*.14);
    seg(g,20.8,12,2,3.2,r,.12);seg(g,19-wag,6.4,1.8,3.3,r,-.5);seg(g,21.6-wag,5.8,1.8,3.4,r,-.1);seg(g,25,9.4,3.7,2.3,r,.08);g.rect(28,8,2,2,INK).rect(22,8,1,2,INK);g.tie=14;g.low=18}
  if(i===1){const c=[16.5,12.3],n=6,sp=t*.25+s.q*3;seg(g,16.5,22.6,1.6,4.8,TW.green);seg(g,12.8,23.2,3.2,1.7,TW.green,.45);seg(g,20.2,21.8,3.2,1.7,TW.green,-.45);
    for(let k=0;k<n;k++){const a=k/n*Math.PI*2+sp;seg(g,c[0]+Math.cos(a)*5.3,c[1]+Math.sin(a)*5.3,3.2,2.7,TW.pink,a)}seg(g,c[0],c[1],2.9,2.9,TW.gold)}
  if(i===2){const q=new G,r=TW.red;seg(q,16.5,9.6,2.5,8.6,r);seg(q,16.5,24.5,1.8,3.4,TW.gold);seg(q,12,19.6,3.7,1.9,TW.gold,-.18);seg(q,21,19.6,3.7,1.9,TW.gold,.18);seg(q,16.5,19.4,1.9,1.9,TW.gold);g.blit(q)}
  return g};

// ---------------------------------------------------------------- 4 BOO CREW: ghosts
const BOO=[['#8fa0d8','#b9c6f0','#e6ecff','#ffffff','#ffffff'],['#4aa58c','#74cfae','#b0f2d3','#e2fff0','#ffffff'],['#7a5cc2','#a283e6','#cfb6ff','#efe4ff','#ffffff']];
const boo=(i,t,s)=>{const g=new G,r=BOO[i],k='#1e1836',up=s.climb>.3,shy=!up&&!s.scared&&((t+i*2.6)%7.8)<1.5,b=s.gone;
  const hem=x=>23+[0,1,2,1,0,1,2,1][(x+Math.floor(t*5)+i*3)%8]-(x<11||x>21?1:0);
  const f=(x,y)=>{const nx=(x+.5-CX)/7.5,ny=y<16?(y+.5-15.5)/9.3:0;return nx*nx+ny*ny<=1?r[Math.max(0,lit(nx*.95,y<16?ny*.95:.2)-(y>21?1:0))]:null};
  for(let x=9;x<=23;x++)for(let y=6;y<=hem(x);y++)g.set(x,y,f(x,y));
  const ay=up?Math.round(11+Math.sin(t*9)*.6):18+Math.round(Math.sin(t*2+i)*.6);
  if(!shy)for(const d of[-1,1]){const x=d<0?6:24;g.rect(x,ay,3,3,r[d<0?3:1]).rect(x+(d<0?-1:1),ay+(up?-1:0),2,2,r[d<0?3:1])}
  g.outline(mix(r[0],INK,.7));
  const X=up||s.scared?0:Math.round(Math.sin(t*.8+i)*1.4);
  if(shy){g.d=g.d.map(c=>c&&`rgba(${hx(c)},.42)`);g.rect(11,14,3,1,k).rect(18,14,3,1,k).rect(15,18,3,1,k).rect(10,16,2,1,'#ff9fbe').rect(21,16,2,1,'#ff9fbe')}
  else if(up){g.rect(11,11,3,4,k).rect(19,11,3,4,k).set(12,12,'#ffffff').set(20,12,'#ffffff').rect(13,17,7,1,k).rect(13,18,7,2,k).rect(14,20,5,1,k).rect(15,19,3,1,'#ff5f7e').rect(15,20,3,2,'#ff5f7e')}
  else if(s.scared){g.rect(11,12,3,4,k).rect(19,12,3,4,k).rect(12,13,1,1,'#ffffff').rect(20,13,1,1,'#ffffff').rect(15,18,3,3,k)}
  else{blinkAt(t,i)?g.rect(12+X,14,2,1,k).rect(19+X,14,2,1,k):g.rect(12+X,12,2,4,k).rect(19+X,12,2,4,k).set(12+X,12,'#ffffff').set(19+X,12,'#ffffff');i===1?g.rect(15+X,18,3,2,k):i===2?g.set(14+X,18,k).rect(15+X,19,3,1,k).set(18+X,18,k).set(16+X,20,'#ff5f7e'):g.rect(15+X,18,3,1,k)}
  if(!s.scared&&!shy)g.rect(10+X,16,2,1,'#ffa9c4').rect(21+X,16,2,1,'#ffa9c4');
  return g};

// ---------------------------------------------------------------- 5 FISH BUBBLES: water balloons with somebody inside
const FISH=[{rows:['...aaa....','t.abbbba..','ttabbwkba.','tabbbbbbbo','ttabbbbba.','t..aabba..','....aa....'],pal:{a:'#d9480f',b:'#ff8a2a',w:'#ffffff',k:'#1b1726',t:'#ffb95e',o:'#d9480f'}},
 {rows:['....yy....','t.abbbba..','tabcbbwka.','ttcccbbbbo','tabcbbbba.','t.abbbba..','....yy....'],pal:{a:'#1a3f9e',b:'#3f7df0',c:'#152a63',w:'#ffffff',k:'#1b1726',t:'#ffd23f',y:'#ffd23f',o:'#1a3f9e'}},
 {rows:['.g......g.','gg.bbbb.gg','g.bbbbbb.g','.gbkbbkbg.','g.bbmmbb.g','...bbbb...','..b.bb.b..'],pal:{b:'#ffb3cf',g:'#e0407c',k:'#1b1726',m:'#c23a6a'}}];
const fish=(i,t,s)=>{const g=new G,F=FISH[i],rim='#e9fbff';knot(g,['#3f8fb5','#66b7d6','#9fe0f2','#d6f7ff','#ffffff']);
  const slosh=Math.sin(t*2.6+i)*(1.1+s.climb*1.6),lvl=11-s.climb*1.5;
  g.ell(CX,CY,7.5,8.6,(nx,ny,x,y)=>{const top=lvl+(x-CX)/7*slosh+Math.sin(x*.9+t*5)*.35;if(y<top)return'rgba(214,246,255,.34)';if(y<top+1)return'#e4fbff';const d=nx*nx+ny*ny;return y>21||nx>.72&&ny>.0?'#1f86c9':d>.74?'#3aa9e4':y>17?'#3fb2ea':'#5cc9f5'},.18);
  for(let k=0;k<3;k++){const b=(t*(.5+k*.13)+s.q+k*.37)%1,x=12+k*4+Math.round(Math.sin(t*3+k)*.7),y=Math.round(23-b*11);if(g.get(x,y)&&y>lvl+1)g.set(x,y,'#e4fbff')}
  const L=t*.55+i*1.7,dir=Math.cos(L)>0,fx=Math.round(11.5+Math.sin(L)*1.6),fy=Math.round(14.5+Math.sin(t*1.7+i)*.9+s.climb*.6),wig=Math.floor(t*6)%2;
  const o=new G;const rows=F.rows.slice();if(i<2&&wig){rows[1]='.'+rows[1].slice(1);rows[5]='.'+rows[5].slice(1)}
  o.stamp(fx,fy,rows,F.pal,!dir&&i<2);for(let y=0;y<H;y++)for(let x=0;x<W;x++)if(o.get(x,y)&&g.get(x,y))g.set(x,y,o.get(x,y));
  g.outline('#1d4a6e');g.rect(11,9,1,4,rim).rect(12,8,2,1,rim).set(11,14,rim).set(21,20,'#bfeeff').set(20,21,'#bfeeff');return g};

// ---------------------------------------------------------------- 6 LANTERNS: paper sky lanterns
const LAN=[['#8f1f1c','#c93a24','#f0642c','#ff9a3c','#ffd06b','#fff3b8'],['#8a4a0c','#c97814','#f0a326','#ffc64a','#ffe28a','#fffbd8'],['#7a1f55','#b83272','#ea5488','#ff86a0','#ffbfa8','#fff0c4']];
const LSYM=[['.....f.','...fff.','..ffff.','.ffff..','.fff...','.f.....','f......'],['...f...','..fff..','fffffff','.fffff.','.ff.ff.'],['..fff..','.ff....','ff.....','ff.....','.ff..f.','..fff..']];
const lanterns=(i,t,s)=>{const g=new G,r=LAN[i],fl=Math.sin(t*9+i*2)*.5+Math.sin(t*14.7+i)*.5,rows=[9,13,15,15,15,15,15,15,15,15,15,15,13,13,13,11,11];
  rows.forEach((w,j)=>{const y=6+j,x0=Math.floor(CX-w/2);for(let x=x0;x<x0+w;x++){const nx=(x+.5-CX)/7.5,h=Math.hypot(nx*1.15,(y-23)/11)-.06*fl-.16*s.climb;let k=h<.34?4:h<.72?3:h<1.15?2:1;if((j===5||j===11)&&k)k--;if(nx>.8||nx<-.93)k=Math.max(0,Math.min(k,1));g.set(x,y,r[k])}});
  const o=new G;o.stamp(13,9,LSYM[i],{f:fl>.55||s.climb>.4?'#fffbe6':r[5]});const c=o.d.slice();o.outline(r[1]);o.d.forEach((v,k)=>{if(v&&!c[k])g.d[k]=r[1]});c.forEach((v,k)=>{if(v)g.d[k]=v});
  g.rect(14,5,5,1,'#f7c948').rect(12,23,9,1,'#f7c948').rect(12,24,9,1,'#a8641a');g.outline(mix(r[0],INK,.55));
  const q=Math.floor(t*10+i)%3;g.rect(14,21,5,2,r[5]).rect(15,20-(q===1?1:0),3,2,'#fffbe6').set(16,18-(q===2?1:0),'#fffbe6').set(16,19,'#fffbe6');
  const sw=Math.round(Math.sin(t*2.4+i)*.9);for(const x of[11,21])g.set(x,24,'#f7c948').rect(x,25,1,1,'#f7c948').rect(x+sw,26,1,3,'#e8505b').set(x+sw,28,'#ffb95e');
  return g};

// ---------------------------------------------------------------- 7 SHORT FUSE: bombs whose fuse burns down with the clock
const BOMB=[['#0c0e1a','#1b2036','#2e3654','#56618a','#aeb9e0'],['#5a0d1c','#911a2b','#cc2f3b','#f5605f','#ffc0b0'],['#2b1259','#4a2391','#6d3ccb','#9b70f0','#ddc8ff']];
const EMB=[['.wwwww.','wwwwwww','w..w..w','w..w..w','www.www','.wwwww.','.w.w.w.'],['...ww','..ww.','.www.','wwwww','.www.','.ww..','ww...'],['...w...','...w...','wwwwwww','.wwwww.','..www..','.ww.ww.','.w...w.']];
const bombs=(i,t,s)=>{const g=new G,r=BOMB[i],left=s.fuse??1-(((t+i*.35)%8)/8)*.85;
  g.rect(15,24,3,2,'#8a5a2b').rect(14,26,5,1,'#b57b3c');g.ell(CX,16.8,7.6,7.6,ball(r));g.rect(14,7,5,2,'#7f88a6').rect(14,7,5,1,'#c4cbe0').rect(14,9,5,1,'#4a5170');
  const path=[[16,6],[16,5],[17,4],[18,3],[19,3],[20,3],[21,4],[22,5],[23,5],[24,4]],n=Math.max(1,Math.round(path.length*left));
  for(let k=0;k<n;k++)g.set(...path[k],k%2?'#d9b98a':'#f3e2bd');g.outline();
  g.stamp(13,14,EMB[i],{w:'#fff3dc'});g.rect(11,12,2,2,r[4]).set(11,14,r[4]).set(13,11,r[4]);
  const[x,y]=path[n-1],f=Math.floor(t*14+i)%4;g.rect(x-1,y-1,3,3,f%2?'#ffd23f':'#ff8a2a').set(x,y,'#ffffff');
  for(const[a,b]of[[[-2,0],[2,0],[0,-2],[0,2]],[[-2,-2],[2,-2],[2,2],[-2,2]],[[-3,0],[0,-3],[3,0],[0,-2]],[[2,-3],[-3,-1],[3,1],[-2,2]]][f])g.set(x+a,y+b,f>1?'#ff8a2a':'#fff3b8');return g};

// ---------------------------------------------------------------- 8 LOUD LETTERS: foil letters that say how it went
const GL={S:['..#######..','.#########.','###########','####...####','####.......','########...','.#########.','...########','.......####','####...####','###########','.#########.','..#######..'],
K:['####...####','####..#####','####.#####.','#########..','########...','#######....','#######....','########...','#########..','####.#####.','####..#####','####...####','####...####'],
Y:['####...####','####...####','####...####','#####.#####','.#########.','..#######..','...#####...','...#####...','...#####...','...#####...','...#####...','...#####...','...#####...'],
W:['####.....####','####.....####','####.....####','####.###.####','####.###.####','####.###.####','####.###.####','#############','#############','#############','.#####.#####.','.####...####.','..##.....##..'],
O:['..#######..','.#########.','###########','####...####','####...####','####...####','####...####','####...####','####...####','####...####','###########','.#########.','..#######..'],
F:['###########','###########','###########','####.......','####.......','#########..','#########..','#########..','####.......','####.......','####.......','####.......','####.......']};
const FOIL=[['#9c5a08','#d98e14','#ffc22e','#ffe27a','#ffffff'],['#a31552','#dd2f78','#ff5fa0','#ffa3c8','#ffffff'],['#0f5fa8','#1f8fe0','#46bbff','#a1e0ff','#ffffff']];
const letters=(i,t,s)=>{const g=new G,r=FOIL[i],w=s.word||'SKY',m=GL[w[i]],hh=m.length,ww=m[0].length,x0=Math.floor(CX-ww/2),y0=8,on=(x,y)=>y>=0&&y<hh&&x>=0&&x<ww&&m[y][x]==='#',band=((t*9+i*9)%46)-8;
  // a puffy rim one pixel wider than the glyph
  const cell=new G;for(let y=-1;y<=hh;y++)for(let x=-1;x<=ww;x++){const a=on(x,y),e=on(x-1,y)||on(x+1,y)||on(x,y-1)||on(x,y+1);if(!a&&!e)continue;if(!a){cell.set(x0+x,y0+y,(on(x+1,y)||on(x,y+1))&&!on(x-1,y)&&!on(x,y-1)?r[3]:r[0]);continue}
    const tl=!on(x-1,y)||!on(x,y-1),br=!on(x+1,y)||!on(x,y+1);let k=tl&&!br?3:br&&!tl?1:2;if(!tl&&!br&&!on(x-1,y-1))k=3;const b=x+y-band;if(b>=0&&b<2)k=4;else if(b===3&&k<3)k++;cell.set(x0+x,y0+y,r[k])}
  const flip=s.flip??1;if(flip>=1)g.blit(cell);else{const f=Math.max(.12,Math.abs(flip));for(let y=0;y<H;y++)for(let x=0;x<W;x++){const c=cell.get(CX+(x+.5-CX)/f,y);if(c)g.set(x,y,c)}}
  const last=m[hh-1],runs=[...last.matchAll(/#+/g)].map(q=>[q.index,q[0].length]),run=runs.find(([a,n])=>a<=ww/2&&a+n>ww/2)||runs[0],f1=flip>=1?1:Math.max(.12,Math.abs(flip));g.tie=Math.floor(CX+(x0+run[0]+(run[1]-1)/2+.5-CX)*f1);g.rect(g.tie,y0+hh,1,5,r[1]);g.outline();return g};

// ---------------------------------------------------------------- 9 TINY WORLDS: glass globes with the places you climb past
const worlds=(i,t,s)=>{const g=new G,cy=15,R=8.45;const sky=[['#bfeee0','#8fd8c4','#6cc0ac'],['#ffd9a0','#ff9f7c','#c96a8a'],['#241a52','#1a1440','#120e30']][i];
  g.ell(CX,cy,R,R,(nx,ny)=>sky[ny<-.35?0:ny<.1?1:2]);const o=new G,sway=Math.sin(t*1.3+i)*.6;
  if(i===0){o.rect(6,18,21,8,'#5cb544').rect(6,18,21,1,'#8ede62').rect(12,20,8,2,'#38b7d6').rect(13,20,3,1,'#9ff0f7').rect(11,13,2,6,'#7a4726').ell(12,11.5,3.6,3.4,ball(['#1d6a34','#2f8f3f','#4fb64a','#8ede62','#c6f58d'])).rect(19,15,4,4,'#f3dcae').rect(18,14,6,1,'#c8402f').rect(19,13,4,1,'#e0604a').rect(20,12,2,1,'#e0604a').rect(20,17,2,2,'#7a4726')}
  if(i===1){o.ell(21.5,11.5,2.6,2.6,'#fff3b8').poly([[17,25],[23,14.5],[30,25]],(x,y)=>x<23?'#b06a94':'#8d4f80');
    const top=[15,8];for(let y=8;y<26;y++){const w=Math.floor((y-7)*.62);for(let x=top[0]-w;x<=top[0]+w;x++){const e=x-top[0],snow=y<12+[1,0,2,0,1,0,2,1][(x+16)%8];o.set(x,y,snow?(e<=0?'#ffffff':'#cfd3f2'):e<=0?'#8f86c4':'#5c5394')}}
    o.rect(6,22,21,4,'#dfe3ff').rect(6,22,21,1,'#ffffff');for(const x of[9,21])o.set(x+1,18,'#2f7a5d').rect(x,19,3,1,'#2f7a5d').rect(x,20,3,1,'#3f9a70').rect(x-1,21,5,1,'#2f7a5d')}
  if(i===2){for(const[x,y]of[[10,11],[14,9],[21,12],[12,15],[23,16],[17,13]])o.set(x,y,hash(x*7+Math.floor(t*3),y)>.35?'#ffffff':'#7a6fc0');o.ell(16.5,28,12,9,(nx,ny)=>ny<-.86?'#fdf6ff':'#cfc6e8').rect(12,22,3,1,'#9f95c4').rect(19,21,2,1,'#9f95c4').ell(21.5,11,2.2,2.2,ball(['#1a5fae','#2f86dc','#4fb6f5','#8fe0a0','#e8fff0'])).rect(16,15,1,7,'#d9d9ee').rect(17,15,4,3,'#ff5f8f').rect(17,15+Math.floor(t*3)%3,4,1,'#ff9fbd')}
  for(let y=0;y<H;y++)for(let x=0;x<W;x++)if(o.get(x,y)&&g.get(x,y))g.set(x,y,o.get(x,y));
  const n=i===2?0:9;for(let k=0;k<n;k++){const a=hash(k,i)*6.28+(t*.4+s.q*5),q=(hash(k+20,i)+t*.16+s.q*.5)%1,x=CX+Math.cos(a)*(3+4*hash(k+5,i)),y=s.climb>.3?cy+Math.sin(a)*6:8+q*15;if(g.get(x,y))g.set(x,y,i?'#ffffff':k%2?'#ffe07a':'#ff9ec0')}
  if(i===2&&s.climb>.3){const q=(t*2)%1;for(let k=0;k<4;k++)if(g.get(10+q*14-k,9+q*4-k*.3))g.set(10+q*14-k,9+q*4-k*.3,k?'#8fc7ff':'#ffffff')}
  g.rect(12,23,9,1,'#f7c948').rect(11,24,11,2,'#8a4a22').rect(11,24,11,1,'#b8672f').rect(13,26,7,1,'#5a2c14');g.outline('#1d2440');
  g.rect(9,12,1,4,'#ffffff').rect(10,10,1,2,'#ffffff').set(11,9,'#ffffff').set(9,17,'#ffffff').set(23,19,'#ffffff').set(22,20,'#ffffff');return g};

// ---------------------------------------------------------------- 10 POCKET PLANETS: they really turn
const planets=(i,t,s)=>{const g=new G,sp=(t*.55+s.q*3.2)*(i===1?-1:1),R=[6.4,7.5,6.6][i],cy=15.5;
  const tex=[(lo,la)=>{const b=Math.sin(la*9+Math.sin(lo*2)*.35);return b>.55?['#8a4a1c','#b8702c','#e8a850','#ffd68a','#fff3c8']:b>-.2?['#94551f','#cf8a3a','#f7c56e','#ffe3a0','#fff8dc']:['#7a3d1c','#a55c2a','#d58f4a','#f5c077','#ffe9b8']},
   (lo,la)=>{const c=Math.sin(lo*3+la*5+1)+Math.sin(lo*5.1-la*3+2.2);if(c>1.25)return['#8fb0d8','#c4dcf5','#ffffff','#ffffff','#ffffff'];const n=Math.sin(lo*2+.6)+Math.sin(lo*3.3+la*4)*.8+Math.sin(la*3.7-lo)*.6;return Math.abs(la)>1.12?['#a9c4e6','#d9ecff','#ffffff','#ffffff','#ffffff']:n>.35?['#1a6a3c','#2f9a48','#5cc957','#a4ee7c','#e4ffc0']:['#153a94','#2360cf','#3f90f5','#7cc4ff','#d6f1ff']},
   (lo,la)=>{const n=Math.abs(Math.sin(lo*2.6+Math.sin(la*4)*1.1))*.8+Math.abs(Math.sin(la*4.2+Math.sin(lo*3)*1.2))*.7;return n<.56?['#ff5a1f','#ff8a2a','#ffc23f','#ffe98a','#ffffff']:n<.74?['#8a1a10','#c2321a','#e8542a','#ff8a4a','#ffc79a']:['#1f0f1c','#3a1a2c','#5a2a3c','#7d4152','#a8697a']}][i];
  const ring=front=>{for(let k=0;k<150;k++){const a=k/150*Math.PI*2;if((Math.sin(a)>0)!==front)continue;for(const[q,c]of[[12.2,'#c98a4a'],[11,'#ffe3a0'],[10,'#e8a850'],[8.6,'#a8683a']]){const x=Math.cos(a)*q,y=Math.sin(a)*q*.26,r=-.34;g.set(CX+x*Math.cos(r)-y*Math.sin(r),cy+x*Math.sin(r)+y*Math.cos(r),(k+Math.floor(sp*20))%31<3&&q>10.5?'#ffffff':c)}}};
  const ma=(t*1.6+s.q*5),moon=()=>{const x=CX+Math.cos(ma)*11,y=cy-1+Math.sin(ma)*3.4;g.ell(x,y,1.9,1.9,ball(['#6b6f8f','#9498b8','#cfd3ea','#f2f4ff','#ffffff']))};
  if(i===0)ring(false);if(i===2&&Math.sin(ma)<0)moon();if(g.d.some(Boolean))g.outline();
  const o=new G;o.ell(CX,cy,R,R,(nx,ny)=>{const c=Math.sqrt(Math.max(.02,1-ny*ny)),lo=Math.asin(clamp(nx/c,-1,1))+sp,la=Math.asin(ny);return tex(lo,la)[lit(nx,ny)]});o.rect(16,cy+R-.5,1,2,'#8a8fb0').rect(15,cy+R+1.4,3,2,'#c4cbe0').rect(15,cy+R+2.4,3,1,'#7f88a6').outline();g.blit(o);
  if(i===0){const f=new G,b=g.d.slice();g.d.fill(null);ring(true);g.outline();f.d=g.d;g.d=b;g.blit(f)}
  if(i===2&&Math.sin(ma)>=0){const b=g.d.slice();g.d.fill(null);moon();g.outline();const m=g.d;g.d=b;m.forEach((c,k)=>{if(c)g.d[k]=c})}
  return g};

// ---------------------------------------------------------------- 11 PAPER CRANES: they flap their way up
const CRN=[['#8f1828','#c42a38','#ef4a4e','#ff8a7c','#ffd9c8'],['#5f79b8','#93aee0','#cfe0ff','#f2f7ff','#ffffff'],['#a8640c','#d9921c','#ffc53d','#ffe07a','#fff7cc']];
const cranes=(i,t,s)=>{const g=new G,r=CRN[i],f=Math.sin((t*2.6+s.q*9)+i*1.4),up=3+f*5.5,by=17,P=(p,c)=>g.poly(p,c);
  P([[18,by],[28,by-9],[21.5,by+3]],r[1]);P([[20,by+1],[28,by-9],[21.5,by+3]],r[0]);          // tail and its fold
  P([[14,by-.5],[21.5,by-.5],[21.5,by-5.2-up*.95]],(x,y)=>x>19?r[0]:r[1]);                     // far wing
  P([[15.5,by+1],[5.6,by-9.2],[11,by+3]],r[2]);P([[13,by+1],[5.6,by-9.2],[11,by+3]],r[3]);     // neck and its fold
  P([[8.4,by-7.2],[5.6,by-10],[2.2,by-6]],r[4]);                                               // head
  P([[10.4,by+1.4],[16.5,by-2.6],[22.6,by+1.4],[16.5,by+7]],(x,y)=>x<16?r[2]:r[1]);            // body
  const ty=by-4-up*1.2;P([[11,by+1.6],[21.4,by+1.6],[10.6,ty]],(x,y)=>y+.5>by+.6?r[0]:x-10.6<(y-ty)*.42?r[4]:r[3]); // near wing
  g.outline(mix(r[0],INK,.6));g.set(6,by-8,INK);g.rect(16,by+7,1,2,r[1]);return g};

// ---------------------------------------------------------------- 12 HOLES IN THE SKY: windows to space; the same sky runs behind all three
const WHALE=[['bb.bb.........','.bbb....bbbbb..'.slice(0,14),'..bb..bbbbbbbb','..bbbbbbbbbbbb','...bbbbbbbbebb','....bbbbbbbbbb','.....wwbwwwww.','......bb......'],['.......bbbbb..','bbbb..bbbbbbbb','..bbbbbbbbbbbb','...bbbbbbbbebb','....bbbbbbbbbb','.....wwbwwwww.','.......bb.....','..............']];
const space=(X,Y,t,c,q0)=>{ // one sky, in screen pixels
  const wx=((t*6)%86)-43,wy=Math.round(-7.5*Math.max(0,1-((wx+7)/19)**2)+Math.sin(t*1.3)*.8),ix=Math.floor(X-wx),iy=Math.floor(Y-wy+4),wh=WHALE[Math.floor(t*2)%2],q=wh[iy]?.[ix];
  const dy=Math.floor(Y-t*2-q0*70),st=hash(X*3+11,(c>.25?Math.floor(dy/6):dy)*7);
  if(q==='b')return(wh[iy-1]?.[ix]||'.')==='.'?'#d8fbff':iy>4?'#39b7ee':'#6fdcff';if(q==='w')return'#ffffff';if(q==='e')return'#0e1440';
  if(st>.972)return st>.99?'#ffffff':'#ffd9f5';
  const n=Math.sin(X*.13+Y*.09+t*.25)+Math.sin(X*.07-Y*.17+1.7-t*.18)+.6*Math.sin((X+Y)*.21+t*.3)+(hash(X,Y)-.5)*.28;
  return n>1.45?'#ff7ad0':n>.95?'#c04bd8':n>.4?'#7a35c4':n>-.3?'#43249a':n>-1.05?'#261a6b':'#140f42'};
const holes=(i,t,s)=>{const g=new G,m=(t*.42)%1;knot(g,['#5a3fc0','#8f6cf2','#c8a8ff','#f2e6ff','#ffffff']);
  g.ell(CX,CY,7.5,8.6,(nx,ny,x,y)=>{const X=x-16+Math.round(s.wx/2),Y=y-16+Math.round((s.wy+69)/2);let c=space(X,Y,t,s.climb,-s.q);
    if(s.climb<.25){const mx=-50+m*4*110,d=X-mx,ln=Y-(-6+(mx+50)*.09);if(m<.25&&d<=0&&d>-9&&Math.abs(ln+d*-.09)<.7)c=d>-2?'#ffffff':'#9fd8ff'}return c},.18);
  const k=new G;k.ell(CX,CY,7.5,8.6,'#x',.18);const rim=['#7fe8ff','#c8a8ff','#ff9ae0'];
  for(let y=0;y<H;y++)for(let x=0;x<W;x++)if(k.get(x,y)&&!(k.get(x-1,y)&&k.get(x+1,y)&&k.get(x,y-1)&&k.get(x,y+1)))g.set(x,y,rim[(Math.floor((x+y)/7+t*2.2)+i)%3]);
  g.outline('#120d33');return g};

const SETS=[
 {id:'crew',name:'THE CREW',tag:'Three friends with moods. They cheer, grumble and nap with you.',draw:crew,line:'#ebdbbd'},
 {id:'puffers',name:'PUFFERS',tag:'Pufferfish. The faster you climb, the bigger they puff.',draw:puffers,line:'#cfeee6'},
 {id:'twisties',name:'TWISTIES',tag:'Twisted balloon toys. The dog runs, the flower spins.',draw:twisties,line:'#f2f2ff',ties:[22,54,54].map((v,i)=>[14,22,22][i])},
 {id:'cranes',name:'PAPER CRANES',tag:'Folded paper birds that really flap you up.',draw:cranes,line:'#f3e2bd'},
 {id:'boo',name:'BOO CREW',tag:'Ghosts. Shy when you wait, loud when you fly.',draw:boo,line:'#cfd8ff'},
 {id:'bombs',name:'SHORT FUSE',tag:'The fuse burns down with your answer clock.',draw:bombs,line:'#d9b98a'},
 {id:'fish',name:'FISH BUBBLES',tag:'Real water inside. It sloshes, and somebody lives there.',draw:fish,line:'#d6f7ff'},
 {id:'lanterns',name:'SKY LANTERNS',tag:'Paper lanterns with a living flame.',draw:lanterns,line:'#f7c948'},
 {id:'letters',name:'LOUD LETTERS',tag:'SKY. WOW when you are right, OOF when you are not.',draw:letters,line:'#fff3dc'},
 {id:'worlds',name:'TINY WORLDS',tag:'Fernhollow, the mountains and the moon, under glass.',draw:worlds,line:'#f7c948'},
 {id:'planets',name:'POCKET PLANETS',tag:'They really turn, and spin up when you climb.',draw:planets,line:'#c4cbe0'},
 {id:'holes',name:'HOLES IN THE SKY',tag:'Windows into space. One whale swims behind all three.',draw:holes,line:'#c8a8ff',still:true},
];
if(typeof module!=='undefined')module.exports={SETS,G,now,W,H,hash,mix,ease,clamp};

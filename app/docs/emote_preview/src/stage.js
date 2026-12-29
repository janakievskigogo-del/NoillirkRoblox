// ---- pets: where the eyes, the nose and the top of the head are on the recording's third frame ----
const META={
  Capybara:{name:'Capybara',eyes:[[5,9.5],[18.5,10]],nose:[20,17],top:[8,-1],w:27,half:26,up:-13,low:34,air:1},
  SkyFrog:{name:'Pond Frog',eyes:[[-9.4,-3.3],[11.7,-2]],nose:[0,5],top:[1,-8],w:34,half:20,up:-10,low:24,air:1},
  Axolotl:{name:'Axolotl',eyes:[[-9.3,3],[8.7,4.7]],nose:[-1,8.6],top:[1,-9],w:42,half:42,up:-17,low:42,air:1},
  Squirrel:{name:'Squirrel',eyes:[[-1,-7],[5,-6.4]],nose:[8,-2.5],top:[2,-12],w:19,half:26,up:-24,low:18,air:1},
  Krill:{name:'Krill',eyes:[[-10.6,-3]],nose:[-24,-3],top:[-5,-10],w:28,half:28,up:-38,low:46,air:1},
  CloudShiba:{name:'Shiba',eyes:[[-6.3,4],[11.7,5.1]],nose:[-2,11.5],top:[2,-2],w:33,half:26,up:-12,low:29},
  Owl:{name:'Owl',eyes:[[-10.5,-13.7],[13,-12]],nose:[.7,-5],top:[2,-35],w:46,half:56,up:-38,low:42},
  GoldenEagle:{name:'Eagle',eyes:[[16.7,-16]],nose:[29,-13],top:[14,-27],w:33,half:60,up:-48,low:42},
};
const IDLE=240,mul=(m,n)=>[m[0]*n[0]+m[2]*n[1],m[1]*n[0]+m[3]*n[1],m[0]*n[2]+m[2]*n[3],m[1]*n[2]+m[3]*n[3],m[0]*n[4]+m[2]*n[5]+m[4],m[1]*n[4]+m[3]*n[5]+m[5]],ap=(m,p)=>[m[0]*p[0]+m[2]*p[1]+m[4],m[1]*p[0]+m[3]*p[1]+m[5]],inv=m=>{const d=m[0]*m[3]-m[1]*m[2];return[m[3]/d,-m[1]/d,-m[2]/d,m[0]/d,(m[2]*m[5]-m[3]*m[4])/d,(m[1]*m[4]-m[0]*m[5])/d]};
// the place of one part of the recorded pet on frame f
function partAt(d,i,f){const chain=[];for(let k=i;k>=0;){const r=rowAt(d.nodes[k],f);if(!r)return null;chain.unshift(r);k=r[0]-1}let m=[1,0,0,1,0,0],pw=0,ph=0;for(const r of chain){const w=pw*r[9]+r[7],h=ph*r[10]+r[8],s=r[14],cx=pw*r[5]+r[3]-r[11]*w*s+w*s/2,cy=ph*r[6]+r[4]-r[12]*h*s+h*s/2,a=(r[13]||0)*Math.PI/180,C=Math.cos(a)*s,S=Math.sin(a)*s;m=mul(mul(m,[C,S,-S,C,cx,cy]),[1,0,0,1,-w/2,-h/2]);pw=w;ph=h}return{m,w:pw,h:ph,row:chain[chain.length-1]}}
for(const id of Object.keys(META)){const d=PETS[id],e=META[id].eyes[0];let best=-1,area=1e9;d.nodes.forEach((n,i)=>{const q=partAt(d,i,2);if(!q||!q.row[2]||q.row[16]<.5||q.w<1||q.h<1)return;const p=ap(inv(q.m),[e[0]+.6,e[1]]);if(p[0]>=0&&p[1]>=0&&p[0]<=q.w&&p[1]<=q.h&&q.w*q.h<area){area=q.w*q.h;best=i}});const row=best>=0&&rowAt(d.nodes[best],2);META[id].part=row&&row[0]?row[0]-1:best;META[id].inv=META[id].part>=0?inv(partAt(d,META[id].part,2).m):null}
const paintFrame=(c,id,f,k)=>paintPet(c,PETS[id],f,k);

// ---- easing ----
const seg=(t,a,b)=>clamp((t-a)/(b-a)),pop=u=>{if(u<=0)return 0;if(u>=1)return 1;u-=1;return u*u*(2.9*u+1.9)+1},outq=u=>1-(1-u)*(1-u),inq=u=>u*u;
const show=(t,a,b,d=.24)=>pop(seg(t,a,a+d))*(1-inq(seg(t,b,b+.16)));
const step=(t,n=12)=>Math.floor(t*n);
const beat=(t,at,d=.2)=>{const u=(t-at)/d;return u<0||u>1?0:Math.sin(u*Math.PI)};

// ---- a pet on the stage ----
class Pet{
  constructor(id,x,y){this.id=id;this.x=x;this.y=y;this.set(id)}
  set(id){this.id=id;this.m=META[id]}
  frame(t,pose){const pt=(t+this.x*.01+8)%16,f=Math.min(IDLE-1,Math.floor((pt<8?pt:16-pt)*30));this.f=f;this.p={x:0,y:0,rot:0,sx:1,sy:1,...pose};const m=this.m,q=m.part>=0?partAt(PETS[this.id],m.part,f):null,k=q?mul(q.m,m.inv):[1,0,0,1,0,0];
    this.eyes=m.eyes.map(e=>ap(k,e));this.nose=ap(k,m.nose);this.top=ap(k,m.top);const[a,b]=this.eyes;this.mid=b?[(a[0]+b[0])/2,(a[1]+b[1])/2]:a;this.gap=b?Math.max(3,Math.round(Math.hypot(b[0]-a[0],b[1]-a[1])/2)):0;this.tilt=b?Math.atan2(b[1]-a[1],b[0]-a[0]):Math.atan2(k[1],k[0]);if(this.gap)this.gap=Math.round(Math.hypot(m.eyes[1][0]-m.eyes[0][0],m.eyes[1][1]-m.eyes[0][1])/2)}
  // draw inside the pet's own space, so that hats and glasses stay on
  on(c,fn){const p=this.p;c.save();c.translate(this.x+p.x,this.y+p.y);c.rotate(p.rot);c.scale(p.sx,p.sy);fn(this);c.restore()}
  world(q){const p=this.p,x=q[0]*p.sx,y=q[1]*p.sy;return[this.x+p.x+x*Math.cos(p.rot)-y*Math.sin(p.rot),this.y+p.y+x*Math.sin(p.rot)+y*Math.cos(p.rot)]}
  draw(c,t,k){if(this.p.hide)return;if(this.m.air&&!this.p.noair)this.balloons(c,t);this.on(c,()=>paintFrame(c,this.id,this.f,k))}
  balloons(c,t){const p=this.p,tie=p.tie||[0,0];for(const i of[0,2,1]){const s=i-1,x=this.x+p.x+s*38+Math.sin(t*1.4+i)*4,y=this.y+p.y+(p.lift||0)-69-(i===1?15:0)-Math.sin(t*1.9+i)*5,rot=Math.sin(t*1.8+i)*.07,tx=this.x+p.x+tie[0]+s*(p.tieGap||0),ty=this.y+p.y+tie[1];c.strokeStyle='#ebdbbd';c.lineWidth=1.2;c.beginPath();c.moveTo(tx,ty);c.quadraticCurveTo((x+tx)/2,(y+ty)/2+3,x,y+20);c.stroke();P(c,spr('bal'+i,W,H,g=>{const r=[CREWA,CREWB,CREWC][i];body(g,r);g.outline();shine(g)}),x,y,{rot,ay:.434})}}
}
const CREWA=['#2a5fb0','#3f86dc','#5fb0f5','#9ad6ff','#d8f3ff'],CREWB=['#b8650f','#e39320','#ffc53d','#ffe07a','#fff5c2'],CREWC=['#a53a72','#dc5b93','#ff8fb8','#ffbdd5','#ffe6ef'];
const wear=(c,a,s,dy=0,o={})=>a.on(c,()=>P(c,s,a.mid[0],a.mid[1]+dy,{rot:a.tilt,...o}));
const burst=(c,x,y,u,cols,n=8,r=26,z=1)=>{if(u<=0||u>=1)return;for(let k=0;k<n;k++){const a=k/n*6.283+.3,d=outq(u)*r;px(c,x+Math.cos(a)*d,y+Math.sin(a)*d,cols[k%cols.length],u<.5?z+1:z)}};
const lines=(c,x,y,u,n=6,r0=14,r1=26,a0=0)=>{if(u<=0||u>=1)return;c.fillStyle='#ffffff';for(let k=0;k<n;k++){const a=a0+k/n*6.283;for(let d=0;d<4-u*2;d++){const r=r0+(r1-r0)*outq(u)+d*2;px(c,x+Math.cos(a)*r,y+Math.sin(a)*r,'#ffffff')}}};

// ---- the emotes. a: you, b: your rival, t: seconds since the button ----
const EMOTES=[
{id:'popcorn',name:'POPCORN',price:5000,use:'You already answered. They are still typing.',dur:4.4,
  sfx:[[.05,'pop'],[.5,'click'],[1,'crunch'],[1.7,'crunch'],[2.4,'crunch'],[3.1,'crunch']],
  pose:t=>({a:{sy:1-.07*[1.1,1.35,1.8,2.05,2.5,2.75,3.2,3.45].reduce((s,x)=>s+beat(t,x,.2),0),y:-3*beat(t,.1,.3)}}),
  front(c,t,a){const g=show(t,.35,4,.01);if(g>0)wear(c,a,glasses('3d',a.gap),-60*(1-outq(seg(t,.35,.55)))-70*inq(seg(t,4,4.3)));
    const s=show(t,0,4),n=a.world([a.nose[0],a.nose[1]+3]),side=a.m.nose[0]<-12?-1:1,bx=a.x+side*Math.max(30,Math.abs(a.m.nose[0])+22),by=a.y+Math.max(a.m.low-6,24);
    for(let k=0;k<4;k++)for(const j of[0,1]){const u=seg(t,.75+k*.7+j*.12,1.12+k*.7+j*.12);if(u>0&&u<1){const sx=bx+(j?8:-6),x=sx+(n[0]-sx)*u,y=by-22+(n[1]-by+22)*u-26*Math.sin(u*Math.PI);P(c,kernel(),x,y,{rot:u*5})}}
    P(c,bucket(step(t,6)%2),bx,by+14,{s,ay:.8,rot:.05*Math.sin(t*4)})}},
{id:'clap',name:'SLOW CLAP',price:8000,use:'They got 4 points. Wonderful.',dur:4.3,
  sfx:[[.6,'clap'],[1.45,'clap'],[2.3,'clap'],[3.15,'clap']],
  pose:t=>({a:{rot:.05*Math.sin(t*3.7),y:-10*seg(t,.02,.3)*(1-seg(t,3.9,4.2))+2*[.6,1.45,2.3,3.15].reduce((s,x)=>s+beat(t,x,.3),0)}}),
  front(c,t,a){const s=show(t,.05,3.9),hits=[.6,1.45,2.3,3.15];let open=1;for(const h of hits)open=Math.min(open,t<h?1-inq(seg(t,h-.16,h)):outq(seg(t,h+.12,h+.5)));const x=a.x,y=a.y+Math.max(30,a.m.low+4),d=15+open*22;
    P(c,glove(),x-d,y,{s,rot:.22+.2*open,flip:true,ay:.62});P(c,glove(),x+d,y,{s,rot:-.22-.2*open,ay:.62});for(const h of hits)lines(c,x,y-20,(t-h)/.28,8,16,34,.4)}},
{id:'violin',name:'TINY VIOLIN',price:12000,use:'They are complaining again.',dur:4.8,
  sfx:[[.4,'vio'],[1.2,'vio2'],[2,'vio3'],[2.8,'vio4']],
  pose:t=>{const u=seg(t,.3,.6)*(1-seg(t,4,4.3));return{a:{rot:.13*Math.sin(t*3.9)*u,x:3*Math.sin(t*3.9)*u,y:5*seg(t,3.7,3.9)*(1-seg(t,4.2,4.5)),sy:1-.1*beat(t,3.65,.6)}}},
  back(c,t,a){const s=seg(t,.1,.25)*(1-seg(t,4.3,4.45));if(s>0){const y0=a.y-104,y1=a.y+a.m.low+6;for(let k=0;k<2;k++){c.fillStyle=k?`rgba(255,246,205,${.17*s})`:`rgba(255,240,180,${.15*s})`;for(let y=y0;y<y1;y+=4){const w=Math.round((14+(y-y0)*.36-(k?8:0))/2)*2;c.fillRect(a.x-w,y,w*2,Math.min(4,y1-y))}}}},
  front(c,t,a){const s=show(t,.2,4.2),n=a.world([a.nose[0],a.nose[1]+13]),x=clamp(n[0],a.x-12,a.x+14),y=Math.max(n[1],a.y+a.p.y+a.m.low-14),q=Math.sin(t*3.9);
    P(c,violin(),x,y,{s,rot:-1.05+.06*q,ay:.6});P(c,bow(),x+3+Math.cos(1.0)*q*9,y+2-Math.sin(1.0)*q*9,{s,rot:-1.0});
    for(let k=0;k<6;k++){const u=(t-.55-k*.52)/1.5;if(u>0&&u<1)P(c,note(k%2),a.x+Math.min(44,a.m.half*.7+16)+(k%3-1)*9+u*14+Math.sin(u*8+k)*4,y-12-u*52,{s:Math.min(1,u*8,(1-u)*8),rot:.2*Math.sin(u*9)})}
    const r=seg(t,3.35,3.85);if(r>0&&t<4.55)P(c,rose(),a.x+46-30*r,a.y+a.m.low-6-46*Math.sin(r*Math.PI)*1-(r<1?0:0),{rot:-1.9+r*3.4,s:1-seg(t,4.4,4.55)})}},
{id:'card',name:'SCORE CARD',price:15000,use:'Judge their answer. It is almost never a 10.',dur:3.9,
  sfx:[[.05,'pop'],...[...Array(10)].map((_,i)=>[.35+i*.1+i*i*.006,'tick']),[1.98,'thud']],
  pose:(t,e)=>({a:{y:-4*beat(t,.02,.3)+(t>1.95?3*beat(t,1.95,.25):0),rot:t>2.1&&t<3.5?.09*Math.sin((t-2.1)*9)*(e.score>9?1:.8):0,sx:1+.05*beat(t,1.95,.25)}}),
  front(c,t,a,e){const s=show(t,.02,3.5),sp=t<1.95?Math.floor(10*outq(seg(t,.3,1.95))*2.6):0,n=t<1.95?[3,8,5,9,2,7,4,6][sp%8]:e.score,x=a.x+Math.min(46,a.m.half+15),y=a.y+a.m.low*.4,hit=beat(t,1.95,.3);
    P(c,card(n,t>=1.95&&e.score===10),x,y+16,{s:s*(1+.22*hit),rot:.09+.05*Math.sin(t*5),ay:.85});if(e.score===10)burst(c,x,y-30,(t-1.97)/.7,['#ffe28a','#ffffff','#ffc93f'],12,52,1);else lines(c,x+2,y-30,(t-1.97)/.25,8,30,44)}},
{id:'stuck',name:'STUCK AT 99%',price:20000,use:'Hurry up. We are growing cobwebs here.',dur:5.2,
  sfx:[[.1,'rise'],[.95,'thud'],[1.6,'tick'],[2,'tick'],[2.4,'tick'],[3.35,'zip'],[3.95,'yelp']],
  pose:t=>{const j=t>3.9&&t<4.5?1-seg(t,3.95,4.5):0;return{a:{lift:-18*seg(t,.03,.25)*(1-seg(t,4.75,5)),y:(t>1.2&&t<3.3?2*Math.abs(Math.sin(t*7.8)):0)-20*Math.sin(j*Math.PI)*(j>0?1:0),rot:j?.12*Math.sin(t*60)*j:0,sy:1+.12*beat(t,3.92,.16)}}},
  front(c,t,a){const s=show(t,.03,4.75),n=t<.95?Math.floor(98*outq(seg(t,.12,.95))):99,web=t<1.5?0:Math.min(4,1+Math.floor((t-1.5)/.42)),x=a.x+a.m.top[0]*.5,y=a.y+Math.min(a.m.up,-14)-28,sh=t>4&&t<4.4?Math.round(Math.sin(t*70)*2):0;
    P(c,bar(n,web),x+sh,y,{s:s*(1+.06*beat(t,.95,.2))});if(t>3.35&&t<4.75){const d=a.world([a.nose[0]+4,a.nose[1]-8]),sx=x-34,q=outq(seg(t,3.35,3.8))*(1-inq(seg(t,4.05,4.25)));if(q>0){const ey=y+14+(d[1]-y-14)*q;c.fillStyle='#e8eef8';for(let yy=y+18;yy<ey-10;yy+=2)c.fillRect(Math.round((sx+(d[0]-sx)*q)/2)*2-1,yy,2,2);P(c,spider(step(t,10)%2),sx+(d[0]-sx)*q,ey,{})}}}},
{id:'tomato',name:'TOMATO',price:30000,hit:true,use:'Their answer was that bad.',dur:4.2,
  sfx:[[.3,'boing'],[.62,'whoosh'],[1.06,'splat'],[2.6,'slip']],
  pose:(t,e)=>{const h=beat(t,1.06,.35),u=seg(t,1.06,1.5);return{a:{rot:-.28*e.d*pop(seg(t,.25,.5))*(1-seg(t,.58,.66))+.32*e.d*beat(t,.6,.4),x:-7*e.d*seg(t,.25,.5)*(1-seg(t,.58,.66))+9*e.d*beat(t,.6,.4),y:t>1.3&&t<2.6?-5*Math.abs(Math.sin((t-1.3)*9)):0},b:{x:14*e.d*h,rot:.42*e.d*h+(t>1.5&&t<2.7?.05*Math.sin(t*14):0),sx:1-.12*h,sy:1+.08*h}}},
  over(c,t,a,b,e){const p0=[a.x+a.m.half*.5*e.d,a.y-a.m.low*.2-20],q=b.world(b.mid),u=seg(t,.64,1.06);if(t<.64){const w=seg(t,.25,.5);P(c,tomato(),p0[0]-w*26*e.d,p0[1]-w*10,{s:show(t,.02,9),rot:-w*.8*e.d})}
    else if(u<1){const sx=p0[0]-26*e.d,sy=p0[1]-10;P(c,tomato(),sx+(q[0]-sx)*u,sy+(q[1]-sy)*u-44*Math.sin(u*Math.PI),{rot:u*9*e.d})}
    if(t>=1.06&&t<4.1){const sl=inq(seg(t,2.6,3.7)),z=.6+.4*pop(seg(t,1.06,1.2));if(sl<1)b.on(c,()=>P(c,splat(b.gap,Math.round(4*seg(t,1.3,2.4))/4,t<2.6?1:0),b.mid[0],b.mid[1]+sl*70,{rot:b.tilt,s:z*(1-seg(t,3.35,3.7)),sy:1+sl*.4,ay:.4}))}
    const k=(t-1.06)/.5;if(k>0&&k<1)for(let i=0;i<11;i++){const an=i/11*6.283,d=outq(k)*(26+16*hash(i,2));px(c,q[0]+Math.cos(an)*d,q[1]+Math.sin(an)*d*.8+22*k*k,i%3?RED[2]:'#ffe6a0',k<.5?2:1)}}},
{id:'bath',name:'CRYBABY BATH',price:35000,use:'You lost. Or they did, and you are helping.',dur:5.6,
  sfx:[[.1,'clunk'],[.7,'cry'],[1.5,'cry'],[2.3,'cry'],[3.35,'squeak'],[4.3,'squeak']],
  pose:t=>{const l=seg(t,2.2,3.2),q=seg(t,.6,.8)*(1-seg(t,3.3,3.5));return{a:{y:-4*beat(t,.1,.3)+q*1.5*Math.sin(t*38)-5*l*(1-seg(t,5,5.3))+l*2.5*Math.sin(t*3.4),rot:q*.05*Math.sin(t*19)+l*.05*Math.sin(t*2.6),sy:1-.05*q}}},
  back(c,t,a){const s=show(t,.03,5.15);P(c,tubBack(),a.x,a.y+a.m.low-21,{s,sx:tubW(a)})},
  front(c,t,a){const s=show(t,.03,5.15),y=a.y+a.m.low+4,wx=tubW(a),lvl=t<2.1?0:Math.min(3,1+Math.floor((t-2.1)/.4));
    if(t>.7&&t<3.6){const pw=Math.min(1,(t-.7)*3)*(1-seg(t,3.2,3.6));a.eyes.forEach((e,i)=>{const w=a.world(e),d=a.eyes.length>1?(i?1:-1):-1;for(let k=0;k<13;k++){const u=((k+t*13)%13)/13,X=w[0]+d*(4+u*Math.max(8,Math.min(30,50*wx-8-Math.abs(e[0])))*pw),Y=w[1]-14*Math.sin(Math.min(1,u*1.5)*Math.PI)*pw+u*(y-16-w[1]);if(Y<y-15){px(c,X,Y,'#2f8fd0',3);}}for(let k=0;k<13;k++){const u=((k+t*13)%13)/13,X=w[0]+d*(4+u*Math.max(8,Math.min(30,50*wx-8-Math.abs(e[0])))*pw),Y=w[1]-14*Math.sin(Math.min(1,u*1.5)*Math.PI)*pw+u*(y-16-w[1]);if(Y<y-15)px(c,X,Y,k%3?'#8fdcff':'#ffffff',2)}})}
    const dq=seg(t,3.2,3.5);if(dq>0&&t<5.2)P(c,duck(),a.x+(a.m.nose[0]>=0?-34:34)*wx,y-19+26*(1-pop(dq))+2*Math.sin(t*3.4+1)+(t>5.05?40*(t-5.05):0),{rot:.1*Math.sin(t*3.4),sy:1-.25*(beat(t,3.35,.2)+beat(t,4.3,.2)),flip:a.m.nose[0]<0,ay:.8});
    P(c,tubFront(step(t,7)%4,lvl),a.x,y+2,{s,sx:wx,ay:.47})}},
{id:'brain',name:'BIG BRAIN',price:45000,use:'You guessed. Pretend you knew.',dur:5,
  sfx:[[.3,'pump'],[.9,'pump'],[1.5,'pump'],[2.35,'ding'],[3.5,'raspberry']],
  pose:t=>{const g=seg(t,1.5,2),d=seg(t,3.45,3.5);return{a:{sy:1-.12*(beat(t,.3,.25)+beat(t,.9,.25)+beat(t,1.5,.25)),lift:-26*seg(t,.9,1.6)*(1-seg(t,3.5,3.9)),y:3*g*(1-d),rot:(1-d)*g*.16*Math.sin(t*4.2)}}},
  front(c,t,a){const n=t<.3?0:t<.9?7:t<1.5?10:14,z=1+.3*(beat(t,.3,.25)+beat(t,.9,.25)+beat(t,1.5,.25)),off=seg(t,3.5,4.6);
    if(n&&off<=0)a.on(c,()=>P(c,brain(n),a.top[0],a.top[1]+5,{s:z,rot:a.tilt,ay:.93}));
    if(off>0&&off<1){const w=a.world(a.top),q=off*9;P(c,brain(14),w[0]+Math.sin(q)*34*(.5+off),w[1]-20-off*70+Math.cos(q*1.3)*18,{s:1-off*.85,rot:q*1.4});for(let k=1;k<5;k++){const o=off-k*.035,r=o*9;if(o>0)px(c,w[0]+Math.sin(r)*34*(.5+o),w[1]-20-o*70+Math.cos(r*1.3)*18,'#ffffff',4-k>1?2:1)}}
    if(t>.3&&t<3.5)wear(c,a,glasses('nerd',a.gap),0,{s:show(t,.3,3.3)});
    if(t>1.6&&t<3.6)for(let k=0;k<4;k++){const u=seg(t,1.6+k*.16,1.9+k*.16)*(1-seg(t,3.3,3.45)),an=[-3.05,-.1,-2.55,-.6][k]+Math.sin(t*1.3)*.1,w=a.world(a.top);P(c,sign(k),w[0]+Math.cos(an)*50,w[1]-14+Math.sin(an)*46,{s:pop(u),rot:.2*Math.sin(t*3+k)})}
    if(t>2.1&&t<3.5){const w=a.world([a.top[0],a.top[1]-41]);P(c,bulb(t>2.35),w[0],w[1],{s:show(t,2.1,3.35),ay:.95});lines(c,w[0],w[1]-20,(t-2.35)/.35,8,16,28,.4)}}},
{id:'lift',name:'GOING UP',price:55000,use:'You just climbed past them. Bye.',dur:6.4,
  sfx:[[.05,'clunk'],[.9,'slide'],[1.5,'ding'],[1.75,'hum'],[4.05,'ding'],[4.2,'slide']],
  pose:(t,e)=>{const up=inq(seg(t,1.6,2.45)),dn=outq(seg(t,3.05,3.95)),y=t<2.7?-330*up:-330*(1-dn),q=Math.min(1,34/e.a.m.half,60/(e.a.m.low-e.a.m.up)),s=1-(1-q)*seg(t,.02,.2)*(1-seg(t,5.95,6.2));return{a:{y:y+(t>4.7&&t<5.7?-3*Math.abs(Math.sin((t-4.7)*7)):0),sx:s,sy:s,lift:-14*seg(t,.05,.3)*(1-seg(t,5.95,6.2)),tie:t>.15&&t<6?[0,-44]:[0,0],tieGap:0,cab:y}}},
  back(c,t,a){const s=show(t,.03,5.95);P(c,cabBack(),a.x,a.y+a.p.cab+4,{s})},
  front(c,t,a){const s=show(t,.03,5.95),q=t<3?seg(t,.85,1.35):1-seg(t,4.15,4.65),y=a.y+a.p.cab+4,o={s};
    if(t>3&&t<6.2){const z=1-seg(t,6,6.2);wear(c,a,glasses('shades',a.gap),0,{s:z});if(t<5.95)P(c,drink(),a.x+(a.m.nose[0]<0?-22:23),y+24,{rot:.12*Math.sin(t*5)})}
    P(c,doors(Math.round(q*8)),a.x,y,o);const f=t<1.6?0:t<3?Math.min(7,Math.floor((t-1.6)*9)):7;P(c,cab(t<1.5?0:t<4?f|(step(t,6)%2):7),a.x,y,o)}},
{id:'stare',name:'THE STARE',price:70000,hit:true,use:'Say nothing. Make them nervous.',dur:5,
  sfx:[[.3,'creep'],[2.3,'blink'],[2.75,'blink'],[3.4,'yelp']],
  pose:(t,e)=>{const go=ease(seg(t,.35,1.7)),bk=ease(seg(t,3.8,4.7)),u=go*(1-bk),dist=Math.abs(e.b.x-e.a.x)-Math.min(44,e.a.m.half)-Math.min(40,e.b.m.half)+6,lean=seg(t,1.3,1.8)*(1-seg(t,4,4.4));return{a:{x:e.d*dist*u,rot:e.d*.1*u,sx:1+.12*u,sy:1+.12*u},b:{x:e.d*10*lean+(t>2&&t<3.9?Math.sin(t*50)*1:0),rot:e.d*.2*lean,sx:1-.06*lean}}},
  front(c,t,a,e){const s=show(t,.15,4.5),bl=(t>2.3&&t<2.42)||(t>2.75&&t<2.87),k=bl?'blink':t<.45?'m':t<3.8?(e.d>0?'r':'l'):(e.d>0?'r':'l');const h=Math.max(13,a.gap),C=Math.cos(a.tilt),S=Math.sin(a.tilt);for(const d of a.gap?[-1,1]:[0])a.on(c,()=>P(c,goog(k),a.mid[0]+d*h*C,a.mid[1]+d*h*S-2,{s:s*(a.gap?.92:1.1),rot:a.tilt}))},
  over(c,t,a,b,e){if(t>1.7&&t<4)for(let k=0;k<2;k++){const u=((t-1.7)/.9+k*.5)%1,w=b.world([b.top[0]+e.d*(b.m.w*.35+k*7),b.top[1]]);P(c,drop(),w[0]+u*8*e.d,w[1]-8+u*30,{s:Math.min(1,u*6,(1-u)*5)})}}},
{id:'clown',name:'CLOWNED',price:85000,hit:true,use:'Honk. They know what they did.',dur:5,
  sfx:[[.45,'honk'],[1.05,'boing'],[1.9,'honk'],[2.5,'honk'],[2.7,'honk']],
  pose:(t,e)=>{const h=[.45,1.9,2.5,2.7],q=h.reduce((s,x)=>s+beat(t,x,.2),0);return{a:{sy:1-.08*q,y:t>3&&t<4.2?-5*Math.abs(Math.sin((t-3)*10)):0,rot:-.06*e.d*q},b:{sy:1-.16*beat(t,1.05,.22)-.05*(beat(t,1.9,.2)+beat(t,2.5,.2)+beat(t,2.7,.2)),rot:t>3?.08*Math.sin((t-3)*7)*(1-seg(t,4,4.4)):0}}},
  front(c,t,a,e){const h=[.45,1.9,2.5,2.7],q=h.some(x=>t>x&&t<x+.14),s=show(t,.03,4.4),x=a.x+e.d*Math.min(44,a.m.half+12),y=a.y+4;P(c,horn(q?1:0),x,y,{s:s*(q?1.12:1),rot:-.2*e.d,flip:e.d<0});for(const k of h){const u=(t-k)/.3;if(u>0&&u<1)for(let j=-1;j<2;j++)for(let d=0;d<3;d++)px(c,x+e.d*(32+outq(u)*14+d*3),y-8+j*(9+u*8+d*2),'#ffffff')}},
  rival(c,t,b){const u=seg(t,.75,1.05),out=inq(seg(t,4.4,4.7));if(u>0&&out<1){b.on(c,()=>{const n0=Math.round(b.m.w/2)+6,wr=n0/2+3,cap=b.id==='Capybara'?-8:0,wh=Math.round(n0*.62)+22;P(c,wig(n0),b.top[0],b.top[1]+cap+Math.max(0,((wr-3.5)*.78-4)*2)-90*(1-inq(u))-70*out,{rot:b.tilt+out*2,ay:(wr*.72+6)/wh,sy:1-.2*beat(t,1.05,.22),s:1-out*.6});const n=t<1.35?0:1+.55*(beat(t,1.9,.25)+beat(t,2.5,.2)+beat(t,2.7,.2));P(c,nose(),b.nose[0],b.nose[1],{s:n*pop(seg(t,1.35,1.55))*(1-out)*clamp(b.m.w/34,.75,1.15)})})}}},
{id:'cool',name:'TOO COOL',price:100000,use:'You won. Do not look back.',dur:6,
  sfx:[[.35,'slide'],[.95,'click'],[1.7,'boom'],[4.9,'blink']],
  pose:(t,e)=>{const g=ease(seg(t,1.2,4.3))*(1-ease(seg(t,5.1,5.7))),w=t>1.2&&t<4.6?1:0;return{a:{sx:1+.3*g,sy:1+.3*g,y:6*g-w*2.5*Math.abs(Math.sin((t-1.2)*3.4)),rot:w*.05*Math.sin((t-1.2)*3.4),x:t>1.7&&t<2.1?Math.sin(t*70)*2:0},b:{x:e.d*7*beat(t,1.75,.8),rot:e.d*.2*beat(t,1.75,.8)}}},
  back(c,t,a){const u=t-1.7;if(u<=0||u>=3.6)return;P(c,bang(step(u,12)),a.x,a.y-12-Math.max(0,u-.6)*9,{s:2});
    if(u<1.1)for(let k=0;k<9;k++){const an=k/9*6.283+.5,d=30+outq(u/1.1)*74,z=Math.max(1,Math.round((1-u/1.1)*4));px(c,a.x+Math.cos(an)*d,a.y-12+Math.sin(an)*d*.72+u*u*18,k%2?'#4a4258':'#ffd23f',z)}},
  front(c,t,a){if(t<.3||t>5.65)return;const d=1-outq(seg(t,.3,.95));wear(c,a,glasses('shades',a.gap),-88*d-80*inq(seg(t,5.35,5.65)),{rot:a.tilt+d*.4});const q=a.world(a.mid),u=(t-1)/.35;if(u>0&&u<1){const n=Math.round(5*Math.sin(u*Math.PI));c.fillStyle='#ffffff';const x=Math.round((q[0]+a.gap+4)/2)*2,y=Math.round((q[1]-6)/2)*2;c.fillRect(x-n*2,y-1,n*4,2);c.fillRect(x-1,y-n*2,2,n*4)}}},
];
const tubW=a=>Math.max(.86,Math.min(1.12,(a.m.half+20)/52));
const say=(c,t,a,w,end,at=[-10,-30])=>{const s=show(t,.03,end),b=bubble(w);P(c,b,a.x+a.m.top[0]-6,a.y+Math.min(a.m.top[1],a.m.up)-8,{s,ax:.82,ay:1})};
const START=[
{id:'gg',name:'GG',price:0,use:'',dur:1.9,sfx:[[.1,'pop'],[.5,'pop']],pose:t=>({a:{y:-13*Math.abs(Math.sin(seg(t,.05,1.25)*Math.PI*2))*(1-.4*seg(t,.05,1.25))}}),front:(c,t,a)=>say(c,t,a,'GG',1.6)},
{id:'haha',name:'HAHA',price:0,use:'',dur:2,sfx:[[.1,'ha'],[.35,'ha'],[.6,'ha'],[.85,'ha']],pose:t=>{const u=seg(t,.05,.2)*(1-seg(t,1.3,1.6));return{a:{y:-4*Math.abs(Math.sin(t*13))*u,rot:-.12*u+.03*Math.sin(t*26)*u}}},front:(c,t,a)=>say(c,t,a,'HAHA',1.7)},
{id:'nice',name:'NICE',price:0,use:'',dur:1.9,sfx:[[.1,'pop']],pose:t=>({a:{y:4*(beat(t,.15,.4)+beat(t,.6,.4)),rot:.09*(beat(t,.15,.4)+beat(t,.6,.4))}}),front:(c,t,a)=>say(c,t,a,'NICE',1.6)},
{id:'oops',name:'OOPS',price:0,use:'',dur:2,sfx:[[.1,'slip']],pose:t=>{const u=ease(seg(t,.05,.35))*(1-ease(seg(t,1.4,1.8)));return{a:{sx:1-.14*u,sy:1-.14*u,y:7*u,rot:-.1*u}}},front:(c,t,a)=>say(c,t,a,'OOPS',1.6)},
];

// ---- one stage: two pets, or one ----
const WALL=[1454,764];
class Scene{
  constructor(canvas,o){Object.assign(this,{canvas,k:2,cy:.6,gap:118,duo:true,view:'duel',bg:[727,430],zoom:1},o);this.c=canvas.getContext('2d');this.t=hash(o.seed||1)*9;this.a=new Pet(o.a||'Capybara',0,0);this.b=new Pet(o.b||'SkyFrog',0,0);this.at=0}
  play(e){this.e=e;this.at=0;this.score=[0,0,1,0,2,0,1,10][this.rolls=((this.rolls??-1)+1)%8];if(this.fixed!==undefined)this.score=this.fixed}
  step(dt){this.t+=dt;if(this.e){this.at+=dt;if(this.at>=this.e.dur)this.e=null}}
  draw(){const c=this.c,cw=this.canvas.width,ch=this.canvas.height,k=this.k*this.dpr;c.setTransform(1,0,0,1,0,0);c.imageSmoothingEnabled=false;const z=this.dpr*this.zoom,bw=cw/z,bh=ch/z;c.drawImage(FOREST,clamp(this.bg[0]-bw/2,0,WALL[0]-bw),clamp(this.bg[1]-bh/2,146,WALL[1]-bh),bw,bh,0,0,cw,ch);
    c.setTransform(k,0,0,k,Math.round(cw/2),Math.round(ch*this.cy));const{a,b}=this,e=this.e,t=this.at,visit=this.view==='friend',duo=this.duo;
    const bob=i=>Math.sin(this.t*1.7+i*2)*3;let ax=duo?-this.gap:0,bx=this.gap;if(visit){const edge=cw/2/k,u=e?outq(seg(t+.0,0,.3))*(1-inq(seg(t,e.dur-.3,e.dur))):0;bx=edge*.16;ax=-edge*.52-(1-u)*edge*.95}
    a.x=ax;a.y=bob(0);b.x=bx;b.y=bob(1);const E={a,b,d:1,score:this.score},p=e?e.pose(t,E):{};a.frame(this.t,p.a);b.frame(this.t+3,p.b);
    if(e&&e.back)e.back(c,t,a,E);
    if(duo){b.draw(c,this.t+2,k);if(e&&e.rival)e.rival(c,t,b,E)}
    if(!visit||e){if(e&&e.id==='lift'){a.p.hide=false}a.draw(c,this.t,k)}
    if(e&&e.front)e.front(c,t,a,E);if(e&&e.over&&duo)e.over(c,t,a,b,E);
    if(this.names){const you=visit?b:a;c.setTransform(this.dpr,0,0,this.dpr,0,0);c.font='13px Arcade, monospace';c.textAlign='center';c.textBaseline='middle';for(const q of duo?[a,b]:[a]){if(visit&&q===a&&!e)continue;const w=q===you?'YOU':'RIVAL',n=Math.round(c.measureText(w).width/2)+10,x=Math.round(cw/2/this.dpr+q.x*this.k),y=Math.round(ch*this.cy/this.dpr+((q.m.air?-136:q.m.up-34))*this.k);c.fillStyle='#0d0403';c.fillRect(x-n-3,y-17,n*2+6,34);c.fillStyle='#141e32';c.fillRect(x-n,y-14,n*2,28);c.fillStyle=q===you?'#5ce3e6':'#ff7fab';c.fillText(w,x,y+1)}}}
}

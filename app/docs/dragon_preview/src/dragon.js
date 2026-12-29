// The real Noillirk Prime (art baked from NoillirkPrime.luau), posed along any path.
const CELL=3,LEFT=-90,TOP=-102,J=D.joints,PV=D.pivots,N=D.slices.length,TAU=Math.PI*2;
const DIST=[0];for(let i=1;i<J.length;i++)DIST[i]=DIST[i-1]+Math.hypot(J[i][0]-J[i-1][0],J[i][1]-J[i-1][1]);
const LEN=DIST[N];
const rot=(x,y,a)=>{const c=Math.cos(a),s=Math.sin(a);return[x*c-y*s,x*s+y*c]};
const wrap=a=>Math.atan2(Math.sin(a),Math.cos(a)),clamp=(v,a,b)=>Math.max(a,Math.min(b,v)),mix=(a,b,t)=>a+(b-a)*t;
const smooth=u=>{u=clamp(u,0,1);return u*u*(3-2*u)};
const hex=h=>[1,3,5].map(i=>parseInt(h.slice(i,i+2),16));
const RGB={};for(const k in D.palette)RGB[k]=hex(D.palette[k].startsWith('#')?D.palette[k]:'#'+D.palette[k]);
function sprite(rows){const c=document.createElement('canvas');c.width=rows[0].length;c.height=rows.length;const g=c.getContext('2d'),im=g.createImageData(c.width,c.height);rows.forEach((r,y)=>{for(let x=0;x<r.length;x++){const p=RGB[r[x]];if(p)im.data.set([...p,255],(y*c.width+x)*4)}});g.putImageData(im,0,0);return c}
const WING=[sprite(D.wing),sprite(D.wing.map(r=>[...r].reverse().join('')))],FACE=sprite(D.face);
const SOCK=[[LEFT+24*CELL,TOP+18*CELL],[LEFT+36*CELL,TOP+18*CELL]];
// where a rest-pose joint sits while the dragon hovers (same sway as the game)
function idleJoints(wave,amp){const out=[],ax=[1,.26];let prev;for(let i=0;i<=N;i+=2){const s=DIST[i]/LEN,k=amp*(1+.45*s)*Math.sin(TAU*1.15*s-wave),p=[J[i][0]+ax[0]*k,J[i][1]+ax[1]*k];
 if(!i){const h=.4*amp*Math.sin(wave);out[0]=[p[0]+ax[0]*h,p[1]+ax[1]*h]}else{const a=i-2,rx=J[i][0]-J[a][0],ry=J[i][1]-J[a][1],cx=p[0]-prev[0],cy=p[1]-prev[1],t=Math.atan2(rx*cy-ry*cx,rx*cx+ry*cy);for(let j=a+1;j<=i;j++){const r=rot(J[j][0]-J[a][0],J[j][1]-J[a][1],t);out[j]=[out[a][0]+r[0],out[a][1]+r[1]]}}prev=p}return out}
const buf=document.createElement('canvas'),bg2=buf.getContext('2d');
// joints: model px around (0,0); null = inside a cloud. Draws the body on one pixel grid with one outline, like the game.
function drawBody(g,joints){
 const fill=new Map();let x0=1e9,y0=1e9,x1=-1e9,y1=-1e9,neck=null;const K=(x,y)=>(y+4000)*8192+x+4000;
 for(let i=0;i<N;i++){const a=joints[i],b=joints[i+1];if(!a||!b)continue;
  const rx=J[i+1][0]-J[i][0],ry=J[i+1][1]-J[i][1],cx=b[0]-a[0],cy=b[1]-a[1],ang=Math.hypot(cx,cy)>1e-4?Math.atan2(rx*cy-ry*cx,rx*cx+ry*cy):0;
  const o=rot(PV[i][0]-(J[i][0]+J[i+1][0])/2,PV[i][1]-(J[i][1]+J[i+1][1])/2,ang),at=[(a[0]+b[0])/2+o[0],(a[1]+b[1])/2+o[1]];
  if(i===0)neck={at,ang};
  const S=D.slices[i],c=Math.cos(ang),s=Math.sin(ang),fx=LEFT+(S.left-1)*CELL-PV[i][0],fy=TOP+(S.top-1)*CELL-PV[i][1],lx=LEFT+S.right*CELL-PV[i][0],ly=TOP+S.bottom*CELL-PV[i][1];
  const m=rot((fx+lx)/2,(fy+ly)/2,ang),hx=(lx-fx)/2,hy=(ly-fy)/2,ex=hx*Math.abs(c)+hy*Math.abs(s),ey=hx*Math.abs(s)+hy*Math.abs(c),ox=at[0]+m[0],oy=at[1]+m[1];
  const l=Math.floor((ox-ex)/CELL),r=Math.floor((ox+ex)/CELL),t=Math.floor((oy-ey)/CELL),q=Math.floor((oy+ey)/CELL),px=PV[i][0]-LEFT,py=PV[i][1]-TOP;
  for(let y=t;y<=q;y++)for(let x=l;x<=r;x++){const dx=(x+.5)*CELL-at[0],dy=(y+.5)*CELL-at[1],sx=Math.floor((px+c*dx+s*dy)/CELL)+1,sy=Math.floor((py-s*dx+c*dy)/CELL)+1,row=S.rows[sy-S.top],ch=row&&row[sx-S.left];if(ch&&ch!=='.')fill.set(K(x,y),ch)}
  x0=Math.min(x0,l);x1=Math.max(x1,r);y0=Math.min(y0,t);y1=Math.max(y1,q)}
 if(x1<x0)return neck;x0-=2;y0-=2;x1+=2;y1+=2;const w=x1-x0+1,h=y1-y0+1;if(w>900||h>900)return neck;
 const fix=[];for(let y=y0;y<=y1;y++)for(let x=x0;x<=x1;x++)if(!fill.has(K(x,y))){const L=fill.get(K(x-1,y)),R=fill.get(K(x+1,y)),U=fill.get(K(x,y-1)),B=fill.get(K(x,y+1));if(L&&R&&(U||B))fix.push([K(x,y),U||B]);else if(U&&B&&(L||R))fix.push([K(x,y),L||R])}
 for(const[k,v]of fix)fill.set(k,v);
 buf.width=w;buf.height=h;const im=bg2.createImageData(w,h);
 for(let y=y0;y<=y1;y++)for(let x=x0;x<=x1;x++){let ch=fill.get(K(x,y));if(!ch){for(let j=-1;j<2&&!ch;j++)for(let i=-1;i<2;i++)if(fill.has(K(x+i,y+j))){ch='o';break}}if(ch)im.data.set([...RGB[ch],255],((y-y0)*w+x-x0)*4)}
 bg2.putImageData(im,0,0);g.drawImage(buf,x0*CELL,y0*CELL,w*CELL,h*CELL);return neck}
// pose: {joints, head:bool, heading, swim 0..1, bank, beat -1..1, fold 0..1, wave, amp}
function drawDragon(g,p){g.imageSmoothingEnabled=false;
 const a=p.joints[0],b=p.joints[1];let neck=null;
 if(p.head&&a&&b){const rx=J[1][0]-J[0][0],ry=J[1][1]-J[0][1],cx=b[0]-a[0],cy=b[1]-a[1],ang=Math.atan2(rx*cy-ry*cx,rx*cx+ry*cy),o=rot(PV[0][0]-(J[0][0]+J[1][0])/2,PV[0][1]-(J[0][1]+J[1][1])/2,ang);neck={at:[(a[0]+b[0])/2+o[0],(a[1]+b[1])/2+o[1]],ang};
  const idleA=ang+.4*p.amp*Math.sin(p.wave)*Math.PI/180,H=idleA+wrap(p.heading-idleA)*p.swim;p.headAngle=H;
  const bs=rot(0,-9,H),base=[a[0]+bs[0],a[1]+bs[1]];
  [0,1].forEach(i=>{const side=i?1:-1,so=rot(side*9,0,H),sock=[base[0]+so[0]-neck.at[0],base[1]+so[1]-neck.at[1]],q=rot(sock[0],sock[1],-ang),off=[mix(SOCK[i][0]-PV[0][0],q[0],p.swim),mix(SOCK[i][1]-PV[0][1],q[1],p.swim)],w=rot(off[0],off[1],ang);
   const swim=mix(14+22*p.beat,-68,p.fold),sweep=mix(7*Math.sin(p.wave),swim,p.swim)*Math.PI/180,z=mix(1+.1*p.beat*p.swim,.68,p.fold);
   g.save();g.translate(neck.at[0]+w[0],neck.at[1]+w[1]);g.rotate(H+p.bank*Math.PI/180-side*sweep);g.scale(z,z);g.drawImage(WING[i],LEFT-SOCK[i][0],TOP-SOCK[i][1],60*CELL,56*CELL);g.restore()})}
 drawBody(g,p.joints);
 if(neck){g.save();g.translate(a[0],a[1]);g.rotate(p.headAngle);g.drawImage(FACE,LEFT-J[0][0],TOP-J[0][1],60*CELL,56*CELL);g.restore()}}

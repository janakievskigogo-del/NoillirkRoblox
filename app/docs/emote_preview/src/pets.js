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

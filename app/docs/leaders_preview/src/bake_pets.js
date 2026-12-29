const fs=require('fs'),B='C:/MONEY/NoillirkRoblox/tools/anim-preview/bake/';
let src=fs.readFileSync(B+'page.html','utf8');let kit=src.slice(src.indexOf('const rowAt='),src.indexOf('// ---- views:'));
const mark="c.translate(-w/2,-h/2);";if(kit.split(mark).length!==2)throw 1;kit=kit.replace(mark,mark+"if(opt.node)opt.node(i,c.getTransform(),w,h,r,isFx);");
// crown: where its foot sits (parts of the pet's box, resting frame) and how wide it is in the pet's own px
const PETS={GoldenEagle:[.725,.30,30],NoillirkPrime:[.485,.175,36],Owl:[.515,.05,40],TungTungSahur:[.31,.03,30],AstralSovereign:[.8,.325,32],Capybara:[.59,.115,17],Phoenix:0,BoneDragon:0,Macaw:0,MoonFisher:0,PrismOwl:0,StarAngler:0,CloudShiba:0,Axolotl:0,SkyDragon:0,Monarch:0};
const data=Object.entries(PETS).map(([id,a])=>({id,a,j:JSON.parse(fs.readFileSync(B+'out/'+id+'.json'))}));
fs.writeFileSync('bake.html','<body><script>const DATA='+JSON.stringify(data)+`;
const mk=j=>{const nodes=j.tracks.map(t=>{let row=[];const at=[],rows=[];for(const[f,ch]of t){row=row.slice();for(let i=0;i<ch.length;i+=2)row[ch[i]-1]=ch[i+1];at.push(f);rows.push(row)}return{at,rows,spin:new Set()}});return{...j,nodes,fx:new Set((Array.isArray(j.fx)?j.fx:[]).map(i=>i-1))}};
`+kit+`
const OUT={};for(const{id,a,j}of DATA){const d=mk(j),h0=d.phases.find(p=>p[0]==='HANG')[1],N=10,F=[];for(let i=0;i<N;i++)F.push(d.frames-1-(N-1-i)*4);
 const t=document.createElement('canvas').getContext('2d');let X=1e9,Y=1e9,U=-1e9,V=-1e9;const pr=(x,y)=>{X=Math.min(X,x);Y=Math.min(Y,y);U=Math.max(U,x);V=Math.max(V,y)};
 paint(t,d,F[N-1],1,{probe:pr});const rest=[X,Y,U-X,V-Y];for(const f of F)paint(t,d,f,1,{probe:pr});
 const w=U-X,h=V-Y,k=Math.min(340/w,300/h),W=Math.ceil(w*k)+4,H=Math.ceil(h*k)+4;const cv=document.createElement('canvas');cv.width=W*N;cv.height=H;const g=cv.getContext('2d');
 let head=null,best=null;const crown=[];
 if(a){const px=rest[0]+a[0]*rest[2],py=rest[1]+a[1]*rest[3];t.setTransform(1,0,0,1,0,0);paint(t,d,F[N-1],1,{probe:()=>{},node(i,m,w2,h2,r,fx){if(fx||r[16]<.5||w2<=0)return;const q=m.inverse().transformPoint({x:px,y:py+2}),e=Math.max(0,-q.x,q.x-w2)+Math.max(0,-q.y,q.y-h2)+w2*h2*1e-5;if(!best||e<best.e)best={e,i,q:m.inverse().transformPoint({x:px,y:py})}}})}
 const base=t.getTransform();
 F.forEach((f,n)=>{const c=document.createElement('canvas');c.width=W;c.height=H;const z=c.getContext('2d');z.setTransform(k,0,0,k,2-X*k,2-Y*k);paint(z,d,f,k,{fx:false});g.drawImage(c,n*W,0);
  if(best){let r=null;t.setTransform(1,0,0,1,0,0);paint(t,d,f,1,{probe:()=>{},node(i,m){if(i===best.i){const p=m.transformPoint(best.q);r=[+((p.x-X)*k+2).toFixed(1),+((p.y-Y)*k+2).toFixed(1)]}}});crown.push(r)}});
 // where the feet are: the lowest drawn row
 const im=g.getImageData((N-1)*W,0,W,H).data;let foot=H,l=W,rr=0;outer:for(let y=H-1;y>=0;y--)for(let x=0;x<W;x++)if(im[(y*W+x)*4+3]>120){foot=y+1;break outer}
 let sx=0,sn=0;for(let y=0;y<H;y++)for(let x=0;x<W;x++)if(im[(y*W+x)*4+3]>120){sx+=x;sn++}
 OUT[id]={w:W,h:H,n:N,foot,mid:Math.round(sx/sn),crown,cw:a?Math.round(a[2]*k):0,src:cv.toDataURL('image/webp',.92)}}
const e=document.createElement('pre');e.id='out';e.textContent=JSON.stringify(OUT);document.body.append(e)</script>`);

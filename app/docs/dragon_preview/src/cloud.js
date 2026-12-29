// One portal cloud: round puffs on a pixel grid. `back` puffs sit behind the dragon, `front` puffs hide it.
const SHAPES=[
 {back:[[-33,3,12],[-22,-11,13],[-4,-19,14],[16,-15,14],[31,-4,13],[-12,13,13],[14,14,13]],front:[[0,3,20],[-26,6,13],[27,6,13],[-15,-7,16],[13,-8,17],[-1,-13,15],[-13,12,13],[13,13,13]]}, // wide
 {back:[[-26,8,12],[-17,-10,14],[-6,-24,13],[11,-25,12],[20,-10,14],[27,8,12],[0,17,13]],front:[[0,2,21],[-19,9,14],[20,9,14],[-10,-9,16],[11,-11,16],[1,-20,13],[-9,15,13],[10,15,13]]}, // tall
 {back:[[-41,5,9],[-31,-3,12],[-14,-13,13],[6,-12,12],[25,-8,13],[39,4,10],[-20,11,12],[20,12,12]],front:[[0,1,20],[-34,6,10],[34,6,10],[-23,0,14],[22,0,15],[-9,-6,16],[11,-5,16],[-12,11,13],[12,11,13]]}, // long
 {back:[[-31,1,13],[-21,-15,14],[0,-12,13],[20,-19,14],[32,-2,13],[-10,14,13],[15,14,13]],front:[[0,3,20],[-25,5,14],[26,5,14],[-18,-9,16],[18,-12,16],[-1,-6,17],[-12,13,13],[13,13,13]]}, // two humps
 {back:[[-32,7,11],[-19,-5,14],[2,-17,14],[20,-21,13],[33,-8,13],[32,8,11],[-6,14,13],[17,15,12]],front:[[0,3,20],[-25,9,12],[27,5,14],[-12,-4,16],[7,-10,17],[19,-13,15],[-13,13,12],[12,13,14]]}, // leaning
];
const TONES={front:['#FFFFFF','#EEF1FB','#D3D9EE','#A9B2D6'],back:['#C9D0EA','#B4BCDD','#97A1CB','#7D87B5']},EDGE='#39436B';
const cbuf=document.createElement('canvas');cbuf.width=128;cbuf.height=96;const cg=cbuf.getContext('2d',{willReadFrequently:true});
const backOut=u=>{if(u<=0)return 0;if(u>=1)return 1;const s=1.9;u-=1;return 1+u*u*((s+1)*u+s)};
// grow 0..1 pops the puffs up one after another; gone 0..1 lets them shrink and drift apart
function drawCloud(g,part,x,y,cell,o){const T=TONES[part].map(hex),E=hex(EDGE),L=SHAPES[o.shape][part],W=128,H=96,z=new Float32Array(W*H).fill(-1),tone=new Int8Array(W*H).fill(-1);
 L.forEach((p,i)=>{const d=part==='back'?i*.05:.12+i*.05,r=p[2]*o.size*backOut((o.grow-d)/.5)*(1-smooth((o.gone*1.5-i*.06)/1)),f=o.flip?-1:1;if(r<1)return;
  const spread=1-.6*o.gone,cx=64+f*p[0]*o.size*spread*(1+o.squash)+o.bx,cy=48+p[1]*o.size*spread*(1-o.squash)+o.by;
  for(let v=Math.max(1,Math.floor(cy-r));v<=Math.min(H-2,cy+r);v++)for(let u=Math.max(1,Math.floor(cx-r));u<=Math.min(W-2,cx+r);u++){const dx=(u+.5-cx)/r,dy=(v+.5-cy)/r,q=dx*dx+dy*dy;if(q>1)continue;const h=Math.sqrt(1-q),depth=h*r+i*.8,k=v*W+u;if(depth>z[k]){z[k]=depth;const l=-.38*dx-.72*dy+.5*h+(((u+v)&1)?.035:-.035);tone[k]=l>.62?0:l>.28?1:l>-.12?2:3}}});
 const im=cg.createImageData(W,H);for(let v=0;v<H;v++)for(let u=0;u<W;u++){const k=v*W+u;let c=null;if(tone[k]>=0)c=T[tone[k]];else if((u&&tone[k-1]>=0)||(u<W-1&&tone[k+1]>=0)||(v&&tone[k-W]>=0)||(v<H-1&&tone[k+W]>=0))c=E;if(c)im.data.set([...c,255],k*4)}
 cg.putImageData(im,0,0);g.imageSmoothingEnabled=false;g.drawImage(cbuf,Math.round((x-64*cell)*2)/2,Math.round((y-48*cell)*2)/2,W*cell,H*cell)}
function puffBall(g,x,y,r,cell){const n=Math.max(1,Math.round(r));for(let v=-n;v<=n;v++)for(let u=-n;u<=n;u++){const q=(u*u+v*v)/(n*n+.4);if(q>1)continue;g.fillStyle=q>.62?'#A9B2D6':u+v<0?'#FFFFFF':'#D3D9EE';g.fillRect(x+u*cell-cell/2,y+v*cell-cell/2,cell+.4,cell+.4)}}

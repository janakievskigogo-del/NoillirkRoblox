// The Cracked Egg and the capybara, both on the game's pet grid: 3 px blocks with a 1 px dark outline (Mascots/Pixel.luau).
// Units are the game's: feet at y = 31, centre at x = 0.
// The egg uses 2 px blocks (Pixel.rig's scale), so its cracks can be thin lines.
const HALF=[3,4,5,6,7,7,8,8,9,9,10,10,10,11,11,11,11,11,11,10,10,9,8,6,4],EW=23,EH=25,EU=2,EX=-23,EY=-19,FOOT=31;
const FRECK=[[5,9],[6,9],[5,10],[17,18],[18,18],[8,20],[9,20],[9,21],[2,16],[18,9],[12,5]];
const EGG=HALF.map((n,y)=>Array.from({length:EW},(_,x)=>{const u=(x-11)/(n+.5),v=(y-13)/12;if(Math.abs(x-11)>n)return'.';
 if(FRECK.some(([a,b])=>a===x&&b===y))return'f';
 if(((x-7)/3.6)**2+((y-6)/4.4)**2<1)return'h';
 const k=u*.72+v*.7;return k>1.02||y===EH-1?'d':k>.62?'s':k>.5&&(x+y)%2?'s':'w'}));
const PAL={h:'#fffaf0',w:'#f6e6c8',s:'#e2c59c',d:'#c0956a',f:'#cf9a6b',K:'#45281b',L:'#fff8ea',D:'#1f100c',F:'#2f1b14',E:'#4a3024',W:'#fff3dd',P:'#241a20',
 b:'#B88560',S:'#77543F',l:'#DBA77A',a:'#F08647',k:'#362B35',g:'#F2B134',m:'#78B87C',i:'#b58a5f',I:'#7d5636'};
const OUT='#0B0B12';
const line=(...p)=>{const o=[];for(let n=1;n<p.length;n++){const[x0,y0]=p[n-1],[x1,y1]=p[n],m=Math.max(Math.abs(x1-x0),Math.abs(y1-y0));for(let i=n>1?1:0;i<=m;i++)o.push([Math.round(x0+(x1-x0)*i/m),Math.round(y0+(y1-y0)*i/m)])}return o};
// Cracks, in the order they run across the shell. The jagged line from edge to edge is where it opens.
const MAIN=line([22,12],[20,14],[18,13],[16,16],[14,14],[12,17],[9,15],[7,17],[5,14],[3,15],[0,12]);
const HAIR=line([15,2],[16,5],[14,7]);
const CRACK1=[...line([14,7],[16,10],[15,12],[18,13]),...line([18,13],[20,14],[22,12]),...line([18,13],[16,16],[14,14],[12,17])];
const CRACK2=[...line([12,17],[9,15],[7,17],[5,14],[3,15],[0,12]),...line([5,14],[5,9],[3,7]),...line([12,17],[13,20],[11,22]),...line([18,13],[19,17],[18,19])];
const CRACK3=[...line([7,17],[6,20],[8,22]),...line([16,5],[18,7],[18,9]),...line([5,9],[7,5],[6,3]),...line([3,15],[3,18]),...line([13,20],[16,21])];
const SPLIT=Array.from({length:EW},(_,x)=>Math.min(...MAIN.filter(p=>p[0]===x).map(p=>p[1])));
const HOLE=[[7,8,13],[8,6,15],[9,5,17],[10,5,17],[11,4,17],[12,5,18],[13,5,17],[14,6,17],[15,8,15],[16,10,13]]; // row, first and last column
const inHole=(x,y)=>HOLE.some(([r,a,b])=>r===y&&x>=a&&x<=b),onRim=(x,y)=>!inHole(x-1,y)||!inHole(x+1,y)||!inHole(x,y-1)||!inHole(x,y+1);
const RES_=4,cells=new Map();
// One sprite: every block's dark outline first, then the colours. u: block size.
function raster(key,w,h,at,u=3){if(cells.has(key))return cells.get(key);const cv=document.createElement('canvas');cv.width=(w*u+4)*RES_;cv.height=(h*u+4)*RES_;const x=cv.getContext('2d');x.scale(RES_,RES_);x.translate(2,2);
 for(const pass of[1,2])for(let j=0;j<h;j++)for(let i=0;i<w;i++){const v=at(i,j);if(!v)continue;if(pass===1){x.fillStyle=OUT;x.fillRect(i*u-1,j*u-1,u+2,u+2)}else{x.fillStyle=PAL[v]||v;x.fillRect(i*u,j*u,u,u)}}
 cells.set(key,cv);if(cells.size>900)cells.delete(cells.keys().next().value);return cv}
const stamp=(cv,x,y)=>{c.imageSmoothingEnabled=true;c.drawImage(cv,x-2,y-2,cv.width/RES_,cv.height/RES_)};
const part=(key,rows,x,y,rot=0)=>{const cv=raster(key,Math.max(...rows.map(r=>r.length)),rows.length,(i,j)=>{const v=rows[j][i];return v&&v!=='.'?v:null});if(!rot)return stamp(cv,x,y);c.save();c.translate(x,y);c.rotate(rot*Math.PI/180);stamp(cv,0,0);c.restore()};

// look: -1 left, 0 ahead, 1 right. lid: 0 open, 1 half (the capybara's sleepy look), 2 shut. grow: how much of the newest crack shows.
const EYES=[6,13];
function inside(x,y,o){const e=EYES.find(a=>x>=a&&x<=a+3);
 if(o.eyes&&e!==undefined&&y>=9&&y<=13){const i=x-e,j=y-9;if((i===0||i===3)&&(j===0||j===4))return'F';if(o.lid===2)return j===2||(j===3&&i%3)?'S':'F';if(o.lid===1&&j<2)return'S';const px=o.look<0?0:o.look>0?2:1;return j>=2&&j<=3&&i>=px&&i<=px+1?'P':'W'}
 return onRim(x,y)?'D':'F'}
function eggCell(x,y,o){const v=EGG[y][x];if(v==='.')return null;if(o.hole&&inHole(x,y))return inside(x,y,o);
 if(o.lines.has(x+y*EW))return o.ink||'K';return v!=='f'&&x<EW-1&&o.lines.has(x+1+y*EW)&&!(o.hole&&inHole(x+1,y))?'L':v}
function eggState(stage,grow=1){const sets=[HAIR,CRACK1,CRACK2,CRACK3],lines=new Set;for(let s=0;s<=stage;s++){const n=s===stage?Math.ceil(sets[s].length*grow):sets[s].length;for(let i=0;i<n;i++)lines.add(sets[s][i][0]+sets[s][i][1]*EW)}return lines}
const mix=u=>{const a=[69,40,27],b=[232,132,38];return'rgb('+a.map((v,i)=>Math.round(v+(b[i]-v)*u)).join()+')'};
function egg(stage,o={}){const grow=o.grow??1,hole=stage>2||(stage===2&&(o.hole??1)),warm=Math.round((o.glow||0)*8)/8,st={lines:eggState(stage,grow),hole,eyes:o.eyes??1,lid:o.lid|0,look:o.look|0,ink:warm?mix(warm):null};
 stamp(raster(['e',stage,Math.ceil(grow*24),hole,st.eyes,st.lid,st.look,warm].join(),EW,EH,(x,y)=>eggCell(x,y,st),EU),EX,EY)}
// The open shell: the lid, and the cup in two halves (left and right) with its inside wall.
const lid=()=>stamp(raster('lid',EW,EH,(x,y)=>EGG[y][x]!=='.'&&y<SPLIT[x]?(inHole(x,y)?(y<11?'I':'i'):EGG[y][x]):null,EU),EX,EY);
const cupBack=()=>stamp(raster('back',EW,EH,(x,y)=>y>=11&&y<=17&&Math.abs(x-11)<=HALF[y]-1?(y<13?'I':'i'):null,EU),EX,EY);
const cup=side=>stamp(raster('cup'+side,EW,EH,(x,y)=>EGG[y][x]!=='.'&&y>=SPLIT[x]&&!inHole(x,y)&&(side===0||(side<0?x<11+(y%6<3?0:1):x>=11+(y%6<3?0:1)))?EGG[y][x]:null,EU),EX,EY);

// Mascots/Capybara.luau, part for part. fruit: how far above its head the tangerine is (null hides it).
function capybara(t,fruit=0,energy=.4){const s=Math.sin;
 part('ear',['.SS','Sbl','.bb'],-17,-5,s(t*3)*8);part('ear',['.SS','Sbl','.bb'],6,-7,-s(t*3+.6)*7);
 const leg=s(t*4)*13*energy;part('leg',['bbb','bbS','.SS'],-13,22,leg);part('leg',['bbb','bbS','.SS'],8,22,-leg);
 part('body',['...bbbbbbbbbb..','.bbbllllllbbbb.','bbbbbbbbbbbbbbb','bbbbbbbbbbbbbbb','bbbbbbbbbbbbbbb','Sbbbbbbbbbbbbbb','.SbbbbbbbbbSSS.','..SSSSSSSSSS...'],-23,0);
 part('eyes',['SSS.SSS','.kk..kk'],Math.round(s(t)*1.5),5);part('nose',['.llll','lllkk','lllkk','.lSSS'],11+s(t*3)*.6,11);
 if(fruit!==null)part('fruit',['..mm.','.aaa.','aggaa','aaaaa','.aaa.'],-5,-12-fruit)}
// Balloons.luau, Sunrise colours.
function balloonSet(t,ay,lift=0,ax=0,n=3){for(const pass of[0,1])for(let i=1;i<=n;i++){const side=i-(n+1)/2,x=side*(31+lift*8)+Math.sin(t*1.4+i)*4,y=-69-(i===2?15:0)-Math.sin(t*1.9+i)*5-lift*13;
  if(!pass){c.strokeStyle='#EBDBBD';c.lineWidth=1.2;c.beginPath();c.moveTo(ax,ay);c.lineTo(x,y+23);c.stroke();continue}
  c.save();c.translate(x,y);c.rotate((Math.sin(t*1.8+i)*7*(1-lift*.5)+side*lift*14)*Math.PI/180);const k=['#83BDEA','#F2C75E','#EE9FB7'][i-1],R=(a,b,w,h,f)=>{c.fillStyle=f;c.fillRect(a,b,w,h)};
  R(-15,-18,30,31,'#302B37');R(-10,-23,20,41,'#302B37');R(-4,18,8,5,'#302B37');R(-12,-17,24,28,k);R(-9,-20,18,35,k);R(-5,12,10,5,k);R(-8,-15,5,8,'#FFF1DF');R(-8,-5,3,3,'#FFF1DF');c.globalAlpha=.55;R(-11,-6,22,3,'#FFF3DD');R(-8,1,16,2,'#FFF3DD');c.restore()}}

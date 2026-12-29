// A look for every rank: one board shape, eight materials. Same whole-pixel grid as ../../gui_preview/src/art.js.
// K outline, hi..sh frame from light to dark, in: inlay line, face: panel, on: button from light to dark, ink: its text.
const RANKS=[
 {name:'UNRANKED',K:'#14171f',hi:'#8d98ad',lt:'#6c778d',md:'#525c71',dk:'#3f485b',sh:'#2c3444',in:['#79859c','#4c566a'],face:['#151b27','#1b2331'],on:['#a9b5ca','#7c89a1','#6b7890','#59657c','#2f3747'],ink:'#ffffff',c:'#c4cede'},
 {name:'BRONZE',K:'#22100a',hi:'#ffc79a',lt:'#dd8f58',md:'#b4683a',dk:'#874827',sh:'#5b2c17',in:['#ffb478','#8f4d29'],face:['#1d1720','#261c23'],on:['#ffd9b8','#ec9a60','#d9834a','#bd6a37','#6d3618'],ink:'#fff6ea',c:'#ffb478'},
 {name:'SILVER',K:'#1a2030',hi:'#ffffff',lt:'#d3dcee',md:'#a3afc8',dk:'#76829f',sh:'#4e5976',in:['#eef4ff','#7e8cab'],face:['#151d2e','#1c263b'],on:['#ffffff','#dfe7f6','#cbd5e8','#aebad2','#5f6b88'],ink:'#1d2537',c:'#e4edff'},
 {name:'GOLD',K:'#2a1604',hi:'#fff3b0',lt:'#ffd24d',md:'#e8ab2c',dk:'#b97a17',sh:'#7d4d0e',in:['#fff0a0','#a86c14'],face:['#1b1a26','#25212b'],on:['#fff6c4','#ffdf6a','#f9c943','#e6a929','#8f5512'],ink:'#2a1608',c:'#ffd24d'},
 {name:'PLATINUM',K:'#062420',hi:'#d9fff1',lt:'#86ecca',md:'#46bd9b',dk:'#298570',sh:'#18574b',in:['#b6ffe6','#2a8f78'],face:['#0f1f28','#152a33'],on:['#e2fff5','#86f2cf','#66dfb8','#46c29b','#1b6553'],ink:'#06251f',c:'#76f5ca'},
 {name:'DIAMOND',K:'#071a38',hi:'#e8fbff',lt:'#8fe0ff',md:'#48aef0',dk:'#2877c4',sh:'#194c8c',in:['#d3f6ff','#2f86d6'],face:['#0e1a33','#142443'],on:['#ecfcff','#98e6ff','#6ad2fb','#46b2ea','#1c5796'],ink:'#06203f',c:'#7adcff'},
 {name:'MASTER',K:'#1e060c',hi:'#ff9d96',lt:'#e2474c',md:'#b4262f',dk:'#7f1722',sh:'#4d0c17',in:['#ffcf5a','#a8641a'],face:['#1a0f18','#251420'],on:['#ffb5a8','#f4595a','#e0413f','#bf2c33','#66101c'],ink:'#fff4e6',c:'#ff8088'},
 {name:'ASCENDANT',K:'#1a0c33',hi:'#ffffff',lt:'#efe2ff',md:'#c3a0f5',dk:'#8a5fd0',sh:'#54349a',in:['#ffe28a','#c98a2c'],face:['#150f2b','#1f163c'],on:['#ffffff','#e6ccff','#cfa6ff','#ab7cf0','#5b36a6'],ink:'#24104a',c:'#e0bcff'},
];
const STUD=['.KKK.','KhhlK','KhlmK','KlmdK','.KKK.'];
const GEMS={
 star:[['....K....','...KhK...','...KhK...','KKKKhlKKK','KhhhllllK','.KhllllK.','..KlllK..','.KllKlmK.','.KmK.KmK.','..K...K..'].map(r=>r.padEnd(9,'.')),0],
 crown:[['...K.....K.....K...','..KhK...KhK...KhK..','..KlK...KlK...KlK..','.KhlK..KhllK..KhlK.','.KhllKKhlllmKKllmK.','.KhlllllrrllllllmK.','.KhllllrRRrlllllmK.','.KhlllllrrllllllmK.','.KmmmmmmmmmmmmmmmK.','.KKKKKKKKKKKKKKKKK.'],0],
 gem:[['...KKKKKKK...','..KhhhlllmK..','.KhhhlllmmmK.','KhhhhlllmmmmK','KKKKKKKKKKKKK','.KhhllllmmdK.','..KhlllmmdK..','...KhllmdK...','....KhldK....','.....KdK.....','......K......'],0],
 cut:[['......K......','.....KhK.....','....KhhlK....','...KhhllmK...','..KhhlllmmK..','.KhhllllmmdK.','.KhhllllmmdK.','..KhlllmmdK..','...KhllmdK...','....KlmdK....','.....KdK.....','......K......'],0],
 nova:[['........K........','.......KhK.......','.......KhK.......','......KhhlK......','......KhhlK......','.....KhhhllK.....','...KKhhhhlllKK...','.KKhhhhhhlllmmKK.','...KKhhhllmmKK...','....KKhhlmmK.....','......KhlmK......','......KhlmK......','.......KmK.......','.......KmK.......','........K........'].map(r=>r.slice(0,17)),0],
};
const palOf=(R,x={})=>({K:R.K,h:R.hi,l:R.lt,m:R.md,d:R.dk,r:'#ff6a6a',R:'#c42334',g:'#fff0a0',y:'#ffd24d',o:'#d48a1c',...x});
// Swept feathers growing out of a corner. side: -1 left, 1 right. (x, y): where the lowest feather leaves the frame.
function wing(a,x,y,side,n,len,R,tip){const m=new Map();for(let k=0;k<n;k++){const L=len-k*Math.max(1,Math.floor(len/(n+2))),Y=y+k*3;for(let i=0;i<L;i++){const up=Math.round(i*i/(len*1.15)),t=i>L-3?2:3;for(let j=0;j<t;j++)m.set((x+side*i)+','+(Y-up+j),i>L-4&&tip?tip:j===0?R.hi:j===1?R.lt:R.md)}}a.blob(m,R.K)}
function spike(a,m,x,y,h,w,dir,c){for(let j=0;j<h;j++){const k=Math.max(1,Math.round(w*(1-j/h))),o=Math.floor((w-k)/2);for(let i=0;i<k;i++)m.set((x+o+i)+','+(y+dir*j),i===0?c[0]:i<k-1?c[1]:c[2])}}
// The frame. t: beam thickness in cells. r: rank. full: ornaments (off for small plates).
function rankBoard(r,w,h,o={}){const R=RANKS[r],t=o.t||8,s=o.s||t-1,a=new Art(w,h),n=t-2;seed=31+r*97+w*3+h;
 a.oct(0,0,w,h,3,R.K);
 a.oct(1,1,w-2,h-2,3,(i,j)=>{const W=w-2,H=h-2,T=j<n,B=j>=H-n,L=i<s-1,k=T?j:B?H-1-j:L?i:W-1-i;
  // light falls from the top left: top and left beams run light to dark, bottom and right the other way
  if(T)return k===0?R.hi:k===1?R.lt:k===n-1?R.dk:R.md;if(B)return k===0?R.sh:k===1?R.dk:k===n-1?R.lt:R.md;if(L)return k===0?R.lt:k===s-2?R.dk:R.md;return k===0?R.sh:k===s-2?R.lt:R.dk});
 const seam=(x,y,ww,hh)=>a.rect(x,y,ww,hh,R.sh);
 if(t<5){}// thin frames stay plain: a pattern has no room there
 else if(r===0){for(let i=t+6;i<w-t-4;i+=17){a.rect(i,2,1,n-1,R.sh);a.rect(i+1,2,1,n-1,R.lt);a.rect(i-8,h-n,1,n-2,R.sh)}for(let j=t+8;j<h-t;j+=15){a.rect(1,j,s-1,1,R.sh);a.rect(w-s,j+6,s-1,1,R.K)}}
 else if(r===1){for(let i=t+8;i<w-t-6;i+=16){seam(i,1,1,n);a.rect(i+1,2,1,n-1,R.lt);seam(i,h-n-1,1,n);if(n>4){a.rect(i-7,3,2,2,R.hi);a.rect(i-6,4,1,1,R.dk);a.rect(i-7,h-5,2,2,R.lt)}}for(let j=t+9;j<h-t-3;j+=14){seam(1,j,s-1,1);a.rect(2,j+1,s-2,1,R.lt);seam(w-s,j,s-1,1)}}
 else if(r===2||r===5){for(let i=t+5;i<w-t-6;i+=23)for(let j=0;j<n;j++){a.set(i+n-j,1+j,R.hi);a.set(i+n-j+1,1+j,R.hi);a.set(i+n-j+4,1+j,R.lt);a.set(i+9+n-j,h-2-n+1+j,R.lt)}for(let j=t+7;j<h-t-6;j+=21)for(let i=0;i<s-1;i++){a.set(1+i,j+s-i,R.hi);a.set(1+i,j+s-i+3,R.lt);a.set(w-s+i,j+5+s-i,R.md)}}
 else if(r===3||r===7){const y=1+(n>>1);for(let i=t+3;i<w-t-3;i++){const q=i%8;a.set(i,y+(q<4?0:1),R.in[q%4===3?0:1]);a.set(i,h-1-y-(q<4?0:1),R.in[q%4===3?0:1])}for(let j=t+3;j<h-t-3;j++){const q=j%8;a.set((s>>1)+(q<4?0:1),j,R.in[q%4===3?0:1]);a.set(w-1-(s>>1)-(q<4?0:1),j,R.in[1])}}
 else if(r===4){for(let i=t+4;i<w-t-8;i+=12)for(let k=0;k<4;k++){const y=1+(n>>1);a.set(i+k,y-1+(k<2?k:3-k)*1,R.hi);a.set(i+k,y+(k<2?k:3-k),R.sh)}for(let j=t+6;j<h-t-6;j+=10)for(let k=0;k<s-2;k++){const u=Math.abs(k-((s-3)/2));a.set(1+k,j+Math.round(u),R.hi);a.set(w-s+k,j+Math.round(u),R.lt)}}
 else if(r===6){for(let i=t+5;i<w-t-7;i+=11){const y=1+(n>>1);for(let k=-2;k<=2;k++)for(let q=0;q<=2-Math.abs(k);q++){a.set(i+k,y-q,q===0?R.in[0]:R.in[1]);if(q)a.set(i+k,y+q,R.in[1]);a.set(i+k,h-1-y-q,q===0?R.in[0]:R.in[1])}}for(let j=t+8;j<h-t-5;j+=11){a.rect(2,j,s-3,1,R.in[0]);a.rect(2,j+1,s-3,1,R.in[1]);a.rect(w-s+1,j,s-3,1,R.in[1])}}
 // the panel and its inlay line
 a.oct(s,t-1,w-2*s,h-2*t+2,1,R.K);a.oct(s+1,t,w-2*s-2,h-2*t,1,(i,j)=>i<2&&j<h-2*t-1||j<2&&i<w-2*s-3?R.in[0]:R.in[1]);a.oct(s+2,t+1,w-2*s-4,h-2*t-2,1,R.K);
 a.oct(s+3,t+2,w-2*s-6,h-2*t-4,1,o.face||((i,j)=>j<1?R.K:R.face[j>(h-2*t)*.72&&(j>(h-2*t)*.78||(i+j)%2)?1:0]));
 if(o.deco===0)return a;
 const st={K:R.K,h:R.in[0],l:R.lt,m:R.md,d:R.in[1]};
 for(const u of[1,w-6])for(const v of[1,h-6])a.sprite(STUD,u,v,r===6||r===7?{K:R.K,h:'#fff0a0',l:'#ffd24d',m:'#e8ab2c',d:'#b97a17'}:r===0?{K:R.K,h:R.hi,l:R.lt,m:R.md,d:R.dk}:st);
 if(o.plain)return a;const big=o.big!==false;
 if(r===2){wing(a,1,2,-1,3,big?9:7,R);wing(a,w-2,2,1,3,big?9:7,R)}
 if(r===3){wing(a,1,2,-1,3,big?10:7,R);wing(a,w-2,2,1,3,big?10:7,R);for(const x of[-2,w-8])for(let v=0;v<10;v++)for(let u=0;u<10;u++){const e=Math.min(u,v,9-u,9-v);if((u===0||u===9)&&(v===0||v===9))continue;a.set(x+u,h-8+v,e===0?R.K:e===1?(u+v<9?R.hi:R.dk):e===2?R.lt:e===3?R.K:'#ff5a5f')}}
 if(r===4){wing(a,1,2,-1,4,big?12:8,R,R.in[0]);wing(a,w-2,2,1,4,big?12:8,R,R.in[0]);const m=new Map();for(const[u,d]of[[0,1],[w-7,1]])spike(a,m,u,h-1,6,7,d,[R.hi,R.lt,R.dk]);a.blob(m,R.K)}
 if(r===5){const C=[R.hi,R.lt,R.dk],m=new Map();for(const[x,q,hh]of[[-3,4,11],[1,5,17],[6,4,9]]){spike(a,m,x,3,hh,q,-1,C);spike(a,m,w-x-q,3,hh,q,-1,C)}for(const[x,q,hh]of[[-3,4,8],[1,4,12],[5,3,6]]){spike(a,m,x,h-3,hh,q,1,C);spike(a,m,w-x-q,h-3,hh,q,1,C)}a.blob(m,R.K)}
 if(r===6){const m=new Map(),C=[R.hi,R.lt,R.dk];// horns
  for(const f of[0,1])for(let j=0;j<15;j++){const k=Math.max(1,Math.round(6-j*.36)),x=Math.round(-1-3.6*Math.sin(j/14*2.6));for(let i=0;i<k;i++){const X=x+i;m.set((f?w-1-X:X)+','+(4-j),(f?k-1-i:i)===0?C[0]:(f?k-1-i:i)<k-1?C[1]:C[2])}}
  for(const x of[0,w-5])spike(a,m,x,h-1,8,5,1,C);a.blob(m,R.K)}
 if(r===7){wing(a,1,3,-1,6,big?16:10,R,'#ffe28a');wing(a,w-2,3,1,6,big?16:10,R,'#ffe28a');const m=new Map();for(const x of[0,w-6])spike(a,m,x,h-1,9,6,1,[R.hi,R.lt,R.dk]);a.blob(m,R.K)}
 return a}
const rankButton=(r,w,h)=>{const R=RANKS[r],n=h-8,q=R.on;return rankBoard(r,w,h,{t:3,s:4,deco:0,face:(i,j)=>j===0?q[0]:j<n*.34?q[1]:j<n*.66?q[2]:j<n-1?q[3]:q[4]})};
const TOP=[null,null,null,'star','cut','gem','crown','nova'];
const rankTop=r=>{const k=TOP[r];if(!k)return null;const rows=GEMS[k][0],a=new Art(rows[0].length,rows.length);a.sprite(rows,0,0,palOf(r===6?{K:'#2a1604',hi:'#fff3b0',lt:'#ffd24d',md:'#d48a1c',dk:'#8f5512'}:RANKS[r]));return a};

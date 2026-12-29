// The lobby after the user's drawing: sign, pet and panel in the middle, Shop and Market on the left, Ranked on the
// right edge, feathers in the bottom left corner, and only the gear in Roblox's own top row.
function lay2(){return S.dev==='tall'?{w:375,h:667,px:2,wallet:[8,616,106,44],logo:[104,58,166,77],s:.93,cx:187.5,bottom:588,foot:256,pet:[187.5,.9],board:[156,160,278],grid:[12,312,54,68,2]}
 :S.dev==='phone'?{w:667,h:375,px:2,wallet:[10,322,106,44],logo:[251,36,166,77],s:.8,cx:333.5,bottom:350,foot:219,pet:[333.5,.84],board:[142,246,64],grid:[12,88,54,68,3],cx0:346,win:66}
 :{w:W,h:H,px:3,wallet:[16,674,188,78],logo:[476,0,502,234],s:1.675,cx:727,bottom:714,foot:458,pet:[727,1.65],board:[294,453,156],grid:[26,186,92,102,4]}}
function sign(X,Y,w,h){const[x,y,W0]=RECT.Sign,k=w/W0,n=40;c.imageSmoothingEnabled=true;for(const[a,b]of[[116,24],[467,25]])for(let v=Y-n*k;v>-n*k;v-=n*k)c.drawImage(home,x+a,y+1,b,n,X+a*k,v,b*k,n*k+.6);src('Sign')(X,Y,w,h)}
// How far a rank's wings stick out past its board, in cells: the board keeps that much room to the screen's edge.
const reaches=new Map();function reach(r,w,h,px){const k=[r,w,h,px].join();if(!reaches.has(k)){const a=rankBoard(r,Math.round(w/px),Math.round(h/px),{big:px===3});let n=0;for(let y=0;y<a.H;y++)for(let x=a.w+M;x<a.W;x++)if(a.p[y*a.W+x])n=Math.max(n,x-a.w-M+1);reaches.set(k,n)}return reaches.get(k)}
const dskin='#121215',ring=(x,y,w,h,f=dskin,a=.92)=>{c.globalAlpha=a;c.fillStyle=f;c.beginPath();c.roundRect(x,y,w,h,Math.min(w,h)/2);c.fill();c.globalAlpha=1};
const pen=(p,w=1.6,col='#f7f7f8')=>{c.strokeStyle=col;c.lineWidth=w;c.lineCap=c.lineJoin='round';c.stroke(new Path2D(p))};
function roblox(){ // stand-ins for the buttons Roblox draws itself
 ring(16,12,44,44);c.save();c.translate(38,34);c.rotate(.26);c.fillStyle='#d9d9de';c.fillRect(-8,-8,16,16);c.fillStyle=dskin;c.fillRect(-2.6,-2.6,5.2,5.2);c.restore();
 ring(68,12,140,44);pen('M84 28h21M84 34h21M84 40h21M128 25.500h21v14h-7l-3.500 4.500-3.500-4.500h-7zM134 31h9M135 34.500h6');pen('M177 27a4 4 0 0 1 8 0v7a4 4 0 0 1-8 0zM174 34a7 7 0 0 0 14 0M181 41v4M177 45h8');pen('M172 43l18-18',2,'#d8545c');
}
const GEARS=['.....hhh.....','..h..hhh..h..','.hhhhhhhhhhh.','..hhhhhhhhh..','..hhhhhhhhh..','hhhhh...hhhhh','ggggg...ggggg','ggggg...ggggg','..ggggggggg..','..ggggggggg..','.ggggggggggg.','..g..ggg..g..','.....ddd.....'];
const GP={h:'#c9dcf2',g:'#8fb0d6',d:'#6689b5'};
function topButtons(){const on=S.hover==='gear',open=S.view==='settings';ring(216,12,44,44,open?'#3c3f4a':on?'#2a2b33':dskin,on||open?1:.92);spr('tg',GEARS,GP,225,21,2);hit('gear',216,12,44,44,()=>set(open?'lobby':'settings'));if(on&&S.dev==='pc'){ring(191,62,94,27);txt('SETTINGS',238,75,14,{out:0,c:'#f7f7f8'})}}

// ---- Shop and Market: small pictures with the name under them, 22 cells wide, stacked on the left so more can join
const LINE='#1c0e08',KEYS={shop:'SHOP',market:'MARKET'};
const BAG=['....wwwww....','...ww...ww...','...w.....w...','hhhwhhhhhwhhh','pppwpppppwppp','ppppppppppppd','ppppyypyypppd','ppppyyyyypppd','pppppyyyppppd','ppppppyppppdd','ddddddddddddd'];
const SWAP=['.......tt....','.......tttt..','ttttttttttttt','TTTTTTTTTTTT.','.......TTT...','.......T.....','.....y.......','...yyy.......','.yyyyyyyyyyyy','yyyyyyyyyyyyy','..YYYY.......','....YY.......'];
const IC={w:'#fff3dc',h:'#ff94ae',p:'#ff4d78',d:'#d02a55',y:'#ffd24d',Y:'#e39c3c',t:'#4fe0d5',T:'#1fa89f'},ICX={w:'#8d97ab',h:'#717c92',p:'#5b667e',d:'#48536b',y:'#8d97ab',Y:'#717c92',t:'#8d97ab',T:'#717c92'};
const pic=(a,rows,x,y,shut,line=LINE)=>{const m=new Map(),q=shut?ICX:IC;if(!line)return rows.forEach((r,j)=>[...r].forEach((k,i)=>{if(k!=='.')a.set(x+i,y+j,q[k])}));rows.forEach((r,j)=>[...r].forEach((k,i)=>{if(k!=='.')m.set((x+i)+','+(y+j),q[k])}));a.blob(m,line)};
const RIM={shop:['#ff94ae','#ff4d78','#b81f4c'],market:['#7fe6dc','#23b9b0','#0f635e'],shut:['#56637e','#3b4760','#222c40']};
const DRAW={
 // a pet peeking out of a shopping bag, and out of a trading box
 pets(k,x,y,px,shut,more){const q=RIM[shut||more?'shut':k];if(!shut&&!more)pm(k==='shop'?'Capybara':'SkyFrog',x+11*px,y+7*px,px);
  put(['pet',k,shut,more,px].join(),()=>{const a=new Art(22,22);a.oct(2,10,18,12,1,LINE);a.rect(3,11,16,10,(i,j)=>j<2?q[0]:j>7?q[2]:q[1]);if(more)return a;const c=shut?'#8d97ab':'#fff3dc';
   if(k==='shop')['.yy.yy.','yyyyyyy','.yyyyy.','..yyy..','...y...'].forEach((r,v)=>[...r].forEach((z,u)=>{if(z==='y')a.set(8+u-1,13+v,shut?c:'#ffd24d')}));
   else['...c.c....','.c.c.c.c..','.c.....c..','...ccc....','..ccccc...','..cc.cc...'].forEach((r,v)=>[...r].forEach((z,u)=>{if(z==='c')a.set(6+u,13+v,c)}));return a},x,y,px)},
 // plain dark squares with a coloured edge, like the other buttons in the game
 tiles(k,x,y,px,shut,more){const q=RIM[shut||more?'shut':k];put(['tl',k,shut,more,px].join(),()=>{const a=new Art(22,22);a.oct(0,0,22,22,2,LINE);a.oct(1,1,20,20,1,(i,j)=>j===0?q[0]:j>=17?q[2]:i===0||i===19?q[1]:j===16?q[1]:'#141d31');if(!more)pic(a,k==='shop'?BAG:SWAP,4,k==='shop'?4:4,shut,'#070b14');return a},x,y,px)},
 // a little cloud with the picture on it
 clouds(k,x,y,px,shut,more){put(['cl',k,shut,more,px].join(),()=>{const a=new Art(24,22),m=new Map(),q=shut||more?['#56637e','#465270','#343e57']:['#ffffff','#eaf4ff','#b9d3ee'];for(const[u,v,r]of[[6,13,5.4],[17,13,5.6],[11,8,6.6],[12,14,5.6]])for(let i=0;i<24;i++)for(let j=0;j<22;j++)if((i-u)**2+(j-v)**2<r*r&&j<19)m.set(i+','+j,0);for(const z of m.keys()){const[i,j]=z.split(',').map(Number);m.set(z,!m.has(i+','+(j-1))||!m.has(i+','+(j-2))?q[0]:j>16||!m.has(i+','+(j+2))?q[2]:q[1])}a.blob(m,LINE);if(!more)k==='shop'?pic(a,BAG,5,5,shut):pic(a,SWAP,5,5,shut,null);return a},x-px,y,px)}};
function stands(L,px){const[x0,y0,pw,ph,rows]=L.grid,sh=S.fresh,big=px===3,list=['shop','market',...(S.more==='yes'?[1,2,3,4]:[])];
 list.forEach((k,n)=>{const x=x0+Math.floor(n/rows)*pw,y=y0+n%rows*ph,w=22*px,h=22*px,more=typeof k==='number',cx=x+w/2;
  if(more){c.globalAlpha=.6;DRAW[S.stand]('m',x,y,px,false,true);c.globalAlpha=1;return}
  lift(k,x,y,w,h+7*px,()=>{DRAW[S.stand](k,x,y,px,sh);txt(KEYS[k],cx,y+h+(big?12:8),big?17:12,{c:sh?'#aeb8ca':'#fffaf0'});if(sh)padlock(x+w-4*px,y+h-5*px,big?2.4:1.6);
   if(k==='market'&&mail&&S.set.trade&&!sh){const s=9*px,u=x+w-6*px,v=y-2*px;put('dot'+px,()=>{const a=new Art(9,9);a.oct(0,0,9,9,2,LINE);a.oct(1,1,7,7,1,(i,j)=>j<1?'#ff94ae':'#ff3b5f');return a},u,v,px);txt('1',u+s/2,v+s/2-.5,big?17:11.5,{out:0,c:'#fff'})}});
  hit(k,x-2,y,w+4,h+(big?22:15),()=>{if(sh)S.nudge={say:'THE '+KEYS[k],at:clock}})})}

// Upright phones: a small Ranked board beside the Shop and the Market.
function rankCard(r,x,y,w,h,px,lock){const R=RANKS[r],cx=x+w/2,pw=102,ph=28,py=y-10;RB(r,x,y,w,h,{big:false},px);top_(r,cx,py+px*2,px);RB(r,cx-pw/2,py,pw,ph,{t:3,s:4,deco:0},px);txt('RANKED',cx,py+ph/2-1,12,{arc:1,out:0,c:lock?'#aeb8ca':R.c});
 badge(r,cx,y+50,1,lock?.45:1);if(lock)padlock(cx,y+52,2);txt(lock?'LOCKED':R.name+(r===7||r===0?'':' II'),cx,y+88,12,{arc:1,out:0,c:lock?'#aeb8ca':R.c,max:w-44});
 const bw=w-36,X=cx-bw/2;if(lock){P('forest',X,y+98,bw,44,{deco:0},px);txt('FIND MATCH',cx,y+119,13,{out:0,c:'#7f8aa3'})}else rbtn(r,X,y+98,bw,44,'FIND MATCH',px,13)}
function lobby2(){const L=lay2(),px=L.px,t=clock,m=px===3,fr=S.fresh;
 if(S.dev==='tall')c.drawImage(bg,492,0,430,H,0,0,L.w,L.h);else c.drawImage(bg,0,m?0:40,W,m?H:724,0,0,L.w,L.h);
 for(let i=0;i<22;i++){const T=still?2:t,x=(i*173.7)%L.w+Math.sin(T*.5+i)*20,y=(i*89.3)%(L.h*.6)+Math.cos(T*.4+i*2)*16;c.globalAlpha=.2+.5*Math.max(0,Math.sin(T*1.7+i*2.1));c.fillStyle=i%2?'#f6ff9a':'#c9f26a';c.fillRect(Math.round(x),Math.round(y),px,px)}c.globalAlpha=1;
 if(S.view==='lobby')sign(...L.logo);
 {const[x,y,w,h]=L.wallet;src('Balance')(x,y,w,h);txt(fr?'0':'12,480',x+w*.62,y+h*.47,m?22:15,{out:0,c:CREAM})}
 {const[w,h,y]=L.board,x=L.w-w-(m?14:7)-reach(fr?0:S.rank,w,h,px)*px;lift('ranked',x,y,w,h,()=>S.dev==='tall'?rankCard(fr?0:S.rank,x,y,w,h,px,fr):rankPanel(fr?0:S.rank,x,y,w,h,px,{lock:fr,by:m?0:66,bh:m?0:42}));hit('ranked',x,y-12,w,h+12,()=>fr?S.nudge={say:'RANKED',at:clock}:0)}
 stands(L,px);
 const[pcx,z]=L.pet,foot=L.foot-(fr?m?22:S.dev==='tall'?16:3:0),rk=fr&&!still?(u=>u<.7?Math.sin(u*26)*2.5*(1-u/.7):0)(t%7):0;c.save();c.translate(pcx,foot+(still?0:Math.sin(t*1.9)*4*z));c.scale(z,z);c.translate(0,-FOOT);{const r=FOOT-(fr?EY+2:0),s=rk*Math.PI/180;balloonSet(t,FOOT-r*Math.cos(s),0,r*Math.sin(s));c.translate(0,FOOT);c.rotate(s);c.translate(0,-FOOT);fr?egg(0,{}):capybara(t)}c.restore();
 const s=L.s,X=L.cx-149*s,Y=L.bottom-128*s;src('Dock')(X-49*s,Y-19*s,370*s,173*s);
 ['Daily','Classic'].forEach((k,i)=>{const w=143*s,x=X+i*155*s,shut=fr&&k==='Daily';lift(k,x,Y,w,44*s,()=>{c.imageSmoothingEnabled=true;c.drawImage(wide(k+(S.mode===k?'On':''),286),x,Y,w,44*s);if(shut){c.fillStyle='rgba(10,14,22,.62)';c.fillRect(x+9*s,Y+6*s,w-18*s,31*s);padlock(x+w-24*s,Y+21*s,m?3:1.5)}});hit(k,x,Y,w,44*s,()=>shut?S.nudge={say:'THE DAILY',at:clock}:S.mode=k)});
 lift('begin',X,Y+45*s,298*s,44*s,()=>src('Begin')(X,Y+45*s,298*s,44*s));hit('begin',X,Y+45*s,298*s,44*s,()=>set('setup'));
 lift('multi',X,Y+89*s,298*s,40*s,()=>src('Multi')(X,Y+89*s,298*s,40*s));hit('multi',X,Y+89*s,298*s,40*s,()=>{});
 if(fr){const n=S.nudge&&clock-S.nudge.at<1.9?'HATCH TO OPEN '+S.nudge.say:null,w=m?330:190,tall=S.dev==='tall',h=m?48:tall?24:28,sx=L.cx,sy=tall?L.foot-15:Y-h-1;P('forest',sx-w/2,sy,w,h,{deco:1,seed:3},px);txt(n||'3 GAMES TO HATCH',sx,sy+h/2-1,m?15:11,{arc:1,out:0,c:n?'#ffd24d':'#ffe9b8',max:w-30})}
 if(S.view==='lobby')topRow()}
const topRow=()=>{if(S.plan==='new'){const L=lay();roblox();topButtons()}};

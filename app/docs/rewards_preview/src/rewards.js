// ==== the 3 dots menu, the Rewards window, the sliders and the squares with their names inside ====
const RP={y:'#ffd24d',h:'#fff3b0',o:'#d98f24',w:'#fff3dc',r:'#ff5a5f',R:'#c22f45',g:'#c3ccdc',G:'#7f8aa3',n:'#26334d',c:'#5ce1e6',C:'#2fa7b4',p:'#ff7eac',P:'#c92c66',e:'#7ecb45',E:'#4b8f2a',s:'#e3c79a',q:'#a8651a'};
const PX={
 gift:['..yy...yy..','.y..y.y..y.','..yyyyyyy..','rrrrryrrrrr','RRRRRoRRRRR','.rrrryrrrr.','.rrrryrrrr.','.rrrryrrrr.','.RRRRoRRRR.','.RRRRoRRRR.'],
 swap:['.......cc....','.......cccc..','ccccccccccccc','CCCCCCCCCCCC.','.......CCC...','.....y.......','...yyy.......','.yyyyyyyyyyyy','yyyyyyyyyyyyy','..oooo.......'],
 clock:['...ooooo...','.oowwwwwoo.','.owwwnwwwo.','owwwwnwwwwo','owwwwnwwwwo','owwwwnnnwwo','owwwwwwwwwo','owwwwwwwwwo','.owwwwwwwo.','.oowwwwwoo.','...ooooo...'],
 cal:['..g.....g..','rrgrrrrrgrr','rrrrrrrrrrr','RRRRRRRRRRR','wwwwwwwwwww','wnnwnnwnnww','wwwwwwwwwww','wnnwnnwrrww','wwwwwwwrrww','sssssssssss'],
 folk:['..cc...pp..','.cccc.pppp.','.cccc.pppp.','..cc...pp..','...........','cccccpppppp','cccccpppppp','cccccpppppp','CCCCCPPPPPP'],
 feather:['..........yy.','........yyyhy','.......yyyhqy','......yyyhqyo','....yyyyhqyo.','...yyyyhqyyo.','...yyyhqyo...','..yyyhqyyyo..','..yyhqyyo....','..yhqyyo.....','..hqoo.......','.qq..........','q............'],
 bulb:['..yyyyy..','.yhhyyyo.','yhhyyyyyo','yhyyyyyyo','yyyyyyyoo','.yyyyyoo.','..yyyoo..','..ggggg..','..GGGGG..','...ggg...'],
 skip:['c....c....cc','cc...cc...cc','ccc..ccc..cc','cccc.cccc.cc','CCCC.CCCC.CC','CCC..CCC..CC','CC...CC...CC','C....C....CC'],
 egg:['....www....','..wwwwwww..','.wwhhwwwws.','.whhwwwyys.','wwwwwwwyyss','wwyywwwwwss','wwyywwwwwss','wwwwwwwwwss','wwwwwyywwss','.wwwwyywss.','.wwwwwwsss.','..ssssss...'],
 check:['........ee','.......eee','ee....eee.','eee..eee..','.eeeeee...','..eeee....','...EE.....'],
 cross:['ww.....ww','www...www','.www.www.','..wwwww..','...www...','..wwwww..','.www.www.','www...www','ww.....ww'],
 thumb:['....yy....','....yyy...','...yyyy...','cc.yyyyyyy','cc.yyyyyyy','cc.yyyyyy.','cc.yyyyyy.','CC.ooooo..'],
 star:['.....y.....','....yyy....','....yyy....','yyyyyyyyyyy','.yyyyyyyyy.','..yyyyyyy..','..yyyyyyy..','.yyyyoyyyy.','.yyo...oyy.','.o.......o.'],
 note:['...cccccc','...cccccc','...C....C','...C....C','...C....C','.ccc..ccc','cccc.cccc','.CC...CC.'],
 horn:['....w....c.','...ww.c...c','wwwww..c..c','wwwww..c..c','wwwww..c..c','...ww.c...c','....w....c.'],
 plus:['..nn..','..nn..','nnnnnn','nnnnnn','..nn..','..nn..'],
};
// a small picture with its middle at (x, y); line: the colour of its one-cell outline, or none
const pix=(k,x,y,cell,line='#0b1120',a=1)=>{const r=PX[k],w=r[0].length,h=r.length;c.globalAlpha=a;put(['px',k,cell,line].join(),()=>{const A=new Art(w,h);r.forEach((l,j)=>{if(l.length!==w)throw Error(k+' row '+j)});if(line){const m=new Map();r.forEach((l,j)=>[...l].forEach((q,i)=>{if(q!=='.')m.set(i+','+j,RP[q])}));A.blob(m,line)}else A.sprite(r,0,0,RP);return A},Math.round(x-w*cell/2),Math.round(y-h*cell/2),cell);c.globalAlpha=1};

// ---- what the player has. The preview starts 5 minutes 20 into a day.
const DAY7=[['1,000','feather',1],['2,000','feather',2],['3 HINTS','bulb',1],['4,000','feather',2],['5,000','feather',3],['3 SKIPS','skip',1],['7,000 + EGG','egg',1]];
const PLAY=[[1,250],[3,500],[5,'1 HINT'],[8,750],[12,1000],[16,'1 SKIP'],[20,1500],[25,'2 HINTS'],[30,2000],[40,'2 SKIPS'],[50,3000],[60,5000]];
let had,got,feathers,shown,ups,joined,commDone,friends=0,born=0,rebase=true;
function fill(){had=new Set([0]);got=1;feathers=shown=12480;ups=[];joined=commDone=false;friends=0;rebase=true;mail=true}fill();if(q.get('after')){had=new Set([0,1,2]);got=2;joined=commDone=true;S.fav=true;S.set.music=0;S.set.sfx=.05;S.set.trade=false;friends=2}
const fmt=n=>Math.round(n).toLocaleString('en-US'),money=()=>{if(shown!==feathers){shown+=(feathers-shown)*.14;if(Math.abs(feathers-shown)<4)shown=feathers}return fmt(still?feathers:shown)};
const played=()=>{if(rebase){born=clock;rebase=false}return 320+clock-born},ready=i=>!had.has(i)&&played()>=PLAY[i][0]*60;
const open_=()=>PLAY.filter((_,i)=>ready(i)).length,dayReady=()=>got===1,marks=()=>({playtime:open_(),daily:dayReady()?1:0,community:commDone?0:1});
const waiting=()=>open_()+(dayReady()?1:0)+(commDone?0:1),asks=()=>mail&&S.set.trade?1:0;
const pay=(v,x,y)=>{const n=typeof v==='number'?v:0;feathers+=n;ups.push({t:n?'+'+fmt(n):v,x,y,at:clock})};
const mmss=s=>{s=Math.max(0,Math.ceil(s));return(s/60|0)+':'+String(s%60).padStart(2,'0')};

// ---- the 3 dots, in Roblox's own top row
const RED='#e5383b';
const count=(n,x,y,r=9.5)=>{if(!n)return;c.fillStyle='#121215';c.beginPath();c.arc(x,y,r+1.5,0,7);c.fill();c.fillStyle=RED;c.beginPath();c.arc(x,y,r,0,7);c.fill();txt(n,x,y+.5,r*1.42,{out:0,c:'#fff'})};
let grow=0;
function topButtons(){const on=S.hover==='gear',op=S.view==='settings';ring(216,12,44,44,op?'#3c3f4a':on?'#2a2b33':dskin,on||op?1:.92);spr('tg',GEARS,GP,225,21,2);hit('gear',216,12,44,44,()=>{S.menu=false;set(op?'lobby':'settings')});if(on&&S.dev==='pc'){ring(191,62,94,27);txt('SETTINGS',238,75,14,{out:0,c:'#f7f7f8'})}
 if(S.fresh)return;const L=lay(),R=L.w-16,X=R-44,want=S.menu?1:0;grow=freeze!==null||still?want:grow+(want-grow)*.3;if(Math.abs(want-grow)<.01)grow=want;
 const go={rewards(){S.menu=false;S.tab=open_()?'playtime':dayReady()?'daily':commDone?'playtime':'community';set('rewards')},trade(){S.menu=false;set('market')}},say=[['rewards','REWARDS','gift',waiting()],['trade','TRADING','swap',asks()]];
 if(S.dev==='tall'){ // no room beside the gear: the menu drops down
  if(grow>0){const w=150,h=8+2*46,k=grow;c.save();c.beginPath();c.rect(R-w-8,58,w+20,(h+14)*k);c.clip();c.globalAlpha=.97;c.fillStyle=dskin;c.beginPath();c.roundRect(R-w,62,w,h,22);c.fill();c.globalAlpha=1;
   say.forEach(([key,label,ic,n],i)=>{const y=66+i*46;if(S.hover==='m'+key){c.fillStyle='#2a2b33';c.beginPath();c.roundRect(R-w+4,y,w-8,46,19);c.fill()}pix(ic,R-w+27,y+23,2,null);txt(label,R-w+46,y+23.500,15,{al:'left',out:0,c:'#f7f7f8'});count(n,R-19,y+23);if(grow>.6)hit('m'+key,R-w,y,w,46,go[key])});c.restore()}}
 else if(grow>0){const m=S.dev==='pc',size=m?17:14,pad=m?16:11;c.font='800 '+size+'px Builder';const ws=say.map(([,l])=>pad*2+26+8+c.measureText(l).width+(m?6:3)),full=44+ws[0]+ws[1]+6,w=44+(full-44)*grow,x=R-w;
  ring(x,12,w,44,dskin,.95);c.save();c.beginPath();c.roundRect(x,4,w-44,54,20);c.clip();let u=R-full+4;
  say.forEach(([key,label,ic,n],i)=>{if(S.hover==='m'+key){c.fillStyle='#2a2b33';c.beginPath();c.roundRect(u,16,ws[i],36,18);c.fill()}pix(ic,u+pad+13,34,2,null);txt(label,u+pad+34,34.500,size,{al:'left',out:0,c:'#f7f7f8'});count(n,u+ws[i]-(m?8:6),19,m?9.5:8.5);if(grow>.8)hit('m'+key,u,12,ws[i],44,go[key]);u+=ws[i]});c.restore()}
 const hv=S.hover==='dots';ring(X,12,44,44,S.menu?'#3c3f4a':hv?'#2a2b33':dskin,S.menu||hv?1:.92);
 if(S.menu)pix('cross',X+22,34,2,null);else{c.fillStyle='#e6edf8';for(let i=0;i<3;i++)c.fillRect(X+12+i*8,32,4,4);count(waiting()+asks(),X+39,18)}
 hit('dots',X,12,44,44,()=>{S.menu=!S.menu;S.view='lobby'})}

// ---- Shop and Market: the name is inside the square, on its coloured foot
const SQ=27,FOOT_=9;
function squareArt(k,shut){const a=new Art(SQ,SQ),q=RIM[shut?'shut':k];a.oct(0,0,SQ,SQ,2,LINE);a.oct(1,1,SQ-2,SQ-2,1,(i,j)=>j===0?q[0]:j>=SQ-5?q[2]:q[1]);a.rect(2,2,SQ-4,SQ-FOOT_-5,'#141d31');a.rect(2,SQ-FOOT_-3,SQ-4,1,q[2]);pic(a,k==='shop'?BAG:SWAP,7,3,shut,'#070b14');return a}
const tidy=()=>S.dev!=='pc'&&S.view!=='lobby';
function stands(L,px){if(tidy())return;const[x0,y0]=L.grid,sh=S.fresh,big=px===3,list=S.where==='both'?['shop','market']:['shop'],w=SQ*px,step=w+(big?15:8);
 list.forEach((k,n)=>{const x=x0,y=y0+n*step;lift(k,x,y,w,w,()=>{put(['sq',k,sh,px].join(),()=>squareArt(k,sh),x,y,px);txt(KEYS[k],x+w/2,y+(SQ-6.6)*px,big?16.5:11.5,{c:sh?'#aeb8ca':'#fffaf0',max:w-4*px,lw:big?5:3.5});if(sh)padlock(x+w-4*px,y+3*px,big?2.4:1.6);if(k==='market'&&!sh)markDot(asks(),x+w-6*px,y-2*px,px)});
  hit(k,x-2,y-2,w+4,w+4,()=>{if(sh)S.nudge={say:'THE '+KEYS[k],at:clock};else if(k==='market')set('market')})});
 if(S.boost==='on'&&!sh)boost(L,px)}
const markDot=(n,x,y,px,t)=>{if(!n)return;const s=9*px;put('dot'+px,()=>{const a=new Art(9,9);a.oct(0,0,9,9,2,LINE);a.oct(1,1,7,7,1,(i,j)=>j<1?'#ff94ae':'#ff3b5f');return a},x,y,px);txt(t||n,x+s/2,y+s/2-.5,px===3?17:11.5,{out:0,c:'#fff'})};

// ---- the friend boost, by the feathers
function boost(L,px){const big=px===3,tall=S.dev==='tall',[wx,wy,ww]=L.wallet,w=big?180:102,h=big?48:36,x=tall?wx+ww+8:wx+(big?5:2),y=tall?wy+4:wy-h-(big?4:3),b=h;
 lift('boost',x,y,w,h,()=>{put(['fb',w,h,px].join(),()=>{const W=Math.round(w/px),H=Math.round(h/px),B=Math.round(b/px),a=flat(W,H,'navy');a.rect(W-B-1,1,1,H-2,KO);a.rect(W-B,1,B-1,H-2,(i,j)=>FACES.gold[j===0?0:j>=H-5?2:1]);for(const[u,v]of[[W-2,1],[W-2,H-2]])a.set(u,v,KO);return a},x,y,px);
  pix('folk',x+(big?27:18),y+h/2-px,2,null);const t='+'+friends*10+'%';if(big){txt('FRIENDS',x+51,y+14,12.5,{al:'left',out:0,c:'#b9c3d6'});txt(t,x+51,y+31,17,{al:'left',out:0,c:friends?'#8df0a0':CREAM})}else txt(t,x+33,y+h/2-1,13,{al:'left',out:0,c:friends?'#8df0a0':CREAM});pix('plus',x+w-b/2,y+h/2-px,big?3:2,null)});
 hit('boost',x,tall?y-4:y-(big?0:8),w,44,()=>friends=(friends+1)%4)}

// ---- the Rewards window
const TABS=[['playtime','PLAYTIME','clock','cyan'],['daily','DAILY','cal','gold'],['community','COMMUNITY','folk','coral']];
function tab(x,y,w,h,[k,label,ic,kind],px,side){const on=S.tab===k,big=px===3,ink=on&&kind!=='coral'?'#13202e':'#fffaf0',n=marks()[k];lift('tab'+k,x,y,w,h,()=>{btn('forest',x,y,w,h,on?kind:'navy','',null,{},px);if(big){pix(ic,x+33,y+h/2-3,3);txt(label,x+60,y+h/2-1.500,label.length>8?16:18,{al:'left',out:0,c:ink})}else{pix(ic,x+w/2,y+18,2);txt(label,x+w/2,y+h-13,label.length>8?11.5:12,{out:0,c:ink})}markDot(n,x+w-(big?18:12),y-(big?9:6),px,k==='playtime'?null:'!')});hit('tab'+k,x,y,w,h,()=>S.tab=k)}
function frameOf(){const L=lay(),d=S.dev,m=d==='pc',px=L.px,o=d==='pc'?{x:472,y:138,w:693,h:519,tx:289,ty:198,tw:168,th:66,tg:14}:d==='phone'?{x:104,y:78,w:450,h:292,tx:12,ty:104,tw:86,th:54,tg:8}:{x:7,y:92,w:362,h:552};return{...o,L,m,px,d}}
function closeX(f,go){const s=f.m?51:44,x=f.x+f.w-s+(f.m?3:0),y=f.y-(f.m?15:14);lift('x',x,y,s,s,()=>{btn('forest',x,y,s,s,'red','',null,{},f.px);pix('cross',x+s/2,y+s/2-f.px,f.m?3:2,null)});hit('x',x-3,y-3,s+6,s+6,go)}
function head(f,title,colour){const{x,y,w,px,m}=f,X=x+w/2-(m?0:f.d==='tall'?16:14),pw=m?378:f.d==='tall'?232:238,ph=m?60:36;P('forest',X-pw/2,y-ph*.45,pw,ph,{deco:0},px);txt(title,X,y-ph*.45+ph/2-1,m?23:13,{arc:1,out:0,c:colour,max:pw-24})}
function rewards(){dim(.55);hits=[];const f=frameOf(),{x,y,w,h,px,m,d}=f;for(const X of[x+w*.2,x+w*.8])hang('forest',X-7,-9,y+6,px);B('forest',x,y,w,h,{seed:2,small:!m,keepRight:m?20:26},px);
 const T=TABS.find(t=>t[0]===S.tab);head(f,{playtime:'PLAYTIME REWARDS',daily:'DAILY REWARDS',community:'COMMUNITY REWARD'}[S.tab],{playtime:'#5ce1e6',daily:GO,community:'#ff9fc0'}[S.tab]);closeX(f,()=>set('lobby'));
 const X=x+(m?45:28),RW=w-(m?90:56);let Y=y+(m?54:30);if(d==='tall'){const tw=Math.floor((RW-12)/3);TABS.forEach((t,i)=>tab(X+i*(tw+6),Y+4,tw,54,t,px));Y+=72}else TABS.forEach((t,i)=>tab(f.tx,f.ty+i*(f.th+f.tg),f.tw,f.th,t,px));
 ({playtime:playtime,daily:daily,community:community})[S.tab](f,X,Y,RW,y+h-(m?33:22)-Y);
 if(m){const[a,b,ww,hh]=f.L.wallet;src('Balance')(a,b,ww,hh);txt(money(),a+ww*.62,b+hh*.47,22,{out:0,c:CREAM})}
 ups=ups.filter(u=>clock-u.at<1.1&&clock>=u.at);for(const u of ups){const q=still?0:(clock-u.at)/1.1;c.globalAlpha=q<.6?1:1-(q-.6)/.4;txt(u.t,u.x,u.y-q*(m?42:24),m?26:16,{c:'#8df0a0'});c.globalAlpha=1}}
// One reward: what it is on top, a picture, and when. state: got, ready or wait.
function prize(key,x,y,w,h,state,top,ic,n,low,px,go,o={}){const big=px===3,done=state==='got',yes=state==='ready',rim=done?'#2c3850':yes?'#7ecb45':o.rim||'#3d4d6e';
 lift(yes?key:'-',x,y,w,h,()=>{put(['pz',w,h,px,rim,state].join(),()=>{const W=Math.round(w/px),H=Math.round(h/px),a=new Art(W,H);a.oct(0,0,W,H,1,'#0a0f19');a.oct(1,1,W-2,H-2,1,rim);a.oct(2,2,W-4,H-4,0,(i,j)=>yes?(j===0?'#6fb046':'#2f6a2b'):done?'#111a2b':j===0?'#2b3956':'#1b2742');return a},x,y,px);
  const cx=x+w/2,mid=y+h/2+(o.dy||0),k=o.cell||px,a=done?.3:1,mk=(dx,dy)=>pix(ic,cx+dx,mid+dy,k,'#0b1120',a);
  const thin=h<60;if(thin&&!done){pix(ic,x+20,y+h/2-1,2);const tx=x+40,tw=w-45;txt(top,tx,y+h*.33,12.5,{al:'left',out:0,c:yes?'#ffffff':o.ink||CREAM,max:tw});txt(low,tx,y+h*.68,12,{al:'left',out:0,c:yes?'#d8ffb8':'#b9c3d6',max:tw});return}
  if(done);else if(n===1)mk(0,0);else if(n===2){mk(-3.5*k,1*k);mk(3.5*k,-1*k)}else{mk(-6*k,1*k);mk(6*k,1*k);mk(0,-1*k)}
  const ts=o.size||(big?18:12.5);if(thin){pix('check',cx,y+h/2-1,3);return}txt(top,cx,y+(o.top||(big?19:12)),ts,{out:0,c:done?'#7f8aa3':yes?'#ffffff':o.ink||CREAM,max:w-px*6});
  if(done)pix('check',cx,mid,big?4:3);else txt(low,cx,y+h-(o.low||(big?19:12)),big?16:12,{out:0,c:yes?'#d8ffb8':'#b9c3d6',max:w-px*6})});if(yes)hit(key,x,y,w,h,go)}
function foot(f,X,RW,label,kind,go,say){const{m,px,y,h}=f,bh=m?60:44,by=y+h-(m?96:68),bw=say?(m?246:f.d==='tall'?150:158):RW,bx=X+RW-bw;if(say)txt(say,X+(m?6:2),by+bh/2-1,m?17:12,{al:'left',out:0,w:800,c:'#b9c3d6',max:RW-bw-12});lift(go?'do':'-',bx,by,bw,bh,()=>btn('forest',bx,by,bw,bh,kind,label,null,{size:m?21:14},px));if(go)hit('do',bx,by,bw,bh,go)}
function playtime(f,X,Y,RW,room){const{m,px,d}=f,cols=d==='tall'?3:4,rows=12/cols,gap=m?9:6,W=Math.floor((RW-gap*(cols-1))/cols/px)*px,H=Math.floor((room-(m?81:56)-gap*(rows-1))/rows/px)*px,at=i=>[X+(i%cols)*(W+gap),Y+(i/cols|0)*(H+gap)];
 const take=i=>{const[a,b]=at(i);had.add(i);pay(PLAY[i][1],a+W/2,b+H/2)};
 PLAY.forEach(([min,v],i)=>{const[a,b]=at(i),num=typeof v==='number',ic=num?'feather':v.includes('HINT')?'bulb':'skip',n=num?(v<700?1:v<2000?2:3):v==='2 HINTS'?2:1;prize('p'+i,a,b,W,H,had.has(i)?'got':ready(i)?'ready':'wait',num?fmt(v):v,ic,n,ready(i)?'CLAIM':mmss(min*60-played()),px,()=>take(i),{cell:m?3:2,...(i===11?{rim:'#d98f24',ink:GO}:{})})});
 const n=open_();foot(f,X,RW,n?'CLAIM ALL ('+n+')':'KEEP PLAYING',n?'gold':'navy',n?()=>PLAY.forEach((_,i)=>ready(i)&&take(i)):null,'NEW ONES EVERY DAY')}
function daily(f,X,Y,RW,room){const{m,px,d}=f,tall=d==='tall',gap=m?9:6,H0=room-(m?81:56),cols=4,W=tall?Math.floor((RW-gap*2)/3/px)*px:Math.floor((RW-gap*3)/4/px)*px,rows=tall?3:2,H=Math.floor((H0-gap*(rows-1))/rows/px)*px;
 const box=i=>i<6?[X+(i%3)*(W+gap),Y+(i/3|0)*(H+gap),W,H]:tall?[X,Y+2*(H+gap),W*3+gap*2,H]:[X+3*(W+gap),Y,W,H*2+gap];
 const take=()=>{const[a,b,w,h]=box(1);got=2;pay(2000,a+w/2,b+h/2)};
 DAY7.forEach(([v,ic,n],i)=>{const[a,b,w,h]=box(i),st=i<got?'got':i===got&&dayReady()?'ready':'wait';prize('d'+i,a,b,w,h,st,'DAY '+(i+1),ic,n,v,px,take,i===6?{rim:'#c78bff',ink:'#e2c2ff',cell:m?8:tall?5:5,size:m?22:14,top:m?30:15,low:m?30:15}:{cell:m?4:3,dy:m?0:0})});
 const left=86400-((50400+clock)%86400),hh=left/3600|0,mm=(left/60|0)%60,ss=left%60|0,z=v=>String(v).padStart(2,'0');foot(f,X,RW,dayReady()?'CLAIM DAY 2':'NEXT IN '+hh+':'+z(mm)+':'+z(ss),dayReady()?'gold':'navy',dayReady()?take:null)}
function community(f,X,Y,RW,room){const{m,px,d}=f,tall=d==='tall',gap=m?15:8,W=tall?RW:Math.round(RW*.4/px)*px,H=tall?150:Math.floor((room-6)/px)*px;
 // what you get
 put(['cm',W,H,px].join(),()=>{const w=Math.round(W/px),h=Math.round(H/px),a=new Art(w,h);a.oct(0,0,w,h,1,'#0a0f19');a.oct(1,1,w-2,h-2,1,'#ff7eac');a.oct(2,2,w-4,h-4,0,(i,j)=>j===0?'#8c3560':j<h*.45?'#5a2147':'#481a3b');return a},X,Y,px);
 const cx=X+W/2,a=commDone?.35:1,q=m?6:tall?4:4;txt(commDone?'GIFT CLAIMED':'FREE GIFT',cx,Y+(m?30:tall?19:18),m?22:14,{out:0,c:'#ffd0e0'});
 if(commDone);else if(tall){pix('feather',cx-62,Y+70,q,'#0b1120',a);pix('bulb',cx+62,Y+70,q,'#0b1120',a);txt('5,000 FEATHERS',cx-62,Y+122,12.5,{out:0,c:GO,max:130});txt('3 HINTS',cx+62,Y+122,12.5,{out:0,c:'#fff0a0'})}
 else{const u=(H-(m?60:34))/2,y1=Y+(m?48:28);[['feather','5,000 FEATHERS',GO],['bulb','3 HINTS','#fff0a0']].forEach(([k,t,col],i)=>{const v=y1+i*u;pix(k,cx,v+u*.4,m?7:4,'#0b1120',a);txt(t,cx,v+u*.86,m?19:12.5,{out:0,c:col,max:W-px*8})})}
 if(commDone)pix('check',cx,Y+H*(tall?.56:.5),m?9:6);
 // how
 const rx=tall?X:X+W+gap,rw=tall?RW:RW-W-gap,rh=m?72:tall?52:46;let ry=tall?Y+H+10:Y;
 const line=(key,ic,t,say,kind,go,col)=>{W_('forest',rx,ry,rw,rh,col||null,px);pix(ic,rx+(m?39:22),ry+rh/2-px/2,m?3:2);const bw=say?(m?102:72):0,bh=m?51:tall?44:38;txt(t,rx+(m?69:40),ry+rh/2-1,m?18:12.5,{al:'left',out:0,c:CREAM,max:rw-bw-(m?84:50)});if(say==='ok')pix('check',rx+rw-(m?51:36),ry+rh/2-px/2,m?3:2);else if(say){const bx=rx+rw-bw-(m?10:4),by=ry+(rh-bh)/2;lift(key,bx,by,bw,bh,()=>btn('forest',bx,by,bw,bh,kind,say,null,{size:m?18:12.5},px));hit(key,bx,by,bw,bh,go)}ry+=rh+(m?9:5)};
 line('join','folk','JOIN OUR GROUP',joined?'ok':'JOIN','coral',()=>joined=true,joined?'#7ecb45':'#ff7eac');
 const ok=joined&&!commDone,bh=m?66:44;lift(ok?'gift':'-',rx,ry,rw,bh,()=>btn('forest',rx,ry,rw,bh,ok?'gold':'navy',commDone?'CLAIMED':joined?'CLAIM GIFT':'JOIN TO CLAIM',null,{size:m?22:14},px));if(ok)hit('gift',rx,ry,rw,bh,()=>{commDone=true;pay(5000,cx,Y+H/2)});if(tall)ry+=bh+20;else ry=Y+H-2*rh-(m?9:5)-(m?21:10);
 txt('LIKE THE GAME? HELP US GROW',rx+rw/2,ry,m?16:tall?12.5:11.5,{out:0,c:'#b9c3d6',max:rw});ry+=m?21:tall?14:10;
 line('like','thumb','GIVE IT A THUMBS UP',null);line('fav','star','ADD TO FAVOURITES',S.fav?'ok':'ADD','navy',()=>S.fav=true)}

// ---- Settings with the two sliders
const SET=[['music','MUSIC','note','bar'],['sfx','SFX','horn','bar'],['motion','REDUCE MOTION','cloud'],['trade','TRADE REQUESTS','people'],['help','HOW TO PLAY','help']];
let SLIDE=0;
function slider(k,x,y,w,px){const v=S.set[k],h=6*px,kw=6*px,kh=12*px,n=Math.round(w/px),fillw=Math.round((w-kw)*v/px)+3;put(['sb',n,fillw,v>0,px].join(),()=>{const a=new Art(n,6);a.oct(0,0,n,6,1,KO);a.rect(1,1,n-2,4,(i,j)=>j===0?'#070b14':'#0f1829');if(v>0)a.rect(1,1,fillw,4,(i,j)=>FACES.cyan[j===0?0:j===3?2:1]);return a},x,y-h/2,px);
 const X=x+Math.round((w-kw)*v/px)*px,on=S.hover==='drag'+k||held&&held.key==='drag'+k;put(['sk',on,px].join(),()=>{const a=new Art(6,12);a.oct(0,0,6,12,1,KO);a.rect(1,1,4,10,(i,j)=>j===0?'#ffffff':j>7?'#cdbf9c':on?'#ffffff':'#fff3dc');return a},X,y-kh/2,px);SLIDE=kw/2;hit('drag'+k,x,y-22,w,44,()=>{})}
function settings(){const d=S.dev,m=d==='pc',L=lay(),px=L.px,f={L,px,m,d,...(m?{x:417,y:132,w:620,h:516}:d==='phone'?{x:22,y:78,w:528,h:288}:{x:7,y:92,w:362,h:430})},{x,y,w,h}=f;dim(.5);hits=[];for(const X of[x+w*.2,x+w*.8])hang('forest',X-7,-9,y+6,px);B('forest',x,y,w,h,{seed:2,small:!m,keepRight:m?20:26},px);
 head({...f},'SETTINGS',GO);closeX(f,()=>set('lobby'));const X=x+(m?45:28),RW=w-(m?90:56),two=d==='phone',gap=m?9:8,cw=two?(RW-gap)/2:RW,rh=m?75:two?70:66,top=y+(m?51:32);
 SET.forEach(([k,label,ic,bar],i)=>{const wide=two&&i===4,cx=two&&!wide?X+(i%2)*(cw+gap):X,W=wide?RW:cw,Y=top+(two?i/2|0:i)*(rh+gap),v=S.set[k];W_('forest',cx,Y,W,rh,null,px);const mid=Y+rh/2-px/2,ty=bar&&!m?Y+20:mid,own=ic in PX;
  if(own)pix(ic,cx+(m?42:25),ty,m?3:2);else icon(ic,cx+(m?42:25),ty,m?3:2,'#fff3dc','#5ce1e6');txt(label,cx+(m?78:46),ty,m?20:13.5,{al:'left',out:0,c:CREAM,max:bar&&m?150:W-(bar?100:130)});
  if(bar){txt(Math.round(v*100)+'%',cx+W-(m?18:14),ty,m?19:13.5,{al:'right',out:0,c:v?'#8ff0f4':'#8f9bb2'});if(m)slider(k,cx+177,mid,264,px);else slider(k,cx+12,Y+rh-20,W-24,px);return}
  const bw=m?102:68,bh=m?54:44,bx=cx+W-bw-(m?12:8),by=Y+(rh-bh)/2,h_=k==='help';lift(k,bx,by,bw,bh,()=>btn('forest',bx,by,bw,bh,h_?'gold':v?'cyan':'navy',h_?'OPEN':v?'ON':'OFF',null,{size:m?19:13.5},px));hit(k,bx,by,bw,bh,()=>h_?0:S.set[k]=!v)})}

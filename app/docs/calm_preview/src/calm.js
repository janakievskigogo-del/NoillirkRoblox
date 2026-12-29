// The Plain buttons, picked by the user, and the solo climb window. Loaded inside the lobby preview's page.
const KO='#0b1120',FACES={navy:['#3a4968','#26334d','#1b2539'],cyan:['#b9f6f7','#5ce1e6','#2fa7b4'],gold:['#ffeaa0','#ffcf4a','#d8952a'],coral:['#ff9fc0','#ff4d8d','#c92c66'],red:['#ffa49a','#ef5548','#b02f2a'],green:['#c6f59a','#7ecb45','#4b8f2a']};
// One dark outline, one lit row on top, two shaded rows below. No grain.
function flat(w,h,kind,line=1){const a=new Art(w,h),f=FACES[kind]||FACES.navy;if(line)a.oct(0,0,w,h,2,KO);a.oct(1,1,w-2,h-2,1,(i,j)=>j===0?f[0]:j>=h-4?f[2]:f[1]);return a}
const dark=k=>k==='gold'||k==='cyan'||k==='green';
function btn(k,x,y,w,h,kind,label,ic,o={},cell=3){
 if(S.look==='now')return btnWood(k,x,y,w,h,kind,label,ic,o,cell);
 put(['fl',w,h,kind,cell].join(),()=>flat(Math.round(w/cell),Math.round(h/cell),kind),x,y,cell);
 const size=o.size||Math.min(24,h*.36),ink=dark(kind)?'#13202e':'#fffaf0';c.font='800 '+size+'px Builder';
 const tw=label?c.measureText(label).width:0,iw=ic?ICON[ic][0].length*(o.ic||cell):0,gap=label&&ic?size*.5:0,l=x+(w-tw-iw-gap)/2;
 if(ic)icon(ic,l+iw/2,y+h/2-cell/2,o.ic||cell,ink,dark(kind)?'#2f5a6a':'#ffd24d',dark(kind)?'#ffffff66':'#0006');
 if(label)txt(label,l+iw+gap,y+h/2-cell/2,size,{al:'left',c:ink,out:0})}

// ---- the solo climb window
const PICK={LENGTH:0,SCORING:0,TOPIC:0};let slid=0,slack=0;
const GROUPS=[['LENGTH',['7','10','15','20'],4],['SCORING',['CROWD','RARE'],2],['TOPIC',['All Topics','TikTok / Gen Z','Brainrot & Viral Memes','Roblox','Gaming & Streamers','Everyday & School','Food & Snacks','Animals','Movies & Cartoons','Sports'],2]];
function group(name,opts,per,x,y,w,px){const m=px===3,bh=m?51:36,gap=m?9:6,size=m?18:12.5,rows=Math.ceil(opts.length/per),tray=S.look==='tray';
 txt(name,x,y+(m?8:6),m?16:11,{al:'left',out:0,c:'#9aa6bd'});y+=m?24:16;
 const pad=tray?px*2:0,gx=tray?px:gap,gy=tray?px:gap,cw=Math.floor((w-pad*2-gx*(per-1))/per/px)*px,H=rows*bh+(rows-1)*gy+pad*2;
 if(tray)put(['tr',w,H,px].join(),()=>{const a=new Art(Math.round(w/px),Math.round(H/px));a.oct(0,0,a.w,a.h,2,'#31405c');a.oct(1,1,a.w-2,a.h-2,1,(i,j)=>j===0?'#070b14':'#0d1524');return a},x,y,px);
 opts.forEach((o,i)=>{const X=x+pad+(i%per)*(cw+gx),Y=y+pad+(i/per|0)*(bh+gy),on=PICK[name]===i,key=name+i,over=S.hover===key;
  if(!tray)btn('forest',X,Y,cw,bh,on?'cyan':'navy',o,null,{size},px);
  else{if(on||over)put(['ti',cw,bh,on,px].join(),()=>{const a=new Art(Math.round(cw/px),Math.round(bh/px));if(on)a.oct(0,0,a.w,a.h,1,(p,j)=>j===0?FACES.cyan[0]:j>=a.h-2?FACES.cyan[2]:FACES.cyan[1]);else a.oct(0,0,a.w,a.h,1,'#1b2740');return a},X,Y,px);
   txt(o,X+cw/2,Y+bh/2-(on?px/2:0),size,{out:0,c:on?'#13202e':over?'#fffaf0':'#c5cede',max:cw-px*6})}
  if(Y+bh>clipT&&Y<clipB)hit(key,X,Math.max(Y,clipT),cw,Math.min(Y+bh,clipB)-Math.max(Y,clipT),()=>PICK[name]=i)});
 return y+H}
let clipT=0,clipB=0;
function setup(){const m=!S.phone,{x,y,w,h,px}=windowFrame(m?630:430,m?636:316,'SOLO CLIMB'),X=x+(m?45:28),IW=w-(m?90:56),fh=m?57:38,fy=y+h-(m?90:55);
 clipT=y+(m?42:26);clipB=fy-(m?12:8);c.save();c.beginPath();c.rect(x,clipT,w,clipB-clipT);c.clip();
 const inW=IW-(m?15:10);let Y=clipT+(m?6:4)-slid;const top=Y;
 Y=group(...GROUPS[0],X,Y,inW,px)+(m?18:11);txt([7,10,15,20][PICK.LENGTH]+' prompts, no balloons lost. Running out of time scores 0.',X,Y,m?15:10.5,{al:'left',out:0,w:700,c:'#d7deea',max:inW});
 Y=group(...GROUPS[1],X,Y+(m?24:15),inW,px)+(m?18:11);txt('YOUR BEST: 12,480 m',X,Y,m?16:11,{al:'left',out:0,c:GO});
 Y=group(...GROUPS[2],X,Y+(m?24:15),inW,px)+(m?9:6);c.restore();
 const all=Y-top,view=clipB-clipT;slack=Math.max(0,all-view);slid=Math.min(slid,slack);
 if(slack){const sh=Math.round(view*view/all),sx=X+IW-px*2;c.fillStyle='#0d1524';c.fillRect(sx,clipT,px*2,view);c.fillStyle='#46567a';c.fillRect(sx,clipT+Math.round((view-sh)*slid/slack),px*2,sh)}
 const bw=(IW-(m?12:8))/2;for(const[k,l,kind,u]of[['cancel','CANCEL','navy',0],['start','START CLIMB','coral',1]]){const bx=X+u*(bw+(m?12:8));btn('forest',bx,fy,bw,fh,kind,l,null,{size:m?19:13},px);hit(k,bx,fy,bw,fh,()=>k==='cancel'?set('lobby'):0)}}
cv.addEventListener('wheel',e=>{if(S.view==='setup'){slid=Math.max(0,Math.min(slack,slid+e.deltaY*.5));e.preventDefault()}},{passive:false});

FACE.coral=['#ffd0e0','#ff7eac','#ff4d8d','#e03a78','#a82456'];

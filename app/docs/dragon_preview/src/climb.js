// The new climb. A plan is a list of legs (curves the head flies) joined by cloud pairs.
const VIEWS={pc:{w:1432,h:764,s:1.4,perch:[486,318],home:[716,330],right:1010,left:292,cy:345,cc:4.2,ys:[312,440],hud:1},wide:{w:667,h:375,s:.86,perch:[226,150],home:[333,170],right:492,left:122,cy:165,cc:2.35,ys:[128,222]},tall:{w:375,h:667,s:.8,perch:[150,262],home:[187,280],right:292,left:83,cy:250,cc:2.2,ys:[222,395],apart:128,big:1.04,first:1}};
const RISE=130; // how fast the sky slides down, px a second on a computer
function spline(P,a0,a1){ // clamped cubic through [t,x,y]; a0/a1 = velocity at the ends
 const n=P.length,out=[];for(const d of[1,2]){const h=[],m=new Array(n),A=[],B=[],C=[],R=[];for(let i=0;i<n-1;i++)h[i]=P[i+1][0]-P[i][0];
  B[0]=2*h[0];C[0]=h[0];R[0]=6*((P[1][d]-P[0][d])/h[0]-a0[d-1]);for(let i=1;i<n-1;i++){A[i]=h[i-1];B[i]=2*(h[i-1]+h[i]);C[i]=h[i];R[i]=6*((P[i+1][d]-P[i][d])/h[i]-(P[i][d]-P[i-1][d])/h[i-1])}
  A[n-1]=h[n-2];B[n-1]=2*h[n-2];R[n-1]=6*(a1[d-1]-(P[n-1][d]-P[n-2][d])/h[n-2]);for(let i=1;i<n;i++){const w=A[i]/B[i-1];B[i]-=w*C[i-1];R[i]-=w*R[i-1]}m[n-1]=R[n-1]/B[n-1];for(let i=n-2;i>=0;i--)m[i]=(R[i]-C[i]*m[i+1])/B[i];out.push({h,m})}
 return t=>{let i=0;while(i<n-2&&t>P[i+1][0])i++;return out.map(({h,m},k)=>{const d=k+1,a=(P[i+1][0]-t)/h[i],b=(t-P[i][0])/h[i];return a*P[i][d]+b*P[i+1][d]+((a**3-a)*m[i]+(b**3-b)*m[i+1])*h[i]*h[i]/6})}}
// ---- random clouds. One number (the seed) decides everything, so the same seed always gives the same climb.
const rng=a=>()=>{a=a+0x6D2B79F5|0;let t=Math.imul(a^a>>>15,1|a);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296};
// clouds always come in pairs on opposite sides: in on one, out on the other. Side, height, place, size and shape are random.
function pickClouds(V,trips,R){const X=x=>V.w/2+(x-716)*(V.right-V.left)/718,y=()=>mix(V.ys[0],V.ys[1],R()),x=side=>X(side>0?mix(900,1012,R()):mix(290,390,R())),out=[];
 let bag=[],side=R()<.62||V.first?1:-1,py=null;const shape=()=>{if(!bag.length)bag=SHAPES.map((_,i)=>i).sort(()=>R()-.5);return bag.pop()};
 for(let i=0;i<trips*2;i++){const s=i%2?-side:side;let h=V.apart&&!i?mix(mix(V.ys[0],V.ys[1],.45),V.ys[1],R()):y();const lo=V.ys[0],hi=V.ys[1],gap=(hi-lo)*.22;if(V.apart&&py!==null){const slid=py+(i%2?.92:1.05)*RISE*V.h/764;h=mix(lo,Math.max(lo,Math.min(hi,slid-V.apart)),R())}else if(py!==null&&Math.abs(h-py)<gap)h=py<(lo+hi)/2?mix(py+gap,hi,R()):mix(lo,py-gap,R());py=h;out.push({side:s,x:x(s),y:h,shape:shape(),flip:R()<.5,size:mix(1,V.big||1.16,R())})}
 return out}
function plan(V,trips,seed=1){const S=V.s,X=x=>V.w/2+(x-716)*(V.right-V.left)/718,Y=y=>V.cy+(y-300)*S/1.4,WIND=.34,k=(V.right-V.left)/718,R=rng(seed*7919+trips),A=S/1.4;
 // times (s from take-off). Points are screen places; the sky's slide is added below.
 const legs=[],clouds=[];let t=0;const hide=.92,COIL=trips?1:.92,flying=trips===0?2.58:trips===1?2.15:3.4,C=trips?pickClouds(V,trips,R):[];
 const tail=[V.home[0]+J[N][0]*S,V.home[1]+J[N][1]*S],start=[V.perch[0]-9*S,V.perch[1]+13*S];
 // a wavy way across: over, then under
 const across=(a,b)=>[[mix(a[0],b[0],.34),mix(a[1],b[1],.3)-mix(62,100,R())*A],[mix(a[0],b[0],.68),mix(a[1],b[1],.7)+mix(18,52,R())*A]];
 if(trips===0){const j=()=>(R()-.5)*50;legs.push({pts:[start,[X(650),Y(225)+j()*A],[X(910),Y(222)],[X(1050),Y(320)+j()*A],[X(920),Y(420)],[X(680),Y(330)+j()*A],[X(440),Y(265)],[X(350),Y(350)+j()*A],[X(480),Y(425)],tail],end:1})}
 for(let i=0;i<=trips&&trips;i++){const a=i?C[i*2-1]:null,b=i<trips?C[i*2]:null,p=a?[a.x,a.y]:start;
  if(!b)legs.push({a,end:1,dir:-a.side,pts:a.side<0?[p,[mix(p[0],tail[0],.5),mix(p[1],tail[1],.4)-62*A],[mix(p[0],tail[0],.8),mix(p[1],tail[1],.8)+6*A],tail]:[p,[X(800),mix(p[1],Y(270),.6)-34*A],[X(590),Y(300)],[X(425),Y(318)],[X(405),Y(408)],[X(520),Y(436)],tail]});
  else legs.push({a,b,cloud:1,dir:b.side,pts:i||b.side>0?[p,...across(p,[b.x,b.y]),[b.x,b.y]]:[p,[X(640),Y(222)],[X(830),Y(262)],[X(850),Y(372)],[X(690),Y(398)],[X(530),mix(Y(330),b.y,.5)],[b.x,b.y]]})}
 // share the flying time out by distance, so the whole climb always lasts the same
 const far=legs.map((l,i)=>l.pts.reduce((d,p,n)=>n?d+Math.hypot(p[0]-l.pts[n-1][0],p[1]-l.pts[n-1][1]):0,i?0:95*k)),sum=far.reduce((a,b)=>a+b);
 legs.forEach((l,i)=>{l.t0=t;l.fly=(trips===0?2.58:flying)*far[i]/sum;t+=l.fly+(l.cloud?hide:0);l.pts=l.pts.map((p,n)=>[n===l.pts.length-1?l.fly:0,...p])});
 const lastT=t,T=lastT+COIL;
 const cam=t=>{const a=.35,b=.75,u=clamp(t,0,T),r=RISE*V.h/764;let d=u<a?u*u/(2*a):u-a/2;if(u>T-b){const q=u-(T-b);d-=q*q/(2*b)}return d*r};
 // the last stretch traces the dragon's own S from tail to neck, so it curls up exactly into its resting pose
 for(const l of legs){const Q=l.pts.map(p=>[...p]),m=Q.length-1;
  // measure the real curve between points and hand out the time again until the pace is even
  const seg=[];for(let i=1;i<=m;i++)seg[i]=Math.hypot(Q[i][1]-Q[i-1][1],Q[i][2]-Q[i-1][2]);const all=Q[m][0];
  for(let pass=0;pass<5;pass++){const c=[0];for(let i=1;i<=m;i++)c[i]=c[i-1]+seg[i]+(i===1&&!l.t0?95*k:0);Q.forEach((q,i)=>q[0]=all*c[i]/c[m]);
   const P=Q.map(([t,x,y])=>[t,x,y-cam(l.t0+t)]);let v1;
   if(l.end){P.pop();const end=T-l.t0,H=[V.home[0],V.home[1]-cam(T)],t1=lastT-l.t0;for(let i=N;i>=0;i-=2)P.push([t1+(end-t1)*(1-Math.sqrt(1-(LEN-DIST[i])/LEN)),H[0]+J[i][0]*S,H[1]+J[i][1]*S]);v1=[0,0]}
   else v1=[l.dir*644*k,-RISE*V.h/764-60*k];
   l.f=spline(P,l.t0?[l.dir*682*k,-RISE*V.h/764-110*k]:[120*k,-60*k],v1);l.T=P[P.length-1][0];
   for(let i=1;i<=m;i++){let d=0,a=l.f(Q[i-1][0]);for(let n=1;n<=24;n++){const b=l.f(mix(Q[i-1][0],Q[i][0],n/24));d+=Math.hypot(b[0]-a[0],b[1]-a[1]);a=b}seg[i]=mix(seg[i],d,.7)}}
  // dense table: time -> distance, distance -> place
  const n=Math.ceil(l.T*480);l.tab=[];let s=0,pr=null;for(let i=0;i<=n;i++){const p=l.f(l.T*i/n);if(pr)s+=Math.hypot(p[0]-pr[0],p[1]-pr[1]);l.tab.push([s,p[0],p[1]]);pr=p}l.L=s;l.v=(l.tab[n][0]-l.tab[n-4][0])/(l.T*4/n);
  l.at=d=>{const A=l.tab;let a=0,b=A.length-1;while(b-a>1){const m=(a+b)>>1;if(A[m][0]<=d)a=m;else b=m}const q=(d-A[a][0])/Math.max(1e-6,A[b][0]-A[a][0]);return[mix(A[a][1],A[b][1],q),mix(A[a][2],A[b][2],q)]};
  l.dist=t=>{if(t<=0)return 0;if(t>=l.T)return l.cloud?l.L+(t-l.T)*Math.max(l.v,LEN*S/.42):l.L;const q=t/l.T*(l.tab.length-1),i=Math.floor(q);return mix(l.tab[i][0],l.tab[Math.min(i+1,l.tab.length-1)][0],q-i)}}
 legs.forEach((l,i,_)=>{if(l.cloud)clouds.push({...l.b,side:1,dir:l.dir,p:l.at(l.L),e:l.at(l.L-44*V.cc),born:Math.max(l.t0+l.T-.85,i?l.t0+.2:0),hit:l.t0+l.T-.27,shut:l.t0+l.T+LEN*S/Math.max(l.v,LEN*S/.42),die:legs[i+1].t0-.02});if(i)clouds.push({...l.a,side:-1,dir:l.dir,p:l.at(0),e:l.at(44*V.cc),born:l.t0-.36,hit:l.t0+.17,shut:l.t0,die:l.t0+LEN*S/(l.L/l.T)*.8+.25})});
 return{V,trips,seed,legs,clouds,cam,T,WIND,S,avg:sum/flying}}
// everything at time t (0 = take-off)
function poseAt(P,t){const{V,S}=P,cam=P.cam(t),wave=t*TAU*.5+1,out=[],on=smooth(t/.3)*(1-smooth((t-(P.T-.75))/.65)),idle=t<0?1:t>P.T?smooth((t-P.T)/.6):0;
 let cur=0;P.legs.forEach((l,i)=>{if(t>=l.t0)cur=i});
 P.legs.forEach((l,li)=>{if(li>cur||(li<cur&&t>l.t0+l.T+1))return;const lt=t-l.t0,d=l.dist(lt),js=[];let any=0;
  const first=li===0,wind=first&&t<0?smooth(1+t/P.WIND):0,ij=first&&t<=0||(l.end&&t>P.T)?idleJoints(wave,3.2*idle*(1-wind)):null;
  for(let i=0;i<=N;i++){const a=d-DIST[i]*S;let p=null;
   if(ij){const h=t>P.T?[V.home[0],V.home[1]-cam]:[V.perch[0]-J[0][0]*S,V.perch[1]-J[0][1]*S];p=[h[0]+ij[i][0]*S,h[1]+ij[i][1]*S];if(wind){const s=1-DIST[i]/LEN;p[0]-=wind*9*S*s;p[1]+=wind*13*S*s}}
   else if(a>l.L)p=null;
   else if(a>=0){p=l.at(a);const q=l.at(Math.min(l.L,a+3)),r=l.at(Math.max(0,a-3)),m=Math.hypot(q[0]-r[0],q[1]-r[1])||1,edge=li?smooth(a/(60*S)):1,w=on*edge*13*S*(DIST[i]/LEN)*Math.sin(DIST[i]/LEN*TAU*1.25-t*TAU*1.9);p=[p[0]-(q[1]-r[1])/m*w,p[1]+(q[0]-r[0])/m*w]}
   else if(first){ // still lying in the coil it is leaving
    const c=-a/S;let j=0;while(j<N-1&&DIST[j+1]<c)j++;const u=(c-DIST[j])/(DIST[j+1]-DIST[j]),ix=mix(J[j][0],J[j+1][0],u),iy=mix(J[j][1],J[j+1][1],u),s=1-c/LEN;p=[V.perch[0]+(ix-J[0][0])*S-9*S*s,V.perch[1]+(iy-J[0][1])*S+13*S*s]}
   if(p){any=1;js[i]=[p[0],p[1]+cam]}else js[i]=null}
  if(!any)return;const head=!!js[0];let heading=0,speed=0;if(head&&lt>0&&lt<l.T){const e=.012,a=l.f(clamp(lt-e,0,l.T)),b=l.f(clamp(lt+e,0,l.T)),dx=b[0]-a[0],dy=b[1]-a[1];speed=Math.hypot(dx,dy)/(2*e);heading=Math.atan2(dy,dx)+Math.PI/2}
  const swim=li===0?smooth(t/.24):1,land=l.end?smooth((t-(P.T-.42))/.42):0;
  const fold=l.cloud?smooth((lt-(l.T-.34))/.26):0,open=li?1-smooth(lt/.34):0;
  out.push({joints:js,head,heading,speed,swim:swim*(1-land),bank:0,beat:Math.cos(t*TAU*1.75),fold:Math.max(fold,open),wave,amp:3.2,leg:li})});
 return{cam,parts:out}}
function cloudState(P,c,t){if(t<c.born||t>c.die+.5)return null;const grow=(t-c.born)/.42,gone=clamp((t-c.die)/.45,0,1),ring=(t0,a,f,k)=>t<t0?0:a*Math.exp(-(t-t0)*k)*Math.sin((t-t0)*f);
 let bx=ring(c.hit,c.dir*(c.side>0?5:4),26,7),sq=ring(c.hit,.07,24,6),by=0;
 if(c.side>0){if(t>c.shut&&t<c.die){bx+=Math.sin(t*70)*.9;by+=Math.cos(t*61)*.6}sq+=ring(c.shut,.05,30,9)}
 else if(t<c.hit&&t>c.born+.14){bx+=Math.sin(t*78)*1.1}
 return{x:c.p[0],y:c.p[1]+P.cam(t),grow,gone,squash:sq,bx:Math.round(bx),by:Math.round(by),flip:c.flip,shape:c.shape,size:c.size}}

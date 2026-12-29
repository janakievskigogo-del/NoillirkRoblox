'use strict';
// Every prop is drawn on a grid of pixels (one pixel = 2 of the pets' units), the way the game draws its pets.
const W=33,H=38,CX=16.5,CY=16.5,INK='#1b1726';
const hx=h=>[1,3,5].map(i=>parseInt(h.substr(i,2),16));
const mix=(a,b,u)=>{const p=hx(a),q=hx(b);return'#'+p.map((v,i)=>Math.round(v+(q[i]-v)*u).toString(16).padStart(2,'0')).join('')};
const hash=(x,y=0)=>{let h=Math.imul(x|0,374761393)+Math.imul(y|0,668265263)|0;h=Math.imul(h^h>>>13,1274126177);return((h^h>>>16)>>>0)/4294967296};
const clamp=(v,a=0,b=1)=>Math.max(a,Math.min(b,v)),ease=u=>u*u*(3-2*u);
class G{
  constructor(w=W,h=H){this.w=w;this.h=h;this.d=new Array(w*h).fill(null)}
  set(x,y,c){x=Math.floor(x);y=Math.floor(y);if(c&&x>=0&&y>=0&&x<this.w&&y<this.h)this.d[y*this.w+x]=c;return this}
  get(x,y){x=Math.floor(x);y=Math.floor(y);return x<0||y<0||x>=this.w||y>=this.h?null:this.d[y*this.w+x]}
  cut(x,y){x=Math.floor(x);y=Math.floor(y);if(x>=0&&y>=0&&x<this.w&&y<this.h)this.d[y*this.w+x]=null}
  rect(x,y,w,h,c){for(let j=0;j<h;j++)for(let i=0;i<w;i++)this.set(x+i,y+j,c);return this}
  // an ellipse; f a colour or (nx, ny, x, y) -> colour; taper narrows its lower half like a balloon
  ell(cx,cy,rx,ry,f,taper=0,rot=0){const c=Math.cos(rot),s=Math.sin(rot),R=Math.max(rx,ry)+1;
    for(let y=Math.floor(cy-R);y<=cy+R;y++)for(let x=Math.floor(cx-R);x<=cx+R;x++){const dx=x+.5-cx,dy=y+.5-cy,u=(dx*c+dy*s),v=(dy*c-dx*s),ny=v/ry,k=ny>0?1-taper*ny*ny:1,nx=u/(rx*k);
      if(nx*nx+ny*ny<=1)this.set(x,y,typeof f==='function'?f(nx,ny,x,y):f)}return this}
  poly(p,c){const xs=p.map(q=>q[0]),ys=p.map(q=>q[1]),x0=Math.max(0,Math.floor(Math.min(...xs))),x1=Math.min(this.w-1,Math.max(...xs)),y0=Math.max(0,Math.floor(Math.min(...ys))),y1=Math.min(this.h-1,Math.max(...ys));for(let y=y0;y<=y1;y++)for(let x=x0;x<=x1;x++){const X=x+.5,Y=y+.5;let ins=false;for(let i=0,j=p.length-1;i<p.length;j=i++){const[a,b]=p[i],[e,f]=p[j];if(b>Y!==f>Y&&X<(e-a)*(Y-b)/(f-b)+a)ins=!ins}if(ins)this.set(x,y,typeof c==='function'?c(x,y):c)}return this}
  stamp(x,y,rows,pal,flip){rows.forEach((r,j)=>{for(let i=0;i<r.length;i++){const c=pal[r[flip?r.length-1-i:i]];if(c)this.set(x+i,y+j,c)}});return this}
  blit(o,x=0,y=0){for(let j=0;j<o.h;j++)for(let i=0;i<o.w;i++){const c=o.d[j*o.w+i];if(c)this.set(x+i,y+j,c)}return this}
  under(o){for(let k=0;k<this.d.length;k++)this.d[k]=this.d[k]||o.d[k];return this}
  outline(c=INK){const s=this.d.slice(),q=(x,y)=>x>=0&&y>=0&&x<this.w&&y<this.h&&s[y*this.w+x];for(let y=0;y<this.h;y++)for(let x=0;x<this.w;x++)if(!s[y*this.w+x]&&(q(x-1,y)||q(x+1,y)||q(x,y-1)||q(x,y+1)))this.d[y*this.w+x]=c;return this}
}
// light from the upper left: 0 darkest .. 4 lightest
const lit=(nx,ny,sharp=1)=>{const z=Math.sqrt(Math.max(0,1-nx*nx-ny*ny)),l=-.48*nx-.58*ny+.66*z;return l<.08?0:l<.42?1:l<.82?2:l<.955?3:4};
const ball=r=>(nx,ny)=>r[lit(nx,ny)];
const knot=(g,r,y=25)=>g.rect(15,y,3,1,r[1]).rect(14,y+1,5,1,r[2]).set(14,y+1,r[3]).set(18,y+1,r[0]);
const shine=(g,x=11,y=10,c='#fff8ea')=>g.rect(x,y+1,2,3,c).rect(x+1,y,2,1,c).set(x,y+5,c);
const body=(g,r)=>{knot(g,r);g.ell(CX,CY,7.5,8.6,ball(r),.18);return g};

const fs=require('fs'),sharp=require('sharp');
const read=async(i,w,h)=>sharp('Source/'+i+'.png').resize(w,h,{fit:'fill'}).removeAlpha().raw().toBuffer();
const clamp=x=>Math.min(1,Math.max(0,x));
const fade=x=>clamp(x)**2*(3-2*clamp(x));
async function render(n,layerId,name){
const w=n===0?1344:1672,h=n===0?756:941,raw={width:w,height:h,channels:3};
let orig=await read(n,w,h),layer=await read(layerId,w,h),out=Buffer.from(orig);
function blend(x,y,a){if(a<=0)return;let i=(y*w+x)*3;for(let c=0;c<3;c++)out[i+c]=Math.round(orig[i+c]*(1-a)+layer[i+c]*a)}
if(layerId===3){
for(let [x,y] of [[990,170],[683,216],[822,252],[626,318],[747,343],[712,373],[625,381],[667,421],[750,455],[696,474],[551,733],[1324,397],[1308,454],[1291,603],[1229,622],[1206,673]]){
let r=x===747?15:9;
for(let j=-r;j<=r;j++)for(let k=-r;k<=r;k++)blend(x+k,y+j,fade((r-Math.hypot(j,k))/(r*0.48)));
}
}else if(layerId===4){
for(let y=231;y<h;y++)for(let x=w-1;x>=0;x--){let i=(y*w+x)*3, j=(y*w+Math.max(0,x-Math.round(12*fade(x/220)*fade((w-x)/220))))*3;for(let c=0;c<3;c++)layer[i+c]=layer[j+c]}
for(let y=231;y<h;y++)for(let x=0;x<w;x++)blend(x,y,fade((y-231)/5));
}else{
let ox=n===1?1230:770,oy=n===1?410:440;
function patch(points,f=5){
for(let y=40;y<=255;y++)for(let x=5;x<320;x++){
let inside=false,d=1e6;
for(let i=0;i<points.length;i++){
let [u,v]=points[i],[a,b]=points[(i+1)%points.length],dx=a-u,dy=b-v;
if((v>y)!=(b>y)&&x<(y-v)*dx/dy+u)inside=!inside;
let t=clamp(((x-u)*dx+(y-v)*dy)/(dx*dx+dy*dy));
d=Math.min(d,Math.hypot(x-u-dx*t,y-v-dy*t))}
if(inside)blend(x+ox,y+oy,fade(d/f));
}}
if(n===1){
patch([[59,90],[76,67],[101,61],[137,62],[156,94],[145,168],[128,194],[67,190],[63,156]],4);
patch([[164,156],[182,146],[271,159],[256,234],[217,246],[183,235],[161,209]],5);
}else{
let idx=(x,y,c)=>((y+oy)*w+x+ox)*3+c;
for(let y=150;y<=236;y++)for(let x=205;x<=282;x++){
let x0=212-(y-165)*0.10,x1=282-(y-165)*0.12;
let a=fade((x-x0+4)/4)*fade((x1-x)/4)*fade((y-146.8-(x-214)*0.15)/1.7)*fade((235-y)/6);
if(a<=0)continue;
for(let c=0;c<3;c++){
let t=clamp((x-x0)/(x1-x0)),val=(1-t)*layer[idx(Math.round(x0-3),y,c)]+t*layer[idx(Math.round(x1+2),Math.max(y,166),c)];
let p=idx(x,y,c);layer[p]=Math.round(layer[p]*(1-a)+val*a)
}}
patch([[31,128],[70,116],[71,76],[83,63],[119,69],[157,85],[153,150],[216,157],[224,145],[289,155],[279,241],[199,239],[130,239],[83,216],[72,169],[32,164]],4);
}
await sharp(out,{raw}).extract({left:ox,top:oy,width:340,height:300}).png().toFile('Preview/'+name+'-face.png');
}
let changes=0;for(let i=0;i<out.length;i+=3)if(out[i]!=orig[i]||out[i+1]!=orig[i+1]||out[i+2]!=orig[i+2])changes++;
console.log(name,changes,'pixels changed',((1-changes/w/h)*100).toFixed(2)+'% preserved');
await sharp(out,{raw}).png({compressionLevel:9,adaptiveFiltering:true}).toFile('Original-Size/'+name+'.png');
let file=name+'.png';
let result=await sharp(out,{raw}).resize(1920,1080,{fit:'fill'}).png({compressionLevel:9,adaptiveFiltering:true}).toFile(file);
console.log(result.width,result.height,result.size);
for(let width of [640,160])await sharp(file).resize(width).png().toFile('Preview/'+name+'-'+width+'.png')
}
(async()=>{await Promise.all([[0,3,'01-Brainrot'],[1,4,'02A-Keyboard'],[1,5,'02B-Apple'],[2,6,'03-Pet']].map(a=>render(...a)))})()

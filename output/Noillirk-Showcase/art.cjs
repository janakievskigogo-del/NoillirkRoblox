const sharp=require('sharp');
(async()=>{let raw={width:1672,height:941,channels:3},[a,b]=await Promise.all(['original','edit'].map(s=>sharp(s+'.png').removeAlpha().raw().toBuffer()));
for(let y=701;y<941;y++)for(let x=0;x<1672;x++){
let i=(y*1672+x)*3,d=x<700?Math.min(y-701,700-x):Math.min(x-955,1450-x,y-785);
if(d<=0)continue;
let f=Math.min(1,d/13);
for(let c=0;c<3;c++)a[i+c]=Math.round(a[i+c]*(1-f)+b[i+c]*f)}
let z=await sharp(a,{raw}).resize(1920,1080,{fit:'fill'}).raw().toBuffer();
let count=0;for(let y=840;y<1080;y++)for(let x=0;x<780;x++){let i=(y*1920+x)*3;if(z[i+1]>135&&z[i]<104&&z[i+2]<105){z.set([18,217,8],i);count++}}
console.log(count);await sharp(z,{raw:{...raw,width:1920,height:1080}}).png({adaptiveFiltering:true,compressionLevel:9}).toFile('Brainrot.png')})()

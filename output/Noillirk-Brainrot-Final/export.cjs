const sharp=require('sharp'),{PNG}=require('pngjs'),fs=require('fs');
const read=p=>PNG.sync.read(fs.readFileSync(p)),im=read("Edit.png"),src=read("../Noillirk-Arcade-v2/Source/Noillirk-Brainrot.png"),w=im.width,h=im.height,at=(x,y)=>4*(y*w+x)
const out=Buffer.from(im.data);
function patch(l,t,r,b,dy,feather){
for(let y=t;y<b;y++)for(let x=l;x<r;x++){
const a=Math.min(1,(x-l)/feather,(r-1-x)/feather,(y-t)/feather,(b-1-y)/feather)
let i=at(x,y),j=at(x,y+dy)
for(let c=0;c<3;c++)out[i+c]=Math.round((1-a)*out[i+c]+a*im.data[j+c])
}}
patch(183,763,434,920,20,8);patch(968,763,1437,920,20,8)
src.data.copy(out,0,0,at(0,263))
im.data=out
;(async()=>{
let a=await sharp(PNG.sync.write(im)).resize(1920,1080,{fit:'fill'}).removeAlpha().raw().toBuffer()
let b=await sharp('../Noillirk-Arcade-v2/Noillirk-Brainrot.png').removeAlpha().raw().toBuffer()
b.copy(a,0,0,1920*301*3)
let file='Noillirk-Brainrot.png'
await sharp(a,{raw:{width:1920,height:1080,channels:3}}).png({compressionLevel:9}).toFile(file)
for(const size of [160,640])await sharp(file).resize(size).toFile('Preview-'+size+'.png')
console.log(fs.statSync(file).size)
})()

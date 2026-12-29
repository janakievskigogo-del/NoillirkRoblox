const sharp=require('sharp'),{PNG}=require('pngjs'),fs=require('fs')
const read=f=>PNG.sync.read(fs.readFileSync(f+'.png')),dir='../Noillirk-Arcade-v2/',base=read(dir+'Source/Noillirk-Meme'),ref=read(dir+'Source/Noillirk-Brainrot'),edit=read('Edit'),w=1672,idx=(x,y)=>4*(y*w+x)
;(async()=>{
const typography=await sharp('Edit.png').extract({left:250,top:45,width:1180,height:84}).resize(1278,116,{fit:'fill'}).ensureAlpha().raw().toBuffer()
for(let y=0;y<570;y++)for(let x=0;x<w;x++){
 let i=idx(x,y),j=i,buf=edit.data,alpha=0
 if(y>356&&y<487&&x>110&&x<235)alpha=1
 if(x>455&&x<1175&&y>263&&y<564){
 let bot=x<730?557:x<840?500:x<958?426:532;
 alpha=Math.max(0,Math.min(1,(x-455)/25,(1175-x)/25,(y-263)/10,(bot-y)/10))
 }
 if(y>=188&&y<=261&&x>=410&&x<1258){
 if(x<540||x>1130){
 if(x<1240||y<245){
 let left=x<540?410:1140,right=x<540?530:1258;let t=(x-left)/(right-left); for(let k=0;k<3;k++){let a=x<540?base.data[idx(409,y)+k]:base.data[idx(1258,Math.min(y,245))+k];let z=x<540?base.data[idx(366,y)+k]:base.data[idx(1290,Math.min(y,245))+k];base.data[i+k]=Math.round(a*(1-t)+z*t)}alpha=0}
 }}
 if(y>=9&&y<188){
 let inset=y<24||y>=172?167:y<40||y>=156?151:135
 if(x>=inset&&x<=1675-inset){buf=ref.data;alpha=1;j=i}
 }
 if(y>=188&&y<263&&x>450&&x<1220){
 const [r,g,b]=ref.data.subarray(i,i+3)
 if(x>=(y<241?471:y<251?483:494)&&x<=(y<241?1200:y<251?1188:1177)){buf=ref.data;alpha=1;j=i}
 }
 if(x>=199&&x<1477&&y>=38&&y<154){buf=typography;j=((y-38)*1278+x-199)*4;alpha=1}
 if(alpha)for(let k=0;k<3;k++)base.data[i+k]=Math.round((1-alpha)*base.data[i+k]+alpha*buf[j+k])
}
const b=await sharp(PNG.sync.write(base)).resize(1920,1080,{fit:'fill'}).removeAlpha().raw().toBuffer()
const a=await sharp(dir+'Noillirk-Meme.png').removeAlpha().raw().toBuffer()
for(let y=0;y<1080;y++)for(let x=0;x<1920;x++){let u=x*1672/1920,v=y*941/1080;if(v<267&&u>130&&u<1548||v>260&&v<567&&u>452&&u<1178||v>351&&v<489&&u>105&&u<240){let i=3*(y*1920+x);a[i]=b[i];a[i+1]=b[i+1];a[i+2]=b[i+2]}}
console.log(await sharp(a,{raw:{width:1920,height:1080,channels:3}}).png({compressionLevel:9}).toFile('Noillirk-Number.png'))
for(let n of [640,160])await sharp('Noillirk-Number.png').resize(n).toFile('Preview-'+n+'.png')
})()



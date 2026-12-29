const fs=require('fs'),{PNG}=require('pngjs'),sharp=require('sharp')
const read=n=>PNG.sync.read(fs.readFileSync('Source/'+n+'.png')),W=1672,H=941,clamp=f=>Math.min(1,Math.max(0,f))
const scaled=async (src,w,h)=>PNG.sync.read(await sharp(PNG.sync.write(src)).resize(w,h,{fit:'fill'}).png().toBuffer())
const files=['Brainrot','Fruit','Meme']
;(async()=>{
for(let m=0;m<3;m++){
 const master=read('base'+m),art=read(['brain3','fruit2','memerev'][m])
 function region(x1,y1,x2,y2,fade,src=art,dx=0,dy=0){
 for(let y=y1;y<y2;y++)for(let x=x1;x<x2;x++){
 const i=4*(y*W+x),p=4*((y-dy)*src.width+(x-dx)),weight=clamp(Math.min(x-x1,y-y1,x2-1-x,y2-1-y)/fade)
 let w=weight;if(m===1&&src!==art&&x<587&&y>443&&y<680)w*=clamp((x-551)/13);if(m===1&&src!==art&&y<465&&x<570)w*=clamp((x-551)/15);if(false&&master.data[i+2]>225&&src.data[p+2]>225&&master.data[i]<96&&src.data[p]<96&&Math.abs(master.data[i+1]-src.data[p+1])<23&&Math.abs(master.data[i]-src.data[p])<26)w*=clamp((Math.abs(master.data[i]-src.data[p])+Math.abs(master.data[i+1]-src.data[p+1])-9)/17);for(let c=0;c<3;c++)master.data[i+c]=Math.round(src.data[p+c]*w+master.data[i+c]*(1-w))
 }}
 if(m===0){
 region(-8,-8,W+8,H+8,4)
 const leg=read('Feet')
 region(107,665,265,772,9,leg);region(415,665,572,772,8,leg)
 // align the narrow white seam to a single straight slope on export
 for(let y=263;y<H;y++){
 let mid=786.5-(y-263)*168/677
 for(let x=Math.floor(mid)-9;x<=mid+9;x++){
 const gap=Math.abs(x-mid)
 const a=clamp(7.65-gap),i=4*(y*W+x)
 for(let c=0;c<3;c++)master.data[i+c]=Math.round(master.data[i+c]*(1-a)+255*a)
 }}
 }
 if(m===1){
 region(464,185,1154,322,10)
 region(18,427,582,675,12)
 // scale the isolated central lane without enlarging either opponent
 const center=await scaled(art,1739,979)
 region(538,281,1135,908,22,center,-26,-31)
 }
 if(m===2){
 region(177,9,1499,236,10,art,0,-5)
 region(380,202,1262,279,11,art,0,-5)
 region(76,358,384,482,4)
 region(695,261,916,443,10)
 }
 if(m===0){
 const body=await sharp(PNG.sync.write(master)).extract({top:263,left:0,width:W,height:678}).resize(W,646,{fit:"fill"}).extend({bottom:32,extendWith:"mirror"}).ensureAlpha().raw().toBuffer()
 for(let r=0;r<32;r++){let idx=(646+r)*W*4;let slide=Math.round((r+0.5)*2*168/645);body.copy(body,idx+520*4,idx+(520+slide)*4,idx+(710+slide)*4)} for(let r=0;r<678;r++){let mid=786.5-r*168/645;for(let x=Math.floor(mid)-12;x<=mid+12;x++){let dist=x-mid,a=clamp(9.5-Math.abs(dist));if(a>0)for(let j=0;j<3;j++){let k=(r*W+x)*4+j; body[k]=Math.round(body[k]*(1-a)+255*a)}}}body.copy(master.data,W*263*4)
 }
 const n=files[m];const original='Source/Noillirk-'+n+'.png'
 fs.writeFileSync(original,PNG.sync.write(master,{colorType:2}))
 await sharp(original).resize(1920,1080,{fit:'fill'}).png({compressionLevel:9}).toFile('Noillirk-'+n+'.png')
 for(let w of [160,640])await sharp('Noillirk-'+n+'.png').resize(w,w*9/16).toFile('Review/'+n+w+'.png')
}
})()





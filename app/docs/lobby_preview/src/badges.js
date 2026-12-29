// node src/badges.js -> art/badges.png: the game's own rank badges (64x64, stacked), unpacked from Screens/RankPixels.luau.
const fs=require('fs'),z=require('zlib'),p=require('path');
const s=fs.readFileSync(p.join(__dirname,'../../../src/client/Screens/RankPixels.luau'),'utf8').match(/\[\[([\s\S]*?)\]\]/)[1];
const px=z.zstdDecompressSync(Buffer.from(s,'base64')),W=64,H=512;
if(px.length!==W*H*4)throw Error('size '+px.length);
const T=[...Array(256)].map((_,n)=>{for(let k=0;k<8;k++)n=n&1?0xedb88320^(n>>>1):n>>>1;return n>>>0}),crc=b=>{let c=~0;for(const v of b)c=T[(c^v)&255]^(c>>>8);return ~c>>>0};
const chunk=(t,d)=>{const b=Buffer.concat([Buffer.from(t),d]),o=Buffer.alloc(b.length+8);o.writeUInt32BE(d.length,0);b.copy(o,4);o.writeUInt32BE(crc(b),b.length+4);return o};
const h=Buffer.alloc(13);h.writeUInt32BE(W,0);h.writeUInt32BE(H,4);h[8]=8;h[9]=6;
const raw=Buffer.concat([...Array(H)].map((_,y)=>Buffer.concat([Buffer.from([0]),px.subarray(y*W*4,(y+1)*W*4)])));
fs.writeFileSync(p.join(__dirname,'../art/badges.png'),Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),chunk('IHDR',h),chunk('IDAT',z.deflateSync(raw)),chunk('IEND',Buffer.alloc(0))]));

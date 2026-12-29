const fs=require('fs'),read=n=>fs.readFileSync(n,'utf8'),png=n=>'data:image/png;base64,'+fs.readFileSync(n+'.png').toString('base64')
let art={title:'Noillirk',rating:95,names:['Brainrot','Keyboard','Flying capybara','Pet quiz'],mine:['Brainrot','Keyboard','Apple','Pet'].map((n,i)=>[png(n),i?null:png('original')]),peers:require('./peers.json')}
let s=read('template.html').replace("btn('Grayscale',()=>{gray=!gray;draw()},null,gray)","btn('Grayscale',()=>{gray=!gray;draw()},'tone',gray)").replace("const paths={","const paths={tone:'<circle cx=\"12\" cy=\"12\" r=\"9\"/><path fill=\"currentColor\" d=\"M12 3a9 9 0 0 0 0 18z\"/>',").replace("phone=!phone;pos=1","phone=!phone").replace("function select(v){","function select(v){version=0;").replace('const art=DATA;const names=',()=> 'const pristine="<!doctype html>"+document.documentElement.outerHTML;const art='+JSON.stringify(art)+';let names=')
.replace('Home simulator','Noillirk <em>Home preview</em>').replace('<select id="choice"', '<button id="custom">Edit</button><button id="copy">Save copy</button><select id="choice"')
.replace('<small>Compare with</small>','<small>Your covers</small><div id="rail"></div>')
.replace('variant=ALL,version','variant=0,version').replace('dark=false','dark=true')
.replace("['New','Control']","['Edited','Original']").replace('function toolbar(){','function toolbar(){rail();body.classList.toggle("gray",gray);')
.replace("btn('Dark'","btn('Grayscale',()=>{gray=!gray;draw()},null,gray),btn('Dark'")
.replace("icon('like')+[94,92,96,89,95,91,93,88,97][i%9]","icon('like')+(c.v!=null?art.rating:92+(c.id%7))")
.replace('ctx.drawImage','if(gray)ctx.filter="grayscale(1)";ctx.drawImage')
.replace('pos%(count*2)','pos')
.replace('if(\'scrollRestoration\'',()=>read('extra.js')+"\nif('scrollRestoration'")
.replace('</style>',`
.logo em{font-style:normal;font-size:14px;color:var(--sub);font-weight:500;margin-left:8px}
#feedlist,#feeds,#counts{display:none!important}
.tools{position:static}aside{padding:16px 12px}.gray #grid{filter:grayscale(1)}
#rail img{width:35%;border-radius:5px;aspect-ratio:16/9;object-fit:cover}
#rail button{font-size:14px;padding:8px;gap:10px;white-space:normal;text-align:left;overflow-wrap:anywhere}
#rail button:last-child{padding:10px 14px}#custom,#copy{background:var(--soft)}
#custom:hover,#copy:hover{background:var(--sel)}
#content form{max-width:560px;margin:16px 0}form label{font-weight:600;display:flex;align-items:center;justify-content:space-between;margin:10px 0}
form input:not([hidden]),form select{font:inherit;color:inherit;border:1px solid var(--line);background:var(--soft);padding:9px;width:52%;border-radius:8px;min-width:0}
.editrow{display:flex;align-items:center;gap:10px;margin:12px 0}.editrow img{width:20%;aspect-ratio:16/9;object-fit:cover;border-radius:6px}
#content form .primary{background:var(--brand);color:white}#content form p{font-size:14px;color:var(--sub)}
.phone #view{max-width:358px} .phone #grid{gap:20px 10px}
@media(max-width:1200px){.logo em{display:none}header{gap:6px}}
@media(max-width:600px){header button,header select{font-size:12px;padding:7px}header{position:static}}
</style>`)
fs.writeFileSync('Home.html',s)

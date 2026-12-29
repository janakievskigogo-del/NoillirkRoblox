// node src/build.js -> writes the one-file preview (index.html)
const fs=require('fs'),p=require('path'),at=(...a)=>p.join(__dirname,...a),r=f=>fs.readFileSync(at(f),'utf8'),b=f=>'data:image/jpeg;base64,'+fs.readFileSync(at(f)).toString('base64');
const put={'/*FONTS*/':'','/*DRAGON*/':r('dragon.json'),'/*DJS*/':r('dragon.js'),'/*CJS*/':r('cloud.js'),'/*PJS*/':r('climb.js'),'/*BG0*/':b('../../gui_preview/art/bg_forest.jpg'),'/*BG1*/':b('../../gui_preview/art/bg_village.jpg'),'/*HUD*/':b('../art/hud.jpg')};
let o=r('page.html');for(const k in put)o=o.replace(k,()=>put[k]);for(const m of o.matchAll(/<script>([\s\S]*?)<\/script>/g))new(require('vm').Script)(m[1]);fs.writeFileSync(at('../index.html'),o);console.log(o.length);

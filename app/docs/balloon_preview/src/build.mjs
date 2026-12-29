// node build.mjs <folder with the pets' recordings>  ->  ../index.html
import fs from 'node:fs';import path from 'node:path';import{fileURLToPath}from'node:url';
const here=path.dirname(fileURLToPath(import.meta.url)),rd=f=>fs.readFileSync(path.join(here,f),'utf8'),dir=process.argv[2];
const ids=['Capybara','Krill','SkyFrog','Snail','Squirrel','MossTurtle','Axolotl','CrackedEgg'],pets=Object.fromEntries(ids.map(i=>[i,JSON.parse(fs.readFileSync(path.join(dir,i+'.json'),'utf8'))]));
const bg='data:image/jpeg;base64,'+fs.readFileSync(path.join(here,'../../gui_preview/art/bg_forest.jpg')).toString('base64');
const out=rd('page.html').replace('/*FONTS*/',()=>rd('../../gui_preview/src/fonts.css')).replace('/*DATA*/',()=>`const PETS=${JSON.stringify(pets)};const BG=${JSON.stringify(bg)};`).replace('/*SPRITES*/',()=>rd('sprites.js')).replace('/*STAGE*/',()=>rd('stage.js'));
fs.writeFileSync(path.join(here,'../index.html'),out);console.log((out.length/1048576).toFixed(2)+' MB');

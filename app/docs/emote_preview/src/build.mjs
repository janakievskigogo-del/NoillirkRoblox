// node build.mjs  ->  ../index.html   (pets: recordings of the game's own pets, see balloon_preview/src/bake.luau)
import fs from 'node:fs';import path from 'node:path';import{fileURLToPath}from'node:url';
const here=path.dirname(fileURLToPath(import.meta.url)),rd=f=>fs.readFileSync(path.join(here,f),'utf8');
const pets=JSON.parse(rd('pets.json')),bg='data:image/jpeg;base64,'+fs.readFileSync(path.join(here,'../../gui_preview/art/bg_forest.jpg')).toString('base64');
const out=rd('page.html').replace('/*FONTS*/',()=>rd('../../gui_preview/src/fonts.css')).replace('/*DATA*/',()=>`const PETS=${JSON.stringify(pets)};const BG=${JSON.stringify(bg)};`).replace('/*CODE*/',()=>['base.js','sprites.js','pets.js','stage.js','sound.js'].map(rd).join('\n'));
fs.writeFileSync(path.join(here,'../index.html'),out);console.log((out.length/1048576).toFixed(2)+' MB');

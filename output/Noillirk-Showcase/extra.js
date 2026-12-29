let gray=false;
function rail(){
 $('rail').replaceChildren(...names.map((name,i)=>{
 const b=btn(name,()=>{version=0;select(i)},null,variant===i),im=new Image();im.src=art.mine[i][0];im.alt='';b.prepend(im);b.title='Press '+(i+1);return b
 }),btn('All four',()=>select(ALL),'mixed',variant===ALL))
}
function edit(){
 show('Edit showcase')
 const box=document.createElement('form')
 box.innerHTML='<label>Game title<input id="game" maxlength="65" required></label><label>Sample rating (%)<input id="rating" type="number" min="0" max="100" required></label><label>Single cover position<select id="slot"></select></label><p>Replace a cover with a local PNG, JPEG or WebP. Wide 16:9 images fit best. Save a copy to keep your changes.</p>'
 content.append(box);$('game').value=art.title;$('rating').value=art.rating;
 for(let i=0;i<=peers.length;i++)$('slot').add(new Option(i+1,i,false,i===pos))
 let temp=art.mine.map(a=>a[0]),fields=[],pending=0
 const apply=btn('Apply changes',()=>{});apply.type='submit';apply.className='primary'
 names.forEach((n,i)=>{
 const d=document.createElement('div');d.className='editrow'
 const im=new Image();im.src=temp[i];let inp=document.createElement('input');inp.value=n;inp.maxLength=26;inp.required=true;inp.setAttribute('aria-label','Cover '+(i+1));fields.push(inp)
 const f=document.createElement('input');f.type='file';f.accept='image/png,image/jpeg,image/webp';f.hidden=true;
 f.onchange=async()=>{const file=f.files[0];if(!file)return;pending++;apply.disabled=true;try{if(!['image/png','image/jpeg','image/webp'].includes(file.type))throw Error()
 const src=await new Promise((ok,no)=>{let fr=new FileReader();fr.onload=()=>ok(fr.result);fr.onerror=no;fr.readAsDataURL(file)})
 const test=new Image();test.src=src;await test.decode();im.src=temp[i]=src
 }catch{alert('Choose a valid PNG, WebP or JPEG.')}finally{apply.disabled=!!(--pending)}}
 const b=btn('Replace',()=>f.click());b.type='button';d.append(im,inp,b,f);box.append(d)
 })
 box.onsubmit=e=>{e.preventDefault();if(pending)return;title=art.title=$('game').value.trim()||'Noillirk';art.rating=+$('rating').value;pos=+$('slot').value;fields.forEach((f,i)=>{names[i]=f.value.trim()||names[i];art.mine[i][0]=temp[i]});version=0;modal.close();draw()}
 box.append(apply)
}
function portable(){
 art.state={variant,version,pos,phone,dark,hide,gray,peers,cursor};
 const src=pristine.replace(/const art=.*?;let names=/,()=> 'const art='+JSON.stringify(art).replaceAll('<','\\u003c')+';let names=')
 const a=document.createElement('a');a.href=URL.createObjectURL(new Blob([src],{type:'text/html'}));a.download='Noillirk-Home.html';a.click();setTimeout(()=>URL.revokeObjectURL(a.href),5000)
}
$('custom').onclick=edit;$('copy').onclick=portable
if(art.state){let s=art.state;({variant,version,pos,phone,dark,hide,gray,peers}=s);s.cursor.forEach((v,i)=>cursor[i]=v)}


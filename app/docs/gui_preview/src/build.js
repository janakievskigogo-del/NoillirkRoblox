// node src/build.js -> writes the one-file preview (index.html) next to art/.
const fs=require('fs'),p=require('path'),r=f=>fs.readFileSync(p.join(__dirname,f),'utf8');
fs.writeFileSync(p.join(__dirname,'../index.html'),r('page.html').replace('<link rel="stylesheet" href="fonts.css">',()=>'<style>'+r('fonts.css')+'</style>').replace('<script src="art.js"></script>',()=>'<script>'+r('art.js')+'</script>'));

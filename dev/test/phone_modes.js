// Serve a local debug build on PORT. Chrome emulates touch contacts and safe area insets.
const {chromium}=require('playwright'),assert=require('node:assert/strict');
(async()=>{
 const site='http://127.0.0.1:'+(process.env.PORT||8080)+'/';
 const out=process.env.COMBAT_SHOTS||__dirname+'/out';
 require('node:fs').mkdirSync(out,{recursive:true});
 const b=await chromium.launch({executablePath:process.env.CHROMIUM||undefined});
 try{
 for(const [width,height] of [[852,393],[932,430],[393,852],[667,375],[375,667]]){
 const p=await b.newPage({viewport:{width,height},isMobile:true,hasTouch:true,serviceWorkers:'block'});
 const errors=[];p.on('pageerror',e=>errors.push(e.message));
 await p.route('**/*',r=>r.request().url().startsWith(site)?r.continue():r.abort());
 await p.goto(site+'debug.html?debug=1');
 await p.waitForFunction(()=>window.__pal,null,{timeout:5000});

 const inset=()=>p.addStyleTag({content:'@media(orientation:landscape){body.phoneCombat{--edge-r:59px;--edge-l:59px;--edge-b:21px}} @media(orientation:portrait){body.phoneCombat{--edge-b:34px;--edge-t:47px}}'});

 p.setDefaultTimeout(7000);
 await inset();
 const snap=async tag=>{
  await p.waitForTimeout(400);
  const issues=await p.evaluate(()=>{
   const issues=[],seen=[],land=innerWidth>innerHeight;
   for(const el of document.querySelectorAll('#top>.phase, #pauseBtn, #respawnJobs button, #casSitBtn, #kit button, #modeCue, #tipText, #usCard')){
    if(!el.offsetWidth||getComputedStyle(el).visibility==='hidden')continue;
    const a=el.getBoundingClientRect(),id=el.id||el.dataset.nc||el.className;
    if(a.left<(land?59:12)-.5||a.right>innerWidth-(land?59:12)+.5||a.top<(land?8:47)-.5||a.bottom>innerHeight-(land?21:34)+.5)issues.push(id+' unsafe');
    if(el.matches('button')&&(a.width<44||a.height<44||!el.contains(document.elementFromPoint(a.x+a.width/2,a.y+a.height/2))))issues.push(id+' hit');
    for(const [key,b] of seen)if(a.left<b.right-.5&&a.right>b.left+.5&&a.top<b.bottom-.5&&a.bottom>b.top+.5)issues.push(id+' overlaps '+key);
    seen.push([id,a])
   }
   return issues
  });
  await p.screenshot({path:out+'/'+width+'-'+tag+'.png'});assert.deepEqual(issues,[],width+' '+tag+' '+issues);
 };
 await p.tap('[data-go=solo]');await p.tap('#startBtn');await p.waitForSelector('body.phoneCombat');
 for(const mode of ['understrip','base','ffa','casino']){
  await p.evaluate(mode=>{
   const P=__pal,pvp=['base','ffa'].includes(mode);
   P.pick.mode=pvp?'5':mode;
   P.newGame(['solo','LongPlayerName','Ash','Fork','Sail','Hawk'].slice(0,pvp?6:1).map((id,i)=>({id,name:id,cls:'soldier',cos:'',sk:''})),pvp?mode:'',{usSeed:42});P.enterGameHook();P.toastClear();
   if(mode==='understrip'){
    P.player.ui={bar:3,flare:2};P.usGiveWeapon(P.player,{id:Object.keys(P.US_WEAPONS)[0],r:'r',mods:[]})
   }
   if(mode==='casino')[P.player.x,P.player.y]=[...P.CAS_SEAT.values()][0].pos;
   P.hud(.6)
  },mode);
  await snap(mode);
  if(mode==='understrip'){
   await p.tap('#usSwap');
   assert.deepEqual(await p.evaluate(()=>[__pal.player.ui.flare,__pal.player.ui.bar,__pal.game.us.flares.length]),[1,3,1]);
   for(const [x,y] of [[1,0],[-1,0],[0,1],[0,-1]]){
    await p.evaluate(([x,y])=>{__pal.player.face={x,y}},[x,y]);
    await p.tap('#usUse');
    if(await p.evaluate(()=>__pal.player.ui.bar===2))break;
   }
   assert.equal(await p.evaluate(()=>__pal.player.ui.bar),2);
   await p.tap('#usWpn');assert.equal(await p.evaluate(()=>__pal.player.wSel),0);
   await p.evaluate(()=>{__pal.player.hp-=50;__pal.toastClear()});
   await p.tap('#usDrink');assert.equal(await p.evaluate(()=>__pal.player.uj),2);
   await p.tap('#usSwap');
   await p.evaluate(()=>{const P=__pal;P.usDropLoot(P.player.x,P.player.y,{kind:'salvage',sal:12});P.hud(.2)});
   await snap('take');assert.equal(await p.isVisible('#usOtherN'),false);
   assert.equal(await p.textContent('#armLab'),'TAKE');await p.tap('#armBtn');
   assert.equal(await p.evaluate(()=>__pal.player.sal),12);
   await p.evaluate(()=>{const P=__pal;P.toastClear();P.game.us.lift=5;P.game.us.log=[[0,9,70,3]];P.hud(.2)});
   await snap('lift')
  }
  if(mode==='base'){
   await p.tap('#skipBtn');await p.waitForFunction(()=>__pal.game.phase==='raid');
   await snap('battle');assert.equal(await p.isVisible('#core2M'),true)
  }
  if(mode==='casino'){
   assert.equal(await p.textContent('#casAction'),'SIT');
   await p.evaluate(()=>{const P=__pal;[P.player.x,P.player.y]=[...P.CAS_SEAT.values()].find(v=>v.m).pos;P.hud(.2)});
   await snap('machine');assert.equal(await p.textContent('#casAction'),'PLAY')
  }
  if(mode==='ffa'){
   assert.equal(await p.locator('#board li').count(),6);assert.equal(await p.isVisible('#bmBtn'),false);
   await p.evaluate(()=>{__pal.player.alive=false;__pal.player.rt=8;__pal.hud(.6)});
   await snap('respawn');await p.tap('#respawnJobs [data-nc=sniper]');
   assert.equal(await p.evaluate(()=>__pal.player.nextShow),'sniper')
  }
 }
 assert.deepEqual(errors,[]);await p.close();console.log('PASS',width)
 }
 console.log('errors: none')
 }finally{await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1})

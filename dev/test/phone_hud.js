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
 const snap=async name=>{
  await p.waitForTimeout(180);
  const result=await p.evaluate(()=>{
   const rect=el=>{const {left:l,top:t,right:r,bottom:b,width:w,height:h}=el.getBoundingClientRect();return{l,t,r,b,w,h}};
   const boxes={},issues=[],land=innerWidth>innerHeight;
   for(const selector of ['#top>.phase','#chatBtn','#pauseBtn','#tipText','#toast.on','#feed','#armBtn','#rollBtn','#phoneMap','#phoneSlot','#buildBtn']){
    if(selector==='#phoneMap'&&!document.body.classList.contains('cityHud'))continue;
    const el=document.querySelector(selector);if(!el)continue;
    const a=rect(el);if(!a.w||!a.h)continue;
    if(a.l<(land?59:12)||a.r>innerWidth-(land?59:12)||a.t<(land?8:47))issues.push(selector+' unsafe');
    if(selector==='#phoneSlot'){
      if(a.b>innerHeight/2-90)issues.push('centre');
      continue
    }
    for(const [key,b] of Object.entries(boxes))if(a.l<b.r&&a.r>b.l&&a.t<b.b&&a.b>b.t)issues.push(key+' vs '+selector);
    boxes[selector]=a
   }
   for(const id of ['skipBtn','qmCommand','pauseBtn','chatBtn','tipText','toast']){
    const el=document.getElementById(id),a=rect(el);if(!a.w||!a.h||id==='toast'&&!el.classList.contains('on'))continue;
    const hit=document.elementFromPoint(a.l+a.w/2,a.t+a.h/2);
    if(id==='toast'?hit.id!=='game':a.w<44||a.h<44||!el.contains(hit))issues.push(id+' hit '+hit.id);
   }
   return {issues,boxes}
  });
  await p.screenshot({path:out+'/'+width+'-'+name+'.png'});
  assert.deepEqual(result.issues,[],name+' '+JSON.stringify(result))
 };
 const start=async()=>{await p.tap('[data-go=solo]');await p.tap('#startBtn');await p.waitForSelector('body.phoneCombat #skipBtn')};
 await start();await snap('yard');
 await p.tap('#tipText');assert.equal(await p.isVisible('#tipText'),false);
 await p.tap('#qmCommand');assert.equal(await p.getAttribute('#qmCommand','data-m'),'DEFEND');
 await p.tap('#pauseBtn');await p.tap('#pSetBtn');
 const slider=p.locator('#igSet #sHudFade');await slider.scrollIntoViewIfNeeded();
 const bar=await slider.boundingBox();await p.touchscreen.tap(bar.x+bar.width*.6,bar.y+bar.height/2);
 await p.waitForTimeout(100);
 assert.equal(await slider.inputValue(),'30');
 await p.screenshot({path:out+'/'+width+'-setting.png'});
 await p.tap('#igDone');await p.tap('#resumeBtn');
 await snap('faded');
 await p.reload();await p.waitForFunction(()=>window.__pal);await inset();await start();
 assert.equal(await p.evaluate(()=>getComputedStyle(document.querySelector('#kit')).opacity),'0.7');
 await p.evaluate(()=>{const s=document.querySelector('#sHudFade');s.value=0;s.dispatchEvent(new Event('input'))});
 await p.tap('#skipBtn');
 await p.evaluate(()=>{const P=__pal;P.spawnBoss('butcher');P.feed('Rab +1','#ffe39a');P.hud(.6)});
 await snap('boss');assert.match(await p.textContent('#toast .tt'),/RED LANE/);
 await p.evaluate(()=>{const P=__pal;P.pick.mode='blackout';P.newGame([{id:'solo',name:'Test',cls:'soldier',cos:'',sk:''}],'');P.enterGameHook();P.feed('Rab +1','#ffe39a');P.hud(.6)});
 await snap('city');
 assert.deepEqual(errors,[]);await p.close();console.log('PASS',width)
 }
 console.log('errors: none')
 }finally{await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1})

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

 await p.addStyleTag({content:'@media(orientation:landscape){body.phoneCombat{--edge-r:59px;--edge-l:59px;--edge-b:21px}} @media(orientation:portrait){body.phoneCombat{--edge-b:34px}}'});
 const snap=async (name)=>{
  await p.waitForTimeout(200);
  const boxes=await p.evaluate(()=>{
   let obj={};
   for(let id of ['rollBtn','nadeBtn','abBtn','sprBtn','armBtn','moveRest','aimRest','buildBtn']){
    const el=document.getElementById(id),r=el.getBoundingClientRect();
    if(!r.width&&!r.x)continue;
    const x=r.x+r.width/2,y=r.y+r.height/2;
    obj[id]=[x,y,r.width,r.height,document.elementFromPoint(x,y)?.closest('button,canvas')?.id];
   }
   return obj;
  });
  for(const id of ['rollBtn','nadeBtn','armBtn','abBtn','sprBtn'])if(boxes[id]){
    const [x,y,w,h,hit]=boxes[id];assert.equal(hit,id,name);assert(w>=56&&h>=56);
    assert(x+w/2<=width-(width>height?59:0)&&y+h/2<=height-(width>height?21:34));
  }
  await p.screenshot({path:out+'/'+name+'.png'});return boxes
 };
 await p.tap('[data-go=solo]');await p.tap('#startBtn');await p.waitForTimeout(350);
  await p.evaluate(()=>{const P=__pal;P.game.phase='build';P.game.timer=100;P.player.x=P.core.i+.5;P.player.y=P.core.j+1.5;P.hud(.6)});
  const a=await snap(width+'-build');
  await p.evaluate(()=>{const P=__pal;P.startRaid();P.hud(.6)});
  const z=await snap(width+'-raid');
  for(const id of ['rollBtn','nadeBtn','abBtn']){
    assert.deepEqual(a[id],z[id]);assert.equal(a[id][4],id);assert(a[id][2]>=56)
  }
  assert.equal(a.armBtn[4],'armBtn');assert(!z.armBtn);
  for(const id of ['moveRest','aimRest'])assert.equal(a[id][4],'game');
  const c=await p.context().newCDPSession(p);
  const point=(xy,id)=>({x:xy[0],y:xy[1],id});
  const finger=(type,...touchPoints)=>c.send('Input.dispatchTouchEvent',{type,touchPoints});
  const t=point(z.aimRest,1);
  await finger('touchStart',t);t.x+=35;await finger('touchMove',t);
  const n=await p.evaluate(()=>__pal.player.nades);
  await finger('touchStart',t,point(z.nadeBtn,2));
  await finger('touchEnd');
  await p.waitForTimeout(120);
  assert.equal(await p.evaluate(()=>__pal.player.nades),n-1);
  await finger('touchStart',point(z.moveRest,1));await finger('touchStart',point(z.moveRest,1),point(z.rollBtn,2));await finger('touchEnd');
  assert(await p.evaluate(()=>__pal.player.dgCd>0));
  for(const cls of ['sniper','quartermaster','grenadier']){
   await p.evaluate(cls=>{const P=__pal;P.newGame([{id:'solo',name:'Test',cls,cos:'',sk:''}],'');P.enterGameHook();P.hud(.6)},cls);
   const q=await snap(width+'-'+cls);
   for(const id of ['rollBtn','nadeBtn'])assert.deepEqual(q[id],a[id]);
   if(cls==='sniper')assert.deepEqual(q.abBtn,a.abBtn);
   if(cls==='quartermaster')assert.deepEqual(q.sprBtn.slice(0,4),a.abBtn.slice(0,4));
   if(cls==='grenadier')assert(!q.sprBtn&&!q.abBtn);
  }
  for(const mode of ['blackout','understrip']){
   await p.evaluate(mode=>{const P=__pal;P.pick.mode=mode;P.newGame([{id:'solo',name:'Test',cls:'soldier',cos:'',sk:''}],'');P.enterGameHook();P.hud(.6)},mode);
   const q=await snap(width+'-'+mode);
   for(const id of ['rollBtn','nadeBtn'])assert.deepEqual(q[id],a[id]);
  }
  assert.deepEqual(errors,[]);await p.close();
  console.log('PASS',width);
 }
 console.log('errors: none');
 }finally{await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1})

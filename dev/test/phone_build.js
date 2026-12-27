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
 await p.tap('[data-go=solo]');await p.tap('#startBtn');await p.waitForTimeout(350);
 const tap=async id=>{await p.tap('#'+id,{timeout:2500});await p.waitForTimeout(110)};
 const shot=async name=>p.screenshot({path:out+'/'+width+'-'+name+'.png'});
 const check=async()=>{
  const boxes=await p.evaluate(()=>['bmBtn','pWall','pDoor','c0','c1','c2','buildBtn','skipBtn','armBtn','rollBtn','abBtn','nadeBtn'].flatMap(id=>{
   const el=document.getElementById(id),r=el.getBoundingClientRect();
   return r.width?[{id,x:r.left,y:r.top,w:r.width,h:r.height,hit:document.elementFromPoint(r.left+r.width/2,r.top+r.height/2)?.closest('button')?.id}]:[];
  }));
  const guides=await p.evaluate(()=>['moveRest','aimRest'].map(id=>{
   const r=document.getElementById(id).getBoundingClientRect();return [r.x,r.y];
  }));
  for(const a of boxes){
   for(const [x,y] of guides){
    const dx=Math.max(0,a.x-x,x-a.x-a.w),dy=Math.max(0,a.y-y,y-a.y-a.h);
    assert(Math.hypot(dx,dy)>=57,width+' '+a.id+' touches a stick guide');
   }
   if(a.id!=='skipBtn'){
    assert(a.w>=44&&a.h>=44&&a.x>=0&&a.x+a.w<=width&&a.y+a.h<=height,JSON.stringify(a));
    assert.equal(a.hit,a.id,width+' '+a.id);
   }
   for(const q of boxes)if(q!==a)assert(a.x+a.w<=q.x||q.x+q.w<=a.x||a.y+a.h<=q.y||q.y+q.h<=a.y,JSON.stringify([a,q]));
  }
  return boxes[0]
 };
 const btn=await check();
 await tap('pWall');assert.equal(await p.evaluate(()=>__pal.game.piece),'door');await shot('door');
 await tap('pDoor');assert.equal(await p.evaluate(()=>__pal.game.piece),'wall');
 for(let i of [1,2,0]){await tap('c'+i);assert.equal(await p.evaluate(()=>__pal.game.sel),i)}
 const pos=await p.evaluate(()=>{
  const P=__pal,p=P.player;
  for(let j=3;j<P.N-2;j++)for(let i=3;i<P.N-2;i++){
   p.x=i-.5;p.y=j+.5;p.face={x:1,y:0};
   const t=P.buildEval(p,i,j,0,false);
   if(t.ok&&t.act==='PLACE'&&!P.solidTileHook(i-1,j)){P.hud(.6);return [j*P.N+i,p.mats[0],t.cost]}
  }
 });
 assert(pos);
 await tap('buildBtn');
 const built=await p.evaluate(k=>[!!__pal.walls[k],__pal.player.mats[0]],pos[0]);
 assert.deepEqual(built,[true,pos[1]-pos[2]]);
 await p.evaluate(k=>{const P=__pal;P.walls[k].hp-=20;P.player.bcd=0;P.hud(.6)},pos[0]);
 await shot('repair');await tap('buildBtn');
 assert(await p.evaluate(k=>__pal.walls[k].hp===__pal.walls[k].max,pos[0]));
 await p.evaluate(()=>{__pal.startRaid();__pal.hud(.6)});
 await p.waitForTimeout(180);
 assert(!await p.isVisible('#buildBtn'));assert.deepEqual(await check(),btn);
 await tap('bmBtn');assert(await p.isVisible('#buildBtn'));await check();await shot('reopen');
 await tap('bmBtn');assert(!await p.isVisible('#buildBtn'));
 await p.evaluate(()=>{__pal.game.phase='build';__pal.game.timer=60;__pal.hud(.6)});
 assert(await p.isVisible('#buildBtn'));await check();
 await tap('bmBtn');assert(!await p.isVisible('#buildBtn'));
 await tap('bmBtn');assert(await p.isVisible('#buildBtn'));
 assert.deepEqual(errors,[]);await p.close();console.log('PASS',width);
 }
 console.log('errors: none');
 }finally{await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1})

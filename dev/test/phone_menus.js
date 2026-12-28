// Every menu, overlay and secondary screen on five phone sizes, with real safe-area insets (Chrome's override, so the
// page's own env(safe-area-inset-*) rules run). Each control must scroll to a spot where a thumb can hit it, be at
// least 44 px, stay inside the safe area and hold its words. Serve a local debug build on PORT.
//   SCENES=pause,locker  only those screens     SIZES=852,393  only those widths     REPORT=1  list faults, never fail
const {chromium}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs');
const site='http://127.0.0.1:'+(process.env.PORT||8080)+'/',out=process.env.COMBAT_SHOTS||__dirname+'/out',REPORT=!!process.env.REPORT;
const only=(process.env.SCENES||'').split(',').filter(Boolean),widths=(process.env.SIZES||'').split(',').filter(Boolean).map(Number);
// a stand-in account server: nothing leaves this computer
const ME='aaaaaaaa-aaaa-4aaa-aaaa-aaaaaaaaaaaa',PAL='bbbbbbbb-bbbb-4bbb-bbbb-bbbbbbbbbbbb',user={id:ME,email:'player@example.invalid',is_anonymous:false,user_metadata:{pw:true}};
const enc=o=>Buffer.from(JSON.stringify(o)).toString('base64url'),session={access_token:'e30.'+enc({sub:ME})+'.test',refresh_token:'fixture',expires_at:Math.floor(Date.now()/1000)+3600,user};
const profiles=[{id:ME,username:'LongUserName_16',cos:'gold|tophat|galaxy|skull'},{id:PAL,username:'WWWWWWWWWWWWWWWW',cos:'neonclown|glitch|plasma|none'}];
const locker={owned:['skin:std','hat:class','hat:cap','trail:std','fx:none','skin:desert','skin:urban','skin:gold','hat:tophat','trail:galaxy','fx:skull','bg:dawn'],eq:{skin:'gold',hat:'tophat',trail:'galaxy',fx:'skull'},cases:7,bag:{afterglow:2,halloween:5},shards:1509,prog:1,sp:65,spTotal:171,spProg:3,skills:{},st:{raids:212,wins:41,drops:3190,endless:12,hardWins:3},imported:true};
const at=new Date(Date.now()-36e5).toISOString(),rpc={get_my_locker:()=>locker,social_state:()=>({friends:[{...profiles[1],since:at}],incoming:[{id:5,user:profiles[1],at}],outgoing:[{id:6,user:profiles[1],at}],notes:[{id:1,kind:'friend_request',data:{},created_at:at,seen_at:null,user:{id:PAL,username:profiles[1].username}}],unseen:1,is_anonymous:false}),notes_seen:()=>({seen:1})};
const fulfil=async r=>{const q=r.request(),u=new URL(q.url()),path=u.pathname;let data={},status=200;
 if(path==='/auth/v1/user')data=user;else if(path==='/rest/v1/profiles')data=u.searchParams.has('username')?[profiles[1]]:profiles;
 else if(path==='/rest/v1/lobbies')data=[];
 else if(path.startsWith('/rest/v1/rpc/')&&rpc[path.slice(13)])data=rpc[path.slice(13)]();
 else{status=404;data={message:'not in the fixture'}}
 await r.fulfill({status,contentType:'application/json',body:JSON.stringify(data)})};

const G=(fn,arg)=>p=>p.evaluate(fn,arg);
const page=(id,then)=>async p=>{await p.evaluate(id=>{__pal.showPage(id)},id);if(then)await then(p)};
const sheet=tab=>page('solo',async p=>{await p.evaluate(t=>document.querySelector('#homeRows [data-setup='+t+']').click(),tab)});
const cat=c=>page('locker',p=>p.evaluate(c=>{document.querySelector('#lockTabs [data-cat='+c+']').click();const t=document.querySelector('#lockGrid .collectionToggle[aria-expanded=false]');if(t)t.click()},c));
const crew=n=>['host','g1','g2','g3','g4','g5'].slice(0,n).map((id,i)=>({id,name:['WWWWWWWWWWWW','Rook','Captain','Ash','Nightingale','Q'][i],cls:['soldier','quartermaster','sniper','grenadier','soldier','sniper'][i],cos:'',sk:'',ready:i%2===0,team:i%2?'b':'a',plat:i%2?'desk':'web'}));
const room=(mode,pvp='coop')=>p=>p.evaluate(({mode,pvp,crew})=>{const P=__pal;P.pick.pvp=pvp;P.NET.mode=mode;P.NET.code='QK7W';P.NET.inGame=false;P.NET.roster=crew;P.showPage('lobby');document.querySelector('[data-lc=soldier]').click()},{mode,pvp,crew:crew(6)});
const run=(o={})=>p=>p.evaluate(o=>{const P=__pal;P.demo=false;P.pick.mode=o.mode||'10';P.newGame([{id:'solo',name:'LongName12345',cls:o.cls||'soldier',cos:'',sk:''},...(o.pvp?[{id:'b',name:'Rival',cls:'soldier',cos:'',sk:''}]:[])],o.pvp||'');P.enterGameHook();P.player.sal=o.sal??900;P.hud(.6)},o);
const armory=(tab,cls)=>async p=>{await run({cls,sal:700})(p);await p.keyboard.press('e');await p.waitForSelector('#armory:not([hidden])');await p.evaluate(tab=>document.getElementById(tab).click(),tab)};
const over=win=>async p=>{await run()(p);await p.evaluate(win=>{const P=__pal,g=P.game;P.locker.cloud=false;P.locker.owned=P.locker.owned.filter(i=>i!=='bg:dawn');P.locker.st.raids=0;P.locker.st.wins=0;g.time=600;g.wave=5;g.waves=5;g.won=win;if(win){g.bossLog=['demolisher'];g.bosses=1}g.phase='over';P.showOver()},win);await p.waitForSelector('#over:not([hidden])');await p.evaluate(()=>document.getElementById('overRewards').click())};
const modal=id=>page('tables',p=>p.evaluate(id=>document.getElementById(id).click(),id));
const friends=tab=>page('solo',p=>p.evaluate(t=>{document.getElementById('friendsBtn').click();document.querySelector('[data-ft='+t+']').click()},tab));
const SCENES={
 play:[page('solo'),'#menu'],'setup-map':[sheet('map'),'#setupSheet'],'setup-length':[sheet('rules'),'#setupSheet'],'setup-class':[sheet('job'),'#setupSheet'],'setup-mods':[sheet('mods'),'#setupSheet'],
 multiplayer:[page('multi'),'#menu'],'room-host':[room('host'),'#menu'],'room-guest':[room('guest'),'#menu'],'room-battle':[room('host','base'),'#menu'],
 classes:[page('classes',p=>p.evaluate(()=>__pal.idxTab('classes'))),'#menu'],raiders:[page('classes',p=>p.evaluate(()=>__pal.idxTab('raiders'))),'#menu'],bosses:[page('classes',p=>p.evaluate(()=>__pal.idxTab('bosses'))),'#menu'],
 'locker-skins':[cat('skin'),'#menu'],'locker-tracers':[cat('trail'),'#menu'],'locker-milestones':[cat('ms'),'#menu'],
 skills:[page('skills'),'#menu'],tables:[page('tables'),'#menu'],'tables-rules':[modal('tbRulesBtn'),'#tbRules'],settings:[page('settings'),'#menu'],account:[page('account'),'#menu'],
 friends:[friends('friends'),'#friendsDrop'],requests:[friends('requests'),'#friendsDrop'],mail:[friends('mail'),'#friendsDrop'],
 'save-export':[page('settings',p=>p.evaluate(()=>document.getElementById('sExport').click())),'#saveOv'],'save-import':[page('settings',p=>p.evaluate(()=>document.getElementById('sImport').click())),'#saveOv'],
 pause:[async p=>{await run()(p);await p.evaluate(()=>__pal.togglePause())},'#pause'],
 'pause-crew':[async p=>{await run()(p);await p.evaluate(crew=>{const N=__pal.NET;N.mode='host';N.inGame=true;N.code='QK7W';N.roster=crew;__pal.togglePause()},crew(6))},'#pause'],
 'pause-ffa':[async p=>{await run({pvp:'ffa'})(p);await p.evaluate(()=>__pal.togglePause())},'#pause'],
 'pause-settings':[async p=>{await run()(p);await p.evaluate(()=>{__pal.togglePause();document.getElementById('pSetBtn').click()})},'#igSet'],
 'armory-upgrades':[armory('armUpTab','soldier'),'#armory'],'armory-ammo':[armory('armAmmoTab','sniper'),'#armory'],
 'results-win':[over(true),'#over'],'results-loss':[over(false),'#over'],
 'case-one':[page('locker',p=>p.evaluate(()=>{const P=__pal;P.locker.cloud=false;P.openCaseUI('supply',1)})),'#caseOv',async p=>{await p.waitForSelector('#caseIntro:not([hidden])');await p.click('#caseIntro');await p.waitForSelector('#caseDone:not([hidden])',{timeout:15000})}],
 'case-five':[page('locker',p=>p.evaluate(()=>{const P=__pal;P.locker.cloud=false;P.openCaseUI('supply',5)})),'#caseOv',async p=>{await p.waitForSelector('#caseIntro:not([hidden])');await p.click('#caseIntro');await p.waitForSelector('#caseSkip:not([hidden])',{timeout:9000});await p.click('#caseSkip');await p.waitForSelector('#caseDone:not([hidden])',{timeout:15000})}],
};
const reset=p=>p.evaluate(()=>{const P=__pal,$=id=>document.getElementById(id);if(!$('caseOv').hidden)P.closeCaseOpening();if(!$('saveOv').hidden)$('saveClose').click();for(const b of document.querySelectorAll('.tbModal:not([hidden]) [data-close]'))b.click();if(!$('friendsDrop').hidden)$('friendsClose').click();
 P.NET.mode='solo';P.NET.inGame=false;P.NET.roster=[];P.NET.code='';P.pick.pvp='coop';P.locker.cloud=true;P.demo=true;P.toMenu()});

const audit=(p,root,safe)=>p.evaluate(({root,safe})=>{
 const R=document.querySelector(root),faults=[],W=innerWidth,H=innerHeight;
 const name=e=>(e.id?'#'+e.id:e.tagName.toLowerCase()+(typeof e.className==='string'&&e.className?'.'+e.className.trim().split(/\s+/)[0]:''))+' "'+(e.getAttribute('aria-label')||e.textContent||e.placeholder||'').trim().replace(/\s+/g,' ').slice(0,24)+'"';
 const shown=e=>{const r=e.getBoundingClientRect();return r.width>1&&r.height>1&&e.checkVisibility({checkOpacity:true,checkVisibilityCSS:true})};
 const tops=[...R.querySelectorAll('*')].filter(e=>e.scrollTop).map(e=>[e,e.scrollTop]);
 for(const e of R.querySelectorAll('button,input,textarea,summary,a[href]')){
  if(!shown(e)||e.type==='file')continue;
  const t=e.closest('label')||e;t.scrollIntoView({block:'center',inline:'center'});
  const r=t.getBoundingClientRect(),b=e.type==='range'?e.getBoundingClientRect():r;
  if(b.width<43.5||b.height<43.5)faults.push(`small ${Math.round(b.width)}x${Math.round(b.height)} ${name(e)}`);
  if(r.left<safe.left-1||r.right>W-safe.right+1||r.top<safe.top-1||r.bottom>H-safe.bottom+1)faults.push(`outside safe area ${name(e)} ${[r.left,r.top,r.right,r.bottom].map(Math.round)}`);
  const h=document.elementFromPoint(r.left+r.width/2,r.top+r.height/2);
  if(!e.disabled&&!(h&&(t.contains(h)||h.contains(t)&&h.tagName==='LABEL')))faults.push(`covered ${name(e)} by ${h?name(h):'nothing'}`);
 }
 for(const [e,n] of tops)e.scrollTop=n;
 for(const e of R.querySelectorAll('*')){
  if(e.closest('svg')||!shown(e)||e.closest('[aria-hidden=true]'))continue;const s=getComputedStyle(e),own=[...e.childNodes].some(n=>n.nodeType===3&&n.textContent.trim());
  if(own&&parseFloat(s.fontSize)<11.9)faults.push(`tiny ${s.fontSize} ${name(e)}`);
  if(own&&!e.closest('.reel')&&e.scrollWidth>e.clientWidth+1&&e.clientWidth&&s.display!=='inline'&&s.overflowX!=='auto'&&e.tagName!=='TEXTAREA')faults.push(`cut off ${e.scrollWidth}>${e.clientWidth} ${name(e)}`);
  if(own&&e.tagName==='BUTTON'&&e.scrollHeight>e.clientHeight+1)faults.push(`cut off below ${e.scrollHeight}>${e.clientHeight} ${name(e)}`);
 }
 const wide=[...R.querySelectorAll('*'),R].filter(e=>shown(e)&&/auto|scroll/.test(getComputedStyle(e).overflowX)&&e.scrollWidth>e.clientWidth+2&&!e.matches('.msRow,#caseBoxes'));
 for(const e of wide)faults.push(`scrolls sideways ${name(e)}`);
 return faults
},{root,safe});

// thumbs only: every tab, a map, a buy, an equip, turning the phone with a menu open, and typing with the keyboard up
const flow=async(p,width,height,safe)=>{
 const at=()=>p.evaluate(()=>document.getElementById('menu').dataset.page),see=s=>p.waitForSelector(s+':not([hidden])');
 await reset(p);
 for(const [nav,pg] of [['multi','multi'],['locker','locker'],['skills','skills'],['tables','tables'],['classes','classes'],['settings','settings'],['solo','solo']]){await p.tap('[data-nav='+nav+']');assert.equal(await at(),pg)}
 // the whole PLAY page is on one screen: four choices and the button, nothing covering them
 const play=await p.evaluate(({bottom})=>[...document.querySelectorAll('#homeRows .setupRow,#startBtn')].map(e=>{const r=e.getBoundingClientRect(),h=document.elementFromPoint(r.x+r.width/2,r.y+r.height/2);return r.bottom<=innerHeight-bottom&&e.contains(h)}),safe);
 assert.deepEqual(play,[true,true,true,true,true],'PLAY fits one screen '+play);
 await p.tap('#homeRows [data-setup=map]');await see('#setupSheet');await p.tap('#mapCards .mapCard:nth-child(2)');await p.tap('#setupDone');assert.match(await p.textContent('#homeRows [data-setup=map]'),/RIVERBEND/);
 await p.tap('#homeRows [data-setup=job]');await p.tap('#setupSheet [data-c=sniper]');await p.tap('#setupDone');assert.match(await p.textContent('#homeRows [data-setup=job]'),/SNIPER/);
 await p.evaluate(()=>{__pal.pick.map='yard';__pal.locker.cloud=false});
 await p.tap('[data-nav=locker]');await p.tap('#lockTabs [data-cat=hat]');await p.tap('#lockGrid .item:not(.lock):not(.eq)');assert.notEqual(await p.evaluate(()=>__pal.locker.eq.hat),'tophat');
 // a run: buy damage, then turn the phone with the armory, the pause menu and its settings open
 await run()(p);await p.evaluate(()=>{__pal.player.sal=100});await p.keyboard.press('e');await see('#armory');await p.tap('#armUpTab');await p.tap('#armRows .arow button');assert.equal(await p.evaluate(()=>__pal.player.up.d),1);
 const inside=async s=>{await p.waitForTimeout(150);const bad=await p.evaluate(s=>[...document.querySelectorAll(s)].filter(e=>e.checkVisibility()).filter(e=>{e.scrollIntoView({block:'center'});const r=e.getBoundingClientRect();return r.left<0||r.right>innerWidth||r.top<0||r.bottom>innerHeight||!e.contains(document.elementFromPoint(r.x+r.width/2,r.y+r.height/2))}).map(e=>e.id||e.textContent),s);assert.deepEqual(bad,[],s+' after turning')};
 const turn=()=>{const v=p.viewportSize();return p.setViewportSize({width:v.height,height:v.width})};
 await turn();await inside('#armory button:not(:disabled)');await turn();await p.tap('#armClose');
 await p.evaluate(()=>__pal.togglePause());await see('#pause');await turn();await inside('#pause button');await p.tap('#pSetBtn');await see('#igSet');await turn();await inside('#igDone');await p.tap('#igDone');await p.tap('#resumeBtn');assert.equal(await p.evaluate(()=>__pal.game.paused),false);
 await p.evaluate(()=>{__pal.togglePause()});await p.tap('#quitBtn');assert.equal(await at(),'solo');
 // the keyboard takes about 300 px upright, 200 sideways; the box you type in must stay in view and uncovered
 const kb=async(open,sel)=>{await p.setViewportSize({width,height});await open(p);await p.tap(sel);await p.setViewportSize({width,height:height-(width>height?200:300)});await p.waitForTimeout(150);
  const r=await p.evaluate(s=>{const e=document.querySelector(s);if(document.activeElement!==e)return'lost focus';e.scrollIntoView({block:'center'});const r=e.getBoundingClientRect(),h=document.elementFromPoint(r.x+r.width/2,r.y+r.height/2);return parseFloat(getComputedStyle(e).fontSize)<16?'text under 16 px':r.top<0||r.bottom>innerHeight?'off screen '+[r.top,r.bottom,innerHeight]:h===e?'':'covered by '+(h&&(h.id||h.className))},sel);
  assert.ok(!r,sel+' with the keyboard up: '+r);await p.evaluate(()=>document.activeElement.blur())};
 await p.evaluate(()=>{__pal.locker.cloud=true});
 await kb(page('multi'),'#mCode');await kb(room('host'),'#lChatIn');await reset(p);await kb(page('account'),'#aUser');await kb(page('tables'),'#tbCode');await kb(friends('friends'),'#friendName');
 await p.setViewportSize({width,height});
};

(async()=>{
 fs.mkdirSync(out,{recursive:true});
 const b=await chromium.launch({executablePath:process.env.CHROMIUM||undefined}),report={};let bad=0;
 try{
 await Promise.all([[[852,393],[375,667]],[[393,852],[667,375]],[[932,430]]].map(async list=>{for(const [width,height] of list){
  if(widths.length&&!widths.includes(width))continue;
  const c=await b.newContext({viewport:{width,height},isMobile:true,hasTouch:true,deviceScaleFactor:+(process.env.DPR||1),serviceWorkers:'block'}),p=await c.newPage(),errors=[];p.on('pageerror',e=>errors.push(e.message));
  const land=width>height,small=Math.min(width,height)===375,safe=small?{top:land?0:20,left:0,right:0,bottom:0}:land?{top:0,left:59,right:59,bottom:21}:{top:59,left:0,right:0,bottom:34};
  await (await c.newCDPSession(p)).send('Emulation.setSafeAreaInsetsOverride',{insets:safe});
  await p.route('**/*',r=>{const u=r.request().url();return u.startsWith(site)?r.continue():/supabase\.co\/(auth|rest)\//.test(u)?fulfil(r):r.abort()});
  await p.addInitScript(s=>localStorage.setItem('palisade.auth.v1',JSON.stringify(s)),session);
  await p.goto(site+'debug.html?debug=1&cloud=1');await p.waitForFunction(()=>window.__pal&&__pal.acct.state==='full',null,{timeout:15000});p.setDefaultTimeout(8000);
  for(const [name,[open,root,after]] of Object.entries(SCENES)){
   if(only.length&&!only.includes(name))continue;
   try{await reset(p);await open(p);if(after)await after(p);await p.waitForTimeout(260);
    assert.equal(await p.isVisible(root),true,root+' is not showing');
    await p.screenshot({path:`${out}/${width}-${name}.png`});
    const f=[...new Set(await audit(p,root,safe))];if(f.length){bad+=f.length;report[width+' '+name]=f}
   }catch(e){bad++;report[width+' '+name]=['ERROR '+e.message.split('\n')[0]]}
  }
  if(!only.length||only.includes('flow'))try{await flow(p,width,height,safe)}catch(e){bad++;report[width+' flow']=['ERROR '+e.message.split('\n').slice(0,9).join(' | ')]}
  if(errors.length){bad+=errors.length;report[width+' page errors']=errors}
  await c.close();console.log('DONE',width)
 }}));
 }finally{await b.close()}
 fs.writeFileSync(out+'/menus.json',JSON.stringify(report,null,1));
 for(const [k,v] of Object.entries(report))console.log(k+'\n  '+v.slice(0,REPORT?6:40).join('\n  ')+(REPORT&&v.length>6?`\n  … ${v.length} in all`:''));
 if(bad&&!REPORT)throw new Error(bad+' faults');
 console.log(bad?'faults: '+bad:'errors: none')
})().catch(e=>{console.error(e.message);process.exitCode=1});

// v0.12.6 recorded effects: every take decodes and lines up in both file formats, sounds come from the side they happen on,
// the middle stays the middle, walls and distance dull them, loud fights stay under the limit, and a failed download falls
// back to the synthesized sounds. The game runs on an offline audio context, so the test reads the samples players would hear.
const {chromium}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs'),{ready}=require('./lib.js');
const SR=48000,URL=`http://localhost:${process.env.PORT||8080}/debug.html?debug=1`;
const src=fs.readFileSync(__dirname+'/../src/js/03-audio.js','utf8'),map=JSON.parse(fs.readFileSync(__dirname+'/../audio/sfx/sfx-map.json','utf8'));
(async()=>{
  // a sound with a recording also has a synthesized version to fall back on
  for(const n in map.s)assert.ok(src.includes(`case'${n}':`),n+' has no synthesized fallback');
  const b=await chromium.launch({executablePath:process.env.CHROMIUM||undefined,args:['--autoplay-policy=no-user-gesture-required']});
  const open=async block=>{const p=await b.newPage(),errs=[];p.on('pageerror',e=>errs.push(e.message));p.errs=errs;
    for(const u of block||[])await p.route('**/'+u+'*',r=>r.abort());
    await p.addInitScript(({SR})=>{window.__made=0;window.AudioContext=window.webkitAudioContext=function(){window.__made++;return window.__oc=new OfflineAudioContext(2,SR*40,SR)};
      const X=OfflineAudioContext.prototype,rs=X.resume,go=X.startRendering;let on=false;X.startRendering=function(){on=true;return go.call(this)};X.resume=function(){return on?rs.call(this):Promise.resolve()};   // the game resumes a sleeping context on a tap; an offline one can't be, before it starts
      const o=OfflineAudioContext.prototype.createOscillator;window.__osc=0;OfflineAudioContext.prototype.createOscillator=function(){window.__osc++;return o.call(this)}},{SR});
    await p.goto(URL);await ready(p);await p.mouse.click(5,5);return p};

  // 1. both formats: each take starts where the list says it does, and none is silent
  const takes=async p=>{await p.waitForFunction(()=>__pal.smp.buf,null,{timeout:30000});return p.evaluate(()=>{const P=__pal,B=P.smp.buf,d=B.getChannelData(0),r=B.sampleRate,bad=[];let n=0;
    for(const k in P.SFX_MAP.s)for(const[at,len,g]of P.SFX_MAP.s[k]){n++;const a=Math.round((at+P.smp.shift)*r);let pk=0,before=0,first=-1;for(let i=a;i<a+len*r;i++)pk=Math.max(pk,Math.abs(d[i]));
      for(let i=a-.03*r|0;i<a-.004*r;i++)before=Math.max(before,Math.abs(d[i]));for(let i=a;i<a+len*r;i++)if(Math.abs(d[i])>pk*.1){first=(i-a)/r;break}
      if(!(pk>.4)||before>.06||first>.04||!(g>0&&g<3))bad.push([k,pk.toFixed(2),before.toFixed(3),first.toFixed(3),g])}
    return{n,bad,shift:P.smp.shift,dur:B.duration,ch:B.numberOfChannels}})};
  const [m4a,ogg]=await Promise.all([open(),open(['sfx.m4a'])]);
  const [A,O]=await Promise.all([takes(m4a),takes(ogg)]);console.log('m4a',JSON.stringify(A));console.log('ogg',JSON.stringify(O));
  for(const x of[A,O]){assert.deepEqual(x.bad,[]);assert.ok(x.n>=100);assert.equal(x.ch,1);assert.ok(Math.abs(x.shift)<.06)}

  // 2. what comes out of the speakers. Each step plays at its own moment on the offline clock
  const steps=[['right','boom',6,-6],['left','boom',-6,6],['mid','boom',0,0],['ahead','boom',-5,-5],['near','rifle',1,-1],['far','rifle',11,-11],['siren','siren',-6,6],
    ['synthRight','lock',5,-5],['fight','*'],['soft','step',0,0]];
  const r=await m4a.evaluate(async({steps,SR})=>{const P=__pal,ac=P.AC;P.newGame(null,null);P.demo=false;P.enterGameHook();
    const G=P.game;for(const k in P.walls)P.walls[k]=null;const me=P.player,x=me.x,y=me.y;G.paused=false;
    steps.forEach(([id,n,dx,dy],i)=>ac.suspend(1+i*3).then(()=>{me.x=x;me.y=y;G.paused=false;
      if(n==='*')for(const q of['boom','bigboom','shotgun','sniper','zap','hit2','collapse','ar','smg','rocket'])P.sfx(q,x+.5,y,true);
      else P.sfx(n,x+dx,y+dy,true);G.paused=true;ac.resume()}));
    G.paused=true;const B=await ac.startRendering(),L=B.getChannelData(0),R=B.getChannelData(1),o={};
    steps.forEach(([id],i)=>{const a=Math.round((1+i*3)*SR),e=a+SR*2.8|0;let l=0,r=0,pk=0,hi=0,p1=0;for(let k=a;k<e;k++){l+=L[k]*L[k];r+=R[k]*R[k];pk=Math.max(pk,Math.abs(L[k]),Math.abs(R[k]));const m=L[k]+R[k];hi+=(m-p1)*(m-p1);p1=m}
      o[id]={l:Math.sqrt(l/SR),r:Math.sqrt(r/SR),pk,bright:Math.sqrt(hi/(l+r+1e-12))}});return o},{steps,SR});
  const db=(a,b)=>20*Math.log10(a/b);for(const k in r)console.log(k.padEnd(11),'R-L',db(r[k].r,r[k].l).toFixed(1)+' dB','peak',r[k].pk.toFixed(2),'brightness',r[k].bright.toFixed(3));
  assert.ok(db(r.right.r,r.right.l)>6,'a blast on the right is louder on the right');assert.ok(db(r.left.l,r.left.r)>6,'and on the left, on the left');
  for(const k of['mid','ahead','soft'])assert.ok(r[k].l>1e-4&&Math.abs(db(r[k].r,r[k].l))<.5,k+' stays in the middle');
  const n=db(r.near.r,r.near.l),f=db(r.far.r,r.far.l);assert.ok(n>1.5&&n<f,'a sound beside you is less to the side than a far one');
  assert.ok(db(r.siren.l,r.siren.r)>6&&db(r.synthRight.r,r.synthRight.l)>6,'warning cues come from their side too');
  assert.ok(r.far.bright<r.near.bright*.88,'distance dulls a gunshot');assert.ok(r.fight.pk<1,'a big fight stays under full scale');assert.ok(r.fight.pk>.5);

  // 3. no file, no silence: the synthesized version plays
  const none=await open(['sfx.m4a','sfx.ogg']);await none.waitForFunction(()=>!__pal.smp.loading);
  const syn=await none.evaluate(()=>{const P=__pal;P.newGame(null,null);P.demo=false;P.enterGameHook();P.game.paused=false;const a=window.__osc;P.sfx('pistol',P.player.x,P.player.y,true);return{buf:!!P.smp.buf,osc:window.__osc-a}});
  assert.deepEqual(syn,{buf:false,osc:1});
  for(const p of[m4a,ogg,none])assert.deepEqual(p.errs,[]);
  // 4. the published page and the offline cache know the file by its hash
  const page=fs.readFileSync(__dirname+'/../../index.html','utf8'),sw=fs.readFileSync(__dirname+'/../../sw.js','utf8');for(const e of['m4a','ogg']){const u=page.match(new RegExp(`sfx\\.${e}\\?v=[0-9a-f]{8}`));assert.ok(u&&sw.includes(u[0]),e+' is in the page and the media list')}
  await b.close();console.log('recorded effects ok, errors: none');
})().catch(e=>{console.error(e);process.exit(1)});

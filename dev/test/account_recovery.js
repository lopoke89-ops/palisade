// Real browser coverage for an unexpired JWT whose Auth user no longer exists.
const assert=require('node:assert/strict');
const {chromium}=require('playwright');
const {ready,quiet}=require('./lib');
const uid='missing-user',saved='saved-user';
const jwt=id=>'header.'+Buffer.from(JSON.stringify({sub:id})).toString('base64url')+'.signature';
const session=id=>({access_token:jwt(id),refresh_token:'refresh-'+id,expires_at:Math.floor(Date.now()/1000)+3600,user:{id,is_anonymous:false,email:'player@example.com',user_metadata:{pw:1}}});
const locker={owned:['skin:std','hat:class','trail:std','fx:none'],eq:{skin:'std',hat:'class',trail:'std',fx:'none'},shards:321,cases:4,bag:{},st:{raids:8},cloud:{id:uid,guest:false}};
const claim={uid,at:Date.now(),kind:'match',duration_s:60};
const authKey='palisade.auth.v1',claimKey='palisade.claims.v1';
const base='http://localhost:8080/debug.html?debug=1&cloud=1';
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROMIUM||undefined});
 try{
  for(const scenario of ['missing','expired','offline','healthy']){
   const context=await browser.newContext({viewport:{width:430,height:900}}),calls=[],errors=[];
   await context.route('https://puvjfhwxigxjpsvdwrwf.supabase.co/**',async route=>{
    const req=route.request(),url=new URL(req.url()),path=url.pathname;
    calls.push(path);let body={};try{body=req.postDataJSON()||{}}catch{}
    const send=(status,data)=>route.fulfill({status,contentType:'application/json',body:JSON.stringify(data)});
    if(path==='/auth/v1/user'){
     if(scenario==='offline')return send(503,{message:'Temporarily unavailable'});
     const valid=scenario==='healthy'||req.headers().authorization==='Bearer '+jwt(saved);
     return valid?send(200,session(saved).user):send(403,{code:'user_not_found',message:'User from sub claim in JWT does not exist'});
    }
    if(path==='/auth/v1/token')return url.searchParams.get('grant_type')==='password'?send(200,session(saved)):send(400,{error_code:'refresh_token_not_found'});
    if(path==='/rest/v1/profiles')return send(200,[{username:'SavedPlayer'}]);
    if(path==='/rest/v1/rpc/get_my_locker')return send(200,{...locker,shards:1816,cases:5,imported:true});
    if(path==='/rest/v1/rpc/claim_match_reward')return send(503,{message:'Retry later'});
    return send(200,[]);
   });
   const page=await context.newPage();page.on('pageerror',e=>errors.push(e.message));
   // Seed once, so a subsequent reload tests persisted recovery state rather than reseeding.
   await page.goto('http://localhost:8080/index.html');
   await page.evaluate(({s,locker,claim,authKey,claimKey})=>{
    localStorage.setItem(authKey,JSON.stringify(s));localStorage.setItem('palisade.locker.v1',JSON.stringify(locker));
    localStorage.setItem(claimKey,JSON.stringify({q:[claim]}));
   },{s:{...session(scenario==='healthy'?saved:uid),...(scenario==='expired'?{expires_at:1}:{})},locker,claim,authKey,claimKey});
   await page.goto(base);await ready(page);await page.evaluate(()=>__pal.showPage('account'));await quiet(page);
   if(scenario==='missing'||scenario==='expired'){
    assert.equal(await page.locator('#aInBox').isVisible(),true,'invalid session offers sign-in');
    assert.equal(await page.evaluate(()=>__pal.acct.s),null);
    assert.equal(await page.evaluate(()=>__pal.locker.shards),321,'device locker retained');
    assert.equal(await page.evaluate(()=>__pal.claims.length),1,'pending reward retained');
    assert.ok(!calls.some(p=>p.includes('/rpc/')),'no rewards or locker RPC before account verification');
    const backup=await page.evaluate(key=>JSON.parse(localStorage.getItem(key+'.recovery.missing-user')),authKey);
    assert.equal(backup.locker.shards,321);assert.equal(backup.claims[0].uid,uid);
    assert.ok(!JSON.stringify(backup).includes('refresh-'),'backup excludes credentials');
    await page.reload();await ready(page);await page.evaluate(()=>__pal.showPage('account'));
    assert.equal(await page.locator('#aInBox').isVisible(),true,'reload retains recovery form');
    assert.ok(!calls.includes('/auth/v1/signup'),'recovery does not create a replacement guest');
    await page.fill('#aInMail','player@example.com');await page.fill('#aInPw','test-password');
    await page.click('#aInBox button[type=submit]');await page.waitForFunction(()=>__pal.acct.state==='full');
    assert.equal(await page.evaluate(()=>__pal.locker.shards),1816,'saved account locker restored');
    assert.equal(await page.evaluate(()=>__pal.acct.name),'SavedPlayer');
    assert.equal(await page.evaluate(key=>localStorage.getItem(key+'.needsSignIn'),authKey),null);
    assert.equal(await page.evaluate(key=>JSON.parse(localStorage.getItem(key+'.recovery.missing-user')).claims.length,authKey),1,'old reward survives account switch in backup');
   }else if(scenario==='offline'){
    assert.equal(await page.evaluate(()=>__pal.acct.s.user.id),uid,'outage preserves session');
    assert.equal(await page.evaluate(()=>__pal.claims.length),1);
    assert.ok(!calls.some(p=>p.includes('/rpc/')));
   }else{
    assert.equal(await page.evaluate(()=>__pal.acct.state),'full');
    assert.equal(await page.evaluate(()=>__pal.locker.shards),1816);
    assert.ok(calls.indexOf('/auth/v1/user')<calls.indexOf('/rest/v1/rpc/get_my_locker'));
   }
   assert.deepEqual(errors,[]);console.log(scenario+': passed');await context.close();
  }
  console.log('Account recovery: errors: none');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});

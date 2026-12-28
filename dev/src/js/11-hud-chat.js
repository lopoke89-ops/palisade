/* ================= best record (this browser only) ================= */
const BEST_KEY='palisade.best.v3';
function loadBest(){try{return JSON.parse(localStorage.getItem(BEST_KEY)||'{}')||{}}catch(e){return{}}}
// one record per length and threat on the Yard (the keys from before maps), and per map and size elsewhere
// v0.9.2: and per modifier set (no modifiers keeps the old key)
const bestKey=(mode,diff,map,size,mods)=>(mode==='campaign'?'campaign':mode)+':'+diff+(mode!=='campaign'&&(map&&map!=='yard')||size==='xl'?':'+(mode==='campaign'?'all':map||'yard')+(size==='xl'?':xl':''):'')+(mods&&mods.length?'|'+modKey(mods):'');
function saveBest(held,dropped){try{const b=loadBest(),k=bestKey(game.mode,pick.diff,game.map,game.size,game.mods),o=b[k];if(!o||held>o.held||(held===o.held&&dropped>o.dropped)){b[k]={held,dropped,cls:player.C.name};localStorage.setItem(BEST_KEY,JSON.stringify(b))}}catch(e){}}
function showBest(){const m=myMods(coopMods()),b=loadBest()[bestKey(pick.mode,pick.diff,pick.map,pick.size,m)],el=$('best');if(!b){el.hidden=true;return}el.hidden=false;
  const w=m.length?` with ${m.length>2?m.length+' modifiers':modNames(m).map(n=>n.toLowerCase()).join(' + ')}`:'';
  el.textContent=pick.mode==='endless'?`Best endless on ${DIFF[pick.diff].name.toLowerCase()}${w}: ${b.held} raids held, ${b.dropped} raiders dropped (${b.cls.toLowerCase()}).`:`Best on ${DIFF[pick.diff].name.toLowerCase()}${w}: ${b.held} of ${pick.mode==='campaign'?CAMPAIGN.waves:pick.mode==='blitz'?BLITZ.waves:pick.mode} stages held, ${b.dropped} raiders dropped (${b.cls.toLowerCase()}).`}

/* ================= HUD ================= */
// v0.9.7.1: messages wait their turn instead of wiping each other. Phase messages (raids, POIs, the push, bosses, evacs)
// stay 6 s on a coloured band; minor ones 3.5 s. Both scale with Settings → Message time. A tap on the panel dismisses
// it; the latest phase message also stays in small type under the phase box until the next one.
let toastT=0,toastCur=null;const TOAST_Q=[];
const TOAST_PHASE=/RAID|BROKEN|UNDER ATTACK|HELD|LOST|NEXT ·|FIRST TARGET|FINAL|READY UP|BLITZ|EVAC|DESTROYER|POWER IS OUT|IS DOWN|CHAPTER|GAUNTLET|BOSS|BATTLE|TRUCE|LEFT BEHIND|CLAIM/;
function toastKind(big){const b=String(big||'').toUpperCase();if(!TOAST_PHASE.test(b))return'minor';
  return/LOST|FELL|LEFT BEHIND|POWER IS OUT/.test(b)?'bad':/HELD|BROKEN|IS DOWN|EVACUATED/.test(b)?'good':'threat'}
// Keep the network payload and full message history intact. Put actionable
// warnings ahead of objectives on phones, including boss introductions.
function phoneNotice(m){
  const cues=[
    [/red lane/i,'RED LANE · MOVE'],[/slow rockets/i,'DODGE THE RED LINE'],
    [/lightning rifle/i,'SPREAD OUT · FIND COVER'],[/chain line/i,'DODGE THE HARPOON'],
    [/dust trail/i,'MOVE OFF THE DUST TRAIL'],[/going for a bridge/i,'GET OFF THE BRIDGE'],
    [/jacket off/i,'DODGE THE CHARGE'],[/casing cracked/i,'AVOID THE DOORS AND GAS'],
    [/pilot ejects/i,'DROP THE PILOT OR SUIT'],[/field fails/i,'DODGE THE WHITE FLASH'],
    [/raiders are too close/i,'CLEAR RAIDERS TO REST']
  ];
  const cue=cues.find(([re])=>re.test(m.big+' '+m.small));
  if(m.big==='BATTLE')m.phoneText='BREAK THE ENEMY STAKE';
  else if(m.big==='TABLES'&&m.small)m.phoneText=/sign in|account/i.test(m.small)?'SIGN IN TO PLAY':'ONLINE PLAY REQUIRED';
  else if(cue){m.phoneText=cue[1];m.urgent=true;m.kind='threat'}
  else if(m.big.startsWith('POI UNDER ATTACK · '))m.phoneText='DEFEND '+m.big.slice(19);
  else if(m.big==='NEON SHRINE'&&m.small.startsWith('Rested'))m.phoneText='RESTED · JUICE REFILLED';
  else if(m.big==='SERVICE DOOR')m.phoneText='OPEN FROM OTHER SIDE'
}
function toast(big,small){if(demo)return;const m={big:String(big),small:small?String(small):'',kind:toastKind(big)};
  if(phoneCombat()){
    phoneNotice(m);
    if(m.urgent&&toastCur&&!toastCur.urgent){toastShow(m);return}
  }
  if(phoneCombat()&&toastCur&&toastCur.kind==='minor'&&m.kind!=='minor'){toastShow(m);return}
  if(!toastCur){toastShow(m);return}
  if(m.kind!=='minor'){const i=TOAST_Q.findIndex(q=>q.kind==='minor');if(i>=0)TOAST_Q.splice(i,0,m);else TOAST_Q.push(m)}else TOAST_Q.push(m);
  while(TOAST_Q.length>3){const i=TOAST_Q.findIndex(q=>q.kind==='minor');if(i<0)break;TOAST_Q.splice(i,1)}}
function toastShow(m){const el=$('toast');toastCur=m;el.textContent='';const t=document.createElement('span');t.className='tt';t.textContent=phoneCombat()&&m.phoneText||m.big;el.append(t);
  if(m.small){const s=document.createElement('small');s.textContent=m.small;el.append(s)}
  el.className='on '+(m.kind==='minor'?'minor':'phase '+m.kind);toastT=(m.kind==='minor'?3:4.5)*(cfg.msgTime||1);toastPlace();   // v0.9.7.3: 4.5 s / 3 s
  if(m.kind!=='minor'){const n=$('phaseNote');if(n){n.textContent=m.big;n.hidden=false}}}
function toastTick(dt){if(!toastCur)return;toastPlace();toastT-=dt;if(toastT>0)return;$('toast').classList.remove('on');toastCur=null;if(TOAST_Q.length)toastShow(TOAST_Q.shift())}
// v0.9.7.3: where the banner goes, from the live HUD: the top row between the vitals and the phase box on desktop,
// the top-left beside the mini-map on landscape phones, under the top bar (and tip) on portrait phones; and always
// below the boss bars where they would overlap (the bars keep their place)
// landscape boss strip width: centred, and its right end stays left of the phase box (v0.9.9: Delgado's button sits there)
const bossStripW=()=>Math.max(220,Math.min(460,W-420,2*((hud.phL||W-150)-8)-W));
// Reuse CSS safe areas for both canvas overlays. Re-read only on resize or mode change.
const phoneAlpha=()=>1-clamp(cfg.hudFade|0,0,50)/100;
let rail=null;
function phoneRail(){
  if(!document.body.classList.contains('phoneCombat'))return null;
  if(!rail||rail.w!==W||rail.h!==H)rail={w:W,h:H,slot:$('phoneSlot').getBoundingClientRect(),map:$('phoneMap').getBoundingClientRect()};
  return rail
}
window.addEventListener('resize',()=>{rail=null});
function bossBarsBox(){if(!Array.isArray(enemies))return null;const list=enemies.filter(e=>e.type==='boss'&&BOSSES[e.boss]),n=list.length;if(!n||demo||game.pvp)return null;
  if(phoneCombat()&&phoneRail()){const s=rail.slot;return{left:s.left,right:s.right,top:s.top,bottom:s.top+24}}
  if(H<=500&&W>H){if(n>=4){const w=Math.min(440,W-48);return{left:(W-w)/2-3,right:(W+w)/2+3,top:7,bottom:47}}const tot=bossStripW();return{left:(W-tot)/2,right:(W+tot)/2,top:8,bottom:29}}
  const y=Math.max(W<700?(hud.topB||110)+10:120,(hud.tipB||0)+10),w=Math.min(440,W-48),h=n>=4?40:n>2?23*n:32*n;return{left:(W-w)/2-3,right:(W+w)/2+3,top:y-3,bottom:y-3+h}}
let toastBox=null;
function toastPlace(){const el=$('toast');if(!toastCur||!el||!$('top'))return;
  if(phoneCombat()&&phoneRail()){const s=rail.slot;toastBox={left:s.left,right:s.right,top:s.top+(document.body.classList.contains('bossHud')?24:0),bottom:s.bottom};return}
  const q=s=>{const e=document.querySelector(s);return e?e.getBoundingClientRect():null},ph=q('#top .phase'),vt=$('top').querySelector('.vitals:not([hidden])')?q('#top .vitals'):null,tp=$('tip').hidden||!$('tipText').textContent?null:q('#tip');
  const land=H<=500&&W>H,vl=vt&&vt.top<H*.4?vt.right:0,deskRow=!land&&ph&&ph.left-vl>360;   /* v0.9.9: no health panel in matches, the row starts at the left edge */
  let left,right,top;
  if(deskRow){left=vl+16;right=ph.left-16;top=12}
  else if(land){const mm=typeof isCity==='function'&&isCity()&&typeof boMapBox==='function'?boMapBox():null;left=16;right=(mm?mm.x:ph?ph.left:W)-8;top=12}
  else{left=12;right=W-12;top=Math.max(q('#top').bottom,tp?tp.bottom:0)+8}
  const w=Math.min(640,Math.max(200,right-left)),x=Math.round(left+(right-left-w)/2);
  const bb=bossBarsBox();if(bb&&bb.left<x+w&&bb.right>x){const h=el.offsetHeight||90;if(top<bb.bottom&&top+h>bb.top)top=bb.bottom+6}
  const put=(x,w)=>{const sx=x+'px',sy=Math.round(top)+'px',sw=Math.round(w)+'px';if(el.style.left!==sx)el.style.left=sx;if(el.style.top!==sy)el.style.top=sy;if(el.style.width!==sw)el.style.width=sw;
    toastBox={left:x,right:x+w,top:Math.round(top),bottom:Math.round(top)+(el.offsetHeight||0)}};
  put(x,w);
  // pushed down onto the build kit (portrait phones with boss bars up): narrow to the room left of the kit column
  if(!deskRow&&!land){let kl=W,kt=H;for(const k of document.querySelectorAll('#kit > *')){if(k.hidden||k.closest('[hidden]'))continue;const r=k.getBoundingClientRect();if(!r.width)continue;kl=Math.min(kl,r.left);kt=Math.min(kt,r.top)}
    if(kl<x+w&&toastBox.bottom>kt-4){const w2=Math.max(200,kl-8-left);put(left,w2)}}}
const toastRect=()=>toastCur&&$('toast').classList.contains('on')?toastBox:null;
function toastClear(){TOAST_Q.length=0;toastCur=null;toastT=0;toastBox=null;const el=$('toast');if(el){el.className='';el.style.left=el.style.top=el.style.width=''}const n=$('phaseNote');if(n){n.textContent='';n.hidden=true}}
function feed(text,col){rec(['q',text,col]);feedLocal(text,col)}
function feedLocal(text,col){if(demo)return;const box=$('feed'),el=document.createElement('span');el.textContent=text;el.style.color=col;box.prepend(el);
  while(box.children.length>4)box.lastChild.remove();setTimeout(()=>el.classList.add('old'),5000);setTimeout(()=>el.remove(),5700)}
function feedClear(){const f=$('feed');f.textContent='';f.style.position=f.style.top=f.style.right=f.style.marginTop=''}   // v0.9.7.3: the Black Out placement goes too
/* ---- text chat: the host relays every line, so it reaches everyone in the lobby and in the game ---- */
const chatLines=[];let chatNew=false;
const chatOpen=()=>!$('chatBar').hidden;
function cleanChat(s){return String(s||'').replace(/[\u0000-\u001f\u007f\u200b-\u200f\u202a-\u202e\u2066-\u2069]/g,'').replace(/\s+/g,' ').trim().slice(0,120)}
function chatColor(id,team){
  if(game.pvp&&team&&TEAMS[team])return TEAMS[team].col;
  const p=players.get(id);if(p&&NET.inGame)return SLOTCOL[p.slot%6];
  const i=NET.roster.findIndex(r=>r.id===id);return SLOTCOL[Math.max(0,i)%6];
}
function addChat(id,name,text,team){
  const line={id,name:String(name||'?').slice(0,12),text,col:chatColor(id,team),t:performance.now()};
  chatLines.push(line);if(chatLines.length>40)chatLines.shift();
  for(const[boxId,lobby]of[['chatLog',false],['lChatLog',true]]){
    const box=$(boxId),li=document.createElement('li'),b=document.createElement('b'),sp=document.createElement('span');
    b.textContent=(id===myId?'YOU':line.name.toUpperCase());b.style.color=line.col;li.style.color=line.col;sp.textContent=text;li.append(b,sp);box.append(li);
    while(box.children.length>(lobby?40:8))box.firstChild.remove();
    if(lobby)box.scrollTop=box.scrollHeight;else setTimeout(()=>li.classList.add('old'),9000);
  }
  if(id!==myId){sfx('chat',undefined,undefined,true);if(!chatOpen()&&NET.inGame){chatNew=true;cls($('chatBtn'),'new',true)}}
}
function sendChat(raw){
  const text=cleanChat(raw);if(!text||NET.mode==='solo')return;
  if(NET.mode==='host')hostChat('host',text);else NET.toHost({t:'c',m:text});
}
const chatRate=new Map();
function hostChat(pid,raw){
  const text=cleanChat(raw);if(!text)return;
  const now=performance.now(),r=chatRate.get(pid)||[];while(r.length&&now-r[0]>6000)r.shift();if(r.length>=5)return;r.push(now);chatRate.set(pid,r);
  const who=NET.roster.find(x=>x.id===pid),name=who?who.name:'?',team=(players.get(pid)||who||{}).team||'';
  NET.sendAll({t:'c',id:pid,n:name,m:text,tm:team});addChat(pid,name,text,team);
}
function openChat(){
  if(NET.mode==='solo'||!playing())return;
  for(const k in keys)keys[k]=false;mouse.down=false;freeSticks();
  $('chatBar').hidden=false;$('chat').classList.add('open');chatNew=false;cls($('chatBtn'),'new',false);
  const i=$('chatIn');i.value='';i.focus();
}
function closeChat(){$('chatBar').hidden=true;$('chat').classList.remove('open');$('chatIn').blur()}
function clearChat(){chatLines.length=0;$('chatLog').textContent='';$('lChatLog').textContent='';chatRate.clear();closeChat()}
// v0.9.3.9: Settings > Show tips during games. Tips are the how-to hints; toasts (bosses, rewards, IS BACK) always show.
function setTip(t){
  if(phoneCombat()&&t){
    if(t.startsWith('Walk up to a free seat'))t='Find an open seat';
    else if(t.startsWith('Stand next'))t=blackout()?'Prepare for the attack':'Stand by wood to gather';
    else if(t.startsWith('Face a tile'))t='Aim and tap PLACE';
    else if(t.startsWith('Ring the CORE'))t='Add a DOOR to your wall';
    else if(t.startsWith('Tap DRINK'))t='Tap DRINK to heal';
    else if(t.startsWith('CHAPTER 1'))t='Prepare at the core';
    else if(t.startsWith('NEON SHRINE'))t='Tap REST at the shrine';
    else if(t.startsWith('A MERCHANT'))t='Tap TRADE for upgrades';
    else if(t.startsWith('THE BOSS GATE'))t='Rest before the gate';
    else if(t.startsWith('YOUR SALVAGE'))t='Collect lost salvage';
    else if(t.startsWith('Free-for-all'))t='Use cover to reload';
    else if(t.startsWith("You're "))t='Defend your stake';
  }
  const show=!!t&&cfg.tips!==false;$('tip').hidden=!show;$('tipText').textContent=show?t:'';$('tip').classList.toggle('skip',show&&understrip())}
$('tip').addEventListener('click',()=>phoneCombat()&&!understrip()?setTip(''):usTipSkip());   // THE UNDERSTRIP's tips are skippable
const txt=(el,v)=>{if(el._v!==v){el._v=v;el.textContent=v}};
const cls=(el,c,on)=>{if(el.classList.contains(c)!==on)el.classList.toggle(c,on)};
const hid=(el,on)=>{on=!!on;if(el.hidden!==on)el.hidden=on};   // re-setting hidden counts as a page change and restyles every frame
const SLOTCOL=['#8fb58a','#a9bccb','#d0b077','#c29ac4','#86c0b8','#d08f78'];
// the desktop key bar says what the keys do right now
function keyBar(){
  if(touchMode)return;if(padMode)return padBar();const p=player,PV=game.pvp,K=(k,t)=>`<span class="kb"><kbd>${k}</kbd>${t}</span>`,a=[K('WASD','move'),K('MOUSE',p.gun&&p.gun.clickCd?'aim, click or hold to fire':p.gun&&p.gun.burst?'aim, hold to fire bursts':'aim, hold to fire'),K('G','grenade'),K('V','roll')];if(p.C&&p.C.sprint)a.push(K('SHIFT','sprint'));
  if(p.gun&&p.gun.mag)a.push(K('R','reload'));
  if(understrip())a.push(K('C','drink'),K('SPACE',p.uSel==='flare'?'throw flare':'barricade'),K('F','switch item'),K('E','rest · trade · door'));   // THE UNDERSTRIP
  else{if(PV!=='ffa'&&cfg.build)a.push(K('SPACE','build'),K('1 2 3','material'),K('F','door'));
  if(PV!=='ffa')a.push(K('B','build kit'));
  if(shopOpen(p))a.push(K('E','armory'))}
  if(game.phase==='build'&&NET.mode!=='guest')a.push(K('ENTER',PV?'start battle':'start raid'));
  if(NET.mode!=='solo')a.push(K('T','chat'));
  a.push(K('ESC','pause'));
  if(hasAbility(p))a.splice(3,0,K('Q',p.cls==='sniper'?'stealth':'rocket'));
  const h=a.join(''),el=$('keys');if(el._h!==h){el._h=h;el.innerHTML=h}
}
// v0.9.2.1: the same bar with controller buttons (they follow the player's own button changes)
function padBar(){
  const p=player,PV=game.pvp,K=(k,t)=>k==='—'?'':`<span class="kb"><kbd>${k}</kbd>${t}</span>`,a=[K(glyph(PB.LS),'move'),K(glyph(PB.RS),'aim'),K(padKey('fire'),'fire'),K(padKey('nade'),'grenade')];
  a.push(K(padKey('roll'),'roll'));
  if(hasAbility(p))a.push(K(padKey('special'),p.cls==='sniper'?'stealth':'rocket'));else if(p.C&&p.C.sprint)a.push(K(padKey('special'),'sprint'));
  if(understrip())a.push(K(padKey('kit'),'drink'),K(padKey('build'),p.uSel==='flare'?'throw flare':'barricade'),K(padKey('piece'),'switch item'),K(padKey('armory'),'rest · trade · door'));
  else{if(PV!=='ffa'&&cfg.build)a.push(K(padKey('build'),'build'),K(padKey('matPrev')+' '+padKey('matNext'),'material'),K(padKey('piece'),'door'));
  if(PV!=='ffa')a.push(K(padKey('kit'),'build kit'));
  if(shopOpen(p))a.push(K(padKey('armory'),'armory'))}
  if(game.phase==='build'&&NET.mode!=='guest')a.push(K(padKey('start'),PV?'start battle':'start raid'));
  a.push(K(glyph(PB.MENU),'pause'));
  const h=a.join(''),el=$('keys');if(el._h!==h){el._h=h;el.innerHTML=h}
}
function mateRows(){
  const box=$('mates'),mates=[...players.values()].filter(p=>p!==player&&(!game.pvp||(game.pvp==='base'&&p.team===player.team)));
  while(box.children.length<mates.length){const d=document.createElement('div');d.className='meter mate';d.innerHTML='<span class="lab"></span><div class="track"><i></i></div><b></b>';box.append(d)}
  [...box.children].forEach((row,n)=>{const p=mates[n];row.hidden=!p;if(!p)return;
    txt(row.children[0],p.name.toUpperCase()+(game.bo&&game.bo.stage==='ready'&&p.boReady?' ✓':''));row.children[1].firstChild.style.transform=`scaleX(${Math.max(0,p.hp/p.max)})`;row.children[1].firstChild.style.background=SLOTCOL[p.slot%6];
    txt(row.children[2],p.alive?String(Math.ceil(p.hp)):'DOWN');cls(row,'alarm',!p.alive)});
}
// Names and item details share the safe message space on phones.
function modeCue(name,info,col){
  const el=$('modeCue');hid(el,!name);if(!name)return;
  txt($('cueName'),name);txt($('cueInfo'),info||'');
  if(el.dataset.tint!==(col||'')){el.dataset.tint=col||'';el.style.color=col||''}
}
function hud(dt){
  if(phoneCombat()){
    cls(document.body,'cityHud',blackout());
    cls(document.body,'bossHud',!game.pvp&&enemies.some(e=>e.type==='boss'&&BOSSES[e.boss]));   // banners step below the boss bars
    cls(document.body,'casinoHud',casino());
    cls(document.body,'spawnHud',game.pvp==='ffa'&&!player?.alive);

    if(game.gathered>0&&$('tipText').textContent==='Stand by wood to gather')setTip('');
    if($('tipText').textContent==='Prepare at the core'&&!$('armory').hidden)setTip('');
  }
  toastTick(dt);
  const p=player;if(!p)return;
  const rj=game.pvp==='ffa'&&!game.job&&!p.alive&&game.phase!=='over';if($('respawnJobs').hidden===rj){hid($('respawnJobs'),!rj);if(rj)syncJobPick()}
  $('hpF').style.transform=`scaleX(${Math.max(0,p.hp/p.max)})`;txt($('hpN'),p.alive?String(Math.ceil(p.hp)):'DOWN');cls($('hpM'),'alarm',!p.alive);
  mateRows();
  hud.t=(hud.t||0)-dt;if(hud.t<=0){hud.t=.5;const b=$('top').getBoundingClientRect().bottom;{const ph=document.querySelector('#top .phase');if(ph)hud.phL=ph.getBoundingClientRect().left}if(b>0){hud.topB=b;const v=Math.round(b+10)+'px';if($('tip').style.top!==v)$('tip').style.top=v}
    const tp=$('tip');hud.tipB=tp.hidden||!$('tipText').textContent?0:tp.getBoundingClientRect().bottom}
  if($('tipText').textContent&&(game.pvp==='ffa'&&game.time>9||game.pvp==='base'&&game.phase==='raid'))setTip('');
  if(casino()){casHud();return}   // v0.10.0
  const PV=game.pvp,clock=t=>{const s=Math.max(0,Math.ceil(t));return`${Math.floor(s/60)}:${String(s%60).padStart(2,'0')}`};
  hid($('qmM'),!!PV||!!qm.gone);hid($('coreM'),PV==='ffa'||phoneCombat()&&understrip());hid($('core2M'),PV!=='base');hid($('board'),PV!=='ffa');hid($('salv'),PV==='ffa');
  syncQMControls();
  if(!PV){$('qmF').style.transform=`scaleX(${Math.max(0,qm.hp/qm.max)})`;txt($('qmN'),qm.alive?String(Math.ceil(qm.hp)):'DOWN');cls($('qmM'),'alarm',!qm.alive)}
  if(PV!=='ffa'){txt($('coreL'),PV?(phoneCombat()?'OURS':'STAKE'):isCity()?'COMMAND':'CORE');$('coreF').style.transform=`scaleX(${Math.max(0,core.hp/core.max)})`;txt($('coreN'),String(Math.max(0,Math.ceil(core.hp))));
    cls($('coreM'),'alarm',core.flash>0||core.hp/core.max<.3);$('coreF').style.background=PV?(TEAMS[p.team]||TEAMS.a).col:''}
  if(PV==='base'&&cores[p.team==='a'?1:0]){txt($('core2L'),phoneCombat()?'THEIRS':'ENEMY');const ec=cores[p.team==='a'?1:0];$('core2F').style.transform=`scaleX(${Math.max(0,ec.hp/ec.max)})`;$('core2F').style.background=(TEAMS[ec.team]||TEAMS.b).col;txt($('core2N'),String(Math.max(0,Math.ceil(ec.hp))))}
  const lab=$('phaseLab'),host=NET.mode!=='guest';
  if(phoneCombat()&&PV)cls(lab,'evac',false);
  if(PV==='base'){
    let mine=0,theirs=0;for(const o of players.values())if(o.team===p.team)mine+=o.kills;else theirs+=o.kills;
    if(game.phase==='build'){txt(lab,'TRUCE');cls(lab,'raid',false);txt($('phaseVal'),phoneCombat()?`${clock(game.timer)} · ${TEAMS[p.team].name} TEAM`:`${clock(game.timer)} until the battle`);hid($('skipBtn'),!host);txt($('skipLab'),'START BATTLE')}
    else{txt(lab,'BATTLE');cls(lab,'raid',true);txt($('phaseVal'),phoneCombat()?`${TEAMS[p.team].name} · ${mine} vs ${theirs}`:`${TEAMS[p.team].name} ${mine} · ${TEAMS[p.team==='a'?'b':'a'].name} ${theirs} drops`);$('skipBtn').hidden=true}
  }else if(PV==='ffa'){
    txt(lab,W<700||phoneCombat()?'FFA':'FREE-FOR-ALL');cls(lab,'raid',true);txt($('phaseVal'),phoneCombat()?`${clock(game.timer)} · FIRST TO ${game.goal}`:`${clock(game.timer)} left · first to ${game.goal}`);hid($('skipBtn'),true);
    const rows=[...players.values()].sort((a,b)=>b.kills-a.kills||a.deaths-b.deaths).slice(0,6),bd=$('board'),sig=rows.map(o=>o.id+o.kills).join();
    if(bd._sig!==sig){bd._sig=sig;bd.textContent='';for(const o of rows){const li=document.createElement('li');if(o===p)li.className='me';const n=document.createElement('span');n.textContent=o===p?'YOU':o.name.toUpperCase();const b=document.createElement('b');b.textContent=o.kills;li.append(n,b);bd.append(li)}}
  }
  else if(understrip())usHudPhase(lab,host);   // THE UNDERSTRIP
  else if(blackout())boHudPhase(lab,host);   // v0.9.7
  else if(game.phase==='build'){txt(lab,campaign()?`CH ${game.chapter+1} · BUILD`:'BUILD');cls(lab,'raid',false);txt($('phaseVal'),campaign()?`${clock(game.timer)} · ${MAP.short} · ${game.wave===12?'final evacuation':`raid ${game.wave%3+1}/3`}`:`${clock(game.timer)} until raid ${game.wave+1}`);hid($('skipBtn'),!host);txt($('skipLab'),'START RAID')}
  else if(game.fb&&!game.fb.done){const F=game.fb,ev=!!F.evac;txt(lab,F.mapEvac?`CH ${F.ch+1} · EVAC`:ev?'EVACUATE':F.gauntlet?(W<700?`WAVE ${F.wave}/6`:`GAUNTLET · WAVE ${F.wave}/6`):W<700?'BLITZ':'FINAL BLITZ');cls(lab,'raid',true);cls(lab,'evac',ev);   // v0.9.4.0
    txt($('phaseVal'),ev?(p.out?`${clock(F.t)} · you're out`:`${clock(F.t)} · get to the green ring`):F.gauntlet?`${clock(Math.max(0,F.t-GAUNTLET.evac))} to the evac · ${liveBosses()} up`:`${clock(F.t)} · boss ${Math.min(F.n,F.max)}/${F.max}`);$('skipBtn').hidden=true}
  else{txt(lab,campaign()?`CH ${game.chapter+1} · RAID ${(game.wave-1)%3+1}/3`:isFinite(game.waves)?`RAID ${game.wave}/${game.waves}`:`RAID ${game.wave}`);cls(lab,'evac',false);cls(lab,'raid',true);txt($('phaseVal'),`${campaign()?MAP.short+' · ':''}${enemies.length+(NET.mode==='guest'?game.qn:game.queue.length)} raiders left`);$('skipBtn').hidden=true}
  for(let m=0;m<3;m++){
    const c=$('c'+m),locked=m>0&&!!(nodes.find(n=>n.type===m)||{}).locked&&p.mats[m]===0;
    txt($('n'+m),locked?(m===1?'R2':'R4'):String(p.mats[m]));cls(c,'sel',game.sel===m);cls(c,'locked',locked);
  }
  cls($('pWall'),'sel',game.piece==='wall');cls($('pDoor'),'sel',game.piece==='door');
  const US1=understrip();hid($('usKit'),!US1);if(US1)usKitHud(p);else $('usCard').hidden=true;
  const mobileKit=phoneCombat()&&!US1&&PV!=='ffa',expanded=mobileKit?phoneStripOpen():cfg.build;
  cls($('kit'),'nobuild',!expanded||PV==='ffa'||US1);
  cls($('kit'),'phoneBuild',mobileKit);
  const kitButton=$('bmBtn');
  hid(kitButton,PV==='ffa'||US1);
  txt($('bmLab'),mobileKit?'BUILD':cfg.build?'BUILD ON':'BUILD OFF');
  cls(kitButton,'off',!expanded);
  if(kitButton.getAttribute('aria-pressed')!==String(expanded))kitButton.setAttribute('aria-pressed',String(expanded));
  if(cfg.build&&PV!=='ffa'&&!US1){const t=buildTarget(p,game.sel,game.piece==='door'),b=$('buildBtn');
    txt($('buildAct'),t.ok?(mobileKit&&t.act==='DOOR'?'PLACE':t.act):(t.act==='SOLID'?'SOLID':mobileKit?'BLOCKED':'BUILD'));
    const sub=t.ok?MAT[t.mat].name+' · '+t.cost:t.reason;
    txt($('buildSub'),mobileKit&&!t.ok&&!sub.startsWith('Need ')?'':sub);
    if(mobileKit&&b.title!==sub)b.title=sub;
    if(!mobileKit&&b.title)b.removeAttribute('title');
    cls(b,'no',!t.ok)}
  txt($('salN'),String(p.sal|0));
  const phone=phoneCombat(),ab=$('armBtn'),shopPhase=shopOpen(p);
  const loot=phone&&shopPhase&&US1&&usLootAt(p);
  if(phone){
    const label=loot&&usLootLabel(loot);
    modeCue(label&&label.name,label&&label.line,label&&label.col)
  }
  const use=phone&&shopPhase?(US1?(loot?'TAKE':usUseHere(p)):nearStake(p)?'ARMORY':''):'';
  hid(ab,phone?!use:!shopPhase);
  if(shopPhase){const near=nearStake(p),afford=UPG.some(U=>p.up[U.k]<ARM_MAX&&p.sal>=U.cost[p.up[U.k]])||!game.pvp&&((game.dellLv|0)<ARM_MAX&&p.sal>=DELL_UP.cost[game.dellLv|0]||ammoMode()&&p.sal>=(p.ammoEq.some(Boolean)?75:150));
    if(US1){const u=phone?use:usUseHere(p);txt($('armLab'),u||'USE');cls(ab,'far',!u);cls(ab,'pulse',u==='TRADE'&&afford)}else{txt($('armLab'),'ARMORY');cls(ab,'far',!near);cls(ab,'pulse',near&&afford)}}
  keyBar();
  if(!$('armory').hidden&&armorySig(p)!==armSig)renderArmory()
  txt($('nadeN'),String(p.nades));cls($('nadeBtn'),'empty',p.nades<=0);
  const abb=$('abBtn'),hasAb=hasAbility(p);if(abb.hidden===hasAb)abb.hidden=!hasAb;
  if(hasAb){const a=p.ab|0,snipe=p.cls==='sniper';txt($('abLab'),snipe?'STEALTH':'ROCKET');
    txt($('abN'),snipe?(a>0?Math.ceil(a/10)+'s':a<0?(-a)+'s':'READY'):String(Math.max(0,a)));cls(abb,'on',snipe&&a>0);cls(abb,'empty',snipe?a<0:a<=0)}
  {const rb=$('rollBtn'),on=rolling(p),cd=p.dgCd||0;hid(rb,casino());txt($('rollN'),on?'GO':cd>0?Math.ceil(cd)+'s':'READY');cls(rb,'on',on);cls(rb,'empty',!on&&cd>0)}   // v0.11.0
  const sb=$('sprBtn');hid(sb,!p.C.sprint);if(p.C.sprint){const on=p.sprT>0,cd=p.sprCd||0;txt($('sprN'),on?'GO':cd>0?Math.ceil(cd)+'s':'READY');cls(sb,'on',on);cls(sb,'empty',!on&&cd>0)}
  if(phone){
    commandIcon('roll','ROLL',p.dgCd,US1?US.rollCd-(usHas(p,'p_backstep')?.5:0):ROLL.cd);
    commandIcon('nade','NADE',p.ncd,p.C.nadeCd*(p.perk||PERK0).reload*(hasMod('frenzy')?.5:1));
    if(hasAb){
      if(p.cls==='sniper')commandIcon('ab','STEALTH',-p.ab,ABIL.stealth.cd);
      else commandIcon('ab','ROCKET',p.rkCd,ABIL.rocket.cd);
    }
    if(p.C.sprint)commandIcon('spr','SPRINT',p.sprCd,SPRINT.dur+SPRINT.cd-.4*((p.perk||PERK0).stride|0));
    if(use)commandIcon('arm',use);
  }
}


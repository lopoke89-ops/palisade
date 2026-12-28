/* ================= input ================= */
let touchMode=CONTROLS==='touch'||!XBOX&&MQ('(pointer: coarse)');   // Settings > CONTROLS can force it either way
const keys={},mouse={x:0,y:0,down:false,seen:false,pulls:0};
const stickMove={id:null,ox:0,oy:0,vx:0,vy:0,mag:0},stickAim={id:null,ox:0,oy:0,vx:0,vy:0,mag:0},SR=56;
function stickSet(s,x,y){let dx=x-s.ox,dy=y-s.oy;const l=Math.hypot(dx,dy);if(l>SR){dx*=SR/l;dy*=SR/l}s.vx=dx/SR;s.vy=dy/SR;s.mag=Math.min(1,l/SR)}
cv.addEventListener('pointerdown',e=>{
  initAudio();
  if(e.pointerType==='mouse'||NOFINGER){touchMode=false;mouse.seen=true;mouse.x=e.clientX;mouse.y=e.clientY;if(e.button===0){mouse.down=true;mouse.pulls=(mouse.pulls+1)&255}else if(e.button===2&&playing()&&!overlayOpen()&&!casino())localRoll();return}   // v0.11.0: the right button rolls
  touchMode=true;const s=e.clientX<W*.45?stickMove:stickAim;if(s.id!==null)return;
  s.id=e.pointerId;s.ox=e.clientX;s.oy=e.clientY;s.vx=s.vy=s.mag=0;try{cv.setPointerCapture(e.pointerId)}catch(_){}
  e.preventDefault();
});
cv.addEventListener('pointermove',e=>{
  if(e.pointerType==='mouse'||NOFINGER){mouse.x=e.clientX;mouse.y=e.clientY;mouse.seen=true;return}
  if(e.pointerId===stickMove.id)stickSet(stickMove,e.clientX,e.clientY);
  if(e.pointerId===stickAim.id)stickSet(stickAim,e.clientX,e.clientY);
});
const endP=e=>{if(e.pointerType==='mouse'||NOFINGER){mouse.down=false;return}for(const s of[stickMove,stickAim])if(e.pointerId===s.id){s.id=null;s.vx=s.vy=s.mag=0}};
cv.addEventListener('pointerup',endP);cv.addEventListener('pointercancel',endP);cv.addEventListener('lostpointercapture',endP);
const freeSticks=()=>{for(const s of[stickMove,stickAim]){s.id=null;s.vx=s.vy=s.mag=0}mouse.down=false};
// Safari can hand a touch to text selection or a system gesture and never tell the canvas it ended.
cv.addEventListener('touchstart',e=>e.preventDefault(),{passive:false});
cv.addEventListener('touchmove',e=>e.preventDefault(),{passive:false});
addEventListener('touchend',e=>{if(!e.touches.length)freeSticks()},{passive:true});
addEventListener('touchcancel',e=>{if(!e.touches.length)freeSticks()},{passive:true});
document.addEventListener('selectstart',e=>{if(!(e.target&&e.target.closest&&e.target.closest('input,textarea')))e.preventDefault()});
addEventListener('pointerdown',e=>{if(e.target&&e.target.closest&&e.target.closest('input'))return;try{const sel=getSelection();if(sel&&sel.rangeCount&&!sel.isCollapsed)sel.removeAllRanges()}catch(_){}},true);
cv.addEventListener('contextmenu',e=>e.preventDefault());
// v0.9.7.2: browsers keep sound off until the first tap, click or key. Unlock it on the first one anywhere (it used to
// wait for the game canvas or a menu tab, so the menu music stayed silent until you changed pages)
for(const ev of['pointerdown','touchend','click','keydown'])addEventListener(ev,()=>{if(!AC||AC.state!=='running')initAudio()},{capture:true,passive:true});
addEventListener('keydown',e=>{
  if(e.target&&e.target.tagName==='INPUT'){if(e.key==='Escape'&&e.target.id==='chatIn'){e.preventDefault();closeChat()}return}
  const k=e.key.toLowerCase();keys[k]=true;
  if((k==='e'||k==='u')&&!$('armory').hidden){closeArmory();return}
  if(k==='p'||k==='escape'){if(!$('armory').hidden)return;if(playing())togglePause();return}
  if(!playing()||overlayOpen())return;
  if((k==='t'||k==='/')&&NET.mode!=='solo'){e.preventDefault();keys[k]=false;openChat();return}
  if(casino()){if(k==='e'||k==='u'||k==='enter'){if(player.seat)tbSheet(true);else casSit()}if(['arrowup','arrowdown','arrowleft','arrowright',' '].includes(k))e.preventDefault();return}   // v0.10.0: in the casino, E sits (no building, no weapons)
  if(understrip()&&(k==='c'||k==='f'||k==='1'||k==='2')){if(k==='c')localDrink();else if(k==='f')usItemSwap();else localSwap(+k-1);return}   // 1 and 2: the class gun, the second weapon   // THE UNDERSTRIP: C drinks, F picks the item
  if(k===' '){e.preventDefault();localBuild()}
  else if(k==='1'||k==='2'||k==='3')game.sel=+k-1;
  else if(k==='f')game.piece=game.piece==='wall'?'door':'wall';
  else if(k==='q'&&hasAbility(player))localAbility();   // the soldier's rocket, the sniper's stealth (co-op)
  else if(k==='g'||k==='q')localNade();
  else if(k==='shift')localSprint();
  else if(k==='v')localRoll();
  else if(k==='r')localReload();
  else if(k==='enter'&&boReadyPress()){}   // v0.9.7.1
  else if(k==='enter'&&game.phase==='build'&&NET.mode!=='guest')startRaid();
  else if(k==='b')toggleBuild();
  else if(k==='h')setQMMode(qm.mode==='defend'?'follow':'defend');
  else if(k==='u'||k==='e')tryArmory();
  if(['arrowup','arrowdown','arrowleft','arrowright'].includes(k))e.preventDefault();
});
addEventListener('keyup',e=>{keys[e.key.toLowerCase()]=false});
addEventListener('blur',()=>{for(const k in keys)keys[k]=false;mouse.down=false});
document.addEventListener('visibilitychange',()=>{freeSticks();if(document.hidden&&playing()&&!game.paused&&NET.mode==='solo')togglePause()});
function localReload(){const p=player;if(!p||!p.alive||!p.gun.mag||p.ammo>=p.gun.mag)return;if(NET.mode==='guest')NET.toHost({t:'rl'});else p.rlReq=true}
function tapBtn(el,fn){el._tap=fn;el.addEventListener('pointerdown',e=>{e.preventDefault();e.stopPropagation();initAudio();fn()});el.addEventListener('keydown',e=>{if(e.key==='Enter'||e.key===' '){e.preventDefault();fn()}})}
const live=fn=>()=>{if(playing()&&!overlayOpen())fn()};
[0,1,2].forEach(m=>tapBtn($('c'+m),live(()=>{game.sel=m})));
// On phones only the current piece is visible. Its whole tile switches to the other piece.
tapBtn($('pWall'),live(()=>{game.piece=phoneCombat()?'door':'wall'}));
tapBtn($('pDoor'),live(()=>{game.piece=phoneCombat()?'wall':'door'}));
tapBtn($('buildBtn'),live(localBuild));tapBtn($('nadeBtn'),live(localNade));tapBtn($('sprBtn'),live(localSprint));tapBtn($('rollBtn'),live(localRoll));tapBtn($('abBtn'),live(localAbility));
tapBtn($('skipBtn'),live(()=>{if(boReadyPress())return;if(game.phase==='build'&&NET.mode!=='guest')startRaid()}));
tapBtn($('pauseBtn'),()=>{if(playing())togglePause()});
$('chatBtn').addEventListener('click',e=>{e.preventDefault();initAudio();chatOpen()?closeChat():openChat()});
cv.addEventListener('pointerdown',()=>{if(chatOpen())closeChat()},true);
$('chatBar').addEventListener('submit',e=>{e.preventDefault();sendChat($('chatIn').value);closeChat()});
for(const b of $('chatBar').querySelectorAll('.quick button'))tapBtn(b,()=>{sendChat(b.textContent);closeChat()});
$('lChatForm').addEventListener('submit',e=>{e.preventDefault();sendChat($('lChatIn').value);$('lChatIn').value=''});
function toggleBuild(){if(understrip()){localDrink();return}if(game.pvp==='ffa')return;cfg.build=!cfg.build;saveCfg();$('bmBtn').setAttribute('aria-pressed',String(cfg.build));hud(0)}
// Folding at raid start is presentation state. Never write it to the player's settings.
let buildRun=null,buildPhase='',raidOpen=false;
function phoneStripOpen(){
  if(buildRun!==game||buildPhase!==game.phase){
    buildRun=game;buildPhase=game.phase;raidOpen=false;
  }
  return cfg.build&&(game.phase!=='raid'||raidOpen);
}
function tapBuildKit(){
  if(!phoneCombat()||game.phase!=='raid'){toggleBuild();return}
  raidOpen=!phoneStripOpen();
  if(!cfg.build)toggleBuild();else hud(0);
}
tapBtn($('bmBtn'),live(tapBuildKit));tapBtn($('usDrink'),live(localDrink));tapBtn($('usUse'),live(()=>localUseItem(phoneCombat()?'bar':undefined)));tapBtn($('usSwap'),live(()=>phoneCombat()?localUseItem('flare'):usItemSwap()));tapBtn($('usWpn'),live(()=>localSwap()));tapBtn($('armBtn'),live(()=>tryArmory()));
const playing=()=>!demo&&(game.phase==='build'||game.phase==='raid');
const running=()=>game.phase==='build'||game.phase==='raid';
const overlayOpen=()=>game.paused||!$('pause').hidden||!$('igSet').hidden||!$('menu').hidden||!$('armory').hidden;


// Option B. The guides never capture a finger. Both sticks retain their floating origins.
const phoneCombat=()=>touchMode&&!padMode&&!NOFINGER&&Math.min(W,H)<=540;
let restKey='',restPoints=[];
function stickGuide(s){
  const key=W+'x'+H;
  if(key!==restKey){
    restPoints=['moveRest','aimRest'].map(id=>$(id).getBoundingClientRect());
    if(restPoints[0].left)restKey=key;
  }
  return restPoints[s===stickMove?0:1];
}
addEventListener('resize',()=>{restKey=''});
const commandPaths={
  ROLL:'M21 10a9 9 0 1 0-2 8M21 3v7h-7M8 14l4-5 4 5',
  NADE:'M8 8h8l3 5v5l-4 4H9l-4-4v-5zM10 8V4h6l5 7M6 14h12M12 9v12M7 3h1',
  ROCKET:'M5 14l5-7 10-4-3 10-7 5zM6 13H2l4-5 4-1M11 17v5l5-5 1-4M7 18l-4 4',
  STEALTH:'M2 12Q12-2 22 12Q12 26 2 12M3 21L21 3M10 12a2 2 0 1 0 4 0',
  SPRINT:'M2 5l7 7-7 7M12 5l7 7-7 7',
  ARMORY:'M3 21V9l9-6 9 6v12zM8 21V11h8v10M8 15h8',
  DOOR:'M5 22V3h14v19M14 12h2',
  TRADE:'M2 8h19l-5-5M22 16H3l5 5',
  REST:'M4 7h14v8l-4 4H8l-4-4zM18 9h4v5h-4M7 3h7',
  TAKE:'M3 8l9-4 9 4v11l-9 3-9-3zM3 8l9 4 9-4M12 12v10'
};
function commandIcon(id,kind,remaining=0,total=1){
  const el=$(id+'Btn');
  if(el.dataset.glyph!==kind){
    el.querySelector('.commandIcon')?.remove();
    el.insertAdjacentHTML('afterbegin','<svg class="commandIcon" aria-hidden="true" viewBox="-4 -4 32 32" fill="none" stroke="currentColor" stroke-width="2.4"><path d="'+commandPaths[kind]+'"/><circle class="meter" cx="12" cy="12" r="14.5" pathLength="100" transform="rotate(-90 12 12)"/></svg>');
    el.dataset.glyph=kind;
  }
  const badge=$(id+'N');
  if(badge)cls(badge,'quiet',['READY','0','GO'].includes(badge.textContent));
  const ready=remaining>0?Math.floor(Math.max(0,1-remaining/total)*50)*2:0;
  if(el._ready!==ready){el._ready=ready;el.style.setProperty('--ready',String(ready))}
}

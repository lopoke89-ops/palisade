/* ================= impact: what a hit looks and feels like (v0.12.7) ================= */
// Everything here is only a picture or a sound. Nothing in it decides who is hit, hurt or paid, so a guest, an older
// copy and the desktop game can each show it or not and still agree on the fight.

// ---- the mark at the crosshair: yours only. s: stopped by a shield, h: hit, H: a sniper's hit, k: a kill, K: a boss
const HIT_MARK={s:{t:.16,len:3.5,w:1.4,col:'#a9cfe2'},h:{t:.16,len:5,w:1.6,col:'#fff6e2'},H:{t:.24,len:7,w:2,col:'#fff6e2'},k:{t:.34,len:8,w:2.6,col:'#ff5a3a'},K:{t:.75,len:12,w:3.4,col:'#ffcf4a'}};
let hitMk=null;
function markHit(k){
  const M=HIT_MARK[k];if(!M||cfg.hitMark===false)return;
  const now=game.time,kill=k==='k'||k==='K';
  if(!kill&&hitMk&&(hitMk.k==='k'||hitMk.k==='K')&&now-hitMk.at<HIT_MARK[hitMk.k].t*.7)return;   // the shot that kills reports both: the kill shows
  hitMk={k,at:now};if(k!=='s')sfx(k==='K'?'bossmark':kill?'killmark':'hitmark',undefined,undefined,true);   // the shield rings by itself
}
function drawHitMark(sx,sy){
  if(!hitMk)return;const M=HIT_MARK[hitMk.k],a=(game.time-hitMk.at)/M.t;if(a<0||a>=1){hitMk=null;return}
  const s=Math.max(1,u*.9),pop=1-Math.min(1,a*4),r0=(6+pop*4)*s,r1=r0+M.len*s*(1-a*.35),q=Math.SQRT1_2;
  g.save();g.globalAlpha=Math.min(1,(1-a)*2.2);g.lineCap='round';
  for(const[lw,cc]of[[M.w+2.2,'rgba(12,10,8,.8)'],[M.w,M.col]]){g.lineWidth=lw;g.strokeStyle=cc;g.beginPath();
    for(const[x,y]of[[q,q],[-q,q],[q,-q],[-q,-q]]){g.moveTo(sx+x*r0,sy+y*r0);g.lineTo(sx+x*r1,sy+y*r1)}g.stroke()}
  g.restore();
}

// ---- the held breath on a big kill. Solo only: with other people in the raid the clock can't stop for one of them
let holdT=0,holdAt=-1e9;
function holdFrame(t){
  if(demo||NET.mode!=='solo'||!(cfg.shake>0)||reduceMotion())return;
  const now=performance.now();if(now-holdAt<300)return;holdAt=now;holdT=t;   // never back to back: a rifle through a crowd stays smooth
}
function holdScale(dt){if(holdT<=0)return 1;holdT-=dt;return .12}

// ---- the jolt: a struck raider is drawn a few pixels back for a moment. (dx,dy) is the way the shot was going
const JOLT_T=.13;
function struck(e,dx,dy,pow){const l=Math.hypot(dx,dy)||1;e.hitX=dx/l;e.hitY=dy/l;e.hitP=pow;e.hitAt=game.time}
function joltPx(e){
  if(e.hitAt===undefined)return null;const a=(game.time-e.hitAt)/JOLT_T;if(a<0||a>=1||reduceMotion())return null;
  const d=(e.big?1.4:2.4)*e.hitP*u*(1-a)*(1-a);return[(e.hitX-e.hitY)*d,(e.hitX+e.hitY)*d*.5];
}

// ---- the fall: a raider who dies is knocked down the way he was hit, lies there a moment and fades. He is painted once,
// standing, and that picture is what falls, so a pile of them costs a few image copies
let fallen=[];const fellIds=new Map();
const FALL_MAX=()=>FPS_AUTO.drop||cfg.fpsMode==='30'?6:COARSE?9:16;
function paintFallen(e,look){
  const B=(look.big||1)*FIG*u,boss=e.type==='boss',w=Math.ceil((boss?112:58)*B),h=Math.ceil((boss?92:60)*B),cv=document.createElement('canvas');cv.width=Math.ceil(w*DPR);cv.height=Math.ceil(h*DPR);
  const x=cv.getContext('2d');x.setTransform(DPR,0,0,DPR,0,0);const c=iso(e.x,e.y),kg=g,kx=camX,ky=camY,ox=w/2,oy=h-(boss?20:9)*B;
  g=x;camX+=ox-c[0];camY+=oy-c[1];try{drawPerson(e.x,e.y,Object.assign({},look,{hp:undefined,tag:'',flash:false,fell:true,syncRender:true}))}finally{g=kg;camX=kx;camY=ky}
  x.setTransform(1,0,0,1,0,0);x.globalCompositeOperation='source-atop';x.fillStyle='rgba(14,10,14,.3)';x.fillRect(0,0,cv.width,cv.height);   // duller than the living, at a glance
  return{cv,w,h,ox,oy,B};
}
function dropRaider(e){
  const dx=e.hitX===undefined?-e.aim.x:e.hitX,dy=e.hitX===undefined?-e.aim.y:e.hitY,fresh=e.hitAt!==undefined&&game.time-e.hitAt<.25,pow=fresh?e.hitP:1;
  rec(['d',e.id,r2(dx),r2(dy),r2(pow)]);showFall(e,dx,dy,pow);
}
function showFall(e,dx,dy,pow){
  const boss=e.type==='boss';if(demo||e.type==='drone'||boss&&(!BOSSES[e.boss]||BOSSES[e.boss].us||BOSSES[e.boss].raft&&e.raft!==false||e.burrow))return;   // drones, rafts and the deep bosses have endings of their own
  const c=iso(e.x,e.y);if(c[0]<-90*u||c[0]>W+90*u||c[1]<-60*u||c[1]>H+120*u)return;
  while(fallen.length>=FALL_MAX())fallen.shift();
  const blast=pow>1.8,s=dx-dy,fall=boss?.6:blast?.46:.27,max=fall+(boss?1.5:.85);
  fallen.push({x:e.x,y:e.y,dx,dy,side:Math.abs(s)>.12?Math.sign(s):e.id%2?1:-1,slide:boss?.12:blast?.75:.16+.12*pow,hop:blast&&!boss?.6:0,fall,life:max,max,pic:paintFallen(e,raiderLook(e))});
}
// a guest is told who fell. Word can come before or after the snapshot that leaves him out, so both orders are kept
const goneFoes=new Map();
function guestFall(id,dx,dy,pow){
  const e=enemies.find(q=>q.id===id)||(goneFoes.get(id)||{}).e;if(!e||fellIds.has(id)||![dx,dy,pow].every(Number.isFinite))return;
  fellIds.set(id,game.time);enemies=enemies.filter(q=>q.id!==id);showFall(e,dx,dy,clamp(pow,0,3));
}
function guestGone(list){   // the raiders the newest snapshot no longer has
  const t=game.time;for(const e of list)goneFoes.set(e.id,{e,t});
  for(const[k,v]of goneFoes)if(t-v.t>1||t<v.t)goneFoes.delete(k);for(const[k,v]of fellIds)if(t-v>2||t<v)fellIds.delete(k);
}
function clearFallen(){fallen=[];fellIds.clear();goneFoes.clear();hitMk=null;holdT=0}
function itemFallen(f){
  const age=f.max-f.life,k=Math.min(1,age/f.fall),out=1-(1-k)*(1-k),P=f.pic,c=iso(clamp(f.x+f.dx*f.slide*out,.05,N-.05),clamp(f.y+f.dy*f.slide*out,.05,N-.05)),B=P.B;
  const lie=k*k,hop=f.hop*Math.sin(Math.PI*k)*WH,thud=k<1?0:Math.max(0,1-(age-f.fall)/.12)*1.6*B;
  g.save();g.globalAlpha=Math.min(1,f.life/.35);
  g.fillStyle='rgba(0,0,0,.36)';g.beginPath();g.ellipse(c[0]+f.side*13*B*lie,c[1],(10+9*lie)*B,(4.8+.6*lie)*B,0,0,Math.PI*2);g.fill();
  g.translate(c[0],c[1]-hop-thud);g.rotate(f.side*1.42*lie);g.scale(1-.12*lie,1);g.drawImage(P.cv,-P.ox,-P.oy,P.w,P.h);g.restore();
}

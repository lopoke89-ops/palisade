// v0.12.7: what a hit feels like. The mark at the crosshair (hit, sniper, shield, kill, boss), the jolt, raiders falling instead of
// vanishing, the held breath in solo, the setting that turns the mark off, and the same for a guest online (yard-31, nothing
// new needed on an older copy). None of it may change damage or pay. Also: PLAY names the first level after a deep run.
const { chromium } = require('playwright'), { ready, frames, synced } = require('./lib'), assert = require('node:assert/strict');
const Q = 'peerhost=127.0.0.1&peerport=9000&peerpath=/&debug=1';
(async () => {
  const b = await chromium.launch({ executablePath: process.env.CHROMIUM || undefined, args: ['--disable-features=WebRtcHideLocalIpsWithMdns'] }), errs = [];
  const mk = async tag => { const p = await b.newPage({ viewport: { width: 1000, height: 640 } }); p.on('pageerror', e => errs.push(tag + ' ' + e.message + (e.stack || '').split('\n')[1])); return p };
  const raider = { type: 'rifle', cd: 99, walk: 0, flash: 0, speed: 0, scanT: 99, foe: null, planted: false, aim: { x: -1, y: 0 } };

  // ---------- solo
  const p = await mk('SOLO'); await p.goto('http://localhost:8080/debug.html?debug=1'); await ready(p); await p.mouse.move(500, 320);
  const solo = await p.evaluate(async raider => {
    const P = __pal, W = ms => new Promise(r => setTimeout(r, ms)), out = {}; let id = 5000;
    const start = cls => { P.newGame([{ id: 'solo', name: 'B', cls, cos: 'std|class|std|none', sk: '' }], null); P.demo = false; P.enterGameHook(); P.player.x = 10; P.player.y = 14; for (const n of P.nodes) { n.i = 1; n.j = 1 } P.enemies.length = 0; P.bullets.length = 0 };
    const add = (dx, dy, o = {}) => { const e = Object.assign({}, raider, { id: id++, x: P.player.x + dx, y: P.player.y + dy, hp: 60, max: 60, aim: { x: -1, y: 0 } }, o); P.enemies.push(e); return e };
    const shoot = (e, o = {}) => { P.bullets.push(Object.assign({ x: e.x - .6, y: e.y, vx: 18, vy: 0, team: 0, dmg: 20, own: 'solo', dist: 0, range: 9, left: 9, pierce: 0, last: -1, tr: 'std', id: id++ }, o)); for (let k = 0; k < 6 && !P.bullets.every(b => b.dead); k++) P.updateBullets(1 / 60) };
    start('soldier');
    // a hit: the mark, the jolt the way the shot was going, and nobody falls
    let e = add(3, 0); shoot(e); out.hit = [P.hitMk && P.hitMk.k, e.hp < 60 && e.hp > 0, (P.joltPx(e) || [0])[0] > 0, P.fallen.length];
    // the killing shot: the kill mark wins over the hit it also reports; he falls the way he was shot, pay and count as before
    const sal = P.player.sal, kills = P.player.kills; e.hp = 5; shoot(e);
    out.kill = [P.hitMk.k, e.dead, P.fallen.length, P.fallen[0] && Math.round(P.fallen[0].dx * 10), P.player.kills - kills, P.player.sal > sal]; out.softHold = P.holdT;
    await W(1700); out.gone = P.fallen.length;
    // a shield stops it: its own small mark, no damage
    e = add(3, 0, { type: 'shield', hp: 90, max: 90, shieldHitsLeft: 9, shieldHitsMax: 9 }); shoot(e); out.shield = [P.hitMk.k, e.hp]; P.enemies.length = 0;
    // a grenade through three: all fall, and the thrower feels it
    for (const [x, y] of [[3, 0], [3.4, .3], [2.8, -.4]]) add(x, y, { hp: 10 }); P.explode(P.player.x + 3, P.player.y, 1.65, 1, 'solo'); out.blast = [P.fallen.length, P.hitMk.k, P.fallen.every(f => f.hop > 0), P.holdT > 0];
    for (let k = 0; k < 40; k++) { const q = add(2 + k % 4 * .3, 1, { hp: 1 }); P.hurtEnemy(q, 9, 'solo') } out.cap = P.fallen.length;
    // Delgado's kill falls too, but isn't yours to feel
    start('soldier'); e = add(3, 0, { hp: 5 }); P.hurtEnemy(e, 50, 'dell'); out.dell = [P.fallen.length, P.hitMk];
    // a boss
    P.spawnBoss('bulldozer'); e = P.enemies.find(q => q.type === 'boss'); e.x = P.player.x + 3; e.y = P.player.y; P.hurtEnemy(e, 1e7, 'solo'); out.boss = [P.hitMk.k, P.fallen.length, P.game.bosses];
    // a sniper's hit, and the held breath on his kill: solo only, never with SCREEN SHAKE at 0
    await W(400); start('sniper'); e = add(3, 0, { hp: 500, max: 500 }); shoot(e, { heavy: true }); out.sniper = P.hitMk.k; e.hp = 5; shoot(e, { heavy: true }); out.hold = P.holdT > 0; await W(400); out.holdEnds = P.holdT <= 0;
    P.cfg.shake = 0; e = add(3, 0, { hp: 5 }); shoot(e, { heavy: true }); out.holdOff = P.holdT > 0; P.cfg.shake = 1;
    // the setting
    await W(400); start('soldier'); const box = document.getElementById('sHit'); box.checked = false; box.dispatchEvent(new Event('change')); e = add(3, 0, { hp: 5 }); shoot(e); out.off = [P.hitMk, P.fallen.length, JSON.parse(localStorage.getItem('palisade.cfg.v1')).hitMark]; box.checked = true; box.dispatchEvent(new Event('change'));
    // PLAY after a deep run
    P.pick.mode = 'understrip'; P.newGame([{ id: 'solo', name: 'B', cls: 'soldier', cos: 'std|class|std|none', sk: '' }], null, { usSeed: 7, usLevel: 8 }); document.getElementById('menu').hidden = false; P.showPage('solo'); await W(300); out.play = document.getElementById('partyMode').textContent;
    return out;
  }, raider);
  console.log('solo:', JSON.stringify(solo));
  assert.deepEqual(solo.hit, ['h', true, true, 0], 'a hit marks and jolts');
  assert.deepEqual(solo.kill, ['k', true, 1, 10, 1, true], 'a kill marks once, falls away from the shot, pays as before'); assert.ok(solo.softHold <= 0, 'a rifle kill does not hold the clock');
  assert.equal(solo.gone, 0, 'the fallen fade'); assert.deepEqual(solo.shield, ['s', 90]);
  assert.deepEqual(solo.blast, [3, 'k', true, true]); assert.ok(solo.cap <= 16 && solo.cap >= 6, 'never more than 16 lying about');
  assert.deepEqual(solo.dell, [1, null]); assert.deepEqual(solo.boss, ['K', 2, 1]);
  assert.equal(solo.sniper, 'H'); assert.deepEqual([solo.hold, solo.holdEnds, solo.holdOff], [true, true, false]);
  assert.deepEqual(solo.off, [null, 1, false], 'markers off: no mark, he still falls, and it is saved'); assert.match(solo.play, /THE FLOOD TUNNELS/);
  await p.close();

  // ---------- online: the guest's own hits, everyone's fallen
  const H = await mk('HOST'), G = await mk('GUEST'); await Promise.all([H, G].map(async x => { await x.goto('http://localhost:8080/debug.html?' + Q); await ready(x) }));
  await H.click('[data-go=multi]'); await H.fill('#mName', 'Host'); await H.click('#hostBtn'); await H.waitForSelector('#pg-lobby:not([hidden])'); const code = await H.textContent('#lCode');
  await G.click('[data-go=multi]'); await G.fill('#mName', 'Guest'); await G.fill('#mCode', code); await G.click('#joinBtn'); await G.waitForSelector('#pg-lobby:not([hidden])');
  await H.waitForFunction(() => __pal.NET.roster.length === 2); await H.evaluate(() => __pal.lobbyReadyAll()); await H.click('#lStart'); await synced(H, G);
  // everyone who fell, counted as they fall: the first can have faded before the second goes down
  for (const x of [H, G]) await x.evaluate(() => { window.S = { marks: [], fell: 0, hold: 0 }; let last = null; const seen = new Set(), f = () => { const m = __pal.hitMk; if (m && m !== last) { S.marks.push(m.k); last = m } for (const q of __pal.fallen) seen.add(q); S.fell = seen.size; S.hold = Math.max(S.hold, __pal.holdT); requestAnimationFrame(f) }; f() });
  await H.evaluate(raider => { const P = __pal; P.startRaid(); P.game.queue.length = 0; P.enemies.length = 0; for (const q of P.players.values()) q.max = q.hp = 99999; const g = P.players.get('g1');
    for (let k = 0; k < 3; k++) P.enemies.push(Object.assign({}, raider, { id: 7001 + k, x: g.x + 1.5 + k * .4, y: g.y + .8 * k - .8, hp: 60, max: 60 })) }, raider);
  await G.waitForFunction(() => __pal.enemies.length === 3);
  await H.evaluate(() => { const P = __pal, g = P.players.get('g1'), e = P.enemies[0]; P.bullets.push({ x: e.x - .5, y: e.y, vx: 16, vy: 0, team: 0, dmg: 10, own: 'g1', dist: 0, range: 9, left: 9, pierce: 0, last: -1, tr: 'std', id: 900001 }) });
  await G.waitForFunction(() => S.marks.length === 1); await H.waitForTimeout(300);
  await H.evaluate(() => { const P = __pal; P.hurtEnemy(P.enemies[0], 999, 'g1') }); await G.waitForFunction(() => S.marks.length === 2 && S.fell === 1);
  await H.evaluate(() => { const P = __pal; P.hurtEnemy(P.enemies.find(e => !e.dead), 999, 'host') }); await G.waitForFunction(() => S.fell === 2);
  await G.waitForTimeout(300);
  const net = { guest: await G.evaluate(() => ({ ...S, foes: __pal.enemies.map(e => e.id), kills: __pal.player.kills })), host: await H.evaluate(() => ({ fell: S.fell, mark: __pal.hitMk && __pal.hitMk.k, foes: __pal.enemies.map(e => e.id) })) };
  console.log('online:', JSON.stringify(net));
  assert.deepEqual(net.guest.marks, ['h', 'k'], "the guest is marked for the guest's hits only"); assert.equal(net.guest.hold, 0, 'the clock never stops online');
  assert.deepEqual(net.guest.foes, [7003]); assert.deepEqual(net.host.foes, [7003]); assert.equal(net.guest.kills, 1); assert.equal(net.host.fell, 2);
  await b.close(); console.log('errors:', errs.length ? errs : 'none'); process.exit(errs.length ? 1 : 0);
})().catch(e => { console.error(e); process.exit(1) });

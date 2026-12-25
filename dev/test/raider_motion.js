// v0.12.8: raiders, bosses and Delgado move like people. Steps come from where a raider really goes (so a guest sees them too), stop
// when he stops, and keep his aim; his own shot kicks him; none of it is written onto the raider. The Rime Colossus is painted by
// the cached painter, so his moves must not make a new picture every frame. A crowd is drawn without the fine shading.
const { chromium } = require('playwright'), { ready, synced } = require('./lib'), assert = require('node:assert/strict');
const Q = 'peerhost=127.0.0.1&peerport=9000&peerpath=/&debug=1';
(async () => {
  const b = await chromium.launch({ executablePath: process.env.CHROMIUM || undefined, args: ['--disable-features=WebRtcHideLocalIpsWithMdns'] }), errs = [];
  const mk = async tag => { const p = await b.newPage({ viewport: { width: 1000, height: 640 } }); p.on('pageerror', e => errs.push(tag + ' ' + e.message + (e.stack || '').split('\n')[1])); return p };
  const raider = { type: 'rifle', cd: 99, walk: 0, flash: 0, speed: 0, scanT: 99, foe: null, planted: false, aim: { x: -1, y: 0 }, hp: 60, max: 60 };

  // ---------- solo, with the clock turned by hand
  const p = await mk('SOLO'); await p.goto('http://localhost:8080/debug.html?debug=1'); await ready(p);
  const solo = await p.evaluate(raider => {
    const P = __pal, out = {}; P.newGame([{ id: 'solo', name: 'B', cls: 'soldier', cos: 'std|class|std|none', sk: '' }], null); P.demo = false; P.enterGameHook(); P.game.paused = true; P.player.x = 12; P.player.y = 14; P.enemies.length = 0;
    const add = o => { const e = Object.assign({}, raider, { id: 6000 + P.enemies.length, x: 13, y: 12, aim: { x: -1, y: 0 } }, o); P.enemies.push(e); return e };
    const go = (e, dx, dy, n) => { let f; for (let k = 0; k < n; k++) { P.game.time += 1 / 60; e.x += dx / 60; e.y += dy / 60; f = P.footwork(e) } return f };
    const e = add(), keys = Object.keys(e).join(), r = v => Math.round(v * 100) / 100 + 0;
    let f = go(e, 0, 0, 10); out.still = [f.step, f.walk];
    f = go(e, 0, 1.4, 30); const ph = f.walk; out.walking = [f.step > .95, r(f.going.x), r(f.going.y), e.aim.x]; f = go(e, 0, 1.4, 6); out.legs = f.walk !== ph;
    f = go(e, 0, 0, 40); const at = f.walk; f = go(e, 0, 0, 10); out.stopped = [f.step < .02, f.walk === at];
    f = go(e, 40, 0, 2); out.jumped = f.step < .5;                       // moved by the game (a teleport): not a stride
    P.fire(e, Math.PI, 1, { dmg: 5, speed: 9, range: 6, spread: 0 }); const k0 = P.footwork(e).kick; go(e, 0, 0, 12); out.kick = [k0 > .9, P.footwork(e).kick];
    P.render(0); out.keys = Object.keys(e).join() === keys;               // nothing written onto the raider
    // every kind of raider and boss draws, walking and firing, alone and in a crowd
    let drawn = 0; const all = [...Object.keys(P.ETYPES).filter(t => t !== 'boss' && t !== 'drone'), ...Object.values(P.ECODE).filter(c => String(c).startsWith('boss:'))];
    for (const crowd of [0, 40]) for (const t of all) { P.enemies.length = 0; const boss = t.startsWith('boss:'), q = add({ type: boss ? 'boss' : t, boss: boss ? t.slice(5) : undefined, big: boss, raft: false, st: 0, us: null }); for (let n = 0; n < crowd; n++) add({ x: 11 + n % 8 * .5, y: 11 + n / 8 }); for (let a = 0; a < 4; a++) { q.aim = { x: Math.cos(a * 1.57), y: Math.sin(a * 1.57) }; go(q, 1, .3, 2); P.render(0); drawn++ } }
    out.drawn = drawn === all.length * 8;
    // the Rime Colossus standing still: one picture, however long
    P.enemies.length = 0; const code = Object.values(P.ECODE).find(c => String(c).startsWith('boss:') && (l => l.winterBoss || l.winterModel)(P.raiderLook(add({ type: 'boss', boss: c.slice(5), raft: false, st: 0 })))); P.enemies.length = 0; const q = add({ type: 'boss', boss: code.slice(5), big: true, raft: false, st: 0, us: null }); go(q, 0, 0, 30); P.render(0);
    const n0 = P.WARDROBE_CACHE.size; for (let n = 0; n < 40; n++) { go(q, 0, 0, 1); P.render(0) } out.colossus = [code, P.WARDROBE_CACHE.size - n0];
    return out;
  }, raider);
  console.log('solo:', JSON.stringify(solo));
  assert.equal(solo.still[0], 0); assert.deepEqual(solo.walking, [true, 0, 1, -1], 'he steps the way he goes and keeps his aim'); assert.ok(solo.legs);
  assert.deepEqual(solo.stopped, [true, true]); assert.ok(solo.jumped, 'a teleport is not a stride'); assert.deepEqual(solo.kick, [true, 0]); assert.ok(solo.keys, 'picture only'); assert.ok(solo.drawn);
  assert.equal(solo.colossus[1], 0, 'the cached painter is not asked for a new picture every frame'); await p.close();

  // ---------- online: a guest sees the same raider step, stop and fire
  const H = await mk('HOST'), G = await mk('GUEST'); await Promise.all([H, G].map(async x => { await x.goto('http://localhost:8080/debug.html?' + Q); await ready(x) }));
  await H.click('[data-go=multi]'); await H.fill('#mName', 'Host'); await H.click('#hostBtn'); await H.waitForSelector('#pg-lobby:not([hidden])'); const code = await H.textContent('#lCode');
  await G.click('[data-go=multi]'); await G.fill('#mName', 'Guest'); await G.fill('#mCode', code); await G.click('#joinBtn'); await G.waitForSelector('#pg-lobby:not([hidden])');
  await H.waitForFunction(() => __pal.NET.roster.length === 2); await H.evaluate(() => __pal.lobbyReadyAll()); await H.click('#lStart'); await synced(H, G);
  await H.evaluate(raider => { const P = __pal; P.startRaid(); P.game.queue.length = 0; P.enemies.length = 0; for (const q of P.players.values()) q.max = q.hp = 99999; const g = P.players.get('g1'), e = Object.assign({}, raider, { id: 7101, x: g.x + 2, y: g.y - 1.5 }); P.enemies.push(e);
    window.walk = setInterval(() => { e.y += .035 }, 25) }, raider);
  await G.waitForFunction(() => { const e = __pal.enemies.find(q => q.id === 7101); return e && __pal.footwork(e).step > .7 && __pal.footwork(e).going.y > .8 });
  await H.evaluate(() => clearInterval(walk)); await G.waitForFunction(() => __pal.footwork(__pal.enemies.find(q => q.id === 7101)).step < .05);
  await G.evaluate(() => { window.kick = 0; const f = () => { const e = __pal.enemies.find(q => q.id === 7101); if (e) kick = Math.max(kick, __pal.footwork(e).kick); requestAnimationFrame(f) }; f() });
  await H.evaluate(() => { const P = __pal, e = P.enemies.find(q => q.id === 7101); P.fire(e, 0, 1, { dmg: 0, speed: 9, range: 2, spread: 0 }) }); await G.waitForFunction(() => kick > .3);
  console.log('online: the guest saw him walk, stop and fire');
  await b.close(); console.log('errors:', errs.length ? errs : 'none'); process.exit(errs.length ? 1 : 0);
})().catch(e => { console.error(e); process.exit(1) });

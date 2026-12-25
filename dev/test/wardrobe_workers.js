// v0.12.7: the background painters must be able to paint every skin and hat. One that fails stops them for the whole session, and
// every character is painted between frames again (the UNDERSTRIP outfits did that until v0.12.7). Also: the hats that move by
// themselves move while the soldier stands still.
const { chromium } = require('playwright'), { ready } = require('./lib'), assert = require('node:assert/strict');
(async () => {
  const b = await chromium.launch({ executablePath: process.env.CHROMIUM || undefined }), p = await b.newPage({ viewport: { width: 900, height: 560 } }), errs = []; p.on('pageerror', e => errs.push(e.message));
  await p.addInitScript(() => { const W = Worker; window.WK = { made: 0, ok: 0, failed: 0, killed: 0 }; window.Worker = function (u, o) { const w = new W(u, o); WK.made++; w.addEventListener('message', e => { if (e.data.failed) WK.failed++; else if (e.data.bitmap) WK.ok++ }); const t = w.terminate.bind(w); w.terminate = () => { WK.killed++; t() }; return w } });
  await p.goto('http://localhost:8080/debug.html?debug=1'); await ready(p);
  const out = await p.evaluate(async () => {
    const P = __pal, looks = [], bad = [], next = () => new Promise(r => requestAnimationFrame(r));
    for (const c of P.COS) if (c.cat === 'skin') looks.push(c.key + '|class'); else if (c.cat === 'hat') looks.push('std|' + c.key);
    const crew = async (six, n, spin) => { P.newGame(six.map((l, i) => ({ id: i ? 'bot' + i : 'solo', name: 'B' + i, cls: 'soldier', cos: l + '|std|none', sk: '' })), null); P.demo = false; P.enterGameHook(); let i = 0; for (const q of P.players.values()) { q.x = 10 + i % 3; q.y = 13 + (i++ / 3 | 0) }
      for (let k = 0; k < n; k++) { for (const q of P.players.values()) { if (spin) { q.aim = { x: Math.cos(k * .5), y: Math.sin(k * .5) }; q.walk = k * .4 } } await next() } };
    for (let i = 0; i < looks.length; i += 6) { const six = looks.slice(i, i + 6), f = WK.failed; await crew(six, 7, true); if (WK.failed > f) bad.push(six) }
    const moves = {}; for (const h of ['tinfoil', 'antennae', 'plumecrest', 'neonhalo']) { const was = WK.ok; await crew(['std|' + h], 40, false); moves[h] = WK.ok - was }
    return { looks: looks.length, bad, moves, wk: WK };
  });
  console.log(JSON.stringify(out)); assert.ok(out.looks > 150); assert.deepEqual(out.bad, []); assert.deepEqual([out.wk.failed, out.wk.killed], [0, 0]); assert.ok(out.wk.ok > 300);
  for (const h of ['antennae', 'plumecrest', 'neonhalo']) assert.ok(out.moves[h] >= 5 && out.moves[h] > out.moves.tinfoil + 4, h + ' moves by itself');
  await b.close(); console.log('errors:', errs.length ? errs : 'none'); process.exit(errs.length ? 1 : 0);
})().catch(e => { console.error(e); process.exit(1) });

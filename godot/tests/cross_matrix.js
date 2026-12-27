// Cross-play, every mode and map: one browser game and one Godot game in a room, both ways round, comparing what each has.
//   node godot/tests/cross_matrix.js --site DIR --godot BIN [--host godot|web] [--only name,name]        (exit 0 = pass)
// Needs CHROMIUM (see cross_game.js) and a PeerJS server on port 9000 (dev/test/peer-server.js; started if it's down).
// The Godot half is tests/cross_matrix_driver.gd. Supabase and the TURN worker are blocked: no live accounts.
const path = require('path'), fs = require('fs'), http = require('http'), net = require('net'), os = require('os');
const { spawn } = require('child_process');
const { chromium } = require('../../dev/test/node_modules/playwright');
const arg = (k, d) => { const i = process.argv.indexOf(k); return i > 0 ? process.argv[i + 1] : d };
const SITE = arg('--site', process.env.PALISADE_SITE), GODOT = arg('--godot', process.env.GODOT), HOST = arg('--host', ''), ONLY = arg('--only', '').split(',').filter(Boolean);
const PROJECT = arg('--project', path.resolve(__dirname, '..'));
const sleep = ms => new Promise(r => setTimeout(r, ms));
const until = async (f, ms) => { const end = Date.now() + ms; while (Date.now() < end) { const v = await f(); if (v) return v; await sleep(80) } return await f() };
const portUp = port => new Promise(res => { const s = net.connect(port, '127.0.0.1'); s.on('connect', () => { s.destroy(); res(true) }); s.on('error', () => res(false)) });
let fails = 0, passes = 0;
const check = (ok, what) => { console.log((ok ? 'PASS ' : 'FAIL ') + what); ok ? passes++ : fails++; return ok };
const serve = dir => new Promise(res => { const srv = http.createServer((q, r) => fs.readFile(path.join(dir, decodeURIComponent(q.url.split('?')[0])), (e, b) => { if (e) { r.writeHead(404); return r.end() } r.writeHead(200, { 'content-type': { '.html': 'text/html', '.js': 'text/javascript' }[path.extname(q.url.split('?')[0])] || 'application/octet-stream' }); r.end(b) })); srv.listen(0, '127.0.0.1', () => res(srv)) });

const CO = (name, o) => ({ name, pick: Object.assign({ pvp: 'coop', mode: '5', map: 'yard', size: 'std', diff: 'normal', mods: [], job: '' }, o) });
const ROOMS = [];
for (const map of ['yard', 'river', 'quarry', 'frost']) for (const size of ['std', 'xl']) ROOMS.push(CO(map + (size === 'xl' ? '-xl' : ''), { map, size }));
for (const mode of ['10', 'endless', 'blitz', 'campaign', 'blackout', 'casino', 'understrip']) ROOMS.push(CO(mode, { mode }));
for (const pvp of ['base', 'ffa']) for (const map of ['yard', 'river', 'quarry']) ROOMS.push(CO(pvp + '-' + map, { pvp, map }));

// ---- the browser: the same answers as the driver's _state()
const WEB = {
  state: () => { const P = __pal, g = P.game, hash = a => { let h = 0; for (let k = 0; k < a.length; k++)h = (h * 31 + Math.round(a[k] * 4) + 7) % 1000000007; return h }, foes = {}, ps = {}, walls = [];
    for (let k = 0; k < P.walls.length; k++) { const w = P.walls[k]; if (w) walls.push(k + ':' + w.mat + (w.door ? 'd' : '')) }
    for (const e of P.enemies) if (!e.dead) { const t = e.type === 'boss' ? 'boss:' + e.boss : e.type; foes[t] = (foes[t] || 0) + 1 }
    for (const p of P.players.values()) ps[p.id] = { name: p.name, cls: p.cls, team: p.team || '', x: p.x, y: p.y, alive: p.alive, kills: p.kills, sal: p.sal | 0 };
    return { in: P.NET.inGame && !P.demo, mode: g.mode, pvp: g.pvp || '', map: g.map, size: g.size, N: P.N, terr: hash(P.terr), heights: hash(P.heights), nodes: P.nodes.length, cores: P.cores.length, walls, phase: g.phase, won: !!g.won, wave: g.wave, chapter: g.chapter || 0,
      foes, players: ps, pits: [...P.terr].filter(t => t === 5).length, plat: P.NET.roster.map(r => r.id + ':' + (r.plat || '')), us: g.us ? [g.us.level, g.us.lives] : [], code: P.NET.code } },
  start: pick => { const P = __pal; Object.assign(P.pick, pick); P.broadcastLobby(); const g = P.NET.roster.find(r => r.id === 'g1'); if (g) g.team = 'b'; P.lobbyReadyAll(); document.getElementById('lStart').click(); for (const p of P.players.values()) { p.max = 99999; p.hp = 99999 } return P.NET.inGame ? '' : document.getElementById('lNote').textContent },
  raid: () => { __pal.startRaid(); return true },
  spawn: c => { for (const code of c.list) if (code.startsWith('boss:')) __pal.spawnBoss(code.slice(5)); else __pal.spawnEnemyAt(code, c.x, c.y); return __pal.enemies.length },
  pits: () => { const P = __pal; for (let n = 0; n < 3; n++) { const k = [...P.terr].indexOf(4); if (k >= 0) P.makePit(k) } return true },
  wall: () => { const P = __pal, p = P.players.get('host'); for (const [a, b] of [[0, 1], [1, 0], [0, -1], [-1, 0], [1, 1], [-1, -1], [2, 0], [0, 2], [-2, 0], [0, -2]]) { const t = P.buildEval(p, Math.floor(p.x) + a, Math.floor(p.y) + b, 0, false); if (t.ok) { p.bcd = 0; P.doBuild(p, t.i, t.j, 0, false); return true } } return false },
  chapter: () => { __pal.changeChapter(1); return true },
  kill: () => { const e = __pal.enemies.find(e => !e.dead && e.type !== 'boss' && e.type !== 'drone'); if (!e) return false; __pal.hurtEnemy(e, 99999, 'g1'); return true },
  foe: c => { const P = __pal; P.enemies.length = 0; for (let a = 0; a < 16; a++) { const x = c.x + Math.cos(a * Math.PI / 8) * 2, y = c.y + Math.sin(a * Math.PI / 8) * 2; if (x > .5 && y > .5 && x < P.N - .5 && y < P.N - .5 && !P.walls[Math.floor(y) * P.N + Math.floor(x)] && P.heightRayClear(c.x, c.y, x, y)) { P.spawnEnemyAt('rifle', x, y); return true } } return false },
  end: c => { const P = __pal; if (P.game.pvp) P.endPvp(P.game.pvp === 'base' ? 'a' : 'host'); else P.endGame(c.win); return true },
  lists: () => ({ ecode: __pal.ECODE, trails: __pal.TRAIL_IDS, ammo: __pal.AMMO.map(a => a.id), classes: Object.keys(__pal.CLASSES), maps: Object.keys(__pal.MAPS), cos: __pal.COS.map(x => (x.c || x.cat || '') + ':' + x.id) })
};

function godot() {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'xm-')), g = { errs: [], exit: null }; let n = 0;
  const p = spawn(GODOT, ['--headless', '--path', PROJECT, '--script', arg('--driver', 'res://tests/cross_matrix_driver.gd'), '--', '--dir', dir], { stdio: ['ignore', 'pipe', 'pipe'] });
  const see = d => { for (const l of String(d).split('\n')) if (/SCRIPT ERROR|Parse Error/.test(l)) g.errs.push(l.trim()) }; p.stdout.on('data', see); p.stderr.on('data', see); p.on('exit', c => g.exit = c);
  g.do = async c => { const i = n++; fs.writeFileSync(path.join(dir, `c-${i}`), JSON.stringify(c)); fs.renameSync(path.join(dir, `c-${i}`), path.join(dir, `cmd-${i}.json`)); if (c.do === 'quit') return until(() => g.exit !== null, 10000);
    const f = path.join(dir, `rep-${i}.json`); if (!await until(() => fs.existsSync(f) || g.exit !== null, 25000) || !fs.existsSync(f)) throw Error('Godot did not answer ' + c.do); return JSON.parse(fs.readFileSync(f, 'utf8')) };
  return g;
}
async function web(b, port) {
  const p = await b.newPage({ viewport: { width: 1280, height: 720 } }), w = { errs: [], page: p }; p.on('pageerror', e => w.errs.push(e.message));
  await p.route(/supabase\.co|palisade-turn|workers\.dev/, r => r.abort());
  await p.goto(`http://127.0.0.1:${port}/debug.html?peerhost=127.0.0.1&peerport=9000&peerpath=/&debug=1`); await p.waitForFunction(() => window.__pal && __pal.ready, null, { timeout: 20000 });
  await p.click('[data-go=multi]'); await p.fill('#mName', 'Web');
  w.do = async c => {
    if (c.do === 'host') { await p.click('#hostBtn'); await p.waitForSelector('#pg-lobby:not([hidden])', { timeout: 15000 }); return (await p.textContent('#lCode')).trim() }
    if (c.do === 'join') { await p.fill('#mCode', c.code); await p.click('#joinBtn'); await p.waitForSelector('#pg-lobby:not([hidden])', { timeout: 15000 }); return true }
    if (c.do === 'shoot') {   // the real mouse: on the raider, trigger held
      await until(() => p.evaluate(() => __pal.enemies.length > 0), 4000); await p.mouse.down();
      await until(async () => { const at = await p.evaluate(() => { const e = __pal.enemies[0]; return e ? __pal.scr(e.x, e.y) : null }); if (at) await p.mouse.move(at[0], at[1]); return !at }, 7000); await p.mouse.up(); return true }
    return p.evaluate(`(${WEB[c.do]})(${JSON.stringify(c.do === 'start' ? c.pick : c)})`) };
  return w;
}
// what differs between the host's game and the guest's ("" when they agree). In PvP, Blitz and the campaign each player
// has their own result, so 'won' is theirs alone; the size word means nothing on the city, casino and tunnel maps
function diff(h, g) {
  const out = []; for (const k of ['in', 'mode', 'pvp', 'map', 'size', 'N', 'terr', 'heights', 'nodes', 'cores', 'phase', 'won', 'wave', 'chapter', 'pits', 'walls', 'foes', 'us', 'plat']) {
    const s = v => JSON.stringify(v && typeof v === 'object' && !Array.isArray(v) ? Object.entries(v).sort() : v); if (s(h[k]) !== s(g[k]) && !(k === 'size' && ['understrip', 'city', 'casino'].includes(h.map)) && !(k === 'won' && (h.pvp || ['blitz', 'campaign'].includes(h.mode)))) out.push(`${k}: host ${s(h[k])}, guest ${s(g[k])}`.slice(0, 260)) }
  for (const id of new Set([...Object.keys(h.players), ...Object.keys(g.players)])) { const a = h.players[id], b = g.players[id]; if (!a || !b) { out.push('player ' + id + ' missing'); continue }
    for (const k of ['name', 'cls', 'team', 'alive', 'kills', 'sal']) if (a[k] !== b[k]) out.push(`${id} ${k}: host ${a[k]}, guest ${b[k]}`); if (Math.hypot(a.x - b.x, a.y - b.y) > .6) out.push(`${id} place: host ${a.x},${a.y}, guest ${b.x},${b.y}`) }
  return out.join(' | ');
}
async function run(b, port, side) {
  const G = godot(), W = await web(b, port), H = side === 'godot' ? G : W, J = side === 'godot' ? W : G, tag = side === 'godot' ? 'desktop hosts' : 'web hosts';
  const agree = async (what, ms = 6000) => { let d = '?'; await until(async () => { const [h, g] = await Promise.all([H.do({ do: 'state' }), J.do({ do: 'state' })]); d = diff(h, g); return !d }, ms); return check(!d, `${tag}: ${what}${d ? ' -> ' + d : ''}`) };
  try {
    const code = await H.do({ do: 'host' }); check(/^[A-Z0-9]{4}$/.test(code) && await J.do({ do: 'join', code }), `${tag}: the other build joins (${code})`);
    const L = await H.do({ do: 'lists' }), M = await J.do({ do: 'lists' });
    for (const k of ['ecode', 'trails', 'ammo']) check(JSON.stringify(L[k]) === JSON.stringify(M[k]), `${tag}: both number their ${k} the same (${L[k].length})`);
    const plat = (await J.do({ do: 'state' })).plat; check(plat.join() === (side === 'godot' ? 'host:desktop,g1:web' : 'host:web,g1:desktop'), `${tag}: the guest is told who plays on what (${plat})`);
    for (const R of ROOMS) {
      if (ONLY.length && !ONLY.includes(R.name)) continue;
      const why = await H.do({ do: 'start', pick: R.pick }); if (why) { check(false, `${tag}: ${R.name} didn't start: ${why}`); continue }
      if (!await agree(R.name + ': same game on both')) continue;
      if (R.name === 'casino') continue;
      const raids = R.pick.pvp === 'coop' && R.pick.mode !== 'understrip';
      if (R.name !== 'understrip' && await H.do({ do: 'wall' })) await agree(R.name + ': a wall');
      if (R.pick.map === 'quarry') { await H.do({ do: 'pits' }); await agree(R.name + ': collapsed ground') }
      if (R.pick.mode === 'campaign') { await H.do({ do: 'chapter' }); await agree('campaign: the next map', 9000) }
      if (raids && R.pick.mode !== 'blackout') { await H.do({ do: 'raid' }); await agree(R.name + ': a raid') }
      if (raids) { const me = (await H.do({ do: 'state' })).players.g1, k0 = me.kills; await H.do({ do: 'spawn', list: ['rifle', 'shield'], x: me.x, y: me.y }); await agree(R.name + ': raiders');
        const saw = side === 'godot' && W.page.evaluate(() => new Promise(done => { const f = { mk: null, fell: 0 }, t0 = performance.now(), t = setInterval(() => { if (__pal.hitMk) f.mk = __pal.hitMk.k; f.fell = Math.max(f.fell, __pal.fallen.length); if (f.mk === 'k' && f.fell || performance.now() - t0 > 4000) { clearInterval(t); done(f) } }, 15) }));
        if (await H.do({ do: 'kill' })) { if (saw) { const f = await saw; check(f.mk === 'k' && f.fell > 0, `${tag}: ${R.name}: the browser marks its kill and the raider falls (${JSON.stringify(f)})`) }
          await agree(R.name + ': the kill counts'); check((await J.do({ do: 'state' })).players.g1.kills > k0, `${tag}: ${R.name}: for the guest`) } }
      if (R.name === 'yard') { const me = (await H.do({ do: 'state' })).players.g1; if (check(await H.do({ do: 'foe', x: me.x, y: me.y }), `${tag}: a raider walks up to the guest`)) { await J.do({ do: 'shoot' });
        check(await until(async () => (await H.do({ do: 'state' })).players.g1.kills > me.kills, 8000), `${tag}: the guest shoots him dead with its own gun`); await agree('yard: and both count it') } }
      if (R.name === 'yard-xl') { await H.do({ do: 'spawn', list: L.ecode.filter(c => c !== 'drone' && !/ferryman|pitboss|custodian|gatekeeper|visitor/i.test(c)), x: 8, y: 8 }); await agree('every raider and boss that fits the Yard') }
      await H.do({ do: 'end', win: true }); await agree(R.name + ': the ending');
      if (R.pick.pvp !== 'coop' || ['blitz', 'campaign'].includes(R.pick.mode)) check(!(await J.do({ do: 'state' })).won, `${tag}: ${R.name}: the guest lost its own side of it`);
    }
  } catch (e) { check(false, `${tag}: crashed: ${e && e.message}`) }
  check(!W.errs.length, `${tag}: no browser errors ${W.errs.slice(0, 3)}`); check(!G.errs.length, `${tag}: no Godot script errors ${G.errs.slice(0, 3)}`);
  await W.page.close().catch(() => { }); await G.do({ do: 'quit' });
}
(async () => {
  let peer = null; if (!(await portUp(9000))) { peer = spawn('node', ['peer-server.js'], { cwd: path.join(__dirname, '../../dev/test'), stdio: 'ignore' }); await until(() => portUp(9000), 8000) }
  const srv = await serve(SITE), b = await chromium.launch({ executablePath: process.env.CHROMIUM, args: ['--disable-features=WebRtcHideLocalIpsWithMdns', '--autoplay-policy=no-user-gesture-required'] });
  for (const s of HOST ? [HOST] : ['godot', 'web']) await run(b, srv.address().port, s);
  await b.close(); srv.close(); if (peer) peer.kill();
  console.log(`${passes} passed, ${fails} failed`); process.exit(fails ? 1 : 0);
})();

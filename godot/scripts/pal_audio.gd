class_name PalAudio
extends Node
## Sound effects and music, as the browser plays them (dev/src/js/03-audio.js).
## Effects are the browser's: recordings (sfx/recorded.json) and synth recipes pre-rendered by tools/render_sfx.gd; music is the browser's tracks in Ogg Vorbis.

const NAMES := ["ar", "rifle", "smg", "shotgun", "hit0", "hit1", "hit2", "boom", "bigboom", "bottle", "shieldhit", "medpulse", "mark",
	"collapse", "place0", "place1", "place2", "gather", "siren", "core", "hurt", "drop", "lob", "plant", "beep", "revive", "restock",
	"deny", "medic", "win", "lose", "horn", "rocket", "lock", "slash", "charge", "zap", "rumble", "drill", "rockfall", "winterwarn", "splash", "sniper", "rack", "pump", "shellin", "dry", "harpoon", "chain", "flood",
	"ts_gold", "ts_plasma", "ts_rainbow", "ts_grad", "ts_aurora", "ts_star", "ts_comet", "ts_neon", "ts_cosmic", "ts_rock", "ts_solar", "ts_glitch", "ts_galaxy", "ts_void", "ts_grainbow", "kx_sparks", "kx_smoke", "kx_confetti", "kx_embers", "kx_glint", "kx_bats", "kx_spider", "kx_souls", "kx_rocketburst", "kx_reticle", "kx_frag", "kx_hellportal", "kx_orbital", "kx_cinder", "kx_tealslash", "kx_ashbrand", "kx_demonclaw", "kx_salvage", "kx_bolt", "kx_skull", "kx_pixel", "kx_frost", "kx_gradburst", "kx_sunburst", "kx_toxic", "kx_supernova", "kx_glitchout", "kx_singularity", "kx_shockwave", "kx_bubbles", "tick_c", "tick_r", "tick_e", "tick_l", "tick_g", "tick_u",
	"us_sawnoff", "us_taser", "us_nailgun", "us_smg", "us_flare", "us_riot", "us_laser", "us_alien", "us_antigrav",
	"cas_card", "cas_reel", "cas_lever", "cas_chip", "cas_peg", "cas_dice", "cas_lose", "cas_bust", "cas_push", "cas_small", "cas_win", "cas_big", "cas_jackpot", "cas_wheel", "roll", "step"]
const HEADROOM := 0.5   # matches tools/render_sfx.gd
const MASTER := 0.55
const MUSIC := {"menu": "main_menu", "between": "between_raids", "attitude": "raid_attitude", "cool": "raid_cool", "express": "raid_express", "finale": "final_blitz", "results": "results"}
const CASINO := ["casino_1", "casino_2", "casino_3", "casino_4", "casino_5", "casino_6", "casino_7", "casino_8", "casino_9", "casino_10", "casino_11"]
const CASINO_XF := 5.0   # each casino track crossfades into the next over its last 5 s
const US_BOSS_TRACK := {"pitboss": "express", "custodian": "attitude", "gatekeeper": "cool", "visitor": "finale"}
const US_MUSIC := {1: [650.0, 0.0], 2: [420.0, 0.55], 3: [20000.0, 0.0]}   # each region's concrete: low-pass Hz, reverb wet
var mus_bus := -1
var mus_lp: AudioEffectLowPassFilter
var mus_rv: AudioEffectReverb
var hum: AudioStreamPlayer   # Area 67's hum (usAmbience)
var hum_pb: AudioStreamGeneratorPlayback
static var hum_gen: AudioStreamGenerator   # kept once made: the sound thread still reads it for a moment after the hum stops
var hum_ph := [0.0, 0.0, 0.0]   # the two tones' and the drift's phases
var hum_lp := 0.0
var hum_g := 0.0
const DUCK := {"cas_bust": 2.4, "cas_big": 2.0, "cas_jackpot": 3.4}   # the big result sounds dip the music under them
const POOL := 24

var volume := 0.8   # cfg.volume
var music_vol := 0.7   # cfg.music
var sim: Sim
var main   # demo (the menus' yard) picks the menu track
var streams := {}
var players: Array = []
var last_s := {}
var voice_t: Array = []
var voice_fx: Array = []   # [bus, low-pass, panner] of each player: walls and distance dull a sound, and it comes from its own side
var takes := {}   # recorded sounds with more than one take
var facing := 0.0   # how far the view is turned from the usual one (a camera's yaw), so left stays left
var tracks := {}
var mus_cur: AudioStreamPlayer = null
var mus_token := ""
var mus_env := 0.0
var fading: Array = []   # [player, env, fade seconds]
var cas_bag: Array = []   # casinoUp: the shuffled playlist, drawn from the end
var cas_up := ""
var cas_last := ""
var xf_in := 0.0   # > 0: the current track is crossfading in over this many seconds
var duck_until := -9.0
var duck_g := 1.0


func _ready() -> void:
	for n in NAMES:
		var st = load("res://sfx/%s.wav" % n)
		if st != null:
			streams[n] = _with_takes(n, st)
	for k in MUSIC:
		var st = load("res://music/%s.ogg" % MUSIC[k])
		if st != null:
			st.loop = true
			tracks[k] = st
	for k in CASINO:   # Ogg streams are decoded as they play, so the whole playlist can stay loaded
		var st = load("res://music/%s.ogg" % k)
		if st != null:
			st.loop = false
			tracks[k] = st
	# effects go through a limiter (a big fight gets dense, it doesn't crackle); music doesn't. Each player has its own bus
	var sb := _add_bus("Sfx", "Master")
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.5
	AudioServer.add_bus_effect(sb, lim)
	for i in POOL:
		var vb := _add_bus("Voice%d" % i, AudioServer.get_bus_name(sb))
		var lp := AudioEffectLowPassFilter.new()
		var pn := AudioEffectPanner.new()
		AudioServer.add_bus_effect(vb, lp)
		AudioServer.add_bus_effect(vb, pn)
		voice_fx.append([vb, lp, pn])
	for i in POOL:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	# the music's own bus: THE UNDERSTRIP's concrete (a low-pass, and Shelter 7's reverb tail); open everywhere else
	var mb := AudioServer.bus_count
	AudioServer.add_bus(mb)
	AudioServer.set_bus_name(mb, "Music")
	AudioServer.set_bus_send(mb, "Master")
	mus_lp = AudioEffectLowPassFilter.new()
	mus_lp.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(mb, mus_lp)
	mus_rv = AudioEffectReverb.new()
	mus_rv.room_size = 0.85
	mus_rv.damping = 0.6
	mus_rv.wet = 0.0
	mus_rv.dry = 1.0
	AudioServer.add_bus_effect(mb, mus_rv)
	mus_bus = mb


func _add_bus(name: String, send: String) -> int:
	var bi := AudioServer.bus_count
	AudioServer.add_bus(bi)
	AudioServer.set_bus_name(bi, name)
	AudioServer.set_bus_send(bi, send)
	return bi


## a recorded sound has several takes (ar.wav, ar_2.wav, ...): a random one, never the same twice running, a hair up or down
func _with_takes(name: String, first: AudioStream) -> AudioStream:
	if not ResourceLoader.exists("res://sfx/%s_2.wav" % name):
		return first
	var r := AudioStreamRandomizer.new()
	r.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	r.random_pitch = 1.035
	r.random_volume_offset_db = 0.8
	r.add_stream(-1, first)
	var n := 2
	while ResourceLoader.exists("res://sfx/%s_%d.wav" % [name, n]):
		r.add_stream(-1, load("res://sfx/%s_%d.wav" % [name, n]))
		n += 1
	takes[name] = n - 1
	return r


## which side of you a sound is on, -0.7 (left) to 0.7: the browser's sfxPan. Close to you it stays near the middle
func side(dx: float, dy: float) -> float:
	var v := Vector2(dx, dy).rotated(facing)
	return 0.7 * (v.x - v.y) * sqrt(0.5) / Vector3(dx, dy, 3.0).length()


func _route(pl: AudioStreamPlayer, cut: float, pan: float) -> void:
	var fx: Array = voice_fx[players.find(pl)]
	pl.bus = AudioServer.get_bus_name(fx[0])
	AudioServer.set_bus_effect_enabled(fx[0], 0, cut < 20000.0)
	fx[1].cutoff_hz = cut
	fx[2].pan = tan(pan * PI / 4.0)   # Godot's panner moves level in a straight line; this gives the browser's left-right difference


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func walls_between(x0: float, y0: float, x1: float, y1: float) -> int:
	var n := 0
	var last := -1
	var d := Vector2(x1 - x0, y1 - y0).length()
	var st := maxi(1, ceili(d / 0.3))
	for s in range(1, st):
		var x := x0 + (x1 - x0) * s / st
		var y := y0 + (y1 - y0) * s / st
		var i := int(x)
		var j := int(y)
		if not sim.inb(i, j):
			continue
		var k := sim.idx(i, j)
		var w = sim.walls[k]
		if k != last and w != null and Pal.wall_state(w) < 2:
			n += 1
			last = k
	return n


## x < 0: not placed in the world (heard at full level)
func play(name: String, x: float = -1.0, y: float = -1.0) -> void:
	if not streams.has(name):
		return
	var t := _now()
	if last_s.has(name) and t - last_s[name] < 0.035:
		return
	# at most ~14 sounds start in any 0.12 s window; distant world sounds are the first to be skipped
	while not voice_t.is_empty() and t - voice_t[0] > 0.12:
		voice_t.pop_front()
	if x >= 0 and voice_t.size() >= 14:
		return
	var v := 1.0
	var cut := 20000.0
	var pan := 0.0
	if x >= 0 and sim != null:
		var p: Dictionary = sim.player
		var d := Vector2(x - p.x, y - p.y).length()
		v = 1.0 / (1.0 + d * 0.2)
		if v < 0.07:
			return   # too far to hear
		var wb := mini(3, walls_between(x, y, p.x, p.y)) if d > 1.2 else 0
		if wb > 0:
			cut = 9000.0 * pow(0.22, wb) + 200.0
		if takes.has(name) and d > 7.0:
			cut = minf(cut, 2200.0 if d > 16.0 else 4200.0)
		pan = side(x - p.x, y - p.y)
	last_s[name] = t
	voice_t.append(t)
	if DUCK.has(name):
		duck_until = t + DUCK[name]
	var pl := _free_player()
	pl.stream = streams[name]
	_route(pl, cut, pan)
	pl.volume_db = linear_to_db(v * MASTER * volume / HEADROOM)
	pl.play()


## a UI sound started part way in (the roulette ball's whir, joined with the spin already under way); at full level
func play_from(name: String, offset: float) -> void:
	if not streams.has(name):
		return
	last_s[name] = _now()
	var pl := _free_player()
	pl.stream = streams[name]
	_route(pl, 20000.0, 0.0)
	pl.volume_db = linear_to_db(MASTER * volume / HEADROOM)
	pl.play(maxf(0.0, offset))


func _free_player() -> AudioStreamPlayer:
	for p in players:
		if not p.playing:
			return p
	# all busy: take the one that has played longest
	var best: AudioStreamPlayer = players[0]
	for p in players:
		if p.get_playback_position() > best.get_playback_position():
			best = p
	return best


## musicRoute(): the menus play the menu track, the end screen results, the casino its shuffled playlist; Blitzkrieg,
## the Whiteout Gauntlet and Black Out's final push the finale; Black Out's attacks and every raid cycle attitude / cool /
## express; the build phase plays between. [track, token]: a new token restarts the music.
func music_route() -> Array:
	var g: Dictionary = sim.game
	var demo: bool = main != null and main.demo
	if not demo and g.phase == "over":
		return ["results", "results:" + str(g.get("gid", ""))]
	if demo:
		return ["menu", "menu"]
	var gid := str(g.get("gid", ""))
	if sim.understrip():   # usMusicRoute: each boss fight its track; the casino upstairs; Area 67 nothing (the hum plays)
		var U: Dictionary = g.us
		var b: String = PalUnderstrip.PLAN[clampi(int(U.level), 0, 9)][2]
		if b != "" and int(U.gate) > 0 and not U.bossDown:
			return [US_BOSS_TRACK[b], "usboss:%s:%d" % [gid, int(U.level)]]
		if PalUnderstrip.PLAN[clampi(int(U.level), 0, 9)][0] == 3:
			return ["", "quiet:" + gid]
		return ["casino", "casino:" + gid]
	if g.mode == "casino":
		return ["casino", "casino:" + gid]
	var raid: String = ["attitude", "cool", "express"][maxi(0, g.wave - 1) % 3]
	if g.mode == "blackout" and sim.pvp() == "" and g.get("bo") != null and g.phase == "raid":
		var st: String = g.bo.stage
		if st == "push" or st == "done":
			return ["finale", "finale:" + gid]
		if st == "attack":
			return [raid, "raid:%s:%d" % [gid, g.wave]]
		return ["between", "quiet:%s:%d" % [gid, g.wave]]
	if (g.mode == "blitz" or (g.get("fb") != null and g.fb.get("gauntlet", false))) and sim.pvp() == "" and g.get("fb") != null:
		return ["finale", "finale:" + gid]
	if g.phase == "raid":
		return [raid, "raid:%s:%d" % [gid, g.wave]]
	return ["between", "build:%s:%d" % [gid, g.wave]]


## casinoUp: the next casino track, from a fresh shuffle once the bag is empty (never the one just played twice in a row)
func casino_up() -> String:
	if cas_up != "":
		return cas_up
	if cas_bag.is_empty():
		var b := CASINO.duplicate()
		b.shuffle()
		if b.size() > 1 and b[b.size() - 1] == cas_last:
			var t = b[0]
			b[0] = b[b.size() - 1]
			b[b.size() - 1] = t
		cas_bag = b
	cas_up = cas_bag.pop_back()
	return cas_up


func _start(k: String, token: String, xf: float = 0.0) -> void:
	mus_cur = AudioStreamPlayer.new()
	if mus_bus >= 0:
		mus_cur.bus = "Music"
	add_child(mus_cur)
	mus_cur.stream = tracks[k]
	mus_cur.set_meta("k", k)
	mus_token = token
	mus_env = 0.0001
	xf_in = xf
	mus_cur.play()
	if CASINO.has(k):
		if cas_up == k:
			cas_up = ""
		cas_last = k
		casino_up()


func _process(dt: float) -> void:
	if sim == null:
		return
	var r := music_route()
	var cur_k: String = mus_cur.get_meta("k") if mus_cur != null else ""
	var want: String = r[0]
	if want == "casino":
		want = cur_k if CASINO.has(cur_k) and mus_token == r[1] else casino_up()
	if mus_cur != null and (cur_k != want or r[1] != mus_token or music_vol <= 0):
		fading.append([mus_cur, mus_env, 0.9 if sim.game.phase == "raid" else 1.2])   # musicStop
		mus_cur = null
	if mus_cur != null and CASINO.has(cur_k):   # the playlist: the next track comes in over this one's last seconds
		var left := mus_cur.stream.get_length() - mus_cur.get_playback_position()
		if left <= CASINO_XF + 0.25 or not mus_cur.playing:
			fading.append([mus_cur, mus_env, maxf(0.3, left)])
			mus_cur = null
			if tracks.has(cas_up) and music_vol > 0:
				_start(cas_up, r[1], maxf(0.3, left))
	if mus_cur == null and tracks.has(want) and music_vol > 0:
		_start(want, r[1])
	var now := _now()
	duck_g = lerpf(duck_g, 0.3 if now < duck_until else 1.0, 1.0 - exp(-dt / (0.08 if now < duck_until else 0.3)))
	var bv := 0.5 * music_vol * MASTER * volume * duck_g
	if mus_cur != null:
		if xf_in > 0:
			mus_env = minf(1.0, maxf(mus_env, 0.0) + dt / xf_in)   # a playlist crossfade: in while the last track goes out
		else:
			mus_env = minf(1.0, mus_env * pow(1.0 / 0.0001, dt / 1.6))   # exponential fade in over 1.6 s
		mus_cur.volume_db = linear_to_db(maxf(mus_env * bv, 1e-6))
	for f in fading:
		f[1] *= pow(0.0001, dt / f[2])
		f[0].volume_db = linear_to_db(maxf(f[1] * bv, 1e-6))
		if f[1] <= 0.00011:
			f[0].queue_free()
	fading = fading.filter(func(f): return f[1] > 0.00011)
	_us_audio(dt, r)


## the music bus's concrete for this region (only while the casino plays upstairs), and Area 67's hum
func _us_audio(dt: float, r: Array) -> void:
	var M: Array = [20000.0, 0.0]
	var us: bool = sim.understrip() and sim.game.has("us")
	if us and r[0] == "casino":
		M = US_MUSIC[PalUnderstrip.PLAN[clampi(int(sim.game.us.level), 0, 9)][0]]
	if mus_lp != null:
		var k := 1.0 - exp(-dt / 0.4)
		mus_lp.cutoff_hz = exp(lerpf(log(mus_lp.cutoff_hz), log(M[0]), k))
		mus_rv.wet = lerpf(mus_rv.wet, M[1], 1.0 - exp(-dt / 0.5))
	var on: bool = us and r[0] == "" and sim.game.phase != "over" and music_vol > 0
	var want := 0.05 * music_vol * MASTER * volume if on else 0.0
	hum_g = lerpf(hum_g, want, 1.0 - exp(-dt / (1.2 if want > 0 else 0.4)))
	if hum == null:
		if not on:
			return
		if hum_gen == null:
			hum_gen = AudioStreamGenerator.new()
		var gen := hum_gen
		gen.mix_rate = 22050.0
		gen.buffer_length = 0.25
		hum = AudioStreamPlayer.new()
		hum.stream = gen
		add_child(hum)
		hum.play()
		hum_pb = hum.get_stream_playback()
	if hum_pb == null:
		return
	var rate := 22050.0
	var n := hum_pb.get_frames_available()
	var a := 1.0 - exp(-TAU * 320.0 / rate)   # the low-pass at 320 Hz
	for i in n:
		hum_ph[2] = fmod(hum_ph[2] + 0.13 / rate, 1.0)
		var f2 := 82.6 + 1.6 * sin(TAU * hum_ph[2])
		hum_ph[0] = fmod(hum_ph[0] + 55.0 / rate, 1.0)
		hum_ph[1] = fmod(hum_ph[1] + f2 / rate, 1.0)
		var tri: float = 4.0 * absf(hum_ph[1] - 0.5) - 1.0
		var x: float = sin(TAU * hum_ph[0]) + tri
		hum_lp += a * (x - hum_lp)
		var v: float = hum_lp * hum_g
		hum_pb.push_frame(Vector2(v, v))
	if hum_g < 0.0005 and not on:
		hum.stop()
		hum.queue_free()
		hum = null
		hum_pb = null


func _exit_tree() -> void:
	if hum != null:   # quitting from Area 67: let the sound thread finish with it before anything is freed
		hum.stop()
		hum = null
		hum_pb = null
		OS.delay_msec(60)
	if mus_cur != null:
		mus_cur.stop()
		mus_cur.stream = null
	for f in fading:
		f[0].stop()
		f[0].stream = null
	for p in players:
		p.stop()
		p.stream = null
	tracks.clear()
	streams.clear()

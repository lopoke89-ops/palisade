extends SceneTree
## Sound effects as they leave the engine: recordings with their takes, left and right, distance, the limiter.
##   godot --headless --path godot --script res://tests/sfx_test.gd      (exit 0 = pass)

var fails := 0
var cap: AudioEffectCapture
var A: PalAudio


func check(cond: bool, what: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + what)
	if not cond:
		fails += 1


func _init() -> void:
	_run.call_deferred()


## play something, listen for a while: [left dB, right dB, peak, brightness (how fast the wave moves for its level)]
func _hear(what: Callable, secs := 0.7) -> Array:
	for p in A.players:
		p.stop()
	A.last_s.clear()
	A.voice_t.clear()
	await create_timer(0.25).timeout
	cap.clear_buffer()
	what.call()
	var l := 0.0
	var r := 0.0
	var pk := 0.0
	var hi := 0.0
	var prev := 0.0
	var until := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame
		for f in cap.get_buffer(cap.get_frames_available()):
			l += f.x * f.x
			r += f.y * f.y
			pk = maxf(pk, maxf(absf(f.x), absf(f.y)))
			hi += pow(f.x + f.y - prev, 2.0)
			prev = f.x + f.y
	return [10.0 * log(l + 1e-12) / log(10.0), 10.0 * log(r + 1e-12) / log(10.0), pk, hi / maxf(l + r, 1e-12)]


func _run() -> void:
	A = PalAudio.new()
	var s := Sim.new()
	s.new_game(1, "normal", {}, {"mode": "5", "map": "yard"})
	for k in s.walls.size():
		s.walls[k] = null
	A.sim = s
	A.music_vol = 0.0
	A.volume = 1.0
	root.add_child(A)
	cap = AudioEffectCapture.new()
	cap.buffer_length = 2.0
	AudioServer.add_bus_effect(0, cap)
	await create_timer(0.3).timeout
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sfx/recorded.json"))
	var wrong := []
	for n in rec:
		if A.takes.get(n, 1) != int(rec[n]) or not A.streams.has(n):
			wrong.append(n)
	check(rec.size() >= 36 and wrong.is_empty(), "%d recorded sounds have all their takes %s" % [rec.size(), wrong])
	var x: float = s.player.x
	var y: float = s.player.y
	var R := await _hear(func(): A.play("boom", x + 5, y - 5))
	var L := await _hear(func(): A.play("boom", x - 5, y + 5))
	var M := await _hear(func(): A.play("boom", x, y))
	var U := await _hear(func(): A.play("boom", x - 5, y - 5))
	var W := await _hear(func(): A.play("siren", x - 5, y + 5))
	print("  right %s\n  left %s\n  here %s\n  ahead %s\n  siren %s" % [R, L, M, U, W])
	check(R[1] - R[0] > 6.0 and L[0] - L[1] > 6.0, "a blast on the right is louder in the right ear (%.1f dB), on the left in the left (%.1f dB)" % [R[1] - R[0], L[0] - L[1]])
	check(absf(M[0] - M[1]) < 0.3 and absf(U[0] - U[1]) < 0.3, "one on you or straight ahead is in the middle")
	check(W[0] - W[1] > 6.0, "a warning comes from its side too")
	A.facing = PI
	var T := await _hear(func(): A.play("boom", x + 5, y - 5))
	A.facing = 0.0
	check(T[0] - T[1] > 6.0, "turned right round, the same blast is on the left")
	var near := await _hear(func(): A.play("ar", x + 1, y))
	var far := await _hear(func(): A.play("ar", x + 9, y + 9))
	check(far[3] < near[3] * 0.5 and maxf(far[0], far[1]) < maxf(near[0], near[1]) - 6.0, "a far shot is quieter and duller")
	var F := await _hear(func():
		for n in ["boom", "bigboom", "shotgun", "sniper", "zap", "hit2", "collapse", "ar", "smg", "rocket"]:
			A.play(n, x + 0.3, y))
	check(F[2] <= 0.96 and F[2] > 0.5, "ten loud sounds at once stay under the limit (peak %.2f)" % F[2])
	var UI := await _hear(func(): A.play("restock"))
	check(UI[2] > 0.01 and absf(UI[0] - UI[1]) < 0.1, "menu sounds play, in the middle")
	A.queue_free()
	print("ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails else 0)

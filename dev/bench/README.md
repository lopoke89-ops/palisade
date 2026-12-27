# Map benchmark

Times a seeded match and compares two versions of the game. Use it before and after every map or art change.

```powershell
python dev/bench/bench3d.py run --label river-before --game C:/path/to/old/godot --cases river,river:xl
python dev/bench/bench3d.py run --label river-after --game C:/path/to/new/godot --cases river,river:xl
python dev/bench/bench3d.py compare river-before river-after
```

`--game` is any `godot` folder that has been imported and holds `tests/bench3d.gd` (copy it into an older one). Results
go to `Palisade/bench/maps/<label>` (`PAL_BENCH_OUT` changes that). One case at one preset, three times, takes about a
minute. `compare` ends with GATE PASSED or GATE FAILED and says why.

## Before you run it

- One heavy program at a time. Take the performance slot in `PROJECT_BIBLE.md`. The runner waits while another Godot,
  Blender or Palisade is open.
- It opens game windows and plays no sound. Leave the PC alone while it runs.
- Every run gets an empty profile folder, so no save, setting or account is touched and the game's shader cache starts
  empty. The graphics driver's own cache isn't cleared, so a first-ever launch can still be slower than this shows.

## What is played

Cases are `yard`, `river`, `quarry` and `frost`, with `:xl` for the big one, and `understrip`. Phases, in order:

| Phase | What happens |
|---|---|
| calm | The empty map |
| raid | 28 raiders and the map's boss, everyone shooting; the fallen are replaced |
| terrain | The same, while 24 walls go up and fall one by one, pits open (Quarry) and the flood comes and goes (River) |
| blast | The same, with a large explosion every 20 frames |
| reload | The match restarted eight times, for load time and memory growth |

Two more on request: `phases=fx` sets off the five Understrip kill effects (`only=jackpot fx=jackpot` for one, equipped)
and `phases=mate only=jackpot net=host` has a teammate drop in wearing one. `pvp=ffa` plays that instead. Give these
extra options last, and a `--tag` to name the case.

## Reading it

- Vsync is off and the game steps 1/60 s a frame, so **p50 is the real cost of a frame**. A run locked to the monitor
  shows 16.7 ms whether the work took 3 or 15.
- Frame n shows the same fight in every run (`same fight`). Hitches are frames 8 ms over the phase's median after taking
  the median of each frame over the runs: what's left is the game's, not the PC's. A single run can't tell them apart.
- `script` is all game code, `view` the 3D update inside it (`world`, `people`, `fx`); `rcpu` and `rgpu` are the renderer.
- The first frame of `raid` is always a hitch: 28 raiders appear at once, which the game never does.
- If `compare` says the fight `differs`, the change touched the simulation. For an art change, that is a bug.
- `--resolution 1920x1080` for the 1080p target. Numbers from different PCs, resolutions or presets don't compare.

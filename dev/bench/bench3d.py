#!/usr/bin/env python3
"""The map benchmark: times seeded matches in godot/tests/bench3d.gd and compares versions. See README.md here.

  python dev/bench/bench3d.py run --label before --game path/to/godot --cases quarry,quarry:xl --presets high,low
  python dev/bench/bench3d.py compare before after
  python dev/bench/bench3d.py show after

Every run gets its own empty profile folder, so no real save, setting or account is read or written, and the game's
shader cache starts empty (the worst case for hitches). Each case runs --repeat times. The frames are the same in every
run, so a frame that is slow in most of them is the game's doing and one that is slow once is the PC's: hitches are
counted on the per-frame median.
"""
import argparse, json, os, shutil, statistics as st, subprocess, sys, tempfile, time
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
OUT = Path(os.environ.get("PAL_BENCH_OUT", REPO.parent / "bench" / "maps"))
HITCH = 8.0   # ms over the phase's median that counts as a hitch
BUSY = ("godot", "blender", "palisade")


def godot_exe(arg):
    for c in [arg, os.environ.get("GODOT"), str(REPO.parent / "bench/godot/Godot_v4.7.2-stable_win64_console.exe"), shutil.which("godot")]:
        if c and Path(c).exists():
            return c
    sys.exit("Godot not found: pass --godot or set GODOT")


def others():
    """other heavy programs that would spoil the timing (Windows; elsewhere, look yourself)"""
    if os.name != "nt":
        return []
    out = subprocess.run(["tasklist", "/fo", "csv", "/nh"], capture_output=True, text=True, errors="replace").stdout
    names = [l.split('","')[0].strip('"') for l in out.splitlines() if l]
    return sorted({n for n in names if n.lower().startswith(BUSY)})


def run(a):
    exe, game = godot_exe(a.godot), Path(a.game).resolve()
    dest = OUT / a.label
    dest.mkdir(parents=True, exist_ok=True)
    bad = 0
    for case in a.cases.split(","):
        mp, _, size = case.partition(":")
        mode = "5"
        if mp in ("understrip", "blackout"):
            mp, mode = "yard", mp
        name = case.replace(":", "_") + (("_" + a.tag) if a.tag else "")
        for preset in a.presets.split(","):
            for r in range(a.repeat):
                t0 = time.time()
                while others() and not a.force:   # one heavy program at a time: wait for it
                    if time.time() - t0 > a.wait:
                        sys.exit("still running after %d s: %s. Timings would be wrong; close it, or pass --force." % (a.wait, ", ".join(others())))
                    time.sleep(2)
                out = dest / f"{name}.{preset}.{r + 1}.json"
                out.unlink(missing_ok=True)
                prof = Path(tempfile.mkdtemp(prefix="palbench_"))
                env = dict(os.environ, APPDATA=str(prof), LOCALAPPDATA=str(prof), XDG_DATA_HOME=str(prof), XDG_CONFIG_HOME=str(prof), XDG_CACHE_HOME=str(prof))
                cmd = [exe, "--path", str(game), "--audio-driver", "Dummy", "--rendering-driver", "opengl3", "--resolution", a.resolution,
                       "--fixed-fps", "60", "--script", "res://tests/bench3d.gd", "--", f"out={out.as_posix()}", f"map={mp}", f"size={size or 'std'}",
                       f"mode={mode}", f"preset={preset}"] + a.opt
                t0 = time.time()
                try:
                    p = subprocess.run(cmd, env=env, capture_output=True, text=True, errors="replace", timeout=a.timeout)
                    log = p.stdout + p.stderr
                except subprocess.TimeoutExpired as e:
                    log = "TIMEOUT " + str(e.stdout or "")
                shutil.rmtree(prof, ignore_errors=True)
                (dest / f"{name}.{preset}.{r + 1}.log").write_text(log, encoding="utf8")
                errs = [l for l in log.splitlines() if "SCRIPT ERROR" in l or "Parse Error" in l]
                ok = out.exists() and not errs
                bad += not ok
                print(f"{name:22} {preset:6} run {r + 1}: {'ok' if ok else 'FAILED ' + '; '.join(errs[:2])} {time.time() - t0:.0f} s", flush=True)
    show(a.label)
    return bad


def pct(v, p):
    v = sorted(v)
    return v[min(len(v) - 1, int(len(v) * p))]


def load(label):
    d = Path(label) if Path(label).is_dir() else OUT / label
    cases = {}
    for f in sorted(d.glob("*.json")):
        case, preset, _ = f.name[:-5].rsplit(".", 2)
        cases.setdefault((case, preset), []).append(json.loads(f.read_text(encoding="utf8")))
    if not cases:
        sys.exit(f"no results in {d}")
    return cases


def digest(runs):
    """one case: per-frame medians over its runs, summed up by phase"""
    cols = runs[0]["cols"]
    n = min(len(r["rows"]) for r in runs)
    med = [[st.median(r["rows"][i][c] for r in runs) for c in range(len(cols))] for i in range(n)]
    ends = [p[1] for p in runs[0]["phases"][1:]] + [n]
    out = {}
    for (phase, a), b in zip(runs[0]["phases"], ends):
        part = med[a:b]
        wall = [x[0] / 1000 for x in part]
        base = st.median(wall)
        marks = {}
        for i, what in runs[0]["marks"]:
            marks.setdefault(i, []).append(what)
        hitches = []
        for i, w in enumerate(wall):
            if w > base + HITCH:
                near = [m for k in range(max(0, i - 3), i + 1) for m in marks.get(a + k, [])]
                hitches.append((i, round(w, 1), ", ".join(near)))
        raw = [x[0] / 1000 for r in runs for x in r["rows"][a:b]]
        out[phase] = {"p50": base, "p95": pct(wall, .95), "p99": pct(wall, .99), "max": max(wall), "raw_max": max(raw), "hitches": hitches,
                      **{c: st.median(x[k] for x in part) / 1000 for k, c in enumerate(cols) if 0 < k < len(cols) - 2},
                      "world_max": max(x[cols.index("world")] for x in part) / 1000,
                      "draws": st.median(x[-2] for x in part), "prims": st.median(x[-1] for x in part),
                      "same_fight": len({r["states"][phase] for r in runs}) == 1, "state": runs[0]["states"][phase], "marks": runs[0]["marks"], "wall": wall, "at": a}
    return out


def show(label):
    for (case, preset), runs in load(label).items():
        r = runs[0]
        print(f"\n{label} · {case} · {preset} · {len(runs)} runs · {r['size'][0]}x{r['size'][1]} · {r['gpu']}")
        print(f"  match load {st.median(x['load_ms'] for x in runs):.0f} ms (of it warm-up {st.median(x['warm_ms'] for x in runs):.0f}) · video {r['memory']['video_mb']:.0f} MB")
        print("  phase     p50   p95   p99   max | script  view world people  fx |  rcpu  rgpu | draws   prims | same fight | hitches (frame, ms, cause)")
        for ph, d in digest(runs).items():
            h = "; ".join(f"{i} {w} {c}".strip() for i, w, c in d["hitches"][:6]) + (" …" if len(d["hitches"]) > 6 else "")
            print(f"  {ph:8}{d['p50']:5.1f} {d['p95']:5.1f} {d['p99']:5.1f} {d['max']:5.1f} | {d['script']:5.2f} {d['view']:5.2f} {d['world']:5.2f} {d['people']:5.2f} {d['effects']:5.2f} | {d['rcpu']:5.2f} {d['rgpu']:5.2f} | {d['draws']:5.0f} {d['prims']:8.0f} | {'yes' if d['same_fight'] else 'NO '}        | {h or 'none'}")
        q = [x["reloads"] for x in runs if x["reloads"]]
        if q:
            a, b = q[0][1], q[0][-1]   # the first restart still fills caches
            print("  restarts %d: load %.0f ms · per restart after the first: objects %+.0f, nodes %+.0f, resources %+.0f, RAM %+.2f MB, video %+.2f MB · orphans %d" % (
                len(q[0]), st.median(x["load_ms"] for x in q[0]), *[(b[k] - a[k]) / (len(q[0]) - 2) for k in ("objects", "nodes", "resources", "ram_mb", "video_mb")], b["orphans"]))


def compare(a):
    A, B = load(a.before), load(a.after)
    fails = []
    print("gate: p95 up by more than %.0f%% and 0.5 ms, a new hitch, or memory growing each restart\n" % a.slack)
    print("case                   preset phase     p50            p95            script         view           render cpu     gpu            draws          hitches  fight")
    for key in A:
        if key not in B:
            continue
        x, y = digest(A[key]), digest(B[key])
        for ph in x:
            if ph not in y:
                continue
            p, q = x[ph], y[ph]
            cell = lambda k, f="%.2f": (f % p[k] + "→" + f % q[k]).ljust(15)
            print(f"{key[0]:22} {key[1]:6} {ph:8} " + cell("p50") + cell("p95") + cell("script") + cell("view") + cell("rcpu") + cell("rgpu") + cell("draws", "%.0f")
                  + f"{len(p['hitches'])}→{len(q['hitches'])}      " + ("same" if p["state"] == q["state"] else "differs"))
            if q["p95"] > p["p95"] * (1 + a.slack / 100) and q["p95"] > p["p95"] + 0.5:
                fails.append(f"{key[0]} {key[1]} {ph}: p95 {p['p95']:.2f} → {q['p95']:.2f} ms")
            if len(q["hitches"]) > len(p["hitches"]):
                fails.append(f"{key[0]} {key[1]} {ph}: hitches {len(p['hitches'])} → {len(q['hitches'])}: {q['hitches'][:3]}")
        for r in B[key][:1]:
            if len(r["reloads"]) > 3:
                g = [m["resources"] for m in r["reloads"][1:]]
                if g[-1] > g[0] and all(v >= u for u, v in zip(g, g[1:])):
                    fails.append(f"{key[0]} {key[1]}: resources grow with every restart, {g}")
    print("\n" + ("GATE FAILED\n  " + "\n  ".join(fails) if fails else "GATE PASSED"))
    return len(fails)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf8")
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    r = sub.add_parser("run")
    r.add_argument("--label", required=True)
    r.add_argument("--game", default=str(REPO / "godot"))
    r.add_argument("--cases", default="yard,river,quarry,quarry:xl")
    r.add_argument("--presets", default="high,low")
    r.add_argument("--repeat", type=int, default=3)
    r.add_argument("--resolution", default="1600x900")
    r.add_argument("--godot")
    r.add_argument("--tag", default="", help="added to the case's name, for runs with other options")
    r.add_argument("--timeout", type=int, default=240)
    r.add_argument("--wait", type=int, default=300, help="seconds to wait for another Godot, Blender or Palisade to finish")
    r.add_argument("--force", action="store_true", help="time anyway")
    r.add_argument("opt", nargs="*", help="options for bench3d.gd, as phases=fx warm=off")
    c = sub.add_parser("compare")
    c.add_argument("before")
    c.add_argument("after")
    c.add_argument("--slack", type=float, default=10.0)
    s = sub.add_parser("show")
    s.add_argument("label")
    a = ap.parse_args()
    sys.exit(min(1, {"run": run, "compare": compare, "show": lambda a: show(a.label) or 0}[a.cmd](a) or 0))

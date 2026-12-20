#!/bin/bash
# bench.sh: compare graphics backends for Queens Domain.app.
#
# For each backend x resolution it launches the game through the app's own launcher,
# waits WARMUP seconds (loading / shader compilation), then records Apple's Metal HUD
# frame counter for DURATION seconds, screenshots only the game window, and quits the game.
#
# Scenarios:
#   menu    no input; measures the main menu / attract scene (repeatable, unattended)
#   manual  you play during the DURATION window (e.g. walk a fixed route in the first area);
#           the script beeps when recording starts and stops
#
# Usage: bench.sh [-b "dxmt d3dmetal-dx11 d3dmetal-dx12"] [-r "1728x1117 3456x2234"]
#                 [-s menu|manual] [-w 45] [-d 60] [-n 1]
# Output: bench/results/<timestamp>/ (per-run HUD log, CSV, screenshot, summary.md)
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
APP="${QD_APP:-$HOME/Applications/Queens Domain.app}"
LAUNCHER="$APP/Contents/MacOS/QueensDomain"
DATA="$HOME/Library/Application Support/Queens Domain"
WINID="$APP/Contents/Resources/bin/winid"

BACKENDS="dxmt"; [ -d "$APP/Contents/Resources/wine" ] && BACKENDS="dxmt d3dmetal-dx11 d3dmetal-dx12"
RESOLUTIONS="1728x1117"
SCENARIO=menu WARMUP=45 DURATION=60 REPEATS=1
while getopts "b:r:s:w:d:n:" o; do
  case $o in b) BACKENDS=$OPTARG;; r) RESOLUTIONS=$OPTARG;; s) SCENARIO=$OPTARG;; w) WARMUP=$OPTARG;; d) DURATION=$OPTARG;; n) REPEATS=$OPTARG;; *) exit 1;; esac
done
OUT="$HERE/results/$(date +%Y%m%d-%H%M%S)"; mkdir -p "$OUT"
echo "backend,resolution,run,avg_fps,p5_fps,min_fps,stutters,samples,peak_rss_mb" > "$OUT/results.csv"

runtime_for() { case $1 in dxmt) echo "$APP/Contents/Resources/wine-dxmt|$DATA/prefix-dxmt";; *) echo "$APP/Contents/Resources/wine|$DATA/prefix";; esac; }

kill_game() {
  IFS='|' read -r root prefix <<<"$(runtime_for "$1")"
  WINEPREFIX="$prefix" "$root/bin/wineserver" -k 2>/dev/null
  WINEPREFIX="$prefix" "$root/bin/wineserver" -w 2>/dev/null
}

for b in $BACKENDS; do
  for res in $RESOLUTIONS; do
    for n in $(seq 1 "$REPEATS"); do
      tag="$b-$res-$n"; hud="$OUT/$tag.hud.log"
      echo "=== $tag: launching (warmup ${WARMUP}s, record ${DURATION}s, scenario $SCENARIO)"
      kill_game "$b"
      QD_BACKEND="$b" QD_METAL_HUD=1 QD_FULLSCREEN=0 MTL_HUD_LOG_ENABLED=1 \
        QD_EXTRA_ARGS="-ResX=${res%x*} -ResY=${res#*x} -nosplash" \
        "$LAUNCHER" > "$OUT/$tag.launcher.log" 2>&1 &
      sleep "$WARMUP"
      [ "$SCENARIO" = manual ] && { afplay /System/Library/Sounds/Glass.aiff & echo "    recording: play now"; }
      /usr/bin/log stream --level debug --style compact \
        --predicate 'eventMessage BEGINSWITH "metal-HUD:" AND category == "Logging"' > "$hud" 2>&1 &
      lp=$!
      peak=0; end=$((SECONDS + DURATION))
      while [ $SECONDS -lt $end ]; do
        rss=$(ps -axo rss=,command= | awk 'tolower($0) ~ /wine|\.exe|shipping/ && !/wineserver|log stream/ {s+=$1} END {print int(s/1024)}')
        [ "${rss:-0}" -gt "$peak" ] && peak=$rss
        sleep 2
      done
      kill $lp 2>/dev/null; wait $lp 2>/dev/null
      [ "$SCENARIO" = manual ] && afplay /System/Library/Sounds/Submarine.aiff &
      if wid=$("$WINID" 2>/dev/null | cut -d' ' -f1) && [ -n "$wid" ]; then
        screencapture -x -o -l "$wid" "$OUT/$tag.png"
      else
        echo "    (no game window found for screenshot)"
      fi
      kill_game "$b"
      python3 -I - "$hud" "$b" "$res" "$n" "$peak" >> "$OUT/results.csv" <<'EOF'
import sys, re, datetime, statistics
path, b, res, n, peak = sys.argv[1:]
pts = []
for line in open(path, errors="replace"):
    m = re.match(r"(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\.\d+).*metal-HUD: (\d+),", line)
    if m:
        t = datetime.datetime.strptime(m.group(1), "%Y-%m-%d %H:%M:%S.%f").timestamp()
        pts.append((t, int(m.group(2))))
# HUD logs each line twice (two log senders); keep unique frame counters, in order
seen, uniq = set(), []
for t, f in pts:
    if f not in seen: seen.add(f); uniq.append((t, f))
fps = [(f2 - f1) / (t2 - t1) for (t1, f1), (t2, f2) in zip(uniq, uniq[1:]) if t2 > t1 and f2 >= f1]
if len(fps) < 3:
    print(f"{b},{res},{n},NA,NA,NA,NA,{len(fps)},{peak}"); sys.exit()
avg = (uniq[-1][1] - uniq[0][1]) / (uniq[-1][0] - uniq[0][0])
srt = sorted(fps); p5 = srt[max(0, int(len(srt) * 0.05) - 1)]
med = statistics.median(fps); stutters = sum(1 for x in fps if x < 0.5 * med)
print(f"{b},{res},{n},{avg:.1f},{p5:.1f},{min(fps):.1f},{stutters},{len(fps)},{peak}")
EOF
      tail -1 "$OUT/results.csv"
    done
  done
done

python3 -I - "$OUT" <<'EOF' > "$OUT/summary.md"
import sys, csv, os
out = sys.argv[1]
rows = list(csv.DictReader(open(os.path.join(out, "results.csv"))))
print("# Queens Domain backend benchmark\n")
print("| Backend | Resolution | Run | Avg fps | 5% low | Min | Stutters | Peak RAM (MB) |")
print("|---|---|---|---|---|---|---|---|")
for r in rows:
    print(f"| {r['backend']} | {r['resolution']} | {r['run']} | {r['avg_fps']} | {r['p5_fps']} | {r['min_fps']} | {r['stutters']} | {r['peak_rss_mb']} |")
ok = [r for r in rows if r["avg_fps"] != "NA"]
if ok:
    best = max(ok, key=lambda r: (float(r["p5_fps"]), float(r["avg_fps"])))
    print(f"\n**Best (highest 5% low, then average):** {best['backend']} at {best['resolution']}")
print("\nFps comes from the Metal HUD frame counter sampled about once a second. Stutters are seconds below half the median fps.")
EOF
cat "$OUT/summary.md"
echo "Results: $OUT"

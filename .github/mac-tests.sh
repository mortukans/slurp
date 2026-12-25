#!/bin/bash
# R01 review capture on the owner's Mac mini (same steps as .github/workflows/review-capture.yml).
# The part to run is the first word of .github/mac-part.txt: unit | smoke | screens | live | preview | sizes | extra
# Each part writes BUILD-INFO.txt. Only simulators this script creates are touched (by ID), and they are deleted at the end.
set -uo pipefail
cd "$(dirname "$0")/../app"

PART=$(awk 'NR==1{print $1}' ../.github/mac-part.txt 2>/dev/null)
PART=${PART:-smoke}
BUNDLE=lv.slurp.app
OUT="$RESULTS_DIR"
mkdir -p "$OUT/screens/390" "$OUT/screens/375" "$OUT/screens/440" "$OUT/video" "$OUT/logs/crashes" "$OUT/raw" "$OUT/xcres-tmp"
RAW="$OUT/raw"
stamp() { echo "===== $(date -u '+%Y-%m-%d %H:%M:%S UTC') $*" | tee -a "$OUT/logs/timeline.txt"; }
stamp "part=$PART start"

CREATED=()
cleanup() {
  for id in "${CREATED[@]:-}"; do
    [ -n "$id" ] || continue
    xcrun simctl shutdown "$id" >/dev/null 2>&1 || true
    xcrun simctl delete "$id" >/dev/null 2>&1 || true
  done
  rm -rf "$OUT/xcres-tmp"
}
trap cleanup EXIT

RT=$(xcrun simctl list runtimes -j | python3 -c "import json,sys; r=[x for x in json.load(sys.stdin)['runtimes'] if x.get('isAvailable') and x.get('platform')=='iOS']; r.sort(key=lambda x:[int(p) for p in x['version'].split('.')]); print(r[-1]['identifier'])")
mksim() {
  local name=$1; shift
  for t in "$@"; do
    if id=$(xcrun simctl create "$name-$$" "com.apple.CoreSimulator.SimDeviceType.$t" "$RT" 2>/dev/null); then
      echo "$name -> $t ($id) runtime $RT" >> "$OUT/logs/devices.txt"
      echo "$id"; return 0
    fi
  done
  echo "$name -> none of: $* on $RT" >> "$OUT/logs/devices.txt"
  return 1
}

{
  echo "part: $PART"
  echo "git commit: $(git rev-parse HEAD 2>/dev/null || echo unknown)"
  echo "app tree (git rev-parse HEAD:app): $(git rev-parse HEAD:app 2>/dev/null || echo unknown)"
  xcodebuild -version
  echo "simulator runtime: $RT"
  sw_vers
  echo "machine: owner's Mac mini (shared with other jobs)"
} > "$OUT/BUILD-INFO.txt"
cat "$OUT/BUILD-INFO.txt"

# ---------- Build once (Debug, simulator) ----------
xcodegen generate || exit 1
XC=(-project Slurp.xcodeproj -scheme SlurpReview -configuration Debug -destination "id=$SIMULATOR_ID"
    -derivedDataPath "$DERIVED_DATA" -clonedSourcePackagesDirPath "$PACKAGES_DIR" CODE_SIGNING_ALLOWED=NO)
xcodebuild clean build-for-testing "${XC[@]}" 2>&1 | tee "$OUT/logs/build.txt"
grep -qF "** TEST BUILD SUCCEEDED **" "$OUT/logs/build.txt" || { stamp "BUILD FAILED"; exit 1; }
{ echo "warnings (unique): $(grep -E 'warning:' "$OUT/logs/build.txt" | sort -u | wc -l)"; grep -E "warning:" "$OUT/logs/build.txt" | sort -u; } > "$OUT/logs/build-summary.txt"
APP="$DERIVED_DATA/Build/Products/Debug-iphonesimulator/Slurp.app"
stamp "build done"

U390=$(mksim R01-390 iPhone-16e iPhone-14 iPhone-13) && CREATED+=("$U390")
boot() {
  xcrun simctl boot "$1" >/dev/null 2>&1 || true
  xcrun simctl bootstatus "$1" -b >/dev/null
  xcrun simctl install "$1" "$APP"
  xcrun simctl status_bar "$1" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 --dataNetwork wifi >/dev/null 2>&1 || true
}
boot "$U390"
XU=(-project Slurp.xcodeproj -scheme SlurpReview -configuration Debug -destination "id=$U390"
    -derivedDataPath "$DERIVED_DATA" -clonedSourcePackagesDirPath "$PACKAGES_DIR" -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO)

shot() { # udid dir name args...
  local u=$1 dir=$2 name=$3; shift 3
  xcrun simctl terminate "$u" "$BUNDLE" >/dev/null 2>&1 || true
  sleep 1
  xcrun simctl launch "$u" "$BUNDLE" "$@" >/dev/null
  sleep 8
  xcrun simctl io "$u" screenshot "$OUT/screens/$dir/$name.png" >/dev/null 2>&1
  # A freshly booted simulator can take longer than 8 s to draw the first frame: a near-empty PNG is retaken.
  local tries=0
  while [ "$(wc -c < "$OUT/screens/$dir/$name.png" 2>/dev/null || echo 0)" -lt 150000 ] && [ $tries -lt 3 ]; do
    tries=$((tries+1)); sleep 10
    xcrun simctl io "$u" screenshot "$OUT/screens/$dir/$name.png" >/dev/null 2>&1
    echo "$dir/$name.png retaken after $((tries*10)) s more (first capture was nearly empty)" >> "$OUT/logs/screens-launch-args.txt"
  done
  echo "$dir/$name.png <- $*" >> "$OUT/logs/screens-launch-args.txt"
}
shots() { # udid dir < list
  while IFS='|' read -r name args; do
    [ -z "$name" ] && continue
    shot "$1" "$2" "$name" $args
  done
}
now() { python3 -c 'import time; print("%.3f" % time.time())'; }
uitest() { # name test  (output to log and stdout)
  xcodebuild test-without-building "${XU[@]}" -only-testing:"$2" -resultBundlePath "$OUT/xcres-tmp/$1.xcresult" 2>&1 | tee "$OUT/logs/uitest-$1.txt" >/dev/null
}
record() { # name test [stop-marker] [max-seconds]
  local name=$1 test=$2 stop=${3:-} maxs=${4:-0}
  local log="$OUT/logs/uitest-$name.txt"
  : > "$log"
  # The simulator recorder sometimes stops by itself in long live runs (seen at 2:47 and 0:32): record in
  # segments, start a new one whenever the last one ended, join them at the end (a gap of about 1 s each).
  rm -f "$RAW/$name.stoprec" "$RAW"/seg-"$name"-*.mov
  (
    k=0
    while [ ! -f "$RAW/$name.stoprec" ] && [ $k -lt 40 ]; do
      k=$((k+1))
      xcrun simctl io "$U390" recordVideo --codec=h264 --force "$RAW/seg-$name-$(printf %02d $k).mov" >> "$RAW/$name.rec.txt" 2>&1 &
      echo $! > "$RAW/$name.recpid"
      wait $!
      [ -f "$RAW/$name.stoprec" ] || echo "segment $k ended by itself at $(date -u +%H:%M:%S)" >> "$RAW/$name.rec.txt"
    done
  ) &
  local rp=$!
  sleep 2
  now > "$RAW/$name.start"
  stamp "record $name ($test)"
  uitest "$name" "$test" &
  local xp=$!
  if [ "$maxs" -gt 0 ]; then
    local t0=$(date +%s)
    while kill -0 $xp 2>/dev/null; do
      [ -n "$stop" ] && grep -qF "[MARK] $stop" "$log" && break
      if [ $(( $(date +%s) - t0 )) -gt "$maxs" ]; then
        stamp "record $name: time cap ${maxs}s reached, stopping the test"
        pkill -INT -P $xp 2>/dev/null; kill -INT $xp 2>/dev/null; sleep 5
        pkill -f "xcres-tmp/$name.xcresult" 2>/dev/null || true
        break
      fi
      sleep 1
    done
  elif [ -n "$stop" ]; then
    while kill -0 $xp 2>/dev/null; do grep -qF "[MARK] $stop" "$log" && break; sleep 1; done
  else
    wait $xp || true
  fi
  sleep 2
  touch "$RAW/$name.stoprec"
  kill -INT "$(cat "$RAW/$name.recpid" 2>/dev/null)" 2>/dev/null || true
  wait $rp 2>/dev/null || true
  local segs=( "$RAW"/seg-"$name"-*.mov )
  if [ ${#segs[@]} -eq 1 ] && [ -f "${segs[0]}" ]; then
    mv "${segs[0]}" "$RAW/$name.mp4"
  elif [ ${#segs[@]} -gt 1 ]; then
    : > "$RAW/$name.concat.txt"
    for f in "${segs[@]}"; do echo "file '$f'" >> "$RAW/$name.concat.txt"; done
    ffmpeg -loglevel error -y -f concat -safe 0 -i "$RAW/$name.concat.txt" -c copy "$RAW/$name.mp4" \
      || ffmpeg -loglevel error -y -f concat -safe 0 -i "$RAW/$name.concat.txt" -c:v libx264 -crf 23 -an "$RAW/$name.mp4"
    echo "joined ${#segs[@]} segments" >> "$RAW/$name.rec.txt"
    rm -f "${segs[@]}"
  fi
  [ -n "$stop" ] && { wait $xp || true; }
  grep -E "Test Case .*(passed|failed)" "$log" | tail -2 || true
}
export_shots() { # copy XCUIScreen attachments of every result bundle
  for r in "$OUT"/xcres-tmp/*.xcresult; do
    [ -d "$r" ] || continue
    local n; n=$(basename "$r" .xcresult)
    mkdir -p "$RAW/att-$n"
    xcrun xcresulttool export attachments --path "$r" --output-path "$RAW/att-$n" >/dev/null 2>&1 || continue
    python3 - "$RAW/att-$n" "$OUT/screens/390" <<'PY'
import json, os, re, shutil, sys
src, dst = sys.argv[1], sys.argv[2]
path = os.path.join(src, "manifest.json")
if os.path.exists(path):
    for test in json.load(open(path)):
        for a in test.get("attachments", []):
            m = re.match(r"shot-([A-Za-z0-9\-]+?)(_\d+_[0-9A-Fa-f\-]+)?(\.png)?$", a.get("suggestedHumanReadableName", ""))
            if m:
                name = m.group(1)
                out = os.path.join(dst, (name if name.startswith("B-") else "uitest-" + name) + ".png")
                shutil.copy(os.path.join(src, a["exportedFileName"]), out)
                print("saved", out)
PY
  done
}
videos() {
  for raw in "$RAW"/*.mp4; do
    [ -f "$raw" ] || continue
    local name; name=$(basename "$raw" .mp4)
    ffprobe -v error -show_entries stream=width,height,avg_frame_rate,r_frame_rate,nb_frames -show_entries format=duration -of compact "$raw" > "$OUT/video/$name.source-info.txt" 2>&1 || true
    ffmpeg -loglevel error -y -i "$raw" -vf "fps=30,scale=720:-2" -c:v libx264 -preset medium -crf 27 -pix_fmt yuv420p -movflags +faststart -an "$OUT/video/$name.mp4" || cp "$raw" "$OUT/video/$name.mp4"
  done
  python3 - "$RAW" "$OUT/logs" "$OUT/video" <<'PY'
import os, re, subprocess, sys
raw, logs, video = sys.argv[1:4]
def steps(name):
    start = float(open(os.path.join(raw, name + ".start")).read())
    for line in open(os.path.join(logs, "uitest-%s.txt" % name), errors="replace"):
        m = re.search(r"\[STEP (\d+\.\d+)\] (.*)", line)
        if m: yield float(m.group(1)) - start, m.group(2)
def cut(src, dst, t0, t1=None):
    cmd = ["ffmpeg", "-loglevel", "error", "-y", "-ss", "%.2f" % max(0, t0), "-i", src]
    if t1: cmd += ["-t", "%.2f" % (t1 - max(0, t0))]
    subprocess.call(cmd + ["-c:v", "libx264", "-preset", "medium", "-crf", "27", "-pix_fmt", "yuv420p", "-movflags", "+faststart", "-an", dst])
clipstart = {}
for f in sorted(os.listdir(video)):
    if f.startswith("B-") and f.endswith(".mp4"):
        name = f[:-4]
        try:
            t = next(t for t, s in steps(name) if s.startswith("CLIP-START"))
        except (StopIteration, OSError):
            continue
        full = os.path.join(video, name + ".full.mp4")
        os.rename(os.path.join(video, f), full)
        cut(full, os.path.join(video, f), t - 3)
        os.remove(full)
        clipstart[name] = max(0, t - 3)
try:
    st = dict((s.split()[0], t) for t, s in steps("02-ads-levels-4-to-8") if s.startswith("CLIP-B-009"))
    src = os.path.join(video, "02-ads-levels-4-to-8.mp4")
    if "CLIP-B-009-START" in st and os.path.exists(src):
        cut(src, os.path.join(video, "B-009.mp4"), st["CLIP-B-009-START"] - 3, st.get("CLIP-B-009-END"))
        clipstart["B-009"] = ("02-ads-levels-4-to-8", max(0, st["CLIP-B-009-START"] - 3))
except OSError:
    pass
for f in sorted(os.listdir(raw)):
    if not f.endswith(".start"): continue
    name = f[:-6]
    offset = clipstart.get(name, 0)
    out = []
    try:
        for t, s in steps(name):
            t -= offset
            if t >= 0: out.append("%d:%05.2f  %s" % (int(t // 60), t % 60, s))
    except OSError:
        continue
    open(os.path.join(video, name + ".steps.txt"), "w").write(
        "Times from the UI test log, relative to the start of this video file (about +-1 s).\n" + "\n".join(out) + "\n")
PY
}
crashes() {
  local found=0
  for f in ~/Library/Logs/DiagnosticReports/*.ips; do
    [ -f "$f" ] || continue
    [ "$f" -nt "$OUT/BUILD-INFO.txt" ] || continue
    if grep -qE '"(app_name|procName)" *: *"Slurp"|lv\.slurp\.app' "$f"; then cp "$f" "$OUT/logs/crashes/"; found=1; fi
  done
  [ $found = 0 ] && echo "NONE: no Slurp crash report in ~/Library/Logs/DiagnosticReports during part $PART ($(date -u))." > "$OUT/logs/crashes/NONE.txt"
}

logstart() {
  xcrun simctl spawn "$U390" log stream --level debug --style compact \
    --predicate 'process == "Slurp" OR subsystem == "lv.slurp.app"' > "$OUT/logs/console-stream-full.txt" 2>&1 &
  LOGPID=$!
}
finish_recordings() { # title of the session for ads-log.txt
  kill $LOGPID 2>/dev/null || true
  export_shots
  videos
  {
    echo "# AdDirector decisions (DEBUG log line [ADS], AdDirector.debugLog). Simulator, Debug build, see BUILD-INFO.txt."
    echo "## $1"
    grep -h "\[ADS\]" "$OUT/logs/console-stream-full.txt" || echo "(no lines)"
    echo
    echo "## analytics lines about ads"
    grep -hE "ad_shown|ad_skipped|ad_not_ready|rewarded" "$OUT/logs/console-stream-full.txt" | grep -v "\[ADS\]" | head -400 || true
  } > "$OUT/logs/ads-log-$PART.txt"
  grep -E "^[0-9-]+ [0-9:.]+ +(E|F) |[Ww]arning|[Ee]rror|[Ff]ail" "$OUT/logs/console-stream-full.txt" > "$OUT/logs/console-$PART.txt" || true
  gzip -9 "$OUT/logs/console-stream-full.txt"
  mv "$OUT/logs/console-stream-full.txt.gz" "$OUT/logs/console-stream-full-$PART.txt.gz"
  stamp "post-processing done"
}
fresh_install() {
  xcrun simctl terminate "$U390" "$BUNDLE" >/dev/null 2>&1 || true
  xcrun simctl uninstall "$U390" "$BUNDLE" || true
  xcrun simctl privacy "$U390" reset all "$BUNDLE" >/dev/null 2>&1 || true
}

case "$PART" in
unit)
  # C01: compile check plus all unit tests (SlurpTests), output not hidden so failures are listed.
  xcodebuild test-without-building "${XC[@]}" -only-testing:SlurpTests -parallel-testing-enabled NO 2>&1 | tee "$OUT/logs/tests.txt"
  R=${PIPESTATUS[0]}
  stamp "unit tests done (exit $R)"
  exit $R
  ;;

fleet)
  # 2026-12-25: unit tests, the FleetTests UI tests (real asserts), and the start while iOS's notification service does
  # not answer (stopped on purpose, only in the simulator made here), then a few pictures.
  FAIL=0
  if [ "$(awk 'NR==1{print $2}' ../.github/mac-part.txt)" = "shop" ]; then   # only the test shop, while working on it
    uitest shop SlurpUITests/StandInShopTests; export_shots
    grep -E "error:|Test Case .*(passed|failed)|\[STEP" "$OUT/logs/uitest-shop.txt"
    grep -qF "** TEST EXECUTE SUCCEEDED **" "$OUT/logs/uitest-shop.txt" || FAIL=1
    exit $FAIL
  fi
  xcodebuild test-without-building "${XC[@]}" -only-testing:SlurpTests -parallel-testing-enabled NO 2>&1 | tee "$OUT/logs/tests.txt" | grep -E "error:|Executed|failed" || true
  grep -qF "** TEST EXECUTE SUCCEEDED **" "$OUT/logs/tests.txt" || FAIL=1
  stamp "unit tests done (fail=$FAIL)"
  xcodebuild test-without-building "${XU[@]}" -only-testing:SlurpUITests/FleetTests 2>&1 | tee "$OUT/logs/uitest-fleet.txt" | grep -E "error:|Test Case .*(passed|failed)" || true
  grep -qF "** TEST EXECUTE SUCCEEDED **" "$OUT/logs/uitest-fleet.txt" || FAIL=1
  stamp "FleetTests done (fail=$FAIL)"
  # Second look 2026-12-25: a real page as the ad, Google's real form (fresh install each), the local test shop.
  for t in StandInAdTests StandInShopTests StandInLiveTests/testSlowConsentFormDoesNotHoldThePlayer StandInLiveTests/testMissedTrackingQuestionAndBannerComeAgain; do
    case $t in StandInLiveTests*) fresh_install; xcrun simctl install "$U390" "$APP";; esac
    n=${t##*/}
    uitest "$n" "SlurpUITests/$t"
    grep -E "error:|Test Case .*(passed|failed)|\[STEP .*(waited|paid|banner:)" "$OUT/logs/uitest-$n.txt" || true
    grep -qF "** TEST EXECUTE SUCCEEDED **" "$OUT/logs/uitest-$n.txt" || FAIL=1
  done
  export_shots
  stamp "StandInTests done (fail=$FAIL)"
  notifpids() { xcrun simctl spawn "$U390" launchctl list | awk 'tolower($3) ~ /usernotif/ && $1 ~ /^[0-9]+$/ {print $1}'; }
  for k in normal frozen1 frozen2; do
    xcrun simctl terminate "$U390" "$BUNDLE" >/dev/null 2>&1 || true
    [ $k = frozen1 ] && for d in $(notifpids); do echo "stop $d" >> "$OUT/logs/hang.txt"; kill -STOP "$d"; done
    P=$(xcrun simctl launch "$U390" "$BUNDLE" | awk '{print $2}'); sleep 8
    sample "$P" 1 -file "$OUT/logs/hang-$k.txt" >/dev/null 2>&1 || true
    # The first thread of the call graph is the main thread (its queue name changes while it is blocked).
    awk '/^Call graph/ {on=1} on && /^    [0-9]+ Thread/ {n++} n>1 {exit} on {print}' "$OUT/logs/hang-$k.txt" > "$OUT/logs/hang-$k-main.txt" 2>/dev/null
    N=$(grep -cE 'removePendingNotificationRequests|UNUserNotificationCenter' "$OUT/logs/hang-$k-main.txt")
    echo "$k: main thread inside the notification service: $N lines" | tee -a "$OUT/logs/hang.txt"
    [ "$N" = 0 ] || FAIL=1
    grep -q "Thread" "$OUT/logs/hang-$k-main.txt" || { echo "$k: no sample" | tee -a "$OUT/logs/hang.txt"; FAIL=1; }
    xcrun simctl io "$U390" screenshot "$OUT/screens/390/start-$k.png" >/dev/null 2>&1
  done
  for d in $(notifpids); do kill -CONT "$d"; done
  stamp "frozen notification service done"
  if [ "$(awk 'NR==1{print $2}' ../.github/mac-part.txt)" = "pictures" ]; then
    shots "$U390" 390 <<'EOF2'
03_map|-preview -screen map
04_play_ramen|-preview -screen play -level 26
10_win|-preview -screen win
11_fail|-preview -screen fail
17_kitchen|-preview -screen kitchen
18_shop|-preview -screen shop
23_pause|-preview -screen pause
24_gift|-preview -screen gift
level-300|-preview -screen play -level 300
shop-offline|-preview -screen shopoffline
EOF2
  fi
  crashes
  stamp "part=$PART end (fail=$FAIL)"
  exit $FAIL
  ;;

perf)
  # C01-24: time to build the board (DEBUG log "[PERF] rebuild"), cold launches straight onto levels 26, 140, 300.
  xcrun simctl bootstatus "$SIMULATOR_ID" -b
  xcrun simctl install "$SIMULATOR_ID" "$APP"
  xcrun simctl spawn "$SIMULATOR_ID" log stream --level debug --style compact --predicate 'subsystem == "lv.slurp.app" AND category == "perf"' > "$OUT/logs/perf-stream.txt" 2>&1 &
  LP=$!
  sleep 3
  for lv in 26 140 300 26 140 300 26 140 300; do
    xcrun simctl terminate "$SIMULATOR_ID" $BUNDLE >/dev/null 2>&1 || true
    sleep 2
    echo "launch level $lv at $(date -u +%H:%M:%S.%N)" >> "$OUT/logs/perf-launches.txt"
    xcrun simctl launch "$SIMULATOR_ID" $BUNDLE -preview -screen board -level $lv >/dev/null
    sleep 9
    xcrun simctl io "$SIMULATOR_ID" screenshot "$OUT/screens/390/perf-level-$lv.png" >/dev/null 2>&1
  done
  xcrun simctl terminate "$SIMULATOR_ID" $BUNDLE >/dev/null 2>&1 || true
  sleep 2; kill $LP 2>/dev/null || true
  { echo "# Board build time on the main thread (SlurpBoardScene.rebuild, DEBUG log). iOS SIMULATOR on a shared Mac mini: not phone numbers."
    grep -h "\[PERF\]" "$OUT/logs/perf-stream.txt" || echo "(no lines)"; } > "$OUT/logs/performance-rebuild.txt"
  cat "$OUT/logs/performance-rebuild.txt"
  stamp "perf done"
  ;;

c01)
  # C01 retest (RETEST.md part A), most important first. Live = AdMob test ads, real save.
  logstart
  fresh_install
  record 01-first-start SlurpUITests/RecordTests/test01FirstStart "" 900
  record B-001 SlurpUITests/BugTests/testB001KillDuringWinDrain "" 600
  record B-001-fail SlurpUITests/BugTests/testB001KillOnFailPanel "" 600
  record B-003 SlurpUITests/BugTests/testB003ReviveThenKill "" 600
  record B-004 SlurpUITests/BugTests/testB004MidnightKill "" 900
  stamp "c01 live kill tests done"
  record B-002 SlurpUITests/BugTests/testB002PauseDuringWinDrain "" 1500
  record C01-04 SlurpUITests/BugTests/testC01DoubleCoins "" 400
  record C01-19 SlurpUITests/BugTests/testC01HelperDoubleTap "" 300
  record B-005 SlurpUITests/BugTests/testB005UdoPose "" 300
  record B-010 SlurpUITests/BugTests/testB010MidnightTryAgain "" 300
  record B-008 SlurpUITests/BugTests/testB008FirstRewardedTap "" 300
  stamp "c01 preview tests done"
  fresh_install
  record 02-ads-levels-4-to-8 SlurpUITests/RecordTests/test02LiveAdsRun end-02 1500
  stamp "c01 recordings done"
  finish_recordings "C01 retest: live kill tests (-liveseed 12), preview checks, then a fresh live install for levels 4+ with AdMob test ads"
  ;;

c01screens)
  # C01 RETEST part D: every 06_SCREENS name at 390, 375, 440, and 375 at the largest standard text size,
  # plus the launch screen, level 300 and the shop offline. Same names as 06_SCREENS.
  SET=$(cat <<'EOF2'
01_splash|-preview -screen splash
02_tutorial|-preview -screen tutorial
03_map|-preview -screen map
04_play_ramen|-preview -screen play -level 26
05_play_trattoria|-preview -screen play -level 58
06_play_garden|-preview -screen play -level 102
07_play_beach|-preview -screen play -level 152
08_play_space|-preview -screen play -level 206
09_play_royal|-preview -screen play -level 262
10_win|-preview -screen win
11_fail|-preview -screen fail
12_daily|-preview -screen daily
13_midnight|-preview -screen midnight
14_paintings|-preview -screen bowls
15_rims|-preview -screen rims
16_hats|-preview -screen hats
17_kitchen|-preview -screen kitchen
18_shop|-preview -screen shop
19_pass|-preview -screen pass
20_settings|-preview -screen settings
21_ad|-preview -screen ad
22_rule_card|-preview -screen rule -level 12
23_pause|-preview -screen pause
24_gift|-preview -screen gift
25_midnight_over|-preview -screen midnightover
26_refill|-preview -screen refill
27_howto|-preview -screen howto
28_hard_level|-preview -screen hard -level 140
level-300|-preview -screen play -level 300
shop-offline|-preview -screen shopoffline
EOF2
)
  launchshot() { # udid dir: the launch screen, caught right after the launch
    xcrun simctl terminate "$1" "$BUNDLE" >/dev/null 2>&1 || true
    sleep 2
    xcrun simctl launch "$1" "$BUNDLE" >/dev/null &
    sleep 0.35
    xcrun simctl io "$1" screenshot "$OUT/screens/$2/00_launch_screen.png" >/dev/null 2>&1
    wait
  }
  xcrun simctl launch "$U390" "$BUNDLE" -preview -screen map >/dev/null; sleep 25   # warm-up: the first launch of a new build is slow
  launchshot "$U390" 390
  echo "$SET" | shots "$U390" 390
  stamp "390 done"
  for pair in "375:iPhone-SE-3rd-generation iPhone-SE--2nd-generation- iPhone-8" "440:iPhone-16-Pro-Max iPhone-17-Pro-Max"; do
    dir=${pair%%:*}; types=${pair#*:}
    U=$(mksim "C01-$dir" $types) || continue
    CREATED+=("$U")
    boot "$U"
    xcrun simctl launch "$U" "$BUNDLE" -preview -screen map >/dev/null; sleep 25   # warm-up launch on the new simulator
    launchshot "$U" "$dir"
    echo "$SET" | shots "$U" "$dir"
    stamp "$dir done"
    if [ "$dir" = "375" ]; then
      mkdir -p "$OUT/screens/375-largest-text"
      xcrun simctl ui "$U" content_size extra-extra-extra-large || true
      echo "$SET" | shots "$U" "375-largest-text"
      xcrun simctl ui "$U" content_size large || true
      stamp "375 largest text done"
    fi
    xcrun simctl shutdown "$U" >/dev/null 2>&1 || true
  done
  ;;

c01extra)
  # C01 RETEST: films of a Hard level, Midnight Menu and Daily Bowl, the menus and shop (preview), and the start of
  # levels 26 and 300 (RETEST A10, compare with the prototype).
  logstart
  record 04-hard-level SlurpUITests/RecordTests/test04HardLevel "" 400
  record 06-modes SlurpUITests/RecordTests/test06Modes "" 500
  record 07-all-menus SlurpUITests/RecordTests/test07AllMenus "" 500
  for lv in 26 300; do
    xcrun simctl terminate "$U390" $BUNDLE >/dev/null 2>&1 || true
    sleep 2
    xcrun simctl io "$U390" recordVideo --codec=h264 --force "$RAW/level-$lv-start.mp4" > "$RAW/level-$lv-start.rec.txt" 2>&1 &
    RP=$!
    sleep 2
    now > "$RAW/level-$lv-start.start"
    xcrun simctl launch "$U390" $BUNDLE -preview -screen board -level $lv >/dev/null
    sleep 10
    kill -INT $RP 2>/dev/null; wait $RP 2>/dev/null
    ffmpeg -v error -y -i "$RAW/level-$lv-start.mp4" -vf scale=720:-2 -crf 26 "$OUT/video/level-$lv-start.mp4" || true
  done
  stamp "c01extra recordings done"
  finish_recordings "C01 extra: preview films (hard level, modes, menus) and level starts"
  ;;

liveads2)
  # Live AdMob test ads on a fresh install: tutorial, consent after level 3, levels 4-20 (interstitials, banner).
  logstart
  fresh_install
  record 02-ads-levels-4-to-8 SlurpUITests/RecordTests/test02LiveAdsRun "" 3000
  stamp "liveads2 done"
  finish_recordings "LIVE fresh install: tutorial 1-3, consent after level 3, levels 4-20 with AdMob test ads, then level 2 again"
  ;;

check)
  # Quick look at the last fixes: button text outline (B-013), skin-try bowl (B-035), map, launch at level 300.
  shots "$U390" 390 <<'EOF2'
10_win|-preview -screen win
11_fail|-preview -screen fail
24_gift|-preview -screen gift
19_pass|-preview -screen pass
popup-skintry|-preview -screen skintry
03_map|-preview -screen map
level-300|-preview -screen play -level 300
EOF2
  ;;

profile)
  # Lag on full boards: Time Profiler with the app launched by xctrace straight onto a full board (idle play
  # animations: breathing, blinks, ripples, steam). Simulator CPU: shows WHERE the time goes, not phone numbers.
  for lv in 300 140; do
    xcrun simctl terminate "$U390" "$BUNDLE" >/dev/null 2>&1 || true
    xcrun xctrace record --template "Time Profiler" --device "$U390" --time-limit 20s --output "$RAW/p$lv.trace" \
      --launch -- "$APP" -preview -screen board -level $lv >> "$OUT/logs/profile.txt" 2>&1 || true
    xcrun xctrace export --input "$RAW/p$lv.trace" --xpath '/trace-toc/run[@number="1"]/data/table[@schema="time-profile"]' > "$RAW/p$lv.xml" 2>> "$OUT/logs/profile.txt" || true
    python3 - "$RAW/p$lv.xml" "$lv" >> "$OUT/logs/profile.txt" <<'PY'
import sys, collections
import xml.etree.ElementTree as ET
path, lv = sys.argv[1], sys.argv[2]
try:
    root = ET.parse(path).getroot()
except Exception as e:
    print("parse failed", e); sys.exit()
names = {}
for el in root.iter():
    if el.get("id") and el.get("name"): names[el.get("id")] = el.get("name")
threads = {}
for el in root.iter("thread"):
    if el.get("id") and el.get("fmt"): threads[el.get("id")] = el.get("fmt")
selfc = collections.Counter(); incl = collections.Counter(); per_thread = collections.Counter(); total = 0
for row in root.iter("row"):
    th = row.find("thread")
    tname = (th.get("fmt") if th is not None and th.get("fmt") else threads.get(th.get("ref"), "?") if th is not None else "?")
    bt = row.find("backtrace")
    if bt is None: continue
    fr = [f.get("name") or names.get(f.get("ref"), "?") for f in bt.iter("frame")]
    if not fr: continue
    total += 1
    per_thread[tname.split(" ")[0][:40]] += 1
    selfc[fr[0]] += 1
    for n in set(fr): incl[n] += 1
print(f"== level {lv}: {total} samples (1 ms each)")
print("-- by thread"); [print(f"{c:6d} {t}") for t, c in per_thread.most_common(8)]
print("-- top self"); [print(f"{100*c/max(1,total):5.1f}% {n[:160]}") for n, c in selfc.most_common(30)]
print("-- top inclusive")
for n, c in incl.most_common(80): print(f"{100*c/max(1,total):5.1f}% {n[:160]}")
PY
  done
  cat "$OUT/logs/profile.txt"
  ;;


stress)
  # Lag on full bowls: board frame rate and longest frame on level 300, idle and under fast taps.
  xcodebuild test-without-building "${XU[@]}" -only-testing:SlurpUITests/PerfTests/testPerfStress300 2>&1 | tee "$OUT/logs/uitest-stress.txt" >/dev/null
  { echo "# Level 300, iOS SIMULATOR on a shared Mac mini. sfps = board frames per second, worst = longest frame (ms)."
    grep -h "\[PERF\] stress300" "$OUT/logs/uitest-stress.txt" | sed -E 's/nx=[^;]*;bk=[^;]*;//' ; } > "$OUT/logs/stress.txt"
  cat "$OUT/logs/stress.txt"
  ;;

smoke)
  shot "$U390" 390 03_map -preview -screen map
  xcrun simctl io "$U390" recordVideo --codec=h264 --force "$RAW/smoke.mp4" > /dev/null 2>&1 &
  REC=$!
  sleep 2
  xcrun simctl launch "$U390" "$BUNDLE" -preview -screen board -level 26 -uitest >/dev/null
  sleep 10
  kill -INT $REC; wait $REC
  videos
  stamp "smoke done"
  ;;

screens)
  shots "$U390" 390 <<'EOF'
01_splash|-preview -screen splash
02_tutorial|-preview -screen tutorial
03_map|-preview -screen map
04_play_ramen|-preview -screen play -level 26
05_play_trattoria|-preview -screen play -level 58
06_play_garden|-preview -screen play -level 102
07_play_beach|-preview -screen play -level 152
08_play_space|-preview -screen play -level 206
09_play_royal|-preview -screen play -level 262
10_win|-preview -screen win
11_fail|-preview -screen fail
12_daily|-preview -screen daily
13_midnight|-preview -screen midnight
14_paintings|-preview -screen bowls
15_rims|-preview -screen rims
16_hats|-preview -screen hats
17_kitchen|-preview -screen kitchen
18_shop|-preview -screen shop
19_pass|-preview -screen pass
20_settings|-preview -screen settings
21_ad|-preview -screen ad
22_rule_card|-preview -screen rule -level 12
23_pause|-preview -screen pause
24_gift|-preview -screen gift
25_midnight_over|-preview -screen midnightover
26_refill|-preview -screen refill
27_howto|-preview -screen howto
28_hard_level|-preview -screen hard -level 140
B-012|-preview -screen shopoffline
B-013|-preview -screen fail
B-013-gift|-preview -screen gift
EOF
  stamp "06_SCREENS set done"
  shots "$U390" 390 <<'EOF'
level-001|-preview -screen play -level 1
level-051|-preview -screen play -level 51
level-101|-preview -screen play -level 101
level-151|-preview -screen play -level 151
level-201|-preview -screen play -level 201
level-251|-preview -screen play -level 251
level-010|-preview -screen play -level 10
level-060|-preview -screen play -level 60
level-140|-preview -screen play -level 140
level-240|-preview -screen play -level 240
level-290|-preview -screen play -level 290
level-300|-preview -screen play -level 300
level-012-rulecard|-preview -screen rule -level 12
level-012|-preview -screen play -level 12
level-023-rulecard|-preview -screen rule -level 23
level-023|-preview -screen play -level 23
level-052-rulecard|-preview -screen rule -level 52
level-052|-preview -screen play -level 52
level-102-rulecard|-preview -screen rule -level 102
level-102|-preview -screen play -level 102
level-152-rulecard|-preview -screen rule -level 152
level-152|-preview -screen play -level 152
level-202-rulecard|-preview -screen rule -level 202
level-202|-preview -screen play -level 202
level-252-rulecard|-preview -screen rule -level 252
level-252|-preview -screen play -level 252
level-012-natural-start|-preview -level 12
daily-bowl-board|-preview -screen dailyplay
midnight-menu-board|-preview -screen midnightplay
udos-kitchen|-preview -screen kitchen
popup-shopoffline|-preview -screen shopoffline
popup-refill-peek|-preview -screen refill
popup-gift|-preview -screen gift
popup-ad-placeholder|-preview -screen ad
popup-skintry|-preview -screen skintry
popup-pause|-preview -screen pause
popup-midnight-over|-preview -screen midnightover
empty-map-new-player|-preview -screen map -noseed
empty-paintings-new-player|-preview -screen bowls -noseed
empty-kitchen-new-player|-preview -screen kitchen -noseed
empty-shop-new-player|-preview -screen shop -noseed
locked-midnight-new-player|-preview -screen midnight -noseed
EOF
  shot "$U390" 390 live-splash-first-start
  stamp "390 extra screens done"
  uitest captures SlurpUITests/CaptureTests
  export_shots
  stamp "action screenshots done"
  for pair in "375:iPhone-SE-3rd-generation iPhone-SE--2nd-generation- iPhone-8" "440:iPhone-16-Pro-Max iPhone-17-Pro-Max"; do
    dir=${pair%%:*}; types=${pair#*:}
    U=$(mksim "R01-$dir" $types) || continue
    CREATED+=("$U")
    boot "$U"
    shots "$U" "$dir" <<'EOF'
01_splash|-preview -screen splash
03_map|-preview -screen map
level-001|-preview -screen play -level 1
level-140|-preview -screen play -level 140
level-300|-preview -screen play -level 300
10_win|-preview -screen win
11_fail|-preview -screen fail
18_shop|-preview -screen shop
19_pass|-preview -screen pass
20_settings|-preview -screen settings
EOF
    xcrun simctl shutdown "$U" >/dev/null 2>&1 || true
    stamp "$dir screens done"
  done
  ;;

live)
  logstart
  fresh_install
  # Live save (no -preview), AdMob test ads.
  record 01-first-start SlurpUITests/RecordTests/test01FirstStart
  record 02-ads-levels-4-to-8 SlurpUITests/RecordTests/test02LiveAdsRun end-02
  record 08-stress SlurpUITests/RecordTests/test08Stress
  record B-001 SlurpUITests/BugTests/testB001KillDuringWinDrain
  record B-001-fail SlurpUITests/BugTests/testB001KillOnFailPanel
  record B-003 SlurpUITests/BugTests/testB003ReviveThenKill
  record B-004 SlurpUITests/BugTests/testB004MidnightKill
  stamp "live recordings done"
  finish_recordings "LIVE session: AdMob test ads, real save, fresh install. Tutorial levels 1-3 (the tutorial makes no AdDirector call), levels 4-20 in a row, then level 2 again; later lines: 08-stress and bug clips B-001/B-003/B-004"
  ;;

live-ads)
  logstart
  fresh_install
  # Rerun of the two live recordings only (the consent form handler tapped a hidden leftover form in the last run).
  record 01-first-start SlurpUITests/RecordTests/test01FirstStart
  record 02-ads-levels-4-to-8 SlurpUITests/RecordTests/test02LiveAdsRun end-02
  stamp "live-ads recordings done"
  finish_recordings "LIVE session: AdMob test ads, real save, fresh install. Tutorial levels 1-3, then levels 4-20 in a row, then level 2 again"
  ;;

preview)
  logstart
  # -preview (mock ads, throw-away save).
  record B-002 SlurpUITests/BugTests/testB002PauseDuringWinDrain
  record B-005 SlurpUITests/BugTests/testB005UdoPose
  record B-007 SlurpUITests/BugTests/testB007ScreenShakeOff
  record B-010 SlurpUITests/BugTests/testB010MidnightTryAgain
  record 03-new-rules SlurpUITests/RecordTests/test03NewRules
  record 04-hard-level SlurpUITests/RecordTests/test04HardLevel
  record 05-fail-and-revive SlurpUITests/RecordTests/test05FailAndRevive
  record 06-modes SlurpUITests/RecordTests/test06Modes
  record 07-all-menus SlurpUITests/RecordTests/test07AllMenus
  stamp "preview recordings done"
  fresh_install
  record B-008 SlurpUITests/BugTests/testB008FirstRewardedTap
  finish_recordings "PREVIEW recordings (mock ads) and B-008 (live, new install)"
  ;;

sizes)
  for pair in "375:iPhone-SE-3rd-generation iPhone-SE--2nd-generation- iPhone-8" "440:iPhone-16-Pro-Max iPhone-17-Pro-Max"; do
    dir=${pair%%:*}; types=${pair#*:}
    U=$(mksim "R01-$dir" $types) || continue
    CREATED+=("$U")
    boot "$U"
    xcrun simctl launch "$U" "$BUNDLE" -preview -screen map >/dev/null; sleep 25   # warm-up launch on the new simulator
    shots "$U" "$dir" <<'EOF'
01_splash|-preview -screen splash
03_map|-preview -screen map
level-001|-preview -screen play -level 1
level-140|-preview -screen play -level 140
level-300|-preview -screen play -level 300
10_win|-preview -screen win
11_fail|-preview -screen fail
18_shop|-preview -screen shop
19_pass|-preview -screen pass
20_settings|-preview -screen settings
EOF
    xcrun simctl shutdown "$U" >/dev/null 2>&1 || true
    stamp "$dir screens done"
  done
  ;;

extra)
  # Burst of simctl screenshots while CaptureTests taps a noodle and bumps one (for "noodle halfway out" and "bonk").
  mkdir -p "$OUT/logs/burst"
  : > "$OUT/logs/uitest-captures-burst.txt"
  xcodebuild test-without-building "${XU[@]}" -only-testing:SlurpUITests/CaptureTests/testHalfwayAndBonk \
    -resultBundlePath "$OUT/xcres-tmp/burst.xcresult" 2>&1 | tee "$OUT/logs/uitest-captures-burst.txt" >/dev/null &
  BP=$!
  until grep -qF "launch preview -screen board -level 26" "$OUT/logs/uitest-captures-burst.txt" || ! kill -0 $BP 2>/dev/null; do sleep 0.2; done
  n=0
  while kill -0 $BP 2>/dev/null && ! grep -qF "tap button 'Hint'" "$OUT/logs/uitest-captures-burst.txt" && [ $n -lt 400 ]; do
    n=$((n+1))
    xcrun simctl io "$U390" screenshot "$OUT/logs/burst/burst-$(printf %03d $n)-$(now).png" >/dev/null 2>&1
  done
  wait $BP || true
  stamp "burst done ($n frames)"
  xcodebuild test-without-building "${XU[@]}" -only-testing:SlurpTests 2>&1 | tee "$OUT/logs/tests.txt" >/dev/null
  stamp "unit tests done"
  xcrun simctl spawn "$U390" log stream --level debug --style compact --predicate 'subsystem == "lv.slurp.app"' > "$OUT/logs/ads-preview-stream.txt" 2>&1 &
  LOGPID=$!
  uitest adslog-preview SlurpUITests/AdsLogPreviewTests
  kill $LOGPID 2>/dev/null || true
  { echo "# AdDirector decisions, PREVIEW session: mock ads (1 s stand-in), fresh save (-level 1 -noseed), levels 1-20 then level 2 again."
    grep -h "\[ADS\]" "$OUT/logs/ads-preview-stream.txt" || echo "(no lines)"; } > "$OUT/logs/ads-log-preview.txt"
  gzip -9 "$OUT/logs/ads-preview-stream.txt"
  stamp "ads log preview done"
  uitest perf SlurpUITests/PerfTests
  {
    echo "# Performance. Device: iOS SIMULATOR on the owner's shared Mac mini (other jobs may run at the same time)."
    echo "# Simulator numbers are not phone numbers, and this Mac is shared: do not trust them as device performance."
    echo "# fps = CADisplayLink callbacks on the main run loop in the last second (DebugFrameMeter), mem = phys_footprint MB."
    echo "# Launch = XCTApplicationLaunchMetric(waitUntilResponsive: true), 3 runs, app opened straight on the level (-preview -screen board -level N)."
    grep -hE "\[PERF\]|measured \[|Test Case .*PerfTests" "$OUT/logs/uitest-perf.txt" || echo "(no lines)"
  } > "$OUT/logs/performance.txt"
  stamp "performance done"
  ;;
esac

crashes
rm -rf "$RAW"/att-* 2>/dev/null
# Keep raw recordings out of the upload (the 720 p copies are in video/), but keep their timing files.
rm -f "$RAW"/*.mp4
stamp "part=$PART end"
exit 0

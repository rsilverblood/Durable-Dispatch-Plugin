#!/usr/bin/env bash
# Benchmark for ddctl: whole commands, the cost of their parts, and how they scale with the number of jobs and files.
# Usage: bash bench.sh [REPEATS] (default 15), or bash bench.sh --ab OTHER_DDCTL [REPEATS] [--gate [PERCENT]] to compare two versions.
# --gate is the speed check for a release: exit 1 when a row is slower than in the other version by more than PERCENT
# (default 25) and by more than the two margins together. The suite cannot find a slow build, because its result is correct.
# Every file is generated in a new temporary folder, which is removed
# at the end. Run it on an idle machine: another busy process makes every number larger.
# Each line gives the median, the 10th and 90th percentile, and the mean with its 95% margin of error
# (1.96 x standard deviation / square root of the number of repeats), in milliseconds (ms) or microseconds (us).
# That margin covers the spread inside one run only. Two runs some minutes apart can differ by 10% or more on the
# same code (the machine drifts). To compare two versions, use --ab: it runs them in turn, call by call, so that
# drift falls on both the same way, and it says "real" only for a difference larger than both margins together.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; DD="$HERE/ddctl"; [ -f "$DD" ] || DD="$HERE/../plugin/skills/durable-dispatch/scripts/ddctl"
AB=""; if [ "${1:-}" = --ab ]; then AB="${2:-}"; [ -f "$AB" ] || { echo "usage: bench.sh --ab OTHER_DDCTL [REPEATS]" >&2; exit 2; }; shift 2; fi
GATE=""; R=15; case "${1:-}" in ''|--gate) ;; *) R="$1"; shift;; esac
if [ "${1:-}" = --gate ]; then GATE="${2:-25}"; [ -n "$AB" ] || { echo "bench.sh: --gate needs --ab OTHER_DDCTL" >&2; exit 2; }; fi
case "$R" in ''|*[!0-9]*) echo "usage: bench.sh [REPEATS] | bench.sh --ab OTHER_DDCTL [REPEATS] [--gate [PERCENT]]" >&2; exit 2;; esac
case "$GATE" in *[!0-9]*) echo "bench.sh: --gate takes a whole number of percent" >&2; exit 2;; esac
BASE="$(mktemp -d "${TMPDIR:-/tmp}/ddbench.XXXXXX")" || exit 2; trap 'rm -rf -- "$BASE"' EXIT
export LC_ALL=C DD_NOW=1795000000
us(){ if [ -n "${EPOCHREALTIME:-}" ]; then echo "${EPOCHREALTIME/./}"; else echo $(( $(date +%s%N) / 1000 )); fi; }
stats(){ # stats LABEL UNIT DIVISOR < microseconds, one per line
  sort -n | awk -v l="$1" -v u="$2" -v dv="$3" '{v[NR]=$1/dv; s+=v[NR]; q+=v[NR]*v[NR]} END{n=NR; if(!n){print l": no data"; exit}
    m=s/n; sd=(n>1)?sqrt((q-n*m*m)/(n-1)):0; if (sd!=sd) sd=0; ci=1.96*sd/sqrt(n)
    md=(n%2)?v[(n+1)/2]:(v[n/2]+v[n/2+1])/2; p10=v[int(0.1*(n-1))+1]; p90=v[int(0.9*(n-1))+1]
    printf "| %-46s | %8.2f | %8.2f | %8.2f | %8.2f ± %-6.2f | %s |\n", l, md, p10, p90, m, ci, u}'
}
head_row(){ printf '\n### %s\n\n| What | Median | P10 | P90 | Mean ± 95%% | Unit |\n|---|---|---|---|---|---|\n' "$1"; }
# timeit LABEL SETUP CMD: run SETUP (not timed), then CMD (timed), R times. Both are shell text, run with eval.
timeit(){ local i a b; for i in $(seq "$R"); do IT=$i; eval "$2" >/dev/null 2>&1; a=$(us); eval "$3" >/dev/null 2>&1; b=$(us); echo $((b-a)); done | stats "$1" ms 1000; }

ROOT="$BASE/home/Durable-Dispatch"; PROJ="$BASE/home/code/app"; mkdir -p "$BASE/home" "$PROJ/src"
c(){ DD_ROOT="$ROOT" bash "$DD" "$@"; }
printf 'def parse(x):\n    return x\n' > "$PROJ/src/parser.py"; echo "# App" > "$PROJ/README.md"
git -C "$PROJ" init -q; git -C "$PROJ" add -A; git -C "$PROJ" -c user.email=t@t -c user.name=t commit -qm init
c init-root "$ROOT" >/dev/null; c init app "$PROJ" >/dev/null
h(){ sha256sum -- "$1" | cut -c1-64; }
# newjob NAME NFILES [seal]: a job with NFILES new files, sealed when the third argument is given
newjob(){ local j="$1" n="$2" d k; c ticket app "$j" --issuer cloud-b >/dev/null; d="$ROOT/projects/app/jobs/$j"; c claim app "$j" cloud-b 30 >/dev/null
  mkdir -p "$d/files/$j"; : > "$d/CHANGES.txt"; for k in $(seq "$n"); do echo "line $k of $j" > "$d/files/$j/f$k.txt"; echo "NEW - $(h "$d/files/$j/f$k.txt") $j/f$k.txt" >> "$d/CHANGES.txt"; done
  [ -z "${3:-}" ] || c seal app "$j" 0 --holder cloud-b >/dev/null; }
jn(){ printf '20261124-%04d-%s' "$1" "$2"; }

if [ -n "$AB" ]; then   # --ab: the other ddctl and this one, in turn, on worlds that are built the same way
  W2="$BASE/other"; ROOT2="$W2/home/Durable-Dispatch"; mkdir -p "$W2/home/code/app"; cp -R "$PROJ/." "$W2/home/code/app/"
  DD_ROOT="$ROOT2" bash "$AB" init-root "$ROOT2" >/dev/null; DD_ROOT="$ROOT2" bash "$AB" init app "$W2/home/code/app" >/dev/null
  for k in $(seq 10); do c ticket app "$(jn $((1000+k)) q)" --issuer cloud-b >/dev/null; DD_ROOT="$ROOT2" bash "$AB" ticket app "$(jn $((1000+k)) q)" --issuer cloud-b >/dev/null; done
  c task app start desktop-b 600 "the A/B task" >/dev/null; DD_ROOT="$ROOT2" bash "$AB" task app start desktop-b 600 "the A/B task" >/dev/null
  for k in next ruled-out; do c task app $k "step: one" --holder desktop-b >/dev/null 2>&1; DD_ROOT="$ROOT2" bash "$AB" task app $k "step: one" --holder desktop-b >/dev/null 2>&1; done
  ab(){ local label="$1" cmd="$2" i v a b; for i in $(seq "$R"); do IT=$i; for v in other this; do
      if [ $v = other ]; then a=$(us); eval "DD_ROOT='$ROOT2' bash '$AB' $cmd" >/dev/null 2>&1; b=$(us); else a=$(us); eval "c $cmd" >/dev/null 2>&1; b=$(us); fi
      echo "$v $((b-a))"; done; done | awk -v l="$label" '{s[$1]+=$2; q[$1]+=$2*$2; n[$1]++} END{for (v in s){m[v]=s[v]/n[v]; sd=(n[v]>1)?sqrt((q[v]-n[v]*m[v]*m[v])/(n[v]-1)):0; ci[v]=1.96*sd/sqrt(n[v])}
        d=m["this"]-m["other"]; r=(d>ci["other"]+ci["this"]||-d>ci["other"]+ci["this"])?"real":"within the margins"
        printf "| %-30s | %8.2f ± %-6.2f | %8.2f ± %-6.2f | %+6.1f%% | %s |\n", l, m["other"]/1000, ci["other"]/1000, m["this"]/1000, ci["this"]/1000, 100*d/m["other"], r
        printf "%.1f\t%s\t%s\n", 100*d/m["other"], r, l >> g}' g="$BASE/gate"; }
  echo "# ddctl A/B: $(bash "$AB" version) (other) against $(bash "$DD" version) (this), $R repeats, in turn"; echo
  echo "| What | Other (ms, mean ± 95%) | This (ms, mean ± 95%) | Change | Verdict |"; echo "|---|---|---|---|---|"
  ab "version" "version"; ab "index app (10 jobs)" "index app"; ab "state app (10 jobs)" "state app"; ab "task show" "task app show"
  ab "ticket" 'ticket app $(jn $((3000+IT)) a$v) --issuer cloud-b'; ab "prefs --check" "prefs --check"
  ab "workers normal" "workers normal"; ab "log" 'log app "a line"'; ab "timer (the task)" "timer app --holder desktop-b"
  ab "task next" 'task app next "step $IT" --holder desktop-b'
  # A job that a holder in a cloud workspace has: ddctl runs its time signals for it.
  LJ="$(jn 1001 q)"; c claim app "$LJ" linked-b 600 >/dev/null; DD_ROOT="$ROOT2" bash "$AB" claim app "$LJ" linked-b 600 >/dev/null
  ab "progress (linked holder)" 'progress app '"$LJ"' "p $IT" --holder linked-b'; ab "timer (job, linked holder)" 'timer app '"$LJ"' --holder linked-b'
  ab "claim again (same holder)" 'claim app '"$LJ"' linked-b 600'; ab "prefs" "prefs"; ab "usage" "usage"; ab "archive (nothing to do)" "archive app"
  ab "accept (not sealed)" 'accept app '"$LJ"; ab "help" "help"
  # A long task file and many files in the records: a reader that is not linear shows here (the first build of 1.13.0 did).
  if bash "$AB" help 2>/dev/null | grep -q '^  *step '; then ab "step with a job (linked holder)" 'step app '"$LJ"' "p $IT" --holder linked-b'; fi
  for k in $(seq 160); do c task app next "long step $k with some text so that the line has a real size" --holder desktop-b >/dev/null 2>&1; DD_ROOT="$ROOT2" bash "$AB" task app next "long step $k with some text so that the line has a real size" --holder desktop-b >/dev/null 2>&1; done
  echo "| (TASK file now: $(wc -l < "$ROOT2/projects/app/TASK") lines other, $(wc -l < "$ROOT/projects/app/TASK") lines this) | | | | |"
  ab "task show (long TASK file)" "task app show"; ab "task next (long TASK file)" 'task app next "step $IT" --holder desktop-b'; ab "timer (the task, long TASK file)" "timer app --holder desktop-b"
  for w in "$ROOT" "$ROOT2"; do mkdir -p "$w/projects/app/jobs/$LJ/scratch/big"; for k in $(seq 400); do echo "file $k" > "$w/projects/app/jobs/$LJ/scratch/big/f$k"; done; done
  NJ="$(ls "$ROOT/projects/app/jobs" | wc -l | tr -d ' ')"
  ab "index app ($NJ jobs, 400 more files)" "index app"; ab "index, all projects ($NJ jobs)" "index"; ab "state app ($NJ jobs)" "state app"
  for w in "$ROOT" "$ROOT2"; do for k in $(seq 1000 1099); do mkdir -p "$w/projects/app/snapshots/1790000000-$k"; echo x > "$w/projects/app/snapshots/1790000000-$k/SNAPSHOT.txt"; done; done
  ab "purge, dry run (100 newer snapshots)" "purge app --auto --dry-run"; rm -rf -- "${ROOT:?}/projects/app/snapshots/"1790000000-* "${ROOT2:?}/projects/app/snapshots/"1790000000-*
  # Real use: the rows above set DD_NOW, so no clock read starts a program. These rows read the real clock, as a session
  # does (before ddctl 1.17.1, each read started the program date). Project rc has its own task and job in real time.
  for w in "$BASE/home" "$W2/home"; do mkdir -p "$w/code/rc"; echo "real clock" > "$w/code/rc/a.txt"; done
  RJ="$(jn 1201 r)"
  ( unset DD_NOW
    c init rc "$BASE/home/code/rc" >/dev/null; DD_ROOT="$ROOT2" bash "$AB" init rc "$W2/home/code/rc" >/dev/null
    c task rc start linked-r 600 "the real clock task" >/dev/null 2>&1; DD_ROOT="$ROOT2" bash "$AB" task rc start linked-r 600 "the real clock task" >/dev/null 2>&1
    c ticket rc "$RJ" --issuer linked-r >/dev/null; DD_ROOT="$ROOT2" bash "$AB" ticket rc "$RJ" --issuer linked-r >/dev/null
    c claim rc "$RJ" linked-r 600 >/dev/null; DD_ROOT="$ROOT2" bash "$AB" claim rc "$RJ" linked-r 600 >/dev/null
    ab "real clock: task next" 'task rc next "step $IT: run the check" --holder linked-r'; ab "real clock: log" 'log rc "a line"'
    ab "real clock: timer (the task)" "timer rc --holder linked-r"; ab "real clock: progress" 'progress rc '"$RJ"' "p $IT" --holder linked-r'
    ab "real clock: claim again" 'claim rc '"$RJ"' linked-r 600'
    if bash "$AB" help 2>/dev/null | grep -q '^  *step '; then ab "real clock: step (the task)" 'step rc "s $IT" "run the check $IT" --holder linked-r'; fi )
  gate_end(){ [ -n "$GATE" ] || exit 0; local bad
    bad="$(awk -F'\t' -v g="$GATE" '$2=="real" && $1+0>g+0 {printf "  %s: %+.1f%%\n", $3, $1}' "$BASE/gate")"
    echo; if [ -n "$bad" ]; then echo "GATE: FAIL. Slower than the other version by more than $GATE% and by more than the two margins:"; echo "$bad"; exit 1; fi
    echo "GATE: pass. No row is slower than the other version by more than $GATE% and by more than the two margins."; exit 0; }
  command -v strace >/dev/null 2>&1 || { echo; echo "(no process counts: strace is not installed)"; gate_end; }
  echo; echo "## Processes for one call (strace: programs started, and forks with subshells)"; echo
  echo "| What | Other programs | This programs | Other forks | This forks |"; echo "|---|---|---|---|---|"
  pc(){ local label="$1" cmd="$2" v o e f; o=""; IT=901; for v in other this; do
      if [ $v = other ]; then eval "DD_ROOT='$ROOT2' strace -f -qq -e trace=execve,clone,clone3,fork,vfork -o '$BASE/st.$v' bash '$AB' $cmd" >/dev/null 2>&1; else eval "DD_ROOT='$ROOT' strace -f -qq -e trace=execve,clone,clone3,fork,vfork -o '$BASE/st.$v' bash '$DD' $cmd" >/dev/null 2>&1; fi; done
    printf '| %s | %s | %s | %s | %s |\n' "$label" "$(( $(grep -c 'execve(' "$BASE/st.other") - 1 ))" "$(( $(grep -c 'execve(' "$BASE/st.this") - 1 ))" "$(grep -c -E 'clone3?\(|v?fork\(' "$BASE/st.other")" "$(grep -c -E 'clone3?\(|v?fork\(' "$BASE/st.this")"; }
  pc "version" "version"; pc "index app (10 jobs)" "index app"; pc "state app (10 jobs)" "state app"; pc "task show" "task app show"
  pc "ticket" 'ticket app $(jn 3901 s$v) --issuer cloud-b'; pc "prefs --check" "prefs --check"; pc "workers normal" "workers normal"; pc "log" 'log app "a line"'
  pc "timer (the task)" "timer app --holder desktop-b"; pc "task next" 'task app next "step" --holder desktop-b'
  pc "progress (linked holder)" 'progress app '"$LJ"' "p" --holder linked-b'; pc "timer (job, linked holder)" 'timer app '"$LJ"' --holder linked-b'; pc "claim again (same holder)" 'claim app '"$LJ"' linked-b 600'; pc "index app ($NJ jobs, 400 more files)" "index app"; pc "task show (long TASK file)" "task app show"
  ( unset DD_NOW; pc "real clock: task next" 'task rc next "step: run the check" --holder linked-r'; pc "real clock: log" 'log rc "a line"'
    pc "real clock: progress" 'progress rc '"$RJ"' "p" --holder linked-r'; pc "real clock: claim again" 'claim rc '"$RJ"' linked-r 600' )
  gate_end
fi

echo "# ddctl benchmark"; echo; echo "ddctl: $(bash "$DD" version), $(wc -l < "$DD") lines. bash $BASH_VERSION. $(nproc 2>/dev/null || echo '?') cores. $R repeats for each line."

head_row "Start-up cost: one process"
timeit "an empty bash process" ":" "bash -c :"
timeit "ddctl version (bash reads the whole script)" ":" "bash '$DD' version"
timeit "ddctl help" ":" "bash '$DD' help"

head_row "Commands on a project with no jobs"
timeit "index app" ":" "c index app"
timeit "index (all projects)" ":" "c index"
timeit "prefs --check" ":" "c prefs --check"
timeit "init-root on an existing root (no change)" ":" "c init-root '$ROOT'"
timeit "nonce" ":" "c nonce"
c task app start cloud-b 600 "bench task" >/dev/null
timeit "task next" ":" "c task app next \"run the step \$IT of the benchmark now\" --holder cloud-b"
timeit "task show" ":" "c task app show"
timeit "log" ":" "c log app \"step \$IT\""
timeit "timer (the task)" ":" "c timer app --holder cloud-b"
timeit "one bookkeeping step: task next + log + timer" ":" "c task app next \"run step \$IT of the benchmark now\" --holder cloud-b; c log app \"step \$IT\"; c timer app --holder cloud-b"

head_row "One job, by size"
timeit "ticket" ":" "c ticket app \$(jn \$((1000+IT)) t) --issuer cloud-b"
timeit "claim" "c ticket app \$(jn \$((1100+IT)) c) --issuer cloud-b" "c claim app \$(jn \$((1100+IT)) c) cloud-b 30"
for n in 1 10 50; do
  timeit "seal, $n new files" "newjob \$(jn \$((2000+$n*100+IT)) s$n) $n" "c seal app \$(jn \$((2000+$n*100+IT)) s$n) 0 --holder cloud-b"
  timeit "accept, $n new files" ":" "c accept app \$(jn \$((2000+$n*100+IT)) s$n)"
  timeit "apply, $n new files" ":" "c apply app \$(jn \$((2000+$n*100+IT)) s$n) '$PROJ' --holder desktop-b"
  timeit "rollback, $n new files" ":" "c rollback app \$(jn \$((2000+$n*100+IT)) s$n) '$PROJ' --holder desktop-b"
  timeit "finish 1 NEEDS_REVISION, $n new files" ":" "c finish app \$(jn \$((2000+$n*100+IT)) s$n) 1 NEEDS_REVISION --holder desktop-b"
done

head_row "Scaling: commands that read every job (each size in its own project, sealed jobs of 1 file)"
for n in 10 50 200; do
  pid="s$n"; mkdir -p "$BASE/home/code/$pid"; echo "# $pid" > "$BASE/home/code/$pid/README.md"; c init "$pid" "$BASE/home/code/$pid" >/dev/null
  for k in $(seq "$n"); do j="$(jn $((5000+k)) q)"; c ticket "$pid" "$j" --issuer cloud-b >/dev/null; c claim "$pid" "$j" cloud-b 30 >/dev/null
    d="$ROOT/projects/$pid/jobs/$j"; mkdir -p "$d/files"; echo "f $k" > "$d/files/f.txt"; echo "NEW - $(h "$d/files/f.txt") f.txt" > "$d/CHANGES.txt"; c seal "$pid" "$j" 0 --holder cloud-b >/dev/null; done
  [ "$(ls "$ROOT/projects/$pid/jobs" | wc -l | tr -d ' ')" = "$n" ] || { echo "the project $pid has the wrong number of jobs" >&2; exit 1; }
  timeit "index $pid ($n jobs)" ":" "c index $pid"
  timeit "state $pid ($n jobs)" ":" "c state $pid"
  timeit "archive $pid ($n jobs, none due)" ":" "c archive $pid"
done
timeit "usage (all projects)" ":" "c usage"

head_row "A team of chats (1.24.0): 1 master, 4 chats, open jobs"
for n in 10 50 200; do
  pid="t$n"; mkdir -p "$BASE/home/code/$pid"; echo "# $pid" > "$BASE/home/code/$pid/README.md"; c init "$pid" "$BASE/home/code/$pid" >/dev/null; c task "$pid" start linked-m 600 "a team" >/dev/null
  for k in $(seq "$n"); do c ticket "$pid" "$(jn $((7000+k)) o)" --issuer linked-m >/dev/null; done
  c team "$pid" need none "a benchmark" --holder linked-m >/dev/null; c team "$pid" start --asked "a benchmark" --judge go "a benchmark" --verify auto --chats 4 --holder linked-m >/dev/null 2>&1 || { sed -i 's/^team_verify_plan:.*/team_verify_plan: false/' "$ROOT/PREFERENCES.md"; c team "$pid" start --asked "a benchmark" --chats 4 --holder linked-m >/dev/null; }; for k in 1 2 3 4; do c team "$pid" join --holder "linked-w$k" >/dev/null; done
  timeit "team wait of a chat, until it has the job list ($n jobs)" ":" "c team $pid wait --holder linked-w3"
  timeit "claim in a team ($n jobs)" ":" "c claim $pid \$(jn \$((7000+(IT-1)%$n+1)) o) linked-w1 600"
done
timeit "team show (200 jobs)" ":" "c team t200 show"
timeit "team say" ":" "c team t10 say linked-w1 \"message \$IT\" --holder linked-m"
timeit "team inbox ($R messages)" ":" "c team t10 inbox --holder linked-w1"
timeit "team ack" ":" "c team t10 ack linked-m 1 --holder linked-w1"
c ticket t10 "$(jn 7900 o)" --issuer linked-m >/dev/null; c claim t10 "$(jn 7900 o)" linked-w2 600 >/dev/null
timeit "step of a chat in a team" ":" "c step t10 $(jn 7900 o) \"part \$IT\" --holder linked-w2"
timeit "step of the master in a team" ":" "c step t10 \"run the next part \$IT now\" --holder linked-m"

head_row "Permissions between projects (1.24.0)"
c init web "$BASE/home/code/s10" >/dev/null; c link app allow web read --file src --holder linked-m >/dev/null; c link app allow web read --file src --file README.md --holder linked-m >/dev/null
timeit "link say" ":" "c link web say app \"message \$IT\" --holder linked-w1"
timeit "link inbox ($R messages)" ":" "c link app inbox --holder linked-m"
timeit "link get, 1 file" ":" "c link web get app '$PROJ' src/parser.py --holder linked-w1"
timeit "link show" ":" "c link app show"

head_row "Parts of ddctl, timed inside one process (per call)"
src="$BASE/ddctl-functions.sh"; sed -e '/^CMD="\${1:-help}"/d' -e '/^case "\$CMD" in .*exit;; esac$/d' -e '/^case "\$CMD" in help|/,/^  exit;; esac$/d' -e '/^case "\$CMD" in$/,$d' "$DD" > "$src"
J1="$(jn 5001 q)"; JP=s200; echo x > "$BASE/small.txt"
cat > "$BASE/funcs.sh" <<EOF
set -u; . "$src"; DD_ROOT="$ROOT"; find_root
loop(){ local n=\$1 i a b; shift; a=\${EPOCHREALTIME/./}; for ((i=0;i<n;i++)); do "\$@" >/dev/null 2>&1; done; b=\${EPOCHREALTIME/./}; echo \$(( (b-a)/n )); }
fn="\$1"; shift; for r in \$(seq $R); do loop "\$@"; done
EOF
fb(){ local label="$1"; shift; bash "$BASE/funcs.sh" x "$@" | stats "$label" us 1; }
fb "relpath_ok (a 3-part path)" 200 relpath_ok "src/a/b.py"
fb "is_test_path" 200 is_test_path "src/tests/test_parser.py"
fb "proj_ok" 100 proj_ok "$PROJ" "src/parser.py"
fb "h256 (a small file)" 100 h256 "$BASE/small.txt"
fb "pref (one setting)" 100 pref plan unknown
fb "lease_read" 100 lease_read "$ROOT/projects/$JP/jobs/$J1/LEASE"
fb "nonce_of" 100 nonce_of "$ROOT/projects/$JP/jobs/$J1"
fb "payload (one job)" 50 payload "$ROOT/projects/$JP/jobs/$J1"
fb "job_state (one sealed job)" 50 job_state $JP "$J1"
fb "check_changes (one file)" 50 check_changes "$ROOT/projects/$JP/jobs/$J1"
fb "cmd_nonce (random source)" 50 cmd_nonce
fb "prefs_check (PREFERENCES.md)" 20 prefs_check "$ROOT/PREFERENCES.md"
fb "prefs_render (PREFERENCES.md)" 20 prefs_render "$ROOT/PREFERENCES.md"
fb "index_one (200 jobs)" 2 index_one "$ROOT/projects/s200/"
fb "team_read (a live team)" 100 team_read t10
fb "team_of (a worker of a chat)" 100 eval 'team_read t10; team_of t10 linked-w4.a'
fb "team_unread ($R messages)" 20 eval 'team_read t10; team_unread t10 linked-w4'
fb "team_jobs of a chat (200 open jobs)" 2 eval 'HOLDER=linked-w3; team_read t200; team_jobs t200 chat'
fb "link_read" 100 link_read app web
fb "link_unread ($R messages)" 20 link_unread app
fb "secret_text (one message)" 50 secret_text "a normal message about the parser and its tests"

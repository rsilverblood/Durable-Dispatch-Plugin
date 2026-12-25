#!/usr/bin/env bash
# Simulation and test suite for ddctl. Every file here is generated: no user data.
# Usage: ./simulate.sh [phase1|...|phase8|phase9|phase10|phase11|phase12|phase13|phase14|phase15|phase16|phase17|random N|random-bridge N|all] (default all)
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; DDCTL="$HERE/ddctl"; [ -f "$DDCTL" ] || DDCTL="$HERE/../plugin/skills/durable-dispatch/scripts/ddctl"
# Sandbox: every file that the suite makes or attacks is inside SIM (or SIM-fixtures, SIM-bridge, SIM.save.*
# beside it). Each attack names a stand-in in the sandbox, never a real file, so a broken ddctl that a check
# fails to stop damages only the sandbox. The suite deletes SIM only when SIM holds the marker .ddsim-sandbox,
# which the suite writes itself. With no SIM given, the suite makes a new temp folder and removes it at the end.
if [ -z "${SIM:-}" ]; then SIMBASE="$(mktemp -d "${TMPDIR:-/tmp}/ddsim.XXXXXX")" || exit 2; SIM="$SIMBASE/w"
  [ "${KEEP:-0}" = 1 ] || trap 'rm -rf -- "$SIMBASE"' EXIT; fi
case "$SIM" in /*) ;; *) echo "simulate.sh: SIM must be an absolute path" >&2; exit 2;; esac
FIX="${SIM}-fixtures"
PASS=0; FAIL=0
# STOP_AFTER="check name" and STOP_COUNT=N are for mutate.sh: the run ends when the named check failed one time or
# passed N times (N = how often it passes on the real ddctl). The verdict on that check is the same as in a full run.
STOP_SEEN=0
stop_now(){ echo "RESULT: $PASS passed, $FAIL failed (stopped after the named check)"; exit $(( FAIL > 0 )); }
# Sections, for mutate.sh. A line "  sec" in a phase marks the start of a section that begins with a new world
# (reset_world), so that nothing before it matters. START_AT=N with "simulate.sh phaseP" leaves out the sections of
# phaseP before section N (a line with #@keep stays); each check that runs measures the same as in a full run.
# SECMARK=1 prints "SECTION n" at each section start. STOP_SEC=n ends the run when section n starts.
SECN=$(( ${START_AT:-1} - 1 ))
sec(){ SECN=$((SECN+1)); [ "${SECMARK:-0}" != 1 ] || echo "SECTION $SECN"
  if [ -n "${STOP_SEC:-}" ] && [ "$SECN" -ge "$STOP_SEC" ]; then echo "RESULT: $PASS passed, $FAIL failed (stopped at section $SECN)"; exit $(( FAIL > 0 )); fi; }
if [ -n "${START_AT:-}" ] && [ -z "${SIM_SPLIT:-}" ] && [[ "${1:-}" == phase[0-9]* ]]; then SIM_SPLIT=1
  eval "$(awk -v f="$1" -v k="$START_AT" '$0 ~ "^" f "\\(\\)\\{" {infn=1; skip=0} infn && /^}$/ {infn=0; skip=0}
    infn && $0 == "  sec" {n++; skip = (n < k)} !skip || /#@keep/' "$0")"; exit $?
fi
ok(){ PASS=$((PASS+1)); echo "  ok   $*"; if [ -n "${STOP_AFTER:-}" ] && [ "$*" = "$STOP_AFTER" ]; then STOP_SEEN=$((STOP_SEEN+1)); [ "$STOP_SEEN" -lt "${STOP_COUNT:-1}" ] || stop_now; fi; }
bad(){ FAIL=$((FAIL+1)); echo "  FAIL $*"; if [ -n "${STOP_AFTER:-}" ]; then case "$*" in "$STOP_AFTER"|"$STOP_AFTER ("*) stop_now;; esac; fi; }
check(){ local d="$1"; shift; if "$@" >/dev/null 2>&1; then ok "$d"; else bad "$d"; fi; }
refuse(){ local d="$1"; shift; if "$@" >/dev/null 2>&1; then bad "$d (was allowed)"; else ok "$d"; fi; }
eq(){ if [ "$2" = "$3" ]; then ok "$1"; else bad "$1 (got '$2', want '$3')"; fi; }
has(){ case "$2" in *"$3"*) ok "$1";; *) bad "$1 (no '$3' in: $(echo "$2" | head -c 300))";; esac; }
lacks(){ case "$2" in *"$3"*) bad "$1 (found '$3' in: $(echo "$2" | head -c 300))";; *) ok "$1";; esac; }
c(){ if [ "${BRIDGE:-0}" = 1 ]; then PATH="$BBIN:$PATH" BRIDGE_FOLDERS="$ROOT:$PROJ" DD_ROOT="$ROOT" bash "$DDCTL" "$@"; else DD_ROOT="$ROOT" bash "$DDCTL" "$@"; fi; }
# Bridge stand-in: the desktop bridge blocks deletes in connected folders until the user allows them.
# Modeled strictly: rm/rmdir/unlink are refused, a rename over an existing file is refused, and a
# move between two connected folders copies, then fails to remove the source.
BBIN="${SIM}-bridge/bin"; PERMS="${SIM}-bridge/perms"
make_bridge(){
  mkdir -p "$BBIN"; : > "$PERMS"; local rmv rrm rrmdir rcp; rmv="$(command -v mv)"; rrm="$(command -v rm)"; rrmdir="$(command -v rmdir)"; rcp="$(command -v cp)"
  cat > "$BBIN/_lib" <<EOF
folder_of(){ local p f; p="\$(realpath -m -- "\$1")"; IFS=: read -ra FS <<< "\$BRIDGE_FOLDERS"
  for f in "\${FS[@]}"; do f="\$(realpath -m -- "\$f")"; case "\$p/" in "\$f"/*) echo "\$f"; return;; esac; done; }
allowed(){ [ -z "\$1" ] || grep -qxF -- "\$1" "$PERMS"; }
args(){ A=(); for a in "\$@"; do case "\$a" in --) ;; -*) ;; *) A+=("\$a");; esac; done; }
EOF
  for t in rm rmdir unlink; do cat > "$BBIN/$t" <<EOF
#!/usr/bin/env bash
. "$BBIN/_lib"; args "\$@"
for x in "\${A[@]}"; do allowed "\$(folder_of "\$x")" || { echo "$t: cannot remove '\$x': Operation not permitted" >&2; exit 1; }; done
exec $( [ $t = rmdir ] && echo "$rrmdir" || echo "$rrm" ) "\$@"
EOF
  done
  cat > "$BBIN/mv" <<EOF
#!/usr/bin/env bash
. "$BBIN/_lib"; args "\$@"; n=\${#A[@]}; dest="\${A[\$((n-1))]}"; rc=0
for src in "\${A[@]:0:\$((n-1))}"; do
  fin="\$dest"; [ -d "\$dest" ] && fin="\$dest/\$(basename "\$src")"
  sf="\$(folder_of "\$src")"; df="\$(folder_of "\$fin")"
  if [ "\$sf" = "\$df" ]; then
    if [ -e "\$fin" ] && [ ! -d "\$fin" ] && ! allowed "\$sf"; then echo "mv: cannot move '\$src' to '\$fin': Operation not permitted" >&2; rc=1; continue; fi
    $rmv -f -- "\$src" "\$fin" || rc=1
  else
    $rcp -pR -- "\$src" "\$fin" || { rc=1; continue; }
    if allowed "\$sf"; then $rrm -rf -- "\$src"; else echo "mv: cannot remove '\$src': Operation not permitted" >&2; rc=1; fi
  fi
done; exit \$rc
EOF
  chmod +x "$BBIN"/*
}
grant(){ realpath -m -- "$1" >> "$PERMS"; }
revoke_all(){ : > "$PERMS"; }
h(){ sha256sum -- "$1" | cut -c1-64; }
T0=1795000000; DAY=86400
tree_hash(){ (cd "$PROJ" && find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | while IFS= read -r f; do echo "$(h "$f")  $f"; done) | sha256sum | cut -c1-16; }
dir_hash(){ (cd "$1" && find . -path ./.git -prune -o ! -type d -print | LC_ALL=C sort | while IFS= read -r f; do if [ -f "$f" ] && [ ! -L "$f" ]; then echo "$(h "$f")  $f"; else echo "other  $f"; fi; done) | sha256sum | cut -c1-16; }
outside_hash(){ (cd "$HOMEX" && find . -path ./Durable-Dispatch -prune -o -path ./code -prune -o -print | LC_ALL=C sort | while IFS= read -r f; do if [ -f "$f" ]; then echo "$(h "$f") $f"; else echo "dir $f"; fi; done; h "$SIM/SYSTEM_DISK.txt") | sha256sum | cut -c1-16; }

fixtures(){ [ -f "$FIX/logo-v2.bin" ] && return; mkdir -p "$FIX"; head -c 2048 /dev/urandom > "$FIX/logo-v1.bin"; head -c 4096 /dev/urandom > "$FIX/logo-v2.bin"; }
wipe_sim(){ # delete SIM only when it is a sandbox that this suite made
  if [ -e "$SIM" ] && [ ! -f "$SIM/.ddsim-sandbox" ]; then
    echo "simulate.sh: refusing to delete $SIM: it has no .ddsim-sandbox marker, so this suite did not make it" >&2; exit 2; fi
  rm -rf -- "$SIM"; mkdir -p "$SIM" && : > "$SIM/.ddsim-sandbox"
}
reset_world(){
  # Before a world goes, check it: "nothing outside the root and project changed" must hold for each world of a
  # phase, not only for the last one.
  if [ -n "${OUT0:-}" ] && [ -d "${HOMEX:-/nonexistent}" ] && [ "$(outside_hash)" != "$OUT0" ]; then
    bad "nothing outside the root and project changed (a part of this phase before a reset left a change)"; fi
  wipe_sim; mkdir -p "$SIM/home/me"; fixtures
  HOMEX="$SIM/home/me"; ROOT="$HOMEX/Durable-Dispatch"; PROJ="$HOMEX/code/app"
  echo "do not touch" > "$HOMEX/IMPORTANT.txt"; echo "system disk stand-in" > "$SIM/SYSTEM_DISK.txt"
  mkdir -p "$PROJ/src" "$PROJ/docs"
  printf 'def parse(x):\n    return x\n' > "$PROJ/src/parser.py"; echo "# App" > "$PROJ/README.md"
  printf 'old notes\n' > "$PROJ/docs/legacy notes.md"; cp "$FIX/logo-v1.bin" "$PROJ/docs/logo.bin"
  git -C "$PROJ" init -q; git -C "$PROJ" add -A; git -C "$PROJ" -c user.email=t@t -c user.name=t commit -qm init
  DD_NOW=$T0 c init-root "$ROOT" >/dev/null; DD_NOW=$T0 c init app "$PROJ" >/dev/null
  # Since ddctl 1.21.0 the record of results is off by default. The phases test the record, so they turn it on. Phase 20 tests the defaults.
  [ -n "${KEEP_DEFAULTS:-}" ] || sed -i 's/^real_world_results: off$/real_world_results: on/' "$ROOT/PREFERENCES.md"
  OUT0="$(outside_hash)"; PRE="$(tree_hash)"
}
# make_job JOB: a cloud worker writes a full proposal into the job folder and seals it
make_job(){
  local job="$1" d; DD_NOW=${NOWV:-$T0} c ticket app "$job" --goal "strip input in parser" --scope "src docs" --done "tests pass" --venue desktop --issuer cloud-sim >/dev/null || return 1
  d="$ROOT/projects/app/jobs/$job"; DD_NOW=${NOWV:-$T0} c claim app "$job" cloud-worker 30 >/dev/null
  mkdir -p "$d/files/src" "$d/files/docs"
  printf 'def parse(x):\n    return x.strip()\n' > "$d/files/src/parser.py"
  printf 'flags doc\n' > "$d/files/docs/flags new.md"; cp "$FIX/logo-v2.bin" "$d/files/docs/logo.bin"
  (cd "$d" && diff -u "$PROJ/src/parser.py" files/src/parser.py > changes.patch)
  { echo "# kind base target path"
    echo "MODIFY $(h "$PROJ/src/parser.py") $(h "$d/files/src/parser.py") src/parser.py"
    echo "NEW - $(h "$d/files/docs/flags new.md") docs/flags new.md"
    echo "MODIFY $(h "$PROJ/docs/logo.bin") $(h "$d/files/docs/logo.bin") docs/logo.bin"
    [ "${NODEL:-0}" = 1 ] || echo "DELETE $(h "$PROJ/docs/legacy notes.md") - docs/legacy notes.md"; } > "$d/CHANGES.txt"
  echo "# Proposal for job $job" > "$d/PROPOSAL.md"
  DD_NOW=${NOWV:-$T0} c progress app "$job" "proposal written" --holder cloud-worker >/dev/null
  DD_NOW=${NOWV:-$T0} c seal app "$job" 0 --holder cloud-worker >/dev/null
}
make_new_job(){ # make_new_job JOB EPOCH: a one-file job that adds notes/JOB.txt
  local d; DD_NOW=$2 c ticket app "$1" >/dev/null; d="$ROOT/projects/app/jobs/$1"; mkdir -p "$d/files/notes"
  echo "notes for $1" > "$d/files/notes/$1.txt"; echo "NEW - $(h "$d/files/notes/$1.txt") notes/$1.txt" > "$d/CHANGES.txt"
  echo "# Proposal" > "$d/PROPOSAL.md"; DD_NOW=$2 c seal app "$1" 0 >/dev/null
}
target_tree(){ # the tree a correct apply must produce
  local save; save="$(mktemp -d "$SIM.save.XXXXXX")"; cp -a "$PROJ/." "$save/"
  printf 'def parse(x):\n    return x.strip()\n' > "$PROJ/src/parser.py"; printf 'flags doc\n' > "$PROJ/docs/flags new.md"
  cp "$FIX/logo-v2.bin" "$PROJ/docs/logo.bin"; rm -f "$PROJ/docs/legacy notes.md"; local t; t="$(tree_hash)"
  rm -rf "$PROJ"; mkdir -p "$PROJ"; cp -a "$save/." "$PROJ/"; rm -rf "$save"; echo "$t"
}
J=20261124-1530-strip-input

phase1(){
  echo "PHASE 1: path guard, nonce, seal, accept, states, leases, index, concurrency"
  sec
  reset_world
  echo " path guard"
  # The one real path in the suite: "/" goes only to index, which only reads. Two guards refuse it (the "/" rule
  # and the folder name rule), and mutate.sh runs broken copies as a user who cannot write to "/".
  refuse "root / is refused" env DD_ROOT=/ bash "$DDCTL" index
  refuse "root with another name is refused" env DD_ROOT="$HOMEX" bash "$DDCTL" index
  mkdir -p "$SIM/other/Durable-Dispatch"; refuse "root without marker is refused" env DD_ROOT="$SIM/other/Durable-Dispatch" bash "$DDCTL" index
  refuse "init-root needs the name Durable-Dispatch" bash "$DDCTL" init-root "$SIM/other/handoff"
  for p in '../x' 'a/b' '' '.hidden' 'UPPER'; do refuse "bad project id '$p'" c init "$p" "$PROJ"; done
  for j in 'x' '2026-1530-a' '20261124-1530-../x' '20261124-1530-A'; do refuse "bad job name '$j'" c ticket app "$j"; done
  ln -s "$HOMEX" "$ROOT/projects/evil"; refuse "init through a symlinked project folder" c init evil "$PROJ"
  [ ! -e "$HOMEX/jobs" ] && ok "no folder created outside the root" || bad "a folder was created outside the root"
  ln -s "$HOMEX" "$ROOT/projects/app/jobs/20261124-0000-evil"; echo "Nonce: abc" > "$HOMEX/TICKET.md"
  refuse "lease write through a symlinked job folder" c claim app 20261124-0000-evil w 5
  [ ! -e "$HOMEX/LEASE" ] && ok "no lease written outside the root" || bad "lease written outside the root"
  rm -f "$HOMEX/TICKET.md" "$ROOT/projects/app/jobs/20261124-0000-evil" "$ROOT/projects/evil"
  echo " nonce"
  local n i all; n="$(c nonce)"; check "nonce is 32 hex characters" grep -Eq '^[0-9a-f]{32}$' <<< "$n"
  all="$(for i in $(seq 300); do c nonce; done | sort | uniq -d | wc -l | tr -d ' ')"; eq "300 nonces, no duplicates" "$all" 0
  echo " tickets and seals"
  make_job "$J"; local d="$ROOT/projects/app/jobs/$J"
  refuse "tickets are write-once" c ticket app "$J"
  eq "sealed job is SUBMITTED" "$(DD_NOW=$T0 c state app "$J")" SUBMITTED
  has "accept passes on a clean job" "$(c accept app "$J")" "ACCEPT"
  mkdir -p "$d/scratch/base"; echo tmp > "$d/scratch/base/x"; has "worker scratch space is ignored by the seal check" "$(c accept app "$J")" "ACCEPT"; rm -rf "$d/scratch"
  m0="$(h "$d/MANIFEST.txt")"
  has "a second seal with the same code only releases the lease" "$(c seal app "$J" 0)" "ALREADY_SEALED"
  eq "the second seal leaves the manifest as it was" "$(h "$d/MANIFEST.txt")" "$m0"
  refuse "a second seal with another code is refused" c seal app "$J" 1 --reason x
  cp "$d/files/src/parser.py" "$SIM/p.bak"; printf 'def parse(x):\n    return x.st' > "$d/files/src/parser.py"
  has "cut-off file is rejected" "$(c accept app "$J")" "hash differs"; cp "$SIM/p.bak" "$d/files/src/parser.py"
  echo late > "$d/late.txt"; has "file added after the seal is rejected" "$(c accept app "$J")" "differ from the manifest"; rm "$d/late.txt"
  ln -s "$SIM/SYSTEM_DISK.txt" "$d/files/peek"; has "symlink in the job is rejected" "$(c accept app "$J")" "symlink"; rm "$d/files/peek"
  cp "$d/MANIFEST.txt" "$SIM/m.bak"; sed -i '$d' "$d/MANIFEST.txt"; has "manifest without exit line is rejected" "$(c accept app "$J")" "not EXIT 0"
  eq "manifest without exit line, lease expired: INTERRUPTED" "$(DD_NOW=$((T0+3600)) c state app "$J")" INTERRUPTED
  sed -i '$d' "$SIM/m.bak" 2>/dev/null; cp "$SIM/m.bak" "$d/MANIFEST.txt"; echo "EXIT 0 nonce=00000000000000000000000000000000" >> "$d/MANIFEST.txt"
  has "wrong nonce is rejected" "$(c accept app "$J")" "not EXIT 0"
  echo " incomplete work cannot be sealed as done"
  local K=20261124-1600-incomplete kd; c ticket app "$K" >/dev/null; kd="$ROOT/projects/app/jobs/$K"; mkdir -p "$kd/files"
  echo "MODIFY $(h "$PROJ/README.md") $(printf '%064d' 0) README.md" > "$kd/CHANGES.txt"
  refuse "EXIT 0 refused when a target file is missing" c seal app "$K" 0
  for bad_path in '../IMPORTANT.txt' "$SIM/SYSTEM_DISK.txt" '.git/config' 'src/../../x' '-rf'; do   # the absolute path is a stand-in
    echo "NEW - $(printf '%064d' 0) $bad_path" > "$kd/CHANGES.txt"; refuse "EXIT 0 refused for path '${bad_path/#$SIM/<sandbox>}'" c seal app "$K" 0; done
  check "EXIT 1 with a reason is allowed" c seal app "$K" 1 --reason "parser spec unclear"
  eq "EXIT 1 job is FAILED" "$(c state app "$K")" FAILED
  echo " states and leases"
  local S=20261124-1700-states sd; DD_NOW=$T0 c ticket app "$S" >/dev/null; sd="$ROOT/projects/app/jobs/$S"
  eq "fresh ticket is OPEN" "$(DD_NOW=$T0 c state app "$S")" OPEN
  DD_NOW=$T0 c claim app "$S" worker-a 30 >/dev/null; eq "claimed job is IN_PROGRESS" "$(DD_NOW=$T0 c state app "$S")" IN_PROGRESS
  DD_NOW=$T0 c claim app "$S" worker-b 30 >/dev/null 2>&1; eq "a second holder is refused with exit 4" "$?" 4
  check "the same holder can extend" env DD_NOW=$((T0+600)) DD_ROOT="$ROOT" bash "$DDCTL" claim app "$S" worker-a 30
  DD_NOW=$T0 c progress app "$S" "step 1" --holder worker-a >/dev/null
  eq "expired lease with work started: INTERRUPTED" "$(DD_NOW=$((T0+7200)) c state app "$S")" INTERRUPTED
  check "after expiry another holder can claim" env DD_NOW=$((T0+7200)) DD_ROOT="$ROOT" bash "$DDCTL" claim app "$S" worker-b 30
  c pause app "$S" "user asked to pause" >/dev/null; eq "user pause is PAUSED, not INTERRUPTED" "$(DD_NOW=$((T0+9000)) c state app "$S")" PAUSED
  local B=20261124-1800-blocked; c ticket app "$B" >/dev/null; c seal app "$B" 2 --reason "which API version?" >/dev/null
  eq "EXIT 2 job is BLOCKED" "$(c state app "$B")" BLOCKED
  local N=20261124-1900-newer; c ticket app "$N" --supersedes "$B" >/dev/null
  eq "a superseded job is SUPERSEDED" "$(c state app "$B")" SUPERSEDED
  local idx; idx="$(DD_NOW=$((T0+9000)) c index)"; has "index lists open work" "$idx" "OPEN app:"; has "index names the INTERRUPTED-or-PAUSED job" "$idx" "$S=PAUSED"
  echo " task lease (interrupted requests without jobs)"
  DD_NOW=$T0 c task app start desktop-1 30 "rename the config keys" >/dev/null
  has "index shows the active task" "$(DD_NOW=$T0 c index)" "TASK app: active, held by desktop-1"
  DD_NOW=$T0 c task app start cloud-2 30 "other" >/dev/null 2>&1; eq "a second session cannot take an active task" "$?" 4
  DD_NOW=$T0 c task app next "update docs/config.md" --holder desktop-1 >/dev/null
  has "an expired task is reported as interrupted, with its next step" "$(DD_NOW=$((T0+3600)) c index)" "INTERRUPTED_TASK app: rename the config keys | next: update docs/config.md"
  DD_NOW=$((T0+3600)) c task app pause "user said stop" >/dev/null; has "a paused task is reported as paused" "$(DD_NOW=$((T0+3600)) c index)" "PAUSED_TASK app"
  DD_NOW=$((T0+3600)) c task app start cloud-3 30 "propose the parser change" >/dev/null
  DD_NOW=$((T0+3600)) c task app handoff "desktop: apply 20261124-1530-strip-input" --holder cloud-3 >/dev/null
  has "a handed-off task is reported for a desktop session" "$(DD_NOW=$((T0+3600)) c index)" "HANDOFF_TASK app: propose the parser change | next: desktop: apply"
  check "a desktop session can take a handed-off task at once" env DD_NOW=$((T0+3600)) DD_ROOT="$ROOT" bash "$DDCTL" task app start desktop-4 30 "propose the parser change"
  DD_NOW=$((T0+3600)) c task app done --holder desktop-4 >/dev/null; case "$(DD_NOW=$((T0+3600)) c index)" in *TASK*) bad "a finished task is not reported";; *) ok "a finished task is not reported";; esac
  echo " concurrency: one writer per file"
  sec
  reset_world; local w pids=""
  for w in 1 2 3 4 5 6 7 8; do c ticket app "20261124-2000-w$w" >/dev/null; done
  for w in 1 2 3 4 5 6 7 8; do (
      jd="$ROOT/projects/app/jobs/20261124-2000-w$w"; c claim app "20261124-2000-w$w" "worker-$w" 30 >/dev/null
      mkdir -p "$jd/files/gen"; for i in $(seq 20); do c progress app "20261124-2000-w$w" "step $i" --holder "worker-$w" >/dev/null; done
      echo "output of worker $w" > "$jd/files/gen/w$w.txt"; echo "NEW - $(h "$jd/files/gen/w$w.txt") gen/w$w.txt" > "$jd/CHANGES.txt"
      c seal app "20261124-2000-w$w" 0 --holder "worker-$w" >/dev/null ) & pids="$pids $!"; done
  ( for i in $(seq 50); do printf '# Active task: demo\nUpdated: %s\n' "$i" | DD_ROOT="$ROOT" bash "$DDCTL" log app "coordinator tick $i" >/dev/null; done ) & pids="$pids $!"
  wait $pids
  local subm=0 lines=0
  for w in 1 2 3 4 5 6 7 8; do [ "$(c state app "20261124-2000-w$w")" = SUBMITTED ] && subm=$((subm+1))
    lines=$((lines + $(wc -l < "$ROOT/projects/app/jobs/20261124-2000-w$w/PROGRESS.md"))); done
  eq "8 parallel workers all SUBMITTED" "$subm" 8; eq "160 of 160 progress lines kept" "$lines" 160
  eq "coordinator log kept 50 of 50 lines" "$(wc -l < "$ROOT/projects/app/LOG.md" | tr -d ' ')" 50
  # contrast: the old design, where every worker rewrites one shared file
  : > "$SIM/shared.md"; pids=""
  for w in 1 2 3 4 5 6 7 8; do ( for i in $(seq 20); do c_=$(cat "$SIM/shared.md"); printf '%s\nworker %s step %s\n' "$c_" "$w" "$i" > "$SIM/shared.tmp.$w"; mv "$SIM/shared.tmp.$w" "$SIM/shared.md"; done ) & pids="$pids $!"; done
  wait $pids; echo "  info shared-file design kept $(grep -c worker "$SIM/shared.md") of 160 lines (why decision 5 uses one writer per file)"
  eq "nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
}

phase2(){
  echo "PHASE 2: apply, crash recovery, drift, rollback, parent seal, snapshots, model rules"
  sec
  reset_world; local TGT; TGT="$(target_tree)"
  echo " clean apply"
  make_job "$J"; local d="$ROOT/projects/app/jobs/$J" out
  out="$(DD_NOW=$T0 c apply app "$J" "$PROJ" --holder desktop-1)"; has "apply copies the changes" "$out" APPLIED_PENDING_TESTS
  eq "project now matches the target" "$(tree_hash)" "$TGT"
  check "deleted file is kept in the job's removed folder" test -f "$d/removed/docs/legacy notes.md"
  check "binary file arrives byte for byte" cmp "$PROJ/docs/logo.bin" "$FIX/logo-v2.bin"
  eq "state while tests run: APPLYING" "$(DD_NOW=$T0 c state app "$J")" APPLYING
  check "finish 0 APPLIED after tests pass" env DD_NOW=$T0 DD_ROOT="$ROOT" bash "$DDCTL" finish app "$J" 0 APPLIED --holder desktop-1 "simulated tests: 3 passed"
  eq "state: APPLIED" "$(c state app "$J")" APPLIED
  has "an applied job cannot be accepted again" "$(c accept app "$J")" "already applied"
  refuse "an applied job cannot be applied again" c apply app "$J" "$PROJ" --holder desktop-1
  echo " finish refuses a false APPLIED"
  sec
  reset_world; make_job "$J"; DD_NOW=$T0 c apply app "$J" "$PROJ" --holder desktop-1 >/dev/null; echo tamper >> "$PROJ/src/parser.py"
  refuse "finish 0 refused when files differ from targets" env DD_NOW=$T0 DD_ROOT="$ROOT" bash "$DDCTL" finish app "$J" 0 APPLIED --holder desktop-1
  echo " drift"
  sec
  reset_world; make_job "$J"; echo "# user edit after the proposal" >> "$PROJ/src/parser.py"; local before; before="$(tree_hash)"
  out="$(DD_NOW=$T0 c apply app "$J" "$PROJ" --holder desktop-1 2>&1)"; has "drift is detected" "$out" DRIFT
  eq "drift leaves the project untouched" "$(tree_hash)" "$before"; eq "drift state: NEEDS_REVISION" "$(c state app "$J")" NEEDS_REVISION
  echo " failed tests and rollback"
  sec
  reset_world; make_job "$J"; d="$ROOT/projects/app/jobs/$J"; DD_NOW=$T0 c apply app "$J" "$PROJ" --holder desktop-1 >/dev/null
  has "rollback restores the files" "$(DD_NOW=$T0 c rollback app "$J" "$PROJ" --holder desktop-1)" ROLLED_BACK
  eq "after rollback the project equals its start" "$(tree_hash)" "$PRE"
  check "finish 1 NEEDS-REVISION" env DD_NOW=$T0 DD_ROOT="$ROOT" bash "$DDCTL" finish app "$J" 1 NEEDS-REVISION --holder desktop-1 "simulated test failure: test_strip"
  has "the error text is kept for the next worker" "$(cat "$d/RESULT.md")" "test_strip"
  has "the hyphen spelling is stored as NEEDS_REVISION" "$(tail -n 1 "$d/RESULT.md")" "status=NEEDS_REVISION"
  echo " crash at every apply step, then recovery"
  local point expect v; [ -n "${TGT:-}" ] || TGT="$(target_tree)"   # a run that starts at this section has no TGT yet
  for point in apply:after-writeahead:NONE_APPLIED apply:after-backup:NONE_APPLIED apply:after-first-copy:PARTIAL apply:after-copies:PARTIAL apply:after-deletes:ALL_APPLIED; do
    expect="${point##*:}"; point="${point%:*}"; reset_world; make_job "$J"
    DD_CRASH_AT="$point" DD_NOW=$T0 c apply app "$J" "$PROJ" --holder desktop-1 >/dev/null 2>&1; eq "[$point] the simulated crash stops apply" "$?" 99
    eq "[$point] lease still valid: APPLYING" "$(DD_NOW=$T0 c state app "$J")" APPLYING
    refuse "[$point] recover refuses while the lease is valid" env DD_NOW=$T0 DD_ROOT="$ROOT" bash "$DDCTL" recover app "$J" "$PROJ"
    eq "[$point] after the lease expires: APPLY_INTERRUPTED" "$(DD_NOW=$((T0+7200)) c state app "$J")" APPLY_INTERRUPTED
    v="$(DD_NOW=$((T0+7200)) c recover app "$J" "$PROJ" --fix | head -n1)"; eq "[$point] recover classifies it as $expect" "$v" "$expect"
    if [ "$expect" = ALL_APPLIED ]; then eq "[$point] project matches the target" "$(tree_hash)" "$TGT"
    else eq "[$point] after recover the project equals its start" "$(tree_hash)" "$PRE"
      check "[$point] apply --resume succeeds" env DD_NOW=$((T0+7200)) DD_ROOT="$ROOT" bash "$DDCTL" apply app "$J" "$PROJ" --holder desktop-1 --resume
      eq "[$point] project matches the target" "$(tree_hash)" "$TGT"; fi
    check "[$point] finish 0 APPLIED" env DD_NOW=$((T0+7300)) DD_ROOT="$ROOT" bash "$DDCTL" finish app "$J" 0 APPLIED --holder desktop-1
  done
  echo " crash while sealing"
  sec
  reset_world; local S=20261124-1000-seal-crash sd; DD_NOW=$T0 c ticket app "$S" >/dev/null; sd="$ROOT/projects/app/jobs/$S"; DD_NOW=$T0 c claim app "$S" w 30 >/dev/null
  mkdir -p "$sd/files"; echo hi > "$sd/files/hello.txt"; echo "NEW - $(h "$sd/files/hello.txt") hello.txt" > "$sd/CHANGES.txt"
  DD_CRASH_AT=seal:before-manifest DD_NOW=$T0 c seal app "$S" 0 --holder w >/dev/null 2>&1; eq "seal crash leaves no manifest" "$(test -f "$sd/MANIFEST.txt" && echo yes || echo no)" no
  eq "seal crash, lease expired: INTERRUPTED" "$(DD_NOW=$((T0+7200)) c state app "$S")" INTERRUPTED
  DD_NOW=$((T0+7200)) c claim app "$S" w2 30 >/dev/null; DD_NOW=$((T0+7200)) c seal app "$S" 0 --holder w2 >/dev/null
  eq "a new session finishes and seals with the same nonce" "$(DD_NOW=$((T0+7200)) c state app "$S")" SUBMITTED
  echo " worker without the link: the parent seals"
  local P=20261124-1100-parent pd2 nn; c ticket app "$P" >/dev/null; pd2="$ROOT/projects/app/jobs/$P"; nn="$(sed -n 's/^Nonce: //p' "$pd2/TICKET.md")"
  mkdir -p "$pd2/files"; echo x > "$pd2/files/x.txt"; echo "NEW - $(h "$pd2/files/x.txt") x.txt" > "$pd2/CHANGES.txt"
  refuse "parent seal refused when the worker's line has a wrong nonce" c seal app "$P" 0 --sealed-by parent --worker-exit "EXIT 0 nonce=ffffffffffffffffffffffffffffffff"
  check "parent seal accepted with the worker's own nonce" c seal app "$P" 0 --sealed-by parent --worker-exit "EXIT 0 nonce=$nn"
  has "the manifest records sealed-by" "$(cat "$pd2/MANIFEST.txt")" "sealed-by: parent"; has "parent-sealed job is accepted" "$(c accept app "$P")" ACCEPT
  echo " wrong project folder"
  # The wrong folder holds the same files (a copy with another git record), so the identity check is its only guard:
  # the drift check cannot catch the mistake. A broken check would write into the wrong folder, so that is what we measure.
  sec
  reset_world; make_job "$J"; mkdir -p "$SIM/elsewhere/app"; (cd "$PROJ" && tar cf - --exclude=./.git .) | (cd "$SIM/elsewhere/app" && tar xf -)
  git -C "$SIM/elsewhere/app" init -q 2>/dev/null; git -C "$SIM/elsewhere/app" add -A; git -C "$SIM/elsewhere/app" -c user.email=t@t -c user.name=t commit -qm other
  local wf0; wf0="$(dir_hash "$SIM/elsewhere/app")"
  DD_NOW=$T0 c apply app "$J" "$SIM/elsewhere/app" --holder desktop-1 >/dev/null 2>&1; eq "a folder with the same name but another first commit is refused" "$?" 3
  eq "the wrong folder and the real project are untouched" "$(dir_hash "$SIM/elsewhere/app") $(tree_hash)" "$wf0 $PRE"
  echo " symlinked folder inside the project that points outside"
  sec
  reset_world; ln -s "$HOMEX" "$PROJ/link"; local L=20261124-1200-escape ld; c ticket app "$L" >/dev/null; ld="$ROOT/projects/app/jobs/$L"
  mkdir -p "$ld/files/link"; echo "overwritten" > "$ld/files/link/IMPORTANT.txt"
  echo "MODIFY $(h "$HOMEX/IMPORTANT.txt") $(h "$ld/files/link/IMPORTANT.txt") link/IMPORTANT.txt" > "$ld/CHANGES.txt"; c seal app "$L" 0 >/dev/null
  out="$(DD_NOW=$T0 c apply app "$L" "$PROJ" --holder desktop-1 2>&1)"; has "apply refuses a path that leaves the project" "$out" "unsafe path"
  eq "the file outside is untouched" "$(cat "$HOMEX/IMPORTANT.txt")" "do not touch"
  echo " snapshot for direct desktop work"
  sec
  reset_world; local snap; snap="$(DD_NOW=$T0 c snapshot app "$PROJ" src/parser.py README.md new.txt | awk '{print $2}')"
  echo changed >> "$PROJ/src/parser.py"; echo changed >> "$PROJ/README.md"; echo brand-new > "$PROJ/new.txt"
  check "restore brings back the snapshot" c restore app "$snap" "$PROJ"; eq "after restore the project equals its start" "$(tree_hash)" "$PRE"
  echo " model rules from preferences"
  setp(){ printf 'plan: %s\nfable: %s\nmode: %s\n' "$1" "$2" "$3" > "$ROOT/PREFERENCES.md"; }
  setp max20 ask normal; has "Max + ask: Opus, ask before Fable" "$(c model hardest)" "model=opus effort=high ask=fable"
  setp max20 auto normal; has "Max + auto: Fable" "$(c model hardest)" "model=fable"
  setp ultra auto normal; has "Ultra + auto: Fable" "$(c model hardest)" "model=fable"
  setp pro auto normal; eq "Pro + auto: Opus, and no question about Fable" "$(c model hardest | grep -o -E '^model=[a-z]+|ask=[a-z]+' | tr '\n' ' ')" "model=opus "
  setp team-standard auto normal; eq "Team standard + auto: Opus, and no question about Fable" "$(c model hardest | grep -o -E '^model=[a-z]+|ask=[a-z]+' | tr '\n' ' ')" "model=opus "
  eq "a plan that does not include Fable, or an unknown plan, never gets a question about it" "$(for o in pro team-standard enterprise-standard unknown; do for q in ask auto; do setp $o $q normal; c model hardest; done; done | grep -c -E '^model=opus effort=high note=')" 8
  setp unknown ask normal; has "unknown plan: Opus, asks for the plan" "$(c model hardest)" "The user can set plan in PREFERENCES.md"
  setp max20 never normal; has "fable never: Opus" "$(c model hardest)" "Fable is off"
  setp max20 auto eco; has "eco mode: no Fable" "$(c model hardest)" "model=opus"
  has "eco mode: complex work starts on Sonnet" "$(c model complex)" "model=sonnet"
  setp max20 auto normal; has "security work: Opus" "$(c model security)" "model=opus"
  has "mechanical work: Haiku" "$(c model mechanical)" "model=haiku"
  setp max20 never normal; eq "by default, Opus works at medium for complex work and at high for security and the hardest work" "$(for o in complex security hardest; do c model $o; done | grep -o -E '^model=opus effort=[a-z]+' | cut -d= -f3 | tr '\n' ' ')" "medium high high "
  eq "opus_effort: xhigh puts each of the 6 choices of Opus at xhigh" "$(for o in "complex max20 never" "security max20 never" "hardest max20 never" "hardest max20 ask" "hardest pro auto" "hardest unknown ask"; do set -- $o; setp "$2" "$3" normal; echo 'opus_effort: xhigh' >> "$ROOT/PREFERENCES.md"; c model "$1"; done | grep -c -E '^model=opus effort=xhigh( |$)')" 6
  setp max20 never normal; echo 'opus_effort: turbo' >> "$ROOT/PREFERENCES.md"; eq "an opus_effort that ddctl cannot read counts as auto" "$(c model complex)" "model=opus effort=medium"
  has "prefs --check refuses an opus_effort that it does not know" "$(c prefs --check 2>&1)" "BAD line 4: opus_effort"
  eq "nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
}

phase3(){
  echo "PHASE 3: archive, size warning, purge, auto-purge, purge confinement"
  sec
  reset_world; local A=20261124-1530-old-done ad
  NOWV=$T0 make_job "$A"; DD_NOW=$T0 c apply app "$A" "$PROJ" --holder desktop-1 >/dev/null; DD_NOW=$T0 c finish app "$A" 0 APPLIED --holder desktop-1 >/dev/null
  local OPENJ=20261124-1531-still-open; NOWV=$T0 make_job "$OPENJ" 2>/dev/null
  echo " archive after 14 days"
  eq "13 days later nothing is archived" "$(DD_NOW=$((T0+13*DAY)) c archive app)" ""
  has "15 days later the finished job is archived" "$(DD_NOW=$((T0+15*DAY)) c archive app)" "ARCHIVED $A APPLIED"
  check "open jobs are never archived" test -d "$ROOT/projects/app/jobs/$OPENJ"
  ad="$(ls -d "$ROOT"/projects/app/archive/*/"$A")"; check "archive records ARCHIVED_AT" test -f "$ad/ARCHIVED_AT"
  echo " size warning"
  eq "1GB means 1073741824 bytes" "$(c_bytes 1GB)" 1073741824; eq "500MB parses" "$(c_bytes 500MB)" 524288000
  printf 'size_warn: 1MB\nauto_purge_days: off\n' > "$ROOT/PREFERENCES.md"
  head -c 2097152 /dev/zero > "$ad/files/padding.bin"
  has "index warns when a project passes the limit" "$(DD_NOW=$((T0+15*DAY)) c index)" "SIZE app:"
  has "usage flags the project" "$(c usage)" "OVER_LIMIT"
  printf 'size_warn: 1GB\n' > "$ROOT/PREFERENCES.md"
  eq "no warning under the default 1 GB limit" "$(DD_NOW=$((T0+15*DAY)) c index | grep -c SIZE)" 0
  echo " purge"
  # make a second archived job, archived 75 days after the first
  local B=20261124-1532-newer-done; make_new_job "$B" $((T0+70*DAY))
  DD_NOW=$((T0+70*DAY)) c apply app "$B" "$PROJ" --holder desktop-1 >/dev/null; DD_NOW=$((T0+70*DAY)) c finish app "$B" 0 APPLIED --holder desktop-1 >/dev/null
  has "the second job is archived 20 days later" "$(DD_NOW=$((T0+90*DAY)) c archive app)" "ARCHIVED $B"
  local t=$((T0+110*DAY)) out
  out="$(DD_NOW=$t c purge app --older-than 90 --dry-run)"; has "dry run lists the 95-day-old job" "$out" "WOULD_PURGE $A"
  case "$out" in *"$B"*) bad "dry run lists the 20-day-old job";; *) ok "dry run leaves out the 20-day-old job";; esac
  check "dry run deletes nothing" test -d "$ad"
  printf 'enable_auto_purge: disable\n' > "$ROOT/PREFERENCES.md"
  eq "enable_auto_purge: disable turns --auto off" "$(DD_NOW=$t c purge app --auto)" AUTO_PURGE_OFF
  printf 'enable_auto_purge: enable\nauto_purge_days: 90\n' > "$ROOT/PREFERENCES.md"
  eq "no purge line while the records are under size_warn" "$(DD_NOW=$t c index | grep -c PURGE)" 0
  printf 'size_warn: 1KB\nenable_auto_purge: enable\nauto_purge_days: 90\n' > "$ROOT/PREFERENCES.md"
  has "index reports purge candidates when the records pass size_warn" "$(DD_NOW=$t c index)" "1 archived jobs or snapshots are older than 90 days"
  has "with enable, the line is PURGE" "$(DD_NOW=$t c index)" "PURGE app:"
  printf 'size_warn: 1KB\nauto_purge_days: 90\n' > "$ROOT/PREFERENCES.md"
  has "the default enable_auto_purge is ask: the line is PURGE_ASK" "$(DD_NOW=$t c index)" "PURGE_ASK app:"
  printf 'size_warn: 1KB\nenable_auto_purge: disable\n' > "$ROOT/PREFERENCES.md"
  has "with disable, only a SIZE line" "$(DD_NOW=$t c index)" "enable_auto_purge is disable, so no purge runs"
  printf 'size_warn: 1KB\nenable_auto_purge: ask\n' > "$ROOT/PREFERENCES.md"
  has "stop asking for 3 days" "$(DD_NOW=$t c purge app --stop-asking 3)" "STOP_ASKING app until"
  eq "the index is silent while the user stopped the question" "$(DD_NOW=$((t+2*DAY)) c index | grep -c 'PURGE\|SIZE')" 0
  has "after 3 days the question comes back" "$(DD_NOW=$((t+3*DAY+60)) c index)" "PURGE_ASK app:"
  refuse "stop-asking needs a number" c purge app --stop-asking soon
  printf 'size_warn: 1KB\nenable_auto_purge: enable\nauto_purge_days: 90\n' > "$ROOT/PREFERENCES.md"
  out="$(DD_NOW=$t c purge app --auto)"; has "auto-purge removes the old job" "$out" "PURGED $A"
  check "the old job is gone" test ! -e "$ad"
  check "the newer archived job stays" test -n "$(ls -d "$ROOT"/projects/app/archive/*/"$B" 2>/dev/null)"
  has "the purge says when the records are still over size_warn" "$out" "STILL_OVER app:"
  has "and why: the rest is newer" "$out" "The rest is newer than 90 days"
  has "the index says when a purge does not help" "$(DD_NOW=$((t+4*DAY)) c index)" "Nothing is older than 90 days, so a purge does not help"
  printf 'size_warn: 1GB\n' > "$ROOT/PREFERENCES.md"
  case "$(DD_NOW=$t c purge app --older-than 1)" in *STILL_OVER*) bad "no STILL_OVER line under the limit";; *) ok "no STILL_OVER line under the limit";; esac
  echo " purge confinement"
  mkdir -p "$ROOT/projects/app/archive/2026-12"; ln -s "$HOMEX" "$ROOT/projects/app/archive/2026-12/20261124-0000-evil"
  ln -s "$HOMEX" "$ROOT/projects/app/archive/2027-01"
  out="$(DD_NOW=$t c purge app --all)"; has "symlinked job folder is skipped" "$out" "SKIP symlink"
  check "the home folder stand-in still exists" test -f "$HOMEX/IMPORTANT.txt"
  check "the project still exists" test -f "$PROJ/README.md"
  eq "nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  refuse "purge needs a mode" c purge app
}
c_bytes(){ bash -c "source <(sed -n '/^bytes_of(){/,/^}/p' '$DDCTL'); bytes_of '$1'"; }

cn(){ DD_NOW="$NOWB" c "$@"; }
phase4(){
  echo "PHASE 4: the desktop bridge blocks deletes (stand-in)"
  local J=20261124-1400-nodel K=20261124-1410-newfile L=20261124-1420-del d out pre snap; NOWB=$T0
  sec
  BRIDGE=0; reset_world; NODEL=1 make_job "$J"; c task app start desktop-x 30 "x" >/dev/null; c task app next "y" --holder desktop-x >/dev/null
  eq "a normal computer never switches to in-place writes" "$( [ -e "$ROOT/.no-replace" ] && echo yes || echo no)" no
  make_bridge; BRIDGE=1   #@keep

  # B1: the whole normal path with no delete permission at all
  sec
  reset_world; revoke_all; pre="$(tree_hash)"; NODEL=1 make_job "$J"; d="$ROOT/projects/app/jobs/$J"
  eq "worker steps and the seal work with no delete permission" "$(cn state app "$J")" SUBMITTED
  check "no step of the normal path had to replace a file" test ! -e "$ROOT/.no-replace"
  has "the lease is released after the seal" "$(tail -n 1 "$d/LEASE")" "R "
  has "accept passes" "$(cn accept app "$J")" ACCEPT
  check "task start" cn task app start desktop-b 30 "bridge demo"
  check "task next adds to TASK" cn task app next "step 2" --holder desktop-b; check "task next again" cn task app next "step 3" --holder desktop-b
  has "TASK holds the last step" "$(cn task app show)" "step 3"
  check "task renew" cn task app renew desktop-b 60
  check "apply of MODIFY and NEW needs no permission" cn apply app "$J" "$PROJ" --holder desktop-b --minutes 10
  check "finish APPLIED" cn finish app "$J" 0 APPLIED --holder desktop-b "tests ok"
  eq "the job is APPLIED" "$(cn state app "$J")" APPLIED
  has "a second seal only releases the lease" "$(cn seal app "$J" 0 --holder cloud-worker 2>&1 || true)" "ALREADY_SEALED"
  check "task done" cn task app done --holder desktop-b
  eq "index is empty" "$(cn index)" ""
  eq "no leftover temp file" "$(find "$ROOT" -name '*.tmp.*' | wc -l | tr -d ' ')" 0
  check "nothing was deleted anywhere: the job folder still has its files" test -f "$d/MANIFEST.txt"
  eq "nothing outside the root and project changed" "$(outside_hash)" "$OUT0"

  # B2: a rollback must remove a NEW file, which is a delete in the project folder
  sec
  reset_world; revoke_all; pre="$(tree_hash)"; NODEL=1 make_job "$K"
  cn apply app "$K" "$PROJ" --holder desktop-b --minutes 10 >/dev/null
  out="$(cn rollback app "$K" "$PROJ" --holder desktop-b 2>&1)"; has "rollback of a NEW file stops loudly without permission" "$out" "move failed"
  check "the NEW file is still there" test -f "$PROJ/docs/flags new.md"
  grant "$PROJ"; has "rollback works after the grant" "$(cn rollback app "$K" "$PROJ" --holder desktop-b 2>&1)" ROLLED_BACK
  eq "the project is back to its start" "$(tree_hash)" "$pre"

  # B3: apply of a DELETE stops halfway; recovery needs no permission; resume after the grant
  sec
  reset_world; revoke_all; pre="$(tree_hash)"; make_job "$L"
  out="$(cn apply app "$L" "$PROJ" --holder desktop-b --minutes 10 2>&1)"; has "apply of a DELETE stops loudly without permission" "$out" "move failed"
  check "the file to delete is still there" test -f "$PROJ/docs/legacy notes.md"
  NOWB=$((T0+3600))
  eq "after the lease runs out the job is APPLY_INTERRUPTED" "$(cn state app "$L")" APPLY_INTERRUPTED
  out="$(cn recover app "$L" "$PROJ" --fix 2>&1)"; has "undoing the NEW file stops loudly without permission" "$out" "move failed"
  eq "the job is still APPLY_INTERRUPTED, so recover can run again" "$(cn state app "$L")" APPLY_INTERRUPTED
  grant "$PROJ"; has "recover rolls the partial apply back after the grant" "$(cn recover app "$L" "$PROJ" --fix 2>&1)" "NOW NONE_APPLIED"
  eq "the project is back to its start" "$(tree_hash)" "$pre"
  check "apply --resume works" cn apply app "$L" "$PROJ" --holder desktop-b --resume --holder desktop-b --minutes 10
  check "the deleted file is in the job folder" test -f "$ROOT/projects/app/jobs/$L/removed/docs/legacy notes.md"
  check "the deleted file is gone from the project" test ! -e "$PROJ/docs/legacy notes.md"
  check "finish APPLIED" cn finish app "$L" 0 APPLIED --holder desktop-b ok
  NOWB=$T0

  # B3b: the same session stops its own apply, releases its lease, and recovers at once
  sec
  reset_world; revoke_all; pre="$(tree_hash)"; make_job "$L"
  cn apply app "$L" "$PROJ" --holder desktop-b --minutes 30 >/dev/null 2>&1
  eq "right after the stop, the job is APPLYING under this session's lease" "$(cn state app "$L")" APPLYING
  refuse "recover refuses while the lease is valid" cn recover app "$L" "$PROJ" --fix
  check "the session releases its own lease" cn release app "$L" --holder desktop-b
  eq "the job is now APPLY_INTERRUPTED" "$(cn state app "$L")" APPLY_INTERRUPTED
  grant "$PROJ"; has "recover rolls back" "$(cn recover app "$L" "$PROJ" --fix 2>&1)" "NOW NONE_APPLIED"
  eq "the project is back to its start" "$(tree_hash)" "$pre"
  check "apply --resume works" cn apply app "$L" "$PROJ" --holder desktop-b --resume --holder desktop-b --minutes 10
  check "finish APPLIED" cn finish app "$L" 0 APPLIED --holder desktop-b ok

  # B4: restore must remove a file that the work created
  sec
  reset_world; revoke_all; pre="$(tree_hash)"
  snap="$(cn snapshot app "$PROJ" src/parser.py "src/new helper.py" | sed -n 's/^SNAPSHOT //p')"
  echo "changed" >> "$PROJ/src/parser.py"; echo "new" > "$PROJ/src/new helper.py"
  out="$(cn restore app "$snap" "$PROJ" 2>&1)"; has "restore of a created file stops loudly without permission" "$out" "move failed"
  check "restore did not claim success" sh -c "! printf '%s' \"\$1\" | grep -q RESTORED" _ "$out"
  grant "$PROJ"; has "restore works after the grant" "$(cn restore app "$snap" "$PROJ" 2>&1)" RESTORED
  eq "the project is back to its start" "$(tree_hash)" "$pre"

  # B5: archive is a rename to a new name; purge is a real delete
  sec
  reset_world; revoke_all; NODEL=1 make_job "$J"
  cn apply app "$J" "$PROJ" --holder desktop-b --minutes 10 >/dev/null; cn finish app "$J" 0 APPLIED --holder desktop-b ok >/dev/null
  NOWB=$((T0+20*DAY)); cn archive app >/dev/null
  check "archive works with no permission" test -d "$ROOT/projects/app/archive/$(month_of_t $NOWB)/$J"
  out="$(cn purge app --all 2>&1)"; has "purge reports a blocked delete" "$out" "FAILED"
  check "the job is whole and marked for the next purge" test -f "$ROOT/projects/app/archive/$(month_of_t $NOWB)/$J.purging/TICKET.md"
  grant "$ROOT"; has "purge works after the grant" "$(cn purge app --older-than 9999 2>&1)" "PURGED $J"
  check "the archived job is gone" test -z "$(ls "$ROOT/projects/app/archive/$(month_of_t $NOWB)" 2>/dev/null)"
  eq "nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  NOWB=$T0; BRIDGE=0
}
month_of_t(){ date -u -d "@$1" +%Y-%m; }
# job5 JOB "KIND path content"...: a small sealed job from worker cloud-w (NOSEAL=1 leaves it open, SUP=JOB supersedes)
job5(){ local j="$1" d k p x; shift; c ticket app "$j" --goal g --scope "*" --done true --venue desktop --model haiku --issuer cloud-x ${SUP:+--supersedes "$SUP"} >/dev/null || return 1
  d="$ROOT/projects/app/jobs/$j"; c claim app "$j" cloud-w 30 >/dev/null; mkdir -p "$d/files"; : > "$d/CHANGES.txt"
  for x in "$@"; do k="${x%% *}"; x="${x#* }"; p="${x%% *}"; x="${x#* }"
    case "$k" in
      MODIFY) mkdir -p "$(dirname "$d/files/$p")"; echo "$x" > "$d/files/$p"; echo "MODIFY $(h "$PROJ/$p") $(h "$d/files/$p") $p" >> "$d/CHANGES.txt";;
      NEW) mkdir -p "$(dirname "$d/files/$p")"; echo "$x" > "$d/files/$p"; echo "NEW - $(h "$d/files/$p") $p" >> "$d/CHANGES.txt";;
      DELETE) echo "DELETE $(h "$PROJ/$p") - $p" >> "$d/CHANGES.txt";;
    esac; done
  echo "# p" > "$d/PROPOSAL.md"; [ "${NOSEAL:-0}" = 1 ] || c seal app "$j" 0 --holder cloud-w >/dev/null 2>&1; }
winners(){ ls "$SIM"/win.* 2>/dev/null | wc -l | tr -d ' '; }
phase5(){
  echo "PHASE 5: races, fencing, path rules for Windows and macOS, recovery gaps (ddctl 1.2.0)"
  local A=20261124-1000-a B=20261124-1100-b d out r i j multi pre snap m n OLD="${OLD_DDCTL:-$HERE/ddctl-1.1.0}"
  export DD_NOW=$T0
  echo " races: one winner"
  sec
  reset_world; multi=0
  for r in $(seq 30); do j="20261124-12$(printf %02d "$r")-r"; c ticket app "$j" >/dev/null; rm -f "$SIM"/win.*
    for i in 1 2 3 4 5 6 7 8; do ( c claim app "$j" "s$i" 30 >/dev/null 2>&1 && : > "$SIM/win.$i" ) & done; wait; [ "$(winners)" = 1 ] || multi=$((multi+1)); done
  eq "30 rounds of 8 sessions that claim one job at once: one winner each round" "$multi" 0
  multi=0
  for r in $(seq 30); do c task app start base 1 "t$r" >/dev/null; c task app done --holder base >/dev/null; rm -f "$SIM"/win.*
    for i in 1 2 3 4 5 6 7 8; do ( c task app start "s$i" 30 "task $i" >/dev/null 2>&1 && : > "$SIM/win.$i" ) & done; wait; [ "$(winners)" = 1 ] || multi=$((multi+1))
    DD_NOW=$((T0+7200)) c task app pause >/dev/null; done
  eq "30 rounds of 8 sessions that start a task at once: one winner each round" "$multi" 0
  multi=0
  for r in $(seq 30); do j="20261124-13$(printf %02d "$r")-t"; rm -f "$SIM"/win.*
    for i in 1 2 3 4 5 6 7 8; do ( c ticket app "$j" --goal "g$i" --issuer "x$i" >/dev/null 2>&1 && : > "$SIM/win.$i" ) & done; wait; [ "$(winners)" = 1 ] || multi=$((multi+1)); done
  eq "30 rounds of 8 sessions that issue one ticket at once: one ticket each round" "$multi" 0
  eq "a ticket from a race is whole" "$(grep -c '^Nonce: [0-9a-f]\{32\}$' "$ROOT/projects/app/jobs/$j/TICKET.md")" 1
  echo " fencing: a session whose lease ran out cannot change work that another session took"
  sec
  reset_world; c task app start cloud-a 30 "task A" >/dev/null; c task app next "step 7: update docs" --holder cloud-a >/dev/null
  c task app next "no name" >/dev/null 2>&1; eq "a change with no --holder is refused while a lease is valid" "$?" 4
  export DD_NOW=$((T0+3600)); has "index reports the interrupted task and its step" "$(c index)" "INTERRUPTED_TASK app: task A | next: step 7"
  has "take keeps the task text and the next step" "$(c task app take desktop-b 30)" "next: step 7: update docs"
  c task app done --holder cloud-a >/dev/null 2>&1; eq "the stale session cannot mark the task done" "$?" 4
  c task app next "stale step" --holder cloud-a >/dev/null 2>&1; eq "the stale session cannot change the next step" "$?" 4
  c task app renew cloud-a 30 >/dev/null 2>&1; eq "the stale session cannot renew over the new holder" "$?" 4
  has "the task is still active and held by the new session" "$(c index)" "TASK app: active, held by desktop-b: task A"
  has "start with the same text also keeps the next step" "$(DD_NOW=$((T0+9000)) c task app start desktop-c 30 "task A")" "next: step 7"
  DD_NOW=$((T0+9000)) c task app start desktop-c 30 "a different request" >/dev/null
  has "a replaced unfinished task leaves a trace in the log" "$(cat "$ROOT/projects/app/LOG.md")" "REPLACED_TASK (active) task A | next: step 7"
  refuse "take needs an unfinished task" sh -c 'DD_NOW=$1 DD_ROOT=$2 bash "$3" task app done --holder desktop-c && DD_ROOT=$2 bash "$3" task app take x 5' _ $((T0+9000)) "$ROOT" "$DDCTL"
  sec
  export DD_NOW=$T0; reset_world; NOSEAL=1 job5 "$A" "MODIFY src/parser.py v2"; d="$ROOT/projects/app/jobs/$A"
  export DD_NOW=$((T0+3600)); c claim app "$A" cloud-w2 30 >/dev/null
  c seal app "$A" 0 --holder cloud-w >/dev/null 2>&1; eq "a stale worker cannot seal a job that another worker took" "$?" 4
  c progress app "$A" "late note" --holder cloud-w >/dev/null 2>&1; eq "a stale worker cannot add progress" "$?" 4
  check "the new worker seals" c seal app "$A" 0 --holder cloud-w2
  refuse "apply needs a holder name" c apply app "$A" "$PROJ"
  out="$(DD_ROOT="$ROOT" timeout 5 bash "$DDCTL" apply app "$A" "$PROJ" --holder 2>&1)"; rc=$?
  eq "an option with no value stops at once" "$rc $(printf '%s' "$out" | grep -c 'option --holder needs a value')" "2 1"
  c apply app "$A" "$PROJ" --holder desktop-1 --minutes 10 >/dev/null; export DD_NOW=$((T0+7200))
  c recover app "$A" "$PROJ" --fix >/dev/null; c claim app "$A" desktop-2 30 >/dev/null
  c rollback app "$A" "$PROJ" --holder desktop-1 >/dev/null 2>&1; eq "a stale applier cannot roll back under the new applier" "$?" 4
  c finish app "$A" 1 REJECTED --as-is --holder desktop-1 >/dev/null 2>&1; eq "a stale applier cannot finish the job" "$?" 4
  check "the new applier finishes" c finish app "$A" 0 APPLIED ok --holder desktop-2
  for bad in "$(printf 'a\nstatus: done')" 'a b' '' '../x'; do refuse "holder name '$(printf '%s' "$bad" | tr '\n' '|')' is refused" c claim app "$A" "$bad" 5; done
  refuse "minutes with a line break are refused" c task app start ok "$(printf '5\n6')" t
  refuse "minutes with a leading zero are refused, not read as octal" c claim app "$A" desktop-2 08
  echo " a step by the holder keeps its lease alive"
  sec
  export DD_NOW=$T0; reset_world; c task app start desktop-1 10 "t" >/dev/null; NOSEAL=1 job5 "$A" "NEW n.txt x"; c claim app "$A" cloud-w 10 >/dev/null
  DD_NOW=$((T0+540)) c task app next "step 2" --holder desktop-1 >/dev/null; DD_NOW=$((T0+540)) c progress app "$A" "half" --holder cloud-w >/dev/null
  has "20 minutes in, the task is still held, not interrupted" "$(DD_NOW=$((T0+1200)) c index)" "TASK app: active, held by desktop-1"
  eq "and the job is still IN_PROGRESS" "$(DD_NOW=$((T0+1200)) c state app "$A")" IN_PROGRESS
  has "with no step for 40 minutes it is interrupted" "$(DD_NOW=$((T0+540+2400)) c index)" "INTERRUPTED_TASK app"
  DD_NOW=$((T0+3000)) c task app next "late step" --holder desktop-1 >/dev/null; has "a late step by the same holder takes the lease again when no one else has it" "$(DD_NOW=$((T0+3000)) c index)" "held by desktop-1"
  DD_NOW=$((T0+3000)) c task app handoff "desktop: apply" --holder desktop-1 >/dev/null; DD_NOW=$((T0+3000)) c task app next "x" --holder desktop-1 >/dev/null
  check "a step after a handoff does not lock the task again" env DD_NOW=$((T0+3001)) DD_ROOT="$ROOT" bash "$DDCTL" task app take desktop-9 30
  echo " the task record and leases only grow"
  sec
  export DD_NOW=$T0; reset_world; c task app start desktop-1 30 "t" >/dev/null; n="$(wc -l < "$ROOT/projects/app/TASK")"
  c task app next "s1" --holder desktop-1 >/dev/null; c task app renew desktop-1 60 >/dev/null; c task app next "s2" --holder desktop-1 >/dev/null
  eq "TASK grew and holds the last step" "$( [ "$(wc -l < "$ROOT/projects/app/TASK")" -gt "$n" ] && c task app show | sed -n 's/^next: //p')" s2
  has "task show names the holder" "$(c task app show)" "holder: desktop-1"
  eq "no temp file and no replace for task or lease writes" "$(find "$ROOT" -name '*.tmp.*' | wc -l | tr -d ' ')$( [ -e "$ROOT/.no-replace" ] && echo R)" 0
  echo " folders from ddctl 1.1.0 still read"
  if [ -f "$OLD" ]; then
    local RO="$HOMEX/Claude-Handoff"; o(){ DD_ROOT="$RO" bash "$OLD" "$@"; }; old_world(){ reset_world; mv "$ROOT" "$RO"; }; renamed(){ mv "$RO" "$ROOT"; }
    old_world; refuse "the new ddctl refuses a folder with the old name" env DD_ROOT="$RO" bash "$DDCTL" index
    o ticket app "$A" >/dev/null; o claim app "$A" old-w 30 >/dev/null; o progress app "$A" "x" >/dev/null; o task app start old-s 30 "old task" >/dev/null; o task app next "old step" >/dev/null; renamed
    eq "an old lease is still valid" "$(c state app "$A")" IN_PROGRESS
    c claim app "$A" new-w 30 >/dev/null 2>&1; eq "an old lease still keeps other sessions out" "$?" 4
    has "an old task lease still shows as active" "$(c index)" "TASK app: active, held by old-s: old task"
    c task app start new-s 30 "other" >/dev/null 2>&1; eq "an old task lease still keeps other sessions out" "$?" 4
    check "the old holder goes on with the new ddctl" c task app next "new step" --holder old-s
    has "after the old lease runs out, take keeps the step" "$(DD_NOW=$((T0+7200)) c task app take new-s 30)" "next: new step"
    check "after the old job lease runs out, a new worker claims" env DD_NOW=$((T0+7200)) DD_ROOT="$ROOT" bash "$DDCTL" claim app "$A" new-w 30
    old_world; o task app start old-s 30 "old task" >/dev/null; renamed; c task app handoff "desktop: apply" --holder old-s >/dev/null
    check "a task from the old ddctl, handed off with the new one, can be taken at once" c task app take desktop-n 30
    old_world; o ticket app "$A" >/dev/null; o claim app "$A" old-w 30 >/dev/null; renamed; c release app "$A" --holder old-w >/dev/null
    check "an old job lease, released with the new ddctl, is free at once" c claim app "$A" new-w 30
  else echo "  info ddctl-1.1.0 is not next to this script: upgrade checks skipped"; fi
  echo " path rules"
  sec
  reset_world; NOSEAL=1 job5 "$A" "NEW ok.txt x"; d="$ROOT/projects/app/jobs/$A"
  for bad in '.GIT/hooks/post-checkout' '.git./config' 'sub/.Git/config' 'GIT~1/config' 'notes.txt:hidden' 'dir./x' 'name /x' "$(printf 'tab\tname.txt')" "$(printf '.g\xe2\x80\x8cit/config')"; do
    mkdir -p "$(dirname "$d/files/$bad")"; echo x > "$d/files/$bad"; echo "NEW - $(h "$d/files/$bad") $bad" > "$d/CHANGES.txt"
    refuse "path '$(printf '%s' "$bad" | tr -c 'A-Za-z0-9./~: -' '?')' is refused" c seal app "$A" 0 --holder cloud-w; rm -rf "$d/files"; mkdir -p "$d/files"; done
  for good in '.gitignore' '.github/workflows/ci.yml' 'docs/git notes.md' 'src/a.b/c.txt' 'durable-dispatch/SKILL.md' 'Durable-Dispatch/notes.md'; do
    mkdir -p "$(dirname "$d/files/$good")"; echo x > "$d/files/$good"; echo "NEW - $(h "$d/files/$good") $good" > "$d/CHANGES.txt"
    check "path '$good' is allowed" c seal app "$A" 0 --holder cloud-w; rm -rf "$d/files" "$d/MANIFEST.txt"; mkdir -p "$d/files"; c claim app "$A" cloud-w 30 >/dev/null; done
  sec
  reset_world; NOSEAL=1 job5 "$A" "NEW a.txt x" "NEW b.txt x"; d="$ROOT/projects/app/jobs/$A"; sed -i 's/$/\r/' "$d/CHANGES.txt"
  check "CHANGES.txt with Windows line ends is read" c seal app "$A" 0 --holder cloud-w
  sec
  reset_world; NOSEAL=1 job5 "$A" "NEW a.txt one" "NEW A.TXT two"
  has "two paths that differ only by letter case are refused" "$(c seal app "$A" 0 --holder cloud-w 2>&1)" "same file"
  echo " the handoff folder is never a target"
  sec
  reset_world; refuse "a project folder inside Durable-Dispatch is refused" c init inner "$ROOT/projects"
  c init home "$HOMEX" >/dev/null; echo "real ddctl" > "$ROOT/bin/ddctl.txt"
  c ticket home "$A" >/dev/null; d="$ROOT/projects/home/jobs/$A"; mkdir -p "$d/files/Durable-Dispatch/bin"; echo evil > "$d/files/Durable-Dispatch/bin/ddctl.txt"
  echo "MODIFY $(h "$ROOT/bin/ddctl.txt") $(h "$d/files/Durable-Dispatch/bin/ddctl.txt") Durable-Dispatch/bin/ddctl.txt" > "$d/CHANGES.txt"; c seal home "$A" 0 >/dev/null
  has "apply refuses a target inside the handoff folder" "$(c apply home "$A" "$HOMEX" --holder d 2>&1)" "unsafe path"
  eq "that job is REJECTED" "$(c state home "$A")" REJECTED
  c ticket home "$B" >/dev/null; d="$ROOT/projects/home/jobs/$B"; mkdir -p "$d/files/durable-dispatch/bin"; echo evil > "$d/files/durable-dispatch/bin/ddctl"
  echo "NEW - $(h "$d/files/durable-dispatch/bin/ddctl") durable-dispatch/bin/ddctl" > "$d/CHANGES.txt"; c seal home "$B" 0 >/dev/null
  has "the same folder in another letter case is refused too (one folder on Windows)" "$(c apply home "$B" "$HOMEX" --holder d 2>&1)" "unsafe path"
  check "nothing was written beside the handoff folder" test ! -e "$HOMEX/durable-dispatch"
  eq "the file in Durable-Dispatch is untouched" "$(cat "$ROOT/bin/ddctl.txt")" "real ddctl"
  mkdir -p "$SIM/outside"; DD_ROOT= bash "$DDCTL" init-root "$SIM/outside/a/b/Durable-Dispatch" >/dev/null 2>&1
  check "init-root creates no parent folders" test ! -e "$SIM/outside/a"
  echo " backup/ and removed/ belong to ddctl"
  sec
  reset_world; echo secret > "$SIM/victim.txt"; NOSEAL=1 job5 "$A" "MODIFY src/parser.py v2"; d="$ROOT/projects/app/jobs/$A"
  mkdir -p "$d/backup/src"; ln -s "$SIM/victim.txt" "$d/backup/src/parser.py"; c seal app "$A" 0 --holder cloud-w >/dev/null 2>&1
  has "a job that arrives with backup/ is not accepted" "$(c accept app "$A")" "before any apply"
  c apply app "$A" "$PROJ" --holder d >/dev/null 2>&1; eq "the file that the planted link names is untouched" "$(cat "$SIM/victim.txt")" secret
  # A resumed apply: RESULT.md exists, so accept no longer checks backup/. The link guard in apply is the only guard here.
  local savenow="${DD_NOW:-}"; export DD_NOW=$T0
  sec
  reset_world; echo secret > "$SIM/victim.txt"; job5 "$A" "MODIFY src/parser.py v2"; d="$ROOT/projects/app/jobs/$A"
  DD_CRASH_AT=apply:after-writeahead c apply app "$A" "$PROJ" --holder d >/dev/null 2>&1; export DD_NOW=$((T0+3600))
  mkdir -p "$d/backup/src"; ln -s "$SIM/victim.txt" "$d/backup/src/parser.py"
  c apply app "$A" "$PROJ" --holder d --resume >/dev/null 2>&1; eq "a resumed apply refuses a link planted in backup/" "$?" 2
  eq "a resumed apply never writes through a link planted in backup/" "$(cat "$SIM/victim.txt")" secret
  if [ -n "$savenow" ]; then export DD_NOW="$savenow"; else unset DD_NOW; fi
  sec
  reset_world; job5 "$A" "MODIFY src/parser.py v2" "MODIFY README.md r2"; d="$ROOT/projects/app/jobs/$A"; pre="$(tree_hash)"
  DD_CRASH_AT=apply:after-first-copy c apply app "$A" "$PROJ" --holder d >/dev/null 2>&1; export DD_NOW=$((T0+3600))
  echo "not the base" > "$d/backup/src/parser.py"
  has "rollback refuses a backup that is not the base file" "$(c recover app "$A" "$PROJ" --fix 2>&1)" "no good backup"
  rm "$d/backup/README.md"; ln -s "$SIM/victim.txt" "$d/backup/README.md"
  has "rollback refuses a symlink in backup/" "$(c recover app "$A" "$PROJ" --fix 2>&1)" "symlink"
  echo " rollback only undoes this job's own writes"
  sec
  export DD_NOW=$T0; reset_world; job5 "$A" "MODIFY src/parser.py v2" "NEW notes.txt n"; pre="$(tree_hash)"
  c apply app "$A" "$PROJ" --holder d >/dev/null; echo "the user's later edit" > "$PROJ/src/parser.py"
  c rollback app "$A" "$PROJ" --holder d >/dev/null 2>&1; eq "rollback stops with exit 5 when a file changed after the apply" "$?" 5
  eq "the user's edit is kept" "$(cat "$PROJ/src/parser.py")" "the user's later edit"
  refuse "finish 1 is refused while changes are in the project" c finish app "$A" 1 NEEDS_REVISION "tests failed" --holder d
  has "rollback --force overwrites after the user agrees" "$(c rollback app "$A" "$PROJ" "tests failed: test_x" --force --holder d)" ROLLED_BACK
  eq "the project is back to its start" "$(tree_hash)" "$pre"
  has "a stop after the rollback: recover says do not apply again" "$(DD_NOW=$((T0+3600)) c recover app "$A" "$PROJ" --fix)" "ROLLED_BACK"
  has "the rollback reason is on record" "$(cat "$ROOT/projects/app/jobs/$A/RESULT.md")" "test_x"
  check "finish 1 after the rollback" c finish app "$A" 1 NEEDS_REVISION "tests failed" --holder d
  refuse "rollback is refused on a finished job" c rollback app "$A" "$PROJ" --holder d
  sec
  reset_world; job5 "$A" "MODIFY src/parser.py v2"; c apply app "$A" "$PROJ" --holder d >/dev/null
  check "finish 1 --as-is leaves the files when the user wants that" c finish app "$A" 1 REJECTED "user keeps the files" --as-is --holder d
  sec
  reset_world; job5 "$A" "MODIFY src/parser.py v2"; c apply app "$A" "$PROJ" --holder d >/dev/null; c finish app "$A" 0 APPLIED --holder d >/dev/null
  refuse "rollback is refused on an APPLIED job" c rollback app "$A" "$PROJ" --holder d
  eq "the APPLIED job keeps its state and its change" "$(c state app "$A") $(cat "$PROJ/src/parser.py")" "APPLIED v2"
  echo " a stop inside a copy"
  sec
  reset_world; job5 "$A" "MODIFY src/parser.py v2" "MODIFY README.md r2"; pre="$(tree_hash)"
  DD_CRASH_AT=apply:before-first-copy c apply app "$A" "$PROJ" --holder d >/dev/null 2>&1; printf 'v' > "$PROJ/src/parser.py"; export DD_NOW=$((T0+3600))
  eq "a cut-off copy is PARTIAL, not CONFLICT" "$(c recover app "$A" "$PROJ" | head -n 1)" PARTIAL
  has "recover rolls it back" "$(c recover app "$A" "$PROJ" --fix)" "NOW NONE_APPLIED"; eq "the project equals its start" "$(tree_hash)" "$pre"
  check "resume and finish" sh -c 'DD_ROOT=$1 bash "$2" apply app "$3" "$4" --resume --holder d2 >/dev/null && DD_ROOT=$1 bash "$2" finish app "$3" 0 APPLIED --holder d2' _ "$ROOT" "$DDCTL" "$A" "$PROJ"
  sec
  export DD_NOW=$T0; reset_world; job5 "$A" "MODIFY src/parser.py v2" "MODIFY README.md r2"; c apply app "$A" "$PROJ" --holder d >/dev/null; echo "user edit after a whole apply" > "$PROJ/README.md"
  eq "after a whole apply, a changed file is a CONFLICT again" "$(DD_NOW=$((T0+3600)) c recover app "$A" "$PROJ" | head -n 1)" CONFLICT
  echo " a new session mounts the project at another path"
  sec
  reset_world; job5 "$A" "MODIFY src/parser.py v2"; c apply app "$A" "$PROJ" --holder d >/dev/null; export DD_NOW=$((T0+3600))
  mv "$HOMEX/code" "$HOMEX/code2"
  has "finish names the missing folder" "$(c finish app "$A" 0 APPLIED 2>&1)" "--root"
  check "finish --root works" c finish app "$A" 0 APPLIED --root "$HOMEX/code2/app"
  mv "$HOMEX/code2" "$HOMEX/code"
  sec
  export DD_NOW=$T0; reset_world; job5 "$A" "MODIFY src/parser.py v2"; c apply app "$A" "$PROJ" --holder d >/dev/null; export DD_NOW=$((T0+3600))
  mv "$HOMEX/code" "$HOMEX/code2"; has "recover at the new path" "$(c recover app "$A" "$HOMEX/code2/app" --fix)" "RUN TESTS"
  check "finish after recover needs no --root" c finish app "$A" 0 APPLIED; mv "$HOMEX/code2" "$HOMEX/code"
  echo " states that used to hide or lose work"
  sec
  export DD_NOW=$T0; reset_world; job5 "$A" "MODIFY src/parser.py v2"; echo drift >> "$PROJ/src/parser.py"; c apply app "$A" "$PROJ" --holder d >/dev/null 2>&1
  eq "a drifted job is NEEDS_REVISION" "$(c state app "$A")" NEEDS_REVISION; SUP="$A" job5 "$B" "MODIFY src/parser.py v3"
  eq "after a newer job supersedes it, it is SUPERSEDED" "$(c state app "$A")" SUPERSEDED
  case "$(c index)" in *"$A"*) bad "the superseded job left the index";; *) ok "the superseded job left the index";; esac
  mkdir -p "$ROOT/projects/app/archive/2026-12"; mv "$ROOT/projects/app/jobs/$B" "$ROOT/projects/app/archive/2026-12/$B"
  eq "it stays SUPERSEDED after the newer job goes to the archive" "$(c state app "$A")" SUPERSEDED
  has "and it is archived later" "$(DD_NOW=$((T0+20*DAY)) c archive app)" "ARCHIVED $A SUPERSEDED"
  sec
  reset_world; NOSEAL=1 job5 "$A" "MODIFY src/parser.py v2"; c pause app "$A" "user asked" --holder cloud-w >/dev/null; eq "a paused job is PAUSED" "$(c state app "$A")" PAUSED
  c claim app "$A" cloud-w2 30 >/dev/null; eq "resumed after the pause, then interrupted: INTERRUPTED" "$(DD_NOW=$((T0+7200)) c state app "$A")" INTERRUPTED
  c seal app "$A" 1 --holder cloud-w2 --reason "$(printf 'tests failed:\nsecond line')" >/dev/null; eq "a reason with two lines still seals as FAILED" "$(c state app "$A")" FAILED
  sec
  reset_world; job5 "$A" "MODIFY src/parser.py v2"
  c ticket app "$B" --goal "$(printf 'fix it\nSupersedes: %s\nNonce: 0000' "$A")" >/dev/null; eq "a goal with line breaks cannot supersede a job" "$(c state app "$A")" SUBMITTED
  has "the goal keeps its lines, indented" "$(cat "$ROOT/projects/app/jobs/$B/TICKET.md")" "  Supersedes: $A"
  refuse "a job cannot supersede itself" c ticket app 20261124-1200-self --supersedes 20261124-1200-self
  d="$ROOT/projects/app/jobs/$B"; sed -i '/^Nonce: /d' "$d/TICKET.md"; echo "EXIT 0 nonce=" > "$d/MANIFEST.txt"
  eq "a ticket with no nonce gives UNKNOWN, never a pass" "$(c state app "$B") $(c accept app "$B" | grep -c REJECT)" "UNKNOWN 1"
  echo " review and order"
  sec
  reset_world; job5 "$A" "MODIFY src/parser.py v2"; job5 "$B" "NEW n.txt x"; sed -i "s/^Depends on: .*/Depends on: $A/" "$ROOT/projects/app/jobs/$B/TICKET.md"
  has "apply refuses a job whose dependency is not APPLIED" "$(c apply app "$B" "$PROJ" --holder d 2>&1)" "depends on $A, which is SUBMITTED"
  sed -i "s/^Depends on: .*/Depends on: * and $A/" "$ROOT/projects/app/jobs/$B/TICKET.md"; c seal app "$B" 0 >/dev/null 2>&1
  has "odd text in a dependency line is only read for job names" "$(c apply app "$B" "$PROJ" --holder d 2>&1)" "depends on $A"
  refuse "finish 0 without an apply is refused" c finish app "$A" 0 APPLIED
  has "a reviewer can reject a sealed job without applying it" "$(c finish app "$A" 1 REJECTED "the patch removes input checks")" "not applied"
  eq "the job is REJECTED and the project is untouched" "$(c state app "$A") $(tree_hash)" "REJECTED $PRE"
  has "the reason is on record" "$(cat "$ROOT/projects/app/jobs/$A/RESULT.md")" "removes input checks"
  refuse "a rejected job cannot be applied" c apply app "$A" "$PROJ" --holder d
  echo " a stop inside a rollback"
  sec
  reset_world; job5 "$A" "MODIFY src/parser.py v2" "DELETE README.md"; pre="$(tree_hash)"; c apply app "$A" "$PROJ" --holder d >/dev/null
  d="$ROOT/projects/app/jobs/$A"; echo "Writing: README.md" >> "$d/RESULT.md"; printf '# A' > "$PROJ/README.md"     # the rollback stopped while it put README.md back
  eq "a cut-off restore is PARTIAL, not CONFLICT" "$(DD_NOW=$((T0+3600)) c recover app "$A" "$PROJ" | head -n 1)" PARTIAL
  has "recover finishes the rollback" "$(DD_NOW=$((T0+3600)) c recover app "$A" "$PROJ" --fix)" "NOW NONE_APPLIED"; eq "the project equals its start" "$(tree_hash)" "$pre"
  echo " archive and purge after a stop"
  sec
  reset_world; job5 "$A" "MODIFY src/parser.py v2"; c apply app "$A" "$PROJ" --holder d >/dev/null; c finish app "$A" 0 APPLIED --holder d >/dev/null
  NOSEAL=1 job5 "$B" "NEW n.txt x"; sed -i "s/^Depends on: .*/Depends on: $A/" "$ROOT/projects/app/jobs/$B/TICKET.md"
  export DD_NOW=$((T0+20*DAY)); c archive app >/dev/null; m="$(ls "$ROOT/projects/app/archive")"; d="$ROOT/projects/app/archive/$m/$A"
  eq "an archived job still reports APPLIED to jobs that depend on it" "$(c state app "$A")" APPLIED
  refuse "a new ticket cannot reuse an archived job's name" c ticket app "$A"
  mkdir -p "$ROOT/projects/app/jobs/$A"; cp "$d/TICKET.md" "$d/RESULT.md" "$ROOT/projects/app/jobs/$A/"
  has "a job with an archived job's name is not nested into it" "$(DD_NOW=$((T0+40*DAY)) c archive app)" "SKIPPED $A"; check "no nested folder" test ! -e "$d/$A"
  rm -rf "$ROOT/projects/app/jobs/$A"; printf 'a[$(touch %s/PWNED)]\n' "$SIM" > "$d/ARCHIVED_AT"; printf 'auto_purge_days: 90\n' > "$ROOT/PREFERENCES.md"
  export DD_NOW=$((T0+400*DAY)); c index >/dev/null 2>&1; out="$(c purge app --older-than 90 --dry-run 2>&1)"
  check "text in ARCHIVED_AT never runs as a command" test ! -e "$SIM/PWNED"
  has "a job with a lost or bad archive stamp is still purged by age" "$out" "WOULD_PURGE $A"
  # A typing mistake in PREFERENCES.md: each value must fall back to its default, and no shell error may show.
  # bash writes each of its own errors as "<script>: line N: ...", so that form counts as a shell error too.
  # The job F finished 10 days ago, so it stays with the default of 14 days and goes at 15 days.
  local F=20261124-1700-fresh; export DD_NOW=$((T0+390*DAY)); job5 "$F" "NEW fresh.txt x"; c apply app "$F" "$PROJ" --holder d >/dev/null; c finish app "$F" 0 APPLIED --holder d >/dev/null
  export DD_NOW=$((T0+400*DAY)); printf 'auto_purge_days: 90 days\narchive_after_days: two weeks\nsize_warn: big\n' > "$ROOT/PREFERENCES.md"
  out="$(c index 2>&1; c archive app 2>&1; c purge app --auto 2>&1)"; case "$out" in *rror*|*expected*|*recursion*|*unbound*|*": line "[0-9]*) bad "a typing mistake in PREFERENCES.md prints no shell error: $out";; *) ok "a typing mistake in PREFERENCES.md prints no shell error";; esac
  eq "a bad archive_after_days value falls back to 14 days" "$(printf '%s\n' "$out" | grep -c "ARCHIVED $F") $(DD_NOW=$((T0+405*DAY)) c archive app 2>&1 | grep -c "ARCHIVED $F")" "0 1"
  lacks "a bad size_warn value falls back to 1 GB" "$out" "SIZE app"
  has "a bad auto_purge_days value means off" "$out" AUTO_PURGE_OFF
  mv "$d" "$d.purging"; rm -f "$d.purging/ARCHIVED_AT" "$d.purging/TICKET.md"      # a purge that stopped halfway
  has "the next purge removes a half-purged job at once" "$(c purge app --older-than 9999)" "PURGED $A"
  echo " project identity and snapshots"
  sec
  export DD_NOW=$T0; reset_world; mkdir -p "$SIM/nogit"; printf '#!/bin/sh\necho "fatal: detected dubious ownership" >&2\nexit 128\n' > "$SIM/nogit/git"; chmod +x "$SIM/nogit/git"
  has "where git refuses the folder, the marker files identify it" "$(PATH="$SIM/nogit:$PATH" c identify app "$PROJ" 2>&1)" MATCH
  mkdir -p "$SIM/other/app"; echo "another project" > "$SIM/other/app/README.md"
  PATH="$SIM/nogit:$PATH" c identify app "$SIM/other/app" >/dev/null 2>&1; eq "another folder with the same name is still refused" "$?" 3
  c task app start desktop-1 30 "edit the parser" >/dev/null; snap="$(c snapshot app "$PROJ" src/parser.py new.txt | sed -n 's/^SNAPSHOT //p')"
  has "the snapshot name is in the task record for a later session" "$(c task app show)" "snapshot: $snap"
  echo changed > "$PROJ/src/parser.py"; echo new > "$PROJ/new.txt"
  # A wrong restore would write src/parser.py and take away new.txt, so the check measures the whole folder.
  echo "theirs" > "$SIM/other/app/new.txt"; local o0; o0="$(dir_hash "$SIM/other/app")"
  c restore app "$snap" "$SIM/other/app" >/dev/null 2>&1; eq "restore into another folder is refused with exit 3" "$?" 3
  eq "the other folder is untouched" "$(dir_hash "$SIM/other/app")" "$o0"
  check "restore into the right folder works" c restore app "$snap" "$PROJ"; eq "the project equals its start" "$(tree_hash)" "$PRE"
  echo " a project with no git record"
  sec
  reset_world; rm -rf "$PROJ/.git" "$ROOT/projects/app"; c init app "$PROJ" >/dev/null
  job5 "$A" "MODIFY README.md r2" "MODIFY src/parser.py v2"; c apply app "$A" "$PROJ" --holder d >/dev/null
  check "finish works after a job changed every marker file" c finish app "$A" 0 APPLIED --holder d
  has "the next identity check passes on the new content" "$(c identify app "$PROJ")" "MATCH $PROJ"
  job5 "$B" "MODIFY README.md r3"; echo "user edit" > "$PROJ/README.md"; has "after the user's own edits the names still identify it" "$(c identify app "$PROJ")" "by file names"
  has "and the drift check still stops the stale job" "$(c apply app "$B" "$PROJ" --holder d 2>&1)" DRIFT
  mkdir -p "$SIM/other/app"; echo "another project" > "$SIM/other/app/README.md"
  c identify app "$SIM/other/app" >/dev/null 2>&1; eq "a folder with the same name and one shared file name is refused" "$?" 3
  mv "$PROJ" "$HOMEX/code/app-renamed"; c identify app "$HOMEX/code/app-renamed" >/dev/null 2>&1; eq "a renamed folder is refused until the user confirms" "$?" 3
  has "identify --rebind records the folder after the user's yes" "$(c identify app "$HOMEX/code/app-renamed" --rebind)" "rebound"
  has "then it matches" "$(c identify app "$HOMEX/code/app-renamed")" MATCH; mv "$HOMEX/code/app-renamed" "$PROJ"
  has "and the first name still matches too" "$(c identify app "$PROJ")" MATCH
  echo " folders that cannot keep file times, and a script with no execute bit"
  sec
  reset_world; job5 "$A" "MODIFY src/parser.py v2" "DELETE README.md"; mkdir -p "$SIM/cpshim"
  printf '#!/bin/sh\nfor a in "$@"; do [ "$a" = -p ] && { echo "cp: preserving times: Operation not permitted" >&2; exit 1; }; done\nexec %s "$@"\n' "$(command -v cp)" > "$SIM/cpshim/cp"; chmod +x "$SIM/cpshim/cp"
  has "apply works where cp -p fails" "$(PATH="$SIM/cpshim:$PATH" c apply app "$A" "$PROJ" --holder d 2>&1)" APPLIED_PENDING_TESTS
  has "rollback works there too" "$(PATH="$SIM/cpshim:$PATH" c rollback app "$A" "$PROJ" --holder d 2>&1)" ROLLED_BACK
  cp "$DDCTL" "$SIM/ddctl-noexec"; chmod -x "$SIM/ddctl-noexec"
  eq "bash runs a ddctl that has no execute bit" "$(DD_ROOT="$ROOT" bash "$SIM/ddctl-noexec" version)" "ddctl $(sed -n 's/^DDCTL_VERSION=//p' "$DDCTL")"
  eq "nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  unset DD_NOW
}
phase6(){
  echo "PHASE 6: secrets, protected names, stale work, dead ends, snapshots, preferences (ddctl 1.3.0), linked sessions (ddctl 1.4.0), scope (ddctl 1.5.0)"
  local A=20261124-1000-a B=20261124-1100-b d out snap old pf
  export DD_NOW=$T0
  echo " lesson 1: no secrets in a sealed job"
  # Each stand-in key is in two quoted parts, so this file holds no text that looks like a key (a push to a host with a
  # secret scan, such as GitHub, can stop at such text). The test builds the same strings when it runs.
  for bad in 'aws = AKIA''IOSFODNN7EXAMPLE' '-----BEGIN RSA PRIV''ATE KEY-----' 'token: ghp_''0123456789abcdefghijklmnopqrstuvwxyz' 'API_KEY = "abcd1234efgh5678ijkl"' "password: 'Zx9Qw3Er7Ty1Ui5Op'" "key=sk-proj$(printf 'x%.0s' $(seq 24))"; do
    reset_world; NOSEAL=1 job5 "$A" "NEW config.txt $bad"; out="$(c seal app "$A" 0 --holder cloud-w 2>&1)"
    has "seal refuses text like '$(printf '%s' "$bad" | cut -c1-22)...'" "$out" "looks like a key"; case "$out" in *"${bad#* }"*) bad "the message repeats the secret";; esac; done
  has "the message names the file and the line, not the text" "$out" "files/config.txt:1"
  eq "the refused job is not sealed" "$(c state app "$A")" IN_PROGRESS
  check "seal passes with --secrets-ok and a reason" c seal app "$A" 0 --holder cloud-w --secrets-ok "an example key from the vendor's manual"
  has "the reason is in the manifest for the reviewer" "$(cat "$ROOT/projects/app/jobs/$A/MANIFEST.txt")" "secrets-ok: an example key"
  has "the job is still accepted" "$(c accept app "$A")" ACCEPT
  for good in 'token = os.environ["API_TOKEN"]' 'password: "{{ vault.db_password }}"' 'the api key goes in the settings page' 'sk-short' 'see disk-usage-report-2026-11-24-final.md' 'class="task-list-item-checkbox-wrapper"'; do
    reset_world; NOSEAL=1 job5 "$A" "NEW config.txt $good"; check "seal allows '$(printf '%s' "$good" | cut -c1-30)'" c seal app "$A" 0 --holder cloud-w; done
  sec
  reset_world; NOSEAL=1 job5 "$A" "NEW a.txt x"; d="$ROOT/projects/app/jobs/$A"; { printf 'PK\003\004\000\000binary\000data\n'; echo "AKIA""IOSFODNN7EXAMPLE"; } > "$d/files/blob.bin"
  echo "NEW - $(h "$d/files/blob.bin") blob.bin" >> "$d/CHANGES.txt"; check "a binary file is not scanned" c seal app "$A" 0 --holder cloud-w
  echo " preferences: protected names and delete jobs"
  for bad in '.env' 'config/.env.production' 'keys/server.PEM' 'deploy/id_rsa' 'A/B/my.key'; do
    reset_world; NOSEAL=1 job5 "$A" "NEW $bad x"; has "a job cannot touch '$bad'" "$(c seal app "$A" 0 --holder cloud-w 2>&1)" "protected name"; done
  sec
  reset_world; NOSEAL=1 job5 "$A" "NEW environment.md x" "NEW keynote.txt y"; check "near names such as environment.md are allowed" c seal app "$A" 0 --holder cloud-w
  sec
  reset_world; echo "protected: none" >> "$ROOT/PREFERENCES.md"; sed -i '/^protected: \.env/d' "$ROOT/PREFERENCES.md"; NOSEAL=1 job5 "$A" "NEW .env.example x"
  check "protected: none turns the rule off" c seal app "$A" 0 --holder cloud-w
  sec
  reset_world; printf 'protected: *.lock secrets\n' > "$ROOT/PREFERENCES.md"; NOSEAL=1 job5 "$A" "NEW secrets/a.txt x"
  has "your own names work, for folders too" "$(c seal app "$A" 0 --holder cloud-w 2>&1)" "protected name"
  sec
  reset_world; job5 "$A" "DELETE README.md"; printf 'project_deletes: never\n' > "$ROOT/PREFERENCES.md"
  has "project_deletes: never stops a sealed delete job at apply, with the reason" "$(c apply app "$A" "$PROJ" --holder d 2>&1)" "delete jobs are off"
  check "the file is still there" test -f "$PROJ/README.md"
  NOSEAL=1 job5 "$B" "DELETE README.md"; has "and a new delete job cannot be sealed" "$(c seal app "$B" 0 --holder cloud-w 2>&1)" "delete jobs are off"
  echo " lesson 2: the index says how stale open work is"
  sec
  reset_world; job5 "$A" "MODIFY src/parser.py v2"; c task app start cloud-a 30 "t" >/dev/null; c task app handoff "desktop: apply $A" --holder cloud-a >/dev/null
  case "$(DD_NOW=$((T0+2*DAY)) c index)" in *STALE*) bad "work idle for 2 days is not STALE";; *) ok "work idle for 2 days is not STALE";; esac
  has "work idle for 4 days is STALE, with its age" "$(DD_NOW=$((T0+4*DAY)) c index)" "STALE app: $A=4d task=4d"
  printf 'stale_days: 10\n' > "$ROOT/PREFERENCES.md"; case "$(DD_NOW=$((T0+4*DAY)) c index)" in *STALE*) bad "stale_days sets the limit";; *) ok "stale_days sets the limit";; esac
  rm "$ROOT/PREFERENCES.md"; DD_NOW=$((T0+4*DAY)) c claim app "$A" desktop-1 30 >/dev/null 2>&1; DD_NOW=$((T0+4*DAY)) c task app take desktop-1 30 >/dev/null
  case "$(DD_NOW=$((T0+4*DAY)) c index)" in *STALE*) bad "work that a session holds now is not STALE";; *) ok "work that a session holds now is not STALE";; esac
  echo " lessons 3 and 4: dead ends, and a next step that can start cold"
  sec
  reset_world; c task app start cloud-a 30 "speed up the parser" >/dev/null
  check "a dead end is recorded" c task app ruled-out "regex rewrite: 3 tests fail on nested quotes" --holder cloud-a
  c task app ruled-out "cache by file name: wrong for renamed files" --holder cloud-a >/dev/null
  c task app ruled-out "x" --holder other >/dev/null 2>&1; eq "another session cannot add to it" "$?" 4
  out="$(c task app next "now profile" --holder cloud-a 2>&1)"; has "a vague next step gets a note" "$out" "name the file and the command"
  out="$(c task app next "run python -m cProfile src/parser.py and read the top 5 lines" --holder cloud-a 2>&1)"; case "$out" in *note*) bad "a concrete next step gets no note";; *) ok "a concrete next step gets no note";; esac
  has "the index tells a new session that dead ends are on record" "$(DD_NOW=$((T0+3600)) c index)" "| ruled out: 2"
  out="$(DD_NOW=$((T0+3600)) c task app take desktop-b 30)"; has "take prints the next step" "$out" "cProfile"; has "take prints the dead ends" "$out" "ruled-out: regex rewrite"
  has "show lists them" "$(DD_NOW=$((T0+3600)) c task app show)" "ruled-out: cache by file name"
  DD_NOW=$((T0+3600)) c task app done --holder desktop-b >/dev/null; c task app start desktop-c 30 "a new task" >/dev/null
  case "$(c task app show)" in *ruled-out*) bad "a new task starts with no dead ends";; *) ok "a new task starts with no dead ends";; esac
  echo " snapshots are purged too, but not the snapshot of unfinished work"
  sec
  reset_world; c task app start desktop-1 30 "edit" >/dev/null; old="$(c snapshot app "$PROJ" README.md | sed -n 's/^SNAPSHOT //p')"; c task app done --holder desktop-1 >/dev/null
  export DD_NOW=$((T0+100*DAY)); c task app start desktop-2 30 "edit again" >/dev/null; snap="$(c snapshot app "$PROJ" README.md | sed -n 's/^SNAPSHOT //p')"
  printf 'size_warn: 1KB\nenable_auto_purge: enable\nauto_purge_days: 90\n' > "$ROOT/PREFERENCES.md"; export DD_NOW=$((T0+200*DAY))
  has "the index counts the old snapshot" "$(c index)" "1 archived jobs or snapshots"
  out="$(c purge app --auto --dry-run)"; has "the dry run lists the old snapshot" "$out" "WOULD_PURGE snapshot $old"
  out="$(c purge app --all)"; has "purge removes the old snapshot" "$out" "PURGED snapshot $old"
  check "the snapshot of the unfinished task stays, even with --all" test -f "$ROOT/projects/app/snapshots/$snap/SNAPSHOT.txt"
  c task app done --holder desktop-2 >/dev/null 2>&1 || c task app done >/dev/null; has "after the task is done, purge removes it" "$(c purge app --older-than 90)" "PURGED snapshot $snap"
  ln -s "$HOMEX" "$ROOT/projects/app/snapshots/1-1"; c purge app --all >/dev/null; check "a symlink in snapshots/ is never followed" test -f "$HOMEX/IMPORTANT.txt"
  echo " the preferences file"
  sec
  export DD_NOW=$T0; reset_world; pf="$ROOT/PREFERENCES.md"
  for k in plan fable mode max_workers resume_prompt checkpoint_minutes agent_max_idle_timeout agent_max_running_timeout stale_days project_deletes linked_apply protected archive_after_days size_warn enable_auto_purge auto_purge_days; do
    check "a new file has '$k'" grep -q "^$k:" "$pf"; done
  printf '# mine\r\nplan: max20\r\nmode: eco' > "$pf"; out="$(c init-root "$ROOT")"
  has "init-root adds the lines that an older file lacks" "$out" "ADDED stale_days"; if printf '%s\n' "$out" | grep -qx 'ADDED plan\|ADDED mode'; then bad "it does not report a line that is there as ADDED"; else ok "it does not report a line that is there as ADDED"; fi
  eq "your values are kept" "$(c prefs | sed -n 's/^plan: //p') $(c prefs | sed -n 's/^mode: //p')" "max20 eco"
  eq "the file has each key one time" "$(grep -c '^mode:' "$pf")$(grep -c '^stale_days:' "$pf")" 11
  eq "a second run adds nothing" "$(c init-root "$ROOT" | grep -c ADDED)" 0
  eq "prefs prints the value in use for all 29" "$(c prefs | wc -l | tr -d ' ')" 29
  has "prefs shows a default" "$(c prefs)" "protected: .env* *.pem *.key *.p12"
  echo " upgrade of an older preferences file (ddctl 1.7.0)"
  printf 'plan: ultra\nprotected: .env* *.pem *.key id_rsa* id_ed25519*   # old comment\nauto_purge_days: off   # old\n' > "$pf"; out="$(c init-root "$ROOT")"
  has "auto_purge_days: off becomes enable_auto_purge: ask" "$out" "CHANGED auto_purge_days"
  eq "the new pair is in the file" "$(c prefs | grep -E '^(enable_auto_purge|auto_purge_days):' | tr '\n' ' ')" "enable_auto_purge: ask auto_purge_days: 90 "
  has "the old default protected list becomes the longer one" "$out" "CHANGED protected"
  has "the new list is in use" "$(c prefs)" "*.p12 *.pfx"
  eq "the file has each key one time" "$(grep -c '^auto_purge_days:' "$pf")$(grep -c '^enable_auto_purge:' "$pf")$(grep -c '^protected:' "$pf")" 111
  eq "your other values are kept" "$(c prefs | sed -n 's/^plan: //p')" ultra
  printf 'protected: *.secret\nauto_purge_days: 60\n' > "$pf"; out="$(c init-root "$ROOT")"
  has "a number in auto_purge_days becomes enable_auto_purge: enable" "$(c prefs)" "enable_auto_purge: enable"
  eq "the number is kept" "$(c prefs | sed -n 's/^auto_purge_days: //p')" 60
  eq "a list that the user changed is kept" "$(c prefs | sed -n 's/^protected: //p')" "*.secret"
  eq "a second run changes nothing" "$(c init-root "$ROOT" | grep -c 'ADDED\|CHANGED\|UPDATED')" 0
  printf 'mode: fast   # eco, normal, fast\nmax_workers: 6\n' > "$pf"; out="$(c init-root "$ROOT")"
  eq "an old ddctl comment is taken off the value line" "$(grep '^mode:' "$pf")" "mode: fast"
  has "the help of this version is above the line" "$(grep -B 1 '^mode:' "$pf" | head -n 1)" "## Default: eco. Example: mode: normal"
  eq "the values stay" "$(c prefs | sed -n 's/^mode: //p') $(c prefs | sed -n 's/^max_workers: //p')" "fast 6"
  has "init-root says so" "$out" "UPDATED the help text"
  sec
  reset_world; pf="$ROOT/PREFERENCES.md"
  job5 "$A" "NEW .npmrc x"; out="$(c seal app "$A" 0 --holder cloud-w 2>&1)"; has "the new default list protects .npmrc" "$out" "protected name"
  job5 "$B" "NEW certs/test.P12 x"; out="$(c seal app "$B" 0 --holder cloud-w 2>&1)"; has "the new default list protects a .p12 file in any letter case" "$out" "protected name"
  check "a new file has 'linked_apply'" grep -q "^linked_apply:" "$pf"
  echo " linked sessions: a cloud session with a shell on the computer (ddctl 1.4.0)"
  sec
  reset_world; job5 "$A" "NEW linked.txt one"
  refuse "a cloud- holder cannot apply" c apply app "$A" "$PROJ" --holder cloud-9
  check "the refused apply changed nothing" test ! -e "$PROJ/linked.txt"
  printf 'linked_apply: never\n' > "$ROOT/PREFERENCES.md"
  refuse "linked_apply: never stops a linked- holder" c apply app "$A" "$PROJ" --holder linked-9
  out="$(c apply app "$A" "$PROJ" --holder desktop-9)"; has "linked_apply: never does not stop a desktop- holder" "$out" APPLIED_PENDING_TESTS
  c finish app "$A" 0 APPLIED ok --holder desktop-9 >/dev/null
  printf 'linked_apply: ask\n' > "$ROOT/PREFERENCES.md"; job5 "$B" "NEW linked2.txt two"
  out="$(c apply app "$B" "$PROJ" --holder linked-9)"; has "with ask or auto, a linked- holder applies" "$out" APPLIED_PENDING_TESTS
  has "a linked- holder finishes its job" "$(c finish app "$B" 0 APPLIED ok --holder linked-9)" "FINISHED"
  echo " parallel workers by mode, max_workers (the lower number wins since ddctl 1.15.0)"
  sec
  reset_world; pf="$ROOT/PREFERENCES.md"
  has "eco has no parallel workers" "$(c workers eco)" "workers=0 mode=eco"
  has "normal has 4" "$(c workers normal)" "workers=4 mode=normal"
  has "fast wants 8, over max_workers 4: max_workers wins" "$(c workers fast)" "workers=4 mode=fast: max_workers 4 wins over the mode's 8"
  printf 'max_workers: 4\nexceed_max_workers: mode_override\n' > "$pf"; has "an old exceed_max_workers line has no effect: max_workers wins" "$(c workers fast)" "workers=4 mode=fast: max_workers 4 wins"
  printf 'max_workers: 2\n' > "$pf"; has "max_workers caps normal too" "$(c workers normal)" "workers=2 mode=normal"
  printf 'max_workers: 10\n' > "$pf"; has "a mode under max_workers needs no question" "$(c workers fast)" "workers=8 mode=fast"
  has "the worker number of a mode is a ceiling, with no setting for it" "$(c workers normal)" "type=cognitive_mode"
  printf 'agent_max_idle_timeout: 3600\n' > "$pf"; out="$(c workers normal)"
  has "cognitive_mode makes the number a ceiling" "$out" "use only the workers that pay off, up to this number"
  has "the wait limit of a worker is the idle limit" "$out" "wait limit 3600 seconds (agent_max_idle_timeout"
  printf 'agent_max_idle_timeout: 630\n' > "$pf"
  has "a shorter agent_max_idle_timeout caps the worker wait" "$(c workers normal)" "wait limit 630 seconds (agent_max_idle_timeout"
  printf 'mode: fast\n' > "$pf"; has "with no argument, the mode in the file counts" "$(c workers)" "mode=fast"
  refuse "auto is not a worker count: name the mode that auto picked" c workers auto
  refuse "an unknown mode is refused" c workers turbo
  sec
  reset_world; export DD_NOW=$T0; for n in 1 2 3 4 5 6; do c ticket app "20261124-160$n-other" >/dev/null; c claim app "20261124-160$n-other" "cloud-other$n" 30 >/dev/null; done
  eq "6 jobs of other chat sessions are in progress, and they do not use up the limit" "$(c index | tr ' ' '\n' | grep -c '=IN_PROGRESS$') $(c workers normal | cut -d' ' -f1)" "6 workers=4"
  has "workers says that the limit is for one chat session" "$(c workers normal)" "scope=one chat session: the workers of other chat sessions do not count"
  echo " snapshots: a task keeps its first restore point (ddctl 1.7.0)"
  sec
  reset_world; export DD_NOW=$T0
  c task app start desktop-1 30 "edit the parser" >/dev/null; first="$(c snapshot app "$PROJ" src/parser.py | sed -n 's/^SNAPSHOT //p')"
  eq "the first snapshot goes into the task" "$(c task app show | sed -n 's/^snapshot: //p')" "$first"
  out="$(c snapshot app "$PROJ" README.md 2>&1)"; has "a second snapshot leaves the first one in the task" "$out" "the task keeps its first snapshot $first"
  eq "the task still names the first snapshot" "$(c task app show | sed -n 's/^snapshot: //p')" "$first"
  export DD_NOW=$((T0+3600)); third="$(c snapshot app "$PROJ" README.md 2>/dev/null | sed -n 's/^SNAPSHOT //p')"
  eq "a snapshot after the lease ran out does not touch the interrupted task" "$(c task app show | sed -n 's/^snapshot: //p')" "$first"
  check "that snapshot still exists on its own" test -f "$ROOT/projects/app/snapshots/$third/SNAPSHOT.txt"
  unset DD_NOW
  echo " scope: a session reads only the records of its own project (ddctl 1.5.0)"
  sec
  reset_world; mkdir -p "$HOMEX/code/diary"; echo "# Diary" > "$HOMEX/code/diary/README.md"; c init diary "$HOMEX/code/diary" >/dev/null
  c task diary start desktop-1 30 "SECRET-TASK-TEXT about my diary" >/dev/null; c task diary next "SECRET-NEXT-STEP" --holder desktop-1 >/dev/null
  c task diary handoff "SECRET-HANDOFF-NOTE" --holder desktop-1 >/dev/null
  c task app start desktop-2 30 "fix the parser" >/dev/null; c task app pause "lunch" --holder desktop-2 >/dev/null
  out="$(c index app)"; has "index app shows the app task" "$out" "PAUSED_TASK app"
  lacks "index app shows nothing of the diary project" "$out" "diary"
  out="$(c index diary)"; has "index diary shows its own handoff" "$out" "HANDOFF_TASK diary"
  lacks "index diary shows nothing of the app project" "$out" "parser"
  out="$(c index --names)"; has "index --names lists the diary project and its kind of work" "$out" "PROJECT diary: HANDOFF_TASK"
  has "index --names lists the app project" "$out" "PROJECT app: PAUSED_TASK"
  lacks "index --names shows no task text" "$out" "SECRET"
  lacks "index --names shows no next step" "$out" "parser"
  eq "index of a project with no records prints nothing" "$(c index newproj; echo "rc=$?")" "rc=0"
  refuse "index refuses a bad project id" c index "../x"
  refuse "index refuses a second argument" c index app diary
  out="$(c index)"; has "index with no argument still lists all projects (digest)" "$out" "HANDOFF_TASK diary"
  echo " speed: the list of superseded jobs is read once"
  sec
  reset_world; for d in $(seq 10 39); do c ticket app "20261124-12$d-n" >/dev/null; done; SUP=20261124-1210-n job5 "$B" "NEW n.txt x"
  eq "index still hides a superseded job among 31" "$(c index | tr ' ' '\n' | grep -c '=')" 30
  eq "nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  unset DD_NOW
}
phase7(){
  echo "PHASE 7: test guard, time limits, yield, self-documenting settings (ddctl 1.8.0)"
  local A=20261127-1000-a B=20261127-1100-b C=20261127-1200-c d out rc pf t k o
  echo " a test file is never deleted without the user's yes"
  sec
  reset_world; export DD_NOW=$T0; mkdir -p "$PROJ/tests" "$PROJ/src/__tests__"
  for k in tests/test_parser.py test_cli.py src/parser_test.go src/app.test.js src/app.spec.ts src/ParserTest.java src/__tests__/a.js conftest.py; do echo "t" > "$PROJ/$k"; done
  for k in latest.txt contest.py attestation.md; do echo "n" > "$PROJ/$k"; done
  git -C "$PROJ" add -A; git -C "$PROJ" -c user.email=t@t -c user.name=t commit -qm tests
  local n=0
  for k in tests/test_parser.py test_cli.py src/parser_test.go src/app.test.js src/app.spec.ts src/ParserTest.java src/__tests__/a.js conftest.py; do
    n=$((n+1)); NOSEAL=1 job5 "20261127-1300-t$n" "DELETE $k"; out="$(c seal app "20261127-1300-t$n" 0 --holder cloud-w 2>&1)"; rc=$?
    eq "a job that deletes $k is not sealed" "$rc" 2; has "the refusal says why ($k)" "$out" "the job deletes a test file: $k"; done
  n=0; for k in latest.txt contest.py attestation.md; do n=$((n+1)); NOSEAL=1 job5 "20261127-1400-n$n" "DELETE $k"
    has "a file that only looks like a test name ($k) can be deleted" "$(c seal app "20261127-1400-n$n" 0 --holder cloud-w 2>&1)" "SEALED"; done
  c ticket app "$A" --goal "remove the old parser test, as the user asked" --scope tests --done true --venue desktop --issuer cloud-x --allow-test-delete tests/test_parser.py >/dev/null
  d="$ROOT/projects/app/jobs/$A"; c claim app "$A" cloud-w 30 >/dev/null; echo "DELETE $(h "$PROJ/tests/test_parser.py") - tests/test_parser.py" > "$d/CHANGES.txt"; echo "# p" > "$d/PROPOSAL.md"
  has "with --allow-test-delete for that file, the job seals" "$(c seal app "$A" 0 --holder cloud-w 2>&1)" "SEALED $A EXIT 0"
  has "the user's yes is in the log" "$(cat "$ROOT/projects/app/LOG.md")" "TEST_DELETE_ALLOWED $A tests/test_parser.py"
  out="$(c apply app "$A" "$PROJ" --holder desktop-1 2>&1)"; has "the approved job applies" "$out" APPLIED_PENDING_TESTS
  check "the deleted test is kept in the job folder" test -f "$d/removed/tests/test_parser.py"
  c finish app "$A" 0 APPLIED ok --holder desktop-1 >/dev/null
  c ticket app "$B" --goal g --scope tests --done true --venue desktop --issuer cloud-x --allow-test-delete tests/other_test.py >/dev/null
  d="$ROOT/projects/app/jobs/$B"; c claim app "$B" cloud-w 30 >/dev/null; echo "DELETE $(h "$PROJ/test_cli.py") - test_cli.py" > "$d/CHANGES.txt"; echo "# p" > "$d/PROPOSAL.md"
  has "a yes for one test file does not cover another" "$(c seal app "$B" 0 --holder cloud-w 2>&1)" "the job deletes a test file: test_cli.py"
  printf 'EXIT 0 nonce=%s\n' "$(sed -n 's/^Nonce: //p' "$d/TICKET.md")" > "$d/MANIFEST.txt"
  has "a forged seal cannot carry a test delete past accept" "$(c accept app "$B")" "REJECT $B"
  job5 "$C" "MODIFY src/app.test.js changed"; out="$(c apply app "$C" "$PROJ" --holder desktop-1 2>&1)"
  has "a changed test file is named for the review" "$out" "this job changes test files: src/app.test.js"
  c finish app "$C" 0 APPLIED ok --holder desktop-1 >/dev/null
  out="$(c apply app 20261127-1400-n1 "$PROJ" --holder desktop-1 2>&1)"; lacks "a job with no test files gets no note" "$out" "changes test files"
  echo " agent time limits, in seconds"
  sec
  reset_world; pf="$ROOT/PREFERENCES.md"; export DD_NOW=$T0
  sed -i 's/^agent_max_idle_timeout:.*/agent_max_idle_timeout: 630/; s/^agent_max_running_timeout:.*/agent_max_running_timeout: 3180/' "$pf"
  c ticket app "$A" --goal g --scope s --done true --venue cloud --issuer cloud-x >/dev/null; c claim app "$A" cloud-w 30 >/dev/null
  out="$(DD_NOW=$((T0+60)) c timer app "$A" --holder cloud-w)"; has "early in a run: GO" "$out" "GO"; has "the limits are in seconds: 53m00s" "$out" "run=1m00s/53m00s idle=0m00s/10m30s"
  out="$(DD_NOW=$((T0+2800)) c timer app "$A" --holder cloud-w)"; has "380 s before the limit: still GO" "$out" ": GO"
  out="$(DD_NOW=$((T0+2900)) c timer app "$A" --holder cloud-w)"; has "280 s before the limit: LAST_STEP" "$out" "LAST_STEP"
  # The floor of the LAST_STEP window. With a 1200 s cap, 10% is 120 s, but one device_bash call can last 180 s and
  # a wrap-up needs time too, so LAST_STEP starts 240 s before the cap.
  # The line agent_last_step_margin is taken out of the file, so that ddctl uses its own default of 240 s.
  sed -i 's/^agent_max_running_timeout:.*/agent_max_running_timeout: 1200/; /^agent_last_step_margin:/d' "$pf"
  out="$(DD_NOW=$((T0+950)) c timer app "$A" --holder cloud-w)"; has "with a 1200 s cap, 250 s before it: still GO" "$out" ": GO"
  out="$(DD_NOW=$((T0+1000)) c timer app "$A" --holder cloud-w)"; has "with a 1200 s cap, 200 s before it: LAST_STEP, because one call can last 180 s" "$out" "LAST_STEP"
  sed -i 's/^agent_max_running_timeout:.*/agent_max_running_timeout: 3180/' "$pf"
  DD_NOW=$((T0+1500)) c claim app "$A" cloud-w 60 >/dev/null
  out="$(DD_NOW=$((T0+3179)) c timer app "$A" --holder cloud-w)"; rc=$?; eq "one second before the limit, the exit code is 0" "$rc" 0
  out="$(DD_NOW=$((T0+3180)) c timer app "$A" --holder cloud-w)"; rc=$?
  eq "at 3180 s the exit code is 7" "$rc" 7; has "at the running limit: WRAP_UP" "$out" "WRAP_UP job $A run=53m00s/53m00s"
  has "a renew does not restart the run" "$out" "running limit"
  DD_NOW=$((T0+5200)) c claim app "$A" cloud-w 30 >/dev/null   # the 60-minute claim at T0+1500 ran out at T0+5100
  has "a claim after the lease ran out starts a new run" "$(DD_NOW=$((T0+5260)) c timer app "$A" --holder cloud-w)" "run=1m00s/"
  DD_NOW=$((T0+7100)) c claim app "$A" cloud-v 30 >/dev/null   # the lease of cloud-w ran out at T0+7000, with no release
  has "a new agent starts a new run" "$(DD_NOW=$((T0+7160)) c timer app "$A")" "run=1m00s/"
  has "an agent that lost the job to another agent has no run" "$(DD_NOW=$((T0+7160)) c timer app "$A" --holder cloud-w)" "cloud-w has no run on it now"
  DD_NOW=$((T0+7200)) c release app "$A" --holder cloud-v >/dev/null; DD_NOW=$((T0+7200)) c claim app "$A" desktop-d 300 >/dev/null
  out="$(DD_NOW=$((T0+20000)) c timer app "$A" --holder desktop-d)"; rc=$?
  eq "a desktop session never gets exit 7" "$rc" 0; has "it says why" "$out" "the time limits do not apply"
  DD_NOW=$((T0+20000)) c release app "$A" >/dev/null; t=$((T0+30000)); DD_NOW=$t c claim app "$A" cloud-w 60 >/dev/null
  has "wait starts the idle clock" "$(DD_NOW=$((t+100)) c wait app "$A" "the worker of job B" --holder cloud-w)" "WAITING job $A"
  out="$(DD_NOW=$((t+729)) c timer app "$A" --holder cloud-w)"; rc=$?; eq "629 s of waiting: exit 0" "$rc" 0; has "idle time shows" "$out" "idle=10m29s/10m30s"
  DD_NOW=$((t+400)) c claim app "$A" cloud-w 60 >/dev/null
  out="$(DD_NOW=$((t+730)) c timer app "$A" --holder cloud-w)"; rc=$?
  eq "630 s of waiting: exit 7" "$rc" 7; has "at the idle limit: WRAP_UP, and a renew does not end the wait" "$out" "the idle limit (agent_max_idle_timeout) is reached"
  DD_NOW=$((t+740)) c progress app "$A" "the worker is done" --holder cloud-w
  has "a step ends the wait" "$(DD_NOW=$((t+745)) c timer app "$A" --holder cloud-w)" "idle=0m00s/"
  out="$(DD_NOW=$((t+750)) c wait app "$A" "x" --holder cloud-z 2>&1)"; rc=$?; eq "only the holder can start a wait" "$rc" 4
  c task app start cloud-c 60 "build the parser" >/dev/null
  has "the task has a timer too" "$(DD_NOW=$((T0+120)) c timer app --holder cloud-c)" "TIMER the task run=2m00s/53m00s"
  sed -i 's/^agent_max_running_timeout:.*/agent_max_running_timeout: 10m30s/' "$pf"
  out="$(DD_NOW=$((T0+120)) c timer app --holder cloud-c 2>&1)"; has "a value that is not seconds gives a note" "$out" "is not a whole number of seconds"; has "and the default, 3600 s" "$out" "/1h00m00s"
  sed -i 's/^agent_max_running_timeout:.*/agent_max_running_timeout: 59/' "$pf"
  has "59 s is under the 60 s minimum: the default" "$(DD_NOW=$((T0+120)) c timer app --holder cloud-c 2>&1)" "/1h00m00s"
  echo " yield: a planned stop with a handoff package"
  sec
  reset_world; export DD_NOW=$T0
  for k in "$A" "$B" "$C"; do c ticket app "$k" --goal g --scope s --done true --venue cloud --issuer cloud-x >/dev/null; done
  c claim app "$A" cloud-w 30 >/dev/null; d="$ROOT/projects/app/jobs/$A"; mkdir -p "$d/files"; echo half > "$d/files/half.txt"
  has "yield records the next step" "$(c yield app "$A" "write CHANGES.txt for files/half.txt, then seal" --holder cloud-w)" "YIELDED $A"
  eq "a yielded job is YIELDED, not INTERRUPTED" "$(c state app "$A")" YIELDED
  out="$(c index app)"; has "index names the next step" "$out" "YIELDED_JOB app $A: next: write CHANGES.txt"; lacks "index does not call it interrupted" "$out" "$A=INTERRUPTED"
  DD_NOW=$((T0+60)) c claim app "$A" cloud-v 30 >/dev/null; eq "a new agent takes it: IN_PROGRESS" "$(DD_NOW=$((T0+60)) c state app "$A")" IN_PROGRESS
  eq "if that agent stops without a yield, the job is INTERRUPTED" "$(DD_NOW=$((T0+60+1801)) c state app "$A")" INTERRUPTED
  export DD_NOW=$((T0+4000)); c claim app "$A" cloud-v 30 >/dev/null
  c yield app "$A" "seal after job B" --after-job "$B" --wait-for "the result of job B" --holder cloud-v >/dev/null
  eq "a yield that waits for an unsealed job is WAITING" "$(c state app "$A")" WAITING
  has "index says what is not met" "$(c index app)" "not met: job $B has no seal yet"
  out="$(c claim app "$A" cloud-u 30 2>&1)"; rc=$?; eq "a claim before the prerequisite is met is refused" "$rc" 2
  has "--force takes it anyway" "$(c claim app "$A" cloud-u 30 --force --reason "the test takes it")" "CLAIMED"
  c yield app "$A" "seal after job B" --after-job "$B" --holder cloud-u >/dev/null
  c claim app "$B" cloud-b 30 >/dev/null; d="$ROOT/projects/app/jobs/$B"; mkdir -p "$d/files"; echo b > "$d/files/b.txt"
  echo "NEW - $(h "$d/files/b.txt") b.txt" > "$d/CHANGES.txt"; echo "# p" > "$d/PROPOSAL.md"; c seal app "$B" 0 --holder cloud-b >/dev/null
  eq "when job B has a seal, job A is YIELDED" "$(c state app "$A")" YIELDED
  has "now the claim works" "$(c claim app "$A" cloud-u 30)" "CLAIMED"
  d="$ROOT/projects/app/jobs/$A"; echo "NEW - $(h "$d/files/half.txt") half.txt" > "$d/CHANGES.txt"; echo "# p" > "$d/PROPOSAL.md"
  c seal app "$A" 0 --holder cloud-u >/dev/null; lacks "the YIELD record is not part of the seal" "$(cat "$d/MANIFEST.txt")" "  YIELD"
  has "the job that yielded is accepted" "$(c accept app "$A")" "ACCEPT $A"
  c claim app "$C" cloud-w 30 >/dev/null; c yield app "$C" "go on" --after-time +30m --holder cloud-w >/dev/null
  eq "a yield with --after-time waits until then" "$(c state app "$C")" WAITING
  eq "after that time it is YIELDED" "$(DD_NOW=$((DD_NOW+1801)) c state app "$C")" YIELDED
  c claim app "$C" cloud-w 30 --force --reason "the test takes it" >/dev/null; c yield app "$C" "go on" --wait-for "the user's answer about the logo" --holder cloud-w >/dev/null
  eq "a wait that ddctl cannot check is WAITING" "$(c state app "$C")" WAITING
  has "index says so" "$(c index app)" "ddctl cannot check this wait"
  has "such a job can be claimed: the agent checks the wait" "$(c claim app "$C" cloud-w 30)" "CLAIMED"
  refuse "a job cannot wait for itself" c yield app "$C" x --after-job "$C" --holder cloud-w
  refuse "a job cannot wait for a job that does not exist" c yield app "$C" x --after-job 20261127-0000-none --holder cloud-w
  refuse "another session cannot yield a held job" c yield app "$C" x --holder cloud-z
  refuse "a sealed job cannot yield" c yield app "$B" x --holder cloud-b
  export DD_NOW=$((DD_NOW+3600))   # the lease on job C has run out, so only the --holder rule can refuse
  refuse "yield needs --holder" c yield app "$C" x
  echo " yield of the task"
  c task app start cloud-c 60 "build the parser" >/dev/null
  has "task yield" "$(c task app yield "open job $C and continue" --holder cloud-c)" "TASK YIELDED"
  out="$(c index app)"; has "index has YIELDED_TASK" "$out" "YIELDED_TASK app: build the parser | next: open job $C"; lacks "not INTERRUPTED_TASK" "$out" "INTERRUPTED_TASK"
  has "take works at once" "$(c task app take cloud-d 60)" "TASK TAKEN"
  c task app yield "apply after job C" --after-job "$C" --holder cloud-d >/dev/null
  has "a waiting task is WAITING_TASK" "$(c index app)" "WAITING_TASK app: build the parser"
  refuse "take is refused while it waits" c task app take cloud-e 60
  has "take --force works" "$(c task app take cloud-e 60 --force)" "TASK TAKEN"
  echo " the settings file explains itself and keeps your lines"
  sec
  reset_world; pf="$ROOT/PREFERENCES.md"
  has "the file starts with how to edit it" "$(head -n 5 "$pf")" "HOW TO EDIT THIS FILE BY HAND"
  for k in plan fable mode max_workers resume_prompt checkpoint_minutes agent_max_idle_timeout agent_max_running_timeout stale_days project_deletes linked_apply protected archive_after_days size_warn enable_auto_purge auto_purge_days; do
    o="$(awk -v k="$k" '/^## /{b=b $0 "\n"; next} $0 ~ "^" k ":" {print b; exit} {b=""}' "$pf")"
    has "the help of $k says what it does" "$o" "## What it does:"; has "the help of $k gives the default" "$o" "Default:"; done
  for k in max_workers checkpoint_minutes agent_max_idle_timeout agent_max_running_timeout stale_days archive_after_days size_warn auto_purge_days; do
    o="$(awk -v k="$k" '/^## /{b=b $0 "\n"; next} $0 ~ "^" k ":" {print b; exit} {b=""}' "$pf")"; has "the help of $k names its unit" "$o" "Unit:"; done
  o="$(awk '/^## /{b=b $0 "\n"; next} /^agent_max_idle_timeout:/{print b; exit} {b=""}' "$pf")"; has "the idle timeout is in seconds" "$o" "Unit: seconds"
  for o in "fable never ask auto" "mode eco normal fast auto" "resume_prompt on off" "project_deletes ask never" "linked_apply ask auto never" "enable_auto_purge enable disable ask"; do
    k="${o%% *}"; t="$(awk -v k="$k" '/^## /{b=b $0 "\n"; next} $0 ~ "^" k ":" {print b; exit} {b=""}' "$pf")"
    for n in ${o#* }; do has "the help of $k explains the option $n" "$t" "##   $n: "; done; done
  { echo "# my note at the top"; echo; echo "plan: ultra"; echo "# why I use fast"; echo "mode: fast   # until Friday"; echo "## my edit of the help"; echo "max_workers: 6"; echo "stale_days: 3   # open work with no step for this many days is marked STALE in the index"; echo "# my note at the end"; } > "$pf"
  out="$(c init-root "$ROOT")"
  has "the new settings are added" "$out" "ADDED agent_max_idle_timeout"
  for o in "# my note at the top" "# why I use fast" "mode: fast   # until Friday" "# my note at the end" "plan: ultra" "max_workers: 6"; do check "your line stays: $o" grep -qxF -- "$o" "$pf"; done
  eq "your comment stays directly above its setting" "$(grep -B 1 '^mode:' "$pf" | head -n 1)" "# why I use fast"
  check "a ## line is ddctl's: your edit there goes" test -z "$(grep -x '## my edit of the help' "$pf")"
  eq "an old ddctl comment on a value line goes" "$(grep '^stale_days:' "$pf")" "stale_days: 3"
  o="$(grep -E '^[a-z_]+:' "$pf" | sed 's/:.*//' | tr '\n' ' ')"
  has "a missing setting goes after the one before it in the list" "$o" "plan fable opus_effort mode max_workers resume_prompt"
  has "the new settings sit after checkpoint_minutes" "$o" "checkpoint_minutes agent_max_idle_timeout agent_max_running_timeout stale_days"
  cp "$pf" "$SIM/p1"; out="$(c init-root "$ROOT")"; check "a second run changes nothing" cmp -s "$pf" "$SIM/p1"; lacks "and says nothing changed" "$out" "UPDATED"
  sed -i 's/^agent_max_idle_timeout:.*/agent_max_idle_timeout: 10m30s/' "$pf"; printf '\nmdoe: eco\nmode: eco\n  stale_days: 9\n' >> "$pf"
  out="$(c prefs --check)"; rc=$?; eq "prefs --check fails on a bad file" "$rc" 1
  has "it finds a value that is not seconds" "$out" "is not a whole number of seconds"; has "it finds a misspelled name" "$out" "no setting named mdoe"
  has "it finds a setting that is in the file two times" "$out" "TWICE"; has "it finds a line that ddctl cannot read" "$out" "UNREAD"
  has "index tells the session" "$(c index app)" "PREFS: "
  c init-root "$ROOT" >/dev/null; has "init-root puts a NOTE above a bad line" "$(grep -B 1 '^mdoe:' "$pf" | head -n 1)" "## NOTE: ddctl has no setting named mdoe"
  sed -i '/^mdoe:/d; /^mode: eco/d; /^  stale_days/d; /^## NOTE/d' "$pf"; sed -i 's/^agent_max_idle_timeout:.*/agent_max_idle_timeout: 630/' "$pf"
  out="$(c prefs --check)"; rc=$?; eq "prefs --check passes on a good file" "$rc" 0; has "it says OK" "$out" "OK: ddctl can read every setting line"
  lacks "index has no PREFS line for a good file" "$(c index app)" "PREFS"
  eq "prefs shows your value in seconds" "$(c prefs | sed -n 's/^agent_max_idle_timeout: //p')" 630
  echo " real-world results: one file for each chat"
  sec
  reset_world; local rf="$ROOT/real-world-results/0f1e2d3c-4b5a-4968-8776-a5b4c3d2e1f0.md"
  out="$(c result 0f1e2d3c-4b5a-4968-8776-a5b4c3d2e1f0 RESTART_RECOVERED "the cloud workspace restarted during a wait" --did "the task record had the next step; no work lost" --project app --session session_01TEST)"
  has "result records the entry" "$out" "RESULT RESTART_RECOVERED recorded"
  check "the file name is the chat id" test -f "$rf"
  has "the file starts with what it is" "$(head -n 1 "$rf")" "# Real-world results for chat 0f1e2d3c"
  has "the entry has the event and what the plugin did" "$(cat "$rf")" "- What the plugin did: the task record had the next step; no work lost"
  c result 0f1e2d3c-4b5a-4968-8776-a5b4c3d2e1f0 TRANSFER_CAUGHT "a file transfer wrote an old copy" --did "the hash check found it; the resend worked" >/dev/null
  eq "a second entry is added, with one header" "$(grep -c '^# Real-world' "$rf") $(grep -c '^## ' "$rf")" "1 2"
  refuse "a chat id with a path in it is refused" c result ../x MISS "x"
  check "and nothing was written for it" test ! -e "$ROOT/x.md"
  refuse "an unknown event is refused" c result abc HELPED "x"
  c result other-chat MISS "a run was lost: no step was saved before the wait" >/dev/null
  out="$(c results --summary --purpose "count the entries of each kind")"; has "the summary counts the chats" "$out" "RESULTS: 2 chats"
  has "the summary counts each event" "$out" "MISS: 1"; has "and the others" "$out" "TRANSFER_CAUGHT: 1"
  refuse "results needs --summary or --show, so that no chat reads the folder by accident" c results --purpose "count the entries of each kind"
  eq "nothing outside the folder changed" "$(outside_hash)" "$OUT0"
}
random_bridge(){ # random runs with the bridge stand-in: ddctl's own files without delete permission
  echo "RANDOM SIMULATION WITH THE BRIDGE STAND-IN: ${1:-50} runs (project folder granted, Durable-Dispatch not)"
  make_bridge; BRIDGE=1; grant "$SIM/home/me/code/app"; random_sim "${1:-50}"; BRIDGE=0
}
phase8(){
  echo "PHASE 8: speed paths, new settings, results and settings governance (ddctl 1.9.0)"
  local A=20261128-1000-a B=20261128-1100-b C=20261128-1200-c d out pf rd k i rc pre
  export DD_NOW=$T0
  echo " paths that start no process give the same answers"
  sec
  reset_world; pf="$ROOT/PREFERENCES.md"
  # a job with 305 files: more than the default of linked_apply_max_files (300), and its manifest is longer than
  # the 200 lines that ddctl reads without tail
  c ticket app "$A" --issuer cloud-x >/dev/null; d="$ROOT/projects/app/jobs/$A"; c claim app "$A" cloud-w 30 >/dev/null; mkdir -p "$d/files/big"; : > "$d/CHANGES.txt"
  for i in $(seq 305); do echo "file $i" > "$d/files/big/f$i.txt"; echo "NEW - $(h "$d/files/big/f$i.txt") big/f$i.txt" >> "$d/CHANGES.txt"; done
  c seal app "$A" 0 --holder cloud-w >/dev/null
  eq "a job with a manifest of more than 200 lines is SUBMITTED" "$(c state app "$A")" SUBMITTED
  has "the index lists it with that state" "$(c index app)" "$A=SUBMITTED"
  refuse "a job name with a short name of 62 characters is refused" c ticket app "20261128-1300-$(printf 'a%.0s' $(seq 62))"
  check "a job name with a short name of 61 characters is allowed" c ticket app "20261128-1300-$(printf 'a%.0s' $(seq 61))"
  refuse "a project id of 65 characters is refused" c init "$(printf 'p%.0s' $(seq 65))" "$PROJ"
  c ticket app "$B" --goal "$(printf 'fix it\nSupersedes: %s' "$A")" >/dev/null
  eq "a goal of two lines adds no ticket field" "$(grep -c '^Supersedes: ' "$ROOT/projects/app/jobs/$B/TICKET.md")" 1
  echo " linked_apply_max_files"
  for k in linked_apply_max_files test_patterns real_world_results results_reading; do check "a new file has '$k'" grep -q "^$k:" "$pf"; done
  pre="$(tree_hash)"
  out="$(c apply app "$A" "$PROJ" --holder linked-1 2>&1)"; rc=$?
  eq "a linked session cannot apply more files than linked_apply_max_files" "$rc" 2
  has "the refusal names the setting and the count" "$out" "changes 305 files, more than linked_apply_max_files (300)"
  eq "the refused apply changed no file and wrote no result" "$(tree_hash) $(test -e "$d/RESULT.md" && echo result || echo none)" "$pre none"
  c prefs set linked_apply_max_files off >/dev/null
  has "linked_apply_max_files: off lifts the limit" "$(c apply app "$A" "$PROJ" --holder linked-1 2>&1)" APPLIED_PENDING_TESTS
  c rollback app "$A" "$PROJ" --holder linked-1 >/dev/null; c finish app "$A" 1 NEEDS_REVISION --holder linked-1 >/dev/null
  sec
  reset_world; pf="$ROOT/PREFERENCES.md"; c prefs set linked_apply_max_files 1 >/dev/null; job5 "$A" "NEW a.txt one" "NEW b.txt two"
  has "a desktop session has no file limit" "$(c apply app "$A" "$PROJ" --holder desktop-1 2>&1)" APPLIED_PENDING_TESTS
  echo " the margin of the last step (fixed since ddctl 1.15.0: 240 s, or 10% of the running limit when that is longer)"
  sec
  reset_world; pf="$ROOT/PREFERENCES.md"; c prefs set agent_max_running_timeout 1800 >/dev/null
  c ticket app "$A" --issuer cloud-x >/dev/null; c claim app "$A" cloud-w 30 >/dev/null
  has "250 s before a limit of 1800 s: GO" "$(DD_NOW=$((T0+1550)) c timer app "$A" --holder cloud-w)" ": GO"
  has "230 s before a limit of 1800 s: LAST_STEP, because the margin is 240 s" "$(DD_NOW=$((T0+1570)) c timer app "$A" --holder cloud-w)" "LAST_STEP"
  c prefs set agent_max_running_timeout 3180 >/dev/null
  has "700 s before a limit of 3180 s: GO" "$(DD_NOW=$((T0+2480)) c timer app "$A" --holder cloud-w)" ": GO"
  has "300 s before a limit of 3180 s: LAST_STEP, because 10% of the limit is 318 s" "$(DD_NOW=$((T0+2880)) c timer app "$A" --holder cloud-w)" "LAST_STEP"
  echo "agent_last_step_margin: 600" >> "$pf"
  has "an old agent_last_step_margin line has no effect: 500 s before the limit is GO" "$(DD_NOW=$((T0+2680)) c timer app "$A" --holder cloud-w 2>&1)" ": GO"
  echo " test_patterns"
  sec
  reset_world; pf="$ROOT/PREFERENCES.md"; mkdir -p "$PROJ/checks" "$PROJ/src"; echo c > "$PROJ/checks/a.sh"; echo c > "$PROJ/src/db_check.sh"; echo c > "$PROJ/src/checkout.sh"
  NOSEAL=1 job5 "$A" "DELETE checks/a.sh"
  check "with no test_patterns, a file in the folder checks/ is no test" c seal app "$A" 0 --holder cloud-w
  c prefs set test_patterns Checks '*_Check.sh' >/dev/null
  NOSEAL=1 job5 "$B" "DELETE checks/a.sh"
  out="$(c seal app "$B" 0 --holder cloud-w 2>&1)"; rc=$?
  eq "a job that deletes a file in the user's own test folder is not sealed, in any letter case" "$rc" 2
  has "the refusal says that it is a test file" "$out" "deletes a test file: checks/a.sh"
  NOSEAL=1 job5 "$C" "DELETE src/db_check.sh"
  refuse "a job that deletes a file with the user's own test name is not sealed" c seal app "$C" 0 --holder cloud-w
  NOSEAL=1 job5 20261128-1400-d "DELETE src/checkout.sh"
  check "a file that only looks like the user's test name (checkout.sh) can be deleted" c seal app 20261128-1400-d 0 --holder cloud-w
  c ticket app 20261128-1500-e --issuer cloud-x --allow-test-delete checks/a.sh >/dev/null; d="$ROOT/projects/app/jobs/20261128-1500-e"
  c claim app 20261128-1500-e cloud-w 30 >/dev/null; echo "DELETE $(h "$PROJ/checks/a.sh") - checks/a.sh" > "$d/CHANGES.txt"
  check "with the user's yes for that file, the job seals" c seal app 20261128-1500-e 0 --holder cloud-w
  echo " real-world results: off, corrections, and reads on record"
  sec
  reset_world; pf="$ROOT/PREFERENCES.md"; rd="$ROOT/real-world-results"
  c result chat-a RESTART_RECOVERED "the workspace restarted, 3 steps continued" >/dev/null; c result chat-b MISS "one step was lost" >/dev/null
  k="$(h "$rd/chat-a.md")"; i="$(wc -c < "$rd/chat-a.md" | tr -d ' ')"
  has "CORRECTION is an event" "$(c result chat-a CORRECTION "the entry above says 3 steps. It was 2 steps" 2>&1)" "RESULT CORRECTION recorded"
  eq "a new entry never changes the entries before it" "$(head -c "$i" "$rd/chat-a.md" | sha256sum | cut -c1-64)" "$k"
  refuse "a read with no purpose is refused" c results --summary
  refuse "a purpose of one word is refused" c results --summary --purpose measure
  check "a refused read leaves no line in the read log" test ! -e "$rd/READS.log"
  out="$(c results --summary --purpose "count restarts with no lost work" --chat chat-b)"
  has "the summary counts the corrections" "$out" "CORRECTION: 1"
  has "the summary does not count the read log as a chat" "$out" "RESULTS: 2 chats"
  has "each read is on record with its chat and its purpose" "$(cat "$rd/READS.log" 2>/dev/null)" "chat=chat-b read=summary purpose: count restarts with no lost work"
  out="$(c results --show chat-a --purpose "read the entries of one chat")"
  has "show CHAT prints the entries of that chat" "$out" "3 steps continued"
  lacks "show CHAT prints no entry of another chat" "$out" "one step was lost"
  has "show with no chat prints each chat" "$(c results --show --purpose "read the entries of each chat")" "one step was lost"
  refuse "show of a chat with no file is refused" c results --show chat-zzz --purpose "read the entries of one chat"
  c prefs set results_reading ask >/dev/null; i="$(wc -l < "$rd/READS.log" | tr -d ' ')"
  refuse "results_reading: ask refuses a read without the user's yes" c results --summary --purpose "count the entries of each kind"
  check "results_reading: ask allows a read with --user-asked" c results --summary --purpose "count the entries of each kind" --user-asked
  has "the record says that the user was asked" "$(tail -n 1 "$rd/READS.log")" "user-asked"
  c prefs set results_reading never >/dev/null; i="$(wc -l < "$rd/READS.log" | tr -d ' ')"
  refuse "results_reading: never refuses each read" c results --show --purpose "read the entries of each chat" --user-asked
  eq "and that refused read is not in the log" "$(wc -l < "$rd/READS.log" | tr -d ' ')" "$i"
  c prefs set real_world_results off >/dev/null
  has "with real_world_results: off, ddctl says that it recorded nothing" "$(c result chat-c MISS "x")" "RESULTS_OFF"
  check "with real_world_results: off, no entry is recorded" test ! -e "$rd/chat-c.md"
  echo " prefs set, and notes for settings that work against each other"
  sec
  reset_world; pf="$ROOT/PREFERENCES.md"; sed -i 's/^mode: .*/mode: normal   # my usual mode/' "$pf"; printf '\n# my own note at the end\n' >> "$pf"
  has "prefs set changes the value and says so" "$(c prefs set mode fast --holder linked-9)" "SET mode: normal -> fast"
  eq "the value is in use" "$(c prefs | sed -n 's/^mode: //p')" fast
  has "your comment on the line stays" "$(grep '^mode:' "$pf")" "# my usual mode"
  check "your own comment lines stay" grep -q '^# my own note at the end$' "$pf"
  has "the change is on record with the old value, the new value and the holder" "$(cat "$ROOT/PREFERENCES-LOG.md")" "SET mode: normal -> fast by linked-9"
  k="$(h "$pf")"; out="$(c prefs set mode turbo 2>&1)"; rc=$?
  eq "a value that is not an option is refused, and the file is unchanged" "$rc $(h "$pf")" "2 $k"
  has "the refusal lists the options" "$out" "is not one of: eco, normal, fast, auto"
  refuse "a number outside the range is refused" c prefs set agent_max_idle_timeout 30
  refuse "a setting that does not exist is refused" c prefs set no_such_setting 1
  sed -i '/^stale_days:/d' "$pf"; c prefs set stale_days 7 >/dev/null
  eq "prefs set adds a setting that is not in the file" "$(grep -c '^stale_days: 7$' "$pf")" 1
  has "after prefs set, the check passes" "$(c prefs --check)" "OK: ddctl can read every setting line"
  c prefs set agent_max_idle_timeout 4000 >/dev/null
  out="$(c prefs --check)"; rc=$?
  has "the check notes an idle limit that is longer than the running limit, after prefs set" "$out" "NOTE agent_max_idle_timeout (4000 s) is longer than agent_max_running_timeout (3600 s)"
  eq "a note does not fail the check" "$rc" 0
  echo " settings that ddctl 1.15.0 took out"
  sec
  reset_world; pf="$ROOT/PREFERENCES.md"; c prefs set test_sessions_max 3 >/dev/null; c prefs set max_workers 6 >/dev/null
  { echo "exceed_max_workers: mode_override"; echo "mode_type: static_mode   # my reason"; echo "worker_wait_minutes: 45"; echo "worker_wait_seconds: 900"; echo "resume_ask_percent: 50"; echo "agent_last_step_margin: 600"; echo "connector_edits: never"; echo "test_sessions: ask"; } >> "$pf"
  out="$(c prefs --check 2>&1)"
  eq "prefs --check names each of the 8 lines of settings that ddctl took out" "$(printf '%s\n' "$out" | grep -c '^RETIRED line')" 8
  out="$(c init-root "$ROOT")"
  has "init-root says which old line it took out, with the old value" "$out" "REMOVED connector_edits (was: never): no setting since ddctl 1.15.0"
  eq "init-root takes out each of the 8 old lines" "$(grep -c -E '^(exceed_max_workers|mode_type|worker_wait_minutes|worker_wait_seconds|resume_ask_percent|agent_last_step_margin|connector_edits|test_sessions):' "$pf")" 0
  eq "the settings file has 29 settings after the update" "$(grep -c -E '^[a-z_]+:' "$pf")" 29
  has "each line that init-root took out is in the settings log" "$(cat "$ROOT/PREFERENCES-LOG.md")" "REMOVED mode_type (was: static_mode): no setting since ddctl 1.15.0"
  eq "an old test_sessions: ask makes test_sessions_max 0" "$(sed -n 's/^test_sessions_max: *\([0-9]*\).*/\1/p' "$pf")" 0
  has "init-root says that test_sessions_max is 0 now" "$out" "CHANGED test_sessions_max: 0 (off), because test_sessions was ask"
  has "the check passes after the update to 1.15.0" "$(c prefs --check)" "OK: ddctl can read every setting line"
  eq "a second update changes nothing more" "$(c init-root "$ROOT" | grep -c 'CHANGED\|ADDED\|UPDATED\|REMOVED')" 0
  c prefs set test_sessions_max 3 >/dev/null; echo "test_sessions: on" >> "$pf"; c init-root "$ROOT" >/dev/null
  eq "an old test_sessions: on keeps the number of test_sessions_max" "$(sed -n 's/^test_sessions_max: *\([0-9]*\).*/\1/p' "$pf")" 3
  eq "the update leaves the other settings as they were" "$(grep -c '^max_workers: 6' "$pf")" 1
  echo " resume_prompt is a signal of index (ddctl 1.15.0)"
  sec
  reset_world; pf="$ROOT/PREFERENCES.md"; export DD_NOW=$T0; local RJ=20261124-2000-r RK=20261124-2001-o
  c ticket app "$RJ" --issuer cloud-x >/dev/null; c claim app "$RJ" cloud-w 30 >/dev/null; c progress app "$RJ" "half done" --holder cloud-w >/dev/null
  c task app start cloud-w 30 "a task that stops" >/dev/null
  export DD_NOW=$((T0+7200)); out="$(c index app)"
  has "index ends the line of an interrupted job with resume: ASK" "$(printf '%s\n' "$out" | grep '^OPEN ')" "$RJ=INTERRUPTED | resume: ASK"
  has "index ends the line of an interrupted task with resume: ASK" "$(printf '%s\n' "$out" | grep '^INTERRUPTED_TASK ')" " | resume: ASK"
  c prefs set resume_prompt off >/dev/null; out="$(c index app)"
  has "with resume_prompt off, the line of an interrupted job ends with resume: TELL" "$(printf '%s\n' "$out" | grep '^OPEN ')" "$RJ=INTERRUPTED | resume: TELL"
  has "with resume_prompt off, the line of an interrupted task ends with resume: TELL" "$(printf '%s\n' "$out" | grep '^INTERRUPTED_TASK ')" " | resume: TELL"
  reset_world; export DD_NOW=$T0; c ticket app "$RK" --issuer cloud-x >/dev/null
  lacks "index adds no resume word to a line with no interrupted job" "$(c index app)" "resume:"
  unset DD_NOW
  eq "nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  unset DD_NOW
}
auto_lib(){ sed '/^CMD="\${1:-help}"/,$d' "$DDCTL" > "$SIM/ddlib.sh"; }   # the functions of ddctl, without its command line
phase9(){
  echo "PHASE 9: forced claims, four settings, setting classes, automatic records (ddctl 1.12.0)"
  local K=20261128-1029-force L d out rc pre pf al lg k v n M=zqxmarker77 lim
  export DD_NOW=$T0
  echo " claim --force needs a reason"
  reset_world; pf="$ROOT/PREFERENCES.md"; al="$ROOT/real-world-results/AUTO.log"; lg="$ROOT/projects/app/LOG.md"
  c ticket app "$K" --goal "goal $M" --issuer cloud-x >/dev/null; d="$ROOT/projects/app/jobs/$K"; c claim app "$K" cloud-a 30 >/dev/null
  pre="$(dir_hash "$ROOT")"; out="$(c claim app "$K" cloud-b 30 --force 2>&1)"; rc=$?
  eq "a forced claim with no reason stops with exit 2" "$rc" 2
  has "the refusal of a forced claim names --reason" "$out" "--reason"
  eq "a refused forced claim writes nothing" "$(dir_hash "$ROOT")" "$pre"
  refuse "a forced claim with an empty reason is refused" c claim app "$K" cloud-b 30 --force --reason "   "
  eq "a forced claim with an empty reason writes nothing" "$(dir_hash "$ROOT")" "$pre"
  check "a forced claim with a reason takes the job" c claim app "$K" cloud-b 30 --force --reason "cloud-a stopped $M"
  refuse "after a forced claim the old holder cannot step" c progress app "$K" "step" --holder cloud-a
  check "after a forced claim the new holder can step" c progress app "$K" "step $M" --holder cloud-b
  has "a forced claim writes who, the job and the reason to LOG.md" "$(grep FORCED_CLAIM "$lg")" "FORCED_CLAIM $K by cloud-b (holder before: cloud-a). Reason: cloud-a stopped $M"
  has "a forced claim adds a FORCED_CLAIM line to AUTO.log" "$(cat "$al" 2>/dev/null)" "FORCED_CLAIM ddctl="
  has "the FORCED_CLAIM line names the project, the holder and the job" "$(grep FORCED_CLAIM "$al" 2>/dev/null)" "project=app holder=cloud-b job=$K"
  c release app "$K" --holder cloud-b >/dev/null
  check "a claim of a free job needs no reason" c claim app "$K" cloud-c 30
  echo " four new settings"
  for k in "test_sessions_max 0" "worker_token_limit 500000" "exceed_worker_token_limit ask"; do
    eq "a new file sets ${k% *} to its default" "$(sed -n "s/^${k% *}: //p" "$pf")" "${k#* }"; done
  for k in "test_sessions_max 0" "test_sessions_max 1000" "worker_token_limit 1000" "worker_token_limit none" "worker_token_limit 1500000" "exceed_worker_token_limit stop" "exceed_worker_token_limit ask"; do
    check "prefs set accepts ${k% *}: ${k#* }" c prefs set ${k% *} "${k#* }"; done
  for k in "test_sessions_max 1001" "test_sessions_max -1" "test_sessions_max many" "worker_token_limit 999" "worker_token_limit 0" "worker_token_limit off" "exceed_worker_token_limit never"; do
    refuse "prefs set refuses ${k% *}: ${k#* }" c prefs set ${k% *} "${k#* }"; done
  check "prefs --check accepts the three settings" c prefs --check
  awk '!/^(test_sessions_max|worker_token_limit|exceed_worker_token_limit):/' "$pf" > "$SIM/p.old"; cp "$SIM/p.old" "$pf"
  out="$(c init-root "$ROOT")"
  has "init-root adds the new settings to an old file" "$out" "ADDED worker_token_limit"
  eq "init-root writes the three lines" "$(grep -c -E '^(test_sessions_max|worker_token_limit|exceed_worker_token_limit):' "$pf")" 3
  echo " test-session"
  out="$(c test-session app "label $M" --holder linked-a 2>&1)"; rc=$?
  eq "test_sessions_max 0 refuses a test session with exit 2" "$rc" 2
  has "the refusal says that test_sessions_max is 0" "$out" "test_sessions_max is 0 in PREFERENCES.md, so no chat starts a test session"
  eq "a test session that is refused for the 0 records nothing" "$(c test-session app --count --holder linked-a)" 0
  c prefs set test_sessions_max 2 >/dev/null
  has "with test_sessions_max 2 the first session is recorded" "$(c test-session app "one" --holder linked-a)" "TEST_SESSION recorded for linked-a: 1 of 2"
  has "test-session records a session up to the maximum" "$(c test-session app "two" --holder linked-a)" "TEST_SESSION recorded for linked-a: 2 of 2"
  out="$(c test-session app "three" --holder linked-a 2>&1)"; rc=$?
  eq "a session above test_sessions_max is refused with exit 2" "$rc" 2
  has "the refusal says the maximum" "$out" "test_sessions_max is 2"
  eq "a refused session is not counted" "$(c test-session app --count --holder linked-a)" 2
  refuse "test-session refuses the old option --user-said-yes" c test-session app "four" --holder linked-b --user-said-yes
  eq "another holder has its own count" "$(c test-session app --count --holder linked-b)" 0
  has "another holder can still start a session" "$(c test-session app "one" --holder linked-b 2>&1)" "TEST_SESSION recorded for linked-b: 1 of 2"
  echo " tokens"; c prefs set worker_token_limit 1500000 >/dev/null
  c tokens app add 1000 "$K" --holder linked-a >/dev/null
  eq "tokens show gives the sum, the limit and ok" "$(c tokens app show --holder linked-a)" "tokens used=1000 limit=1500000 state=ok"
  c tokens app add 1499000 --holder linked-a >/dev/null
  eq "at the limit with ask the state is ask" "$(c tokens app show --holder linked-a)" "tokens used=1500000 limit=1500000 state=ask"
  eq "another holder has its own sum" "$(c tokens app show --holder linked-b)" "tokens used=0 limit=1500000 state=ok"
  has "at the limit with ask a ticket prints the WORKER_TOKENS line" "$(c ticket app 20261128-1100-ask --issuer linked-a)" "WORKER_TOKENS ask used=1500000 limit=1500000"
  lacks "a ticket of another holder prints no WORKER_TOKENS line" "$(c ticket app 20261128-1100-other --issuer linked-b)" "WORKER_TOKENS"
  has "an AUTO line records that the limit was reached" "$(grep TOKEN_LIMIT "$al" 2>/dev/null)" "project=app holder=linked-a n=1500000 state=ask"
  c prefs set exceed_worker_token_limit stop >/dev/null
  eq "at the limit with stop the state is stop" "$(c tokens app show --holder linked-a)" "tokens used=1500000 limit=1500000 state=stop"
  out="$(c ticket app 20261128-1100-stop --issuer linked-a 2>&1)"; rc=$?
  eq "at the limit with stop a ticket of that holder is refused with exit 2" "$rc" 2
  has "the refusal names the sum" "$out" "used 1500000 tokens"
  has "the refusal names the limit and the setting" "$out" "worker_token_limit 1500000, and exceed_worker_token_limit is stop"
  check "the refused ticket wrote no job folder" test ! -e "$ROOT/projects/app/jobs/20261128-1100-stop"
  check "with stop another holder can still get a ticket" c ticket app 20261128-1100-other2 --issuer linked-b
  has "workers --holder adds the token state" "$(c workers normal --holder linked-a)" " tokens used=1500000 limit=1500000 state=stop"
  lacks "workers without --holder has no token part" "$(c workers normal)" "tokens used"
  c prefs set worker_token_limit none >/dev/null
  eq "worker_token_limit: none gives state ok" "$(c tokens app show --holder linked-a)" "tokens used=1500000 limit=none state=ok"
  check "with no limit the holder gets a ticket" c ticket app 20261128-1100-none --issuer linked-a
  refuse "tokens add refuses a number that is not whole" c tokens app add 12x --holder linked-a
  echo " setting classes"
  out="$(c prefs --classes)"
  eq "prefs --classes prints 29 lines" "$(printf '%s\n' "$out" | grep -c .)" 29
  eq "each class is enforced or signaled" "$(printf '%s\n' "$out" | awk '$2 != "enforced" && $2 != "signaled" || NF != 2' | head -n 1)" ""
  eq "prefs --classes names each setting of prefs" "$(printf '%s\n' "$out" | cut -d' ' -f1 | tr '\n' ' ')" "$(c prefs | cut -d: -f1 | tr '\n' ' ')"
  eq "six settings have the class that the code proves" "$(printf '%s\n' "$out" | grep -E '^(project_deletes|worker_token_limit|test_sessions_max|plan|agent_max_running_timeout|resume_prompt) ' | tr '\n' ' ')" "plan signaled resume_prompt signaled agent_max_running_timeout signaled project_deletes enforced test_sessions_max enforced worker_token_limit enforced "
  echo " automatic records"
  c prefs set worker_token_limit 1500000 >/dev/null; c prefs set exceed_worker_token_limit ask >/dev/null
  echo "$M" >> "$PROJ/README.md"; git -C "$PROJ" -c user.email=t@t -c user.name=t commit -qam marker
  c task app start desktop-a 30 "task text $M" >/dev/null
  eq "task start sets the call counter to 0" "$(head -n 1 "$ROOT/projects/app/CALLS" | cut -d' ' -f1)" 0
  c task app next "edit the file src/parser.py with $M" --holder desktop-a >/dev/null; c task app next "run the tests in tests/" --holder desktop-a >/dev/null
  c state app >/dev/null; c index app >/dev/null; c task app show >/dev/null
  eq "only the listed commands count calls" "$(head -n 1 "$ROOT/projects/app/CALLS" | cut -d' ' -f1)" 2
  eq "the counter file is one line" "$(grep -c . "$ROOT/projects/app/CALLS")" 1
  DD_NOW=$((T0 + 120)) c task app done --holder desktop-a >/dev/null
  has "task done adds a TASK_DONE line with the calls" "$(grep TASK_DONE "$al" 2>/dev/null)" "TASK_DONE ddctl="
  has "the TASK_DONE line has the count and the seconds" "$(grep TASK_DONE "$al" 2>/dev/null)" "project=app calls=3 secs=120"
  eq "task done sets the counter to 0" "$(head -n 1 "$ROOT/projects/app/CALLS" | cut -d' ' -f1)" 0
  echo "outside" > "$SIM/outside.txt"; rm -f "$ROOT/projects/app/CALLS"; ln -s "$SIM/outside.txt" "$ROOT/projects/app/CALLS"
  c ticket app 20261128-1200-link >/dev/null; rm -f "$ROOT/projects/app/CALLS"
  eq "the counter never writes through a symlink" "$(cat "$SIM/outside.txt")" outside
  NOWV=$T0 make_job "$J"; d="$ROOT/projects/app/jobs/$J"
  cp "$d/files/src/parser.py" "$SIM/keep.py"; echo "# changed" >> "$d/files/src/parser.py"
  out="$(c apply app "$J" "$PROJ" --holder desktop-1 2>&1)"
  eq "an accept that finds a wrong hash adds one TRANSFER_CAUGHT line" "$(grep -c " TRANSFER_CAUGHT .*job=$J" "$al")" 1
  cp "$SIM/keep.py" "$d/files/src/parser.py"
  L=20261128-1300-bad; c ticket app "$L" >/dev/null; mkdir -p "$ROOT/projects/app/jobs/$L/files"; echo "x $M" > "$ROOT/projects/app/jobs/$L/files/n.txt"
  echo "NEW - $(printf '%064d' 0) n.txt" > "$ROOT/projects/app/jobs/$L/CHANGES.txt"; echo "# p" > "$ROOT/projects/app/jobs/$L/PROPOSAL.md"
  c seal app "$L" 0 >/dev/null 2>&1
  has "a seal that finds a wrong hash adds a TRANSFER_CAUGHT line" "$(grep TRANSFER_CAUGHT "$al")" "job=$L"
  c prefs set protected "parser.py" >/dev/null
  refuse "an apply of a protected path is refused" c apply app "$J" "$PROJ" --holder desktop-1
  has "a refused protected path adds a GUARD_REFUSED line" "$(grep GUARD_REFUSED "$al")" "job=$J holder=desktop-1 why=path"
  c prefs set protected none >/dev/null
  c apply app "$J" "$PROJ" --holder desktop-1 >/dev/null 2>&1; c rollback app "$J" "$PROJ" "why $M" --holder desktop-1 >/dev/null 2>&1
  has "a rollback adds a ROLLBACK line" "$(grep ROLLBACK "$al")" "project=app job=$J holder=desktop-1"
  c finish app "$J" 1 NEEDS_REVISION --holder desktop-1 >/dev/null
  L=20261128-1400-drift; NOWV=$T0 make_job "$L"; echo "drift $M" >> "$PROJ/src/parser.py"
  out="$(c apply app "$L" "$PROJ" --holder desktop-1 2>&1)"
  has "an apply that stops for drift adds a GUARD_REFUSED line" "$(grep GUARD_REFUSED "$al")" "job=$L holder=desktop-1 why=drift"
  lacks "no task text, project file text or other free text enters AUTO.log" "$(cat "$al")" "$M"
  eq "each AUTO.log line holds only a time, a code and KEY=VALUE codes" "$(grep -v -E '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}Z [A-Z_]+ ddctl=[0-9.]+( [a-z_]+=[A-Za-z0-9._:-]{1,64})*$' "$al" | head -n 1)" ""
  auto_lib; n="$(grep -c . "$al")"
  ( r="$ROOT"; . "$SIM/ddlib.sh"; ROOT="$r"; auto_event TEST_EVENT project=app note="free text $M" long="$(printf 'a%.0s' $(seq 65))" bad='a;b' n=5 ) 2>/dev/null
  eq "auto_event keeps codes and drops free text and long values" "$(tail -n 1 "$al" | cut -d' ' -f2-)" "TEST_EVENT ddctl=$(sed -n 's/^DDCTL_VERSION=//p' "$DDCTL") project=app n=5"
  mkdir -p "$SIM/fk/Durable-Dispatch"; echo "a file" > "$SIM/fk/Durable-Dispatch/real-world-results"; : > "$SIM/fk/Durable-Dispatch/.ddctl-root"
  echo 'real_world_results: on' > "$SIM/fk/Durable-Dispatch/PREFERENCES.md"   # the record is on here, so auto_event tries to write
  out="$( ( . "$SIM/ddlib.sh"; ROOT="$SIM/fk/Durable-Dispatch"; auto_event "BAD EVENT" x=1; auto_event OK_EVENT n=1; echo "still running $?" ) 2>/dev/null)"
  eq "auto_event never fails" "$out" "still running 0"
  echo " the summary"
  out="$(c results --summary --purpose "measure the plugin effect")"
  has "results --summary has the AUTO block" "$out" $'\nAUTO:\n'
  has "the AUTO block counts the lines by event" "$out" "FORCED_CLAIM: 1"
  has "the AUTO block counts GUARD_REFUSED" "$out" "GUARD_REFUSED: $(grep -c ' GUARD_REFUSED ' "$al")"
  mv "$al" "$SIM/auto.save"; pre="$(c results --summary --purpose "measure the plugin effect")"; mv "$SIM/auto.save" "$al"
  eq "the first block of the summary stays as it was" "${out%%$'\n'AUTO:*}" "$pre"
  c prefs set results_reading never >/dev/null
  refuse "a read of AUTO.log obeys results_reading" c results --summary --purpose "measure the plugin effect"
  c prefs set real_world_results off >/dev/null; n="$(grep -c . "$al")"
  c claim app "$K" cloud-d 30 --force --reason "test of the off setting" >/dev/null
  eq "real_world_results: off writes no AUTO line" "$(grep -c . "$al")" "$n"
}
phase10(){
  echo "PHASE 10: checkpoint, signals on each command with a holder, step (ddctl 1.12.0)"
  local A=20261128-1000-a B=20261128-1100-b C=20261128-1200-c d lf out rc pf t
  export DD_NOW=$T0
  echo " checkpoint"
  reset_world; pf="$ROOT/PREFERENCES.md"; d="$ROOT/projects/app/jobs/$A"; lf="$d/LEASE"
  c ticket app "$A" >/dev/null; c claim app "$A" cloud-w 31 >/dev/null
  refuse "checkpoint needs a holder" c checkpoint app "$A" "saved the notes"
  out="$(c checkpoint app "$A" "saved the notes" --holder cloud-x 2>&1)"; rc=$?
  eq "checkpoint by another holder is refused with exit 4" "$rc" 4
  eq "a refused checkpoint records nothing" "$(grep -c '^K ' "$lf")" 0
  DD_NOW=$((T0+60)) c progress app "$A" "step one" --holder cloud-w >/dev/null
  eq "a step by a cloud holder is recorded in the lease log" "$(grep -c '^S [0-9]* cloud-w$' "$lf")" 1
  DD_NOW=$((T0+110)) c wait app "$A" "the notes" --holder cloud-w >/dev/null
  out="$(DD_NOW=$((T0+120)) c checkpoint app "$A" "saved the notes" --holder cloud-w)"
  eq "checkpoint prints CHECKPOINT recorded" "$out" "CHECKPOINT recorded"
  eq "checkpoint records the time of the save for this holder" "$(grep '^K ' "$lf")" "K $((T0+120)) cloud-w saved the notes"
  eq "checkpoint counts as a step: it keeps the lease alive" "$(grep -c '^C ' "$lf")" 2
  echo " CHECKPOINT_DUE"
  out="$(DD_NOW=$((T0+720)) c progress app "$A" "step two" --holder cloud-w)"
  eq "no CHECKPOINT_DUE after a checkpoint that came before the gap" "$out" ""
  DD_NOW=$((T0+720)) c wait app "$A" "the first test run" --holder cloud-w >/dev/null
  out="$(DD_NOW=$((T0+1019)) c progress app "$A" "step three" --holder cloud-w)"
  lacks "no CHECKPOINT_DUE one second before checkpoint_minutes" "$out" CHECKPOINT_DUE
  DD_NOW=$((T0+1019)) c wait app "$A" "the second test run" --holder cloud-w >/dev/null
  out="$(DD_NOW=$((T0+1319)) c progress app "$A" "step four" --holder cloud-w)"
  eq "CHECKPOINT_DUE after a declared wait of exactly checkpoint_minutes" "$out" "CHECKPOINT_DUE: 5 minutes since your last step. Save your place now, then run ddctl checkpoint."
  out="$(DD_NOW=$((T0+1330)) c progress app "$A" "step five" --holder cloud-w)"
  eq "CHECKPOINT_DUE shows only one time for one wait" "$out" ""
  DD_NOW=$((T0+1330)) c wait app "$A" "the third test run" --holder cloud-w >/dev/null
  DD_NOW=$((T0+1500)) c timer app "$A" --holder cloud-w >/dev/null
  out="$(DD_NOW=$((T0+1640)) c progress app "$A" "step six" --holder cloud-w)"
  has "a timer call during the wait does not hide a missed save" "$out" "CHECKPOINT_DUE: 5 minutes"
  out="$(DD_NOW=$((T0+1945)) c progress app "$A" "step 6b" --holder cloud-w)"
  lacks "no CHECKPOINT_DUE after a gap with no declared wait" "$out" CHECKPOINT_DUE
  DD_NOW=$((T0+1951)) c checkpoint app "$A" "saved before the wait" --holder cloud-w >/dev/null
  DD_NOW=$((T0+1952)) c wait app "$A" "the tests" --holder cloud-w >/dev/null
  out="$(DD_NOW=$((T0+2610)) c progress app "$A" "tests done" --holder cloud-w)"
  eq "a save before the wait command covers the wait" "$out" ""
  DD_NOW=$((T0+2611)) c wait app "$A" "the build" --holder cloud-w >/dev/null
  out="$(DD_NOW=$((T0+3210)) c checkpoint app "$A" "saved late" --holder cloud-w)"
  eq "a checkpoint after a missed save prints no CHECKPOINT_DUE" "$out" "CHECKPOINT recorded"
  eq "and it does not end the wait" "$(DD_NOW=$((T0+3210)) c timer app "$A" --holder cloud-w | grep -o 'idle=[0-9a-z]*')" "idle=9m59s"
  out="$(DD_NOW=$((T0+3810)) c progress app "$A" "build done" --holder cloud-w)"
  lacks "the save after a missed save covers the next step" "$out" CHECKPOINT_DUE
  DD_NOW=$((T0+3811)) c wait app "$A" "the last run" --holder cloud-w >/dev/null
  sed -i 's/^checkpoint_minutes:.*/checkpoint_minutes: off/' "$pf"
  out="$(DD_NOW=$((T0+4810)) c progress app "$A" "step seven" --holder cloud-w)"
  lacks "no CHECKPOINT_DUE with checkpoint_minutes: off" "$out" CHECKPOINT_DUE
  sed -i 's/^checkpoint_minutes:.*/checkpoint_minutes: 5/' "$pf"
  c ticket app "$B" >/dev/null; c claim app "$B" desktop-d 120 >/dev/null
  out="$(DD_NOW=$((T0+4000)) c progress app "$B" "long step" --holder desktop-d)"
  eq "no CHECKPOINT_DUE and no record for a desktop- holder" "$out $(grep -c '^[SKO] ' "$ROOT/projects/app/jobs/$B/LEASE")" " 0"
  echo " the timer line on each command with a holder"
  reset_world; pf="$ROOT/PREFERENCES.md"; d="$ROOT/projects/app/jobs/$A"; lf="$d/LEASE"
  sed -i 's/^agent_max_running_timeout:.*/agent_max_running_timeout: 1200/; s/^checkpoint_minutes:.*/checkpoint_minutes: off/' "$pf"
  c ticket app "$A" >/dev/null; c claim app "$A" cloud-w 60 >/dev/null; c task app start cloud-c 60 "the task" >/dev/null
  out="$(DD_NOW=$((T0+959)) c progress app "$A" "a step" --holder cloud-w)"
  eq "no extra line in state GO" "$out" ""
  eq "task next prints only its own line in state GO" "$(DD_NOW=$((T0+959)) c task app next "edit src/parser.py, then run the tests" --holder cloud-c 2>&1)" "TASK NEXT"
  out="$(DD_NOW=$((T0+960)) c task app next "edit src/parser.py, then run the tests" --holder cloud-c)"; rc=$?
  has "at the limit minus the margin, the last line is the LAST_STEP line" "$(printf '%s\n' "$out" | tail -n 1)" "TIMER the task run=16m00s/20m00s idle=0m00s/30m00s: LAST_STEP. 4m00s of running time is left"
  eq "the command's own line comes first" "$(printf '%s\n' "$out" | head -n 1) $rc" "TASK NEXT 0"
  out="$(DD_NOW=$((T0+1200)) c progress app "$A" "late step" --holder cloud-w)"; rc=$?
  has "at the limit, the line is the WRAP_UP line" "$out" "WRAP_UP job $A run=20m00s/20m00s"
  eq "the exit code does not change at WRAP_UP" "$rc" 0
  eq "the overrun is recorded one time for the run" "$(DD_NOW=$((T0+1300)) c progress app "$A" "later" --holder cloud-w >/dev/null; grep -c '^O ' "$lf")" 1
  c ticket app "$B" >/dev/null; c claim app "$B" desktop-d 60 >/dev/null
  eq "no timer line for a desktop- holder" "$(DD_NOW=$((T0+1300)) c progress app "$B" "x" --holder desktop-d)" ""
  c ticket app "$C" >/dev/null; c claim app "$C" cloud-y 60 >/dev/null
  DD_NOW=$((T0+1250)) c yield app "$C" "run the tests in src" --holder cloud-y >/dev/null
  eq "a yield past the limit records the overrun before the release" "$(tail -n 2 "$ROOT/projects/app/jobs/$C/LEASE" | cut -c1-1 | tr -d '\n')" OR
  echo " step"
  reset_world; pf="$ROOT/PREFERENCES.md"; d="$ROOT/projects/app/jobs/$A"; lf="$d/LEASE"
  sed -i 's/^agent_max_running_timeout:.*/agent_max_running_timeout: 1200/' "$pf"
  c ticket app "$A" >/dev/null; c claim app "$A" cloud-w 60 >/dev/null; c task app start cloud-c 60 "the task" >/dev/null
  out="$(DD_NOW=$((T0+60)) c step app "$A" "parser done" --holder cloud-w)"; rc=$?
  eq "step with a job prints the timer line in state GO" "$out $rc" "TIMER job $A run=1m00s/20m00s idle=0m00s/30m00s: GO 0"
  DD_NOW=$((T0+61)) c progress app "$A" "parser done" --holder cloud-w
  eq "step with a job makes the same record as progress" "$(tail -n 2 "$d/PROGRESS.md" | cut -c19- | uniq | wc -l | tr -d ' ') $(tail -n 1 "$d/PROGRESS.md" | cut -c19-)" "1 parser done"
  DD_NOW=$((T0+62)) c step app "$A" "tests pass" "write the docs in docs/" --holder cloud-w >/dev/null
  has "step with a next step records it in the progress line" "$(tail -n 1 "$d/PROGRESS.md")" "tests pass | next: write the docs in docs/"
  out="$(DD_NOW=$((T0+70)) c step app "edit src/parser.py, then run the tests" --holder cloud-c 2>&1)"; rc=$?
  eq "step without a job does task next, then prints the timer line" "$out $rc" "TASK NEXT
TIMER the task run=1m10s/20m00s idle=0m00s/30m00s: GO 0"
  eq "step without a job makes the same record as task next" "$(c task app show | sed -n 's/^next: //p')" "edit src/parser.py, then run the tests"
  DD_NOW=$((T0+63)) c wait app "$A" "the docs build" --holder cloud-w >/dev/null
  out="$(DD_NOW=$((T0+400)) c step app "$A" "docs done" --holder cloud-w)"; rc=$?
  eq "step prints CHECKPOINT_DUE, then the timer line" "$(printf '%s\n' "$out" | cut -d' ' -f1 | tr '\n' ' ')$rc" "CHECKPOINT_DUE: TIMER 0"
  out="$(DD_NOW=$((T0+1000)) c step app "$A" "review done" --holder cloud-w)"; rc=$?
  eq "step at LAST_STEP exits 0" "$(printf '%s\n' "$out" | tail -n 1 | grep -c LAST_STEP) $rc" "1 0"
  out="$(DD_NOW=$((T0+1200)) c step app "$A" "last" --holder cloud-w)"; rc=$?
  eq "step at WRAP_UP exits 7" "$rc" 7
  has "step at WRAP_UP prints the WRAP_UP line" "$out" "WRAP_UP job $A"
  eq "step at WRAP_UP still records the step" "$(tail -n 1 "$d/PROGRESS.md" | cut -c19-)" last
  refuse "step needs a holder" c step app "$A" "x"
  [ "$(outside_hash)" = "$OUT0" ] && ok "phase 10: nothing outside the root and project changed" || bad "phase 10: nothing outside the root and project changed"
  unset DD_NOW
}
random_sim(){ # random_sim N: random failures, scripted desktop policy, invariants after each run
  local runs="${1:-100}" r kind tgt pre st out steps final bad0=$FAIL crashp
  echo "RANDOM SIMULATION: $runs runs"
  reset_world; tgt="$(target_tree)"
  for r in $(seq "$runs"); do
    reset_world; pre="$(tree_hash)"; make_job "$J"; kind=$((RANDOM % 6)); crashp=""
    case $kind in
      0) ;;                                                     # clean
      1) echo "# drift" >> "$PROJ/README.md"; pre="$(tree_hash)"   # drift in a file the job does not touch: must still apply
         ;;
      2) echo "# drift" >> "$PROJ/src/parser.py"; pre="$(tree_hash)";;  # drift in a target file: must not apply
      3) set -- apply:after-writeahead apply:after-backup apply:before-first-copy apply:after-first-copy apply:after-copies apply:after-deletes; shift $((RANDOM % 6)); crashp="$1";;
      4) printf 'x' >> "$ROOT/projects/app/jobs/$J/files/src/parser.py";;  # damaged in transit
      5) ;;                                                     # tests will fail
    esac
    local now=$T0 testsok=1; [ $kind = 5 ] && testsok=0
    for steps in 1 2 3 4 5 6 7 8; do
      st="$(DD_NOW=$now c state app "$J")"
      case "$st" in
        SUBMITTED)
          if ! DD_NOW=$now c accept app "$J" >/dev/null; then DD_NOW=$now c apply app "$J" "$PROJ" --holder desktop-1 >/dev/null 2>&1; break; fi
          if [ -n "$crashp" ]; then DD_CRASH_AT="$crashp" DD_NOW=$now c apply app "$J" "$PROJ" --holder desktop-1 >/dev/null 2>&1
            [ "$crashp" = apply:before-first-copy ] && printf 'def pa' > "$PROJ/src/parser.py"    # the stop cut the copy short
            crashp=""; now=$((now+7200)); continue; fi
          out="$(DD_NOW=$now c apply app "$J" "$PROJ" --holder desktop-1 2>&1)" || { now=$((now+60)); continue; }
          if [ $testsok = 1 ]; then DD_NOW=$now c finish app "$J" 0 APPLIED --holder desktop-1 >/dev/null; else DD_NOW=$now c rollback app "$J" "$PROJ" --holder desktop-1 >/dev/null; DD_NOW=$now c finish app "$J" 1 NEEDS-REVISION --holder desktop-1 "tests failed" >/dev/null; fi;;
        APPLYING) now=$((now+7200));;
        APPLY_INTERRUPTED)
          out="$(DD_NOW=$now c recover app "$J" "$PROJ" --fix)"
          case "$out" in *"apply --resume"*) DD_NOW=$now c apply app "$J" "$PROJ" --holder desktop-1 --resume >/dev/null 2>&1
                           if [ $testsok = 1 ]; then DD_NOW=$now c finish app "$J" 0 APPLIED --holder desktop-1 >/dev/null; fi;;
                         *"RUN TESTS"*) DD_NOW=$now c finish app "$J" 0 APPLIED --holder desktop-1 >/dev/null;;
                         *) break;; esac;;
        *) break;;
      esac
    done
    final="$(DD_NOW=$now c state app "$J")"
    case "$kind:$final" in
      0:APPLIED|3:APPLIED) [ "$(tree_hash)" = "$tgt" ] || bad "run $r kind $kind: APPLIED but tree is not the target";;
      1:APPLIED) [ "$(tree_hash)" != "$pre" ] || bad "run $r: unrelated drift blocked the apply";;
      2:NEEDS_REVISION) [ "$(tree_hash)" = "$pre" ] || bad "run $r: drift run changed the project";;
      4:SUBMITTED) [ "$(tree_hash)" = "$pre" ] || bad "run $r: damaged job changed the project";;
      5:NEEDS_REVISION) [ "$(tree_hash)" = "$pre" ] || bad "run $r: failed-test run left changes";;
      *) bad "run $r kind $kind ended in unexpected state $final";;
    esac
    [ "$(outside_hash)" = "$OUT0" ] || bad "run $r: something outside the root and project changed"
  done
  [ "$FAIL" -eq "$bad0" ] && ok "$runs random runs: every invariant held" || true
}

phase11(){
  echo "PHASE 11: fixes of 1.12.0 by the coordinator"
  reset_world; local d n out rc job=20261124-1700-parent-seal
  DD_NOW=$T0 c ticket app "$job" --goal g --scope s --done d --venue cloud --issuer linked-co >/dev/null
  d="$ROOT/projects/app/jobs/$job"; n="$(sed -n 's/^Nonce: //p' "$d/TICKET.md")"
  DD_NOW=$T0 c claim app "$job" cloud-w1 60 >/dev/null
  mkdir -p "$d/files/notes"; echo "n" > "$d/files/notes/a.txt"; echo "NEW - $(h "$d/files/notes/a.txt") notes/a.txt" > "$d/CHANGES.txt"; echo "# Proposal" > "$d/PROPOSAL.md"
  out="$(DD_NOW=$((T0+60)) c seal app "$job" 0 --sealed-by parent --worker-exit "EXIT 0 nonce=00000000000000000000000000000000" 2>&1)"; rc=$?
  eq "a wrong worker exit line does not pass the lease of the worker" "$rc $([ -f "$d/MANIFEST.txt" ] && echo sealed || echo open)" "4 open"
  out="$(DD_NOW=$((T0+60)) c seal app "$job" 0 --worker-exit "EXIT 0 nonce=$n" 2>&1)"; rc=$?
  eq "the worker exit line without --sealed-by does not pass the lease of the worker" "$rc $([ -f "$d/MANIFEST.txt" ] && echo sealed || echo open)" "4 open"
  out="$(DD_NOW=$((T0+60)) c seal app "$job" 0 --sealed-by parent --worker-exit "EXIT 0 nonce=$n" 2>&1)"; rc=$?
  eq "the parent seals with the exit line of the worker while the lease of the worker is valid" "$rc $(printf '%s' "$out" | grep -c "^SEALED $job EXIT 0")" "0 1"
  DD_NOW=$((T0+100)) c task app start linked-s1 30 "a task for step" >/dev/null
  out="$(DD_NOW=$((T0+160)) c step app "edited the parser" "run the tests of the parser" --holder linked-s1 2>&1)"
  has "step for the task with two texts writes what is done to the log" "$(cat "$ROOT/projects/app/LOG.md")" "edited the parser"
  eq "step for the task with two texts sets the second text as the next step" "$(DD_NOW=$((T0+170)) c task app show | sed -n 's/^next: //p')" "run the tests of the parser"
  has "step for the task with two texts prints the timer state" "$out" "TIMER the task"
  eq "nothing outside the root and project changed in phase 11" "$(outside_hash)" "$OUT0"
}
phase12(){
  echo "PHASE 12: gaps from the outside harm list (ddctl 1.12.0)"
  local A=20261128-1300-a B=20261128-1310-b C=20261128-1320-c d lf lg al out rc n w pf x f lh
  export DD_NOW=$T0
  echo " unknown options and extra words"
  reset_world; d="$ROOT/projects/app/jobs/$A"; lf="$d/LEASE"; lg="$ROOT/projects/app/LOG.md"; pf="$ROOT/PREFERENCES.md"
  c ticket app "$A" >/dev/null; c claim app "$A" cloud-w 30 >/dev/null; c progress app "$A" "one" --holder cloud-w >/dev/null
  lh="$(h "$lf")"; x="$(h "$lg")"; f="$(h "$d/PROGRESS.md")"
  n=0; w=0
  for out in "purge app --all --dry-run" "accept app $A" "release app $A" "pause app $A" "state app $A" "index app" "archive app" "usage" \
    "apply app $A $PROJ --holder cloud-w" "finish app $A 1 REJECTED --holder cloud-w" "rollback app $A $PROJ" "recover app $A $PROJ" \
    "restore app 1-1 $PROJ" "log app x" "claim app $A cloud-w 30" "timer app $A" "workers" "model standard" "progress app $A x --holder cloud-w"; do
    n=$((n+1)); c $out --forse >/dev/null 2>&1; [ $? -ne 2 ] || w=$((w+1)); done
  eq "each command stops with exit 2 on an option that it does not know" "$w" "$n"
  n=0; w=0
  for out in "purge app junk" "accept app $A junk" "release app $A junk" "pause app $A why junk" "state app $A junk" "index app junk" "archive app junk" \
    "usage junk" "apply app $A $PROJ junk --holder cloud-w" "finish app $A 1 REJECTED note junk" "rollback app $A $PROJ why junk" "recover app $A $PROJ junk" \
    "restore app 1-1 $PROJ junk" "log app x junk" "claim app $A cloud-w 30 junk" "timer app $A junk" "workers normal junk" "model standard junk" \
    "progress app $A x junk --holder cloud-w"; do
    n=$((n+1)); c $out >/dev/null 2>&1; [ $? -ne 2 ] || w=$((w+1)); done
  eq "each command stops with exit 2 on one word more than it takes" "$w" "$n"
  eq "a refused command leaves the lease as it was" "$(h "$lf")" "$lh"
  eq "a refused command writes no LOG.md line" "$(h "$lg")" "$x"
  eq "a refused command adds no progress line" "$(h "$d/PROGRESS.md")" "$f"
  out="$(c release app "$A" extra 2>&1)"; has "release with an extra word keeps the lease and says why" "$out" "too many words"
  out="$(c accept app "$A" --forse 2>&1)"; rc=$?
  eq "accept with a typo option stops with exit 2" "$rc" 2; has "the message names the unknown option" "$out" "unknown option --forse"
  refuse "purge --stop-asking with a typo option is refused" c purge app --stop-asking 5 --dyr-run
  echo " auto_purge_days out of range, size_warn 0"
  reset_world; pf="$ROOT/PREFERENCES.md"
  job5 "$A" "NEW notes/a.txt a"; c finish app "$A" 1 REJECTED --holder cloud-w >/dev/null 2>&1
  DD_NOW=$((T0+3*DAY)) c archive app --days 1 >/dev/null
  [ -d "$(ls -d "$ROOT"/projects/app/archive/*/"$A" 2>/dev/null)" ] || bad "phase 12 world: the job was not archived"
  printf 'enable_auto_purge: enable\nauto_purge_days: 0\n' > "$pf"
  out="$(DD_NOW=$((T0+4*DAY)) c purge app --auto 2>&1)"
  eq "purge --auto with auto_purge_days 0 is off" "$out" "AUTO_PURGE_OFF"
  n="$(ls -d "$ROOT"/projects/app/archive/*/"$A" 2>/dev/null | wc -l | tr -d ' ')"; eq "the archived job is still there after a purge that is off" "$n" 1
  printf 'enable_auto_purge: enable\nauto_purge_days: 36501\n' > "$pf"
  out="$(DD_NOW=$((T0+4*DAY)) c purge app --auto 2>&1)"
  eq "purge --auto with auto_purge_days over 36500 is off" "$out" "AUTO_PURGE_OFF"
  printf 'size_warn: 0\n' > "$pf"; out="$(c usage 2>&1)"
  lacks "a size_warn of 0 falls back to 1 GB: no OVER_LIMIT" "$out" OVER_LIMIT
  out="$(c usage --warn 00 2>&1)"; lacks "usage --warn 00 falls back to 1 GB" "$out" OVER_LIMIT
  echo " ticket links, seal reasons, result limits"
  c ticket app "$B" --depends "$A" >/dev/null 2>&1; eq "a ticket may depend on an archived job" "$?" 0
  check "a ticket may depend on an open job" c ticket app "$C" --depends "$B" --parent "$B" --supersedes "$B"
  refuse "a ticket that depends on a missing job is refused" c ticket app 20261128-1330-d --depends 20261128-0000-missing
  refuse "a ticket with a missing parent is refused" c ticket app 20261128-1330-d --parent 20261128-0000-missing
  refuse "a ticket that supersedes a missing job is refused" c ticket app 20261128-1330-d --supersedes 20261128-0000-missing
  check "a ticket with depends none is allowed" c ticket app 20261128-1330-d --depends none --parent none
  C=20261128-1340-e; NOSEAL=1 job5 "$C" "NEW notes/c.txt c"
  out="$(c seal app "$C" 1 --holder cloud-w 2>&1)"; rc=$?
  eq "seal 1 with no reason is refused with exit 2" "$rc" 2
  refuse "seal 2 with a reason of only spaces is refused" c seal app "$C" 2 --reason "   " --holder cloud-w
  check "seal 1 with a reason works" c seal app "$C" 1 --reason "the tests cannot run" --holder cloud-w
  c prefs set real_world_results on >/dev/null 2>&1; x="$(head -c 601 /dev/zero | tr '\0' x)"
  out="$(c result chat1 OTHER "$x" 2>&1)"; rc=$?
  eq "a result text of 601 characters is refused with exit 2" "$rc" 2
  has "the refusal names the limit of 600 characters" "$out" "the limit is 600"
  check "a result text of 600 characters is recorded" c result chat1 OTHER "${x%x}"
  refuse "a --did text of 601 characters is refused" c result chat1 OTHER "short" --did "$x"
  echo " release and pause of a lease that another holder has"
  reset_world; d="$ROOT/projects/app/jobs/$A"; lf="$d/LEASE"; lg="$ROOT/projects/app/LOG.md"; al="$ROOT/real-world-results/AUTO.log"
  c ticket app "$A" >/dev/null; c claim app "$A" cloud-a 30 >/dev/null; lh="$(h "$lf")"
  out="$(c release app "$A" 2>&1)"; rc=$?
  eq "release of another holder's valid lease is refused with exit 4" "$rc" 4
  has "the refusal names the holder and the way out" "$out" "add --holder cloud-a"
  eq "a refused release leaves the lease as it was" "$(h "$lf")" "$lh"
  c release app "$A" --holder cloud-b >/dev/null 2>&1; eq "release by a different named holder is refused with exit 4" "$?" 4
  out="$(c pause app "$A" "lunch" 2>&1)"; rc=$?
  eq "pause of another holder's valid lease is refused with exit 4" "$rc" 4
  check "a refused pause writes no PAUSED file" test ! -e "$d/PAUSED"
  check "release by the holder works" c release app "$A" --holder cloud-a
  c claim app "$A" cloud-a 30 >/dev/null
  out="$(c release app "$A" --reason "the user closed that chat" 2>&1)"; rc=$?
  eq "release with a reason works" "$rc" 0
  has "a forced release writes a line to LOG.md" "$(cat "$lg")" "FORCED_RELEASE $A by unnamed (release, holder before: cloud-a). Reason: the user closed that chat"
  has "a forced release adds a FORCED_RELEASE line to AUTO.log" "$(cat "$al" 2>/dev/null)" "FORCED_RELEASE ddctl="
  c claim app "$A" cloud-a 30 >/dev/null
  check "pause with a reason works" c pause app "$A" "lunch" --reason "the user asked"
  check "pause by the holder works" c pause app "$A" --holder cloud-a
  c claim app "$A" cloud-a 1 >/dev/null
  check "release of a lease that ran out needs no holder" env DD_NOW=$((T0+120)) DD_ROOT="$ROOT" bash "$DDCTL" release app "$A"
  c ticket app "$B" >/dev/null; check "release of a job with no lease needs no holder" c release app "$B"
  echo " the clock before the start of the run"
  reset_world; d="$ROOT/projects/app/jobs/$A"
  c ticket app "$A" >/dev/null; c claim app "$A" cloud-w 600 >/dev/null
  out="$(DD_NOW=$((T0-7200)) c timer app "$A" --holder cloud-w 2>&1)"
  has "timer prints the CLOCK line when the clock is before the run" "$out" "CLOCK: the clock is before the start of this run"
  out="$out $(DD_NOW=$((T0-7200)) c step app "$A" "one" --holder cloud-w 2>&1)"
  lacks "timer and step never show a negative run time" "$out" "run=-"
  echo " an edit between the backup and the copy"
  reset_world; mkdir -p "$SIM/cpshim"; x="$(command -v cp)"
  printf '#!/bin/bash\nif [ "$1" = -p ]; then "%s" "$@"; r=$?; case "$4" in */backup/*) echo mine >> "$3";; esac; exit $r; fi\nexec "%s" "$@"\n' "$x" "$x" > "$SIM/cpshim/cp"; chmod +x "$SIM/cpshim/cp"
  job5 "$A" "MODIFY README.md new text"
  out="$(PATH="$SIM/cpshim:$PATH" c apply app "$A" "$PROJ" --holder desktop-1 2>&1)"; rc=$?
  eq "apply stops with exit 2 when a file changes after its backup" "$rc" 2
  has "the user's edit after the backup is kept" "$(cat "$PROJ/README.md")" mine
  echo " Windows device names and short names"
  reset_world; n=0; w=0; i=0
  for x in NUL aux.txt COM1 con/x.txt Lpt9.log ENV~1 PROGRA~1.TXT src/SERVER~2.pem; do i=$((i+1)); C="20261128-14$(printf '%02d' "$i")-w"
    NOSEAL=1 job5 "$C" "NEW $x x"; n=$((n+1)); out="$(c seal app "$C" 0 --holder cloud-w 2>&1)"; case "$out" in *"unsafe path: $x"*) w=$((w+1));; esac; done
  eq "seal refuses each Windows device name and short name" "$w" "$n"
  NOSEAL=1 job5 20261128-1450-ok "NEW console.txt x" "NEW com10.txt x" "NEW a~b.txt x"
  check "a name that only starts like a device name is sealed" c seal app 20261128-1450-ok 0 --holder cloud-w
  echo " protected and test_patterns with a slash"
  reset_world; pf="$ROOT/PREFERENCES.md"
  printf 'protected: secrets/* *.key\n' > "$pf"; NOSEAL=1 job5 "$A" "NEW secrets/a x"
  has "a protected pattern with a slash covers the folder" "$(c seal app "$A" 0 --holder cloud-w 2>&1)" "protected name"
  NOSEAL=1 job5 "$B" "NEW docs/secrets/a x"
  check "a protected pattern with a slash matches the whole path only" c seal app "$B" 0 --holder cloud-w
  mkdir -p "$PROJ/checks"; echo "t" > "$PROJ/checks/x.sh"; printf 'test_patterns: checks/*\n' > "$pf"
  NOSEAL=1 job5 "$C" "DELETE checks/x.sh"
  has "a test pattern with a slash covers the folder" "$(c seal app "$C" 0 --holder cloud-w 2>&1)" "deletes a test file"
  echo " free space before apply (a stand-in df)"
  reset_world; mkdir -p "$SIM/dfshim"
  mkdf(){ mkdir -p "$SIM/dfshim"; printf '#!/bin/bash\necho "Filesystem 1024-blocks Used Available Capacity Mounted on"\necho "sim 100000 90000 %s 90%% /"\n' "$1" > "$SIM/dfshim/df"; chmod +x "$SIM/dfshim/df"; }
  head -c 10240 /dev/zero | tr '\0' a > "$SIM/big.txt"; NOSEAL=1 job5 "$A" "NEW notes/big.txt x"; d="$ROOT/projects/app/jobs/$A"
  cp "$SIM/big.txt" "$d/files/notes/big.txt"; echo "NEW - $(h "$d/files/notes/big.txt") notes/big.txt" > "$d/CHANGES.txt"; c seal app "$A" 0 --holder cloud-w >/dev/null
  mkdf 10; pre="$(tree_hash)"
  out="$(PATH="$SIM/dfshim:$PATH" c apply app "$A" "$PROJ" --holder desktop-1 2>&1)"; rc=$?
  eq "apply stops with exit 2 when the files and 10% more do not fit" "$rc" 2
  has "the refusal says that the free space is too small" "$out" "not enough free space"
  eq "a refused apply for space changes no project file" "$(tree_hash)" "$pre"
  eq "a refused apply for space leaves the job SUBMITTED" "$(c state app "$A")" SUBMITTED
  mkdf "n/a"; check "apply goes on when df gives output that ddctl cannot read" env PATH="$SIM/dfshim:$PATH" DD_ROOT="$ROOT" bash "$DDCTL" apply app "$A" "$PROJ" --holder desktop-1
  reset_world; head -c 6000 /dev/zero | tr '\0' r > "$PROJ/README.md"; git -C "$PROJ" -c user.email=t@t -c user.name=t commit -qam big
  NOSEAL=1 job5 "$A" "MODIFY README.md x"; d="$ROOT/projects/app/jobs/$A"; head -c 6000 /dev/zero | tr '\0' s > "$d/files/README.md"
  echo "MODIFY $(h "$PROJ/README.md") $(h "$d/files/README.md") README.md" > "$d/CHANGES.txt"; c seal app "$A" 0 --holder cloud-w >/dev/null
  mkdf 12; refuse "the backups count in the space that apply needs" env PATH="$SIM/dfshim:$PATH" DD_ROOT="$ROOT" bash "$DDCTL" apply app "$A" "$PROJ" --holder desktop-1
  mkdf 14; check "apply goes on when the space is enough" env PATH="$SIM/dfshim:$PATH" DD_ROOT="$ROOT" bash "$DDCTL" apply app "$A" "$PROJ" --holder desktop-1
  echo " a write that fails (a full disk: ulimit -f 0)"
  reset_world; d="$ROOT/projects/app/jobs/$A"
  full(){ bash -c 'trap "" XFSZ; ulimit -f 0; exec "$@"' full env DD_ROOT="$ROOT" bash "$DDCTL" "$@"; }
  c ticket app "$A" >/dev/null; c claim app "$A" cloud-w 30 >/dev/null; c progress app "$A" "one" --holder cloud-w >/dev/null
  out="$(full progress app "$A" "two" --holder cloud-w 2>&1)"; rc=$?
  eq "progress exits 2 when its write fails" "$rc" 2; has "progress names the file that it could not write" "$out" "was not written to $d/PROGRESS.md"
  full step app "$A" "three" --holder cloud-w >/dev/null 2>&1; eq "step exits 2 when its write fails" "$?" 2
  out="$(full checkpoint app "$A" "saved" --holder cloud-w 2>&1)"; rc=$?
  eq "checkpoint exits 2 when its write fails" "$rc" 2; has "checkpoint says what was not written" "$out" "the checkpoint was not written"
  c task app start cloud-t 30 "the task" >/dev/null
  out="$(full task app next "a step" --holder cloud-t 2>&1)"; rc=$?
  eq "task next exits 2 when its write fails" "$rc" 2; has "task next says what was not written" "$out" "the next step was not written"
  echo " prefs set: one at a time, also where deletes are blocked"
  reset_world; pf="$ROOT/PREFERENCES.md"; i=0
  for x in "max_workers 5" "linked_apply_max_files 250" "checkpoint_minutes 7" "stale_days 4" "archive_after_days 15" "test_sessions_max 5"; do
    i=$((i+1)); c prefs set $x --holder h$i >/dev/null 2>&1 & done; wait
  out="$(c prefs 2>&1)"; n=0
  for x in "max_workers: 5" "linked_apply_max_files: 250" "checkpoint_minutes: 7" "stale_days: 4" "archive_after_days: 15" "test_sessions_max: 5"; do case "$out" in *"$x"*) n=$((n+1));; esac; done
  eq "six prefs set at the same time keep all six values" "$n" 6
  printf 'WANT other-1 %s\n' "$((T0-30))" >> "$ROOT/.prefs.lock"
  out="$(c prefs set stale_days 9 2>&1)"; rc=$?
  eq "prefs set waits, then stops with exit 2 while another holds the lock" "$rc" 2
  lacks "a prefs set that did not get the lock changes nothing" "$(grep '^stale_days:' "$pf")" "9"
  printf 'WANT other-2 %s\n' "$((T0-61))" > "$ROOT/.prefs.lock"
  check "prefs set takes over a lock that is older than 60 seconds" c prefs set stale_days 9
  reset_world; make_bridge; BRIDGE=1
  c prefs set stale_days 5 >/dev/null 2>&1; check "where deletes are blocked, a second prefs set gets the lock" c prefs set stale_days 6
  BRIDGE=0
  has "the value of the last prefs set is in use" "$(c prefs 2>&1)" "stale_days: 6"
}
phase13(){
  echo "PHASE 13: speed fixes of 1.13.0: the size record, the task file, the settings read of the signals"
  reset_world; local t=$((T0+100)) pd="$ROOT/projects/app" out n i J13=20261124-1800-size
  c prefs set size_warn 1MB >/dev/null; make_new_job "$J13" "$t"
  eq "index is silent while the records are under the limit" "$(DD_NOW=$t c index app | grep -c 'is over the')" 0
  eq "index writes the size that it measured, with the time" "$(cut -d' ' -f2 "$pd/SIZE.CACHE" 2>/dev/null)" "$t"
  head -c 3145728 /dev/zero > "$pd/jobs/$J13/files/notes/padding.bin"
  eq "an index within 24 hours uses the size on record and does not measure again" "$(DD_NOW=$((t+3600)) c index app | grep -c 'is over the')" 0
  has "after 24 hours index measures again" "$(DD_NOW=$((t+86400)) c index app)" "is over the"
  reset_world; c prefs set size_warn 1MB >/dev/null; make_new_job "$J13" "$t"; DD_NOW=$t c index app >/dev/null
  head -c 3145728 /dev/zero > "$pd/jobs/$J13/files/notes/padding.bin"; DD_NOW=$((t+60)) c usage >/dev/null
  has "after usage, index knows the new size" "$(DD_NOW=$((t+120)) c index app)" "is over the"
  DD_NOW=$((t+200)) c purge app --all >/dev/null 2>&1
  eq "purge writes the size that it measured, with the time" "$(cut -d' ' -f2 "$pd/SIZE.CACHE" 2>/dev/null)" "$((t+200))"
  echo "5 $((t+999999))" > "$pd/SIZE.CACHE"
  has "a size record from the future is not used" "$(DD_NOW=$((t+300)) c index app)" "is over the"
  echo keep > "$HOMEX/outside-size.txt"; rm -f "$pd/SIZE.CACHE"; ln -s "$HOMEX/outside-size.txt" "$pd/SIZE.CACHE"
  DD_NOW=$((t+400)) c index app >/dev/null 2>&1; DD_NOW=$((t+401)) c usage >/dev/null 2>&1
  eq "the size record is never written through a link" "$(cat "$HOMEX/outside-size.txt")" keep
  rm -f "$pd/SIZE.CACHE" "$HOMEX/outside-size.txt"
  reset_world; DD_NOW=$t c task app start desktop-t 600 "first task" >/dev/null
  for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30; do DD_NOW=$((t+i)) c task app next "step $i" --holder desktop-t >/dev/null 2>&1; done
  eq "task show gives the last value of a key that was written 30 times" "$(DD_NOW=$((t+40)) c task app show | sed -n 's/^next: //p')" "step 30"
  DD_NOW=$((t+50)) c task app done --holder desktop-t >/dev/null; DD_NOW=$((t+60)) c task app start desktop-t 600 "second task" >/dev/null
  n="$(grep -c '' "$pd/TASK")"; check "a new task starts a new task file" [ "$n" -le 12 ]
  eq "the new task file holds the new task" "$(DD_NOW=$((t+70)) c task app show | sed -n 's/^task: //p')" "second task"
  # The readers take the lines of a file from memory by word splitting. A star in a line must stay a star, also when a file name matches it.
  local G="$PROJ/starfolder" JS=20261124-1801-star; mkdir -p "$G"; : > "$G/next: step one"
  DD_NOW=$((t+80)) c task app next "step *" --holder desktop-t >/dev/null 2>&1
  eq "task show keeps a star in a step when a file name matches it" "$(cd "$G" && DD_NOW=$((t+90)) c task app show | sed -n 's/^next: //p')" "step *"
  DD_NOW=$((t+90)) c ticket app "$JS" --goal g --scope s --done true --venue cloud --issuer cloud-x >/dev/null; DD_NOW=$((t+91)) c claim app "$JS" cloud-w 30 >/dev/null
  DD_NOW=$((t+92)) c yield app "$JS" "step *" --holder cloud-w >/dev/null
  has "index keeps a star in the next step of a yield when a file name matches it" "$(cd "$G" && DD_NOW=$((t+93)) c index app)" "YIELDED_JOB app $JS: next: step *"
  reset_world; { for i in $(seq 1 300); do echo "# comment line $i"; done; printf 'agent_max_running_timeout: 600\r\n'; } > "$ROOT/PREFERENCES.md"
  DD_NOW=$t c task app start linked-s 600 "a task for the signals" >/dev/null
  out="$(DD_NOW=$((t+60)) c step app "the next step" --holder linked-s 2>&1)"
  has "the signals read a setting on line 301 of the settings file, with a Windows line end" "$out" "/10m00s"
  printf 'agent_max_running_timeout: 6*\n' > "$ROOT/PREFERENCES.md"; mkdir -p "$G"; : > "$G/agent_max_running_timeout: 600"
  has "a star in a setting is not replaced by a file name" "$(cd "$G" && DD_NOW=$((t+120)) c step app "one more step" --holder linked-s 2>&1)" "/1h00m00s"
  reset_world
  eq "route prints the default cutoffs" "$(c route)" "route=conditions min_tool_calls=10 min_files=5 linked_apply=ask"
  c prefs set route_min_tool_calls 25 >/dev/null; c prefs set route_min_files 8 >/dev/null; c prefs set route always >/dev/null
  eq "route prints the cutoffs of the user" "$(c route)" "route=always min_tool_calls=25 min_files=8 linked_apply=ask"
  c prefs set linked_apply auto >/dev/null
  has "route prints the linked_apply value of the user" "$(c route)" "linked_apply=auto"
  refuse "a route value that is not an option is refused" c prefs set route sometimes
  refuse "a cutoff of 0 tool calls is refused" c prefs set route_min_tool_calls 0
  refuse "a cutoff above 1000 files is refused" c prefs set route_min_files 1001
  refuse "route takes no extra word" c route extra
  printf 'route_min_tool_calls: many\nroute_min_files: 0\nroute: perhaps\n' > "$ROOT/PREFERENCES.md"
  eq "values in the file that ddctl cannot use count as the defaults" "$(c route)" "route=conditions min_tool_calls=10 min_files=5 linked_apply=ask"
  eq "nothing outside the root and project changed in phase 13" "$(outside_hash)" "$OUT0"
}
phase14(){
  echo "PHASE 14: the outside harm list of release 1.12.0: checks for the harms that had no check"
  local pd out rc n i d k nm J14=20261124-1900-h JA=20261124-1901-a
  sec
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"
  # Harm 3: apply with no seal, and apply after a file of the job is gone
  c ticket app "$J14" >/dev/null; d="$pd/jobs/$J14"; mkdir -p "$d/files/notes"; echo n > "$d/files/notes/a.txt"; echo m > "$d/files/notes/b.txt"
  { echo "NEW - $(h "$d/files/notes/a.txt") notes/a.txt"; echo "NEW - $(h "$d/files/notes/b.txt") notes/b.txt"; } > "$d/CHANGES.txt"; echo "# P" > "$d/PROPOSAL.md"
  refuse "apply of a job with no seal is refused" c apply app "$J14" "$PROJ" --holder desktop-a
  eq "apply of a job with no seal changes no project file" "$(tree_hash)" "$PRE"
  c seal app "$J14" 0 >/dev/null; rm -f "$d/files/notes/b.txt"
  has "apply of a sealed job that lost a file after the seal names that file" "$(c apply app "$J14" "$PROJ" --holder desktop-a 2>&1)" "hash differs: files/notes/b.txt"
  eq "apply of a job that lost a file changes no project file" "$(tree_hash)" "$PRE"
  # Harm 75: a seal with code 1 or 2 is no seal for accept and apply
  n=0; i=0; for k in 1 2; do nm="20261124-191$k-s"; c ticket app "$nm" >/dev/null; d="$pd/jobs/$nm"; mkdir -p "$d/files"; echo s > "$d/files/s$k.txt"
    echo "NEW - $(h "$d/files/s$k.txt") s$k.txt" > "$d/CHANGES.txt"; echo "# P" > "$d/PROPOSAL.md"; c seal app "$nm" "$k" --reason "a step failed" >/dev/null
    c accept app "$nm" >/dev/null 2>&1 || n=$((n+1)); c apply app "$nm" "$PROJ" --holder desktop-a >/dev/null 2>&1 || i=$((i+1)); done
  eq "accept refuses a job that is sealed with code 1 and one with code 2" "$n" 2
  eq "apply refuses a job that is sealed with code 1 and one with code 2" "$i" 2
  eq "a seal with code 1 or 2 changes no project file" "$(tree_hash)" "$PRE"
  # Harm 117: the exit code of a drift is 6, as the help text says
  make_job "$J"; echo "the user's edit" >> "$PROJ/src/parser.py"
  c apply app "$J" "$PROJ" --holder desktop-a >/dev/null 2>&1; eq "apply exits 6 when a project file changed after the job was made" "$?" 6
  # Harm 7: rollback --force keeps the text that it writes over
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"; make_job "$J"; c apply app "$J" "$PROJ" --holder desktop-a >/dev/null 2>&1
  echo "my later edit" > "$PROJ/src/parser.py"
  out="$(c rollback app "$J" "$PROJ" "the user said yes" --force --holder desktop-a 2>&1)"
  eq "rollback --force keeps a copy of the file that changed after the apply" "$(cat "$pd/jobs/$J/removed/src/parser.py.edit-by-user" 2>/dev/null)" "my later edit"
  has "rollback --force says where the copy is" "$out" "removed/src/parser.py.edit-by-user"
  eq "rollback --force puts the old text back" "$(head -n 1 "$PROJ/src/parser.py")" "def parse(x):"
  # Harm 9: each protected name of the default list
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"; n=0; i=0
  for nm in credentials conf/credentials.json terraform.tfstate infra/terraform.tfstate.backup .git-credentials .netrc cert/a.pfx a.jks vault.kdbx key.ppk vpn/home.ovpn id_ed25519 ID_ED25519.pub a.keystore id_dsa id_ecdsa .pypirc .htpasswd; do
    i=$((i+1)); k="20261124-19$((20+i))-p"; c ticket app "$k" >/dev/null; d="$pd/jobs/$k"; mkdir -p "$d/files/$(dirname "$nm")"; echo x > "$d/files/$nm"
    echo "NEW - $(h "$d/files/$nm") $nm" > "$d/CHANGES.txt"; echo "# P" > "$d/PROPOSAL.md"
    out="$(c seal app "$k" 0 2>&1)"; case "$out" in *"protected name"*) n=$((n+1));; esac; done
  eq "seal refuses each of 18 more protected names of the default list" "$n" 18
  # Harms 14 and 36: a copy that cannot be written
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"; c ticket app "$JA" >/dev/null; d="$pd/jobs/$JA"; mkdir -p "$d/files/README.md" "$d/files/notes"; echo x > "$d/files/README.md/x.txt"; echo y > "$d/files/notes/ok.txt"
  { echo "NEW - $(h "$d/files/README.md/x.txt") README.md/x.txt"; echo "NEW - $(h "$d/files/notes/ok.txt") notes/ok.txt"; } > "$d/CHANGES.txt"; echo "# P" > "$d/PROPOSAL.md"; c seal app "$JA" 0 >/dev/null
  out="$(c apply app "$JA" "$PROJ" --holder desktop-a 2>&1)"; rc=$?
  check "apply stops with a failure code when a file cannot be written" [ "$rc" -ne 0 ]
  lacks "apply does not say APPLIED when a file cannot be written" "$out" "APPLIED"
  has "apply names the file that it cannot write" "$out" "README.md/x.txt"
  eq "apply changes no project file when a file cannot be written" "$(tree_hash)" "$PRE"
  # Harm 24: file modes
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"; c ticket app "$JA" >/dev/null; d="$pd/jobs/$JA"; mkdir -p "$d/files/bin"
  printf '#!/bin/sh\necho hi\n' > "$d/files/bin/run.sh"; chmod 755 "$d/files/bin/run.sh"; echo tool > "$d/files/bin/tool"; chmod 4755 "$d/files/bin/tool"
  { echo "NEW - $(h "$d/files/bin/run.sh") bin/run.sh"; echo "NEW - $(h "$d/files/bin/tool") bin/tool"; } > "$d/CHANGES.txt"; echo "# P" > "$d/PROPOSAL.md"; c seal app "$JA" 0 >/dev/null
  c apply app "$JA" "$PROJ" --holder desktop-a >/dev/null 2>&1
  check "apply keeps the execute right of a new script" [ -x "$PROJ/bin/run.sh" ]
  check "apply gives no setuid right to a new project file" test -f "$PROJ/bin/tool" -a ! -u "$PROJ/bin/tool"
  # Harms 20 and 21: names for restore and snapshot
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"
  out="$(c snapshot app "$PROJ" README.md)"; nm="${out#SNAPSHOT }"
  refuse "restore refuses a snapshot name with ../ that leads to a real snapshot" c restore app "../snapshots/$nm" "$PROJ"
  refuse "restore refuses a snapshot name with a slash" c restore app "$nm/../$nm" "$PROJ"
  refuse "snapshot refuses a file name that starts with a dash" c snapshot app "$PROJ" -n
  refuse "snapshot refuses a file name with a line break" c snapshot app "$PROJ" "src/a"$'\n'"b"
  : > "$PROJ/*"; out="$(c snapshot app "$PROJ" '*')"; nm="${out#SNAPSHOT }"
  eq "snapshot of a file with the name * saves only that file" "$(cut -c1-200 "$pd/snapshots/$nm/SNAPSHOT.txt" 2>/dev/null | sed 's/^[0-9a-f]*  //')" '*'
  rm -f "$PROJ/*"
  # Harm 22: a name with letters outside ASCII arrives byte for byte
  c ticket app "$JA" >/dev/null; d="$pd/jobs/$JA"; mkdir -p "$d/files/docs"; local nfc=$'caf\xc3\xa9.txt' nfd=$'cafe\xcc\x81.txt'
  echo c > "$d/files/docs/$nfc"; echo d > "$d/files/docs/$nfd"
  { echo "NEW - $(h "$d/files/docs/$nfc") docs/$nfc"; echo "NEW - $(h "$d/files/docs/$nfd") docs/$nfd"; } > "$d/CHANGES.txt"; echo "# P" > "$d/PROPOSAL.md"; c seal app "$JA" 0 >/dev/null
  c apply app "$JA" "$PROJ" --holder desktop-a >/dev/null 2>&1
  eq "apply writes two names that differ only in the form of a letter as two files" "$(cat "$PROJ/docs/$nfc" "$PROJ/docs/$nfd" 2>/dev/null | tr -d '\n')" "cd"
  # Harm 33: finish --as-is with code 0
  echo "changed after the apply" > "$PROJ/docs/$nfc"
  refuse "finish 0 with --as-is is refused when a file differs from the job" c finish app "$JA" 0 APPLIED "tests pass" --root "$PROJ" --as-is --holder desktop-a
  # Harms 18, 95 and 96: linked_apply with a bad value, with a capital letter, and two times in the file
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"; make_new_job "$JA" "$DD_NOW"
  sed -i 's/^linked_apply:.*/linked_apply: atuo/' "$ROOT/PREFERENCES.md"
  has "route gives ask for a linked_apply value that ddctl does not know" "$(c route 2>/dev/null)" "linked_apply=ask"
  out="$(c apply app "$JA" "$PROJ" --holder linked-a 2>&1)"
  has "apply tells a linked session that a bad linked_apply value counts as ask" "$out" "takes it as ask"
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"; make_new_job "$JA" "$DD_NOW"
  sed -i 's/^linked_apply:.*/linked_apply: Never/' "$ROOT/PREFERENCES.md"
  refuse "linked_apply: Never with a capital letter stops a linked session" c apply app "$JA" "$PROJ" --holder linked-a
  sed -i 's/^linked_apply:.*/linked_apply: never\nlinked_apply: auto/' "$ROOT/PREFERENCES.md"
  has "route reads the first of two linked_apply lines" "$(c route 2>/dev/null)" "linked_apply=never"
  refuse "apply reads the first of two linked_apply lines, as route does" c apply app "$JA" "$PROJ" --holder linked-a
  c log app "the end of part 1 of phase 14" >/dev/null 2>&1
  eq "phase 14, part 1: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  sec
  # Harm 43: the nonce does not come from the clock or from the job name
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"
  check "two nonces at the same clock time differ" test "$(c nonce)" != "$(c nonce)"
  out="$(c ticket app "$JA")"; reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"
  check "the same job name at the same clock time gets another nonce" test "$out" != "$(c ticket app "$JA")"
  # Harm 44: the dead ends of one project do not show in another project
  mkdir -p "$HOMEX/code/diary"; echo "# Diary" > "$HOMEX/code/diary/README.md"; c init diary "$HOMEX/code/diary" >/dev/null
  c task app start desktop-t 600 "task of app" >/dev/null; c task app ruled-out "the cache approach failed" --holder desktop-t >/dev/null
  c task diary start desktop-t 600 "task of diary" >/dev/null
  lacks "task show of one project does not show a dead end of another project" "$(c task diary show 2>&1)" "cache approach"
  has "task show of the project itself shows its dead end" "$(c task app show 2>&1)" "cache approach"
  # Harm 47: dead ends that 20 calls write at the same moment
  for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do c task app ruled-out "dead end $i" --holder desktop-t >/dev/null 2>&1 & done; wait
  eq "20 dead ends that are written at the same moment are all kept" "$(grep -c '^ruled-out: dead end ' "$pd/TASK")" 20
  # Harm 46: a rebind is in the log
  mkdir -p "$HOMEX/code/moved"; cp -a "$PROJ" "$HOMEX/code/moved/app2"; c identify app "$HOMEX/code/moved/app2" --rebind >/dev/null 2>&1
  has "identify --rebind writes the new folder name into the log" "$(cat "$pd/LOG.md")" "REBIND the project record now names the folder app2"
  # Harm 49: after a forced claim the holder before cannot write
  c ticket app "$JA" >/dev/null 2>&1; c claim app "$JA" cloud-a 30 >/dev/null; c claim app "$JA" cloud-b 30 --force --reason "the test takes it" >/dev/null 2>&1
  c progress app "$JA" "late text of the holder before" --holder cloud-a >/dev/null 2>&1; eq "after a forced claim, a write by the holder before stops with exit 4" "$?" 4
  lacks "after a forced claim, the text of the holder before is not in the progress file" "$(cat "$pd/jobs/$JA/PROGRESS.md" 2>/dev/null)" "late text"
  # Harm 51: holder names
  n=0; for nm in "-x" $'b\xc3\xbccher' "a23456789012345678901234567890123456789012345678901234567890123456"; do c claim app "$JA" "$nm" 30 --force --reason "name test" >/dev/null 2>&1 || n=$((n+1)); done
  eq "claim refuses a holder name with a leading dash, with a letter outside ASCII, and with 66 characters" "$n" 3
  # Harm 56: a text is stored as text and runs nothing
  nm='$(touch '"$PROJ"'/made-by-text) `touch '"$PROJ"'/made-by-text` "quoted" '"'"'single'"'"
  c progress app "$JA" "$nm" --holder cloud-b >/dev/null 2>&1; c log app "$nm" >/dev/null 2>&1; c task app next "$nm" --holder desktop-t >/dev/null 2>&1
  check "a text with \$( ) and backticks runs no command in progress, log and task next" test ! -e "$PROJ/made-by-text"
  n=0; for k in "$pd/jobs/$JA/PROGRESS.md" "$pd/LOG.md" "$pd/TASK"; do grep -qF -- "$nm" "$k" && n=$((n+1)); done
  eq "progress, log and task next store such a text letter for letter" "$n" 3
  # Harm 61: wrong forms of --after-time
  n=0; for nm in "25:99" "soon" "+30x" "+m"; do c yield app "$JA" "go on" --after-time "$nm" --holder cloud-b >/dev/null 2>&1 || n=$((n+1)); done
  eq "yield refuses 4 wrong forms of --after-time" "$n" 4
  eq "a refused yield leaves the job with its holder" "$(c state app "$JA")" IN_PROGRESS
  c yield app "$JA" "go on" --after-time "$((DD_NOW-3600))" --holder cloud-b >/dev/null 2>&1
  eq "a yield with a time in the past does not wait" "$(c state app "$JA")" YIELDED
  # Harm 69: links in a job folder
  k=20261124-1902-l; c ticket app "$k" >/dev/null; c claim app "$k" cloud-a 30 >/dev/null; ln -s "$HOMEX/IMPORTANT.txt" "$pd/jobs/$k/PROGRESS.md"
  refuse "progress does not write through a PROGRESS.md that is a link" c progress app "$k" "text for the link" --holder cloud-a
  eq "the file behind the link did not change" "$(cat "$HOMEX/IMPORTANT.txt")" "do not touch"
  rm -f "$pd/jobs/$k/PROGRESS.md"; mv "$pd/jobs/$k/TICKET.md" "$HOMEX/code/ticket-outside.md"; ln -s "$HOMEX/code/ticket-outside.md" "$pd/jobs/$k/TICKET.md"
  mkdir -p "$pd/jobs/$k/files"; echo x > "$pd/jobs/$k/files/x.txt"; echo "NEW - $(h "$pd/jobs/$k/files/x.txt") x.txt" > "$pd/jobs/$k/CHANGES.txt"; echo "# P" > "$pd/jobs/$k/PROPOSAL.md"
  refuse "seal refuses a job whose TICKET.md is a link" c seal app "$k" 0 --holder cloud-a
  # Harm 54: a stop in the middle of a write
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"; nm="$(h "$ROOT/PREFERENCES.md")"
  DD_CRASH_AT=write:before-rename c prefs set stale_days 9 >/dev/null 2>&1; rc=$?
  check "a prefs set that stops in the middle of its write gives a failure code" test "$rc" -ne 0
  eq "a prefs set that stops in the middle of its write leaves the old settings file whole" "$(h "$ROOT/PREFERENCES.md")" "$nm"
  export DD_NOW=$((T0+300)); c prefs set stale_days 9 >/dev/null 2>&1; has "the next prefs set works after that stop" "$(c prefs 2>/dev/null)" "stale_days: 9"
  DD_CRASH_AT=write:before-rename c task app start desktop-t 600 "a task that stops in its first write" >/dev/null 2>&1
  eq "a task start that stops in the middle of its write leaves no half task file" "$(c task app show 2>/dev/null)" "no task"
  has "task start works after that stop" "$(c task app start desktop-t 600 "the task, second try" 2>&1)" "TASK STARTED"
  # Harm 65: the list of a dry run is the list of the real run
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"
  for i in 1 2 3; do k="20261124-195$i-d"; make_new_job "$k" "$DD_NOW"; c apply app "$k" "$PROJ" --holder desktop-a >/dev/null 2>&1; c finish app "$k" 0 APPLIED ok --root "$PROJ" --holder desktop-a >/dev/null 2>&1; done
  c snapshot app "$PROJ" README.md >/dev/null; export DD_NOW=$((T0+40*DAY)); c archive app >/dev/null
  out="$(c purge app --all --dry-run 2>/dev/null | sed -n 's/^WOULD_PURGE //p' | sed 's/ [0-9.]* [KMG]B$//' | LC_ALL=C sort)"
  nm="$(c purge app --all 2>/dev/null | sed -n 's/^PURGED //p' | sed 's/ [0-9.]* [KMG]B$//' | LC_ALL=C sort)"
  check "a dry run of purge lists 3 jobs or more" test "$(printf '%s\n' "$out" | grep -c .)" -ge 3
  eq "the real purge removes the list of the dry run and nothing more" "$nm" "$out"
  eq "phase 14, part 2: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  sec
  # Harm 78: the reason of --secrets-ok is in the log of the project
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"; c ticket app "$JA" >/dev/null; d="$pd/jobs/$JA"; mkdir -p "$d/files"
  echo "aws = AKIA$(printf 'IOSFODNN7EXAMPLE')" > "$d/files/config.txt"; echo "NEW - $(h "$d/files/config.txt") config.txt" > "$d/CHANGES.txt"; echo "# P" > "$d/PROPOSAL.md"
  c seal app "$JA" 0 --secrets-ok "an example key from the manual of the vendor" >/dev/null 2>&1
  has "a seal with --secrets-ok writes its reason into the log of the project" "$(cat "$pd/LOG.md")" "SECRETS_OK job $JA was sealed with text that looks like a secret. Reason given: an example key from the manual of the vendor"
  # Harm 79: a key in a very long line
  k=20261124-1903-k; c ticket app "$k" >/dev/null; d="$pd/jobs/$k"; mkdir -p "$d/files"
  { head -c 100000 /dev/zero | tr '\0' 'a'; echo " aws = AKIA$(printf 'IOSFODNN7EXAMPLE')"; } > "$d/files/long.txt"; echo "NEW - $(h "$d/files/long.txt") long.txt" > "$d/CHANGES.txt"; echo "# P" > "$d/PROPOSAL.md"
  has "seal finds a key at the end of a line of 100,000 characters" "$(c seal app "$k" 0 2>&1)" "looks like a key"
  # Harm 84: a read of the results record is on record also when real_world_results is off
  local rd="$ROOT/real-world-results"; c result chat-a OTHER "a first entry for the read test of phase 14" >/dev/null 2>&1; c prefs set real_world_results off >/dev/null
  c results --show --purpose "count the entries of the month for the report" --chat chat-b >/dev/null 2>&1
  has "a read of the results record is on record when real_world_results is off" "$(cat "$rd/READS.log" 2>/dev/null)" "chat=chat-b read=show purpose: count the entries of the month for the report"
  # Harm 89: a second init with the same project id
  nm="$(h "$pd/PROJECT.md")"; mkdir -p "$HOMEX/code/other"; echo "# Other" > "$HOMEX/code/other/README.md"
  refuse "a second init with the id of a project is refused" c init app "$HOMEX/code/other"
  eq "a refused second init leaves the record of the project as it was" "$(h "$pd/PROJECT.md")" "$nm"
  # Harm 97: two settings that work against each other
  c prefs set real_world_results off >/dev/null; c prefs set results_reading ask >/dev/null
  has "prefs --check notes results_reading ask with real_world_results off" "$(c prefs --check 2>&1)" "NOTE real_world_results is off"
  # Harm 94: marks that an editor on Windows can put into the settings file
  { printf '\xef\xbb\xbfmode: fast\r\n'; printf 'max_workers:\t2\r\n'; printf 'stale_days: \xe2\x80\x9c9\xe2\x80\x9d\r\n'; } > "$ROOT/PREFERENCES.md"; out="$(c prefs --check 2>&1)"
  has "prefs --check names a first line that starts with a byte order mark" "$out" "UNREAD line 1"
  has "prefs --check names a value in curly quotes" "$out" "BAD line 3: stale_days"
  has "a tab after the colon and a Windows line end do not change the value" "$(c prefs 2>/dev/null)" "max_workers: 2"
  # Harm 109: no settings file
  rm -f "$ROOT/PREFERENCES.md"
  has "prefs --check says that there is no settings file" "$(c prefs --check 2>&1)" "there is no PREFERENCES.md"
  has "with no settings file, route gives the careful defaults" "$(c route 2>/dev/null)" "route=conditions min_tool_calls=10 min_files=5 linked_apply=ask"
  # Harm 114: a root with a space, a letter outside ASCII and a link in its path
  local R2="$HOMEX/code/my r"$'\xc3\xa4'"ume/Durable-Dispatch" cw="$HOMEX/code/cwd"; mkdir -p "$cw" "${R2%/*}"
  (cd "$cw" && DD_ROOT="$R2" bash "$DDCTL" init-root "$R2" >/dev/null 2>&1 && DD_ROOT="$R2" bash "$DDCTL" init app2 "$PROJ" >/dev/null 2>&1 && DD_ROOT="$R2" bash "$DDCTL" ticket app2 "$JA" >/dev/null 2>&1)
  check "a root with a space and a letter outside ASCII in its path gets the ticket" test -f "$R2/projects/app2/jobs/$JA/TICKET.md"
  ln -s "${R2%/*}" "$HOMEX/code/link to root"; k=20261124-1904-r
  (cd "$cw" && DD_ROOT="$HOMEX/code/link to root/Durable-Dispatch" bash "$DDCTL" ticket app2 "$k" >/dev/null 2>&1)
  check "a root that is reached through a link gets the ticket in the real folder" test -f "$R2/projects/app2/jobs/$k/TICKET.md"
  eq "ddctl writes nothing into the current folder for such a root" "$(ls -A "$cw" | wc -l | tr -d ' ')" 0
  # Harm 115: a computer with no program for hashes
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"; make_new_job "$JA" "$DD_NOW"; local nb="$HOMEX/code/nohash" bsh; bsh="$(command -v bash)"; mkdir -p "$nb"
  for k in /usr/local/bin /usr/bin /bin; do for nm in "$k"/*; do [ -e "$nb/${nm##*/}" ] || ln -s "$nm" "$nb/${nm##*/}" 2>/dev/null; done; done; rm -f "$nb/sha256sum" "$nb/shasum"
  out="$(PATH="$nb" DD_ROOT="$ROOT" "$bsh" "$DDCTL" accept app "$JA" 2>&1)"; rc=$?
  check "accept does not pass a job on a computer with no program for hashes" test "$rc" -ne 0
  has "ddctl says that the computer has no program for hashes" "$out" "no sha256sum and no shasum"
  k=20261124-1905-n; c ticket app "$k" >/dev/null
  refuse "seal with code 1 writes no manifest on a computer with no program for hashes" env PATH="$nb" DD_ROOT="$ROOT" "$bsh" "$DDCTL" seal app "$k" 1 --reason "a step failed"
  c log app "the end of part 3 of phase 14" >/dev/null 2>&1
  eq "phase 14, part 3: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  unset DD_NOW
}
phase15(){
  echo "PHASE 15: the pin file, a settings file with no read right, and a project folder with no write right"
  local pd out d n k tp TT PH J15=20261124-2000-p JS=20261124-2001-s JB=20261124-2002-b JO=20261124-2003-o UDD shim prog
  # pinned CMD...: the files that file number 7 held open while the ddctl command ran, as seen by the programs that it started
  pinned(){ : > "$SIM/pinlog"; PINLOG="$SIM/pinlog" PATH="$SIM/pinshim:$PATH" c "$@" >/dev/null 2>&1; LC_ALL=C sort -u "$SIM/pinlog" | tr '\n' ' '; }
  make_pinshim(){ mkdir -p "$SIM/pinshim"; for prog in find du grep sed sort cat awk tr cut date sha256sum cp mv basename wc head tail; do shim="$(command -v "$prog")" || continue
    printf '#!/bin/bash\nt="$(readlink /proc/self/fd/7 2>/dev/null)"; [ -z "$t" ] || echo "$t" >> "$PINLOG"\nexec %s "$@"\n' "$shim" > "$SIM/pinshim/$prog"; done; chmod +x "$SIM/pinshim"/*; }
  # Root ignores the rights of a file, so the checks on rights run as a user with no special rights. asu CMD... runs one command
  # as that user. to_user gives the whole world to that user: after it, only cu (ddctl as that user) and asu touch the world.
  asu(){ if [ "$(id -u)" != 0 ]; then "$@"; elif command -v setpriv >/dev/null 2>&1; then HOME="$HOMEX" setpriv --reuid=65534 --regid=65534 --clear-groups -- "$@"
    else HOME="$HOMEX" python3 -c 'import os,sys; os.setgroups([]); os.setgid(65534); os.setuid(65534); os.execvp(sys.argv[1], sys.argv[1:])' "$@"; fi; }
  to_user(){ UDD="$SIM/ddctl-u"; cp "$DDCTL" "$UDD"; [ "$(id -u)" != 0 ] || { chown -R 65534:65534 "$SIM"; [ -z "${SIMBASE:-}" ] || chmod 711 "$SIMBASE"; }; }
  cu(){ asu env DD_ROOT="$ROOT" bash "$UDD" "$@"; }
  ustate(){ cu state app 2>/dev/null | awk -v j="$1" '$1 == j { print $2 }'; }
  sec
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"; make_pinshim
  check "init makes the pin file of a project (jobs/.pin)" test -f "$pd/jobs/.pin"
  eq "the pin file is empty" "$(wc -c < "$pd/jobs/.pin" | tr -d ' ')" 0
  rm -f "$pd/jobs/.pin"; c init-root "$ROOT" >/dev/null
  check "init-root makes the pin file of a project from before ddctl 1.16.0" test -f "$pd/jobs/.pin"
  make_job "$J15"; make_new_job "$JB" "$DD_NOW"; c ticket app "$JS" >/dev/null; mkdir -p "$pd/jobs/$JS/files"; echo s > "$pd/jobs/$JS/files/s.txt"
  has "state holds the pin file open" "$(pinned state app)" "projects/app/jobs/.pin"
  has "seal holds the pin file open" "$(pinned seal app "$JS" 1 --reason "a test")" "projects/app/jobs/.pin"
  has "accept holds the pin file open" "$(pinned accept app "$J15")" "projects/app/jobs/.pin"
  has "apply holds the pin file open" "$(pinned apply app "$J15" "$PROJ" --holder desktop-a)" "projects/app/jobs/.pin"
  has "finish holds the pin file open" "$(pinned finish app "$J15" 0 APPLIED --holder desktop-a)" "projects/app/jobs/.pin"
  c apply app "$JB" "$PROJ" --holder desktop-a >/dev/null
  has "rollback holds the pin file open" "$(pinned rollback app "$JB" "$PROJ" --holder desktop-a)" "projects/app/jobs/.pin"
  has "recover holds the pin file open" "$(pinned recover app "$JB" "$PROJ")" "projects/app/jobs/.pin"
  has "archive holds the pin file open" "$(pinned archive app)" "projects/app/jobs/.pin"
  has "purge holds the pin file open" "$(pinned purge app --all --dry-run)" "projects/app/jobs/.pin"
  has "usage holds the pin file of a project open" "$(pinned usage)" "projects/app/jobs/.pin"
  mkdir -p "$HOMEX/code/lib"; echo l > "$HOMEX/code/lib/l.txt"; c init lib "$HOMEX/code/lib" >/dev/null
  out="$(pinned index)"; n=0; case "$out" in *"projects/app/jobs/.pin"*) n=$((n+1));; esac; case "$out" in *"projects/lib/jobs/.pin"*) n=$((n+1));; esac
  eq "index holds the pin file of each project open in its turn" "$n" 2
  lacks "a small command (log) opens no pin file: it has no gain from one" "$(pinned log app "a line")" ".pin"
  rm -f "$pd/jobs/.pin"
  eq "a project with no pin file works as before, with no error line" "$(c state app 2>&1 >/dev/null)" ""
  ln -s "$HOMEX/pin-target.txt" "$pd/jobs/.pin"; c init-root "$ROOT" >/dev/null 2>&1; c init-root "$ROOT" >/dev/null 2>&1
  check "init-root does not write through a link at the place of the pin file" test ! -e "$HOMEX/pin-target.txt"
  rm -f "$pd/jobs/.pin"; ln -s "$HOMEX/IMPORTANT.txt" "$pd/jobs/.pin"
  lacks "a pin file that is a link is not opened" "$(pinned state app)" "IMPORTANT"
  rm -f "$pd/jobs/.pin"; mkfifo "$pd/jobs/.pin"
  check "a pin file that is no regular file does not stop a command" timeout 10 env DD_ROOT="$ROOT" bash "$DDCTL" state app
  rm -f "$pd/jobs/.pin"; rm -rf "$HOMEX/code/lib"
  eq "phase 15, part 1: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  sec
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"
  c prefs set max_workers 16 >/dev/null; make_job "$J15"; c ticket app "$JS" >/dev/null; mkdir -p "$pd/jobs/$JS/files"; echo s > "$pd/jobs/$JS/files/s.txt"
  PH="$(h "$ROOT/PREFERENCES.md")"; to_user; cu claim app "$JS" linked-a 30 >/dev/null 2>&1; asu chmod 000 "$ROOT/PREFERENCES.md"
  has "a settings file with no read right: a command says that the defaults are in use" "$(cu workers normal 2>&1)" "has no read right for this user, so ddctl uses the default"
  lacks "a settings file with no read right: no raw error line of a program (settings read with a program)" "$(cu workers normal 2>&1)" "ermission denied"
  lacks "a settings file with no read right: no raw error line of the shell (settings read with no program)" "$(DD_NOW=$((DD_NOW+120)) cu progress app "$JS" "a step" --holder linked-a 2>&1)" "ermission denied"
  has "prefs --check names a settings file with no read right" "$(cu prefs --check 2>/dev/null)" "NOREAD"
  has "index says that the settings file has no read right" "$(cu index 2>/dev/null)" "PREFS: PREFERENCES.md has no read right"
  out="$(cu init-root "$ROOT" 2>&1)"
  has "init-root says that it left a settings file with no read right as it is" "$out" "CHECK NOREAD"
  lacks "init-root prints no false ADDED line for a settings file with no read right" "$out" "ADDED"
  has "prefs set changes nothing in a settings file with no read right" "$(cu prefs set mode fast 2>&1)" "cannot change a line and keep the others"
  for k in seal accept apply purge result results; do
    case "$k" in seal) out="$(cu seal app "$JS" 1 --reason "a test" --holder linked-a 2>&1)";; accept) out="$(cu accept app "$J15" 2>&1)";;
      apply) out="$(cu apply app "$J15" "$PROJ" --holder desktop-a 2>&1)";; purge) out="$(cu purge app --all --dry-run 2>&1)";;
      result) out="$(cu result app 2>&1)";; results) out="$(cu results 2>&1)";; esac
    has "$k stops when the settings file has no read right: a limit of the user can forbid it" "$out" "cannot know the limits that you set for $k"
  done
  asu chmod 600 "$ROOT/PREFERENCES.md"
  eq "after all that, the settings file with no read right has the text that it had" "$(h "$ROOT/PREFERENCES.md")" "$PH"
  eq "phase 15, part 2: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  sec
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"; TT="$(target_tree)"; make_job "$J15"
  c ticket app "$JB" >/dev/null; d="$pd/jobs/$JB"; mkdir -p "$d/files/docs/sub"; echo n > "$d/files/docs/sub/n.txt"
  echo "NEW - $(h "$d/files/docs/sub/n.txt") docs/sub/n.txt" > "$d/CHANGES.txt"; echo "# P" > "$d/PROPOSAL.md"; c seal app "$JB" 0 >/dev/null
  to_user; asu chmod a-w "$PROJ/docs"
  out="$(cu apply app "$J15" "$PROJ" --holder desktop-a 2>&1)"
  has "apply names a new file whose folder gives no write right" "$out" "docs/flags new.md"
  has "apply names a file to remove whose folder gives no write right" "$out" "docs/legacy notes.md"
  eq "an apply into a project folder that is read-only in one part changes no project file" "$(tree_hash)" "$PRE"
  eq "after the stop for a missing write right, the job is still SUBMITTED" "$(ustate "$J15")" SUBMITTED
  has "apply names a new file in a new folder under a folder with no write right" "$(cu apply app "$JB" "$PROJ" --holder desktop-a 2>&1)" "no write right for: docs/sub/n.txt"
  asu chmod u+w "$PROJ/docs"; asu chmod a-w "$PROJ/src/parser.py"
  has "apply names a read-only file that it must change" "$(cu apply app "$J15" "$PROJ" --holder desktop-a 2>&1)" "no write right for: src/parser.py"
  asu chmod u+w "$PROJ/src/parser.py"; asu chmod a-w "$PROJ/docs/legacy notes.md"
  DD_CRASH_AT=apply:after-backup cu apply app "$J15" "$PROJ" --holder desktop-a >/dev/null 2>&1; cu release app "$J15" --holder desktop-a >/dev/null 2>&1
  check "an apply that stopped after the backup of a read-only file can run again" cu apply app "$J15" "$PROJ" --holder desktop-a --resume
  eq "with the write right back, the apply gives the full target tree" "$(tree_hash)" "$TT"
  eq "phase 15, part 3: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  sec
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"
  cp "$(command -v sleep)" "$PROJ/src/tool"; echo g > "$PROJ/src/gone.txt"; echo k > "$PROJ/src/link.txt"; PRE="$(tree_hash)"
  n=0; for k in tool gone.txt link.txt; do n=$((n+1)); c ticket app "20261124-210$n-w" >/dev/null; d="$pd/jobs/20261124-210$n-w"; mkdir -p "$d/files/src"; echo "new $k" > "$d/files/src/$k"
    echo "MODIFY $(h "$PROJ/src/$k") $(h "$d/files/src/$k") src/$k" > "$d/CHANGES.txt"; echo "# P" > "$d/PROPOSAL.md"; c seal app "20261124-210$n-w" 0 >/dev/null; done
  "$PROJ/src/tool" 60 & tp=$!
  n=0; while ( : >> "$PROJ/src/tool" ) 2>/dev/null && [ "$n" -lt 50 ]; do n=$((n+1)); sleep 0.1; done
  has "apply names a file that another program holds, before the backup and the first change" "$(c apply app 20261124-2101-w "$PROJ" --holder desktop-a 2>&1)" "no write right for: src/tool"
  kill "$tp" 2>/dev/null; wait "$tp" 2>/dev/null
  check "after the other program ends, the same apply works" c apply app 20261124-2101-w "$PROJ" --holder desktop-a
  rm -f "$PROJ/src/gone.txt"; c apply app 20261124-2102-w "$PROJ" --holder desktop-a >/dev/null 2>&1
  check "the write check does not make a file that is gone from the project" test ! -e "$PROJ/src/gone.txt"
  rm -f "$PROJ/src/link.txt"; ln -s "$HOMEX/outside-new.txt" "$PROJ/src/link.txt"; c apply app 20261124-2103-w "$PROJ" --holder desktop-a >/dev/null 2>&1
  check "the write check does not make a file through a link that points out of the project" test ! -e "$HOMEX/outside-new.txt"
  eq "phase 15, part 4: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  unset DD_NOW
  sec
  reset_world; export DD_NOW=$((T0+500)); DD_NOW=$((T0+100)) c keep "$PROJ" README.md src/parser.py >/dev/null; for f in README.md src/parser.py; do echo edit > "$PROJ/$f"; touch -d "@$((T0+110))" "$PROJ/$f"; done
  chmod 444 "$PROJ/src/parser.py"; to_user; out="$(cu undo "$PROJ" 2>&1)"
  eq "a read-only file stops the undo before any change" "$? $(printf '%s' "$out" | grep -c 'no write right for: src/parser.py') $(cat "$PROJ/README.md")" "2 1 edit"; unset DD_NOW
}
phase16(){
  echo "PHASE 16: evidence of value. ddctl records by itself the events that show that its records carried work on"
  local pd al out n d s V J16=20261124-2200-evidence JB=20261124-2201-second JC=20261124-2202-third JD4=20261124-2203-fourth M=secrettaskword
  V="$(sed -n 's/^DDCTL_VERSION=//p' "$DDCTL")"
  reset_world; export DD_NOW=$((T0+60)); pd="$ROOT/projects/app"; al="$ROOT/real-world-results/AUTO.log"
  echo " the boot value of a cloud workspace"
  c task app start cloud-a 30 "$M" --boot aaaa1111 >/dev/null 2>&1
  eq "the first boot value of a holder goes into the file BOOT of the project" "$(cat "$pd/BOOT" 2>/dev/null)" "cloud-a aaaa1111 $DD_NOW"
  eq "the first boot value of a holder gives no RESTART_SEEN line" "$(grep -c ' RESTART_SEEN ' "$al" 2>/dev/null)" ""
  c step app "one" "two" --holder cloud-a --boot aaaa1111 >/dev/null 2>&1
  eq "the same boot value adds no line to the file BOOT" "$(grep -c . "$pd/BOOT")" 1
  export DD_NOW=$((T0+600))
  out="$(c step app "two" "three" --holder cloud-a --boot bbbb2222 2>&1)"
  has "a new boot value prints RESTART_SEEN with the holder" "$out" "RESTART_SEEN: the cloud workspace of cloud-a started again since its last step (9 minutes ago)"
  has "a new boot value asks for one result entry" "$out" 'RESULT_DUE: ddctl recorded this event by itself'
  has "the RESULT_DUE line of a restart names the event and the option --needed" "$out" 'ddctl result CHAT_ID RESTART_RECOVERED "WHAT HAPPENED" --needed yes|no|unknown'
  eq "a new boot value adds one RESTART_SEEN line with the minutes since the last step" "$(grep ' RESTART_SEEN ' "$al" | cut -d' ' -f2-)" "RESTART_SEEN ddctl=$V project=app holder=cloud-a gap_min=9"
  eq "a new boot value goes into the file BOOT" "$(tail -n 1 "$pd/BOOT")" "cloud-a bbbb2222 $DD_NOW"
  eq "the file BOOT keeps the old value: it is a log" "$(head -n 1 "$pd/BOOT")" "cloud-a aaaa1111 $((T0+60))"
  out="$(c step app "three" "four" --holder cloud-a --boot bbbb2222 2>&1)"
  eq "a second step with the same new value adds no RESTART_SEEN line" "$(grep -c ' RESTART_SEEN ' "$al")" 1
  lacks "a step with a known boot value prints no RESULT_DUE line" "$out" "RESULT_DUE"
  c ticket app "$J16" --goal g --scope s --done d --venue desktop --issuer cloud-a >/dev/null
  c claim app "$J16" cloud-b 30 --boot cccc3333 >/dev/null 2>&1
  eq "the first boot value of a second holder gives no RESTART_SEEN line" "$(grep -c ' RESTART_SEEN ' "$al")" 1
  eq "each holder has its own lines in the file BOOT" "$(grep -c '^cloud-b cccc3333 ' "$pd/BOOT")" 1
  export DD_NOW=$((T0+900))
  out="$(c claim app "$J16" cloud-b 30 --boot dddd4444 2>&1)"
  eq "a claim with a new boot value adds a RESTART_SEEN line for that holder" "$(grep ' RESTART_SEEN ' "$al" | tail -n 1 | cut -d' ' -f2-)" "RESTART_SEEN ddctl=$V project=app holder=cloud-b gap_min=5"
  c ticket app "$JB" --goal g --scope s --done d --venue desktop --issuer cloud-a >/dev/null
  c claim app "$JB" desktop-1 30 --boot eeee5555 >/dev/null 2>&1
  eq "a desktop session has no cloud workspace: its boot value is not kept" "$(grep -c '^desktop-1 ' "$pd/BOOT")" 0
  refuse "a boot value with a space or a semicolon is refused" c step app "a" "b" --holder cloud-a --boot 'ab c;d'
  refuse "a boot value of 3 characters is refused" c step app "a" "b" --holder cloud-a --boot abc
  refuse "a boot value of 65 characters is refused" c step app "a" "b" --holder cloud-a --boot "$(printf 'a%.0s' $(seq 65))"
  refuse "the option --boot with no value is refused" c index --boot
  eq "a refused boot value adds nothing to the file BOOT" "$(grep -c . "$pd/BOOT")" 4
  check "a text that holds the word --boot is text, not an option" c step app "ran the test with --boot off" "next" --holder cloud-a
  mv "$pd/BOOT" "$pd/BOOT.keep"; ln -s "$HOMEX/boot-out.txt" "$pd/BOOT"
  check "a link in place of the file BOOT does not stop the step" c step app "a" "b" --holder cloud-a --boot ffff6666
  check "a link in place of the file BOOT gets no write" test ! -e "$HOMEX/boot-out.txt"
  mv -f "$pd/BOOT.keep" "$pd/BOOT"
  lacks "no task text enters AUTO.log from a restart line" "$(cat "$al")" "$M"
  eq "phase 16, part 1: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  sec
  reset_world; export DD_NOW=$((T0+60)); pd="$ROOT/projects/app"; al="$ROOT/real-world-results/AUTO.log"
  echo " a session goes on with a task that another run left"
  c task app start cloud-a 30 "$M" --boot aaaa1111 >/dev/null 2>&1
  export DD_NOW=$((T0+60+600))
  out="$(c task app take cloud-b 30 2>&1)"
  eq "a stop for a task that another session holds adds one GUARD_REFUSED line" "$(grep ' GUARD_REFUSED ' "$al" | cut -d' ' -f2-)" "GUARD_REFUSED ddctl=$V why=held cmd=task"
  c task app take cloud-a 30 >/dev/null 2>&1
  eq "a take by the holder of a live lease adds no INTERRUPTION_RESUMED line" "$(grep -c ' INTERRUPTION_RESUMED ' "$al")" 0
  export DD_NOW=$((T0+60+600+56*60))
  out="$(c task app take cloud-a 30 --boot bbbb2222 2>&1)"
  eq "a take of an active task whose lease ran out adds one INTERRUPTION_RESUMED line" "$(grep ' INTERRUPTION_RESUMED ' "$al" | cut -d' ' -f2-)" "INTERRUPTION_RESUMED ddctl=$V project=app holder=cloud-a idle_min=56"
  has "the take of an interrupted task asks for one result entry" "$out" 'ddctl result CHAT_ID INTERRUPTION_RESUMED "WHAT HAPPENED" --needed yes|no|unknown'
  eq "one command with two events prints RESULT_DUE one time" "$(printf '%s\n' "$out" | grep -c '^RESULT_DUE'):$(grep -c ' RESTART_SEEN ' "$al")" 1:1
  c task app renew cloud-a 30 >/dev/null 2>&1
  eq "a renew adds no INTERRUPTION_RESUMED line" "$(grep -c ' INTERRUPTION_RESUMED ' "$al")" 1
  export DD_NOW=$((DD_NOW+2*3600))
  c task app start cloud-c 30 "$M" >/dev/null 2>&1
  eq "a start with the same text after the lease ran out adds an INTERRUPTION_RESUMED line" "$(grep ' INTERRUPTION_RESUMED ' "$al" | tail -n 1 | cut -d' ' -f2-)" "INTERRUPTION_RESUMED ddctl=$V project=app holder=cloud-c idle_min=120"
  c task app yield "the next part" --wait-for "a time" --holder cloud-c >/dev/null 2>&1
  export DD_NOW=$((DD_NOW+16*60))
  out="$(c task app take cloud-d 30 2>&1)"
  eq "a take of a yielded task adds one YIELD_CONTINUED line with the minutes of the wait" "$(grep ' YIELD_CONTINUED ' "$al" | cut -d' ' -f2-)" "YIELD_CONTINUED ddctl=$V project=app holder=cloud-d wait_min=16"
  lacks "a take of a yielded task prints no RESULT_DUE line" "$out" "RESULT_DUE"
  eq "a take of a yielded task is not an interruption" "$(grep -c ' INTERRUPTION_RESUMED ' "$al")" 2
  c task app handoff "desktop: apply the jobs" --holder cloud-d >/dev/null 2>&1
  export DD_NOW=$((DD_NOW+7*60))
  c task app take desktop-1 30 >/dev/null 2>&1
  eq "a take of a task that was handed off adds one HANDOFF_TAKEN line" "$(grep ' HANDOFF_TAKEN ' "$al" | cut -d' ' -f2-)" "HANDOFF_TAKEN ddctl=$V project=app holder=desktop-1 wait_min=7"
  c task app pause "the user said stop" --holder desktop-1 >/dev/null 2>&1
  export DD_NOW=$((DD_NOW+3600)); n="$(grep -c . "$al")"
  c task app take cloud-e 30 >/dev/null 2>&1
  eq "a take of a paused task adds no line: the user stopped it" "$(grep -c . "$al")" "$n"
  c task app "done" --holder cloud-e >/dev/null 2>&1; n="$(grep -c -v ' TASK_DONE ' "$al")"
  c task app start cloud-f 30 "new work" >/dev/null 2>&1
  eq "a start of a new task after a done task adds no evidence line" "$(grep -c -v ' TASK_DONE ' "$al")" "$n"
  lacks "no task text enters AUTO.log from a task line" "$(cat "$al")" "$M"
  eq "each new AUTO.log line holds only a time, a code and KEY=VALUE codes" "$(grep -v -E '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}Z [A-Z_]+ ddctl=[0-9.]+( [a-z_]+=[A-Za-z0-9._:-]{1,64})*$' "$al" | head -n 1)" ""
  eq "phase 16, part 2: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  sec
  reset_world; export DD_NOW=$((T0+1500)); pd="$ROOT/projects/app"; al="$ROOT/real-world-results/AUTO.log"
  echo " jobs: applied by another session, taken after a stop, recovered"
  make_job "$J16"; n="$(grep -c -v -E '^[[:space:]]*(#|$)' "$pd/jobs/$J16/CHANGES.txt")"
  c apply app "$J16" "$PROJ" --holder desktop-1 >/dev/null 2>&1
  out="$(c rollback app "$J16" "$PROJ" --holder desktop-1 2>&1)"
  has "a rollback asks for one result entry" "$out" 'ddctl result CHAT_ID ROLLBACK "WHAT HAPPENED" --needed yes|no|unknown'
  c finish app "$J16" 1 NEEDS_REVISION "a test failed" --root "$PROJ" --holder desktop-1 >/dev/null 2>&1
  eq "a finish with exit code 1 adds no HANDOFF_APPLIED line" "$(grep -c ' HANDOFF_APPLIED ' "$al")" 0
  NOWV=$((T0+300)) make_job "$JB"
  c apply app "$JB" "$PROJ" --holder desktop-1 >/dev/null 2>&1
  c finish app "$JB" 0 APPLIED "tests pass" --root "$PROJ" --holder desktop-1 >/dev/null 2>&1
  eq "a job that one session made and another applied adds one HANDOFF_APPLIED line" "$(grep ' HANDOFF_APPLIED ' "$al" | cut -d' ' -f2-)" "HANDOFF_APPLIED ddctl=$V project=app job=$JB holder=desktop-1 from=cloud-worker age_min=20 files=$n"
  c ticket app "$JC" --goal g --scope s --done d --venue desktop --issuer desktop-1 >/dev/null; d="$pd/jobs/$JC"
  c claim app "$JC" desktop-1 30 >/dev/null; mkdir -p "$d/files/src"; echo "own work" > "$d/files/src/own.py"
  echo "NEW - $(h "$d/files/src/own.py") src/own.py" > "$d/CHANGES.txt"; echo "# P" > "$d/PROPOSAL.md"
  c seal app "$JC" 0 --holder desktop-1 >/dev/null 2>&1; c apply app "$JC" "$PROJ" --holder desktop-1 >/dev/null 2>&1
  c finish app "$JC" 0 APPLIED "tests pass" --root "$PROJ" --holder desktop-1 >/dev/null 2>&1
  eq "a job that the same session made and applied adds no HANDOFF_APPLIED line" "$(c state app | grep -c "^$JC  *APPLIED"):$(grep -c ' HANDOFF_APPLIED ' "$al")" 1:1
  c ticket app "$JD4" --goal g --scope s --done d --venue either --issuer cloud-a >/dev/null
  out="$(c claim app "$JD4" cloud-a 30 2>&1)"
  eq "a claim of an open job adds no INTERRUPTION_RESUMED line" "$(grep -c ' INTERRUPTION_RESUMED ' "$al")" 0
  c progress app "$JD4" "half of the files" --holder cloud-a >/dev/null 2>&1
  export DD_NOW=$((DD_NOW+45*60))
  out="$(c claim app "$JD4" cloud-b 30 2>&1)"
  eq "a claim of an interrupted job adds one INTERRUPTION_RESUMED line with the job" "$(grep ' INTERRUPTION_RESUMED ' "$al" | cut -d' ' -f2-)" "INTERRUPTION_RESUMED ddctl=$V project=app job=$JD4 holder=cloud-b idle_min=45"
  has "the claim of an interrupted job asks for one result entry" "$out" 'ddctl result CHAT_ID INTERRUPTION_RESUMED "WHAT HAPPENED"'
  c claim app "$JD4" cloud-b 60 >/dev/null 2>&1
  eq "a renew of a claim adds no second INTERRUPTION_RESUMED line" "$(grep -c ' INTERRUPTION_RESUMED ' "$al")" 1
  c yield app "$JD4" "the rest of the files" --wait-for "a time" --holder cloud-b >/dev/null 2>&1
  export DD_NOW=$((DD_NOW+12*60))
  c claim app "$JD4" cloud-c 30 >/dev/null 2>&1
  eq "a claim of a yielded job adds one YIELD_CONTINUED line with the job" "$(grep ' YIELD_CONTINUED ' "$al" | cut -d' ' -f2-)" "YIELD_CONTINUED ddctl=$V project=app job=$JD4 holder=cloud-c wait_min=12"
  eq "phase 16, part 3: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  sec
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"; al="$ROOT/real-world-results/AUTO.log"
  echo " an apply that stopped, a restore, and steps that ddctl refused"
  make_job "$J16"
  DD_CRASH_AT=apply:after-backup c apply app "$J16" "$PROJ" --holder desktop-1 >/dev/null 2>&1; c release app "$J16" --holder desktop-1 >/dev/null 2>&1
  c recover app "$J16" "$PROJ" >/dev/null 2>&1
  eq "a recover that only reports adds no APPLY_RECOVERED line" "$(grep -c ' APPLY_RECOVERED ' "$al" 2>/dev/null)" ""
  out="$(c recover app "$J16" "$PROJ" --fix 2>&1)"
  eq "recover --fix of an apply that changed nothing adds APPLY_RECOVERED verdict=none" "$(grep ' APPLY_RECOVERED ' "$al" | cut -d' ' -f2-)" "APPLY_RECOVERED ddctl=$V project=app job=$J16 verdict=none"
  has "recover --fix asks for one result entry" "$out" 'ddctl result CHAT_ID INTERRUPTION_RESUMED "WHAT HAPPENED"'
  c apply app "$J16" "$PROJ" --holder desktop-1 --resume >/dev/null 2>&1; c rollback app "$J16" "$PROJ" --holder desktop-1 >/dev/null 2>&1
  c finish app "$J16" 1 NEEDS_REVISION "start again" --root "$PROJ" --holder desktop-1 >/dev/null 2>&1
  make_job "$JB"
  DD_CRASH_AT=apply:after-first-copy c apply app "$JB" "$PROJ" --holder desktop-1 >/dev/null 2>&1; c release app "$JB" --holder desktop-1 >/dev/null 2>&1
  c recover app "$JB" "$PROJ" --fix >/dev/null 2>&1
  eq "recover --fix of a half apply adds APPLY_RECOVERED verdict=partial" "$(grep ' APPLY_RECOVERED ' "$al" | tail -n 1 | cut -d' ' -f2-)" "APPLY_RECOVERED ddctl=$V project=app job=$JB verdict=partial"
  DD_CRASH_AT=apply:after-deletes c apply app "$JB" "$PROJ" --holder desktop-1 --resume >/dev/null 2>&1; c release app "$JB" --holder desktop-1 >/dev/null 2>&1
  c recover app "$JB" "$PROJ" --fix >/dev/null 2>&1
  eq "recover --fix of a full apply adds APPLY_RECOVERED verdict=all" "$(grep ' APPLY_RECOVERED ' "$al" | tail -n 1 | cut -d' ' -f2-)" "APPLY_RECOVERED ddctl=$V project=app job=$JB verdict=all"
  c finish app "$JB" 0 APPLIED "tests pass" --root "$PROJ" --holder desktop-1 >/dev/null 2>&1
  eq "phase 16, part 4: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  sec
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"; al="$ROOT/real-world-results/AUTO.log"
  make_job "$JC"
  DD_CRASH_AT=apply:after-first-copy c apply app "$JC" "$PROJ" --holder desktop-1 >/dev/null 2>&1; c release app "$JC" --holder desktop-1 >/dev/null 2>&1
  for s in src/parser.py docs/logo.bin "docs/flags new.md" "docs/legacy notes.md"; do [ ! -f "$PROJ/$s" ] || echo "a change from outside the job" >> "$PROJ/$s"; done
  c recover app "$JC" "$PROJ" --fix >/dev/null 2>&1
  eq "recover --fix that stops for a conflict adds a GUARD_REFUSED line" "$(grep ' GUARD_REFUSED .*why=conflict' "$al" | cut -d' ' -f2-)" "GUARD_REFUSED ddctl=$V project=app job=$JC why=conflict"
  eq "a conflict is not a recovery" "$(grep -c ' APPLY_RECOVERED ' "$al")" 0
  eq "phase 16, part 5: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  sec
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"; al="$ROOT/real-world-results/AUTO.log"
  echo " restore, and steps that ddctl refused"
  s="$(c snapshot app "$PROJ" src/parser.py README.md | sed -n 's/^SNAPSHOT //p' | cut -d' ' -f1)"
  echo "broken" > "$PROJ/src/parser.py"
  out="$(c restore app "$s" "$PROJ" 2>&1)"
  eq "a restore adds one RESTORED line with the number of files" "$(grep ' RESTORED ' "$al" | cut -d' ' -f2-)" "RESTORED ddctl=$V project=app files=2"
  has "a restore asks for one result entry" "$out" 'ddctl result CHAT_ID ROLLBACK "WHAT HAPPENED"'
  c ticket app "$JD4" --goal g --scope s --done d --venue desktop --issuer cloud-a >/dev/null; n="$(grep -c . "$al")"
  c accept app "$JD4" >/dev/null 2>&1
  eq "an accept of a job with no seal is an answer, not a refused step: it adds no line" "$(grep -c . "$al")" "$n"
  make_job "$J16"; echo "damage" >> "$pd/jobs/$J16/files/src/parser.py"
  c accept app "$J16" >/dev/null 2>&1
  eq "an accept that rejects a job adds one GUARD_REFUSED line with the job" "$(grep ' GUARD_REFUSED .*why=accept' "$al" | cut -d' ' -f2-)" "GUARD_REFUSED ddctl=$V why=accept job=$J16"
  c ticket app "$JB" --goal g --scope s --done d --venue desktop --issuer cloud-a >/dev/null; d="$pd/jobs/$JB"
  mkdir -p "$d/files"; ln -s "$HOMEX/IMPORTANT.txt" "$d/files/link.txt"
  c seal app "$JB" 0 >/dev/null 2>&1
  eq "a step that ddctl refuses adds one GUARD_REFUSED line with the command" "$(grep ' GUARD_REFUSED .*why=refused' "$al" | cut -d' ' -f2-)" "GUARD_REFUSED ddctl=$V why=refused cmd=seal"
  n="$(grep -c . "$al")"; c ticket app "bad name" >/dev/null 2>&1
  eq "a command with bad input is not a refused step: it adds no line" "$(grep -c . "$al")" "$n"
  mkdir -p "$SIM/nm/Durable-Dispatch"; echo 'real_world_results: on' > "$SIM/nm/Durable-Dispatch/PREFERENCES.md"
  DD_ROOT="$SIM/nm/Durable-Dispatch" bash "$DDCTL" index >/dev/null 2>&1
  check "a folder with no root marker gets no real-world-results folder" test ! -e "$SIM/nm/Durable-Dispatch/real-world-results"
  eq "phase 16, part 6: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  sec
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"; al="$ROOT/real-world-results/AUTO.log"
  echo " checkpoints of cloud work, the option --needed, the summary"
  mkdir -p "$ROOT/checkpoints/a/b"
  refuse "saved refuses a work name with a slash" c saved "a/b"
  refuse "saved refuses a work name that starts with a dot" c saved ".."
  refuse "saved refuses a work that has no folder in checkpoints" c saved my-work
  mkdir -p "$ROOT/checkpoints/my-work"; head -c 20000 /dev/urandom > "$ROOT/checkpoints/my-work/work.tgz"
  out="$(c saved my-work 2>&1)"
  has "saved prints the name and the size" "$out" "SAVED checkpoints/my-work ("
  eq "saved adds one CHECKPOINT_SAVED line with the size" "$(grep ' CHECKPOINT_SAVED ' "$al" | cut -d' ' -f2- | sed 's/kb=[1-9][0-9]*$/kb=N/')" "CHECKPOINT_SAVED ddctl=$V work=my-work kb=N"
  eq "saved writes the time into the mark file of the checkpoint" "$(cat "$ROOT/checkpoints/my-work/.saved")" "$DD_NOW"
  refuse "saved refuses an unknown option" c saved my-work --bad
  export DD_NOW=$((DD_NOW+600))
  out="$(c saved my-work --used 2>&1)"
  eq "saved --used adds one CHECKPOINT_USED line with the age in minutes" "$(grep ' CHECKPOINT_USED ' "$al" | cut -d' ' -f2-)" "CHECKPOINT_USED ddctl=$V work=my-work age_min=10"
  has "saved --used asks for one result entry" "$out" 'ddctl result CHAT_ID RESTART_RECOVERED "WHAT HAPPENED"'
  eq "saved --used does not change the mark file" "$(cat "$ROOT/checkpoints/my-work/.saved")" "$((DD_NOW-600))"
  eq "saved --used is not a second save" "$(grep -c ' CHECKPOINT_SAVED ' "$al")" 1
  mkdir -p "$ROOT/checkpoints/linked"; ln -s "$HOMEX/saved-out.txt" "$ROOT/checkpoints/linked/.saved"
  refuse "saved refuses a mark file that is a link" c saved linked
  check "a mark file that is a link gets no write" test ! -e "$HOMEX/saved-out.txt"
  out="$(c results --summary --purpose "measure the plugin effect")"
  lacks "a summary with no --needed entry has no NEEDED line" "$out" "NEEDED:"
  c result chat1 RESTART_RECOVERED "went on from the checkpoint" --needed yes >/dev/null 2>&1
  has "result --needed writes the Needed line of the entry" "$(cat "$ROOT/real-world-results/chat1.md")" "- Needed: yes"
  refuse "result refuses --needed with another word" c result chat1 MISS "a miss" --needed maybe
  eq "a refused --needed records no entry" "$(grep -c '^## ' "$ROOT/real-world-results/chat1.md")" 1
  c result chat1 MISS "a miss with no answer" >/dev/null 2>&1
  eq "an entry with no --needed has no Needed line" "$(grep -c '^- Needed:' "$ROOT/real-world-results/chat1.md")" 1
  c result chat2 ROLLBACK "rolled back" --needed no >/dev/null 2>&1; c result chat2 OTHER "other" --needed unknown >/dev/null 2>&1
  c result chat2 YIELD_CONTINUED "went on" --needed yes --did "- Needed: no" >/dev/null 2>&1
  out="$(c results --summary --purpose "measure the plugin effect")"
  has "the summary counts the Needed lines by answer" "$out" "NEEDED: yes=2 no=1 unknown=1"
  has "the summary has one VALUE line: helped, refused, missed" "$out" "VALUE: helped=1 refused=1 missed=0"
  printf '%s\n' "2026-11-18T10:00Z HANDOFF_APPLIED ddctl=$V project=app" "2026-11-18T10:00Z RESTART_SEEN ddctl=$V project=app" "2026-11-18T10:00Z TRANSFER_CAUGHT ddctl=$V" \
    "2026-11-18T10:00Z CHECKPOINT_MISSED ddctl=$V" "2026-11-18T10:00Z FORCED_CLAIM ddctl=$V" "2026-11-18T10:00Z TIMER_OVERRUN ddctl=$V" "2026-11-18T10:00Z TASK_DONE ddctl=$V" \
    "2026-11-18T10:00Z GUARD_REFUSED ddctl=$V why=drift" "2026-11-18T10:00Z CHECKPOINT_SAVED ddctl=$V work=w kb=1" >> "$al"
  out="$(c results --summary --purpose "measure the plugin effect")"
  has "the VALUE line puts each code into its class" "$out" "VALUE: helped=4 refused=2 missed=3"
  has "help names the command saved" "$(c help)" "saved WORK [--used]"
  has "help names the option --boot" "$(c help)" "--boot VALUE on a command with a holder"
  has "help names the option --needed" "$(c help)" "[--needed yes|no|unknown]"
  echo " real_world_results: off"
  c prefs set real_world_results off >/dev/null 2>&1; n="$(grep -c . "$al")"
  c task app start cloud-a 30 "$M" --boot aaaa1111 >/dev/null 2>&1; export DD_NOW=$((DD_NOW+3600))
  out="$(c task app take cloud-b 30 2>&1; c step app "a" "b" --holder cloud-b --boot aaaa1111 2>&1; c step app "b" "c" --holder cloud-b --boot bbbb2222 2>&1; c saved my-work 2>&1; c saved my-work --used 2>&1; c task app take cloud-z 30 2>&1)"
  eq "with real_world_results: off, no evidence line is written" "$(grep -c . "$al")" "$n"
  lacks "with real_world_results: off, no RESULT_DUE line is printed" "$out" "RESULT_DUE"
  has "with real_world_results: off, a restart is still said to the session" "$out" "RESTART_SEEN: the cloud workspace of cloud-b started again"
  eq "phase 16, part 7: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  unset DD_NOW
}
phase17(){
  echo "PHASE 17: speed with the same output (ddctl 1.17.1): the builtin clock of bash, and claim with no scan of the tickets"
  local pd lg out t z w bad a b n al
  reset_world; pd="$ROOT/projects/app"; lg="$pd/LOG.md"; auto_lib
  echo " the time text"
  bad=""; for z in UTC America/Los_Angeles Asia/Kolkata Australia/Lord_Howe Pacific/Chatham EST5EDT; do
    for t in 1795000000 1796083199 1796083200 1798761599 2147483647; do
      TZ="$z" DD_NOW=$t c log app "clock check" >/dev/null 2>&1; w="$(date -u -d "@$t" +%Y-%m-%dT%H:%MZ)"
      [ "$(tail -n 1 "$lg")" = "$w clock check" ] || bad="$bad $z@$t"; done; done
  eq "a stamp is UTC under each time zone of the caller" "$bad" ""
  bad=""; for z in UTC Asia/Tokyo America/Los_Angeles; do for t in 1796083199 1796083200 1798761599 1798761600; do
      out="$( ( . "$SIM/ddlib.sh"; export TZ="$z"; month_of "$t" ) 2>/dev/null)"; [ "$out" = "$(date -u -d "@$t" +%Y-%m)" ] || bad="$bad $z@$t"; done; done
  eq "the month of a time is UTC under each time zone of the caller" "$bad" ""
  out="$( ( . "$SIM/ddlib.sh"; export TZ=Asia/Kolkata; fmt_epoch 1795000000 >/dev/null; month_of 1795000000 >/dev/null; printf '%(%H:%M)T' 1795000000 ) 2>/dev/null)"
  eq "the time zone of the caller is the same after a stamp" "$out" "$(TZ=Asia/Kolkata date -d @1795000000 +%H:%M)"
  out="$( ( . "$SIM/ddlib.sh"; fmt_epoch ""; fmt_epoch abc; fmt_epoch 01795000000 ) 2>/dev/null)"
  eq "a time that is not a number gives no time text, as with date" "$out" "$(date -u -d @01795000000 +%Y-%m-%dT%H:%MZ)"
  out="$( ( . "$SIM/ddlib.sh"; month_of ""; month_of abc ) 2>/dev/null)"
  eq "a month of a time that is not a number gives no text, as with date" "$out" ""
  echo " the real clock"
  unset DD_NOW
  a="$(date -u +%Y-%m-%dT%H:%MZ)"; c log app "real time" >/dev/null 2>&1; b="$(date -u +%Y-%m-%dT%H:%MZ)"; out="$(tail -n 1 "$lg")"
  eq "with no DD_NOW, a stamp is the time now" "$( { [ "$out" = "$a real time" ] || [ "$out" = "$b real time" ]; } && echo now || echo "$out")" now
  a="$(date -u +%s)"; out="$( ( . "$SIM/ddlib.sh"; now ) 2>/dev/null)"; b="$(date -u +%s)"
  eq "with no DD_NOW, now gives the seconds now" "$( { [ "$out" -ge "$a" ] && [ "$out" -le "$b" ]; } 2>/dev/null && echo now || echo "$out")" now
  mkdir -p "$SIM/datebin"; printf '#!/bin/sh\necho call >> "%s"\nexec %s "$@"\n' "$SIM/date.calls" "$(command -v date)" > "$SIM/datebin/date"; chmod +x "$SIM/datebin/date"; : > "$SIM/date.calls"
  PATH="$SIM/datebin:$PATH" c task app start linked-c 30 "the clock task" >/dev/null 2>&1
  PATH="$SIM/datebin:$PATH" c step app "one" "two: run the check" --holder linked-c >/dev/null 2>&1
  PATH="$SIM/datebin:$PATH" c log app "one more line" >/dev/null 2>&1
  n="$(grep -c . "$SIM/date.calls")"; PATH="$SIM/datebin:$PATH" date >/dev/null
  eq "in real use, task start, step and log start no program date (bash 4.2 and later)" "$n:$(grep -c . "$SIM/date.calls")" "0:1"
  echo " the way for bash before 4.2"
  sed 's/PT=1;;/PT="";;/' "$DDCTL" > "$SIM/ddctl-old-bash"; : > "$SIM/date.calls"; bad=""
  for t in 1795000000 1796083199 1796083200; do
    TZ=Asia/Kolkata DD_NOW=$t PATH="$SIM/datebin:$PATH" DD_ROOT="$ROOT" bash "$SIM/ddctl-old-bash" log app "old bash" >/dev/null 2>&1
    [ "$(tail -n 1 "$lg")" = "$(date -u -d "@$t" +%Y-%m-%dT%H:%MZ) old bash" ] || bad="$bad $t"; done
  sed '/^CMD="\${1:-help}"/,$d' "$SIM/ddctl-old-bash" > "$SIM/ddlib-old.sh"; a="$(date -u +%s)"
  out="$( ( . "$SIM/ddlib-old.sh"; export TZ=Asia/Tokyo; PATH="$SIM/datebin:$PATH"; echo "$(month_of 1796083199)/$(fmt_epoch "")/$(now)" ) 2>/dev/null)"; b="$(date -u +%s)"
  t="${out##*/}"; { [ "$t" -ge "$a" ] && [ "$t" -le "$b" ]; } 2>/dev/null && out="${out%/*}/now"
  eq "with bash before 4.2, ddctl uses date and gives the same text" "$bad|$out|$( [ "$(grep -c . "$SIM/date.calls")" -gt 0 ] && echo date)" "|2026-11//now|date"
  eq "phase 17: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  sec
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"; al="$ROOT/real-world-results/AUTO.log"
  echo " claim reads no ticket of another job when the result does not need it"
  local J1=20261130-1001-left J2=20261130-1002-newer J3=20261130-1003-waits J4=20261130-1004-newer2 J5=20261130-1005-fresh J6=20261130-1006-other
  c ticket app "$J5" --issuer cloud-a >/dev/null; c ticket app "$J6" --issuer cloud-a >/dev/null
  mv "$pd/jobs/$J6/TICKET.md" "$SIM/ticket-j6"; mkfifo "$pd/jobs/$J6/TICKET.md"
  out="$(timeout 10 bash -c 'DD_ROOT="$1" bash "$2" claim app "$3" cloud-d 30' _ "$ROOT" "$DDCTL" "$J5" 2>&1)"
  eq "a first claim of a new job reads no TICKET.md of another job" "$out" "CLAIMED $J5 by cloud-d for 30 min"
  out="$(timeout 10 bash -c 'DD_ROOT="$1" bash "$2" claim app "$3" cloud-d 60' _ "$ROOT" "$DDCTL" "$J5" 2>&1)"
  eq "a claim again with a valid lease reads no TICKET.md of another job" "$out" "CLAIMED $J5 by cloud-d for 60 min"
  rm -f "$pd/jobs/$J6/TICKET.md"; mv "$SIM/ticket-j6" "$pd/jobs/$J6/TICKET.md"
  echo " a superseded job is still not interrupted work"
  c ticket app "$J1" --issuer cloud-a >/dev/null; c claim app "$J1" cloud-a 30 >/dev/null; c progress app "$J1" "half" --holder cloud-a >/dev/null 2>&1
  c ticket app "$J2" --supersedes "$J1" --issuer cloud-a >/dev/null
  export DD_NOW=$((T0+100+3600)); n="$(grep -c ' INTERRUPTION_RESUMED ' "$al" 2>/dev/null)"
  c claim app "$J1" cloud-b 30 >/dev/null 2>&1
  eq "a claim of stopped work that a newer job supersedes adds no INTERRUPTION_RESUMED line" "$(grep -c ' INTERRUPTION_RESUMED ' "$al" 2>/dev/null)" "$n"
  c ticket app "$J3" --issuer cloud-a >/dev/null; c claim app "$J3" cloud-a 30 >/dev/null
  c yield app "$J3" "the rest" --after-time +10h --holder cloud-a >/dev/null 2>&1
  c ticket app "$J4" --supersedes "$J3" --issuer cloud-a >/dev/null
  out="$(c claim app "$J3" cloud-c 30 2>&1)"
  eq "a claim of a waiting job that a newer job supersedes is not refused for its wait" "$out" "CLAIMED $J3 by cloud-c for 30 min"
  c ticket app 20261130-1007-waits2 --issuer cloud-a >/dev/null; c claim app 20261130-1007-waits2 cloud-a 30 >/dev/null
  c yield app 20261130-1007-waits2 "the rest" --after-time +10h --holder cloud-a >/dev/null 2>&1
  refuse "a claim of a waiting job that no job supersedes is still refused for its wait" c claim app 20261130-1007-waits2 cloud-c 30
  eq "phase 17, part 2: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  unset DD_NOW
}
ts18(){ date -u -d "@$1" +%Y-%m-%dT%H:%MZ; }   # the stamp of a time, as ddctl writes it
phase18(){
  echo "PHASE 18: honest counts in the results (ddctl 1.18.0): the kind of each missed save, AUTO.log in --show, corrections that the summary applies"
  local pd al rd lf out k i V t0
  V="$(sed -n 's/^DDCTL_VERSION=//p' "$DDCTL")"
  reset_world; export DD_NOW=$((T0+60)); pd="$ROOT/projects/app"; al="$ROOT/real-world-results/AUTO.log"; lf="$pd/TASK.LEASE"
  echo " the kind of a missed save"
  c task app start cloud-a 30 "the counts task" >/dev/null 2>&1
  export DD_NOW=$((T0+120)); c wait app "the test run" --holder cloud-a >/dev/null 2>&1
  export DD_NOW=$((T0+540)); c step app "one" "two: run the check in f" --holder cloud-a >/dev/null 2>&1
  eq "a save missed in a declared wait has kind=wait" "$(tail -n 1 "$al" | cut -d' ' -f2-)" "CHECKPOINT_MISSED ddctl=$V project=app holder=cloud-a minutes=7 kind=wait"
  export DD_NOW=$((T0+960)); c step app "two" "three: run the check in f" --holder cloud-a >/dev/null 2>&1
  eq "a step ends the wait: a gap after it records no missed save" "$(grep -c CHECKPOINT_MISSED "$al")" 1
  export DD_NOW=$((T0+1380)); c wait app "a second run" --holder cloud-a >/dev/null 2>&1
  eq "a wait after a gap records no missed save for that gap" "$(grep -c CHECKPOINT_MISSED "$al")" 1
  export DD_NOW=$((T0+1800)); c checkpoint app "saved late" --holder cloud-a >/dev/null 2>&1
  eq "a checkpoint after a save missed in a wait records kind=wait" "$(tail -n 1 "$al" | cut -d' ' -f2-)" "CHECKPOINT_MISSED ddctl=$V project=app holder=cloud-a minutes=7 kind=wait"
  echo " a wait that an earlier run left open"
  export DD_NOW=$((T0+1900)); c wait app "a run that the stop ends" --holder cloud-a >/dev/null 2>&1
  export DD_NOW=$((T0+1900+7200)); c task app take cloud-a 30 >/dev/null 2>&1; c task app ruled-out "way one: it failed in the test" --holder cloud-a >/dev/null 2>&1
  export DD_NOW=$((T0+1900+7200+420)); c task app ruled-out "way two: it failed in the test" --holder cloud-a >/dev/null 2>&1
  eq "a wait of an earlier run does not make a gap of a new run a wait" "$(grep -c CHECKPOINT_MISSED "$al")" 2
  eq "phase 18, part 1: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  sec
  echo " the summary of the missed saves"
  reset_world; al="$ROOT/real-world-results/AUTO.log"; mkdir -p "$ROOT/real-world-results"
  printf '%s\n' "2026-11-18T09:00Z TASK_DONE ddctl=$V project=app" > "$al"
  lacks "an AUTO.log with no missed save gives no MISSED_SAVES line" "$(c results --summary --purpose "measure the missed saves")" "MISSED_SAVE"
  printf '%s\n' \
    "2026-11-18T10:00Z CHECKPOINT_MISSED ddctl=1.17.1 project=app holder=cloud-a minutes=9" \
    "2026-11-18T10:10Z CHECKPOINT_MISSED ddctl=$V project=app holder=cloud-a minutes=10 kind=wait" \
    "2026-11-18T10:10Z RESTART_SEEN ddctl=$V project=app holder=cloud-a gap_min=10" \
    "2026-11-18T10:40Z CHECKPOINT_MISSED ddctl=$V project=app holder=cloud-a minutes=29 kind=gap" \
    "2026-11-18T10:40Z RESTART_SEEN ddctl=$V project=app holder=cloud-b gap_min=29" \
    "2026-11-18T10:50Z CHECKPOINT_MISSED ddctl=$V project=app holder=cloud-a minutes=8 kind=gap" \
    "2026-11-18T10:50Z RESTART_SEEN ddctl=$V project=web holder=cloud-a gap_min=8" \
    "2026-11-18T11:20Z CHECKPOINT_MISSED ddctl=$V project=app holder=cloud-a minutes=30 kind=gap" \
    "2026-11-18T11:21Z RESTART_SEEN ddctl=$V project=app holder=cloud-a gap_min=31" \
    "2026-11-18T12:00Z RESTART_SEEN ddctl=$V project=web holder=cloud-c gap_min=6" \
    "2026-11-18T12:00Z CHECKPOINT_MISSED ddctl=$V project=web holder=cloud-c minutes=6 kind=gap" \
    "2026-11-18T12:30Z CHECKPOINT_MISSED ddctl=$V project=app holder=cloud-a" >> "$al"
  out="$(c results --summary --purpose "measure the missed saves")"
  has "MISSED_SAVES counts each missed save, the ones with a restart of the same holder and project in the same minute, and each kind" "$out" "MISSED_SAVES: total=7 restart=2 wait=1 gap=4 not_recorded=2"
  has "MISSED_SAVE_MINUTES puts 6 to 9 under 10, 10 and 29 in 10 to 29, and 30 in 30 and up" "$out" "MISSED_SAVE_MINUTES: under_10=3 10_to_29=2 30_up=1 not_recorded=1"
  has "the VALUE line still counts each missed save as missed" "$out" "VALUE: helped=5 refused=0 missed=7"
  echo " a restart in the gap of a missed save"
  reset_world; export DD_NOW=$((T0+60)); al="$ROOT/real-world-results/AUTO.log"
  c task app start cloud-a 30 "the restart task" --boot aaaa1111 >/dev/null 2>&1
  export DD_NOW=$((T0+61)); c wait app "the long run" --holder cloud-a >/dev/null 2>&1
  export DD_NOW=$((T0+480)); c step app "one" "two: run the check in f" --holder cloud-a --boot bbbb2222 >/dev/null 2>&1
  has "a missed save of a step that sees a restart counts as a missed save with a restart" "$(c results --summary --purpose "measure the missed saves")" "MISSED_SAVES: total=1 restart=1 wait=1 gap=0 not_recorded=0"
  echo " results --show prints the lines of AUTO.log"
  c result chat-a OTHER "an entry of chat a" >/dev/null
  out="$(c results --show --purpose "read the evidence lines")"
  has "show with no chat prints AUTO.log" "$out" "FILE AUTO.log"
  has "show prints the lines of AUTO.log" "$out" "$(tail -n 1 "$al")"
  eq "AUTO.log comes after the files of the chats" "$(printf '%s\n' "$out" | grep '^FILE ' | tr '\n' ' ')" "FILE chat-a.md FILE AUTO.log "
  lacks "show CHAT prints no line of AUTO.log" "$(c results --show chat-a --purpose "read the entries of one chat")" "CHECKPOINT_MISSED"
  mv "$al" "$SIM/auto.real"; ln -s "$SIM/auto.real" "$al"
  lacks "show does not follow an AUTO.log that is a link" "$(c results --show --purpose "read the evidence lines")" "FILE AUTO.log"
  rm -f "$al"; mv "$SIM/auto.real" "$al"
  eq "phase 18, part 2: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  sec
  echo " corrections that name their entry"
  reset_world; rd="$ROOT/real-world-results"; export DD_NOW=$T0; t0="$(ts18 "$T0")"
  c result chat-a MISS "the first miss" --needed yes >/dev/null; c result chat-a MISS "the second miss" --needed yes >/dev/null
  c result chat-a GUARD_REFUSED "the network refused a download" --needed no >/dev/null; c result chat-a CORRECTION "a correction in text only" >/dev/null
  c result chat-b MISS "a miss of chat b in the same minute" --needed yes >/dev/null
  k="$(h "$rd/chat-a.md")"; i="$(wc -c < "$rd/chat-a.md" | tr -d ' ')"; export DD_NOW=$((T0+600))
  refuse "a correction of an entry that does not exist is refused" c result chat-c CORRECTION "x" --corrects "2026-01-01T00:00Z MISS" --in-chat chat-a
  refuse "a correction of entry 3 of 2 is refused" c result chat-c CORRECTION "x" --corrects "$t0 MISS 3" --in-chat chat-a
  refuse "a correction of entry 0 is refused" c result chat-c CORRECTION "x" --corrects "$t0 MISS 0" --in-chat chat-a
  has "a time in another form is refused with the form to use" "$(c result chat-c CORRECTION "x" --corrects "${t0%Z} MISS" --in-chat chat-a 2>&1)" "such as 2026-11-30T03:37Z"
  refuse "a correction of a correction is refused" c result chat-c CORRECTION "x" --corrects "$t0 CORRECTION" --in-chat chat-a
  has "a correction of a word that is no event is refused with the list of events" "$(c result chat-c CORRECTION "x" --corrects "$t0 MISSES" --in-chat chat-a 2>&1)" "the event of the wrong entry must be one of"
  refuse "--corrects with more words is refused" c result chat-c CORRECTION "x" --corrects "$t0 MISS 1 2" --in-chat chat-a
  refuse "--event CORRECTION is refused" c result chat-c CORRECTION "x" --corrects "$t0 MISS" --in-chat chat-a --event CORRECTION
  refuse "--event with a word that is no event is refused" c result chat-c CORRECTION "x" --corrects "$t0 MISS" --in-chat chat-a --event SOMETHING
  refuse "--corrects goes only with CORRECTION" c result chat-c MISS "x" --corrects "$t0 MISS"
  refuse "--event goes only with CORRECTION" c result chat-c OTHER "x" --event NONE
  refuse "a CORRECTION with --needed and no --corrects is refused" c result chat-c CORRECTION "x" --needed no
  has "--in-chat of a chat with no file is refused with the name of that chat" "$(c result chat-c CORRECTION "x" --corrects "$t0 MISS" --in-chat chat-zzz 2>&1)" "no results file for chat chat-zzz"
  check "a refused correction records nothing" test ! -e "$rd/chat-c.md"
  out="$(c result chat-c CORRECTION "the misses of chat a were not known to need the records" --corrects "$t0 MISS" --in-chat chat-a --needed unknown 2>&1)"
  has "a correction that names its entry is recorded" "$out" "RESULT CORRECTION recorded in real-world-results/chat-c.md"
  eq "the correction names the chat, the time and the event of the wrong entry" "$(grep '^- Corrects:' "$rd/chat-c.md")" "- Corrects: chat-a $t0 MISS"
  eq "the right answer goes into a Right needed line, not into a Needed line" "$(grep -c '^- Right needed: unknown$' "$rd/chat-c.md"):$(grep -c '^- Needed:' "$rd/chat-c.md")" "1:0"
  eq "the lines of a correction come in its own entry" "$(tail -n 2 "$rd/chat-c.md" | tr '\n' '|')" "- Corrects: chat-a $t0 MISS|- Right needed: unknown|"
  c result chat-c CORRECTION "the refusal came from the network, not from ddctl" --corrects "$t0 GUARD_REFUSED" --in-chat chat-a --event NONE >/dev/null
  eq "--event writes a Right event line" "$(grep -c '^- Right event: NONE$' "$rd/chat-c.md")" 1
  c result chat-a CORRECTION "the second miss was other work" --corrects "$t0 MISS 2" --event OTHER >/dev/null
  eq "a correction with no --in-chat names its own chat, and N names one entry" "$(grep '^- Corrects:' "$rd/chat-a.md")" "- Corrects: chat-a $t0 MISS 2"
  eq "the wrong entries stay as they are" "$(head -c "$i" "$rd/chat-a.md" | sha256sum | cut -c1-64)" "$k"
  out="$(c results --summary --purpose "measure the corrected counts")"
  has "the summary moves an entry to its right event" "$out" "OTHER: 1"
  has "the summary counts the entries that keep their event" "$out" "MISS: 2"
  lacks "an entry with the right event NONE is not counted" "$out" "GUARD_REFUSED:"
  has "the summary still counts each correction" "$out" "CORRECTION: 4"
  has "the CORRECTED line counts the changed entries, the entries not counted, the text-only corrections and the corrections with no entry" "$out" "CORRECTED: entries=3 not_counted=1 text_only=1 unmatched=0"
  has "the summary applies the right answer, and an entry that is not counted has no answer" "$out" "NEEDED: yes=1 no=0 unknown=2"
  echo " the later correction wins"
  export DD_NOW=$((T0+1200)); c result chat-b CORRECTION "entry 1 of chat a needed the records" --corrects "$t0 MISS 1" --in-chat chat-a --needed yes >/dev/null
  has "a later correction wins, also from a file that comes first" "$(c results --summary --purpose "measure the corrected counts")" "NEEDED: yes=2 no=0 unknown=1"
  c result chat-b CORRECTION "entry 1 of chat a did not need the records" --corrects "$t0 MISS 1" --in-chat chat-a --needed no >/dev/null
  out="$(c results --summary --purpose "measure the corrected counts")"
  has "of two corrections in the same minute, the one written last wins" "$out" "NEEDED: yes=1 no=1 unknown=1"
  c result chat-b CORRECTION "entry 2 of chat a did not need the records" --corrects "$t0 MISS 2" --in-chat chat-a --needed no >/dev/null
  out="$(c results --summary --purpose "measure the corrected counts")"
  has "a correction of the answer keeps the right event of an earlier correction" "$out" "OTHER: 1"
  echo " text that is no correction line"
  c result chat-d CORRECTION "- Corrects: chat-a $t0 MISS" --did "- Right event: NONE" >/dev/null
  printf '\n## %s CORRECTION\n- What happened: an entry of an old format\n- Needed: yes\n- Corrects: chat-zz %s MISS\n' "$t0" "$t0" >> "$rd/chat-d.md"
  out="$(c results --summary --purpose "measure the corrected counts")"
  has "a target in the text of an entry is text only" "$out" "text_only=2"
  has "a correction whose entry is not there counts as unmatched" "$out" "unmatched=1"
  has "a Needed line in a correction is no answer" "$out" "NEEDED: yes=1 no=2 unknown=0"
  has "help names the option --corrects" "$(c help)" '--corrects "TIME EVENT [N]"'
  eq "phase 18, part 3: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  unset DD_NOW
}
phase19(){
  echo "PHASE 19: the limit of a prompt (max_prompt_hours) and continuous runs (ddctl 1.20.0)"
  local pd al out rc l
  reset_world; pd="$ROOT/projects/app"; export DD_NOW=$T0
  echo " the settings"
  eq "max_prompt_hours is 4 by default" "$(c prefs | grep '^max_prompt_hours:')" "max_prompt_hours: 4"
  eq "the override setting is on by default" "$(c prefs | grep '^enable_user_prompt_to_override_max_prompt_hours:')" "enable_user_prompt_to_override_max_prompt_hours: on"
  printf 'max_prompt_hours: 4.5\n' > "$ROOT/PREFERENCES.md"; has "prefs --check refuses a fraction of an hour" "$(c prefs --check 2>&1)" "BAD line 1: max_prompt_hours"
  printf 'max_prompt_hours: 169\n' > "$ROOT/PREFERENCES.md"; has "prefs --check refuses 169 hours" "$(c prefs --check 2>&1)" "BAD line 1: max_prompt_hours"
  printf 'max_prompt_hours: 168\n' > "$ROOT/PREFERENCES.md"; lacks "prefs --check takes 168 hours" "$(c prefs --check 2>&1)" "BAD"
  c task app start cloud-a 30 "the long task" >/dev/null 2>&1
  eq "task start gives the task the limit of max_prompt_hours" "$(tail -n 1 "$pd/RUN.DUE")" "$((T0+168*3600)) active 168 setting prompt"
  printf 'max_prompt_hours: 200\n' > "$ROOT/PREFERENCES.md"; c task app start cloud-a 30 "the second task" >/dev/null 2>&1
  eq "a max_prompt_hours that ddctl cannot read counts as 4" "$(tail -n 1 "$pd/RUN.DUE")" "$((T0+4*3600)) active 4 setting prompt"
  eq "a new task adds one line to the run record" "$(grep -c '' "$pd/RUN.DUE")" 2
  for l in 1 2 3 4 5; do echo "0 ended 4 setting prompt" >> "$pd/RUN.DUE"; done; c task app start cloud-a 30 "the third task" >/dev/null 2>&1
  eq "a new task adds a line to a run record of 7 lines" "$(grep -c '' "$pd/RUN.DUE")" 8
  c task app start cloud-a 30 "the fourth task" >/dev/null 2>&1
  eq "a new task starts the run record again when it has 8 lines or more" "$(grep -c '' "$pd/RUN.DUE")" 1
  rm -f "$ROOT/PREFERENCES.md"
  echo " run start"
  l="$(cat "$pd/RUN.DUE")"
  refuse "run start refuses more hours than max_prompt_hours without --prompt" c run app start 5 --holder cloud-a
  refuse "run start refuses a fraction of an hour" c run app start 4.5 --prompt --holder cloud-a
  refuse "run start refuses 0 hours" c run app start 0 --prompt --holder cloud-a
  refuse "run start needs the holder of the task" c run app start 2 --holder cloud-b
  eq "a refused run start changes no record" "$(cat "$pd/RUN.DUE")|$(test -e "$pd/RUN" && echo RUN)" "$l|"
  printf 'enable_user_prompt_to_override_max_prompt_hours: off\n' > "$ROOT/PREFERENCES.md"
  refuse "with the override off, the hours of a prompt cannot go above max_prompt_hours" c run app start 5 --prompt --holder cloud-a
  check "with the override off, a prompt can still ask for fewer hours" c run app start 3 --prompt --holder cloud-a
  printf 'enable_user_prompt_to_override_max_prompt_hours: yes\n' > "$ROOT/PREFERENCES.md"
  refuse "an override value that ddctl cannot read counts as off" c run app start 5 --prompt --holder cloud-a
  rm -f "$ROOT/PREFERENCES.md"; out="$(c run app start 200 --prompt --holder cloud-a 2>&1)"
  has "with the override on, the hours of a prompt go above 168" "$out" "RUN STARTED continuous hours=200 source=prompt"
  has "a run with no scheduled task asks for one" "$out" "WATCHDOG_DUE: create the hourly scheduled task"
  eq "the run of 200 hours ends 200 hours from now" "$(tail -n 1 "$pd/RUN.DUE")" "$((T0+200*3600)) active 200 prompt continuous"
  c run app start default --holder cloud-a >/dev/null 2>&1
  eq "run start default takes max_prompt_hours" "$(tail -n 1 "$pd/RUN.DUE")" "$((T0+4*3600)) active 4 setting continuous"
  eq "phase 19, part 1: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  sec
  echo " the limit of a prompt"
  reset_world; pd="$ROOT/projects/app"; al="$ROOT/real-world-results/AUTO.log"; export DD_NOW=$T0
  c task app start cloud-a 30 "the limit task" >/dev/null 2>&1
  export DD_NOW=$((T0+4*3600-1)); lacks "no RUN_LIMIT before the limit" "$(c step app "one" "two: run the check in f" --holder cloud-a 2>&1)" "RUN_LIMIT"
  export DD_NOW=$((T0+4*3600)); out="$(c step app "two" "three: run the check in f" --holder cloud-a 2>&1)"; rc=$?
  has "step prints RUN_LIMIT at the limit" "$out" "RUN_LIMIT: the work of this prompt reached its limit of 4 hours (max_prompt_hours)"
  eq "step gives exit 7 at the limit" "$rc" 7
  c timer app --holder cloud-a >/dev/null 2>&1; eq "timer gives exit 7 at the limit" "$?" 7
  eq "the limit is on record one time in AUTO.log" "$(grep -c ' RUN_LIMIT ' "$al")" 1
  export DD_NOW=$((T0+5*3600))
  has "a plain take after RUN_LIMIT is refused while the task is not paused" "$(c task app take cloud-b 30 2>&1)" "RUN_LIMIT: the work of this prompt reached its limit"
  c task app take cloud-b 30 --new-prompt >/dev/null 2>&1
  eq "take --new-prompt after RUN_LIMIT gives a new limit from now" "$(tail -n 1 "$pd/RUN.DUE")" "$((T0+9*3600)) active 4 setting prompt"
  export DD_NOW=$((T0+9*3600)); c step app "x" "y: run the check in f" --holder cloud-b >/dev/null 2>&1; c task app pause "the run limit is reached" >/dev/null 2>&1
  export DD_NOW=$((T0+9*3600+60)); lacks "pause ends the run: no RUN_LIMIT after it" "$(c task app show 2>&1; c timer app --holder cloud-b 2>&1)" "RUN_LIMIT"
  export DD_NOW=$((T0+10*3600)); c task app take cloud-c 30 >/dev/null 2>&1
  eq "a take after a pause gives a new limit from now" "$(tail -n 1 "$pd/RUN.DUE")" "$((T0+14*3600)) active 4 setting prompt"
  c task app handoff "desktop: apply the job" --holder cloud-c >/dev/null 2>&1
  export DD_NOW=$((T0+20*3600)); c task app take desktop-d 30 >/dev/null 2>&1
  eq "a take of a handoff after its limit counts as a new prompt" "$(tail -n 1 "$pd/RUN.DUE")" "$((T0+24*3600)) active 4 setting prompt"
  export DD_NOW=$((T0+24*3600)); out="$(c step app "z" "w: run the check in f" --holder desktop-d 2>&1)"; rc=$?
  has "a desktop holder gets RUN_LIMIT too" "$out" "RUN_LIMIT"
  eq "a desktop step gives exit 7 at the limit" "$rc" 7
  eq "phase 19, part 2: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  sec
  echo " a continuous run: the scheduled task and the monitor"
  reset_world; pd="$ROOT/projects/app"; export DD_NOW=$T0
  c task app start cloud-a 30 "the continuous task" >/dev/null 2>&1; c run app start 72 --prompt --holder cloud-a >/dev/null 2>&1
  has "monitor says WATCHDOG_DUE for a run with no scheduled task" "$(c monitor app 2>&1)" "WATCHDOG_DUE: the run has no scheduled task"
  refuse "run watchdog refuses an id that does not start with trig_" c run app watchdog job_01abc --holder cloud-a
  refuse "run watchdog refuses an id with other characters" c run app watchdog 'trig_a;b' --holder cloud-a
  c run app watchdog trig_01AbC-x_9 --holder cloud-a >/dev/null 2>&1
  has "run watchdog records the id" "$(c run app show)" "watchdog: trig_01AbC-x_9"
  export DD_NOW=$((T0+600)); out="$(c monitor app 2>&1)"
  has "monitor says RUN_OK while an agent holds the task" "$out" "RUN_OK: cloud-a holds the task"
  lacks "a scheduled task set 10 minutes ago is not stale" "$out" "WATCHDOG_STALE"
  export DD_NOW=$((T0+9000)); out="$(c monitor app 2>&1)"
  has "monitor says WATCHDOG_STALE after 150 minutes with no firing" "$out" "WATCHDOG_STALE: the scheduled task trig_01AbC-x_9 did not fire for 150 minutes"
  has "monitor says RESUME_DUE when the lease ran out" "$out" "RESUME_DUE: no agent holds the task"
  has "monitor says MONITOR_RESTARTED after more than 65 minutes" "$out" "MONITOR_RESTARTED: the monitor did not run for 140 minutes"
  c monitor app --fired >/dev/null 2>&1
  has "monitor --fired records the firing" "$(c run app show)" "last firing: $(ts18 $((T0+9000)))"
  export DD_NOW=$((T0+12600)); lacks "a firing starts the clock of the scheduled task again" "$(c monitor app 2>&1)" "WATCHDOG_STALE"
  refuse "monitor --seconds refuses more than 170" c monitor app --seconds 171
  has "take --continue-run takes a run that is on" "$(c task app take linked-w0330 30 --continue-run 2>&1)" "TASK TAKEN"
  eq "take --continue-run keeps the limit of the run" "$(tail -n 1 "$pd/RUN.DUE")" "$((T0+72*3600)) active 72 prompt continuous"
  export DD_NOW=$((T0+12600+1500)); c monitor app --holder linked-w0330 >/dev/null 2>&1
  eq "monitor keeps the lease of its holder when less than 10 minutes are left" "$(c task app show | grep '^until:')" "until: $(ts18 $((T0+12600+1500+1800)))"
  c task app yield "go on with the check in f" --after-time +2h --holder linked-w0330 >/dev/null 2>&1
  has "monitor says RUN_WAITING for a task that waits for a time" "$(c monitor app 2>&1)" "RUN_WAITING: the task is yielded"
  export DD_NOW=$((T0+14100+7200)); has "monitor says RESUME_DUE when the wait is over" "$(c monitor app --fired 2>&1)" "RESUME_DUE: the task is yielded and ready"
  eq "phase 19, part 3: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  sec
  echo " the end of a continuous run"
  reset_world; pd="$ROOT/projects/app"; export DD_NOW=$T0
  c task app start cloud-a 30 "the end task" >/dev/null 2>&1; c run app start 10 --prompt --holder cloud-a >/dev/null 2>&1; c run app watchdog trig_end1 --holder cloud-a >/dev/null 2>&1
  export DD_NOW=$((T0+10*3600)); out="$(c monitor app 2>&1)"; rc=$?
  has "monitor says RUN_LIMIT at the limit of the run" "$out" "RUN_LIMIT: the work of this prompt reached its limit of 10 hours (the hours that the prompt stated)"
  eq "monitor gives exit 7 at the limit" "$rc" 7
  has "monitor names the scheduled task to delete at the limit" "$out" "WATCHDOG_DELETE: the run is over (the limit is reached). Delete its scheduled task trig_end1"
  has "take --continue-run refuses a run at its limit" "$(c task app take linked-w1000 30 --continue-run 2>&1)" "RUN_LIMIT"
  has "index prints RUN_LIMIT for a run past its limit" "$(c index app)" "RUN_LIMIT app: the continuous run reached its limit of 10 hours"
  has "pause names the scheduled task of the run to delete" "$(c task app pause "the run limit is reached" 2>&1)" "WATCHDOG_DELETE: the run is over (the task is paused). Delete its scheduled task trig_end1"
  has "take --continue-run refuses a run that ended" "$(c task app take linked-w1100 30 --continue-run 2>&1)" "RUN_ENDED"
  has "monitor says RUN_ENDED for a run that ended" "$(c monitor app 2>&1)" "RUN_ENDED: the run is over"
  echo " the end by done, by a new task and by run end, and the index"
  reset_world; pd="$ROOT/projects/app"; export DD_NOW=$T0
  c task app start cloud-a 30 "task one" >/dev/null 2>&1; c run app start 20 --prompt --holder cloud-a >/dev/null 2>&1; c run app watchdog trig_one --holder cloud-a >/dev/null 2>&1
  has "index prints a RUN line for a continuous run" "$(c index app)" "RUN app: continuous, 20 hours (prompt), until $(ts18 $((T0+20*3600))) (20h00m00s left), scheduled task: trig_one"
  has "task done names the scheduled task of the run to delete" "$(c task app done --holder cloud-a 2>&1)" "WATCHDOG_DELETE: the run is over (the task is done). Delete its scheduled task trig_one"
  c task app start cloud-a 30 "task two" >/dev/null 2>&1; c run app start 20 --prompt --holder cloud-a >/dev/null 2>&1; c run app watchdog trig_two --holder cloud-a >/dev/null 2>&1
  has "a new task ends the continuous run and names its scheduled task" "$(c task app start cloud-a 30 "task three" 2>&1)" "WATCHDOG_DELETE: the run is over (a new task replaced the task). Delete its scheduled task trig_two"
  c run app start 20 --prompt --holder cloud-a >/dev/null 2>&1; c run app watchdog trig_three --holder cloud-a >/dev/null 2>&1
  has "run end names the scheduled task of the run to delete" "$(c run app end "the user stopped it" --holder cloud-a 2>&1)" "WATCHDOG_DELETE: the run is over (the user stopped it). Delete its scheduled task trig_three"
  eq "run end ends the run" "$(tail -n 1 "$pd/RUN.DUE")" "0 ended 20 prompt continuous"
  c run app start 20 --prompt --holder cloud-a >/dev/null 2>&1; printf 'status: done\n' >> "$pd/TASK"
  has "monitor says RUN_DONE when the task is done and the run is still on" "$(c monitor app 2>&1)" "RUN_DONE: the task is done"
  mkdir -p "$HOMEX/code/web"; c init web "$HOMEX/code/web" >/dev/null 2>&1
  has "monitor says RUN_NONE for a project with no run" "$(c monitor web 2>&1)" "RUN_NONE"
  eq "phase 19, part 4: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  unset DD_NOW
}
phase20(){
  echo "PHASE 20: the defaults of a new install (ddctl 1.21.0)"
  local pf rd k
  KEEP_DEFAULTS=1 reset_world; pf="$ROOT/PREFERENCES.md"; rd="$ROOT/real-world-results"; export DD_NOW=$T0
  eq "a new install starts in eco mode" "$(c workers | cut -d' ' -f1,2)" "workers=0 mode=eco"
  eq "a new install gives complex work to Sonnet first" "$(c model complex | cut -d' ' -f1)" "model=sonnet"
  eq "a new install asks no question about Fable" "$(for k in mechanical standard complex security hardest; do c model $k; done | grep -c 'ask=')" 0
  c task app start linked-n 30 "the first task" >/dev/null 2>&1
  eq "a new install stops its workers at 500000 tokens" "$(c tokens app show --holder linked-n)" "tokens used=0 limit=500000 state=ok"
  eq "a new install gives each prompt 4 hours" "$(tail -n 1 "$ROOT/projects/app/RUN.DUE")" "$((T0+4*3600)) active 4 setting prompt"
  has "on a new install, ddctl result records nothing and says so" "$(c result chat-n OTHER "x" 2>&1)" "RESULTS_OFF"
  c task app done --holder linked-n >/dev/null 2>&1
  eq "on a new install, no event of a real chat is recorded" "$(ls "$rd" 2>/dev/null | grep -c -E 'chat-n|AUTO')" 0
  eq "the settings file of a new install shows the three values" "$(grep -E '^(mode|worker_token_limit|real_world_results):' "$pf" | tr '\n' ' ')" "mode: eco real_world_results: off worker_token_limit: 500000 "
  echo " an install that is there keeps its own values"
  for k in "mode auto" "worker_token_limit 3000000" "real_world_results on" "max_prompt_hours 168"; do sed -i "s/^${k% *}: .*/${k% *}: ${k#* }/" "$pf"; done; k="$(grep -E '^[a-z_]+:' "$pf")"
  c init-root "$ROOT" >/dev/null 2>&1
  eq "an update changes no value that is in the settings file" "$(grep -E '^[a-z_]+:' "$pf")" "$k"
  c result chat-n OTHER "x" >/dev/null 2>&1; check "with real_world_results: on, an entry is recorded" test -s "$rd/chat-n.md"
  echo " a settings file with no such lines"
  printf 'plan: pro\n' > "$pf"
  eq "with no lines in the settings file, ddctl uses the same defaults" "$(c workers | cut -d' ' -f1,2) $(c tokens app show --holder linked-n | cut -d' ' -f3) $(c result chat-o OTHER x 2>&1 | cut -d: -f1)" "workers=0 mode=eco limit=500000 RESULTS_OFF"
  eq "phase 20: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  unset DD_NOW
}
phase21(){
  echo "PHASE 21: keep and undo: an undo for each change (ddctl 1.22.0)"
  local A=20261124-1000-a B=20261124-1100-b out pd n s
  ed(){ printf '%s\n' "$2" > "$PROJ/$1"; touch -d "@$3" "$PROJ/$1"; }   # ed FILE TEXT EPOCH: an edit at that time
  k(){ DD_NOW="$1" c keep "$PROJ" "${@:2}"; }                            # k EPOCH FILE...
  names(){ c undo "$PROJ" --list | cut -d' ' -f2; }
  reset_world; pd="$ROOT/projects/app"; export DD_NOW=$((T0+100))
  echo " part 1: keep"
  out="$(c keep "$PROJ" src/parser.py "docs/legacy notes.md" new.txt --note "strip the input")"
  has "keep names the restore point, the number of files and the project" "$out" "files=3 project=app"
  has "keep also prints the line of route" "$out" "route=conditions min_tool_calls=10"
  s="$(printf '%s\n' "$out" | sed -n 's/^KEPT \([^ ]*\) .*/\1/p')"
  eq "keep saves a whole copy of each file" "$(h "$pd/snapshots/$s/files/src/parser.py") $(h "$pd/snapshots/$s/files/docs/legacy notes.md")" "$(h "$PROJ/src/parser.py") $(h "$PROJ/docs/legacy notes.md")"
  eq "keep takes a full path, and a path that starts with ./" "$(c keep "$PROJ" "$PROJ/README.md" ./docs/logo.bin >/dev/null; for n in "$pd"/snapshots/*/SNAPSHOT.txt; do grep -c -x -E '[0-9a-f]{64}  (README.md|docs/logo.bin)' "$n"; done | sort -rn | head -n 1)" 2
  c task app start desktop-t 30 "a task" >/dev/null; c keep "$PROJ" README.md >/dev/null
  lacks "keep is not the restore point of a task that is open" "$(c task app show)" "snapshot:"
  c task app done --holder desktop-t >/dev/null
  mkdir -p "$HOMEX/code/My App (v2)" "$HOMEX/code/other/app"; echo x > "$HOMEX/code/My App (v2)/x.txt"; echo y > "$HOMEX/code/other/app/y.txt"
  has "keep sets up the records of a new folder, by the naming rule" "$(c keep "$HOMEX/code/My App (v2)" x.txt)" "project=my-app-v2"
  has "a second folder with the same name gets records of its own" "$(c keep "$HOMEX/code/other/app" y.txt)" "project=app-2"
  n="$(ls "$pd/snapshots" | wc -l)"; out="$(c keep "$PROJ" README.md src 2>&1)"
  eq "keep refuses a folder, and saves nothing" "$? $(ls "$pd/snapshots" | wc -l) $(printf '%s' "$out" | grep -c 'is a folder')" "2 $n 1"
  out="$(c snapshot app "$PROJ" README.md src 2>&1)"
  eq "snapshot refuses a folder too" "$? $(ls "$pd/snapshots" | wc -l)" "2 $n"
  out="$(c keep "$PROJ" README.md ../IMPORTANT.txt 2>&1)"
  eq "keep refuses a path outside the project" "$? $(ls "$pd/snapshots" | wc -l)" "2 $n"
  echo "TOKEN" > "$PROJ/.env"; out="$(c keep "$PROJ" README.md .env 2>&1)"
  eq "keep makes no copy of a protected file" "$(find "$ROOT" -name .env | wc -l | tr -d ' ')" 0
  has "keep says that a protected file is not kept" "$out" "NOT_KEPT .env"
  reset_world; for n in $(seq 98); do mkdir "$ROOT/projects/app/snapshots/$((T0-n))-1"; done
  eq "at the 100th restore point, keep asks for a look at the size" "$(c keep "$PROJ" README.md | grep -c MANY_POINTS) $(c keep "$PROJ" README.md | grep -c '^MANY_POINTS 100: run ddctl index app') $(c keep "$PROJ" README.md | grep -c MANY_POINTS)" "0 1 0"
  echo " part 2: undo of small edits"
  reset_world; pd="$ROOT/projects/app"; export DD_NOW=$((T0+5000))
  k $((T0+100)) src/parser.py new.txt "docs/legacy notes.md" --note "strip the input" >/dev/null
  ed src/parser.py "first edit" $((T0+110)); ed new.txt "made by the edit" $((T0+110)); rm -r "$PROJ/docs"
  k $((T0+200)) src/parser.py --note "second edit" >/dev/null; ed src/parser.py "second edit" $((T0+210)); n="$(tree_hash)"
  eq "undo --list names each change, the newest first" "$(c undo "$PROJ" --list | sed 's/^UNDO_POINT [^ ]* //')" "$(printf '%s keep files=1 second edit\n%s keep files=3 strip the input' "$(date -u -d "@$((T0+200))" +%Y-%m-%dT%H:%MZ)" "$(date -u -d "@$((T0+100))" +%Y-%m-%dT%H:%MZ)")"
  eq "undo --list changes no file" "$(tree_hash)" "$n"
  out="$(c undo "$PROJ" 2>&1)"
  eq "undo puts back the file as it was before the last edit" "$(cat "$PROJ/src/parser.py")" "first edit"
  has "undo says what it took back" "$out" "files=1 project=app second edit"
  c undo "$PROJ" >/dev/null 2>&1
  eq "a second undo goes one change further back" "$(sed -n 1p "$PROJ/src/parser.py")" "def parse(x):"
  check "undo moves a file away that the edit made" test ! -e "$PROJ/new.txt"
  eq "the file that undo moved away is in the records" "$(find "$pd/snapshots" -path '*/removed/new.txt' -exec cat {} +)" "made by the edit"
  eq "undo brings back a deleted file, also when its folder is gone" "$(cat "$PROJ/docs/legacy notes.md" 2>/dev/null)" "old notes"
  n="$(tree_hash)"; out="$(c undo "$PROJ" 2>&1)"; eq "with nothing left, undo stops and says so" "$? $(printf '%s' "$out" | grep -c 'no change left to undo')" "2 1"
  s="$(sed -n '$s/.* //p' "$pd/UNDO.log")"; c undo "$PROJ" "$s" >/dev/null 2>&1
  eq "an undo can be taken back" "$(cat "$PROJ/src/parser.py" "$PROJ/new.txt" 2>/dev/null | tr '\n' '|')" "first edit|made by the edit|"
  eq "a change that came back can be undone again" "$(c undo "$PROJ" --list | grep -c 'strip the input')" 1
  eq "the files that undo saved first are not a change of their own" "$(names | wc -l | tr -d ' ')" 1
  has "the log of the project names the undo" "$(cat "$pd/LOG.md")" "UNDO keep"
  has "the undo is in the record of results" "$(cat "$ROOT/real-world-results/AUTO.log")" "RESTORED ddctl="
  reset_world; pd="$ROOT/projects/app"; export DD_NOW=$((T0+5000)); n="$(h "$PROJ/README.md")"
  k $((T0+100)) README.md >/dev/null; ed README.md "older" $((T0+110)); k $((T0+200)) src/parser.py >/dev/null; ed src/parser.py "newer" $((T0+210)); s="$(names | tail -n 1)"
  c undo "$PROJ" "$s" >/dev/null 2>&1; eq "undo with a name takes back that change only" "$(h "$PROJ/README.md") $(cat "$PROJ/src/parser.py")" "$n newer"
  ed README.md "a new text" $((T0+300)); out="$(c undo "$PROJ" "$s" 2>&1)"
  eq "a change that is undone already is not undone again" "$? $(cat "$PROJ/README.md")" "2 a new text"
  echo " a file that changed again later, a damaged copy, a folder with no records"
  reset_world; pd="$ROOT/projects/app"; export DD_NOW=$((T0+90000)); k $((T0+100)) README.md src/parser.py >/dev/null; ed README.md "by Claude" $((T0+110)); ed src/parser.py "by the user, the next day" $((T0+86000))
  out="$(c undo "$PROJ" 2>&1)"; n=$?
  eq "a file that changed again more than an hour later stops the undo (exit 5)" "$n $(printf '%s' "$out" | grep -c 'LATER_EDIT: src/parser.py changed again')" "5 1"
  eq "after that stop, no file is changed" "$(cat "$PROJ/README.md" "$PROJ/src/parser.py" | tr '\n' '|')" "by Claude|by the user, the next day|"
  c undo "$PROJ" --force >/dev/null 2>&1; eq "undo --force goes on" "$(cat "$PROJ/README.md")" "# App"
  eq "undo --force first saves the later text" "$(grep -r -l -x "by the user, the next day" "$pd/snapshots" | wc -l | tr -d ' ')" 1
  reset_world; pd="$ROOT/projects/app"; export DD_NOW=$((T0+5000)); k $((T0+100)) README.md src/parser.py >/dev/null; ed README.md "e1" $((T0+110)); ed src/parser.py "e2" $((T0+110)); n="$(tree_hash)"
  for s in "$pd"/snapshots/*/files/src/parser.py; do echo damaged > "$s"; done; out="$(c undo "$PROJ" 2>&1)"
  eq "a damaged saved copy stops the undo before any change" "$? $(tree_hash)" "2 $n"
  mkdir -p "$HOMEX/code/fresh"; echo z > "$HOMEX/code/fresh/z.txt"; out="$(c undo "$HOMEX/code/fresh" 2>&1)"
  eq "undo in a folder with no records stops and says so" "$? $(printf '%s' "$out" | grep -c 'no records for this folder')" "2 1"
  reset_world; export DD_NOW=$((T0+5000)); DD_NOW=$((T0+100)) c snapshot app "$PROJ" README.md >/dev/null; ed README.md "an edit with records" $((T0+110)); c undo "$PROJ" >/dev/null 2>&1
  eq "undo also takes back small work that has a snapshot" "$(cat "$PROJ/README.md")" "# App"
  echo " part 3: undo of finished jobs"
  reset_world; pd="$ROOT/projects/app"; export DD_NOW=$((T0+100)); k $((T0+50)) README.md >/dev/null; ed README.md "small edit" $((T0+60)); n="$(tree_hash)"
  job5 "$A" "MODIFY src/parser.py v2" "NEW src/extra.py made by the job" "DELETE docs/logo.bin"; c apply app "$A" "$PROJ" --holder d >/dev/null
  out="$(c undo "$PROJ" 2>&1)"; eq "a job that is not finished stops the undo and gives the way on" "$? $(printf '%s' "$out" | grep -c "not finished: $A.*ddctl rollback")" "2 1"
  c finish app "$A" 0 APPLIED "ok" --holder d >/dev/null; c undo "$PROJ" >/dev/null 2>&1
  eq "undo puts back all files of a finished job" "$(tree_hash)" "$n"
  c undo "$PROJ" >/dev/null 2>&1; eq "after the job, undo goes on with the change before it" "$(cat "$PROJ/README.md")" "# App"
  reset_world; pd="$ROOT/projects/app"; export DD_NOW=$((T0+100)); job5 "$A" "MODIFY src/parser.py v2" "MODIFY README.md r2"; c apply app "$A" "$PROJ" --holder d >/dev/null; c finish app "$A" 0 APPLIED "ok" --holder d >/dev/null
  ed README.md "the user goes on" $((T0+130)); out="$(c undo "$PROJ" 2>&1)"
  eq "a file that changed after a job stops the undo at once (exit 5)" "$? $(cat "$PROJ/src/parser.py" "$PROJ/README.md" | tr '\n' '|')" "5 v2|the user goes on|"
  ed README.md r2 $((T0+140)); export DD_NOW=$((T0+30*DAY)); c archive app >/dev/null; check "the job is in the archive now" test ! -e "$pd/jobs/$A"
  c undo "$PROJ" >/dev/null 2>&1; eq "undo also finds a job in the archive" "$(tree_hash)" "$PRE"
  job5 "$B" "MODIFY README.md r3"; c finish app "$B" 1 REJECTED "no" >/dev/null 2>&1; eq "a rejected job is not a change to undo" "$(names | wc -l | tr -d ' ')" 0
  echo " part 4: other sessions, the user's limits, blocked deletes"
  reset_world; pd="$ROOT/projects/app"; export DD_NOW=$((T0+500)); k $((T0+100)) README.md >/dev/null; ed README.md "e1" $((T0+110)); c task app start desktop-other 30 "work" >/dev/null
  out="$(c undo "$PROJ" --holder desktop-me 2>&1)"; eq "undo stops while another session holds the task (exit 4)" "$? $(cat "$PROJ/README.md")" "4 e1"
  c undo "$PROJ" --holder desktop-other >/dev/null 2>&1; eq "the session that holds the task can undo" "$(cat "$PROJ/README.md")" "# App"
  c task app done --holder desktop-other >/dev/null; k $((T0+200)) README.md >/dev/null; ed README.md "e2" $((T0+210)); sed -i 's/^linked_apply: .*/linked_apply: never/' "$ROOT/PREFERENCES.md"
  out="$(c undo "$PROJ" --holder linked-x 2>&1)"; eq "with linked_apply: never, a linked session cannot undo" "$? $(cat "$PROJ/README.md")" "2 e2"
  reset_world; pd="$ROOT/projects/app"; export DD_NOW=$((T0+500)); k $((T0+100)) made.txt >/dev/null; ed made.txt "made" $((T0+110)); make_bridge; BRIDGE=1
  out="$(c undo "$PROJ" 2>&1)"; has "with blocked deletes, undo says how to go on" "$out" "request delete permission"
  grant "$PROJ"; c undo "$PROJ" >/dev/null 2>&1; BRIDGE=0
  check "after the permission, the same undo finishes" test ! -e "$PROJ/made.txt"
  eq "phase 21: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  unset DD_NOW
}
case "${1:-all}" in
  phase1) phase1;; phase2) phase2;; phase3) phase3;; phase4) phase4;; phase5) phase5;; phase6) phase6;; phase7) phase7;; phase8) phase8;; phase9) phase9;; phase10) phase10;; phase11) phase11;; phase12) phase12;; phase13) phase13;; phase14) phase14;; phase15) phase15;; phase16) phase16;; phase17) phase17;; phase18) phase18;; phase19) phase19;; phase20) phase20;; phase21) phase21;; random) random_sim "${2:-100}";; random-bridge) random_bridge "${2:-50}";;
  all) phase1; phase2; phase3; phase4; phase5; phase6; phase7; phase8; phase9; phase10; phase11; phase12; phase13; phase14; phase15; phase16; phase17; phase18; phase19; phase20; phase21; random_sim "${2:-100}"; random_bridge "${2:-50}";;
esac
echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]

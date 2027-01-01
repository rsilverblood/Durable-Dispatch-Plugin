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
  echo " the quick look for work in a job folder (has_work)"
  sec
  reset_world
  hw(){ # hw NAME WANT CMD: a job with an expired lease and one thing in its folder
    local j="20261124-1300-hw$((HWN=HWN+1))" jd; DD_NOW=$T0 c ticket app "$j" >/dev/null; jd="$ROOT/projects/app/jobs/$j"; (cd "$jd" && eval "$3"); eq "has_work: $1" "$(DD_NOW=$((T0+7200)) c state app "$j")" "$2"; }
  local HWN=0
  hw "an empty job is open" OPEN :
  hw "a file counts" INTERRUPTED 'echo a > x.txt'
  hw "a hidden file counts" INTERRUPTED 'echo a > .x'
  hw "a file two folders deep counts" INTERRUPTED 'mkdir -p files/a; echo a > files/a/x.txt'
  hw "an empty folder does not count" OPEN 'mkdir -p files/a'
  hw "files in backup, removed and scratch do not count" OPEN 'mkdir backup removed scratch; echo a > backup/x; echo a > removed/x; echo a > scratch/x'
  hw "a plain file named backup does not count" OPEN 'echo a > backup'
  hw "a leftover temporary file does not count" OPEN 'echo a > LEASE.tmp; echo a > LEASE.tmp.123'
  hw "a file x.tmp.1a counts" INTERRUPTED 'echo a > x.tmp.1a'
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
  mkdir -p "$ROOT/projects/app/snapshots/$((T0+199*DAY))-7/files"; printf 'x\n' > "$ROOT/projects/app/snapshots/$((T0+199*DAY))-7/SNAPSHOT.txt"; head -c 3200000 /dev/zero > "$ROOT/projects/app/snapshots/$((T0+199*DAY))-7/files/big"
  lacks "purge --auto leaves a snapshot below the age" "$(c purge app --auto --dry-run)" "$((T0+199*DAY))-7"; has "a size of 3 MB shows as MB" "$(c usage)" "total=3."
  out="$(c purge app --auto --dry-run)"; has "the dry run lists the old snapshot" "$out" "WOULD_PURGE snapshot $old"
  out="$(c purge app --all)"; has "purge removes the old snapshot" "$out" "PURGED snapshot $old"
  check "the snapshot of the unfinished task stays, even with --all" test -f "$ROOT/projects/app/snapshots/$snap/SNAPSHOT.txt"
  for k in pause handoff yield; do case "$k" in pause) c task app pause "a break" >/dev/null 2>&1;; *) c task app take desktop-2 30 >/dev/null 2>&1; c task app $k "the next step" --holder desktop-2 >/dev/null 2>&1;; esac   # 1.25.2: a yielded task is unfinished work too
    out="$(c purge app --all --dry-run)"; lacks "after $k, a purge does not take the snapshot of the task" "$out" "$snap"; done
  has "the task is yielded now" "$(c task app show)" "status: yielded"; c task app take desktop-2 30 >/dev/null 2>&1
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
  eq "prefs prints the value in use for all 35" "$(c prefs | wc -l | tr -d ' ')" 35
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
  for k in "$A" "$B" "$C"; do c ticket app "$k" --goal g --scope "files of $k" --done true --venue cloud --issuer cloud-x >/dev/null; done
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
  has "a missing setting goes after the one before it in the list" "$o" "plan fable opus_effort mode max_workers team_advised_chats team_default_chats team_verify_plan ask_priorities help_line resume_prompt"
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
  { echo "exceed_max_workers: mode_override"; echo "mode_type: static_mode   # my reason"; echo "worker_wait_minutes: 45"; echo "worker_wait_seconds: 900"; echo "resume_ask_percent: 50"; echo "agent_last_step_margin: 600"; echo "connector_edits: never"; echo "test_sessions: ask"; echo "team_max_chats: 9"; } >> "$pf"
  out="$(c prefs --check 2>&1)"
  eq "prefs --check names each of the 9 lines of settings that ddctl took out" "$(printf '%s\n' "$out" | grep -c '^RETIRED line')" 9
  out="$(c init-root "$ROOT")"
  has "init-root says which old line it took out, with the old value" "$out" "REMOVED connector_edits (was: never): no setting since ddctl 1.15.0"
  eq "init-root takes out each of the 9 old lines" "$(grep -c -E '^(exceed_max_workers|mode_type|worker_wait_minutes|worker_wait_seconds|resume_ask_percent|agent_last_step_margin|connector_edits|test_sessions|team_max_chats):' "$pf")" 0
  eq "the settings file has 35 settings after the update" "$(grep -c -E '^[a-z_]+:' "$pf")" 35; has "init-root says what counts now in place of team_max_chats" "$out" "REMOVED team_max_chats (was: 9): no setting since ddctl 1.27.0. Now max_workers"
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
fn_lib(){ sed -e '/^CMD="\${1:-help}"/d' -e '/^case "\$CMD" in .*exit;; esac$/d' -e '/^case "\$CMD" in help|/,/^  exit;; esac$/d' -e '/^case "\$CMD" in$/,$d' "$1" > "$2"; }   # fn_lib DDCTL OUT: the functions of ddctl, with no command that runs
auto_lib(){ fn_lib "$DDCTL" "$SIM/ddlib.sh"; }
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
  eq "prefs --classes prints 35 lines" "$(printf '%s\n' "$out" | grep -c .)" 35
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
  c ticket app 20261128-1331-e --depends "$B" --depends "$C" >/dev/null 2>&1; eq "a ticket keeps each --depends" "$(sed -n 's/^Depends on: //p' "$ROOT/projects/app/jobs/20261128-1331-e/TICKET.md")" "$B $C"
  c ticket app 20261128-1332-f --depends "$B, $C" >/dev/null 2>&1; eq "a ticket takes a list of dependencies" "$(sed -n 's/^Depends on: //p' "$ROOT/projects/app/jobs/20261128-1332-f/TICKET.md")" "$B $C"
  refuse "one missing job in a list of dependencies refuses the ticket" c ticket app 20261128-1333-g --depends "$B 20261128-0000-missing"
  refuse "a job cannot depend on itself" c ticket app 20261128-1333-g --depends 20261128-1333-g
  refuse "an option that is given two times is refused" c ticket app 20261128-1333-g --goal one --goal two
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
  eq "route prints the default cutoffs" "$(c route)" "route=conditions min_tool_calls=10 min_files=5 linked_apply=ask ask_priorities=true help_line=true"
  c prefs set route_min_tool_calls 25 >/dev/null; c prefs set route_min_files 8 >/dev/null; c prefs set route always >/dev/null
  eq "route prints the cutoffs of the user" "$(c route)" "route=always min_tool_calls=25 min_files=8 linked_apply=ask ask_priorities=true help_line=true"
  c prefs set linked_apply auto >/dev/null
  has "route prints the linked_apply value of the user" "$(c route)" "linked_apply=auto"
  refuse "a route value that is not an option is refused" c prefs set route sometimes
  refuse "a cutoff of 0 tool calls is refused" c prefs set route_min_tool_calls 0
  refuse "a cutoff above 1000 files is refused" c prefs set route_min_files 1001
  refuse "route takes no extra word" c route extra
  printf 'route_min_tool_calls: many\nroute_min_files: 0\nroute: perhaps\n' > "$ROOT/PREFERENCES.md"
  eq "values in the file that ddctl cannot use count as the defaults" "$(c route)" "route=conditions min_tool_calls=10 min_files=5 linked_apply=ask ask_priorities=true help_line=true"
  echo " part 2: the priorities of the chat, and the choices of the user"
  local o DP='PRIORITIES_DUE: ask the user what matters most in this chat'; reset_world; pd="$ROOT/projects/app"; n(){ printf '%s\n' "$1" | grep -c "^$2"; }
  export DD_NOW=$t; out="$(c task app start linked-p 600 "a website")"; has "a new task asks for the priorities of the user" "$out" "$DP"; has "the line names the command for the answer" "$out" 'ddctl task app priorities "1 FIRST; 2 SECOND" --holder linked-p'
  refuse "priorities with no text are refused" c task app priorities "  " --holder linked-p; refuse "priorities need the name of the chat" c task app priorities "1 speed"
  c task app priorities "1 speed" --holder linked-q >/dev/null 2>&1; eq "another chat does not set the priorities (exit 4)" "$?" 4
  eq "the priorities are recorded" "$(c task app priorities "1 quality; 2 low usage" --holder linked-p | head -n 1)" "TASK PRIORITIES"; has "task show prints the priorities" "$(c task app show)" "priorities: 1 quality; 2 low usage (2026-"
  has "the log has the priorities" "$(cat "$pd/LOG.md")" "PRIORITIES by linked-p: 1 quality; 2 low usage"
  out="$(c task app take linked-p 600)"; eq "the same chat reads its priorities again, and does not ask again" "$(n "$out" "PRIORITIES: 1 quality; 2 low usage (") $(n "$out" PRIORITIES_DUE)" "1 0"
  c task app priorities "1 done today" --holder linked-p >/dev/null; out="$(c task app take linked-p 600)"; eq "the newest priorities count" "$(n "$out" "PRIORITIES: ") $(n "$out" "PRIORITIES: 1 done today (")" "1 1"
  refuse "a choice with no text is refused" c task app decision "" --holder linked-p; c task app decision "Pages: one file" --holder linked-q >/dev/null 2>&1; eq "another chat records no choice (exit 4)" "$?" 4
  c task app decision "Pages: one file for each page, because it is easy to change" --holder linked-p >/dev/null; c task app decision "Colors: green" --holder linked-p >/dev/null
  out="$(c task app take linked-p 600)"; eq "a take prints each choice of the user" "$(n "$out" "decision: ")" 2; has "task show prints the choices" "$(c task app show)" "decision: Pages: one file for each page, because it is easy to change"
  o="$(DD_NOW=$((t+99999)) c index app)"; eq "the index does not count a choice as a dead end" "$(n "$o" "INTERRUPTED_TASK app: a website") $(printf '%s' "$o" | grep -c 'ruled out')" "1 0"
  has "the log has the choice" "$(cat "$pd/LOG.md")" "DECISION by linked-p: Colors: green"
  out="$(c task app start linked-p 600 "a website" 2>&1)"; eq "a start of the same task reads the priorities and the choices" "$(n "$out" "PRIORITIES: 1 done today") $(n "$out" "decision: ")" "1 2"; c task app start linked-p 600 "the shop" >/dev/null; out="$(c task app show)"; eq "a new task of the same chat keeps the priorities and drops the old choices" "$(n "$out" "priorities: 1 done today") $(n "$out" "decision: ")" "1 0"
  c task app done --holder linked-p >/dev/null; out="$(c task app start linked-r 600 "the shop 2")"; eq "a new task of another chat asks again" "$(n "$out" "PRIORITIES: ") $(n "$out" "$DP")" "0 1"
  c task app priorities "1 looks" --holder linked-r >/dev/null; c task app pause x >/dev/null; out="$(c task app take linked-t 600)"; eq "a chat that continues the task sees the old priorities, and asks" "$(n "$out" "PRIORITIES: 1 looks (") $(n "$out" "$DP")" "1 1"
  c prefs set ask_priorities FALSE >/dev/null; eq "with false, no task asks" "$(c task app take linked-t 600 | grep -c PRIORITIES_DUE) $(c route | sed 's/ help_line=.*//; s/.* //')" "0 ask_priorities=false"
  c prefs set ask_priorities auto >/dev/null; eq "with auto, ddctl leaves the question to Claude" "$(c task app take linked-t 600 | grep -c PRIORITIES_DUE) $(c route | sed 's/ help_line=.*//; s/.* //')" "0 ask_priorities=auto"
  refuse "ask_priorities takes true, false or auto" c prefs set ask_priorities often; sed -i 's/^ask_priorities:.*/ask_priorities: perhaps/' "$ROOT/PREFERENCES.md"; eq "a value that ddctl cannot use counts as true" "$(c task app take linked-t 600 | grep -c PRIORITIES_DUE) $(c route | sed 's/ help_line=.*//; s/.* //')" "1 ask_priorities=true"
  unset DD_NOW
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
  mkdir -p "$ROOT/real-world-results"; echo "- entry" > "$ROOT/real-world-results/chat-old.md"; c prefs set real_world_results off >/dev/null; c prefs set results_reading ask >/dev/null
  has "prefs --check notes results_reading ask with real_world_results off" "$(c prefs --check 2>&1)" "NOTE real_world_results is off"
  # Harm 94: marks that an editor on Windows can put into the settings file
  { printf '\xef\xbb\xbfmode: fast\r\n'; printf 'max_workers:\t2\r\n'; printf 'stale_days: \xe2\x80\x9c9\xe2\x80\x9d\r\n'; } > "$ROOT/PREFERENCES.md"; out="$(c prefs --check 2>&1)"
  has "prefs --check names a first line that starts with a byte order mark" "$out" "UNREAD line 1"
  has "prefs --check names a value in curly quotes" "$out" "BAD line 3: stale_days"
  has "a tab after the colon and a Windows line end do not change the value" "$(c prefs 2>/dev/null)" "max_workers: 2"
  # Harm 109: no settings file
  rm -f "$ROOT/PREFERENCES.md"
  has "prefs --check says that there is no settings file" "$(c prefs --check 2>&1)" "there is no PREFERENCES.md"
  has "with no settings file, route gives the careful defaults" "$(c route 2>/dev/null)" "route=conditions min_tool_calls=10 min_files=5 linked_apply=ask ask_priorities=true"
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
  local pd out d n k tp TT PH J15=20261124-2000-p JS=20261124-2001-s JB=20261124-2002-b JO=20261124-2003-o UDD shim prog F15 v15 k15 x
  # pinned CMD...: the files that file number 7 held open while the ddctl command ran, as seen by the programs that it started
  pinned(){ : > "$SIM/pinlog"; PINLOG="$SIM/pinlog" PATH="$SIM/pinshim:$PATH" c "$@" >/dev/null 2>&1; LC_ALL=C sort -u "$SIM/pinlog" | tr '\n' ' '; }
  make_pinshim(){ mkdir -p "$SIM/pinshim"; for prog in git find du grep sed sort cat awk tr cut date sha256sum cp mv basename wc head tail; do shim="$(command -v "$prog")" || continue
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
  # recover reads the record of the project with no program (ddctl 1.25.0), so it needs a job whose apply stopped: then it reads the files too
  k=20261124-2009-stop; make_new_job "$k" "$DD_NOW"; DD_CRASH_AT=apply:after-backup c apply app "$k" "$PROJ" --holder desktop-a >/dev/null 2>&1
  has "recover holds the pin file open" "$(DD_NOW=$((DD_NOW + 99999)) pinned recover app "$k" "$PROJ" --fix)" "projects/app/jobs/.pin"
  has "archive holds the pin file open" "$(pinned archive app)" "projects/app/jobs/.pin"
  has "purge holds the pin file open" "$(pinned purge app --all)" "projects/app/jobs/.pin"
  has "usage holds the pin file of a project open" "$(pinned usage)" "projects/app/jobs/.pin"
  mkdir -p "$HOMEX/code/lib"; echo l > "$HOMEX/code/lib/l.txt"; c init lib "$HOMEX/code/lib" >/dev/null
  out="$(pinned index)"; n=0; case "$out" in *"projects/app/jobs/.pin"*) n=$((n+1));; esac; case "$out" in *"projects/lib/jobs/.pin"*) n=$((n+1));; esac
  eq "index holds the pin file of each project open in its turn" "$n" 2
  # log and ticket start no program that could show the open file (since 1.25.0). snapshot starts cp and sha256sum
  lacks "a small command (snapshot) opens no pin file: it has no gain from one" "$(pinned snapshot app "$PROJ" README.md)" ".pin"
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
  # a settings file or a record that a person or an editor damaged
  reset_world; export DD_NOW=$((T0+100)); pd="$ROOT/projects/app"; F15="$ROOT/PREFERENCES.md"
  c prefs set linked_apply never >/dev/null; c prefs set mode fast >/dev/null; make_job "$J15"; cp "$F15" "$SIM/good15"
  sed 's/./&@/g' "$SIM/good15" | tr '@' '\000' > "$F15"; PH="$(h "$F15")"
  has "a settings file saved as UTF-16: ddctl still reads the settings of the user" "$(c route 2>&1)" "linked_apply=never"
  has "a settings file saved as UTF-16: prefs --check says it and tells the user to save it as UTF-8" "$(c prefs --check 2>&1)" "UTF16: PREFERENCES.md is not saved as UTF-8"
  has "a settings file saved as UTF-16: init-root says that it left the file as it is" "$(c init-root "$ROOT" 2>&1)" "CHECK UTF16"
  has "a settings file saved as UTF-16: prefs set changes nothing" "$(c prefs set mode eco 2>&1)" "Nothing changed. Save the file as UTF-8"
  eq "a settings file saved as UTF-16 has the bytes that it had" "$(h "$F15")" "$PH"
  head -c 5000 /dev/zero > "$F15"; PH="$(h "$F15")"
  has "a settings file full of NUL bytes: index says that ddctl can read no setting" "$(c index app 2>/dev/null)" "PREFS: PREFERENCES.md has no setting that ddctl can read"
  has "a settings file full of NUL bytes: apply stops, because the limits of the user are not known" "$(c apply app "$J15" "$PROJ" --holder desktop-a 2>&1)" "cannot know the limits that you set for apply"
  has "a settings file full of NUL bytes: init-root says that it left the file as it is" "$(c init-root "$ROOT" 2>&1)" "CHECK NOREAD: PREFERENCES.md has no setting"
  eq "a settings file full of NUL bytes has the bytes that it had" "$(h "$F15")" "$PH"
  { cat "$SIM/good15"; yes "mode: normal" | head -n 30000; } > "$F15"
  has "a settings file of more than 200000 characters: no command hangs, and a note says that the defaults count" "$(DD_ROOT="$ROOT" timeout 10 bash "$DDCTL" route 2>&1)" "has more than 200000 characters, so ddctl uses the default"
  rm -f "$F15"; mkdir "$F15"
  has "a folder with the name of the settings file: prefs --check says it" "$(c prefs --check 2>/dev/null)" "NOREAD: PREFERENCES.md is a folder, not a file"
  has "a folder with the name of the settings file: accept stops" "$(c accept app "$J15" 2>&1)" "cannot know the limits that you set for accept"
  rmdir "$F15"; sed -e 's/^linked_apply: .*/linked_apply: NEVER/' -e 's/^ask_priorities: .*/ask_priorities: False   # my note/' -e 's/^protected: .*/protected: MyKeys*/' -e 's/^size_warn: .*/size_warn: 1.5GB/' "$SIM/good15" > "$F15"
  has "a value in capital letters counts: linked_apply NEVER and ask_priorities False" "$(c route 2>&1)" "linked_apply=never ask_priorities=false"
  out="$(c prefs 2>&1)"; has "names of files keep their letter case: protected" "$out" "protected: MyKeys*"; has "a size keeps its letter case: size_warn" "$out" "size_warn: 1.5GB"
  sed 's/^worker_token_limit: .*/worker_token_limit: NONE/' "$SIM/good15" > "$F15"; has "a value in capital letters counts: worker_token_limit NONE" "$(c workers normal --holder linked-a 2>&1)" "limit=none"
  has "prefs --check takes a value in capital letters" "$(c prefs --check 2>&1)" "OK"
  for v15 in 2147483648 99999999999; do sed "s/^worker_token_limit: .*/worker_token_limit: $v15/" "$SIM/good15" > "$F15"
    has "worker_token_limit $v15 is above the largest value: the default counts" "$(c workers normal --holder linked-a 2>&1)" "limit=500000"; done
  cat "$SIM/good15" > "$F15"
  c task app start linked-a 60 "work with a damaged record" >/dev/null; c task app next "write the second file" --holder linked-a >/dev/null; c task app ruled-out "way one: it fails" --holder linked-a >/dev/null
  sed 's/$/\r/' "$pd/TASK" > "$SIM/x15"; cat "$SIM/x15" > "$pd/TASK"
  has "a task record with the line ends of Windows: index still shows the task" "$(c index app 2>&1)" "TASK app: active, held by linked-a: work with a damaged record"
  out="$(c task app show 2>&1)"; lacks "a task record with the line ends of Windows: no carriage return in the output" "$out" "$(printf '\r')"; has "a task record with the line ends of Windows: the dead ends are there" "$out" "way one: it fails"
  eq "a task record with the line ends of Windows: no empty dead end" "$(printf '%s\n' "$out" | grep -c '^ruled-out: ')" 1
  echo one > "$PROJ/k15.txt"; c keep "$PROJ" k15.txt >/dev/null 2>&1; k15="$(for x in "$pd"/snapshots/*/; do printf '%s\n' "$x"; done | tail -n 1)"; : > "$k15/KIND"; echo two > "$PROJ/k15.txt"
  c prefs set linked_apply auto >/dev/null; c undo "$PROJ" --force --holder linked-a >/dev/null 2>&1; eq "undo still works for a restore point whose KIND file is empty" "$(cat "$PROJ/k15.txt")" one
  printf 'a\0b\n' > "$pd/jobs/$J15/MANIFEST.txt"; out="$(c accept app "$J15" 2>&1)"; has "a seal with NUL bytes is refused" "$out" "REJECT $J15"; lacks "a seal with NUL bytes gives no raw line of the shell" "$out" "null byte"
  # bash 3.2 (macOS) has no mapfile: ddctl then reads the records line by line, with the same result
  printf 'enable -n mapfile\n' > "$SIM/no-mapfile"; nomap(){ BASH_ENV="$SIM/no-mapfile" c "$@"; }; c task app take linked-a 60 >/dev/null 2>&1; c step app "part one is done" "write part two" --holder linked-a >/dev/null
  ! BASH_ENV="$SIM/no-mapfile" bash -c 'type mapfile' >/dev/null 2>&1 || { echo "simulate.sh: the stand-in for bash 3.2 still has mapfile, so its tests prove nothing" >&2; exit 2; }
  c ticket app "$JS" --scope "k15.txt" >/dev/null; c claim app "$JS" linked-a 60 >/dev/null
  for k in "index app" "task app show" "state app" "timer app --holder linked-a" "files app"; do eq "with no mapfile (macOS), ddctl $k prints the same" "$(nomap $k 2>&1)" "$(c $k 2>&1)"; done
  has "with no mapfile (macOS), a step goes on record" "$(nomap step app "part two is done" "write part three" --holder linked-a 2>&1)" "TIMER"; has "with no mapfile (macOS), the next step is there" "$(c task app show)" "next: write part three"
  sed 's/./&@/g' "$SIM/good15" | tr '@' '\000' > "$F15"; has "with no mapfile (macOS), prefs --check knows a UTF-16 file" "$(nomap prefs --check 2>&1)" "UTF16: PREFERENCES.md is not saved as UTF-8"; cat "$SIM/good15" > "$F15"
  has "with no mapfile (macOS), another chat still cannot take the task" "$(nomap task app take linked-b 30 2>&1)" "held by linked-a"
  eq "phase 15, part 2b: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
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
  # the look at the file can stop the start of the program (the file is then open for a write), so start it again when it is gone
  sleep 0.2; n=0; while ( : >> "$PROJ/src/tool" ) 2>/dev/null && [ "$n" -lt 50 ]; do n=$((n+1)); kill -0 "$tp" 2>/dev/null || { "$PROJ/src/tool" 60 & tp=$!; }; sleep 0.2; done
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
  c ticket app "$JB" --goal g --scope own-b.txt --done d --venue desktop --issuer cloud-a >/dev/null
  out="$(c claim app "$JB" desktop-1 30 --boot eeee5555 2>&1)"
  eq "a desktop session has no cloud workspace: its boot value is not kept" "$(printf '%s' "$out" | grep -c '^CLAIMED ') $(grep -c '^desktop-1 ' "$pd/BOOT")" "1 0"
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
  fn_lib "$SIM/ddctl-old-bash" "$SIM/ddlib-old.sh"; a="$(date -u +%s)"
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
  o="$(c task app take linked-w0330 30 --continue-run 2>&1)"; has "take --continue-run takes a run that is on" "$o" "TASK TAKEN"; lacks "a scheduled firing asks for no priorities, because no person is there" "$o" PRIORITIES_DUE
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
  has "monitor names the scheduled task to switch off at the limit" "$out" "WATCHDOG_OFF: the run is over (the limit is reached). Switch off its scheduled task trig_end1"
  has "take --continue-run refuses a run at its limit" "$(c task app take linked-w1000 30 --continue-run 2>&1)" "RUN_LIMIT"
  has "index prints RUN_LIMIT for a run past its limit" "$(c index app)" "RUN_LIMIT app: the continuous run reached its limit of 10 hours"
  has "pause names the scheduled task of the run to switch off" "$(c task app pause "the run limit is reached" 2>&1)" "WATCHDOG_OFF: the run is over (the task is paused). Switch off its scheduled task trig_end1"
  has "take --continue-run refuses a run that ended" "$(c task app take linked-w1100 30 --continue-run 2>&1)" "RUN_ENDED"
  has "monitor says RUN_ENDED for a run that ended" "$(c monitor app 2>&1)" "RUN_ENDED: the run is over"
  echo " the end by done, by a new task and by run end, and the index"
  reset_world; pd="$ROOT/projects/app"; export DD_NOW=$T0
  c task app start cloud-a 30 "task one" >/dev/null 2>&1; c run app start 20 --prompt --holder cloud-a >/dev/null 2>&1; c run app watchdog trig_one --holder cloud-a >/dev/null 2>&1
  has "index prints a RUN line for a continuous run" "$(c index app)" "RUN app: continuous, 20 hours (prompt), until $(ts18 $((T0+20*3600))) (20h00m00s left), scheduled task: trig_one"
  has "task done names the scheduled task of the run to switch off" "$(c task app done --holder cloud-a 2>&1)" "WATCHDOG_OFF: the run is over (the task is done). Switch off its scheduled task trig_one"
  c task app start cloud-a 30 "task two" >/dev/null 2>&1; c run app start 20 --prompt --holder cloud-a >/dev/null 2>&1; c run app watchdog trig_two --holder cloud-a >/dev/null 2>&1
  has "a new task ends the continuous run and names its scheduled task" "$(c task app start cloud-a 30 "task three" 2>&1)" "WATCHDOG_OFF: the run is over (a new task replaced the task). Switch off its scheduled task trig_two"
  c run app start 20 --prompt --holder cloud-a >/dev/null 2>&1; c run app watchdog trig_three --holder cloud-a >/dev/null 2>&1
  has "run end names the scheduled task of the run to switch off" "$(c run app end "the user stopped it" --holder cloud-a 2>&1)" "WATCHDOG_OFF: the run is over (the user stopped it). Switch off its scheduled task trig_three"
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
  names(){ c undo "$PROJ" --list | sed -n 's/^UNDO_POINT \([^ ]*\) .*/\1/p'; }   # the changes, and not the undos (UNDONE_POINT, since 1.26.2)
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
  eq "a change that came back can be undone again" "$(c undo "$PROJ" --list | grep -c '^UNDO_POINT .*strip the input')" 1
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
phase22(){
  echo "PHASE 22: a team of chats with one master, and its kill switch (ddctl 1.23.0)"
  local A=20261124-1000-a B=20261124-1100-b C=20261124-1200-c pd t out M=linked-m X=linked-x Y=linked-y n x k
  # tm ACTION ...: a team command, both outputs. For start, TMJ (29) open jobs of 60 minutes and a need are on record (so 29 chats have work). TML: the minutes of the last job, and the words and the judgement are given
  tm(){ if [ "$1" != start ]; then c team app "$@" 2>&1; return; fi; shift; local z rc; mkdir -p "$ROOT/projects/app/team"; printf '0|none|all is clear|-\n' >> "$ROOT/projects/app/team/NEEDS"
    for z in $(seq 1 "${TMJ:-29}"); do mkdir -p "$ROOT/projects/app/jobs/20260101-0000-z$z"; printf 'Nonce: %032d\nDepends on: none\nSupersedes: none\nScope: z%s.txt\nEstimate: %s minutes\n' 1 "$z" "$([ "$z" = "${TMJ:-29}" ] && echo "${TML:-60}" || echo 60)" > "$ROOT/projects/app/jobs/20260101-0000-z$z/TICKET.md"; done
    c team app start --asked "use a team of chats" --judge go "all is clear" "$@" 2>&1; rc=$?; rm -rf "$ROOT"/projects/app/jobs/20260101-0000-z*; return "$rc"; }
  at(){ export DD_NOW=$((T0 + $1)); }
  team_up(){ reset_world; pd="$ROOT/projects/app"; t="$pd/team"; at 0; c task app start $M 600 "a team task" >/dev/null; tm start --chats 2 --hours 3 --holder $M >/dev/null; }
  tick(){ c ticket app "$1" --goal g --scope "src/$1" --done ok --venue desktop --issuer $M "${@:2}" >/dev/null 2>&1; }
  sealjob(){ mkdir -p "$pd/jobs/$1/files/src"; echo "$3" > "$pd/jobs/$1/files/src/parser.py"; echo "MODIFY $(h "$PROJ/src/parser.py") $(h "$pd/jobs/$1/files/src/parser.py") src/parser.py" > "$pd/jobs/$1/CHANGES.txt"
    echo "# P" > "$pd/jobs/$1/PROPOSAL.md"; echo d > "$pd/jobs/$1/changes.patch"; c seal app "$1" 0 --holder "$2" 2>&1; }
  echo " part 1: start and join, closed by default"
  reset_world; pd="$ROOT/projects/app"; t="$pd/team"; at 0
  eq "with no team, show says so" "$(tm show)" "TEAM none"
  out="$(tm join --holder $X)"; eq "nobody joins with no live team" "$? $(printf '%s' "$out" | grep -c 'no live team')" "2 1"
  out="$(tm start --holder $M)"; eq "a team needs an active task" "$? $(printf '%s' "$out" | grep -c 'not active')" "2 1"
  c task app start $M 30 "a team task" >/dev/null
  tm start --holder $X >/dev/null; eq "only the holder of the task starts a team (exit 4)" "$?" 4
  out="$(tm start)"; eq "team start needs a holder" "$? $(printf '%s' "$out" | grep -c 'needs --holder')" "2 1"
  out="$(tm start --hours 5 --holder $M)"; eq "the hours of a team stay in max_prompt_hours" "$? $(printf '%s' "$out" | grep -c 'above max_prompt_hours (4)')" "2 1"
  tm start --minutes 241 --holder $M >/dev/null; eq "the minutes of a team stay in max_prompt_hours too" "$?" 2
  for x in 2 11; do out="$(tm start --silence $x --holder $M)"; eq "--silence $x is refused" "$? $(printf '%s' "$out" | grep -c '3 to 10 minutes')" "2 1"; done
  out="$(tm start --chats 30 --holder $M)"; eq "30 chats are refused, and no click is offered" "$? $(printf '%s' "$out" | grep -c 'above 29, the fixed limit') $(printf '%s' "$out" | grep -c TEAM_CONFIRM)" "2 1 0"
  for x in 0 x 12345; do out="$(tm start --chats $x --holder $M)"; eq "--chats $x is refused" "$? $(printf '%s' "$out" | grep -c 'whole number from 1 up')" "2 1"; done
  out="$(tm start --wrong --holder $M)"; eq "an unknown option is refused" "$? $(printf '%s' "$out" | grep -c 'unknown option --wrong')" "2 1"
  check "after the refusals there is no team" test ! -e "$t/TEAM"
  out="$(tm start --holder $M)"; has "a team starts with the default limits" "$out" "TEAM STARTED master=$M minutes=240 chats=4 starts=16 silence=10"; has "the plan is calculated for up to 29 chats" "$out" "NOTE: 29 chats would take about"; lacks "a small team hears nothing about the 10 tasks in one minute" "$out" "create 10"
  sed -i 's/^team_default_chats: .*/team_default_chats: 1/' "$ROOT/PREFERENCES.md"; at 1; tm end --holder $M >/dev/null; has "with no number, a team gets the number of team_default_chats" "$(tm start --holder $M)" "chats=1 starts=4"
  sed -i 's/^team_default_chats: .*/team_default_chats: 9/; s/^max_workers: .*/max_workers: 2/' "$ROOT/PREFERENCES.md"; at 2; tm end --holder $M >/dev/null; has "the default number never passes the maximum of the user" "$(tm start --holder $M)" "chats=2 starts=8"
  has "prefs --check names a default above the maximum" "$(c prefs --check 2>&1)" "NOTE team_default_chats (9) is above max_workers (2)"
  out="$(tm start --holder $M)"; eq "a second team at the same time is refused" "$? $(printf '%s' "$out" | grep -c 'live already')" "2 1"
  team_up; has "show names the master and the limits" "$(tm show)" "TEAM live master=$M minutes=180 chats=2 starts=8 silence=10"
  has "the index shows a live team" "$(c index app)" "TEAM app: live, master $M, 2 chats at most"
  has "a chat joins" "$(tm join --holder $X)" "TEAM JOINED $X: chat 1 of 2, start 1 of 8. The master is $M"
  eq "a second join of the same chat changes nothing" "$(tm join --holder $X) $(wc -l < "$t/chats/$X/JOINED" | tr -d ' ')" "TEAM JOINED already: $X 1"
  tm join --holder $M >/dev/null; eq "the master does not join its own team" "$?" 2
  has "the second chat joins" "$(tm join --holder $Y)" "chat 2 of 2, start 2 of 8"
  out="$(tm join --holder linked-z)"; eq "a third chat is refused: the team is full" "$? $(printf '%s' "$out" | grep -c 'team is full')" "2 1"
  eq "show lists the chats" "$(tm show | grep -c "^CHAT linked-[xy]$")" 2
  tm leave --holder $Y >/dev/null; eq "a chat that left is not in the team" "$(tm show | grep -c '^CHAT') $(tm leave --holder $Y >/dev/null; echo $?)" "1 2"
  has "a new chat takes the free place" "$(tm join --holder linked-z)" "chat 2 of 2, start 3 of 8"
  team_up; tm end --holder $M >/dev/null; at 5; tm start --chats 1 --starts 2 --holder $M >/dev/null; tm join --holder $X >/dev/null; tm leave --holder $X >/dev/null; tm join --holder $X >/dev/null; tm leave --holder $X >/dev/null
  out="$(tm join --holder $X)"; eq "the team has a limit for starts of chats" "$? $(printf '%s' "$out" | grep -c 'used its 2 starts')" "2 1"
  echo " part 1b: more chats than the user allows need his click"
  one(){ reset_world; pd="$ROOT/projects/app"; t="$pd/team"; at 0; c task app start $M 600 "a team task" >/dev/null; }
  one; sed -i 's/^max_workers: .*/max_workers: 1/' "$ROOT/PREFERENCES.md"; has "max_workers is the limit for the chats of a team" "$(tm start --chats 2 --holder $M)" "Your maximum is 1 (max_workers)."; one; has "4 chats need no click" "$(tm start --chats 4 --holder $M)" "TEAM STARTED master=$M minutes=240 chats=4 starts=16"
  one; has "the dialog for a large team says that other chats can be refused" "$(tm start --chats 20 --holder $M)" "before its first step. With the main chat, these are 21 chats."
  one; out="$(tm start --chats 5 --holder $M)"; eq "5 chats start nothing before the click" "$? $(printf '%s' "$out" | grep -c '^QUESTION 1: "You asked for 5 worker chats. Your maximum is 4 (max_workers). Start 5 chats?') $(ls "$t/TEAM" 2>/dev/null | wc -l | tr -d ' ')" "2 1 0"
  has "the answer gives the question for the dialog" "$out" 'Options: "Start 5 chats", "Start 4 chats", "Start no team"'; has "the answer says that only the click counts" "$out" 'Only a click on the first option of each question counts as yes'
  k="$(printf '%s' "$out" | sed -n 's/.*--confirmed \([0-9a-f]*\)\..*/\1/p')"
  tm start --chats 5 --confirmed "$k" --holder $M >/dev/null; eq "a yes in the same moment is no click" "$? $(ls "$t/TEAM" 2>/dev/null | wc -l | tr -d ' ')" "2 0"; at 10
  tm start --chats 6 --confirmed "$k" --holder $M >/dev/null; eq "a click for 5 chats does not start 6" "$?" 2
  tm start --chats 5 --confirmed 0badc0de --holder $M >/dev/null; eq "a code that ddctl did not give is refused" "$?" 2
  out="$(tm start --chats 5 --confirmed "yes!" --holder $M)"; eq "a word is no code" "$? $(printf '%s' "$out" | grep -c 'takes the code')" "2 1"
  has "after the click, the team starts with 5 chats" "$(tm start --chats 5 --confirmed "$k" --holder $M)" "chats=5 starts=20"; has "the click is in the log" "$(cat "$pd/LOG.md")" "TEAM_CONFIRMED chats=5, on a click of the user, by $M"
  eq "the setting of the user stays as it was" "$(c prefs | grep '^max_workers')" "max_workers: 4"; tm end --holder $M >/dev/null; at 20
  tm start --chats 5 --confirmed "$k" --holder $M >/dev/null; eq "a click counts one time" "$?" 2
  k="$(tm start --chats 5 --holder $M | sed -n 's/.*--confirmed \([0-9a-f]*\)\..*/\1/p')"; at 1821; tm start --chats 5 --confirmed "$k" --holder $M >/dev/null; eq "after 30 minutes, the user is asked again" "$?" 2
  echo " part 1b2: soft limit max_workers, medium limit 27, fixed limit 29"
  mw(){ sed -i "s/^max_workers: .*/max_workers: $1/" "$ROOT/PREFERENCES.md"; }; codeof(){ printf '%s' "$1" | sed -n 's/.*--confirmed \([0-9a-f]*\)\..*/\1/p'; }
  one; out="$(tm start --chats 29 --holder $M)"; has "above 27 chats, the dialog offers 27" "$out" 'Options: "Start 29 chats", "Start 27 chats (recommended)", "Start 4 chats", "Start no team"'; has "above 27 chats, the dialog says why" "$out" "The advised maximum is 27 worker chats (team_advised_chats): then 2 more chats stay free for your other work."; k="$(codeof "$out")"; at 10
  tm start --chats 28 --confirmed "$k" --holder $M >/dev/null; eq "the click for 29 chats does not start 28" "$?" 2; has "the click on the advised number starts 27 chats" "$(tm start --chats 27 --confirmed "$k" --holder $M)" "chats=27 starts=108"
  one; k="$(codeof "$(tm start --chats 29 --holder $M)")"; at 10; has "after the click of the user, 29 chats start" "$(tm start --chats 29 --confirmed "$k" --holder $M)" "chats=29 starts=116"
  one; k="$(codeof "$(tm start --chats 20 --holder $M)")"; at 10; tm start --chats 27 --confirmed "$k" --holder $M >/dev/null; eq "a click for 20 chats does not start 27" "$?" 2
  one; mw 64; out="$(tm start --chats 28 --holder $M)"; eq "28 chats need a click, also with max_workers 64" "$? $(ls "$t/TEAM" 2>/dev/null | wc -l | tr -d ' ')" "2 0"; has "with max_workers 64, the dialog names 27 one time" "$out" '"You asked for 28 worker chats. Start 28 chats?'; has "with max_workers 64, the dialog has no option for 64" "$out" 'Options: "Start 28 chats", "Start 27 chats (recommended)", "Start no team"'
  out="$(tm start --chats 27 --holder $M)"; has "with max_workers 64, 27 chats need no click" "$out" "chats=27 starts=108"; has "the main chat of a large team hears that the app takes 10 new tasks in one minute" "$out" "create 10, wait one minute, then create the next 10"; has "above 16 chats, the user hears that other chats can be refused" "$out" "NOTE: With the main chat, these are 28 chats."; lacks "27 chats get no such advice" "$out" "The advised maximum"
  tick 20261124-0900-s --est 30; at 310; lacks "a large team gets more time for its start" "$(tm wait --seconds 1 --holder $M)" "TEAM_SHORT"; at 590; tm wait --seconds 1 --holder $M >/dev/null; at 610; has "after 10 minutes, the main chat of a large team hears how many chats started" "$(tm wait --seconds 1 --holder $M)" "TEAM_SHORT: 0 of 27 worker chats started in 10 minutes."
  one; mw 64; at 20; lacks "with 16 chats, there is no such note" "$(tm start --chats 16 --holder $M)" "With the main chat, these are"; tm end --holder $M >/dev/null; at 30
  has "with no number, no chat starts that saves less than 10%" "$(tm start --holder $M)" "chats=15 starts=60"; tm end --holder $M >/dev/null; at 40
  out="$(TMJ=28 TML=30 tm start --holder $M)"; has "with no number, a team stays at 27 chats" "$out" "chats=27 starts=108"; has "the note says why it stays at 27" "$out" "With no number from you, the plugin stays at 27"
  one; mw 0; out="$(tm start --holder $M)"; eq "with max_workers 0, each team needs a click" "$? $(printf '%s' "$out" | grep -c 'You asked for a team of chats. Your max_workers is 0. Start 4 chats?')" "2 1"; has "no option starts 0 chats" "$out" 'Options: "Start 4 chats", "Start no team"'
  c prefs set team_default_chats 29 >/dev/null 2>&1; eq "team_default_chats takes 29" "$?" 0; c prefs set team_default_chats 30 >/dev/null 2>&1; eq "team_default_chats takes at most 29" "$?" 2
  echo " part 1b2a: the medium limit is a setting, and the fixed limit is none"
  one; mw 64; c prefs set team_advised_chats 30 >/dev/null 2>&1; eq "team_advised_chats takes at most 29" "$?" 2; c prefs set team_advised_chats 29 >/dev/null 2>&1; eq "team_advised_chats takes 29" "$?" 0; has "with an advised maximum of 29, 29 chats need no click" "$(tm start --chats 29 --holder $M)" "chats=29 starts=116"; tm end --holder $M >/dev/null; at 20
  out="$(tm start --chats 30 --holder $M)"; eq "no setting opens the fixed limit" "$? $(printf '%s' "$out" | grep -c 'above 29, the fixed limit')" "2 1"
  c prefs set team_advised_chats 10 >/dev/null; out="$(tm start --chats 12 --holder $M)"; has "the dialog recommends the number of your setting" "$out" 'Options: "Start 12 chats", "Start 10 chats (recommended)", "Start no team"'; has "it says how many chats stay free with it" "$out" "The advised maximum is 10 worker chats (team_advised_chats): then 19 more chats stay free"; mw 4; k="$(codeof "$(tm start --chats 12 --holder $M)")"; at 30
  has "the click on that number counts too" "$(tm start --chats 10 --confirmed "$k" --holder $M)" "chats=10 starts=40"; tm end --holder $M >/dev/null; mw 64; at 40; has "with no number, a team stays at the number of your setting" "$(tm start --holder $M)" "chats=10 starts=40"; tm end --holder $M >/dev/null; at 50
  c prefs set team_advised_chats 28 >/dev/null; has "with 28, one more chat stays free" "$(tm start --chats 29 --holder $M)" "then 1 more chat stays free"; c prefs set team_default_chats 29 >/dev/null; has "prefs --check names a default above the advised maximum" "$(c prefs --check 2>&1)" "NOTE team_default_chats (29) is above team_advised_chats (28)"
  echo " part 1b3: some chats do not start"
  short(){ one; tick 20261124-0900-s --est 30; tick 20261124-0901-s --est 30; c team app need none "all is clear" --holder $M >/dev/null; c prefs set max_workers 8 >/dev/null; c team app start --asked "3 chats" --judge go "clear" --chats 3 --verify auto --holder $M >/dev/null 2>&1; }
  short; if [ ! -f "$t/TEAM" ]; then k="$(codeof "$(c team app start --asked "3 chats" --judge go "clear" --chats 3 --holder $M 2>&1)")"; at 5; c team app start --asked "3 chats" --judge go "clear" --chats 3 --confirmed "$k" --holder $M >/dev/null 2>&1; fi
  tm join --holder $X >/dev/null; at 290; lacks "in the first 5 minutes, the main chat hears nothing about missing chats" "$(tm wait --seconds 1 --holder $M)" "TEAM_SHORT"
  at 310; out="$(tm wait --seconds 1 --holder $M)"; has "after 5 minutes, the main chat hears how many chats started" "$out" "TEAM_SHORT: 1 of 3 worker chats started in 5 minutes."; has "it hears what to do with the work of the missing chats" "$out" "give the work that you planned for a missing chat to the chats that are there"; has "it hears how long the open jobs need with the chats that are there" "$out" "With the 1 that are in the team now, the open jobs need about 64 min"
  at 320; lacks "the same number of missing chats comes one time" "$(tm wait --seconds 1 --holder $M)" "TEAM_SHORT"; lacks "a worker chat does not get that line" "$(tm wait --seconds 1 --holder $X)" "TEAM_SHORT"
  tm join --holder $Y >/dev/null; at 330; has "a chat that starts late changes the number" "$(tm wait --seconds 1 --holder $M)" "TEAM_SHORT: 2 of 3"; tm join --holder linked-w >/dev/null; tm leave --holder linked-w >/dev/null; tm leave --holder $Y >/dev/null; at 340; lacks "a chat that started and left is not a missing chat" "$(tm wait --seconds 1 --holder $M)" "TEAM_SHORT"
  one; tm start --chats 2 --holder $M >/dev/null; sed -i 's/ chats=2 / chats=30 /' "$t/TEAM"; has "a TEAM file with 30 chats is damaged" "$(tm show)" "TEAM stopped"
  echo " part 1c: only the user starts a team, and the map comes first"
  st(){ c team app start --holder $M "$@" 2>&1; }; nd(){ c team app need "$@" --holder $M 2>&1; }
  one; out="$(st --judge go x)"; eq "a team without the words of the user is refused" "$? $(printf '%s' "$out" | grep -c 'only the user starts a team')" "2 1"
  out="$(st --asked "  " --judge go x)"; eq "empty words of the user are refused" "$? $(printf '%s' "$out" | grep -c 'only the user starts a team')" "2 1"
  out="$(st --asked "use a team" --judge go x)"; eq "a team with no open job is refused" "$? $(printf '%s' "$out" | grep -c 'there is no open job')" "2 1"
  has "the map of a project with no job says what to do" "$(c team app map)" "MAP: no open job"
  tk(){ c ticket app "20261124-$1" --issuer $M --goal g --scope "$2" ${3:+--depends "20261124-$3"} >/dev/null 2>&1; }
  tk 1000-style site/style.css; tk 1001-home "site/home.html" 1000-style; tk 1002-food "site/food.html" 1000-style; c ticket app 20261124-1003-check --issuer $M --scope site/check.py --depends "20261124-1001-home 20261124-1002-food" >/dev/null 2>&1
  out="$(c team app map)"; has "the map counts the jobs, the steps and what runs at the same time" "$out" "MAP: 4 jobs to do, up to 2 at the same time, 3 steps after each other"
  has "the map shows which jobs can run at the same time" "$out" "STEP 2 (2 at the same time): 20261124-1001-home 20261124-1002-food"; has "the map shows the job that waits for all" "$out" "STEP 3 (1 at the same time): 20261124-1003-check"
  lacks "jobs with their own files share nothing" "$out" SHARED
  out="$(st --asked "use a team" --judge go x)"; eq "a team with no look at the needs is refused" "$? $(printf '%s' "$out" | grep -c 'nobody looked at what the parts need')" "2 1"
  nd "the dates" >/dev/null; eq "a need says where its answer is" "$?" 2; nd "the dates" --known chat --ask >/dev/null; eq "a need has one answer" "$?" 2; nd "the dates" --job 20261124-9999-no >/dev/null; eq "a need names a job that exists" "$?" 2
  nd "the dates" --known "file docs/plan.md, line 3" >/dev/null; nd "the colors" --job 20261124-1000-style >/dev/null; nd "the prices" --ask >/dev/null
  out="$(c team app map)"; has "the map names the source of an answer" "$out" "NEED 1 the dates: known, file docs/plan.md, line 3"; has "the map names the job that finds an answer" "$out" "NEED 2 the colors: the job 20261124-1000-style finds it out"
  out="$(st --asked "use a team" --judge go x)"; eq "an open question to the user stops the start" "$? $(printf '%s' "$out" | grep -c 'Ask first, then record')" "2 1"
  nd 3 --known "the user said: free" >/dev/null; has "an answer closes the question" "$(c team app map)" "NEED 3 the prices: known, the user said: free"; nd 9 --known x >/dev/null; eq "an answer to a need that does not exist is refused" "$?" 2
  out="$(st --asked "use a team")"; eq "with auto, a start with no judgement is refused" "$? $(printf '%s' "$out" | grep -c 'team_verify_plan is auto: judge')" "2 1"
  has "with auto and a clear plan, the team starts, with no more chats than can work" "$(st --asked "use a team, please" --judge go "each part has its own file")" "TEAM STARTED master=$M minutes=240 chats=2"
  has "the words of the user are in the log" "$(cat "$pd/LOG.md")" "The user asked: use a team, please"; has "the judgement is in the log" "$(cat "$pd/LOG.md")" "TEAM_JUDGED go: each part has its own file"
  c team app end --holder $M >/dev/null; out="$(st --asked "use a team" --judge go x)"; eq "the next team needs a new look at the needs" "$? $(printf '%s' "$out" | grep -c 'nobody looked')" "2 1"
  nd none "all is in the tickets" >/dev/null; out="$(st --asked "use a team" --judge ask "the food page is a guess")"; eq "with auto, the judgement ask gives a dialog with its reason" "$? $(printf '%s' "$out" | grep -c 'QUESTION 1: "Start this plan? 4 jobs, 2 worker chats, 240 minutes.*Please check: the food page is a guess')" "2 1"
  k="$(printf '%s' "$out" | sed -n 's/.*--confirmed \([0-9a-f]*\)\..*/\1/p')"; at 10; tk 1004-more site/more.html; st --asked "use a team" --judge ask "the food page is a guess" --confirmed "$k" >/dev/null; eq "a click counts only for the plan that the user saw" "$?" 2
  out="$(st --asked "use a team" --judge ask "a guess" --chats 6)"; eq "two questions come in one dialog" "$? $(printf '%s' "$out" | grep -c '^QUESTION') $(printf '%s' "$out" | grep -c 'Start 6 chats? 2 chats are enough: about .* min. Each new chat')" "2 2 1"
  out="$(st --asked "use a team of 4" --judge go clear --chats 4)"; eq "with auto, more chats than can work give a dialog" "$? $(printf '%s' "$out" | grep -c 'Please check: 2 chats are enough: about .* min, and 4 chats about .* min')" "2 1"
  nd "the look" --assumed "plain" >/dev/null; out="$(st --asked "use a team" --judge go clear)"; eq "with auto, an assumption gives a dialog" "$? $(printf '%s' "$out" | grep -c 'only assumed (1)')" "2 1"; nd 1 --known "file style.md" >/dev/null
  tk 1005-again site/home.html 1000-style; has "the map shows jobs that name the same file" "$(c team app map)" "SHARED 20261124-1001-home and 20261124-1005-again can run at the same time, and both name site/home.html"
  out="$(st --asked "use a team" --judge go clear)"; eq "with auto, a shared file gives a dialog" "$? $(printf '%s' "$out" | grep -c 'name the same file (1 pairs)')" "2 1"
  tk 1006-all site/ 1005-again; has "a folder and a file in it are the same place" "$(c team app map)" "20261124-1006-all can run at the same time, and both name site/food.html"
  c pause app 20261124-1006-all x >/dev/null 2>&1; out="$(c team app map)"; eq "a paused job is not in the map, and the map says so" "$(printf '%s' "$out" | grep -c '1006-all') $(printf '%s' "$out" | grep -c '^NOT IN THE MAP: 1 jobs')" "0 1"
  k="$pd/jobs/20261124-1000-style"; echo "# P" > "$k/PROPOSAL.md"; c seal app 20261124-1000-style 1 --reason "x" --holder $M >/dev/null 2>&1; has "a sealed job is not in the map: no chat can take it" "$(c team app map)" "NOT IN THE MAP: 2 jobs"
  out="$(st --asked "use a team, do not ask me" --verify false)"; eq "another way than the setting gives a dialog" "$? $(printf '%s' "$out" | grep -c 'Your setting team_verify_plan is auto. You asked for another way this time: start with no look at the plan')" "2 1"
  k="$(printf '%s' "$out" | sed -n 's/.*--confirmed \([0-9a-f]*\)\..*/\1/p')"; at 20; out="$(st --asked "use a team, do not ask me" --verify false --confirmed "$k")"; has "after the click, the other way counts for this team" "$out" "TEAM STARTED"; eq "the setting stays auto" "$(c prefs | grep '^team_verify_plan')" "team_verify_plan: auto"
  c team app end --holder $M >/dev/null; nd none x >/dev/null; c prefs set team_verify_plan false >/dev/null; out="$(st --asked "use a team")"; eq "with false, a doubtful plan starts with a note and no dialog" "$? $(printf '%s' "$out" | grep -c '^NOTE: Jobs that can run') $(printf '%s' "$out" | grep -c 'TEAM STARTED')" "0 1 1"
  c team app end --holder $M >/dev/null; nd none x >/dev/null; out="$(st --asked "show me the plan first" --verify true)"; eq "with false, a user who wants to see the plan gets both questions" "$? $(printf '%s' "$out" | grep -c '^QUESTION')" "2 2"
  c prefs set team_verify_plan TRUE >/dev/null; out="$(st --asked "use a team")"; eq "with true, each plan needs a click" "$? $(printf '%s' "$out" | grep -c '^QUESTION 1: "Start this plan')" "2 1"
  k="$(printf '%s' "$out" | sed -n 's/.*--confirmed \([0-9a-f]*\)\..*/\1/p')"; at 30; has "with true, the team starts after the click" "$(st --asked "use a team" --confirmed "$k")" "TEAM STARTED"
  c prefs set team_verify_plan maybe >/dev/null 2>&1; eq "team_verify_plan takes true, false or auto" "$?" 2; out="$(st --asked x --verify maybe)"; eq "--verify takes true, false or auto" "$? $(printf '%s' "$out" | grep -c 'verify is true, false or auto')" "2 1"; out="$(st --asked x --judge maybe y)"; eq "--judge is go or ask, with a reason" "$? $(printf '%s' "$out" | grep -c 'judge go "WHY" or')" "2 1"
  echo " part 1d: how many chats make the work faster"
  te(){ c ticket app "20261125-$1" --issuer $M --scope "$2" --est "$3" ${4:+--depends "$4"} >/dev/null 2>&1; }; one; nd none x >/dev/null
  te 1000-base css 10; for x in 1 2 3 4 5 6; do te "100$x-page" "p$x.html" $((x * 5 + 10)) 20261125-1000-base; done; c ticket app 20261125-1010-check --issuer $M --scope check.py --depends "20261125-1001-page 20261125-1006-page" >/dev/null 2>&1
  has "a ticket holds the estimate" "$(cat "$pd/jobs/20261125-1003-page/TICKET.md")" "Estimate: 25 minutes"; for x in 0 601 x; do te 1099-bad a "$x"; eq "an estimate of $x minutes is refused" "$? $(ls "$pd/jobs/20261125-1099-bad" 2>/dev/null | wc -l | tr -d ' ')" "2 0"; done
  out="$(c team app map)"; has "the map gives the time for one chat alone" "$out" "TIME (estimates): one chat alone about 189 min."
  has "the map gives the time for each number of chats" "$out" "1 chat 189 min, 2 chats 104 min, 3 chats 75 min, 4 chats 65 min, 5 chats 65 min, 6 chats 65 min"
  has "the map names the best number of chats" "$out" "BEST: 4 worker chats, about 65 min"; has "the map says which jobs have no estimate" "$out" "NO ESTIMATE: 1 of the jobs"
  out="$(st --asked "a team" --judge go x --minutes 90)"; eq "with no number, the team gets the best number" "$(printf '%s' "$out" | grep -c 'chats=4 ') $(printf '%s' "$out" | grep -c '^NOTE')" "1 0"; c team app end --holder $M >/dev/null; nd none x >/dev/null
  c prefs set max_workers 9 >/dev/null; at 1; out="$(st --asked "a team" --judge go x)"; eq "a higher maximum adds no chat that does not help" "$(printf '%s' "$out" | grep -c 'chats=4 ')" 1; c team app end --holder $M >/dev/null; nd none x >/dev/null
  c prefs set team_default_chats 8 >/dev/null; at 2; out="$(st --asked "a team" --judge go x)"; eq "a default number adds no chat that does not help" "$(printf '%s' "$out" | grep -c 'chats=4 ')" 1; c team app end --holder $M >/dev/null; nd none x >/dev/null
  c prefs set team_default_chats 2 >/dev/null; at 3; out="$(st --asked "a team" --judge go x)"; eq "when more chats would help, the start says how much" "$(printf '%s' "$out" | grep -c 'chats=2 ') $(printf '%s' "$out" | grep -c '^NOTE: 4 chats would take about 65 min, and 2 chats about 104 min')" "1 1"; c team app end --holder $M >/dev/null; nd none x >/dev/null
  c prefs set team_default_chats auto >/dev/null; eq "team_default_chats takes auto" "$(c prefs | grep '^team_default_chats')" "team_default_chats: auto"; c prefs set team_default_chats none >/dev/null 2>&1; eq "team_default_chats takes auto or 1 to 29" "$?" 2
  at 4; out="$(st --asked "a team of 6" --judge go x --chats 6)"; eq "more chats than help give a dialog with both times" "$? $(printf '%s' "$out" | grep -c 'Please check: 4 chats are enough: about 65 min, and 6 chats about 65 min')" "2 1"
  has "the question about the plan has the estimate" "$out" "Estimate: about 65 min, and one chat alone about 189 min."; at 5; out="$(st --asked "a team of 3" --judge go x --chats 3)"; has "fewer chats than the best number need no click" "$out" "chats=3 "
  one; nd none x >/dev/null; te 1000-a a 10; te 1001-b b 10 20261125-1000-a; te 1002-c c 10 20261125-1001-b; out="$(c team app map)"; has "for work that goes one after the other, the map says no team" "$out" "BEST: no team. One chat alone is about as fast"
  out="$(st --asked "a team" --judge go x)"; eq "when a team is not faster, a dialog asks" "$? $(printf '%s' "$out" | grep -c 'A team is not faster here: one chat alone needs about 32 min, and the team about 35 min')" "2 1"
  one; nd none x >/dev/null; for x in 1 2 3 4; do te "100$x-same" "shop/index.html" 60; done; out="$(c team app map)"; has "jobs with the same file count as one after the other" "$out" "MAP: 4 jobs to do, up to 1 at the same time"; has "for four jobs with one file, the map says no team" "$out" "BEST: no team"
  one; nd none x >/dev/null; for x in $(seq 1 12); do te "$((1000 + x))-short" "s$x" 1; done; has "the main chat checks one job after the other, so many short jobs need few chats" "$(c team app map)" "BEST: 2 worker chats, about 10 min"
  echo " part 2: the work of a live team"
  team_up; tm join --holder $X >/dev/null; tick $A; check "the master issues a ticket" test -f "$pd/jobs/$A/TICKET.md"
  out="$(c ticket app $B --issuer $X 2>&1)"; eq "a chat of the team issues no ticket (exit 4)" "$? $(printf '%s' "$out" | grep -c "for its master only (--holder $M)")" "4 1"
  c ticket app $C --issuer $M.w1 >/dev/null 2>&1; check "a worker of the master issues a ticket" test -f "$pd/jobs/$C/TICKET.md"
  out="$(c claim app $A linked-z 30 2>&1)"; eq "a chat that is not in the team cannot claim (exit 4)" "$? $(printf '%s' "$out" | grep -c 'not in the team')" "4 1"
  check "a worker of a chat in the team can claim" c claim app $A $X.w1 30; c release app $A --holder $X.w1 >/dev/null 2>&1
  check "a chat of the team can claim" c claim app $A $X 30; sealjob $A $X "from x" >/dev/null
  eq "a chat of the team seals its job" "$(c state app $A)" SUBMITTED
  out="$(c apply app $A "$PROJ" --holder $X 2>&1)"; eq "a chat of the team does not apply (exit 4), and nothing changed" "$? $(printf '%s' "$out" | grep -c "for its master only (--holder $M)") $(tree_hash)" "4 1 $PRE"
  c apply app $A "$PROJ" --holder $M >/dev/null 2>&1; eq "the master applies the job" "$? $(cat "$PROJ/src/parser.py")" "0 from x"
  has "show says who works on which job" "$(tm show)" "WORK $M $A"; n="$(tree_hash)"
  out="$(c finish app $A 0 APPLIED ok --holder $X 2>&1)"; eq "a chat of the team does not finish a job (exit 4)" "$? $(printf '%s' "$out" | grep -c 'finish is for its master only')" "4 1"
  out="$(c rollback app $A "$PROJ" --holder $X 2>&1)"; eq "a chat of the team rolls nothing back (exit 4)" "$? $(printf '%s' "$out" | grep -c 'rollback is for its master only') $(tree_hash)" "4 1 $n"
  c finish app $A 0 APPLIED ok --holder $M >/dev/null
  out="$(c undo "$PROJ" --holder $X 2>&1)"; eq "a chat of the team undoes nothing (exit 4)" "$? $(printf '%s' "$out" | grep -c 'undo is for its master only') $(tree_hash)" "4 1 $n"
  x="$(c snapshot app "$PROJ" README.md | sed -n 's/^SNAPSHOT \([0-9-]*\).*/\1/p')"; out="$(c restore app "$x" "$PROJ" 2>&1)"; eq "nobody restores a snapshot into the project of a live team (exit 4)" "$? $(printf '%s' "$out" | grep -c 'first end the team')" "4 1"
  tick $B; c claim app $B $X 30 >/dev/null; sealjob $B $X v3 >/dev/null; c apply app $B "$PROJ" --holder $M >/dev/null 2>&1; tm stop --holder $M >/dev/null
  c rollback app $B "$PROJ" "stopped" --holder $M >/dev/null 2>&1; eq "after a stop, the master can still roll back" "$? $(tree_hash)" "0 $n"
  c finish app $B 1 NEEDS_REVISION "stopped" --holder $M >/dev/null 2>&1; eq "after a stop, the master can still finish a job" "$(c state app $B)" NEEDS_REVISION
  team_up; tm join --holder $X >/dev/null
  c task app yield "go on" --holder $M >/dev/null; out="$(c task app take $X 30 2>&1)"; eq "a chat of the team does not take the task of the master (exit 4)" "$? $(printf '%s' "$out" | grep -c "by the master $M only")" "4 1"
  out="$(c task app start linked-z 30 "other work" 2>&1)"; eq "another chat does not start a task on the project of a live team" "$?" 4
  check "the master takes its own task again" c task app take $M 30
  echo " part 3: messages"
  team_up; tm join --holder $X >/dev/null; tm join --holder $Y >/dev/null; at 30
  eq "with no message, the inbox is empty" "$(tm inbox --holder $M)" "NO_MESSAGES"
  eq "a chat asks the master" "$(tm say master "which file first?" --kind question --holder $X)" "SAID 1 to $M"
  has "the master reads the question" "$(tm inbox --holder $M)" "MSG 1 from $X (question, $(date -u -d "@$((T0+30))" +%Y-%m-%dT%H:%MZ)): which file first?"
  has "the inbox says how to confirm it" "$(tm inbox --holder $M)" "team app ack $X 1 --holder $M"
  eq "another chat does not see it" "$(tm inbox --holder $Y)" "NO_MESSAGES"
  tm ack $X 1 --holder $M >/dev/null; eq "after ack, the message is gone from the inbox" "$(tm inbox --holder $M)" "NO_MESSAGES"
  tm say $X "parser first" --kind answer --holder $M >/dev/null; tm say all "tests are in test/" --holder $M >/dev/null
  eq "a message for all reaches each chat, one for one chat only that chat" "$(tm inbox --holder $X | grep -c '^MSG') $(tm inbox --holder $Y | grep -c '^MSG')" "2 1"
  has "the ack line names the last message" "$(tm inbox --holder $X)" "ack $M 2 --holder $X"
  tm ack $M 1 --holder $X >/dev/null; eq "an ack confirms up to its number, not more" "$(tm inbox --holder $X | grep '^MSG' | cut -d' ' -f1-4)" "MSG 2 from $M"
  eq "the messages of a chat are in its own file" "$(wc -l < "$t/chats/$X/speak.md" | tr -d ' ') $(wc -l < "$t/chats/$M/speak.md" | tr -d ' ')" "1 2"
  out="$(tm ack $M 3 --holder $X)"; eq "an ack above the last message is refused" "$? $(printf '%s' "$out" | grep -c 'has no message 3')" "2 1"
  out="$(tm ack $Y 1 --holder $X)"; eq "an ack for a chat that said nothing is refused" "$? $(printf '%s' "$out" | grep -c 'said nothing')" "2 1"
  out="$(tm ack $M x --holder $X)"; eq "an ack needs a number" "$?" 2
  out="$(tm say linked-z hi --holder $M)"; eq "a message to a chat that is not in the team is refused" "$? $(printf '%s' "$out" | grep -c 'linked-z is not in the team')" "2 1"
  for x in say inbox wait stop leave; do case $x in say) out="$(tm say master hi --holder linked-z)";; *) out="$(tm $x --holder linked-z)";; esac; eq "$x is refused for a chat that is not in the team" "$? $(printf '%s' "$out" | grep -c 'linked-z is not in the team')" "2 1"; done
  out="$(tm say master "   " --holder $X)"; eq "an empty message is refused" "$? $(printf '%s' "$out" | grep -c empty)" "2 1"
  out="$(tm say master "$(printf 'x%.0s' $(seq 501))" --holder $X)"; eq "a message above 500 characters is refused" "$? $(printf '%s' "$out" | grep -c 'at most 500')" "2 1"
  check "a message of 500 characters goes" c team app say master "$(printf 'x%.0s' $(seq 500))" --holder $X
  n="$(wc -l < "$t/chats/$X/speak.md")"
  for x in "gh""p_aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" "the pass""word: aaaaaaaaaaaaaaaa1" "AK""IAABCDEFGHIJKLMNOP" "sk""-aaaaaaaaaaaaaaaaaaaaaaaa" "xo""xb-aaaaaaaaaaaa" "AI""zaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" "key -----BEGIN RSA PRI""VATE KEY-----" "github_""pat_aaaaaaaaaaaaaaaaaaaaaaaa"; do
    out="$(tm say master "$x" --holder $X)"; eq "a message with a secret is refused (${x:0:4})" "$? $(printf '%s' "$out" | grep -c 'key, token or password')" "2 1"; done
  eq "no refused message was written" "$(wc -l < "$t/chats/$X/speak.md")" "$n"
  tm say master "$(printf 'two\nlines')" --kind info --holder $X >/dev/null; has "a message stays on one line" "$(tm inbox --holder $M)" "two lines"
  out="$(tm say master hi --kind order --holder $X)"; eq "an unknown kind is refused" "$? $(printf '%s' "$out" | grep -c 'question, answer or info')" "2 1"
  out="$(tm say master --holder $X)"; eq "say needs a text" "$? $(printf '%s' "$out" | grep -c 'usage: ddctl team PID say')" "2 1"
  tm end --holder $M >/dev/null; at 40; tm start --chats 2 --holder $M >/dev/null; tm join --holder $X >/dev/null; eq "a new team starts with no old messages" "$(tm inbox --holder $M)" "NO_MESSAGES"
  echo " part 4: wait"
  team_up; tm join --holder $X >/dev/null
  eq "wait ends with NOTHING_NEW" "$(tm wait --seconds 1 --holder $X)" "NOTHING_NEW"
  out="$(tm wait --seconds 171 --holder $X)"; eq "wait takes at most 170 seconds" "$? $(printf '%s' "$out" | grep -c 'at most 170')" "2 1"
  tm wait word --holder $X >/dev/null; eq "wait takes no other word" "$?" 2
  tick $A; tick $B --depends $A; has "wait gives a chat the job that it can claim" "$(tm wait --seconds 1 --holder $X)" "JOB_READY $A OPEN"
  lacks "a job that depends on an open job is not ready" "$(tm wait --seconds 1 --holder $X)" "$B"
  eq "the master gets no line for an open job, only the word to stay awake" "$(tm wait --seconds 1 --holder $M | head -n 1)" "NOTHING_NEW. Run wait again now: the master does not end its turn while the team is live"
  tm join --holder $Y >/dev/null; tick $C; eq "two chats that wake up together get different first jobs" "$(tm wait --seconds 1 --holder $X | head -n 1) $(tm wait --seconds 1 --holder $Y | head -n 1)" "JOB_READY $A OPEN JOB_READY $C OPEN"
  eq "each chat still gets each ready job" "$(tm wait --seconds 1 --holder $Y | grep -c '^JOB_READY')" 2; c claim app $C $Y 60 >/dev/null
  c claim app $A $X 30 >/dev/null; sealjob $A $X v2 >/dev/null
  has "wait tells the master that a job is sealed" "$(tm wait --seconds 1 --holder $M)" "JOB $A SUBMITTED"
  eq "the same job is not a new event the second time, but it is not forgotten" "$(tm wait --seconds 1 --holder $M)" "NOTHING_NEW. Sealed jobs wait for you: $A. Run wait again now: the master does not end its turn while the team is live"
  eq "a job is not ready while the job before it is only sealed" "$(tm wait --seconds 1 --holder $X)" "NOTHING_NEW"
  c apply app $A "$PROJ" --holder $M >/dev/null; c finish app $A 0 APPLIED ok --holder $M >/dev/null; has "an applied job makes the next one ready" "$(tm wait --seconds 1 --holder $X)" "JOB_READY $B OPEN"
  c claim app $B $X 30 >/dev/null; c yield app $B "go on with part 2" --holder $X >/dev/null; has "wait tells the master that a job was yielded" "$(tm wait --seconds 1 --holder $M)" "JOB $B YIELDED"
  has "a yielded job is ready for a chat" "$(tm wait --seconds 1 --holder $X)" "JOB_READY $B YIELDED"
  at 60; c claim app $B $X 30 >/dev/null; c yield app $B "part 3" --holder $X >/dev/null; has "a job that is yielded again is a new event" "$(tm wait --seconds 1 --holder $M)" "JOB $B YIELDED"
  at 61; c claim app $B $X 1 >/dev/null; at 200; has "wait tells the master that a job was interrupted" "$(tm wait --seconds 1 --holder $M)" "JOB $B INTERRUPTED"
  tm say master "ready" --holder $X >/dev/null; has "wait ends at a message" "$(tm wait --seconds 100 --holder $M)" "MSG 1 from $X"
  tm say $X "ok" --holder $M >/dev/null; has "wait of a chat ends at a message" "$(tm wait --seconds 100 --holder $X)" "MSG 1 from $M"
  at 700; tm wait --seconds 1 --holder $M >/dev/null; at 1250; out="$(tm wait --seconds 1 --holder $X)"; eq "wait of the master is a sign of life" "$? $(printf '%s' "$out" | grep -c TEAM_STOP)" "0 0"
  team_up; at 500; tm show >/dev/null; c log app "x" >/dev/null; tm wait --seconds 1 --holder $M >/dev/null; at 540; tm wait --seconds 1 --holder $M >/dev/null; eq "the sign of life is written at most one time each minute" "$(cat "$t/BEAT")" "$((T0+500))"
  at 1000; c step app "go on with the next file" --holder $M >/dev/null; eq "each command of the master is a sign of life" "$(cat "$t/BEAT")" "$((T0+1000))"
  team_up; c task app renew $M 5 >/dev/null; at 200; tm wait --seconds 1 --holder $M >/dev/null; at 1000; has "wait keeps the task of the master" "$(c index app)" "TASK app: active, held by $M"
  team_up; tm join --holder $X >/dev/null; tm join --holder $Y >/dev/null; for n in 1 2 3 4 5 6 7 8; do tick 20261124-130$n-j; done
  out="$(tm wait --seconds 1 --holder $Y)"; eq "a chat gets 5 jobs at most, from its own place on" "$(printf '%s' "$out" | grep -c JOB_READY) $(printf '%s\n' "$out" | head -n 1)" "5 JOB_READY 20261124-1302-j OPEN"
  c ticket app 20261124-1400-new --issuer $M --supersedes 20261124-1301-j >/dev/null 2>&1; c pause app 20261124-1302-j "not now" --holder $M >/dev/null 2>&1
  eq "a chat gets no job that a newer one replaced, and no paused job" "$(tm wait --seconds 1 --holder $X | grep -c -e 1301-j -e 1302-j)" 0
  echo " part 5: the kill switch"
  team_up; tm join --holder $X >/dev/null; tick $A; tick $B; c claim app $A $X 600 >/dev/null
  at 600; out="$(c step app $A "half" --holder $X 2>&1)"; lacks "after 10 minutes with no sign of life, the team still works" "$out" TEAM_STOP
  at 601; out="$(c step app $A "half" --holder $X 2>&1)"; eq "after more than 10 minutes, the next step of a chat gives TEAM_STOP and exit 7" "$? $(printf '%s' "$out" | grep -c "TEAM_STOP: no sign of life from the master $M for more than 10 minutes")" "7 1"
  lacks "after TEAM_STOP, the timer line does not say GO" "$out" ": GO"; has "after TEAM_STOP, the chat hears what to do with its job" "$out" "Start nothing new, also no test. Seal your job when it is complete, else yield it"
  eq "the step was saved" "$(grep -c half "$pd/jobs/$A/PROGRESS.md")" 2
  out="$(c claim app $B $X 30 2>&1)"; eq "a stopped team starts no job (exit 7)" "$? $(printf '%s' "$out" | grep -c TEAM_STOP)" "7 1"
  c claim app $B $X.w1 30 >/dev/null 2>&1; eq "a worker of a chat is stopped too" "$?" 7
  out="$(c ticket app $C --issuer $M 2>&1)"; eq "the master of a stopped team issues no ticket" "$? $(printf '%s' "$out" | grep -c TEAM_STOP)" "7 1"
  out="$(c step app "go on with the next file" --holder $M 2>&1)"; eq "a master that comes back late is stopped too" "$? $(printf '%s' "$out" | grep -c TEAM_STOP)" "7 1"
  eq "a late sign of life does not wake a stopped team" "$(cat "$t/BEAT")" "$T0"
  out="$(tm wait --seconds 100 --holder $X)"; eq "wait of a chat ends at the stop (exit 7)" "$? $(printf '%s' "$out" | grep -c TEAM_STOP)" "7 1"
  out="$(tm say master hi --holder $X)"; eq "a stopped team has no messages" "$? $(printf '%s' "$out" | grep -c 'not live')" "2 1"
  out="$(c yield app $A "go on with part 2" --holder $X 2>&1)"; eq "a stopped chat can still yield its job" "$(c state app $A)" YIELDED
  has "the index shows the stop and its reason" "$(c index app)" "TEAM app: stopped, no sign of life from the master $M"
  c task app yield "go on" --holder $M >/dev/null 2>&1; out="$(c task app take $X 30 2>&1)"; eq "nobody takes over by himself (exit 7)" "$? $(printf '%s' "$out" | grep -c 'Only when the user asks')" "7 1"
  check "a chat that was not in the team can take the task" c task app take linked-new 30
  c task app yield "go on" --holder linked-new >/dev/null 2>&1; check "with a new prompt of the user, a chat of the team can take it" c task app take $X 30 --new-prompt
  at 610; has "the new master starts the team again" "$(tm start --chats 2 --holder $X)" "TEAM STARTED master=$X"
  out="$(c claim app $B $M 30 2>&1)"; eq "the old master is not in the new team" "$?" 4
  team_up; tm join --holder $X >/dev/null; at 10; tm stop "wrong plan" --holder $M >/dev/null; tm wait --seconds 100 --holder $M >/dev/null; eq "wait of the master ends at a stop order (exit 7)" "$?" 7; out="$(tm inbox --holder $X)"; eq "a stop order stops each chat at its next command" "$? $(printf '%s' "$out" | grep -c "TEAM_STOP: $M stopped the team: wrong plan")" "7 1"
  tick $A; check "after a stop order there is no new ticket" test ! -e "$pd/jobs/$A"
  out="$(tm stop --holder $X)"; eq "a team stops one time" "$? $(printf '%s' "$out" | grep -c 'not live')" "2 1"
  tm end --holder $X >/dev/null; eq "a chat does not end the team" "$?" 2
  tm end --holder $M >/dev/null; has "wait says that the team ended" "$(tm wait --holder $M)" "TEAM_ENDED: the master ended the team"; tick $A; check "after the end of the team, the master works on alone" test -f "$pd/jobs/$A/TICKET.md"
  eq "the index shows no ended team" "$(c index app | grep -c '^TEAM ')" 0; tm end --holder $M >/dev/null; eq "a team ends one time" "$?" 2
  team_up; tm join --holder $X >/dev/null; tm stop --holder $X >/dev/null; has "a chat of the team can stop it" "$(tm show)" "TEAM stopped master=$M minutes=180 chats=2 starts=8 silence=10 | $X stopped the team: by the user"
  team_up; tm join --holder $X >/dev/null; tick $A
  for n in $(seq 540 540 10260); do at $n; c log app beat >/dev/null; c step app "go on with the next file" --holder $M >/dev/null; done; at 10799; lacks "before its hours are over, the team is live" "$(tm show)" stopped
  at 10800; has "after its hours, the team stops" "$(tm show)" "the team reached its 180 minutes"
  reset_world; pd="$ROOT/projects/app"; t="$pd/team"; at 0; c task app start $M 600 "a team task" >/dev/null; has "a new master is told to stay awake" "$(tm start --chats 2 --minutes 20 --silence 5 --holder $M)" "silence=5. Do not end your turn while the team is live"; tm join --holder $X >/dev/null
  at 300; lacks "with --silence 5, five minutes are not too long" "$(tm show)" stopped; at 301; has "with --silence 5, the team stops after five minutes" "$(tm show)" "no sign of life from the master $M for more than 5 minutes"
  reset_world; pd="$ROOT/projects/app"; t="$pd/team"; at 0; c task app start $M 600 "a team task" >/dev/null; tm start --chats 2 --minutes 20 --holder $M >/dev/null; tm join --holder $X >/dev/null
  at 500; tm wait --seconds 1 --holder $M >/dev/null; at 899; lacks "before the last 5 minutes, wait says nothing about the time" "$(tm wait --seconds 1 --holder $M)" TIME_LEFT
  at 901; has "in the last 5 minutes, wait says how much time is left" "$(tm wait --seconds 1 --holder $X)" "TIME_LEFT: the team stops by itself in 5 minutes"
  at 1199; lacks "until its last second, a team of 20 minutes is live" "$(tm show)" stopped; at 1200; has "a team of 20 minutes stops after 20 minutes" "$(tm show)" "the team reached its 20 minutes"
  team_up; tm join --holder $X >/dev/null; c task app pause "the user stops" >/dev/null; has "a pause of the task stops the team" "$(tm show)" "the task is paused"
  c task app pause "again" >/dev/null; eq "a second pause writes no second stop" "$(grep -c '^stop' "$t/TEAM")" 1
  team_up; has "the end of the task ends the team" "$(c task app done --holder $M)" "TEAM ENDED: the task is done"; has "the log says that the team ended" "$(cat "$pd/LOG.md")" "TEAM_ENDED by $M: the task is done"
  team_up; at 700; c task app take $M 30 >/dev/null; c task app done --holder $M >/dev/null; eq "the end of the task also closes a stopped team" "$(tm show | cut -d' ' -f1-2) $(c index app | grep -c '^TEAM ')" "TEAM ended 0"
  team_up; c task app yield "go on" --holder $M >/dev/null; at 700; c task app start linked-new 30 "a new task" >/dev/null; eq "a new task closes the stopped team of the old one" "$(tm show | cut -d' ' -f1-2)" "TEAM ended"
  team_up; : > "$t/BEAT"; (sleep 0.5; echo "$T0" > "$t/BEAT") & lacks "a sign of life that is just being written is no stop" "$(tm show)" stopped; wait
  team_up; echo "start $((T0+5)) $M minutes=" >> "$t/TEAM"; at 6; has "a damaged TEAM file means stop" "$(tm show)" "TEAM stopped"
  team_up; : > "$t/BEAT"; has "a damaged sign of life means stop" "$(tm show)" "no sign of life"
  echo " part 6: a team and a continuous run exclude each other"
  team_up; out="$(c run app start 2 --holder $M 2>&1)"; eq "no continuous run while a team is live" "$? $(printf '%s' "$out" | grep -c 'breaks the kill switch')" "2 1"
  tm end --holder $M >/dev/null; c run app start 2 --holder $M >/dev/null 2>&1; at 5; out="$(tm start --holder $M)"; eq "no team while a continuous run is on" "$? $(printf '%s' "$out" | grep -c 'breaks the kill switch')" "2 1"
  out="$(c team nope show 2>&1)"; eq "an unknown project is refused" "$?" 2; out="$(tm dance --holder $M)"; eq "an unknown action is refused" "$? $(printf '%s' "$out" | grep -c 'start, join, get, put, leave')" "2 1"
  eq "phase 22: nothing outside the root and project changed" "$(outside_hash)" "$OUT0"
  unset DD_NOW
}
phase23(){
  echo "PHASE 23: permissions between projects, and the hours after a new message (ddctl 1.24.0)"
  local A=20261124-1000-a B=20261124-1100-b pd wd P2 out n x H=linked-w G=linked-o
  lk(){ c link "$@" 2>&1; }
  at(){ export DD_NOW=$((T0 + $1)); }
  two(){ reset_world; at 0; P2="$HOMEX/code/web"; mkdir -p "$P2/src"; echo "page" > "$P2/src/page.txt"; c init web "$P2" >/dev/null; pd="$ROOT/projects/app"; wd="$ROOT/projects/web"; }
  echo " part 1: closed by default, and only as the user said"
  two; eq "with no permission, show says so" "$(lk app show) $(lk web show)" "LINK none LINK none"
  out="$(lk web say app "hello" --holder $H)"; eq "with no permission, no message goes out" "$? $(printf '%s' "$out" | grep -c 'no permission between project web and project app') $(ls "$wd/links" 2>/dev/null | wc -l | tr -d ' ')" "2 1 0"
  out="$(lk web get app "$PROJ" src/parser.py --holder $H)"; eq "with no permission, no file is copied" "$? $(printf '%s' "$out" | grep -c 'does not allow project web to read') $(ls "$wd/from" 2>/dev/null | wc -l | tr -d ' ')" "2 1 0"
  out="$(c ticket app $A --from web --issuer $H 2>&1)"; eq "with no permission, no job is proposed" "$? $(printf '%s' "$out" | grep -c 'does not allow project web to propose') $(ls "$pd/jobs" 2>/dev/null | wc -l | tr -d ' ')" "2 1 0"
  out="$(lk app allow web messages)"; eq "a permission needs the name of the chat" "$? $(printf '%s' "$out" | grep -c 'needs --holder')" "2 1"
  for x in write all none ""; do lk app allow web "$x" --holder $G >/dev/null; eq "the level '$x' does not exist" "$?" 2; done
  out="$(lk app allow web read --holder $G)"; eq "read needs the names of the files" "$? $(printf '%s' "$out" | grep -c 'needs one --file')" "2 1"
  out="$(lk app allow web messages --file src/parser.py --holder $G)"; eq "messages takes no files" "$? $(printf '%s' "$out" | grep -c 'goes with read or propose')" "2 1"
  for x in 0 31 x; do lk app allow web messages --days $x --holder $G >/dev/null; eq "$x days are refused" "$?" 2; done
  lk app allow web read --file ../IMPORTANT.txt --holder $G >/dev/null; eq "a file outside the project is refused in a permission" "$?" 2
  out="$(lk app allow web read --file .env --holder $G)"; eq "a protected name is refused in a permission" "$? $(printf '%s' "$out" | grep -c 'protected name')" "2 1"
  lk app allow app messages --holder $G >/dev/null; eq "a permission is between two projects" "$?" 2
  lk app allow nope messages --holder $G >/dev/null; eq "a permission for an unknown project is refused" "$?" 2
  check "after the refusals there is no permission" test ! -e "$pd/links/PERMISSIONS"
  has "a permission has a level and an end" "$(lk app allow web messages --holder $G)" "LINK app allows web: messages, until $(date -u -d "@$((T0+7*DAY))" +%Y-%m-%dT%H:%MZ), files=0"
  has "the permission is in the log of its project" "$(cat "$pd/LOG.md")" "LINK_ALLOW project web: messages until"
  has "show names what a project gives" "$(lk app show)" "GIVES web: messages until"
  has "show names what a project has" "$(lk web show)" "HAS from app: messages until"
  echo " part 2: messages"
  eq "a chat of the other project writes" "$(lk web say app "is the parser stable?" --kind question --holder $H)" "SAID 1 to project app"
  has "the index shows the new message, not its text" "$(c index app)" "LINK app: 1 new messages from project web"
  lacks "the index of the writer shows nothing" "$(c index web)" "LINK"
  has "the inbox gives the message and its sender" "$(lk app inbox --holder $G)" "MSG 1 from project web (question, $(date -u -d "@$T0" +%Y-%m-%dT%H:%MZ), $H): is the parser stable?"
  has "the inbox of a project says how to confirm" "$(lk app inbox --holder $G)" "ddctl link app ack web 1 --holder $G"
  lk app ack web 1 --holder $G >/dev/null; eq "after ack, the inbox of a project is empty" "$(lk app inbox --holder $G) $(c index app | grep -c '^LINK')" "NO_MESSAGES 0"
  eq "the project that gives the permission can answer" "$(lk app say web "yes, since June" --kind answer --holder $G) $(lk web inbox --holder $H | grep -c 'MSG 1 from project app (answer')" "SAID 1 to project web 1"
  lk web ack app 2 --holder $H >/dev/null; eq "an ack above the last message of a project is refused" "$?" 2
  out="$(lk web get app "$PROJ" src/parser.py --holder $H)"; eq "messages gives no right to read" "$? $(printf '%s' "$out" | grep -c 'does not allow project web to read')" "2 1"
  c ticket app $A --from web --issuer $H >/dev/null 2>&1; eq "messages gives no right to propose" "$?" 2
  out="$(lk web say app "the pass""word: aaaaaaaaaaaaaaaa1" --holder $H)"; eq "a secret does not go to another project" "$? $(printf '%s' "$out" | grep -c 'key, token or password')" "2 1"
  lk web say app "  " --holder $H >/dev/null; eq "an empty message to a project is refused" "$?" 2
  lk web say app "$(printf 'x%.0s' $(seq 501))" --holder $H >/dev/null; eq "a message to a project has at most 500 characters" "$?" 2
  out="$(lk web say app hi --holder $H --kind order)"; eq "a message to a project has a known kind" "$? $(printf '%s' "$out" | grep -c 'question, answer or info')" "2 1"
  lk web say app "new one" --holder $H >/dev/null; at $((7*DAY)); lk web say app "too late" --holder $H >/dev/null; eq "after its end, a permission gives nothing" "$? $(lk app inbox --holder $G) $(c index app | grep -c '^LINK') $(lk app show)" "2 NO_MESSAGES 0 LINK none"
  echo " part 3: read"
  two; lk app allow web read --file src/parser.py --file docs/ --days 1 --holder $G >/dev/null
  eq "show names the files" "$(lk app show | grep -c '^  file \(src/parser.py\|docs\)$')" 2
  out="$(lk web get app "$PROJ" src/parser.py "docs/legacy notes.md" --holder $H)"
  eq "read gives whole copies in the records of the reader" "$(h "$wd/from/app/src/parser.py") $(h "$wd/from/app/docs/legacy notes.md")" "$(h "$PROJ/src/parser.py") $(h "$PROJ/docs/legacy notes.md")"
  has "each copy is in the log of the project that gives" "$(cat "$pd/LOG.md")" "LINK_READ project web ($H) copied src/parser.py"
  out="$(lk web get app "$PROJ" src/parser.py README.md --holder $H)"; eq "a file that the user did not name is refused" "$? $(printf '%s' "$out" | grep -c 'does not allow the file README.md')" "2 1"
  echo other > "$PROJ/docsx.md"; lk web get app "$PROJ" docsx.md --holder $H >/dev/null; eq "a folder gives no file beside it" "$?" 2
  out="$(lk web get app "$PROJ" docs/../README.md --holder $H)"; eq "a path with dots does not leave the folder" "$? $(printf '%s' "$out" | grep -c 'README.md. Nothing was copied') $(ls "$wd/from/app" | grep -c README)" "2 1 0"
  lk web get app "$P2" src/parser.py --holder $H >/dev/null; eq "the wrong project folder is refused (exit 3)" "$?" 3
  echo 'api_key = "aaaaaaaaaaaaaaaaaaaaaa1"' > "$PROJ/docs/conf.txt"; out="$(lk web get app "$PROJ" docs/conf.txt --holder $H)"; eq "a file with a key is not copied" "$? $(ls "$wd/from/app/docs" | grep -c conf)" "2 0"
  echo x > "$PROJ/docs/.env"; lk web get app "$PROJ" docs/.env --holder $H >/dev/null; eq "a protected file in an allowed folder is not copied" "$? $(ls -a "$wd/from/app/docs" | grep -c '^\.env$')" "2 0"
  ln -s "$PROJ/README.md" "$PROJ/docs/link.md"; lk web get app "$PROJ" docs/link.md --holder $H >/dev/null; eq "a link in an allowed folder is not followed" "$? $(ls "$wd/from/app/docs" | grep -c link)" "2 0"
  lk web get app "$PROJ" docs/none.md --holder $H >/dev/null; eq "a missing file is named, not copied" "$?" 2
  out="$(lk app get web "$P2" src/page.txt --holder $G)"; eq "a permission has one direction" "$? $(printf '%s' "$out" | grep -c 'does not allow project app to read')" "2 1"
  eq "read includes messages" "$(lk web say app "thanks" --holder $H)" "SAID 1 to project app"
  c ticket app $A --from web --issuer $H >/dev/null 2>&1; eq "read gives no right to propose" "$?" 2
  lk app allow web messages --holder $G >/dev/null; lk web get app "$PROJ" src/parser.py --holder $H >/dev/null; eq "a new permission takes the place of the old one" "$? $(lk app show | grep -c '^  file')" "2 0"
  lk app end web --holder $G >/dev/null; lk web say app "again" --holder $H >/dev/null; eq "the user can end a permission at once" "$?" 2
  lk app end web --holder $G >/dev/null; eq "a permission ends one time" "$?" 2
  echo " part 4: propose"
  two; lk app allow web propose --holder $G >/dev/null
  c ticket app $A --from web --issuer $H --goal g --scope src --done ok >/dev/null 2>&1; eq "propose gives a ticket that names the other project" "$(grep -c '^From project: web$' "$pd/jobs/$A/TICKET.md") $(grep -c "LINK_PROPOSE project web ($H) wrote the ticket $A" "$pd/LOG.md")" "1 1"
  out="$(c ticket app $B --from web 2>&1)"; eq "a proposal names its chat" "$? $(printf '%s' "$out" | grep -c 'needs --issuer')" "2 1"
  c claim app $A $H 30 >/dev/null; mkdir -p "$pd/jobs/$A/files/src"; echo v2 > "$pd/jobs/$A/files/src/parser.py"; echo "MODIFY $(h "$PROJ/src/parser.py") $(h "$pd/jobs/$A/files/src/parser.py") src/parser.py" > "$pd/jobs/$A/CHANGES.txt"; echo P > "$pd/jobs/$A/PROPOSAL.md"; echo d > "$pd/jobs/$A/changes.patch"; c seal app $A 0 --holder $H >/dev/null 2>&1
  n="$(tree_hash)"; out="$(c apply app $A "$PROJ" --holder $H 2>&1)"; eq "the chat that proposed a job does not apply it" "$? $(printf '%s' "$out" | grep -c "$H proposed it") $([ "$(tree_hash)" = "$n" ] && echo same)" "2 1 same"
  c apply app $A "$PROJ" --holder $H.w1 >/dev/null 2>&1; eq "a worker of that chat does not apply it" "$? $([ "$(tree_hash)" = "$n" ] && echo same)" "2 same"
  c apply app $A "$PROJ" --holder $G >/dev/null 2>&1; eq "a chat of the project applies it" "$? $(cat "$PROJ/src/parser.py")" "0 v2"
  out="$(c apply app nope "$PROJ" --holder $H 2>&1)"; c ticket app $B --issuer $H --goal g >/dev/null 2>&1; lacks "a job of the project itself names no other project" "$(cat "$pd/jobs/$B/TICKET.md")" "From project"
  # Windows and macOS read LINKS and links as one name (found on the computer of the user, 2026-12-25)
  lk app say web "a" --holder $G >/dev/null; lk web say app "b" --holder $H >/dev/null; lk app ack web 1 --holder $G >/dev/null; c task app start $G 30 "x" >/dev/null; c run app start 2 --holder $G >/dev/null 2>&1; c run app end "x" --holder $G >/dev/null 2>&1; c team app start --holder $G >/dev/null 2>&1; c team app join --holder $H >/dev/null 2>&1; c keep "$PROJ" README.md >/dev/null 2>&1
  eq "no two names in the records differ only in the letter case" "$(cd "$ROOT" && find . | tr 'A-Z' 'a-z' | LC_ALL=C sort | uniq -d | wc -l | tr -d ' ')" 0
  echo " part 5: damaged records, wrong words"
  two; mkdir -p "$pd/links"; printf 'allow %s web propose x %s\n' "$T0" $G > "$pd/links/PERMISSIONS"; lk web say app hi --holder $H >/dev/null; eq "a damaged end date gives nothing" "$?" 2
  printf 'allow %s web everything %s %s\n' "$T0" $((T0+DAY)) $G > "$pd/links/PERMISSIONS"; lk web say app hi --holder $H >/dev/null; eq "a damaged level gives nothing" "$?" 2
  lk app allow web messages --holder $G >/dev/null; lk web dance app --holder $H >/dev/null; eq "an unknown action of link is refused" "$?" 2; lk web say app hi --wrong --holder $H >/dev/null; eq "an unknown option of link is refused" "$?" 2
  eq "phase 23: nothing outside the root and project changed" "$(rm -rf "$HOMEX/code/web"; outside_hash)" "$OUT0"
  echo " part 6: the hours count from a new message of the user"
  reset_world; pd="$ROOT/projects/app"; at 0; c task app start desktop-t 600 "long work" >/dev/null; at 14399; out="$(c step app "go on with the next file" --new-prompt --holder desktop-t 2>&1)"
  has "a step with --new-prompt starts the hours again" "$out" "NEW_PROMPT: the work can run 4 hours from now"
  at 14500; lacks "after a new message, the old limit does not stop the work" "$(c step app "go on with the next file" --holder desktop-t 2>&1)" RUN_LIMIT
  at $((14399+14400)); lacks "after RUN_LIMIT, the timer line does not say GO" "$(c step app "go on with the next file" --holder desktop-t 2>&1)" ": GO"; has "the new limit stops the work" "$(c step app "go on with the next file" --holder desktop-t 2>&1)" "RUN_LIMIT: the work of this prompt reached its limit of 4 hours"
  out="$(c step app "go on with the next file" --new-prompt --holder desktop-t 2>&1)"; eq "a new message after the limit starts the hours again" "$? $(printf '%s' "$out" | grep -c RUN_LIMIT)" "0 0"
  has "each new prompt is in the log" "$(cat "$pd/LOG.md")" "NEW_PROMPT by desktop-t"
  c ticket app $A >/dev/null; c claim app $A desktop-t 30 >/dev/null; n="$(wc -l < "$pd/RUN.DUE")"; c step app $A "half" "go on with part 2" --new-prompt --holder desktop-t >/dev/null 2>&1; eq "a worker does not start the hours again" "$? $(wc -l < "$pd/RUN.DUE") $(cat "$pd/jobs/$A/PROGRESS.md" 2>/dev/null | grep -c half)" "2 $n 0"
  c step app "go on with the next file" --new-prompt --holder desktop-x >/dev/null 2>&1; eq "another chat does not start the hours again" "$? $(wc -l < "$pd/RUN.DUE")" "4 $n"
  c run app start 2 --holder desktop-t >/dev/null 2>&1; n="$(tail -n 1 "$pd/RUN.DUE")"; out="$(c step app "go on with the next file" --new-prompt --holder desktop-t 2>&1)"; eq "a continuous run keeps the hours that the user gave it" "$(printf '%s' "$out" | grep -c 'keeps its hours') $(tail -n 1 "$pd/RUN.DUE")" "1 $n"
  unset DD_NOW
}
phase24(){
  echo "PHASE 24: one call for the start of small work (begin), and the log of runs (ran), so that no test runs two times on the same files (ddctl 1.25.0)"
  local A=desktop-a B=linked-b out pd rc k x n; reset_world; export DD_NOW=$T0; mkdir -p "$HOMEX/code/My Shop (v2)/src"; local S="$HOMEX/code/My Shop (v2)"; echo one > "$S/src/a.txt"; echo two > "$S/src/b.txt"; pd="$ROOT/projects/my-shop-v2"
  bg(){ c begin "$S" "$@" 2>&1; }
  echo " part 1: begin"
  out="$(bg $A "make the shop green" src/a.txt "$S/src/new.txt")"; rc=$?; eq "begin makes the records, the task and the restore point in one call" "$rc $(printf '%s' "$out" | grep -c '^TASK STARTED') $(printf '%s' "$out" | grep -c '^SNAPSHOT ') $(printf '%s' "$out" | tail -n 1 | grep -c "^BEGIN project=my-shop-v2 holder=$A minutes=30 files=2")" "0 1 1 1"
  eq "the restore point holds the file as it was, and knows that the new file was not there" "$(cat "$pd"/snapshots/*/files/src/a.txt) $(grep -c '^-  src/new.txt$' "$pd"/snapshots/*/SNAPSHOT.txt)" "one 1"
  has "the restore point is in the task" "$(cat "$pd/TASK")" "snapshot: $(basename "$pd"/snapshots/*/)"; has "begin says how to end the task" "$out" "ddctl task my-shop-v2 done --holder $A"
  out="$(bg $B "another thing" src/b.txt)"; eq "another chat does not begin while the task is held (exit 4)" "$? $(printf '%s' "$out" | grep -c "^TASK my-shop-v2: active, held by $A")" "4 1"
  out="$(bg $A "another thing" src/b.txt)"; eq "the same chat ends its task before it begins the next one" "$? $(printf '%s' "$out" | grep -c BEGIN_STOPPED) $(c task my-shop-v2 show | sed -n 's/^task: //p')" "2 1 make the shop green"
  eq "after a refused begin there is no new restore point" "$(ls "$pd/snapshots" | wc -l | tr -d ' ')" 1
  export DD_NOW=$((T0+7200)); out="$(bg $B "another thing" src/b.txt)"; eq "begin does not replace work that stopped" "$? $(printf '%s' "$out" | grep -c '^INTERRUPTED_TASK my-shop-v2: make the shop green') $(printf '%s' "$out" | grep -c "ddctl task my-shop-v2 take $B 30")" "2 1 1"
  out="$(bg $B "make the shop green" src/a.txt)"; eq "begin with the same request goes on with the task that stopped" "$? $(printf '%s' "$out" | grep -c '^TASK TAKEN')" "0 1"
  c task my-shop-v2 done --holder $B >/dev/null; for x in "" "  "; do out="$(bg $A "$x" src/a.txt)"; eq "a request of '$x' is refused" "$? $(c task my-shop-v2 show | sed -n 's/^status: //p')" "2 done"; done
  out="$(bg $A "x" ../outside.txt)"; eq "begin refuses a file outside the project" "$? $(c task my-shop-v2 show | sed -n 's/^status: //p')" "2 done"; bg $A "x" src >/dev/null; eq "begin refuses a folder in place of a file" "$?" 2
  bg $A "x" >/dev/null; eq "begin needs the files" "$?" 2; bg "bad name" x src/a.txt >/dev/null; eq "begin refuses a bad name of the chat" "$?" 2; bg $A x src/a.txt --minutes soon >/dev/null; eq "begin refuses a word for the minutes" "$?" 2; bg $A x src/a.txt --force >/dev/null; eq "begin refuses an option that it does not know" "$?" 2
  export DD_NOW=$((T0+7300)); echo secret > "$S/.env"; out="$(bg $A "a key" .env src/a.txt --minutes 60)"; eq "a protected file gets no copy, and begin says so" "$? $(printf '%s' "$out" | grep -c '^NOT_KEPT .env') $(printf '%s' "$out" | grep -c 'minutes=60 files=1') $(find "$pd/snapshots" -name .env | wc -l | tr -d ' ')" "0 1 1 0"
  echo changed > "$S/src/a.txt"; touch -d "@$((T0+7310))" "$S/src/a.txt"; export DD_NOW=$((T0+7350)); c task my-shop-v2 done --holder $A >/dev/null; export DD_NOW=$((T0+7400)); c undo "$S" >/dev/null 2>&1; eq "undo takes back the work of begin" "$(cat "$S/src/a.txt")" one
  mkdir -p "$pd/jobs"; c ticket my-shop-v2 20261101-1000-old --issuer $A >/dev/null; c claim my-shop-v2 20261101-1000-old $A 30 >/dev/null; x="$pd/jobs/20261101-1000-old"; mkdir -p "$x/files"; echo n > "$x/files/n.txt"; echo "NEW - $(h "$x/files/n.txt") n.txt" > "$x/CHANGES.txt"; echo "# P" > "$x/PROPOSAL.md"; echo d > "$x/changes.patch"
  c seal my-shop-v2 20261101-1000-old 0 --holder $A >/dev/null; c finish my-shop-v2 20261101-1000-old 1 REJECTED "x" --holder $A >/dev/null; export DD_NOW=$((T0+7200+20*86400)); bg $A "later" src/a.txt >/dev/null; check "begin also moves finished jobs of 14 days and more to the archive" test ! -e "$pd/jobs/20261101-1000-old"
  echo " part 2: ran"
  export DD_NOW=$T0; rn(){ c ran my-shop-v2 "$@" 2>&1; }; W="bash t.sh --all"; echo t > "$S/t.sh"
  eq "with no run on record, show says so" "$(rn show)" "NO_RUNS"; has "a test that never ran is due" "$(rn check "$W" "$S" t.sh src)" "DUE: it never ran on record"
  eq "a run goes on record" "$(rn add "$W" "$S" t.sh src --exit 0 --note "12 passed" --holder $A)" "RAN recorded: exit=0 $W"
  has "the same test on the same files does not run again" "$(rn check "$W" "$S" t.sh "$S/src/")" "RAN $(date -u -d "@$T0" +%Y-%m-%dT%H:%MZ) exit=0: $W | 12 passed. Do not run it again: nothing changed"
  has "the same files with another command are due" "$(rn check "bash t.sh" "$S" t.sh src)" "DUE: it never ran"
  touch -d "@$((T0+500))" "$S/src/b.txt"; has "a new time of a file with the same text changes nothing" "$(rn check "$W" "$S" t.sh src)" "RAN "
  echo more >> "$S/src/b.txt"; eq "after a change in a folder, the test is due, and the line names the folder" "$(rn check "$W" "$S" t.sh src)" "DUE: changed since the last run: src"
  echo two > "$S/src/b.txt"; has "a file with its old text again needs no new run" "$(rn check "$W" "$S" t.sh src)" "RAN "; echo u > "$S/t.sh"; eq "after a change in the test itself, it is due" "$(rn check "$W" "$S" t.sh src)" "DUE: changed since the last run: t.sh"
  rn add "$W" "$S" t.sh src --exit 3 >/dev/null; has "a run that failed is on record with its exit code" "$(rn check "$W" "$S" t.sh src)" "exit=3: $W | -. It failed with the same files. Change something first"
  : > "$S/src/c.txt"; has "a new file in a folder makes the test due" "$(rn check "$W" "$S" t.sh src)" "DUE"; rm -f "$S/src/c.txt"; mv "$S/src/b.txt" "$S/src/d.txt"; has "a file with a new name makes the test due" "$(rn check "$W" "$S" t.sh src)" "DUE"; mv "$S/src/d.txt" "$S/src/b.txt"
  export DD_NOW=$((T0+60)); rn add "a first one" "$S" src --exit 0 >/dev/null; export DD_NOW=$((T0+30)); rn add "$W" "$S" src --exit 0 --note "a|b" >/dev/null
  eq "show prints the runs sorted by name, then by time" "$(rn show | sed 's/^[^ ]* exit=\([0-9]*\) \(.*\) | files.*/\1 \2/' | tr '\n' ';')" "0 a first one;0 $W;3 $W;0 $W;"; eq "show takes a part of the name" "$(rn show first | wc -l | tr -d ' ')" 1
  eq "the log keeps one line for each run, and a bar in a text breaks no line" "$(wc -l < "$pd/RUNS.log" | tr -d ' ') $(awk -F'|' 'NF!=8' "$pd/RUNS.log" | wc -l | tr -d ' ')" "4 0"
  for x in "" 256 x; do rn add "$W" "$S" src ${x:+--exit $x} >/dev/null; eq "ran add with the exit code '$x' is refused" "$? $(wc -l < "$pd/RUNS.log" | tr -d ' ')" "2 4"; done
  rn check "$W" "$S" ../../x >/dev/null; eq "ran refuses a path outside the project" "$?" 2; rn check "$W" "$S" >/dev/null; eq "ran needs the files" "$?" 2; rn check " " "$S" src >/dev/null; eq "ran needs the name of the run" "$?" 2; rn walk >/dev/null; eq "ran refuses an action that it does not know" "$?" 2
  has "a file that is not there counts as missing" "$(rn add "gone" "$S" nofile.txt --exit 0; cat "$pd/RUNS.log")" "nofile.txt=missing|gone"; c ran nope show >/dev/null 2>&1; eq "ran refuses a project that it does not know" "$?" 2
  unset DD_NOW; eq "nothing outside the root and project changed in phase 24" "$(rm -rf "$HOMEX/code/My Shop (v2)"; outside_hash)" "$OUT0"
}
phase25(){
  echo "PHASE 25: the first setup, no file for two editors, deliberate faults on record, Turbo Mode, two connected chats (ddctl 1.25.0)"
  sec
  echo " part 1: the first setup says what to do next"
  local A=linked-a B=linked-b out pd rc x n f id S R d j code W; T25=1   #@keep
  reset_world; export DD_NOW=$T0; S="$HOMEX/code/shop"; mkdir -p "$S/src" "$S/docs"; printf 'def vat(x):\n    return x * 0.2\n\ndef net(x):\n    return x\n\ndef total(x):\n    return x\n' > "$S/src/tax.py"; echo a > "$S/src/a.txt"; pd="$ROOT/projects/shop"
  R="$SIM/new"; mkdir -p "$R"; out="$(DD_ROOT= bash "$DDCTL" init-root "$R/Durable-Dispatch" 2>&1)"; has "the first init-root says that the setup is new" "$out" "NEW_SETUP:"; lacks "a second init-root does not say it again" "$(DD_ROOT= bash "$DDCTL" init-root "$R/Durable-Dispatch" 2>&1)" "NEW_SETUP"
  R="$SIM/found/Durable-Dispatch"; mkdir -p "$SIM/found"; f="$R/PREFERENCES.md"; i25(){ DD_ROOT= bash "$DDCTL" init-root "$R" 2>&1; }; p25(){ DD_ROOT="$R" bash "$DDCTL" prefs set "$@" >/dev/null 2>&1; }
  lacks "a first setup finds no setup" "$(i25)" SETUP_FOUND; has "a second setup with no plan asks for the plan only" "$(i25)" "SETUP_FOUND: this computer has a setup already. The plan is not set: ask for it one time. 0 of the other 34 settings are not the default. All values stay"
  p25 plan max5; p25 mode normal; p25 max_workers 9; p25 protected '*.secret'; p25 size_warn 500MB; cp "$f" "$SIM/f25"; out="$(i25)"; has "a second setup names the plan, so nobody asks for it" "$out" "already. The plan is max5. 4 of the other 34"
  has "it names each value that is not the default" "$out" "not the default: mode normal (default eco), max_workers 9 (default 4), protected (an own list), size_warn 500MB (default 1GB). All"; check "and it changes no setting" cmp -s "$f" "$SIM/f25"
  sed -i "s/^mode:.*/mode: $(printf 'x%.0s' $(seq 300))/" "$f"; eq "a long value in the file does not fill the line" "$(i25 | grep '^SETUP_FOUND' | grep -c -E 'mode x{40} \(default eco\)')" 1
  printf 'plan: max5\nmode: normal\n' > "$f"; has "an old file with few lines counts as a setup, and new settings have their default" "$(i25)" "The plan is max5. 1 of the other 34 settings are not the default: mode normal (default eco)"
  printf 'nothing here\n' > "$f"; out="$(i25)"; eq "a settings file that nobody can read is no found setup" "$(printf '%s\n' "$out" | grep -c '^CHECK NOREAD') $(printf '%s\n' "$out" | grep -c SETUP_FOUND)" "1 0"; R="$SIM/new"
  lacks "a new setup prints no note about the settings" "$(DD_ROOT="$R/Durable-Dispatch" bash "$DDCTL" prefs --check 2>&1)" "NOTE"
  has "a folder with small letters is refused, with its name and the way out" "$(DD_ROOT= bash "$DDCTL" init-root "$R/durable-dispatch" 2>&1)" "not durable-dispatch. Ask the user to rename it"
  out="$(DD_ROOT= bash "$DDCTL" init-root 'C:\Users\me\Durable-Dispatch' 2>&1)"; eq "a Windows path is refused, and the message names it" "$? $(printf '%s' "$out" | grep -c 'is a Windows path')" "2 1"
  mkdir -p "$R/b"; echo x > "$R/b/Durable-Dispatch"; has "a file in the place of the folder: the message says so" "$(DD_ROOT= bash "$DDCTL" init-root "$R/b/Durable-Dispatch" 2>&1)" "it is not a folder"
  out="$(DD_ROOT= bash "$DDCTL" init-root "$R/c/" 2>&1; mkdir -p "$R/d"; DD_ROOT= bash "$DDCTL" init-root "$R/d/Durable-Dispatch/" 2>&1)"; has "a slash at the end of the folder does no harm" "$out" "ROOT $R/d/Durable-Dispatch"
  has "keep names a Windows path of a project" "$(c keep 'C:\my\app' a.txt 2>&1)" "This is a Windows path"; has "keep says that a project folder may not be connected" "$(c keep "$HOMEX/none" a.txt 2>&1)" "ask the user to connect it"
  mkdir -p "$R/e/Durable-Dispatch"; has "a folder with no setup: the message gives the command" "$(DD_ROOT="$R/e/Durable-Dispatch" bash "$DDCTL" route 2>&1)" "Finish the setup: ddctl init-root \"$R/e/Durable-Dispatch\""
  has "route says that the help line is on" "$(c route)" " help_line=true"; c prefs set help_line false >/dev/null; has "and that the user switched it off" "$(c route)" " help_line=false"; c prefs set help_line true >/dev/null
  echo " part 2: one file never has two editors"
  sec
  reset_world; export DD_NOW=$T0; S="$HOMEX/code/shop"; mkdir -p "$S/src" "$S/docs"; echo a > "$S/src/a.txt"; echo t > "$S/src/tax.py"; pd="$ROOT/projects/shop"; c init shop "$S" >/dev/null
  tk(){ c ticket shop "20261124-10$1" --goal g --scope "$2" --done d --venue desktop --issuer m ${3:+--depends "20261124-10$3"} >/dev/null; }; cl(){ c claim shop "20261124-10$1" "$2" 30 2>&1; }
  tk 01-a "src/tax.py, src/a.txt"; tk 02-b "the folder src/"; tk 03-c docs; tk 04-d "./src/a.txt"; tk 05-e "src/a.txt.bak"; tk 06-f "the words of the page and the title"; tk 07-g "the colors of the page"
  has "one chat gets a job with two files" "$(cl 01-a w1)" "CLAIMED"; out="$(cl 02-b w2)"; eq "a second chat does not get a folder that holds a file of another job (exit 4)" "$? $(printf '%s' "$out" | grep -c '^ddctl: FILE_BUSY src: job 20261124-1001-a has it, held by w1 until')" "4 1"
  eq "after the refusal, the job has no holder" "$(c state shop 20261124-1002-b)" OPEN; has "a job with other files starts at the same time" "$(cl 03-c w2)" "CLAIMED"; out="$(cl 04-d w3)"; eq "the same file with ./ in front is the same file" "$?" 4
  out="$(cl 04-d w1)"; eq "a second agent with the same name does not get the file either" "$?" 4; has "a file whose name only starts the same is another file" "$(cl 05-e w4)" "CLAIMED"
  cl 06-f w5 >/dev/null; has "common words in a Scope are no files" "$(sed -i 's/^Scope: .*/Scope: the and of/' "$pd/jobs/20261124-1007-g/TICKET.md"; sed -i 's/^Scope: .*/Scope: the and of/' "$pd/jobs/20261124-1006-f/TICKET.md"; cl 07-g w6)" "CLAIMED"
  out="$(c files shop)"; has "files says which chat has which files" "$out" "FILES 20261124-1001-a (held by w1 until 2026-11-18T11:36Z): src/tax.py src/a.txt"; has "files lists each job that has files" "$out" "FILES 20261124-1003-c (held by w2"
  out="$(c keep "$S" src/a.txt --note x 2>&1)"; eq "a small edit of a file that a job has is refused" "$? $(printf '%s' "$out" | grep -c 'FILE_BUSY src/a.txt')" "4 1"; eq "and it saves nothing" "$(ls "$pd/snapshots" 2>/dev/null | wc -l | tr -d ' ')" 0
  has "the chat that has the file can edit it" "$(c keep "$S" src/a.txt --note x --holder w1 2>&1)" "KEPT"; out="$(c begin "$S" w9 "x" src/tax.py 2>&1)"; eq "begin is refused for a file that a job has" "$? $(c task shop show)" "4 no task"
  d="$pd/jobs/20261124-1001-a"; mkdir -p "$d/files/src"; echo b > "$d/files/src/a.txt"; echo "MODIFY $(h "$S/src/a.txt") $(h "$d/files/src/a.txt") src/a.txt" > "$d/CHANGES.txt"; echo "# P" > "$d/PROPOSAL.md"; echo d > "$d/changes.patch"; c seal shop 20261124-1001-a 0 --holder w1 >/dev/null
  out="$(cl 04-d w3)"; eq "a sealed job keeps its files until its work is in the project" "$? $(printf '%s' "$out" | grep -c 'is sealed, and its work is not in the project yet')" "4 1"; has "files says that it is sealed" "$(c files shop)" "FILES 20261124-1001-a (sealed, not in the project yet)"
  c apply shop 20261124-1001-a "$S" --holder desktop-m >/dev/null 2>&1; out="$(cl 04-d w3)"; eq "while the main chat applies the job, the file stays closed" "$?" 4; c finish shop 20261124-1001-a 0 APPLIED --holder desktop-m >/dev/null 2>&1; has "after the apply, the next chat gets the file" "$(cl 04-d w3)" "CLAIMED"
  tk 08-h "my notes.txt, other"; tk 09-i "docs2/my notes.txt"; cl 08-h w7 >/dev/null; out="$(c keep "$S" "my notes.txt" --note z 2>&1)"; eq "a file with a space in its name has one editor too" "$? $(printf '%s' "$out" | grep -c 'FILE_BUSY my notes.txt')" "4 1"
  has "a forced claim of the user still works" "$(c claim shop 20261124-1002-b w2 30 --force --reason "the user said so" 2>&1)" "CLAIMED"; has "with no job at work, files says so" "$(c files app)" "NO_FILES_HELD"
  export DD_NOW=$((T0+4000)); has "a file is free again when the hold of a chat ran out" "$(c keep "$S" src/tax.py --note y 2>&1)" "KEPT"
  echo " two chats claim two jobs with the same file at the same moment"
  n=0; for x in 1 2 3 4 5 6 7 8 9; do tk "1$x-a" "z$x.txt"; tk "1$x-b" "z$x.txt"; ( cl "1$x-a" p1 > "$SIM/r1" ) & ( cl "1$x-b" p2 > "$SIM/r2" ) & wait; [ "$(cat "$SIM/r1" "$SIM/r2" | grep -c '^CLAIMED')" -le 1 ] || n=$((n+1)); done; eq "never do both get it (9 races)" "$n" 0
  echo " part 3: a deliberate fault goes on record first, and only into a copy"
  sec
  reset_world; export DD_NOW=$T0; S="$HOMEX/code/shop"; mkdir -p "$S/src"; printf 'def vat(x):\n    return x * 0.2\n\ndef net(x):\n    return x\n\ndef total(x):\n    return x\n' > "$S/src/tax.py"; pd="$ROOT/projects/shop"; c init shop "$S" >/dev/null; c task shop start $A 60 "test the tax" >/dev/null; f="$pd/faults/FAULTS-$A.csv"
  fa(){ c fault shop add "$S" "$@" --holder $A --chat chat-1 2>&1; }; W=(--why "prove that test_vat can fail" --purpose "test_vat must fail")
  out="$(fa src/tax.py --from "0.2" --to "0.3" "${W[@]}")"; id="$(printf '%s\n' "$out" | sed -n 's/^FAULT_RECORDED \([^:]*\): src\/tax.py line 2 (spreadsheet made: .*FAULTS-linked-a.xlsx)$/\1/p')"; check "fault add finds the line and records the fault" test -n "$id"
  eq "the row has the chat, the time, the line, the texts, the reason and the purpose" "$(sed -n 2p "$f" | cut -d, -f2-7),$(sed -n 2p "$f" | sed 's/.*,"0.2"/"0.2"/')" "OPEN,2026-11-18T11:06Z,chat-1,$A,shop,2,\"0.2\",\"0.3\",\"prove that test_vat can fail\",\"test_vat must fail\",\"\""
  x="$(printf '%s\n' "$out" | sed -n 's/^FAULT_COPY //p')"; eq "the fault is in a copy inside the records" "$(sed -n 2p "$x") ${x#"$pd"/}" "    return x * 0.3 faults/$id/tax.py"; eq "the original stays as it was" "$(sed -n 2p "$S/src/tax.py")" "    return x * 0.2"
  has "the index of a new chat shows the open fault" "$(c index shop)" "FAULT_OPEN shop: $id."; has "show gives the line and the copy" "$(c fault shop show)" "src/tax.py line 2: \"0.2\" -> \"0.3\". Copy: $x"
  out="$(c task shop done --holder $A 2>&1)"; eq "a task does not end while a fault is open" "$? $(printf '%s' "$out" | grep -c "FAULTS_OPEN: $id")" "2 1"
  has "after a restart of the workspace, the chat hears of the open fault" "$(c task shop next "go on with the tests now" --holder $A --boot aaaa1111 >/dev/null; c task shop next "go on with the tests now" --holder $A --boot bbbb2222)" "FAULT_OPEN shop: $id."
  c ticket shop 20261124-1001-j --goal g --scope src --done d --issuer m >/dev/null; d="$pd/jobs/20261124-1001-j"; mkdir -p "$d/files/src"; cp "$x" "$d/files/src/tax.py"; echo "MODIFY $(h "$S/src/tax.py") $(h "$x") src/tax.py" > "$d/CHANGES.txt"; echo "# P" > "$d/PROPOSAL.md"; echo d > "$d/changes.patch"
  out="$(c seal shop 20261124-1001-j 0 2>&1)"; eq "a job with the faulty copy gets no seal" "$? $(printf '%s' "$out" | grep -c "holds the deliberate fault $id")" "2 1"
  cp "$S/src/tax.py" "$SIM/good"; cp "$x" "$S/src/tax.py"; out="$(c fault shop done "$S" "$id" "test_vat failed" --holder $A --chat chat-1 2>&1)"; eq "done stops when the fault is in the original" "$? $(printf '%s' "$out" | grep -c FAULT_IN_ORIGINAL)" "2 1"; cp "$SIM/good" "$S/src/tax.py"
  out="$(c fault shop done "$S" "$id" "test_vat failed, as it must" --holder $A --chat chat-2 2>&1)"; eq "done takes the faulty copy away and records the result" "$out $(test -e "$x" && echo there || echo gone) $(tail -n 1 "$f" | cut -d, -f1-5,7) $(tail -n 1 "$f" | sed 's/.*,"/"/')" "FAULT_REMOVED $id gone $id,REMOVED,2026-11-18T11:06Z,chat-2,$A,2 \"test_vat failed, as it must\""
  eq "with no open fault, show says so, and --all has the history" "$(c fault shop show) $(c fault shop show --all | grep -c "^FAULT $id ")" "NO_FAULTS_OPEN: each deliberate fault on record was removed 2"; lacks "the index is quiet again" "$(c index shop)" "FAULT_OPEN"
  has "a removed fault that comes back is named before the seal" "$(c seal shop 20261124-1001-j 0 2>&1)" "is the same text as the copy with the deliberate fault $id"
  n="$(wc -l < "$f")"; bads(){ local nm="$1"; shift; out="$(fa "$@")"; eq "$nm" "$? $(printf '%s' "$out" | grep -c 'Nothing was recorded') $(wc -l < "$f")" "2 1 $n"; }
  bads "a text in more than one line of the file needs --line" src/tax.py --from "return x" --to "return 0" "${W[@]}"; bads "a text that is not in the file is refused" src/tax.py --from "nope" --to "x" "${W[@]}"; bads "a wrong line is refused" src/tax.py --from "0.2" --to "0.3" --line 5 "${W[@]}"
  bads "a fault needs a purpose" src/tax.py --from "0.2" --to "0.3" --why w; bads "a fault needs a reason" src/tax.py --from "0.2" --to "0.3" --purpose p; bads "a copy inside the project is refused" src/tax.py --from "0.2" --to "0.3" --copy "$S/src/copy.py" "${W[@]}"; bads "a file outside the project is refused" ../../IMPORTANT.txt --from do --to x "${W[@]}"
  bads "two equal texts are no fault" src/tax.py --from "0.2" --to "0.2" "${W[@]}"; bads "a described fault needs its line" src/tax.py --change "drops the check" "${W[@]}"; bads "a line after the end of the file is refused" src/tax.py --change "drops the check" --line 99 "${W[@]}"; echo k > "$S/.env"; bads "a protected file gets no copy with a fault" .env --from k --to l "${W[@]}"
  out="$(CLAUDE_CODE_SESSION_ID= DD_ROOT="$ROOT" bash "$DDCTL" fault shop add "$S" src/tax.py --from 0.2 --to 0.3 "${W[@]}" --holder $A 2>&1)"; eq "a fault needs the id of the chat" "$? $(printf '%s' "$out" | grep -c 'needs --chat ID')" "2 1"
  DD_CRASH_AT=fault:after-record fa src/tax.py --from "0.2" --to "0.4" "${W[@]}" >/dev/null 2>&1; eq "a stop right after the record leaves a record and no fault" "$(tail -n 1 "$f" | cut -d, -f2) $(find "$pd/faults" -type f ! -name "FAULTS-*" | wc -l | tr -d ' ')" "OPEN 0"; id="$(tail -n 1 "$f" | cut -d, -f1)"; c fault shop done "$S" "$id" "never made" --holder $A --chat chat-1 >/dev/null
  chmod 444 "$f"; if [ "$(id -u)" != 0 ]; then fa src/tax.py --from "0.2" --to "0.4" "${W[@]}" >/dev/null 2>&1; fi; eq "with no record there is no fault" "$(find "$pd/faults" -type f ! -name "FAULTS-*" | wc -l | tr -d ' ')" 0; chmod 644 "$f"
  out="$(fa src/tax.py --from "return x" --to '=HYPERLINK("http://x","y")' --line 5 --why 'a "quote", and a comma' --purpose p)"; x="$(printf '%s\n' "$out" | sed -n 's/^FAULT_COPY //p')"; eq "a cell that starts with = cannot run as a formula, and quotes stay whole" "$(tail -n 1 "$f" | sed 's/.*,"return x",//')" "\"'=HYPERLINK(\"\"http://x\"\",\"\"y\"\")\",\"a \"\"quote\"\", and a comma\",\"p\",\"\""; eq "the copy has the exact text" "$(sed -n 5p "$x")" '    =HYPERLINK("http://x","y")'
  cat > "$SIM/x.py" <<'PY'
import zipfile,sys,re,html
z=zipfile.ZipFile(sys.argv[1]); assert z.testzip() is None
t=z.read('xl/worksheets/sheet1.xml').decode('utf-8'); import xml.dom.minidom as d
for n in z.namelist(): d.parseString(z.read(n))
R=[[html.unescape(c) for c in re.findall(r'<t xml:space="preserve">(.*?)</t>',r)] for r in re.findall(r'<row>(.*?)</row>',t)]
print(len(R),sorted(set(map(len,R))),'|'.join(R[-1][11:15]))
PY
  eq "the spreadsheet is a real .xlsx file with 16 cells in each row, and each text is whole" "$(python3 "$SIM/x.py" "$pd/faults/FAULTS-$A.xlsx")" "$(wc -l < "$f" | tr -d ' ') [16] return x|=HYPERLINK(\"http://x\",\"y\")|a \"quote\", and a comma|p"
  has "the first fault makes the spreadsheet of the chat, and the next one finds it" "$(c fault shop add "$S" src/tax.py --from 0.2 --to 0.6 "${W[@]}" --holder w7 --chat chat-7; c fault shop add "$S" src/tax.py --from 0.2 --to 0.7 "${W[@]}" --holder w7 --chat chat-7)" "(spreadsheet found: $pd/faults/FAULTS-w7.xlsx)"
  eq "a worker chat does not write the spreadsheet of all chats" "$(c fault shop merge --holder w7 >/dev/null 2>&1; echo $?) $(python3 "$SIM/x.py" "$pd/FAULTS.xlsx" | grep -c w7)" "2 0"; x="$(cat "$pd"/faults/FAULTS-*.csv | wc -l | tr -d ' ')"
  has "the main chat puts the spreadsheets of all chats into one" "$(c fault shop merge --holder $A)" "FAULTS_MERGED: the records of 2 chats are in $pd/FAULTS.xlsx"; eq "it has the rows of each chat, with one line of names" "$(python3 "$SIM/x.py" "$pd/FAULTS.xlsx" | cut -d' ' -f1,2)" "$((x-1)) [16]"
  id="$(sed -n '2p' "$pd/faults/FAULTS-w7.csv" | cut -d, -f1)"; c fault shop done "$S" "$id" "the main chat took it away" --holder $A --chat chat-1 >/dev/null; lacks "the main chat can remove the fault of another chat" "$(c fault shop show)" "FAULT $id "; id="$(sed -n '3p' "$pd/faults/FAULTS-w7.csv" | cut -d, -f1)"; c fault shop done "$S" "$id" x --holder w7 --chat chat-7 >/dev/null
  check "a spreadsheet reads 16 cells in each row" python3 -c 'import csv,sys; r=list(csv.reader(open(sys.argv[1],encoding="utf-8-sig"))); sys.exit(0 if len(r)>4 and all(len(x)==16 for x in r) and r[0][0]=="id" else 1)' "$f"
  mkdir -p "$SIM/work"; out="$(fa src/tax.py --from "0.2" --to "0.5" --copy "$SIM/work/tax.py" "${W[@]}")"; id="$(tail -n 1 "$f" | cut -d, -f1)"; eq "with --copy, ddctl only records, and it writes nothing there" "$(printf '%s' "$out" | grep -c "Now make the change in $SIM/work/tax.py, and nowhere else") $(ls "$SIM/work" | wc -l | tr -d ' ')" "1 0"
  sed 's/0.2/0.5/' "$S/src/tax.py" > "$SIM/work/tax.py"; out="$(c fault shop done "$S" "$id" x --holder $A --chat chat-1 2>&1)"; eq "done stops while that copy still has the fault" "$?" 2; rm -f "$SIM/work/tax.py"; has "and it goes on when the copy is gone" "$(c fault shop done "$S" "$id" x --holder $A --chat chat-1)" "FAULT_REMOVED $id"
  out="$(c fault - add - app.py --line 3 --change "drops the check" --copy cloud:/w/app.py "${W[@]}" --holder $A --chat chat-1)"; has "work with no project has its own record" "$(cat "$ROOT/faults/FAULTS-$A.csv")" "\"app.py\",\"cloud:/w/app.py\",\"(described)\",\"drops the check\""; has "a list of faults is one row that names the list" "$(c fault - add - faults.txt --list 40 --copy cloud:/w "${W[@]}" --holder $A --chat chat-1; tail -n 1 "$ROOT/faults/FAULTS-$A.csv")" "\"40 faults: this file lists each one"
  c fault - add - app.py --change x --copy cloud:/w "${W[@]}" --holder $A --chat chat-1 >/dev/null 2>&1; eq "with no project folder, a fault needs its line" "$?" 2; c fault - add - app.py --line 3 --change x "${W[@]}" --holder $A --chat chat-1 >/dev/null 2>&1; eq "and the place of the copy" "$?" 2
  echo " part 3b: in a team, only the main chat touches the project folder"
  sec
  reset_world; export DD_NOW=$T0; S="$HOMEX/code/shop"; mkdir -p "$S/src"; echo one > "$S/src/a.txt"; echo k > "$S/.env"; pd="$ROOT/projects/shop"; c init shop "$S" >/dev/null; c task shop start linked-m 60 "big work" >/dev/null; c ticket shop 20261124-1001-j --goal g --scope other.txt --done d --issuer linked-m --est 30 >/dev/null; c ticket shop 20261124-1002-k --goal g --scope third.txt --done d --issuer linked-m --est 30 >/dev/null
  c team shop need none "nothing" --holder linked-m >/dev/null; c team shop start --asked "use a team" --chats 2 --judge go "small" --minutes 60 --holder linked-m >/dev/null 2>&1; c team shop join --holder linked-w >/dev/null 2>&1; x="$pd/team/chats/linked-w/work"
  has "a worker chat gets a copy in its own folder" "$(c team shop get "$S" src/a.txt --holder linked-w 2>&1)" "COPIED src/a.txt"; eq "the copy is the same" "$(cat "$x/src/a.txt")" one; echo two > "$x/src/a.txt"; echo new > "$x/n.txt"
  out="$(c team shop put src/a.txt src/a.txt "the new text" --holder linked-w 2>&1)"; j="$(printf '%s' "$out" | sed -n 's/^REQUEST \([^:]*\): the main chat (linked-m).*/\1/p')"; eq "a request does not change the project" "$(test -n "$j" && echo asked) $(cat "$S/src/a.txt")" "asked one"
  has "the main chat sees the request" "$(c team shop wait --seconds 1 --holder linked-m 2>&1)" "JOB $j SUBMITTED"; has "the request says why" "$(cat "$pd/jobs/$j/PROPOSAL.md")" "Why: the new text"
  out="$(c team shop put n.txt src/a.txt "other text" --holder linked-w 2>&1)"; eq "a second request for the same file waits for the first one (exit 4)" "$? $(printf '%s' "$out" | grep -c 'FILE_BUSY src/a.txt')" "4 1"
  c apply shop "$j" "$S" --holder linked-w >/dev/null 2>&1; eq "a worker chat cannot apply its own request" "$? $(cat "$S/src/a.txt")" "4 one"; echo b > "$S/src/b.txt"; out="$(c keep "$S" src/b.txt --note x --holder linked-w 2>&1)"; eq "a worker chat cannot edit the project by itself" "$?" 4
  c prefs set linked_apply auto >/dev/null; c apply shop "$j" "$S" --holder linked-m >/dev/null 2>&1; out="$(c team shop get "$S" src/a.txt --holder linked-w 2>&1)"; eq "while the main chat writes, nobody gets a copy (exit 4)" "$? $(printf '%s' "$out" | grep -c PROJECT_BUSY)" "4 1"; c finish shop "$j" 0 APPLIED --holder linked-m >/dev/null 2>&1; eq "the main chat puts the file into the project" "$(cat "$S/src/a.txt")" two
  has "a new file is a request too" "$(c team shop put n.txt docs/n.txt "a note" --holder linked-w 2>&1; cat "$pd"/jobs/*-put-linked-w-2/CHANGES.txt 2>/dev/null || cat "$pd"/jobs/*-put-linked-w-*/CHANGES.txt)" "NEW - $(h "$x/n.txt") docs/n.txt"
  for n in "../../x" "/etc/passwd" ".env"; do id="$(ls "$pd/jobs" | wc -l)"; c team shop put n.txt "$n" "why" --holder linked-w >/dev/null 2>&1; eq "a request for $n is refused" "$? $(ls "$pd/jobs" | wc -l)" "2 $id"; done; c team shop put ../../../../TASK t.txt "why" --holder linked-w >/dev/null 2>&1; eq "a request takes files only from the folder of the chat" "$?" 2; c team shop put n.txt t.txt " " --holder linked-w >/dev/null 2>&1; eq "a request needs a reason" "$?" 2
  ln -s "$HOMEX/IMPORTANT.txt" "$S/l.txt"; c team shop get "$S" l.txt --holder linked-w >/dev/null 2>&1; eq "a copy comes only from the project" "$? $(test -e "$x/l.txt" && echo there || echo none)" "2 none"; rm -f "$S/l.txt"; has "a protected file gives no copy" "$(c team shop get "$S" .env --holder linked-w 2>&1; ls "$x/.env" 2>&1)" "NOT_KEPT .env"; mkdir -p "$pd/team/chats/linked-z/work"; echo z > "$pd/team/chats/linked-z/work/n.txt"; c team shop put n.txt t.txt "why" --holder linked-z >/dev/null 2>&1; eq "a chat outside the team sends no request" "$?" 2
  echo three > "$S/src/a.txt"; echo mine > "$x/src/a.txt"; j="$(c team shop put src/a.txt src/a.txt "again" --holder linked-w 2>&1 | sed -n 's/^REQUEST \([^:]*\):.*/\1/p')"; c apply shop "$j" "$S" --holder linked-m >/dev/null 2>&1; eq "a file that changed after the copy is not written over (exit 6)" "$? $(cat "$S/src/a.txt")" "6 three"
  echo " a team gets smaller when the rest of the plan needs fewer chats"
  sec
  reset_world; export DD_NOW=$T0; S="$HOMEX/code/shop"; mkdir -p "$S"; echo one > "$S/a.txt"; pd="$ROOT/projects/shop"; c init shop "$S" >/dev/null; c task shop start linked-m 170 "big work" >/dev/null
  for n in 1 2 3 4; do c ticket shop "20261124-100$n-p" --goal g --scope "p$n.txt" --done d --issuer linked-m --est 60 >/dev/null; done; c ticket shop 20261124-1005-q --goal g --scope q.txt --done d --issuer linked-m --est 60 --depends 20261124-1001-p --depends 20261124-1002-p --depends 20261124-1003-p --depends 20261124-1004-p >/dev/null
  tm(){ local w="$1"; shift; c team shop "$@" --holder "$w" 2>&1; }; tm linked-m need none "nothing" >/dev/null; tm linked-m start --asked "use a team" --chats 4 --judge go "clear" --minutes 170 >/dev/null; for n in 1 2 3 4; do tm "linked-$n" join >/dev/null; done
  fin(){ local d="$pd/jobs/20261124-100$1-p"; mkdir -p "$d/files"; echo x > "$d/files/p$1.txt"; echo "NEW - $(h "$d/files/p$1.txt") p$1.txt" > "$d/CHANGES.txt"; echo "# P" > "$d/PROPOSAL.md"; echo d > "$d/changes.patch"; c seal shop "20261124-100$1-p" 0 --holder "linked-$1" >/dev/null 2>&1; c prefs set linked_apply auto >/dev/null; c apply shop "20261124-100$1-p" "$S" --holder linked-m >/dev/null 2>&1; c finish shop "20261124-100$1-p" 0 APPLIED --holder linked-m >/dev/null 2>&1; }
  for n in 1 2 3 4; do c claim shop "20261124-100$n-p" "linked-$n" 60 >/dev/null; done; lacks "while 4 jobs run at the same time, 4 chats are not too many" "$(tm linked-m wait --seconds 1)" "TEAM_SIZE"
  tm linked-m dismiss linked-1 "x" >/dev/null; eq "a chat that works on a job is not closed" "$? $(tm linked-m show | grep -c linked-1)" "2 $(tm linked-m show | grep -c linked-1)"; for n in 1 2 3 4; do fin $n; done; eq "the 4 parts are in the project" "$(ls "$S" | tr '\n' ' ')" "a.txt p1.txt p2.txt p3.txt p4.txt "
  c claim shop 20261124-1005-q linked-3 60 >/dev/null; out="$(tm linked-m wait --seconds 1)"; has "when one job is left, the main chat hears that 3 chats are too many" "$out" "TEAM_SIZE: 4 chats are in the team, and the rest of the plan can use 1 at the same time, so 3 are too many: linked-1 linked-2 linked-4."; lacks "the same line comes one time" "$(tm linked-m wait --seconds 1)" "TEAM_SIZE"
  tm linked-2 dismiss linked-1 "x" >/dev/null; eq "only the main chat closes a chat" "$?" 2; has "the main chat closes an idle chat" "$(tm linked-m dismiss linked-1 "one part is left")" "TEAM_DISMISSED linked-1"; out="$(tm linked-1 wait --seconds 1)"; eq "that chat hears why, and it ends its turn (exit 7)" "$? $out" "7 TEAM_DISMISSED: one part is left. The rest of the plan needs fewer chats. End your turn"
  has "a closed chat can come back when the main chat wants it" "$(tm linked-1 join)" "TEAM JOINED linked-1"; eq "the click for the team stays the limit" "$(tm linked-5 join >/dev/null; echo $?)" 2
  for n in 6 7 8; do c ticket shop "20261124-100$n-r" --goal g --scope "r$n.txt" --done d --issuer linked-m --est 90 >/dev/null; done; for n in 1 2 4; do tm linked-m dismiss "linked-$n" "x" >/dev/null; done; c claim shop 20261124-1006-r linked-2 30 >/dev/null 2>&1; eq "a closed chat takes no job" "$?" 4; export DD_NOW=$((T0+500)); tm linked-m show >/dev/null; c step shop "look at the rest of the plan" --holder linked-m >/dev/null
  export DD_NOW=$((T0+700)); c step shop "look at the rest of the plan" --holder linked-m >/dev/null; has "when the plan grows, the main chat hears that more chats help" "$(tm linked-m wait --seconds 1)" "TEAM_SIZE: 1 chats are in the team, and the rest of the plan can use 4: 3 more"
  echo " a free chat gets the work that fits it first (2.2.1)"
  sec
  reset_world; export DD_NOW=$T0; S="$HOMEX/code/shop"; mkdir -p "$S/src" "$S/docs"; echo one > "$S/a.txt"; pd="$ROOT/projects/shop"; c init shop "$S" >/dev/null; c task shop start linked-m 170 "big work" >/dev/null; c prefs set linked_apply auto >/dev/null
  tm(){ local w="$1"; shift; c team shop "$@" --holder "$w" 2>&1; }; job(){ c ticket shop "20261124-10$1" --goal g --scope "$2" --done d --issuer linked-m --est 60 >/dev/null; }
  did(){ local d="$pd/jobs/20261124-10$1"; c claim shop "20261124-10$1" "$2" 60 >/dev/null; mkdir -p "$d/files/${3%/*}"; echo x > "$d/files/$3"; echo "NEW - $(h "$d/files/$3") $3" > "$d/CHANGES.txt"; echo "# P" > "$d/PROPOSAL.md"; echo d > "$d/changes.patch"; c seal shop "20261124-10$1" 0 --holder "$2" >/dev/null 2>&1; c apply shop "20261124-10$1" "$S" --holder linked-m >/dev/null 2>&1; c finish shop "20261124-10$1" 0 APPLIED --holder linked-m >/dev/null 2>&1; }
  for n in 01-a:src/a.txt 02-b:docs/b.txt 03-c:lib/c.txt 04-d:web/d.txt; do job "${n%%:*}" "${n#*:}"; done; tm linked-m need none "nothing" >/dev/null; tm linked-m start --asked "use a team" --chats 4 --judge go "clear" --minutes 170 >/dev/null; for n in 1 2 3 4; do tm "linked-$n" join >/dev/null; done
  did 01-a linked-1 src/a.txt; did 02-b linked-2 docs/b.txt; did 03-c linked-3.helper lib/c.txt; for n in "05-e:web/e.txt, docs/e.txt" "06-f:src/f.txt" "07-g:lib" "08-h:notes.txt"; do job "${n%%:*}" "${n#*:}"; done
  out="$(tm linked-1 wait --seconds 1)"; eq "a free chat gets the job in the folder of its last work first" "$(printf '%s\n' "$out" | head -n 1)" "JOB_READY 20261124-1006-f OPEN (near your last work: src/)"
  eq "it still sees each other job" "$(printf '%s\n' "$out" | grep -c '^JOB_READY')" 5; eq "only the jobs near its own work have the word near" "$(printf '%s\n' "$out" | grep -c 'near your last work')" 1
  eq "each path of a job counts, not only the first one" "$(tm linked-2 wait --seconds 1 | head -n 1)" "JOB_READY 20261124-1005-e OPEN (near your last work: docs/)"
  eq "the work of its helper counts, and a job that names the folder too" "$(tm linked-3 wait --seconds 1 | head -n 1)" "JOB_READY 20261124-1007-g OPEN (near your last work: lib)"
  lacks "a chat with no work of its own gets no such word" "$(tm linked-4 wait --seconds 1)" "near your last work"
  c claim shop 20261124-1004-d linked-4 60 >/dev/null; c yield shop 20261124-1004-d "go on" --holder linked-4 >/dev/null; lacks "a job that it gave back is no work that it knows" "$(tm linked-4 wait --seconds 1)" "near your last work"
  for n in 04-d:linked-4:web/d.txt 05-e:linked-2:docs/e.txt 06-f:linked-1:src/f.txt 07-g:linked-3:lib/g.txt; do id="${n#*:}"; did "${n%%:*}" "${id%%:*}" "${id#*:}"; done
  out="$(tm linked-m wait --seconds 1)"; has "before it closes a chat, the main chat hears that it can give it other work" "$out" "Give them other work first: a ticket for the next part, or for a new wish of the user"
  c ticket shop 20261124-1010-k --goal "Write the prices page" --scope "web/k.txt" --done d --issuer linked-m >/dev/null; out="$(c claim shop 20261124-1010-k linked-4 60 2>&1)"; has "a worker chat with new work hears that its title must change" "$out" "NEW_WORK: this chat now does: Write the prices page (files: web/k.txt). Give the chat a title that says so, or tell the user in one message"
  lacks "a claim of the same job again asks for no new title" "$(c claim shop 20261124-1010-k linked-4 60 2>&1)" "NEW_WORK"; c ticket shop 20261124-1011-l --goal g --scope l.txt --done d --issuer linked-m >/dev/null; lacks "the main chat gets no such line: the user named its work" "$(c claim shop 20261124-1011-l linked-m 60 2>&1)" "NEW_WORK"
  c ticket shop 20261124-1012-m --goal g --scope m.txt --done d --issuer linked-m >/dev/null; lacks "a helper of a chat has no title" "$(c claim shop 20261124-1012-m linked-4.helper 60 2>&1)" "NEW_WORK"
  job 09-i src/i.txt; eq "a new ticket reaches a free chat with no new start" "$(tm linked-1 wait --seconds 1 | head -n 1)" "JOB_READY 20261124-1009-i OPEN (near your last work: src/)"
  echo " only a main chat starts other chats (2.2.1)"
  sec
  reset_world; export DD_NOW=$T0; pd="$ROOT/projects/shop"; for n in shop blog; do mkdir -p "$HOMEX/code/$n"; echo one > "$HOMEX/code/$n/a.txt"; c init "$n" "$HOMEX/code/$n" >/dev/null; done; c prefs set test_sessions_max 3 >/dev/null
  c task shop start linked-m 170 "big work" >/dev/null; for n in 1 2 3 4; do c ticket shop "20261124-100$n-p" --goal g --scope "p$n.txt" --done d --issuer linked-m --est 60 >/dev/null; done; tm(){ local w="$1"; shift; c team shop "$@" --holder "$w" 2>&1; }
  tm linked-m need none "nothing" >/dev/null; tm linked-m start --asked "use a team" --chats 4 --judge go "clear" --minutes 100 >/dev/null; for n in 1 2 3; do tm "linked-$n" join >/dev/null; done
  try(){ c task blog start "$1" 170 "own idea" >/dev/null; c ticket blog "20261124-11$2-x" --goal g --scope "x$2.txt" --done d --issuer "$1" --est 60 >/dev/null; c team blog need none "nothing" --holder "$1" >/dev/null 2>&1
    MADE=""; for x in "team blog start --asked yes --chats 1 --judge go clear --minutes 60" "turbo blog on 2x --asked yes" "run blog start 5" "test-session blog probe"; do out="$(c $x --holder "$1" 2>&1)"; rc=$?; case "$rc:$out" in "4:ddctl: only a main chat starts other chats."*) MADE="$MADE no";; *) MADE="$MADE $rc";; esac; done; LAST="$out"; c task blog done --holder "$1" >/dev/null 2>&1; }
  try linked-1 01; eq "a worker chat starts no team, no Turbo Mode, no continuous run and no test session, also not in another project" "$MADE" " no no no no"; eq "and nothing of it is on record" "$(ls "$ROOT/projects/blog/team/TEAM" "$ROOT/projects/blog/RUN" "$ROOT/projects/blog/TEST-SESSIONS.log" 2>/dev/null | wc -l)" 0
  eq "it hears how to reach the main chat" "$LAST" "ddctl: only a main chat starts other chats. linked-1 is a worker chat of the team of project shop, so a test session is refused. Send the wish to the main chat: ddctl team shop say master \"TEXT\" --holder linked-1"
  try linked-1.helper 02; eq "a helper of a worker chat cannot do it either" "$MADE" " no no no no"; tm linked-2 leave >/dev/null; try linked-2 03; eq "a worker chat that left the team cannot do it while the team works" "$MADE" " no no no no"; tm linked-m dismiss linked-3 "x" >/dev/null; try linked-3 04; eq "and a worker chat that the main chat closed cannot" "$MADE" " no no no no"
  has "a chat that is in no team can" "$(c test-session blog probe --holder linked-9 2>&1)" "TEST_SESSION recorded for linked-9: 1 of 3"; has "the main chat can" "$(c test-session blog probe --holder linked-m 2>&1)" "TEST_SESSION recorded for linked-m: 1 of 3"
  export DD_NOW=$((T0+7000)); try linked-1 05; eq "after the team stopped, a worker chat still starts nothing" "$MADE" " no no no no"; has "it hears that it must end its turn" "$LAST" "That team stopped, so start nothing, and end your turn"
  export DD_NOW=$((T0+11000)); c task shop take linked-1 60 --new-prompt >/dev/null 2>&1; has "but the user can make it the main chat after a stop" "$(c test-session blog probe --holder linked-1 2>&1)" "TEST_SESSION recorded for linked-1: 1 of 3"
  tm linked-1 need none "nothing" >/dev/null; tm linked-1 start --asked "go on with a team" --chats 2 --judge go "clear" --minutes 40 >/dev/null; tm linked-3 join >/dev/null; has "and then it leads its own team like each main chat" "$(tm linked-1 show | head -n 1) $(c test-session blog probe --holder linked-1 2>&1)" "TEAM live master=linked-1"; has "a main chat that was a worker chat before can start other chats" "$(c test-session blog probe --holder linked-1 2>&1)" "TEST_SESSION recorded for linked-1: 3 of 3"
  c task shop "done" --holder linked-1 >/dev/null 2>&1; has "when the team ended, its name is free for a main chat" "$(c test-session blog probe --holder linked-3 2>&1)" "TEST_SESSION recorded for linked-3: 1 of 3"
  echo " a damaged record of a team gives no right (1.25.2)"
  sec
  reset_world; export DD_NOW=$T0; pd="$ROOT/projects/shop"; for n in shop blog; do mkdir -p "$HOMEX/code/$n"; echo one > "$HOMEX/code/$n/a.txt"; c init "$n" "$HOMEX/code/$n" >/dev/null; done; c prefs set test_sessions_max 9 >/dev/null; tm(){ local w="$1"; shift; c team shop "$@" --holder "$w" 2>&1; }
  c task shop start linked-m 170 "big work" >/dev/null; for n in 1 2 3 4; do c ticket shop "20261124-100$n-p" --goal g --scope "p$n.txt" --done d --issuer linked-m --est 60 >/dev/null; done; long="$(printf 'write the page with all prices of the shop and check each of them two times with the list %.0s' 1 2)"
  c ticket shop 20261124-1005-long --goal "$long" --scope "docs/one.txt" --done d --issuer linked-m --est 60 >/dev/null; c ticket shop 20261124-1006-esc --goal "$(printf 'a \033[31mred\007 title')" --scope "docs/two.txt" --done d --issuer linked-m --est 60 >/dev/null
  tm linked-m need none "nothing" >/dev/null; tm linked-m start --asked "use a team" --chats 4 --judge go "clear" --minutes 100 >/dev/null; for n in 1 2 3; do tm "linked-$n" join >/dev/null; done; jf="$pd/team/chats/linked-1/JOINED"; jg="$(cat "$jf")"; tg="$(cat "$pd/team/TEAM")"
  sess(){ out="$(c test-session blog probe --holder "$1" 2>&1)"; rc=$?; echo "$rc $out"; }; dam(){ printf "$1" > "$jf"; sess linked-1; }
  has "an empty record of a worker chat gives no right to start chats" "$(dam '')" "4 ddctl: only a main chat starts other chats"; has "a half-written one gives none" "$(dam 'J')" "4 ddctl: only a main chat"; has "a time that is no number gives none" "$(dam 'J NaN\n')" "4 ddctl: only a main chat"
  has "a time that was cut off gives none" "$(dam "J ${T0:0:5}")" "4 ddctl: only a main chat"; has "a number that is too long gives none" "$(dam 'J 99999999999999999999\n')" "4 ddctl: only a main chat"; has "a damaged line after a good one gives none" "$(dam "J 1000000001\n???\n")" "4 ddctl: only a main chat"; has "the refusal says that the record is damaged, and the way out" "$(dam 'J NaN\n')" "is damaged, so ddctl takes the careful answer. A main chat takes another name for --holder"
  has "a record with Windows line ends is not damaged" "$(dam "J $T0\r\n")" "Send the wish to the main chat"; has "a good record with no line end is not damaged" "$(dam "J $T0")" "Send the wish to the main chat"
  printf 'J %s\nD %s no work left' "$T0" "$T0" > "$jf"; has "a chat that the main chat closed stays closed when the line end is missing" "$(tm linked-1 leave)" "linked-1 is not in the team"
  printf 'J NaN\n' > "$jf"; out="$(tm linked-4 join)"; lacks "a damaged record of one chat gives no error of the shell when another chat joins" "$out" "integer"; has "that chat joins" "$out" "TEAM JOINED linked-4: chat 3 of 4, start 4 of 16"; printf '%s\n' "$jg" > "$jf"
  : > "$pd/team/TEAM"; has "with an empty TEAM file, a worker chat starts nothing" "$(sess linked-1)" "4 ddctl: only a main chat"; printf '%s\n' "$tg" | sed 's/^start [0-9]*/start 99999999999999999999/' > "$pd/team/TEAM"; has "with a start time that cannot be read, a worker chat starts nothing" "$(sess linked-1)" "4 ddctl: only a main chat"
  has "and such a team counts as stopped, for each chat" "$(tm linked-1 show | head -n 1)" "TEAM stopped"; has "a chat that never was in a team starts what it wants" "$(sess linked-9)" "0 TEST_SESSION recorded for linked-9: 1 of 9"; printf '%s\n' "$tg" > "$pd/team/TEAM"
  out="$(c claim shop 20261124-1005-long linked-1 60 2>&1)"; has "the line about new work shortens a long goal at a word, and says so" "$out" "two times with the list write the ... (files: docs/one.txt)"; out="$(c claim shop 20261124-1006-esc linked-2 60 2>&1)"; has "it has no control character" "$out" "NEW_WORK: this chat now does: a [31mred title (files"
  eq "a text with control characters goes into no record with them" "$(LC_ALL=C grep -l "$(printf '\033')" "$pd"/jobs/*/TICKET.md "$pd/LOG.md" "$pd/TASK" 2>/dev/null | wc -l)" 0
  echo " the index of a large project"
  sec
  reset_world; export DD_NOW=$T0; S="$HOMEX/code/big shop"; mkdir -p "$S/src" "$S/node_modules/x"; printf 'def handler(a):\n    return a\nclass Shop:\n' > "$S/src/a b.py"; printf 'x\n## Prices: all\r\n' > "$S/no.md"; echo 'function hidden() {' > "$S/node_modules/x/i.js"; printf 'def key_1():\n' > "$S/.env"; pd="$ROOT/projects/big-shop"
  head -c 1500000 /dev/zero > "$S/data.bin"; lacks "a project below 1.5 MB needs no index" "$(c begin "$S" $A "x" no.md 2>&1)" "MAP_DUE"; c task big-shop "done" --holder $A >/dev/null; c prefs set map_size 1KB >/dev/null; has "a smaller map_size counts at once" "$(c begin "$S" $A "x" no.md 2>&1)" "MAP_DUE"; c task big-shop "done" --holder $A >/dev/null; c prefs set map_size 1.5MB >/dev/null; c begin "$S" $A "x" no.md >/dev/null 2>&1; c task big-shop "done" --holder $A >/dev/null; head -c 100000 /dev/zero > "$S/more.bin"; lacks "the size is measured one time a day" "$(c begin "$S" $A "x" no.md 2>&1)" "MAP_DUE"; c task big-shop "done" --holder $A >/dev/null
  export DD_NOW=$((T0+90000)); has "above 1.5 MB, begin asks for the index" "$(c begin "$S" $A "x" no.md 2>&1)" "MAP_DUE: this project is larger than map_size (1.5MB). Make its index"; c task big-shop "done" --holder $A >/dev/null; c prefs set map_size off >/dev/null; lacks "with map_size off, it does not ask" "$(c begin "$S" $A "x" no.md 2>&1)" "MAP_DUE"; c task big-shop "done" --holder $A >/dev/null
  c prefs set map_size 1.5MB >/dev/null; eq "with no index, find says so" "$(c map big-shop --find x >/dev/null 2>&1; echo $?)" 2; out="$(c map big-shop "$S" 2>&1)"; has "map counts the files and the names" "$out" "MAP_READY: 5 files, 1.5 MB, 3 names with their lines"
  eq "find gives the file and the line of a function" "$(c map big-shop --find HANDLER)" "src/a b.py:1: def handler(a):"; eq "find gives a heading" "$(c map big-shop --find prices)" "no.md:2: ## Prices: all"; eq "installed packages are not in the index" "$(c map big-shop --find hidden)" "NOT_IN_THE_INDEX"; eq "a protected file is in the index with its name only" "$(c map big-shop --find key_1) $(c map big-shop --find .env)" "NOT_IN_THE_INDEX .env (13 bytes)"
  c task big-shop "done" --holder $A >/dev/null; lacks "with an index, begin does not ask again" "$(c begin "$S" $A "x" no.md 2>&1)" "MAP_DUE"; touch -d "@$T0" "$S/src/a b.py"; c map big-shop "$S" >/dev/null; printf 'def newer(a):\n' > "$S/src/a b.py"; touch -d "@$((T0+5))" "$S/src/a b.py"; c map big-shop "$S" >/dev/null; eq "a changed file is read again" "$(c map big-shop --find newer) $(c map big-shop --find handler)" "src/a b.py:1: def newer(a): NOT_IN_THE_INDEX"
  eq "a deleted file leaves the index" "$(rm "$S/no.md"; c map big-shop "$S" >/dev/null; c map big-shop --find prices)" "NOT_IN_THE_INDEX"; mkdir -p "$HOMEX/code/other shop"; echo o > "$HOMEX/code/other shop/o.txt"; c map big-shop "$HOMEX/code/other shop" >/dev/null 2>&1; eq "the index of a project takes no other folder (exit 3)" "$?" 3
  eq "sizes with a point: 1.5MB, 0.5 GB and 2.25kb" "$(c_bytes 1.5MB) $(c_bytes "0.5 GB") $(c_bytes 2.25kb)" "1572864 536870912 2304"; eq "a size that is too large or has two points gives the default" "$(c_bytes 40000000000GB) $(c_bytes 1.2.3MB) $(c_bytes 0.0MB)" "1073741824 1073741824 1073741824"
  echo " part 4: Turbo Mode"
  sec
  reset_world; export DD_NOW=$T0; S="$HOMEX/code/shop"; mkdir -p "$S/src"; echo a > "$S/src/a.txt"; pd="$ROOT/projects/shop"; c init shop "$S" >/dev/null; f="$ROOT/PREFERENCES.md"; x="$(h "$f")"
  tu(){ c turbo shop "$@" --holder $A 2>&1; }; on(){ local l="$1"; shift; tu on "$l" --asked "go turbo" "$@"; }
  out="$(tu show)"; has "show gives your limits" "$out" "YOUR LIMITS: 4 agents, 500000 tokens, 4 worker chats, 4 hours (mode: 0 agents at the same time)"; has "2x is two times your limits" "$out" "LEVEL 2x: 8 agents, 1000000 tokens, 8 worker chats, 8 hours"
  has "4x is four times your limits" "$out" "LEVEL 4x: 16 agents, 2000000 tokens, 16 worker chats, 16 hours"; has "full is the most that the app and the plugin permit" "$out" "$(grep -E '^LEVEL full: (64|32) agents, no token limit, 27 worker chats, 168 hours$' <<< "$out" | head -n 1 | grep . || echo MISSING)"
  out="$(on full)"; eq "Turbo needs a task" "$? $(printf '%s' "$out" | grep -c 'not active')" "2 1"; c task shop start $A 60 "big work" >/dev/null; out="$(on full)"; eq "with no plan, Turbo has no known gain, and nothing starts" "$? $(printf '%s' "$out" | grep -c TURBO_NO_GAIN) $(test -f "$ROOT/TURBO.ASK" && echo asked || echo no)" "2 1 no"
  c ticket shop 20261124-1001-a --goal g --scope a.txt --done d --issuer m --est 5 >/dev/null; out="$(on full)"; eq "a plan with one job gets no Turbo" "$? $(printf '%s' "$out" | grep -c '^NO_GAIN: the plan has at most 1 jobs')" "2 1"; has "the word of the user is stronger" "$(on 2x --anyway "I want it")" "TURBO_CONFIRM"
  for n in 2 3 4 5 6; do c ticket shop "20261124-100$n-p" --goal g --scope "p$n.txt" --done d --issuer m --est 30 >/dev/null; done; out="$(c turbo shop on full --holder $A 2>&1)"; eq "only the words of the user start Turbo" "$? $(printf '%s' "$out" | grep -c 'only the user starts Turbo')" "2 1"
  out="$(on full)"; rc=$?; code="$(printf '%s' "$out" | sed -n 's/.*--confirmed \([0-9a-f]*\)\. For.*/\1/p')"; has "the Turbo dialog says that only the user goes above 27 chats" "$out" "The levels stop at 27 worker chats (team_advised_chats), so that 2 more chats stay free for your other work. For more, type the number (29 at most)."; eq "the first call starts nothing and asks" "$rc $(printf '%s' "$out" | grep -c '^OPTION: ') $(test -f "$ROOT/TURBO" && echo on || echo off)" "2 4 off"; has "the question says how many jobs can run at the same time" "$out" "Gain: up to 6 jobs can run at the same time, and your settings start 0 agents"
  out="$(on 4x --confirmed "$code")"; eq "an answer in the first 3 seconds is no click" "$? $(test -f "$ROOT/TURBO" && echo on || echo off)" "2 off"; export DD_NOW=$((T0+10)); out="$(on 4x --confirmed 00000000)"; eq "a wrong code is refused" "$?" 2
  out="$(on 4x --confirmed "$code")"; has "after the click, the level of the click counts" "$out" "TURBO ON 4x for $A until 2026-11-19T03:06Z: 16 agents, 2000000 tokens, 16 worker chats, 16 hours"; has "it says how many agents the plan can use" "$out" "USE: 6 agents at most"
  has "workers gives the higher number" "$(c workers eco --holder $A)" "workers=16 mode=turbo 4x"; has "the token limit is higher" "$(c tokens shop show --holder $A)" "limit=2000000"; has "the hours are higher" "$(c run shop show)" "hours: 16 (prompt)"; has "another chat keeps the limits" "$(c workers eco --holder $B)" "workers=0 mode=eco"
  has "a complex job gets the larger model" "$(c model complex --holder $A)" "model=opus"; eq "the settings file stays as it is" "$(h "$f")" "$x"; has "the click is in the log" "$(cat "$pd/LOG.md")" "TURBO_ON 4x by $A, on a click of the user"; out="$(on full --confirmed "$code")"; eq "a click counts one time" "$?" 2
  has "show says that it is on" "$(tu show)" "TURBO ON: level 4x until 2026-11-19T03:06Z"; has "while Turbo is on, show still gives your own limits" "$(tu show)" "YOUR LIMITS: 4 agents, 500000 tokens"
  c task shop "done" --holder $A >/dev/null; has "Turbo ends with the task" "$(c workers eco --holder $A)" "workers=0 mode=eco"; c task shop start $A 60 "more" >/dev/null; code="$(on 2x | sed -n 's/.*--confirmed \([0-9a-f]*\)\. For.*/\1/p')"; export DD_NOW=$((T0+20))
  on 2x --confirmed "$code" --workers 7 --tokens none --chats 5 --hours 3 >/dev/null; has "own numbers of the user count" "$(c workers --holder $A)" "workers=7 mode=turbo 2x"; has "no token limit" "$(c tokens shop show --holder $A)" "limit=none"; has "off ends it at once" "$(tu off)" "TURBO OFF $A"; has "after off, the settings count again" "$(c workers --holder $A)" "workers=0 mode=eco"; eq "off with no Turbo says so" "$(tu off)" "TURBO OFF already"
  code="$(on full | sed -n 's/.*--confirmed \([0-9a-f]*\)\. For.*/\1/p')"; export DD_NOW=$((T0+24)); has "Turbo takes 29 chats when the user types the number" "$(on full --confirmed "$code" --chats 29)" "no token limit, 29 worker chats"; c team shop need none "all is clear" --holder $A >/dev/null
  out="$(c team shop start --asked "29 chats" --judge go "all is clear" --chats 29 --holder $A 2>&1)"; eq "with such a Turbo, 29 chats are inside your limits" "$(printf '%s' "$out" | grep -c '^TEAM_CONFIRM') $(printf '%s' "$out" | grep -c 'Your maximum is')" "1 0"; tu off >/dev/null
  code="$(on 2x | sed -n 's/.*--confirmed \([0-9a-f]*\)\. For.*/\1/p')"; export DD_NOW=$((T0+30)); on 2x --confirmed "$code" --hours 2 >/dev/null; export DD_NOW=$((T0+31+7200)); has "Turbo ends when its hours are over" "$(c workers --holder $A)" "workers=0 mode=eco"; export DD_NOW=$((T0+40)); c task shop pause "break" >/dev/null; has "a pause ends it" "$(c workers --holder $A)" "workers=0 mode=eco"; c task shop take $A 60 >/dev/null
  for n in "--workers 65" "--workers 0" "--workers -3" "--chats 30" "--hours 169" "--tokens 5" "--tokens x" "--hours 1.5"; do out="$(on 2x $n)"; eq "Turbo with $n is refused" "$? $(printf '%s' "$out" | grep -c TURBO_CONFIRM)" "2 0"; done; out="$(on 8x)"; eq "an unknown level is refused" "$? $(printf '%s' "$out" | grep -c TURBO_CONFIRM)" "2 0"
  printf 'on %s %s %s full max_workers=9999 turbo_chats=99 worker_token_limit=-1 max_prompt_hours=x a[$(touch${IFS}%s/HIT)]=1\n' "$((T0+40))" "$A" "$((T0+90000))" "$SIM" >> "$ROOT/TURBO"; has "a Turbo line that someone changed by hand goes above no fixed limit" "$(c workers --holder $A)" "workers=4 mode=turbo full"; check "and it runs nothing" test ! -e "$SIM/HIT"; tu off >/dev/null
  c prefs set enable_user_prompt_to_override_max_prompt_hours off >/dev/null; has "with that setting off, the hours stay at your maximum" "$(tu show)" "LEVEL full: $( [ "$(sed -n 's/^MemTotal: *\([0-9]*\) kB$/\1/p' /proc/meminfo)" -le 4300000 ] && echo 32 || echo 64) agents, no token limit, 27 worker chats, 4 hours"; c prefs set max_workers 8 >/dev/null; has "4x never goes above 27 chats" "$(tu show | grep '^LEVEL 4x')" "tokens, 27 worker chats"; c prefs set team_advised_chats 12 >/dev/null; has "Turbo stops at the number of your setting" "$(tu show | grep '^LEVEL full')" " 12 worker chats"; c prefs set team_advised_chats 27 >/dev/null; c prefs set max_workers 64 >/dev/null; has "with max_workers 64, your limit for chats is 27" "$(tu show | grep '^YOUR LIMITS')" "27 worker chats"; c prefs set max_workers 0 >/dev/null; has "with max_workers 0, 2x gives 2 chats" "$(tu show | grep '^LEVEL 2x')" " 2 worker chats"; c prefs set max_workers 4 >/dev/null
  c prefs set plan max5 >/dev/null; has "Full Turbo names the model Fable when the plan has it" "$(tu show)" "and the model Fable with no question"
  echo " part 5: two connected chats"
  sec
  reset_world; export DD_NOW=$T0; mkdir -p "$HOMEX/code/web" "$HOMEX/code/shop"; echo w > "$HOMEX/code/web/i.html"; echo s > "$HOMEX/code/shop/s.txt"; c init web "$HOMEX/code/web" >/dev/null; c init shop "$HOMEX/code/shop" >/dev/null; c task web start $B 60 "build the page" >/dev/null; c task web next "write i.html with the prices" --holder $B >/dev/null
  pa(){ c pair shop "$@" --holder $A 2>&1; }; pb(){ c pair web "$@" --holder $B 2>&1; }
  out="$(pa open)"; eq "only the words of the user open a connection" "$? $(test -d "$ROOT/pairs" && echo there || echo none)" "2 none"; out="$(pa open --asked "connect my chats")"; code="$(printf '%s' "$out" | sed -n 's/^PAIR_OPEN \([0-9a-f]\{6\}\): .*/\1/p')"; check "open gives a code of 6 characters" test -n "$code"
  pb join "$code" >/dev/null; eq "the second chat needs the words of the user too" "$?" 2; c pair shop join "$code" --asked x --holder $A >/dev/null 2>&1; eq "a chat does not connect to itself" "$?" 2; pb share "$code" "hello" >/dev/null; eq "a chat that did not join cannot write" "$?" 2
  out="$(pb join "$code" --asked "connect")"; has "after the join, the second chat knows the first one" "$out" "OTHER CHAT: $A, project shop"; has "the first chat knows the task and the next step of the second one" "$(pa show "$code")" "ITS TASK: build the page | next: write i.html with the prices"
  has "a text goes on the board" "$(pa share "$code" "VAT is 20 percent" --kind memory)" "SHARED 1 (memory) with $B"; has "the other chat hears of it at its next step" "$(c step web "write the footer of the page" --holder $B)" "PAIR $code: 1 new from the connected chat: ddctl pair web inbox $code --holder $B"
  eq "it reads the text one time" "$(pb inbox "$code") / $(pb inbox "$code")" "1 from $A (memory, 2026-11-18T11:06Z): VAT is 20 percent / NO_MESSAGES"; eq "a chat does not get its own texts" "$(pa inbox "$code")" "NO_MESSAGES"; pb share "$code" "Which currency?" --kind question >/dev/null; has "wait gives a new text at once" "$(pa wait "$code" --seconds 5)" "2 from $B (question"
  eq "the board has both texts" "$(pa board "$code" | wc -l | tr -d ' ')" 2; c pair shop board "$code" --holder linked-x >/dev/null 2>&1; eq "a third chat cannot read the board" "$?" 2; c pair web join "$code" --asked x --holder linked-x >/dev/null 2>&1; eq "a third chat cannot join" "$?" 2
  pa share "$code" "$(printf 'k%.0s' {1..501})" >/dev/null; eq "a text of more than 500 characters is refused" "$?" 2; pa share "$code" "AKIA""ABCDEFGHIJKLMNOP" >/dev/null; eq "a key does not go on the board" "$?" 2; pa share "$code" "  " >/dev/null; eq "an empty text is refused" "$?" 2
  has "a new chat can take the place of one that stopped" "$(c pair web join "$code" --asked "go on" --instead-of $B --holder linked-n 2>&1)" "PAIR_JOINED $code"; pb inbox "$code" >/dev/null; eq "the chat that was replaced is out" "$?" 2; has "the new chat reads what the old one did not know was there" "$(c pair web inbox "$code" --holder linked-n)" "1 from $A"
  has "the connection does not open the files of the other project" "$(c link shop get web "$HOMEX/code/web" i.html --holder $A 2>&1)" "does not allow project shop to read"; has "end ends it for both" "$(pa end "$code")" "PAIR_ENDED $code"; c pair web inbox "$code" --holder linked-n >/dev/null 2>&1; eq "after the end, no chat reads the board" "$?" 2; eq "and this chat is not connected any more" "$(pa show)" "PAIR none: this chat is not connected"
  code="$(pa open --asked x --days 2 | sed -n 's/^PAIR_OPEN \([0-9a-f]\{6\}\): .*/\1/p')"; export DD_NOW=$((T0+3700)); out="$(pb join "$code" --asked x)"; eq "a code older than 60 minutes does not connect" "$? $(printf '%s' "$out" | grep -c 'older than 60 minutes')" "2 1"; export DD_NOW=$((T0+3600)); pb join "$code" --asked x >/dev/null; export DD_NOW=$((T0+2*86400)); pb share "$code" "late" >/dev/null; eq "a connection ends by itself after its days" "$?" 2
  for x in "../../x" "ABCDEF" "12345" "" "zzzzzz"; do pa inbox "$x" >/dev/null; eq "the code '$x' is refused" "$?" 2; done; for x in 0 31 -1 x 1e3; do pa open --asked y --days "$x" >/dev/null; eq "a connection of '$x' days is refused" "$?" 2; done
  unset DD_NOW; eq "nothing outside the root and project changed in phase 25" "$(rm -rf "$HOMEX/code/web" "$HOMEX/code/shop"; outside_hash)" "$OUT0"
}
phase26(){
  echo "PHASE 26: whole folders, a look before the undo, and one point for each request (ddctl 1.26.0)"
  local A=20261124-1000-a out pd n s t P f
  ed(){ printf '%s\n' "$2" > "$P/$1"; touch -d "@$3" "$P/$1"; }     # ed FILE TEXT EPOCH: an edit at that time
  k(){ DD_NOW="$1" c keep "$P" "${@:2}" 2>&1; }                       # k EPOCH ...
  u(){ c undo "$P" "$@" 2>&1; }
  th(){ dir_hash "$P"; }; pts(){ ls "$pd/snapshots" 2>/dev/null | wc -l | tr -d ' '; }
  world(){ reset_world; P="$HOMEX/code/site"; pd="$ROOT/projects/site"; export DD_NOW=$((T0+5000)); mkdir -p "$P/src/deep" "$P/pics" "$P/node_modules/x" "$P/.git"
    printf 'a\nb\nc\n' > "$P/src/a.txt"; printf 'one\n' > "$P/src/deep/it's a b.txt"; printf '\303\244\n' > "$P/pics/$(printf 'b\303\244r').txt"; printf '#!/bin/sh\n' > "$P/run.sh"; chmod 755 "$P/run.sh"
    printf 'home\n' > "$P/index.html"; echo KEY > "$P/.env"; echo p > "$P/node_modules/x/i.js"; echo g > "$P/.git/HEAD"; ln -s index.html "$P/link.html"; }
  local W="$SIM/winbin" G="$SIM/gitbin" S0 HP GP w; HP="$(command -v sha256sum)"; GP="$(command -v git)"
  worldb(){ world; mkdir -p "$W" "$G"; : > "$SIM/calls"; printf '#!/bin/sh\necho h >> "%s"\nexec "%s" -b "$@"\n' "$SIM/calls" "$HP" > "$W/sha256sum"; printf '#!/bin/sh\necho g >> "%s"\nexec "%s" "$@"\n' "$SIM/calls" "$GP" > "$G/git"; chmod 755 "$W/sha256sum" "$G/git"; }   # each new world deletes the stand-ins of the one before
  calls(){ grep -c "$1" "$SIM/calls" || :; }
  echo " part 1: keep --all"
  sec
  world; t="$(th)"; out="$(k $((T0+100)) --all --note "run the generator")"; s="$(printf '%s\n' "$out" | sed -n 's/^KEPT \([^ ]*\) .*/\1/p')"
  eq "keep --all copies each file of the project" "$(cd "$pd/snapshots/$s/files" && find . -type f | LC_ALL=C sort | while IFS= read -r f; do cmp -s "$f" "$P/$f" && printf '%s|' "${f#./}"; done)" "$(printf 'index.html|pics/b\303\244r.txt|run.sh|src/a.txt|src/deep/it'"'"'s a b.txt|')"
  has "it counts the files and names the project" "$out" "files=5 project=site"; eq "it changes no file of the project" "$(th)" "$t"
  has "it says which names have no undo, and that the user must know" "$out" "NOT_KEPT 4 names, so an undo cannot bring them back. Tell the user: "
  eq "each of these names is in that line" "$(printf '%s\n' "$out" | sed -n 's/^NOT_KEPT.*user: //p' | sed 's/, /\n/g' | LC_ALL=C sort | tr '\n' ' ')" ".env .git/ link.html node_modules/ "
  check "the copy keeps the right to run a file" test -x "$pd/snapshots/$s/files/run.sh"; has "the list of changes names it" "$(u --list)" "keep files=5 the whole folder: run the generator"
  out="$(k $((T0+200)) --all src "$P/pics/" --note x)"; has "keep --all takes the names of folders" "$out" "files=3 project=site"; has "the list names these folders" "$(u --list)" "keep files=3 folders src pics: x"
  n="$(pts)"; out="$(k $((T0+300)) --all ../..)"; eq "a folder outside the project is refused" "$? $(pts) $(printf '%s' "$out" | grep -c 'unsafe path')" "2 $n 1"
  out="$(k $((T0+300)) --all src nothere)"; eq "a folder that is not there is refused" "$? $(pts) $(printf '%s' "$out" | grep -c 'nothere is not there')" "2 $n 1"
  mkdir "$P/empty"; out="$(k $((T0+300)) --all empty)"; eq "a folder with no file is refused" "$? $(pts) $(printf '%s' "$out" | grep -c 'no file to save')" "2 $n 1"
  out="$(k $((T0+300)) --all --for abc)"; eq "--all and --for do not go together" "$? $(pts)" "2 $n"
  echo " part 2: the limits of keep --all"
  sec
  world; mkdir "$P/many"; for n in $(seq 295); do echo "$n" > "$P/many/$n.txt"; done; has "300 files are not too many" "$(k $((T0+100)) --all)" "files=300 project=site"; n="$(pts)"
  echo x > "$P/many/x.txt"; out="$(k $((T0+200)) --all)"; eq "301 files are too many, and nothing is saved" "$? $(pts)" "2 $n"; has "the message says what to do" "$out" "tell the user before the command that it has no undo"; has "it gives the limits" "$out" "TOO_LARGE: . has more than 300 files, and keep --all takes at most 300 files and 30 MB"
  has "a smaller folder of the same project goes" "$(k $((T0+300)) --all src)" "files=2 project=site"
  world; head -c 31400000 /dev/zero > "$P/big.bin"; has "30 MB are not too much" "$(k $((T0+100)) --all)" "files=6 project=site"; n="$(pts)"; head -c 31457280 /dev/zero > "$P/big.bin"; out="$(k $((T0+200)) --all)"; eq "more than 30 MB are too much, and nothing is saved" "$? $(pts) $(printf '%s' "$out" | grep -c 'TOO_LARGE: . has 30.0 MB')" "2 $n 1"
  echo " part 3: a file that another chat has, a file that changes during the save"
  sec
  world; c init site "$P" >/dev/null; c ticket site "$A" --goal g --scope "src/a.txt" --done d --issuer m >/dev/null; DD_NOW=$((T0+4990)) c claim site "$A" linked-9 60 >/dev/null; out="$(k $((T0+5000)) --all)"; eq "keep --all stops when another chat has one of the files (exit 4)" "$? $(pts) $(printf '%s' "$out" | grep -c 'FILE_BUSY src/a.txt')" "4 0 1"
  world; mkdir -p "$SIM/bin26"; printf '#!/bin/sh\n%s "$@"; r=$?; echo late >> "%s"; exit $r\n' "$(command -v cp)" "$P/index.html" > "$SIM/bin26/cp"; chmod 755 "$SIM/bin26/cp"; out="$(PATH="$SIM/bin26:$PATH" k $((T0+100)) --all)"
  eq "a file that changes during the save stops it" "$? $(printf '%s' "$out" | grep -c 'a copy is not the same as its file')" "2 1"; eq "and nothing counts as saved" "$(u --list)" ""
  echo " part 4: the undo of a whole folder"
  sec
  world; t="$(th)"; k $((T0+100)) --all --note "run the generator" >/dev/null; ed src/a.txt "made new" $((T0+110)); rm -r "$P/src/deep"; ed new.txt "from the command" $((T0+110)); mkdir "$P/out"; ed "out/two, three.txt" "from the command too" $((T0+110)); ed node_modules/x/new.js "pack" $((T0+110)); ed .env.local "KEY2" $((T0+110)); n="$(th)"; s="$(pts)"
  out="$(u)"; eq "undo of a whole folder asks first (exit 5), and changes nothing" "$? $(th) $(pts)" "5 $n $s"; has "it says that the user must see the list" "$out" "FOLDER_POINT: this point has whole folders"
  eq "the list has each file that changes" "$(printf '%s\n' "$out" | grep -E '^(CHANGES|COMES_BACK|GOES_AWAY|SAME|NEW_FILES)' | LC_ALL=C sort)" "$(printf '%s\n' "CHANGES src/a.txt: 1 lines go, 3 lines come back" "COMES_BACK src/deep/it's a b.txt" "NEW_FILES 2, made since then. The undo leaves them, and with --new it moves them away: new.txt, out/two, three.txt" "SAME 3 files are already as they were")"
  out="$(u --force)"; eq "after the yes, changed and deleted files come back" "$(cat "$P/src/a.txt" "$P/src/deep/it's a b.txt" | tr '\n' '|')" "a|b|c|one|"; has "undo names the new files that stay" "$out" "NEW_FILES 2, made since then, and they stay: new.txt, out/two, three.txt"; check "and they are there" test -f "$P/new.txt" -a -f "$P/out/two, three.txt"
  has "undo counts only the files that it changed" "$out" "files=2 project=site"; s="$(sed -n '$s/.* //p' "$pd/UNDO.log")"; eq "it saves only these files before" "$(grep -c . "$pd/snapshots/$s/SNAPSHOT.txt")" 2; u "$s" >/dev/null; eq "this undo can be taken back" "$(th)" "$n"
  u --force --new >/dev/null; rm -rf "$P/out" "$P/node_modules/x/new.js"; eq "with --new, a protected new file stays" "$(cat "$P/.env.local")" "KEY2"; rm "$P/.env.local"; eq "with --new, the folder is as it was before the command" "$(th)" "$t"
  eq "a copy of each new file is in the records" "$(s="$(sed -n '$s/.* //p' "$pd/UNDO.log")"; cd "$pd/snapshots/$s/removed" && find . -type f | LC_ALL=C sort | tr '\n' '|')" "./new.txt|./out/two, three.txt|"; s="$(sed -n '$s/.* //p' "$pd/UNDO.log")"; u "$s" >/dev/null; eq "an undo with --new can be taken back" "$(cat "$P/new.txt" "$P/src/a.txt" | tr '\n' '|')" "from the command|made new|"
  echo " part 5: the undo of a whole folder, special cases"
  sec
  world; k $((T0+50)) index.html >/dev/null; ed index.html "older edit" $((T0+60)); k $((T0+100)) --all >/dev/null; out="$(u)"; eq "a folder point with no change after it is passed over" "$? $(cat "$P/index.html")" "0 home"
  world; k $((T0+50)) index.html >/dev/null; ed index.html "older edit" $((T0+60)); k $((T0+100)) --all >/dev/null; ed new.txt n $((T0+110)); out="$(u)"; eq "new files alone are a reason to ask" "$? $(printf '%s' "$out" | grep -c '^NEW_FILES 1')" "5 1"; out="$(u --force)"; has "the user can leave them" "$out" "NOTHING_CHANGED"; u >/dev/null; eq "then the next undo goes one change further back" "$(cat "$P/index.html" "$P/new.txt" | tr '\n' '|')" "home|n|"
  world; k $((T0+100)) index.html >/dev/null; ed index.html "e" $((T0+110)); out="$(u --new)"; eq "--new is refused for the undo of single files" "$? $(cat "$P/index.html")" "2 e"
  world; k $((T0+100)) --all src index.html >/dev/null; ed other.txt "not in these folders" $((T0+110)); ed src/n.txt n $((T0+110)); ed src/a.txt "changed" $((T0+110)); has "a new file outside of the saved folders is not in the list" "$(u --show)" "with --new it moves them away: src/n.txt"
  world; k $((T0+100)) --all >/dev/null; rm "$P/link.html"; echo "a file now" > "$P/link.html"; ed src/a.txt "x" $((T0+110)); out="$(u --show)"; lacks "a name that keep left out is not a new file" "$out" "NEW_FILES"
  eq "the list says which names the save left out" "$(printf '%s\n' "$out" | sed -n 's/^NOT_KEPT 4 names: .*change them: //p' | sed 's/, /\n/g' | LC_ALL=C sort | tr '\n' ' ')" ".env .git/ link.html node_modules/ "
  world; k $((T0+100)) --all src >/dev/null; ed src/a.txt "x" $((T0+110)); mkdir "$P/src/lots"; (cd "$P/src/lots" && seq 3000 | xargs touch); out="$(u --force --new)"; eq "with more than 3000 files, --new changes nothing" "$? $(cat "$P/src/a.txt") $(ls "$P/src/lots" | wc -l | tr -d ' ')" "2 x 3000"; has "and the list says that it is not complete" "$(u --show)" "NOT_COMPLETE: more than 3000 files"
  world; k $((T0+100)) --all src >/dev/null; ed src/a.txt "x" $((T0+110)); for f in "$pd"/snapshots/*/files/src/a.txt; do echo damaged > "$f"; done; out="$(u --force)"; eq "a damaged copy stops the undo of a folder" "$? $(cat "$P/src/a.txt")" "2 x"
  world; k $((T0+100)) --all src >/dev/null; ed src/a.txt "x" $((T0+110)); for f in "$pd"/snapshots/*/SCOPE; do : > "$f"; done; out="$(u --force --new)"; eq "a record with no folder name stops the undo" "$? $(cat "$P/src/a.txt")" "2 x"
  world; k $((T0+100)) index.html >/dev/null; ed index.html "x" $((T0+110)); for f in "$pd"/snapshots/*/SNAPSHOT.txt; do printf 'A%.0s' {1..6000} >> "$f"; done; out="$(u --show)"; eq "a record with a line that is far too long stops the undo" "$? $(printf '%s' "$out" | grep -c 'a line is too long')" "2 1"
  echo " part 6: a look before the undo"
  sec
  world; k $((T0+100)) src/a.txt index.html made.txt "src/deep/it's a b.txt" run.sh --note "a new title" >/dev/null; printf 'a\nx\ny\nc\n' > "$P/src/a.txt"; touch -d "@$((T0+110))" "$P/src/a.txt"; ed made.txt "made" $((T0+110)); rm "$P/src/deep/it's a b.txt"; ed index.html "the user, later" $((T0+4500)); n="$(th)"; t="$(dir_hash "$ROOT")"
  out="$(u --show)"; eq "--show ends with exit code 0" "$?" 0; eq "it changes no file and no record" "$(th) $(dir_hash "$ROOT")" "$n $t"
  has "it says that nothing was changed" "$out" "Nothing was changed. This is what the undo would do"; has "it names the change" "$out" "project=site a new title"; has "it counts the lines of a changed file" "$out" "CHANGES src/a.txt: 2 lines go, 1 lines come back"; has "it names a file that comes back" "$out" "COMES_BACK src/deep/it's a b.txt"
  has "it names a file that goes away" "$out" "GOES_AWAY made.txt: it did not exist before"; has "it counts the files that are the same" "$out" "SAME 1 files are already as they were"; has "it names a file that changed again later" "$out" "LATER_EDIT index.html: changed again after this change"
  printf '\000\001\002' > "$P/run.sh"; touch -d "@$((T0+110))" "$P/run.sh"; has "a file that is no text gets its sizes" "$(u --show)" "CHANGES run.sh: 3 bytes now, 10 bytes after the undo"
  for f in "$pd"/snapshots/*/files/src/a.txt; do echo damaged > "$f"; done; has "a damaged copy is in the list" "$(u --show)" "DAMAGED src/a.txt: its saved copy is missing or damaged"
  world; k $((T0+100)) index.html >/dev/null; ed index.html e1 $((T0+110)); k $((T0+200)) src/a.txt >/dev/null; ed src/a.txt e2 $((T0+210)); s="$(u --list | cut -d' ' -f2 | tail -n 1)"; out="$(u "$s" --show)"; eq "--show takes the name of a change" "$(printf '%s\n' "$out" | grep -c '^CHANGES index.html') $(printf '%s\n' "$out" | grep -c 'src/a.txt')" "1 0"
  c task site start desktop-other 30 "work" >/dev/null; out="$(u --show --holder desktop-me)"; eq "--show works while another session holds the task" "$? $(printf '%s\n' "$out" | grep -c '^CHANGES src/a.txt')" "0 1"
  sed -i 's/^linked_apply: .*/linked_apply: never/' "$ROOT/PREFERENCES.md"; out="$(u --show --holder linked-x)"; eq "--show works for a session that only proposes" "$?" 0
  world; mkdir "$P/m"; for n in $(seq 60); do echo "$n" > "$P/m/$n"; done; k $((T0+100)) --all m >/dev/null; for n in $(seq 60); do ed "m/$n" x $((T0+110)); done; out="$(u --show)"; eq "a long list stops at 50 files, and says so" "$(printf '%s\n' "$out" | grep -c '^CHANGES') $(printf '%s\n' "$out" | grep -c '^MORE 10 files')" "50 1"
  reset_world; P="$PROJ"; export DD_NOW=$((T0+100)); job5 "$A" "MODIFY src/parser.py v2" "NEW src/extra.py made" "DELETE docs/logo.bin"; c apply app "$A" "$PROJ" --holder d >/dev/null; c finish app "$A" 0 APPLIED "ok" --holder d >/dev/null; out="$(u --show)"; eq "--show knows finished jobs" "$(printf '%s\n' "$out" | grep -c -E '^(CHANGES src/parser.py|GOES_AWAY src/extra.py|COMES_BACK docs/logo.bin)')" 3
  echo " part 7: a save with no change after it"
  sec
  world; k $((T0+100)) index.html >/dev/null; ed index.html "v2" $((T0+110)); k $((T0+200)) index.html src/a.txt >/dev/null; u >/dev/null; eq "a save with no change after it is passed over" "$(cat "$P/index.html")" "home"; out="$(u)"; eq "the next undo does not bring the newer text again" "$? $(cat "$P/index.html")" "2 home"
  world; k $((T0+100)) index.html >/dev/null; ed index.html "v2" $((T0+110)); k $((T0+200)) index.html >/dev/null; ed index.html "v3" $((T0+210)); u >/dev/null; ed index.html "by hand" $((T0+220)); u >/dev/null; eq "an undone change does not come up again after an edit by hand" "$(cat "$P/index.html")" "home"
  world; k $((T0+100)) index.html >/dev/null; k $((T0+200)) src/a.txt >/dev/null; out="$(u)"; eq "saves with no change at all are no change to undo" "$? $(printf '%s' "$out" | grep -c 'no change left to undo')" "2 1"; ed src/a.txt "later" $((T0+210)); u >/dev/null; eq "and they count when a change comes later" "$(sed -n 1p "$P/src/a.txt")" "a"
  echo " part 8: one point for each request (the autosave plugin)"
  sec
  world; R1=the-first-request; out="$(k $((T0+100)) index.html --for $R1)"; has "the first edit of a request makes a point" "$out" "new=1 project=site"; ed index.html "edit 1" $((T0+101)); out="$(k $((T0+110)) index.html --for $R1)"; has "a second edit of the same file saves nothing more" "$out" "new=0 project=site"; ed index.html "edit 2" $((T0+111))
  k $((T0+120)) src/a.txt new.txt --for $R1 >/dev/null; ed src/a.txt "edit 3" $((T0+121)); ed new.txt "made" $((T0+121)); eq "all edits of one request are one change" "$(u --list | wc -l | tr -d ' ') $(u --list | grep -c 'files=3 saved before each edit')" "1 1"
  k $((T0+200)) index.html --for next-request >/dev/null; ed index.html "of the next request" $((T0+201)); eq "the next request is a change of its own" "$(u --list | wc -l | tr -d ' ')" 2
  u >/dev/null; eq "an undo takes back the last request only" "$(cat "$P/index.html" "$P/src/a.txt" | tr '\n' '|')" "edit 2|edit 3|"; u >/dev/null; eq "the next undo takes back all edits of the request before it" "$(cat "$P/index.html" "$P/src/a.txt" | tr '\n' '|') $(test -e "$P/new.txt" && echo there || echo gone)" "home|a|b|c| gone"
  k $((T0+300)) index.html --for $R1 >/dev/null; ed index.html "again" $((T0+301)); u >/dev/null; eq "an edit after an undo in the same request has an undo too" "$(cat "$P/index.html")" "home"
  world; for n in 1 2 3 4 5 6 7 8; do echo "$n" > "$P/f$n"; done; for n in 1 2 3 4 5 6 7 8; do k $((T0+100)) "f$n" --for same >/dev/null & done; wait; eq "eight saves at the same moment make one point with eight files" "$(u --list | grep -c files=8) $(u --list | wc -l | tr -d ' ')" "1 1"
  for n in 1 2 3 4 5 6 7 8; do ed "f$n" x $((T0+110)); done; u >/dev/null; eq "and all eight come back" "$(cat "$P"/f[1-8] | tr -d '\n')" 12345678
  out="$(k $((T0+200)) .env --for r9)"; has "a protected file is named, and it gets no copy" "$out" "NOT_KEPT .env: a protected name"; has "the line says that the user must know" "$out" "so an undo cannot bring it back. Tell the user"
  echo 'bad ../../x' >> "$pd/AUTO"; out="$(k $((T0+300)) index.html --for bad)"; eq "a damaged line of a request is refused" "$? $(printf '%s' "$out" | grep -c 'is damaged')" "2 1"; out="$(k $((T0+300)) index.html --for ../x)"; eq "an id with other characters is refused" "$?" 2
  world; c init site "$P" >/dev/null; printf 'half a li' > "$pd/AUTO"; has "a list of requests that a stop cut off does no harm" "$(k $((T0+100)) index.html --for r1)" "new=1 project=site"
  world; c init site "$P" >/dev/null; for n in $(seq 99); do mkdir "$pd/snapshots/$((T0-n))-1"; done; has "at the 100th point, the hook hears of the size" "$(k $((T0+100)) index.html --for r1)" "MANY_POINTS 100: run ddctl index site"; k $((T0+200)) --all src >/dev/null
  echo " part 9: the hash program of Windows writes HASH *NAME (ddctl 1.26.2)"
  sec
  worldb; case "$(PATH="$W:$PATH" sha256sum "$P/index.html")" in *" *"*) ;; *) bad "the stand-in does not write the form of Windows";; esac   # no check of ddctl, so it counts only when it fails
  worldb; echo star > "$P/*a b.txt"; t="$(th)"; out="$(PATH="$W:$PATH" k $((T0+100)) --all)"; has "keep --all saves with this program" "$out" "files=6 project=site"; S0="$pd/snapshots/$(printf '%s\n' "$out" | sed -n 's/^KEPT \([^ ]*\) .*/\1/p')"
  eq "the record has the same form as on the other systems" "$(LC_ALL=C sort "$S0/SNAPSHOT.txt")" "$(cd "$P" && find . -type f ! -path './.git/*' ! -path './node_modules/*' ! -name .env | sed 's|^\./||' | while IFS= read -r f; do printf '%s  %s\n' "$(sha256sum < "$f" | cut -c1-64)" "$f"; done | LC_ALL=C sort)"
  [ "$(calls h)" -gt 1 ] || bad "ddctl did not use the stand-in"; ed src/a.txt x $((T0+110)); rm "$P/src/deep/it's a b.txt"; ed "*a b.txt" y $((T0+110)); ed new.txt n $((T0+110)); : > "$SIM/calls"; out="$(PATH="$W:$PATH" u)"; eq "the undo with this program asks, and it names the changed files" "$? $(printf '%s\n' "$out" | grep -E '^(CHANGES|COMES_BACK|SAME|NEW_FILES)' | cut -d: -f1 | LC_ALL=C sort | tr '\n' '|')" "5 CHANGES *a b.txt|CHANGES src/a.txt|COMES_BACK src/deep/it's a b.txt|NEW_FILES 1, made since then. The undo leaves them, and with --new it moves them away|SAME 3 files are already as they were|"
  eq "files that did not change get one hash run for all of them" "$(( $(calls h) < 10 ))" 1
  PATH="$W:$PATH" u --force --new >/dev/null; eq "after the yes, the folder is as before" "$(th)" "$t"
  for n in "$W:" ""; do worldb; w="another program"; [ -z "$n" ] || w="the program of Windows"; echo star > "$P/*a b.txt"; t="$(th)"; k $((T0+100)) --all >/dev/null; for f in "$pd"/snapshots/*/SNAPSHOT.txt; do sed -i 's/^\([0-9a-f]\{64\}\)  /\1 */' "$f"; done; s="$(ls "$pd/snapshots")"; ed src/a.txt x $((T0+110)); ed "*a b.txt" y $((T0+110)); has "a point that ddctl 1.26.1 made on Windows gives its list ($w)" "$(PATH="$n$PATH" u --show)" "CHANGES src/a.txt: 1 lines go, 3 lines come back"
    PATH="$n$PATH" u --force >/dev/null; eq "and its undo brings the files back ($w)" "$(th)" "$t"; ed src/a.txt z $((T0+120)); PATH="$n$PATH" c restore site "$s" "$P" >/dev/null 2>&1; eq "and restore too ($w)" "$? $(th)" "0 $t"; done
  worldb; c init site "$P" >/dev/null; c ran site add "make all" "$P" src --exit 0 --holder d >/dev/null; has "a run that one program recorded counts with the other" "$(PATH="$W:$PATH" c ran site check "make all" "$P" src --holder d 2>&1)" "Do not run it again: nothing changed"
  echo " part 10: one identity check for each request, and a folder check with no sub-shell"
  sec
  worldb; PATH="$G:$PATH" k $((T0+100)) index.html --for r1 >/dev/null; n="$(calls g)"; PATH="$G:$PATH" k $((T0+110)) src/a.txt --for r1 >/dev/null; eq "the second edit of a request needs no new identity check" "$(( n > 0 )) $(( $(calls g) - n ))" "1 0"
  n="$(calls g)"; PATH="$G:$PATH" k $((T0+120)) src/a.txt --for r2 >/dev/null; eq "the first edit of the next request has one" "$(( $(calls g) > n ))" 1; eq "all saves are in one project" "$(ls -d "$ROOT"/projects/site* | wc -l | tr -d ' ') $(ls "$pd/snapshots" | wc -l | tr -d ' ')" "1 2"
  world; mkdir -p "$HOMEX/code/two/site"; echo other > "$HOMEX/code/two/site/z.txt"; k $((T0+100)) index.html --for r1 >/dev/null; DD_NOW=$((T0+110)) c keep "$HOMEX/code/two/site" z.txt --for r1 >/dev/null; DD_NOW=$((T0+120)) c keep "$HOMEX/code/two/site" new.txt --for r1 >/dev/null; k $((T0+130)) src/a.txt --for r1 >/dev/null
  eq "another folder with the same name in the same request gets records of its own" "$(ls -d "$ROOT"/projects/site* | wc -l | tr -d ' ') $(grep -c . "$ROOT/projects/site/AUTO") $(grep -c . "$ROOT/projects/site-2/AUTO") $(cat "$ROOT"/projects/site/snapshots/*/SNAPSHOT.txt | wc -l | tr -d ' ') $(cat "$ROOT"/projects/site-2/snapshots/*/SNAPSHOT.txt | wc -l | tr -d ' ')" "2 1 1 2 2"; rm -rf "$HOMEX/code/two"
  world; k $((T0+100)) index.html --for r1 >/dev/null; echo "r1 ../../../x" >> "$pd/AUTO"; k $((T0+110)) src/a.txt --for r1 >/dev/null; eq "a damaged name in the list of requests does no harm, and the first point stays in use" "$(ls "$pd/snapshots" | wc -l | tr -d ' ') $(cat "$pd"/snapshots/*/SNAPSHOT.txt | wc -l | tr -d ' ')" "1 2"
  world; out="$(cd "$P/src" && c keep .. a.txt "../index.html" 2>&1; c keep "$P" index.html >/dev/null 2>&1; cd "$P/src" && c keep .. index.html src/a.txt 2>&1)"; has "a project folder given as .. works, and the shell stays in its folder" "$out" "files=2 project=site"
  world; mkdir "$HOMEX/gone"; out="$(cd "$HOMEX/gone" && rmdir "$HOMEX/gone" && c keep "$P" index.html 2>&1)"; has "ddctl works also when the folder of the shell is gone" "$out" "files=1 project=site"
  world; out="$(cd "$P" && c keep - a.txt 2>&1)"; eq "the name - is no project folder" "$? $(printf '%s' "$out" | grep -c 'project folder not found: -')" "2 1"
  world; c init site "$P" >/dev/null; echo new > "$P/run.sh"; eq "one marker file that is as it was is enough, also when a newer one changed" "$(c identify site "$P")" "MATCH $P"; for n in $(seq 12); do echo "marker: $(printf '0%.0s' $(seq 64))  index.html"; done >> "$pd/PROJECT.md"; eq "only the last 12 markers count" "$(c identify site "$P")" "MATCH $P (by file names)"
  world; ln -s "$P" "$HOMEX/code/link"; out="$(cd "$HOMEX/code/link/src" && c keep "$HOMEX/code/link" src/a.txt 2>&1)"; has "a folder given through a link is its real folder" "$out" "files=1 project=site"; eq "the record names the real folder" "$(cat "$pd"/snapshots/*/ROOT)" "$(cd "$P" && pwd -P)"; rm "$HOMEX/code/link"
  echo " part 11: the list shows the undos, and how to take them back"
  sec
  world; k $((T0+100)) index.html --note "a new title" >/dev/null; ed index.html v2 $((T0+110)); k $((T0+200)) src/a.txt --note "other text" >/dev/null; ed src/a.txt v3 $((T0+210)); lacks "with no undo, the list has only changes" "$(u --list)" UNDONE_POINT
  out="$(DD_NOW=$((T0+300)) c undo "$P")"; s="$(printf '%s\n' "$out" | sed -n 's/^TO_TAKE_THIS_BACK //p')"; eq "after an undo, the list names it with its command" "$(u --list | grep -c '^UNDO_POINT') $(u --list | sed -n 's/^UNDONE_POINT [^ ]* //p')" "1 undone $(date -u -d "@$((T0+300))" +%Y-%m-%dT%H:%MZ) keep other text TO_TAKE_THIS_BACK $s"
  DD_NOW=$((T0+400)) c undo "$P" >/dev/null; eq "two undos: the newest first" "$(u --list | sed -n 's/^UNDONE_POINT .* keep \(.*\) TO_TAKE.*/\1/p' | tr '\n' '|')" "a new title|other text|"
  s="$(u --list | sed -n 's/^UNDONE_POINT .*other text TO_TAKE_THIS_BACK ddctl undo PROJECT_DIR //p')"; u "$s" >/dev/null; eq "the command of the list works, and then this line is gone" "$(cat "$P/src/a.txt") $(u --list | grep -c '^UNDONE_POINT') $(u --list | grep -c '^UNDO_POINT')" "v3 1 1"
  u >/dev/null; eq "undone again, it is there one time, with a new command" "$(u --list | grep -c 'other text TO_TAKE') $(u --list | grep -c -- "$s\$")" "1 0"
  s="$(u --list | sed -n 's/^UNDONE_POINT .*other text TO_TAKE_THIS_BACK ddctl undo PROJECT_DIR //p')"; rm -r "$pd/snapshots/$s"; lacks "with its saved files gone, the list promises nothing" "$(u --list)" "other text"
  world; k $((T0+100)) index.html >/dev/null; for n in $(seq 12); do ed index.html "v$n" $((T0+100*n+10)); k $((T0+100*n+20)) index.html --note "n$n" >/dev/null; done; ed index.html last $((T0+1500)); for n in $(seq 12); do u >/dev/null; done; eq "the list has at most 10 undos" "$(u --list | grep -c '^UNDONE_POINT')" 10
  reset_world; P="$PROJ"; pd="$ROOT/projects/app"; export DD_NOW=$((T0+100)); job5 "$A" "MODIFY src/parser.py v2"; c apply app "$A" "$PROJ" --holder d >/dev/null; c finish app "$A" 0 APPLIED "ok" --holder d >/dev/null; u >/dev/null; out="$(u --list)"; has "an undone job is in the list too, with its goal" "$out" "UNDONE_POINT $A undone $(date -u -d "@$((T0+100))" +%Y-%m-%dT%H:%MZ) job $(sed -n 's/^Goal: //p' "$pd/jobs/$A/TICKET.md") TO_TAKE"; s="$(printf '%s\n' "$out" | sed -n 's/.*PROJECT_DIR //p')"; printf 'broken\n\n5 undo\nx undo %s %s\n' "$A" "$s" >> "$pd/UNDO.log"; eq "damaged lines do no harm" "$(u --list 2>&1)" "$out"
  world; k $((T0+100)) --all >/dev/null; unset DD_NOW; eq "nothing outside the root and project changed in phase 26" "$(rm -rf "$HOMEX/code/site"; outside_hash)" "$OUT0"
}
case "${1:-all}" in
  phase1) phase1;; phase2) phase2;; phase3) phase3;; phase4) phase4;; phase5) phase5;; phase6) phase6;; phase7) phase7;; phase8) phase8;; phase9) phase9;; phase10) phase10;; phase11) phase11;; phase12) phase12;; phase13) phase13;; phase14) phase14;; phase15) phase15;; phase16) phase16;; phase17) phase17;; phase18) phase18;; phase19) phase19;; phase20) phase20;; phase21) phase21;; phase22) phase22;; phase23) phase23;; phase24) phase24;; phase25) phase25;; phase26) phase26;; random) random_sim "${2:-100}";; random-bridge) random_bridge "${2:-50}";;
  all) phase1; phase2; phase3; phase4; phase5; phase6; phase7; phase8; phase9; phase10; phase11; phase12; phase13; phase14; phase15; phase16; phase17; phase18; phase19; phase20; phase21; phase22; phase23; phase24; phase25; phase26; random_sim "${2:-100}"; random_bridge "${2:-50}";;
esac
echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]

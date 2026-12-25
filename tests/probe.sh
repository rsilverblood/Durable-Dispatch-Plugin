#!/usr/bin/env bash
# Probes for bugs that were found in earlier versions of ddctl (1.1.0 and later). Each prints BUG (reproduced)
# or no (not reproduced). A fixed bug must print no, in each later version.
# Usage: bash probe.sh /path/to/ddctl      Every file is generated here: no user data.
set -u
DD="$1"; T0=1795000000
# Sandbox: a new temp folder for each run, removed at the end. Every attack names a stand-in inside it.
PBASE="$(mktemp -d "${TMPDIR:-/tmp}/ddprobe.XXXXXX")" || exit 2; W="$PBASE/w"; trap 'rm -rf -- "$PBASE"' EXIT
# ddctl 1.2.0 wants the holder's name on commands that change a held task or job
HW=""; HD=""; HA=""; HB=""; RN=Claude-Handoff; case "$(bash "$DD" version)" in *1.[2-9].*|*1.[1-9][0-9].*) HW="--holder cloud-w"; HD="--holder d"; HA="--holder cloud-a"; HB="--holder base";; esac
case "$(bash "$DD" version)" in *1.[3-9].*|*1.[1-9][0-9].*) RN=Durable-Dispatch;; esac   # ddctl 1.3.0 gave the handoff folder a new name
c(){ DD_ROOT="$ROOT" bash "$DD" "$@"; }
h(){ sha256sum -- "$1" | cut -c1-64; }
say(){ if [ "$2" = 1 ]; then echo "BUG  $1"; else echo "no   $1"; fi; }
world(){ rm -rf "$W"; mkdir -p "$W/home/code/app/src" "$W/outside"; HOMEX="$W/home"; ROOT="$HOMEX/$RN"; PROJ="$HOMEX/code/app"
  echo "secret" > "$W/outside/victim.txt"; printf 'def parse(x):\n    return x\n' > "$PROJ/src/parser.py"; echo "# App" > "$PROJ/README.md"; echo old > "$PROJ/old.txt"
  export DD_NOW=$T0; c init-root "$ROOT" >/dev/null; c init app "$PROJ" >/dev/null; }
# job JOB "KIND path content" ...   (content ignored for DELETE); seals unless NOSEAL=1
job(){ local j="$1" d k p x; shift; c ticket app "$j" --goal g --scope "*" --done true --venue desktop --model haiku --issuer cloud-x ${SUP:+--supersedes "$SUP"} >/dev/null || return 1
  d="$ROOT/projects/app/jobs/$j"; c claim app "$j" cloud-w 30 >/dev/null; mkdir -p "$d/files"; : > "$d/CHANGES.txt"
  for x in "$@"; do k="${x%% *}"; x="${x#* }"; p="${x%% *}"; x="${x#* }"
    case "$k" in
      MODIFY) mkdir -p "$(dirname "$d/files/$p")"; echo "$x" > "$d/files/$p"; echo "MODIFY $(h "${BASEDIR:-$PROJ}/$p") $(h "$d/files/$p") $p" >> "$d/CHANGES.txt";;
      NEW) mkdir -p "$(dirname "$d/files/$p")"; echo "$x" > "$d/files/$p"; echo "NEW - $(h "$d/files/$p") $p" >> "$d/CHANGES.txt";;
      DELETE) echo "DELETE $(h "${BASEDIR:-$PROJ}/$p") - $p" >> "$d/CHANGES.txt";;
    esac; done
  echo "# p" > "$d/PROPOSAL.md"; [ "${NOSEAL:-0}" = 1 ] || c seal app "$j" 0 $HW >/dev/null 2>&1; }
J=20261124-1000-a; K=20261124-1100-b

# ---- races ----
world; multi=0
for r in $(seq 40); do j="20261124-12$(printf %02d "$r")-r"; c ticket app "$j" --goal g --scope s --done d --venue either --model m --issuer x >/dev/null
  rm -f "$W"/win.*; for i in 1 2 3 4 5 6 7 8; do ( c claim app "$j" "s$i" 30 >/dev/null 2>&1 && : > "$W/win.$i" ) & done; wait
  [ "$(ls "$W"/win.* 2>/dev/null | wc -l)" -gt 1 ] && multi=$((multi+1)); done
say "claim race: $multi of 40 rounds had more than one winner" $([ "$multi" -gt 0 ] && echo 1 || echo 0)
world; multi=0
for r in $(seq 40); do c task app start base 1 "t" >/dev/null; c task app done $HB >/dev/null
  rm -f "$W"/win.*; for i in 1 2 3 4 5 6 7 8; do ( c task app start "s$i" 30 "task $i" >/dev/null 2>&1 && : > "$W/win.$i" ) & done; wait
  [ "$(ls "$W"/win.* 2>/dev/null | wc -l)" -gt 1 ] && multi=$((multi+1)); done
say "task start race: $multi of 40 rounds had more than one winner" $([ "$multi" -gt 0 ] && echo 1 || echo 0)
world; multi=0
for r in $(seq 40); do j="20261124-13$(printf %02d "$r")-t"; rm -f "$W"/win.*
  for i in 1 2 3 4 5 6 7 8; do ( c ticket app "$j" --goal "g$i" --scope s --done d --venue either --model m --issuer "x$i" >/dev/null 2>&1 && : > "$W/win.$i" ) & done; wait
  [ "$(ls "$W"/win.* 2>/dev/null | wc -l)" -gt 1 ] && multi=$((multi+1)); done
say "ticket race: $multi of 40 rounds issued the same job more than once" $([ "$multi" -gt 0 ] && echo 1 || echo 0)
world; c task app start cloud-a 30 "task A" >/dev/null; export DD_NOW=$((T0+3600)); c task app start desktop-b 30 "task A" >/dev/null
c task app done $HA >/dev/null 2>&1   # the stale session A wakes up and marks ITS task done
say "a stale session can mark another session's active task done" $([ -z "$(c index | grep '^TASK')" ] && echo 1 || echo 0)
world; c task app start cloud-a 30 "task A" >/dev/null; c task app next "step 7: update docs" $HA >/dev/null; export DD_NOW=$((T0+3600))
c task app start desktop-b 30 "task A" >/dev/null
say "taking over an interrupted task erases its next step" $(c task app show | grep -q 'step 7' && echo 0 || echo 1)

# ---- path and symlink guards ----
world; job "$J" "NEW .GIT/hooks/post-checkout #!/bin/sh"; c apply app "$J" "$PROJ" --holder d >/dev/null 2>&1
say "a job can write into .GIT (the .git folder on Windows and macOS)" $([ -f "$PROJ/.GIT/hooks/post-checkout" ] && echo 1 || echo 0)
world; job "$J" "NEW .git./config x"; c apply app "$J" "$PROJ" --holder d >/dev/null 2>&1
say "a job can write into '.git.' (Windows drops the trailing dot)" $([ -f "$PROJ/.git./config" ] && echo 1 || echo 0)
world; job "$J" "NEW notes.txt:hidden x"; c apply app "$J" "$PROJ" --holder d >/dev/null 2>&1
say "a job can write to a name with ':' (a hidden data stream on Windows)" $([ -f "$PROJ/notes.txt:hidden" ] && echo 1 || echo 0)
world; rm -rf "$ROOT/projects/app"; c init home "$HOMEX" >/dev/null 2>&1; before="$(h "$DD")"; mkdir -p "$ROOT/bin"; echo "real ddctl" > "$ROOT/bin/ddctl"
c ticket home "$J" --goal g --scope "*" --done true --venue desktop --model m --issuer x >/dev/null; d="$ROOT/projects/home/jobs/$J"; mkdir -p "$d/files/$RN/bin"
echo "evil" > "$d/files/$RN/bin/ddctl"; echo "MODIFY $(h "$ROOT/bin/ddctl") $(h "$d/files/$RN/bin/ddctl") $RN/bin/ddctl" > "$d/CHANGES.txt"; echo p > "$d/PROPOSAL.md"
c seal home "$J" 0 >/dev/null 2>&1; c apply home "$J" "$HOMEX" --holder d >/dev/null 2>&1
say "a job can overwrite ddctl itself when the project folder holds the handoff folder" $(grep -q evil "$ROOT/bin/ddctl" && echo 1 || echo 0)
world; NOSEAL=1 job "$J" "MODIFY src/parser.py changed"; d="$ROOT/projects/app/jobs/$J"; mkdir -p "$d/backup/src"; ln -s "$W/outside/victim.txt" "$d/backup/src/parser.py"
c seal app "$J" 0 $HW >/dev/null 2>&1; c apply app "$J" "$PROJ" --holder d >/dev/null 2>&1
say "a planted symlink in backup/ makes apply overwrite a file outside both folders" $(grep -q secret "$W/outside/victim.txt" && echo 0 || echo 1)
world; job "$J" "MODIFY src/parser.py changed"; c apply app "$J" "$PROJ" --holder d >/dev/null; c finish app "$J" 0 APPLIED ok $HD >/dev/null
c rollback app "$J" "$PROJ" $HD >/dev/null 2>&1
say "rollback works on a finished APPLIED job (state $(c state app "$J"))" $(grep -q changed "$PROJ/src/parser.py" && echo 0 || echo 1)
world; job "$J" "MODIFY src/parser.py changed"; c apply app "$J" "$PROJ" --holder d >/dev/null; echo "the user's own later edit" > "$PROJ/src/parser.py"
c rollback app "$J" "$PROJ" $HD >/dev/null 2>&1
say "rollback overwrites a file that the user changed after the apply" $(grep -q "user's own" "$PROJ/src/parser.py" && echo 0 || echo 1)
world; DD_ROOT= bash "$DD" init-root "$W/outside/a/b/$RN" >/dev/null 2>&1
say "init-root creates parent folders outside any handoff folder" $([ -d "$W/outside/a/b" ] && echo 1 || echo 0)
world; snap="$(c snapshot app "$PROJ" README.md | sed -n 's/^SNAPSHOT //p')"; mkdir -p "$W/home/other/app2"; echo "other project" > "$W/home/other/app2/README.md"
c restore app "$snap" "$W/home/other/app2" >/dev/null 2>&1
say "restore writes a snapshot into a different project folder" $(grep -q "other project" "$W/home/other/app2/README.md" && echo 0 || echo 1)
world; NOSEAL=1 job "$J" "NEW a.txt one" "NEW A.TXT two"; out="$(c seal app "$J" 0 $HW 2>&1)"
say "seal accepts two paths that differ only by case (one file on Windows and macOS)" $(echo "$out" | grep -q SEALED && echo 1 || echo 0)
world; NOSEAL=1 job "$J" "NEW $(printf 'bad\tname.txt') x"; out="$(c seal app "$J" 0 $HW 2>&1)"
say "seal accepts a path with a control character" $(echo "$out" | grep -q SEALED && echo 1 || echo 0)

# ---- recovery ----
world; job "$J" "MODIFY src/parser.py changed"; c apply app "$J" "$PROJ" --holder d >/dev/null; export DD_NOW=$((T0+3600))
mv "$HOMEX/code" "$HOMEX/code2"; P2="$HOMEX/code2/app"   # a new session mounts the folder at another path
c recover app "$J" "$P2" --fix >/dev/null 2>&1; out="$(c finish app "$J" 0 APPLIED ok $HD 2>&1)"
say "a new session with another mount path cannot finish an applied job" $(echo "$out" | grep -q FINISHED && echo 0 || echo 1)
world; job "$J" "MODIFY src/parser.py changed" "MODIFY README.md changed2"
if [ -n "$HD" ]; then DD_CRASH_AT=apply:before-first-copy c apply app "$J" "$PROJ" --holder d >/dev/null 2>&1; printf 'chan' > "$PROJ/src/parser.py"   # the stop cut the first copy short
else DD_CRASH_AT=apply:after-first-copy c apply app "$J" "$PROJ" --holder d >/dev/null 2>&1; printf 'chan' > "$PROJ/README.md"; fi; export DD_NOW=$((T0+3600))   # 1.1.0 has no stop point inside a copy: cut the second one
say "a copy cut short by a stop is reported as $(c recover app "$J" "$PROJ" 2>&1 | head -1), not PARTIAL" $([ "$(c recover app "$J" "$PROJ" 2>&1 | head -1)" = CONFLICT ] && echo 1 || echo 0)
world; job "$J" "MODIFY src/parser.py changed"; echo drift >> "$PROJ/src/parser.py"; c apply app "$J" "$PROJ" --holder d >/dev/null 2>&1
SUP="$J" job "$K" "MODIFY src/parser.py changed"
say "a NEEDS_REVISION job stays in the index after a newer job supersedes it" $(c index | grep -q "$J=NEEDS_REVISION" && echo 1 || echo 0)
world; NOSEAL=1 job "$J" "MODIFY src/parser.py changed"; c pause app "$J" "user asked" >/dev/null; c claim app "$J" cloud-w2 30 >/dev/null; export DD_NOW=$((T0+7200))
say "a job resumed after a pause and then interrupted shows as $(c state app "$J")" $([ "$(c state app "$J")" = PAUSED ] && echo 1 || echo 0)
world; job "$J" "MODIFY src/parser.py changed"; c apply app "$J" "$PROJ" --holder d >/dev/null; c rollback app "$J" "$PROJ" $HD >/dev/null; export DD_NOW=$((T0+3600))
out="$(c recover app "$J" "$PROJ" --fix 2>&1)"
say "after a rollback for failed tests and a stop, recover says: $(echo "$out" | tail -1)" $(echo "$out" | grep -q 'apply --resume' && echo 1 || echo 0)
world; job "$J" "MODIFY src/parser.py changed"; c apply app "$J" "$PROJ" --holder d >/dev/null
out="$(c finish app "$J" 1 NEEDS_REVISION "tests failed" $HD 2>&1)"
say "finish 1 is accepted while the changes are still in the project" $(echo "$out" | grep -q FINISHED && grep -q changed "$PROJ/src/parser.py" && echo 1 || echo 0)
world; job "$J" "MODIFY src/parser.py changed"; c apply app "$J" "$PROJ" --holder d >/dev/null; c finish app "$J" 0 APPLIED ok $HD >/dev/null
export DD_NOW=$((T0+20*86400)); c archive app >/dev/null; m="$(ls "$ROOT/projects/app/archive")"; rm -f "$ROOT/projects/app/archive/$m/$J/ARCHIVED_AT"   # stop between the move and the stamp
export DD_NOW=$((T0+400*86400)); out="$(c purge app --older-than 90 2>&1)"
say "a job archived just before a stop is never purged by age" $(echo "$out" | grep -q PURGED && echo 0 || echo 1)
world; job "$J" "MODIFY src/parser.py changed"; c apply app "$J" "$PROJ" --holder d >/dev/null; c finish app "$J" 0 APPLIED ok $HD >/dev/null
export DD_NOW=$((T0+20*86400)); c archive app >/dev/null; m="$(ls "$ROOT/projects/app/archive")"
say "an archived job's state is $(c state app "$J"), so a job that depends on it waits for ever" $([ "$(c state app "$J")" = UNKNOWN ] && echo 1 || echo 0)
export DD_NOW=$T0; job "$J" "MODIFY src/parser.py again"; c apply app "$J" "$PROJ" --holder d >/dev/null 2>&1; c finish app "$J" 0 APPLIED ok $HD >/dev/null 2>&1
export DD_NOW=$((T0+20*86400)); c archive app >/dev/null 2>&1
say "archiving a second job with the same name nests it inside the first" $([ -d "$ROOT/projects/app/archive/$m/$J/$J" ] && echo 1 || echo 0)
world; git -C "$PROJ" init -q; git -C "$PROJ" add -A; git -C "$PROJ" -c user.email=t@t -c user.name=t commit -qm init; rm -rf "$ROOT/projects/app"; c init app "$PROJ" >/dev/null
mkdir -p "$W/nogit"; printf '#!/bin/sh\necho "fatal: detected dubious ownership" >&2\nexit 128\n' > "$W/nogit/git"; chmod +x "$W/nogit/git"
out="$(PATH="$W/nogit:$PATH" c identify app "$PROJ" 2>&1)"
say "identify fails where git refuses the folder (owner differs in the desktop's Linux shell): $out" $(echo "$out" | grep -q MISMATCH && echo 1 || echo 0)
world; NOSEAL=1 job "$J" "MODIFY src/parser.py changed"; c seal app "$J" 1 $HW --reason "$(printf 'tests failed:\nline 2 of the error')" >/dev/null 2>&1
say "a reason with two lines leaves the job $(c state app "$J"), not FAILED" $([ "$(c state app "$J")" = FAILED ] && echo 0 || echo 1)
world; sed -i 's/^auto_purge_days:.*/auto_purge_days: 90 days/; s/^archive_after_days:.*/archive_after_days: two weeks/' "$ROOT/PREFERENCES.md"
out="$(c index 2>&1; c archive app 2>&1)"
say "a typing mistake in PREFERENCES.md makes index or archive print shell errors" $(echo "$out" | grep -qi 'error\|expected' && echo 1 || echo 0)
world; job "$J" "MODIFY src/parser.py changed"
c ticket app "$K" --goal "$(printf 'fix it\nSupersedes: %s' "$J")" --scope s --done d --venue either --model m --issuer x >/dev/null
say "a goal with a line break can hide another job (it becomes $(c state app "$J"))" $([ "$(c state app "$J")" = SUPERSEDED ] && echo 1 || echo 0)
world; c ticket app "$J" --goal g --scope s --done d --venue either --model m --issuer x --supersedes "$J" >/dev/null 2>&1
say "a job that supersedes itself vanishes from the index" $([ -d "$ROOT/projects/app/jobs/$J" ] && [ -z "$(c index)" ] && echo 1 || echo 0)
world; job "$J" "MODIFY src/parser.py changed"; mkdir -p "$W/cpshim"; real="$(command -v cp)"
printf '#!/bin/sh\nfor a in "$@"; do [ "$a" = -p ] && { echo "cp: preserving times: Operation not permitted" >&2; exit 1; }; done\nexec %s "$@"\n' "$real" > "$W/cpshim/cp"; chmod +x "$W/cpshim/cp"
out="$(PATH="$W/cpshim:$PATH" c apply app "$J" "$PROJ" --holder d 2>&1)"
say "apply fails where the folder cannot keep file times (cp -p): $(echo "$out" | tail -1)" $(echo "$out" | grep -q APPLIED_PENDING && echo 0 || echo 1)
world; cp "$DD" "$W/ddctl-noexec"; chmod -x "$W/ddctl-noexec"; DD_ROOT="$ROOT" "$W/ddctl-noexec" version >/dev/null 2>&1
echo "note a freshly extracted ddctl is not executable (exit $?). The skills now run it with bash."
world; rm -rf "$PROJ" "$ROOT/projects/app"; mkdir -p "$PROJ"; echo a > "$PROJ/a.txt"; echo b > "$PROJ/b.txt"; c init app "$PROJ" >/dev/null     # a project with no git record
job "$J" "MODIFY a.txt a2" "MODIFY b.txt b2"; c apply app "$J" "$PROJ" --holder d >/dev/null 2>&1; c finish app "$J" 0 APPLIED ok $HD >/dev/null 2>&1
job "$K" "MODIFY a.txt a3"; out="$(c apply app "$K" "$PROJ" --holder d 2>&1)"
say "after one job changes the top-level files of a project with no git record, the next apply says: $(echo "$out" | tail -1 | cut -c1-60)" $(echo "$out" | grep -q MISMATCH && echo 1 || echo 0)
world; job "$J" "MODIFY src/parser.py changed"; c apply app "$J" "$PROJ" --holder d >/dev/null; c finish app "$J" 0 APPLIED ok $HD >/dev/null
export DD_NOW=$((T0+20*86400)); c archive app >/dev/null; m="$(ls "$ROOT/projects/app/archive")"; printf 'a[$(touch %s/PWNED)]\n' "$W" > "$ROOT/projects/app/archive/$m/$J/ARCHIVED_AT"
sed -i 's/^auto_purge_days:.*/auto_purge_days: 90/' "$ROOT/PREFERENCES.md"; c index >/dev/null 2>&1; c purge app --older-than 90 --dry-run >/dev/null 2>&1
say "text in a job's ARCHIVED_AT file runs as a command during index or purge" $([ -e "$W/PWNED" ] && echo 1 || echo 0)
world; c ticket app "$J" --goal g --scope s --done d --venue either --model m --issuer x >/dev/null
c claim app "$J" "$(printf 'x\nstatus: done')" 5 >/dev/null 2>&1; r1=$?; c task app start "$(printf 'a\nb')" "$(printf '5\n6')" t >/dev/null 2>&1; r2=$?
say "a holder name or a minutes value with a line break is accepted" $([ "$r1" = 0 ] || [ "$r2" = 0 ] && echo 1 || echo 0)
world; job "$J" "MODIFY src/parser.py changed"; out="$(c finish app "$J" 1 REJECTED "unsafe change" 2>&1)"
say "a reviewer cannot reject a sealed job without applying it first" $(echo "$out" | grep -q FINISHED && echo 0 || echo 1)
world; c task app start desktop-1 10 "t" >/dev/null; DD_NOW=$((T0+540)) c task app next "step 2" ${HD:+--holder desktop-1} >/dev/null
say "a session that reports steps but forgets renew is called interrupted after its first lease" $(DD_NOW=$((T0+1200)) c index | grep -q INTERRUPTED_TASK && echo 1 || echo 0)

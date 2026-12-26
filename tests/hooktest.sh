#!/usr/bin/env bash
# hooktest.sh: tests of the hook of the autosave plugin (autosave/hooks/save-before-edit.sh) with invented files in a temporary folder.
#   hooktest.sh [HOOK] [DDCTL]    each check, with the hook data as Claude Code sends it (https://code.claude.com/docs/en/hooks)
#   hooktest.sh --prove           plants one defect for each check in a copy of the hook, and the named check must fail. Each defect goes on record first (faultlog.pl)
set -u; export LC_ALL=C; HERE="$(cd "$(dirname "$0")" && pwd)"; SRC="$HERE/autosave"; [ -d "$SRC" ] || SRC="$HERE/../autosave"
DD="$HERE/ddctl"; [ -f "$DD" ] || DD="$HERE/../plugin/skills/durable-dispatch/scripts/ddctl"
if [ "${1:-}" = --prove ]; then
DEFECTS="$(cat <<'DEFECTS_END'
an edit saves the file first, and the hook is silent ~~ s/ keep "\$root"/ keeps "$root"/
the hook changes no file of the project ~~ s/^out="/echo x >> "$root\/index.html"; out="/
two edits of one request are one change ~~ s/--for "\$key"/--for "$key-$RANDOM"/
an undo brings back the file as it was before the request ~~ s/^j="\$(cat)"/exit 0; j=""/
a new file in a new folder goes away with the undo ~~ s/while \[ -n "\$d" \] && \[ ! -d "\$d" \]; do/while false; do/
a notebook is saved too ~~ s/ || value notebook_path//
a text that looks like a file name does not count ~~ s/^value(){/value(){ j="${j\/\/\\\\\\"\/\\"}";/
a name with a space, a quote, a backslash and an umlaut is saved ~~ s/V="\${V\/\/\\\\\\"\/\\"}"; //
a Windows path is read ~~ s/^slash(){ .*/slash(){ :; }/
with no setup, the user hears of it ~~ s/|| once setup /|| exit 0; : /
this message comes one time for each session ~~ s/\[ ! -e "\$f" \] || exit 0; //
a file outside of the project is named, one time ~~ s/\*) once outside /*) exit 0;; NO) once outside /
a session in the user folder saves nothing, and says so ~~ s/^\[ "\$root" != .*$/:/
the records and the files of Claude Code are left out without a word ~~ s/case "\$f" in "\$home"\/\.claude\/\*) exit 0;;/case "$f" in/
a folder .claude of the project, and a project with the name of the records folder, are saved ~~ s/"\$home"\/\.claude\/\*) exit 0/*\/.claude\/*) exit 0/
a protected file is named each time, and it gets no copy ~~ s/case "\$out" in \*NOT_KEPT\*) say/case "$out" in NO) say/
a script that fails is named with its reason ~~ s/^if \[ "\$rc" -ne 0 \]/if false/
an old script gets its own message ~~ s/\*"unknown option --for"\*/NO/
hook data that cannot be read gives a message, and no stop ~~ s/|| say "the name of a file could not be read[^"]*"/|| exit 1/
each message is for the user and for Claude, as valid JSON ~~ s/"additionalContext":"%s"/"additionalContext":%s/
every end of the hook has exit code 0 ~~ s/"\$m" "\$m"; exit 0; }/"$m" "$m"; exit 2; }/
with no id of the request, the session counts ~~ s/key="\$sid"; //
eight edits at the same moment make one change ~~ s/--for "\$key"/--for "$key-$$"/
a text of 5 MB takes less than 3 seconds ~~ s/^j="\$(cat)"/j=""; while IFS= read -r -n 1 -d "" x; do j="$j"; done; j=""/
the hook runs before Write, Edit and NotebookEdit, and a failure stops no edit ~~ @hooks.json s/Write|Edit|NotebookEdit/Write|Edit/
nothing outside of the project and the records changed ~~ s/^out="/echo x > "$root\/..\/note.txt"; out="/
DEFECTS_END
)"; [ -z "${ONLY:-}" ] || DEFECTS="$(printf '%s\n' "$DEFECTS" | grep -F -- "$ONLY")"
  FAULTS="${FAULTS:-$HERE/FAULTS.csv}"
  n="$(printf '%s\n' "$DEFECTS" | awk -F' ~~ ' '{ f="save-before-edit.sh"; p=$2; if (p ~ /^@hooks.json /) { f="hooks.json"; sub(/^@hooks.json /,"",p) } print "the hook does not do its work ~~ " $1 " ~~ " f " ~~ sed: " p " ~~ (the result of that sed program)" }' | perl "$HERE/faultlog.pl" "$FAULTS" "hooktest.sh --prove" "prove that the named check can fail" "a new folder ddhookp.* in the temporary folder, deleted at the end" "$SRC/hooks/save-before-edit.sh" "$SRC/hooks/hooks.json")" || { echo "hooktest.sh: refusing: the record of the defects was not written" >&2; exit 2; }
  echo "RECORD: ${n%% *} deliberate defects are on record in $FAULTS, before the first one is planted"; W="$(mktemp -d "${TMPDIR:-/tmp}/ddhookp.XXXXXX")" || exit 2; trap 'rm -rf -- "$W"' EXIT; t=0; k=0
  while IFS= read -r l; do [ -n "$l" ] || continue; t=$((t+1)); name="${l%% ~~ *}"; prog="${l#* ~~ }"; rm -rf "$W/a"; cp -R "$SRC" "$W/a"; f=save-before-edit.sh; case "$prog" in "@hooks.json "*) f=hooks.json; prog="${prog#@hooks.json }";; esac; sed -i "$prog" "$W/a/hooks/$f"
    if cmp -s "$SRC/hooks/$f" "$W/a/hooks/$f"; then echo "  NOT_PLANTED $name"; continue; fi
    if bash "$0" "$W/a/hooks/save-before-edit.sh" "$DD" 2>/dev/null | grep -q -F "  FAIL $name"; then k=$((k+1)); echo "  caught   $name"; else echo "  MISSED   $name"; fi; done <<< "$DEFECTS"
  printf '%s\n' "hooktest-$(date -u +%Y%m%d%H%M%S),REMOVED,$(date -u +%Y-%m-%dT%H:%M:%SZ),,hooktest.sh --prove,,,,,,each copy with a planted defect is deleted: $k of $t were caught,,," >> "$FAULTS"; perl "$HERE/faultlog.pl" --xlsx "$FAULTS"
  miss="$(bash "$0" | sed -n 's/^  ok   //p' | while IFS= read -r c; do printf '%s\n' "$DEFECTS" | grep -q -F "$c ~~ " || echo "$c"; done)"; [ -n "${ONLY:-}" ] || [ -z "$miss" ] || { echo "checks with no planted defect:"; echo "$miss"; k=0; }
  echo "PROVE: $k of $t planted defects caught by their named checks"; [ "$k" -eq "$t" ]; exit; fi
HOOK="${1:-$SRC/hooks/save-before-edit.sh}"; DD="${2:-$DD}"; W="$(mktemp -d "${TMPDIR:-/tmp}/ddhook.XXXXXX")" || exit 2; trap 'rm -rf -- "$W"' EXIT; PASS=0; FAIL=0; CODES=""; ALL=""
eq(){ if [ "$2" = "$3" ]; then PASS=$((PASS+1)); echo "  ok   $1"; else FAIL=$((FAIL+1)); echo "  FAIL $1 (got '$2', want '$3')"; fi; }
H="$W/user"; R="$H/Durable-Dispatch"; P="$H/code/site"; mkdir -p "$R/bin" "$P/src" "$W/data"; cp "$DD" "$R/bin/ddctl"; DD_ROOT="$R" bash "$DD" init-root "$R" >/dev/null
d(){ DD_ROOT="$R" bash "$DD" "$@" 2>&1; }
data(){ python3 -I -c 'import json,sys; a=sys.argv; t={"file_path":a[4]} if a[1]!="NotebookEdit" else {"notebook_path":a[4]}; b={"session_id":a[2],"transcript_path":"/x/t.jsonl","cwd":a[5],"permission_mode":"default","hook_event_name":"PreToolUse","tool_name":a[1]}; b.update({"prompt_id":a[3]} if a[3] else {}); b["tool_input"]=dict({"content":a[6]} if len(a)>6 else {}, **t); b["tool_use_id"]="toolu_1"; sys.stdout.write(json.dumps(b,ensure_ascii=False,separators=(",",":")))' "$@"; }   # data TOOL SESSION REQUEST FILE CWD [TEXT]
hook(){ HOME="$H" CLAUDE_PROJECT_DIR="${PD-$P}" CLAUDE_PLUGIN_DATA="$W/data" bash "$HOOK"; }
run(){ OUT="$(data "$@" | hook 2>&1)"; RC=$?; CODES="$CODES$RC "; ALL="$ALL$OUT"$'\n'; }
fresh(){ rm -rf "$P" "$R/projects/site"; mkdir -p "$P/src"; echo home > "$P/index.html"; echo a > "$P/src/a.txt"; }
fresh; n="$(cat "$P/index.html" "$P/src/a.txt")"; run Edit s1 r1 "$P/index.html" "$P"; eq "an edit saves the file first, and the hook is silent" "$RC|$OUT|$(find "$R/projects/site/snapshots" -name index.html -exec cat {} +)" "0||home"; eq "the hook changes no file of the project" "$(cat "$P/index.html" "$P/src/a.txt")" "$n"
echo e1 > "$P/index.html"; run Edit s1 r1 "$P/index.html" "$P"; echo e2 > "$P/index.html"; run Edit s1 r1 "$P/src/a.txt" "$P"; echo e3 > "$P/src/a.txt"; eq "two edits of one request are one change" "$(d undo "$P" --list | wc -l | tr -d ' ')" 1
d undo "$P" >/dev/null; eq "an undo brings back the file as it was before the request" "$(cat "$P/index.html" "$P/src/a.txt" | tr '\n' ' ')" "home a "
fresh; run Write s1 r2 "$P/new/deep/n.txt" "$P" "text"; mkdir -p "$P/new/deep"; echo text > "$P/new/deep/n.txt"; d undo "$P" >/dev/null; eq "a new file in a new folder goes away with the undo" "$RC$OUT $(test -e "$P/new/deep/n.txt" && echo there || echo gone)" "0 gone"
fresh; echo nb > "$P/b.ipynb"; run NotebookEdit s1 r3 "$P/b.ipynb" "$P"; eq "a notebook is saved too" "$OUT$(find "$R/projects/site/snapshots" -name b.ipynb -exec cat {} +)" nb
fresh; run Write s1 r4 "$P/src/a.txt" "$P" 'a text with "file_path":"/other/name.txt" and "prompt_id":"x"'; eq "a text that looks like a file name does not count" "$OUT$(find "$R/projects/site/snapshots" -name a.txt -exec cat {} +)" a
fresh; x="$P/src/it's "'"b"'" $(printf '\303\244').txt"; echo q > "$x"; run Edit s1 r5 "$x" "$P"; eq "a name with a space, a quote, a backslash and an umlaut is saved" "$OUT$(find "$R/projects/site/snapshots" -name "it's *.txt" -exec cat {} +)" q
fresh; mkdir -p "$W/win/C:/code/shop"; echo w > "$W/win/C:/code/shop/a.txt"; OUT="$(cd "$W/win" && data Edit s1 r6 'C:\code\shop\a.txt' 'C:\code\shop' | PD='C:\code\shop' hook)"; eq "a Windows path is read" "$OUT$(find "$R/projects/shop/snapshots" -name a.txt -exec cat {} + 2>/dev/null)" w
mv "$R" "$W/away"; run Edit s2 r1 "$P/index.html" "$P"; eq "with no setup, the user hears of it" "$(printf '%s' "$OUT" | grep -c 'Do the setup first: /ddsetup')" 1; run Edit s2 r2 "$P/index.html" "$P"; x="$OUT"; run Edit s3 r1 "$P/index.html" "$P"; eq "this message comes one time for each session" "${#x} $(printf '%s' "$OUT" | grep -c 'Do the setup')" "0 1"; mv "$W/away" "$R"
echo o > "$W/other.txt"; run Edit s4 r1 "$W/other.txt" "$P"; x="$OUT"; run Edit s4 r2 "$W/other.txt" "$P"; eq "a file outside of the project is named, one time" "$(printf '%s' "$x" | grep -c 'files outside of the project folder are not saved.*other.txt') ${#OUT}" "1 0"
PD="$H" run Edit s5 r1 "$P/index.html" "$H"; eq "a session in the user folder saves nothing, and says so" "$(printf '%s' "$OUT" | grep -c 'runs in your user folder') $(ls "$R/projects" | grep -c '^user$')" "1 0"
mkdir -p "$H/.claude"; echo x > "$H/.claude/plan.md"; run Write s6 r1 "$H/.claude/plan.md" "$P"; x="$OUT"; run Write s6 r1 "$R/projects/site/STATE.md" "$P"; eq "the records and the files of Claude Code are left out without a word" "$x$OUT$(find "$R" -name plan.md)" ""
mkdir -p "$P/.claude" "$H/other/Durable-Dispatch"; echo x > "$P/.claude/settings.json"; echo y > "$H/other/Durable-Dispatch/readme.txt"; run Write s6 r2 "$P/.claude/settings.json" "$P"; x="$OUT"; PD="$H/other/Durable-Dispatch" run Write s6 r2 "$H/other/Durable-Dispatch/readme.txt" "$P"; eq "a folder .claude of the project, and a project with the name of the records folder, are saved" "$x$OUT$(find "$R" -name settings.json -exec cat {} + ; find "$R" -name readme.txt -exec cat {} +)" "$(printf 'x\ny')"; rm -rf "$H/other" "$H/.claude"
echo KEY > "$P/.env"; run Edit s7 r1 "$P/.env" "$P"; x="$OUT"; run Edit s7 r2 "$P/.env" "$P"; eq "a protected file is named each time, and it gets no copy" "$(printf '%s\n%s\n' "$x" "$OUT" | grep -c '\.env has a protected name') $(find "$R" -name .env | wc -l | tr -d ' ')" "2 0"
printf '#!/bin/sh\necho "ddctl: the disk is \\"full\\"" >&2; exit 2\n' > "$W/bad"; mv "$R/bin/ddctl" "$W/good"; cp "$W/bad" "$R/bin/ddctl"; run Edit s8 r1 "$P/index.html" "$P"; eq "a script that fails is named with its reason" "$(printf '%s' "$OUT" | grep -c 'index.html was not saved before this change.*Reason: ddctl: the disk is')" 1
printf '#!/bin/sh\necho "ddctl: unknown option --for. Nothing was saved" >&2; exit 2\n' > "$R/bin/ddctl"; run Edit s8 r1 "$P/index.html" "$P"; eq "an old script gets its own message" "$(printf '%s' "$OUT" | grep -c 'because ddctl is too old')" 1; cp "$W/good" "$R/bin/ddctl"
OUT="$(printf 'not json' | hook 2>&1)"; eq "hook data that cannot be read gives a message, and no stop" "$? $(printf '%s' "$OUT" | grep -c 'could not be read')" "0 1"; ALL="$ALL$OUT"$'\n'
eq "each message is for the user and for Claude, as valid JSON" "$(printf '%s' "$ALL" | python3 -I -c 'import json,sys
n=0
for l in sys.stdin:
    if not l.strip(): continue
    try: x=json.loads(l)
    except ValueError: print("bad",end=" "); continue
    n+= x["systemMessage"]==x["hookSpecificOutput"]["additionalContext"] and x["hookSpecificOutput"]["hookEventName"]=="PreToolUse"
print("all" if n>=8 else n)')" "all"
eq "every end of the hook has exit code 0" "$(printf '%s' "$CODES" | tr -d ' 0')" ""
fresh; run Edit s9 "" "$P/index.html" "$P"; run Edit s9 "" "$P/src/a.txt" "$P"; eq "with no id of the request, the session counts" "$(d undo "$P" --list | grep -c 'files=2')" 1
fresh; for i in 1 2 3 4 5 6 7 8; do echo "$i" > "$P/f$i"; done; for i in 1 2 3 4 5 6 7 8; do data Edit s10 r1 "$P/f$i" "$P" > "$W/in$i"; done; for i in 1 2 3 4 5 6 7 8; do hook < "$W/in$i" >/dev/null 2>&1 & done; wait; eq "eight edits at the same moment make one change" "$(d undo "$P" --list | grep -c 'files=8') $(d undo "$P" --list | wc -l | tr -d ' ')" "1 1"
fresh; python3 -I -c 'import json,sys; sys.stdout.write(json.dumps({"session_id":"s11","prompt_id":"r1","cwd":sys.argv[1],"tool_name":"Write","tool_input":{"content":"line \"x\"\n"*500000,"file_path":sys.argv[1]+"/index.html"}}))' "$P" > "$W/big"; a=$(date +%s%N); hook < "$W/big" >/dev/null 2>&1; b=$(( ($(date +%s%N) - a) / 1000000 )); eq "a text of 5 MB takes less than 3 seconds" "$([ "$b" -lt 3000 ] && echo yes || echo "$b ms") $(find "$R/projects/site/snapshots" -name index.html | wc -l | tr -d ' ')" "yes 1"
eq "the hook runs before Write, Edit and NotebookEdit, and a failure stops no edit" "$(python3 -I -c 'import json,sys; x=json.load(open(sys.argv[1]))["hooks"]; h=x["PreToolUse"][0]; print(list(x),h["matcher"],h["hooks"][0]["onFailure"],h["hooks"][0]["timeout"]<=60)' "${HOOK%/*}/hooks.json")" "['PreToolUse'] Write|Edit|NotebookEdit continue True"
eq "nothing outside of the project and the records changed" "$(cd "$H" && find . -path ./Durable-Dispatch -prune -o -path ./code/site -prune -o -type f -print; cat "$W/other.txt")" o
echo "HOOKTEST: $PASS passed, $FAIL failed (the 5 MB case took $b ms)"; [ "$FAIL" -eq 0 ]

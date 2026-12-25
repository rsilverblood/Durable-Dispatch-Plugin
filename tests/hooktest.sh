#!/usr/bin/env bash
# hooktest.sh [HOOK]: checks of the experimental PreToolUse hook no-forced-claim.sh. It feeds the hook the JSON of sample
# tool calls and checks the exit code. hooktest.sh --prove also runs the checks against broken copies of the hook
# (one that never blocks, one that always blocks, and one that reacts to the words alone) and shows that checks fail for each.
set -u; HERE="$(cd "$(dirname "$0")" && pwd)"
run(){ # run HOOK: prints one line per case, and the counts
  local hook="$1" pass=0 fail=0 name want json got
  while IFS='~' read -r name want json; do [ -n "$name" ] || continue
    printf '%s' "$json" | bash "$hook" >/dev/null 2>&1; got=$?
    if [ "$got" = "$want" ]; then pass=$((pass+1)); echo "  ok   $name"; else fail=$((fail+1)); echo "  FAIL $name (exit $got, wanted $want)"; fi
  done <<'CASES'
a forced claim in the Bash tool is blocked~2~{"tool_name":"Bash","tool_input":{"command":"bash ~/Durable-Dispatch/bin/ddctl claim app j h 30 --force --reason x"}}
a forced claim through device_bash is blocked~2~{"tool_name":"mcp__remote-devices__device_bash","tool_input":{"command":"D=\"bash $R/bin/ddctl\"; $D claim app j h 30 --force"}}
a forced claim with a reason before --force is blocked~2~{"tool_name":"Bash","tool_input":{"command":"bash ddctl claim app j h 30 --reason \"the old chat is gone\" --force"}}
a forced claim with quoted arguments on the second line is blocked~2~{"tool_name":"Bash","tool_input":{"command":"cd x\nbash \"$R/bin/ddctl\" claim \"$P\" \"$J\" linked-a 30 --force"}}
a forced claim with separators inside the quoted reason is blocked~2~{"tool_name":"Bash","tool_input":{"command":"bash ddctl claim app j h 30 --reason \"it stopped; (yes) & gone\" --force"}}
a forced claim over two lines with a backslash is blocked~2~{"tool_name":"Bash","tool_input":{"command":"bash ddctl claim app j h 30 \\\n  --force --reason 'x y'"}}
a forced claim with a reason in single quotes is blocked~2~{"tool_name":"Bash","tool_input":{"command":"bash ddctl claim app j h 30 --reason 'the chat; is gone' --force"}}
a claim with no --force goes on~0~{"tool_name":"Bash","tool_input":{"command":"bash ddctl claim app j h 30"}}
--force of another program goes on~0~{"tool_name":"Bash","tool_input":{"command":"git push --force"}}
a claim, then --force of another program on the next line, goes on~0~{"tool_name":"Bash","tool_input":{"command":"bash ddctl claim app j h 30\ngit push --force"}}
a claim, then --force of another program after a semicolon, goes on~0~{"tool_name":"Bash","tool_input":{"command":"bash ddctl claim app j h 30; git push --force"}}
text that only mentions a forced claim goes on~0~{"tool_name":"Bash","tool_input":{"command":"cat > notes.md <<'E'\nThe hook stops a forced claim of a job (`ddctl claim` with `--force`).\nE"}}
a comment that names the command goes on~0~{"tool_name":"Bash","tool_input":{"command":"echo 'see ddctl claim ... --force in the guide'"}}
rollback --force of ddctl goes on (the user's yes is in the chat)~0~{"tool_name":"Bash","tool_input":{"command":"bash ddctl rollback app j /p why --force --holder h"}}
an empty input goes on (the hook fails open)~0~
CASES
  echo "RESULT: $pass passed, $fail failed"; [ "$fail" -eq 0 ]; }
HOOK="${1:-}"; [ "$HOOK" = --prove ] && HOOK=""
[ -n "$HOOK" ] || { if [ -d "$HERE/plugin" ]; then HOOK="$HERE/plugin/hooks/no-forced-claim.sh"; else HOOK="$HERE/../plugin/hooks/no-forced-claim.sh"; fi; }
if [ "${1:-}" != --prove ]; then run "$HOOK"; exit; fi
w="$(mktemp -d)"; trap 'rm -rf -- "$w"' EXIT
printf '#!/usr/bin/env bash\ncat >/dev/null; exit 0\n' > "$w/never.sh"; printf '#!/usr/bin/env bash\ncat >/dev/null; exit 2\n' > "$w/always.sh"
printf '#!/usr/bin/env bash\ntr -d "\\n" | grep -q "ddctl.*claim.*--force" && exit 2\nexit 0\n' > "$w/words.sh"
run "$HOOK" >/dev/null || { echo "the hook must pass first"; exit 1; }
a="$(run "$w/never.sh" | grep -c '^  FAIL')"; b="$(run "$w/always.sh" | grep -c '^  FAIL')"; c="$(run "$w/words.sh" | grep -c '^  FAIL')"
echo "PROVE: a hook that never blocks fails $a checks, a hook that always blocks fails $b checks, a hook that reacts to the words alone fails $c checks"
[ "$a" -eq 7 ] && [ "$b" -eq 8 ] && [ "$c" -eq 4 ]

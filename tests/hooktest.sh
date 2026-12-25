#!/usr/bin/env bash
# hooktest.sh [HOOK]: checks of the experimental PreToolUse hook no-forced-claim.sh. It feeds the hook the JSON of sample
# tool calls and checks the exit code. hooktest.sh --prove also runs the checks against two broken copies of the hook
# (one that never blocks, one that always blocks) and shows that checks fail for each.
set -u; HERE="$(cd "$(dirname "$0")" && pwd)"
run(){ # run HOOK: prints one line per case, and the counts
  local hook="$1" pass=0 fail=0 name want json got
  while IFS='|' read -r name want json; do [ -n "$name" ] || continue
    printf '%s' "$json" | bash "$hook" >/dev/null 2>&1; got=$?
    if [ "$got" = "$want" ]; then pass=$((pass+1)); echo "  ok   $name"; else fail=$((fail+1)); echo "  FAIL $name (exit $got, wanted $want)"; fi
  done <<'CASES'
a forced claim in the Bash tool is blocked|2|{"tool_name":"Bash","tool_input":{"command":"bash ~/Durable-Dispatch/bin/ddctl claim app j h 30 --force --reason x"}}
a forced claim through device_bash is blocked|2|{"tool_name":"mcp__remote-devices__device_bash","tool_input":{"command":"D=\"bash $R/bin/ddctl\"; $D claim app j h 30 --force"}}
a claim with no --force goes on|0|{"tool_name":"Bash","tool_input":{"command":"bash ddctl claim app j h 30"}}
--force of another program goes on|0|{"tool_name":"Bash","tool_input":{"command":"git push --force"}}
rollback --force of ddctl goes on (the user's yes is in the chat)|0|{"tool_name":"Bash","tool_input":{"command":"bash ddctl rollback app j /p why --force --holder h"}}
an empty input goes on (the hook fails open)|0|
CASES
  echo "RESULT: $pass passed, $fail failed"; [ "$fail" -eq 0 ]; }
HOOK="${1:-}"; [ "$HOOK" = --prove ] && HOOK=""
[ -n "$HOOK" ] || { if [ -d "$HERE/plugin" ]; then HOOK="$HERE/plugin/hooks/no-forced-claim.sh"; else HOOK="$HERE/../plugin/hooks/no-forced-claim.sh"; fi; }
if [ "${1:-}" != --prove ]; then run "$HOOK"; exit; fi
w="$(mktemp -d)"; trap 'rm -rf -- "$w"' EXIT
printf '#!/usr/bin/env bash\ncat >/dev/null; exit 0\n' > "$w/never.sh"; printf '#!/usr/bin/env bash\ncat >/dev/null; exit 2\n' > "$w/always.sh"
run "$HOOK" >/dev/null || { echo "the hook must pass first"; exit 1; }
a="$(run "$w/never.sh" | grep -c '^  FAIL')"; b="$(run "$w/always.sh" | grep -c '^  FAIL')"
echo "PROVE: a hook that never blocks fails $a checks, a hook that always blocks fails $b checks"; [ "$a" -ge 2 ] && [ "$b" -ge 4 ]

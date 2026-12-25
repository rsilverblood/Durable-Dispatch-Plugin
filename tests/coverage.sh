#!/usr/bin/env bash
# Coverage of the rule "each test must be able to fail". For each check of the phases of simulate.sh, this
# script says how the check was shown able to fail:
#   strict: a broken copy in mutate.sh does the harm that the check names, and this check must catch it.
#           (mutate.sh proves it. This script only reads the list.)
#   weak:   the check fails when ddctl does nothing at all. Two stand-ins are tried: one always exits 0,
#           one always exits 2. This shows that the check can fail, not that it measures what its name says.
#   none:   neither. Such a check needs a broken copy in mutate.sh.
# Usage: bash coverage.sh [--list-weak]. It runs each phase 3 times in a new temporary folder (about 6 minutes),
# and it exits 1 when a check has no proof at all. The stand-ins do nothing, so they cannot do harm.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; DD="$HERE/ddctl"; [ -f "$DD" ] || DD="$HERE/../plugin/skills/durable-dispatch/scripts/ddctl"
W="$(mktemp -d "${TMPDIR:-/tmp}/ddcov.XXXXXX")" || exit 2; trap 'rm -rf -- "$W"' EXIT
for kind in real stub0 stub2; do mkdir -p "$W/$kind"; cp "$HERE/simulate.sh" "$W/$kind/"; [ -f "$HERE/ddctl-1.1.0" ] && cp "$HERE/ddctl-1.1.0" "$W/$kind/"
  case "$kind" in real) cp "$DD" "$W/$kind/ddctl";; stub0) printf '#!/usr/bin/env bash\nexit 0\n' > "$W/$kind/ddctl";; stub2) printf '#!/usr/bin/env bash\nexit 2\n' > "$W/$kind/ddctl";; esac
  for p in $(grep -o '^phase[0-9]*()' "$HERE/simulate.sh" | grep -o '[0-9]*'); do
    timeout 600 bash "$W/$kind/simulate.sh" "phase$p" 2>&1 | sed -n 's/^  ok   //p' | sed "s/^/phase$p	/" >> "$W/$kind.txt"; done
done
grep -E '^phase[0-9]+ ~~ ' "$HERE/mutate.sh" | awk -F' ~~ ' '{print $1 "\t" $4}' | sort -u > "$W/strict.txt"
awk -F'\t' -v weaklist="${1:-}" '
  FILENAME ~ /strict.txt$/ { strict[$0] = 1; next }
  FILENAME ~ /stub0.txt$/ { s0[$0]++; next }
  FILENAME ~ /stub2.txt$/ { s2[$0]++; next }
  { real[$0]++ }
  END { for (k in real) { n = real[k]; tot += n
          if (k in strict) st += n
          else if ((s0[k] + 0 < n) || (s2[k] + 0 < n)) { wk += n; if (weaklist == "--list-weak") print "weak   " k }
          else { no += n; print "NONE   " k } }
        printf "COVERAGE: %d checks. strict: %d. weak: %d. none: %d.\n", tot, st, wk, no
        exit (no > 0) }' "$W/strict.txt" "$W/stub0.txt" "$W/stub2.txt" "$W/real.txt"

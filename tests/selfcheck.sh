#!/usr/bin/env bash
# Self-check: does the plugin agree with itself? In the check names, "the README" is the user guide, GUIDE.md (since 2.0.0),
# and "the listing" is README.md, the text of the plugin directory. The skills, the README and ddctl must name the same commands,
# options, settings, defaults, versions and numbers. It only reads the plugin. It runs the example lines of the
# texts with ddctl in a new temporary folder, and deletes that folder. Usage:
#   bash selfcheck.sh [PLUGIN_DIR]     run the checks (exit 1 when one fails)
#   bash selfcheck.sh --prove          also prove that each check can fail: plant one defect for each check in a
#                                      copy of the plugin, and see that this check, by its name, reports it
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
PROVE=0; if [ "${1:-}" = --prove ]; then PROVE=1; shift; fi
# The tests are not part of the plugin: this script is in tests/ of the source repository (or beside plugin/ in a work tree)
P="${1:-}"; if [ -z "$P" ]; then if [ -d "$HERE/plugin" ]; then P="$HERE/plugin"; else P="$HERE/../plugin"; fi; fi; P="$(cd "$P" && pwd)" || exit 2
S="$P/skills"; K="$S/durable-dispatch"; DD="$K/scripts/ddctl"; T="$HERE"
CORE="$K/SKILL.md"; PROTO="$K/references/protocol.md"; DSK="$K/references/install.md"
README="$P/GUIDE.md"; LISTING="$P/README.md"; REFS="$(ls "$K"/references/*.md 2>/dev/null | tr '\n' ' ')"
DOCS="$README $LISTING $P/SETUP.md $P/skills/ddhelp/SKILL.md $P/skills/ddsetup/SKILL.md $CORE $REFS $(ls "$P"/agents/*.md 2>/dev/null | tr '\n' ' ')"; APPF="$K/references/app-facts.md"
PASS=0; FAIL=0
ok(){ PASS=$((PASS+1)); echo "  ok   $1"; }
bad(){ FAIL=$((FAIL+1)); echo "  FAIL $1${2:+: $2}"; }
same(){ if [ "$2" = "$3" ] && [ -n "$2" ]; then ok "$1"; else bad "$1" "'$2' is not '$3'"; fi; }       # same NAME A B
none(){ if [ -z "$2" ]; then ok "$1"; else bad "$1" "$(printf '%s' "$2" | tr '\n' ' ' | cut -c1-200)"; fi; }   # none NAME LIST

examples(){ # examples: each full ddctl example line of the texts runs in a new test folder. It prints the lines that stop for wrong usage
  local w root proj j=20261124-1530-example ex cmd out
  w="$(mktemp -d "${TMPDIR:-/tmp}/ddex.XXXXXX")" || return 1; root="$w/Durable-Dispatch"; proj="$w/app"; mkdir -p "$proj"; echo x > "$proj/a.txt"
  DD_ROOT="$root" bash "$DD" init-root "$root" >/dev/null 2>&1; DD_ROOT="$root" bash "$DD" init app "$proj" >/dev/null 2>&1
  DD_ROOT="$root" bash "$DD" ticket app "$j" --goal g --scope s --done d --venue either --issuer desktop-t >/dev/null 2>&1
  DD_ROOT="$root" bash "$DD" task app start desktop-t 30 "example task" >/dev/null 2>&1
  # A line that ends with the name of a sub-command ("ddctl task <id> start") names the sub-command. It is not a full example.
  grep -h -o -E '`ddctl [a-z-]+ [^`]*`' $DOCS | grep -v -E ' (start|take|set)`$' | sort -u | while IFS= read -r ex; do
    cmd="$(printf '%s' "$ex" | sed -E -e 's/^`ddctl //; s/`$//' -e 's/\[[^]]*\]//g' -e "s|<id>|app|g; s|<job>|$j|g; s|<jobs>|$j|g; s|<holder>|desktop-t|g; s|<project folder>|$proj|g" \
      -e 's/<(minutes|twice your estimate|n|m)>/30/g; s/<chat id>/00000000-0000-4000-8000-000000000000/g; s/<event>/OTHER/g; s/<type>/standard/g; s/<mode>/normal/g; s/<key>/stale_days/g; s/<value>/5/g' \
      -e 's/"<[^>]*>"/"x"/g; s/<[^>]*>/x/g; s/([A-Za-z0-9_+-]+)(\|[A-Za-z0-9_+-]+)+/\1/g')"
    out="$(cd "$w" && printf '%s\n' "$cmd" | DD_ROOT="$root" xargs bash "$DD" 2>&1)"
    case "$out" in *"usage: ddctl"*|*"unknown option"*|*"unknown command"*|*"needs a value"*) printf '%s\n' "$ex";; esac
  done
  rm -rf -- "$w"
}
checks(){
  local v cmds keys k x miss
  # --- versions and the script file ---
  v="$(sed -n 's/^DDCTL_VERSION=//p' "$DD")"
  same "the install reference names the version of the script" "$(sed -n 's/^- Version: `ddctl \(.*\)`$/\1/p' "$DSK")" "$v"
  same "the resume check looks for the version of the script" "$(grep -o 'does not print `ddctl [0-9.]*`' "$K/references/records.md" | grep -o '[0-9][0-9.]*')" "$v"
  same "the README names the version of the script" "$(grep -o 'helper script ddctl [0-9]*\.[0-9]*\.[0-9]*' "$README" | grep -o '[0-9][0-9.]*$')" "$v"
  same "the help text of ddctl names its own version" "$(bash "$DD" help | sed -n '1s/^ddctl \([0-9.]*\):.*/\1/p')" "$v"
  same "the README names the version of the plugin" "$(grep -o 'Plugin version [0-9][0-9A-Za-z.-]*[0-9A-Za-z]' "$README" | sed 's/^Plugin version //')" "$(sed -n 's/.*"version": "\(.*\)".*/\1/p' "$P/.claude-plugin/plugin.json")"
  same "the hash in the install reference is the hash of the script" "$(sed -n 's/^- SHA-256 of the file: `\(.*\)`$/\1/p' "$DSK")" "$(sha256sum "$DD" | cut -c1-64)"
  # Since 2.0.0 the plugin holds the script one time: a second copy (ddctl-source.md up to 1.18.0) can drift from it
  same "the plugin holds one copy of the script" "$(grep -r -l -E '^DDCTL_VERSION=[0-9.]+$' "$P" | wc -l | tr -d ' ')" 1
  same "the line count in the install reference is the line count of the script" "$(sed -n 's/^- Size: \([0-9]*\) lines.*/\1/p' "$DSK")" "$(wc -l < "$DD" | tr -d ' ')"
  # Since 2.0.0-test.2 the size in KB is named once, on the Size line, with the rounding of release.sh (up to 2.0.0-test.1 two
  # numbers, about 100 KB and about 170 KB, drifted apart)
  same "the install reference names the size of the script in KB once, and it is right" "$(grep -o -E 'about [0-9]+ KB' "$DSK" | tr '\n' ' ')" "about $(( ($(wc -c < "$DD") + 5000) / 10000 * 10 )) KB "
  # --- commands, options, settings ---
  cmds="$(sed -n '/^case "\$CMD" in/,$p' "$DD" | grep -o -E '(^|[ ;(])[a-z-]+\)' | tr -d ' ;()' | sort -u)"
  miss="$(grep -h -o -E '`ddctl [a-z][a-z-]*' $DOCS | sed 's/^`ddctl //' | sort -u | while read -r x; do printf '%s\n' "$cmds" | grep -qx -- "$x" || echo "$x"; done)"
  none "each ddctl command that the skills and the README name is a command of ddctl" "$miss"
  # A line that starts with /plugin is a command of Claude Code, with options of its own (the install line, since 2.0.0). wsl is a command of Windows
  miss="$(grep -h -v '^/plugin ' $DOCS | sed 's/wsl --install//g' | grep -o -E -- '--[a-z][a-z-]+' | sort -u | while read -r x; do grep -q -F -- "$x" "$DD" "$T/simulate.sh" "$T/mutate.sh" "$T/bench.sh" "$T/probe.sh" || echo "$x"; done)"   # not this file: it names a wrong option below
  none "each option that the skills and the README name is in ddctl or in a test script" "$miss"
  keys="$(sed -n '/^pref_table(){/,/^PTAB$/p' "$DD" | sed -n 's/^@\([a-z_]*\) .*/\1/p')"
  miss="$(for k in $keys; do grep -q "^| \`$k\` " "$README" || echo "$k"; done)"
  none "each setting of ddctl has a row in the README" "$miss"
  miss="$(for k in $keys; do grep -q "^| \`$k\` " "$PROTO" "$K/references/preferences.md" || echo "$k"; done)"
  none "each setting of ddctl has a row in the protocol skill" "$miss"
  miss="$( { sed -n 's/^| `\([a-z_]*\)` | .*/\1/p' "$README"; awk '/^## 11\./{f=1} f' "$PROTO" | sed -n 's/^| `\([a-z_]*\)` | .*/\1/p'; } | sort -u | while read -r x; do printf '%s\n' "$keys" | grep -qx -- "$x" || echo "$x"; done)"
  none "each setting in the tables of the README and the protocol skill is a setting of ddctl" "$miss"
  miss="$(sed -n '/^pref_table(){/,/^PTAB$/p' "$DD" | awk '/^@[a-z]/{ r=substr($0,2); k=r; sub(/ .*/,"",k); d=r; sub(/^[^ ]+ /,"",d); sub(/ [^ ]+$/,"",d); sub(/ [^ ]+$/,"",d); print k "\t" d }' | while IFS="$(printf '\t')" read -r k x; do
      [ "$k" = protected ] && continue; grep -q "^| \`$k\` | $x |" "$README" || echo "$k=$x"; done)"
  none "each default in the README is the default of ddctl" "$miss"
  # --- lines, codes, events, references ---
  miss="$(for x in OPEN TASK INTERRUPTED_TASK PAUSED_TASK HANDOFF_TASK YIELDED_TASK WAITING_TASK YIELDED_JOB WAITING_JOB STALE SIZE PURGE PURGE_ASK STILL_OVER PREFS RUN RUN_LIMIT TEAM; do
      case "$x" in *_JOB) grep -q -F '}_JOB ' "$DD" && grep -q -F "${x%_JOB}" "$DD" || echo "$x is not in ddctl";; *) grep -q -F "$x" "$DD" || echo "$x is not in ddctl";; esac
      grep -q "^|.*\`$x" "$K/references/index-lines.md" || echo "$x has no row"; done)"
  none "each kind of index line is in ddctl and in the table of index-lines.md" "$miss"
  # Since 2.0.0-test.3: the lines of ddctl monitor, and the line kinds of a run, each with a row in the table of long-runs.md
  miss="$(for x in RUN_OK RUN_WAITING RESUME_DUE RUN_LIMIT RUN_DONE RUN_ENDED RUN_NONE WATCHDOG_DUE WATCHDOG_STALE WATCHDOG_OFF MONITOR_RESTARTED; do
      grep -q -F "$x:" "$DD" || echo "$x is not in ddctl"; grep -q "^| \`$x\` |" "$K/references/long-runs.md" || echo "$x has no row"; done)"
  none "each line of ddctl monitor is in ddctl and has a row in the long-run reference" "$miss"
  miss="$(for x in $(sed -n 's/^RESULT_EVENTS="\(.*\)"$/\1/p' "$DD"); do grep -q "^| \`$x\` |" "$K/references/results.md" || echo "$x"; done)"
  none "each result event of ddctl has a row in results.md" "$miss"
  miss="$(for x in $(grep -o -E '(exit|return) [1-7]([^0-9]|$)' "$DD" | grep -o '[1-7]' | sort -u); do grep -q "Exit codes:.* $x " "$K/references/work.md" || echo "exit $x"; done)"
  none "each exit code of ddctl is in the list of work.md" "$miss"
  miss="$(for x in $(grep -o -E '`[a-z-]+\.md`' "$CORE" | tr -d '`' | sort -u); do [ -f "$K/references/$x" ] || echo "SKILL.md names $x, and there is no such file"; done
    for f in "$K"/references/*.md; do grep -q -F "\`${f##*/}\`" "$CORE" || echo "SKILL.md does not name ${f##*/}"; done)"
  none "SKILL.md names each reference file, and each file that it names exists" "$miss"
  # Each picture that a text names is in the plugin, and each picture has a text (2.2.4)
  miss="$(for x in $(grep -h -o -E '[0-9]+-[a-z0-9-]+\.svg' $DOCS | sort -u); do [ -f "$P/assets/setup/$x" ] || echo "no picture $x"; done; for f in "$P"/assets/setup/*; do grep -q -F -- "${f##*/}" "$P/SETUP.md" || echo "SETUP.md does not show ${f##*/}"; grep -q -i -E '<script|<metadata|<!--|href|<image|data:' "$f" && echo "${f##*/} holds more than a drawing"; done)"
  none "each picture that a text names exists, and SETUP.md shows each picture" "$miss"
  # The user must read before the start that this is an experiment with no warranty (the user, 2026-12-26). In the listing: before "## Install", because its top says what the plugin does and why (the user, 2026-12-27)
  miss="$(for f in "$LISTING" "$README" "$P/SETUP.md"; do for x in "EXPERIMENTAL" "not .*production code" "no warranty" "no guarantee of support" "not liable" "not replace a backup"; do { [ "$f" = "$LISTING" ] && sed '/^## Install/,$d' "$f" || head -n 22 "$f"; } | tr '\n' ' ' | grep -q -i -E "$x" || echo "${f##*/} does not say: $x"; done; done
    for x in "EXPERIMENTAL" "production" '"AS IS"' "WITHOUT WARRANTY OF ANY KIND" "NO guarantee of" "NOT LIABLE" "you waive" "make your own backup" "section 7(a)"; do tr '\n' ' ' < "$P/NOTICE.md" | tr -s ' ' | grep -q -F -- "$x" || echo "NOTICE.md does not say: $x"; done; grep -q "experimental" "$K/references/all-settings.md" || echo "the guided setup does not say it")"
  none "the listing, the guide, the setup page and the notice say: experimental, no warranty, no liability, make a backup" "$miss"
  # The guided setup marks settings by their name: each name must be a setting of ddctl
  keys="$(sed -n 's/^@\([a-z_]*\) .*/\1/p' "$DD" | sort -u)"; miss="$(grep -E '^ +- Write ' "$K/references/all-settings.md" | grep -o -E '`[a-z]+(_[a-z]+)*`' | tr -d '`' | sort -u | while IFS= read -r x; do case "$x" in auto|off|ask|none|enable|false) continue;; esac; printf '%s\n' "$keys" | grep -q -x "$x" || echo "$x"; done)"
  none "each setting that the guided setup names is a setting of ddctl" "$miss"
  miss="$(grep -h -o -E 'SKILL\.md`, "[^"]+"' $DOCS | sort -u | sed 's/^SKILL\.md`, "//; s/"$//' | while IFS= read -r x; do grep -q -E "^(#+ |\*\*|- \*\*)$x" "$CORE" || echo "$x"; done
      grep -h -o -E 'references/[a-z-]+\.md`(, part)?,? "[^"]+"' $DOCS | sort -u | while IFS= read -r x; do f="${x%%\`*}"; x="${x#*\"}"; x="${x%\"}"; grep -q -E "^(#+ |\*\*|- \*\*|[0-9]+\. \*\*)$x" "$K/$f" || echo "$f: $x"; done)"
  none "each part of a skill file that another text cites exists" "$miss"
  miss="$(grep -h -o -E 'protocol\.md`, section [0-9]+' $DOCS | grep -o '[0-9]*$' | sort -u | while read -r x; do grep -q "^## $x\. " "$PROTO" || echo "section $x"; done)"
  none "each section of protocol.md that another text cites exists" "$miss"
  miss="$(grep -h -o -E '`(tests|scripts|references|hooks|agents)/[A-Za-z0-9._-]+' $DOCS | tr -d '`' | sort -u | while read -r x; do
      case "$x" in tests/*) [ -e "$T/${x#tests/}" ] || echo "$x";; hooks/*|agents/*) [ -e "$P/$x" ] || echo "$x";; *) ls "$S"/*/"$x" >/dev/null 2>&1 || echo "$x";; esac; done)"
  none "each file that the skills and the README name exists" "$miss"
  miss="$(for x in "$S"/*/SKILL.md; do k="$(sed -n '2s/^name: //p' "$x")"; [ "$k" = "$(basename "$(dirname "$x")")" ] || echo "$x"; done)"
  none "each skill has the name of its folder" "$miss"
  # --- numbers ---
  same "the README and the install reference give the same number of checks" "$(grep -o '# [0-9]* checks' "$README" | grep -o '[0-9]*')" "$(grep -o 'runs [0-9]* checks' "$DSK" | grep -o '[0-9]*')"
  x="$(grep -c -E '^phase[0-9]+ ~~ ' "$T/mutate.sh")"
  same "the README gives the number of broken copies in mutate.sh" "$(grep -o '# [0-9]* broken copies' "$README" | grep -o '[0-9]*')" "$x"
  same "the install reference gives the number of broken copies in mutate.sh" "$(grep -o 'breaks [0-9]* copies' "$DSK" | grep -o '[0-9]*')" "$x"
  miss="$(for x in durable-dispatch:SKILL.md references/protocol.md:references/protocol.md; do k="$(( ($(wc -c < "$K/${x#*:}") + 512) / 1024 ))"
      grep -q "^| \`${x%%:*}\` | .* | about $k KB" "$README" || echo "${x%%:*} is about $k KB"; done)"
  none "the README gives the size of each skill" "$miss"
  # --- the script and the texts keep their own rules ---
  # A time format %(...)T of printf (bash 4.2) is allowed only on a line with its own guard [ -n "$PT" ]: PT is set for bash 4.2 and later only.
  # mapfile (bash 4) is allowed only on a line with its own guard [ "$MF" = 1 ] or [ "$NM" = 1 ]: MF and NM are set only where bash has it.
  miss="$(sed -E -e 's/^#.*//' -e 's/   # .*$//' -e '/"\$(MF|NM)" = 1 \]/s/mapfile//' -e 's/^MF=0; NM=0; if type mapfile //' "$DD" | grep -n -E '\$\{[A-Za-z_0-9]+(,,|\^\^|@[A-Za-z])|declare -A|local -A|mapfile|readarray|wait -n|coproc |\|&|&>>|;;&|;&$|EPOCH(SECONDS|REALTIME)|globstar|lastpipe|read -[a-z]*[Ni] ' | cut -c1-60
    grep -n -E '%\([^)]*\)T' "$DD" | grep -v -F '[ -n "$PT" ]' | cut -c1-60)"
  none "ddctl uses no syntax that bash 3.2 lacks (a scan, not a run on bash 3.2)" "$miss"
  miss="$(for x in $DOCS; do awk '/^```/{c=!c; next} !c' "$x" | sed 's/`[^`]*`//g' | grep -n -i -E "(^|[^a-z])(don't|doesn't|can't|won't|isn't|aren't|it's|that's|you're|we're|they're|let's)([^a-z]|$)|;" | sed "s|^|$(basename "$x"): |" | cut -c1-70; done)"
  none "the skills and the README hold no contraction and no semicolon outside code" "$miss"
  none "each ddctl example in the skills and the README runs without a usage error" "$(examples)"
  # A cap on the size of each text file (2.0.0): text that only grows costs each session that loads it. The files that most chats load have a lower cap (2.2.1)
  miss="$(for f in "$CORE" $REFS; do case "${f##*/}" in SKILL.md) x=4600;; undo.md) x=6000;; work.md) x=9000;; protocol.md) x=11000;; cloud.md) x=4000;; plan.md) x=5000;; records.md|limits.md|transfer.md) x=7500;; team-chat.md) x=8500;; team.md) x=13800;; *) x=13000;; esac; k="$(wc -c < "$f" | tr -d ' ')"
      [ "$k" -le "$x" ] || echo "${f##*/} has $k bytes, the limit is $x"; done)"
  none "each skill file is at or below its size limit" "$miss"
  miss="$(grep -h -o -E '`[^`]*`' $DOCS | tr -d '`' | grep -o -E 'mcp__[A-Za-z_-]+|device_[a-z_]+|get_device_info|[A-Z][a-z]+([A-Z][a-z]+)+' | sort -u | while read -r x; do grep -q -F -- "\`$x\`" "$APPF" 2>/dev/null || echo "$x"; done)"
  none "each tool of the app that the texts name is in the app facts file" "$miss"
  x="$(mktemp -d "${TMPDIR:-/tmp}/ddcl.XXXXXX")"; DD_ROOT="$x/Durable-Dispatch" bash "$DD" init-root "$x/Durable-Dispatch" >/dev/null 2>&1
  miss="$(DD_ROOT="$x/Durable-Dispatch" bash "$DD" prefs --classes 2>/dev/null | { n=0; while read -r k v; do n=$((n+1)); grep -q "^| \`$k\` | .* | $v |\$" "$README" || echo "$k=$v"; done
      [ "$n" -eq "$(printf '%s\n' $keys | grep -c .)" ] || echo "prefs --classes gives $n lines"; })"; rm -rf -- "$x"
  none "the README gives the class of each setting as ddctl does" "$miss"
  # Since 2.0.0 the plugin has a short README.md, which the plugin directory shows as the description of the plugin
  same "the listing names the version of the plugin" "$(sed -n 's/^Version \([0-9][0-9A-Za-z.-]*[0-9A-Za-z]\)\. .*/\1/p' "$LISTING" | head -1)" "$(sed -n 's/.*"version": "\(.*\)".*/\1/p' "$P/.claude-plugin/plugin.json")"
  miss="$(sed -n 's/^| `\([a-z_]*\)` | \([^|]*\) | .*/\1 | \2/p' "$LISTING" | while IFS= read -r x; do case "$x" in *_*|mode*) grep -q -F "| \`${x%% |*}\` | ${x#*| } |" "$README" || echo "$x";; esac; done
      [ "$(grep -c '^| `[a-z_]*` | ' "$LISTING")" -ge 5 ] || echo "the listing has no settings table"; grep -q "holds $(printf '%s\n' $keys | grep -c .) settings" "$LISTING" || echo "the number of settings is wrong")"
  none "the listing gives the number of settings and the defaults that the README gives" "$miss"
  miss="$(for x in $([ ! -d "$P/hooks" ] || echo hook) "agent" "ddctl" "scheduled task" "no network connection"; do grep -q -F "$x" "$LISTING" || echo "$x"; done
      [ "$(sed '/^```/,/^```/d' "$LISTING" | wc -w)" -ge 40 ] || echo "fewer than 40 words"; [ -f "$P/LICENSE" ] || echo "no LICENSE")"
  none "the listing says what the plugin runs, and the plugin has a license" "$miss"
  # The warning about usage is in each version (the user, 2026-12-25), and it names the features that this version has
  # The user, 2026-12-26: a worker chat asks for its permissions only at its start, and only the main chat speaks with the user
  miss="$(x="$(grep 'pastes: "Join the team of project' "$K/references/team.md")"; for w in 'Rename this chat' 'ask me for each permission that you expect to need' 'After that, ask me nothing'; do case "$x" in *"$w"*) ;; *) echo "team.md: the prompt for a worker chat does not say: $w";; esac; done
    for w in '**The main chat is your only way to the user.**' '## Setup: ask for all permissions now' '**A permission that you missed.** Show no card.'; do grep -q -F "$w" "$K/references/team-chat.md" || echo "team-chat.md does not say: $w"; done)"
  none "a worker chat asks for its permissions at its start, and only the main chat speaks with the user" "$miss"
  miss="$(for f in "$LISTING" "$README"; do x="$(grep '^> \*\*Before you use it: some features use a lot more of your plan\.\*\*' "$f")"; [ -n "$x" ] || { echo "${f##*/} has no warning about usage"; continue; }
      for w in "Long runs" "parallel agents" $(grep -q '^cmd_team()' "$DD" && echo teams) $(grep -q '^cmd_turbo()' "$DD" && echo Turbo) "raise your usage dramatically" "does not suit every project"; do case "$x" in *"$w"*) ;; *) echo "${f##*/}: the warning does not name $w";; esac; done; done)"
  none "the listing and the guide warn about usage, and name each costly feature" "$miss"
  miss="$(for f in "$LISTING" "$README" "$P/NOTICE.md" "$P/.claude-plugin/plugin.json"; do grep -q 'rsilverblood' "$f" || echo "${f##*/} does not name the author"; done; grep -rn 'Copyright (C) 2026' "$P" --include=*.md | grep -v 'Copyright (C) 2026 rsilverblood' | cut -c1-90)"
  none "each file names the author in one way" "$miss"
  # The extra plugin with the hook (2.3.0) stands beside plugin/ in the repository. It is a plugin of its own, so that nobody gets a hook without a choice
  local as="$P/../autosave" n; n="$(sed -n 's/^ *"version": "\(.*\)".*/\1/p' "$P/.claude-plugin/plugin.json")"
  miss="$([ ! -e "$P/hooks" ] || echo "the main plugin has a hook"; grep -q "\"version\": \"$n\"" "$as/.claude-plugin/plugin.json" || echo "the extra plugin has another version"; grep -q "^Version $n\. " "$as/README.md" || echo "its README has another version"
      [ "$(cd "$as" 2>/dev/null && find . -type f | LC_ALL=C sort | tr '\n' ' ')" = "./.claude-plugin/plugin.json ./LICENSE ./NOTICE.md ./README.md ./hooks/hooks.json ./hooks/save-before-edit.sh " ] || echo "the extra plugin has other files"
      cmp -s "$P/LICENSE" "$as/LICENSE" && cmp -s "$P/NOTICE.md" "$as/NOTICE.md" || echo "its license texts are not the ones of the plugin"; grep -q 'Experimental' "$as/README.md" || echo "its README does not say that it is experimental"
      if grep -n -E 'curl|wget|/dev/tcp|(^|[^a-z])rm ' "$as/hooks/save-before-edit.sh"; then echo "the hook deletes or uses the network"; fi)"
  none "the extra plugin with the hook has the version of the plugin, its license texts and only its own files" "$miss"
  x="$(sed -n 's/^ALL_FILES=\([0-9]*\); ALL_MB=\([0-9]*\) .*/\1 files and \2 MB/p' "$DD")"
  miss="$([ -n "$x" ] || echo "ddctl has no limit for a whole folder"; for f in "$LISTING" "$README" "$K/references/undo.md" "$K/references/help.md"; do grep -q -F "$x" "$f" || echo "${f##*/} does not give $x"; done)"
  none "the texts give the limits of a saved folder as ddctl does" "$miss"
  # The functions of ddctl stand in the order in which commands need them: an early exit before a function that a command can reach would break that command
  if [ -f "$HERE/order.py" ] && command -v python3 >/dev/null; then miss="$(python3 "$HERE/order.py" "$DD" --check 2>&1 | grep 'is defined after')"; else miss="order.py or python3 is missing"; fi
  none "no command of ddctl ends before a function that it can reach" "$miss"
}

if [ "$PROVE" = 0 ]; then echo "SELF-CHECK of $P"; checks; echo "RESULT: $PASS passed, $FAIL failed"; [ "$FAIL" -eq 0 ]; exit; fi

# --prove: one planted defect for each check. Line format: CHECK NAME ~~ FILE (from the plugin folder) ~~ sed program
DEFECTS="$(cat <<'DEFECTS_END'
the install reference names the version of the script ~~ skills/durable-dispatch/references/install.md ~~ s/^- Version: `ddctl .*`$/- Version: `ddctl 0.0.1`/
the resume check looks for the version of the script ~~ skills/durable-dispatch/references/records.md ~~ s/does not print `ddctl [0-9.]*`/does not print `ddctl 0.0.1`/
the README names the version of the script ~~ GUIDE.md ~~ s/helper script ddctl [0-9.]*[0-9]/helper script ddctl 0.0.1/
the help text of ddctl names its own version ~~ skills/durable-dispatch/scripts/ddctl ~~ s/^ddctl [0-9.]*: helper for/ddctl 0.0.1: helper for/
the README names the version of the plugin ~~ .claude-plugin/plugin.json ~~ s/"version": "[^"]*"/"version": "0.0.1"/
the hash in the install reference is the hash of the script ~~ skills/durable-dispatch/scripts/ddctl ~~ $s/$/ /
the plugin holds one copy of the script ~~ skills/durable-dispatch/references/install.md ~~ $s/$/\nDDCTL_VERSION=0.0.1/
the line count in the install reference is the line count of the script ~~ skills/durable-dispatch/references/install.md ~~ s/^- Size: [0-9]* lines/- Size: 7 lines/
the install reference names the size of the script in KB once, and it is right ~~ skills/durable-dispatch/references/install.md ~~ s/it is too large (see "Size" above)/it is about 100 KB/
each ddctl command that the skills and the README name is a command of ddctl ~~ GUIDE.md ~~ $s/$/ Run `ddctl frobnicate` now./
each option that the skills and the README name is in ddctl or in a test script ~~ skills/durable-dispatch/SKILL.md ~~ $s/$/ Add `--no-such-option`./
each setting of ddctl has a row in the README ~~ GUIDE.md ~~ /^| `stale_days` /d
each setting of ddctl has a row in the protocol skill ~~ skills/durable-dispatch/references/preferences.md ~~ /^| `route_min_files` /d
each setting in the tables of the README and the protocol skill is a setting of ddctl ~~ GUIDE.md ~~ s/^| `stale_days` /| `stale_weeks` /
each default in the README is the default of ddctl ~~ GUIDE.md ~~ s/^| `stale_days` | 3 |/| `stale_days` | 5 |/
each kind of index line is in ddctl and in the table of index-lines.md ~~ skills/durable-dispatch/references/index-lines.md ~~ s/`PURGE_ASK`/`PURGE-ASK`/
each line of ddctl monitor is in ddctl and has a row in the long-run reference ~~ skills/durable-dispatch/references/long-runs.md ~~ /^| `WATCHDOG_STALE` |/d
each result event of ddctl has a row in results.md ~~ skills/durable-dispatch/references/results.md ~~ /^| `CORRECTION` |/d
each exit code of ddctl is in the list of work.md ~~ skills/durable-dispatch/references/work.md ~~ s/, 7 a time limit is reached/, a time limit is reached/
the listing, the guide, the setup page and the notice say: experimental, no warranty, no liability, make a backup ~~ README.md ~~ s/EXPERIMENTAL\. Use it/Use it/; s/is an experiment, and/is/
the listing, the guide, the setup page and the notice say: experimental, no warranty, no liability, make a backup ~~ README.md ~~ 4s/^/## Install\n/
the listing, the guide, the setup page and the notice say: experimental, no warranty, no liability, make a backup ~~ NOTICE.md ~~ s/is NOT LIABLE/is responsible/
the listing, the guide, the setup page and the notice say: experimental, no warranty, no liability, make a backup ~~ SETUP.md ~~ s/ The undo of the plugin does not replace a backup\.//
each picture that a text names exists, and SETUP.md shows each picture ~~ skills/durable-dispatch/references/all-settings.md ~~ s/`6-create-and-edit-files\.svg`/`6-create-files.svg`/
each picture that a text names exists, and SETUP.md shows each picture ~~ SETUP.md ~~ /7-instructions\.svg/d
each picture that a text names exists, and SETUP.md shows each picture ~~ assets/setup/4-sync.svg ~~ s/<title>/<metadata>x<\/metadata><title>/
each setting that the guided setup names is a setting of ddctl ~~ skills/durable-dispatch/references/all-settings.md ~~ s/`max_workers`/`max_worker`/
the skills and the README hold no contraction and no semicolon outside code ~~ SETUP.md ~~ 3s/$/ It doesn't matter./
SKILL.md names each reference file, and each file that it names exists ~~ skills/durable-dispatch/SKILL.md ~~ s/`links\.md`, //
SKILL.md names each reference file, and each file that it names exists ~~ skills/durable-dispatch/SKILL.md ~~ s/`team-chat\.md`/`team-chats.md`/
each part of a skill file that another text cites exists ~~ skills/durable-dispatch/references/records.md ~~ s/^## Waits$/## Pauses/
each part of a skill file that another text cites exists ~~ skills/durable-dispatch/references/work.md ~~ s/^## Roles$/## Kinds/
each section of protocol.md that another text cites exists ~~ skills/durable-dispatch/references/protocol.md ~~ s/^## 4\. /## 14. /
each file that the skills and the README name exists ~~ GUIDE.md ~~ $s/$/ See `tests\/no-such-file.sh`./
each skill has the name of its folder ~~ skills/durable-dispatch/SKILL.md ~~ 2s/^name: .*/name: other-name/
the README and the install reference give the same number of checks ~~ GUIDE.md ~~ s/# [0-9]* checks/# 5 checks/
the README gives the number of broken copies in mutate.sh ~~ GUIDE.md ~~ s/# [0-9]* broken copies/# 5 broken copies/
the install reference gives the number of broken copies in mutate.sh ~~ skills/durable-dispatch/references/install.md ~~ s/breaks [0-9]* copies/breaks 5 copies/
the README gives the size of each skill ~~ GUIDE.md ~~ s/^\(| `references\/protocol.md` | .* | about \)[0-9]* KB/\1999 KB/
ddctl uses no syntax that bash 3.2 lacks (a scan, not a run on bash 3.2) ~~ skills/durable-dispatch/scripts/ddctl ~~ $s/$/\nlower(){ echo "${1,,}"; }/
ddctl uses no syntax that bash 3.2 lacks (a scan, not a run on bash 3.2) ~~ skills/durable-dispatch/scripts/ddctl ~~ $s/$/\nrows2(){ mapfile -t X < "$1"; }/
ddctl uses no syntax that bash 3.2 lacks (a scan, not a run on bash 3.2) ~~ skills/durable-dispatch/scripts/ddctl ~~ $s/$/\nclock2(){ printf -v CLK '%(%s)T' -1; }/
the skills and the README hold no contraction and no semicolon outside code ~~ GUIDE.md ~~ $s/$/ It doesn't matter./
each ddctl example in the skills and the README runs without a usage error ~~ GUIDE.md ~~ $s/$/ Run `ddctl claim <id> <job>` now./
each skill file is at or below its size limit ~~ skills/durable-dispatch/references/cloud.md ~~ s/^/                                                                                                    /
each tool of the app that the texts name is in the app facts file ~~ skills/durable-dispatch/SKILL.md ~~ $s/$/ Use `device_teleport` now./
the README gives the class of each setting as ddctl does ~~ GUIDE.md ~~ s/^\(| `stale_days` | .* | \)signaled |$/\1enforced |/
the listing names the version of the plugin ~~ README.md ~~ s/^Version [0-9][0-9.]*[0-9]\./Version 0.0.1./
the listing gives the number of settings and the defaults that the README gives ~~ README.md ~~ s/^| `mode` | eco |/| `mode` | fast |/
the listing gives the number of settings and the defaults that the README gives ~~ README.md ~~ s/holds [0-9]* settings/holds 7 settings/
the listing says what the plugin runs, and the plugin has a license ~~ README.md ~~ s/no network connection/a network connection/
a worker chat asks for its permissions at its start, and only the main chat speaks with the user ~~ skills/durable-dispatch/references/team.md ~~ s/ After that, ask me nothing: the main chat speaks for you\.//
a worker chat asks for its permissions at its start, and only the main chat speaks with the user ~~ skills/durable-dispatch/references/team-chat.md ~~ s/ Show no card\. Take the first way/ Take the first way/
the listing and the guide warn about usage, and name each costly feature ~~ README.md ~~ s/^> \*\*Before you use it:.*/> Use it./
the listing and the guide warn about usage, and name each costly feature ~~ GUIDE.md ~~ s/teams of chats and Turbo Mode can raise/teams of chats can raise/
each file names the author in one way ~~ NOTICE.md ~~ s/^Copyright (C) 2026 rsilverblood/Copyright (C) 2026 Somebody/
the extra plugin with the hook has the version of the plugin, its license texts and only its own files ~~ ../autosave/.claude-plugin/plugin.json ~~ s/"version": "[^"]*"/"version": "0.0.1"/
the extra plugin with the hook has the version of the plugin, its license texts and only its own files ~~ ../autosave/hooks/save-before-edit.sh ~~ $s/$/; curl x/
the texts give the limits of a saved folder as ddctl does ~~ skills/durable-dispatch/references/undo.md ~~ s/300 files and 30 MB/200 files and 30 MB/
no command of ddctl ends before a function that it can reach ~~ skills/durable-dispatch/scripts/ddctl ~~ /^bytes_of(){/,/^}/{H;d};$G
DEFECTS_END
)"
# ONLY="part of a check name": plant only the defects of these checks, for example after a change of one check
if [ -n "${ONLY:-}" ]; then DEFECTS="$(printf '%s\n' "$DEFECTS" | grep -F -- "$ONLY")"; fi
# Each planted defect goes on record before it exists (rule for deliberate faults, 2026-12-26). It exists only in a copy in a temporary folder
FAULTS="${FAULTS:-$HERE/FAULTS.csv}"; mapfile -t fl < <(printf '%s\n' "$DEFECTS" | awk -F' ~~ ' 'NF>=3{print $2}' | sort -u | sed "s|^|$P/|")
n="$(printf '%s\n' "$DEFECTS" | awk -F' ~~ ' 'NF>=3{ f=$2; sub(/.*\//,"",f); p=$3; for(i=4;i<=NF;i++) p=p " ~~ " $i; print "the plugin disagrees with itself ~~ " $1 " ~~ " f " ~~ sed: " p " ~~ (the result of that sed program)" }' | perl "$HERE/faultlog.pl" "$FAULTS" "selfcheck.sh --prove" "prove that the named check can fail" "a new folder ddself.* in the temporary folder, deleted at the end" "${fl[@]}")" || { echo "selfcheck.sh: refusing: the record of the planted defects was not written to $FAULTS" >&2; exit 2; }
echo "RECORD: ${n%% *} deliberate defects are on record in $FAULTS, before the first one is planted"
W="$(mktemp -d "${TMPDIR:-/tmp}/ddself.XXXXXX")" || exit 2; trap 'rm -rf -- "$W"' EXIT
clean="$(bash "$0" "$P")"; printf '%s\n' "$clean" | tail -n 1 | grep -q ', 0 failed$' || { echo "the plugin must pass the self-check first:"; printf '%s\n' "$clean" | grep FAIL; exit 1; }
total="$(printf '%s\n' "$clean" | grep -c '^  ok   ')"; n=0; caught=0
while IFS= read -r l; do [ -n "$l" ] || continue; n=$((n+1)); name="${l%% ~~ *}"; l="${l#* ~~ }"; f="${l%% ~~ *}"; prog="${l#* ~~ }"
  rm -rf "$W/p" "$W/autosave"; cp -R "$P" "$W/p"; cp -R "$P/../autosave" "$W/autosave"; sed -i "$prog" "$W/p/$f"
  if cmp -s "$P/$f" "$W/p/$f"; then echo "  NOT_PLANTED $name"; continue; fi
  out="$(bash "$0" "$W/p")"
  if printf '%s\n' "$out" | grep -q -F "  FAIL $name"; then caught=$((caught+1)); echo "  caught   $name"; else echo "  MISSED   $name"; fi
done <<< "$DEFECTS"
missing="$(printf '%s\n' "$clean" | sed -n 's/^  ok   //p' | while IFS= read -r c; do printf '%s\n' "$DEFECTS" | grep -q -F "$c ~~ " || echo "$c"; done)"
[ -z "$missing" ] || [ -n "${ONLY:-}" ] || { echo "checks with no planted defect:"; printf '%s\n' "$missing" | sed 's/^/  /'; }
rm -rf -- "$W"; [ -e "$W" ] || printf '%s\n' "selfcheck-$(date -u +%Y%m%d%H%M%S),REMOVED,$(date -u +%Y-%m-%dT%H:%M:%SZ),,selfcheck.sh --prove,,,,,,each copy with a planted defect is deleted: $caught of $n were caught,,," >> "$FAULTS"; perl "$HERE/faultlog.pl" --xlsx "$FAULTS"
echo "PROVE: $caught of $n planted defects caught by their named checks. The self-check has $total checks."
# A check can have more than one planted defect. The list of checks with no planted defect must be empty
[ "$caught" -eq "$n" ] && { [ -n "${ONLY:-}" ] || { [ "$n" -ge "$total" ] && [ -z "$missing" ]; }; }

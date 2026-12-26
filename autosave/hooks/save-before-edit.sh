#!/usr/bin/env bash
# Durable Dispatch autosave, a PreToolUse hook: it saves a file before Claude changes it with Write, Edit or NotebookEdit.
# The copy goes into the folder Durable-Dispatch through "ddctl keep ... --for REQUEST", so all edits of one request are one change for "undo".
# It never stops an edit: it always ends with exit code 0. When a file was not saved, it says so to the user and to Claude, because a
# protection that fails without a word is worse than none. It reads the hook data on standard input, sends nothing, and writes only through ddctl
# (and one empty file for a session in the data folder of this plugin, so that a message about the setup comes one time).
# Idea to save before each edit: the plugin checkpoint (MIT). This code is our own. SPDX-License-Identifier: GPL-3.0-only
set -u; export LC_ALL=C; unset CDPATH
say(){ local m="$1"; m="${m//\\/\\\\}"; m="${m//\"/\\\"}"; m="Durable Dispatch autosave: ${m//[[:cntrl:]]/ }"
  printf '{"systemMessage":"%s","hookSpecificOutput":{"hookEventName":"PreToolUse","additionalContext":"%s"}}\n' "$m" "$m"; exit 0; }
once(){ # once KIND TEXT: a message that comes one time for each session
  local d="${CLAUDE_PLUGIN_DATA:-}" f; if [ -n "$d" ]; then f="$d/said-$1-${sid//[!A-Za-z0-9-]/}"; [ ! -e "$f" ] || exit 0; { mkdir -p -- "$d" && : > "$f"; } 2>/dev/null; fi; say "$2"; }
value(){ # value KEY -> V: the text of the first "KEY":"..." in the hook data. Quotes inside of a text are \", so a file text that looks like a key does not count
  local r re="\"$1\":[[:space:]]*\"(([^\"\\\\]|\\\\.)*)\""; V=""; r="${j:0:4000}"
  if ! [[ $r =~ $re ]]; then [ "${#j}" -gt 4000 ] || return 1; r="$(printf '%s\n' "$j" | grep -o -E -- "$re" | head -n 1)"; [[ $r =~ $re ]] || return 1; fi; V="${BASH_REMATCH[1]}"   # a long text comes before the name: grep finds it fast
  V="${V//\\\\/$'\001'}"; V="${V//\\\"/\"}"; V="${V//\\\//\/}"; case "$V" in *\\*) V=""; return 1;; esac; V="${V//$'\001'/\\}"; }   # a control character in a name: no name for us
slash(){ case "$V" in [A-Za-z]:\\*|\\\\*) V="${V//\\//}";; esac; }   # C:\a\b -> C:/a/b, which Git Bash can open
real(){ REAL=""; if cd -- "$1" 2>/dev/null && cd -P . 2>/dev/null; then REAL="$PWD"; cd -- "$here" 2>/dev/null || :; fi; [ -n "$REAL" ]; }   # real DIR -> REAL: its real path, with no sub-shell, because each one costs 10 to 20 ms on Windows
here="$PWD"; j="$(cat)"; sid=none; ! value session_id || sid="$V"
value file_path || value notebook_path || say "the name of a file could not be read, so this file was not saved before the change, and an undo cannot bring it back."
slash; f="$V"; key="$sid"; ! value prompt_id || key="$V"; key="${key//[!A-Za-z0-9._-]/}"; key="${key:0:64}"
dd="${DURABLE_DISPATCH_DIR:-${HOME:-}/Durable-Dispatch}"; V="$dd"; slash; dd="$V"
[ -f "$dd/bin/ddctl" ] && [ -f "$dd/.ddctl-root" ] || once setup "there is no folder Durable-Dispatch with its script in your user folder, so no file is saved before a change. Do the setup first: /ddsetup of the plugin durable-dispatch."
V="${CLAUDE_PROJECT_DIR:-}"; [ -n "$V" ] || value cwd || :; slash; [ -n "$V" ] && real "$V" || say "$f was not saved before this change, because the project folder was not found. An undo cannot bring it back."; root="$REAL"
d="${f%/*}"; rest="${f##*/}"; while [ -n "$d" ] && [ ! -d "$d" ]; do rest="${d##*/}/$rest"; case "$d" in */*) d="${d%/*}";; *) d="";; esac; done; real "${d:-/}" || :; f="$REAL/$rest"
real "${HOME:-/}" || :; home="$REAL"; case "$f" in "$home"/.claude/*) exit 0;; */Durable-Dispatch/*) real "$dd" || :; case "$f" in "$REAL"/*) exit 0;; esac;; esac   # the files of Claude Code itself, and the records
[ "$root" != "$home" ] && [ "${#root}" -gt 3 ] || once home "this session runs in your user folder or on a whole drive, so no file is saved before a change. Start it in the folder of one project."
case "${OSTYPE:-}" in msys*|cygwin*|darwin*) shopt -s nocasematch;; esac   # these systems see no difference between A and a in a name
case "$f" in "$root"/*) rel="${f:$((${#root} + 1))}";; *) once outside "files outside of the project folder are not saved before a change, so an undo cannot bring them back. This is the first one: $f";; esac; shopt -u nocasematch
out="$(bash "$dd/bin/ddctl" keep "$root" "./$rel" --for "$key" 2>&1)"; rc=$?
case "$out" in *NOT_KEPT*) say "$rel has a protected name, so it was not saved before this change, and an undo cannot bring it back.";; esac
if [ "$rc" -ne 0 ]; then case "$out" in *"unknown option --for"*) say "$rel was not saved before this change, because ddctl is too old. Update it: /ddsetup of the plugin durable-dispatch.";; esac
  say "$rel was not saved before this change, so an undo cannot bring it back. Reason: ${out##*$'\n'}"; fi
case "$out" in *MANY_POINTS*) say "there are many saved changes now. Ask Claude: How large are the records of Durable Dispatch?";; esac
exit 0

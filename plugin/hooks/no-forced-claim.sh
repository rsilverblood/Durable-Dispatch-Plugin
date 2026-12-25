#!/usr/bin/env bash
# PreToolUse hook (experimental): stops a forced claim of durable-dispatch work by Claude.
# A forced claim takes work from a session that may still run it, so only the user runs it, in a terminal.
# The hook reads the tool call (JSON) on stdin, writes nothing to disk and sends nothing. It blocks no other command.
# It looks for a real call: ddctl, then claim with its 4 arguments (project, job, holder, minutes), then --force, all in
# one command. An argument is a plain word or a quoted text. Text that only mentions the words goes on, and so does --force
# of another command. Before 2.0.0 the hook also blocked such text, for example a document about the plugin.
# Exit 2 blocks the call, and Claude reads the text on stderr. In each other case, and on an error, the call goes on (exit 0).
if tr -d '\n' 2>/dev/null | grep -q -E "ddctl.*claim(( |[\\]{2}[\\]n)+([-A-Za-z0-9_./~:=@%+,{}$]|[\\]\"[^\"\\]*[\\]\"|'[^']*')+){4,}( |[\\]{2}[\\]n)+--force" 2>/dev/null; then
  echo "durable-dispatch: Claude does not run a forced claim (claim --force). It takes work from a session that may still run it. Tell the user which job is held, and let the user decide." >&2
  exit 2
fi
exit 0

#!/usr/bin/env bash
# PreToolUse hook (experimental): stops a forced claim of durable-dispatch work by Claude. A forced claim takes work from a
# session that may still run it, so only the user runs it, in a terminal. The hook reads the tool call as JSON on stdin.
# It fails open: on any error it exits 0, and the tool call goes on. Exit 2 blocks the call, and Claude reads stderr.
input="$(cat 2>/dev/null)" || exit 0
case "$input" in
  *ddctl*claim*--force*)
    echo "durable-dispatch: Claude does not run a forced claim (claim --force). It takes work from a session that may still run it. Tell the user which job is held, and let the user decide." >&2
    exit 2;;
esac
exit 0

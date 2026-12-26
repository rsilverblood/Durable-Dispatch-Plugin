Read this file at a `RESULT_DUE` line, and before the first `ddctl result` or `ddctl results` of a chat. This file names the events, and it gives how to record and who may read.

# Real-world results: how to record and read

This record shows when the plugin helped and when it missed. It is off by default: after `RESULTS_OFF`, add nothing. Add one entry for each event that ddctl cannot see. Read the folder only with `ddctl results`, and only to measure the plugin.

The folder `Durable-Dispatch/real-world-results` has one file for each chat: `<chat id>.md`. Each entry is one event. Record each event with:

`ddctl result <chat id> <EVENT> "<what happened>" --did "<what the plugin did>" --project <id> --session <link> --needed yes|no|unknown`

| EVENT | When |
|---|---|
| `RESTART_RECOVERED` | The cloud workspace restarted, and the work continued from the records. |
| `INTERRUPTION_RESUMED` | Work that stopped early continued, or was recovered, from its records. |
| `YIELD_CONTINUED` | A new agent continued a yielded job or task. |
| `GUARD_REFUSED` | ddctl refused a harmful step (exit 3, 4 or 6, a protected name, a secret, a test delete), not your own bad input. |
| `ROLLBACK` | A rollback or a restore put the files back after a failed test. |
| `TRANSFER_CAUGHT` | A hash check after a file transfer found a damaged or old copy, and the resend fixed it. |
| `MISS` | Work was lost, or a plugin rule failed. Say what, and how much. |
| `OTHER` | Another real help. |
| `CORRECTION` | An earlier entry is wrong, in any chat. |

- **Chat id.** Use the id of this chat when the session shows it. Otherwise use `CLAUDE_CODE_SESSION_ID`: run `echo "$CLAUDE_CODE_SESSION_ID"` in the shell of your cloud workspace, not in `device_bash`. If neither exists, use `unknown-<UTC date and time>-<holder>`. Use one id for the whole chat. Add a link to this session with `--session` when you have one.
- **What to write.** Only what happened, in general words: the kind of stop, how long it lasted, what the records held, and how many files or steps were saved or lost. No task text, no file content and no secret. Each of the two texts takes at most 600 characters: ddctl refuses a longer one.
- **Who writes.** A chat writes only its own file, and only with `ddctl result`. It never changes or removes an entry, its own or another chat's. A wrong entry gets a `CORRECTION` entry in the file of the chat that finds the fault:

  `ddctl result <chat id> CORRECTION "<what is wrong, and what is right>" --corrects "<time> <EVENT>" [--in-chat <chat id of the wrong entry>] [--event <right EVENT, or NONE>] [--needed <right answer>]`

  - Give the time and the event of the wrong entry as its heading shows them, such as `"2026-11-30T03:37Z MISS"`. When that file has more than one entry with this time and event, add the number of the entry: `"2026-11-30T03:37Z MISS 2"` is the second. With no number, the correction applies to each of them.
  - `--in-chat` names the chat of the wrong entry, when it is not this chat.
  - `--event` gives the right event. `NONE` means that the entry is no event of the plugin: the summary does not count it.
  - `--needed` gives the right answer of `--needed` (see "Needed").
  - The summary applies the correction. When two corrections change the same entry, the later one wins. The wrong entry stays as it is.
  - A correction with no `--corrects` is text only: it changes no count. Use it only when no count is wrong.

  With `real_world_results: off` in the settings, ddctl records nothing and prints `RESULTS_OFF`: go on with the work.
- **Who reads, and why.** Any chat may read every file in this folder, the files of other chats included, but only to measure the real-world effect and performance of the plugin: for example, to count restarts that lost no work, to find a rule that missed, or to test a change to the plugin against what happened in real chats. Say what you measure: `ddctl results --summary --purpose "<what you measure>" --chat <chat id>` gives the counts, and `ddctl results --show [<chat id>] --purpose "<what you measure>" --chat <chat id>` prints the entries. ddctl writes each read into `real-world-results/READS.log`, so the user can see who read what and why. The setting `results_reading` can limit this. With `ask`, ask the user first, and add `--user-asked` only after the user's yes in this chat. With `never`, ddctl refuses the read: do not read.
- **Not a memory.** Use the entries only to measure the plugin: not to learn about the user, a project or a task, and not as input to the work of a task. The folder must not become a way around the memory and preferences features of the Claude app. If it is not certain that a read serves only that measurement, ask the user first.
- **Needed.** `--needed` answers one question: were the records necessary for what happened? `yes`: without them, work was lost or done again. `no`: the session had all that it needed without them. `unknown`: you cannot tell. Answer `no` when it is true. The measure needs honest counts, and an entry with `no` is as useful as one with `yes`.
- When ddctl cannot be reached (no computer and no Durable-Dispatch folder), skip the entry.

# What ddctl records by itself

ddctl writes one line into `real-world-results/AUTO.log` for each event below, at the moment that it happens. A line holds the time, the code, and codes and counts: the project, the job, the holder, minutes, a number of files. It never holds task text or file content. You do not write these lines, and you do not record a second entry for them, with one exception: `RESULT_DUE`.

| Code | ddctl writes it when |
|---|---|
| `HANDOFF_APPLIED` | `finish` with exit code 0 ends a job that another session made. |
| `HANDOFF_TAKEN` | `task take` takes a task that a session handed off. |
| `INTERRUPTION_RESUMED` | `task take`, `task start` with the same text, or `claim` takes work whose lease ran out. |
| `YIELD_CONTINUED` | `task take` or `claim` takes yielded or waiting work. |
| `RESTART_SEEN` | the `--boot` value of a holder is new (`references/cloud.md`, "How to see a restart"). |
| `APPLY_RECOVERED` | `recover --fix` ends: `verdict=partial`, `none` or `all`. |
| `ROLLBACK`, `RESTORED` | `rollback` or `restore` puts project files back. |
| `TRANSFER_CAUGHT` | `seal` or `accept` finds a job file that does not match its hash. |
| `CHECKPOINT_SAVED`, `CHECKPOINT_USED` | `ddctl saved <work>` and `ddctl saved <work> --used` (`references/transfer.md`). |
| `GUARD_REFUSED` | ddctl refuses a step. `why=` is `path`, `drift`, `held`, `accept`, `conflict` or `refused`. |
| `CHECKPOINT_MISSED`, `TIMER_OVERRUN`, `FORCED_CLAIM`, `FORCED_RELEASE` | a rule of the plugin was missed. |
| `TASK_DONE`, `TOKEN_LIMIT` | a task ends (with its number of calls and seconds), or the worker tokens pass the limit. |

**RESULT_DUE.** ddctl sees that an event happened. It cannot see if the records were necessary. After `INTERRUPTION_RESUMED`, `RESTART_SEEN`, `APPLY_RECOVERED`, `ROLLBACK`, `RESTORED` and `CHECKPOINT_USED`, ddctl prints a `RESULT_DUE:` line with the command to run. Add that one entry before your next step, with `--needed`.

**The summary.** `ddctl results --summary` counts the entries and the codes, with each correction applied. Its `CORRECTED:` line counts the entries that a correction changed (`entries`), the entries that it took out of the counts (`not_counted`), the corrections that are text only (`text_only`), and the corrections whose entry is not there (`unmatched`). Its `VALUE:` line gives three sums: `helped` (work went on from the records, or ddctl caught a damaged file), `refused` (ddctl stopped a step) and `missed` (a rule was missed). Its `NEEDED:` line counts the answers of `--needed`. ddctl sees only what passes through it: work that a session does with no ddctl command leaves no line.

**The missed saves.** ddctl writes `CHECKPOINT_MISSED` when a cloud or linked session runs a command `checkpoint_minutes` or more after its last step, with no `ddctl checkpoint` between them. It cannot see the tool calls of the session, so the gap can be work with no step, a wait, or a pause between two messages of the user. Each line has `minutes=` and `kind=`: `wait` when the session declared the wait with `ddctl wait` (a save was due before it), `gap` when it did not. Lines before ddctl 1.18.0 have no kind. Two lines of the summary split them:
- `MISSED_SAVES: total restart wait gap not_recorded`. `restart` counts the missed saves with a `RESTART_SEEN` of the same holder and project in the same minute: the workspace started again in the gap, so work that was only in the cloud workspace was at risk. Each of those also has a `RESULT_DUE` entry that says if work was lost.
- `MISSED_SAVE_MINUTES: under_10 10_to_29 30_up not_recorded`: the lengths of the gaps.

`ddctl results --show` with no chat id prints the entries of each chat, then the lines of `AUTO.log`.

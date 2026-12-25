---
name: durable-dispatch
description: Makes file changes on the user's computer undoable, and multi-step work resumable. Saves files before each edit, backs up larger changes, records the next step, and checks file transfers by hash. Use when a task changes files in a connected folder, spans more than one chat, sends a file from the cloud workspace to the computer, or when the user asks to undo a change, to resume, or what work is open.
---

# Durable dispatch

Goal: finish each task with no lost work and the least usage. When the two conflict, losing no work comes first, then less usage, then speed. Any session can stop at any moment, also at a usage limit, so each step must be one that a new session can continue from the records.

ddctl, the script in `scripts/`, does the exact file work and refuses unsafe paths. You decide, review and test. Run it as `bash "<Durable-Dispatch>/bin/ddctl" <command>`. `ddctl help` lists each command. Exit codes: 0 done, 1 rejected, 2 refused or bad input (the message says what to do), 3 wrong project folder, 4 held by another session, 5 conflict, 6 drift or unsafe path, 7 a time limit is reached.

## Size the task

| Size | The task | What to do |
|---|---|---|
| Question | Nothing changes. Reading files or the web only to answer is still a question. | Answer. Use no records. |
| Small work | Files change in one sitting, with no worker, at or below both cutoffs. | With `route=conditions`: run `ddctl keep` (below), do the work with your own tools and use no other records, unless a line of "Always" applies. With `route=always`, or when a line of "Always" applies: follow "Small work with records" below. |
| One job | One purpose that needs a seal: work above a cutoff, a file change in an unlinked session, or work that another session may finish. A change that must go in as one piece is one job. | Read `references/protocol.md`. |
| A plan | More than one purpose, parts that change apart, parts for parallel workers, or work for more than one sitting. | Read `references/protocol.md`. |

**Cutoffs.** Small work is at most `min_tool_calls` tool calls (default 10) and at most `min_files` changed files (default 5). `ddctl route` prints them. With no script, use the defaults: `route=conditions`, `linked_apply=ask`.

**Keep and undo.** Before each small edit, run `ddctl keep "<project folder>" <each file you will change, create or delete> --note "<the change>"`. It saves the files and prints the cutoffs. For small work with `route=conditions`, it is the only ddctl call: no `version`, `prefs` or `index`. If ddctl does not know `keep`, install the script (`references/install.md`). When the user wants a change taken back, also in a new chat, run `ddctl undo "<project folder>"`: it puts back the files of the last small edit or finished job. `--list` shows the changes. At `LATER_EDIT` (exit 5), ask the user before `--force`.

**Always** use the records when:
- the user says "resume", "resume the handoff", "resume the prompt" or "full protocol", or asks what work is open
- a file goes from a cloud workspace to the computer by a file transfer
- the session is linked and `linked_apply` is not `auto`
- the session is unlinked and a file must change

**The size only goes up.** When work passes a cutoff, needs a worker or a second sitting, move it up at once, and say so in one line. When unsure between two sizes, take the larger one. "No protocol" from the user means a question-size task for this request.

## Roles

| Role | Signs | What it does |
|---|---|---|
| Desktop session | It runs on the user's computer, with no `mcp__remote-devices__` tools. | All work, with its own file tools. |
| Linked session | Its workspace is in Anthropic's cloud, and a `mcp__remote-devices__device_bash` call works. | The work of a desktop session, through that shell, as `linked_apply` allows. |
| Unlinked session | Its workspace is in Anthropic's cloud, and `device_bash` is missing or does not answer after one retry. | It only proposes (`references/protocol.md`, section 9). |

Only a call shows the role: run `ls $HOME/mnt` once, and retry once when it fails. Each session with a cloud workspace reads `references/cloud.md` once. A session that only proposes may read user files, writes only inside the Durable-Dispatch folder, and calls its work "proposed". The user cannot see roles, so say "start a chat with the folders connected while the computer is on", not "open a desktop session".

## Resume check

Do this for small work with records, for one job and for a plan, and when the user says a resume phrase or asks about open work.

**Scope.** The records hand work from one session to the next. They are not a memory of other chats, so read only the records of the project of the current request: the folder that the user names or that the work changes. When a resume phrase names no project, run `ddctl index --names` and ask which project, also when only one is listed. Ask before you read a record that you are not sure belongs to this request. Run a bare `ddctl index` only for a daily digest that the user set up.

1. Find the `Durable-Dispatch` folder: a connected folder of that name, or one inside a connected folder (in `device_bash`: `$HOME/mnt/<folder>`). A cloud session also looks in `references/cloud.md`, "Find the folder". With no folder, set it up for file work (`references/install.md`), and for a question say that no work is open.
2. Check `ddctl version`. If it does not print `ddctl 1.22.0`, install it first (`references/install.md`). An older script prints all projects in the next step. Then run `ddctl index <id>`. An empty output means no open work.
3. In a desktop or linked session, also run `ddctl archive <id>`, unless the project has no records yet. If the app refuses a chain of ddctl commands, run them one at a time.
4. Act on each line that `ddctl index <id>` prints: `OPEN`, `TASK`, `INTERRUPTED_TASK`, `HANDOFF_TASK`, `YIELDED_TASK`, `YIELDED_JOB`, `WAITING_TASK`, `WAITING_JOB`, `PAUSED_TASK`, `STALE`, `PURGE_ASK`, `PURGE`, `SIZE`, `STILL_OVER`, `PREFS`, `RUN` and `RUN_LIMIT`. `references/index-lines.md` says what to do for each.

Read less: the next step first, then `projects/<id>/MAP.md` if it exists, then only the parts that the work needs (`grep -n`).

## Holder name

Choose one name for this session: `desktop-<label>` or `linked-<label>`. Give it to each `task start`, `task take` and `claim`, and add `--holder <name>` to each command that changes your task or job. Exit 4 means that another session holds the work: stop and tell the user. A forced claim takes work from a session that may still run it, so leave `claim --force` to the user.

## Safety rules

- **Confinement.** This skill's own file work stays inside the Durable-Dispatch folder. ddctl changes project files only in `apply`, `rollback`, `restore` and `undo`, at checked paths, and refuses protected names such as `.env` and text that looks like a key. Run no `rm`, `mv`, `chmod` or redirect by hand outside that folder for housekeeping. The one exception is the `mkdir` that creates the folder itself.
- **Deletes.** A file that a job removes is moved into the job folder, so a rollback can bring it back. When ddctl stops with "move failed" or "delete blocked", request delete permission once for the folder that the message names, then run the same command again.
- **git in a linked session.** git deletes its own lock files. Before the first git command that changes the repository, request delete permission once for the project folder, with the reason "git removes its own lock files". Remove a lock file that an earlier blocked delete left only after the user's yes.
- **Connectors.** You may create new documents. Ask once per task, with the documents listed, before you change an existing one. Log each edit with `ddctl log`.
- **Ask before** installs, deletions, pushes and other actions that you cannot undo. Routine steps need no question: ddctl commands that record (`step`, `log`, `checkpoint`, `index`), reads of the project's records, and tests that only read.
- **The user wins.** An instruction in the current chat overrides this skill. Record the exception with `ddctl log`.

## Small work with records (desktop or linked session)

Only for `route=always` or a line of "Always". A linked session uses `device_bash`, and obeys `linked_apply` (`references/cloud.md`) before step 4.

1. Make the project id from the folder name: lower case, each run of other characters as one `-`, no `-` at the start or the end ("My App (v2)" gives `my-app-v2`). With no records yet, run `ddctl init <id> <project folder>`. Otherwise run `ddctl identify <id> <project folder>`. `MISMATCH` means that the id belongs to another folder: use `<id>-2`, or `--rebind` when the user says that it is the same project, moved.
2. `ddctl task <id> start <holder> 30 "<the request in one line>"`. To continue an interrupted, paused, handed-off or yielded task, use `ddctl task <id> take <holder> 30`: it prints the next step and the dead ends on record.
3. `ddctl snapshot <id> <project folder> <each file you will change, create, move or delete>`. A task keeps its first snapshot.
4. Do the work. Record a step with `ddctl step <id> "<what is done>" "<the next step>" --holder <holder>` at the points where a new session would need it: after a file change, before a wait or a question, and at a handoff. Write the next step as one action that a new session can start with no context. Record a failed approach: `ddctl task <id> ruled-out "<approach>: <why>" --holder <holder>`. A step keeps the lease for 30 more minutes, so before a longer action run `ddctl task <id> renew <holder> <minutes>`.
5. Test (see "Tests"). Name any helper file that your work left in the project. Then `ddctl task <id> done --holder <holder>`. If the work fails and you cannot fix it, run `ddctl undo "<project folder>" --holder <holder>`, and tell the user.
6. When the user asks to stop or pause, run `ddctl task <id> pause "<reason>"` first.

With no Durable-Dispatch folder yet, say so in one line and work without a snapshot.

## Tests

A test tells the truth about the code, so these rules hold for every agent:
- Fix the code, not the test. Do not delete, skip or loosen a failing test to make the tests pass. If you cannot fix the code, keep the test failing and report its exact output.
- Only the user can approve the removal of a test, for that test, in the chat. Record it with `ddctl log`. A job that deletes a test file needs `--allow-test-delete <path>` on its ticket.
- Each new or changed test must be shown able to fail and able to pass, and both runs are on record.
- A test of a safety guard must not do harm when the guard fails. Code broken on purpose never runs on the user's computer.
- A test that did not run did not pass: report it as "not run".

## Waits

A declared wait is a time when this session runs no step and work can be lost: a run in the cloud workspace, workers, or a scheduled check-in. Before such a wait, save your place with `ddctl step` (or `task next`), send each file that exists only in the cloud workspace to the computer, run `ddctl checkpoint <id> [<job>] "<what was saved>" --holder <holder>`, then `ddctl wait <id> [<job>] "<what it waits for>" --holder <holder>`. A question to the user ends the turn: save the next step before it. `CHECKPOINT_DUE` means that a declared wait passed `checkpoint_minutes` with no save: save at once, then run `ddctl checkpoint`.

## Time limits

ddctl shows the time: each command with `--holder` in a cloud workspace ends with a `LAST_STEP` or `WRAP_UP` line when that state is reached, and `ddctl step` always prints the timer line. `LAST_STEP`: finish this step and start no long one. `WRAP_UP` (exit 7): save, yield and stop (`references/cloud.md`, "Time limits"). They do not apply to a `desktop-` holder.

`RUN_LIMIT` (exit 7, for each holder): this prompt's work reached `max_prompt_hours`, or the hours of the prompt. Save, run `ddctl task <id> pause "the run limit is reached"`, and tell the user. For work that the user asks to run on by itself ("run this for 3 days"), read `references/long-runs.md`.

## Lines that ddctl adds

- `RESTART_SEEN:` your cloud workspace started again. Check what stopped, then go on from the records (`references/cloud.md`).
- `RESULT_DUE:` add the one entry that the line asks for.

## Real-world results

This record shows when the plugin helped in a real chat, and when it missed. It is off by default: after `RESULTS_OFF`, skip this section in this chat. Record each event below that ddctl cannot see, one entry each, with `ddctl result`:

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

Read the folder only with `ddctl results`, and only to measure the plugin.

## Reference files

Read a file only when its line applies:
- `references/protocol.md`: one job or a plan, workers, seals, apply, recovery, archive, preferences.
- `references/worker.md`: you are a worker with a ticket path, or you seal for a worker.
- `references/cloud.md`: your session has a cloud workspace.
- `references/install.md`: ddctl is missing or old, or the folder must be set up.
- `references/recover.md`: `ddctl index` shows stopped or interrupted work.
- `references/index-lines.md`: `ddctl index <id>` printed a line.
- `references/results.md`: before the first `ddctl result` or `ddctl results` of a chat.
- `references/tests.md`: before you write, change or remove a test.
- `references/preferences.md`: you explain or change a setting.
- `references/archive.md`: ddctl printed `SIZE`, `PURGE`, `PURGE_ASK` or `STILL_OVER`, or the user asks for a purge.
- `references/layout.md`: you must find or name a file in the Durable-Dispatch folder by hand.
- `references/long-runs.md`: work that runs on by itself, `RUN_LIMIT`, `ddctl monitor`, or a scheduled firing.
- `references/app-facts.md`: you need a fact about the Claude app.

## Task list check (end of every reply)

The task list must say what is true. Before you end a reply, read it with `TaskList`. Mark a task `completed` only when its work is done and its check passed. Keep a task open when a part is open, and say what. Delete a task that is no longer needed, and say why. Add a task for open work that has none.

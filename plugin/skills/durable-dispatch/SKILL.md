---
name: durable-dispatch
description: Makes file changes on the user's computer undoable, and multi-step work resumable. Saves files before each edit, backs up larger changes, records the next step, and checks file transfers by hash. Use when a task changes files in a connected folder, spans more than one chat, sends a file from the cloud workspace to the computer, or when the user asks to undo a change, to resume, what work is open, to set up Durable Dispatch, or for chats that work together.
---

# Durable dispatch

Goal: finish each task with no lost work and the least usage. When the two conflict, losing no work comes first, then less usage, then speed. Any session can stop at any moment, so each step must be one that a new session can continue from the records.

ddctl, the script in `scripts/`, does the exact file work and refuses unsafe paths. Run it as `bash "<Durable-Dispatch>/bin/ddctl" <command>`. `ddctl help` lists each command. Exit codes: 0 done, 1 rejected, 2 refused or bad input (the message says what to do), 3 wrong project folder, 4 held by another session, 5 conflict, 6 drift or unsafe path, 7 a time limit is reached.

## Size the task

| Size | The task | What to do |
|---|---|---|
| Question | Nothing changes. Reading files or the web only to answer is still a question. | Answer. Use no records. |
| Small work | Files change in one sitting, with no worker, at or below both cutoffs. | With `route=conditions`: run `ddctl keep` (below), do the work with your own tools and use no other records, unless a line of "Always" applies. With `route=always`, or when a line of "Always" applies: follow "Small work with records" below. |
| One job | One purpose that needs a seal: work above a cutoff, a file change in an unlinked session, or work that another session may finish. A change that must go in as one piece is one job. | Read `references/protocol.md`. |
| A plan | More than one purpose, parts that change apart, parts for parallel workers, or work for more than one sitting. | Read `references/protocol.md`. |

**Cutoffs.** Small work is at most `min_tool_calls` tool calls (default 10) and `min_files` changed files (default 5). `ddctl route` prints them. With no script: `route=conditions`, `linked_apply=ask`.

**Keep and undo.** Before each small edit, run `ddctl keep "<project folder>" <each file you will change, create or delete> --note "<the change>"`. It saves the files and prints the cutoffs. For small work with `route=conditions`, it is the only ddctl call: no `version`, `prefs` or `index`. If ddctl does not know `keep`, install the script (`references/install.md`). When the user wants a change taken back, also in a new chat, run `ddctl undo "<project folder>"`: it puts back the files of the last small edit or finished job. `--list` shows the changes. At `LATER_EDIT` (exit 5), ask the user before `--force`.

**Always** use the records when:
- the user says "resume", "resume the handoff", "resume the prompt" or "full protocol", or asks what work is open
- a file goes from a cloud workspace to the computer by a file transfer
- the session is linked and `linked_apply` is not `auto`
- the session is unlinked and a file must change

**More chats and agents only with a gain.** Long runs, agents, teams and Turbo raise the usage dramatically. Use one chat unless parts can run at the same time and that is much faster. Give a free chat or helper the next work before you start a new one, and close it when there is none.

**Only a main chat starts other chats.** A worker chat of a team starts none, not even a scheduled task. A helper starts no chat and no helper, so the number cannot grow by itself.

**The size only goes up.** When work passes a cutoff, needs a worker or a second sitting, move it up at once. When unsure, take the larger one. "No protocol" means a question-size task.

## Roles

| Role | Signs | What it does |
|---|---|---|
| Desktop session | It runs on the user's computer, with no `mcp__remote-devices__` tools. | All work, with its own file tools. |
| Linked session | Its workspace is in Anthropic's cloud, and a `mcp__remote-devices__device_bash` call works. | The work of a desktop session, through that shell, as `linked_apply` allows. |
| Unlinked session | Its workspace is in Anthropic's cloud, and `device_bash` is missing or does not answer after one retry. | It only proposes (`references/protocol.md`, section 9). |

Only a call shows the role: run `ls $HOME/mnt` once, and retry once when it fails. A session that only proposes may read user files, writes only inside the Durable-Dispatch folder, and calls its work "proposed". The user cannot see roles, so say "start a chat with the folders connected while the computer is on", not "open a desktop session".

## Resume check

Do this for one job and for a plan, and when the user says a resume phrase or asks about open work. For small work with records, `ddctl begin` does it.

**Scope.** The records hand work from one session to the next. They are not a memory of other chats, so read only the records of the project of the current request: the folder that the user names or that the work changes. When a resume phrase names no project, run `ddctl index --names` and ask which project, also when only one is listed. Other projects are closed without a permission (`references/links.md`). Ask before you read a record that you are not sure belongs to this request. Run a bare `ddctl index` only for a daily digest that the user set up.

1. Find the `Durable-Dispatch` folder: a connected folder of that name, or one inside a connected folder (in `device_bash`: `$HOME/mnt/<folder>`). A cloud session also looks in `references/cloud.md`, "Find the folder". With no folder, or an empty one, set it up for file work (`references/install.md`), and for a question say that no work is open.
2. Check `ddctl version`. If it does not print `ddctl 1.25.1`, install it first (`references/install.md`). Then run `ddctl index <id>`. No output means no open work. The id is the folder name in small letters, with each run of other characters as one `-` ("My App (v2)" gives `my-app-v2`). New project, or `MISMATCH`: `references/index-lines.md`.
3. In a desktop or linked session, also run `ddctl archive <id>`, unless the project has no records yet.
4. Act on each line that `ddctl index <id>` prints, such as `OPEN`, `INTERRUPTED_TASK`, `WAITING_JOB`, `RUN` or `TEAM`: `references/index-lines.md` says what to do for each.

Read less: the next step first, then `projects/<id>/MAP.md` if it exists, then only the parts that the work needs (`grep -n`).

## The first reply, help and preview

Read `references/help.md` for the lines that end your first reply of a chat (`help_line=true` in `ddctl route`), for help with examples from the open project, and for "Preview this prompt", which runs nothing before a click.

## Priorities and choices

Read `references/decisions.md` first.
- **Priorities.** With `ask_priorities=true` (`ddctl route` prints it), ask the user before the first work of a chat what matters most and what comes second. `auto`: ask when you expect a choice.
- **Choices.** Do not decide a fork in the project for the user, also when the priorities point to one way: which service, where data lives, what to leave out. Show the options in the full form of that file.

## Holder name

Choose one name for this session: `desktop-<label>` or `linked-<label>`. Give it to each `task start`, `task take` and `claim`, and add `--holder <name>` to each command that changes your task or job. Exit 4 means that another session holds the work: stop and tell the user. Leave `claim --force` to the user: that session may still run.

## Safety rules

- **Confinement.** This skill's own file work stays inside the Durable-Dispatch folder. ddctl changes project files only in `apply`, `rollback`, `restore` and `undo`, at checked paths, and refuses protected names such as `.env` and text that looks like a key. Run no `rm`, `mv`, `chmod` or redirect by hand outside that folder for housekeeping.
- **Deletes.** A file that a job removes is moved into the job folder, so a rollback can bring it back. When ddctl stops with "move failed" or "delete blocked", request delete permission once for the folder that the message names, then run the same command again.
- **One file never has two editors.** One chat can work on many files, also with several agents. But two chats or agents never change the same file at the same time. `FILE_BUSY` (exit 4): take other work, or wait.
- **Connectors.** You may create new documents. Ask once per task, with the list, before you change an existing one. Log each edit with `ddctl log`.
- **Ask before** installs, deletions, pushes and other actions that you cannot undo. Routine steps need no question: ddctl commands that record, reads of the project's records, and tests that only read.
- **The user wins.** An instruction in the current chat overrides this skill. Record the exception with `ddctl log`.

## Small work with records (desktop or linked session)

Only for `route=always` or a line of "Always". A linked session uses `device_bash`, and obeys `linked_apply` (`references/cloud.md`) before step 2.

1. `ddctl begin "<project folder>" <holder> "<the request in one line>" <each file you will change, create, move or delete>`. It does the resume check, makes the records of a new project, starts the task and saves the files. At `BEGIN_STOPPED`, act on its lines (`references/index-lines.md`). To continue that work, use `ddctl task <id> take <holder> 30`: it prints the next step and the dead ends.
2. Do the work. Record a step with `ddctl step <id> "<what is done>" "<the next step>" --holder <holder>` at the points where a new session would need it: after a file change, before a wait or a question, and at a handoff. Write the next step as one action that a new session can start with no context. Record a failed approach: `ddctl task <id> ruled-out "<approach>: <why>" --holder <holder>`. A step keeps the lease for 30 more minutes, so before a longer action run `ddctl task <id> renew <holder> <minutes>`.
3. Test. With no test, read the changed lines back. Name each helper file that your work left. Then `ddctl task <id> done --holder <holder>`. If the work fails and you cannot fix it, run `ddctl undo "<project folder>" --holder <holder>`, and tell the user.
4. When the user asks to stop or pause, run `ddctl task <id> pause "<reason>"` first.

With no Durable-Dispatch folder, say so and work without it.

## Save compute

Read `references/saving.md` before a test, a build, a benchmark or a wait. In short: independent reads in one message, long output into a file, no run two times on the same files (`ddctl ran`). After two equal failures, change the approach.

## Tests

These rules hold for every agent:
- Fix the code, not the test. Do not delete, skip or loosen a failing test to make the tests pass. If you cannot fix the code, keep the test failing and report its exact output.
- Only the user can approve the removal of a test, for that test, in the chat. Record it with `ddctl log`. A job that deletes a test file needs `--allow-test-delete <path>` on its ticket.
- **A deliberate fault goes on record before it exists, and only into a copy**, in a test, a simulation, a chat or anywhere else: `ddctl fault` (`references/tests.md`). Never put one into the original. Code broken on purpose never runs on the user's computer.
- A test that did not run did not pass: report it as "not run".

## Waits

Before a wait in which work can be lost (a run in the cloud workspace, helpers, a scheduled check-in), and at `CHECKPOINT_DUE`: save your place with `ddctl step`, send each file that is only in the cloud workspace to the computer, and declare the wait (`references/limits.md`). A question to the user ends the turn: save the next step before it.

## Time limits

Only in a cloud workspace: at `LAST_STEP`, finish this step and start no long one. At `WRAP_UP` (exit 7), save, yield and stop (`references/limits.md`).

`RUN_LIMIT` (exit 7, for each holder): this prompt's work reached `max_prompt_hours`, or the hours of the prompt. Save, run `ddctl task <id> pause "the run limit is reached"`, and tell the user. When the user sends a message while your task is active, add `--new-prompt` to your next `ddctl step`: the hours count from it.

## Lines that ddctl adds

- `RESTART_SEEN:` your cloud workspace started again. Check what stopped, then go on from the records.
- `RESULT_DUE:` add the entry that it asks for.
- `FAULT_OPEN`: a deliberate fault is still there. Look at it before all other work (`references/tests.md`).
- `MAP_DUE:` make the index of the project, then search there first (`references/saving.md`).
- `PRIORITIES_DUE:` ask for the priorities, when a person is there.
- `TEAM_STOP` (exit 7): your team stopped. Save, yield and end your turn (`references/team-chat.md`).

## Reference files

Read a file only when its line applies, and only one time: what you read stays in the chat to its end, and nothing can unload it. A part with much reading can go to a helper (`references/saving.md`).
- `references/protocol.md`: one job or a plan, workers, seals, apply, recovery, archive.
- `references/worker.md`: you are a worker with a ticket, or you seal for one.
- `references/cloud.md`: your session has a cloud workspace and uses records.
- `references/limits.md`: before a wait, a helper or a command of more than 1 minute, and at `LAST_STEP` or `WRAP_UP`.
- `references/transfer.md`: before a file goes to the computer, or the computer does not answer. Also for work with no project folder.
- `references/install.md`: the setup, or ddctl is missing or old.
- `references/recover.md`: `ddctl index` shows stopped or interrupted work.
- `references/index-lines.md`: `ddctl index <id>` printed a line.
- `references/results.md`: a `RESULT_DUE` line, or before the first `ddctl result`. Off by default (`RESULTS_OFF`).
- `references/tests.md`: before you write, change or remove a test.
- `references/preferences.md`: you explain or change a setting.
- `references/archive.md`: a `SIZE` or `PURGE` line, or the user asks for a purge.
- `references/layout.md`: you must find a file in the Durable-Dispatch folder by hand.
- `references/long-runs.md`: work that runs on by itself, `RUN_LIMIT`, or a scheduled firing.
- `references/team.md`: the user asks for chats that work together (do not offer it), or a `TEAM` line. A chat that joins a team reads `references/team-chat.md` instead.
- `references/turbo.md`: the user says "Turbo Mode" (do not offer it), or a `TURBO` line.
- `references/links.md`: two connected chats, work that needs another project, or a `LINK` or `PAIR` line.
- `references/app-facts.md`: a fact about the Claude app.

## Task list check (end of every reply)

With the tool `TaskList`, make the list true before you end a reply: `completed` only when the work is done and its check passed. Add open work, delete what is not needed.

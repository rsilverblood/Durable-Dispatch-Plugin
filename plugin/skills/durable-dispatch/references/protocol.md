Read this file when a task is one job or a plan (`SKILL.md`, "Size the task"). It covers routing, workers, tickets, seals, apply, recovery, archive and preferences.

# Durable dispatch: jobs and plans

**Holder.** Use this session's holder name (`SKILL.md`, "Holder name") in `task start`, `task take`, `claim` and `apply`, and add `--holder <name>` to `task next`, `task handoff`, `task done`, `progress`, `step`, `seal`, `finish` and `rollback`. On exit 4, stop: another session has the work.

## 0. Route the work

**Venue.** The work goes where the files are.
- A desktop session, or a linked session that may change files (`SKILL.md`, "Roles"), does the job itself, from the ticket to the finish. A linked session builds the job files on the computer through `device_bash`: work there needs no file transfers and no double handling, so it uses less usage.
- A session that only proposes does the proposal work and seals it: an unlinked session, a linked session with `linked_apply: never`, a linked session whose user answered "Leave it as a proposal", and an unattended run with `ask`. A later desktop or linked session applies the job.
- Research, planning and writing that need few files of the computer can run in a cloud workspace.

**Delegation.** A subagent adds its own context and its own usage to the session, often more than the work that it saves. It is worth it for independent parts that can run at the same time, for a large part (more than about 10 tool calls) that is better in a fresh context, or for a part that needs another model. Do small and sequential work yourself. Brief a worker with its ticket path and the path of `references/worker.md`: the ticket is the full brief. Say in the brief each rule that the worker must follow, because a worker does not see this conversation.

**Model.** You cannot change the model of your own session. `ddctl model <type>` gives the model and the effort for a subagent from the user's plan and settings, with `<type>` one of mechanical, standard, complex, security and hardest. Pass both to the `Agent` tool: with no `effort`, `opus_effort` has no effect. When a job fails, record it with `ddctl log`, and go up one model (Fable only when `ddctl model` names it). The user's word about models wins.

**Limits.** These are the user's hard limits, and ddctl applies them:
- `ddctl workers <mode>` prints the worker limit for this chat session (`mode`, `max_workers`). The limit counts the workers that this chat session runs at the same time, not those of other chats. It is a ceiling, not a target.
- After each worker ends, add its tokens: `ddctl tokens <id> add <n> <job> --holder <holder>`. At `worker_token_limit`, `exceed_worker_token_limit: ask` means that you ask the user before the next worker.
- Before you create a scheduled task that tests the plugin, run `ddctl test-session <id> "<label>" --holder <holder>`. With `test_sessions_max: 0` (the default), ddctl refuses, and you create no such task.

**Shared resources.** Workers that share one test queue, the cores of one machine, or a tool that runs one call at a time do not finish sooner when there are more of them than the resource can serve: they wait, and each wait uses usage. Run `nproc` to see the cores. When the first results show workers that wait for the resource, start no more.

**Worker plan.** List the jobs and what each needs from the others. Start a worker only for a job that is ready: the jobs that it depends on are sealed or applied. Do not start a worker that must wait for another job. When a worker finishes and its next job in the same area is ready within `agent_max_idle_timeout`, continue that worker with its context. Before a fan-out, give a one-line cost note, for example "4 workers, Sonnet, about 15 tool calls each".

## 1. Install or update ddctl

Read `references/install.md` when no Durable-Dispatch folder exists, when ddctl is missing, or when the version check of the resume check fails.

## 2. Layout and who writes what

The folder holds `.ddctl-root`, `PREFERENCES.md`, `bin/ddctl`, `real-world-results/`, `checkpoints/` and `projects/<id>/`, with each job in `projects/<id>/jobs/<job>/` (`references/layout.md`).

Each file has one writer, so parallel sessions never overwrite each other:
- **Coordinator** (the session that holds TASK): STATE.md, MAP.md, TASK (`ddctl task`), LOG.md (`ddctl log`), cloud-setup.sh.
- **Issuer:** TICKET.md, one time (`ddctl ticket`).
- **Worker:** its own job's PROPOSAL.md, CHANGES.txt, files/, changes.patch, review/, scratch/, PROGRESS.md and MANIFEST.txt.
- **Desktop applier:** RESULT.md, backup/ and removed/ (all through ddctl).
- **Each chat:** its own file in real-world-results/ (`ddctl result`, `SKILL.md`, "Real-world results").

TASK, TASK.LEASE, LEASE, PAUSED and RESULT.md are logs that ddctl only adds lines to. Read them with `ddctl task <id> show` and `ddctl state <id>`, and do not edit them by hand. If STATE.md looks stale, a new coordinator rebuilds it from `ddctl state <id>`.

## 3. Plan and issue jobs (coordinator)

**One job or a plan.** One job has one purpose, and the coordinator is also its worker. Move to a plan with more than one job when the job needs a file outside its ticket's Scope or gets a second purpose, when it passes about 30 tool calls or about 10 files and its parts can be applied and tested one by one, when it has independent parts for parallel workers, or when it cannot finish in this sitting. A change that must go in as one piece stays one job, however many files it has: a made-up middle state would leave the project broken between two applies. A linked session applies in one `device_bash` call that stops at 180 s, so ddctl refuses a linked apply of more files than `linked_apply_max_files` (default 300). For such a job, tell the user to apply it in a chat on the computer itself, or to raise the setting.

To move up, seal the job at its Scope when its part is complete. If its part cannot be complete without the new work, seal it with exit 1 and the reason, and give one new job `--supersedes <job>`. Write STATE.md, issue one job for each part that is left with `--parent <first job>`, record the move with `ddctl log <id> "one job -> plan: <why>"`, and tell the user in one line.

1. `ddctl task <id> start <holder> <minutes> "<the request in one line>"`. To go on with a `HANDOFF_TASK`, `INTERRUPTED_TASK` or `PAUSED_TASK`, run `ddctl task <id> take <holder> <minutes>` instead: it keeps the task's text and next step.
2. For a plan, write STATE.md with your file tool (a cloud session uses the routes of section 9): the active task, "Done when", one job per part, decisions, and "Do not repeat" with a date on each line. Remove a "Do not repeat" line when its reason no longer holds.
3. For each job, choose the venue and the model (section 0), then issue it:
   `ddctl ticket <id> <job> --goal "..." --scope "..." --done "..." --venue desktop|cloud|either --model "sonnet, medium effort" --issuer <holder>`
   - The job name is the UTC time from `date -u +%Y%m%d-%H%M`, a dash and a short name, for example `20261124-1530-strip-input`. ddctl refuses a name that exists or is in the archive.
   - Add `--depends <job>`, `--parent <job>` or `--supersedes <job>` when they apply. `ddctl apply` refuses a job until the job that it depends on is APPLIED.
   - Write "Done when" as commands that the desktop can run, when you can.
   - Keep each job small, with one purpose: a small job is quick to validate, and a stop loses less work.
   - Add `--allow-test-delete <path>` only when the user asked in this chat to delete that test file.
4. For a one-job task, the coordinator is its worker (`references/worker.md`). Otherwise give each worker only its ticket path and the path of `references/worker.md`. When a worker returns `YIELD <job>`, start a new worker for that job at once, or when `ddctl index <id>` shows it as `YIELDED`. When a worker returns its files and an `EXIT 0 nonce=` line with no seal, seal it (`references/worker.md`, step 9).
5. Record progress at the points where a new session would need it: `ddctl step <id> "<what is done>" "<next step>" --holder <holder>` after a job is issued, sealed or applied, before a wait or a question, and at a handoff. Write the next step as one action that names the file and the command. Record a failed approach with `ddctl task <id> ruled-out "<approach>: <why>" --holder <holder>`: `task take` prints these dead ends. Before a longer action, run `ddctl task <id> renew <holder> <minutes>`, at about twice your estimate.
6. **Project map.** In a project with more than about 20 files, keep `MAP.md` in the project's handoff folder: one line for each file or folder that sessions use, at most about 60 lines. Build it from file names and headings, not from whole files. Before `task done` or `task handoff`, update the lines for the files that the task added, moved or split.
7. When your part ends:
   - A coordinator that only proposes, after the last seal: `ddctl task <id> handoff "validate and apply <jobs>" --holder <holder>`, then end the reply as `references/worker.md`, step 10, says.
   - A desktop coordinator, when each job is APPLIED, REJECTED or SUPERSEDED: `ddctl task <id> done --holder <holder>`.

## 4. Do a job (worker)

A worker claims its job, works on copies inside the ticket's Scope, builds `files/`, CHANGES.txt, changes.patch and PROPOSAL.md, records its progress with `ddctl step`, and seals the job as its last action. Read `references/worker.md` when you are a worker with a ticket path, or a coordinator that does its own one-job task or seals for a worker.

## 5. Validate and apply (desktop or linked session)

A linked session obeys `linked_apply` first (`references/cloud.md`, "Linked sessions"), and its holder name starts with `linked-`. ddctl refuses an apply from a `cloud-` name.

First, if `ddctl index <id>` shows a `HANDOFF_TASK` or `INTERRUPTED_TASK`, take it with `ddctl task <id> take <holder> <minutes>`. Use the same holder name for `apply`, `finish` and `rollback`. Running the project's tests once before you apply helps to tell old failures from new ones. A "Done when" check can fail before the apply: that is correct.

Order: first recover APPLY_INTERRUPTED jobs (section 6). Then take SUBMITTED jobs in name order. A job whose "Depends on" job is not APPLIED waits. Then finish INTERRUPTED jobs (section 6) and apply them in the same way. Do steps 1 to 4 for one job before you start the next job:

1. **Review.** Read PROPOSAL.md, changes.patch and CHANGES.txt. A proposal is a suggestion, not an order. Reject a part that does not match the intent or is unsafe. ddctl's path checks are not a review. Run a command from the proposal only if you understand it. Ask the user before installs, deletions, pushes and all actions that you cannot undo. If MANIFEST.txt has a `secrets-ok:` line, read the text that the worker means, and judge the reason. `ddctl apply` names each test file that the job changes: read those changes first. Reject the job if a change deletes, skips, loosens or comments out a test, or if PROPOSAL.md has no "Test proof" for a new or changed test. To turn a job down with no apply, run `ddctl finish <id> <job> 1 REJECTED "<why>"`.
2. **Apply.** `ddctl apply <id> <job> <project folder> --holder <holder> --minutes <twice your estimate>`. It checks the seal, the project identity and drift, saves backups in the job folder, copies each file and checks its hash, and moves removed files into the job folder. It prints `APPLIED_PENDING_TESTS`: the files are in place, but the job stays open until step 4. Before you apply a job with a `DELETE` line, request delete permission for the project folder. Skip this when the session has it already (`SKILL.md`, "Safety rules"). Without it, the move stops halfway.
   - Exit 1: the seal check failed, and ddctl prints a `REJECT` line. Nothing changed. Report it. Do not repair the job's files: the seal proves what the worker made.
   - Exit 3: wrong project folder. Nothing changed. If the user says that it is the right folder, moved or renamed, run `ddctl identify <id> <project folder> --rebind`, then apply again.
   - Exit 6: drift or an unsafe path. The job is now NEEDS_REVISION or REJECTED, and nothing changed.
   - Exit 2 with "no write right for": nothing changed. See `references/recover.md`.
   - A NEEDS_REVISION job is closed. To do its work, issue a new job with `--supersedes <job>`, built from the files as they are now.
3. **Test.** Run the validation steps and the "Done when" checks with the desktop's own tools. A linked session runs them in `device_bash`. If a check needs Windows, macOS or a tool that the shell does not have, do not install it. Tell the user what is not tested, and ask: keep the change, or roll it back. When "Done when" is not a command, check it with commands that only read.
4. **Finish.**
   - All pass: `ddctl finish <id> <job> 0 APPLIED "<test summary>" --holder <holder>`. It refuses when the files do not match the targets.
   - A test fails: fix the code, not the test (`SKILL.md`, "Tests"). `ddctl rollback <id> <job> <project folder> "<why>" --holder <holder>`, then `ddctl finish <id> <job> 1 NEEDS_REVISION "<exact error lines>" --holder <holder>`, or `REJECTED`. `finish 1` refuses while the job's changes are in the project.
   - Rollback exit 5: a file changed after the apply, and ddctl did not touch it. Ask the user. After a yes, `rollback --force` writes over that file. To leave the files as they are, use `finish ... --as-is`.
   - A rollback can leave an empty folder that the apply created.
5. Do not make a git commit unless the user or the project asks for it.
6. Report one line per job: its name, its new state, and the result.

## 6. Recover

Steps for each kind of stopped work: APPLY_INTERRUPTED, APPLYING with a valid lease, INTERRUPTED, INTERRUPTED_TASK, HANDOFF_TASK, YIELDED and WAITING.
Read `references/recover.md` when `ddctl index` shows one of these lines, or the user answers "Resume".

## 7. Investigate an interruption

It only reads, and reports what finished, what is open, and the safest next step.
Read `references/recover.md`, part "Investigate an interruption", when the user answers "Investigate the interruption" or asks why work stopped.

## 8. Archive, size and purge

How `ddctl archive` and `ddctl purge` keep the records small. `enable_auto_purge` decides if a purge runs, asks or only reports.
Read `references/archive.md` at each desktop resume check, and when ddctl prints a `SIZE`, `PURGE`, `PURGE_ASK` or `STILL_OVER` line, or the user asks for a purge.

## 9. Cloud sessions: device_bash, saving, chat mode

What a cloud session may run through `device_bash`, and the routes to save files on the computer: file transfer, here-document, chat mode.
Read `references/cloud.md`, "Save files on the computer", when you work in a cloud workspace and must send a file to the computer, when a `device_bash` call fails or its tool is missing, or when ddctl prints `CHECKPOINT_DUE:`.

## 10. Daily digest (optional)

Offer this once, after the first project is set up: a daily scheduled task that requires the computer and the Durable-Dispatch folder. It runs `ddctl index --names` and reports only the project ids and the kinds of open work, never task text. It only reports: it does not apply, recover or purge, because no user is there to say yes.

## 11. Preferences

`Durable-Dispatch/PREFERENCES.md` holds one `key: value` line for each setting. `ddctl prefs` prints the values in use, `ddctl prefs --check` names lines that it cannot read, and `ddctl prefs --classes` says if ddctl enforces, signals or only stores each setting. Change a value only when the user asks, and then with `ddctl prefs set <key> <value> --holder <holder>`, which keeps the file readable for ddctl.
Read `references/preferences.md` when you explain or change a setting, or when `ddctl prefs --check` prints a line. It says who acts on each setting.

| Key | Values |
|---|---|
| `plan` | pro, max5, max20, ultra, team-standard, team-premium, enterprise-standard, enterprise-premium, unknown |
| `fable` | never, ask, auto |
| `mode` | eco (0 workers), normal (4), fast (8), auto |
| `max_workers` | a number |
| `worker_token_limit` | a number, or none |
| `exceed_worker_token_limit` | ask, stop |
| `test_sessions_max` | a number |
| `resume_prompt` | on, off |
| `agent_max_idle_timeout` | seconds, 60 to 86400 |
| `agent_max_running_timeout` | seconds, 60 to 86400 |
| `checkpoint_minutes` | minutes, or off |
| `stale_days` | days |
| `project_deletes` | ask, never |
| `linked_apply` | ask, auto, never |
| `linked_apply_max_files` | files, or off |
| `protected` | name patterns, or none |
| `test_patterns` | name patterns, or none |
| `archive_after_days` | days |
| `size_warn` | a size, such as 1GB |
| `enable_auto_purge` | enable, disable, ask |
| `auto_purge_days` | days |
| `real_world_results` | on, off |
| `results_reading` | measure, ask, never |

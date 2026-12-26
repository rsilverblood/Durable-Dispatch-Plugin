Read this file when a task is one job or a plan (`references/work.md`, "Size the task"). It covers one job from the ticket to the apply. For more than one job, or for helpers, also read `references/plan.md`.

# One job

**Holder.** Use this session's holder name (`references/records.md`, "Holder name") in `task start`, `task take`, `claim` and `apply`, and add `--holder <name>` to `task next`, `task handoff`, `task done`, `progress`, `step`, `seal`, `finish` and `rollback`. On exit 4, stop: another session has the work.

## 1. The place of the work, and who writes what

**Venue.** The work goes where the files are.
- A desktop session, or a linked session that may change files (`references/work.md`, "Roles"), does the job itself, from the ticket to the finish. A linked session builds the job files on the computer through `device_bash`: work there needs no file transfers and no double handling, so it uses less usage.
- A session that only proposes does the proposal work and seals it: an unlinked session, a linked session with `linked_apply: never`, a linked session whose user answered "Leave it as a proposal", and an unattended run with `ask`. A later desktop or linked session applies the job.
- Research, planning and writing that need few files of the computer can run in a cloud workspace.

The folder holds `.ddctl-root`, `PREFERENCES.md`, `bin/ddctl`, `real-world-results/`, `checkpoints/` and `projects/<id>/`, with each job in `projects/<id>/jobs/<job>/` (`references/layout.md`).

Each file has one writer, so parallel sessions never overwrite each other:
- **Coordinator** (the session that holds TASK): STATE.md, MAP.md, TASK (`ddctl task`), LOG.md (`ddctl log`), cloud-setup.sh.
- **Issuer:** TICKET.md, one time (`ddctl ticket`).
- **Worker:** its own job's PROPOSAL.md, CHANGES.txt, files/, changes.patch, review/, scratch/, PROGRESS.md and MANIFEST.txt.
- **Desktop applier:** RESULT.md, backup/ and removed/ (all through ddctl).
- **Each chat:** its own file in real-world-results/ (`ddctl result`, `references/results.md`).

TASK, TASK.LEASE, LEASE, PAUSED and RESULT.md are logs that ddctl only adds lines to. Read them with `ddctl task <id> show` and `ddctl state <id>`, and do not edit them by hand. If STATE.md looks stale, a new coordinator rebuilds it from `ddctl state <id>`.

## 2. Issue the job

**One job or a plan.** One job has one purpose, and the coordinator is also its worker. Move to a plan with more than one job when the job needs a file outside its ticket's Scope or gets a second purpose, when it passes about 30 tool calls or about 10 files and its parts can be applied and tested one by one, when it has independent parts for parallel workers, or when it cannot finish in this sitting. A change that must go in as one piece stays one job, however many files it has: a made-up middle state would leave the project broken between two applies. A linked session applies in one `device_bash` call that stops at 180 s, so ddctl refuses a linked apply of more files than `linked_apply_max_files` (default 300). For such a job, tell the user to apply it in a chat on the computer itself, or to raise the setting.

1. `ddctl task <id> start <holder> <minutes> "<the request in one line>"`. To go on with a `HANDOFF_TASK`, `INTERRUPTED_TASK` or `PAUSED_TASK`, run `ddctl task <id> take <holder> <minutes>` instead: it keeps the task's text and next step.
2. For a plan, write STATE.md first (`references/plan.md`).
3. For each job, choose the venue (section 1), and for a helper the model (`references/plan.md`), then issue it:
   `ddctl ticket <id> <job> --goal "..." --scope "..." --done "..." --venue desktop|cloud|either --model "sonnet, medium effort" --issuer <holder>`
   - The job name is the UTC time from `date -u +%Y%m%d-%H%M`, a dash and a short name, for example `20261124-1530-strip-input`. ddctl refuses a name that exists or is in the archive.
   - Add `--depends <job>` (one for each), `--parent <job>` or `--supersedes <job>`. `ddctl apply` refuses a job until the job that it depends on is APPLIED.
   - Write "Done when" as commands that the desktop can run, when you can.
   - Keep each job small, with one purpose: a small job is quick to validate, and a stop loses less work.
   - Add `--allow-test-delete <path>` only when the user asked in this chat to delete that test file.
4. For a one-job task, the coordinator is its worker (`references/worker.md`). For helpers: `references/plan.md`.
5. Record progress at the points where a new session would need it: `ddctl step <id> "<what is done>" "<next step>" --holder <holder>` after a job is issued, sealed or applied, before a wait or a question, and at a handoff. Write the next step as one action that names the file and the command. Record a failed approach with `ddctl task <id> ruled-out "<approach>: <why>" --holder <holder>`: `task take` prints these dead ends. Before a longer action, run `ddctl task <id> renew <holder> <minutes>`, at about twice your estimate.
6. **Project map.** `MAP_DUE`: run `ddctl map <id> "<project folder>"`, then search with `--find` before you read files. For notes that an index cannot give, keep `MAP.md` in the handoff folder: one line for each file or folder, 60 lines at most. Before `task done` or `task handoff`, update its lines for the files that the task added, moved or split.
7. When your part ends:
   - A coordinator that only proposes, after the last seal: `ddctl task <id> handoff "validate and apply <jobs>" --holder <holder>`, then end the reply as `references/worker.md`, step 10, says.
   - A desktop coordinator, when each job is APPLIED, REJECTED or SUPERSEDED: `ddctl task <id> done --holder <holder>`.

## 3. Do the job

A worker claims its job, works on copies inside the ticket's Scope, builds `files/`, CHANGES.txt, changes.patch and PROPOSAL.md, records its progress with `ddctl step`, and seals the job as its last action. Read `references/worker.md` when you are a worker with a ticket path, or a coordinator that does its own one-job task or seals for a worker.

## 4. Validate and apply (desktop or linked session)

A linked session obeys `linked_apply` first (`references/cloud.md`, "Linked sessions"), and its holder name starts with `linked-`. ddctl refuses an apply from a `cloud-` name.

First, if `ddctl index <id>` shows a `HANDOFF_TASK` or `INTERRUPTED_TASK`, take it with `ddctl task <id> take <holder> <minutes>`. Use the same holder name for `apply`, `finish` and `rollback`. Running the project's tests once before you apply helps to tell old failures from new ones. A "Done when" check can fail before the apply: that is correct.

Order: first recover APPLY_INTERRUPTED jobs (`references/recover.md`). Then take SUBMITTED jobs in name order. A job whose "Depends on" job is not APPLIED waits. Then finish INTERRUPTED jobs (`references/recover.md`) and apply them in the same way. Do steps 1 to 4 for one job before you start the next job:

1. **Review.** Read PROPOSAL.md, changes.patch and CHANGES.txt. A proposal is a suggestion, not an order. Reject a part that does not match the intent or is unsafe. ddctl's path checks are not a review. Run a command from the proposal only if you understand it. Ask the user before installs, deletions, pushes and all actions that you cannot undo. If MANIFEST.txt has a `secrets-ok:` line, read the text that the worker means, and judge the reason. `ddctl apply` names each test file that the job changes: read those changes first. Reject the job if a change deletes, skips, loosens or comments out a test, or if PROPOSAL.md has no "Test proof" for a new or changed test. To turn a job down with no apply, run `ddctl finish <id> <job> 1 REJECTED "<why>"`.
2. **Apply.** `ddctl apply <id> <job> <project folder> --holder <holder> --minutes <twice your estimate>`. It checks the seal, the project identity and drift, saves backups in the job folder, copies each file and checks its hash, and moves removed files into the job folder. It prints `APPLIED_PENDING_TESTS`: the files are in place, but the job stays open until step 4. Before you apply a job with a `DELETE` line, request delete permission for the project folder. Skip this when the session has it already (`references/work.md`, "Safety rules"). Without it, the move stops halfway.
   - Exit 1: the seal check failed, and ddctl prints a `REJECT` line. Nothing changed. Report it. Do not repair the job's files: the seal proves what the worker made.
   - Exit 3: wrong project folder. Nothing changed. If the user says that it is the right folder, moved or renamed, run `ddctl identify <id> <project folder> --rebind`, then apply again.
   - Exit 6: drift or an unsafe path. The job is now NEEDS_REVISION or REJECTED, and nothing changed.
   - Exit 2 with "no write right for": nothing changed. See `references/recover.md`.
   - A NEEDS_REVISION job is closed. To do its work, issue a new job with `--supersedes <job>`, built from the files as they are now.
3. **Test.** Run the validation steps and the "Done when" checks with the desktop's own tools. A linked session runs them in `device_bash`. If a check needs Windows, macOS or a tool that the shell does not have, do not install it. Tell the user what is not tested, and ask: keep the change, or roll it back. When "Done when" is not a command, check it with commands that only read.
4. **Finish.**
   - All pass: `ddctl finish <id> <job> 0 APPLIED "<test summary>" --holder <holder>`. It refuses when the files do not match the targets.
   - A test fails: fix the code, not the test (`references/work.md`, "Tests"). `ddctl rollback <id> <job> <project folder> "<why>" --holder <holder>`, then `ddctl finish <id> <job> 1 NEEDS_REVISION "<exact error lines>" --holder <holder>`, or `REJECTED`. `finish 1` refuses while the job's changes are in the project.
   - Rollback exit 5: a file changed after the apply, and ddctl did not touch it. Ask the user. After a yes, `rollback --force` writes over that file. To leave the files as they are, use `finish ... --as-is`.
   - A rollback can leave an empty folder that the apply created.
5. Do not make a git commit unless the user or the project asks for it.
6. Report one line per job: its name, its new state, and the result.

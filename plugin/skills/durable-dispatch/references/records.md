Read this file for work with records: small work with records, one job, a plan, a resume phrase, or a question about open work. Small work with `ddctl keep` alone does not need it.

# Work with records

## Resume check

Do this for one job and for a plan, and when the user says a resume phrase or asks about open work. For small work with records, `ddctl begin` does it.

**Scope.** The records hand work from one session to the next. They are not a memory of other chats, so read only the records of the project of the current request: the folder that the user names or that the work changes. When a resume phrase names no project, run `ddctl index --names` and ask which project, also when only one is listed. Other projects are closed without a permission (`references/links.md`). Ask before you read a record that you are not sure belongs to this request. Run a bare `ddctl index` only for a daily digest that the user set up.

1. Find the `Durable-Dispatch` folder: a connected folder of that name, or one inside a connected folder (in `device_bash`: `$HOME/mnt/<folder>`). A cloud session also looks in `references/cloud.md`, "Find the folder". With no folder, or an empty one, set it up for file work (`references/install.md`), and for a question say that no work is open.
2. Check `ddctl version`. If it does not print `ddctl 1.27.0`, install it first (`references/install.md`). Then run `ddctl index <id>`. No output means no open work. The id is the folder name in small letters, with each run of other characters as one `-` ("My App (v2)" gives `my-app-v2`). New project, or `MISMATCH`: `references/index-lines.md`.
3. In a desktop or linked session, also run `ddctl archive <id>`, unless the project has no records yet.
4. Act on each line that `ddctl index <id>` prints, such as `OPEN`, `INTERRUPTED_TASK`, `WAITING_JOB`, `RUN` or `TEAM`: `references/index-lines.md` says what to do for each.

Read less: the next step first, then `projects/<id>/MAP.md` if it exists, then only the parts that the work needs (`grep -n`).

## Holder name

Choose one name for this session: `desktop-<label>` or `linked-<label>`. Give it to each `task start`, `task take` and `claim`, and add `--holder <name>` to each command that changes your task or job. Exit 4 means that another session holds the work: stop and tell the user. Leave `claim --force` to the user: that session may still run.

## Small work with records (desktop or linked session)

Only for `route=always` or a line of "Always". A linked session uses `device_bash`, and obeys `linked_apply` (`references/cloud.md`) before step 2.

1. `ddctl begin "<project folder>" <holder> "<the request in one line>" <each file you will change, create, move or delete>`. It does the resume check, makes the records of a new project, starts the task and saves the files. At `BEGIN_STOPPED`, act on its lines (`references/index-lines.md`). To continue that work, use `ddctl task <id> take <holder> 30`: it prints the next step and the dead ends. When a command can change files that you cannot name, also save the folder first, and when something gets no copy (`NOT_KEPT`, `TOO_LARGE`), say before the change that it has no undo (`references/undo.md`).
2. Do the work. Record a step with `ddctl step <id> "<what is done>" "<the next step>" --holder <holder>` at the points where a new session would need it: after a file change, before a wait or a question, and at a handoff. Write the next step as one action that a new session can start with no context. Record a failed approach: `ddctl task <id> ruled-out "<approach>: <why>" --holder <holder>`. A step keeps the lease for 30 more minutes, so before a longer action run `ddctl task <id> renew <holder> <minutes>`.
3. Test. With no test, read the changed lines back. Name each helper file that your work left. Then `ddctl task <id> done --holder <holder>`. If the work fails and you cannot fix it, run `ddctl undo "<project folder>" --holder <holder>` (at exit 5: `references/undo.md`), and tell the user.
4. When the user asks to stop or pause, run `ddctl task <id> pause "<reason>"` first.

With no Durable-Dispatch folder, say so and work without it.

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
- `PRIORITIES_DUE:` ask for the priorities as `references/work.md` says, when a person is there. Then record them.
- `TEAM_STOP` (exit 7): your team stopped. Save, yield and end your turn (`references/team-chat.md`).

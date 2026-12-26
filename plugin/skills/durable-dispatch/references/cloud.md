Read this file when your session has a cloud workspace: a linked or unlinked session, or a worker in the cloud. Read it also when ddctl prints `LAST_STEP` or `WRAP_UP`, and before a run that can take more than about 1 minute in `device_bash`. It covers saves before waits, work with no project folder, time limits and long runs.

# Work in a cloud workspace

A cloud workspace can restart at any time, and a restart loses all work that is only there.

## Find the folder

In the resume check (`SKILL.md`, "Resume check", step 1), when no connected folder is or holds `Durable-Dispatch`, look for `Durable-Dispatch` in the `homeDirectories` list of `get_device_info`. If it is there, it exists but is not connected. (Another spelling: `references/install.md`, step 1.) Request the folder once with `device_request_folder_access` for `~/Durable-Dispatch`, with the reason "durable-dispatch keeps its handoff files here".

## Linked sessions

After the resume check (`SKILL.md`, "Resume check"), read `linked_apply` with `ddctl prefs`:
- `ask`: before the first change to a user file in a task, list the files that will change, and ask one question with AskUserQuestion: "Change these files in <project> now?" The options are "Change them now", "Show me the changes first" and "Leave it as a proposal". A resume phrase or a direct request does not replace this question. One question covers all jobs of the task. In an unattended run, do not ask: only propose.
- `auto`: the user's request or resume phrase is the yes.
- `never`: only propose. ddctl refuses the apply.

For small work, after `ddctl keep` or `ddctl snapshot`, a linked session edits the file in the shell on the computer. It does not retype a file from tool output, which can be cut short.

**git in a linked session.** git deletes its own lock files. Before the first git command that changes the repository, request delete permission once for the project folder ("git removes its own lock files"). Remove an old lock file only after the user's yes.

## Waits (cloud workspace)

Before a declared wait (`SKILL.md`, "Waits"), first run the `task next` or `step` call that saves your place, then send each result file that exists only in the cloud workspace to the computer (`references/protocol.md`, section 9). Then record the save with `ddctl checkpoint <id> [<job>] "<what was saved>" --holder <holder>`, and declare the wait with `ddctl wait`. ddctl asks for a save (`CHECKPOINT_DUE`) only in a declared wait, because a restart in a gap with no declared wait was not seen in the records of 2026-11.

An agent that goes on running while it waits (it checks a worker, a run or a lease) also obeys `agent_max_idle_timeout` ("Time limits" below).

## How to see a restart

A restart keeps no sign in the workspace that you can trust: some files stay, and all programs that ran are gone. The boot value of the workspace changes at each restart. Read it in the shell of your cloud workspace, not in `device_bash`: `cut -c1-8 /proc/sys/kernel/random/boot_id`.

Read it before each `ddctl task <id> start`, `ddctl task <id> take`, `ddctl claim`, `ddctl begin` and `ddctl step`, and add it to that command: `--boot <value>`. ddctl keeps the value of each holder in the project file `BOOT`. When your value is new, ddctl prints `RESTART_SEEN:` and records the restart by itself. Then:
1. Check what stopped: each program that ran in the cloud workspace, and each file that is not there now.
2. Continue from the records, not from memory.
3. Add the entry that the `RESULT_DUE:` line asks for (`references/results.md`). Use `RESTART_RECOVERED`, or `MISS` when work was lost.

If the file `boot_id` does not exist, leave `--boot` out.

## Work that is only in the cloud workspace

Some work has no project folder on the computer: you build a file in the cloud workspace and send it in the chat, for example a long report, a data analysis or a plugin. ddctl has no task for such work, because a task belongs to a project. The first priority still applies: lose no work. When such work lasts longer than `checkpoint_minutes`:

1. At the first step, read the boot value ("How to see a restart" above). Write it into the note of each checkpoint.
2. Before each wait of `checkpoint_minutes` or more, and at least one time in each `agent_max_running_timeout`, save a checkpoint to the computer: one archive of the work files, and one short note with what is done and the next step as one action. Put both in `Durable-Dispatch/checkpoints/<short name of the work>/`, with the file transfer route (`references/protocol.md`, section 9). Write over the last checkpoint of the same work. Check the hash on the computer. Then record the save: `ddctl saved <short name of the work>`.
3. When the boot value is not the value in the note, or a new chat continues the work, start from the checkpoint and its note, not from memory. When you take files back from the checkpoint, record it: `ddctl saved <short name of the work> --used`.
4. In the reply, say where the last checkpoint is.

With no computer and no Durable-Dispatch folder, send the checkpoint files in the chat instead.

## Time limits

An agent in a cloud workspace (an unlinked or linked session, and each cloud worker) stops at two limits from the settings, both in seconds. An agent on the user's computer (a `desktop-` holder) does not stop for them.
- `agent_max_running_timeout`: the longest time that one agent runs, waits included.
- `agent_max_idle_timeout`: the longest time that one agent waits.

1. The clock starts at `ddctl task <id> start` or `take`, or at `ddctl claim`. Record each step that a new session would need with `ddctl step <id> [<job>] "<what is done>" ["<the next step>"] --holder <holder>`: after a file change, before a wait or a question, and at a handoff. With a job it records the progress of the job, and without one it records the task's next step. It always prints the timer state. Each other command with `--holder` prints a `LAST_STEP` or `WRAP_UP` line when that state is reached. The states:
   - `GO`: continue.
   - `CLOCK:`: the clock of the computer is before the start of your run, so the run time counts as 0. Tell the user in one line, and go on.
   - `LAST_STEP`: finish this step. Start no long step. It starts when 10% of the running limit is left, and never later than 240 s before the limit: one `device_bash` call can last 180 s, and the wrap-up needs time too.
   - `WRAP_UP` (exit 7): wrap up now (step 3).
2. Before a wait in which you go on running, run `ddctl wait <id> [<job>] "<what it waits for>" --holder <holder>`. Run `ddctl timer <id> [<job>] --holder <holder>` at each check. Your next step ends the wait. A renew does not.
3. **Wrap up.** Send each file that is only in the cloud workspace to the computer (`references/protocol.md`, section 9). Then record the handoff package:
   - a job: `ddctl yield <id> <job> "<next step>" --holder <holder>`
   - the task: `ddctl task <id> yield "<next step>" --holder <holder>`
   - for a wait, add what it waits for: `--after-job <job>` (ddctl checks that the job has a seal), `--after-time +30m` (or `+90s`, `+2h`, or a time such as `2026-11-27T15:30Z`), and `--wait-for "<text>"` for a wait that ddctl cannot check.
   Write the next step as one action that a new agent can start with no other context. Then stop.
4. **Who continues.**
   - A worker that yields returns `YIELD <job>` to its coordinator. The coordinator starts a new worker for the job at once, with the same model and the ticket path. The new worker claims the job, and starts from the next step in `ddctl index <id>` and PROGRESS.md.
   - A coordinator that reaches the limit yields the task, then starts a new agent (a subagent) with the task's next step, when the session can start one. Otherwise it takes the task again with `ddctl task <id> take` and continues from the records, not from memory.
   - A waiting job or task continues when its prerequisites are met. After each worker ends, the coordinator runs `ddctl index <id>`: a `YIELDED` line is ready. ddctl refuses `claim` and `task take` while a prerequisite that it can check is not met. A wait that only `--wait-for` describes is for you to check.
5. A question to the user ends the turn, and no agent runs until the answer comes. Save first ("Waits" above). The idle limit counts only while an agent runs.
6. A third limit holds for each agent, also on the computer: `max_prompt_hours`, or the hours that the prompt stated. ddctl prints `RUN_LIMIT` (`references/long-runs.md`).

## Long runs (linked session)

Each `device_bash` call stops after 120 seconds, or 180 seconds with `timeout_ms`. When the call ends, the computer also stops each process that the call started: `nohup`, `setsid`, `disown` and `tmux` do not keep a process alive. Do not look for other ways around this limit.

- Run a command that can take more than about 1 minute as `timeout 150 <command>`, with `timeout_ms` 180000. The 30 s margin covers the start and the end of the call. Exit code 124 means that it did not finish.
- End a reply only after a `task next` or `step` line names each run that is still going, so that a new session can find it.
- A run that needs longer goes one of these ways, in this order:
  1. **In steps.** If the program can save its state and continue from it, run steps of about 120 seconds. After each step, run `ddctl step <id> "<run>: step <n> of <m> done" "continue with <command>" --holder <holder>`.
  2. **In the cloud workspace.** If the run needs only project files and open-source tools, stage the inputs, install the tools there, and add the install commands to `cloud-setup.sh`. Run it with your own shell, and send each result file back by file transfer (`references/protocol.md`, section 9) as soon as it exists, because the cloud workspace can disappear at any moment.
  3. **By the user.** Give the exact command and the folder. Run `ddctl task <id> next "waiting for the user to run <command>; results in <path>" --holder <holder>`, and read the results in a later call.

## Save files on the computer

This part is for each session in a cloud workspace that runs commands on the computer through `device_bash` or sends files to it (`references/protocol.md`, section 9).

- A session that only proposes uses `device_bash` for commands that only read, for ddctl, for writes inside Durable-Dispatch, and for the one `mkdir` that creates Durable-Dispatch (`references/install.md`). A linked session that may change files also uses it for small edits after a snapshot, and for the project's tests. No session installs a tool on the computer without the user's yes. Each call stops after 120 seconds, or up to 180 seconds with `timeout_ms`, and the computer stops each process that the call started when the call ends (`references/cloud.md`, "Long runs").
- The cloud workspace is scratch space. Anything worth keeping leaves the container in the same step that made it. If analysis needs an install, add the command to `cloud-setup.sh` for the next cloud session. A cloud test result never replaces the desktop tests.
- Save files to the desktop by the first route that works:
  1. **File transfer.** Write the files in the cloud workspace under `/mnt/user-data/outputs/durable-dispatch/`. Send them with one `device_commit_files` call. Each entry has the file's `stagedPath` and a `devicePath`, such as `~/Durable-Dispatch/projects/<id>/jobs/<job>/files/<path>`. One call takes up to 50 files, and it creates missing folders. A file that you just wrote can need a few seconds before the call can read it. `ddctl seal` checks each file in `files/` against CHANGES.txt, so a damaged transfer cannot pass. For other files, compare `sha256sum` on the desktop with the cloud copy. A transfer can report success and still write an older copy of a file that you changed seconds before: if the hash differs, wait 10 seconds, send it again, and check again. When the resend fixes it, record `TRANSFER_CAUGHT` (`references/results.md`).
  2. **device_bash with a here-document**, for one text file under about 2 KB: `cat > "<file>" <<'DD_EOF_x7'`, then the text, then `DD_EOF_x7` on its own line. Do not send a file as encoded text in a command: that costs far more usage than a transfer.
  3. **Chat mode** (the desktop is off, asleep or not linked, or its tools disappear): retry the call one time, then tell the user in one line. Send each job file with `SendUserFile`: the files of `files/`, CHANGES.txt, PROPOSAL.md and changes.patch. A file sent this way has a `fileUuid`, which `device_commit_files` also takes when the desktop is back.
     - If the job is sealed, send MANIFEST.txt last, and put the exit line in the reply.
     - If the job is not sealed, it has no MANIFEST.txt and no exit line, because `ddctl seal` needs the desktop. Say "not sealed" in the reply. The leases run out, and the index then shows the job as INTERRUPTED.
     - In the reply (in an unattended run, with `SendUserMessage`), give the project id, the job name, and the folder for the files: `Durable-Dispatch/projects/<id>/jobs/<job>/`, with the changed files under `files/`. Give the next step: when the computer is on, the user says "resume the handoff" in this chat. The user can also put the files into that folder and say it in a new chat with the folders connected.
     - If the computer never answered in this session, no job exists and you did not read the files. Send nothing, and do not guess file content. Say that the work is not started, and ask the user to send the request again when the computer is on.
     - When the desktop is back, a cloud session saves the files with `device_commit_files`. Then it seals the job (`references/worker.md`, step 8), or checks a sealed job with `ddctl accept`. A session that finds the files in the job folder finishes the job as an INTERRUPTED job (`references/recover.md`).
- If the desktop is online but Durable-Dispatch is not connected, find or create it as `SKILL.md`, "Resume check" says.

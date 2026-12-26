Read this file before a wait or before you start a helper, when ddctl prints `LAST_STEP` or `WRAP_UP`, and before a command that can take more than about 1 minute in `device_bash`. It is for each agent with a cloud workspace.

# Waits, time limits and long commands

## Waits

Before a declared wait (`references/records.md`, "Waits"), first run the `task next` or `step` call that saves your place, then send each result file that exists only in the cloud workspace to the computer (`references/transfer.md`). Then record the save with `ddctl checkpoint <id> [<job>] "<what was saved>" --holder <holder>`, and declare the wait with `ddctl wait`. ddctl asks for a save (`CHECKPOINT_DUE`) only in a declared wait, because a restart in a gap with no declared wait was not seen in the records of 2026-11.

An agent that goes on running while it waits (it checks a worker, a run or a lease) also obeys `agent_max_idle_timeout` ("Time limits" below).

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
3. **Wrap up.** Send each file that is only in the cloud workspace to the computer (`references/transfer.md`). Then record the handoff package:
   - a job: `ddctl yield <id> <job> "<next step>" --holder <holder>`
   - the task: `ddctl task <id> yield "<next step>" --holder <holder>`
   - for a wait, add what it waits for: `--after-job <job>` (ddctl checks that the job has a seal), `--after-time +30m` (or `+90s`, `+2h`, or a time such as `2026-11-27T15:30Z`), and `--wait-for "<text>"` for a wait that ddctl cannot check.
   Write the next step as one action that a new agent can start with no other context. Then stop.
4. **Who continues.**
   - A worker that yields returns `YIELD <job>` to its coordinator. The coordinator starts a new worker for the job at once, with the same model and the ticket path. The new worker claims the job, and starts from the next step in `ddctl index <id>` and PROGRESS.md.
   - A main chat that reaches the limit yields the task, takes it again in the same turn with `ddctl task <id> take`, and continues from the records, not from memory. It gives its task to no helper: a helper starts no helpers, so it could not lead the work.
   - A waiting job or task continues when its prerequisites are met. After each worker ends, the coordinator runs `ddctl index <id>`: a `YIELDED` line is ready. ddctl refuses `claim` and `task take` while a prerequisite that it can check is not met. A wait that only `--wait-for` describes is for you to check.
5. A question to the user ends the turn, and no agent runs until the answer comes. Save first ("Waits" above). The idle limit counts only while an agent runs.
6. A third limit holds for each agent, also on the computer: `max_prompt_hours`, or the hours that the prompt stated. ddctl prints `RUN_LIMIT` (`references/long-runs.md`).

## Long commands (linked session)

Each `device_bash` call stops after 120 seconds, or 180 seconds with `timeout_ms`. When the call ends, the computer also stops each process that the call started: `nohup`, `setsid`, `disown` and `tmux` do not keep a process alive. Do not look for other ways around this limit.

- Run a command that can take more than about 1 minute as `timeout 150 <command>`, with `timeout_ms` 180000. The 30 s margin covers the start and the end of the call. Exit code 124 means that it did not finish.
- End a reply only after a `task next` or `step` line names each run that is still going, so that a new session can find it.
- A run that needs longer goes one of these ways, in this order:
  1. **In steps.** If the program can save its state and continue from it, run steps of about 120 seconds. After each step, run `ddctl step <id> "<run>: step <n> of <m> done" "continue with <command>" --holder <holder>`.
  2. **In the cloud workspace.** If the run needs only project files and open-source tools, stage the inputs, install the tools there, and add the install commands to `cloud-setup.sh`. Run it with your own shell, and send each result file back by file transfer (`references/transfer.md`) as soon as it exists, because the cloud workspace can disappear at any moment.
  3. **By the user.** Give the exact command and the folder. Run `ddctl task <id> next "waiting for the user to run <command>; results in <path>" --holder <holder>`, and read the results in a later call.

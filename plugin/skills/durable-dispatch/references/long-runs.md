Read this file when the user asks for work that runs on by itself, when ddctl prints `RUN_LIMIT` or a line of `ddctl monitor`, and in each scheduled firing of a continuous run.

# Long runs

A continuous run is work that goes on in new sessions until it is done or reaches its limit, for up to a week or longer. Three parts keep it going:
- **The agent of the run** does the work. It saves each step in the records, as in each task.
- **The watchdog** is one scheduled task on the user's account. It fires each hour. A firing finds a stopped agent and continues its work from the records.
- **The local monitor** is `ddctl monitor`. It runs in the shell on the computer (`device_bash`). That shell stops each program when its call ends, so each agent starts the monitor again: the agent of the run at each wait, each firing at its start. The monitor checks the limit, the agent and the watchdog, and the lines that it prints say what to do.

## The limit of a prompt

`max_prompt_hours` (default 4, whole hours from 1 to 168) is the longest time that the work of one prompt runs. `ddctl task <id> start` starts the clock. The limit holds for each task, also with no continuous run.

- A prompt can always ask for fewer hours than `max_prompt_hours`.
- A prompt can ask for more hours only when `enable_user_prompt_to_override_max_prompt_hours` is `on` (the default). Then the hours of the prompt win, also above 168.
- Whole hours only. Round a time in other units down to whole hours, and to at least 1. A shorter time that the prompt names is yours to keep.
- `RUN_LIMIT` (exit 7 from `timer` and `step`): start no new step. Save your place (`ddctl step`), send each file that is only in the cloud workspace to the computer, run `ddctl task <id> pause "the run limit is reached"`, and tell the user what is done, what is left, and that a new prompt continues it. A worker yields its job instead.
- A message of the user while the task is active is a new prompt too. Add `--new-prompt` to the next `ddctl step <id> "<next step>" --holder <holder>`: the hours count from then. Only the holder of the task does it, only for a message of the user, not for a wake-up, a worker or a scheduled firing. A continuous run keeps the hours that the user gave it.
- A new prompt that continues a paused task gets a new limit: `ddctl task <id> take <holder> 30` does it. When ddctl refuses the take with `RUN_LIMIT` and the user asked in a new prompt, add `--new-prompt`.

## Start a continuous run

Start one only when the user asks for work that runs on by itself, such as "run this for 3 days", "keep going until it is done" or "work on it overnight".
1. Size the task: one job or a plan (`SKILL.md`), and read the files of its row. Start or take the task.
2. Start the run: `ddctl run <id> start <hours> --prompt --holder <holder>` with the hours that the prompt states, or `ddctl run <id> start default --holder <holder>` when it states none. When ddctl refuses, tell the user why in one line, and start the run with the hours that ddctl allows.
3. Create the watchdog with `create_trigger`:
   - `cron_expression`: `0 * * * *` (each hour).
   - `requires_local_device`: true, and `folders`: the Durable-Dispatch folder and the project folder, as `get_device_info` gives them just before the call.
   - `name`: "Durable Dispatch run: <id>". `notifications`: push on. `initiation`: human_request. Leave `permission_mode` unset.
   - `prompt`: "Use the durable-dispatch skill. This is a scheduled firing of the continuous run of project <id>, in the folder <project folder>. Read references/long-runs.md, section "Scheduled firing", and do what it says. When the run is over, switch this scheduled task off."
4. Record it: `ddctl run <id> watchdog <trigger id> --holder <holder>`.
5. Tell the user in one line: the hours, the time when the run ends, and the name of the scheduled task. When the result of `create_trigger` does not give `permission_mode` as `auto`, add that a firing stops at each approval, and that the user can switch the task to "Automatically approve" in its settings.

## While the run goes on

- Work in steps, as in each task. At `WRAP_UP`, yield the task and take it again in the same turn (`references/limits.md`, "Time limits").
- Wait with the monitor, not with `sleep`. In `device_bash`, with `timeout_ms` 180000: `timeout 170 bash "<Durable-Dispatch>/bin/ddctl" monitor <id> --seconds 150 --holder <holder>`. It checks each 30 seconds, and it ends early when a line asks for an action. It also keeps your lease.
- Ask the user no question while the run goes on. Take the most reasonable reading, record it with `ddctl log`, and go on. Before an action that you cannot undo, save your place, yield the task with `--wait-for "the user's answer: <question>"`, ask, and end the turn.
- When your turn must end before the run is over, save the next step, then call `send_later` with `delay_minutes` 1 and the message "Continue the continuous run of project <id> from the records." The watchdog continues the work if that wake does not come.
- At a usage limit, sessions stop. The watchdog continues the work after the limit resets. The hours of the run count on.

## Scheduled firing

Each firing is a new session with no memory of the run.
1. Choose the holder name `linked-w<HHMM>`, with the UTC time from `date -u +%H%M`.
2. Find the Durable-Dispatch folder (`SKILL.md`). A firing that only checks needs no other file of the skill. If `device_bash` does not answer after one retry, the computer is off or asleep: end the firing with no change. The next firing tries again.
3. Run `ddctl monitor <id> --fired --holder <holder>` in `device_bash`. It records the firing and starts the monitor again. Act on its lines (table below).
4. After a `RESUME_DUE` line: `ddctl task <id> take <holder> 30 --continue-run`. Exit 4: another agent holds the task, so end the firing. Otherwise you are now the agent of the run: read `references/records.md`, `references/cloud.md`, `references/protocol.md` and `references/worker.md` in one message, record the entry that ddctl asks for, and continue from the next step.
5. Never use `claim --force`. A firing that only checks ends in a few tool calls.

## Lines

| Line | It means | What to do |
|---|---|---|
| `RUN_OK` | An agent holds the task. | Nothing. A firing ends. |
| `RUN_WAITING` | The task is yielded and waits. | A firing ends, unless you can see that a wait that ddctl cannot check is met. Then take the task as for `RESUME_DUE`. A wait for the user's answer is never met in a firing. |
| `RESUME_DUE` | No agent holds the task, and it can go on. | Take the task with `--continue-run` and continue (Scheduled firing, step 4). |
| `RUN_LIMIT` | The run reached its hours. Exit 7. | Pause the task if it is not paused, switch the scheduled task off (`WATCHDOG_OFF`), and tell the user. |
| `RUN_DONE` | The task is done, so the run ended. | Switch the scheduled task off, and tell the user what is done. |
| `RUN_ENDED` | The run ended: a pause, `ddctl run <id> end "<why>" --holder <holder>`, or a new task. | Switch the scheduled task off. Only the user continues the work. |
| `RUN_NONE` | The project has no run. | A firing finds its own scheduled task with `list_triggers` by its name, and switches it off. |
| `WATCHDOG_OFF` | The run is over, and the line names its scheduled task. | Switch it off: `update_trigger` with `enabled` false. Never delete it by yourself: a delete also removes the chats that it started, and it cannot be undone. In a firing, send the user one message with `SendUserMessage`: why the run ended and what is done. |
| `WATCHDOG_DUE` | The run has no scheduled task on record. | Create it (Start a continuous run, steps 3 and 4). A firing finds its own task with `list_triggers` by its name, and records it. |
| `WATCHDOG_STALE` | The scheduled task did not fire for 150 minutes. | Check it with `list_triggers`. If it is gone or off, create a new one and record it. If it is on and fails, tell the user. |
| `MONITOR_RESTARTED` | The monitor did not run for more than 65 minutes. | Nothing: it runs again now. |

`ddctl run <id> show` gives the hours, the end time, the scheduled task, the last firing and the last check of the monitor. `ddctl index <id>` prints a `RUN` line for a continuous run, and `RUN_LIMIT` when its limit is reached.

## Limits

- The watchdog fires at most each hour, so a stopped agent can wait up to about one hour, plus the rest of its lease (at most 30 minutes), before a firing continues its work.
- The watchdog needs the computer. While the computer is off or asleep, no firing changes anything, and the hours count on. Tell the user at the start: "Keep computer awake" in the settings of the app (Settings, "Desktop app") keeps it on, but a closed lid still puts it to sleep.
- Each firing uses some usage, also when it only checks.

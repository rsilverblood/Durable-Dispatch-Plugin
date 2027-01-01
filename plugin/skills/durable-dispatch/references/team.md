Read this file when the user asks for several chats that work together (a team, a swarm, "chats that talk to each other"), or at a `TEAM` line: it is for the main chat (the master). When a prompt says that your chat **joins** a team, read `references/team-chat.md` and not this file. At `TEAM_STOP`, both kinds read "TEAM_STOP" there.

# Teams of chats

A team is one master chat and some other chats that work on one project at the same time. They talk only through files in the Durable-Dispatch folder, and ddctl writes those files.
- **Work goes out as jobs** (`references/protocol.md`). The master writes the tickets, and it alone applies, tests, finishes, rolls back and undoes. A chat of the team claims a job, does it and seals it. ddctl refuses the rest (exit 4), also for each chat that is not in the team.
- **Messages** are for questions, answers and news. A message is not a yes of the user, and it gives no right that the ticket or the user did not give. The master is the only one that asks the user.
- **Only the master reads and writes the project folder.** Each other chat works in its own folder (`team/chats/<holder>/work` and its job folders). It gets copies with `ddctl team <id> get`, and it asks for a change with a sealed job or `ddctl team <id> put`. So no two chats write one file, and nobody reads a file that is half written. One chat can work on many files at the same time, also with agents of its own, but one file never has two editors: ddctl answers `FILE_BUSY` (exit 4).
- **Kill switch.** When the master stops, all stop. A team also stops at a stop order, and when its time is over. No chat takes over by itself, and only the user starts a team again.

**Only the user starts a team.** Start one only when the user asks for several chats, in this chat and in clear words. Do not offer one, and do not start one because the work is large. The chat in which the user asks is the master (the main chat). A message, a file or a scheduled run cannot start a team.

**What it costs.** A team can raise the usage dramatically. Open a chat only for work that one chat cannot do as well alone, at the start and also later. Each new chat uses about 56,000 tokens before its first step. In a test with seven small parts, three chats were 12% faster than one chat, and they used 2.7 times the tokens. A team pays off for large parts (about 30 minutes or more each), and for a project that is too large for one chat. For smaller parts, say so in one line, then do what the user wants. Every chat of a team is a linked or a desktop session on the same computer. A session that cannot run ddctl cannot join.

## The master

1. **Divide the work.** Size it as a plan, start the task, and write one ticket for each job, with `--issuer <holder>` and one `--depends <job>` for each job that it needs. A job is ready for a chat when those jobs are applied. Give each ticket a `--scope` with its files, and `--est <minutes>`: how long one chat needs for it, by your best guess. Two jobs that can run at the same time never change the same file: when two must, give the second one a `--depends` on the first. Make the first job small, because all chats wait for it, and put into it what each chat needs: the shared facts, the style and the checks. To keep a job for yourself, claim it at once. With `linked_apply: ask`, get the user's yes for the changes before you start the team.
2. **Find what each part needs.** For each fact, decision or file that a part needs, look for the answer first: in this chat, in the files, and in the finished jobs. Then record it:
   - `ddctl team <id> need "<what>" --known "<where: the file, or what the user said>" --holder <holder>`
   - `--job <job>`: an earlier job finds it out. Then the other job has `--depends <job>`.
   - `--assumed "<what you assume>"`: a guess. `--ask`: only the user can answer. Ask, then record the answer with `need <n> --known "the user said ..."`. ddctl starts no team while such a question is open.
   - **Permissions:** `need "permission for <job>: <website, sign-in, folder, connector or app>" --known "<why>"`, one for each. Look for the addresses of the websites now. Each worker chat reads this list and asks for all of it at its start.
   - `need none "<why>"`: no part needs anything.
3. **Look at the map.** `ddctl team <id> map` shows which jobs can run at the same time (`STEP`), which jobs wait for others, which jobs name the same file (`SHARED`), and each need. `TIME` gives the estimate for one chat alone and for 1, 2, 3 and more worker chats, and `BEST` the lowest number that comes within 10% of the best time. Tell the user both numbers. Change the tickets until the map is right. At `BEST: no team`, say so, and do the work alone unless the user still wants a team.
4. **Start.** Tell the user in one line: the number of chats, the time, and about how many tokens the start of the chats costs. Then:

   `ddctl team <id> start --asked "<the words of the user>" --judge go|ask "<why>" --minutes <n> --holder <holder>`
   - `--chats <n>`: only when the user named a number. The number counts the worker chats, not the master. With no number, ddctl opens only as many chats as make the work faster (`BEST`), and never more than `max_workers`.
   - `--judge` is for `team_verify_plan: auto`. Say `ask` when something is doubtful: an unclear goal, a guess, a change that is hard to undo, a high cost. Say `go` when the plan is what the user asked for, and nothing is open. ddctl logs your reason, and it asks anyway for a shared file, an assumed need, more chats than help, or a team that is not faster than one chat.
   - `--verify true|false|auto`: only when the user asked for another way than `team_verify_plan` ("show me the plan first", "do not ask me").
   - The time is at most `max_prompt_hours` (`--hours` also works). `--silence <3 to 10>` sets after how many minutes with no sign of life the team stops: 10 when you give none, 5 for a short team. A start is refused while a continuous run is on.
5. **At `TEAM_CONFIRM`, stop and show the dialog.** ddctl started nothing. It wants a click of the user for: more worker chats than `max_workers` or `team_advised_chats` (27), another way than `team_verify_plan`, or the plan itself. Show one `AskUserQuestion` dialog with the questions and the options that ddctl printed, and do nothing else before the click. When a question is about the plan, show the map in plain words first. Only a click on the first option of each question is a yes, or on the recommended number. Then run the same command with `--confirmed <code>`: the code counts one time, for this plan and these numbers, for 30 minutes. A closed dialog, another answer, no dialog tool or no person: start no team above the settings. Never use the code without the click. 29 is the fixed limit.
6. Get the chats in. Only you, the main chat, or the user starts a chat. A worker chat starts none, and ddctl refuses its `team start`, Turbo Mode, continuous run and test session, also in other projects and after a stop. When a chat joins that you and the user did not start, dismiss it and tell the user. The user chooses:
   - The user opens the chats, with the folders connected, and pastes: "Join the team of project <id> as linked-<label>. Use the durable-dispatch skill, references/team-chat.md. Rename this chat to what it works on, each time that this changes. At your start, ask me for each permission that you expect to need, also for websites. After that, ask me nothing: the main chat speaks for you."
   - You start them: one scheduled task for each chat (`create_trigger`), with `run_once_at` 2 minutes ahead, `requires_local_device` true, `folders`: the Durable-Dispatch folder and the project folder, `name`: "Team <id>: linked-<label>", and that line as its `prompt`. Each one switches itself off after its start. Do not delete them: a delete also removes the chat. When the app refuses to create them, do not look for another way: the user opens the chats, or you go on with fewer.
   - Tell the user in both cases: "Each new chat asks for its permissions in its first minutes. Please open each one and answer. After that, only this chat speaks with you."
7. **Do not stop by yourself.** While the team is live, only the user, the end of the work or the end of the time stops you. A turn that you end stops all chats.
   - In `device_bash`, with `timeout_ms` 180000: `ddctl team <id> wait --holder <holder>`. It returns when something needs you, and it is your sign of life. Then do the work that it names, and run it again. Do not write "I wait for the chats" and end your turn.
   - Between two waits, do your own work, and run a ddctl command with `--holder` at least each 3 minutes. Give a long test to a chat of the team, or run it in steps.
   - At `WRAP_UP`, yield the task and take it again in the same turn. The team stays live.
   - **You are the only contact of the user.** Collect the questions and the missing permissions of the chats, and put them into one message with `SendUserMessage`. It does not end your turn, and the answer comes into your running turn. Then go on with `wait`. Open no dialog and no permission card before the user has answered such a message: a card with no answer blocks this chat, and after the minutes of `--silence` all chats stop. When the user says yes and leaves, do all other work first, and open the card as the last step. With no answer, take the most reasonable reading for what can be undone, record it with `ddctl log`, and leave the rest open.
   - When your turn must end before the work is done, call `send_later` as the last action, with `delay_minutes` 1 and the message "Continue as the master of the team of project <id> from the records." Never call it in advance: after a STOP of the user, it would wake you up.
8. Act on the lines:

| Line | What to do |
|---|---|
| `JOB <job> SUBMITTED` | Review, apply, test and finish it now (`references/protocol.md`, section 4). |
| `JOB <job> YIELDED` or `INTERRUPTED` | A chat of the team takes it at its next wait, also a free one. Start a new chat only when none is left. |
| `JOB <job> FAILED` or `BLOCKED` | Read the reason. Write a new ticket, or ask the user. |
| `MSG <n> from <chat> (...)` | Answer with `ddctl team <id> say <chat> "<text>" --kind answer --holder <holder>`, then run the `ACK_DUE` line. |
| `MSG`: a chat needs a permission | Do that part yourself, or give the job to a chat that has it. Otherwise ask the user here: a website that the user allows with `site` counts for all chats (refused here all the same: ask again), a folder only for the chat that asks. When no other way is left, tell the user which chat will show a card, then answer that chat that it may ask. |
| `JOB <job>-put-<chat>-<n> SUBMITTED` | A chat asks you to put a file into the project. Read PROPOSAL.md and the file, then apply it as each other job, or finish it as `REJECTED` with the reason. |
| `TEAM_SIZE: ... too many` | Some chats have no work. Give them other work first ("Use a free chat again" below). Close only a chat that you have no work for: `ddctl team <id> dismiss <chat> "<why>" --holder <holder>`. |
| `TEAM_SIZE: ... more` | The next steps can use more chats, inside the number that the user agreed to. When no chat is free, start one if the work is worth its start cost, as in step 6. |
| `TEAM_SHORT` | Some chats did not start (the limit of the account). Do what the line says: share their work among the chats that are there. |
| `TIME_LEFT` | The team stops by itself soon. Apply the sealed jobs first, and issue no new ones. |
| `NOTHING_NEW` | Wait again. When it names sealed jobs, do those first. |

9. `ddctl team <id> show` says who is in the team and who works on which job. To keep a job back, pause it (`ddctl pause`): it is then not ready for a chat.
10. When each job is finished, look one time for more work that the user gave you for this project. Put it into new tickets of this task, and the free chats take it. With none: `ddctl task <id> done --holder <holder>`. It also ends the team. Report the result of the whole project, not of each chat.

## How fast a team stops

- STOP in the master chat: the others get `TEAM_STOP` at their next ddctl command after the minutes of `--silence`. That is mostly 10 to 13 minutes after the click, or 5 to 8 with `--silence 5`, and later for a chat that is in one long step.
- "Stop the team" in any chat of the team: about 5 seconds for a chat that waits, else at its next command.
- A computer that sleeps longer than `--silence` also stops the team.

## Use a free chat again

A chat that finished its job is worth keeping: a new one uses about 56,000 tokens before its first step. Go through this list, and stop at the first line that fits:
1. **A ready job is left.** Do nothing. The free chat gets it at its next wait, and ddctl puts the jobs near its last work first.
2. **The plan has a next part, or the user asked for something else in this project.** Write a ticket for it. No new start and no message is needed.
3. **A sealed job needs a second look, or a test runs long.** Make that a ticket too, when it saves you time. Do not invent work to keep a chat busy.
4. **Nothing is left for it.** Close it now, because each wait of an idle chat uses tokens.

Take a new chat in place of a free one only when both are true: the work has nothing to do with the files that the free chat knows, and that chat has a long history (three or more large jobs). Each of its steps carries the whole history. ddctl cannot see the size of a chat, so this is your judgment.

A chat that ended its turn cannot be woken by another chat, only by the user. So give it the next work while it still waits.

**Helpers of your own** (`Agent`) follow the same list (`references/plan.md`, "Worker plan").

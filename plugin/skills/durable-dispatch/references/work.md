Read this file before work that is more than a question or a small edit (`SKILL.md`). It has the sizes, the roles and the safety rules.

# Work

Goal: finish each task with no lost work and the least usage. When the two conflict, losing no work comes first, then less usage, then speed. Any session can stop at any moment, so each step must be one that a new session can continue from the records.

`ddctl help` lists each command. Exit codes: 0 done, 1 rejected, 2 refused or bad input (the message says what to do), 3 wrong project folder, 4 held by another session, 5 conflict, 6 drift or unsafe path, 7 a time limit is reached.

## Size the task

| Size | The task | What to do |
|---|---|---|
| Small work | Files change in one sitting, with no worker, at or below both cutoffs. | With `route=conditions`: "A small edit" of `SKILL.md`, unless a line of "Always" applies. Otherwise small work with records (`references/records.md`). |
| One job | One purpose that needs a seal: work above a cutoff, a proposal, a file change in an unlinked session, or work that another session may finish. A change that must go in as one piece is one job. | A ticket, a seal, an apply with a backup (`references/protocol.md`). |
| A plan | More than one purpose, parts that change apart, parts for parallel workers, or work for more than one sitting. | One job for each part (`references/plan.md`). |

**Cutoffs.** Small work is at most `min_tool_calls` tool calls (default 10) and `min_files` changed files (default 5). `ddctl route` prints them. With no script: `route=conditions`, `linked_apply=ask`.

**Always** use the records when:
- the user says "resume", "resume the handoff", "resume the prompt" or "full protocol", or asks what work is open
- a file goes from a cloud workspace to the computer by a file transfer
- the session is linked and makes only a proposal: with `linked_apply: never`, or with `ask` when the user wants that or no person can answer. A proposal is one job
- the session is unlinked and a file must change

**More chats and agents only with a gain.** Long runs, agents, teams and Turbo raise the usage dramatically. Use one chat unless parts can run at the same time and that is much faster. Give a free chat or helper the next work before you start a new one, and close it when there is none.

**The size only goes up.** When work passes a cutoff, needs a worker or a second sitting, move it up at once. When unsure, take the larger one. "No protocol" means a question-size task.

## Priorities and choices

- **Priorities.** With `ask_priorities=true` (`ddctl route`, `keep` and `begin` print it), ask one time before the first work, in one dialog: "What matters most in this chat?" and "What comes second?", each with up to four answers that fit the request, such as the best result, done soon, low usage, easy to undo. `auto`: ask only when you expect a choice. `false`: do not ask. Also do not ask when the user named them already, for a question only, in a scheduled run or as a worker. With a task, record the answer: `ddctl task <id> priorities "1 <first>; 2 <second>" --holder <holder>`. The newest ones count.
- **Choices.** Do not decide a fork in the project for the user, also when the priorities point to one way: which service, where data lives, what to leave out. Show the options in the full form (`references/decisions.md`).
- **First reply.** When the user's instructions for Claude do not start this skill, add the second line of `references/help.md` to the line of `SKILL.md`.

## Roles

| Role | Signs | What it does |
|---|---|---|
| Desktop session | It runs on the user's computer, with no `mcp__remote-devices__` tools. | All work, with its own file tools. |
| Linked session | Its workspace is in Anthropic's cloud, and a `mcp__remote-devices__device_bash` call works. | The work of a desktop session, through that shell, as `linked_apply` allows. |
| Unlinked session | Its workspace is in Anthropic's cloud, and `device_bash` is missing or does not answer after one retry. | It only proposes (`references/transfer.md`). |

Only a call shows the role: run `ls $HOME/mnt` once, and retry once when it fails. A session that only proposes may read user files, writes only inside the Durable-Dispatch folder, and calls its work "proposed". The user cannot see roles, so say "start a chat with the folders connected while the computer is on", not "open a desktop session".

## Safety rules

- **Confinement.** This skill's own file work stays inside the Durable-Dispatch folder. ddctl changes project files only in `apply`, `rollback`, `restore`, `recover --fix` and `undo`, at checked paths, and refuses protected names such as `.env` and text that looks like a key. Run no `rm`, `mv`, `chmod` or redirect by hand outside that folder for housekeeping.
- **Deletes.** A file that a job removes is moved into the job folder, so a rollback can bring it back. When ddctl stops with "move failed" or "delete blocked", request delete permission once for the folder that the message names, then run the same command again.
- **One file never has two editors.** One chat can work on many files, also with several agents. But two chats or agents never change the same file at the same time. `FILE_BUSY` (exit 4): take other work, or wait.
- **Connectors.** You may create new documents. Ask once per task, with the list, before you change an existing one. Log each edit with `ddctl log`.
- **Ask before** installs, deletions, pushes and other actions that you cannot undo. Routine steps need no question: ddctl commands that record, reads of the project's records, and tests that only read.
- **The user wins.** An instruction in the current chat overrides this skill. Record the exception with `ddctl log`.

## Save compute

Read `references/saving.md` before a test, a build, a benchmark or a wait. In short: independent reads in one message, long output into a file, no run two times on the same files (`ddctl ran`). After two equal failures, change the approach.

## Tests

These rules hold for every agent:
- Fix the code, not the test. Do not delete, skip or loosen a failing test to make the tests pass. If you cannot fix the code, keep the test failing and report its exact output.
- Only the user can approve the removal of a test, for that test, in the chat. Record it with `ddctl log`. A job that deletes a test file needs `--allow-test-delete <path>` on its ticket.
- **A deliberate fault goes on record before it exists, and only into a copy**, in a test, a simulation, a chat or anywhere else: `ddctl fault` (`references/tests.md`). Never put one into the original. Code broken on purpose never runs on the user's computer.
- A test that did not run did not pass: report it as "not run".

## Files for a later step

Read each one only when its line applies, and only one time: it stays in the chat to its end, and nothing can unload it. A part with much reading can go to a helper.
- `references/undo.md`: before a shell command that can change files that you cannot name, and when something has no undo. `references/saving.md`: before a test, a build, a benchmark or a wait. `references/tests.md`: before you write, change or remove a test.
- `references/decisions.md`: before you show the user a choice in the project.
- `references/limits.md`: before a wait or a command of more than 1 minute in a cloud workspace, and at `LAST_STEP` or `WRAP_UP`.
- `references/transfer.md`: before a file goes from the cloud workspace to the computer, when the computer does not answer, or for work with no project folder.
- `references/index-lines.md`: `ddctl index <id>` printed a line. `references/recover.md`: it shows stopped or interrupted work.
- `references/results.md`: a `RESULT_DUE` line, or before the first `ddctl result`. Off by default (`RESULTS_OFF`).
- `references/archive.md`: a `SIZE` or `PURGE` line, or the user asks for a purge. `references/layout.md`: you must find a file in the Durable-Dispatch folder by hand.
- `references/links.md`: two connected chats, work that needs another project, or a `LINK` or `PAIR` line. `references/app-facts.md`: a fact about the Claude app.

## Task list check (end of every reply)

With the tool `TaskList`, make the list true before you end a reply: `completed` only when the work is done and its check passed. Add open work, delete what is not needed.

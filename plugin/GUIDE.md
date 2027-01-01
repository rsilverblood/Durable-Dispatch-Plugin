# Durable Dispatch: user guide

Durable Dispatch keeps work on your computer safe when a Claude session stops early. A session can stop at a usage limit, a closed app, or a restart. With this plugin, the next session can see what was done, what is left, and how to continue.

Plugin version 2.4.0, with the helper script ddctl 1.27.0. The author tested it on one Windows computer with the Claude desktop app, in the Linux shell that the app gives to Claude. It was tested only on Windows: for now, do not expect it to work on macOS, on Linux or on a phone.

> **EXPERIMENTAL. Use it at your own risk.** Durable Dispatch is an experiment, and it is not meant for production code. You get it as it is: with no warranty, and with no guarantee of support. Make your own backup of all data that you cannot afford to lose, because the undo of this plugin does not replace a backup. The author is not liable for any loss or damage, as far as the law allows. The exact terms are in [NOTICE.md](NOTICE.md) and [LICENSE](LICENSE).

> **Before you use it: some features use a lot more of your plan.** Long runs, parallel agents, teams of chats and Turbo Mode can raise your usage dramatically. Use them selectively, for work that needs them. This plugin does not suit every project or every chat: for a quick question or a small one-time change, you may not need it.

## What it does

- **Can undo each change.** Say `Undo the last change`, also in a new chat. The plugin puts back the files of the last small edit or the last finished job. Say it again to go one change further back. Before it puts files back, it saves them as they are now, so an undo can be taken back too. When a file changed again more than an hour after the edit, maybe by you, Claude asks you first. A file with a protected name, such as `.env`, gets no copy, so an undo cannot bring it back. Changes that you make yourself, and changes from before you installed the plugin, have no restore point.
- **Sizes each task, and starts only when it pays.** A question costs almost nothing. Small work (at most 10 tool calls and 5 files, by Claude's estimate) gets a restore point with one short call, and no other records: in 12 trials the full records cost 7,000 to 11,000 tokens for a small edit. Larger work becomes one or more jobs. A job is one change with one purpose, kept in its own folder with a seal (see "Seals each change"). The plugin also starts for a resume or a handoff, for the words "full protocol", and when a chat with a cloud workspace sends files to your computer. Such a chat also starts the plugin for each change of your files while `linked_apply` is not `auto`. You set the two cutoffs with `route_min_tool_calls` and `route_min_files`. With `route: always`, small work also gets a task record.
- **Records each step.** Each task has a "next step" line that a new session can start from, and a list of approaches that failed.
- **Seals each change.** A job holds the full new files, their fingerprints, and a completion code. A damaged or half-made job cannot pass.
- **Applies with backups.** The helper script checks that your files did not change in the meantime, saves a backup, copies the new files, and can roll the change back. The backup of a finished job stays, so that you can undo it later.
- **Is not a memory.** A chat reads only the records of the project that you name or work in. When you ask what is open and name no project, it lists only project names, and asks you which one. A thing that each chat must know belongs in your instructions to Claude in the app settings (setup step 4). The file `PREFERENCES.md` of this plugin holds only the settings of the plugin.
- **Keeps tests honest.** Claude does not delete, skip or weaken a failing test to make the tests pass. The helper script enforces one part of this rule: it refuses a job that deletes a test file without your yes, one file at a time. It names each changed test file for the review. It cannot see a test that is weakened inside a file (see "Limits that you must know"). Each new or changed test must be shown to fail without the change and to pass with it. Each test must measure what its name says, at the place where a failure would show, and protect a goal of your project. A test of a safety guard attacks only stand-ins in its own temporary folder, so a failure cannot harm real files.
- **Keeps the task list true.** At the end of each reply, Claude reads the task list (the Progress list in the app). It marks a task done only when the work is done and checked, keeps open work open, and removes tasks that are no longer needed.
- **Stops before a restart can hurt.** Claude's cloud workspace is a temporary computer at Anthropic, and it can restart. An agent is a Claude session that does a part of the work there. An agent stops at two time limits that you set (`agent_max_running_timeout` and `agent_max_idle_timeout`). It saves a handoff package into the Durable-Dispatch folder: the next step, what the work waits for, and the files so far. A new agent continues: at once, or when the things that it waits for are ready. `ddctl step` records a step and checks the time limits in one call. `ddctl checkpoint` records each save before a long wait, and the script prints `CHECKPOINT_DUE` when an agent comes back from a long wait with no save.
- **Can keep a record of real results (off by default).** With `real_world_results: on`, the folder `Durable-Dispatch/real-world-results` gets one file for each chat, named by the chat id. Each entry is one time that the plugin helped (for example, a restart of the cloud workspace with no work lost), or one time that it missed. The entries say what happened, never what the task was. They are for you, to see whether the plugin works as intended. A chat may read them, those of other chats included, but only to measure how well the plugin works in real chats, never as a memory of your tasks. Each read goes through the helper script, needs a stated purpose, and is written into `real-world-results/READS.log`, so you can see who read what and why. No entry is changed later: a wrong entry gets a correction entry. A correction can name the wrong entry, in its own chat or in another one, with its right event or its right yes, no or unknown answer. The summary then counts the entry as corrected, and the wrong entry stays as it is. The helper script also records evidence by itself, at the moment that an event happens: a job that one chat made and another chat applied, work that went on after a stop or after a restart of the cloud workspace, a half apply that it repaired, a restore, a damaged file that it caught, and each step that it refused. These lines are in `real-world-results/AUTO.log`. They hold codes and counts only (the project id, the job name, the session name, minutes, a number of files), never task text. For the rarer events, the script asks the chat for one entry that says if the records were necessary: yes, no or unknown. `ddctl results --summary` gives the counts, with one `VALUE:` line (helped, refused, missed) and one `NEEDED:` line. Two more lines split the missed saves: `MISSED_SAVES:` says how many had a restart of the cloud workspace in the same minute (work was at risk) and how many came in a wait that the session declared, and `MISSED_SAVE_MINUTES:` gives the length of the gaps. `ddctl results --show` prints the entries, then the lines of `AUTO.log`. Two settings give you control: `real_world_results` turns the record off, and `results_reading` can make each read need your yes, or stop reads.
- **Keeps your settings yours.** You can edit the settings file by hand. When you ask Claude to change a setting, it uses `ddctl prefs set`, which refuses a value that is not an option, keeps your comments, and writes each change into `PREFERENCES-LOG.md`. `ddctl prefs --check` also tells you when two settings work against each other.
- **Runs long work on by itself, within your limit.** `max_prompt_hours` (default 4, whole hours from 1 to 168) is the longest time that the work of one prompt runs. A prompt can always ask for fewer hours. It can ask for more only when `enable_user_prompt_to_override_max_prompt_hours` is on (the default). When you ask for work that runs on by itself ("run this for 3 days"), Claude starts a continuous run: one scheduled task on your account fires each hour and continues the work when its agent stopped, and `ddctl monitor` checks the run in the shell on your computer. At the limit, Claude saves, pauses the task, switches the scheduled task off and tells you. The switched-off task stays in your list, because a delete would also remove the chats that it started.
- **Lets several chats work together, with one master (new, and only when you ask).** The chat in which you ask is the master. It divides the work into jobs, looks for the answers that already exist (in the chat, in your files, in finished jobs), and makes a map: which jobs can run at the same time, which must wait, and which name the same file. From the map and an estimate for each job, the script works out how long one chat needs, how long 2, 3 or more chats need, and the best number: the lowest one that comes within 10% of the best time. When a team is not faster than one chat, it says so. Then that many other chats do the jobs, and never more than `max_workers`. When you ask for more chats than that, or for another way than your settings, a dialog asks you, and nothing starts before your click. There are three limits. `max_workers` is your own (4 when you change nothing). `team_advised_chats` is the advised maximum (27 when you change nothing), so that two more chats stay free for your other work: above it, the dialog comes each time, and you decide. 29 worker chats is the fixed limit, 30 with the master. No setting changes it, because Claude itself limits the chats that run at the same time. Your account can have a lower limit for chats that run at the same time. Then some chats do not start. After 5 minutes (10 minutes in a team of more than 10), the master hears how many are there, tells you, and shares the work among them. No job is lost. The setting `team_verify_plan` says if you confirm the plan each time. The chats talk through files in the Durable-Dispatch folder: each chat has its own `speak.md` (what it says) and its own `ack.md` (what it has read). Only the master reads and writes your project folder. The other chats work on copies in their own folders, and they send requests such as "take file X, put it into the project as Y". The master checks each one, puts it in with a backup, and can undo it. A chat that finished its job gets the next one: first a job near the files that it worked on, then any other ready job, then a part that you asked for in the meantime. So the plan needs fewer new chats, and each of those would use about 56,000 tokens before its first step. A chat that changes to other work gives itself a title that fits, when the app lets it. When it cannot, it writes one message for you: what it does now, in which files, and what it did before. The master closes a chat only when there is no work for it. **Permissions come at the start.** In its first minutes, each new chat works out what it will need, websites first, and asks you for all of it: websites, sign-ins, folders, connectors, apps. After that, it asks you nothing. The main chat is the only one that speaks with you: it collects the questions of the other chats and puts them to you in one message. A chat shows a later permission card only when no other way is left, and then the main chat tells you first. Only the main chat starts other chats: a worker chat starts none, and a helper starts neither a chat nor a helper, so their number cannot grow by itself. The script refuses a worker chat that tries to start a team, Turbo Mode, a continuous run or a test session. A chat that is not in the team cannot take its jobs. You can halt everything from one place: when the master stops, all stop. With no sign of life from the master for 10 minutes (or less, down to 3), each chat saves its work and ends. The master does not stop by itself while the team works. You also set a time, for example 20 minutes, after which the team stops by itself. A team uses more tokens: in a test with 7 small parts, 3 chats were 12% faster than one chat and used 2.7 times the tokens. In a test with 5 real chats, a website with 11 files took 5 minutes. Use a team for large work that divides well. Say, for example: `Build this with a team of two other chats, for 60 minutes at most.` Claude can start the other chats with one-time scheduled tasks when you ask for that. Or you open them and say in each one: `Join the team of project my-app as linked-a.`
- **Asks what matters to you, and measures each recommendation against it (new).** At the start of a chat, Claude asks for your first and your second priority. When your project has a fork, you get the title, the full problem, a full example, a table of the options with pros and cons, a table of how each option fits your latest priorities, and a recommendation with its reasons. The script keeps your priorities and your choices on record, so a later chat does not ask again. The setting `ask_priorities` switches the first question off.
- **Teaches itself (new).** Type `/ddhelp`, or ask `What can Durable Dispatch do?`, and Claude explains it in the chat, with example prompts for your own project. It can try one with you on an invented file. The first reply of each chat says how to ask (setting `help_line`). `TUTORIAL.md` is the same tour to read.
- **Shows you a better prompt before it runs (new).** Say `Preview this prompt: ...`. Claude compares it with what the plugin can do, and shows the new prompt with a short list of what changed and why. Your goal and your scope stay. A dialog asks: run it, change something, or write your own. Nothing runs before your click.
- **Turbo Mode (new, and only when you ask).** A dialog shows your own limits next to 2x, 4x and Full, with the real numbers: agents at the same time, worker chats, tokens and hours. You pick, or you type your own numbers. Full Turbo is the most that the app, your plan and the computer carry: 64 agents (32 with 4 GB of memory or less), 27 worker chats (`team_advised_chats`, more only when you type it), no token limit, 168 hours. It starts only with a gain: when the plan has no parts that can run at the same time, Claude says so, and you decide. It ends with the work, and your settings do not change. Backups, undo, file checks and the fault record stay on.
- **Connects two chats: selective memory (new, and only when you ask).** Say `Connect this chat to another chat`, and take the code to the second chat. From then on each chat knows the project, the task and the next step of the other one, and both share one board for facts, decisions, questions and answers. A chat reads only what the other chat put there, never the chat itself. You need no global memory for it. `Disconnect the chats` ends it for both. It also ends by itself after 7 days, or after the days that you name. An idle chat does not wake up from a new entry.
- **Keeps two editors away from one file (new).** One chat can work on many files at the same time, also with several agents. But two chats or agents never change the same file: the second one gets `FILE_BUSY` and takes other work. The file is free again when the work of the first one is in your project, or when its hold ends. `ddctl files` shows who has which files. The script cannot stop a chat that writes with another tool, or your own editor.
- **Puts each deliberate fault on record first (new).** Sometimes Claude breaks code on purpose, to see that a test finds it. When a chat stops at that moment, the fault could stay. So the script writes a row into a spreadsheet (`.xlsx`) before the fault exists: which chat, when, why, which file and line, the old and the new text, what must fail, and where the copy is. Only then it makes a copy with the fault. The original never gets it. A new chat sees each fault that was not removed, a task cannot end while one is open, and a faulty copy cannot go into your project. Each chat has its own spreadsheet, and the main chat puts them together into `FAULTS.xlsx`.
- **Makes an index of a large project (new).** From `map_size` on (1.5 MB), Claude makes a list of the files and of the functions, classes and headings in them, with their lines. It searches there first. A second run reads only the files that changed.
- **Loads only what it needs (new in 2.2.1 and 2.2.2).** The first file of the plugin is small (4 KB). It has the steps of a small edit, and a table that says which files each kind of larger work needs. The chat reads those in one message. A chat with only a question reads 4 KB (2.2.0: 20 KB). A small edit also needs only these 4 KB when no other setting asks for records (2.2.0: 31 KB with the file about tests). A small edit with records reads 21 KB (2.2.0: 42 KB), and a worker chat of a team 22 KB (2.2.0: 49 KB). These are the sizes of the files. A simulation of 11 kinds of chats estimates that the cost of these texts goes down by 8% to 90%, most of all in short chats. The rest of a chat (your files, the answers, the app itself) costs what it did, and that is the larger part.
- **Saves compute (new).** The start of small work with records is one call (`ddctl begin`), where it was four. Claude keeps a sorted list of test runs and benchmarks for each project (`ddctl ran`): when neither the test nor the files changed since the last good run, it does not run again. The skill also tells Claude to put long output into a file, to run the tests of the changed part first and the full suite one time at the end, to change the approach after two equal failures, and to stop when the agreed check passes.
- **Opens a project for another project only when you say so.** Each project is closed for the chats of other projects. You can give one project a permission for a time (7 days when you name none, 30 at most): `messages` (short messages), `read` (copies of the files that you name), or `propose` (a job that a chat of the project checks and applies). No level lets a chat change another project directly. Each use goes into the log. Say, for example: `The project website may read docs/api.md of the project server for 3 days.` The script checks what goes through it. It cannot stop a chat that opens a folder with another tool. For that, connect only the folders that a chat needs.
- **Saves work that is only in the cloud.** Some work has no project folder on your computer, for example a long report that Claude builds and sends in the chat. For such work, Claude saves a checkpoint into `Durable-Dispatch/checkpoints` before each long wait.
- **Stays in its folder.** The plugin writes its own records only inside the folder `Durable-Dispatch` in your home folder. Its script changes project files only when it applies a job, takes a change back or repairs one that stopped, and only at checked paths.

## Undo, `/rewind` and git

The plugin has its own undo, because the two known ways leave a gap. `/rewind` is a function of Claude Code, and it belongs to one session: a new chat cannot use it before you resume the old session. It does not track a file that only a shell command changed, and it does not bring back most edits of helper agents. git has none of these limits, but somebody must set it up, learn it and make commits. Many folders with documents, tables or a website have no git. The plugin fills that gap. It replaces neither of the two.

| | `/rewind` of Claude Code | Durable Dispatch | git |
|---|---|---|---|
| **Works in** | Sessions of Claude Code: the terminal, VS Code, the Code tab of the app. The author found no page of Anthropic that names it for normal chats | Normal chats of the Claude app with a folder, on Windows. Claude Code can load it too, but that is tested less | Each folder in which git was set up |
| **How** | A menu with your earlier prompts | One sentence: `Undo the last change` | Commands, or a git program |
| **What comes back** | Files that Claude changed with its edit tools, and the conversation | Files that Claude saved before the change, also when a shell command changed or deleted them | Each file that is in a commit |
| **From a new chat** | No. You must resume the old session first | **Yes** | Yes |
| **How long** | About 30 days, and the last 100 prompts of a session | No time limit. By default, Claude asks you before it deletes old copies | No time limit |
| **Your own later edits** | Can be lost | Claude asks you first when a file changed again more than an hour later. An undo also saves the files as they are, so nothing is lost | git shows a conflict |
| **What it misses** | Files that only a shell command changed, and most edits of helper agents | Files that Claude did not save first, and protected names such as `.env`. Claude must tell you before the change when something has no undo | All that is not in a commit |
| **Cost** | Nothing | A short text in each chat, and one short call for a small edit. By default, Claude also asks you one question before it changes files | Nothing, but you must learn it |

**What the plugin saves, and when**

| What | When | Where in `Durable-Dispatch/projects/<project>` | How long |
|---|---|---|---|
| The files of a small edit | Before the edit, with one short call | `snapshots` | Until a purge |
| A whole folder, up to 300 files and 30 MB | Before a command that can change files that Claude cannot name, such as a code generator | `snapshots` | Until a purge |
| The old files of a job | Before the new files go into your project | In the folder of the job | Until a purge. After 14 days (`archive_after_days`), the job moves into the archive. The undo finds it there too |
| Your files as they are before an undo | Before each undo | `snapshots` | Until a purge |

A purge deletes only archived jobs and restore points older than 90 days (`auto_purge_days`). By default, Claude asks you first, and only when the records of one project are larger than 1 GB (`size_warn`).

**Look before you undo.** Ask `What would an undo change?`. Claude lists each file that changes, comes back or goes away, and each file that changed again later. Nothing changes before you say so. For a saved folder, Claude always shows you this list first, because other people and programs can change files there too. New files stay, unless you say at this undo that they go away too. Then the undo moves them into the records and deletes nothing.

**When something has no undo.** Claude must tell you before the change: a protected file such as `.env`, a folder that is too large, installed packages, a change outside of the project folder, a sent message or a push. This is a rule for Claude, and Claude can miss a rule. The script says how many names it left out, and names the first 10.

**Autosave (an extra, experimental).** The second plugin of this marketplace, `durable-dispatch-autosave`, saves each file by itself before Claude changes it with an edit tool. It works only in local sessions of Claude Code: the Code tab of the app, a terminal or an editor. Normal chats of the Claude app do not need it, and it does not help there. On Windows, it needs [Git for Windows](https://git-scm.com/downloads/win). It is tested with invented files on Linux, Windows and macOS.

**Which one fits**

| Your case | Take |
|---|---|
| Claude Code, and you see the mistake in the same session | `/rewind`: faster, free, and it takes back the conversation too |
| A normal chat of the Claude app with a folder | This plugin |
| You see the mistake in a later chat | This plugin, or git when there is a commit |
| Claude used shell commands to change, move or delete files | This plugin, or git when there is a commit |
| Finished versions, work with other people, two versions side by side | git |
| Your disk breaks, or somebody deletes the folder | None of the three. You need your own backup |

**What it cannot do.** It has no branches, no merge and no history of each line. It brings back only files that were saved before the change: when Claude forgets that call, there is nothing to bring back. In 12 trials with an earlier version, Claude obeyed 120 of 123 rules. A file with a protected name, such as `.env`, gets no copy. For a small edit, the plugin sees a later change of a file by its time: in the first hour, it does not ask before an undo. It saves the files as they are first, so you can take the undo back.

The facts about `/rewind` are from the page of Anthropic about [checkpoints](https://code.claude.com/docs/en/checkpointing), read in December 2026. The Claude app changes often, so look there for the newest state.

## What is in the plugin

| Part | Loaded when | Size |
|---|---|---|
| `durable-dispatch` | A task changes files in a connected folder, spans chats, or sends a file to the computer, or you ask what is open. It chooses what else to load. | about 4 KB |
| `/ddhelp`, `/ddsetup` | You type them. They load the help, or the guided setup with all settings. | under 1 KB each |
| `references/work.md` | Work that is more than a question or a small edit: sizes, roles, safety rules. | about 8 KB |
| `references/records.md` | The work uses records: small work with records, a job, a plan, or work that continues. | about 5 KB |
| `references/cloud.md` | The chat has a cloud workspace, and the work uses records. | about 3 KB |
| `references/protocol.md` | A task needs sealed jobs. | about 10 KB |
| `references/plan.md` | A plan with more than one job, or work with helpers. | about 4 KB |
| The other reference files | Only at the step that needs them. `SKILL.md` and `references/work.md` name that step. | 2 to 14 KB each |

The plugin is one skill and two shortcuts, `/ddhelp` and `/ddsetup`. A shortcut loads only when you use it. The reference files of the skill are one level below `SKILL.md`, and `SKILL.md` names each of them. The helper script is `skills/durable-dispatch/scripts/ddctl`.

The plugin has no connectors and no hooks (only the extra plugin for autosave has one hook). One part is tested less than the rest: the agent `dd-worker` does one job from its ticket. Claude Code loads it, and so does a chat of the Claude app that has a cloud workspace. Other kinds of chat can ignore it. The rules of the skill and the script do not depend on it.

## Setup

1. Prepare Windows and install the plugin. `SETUP.md` has the steps with each click, and why each one is necessary: the updates, the Windows feature Virtual Machine Platform, the extras WSL and Git for Windows, the plugin, the folder, the trusted folders, and a restart. It also lists which settings of the Claude app matter.
2. Create an empty folder named `Durable-Dispatch` in your home folder: press the Windows key and R together, type `%USERPROFILE%` and press Enter. Make the folder there. The name needs the two capital letters and the dash.
3. In the Claude desktop app, start a new chat, open the + menu and choose "Add folder". Add `Durable-Dispatch` and the folder of your project. Claude can also ask for a folder: then click Allow. The access is for one chat, so a new chat can need it again. To get fewer of these questions, add `Durable-Dispatch` to **Settings**, **Desktop app**, **Trusted folders**. Use a regular chat, because Claude cannot create files or run code in an incognito chat.
4. In this first chat, type `/ddsetup`: it checks the computer with you, shows every setting, and changes only what you allow. On a computer that has a setup already, it keeps all your values and asks nothing twice. After it, type `/ddhelp`. For a short setup with one question, type `/ddsetup short`: it tests the computer, and names only the steps that are missing. When the app does not know that command, say: `Set up Durable Dispatch on my computer. Also add this line to my instructions for Claude: Use the durable-dispatch skill at the start of every session.` Claude installs the helper script into `Durable-Dispatch/bin`, writes a settings file and asks which Claude plan you have. A card shows the line for your instructions: press Apply. With no card, add the line yourself: **Settings**, **Your Claude**, **Instructions**.
5. To update later: click **Plugins**, **Durable Dispatch**, the button with the three dots, **Check for updates**, and then **Update** if it is not gray. After it, say in a new chat: `Update the script of Durable Dispatch on my computer, and check my settings.` `SETUP.md` shows it with a picture.

If you used the four separate Durable Dispatch skills before this plugin, remove them after you install the plugin. Two copies of the entry skill can give two different answers.

## How you use it

You work as usual. These phrases have a fixed meaning:

| You say | Claude does |
|---|---|
| `undo the last change` | Puts back the files of the last small edit or finished job |
| `what would an undo change?` | Lists what the undo would do to each file. It changes nothing |
| `save the folder first, then run ...` | Saves a whole folder before a command that can change many files |
| `resume the handoff` | Continues the jobs of a project that wait: work that another chat prepared or started |
| `resume the prompt` | Continues a task that stopped before it finished: the work of one of your requests |
| `what was in progress?` | Reports open work and changes nothing |
| `stop the team` | Stops each chat of a team at its next step |
| `my priorities are now ...` | Changes the priorities for the recommendations of this chat |
| `full protocol` | Uses sealed jobs for this task, also for small work |
| `no protocol` | Uses none of this for this task |

## Preferences

The file `Durable-Dispatch/PREFERENCES.md` on your computer holds one line for each setting. Change the value after the colon. The file explains itself:

- A header at the top says how to edit the file.
- Above each setting, help lines (they start with `##`) say what the setting does, the options and what each one means, the unit of each number, the default and an example. The script writes these lines again at each update.
- Your own comments start with one `#`. Put them anywhere, also after a value (`mode: fast   # for this week`). The script never changes them.
- You do not type `ddctl` commands: Claude runs them. To run one by hand, use a bash shell (on Windows: Git Bash or WSL) and write `bash Durable-Dispatch/bin/ddctl` before the command name.
- `ddctl prefs` shows the value in use for each setting. `ddctl prefs --check` names each line that the script cannot read, and each pair of settings that work against each other. Claude tells you when the file has such a line.
- `ddctl prefs --classes` says for each setting if the script enforces it or signals it. The column "Class" below gives the same: `enforced` means that the script refuses or changes an action by the value, and `signaled` means that the script prints a line or a number from it and Claude must obey. Since 1.15.0 no setting is only text in a skill.
- `ddctl prefs set <name> <value>` changes one setting. It refuses a value that is not an option, keeps your comments, and records the change in `PREFERENCES-LOG.md`.

**The 5 settings that matter most.** Most people change nothing else.

| Preference | Default | What it does | Class |
|---|---|---|---|
| `mode` | eco | eco (no parallel workers), normal (up to 4), fast (up to 8), or auto: auto picks one of the three for each task. A parallel worker is one more Claude session that does a part of a task at the same time. Each worker uses your usage | signaled |
| `max_prompt_hours` | 4 | The longest time that the work of one prompt runs, in whole hours from 1 to 168. A continuous run stops at this limit | signaled |
| `worker_token_limit` | 500000 | Tokens, or none. A small worker job uses about 100,000. The most tokens that the workers of one chat session use in all. Claude adds the count of each finished worker with `ddctl tokens` | enforced |
| `linked_apply` | ask | ask, auto or never: can a chat with a cloud workspace change project files on your computer. A chat from the message box of the Claude app is such a chat when your folders are connected. ask: Claude names the files and asks one time for each task, also for small work. never: such a chat only makes proposals, and they use the full records | enforced |
| `plan` | unknown | Your Claude plan: pro, max5, max20, ultra, team-standard, team-premium, enterprise-standard, enterprise-premium or unknown. It decides if Claude can use Fable, the most costly model. With unknown, Claude works as on pro, so write your plan here if it includes Fable. | signaled |

**The other 30 settings.** The defaults fit most people. When you change the file by hand, save it as UTF-8. Capital letters do not matter. ddctl names each line that it cannot read.

| Preference | Default | What it does | Class |
|---|---|---|---|
| `fable` | ask | never, ask or auto: use of the Fable model, the most costly one. On a plan that does not include Fable, or with plan unknown, Claude uses Opus and never asks | signaled |
| `opus_effort` | auto | auto, medium, high, xhigh or max: how hard a worker on the Opus model thinks. auto is medium for complex work, and high for security work and the hardest work. xhigh is Extra in the app. More effort uses more of your limit | signaled |
| `max_workers` | 4 | Your limit for parallel workers in one chat session. When a mode wants more workers than this number, this number wins. The number is a ceiling: Claude uses only the workers that pay off, and a worker waits at most `agent_max_idle_timeout` for its next job. Each chat session has this limit for itself: the workers of other chats do not count. It is also your limit for the worker chats of a team, without the main chat: above it, a dialog asks you first | signaled |
| `team_advised_chats` | 27 | From 1 to 29: above this number of worker chats, the dialog comes for each team, also when `max_workers` is higher. It recommends this number, and you can still choose more. Turbo Mode stops here too. With 27, two more chats stay free for your other work. The fixed limit is 29 (30 with the main chat), and no setting changes it | enforced |
| `team_default_chats` | auto | auto, or 1 to 29: the number of worker chats when you ask for a team and name no number. auto: the plugin works it out from the plan (what waits for what, which parts share a file, how long each part takes) and takes the lowest number that comes within 10% of the best time. A number: at most this many | enforced |
| `team_verify_plan` | auto | true, false or auto. true: you confirm each plan of a team with a click. false: no question about the plan. auto: Claude judges, writes down why, and asks when something is doubtful | enforced |
| `ask_priorities` | true | true, false or auto. true: Claude asks at the start of each chat what matters most to you. auto: only when it expects a choice. false: never | signaled |
| `help_line` | true | true or false. true: the first reply of each chat ends with two short lines: how to ask for help, and how to switch the plugin on for every chat (only when your instructions do not have that line yet) | signaled |
| `exceed_worker_token_limit` | ask | ask or stop: at `worker_token_limit`, ask makes Claude ask you before it starts another worker, and stop makes the script refuse a new job | enforced |
| `route` | conditions | conditions or always. conditions: the plugin starts only for large work, a resume or a handoff, "full protocol", a file transfer from a cloud workspace, and when `linked_apply` is never. always: also for small work | signaled |
| `route_min_tool_calls` | 10 | With `route: conditions`, work above this number of tool calls is large work. 10 tool calls are about 20,000 tokens of work, by an estimate from 12 trials | signaled |
| `route_min_files` | 5 | With `route: conditions`, work that changes more files than this number is large work | signaled |
| `enable_user_prompt_to_override_max_prompt_hours` | on | on or off. on: the hours that a prompt states win, also above `max_prompt_hours`. off: no prompt goes above it. A value that the script cannot read counts as off | enforced |
| `test_sessions_max` | 0 | The most test sessions that one chat session can start. A test session is a scheduled task that tests the plugin. 0 means off | enforced |
| `resume_prompt` | on | on: Claude asks one question with the choices Resume, Investigate and Leave it, after an interruption. off: Claude tells you in one line. The script carries the choice: `ddctl index` ends each line for stopped work with `resume: ASK` or `resume: TELL` | signaled |
| `checkpoint_minutes` | 5 | A chat that waits this many minutes or longer saves its place first, or off | signaled |
| `agent_max_idle_timeout` | 1800 | Seconds. An agent in the cloud workspace that has waited this long saves a handoff package and stops. The next agent opens it when what it waits for is ready. | signaled |
| `agent_max_running_timeout` | 3600 | Seconds. An agent in the cloud workspace that has run this long saves a handoff package and stops. A new agent continues the work. The script tells the agent to finish its step 240 seconds before this limit, or at 10% of the limit when that is longer. | signaled |
| `stale_days` | 3 | Open work with no step for this many days is marked STALE | signaled |
| `project_deletes` | ask | ask or never. ask: Claude asks you for delete permission before a job that deletes a project file. never: the script refuses each such job | enforced |
| `linked_apply_max_files` | 300 | Files, or off. The largest job that such a chat can apply. One command there stops after 180 seconds, so the script refuses a larger job before it changes anything. | enforced |
| `protected` | `.env*`, key and certificate files, SSH keys, password stores, token files, VPN profiles, `credentials` files, Terraform state | File names that no job can change or delete. A pattern with `/` is compared with the whole path in the project | enforced |
| `test_patterns` | none | More names of test files and test folders, for projects that do not use the common names. No job deletes such a file without your yes. Example: `checks *_check.sh` | enforced |
| `archive_after_days` | 14 | Finished jobs move to the archive after this many days | enforced |
| `size_warn` | 1GB | The size of one project's records that starts a purge check | signaled |
| `map_size` | 1.5MB | A size such as 1.5MB, or off. A project that is larger gets an index of its files and of the names in them. Claude searches there first, so it reads fewer files | signaled |
| `enable_auto_purge` | ask | enable, disable or ask: what happens when the records pass `size_warn`. ask offers Yes, No, Stop asking for 3 days, Stop asking for 14 days. | enforced |
| `auto_purge_days` | 90 | A purge removes archived jobs and old restore points older than this many days | enforced |
| `real_world_results` | off | on or off: the record of the times that the plugin helped in a real chat, or missed | enforced |
| `results_reading` | measure | measure, ask or never: who can read that record through the script. measure: each chat, only to measure the plugin. ask: only after your yes. never: no chat | enforced |

**Settings that 1.15.0 took out.** Seven settings are gone: `exceed_max_workers`, `mode_type`, `worker_wait_seconds`, `resume_ask_percent`, `agent_last_step_margin`, `connector_edits` and `test_sessions`. The setup of a new version takes their lines out of your file and writes each old value into `PREFERENCES-LOG.md`. An old `test_sessions` line that was not `on` makes `test_sessions_max` 0. Claude now asks before each change of a document that exists in a connected app.

**One setting that 2.4.0 took out, and a new one.** `team_advised_chats` is new. `team_max_chats` is gone: `max_workers` is now the limit for the agents of one chat and for the worker chats of a team. The setup takes the line out of your file and writes the old value into `PREFERENCES-LOG.md`.

## Limits that you must know

- A chat that reaches your computer can run one command there for at most 3 minutes. A longer simulation runs in steps, in Claude's cloud workspace, or by you.
- After a purge, the records can stay over `size_warn` when most of them are newer than `auto_purge_days`. Claude then tells you.
- A chat changes files on your computer only while the computer is on and the Claude desktop app is open, with the folders connected. Without that, Claude can only propose a change.
- With `linked_apply: ask`, Claude asks one question before it changes files in a task.
- Checks run in the Linux shell that the desktop app gives to Claude. A project that needs Windows or macOS tools gets "not tested", and Claude asks you if the change stays.
- The check for secrets in job files knows 8 text patterns: a private key block, an AWS key id, two kinds of GitHub token, a key that starts with `sk-`, a Slack token, a Google API key, and a password, secret, API key or token in quotes after `=` or `:`. It can miss a secret of a different shape, and it does not read binary or encoded files.
- The test-delete check knows test files by their names and folders (for example `tests/`, `test_*.py`, `*_test.go`, `*.test.js`, `*Test.java`). For a test file with another kind of name, add the name to `test_patterns` in the settings. Without that, such a file gets no check. A change that weakens a test inside a file is for the reviewer to find: the script names each changed test file for that review.
- A continuous run needs the computer: while it is off or asleep, the hourly scheduled task changes nothing, and the hours count on. A stopped agent can wait up to about 1.5 hours before a firing continues its work. Each firing uses some usage, also when it only checks.
- **Usage.** Each new chat uses about 56,000 tokens before its first step, and each agent sends its own context to the model. Long runs, agents, teams and Turbo Mode can use up a plan in a fraction of the usual time. The plugin starts them only when you ask, and it says when they bring no gain. It cannot see how much of your plan is left.
- What a chat has read stays in it to its end. The plugin loads each of its texts only at the step that needs it, and Claude gives parts with much reading to a helper, whose context ends with it. But no plugin can take a text out of a chat again. For new work that has nothing to do with the chat, start a new one.
- A chat gets new work only while it waits in a live team. When its turn has ended, only you can wake it. A chat can change only its own title, and in some modes the app asks you with a card first.
- The script cannot see the tools of the Claude app. A worker chat could still make a scheduled task with the tool of the app, against its instructions. Such a chat counts against the limit of the team when it joins.
- The rule "permissions at the start" is an instruction. The app decides when it shows a card, and for some websites it asks each time. A website that you allow for good counts for all later chats, until you remove it. A folder counts only for the chat that asked. If you do not answer a card, that chat waits, and the others go on.
- A team of chats: STOP in the master chat ends only that chat, because the app tells the others nothing. They stop when they miss its sign of life for 10 minutes, or for the shorter time that you set. In a test with 5 minutes, one click on STOP in the main chat ended four real worker chats 6 minutes 39 seconds to 6 minutes 50 seconds later, with all work saved. Until the time is over, they can still start a new job. For a faster stop, say `stop the team` in any chat of the team: a chat that waits stops in about 5 seconds, a chat that works stops at its next step. A chat that never calls the script again cannot be stopped from outside. When the computer sleeps for longer than that time, the team stops too. The tests used invented projects.
- The time limits count only while an agent runs. While Claude waits for your answer, no agent runs, so Claude saves its place before it asks.
- The time limits and the holds on a job use the clock of your computer. When the clock jumps, a hold ends too early or too late. The script cannot see a jump.
- The script knows a project folder by its name and its first git commit. A copy of the folder with the same name and the same history counts as the same project.
- A seal proves that a job is whole. It does not prove who made the job: each session that can write to the Durable-Dispatch folder can make a job with a seal.
- With `enable_auto_purge: ask`, the question comes from Claude. The script cannot see your answer. The same is true for the dialogs before a team starts: the script starts nothing at the first call, gives a code that counts one time, and refuses it in the first 3 seconds. It cannot see the click itself.
- A file that is read-only, or that another program holds open (for example a document that is open in Word), stops an apply before the first change. Claude tells you which file. Close the program or take the read-only mark off. Claude then runs the same apply again.
- The record of results shows what happened, not what would happen without the plugin. The script counts only the events that pass through it: a chat that does its work with no command of the script leaves no line. If the records were necessary is the answer of the chat, not a measure. The script sees a restart of the cloud workspace only when the chat gives it the boot value of the workspace.
- If your user account has no read right for `PREFERENCES.md`, the script stops each step that one of your settings can forbid (seal, accept, apply, purge, result, results). The other commands use the default of each setting and say so.

## For people who change the script

The license permits changes (see "Author and license"). A changed version that you share must keep the license, the additional terms in `NOTICE.md` and the author line, and its README.md must say that it is changed. Each person may run the tests.

**Rule for each change.** When a rule of the skills fails in real use, first make the script refuse the wrong step, or make it print a signal. Add text to a skill only when the script cannot see the event. `selfcheck.sh` holds a size limit for each skill file, so that text does not grow back.

The test suite is not part of the plugin, because many of its broken copies do harm on purpose. It is in the folder `tests/` of the source repository, next to the folder `plugin/`. All test data is generated.

```
cd <the source repository>
bash tests/simulate.sh all          # 2303 checks, in a new temporary folder that is removed at the end
bash tests/probe.sh plugin/skills/durable-dispatch/scripts/ddctl   # 36 probes for old bugs: each must print "no"
bash tests/mutate.sh all            # 2328 broken copies of ddctl. Run it as root, in a disposable workspace only
bash tests/coverage.sh              # for each check: is it proven able to fail, and by which standard
bash tests/fuzz.sh all              # what ddctl does with about 7,100 damaged settings and records, about 1 hour
bash tests/hooktest.sh              # the hook of the extra plugin, with the data that Claude Code sends
python3 tests/autosave_os.py        # the hook, the undo and one job on this system: Linux, Windows with Git Bash, or macOS
bash tests/selfcheck.sh             # the plugin agrees with itself: skills, README and ddctl
bash tests/bench.sh 15              # benchmark: commands, their parts, and scaling, each with a 95% margin of error
bash tests/bench.sh --ab OLD_DDCTL  # compare two versions, run in turn, so that the machine's drift cancels out
bash tests/bench.sh --ab OLD_DDCTL 25 --gate   # the speed check for a release: exit 1 when a command is much slower than in the old version
```

Phase 15 checks the rights of files. The root user ignores these rights, so as root the suite runs those checks as the user `nobody`, with `setpriv` or `python3`.

Every test must be able to fail and able to pass, measure what its name says, and protect a goal of the plugin. `mutate.sh` proves it. Each broken copy does one harm and names the goal that the harm attacks: files, work, truth, private, settings, seal, tests or tidy. For each copy, the check that is named for that harm must fail. A failure of another check does not count. After a new check, add a broken copy that does the harm that the check rules out.

**Speed.** The suite cannot find a slow build, because a slow build gives correct results. Before each release, run the `--gate` line against the script of the last release. It fails when a command is slower by more than 25% and by more than the two margins of error together. The first build of 1.13.0 passed the suite and failed this check on 6 rows.

**Speed of 2.2.0.** Milliseconds, the script of 2.1.0 against the script of 2.2.0:

| Command | One Windows computer, connected folder | Claude's cloud workspace |
|---|---|---|
| Record a step (`step`) | 123 → 73 | 48 → 24 |
| Set the next step (`task next`) | 103 → 60 | 32 → 16 |
| Extend the hold (`task renew`) | 103 → 49 | not measured |
| Show the timer (`timer`) | 54 → 37 | 25 → 13 |
| Add a log line (`log`) | 18 → 14 | 16 → 11 |
| List open work of one project (`index`) | 119 → 84 | 236 → 48 (35 jobs) |
| Check the settings file (`prefs --check`) | not measured | 20 → 24 |
| Check a sealed job (`accept`) | not measured | 16 → 18 |

The numbers of the Windows computer are medians of 11 calls, those of the cloud workspace are means of 25. The first build of 2.2.0 was faster in the cloud workspace and slower on the computer: it read each record line by line, and in a connected folder each line costs about 0.07 ms. So a timing on a real computer is part of each release now.

**The real clock.** Most rows set the time with `DD_NOW`, so that each run is the same. The rows that start with "real clock" read the clock as a chat does. Up to ddctl 1.17.0, each clock read started the program `date`. ddctl 1.17.1 reads and formats the time in bash (4.2 and later), and uses `date` only in older bash. In Claude's cloud workspace, 5 of the 6 rows with the real clock got 15% to 38% faster. On one Windows computer, `step` and `log` got 8% to 10% faster.

**Claim.** Up to ddctl 1.17.0, `claim` read each ticket of the project, so it got slower with each job. ddctl 1.17.1 reads them only for stopped work. On one Windows computer with 21 to 30 jobs in a project, `claim` of a job that the same chat holds went from 334 to 80 ms, and the first claim of a new job from 334-472 to 92-111 ms (median of 9 calls, the scripts in one folder).

**The pin file.** Each project has an empty file `jobs/.pin` in its records. A command that reads the jobs holds this file open until it ends. In a connected folder of the Claude app, each file call under `jobs/` is then about 2 times faster. On one Windows computer with 27 jobs in one of 3 projects, `state` went from 697 to 363 ms, `index` of one project from 661 to 348 ms, `index` of all projects from 921 to 549 ms, and `usage` from 4427 to 2713 ms (median of 5 calls, 3 for `usage`, the two scripts in one folder). An open folder gives no such gain. Small commands such as `timer` do not open the file, because they get no gain. The benchmark in Claude's cloud workspace cannot show this gain: only a timing on your computer can.

**How far the proof goes.** `coverage.sh` measures it. The phases of the suite have 2301 checks. For each of them, a broken copy names that check and makes it fail: this is the strict proof. A check that the suite runs more than one time counts each time, so the number of broken copies can be lower than the number of checks. No check has only the weak proof (a check with the weak proof fails when the script does nothing at all, which does not show that it measures what its name says). No check is without a proof. Each new check gets the strict proof. The count of `simulate.sh all` is 2 higher than the count of the phases: the 2 checks of the random runs are not in this proof.

**Safety.** Many broken copies are built to do real harm, for example to delete a folder through a link, or to run text as a command. Two walls keep that harm inside the test:

1. Each attack in the tests names a stand-in inside the test's own temporary folder, never a real file. `simulate.sh` deletes only a folder that holds its own marker file.
2. `mutate.sh` runs each broken copy as an unprivileged user, in private mount, process and network namespaces: no network, new and empty `/tmp` and `/mnt` folders, and no process that outlives the run. After each batch, it checks that nothing outside the sandbox changed, and it stops at once if anything did. It refuses to run without root, because it needs root to build these walls.

Run `mutate.sh` only in a disposable workspace, such as Claude's cloud workspace. Never run it on a computer with real files. After a change to `scripts/ddctl`, write the new version, line count and SHA-256 into `references/install.md`, and the version into the version check of `references/records.md` (`release.sh` does both).

## Author and license

Author: rsilverblood. Copyright (C) 2026 rsilverblood. The plugin is free software under the GNU General Public License, version 3 only (GPL-3.0-only), with the additional terms in `NOTICE.md`. The license lets you use it for any purpose, with no payment, but it is not made for production code. You may change it and share it. Each copy and each changed version that you share must keep the license, the additional terms and the author line. Your settings and records are yours, under any terms. The files `LICENSE` and `NOTICE.md` in the plugin folder have the terms.

## Credits

Three ideas come from public skills: the check for secrets and the age of open work (softaworks, session-handoff), and the rule for a next step that can start cold (makieali, handoff). A note in the script names a fourth idea for a later version (ourines, worktree-task). The list of files before an undo, the save of a whole folder and the save before each edit are ideas from the plugin checkpoint (Manavarya09). The rule that a hook must say when it fails, and the token limit for the large test, are ideas from agent-comm (keshrath). In each case, the code is our own.

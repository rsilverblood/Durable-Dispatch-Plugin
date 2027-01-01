# Changelog

The versions are those of the plugin. The helper script `ddctl` has its own version. It is in brackets where it differs from the version of the plugin. The dates are UTC. Some entries name note files in `dev/`. Those files are not in this repository.

## 2.4.0 (2027-01-02, ddctl 1.27.0): up to 29 worker chats in a team, with three limits

- **A team can have up to 29 worker chats, which is 30 with the main chat.** Before, the fixed limit was 16. The author ran 29 worker chats and the main chat at the same time on one computer. Your account can have a lower limit for chats that run at the same time.
- **Your own limit is `max_workers`** (4 when you change nothing). It counts for the agents of one chat and for the worker chats of a team. When you ask for a larger team, a dialog asks you first.
- **The advised maximum is a setting, too: `team_advised_chats`** (27 when you change nothing), so that two more chats stay free for your other work. Above it, the dialog comes each time, and you decide. Turbo Mode also stops there: only you go higher, when you type the number. The limit of 29 is no setting, because Claude itself limits the chats that run at the same time.
- **Some chats do not start?** This happens when your account is at its limit. After 5 minutes (10 minutes in a team of more than 10), the main chat hears how many chats are there. It tells you, and it shares the work of the missing chats among the others. No job is lost.
- **`team_max_chats` is gone,** because `max_workers` does its work. The update takes the line out of your settings file and writes the old value into `PREFERENCES-LOG.md`. All your other values stay.
- When you name no number, a team starts no chats that save less than 10% of the time. Before, this rule did not count when your own limit was below the best number.

## 2.3.3 (2026-12-28, ddctl 1.26.3): the setup finds a setup that is there already

- **Corrected:** `/ddsetup` on a computer with a finished setup asked for the plan and the state of the computer again, as if nothing was there. Found by a second person in the real Claude app. Now Claude looks at the folder first, says that a setup is there, keeps all values, and asks nothing twice.
- The script reports it too: after an update or a second setup, `ddctl init-root` prints `SETUP_FOUND` with the plan and each value that is not the default. So Claude cannot miss it.
- When your instructions for Claude have the line for the plugin already, the setup says so and shows no card.

## New texts for 2.3.2 (2026-12-28, no new version)

- The README starts with what the plugin does, why you should care, and the main features. The warnings come directly after that, before the installation. Technical details are at the end. The comparison of the undo with `/rewind` and git is now in the user guide.
- **Corrected:** the texts did not say that you need a paid Claude plan (Pro or higher). Claude works with folders on your computer only in the paid plans.
- `SETUP.md` has the full list of problems and what to do.

## 2.3.2 (2026-12-27, ddctl 1.26.2): the undo of a whole folder with Git Bash on Windows, a faster autosave

- **Corrected:** with Git Bash on Windows (local sessions of Claude Code), `ddctl keep --all` saved a folder, but its undo refused with "the saved copy is missing or damaged" and changed nothing. The saved copies were good. The reason: the hash program of Git Bash writes one character differently. The undo works now, also for a folder that version 2.3.0 or 2.3.1 saved. Normal chats of the Claude app do not use Git Bash, so they did not have this fault.
- **Autosave starts far fewer programs for each edit.** On Windows each start is slow. The first edit of a request took 0.63 seconds longer, and now 0.26. Each further edit took 0.57 seconds longer, and now 0.17. These are medians on two test machines of GitHub, and the second machine was a little faster by itself. On Linux, a further edit took 0.04 seconds, and now 0.02.
- **`ddctl undo --list` shows the undos too,** each one with the command that takes it back. Before, only a file in the records had this command.
- **New: a test on real Windows and macOS machines.** It runs on machines of GitHub, only when the owner of this repository starts it (`.github/workflows/autosave-test.yml`, `tests/autosave_os.py`). It tests the hook in the real Claude Code, the undo and one job. It found the fault above, and with this version all its checks pass on both systems.
- The entry for 2.3.1 named three undos in the AI test. Right is: two undos, and the test took both back.
- The guide says that each check of the test suite has a broken copy of its own. One check did not have it since 2.2.2. It has one now.

## 2.3.1 (2026-12-27, ddctl 1.26.1): the short way for a small edit, also with the default settings

- **Corrected:** with the default setting `linked_apply: ask`, a normal chat took the long way for each small edit. It read about 22 KB of texts and made a task in the records, although the README promised one short call. Now Claude asks one question ("Change these files now?"), and takes the short way after your yes: about 5 KB of text, one call, and the same undo.
- The question comes in the same dialog as the priorities, so that you click one time.
- When you want only a proposal, when nobody can answer, or with `linked_apply: never`, the full records stay as they were.
- In the script, only the help text of the setting `route` changed.
- Autosave: its README gives the measured time for an edit, and says what an undo does with your own lines. The hook did not change. Two AI helpers tested it in the real Claude Code on Linux: one normal piece of work with two undos, which it also took back, and 13 special cases. They found no fault.

## 2.3.0 (2026-12-26, ddctl 1.26.0): look before an undo, save a whole folder, autosave as an extra

- **`What would an undo change?`** (`ddctl undo --show`): lists each file that changes, comes back or goes away, with the number of lines, and each file that changed again later. It changes nothing.
- **Save a whole folder** (`ddctl keep --all`): for a command that can change files that Claude cannot name, such as a code generator. At most 300 files and 30 MB. Before an undo of such a save, Claude always shows the list and asks. New files stay, until you say that they go away too.
- **Claude says it when something has no undo**, before the change: a protected file, a folder that is too large, installed packages, a change outside of the project. New file for Claude: `references/undo.md`.
- **Autosave, an extra plugin (experimental):** `durable-dispatch-autosave` has a hook that saves each file by itself before an edit, in local sessions of Claude Code (Code tab, terminal). All edits of one request are one change. The main plugin still has no hook. Tested with Claude Code 2.1.358 on Linux, and not yet on Windows or macOS.
- **An undo passes over a save with no change after it.** Before, such a save used up one undo that did nothing.
- **Corrected:** when two first saves in a new project started at the same moment, one of them could fail or get a second record for the same folder.
- For the tests of the plugin: a token limit for the large test, so that it stops between two runs.
- The ideas for the list before an undo, the saved folder and the hook come from the plugin [checkpoint](https://github.com/Manavarya09/checkpoint), and the ideas for the messages of the hook and the token limit from [agent-comm](https://github.com/keshrath/agent-comm) (both MIT). The code is our own.

## 2.2.7 (2026-12-26, ddctl 1.25.2): undo first, `/rewind` and git compared, a short setup

- **Undo, `/rewind` and git:** the README, the guide and `/ddhelp` compare the three, and say when you do not need this plugin.
- **`/ddsetup short`:** a setup with one question. It tests the computer first, and names only the steps that are missing.
- The README starts with the two main functions, undo and work that continues. The functions for large projects are in a group of their own.
- **New: `SECURITY.md`.** It says what the script can write, delete and refuse, what it cannot stop, and how to report a weakness.
- The description names the undo first.
- Only texts changed. The script is the same as in 2.2.2.

## 2.2.6 (2026-12-26, ddctl 1.25.2): the pictures are drawings

- The nine pictures of the setup are drawings (SVG) now, not screenshots. They stay sharp at each size, a screen reader can read their text, and they hold no part of a real screen.
- All nine need 14 KB together. The screenshots needed 65 KB.
- Each drawing names nine fonts and takes the first one that the computer has.
- Only texts and pictures changed. The script is the same as in 2.2.2.

## 2.2.5 (2026-12-26, ddctl 1.25.2): the trusted folder, with its picture

- `/ddsetup` and `SETUP.md` show two pictures for the trusted folder.
- **Corrected:** the button beside **Trusted folders** is **Manage**. The texts named **Add folder** first, which comes after it.
- For long runs, the texts name the setting **Keep computer awake**.
- The setup says that a trusted folder is not in a new chat by itself.
- Only texts and pictures changed. The script is the same as in 2.2.2.

## 2.2.4 (2026-12-26, ddctl 1.25.2): pictures in the setup

- **`/ddsetup` shows a picture for two settings of the Claude app when they are still open:** "Create and edit files", and the line in your instructions. It shows no picture for a point that is done, and it does not read the pictures itself, so they cost almost no usage. The same pictures are in `SETUP.md`.
- The README of the repository shows the pictures of the installation, and the requirement is Windows 11. Both are online since 2026-12-26.
- The self-check now has 44 checks: each picture that a text names exists, and `SETUP.md` shows each picture.

## 2.2.3 (2026-12-26, ddctl 1.25.2): how to update

- **The update of the plugin, click by click.** `SETUP.md` has a new part with a picture: the page of the plugin, the button with the three dots, **Check for updates**, and **Update**. The README, the guide, the tutorial, the help and the setup text of the skill say the same.
- **The script on the computer has its own step.** After an update of the plugin, the script in the folder `Durable-Dispatch` can still be the old one. One sentence in a new chat updates it.
- **Corrected:** step 4 of `SETUP.md` named **Manage marketplaces** for an update. The author did not see that way on a screen. It is out.
- Only texts and one picture changed. The script is the same as in 2.2.2.

## 2.2.2 (2026-12-26, ddctl 1.25.2): a chat reads only what its kind of work needs, and worker chats ask at their start

- **Worker chats ask for permissions only at their start.** Before its first job, a worker chat reads all open tickets, finds out which websites, sign-ins, folders, connectors and apps it will need, and asks for all of them. The main chat lists them in the plan (`team need "permission for ..."`), and the prompt for a worker chat says it too.
- **A permission that was missed goes to the main chat, not to the user.** The worker chat first looks for a way with no permission, then it asks the main chat and goes on with other work. It shows a card only when no other way is left.
- **The main chat is the only one that speaks with the user.** It collects the questions of the other chats and writes them in one message that does not end its turn. It opens no dialog and no card before the user has answered, because a card with no answer would stop the team.
- **A small first file.** `SKILL.md` has 4 KB (15 KB before). It has the steps of a small edit, five rules that always count, and one table: for each kind of larger work, the files that it needs. The chat reads all files of its row in one message, because each separate read sends the whole chat to the model again. A question or a small edit needs no other file.
- **`references/work.md` (8 KB) is new:** the sizes, the priorities, the roles, the safety rules and the rules for tests, for all work that is larger. `references/records.md` (5 KB) is new: the resume check, small work with records, waits, and the lines of ddctl. `references/plan.md` (4 KB) is new: helpers, their limits, and work with more than one job. `references/protocol.md` goes from 16 to 10 KB.
- **The two texts that almost each chat read are gone from the start.** The help line and the question for the priorities are now in the files above. So `references/help.md` (4 KB) is only for help and previews, and `references/decisions.md` (9 KB) only for a choice in the project.
- The hourly check of a long run reads only `references/long-runs.md`.
- **The installation has all steps for Windows, click by click.** `SETUP.md` is new. It is written for people who are not technicians, and it lists which settings of the Claude app the plugin needs and which not. Updates first, then the Windows feature Virtual Machine Platform with the commands to check it and to turn it on, WSL and Git for Windows as extras, the plugin, the folder and the trusted folders, a restart, and then `/ddsetup` and `/ddhelp`. Each step says why it is there. The README also says that incognito chats cannot use the plugin, and that nobody tested it on macOS, on Linux or on a phone. When the shell on the computer does not start, the setup names the steps that repair it.
- **The plugin says clearly that it is experimental.** It is not meant for production code. It comes as it is, with no warranty, no guarantee of support and no liability of the author, as far as the law allows. Each user needs an own backup. This stands at the top of the README, the guide and the setup page, `/ddsetup` says it first, and `NOTICE.md` has the exact terms (section 7(a) of the license).
- **A guided setup: `/ddsetup`.** Or say `Set up Durable Dispatch and go through every setting with me.` Claude checks the computer with you, step by step, then shows all settings in tables, with their options and defaults, marks those that use more of your plan or protect your files less, suggests values for your plan, and changes only what you allow (`references/all-settings.md`, 4 KB, loaded only then).
- **The full rundown: `/ddhelp`.** Or say `Give me the help, example prompts and the full rundown of what Durable Dispatch can do.` With a question behind it, it answers only that question. Both shortcuts are marked so that Claude Code adds none of their text to a chat before you use them.
- **Chosen by simulation.** `dev/loadsim.py` compares 13 possible changes in 11 kinds of chats with random lengths. Splits that save less than 1% are left out (index lines, results, settings, file transfer). A first file that only chooses (2 KB) lost against one that also has the steps of a small edit, because each small edit needed a second read.
- The self-check now has 43 checks. It looks for the new rule on permissions, for the warning and the terms above, for the names of the settings in the guided setup, for each file name in `SKILL.md`, and it finds a text that points to a part of a reference file that does not exist. The size limits are lower.
- **Hardened: a damaged record gives no right (ddctl 1.25.2).** A new fuzz mode damages the records of a team in 229 ways. In 2.2.1, a worker chat whose own record was damaged or half written could start other chats, because ddctl then took it for a main chat. Now ddctl takes the careful answer and refuses. The same for a damaged TEAM file. A chat that the main chat closed stays closed when the line end of its record is missing, and a damaged record of one chat no longer gives an error when another chat joins.
- **A purge no longer slows down with many saved changes.** For each saved change, `ddctl purge` read the record of the task three times before it looked at the age. With 1,187 saved changes, a purge that finds nothing old took 12.2 seconds, and now 0.14 seconds (on the test machine). `ddctl index` above the size limit gains the same way.
- **The restore point of a yielded task stays.** A purge already kept the restore point of an active, paused or handed-off task. It did not do so for a task that a chat yielded, which is unfinished work too.
- The help text of the setting `route` said that small work gets no restore point. It gets one since 2.0.0. The text is right now.
- Control characters (such as the codes that color a terminal) no longer go into tickets, tasks, logs and messages. The line `NEW_WORK` shortens a long goal at a word, and shows "...".

## 2.2.1 (2026-12-26, ddctl 1.25.1): free chats get new work, and each chat loads less text

- **A free chat gets new work.** In a team, a chat that finished its job waits for the next one in place of a stop. `ddctl team ... wait` puts the jobs near its last files first (`near your last work`). The line `TEAM_SIZE` now tells the main chat to give a free chat other work first, and to close it only when there is none. A wish that the user adds while the team works becomes a ticket, and a free chat takes it.
- **Its title fits the work.** When a chat of a team claims another job, the script prints `NEW_WORK`. The chat then renames itself (`rename_conversation`), when the app has that tool and allows it. If not, it writes one message for the user: what it does now, in which files, and what it did before. A chat can rename only itself.
- **Only a main chat starts other chats.** A worker chat starts none, and a helper starts neither a chat nor a helper. So their number cannot grow by itself. The script refuses `team start`, `turbo on`, `run start` and `test-session` for each chat that came into a team as a worker, and for its helpers: in each project, after it left, and after a stop, until that team has ended. The script cannot see the tools of the Claude app, so for a scheduled task the rule is an instruction.
- **Each chat loads less text.** `references/cloud.md` is now three files (`cloud.md`, `limits.md`, `transfer.md`), and `references/team.md` is two (`team.md` for the main chat, `team-chat.md` for the others). The table of all settings is only in `references/preferences.md`. With the default settings, a small edit with records in a linked chat loads 32 KB (before: 42 KB), one job 54 KB (before: 65 KB), a worker chat of a team 32 KB (before: 49 KB), the main chat of a team 66 KB (before: 73 KB).
- `references/saving.md` says how to keep a text out of a chat: load late, load one time, and give a part with much reading to a helper. A text that a chat has read cannot be unloaded.
- The self-check has lower size limits for the files that most chats load.

## 2.2.0 (2026-12-26, ddctl 1.25.0): several chats with one master, permissions between projects, recommendations that fit you, and less compute

- New command `ddctl team`, only for a team that you ask for: one chat is the master, and other chats do its jobs. They talk through files, one `speak.md` and one `ack.md` for each chat.
- Only the user starts a team. The script wants the words of the user, and writes them into the log. Before the start, Claude records what each part needs and where the answer is (`ddctl team need`), and `ddctl team map` shows which jobs can run at the same time, which must wait, and which name the same file.
- `ddctl team map` works out the best number of chats. It uses the dependencies and the estimate of each job (`ddctl ticket --est MINUTES`), gives the time for one chat and for each number of worker chats, and takes the lowest number that comes within 10% of the best time. When a team is not faster than one chat, it says so before the start.
- New settings `team_max_chats` (4), `team_default_chats` (auto: the calculated number) and `team_verify_plan` (auto). The fixed limit is 16 worker chats. For more chats than your maximum, or for another way than your settings, the script starts nothing before a click in a dialog.
- New setting `ask_priorities` (true): Claude asks at the start of a chat what matters most to you. New commands `ddctl task ... priorities` and `ddctl task ... decision` keep your priorities and your choices on record.
- New form for a choice in a project: title, problem, example, a table of the options with pros and cons, a table of how each option fits your latest priorities, and a recommendation with its reasons.
- New command `ddctl begin`: the start of small work with records is one call. Before, it was four.
- New command `ddctl ran`: a sorted list of test runs and benchmarks for each project. It says `RAN` when neither the test nor the files changed since the last good run, and `DUE` with the reason when a run is needed.
- A warning about usage stands near the top of the README and the guide. The self-check refuses a version without it.
- New command `ddctl turbo` and Turbo Mode: higher limits for one chat and one piece of work (2x, 4x or full), only on the word of the user, only after a click, and only with a gain.
- New command `ddctl pair`: the user can connect two chats. Each one then knows the task of the other one, and both share one board (selective memory).
- New command `ddctl fault`: a deliberate fault goes into a spreadsheet of the chat before it exists, and only into a copy. An open fault stops the end of a task, and a faulty copy gets no seal. `ddctl fault ... merge` puts the spreadsheets of all chats into one.
- `ddctl claim`, `keep` and `begin` stop at `FILE_BUSY` when another chat or agent has the file. `ddctl files` shows who has which files. Two claims for one file at the same moment give one winner.
- In a team, only the main chat reads and writes the project folder. New: `ddctl team ... get` (copies) and `put` (a request to put a file into the project).
- The main chat hears when the team is larger or smaller than the rest of the plan needs (`TEAM_SIZE`), and it can close an idle chat (`ddctl team ... dismiss`).
- New command `ddctl map` and new setting `map_size` (1.5MB): an index of the files and names of a large project.
- New `TUTORIAL.md`: example prompts for each feature, each with a note about its usage.
- Help in the chat, and a preview of a prompt (`references/help.md`). New setting `help_line` (true): the first reply of a chat says how to ask for help.
- The first setup asks one question (your plan) and says what to do next. The messages for a wrong folder name, a Windows path and a folder that is not connected say how to go on.
- A size in the settings can have a point, such as `1.5GB`. Before, `size_warn: 1.5GB` counted as 1 GB.
- A test with about 6,600 damaged settings, settings files and records (negative values, NaN, infinity, letters, commands, half files, random bytes). No value ran as a command, and no file outside the folders changed. Repaired after it:
  - A setting in capital letters now counts. Before, `linked_apply: AUTO` had a warning but still counted, and other settings did not count.
  - An update no longer writes into a settings file that an editor saved as UTF-16. Before, it mixed two kinds of text in the file.
  - When the settings file has no setting that ddctl can read (for example after a power cut), is a folder, or is too large, each command that your limits can forbid stops. Before, the defaults counted with no word.
  - `worker_token_limit` above its largest value no longer counts.
  - A task record with the line ends of Windows still shows its open task. Before, the resume check did not see it.
- New reference file `saving.md`: rules that save tokens and time, from public research and tests by others.
- The most used commands of the script are faster. On one Windows computer, `step` takes 73 ms (before: 123 ms). In the cloud workspace, `index` of a project with 35 jobs takes 48 ms (before: 236 ms). `prefs --check` and `accept` are 2 to 4 ms slower. The table is in the user guide, "Speed of 2.2.0".
- Kill switch: when the master gives no sign of life for 10 minutes (or less, down to 3), at `stop the team`, or when the time of the team is over, each chat of the team saves its work and stops. A stopped team starts no new work, and no chat takes over by itself.
- The master does not end its turn by itself while its team is live.
- While a team is live, only its master issues jobs and changes the project. The script refuses a chat that is not in the team.
- New command `ddctl link`: a project is closed for other projects until the user opens it for a time, with one of three levels (messages, copies of named files, proposed jobs).
- `ddctl step --new-prompt`: a message of the user starts the hours of `max_prompt_hours` again. Before, the time that Claude waited for an answer counted too.
- `ddctl ticket` keeps each `--depends`. Before, all versions kept only the last one and said nothing, so a job could start before the jobs that it needs. An option that is given two times is now refused.
- The end of a long run switches its scheduled task off. Before, Claude was told to delete it, and a delete in the Claude app also removes the chats that the task started. The line `WATCHDOG_DELETE` is now `WATCHDOG_OFF`.
- The table of result events moved from the skill text into `references/results.md`, so each chat reads less.
- Tests with invented projects. Seven small modules: 3 simulated chats took 165 seconds and 295,760 tokens, one chat alone 187 seconds and 110,238 tokens. A website with 11 files: 5 real chats of the Claude app took 4 minutes 56 seconds. A click on STOP in the main chat, with a limit of 5 minutes: the 4 workers ended 6 minutes 39 seconds to 6 minutes 50 seconds later, with all work saved.

## 2.1.0 (2026-12-25, ddctl 1.22.0): undo for each change

- New command `ddctl keep`: it saves the files before a small edit, with one call and no task. Before, small edits had no backup.
- New command `ddctl undo`: it puts back the files of the last small edit or the last finished job, also from a new chat, and one change further back each time. It first saves the files as they are now, so an undo can be taken back. Before, a finished job had a backup, but no command used it.
- `ddctl snapshot` refuses a folder. Before, it took a folder for a missing file, and a later restore moved the whole folder into the records.
- The guide shows the 5 settings that matter most first.

## 2.0.1 (2026-12-25, ddctl 1.21.0): no hook, and a clearer README

Published together with 2.1.0.

- The experimental hook is gone. The skill still says that only the user runs a forced claim, and the script still asks for a reason. Without a hook, the plugin runs no command of its own before a tool call.
- The README says more clearly what the plugin does: work that continues after a stop, long runs, and undo.
- `plugin.json` has an icon and the links to the guide, the support page and the privacy text.
- The script did not change.

## 2.0.0 (2026-12-25, ddctl 1.21.0): the first public release

- The plugin has a short `README.md`. The full user guide is now `GUIDE.md`. New: `PRIVACY.md`, which says what the plugin stores and where.
- The hook that stops a forced claim now looks for a real call of the command. Before, it also stopped text that only named the command, for example a document about the plugin.
- `plugin.json` names the home page and the repository.
- The script did not change since 2.0.0-test.5.

## 2.0.0-test.5 (2026-12-25, ddctl 1.21.0): defaults for the Pro plan. Pre-release, and the first version on GitHub

- New installs start in eco mode (no parallel workers), with a limit of 500,000 worker tokens for one chat, and with the record of real results off. An update keeps the values of your settings file.
- On a plan that does not include Fable, or with no plan set, Claude never asks about Fable. It uses Opus.

## 2.0.0-test.4 (2026-12-22, ddctl 1.20.1): effort

- New setting `opus_effort`: how hard a worker on Opus thinks. Claude now passes the effort to the worker.

## 2.0.0-test.3 (2026-12-14, ddctl 1.20.0): long runs

- `max_prompt_hours` limits the work of one prompt, and `enable_user_prompt_to_override_max_prompt_hours` says if a prompt can go above it.
- Continuous runs: an hourly scheduled task continues the work when its session stopped, and `ddctl monitor` checks the run.
- The script reads its settings file in blocks, which is 60% faster on a Windows computer.

## 2.0.0-test.1 and test.2 (2026-12-14, ddctl 1.19.0): one skill

- The 4 skills are now 1 skill with reference files. The tests are no longer in the plugin.
- A warning about a missed save comes only after a wait that the session declared.
- Experimental: a hook that stops a forced claim, and a worker agent.

## 1.18.0 (2026-11-30): honest counts in the results

- `ddctl results --summary` applies corrections. A `CORRECTION` entry can name the wrong entry with `--corrects "TIME EVENT [N]"`, also in another chat with `--in-chat`, and give the right event (`--event`, or `NONE` for no plugin event) or the right `--needed` answer. The later correction wins. The wrong entry stays as it is. A new `CORRECTED:` line counts the changed entries, and the corrections that are text only. Before, a correction was text only, so a wrong count stayed in the summary.
- Each `CHECKPOINT_MISSED` line of `AUTO.log` says its kind: `wait` (the session declared the wait with `ddctl wait`) or `gap` (no step and no declared wait). Two new lines of the summary split the missed saves: `MISSED_SAVES` (with a restart of the cloud workspace in the same minute, and by kind) and `MISSED_SAVE_MINUTES` (the length of the gaps). Before, the summary gave one count, which mixed real misses with gaps in which nothing was at risk.
- `ddctl results --show` with no chat id also prints the lines of `AUTO.log`. Before, no command showed them.
- The root README still said that the license does not permit a change of the script. That text came from the license before 1.17.3. It now says that GPL-3.0-only permits changes.
- Notes: `dev/1.18.0/NOTES.md`.

## 1.17.3 (2026-11-30): an open-source license

- Prepared for GitHub. This version was not published there.
- The license is now the GNU General Public License, version 3 only (GPL-3.0-only), for each file. `NOTICE.md` holds 3 additional terms under section 7 of that license: the files that the plugin makes for you are yours under any terms, each copy keeps the line "Copyright (C) 2026 rsilverblood", and each changed version says that it is changed. Before, the Durable Dispatch License 1.0 permitted only the install and the use of the plugin as it is.
- ddctl, the skills and the tests did not change (ddctl 1.17.1).

## 1.17.2 (2026-11-30): prepared for publication

- The test suite holds no text that looks like a key. Each stand-in key for the secret scan of ddctl is in two quoted parts, and the test builds the same string when it runs. A push to GitHub can stop at text that looks like a key.
- The tests use a made-up chat id.
- `.gitattributes` keeps LF line endings on each system. The skill checks the SHA-256 of the script, and bash cannot run a script with CRLF line endings.
- This file.
- ddctl did not change (ddctl 1.17.1).

## 1.17.1 (2026-11-30): speed

- ddctl reads and formats the time with the builtin `printf` of bash 4.2 and later. Before, each clock read started the program `date`. Older bash uses `date`, as before.
- `claim` reads the other tickets of a project only for stopped work. Before, it read each ticket for each claim, so it got slower with each job.
- `bench.sh` has A/B rows that read the real clock.
- Report: `dev/bench-report-1.17.1.md`.

## 1.17.0 (2026-11-30): evidence of value

- ddctl writes a line of codes and counts into `real-world-results/AUTO.log` by itself for each event that shows what the plugin did: work that went from one chat to another, work that went on after a stop or a restart, a repaired apply, a restore, a used checkpoint, and each refused step.
- New: the option `--boot` (it shows a restart of a cloud workspace), the command `saved`, `result --needed yes|no|unknown`, the `RESULT_DUE` line, and the `VALUE` and `NEEDED` lines of `results --summary`.
- Notes: `dev/1.17.0/NOTES.md`.

## 1.16.2 (2026-11-29): license (ddctl 1.16.0)

- The Durable Dispatch License 1.0: use as it is, for any purpose, with no payment. No changes and no distribution.

## 1.16.1 (2026-11-29): ready for publication (ddctl 1.16.0)

- Author, icon, the README of the repository, and the marketplace file. macOS is not supported.

## 1.16.0 (2026-11-29): speed in a connected folder

- ddctl holds a small file open in the jobs folder of a project (the pin file) while `state`, `index`, `usage`, `archive`, `purge` and the job commands read that folder. On a Windows computer, `state` and `index` got about 2 times faster.
- ddctl stops when it cannot read its settings file. `apply` checks that it can write each target before it changes a file.

## 1.15.0 (2026-11-28): settings

- 26 settings instead of 33: 13 that ddctl enforces and 13 that it signals.

## 1.14.0 (2026-11-28): checks

- A speed gate for each release: `bench.sh --ab OLD_DDCTL 25 --gate`.
- Phase 14 of the suite: checks for 35 of the 42 harms of an outside list that had no check.

## 1.13.0 (2026-11-28): routing

- Small work runs directly, with no records (the setting `route`). New command `ddctl route`.
- `index` keeps the measured size of the records for 24 hours.

## 1.12.0 (2026-11-28): shorter skills

- Parts of the skills moved into reference files.
- An outside list of 118 harms, with an answer for each.
- 12 trials with new agents that had no memory of the chat that built the plugin.

## Before 1.12.0

Versions 1.1.0 to 1.11.0 were private development versions. The phases of `simulate.sh` name the version that added each part.

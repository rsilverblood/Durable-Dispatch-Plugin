<p align="center"><img src="assets/icon.png" width="128" height="128" alt="Durable Dispatch icon: a job ticket with a seal"></p>

# Durable Dispatch

**Work that continues when a chat stops, also for days, and undo for the changes that Claude makes to your files.**

A larger task with Claude can stop at any time. A usage limit ends, the app closes, the cloud workspace restarts, or you go on in a new chat. Without a record, the next chat starts from zero, or it goes on from half-changed files. Durable Dispatch writes down each step on your computer, so that the next chat knows what is done and what comes next. For long work, an hourly check continues it by itself. And when a change breaks something, you can get the old files back.

Version 2.2.1. The author tested it on one Windows computer, and no other person has used it yet. Read "Limits" before you install it.

> **Before you use it: some features use a lot more of your plan.** Long runs, parallel agents, teams of chats and Turbo Mode can raise your usage dramatically. Use them selectively, for work that needs them. This plugin does not suit every project or every chat: for a quick question or a small one-time change, you may not need it.

## What you get

- **Work that continues.** Each larger task has a written next step, and a list of approaches that failed. A new chat can start from it.
- **Long runs.** You can say "run this for 3 days". An hourly scheduled task finds work that stopped and continues it, until the work is done or the time is over.
- **Several chats, one master (new).** For a large project, one chat can lead a team of other chats. You halt all of them from the main chat: when it stops, the others stop too, mostly in 10 to 13 minutes. Claude maps what waits for what, and opens only as many chats as make the work faster. A chat that is done gets the next work, and gives itself a title that fits. Only the main chat starts other chats, so their number cannot grow by itself. A team uses more tokens than one chat, so it starts only when you ask, and a dialog asks you before it goes above your limits.
- **Recommendations that fit you (new).** Claude asks at the start of a chat what matters most to you. When your project has a fork, you get the problem, an example, the options with pros and cons, how each one fits your priorities, and a recommendation with its reasons.
- **Turbo Mode (new).** Say "Turbo Mode", and Claude shows how far it can go above your limits: 2x, 4x or full. You pick, and it ends with the work. It starts only when more agents make the work faster.
- **Selective memory (new).** You can connect two chats. Then each one knows what the other one does, and both share the facts that you choose. The global memory of Claude can stay off, and nothing is shared without your word.
- **Help in the chat (new).** Ask `What can Durable Dispatch do?` for examples from your own project. Say `Preview this prompt: ...`, and you see a better prompt before anything runs.
- **Closed projects.** A chat of one project gets nothing from another project, unless you allow it for a time: messages, copies of named files, or proposed changes.
- **Changes that you can undo.** Say "Undo the last change", also in a new chat, and say it again to go further back. Small edits get a copy of the files with one short call. For larger changes, the plugin also checks that your files did not change in the meantime, and compares each written file with its fingerprint.
- **Checked file transfers.** A file that Claude sends to your computer is compared with the original, so a damaged copy does not go in.
- **Honest tests.** The plugin refuses a job that deletes a test file without your yes. When Claude breaks something on purpose to check a test, the fault goes into a spreadsheet first, and only into a copy (new).
- **No file with two editors (new).** Two chats or agents never change the same file at the same time. In a team, only the main chat writes into your project.
- **Low cost for small work, and your limits.** Questions run with no records, and a small edit needs only one short call. Claude does not run the same test again when nothing changed (new). You set the hours, the number of parallel workers, their tokens and the models. The defaults fit the $20 Pro plan.

## Requirements

- The Claude desktop app on Windows. macOS is not supported.
- A folder named `Durable-Dispatch` in your home folder, connected to your chats.
- No other software, and no account other than your Claude account.

## Install

1. In the Claude app, open **Plugins**, then **Add**, then **Add marketplace**, and enter `rsilverblood/Durable-Dispatch-Plugin`. Install **Durable Dispatch**.
2. Make the folder for the records: press the Windows key and R together, type `%USERPROFILE%` and press Enter. Make a new folder there with the name `Durable-Dispatch`.
3. In the Claude desktop app, start a new chat. Open the **+** menu, choose **Add folder**, and add `Durable-Dispatch`. Add the folder of your project in the same way.
4. Say: `Set up Durable Dispatch on my computer. Also add this line to my instructions for Claude: Use the durable-dispatch skill at the start of every session.`

Claude installs its script, asks one question (your plan), and shows a card with the line for your instructions: press **Apply**. The setup takes a few minutes. When no card shows, add the line yourself: **Settings**, then **Instructions for Claude**.

In each new chat, Claude needs the two folders again. Add them at the start, or click **Allow** when Claude asks.

In Claude Code (2.1.275 or later), this line does step 1:

```
/plugin install durable-dispatch --marketplace rsilverblood/Durable-Dispatch-Plugin
```

If you change your plan later, say for example `Set my plan to max20`. With no plan set, Claude never uses Fable and never asks about it.

## Try it

The [tutorial](plugin/TUTORIAL.md) has example prompts for each feature. These five show the most:

- `Rename the config module in this project and update every import. Use the full protocol.`
- `What was in progress in my-app?`
- `Resume the handoff.`
- `Work on the failing tests for 3 hours, then stop and tell me what is left.`
- `Undo the last change.`

| You say | Claude does |
|---|---|
| `undo the last change` | Puts back the files of the last small edit or finished job |
| `resume the handoff` | Continues work that another chat prepared |
| `resume the prompt` | Continues a task that stopped before it finished |
| `what was in progress?` | Reports open work and changes nothing |
| `stop the team` | Stops each chat of a team at its next step |
| `what can Durable Dispatch do?` | Explains the features with examples, in the chat |
| `preview this prompt: ...` | Shows a better prompt, and asks before it runs |
| `connect this chat to another chat` | Gives a code for the second chat |
| `full protocol` | Uses sealed jobs, also for small work |
| `no protocol` | Uses none of this for this task |

## Settings

The file `Durable-Dispatch/PREFERENCES.md` holds 35 settings, each with its help text. You can edit it, or ask Claude to change a setting. The ones that matter most:

| Setting | Default | What it does |
|---|---|---|
| `mode` | eco | eco: no parallel workers. normal: up to 4. fast: up to 8. auto: Claude picks |
| `max_prompt_hours` | 4 | The longest time that the work of one prompt runs |
| `worker_token_limit` | 500000 | Claude asks before the workers of one chat use more tokens |
| `linked_apply` | ask | Claude asks before a cloud chat changes your project files |
| `team_max_chats` | 4 | The most worker chats of a team. The fixed limit is 16 |
| `ask_priorities` | true | Claude asks at the start of a chat what matters most to you |
| `real_world_results` | off | Keeps a local record of when the plugin helped or missed |

The full list is in the [user guide](plugin/GUIDE.md).

## What it runs

- **One bash script, `ddctl`.** Claude installs it into `Durable-Dispatch/bin` and calls it to record steps, save backups, and apply or undo a change. It makes no network connection.
- **One worker agent (experimental).** Claude starts it only for a job of a larger plan, inside your limits.
- **Scheduled tasks on your Claude account, only for work that you ask for.** A long run has one that fires each hour, and Claude switches it off when the run ends. A team of chats can start each chat with one that fires a single time.

## Privacy: what it stores, and where

- Everything is in the folder `Durable-Dispatch` on your computer: the text of your tasks in one line each, the next steps, a log, the settings, the restore points and the jobs. Jobs and restore points hold copies of your project files.
- These are work records, so that a stopped task can go on. They are not a profile of you. The plugin does not read your chat history or the memory of Claude.
- The plugin sends nothing to its author or to any other service. Claude reads the records during your chats, as it reads your other files. A chat reads only the records of the project that you work in.
- To remove all of it, uninstall the plugin and delete the folder.

The same text as a policy is in [PRIVACY.md](PRIVACY.md).

## Limits

- **Claude follows the skill most of the time, not each time.** In 12 trials with new sessions (2.0.0-test.1), Claude obeyed 120 of 123 rules. The script enforces the most important rules by itself.
- **What a chat has read stays in it.** The plugin loads each of its texts only when a step needs it. But no plugin can take a text out of a chat again. For new work that has nothing to do with the chat, start a new one.
- **Undo has limits.** It covers changes that Claude made while the plugin was in use. Files with protected names, such as `.env`, get no copy. When a file changed again later, Claude asks you before it puts the old text back.
- **Long runs need your computer to be on.** While it is off or asleep, nothing continues, and the hours count on. The author has used long runs several times.
- **Teams of chats are new.** Three tests with 5 real chats passed, all with invented projects. In one of them, a click on STOP in the main chat ended the 4 workers within 7 minutes. No large real project was tested yet.
- **The check for secrets is simple.** It can miss a key with an unusual shape.
- **The Claude app can change**, and a change can break a part of the plugin.

## If something goes wrong

| Problem | What to do |
|---|---|
| Claude does not use the plugin | Check the line in your instructions (Install, step 4) |
| The plugin shows a plug in place of its icon | Nothing is wrong. The Claude app shows icons only for the plugins of its own directory |
| Claude cannot find the folder | Add `Durable-Dispatch` to the chat, with the computer on. The name needs the two capital letters and the dash |
| Work stopped halfway | Say `what was in progress?`, then `resume the prompt` |
| `RUN_LIMIT` | The work reached its hours. Tell Claude to continue, or raise `max_prompt_hours` |
| A setting has no effect | Say `Check my Durable Dispatch settings` |

## Support

Report a problem in the [Issues](https://github.com/rsilverblood/Durable-Dispatch-Plugin/issues) of the repository. Do not put private files or keys into an issue. The author reads the issues and fixes confirmed problems within a reasonable time.

## How it is built

The plugin is one skill with reference files, and one bash script, `ddctl`, that does the exact file work and refuses unsafe steps. The test suite has 2,074 checks. For 2,072 of them, a script that is broken on purpose proves that the check can fail. The other two are random runs. Another test damages settings and records on purpose (`fuzz.sh`). The tests are in [tests](tests). Run `mutate.sh` only in a Linux workspace that you can throw away: its broken copies of the script can delete files.

## License

Copyright (C) 2026 rsilverblood. Free software under the GNU General Public License, version 3 only (GPL-3.0-only), with the additional terms in [NOTICE.md](NOTICE.md). You may use it for any purpose, also at work. Changed versions keep the same license, name the original author and say what changed. There is no warranty. The full text is in [LICENSE](LICENSE).

Durable Dispatch is an independent project. It is not made or endorsed by Anthropic.

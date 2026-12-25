<p align="center"><img src="assets/icon.png" width="128" height="128" alt="Durable Dispatch icon: a job ticket with a seal"></p>

# Durable Dispatch

**Work that continues when a chat stops, also for days, and undo for the changes that Claude makes to your files.**

A larger task with Claude can stop at any time. A usage limit ends, the app closes, the cloud workspace restarts, or you go on in a new chat. Without a record, the next chat starts from zero, or it goes on from half-changed files. Durable Dispatch writes down each step on your computer, so that the next chat knows what is done and what comes next. For long work, an hourly check continues it by itself. And when a change breaks something, you can get the old files back.

Version 2.1.0. The author tested it on one Windows computer, and no other person has used it yet. Read "Limits" before you install it.

> **Before you use it: some features use a lot more of your plan.** Long runs and parallel agents can raise your usage dramatically. Use them selectively, for work that needs them. This plugin does not suit every project or every chat: for a quick question or a small one-time change, you may not need it.

## What you get

- **Work that continues.** Each larger task has a written next step, and a list of approaches that failed. A new chat can start from it.
- **Long runs.** You can say "run this for 3 days". An hourly scheduled task finds work that stopped and continues it, until the work is done or the time is over.
- **Changes that you can undo.** Say "Undo the last change", also in a new chat, and say it again to go further back. Small edits get a copy of the files with one short call. For larger changes, the plugin also checks that your files did not change in the meantime, and compares each written file with its fingerprint.
- **Checked file transfers.** A file that Claude sends to your computer is compared with the original, so a damaged copy does not go in.
- **Honest tests.** The plugin refuses a job that deletes a test file without your yes.
- **Low cost for small work, and your limits.** Questions run with no records, and a small edit needs only one short call. You set the hours, the number of parallel workers, their tokens and the models. The defaults fit the $20 Pro plan.

## Requirements

- The Claude desktop app on Windows. macOS is not supported.
- A folder named `Durable-Dispatch` in your home folder, connected to your chats.
- No other software, and no account other than your Claude account.

## Install

1. In the Claude app, open **Plugins**, then **Add**, then **Add marketplace**, and enter `rsilverblood/Durable-Dispatch-Plugin`. Install **Durable Dispatch**.
2. In **Settings**, add this line to your instructions for Claude: `Use the durable-dispatch skill at the start of every session.`
3. Create an empty folder named `Durable-Dispatch` in your home folder. In the desktop app, connect it to your chat together with your project folder (the **+** menu, then **Add folder**).
4. Say: `Set up Durable Dispatch on my computer.`

In Claude Code (2.1.275 or later), this line does step 1:

```
/plugin install durable-dispatch --marketplace rsilverblood/Durable-Dispatch-Plugin
```

If your plan includes Fable, also say: `Set my plan to max5` (or max20, ultra, team-premium, enterprise-premium). With no plan set, Claude never uses Fable and never asks about it.

## Try it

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
| `full protocol` | Uses sealed jobs, also for small work |
| `no protocol` | Uses none of this for this task |

## Settings

The file `Durable-Dispatch/PREFERENCES.md` holds 29 settings, each with its help text. You can edit it, or ask Claude to change a setting. The ones that matter most:

| Setting | Default | What it does |
|---|---|---|
| `mode` | eco | eco: no parallel workers. normal: up to 4. fast: up to 8. auto: Claude picks |
| `max_prompt_hours` | 4 | The longest time that the work of one prompt runs |
| `worker_token_limit` | 500000 | Claude asks before the workers of one chat use more tokens |
| `linked_apply` | ask | Claude asks before a cloud chat changes your project files |
| `real_world_results` | off | Keeps a local record of when the plugin helped or missed |

The full list is in the [user guide](plugin/GUIDE.md).

## What it runs

- **One bash script, `ddctl`.** Claude installs it into `Durable-Dispatch/bin` and calls it to record steps, save backups, and apply or undo a change. It makes no network connection.
- **One worker agent (experimental).** Claude starts it only for a job of a larger plan, inside your limits.
- **One scheduled task, only for a long run that you ask for.** It fires each hour on your Claude account. Claude deletes it when the run ends.

## Privacy: what it stores, and where

- Everything is in the folder `Durable-Dispatch` on your computer: the text of your tasks in one line each, the next steps, a log, the settings, the restore points and the jobs. Jobs and restore points hold copies of your project files.
- These are work records, so that a stopped task can go on. They are not a profile of you. The plugin does not read your chat history or the memory of Claude.
- The plugin sends nothing to its author or to any other service. Claude reads the records during your chats, as it reads your other files. A chat reads only the records of the project that you work in.
- To remove all of it, uninstall the plugin and delete the folder.

The same text as a policy is in [PRIVACY.md](PRIVACY.md).

## Limits

- **Claude follows the skill most of the time, not each time.** In 12 trials with new sessions (2.0.0-test.1), Claude obeyed 120 of 123 rules. The script enforces the most important rules by itself.
- **Undo has limits.** It covers changes that Claude made while the plugin was in use. Files with protected names, such as `.env`, get no copy. When a file changed again later, Claude asks you before it puts the old text back.
- **Long runs need your computer to be on.** While it is off or asleep, nothing continues, and the hours count on. The author has used long runs several times.
- **The check for secrets is simple.** It can miss a key with an unusual shape.
- **The Claude app can change**, and a change can break a part of the plugin.

## If something goes wrong

| Problem | What to do |
|---|---|
| Claude does not use the plugin | Check the line in your instructions (Install, step 2) |
| Claude cannot find the folder | Connect `Durable-Dispatch` to the chat, with the computer on |
| Work stopped halfway | Say `what was in progress?`, then `resume the prompt` |
| `RUN_LIMIT` | The work reached its hours. Tell Claude to continue, or raise `max_prompt_hours` |
| A setting has no effect | Say `Check my Durable Dispatch settings` |

## Support

Report a problem in the [Issues](https://github.com/rsilverblood/Durable-Dispatch-Plugin/issues) of the repository. Do not put private files or keys into an issue. The author reads the issues and fixes confirmed problems within a reasonable time.

## How it is built

The plugin is one skill with reference files, and one bash script, `ddctl`, that does the exact file work and refuses unsafe steps. The test suite has 1,424 checks. For 1,422 of them, a script that is broken on purpose proves that the check can fail. The other two are random runs. The tests are in [tests](tests). Run `mutate.sh` only in a Linux workspace that you can throw away: its broken copies of the script can delete files.

## License

Copyright (C) 2026 rsilverblood. Free software under the GNU General Public License, version 3 only (GPL-3.0-only), with the additional terms in [NOTICE.md](NOTICE.md). You may use it for any purpose, also at work. Changed versions keep the same license, name the original author and say what changed. There is no warranty. The full text is in [LICENSE](LICENSE).

Durable Dispatch is an independent project. It is not made or endorsed by Anthropic.

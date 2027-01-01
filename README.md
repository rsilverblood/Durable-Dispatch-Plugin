<p align="center"><img src="assets/icon.png" width="128" height="128" alt="Durable Dispatch icon: a job ticket with a seal"></p>

# Durable Dispatch

**Undo what Claude did to your files. Continue where the last chat stopped. Let long projects run without you. No git needed.**

## What does it do?

Durable Dispatch is a free plugin for the Claude desktop app on Windows. It saves your files before Claude changes them, it writes down where your work stands, and it lets you decide how Claude works. You use it with normal sentences in your chats.

> **You,** in a new chat, two days later: *Undo the last change.*
>
> **Claude:** *Done. The 9 files are as they were before.*

## Why should you care?

Claude can change many files in one minute. That is good, until a change was wrong or the work stops in the middle.

| What can happen | Without the plugin | With the plugin |
|---|---|---|
| A day later, you see that a change was wrong | The old files are gone, unless you have a copy | You say `Undo the last change`, and the old files come back |
| You reach your usage limit, the app closes, or the cloud workspace of Claude restarts | You start again and explain the work again | The next chat reads what is done, what failed and what comes next, and goes on from the last save |
| Two chats change the same file | One writes over the work of the other | The second chat gets a stop, and it waits or takes other work |
| You want to leave a long project alone | It stands still until you come back | An hourly check continues it, until it is done or your time is over |
| A file gets damaged on its way to your computer | You find out when you open it | The plugin finds it at once, and Claude sends the file again |

**Tested with invented files:** Claude changed 9 files, and a new chat had to bring the old ones back. With the plugin, all 9 were exact. Without it, 1 of 9 was. (One run each.)

## Main features

### Stop losing work

- **Undo, without git.** It works days later, in a new chat, and for several changes in a row. Changed, deleted and renamed files come back. You can ask first what an undo would do, and you can take the undo back too.
- **An archive of your old files.** Each version that the plugin saved stays on your computer, so you can go back change by change. By default, Claude asks you before it deletes old ones.
- **Work that survives a stop.** Claude writes each next step, and what already failed, to your computer. It also saves its files there, because its cloud workspace can restart at any time and lose what is only there. So a new chat goes on from the last save.
- **No two chats in one file.** While one chat works on a file, the plugin refuses that file to each other chat.
- **Files that arrive whole.** The plugin compares each file that Claude sends to your computer with the original. While the author built this plugin, that check found 4 damaged or old copies.

### Do larger projects

- **Long projects that run without you.** Say `Run this for 3 days`, and leave. You set the longest time. Your computer must stay on.
- **Teams of chats.** One chat leads, and the others work on their parts at the same time. You speak only with the main chat, and when it stops, all stop.
- **Selective memory.** Connect two chats, and each one knows what the other one does. You choose what they share, and the global memory of Claude can stay off.

### Decide how Claude works

- **Settings that belong to you.** There are 35 of them in one text file on your computer: how long Claude can work, how many helpers it can use, if it asks before it changes your files, and more. Change them yourself, or tell Claude: `Set my longest work time to 12 hours.` An update keeps your values.
- **Your priorities.** Claude asks what matters most to you. At a larger choice, you see the options with pros and cons, and how each one fits.
- **Your records.** They stay in one folder on your computer, and you can open or delete it. The plugin sends nothing to its author. A chat of one project does not get the records of another project, unless you allow it.

### Get help in the chat

- **Setup together with Claude.** Type `/ddsetup`. Claude checks your computer, explains each setting, and changes only what you allow. Type it again later, and Claude finds your setup and keeps your values.
- **Explanations with examples.** Type `/ddhelp`, and Claude shows what the plugin can do, with examples from your own project. Ask about one feature, and Claude explains what it does and how it works: `/ddhelp How do teams of chats work?`

## Read this before you use it

> **EXPERIMENTAL. Use it at your own risk.** Durable Dispatch is an experiment, and it is not meant for production code. You get it as it is: with no warranty, and with no guarantee of support. Make your own backup of all data that you cannot afford to lose, because the undo of this plugin does not replace a backup. The author is not liable for any loss or damage, as far as the law allows. The exact terms are in [NOTICE.md](NOTICE.md) and [LICENSE](LICENSE).

> **Before you use it: some features use a lot more of your plan.** Long runs, parallel agents, teams of chats and Turbo Mode can raise your usage dramatically. Use them selectively, for work that needs them. This plugin does not suit every project or every chat: for a quick question or a small one-time change, you may not need it.

## Is it for you?

**Yes,** when Claude works with files on your computer: a website, documents, tables, code. It helps most when a task takes more than one chat, and when you do not use git (a tool with which programmers keep versions of their files).

**You do not need it** when you mostly ask questions. You also do not need it when your project is in git, you commit often, and your tasks fit into one chat. In Claude Code, `/rewind` is faster for a mistake that you see in the same session. The [user guide](plugin/GUIDE.md#undo-rewind-and-git) compares the three.

**You need** Windows 11, the Claude desktop app, and a paid Claude plan (Pro or higher), because Claude [works with folders on your computer](https://support.claude.com/en/articles/15520349-use-claude-cowork-on-web-desktop-and-mobile) only in the paid plans. The plugin costs nothing and needs no new account. For now, do not expect it to work on a Mac, on Linux or on a phone.

**What it uses of your plan:** little for small work. A question needs no records, and a small edit needs only one short call. The defaults fit the $20 Pro plan.

Version 2.4.0. The author tested it on one Windows computer, and one other person has used it so far.

## Install

It takes about 5 minutes when your computer is ready.

1. In the Claude desktop app, click **Plugins**, **Add**, **Add marketplace**, **Add from a repository**, and enter `https://github.com/rsilverblood/Durable-Dispatch-Plugin`. Turn on **Sync automatically**, and click **Sync**. Then add **Durable Dispatch** on the Plugins page ([with pictures](plugin/SETUP.md#step-4-install-the-plugin)).
2. Press the Windows key and R, type `%USERPROFILE%` and press Enter. In the window that opens, press Ctrl, Shift and N together, type `Durable-Dispatch` and press Enter.
3. Start a new regular chat (not an incognito chat). With **+** and **Add folder**, add this folder and the folder of your project. Then type `/ddsetup short`.

**Step 1 in pictures:**

| 1. Click **Plugins**, **Add**, **Add marketplace** | 2. Click **Add from a repository** |
|---|---|
| ![The menu of the button Add, with the entry Add marketplace](plugin/assets/setup/1-add-marketplace.svg) | ![The window Add marketplace, with the entry Add from a repository](plugin/assets/setup/2-add-from-a-repository.svg) |
| **3. Put the address in, and click the line that shows it** | **4. Turn on Sync automatically, and click Sync** |
| ![The list below the field, with the address of the repository](plugin/assets/setup/3-choose-the-repository.svg) | ![The address, the blue switch Sync automatically, and the button Sync](plugin/assets/setup/4-sync.svg) |

Claude now tests your computer and asks you one question. Then a card shows: press **Apply**, so that each new chat uses the plugin. When something is missing on your computer, Claude names the steps that you need.

**Do you want to see each click, or does something not work?** Take [plugin/SETUP.md](plugin/SETUP.md). It has pictures, reasons and help for problems. It also shows [how to update the plugin later](plugin/SETUP.md#how-to-update-the-plugin-later).

## Try it

| You say | Claude does |
|---|---|
| `Undo the last change` | Puts back the files of the last change |
| `What would an undo change?` | Lists each file that an undo would change. It changes nothing |
| `What was in progress?` | Shows open work. It changes nothing |
| `Resume the prompt` | Continues a task that stopped before it finished |
| `Save the folder first, then run ...` | Saves a whole folder (300 files and 30 MB at most) before a command that can change many files |
| `Preview this prompt: ...` | Shows a better prompt, and asks before it runs |
| `/ddhelp` | Explains everything in the chat, with examples from your own project |

The [tutorial](plugin/TUTORIAL.md) has more examples, from easy to advanced.

## What it cannot do

- **It is no backup.** Its copies are on the same disk as your files.
- **It brings back only what it saved.** That is each file that Claude saved before a change. Your own edits, and changes from before the installation, have no undo. Files with protected names, such as `.env`, get no copy.
- **Claude follows the rules of the plugin most of the time, not each time.** In 12 trials with an early version, it obeyed 120 of 123 rules. The script of the plugin enforces the most important ones by itself.
- **It cannot save what was not written down yet.** After a restart, the work since the last save can be lost.
- **It cannot stop other programs.** The rule "no two chats in one file" counts for chats that use the plugin, and not for your own editor.
- **Long work needs your computer to be on.** While it is off or asleep, nothing continues.
- **The Claude app can change,** and a change can break a part of the plugin.

The [user guide](plugin/GUIDE.md#limits-that-you-must-know) has the full list.

## More details

<details>
<summary><b>Large projects and code: long runs, teams of chats, Turbo Mode, honest tests</b></summary>

- **Long runs.** You can say "run this for 3 days". An hourly scheduled task finds work that stopped and continues it, until the work is done or the time is over.
- **Several chats, one master.** One chat leads a team of other chats. Claude maps what waits for what, and opens only as many chats as make the work faster. Your account can have a limit for chats that run at the same time. When some chats do not start because of it, the main chat tells you, and the others do their work. When the main chat stops, the others stop too, mostly in 10 to 13 minutes. Only the main chat starts other chats, so their number cannot grow by itself. A team uses more tokens than one chat, so a dialog asks you before it goes above your limits. Teams are new, and all tests used invented projects.
- **Turbo Mode.** Claude shows how far it can go above your limits: 2x, 4x or full. You pick, and it ends with the work. It starts only when more agents make the work faster.
- **Selective memory.** You can connect two chats. Then each one knows what the other one does, and both share the facts that you choose. The global memory of Claude can stay off.
- **Honest tests.** The plugin refuses a job that deletes a test file without your yes. When Claude breaks something on purpose to check a test, the fault goes into a spreadsheet first, and only into a copy.
- **No file with two editors.** Two chats or agents never change the same file at the same time.

</details>

<details>
<summary><b>Settings</b></summary>

The file `Durable-Dispatch/PREFERENCES.md` holds 35 settings, each with its help text. You can edit it, ask Claude to change a setting, or type `/ddsetup` to see all of them. These matter most:

| Setting | Default | What it does |
|---|---|---|
| `mode` | eco | eco: no parallel workers. normal: up to 4. fast: up to 8. auto: Claude picks |
| `max_workers` | 4 | The most agents of one chat, and the most worker chats of a team. Above it, a dialog asks you first |
| `team_advised_chats` | 27 | The advised maximum for the worker chats of a team, so that two more chats stay free. Above it, the dialog comes each time. The fixed limit is 29 |
| `max_prompt_hours` | 4 | The longest time that the work of one prompt runs |
| `worker_token_limit` | 500000 | Claude asks before the workers of one chat use more tokens |
| `linked_apply` | ask | Claude asks before a cloud chat changes your project files |
| `ask_priorities` | true | Claude asks at the start of a chat what matters most to you |
| `real_world_results` | off | Keeps a local record of when the plugin helped or missed |

The full list is in the [user guide](plugin/GUIDE.md).

</details>

<details>
<summary><b>Privacy: what it stores, and where</b></summary>

- Everything is in the folder `Durable-Dispatch` on your computer: the text of your tasks in one line each, the next steps, a log, the settings, the restore points and the jobs. Jobs and restore points hold copies of your project files.
- These are work records, so that a stopped task can go on. They are not a profile of you. The plugin does not read your chat history or the memory of Claude.
- The plugin sends nothing to its author or to any other service. Claude reads the records during your chats, as it reads your other files. A chat reads only the records of the project that you work in.
- To remove all of it, uninstall the plugin and delete the folder.

The same text as a policy is in [PRIVACY.md](PRIVACY.md).

</details>

<details>
<summary><b>What runs on your computer</b></summary>

- **One bash script, `ddctl`.** Claude installs it into `Durable-Dispatch/bin` and calls it to record steps, save backups, and apply or undo a change. It makes no network connection.
- **One worker agent (tested less than the rest).** Claude starts it only for a job of a larger plan, inside your limits.
- **Scheduled tasks on your Claude account, only for work that you ask for.** A long run has one that fires each hour, and Claude switches it off when the run ends. A team of chats can start each chat with one that fires a single time.

What the script can write, delete and refuse, what it cannot stop, and how to report a weakness: [SECURITY.md](https://github.com/rsilverblood/Durable-Dispatch-Plugin/blob/main/SECURITY.md).

</details>

<details>
<summary><b>Claude Code, and the extra plugin Autosave</b></summary>

In Claude Code (2.1.275 or later), this line installs the plugin:

```
/plugin install durable-dispatch --marketplace rsilverblood/Durable-Dispatch-Plugin
```

**Extra for Claude Code: autosave (experimental).** The marketplace has a second plugin, **Durable Dispatch Autosave**. It saves each file by itself before Claude changes it with an edit tool, so the undo also works when Claude forgets to save. It works only in local sessions of Claude Code (the Code tab, a terminal, an editor). Normal chats of the Claude app do not need it, and it does not help there. On Windows it needs [Git for Windows](https://git-scm.com/downloads/win). It is tested with invented files on Linux, Windows and macOS. Set up Durable Dispatch first, then read its [README](https://github.com/rsilverblood/Durable-Dispatch-Plugin/blob/main/autosave/README.md).

```
/plugin install durable-dispatch-autosave --marketplace rsilverblood/Durable-Dispatch-Plugin
```

</details>

<details>
<summary><b>How it is built and tested</b></summary>

The plugin is one skill with reference files, two short commands (`/ddhelp` and `/ddsetup`), and one bash script, `ddctl`, that does the exact file work and refuses unsafe steps. The test suite has 2,303 checks. For 2,301 of them, a script that is broken on purpose proves that the check can fail. The other two are random runs. Another test damages settings and records on purpose (`fuzz.sh`). The tests are in [tests](tests). Run `mutate.sh` only in a Linux workspace that you can throw away: its broken copies of the script can delete files.

</details>

## Support

There is no guarantee of support. You can report a problem in the [Issues](https://github.com/rsilverblood/Durable-Dispatch-Plugin/issues) of the repository, and the author looks at the issues when there is time. Nobody promises an answer or a repair. Do not put private files or keys into an issue.

## License

Copyright (C) 2026 rsilverblood. Free software under the GNU General Public License, version 3 only (GPL-3.0-only), with the additional terms in [NOTICE.md](NOTICE.md). The license lets you use it for any purpose, but it is not made for production code. Changed versions keep the same license, name the original author and say what changed. There is no warranty and no liability of the author, as far as the law allows ([NOTICE.md](NOTICE.md), terms 4 to 8). The full text is in [LICENSE](LICENSE).

Durable Dispatch is an independent project. It is not made or endorsed by Anthropic.

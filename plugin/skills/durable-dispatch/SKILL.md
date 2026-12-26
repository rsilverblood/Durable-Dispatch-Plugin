---
name: durable-dispatch
description: Makes file changes on the user's computer undoable, and multi-step work resumable. Saves files before each edit, backs up larger changes, records the next step, and checks file transfers by hash. Use when a task changes files in a connected folder, spans more than one chat, sends a file from the cloud workspace to the computer, or when the user asks to undo a change, to resume, what work is open, to set up Durable Dispatch, or for chats that work together.
---

# Durable dispatch

Take the first row that fits, and read all its files (in `references/`) in one message: each separate read costs the whole chat again. When the work grows, read what the new row adds. When unsure, take the lower row.

| The request | Read |
|---|---|
| A prompt says that this chat joins a team | `team-chat.md`, `cloud.md`, `worker.md` |
| A scheduled firing | `long-runs.md` |
| You are a worker with a ticket | `worker.md` |
| Help, or a preview of a prompt | `help.md` |
| Setup, or an update of ddctl | `install.md` |
| All settings, one by one | `all-settings.md`, and for a setup `install.md` |
| A setting | `preferences.md` |
| "Undo", a question about an undo, or a small edit: at most 5 files and 10 tool calls, one sitting, no helper | nothing. See "A small edit" |
| Nothing changes: a question, a talk, research | nothing. Answer |
| "Resume", what is open, "full protocol", a file from the cloud workspace to the computer, or a small edit that needs records | `work.md`, `records.md`, and with a cloud workspace `cloud.md` |
| One purpose above those limits, a proposal, or a file change with no way to the computer | all of the row above, `protocol.md`, `worker.md` |
| Several purposes, more than one sitting, or helpers | all of the row above, `plan.md`, and with a cloud workspace `limits.md` |
| The user asks for chats that work together, or for Turbo Mode (do not offer them) | all of the row above, and `team.md` or `turbo.md` |
| Work that runs on by itself | the row of its size, and `long-runs.md` |

`work.md` names the step for each other file: `saving.md`, `tests.md`, `decisions.md`, `transfer.md`, `index-lines.md`, `recover.md`, `results.md`, `archive.md`, `undo.md`, `layout.md`, `links.md`, `app-facts.md`.

**ddctl** is a script in the connected folder `Durable-Dispatch`, or in a folder of that name inside a connected one. Run `bash "<Durable-Dispatch>/bin/ddctl" <command>`, from a cloud workspace through `device_bash` (`$HOME/mnt/Durable-Dispatch`). Folder or command missing: `install.md`.

## A small edit

1. For each request, before its first change: `ddctl keep "<project folder>" <each file you will change, create or delete> --note "<the change>"`. It saves the files and prints the settings. Before a shell command that can change files that you cannot name, read `undo.md`. At `NOT_KEPT`, say before the change what has no undo. With `route=always`, the edit needs records: take that row. With `linked_apply=never` through `device_bash`, make only a proposal.
2. One dialog with what applies. `ask_priorities=true`, once in a chat: "What matters most in this chat?" and "What comes second?", with answers that fit, not when the user named them. `linked_apply=ask` through `device_bash`, once for each request: "Change <files> now?" (now, show me first, only a proposal). With nobody there to answer, make only a proposal.
3. Change and test. Fix the code, not the test. Say "not run" for a test that did not run. Before you change a test: `tests.md`.
4. Tell the user what changed, and that "Undo the last change" takes it back: `ddctl undo "<project folder>"`, also in a new chat. `--list` shows the changes, `--show` what the undo would do. At exit 5, read `undo.md` before `--force`: the user decides. An undo can be taken back too: say so.

## Always

- Ask before you install, delete, push, send, or do anything that you cannot undo. Do not decide a fork in the project for the user.
- Two chats or agents never change the same file. Only a main chat starts other chats. A helper starts no chat and no helper.
- The user's word in this chat wins over this skill.
- **First reply.** Unless ddctl printed `help_line=false`, end your first reply of the chat with this line, in the language of the user: `Durable Dispatch is on. Ask "What can Durable Dispatch do?" for examples, or say "Preview this prompt: ..." before a large request.` Not in a scheduled run, as a worker, in a chat of a team, with a dialog, or when the user set a length or a form for the reply.
- Make your task list true before you end a reply.

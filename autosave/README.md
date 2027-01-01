# Durable Dispatch Autosave

Version 2.4.0. An extra for the plugin [Durable Dispatch](https://github.com/rsilverblood/Durable-Dispatch-Plugin). It is a hook: a small script that Claude Code runs before each edit. It saves the file first, so that "Undo the last change" can bring it back, also when Claude forgot to save it.

> **Experimental.** The tests use invented files on Linux, Windows and macOS (test machines of GitHub, with the real Claude Code). No person uses it for daily work yet, as far as the author knows. No warranty: see `NOTICE.md`.

## Do you need it?

| Where you work with Claude | Does this extra help? |
|---|---|
| **Code** tab of the Claude app, session on your computer | Yes |
| Claude Code in a terminal or an editor, on your computer | Yes |
| Normal chats of the Claude app | No. There, the plugin Durable Dispatch saves the files itself |
| Sessions in the cloud | No |

## Before you install it

1. Install **Durable Dispatch** and do its setup (`/ddsetup`). The folder `Durable-Dispatch` must be in your user folder.
2. On Windows, install [Git for Windows](https://git-scm.com/downloads/win), because the hook needs its Bash.
3. Install **durable-dispatch-autosave** from the same marketplace.

In Claude Code: `/plugin install durable-dispatch-autosave --marketplace rsilverblood/Durable-Dispatch-Plugin`. To switch it off, switch off this plugin. The saved copies stay.

## What it does

- It runs before the tools Write, Edit and NotebookEdit. It copies the file into the folder `Durable-Dispatch` on your computer. It sends nothing over the network.
- All edits of one request are one change. So one undo takes back all of them.
- It never stops an edit. When it cannot save a file, it tells you and Claude, and it gives the reason. Three of these messages come only one time in a session: there is no setup, the session runs in your user folder, or a file is outside of the project.
- It leaves out the records in your folder `Durable-Dispatch` and the files of Claude Code itself (the folder `.claude` in your user folder), without a message.
- It uses no tokens, apart from these messages.

## What it does not do

- It does not see files that a shell command changes or deletes, for example `rm`, `git checkout` or a code generator. For these, ask Claude to save the folder first.
- It makes no copy of protected files such as `.env` (a setting of Durable Dispatch). It says so each time.
- It does not look if another chat works on the same file. Only Durable Dispatch itself does that.
- It saves nothing outside of the project folder of the session, and nothing when the session runs in your user folder itself.
- Each edit takes longer. On Windows, it is about 0.3 seconds for the first edit of a request and 0.2 for each further one. On macOS, it is 0.1 and 0.05, and on Linux 0.05 and 0.03 (medians on test machines). Your computer can be slower.
- It cannot see who wrote a line. When you change a file by hand in the first hour after an edit of Claude, an undo takes back your lines too, without a question. The undo saves the file as it is first, so you can take the undo back.

The idea to save a file before each edit comes from the plugin [checkpoint](https://github.com/Manavarya09/checkpoint) (MIT). The code is our own.

Copyright (C) 2026 rsilverblood. License: GPL-3.0-only, with the additional terms in `NOTICE.md`.

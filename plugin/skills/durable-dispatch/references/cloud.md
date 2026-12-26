Read this file one time when your session has a cloud workspace and it works with records (small work with records, a job or a plan). The other parts have files of their own, so read them only at their step:
- `references/limits.md`: before a wait or a helper, at `LAST_STEP` or `WRAP_UP`, and before a command that can take more than about 1 minute in `device_bash`.
- `references/transfer.md`: before you send a file to the computer, when the computer does not answer, and for work that has no project folder.

# Work in a cloud workspace

A cloud workspace can restart at any time, and a restart loses all work that is only there. So anything worth keeping goes to the computer in the same step that made it.

## Find the folder

In the resume check (`references/records.md`, "Resume check", step 1), when no connected folder is or holds `Durable-Dispatch`, look for `Durable-Dispatch` in the `homeDirectories` list of `get_device_info`. If it is there, it exists but is not connected. (Another spelling: `references/install.md`, step 1.) Request the folder once with `device_request_folder_access` for `~/Durable-Dispatch`, with the reason "durable-dispatch keeps its handoff files here".

## Linked sessions

After the resume check (`references/records.md`, "Resume check"), read `linked_apply` with `ddctl prefs`:
- `ask`: before the first change to a user file in a task, list the files that will change, and ask one question with AskUserQuestion: "Change these files in <project> now?" The options are "Change them now", "Show me the changes first" and "Only a proposal". For the second answer, show the lines that would change, and ask again with the other two answers. A proposal is one job with a seal (`references/protocol.md`). A resume phrase or a direct request does not replace this question. One question covers all jobs of the task. For a small edit, it is a part of the dialog in step 2 of `SKILL.md`. In an unattended run, do not ask: only propose.
- `auto`: the user's request or resume phrase is the yes.
- `never`: only propose. ddctl refuses the apply.

A `device_bash` call stops after 120 seconds (180 with `timeout_ms`), and each process that it started stops with it.

For small work, after `ddctl keep` or `ddctl snapshot`, a linked session edits the file in the shell on the computer. It does not retype a file from tool output, which can be cut short.

**git in a linked session.** git deletes its own lock files. Before the first git command that changes the repository, request delete permission once for the project folder ("git removes its own lock files"). Remove an old lock file only after the user's yes.

## How to see a restart

A restart keeps no sign in the workspace that you can trust: some files stay, and all programs that ran are gone. The boot value of the workspace changes at each restart. Read it in the shell of your cloud workspace, not in `device_bash`: `cut -c1-8 /proc/sys/kernel/random/boot_id`.

Read it before each `ddctl task <id> start`, `ddctl task <id> take`, `ddctl claim`, `ddctl begin` and `ddctl step`, and add it to that command: `--boot <value>`. ddctl keeps the value of each holder in the project file `BOOT`. When your value is new, ddctl prints `RESTART_SEEN:` and records the restart by itself. Then:
1. Check what stopped: each program that ran in the cloud workspace, and each file that is not there now.
2. Continue from the records, not from memory.
3. Add the entry that the `RESULT_DUE:` line asks for (`references/results.md`). Use `RESTART_RECOVERED`, or `MISS` when work was lost.

If the file `boot_id` does not exist, leave `--boot` out.

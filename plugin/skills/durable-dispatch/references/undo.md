Read this file before a shell command that can change files that you cannot name, and at exit 5 of `ddctl undo`.

# Undo: more than a small edit

An undo brings back only what was saved before the change. So the save comes first, and when no save is possible, the user hears it before the change and not after it.

## A command that changes files that you cannot name

Such a command counts as a small edit, also when it changes more than 5 files. Examples: a code generator, a formatter for the whole project, `npm install`, a script of the user, `sed -i` on many files, `git checkout`, `rm -r`.

1. When you can name the files, name them: `ddctl keep "<project folder>" <file>...`. It is the smallest and the fastest save.
2. Otherwise save the folder that the command changes: `ddctl keep "<project folder>" --all <folder>... --note "<the command>"`. With no folder name, it saves the whole project folder. It takes at most 300 files and 30 MB. On one Windows computer, 100 files took about 3 seconds, and 300 files about 8.
3. `TOO_LARGE` (exit 2): nothing was saved. Name a smaller folder. When that does not fit either, tell the user before the command: this step has no undo. When the project uses git and all is in a commit, say that git can bring it back.
4. `NOT_KEPT` names what the save left out: protected names such as `.env`, links, `.git`, and folders of installed packages (`node_modules`, `.venv`, `venv`, `__pycache__`, `.next`). When the command can change one of them, tell the user before it runs.
5. In the cases 3 and 4, go on when the user asked for this command. When it was your own idea, ask first.
6. Run the command. Then say what changed, and that "Undo the last change" takes it back.

`FILE_BUSY` (exit 4): another chat has one of these files. Do not run the command. Wait, or save and change a folder without that file.

## What an undo would do

`ddctl undo "<project folder>" --show` changes nothing. It reads the last change, or a named one (`--list` gives the names. Its lines `UNDONE_POINT` are the undos that count now, each with the command that takes it back). Give the user its result as a short table. The lines:

| Line | What the undo does |
|---|---|
| `CHANGES` | It puts the old text back. "Lines go" and "lines come back" count the difference. A file that is no text has its two sizes |
| `COMES_BACK` | A file that is not there now returns |
| `GOES_AWAY` | A file that the change made leaves the project. A copy stays in the records |
| `SAME` | Nothing |
| `LATER_EDIT` | The file changed again more than one hour after the change (for a job: at any time). It can be the work of the user |
| `NEW_FILES` | Only for a whole folder: made since the save. The undo leaves them, and `--new` moves them away too |
| `NOT_KEPT` | Only for a whole folder: the save left these names out. The undo does not change them, so say that they stay as they are |
| `DAMAGED`, `READ_ONLY` | The undo stops. Say why |

## Exit 5

- `FOLDER_POINT`: the save has a whole folder, so its list can also have files that the user or another program changed. ddctl printed the list and changed nothing. Show it to the user, and ask one question: put these files back? With `NEW_FILES`, ask in the same dialog if the new files go away too. After the yes: `--force`, with `--new` only when the user chose it. An undo with no `--new` counts as done. When the user wants the new files away later, take the undo back first, then undo with `--new`.
- `LATER_EDIT`: name the files, and ask. After the yes: `--force`.

No second question when the words of the user answer it already for the same list, for example "Undo it again, but leave the new files".

In both cases, ddctl first saves the files as they are now. The line `TO_TAKE_THIS_BACK` gives the command that takes this undo back, and in a later chat `--list` shows it again. After that, the change is the last change again.

## When something has no undo

Say it in one line, before the change: what has no undo, and why. The cases:
- `NOT_KEPT` and `TOO_LARGE`, as above.
- No folder `Durable-Dispatch`, or a session that cannot reach it (`install.md`).
- A change outside of the project folder, in a connected app, or on a website.
- An installed program, a setting of the computer, a database, a push, a sent message.

## Autosave

The extra plugin `durable-dispatch-autosave` saves a file by itself before each edit with the tools Write, Edit and NotebookEdit, in local sessions of Claude Code (Code tab, terminal). One request is one change. It is experimental, and it does not see shell commands, so the steps above stay the same. It does not replace step 1 of "A small edit": only `ddctl keep` stops at `FILE_BUSY` and prints the settings. Two saves of the same file do no harm, because an undo passes over a save with no change after it. A message "Durable Dispatch autosave: ..." says what was not saved: tell the user.

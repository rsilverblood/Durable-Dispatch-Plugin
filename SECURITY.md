# Security

Durable Dispatch is experimental and has one author. The author and Claude tested it, and no independent person has checked its security yet. There is no warranty (`NOTICE.md`). Read this page, and the script if you can, before you use the plugin with files that matter.

## Report a weakness

Open an [issue](https://github.com/rsilverblood/Durable-Dispatch-Plugin/issues). Issues are public, so write only which command or file has the weakness, and that you have more details. Do not write how to misuse it, and add no private files or keys. Nobody promises an answer or a repair. Only the newest version gets repairs.

## What runs

- **One bash script, `ddctl`** (`plugin/skills/durable-dispatch/scripts/ddctl`, about 3,200 lines). Claude calls it, and it ends after each call. It makes no network connection, installs nothing and changes no setting of Windows.
- **It runs in the small Linux machine of the Claude app.** That machine reaches only the folders that you add to a chat.
- **The plugin has no hooks, no connectors and no server.** The other files are texts for Claude and pictures.
- **The extra plugin `durable-dispatch-autosave` has one hook** (`autosave/hooks/save-before-edit.sh`, about 35 lines). You install it on its own, and only when you want it. Claude Code runs it before each edit, with your rights and outside of the small Linux machine. It reads the name of the file from the data of Claude Code and calls `ddctl keep`. It makes no network connection.
- **Scheduled tasks** on your Claude account come only with work that you ask for: a long run, or a team of chats.

## What the script writes and deletes

| Place | When |
|---|---|
| The folder `Durable-Dispatch` | Each command that keeps a record: steps, settings, restore points, jobs, messages |
| The folder of your project | Only `apply`, `rollback`, `restore`, `recover --fix` and `undo`, and only the files that the record of that change names. For a saved folder, also the new files in it, and only after your yes |
| Any other place | Never |

- A file that a change or an undo takes out of your project is moved into the records. It is not deleted.
- `purge` deletes archived jobs and old restore points. By default, Claude asks you first (`enable_auto_purge: ask`).
- The script also deletes the copies that it made itself for a deliberate fault in a test.

## What the script refuses

- A path with `..`, an absolute path, a path into `.git` or into its own records, a name that Windows changes, and a link that leads out of the folder.
- A file with a protected name, such as `.env`, a key or a password store. You can change the list (`protected`).
- A job with a text that looks like a key or a password (8 patterns).
- A job that deletes a test file, without your yes for that file.
- A job for another project folder, and a job whose files changed after it was made.
- A change of work that another chat holds at that time. The hook of the autosave plugin only saves: it does not look who holds a file.

## What it cannot stop

- **Claude has other tools.** The rules above hold only for work that goes through the script. Claude can still change a file with its own edit tools. Your permission settings in the Claude app are the real limit.
- **A dialog is a question of Claude.** The script cannot see your click.
- **The check for keys is simple.** It can miss a key with another shape, and it does not read binary files.
- **The copies are not encrypted.** Restore points and jobs hold copies of your project files in `Durable-Dispatch`. Each program that can read your user folder can read them.
- **A seal shows that a job is whole. It does not show who made it.** Whoever can write into `Durable-Dispatch` can also change the script there.

## Check it yourself

1. Compare the script on your computer with the hash in `plugin/skills/durable-dispatch/references/install.md`, "The script": `sha256sum Durable-Dispatch/bin/ddctl`. When somebody can change your copy of the plugin, compare with the file in this repository.
2. Look for network calls and deletes in the script: `grep -n -E 'curl|wget|/dev/tcp' ddctl` shows nothing, and `grep -n 'rm -' ddctl` shows each delete.
3. Run the tests in a Linux workspace that you can throw away: `bash tests/simulate.sh all`. The file `tests/mutate.sh` breaks the script on purpose, so never run it on your own computer.

What the plugin stores is in [PRIVACY.md](PRIVACY.md).

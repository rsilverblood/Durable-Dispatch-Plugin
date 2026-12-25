Read by a session that installs or updates ddctl, or that sets up the Durable-Dispatch folder (`references/protocol.md`, section 1).

# Install or update ddctl

1. **Set up Durable-Dispatch when `SKILL.md`, "Resume check" found none.** The folder is `~/Durable-Dispatch`, directly in the home folder. Do not put it in Documents or Desktop, because iCloud or OneDrive can sync those folders and move files off the computer.
   - If the home folder is connected, run `mkdir "<home folder>/Durable-Dispatch"` (in `device_bash`, the home folder is `$HOME/mnt/<home folder name>`). Do not use `mkdir -p`. Tell the user in one line that you created it.
   - If the home folder is not connected, do not request it. The app can refuse a request for the whole home folder, and the skill does not need that much access. Ask the user once: "Please create a folder named Durable-Dispatch in your home folder, then tell me."
   - When the user confirms, request `~/Durable-Dispatch`. A cloud session uses `device_request_folder_access`. If the request is refused, ask the user to add the folder with "Add folder" in the Claude desktop app.
   - Until the folder is connected, small work continues without snapshots, and a cloud session uses chat mode (`references/cloud.md`).
   - In an unattended run, do not ask. Report in one line that the folder is missing.
   - If `mkdir` fails because a folder named `Durable-Dispatch` exists, use that folder. If a file of that name exists, stop and tell the user. Do not rename, replace or delete it.
2. The script is `scripts/ddctl` in this skill's folder. Its version, SHA-256 and size are under "The script" below.
3. Copy the file `ddctl` with the command under "The script" below. Do not retype the script, because retyped text can hold typos.
4. Check that `shasum -a 256 ddctl` (or `sha256sum ddctl`) prints the hash under "The script". If not, copy the file again.
5. Desktop session: `mkdir -p Durable-Dispatch/bin`, then write the file to `Durable-Dispatch/bin/ddctl`. Cloud session: send the extracted file with the file transfer route (`references/cloud.md`) to `~/Durable-Dispatch/bin/ddctl`, then check the hash on the desktop with `sha256sum`. Never type the script, or an encoded copy of it, into a command: it is too large (see "Size" under "The script"). An update writes over the old file in the same way. Do not `chmod` it: you run it with `bash`.
6. After each install or update: `ddctl init-root <Durable-Dispatch folder>`, with the folder's path as your shell shows it. The first time, this writes `.ddctl-root`, `projects/` and a `PREFERENCES.md` with defaults: tell the user in one line that they can set `plan:` there. After an update, it adds the lines for new settings and writes this version's help text. It keeps the user's values and the user's own `#` comments. It prints one `ADDED` line for each new setting.
7. For a new project: `ddctl init <id> <project folder>`. `SKILL.md`, "Small work with records", step 1, gives the rule for the id. This records the folder name and its identity: the first git commit, the content of up to three top-level files, and the names of its top-level entries.
8. If the installed ddctl has the version under "The script" below, but SKILL.md names another version, the plugin and the computer are out of step. Use the installed ddctl, and tell the user in one line to install the waiting plugin update.

## The script

- Version: `ddctl 1.22.0`
- SHA-256 of the file: `153195c1bf26e544e4bbdd5d274c481670f4a0db781c7c34f6d0797ae4ee96b5`
- Size: 2369 lines, about 210 KB. Bash on Linux, also the Linux shell that the Claude desktop app gives to Claude on Windows. macOS is not supported.

The script is the file `scripts/ddctl` in this skill's folder. The "Base directory" line that shows when this skill loads gives the folder. Copy the file, and check its hash:

```
cp "<base directory of this skill>/scripts/ddctl" ddctl
sha256sum ddctl        # or: shasum -a 256 ddctl
```

Do not read the script into the conversation: it is too large (see "Size" above).

The tests of ddctl are not part of the plugin. They are in the folder `tests/` of the source repository: `bash tests/simulate.sh all` runs 1424 checks, and `tests/mutate.sh` breaks 1443 copies of the script on purpose to show that each check can fail. Run them only in a disposable cloud workspace, because many broken copies are built to do harm.

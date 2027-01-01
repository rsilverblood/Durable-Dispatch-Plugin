Read by a session that installs or updates ddctl, or that sets up the Durable-Dispatch folder.

# The short setup

For `/ddsetup short` and "Set up Durable Dispatch on my computer". The idea: try first, and repair only what is missing. So do not ask what the user did already, and do not explain the full way.

1. Say one line first: "Durable Dispatch is experimental, with no warranty. Please keep your own backup of important files."
2. **The folder and the computer.** Find the folder (step 1 of "Install or update ddctl"). Then run `echo ready` with `device_bash`.
   - It answers: the computer is ready. Say that, and do not speak about updates, Windows features or a restart.
   - It fails two times: say that the small Linux machine of the app does not start on this computer, so the setup cannot go on yet. Read `SETUP.md` (the folder of the plugin). Give the clicks of its step 2, then a restart as in its step 7. Leave out the numbers of the steps, because the user does not see that page. Say: "After the restart, write Go on in this chat." Then stop, and write nothing about the settings or the help.
   - "Go on": run `echo ready` again. When it answers, go on here with step 3. When it fails again, give the part "WSL" of step 3 of `SETUP.md`, one more restart, and "Go on" again.
3. **A setup that is there?** Run `ls -A <Durable-Dispatch>`. With a `PREFERENCES.md` or a `bin` in it, do "A setup that is there already" below in place of the steps 3 to 5. Without them, do the steps 2 to 6 of "Install or update ddctl". With `device_bash`, you are the cloud session of its step 5.
4. **The plan and the line.** Do the steps 1 and 2 of "After the first setup". The command `/ddsetup short` counts as the request to add the line.
5. **The end,** in place of step 3 of "After the first setup". Write these lines and no help line:
   - The setup is done. (Only when a card waits: press **Apply** on it, so that each new chat uses the plugin.)
   - `Undo the last change` puts files back, and `What was in progress?` shows open work.
   - A new chat needs your folders again: **+**, **Add folder**.
   - Next: type `/ddhelp`. For every setting, type `/ddsetup`.
   When the message also asked for work, do that work before these lines.

# A setup that is there already

The user ran a setup before. Then nothing starts from zero, and the user answers nothing twice. The warning (experimental, own backup) comes first, if you did not say it yet.

1. **Say it** before any question of yours: "Durable Dispatch is set up on this computer already. I keep all your settings. I check the script, and I update it when it is old."
2. **The script.** Run `bash <Durable-Dispatch>/bin/ddctl version`. With an older version than the one under "The script" below, or none, do the steps 2 to 5 of "Install or update ddctl" (with `device_bash`, you are the cloud session of its step 5). Then always run `init-root <Durable-Dispatch folder>` and `prefs --check` with that script.
3. **The values.** `SETUP_FOUND` names the plan and each value that is not the default. Ask for no value, and change none. The one exception: when the line says that the plan is not set, ask for it in the dialog of step 6, with the question, the options and the command of step 1 of "After the first setup".
4. **The computer.** `device_bash` answered and the folder is there, so ask nothing about Windows, the updates, the trusted folder or the switches of the app.
5. **The line for each chat.** Look at the instructions of the user that came with this chat. When a line there tells you to use this skill, say that it is there, and show no card. When you see no such line, do step 2 of "After the first setup". The setup command is the request for it.
6. **One dialog,** only with a person there: "What do you want to do now?" Options: "Leave all as it is", "Show me all my settings", "Change something". When the plan is open, put its question into the same dialog, and save the answer. For all settings, read `references/all-settings.md` and do its steps 5 to 7. When the message asked for work, ask only for an open plan, and do that work.
7. **The end,** in a few short lines: the version of the script (and the old one, when you updated it), the plan, the values that are not the default, each thing that you changed or repaired, and "All other settings are as before." Then: "A new chat needs your folders again: **+**, **Add folder**. For help, type `/ddhelp`."

# Install or update ddctl

1. **Find or make the folder.** It is `~/Durable-Dispatch`, directly in the home folder. Do not put it in Documents or Desktop, because OneDrive or iCloud can move files of those folders off the computer. Use the first line that fits:
   - It is connected: go to step 2.
   - It exists but is not connected (`homeDirectories` in `get_device_info`): request `~/Durable-Dispatch` once with `device_request_folder_access`. The user clicks Allow.
   - It is there with another spelling, such as `durable-dispatch` or `Durable Dispatch`: ask the user to rename it. Do not make a second folder. When the user does not want to rename it, ask for a new, empty folder with the right name.
   - It does not exist, and the home folder is connected: run `mkdir "<home folder>/Durable-Dispatch"` (in `device_bash`, the home folder is `$HOME/mnt/<home folder name>`), without `-p`. Tell the user in one line. If a file of that name exists, stop and tell the user.
   - It does not exist, and the home folder is not connected: do not request the home folder, because the skill does not need that much access. No tool of yours can make the folder, so ask the user once, in a normal message: "Press the Windows key and R together, type %USERPROFILE% and press Enter. Make a new folder there with the name Durable-Dispatch. Then tell me." After the answer, request `~/Durable-Dispatch`.
   - The request is refused: do not repeat it. Say that small changes still work, but with no undo and no resume. Say how to go on later: "Add folder" in the Claude desktop app, then `Set up Durable Dispatch`. Write no help lines (`references/help.md`), because the plugin is not on yet.
   - The tools that reach the computer are missing or do not answer: the setup needs a regular chat (not incognito) in the Claude desktop app, with the computer on. Say that, and stop.
   - The folder tools work, but `device_bash` fails two times on a Windows computer: its virtual machine does not start. Mostly the Windows feature Virtual Machine Platform is off, or Windows was not restarted. Say that, give the steps 2 and 7 of `SETUP.md` (in the folder of the plugin), then its part about WSL, and stop. Do not change Windows yourself.
   - `platform` in `get_device_info` is `darwin` (a Mac): say that the plugin was tested only on Windows and does not support macOS yet, and stop.
   - Until the folder is connected, small work continues without snapshots, and a cloud session uses chat mode (`references/transfer.md`). In an unattended run, do not ask: report in one line that the folder is missing.
   The access is for one chat. A new chat asks one time again, or the user adds the folder at the start. The setting "Trusted folders" of the app (Settings, Desktop app) makes these questions fewer, but it does not add the folder to a new chat. Only the user can change it.
2. The script is `scripts/ddctl` in this skill's folder. Its version, SHA-256 and size are under "The script" below.
3. Copy the file `ddctl` with the command under "The script" below. Do not retype the script, because retyped text can hold typos.
4. Check that `shasum -a 256 ddctl` (or `sha256sum ddctl`) prints the hash under "The script". If not, copy the file again.
5. Desktop session: `mkdir -p Durable-Dispatch/bin`, then write the file to `Durable-Dispatch/bin/ddctl`. Cloud session: send the copy with the file transfer route (`references/transfer.md`) to `~/Durable-Dispatch/bin/ddctl`, then check the hash on the desktop with `sha256sum`. Never type the script, or an encoded copy of it, into a command: it is too large (see "Size" under "The script"). An update writes over the old file in the same way. Do not `chmod` it: you run it with `bash`.
6. After each install or update: `ddctl init-root <Durable-Dispatch folder>`, with the folder's path as your shell shows it. The first time, this writes `.ddctl-root`, `projects/` and a `PREFERENCES.md` with defaults, and prints `NEW_SETUP`: do "After the first setup" below, or go on in `references/all-settings.md` in a guided setup. After an update, it adds the lines for new settings and writes this version's help text. It keeps the user's values and the user's own `#` comments. It prints one `ADDED` line for each new setting, and `SETUP_FOUND` with the values that are not the default.
7. Only when the user also asked for work in a project: `ddctl begin` or `ddctl keep` makes its records. By hand: `ddctl init <id> <project folder>`. `references/records.md`, "Resume check", step 2, gives the rule for the id. This records the folder name and its identity: the first git commit, the content of up to three top-level files, and the names of its top-level entries.
8. If the installed ddctl has the version under "The script" below, but SKILL.md names another version, the plugin and the computer are out of step. Use the installed ddctl, and tell the user in one line to update the plugin: **Plugins**, **Durable Dispatch**, the button with the three dots, **Check for updates**, **Update**, then a new chat.

## After the first setup

At `NEW_SETUP`, with a person there. A setup alone is no work: do not ask for priorities, and make no project and no task. When the message also asks for work, put all questions into one dialog: the plan (below), the priorities (`references/decisions.md`), and the yes for the change (`linked_apply`, `references/cloud.md`).

1. Ask one question with AskUserQuestion: "Which Claude plan do you have? Your plan decides if I can use the model Fable." Options: "Pro", "Max 5x", "Max 20x", "Another plan, or not sure". Then run `ddctl prefs set plan pro`, `max5` or `max20`. For another plan that the user names, use its value (`references/preferences.md`). When the user is not sure, leave `unknown`: Claude then never uses Fable and never asks about it. Ask about no other setting, unless the user wants to see or choose them (`references/all-settings.md`).
2. The line `Use the durable-dispatch skill at the start of every session.` belongs in the user's instructions for Claude. When the user's own message asks you to add it, propose it with `propose_setting_change` (setting `instructions`), and say: press Apply. Send only this line, because the card puts it behind the text that is there. Without that request or that tool, say where to add it: Settings, "Your Claude", "Instructions". When the instructions that came with this chat have this line or one with the same meaning, say so and skip this.
3. When the message also asked for work, do it now. Then end with at most 7 short lines, the help line of `SKILL.md` included: the setup is done, the plugin is experimental and the user needs an own backup of important files, `Undo the last change` puts files back, `What was in progress?` shows open work, `Check my Durable Dispatch settings` shows the settings, a new chat can ask for access to the folder (fewer questions: Settings, "Desktop app", "Trusted folders"), and `Show me the Durable Dispatch tutorial` gives example prompts.

## The script

- Version: `ddctl 1.27.0`
- SHA-256 of the file: `566321b9f193b481dc0c8ab64f4e6c0e9c60bc036a94417db80cda4268067f40`
- Size: 3234 lines, about 360 KB. Bash on Linux, also the Linux shell that the Claude desktop app gives to Claude on Windows. macOS is not supported.

The script is the file `scripts/ddctl` in this skill's folder. The "Base directory" line that shows when this skill loads gives the folder (after `/ddsetup`, it is `../durable-dispatch` from that line). Copy the file, and check its hash. In a cloud session, the copy goes to the folder that the file transfer needs:

```
mkdir -p /mnt/user-data/outputs/durable-dispatch
cp "<folder of the skill durable-dispatch>/scripts/ddctl" /mnt/user-data/outputs/durable-dispatch/ddctl
sha256sum /mnt/user-data/outputs/durable-dispatch/ddctl        # or: shasum -a 256
```

Do not read the script into the conversation: it is too large (see "Size" above).

The tests of ddctl are not part of the plugin. They are in the folder `tests/` of the source repository: `bash tests/simulate.sh all` runs 2303 checks, and `tests/mutate.sh` breaks 2328 copies of the script on purpose to show that each check can fail. Run them only in a disposable cloud workspace, because many broken copies are built to do harm.

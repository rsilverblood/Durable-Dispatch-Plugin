Read this file before you send a file from a cloud workspace to the computer, when the computer does not answer, and for work that has no project folder on the computer.

# Files from the cloud workspace to the computer

## Save files on the computer

This part is for each session in a cloud workspace that runs commands on the computer through `device_bash` or sends files to it.

- A session that only proposes uses `device_bash` for commands that only read, for ddctl, for writes inside Durable-Dispatch, and for the one `mkdir` that creates Durable-Dispatch (`references/install.md`). A linked session that may change files also uses it for small edits after a snapshot, and for the project's tests. No session installs a tool on the computer without the user's yes. Each call stops after 120 seconds, or up to 180 seconds with `timeout_ms`, and the computer stops each process that the call started when the call ends (`references/limits.md`, "Long commands").
- The cloud workspace is scratch space. Anything worth keeping leaves the container in the same step that made it. If analysis needs an install, add the command to `cloud-setup.sh` for the next cloud session. A cloud test result never replaces the desktop tests.
- Save files to the desktop by the first route that works:
  1. **File transfer.** Write the files in the cloud workspace under `/mnt/user-data/outputs/durable-dispatch/`. Send them with one `device_commit_files` call. Each entry has the file's `stagedPath` and a `devicePath`, such as `~/Durable-Dispatch/projects/<id>/jobs/<job>/files/<path>`. One call takes up to 50 files, and it creates missing folders. A file that you just wrote can need a few seconds before the call can read it. `ddctl seal` checks each file in `files/` against CHANGES.txt, so a damaged transfer cannot pass. For other files, compare `sha256sum` on the desktop with the cloud copy. A transfer can report success and still write an older copy of a file that you changed seconds before: if the hash differs, wait 10 seconds, send it again, and check again. When the resend fixes it, record `TRANSFER_CAUGHT` (`references/results.md`).
  2. **device_bash with a here-document**, for one text file under about 2 KB: `cat > "<file>" <<'DD_EOF_x7'`, then the text, then `DD_EOF_x7` on its own line. Do not send a file as encoded text in a command: that costs far more usage than a transfer.
  3. **Chat mode** (the desktop is off, asleep or not linked, or its tools disappear): retry the call one time, then tell the user in one line. Send each job file with `SendUserFile`: the files of `files/`, CHANGES.txt, PROPOSAL.md and changes.patch. A file sent this way has a `fileUuid`, which `device_commit_files` also takes when the desktop is back.
     - If the job is sealed, send MANIFEST.txt last, and put the exit line in the reply.
     - If the job is not sealed, it has no MANIFEST.txt and no exit line, because `ddctl seal` needs the desktop. Say "not sealed" in the reply. The leases run out, and the index then shows the job as INTERRUPTED.
     - In the reply (in an unattended run, with `SendUserMessage`), give the project id, the job name, and the folder for the files: `Durable-Dispatch/projects/<id>/jobs/<job>/`, with the changed files under `files/`. Give the next step: when the computer is on, the user says "resume the handoff" in this chat. The user can also put the files into that folder and say it in a new chat with the folders connected.
     - If the computer never answered in this session, no job exists and you did not read the files. Send nothing, and do not guess file content. Say that the work is not started, and ask the user to send the request again when the computer is on.
     - When the desktop is back, a cloud session saves the files with `device_commit_files`. Then it seals the job (`references/worker.md`, step 8), or checks a sealed job with `ddctl accept`. A session that finds the files in the job folder finishes the job as an INTERRUPTED job (`references/recover.md`).
- If the desktop is online but Durable-Dispatch is not connected, find or create it as `references/records.md`, "Resume check" says.

## Work that is only in the cloud workspace

Some work has no project folder on the computer: you build a file in the cloud workspace and send it in the chat, for example a long report, a data analysis or a plugin. ddctl has no task for such work, because a task belongs to a project. The first priority still applies: lose no work. When such work lasts longer than `checkpoint_minutes`:

1. At the first step, read the boot value (`references/cloud.md`, "How to see a restart"). Write it into the note of each checkpoint.
2. Before each wait of `checkpoint_minutes` or more, and at least one time in each `agent_max_running_timeout`, save a checkpoint to the computer: one archive of the work files, and one short note with what is done and the next step as one action. Put both in `Durable-Dispatch/checkpoints/<short name of the work>/`, with the file transfer route ("Save files on the computer" above). Write over the last checkpoint of the same work. Check the hash on the computer. Then record the save: `ddctl saved <short name of the work>`.
3. When the boot value is not the value in the note, or a new chat continues the work, start from the checkpoint and its note, not from memory. When you take files back from the checkpoint, record it: `ddctl saved <short name of the work> --used`.
4. In the reply, say where the last checkpoint is.

With no computer and no Durable-Dispatch folder, send the checkpoint files in the chat instead.

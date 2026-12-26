Read by a session that must find or name a file in the Durable-Dispatch folder by hand, for example a job file to send or to read (`references/protocol.md`, section 1).

# Layout of the Durable-Dispatch folder

```
Durable-Dispatch/
├── .ddctl-root   PREFERENCES.md   bin/ddctl   .no-replace (only where replacing a file is blocked)
├── PREFERENCES-LOG.md                 each change that `ddctl prefs set` made to a setting
├── real-world-results/<chat id>.md   each time that the plugin helped in a chat, or missed (`references/results.md`)
├── real-world-results/AUTO.log       events that ddctl records itself (codes and counts only): the evidence of what the plugin did
├── real-world-results/READS.log      each read of that folder: the time, the chat, what, and why
├── checkpoints/<work>/               checkpoints of work that is only in a cloud workspace (`references/transfer.md`). `.saved` holds the time of the last `ddctl saved`
└── projects/<id>/
    ├── PROJECT.md      identity of the project folder
    ├── STATE.md        plan summary
    ├── MAP.md          one line for each project file or folder that sessions use
    ├── TASK            the active request, its next step and its snapshot
    ├── TASK.LEASE      the session that holds the task
    ├── BOOT            the boot value of the cloud workspace of each holder (`--boot`), so that ddctl sees a restart
    ├── LOG.md          events
    ├── cloud-setup.sh  installs that a cloud session needs for analysis
    ├── jobs/<job>/     TICKET.md, PROPOSAL.md, CHANGES.txt, files/, changes.patch, review/,
    │                   scratch/, PROGRESS.md, LEASE, MANIFEST.txt, RESULT.md, backup/, removed/
    ├── snapshots/      restore points: of `keep`, of small work with records, and of the files before an undo
    ├── UNDO.log        the changes that an undo took back
    ├── AUTO            the restore point of each request (for the autosave plugin)
    ├── links/          PERMISSIONS that this project gives to other projects (`ddctl link`), messages to them, and what was read of theirs. `from/` holds copies from other projects
    ├── team/           a team of chats (`ddctl team`): TEAM, BEAT, SEEN, and chats/<holder>/ with speak.md, ack.md and JOINED
    └── archive/YYYY-MM/<job>/
```

The file `.prefs.lock` in the folder lets only one `ddctl prefs set` run at a time. ddctl only adds lines to it. Leave it as it is.

The file `jobs/.pin` in a project folder is empty. ddctl holds it open while a command reads the jobs, because each file call in a connected folder is then about 2 times faster. ddctl never renames or deletes it. Leave it as it is. When it is gone, the commands work as before, and the next `ddctl init-root` makes it again.

The file `SIZE.CACHE` in a project folder holds the size of the records of that project and the time of the measure. `ddctl index` uses it for 24 hours, because the measure opens every file and that is slow on some computers. `ddctl usage` and `ddctl purge` measure again and write the new size.

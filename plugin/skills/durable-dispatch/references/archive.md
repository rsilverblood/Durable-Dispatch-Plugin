Read by a session at a desktop resume check, or when ddctl prints a SIZE, PURGE, PURGE_ASK or STILL_OVER line (`references/protocol.md`, section 8).

# Archive, size and purge

- At each desktop resume check, run `ddctl archive <id>`. It moves APPLIED, REJECTED and SUPERSEDED jobs older than `archive_after_days` (default 14) into `archive/YYYY-MM/`.
- A purge check runs only when a project's records pass `size_warn` (default 1 GB). `auto_purge_days` (default 90) is the cutoff: a purge removes archived jobs and snapshots older than that many days. `enable_auto_purge` decides what happens: `enable` purges, `ask` asks the user (`references/index-lines.md`, `PURGE_ASK`), `disable` only reports. `ddctl usage` shows the totals.
- Purge after a yes, or with `enable`: run `ddctl purge <id> --auto --dry-run`, then `ddctl purge <id> --auto`, and report in one line what it removed.
- A purge removes nothing newer than the cutoff. During heavy use, most records can be newer, and the records stay over the limit. Then ddctl prints `STILL_OVER`, and you tell the user in one line. The user can lower `auto_purge_days`, raise `size_warn`, or ask for a manual purge.
- Manual purge, after the user chooses: first `ddctl purge <id> --older-than <days> --dry-run` (or `--all --dry-run`), show the list, then run it without `--dry-run`.
- "Stop asking for 3 days" or "14 days": `ddctl purge <id> --stop-asking 3` or `14`. ddctl then prints no purge or size line for that project until the days pass.
- A job that purge could not delete keeps the name `<job>.purging`. The next purge removes it first.
- Purge deletes only archived job folders and old snapshots. The snapshot of unfinished work stays. If a delete is blocked, request delete permission once for the Durable-Dispatch folder, with the reason "auto-purge of archived jobs older than <days> days, as set in your preferences". If the user declines, leave the jobs.

The size in a `SIZE` or `PURGE_ASK` line can be up to 24 hours old (`SIZE.CACHE`, see `references/layout.md`). Run `ddctl usage` for a measure of this moment.

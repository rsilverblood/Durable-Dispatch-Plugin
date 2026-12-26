Read by a session that recovers or investigates stopped work: an index line APPLY_INTERRUPTED, APPLYING, INTERRUPTED, INTERRUPTED_TASK, HANDOFF_TASK, YIELDED or WAITING, or a "Resume" or "Investigate" answer.

# Recover

Review a job (`references/protocol.md`, section 4, step 1) before you change anything for it.

- **APPLY_INTERRUPTED:** `ddctl recover <id> <job> <project folder> --fix`.
  - NONE_APPLIED, or PARTIAL: `ddctl apply <id> <job> <project folder> --holder <holder> --resume`, then test and finish. For PARTIAL, `--fix` first rolls the copies back. It then prints `ROLLED_BACK` and `NOW NONE_APPLIED`: go on with `apply --resume`.
  - ALL_APPLIED: test, then finish.
  - A line that starts with `ROLLED_BACK:` and gives a reason: an earlier session rolled the apply back on purpose, and RESULT.md has its reason. Do not apply the job again. Run `ddctl finish <id> <job> 1 NEEDS_REVISION "<the reason>" --holder <holder>`.
  - CONFLICT: files changed outside the job. Stop and ask the user.
  - If `finish` says that the project folder is not at its old path, add `--root <project folder>`.
  - If `--fix` stops with "move failed", the rollback must remove a file that the job created. Request delete permission for the project folder (`references/work.md`, "Safety rules"), then run it again.
- **`apply` stops with "no write right for: <paths>":** nothing changed, and the job keeps its state. A file or its folder is read-only, or another program holds a file open. Tell the user which paths, in one line. After the user's fix, run the same apply again. No release and no recover are needed.
- **`apply` stops with "copy failed":** a file became read-only or held after the check. Run `ddctl release <id> <job> --holder <holder>`, then recover as for APPLY_INTERRUPTED.
- **APPLYING with a valid lease:** if the stopped apply was your own, run `ddctl release <id> <job> --holder <holder>` at once. Otherwise, another session may still be working. Wait. If the user says that no other session is running, run `ddctl release <id> <job>`.
- **INTERRUPTED job** (no valid seal): `ddctl claim` it, and compare its `files/` with the ticket's Goal. Write what is missing: CHANGES.txt (hashes from the current project files), PROPOSAL.md and changes.patch. Then seal it (`references/worker.md`, step 8): the seal uses the same nonce. A job that you finish this way still goes through the review and the apply (`references/protocol.md`, section 4).
- **INTERRUPTED_TASK or HANDOFF_TASK:** `ddctl task <id> take <holder> <minutes>`. It prints the task and its "next" step. Examine the files, and continue from that step. For small work, `ddctl task <id> show` gives the snapshot name for `ddctl restore`.
- When a recovery or a resume brings back work that stopped early, record `INTERRUPTION_RESUMED`, and after a rollback for a failed test, `ROLLBACK` (`references/results.md`).
- **YIELDED or WAITING job or task:** a planned stop, not an interruption. When the prerequisites are met, claim the job (`ddctl claim`) or take the task (`ddctl task <id> take <holder> <minutes>`), and start from the next step on the index line.
- An unattended run reports a job or task that another session claimed, and leaves it: no user is there to confirm that the other session stopped.

# Investigate an interruption

1. Read `ddctl task <id> show`, `ddctl state <id>`, the last 20 lines of LOG.md, and each open job's PROGRESS.md, LEASE and RESULT.md. For an APPLY_INTERRUPTED job, run `ddctl recover <id> <job> <project folder>` without `--fix`: it only reports. `ddctl index` is the authority on whether a lease is still valid.
2. Report in a short list: what finished, what was in progress, the last recorded time, when the lease ran out, whether files are in a mixed state, the dead ends on record, and the safest next step. For work on a `STALE` line, say its age, and check that the request and the files are still current.
3. Name a cause only when the files show it, for example a drift, a failed test, or a stop during apply. Otherwise say that the cause is not recorded: a usage limit, a closed app, a restart and a stop button all leave the same trace.

**Not enough free space.** `ddctl apply` stops with exit 2 and the words "not enough free space" before it changes anything, when the files of the job and their backups do not fit on the disk of the project. The job stays SUBMITTED. Tell the user how much space is missing, and apply again when there is room.
- `rollback --force` keeps a copy of each file that changed after the apply. The copy is in the job folder: `removed/<path>.edit-by-user`. ddctl prints the place. Tell the user where the copy is.

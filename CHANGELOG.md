# Changelog

The versions are those of the plugin. The helper script `ddctl` has its own version. It is in brackets where it differs from the version of the plugin. The dates are UTC. Some entries name note files in `dev/`. Those files are not in this repository.

## 2.1.0 (2026-12-25, ddctl 1.22.0): undo for each change

- New command `ddctl keep`: it saves the files before a small edit, with one call and no task. Before, small edits had no backup.
- New command `ddctl undo`: it puts back the files of the last small edit or the last finished job, also from a new chat, and one change further back each time. It first saves the files as they are now, so an undo can be taken back. Before, a finished job had a backup, but no command used it.
- `ddctl snapshot` refuses a folder. Before, it took a folder for a missing file, and a later restore moved the whole folder into the records.
- The guide shows the 5 settings that matter most first.

## 2.0.1 (2026-12-25, ddctl 1.21.0): no hook, and a clearer README

Published together with 2.1.0.

- The experimental hook is gone. The skill still says that only the user runs a forced claim, and the script still asks for a reason. Without a hook, the plugin runs no command of its own before a tool call.
- The README says more clearly what the plugin does: work that continues after a stop, long runs, and undo.
- `plugin.json` has an icon and the links to the guide, the support page and the privacy text.
- The script did not change.

## 2.0.0 (2026-12-25, ddctl 1.21.0): the first public release

- The plugin has a short `README.md`. The full user guide is now `GUIDE.md`. New: `PRIVACY.md`, which says what the plugin stores and where.
- The hook that stops a forced claim now looks for a real call of the command. Before, it also stopped text that only named the command, for example a document about the plugin.
- `plugin.json` names the home page and the repository.
- The script did not change since 2.0.0-test.5.

## 2.0.0-test.5 (2026-12-25, ddctl 1.21.0): defaults for the Pro plan. Pre-release, and the first version on GitHub

- New installs start in eco mode (no parallel workers), with a limit of 500,000 worker tokens for one chat, and with the record of real results off. An update keeps the values of your settings file.
- On a plan that does not include Fable, or with no plan set, Claude never asks about Fable. It uses Opus.

## 2.0.0-test.4 (2026-12-22, ddctl 1.20.1): effort

- New setting `opus_effort`: how hard a worker on Opus thinks. Claude now passes the effort to the worker.

## 2.0.0-test.3 (2026-12-14, ddctl 1.20.0): long runs

- `max_prompt_hours` limits the work of one prompt, and `enable_user_prompt_to_override_max_prompt_hours` says if a prompt can go above it.
- Continuous runs: an hourly scheduled task continues the work when its session stopped, and `ddctl monitor` checks the run.
- The script reads its settings file in blocks, which is 60% faster on a Windows computer.

## 2.0.0-test.1 and test.2 (2026-12-14, ddctl 1.19.0): one skill

- The 4 skills are now 1 skill with reference files. The tests are no longer in the plugin.
- A warning about a missed save comes only after a wait that the session declared.
- Experimental: a hook that stops a forced claim, and a worker agent.

## 1.18.0 (2026-11-30): honest counts in the results

- `ddctl results --summary` applies corrections. A `CORRECTION` entry can name the wrong entry with `--corrects "TIME EVENT [N]"`, also in another chat with `--in-chat`, and give the right event (`--event`, or `NONE` for no plugin event) or the right `--needed` answer. The later correction wins. The wrong entry stays as it is. A new `CORRECTED:` line counts the changed entries, and the corrections that are text only. Before, a correction was text only, so a wrong count stayed in the summary.
- Each `CHECKPOINT_MISSED` line of `AUTO.log` says its kind: `wait` (the session declared the wait with `ddctl wait`) or `gap` (no step and no declared wait). Two new lines of the summary split the missed saves: `MISSED_SAVES` (with a restart of the cloud workspace in the same minute, and by kind) and `MISSED_SAVE_MINUTES` (the length of the gaps). Before, the summary gave one count, which mixed real misses with gaps in which nothing was at risk.
- `ddctl results --show` with no chat id also prints the lines of `AUTO.log`. Before, no command showed them.
- The root README still said that the license does not permit a change of the script. That text came from the license before 1.17.3. It now says that GPL-3.0-only permits changes.
- Notes: `dev/1.18.0/NOTES.md`.

## 1.17.3 (2026-11-30): an open-source license

- Prepared for GitHub. This version was not published there.
- The license is now the GNU General Public License, version 3 only (GPL-3.0-only), for each file. `NOTICE.md` holds 3 additional terms under section 7 of that license: the files that the plugin makes for you are yours under any terms, each copy keeps the line "Copyright (C) 2026 rsilverblood", and each changed version says that it is changed. Before, the Durable Dispatch License 1.0 permitted only the install and the use of the plugin as it is.
- ddctl, the skills and the tests did not change (ddctl 1.17.1).

## 1.17.2 (2026-11-30): prepared for publication

- The test suite holds no text that looks like a key. Each stand-in key for the secret scan of ddctl is in two quoted parts, and the test builds the same string when it runs. A push to GitHub can stop at text that looks like a key.
- The tests use a made-up chat id.
- `.gitattributes` keeps LF line endings on each system. The skill checks the SHA-256 of the script, and bash cannot run a script with CRLF line endings.
- This file.
- ddctl did not change (ddctl 1.17.1).

## 1.17.1 (2026-11-30): speed

- ddctl reads and formats the time with the builtin `printf` of bash 4.2 and later. Before, each clock read started the program `date`. Older bash uses `date`, as before.
- `claim` reads the other tickets of a project only for stopped work. Before, it read each ticket for each claim, so it got slower with each job.
- `bench.sh` has A/B rows that read the real clock.
- Report: `dev/bench-report-1.17.1.md`.

## 1.17.0 (2026-11-30): evidence of value

- ddctl writes a line of codes and counts into `real-world-results/AUTO.log` by itself for each event that shows what the plugin did: work that went from one chat to another, work that went on after a stop or a restart, a repaired apply, a restore, a used checkpoint, and each refused step.
- New: the option `--boot` (it shows a restart of a cloud workspace), the command `saved`, `result --needed yes|no|unknown`, the `RESULT_DUE` line, and the `VALUE` and `NEEDED` lines of `results --summary`.
- Notes: `dev/1.17.0/NOTES.md`.

## 1.16.2 (2026-11-29): license (ddctl 1.16.0)

- The Durable Dispatch License 1.0: use as it is, for any purpose, with no payment. No changes and no distribution.

## 1.16.1 (2026-11-29): ready for publication (ddctl 1.16.0)

- Author, icon, the README of the repository, and the marketplace file. macOS is not supported.

## 1.16.0 (2026-11-29): speed in a connected folder

- ddctl holds a small file open in the jobs folder of a project (the pin file) while `state`, `index`, `usage`, `archive`, `purge` and the job commands read that folder. On a Windows computer, `state` and `index` got about 2 times faster.
- ddctl stops when it cannot read its settings file. `apply` checks that it can write each target before it changes a file.

## 1.15.0 (2026-11-28): settings

- 26 settings instead of 33: 13 that ddctl enforces and 13 that it signals.

## 1.14.0 (2026-11-28): checks

- A speed gate for each release: `bench.sh --ab OLD_DDCTL 25 --gate`.
- Phase 14 of the suite: checks for 35 of the 42 harms of an outside list that had no check.

## 1.13.0 (2026-11-28): routing

- Small work runs directly, with no records (the setting `route`). New command `ddctl route`.
- `index` keeps the measured size of the records for 24 hours.

## 1.12.0 (2026-11-28): shorter skills

- Parts of the skills moved into reference files.
- An outside list of 118 harms, with an answer for each.
- 12 trials with new agents that had no memory of the chat that built the plugin.

## Before 1.12.0

Versions 1.1.0 to 1.11.0 were private development versions. The phases of `simulate.sh` name the version that added each part.

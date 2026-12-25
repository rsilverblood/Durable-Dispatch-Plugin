Read by a session that reads, explains or changes a setting in PREFERENCES.md, or when `ddctl prefs --check` prints a line (`references/protocol.md`, section 11).

# Preferences

`Durable-Dispatch/PREFERENCES.md` explains itself, so that the user can read and edit it by hand: a header says how to edit it, and help lines above each setting say what it does, the options and what they mean, the unit, the default and an example. Lines that start with `##` are ddctl's help: `ddctl init-root` writes them again at each update. Lines that start with one `#`, and text after `#` on a value line, are the user's own comments: ddctl never changes them. `ddctl prefs --check` names each line that ddctl cannot read, and prints a `NOTE` line for settings that work against each other. `ddctl prefs set` refuses a value that is not an option or is out of range, keeps the user's comments, and records the change in `PREFERENCES-LOG.md`. `ddctl prefs --classes` says for each setting if ddctl enforces it, signals it, or only stores it.

**A settings file with no read right.** When this user account cannot read PREFERENCES.md, ddctl cannot know the user's limits. `seal`, `accept`, `apply`, `purge`, `result` and `results` then stop and change nothing. The other commands use the default of each setting and print one note. `ddctl index` prints a `PREFS` line, `ddctl prefs --check` prints `NOREAD`, and `init-root` and `prefs set` leave the file as it is. Tell the user in one line to give the file its read right back. Do not replace the file.

| Key | Values | Who acts on it |
|---|---|---|
| `plan` | pro, max5, max20, ultra, team-standard, team-premium, enterprise-standard, enterprise-premium, unknown | `ddctl model`: which plans include Fable. With each other plan, and with unknown, Claude uses Opus and never asks about Fable |
| `fable` | never, ask, auto | `ddctl model` and you (`references/protocol.md`, section 0) |
| `opus_effort` | auto, medium, high, xhigh, max | `ddctl model`: the effort of each worker on Opus. auto: medium for complex work, high for security work and the hardest work. xhigh is Extra in the app. Default auto |
| `mode` | eco (0 workers), normal (4), fast (8), auto | you (`references/protocol.md`, section 0) |
| `max_workers` | a number | ddctl workers: your limit for parallel workers in one chat session. Each chat session has this limit for itself |
| `worker_token_limit` | a number, or none | `ddctl tokens` and you: the tokens that the workers of one chat session may use in all (`references/protocol.md`, section 0). Default 500000 |
| `exceed_worker_token_limit` | ask, stop | at the limit, `ask`: you ask the user before you start another worker. `stop`: ddctl refuses a new ticket |
| `route` | conditions, always | SKILL.md: with `conditions`, small work gets a restore point (`ddctl keep`) and no other records. `ddctl route` and `ddctl keep` print the three route values and `linked_apply` in one line |
| `route_min_tool_calls` | 1 to 1000 | SKILL.md: work above this number of tool calls is not small |
| `route_min_files` | 1 to 1000 | SKILL.md: work that changes more files than this number is not small |
| `max_prompt_hours` | 1 to 168 hours | ddctl and you: the longest time that the work of one prompt runs. ddctl prints `RUN_LIMIT` at the limit (`references/long-runs.md`). Default 4 |
| `enable_user_prompt_to_override_max_prompt_hours` | on, off | `ddctl run start`: `on` lets the hours that a prompt states go above `max_prompt_hours`. A value that ddctl cannot read counts as off. Default on |
| `test_sessions_max` | a number | `ddctl test-session`: the most test sessions (scheduled tasks that test the plugin) in one chat session. 0 means off. Default 0 |
| `resume_prompt` | on, off | `ddctl index`: each line for stopped work ends with `resume: ASK` or `resume: TELL`. `ASK`: ask the resume question of the core skill. `TELL`: say it in one line |
| `agent_max_idle_timeout` | seconds, 60 to 86400 | you and `ddctl timer`: an agent in a cloud workspace that has waited this long yields (`references/cloud.md`, "Time limits") |
| `agent_max_running_timeout` | seconds, 60 to 86400 | you and `ddctl timer`: an agent in a cloud workspace that has run this long yields (`references/cloud.md`, "Time limits") |
| `checkpoint_minutes` | minutes, or off | you: save your place before a wait of this length (`SKILL.md`, "Waits") |
| `stale_days` | days | ddctl: the `STALE` line in the index |
| `project_deletes` | ask, never | ddctl: `never` refuses each job with a `DELETE` line |
| `linked_apply` | ask, auto, never | you and ddctl: changes to user files from a linked session (`SKILL.md`, "Roles") |
| `linked_apply_max_files` | files, or off | ddctl: refuses a linked apply of a job with more files (`references/protocol.md`, section 3) |
| `protected` | name patterns, or none | ddctl: refuses a job that names such a file. A pattern with `/` is compared with the whole path in the project, a pattern without `/` with each part of the path |
| `test_patterns` | name patterns, or none | ddctl: more names of test files and test folders, for the rule that no job deletes a test without the user's yes. A pattern with `/` is compared with the whole path |
| `archive_after_days` | days | ddctl archive |
| `size_warn` | a size, such as 1GB | ddctl: the size that starts a purge check (`references/protocol.md`, section 8). A value of 0 counts as the default |
| `enable_auto_purge` | enable, disable, ask | ddctl and you: the `PURGE`, `PURGE_ASK` and `SIZE` lines (`references/protocol.md`, section 8) |
| `auto_purge_days` | days | ddctl: the cutoff of each purge with `--auto`. A value that is not from 1 to 36500 counts as off |
| `real_world_results` | on, off | ddctl: `off` (the default) records no entry (`SKILL.md`, "Real-world results") |
| `results_reading` | measure, ask, never | ddctl and you: who can read the results folder with `ddctl results` |

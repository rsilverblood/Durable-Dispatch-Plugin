Read this file when the user says "Turbo Mode", "Full Turbo Mode" or asks you to go above the own limits, and when a ddctl line starts with `TURBO`.

# Turbo Mode

Turbo raises the limits of one chat for one piece of work: agents at the same time, worker chats of a team, tokens of the agents, and hours. The settings file does not change, and other chats keep their limits. Turbo ends with the task, with a pause or a handoff, or when its hours are over.

**Only the user starts it, in clear words. Do not offer it**, except in a preview of a prompt (`references/help.md`). **Only with a gain:** more agents make work faster only when parts of it can run at the same time. Otherwise they only use more of the plan.

1. Size the work as a plan, start the task, and write one ticket for each part, with `--depends`, `--scope` and `--est` (`references/team.md`, steps 1 to 3).
2. `ddctl turbo <id> on 2x|4x|full --asked "<the words of the user>" --holder <holder>`. Take the level that the user named, or `2x`. The user picks the level in the dialog.
   - `TURBO_NO_GAIN`: tell the user in plain words why it does not help, with the two numbers (jobs at the same time, minutes for one chat). When the user still wants it, or wants it only for more hours or tokens, add `--anyway "<the words of the user>"`.
   - `TURBO_CONFIRM`: show the dialog that ddctl printed, with each option and its numbers. Do nothing else before the click. Then run the same command with the level of the click and `--confirmed <code>`. For own numbers of the user: `--workers`, `--chats`, `--tokens`, `--hours`.
3. After `TURBO ON`: add `--holder <holder>` to `ddctl workers`, `ddctl model` and `ddctl tokens`, so that they use the new limits. `USE: <n> agents at most` is the number that the plan can use. Start an agent only for a job that is ready.
4. Heavy commands (builds, tests) on the computer: at most one for each processor core (`THIS COMPUTER` in `ddctl turbo <id> show`).
5. `ddctl turbo <id> off --holder <holder>` when the parallel part is done, also when the task goes on.

**Full Turbo** is the most that the app, the plan and the computer carry: 64 agents (32 with 4 GB of memory or less), 27 worker chats, no token limit, 168 hours. The levels stop at `team_advised_chats` (27), so that two more chats stay free. Only the user goes above it, to 29 at most: he types the number (`--chats`). When the app refuses more agents or chats, wait until one ends. When the usage window of the plan ends, save and stop: Turbo cannot raise it.

**What Turbo never switches off:** backups and undo, seals and file checks, no file for two editors, the record of deliberate faults, the rules for tests, the questions before a delete and other steps that nobody can undo.

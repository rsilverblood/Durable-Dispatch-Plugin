Read this file for a plan (more than one job), and before you start a helper. `references/protocol.md` has the steps of each job.

# A plan, and work with helpers

## Helpers

**Delegation.** A subagent adds its own context and its own usage to the session, often more than the work that it saves. It is worth it for independent parts that can run at the same time, for a large part (more than about 10 tool calls) that is better in a fresh context, or for a part that needs another model. Do small and sequential work yourself. Brief a worker with its ticket path and the path of `references/worker.md`: the ticket is the full brief. Say in the brief each rule that the worker must follow: it does not see this conversation.

**Model.** You cannot change the model of your own session. `ddctl model <type>` gives the model and the effort for a subagent from the user's plan and settings, with `<type>` one of mechanical, standard, complex, security and hardest. Pass both to the `Agent` tool: with no `effort`, `opus_effort` has no effect. When a job fails, record it with `ddctl log`, try one time with more effort, then go up one model (Fable only when `ddctl model` names it). The user's word about models wins.

**Limits.** These are the user's hard limits, and ddctl applies them:
- `ddctl workers <mode>` prints the worker limit for this chat session (`mode`, `max_workers`). The limit counts the workers that this chat session runs at the same time, not those of other chats. It is a ceiling.
- After each worker ends, add its tokens: `ddctl tokens <id> add <n> <job> --holder <holder>`. At `worker_token_limit`, `exceed_worker_token_limit: ask` means that you ask the user before the next worker.
- Before you create a scheduled task that tests the plugin, run `ddctl test-session <id> "<label>" --holder <holder>`. With `test_sessions_max: 0` (the default), ddctl refuses, and you create no such task.

**Shared resources.** Workers that share one test queue, the cores of one machine, or a tool that runs one call at a time do not finish sooner when there are more of them than the resource can serve: they wait, and each wait uses usage. Run `nproc` to see the cores. When the first results show workers that wait for the resource, start no more.

**Worker plan.** List the jobs and what each needs from the others. Start a worker only for a job that is ready: the jobs that it depends on are sealed or applied. Do not start a worker that must wait for another job. When a worker finishes, use it again before you start a new one: continue it (`SendMessage`, with the path of the next ticket) when a job near its last one is ready within about 5 minutes. For other files, or after a longer pause, a new worker costs less. Before a fan-out, give a one-line cost note, for example "4 workers, Sonnet, about 15 tool calls each".

## One job becomes a plan

To move up, seal the job at its Scope when its part is complete. If its part cannot be complete without the new work, seal it with exit 1 and the reason, and give one new job `--supersedes <job>`. Write STATE.md, issue one job for each part that is left with `--parent <first job>`, record the move with `ddctl log <id> "one job -> plan: <why>"`, and tell the user in one line.

## The plan on paper

Write STATE.md with your file tool (a cloud session uses the routes of `references/transfer.md`): the active task, "Done when", one job per part, decisions, and "Do not repeat" with a date on each line. Remove a "Do not repeat" line when its reason no longer holds. Then issue one ticket for each part (`references/protocol.md`, section 2).

Give each worker only its ticket path and the path of `references/worker.md`. When a worker returns `YIELD <job>`, start a new worker for that job at once, or when `ddctl index <id>` shows it as `YIELDED`. When a worker returns its files and an `EXIT 0 nonce=` line with no seal, seal it (`references/worker.md`, step 9).

## Daily digest (optional)

Offer this once, after the first project is set up: a daily scheduled task that requires the computer and the Durable-Dispatch folder. It runs `ddctl index --names` and reports only the project ids and the kinds of open work, never task text. It only reports: it does not apply, recover or purge, because no user is there to say yes.

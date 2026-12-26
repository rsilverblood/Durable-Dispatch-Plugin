Read this file before a test, a build, a benchmark or a simulation, before a wait, and at the start of work with more than about 10 tool calls.

# Save compute and time

Each tool call sends the whole chat to the model again. So fewer calls, less repeated work and no idle checks save the most. These rules never remove a check that the work needs: correct results and no lost work come first.

## 1. Fewer calls

- Look for an answer that exists before you work: in this chat, in `ddctl task <id> show`, in the files, in `ddctl ran <id> show`.
- Send reads and searches that do not need each other in one message. Do not add a call only to fill it.
- Put three or more mechanical steps into one script, with `set -euo pipefail` and one line of status for each step. Keep steps apart when the next one needs your judgment, or when a step deletes, sends or installs something.
- Find the place with `grep -n`, then read those lines, not the whole file.
- A project above 1.5 MB gets an index of its files and of the names in them: `ddctl map <id> "<project folder>"`. Then `ddctl map <id> --find "<text>"` gives files and lines, with no reading. Run it again after large changes: it reads only the files that changed.

## 2. Long output goes into a file

`<command> > run.log 2>&1; echo "exit $?"; tail -n 20 run.log`

- The app cuts the output of a long run. With a log file you can read the missing part, with no second run.
- A pipe such as `<command> | tail` gives the exit code of `tail`. Use `set -o pipefail`, or the line above.
- Do not shorten source text and diffs, and do not filter so much that you must run the command again.

## 3. It ran already: `ddctl ran`

A test, a build, a benchmark or a simulation runs again only when it changed itself, or when the files that it depends on changed. For each run of more than about 10 seconds:

1. `ddctl ran <id> check "<the command with its options>" "<project folder>" <files and folders>`
2. `RAN ...`: do not run it. Use the result, and say when it ran. `DUE: ...`: run it. The line names what changed.
3. After the run: `ddctl ran <id> add "<the same command>" "<project folder>" <the same files> --exit <its real exit code> --note "<the result in one line>" --holder <holder>`

- **Files:** all that the result depends on: the tested files, the test itself, its data and its settings. When you cannot name them all, name the folder. When you are not sure, run it.
- **Name:** the command with its options. Add the version of the tool, the seed, and for a time measurement also the computer.
- `ddctl ran <id> show` prints the log, sorted by name and time.
- When the user asks for a new run, run it.
- A test that fails only sometimes: run that test one or two more times, not the whole suite, and write "flaky" into the note.

## 4. Tests in the right order

1. While you work, run only the tests that the change can touch: the ones that failed last first, then the fast ones.
2. Finish all changes that you know of. Then do one full run at the end. A long run on a half-finished state is wasted.
3. To compare two speeds, use the same computer, run old and new in turn, and fix the number of repeats before you start (10 to 20). Do not repeat until a difference appears.

## 5. Stop at the right moment

- Write the check before the work ("Done when"). When it passes on the final files, stop. One more full run to confirm is enough. Add no polish that nobody asked for.
- After two equal failures, change the approach. After three, stop this way: `ddctl task <id> ruled-out "<approach>: <why>" --holder <holder>`, then take another way or ask.
- Work out one solution, not several, except at a fork (`references/decisions.md`). Do not ask a worker for several solutions.
- Put your questions together, and ask them before the first change.

## 6. Wait with one call

- Use one call that ends when the result is there, not one call for each look: `ddctl team <id> wait --holder <holder>`, the option `--seconds` of `ddctl monitor`, or a loop in the shell that ends on a file or a process. Do not check a helper that reports by itself.
- After a pause, the next message can cost the whole chat again: in Claude Code after about 5 minutes for a worker and 1 hour for a main chat. For the Claude app, no time is published. So save your place before a pause, and do not make one in the middle of a step.
- Each run of a scheduled task is a new chat, also when it finds nothing to do (users measured about 70,000 to 130,000 tokens). Make it no more frequent than the work needs, and switch it off at the end.

## 7. Model, effort and helpers

- Choose the model and the effort before the task. A change in the middle makes the next message cost the whole chat again.
- When a worker fails its check, start again one time with more effort and the exact error. Go up one model after that.
- One chat is the default. Helpers and teams make large, independent parts faster, and they use more tokens in all. `ddctl team <id> map` works out how many chats help.

## 8. What you load stays loaded

Each text that a chat reads (a file, a reference file of this skill, a long output) stays in it to the end, and goes to the model again with each step. Nothing in this plugin and no command of a chat takes it out again.
- Read what one step needs in one message, as the table in `SKILL.md` says. Three reads one by one send the whole chat three times. Read the rest only at the step that needs it.
- Load one time. After the app has shortened a long chat, read again only what the next step needs.
- **To get rid of a text, never load it into this chat.** Give a part with much reading and a short result (a search through many files, a long log, a review) to a helper. Its context ends with it, and only the result comes back. This pays off when the part needs more than about 10 calls, because a helper has a start cost too.
- For new work that has nothing to do with this chat, a new chat is the clean way. The records carry what it needs. For work on the same files, stay in this chat.

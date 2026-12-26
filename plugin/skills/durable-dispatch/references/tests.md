Read this file (`references/work.md`, "Tests") before you write, change, correct or remove a test, for any size of work and as any agent. The rules stand in `references/work.md`. This file gives the rest.

# Tests: the full rules

- **Weakening includes:** comment a test out, mark it skip or expected-to-fail, loosen a tolerance or an assertion, change the expected value to the wrong output, catch its error, or take it out of the test run.
- **Test file names.** ddctl knows test files by the common names and folders. When a project uses other names, tell the user in one line that `test_patterns` in the settings can name them. Add a name only when the user asks: `ddctl prefs set test_patterns <names>`.
- **A wrong test is corrected, not deleted.** A test that checks the wrong thing can change. Give the reason in `ddctl log` and in your reply. The corrected test must obey the next rule.
- **Prove that a new or changed test can fail and can pass** (`references/work.md`, "Tests"). Before you rely on it:
  1. Run it against the code without the change: write the test before the fix, or use the snapshot, the job's `backup/` folder, or a copy with the defect put back. It must fail, for the reason that it names.
  2. Run it against the changed code. It must pass.
  3. Record both runs: the command, the exit code, and one line of output for each. A job puts them in PROPOSAL.md under "Test proof". small work puts them in the reply.
  - A test that passes in both runs measures nothing: fix the test. A test that fails in both runs is broken, or the fix is wrong.
  - If you cannot make a test fail (for example, it needs hardware that is not there), say so, and call the test "not proven able to fail".
  - To prove that a test can fail, the broken code must do the exact harm or the exact wrong result that the test's name rules out, and that test, not another one, must fail.
- **A test measures what its name says, at the place where a failure would show.** Give each test one claim in its name. Measure the place where the wrong result would land: when a guard stops a write into the wrong folder, check the wrong folder, not only the right one. Make the guard under test the only guard in the test, so that no other guard can hide its failure. A test whose name and measurement differ is a wrong test: correct it.
- **Each test serves a goal of the project.** Name the goal that the test protects, for example: no lost work, no change to the user's files outside an approved apply, true reports, no data of one project in another project's view, the user's settings rule. A test that serves no goal of the project is noise: ask the user before you add it.
- **A deliberate fault goes on record before it exists, and only into a copy.** This holds everywhere: in a project, a test, a simulation, a benchmark or a chat, for one changed character and for a thousand generated copies. A session can stop between the fault and its removal. Then only the record says what is broken, and where.
  1. **Look first.** `ddctl fault <id> show` lists the open faults of all chats of the project. ddctl looks for the spreadsheet of your chat, `projects/<id>/faults/FAULTS-<holder>.xlsx`, and makes it when there is none. When you find another spreadsheet of faults in the project or in a workspace, put its open faults on record too.
  2. **Record it, and let ddctl make the copy:** `ddctl fault <id> add "<project folder>" "<file>" --from "<text>" --to "<text>" --why "<why>" --purpose "<which check must fail>" --chat "$CLAUDE_CODE_SESSION_ID" --holder <holder>`. It writes the row, and only then a copy of the file with the fault. The original stays as it is. Read the chat id in the shell of your workspace, not in `device_bash`.
     - More than one line: `--line <n> --change "<what changes>"`, then change the copy yourself.
     - The copy is somewhere else, such as in the cloud workspace: add `--copy "<path>"` (`cloud:/...` for the workspace). ddctl then only records, and you make the change after it, in that copy.
     - Many generated faults: one row, with `--list <number> --copy "<folder>"` and the file that lists each fault with its line, old text, new text and purpose. Send that list to the computer first.
     - No project: `ddctl fault - add - "<file>" --line <n> --change "..." --copy "<path>" ...`.
     - ddctl cannot be reached: make no fault.
  3. **Test, then take it away at once:** `ddctl fault <id> done "<project folder>" <fault id> "<what the check did>" --holder <holder>`. It deletes its copy, or checks that yours is gone, and it checks the original.
  4. **`FAULTS_OPEN`, `FAULT_OPEN`, `FAULT_IN_ORIGINAL`:** a fault is still there. Look at it before all other work, also when another chat made it. A task does not end while one is open, and ddctl seals and applies no job with a faulty copy.
  5. **The main chat puts all spreadsheets together** at the end of a part, and before the task ends: `ddctl fault <id> merge --holder <holder>`. The result is `projects/<id>/FAULTS.xlsx`. Name each open fault to the user.
- **Attacks in a test of a safety guard.** Point each attack at a stand-in inside the test's own temporary folder, never at a real file or a system path.

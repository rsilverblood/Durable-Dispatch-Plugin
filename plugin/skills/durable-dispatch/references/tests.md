Read this file (`SKILL.md`, "Tests") before you write, change, correct or remove a test, for any size of work and as any agent. The rules stay in SKILL.md. This file gives the rest.

# Tests: the full rules

- **Weakening includes:** comment a test out, mark it skip or expected-to-fail, loosen a tolerance or an assertion, change the expected value to the wrong output, catch its error, or take it out of the test run.
- **Test file names.** ddctl knows test files by the common names and folders. When a project uses other names, tell the user in one line that `test_patterns` in the settings can name them. Add a name only when the user asks: `ddctl prefs set test_patterns <names>`.
- **A wrong test is corrected, not deleted.** A test that checks the wrong thing can change. Give the reason in `ddctl log` and in your reply. The corrected test must obey the next rule.
- **Prove that a new or changed test can fail and can pass** (`SKILL.md`, "Tests"). Before you rely on it:
  1. Run it against the code without the change: write the test before the fix, or use the snapshot, the job's `backup/` folder, or a copy with the defect put back. It must fail, for the reason that it names.
  2. Run it against the changed code. It must pass.
  3. Record both runs: the command, the exit code, and one line of output for each. A job puts them in PROPOSAL.md under "Test proof". small work puts them in the reply.
  - A test that passes in both runs measures nothing: fix the test. A test that fails in both runs is broken, or the fix is wrong.
  - If you cannot make a test fail (for example, it needs hardware that is not there), say so, and call the test "not proven able to fail".
  - To prove that a test can fail, the broken code must do the exact harm or the exact wrong result that the test's name rules out, and that test, not another one, must fail.
- **A test measures what its name says, at the place where a failure would show.** Give each test one claim in its name. Measure the place where the wrong result would land: when a guard stops a write into the wrong folder, check the wrong folder, not only the right one. Make the guard under test the only guard in the test, so that no other guard can hide its failure. A test whose name and measurement differ is a wrong test: correct it.
- **Each test serves a goal of the project.** Name the goal that the test protects, for example: no lost work, no change to the user's files outside an approved apply, true reports, no data of one project in another project's view, the user's settings rule. A test that serves no goal of the project is noise: ask the user before you add it.
- **Attacks in a test of a safety guard.** Point each attack at a stand-in inside the test's own temporary folder, never at a real file or a system path.

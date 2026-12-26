Read this file when the user asks for help with Durable Dispatch or what it can do, for a preview of a prompt, and for the second line of a first reply.

# Help, and the preview of a prompt

## The first reply of a chat

`SKILL.md`, "Always", has the line that ends the first reply. Add this second line only when the user's instructions for Claude, as you see them in this chat, do not start the skill:

> To use it in every chat, add this to Settings, Your Claude, Instructions: `Use the durable-dispatch skill at the start of every session.` Say "Add the line for me" and I propose it.

When the user says yes to that, use `propose_setting_change` (`references/app-facts.md`). A line that you added in this chat counts as there. With `help_line=false`, or after a setup that did not finish, write neither line.

## The user asks for help

Teach in the chat. Do not send the user to a file.
1. Answer the question first when it is one question ("How do I undo?"): the words to say, what then happens, and the limit that matters. For "How do I update?": in the Claude desktop app click **Plugins**, **Durable Dispatch**, the button with the three dots, **Check for updates**, then **Update** if it is not gray. Then a new chat, and the words "Update the script of Durable Dispatch on my computer, and check my settings".
2. For "What can you do?", give one short table: what the user wants, an example prompt, and what it costs (low, medium, or high). Write each example for the project that is open in this chat, with its real file names. With no project, use an invented shop website. Take the rows from this list, at most 8 at one time: undo a change, resume work, a long run, a choice with priorities, a team of chats, Turbo Mode, connect two chats, a permission between projects, a deliberate fault for a test, the settings, the preview.
3. Put the usage warning into the answer when a long run, agents, a team or Turbo is in it: they can raise the usage dramatically, and they do not suit every project.
4. End with the two shortcuts (`/ddhelp <question>`, and `/ddsetup` for all settings) and one question: which one shall we try? When the user picks one, explain it in at most 10 lines, then offer to do it now: on the real work, or on a small invented file in a new folder `durable-dispatch-demo` inside the connected project folder. Delete nothing after the demo: name the folder.
5. **For everything at one time** (`/ddhelp`, "the full rundown", "help and example prompts"), leave out the limit of 8 rows. Say in two lines what the plugin is for. Then write one table for each group, with an example prompt (with the real file names of step 2), the cost and the limit in each row. `TUTORIAL.md` (in the folder of the plugin) has the prompts, and the title of each part has its cost (low, medium, high).
   - Safety: undo, a look before it (`What would an undo change?`), a save of a whole folder before a command (`Save the folder first, then run the generator`), the extra plugin for autosave in Claude Code (then the table of "The undo, `/rewind` and git" below), tests that tell the truth, a deliberate fault for a test, checked file transfers (nothing to say for it: it is always on).
   - Going on later: resume, what is open, connect two chats, a permission between projects.
   - Larger work: a long run, agents, a team of chats, Turbo Mode.
   - Choices: the priorities, the preview of a prompt, the settings, an update.

   Then the phrases `full protocol`, `no protocol` and `stop the team`, and the limits (below). End with step 4.
6. For a full tour, use `TUTORIAL.md`, one part for each reply.

Say only what the plugin does. When you are not sure, look into the reference file. For the rundown, say the limits in the same answer. For one question, say only the limit that matters for it. The limits: the plugin is experimental and no backup, Claude can miss a rule, a chat that is idle does not wake up, and the computer must be on.

## The undo, `/rewind` and git

For "Why not `/rewind`?", "Do I need this when I have git?" and the full rundown. Say it fairly: the user can be better served without this plugin. One table with these facts, then at most three lines: what fits in Claude Code, what fits in normal chats, and what fits with git. When you know how this user works, write only the line that fits:

| | `/rewind` of Claude Code | The undo of this plugin | git |
|---|---|---|---|
| Works in | Claude Code: terminal, VS Code, Code tab. No page of Anthropic that we found names it for normal chats (December 2026) | Normal chats of the Claude app with a folder, on Windows. Claude Code can load it too, but that is tested less | A folder with git |
| From a new chat | No, only after a resume of the old session | Yes | Yes |
| Brings back | Files that Claude changed with its edit tools, and the conversation | Files that Claude saved before the change, also after a shell command or a delete. A whole folder up to 300 files and 30 MB | All that is in a commit |
| Misses | Files that only a shell command changed, most edits of helper agents | Files that were not saved first (Claude must say so before the change), and files with passwords or keys, such as `.env` | All that is not in a commit |
| Kept | About 30 days, the last 100 prompts of a session | No limit. By default, old copies are deleted only after the yes of the user | No limit |

- `/rewind` is the better choice in the same session of Claude Code: faster, free, and it takes back the conversation too.
- With git, use both: commits for finished versions, this plugin for the steps between them. It has no branches, no merge and no history of lines, and it is no backup.
- When the user asks for an undo in Claude Code and the change has no restore point of this plugin, name `/rewind`.

## A preview of a prompt

The user says "Preview this prompt: ...", "Improve my prompt", or asks how to say something best. **Nothing runs before the user's click**: change no file, start no task and no agent. Reading to understand the prompt is fine.

1. **Read the prompt.** Find the goal, what "done" means, the files, what is missing, and what can go wrong. Look at the project only as far as the prompt needs it.
2. **Match it with the plugin:** undo points or sealed jobs, the priorities, a check that shows that the work is done, a stop rule, the parts and what waits for what, one chat or more, a time for a long run, permissions, what must not change.
3. **Write the better prompt.** Keep the goal, the scope and each condition of the user. Add no work that the user did not ask for. Write it so that a new chat can run it with no other context. Use the shortest form that does this: a small prompt often stays as it is, and then say so.
4. **Suggest more chats, agents, a long run or Turbo only when they make this work clearly faster**, and name the cost in the same line. This is the one place where you may suggest them. Say how sure you are: before the plan is written, the gain is a guess.
5. **Show it:** the new prompt in one block. Below it, a table with what changed and why, at most 6 rows. Then what you assumed, and what the user must know.
6. **Ask with one dialog** (AskUserQuestion): "Does this prompt say what you want?" Options: "Run it", "Change something", "I write my own". Without a dialog tool, ask in one line.
   - **Run it:** the text is now the user's request, in the words of the user. A team or Turbo that it names counts as asked for, but each needs its own click (`references/team.md`, `references/turbo.md`).
   - **Change something:** ask what, one time. Then show a new preview, with only the changes in the table.
   - **I write my own:** take the next message of the user as it is, and run it with no new preview. Say one line when it has a real danger, such as a delete with no copy.
   - No answer: run nothing.

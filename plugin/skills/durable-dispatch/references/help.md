Read this file for the first reply of a chat, when the user asks for help with Durable Dispatch or what it can do, and when the user asks for a preview of a prompt.

# Help, and the preview of a prompt

## The first reply of a chat

With `help_line=true` (`ddctl route` prints it), end your first reply of each chat with these lines, one time, in the language of the user:

> Durable Dispatch is on. Ask "What can Durable Dispatch do?" for examples, or say "Preview this prompt: ..." before a large request.

Add this line only when the user's instructions for Claude, as you see them in this chat, do not start the skill:

> To use it in every chat, add this to Settings, Instructions for Claude: `Use the durable-dispatch skill at the start of every session.` Say "Add the line for me" and I propose it.

When the user says yes to that, use `propose_setting_change` (`references/app-facts.md`). A line that you added in this chat counts as there. `help_line=false`, or a setup that did not finish: write neither line. Write none in a scheduled run, as a worker, in a chat of a team, or below a dialog.

## The user asks for help

Teach in the chat. Do not send the user to a file.
1. Answer the question first when it is one question ("How do I undo?"): the words to say, what then happens, and the limit that matters.
2. For "What can you do?", give one short table: what the user wants, an example prompt, and what it costs (nothing, a little, or a lot). Write each example for the project that is open in this chat, with its real file names. With no project, use an invented shop website. Take the rows from this list, at most 8 at one time: undo a change, resume work, a long run, a choice with priorities, a team of chats, Turbo Mode, connect two chats, a permission between projects, a deliberate fault for a test, the settings, the preview.
3. Put the usage warning into the answer when a long run, agents, a team or Turbo is in it: they can raise the usage dramatically, and they do not suit every project.
4. End with one question: which one shall we try? When the user picks one, explain it in at most 10 lines, then offer to do it now: on the real work, or on a small invented file in a new folder `durable-dispatch-demo` inside the connected project folder. Delete nothing after the demo: name the folder.
5. For a full tour, use `TUTORIAL.md`, one part for each reply.

Say only what the plugin does. When you are not sure, look into the reference file. Say the limits in the same answer: Claude can miss a rule, a chat that is idle does not wake up, and the computer must be on.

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

Read this file before you show the user a choice in a project. The question for the priorities stands in `references/work.md`, "Priorities and choices". Section 1 here has its details, for a case that `SKILL.md` leaves open.

# Priorities and choices

A recommendation is only good when it fits what the user wants now. So ask what matters, keep the answer on record, and measure each choice against it.

## 1. The priorities of the chat

**One dialog at the start.** When the start of a chat needs more than one question (the priorities, the yes for a change with `linked_apply: ask`, the plan at the first setup), ask all of them in one dialog, at most 4 questions. When one answer names both priorities, do not ask for the second.

**When.** The setting `ask_priorities` rules (`ddctl route`, `ddctl keep` and `ddctl prefs` print it):
- `true`: ask in each chat, one time, before the first work. When the first message is only a question, answer it first, and ask when the work starts.
- `auto`: ask when you expect a choice that depends on the priorities. For work with one clear way, do not ask.
- `false`: do not ask. Use what the user says in the chat.

Do not ask when the user already named priorities: record them. Do not ask in a scheduled run, as a worker, or as a chat of a team that is not its master: no person is there, or the ticket says what counts.

**How.** One dialog (`AskUserQuestion`) with two questions: "What matters most in this chat?" and "What comes second?". Offer up to four answers that fit the request, for example: the best result, done soon, low usage, easy to undo or change later. The user can also write another one. When the task has older priorities on record (`PRIORITIES:`), make them the first answer: "The same as last time: ...". With no dialog tool, ask in one short line. Then go on with the work that does not depend on the answer.

**Record.** `ddctl task <id> priorities "1 <first>; 2 <second>" --holder <holder>`. Use the words of the user. When the user wants no priorities, record "none named". Small work with no task needs no record: keep the answer in the chat. The record survives a long chat, a restart and a new chat.

**The newest ones count.** When the user names something else later ("speed does not matter now", "it must be cheap"), record the new list at once, with no question. Read them again with `ddctl task <id> show` before you write a recommendation in a long chat.

## 2. What needs the full form

**The user decides each fork in the project.** The priorities give your recommendation. They do not give the decision, also when one option looks clearly better. Do not build one option and tell the user later.

It is a fork when two or more ways work, and at least one of these is true:
- the result, the cost or the risk is different for the user.
- a way needs something from the user: an account, money, regular work, a new habit.
- other parts build on it, or it is hard to change later.

Common forks: which service or tool, where the data lives, what the first version leaves out, one large change or small ones. When you are not sure, it is a fork.

Do not use it for:
- a permission or a yes for one action (an install, a push, a delete), and the dialogs of ddctl (`TEAM_CONFIRM`, `linked_apply`): these stay short.
- a detail that the user does not notice, or that is easy to change later: take the option that fits the priorities best, and say so in one line.
- a choice that the user gave to you ("you decide"): take the option that fits the priorities best, say why in one line, and record it.
- a choice that is on record (`decision:` in `ddctl task <id> show`): do not open it again, unless a new fact changes it. Then name the fact.

First look for the answer in this chat, in the files and in the finished jobs. Ask only what is still open.

## 3. The form

Write it in the language of the user, in plain words. Each part has real facts of this project, not general ones.

1. **Title.** The problem in one line, as a question that the options answer.
2. **The problem in full.** What must be decided, why now, what it touches, what happens with no decision, and how hard it is to change later. The user must understand it with no other message.
3. **A full example.** One concrete case from the project, from start to end: the real file, page, number or person, and what the user sees with each option.
4. **The options.** A table with 2 to 4 options. Put "change nothing" in it when that is possible.

   | Option | What it is | Pros | Cons |
   |---|---|---|---|

   Give both sides for each option. Use numbers where you have them (time, tokens, money, files), and mark an estimate as an estimate.
5. **Fit with your priorities.** One row for each option, one column for each priority, in the order of the user. Each cell says `good`, `partly` or `poor`, and why in a few words.

   | Option | 1. <first priority> | 2. <second priority> |
   |---|---|---|

   With no priorities on record, ask for them first. When no answer is possible, use the ones that the request shows, and say that you assumed them.
6. **My recommendation.** One option, and the reasons: how the pros and cons weigh, and how it fits the first priority before the second. Name the strongest reason against it, and the fact that would change your mind. When two options are equal, say so, and say what you would take.

## 4. Ask, and record the answer

- Save the next step first (`ddctl step`): a question ends the turn. Finish the work that each option needs before you ask.
- Put the whole form into the reply, and end the reply with the question in its own paragraph. A dialog can hide the text above it. So use a dialog only after the user saw the form, with the same title and the same option names, and with the recommended option first.
- Two choices in one reply: one form for each, the more important one first. Three or more: ask the first ones, and say that others follow. When one choice depends on another, ask the first one alone.
- After the answer: `ddctl task <id> decision "<title>: <choice>, because <the reason of the user, or the main reason>" --holder <holder>`. `task take` and `task show` print each choice, so a later chat does not ask again. When the user takes another option than yours, do it, and do not argue again. When the choice shows a new priority, record that too.
- **No person is there** (a scheduled run, or no answer): take the recommended option when it can be undone, record it with "(taken with no answer)", and put the form at the start of the next reply. When it cannot be undone, do the rest of the work, and stop there.
- **In a team**, a chat sends the question to the master, with the facts for the form in a file of its job folder. Only the master asks the user.

## 5. An example of the form

> **Where do the 40 recipes of the cookbook site live?**
>
> **The problem.** The site shows 40 recipes now, and you want to add about 5 each month. The recipes are still inside the page `index.html`. Before I build the search, their place must be fixed, because the search reads from it. With no decision, the search cannot start. A later move means that I change each recipe again, about 1 hour of work.
>
> **An example.** You want to correct the oven time of "Apple cake" from 40 to 45 minutes. With one data file, you open `recipes.json`, find "Apple cake" among 40 entries, and change one number. With one file for each recipe, you open `recipes/apple-cake.md`, and you see only this recipe as normal text.
>
> | Option | What it is | Pros | Cons |
> |---|---|---|---|
> | A. One data file | all recipes in `recipes.json` | the search is ready first (estimate: 30 minutes), one file to copy | one missing comma breaks all 40 recipes |
> | B. One file for each recipe | 40 text files in `recipes/` | easy to edit by hand, a mistake breaks one recipe only | a small build step after each change (estimate: 1 hour to set up) |
> | C. Change nothing | the recipes stay in the page | no work now | no search |
>
> | Option | 1. Easy for me to edit | 2. Done today |
> |---|---|---|
> | A | partly: one place, but strict rules | good: 30 minutes |
> | B | good: plain text | good: 1 hour |
> | C | poor: inside the code of the page | poor: no search |
>
> **My recommendation: B.** Easy editing is your first priority, and B is the only option where you see one recipe as normal text. A is 30 minutes faster, but both are done today, so that does not decide. The strongest reason against B is the build step: you must run it after each change. If you never edit by hand, I would take A.
>
> Which one do you want: A, B or C?

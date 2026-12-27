# Durable Dispatch: tutorial

This tour shows what you can say, and what then happens. Each part has example prompts that you can copy. The examples use an invented shop: a folder `my-shop` with a website and a small program. Put your own names in.

You can also take the tour in the chat: say `Show me the Durable Dispatch tutorial`, or type `/ddhelp`.

> **Before you use it: some features use a lot more of your plan.** Long runs, parallel agents, teams of chats and Turbo Mode can raise your usage dramatically. Use them selectively, for work that needs them. This plugin does not suit every project or every chat: for a quick question or a small one-time change, you may not need it.

Each part says what it costs: **low** (one or two short calls), **medium** (records for each step), **high** (more agents, more chats or many hours).

## 1. The first five minutes (low)

1. Follow the installation in `SETUP.md`. It ends with `/ddsetup`, and then `/ddhelp`.
2. Claude asks which plan you have, and shows a card with the line. Press Apply.
3. Try a first change: `In my-shop, change the headline of index.html to "Welcome to our winter sale".`
4. Take it back: `Undo the last change.`

You now know the most important part: a small change is saved first, and one sentence brings the old file back.

## 2. Undo (low)

- `Undo the last change.`
- `What would an undo change?` Claude lists the files, and nothing changes.
- `Undo the change before that too.`
- `What can I undo in my-shop?`
- `Take the undo back.`
- `/ddhelp do I need this when I have /rewind or git?`

It works days later, and in a new chat. When a file changed again more than one hour after a small edit, maybe by you, Claude asks before it puts the old text back. Before each undo, the plugin saves the files as they are, so nothing is lost. Files such as `.env` have no copy, and Claude says so before it changes one.

Some commands change many files, and nobody can name them before. Then save the folder first (up to 300 files and 30 MB):

- `Save the folder src first, then run the generator.`

Do you use Claude Code (the Code tab, a terminal)? The extra plugin **Durable Dispatch Autosave** saves each file there by itself before an edit. It is experimental.

## 3. Stop today, continue tomorrow (medium)

- Start: `Add a contact form to my-shop, with a check of the email address. Use the full protocol.`
- The chat stops halfway, by a usage limit or because you closed it. In a new chat: `What was in progress in my-shop?`
- Then: `Resume the prompt.`
- Stop on purpose: `Pause this work. I continue on Monday.`

The new chat reads the next step and the approaches that failed. It does not read your old chat.

## 4. Say what matters to you (low)

At the start of a chat, Claude asks what matters most and what comes second. You can answer in your own words:

- `A correct result comes first, then low usage.`
- `My priorities are now: finished today first, looks second.`

When the project has a real choice, you get the full picture before you decide:

- `Where should my-shop keep its orders? Show me the options before you change anything.`

You see the problem, an example, a table of options with pros and cons, a table that measures each option against your priorities, and a recommendation with its reasons. Your choice goes on record, so a later chat does not ask again.

## 5. A better prompt before you run it (low)

- `Preview this prompt: make my shop faster`
- `Preview this prompt: rewrite all product pages in simple English and check the links`

Claude shows a better version and what changed. Then you click: **Run it**, **Change something**, or **I write my own**. Nothing runs before that.

A good prompt has four parts, and you can write them yourself: the goal, what "done" means, what must not change, and when to stop. For example:

`Make the start page of my-shop load faster. Done means: under 1 second in the test page-speed.py, and each page looks the same. Do not change the texts. Stop when the test passes, or tell me after three failed approaches.`

## 6. Long work (high)

- `Work on the failing tests of my-shop for 3 hours, then stop and tell me what is left.`
- `Run this for 2 days: move all 300 product pages to the new layout. Test each page. Tell me each evening what is done.`
- `Stop the run.`

An hourly check on your account continues the work when it stopped. The computer must be on. `max_prompt_hours` is the longest time (4 hours by default), and you can name more hours in the prompt.

## 7. Several agents or chats at once (high)

First let Claude look if it helps:

- `Make a plan for the new version of my-shop: pages, search, orders, emails. Show me which parts can run at the same time, and how long it takes with one chat and with more.`

Then, only if the plan shows a gain:

- `Use a team of chats for this plan. You are the main chat.`
- `Use a team of 3 chats, for 2 hours at most, and show me the plan before you start.`
- `Which chat works on which files?`
- `Also add a page with opening hours.` (while the team works: a free chat takes it, with no new start)
- `Stop the team.`

Right after the start, open each new chat one time and answer its permission cards. After that, only the main chat speaks with you.

One main chat gives out the parts, checks each result and puts it into your project. The others work in their own folders. Two chats never change the same file at the same time. When the main chat stops, all others stop too. A chat that is done gets the next work, and changes its title to fit. The main chat closes a chat only when there is no work for it.

## 8. Turbo Mode (high)

- `Turbo Mode for this plan.`
- `Full Turbo Mode, but at most 2 hours.`
- `Turbo off.`

A dialog shows your own limits next to 2x, 4x and Full, and you pick. When more agents would not make the work faster, Claude says so. Turbo ends with the work. Your settings stay as they are, and backups and checks stay on.

## 9. Selective memory: connect two chats (low)

You have one chat about the shop, and one about its newsletter.

1. In the first chat: `Connect this chat to another chat.` You get a code, such as `4f9a2c`.
2. In the second chat: `Connect this chat to the chat 4f9a2c.`
3. Decide what they share: `Share with the other chat: the winter sale starts on January 7.`
4. `Ask the other chat which product goes into the newsletter first.`
5. `Disconnect the chats.`

Each chat knows the task of the other one and reads what is on the shared board, and nothing else. You do not need the global memory of Claude for it. An idle chat does not wake up: write a word to it when it should look.

## 10. Let one project use a file of another one (low)

- `The project newsletter may read products/prices.csv of my-shop for 3 days.`
- `The project newsletter may propose changes to my-shop for a week. I check them there.`
- `Which permissions does my-shop give?`
- `End the permission.`

Without your permission, each project is closed for the others.

## 11. Tests that tell the truth (medium)

- `Add a test for the tax calculation. Prove that it can fail.`
- `Show me each deliberate fault that is still open.`
- `Put the fault spreadsheets of all chats together.`

To prove a test, Claude breaks a copy of the file on purpose. The fault goes into a spreadsheet first, with the chat, the time, the file, the line and the reason. The original stays whole. Claude may not delete or weaken a test that fails.

## 12. Save usage (low)

- `Before you run the full test suite, check if it ran already on the same files.`
- `Make an index of my-shop and find where the prices are calculated.` (Claude does this by itself in projects above 1.5 MB.)
- `Use small models for the simple parts.`
- `No protocol, just answer.`

## 13. Your settings (low)

- `/ddsetup` finds your setup, keeps your values, and shows every setting with its options when you want that. It changes what you allow.
- `Check my Durable Dispatch settings.`
- `Set my plan to max5.`
- `Never use more than 3 agents at the same time.`
- `Do not ask me before you change files in a linked chat.` (setting `linked_apply`)
- `Turn the help line in the first reply off.`
- `How do I update Durable Dispatch?`

You can also edit the file `Durable-Dispatch/PREFERENCES.md`. Each setting has its help text there. A value that the plugin cannot read counts as the careful default, and Claude tells you.

## One prompt that uses many parts

`Look at my-shop and make a plan for a gift card feature. My priorities: no broken orders first, low usage second. Show me the choices with pros and cons before you start. Work alone unless the plan shows that a second chat makes it clearly faster. Prove each new test. Stop when all tests pass or after 4 hours, and tell me what is left. I want to be able to undo everything.`

## What it does not do

- Claude can miss a rule. The script enforces the most important ones, not all.
- It is experimental, and not meant for production code. There is no warranty (`NOTICE.md`).
- It is no backup of your computer. Make your own backup of all that you cannot afford to lose. An undo brings back only what was saved before a change, while the plugin was in use.
- It does not see how much of your plan is left.
- It needs the Claude desktop app on Windows, with the computer on and the folders connected.

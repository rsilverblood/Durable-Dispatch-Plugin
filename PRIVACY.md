# Privacy policy of Durable Dispatch

Last change: 2026-12-25. This policy covers the plugin Durable Dispatch by rsilverblood.

- **What the plugin stores.** Work records in the folder `Durable-Dispatch` on your computer: one line of text for each task, the next steps, your priorities for a chat, your choices, a log, a list of test runs (name, result, time and fingerprints of files), your settings, restore points, jobs, and short messages between chats. The spreadsheet of deliberate faults and the entries of connected chats hold the ID or the name of a chat. The index of a large project holds file names and the names of functions and headings. When you allow it, one project also holds copies of files that you named in another project. Restore points and jobs hold copies of your project files. With the setting `real_world_results: on` (off by default), it also stores when the plugin helped or missed, under the ID of the chat. The rule for these entries is to leave out what the task was.
- **Why.** To continue work that stopped, and to undo a change. For nothing else.
- **Who gets it.** The plugin sends nothing to its author. It has no server, no analytics and no network connection of its own. Claude reads the records during your chats, as it reads your other files. For that, the terms and the privacy policy of Anthropic apply.
- **How long.** The records stay until you delete them. By default, finished jobs move to an archive folder after 14 days. Above 1 GB for one project, Claude asks if it can delete archived jobs older than 90 days.
- **How to delete it.** Delete the folder `Durable-Dispatch`. To stop new records, uninstall the plugin.
- **Questions.** Open an issue: https://github.com/rsilverblood/Durable-Dispatch-Plugin/issues. Issues are public, so do not put private data into one.

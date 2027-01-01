# Names and limits of the Claude app

Read this file when a tool that a skill names is absent in your session, or when a limit below does not fit what you see.

These skills name tools and limits of the Claude app. The app can change them. This list is the one place that holds them, and `tests/selfcheck.sh` refuses a tool name in a skill that is not in this file. Last check: 2026-12-25, in a linked session. If a tool is absent, find the tool of your session that does the same work, use it, and tell the user in one line that the name changed.

## Tools

- `mcp__remote-devices__`: the name prefix of the tools that reach the user's computer from a cloud workspace. A desktop session has no such tools.
- `mcp__remote-devices__device_bash`, in short `device_bash`: a shell on the user's computer. Connected folders show there as `$HOME/mnt/<folder name>`.
- `device_commit_files`: a file transfer from the cloud workspace to the computer. One call takes up to 50 files and creates missing folders.
- `device_stage_files`: a copy of files from the computer into the cloud workspace.
- `get_device_info`: gives the connected folders and the `homeDirectories` list.
- `device_request_folder_access`: asks the user for a folder that is not connected. The access is for one chat.
- `device_request_delete_permission`: asks the user to allow deletes in a connected folder.
- `request_access`: asks the user to allow a website in the built-in browser, after the browser said that it is not allowed yet. Scope `site` counts for all later chats, until the user removes it. `once` counts for one page. For some sites with a high risk, the app asks each time.
- `computer_request_access`: asks the user for apps on the computer, up to 32 on one card, for one chat.
- `WebSearch` and `WebFetch`: a web search, and the text of a public web page. They use no browser.
- A permission card with no answer blocks the chat that shows it.
- `propose_setting_change` (name prefix `mcp__claude_ai__`): shows a card with a line for the user's saved instructions. Nothing changes before the user presses Apply. Use it only when the user's own message asks for the line.
- `AskUserQuestion`: a question to the user with options.
- `SendUserFile`: sends a file to the user in the chat. With `display`: `render`, a picture shows in the chat. The file gets a `fileUuid` that `device_commit_files` also takes.
- `SendUserMessage`: a message to the user that does not end the turn. The user can answer while the turn runs, and the answer comes with the next tool result (seen on 2026-12-26).
- `Agent`: starts a subagent. Its `model` takes a family name (`haiku`, `sonnet`, `opus` or `fable`), and its `effort` takes `low`, `medium`, `high`, `xhigh` or `max`. An `effort` needs the word of the user or of a skill.
- `TaskList` and `TaskGet`: the task list of the chat, and one task of it.
- `create_trigger`, `list_triggers`, `update_trigger` and `delete_trigger` (name prefix `mcp__claude-code-remote__`): the scheduled tasks of the user's account. At most 10 new ones in one minute: for more, create 10, wait one minute, then create the next 10. Each firing starts a new session. With `requires_local_device` true, the runs use the computer. A delete of a scheduled task also deletes the chats that it started, and it cannot be undone.
- `SendMessage`: reaches only the agents of this session, not another chat. It continues a helper that finished, with its context.
- `rename_conversation` (name prefix `mcp__claude_ai__`): sets the title of this chat only, and only when the user asks for it. Outside auto mode, the user gets a card for it. No tool renames another chat.
- `send_later`: a message into this chat at a later time, at least 1 minute ahead. The chat then continues.

## Limits and behavior

- A `device_bash` call stops after 120 s, or after up to 180 s with `timeout_ms`. With `timeout 150 <command>`, exit 124 means that the command did not finish.
- When a `device_bash` call ends, the computer stops each process that the call started. `nohup`, `setsid`, `disown` and `tmux` do not help.
- A cloud workspace can restart at any time. A restart loses its files and installs.
- An account has a limit for chats, tasks and sessions that run at the same time. At that limit, a new chat and a scheduled chat do not start, and the cloud workspace of a running chat can also refuse to start (seen on 2027-01-02). Then go on in `device_bash`, and try again after another chat ended. 29 worker chats and the main chat ran together on one computer. An account can have a lower limit.
- The app can refuse a chain of ddctl commands in one call. Then run them one at a time.
- `CLAUDE_CODE_SESSION_ID` is set in the shell of the cloud workspace, not in `device_bash`.
- A file just written in the workspace can need a few seconds before `device_commit_files` can read it. A transfer can report success and still write an older copy: check the hash on the computer.
- The computer can block deletes in connected folders until the user allows them. This also stops git, which deletes its own lock files.
- The app can refuse a request for the whole home folder. The user can add a folder with "Add folder" in the Claude desktop app.
- A question to the user ends the turn, and no agent runs until the answer comes.
- The name `opus` means the newest Opus of the app: Opus 5.6, from Claude Code 2.1.354 on (checked 2026-12-21). An older app gives an older Opus.
- The token count of a finished worker is the number that the app reports for it.
- A scheduled task fires at most once each hour, as a rule. A firing that needs an approval waits for a person, unless the task has automatic approval (`permission_mode` `auto` in the result of `create_trigger`).
- STOP in the app ends the turn of that chat only, and also its running `device_bash` command (seen on 2026-12-25). No other chat learns of it.
- `list_triggers` does not list the scheduled tasks that the desktop app keeps on the computer.
